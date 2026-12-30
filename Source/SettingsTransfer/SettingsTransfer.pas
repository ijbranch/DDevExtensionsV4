{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Export Options, by Jeremy North ( JED          *}
{* Software ).  Re-scoped to DDevExtensions' own options;                     *}
{* no code of it is used.                                                     *}
{*                                                                            *}
{******************************************************************************}

/// <summary>Export Options: export every DDevExtensions option to one file, and import one, on the Export Options
/// options page.</summary>
/// <remarks>An import takes effect when Delphi restarts.  It first saves the settings it replaces as an export of
/// their own ( in <c>Backups</c> beside the settings ), then writes the imported files and stops this IDE saving any
/// setting until the restart, so nothing still in memory writes older values over them.  It is refused while another
/// Delphi IDE runs: that IDE would write its own older values back.</remarks>
unit SettingsTransfer;

interface

uses
  TreePages, PluginConfig, SettingsTransferCore;

type
  /// <summary>Export Options: its two settings, and the export and import.</summary>
  TSettingsTransferConfig = class( TPluginConfig )
  private
    /// <summary>Stored: an export holds, and an import installs, the Library Path Sorter's backup history.</summary>
    FIncludeLibraryPathBackups: Boolean;
    /// <summary>Stored: the folder an export was last written to or an import last read from.</summary>
    FLastFolder: string;
    /// <summary>An import has run in this session: settings are no longer saved.</summary>
    FImported: Boolean;
    /// <summary>Backing field for <see cref="LastBackup"/>.</summary>
    FLastBackup: string;
    /// <summary>Keeps the settings an import replaces: as an export in <c>Backups</c>, or, when the settings
    /// document cannot be read or does not exist, as a folder of the files there are.</summary>
    /// <returns>The export or folder; empty when there is nothing to keep.</returns>
    function BackupCurrentSettings: string;
  protected
    /// <summary>Sets the defaults: the backup history left out, no folder.</summary>
    procedure Init; override;
    /// <summary>Returns the options page used to export and import.</summary>
    /// <returns>The Export Options page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Creates the configuration and loads its settings.</summary>
    constructor Create;
    /// <summary>Saves these settings, and gives the reason when the settings file cannot be written.  They stay marked, so
    /// the next save of any option writes them.</summary>
    /// <returns>The reason; empty when they were saved, or are left to a batch of saves that is still open.</returns>
    function SaveReportingFailure: string;
    /// <summary>The file on disk for each part of an export, as this IDE keeps them.</summary>
    /// <param name="AWithBackups">Include the Library Path Sorter's backup history.</param>
    /// <returns>A path for each part; the backup history's is empty unless <paramref name="AWithBackups"/>.</returns>
    function CurrentFiles( const AWithBackups: Boolean ): TSettingsFilePaths;
    /// <summary>The files an export reads: <see cref="CurrentFiles"/>, with the backup history taken from the older
    /// builds' file while this build has not written its own yet.</summary>
    /// <param name="AWithBackups">Include the Library Path Sorter's backup history.</param>
    /// <returns>A path for each part; the backup history's is empty unless <paramref name="AWithBackups"/>.</returns>
    function SourceFiles( const AWithBackups: Boolean ): TSettingsFilePaths;
    /// <summary>Writes every DDevExtensions option to a settings export.</summary>
    /// <param name="AArchive">The zip file to write; never one of the files it exports.</param>
    /// <exception cref="ESettingsArchive">The settings document is missing or not DDevExtensions', or the archive
    /// would replace one of the files it exports.</exception>
    procedure ExportTo( const AArchive: string );
    /// <summary>Installs a settings export: takes out and checks every part, keeps a backup of the current
    /// settings, then writes the imported files; once the first is in place this IDE saves no more settings.  A
    /// failure before that changes nothing ( <see cref="Imported"/> stays False ).  A layer configuration the
    /// export lacks is removed ( the export would have held one ).</summary>
    /// <param name="AArchive">The zip file.</param>
    /// <returns>The backup of the settings it replaced: an export, or a folder of the files as they were when the
    /// settings document could not be read or did not exist; empty when there were no files.</returns>
    /// <exception cref="ESettingsArchive">The export is not one this version can install.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">Another Delphi IDE of this version is running.</exception>
    function ImportFrom( const AArchive: string ): string;
    /// <summary>True when another Delphi IDE of this version is running ( it shares the settings ): an import must
    /// wait until it is closed.</summary>
    /// <returns>Whether another <c>bds.exe</c> of this Delphi version runs; one whose path cannot be read counts.
    /// </returns>
    /// <exception cref="System.SysUtils.EOSError">The process list cannot be read.</exception>
    function OtherIdeRunning: Boolean;
    /// <summary>An import has run in this session; Delphi must restart to use it.</summary>
    property Imported: Boolean read FImported;
    /// <summary>What the last import kept of the settings it replaced ( see <see cref="ImportFrom"/>'s result ), set
    /// before anything was written, so a part-way failure can say where they are.</summary>
    property LastBackup: string read FLastBackup;
  published
    /// <summary>An export holds, and an import installs, the Library Path Sorter's backup history.</summary>
    property IncludeLibraryPathBackups: Boolean read FIncludeLibraryPathBackups write FIncludeLibraryPathBackups;
    /// <summary>The folder an export was last written to or an import last read from.</summary>
    property LastFolder: string read FLastFolder write FLastFolder;
  end;

/// <summary>Starts or stops Export Options by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Winapi.Windows, Winapi.TlHelp32, System.SysUtils, System.IOUtils, System.DateUtils, Xml.xmldom, Main, IDEHooks,
  AppConsts, PluginConfigCore, FrmeOptionPageSettingsTransfer, AtomicFileReplace, ChildProcessJob, LibraryPathBackups;

const
  /// <summary>The page's caption.</summary>
  cCaption          = 'Export Options';

var
  /// <summary>The feature, while it is started.</summary>
  SettingsTransferConfig: TSettingsTransferConfig;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    SettingsTransferConfig := TSettingsTransferConfig.Create
  else
    FreeAndNil( SettingsTransferConfig );

end;

{ TSettingsTransferConfig }

constructor TSettingsTransferConfig.Create;
begin

  inherited Create( AppDataDirectory + '\SettingsTransfer.xml', 'SettingsTransfer' );

end;

procedure TSettingsTransferConfig.Init;
begin

  inherited Init;
  FIncludeLibraryPathBackups := False;
  FLastFolder       := '';

end;

function TSettingsTransferConfig.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( cCaption, TFrameOptionPageSettingsTransfer, Self );

end;

function TSettingsTransferConfig.SaveReportingFailure: string;
begin

  Configuration.BeginUpdate;
  try
    Save;
  finally
    Result          := Configuration.EndUpdateReportingFailure;
  end;

end;

function TSettingsTransferConfig.CurrentFiles( const AWithBackups: Boolean ): TSettingsFilePaths;
begin

  Result[ sfSettings ] := Configuration.Filename;
  Result[ sfLayerConfig ] := AppDataDirectory + '\LayerConfig.txt';
  Result[ sfLibraryPathBackups ] := '';
  if AWithBackups then
    Result[ sfLibraryPathBackups ] := BackupHistoryFile( AppDataDirectory, DelphiVersion );

end;

function TSettingsTransferConfig.SourceFiles( const AWithBackups: Boolean ): TSettingsFilePaths;
begin

  Result            := CurrentFiles( AWithBackups );
  if AWithBackups then
    Result[ sfLibraryPathBackups ] := BackupHistoryToRead( Result[ sfLibraryPathBackups ],
      OlderBackupHistoryFile( AppDataDirectory, DelphiVersion ) );

end;

procedure TSettingsTransferConfig.ExportTo( const AArchive: string );
begin

  // An export over a file this feature exports would replace live settings with a zip
  var rCurrent      := CurrentFiles( True );
  var rSources      := SourceFiles( True );
  for var eFile := Low( TSettingsFile ) to High( TSettingsFile ) do
    if SameFileName( ExpandFileName( AArchive ), ExpandFileName( rCurrent[ eFile ] ) ) or
      SameFileName( ExpandFileName( AArchive ), ExpandFileName( rSources[ eFile ] ) ) then
      raise ESettingsArchive.CreateFmt( '%s is one of the files being exported; choose another name.', [ AArchive ] );
  WriteSettingsArchive( AArchive, SourceFiles( FIncludeLibraryPathBackups ), VersionNumber, DelphiVersion,
    TTimeZone.Local.ToUniversalTime( Now ) );

end;

/// <summary>The folder of the Delphi version a <c>bds.exe</c> belongs to ( <c>...\Studio\37.0</c> ).</summary>
/// <param name="AExeName">The full path of the <c>bds.exe</c>.</param>
/// <returns>The folder above its <c>bin</c> or <c>bin64</c> folder.</returns>
function StudioFolder( const AExeName: string ): string;
begin

  Result            := ExtractFileDir( ExtractFileDir( AExeName ) );

end;

function TSettingsTransferConfig.OtherIdeRunning: Boolean;
begin

  Result            := False;
  var sOurs         := StudioFolder( ParamStr( 0 ) );
  var hSnapshot     := CreateToolhelp32Snapshot( TH32CS_SNAPPROCESS, 0 );
  if hSnapshot = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    var rEntry      := Default( TProcessEntry32 );
    rEntry.dwSize   := SizeOf( rEntry );
    var bMore       := Process32First( hSnapshot, rEntry );
    while bMore do
    begin
      if SameText( rEntry.szExeFile, 'bds.exe' ) and ( rEntry.th32ProcessID <> GetCurrentProcessId ) then
      begin
        // Only an IDE of this Delphi version shares the settings; one that cannot be asked is counted, to be safe
        var sExeName: string;
        if not ProcessExeName( rEntry.th32ProcessID, sExeName ) or SameFileName( StudioFolder( sExeName ), sOurs ) then
          Exit( True );
      end;
      bMore         := Process32Next( hSnapshot, rEntry );
    end;
    // The walk ends with ERROR_NO_MORE_FILES; any other error means the list was not read
    if Winapi.Windows.GetLastError <> ERROR_NO_MORE_FILES then
      RaiseLastOSError;
  finally
    CloseHandle( hSnapshot );
  end;

end;

/// <summary>A name in the Backups folder that is not taken yet.</summary>
/// <param name="AFolder">The Backups folder.</param>
/// <param name="AExtension">The extension, with its dot; empty for a folder.</param>
/// <returns>The full path.</returns>
function FreeBackupName( const AFolder, AExtension: string ): string;
begin

  var sBase         := TPath.Combine( AFolder, 'Before import ' + FormatDateTime( 'yyyy-mm-dd hhnnss', Now ) );
  Result            := sBase + AExtension;
  var iNumber       := 2;
  while FileExists( Result ) or DirectoryExists( Result ) do
  begin
    Result          := Format( '%s (%d)%s', [ sBase, iNumber, AExtension ] );
    Inc( iNumber );
  end;

end;

function TSettingsTransferConfig.BackupCurrentSettings: string;
begin

  var sBackups      := AppDataDirectory + '\Backups';
  ForceDirectories( sBackups );
  var rCurrent      := SourceFiles( True );
  if FileExists( rCurrent[ sfSettings ] ) then
  begin
    Result          := FreeBackupName( sBackups, '.zip' );
    try
      WriteSettingsArchive( Result, rCurrent, VersionNumber, DelphiVersion, TTimeZone.Local.ToUniversalTime( Now ) );
      Exit;
    except
      // A damaged or foreign settings file cannot go into an export: its bytes are copied as they are below
      on EDOMParseError do
        if FileExists( Result ) then
          System.SysUtils.DeleteFile( Result );
      on ESettingsArchive do
        if FileExists( Result ) then
          System.SysUtils.DeleteFile( Result );
    end;
  end;

  Result            := '';
  var sFolder       := FreeBackupName( sBackups, '' );
  for var sFile in rCurrent do
    if ( sFile <> '' ) and FileExists( sFile ) then
    begin
      ForceDirectories( sFolder );
      TFile.Copy( sFile, TPath.Combine( sFolder, ExtractFileName( sFile ) ) );
      Result        := sFolder;
    end;

end;

/// <summary>Puts a prepared file in place in one step: copied beside the target, then moved over it.</summary>
/// <param name="ASource">The prepared file, which may be on another volume.</param>
/// <param name="ATarget">The file it replaces.</param>
procedure InstallFile( const ASource, ATarget: string );
begin

  var sTemp         := TempFileNameFor( ATarget );
  try
    TFile.Copy( ASource, sTemp );
    ReplaceFileAtomically( sTemp, ATarget );
  finally
    if FileExists( sTemp ) then
      System.SysUtils.DeleteFile( sTemp );
  end;

end;

function TSettingsTransferConfig.ImportFrom( const AArchive: string ): string;
begin

  if OtherIdeRunning then
    raise EInvalidOpException.Create( 'Another Delphi IDE is running.  Close it, then import: it would write its own '
      + 'settings back over the imported ones.' );
  var rInfo         := ReadSettingsArchive( AArchive );
  var rTargets      := CurrentFiles( True );

  var sWork         := TPath.Combine( TPath.GetTempPath, 'DDevExtImport-' + TGUID.NewGuid.ToString );
  ForceDirectories( sWork );
  try
    // Every part is taken out and checked first: nothing is written, and no save blocked, until all of it is ready
    var rPrepared   : TSettingsFilePaths;
    var sImported   := TPath.Combine( sWork, SettingsEntryName( sfSettings ) );
    ExtractSettingsFile( AArchive, sfSettings, sImported );
    rPrepared[ sfSettings ] := TPath.Combine( sWork, 'Prepared.xml' );
    PrepareSettingsForImport( sImported, rTargets[ sfSettings ], rPrepared[ sfSettings ] );
    if sfLayerConfig in rInfo.Files then
    begin
      rPrepared[ sfLayerConfig ] := TPath.Combine( sWork, SettingsEntryName( sfLayerConfig ) );
      ExtractSettingsFile( AArchive, sfLayerConfig, rPrepared[ sfLayerConfig ] );
    end;
    if FIncludeLibraryPathBackups and ( sfLibraryPathBackups in rInfo.Files ) then
    begin
      rPrepared[ sfLibraryPathBackups ] := TPath.Combine( sWork, SettingsEntryName( sfLibraryPathBackups ) );
      ExtractSettingsFile( AArchive, sfLibraryPathBackups, rPrepared[ sfLibraryPathBackups ] );
      try
        CheckBackupHistory( rPrepared[ sfLibraryPathBackups ] );
      except
        on E: ELibraryPathBackupError do
          raise ESettingsArchive.CreateFmt( 'The library path backup history in %s cannot be read: %s' + sLineBreak +
            sLineBreak + 'Nothing was changed.  To import the rest, clear the tick box for the backup history first.',
            [ AArchive, E.Message ] );
      end;
    end;

    // The settings being replaced are kept: importing that export undoes this import
    Result          := BackupCurrentSettings;
    FLastBackup     := Result;

    // When this one is refused nothing has changed, and this IDE goes on saving its settings
    InstallFile( rPrepared[ sfSettings ], rTargets[ sfSettings ] );
    // From here nothing this IDE holds in memory may be saved over what is written
    Configuration.BlockSavesUntilRestart;
    FImported       := True;
    // An export holds the layer configuration whenever it had one: none in it means none ( the backup keeps ours )
    if rPrepared[ sfLayerConfig ] <> '' then
      InstallFile( rPrepared[ sfLayerConfig ], rTargets[ sfLayerConfig ] )
    else if ImportRemovesLayerConfig( rInfo.Files, rTargets[ sfLayerConfig ] ) then
      TFile.Delete( rTargets[ sfLayerConfig ] );
    if rPrepared[ sfLibraryPathBackups ] <> '' then
      InstallFile( rPrepared[ sfLibraryPathBackups ], rTargets[ sfLibraryPathBackups ] );
  finally
    RemoveWorkFolder( sWork );
  end;

end;

end.
