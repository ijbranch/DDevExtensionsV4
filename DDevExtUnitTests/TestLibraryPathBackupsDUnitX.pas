{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>LibraryPathBackups.TLibraryPathBackupManager</c>, the backup
/// history the IDE Path Sorter and IDE Path Compactor share. Each test works on its own
/// history file in a fresh temporary folder.
/// </summary>
unit TestLibraryPathBackupsDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests that the shared backup history never loses, mis-dates or silently discards a backup.</summary>
  [ TestFixture ]
  TTestLibraryPathBackups = class
  private
    /// <summary>Temporary folder holding this test's history file.</summary>
    FFolder: string;
    /// <summary>The history file under test.</summary>
    FFileName: string;
  public
    /// <summary>Initialises COM for MSXML and creates the temporary folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the temporary folder and releases COM.</summary>
    [ TearDown ]
    procedure TearDown;

    /// <summary>
    /// Two managers on one file (the Sorter's and the Compactor's, or two IDEs) never erase each
    /// other's backups: each change reloads the file first. The earlier manager saved its stale
    /// in-memory list over the file and lost the other's entries (audit E3).
    /// </summary>
    [ Test ]
    procedure TestTwoManagersKeepEachOthersBackups;
    /// <summary>
    /// A pinned ("Before compaction") backup survives any number of later backups of the same set;
    /// only unpinned ones are trimmed to the cap (audit E24).
    /// </summary>
    [ Test ]
    procedure TestPinnedBackupNeverTrimmed;
    /// <summary>
    /// Timestamps are written in ISO 8601 and read back to the second, whatever the locale
    /// (audit E25).
    /// </summary>
    [ Test ]
    procedure TestTimestampRoundTripsAsIso8601;
    /// <summary>
    /// A history written by an older build (no Id, locale timestamp) still loads, gets an Id that is
    /// the same on every read and across a save, and can be deleted by it. Its locale timestamp is
    /// never interpreted (day and month could swap) and survives a save unchanged (audit E25).
    /// </summary>
    [ Test ]
    procedure TestLegacyEntryHasStableIdAndCanBeDeleted;
    /// <summary>
    /// The older builds' history file is imported while the new file does not exist, is never
    /// written, and stops feeding the new history once that exists, so a build of either age cannot
    /// damage the other's history.
    /// </summary>
    [ Test ]
    procedure TestOlderBuildsFileImportedReadOnly;
    /// <summary>
    /// An unreadable history is moved aside to a <c>.corrupt-*</c> file and reported, never silently
    /// replaced by the next backup (audit E17).
    /// </summary>
    [ Test ]
    procedure TestCorruptHistoryIsSetAsideAndReported;
    /// <summary>
    /// A failure while reading the history that is not about the file ( here a list index error, standing for any
    /// fault of ours ) reaches the caller and leaves the history where it is: it was renamed to a
    /// <c>.corrupt-*</c> file as though the file were damaged.
    /// </summary>
    [ Test ]
    procedure TestReaderFaultLeavesTheHistoryAlone;
    /// <summary>
    /// A history that parses but holds elements where a backup's paths belong ( edited by hand ) is damaged content too:
    /// it is set aside and a new one started, where the XML layer's own exception reached the caller.
    /// </summary>
    [ Test ]
    procedure TestHistoryWithElementsForPathsIsSetAside;
    /// <summary>
    /// Making or deleting a backup answers False with a reason only for what the history file does; a fault of ours
    /// goes on.  It came back as "Failed to create backup ... Continue anyway?", an invitation to write the registry
    /// with no backup.
    /// </summary>
    [ Test ]
    procedure TestOnlyFileFailuresBecomeLastError;
    /// <summary>
    /// A history that cannot be opened is reported as a backup error and left where it is: only content that does
    /// not parse is set aside.
    /// </summary>
    [ Test ]
    procedure TestUnopenableHistoryIsLeftAlone;
    /// <summary>
    /// The older builds' history that cannot be opened now ( another program holds it ) stops the backup with a reason.  It
    /// was taken for one that cannot be read, a new history was started without it, and it was never looked at again.
    /// </summary>
    [ Test ]
    procedure TestUnopenableOlderHistoryIsTriedAgain;
    /// <summary>
    /// An entry whose path type this version does not know keeps that type's name through a save, is shown by it,
    /// and belongs to no path set: it was turned into a Library Path backup, and restoring it overwrote that path.
    /// </summary>
    [ Test ]
    procedure TestUnknownPathTypeIsKeptAndNeverASearchPath;
    /// <summary>
    /// Namespace prefix backups are written under the name older builds read, and read under either name: the
    /// registry value's name is not the history's.
    /// </summary>
    [ Test ]
    procedure TestNamespaceBackupsKeepTheirStoredName;
    /// <summary>
    /// The history is read from the older builds' file only while the new one does not exist: an export left those
    /// backups out although the Path Sorter showed them.
    /// </summary>
    [ Test ]
    procedure TestHistoryToReadFallsBackToTheOlderFile;
    /// <summary>Proves a history is refused before it replaces another when it is damaged, empty or something else, and that one
    /// this version wrote is accepted.</summary>
    [ Test ]
    procedure TestOnlyAReadableHistoryPassesTheCheck;
    /// <summary>Proves several values are saved together with one description, and none when one is empty.</summary>
    [ Test ]
    procedure TestCreateBackupsAllOrNone;
    /// <summary>Proves the backups of one compaction are found from any of them, and only those: undoing a compaction
    /// took one restore per platform and path type.</summary>
    [ Test ]
    procedure TestBackupsOfCompaction;
    /// <summary>Proves the list starts with the backup made last, and that the backups of one compaction are found in that
    /// order too: the one to undo the latest change was at the end of the list.</summary>
    [ Test ]
    procedure TestNewestFirst;
    /// <summary>Proves both history files are named after the Delphi version.</summary>
    [ Test ]
    procedure TestHistoryFileNames;
    /// <summary>
    /// Proves an IDE started with <c>-r</c> keeps its backups apart: those of the normal profile, older versions' files
    /// included, are neither offered there nor changed, and its own are not offered in the normal profile, whose paths
    /// they are not.
    /// </summary>
    [ Test ]
    procedure TestOtherProfileHasItsOwnHistory;
    /// <summary>
    /// Proves a description with a character XML cannot hold is saved and the history can still be read: every stored
    /// backup was set aside with it at the next read.
    /// </summary>
    [ Test ]
    procedure TestControlCharacterInDescriptionKeepsTheHistory;
    /// <summary>
    /// Proves a path value with such a character is refused with its name, not saved changed: a restore would put back
    /// another value.
    /// </summary>
    [ Test ]
    procedure TestControlCharacterInPathsIsRefusedByName;
  end;

implementation

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.Classes, System.IOUtils, System.DateUtils,
  System.Generics.Collections,
  PathCompactorCore, LibraryPathBackups;

type
  /// <summary>A manager whose history read fails with an exception the test chooses.</summary>
  TFailingReadManager = class( TLibraryPathBackupManager )
  public
    /// <summary>The class of the exception <see cref="ReadHistory"/> raises.</summary>
    FailWith: ExceptClass;
  protected
    /// <summary>Raises <see cref="FailWith"/> in place of reading.</summary>
    /// <param name="AFileName">Not used.</param>
    /// <param name="AList">Not used.</param>
    /// <exception cref="Exception">Always: an instance of FailWith.</exception>
    procedure ReadHistory( const AFileName: string; AList: TList<TPathBackup> ); override;
  end;

procedure TFailingReadManager.ReadHistory( const AFileName: string; AList: TList<TPathBackup> );
begin
  raise FailWith.Create( 'made to fail by the test' );
end;

procedure TTestLibraryPathBackups.Setup;
begin
  CoInitializeEx( nil, COINIT_APARTMENTTHREADED );
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtBackupTest-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );
  FFileName         := TPath.Combine( FFolder, 'LibraryPathBackups37.xml' );
