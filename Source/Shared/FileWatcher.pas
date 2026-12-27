{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* FileWatcher - Lightweight ReadDirectoryChangesW wrapper                     *}
{* Zero external dependencies. Monitors directories for file modifications    *}
{* and notifies via callback on the main thread.                              *}
{*                                                                            *}
{* Inspired by VSoft.ExternalModDetector (Apache 2.0)                         *}
{*                                                                            *}
{******************************************************************************}

unit FileWatcher;

/// <summary>
/// Lightweight ReadDirectoryChangesW wrapper. Watches one or more directories for file
/// modifications and dispatches a callback on the main thread. Reference-counts each watched
/// directory so multiple subscribers can register the same path safely.
/// </summary>
/// <remarks>
/// Local folders and network folders each have their own worker and port: opening a folder on a share whose server has
/// gone blocks the worker for many seconds, and changes in local folders must not wait for that.
///
/// A worker waits on an I/O completion port rather than WaitForMultipleObjects, so the number
/// of watched directories is not limited to the 64 handles one wait can take.  Stop and
/// "watch list changed" requests are posted to the same port as special completion keys.
///
/// A folder that cannot be opened, is deleted, or is moved away stays on the worker's list and is tried again until
/// it is there; it is then reported through OnOverflow, because changes made meanwhile were not seen.
/// </remarks>

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, System.Generics.Defaults;

type
  /// <summary>Callback signature raised when a watched file is modified, deleted or renamed. FileName is the full path;
  /// it need not exist any more.</summary>
  TFileChangeEvent = procedure( const FileName: string ) of object;

  /// <summary>Which worker watches a folder.</summary>
  TFolderKind = (
    /// <summary>On a drive of this computer.</summary>
    fkLocal,
    /// <summary>On a share, by its \\server name or a mapped drive.</summary>
    fkNetwork );

  TFileWatcher = class;

  /// <summary>What a worker shares with its watcher.  The worker keeps it alive, so one that had to be left behind when the
  /// watcher went finds nothing freed.</summary>
  IWorkerLink = interface
    /// <summary>The I/O completion port the worker waits on; closed when neither side holds the link any more.</summary>
    /// <returns>The port.</returns>
    function Port: THandle;
    /// <summary>The watcher, to call its events.  Main thread only.</summary>
    /// <returns>The watcher; nil once the worker has been left behind.</returns>
    function Watcher: TFileWatcher;
    /// <summary>The folders the worker is to watch.  Any thread.</summary>
    /// <param name="Kind">The worker.</param>
    /// <returns>Their paths; none once the worker has been left behind.</returns>
    function WatchedDirectories( Kind: TFolderKind ): TArray<string>;
    /// <summary>Takes the watcher away: the worker does not reach it any more.</summary>
    procedure Cut;
  end;

  /// <summary>
  /// Manages the worker threads that monitor a set of directories using ReadDirectoryChangesW and
  /// marshal modification notifications back to the main thread via TThread.Queue.
  /// </summary>
  TFileWatcher = class( TObject )
  private
    type
      /// <summary>A watched directory.</summary>
      TWatchedDirectory = record
        /// <summary>The number of subscribers.</summary>
        RefCount: Integer;
        /// <summary>The worker it belongs to, decided once: a mapped drive can change while it is watched.</summary>
        Kind: TFolderKind;
      end;
  private
    /// <summary>The worker threads, each waiting on its own port; nil while not running.</summary>
    FWatchThreads: array[ TFolderKind ] of TThread;
    /// <summary>The watched directories by path.</summary>
    FDirectories: TDictionary<string, TWatchedDirectory>;
    /// <summary>Callback invoked on the main thread when a watched file changes.</summary>
    FOnFileChanged: TFileChangeEvent;
    /// <summary>Callback invoked on the main thread when a directory's changes overflowed the buffer.</summary>
    FOnOverflow: TFileChangeEvent;
    /// <summary>Critical section guarding FDirectories.</summary>
    FLock: TRTLCriticalSection;
    /// <summary>What is shared with each worker.  On its port directory reads complete, and stop / update requests are
    /// posted; nil after a worker was left behind, until the next one starts.</summary>
    FLinks: array[ TFolderKind ] of IWorkerLink;
    /// <summary>Spawns a worker thread, also in place of one that ended by itself, or tells the one running that its watch
    /// list changed.</summary>
    /// <param name="Kind">The worker.</param>
    procedure StartThread( Kind: TFolderKind );
    /// <summary>Asks the worker threads to terminate and waits for them to finish, for a few seconds at most.</summary>
    procedure StopThreads;
    /// <summary>Leaves a worker that does not end to itself: it reaches this watcher no more, frees itself should it ever
    /// come back, and this module stays loaded for it.</summary>
    /// <param name="Kind">The worker.</param>
    procedure LeaveBehind( Kind: TFolderKind );
    /// <summary>Tells a running worker that the watch list changed, so it opens and closes the difference.</summary>
    /// <param name="Kind">The worker.</param>
    procedure SignalUpdate( Kind: TFolderKind );
    /// <summary>Returns a snapshot of a worker's watched directory paths under the lock.</summary>
    /// <param name="Kind">The worker.</param>
    /// <returns>Array of directory paths.</returns>
    function GetWatchedDirectories( Kind: TFolderKind ): TArray<string>;
  public
    /// <summary>Initialises internal state and the completion ports, but does not start watching.</summary>
    /// <exception cref="EOSError">Raised when a completion port cannot be created.</exception>
    constructor Create;
    /// <summary>Stops the worker threads and releases all resources.  Takes a few seconds at most: a worker that does not
    /// end by then is left behind, and does no harm.</summary>
    destructor Destroy; override;

    /// <summary>Adds a directory to the watch set, or increments its reference count if already watched.</summary>
    /// <param name="Directory">Directory path to monitor; the trailing separator is stripped.</param>
    procedure AddWatch( const Directory: string );
    /// <summary>Decrements the reference count for the directory and removes it when the count reaches zero.</summary>
    /// <param name="Directory">Previously added directory path.</param>
    procedure RemoveWatch( const Directory: string );
    /// <summary>Removes every watched directory and stops the worker threads.</summary>
    procedure ClearWatches;

    /// <summary>Event invoked on the main thread whenever a watched file was written, created, deleted or renamed ( once with
    /// its old name, once with the new ).</summary>
    property OnFileChanged: TFileChangeEvent read FOnFileChanged write FOnFileChanged;
    /// <summary>
    /// Event invoked on the main thread, with the directory ( trailing separator included ), when
    /// more changes arrived there than the notification buffer holds, or when the directory is back
    /// after it was missing.  Windows then reports none of the changes, so any file in that
    /// directory may have changed.
    /// </summary>
    property OnOverflow: TFileChangeEvent read FOnOverflow write FOnOverflow;
  end;

