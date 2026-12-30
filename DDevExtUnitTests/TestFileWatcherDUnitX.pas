{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>FileWatcher</c>, the directory watcher behind External Mod Monitor.
/// Uses real folders under %TEMP% and pumps <c>CheckSynchronize</c>, because the change callback
/// is queued to the main thread.
/// </summary>
unit TestFileWatcherDUnitX;

interface

uses
  System.SysUtils, System.Classes, DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising <c>TFileWatcher</c>.</summary>
  [ TestFixture ]
  TTestFileWatcher = class
  private
    /// <summary>Root scratch folder for the test, deleted in TearDown.</summary>
    FRoot: string;
    /// <summary>Full path of the last matching file reported by the watcher.</summary>
    FChanged: string;
    /// <summary>When set, only a report of this file is recorded in FChanged.</summary>
    FExpected: string;
    /// <summary>Directory of the last overflow reported by the watcher.</summary>
    FOverflowDir: string;
    /// <summary>When assigned, collects every file reported.</summary>
    FAllChanged: TStringList;
    /// <summary>Pumps queued main-thread calls until an overflow is reported or ATimeoutMs passes.</summary>
    /// <param name="ATimeoutMs">Maximum wait in milliseconds.</param>
    /// <returns>True when an overflow was reported in time.</returns>
    function WaitForOverflow( ATimeoutMs: Cardinal ): Boolean;
    /// <summary>Records Directory as the last overflow reported.</summary>
    /// <param name="Directory">The directory whose changes overflowed.</param>
    procedure HandleOverflow( const Directory: string );
    /// <summary>Records FileName as the last change reported.</summary>
    /// <param name="FileName">Full path of the modified file.</param>
    procedure HandleChange( const FileName: string );
    /// <summary>Pumps queued main-thread calls until a change is reported or ATimeoutMs passes.</summary>
    /// <param name="ATimeoutMs">Maximum wait in milliseconds.</param>
    /// <returns>True when a change was reported in time.</returns>
    function WaitForChange( ATimeoutMs: Cardinal ): Boolean;
    /// <summary>
    /// Repeats AAction until the watcher reports AExpected or ATimeoutMs passes.  Replaces a fixed
    /// start-up sleep: the worker issues its first read asynchronously, so a change made before
    /// that is not seen, and repeating the change is the only portable readiness test.
    /// </summary>
    /// <param name="AAction">Makes one change to the watched folder.</param>
    /// <param name="AExpected">Full path the watcher must report.</param>
    /// <param name="ATimeoutMs">Overall time limit in milliseconds.</param>
    /// <returns>True when AExpected was reported in time.</returns>
    function RepeatUntilReported( const AAction: TProc; const AExpected: string; ATimeoutMs: Cardinal ): Boolean;
  public
    /// <summary>Creates the scratch root folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the scratch root folder and everything below it.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a modification in a single watched folder is reported with its full path.</summary>
    [ Test ]
    procedure TestReportsModification;
    /// <summary>
    /// Proves more than 62 watched folders still work: a change in the last folder is reported
    /// and ClearWatches returns promptly.  The old WaitForMultipleObjects loop failed past 64
    /// handles and reported nothing from any folder.
    /// </summary>
    [ Test ]
    procedure TestMoreThan62FoldersAndPromptStop;
    /// <summary>
    /// Proves a save made by renaming a temporary file over the original (delete, then rename) is
    /// reported under the original name.  Only in-place writes were reported before.
    /// </summary>
    [ Test ]
    procedure TestReportsRenameIntoPlace;
    /// <summary>Proves a file deleted, and one renamed to another name, are each reported under the name that is gone.  Neither
    /// was, so a file deleted while it is open in the editor went unnoticed.</summary>
    [ Test ]
    procedure TestReportsAFileThatIsGone;
    /// <summary>
    /// Proves a burst of changes larger than the notification buffer is reported as an overflow of
    /// its directory.  Windows completes such a read with no records, and the watcher dropped it,
    /// so every change in the burst went unseen.
    /// </summary>
    [ Test ]
    procedure TestReportsOverflow;
    /// <summary>
    /// Proves a folder deleted while watched and then recreated ( a branch switch ) is watched again by itself, is
    /// reported as an overflow because changes made meanwhile were not seen, and costs next to no processor time
    /// while it is missing.  It stayed unwatched until some other folder was added or removed.
    /// </summary>
    [ Test ]
    procedure TestResumesFolderDeletedAndRecreated;
    /// <summary>
    /// Proves a folder moved away ( as the Recycle Bin does ) and replaced by a new one of the same name is watched
    /// again.  The old handle follows the moved folder, so no read fails and nothing showed the watch was lost.
    /// </summary>
    [ Test ]
    procedure TestResumesFolderMovedAndReplaced;
    /// <summary>Proves a folder that does not exist yet when it is added is watched once it is created.</summary>
    [ Test ]
    procedure TestWatchesFolderCreatedLater;
    /// <summary>
    /// Proves a drive's root is watched: the name without its backslash ( <c>X:</c> ) opened the process's current
    /// folder on that drive instead.
    /// </summary>
    [ Test ]
    procedure TestWatchesDriveRoot;
    /// <summary>
    /// Proves a share whose server does not answer holds up neither a local folder's changes nor the stop.  Opening
    /// it takes Windows many seconds ( 192.0.2.1 is reserved for documentation: nothing is there ), and the local
    /// folder used to wait for that.  A machine with no network at all refuses the open at once and proves less.
    /// </summary>
    [ Test ]
    procedure TestDeadShareDoesNotDelayLocalFolder;
    /// <summary>Proves shares are told from local folders in every way a path can be written, so that each goes to its
    /// own worker.</summary>
    [ Test ]
    procedure TestFolderKind;
    /// <summary>
    /// Proves adding folders leaves the ones already watched alone: every file created meanwhile is reported.  Each
    /// addition used to close and reopen every folder, and a change in the gap was lost.
    /// </summary>
    [ Test ]
    procedure TestAddingFoldersLosesNoChange;
    /// <summary>Proves a folder that opens but cannot be read is tried less and less often, and no later than every 5
    /// minutes, while one that failed once is tried again at once.  Every such folder was opened every 2 seconds for as
    /// long as the IDE ran, and each time its files were all looked at again.</summary>
    [ Test ]
    procedure TestReadRetryDelayGrows;
    /// <summary>Proves a worker that cannot be ended does not hold up the watcher's end for ever, and does no harm when it
    /// comes back after the watcher has been freed: it ends, reports nothing, and this module stays loaded for it.  The
    /// IDE hung at its close.</summary>
    [ Test ]
    procedure TestStuckWorkerIsLeftBehind;
  end;

implementation

uses
  Winapi.Windows, Winapi.TlHelp32, System.IOUtils, System.Generics.Collections, FileWatcher, ModulePin;

procedure TTestFileWatcher.Setup;
begin
  FRoot             := TPath.Combine( TPath.GetTempPath, 'DDevExtWatchTest' + IntToStr( GetCurrentProcessId ) );
  TDirectory.CreateDirectory( FRoot );
  FChanged          := '';
end;

procedure TTestFileWatcher.TearDown;
begin
  TDirectory.Delete( FRoot, True );
  // the fixture outlives the test: a string kept here counts as memory the test leaked
  FRoot             := '';
  FChanged          := '';
  FExpected         := '';
  FOverflowDir      := '';
end;

procedure TTestFileWatcher.HandleOverflow( const Directory: string );
begin
  FOverflowDir      := Directory;
end;

procedure TTestFileWatcher.HandleChange( const FileName: string );
begin
  if FAllChanged <> nil then
    FAllChanged.Add( FileName );
  if ( FExpected = '' ) or SameText( FileName, FExpected ) then
    FChanged        := FileName;
end;

function TTestFileWatcher.RepeatUntilReported( const AAction: TProc; const AExpected: string; ATimeoutMs: Cardinal ): Boolean;
begin
  FExpected         := AExpected;
  FChanged          := '';
  var iStart        := GetTickCount64;
  repeat
    AAction( );
    if WaitForChange( 500 ) then
      Exit( True );
  until GetTickCount64 - iStart >= ATimeoutMs;
  Result            := False;
end;

function TTestFileWatcher.WaitForChange( ATimeoutMs: Cardinal ): Boolean;
begin
  var iStart        := GetTickCount64;
  while ( FChanged = '' ) and ( GetTickCount64 - iStart < ATimeoutMs ) do
  begin
    CheckSynchronize( 20 );
    Sleep( 10 );
  end;
  Result            := FChanged <> '';
end;

function TTestFileWatcher.WaitForOverflow( ATimeoutMs: Cardinal ): Boolean;
begin
  var iStart        := GetTickCount64;
  while ( FOverflowDir = '' ) and ( GetTickCount64 - iStart < ATimeoutMs ) do
    CheckSynchronize( 20 );
  Result            := FOverflowDir <> '';
end;

/// <summary>Creates AFile with a little initial content, so a later append is a modification.</summary>
/// <param name="AFile">Full path of the file to create.</param>
procedure CreateFileQuietly( const AFile: string );
begin
  TFile.WriteAllText( AFile, 'one' );
end;

procedure TTestFileWatcher.TestReadRetryDelayGrows;
begin
  Assert.AreEqual<UInt64>( 0, ReadRetryDelay( 1 ), 'deleted or moved: it may be back at once' );
  Assert.AreEqual<UInt64>( 4000, ReadRetryDelay( 2 ) );
  Assert.AreEqual<UInt64>( 8000, ReadRetryDelay( 3 ) );
  Assert.AreEqual<UInt64>( 300000, ReadRetryDelay( 9 ) );
  Assert.AreEqual<UInt64>( 300000, ReadRetryDelay( MaxInt ) );
end;

procedure TTestFileWatcher.TestReportsModification;
begin
  var sDir          := TPath.Combine( FRoot, 'single' );
  TDirectory.CreateDirectory( sDir );
  var sFile         := TPath.Combine( sDir, 'Unit1.pas' );
  CreateFileQuietly( sFile );

  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.AddWatch( sDir );
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          TFile.AppendAllText( sFile, 'two' );
        end, sFile, 10000 ), 'No change reported' );
    Assert.AreEqual( sFile, FChanged, True );
  finally
    oWatcher.Free;
  end;
