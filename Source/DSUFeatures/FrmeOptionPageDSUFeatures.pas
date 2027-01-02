{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Options page and configuration class for the "Extended IDE Settings" feature group.
/// Owns the persisted settings (TDSUFeaturesConfig), drives the editor double-click zoom
/// patches, source-formatter hotkey override, project manager
/// "show file project" decoration, "don't break on spawned processes" debugger tweak, the
/// Ctrl+F1 confirmation dialog and several other low-level IDE behaviour switches.  The
/// "show file project" option is edited on the Projects page since 4.6.4 and still stored here.
/// </summary>
unit FrmeOptionPageDSUFeatures;

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, ToolsAPI,
  PlatformAPI,
  DCCStrs, TreePages, PluginConfig, Vcl.StdCtrls,
  ModuleData, FrmeBase, Vcl.ExtCtrls, Vcl.ActnList, VirtTreeHandler;

const
  /// <summary>The options page most of these settings are on, as the Options tree names it.</summary>
  cExtendedPage     = 'Extended IDE Settings';

type
  /// <summary>
  /// Action performed when the user double-clicks an editor tab: do nothing, zoom the
  /// editor or "super-zoom" (full-screen the editor pane).
  /// </summary>
  TEditorDblClickAction = ( ecaNone, ecaZoom, ecaSuperZoom );

  /// <summary>The IDE's two Format Source actions: the Edit menu's, and the one in the editor's own menu.</summary>
  TFormatSourceAction = ( fsaEditMenu, fsaEditorMenu );

  /// <summary>
  /// Persisted configuration and runtime hook controller for the Extended IDE Settings.
  /// Storage backs the DSUFeatures.xml file in the Application Data directory.
  /// </summary>
  TDSUFeaturesConfig = class( TPluginConfig )
  private
    /// <summary>Backing field for EditorDblClickAction.</summary>
    FEditorDblClickAction: TEditorDblClickAction;
    /// <summary>Cached byte offset of the IDE's tab-control zoom-mode flag, found by signature scan.</summary>
    FZoomModeOffset: Integer;
{$IFNDEF CPUX64}
    /// <summary>True once the IDE has been searched for that offset, so one that cannot be found is told once.</summary>
    FZoomModeSought: Boolean;
{$ENDIF}
    /// <summary>Backing field for DisableSourceFormatterHotkey.</summary>
    FDisableSourceFormatterHotkey: Boolean;
    /// <summary>The shortcut of each Format Source action, taken when it was removed.</summary>
    FFormatSourceOrgShortCuts: array[ TFormatSourceAction ] of TShortCut;
    /// <summary>Backing field for ShowFileProjectInPrjMgr.</summary>
    FShowFileProjectInPrjMgr: Boolean;
    /// <summary>Backing field for ReplaceOpenFileAtCursor.</summary>
    FReplaceOpenFileAtCursor: Boolean;
    /// <summary>Backing field for ShowAllFrames.</summary>
    FShowAllFrames: Boolean;
    /// <summary>Backing field for DontBreakOnSpawnedProcesses.</summary>
    FDontBreakOnSpawnedProcesses: Boolean;
    /// <summary>Backing field for ConfirmDlgOnDebugCtrlF1.</summary>
    FConfirmDlgOnDebugCtrlF1: Boolean;
    /// <summary>Backing field for DisableAlphaSortClassCompletion.</summary>
    FDisableAlphaSortClassCompletion: Boolean;
    /// <summary>Backing field for CleanupDebuggeeAtoms.</summary>
    FCleanupDebuggeeAtoms: Boolean;
    /// <summary>What could not be applied while the settings load, by option; nil afterwards.  The defaults are applied
    /// before the stored values, so an option the user has off fails first and is switched off after.</summary>
    FHeldNotes: TDictionary<string, string>;

    /// <summary>
    /// Puts in or takes out the hook of one option.  A hook the IDE does not allow ( an update changed the function ) is
    /// told in Messages by the option's name and goes no further, so the other options still load, and are still saved.
    /// While the settings load it is held back, and told only for an option that is on when they have loaded.
    /// The option keeps the value the user gave it: it is the setting, and the next IDE may allow the hook.  What goes
    /// wrong taking a hook out is raised.
    /// </summary>
    /// <param name="AOption">The option, as the page names it.</param>
    /// <param name="AOn">True to put the hook in.</param>
    /// <param name="ASwitch">Puts the hook in or takes it out.</param>
    /// <param name="APage">The options page the option is on.</param>
    procedure SwitchHook( const AOption: string; AOn: Boolean; const ASwitch: TProc; const APage: string = cExtendedPage );
    /// <summary>Setter for EditorDblClickAction; installs/removes the desktop-load hook and patches the IDE.</summary>
    /// <param name="Value">What an editor tab double-click does: nothing, zoom or super-zoom.</param>
    procedure SetEditorDblClickAction( Value: TEditorDblClickAction );
    /// <summary>Setter for DisableSourceFormatterHotkey; removes the Ctrl+D hotkey from the source formatter actions.  An
    /// IDE without them is told in Messages when the user switches the option on; as the settings load, only the
    /// debugger output is told, because the IDE may still make them.</summary>
    /// <param name="Value">True to remove the source formatter's keyboard shortcut.</param>
    /// <exception cref="ENotSupportedException">Raised and handled here when this IDE lacks the commands: the user is told.</exception>
    procedure SetDisableSourceFormatterHotkey( Value: Boolean );
    /// <summary>Setter for ShowFileProjectInPrjMgr; toggles project name suffix decoration.</summary>
    /// <param name="Value">True to append the owning project name to file nodes in the project manager.</param>
    procedure SetShowFileProjectInPrjMgr( const Value: Boolean );
    /// <summary>Setter for ReplaceOpenFileAtCursor; hooks the IDE's OpenModuleFile routine.</summary>
    /// <param name="Value">True to replace the IDE's Open File at Cursor with the search-path-aware version.</param>
    procedure SetReplaceOpenFileAtCursor( const Value: Boolean );
    /// <summary>Setter for ShowAllFrames; hooks TDelphiProjectModuleHandler.GetFormList.</summary>
    /// <param name="Value">True to include frames from sibling package projects in the form list.</param>
    /// <exception cref="ENotSupportedException">Raised and handled here when this IDE lacks the function: the user is told.</exception>
    procedure SetShowAllFrames( const Value: Boolean );
    /// <summary>Setter for DontBreakOnSpawnedProcesses; redirects TProcess.stopOnFirstAddr.</summary>
    /// <param name="Value">True to suppress the debugger's stop on the first instruction of spawned processes.</param>
    procedure SetDontBreakOnSpawnedProcesses( const Value: Boolean );
    /// <summary>Setter for ConfirmDlgOnDebugCtrlF1; hooks TCustomEditControl.HelpKeyword.</summary>
    /// <param name="Value">True to prompt before Ctrl+F1 context help while debugging.</param>
    procedure SetConfirmDlgOnDebugCtrlF1( const Value: Boolean );
    /// <summary>Setter for DisableAlphaSortClassCompletion; installs or removes the class-completion order patches.</summary>
    /// <param name="Value">True to disable alphabetical sorting of methods generated by class completion.</param>
    procedure SetDisableAlphaSortClassCompletion( const Value: Boolean );
    /// <summary>Setter for CleanupDebuggeeAtoms; starts or ends the atom sweeping.</summary>
    /// <param name="Value">True to sweep while the IDE is open.</param>
    procedure SetCleanupDebuggeeAtoms( const Value: Boolean );
    /// <summary>Getter for TopSearchBar; reads the IDE's Globals\TopSearchBar registry value each time.</summary>
    /// <returns>True when the IDE is set to show the search bar at the top; False outside the IDE.</returns>
    function GetTopSearchBar: Boolean;
    /// <summary>Setter for TopSearchBar; writes or deletes the IDE's Globals\TopSearchBar registry value.  The
    /// value streamed from the XML settings is ignored: the registry is the truth.</summary>
    /// <param name="Value">True to have the IDE show the code editor's search bar at the top.</param>
    /// <exception cref="System.Win.Registry.ERegistryException">The registry refused the change.</exception>
    procedure SetTopSearchBar( const Value: Boolean );
  protected
    /// <summary>Wrapper around the project manager's virtual tree control.</summary>
    FPrjMgrTree: TIDEVirtualTreeHandler;
    /// <summary>Original OnGetText handler captured before installing PMGetText.</summary>
    FOrgPMGetTextEvent: TVSTGetTextEvent;

{$IFNDEF CPUX64}
    /// <summary>Finds the project manager's tree and keeps it with its own OnGetText handler.  Without a project manager
    /// nothing is kept.</summary>
    /// <exception cref="ENotSupportedException">The tree is not there, or lacks a function this needs.</exception>
    procedure FindProjectManagerTree;
{$ENDIF}
    /// <summary>OnGetText override that appends "(ProjectName)" to file nodes when ShowFileProjectInPrjMgr is on.</summary>
    /// <param name="Sender">The virtual tree raising the event.</param>
    /// <param name="Node">The node whose text is being requested.</param>
    /// <param name="Column">Column index of the cell.</param>
    /// <param name="TextType">Whether normal or static text is being requested.</param>
    /// <param name="CellText">Receives the text to display.</param>
    procedure PMGetText( Sender: TObject; Node: PVirtualNode; Column: Integer;
      TextType: TVSTTextType; var CellText: WideString );

    /// <summary>Returns the option page tree node for "Extended IDE Settings".</summary>
    /// <returns>A TTreePage instance owned by the configuration framework.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Sets default values for all options before the persisted XML is loaded.</summary>
    procedure Init; override;

    /// <summary>Locates the editor zoom-mode byte and writes the requested value into the running IDE.</summary>
    procedure UpdateEditorDblClickAction;
    /// <summary>
    /// Removes every code redirect and IDE event handler this configuration installed
    /// (Open File At Cursor, Show All Frames, Don't Break on Spawned Processes, Ctrl+F1
    /// confirmation, alpha-sort class completion, editor-tab double-click, project-manager
    /// file text), so that no IDE code is left jumping into the plug-in after it unloads.
    /// </summary>
    procedure RemoveIdeHooks;
  public
    /// <summary>Creates the configuration object and locates the IDE registry key.</summary>
    constructor Create;
    /// <summary>Ends the atom sweeping and takes the hooks out.  Saves nothing.</summary>
    destructor Destroy; override;
  published
    /// <summary>When True, replaces the IDE's "Open File at Cursor" with a search-path-aware version.</summary>
    property ReplaceOpenFileAtCursor: Boolean read FReplaceOpenFileAtCursor write SetReplaceOpenFileAtCursor;
    /// <summary>When True, includes frames from sibling package projects in the form list.</summary>
    property ShowAllFrames: Boolean read FShowAllFrames write SetShowAllFrames;
    /// <summary>When True, suppresses the source formatter's keyboard shortcut.</summary>
    property DisableSourceFormatterHotkey: Boolean read FDisableSourceFormatterHotkey write SetDisableSourceFormatterHotkey;
    /// <summary>When True, appends the owning project name in parentheses to file nodes in the project manager.</summary>
    property ShowFileProjectInPrjMgr: Boolean read FShowFileProjectInPrjMgr write SetShowFileProjectInPrjMgr;
    /// <summary>Behaviour for editor tab double-click: none, zoom or super-zoom.</summary>
    property EditorDblClickAction: TEditorDblClickAction read FEditorDblClickAction write SetEditorDblClickAction;
    /// <summary>When True, suppresses the debugger's "stop on first instruction" for spawned processes.</summary>
    property DontBreakOnSpawnedProcesses: Boolean read FDontBreakOnSpawnedProcesses write SetDontBreakOnSpawnedProcesses;
    /// <summary>When True, prompts before invoking context help with Ctrl+F1 during debugging.</summary>
    property ConfirmDlgOnDebugCtrlF1: Boolean read FConfirmDlgOnDebugCtrlF1 write SetConfirmDlgOnDebugCtrlF1;
    /// <summary>When True, disables alphabetical sorting of newly generated class-completion methods.</summary>
    property DisableAlphaSortClassCompletion: Boolean read FDisableAlphaSortClassCompletion write SetDisableAlphaSortClassCompletion;
    /// <summary>When True, deletes the global atoms that killed VCL programs left behind, so the table never fills up.</summary>
    property CleanupDebuggeeAtoms: Boolean read FCleanupDebuggeeAtoms write SetCleanupDebuggeeAtoms;
    /// <summary>
    /// When True, the IDE shows the code editor's search bar ( Ctrl+F ) at the top of the editor instead of the bottom.
    /// The IDE's own undocumented setting, read when the IDE starts, so a change takes effect after a restart.
    /// </summary>
    property TopSearchBar: Boolean read GetTopSearchBar write SetTopSearchBar;
  end;

  /// <summary>
  /// VCL frame that hosts the option-page UI for TDSUFeaturesConfig in the IDE Options
  /// dialog tree.
  /// </summary>
  TFrameOptionPageDSUFeatures = class( TFrameBase, ITreePageComponent )
    /// <summary>Combo box selecting the editor tab double-click action.</summary>
    cbxEditorTabDblClickAction: TComboBox;
    /// <summary>Label for the editor tab double-click combo box.</summary>
    lblEditorTabDblClickAction: TLabel;
    /// <summary>Check box for the DisableSourceFormatterHotkey option.</summary>
    chkDisableSourceFormatterHotkey: TCheckBox;
    /// <summary>Check box for the ReplaceOpenFileAtCursor option.</summary>
    chkReplaceOpenFileAtCursor: TCheckBox;
    /// <summary>Check box for the ShowAllFrames option.</summary>
    chkShowAllFrames: TCheckBox;
    /// <summary>Check box for the DontBreakOnSpawnedProcesses option.</summary>
    chkDontBreakOnSpawnedProcesses: TCheckBox;
    /// <summary>Check box for the ConfirmDlgOnDebugCtrlF1 option.</summary>
    chkConfirmDlgOnDebugCtrlF1: TCheckBox;
    /// <summary>Check box for the DisableAlphaSortClassCompletion option.</summary>
    chkDisableAlphaSortClassCompletion: TCheckBox;
    /// <summary>Check box for the TopSearchBar option.</summary>
    chkTopSearchBar: TCheckBox;
    /// <summary>Check box for the CleanupDebuggeeAtoms option.</summary>
    chkCleanupDebuggeeAtoms: TCheckBox;
  private
    /// <summary>Backing configuration object supplied through SetUserData.</summary>
    FDSUFeatures: TObject;
    /// <summary>The configuration object being edited.</summary>
    /// <returns>The user data.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TDSUFeaturesConfig.</exception>
    function EditedConfig: TDSUFeaturesConfig;
  public
    /// <summary>Stores the supplied configuration object for later Load/Save calls.</summary>
    /// <param name="UserData">Configuration object expected to be a TDSUFeaturesConfig.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the frame controls, and disables those that do nothing in the 64-bit IDE.</summary>
    procedure LoadData;
    /// <summary>Reads the controls back into the configuration object and persists it.</summary>
    procedure SaveData;
    /// <summary>Called by the framework when the page is shown; no-op.</summary>
    procedure Selected;
    /// <summary>Called by the framework when the page is hidden; no-op.</summary>
    procedure Unselected;
  end;

/// <summary>
/// Installs or removes the DSU features hook layer and creates/destroys the singleton
/// configuration object.
/// </summary>
/// <param name="Unload">True to shut down, False to start up.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton configuration instance accessed by other plugin units.</summary>
  DSUFeaturesConfig : TDSUFeaturesConfig;

implementation

uses
  Main, DSUFeatures, IDEHooks, Hooking, IDEUtils, ToolsAPIHelpers,
  AppConsts, DisableAlphaSortClassCompletion, CodeTemplateCore, PathCompactorCore, TopSearchBarSetting, CleanupDebuggeeAtoms,
  ProjectResource;

{$R *.dfm}

var
  GlobalBaseRegKey  : string;

procedure InitPlugin( Unload: Boolean );
begin
  DSUFeatures.InitPlugin( Unload );
  if not Unload then
  begin
    DSUFeaturesConfig := TDSUFeaturesConfig.Create;
  end
  else
  begin
    FreeAndNil( DSUFeaturesConfig );
  end;
end;

{ TFrameOptionPageDSUFeatures }

procedure TFrameOptionPageDSUFeatures.SetUserData( UserData: TObject );
begin
  FDSUFeatures      := UserData;
end;

function TFrameOptionPageDSUFeatures.EditedConfig: TDSUFeaturesConfig;
begin
  if FDSUFeatures is not TDSUFeaturesConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageDSUFeatures: no TDSUFeaturesConfig to edit' );
  Result            := TDSUFeaturesConfig( FDSUFeatures );
end;

procedure TFrameOptionPageDSUFeatures.LoadData;
begin
  var oConfig       := EditedConfig;

  chkDisableSourceFormatterHotkey.Checked := oConfig.DisableSourceFormatterHotkey;
  cbxEditorTabDblClickAction.ItemIndex := Ord( oConfig.EditorDblClickAction );
  chkReplaceOpenFileAtCursor.Checked := oConfig.ReplaceOpenFileAtCursor;
  chkShowAllFrames.Checked := oConfig.ShowAllFrames;
  chkDontBreakOnSpawnedProcesses.Checked := oConfig.DontBreakOnSpawnedProcesses;
  chkConfirmDlgOnDebugCtrlF1.Checked := oConfig.ConfirmDlgOnDebugCtrlF1;
  chkDisableAlphaSortClassCompletion.Checked := oConfig.DisableAlphaSortClassCompletion;
  chkTopSearchBar.Checked := oConfig.TopSearchBar;
  chkCleanupDebuggeeAtoms.Checked := oConfig.CleanupDebuggeeAtoms;
{$IFDEF CPUX64}
  // These features hook IDE internals through code redirects, x86 byte signatures or the
  // IDE virtual-tree imports, none of which work on the 64-bit IDE.  Their settings are
  // kept for the 32-bit IDE that shares the configuration, but they cannot be changed here.
  for var LControl in TArray<TControl>.Create( lblEditorTabDblClickAction, cbxEditorTabDblClickAction,
    chkReplaceOpenFileAtCursor, chkDontBreakOnSpawnedProcesses, chkConfirmDlgOnDebugCtrlF1,
    chkDisableAlphaSortClassCompletion ) do
  begin
    LControl.Enabled := False;
    LControl.Hint   := 'Not available on the 64-bit IDE';
    LControl.ShowHint := True;
  end;
{$ENDIF}
end;

procedure TFrameOptionPageDSUFeatures.SaveData;
begin
  var oConfig       := EditedConfig;

  // Whatever a setting raises, those before it are saved
  try
    oConfig.DisableSourceFormatterHotkey := chkDisableSourceFormatterHotkey.Checked;
    oConfig.EditorDblClickAction := TEditorDblClickAction( cbxEditorTabDblClickAction.ItemIndex );
    oConfig.ReplaceOpenFileAtCursor := chkReplaceOpenFileAtCursor.Checked;
    oConfig.ShowAllFrames := chkShowAllFrames.Checked;
    oConfig.DontBreakOnSpawnedProcesses := chkDontBreakOnSpawnedProcesses.Checked;
    oConfig.ConfirmDlgOnDebugCtrlF1 := chkConfirmDlgOnDebugCtrlF1.Checked;
    oConfig.DisableAlphaSortClassCompletion := chkDisableAlphaSortClassCompletion.Checked;
    oConfig.CleanupDebuggeeAtoms := chkCleanupDebuggeeAtoms.Checked;
    // Last: raises when the registry refuses it
    oConfig.TopSearchBar := chkTopSearchBar.Checked;
  finally
    oConfig.Save;
  end;
end;

procedure TFrameOptionPageDSUFeatures.Selected;
begin
end;

procedure TFrameOptionPageDSUFeatures.Unselected;
begin
end;

{ TDSUFeaturesConfig }

type
  TOpenControl = class( TControl );

const
  /// <summary>The editor tab option, as the page names it.</summary>
  cEditorTabOption  = 'Editor tab double click action';

{$IFNDEF CPUX64}
procedure OrgLoadRuntimeDesktop( Instance: TObject );
  external coreide_bpl name '@Desktop@TDesktopStates@LoadRuntimeDesktop$qqrv';

var
  HookDesktopLoadRuntimeDesktop: TRedirectCode;
{$ENDIF CPUX64}

procedure UndoEditorZoom;
var
  I, Index          : Integer;
  EditWindow        : TCustomForm;
  EditorDockPanel   : TPanel;
  FoundVisible      : Boolean;
begin
  EditWindow        := FindForm( 'EditWindow_0', 'TEditWindow' );
  if EditWindow <> nil then
  begin
    { When the IDE switches to the Debug Desktop and then back, the
      zoomed editor can't be restored anymore. The following code
      restores the zoomed editor before the IDE switches to the Debug
      Desktop. }
    FoundVisible    := False;
    for I := 0 to EditWindow.ControlCount - 1 do
    begin
      if EditWindow.Controls[ I ].ClassName = 'TEditorDockPanel' then
      begin
        EditorDockPanel := TPanel( EditWindow.Controls[ I ] );
        for Index := 0 to EditorDockPanel.DockClientCount - 1 do
        begin
          if EditorDockPanel.DockClients[ Index ].Visible then
          begin
            FoundVisible := True;
            Break;
          end;
        end;
      end;
      if FoundVisible then
        Break;
    end;

    if not FoundVisible then
    begin
      // Called from inside the IDE's desktop switch: a renamed or missing tab control
      // must not raise there.
      var LTabControl := EditWindow.FindComponent( 'TabControl' );
      if ( LTabControl is TControl ) then
        TOpenControl( LTabControl ).DblClick;
    end;
  end;
end;

{$IFNDEF CPUX64}
procedure DesktopLoadRuntimeDesktop( Instance: TObject );
begin
  { Runs inside the IDE's desktop switch: failing to undo the zoom must not stop the switch itself, so the
    failure goes to the debug output. }
  try
    UndoEditorZoom;
  except
    on E: Exception do
      OutputDebugString( PChar( 'DDevExtensions: could not undo the editor zoom before the desktop switch: ' + E.ClassName +
        ': ' + E.Message ) );
  end;
  CodeRestore( HookDesktopLoadRuntimeDesktop );
  try
    OrgLoadRuntimeDesktop( Instance );
  finally
    CodeRedirect( @OrgLoadRuntimeDesktop, @DesktopLoadRuntimeDesktop, HookDesktopLoadRuntimeDesktop );
  end;
end;
{$ENDIF CPUX64}

{
coreide140.@Editorform@TEditWindow@TabControlDblClick$qqrp14System@TObject:
2084FB10 55               push ebp
2084FB11 8BEC             mov ebp,esp
2084FB13 83C4F0           add esp,-$10
2084FB16 53               push ebx
2084FB17 56               push esi
2084FB18 57               push edi
2084FB19 8945FC           mov [ebp-$04],eax
2084FB1C 8B45FC           mov eax,[ebp-$04]
2084FB1F 80B85105000000   cmp byte ptr [eax+$00000551],$00  <<< we are interested in this variable
}

type
  PTabControlDblClickRec = ^TTabControlDblClickRec;
  TTabControlDblClickRec = packed record
    PushEbp: Byte;
    MovEbpEsp: Word;
    AddEsp_10: array[ 0..2 ] of Byte;
    PushEbx: Byte;
    PushEsi: Byte;
    PushEdi: Byte;
    MovMemEax: array[ 0..2 ] of Byte;
    MovEaxMem: array[ 0..2 ] of Byte;
    CmpMem0: packed record
      CmpEax: Word;
      Offset: Integer;
      Zero: Byte;
    end;
  end;

{$IFNDEF CPUX64}
/// <summary>Finds where the IDE's editor window keeps its zoom mode, by matching the 32-bit code of its double-click
/// handler.</summary>
/// <returns>The field's offset in the window object.</returns>
/// <exception cref="ENotSupportedException">The handler is not there, or its code is another than the one known.</exception>
function FindZoomModeOffset: Integer;
begin
  var DblClick: PTabControlDblClickRec := DbgStrictGetProcAddress( GetModuleHandle( coreide_bpl ),
    '@Editorform@TEditWindow@TabControlDblClick$qqrp14System@TObject' );
  if ( DblClick = nil ) or not (
    ( DblClick.PushEbp = $55 ) and
    ( DblClick.MovEbpEsp = $EC8B ) and
    ( DblClick.AddEsp_10[ 0 ] = $83 ) and ( DblClick.AddEsp_10[ 1 ] = $C4 ) and ( DblClick.AddEsp_10[ 2 ] = $F0 ) and
    ( DblClick.PushEbx = $53 ) and
    ( DblClick.PushEsi = $56 ) and
    ( DblClick.PushEdi = $57 ) and
    ( DblClick.MovMemEax[ 0 ] = $89 ) and ( DblClick.MovMemEax[ 1 ] = $45 ) and ( DblClick.MovMemEax[ 2 ] = $FC ) and
    ( DblClick.MovEaxMem[ 0 ] = $8B ) and ( DblClick.MovEaxMem[ 1 ] = $45 ) and ( DblClick.MovEaxMem[ 2 ] = $FC ) and
    ( DblClick.CmpMem0.CmpEax = $B880 ) and ( DblClick.CmpMem0.Zero = $00 ) ) then
    raise ENotSupportedException.Create( 'its editor window handles a double click in another way than expected' );
  Result            := DblClick.CmpMem0.Offset;
end;
{$ENDIF}

procedure TDSUFeaturesConfig.UpdateEditorDblClickAction;
const
  ZoomModes         : array[ TEditorDblClickAction ] of Byte = ( 0, 2, 3 );
var
  EditWindow        : TCustomForm;
begin
{$IFNDEF CPUX64}
  // On Win64 the 32-bit code to match does not exist, so nothing is searched and the
  // feature stays inert (FZoomModeOffset remains 0).
  if not FZoomModeSought then
  begin
    FZoomModeSought := True;
    SwitchHook( cEditorTabOption, True,
      procedure
      begin
        FZoomModeOffset := FindZoomModeOffset;
      end );
  end;
{$ENDIF}

  { Only for the main editor window }
  if FZoomModeOffset <> 0 then
  begin
    EditWindow      := FindForm( 'EditWindow_0', 'TEditWindow' );
    if EditWindow <> nil then
      PByte( PByte( EditWindow ) + FZoomModeOffset )^ := ZoomModes[ FEditorDblClickAction ];
  end;
end;

constructor TDSUFeaturesConfig.Create;
begin
  if BorlandIDEServices <> nil then
  begin
    GlobalBaseRegKey := ( BorlandIDEServices as IOTAServices ).GetBaseRegistryKey + '\Globals';
    if GlobalBaseRegKey[ 1 ] = '\' then
      GlobalBaseRegKey := Copy( GlobalBaseRegKey, 2, MaxInt );
  end;
  FHeldNotes        := TDictionary<string, string>.Create;
  inherited Create( AppDataDirectory + '\DSUFeatures.xml', 'DSUFeatures' );
  if FEditorDblClickAction = ecaNone then
    FHeldNotes.Remove( cEditorTabOption );
  for var sNote in FHeldNotes.Values do
    NoteInMessages( sNote );
  FreeAndNil( FHeldNotes );
end;

/// <summary>
/// Takes out every redirect of this unit, whatever its option says.  Switching an option off cannot remove a redirect while
/// another expert's patch sits on it; the option is off from then on, so only this still removes it before the DLL goes.
/// </summary>
procedure RemoveRedirects; forward;

procedure TDSUFeaturesConfig.RemoveIdeHooks;
begin
  // The property setters restore the redirects they installed and the shortcut they took off.  The fields change, but
  // nothing is saved after this point, so the persisted settings are unaffected.
  ReplaceOpenFileAtCursor := False;
  ShowAllFrames     := False;
  DontBreakOnSpawnedProcesses := False;
  ConfirmDlgOnDebugCtrlF1 := False;
  DisableAlphaSortClassCompletion := False;
  DisableSourceFormatterHotkey := False;
  RemoveRedirects;

{$IFNDEF CPUX64}
  // Hand the project-manager tree its own OnGetText back, but only while that same tree
  // still exists: at IDE shutdown it may already have been destroyed.
  if ( Assigned( FPrjMgrTree ) ) then
  begin
    var LForm       := FindForm( 'ProjectManagerForm', '' );
    if ( Assigned( LForm ) ) and ( LForm.FindComponent( 'ProjectTree2' ) = FPrjMgrTree.Tree ) then
      FPrjMgrTree.OnGetText := FOrgPMGetTextEvent;
    FreeAndNil( FPrjMgrTree );
  end;
{$ENDIF}
end;

destructor TDSUFeaturesConfig.Destroy;
begin
  FreeAndNil( FHeldNotes ); // left only when the constructor raised
  // First, and whatever the other steps do: a thread that still runs when the DLL goes faults the IDE
  try
    CleanupDebuggeeAtoms := False;
  finally
    try
      RemoveIdeHooks;
    finally
      inherited Destroy;
    end;
  end;
end;

procedure TDSUFeaturesConfig.Init;
begin
  inherited Init;
  ShowFileProjectInPrjMgr := True;
  EditorDblClickAction := ecaZoom;

  ConfirmDlgOnDebugCtrlF1 := True;
  CleanupDebuggeeAtoms := True;
end;

function TDSUFeaturesConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( cExtendedPage, TFrameOptionPageDSUFeatures, Self );
end;

function TDSUFeaturesConfig.GetTopSearchBar: Boolean;
begin
  // The IDE's own value, also set outside DDevExtensions, so read each time: the registry, not the XML, is the truth
  Result            := ( GlobalBaseRegKey <> '' ) and ReadTopSearchBar( GlobalBaseRegKey );
end;

procedure TDSUFeaturesConfig.SetTopSearchBar( const Value: Boolean );
begin
  if not Loading and ( GlobalBaseRegKey <> '' ) then
    WriteTopSearchBar( GlobalBaseRegKey, Value );
end;

{$IFNDEF CPUX64}
var
  TProcess_stopOnFirstAddrHook: TRedirectCode;

const
  _IDbkThread_      = '41System@%DelphiInterface$14Dbk@IDbkThread%'; // XE7+

function TProcess_stopOnFirstAddr( Process: TObject; Addr: Pointer; const Intf: IInterface; var ShouldStop: LongWord ): HRESULT; stdcall;
  external dbkdebugide_bpl name '@Debug@TProcess@stopOnFirstAddr$qqs' + _xp_ + '17Dbk@DbkProcAddr_tx' + _IDbkThread_ + 'rui';

function DbgStopOnFirstAddr( Process: TObject; Addr: Pointer; const Intf: IInterface; var ShouldStop: LongWord ): HRESULT; stdcall;
begin
  if ( BorlandIDEServices as IOTADebuggerServices ).ProcessCount <= 1 then
    ShouldStop      := 1
  else
    ShouldStop      := 0;
  Result            := S_OK;
end;

/// <summary>Redirects an IDE function, and raises when that fails: <c>CodeRedirect</c> itself says nothing.  For the
/// 32-bit IDE only: in the 64-bit one the options that need it are greyed out.</summary>
/// <param name="AProc">The function.</param>
/// <param name="ANewProc">What replaces it.</param>
/// <param name="AHook">The redirect's state.</param>
/// <exception cref="EOSError">Windows did not let the function be changed.</exception>
procedure Redirect( AProc, ANewProc: Pointer; var AHook: TRedirectCode );
begin
  CodeRedirect( AProc, ANewProc, AHook );
  if AHook.Count = 0 then
    RaiseLastOSError;
end;
{$ENDIF CPUX64}

procedure TDSUFeaturesConfig.SwitchHook( const AOption: string; AOn: Boolean; const ASwitch: TProc; const APage: string );
begin
  if not AOn and ( FHeldNotes <> nil ) then
    FHeldNotes.Remove( AOption );
  try
    ASwitch( );
  except
    on E: Exception do
    begin
      if not AOn then
        raise;
      var sNote     := APage + ': "' + AOption + '" could not be applied to this IDE: ' + E.Message;
      if FHeldNotes <> nil then
        FHeldNotes.AddOrSetValue( AOption, sNote )
      else
        NoteInMessages( sNote );
    end;
  end;
end;

procedure TDSUFeaturesConfig.SetDontBreakOnSpawnedProcesses( const Value: Boolean );
begin
  if Value <> FDontBreakOnSpawnedProcesses then
  begin
    FDontBreakOnSpawnedProcesses := Value;
{$IFNDEF CPUX64}
    SwitchHook( 'Don''t break when starting spawned processes', Value,
      procedure
      begin
        if Value then
          Redirect( @TProcess_stopOnFirstAddr, @DbgStopOnFirstAddr, TProcess_stopOnFirstAddrHook )
        else
          RemoveCodeRedirect( TProcess_stopOnFirstAddrHook );
      end );
{$ENDIF CPUX64}
  end;
end;

procedure TDSUFeaturesConfig.SetDisableSourceFormatterHotkey( Value: Boolean );
const
  CActionNames      : array[ TFormatSourceAction ] of string = ( 'actFormatSource', 'actFormatSource2' );
begin
  if Value <> FDisableSourceFormatterHotkey then
  begin
    FDisableSourceFormatterHotkey := Value;

    var bFound      := False;
    for var iI := 0 to Screen.DataModuleCount - 1 do
      if InheritsFromClassName( Screen.DataModules[ iI ], 'TFormatterActions' ) then
        for var eAction := Low( CActionNames ) to High( CActionNames ) do
        begin
          var Component := Screen.DataModules[ iI ].FindComponent( CActionNames[ eAction ] );
          if Component is not TCustomAction then
            Continue;
          bFound    := True;
          var FormatAction := TCustomAction( Component );
          // The menu items follow their action.  One that has no shortcut had none to take, or has had it taken; one
          // the user has given a shortcut since keeps that
          if Value then
          begin
            if FormatAction.ShortCut <> 0 then
              FFormatSourceOrgShortCuts[ eAction ] := FormatAction.ShortCut;
            FormatAction.ShortCut := 0;
          end
          else if FormatAction.ShortCut = 0 then
            FormatAction.ShortCut := FFormatSourceOrgShortCuts[ eAction ];
        end;
    if bFound then
      Exit;
    if Value and not Loading then
      SwitchHook( 'Disable Source Formatter hotkey (Ctrl+D)', True,
        procedure
        begin
          raise ENotSupportedException.Create( 'its source formatter commands were not found' );
        end )
    else
      OutputDebugString( 'DDevExtensions: source formatter hotkey not changed: the IDE''s formatter actions were not found' );
  end;
end;

type
  IBorlandIDE = interface
    [ '{94E8CFB7-D95E-11D1-AB02-00C04FB16FB3}' ]
    function CreateProjectGroup( const AProjectGroup, AFileSystem: string; Existing: Boolean ): Boolean;
    function OpenFile( const AFileName: string; MustExist, Show: Boolean ): TObject;
    function Compile( CompileMode: {TCompileMode}Integer; Wait: Boolean ): Boolean;
    procedure FileOpenDialog( const AFileName: string );
    function CloseProjectGroup: Boolean;
    function TerminateDebugging: Boolean;
    {...}
  end;

{$IFNDEF CPUX64}
var
  OrgCallOpenModuleFile: procedure( const ModuleName, EditorFileName: string );

procedure OpenModuleFile( const ModuleName, EditorFileName: string );
  external delphicoreide_bpl name '@Commonpasreg@OpenModuleFile$qqrx20System@UnicodeStringt1';

function ExpandRootMacro( const InString: string; const AdditionalVars: TObject = nil ): string;
  external coreide_bpl name '@Uiutils@ExpandRootMacro$qqrx20System@UnicodeString' + _xp_ + '22Codemgr@TNameValueHash';

procedure HookedOpenModuleFile( const ModuleName, EditorFileName: string );
const
  cWin32Platform    = 'Win32';
  cWinNX32Platform  = 'WinNX32';
  cOSX32Platform    = 'OSX32';
  cWin64Platform    = 'Win64';
  cLinux32Platform  = 'Linux32';
  cAndroidPlatform  = 'Android';
  ciOSSimulatorPlatform = 'iOSSimulator';
  ciOSDevicePlatform = 'iOSDevice';

  function FindEditorFileProject( const FileName: string ): IOTAProject;
  var
    I               : Integer;
    Group           : IOTAProjectGroup;
  begin
    Result          := GetActiveProject( );
    if Result <> nil then
      if Result.FindModuleInfo( FileName ) <> nil then
        Exit;

    Group           := GetActiveProjectGroup( );
    if Group <> nil then
    begin
      for var GroupProject in GroupProjects( Group ) do
      begin
        Result      := GroupProject;
        if AnsiSameText( FileName, Result.FileName ) or ( Result.FindModuleInfo( FileName ) <> nil ) then
          Exit;
        for I := 0 to Result.ModuleFileCount - 1 do
          if AnsiSameText( FileName, Result.ModuleFileEditors[ I ].FileName ) then
            Exit;
      end;
    end;
    Result          := GetActiveProject( );
  end;

  function FindProjectModuleInfo( const Project: IOTAProject; const ModuleFileName: string ): IOTAModuleInfo;
  var
    I               : Integer;
    FileName        : string;
  begin
    for I := 0 to Project.GetModuleCount - 1 do
    begin
      Result        := Project.GetModule( I );
      FileName      := ExtractFileName( Result.FileName );
      if FileName <> '' then
      begin
        if AnsiSameText( FileName, ModuleFileName ) or
          AnsiSameText( FileName, ModuleFileName + ExtractFileExt( FileName ) ) or
          ( AnsiSameText( ChangeFileExt( FileName, '.dfm' ), ModuleFileName )
          and FileExists( ChangeFileExt( Result.FileName, '.dfm' ) ) ) then
        begin
          Exit;
        end;
      end;
    end;
    // The project's own files ( its .dpr ), which are no modules of it
    for I := 0 to Project.ModuleFileCount - 1 do
    begin
      var sFullName := Project.ModuleFileEditors[ I ].FileName;
      FileName      := ExtractFileName( sFullName );
      if AnsiSameText( FileName, ModuleFileName ) or
        AnsiSameText( FileName, ModuleFileName + ExtractFileExt( FileName ) ) then
      begin
        Result      := Project.FindModuleInfo( sFullName );
        if Result <> nil then
          Exit;
      end;
    end;
    Result          := nil;
  end;

  procedure AppendPath( var Path: string; const AppendPath: string );
  begin
    if Path = '' then
      Path          := Trim( AppendPath )
    else
      Path          := Path + ';' + Trim( AppendPath );
  end;

  procedure AppendProjectSearchDirs( var SearchPaths: string; const Project: IOTAProject );
  var
    OptionConfig    : IOTAProjectOptionsConfigurations;
    Dirs            : TStrings;
    I               : Integer;
  begin
    AppendPath( SearchPaths, ExtractFileDir( Project.FileName ) );

    Dirs            := TStringList.Create;
    try
      if Supports( Project.ProjectOptions, IOTAProjectOptionsConfigurations, OptionConfig ) then
      begin
        // The active platform's: a folder set for one platform only is in no other
        var BuildConfig := ActiveBuildConfiguration( Project );
        if ( BuildConfig = nil ) and ( OptionConfig.ConfigurationCount > 0 ) then
          BuildConfig := OptionConfig.Configurations[ 0 ];

        if BuildConfig <> nil then
          BuildConfig.GetValues( DCCStrs.sUnitSearchPath, Dirs );
      end
      else
        SplitPaths( Dirs, VarToStrDef( Project.ProjectOptions.Values[ 'UnitDir' ], '' ) );

      { A relative entry is resolved against the project's folder by name: setting the process's current
        directory for it would change it under every other thread of the IDE. }
      for I := 0 to Dirs.Count - 1 do
        AppendPath( SearchPaths, AbsoluteDirList( ExpandRootMacro( Dirs[ I ] ), ExtractFileDir( Project.FileName ) ) );
    finally
      Dirs.Free;
    end;
  end;

  function FindInSearchPath( const FileName, SearchPath, BaseDir: string; Namespaces: TStrings ): string;
  var
    I, Count        : Integer;
    Name, Dir, BaseName: string;
  begin
    if Namespaces <> nil then
    begin
      Count         := Namespaces.Count;
      Dir           := ExtractFilePath( FileName );
      BaseName      := '.' + ExtractFileName( FileName );
    end
    else
      Count         := 1;

    for I := 0 to Count - 1 do
    begin
      if ( I = 0 ) and ( Namespaces = nil ) then
        Name        := FileName
      else
        Name        := Dir + Namespaces[ I ] + BaseName;

      Result        := FindFileInDirs( Name, SearchPath, BaseDir );
      if Result <> '' then
        Break;
      Result        := FindFileInDirs( Name + '.pas', SearchPath, BaseDir );
      if Result <> '' then
        Break;
      Result        := FindFileInDirs( Name + '.inc', SearchPath, BaseDir );
      if Result <> '' then
        Break;
      Result        := FindFileInDirs( Name + '.cpp', SearchPath, BaseDir );
      if Result <> '' then
        Break;
      Result        := FindFileInDirs( Name + '.h', SearchPath, BaseDir );
      if Result <> '' then
        Break;
      Result        := FindFileInDirs( Name + '.hpp', SearchPath, BaseDir );
      if Result <> '' then
        Break;
    end;
  end;

var
  I                 : Integer;
  ModuleFileName    : string;
  EditorFileProject : IOTAProject;
  Group             : IOTAProjectGroup;
  ModuleInfo        : IOTAModuleInfo;
  Module            : IOTAModule;
  EnvOptions        : IOTAEnvironmentOptions;
  SearchPath, IDESearchPath: string;
  BaseDir, FoundFileName: string;
  Namespaces        : TStrings;
  PlatformName      : string;
  FrameworkType     : string;
  OptionNames       : TOTAOptionNameArray;
  OptionNameList    : TStringList;
begin
  if IsDeviceName( ModuleName ) then
    raise EArgumentException.CreateFmt( '"%s" is the name of a Windows device, not of a file', [ ModuleName ] );

  EditorFileProject := FindEditorFileProject( EditorFileName );
  // Also for a name with a folder, whose search below goes through the group's other projects too
  Group             := GetActiveProjectGroup( );

  ModuleFileName    := ExtractFileName( ModuleName );
  if ModuleFileName = ModuleName then // No path in the ModuleName => check the projects
  begin
    // Find the module in the active project
    ModuleInfo      := nil;
    if EditorFileProject <> nil then
      ModuleInfo    := FindProjectModuleInfo( EditorFileProject, ModuleFileName );
    if ( ModuleInfo = nil ) and ( Group <> nil ) then
    begin
      // Find the module in the project group
      for var GroupProject in GroupProjects( Group ) do
      begin
        if GroupProject <> EditorFileProject then
        begin
          ModuleInfo := FindProjectModuleInfo( GroupProject, ModuleFileName );
          if ModuleInfo <> nil then
            Break;
        end;
      end;
    end;

    if ModuleInfo <> nil then
    begin
      Module        := ModuleInfo.OpenModule;
      if Module <> nil then
      begin
        Module.ShowFilename( ModuleInfo.FileName );
        Exit;
      end;
    end;
  end;

  { The folder a relative name or search-path entry is taken from: the project's, as the IDE's own lookup does, or
    else the current one.  Read, never set: the current directory is shared by every thread of the IDE.  The
    search then gives a full file name, which IOTAActionServices.OpenFile needs. }
  BaseDir           := '';
  if EditorFileProject <> nil then
    BaseDir         := ExtractFileDir( EditorFileProject.FileName );
  if BaseDir = '' then
    BaseDir         := GetCurrentDir;

  // As the compiler looks for an include file: in the folder of the file that names it, then in the project's
  SearchPath        := '';
  if EditorFileName <> '' then
    AppendPath( SearchPath, ExtractFileDir( EditorFileName ) );
  AppendPath( SearchPath, BaseDir );
  AppendPath( SearchPath, GetCurrentDir );

  // Try to find the file in the project's search path
  if EditorFileProject <> nil then
    AppendProjectSearchDirs( SearchPath, EditorFileProject );
  for var GroupProject in GroupProjects( Group ) do
    if GroupProject <> EditorFileProject then
      AppendProjectSearchDirs( SearchPath, GroupProject );

  // Try to find the file in the global search paths
  EnvOptions        := ( BorlandIDEServices as IOTAServices ).GetEnvironmentOptions;
  IDESearchPath     := '';

  // Don't access EnvOptions that don't exist (in the loaded personalities). The IDE will crash.
  OptionNames       := EnvOptions.GetOptionNames;
  OptionNameList    := TStringList.Create;
  try
    OptionNameList.Duplicates := dupIgnore; // OptionNames are duplicated for each Platform but there is no way to access them through EnvOptions
    OptionNameList.Sorted := True;

    for I := 0 to High( OptionNames ) do
      OptionNameList.Add( OptionNames[ I ].Name );
    OptionNames     := nil; // release memory

    if OptionNameList.IndexOf( 'LibraryPath' ) <> -1 then
      AppendPath( IDESearchPath, GetProjectEnvOptionPaths( EditorFileProject, 'LibraryPath' ) );
    if OptionNameList.IndexOf( 'BrowsingPath' ) <> -1 then
      AppendPath( IDESearchPath, GetProjectEnvOptionPaths( EditorFileProject, 'BrowsingPath' ) );
    if OptionNameList.IndexOf( 'CppLibraryPath' ) <> -1 then
      AppendPath( IDESearchPath, GetProjectEnvOptionPaths( EditorFileProject, 'CppLibraryPath' ) );
    if OptionNameList.IndexOf( 'CppIncludePath' ) <> -1 then
      AppendPath( IDESearchPath, GetProjectEnvOptionPaths( EditorFileProject, 'CppIncludePath' ) );
    if OptionNameList.IndexOf( 'CppSearchPath' ) <> -1 then
      AppendPath( IDESearchPath, GetProjectEnvOptionPaths( EditorFileProject, 'CppSearchPath' ) );
    if OptionNameList.IndexOf( 'CppBrowsingPath' ) <> -1 then
      AppendPath( IDESearchPath, GetProjectEnvOptionPaths( EditorFileProject, 'CppBrowsingPath' ) );
  finally
    OptionNameList.Free;
  end;
  EnvOptions        := nil;
  IDESearchPath     := ExpandRootMacro( IDESearchPath );

  FoundFileName     := '';
  AppendPath( SearchPath, IDESearchPath );
  SearchPath        := SplitAndConcatList( SearchPath, ';' ); // eliminates duplicates

  // Up to six names for each unit scope are looked for in every folder of the list
  SearchPath        := ExistingDirs( AbsoluteDirList( SearchPath, BaseDir ) );

  FoundFileName   := FindInSearchPath( ModuleName, SearchPath, BaseDir, nil );
  if ( FoundFileName = '' ) and ( ModuleName <> ModuleFileName ) then
    FoundFileName := FindInSearchPath( ModuleFileName, SearchPath, BaseDir, nil );

  if FoundFileName = '' then
  begin
    Namespaces    := TStringList.Create;
    try
      if EditorFileProject <> nil then
      begin
        var BuildConfig := ActiveBuildConfiguration( EditorFileProject );
        // Evaluated: Value gives the nearest configuration's text, where a project's own names are a macro
        if BuildConfig <> nil then
          ExtractStrings( [ ';' ], [ ], PChar( BuildConfig.GetValue( DCCStrs.sNamespace, True ) ), Namespaces );

        PlatformName := EditorFileProject.CurrentPlatform;
        FrameworkType := EditorFileProject.FrameworkType;
      end
      else
      begin
        PlatformName := cWin32Platform;
        FrameworkType := sFrameworkTypeVCL;
      end;

      // RTL
      ExtractStrings( [ ';' ], [ ], 'System;Xml;Data;Datasnap;Web;Soap', Namespaces );
      // Windows
      if ( PlatformName = cWin32Platform ) or ( PlatformName = cWin64Platform ) then
        ExtractStrings( [ ';' ], [ ], 'Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win', Namespaces );
      // Win32
      if PlatformName = cWin32Platform then
        ExtractStrings( [ ';' ], [ ], 'Bde', Namespaces );
      // MacOS
      if ( PlatformName = cOSX32Platform ) or {(PlatformName = cOSX64Platform) or}
        ( PlatformName = ciOSSimulatorPlatform ) or ( PlatformName = ciOSDevicePlatform ) then
        ExtractStrings( [ ';' ], [ ], 'System.Mac;Macapi;Posix', Namespaces );

      // Framework
      if FrameworkType = sFrameworkTypeVCL then
        ExtractStrings( [ ';' ], [ ], 'Vcl;Vcl.Imaging;Vcl.Touch;Vcl.Samples;Vcl.Shell', Namespaces )
      else if FrameworkType = sFrameworkTypeFMX then
        ExtractStrings( [ ';' ], [ ], 'FMX', Namespaces )
      else if FrameworkType = sFrameworkTypeFMI then
        ExtractStrings( [ ';' ], [ ], 'FMI', Namespaces ); // FreePascal version used in XE2, XE3 dropped it

      // remove duplicates
      for I := Namespaces.Count - 1 downto 0 do
        if Namespaces.IndexOf( Namespaces[ I ] ) <> I then
          Namespaces.Delete( I );

      if Namespaces.Count > 0 then
      begin
        FoundFileName := FindInSearchPath( ModuleName, SearchPath, BaseDir, Namespaces );
        if ( FoundFileName = '' ) and ( ModuleName <> ModuleFileName ) then
          FoundFileName := FindInSearchPath( ModuleFileName, SearchPath, BaseDir, Namespaces );
      end;
    finally
      Namespaces.Free;
    end;
  end;

  if FoundFileName <> '' then
    ( BorlandIDEServices as IOTAActionServices ).OpenFile( FoundFileName )
  else
  begin
    OrgCallOpenModuleFile( ModuleName, EditorFileName );
  end;
end;
{$ENDIF CPUX64}

procedure TDSUFeaturesConfig.SetReplaceOpenFileAtCursor( const Value: Boolean );
begin
  if Value <> FReplaceOpenFileAtCursor then
  begin
    FReplaceOpenFileAtCursor := Value;
{$IFNDEF CPUX64}
    SwitchHook( 'Replace Open File At Cursor', Value,
      procedure
      begin
        if Value then
          @OrgCallOpenModuleFile := RedirectOrgCall( @OpenModuleFile, @HookedOpenModuleFile )
        else
          RestoreOrgCall( @OpenModuleFile, @OrgCallOpenModuleFile );
      end );
{$ENDIF CPUX64}
  end;
end;

{----------------------------------------------------------------------------------}

var
  TDelphiProjectModuleHandler_GetFormListHook: TFullReplaceHook;
  TDelphiProjectModuleHandler_GetFormList: procedure( Instance: TObject; List: TStrings );

{$IFDEF CPUX64}
  // Looked up when the option is switched on: a static import of a name an update takes away would stop the DLL loading
  TPascalProjectUpdater_GetFormList: procedure( Instance: TObject; List: TStrings );
{$ELSE}

procedure TPascalProjectUpdater_GetFormList( Instance: TObject; List: TStrings );
  external delphicoreide_bpl name
  '@Pasmgr@TPascalProjectUpdater@GetFormList$qqrp' + System_Classes_TStrings;
{$ENDIF CPUX64}

/// <summary>The forms the IDE lists for a project, with those of the group's packages: what the palette's Frames item offers.
/// </summary>
procedure HookedTDelphiProjectModuleHandler_GetFormList( Instance: TObject; List: TStrings );
const
  //IID_Project: TGUID = '{0BB18D53-B8C5-4909-A98A-DFD5D3C64336}';
  IID_ProjectUpdater: TGUID = '{291DE60F-6EB6-4A03-B594-52488D52C5E5}';
var
  Group             : IOTAProjectGroup;
  Prj, InstancePrj  : IInterface;
  PrjObj            : TObject;
begin
  SuspendFullReplaceHook( TDelphiProjectModuleHandler_GetFormListHook );
  try
    TDelphiProjectModuleHandler_GetFormList( Instance, List );

    Group           := GetActiveProjectGroup;
    if ( Group <> nil ) and Supports( Instance, IID_ProjectUpdater, InstancePrj ) then
    begin
      for var GroupProject in GroupProjects( Group ) do
      begin
        if GroupProject.ProjectType = sPackage then
        begin
          if Supports( GroupProject, IID_ProjectUpdater, Prj ) and ( Prj <> InstancePrj ) then
          begin
            PrjObj  := DelphiInterfaceToObject( Prj );
            if ( PrjObj <> nil ) and InheritsFromClassName( PrjObj, 'TPascalProjectUpdater' ) then // protect against new IDE code
              TPascalProjectUpdater_GetFormList( PrjObj, List );
          end;
        end;
      end;
    end;
  finally
    ResumeFullReplaceHook( @TDelphiProjectModuleHandler_GetFormList, @HookedTDelphiProjectModuleHandler_GetFormList,
      TDelphiProjectModuleHandler_GetFormListHook );
  end;
end;

procedure TDSUFeaturesConfig.SetShowAllFrames( const Value: Boolean );
const
{$IFDEF CPUX64}
  sPackageFormList  = '_ZN6Pasmgr21TPascalProjectUpdater11GetFormListEPN6System7Classes8TStringsE';
  sGetFormList      = '_ZN17Basedelphiproject27TDelphiProjectModuleHandler11GetFormListEPN6System7Classes8TStringsE';
{$ELSE}
  sGetFormList      = '@Basedelphiproject@TDelphiProjectModuleHandler@GetFormList$qqrp' + System_Classes_TStrings;
{$ENDIF CPUX64}
begin
  if Value <> FShowAllFrames then
  begin
    FShowAllFrames  := Value;
    SwitchHook( 'Show all inheritable modules', Value,
      procedure
      begin
        if not Value then
        begin
          RemoveFullReplaceHook( TDelphiProjectModuleHandler_GetFormListHook );
          Exit;
        end;
        if not Assigned( TDelphiProjectModuleHandler_GetFormList ) then
          TDelphiProjectModuleHandler_GetFormList := DbgStrictGetProcAddress( GetModuleHandle( delphicoreide_bpl ), PAnsiChar( sGetFormList ) );
{$IFDEF CPUX64}
        if not Assigned( TPascalProjectUpdater_GetFormList ) then
          TPascalProjectUpdater_GetFormList := DbgStrictGetProcAddress( GetModuleHandle( delphicoreide_bpl ), PAnsiChar( sPackageFormList ) );
        if not Assigned( TPascalProjectUpdater_GetFormList ) then
          raise ENotSupportedException.Create( 'it does not have the function that lists those of a package' );
{$ENDIF CPUX64}
        if not Assigned( TDelphiProjectModuleHandler_GetFormList ) then
          raise ENotSupportedException.Create( 'it does not have the function that lists them' );
        if not InstallFullReplaceHook( @TDelphiProjectModuleHandler_GetFormList, @HookedTDelphiProjectModuleHandler_GetFormList,
          TDelphiProjectModuleHandler_GetFormListHook ) then
          RaiseLastOSError;
      end );
  end;
end;

{----------------------------------------------------------------------------------}

{$IFNDEF CPUX64}
procedure TCustomEditControl_HelpKeyword( Editor: TControl );
  external coreide_bpl name '@Editorcontrol@TCustomEditControl@HelpKeyword$qqrv';

var
  OrgEditorHelpKeyword: procedure( Editor: TControl );

procedure EditorHelpKeyword( Editor: TControl );
var
  DebuggerServices  : IOTADebuggerServices;
begin
  if Supports( BorlandIDEServices, IOTADebuggerServices, DebuggerServices ) and
    ( DebuggerServices.ProcessCount > 0 ) and ( GetKeyState( VK_CONTROL ) and $80 <> 0 ) then
  begin
    if MessageDlg( sDoYouWantToInvokeTheContextHelp, mtConfirmation, [ mbYes, mbNo ], 0 ) <> mrYes then
      Exit;
  end;
  OrgEditorHelpKeyword( Editor );
end;
{$ENDIF CPUX64}

procedure TDSUFeaturesConfig.SetConfirmDlgOnDebugCtrlF1( const Value: Boolean );
begin
  if Value <> FConfirmDlgOnDebugCtrlF1 then
  begin
    FConfirmDlgOnDebugCtrlF1 := Value;

{$IFNDEF CPUX64}
    SwitchHook( 'Show confirmation dialog for Ctrl+F1 while debugging', Value,
      procedure
      begin
        if not Value then
          RestoreOrgCall( @TCustomEditControl_HelpKeyword, @OrgEditorHelpKeyword )
        else if Assigned( OrgEditorHelpKeyword ) then
          RedirectOrg( @TCustomEditControl_HelpKeyword, @EditorHelpKeyword )
        else
          @OrgEditorHelpKeyword := RedirectOrgCall( @TCustomEditControl_HelpKeyword, @EditorHelpKeyword );
      end );
{$ENDIF CPUX64}
  end;
end;

{----------------------------------------------------------------------------------}

procedure TDSUFeaturesConfig.SetDisableAlphaSortClassCompletion( const Value: Boolean );
begin
  if Value <> FDisableAlphaSortClassCompletion then
  begin
    FDisableAlphaSortClassCompletion := Value;
    SwitchHook( 'Disable alpha-sort class completion', Value,
      procedure
      begin
        InstallDisableAlphaSortClassCompletion( Value );
      end );
  end;
end;

{----------------------------------------------------------------------------------}

procedure TDSUFeaturesConfig.SetCleanupDebuggeeAtoms( const Value: Boolean );
begin
  if Value <> FCleanupDebuggeeAtoms then
  begin
    FCleanupDebuggeeAtoms := Value;
    SwitchHook( 'Delete the global atoms a killed program left behind', Value,
      procedure
      begin
        InstallCleanupDebuggeeAtoms( Value );
      end );
  end;
end;

{----------------------------------------------------------------------------------}

procedure TDSUFeaturesConfig.PMGetText( Sender: TObject; Node: PVirtualNode; Column: Integer;
  TextType: TVSTTextType; var CellText: WideString );
type
  PNodeData = ^TNodeData;
  TNodeData = record
    Location: IInterface;
    GraphData: IInterface;
    Used: Boolean;
    OpenIndex, ClosedIndex: Integer;
  end;
var
  P                 : PVirtualNode;
  Data              : PNodeData;
  Obj               : TObject;
begin
  // The captured original handler may be nil (the IDE tree had no OnGetText);
  // calling through a nil method pointer would AV on every paint.
  if Assigned( FOrgPMGetTextEvent ) then
    FOrgPMGetTextEvent( Sender, Node, Column, TextType, CellText );
  if FPrjMgrTree.Selected[ Node ] and ( FPrjMgrTree.GetNodeLevel( Node ) > 1 ) then
  begin
    if FPrjMgrTree.GetNextSelected( FPrjMgrTree.GetFirstSelected ) = nil then // only one node is selected
    begin
      { It must be a file node }
      Data          := FPrjMgrTree.GetNodeData( Node );
      Obj           := Data.Location as TObject;
      if ( Obj = nil ) or FPrjMgrTree.IsEditing or
        not InheritsFromClassName( Obj, 'TStdFileContainer' ) or
        InheritsFromClassName( Obj, 'TStdDirectoryContainer' ) then
        Exit;
      { Do not show the module's project if there is only one project in the project group }
      if ( ( BorlandIDEServices as IOTAModuleServices ).MainProjectGroup <> nil ) and
        ( ( BorlandIDEServices as IOTAModuleServices ).MainProjectGroup.ProjectCount <= 1 ) then
        Exit;

      { Find the project node }
      P             := FPrjMgrTree.NodeParent[ Node ];
      while ( P <> nil ) and ( FPrjMgrTree.GetNodeLevel( P ) > 1 ) do
        P           := FPrjMgrTree.NodeParent[ P ];

      { Append the project's name }
      CellText      := CellText + '  (' + FPrjMgrTree.Text[ P, 0 ] + ')';
    end;
  end;
end;

{$IFNDEF CPUX64}
procedure TDSUFeaturesConfig.FindProjectManagerTree;
begin
  var ManagerForm   := FindForm( 'ProjectManagerForm', '' );
  if ManagerForm = nil then
    Exit;
  var TreeCtrl      := ManagerForm.FindComponent( 'ProjectTree2' );
  if TreeCtrl is not TCustomControl then
    raise ENotSupportedException.Create( 'its Project Manager has no tree of the kind expected' );
  var Handler       := TIDEVirtualTreeHandler.Create( TCustomControl( TreeCtrl ) );
  try
    FOrgPMGetTextEvent := Handler.OnGetText;
  except
    Handler.Free;
    raise;
  end;
  FPrjMgrTree       := Handler;
end;
{$ENDIF}

procedure TDSUFeaturesConfig.SetShowFileProjectInPrjMgr( const Value: Boolean );
begin
  if Value <> FShowFileProjectInPrjMgr then
  begin
    FShowFileProjectInPrjMgr := Value;
{$IFDEF CPUX64}
    // Win64: TIDEVirtualTreeHandler's TreeImport lookups against the 64-bit
    // Idevirtualtrees BPL fail (different C++ name mangling), so any tree-touching
    // operation raises "Not Supported" on the IDE's paint cycle. Keep the setting
    // in XML for round-trip with the 32-bit IDE, but don't install the hook here.
{$ELSE}
    // On by default, so this runs in the constructor: a tree an update changed must cost this option, not the whole page
    SwitchHook( 'Show the project of the selected file in the Project Manager', Value,
      procedure
      begin
        if Value and ( FPrjMgrTree = nil ) then
          FindProjectManagerTree;
        if FPrjMgrTree = nil then
          Exit;
        if Value then
          FPrjMgrTree.OnGetText := PMGetText
        else
          FPrjMgrTree.OnGetText := FOrgPMGetTextEvent;
        FPrjMgrTree.Invalidate;
      end, 'Projects' );
{$ENDIF}
  end;
end;

procedure RemoveRedirects;
begin
  // Each call does nothing when its redirect is not there
  RemoveFullReplaceHook( TDelphiProjectModuleHandler_GetFormListHook );
{$IFNDEF CPUX64}
  RemoveCodeRedirect( TProcess_stopOnFirstAddrHook );
  // Not through EditorDblClickAction: its setter would also un-zoom the editor and rewrite the IDE's zoom mode
  RemoveCodeRedirect( HookDesktopLoadRuntimeDesktop );
  RestoreOrgCall( @OpenModuleFile, @OrgCallOpenModuleFile );
  RestoreOrgCall( @TCustomEditControl_HelpKeyword, @OrgEditorHelpKeyword );
{$ENDIF CPUX64}
  InstallDisableAlphaSortClassCompletion( False );
end;

procedure TDSUFeaturesConfig.SetEditorDblClickAction( Value: TEditorDblClickAction );
begin
  if Value <> FEditorDblClickAction then
  begin
    if Value = ecaNone then
    begin
      UndoEditorZoom;
{$IFNDEF CPUX64}
      RemoveCodeRedirect( HookDesktopLoadRuntimeDesktop );
{$ENDIF CPUX64}
    end;

{$IFNDEF CPUX64}
    if FEditorDblClickAction = ecaNone then
      SwitchHook( cEditorTabOption, True,
        procedure
        begin
          Redirect( @OrgLoadRuntimeDesktop, @DesktopLoadRuntimeDesktop, HookDesktopLoadRuntimeDesktop );
        end );
{$ENDIF CPUX64}

    FEditorDblClickAction := Value;
    UpdateEditorDblClickAction;
  end;
end;

end.