/// <summary>Which worker a folder belongs to.  Asks no server: it goes by the path and the drive's type.</summary>
/// <param name="Directory">The folder's full path.</param>
/// <returns>fkNetwork for a share or a mapped drive.  A local link that leads to a share counts as local.</returns>
function FolderKind( const Directory: string ): TFolderKind;

/// <summary>How long a folder that opens but whose changes cannot be read is left alone before it is opened again.</summary>
/// <param name="Failures">How many reads have failed one after another, soon after they were started.</param>
/// <returns>Milliseconds: 0 for the first ( a folder deleted or moved, which may be back at once ), then doubled each time
/// from 4 seconds up to 5 minutes.</returns>
function ReadRetryDelay( Failures: Integer ): UInt64;

implementation

uses
  System.Math, ModulePin;

const
  FILE_ACTION_ADDED = $00000001;
  FILE_ACTION_REMOVED = $00000002;
  FILE_ACTION_MODIFIED = $00000003;
  FILE_ACTION_RENAMED_OLD_NAME = $00000004;
  FILE_ACTION_RENAMED_NEW_NAME = $00000005;
  /// <summary>Completion key posted by StopThread.  Real keys are PDirectoryWatch pointers, never this small.</summary>
  cStopKey          = 1;
  /// <summary>Completion key posted when the watch list changes.</summary>
  cUpdateKey        = 2;
  /// <summary>How often the worker looks for folders that are missing or were moved away, in milliseconds.</summary>
  cCheckIntervalMs  = 2000;
  /// <summary>A folder whose open failed slowly ( a dead share ) is left alone for this many times as long as it took.</summary>
  cSlowOpenFactor   = 20;
  /// <summary>The longest a folder is left alone after a failed open, in milliseconds.</summary>
  cMaxRetryMs       = 5 * 60 * 1000;
  /// <summary>How long the workers together get to end.  One that ends as it should needs at most the 2 seconds
  /// ReleaseWatches gives the reads it cancels.</summary>
  cStopTimeoutMs    = 5000;
  /// <summary>A read that lasted this long, in milliseconds, worked: its end is no failure of the folder.</summary>
  cSettledReadMs    = 10 * 1000;

