{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ChildProcessJob;

/// <summary>Starting a child process inside a kill-on-close job: the one implementation the Console and Parallel
/// Build use ( 2026-12-15: Parallel Build's copy ignored a failed job setting, a failed resume and a failed job
/// assignment, and let the child inherit every inheritable handle of the IDE ).  And a running process's executable.
/// </summary>
/// <remarks>RTL only, so the test suite links it.</remarks>

interface

uses
  Winapi.Windows, System.SysUtils;

type
  /// <summary>A step of starting a child process failed; nothing is left running.</summary>
  EChildProcessError = class( Exception )
  private
    /// <summary>The Windows error of the step that failed.</summary>
    FErrorCode: DWORD;
  public
    /// <summary>Makes the error.</summary>
    /// <param name="AAction">The Windows call that failed.</param>
    /// <param name="AErrorCode">Its Windows error.</param>
    constructor CreateStep( const AAction: string; AErrorCode: DWORD );
    /// <summary>The Windows error of the step that failed.</summary>
    property ErrorCode: DWORD read FErrorCode;
  end;

  /// <summary>A started child: the caller owns both handles and closes them.</summary>
  TChildInJob = record
    /// <summary>The child process.</summary>
    Process: THandle;
    /// <summary>The job it runs in; closing it ends the child and everything the child started.</summary>
    Job: THandle;
  end;

/// <summary>
/// Starts a program, with no window, inside a new job that ends every process in it when the job is closed.  The
/// child is created suspended and resumed only once it is in the job, so nothing it starts escapes the job.  It
/// inherits only <paramref name="AStdInput"/>, <paramref name="AStdOutput"/> and <paramref name="AStdError"/>,
/// never another inheritable handle of the IDE.  The three handles are left not inheritable when it returns, whatever
/// they were before.
/// </summary>
/// <param name="ACommandLine">The command line.</param>
/// <param name="AFolder">The working folder, or empty for the IDE's own.</param>
/// <param name="AEnvironment">A Unicode environment block, or empty for the IDE's own.</param>
/// <param name="AStdInput">The child's standard input; 0 or <c>INVALID_HANDLE_VALUE</c> for none.</param>
/// <param name="AStdOutput">The child's standard output.</param>
/// <param name="AStdError">The child's standard error ( may be <paramref name="AStdOutput"/> ).</param>
/// <returns>The process and its job.</returns>
/// <exception cref="EChildProcessError">A step failed ( the message names it, from <c>CreateProcess failed</c> on );
/// nothing is left running and no handle is left open.</exception>
/// <exception cref="System.SysUtils.EArgumentException">No standard output or standard error handle was given.
/// </exception>
function StartChildInJob( const ACommandLine, AFolder, AEnvironment: string; AStdInput, AStdOutput,
  AStdError: THandle ): TChildInJob;

/// <summary>Lets the programs a child started, and left running, go on when its job is closed.  For a child that has
/// ended by itself; without this call closing the job ends them.</summary>
/// <param name="AJob">The job, from <see cref="StartChildInJob"/>.</param>
/// <exception cref="EChildProcessError">Windows refused; the job still ends them when it is closed.</exception>
procedure LetJobOutliveClosing( AJob: THandle );

/// <summary>Whether the command processor could read part of a path as a variable: it expands <c>%NAME%</c> inside
/// quotes too, and would use another path.  One percent sign is only a character of the name.</summary>
/// <param name="APath">The path of a file or folder, to be put into a command line for <c>cmd.exe</c>.</param>
/// <returns>True when it holds two percent signs: such a path cannot be given to <c>cmd.exe</c> safely.</returns>
function CmdCouldExpand( const APath: string ): Boolean;

/// <summary>The full path of a process's executable.</summary>
/// <param name="AProcessId">The process.</param>
/// <param name="AExeName">Its full path.</param>
/// <returns>False when the process cannot be opened or asked ( elevated, another user's, or gone );
/// <c>GetLastError</c> says why: <c>ERROR_INVALID_PARAMETER</c> once it has ended, <c>ERROR_GEN_FAILURE</c> or
/// <c>ERROR_ACCESS_DENIED</c> while it is ending.  The last is also what a process that may not be asked gives, so
/// <see cref="ProcessIsRunning"/> tells the two apart.</returns>
function ProcessExeName( const AProcessId: DWORD; out AExeName: string ): Boolean;

/// <summary>Whether a process is running, and not ended or ending.</summary>
/// <param name="AProcessId">The process.</param>
/// <returns>False once the process has an exit code, which Windows sets as it starts to end, or when there is no such
/// process.  True for one that may not be opened ( elevated or protected ): it is there.  A process that ended with
/// exit code 259 ( <c>STILL_ACTIVE</c> ) is taken as running while anything holds a handle on it.</returns>
/// <exception cref="System.SysUtils.EOSError">Windows opens the process but refuses its exit code.</exception>
function ProcessIsRunning( const AProcessId: DWORD ): Boolean;

implementation

const
  /// <summary>Access right to ask a process its image name ( not declared by Winapi.Windows ).</summary>
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  /// <summary>The attribute that limits which handles a child inherits ( not declared by Winapi.Windows ).</summary>
  PROC_THREAD_ATTRIBUTE_HANDLE_LIST = $00020002;

type
  /// <summary>The extended start-up information that carries an attribute list ( not declared by Winapi.Windows ).
  /// </summary>
  TStartupInfoEx    = record
    /// <summary>The ordinary start-up information.</summary>
    StartupInfo: TStartupInfo;
    /// <summary>The attribute list.</summary>
    AttributeList: PProcThreadAttributeList;
  end;

/// <summary>Windows' full path of a process's executable ( not declared by Winapi.Windows ).</summary>
/// <param name="hProcess">The process, opened with <c>PROCESS_QUERY_LIMITED_INFORMATION</c>.</param>
/// <param name="dwFlags">0 for a Win32 path.</param>
/// <param name="lpExeName">The buffer for the path.</param>
/// <param name="lpdwSize">The buffer's size in characters; on return, the path's length.</param>
/// <returns>False on failure ( <c>GetLastError</c> says why ).</returns>
function QueryFullProcessImageName( hProcess: THandle; dwFlags: DWORD; lpExeName: PChar; var lpdwSize: DWORD ): BOOL;
  stdcall; external kernel32 name 'QueryFullProcessImageNameW';

constructor EChildProcessError.CreateStep( const AAction: string; AErrorCode: DWORD );
begin
  inherited CreateFmt( '%s failed: %s', [ AAction, SysErrorMessage( AErrorCode ) ] );
  FErrorCode        := AErrorCode;
end;

/// <summary>Raises <see cref="EChildProcessError"/> for a step that failed, with the Windows error it left.</summary>
/// <param name="ASucceeded">What the step returned.</param>
/// <param name="AAction">The step.</param>
/// <exception cref="EChildProcessError">The step failed.</exception>
procedure Check( const ASucceeded: Boolean; const AAction: string );
begin
  if not ASucceeded then raise EChildProcessError.CreateStep( AAction, Winapi.Windows.GetLastError );
end;

/// <summary>True for a handle a child can be given.</summary>
/// <param name="AHandle">The handle.</param>
/// <returns>False for 0 and <c>INVALID_HANDLE_VALUE</c>.</returns>
function Usable( AHandle: THandle ): Boolean;
begin
  Result            := ( AHandle <> 0 ) and ( AHandle <> INVALID_HANDLE_VALUE );
end;

procedure LetJobOutliveClosing( AJob: THandle );
begin

  // No limit at all: ending on close is the only one StartChildInJob sets
  var rLimits       := Default( TJobObjectExtendedLimitInformation );
  Check( SetInformationJobObject( AJob, JobObjectExtendedLimitInformation, @rLimits, SizeOf( rLimits ) ),
    'SetInformationJobObject' );

end;

function StartChildInJob( const ACommandLine, AFolder, AEnvironment: string; AStdInput, AStdOutput,
  AStdError: THandle ): TChildInJob;
begin

  Result            := Default( TChildInJob );
  if not Usable( AStdOutput ) or not Usable( AStdError ) then
    raise EArgumentException.Create( 'StartChildInJob needs standard output and standard error handles' );

  // The handles the child inherits, each once
  var naHandles     : TArray<THandle> := [ AStdOutput ];
  if AStdError <> AStdOutput then naHandles := naHandles + [ AStdError ];
  if Usable( AStdInput ) and ( AStdInput <> AStdOutput ) and ( AStdInput <> AStdError ) then
    naHandles       := naHandles + [ AStdInput ];

  Result.Job        := CreateJobObject( nil, nil );
  Check( Result.Job <> 0, 'CreateJobObject' );
  try
    var rLimits     := Default( TJobObjectExtendedLimitInformation );
    rLimits.BasicLimitInformation.LimitFlags := JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    Check( SetInformationJobObject( Result.Job, JobObjectExtendedLimitInformation, @rLimits, SizeOf( rLimits ) ),
      'SetInformationJobObject' );

    var iListSize   : NativeUInt := 0;
    InitializeProcThreadAttributeList( nil, 1, 0, iListSize );
    var naListMemory: TBytes;
    SetLength( naListMemory, iListSize );
    var rStartup    := Default( TStartupInfoEx );
    rStartup.StartupInfo.cb := SizeOf( rStartup );
    rStartup.StartupInfo.dwFlags := STARTF_USESTDHANDLES;
    if Usable( AStdInput ) then rStartup.StartupInfo.hStdInput := AStdInput;
    rStartup.StartupInfo.hStdOutput := AStdOutput;
    rStartup.StartupInfo.hStdError := AStdError;
    rStartup.AttributeList := PProcThreadAttributeList( naListMemory );
    Check( InitializeProcThreadAttributeList( rStartup.AttributeList, 1, 0, iListSize ),
      'InitializeProcThreadAttributeList' );
    try
      Check( UpdateProcThreadAttribute( rStartup.AttributeList, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST,
        @naHandles[ 0 ], Length( naHandles ) * SizeOf( THandle ), nil, PNativeUInt( nil )^ ),
        'UpdateProcThreadAttribute' );

      var sCommandLine := ACommandLine;
      UniqueString( sCommandLine );   // CreateProcessW may write to the buffer
      var pFolder   : PChar := nil;
      if AFolder <> '' then pFolder := PChar( AFolder );
      var pEnvironment: Pointer := nil;
      var iFlags    : DWORD := CREATE_NO_WINDOW or CREATE_SUSPENDED or EXTENDED_STARTUPINFO_PRESENT;
      if AEnvironment <> '' then
      begin
        pEnvironment := PChar( AEnvironment );
        iFlags      := iFlags or CREATE_UNICODE_ENVIRONMENT;
      end;

      var rInformation := Default( TProcessInformation );
      try
        // A handle in the list must be inheritable; each is made so only for this call
        for var hHandle in naHandles do
          Check( SetHandleInformation( hHandle, HANDLE_FLAG_INHERIT, HANDLE_FLAG_INHERIT ), 'SetHandleInformation' );
        Check( CreateProcess( nil, PChar( sCommandLine ), nil, nil, True, iFlags, pEnvironment, pFolder,
          rStartup.StartupInfo, rInformation ), 'CreateProcess' );
      finally
        for var hHandle in naHandles do
          SetHandleInformation( hHandle, HANDLE_FLAG_INHERIT, 0 );
      end;

      try
        // Suspended until it is in the job, so nothing it starts escapes the job
        if not AssignProcessToJobObject( Result.Job, rInformation.hProcess ) then
        begin
          var iError := Winapi.Windows.GetLastError;
          TerminateProcess( rInformation.hProcess, 1 );
          raise EChildProcessError.CreateStep( 'AssignProcessToJobObject', iError );
        end;
        // A child left suspended would show as running and never end
        if ResumeThread( rInformation.hThread ) = DWORD( -1 ) then
        begin
          var iError := Winapi.Windows.GetLastError;
          TerminateJobObject( Result.Job, 1 );
          raise EChildProcessError.CreateStep( 'ResumeThread', iError );
        end;
      except
        CloseHandle( rInformation.hThread );
        CloseHandle( rInformation.hProcess );
        raise;
      end;
      CloseHandle( rInformation.hThread );
      Result.Process := rInformation.hProcess;
    finally
      DeleteProcThreadAttributeList( rStartup.AttributeList );
    end;
  except
    CloseHandle( Result.Job );
    raise;
  end;

end;

function ProcessExeName( const AProcessId: DWORD; out AExeName: string ): Boolean;
begin

  AExeName          := '';
  var hProcess      := OpenProcess( PROCESS_QUERY_LIMITED_INFORMATION, False, AProcessId );
  if hProcess = 0 then Exit( False );
  var caBuffer      : array[ 0..MAX_PATH * 4 ] of Char;
  var iSize         : DWORD := Length( caBuffer );
  Result            := QueryFullProcessImageName( hProcess, 0, caBuffer, iSize );
  var iError        := Winapi.Windows.GetLastError;
  CloseHandle( hProcess );
  if Result then
    SetString( AExeName, caBuffer, iSize )
  else
    SetLastError( iError );

end;

function CmdCouldExpand( const APath: string ): Boolean;
begin

  Result            := APath.CountChar( '%' ) > 1;

end;

function ProcessIsRunning( const AProcessId: DWORD ): Boolean;
begin

  var hProcess      := OpenProcess( PROCESS_QUERY_LIMITED_INFORMATION, False, AProcessId );
  if hProcess = 0 then Exit( Winapi.Windows.GetLastError <> ERROR_INVALID_PARAMETER );
  try
    var iExitCode   : DWORD := 0;
    if not GetExitCodeProcess( hProcess, iExitCode ) then RaiseLastOSError;
    Result          := iExitCode = STILL_ACTIVE;
  finally
    CloseHandle( hProcess );
  end;

end;

end.