end;

procedure TTestFileWatcher.TestMoreThan62FoldersAndPromptStop;
const
  cFolders          = 70;
begin
  var sLastFile     := '';
  var oWatcher      := TFileWatcher.Create;
  oWatcher.OnFileChanged := HandleChange;
  for var iIndex: Integer := 1 to cFolders do
  begin
    var sDir        := TPath.Combine( FRoot, 'D' + IntToStr( iIndex ) );
    TDirectory.CreateDirectory( sDir );
    sLastFile       := TPath.Combine( sDir, 'Unit1.pas' );
    CreateFileQuietly( sLastFile );
    oWatcher.AddWatch( sDir );
  end;

  var sTarget       := sLastFile;
  var bChanged      := RepeatUntilReported(
    procedure
    begin
      TFile.AppendAllText( sTarget, 'two' );
    end, sTarget, 10000 );

  var oStopper      := TThread.CreateAnonymousThread(
    procedure
    begin
      oWatcher.ClearWatches;
    end );
  oStopper.FreeOnTerminate := False;
  oStopper.Start;
  var bStopped      := WaitForSingleObject( oStopper.Handle, 5000 ) = WAIT_OBJECT_0;
  if bStopped then
  begin
    oStopper.Free;
    oWatcher.Free;
  end; // else both are leaked on purpose: freeing them would hang the test run

  Assert.IsTrue( bStopped, 'ClearWatches did not return within 5 s' );
  Assert.IsTrue( bChanged, 'No change reported from folder ' + IntToStr( cFolders ) );
  Assert.AreEqual( sLastFile, FChanged, True );