type
  /// <summary>The one implementation of <see cref="IWorkerLink"/>.</summary>
  TWorkerLink = class( TInterfacedObject, IWorkerLink )
  private
    /// <summary>The port.</summary>
    FPort: THandle;
    /// <summary>The watcher; nil once cut.</summary>
    FWatcher: TFileWatcher;
    /// <summary>Guards FWatcher.</summary>
    FLock: TRTLCriticalSection;
    function Port: THandle;
    function Watcher: TFileWatcher;
    function WatchedDirectories( Kind: TFolderKind ): TArray<string>;
    procedure Cut;
  public
    /// <summary>Makes the port.</summary>
    /// <param name="AWatcher">The watcher.</param>
    /// <exception cref="EOSError">The port cannot be created.</exception>
    constructor Create( AWatcher: TFileWatcher );
    /// <summary>Closes the port.</summary>
    destructor Destroy; override;
  end;

  { Explicit declaration for portability across Delphi versions }
  TFileNotifyInformation = record
    NextEntryOffset: DWORD;
    Action: DWORD;
    FileNameLength: DWORD;
    FileName: array[ 0..0 ] of WChar;
  end;
  PFileNotifyInformation = ^TFileNotifyInformation;

  TDirectoryWatch = record
    /// <summary>The folder, with its trailing separator ( X: without it is the current folder on drive X ).</summary>
    Path: string;
    /// <summary>The open folder; INVALID_HANDLE_VALUE while it is not open.</summary>
    Handle: THandle;
    /// <summary>Where the open folder was when it was opened; a handle follows a folder that is moved.</summary>
    OpenedAt: string;
    Overlapped: TOverlapped;
    /// <summary>Receives the notifications; ReadDirectoryChangesW requires it DWORD-aligned.</summary>
    Buffer: array[ 0..4095 ] of Byte;
    /// <summary>True from a successful ReadDirectoryChangesW until its completion packet has been dequeued.</summary>
    Pending: Boolean;
    /// <summary>Not wanted any more: freed once its cancelled read has been dequeued.</summary>
    Removed: Boolean;
    /// <summary>GetTickCount64 value before which a folder that is not open is not tried again.</summary>
    RetryTick: UInt64;
    /// <summary>GetTickCount64 value at which the folder was last opened.</summary>
    OpenedTick: UInt64;
    /// <summary>How often in a row the folder opened and its read then failed soon after.</summary>
    Failures: Integer;
  end;
  PDirectoryWatch = ^TDirectoryWatch;

  TWatchThread = class( TThread )
  private
    FLink: IWorkerLink;
    FPort: THandle;
    FKind: TFolderKind;

    /// <summary>Every watch, the removed ones whose read is still being cancelled included.</summary>
    FWatches: TList<PDirectoryWatch>;

    /// <summary>Opens the folders newly wanted and drops those no longer wanted; the others are left alone.</summary>
    procedure SyncWatches;
    /// <summary>Tries the folders that are not open again, and closes the ones that were moved away.</summary>
    procedure CheckWatches;
    /// <summary>Opens a folder and starts its first read; when it fails, sets when to try again.</summary>
    /// <param name="Watch">A watch that is not open.</param>
    /// <returns>True when the folder is being watched.</returns>
    function OpenWatch( Watch: PDirectoryWatch ): Boolean;
    /// <summary>Closes a folder whose read has ended, or could not be started; CheckWatches opens it again, later each
    /// time this happens soon after it was opened ( see ReadRetryDelay ).</summary>
    /// <param name="Watch">A watch with no read pending.</param>
    procedure CloseWatch( Watch: PDirectoryWatch );
    /// <summary>Frees a watch, or cancels its read and leaves the freeing to the read's completion.</summary>
    /// <param name="Watch">The watch no longer wanted.</param>
    procedure RemoveWatch( Watch: PDirectoryWatch );
    /// <summary>Frees a watch with no read pending and takes it off the list.</summary>
    /// <param name="Watch">The watch.</param>
    procedure FreeWatch( Watch: PDirectoryWatch );
    /// <summary>Handles a completed read: reports its changes and starts the next one.</summary>
    /// <param name="Watch">The watch whose read ended.</param>
    /// <param name="BytesTransferred">The bytes of notifications read.</param>
    /// <param name="Error">The Windows error the read ended with; 0 for none.</param>
    procedure ReadCompleted( Watch: PDirectoryWatch; BytesTransferred, Error: DWORD );
    /// <summary>At the end: cancels every read, waits for them, and frees every watch.</summary>
    procedure ReleaseWatches;
    procedure ProcessNotifications( Watch: PDirectoryWatch );
    procedure NotifyFileChanged( const FileName: string );
    procedure NotifyOverflow( const Directory: string );

    function BeginRead( Watch: PDirectoryWatch ): Boolean;
  protected
    procedure Execute; override;
  public
    constructor Create( const ALink: IWorkerLink; AKind: TFolderKind );
  end;

