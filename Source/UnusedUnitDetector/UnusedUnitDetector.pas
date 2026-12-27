{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit UnusedUnitDetector;

/// <summary>
/// Implements the Unused Unit Detector DDevExtensions plugin: analyses each unit's
/// uses clauses against its source code to identify uses entries whose identifiers
/// do not appear to be referenced.
/// </summary>
/// <remarks>
/// Detection is heuristic.  A used unit is judged by what its own source declares in its interface
/// section ( <c>UnusedUnitCore</c> ); one whose source is not found is never reported.  A unit name
/// on the user's ignore list is not reported either.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Menus, System.Variants,
  ToolsAPI, TreePages, PluginConfig, Main, MenuGroups, UnusedUnitCore, ProjectSources, ScannedLines, IDEUtils, UsesClauseManagerCore;

type
  /// <summary>
  /// Plugin host: registers the menu item, owns the persisted ignore list and exposes
  /// the entry point for displaying the detector form.
  /// </summary>
  TUnusedUnitDetectorPlugin = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Enabled"/>.</summary>
    FEnabled: Boolean;
    /// <summary>List of unit names to skip during analysis (e.g. Windows, Messages).</summary>
    FIgnoreList: TStringList;
    /// <summary>Owned menu item under the DDevExtensions submenu.</summary>
    FMenuItem: TMenuItem;
    /// <summary>Menu click handler that opens the detector form, unless the plugin is disabled.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure MenuItemClick( Sender: TObject );
    /// <summary>Property setter for the comma-text serialised ignore list.</summary>
    /// <param name="Value">The comma-text form of the ignore list.</param>
    procedure SetIgnoreListText( const Value: string );
    /// <summary>Property getter for the comma-text serialised ignore list.</summary>
    /// <returns>The ignore list as comma text.</returns>
    function GetIgnoreListText: string;
  protected
    /// <summary>Returns the IDE Tools options page for this plugin.</summary>
    /// <returns>The page shown under this plugin in the DDevExtensions options.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises default option values and seeds the ignore list.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the plugin, the ignore list and the menu item.</summary>
    constructor Create;
    /// <summary>Releases the menu item and the ignore list.</summary>
    destructor Destroy; override;
    /// <summary>Opens (or focuses) the Unused Unit Detector form.</summary>
    procedure ShowDetector;
    /// <summary>Saves the settings and says why they could not be saved, so the caller can tell the user in its own words.</summary>
    /// <returns>The reason; empty when they were saved.</returns>
    function SaveReportingFailure: string;
    /// <summary>Read-only access to the ignore list.</summary>
    property IgnoreList: TStringList read FIgnoreList;
  published
    /// <summary>Whether the plugin's features are enabled.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Comma-text serialisation of the ignore list (used by the configuration storage).</summary>
    property IgnoreListText: string read GetIgnoreListText write SetIgnoreListText;
  end;

  /// <summary>Finds the text of a unit a project uses: among the project's own units first, then in its folder and on its
  /// search path.</summary>
  TProjectUnitSources = class
  private
    /// <summary>Upper-case unit name, and its file; empty for a unit that was looked for and not found.</summary>
    FUnitFiles: TDictionary<string, string>;
    /// <summary>The project's folder and its search path.</summary>
    FSearchDirs: TStringList;
  public
    /// <summary>Reads what it needs of the project, which may close afterwards.</summary>
    /// <param name="Project">The project.</param>
    /// <param name="Files">Its units.</param>
    constructor Create( const Project: IOTAProject; const Files: TArray<string> );
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Reads a unit, from its editor when it is open.</summary>
    /// <param name="UnitName">Its name as a uses clause has it.</param>
    /// <param name="Source">Receives the text.</param>
    /// <returns>False when it is not found or cannot be read.</returns>
    function ResolveUnit( const UnitName: string; out Source: string ): Boolean;
    /// <summary>Reads the form of a unit <see cref="ResolveUnit"/> has found.</summary>
    /// <param name="UnitName">The unit's name.</param>
    /// <param name="FormText">Receives the form as text; empty when the unit has none.</param>
    /// <returns>False when a form exists but cannot be read.</returns>
    function ResolveForm( const UnitName: string; out FormText: string ): Boolean;
  end;

/// <summary>
/// Analyses every .pas unit of Project.  Used units are resolved to their source through the
/// project's own modules first, then the project directory and its search path; a used unit
/// whose source cannot be found is never reported.  Each unit is read from its open editor buffer
/// when it has one, else from disk, and its form file (.dfm) is read when present.
/// </summary>
/// <param name="Analyzer">The analyser; its ignore list should already be set.</param>
/// <param name="Project">The project to analyse.</param>
/// <param name="OnProgress">Optional progress callback; it can cancel the scan.</param>
/// <param name="AllUnusedUnits">Receives the suspected unused uses entries.</param>
/// <param name="Lines">Receives the lines of each unit read.</param>
/// <param name="SkippedFiles">Receives the number of units that could not be read.</param>
/// <returns>True when the scan ran to the end; False when there was no project or it was cancelled.</returns>
function AnalyzeProject( Analyzer: TUnitAnalyzer; const Project: IOTAProject; OnProgress: TSourceScanProgressEvent;
  Lines: TScannedLines; out AllUnusedUnits: TArray<TUnusedUnitInfo>; out SkippedFiles: Integer ): Boolean;

const
  /// <summary>The limit the detector cannot see past, shown with its results and on its options page.</summary>
  UnusedUnitInlineNote =
    'A unit can be needed only so that an inline routine from another unit can expand there; nothing ' +
    'names it, so it cannot be detected and may be listed here.  Removing it then gives hint H2443 ' +
    '(inline function not expanded) - rebuild after removing a unit, and put it back if that hint appears.';

/// <summary>Plugin entry point invoked by the IDE host to load or unload the plugin singleton.</summary>
/// <param name="Unload">When True the plugin is unloaded; otherwise it is loaded.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton instance of the Unused Unit Detector plugin.</summary>
  UnusedUnitDetectorPlugin: TUnusedUnitDetectorPlugin;

implementation

uses
  Vcl.Controls, Vcl.Dialogs, ToolsAPIHelpers, AppConsts,
  FrmUnusedUnitDetector, FrmeOptionPageUnusedUnitDetector, IdeUnitSource;

{ TProjectUnitSources }

constructor TProjectUnitSources.Create( const Project: IOTAProject; const Files: TArray<string> );
begin
  inherited Create;
  FUnitFiles        := TDictionary<string, string>.Create;
  FSearchDirs       := TStringList.Create;

  for var sFileName in Files do
    FUnitFiles.AddOrSetValue( UpperCase( ChangeFileExt( ExtractFileName( sFileName ), '' ) ), sFileName );

  var sProjectDir   := ExtractFileDir( Project.FileName );
  FSearchDirs.Add( sProjectDir );
  // Entries split and unquoted ( SplitPaths ), macros expanded, and relative entries resolved
  // against the project folder, as the compiler does: ExpandFileName alone resolved them against
  // the IDE's current directory, and entries with a macro were dropped ( review 2026-12-10, uses M7 ).
  var oOptions      := Project.ProjectOptions;
  if oOptions <> nil then
  begin
    var oRawDirs    := TStringList.Create;
    try
      SplitPaths( oRawDirs, VarToStr( oOptions.Values[ 'UnitDir' ] ), True );
      for var sRaw in oRawDirs do
      begin
        // ExpandDirMacros leaves a macro it cannot resolve as written: skip such an entry rather
        // than search a folder the project never named.
        var sDir    := Trim( ExpandDirMacros( sRaw, Project ) );
        if ( sDir = '' ) or ( Pos( '$(', sDir ) > 0 ) then
          Continue;
        FSearchDirs.Add( TUnitExportsDatabase.ResolveDirectory( sDir, sProjectDir ) );
      end;
    finally
      oRawDirs.Free;
    end;
  end;
end;

destructor TProjectUnitSources.Destroy;
begin
  FSearchDirs.Free;
  FUnitFiles.Free;
  inherited Destroy;
end;

function TProjectUnitSources.ResolveUnit( const UnitName: string; out Source: string ): Boolean;
begin
  Source            := '';
  var sFile: string;
  if not FUnitFiles.TryGetValue( UpperCase( UnitName ), sFile ) then
  begin
    sFile           := '';
    for var sDir in FSearchDirs do
      if FileExists( IncludeTrailingPathDelimiter( sDir ) + UnitName + '.pas' ) then
      begin
        sFile       := IncludeTrailingPathDelimiter( sDir ) + UnitName + '.pas';
        Break;
      end;
    FUnitFiles.Add( UpperCase( UnitName ), sFile ); // cache misses too
  end;

  var sText: UTF8String;
  Result            := ( sFile <> '' ) and TryReadSource( sFile, sText ); // unreadable: unknown, so never reported
  if Result then
    Source          := UTF8ToString( sText );
end;

function TProjectUnitSources.ResolveForm( const UnitName: string; out FormText: string ): Boolean;
begin
  // ResolveUnit has found the unit's file: only a unit it could read is asked about here
  Result            := TryReadFormText( FUnitFiles[ UpperCase( UnitName ) ], FormText );
end;

function AnalyzeProject( Analyzer: TUnitAnalyzer; const Project: IOTAProject; OnProgress: TSourceScanProgressEvent;
  Lines: TScannedLines; out AllUnusedUnits: TArray<TUnusedUnitInfo>; out SkippedFiles: Integer ): Boolean;
begin
  Result            := False;
  AllUnusedUnits    := nil;
  SkippedFiles      := 0;

  if Project = nil then
    Exit;

  var oIdentity     := ProjectIdentity( Project );
  var aFiles        := GetProjectSourceFiles( Project, [ '.pas' ] );

  var oSources      := TProjectUnitSources.Create( Project, aFiles );
  var oAll          := TList<TUnusedUnitInfo>.Create;
  try
    Analyzer.OnResolveUnit := oSources.ResolveUnit;
    Analyzer.OnResolveForm := oSources.ResolveForm;
    try
      for var sFileName in aFiles do
      begin
        if ScanShouldStop( oIdentity, OnProgress, 'Analysing: ' + ExtractFileName( sFileName ) ) then
          Exit;

        // The form from the open designer when it is loaded ( unsaved changes included ), else the
        // .dfm: the .pas comes from the buffer, so the disk .dfm alone could be out of step with it.
        var sFormText: string;
        var sContent: UTF8String;
        if not ( TryReadFormText( sFileName, sFormText ) and TryReadSource( sFileName, sContent ) ) then
        begin
          Inc( SkippedFiles );
          Continue;
        end;

        Lines.Remember( sFileName, sContent );
        var aUnused: TArray<TUnusedUnitInfo>;
        if Analyzer.AnalyseSource( sFileName, UTF8ToString( sContent ), sFormText, aUnused ) then
          oAll.AddRange( aUnused )
        else
          Inc( SkippedFiles ); // not judged (an include file after "interface")
      end;
    finally
      Analyzer.OnResolveUnit := nil; // the lookups are freed below
      Analyzer.OnResolveForm := nil;
    end;

    AllUnusedUnits  := oAll.ToArray;
    Result          := True;
  finally
    oAll.Free;
    oSources.Free;
  end;
end;

{ TUnusedUnitDetectorPlugin }

function TUnusedUnitDetectorPlugin.SaveReportingFailure: string;
begin
  Configuration.BeginUpdate;
  try
    Save;
  finally
    Result          := Configuration.EndUpdateReportingFailure;
  end;
  if ( Result = '' ) and Configuration.SavesBlocked then
    Result          := 'DDevExtensions saves no settings until the IDE is restarted.';
end;

constructor TUnusedUnitDetectorPlugin.Create;
begin

  // Create FIgnoreList before inherited, because inherited calls Init and loads config
  FIgnoreList       := TStringList.Create;
  FIgnoreList.CaseSensitive := False;
  FIgnoreList.Sorted := True;
  FIgnoreList.Duplicates := dupIgnore;

  inherited Create( AppDataDirectory + '\UnusedUnitDetector.xml', 'UnusedUnitDetector' );

  // Tools > DDevExtensions > Code Analysis
  var Group         := DDevExtensionsMenuGroup( mgCodeAnalysis );
  if Group <> nil then
  begin
    FMenuItem       := TMenuItem.Create( Group );
    FMenuItem.Caption := 'Unused &Unit Detector...';
    FMenuItem.OnClick := MenuItemClick;
    Group.Add( FMenuItem );
  end;

end;

destructor TUnusedUnitDetectorPlugin.Destroy;
begin

  DDevExtensionsMenuRemove( FMenuItem );
  FreeAndNil( FIgnoreList );
  inherited Destroy;

end;

procedure TUnusedUnitDetectorPlugin.Init;
begin

  FEnabled          := True;
  // Default ignore list - commonly used units that are often required but hard to detect
  FIgnoreList.Add( 'Windows' );
  FIgnoreList.Add( 'Messages' );
  FIgnoreList.Add( 'System' );
  FIgnoreList.Add( 'SysInit' );

end;

function TUnusedUnitDetectorPlugin.GetIgnoreListText: string;
begin

  Result            := FIgnoreList.CommaText;

end;

procedure TUnusedUnitDetectorPlugin.SetIgnoreListText( const Value: string );
begin

  FIgnoreList.CommaText := Value;

end;

function TUnusedUnitDetectorPlugin.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'Unused Unit Detector', TFrameOptionPageUnusedUnitDetector, Self );

end;

procedure TUnusedUnitDetectorPlugin.MenuItemClick( Sender: TObject );
begin
  if not FEnabled then
  begin
    ShowMessage( 'The Unused Unit Detector is disabled. Enable it in the DDevExtensions options.' );
    Exit;
  end;

  ShowDetector;
end;

procedure TUnusedUnitDetectorPlugin.ShowDetector;
begin

  TFormUnusedUnitDetector.Execute;

end;

procedure InitPlugin( Unload: Boolean );
begin

  if ( not Unload ) then
    UnusedUnitDetectorPlugin := TUnusedUnitDetectorPlugin.Create
  else
  begin
    // Close any open detector form first so it cannot reference freed plugin
    // state, then free the plugin defensively (Assigned guards a failed load).
    TFormUnusedUnitDetector.CloseInstance;

    if Assigned( UnusedUnitDetectorPlugin ) then
      FreeAndNil( UnusedUnitDetectorPlugin );
  end;

end;

end.