end;

procedure TTestFileWatcher.TestReportsRenameIntoPlace;
begin
  var sDir          := TPath.Combine( FRoot, 'rename' );
  TDirectory.CreateDirectory( sDir );
  var sFile         := TPath.Combine( sDir, 'Unit1.pas' );
  var sTemp         := TPath.Combine( sDir, 'Unit1.pas.tmp' );
  CreateFileQuietly( sFile );

  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.AddWatch( sDir );
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          CreateFileQuietly( sTemp );
          TFile.Delete( sFile );
          TFile.Move( sTemp, sFile );
        end, sFile, 10000 ), 'No change reported' );
    Assert.AreEqual( sFile, FChanged, True );
  finally
    oWatcher.Free;
  end;
end;

procedure TTestFileWatcher.TestReportsAFileThatIsGone;
begin
  var sDir          := TPath.Combine( FRoot, 'gone' );
  TDirectory.CreateDirectory( sDir );
  var sDeleted      := TPath.Combine( sDir, 'Deleted.pas' );
  var sRenamed      := TPath.Combine( sDir, 'Renamed.pas' );
  var sStarted      := TPath.Combine( sDir, 'Started.pas' );
  CreateFileQuietly( sDeleted );
  CreateFileQuietly( sRenamed );

  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.AddWatch( sDir );
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          CreateFileQuietly( sStarted );
        end, sStarted, 10000 ), 'The watcher never started' );
    FExpected       := sDeleted;
    FChanged        := '';
    TFile.Delete( sDeleted );
    Assert.IsTrue( WaitForChange( 5000 ), 'deleted' );
    FExpected       := sRenamed;
    FChanged        := '';
    TFile.Move( sRenamed, TPath.Combine( sDir, 'New.pas' ) );
    Assert.IsTrue( WaitForChange( 5000 ), 'renamed' );
  finally
    oWatcher.Free;
  end;