function FolderKind( const Directory: string ): TFolderKind;
const
  cLongPath         = '\\?\';
  cLongUncPath      = '\\?\UNC\';
begin

  var sPath         := Directory;
  if sPath.StartsWith( cLongUncPath, True ) then
    Exit( fkNetwork );
  if sPath.StartsWith( cLongPath ) then
    sPath           := sPath.Substring( Length( cLongPath ) )
  else if sPath.StartsWith( '\\' ) then
    Exit( fkNetwork );
  if GetDriveType( PChar( IncludeTrailingPathDelimiter( ExtractFileDrive( sPath ) ) ) ) = DRIVE_REMOTE then
    Result          := fkNetwork
  else
    Result          := fkLocal;

end;

function ReadRetryDelay( Failures: Integer ): UInt64;
begin

  if Failures <= 1 then
    Exit( 0 );
  // More doublings than any number of failures needs to reach the longest delay
  Result            := UInt64( cCheckIntervalMs ) shl Min( Failures - 1, 16 );
  if Result > cMaxRetryMs then
    Result          := cMaxRetryMs;

end;

{ TWorkerLink }

constructor TWorkerLink.Create( AWatcher: TFileWatcher );
begin

  inherited Create;
  InitializeCriticalSection( FLock );
  FWatcher          := AWatcher;
  FPort             := CreateIoCompletionPort( INVALID_HANDLE_VALUE, 0, 0, 1 );
  if ( FPort = 0 ) then
    RaiseLastOSError;

end;

destructor TWorkerLink.Destroy;
begin

  if ( FPort <> 0 ) then
    CloseHandle( FPort );
  DeleteCriticalSection( FLock );
  inherited Destroy;

end;

function TWorkerLink.Port: THandle;
begin
  Result            := FPort;
end;

function TWorkerLink.Watcher: TFileWatcher;
begin
  Result            := FWatcher;
end;

function TWorkerLink.WatchedDirectories( Kind: TFolderKind ): TArray<string>;
begin

  Result            := nil;
  // Held while the watcher is asked, so it cannot be cut and freed meanwhile
  EnterCriticalSection( FLock );
  try
    if FWatcher <> nil then
      Result        := FWatcher.GetWatchedDirectories( Kind );
  finally
    LeaveCriticalSection( FLock );
  end;

end;

procedure TWorkerLink.Cut;
begin

  EnterCriticalSection( FLock );
  try
    FWatcher        := nil;
  finally
    LeaveCriticalSection( FLock );
  end;

end;

  { TFileWatcher }

constructor TFileWatcher.Create;
begin

  inherited Create;

  FDirectories      := TDictionary<string, TWatchedDirectory>.Create( TIStringComparer.Ordinal );
  InitializeCriticalSection( FLock );
  for var eKind     := Low( TFolderKind ) to High( TFolderKind ) do
    FLinks[ eKind ] := TWorkerLink.Create( Self );

end;

destructor TFileWatcher.Destroy;
begin

  StopThreads;
  DeleteCriticalSection( FLock );
  FDirectories.Free;

  inherited Destroy;

end;

procedure TFileWatcher.AddWatch( const Directory: string );
var
  Dir               : string;
  Watched           : TWatchedDirectory;
begin

  Dir               := ExcludeTrailingPathDelimiter( Directory );

  EnterCriticalSection( FLock );
  try
    if not FDirectories.TryGetValue( Dir, Watched ) then
    begin
      Watched.RefCount := 0;
      Watched.Kind  := FolderKind( Dir );
    end;
    Inc( Watched.RefCount );
    FDirectories.AddOrSetValue( Dir, Watched );
  finally
    LeaveCriticalSection( FLock );
  end;

  StartThread( Watched.Kind );

end;

procedure TFileWatcher.RemoveWatch( const Directory: string );
var
  Dir               : string;
  Watched           : TWatchedDirectory;
begin

  Dir               := ExcludeTrailingPathDelimiter( Directory );

  EnterCriticalSection( FLock );
  try
    if not FDirectories.TryGetValue( Dir, Watched ) then
      Exit;
    Dec( Watched.RefCount );
    if Watched.RefCount > 0 then
      FDirectories[ Dir ] := Watched
    else
      FDirectories.Remove( Dir );
  finally
    LeaveCriticalSection( FLock );
  end;

  SignalUpdate( Watched.Kind );