end;

procedure TTestLibraryPathBackups.TearDown;
begin
  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  CoUninitialize;
  // the fixture outlives the test: a string kept here counts as memory the test leaked
  FFolder           := '';
  FFileName         := '';
end;

procedure TTestLibraryPathBackups.TestTwoManagersKeepEachOthersBackups;
begin
  var Sorter        := TLibraryPathBackupManager.Create( FFileName );
  var Compactor     := TLibraryPathBackupManager.Create( FFileName );
  try
    // The Sorter's manager has seen the (empty) file before the Compactor writes.
    Assert.AreEqual( 0, Integer( Length( Sorter.GetAllBackups ) ) );
    Assert.IsTrue( Compactor.CreateBackup( lptSearchPath, 'Win64', 'C:\A', CompactionBackupPrefix + ' x' ),
      Compactor.LastError );
    Assert.IsTrue( Sorter.CreateBackup( lptSearchPath, 'Win64', 'C:\B', 'Before apply' ), Sorter.LastError );

    var All         := Compactor.GetAllBackups;
    Assert.AreEqual( 2, Integer( Length( All ) ), 'one manager erased the other''s backup' );
    Assert.AreEqual( 'C:\A', All[ 0 ].Paths );
    Assert.AreEqual( 'C:\B', All[ 1 ].Paths );
  finally
    Compactor.Free;
    Sorter.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestPinnedBackupNeverTrimmed;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Manager.MaxBackupsPerType := 2;
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\Pinned', 'Before compaction 2026-11-09', True ) );
    for var I := 1 to 5 do
      Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\U' + IntToStr( I ), 'Before apply' ) );

    var All         := Manager.GetBackups( lptSearchPath, 'Win64' );
    Assert.AreEqual( 3, Integer( Length( All ) ), 'cap of 2 unpinned plus the pinned one' );
    Assert.AreEqual( 'C:\Pinned', All[ 0 ].Paths, 'the pinned backup was trimmed' );
    Assert.IsTrue( All[ 0 ].Pinned );
    Assert.AreEqual( 'C:\U4', All[ 1 ].Paths, 'the oldest unpinned ones go first' );
    Assert.AreEqual( 'C:\U5', All[ 2 ].Paths );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestTimestampRoundTripsAsIso8601;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    var Before      := RecodeMilliSecond( Now, 0 );
    Assert.IsTrue( Manager.CreateBackup( lptBrowsingPath, 'Win32', 'C:\X', 'Manual' ) );
    var Backup      := Manager.GetAllBackups[ 0 ];
    Assert.IsTrue( Abs( SecondsBetween( Before, Backup.Timestamp ) ) <= 2, 'timestamp lost or mis-parsed' );
    var Text        := TFile.ReadAllText( FFileName );
    Assert.IsTrue( Pos( 'Timestamp="' + FormatDateTime( 'yyyy"-"mm"-"dd"T"', Backup.Timestamp ), Text ) > 0,
      'the timestamp is not stored in ISO 8601' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestLegacyEntryHasStableIdAndCanBeDeleted;
const
  // As an older build wrote it: no Id, timestamps in that machine's locale. Both are
  // ambiguous or unreadable in some locale, so neither may be interpreted.
  LegacyTimeA       = '03/04/2026 13:03:51';
  LegacyTimeB       = '31/08/2026 10:09:21';
begin
  TFile.WriteAllText( FFileName,
    '<?xml version="1.0" encoding="UTF-8"?>' +
    '<LibraryPathBackups>' +
    '<Backup PathType="Search Path" Platform="Win64" Timestamp="' + LegacyTimeA +
    '" Description="Before apply">C:\Old</Backup>' +
    '<Backup PathType="Search Path" Platform="Win64" Timestamp="' + LegacyTimeB + '" ' +
    'Description="Before compaction 2026-08-31 10:09">C:\Compacted</Backup>' +
    '</LibraryPathBackups>', TEncoding.UTF8 );

  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    var First       := Manager.GetAllBackups;
    var Second      := Manager.GetAllBackups;
    Assert.AreEqual( 2, Integer( Length( First ) ) );
    Assert.AreEqual( First[ 0 ].Id, Second[ 0 ].Id, 'a legacy entry''s Id changed between reads' );
    Assert.AreNotEqual( First[ 0 ].Id, First[ 1 ].Id );
    Assert.AreEqual( 'C:\Old', First[ 0 ].Paths );
    Assert.IsTrue( First[ 1 ].Pinned, 'a legacy "Before compaction" entry must be treated as pinned' );

    // The locale timestamp is kept as written, never guessed at (day and month could swap).
    Assert.IsTrue( First[ 0 ].Timestamp = 0, 'a locale timestamp was interpreted' );
    Assert.AreEqual( LegacyTimeA, First[ 0 ].TimestampText );
    Assert.AreEqual( LegacyTimeA, First[ 0 ].DisplayTime );

    // A save (here, a new backup) must write it back unchanged, not drop it.
    Assert.IsTrue( Manager.CreateBackup( lptBrowsingPath, 'Win32', 'C:\New', 'Manual' ), Manager.LastError );
    var AfterSave   := Manager.GetAllBackups;
    Assert.AreEqual( 3, Integer( Length( AfterSave ) ) );
    Assert.AreEqual( LegacyTimeA, AfterSave[ 0 ].TimestampText, 'a save lost the legacy timestamp' );
    Assert.AreEqual( LegacyTimeB, AfterSave[ 1 ].TimestampText, 'a save lost the legacy timestamp' );
    Assert.AreEqual( First[ 0 ].Id, AfterSave[ 0 ].Id, 'the legacy Id changed across a save' );

    Assert.IsTrue( Manager.DeleteBackup( First[ 0 ].Id ), Manager.LastError );
    var Remaining   := Manager.GetAllBackups;
    Assert.AreEqual( 2, Integer( Length( Remaining ) ) );
    Assert.AreEqual( 'C:\Compacted', Remaining[ 0 ].Paths, 'the wrong backup was deleted' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestOlderBuildsFileImportedReadOnly;
begin
  var LegacyName    := TPath.Combine( FFolder, 'LibraryPathBackups37.old.xml' );
  TFile.WriteAllText( LegacyName,
    '<?xml version="1.0" encoding="UTF-8"?>' +
    '<LibraryPathBackups>' +
    '<Backup PathType="Search Path" Platform="Win64" Timestamp="15/03/2026 13:03:51" ' +
    'Description="Before apply">C:\Old</Backup>' +
    '</LibraryPathBackups>', TEncoding.UTF8 );
  var LegacyBytes   := TFile.ReadAllBytes( LegacyName );

  var Manager       := TLibraryPathBackupManager.Create( FFileName, LegacyName );
  try
    var Imported    := Manager.GetAllBackups;
    Assert.AreEqual( 1, Integer( Length( Imported ) ), 'the older history was not imported' );
    Assert.AreEqual( 'C:\Old', Imported[ 0 ].Paths );

    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\New', 'Manual' ), Manager.LastError );
    Assert.IsTrue( TFile.Exists( FFileName ), 'the new history file was not created' );
    var All         := Manager.GetAllBackups;
    Assert.AreEqual( 2, Integer( Length( All ) ), 'the imported entry was lost on the first save' );

    var After       := TFile.ReadAllBytes( LegacyName );
    Assert.IsTrue( ( Length( After ) = Length( LegacyBytes ) ) and
      CompareMem( Pointer( After ), Pointer( LegacyBytes ), Length( After ) ), 'the older history file was written' );

    // Once the new file exists, a change by an older build to its own file cannot reach it.
    TFile.WriteAllText( LegacyName, '<LibraryPathBackups/>', TEncoding.UTF8 );
    Assert.AreEqual( 2, Integer( Length( Manager.GetAllBackups ) ), 'the older file still feeds the new history' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestReaderFaultLeavesTheHistoryAlone;
begin
  TFile.WriteAllText( FFileName, '<LibraryPathBackups/>', TEncoding.UTF8 );

  var Manager       := TFailingReadManager.Create( FFileName );
  try
    Manager.FailWith := EListError;
    Assert.WillRaise(
      procedure
      begin
        Manager.GetAllBackups;
      end, EListError, 'a fault of ours was taken for a damaged file' );
    Assert.IsTrue( TFile.Exists( FFileName ), 'the history was moved' );
    Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( FFolder, '*.corrupt-*' ) ) ),
      'a good history was set aside as corrupt' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestHistoryWithElementsForPathsIsSetAside;
begin
  TFile.WriteAllText( FFileName, '<LibraryPathBackups><Backup PathType="Search Path" Platform="Win64"><X/><Y/></Backup>' +
    '</LibraryPathBackups>', TEncoding.UTF8 );

  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\New', 'Manual' ), Manager.LastError );
    Assert.AreEqual( 1, Integer( Length( TDirectory.GetFiles( FFolder, '*.corrupt-*' ) ) ), 'not kept aside' );
    Assert.AreEqual( 1, Integer( Length( Manager.GetAllBackups ) ) );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestOnlyFileFailuresBecomeLastError;
begin
  TFile.WriteAllText( FFileName, '<LibraryPathBackups/>', TEncoding.UTF8 );

  var Manager       := TFailingReadManager.Create( FFileName );
  try
    Manager.FailWith := EFOpenError;
    Assert.IsFalse( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\A', 'Manual' ), 'create, file not opened' );
    Assert.IsTrue( Manager.LastError <> '', 'no reason given' );
    Assert.IsFalse( Manager.DeleteBackup( 'any' ), 'delete, file not opened' );

    Manager.FailWith := EListError;
    Assert.WillRaise(
      procedure
      begin
        Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\A', 'Manual' );
      end, EListError, 'create hid a fault of ours' );
    Assert.WillRaise(
      procedure
      begin
        Manager.DeleteBackup( 'any' );
      end, EListError, 'delete hid a fault of ours' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestUnopenableHistoryIsLeftAlone;
begin
  TFile.WriteAllText( FFileName, '<LibraryPathBackups/>', TEncoding.UTF8 );

  var Manager       := TFailingReadManager.Create( FFileName );
  try
    Manager.FailWith := EFOpenError;
    Assert.WillRaise(
      procedure
      begin
        Manager.GetAllBackups;
      end, ELibraryPathBackupError, 'a file that could not be opened was not reported as a backup error' );
    Assert.IsTrue( TFile.Exists( FFileName ), 'the history was moved' );
    Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( FFolder, '*.corrupt-*' ) ) ),
      'a history that could not be opened was set aside as corrupt' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestUnopenableOlderHistoryIsTriedAgain;
begin
  var LegacyName    := TPath.Combine( FFolder, 'LibraryPathBackups37.old.xml' );
  TFile.WriteAllText( LegacyName, '<LibraryPathBackups/>', TEncoding.UTF8 );

  var Manager       := TFailingReadManager.Create( FFileName, LegacyName );
  try
    for var Failure in TArray<ExceptClass>.Create( EFOpenError, EInOutError, EOSError ) do
    begin
      Manager.FailWith := Failure;
      Assert.IsFalse( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\A', 'Manual' ), Failure.ClassName );
      Assert.IsTrue( Manager.LastError.Contains( LegacyName ), 'the reason does not name the file: ' + Manager.LastError );
      Assert.IsFalse( TFile.Exists( FFileName ), 'a new history was started without the older one' );
    end;

    // Damaged for good: the backups start afresh, and the user is told once
    Manager.FailWith := ELibraryPathBackupError;
    Assert.AreEqual( 0, Integer( Length( Manager.GetAllBackups ) ) );
    Assert.IsTrue( Manager.TakeNotice.Contains( LegacyName ), 'no notice' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestCorruptHistoryIsSetAsideAndReported;
begin
  TFile.WriteAllText( FFileName, '<LibraryPathBackups><Backup PathType="Search', TEncoding.UTF8 );

  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\New', 'Manual' ), Manager.LastError );
    Assert.IsTrue( Manager.TakeNotice <> '', 'the user was not told the history was unreadable' );
    Assert.AreEqual( 1, Integer( Length( TDirectory.GetFiles( FFolder, '*.corrupt-*' ) ) ),
      'the unreadable history was not kept aside' );
    Assert.AreEqual( 1, Integer( Length( Manager.GetAllBackups ) ) );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestUnknownPathTypeIsKeptAndNeverASearchPath;
begin
  TFile.WriteAllText( FFileName,
    '<?xml version="1.0" encoding="UTF-8"?><LibraryPathBackups>' +
    '<Backup Id="X1" PathType="Future Path" Platform="Win64" Description="Manual">C:\Future</Backup>' +
    '</LibraryPathBackups>', TEncoding.UTF8 );
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Manager.MaxBackupsPerType := 1;
    Assert.AreEqual( 0, Integer( Length( Manager.GetBackups( lptSearchPath, 'Win64' ) ) ),
      'an unknown path type was taken for the Library Path' );
    // Two saves of the set it was mistaken for: neither may trim it or rename it
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\A', 'Manual' ), Manager.LastError );
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\B', 'Manual' ), Manager.LastError );
    var All         := Manager.GetAllBackups;
    Assert.AreEqual( 2, Integer( Length( All ) ) );
    Assert.AreEqual( 'C:\Future', All[ 0 ].Paths );
    Assert.IsFalse( All[ 0 ].HasKnownPathType, 'it could be restored' );
    Assert.AreEqual( 'Future Path', All[ 0 ].PathTypeName );
    Assert.IsTrue( TFile.ReadAllText( FFileName ).Contains( 'PathType="Future Path"' ), 'a save lost the type' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestNamespaceBackupsKeepTheirStoredName;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsTrue( Manager.CreateBackup( lptNamespacePrefixes, 'Win64', 'Vcl;System', 'Manual' ), Manager.LastError );
    var Text        := TFile.ReadAllText( FFileName );
    Assert.IsTrue( Text.Contains( 'PathType="Namespace Prefixes"' ), 'an older build could not read: ' + Text );
    Assert.AreEqual( 1, Integer( Length( Manager.GetBackups( lptNamespacePrefixes, 'Win64' ) ) ) );
    TFile.WriteAllText( FFileName, Text.Replace( 'Namespace Prefixes', 'Namespace Search Path' ), TEncoding.UTF8 );
    Assert.AreEqual( 1, Integer( Length( Manager.GetBackups( lptNamespacePrefixes, 'Win64' ) ) ),
      'the registry value''s name is read too' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestHistoryToReadFallsBackToTheOlderFile;
begin
  var LegacyName    := TPath.Combine( FFolder, 'LibraryPathBackups37.old.xml' );
  Assert.AreEqual( FFileName, BackupHistoryToRead( FFileName, LegacyName ), 'neither exists' );
  TFile.WriteAllText( LegacyName, '<LibraryPathBackups/>' );
  Assert.AreEqual( LegacyName, BackupHistoryToRead( FFileName, LegacyName ) );
  Assert.AreEqual( FFileName, BackupHistoryToRead( FFileName, '' ) );
  TFile.WriteAllText( FFileName, '<LibraryPathBackups/>' );
  Assert.AreEqual( FFileName, BackupHistoryToRead( FFileName, LegacyName ) );
end;

procedure TTestLibraryPathBackups.TestOnlyAReadableHistoryPassesTheCheck;
begin
  var Check         : TProc<string> :=
    procedure( AText: string )
    begin
      TFile.WriteAllText( FFileName, AText );
      Assert.WillRaise(
        procedure
        begin
          CheckBackupHistory( FFileName );
        end, ELibraryPathBackupError, 'accepted: ' + AText );
    end;
  Check( '' );
  Check( '<LibraryPathBackups><Backup Id="1"' );
  Check( '<Project/>' );
  Check( '<LibraryPathBackups><Backup Id="1"><X/><Y/></Backup></LibraryPathBackups>' );
  TFile.Delete( FFileName );
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\A', 'Manual' ), Manager.LastError );
    CheckBackupHistory( FFileName );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestCreateBackupsAllOrNone;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsFalse( Manager.CreateBackups( [ TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\A' ),
        TPathBackup.Snapshot( lptSearchPath, 'Win32', '' ) ], 'x', False ) );
    Assert.AreNotEqual( '', Manager.LastError );
    Assert.AreEqual( 0, Integer( Length( Manager.GetAllBackups ) ), 'nothing saved' );

    Assert.IsTrue( Manager.CreateBackups( nil, 'x', False ), 'nothing to save is no failure' );
    Assert.IsTrue( Manager.CreateBackups( [ TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\A' ),
        TPathBackup.Snapshot( lptBrowsingPath, 'Win32', 'C:\B' ) ], CompactionBackupPrefix + ' 1', False ), Manager.LastError );
    var All         := Manager.GetAllBackups;
    Assert.AreEqual( 2, Integer( Length( All ) ) );
    Assert.AreEqual( 'C:\A', All[ 0 ].Paths );
    Assert.AreEqual( 'C:\B', All[ 1 ].Paths );
    Assert.IsTrue( All[ 1 ].BelongsTo( lptBrowsingPath, 'Win32' ) );
    Assert.IsTrue( All[ 0 ].Pinned and All[ 1 ].Pinned, 'a compaction''s backups are pinned' );
    Assert.AreNotEqual( All[ 0 ].Id, All[ 1 ].Id );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestBackupsOfCompaction;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    var One         := CompactionBackupPrefix + ' 2026-12-24 10:00:01';
    var Two         := CompactionBackupPrefix + ' 2026-12-24 10:00';
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\Other', 'Before apply' ) );
    Assert.IsTrue( Manager.CreateBackups( [ TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\1' ),
        TPathBackup.Snapshot( lptSearchPath, 'Win32', 'C:\2' ) ], One, True ) );
    // Two compactions in one minute, as builds before this one named them
    for var I := 1 to 2 do
      Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\M' + IntToStr( I ), Two, True ) );

    var All         := Manager.GetAllBackups;
    var Found       := BackupsOfCompaction( All, All[ 2 ] );
    Assert.AreEqual( 2, Integer( Length( Found ) ) );
    Assert.AreEqual( 'C:\1', Found[ 0 ].Paths );
    Assert.AreEqual( 'C:\2', Found[ 1 ].Paths );

    Found           := BackupsOfCompaction( All, All[ 0 ] );
    Assert.AreEqual( 1, Integer( Length( Found ) ), 'no compaction' );
    Found           := BackupsOfCompaction( All, All[ 4 ] );
    Assert.AreEqual( 1, Integer( Length( Found ) ), 'cannot be told apart' );
    Assert.AreEqual( 'C:\M2', Found[ 0 ].Paths, 'the one chosen' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestNewestFirst;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\Old', 'First' ) );
    Assert.IsTrue( Manager.CreateBackups( [ TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\1' ),
        TPathBackup.Snapshot( lptSearchPath, 'Win32', 'C:\2' ) ], CompactionBackupPrefix + ' 2026-12-24 10:00:01', True ) );

    var Shown       := NewestFirst( Manager.GetAllBackups );
    Assert.AreEqual( 3, Integer( Length( Shown ) ) );
    Assert.AreEqual( 'C:\2', Shown[ 0 ].Paths );
    Assert.AreEqual( 'C:\1', Shown[ 1 ].Paths );
    Assert.AreEqual( 'C:\Old', Shown[ 2 ].Paths );
    Assert.AreEqual( 2, Integer( Length( BackupsOfCompaction( Shown, Shown[ 1 ] ) ) ), 'the compaction' );
    Assert.AreEqual( 0, Integer( Length( NewestFirst( nil ) ) ), 'no backups' );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestHistoryFileNames;
begin
  Assert.AreEqual( 'C:\X\LibraryPathBackups37.v2.xml', BackupHistoryFile( 'C:\X', '37' ) );
  Assert.AreEqual( 'C:\X\LibraryPathBackups37.xml', OlderBackupHistoryFile( 'C:\X', '37' ) );
end;

procedure TTestLibraryPathBackups.TestOtherProfileHasItsOwnHistory;
const
  cOlder            = '<LibraryPathBackups><Backup Id="1" PathType="Search Path" Platform="Win64" ' +
    'Timestamp="2026-12-01T10:00:00" Description="Manual">C:\%s</Backup></LibraryPathBackups>';
begin
  // As the versions up to 4.1.5 left them:  no profile is named
  TFile.WriteAllText( OlderBackupHistoryFile( FFolder, '37' ), Format( cOlder, [ 'VeryOld' ] ) );
  var Normal        := TLibraryPathBackupManager.CreateForIde( FFolder, '37', 'Software\Embarcadero\BDS\37.0' );
  var Test          := TLibraryPathBackupManager.CreateForIde( FFolder, '37', 'Software\Embarcadero\Test\37.0' );
  try
    Assert.AreEqual( BackupHistoryFile( FFolder, '37' ), Normal.BackupFilename, 'the file older versions use' );
    Assert.AreEqual( 0, Integer( Length( Test.GetAllBackups ) ), 'the oldest file is not the other profile''s' );
    Assert.AreEqual( 'C:\VeryOld', Normal.GetAllBackups[ 0 ].Paths );
    var sHistory    := Format( cOlder, [ 'Old' ] );
    TFile.WriteAllText( Normal.BackupFilename, sHistory );
    Assert.AreEqual( 0, Integer( Length( Test.GetAllBackups ) ), 'nor is the current one' );

    Assert.IsTrue( Test.CreateBackup( lptSearchPath, 'Win64', 'C:\Test', 'Manual' ), Test.LastError );
    Assert.AreEqual( sHistory, TFile.ReadAllText( Normal.BackupFilename ), False, 'the normal history is not written' );
    Assert.IsFalse( Test.DeleteBackup( '1' ), 'nor can one in it be deleted' );
    Assert.AreEqual( 1, Integer( Length( Normal.GetAllBackups ) ) );
    Assert.AreEqual( 'C:\Old', Normal.GetAllBackups[ 0 ].Paths );
    Assert.AreEqual( 'C:\Test', Test.GetAllBackups[ 0 ].Paths );
  finally
    Test.Free;
    Normal.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestControlCharacterInDescriptionKeepsTheHistory;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\A', 'First' ), Manager.LastError );
    Assert.IsTrue( Manager.CreateBackup( lptSearchPath, 'Win64', 'C:\B', 'Two'#11'lines' ), Manager.LastError );
    var All         := Manager.GetAllBackups;
    Assert.AreEqual( '', Manager.TakeNotice, 'the history was set aside' );
    Assert.AreEqual( 2, Integer( Length( All ) ) );
    Assert.AreEqual( 'Two lines', All[ 1 ].Description );
  finally
    Manager.Free;
  end;
end;

procedure TTestLibraryPathBackups.TestControlCharacterInPathsIsRefusedByName;
begin
  var Manager       := TLibraryPathBackupManager.Create( FFileName );
  try
    Assert.IsFalse( Manager.CreateBackup( lptBrowsingPath, 'Win64', 'C:\A'#1';C:\B', 'x' ) );
    Assert.Contains( Manager.LastError, lptBrowsingPath.ToDisplayName );
    Assert.Contains( Manager.LastError, 'Win64' );
    Assert.IsFalse( TFile.Exists( FFileName ), 'nothing is saved' );
  finally
    Manager.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestLibraryPathBackups );

end.

