{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Parallel Build All: process launching and the build co-ordinator           *}
{*                                                                            *}
{******************************************************************************}

unit ParallelBuildRunner;

/// <summary>
/// Runs a build plan: a co-ordinator thread starts one worker per project, as many at a time as the
/// schedule allows, and each worker runs MSBuild ( and EurekaLog's <c>ecc32</c> where it applies ) as a
/// child process with its output captured.
/// </summary>
/// <remarks>
/// RTL and Windows API only: no ToolsAPI and no VCL, so the co-ordinator and the process launcher are
/// unit-tested.  Every callback is made on the co-ordinator's thread; a caller that touches the UI
/// marshals it to the main thread itself.
/// </remarks>

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.Generics.Collections,
  ParallelBuildCore;

type
  /// <summary>Asked repeatedly while a process runs; returns True once the build has been cancelled.</summary>
  TCancelCheck = reference to function: Boolean;

  /// <summary>What became of one child process.</summary>
  TProcessResult = record
    /// <summary>True when the process was created.</summary>
    Started: Boolean;
    /// <summary>The Windows error when the process could not be created, otherwise 0.</summary>
    OSError: Cardinal;
    /// <summary>The process exit code; meaningful only when <c>Started</c>.</summary>
    ExitCode: Cardinal;
    /// <summary>True when the process was killed because the build was cancelled.</summary>
    Cancelled: Boolean;
    /// <summary>Everything the process wrote to standard output and standard error.</summary>
    Output: string;
  end;

  /// <summary>What became of one project's build.</summary>
  TProjectResult = record
    /// <summary>True when the project built ( and was post-processed, where that applies ) without error.</summary>
    Succeeded: Boolean;
    /// <summary>True when the build was cut short by a cancel.</summary>
    Cancelled: Boolean;
    /// <summary>How long the project took, in milliseconds.</summary>
    ElapsedMs: Int64;
    /// <summary>Everything MSBuild and <c>ecc32</c> printed.</summary>
    Output: string;
    /// <summary>The hints, warnings and errors read from the output.</summary>
    Diagnostics: TArray<TBuildDiagnostic>;
    /// <summary>Plain remarks for the message view: the EurekaLog outcome, or why the build could not run.</summary>
    Notes: TArray<string>;
    /// <summary>True when the build left the <c>.dproj</c> cut short, or it could not be checked, and it could not be put back:
    /// a note names it, and the IDE must not be told to read it again.</summary>
    ProjectFileDamaged: Boolean;
  end;

  /// <summary>Builds one project and reports the outcome.  Runs on a worker thread; must not raise.</summary>
  TProjectBuildFunc = reference to function( const AProject: TParallelProject; const ACancelled: TCancelCheck ): TProjectResult;

  /// <summary>Called on the co-ordinator's thread when a project starts building.</summary>
  TProjectStartedEvent = reference to procedure( AIndex: Integer );

  /// <summary>
  /// Called on the co-ordinator's thread when a project reaches a final state: succeeded, failed or skipped.
  /// For a skipped project the result holds only a note giving the reason.
  /// </summary>
  TProjectFinishedEvent = reference to procedure( AIndex: Integer; AState: TProjectState; const AResult: TProjectResult );

  /// <summary>
  /// The build co-ordinator.  Create it, assign the events, <c>Start</c> it, and free it when it has
  /// finished; freeing it earlier cancels the build and waits for the running projects to stop.
  /// </summary>
  /// <example>
  ///   <code>
  ///     var oBuild := TParallelBuild.Create( saPlan, 8, MSBuildAction( rSettings ) );
  ///     oBuild.OnFinished := procedure( AIndex: Integer; AState: TProjectState; const AResult: TProjectResult )
  ///       begin
  ///         // on the co-ordinator's thread: queue to the main thread before touching the UI
  ///       end;
  ///     oBuild.Start;
  ///   </code>
  /// </example>
  TParallelBuild = class( TThread )
  private
    /// <summary>The plan to build.</summary>
    FPlan: TArray<TParallelProject>;
    /// <summary>The most projects built at once.</summary>
    FMaxWorkers: Integer;
    /// <summary>Builds one project.</summary>
    FBuild: TProjectBuildFunc;
    /// <summary>Set when a worker finishes or the build is cancelled, to wake the co-ordinator.</summary>
    FWake: TEvent;
    /// <summary>Guards <c>FFinishedIndexes</c> and <c>FResults</c>.</summary>
    FLock: TCriticalSection;
    /// <summary>Plan indexes of the workers that have finished and not yet been collected.</summary>
    FFinishedIndexes: TList<Integer>;
    /// <summary>Each project's result, by plan index, written by its worker under <c>FLock</c>.</summary>
    FResults: TArray<TProjectResult>;
    /// <summary>The running workers, by plan index.</summary>
    FWorkers: TDictionary<Integer, TThread>;
    /// <summary>1 once <see cref="Cancel"/> has been called.</summary>
    FCancelFlag: Integer;
    /// <summary>The largest number of projects that were building at the same moment.</summary>
    FPeakRunning: Integer;
    /// <summary>Each project's final state, by plan index; valid once the thread has finished.</summary>
    FFinalStates: TArray<TProjectState>;
    /// <summary>Backing field for OnStarted.</summary>
    FOnStarted: TProjectStartedEvent;
    /// <summary>Backing field for OnFinished.</summary>
    FOnFinished: TProjectFinishedEvent;
    /// <summary>Called by a worker, on its own thread, when its project is done.</summary>
    /// <param name="AIndex">The plan index.</param>
    /// <param name="AResult">The outcome.</param>
    procedure WorkerDone( AIndex: Integer; const AResult: TProjectResult );
    /// <summary>Starts the worker for one project.  When Windows gives it no thread the project goes back to waiting while
    /// others run, since each that ends gives one back; with none running it has failed.</summary>
    /// <param name="ASchedule">The schedule to update.</param>
    /// <param name="AIndex">The plan index.</param>
    /// <returns>False when it was put back: start no other until a running one ends.</returns>
    function StartWorker( ASchedule: TParallelSchedule; AIndex: Integer ): Boolean;
    /// <summary>Tells the schedule that a project whose worker never ran has failed, and raises OnFinished.</summary>
    /// <param name="ASchedule">The schedule to update.</param>
    /// <param name="AIndex">The plan index.</param>
    /// <param name="AReason">Why it did not run, for its note.</param>
    procedure ReportNotRun( ASchedule: TParallelSchedule; AIndex: Integer; const AReason: string );
    /// <summary>Brings a build that broke off to an end: stops and joins the workers, and reports every project that has
    /// not been.</summary>
    /// <param name="ASchedule">The schedule to update.</param>
    /// <param name="AReported">Which skipped projects have been reported; updated.</param>
    procedure WindUp( ASchedule: TParallelSchedule; var AReported: TArray<Boolean> );
    /// <summary>Collects every finished worker, tells the schedule and raises OnFinished.</summary>
    /// <param name="ASchedule">The schedule to update.</param>
    procedure CollectFinished( ASchedule: TParallelSchedule );
    /// <summary>Raises OnFinished for each project the schedule has skipped since the last call.</summary>
    /// <param name="ASchedule">The schedule to read.</param>
    /// <param name="AReported">Which projects have been reported; updated.</param>
    procedure ReportSkipped( ASchedule: TParallelSchedule; var AReported: TArray<Boolean> );
    /// <summary>Reads a project's final state.</summary>
    /// <param name="AIndex">The plan index.</param>
    /// <returns>The state; <c>psWaiting</c> until the thread has finished.</returns>
    function GetFinalState( AIndex: Integer ): TProjectState;
  protected
    /// <summary>The co-ordinator loop.</summary>
    procedure Execute; override;
  public
    /// <summary>Creates the co-ordinator suspended; call <c>Start</c>.</summary>
    /// <param name="APlan">The plan, from <c>ParallelBuildCore.BuildPlan</c>.</param>
    /// <param name="AMaxWorkers">The most projects built at once.</param>
    /// <param name="ABuild">Builds one project; called on a worker thread.</param>
    constructor Create( const APlan: TArray<TParallelProject>; AMaxWorkers: Integer; const ABuild: TProjectBuildFunc );
    /// <summary>Cancels the build if it is still running, waits for it to stop, and frees it.</summary>
    destructor Destroy; override;
    /// <summary>Stops the build: nothing new starts, and running projects are told to stop.  Safe from any thread.</summary>
    procedure Cancel;
    /// <summary>True once <see cref="Cancel"/> has been called.  Safe from any thread.</summary>
    /// <returns>True when the build has been cancelled.</returns>
    function Cancelled: Boolean;
    /// <summary>The largest number of projects that were building at the same moment.</summary>
    property PeakRunning: Integer read FPeakRunning;
    /// <summary>Each project's final state, by plan index; valid once the thread has finished.</summary>
    property FinalStates[ AIndex: Integer ]: TProjectState read GetFinalState;
    /// <summary>Raised on the co-ordinator's thread when a project starts.  Assign before <c>Start</c>.</summary>
    property OnStarted: TProjectStartedEvent read FOnStarted write FOnStarted;
    /// <summary>Raised on the co-ordinator's thread when a project finishes or is skipped.  Assign before <c>Start</c>.</summary>
    property OnFinished: TProjectFinishedEvent read FOnFinished write FOnFinished;
  end;

  /// <summary>What <see cref="MSBuildAction"/> needs to build a project.</summary>
  TMSBuildSettings = record
    /// <summary>Full path of <c>MSBuild.exe</c>.</summary>
    MSBuildExe: string;
    /// <summary>The environment for the child processes, from <c>ParallelBuildCore.EnvironmentBlock</c>.</summary>
    EnvironmentBlock: string;
    /// <summary>The same environment as <c>NAME=value</c> lines, to expand macros in a project's output folder.</summary>
    Variables: TArray<string>;
    /// <summary>The user's "run EurekaLog" setting.</summary>
    RunEurekaLog: Boolean;
    /// <summary>The projects the user leaves out of the EurekaLog step ( <c>IsLeftOutOfEurekaLog</c> ).</summary>
    NoEurekaLogProjects: string;
    /// <summary>Full path of <c>ecc32.exe</c>; it need not exist.</summary>
    Ecc32Exe: string;
    /// <summary>The user's roaming application-data folder, to resolve a stub <c>.eof</c>.</summary>
    AppDataDir: string;
    /// <summary>The longest one <c>ecc32</c> run may take, in milliseconds ( <c>ECC32_LIMIT_MS</c> ).</summary>
    Ecc32LimitMs: Integer;
    /// <summary>How long a running <c>ecc32</c> may go on after a cancel, in milliseconds ( <c>ECC32_CANCEL_GRACE_MS</c> ).</summary>
    Ecc32CancelGraceMs: Integer;
  end;