end;

procedure TFileWatcher.ClearWatches;
begin

  EnterCriticalSection( FLock );
  try
    FDirectories.Clear;
  finally
    LeaveCriticalSection( FLock );
  end;

  StopThreads;

end;

function TFileWatcher.GetWatchedDirectories( Kind: TFolderKind ): TArray<string>;
begin

  Result            := nil;
  EnterCriticalSection( FLock );
  try
    for var Watched in FDirectories do
      if Watched.Value.Kind = Kind then
        Result      := Result + [ Watched.Key ];
  finally
    LeaveCriticalSection( FLock );
  end;

end;

procedure TFileWatcher.SignalUpdate( Kind: TFolderKind );
begin

  // Only a running worker drains the port; without one a posted packet would linger.
  if ( FWatchThreads[ Kind ] <> nil ) then
    PostQueuedCompletionStatus( FLinks[ Kind ].Port, 0, cUpdateKey, nil );

end;

procedure TFileWatcher.StartThread( Kind: TFolderKind );
begin

  { One that ended by itself ( its port failed, or an exception ) says so in the debug output, and is replaced: a new one
    opens every folder of its kind }
  if ( FWatchThreads[ Kind ] <> nil ) and FWatchThreads[ Kind ].Finished then
    FreeAndNil( FWatchThreads[ Kind ] );

  if FWatchThreads[ Kind ] <> nil then
    SignalUpdate( Kind )
  else
  begin
    if FLinks[ Kind ] = nil then
      FLinks[ Kind ] := TWorkerLink.Create( Self ); // the last worker was left behind, with the old one
    FWatchThreads[ Kind ] := TWatchThread.Create( FLinks[ Kind ], Kind );
  end;

end;

procedure TFileWatcher.LeaveBehind( Kind: TFolderKind );
begin

  OutputDebugString( 'DDevExtensions: a file watcher thread does not end and is left behind' );
  KeepThisModuleLoaded( 'a file watcher thread is still running' );
  // What it queued before finds no watcher either: the events run on the main thread, like this
  FLinks[ Kind ].Cut;
  FLinks[ Kind ]    := nil;
  // Read by the thread as it ends.  Should it be ending just now, its object is never freed, which does no harm.
  // Nothing touches the object after this
  FWatchThreads[ Kind ].FreeOnTerminate := True;
  FWatchThreads[ Kind ] := nil;

end;

procedure TFileWatcher.StopThreads;
begin

  // All are told first, so that they end at the same time
  for var eKind     := Low( TFolderKind ) to High( TFolderKind ) do
    if FWatchThreads[ eKind ] <> nil then
    begin
      FWatchThreads[ eKind ].Terminate;
      PostQueuedCompletionStatus( FLinks[ eKind ].Port, 0, cStopKey, nil );
    end;

  var iDeadline     := GetTickCount64 + cStopTimeoutMs;
  for var eKind     := Low( TFolderKind ) to High( TFolderKind ) do
    if FWatchThreads[ eKind ] <> nil then
    begin
      { The worker may be inside a CreateFile on a share that has gone: cancel it rather than wait for the network.  A
        call not yet started when cancelled is caught at the next pass.  Not without end: a driver can ignore the
        cancelling, and the IDE is closing. }
      var bEnded    := WaitForSingleObject( FWatchThreads[ eKind ].Handle, 50 ) <> WAIT_TIMEOUT;
      while not bEnded and ( GetTickCount64 < iDeadline ) do
      begin
        CancelSynchronousIo( FWatchThreads[ eKind ].Handle );
        bEnded      := WaitForSingleObject( FWatchThreads[ eKind ].Handle, 50 ) <> WAIT_TIMEOUT;
      end;
      if not bEnded then
      begin
        LeaveBehind( eKind );
        Continue;
      end;
      FreeAndNil( FWatchThreads[ eKind ] );

      { A worker that saw Terminated before it dequeued the stop request leaves it in the port, where
        it would stop the next worker at once.  Nothing else reads the port now: empty it. }
      var iBytes    : DWORD;
      var iKey      : ULONG_PTR;
      var pOverlapped: POverlapped;
      while GetQueuedCompletionStatus( FLinks[ eKind ].Port, iBytes, iKey, pOverlapped, 0 ) or ( pOverlapped <> nil ) do
        ;
    end;

end;

{ TWatchThread }

