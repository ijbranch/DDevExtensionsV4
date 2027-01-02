{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Structure View add-in, by Jeremy North         *}
{* ( JED Software ).  Written anew for Plus Pack ( PP.AddIn.StructureView,    *}
{* PP.StructureViewSettings ), a later project, and moved here in 4.4.3; no   *}
{* code of XE Plus Pack's is used.                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Structure View collapse: a shortcut collapses the Structure View's tree ( and, when chosen, gives it the focus on
/// its first node ), and an editor switch can collapse it by itself.  The shortcut is set on the Key Bindings page
/// and has no default ( <c>Ctrl+Alt+Shift+S</c>, XE Plus Pack's, is Refactoring Light's Change Signature ).  An
/// auto-collapse runs at once and is retried after 1000 ms and 500 ms more, only for the source editor, and first
/// resets a structure context still left on the form designer ( <see cref="StructureViewCollapseCore"/> ).  The key
/// binding, the editor-services notifier and the retry timers are taken out when the feature is destroyed at wizard
/// shutdown.
/// </summary>
unit StructureViewCollapse;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes,
  TreePages, PluginConfig, IndexedLifetime, IntervalTimer, StructureViewCollapseCore;

type
  /// <summary>The Structure View collapse feature: its settings, its key binding, its editor-services notifier and its
  /// retry timers.</summary>
  TStructureViewConfig = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Active"/>.</summary>
    FActive: Boolean;
    /// <summary>Backing field for <see cref="MakeActive"/>.</summary>
    FMakeActive: Boolean;
    /// <summary>Backing field for <see cref="AutoCollapse"/>.</summary>
    FAutoCollapse: Boolean;
    /// <summary>Backing field for <see cref="CollapseShortCut"/>.</summary>
    FCollapseShortCut: TShortCut;
    /// <summary>The collapse key binding's registration with the IDE's keyboard services; nil when none.</summary>
    FBinding: TIndexedLifetime;
    /// <summary>The binding object, to detach it before its registration is released; nil when none.  Not owned:
    /// <c>FBinding</c> and the IDE hold it.</summary>
    FBindingObject: TObject;
    /// <summary>The key <c>FBinding</c> binds; <c>scNone</c> while not bound.</summary>
    FBoundShortCut: TShortCut;
    /// <summary>The editor-services notifier's registration; nil when none.</summary>
    FEditorNotifier: TIndexedLifetime;
    /// <summary>The notifier object, to detach it before its registration is released; nil when none.  Not owned.
    /// </summary>
    FEditorNotifierObject: TObject;
    /// <summary>One timer per retry, created stopped; released by the destructor.</summary>
    FRetryTimers: array[ crsFirst..crsSecond ] of IIntervalTimer;
    /// <summary>Where the retries after an auto-collapse stand.</summary>
    FRetry: TCollapseRetry;
    /// <summary>True once an auto-collapse failed ( a member the collapse needs missing, say ): auto-collapse stops trying, so
    /// the failure is reported once, not on every editor switch, until the options are saved again.  The shortcut
    /// still tries, and reports.</summary>
    FTreeUnsupported: Boolean;
    /// <summary>Registers the collapse key binding.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure RegisterBinding;
    /// <summary>Detaches the binding object and releases its registration, if any.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the binding; it is let go of all the same.
    /// </exception>
    procedure UnregisterBinding;
    /// <summary>Registers the editor-services notifier.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no editor services.</exception>
    procedure RegisterEditorNotifier;
    /// <summary>Detaches the notifier object and releases its registration, if any.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the notifier; it is let go of all the same.
    /// </exception>
    procedure UnregisterEditorNotifier;
    /// <summary>Drops any retry due and stops both timers.</summary>
    procedure StopRetries;
    /// <summary>Starts the timer of the retry due, if any.</summary>
    procedure ArmRetry;
    /// <summary>A retry timer's tick: collapses again while the source editor is current, and arms the next retry.
    /// </summary>
    /// <exception cref="System.SysUtils.Exception">The collapse failed ( reported once ).</exception>
    procedure RetryTick;
    /// <summary>An editor view became active: when <see cref="AutoCollapseWanted"/>, resets a structure context left
    /// on the designer, collapses at once and starts the retries.</summary>
    /// <exception cref="System.SysUtils.Exception">Resetting the structure context or collapsing failed, for instance the IDE's
    /// structure tree lacks a member the collapse needs ( reported once: auto-collapse then stops until the options are
    /// saved ).</exception>
    procedure EditorViewActivated;
    /// <summary>The collapse shortcut was pressed: collapses, and gives the tree the focus when
    /// <see cref="MakeActive"/>.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE's structure tree lacks a member the collapse needs.</exception>
    procedure CollapseByShortCut;
    /// <summary>Collapses for an editor switch or a retry, unless the tree has been found unusable.</summary>
    /// <exception cref="System.SysUtils.Exception">The collapse failed, for instance the IDE's structure tree lacks a member it needs
    /// ( the first time only ).</exception>
    procedure AutoCollapseNow;
    /// <summary>Collapses the Structure View's tree.  Does nothing when the Structure View has never been created.
    /// </summary>
    /// <param name="AFocusTree">True to give the tree the focus on its first node first ( the shortcut with
    /// <see cref="MakeActive"/> on ).</param>
    /// <exception cref="System.SysUtils.ENotSupportedException">The Structure View has no tree, or the tree lacks a member the
    /// collapse needs ( a changed IDE ).</exception>
    procedure Collapse( const AFocusTree: Boolean );
    /// <summary>The IDE dropped the key binding itself: lets go of the registration without removing it again.
    /// </summary>
    procedure BindingDestroyed;
    /// <summary>The IDE dropped the editor notifier itself: lets go of the registration without removing it again.
    /// </summary>
    procedure EditorNotifierDestroyed;
  protected
    /// <summary>Sets the defaults: on, no focus after collapse, no auto-collapse, no shortcut.</summary>
    procedure Init; override;
    /// <summary>Returns the options page used to edit this feature's settings.</summary>
    /// <returns>The Structure View options page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Creates the configuration, loads its settings, creates the retry timers and registers what the
    /// settings ask for.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard or editor services.</exception>
    constructor Create;
    /// <summary>Takes out the notifier, the timers and the key binding, then frees the configuration.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration; the rest is taken out and the
    /// configuration freed all the same.</exception>
    destructor Destroy; override;
    /// <summary>Registers the key binding and the editor notifier, or takes them out, to match the settings: the
    /// binding while <see cref="Active"/> with a <see cref="CollapseShortCut"/>, the notifier while
    /// <see cref="Active"/> and <see cref="AutoCollapse"/>.  A new shortcut takes effect at once.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard or editor services.</exception>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the old registrations.</exception>
    procedure ApplySettings;
  published
    /// <summary>True while the feature works: its shortcut and its auto-collapse.</summary>
    property Active: Boolean read FActive write FActive;
    /// <summary>True to give the Structure View the focus, on its first node, when the shortcut collapses it.
    /// </summary>
    property MakeActive: Boolean read FMakeActive write FMakeActive;
    /// <summary>True to collapse the Structure View when the source editor becomes active.</summary>
    property AutoCollapse: Boolean read FAutoCollapse write FAutoCollapse;
    /// <summary>The shortcut that collapses the Structure View; 0 for none ( the default ).  Edited on the Key
    /// Bindings page.</summary>
    property CollapseShortCut: TShortCut read FCollapseShortCut write FCollapseShortCut;
  end;

/// <summary>Starts or stops Structure View collapse by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard or editor services.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration at shutdown.</exception>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>The feature while it is started; nil when it is not ( switched off by <c>DisabledFeatures</c>, or
  /// before load and after shutdown ).  The Key Bindings page edits its shortcut through it.</summary>
  StructureViewConfig: TStructureViewConfig;

implementation

uses
  Winapi.Messages, System.SysUtils, System.Rtti, Vcl.Forms, Vcl.Controls,
  ToolsAPI, StructureViewAPI, DockForm,
  Main, FrmeOptionPageStructureView, ShortCutUses, KeyFaultGuard;

{$IF cDesignerStructureType <> DesignerStructureType}
  {$MESSAGE FATAL 'StructureViewCollapseCore.cDesignerStructureType no longer matches StructureViewAPI'}
{$IFEND}

type
  /// <summary>The collapse key binding: binds the feature's shortcut and calls the feature when it is pressed.
  /// </summary>
  TCollapseBinding = class( TNotifierObject, IOTAKeyboardBinding )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TStructureViewConfig;
    /// <summary>The key handler.</summary>
    /// <param name="Context">The key context.</param>
    /// <param name="KeyCode">The shortcut pressed.</param>
    /// <param name="BindingResult">Set to handled, or unhandled once detached or switched off.</param>
    procedure CollapseKey( const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult );
  public
    /// <summary>Creates the binding for a feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TStructureViewConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
    procedure Detach;
    { IOTAKeyboardBinding }
    /// <summary>A partial binding: it adds one key to the IDE's keymap.</summary>
    /// <returns><c>btPartial</c>.</returns>
    function GetBindingType: TBindingType;
    /// <summary>The name shown in the IDE's key mapping list.</summary>
    /// <returns>The display name.</returns>
    function GetDisplayName: string;
    /// <summary>The binding's unique name.</summary>
    /// <returns>The name.</returns>
    function GetName: string;
    /// <summary>Binds the feature's shortcut, if it has one.</summary>
    /// <param name="BindingServices">The IDE's binding services.</param>
    procedure BindKeyboard( const BindingServices: IOTAKeyBindingServices );
    { IOTANotifier }
    /// <summary>The IDE dropped the binding: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
  end;

  /// <summary>The editor-services notifier: tells the feature when an editor view becomes active.</summary>
  TEditorSwitchNotifier = class( TNotifierObject, INTAEditServicesNotifier )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TStructureViewConfig;
  public
    /// <summary>Creates the notifier for a feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TStructureViewConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
    procedure Detach;
    { IOTANotifier }
    /// <summary>The IDE dropped the notifier: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
    { INTAEditServicesNotifier }
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="Show">True when shown.</param>
    /// <param name="LoadedFromDesktop">True when shown by a desktop load.</param>
    procedure WindowShow( const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean );
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="Operation">Inserted or removed.</param>
    procedure WindowNotification( const EditWindow: INTAEditWindow; Operation: TOperation );
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    procedure WindowActivated( const EditWindow: INTAEditWindow );
    /// <summary>Not used; leaves Handled as it is.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="Command">The command.</param>
    /// <param name="Param">Its parameter.</param>
    /// <param name="Handled">Left as it is.</param>
    procedure WindowCommand( const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean );
    /// <summary>An editor view became active: tells the feature.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="EditView">The view.</param>
    procedure EditorViewActivated( const EditWindow: INTAEditWindow; const EditView: IOTAEditView );
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="EditView">The view.</param>
    procedure EditorViewModified( const EditWindow: INTAEditWindow; const EditView: IOTAEditView );
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="DockForm">The dockable form.</param>
    procedure DockFormVisibleChanged( const EditWindow: INTAEditWindow; DockForm: TDockableForm );
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="DockForm">The dockable form.</param>
    procedure DockFormUpdated( const EditWindow: INTAEditWindow; DockForm: TDockableForm );
    /// <summary>Not used.</summary>
    /// <param name="EditWindow">The edit window.</param>
    /// <param name="DockForm">The dockable form.</param>
    procedure DockFormRefresh( const EditWindow: INTAEditWindow; DockForm: TDockableForm );
  end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    StructureViewConfig := TStructureViewConfig.Create;
    RegisterShortCutSource( cStructureViewShortCuts,
      function: TArray<TShortCutUse>
      begin
        Result      := [];
        if StructureViewConfig.Active then
          Result    := [ TShortCutUse.Make( cStructureViewShortCuts, 'Collapse Structure View',
            StructureViewConfig.CollapseShortCut ) ];
      end );
  end
  else
  begin
    UnregisterShortCutSource( cStructureViewShortCuts );
    FreeAndNil( StructureViewConfig );
  end;
end;

/// <summary>Whether the current module's current editor is its source editor ( not the form designer ).</summary>
/// <returns>False when there is no module or editor, or the IDE has no module services.</returns>
function SourceEditorIsCurrent: Boolean;
var
  ModuleServices    : IOTAModuleServices;
  Module            : IOTAModule;
begin
  Result            := False;
  if not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) then
    Exit;
  Module            := ModuleServices.CurrentModule;
  if Module <> nil then
    Result          := Supports( Module.CurrentEditor, IOTASourceEditor );
end;

/// <summary>Clears the structure context when the Structure View still shows the form designer's structure, so the
/// IDE builds the source's ( XE Plus Pack's <c>TestStructureViewThings</c> ).</summary>
procedure ResetDesignerContext;
var
  StructureView     : IOTAStructureView;
begin
  if Supports( BorlandIDEServices, IOTAStructureView, StructureView )
    and StructureContextNeedsReset( StructureView.GetStructureType ) then
    StructureView.SetStructureContext( nil );
end;

/// <summary>A method of the IDE's structure tree, by name.</summary>
/// <param name="AType">The tree's RTTI type.</param>
/// <param name="AName">The method's name.</param>
/// <returns>The method.</returns>
/// <exception cref="System.SysUtils.ENotSupportedException">The tree has no such method.</exception>
function TreeMethod( const AType: TRttiType; const AName: string ): TRttiMethod;
begin
  Result            := AType.GetMethod( AName );
  if Result = nil then
    raise ENotSupportedException.CreateFmt( 'Structure View collapse: the IDE''s structure tree has no %s method',
      [ AName ] );
end;

/// <summary>A property of the IDE's structure tree, by name.</summary>
/// <param name="AType">The tree's RTTI type.</param>
/// <param name="AName">The property's name.</param>
/// <returns>The property.</returns>
/// <exception cref="System.SysUtils.ENotSupportedException">The tree has no such property.</exception>
function TreeProperty( const AType: TRttiType; const AName: string ): TRttiProperty;
begin
  Result            := AType.GetProperty( AName );
  if Result = nil then
    raise ENotSupportedException.CreateFmt( 'Structure View collapse: the IDE''s structure tree has no %s property',
      [ AName ] );
end;

/// <summary>An indexed property of the IDE's structure tree, by name.</summary>
/// <param name="AType">The tree's RTTI type.</param>
/// <param name="AName">The property's name.</param>
/// <returns>The property.</returns>
/// <exception cref="System.SysUtils.ENotSupportedException">The tree has no such property.</exception>
function TreeIndexedProperty( const AType: TRttiType; const AName: string ): TRttiIndexedProperty;
begin
  Result            := AType.GetIndexedProperty( AName );
  if Result = nil then
    raise ENotSupportedException.CreateFmt( 'Structure View collapse: the IDE''s structure tree has no %s[ ] property',
      [ AName ] );
end;

{ TCollapseBinding }

constructor TCollapseBinding.Create( const AOwner: TStructureViewConfig );
begin
  inherited Create;
  FOwner            := AOwner;
end;

procedure TCollapseBinding.Detach;
begin
  FOwner            := nil;
end;

procedure TCollapseBinding.BindKeyboard( const BindingServices: IOTAKeyBindingServices );
begin
  if FOwner = nil then
    Exit;
  var Key           := BindableCollapseShortCut( FOwner.Active, FOwner.CollapseShortCut );
  if Key <> scNone then
    BindingServices.AddKeyBinding( [ Key ], CollapseKey, nil );
end;

procedure TCollapseBinding.CollapseKey( const Context: IOTAKeyContext; KeyCode: TShortCut;
  var BindingResult: TKeyBindingResult );
begin
  BindingResult     := krUnhandled;
  // The IDE also calls for the key with further modifiers held, which is another shortcut
  if ( FOwner <> nil ) and FOwner.Active and ( KeyCode = FOwner.CollapseShortCut ) and KeyFaults.Run( 'Structure View collapse',
    function: Boolean
    begin
      FOwner.CollapseByShortCut;
      Result        := True;
    end ) then
    BindingResult   := krHandled;
end;

procedure TCollapseBinding.Destroyed;
begin
  // Last statement: telling the feature can let go of the last reference to this object
  var Owner         := FOwner;
  FOwner            := nil;
  if Owner <> nil then
    Owner.BindingDestroyed;
end;

function TCollapseBinding.GetBindingType: TBindingType;
begin
  Result            := btPartial;
end;

function TCollapseBinding.GetDisplayName: string;
begin
  Result            := 'DDevExtensions Collapse Structure View';
end;

function TCollapseBinding.GetName: string;
begin
  Result            := 'DDevExtensions.CollapseStructureView';
end;

{ TEditorSwitchNotifier }

constructor TEditorSwitchNotifier.Create( const AOwner: TStructureViewConfig );
begin
  inherited Create;
  FOwner            := AOwner;
end;

procedure TEditorSwitchNotifier.Detach;
begin
  FOwner            := nil;
end;

procedure TEditorSwitchNotifier.Destroyed;
begin
  // Last statement: telling the feature can let go of the last reference to this object
  var Owner         := FOwner;
  FOwner            := nil;
  if Owner <> nil then
    Owner.EditorNotifierDestroyed;
end;

procedure TEditorSwitchNotifier.EditorViewActivated( const EditWindow: INTAEditWindow; const EditView: IOTAEditView );
begin
  if FOwner <> nil then
    FOwner.EditorViewActivated;
end;

procedure TEditorSwitchNotifier.EditorViewModified( const EditWindow: INTAEditWindow; const EditView: IOTAEditView );
begin
end;

procedure TEditorSwitchNotifier.DockFormRefresh( const EditWindow: INTAEditWindow; DockForm: TDockableForm );
begin
end;

procedure TEditorSwitchNotifier.DockFormUpdated( const EditWindow: INTAEditWindow; DockForm: TDockableForm );
begin
end;

procedure TEditorSwitchNotifier.DockFormVisibleChanged( const EditWindow: INTAEditWindow; DockForm: TDockableForm );
begin
end;

procedure TEditorSwitchNotifier.WindowActivated( const EditWindow: INTAEditWindow );
begin
end;

procedure TEditorSwitchNotifier.WindowCommand( const EditWindow: INTAEditWindow; Command, Param: Integer;
  var Handled: Boolean );
begin
end;

procedure TEditorSwitchNotifier.WindowNotification( const EditWindow: INTAEditWindow; Operation: TOperation );
begin
end;

procedure TEditorSwitchNotifier.WindowShow( const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean );
begin
end;

{ TStructureViewConfig }

constructor TStructureViewConfig.Create;
begin
  inherited Create( AppDataDirectory + '\StructureViewCollapse.xml', 'StructureViewCollapse' );
  for var Stage := Low( FRetryTimers ) to High( FRetryTimers ) do
    FRetryTimers[ Stage ] := TIntervalTimer.Create( RetryInterval( Stage ), RetryTick );
  // A raise here runs the destructor, which takes out whatever was registered
  ApplySettings;
end;

destructor TStructureViewConfig.Destroy;
begin
  try
    try
      // The notifier first, so no editor switch arms a timer that is going
      UnregisterEditorNotifier;
    finally
      try
        StopRetries;
        FRetryTimers[ crsFirst ] := nil;
        FRetryTimers[ crsSecond ] := nil;
      finally
        UnregisterBinding;
      end;
    end;
  finally
    inherited Destroy;
  end;
end;

procedure TStructureViewConfig.Init;
begin
  inherited Init;
  FActive           := True;
  FMakeActive       := False;
  FAutoCollapse     := False;
  // No default: XE Plus Pack's Ctrl+Alt+Shift+S is Refactoring Light's Change Signature ( plan section 3 )
  FCollapseShortCut := scNone;
end;

function TStructureViewConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Structure View', TFrameOptionPageStructureView, Self );
end;

procedure TStructureViewConfig.ApplySettings;
begin
  StopRetries;
  // Saving the options tries the tree again
  FTreeUnsupported  := False;
  // Only what changed, or what the IDE dropped: it rebuilds its keymap for a binding
  var Wanted        := BindableCollapseShortCut( FActive, FCollapseShortCut );
  var NotifierWanted := FActive and FAutoCollapse;
  try
    if NotifierWanted <> ( FEditorNotifierObject <> nil ) then
    begin
      UnregisterEditorNotifier;
      if NotifierWanted then
        RegisterEditorNotifier;
    end;
  finally
    if ( Wanted <> FBoundShortCut ) or ( ( Wanted <> scNone ) and ( FBindingObject = nil ) ) then
    begin
      UnregisterBinding;
      if Wanted <> scNone then
        RegisterBinding;
    end;
  end;
end;

procedure TStructureViewConfig.RegisterBinding;
var
  KeyboardServices  : IOTAKeyboardServices;
begin
  if not Supports( BorlandIDEServices, IOTAKeyboardServices, KeyboardServices ) then
    raise ENotSupportedException.Create( 'Structure View collapse: the IDE has no keyboard services' );
  var BindingObject := TCollapseBinding.Create( Self );
  var Binding       : IOTAKeyboardBinding := BindingObject;
  // The service is looked up again when removing, not held from here
  FBinding          := TIndexedLifetime.Create( Binding, KeyboardServices.AddKeyboardBinding( Binding ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAKeyboardServices ).RemoveKeyboardBinding( AIndex );
    end );
  FBindingObject    := BindingObject;
  FBoundShortCut    := BindableCollapseShortCut( FActive, FCollapseShortCut );
end;

procedure TStructureViewConfig.UnregisterBinding;
begin
  if FBindingObject <> nil then
    TCollapseBinding( FBindingObject ).Detach;
  FBindingObject    := nil;
  FBoundShortCut    := scNone;
  TIndexedLifetime.ReleaseAndNil( FBinding );
end;

procedure TStructureViewConfig.BindingDestroyed;
begin
  FBindingObject    := nil;
  FBoundShortCut    := scNone;
  if FBinding <> nil then
    FBinding.Abandon;
end;

procedure TStructureViewConfig.RegisterEditorNotifier;
var
  EditorServices    : IOTAEditorServices;
begin
  if not Supports( BorlandIDEServices, IOTAEditorServices, EditorServices ) then
    raise ENotSupportedException.Create( 'Structure View collapse: the IDE has no editor services' );
  var NotifierObject := TEditorSwitchNotifier.Create( Self );
  var Notifier      : INTAEditServicesNotifier := NotifierObject;
  FEditorNotifier   := TIndexedLifetime.Create( Notifier, EditorServices.AddNotifier( Notifier ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAEditorServices ).RemoveNotifier( AIndex );
    end );
  FEditorNotifierObject := NotifierObject;
end;

procedure TStructureViewConfig.UnregisterEditorNotifier;
begin
  if FEditorNotifierObject <> nil then
    TEditorSwitchNotifier( FEditorNotifierObject ).Detach;
  FEditorNotifierObject := nil;
  TIndexedLifetime.ReleaseAndNil( FEditorNotifier );
end;

procedure TStructureViewConfig.EditorNotifierDestroyed;
begin
  FEditorNotifierObject := nil;
  if FEditorNotifier <> nil then
    FEditorNotifier.Abandon;
end;

procedure TStructureViewConfig.StopRetries;
begin
  FRetry.Stop;
  for var Timer in FRetryTimers do
    if Timer <> nil then
      Timer.Stop;
end;

procedure TStructureViewConfig.ArmRetry;
begin
  if FRetry.Stage <> crsIdle then
    FRetryTimers[ FRetry.Stage ].Restart;
end;

procedure TStructureViewConfig.RetryTick;
begin
  // Both stopped: the tick that is running is the retry due
  for var Timer in FRetryTimers do
    Timer.Stop;
  if FRetry.Stage = crsIdle then
    Exit;
  // Only while the source editor is still current: a switch to the designer since leaves the designer's tree alone
  if SourceEditorIsCurrent then
    AutoCollapseNow;
  if FRetry.Advance then
    ArmRetry;
end;

procedure TStructureViewConfig.EditorViewActivated;
begin
  StopRetries;
  if FTreeUnsupported or not AutoCollapseWanted( FActive, FAutoCollapse, SourceEditorIsCurrent ) then
    Exit;
  try
    ResetDesignerContext;
  except
    // Whatever fails here would fail on every editor switch: reported once, then auto-collapse stops trying
    FTreeUnsupported := True;
    raise;
  end;
  // The retries start whether or not the tree had nodes yet: an empty tree is one the IDE is still filling
  FRetry.Start;
  ArmRetry;
  AutoCollapseNow;
end;

procedure TStructureViewConfig.CollapseByShortCut;
begin
  // No retries: they would collapse again under the user's own navigation
  StopRetries;
  Collapse( FMakeActive );
end;

procedure TStructureViewConfig.AutoCollapseNow;
begin
  if FTreeUnsupported then
    Exit;
  try
    Collapse( False );
  except
    // Any failure, not only a missing member: one that escaped every time would show on every editor switch.  Reported
    // once, by the re-raise; later switches and retries stop trying until the options are saved again
    on Exception do
    begin
      FTreeUnsupported := True;
      StopRetries;
      raise;
    end;
  end;
end;

/// <summary>The tree node a value read from the tree points to.</summary>
/// <param name="AValue">A node, typed as the tree types it ( a pointer ).</param>
/// <returns>Its address; nil for none.</returns>
function NodeAddress( const AValue: TValue ): Pointer;
begin
  Result            := nil;
  if not AValue.IsEmpty then
    Result          := PPointer( AValue.GetReferenceToRawData )^;
end;

procedure TStructureViewConfig.Collapse( const AFocusTree: Boolean );
var
  Context           : TRttiContext;
begin
  var Form          := Application.FindComponent( 'StructureViewForm' );
  if Form = nil then
    Exit; // The Structure View has not been created in this session: nothing to collapse
  var TreeComponent := Form.FindComponent( 'VirtualStringTree1' );
  if TreeComponent is not TWinControl then
    raise ENotSupportedException.Create( 'Structure View collapse: the Structure View has no VirtualStringTree1 tree' );
  var Tree          := TWinControl( TreeComponent );
  var TreeType      := Context.GetType( Tree.ClassType );
  // Every node is closed in one call: FullCollapse takes the node to start below, and none means the whole tree
  var FullCollapse  := TreeMethod( TreeType, 'FullCollapse' );
  var Parameters    := FullCollapse.GetParameters;
  if ( Length( Parameters ) <> 1 ) or ( Parameters[ 0 ].ParamType = nil ) then
    raise ENotSupportedException.Create( 'Structure View collapse: the tree''s FullCollapse does not take one typed node' );
  var NoNode        : TValue;
  TValue.Make( nil, Parameters[ 0 ].ParamType.Handle, NoNode );
  FullCollapse.Invoke( Tree, [ NoNode ] );
  if not AFocusTree then
    Exit;
  // The keyboard goes to the tree with its top node chosen, so the arrow keys work from the top at once.  The marks
  // are cleared first: on a tree that allows several ( the designer's ), Selected would add to them
  var TopNode       := TreeMethod( TreeType, 'GetFirst' ).Invoke( Tree, [ ] );
  if NodeAddress( TopNode ) <> nil then
  begin
    TreeMethod( TreeType, 'ClearSelection' ).Invoke( Tree, [ ] );
    TreeProperty( TreeType, 'FocusedNode' ).SetValue( Tree, TopNode );
    TreeIndexedProperty( TreeType, 'Selected' ).SetValue( Tree, [ TopNode ], True );
  end;
  if Tree.CanFocus then
    Tree.SetFocus;
end;

end.