const
  /// <summary>Time limit for one <c>ecc32</c> run: it takes seconds, so one still going after this hangs on something.</summary>
  ECC32_LIMIT_MS = 5 * 60 * 1000;
  /// <summary>
  /// How long <c>ecc32</c> may go on after a cancel.  It rewrites the built file in place, so it is given time to
  /// finish; stopped after that, the file is deleted.
  /// </summary>
  ECC32_CANCEL_GRACE_MS = 15 * 1000;
  /// <summary>Time limit for <c>rsvars.bat</c>, which only sets variables: the IDE waits for it when it closes.</summary>
  RSVARS_LIMIT_MS = 30 * 1000;

/// <summary>
/// Runs a process with no window, captures what it prints, and waits for it to end.  A cancel kills the
/// process and every process it started, and waits until they have all ended ( ten seconds at most ); after a
/// normal end, a program it left running goes on ( what a build event
/// starts goes on after the IDE's own build too ), but what that one prints from then on is lost.
/// </summary>
/// <param name="ACommandLine">The full command line, program first.</param>
/// <param name="AWorkDir">The working folder; empty means the caller's.</param>
/// <param name="AEnvironmentBlock">The environment block; empty means the caller's environment.</param>
/// <param name="ACancelled">Polled while the process runs; may be nil.</param>
/// <param name="AUnicodeOutput">True when the process writes UTF-16 ( <c>cmd /u</c> ); otherwise the OEM code page is assumed.</param>
/// <returns>
/// The outcome.  When the process cannot be created, <c>Started</c> is False and <c>OSError</c> holds the
/// Windows error; nothing is raised.
/// </returns>
function RunCaptured( const ACommandLine, AWorkDir, AEnvironmentBlock: string; const ACancelled: TCancelCheck;
  AUnicodeOutput: Boolean = False ): TProcessResult;