constructor TWatchThread.Create( const ALink: IWorkerLink; AKind: TFolderKind );
begin

  FLink             := ALink;
  FKind             := AKind;
  FPort             := ALink.Port;
  FreeOnTerminate   := False;

  inherited Create( False );

end;

/// <summary>GetFinalPathNameByHandleW, declared here because the RTL's own marks it platform-specific ( W1002 ).</summary>
/// <param name="hFile">The open file or folder.</param>
/// <param name="lpszFilePath">Receives the path.</param>
/// <param name="cchFilePath">The size of that buffer, in characters.</param>
/// <param name="dwFlags">0 for the normalised path with a drive letter.</param>
/// <returns>The path's length, or the size needed when the buffer is too small; 0 on failure.</returns>
function GetFinalPathName( hFile: THandle; lpszFilePath: PWideChar; cchFilePath, dwFlags: DWORD ): DWORD; stdcall;
  external kernel32 name 'GetFinalPathNameByHandleW';

/// <summary>Where an open folder is now.</summary>
/// <param name="AHandle">The open folder.</param>
/// <returns>Its full path, or an empty string when the file system cannot say.</returns>
function FinalPath( AHandle: THandle ): string;
begin

  var iLength       := GetFinalPathName( AHandle, nil, 0, 0 );
  if iLength = 0 then
    Exit( '' );
  SetLength( Result, iLength ); // the terminating #0 included
  iLength           := GetFinalPathName( AHandle, PChar( Result ), iLength, 0 );
  if iLength >= DWORD( Length( Result ) ) then
    iLength         := 0; // it grew between the two calls: it has moved
  SetLength( Result, iLength );

end;

procedure TWatchThread.Execute;
var
  BytesTransferred  : DWORD;
  Key               : ULONG_PTR;
  Overlapped        : POverlapped;
begin

  FWatches          := TList<PDirectoryWatch>.Create;
  try
    try
      SyncWatches;
      var iNextCheck := GetTickCount64 + cCheckIntervalMs;

      { Wait for a directory read to complete, for an update / stop request, or for the next check. }
      while not Terminated do
      begin
        var iNow    := GetTickCount64;
        if iNow >= iNextCheck then
        begin
          CheckWatches;
          iNow      := GetTickCount64;
          iNextCheck := iNow + cCheckIntervalMs;
          if Terminated then
            Break;
        end;

        var iError  : DWORD := 0;
        if not GetQueuedCompletionStatus( FPort, BytesTransferred, Key, Overlapped, DWORD( iNextCheck - iNow ) ) then
        begin
          iError    := GetLastError;
          if Overlapped = nil then
          begin
            if iError = WAIT_TIMEOUT then
              Continue;
            { The port itself failed: nothing more can be received.  StartThread replaces this thread }
            OutputDebugString( PChar( 'DDevExtensions: the file watcher stopped: ' + SysErrorMessage( iError ) ) );
            Break;
          end;
        end;

        if Overlapped <> nil then
          ReadCompleted( PDirectoryWatch( Key ), BytesTransferred, iError )
        else if Key = cStopKey then
          Break
        else
          SyncWatches;
      end;
    except
      on E: Exception do
        OutputDebugString( PChar( 'DDevExtensions: the file watcher stopped: ' + E.ClassName + ': ' + E.Message ) );
    end;

    { Also after an exception: Windows still writes into the buffers of the reads that are open }
    ReleaseWatches;
  finally
    FWatches.Free;
  end;

end;

procedure TWatchThread.ReadCompleted( Watch: PDirectoryWatch; BytesTransferred, Error: DWORD );
begin

  Watch.Pending     := False;
  if Watch.Removed then
  begin
    FreeWatch( Watch );
    Exit;
  end;

  { A read that completes with no records means more changes arrived than the buffer holds,
    and Windows reports none of them ( proved by TestReportsOverflow ): anything in this
    folder may have changed.  A file server can say the same with an error. }
  if ( Error = ERROR_NOTIFY_ENUM_DIR ) or ( ( Error = 0 ) and ( BytesTransferred = 0 ) ) then
    NotifyOverflow( Watch.Path )
  else if Error = 0 then
    ProcessNotifications( Watch )
  else
  begin
    { The folder was deleted, moved away ( CheckWatches cancelled the read ) or became inaccessible.  The handle is
      of no more use, and while it is open a deleted folder cannot be created again. }
    CloseWatch( Watch );
    Exit;
  end;
  Watch.Failures    := 0;

  if not BeginRead( Watch ) then
    CloseWatch( Watch );

end;