end;

const
  /// <summary>Access right to suspend and resume a thread ( winnt.h ).</summary>
  cThreadSuspendResume = $0002;

/// <summary>Opens a thread by id; Winapi.Windows does not declare it.</summary>
/// <param name="dwDesiredAccess">Access rights requested.</param>
/// <param name="bInheritHandle">Whether child processes inherit the handle.</param>
/// <param name="dwThreadId">The thread's id.</param>
/// <returns>The thread handle, or 0 on failure.</returns>
function OpenThread( dwDesiredAccess: DWORD; bInheritHandle: BOOL; dwThreadId: DWORD ): THandle; stdcall;
  external kernel32 name 'OpenThread';

/// <summary>Lists the ids of this process's threads.</summary>
/// <returns>The thread ids.</returns>
function ProcessThreadIds: TList<DWORD>;
begin
  Result            := TList<DWORD>.Create;
  var hSnap         := CreateToolhelp32Snapshot( TH32CS_SNAPTHREAD, 0 );
  if hSnap = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    var rEntry      : TThreadEntry32;
    rEntry.dwSize   := SizeOf( rEntry );
    if Thread32First( hSnap, rEntry ) then
      repeat
        if rEntry.th32OwnerProcessID = GetCurrentProcessId then
          Result.Add( rEntry.th32ThreadID );
      until not Thread32Next( hSnap, rEntry );
  finally
    CloseHandle( hSnap );
  end;
end;

procedure TTestFileWatcher.TestReportsOverflow;
const
  cFiles            = 200;
begin
  var sDir          := TPath.Combine( FRoot, 'burst' );
  TDirectory.CreateDirectory( sDir );
  // Long names: each record is about 400 bytes, so ten changes fill the 4 KB buffer.
  var aFiles        : TArray<string>;
  SetLength( aFiles, cFiles );
  for var iFile := 0 to cFiles - 1 do
  begin
    aFiles[ iFile ] := TPath.Combine( sDir, Format( '%.3d', [ iFile ] ) + StringOfChar( 'x', 180 ) + '.pas' );
    CreateFileQuietly( aFiles[ iFile ] );
  end;

  var oBefore       := ProcessThreadIds;
  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.OnOverflow := HandleOverflow;
    oWatcher.AddWatch( sDir );
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          TFile.AppendAllText( aFiles[ 0 ], 'two' );
        end, aFiles[ 0 ], 10000 ), 'The watcher never started' );

    // The worker re-arms its read faster than files can be written, so hold it still: the
    // changes then pile up in Windows' own buffer, which overflows.
    var oAfter      := ProcessThreadIds;
    var hWorker     : THandle := 0;
    try
      for var iId in oAfter do
        if not oBefore.Contains( iId ) then
        begin
          Assert.AreEqual( THandle( 0 ), hWorker, 'More than one new thread' );
          hWorker   := OpenThread( cThreadSuspendResume, False, iId );
        end;
    finally
      oAfter.Free;
    end;
    Assert.AreNotEqual( THandle( 0 ), hWorker, 'Worker thread not found' );
    try
      Assert.AreNotEqual( DWORD( -1 ), SuspendThread( hWorker ), 'SuspendThread' );
      try
        for var sFile in aFiles do
          TFile.AppendAllText( sFile, 'more' );
      finally
        ResumeThread( hWorker );
      end;
    finally
      CloseHandle( hWorker );
    end;

    var iStart      := GetTickCount64;
    while ( FOverflowDir = '' ) and ( GetTickCount64 - iStart < 10000 ) do
      CheckSynchronize( 20 );
    Assert.AreEqual( IncludeTrailingPathDelimiter( sDir ), FOverflowDir, 'No overflow reported' );

    // The watch survives the overflow: a later change is still reported.
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          TFile.AppendAllText( aFiles[ 1 ], 'after' );
        end, aFiles[ 1 ], 10000 ), 'The watch stopped after the overflow' );
  finally
    oWatcher.Free;
    oBefore.Free;
  end;