/// <summary>Runs <c>rsvars.bat</c> and returns the environment it sets up, for the build's child processes.</summary>
/// <param name="ARsVarsBat">Full path of the IDE's <c>bin\rsvars.bat</c>.</param>
/// <param name="AVariables">Receives the environment as <c>NAME=VALUE</c> strings.</param>
/// <param name="AError">Receives the reason when the result is False.</param>
/// <param name="ALimitMs">How long it may take, in milliseconds; it is stopped after that.</param>
/// <returns>True when the environment was read and names <c>FrameworkDir</c>.</returns>
function CaptureEnvironment( const ARsVarsBat: string; out AVariables: TArray<string>; out AError: string;
  ALimitMs: Integer = RSVARS_LIMIT_MS ): Boolean;

/// <summary>
/// Returns the function that builds one project for real: MSBuild, then EurekaLog's <c>ecc32</c> on the
/// output when <c>ParallelBuildCore.ShouldRunEurekaLog</c> says so and <c>ecc32.exe</c> is installed.  When MSBuild is stopped,
/// or fails, and leaves the <c>.dproj</c> cut short, the file is put back as it was before the build.
/// </summary>
/// <param name="ASettings">Where MSBuild and <c>ecc32</c> are, and the environment to give them.</param>
/// <returns>A function for <see cref="TParallelBuild.Create"/>.  It never raises: a failure is reported in the result.</returns>
function MSBuildAction( const ASettings: TMSBuildSettings ): TProjectBuildFunc;

implementation

uses
  Winapi.Windows,
  System.IOUtils, System.DateUtils, System.Diagnostics, System.Math, ChildProcessJob, AtomicFileReplace;

type
  /// <summary>What Windows tells of a job ( <c>JOBOBJECT_BASIC_ACCOUNTING_INFORMATION</c>, not declared by Winapi.Windows ).
  /// </summary>
  TJobAccounting    = record
    /// <summary>The processor time used, by kind, in units of 100 ns.</summary>
    TotalUserTime, TotalKernelTime, ThisPeriodTotalUserTime, ThisPeriodTotalKernelTime: Int64;
    /// <summary>Page faults, and how many processes have ever been in the job.</summary>
    TotalPageFaultCount, TotalProcesses: DWORD;
    /// <summary>How many processes are in the job and have not ended.</summary>
    ActiveProcesses: DWORD;
    /// <summary>How many processes a limit of the job has ended.</summary>
    TotalTerminatedProcesses: DWORD;
  end;

  /// <summary>Builds one project on its own thread and hands the result to the co-ordinator.</summary>
  TProjectWorker = class( TThread )
  private
    /// <summary>The co-ordinator.</summary>
    FOwner: TParallelBuild;
    /// <summary>The plan index of the project.</summary>
    FIndex: Integer;
  protected
    /// <summary>Runs the build function and reports the result; an exception becomes a failed result.</summary>
    procedure Execute; override;
  public
    /// <summary>Creates the worker suspended.</summary>
    /// <param name="AOwner">The co-ordinator.</param>
    /// <param name="AIndex">The plan index of the project to build.</param>
    constructor Create( AOwner: TParallelBuild; AIndex: Integer );
  end;

{ Process launching }

/// <summary>Moves what is waiting in a pipe into a stream, without blocking.</summary>
/// <param name="APipe">The read end of the pipe.</param>
/// <param name="ATarget">Receives the bytes.</param>
/// <remarks>Only what was there at the call: a program the child left running can hold the pipe and write without end.
/// Once the child has ended, that is still everything the child wrote.</remarks>
procedure DrainPipe( APipe: THandle; ATarget: TStream );
var
  naBuffer          : array[ 0..8191 ] of Byte;
  iAvailable, iRead : DWORD;
begin

  if not PeekNamedPipe( APipe, nil, 0, nil, @iAvailable, nil ) then Exit;

  while iAvailable > 0 do
  begin
    if ( not ReadFile( APipe, naBuffer, Min( iAvailable, SizeOf( naBuffer ) ), iRead, nil ) ) or ( iRead = 0 ) then Break;
    ATarget.WriteBuffer( naBuffer, iRead );
    Dec( iAvailable, iRead );
  end;

end;

/// <summary>Decodes captured process output.</summary>
/// <param name="ABytes">The bytes captured.</param>
/// <param name="AUnicode">True for UTF-16, False for the OEM code page.</param>
/// <returns>The text.</returns>
function DecodeOutput( const ABytes: TBytes; AUnicode: Boolean ): string;
begin

  if AUnicode then Exit( TEncoding.Unicode.GetString( ABytes ) );

  var oEncoding := TEncoding.GetEncoding( GetOEMCP );
  try
    Result := oEncoding.GetString( ABytes );
  finally
    oEncoding.Free;
  end;

end;

/// <summary>Waits until every process of a job told to end has ended: <c>TerminateJobObject</c> does not, and until then one can
/// still hold a file open.</summary>
/// <param name="AJob">The job.</param>
procedure WaitForJobToEnd( AJob: THandle );
const
  // One stuck in a driver may never end; the build must
  cLimitMs          = 10 * 1000;
var
  rAccounting       : TJobAccounting;
begin

  var oWatch := TStopwatch.StartNew;

  while QueryInformationJobObject( AJob, JobObjectBasicAccountingInformation, @rAccounting, SizeOf( rAccounting ), nil ) and
    ( rAccounting.ActiveProcesses > 0 ) and ( oWatch.ElapsedMilliseconds < cLimitMs ) do
    Sleep( 10 );