procedure TWatchThread.SyncWatches;
begin

  var oWanted       := TDictionary<string, Boolean>.Create( TIStringComparer.Ordinal );
  try
    for var sDir in FLink.WatchedDirectories( FKind ) do
      oWanted.AddOrSetValue( IncludeTrailingPathDelimiter( sDir ), True );

    for var Watch in FWatches.ToArray do
      if not Watch.Removed then
        if oWanted.ContainsKey( Watch.Path ) then
          oWanted.Remove( Watch.Path ) // already watched: left alone, so no change is missed
        else
          RemoveWatch( Watch );

    for var sPath in oWanted.Keys do
    begin
      if Terminated then
        Exit;
      var NewWatch  : PDirectoryWatch;
      New( NewWatch );
      NewWatch.Path := sPath;
      NewWatch.Handle := INVALID_HANDLE_VALUE;
      NewWatch.Pending := False;
      NewWatch.Removed := False;
      NewWatch.Failures := 0;
      FWatches.Add( NewWatch );
      OpenWatch( NewWatch );
    end;
  finally
    oWanted.Free;
  end;

end;

procedure TWatchThread.CheckWatches;
begin

  for var Watch in FWatches do
  begin
    if Terminated then
      Exit;
    if Watch.Removed then
      Continue;
    if Watch.Handle = INVALID_HANDLE_VALUE then
    begin
      { Changes made while it was away were not seen }
      if ( GetTickCount64 >= Watch.RetryTick ) and OpenWatch( Watch ) then
        NotifyOverflow( Watch.Path );
    end
    else if not SameText( FinalPath( Watch.Handle ), Watch.OpenedAt ) then
      { Moved ( the Recycle Bin is a move too ): the handle still watches it there.  The read ends with an error and
        ReadCompleted closes the folder. }
      CancelIoEx( Watch.Handle, @Watch.Overlapped );
  end;

end;

function TWatchThread.OpenWatch( Watch: PDirectoryWatch ): Boolean;
begin

  var iStart        := GetTickCount64;
  Watch.Handle      := CreateFile(
    PChar( Watch.Path ),
    FILE_LIST_DIRECTORY,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil,
    OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OVERLAPPED,
    0
    );
  if Watch.Handle <> INVALID_HANDLE_VALUE then
  begin
    ZeroMemory( @Watch.Overlapped, SizeOf( Watch.Overlapped ) );
    Watch.OpenedAt  := FinalPath( Watch.Handle );
    Watch.OpenedTick := GetTickCount64;
    if ( CreateIoCompletionPort( Watch.Handle, FPort, ULONG_PTR( Watch ), 0 ) <> 0 ) and BeginRead( Watch ) then
      Exit( True );
    CloseWatch( Watch );
    Exit( False );
  end;

  { Not there.  A dead share can hold this thread for seconds at each try, so such a folder waits longer. }
  var iNow          := GetTickCount64;
  var iWait         := ( iNow - iStart ) * cSlowOpenFactor;
  if iWait > cMaxRetryMs then
    iWait           := cMaxRetryMs;
  Watch.RetryTick   := iNow + iWait;
  Result            := False;

end;

procedure TWatchThread.CloseWatch( Watch: PDirectoryWatch );
begin

  CloseHandle( Watch.Handle );
  Watch.Handle      := INVALID_HANDLE_VALUE;
  var iNow          := GetTickCount64;
  if iNow - Watch.OpenedTick >= cSettledReadMs then
    Watch.Failures  := 0;
  Inc( Watch.Failures );
  Watch.RetryTick   := iNow + ReadRetryDelay( Watch.Failures );

end;

procedure TWatchThread.RemoveWatch( Watch: PDirectoryWatch );
begin

  if Watch.Pending then
  begin
    { The kernel writes into Watch until the cancelled read has ended, so ReadCompleted frees it. }
    Watch.Removed   := True;
    CancelIoEx( Watch.Handle, @Watch.Overlapped );
  end
  else
    FreeWatch( Watch );

end;

procedure TWatchThread.FreeWatch( Watch: PDirectoryWatch );
begin

  if Watch.Handle <> INVALID_HANDLE_VALUE then
    CloseHandle( Watch.Handle );
  FWatches.Remove( Watch );
  Dispose( Watch );

end;

procedure TWatchThread.ReleaseWatches;
const
  cDrainTimeoutMs   = 2000;
var
  BytesTransferred  : DWORD;
  Key               : ULONG_PTR;
  Overlapped        : POverlapped;