end;

/// <summary>The processor time this process has used.</summary>
/// <returns>User and kernel time, in milliseconds.</returns>
function ProcessCpuMs: Int64;
begin
  var rCreated, rExited, rKernel, rUser: TFileTime;
  if not GetProcessTimes( GetCurrentProcess, rCreated, rExited, rKernel, rUser ) then
    RaiseLastOSError;
  Result            := ( Int64( rKernel ) + Int64( rUser ) ) div 10000;
end;

procedure TTestFileWatcher.TestResumesFolderDeletedAndRecreated;
begin
  var sDir          := TPath.Combine( FRoot, 'branch' );
  var sFile         := TPath.Combine( sDir, 'Unit1.pas' );
  TDirectory.CreateDirectory( sDir );
  CreateFileQuietly( sFile );
  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.OnOverflow := HandleOverflow;
    oWatcher.AddWatch( sDir );
    var oAppend     : TProc :=
      procedure
      begin
        TFile.AppendAllText( sFile, 'two' );
      end;
    Assert.IsTrue( RepeatUntilReported( oAppend, sFile, 10000 ), 'The watcher never started' );

    TFile.Delete( sFile );
    TDirectory.Delete( sDir );
    var iCpu        := ProcessCpuMs;
    Sleep( 2500 );
    Assert.IsTrue( ProcessCpuMs - iCpu < 1250, 'The worker spins while the folder is missing' ); // spinning takes about 2500
    CheckSynchronize;
    FOverflowDir    := '';

    TDirectory.CreateDirectory( sDir );
    CreateFileQuietly( sFile );
    Assert.IsTrue( WaitForOverflow( 10000 ), 'The folder''s return was not reported' );
    Assert.AreEqual( IncludeTrailingPathDelimiter( sDir ), FOverflowDir );
    Assert.IsTrue( RepeatUntilReported( oAppend, sFile, 10000 ), 'The returned folder is not watched' );
  finally
    oWatcher.Free;
  end;
end;

procedure TTestFileWatcher.TestResumesFolderMovedAndReplaced;
begin
  var sDir          := TPath.Combine( FRoot, 'moved' );
  var sFile         := TPath.Combine( sDir, 'Unit1.pas' );
  TDirectory.CreateDirectory( sDir );
  CreateFileQuietly( sFile );
  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.OnOverflow := HandleOverflow;
    oWatcher.AddWatch( sDir );
    var oAppend     : TProc :=
      procedure
      begin
        TFile.AppendAllText( sFile, 'two' );
      end;
    Assert.IsTrue( RepeatUntilReported( oAppend, sFile, 10000 ), 'The watcher never started' );
    Assert.IsTrue( RenameFile( sDir, sDir + '.bin' ), 'The watched folder could not be moved' );
    TDirectory.CreateDirectory( sDir );
    CreateFileQuietly( sFile );
    Assert.IsTrue( WaitForOverflow( 10000 ), 'The new folder was not noticed' );
    Assert.IsTrue( RepeatUntilReported( oAppend, sFile, 10000 ), 'The new folder is not watched' );
  finally
    oWatcher.Free;
  end;
end;