end;

function RunCaptured( const ACommandLine, AWorkDir, AEnvironmentBlock: string; const ACancelled: TCancelCheck;
  AUnicodeOutput: Boolean ): TProcessResult;
var
  rSecurity         : TSecurityAttributes;
  hRead, hWrite, hNul: THandle;
  rChild            : TChildInJob;
begin

  Result := Default( TProcessResult );
  rSecurity := Default( TSecurityAttributes );
  rSecurity.nLength := SizeOf( rSecurity );

  // A roomy buffer: the default 4 KB, drained once per wait, would hold a chatty compiler back.
  if not CreatePipe( hRead, hWrite, @rSecurity, 1024 * 1024 ) then
  begin
    Result.OSError := Winapi.Windows.GetLastError;
    Exit;
  end;

  hNul := CreateFile( 'NUL', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE, @rSecurity, OPEN_EXISTING, 0, 0 );

  // In a job that kills its processes when closed: a cancel takes MSBuild's own children ( dcc ) with it.
  try
    try
      rChild := StartChildInJob( ACommandLine, AWorkDir, AEnvironmentBlock, hNul, hWrite, hWrite );
    except
      on E: EChildProcessError do
      begin
        Result.OSError := E.ErrorCode;
        CloseHandle( hRead );
        Exit;
      end;
    else
      CloseHandle( hRead );
      raise;
    end;
  finally
    // The child has its own copies; ours must go, or the pipe never empties.
    CloseHandle( hWrite );
    if hNul <> INVALID_HANDLE_VALUE then CloseHandle( hNul );
  end;

  Result.Started := True;

  var oCaptured := TBytesStream.Create;
  try
    while True do
    begin
      var iWait := WaitForSingleObject( rChild.Process, 50 );
      DrainPipe( hRead, oCaptured );
      if iWait <> WAIT_TIMEOUT then Break;
      // One that ended while the question was asked is finished, not cut off
      if ( not Result.Cancelled ) and Assigned( ACancelled ) and ACancelled() and
        ( WaitForSingleObject( rChild.Process, 0 ) = WAIT_TIMEOUT ) then
      begin
        Result.Cancelled := True;
        TerminateJobObject( rChild.Job, 1 );
      end;
    end;

    GetExitCodeProcess( rChild.Process, Result.ExitCode );
    Result.Output := DecodeOutput( Copy( oCaptured.Bytes, 0, oCaptured.Size ), AUnicodeOutput );
    if Result.Cancelled then
      WaitForJobToEnd( rChild.Job )
    else
      LetJobOutliveClosing( rChild.Job );
  finally
    oCaptured.Free;
    CloseHandle( rChild.Job );
    CloseHandle( rChild.Process );
    CloseHandle( hRead );
  end;

end;

function CaptureEnvironment( const ARsVarsBat: string; out AVariables: TArray<string>; out AError: string;
  ALimitMs: Integer ): Boolean;
begin

  AVariables := [];
  AError     := '';

  if not FileExists( ARsVarsBat ) then
  begin
    AError := 'rsvars.bat was not found at ' + ARsVarsBat;
    Exit( False );
  end;

  var sComSpec := GetEnvironmentVariable( 'ComSpec' );

  if sComSpec = '' then sComSpec := 'cmd.exe';

  // /u makes set print UTF-16, so no variable is damaged by the OEM code page; /s keeps the inner quotes.
  var oWatch := TStopwatch.StartNew;
  var rRun := RunCaptured( QuoteArgument( sComSpec ) + ' /d /u /s /c ""' + ARsVarsBat + '" && set"', '', '',
    function: Boolean
    begin
      Result := oWatch.ElapsedMilliseconds > ALimitMs;
    end, True );

  if not rRun.Started then
    AError := 'the command processor could not be started: ' + SysErrorMessage( rRun.OSError )
  else if rRun.Cancelled then
    AError := 'rsvars.bat did not end in time'
  else if rRun.ExitCode <> 0 then
    AError := Format( 'rsvars.bat ended with exit code %d', [ rRun.ExitCode ] )
  else
  begin
    AVariables := ParseSetOutput( rRun.Output );
    if EnvironmentValue( AVariables, 'FrameworkDir' ) = '' then
      AError := 'rsvars.bat did not set FrameworkDir, so MSBuild cannot be found';
  end;

  Result := AError = '';

end;

{ The real build action }

/// <summary>Deletes a file a process just killed was writing; the process may hold it for a moment longer.</summary>
/// <param name="AFileName">The file.</param>
/// <returns>True when it is gone.</returns>
function DeleteUnfinishedFile( const AFileName: string ): Boolean;
begin

  var oWatch := TStopwatch.StartNew;

  repeat
    Result := System.SysUtils.DeleteFile( AFileName ) or not FileExists( AFileName );
    if not Result then Sleep( 50 );
  until Result or ( oWatch.ElapsedMilliseconds > 2000 );

end;

/// <summary>Reads a file another program may hold for a moment.</summary>
/// <param name="AFileName">The file.</param>
/// <param name="ABytes">Receives its bytes.</param>
/// <param name="AError">Receives the reason when the result is False.</param>
/// <returns>False when it could not be read, or was not there, for two seconds.</returns>
function TryReadFile( const AFileName: string; out ABytes: TBytes; out AError: string ): Boolean;
begin

  var oWatch := TStopwatch.StartNew;

  while True do
  begin
    ABytes := nil;
    AError := 'it is not there';
    if FileExists( AFileName ) then
      try
        ABytes := TFile.ReadAllBytes( AFileName );
        AError := '';
        Exit( True );
      except
        on E: EInOutError do AError := E.Message;
        on E: EStreamError do AError := E.Message;
      end;
    if oWatch.ElapsedMilliseconds > 2000 then Exit( False );
    Sleep( 50 );
  end;

end;

