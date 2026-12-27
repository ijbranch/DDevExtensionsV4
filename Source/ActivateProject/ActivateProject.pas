{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Activate Project add-in, by Jeremy North ( JED *}
{* Software ).  Written anew for Plus Pack ( PP.AddIn.ActivateProject,        *}
{* PP.NTAAddInOptions.ActivateProject ), a later project, and moved here in   *}
{* 4.6.4; no code of XE Plus Pack's is used.                                  *}
{*                                                                            *}
{******************************************************************************}

unit ActivateProject;

/// <summary>
/// Activate Project: a Project > Activate Project menu ( before Project Options ) with Activate Project ( a list of
/// the group's projects ), Switch Project forwards and backwards ( an Alt+Tab-style popup ), Create Preview from
/// Clipboard ( the picture a project's button shows ) and the Projects options page.  Its four shortcuts are set on
/// the Key Bindings page and are the menu actions' own shortcuts ( as Plus Pack had them ), so they work wherever the
/// IDE's main menu sees keys; an editor key binding for the same keys runs the same actions from the code editor, whose
/// key handling would otherwise swallow the chord before the menu sees it.  Switch Project has Ctrl+Alt+Shift+D and Ctrl+Alt+Shift+B,
/// the other two none ( plan section 3, Shortcut clashes ).  The menu, its actions and the popup are taken out when
/// the feature is destroyed at wizard shutdown.  The Projects page it registers also holds the
/// options of Switch Project for File and of Show project for active file, which stay stored where they were.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Menus, Vcl.ActnList,
  TreePages, PluginConfig, IndexedLifetime, ActivateProjectCore, ActivateProjectViews;

type
  /// <summary>The Activate Project feature: its settings, its menu with the shortcuts, and its popup.</summary>
  TActivateProjectConfig = class( TPluginConfig )
  private
    /// <summary>The settings the published properties read and write; made in <see cref="Init"/>, before the
    /// stored values are loaded into them.</summary>
    FSettings: TActivateProjectSettings;
    /// <summary>The Project > Activate Project submenu, owning its items and their actions; nil until made.</summary>
    FRootItem: TMenuItem;
    /// <summary>One action per command; owned by their menu items.</summary>
    FActions: array[ TActivateProjectCommand ] of TAction;
    /// <summary>The Switch Project popup, made on first use; freed by the destructor.</summary>
    FSwitchForm: TSwitchProjectForm;
    /// <summary>The editor key binding's registration with the IDE's keyboard services; nil when none.</summary>
    FBinding: TIndexedLifetime;
    /// <summary>The binding object, to detach it before its registration is released; nil when none.  Not owned:
    /// <c>FBinding</c> and the IDE hold it.</summary>
    FBindingObject: TObject;
    /// <summary>Getter for <see cref="IconSize"/>.</summary>
    /// <returns>The picture size.</returns>
    function GetIconSize: Integer;
    /// <summary>Setter for <see cref="IconSize"/>; snaps to an offered size.</summary>
    /// <param name="AValue">The size in pixels.</param>
    procedure SetIconSize( const AValue: Integer );
    /// <summary>Getter for <see cref="ButtonsPerRow"/>.</summary>
    /// <returns>The buttons per row.</returns>
    function GetButtonsPerRow: Integer;
    /// <summary>Setter for <see cref="ButtonsPerRow"/>; keeps it in range.</summary>
    /// <param name="AValue">The number asked for.</param>
    procedure SetButtonsPerRow( const AValue: Integer );
    /// <summary>Getter for the four shortcut properties.</summary>
    /// <param name="AIndex">The command's ordinal.</param>
    /// <returns>Its shortcut; 0 for none.</returns>
    function GetShortCutAt( AIndex: Integer ): TShortCut;
    /// <summary>Setter for the four shortcut properties.</summary>
    /// <param name="AIndex">The command's ordinal.</param>
    /// <param name="AValue">The shortcut; 0 for none.</param>
    procedure SetShortCutAt( AIndex: Integer; AValue: TShortCut );
    /// <summary>Makes the Project > Activate Project submenu, before Project Options.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE's main menu has no Project menu.</exception>
    procedure InstallMenu;
    /// <summary>Makes one menu item with its action, last on the Activate Project menu.</summary>
    /// <param name="ACaption">The item's caption.</param>
    /// <param name="AHandler">Runs the command.</param>
    /// <param name="AUpdate">Enables it; nil for always.</param>
    /// <returns>The action.</returns>
    function AddItem( const ACaption: string; const AHandler, AUpdate: TNotifyEvent ): TAction;
    /// <summary>Closes the Switch Project popup, when it is open, before another command shows a dialog.</summary>
    procedure CancelSwitch;
    /// <summary>Registers the editor key binding for the commands that have a shortcut.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure RegisterBinding;
    /// <summary>Detaches the binding object and releases its registration, if any.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the binding; it is let go of all
    /// the same.</exception>
    procedure UnregisterBinding;
    /// <summary>The IDE dropped the key binding itself: lets go of the registration without removing it again.
    /// </summary>
    procedure BindingDestroyed;
    /// <summary>Runs a command's action as its menu item would: its OnUpdate first, then only when enabled.</summary>
    /// <param name="ACommand">The command.</param>
    /// <returns>True when the action ran.</returns>
    function ExecuteCommand( const ACommand: TActivateProjectCommand ): Boolean;
    /// <summary>Shows the Activate Project list and makes the project chosen active.</summary>
    /// <param name="Sender">The action.</param>
    procedure ActivateExecute( Sender: TObject );
    /// <summary>Opens or steps the Switch Project popup forwards.</summary>
    /// <param name="Sender">The action.</param>
    procedure SwitchNextExecute( Sender: TObject );
    /// <summary>Opens or steps the Switch Project popup backwards.</summary>
    /// <param name="Sender">The action.</param>
    procedure SwitchPriorExecute( Sender: TObject );
    /// <summary>Saves the clipboard's picture as the active project's preview, after asking.</summary>
    /// <param name="Sender">The action.</param>
    procedure CreatePreviewExecute( Sender: TObject );
    /// <summary>Opens the Projects options page.</summary>
    /// <param name="Sender">The action.</param>
    procedure OptionsExecute( Sender: TObject );
    /// <summary>Enables the project commands only with two or more projects in the group.</summary>
    /// <param name="Sender">The action.</param>
    procedure ProjectsUpdate( Sender: TObject );
    /// <summary>Enables Create preview only with a picture on the clipboard and an active project.</summary>
    /// <param name="Sender">The action.</param>
    procedure CreatePreviewUpdate( Sender: TObject );
    /// <summary>Opens or steps the popup.</summary>
    /// <param name="AForward">Forwards ( Switch next ) or backwards ( Switch prior ).</param>
    /// <param name="AShortCut">The command's shortcut, whose held modifiers choose when let go of; 0 from the menu.
    /// </param>
    procedure Switch( const AForward: Boolean; const AShortCut: TShortCut );
  protected
    /// <summary>Makes the settings with their defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>Returns the Projects options page.</summary>
    /// <returns>The page, editing this feature and the two moved options.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Forgets the menu, and the actions that go with it, when the IDE freed it itself.</summary>
    /// <param name="AComponent">The component being removed.</param>
    /// <param name="Operation">Whether it is being removed or inserted.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates the feature: loads its settings and makes its menu with the shortcuts and their editor binding.
    /// </summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no Project menu or no keyboard services.
    /// </exception>
    constructor Create;
    /// <summary>Takes out the popup, the editor key binding and the menu with its actions ( and so their shortcuts ),
    /// then frees the settings.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the key binding; the rest is taken
    /// out and the feature freed all the same.</exception>
    destructor Destroy; override;
    /// <summary>Sets each menu action's shortcut from the settings and binds the same keys in the code editor again: a
    /// changed shortcut takes effect at once.  A shortcut that would run while typing ( no Ctrl or Alt, not a function
    /// key ) is not set.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the old binding.</exception>
    procedure ApplySettings;
    /// <summary>The settings, for the Projects and Key Bindings pages.</summary>
    property Settings: TActivateProjectSettings read FSettings;
  published
    /// <summary>The size of the pictures on the Switch Project popup, one of <c>cIconSizes</c>.</summary>
    property IconSize: Integer read GetIconSize write SetIconSize;
    /// <summary>The most buttons on one row of the Switch Project popup.</summary>
    property ButtonsPerRow: Integer read GetButtonsPerRow write SetButtonsPerRow;
    /// <summary>Activate Project's shortcut; 0 for none ( the default ).  Edited on the Key Bindings page.</summary>
    property ActivateShortCut: TShortCut index Ord( apcActivate ) read GetShortCutAt write SetShortCutAt;
    /// <summary>Switch Project's shortcut ( default Ctrl+Alt+Shift+D ).  Edited on the Key Bindings page.</summary>
    property SwitchNextShortCut: TShortCut index Ord( apcSwitchNext ) read GetShortCutAt write SetShortCutAt;
    /// <summary>Switch Project ( backwards )'s shortcut ( default Ctrl+Alt+Shift+B ).  Edited on the Key Bindings
    /// page.</summary>
    property SwitchPriorShortCut: TShortCut index Ord( apcSwitchPrior ) read GetShortCutAt write SetShortCutAt;
    /// <summary>Create preview from clipboard's shortcut; 0 for none ( the default ).  Edited on the Key Bindings
    /// page.</summary>
    property CreatePreviewShortCut: TShortCut index Ord( apcCreatePreview ) read GetShortCutAt write SetShortCutAt;
  end;

/// <summary>Starts or stops Activate Project by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no Project menu or no keyboard services.
/// </exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the key binding at shutdown.
/// </exception>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>The feature while it is started; nil when it is not ( switched off by <c>DisabledFeatures</c>, or
  /// before load and after shutdown ).  The Key Bindings page edits its shortcuts through it.</summary>
  ActivateProjectConfig: TActivateProjectConfig;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.UITypes,
  Vcl.Dialogs, Vcl.Graphics, Vcl.Clipbrd, Vcl.Themes, Vcl.Imaging.pngimage,
  ToolsAPI,
  Main, ToolsAPIHelpers, DDevExtOptionsPages, ProjectActivation, FrmeOptionPageProjects, AtomicFileReplace,
  ShortCutUses, IDEDialogs, KeyFaultGuard;

const
  /// <summary>The Project menu item the Activate Project menu goes before ( XE Plus Pack's place ); declared in
  /// <c>bds.exe</c>, checked in both IDEs' <c>bds.exe</c> on 2026-12-14.</summary>
  cProjectOptionsItemName = 'ProjectOptionsItem';
  /// <summary>The IDE's Project menu, where the Activate Project menu goes last when its usual neighbour is missing.
  /// </summary>
  cProjectMenuName  = 'ProjectMenu';
  /// <summary>The caption of the options page this feature registers.</summary>
  cProjectsPageCaption = 'Projects';

type
  /// <summary>Activate Project's editor key binding: the code editor's own key handling takes a chord such as
  /// Ctrl+Alt+Shift+D before the main menu sees it, so the menu shortcuts alone do nothing there ( live test of 4.6.4 ).
  /// It binds the same keys and runs the same actions.</summary>
  TActivateProjectBinding = class( TNotifierObject, IOTAKeyboardBinding )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TActivateProjectConfig;
    /// <summary>The key handler: runs the action of the command whose shortcut was pressed.</summary>
    /// <param name="Context">The key context.</param>
    /// <param name="KeyCode">The shortcut pressed.</param>
    /// <param name="BindingResult">Handled when a command has the key and its action ran, else unhandled.</param>
    procedure CommandKey( const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult );
  public
    /// <summary>Creates the binding for the feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TActivateProjectConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
    procedure Detach;
    /// <summary>A partial binding: it adds keys to the IDE's keymap.</summary>
    /// <returns><c>btPartial</c>.</returns>
    function GetBindingType: TBindingType;
    /// <summary>The name shown in the IDE's key mapping list.</summary>
    /// <returns>The display name.</returns>
    function GetDisplayName: string;
    /// <summary>The binding's unique name.</summary>
    /// <returns>The name.</returns>
    function GetName: string;
    /// <summary>Binds each command's shortcut that can be bound.</summary>
    /// <param name="BindingServices">The IDE's binding services.</param>
    procedure BindKeyboard( const BindingServices: IOTAKeyBindingServices );
    /// <summary>The IDE dropped the binding: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
  end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    ActivateProjectConfig := TActivateProjectConfig.Create;
    RegisterShortCutSource( cActivateProjectShortCuts,
      function: TArray<TShortCutUse>
      begin
        Result      := [];
        for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
          Result    := Result + [ TShortCutUse.Make( cActivateProjectShortCuts, cCommandNames[ Command ],
            ActivateProjectConfig.Settings.ShortCuts[ Command ] ) ];
      end );
  end
  else
  begin
    UnregisterShortCutSource( cActivateProjectShortCuts );
    FreeAndNil( ActivateProjectConfig );
  end;
end;

/// <summary>The style the IDE paints in, or nil when its theming is off.</summary>
/// <returns>The IDE's style services.</returns>
function IDEStyle: TCustomStyleServices;
var
  Theming           : IOTAIDEThemingServices;
begin
  Result            := nil;
  if Supports( BorlandIDEServices, IOTAIDEThemingServices, Theming ) and Theming.IDEThemingEnabled then
    Result          := Theming.StyleServices;
end;

/// <summary>Saves a preview: to a file beside the target first, then over it, so a failed write ( a full disk, a
/// dropped share ) never leaves an empty picture in place of the old one.  A refusal is reported in Activate
/// Project's own words and nothing is changed.</summary>
/// <param name="APng">The picture.</param>
/// <param name="ATarget">The file to save it as.</param>
procedure SavePreview( const APng: TPngImage; const ATarget: string );
begin
  var TempFile      := TempFileNameFor( ATarget );
  try
    try
      APng.SaveToFile( TempFile );
      ReplaceFileAtomically( TempFile, ATarget );
    except
      // Whatever failed, the half-written temporary file goes; the failure itself is raised again
      Winapi.Windows.DeleteFile( PChar( TempFile ) );
      raise;
    end;
  except
    // The project's folder: read-only, full, locked or gone.  Anything else is a defect and reaches the IDE
    on E: EStreamError do
      MessageDlg( Format( 'Activate Project could not save %s: %s', [ ATarget, E.Message ] ), mtError, [ mbOK ], 0 );
    on E: EOSError do
      MessageDlg( Format( 'Activate Project could not save %s: %s', [ ATarget, E.Message ] ), mtError, [ mbOK ], 0 );
    on E: EInOutError do
      MessageDlg( Format( 'Activate Project could not save %s: %s', [ ATarget, E.Message ] ), mtError, [ mbOK ], 0 );
  end;
end;

{ TActivateProjectBinding }

constructor TActivateProjectBinding.Create( const AOwner: TActivateProjectConfig );
begin
  inherited Create;
  FOwner            := AOwner;
end;

procedure TActivateProjectBinding.Detach;
begin
  FOwner            := nil;
end;

procedure TActivateProjectBinding.BindKeyboard( const BindingServices: IOTAKeyBindingServices );
begin
  if FOwner = nil then
    Exit;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
  begin
    var Key         := FOwner.Settings.BindableShortCut( Command );
    if Key <> scNone then
      BindingServices.AddKeyBinding( [ Key ], CommandKey, nil );
  end;
end;

procedure TActivateProjectBinding.CommandKey( const Context: IOTAKeyContext; KeyCode: TShortCut;
  var BindingResult: TKeyBindingResult );
begin
  BindingResult     := krUnhandled;
  if FOwner = nil then
    Exit;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
    if ( FOwner.Settings.BindableShortCut( Command ) <> scNone )
      and ( FOwner.Settings.BindableShortCut( Command ) = KeyCode ) then
    begin
      // Handled only when the action ran: a disabled one leaves the chord to any other binding that has it
      var Chosen    := Command;
      if KeyFaults.Run( 'Activate Project',
        function: Boolean
        begin
          Result    := FOwner.ExecuteCommand( Chosen );
        end ) then
        BindingResult := krHandled;
      Exit;
    end;
end;

procedure TActivateProjectBinding.Destroyed;
begin
  // Last statement: telling the feature can let go of the last reference to this object
  var Owner         := FOwner;
  FOwner            := nil;
  if Owner <> nil then
    Owner.BindingDestroyed;
end;

function TActivateProjectBinding.GetBindingType: TBindingType;
begin
  Result            := btPartial;
end;

function TActivateProjectBinding.GetDisplayName: string;
begin
  Result            := 'DDevExtensions Activate Project';
end;

function TActivateProjectBinding.GetName: string;
begin
  Result            := 'DDevExtensions.ActivateProject';
end;

{ TActivateProjectConfig }

constructor TActivateProjectConfig.Create;
begin
  inherited Create( AppDataDirectory + '\ActivateProject.xml', 'ActivateProject' );
  // A raise here runs the destructor, which takes out whatever was made
  InstallMenu;
  ApplySettings;
end;

destructor TActivateProjectConfig.Destroy;
begin
  try
    try
      try
        // The popup first: its choice callback goes with it
        FreeAndNil( FSwitchForm );
      finally
        // Then the editor binding, so no key reaches an action being taken out
        UnregisterBinding;
      end;
    finally
      for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
        FActions[ Command ] := nil;
      // Frees its items and their actions, and with them the shortcuts: the main menu no longer finds them
      FreeAndNil( FRootItem );
    end;
  finally
    try
      FreeAndNil( FSettings );
    finally
      inherited Destroy;
    end;
  end;
end;

procedure TActivateProjectConfig.Init;
begin
  inherited Init;
  if FSettings = nil then
    FSettings       := TActivateProjectSettings.Create
  else
    FSettings.SetDefaults;
end;

procedure TActivateProjectConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if ( Operation = opRemove ) and ( AComponent = FRootItem ) then
  begin
    FRootItem       := nil;
    // The actions go with their menu items
    for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
      FActions[ Command ] := nil;
  end;
end;

function TActivateProjectConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( cProjectsPageCaption, TFrameOptionPageProjects, Self );
end;

function TActivateProjectConfig.GetIconSize: Integer;
begin
  Result            := FSettings.IconSize;
end;

procedure TActivateProjectConfig.SetIconSize( const AValue: Integer );
begin
  FSettings.IconSize := AValue;
end;

function TActivateProjectConfig.GetButtonsPerRow: Integer;
begin
  Result            := FSettings.ButtonsPerRow;
end;

procedure TActivateProjectConfig.SetButtonsPerRow( const AValue: Integer );
begin
  FSettings.ButtonsPerRow := AValue;
end;

function TActivateProjectConfig.GetShortCutAt( AIndex: Integer ): TShortCut;
begin
  Result            := FSettings.ShortCuts[ TActivateProjectCommand( AIndex ) ];
end;

procedure TActivateProjectConfig.SetShortCutAt( AIndex: Integer; AValue: TShortCut );
begin
  FSettings.ShortCuts[ TActivateProjectCommand( AIndex ) ] := AValue;
end;

function TActivateProjectConfig.AddItem( const ACaption: string; const AHandler, AUpdate: TNotifyEvent ): TAction;
begin
  var Item          := TMenuItem.Create( FRootItem );
  Result            := TAction.Create( Item );
  Result.Caption    := ACaption;
  Result.OnExecute  := AHandler;
  Result.OnUpdate   := AUpdate;
  Item.Action       := Result;
  FRootItem.Add( Item );
end;

procedure TActivateProjectConfig.InstallMenu;
begin
  var ProjectMenu   := FindMenuItem( cProjectMenuName );
  if ProjectMenu = nil then
    raise ENotSupportedException.Create( 'Activate Project cannot find the IDE''s Project menu' );
  FRootItem         := TMenuItem.Create( nil );
  FRootItem.FreeNotification( Self );
  FRootItem.Caption := 'Activate Project';
  FActions[ apcActivate ] := AddItem( cCommandNames[ apcActivate ] + '...', ActivateExecute, ProjectsUpdate );
  FActions[ apcSwitchNext ] := AddItem( cCommandNames[ apcSwitchNext ] + '...', SwitchNextExecute, ProjectsUpdate );
  FActions[ apcSwitchPrior ] := AddItem( 'Switch Project (Backwards)...', SwitchPriorExecute, ProjectsUpdate );
  FRootItem.Add( NewLine );
  FActions[ apcCreatePreview ] := AddItem( 'Create Preview from Clipboard...', CreatePreviewExecute,
    CreatePreviewUpdate );
  FRootItem.Add( NewLine );
  AddItem( 'Projects Options...', OptionsExecute, nil );
  // Before Project Options when it is there; its parent is the Project menu, whose index it holds
  var Before        := FindMenuItem( cProjectOptionsItemName );
  if ( Before <> nil ) and ( Before.Parent = ProjectMenu ) then
    ProjectMenu.Insert( Before.MenuIndex, FRootItem )
  else
    ProjectMenu.Add( FRootItem );
end;

procedure TActivateProjectConfig.ApplySettings;
begin
  // The action's shortcut is its menu item's: the IDE's main menu runs it from any window it sees keys for
  var AnyKey        := False;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
  begin
    if FActions[ Command ] <> nil then
      FActions[ Command ].ShortCut := FSettings.BindableShortCut( Command );
    AnyKey          := AnyKey or ( FSettings.BindableShortCut( Command ) <> scNone );
  end;
  // The code editor swallows such chords before the menu: the same keys bound there too
  UnregisterBinding;
  if AnyKey then
    RegisterBinding;
end;

procedure TActivateProjectConfig.RegisterBinding;
var
  KeyboardServices  : IOTAKeyboardServices;
begin
  if not Supports( BorlandIDEServices, IOTAKeyboardServices, KeyboardServices ) then
    raise ENotSupportedException.Create( 'Activate Project: the IDE has no keyboard services' );
  var BindingObject := TActivateProjectBinding.Create( Self );
  var Binding       : IOTAKeyboardBinding := BindingObject;
  // The service is looked up again when removing, not held from here
  FBinding          := TIndexedLifetime.Create( Binding, KeyboardServices.AddKeyboardBinding( Binding ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAKeyboardServices ).RemoveKeyboardBinding( AIndex );
    end );
  FBindingObject    := BindingObject;
end;

procedure TActivateProjectConfig.UnregisterBinding;
begin
  if FBindingObject <> nil then
    TActivateProjectBinding( FBindingObject ).Detach;
  FBindingObject    := nil;
  TIndexedLifetime.ReleaseAndNil( FBinding );
end;

procedure TActivateProjectConfig.BindingDestroyed;
begin
  FBindingObject    := nil;
  if FBinding <> nil then
    FBinding.Abandon;
end;

function TActivateProjectConfig.ExecuteCommand( const ACommand: TActivateProjectCommand ): Boolean;
begin
  // TCustomAction.Execute runs OnUpdate first and the handler only when enabled, as the menu does
  Result            := ( FActions[ ACommand ] <> nil ) and FActions[ ACommand ].Execute;
end;

procedure TActivateProjectConfig.CancelSwitch;
begin
  if FSwitchForm <> nil then
    FSwitchForm.Cancel;
end;

procedure TActivateProjectConfig.ProjectsUpdate( Sender: TObject );
begin
  var Group         := MainProjectGroup;
  ( Sender as TAction ).Enabled := ( Group <> nil ) and ( Group.ProjectCount > 1 );
end;

procedure TActivateProjectConfig.CreatePreviewUpdate( Sender: TObject );
begin
  var Group         := MainProjectGroup;
  ( Sender as TAction ).Enabled := ( Group <> nil ) and ( Group.ActiveProject <> nil ) and
    Clipboard.HasFormat( CF_BITMAP );
end;

procedure TActivateProjectConfig.ActivateExecute( Sender: TObject );
begin
  CancelSwitch;
  // No project or group reference is held while the list is open: the chosen project is found again by its file name
  var GroupFile     := MainProjectGroupFile;
  if GroupFile = '' then
    Exit;
  var Entries       : TArray<TProjectEntry>;
  var Active        := GroupProjectEntries( Entries );
  var Chosen        : Integer;
  if ExecuteActivateProject( ProjectDisplayName( GroupFile ), Entries, Active, ApplyIDETheme, Chosen ) then
    // The group may have lost the project while the list was open: then nothing changes
    ActivateProjectFile( Entries[ Chosen ].FileName );
end;

procedure TActivateProjectConfig.SwitchNextExecute( Sender: TObject );
begin
  // From the menu no modifier is held, so the popup waits for a click or a key ( HeldModifiers )
  Switch( True, FSettings.BindableShortCut( apcSwitchNext ) );
end;

procedure TActivateProjectConfig.SwitchPriorExecute( Sender: TObject );
begin
  Switch( False, FSettings.BindableShortCut( apcSwitchPrior ) );
end;

procedure TActivateProjectConfig.Switch( const AForward: Boolean; const AShortCut: TShortCut );
begin
  if FSwitchForm = nil then
    FSwitchForm     := TSwitchProjectForm.Create( nil );
  if FSwitchForm.IsOpen then
  begin
    // A second press while it is open steps it ( keys the popup sees step it itself )
    FSwitchForm.Popup( nil, -1, AForward, FSettings, [ ], nil, nil );
    Exit;
  end;
  // First: listing the projects looks for their pictures on disk, and a quick tap's keys are up by the end of it
  var Held          := HeldModifiers( AShortCut );
  var Entries       : TArray<TProjectEntry>;
  var Active        := GroupProjectEntries( Entries );
  if Length( Entries ) = 0 then
    Exit;
  // Only the file names are kept: the chosen project is found again, so one closed while the popup was open is never
  // handed back to the IDE
  var FileNames     : TArray<string>;
  SetLength( FileNames, Length( Entries ) );
  for var I := 0 to High( Entries ) do
    FileNames[ I ]  := Entries[ I ].FileName;
  FSwitchForm.Popup( Entries, Active, AForward, FSettings, Held, IDEStyle,
    procedure( const AIndex: Integer )
    begin
      if ( AIndex >= 0 ) and ( AIndex <= High( FileNames ) ) then
        ActivateProjectFile( FileNames[ AIndex ] );
    end );
end;

procedure TActivateProjectConfig.CreatePreviewExecute( Sender: TObject );
begin
  CancelSwitch;
  // No project reference is held while the preview is shown: only the active project's file name
  var ProjectFile   := ActiveProjectFile;
  if ( ProjectFile = '' ) or not Clipboard.HasFormat( CF_BITMAP ) then
    Exit;
  // A project never saved has no folder: its preview would land in the IDE's current folder
  var ProjectDir    := TPath.GetDirectoryName( ProjectFile );
  if ProjectDir = '' then
  begin
    MessageDlg( Format( 'Save %s first: Activate Project saves the preview beside the project file.',
      [ ProjectDisplayName( ProjectFile ) ] ), mtInformation, [ mbOK ], 0 );
    Exit;
  end;
  var Target        := TPath.Combine( ProjectDir, cPreviewFileName + '.png' );
  var Png           : TPngImage := nil;
  try
    var Bitmap      := TBitmap.Create;
    try
      try
        Bitmap.Assign( Clipboard );
        Png         := MakePreview( Bitmap );
      except
        // Another program holding the clipboard open, or a picture taken off it ( or changed ) since HasFormat
        on E: EClipboardException do
        begin
          MessageDlg( 'Activate Project could not read the clipboard: ' + E.Message, mtError, [ mbOK ], 0 );
          Exit;
        end;
        on E: EInvalidGraphic do
        begin
          MessageDlg( 'Activate Project could not read the clipboard''s picture: ' + E.Message, mtError, [ mbOK ], 0 );
          Exit;
        end;
        // A bitmap larger than GDI will make
        on E: EOutOfResources do
        begin
          MessageDlg( 'Activate Project could not convert the clipboard''s picture: ' + E.Message, mtError, [ mbOK ],
            0 );
          Exit;
        end;
      end;
    finally
      Bitmap.Free;
    end;
    if ExecuteConfirmPreview( Png, ProjectDisplayName( ProjectFile ), Target, ApplyIDETheme ) then
      SavePreview( Png, Target );
  finally
    Png.Free;
  end;
end;

procedure TActivateProjectConfig.OptionsExecute( Sender: TObject );
begin
  CancelSwitch;
  ShowOptionPage( cProjectsPageCaption );
end;

end.