procedure TTestFileWatcher.TestWatchesFolderCreatedLater;
begin
  var sDir          := TPath.Combine( FRoot, 'later' );
  var sFile         := TPath.Combine( sDir, 'Unit1.pas' );
  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.OnOverflow := HandleOverflow;
    oWatcher.AddWatch( sDir );
    Sleep( 300 ); // long enough for the first attempt to have failed
    TDirectory.CreateDirectory( sDir );
    CreateFileQuietly( sFile );
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          TFile.AppendAllText( sFile, 'two' );
        end, sFile, 10000 ), 'The folder created later is not watched' );
  finally
    oWatcher.Free;
  end;
end;

procedure TTestFileWatcher.TestWatchesDriveRoot;
begin
  var sDrive        := '';
  for var cLetter: Char := 'Z' downto 'D' do
    if GetDriveType( PChar( cLetter + ':\' ) ) = DRIVE_NO_ROOT_DIR then
    begin
      sDrive        := cLetter + ':';
      Break;
    end;
  Assert.AreNotEqual( '', sDrive, 'No free drive letter' );
  if not DefineDosDevice( 0, PChar( sDrive ), PChar( FRoot ) ) then
    RaiseLastOSError;
  try
    var sFile       := sDrive + '\Unit1.pas';
    CreateFileQuietly( sFile );
    // The current folder on that drive is another one: the name without its backslash would mean this
    TDirectory.CreateDirectory( sDrive + '\Sub' );
    var sOldDir     := GetCurrentDir;
    Assert.IsTrue( SetCurrentDir( sDrive + '\Sub' ), 'SetCurrentDir' );
    try
      var oWatcher  := TFileWatcher.Create;
      try
        oWatcher.OnFileChanged := HandleChange;
        oWatcher.AddWatch( sDrive + '\' );
        Assert.IsTrue( RepeatUntilReported(
            procedure
            begin
              TFile.AppendAllText( sFile, 'two' );
            end, sFile, 5000 ), 'No change reported in the drive''s root' );
      finally
        oWatcher.Free;
      end;
    finally
      SetCurrentDir( sOldDir );
    end;
  finally
    DefineDosDevice( DDD_REMOVE_DEFINITION, PChar( sDrive ), nil );
  end;
end;

procedure TTestFileWatcher.TestDeadShareDoesNotDelayLocalFolder;
begin
  var sFile         := TPath.Combine( FRoot, 'Unit1.pas' );
  CreateFileQuietly( sFile );
  var oWatcher      := TFileWatcher.Create;
  try
    oWatcher.OnFileChanged := HandleChange;
    oWatcher.AddWatch( '\\192.0.2.1\share\src' );
    Sleep( 300 ); // the open of the share has begun
    oWatcher.AddWatch( FRoot );
    Assert.IsTrue( RepeatUntilReported(
        procedure
        begin
          TFile.AppendAllText( sFile, 'two' );
        end, sFile, 10000 ), 'The local folder waited for the share' ); // Windows gives the share up after about 20 seconds
    var iStart      := GetTickCount64;
    oWatcher.ClearWatches;
    Assert.IsTrue( GetTickCount64 - iStart < 10000, Format( 'The stop took %d ms', [ GetTickCount64 - iStart ] ) );
  finally
    oWatcher.Free;
  end;
end;

procedure TTestFileWatcher.TestFolderKind;
begin
  Assert.AreEqual( Ord( fkNetwork ), Ord( FolderKind( '\\server\share\src' ) ), 'a share' );
  Assert.AreEqual( Ord( fkNetwork ), Ord( FolderKind( '\\?\UNC\server\share' ) ), 'a long share path' );
  Assert.AreEqual( Ord( fkLocal ), Ord( FolderKind( FRoot ) ), 'a local folder' );
  Assert.AreEqual( Ord( fkLocal ), Ord( FolderKind( '\\?\' + FRoot ) ), 'a long local path' );
  Assert.AreEqual( Ord( fkLocal ), Ord( FolderKind( ExtractFileDrive( FRoot ) ) ), 'a drive without its backslash' );
end;

procedure TTestFileWatcher.TestAddingFoldersLosesNoChange;
const
  cFolders          = 40;
  cFilesPerFolder   = 10;
begin
  var sDir          := TPath.Combine( FRoot, 'steady' );
  TDirectory.CreateDirectory( sDir );
  var sFirst        := TPath.Combine( sDir, 'First.pas' );
  FAllChanged       := TStringList.Create;
  try
    FAllChanged.Sorted := True;
    FAllChanged.Duplicates := dupIgnore;
    var oWatcher    := TFileWatcher.Create;
    try
      oWatcher.OnFileChanged := HandleChange;
      oWatcher.OnOverflow := HandleOverflow;
      oWatcher.AddWatch( sDir );
      Assert.IsTrue( RepeatUntilReported(
          procedure
          begin
            TFile.WriteAllText( sFirst, 'one' );
          end, sFirst, 10000 ), 'The watcher never started' );
      for var iFolder := 1 to cFolders do
      begin
        var sOther  := TPath.Combine( FRoot, 'S' + IntToStr( iFolder ) );
        TDirectory.CreateDirectory( sOther );
        oWatcher.AddWatch( sOther );
        for var iFile := 1 to cFilesPerFolder do
          CreateFileQuietly( TPath.Combine( sDir, Format( 'U%d_%d.pas', [ iFolder, iFile ] ) ) );
      end;
      var iStart    := GetTickCount64;
      while ( FAllChanged.Count < cFolders * cFilesPerFolder + 1 ) and ( FOverflowDir = '' ) and
        ( GetTickCount64 - iStart < 5000 ) do
        CheckSynchronize( 20 );
      // An overflow would tell the owner to look at the whole folder, so nothing is lost then either
      if FOverflowDir = '' then
        Assert.AreEqual( cFolders * cFilesPerFolder + 1, FAllChanged.Count, 'Changes were lost' )
      else
        Assert.AreEqual( IncludeTrailingPathDelimiter( sDir ), FOverflowDir );
    finally
      oWatcher.Free;
    end;
  finally
    FreeAndNil( FAllChanged );
  end;
end;

procedure TTestFileWatcher.TestStuckWorkerIsLeftBehind;
const
  cEndLimitMs       = 9000;
begin
  var sDir          := TPath.Combine( FRoot, 'stuck' );
  TDirectory.CreateDirectory( sDir );
  var sFile         := TPath.Combine( sDir, 'Unit1.pas' );
  CreateFileQuietly( sFile );
  var iKept         := KeepLoadedRequests;

  var oBefore       := ProcessThreadIds;
  var oWatcher      := TFileWatcher.Create;
  oWatcher.OnFileChanged := HandleChange;
  oWatcher.OnOverflow := HandleOverflow;
  oWatcher.AddWatch( sDir );
  var bStarted      := RepeatUntilReported(
    procedure
    begin
      TFile.AppendAllText( sFile, 'two' );
    end, sFile, 10000 );
  var hWorker       : THandle := 0;
  var oAfter        := ProcessThreadIds;
  for var iId in oAfter do
    if not oBefore.Contains( iId ) then
      hWorker       := OpenThread( cThreadSuspendResume or SYNCHRONIZE, False, iId );
  oAfter.Free;
  oBefore.Free;
  Assert.IsTrue( bStarted, 'The watcher never started' );
  Assert.AreNotEqual( THandle( 0 ), hWorker, 'Worker thread not found' );

  SuspendThread( hWorker );
  // A change the worker finds when it comes back
  TFile.AppendAllText( sFile, 'three' );
  var oEnder        := TThread.CreateAnonymousThread(
    procedure
    begin
      oWatcher.Free;
    end );
  oEnder.FreeOnTerminate := False;
  oEnder.Start;
  var bEnded        := WaitForSingleObject( oEnder.Handle, cEndLimitMs ) = WAIT_OBJECT_0;
  CheckSynchronize;
  FChanged          := '';
  ResumeThread( hWorker );
  oEnder.WaitFor;
  oEnder.Free;
  var bWorkerEnded  := WaitForSingleObject( hWorker, 10000 ) = WAIT_OBJECT_0;
  CloseHandle( hWorker );
  while CheckSynchronize do
    ;
  Assert.IsTrue( bEnded, 'the watcher waited for a worker that does not end' );
  Assert.IsTrue( bWorkerEnded, 'the worker left behind never ended' );
  Assert.AreEqual( '', FChanged, 'a freed watcher reported a change' );
  Assert.AreEqual( iKept + 1, KeepLoadedRequests, 'the worker''s code must stay loaded' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFileWatcher );

end.