/// <summary>Writes a project file's bytes in one step.</summary>
/// <param name="AFileName">The file; it need not exist.</param>
/// <param name="ABytes">The bytes.</param>
/// <param name="AError">Receives the reason when the result is False.</param>
/// <returns>False when it could not be written; the file is then unchanged.</returns>
function TryWriteFile( const AFileName: string; const ABytes: TBytes; out AError: string ): Boolean;
begin

  AError := '';
  var naBytes := ABytes;

  try
    WriteFileAtomically( AFileName,
      procedure( ATempName: string )
      begin
        TFile.WriteAllBytes( ATempName, naBytes );
      end );
  except
    on E: EInOutError do AError := E.Message;
    on E: EStreamError do AError := E.Message;
  end;

  Result := AError = '';

end;

/// <summary>Puts a project file back when the build that was stopped, or failed, left it cut short.  MSBuild saves the new
/// build number into the file in place, so one ended at that moment leaves it empty or broken off.  Whatever stood in the file
/// is kept beside it, in case it was no cut file but another program's.  Call it once every process of the build has ended.
/// </summary>
/// <param name="AFileName">The <c>.dproj</c>.</param>
/// <param name="ABefore">Its bytes from before the build.</param>
/// <param name="AResult">The project's result; what was done, or could not be, is added to its notes.</param>
procedure PutCutProjectFileBack( const AFileName: string; const ABefore: TBytes; var AResult: TProjectResult );
var
  naNow             : TBytes;
  sError            : string;
begin

  if not TryReadFile( AFileName, naNow, sError ) then
  begin
    AResult.ProjectFileDamaged := True;
    AResult.Notes := AResult.Notes + [ 'PROJECT FILE NOT CHECKED: ' + AFileName + ' could not be read ( ' + sError +
      ' ); the build may have left it cut short, so look at it before you close the project' ];
    Exit;
  end;

  if not ProjectSaveBrokeOff( ABefore, naNow ) then Exit;

  var sFound := AFileName + '.after-build';
  if ( ( naNow = nil ) or TryWriteFile( sFound, naNow, sError ) ) and TryWriteFile( AFileName, ABefore, sError ) then
  begin
    var sBack := 'the project file was not whole when the build ended, so ' + ExtractFileName( AFileName ) +
      ' was put back as it was before the build';
    if naNow <> nil then sBack := sBack + '; what stood in it is kept in ' + sFound;
    AResult.Notes := AResult.Notes + [ sBack ];
    Exit;
  end;

  AResult.ProjectFileDamaged := True;
  var sNote := 'PROJECT FILE DAMAGED: ' + AFileName + ' was cut short when the build ended, and could not be put back ( ' + sError + ' ).  ';
  var sCopy := AFileName + '.before-build';
  if TryWriteFile( sCopy, ABefore, sError ) then
    sNote := sNote + 'The file as it was before the build is ' + sCopy + ': copy it over the damaged one'
  else
    sNote := sNote + 'Restore it from your backup or version control before you close the project';
  AResult.Notes := AResult.Notes + [ sNote ];

end;

/// <summary>Picks the file a build has just written from the names it can have.</summary>
/// <param name="AFiles">The names, from <c>ProjectOutputFiles</c>.</param>
/// <returns>The newest one on disk, or an empty string when there is none.</returns>
function NewestFile( const AFiles: TArray<string> ): string;
var
  dtFile            : TDateTime;
begin

  Result := '';
  var dtNewest: TDateTime := 0;

  for var sFile in AFiles do
    if FileAge( sFile, dtFile ) and ( ( Result = '' ) or ( dtFile > dtNewest ) ) then
    begin
      Result   := sFile;
      dtNewest := dtFile;
    end;

end;

/// <summary>Whether a file was written by the build that started at a time: MSBuild writes the file again on every build,
/// so an older one is not this build's.</summary>
/// <param name="AFileName">The file; it exists.</param>
/// <param name="ABuildStart">When the build was started.</param>
/// <returns>True when it was.</returns>
function WrittenByBuild( const AFileName: string; const ABuildStart: TDateTime ): Boolean;
const
  // A file system can keep times in steps of two seconds
  cFileTimeStep     = 2;
begin

  Result := TFile.GetLastWriteTime( AFileName ) >= IncSecond( ABuildStart, -cFileTimeStep );

end;

/// <summary>Whether a project's output is due for <c>ecc32</c>, the user's list of projects left out aside.</summary>
/// <param name="ASettings">The user's "run EurekaLog" setting.</param>
/// <param name="AProject">The project.</param>
/// <param name="ADprojText">The text of its <c>.dproj</c>.</param>
/// <param name="ASource">Receives the text of its main source; empty when there is none.</param>
/// <returns>True when it is.</returns>
function EurekaLogIsDue( const ASettings: TMSBuildSettings; const AProject: TParallelProject; const ADprojText: string;
  out ASource: string ): Boolean;
begin

  ASource := '';
  var sMainSource := DprojMainSource( AProject.FileName, ADprojText );
  if FileExists( sMainSource ) then ASource := TFile.ReadAllText( sMainSource );

  Result := ShouldRunEurekaLog( ASettings.RunEurekaLog, AProject.Config, AProject.Kind,
    FileExists( ChangeFileExt( AProject.FileName, '.eof' ) ), IsDUnitXRunner( ASource ) );

end;

/// <summary>Warns, after a cancel, of a file the build wrote and <c>ecc32</c> never saw: it looks finished and has no
/// EurekaLog.  Says nothing where <c>ecc32</c> would not have run.</summary>
/// <param name="ASettings">Where <c>ecc32</c> is, and the environment.</param>
/// <param name="AProject">The project cancelled.</param>
/// <param name="ADprojText">The text of its <c>.dproj</c>.</param>
/// <param name="ABuildStart">When its build was started.</param>
/// <param name="AResult">The project's result; updated.</param>
procedure NoteFileWithoutEurekaLog( const ASettings: TMSBuildSettings; const AProject: TParallelProject;
  const ADprojText: string; const ABuildStart: TDateTime; var AResult: TProjectResult );
var
  sSource           : string;
