{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit DeadCodeDetector;

/// <summary>
/// Implements the Dead Code Detector DDevExtensions plugin: the menu item, the persisted options
/// and the project scan that feeds every unit of the active project to the analysis core
/// (<c>DeadCodeCore</c>).
/// </summary>
/// <remarks>
/// Detection is heuristic. Published members, virtual / override / abstract methods,
/// constructors / destructors and event-handler-shaped methods are ignored, as are
/// symbols matching user-supplied wildcard patterns.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Menus, System.Variants,
  ToolsAPI, TreePages, PluginConfig, Main, MenuGroups, DeadCodeCore, ProjectSources, ScannedLines;

type
  /// <summary>
  /// Plugin host: registers the menu item and owns the persistent options including
  /// the user-editable ignore list of name patterns.
  /// </summary>
  TDeadCodeDetectorPlugin = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Enabled"/>.</summary>
    FEnabled: Boolean;
    /// <summary>Backing field for <see cref="CheckProcedures"/>.</summary>
    FCheckProcedures: Boolean;
    /// <summary>Backing field for <see cref="CheckFields"/>.</summary>
    FCheckFields: Boolean;
    /// <summary>Wildcard ignore patterns, applied to symbol names.</summary>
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
    /// <summary>Opens (or focuses) the Dead Code Detector form.</summary>
    procedure ShowDetector;
    /// <summary>Copies the current options (checks and ignore patterns) into Analyzer.</summary>
    /// <param name="Analyzer">The analyser to configure; its previous patterns are replaced.</param>
    procedure ConfigureAnalyzer( Analyzer: TDeadCodeAnalyzer );
    /// <summary>Read-only access to the ignore list.</summary>
    property IgnoreList: TStringList read FIgnoreList;
  published
    /// <summary>Whether the plugin's features are enabled.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Whether the analyser inspects procedures, functions and methods.</summary>
    property CheckProcedures: Boolean read FCheckProcedures write FCheckProcedures;
    /// <summary>Whether the analyser inspects private and protected fields.</summary>
    property CheckFields: Boolean read FCheckFields write FCheckFields;
    /// <summary>Comma-text serialisation of the ignore list (used by the configuration storage).</summary>
    property IgnoreListText: string read GetIgnoreListText write SetIgnoreListText;
  end;

/// <summary>
/// Runs the two-pass analysis over every .pas unit of Project: each unit's text is read once (the
/// open editor buffer when there is one, else the file), symbols are collected from all of them,
/// then references are scanned in the units, the files they include, their forms and the project file.  A unit that is
/// not in the project but on its search path is read for references too when it can see a project unit; the IDE's
/// library path is not searched.
/// </summary>
/// <param name="Analyzer">The configured analyser; its previous symbols are discarded.</param>
/// <param name="Project">The project to analyse.</param>
/// <param name="OnProgress">Optional progress callback; it can cancel the scan.</param>
/// <param name="Lines">Receives the lines of each unit read.</param>
/// <param name="DeadCode">
/// Receives the unreferenced symbols; empty when the scan was cancelled.  When any text could not
/// be read, only private and unit-local symbols are included (the unread text may use the others), and none of a unit
/// whose form or include file it was.
/// </param>
/// <param name="SkippedFiles">Receives the units, include files, forms and project files that could not be read, each once.</param>
/// <returns>True when the scan ran to the end; False when there was no project or it was cancelled.</returns>
function AnalyzeProject( Analyzer: TDeadCodeAnalyzer; const Project: IOTAProject; OnProgress: TSourceScanProgressEvent;
  Lines: TScannedLines; out DeadCode: TArray<TDeadCodeItem>; out SkippedFiles: TArray<string> ): Boolean;

/// <summary>Plugin entry point invoked by the IDE host to load or unload the plugin singleton.</summary>
/// <param name="Unload">When True the plugin is unloaded; otherwise it is loaded.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton instance of the Dead Code Detector plugin.</summary>
  DeadCodeDetectorPlugin: TDeadCodeDetectorPlugin;

implementation

uses
  Vcl.Controls, Vcl.Dialogs, ToolsAPIHelpers, AppConsts, IDEUtils, IdeUnitSource,
  FrmDeadCodeDetector, FrmeOptionPageDeadCode;

function AnalyzeProject( Analyzer: TDeadCodeAnalyzer; const Project: IOTAProject; OnProgress: TSourceScanProgressEvent;
  Lines: TScannedLines; out DeadCode: TArray<TDeadCodeItem>; out SkippedFiles: TArray<string> ): Boolean;
begin
  Result            := False;
  DeadCode          := nil;
  SkippedFiles      := nil;

  if Project = nil then
    Exit;

  Analyzer.ClearSymbols;

  // Everything that needs the project is taken now: the progress handler pumps messages, so the
  // project can be closed while the scan runs.  An include not beside its unit is looked for as the
  // compiler would: the project's folder, its search path, then the IDE library path for the
  // project's platform ( a shared jedi.inc lives there ).
  var oIdentity     := ProjectIdentity( Project );
  var aFiles        := GetProjectSourceFiles( Project, [ '.pas' ] );
  var aIncludeDirs  := ProjectIncludeDirs( Project );
  var sProjectSource := ProjectMainSource( Project );
  var aSearchDirs   := ProjectSearchDirs( Project );
  var aScopeNames   := ProjectScopeNames( Project );

  var oContents     := TDictionary<string, UTF8String>.Create;
  var oSkipped      := TStringList.Create( dupIgnore, True, False ); // many units miss the same include file
  try
    // Pass 1: read each unit once and collect its symbols
    for var sFileName in aFiles do
    begin
      if ScanShouldStop( oIdentity, OnProgress, 'Collecting: ' + ExtractFileName( sFileName ) ) then
        Exit;

      if oContents.ContainsKey( sFileName ) then
        Continue;

      var sContent: UTF8String;
      if TryReadSource( sFileName, sContent ) then
      begin
        oContents.Add( sFileName, sContent );
        Lines.Remember( sFileName, sContent );
        Analyzer.CollectSymbols( sFileName, sContent );
      end
      else
        oSkipped.Add( sFileName );
    end;

    // Pass 2: scan every unit for references, with the files it includes and its form
    for var oPair in oContents do
    begin
      if ScanShouldStop( oIdentity, OnProgress, 'Scanning: ' + ExtractFileName( oPair.Key ) ) then
        Exit;

      Analyzer.ScanForReferences( oPair.Key, oPair.Value );
      oSkipped.AddStrings( Analyzer.ScanIncludes( oPair.Key, oPair.Value, aIncludeDirs, TryReadSource ) );

      var sFormText: string;
      if TryReadFormText( oPair.Key, sFormText ) then
        Analyzer.ScanFormText( oPair.Key, sFormText )
      else
      begin
        oSkipped.Add( 'the form of ' + ExtractFileName( oPair.Key ) );
        Analyzer.MarkIncomplete( oPair.Key );
      end;
    end;

    // The project file (.dpr / .dpk) calls into the units too
    if sProjectSource <> '' then
    begin
      var sContent: UTF8String;
      if TryReadSource( sProjectSource, sContent ) then
      begin
        Analyzer.ScanForReferences( sProjectSource, sContent );
        oSkipped.AddStrings( Analyzer.ScanIncludes( sProjectSource, sContent, aIncludeDirs, TryReadSource ) );
        oContents.AddOrSetValue( sProjectSource, sContent ); // its uses clause names units too
      end
      else
        oSkipped.Add( sProjectSource );
    end;

    // So does a unit the project only finds on its search path, when it can see one of them
    var aOutside: TArray<string>;
    if not FindSearchPathUsers( oContents, aSearchDirs, aScopeNames, TryReadSource,
      function( FileName: string ): Boolean
      begin
        Result      := ScanShouldStop( oIdentity, OnProgress, 'Search path: ' + ExtractFileName( FileName ) );
      end, oSkipped, aOutside ) then
      Exit;
    for var sOutside in aOutside do
    begin
      if ScanShouldStop( oIdentity, OnProgress, 'Scanning: ' + ExtractFileName( sOutside ) ) then
        Exit;

      var sContent: UTF8String;
      if TryReadSource( sOutside, sContent ) then
      begin
        Analyzer.ScanOutsideUnit( sOutside, sContent );
        oSkipped.AddStrings( Analyzer.ScanIncludes( sOutside, sContent, aIncludeDirs, TryReadSource ) );
      end
      else
        oSkipped.Add( sOutside );
    end;

    // Text that could not be read may use anything other units can see: then only private and
    // unit-local symbols are judged.
    SkippedFiles    := oSkipped.ToStringArray;
    DeadCode        := Analyzer.GetDeadCode( SkippedFiles <> nil );
    Result          := True;
  finally
    oSkipped.Free;
    oContents.Free;
  end;
end;

{ TDeadCodeDetectorPlugin }

constructor TDeadCodeDetectorPlugin.Create;
begin

  FIgnoreList       := TStringList.Create;
  FIgnoreList.CaseSensitive := False;

  inherited Create( AppDataDirectory + '\DeadCodeDetector.xml', 'DeadCodeDetector' );

  // Tools > DDevExtensions > Code Analysis
  var Group         := DDevExtensionsMenuGroup( mgCodeAnalysis );
  if Group <> nil then
  begin
    FMenuItem       := TMenuItem.Create( Group );
    FMenuItem.Caption := '&Dead Code Detector...';
    FMenuItem.OnClick := MenuItemClick;
    Group.Add( FMenuItem );
  end;

end;

destructor TDeadCodeDetectorPlugin.Destroy;
begin

  // Remove the item from its parent menu before freeing it, otherwise (when the
  // plugin is torn down before the menu) the menu is left holding a reference to
  // a freed item and double-frees it at its own destruction.
  if FMenuItem <> nil then
  begin
    DDevExtensionsMenuRemove( FMenuItem );
  end;
  FreeAndNil( FIgnoreList );
  inherited Destroy;

end;

procedure TDeadCodeDetectorPlugin.Init;
begin

  FEnabled          := True;
  FCheckProcedures  := True;
  FCheckFields      := True;

  // Default ignore patterns
  FIgnoreList.Clear;
  FIgnoreList.Add( 'Create' );
  FIgnoreList.Add( 'Destroy' );
  FIgnoreList.Add( 'Initialize' );
  FIgnoreList.Add( 'Finalize' );
  FIgnoreList.Add( '*Click' );
  FIgnoreList.Add( '*Changed' );
  FIgnoreList.Add( '*Execute' );
  FIgnoreList.Add( '*Update' );

end;

function TDeadCodeDetectorPlugin.GetIgnoreListText: string;
begin

  Result            := FIgnoreList.CommaText;

end;

procedure TDeadCodeDetectorPlugin.SetIgnoreListText( const Value: string );
begin

  FIgnoreList.CommaText := Value;

end;

procedure TDeadCodeDetectorPlugin.ConfigureAnalyzer( Analyzer: TDeadCodeAnalyzer );
begin
  Analyzer.CheckProcedures := FCheckProcedures;
  Analyzer.CheckFields := FCheckFields;

  Analyzer.ClearIgnorePatterns;
  for var sPattern in FIgnoreList do
    Analyzer.AddIgnorePattern( sPattern );
end;

function TDeadCodeDetectorPlugin.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'Dead Code Detector', TFrameOptionPageDeadCode, Self );

end;

procedure TDeadCodeDetectorPlugin.MenuItemClick( Sender: TObject );
begin
  if not FEnabled then
  begin
    ShowMessage( 'The Dead Code Detector is disabled. Enable it in the DDevExtensions options.' );
    Exit;
  end;

  ShowDetector;
end;

procedure TDeadCodeDetectorPlugin.ShowDetector;
begin

  TFormDeadCodeDetector.Execute;

end;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    DeadCodeDetectorPlugin := TDeadCodeDetectorPlugin.Create
  else
  begin
    // Close the form first: it is owned by the IDE's Application and would otherwise outlive the
    // plugin (and, on package unload, its own code).
    TFormDeadCodeDetector.CloseInstance;
    FreeAndNil( DeadCodeDetectorPlugin );
  end;

end;

end.

