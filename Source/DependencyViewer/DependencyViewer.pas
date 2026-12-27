{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit DependencyViewer;

/// <summary>
/// Implements the Dependency Viewer DDevExtensions plugin: scans the active project's
/// uses clauses to build a unit dependency graph, detects circular references, performs
/// impact analysis and enforces architectural layer rules.
/// </summary>
/// <remarks>
/// Provides the core scanner, layer-rule engine and plugin host class. The visual
/// presentation lives in FrmDependencyViewer; the IDE Tools options page lives in
/// FrmeOptionPageDependencyViewer.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, Vcl.Menus, ToolsAPI, TreePages, PluginConfig, Main, MenuGroups,
  DependencyViewerCore;

type
  /// <summary>
  /// Plugin host class: registers the menu item, owns the persisted options and exposes
  /// the entry point for displaying the Dependency Viewer form.
  /// </summary>
  TDependencyViewerPlugin = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Enabled"/>.</summary>
    FEnabled: Boolean;
    /// <summary>Backing field for <see cref="RespectConditionals"/>.</summary>
    FRespectConditionals: Boolean;
    /// <summary>Owned menu item under the DDevExtensions submenu.</summary>
    FMenuItem: TMenuItem;
    /// <summary>Menu click handler that opens the viewer.</summary>
    /// <param name="Sender">The menu item clicked.</param>
    procedure MenuItemClick( Sender: TObject );
  protected
    /// <summary>Returns the IDE Tools options page for this plugin.</summary>
    /// <returns>A new page for the options dialog, which owns it.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises default option values when no persisted state is found.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the plugin and adds its menu item.</summary>
    constructor Create;
    /// <summary>Frees the menu item.</summary>
    destructor Destroy; override;
    /// <summary>Opens (or focuses) the Dependency Viewer form.</summary>
    procedure ShowDependencyViewer;
  published
    /// <summary>Whether the plugin's features are enabled.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Whether the scanner should honour conditional compilation directives.</summary>
    property RespectConditionals: Boolean read FRespectConditionals write FRespectConditionals;
  end;

/// <summary>
/// Scans every .pas unit of a project into the scanner and analyses the graph: an open unit is read
/// from its editor buffer and any other from disk; no module is opened.
/// </summary>
/// <param name="AScanner">The scanner; it is cleared first, and again when the scan does not run to its end, so that
/// it never holds a part of a project.</param>
/// <param name="AProject">The project to scan; nil leaves the scanner empty.</param>
/// <param name="AOnProgress">Called with each unit name before it is read; it may raise
/// <c>EAbort</c> to stop the scan.</param>
/// <returns>How many units could not be read ( locked or gone ): they are in the graph with no dependencies.</returns>
/// <exception cref="System.SysUtils.EAbort">The progress callback stopped the scan, or the project is no longer the
/// active one.</exception>
function ScanDependencyProject( AScanner: TDependencyScanner; const AProject: IOTAProject;
  AOnProgress: TProc<string> ): Integer;

/// <summary>
/// Plugin entry point invoked by the IDE host. Creates or releases the singleton plugin instance.
/// </summary>
/// <param name="Unload">When True the plugin is being unloaded; otherwise it is being loaded.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton instance of the Dependency Viewer plugin (set by InitPlugin).</summary>
  DependencyViewerPlugin: TDependencyViewerPlugin;

implementation

uses
  Vcl.Controls, Vcl.Dialogs, ToolsAPIHelpers, AppConsts, IdeUnitSource, ProjectSources, DelphiPreproc,
  FrmDependencyViewer, FrmeOptionPageDependencyViewer;

function ScanDependencyProject( AScanner: TDependencyScanner; const AProject: IOTAProject;
  AOnProgress: TProc<string> ): Integer;
var
  Content           : UTF8String;

  { Keeps the unit in the graph, with no dependencies. }
  procedure CountUnread;
  begin
    Content         := '';
    Inc( Result );
  end;

begin

  Result            := 0;
  AScanner.Clear;
  if ( AProject = nil ) then
    Exit;

  // The compiler's own symbols ( MSWINDOWS, WIN64, VER370 ... ) for the platform being built, so a
  // unit used under $IFDEF MSWINDOWS is a dependency and its $ELSE branch is not.
  if AScanner.RespectConditionals then
  begin
    for var sSymbol in PredefinedSymbols( AProject.CurrentPlatform ) do
      AScanner.AddDefine( sSymbol );
    for var sDefine in ProjectActiveDefines( AProject ).Split( [ ';' ] ) do
      AScanner.AddDefine( sDefine );
  end;

  // "uses Rules" can mean the project's App.Rules
  for var sScope in ProjectScopeNames( AProject ) do
    AScanner.AddScopeName( sScope );

  // Include files are looked for where the compiler looks: the project's folder, its search path and the IDE
  // library path, macros expanded and relative entries resolved against the project's folder ( not the IDE's
  // current folder ), as the Dead Code Detector does ( review 2026-12-10, paths L10 ).
  for var sDir in ProjectIncludeDirs( AProject ) do
    AScanner.AddSearchPath( sDir );

  { The file list is taken once: the progress callback pumps messages, and the project can change
    or close meanwhile - after each pump the scan stops if it is no longer the active project. }
  var Identity      := ProjectIdentity( AProject );
  try
    for var sFileName in GetProjectSourceFiles( AProject, [ '.pas' ] ) do
    begin
      var sUnitName := ChangeFileExt( ExtractFileName( sFileName ), '' );
      if Assigned( AOnProgress ) then
      begin
        AOnProgress( sUnitName );
        CheckProjectUnchanged( Identity );
      end;

      { An open unit is read from its editor buffer, any other from disk.  A unit that is gone, or locked ( TFile
        raises EInOutError, a file stream EFOpenError ), stays in the graph with no dependencies and is counted. }
      try
        if not ReadUnitSource( sFileName, Content ) then
          CountUnread;
      except
        on EInOutError do
          CountUnread;
        on EFOpenError do
          CountUnread;
        // Damaged: a byte-order mark, and bytes its encoding does not have
        on EEncodingError do
          CountUnread;
      end;
      AScanner.ScanSource( sUnitName, sFileName, string( Content ) );
    end;

    AScanner.Analyse;
  except
    AScanner.Clear;
    raise;
  end;

end;

{ TDependencyViewerPlugin }

constructor TDependencyViewerPlugin.Create;
begin

  inherited Create( AppDataDirectory + '\DependencyViewer.xml', 'DependencyViewer' );

  // Tools > DDevExtensions > Units
  var Group         := DDevExtensionsMenuGroup( mgUnits );
  if Group <> nil then
  begin
    FMenuItem       := TMenuItem.Create( Group );
    FMenuItem.Caption := '&Dependency Viewer...';
    FMenuItem.OnClick := MenuItemClick;
    Group.Add( FMenuItem );
  end;

end;

destructor TDependencyViewerPlugin.Destroy;
begin

  DDevExtensionsMenuRemove( FMenuItem );
  inherited Destroy;

end;

procedure TDependencyViewerPlugin.Init;
begin

  FEnabled          := True;
  FRespectConditionals := True;

end;

function TDependencyViewerPlugin.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'Dependency Viewer', TFrameOptionPageDependencyViewer, Self );

end;

procedure TDependencyViewerPlugin.MenuItemClick( Sender: TObject );
begin

  if ( not FEnabled ) then
  begin
    ShowMessage( 'Dependency Viewer is disabled. Enable it in DDevExtensions options.' );
    Exit;
  end;

  ShowDependencyViewer;

end;

procedure TDependencyViewerPlugin.ShowDependencyViewer;
begin

  TFormDependencyViewer.Execute;

end;

procedure InitPlugin( Unload: Boolean );
begin

  if ( not Unload ) then
    DependencyViewerPlugin := TDependencyViewerPlugin.Create
  else
  begin
    { Close the form first: it is modeless and owned by the IDE's Application, so it would
      otherwise outlive the code that implements it. }
    TFormDependencyViewer.CloseInstance;
    FreeAndNil( DependencyViewerPlugin );
  end;

end;

end.