begin

  if not EurekaLogIsDue( ASettings, AProject, ADprojText, sSource ) then Exit;

  if IsLeftOutOfEurekaLog( AProject.FileName, ASettings.NoEurekaLogProjects ) or not FileExists( ASettings.Ecc32Exe ) then Exit;

  var sOutputFile := NewestFile( ProjectOutputFiles( AProject.FileName, ADprojText, sSource, AProject.Config,
    AProject.Platform, AProject.Kind, ASettings.Variables ) );

  if ( sOutputFile <> '' ) and WrittenByBuild( sOutputFile, ABuildStart ) then
    AResult.Notes := AResult.Notes + [ 'EurekaLog: not run - do not deploy ' + ExtractFileName( sOutputFile ) ];

end;

/// <summary>Deletes the <c>.eldbg</c> files <c>ecc32</c> leaves, also when it failed or was stopped: one switches
/// EurekaLog on in a service even without injection.  One that stays is named in a note.</summary>
/// <param name="AProjectFile">The project's <c>.dproj</c>.</param>
/// <param name="AOutputFile">The file given to <c>ecc32</c>.</param>
/// <param name="AResult">The project's result; updated.</param>
procedure DeleteEldbgFiles( const AProjectFile, AOutputFile: string; var AResult: TProjectResult );
begin

  var saEldbg: TArray<string> := [ ChangeFileExt( AOutputFile, '.eldbg' ) ];
  var sBesideProject := ChangeFileExt( AProjectFile, '.eldbg' );
  if not SameText( sBesideProject, saEldbg[ 0 ] ) then saEldbg := saEldbg + [ sBesideProject ];

  for var sEldbg in saEldbg do
    if FileExists( sEldbg ) and not System.SysUtils.DeleteFile( sEldbg ) then
      AResult.Notes := AResult.Notes + [ 'EurekaLog: delete ' + sEldbg + ' yourself, it could not be deleted ( ' +
        SysErrorMessage( Winapi.Windows.GetLastError ) + ' ); it switches EurekaLog on in a service' ];

end;

/// <summary>Runs <c>ecc32</c> on a project's output and records the outcome in the result.</summary>
/// <param name="ASettings">Where <c>ecc32</c> is, and the environment.</param>
/// <param name="AProject">The project just built.</param>
/// <param name="ADprojText">The text of its <c>.dproj</c>.</param>
/// <param name="ABuildStart">When its build was started.</param>
/// <param name="ACancelled">The cancel check.</param>
/// <param name="AResult">The project's result; updated.</param>
procedure RunEurekaLogStep( const ASettings: TMSBuildSettings; const AProject: TParallelProject; const ADprojText: string;
  const ABuildStart: TDateTime; const ACancelled: TCancelCheck; var AResult: TProjectResult );
var
  sSource           : string;
begin

  if not EurekaLogIsDue( ASettings, AProject, ADprojText, sSource ) then Exit;

  if IsLeftOutOfEurekaLog( AProject.FileName, ASettings.NoEurekaLogProjects ) then
  begin
    AResult.Notes := AResult.Notes + [ 'EurekaLog: left out, as the options say' ];
    Exit;
  end;

  if not FileExists( ASettings.Ecc32Exe ) then
  begin
    // Not a failure: a project can carry a .eof on a machine that has no EurekaLog.
    AResult.Notes := AResult.Notes + [ 'EurekaLog: not post-processed, ecc32.exe was not found at ' + ASettings.Ecc32Exe ];
    Exit;
  end;

  var saOutputFiles := ProjectOutputFiles( AProject.FileName, ADprojText, sSource, AProject.Config, AProject.Platform,
    AProject.Kind, ASettings.Variables );
  var sOutputFile   := NewestFile( saOutputFiles );

  if sOutputFile = '' then
  begin
    AResult.Succeeded := False;
    AResult.Notes     := AResult.Notes + [ 'EurekaLog: FAILED, the built file was not found at ' + string.Join( ' or ', saOutputFiles ) ];
    Exit;
  end;

  if not WrittenByBuild( sOutputFile, ABuildStart ) then
  begin
    // The real output went where the .dproj does not say ( an option set, an imported file )
    AResult.Succeeded := False;
    AResult.Notes     := AResult.Notes + [ 'EurekaLog: FAILED, this build did not write ' + sOutputFile +
      ', so the file it did write has no EurekaLog' ];
    Exit;
  end;

  var sEofFile := ChangeFileExt( AProject.FileName, '.eof' );
  var sProfile := EurekaLogProfilePath( TFile.ReadAllText( sEofFile ), sEofFile, ASettings.AppDataDir );
  var iLimitMs := ASettings.Ecc32LimitMs;
  var iGraceMs := ASettings.Ecc32CancelGraceMs;
  var iCancelledAt: Int64 := -1;
  var oWatch   := TStopwatch.StartNew;
  var rRun     := RunCaptured( Ecc32CommandLine( ASettings.Ecc32Exe, AProject.FileName, sOutputFile, sProfile ),
    ExtractFileDir( AProject.FileName ), ASettings.EnvironmentBlock,
    function: Boolean
    begin
      var iElapsed := oWatch.ElapsedMilliseconds;
      if ( iCancelledAt < 0 ) and Assigned( ACancelled ) and ACancelled( ) then iCancelledAt := iElapsed;
      Result := ( iElapsed >= iLimitMs ) or ( ( iCancelledAt >= 0 ) and ( iElapsed - iCancelledAt >= iGraceMs ) );
    end );

  AResult.Output    := AResult.Output + sLineBreak + rRun.Output;

  if not rRun.Started then
  begin
    AResult.Succeeded := False;
    AResult.Notes     := AResult.Notes + [ 'EurekaLog: FAILED, ecc32 could not be started: ' + SysErrorMessage( rRun.OSError ) ];
  end
  else if rRun.Cancelled then
  begin
    // Stopped while it rewrote the file in place: whatever is there must not pass for a build
    AResult.Succeeded := False;
    AResult.Cancelled := iCancelledAt >= 0;
    var sNote := Format( 'EurekaLog: FAILED, ecc32 was stopped after %.1f s; ', [ oWatch.ElapsedMilliseconds / 1000 ] );
    if AResult.Cancelled then sNote := 'EurekaLog: cancelled, ecc32 was stopped; ';
    if DeleteUnfinishedFile( sOutputFile ) then
      sNote := sNote + 'the unfinished ' + ExtractFileName( sOutputFile ) + ' was deleted'
    else
      sNote := sNote + 'DO NOT DEPLOY the unfinished ' + sOutputFile + ', which could not be deleted';
    AResult.Notes := AResult.Notes + [ sNote ];
  end
  else if rRun.ExitCode <> 0 then
  begin
    AResult.Succeeded := False;
    AResult.Notes     := AResult.Notes + [ Format( 'EurekaLog: FAILED ( ecc32 exit code %d ) - do not deploy %s',
      [ rRun.ExitCode, ExtractFileName( sOutputFile ) ] ) ];
  end
  else
    AResult.Notes := AResult.Notes + [ 'EurekaLog: post-processed' ];

  if rRun.Started then DeleteEldbgFiles( AProject.FileName, sOutputFile, AResult );