begin

  for var Watch in FWatches.ToArray do
    RemoveWatch( Watch );

  { Each cancelled read still has its completion packet to come.  The wait is bounded: a watch whose packet does not
    arrive is leaked rather than freed under the kernel. }
  var iDeadline     := GetTickCount64 + cDrainTimeoutMs;
  while FWatches.Count > 0 do
  begin
    var iNow        := GetTickCount64;
    if iNow >= iDeadline then
      Break;
    Overlapped      := nil;
    if not GetQueuedCompletionStatus( FPort, BytesTransferred, Key, Overlapped, DWORD( iDeadline - iNow ) ) and
      ( Overlapped = nil ) then
      Break; { timed out, or the port failed }
    if Overlapped <> nil then
      FreeWatch( PDirectoryWatch( Key ) );
  end;

end;

function TWatchThread.BeginRead( Watch: PDirectoryWatch ): Boolean;
begin

  ZeroMemory( @Watch.Buffer, SizeOf( Watch.Buffer ) );

  { With FILE_FLAG_OVERLAPPED the call returns at once: True, or False with ERROR_IO_PENDING;
    either way the completion arrives on the port. }
  Result            := ReadDirectoryChangesW(
    Watch.Handle,
    @Watch.Buffer[ 0 ],
    SizeOf( Watch.Buffer ),
    False, { Do not watch subtree }
    { FILE_NAME as well as LAST_WRITE: editors, git and code tools often save by writing a
      temporary file and renaming it over the original, or by deleting and recreating it. }
    FILE_NOTIFY_CHANGE_LAST_WRITE or FILE_NOTIFY_CHANGE_FILE_NAME,
    nil,
    @Watch.Overlapped,
    nil
    );

  if not Result then
    Result          := GetLastError = ERROR_IO_PENDING;
  Watch.Pending     := Result;

end;

procedure TWatchThread.ProcessNotifications( Watch: PDirectoryWatch );
const
  // Offset of the FileName field within FILE_NOTIFY_INFORMATION
  // (NextEntryOffset + Action + FileNameLength, each a DWORD).
  cHeaderSize       = 3 * SizeOf( DWORD );
var
  Info              : PFileNotifyInformation;
  Offset            : DWORD;
  FileName          : string;
  FullPath          : string;
begin

  Offset            := 0;
  repeat
    // A busy directory can overflow the fixed buffer; ReadDirectoryChangesW then
    // truncates and a final record can claim a length running past the buffer
    // end. Validate every record stays in bounds before reading or Moving it.
    if Offset + cHeaderSize > SizeOf( Watch.Buffer ) then
      Break;

    Info            := PFileNotifyInformation( @Watch.Buffer[ Offset ] );

    { A file written in place, created ( delete + recreate ), or renamed into place ( temporary
      file + rename ) all count as "changed", and so do a removal and the old name of a rename: the
      receiver looks whether the file is there. }
    if ( ( Info.Action = FILE_ACTION_MODIFIED ) or ( Info.Action = FILE_ACTION_ADDED ) or
      ( Info.Action = FILE_ACTION_REMOVED ) or ( Info.Action = FILE_ACTION_RENAMED_OLD_NAME ) or
      ( Info.Action = FILE_ACTION_RENAMED_NEW_NAME ) ) and
      ( Offset + cHeaderSize + Info.FileNameLength <= SizeOf( Watch.Buffer ) ) then
    begin
      SetLength( FileName, Info.FileNameLength div SizeOf( WChar ) );
      Move( Info.FileName[ 0 ], FileName[ 1 ], Info.FileNameLength );
      FullPath      := Watch.Path + FileName;

      NotifyFileChanged( FullPath );
    end;

    if Info.NextEntryOffset = 0 then
      Break;
    Inc( Offset, Info.NextEntryOffset );
  until False;

end;

procedure TWatchThread.NotifyOverflow( const Directory: string );
begin

  var CapturedDir   := Directory;
  var CapturedLink  := FLink;
  TThread.Queue( Self,
    procedure
    begin
      var oWatcher  := CapturedLink.Watcher;
      if ( oWatcher <> nil ) and Assigned( oWatcher.OnOverflow ) then
        oWatcher.OnOverflow( CapturedDir );
    end
    );

end;

procedure TWatchThread.NotifyFileChanged( const FileName: string );
var
  CapturedName      : string;
  CapturedLink      : IWorkerLink;
begin

  CapturedName      := FileName;
  CapturedLink      := FLink;
  TThread.Queue( Self,
    procedure
    begin
      var oWatcher  := CapturedLink.Watcher;
      if ( oWatcher <> nil ) and Assigned( oWatcher.OnFileChanged ) then
        oWatcher.OnFileChanged( CapturedName );
    end
    );

end;

end.

