{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IDEMenuHandler;

/// <summary>
/// Adds the "Find Unit-File" item and its shortcut to the IDE's Search menu, and holds the editor key of an action
/// ( <see cref="TEditorShortCut"/> ), which the Component Selector uses as well.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, Vcl.Menus, Vcl.ActnList, ToolsAPI, IndexedLifetime;

type
  /// <summary>An action's shortcut in the code editor, whose own key handling takes a chord before the main menu or the
  /// action list sees it.  The same key is bound there and runs the same action; a key handled in one place does not reach
  /// the other, so the action runs once.  Free it before the action.</summary>
  TEditorShortCut = class( TObject )
  private
    /// <summary>The action the key runs.  Not owned.</summary>
    FAction: TAction;
    /// <summary>The feature's name, for the IDE's key mapping list and for a fault's message.</summary>
    FFeature: string;
    /// <summary>The binding's unique name.</summary>
    FBindingName: string;
    /// <summary>The key bound; scNone when none.</summary>
    FShortCut: TShortCut;
    /// <summary>The binding's registration with the IDE's keyboard services; nil when none.</summary>
    FBinding: TIndexedLifetime;
    /// <summary>The binding object, to detach it before its registration is released; nil when none.  Not owned:
    /// <c>FBinding</c> and the IDE hold it.</summary>
    FBindingObject: TObject;
    /// <summary>Binds <c>FShortCut</c> in the IDE's keymap.</summary>
    /// <exception cref="ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure RegisterBinding;
    /// <summary>Takes the binding out of the IDE's keymap.</summary>
    procedure UnregisterBinding;
    /// <summary>The IDE dropped the binding: lets go of the registration without asking it anything.</summary>
    procedure BindingDestroyed;
  public
    /// <summary>Makes it with no key bound.</summary>
    /// <param name="AAction">The action to run.</param>
    /// <param name="AFeature">The feature's name as the user knows it.</param>
    /// <param name="ABindingName">The binding's unique name.</param>
    constructor Create( const AAction: TAction; const AFeature, ABindingName: string );
    /// <summary>Takes the key out of the editor.</summary>
    destructor Destroy; override;
    /// <summary>Binds another key in place of the present one.  Nothing is asked of the IDE when it is bound already: the IDE
    /// rebuilds its keymap for a binding.</summary>
    /// <param name="AShortCut">The key; scNone for none.</param>
    /// <exception cref="ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure Bind( const AShortCut: TShortCut );
  end;

  /// <summary>
  /// Owns the actions and menu items that this plug-in injects into the IDE. The class is
  /// instantiated once per session by InitPlugin and tears the additions back down on
  /// shutdown so that re-opening the package leaves no stale entries.
  /// </summary>
  TIDEMenuHandler = class( TObject )
  private
    /// <summary>A <c>TInjectedMenuItem</c> per menu item the handler added (frees them on destroy).</summary>
    FMenuItems: TObjectList;
    /// <summary>List of TAction instances created by the handler (frees them on destroy).</summary>
    FActionItems: TObjectList;

    /// <summary>Action that opens the DDevExtensions File Selector dialog.</summary>
    FActionFileSelector: TAction;
    /// <summary>The File Selector action's key in the code editor.</summary>
    FFileSelectorKey: TEditorShortCut;

  protected
    /// <summary>
    /// Creates an IDE action plus a hosting menu item, registers them with INTAServices and inserts the menu item after
    /// ABaseItemName, or at the end of AMainMenuName when the IDE has no such item.  When neither is there, or the IDE
    /// refuses, a note in the Messages view says the item is missing.
    /// </summary>
    /// <param name="AMainMenuName">Top-level menu to fall back to.</param>
    /// <param name="ABaseItemName">The item to insert after.</param>
    /// <param name="AItemName">Component name to assign to the new menu item.</param>
    /// <param name="ACaption">Menu item caption.</param>
    /// <param name="AExecute">OnExecute handler for the action.</param>
    /// <param name="AShortCut">Initial keyboard shortcut, or scNone.</param>
    /// <returns>The newly created TAction.</returns>
    function AddMenuAction( const AMainMenuName, ABaseItemName, AItemName, ACaption: string; AExecute: TNotifyEvent;
      AShortCut: TShortCut ): TAction;

    /// <summary>Shared OnUpdate handler that adjusts visibility/enabled state of injected actions.</summary>
    /// <param name="Sender">The action being updated.</param>
    procedure ActionUpdate( Sender: TObject );

    /// <summary>OnExecute handler for the File Selector action; opens TFormFileSelector.</summary>
    /// <param name="Sender">The action being executed.</param>
    procedure FileSelectorItemClick( Sender: TObject );
  public
    /// <summary>Creates the handler and injects every menu item/action it manages.</summary>
    constructor Create;
    /// <summary>Takes the added items out of the IDE's menu and frees them and their actions.</summary>
    destructor Destroy; override;

    /// <summary>
    /// Updates the global hot-key associated with the File Selector action. Safe to call before
    /// the handler exists (the value is cached for the next Create).
    /// </summary>
    /// <param name="Value">The new TShortCut to assign, or scNone to clear it.</param>
    class procedure SetFindUseUnitHotKey( Value: TShortCut );
  end;

/// <summary>
/// Plug-in entry point. Creates the global TIDEMenuHandler instance on load and frees it on
/// unload.
/// </summary>
/// <param name="Unload">False during plug-in initialisation, True during plug-in shutdown.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  ToolsAPIHelpers, AppConsts, FrmFileSelector, MenuGroups, KeyFaultGuard;

type
  /// <summary>The keymap entry of a <c>TEditorShortCut</c>.</summary>
  TActionKeyBinding = class( TNotifierObject, IOTAKeyboardBinding )
  private
    /// <summary>The shortcut it stands for; nil once detached.</summary>
    FOwner: TEditorShortCut;
    /// <summary>The names, which the IDE may ask for after the owner has gone.</summary>
    FFeature, FBindingName: string;
    /// <summary>The key handler: runs the action.</summary>
    /// <param name="Context">The key context.</param>
    /// <param name="KeyCode">The shortcut pressed.</param>
    /// <param name="BindingResult">Handled when the action ran, else unhandled.</param>
    procedure ActionKey( const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult );
  public
    /// <summary>Creates the binding.</summary>
    /// <param name="AOwner">The shortcut it stands for.</param>
    constructor Create( const AOwner: TEditorShortCut );
    /// <summary>Stops calling the owner, before the registration is released.</summary>
    procedure Detach;
    /// <summary>A partial binding: it adds a key to the IDE's keymap.</summary>
    /// <returns><c>btPartial</c>.</returns>
    function GetBindingType: TBindingType;
    /// <summary>The name shown in the IDE's key mapping list.</summary>
    /// <returns>The display name.</returns>
    function GetDisplayName: string;
    /// <summary>The binding's unique name.</summary>
    /// <returns>The name.</returns>
    function GetName: string;
    /// <summary>Binds the owner's key.</summary>
    /// <param name="BindingServices">The IDE's binding services.</param>
    procedure BindKeyboard( const BindingServices: IOTAKeyBindingServices );
    /// <summary>The IDE dropped the binding: tells the owner, which lets go of the registration.</summary>
    procedure Destroyed;
  end;

var
  GlobalIDEMenuHandler: TIDEMenuHandler;
  GlobalFindUseUnitHotKey: TShortCut = scNone;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    GlobalIDEMenuHandler := TIDEMenuHandler.Create;
  end
  else
  begin
    FreeAndNil( GlobalIDEMenuHandler );
  end;
end;

procedure SetActionShortCut( Action: TAction; Value: TShortCut );
begin
  if Action <> nil then
  begin
    Action.ShortCut := Value;
  end;
end;

class procedure TIDEMenuHandler.SetFindUseUnitHotKey( Value: TShortCut );
begin
  GlobalFindUseUnitHotKey := Value;
  if GlobalIDEMenuHandler <> nil then
  begin
    SetActionShortCut( GlobalIDEMenuHandler.FActionFileSelector, GlobalFindUseUnitHotKey );
    if GlobalIDEMenuHandler.FFileSelectorKey <> nil then
      GlobalIDEMenuHandler.FFileSelectorKey.Bind( GlobalFindUseUnitHotKey );
  end;
end;

{ TActionKeyBinding }

constructor TActionKeyBinding.Create( const AOwner: TEditorShortCut );
begin
  inherited Create;
  FOwner            := AOwner;
  FFeature          := AOwner.FFeature;
  FBindingName      := AOwner.FBindingName;
end;

procedure TActionKeyBinding.Detach;
begin
  FOwner            := nil;
end;

procedure TActionKeyBinding.BindKeyboard( const BindingServices: IOTAKeyBindingServices );
begin
  if FOwner <> nil then
    BindingServices.AddKeyBinding( [ FOwner.FShortCut ], ActionKey, nil );
end;

procedure TActionKeyBinding.ActionKey( const Context: IOTAKeyContext; KeyCode: TShortCut;
  var BindingResult: TKeyBindingResult );
begin
  BindingResult     := krUnhandled;
  // The IDE also calls for the key with further modifiers held, which the action's shortcut is not
  if ( FOwner = nil ) or ( KeyCode <> FOwner.FShortCut ) then
    Exit;
  // Handled only when the action ran: a disabled one leaves the chord to any other binding that has it.  Execute runs
  // OnUpdate first and the handler only when enabled, as the menu does.
  var Action        := FOwner.FAction;
  if KeyFaults.Run( FFeature,
    function: Boolean
    begin
      Result        := Action.Execute;
    end ) then
    BindingResult   := krHandled;
end;

procedure TActionKeyBinding.Destroyed;
begin
  // Last statement: telling the owner can let go of the last reference to this object
  var Owner         := FOwner;
  FOwner            := nil;
  if Owner <> nil then
    Owner.BindingDestroyed;
end;

function TActionKeyBinding.GetBindingType: TBindingType;
begin
  Result            := btPartial;
end;

function TActionKeyBinding.GetDisplayName: string;
begin
  Result            := 'DDevExtensions ' + FFeature;
end;

function TActionKeyBinding.GetName: string;
begin
  Result            := FBindingName;
end;

{ TEditorShortCut }

constructor TEditorShortCut.Create( const AAction: TAction; const AFeature, ABindingName: string );
begin
  inherited Create;
  FAction           := AAction;
  FFeature          := AFeature;
  FBindingName      := ABindingName;
end;

destructor TEditorShortCut.Destroy;
begin
  try
    UnregisterBinding;
  finally
    inherited Destroy;
  end;
end;

procedure TEditorShortCut.Bind( const AShortCut: TShortCut );
begin
  // Bound again as well when the IDE dropped the binding
  if ( AShortCut = FShortCut ) and ( ( AShortCut = scNone ) or ( FBindingObject <> nil ) ) then
    Exit;
  UnregisterBinding;
  FShortCut         := AShortCut;
  if FShortCut <> scNone then
    RegisterBinding;
end;

procedure TEditorShortCut.RegisterBinding;
var
  KeyboardServices  : IOTAKeyboardServices;
begin
  if not Supports( BorlandIDEServices, IOTAKeyboardServices, KeyboardServices ) then
    raise ENotSupportedException.Create( FFeature + ': the IDE has no keyboard services' );
  var BindingObject := TActionKeyBinding.Create( Self );
  var Binding       : IOTAKeyboardBinding := BindingObject;
  // The service is looked up again when removing, not held from here
  FBinding          := TIndexedLifetime.Create( Binding, KeyboardServices.AddKeyboardBinding( Binding ),
    procedure( const AIndex: Integer )
    var
      Services      : IOTAKeyboardServices;
    begin
      // The Component Selector goes with the IDE's main form, when the services may have gone already, and the binding
      // with them
      if Supports( BorlandIDEServices, IOTAKeyboardServices, Services ) then
        Services.RemoveKeyboardBinding( AIndex );
    end );
  FBindingObject    := BindingObject;
end;

procedure TEditorShortCut.UnregisterBinding;
begin
  if FBindingObject <> nil then
    TActionKeyBinding( FBindingObject ).Detach;
  FBindingObject    := nil;
  TIndexedLifetime.ReleaseAndNil( FBinding );
end;

procedure TEditorShortCut.BindingDestroyed;
begin
  FBindingObject    := nil;
  if FBinding <> nil then
    FBinding.Abandon;
end;

{ TIDEMenuHandler }

constructor TIDEMenuHandler.Create;
begin
  inherited Create;
  FMenuItems        := TObjectList.Create;
  FActionItems      := TObjectList.Create;

{$IFDEF INCLUDE_FILESELECTOR}
  FActionFileSelector := AddMenuAction( 'SearchMenu', 'SearchGotoAddressItem', 'DDevExtFileSelectorItem',
    sMenuItemDDevExtensionsFileSelector, FileSelectorItemClick, GlobalFindUseUnitHotKey );
  FFileSelectorKey  := TEditorShortCut.Create( FActionFileSelector, 'Find Unit', 'DDevExtensions.FindUnit' );
  FFileSelectorKey.Bind( GlobalFindUseUnitHotKey );
{$ENDIF INCLUDE_FILESELECTOR}

  ActionUpdate( nil );
end;

destructor TIDEMenuHandler.Destroy;
begin
  try
    // The editor key first, so no key reaches an action being taken out
    FreeAndNil( FFileSelectorKey );
  finally
    // The items before their actions: an item still in the IDE's menu must not be left without its action
    FMenuItems.Free;
    FActionItems.Free;
    inherited Destroy;
  end;
end;

procedure TIDEMenuHandler.FileSelectorItemClick( Sender: TObject );
begin
{$IFDEF INCLUDE_FILESELECTOR}
  TFormFileSelector.OpenFiles;
{$ENDIF INCLUDE_FILESELECTOR}
end;

procedure TIDEMenuHandler.ActionUpdate( Sender: TObject );
begin

  if Assigned( FActionFileSelector ) then
  begin
    // Runs every idle tick: one GetActiveProject.  With no project open the File Selector still
    // works ( it lists the library path ), so it stays available; it was hidden then.
    var Project     := GetActiveProject;
    FActionFileSelector.Visible := ( Project = nil ) or IsDelphiPersonality( Project ) or
      IsDelphiNetPersonality( Project );
    FActionFileSelector.Enabled := FActionFileSelector.Visible;
  end;

  // ( The Project > "Set active build configuration" item that used to be created here had no OnExecute -
  // its body was commented out years ago - yet showed enabled, and finding the Project menu cost a scan of
  // the IDE main form's components on every idle tick.  It is no longer created. )
end;

function TIDEMenuHandler.AddMenuAction( const AMainMenuName, ABaseItemName, AItemName, ACaption: string;
  AExecute: TNotifyEvent; AShortCut: TShortCut ): TAction;
begin
  Result            := TAction.Create( nil );
  FActionItems.Add( Result );
  Result.Name       := 'Action' + AItemName;
  Result.Caption    := ACaption;
  SetActionShortCut( Result, AShortCut );
  Result.OnExecute  := AExecute;
  Result.OnUpdate   := ActionUpdate;

  var oMenuItem     := TMenuItem.Create( nil );
  FMenuItems.Add( TInjectedMenuItem.Create( oMenuItem ) );
  oMenuItem.Name    := AItemName;
  oMenuItem.Action  := Result;
  oMenuItem.ShortCut := AShortCut;

  // A missing menu must reach the user, not silently leave the feature without its item, and must not abort the whole
  // plug-in by escaping the constructor
  try
    var intfServices := BorlandIDEServices as INTAServices;
    if FindMenuItem( ABaseItemName ) <> nil then
      intfServices.AddActionMenu( ABaseItemName, Result, oMenuItem, True, False )
    else if FindMenuItem( AMainMenuName ) <> nil then
      intfServices.AddActionMenu( AMainMenuName, Result, oMenuItem, True, True )
    else
      NoteInMessages( Format( 'DDevExtensions: the IDE''s menu was not found ( neither %s nor %s ), so "%s" is not in it.',
        [ ABaseItemName, AMainMenuName, ACaption ] ) );
  except
    on E: Exception do
      NoteInMessages( Format( 'DDevExtensions: "%s" could not be added to the IDE''s menu: %s: %s',
        [ ACaption, E.ClassName, E.Message ] ) );
  end;
end;

end.

