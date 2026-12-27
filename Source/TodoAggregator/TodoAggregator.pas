{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit TodoAggregator;

/// <summary>
/// Plugin that scans the current project's Pascal sources for TODO/FIXME-style comments
/// and presents them in a sortable, filterable list. Provides a configurable comma-
/// separated pattern list, optional priority parsing such as TODO(high), and integrates
/// into the IDE through a DDevExtensions submenu entry.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Generics.Collections, Vcl.Menus, System.Variants, ToolsAPI, TreePages, PluginConfig, Main,
  MenuGroups, TodoAggregatorCore, ProjectSources, ScannedLines;

type
  /// <summary>
  /// Persistent plugin configuration that owns the menu entry and exposes Enabled/Patterns
  /// as published settings (stored in TodoAggregator.xml).
  /// </summary>
  TTodoAggregatorPlugin = class( TPluginConfig )
  private
    /// <summary>Backing field for the Enabled property.</summary>
    FEnabled: Boolean;
    /// <summary>Backing field for the Patterns property (comma-separated).</summary>
    FPatterns: string;
    /// <summary>Menu item added under the DDevExtensions submenu.</summary>
    FMenuItem: TMenuItem;
    /// <summary>OnClick handler that opens the aggregator window.</summary>
    /// <param name="Sender">The menu item clicked.</param>
    procedure MenuItemClick( Sender: TObject );
  protected
    /// <summary>Returns the configuration page shown in the IDE Options dialog.</summary>
    /// <returns>A TTreePage describing the TODO/FIXME Aggregator settings.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Sets default Enabled and Patterns values.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the configuration object and adds the IDE menu item.</summary>
    constructor Create;
    /// <summary>Removes the menu item.</summary>
    destructor Destroy; override;
    /// <summary>Shows the TODO aggregator form (singleton).</summary>
    procedure ShowAggregator;
  published
    /// <summary>True when the aggregator menu/feature is active (currently informational).</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Comma-separated list of category keywords used by the scanner.</summary>
    property Patterns: string read FPatterns write FPatterns;
  end;

/// <summary>
/// Collects the tagged comments of every .pas unit of a project and of its .dpr or .dpk, reading each open one from its
/// editor buffer, so that unsaved notes count and lines match it, and any other from disk.
/// </summary>
/// <param name="AScanner">The scanner, with its patterns set.</param>
/// <param name="AProject">The project to scan.</param>
/// <param name="AOnProgress">Optional progress callback; it can cancel the scan.</param>
/// <param name="ALines">Receives the lines of each unit read.</param>
/// <param name="AItems">Receives every item found, unit by unit; empty when the scan was cancelled.</param>
/// <param name="AUnread">Receives the files that could not be read.</param>
/// <returns>True when the scan ran to the end; False when there was no project or it was cancelled.</returns>
function ScanProjectTodos( AScanner: TTodoScanner; const AProject: IOTAProject; AOnProgress: TSourceScanProgressEvent;
  ALines: TScannedLines; out AItems: TArray<TTodoItem>; out AUnread: TArray<string> ): Boolean;

/// <summary>
/// Creates or destroys the singleton TodoAggregator plugin instance.
/// </summary>
/// <param name="Unload">True to shut down, False to start up.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton plugin instance accessed by the form and option page.</summary>
  TodoAggregatorPlugin: TTodoAggregatorPlugin;

implementation

uses
  Vcl.Controls, Vcl.Dialogs, ToolsAPIHelpers, AppConsts, IdeUnitSource, FrmTodoAggregator, FrmeOptionPageTodoAggregator;

function ScanProjectTodos( AScanner: TTodoScanner; const AProject: IOTAProject; AOnProgress: TSourceScanProgressEvent;
  ALines: TScannedLines; out AItems: TArray<TTodoItem>; out AUnread: TArray<string> ): Boolean;
begin
  Result            := False;
  AItems            := nil;
  AUnread           := nil;
  if AProject = nil then
    Exit;

  var oIdentity     := ProjectIdentity( AProject );
  var oItems        := TList<TTodoItem>.Create;
  try
    // The project's own source is not in its module list
    var aFiles      := GetProjectSourceFiles( AProject, [ '.pas' ] );
    var sMain       := ProjectMainSource( AProject );
    if sMain <> '' then
      aFiles        := aFiles + [ sMain ];
    for var sFileName in aFiles do
    begin
      if ScanShouldStop( oIdentity, AOnProgress, 'Scanning: ' + ExtractFileName( sFileName ) ) then
        Exit;

      var sContent: UTF8String;
      if TryReadSource( sFileName, sContent ) then
      begin
        ALines.Remember( sFileName, sContent );
        oItems.AddRange( AScanner.ScanSource( sContent, sFileName ) );
      end
      else
        AUnread     := AUnread + [ sFileName ];
    end;
    AItems          := oItems.ToArray;
    Result          := True;
  finally
    oItems.Free;
  end;
end;

{ TTodoAggregatorPlugin }

constructor TTodoAggregatorPlugin.Create;
begin

  inherited Create( AppDataDirectory + '\TodoAggregator.xml', 'TodoAggregator' );

  // Tools > DDevExtensions > Code Analysis
  var Group         := DDevExtensionsMenuGroup( mgCodeAnalysis );
  if Group <> nil then
  begin
    FMenuItem       := TMenuItem.Create( Group );
    FMenuItem.Caption := 'TODO/FIXME &Aggregator...';
    FMenuItem.OnClick := MenuItemClick;
    Group.Add( FMenuItem );
  end;

end;

destructor TTodoAggregatorPlugin.Destroy;
begin

  DDevExtensionsMenuRemove( FMenuItem );
  inherited Destroy;

end;

procedure TTodoAggregatorPlugin.Init;
begin

  FEnabled          := True;
  FPatterns         := DefaultTodoPatterns;

end;

function TTodoAggregatorPlugin.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'TODO/FIXME Aggregator', TFrameOptionPageTodoAggregator, Self );

end;

procedure TTodoAggregatorPlugin.MenuItemClick( Sender: TObject );
begin

  if not FEnabled then
  begin
    ShowMessage( 'The TODO/FIXME Aggregator is disabled. Enable it in the DDevExtensions options.' );
    Exit;
  end;
  ShowAggregator;

end;

procedure TTodoAggregatorPlugin.ShowAggregator;
begin

  TFormTodoAggregator.Execute;

end;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    TodoAggregatorPlugin := TTodoAggregatorPlugin.Create
  else
  begin
    { Close the form first: it is modeless and owned by the IDE's Application, so it would
      otherwise outlive the code that implements it. }
    TFormTodoAggregator.CloseInstance;
    FreeAndNil( TodoAggregatorPlugin );
  end;

end;

end.

