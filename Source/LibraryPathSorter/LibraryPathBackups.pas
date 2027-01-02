{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The library-path backup history shared by the IDE Path Sorter and the IDE Path
/// Compactor. RTL and XML only, so it is unit-tested outside the IDE.
/// </summary>
/// <remarks>
/// Several writers share one history file: the Sorter, the Compactor, and the
/// 32-bit and 64-bit IDEs when both are running. Every change therefore reloads the
/// file, applies itself and saves, all under a named mutex, so no writer can save a
/// stale in-memory copy over another's backups. The file is replaced atomically
/// (temporary file, then <c>MoveFileEx</c>); a file that cannot be read is moved aside
/// to a <c>.corrupt-*</c> copy and reported, never silently overwritten.  A profile of the IDE ( <c>bds.exe -rTest</c> ) has
/// library paths of its own, so it has a history file of its own.
/// </remarks>
unit LibraryPathBackups;

interface

uses
  System.SysUtils, System.Generics.Collections,
  PathCompactorCore;

type
  /// <summary>Raised when the backup history cannot be read, locked or written.</summary>
  ELibraryPathBackupError = class( Exception );

  /// <summary>Snapshot of one path-type/platform value taken at a point in time.</summary>
  TPathBackup = record
    /// <summary>Stable identifier: a GUID, or a hash of the content for entries written before identifiers existed.</summary>
    Id: string;
    /// <summary>Path type the snapshot belongs to; means nothing unless HasKnownPathType.</summary>
    PathType: TLibraryPathType;
    /// <summary>
    /// The path type's name exactly as stored when this version does not know it ( a newer version's, or an
    /// edited file ); empty otherwise. It is written back unchanged.
    /// </summary>
    UnknownPathType: string;
    /// <summary>Platform name the snapshot belongs to (e.g. "Win32").</summary>
    Platform: string;
    /// <summary>Time the snapshot was taken; zero when an old entry's time is not in ISO 8601 (see TimestampText).</summary>
    Timestamp: TDateTime;
    /// <summary>
    /// The timestamp exactly as an older build wrote it (in that machine's locale) when it is not
    /// ISO 8601; empty otherwise. It is never guessed at (day and month could swap) and is written
    /// back unchanged, so no save ever loses it.
    /// </summary>
    TimestampText: string;
    /// <summary>Semicolon-separated path string captured at Timestamp.</summary>
    Paths: string;
    /// <summary>Free-text description supplied by the user (or auto-generated).</summary>
    Description: string;
    /// <summary>True for a backup that is never trimmed automatically (the one taken before a compaction).</summary>
    Pinned: Boolean;
    /// <summary>A path type's value on a platform, with nothing else filled in.</summary>
    /// <param name="APathType">The path type.</param>
    /// <param name="APlatform">The platform.</param>
    /// <param name="APaths">The value.</param>
    /// <returns>The record.</returns>
    class function Snapshot( APathType: TLibraryPathType; const APlatform, APaths: string ): TPathBackup; static;
    /// <summary>The time for display: local date and time, or an older entry's text as written.</summary>
    /// <returns>The text to show.</returns>
    function DisplayTime: string;
    /// <summary>Tells whether this version knows the snapshot's path type, so it can be restored.</summary>
    /// <returns>False when only UnknownPathType says what it is.</returns>
    function HasKnownPathType: Boolean;
    /// <summary>Tells whether the snapshot is one of a path type and platform.</summary>
    /// <param name="APathType">The path type.</param>
    /// <param name="APlatform">The platform, case ignored.</param>
    /// <returns>True when both match; never for an unknown path type.</returns>
    function BelongsTo( APathType: TLibraryPathType; const APlatform: string ): Boolean;
    /// <summary>The path type for display.</summary>
    /// <returns>Its display name, or an unknown one's name as stored.</returns>
    function PathTypeName: string;
  end;

  /// <summary>Persists library-path snapshots in an XML history file shared by every writer.</summary>
  TLibraryPathBackupManager = class
  private
    /// <summary>Path of the XML file used to persist the history.</summary>
    FBackupFilename: string;
    /// <summary>History file of older builds, imported (read-only) while FBackupFilename does not yet exist.</summary>
    FLegacyFilename: string;
    /// <summary>Maximum unpinned snapshots retained per (PathType, Platform) combination.</summary>
    FMaxBackupsPerType: Integer;
    /// <summary>Message of the last failure, for the caller to show.</summary>
    FLastError: string;
    /// <summary>Notice about a history file that was unreadable and has been set aside; cleared by TakeNotice.</summary>
    FNotice: string;
    /// <summary>Opens (creating if need be) the named mutex that serialises access to the file.</summary>
    /// <returns>The mutex handle, owned by the caller.</returns>
    /// <exception cref="ELibraryPathBackupError">The mutex could not be created or acquired within ten seconds.</exception>
    function AcquireLock: THandle;
    /// <summary>Releases and closes a handle returned by AcquireLock.</summary>
    /// <param name="AMutex">The mutex handle.</param>
    procedure ReleaseLock( AMutex: THandle );
    /// <summary>
    /// Reads the history file; a file whose content does not parse is set aside and noted, giving an empty list.
    /// While the history file does not exist yet, the older builds' file is imported instead
    /// (read only: it is never written, renamed or set aside).
    /// </summary>
    /// <param name="AList">Receives the backups in file order (oldest first).</param>
    /// <exception cref="ELibraryPathBackupError">The file could not be opened ( it is left where it is ), or can be
    /// neither read nor set aside.</exception>
    procedure LoadInto( AList: TList<TPathBackup> );
    /// <summary>Writes the list to a temporary file and moves it over the history file.</summary>
    /// <param name="AList">The backups to persist.</param>
    /// <exception cref="ELibraryPathBackupError">The file could not be written or moved into place.</exception>
    /// <exception cref="EInvalidOpException">Settings were imported in this IDE session: nothing is written before
    /// Delphi restarts.</exception>
    procedure SaveFrom( AList: TList<TPathBackup> );
    /// <summary>Removes the oldest unpinned backups of one set beyond MaxBackupsPerType.</summary>
    /// <param name="AList">The full history.</param>
    /// <param name="APathType">Path type of the set.</param>
    /// <param name="APlatform">Platform of the set.</param>
    procedure TrimSet( AList: TList<TPathBackup>; APathType: TLibraryPathType; const APlatform: string );
  protected
    /// <summary>Reads every Backup element of one history file; virtual so a test can make the read fail.</summary>
    /// <param name="AFileName">The file to read.</param>
    /// <param name="AList">Receives the backups in file order.</param>
    /// <exception cref="ELibraryPathBackupError">The file has no root element.</exception>
    /// <exception cref="Xml.xmldom.EDOMParseError">The file is not well-formed XML.</exception>
    procedure ReadHistory( const AFileName: string; AList: TList<TPathBackup> ); virtual;
  public
    /// <summary>Creates the manager for ABackupFilename; nothing is read until it is needed.</summary>
    /// <param name="ABackupFilename">The XML history file this build reads and writes.</param>
    /// <param name="ALegacyFilename">
    /// The history file older builds use, or empty. Its entries are imported until
    /// ABackupFilename exists; it is never written, so an older build running beside this
    /// one cannot damage this history, nor this one that build's.
    /// </param>
    constructor Create( const ABackupFilename: string; const ALegacyFilename: string = '' );
    /// <summary>Creates the manager for the history of the running IDE's profile.  What older versions kept, in whatever
    /// profile, belongs to the normal one.</summary>
    /// <param name="AFolder">DDevExtensions' settings folder.</param>
    /// <param name="ADelphiVersion">The Delphi version, such as 37.</param>
    /// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
    constructor CreateForIde( const AFolder, ADelphiVersion, ABaseRegistryKey: string );

    /// <summary>Adds a snapshot to the history and trims the set's oldest unpinned ones beyond the cap.</summary>
    /// <param name="PathType">Path type of the snapshot.</param>
    /// <param name="APlatform">Platform of the snapshot.</param>
    /// <param name="APaths">The value to keep.</param>
    /// <param name="ADescription">Free text shown in the Restore list.</param>
    /// <param name="APinned">True to exempt the snapshot from automatic trimming.</param>
    /// <returns>True when the snapshot was saved; False when APaths is empty or saving failed (see LastError).</returns>
    function CreateBackup( PathType: TLibraryPathType; const APlatform, APaths: string;
      const ADescription: string = ''; APinned: Boolean = False ): Boolean;
    /// <summary>Adds several snapshots in one save, all or none of them, and trims their sets as CreateBackup does.
    /// </summary>
    /// <param name="AValues">Path type, platform and value of each; no value may be empty.</param>
    /// <param name="ADescription">Free text shown in the Restore list, the same for all.</param>
    /// <param name="APinned">True to exempt them from automatic trimming.</param>
    /// <returns>True when they were saved, also when there are none; False when one is empty or holds a character XML cannot
    /// keep, or saving failed ( see LastError ).</returns>
    function CreateBackups( const AValues: TArray<TPathBackup>; const ADescription: string; APinned: Boolean ): Boolean;
    /// <summary>Returns the snapshots for the supplied path type and platform, read fresh from the file.</summary>
    /// <param name="PathType">Path type to filter on.</param>
    /// <param name="APlatform">Platform to filter on.</param>
    /// <returns>The matching snapshots, oldest first.</returns>
    /// <exception cref="ELibraryPathBackupError">The history is locked by another IDE, could not be opened, or is unreadable and could not be
    /// set aside.</exception>
    function GetBackups( PathType: TLibraryPathType; const APlatform: string ): TArray<TPathBackup>;
    /// <summary>Returns every snapshot in the history, read fresh from the file.</summary>
    /// <returns>All snapshots, oldest first.</returns>
    /// <exception cref="ELibraryPathBackupError">The history is locked by another IDE, could not be opened, or is unreadable and could not be
    /// set aside.</exception>
    function GetAllBackups: TArray<TPathBackup>;
    /// <summary>Removes the snapshot with the given identifier from the history.</summary>
    /// <param name="AId">The snapshot's Id.</param>
    /// <returns>True when it was found and the history saved; False otherwise (see LastError).</returns>
    function DeleteBackup( const AId: string ): Boolean;
    /// <summary>Returns, and clears, a notice about a history file that could not be read and was set aside.</summary>
    /// <returns>The notice text, or empty.</returns>
    function TakeNotice: string;

    /// <summary>Maximum unpinned snapshots retained per (PathType, Platform) combination.</summary>
    property MaxBackupsPerType: Integer read FMaxBackupsPerType write FMaxBackupsPerType;
    /// <summary>Path of the XML file used to persist the history.</summary>
    property BackupFilename: string read FBackupFilename;
    /// <summary>Message of the last failed operation.</summary>
    property LastError: string read FLastError;
  end;

const
  /// <summary>Description prefix of the backups taken before a compaction; such entries are pinned.</summary>
  CompactionBackupPrefix = 'Before compaction';

/// <summary>The backups taken together before one compaction.</summary>
/// <param name="AAll">The history.</param>
/// <param name="AChosen">One of its backups.</param>
/// <returns>Every backup of that compaction, in the order given; only <paramref name="AChosen"/> when it is no such
/// backup, or when they cannot be told apart ( the description of older ones has no seconds, so two compactions in
/// the same minute share it ).</returns>
function BackupsOfCompaction( const AAll: TArray<TPathBackup>; const AChosen: TPathBackup ): TArray<TPathBackup>;

/// <summary>The backups as the Backup History lists them.</summary>
/// <param name="ABackups">The history, oldest first.</param>
/// <returns>The same backups, newest first.</returns>
function NewestFirst( const ABackups: TArray<TPathBackup> ): TArray<TPathBackup>;

/// <summary>The history file this version reads and writes.</summary>
/// <param name="AFolder">DDevExtensions' settings folder.</param>
/// <param name="ADelphiVersion">The Delphi version, such as 37.</param>
/// <param name="AProfile">The IDE profile ( <see cref="PathCompactorEnvVars.IdeProfileName"/> ); empty for the normal
/// one.</param>
/// <returns>The full path.</returns>
function BackupHistoryFile( const AFolder, ADelphiVersion: string; const AProfile: string = '' ): string;

/// <summary>The history file builds before 3.24.16 used, which is only read.</summary>
/// <param name="AFolder">DDevExtensions' settings folder.</param>
/// <param name="ADelphiVersion">The Delphi version, such as 37.</param>
/// <returns>The full path.</returns>
function OlderBackupHistoryFile( const AFolder, ADelphiVersion: string ): string;

/// <summary>The file the backup history is read from now: the history file, or while it does not exist yet the
/// older builds' one, when there is one.</summary>
/// <param name="ABackupFilename">The history file this build writes.</param>
/// <param name="ALegacyFilename">The older builds' file, or empty.</param>
/// <returns>The file to read; it exists unless neither does.</returns>
function BackupHistoryToRead( const ABackupFilename, ALegacyFilename: string ): string;

/// <summary>Checks that a file is a backup history this version can read, before it takes the place of another.</summary>
/// <param name="AFileName">The file.</param>
/// <exception cref="ELibraryPathBackupError">It is damaged, or no backup history.</exception>
procedure CheckBackupHistory( const AFileName: string );

implementation

uses
  Winapi.Windows, System.Classes, System.DateUtils, System.Hash, System.Variants, System.Win.ComObj, Xml.xmldom, Xml.XMLIntf,
  SimpleXmlIntf, SimpleXmlImport, SimpleXmlDoc, PluginConfigCore, PathCompactorEnvVars;

const
  /// <summary>
  /// The history's name for namespace prefixes. Not the registry value's, which was wrong until it was corrected
  /// to <c>Namespace Search Path</c>: older builds read this one, and would take another for the Search Path.
  /// </summary>
  NamespacePrefixesKey = 'Namespace Prefixes';
  /// <summary>The history's root element, the same in every version.</summary>
  HistoryRoot       = 'LibraryPathBackups';

/// <summary>The name a path type is stored under in the history.</summary>
/// <param name="APathType">The path type.</param>
/// <returns>The registry value's name, apart from namespace prefixes.</returns>
function HistoryPathTypeName( APathType: TLibraryPathType ): string;
begin
  if APathType = lptNamespacePrefixes then
    Result          := NamespacePrefixesKey
  else
    Result          := APathType.ToRegistryValueName;
end;

function BackupHistoryFile( const AFolder, ADelphiVersion, AProfile: string ): string;
begin
  var sProfile      := '';
  if AProfile <> '' then
    sProfile        := '.profile-' + AProfile;
  Result            := AFolder + '\LibraryPathBackups' + ADelphiVersion + sProfile + '.v2.xml';
end;

function OlderBackupHistoryFile( const AFolder, ADelphiVersion: string ): string;
begin
  Result            := AFolder + '\LibraryPathBackups' + ADelphiVersion + '.xml';
end;

function BackupsOfCompaction( const AAll: TArray<TPathBackup>; const AChosen: TPathBackup ): TArray<TPathBackup>;
begin
  Result            := [ AChosen ];
  if not AChosen.Pinned or not AChosen.HasKnownPathType or
    not AChosen.Description.StartsWith( CompactionBackupPrefix, True ) then
    Exit;

  var Together      : TArray<TPathBackup> := nil;
  for var Backup in AAll do
  begin
    if ( Backup.Description <> AChosen.Description ) or not Backup.HasKnownPathType then
      Continue;
    for var Earlier in Together do
      if Earlier.BelongsTo( Backup.PathType, Backup.Platform ) then
        Exit; // two of one path set: more than one compaction
    Together        := Together + [ Backup ];
  end;
  Result            := Together;
end;

function NewestFirst( const ABackups: TArray<TPathBackup> ): TArray<TPathBackup>;
begin
  SetLength( Result, Length( ABackups ) );
  for var I := 0 to High( ABackups ) do
    Result[ High( ABackups ) - I ] := ABackups[ I ];
end;

function BackupHistoryToRead( const ABackupFilename, ALegacyFilename: string ): string;
begin
  Result            := ABackupFilename;
  if not FileExists( ABackupFilename ) and ( ALegacyFilename <> '' ) and FileExists( ALegacyFilename ) then
    Result          := ALegacyFilename;
end;

{ TPathBackup }

class function TPathBackup.Snapshot( APathType: TLibraryPathType; const APlatform, APaths: string ): TPathBackup;
begin
  Result            := Default( TPathBackup );
  Result.PathType   := APathType;
  Result.Platform   := APlatform;
  Result.Paths      := APaths;
end;

function TPathBackup.HasKnownPathType: Boolean;
begin
  Result            := UnknownPathType = '';
end;

function TPathBackup.BelongsTo( APathType: TLibraryPathType; const APlatform: string ): Boolean;
begin
  Result            := HasKnownPathType and ( PathType = APathType ) and SameText( Platform, APlatform );
end;

function TPathBackup.PathTypeName: string;
begin
  if HasKnownPathType then
    Result          := PathType.ToDisplayName
  else
    Result          := UnknownPathType;
end;

function TPathBackup.DisplayTime: string;
begin
  if ( TimestampText <> '' ) then
    Result          := TimestampText
  else if ( Timestamp = 0 ) then
    Result          := '(unknown)'
  else
    Result          := DateTimeToStr( Timestamp );
end;

{ TLibraryPathBackupManager }

constructor TLibraryPathBackupManager.Create( const ABackupFilename, ALegacyFilename: string );
begin
  inherited Create;
  FBackupFilename   := ABackupFilename;
  FLegacyFilename   := ALegacyFilename;
  FMaxBackupsPerType := 10;
end;

constructor TLibraryPathBackupManager.CreateForIde( const AFolder, ADelphiVersion, ABaseRegistryKey: string );
begin
  var sProfile      := IdeProfileName( ABaseRegistryKey );
  var sOlder        := '';
  if sProfile = '' then
    sOlder          := OlderBackupHistoryFile( AFolder, ADelphiVersion );
  Create( BackupHistoryFile( AFolder, ADelphiVersion, sProfile ), sOlder );
end;

function TLibraryPathBackupManager.AcquireLock: THandle;
begin
  // One mutex per history file, visible to every IDE in this session (32-bit and 64-bit).
  var Name          := 'Local\DDevExtensions.LibraryPathBackups.' +
    THashMD5.GetHashString( AnsiLowerCase( ExpandFileName( FBackupFilename ) ) );
  Result            := CreateMutex( nil, False, PChar( Name ) );
  if ( Result = 0 ) then
    raise ELibraryPathBackupError.CreateFmt( 'Cannot create the backup-history lock: %s',
      [ SysErrorMessage( GetLastError ) ] );
  case WaitForSingleObject( Result, 10000 ) of
    WAIT_OBJECT_0, WAIT_ABANDONED:
      ;
  else
    CloseHandle( Result );
    raise ELibraryPathBackupError.Create( 'The backup history is locked by another IDE; try again.' );
  end;
end;

procedure TLibraryPathBackupManager.ReleaseLock( AMutex: THandle );
begin
  ReleaseMutex( AMutex );
  CloseHandle( AMutex );
end;

/// <summary>Reads every Backup element of one history file into AList.</summary>
/// <param name="AFileName">The file to read.</param>
/// <param name="AList">Receives the backups in file order.</param>
/// <exception cref="ELibraryPathBackupError">The file has no root element.</exception>
/// <exception cref="Xml.xmldom.EDOMParseError">The file is not well-formed XML.</exception>
procedure ReadHistoryFile( const AFileName: string; AList: TList<TPathBackup> );
begin
  var Doc           := LoadXmlDocument( AFileName );
  var Root          := Doc.DocumentElement;
  if ( Root = nil ) then
    raise ELibraryPathBackupError.Create( 'The file has no root element.' );

  for var I := 0 to Root.ChildNodes.Count - 1 do
  begin
    var Node        := Root.ChildNodes[ I ];
    if ( Node.NodeName <> 'Backup' ) then
      Continue;

    var Backup      := Default( TPathBackup );
    var PathTypeStr := VarToStr( Node.Attributes[ 'PathType' ] );
    // Kept as written until it is found: a type this version does not know must not pass for another
    Backup.UnknownPathType := PathTypeStr;
    if PathTypeStr = '' then
      Backup.UnknownPathType := '(none)';
    for var PathType := Low( TLibraryPathType ) to High( TLibraryPathType ) do
      if SameText( HistoryPathTypeName( PathType ), PathTypeStr ) or
        SameText( PathType.ToRegistryValueName, PathTypeStr ) then
      begin
        Backup.PathType := PathType;
        Backup.UnknownPathType := '';
        Break;
      end;
    Backup.Platform := VarToStr( Node.Attributes[ 'Platform' ] );
    var TimeText    := VarToStr( Node.Attributes[ 'Timestamp' ] );
    // Only ISO 8601 is interpreted. Text an older build wrote in its locale is kept as it
    // is: parsing it in today's locale could swap day and month without any sign.
    if not TryISO8601ToDate( TimeText, Backup.Timestamp, False ) then
    begin
      Backup.Timestamp := 0;
      Backup.TimestampText := TimeText;
    end;
    Backup.Description := VarToStr( Node.Attributes[ 'Description' ] );
    Backup.Paths    := VarToStr( Node.NodeValue );
    Backup.Pinned   := SameText( VarToStr( Node.Attributes[ 'Pinned' ] ), 'true' ) or
      Backup.Description.StartsWith( CompactionBackupPrefix, True );
    Backup.Id       := VarToStr( Node.Attributes[ 'Id' ] );
    if ( Backup.Id = '' ) then
      // An entry from before identifiers existed: derive a stable one, so it can be
      // found again after the file is re-read.
      Backup.Id     := 'legacy-' + THashMD5.GetHashString( PathTypeStr + '|' + Backup.Platform + '|' + TimeText + '|' +
        Backup.Description + '|' + Backup.Paths );
    AList.Add( Backup );
  end;
end;

procedure CheckBackupHistory( const AFileName: string );
begin
  var Backups       := TList<TPathBackup>.Create;
  try
    try
      if not SameText( LoadXmlDocument( AFileName ).DocumentElement.NodeName, HistoryRoot ) then
        raise ELibraryPathBackupError.Create( 'It is not a library path backup history.' );
      ReadHistoryFile( AFileName, Backups );
    except
      on E: EDOMParseError do
        raise ELibraryPathBackupError.Create( E.Message );
      on E: EXMLDocError do // elements where a value belongs
        raise ELibraryPathBackupError.Create( E.Message );
    end;
  finally
    Backups.Free;
  end;
end;

procedure TLibraryPathBackupManager.ReadHistory( const AFileName: string; AList: TList<TPathBackup> );
begin
  ReadHistoryFile( AFileName, AList );
end;

procedure TLibraryPathBackupManager.LoadInto( AList: TList<TPathBackup> );

  /// <summary>Notes that the older builds' history could not be imported; that file is never touched.</summary>
  /// <param name="AWhy">Why it could not be read.</param>
  procedure LegacyNotImported( const AWhy: string );
  begin
    AList.Clear;
    FNotice         := Format( 'The older library-path backup history "%s" could not be read (%s), so it was not ' +
      'imported. The file has been left as it is.', [ FLegacyFilename, AWhy ] );
  end;

  /// <summary>Sets a history whose content does not parse aside, so the next save cannot overwrite it.</summary>
  /// <param name="AWhy">Why it could not be read.</param>
  /// <exception cref="ELibraryPathBackupError">The file could not be renamed.</exception>
  procedure SetAside( const AWhy: string );
  begin
    var Aside       := FBackupFilename + '.corrupt-' + FormatDateTime( 'yyyymmdd-hhnnss', Now );
    if not RenameFile( FBackupFilename, Aside ) then
      raise ELibraryPathBackupError.CreateFmt( 'The library-path backup history "%s" could not be read (%s) ' +
        'and could not be set aside.', [ FBackupFilename, AWhy ] );
    FNotice         := Format( 'The library-path backup history could not be read (%s). It has been moved to "%s" ' +
      'and a new history started.', [ AWhy, Aside ] );
    AList.Clear;
  end;

  /// <summary>Reports a history that could not be opened; its content is unknown, so it stays where it is.</summary>
  /// <param name="AFileName">The history.</param>
  /// <param name="AWhy">Why it could not be opened.</param>
  /// <exception cref="ELibraryPathBackupError">Always.</exception>
  procedure NotOpened( const AFileName, AWhy: string );
  begin
    raise ELibraryPathBackupError.CreateFmt( 'The library-path backup history "%s" could not be opened (%s). ' +
      'It has been left as it is.', [ AFileName, AWhy ] );
  end;

begin
  AList.Clear;

  if not FileExists( FBackupFilename ) then
  begin
    // First use by this build: start from the older builds' history, read only.
    if ( FLegacyFilename <> '' ) and FileExists( FLegacyFilename ) then
      try
        ReadHistory( FLegacyFilename, AList );
      except
        // What a damaged file gives
        on E: EDOMParseError do LegacyNotImported( E.Message );
        on E: EXMLDocError do LegacyNotImported( E.Message );
        on E: ELibraryPathBackupError do LegacyNotImported( E.Message );
        // Could not be opened: it may open next time, and a new history started now would leave it out for good
        on E: EStreamError do NotOpened( FLegacyFilename, E.Message );
        on E: EInOutError do NotOpened( FLegacyFilename, E.Message );
        on E: EOSError do NotOpened( FLegacyFilename, E.Message );
        // Anything else is a fault of ours: it goes on to the caller.
      end;
    Exit;
  end;

  try
    ReadHistory( FBackupFilename, AList );
  except
    // Content that does not parse: never overwrite a history we cannot read, so set it aside and say so.
    on E: EDOMParseError do SetAside( E.Message );
    on E: EXMLDocError do SetAside( E.Message ); // elements where a value belongs
    on E: ELibraryPathBackupError do SetAside( E.Message );
    // Could not be opened: the content may be good, so the file stays.
    on E: EStreamError do NotOpened( FBackupFilename, E.Message );
    on E: EInOutError do NotOpened( FBackupFilename, E.Message );
    on E: EOSError do NotOpened( FBackupFilename, E.Message );
    // Anything else is a fault of ours: it goes on to the caller, and the file stays.
  end;
end;

procedure TLibraryPathBackupManager.SaveFrom( AList: TList<TPathBackup> );
begin
  // After an import the imported history waits for the restart; CreateBackup and DeleteBackup report this message
  if SettingsSavesBlockedUntilRestart then
    raise EInvalidOpException.Create( 'Settings were imported: the backup history is not saved until Delphi restarts.' );
  ForceDirectories( ExtractFileDir( FBackupFilename ) );

  var Doc           := NewXmlDocument;
  var Root          := Doc.CreateElement( HistoryRoot, '' );
  Doc.DocumentElement := Root;
  for var Backup in AList do
  begin
    var Node := Root.AddChild( 'Backup' );
    Node.Attributes[ 'Id' ] := Backup.Id;
    if Backup.HasKnownPathType then
      Node.Attributes[ 'PathType' ] := HistoryPathTypeName( Backup.PathType )
    else
      Node.Attributes[ 'PathType' ] := Backup.UnknownPathType;
    Node.Attributes[ 'Platform' ] := Backup.Platform;
    if ( Backup.TimestampText <> '' ) then
      Node.Attributes[ 'Timestamp' ] := Backup.TimestampText // an older entry's time, kept exactly as written
    else if ( Backup.Timestamp <> 0 ) then
      Node.Attributes[ 'Timestamp' ] := DateToISO8601( Backup.Timestamp, False );
    Node.Attributes[ 'Description' ] := Backup.Description;
    if Backup.Pinned then
      Node.Attributes[ 'Pinned' ] := 'true';
    Node.NodeValue  := Backup.Paths;
  end;
  Doc.Options       := Doc.Options + [ doNodeAutoIndent ];

  // SaveToFile replaces the file in one step, through a temporary file it removes itself
  try
    Doc.SaveToFile( FBackupFilename );
  except
    // Raised as the class the Sorter and the Compactor report.  MSXML writes through a safecall method, so its
    // failures arrive as EOleException.
    on E: EInOutError do
      raise ELibraryPathBackupError.CreateFmt( 'The backup history could not be written: %s', [ E.Message ] );
    on E: EStreamError do
      raise ELibraryPathBackupError.CreateFmt( 'The backup history could not be written: %s', [ E.Message ] );
    on E: EOSError do
      raise ELibraryPathBackupError.CreateFmt( 'The backup history could not be written: %s', [ E.Message ] );
    on E: EOleError do
      raise ELibraryPathBackupError.CreateFmt( 'The backup history could not be written: %s', [ E.Message ] );
  end;
end;

procedure TLibraryPathBackupManager.TrimSet( AList: TList<TPathBackup>; APathType: TLibraryPathType;
  const APlatform: string );
begin
  var Unpinned      := 0;
  for var Backup in AList do
    if Backup.BelongsTo( APathType, APlatform ) and not Backup.Pinned then
      Inc( Unpinned );

  // Oldest first: the list is in file order, which is creation order.
  var I             := 0;
  while ( Unpinned > FMaxBackupsPerType ) and ( I < AList.Count ) do
    if AList[ I ].BelongsTo( APathType, APlatform ) and not AList[ I ].Pinned then
    begin
      AList.Delete( I );
      Dec( Unpinned );
    end
    else
      Inc( I );
end;

function TLibraryPathBackupManager.CreateBackup( PathType: TLibraryPathType; const APlatform, APaths: string;
  const ADescription: string; APinned: Boolean ): Boolean;
begin
  Result            := CreateBackups( [ TPathBackup.Snapshot( PathType, APlatform, APaths ) ], ADescription, APinned );
end;

function TLibraryPathBackupManager.CreateBackups( const AValues: TArray<TPathBackup>; const ADescription: string;
  APinned: Boolean ): Boolean;
begin
  Result            := False;
  FLastError        := '';
  for var Value in AValues do
    if ( Value.Paths = '' ) then
    begin
      FLastError    := 'There is nothing to back up.';
      Exit;
    end
    else if XmlSafeText( Value.Paths ) <> Value.Paths then
    begin
      // Replaced, it would not be the value a restore has to put back
      FLastError    := Format( 'The %s for %s holds a character that is not text, so it cannot be backed up.  Remove the ' +
        'entry with that character first.', [ Value.PathTypeName, Value.Platform ] );
      Exit;
    end;
  if AValues = nil then
    Exit( True );

  try
    var Mutex       := AcquireLock;
    try
      var List      := TList<TPathBackup>.Create;
      try
        LoadInto( List );
        var Taken   := Now;
        for var Value in AValues do
        begin
          var Backup := TPathBackup.Snapshot( Value.PathType, Value.Platform, Value.Paths );
          Backup.Id := TGUID.NewGuid.ToString;
          Backup.Timestamp := Taken;
          Backup.Description := ADescription;
          Backup.Pinned := APinned or ADescription.StartsWith( CompactionBackupPrefix, True );
          List.Add( Backup );
          TrimSet( List, Value.PathType, Value.Platform );
        end;
        SaveFrom( List );
        Result      := True;
      finally
        List.Free;
      end;
    finally
      ReleaseLock( Mutex );
    end;
  except
    // The lock, the reading and the writing all report as the first; the second is the refusal after an import
    on E: ELibraryPathBackupError do
      FLastError    := E.Message;
    on E: EInvalidOpException do
      FLastError    := E.Message;
  end;
end;

function TLibraryPathBackupManager.GetAllBackups: TArray<TPathBackup>;
begin
  var List          := TList<TPathBackup>.Create;
  try
    var Mutex       := AcquireLock;
    try
      LoadInto( List );
    finally
      ReleaseLock( Mutex );
    end;
    Result          := List.ToArray;
  finally
    List.Free;
  end;
end;

function TLibraryPathBackupManager.GetBackups( PathType: TLibraryPathType; const APlatform: string ): TArray<TPathBackup>;
begin
  var List          := TList<TPathBackup>.Create;
  try
    for var Backup in GetAllBackups do
      if Backup.BelongsTo( PathType, APlatform ) then
        List.Add( Backup );
    Result          := List.ToArray;
  finally
    List.Free;
  end;
end;

function TLibraryPathBackupManager.DeleteBackup( const AId: string ): Boolean;
begin
  Result            := False;
  FLastError        := '';
  try
    var Mutex       := AcquireLock;
    try
      var List      := TList<TPathBackup>.Create;
      try
        LoadInto( List );
        for var I := 0 to List.Count - 1 do
          if ( List[ I ].Id = AId ) then
          begin
            List.Delete( I );
            SaveFrom( List );
            Exit( True );
          end;
        FLastError  := 'The backup no longer exists.';
      finally
        List.Free;
      end;
    finally
      ReleaseLock( Mutex );
    end;
  except
    // The lock, the reading and the writing all report as the first; the second is the refusal after an import
    on E: ELibraryPathBackupError do
      FLastError    := E.Message;
    on E: EInvalidOpException do
      FLastError    := E.Message;
  end;
end;

function TLibraryPathBackupManager.TakeNotice: string;
begin
  Result            := FNotice;
  FNotice           := '';
end;

end.