end;

function MSBuildAction( const ASettings: TMSBuildSettings ): TProjectBuildFunc;
begin

  var rSettings := ASettings;

  Result :=
    function( const AProject: TParallelProject; const ACancelled: TCancelCheck ): TProjectResult
    begin
      Result := Default( TProjectResult );
      var oWatch  := TStopwatch.StartNew;
      var naDproj : TBytes := nil;     // held only until the file has been checked
      try
        var sDprojText := TFile.ReadAllText( AProject.FileName );
        naDproj        := TFile.ReadAllBytes( AProject.FileName );
        var dtStart    := Now;
        var rRun := RunCaptured( MSBuildCommandLine( rSettings.MSBuildExe, AProject.FileName, AProject.Config, AProject.Platform ),
          ExtractFileDir( AProject.FileName ), rSettings.EnvironmentBlock, ACancelled );
        Result.Output      := rRun.Output;
        Result.Cancelled   := rRun.Cancelled;
        Result.Diagnostics := ParseBuildOutput( rRun.Output );
        if not rRun.Started then
          Result.Notes := [ 'MSBuild could not be started: ' + SysErrorMessage( rRun.OSError ) ]
        else if rRun.Cancelled then
          Result.Notes := [ 'cancelled: its output may be incomplete, build it again before you use it' ]
        else
        begin
          Result.Succeeded := ( rRun.ExitCode = 0 ) and not HasErrors( Result.Diagnostics );
          if ( not Result.Succeeded ) and not HasErrors( Result.Diagnostics ) then
            Result.Notes := [ Format( 'MSBuild ended with exit code %d', [ rRun.ExitCode ] ) ];
        end;
        // An MSBuild ended from outside ( Task Manager ) looks like one that failed
        if rRun.Started and ( rRun.Cancelled or ( rRun.ExitCode <> 0 ) ) then
          PutCutProjectFileBack( AProject.FileName, naDproj, Result );
        naDproj := nil;
        if Result.Succeeded and Assigned( ACancelled ) and ACancelled( ) then
        begin
          // Cancelled between the two steps: the file is built but not post-processed, so it is not a success.
          Result.Succeeded := False;
          Result.Cancelled := True;
          Result.Notes     := [ 'cancelled' ];
        end;
        if Result.Cancelled then NoteFileWithoutEurekaLog( rSettings, AProject, sDprojText, dtStart, Result );
        if Result.Succeeded then RunEurekaLogStep( rSettings, AProject, sDprojText, dtStart, ACancelled, Result );
      except
        on E: Exception do
        begin
          Result.Succeeded := False;
          Result.Notes     := Result.Notes + [ E.ClassName + ': ' + E.Message ];
          if naDproj <> nil then PutCutProjectFileBack( AProject.FileName, naDproj, Result );
        end;
      end;
      Result.ElapsedMs := oWatch.ElapsedMilliseconds;
    end;

end;

{ TProjectWorker }

constructor TProjectWorker.Create( AOwner: TParallelBuild; AIndex: Integer );
begin

  inherited Create( True );

  FreeOnTerminate := False;   // the co-ordinator joins and frees it
  FOwner := AOwner;
  FIndex := AIndex;

end;

procedure TProjectWorker.Execute;
var
  rResult           : TProjectResult;
begin

  var oOwner := FOwner;

  try
    rResult := oOwner.FBuild( oOwner.FPlan[ FIndex ],
      function: Boolean
      begin
        Result := oOwner.Cancelled;
      end );
  except
    on E: Exception do
    begin
      rResult       := Default( TProjectResult );
      rResult.Notes := [ E.ClassName + ': ' + E.Message ];
    end;
  end;

  FOwner.WorkerDone( FIndex, rResult );

end;

{ TParallelBuild }

constructor TParallelBuild.Create( const APlan: TArray<TParallelProject>; AMaxWorkers: Integer; const ABuild: TProjectBuildFunc );
begin

  inherited Create( True );

  FreeOnTerminate  := False;
  FPlan            := APlan;
  FMaxWorkers      := AMaxWorkers;
  FBuild           := ABuild;
  FWake            := TEvent.Create( nil, False, False, '' );
  FLock            := TCriticalSection.Create;
  FFinishedIndexes := TList<Integer>.Create;
  FWorkers         := TDictionary<Integer, TThread>.Create;
  SetLength( FResults, Length( FPlan ) );
  SetLength( FFinalStates, Length( FPlan ) );

end;

destructor TParallelBuild.Destroy;
begin

  // Without this, freeing a running build would wait for every project to build to the end.
  Cancel;

  inherited Destroy;   // Terminate + WaitFor: Execute has joined every worker by the time it returns

  FWorkers.Free;
  FFinishedIndexes.Free;
  FLock.Free;
  FWake.Free;

end;

procedure TParallelBuild.Cancel;
begin

  TInterlocked.Exchange( FCancelFlag, 1 );

  if Assigned( FWake ) then FWake.SetEvent;

end;

function TParallelBuild.Cancelled: Boolean;
begin

  Result := TInterlocked.CompareExchange( FCancelFlag, 0, 0 ) = 1;

end;

function TParallelBuild.GetFinalState( AIndex: Integer ): TProjectState;
begin

  Result := FFinalStates[ AIndex ];

end;

procedure TParallelBuild.WorkerDone( AIndex: Integer; const AResult: TProjectResult );
begin

  FLock.Enter;
  try
    FResults[ AIndex ] := AResult;
    FFinishedIndexes.Add( AIndex );
  finally
    FLock.Leave;
  end;

  FWake.SetEvent;

end;

function TParallelBuild.StartWorker( ASchedule: TParallelSchedule; AIndex: Integer ): Boolean;
begin

  Result := True;
  var oWorker: TProjectWorker := nil;
  var bStarted := False;
  try
    try
      oWorker := TProjectWorker.Create( Self, AIndex );
      FWorkers.Add( AIndex, oWorker );
      FPeakRunning := Max( FPeakRunning, FWorkers.Count );
      if Assigned( FOnStarted ) then FOnStarted( AIndex );
      oWorker.Start;
      bStarted := True;
    finally
      // One that never ran must not stay among the workers: waiting for it would never end
      if not bStarted then
      begin
        FWorkers.Remove( AIndex );
        oWorker.Free;
      end;
    end;
  except
    on E: EThread do
      if FWorkers.Count > 0 then
      begin
        ASchedule.PutBack( AIndex );
        Result := False;
      end
      else
        ReportNotRun( ASchedule, AIndex, 'could not be started: ' + E.Message );
  end;

end;

procedure TParallelBuild.ReportNotRun( ASchedule: TParallelSchedule; AIndex: Integer; const AReason: string );
begin

  ASchedule.Finished( AIndex, False );
  var rResult := Default( TProjectResult );
  rResult.Notes := [ AReason ];
  if Assigned( FOnFinished ) then FOnFinished( AIndex, ASchedule.States[ AIndex ], rResult );

end;

procedure TParallelBuild.WindUp( ASchedule: TParallelSchedule; var AReported: TArray<Boolean> );
begin

  Cancel;
  for var oWorker in FWorkers.Values do
    oWorker.WaitFor;
  CollectFinished( ASchedule );
  for var iI := 0 to High( FPlan ) do
    if ASchedule.States[ iI ] = psRunning then ReportNotRun( ASchedule, iI, 'not built: the build broke off' );
  ASchedule.CancelWaiting( 'not built: the build broke off' );
  ReportSkipped( ASchedule, AReported );

end;

procedure TParallelBuild.CollectFinished( ASchedule: TParallelSchedule );
var
  naFinished        : TArray<Integer>;
begin

  FLock.Enter;
  try
    naFinished := FFinishedIndexes.ToArray;
    FFinishedIndexes.Clear;
  finally
    FLock.Leave;
  end;

  for var iIndex in naFinished do
  begin
    var oWorker: TThread;
    if not FWorkers.TryGetValue( iIndex, oWorker ) then Continue; // joined before an event raised
    oWorker.WaitFor;
    oWorker.Free;
    FWorkers.Remove( iIndex );
  end;

  // Reported once every worker is joined and every result is recorded, so an event that raises leaves no worker behind and
  // no finished project looks as if it had not been built.  A worker that has ended no longer writes its result.
  for var iIndex in naFinished do
    if ASchedule.States[ iIndex ] = psRunning then ASchedule.Finished( iIndex, FResults[ iIndex ].Succeeded );
  if not Assigned( FOnFinished ) then Exit;
  for var iI := 0 to High( naFinished ) do
  begin
    var bReported := False;
    try
      FOnFinished( naFinished[ iI ], ASchedule.States[ naFinished[ iI ] ], FResults[ naFinished[ iI ] ] );
      bReported := True;
    finally
      if not bReported then
      begin
        // WindUp collects again, and reports those after it
        FLock.Enter;
        try
          FFinishedIndexes.InsertRange( 0, Copy( naFinished, iI + 1, MaxInt ) );
        finally
          FLock.Leave;
        end;
      end;
    end;
  end;

end;

procedure TParallelBuild.ReportSkipped( ASchedule: TParallelSchedule; var AReported: TArray<Boolean> );
begin

  for var iI := 0 to High( FPlan ) do
    if ( ASchedule.States[ iI ] = psSkipped ) and ( not AReported[ iI ] ) then
    begin
      AReported[ iI ] := True;
      var rResult := Default( TProjectResult );
      rResult.Notes := [ ASchedule.SkipReasons[ iI ] ];
      if Assigned( FOnFinished ) then FOnFinished( iI, psSkipped, rResult );
    end;

end;

procedure TParallelBuild.Execute;
var
  baReported        : TArray<Boolean>;
begin

  NameThreadForDebugging( 'DDevExtensions parallel build' );
  SetLength( baReported, Length( FPlan ) );

  var oSchedule := TParallelSchedule.Create( FPlan, FMaxWorkers );
  try
    try
      while True do
      begin
        if Cancelled then oSchedule.CancelWaiting( 'not built: the build was cancelled' );

        var iNext := oSchedule.NextToStart;
        while iNext >= 0 do
        begin
          if not StartWorker( oSchedule, iNext ) then Break;
          iNext := oSchedule.NextToStart;
        end;

        ReportSkipped( oSchedule, baReported );
        if oSchedule.Done then Break;

        FWake.WaitFor( INFINITE );
        CollectFinished( oSchedule );
      end;
    finally
      try
        // Only when something above raised; an event that did may leave the last projects finished but not reported.  A
        // worker still adding to the list keeps the schedule from being done, so no lock is needed to look.
        if not oSchedule.Done or ( FFinishedIndexes.Count > 0 ) then WindUp( oSchedule, baReported );
      finally
        for var iI := 0 to High( FPlan ) do
          FFinalStates[ iI ] := oSchedule.States[ iI ];
      end;
    end;
  finally
    oSchedule.Free;
  end;

end;

end.
