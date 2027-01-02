{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Watch Property Groups, by Jeremy North         *}
{* ( JED Software ).  Written anew for Plus Pack                              *}
{* ( PP.AddIn.WatchPropertyGroups, 1.8.8 ), a later project, and moved here   *}
{* in 4.10.4; no code of XE Plus Pack's is used.                              *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Watch Property Groups: a dockable window that lists the values of a named group of properties on one object,
/// evaluated by DDevExtensions itself through <c>IOTAThread.Evaluate</c> in its own values list ( XE Plus Pack drove
/// the IDE's Add Watch dialog instead; no IDE watch is added ).  View > Debug Windows > Watch Property Groups ( after
/// Watches ) and Tools > DDevExtensions > Debugger > Watch Property Groups open it; its shortcut has no default ( XE
/// Plus Pack's Ctrl+Shift+W is CnPack's Create a Snapshot ) and is set on the Key Bindings page.  The groups, the
/// Modify Property Group dialog's size and the shortcut are kept in DDevExtensions' settings file, node
/// <c>WatchPropertyGroups</c>.
/// <para>Two loaders.  The expert loader ( inside <c>InitWizard</c> ) reads the settings and registers the dockable
/// form, so a desktop that holds the window can restore it; the late loader ( once the main form is up ) adds the
/// debugger notifier, the menu items with their action and the editor key binding.  At wizard shutdown the late
/// loader takes out what it added, then the expert loader stops any wait for a completion and unregisters the form.
/// </para>
/// <para>No <c>IOTAProcess</c> or <c>IOTAThread</c> is kept past the call that reads it: threads are named by their
/// ids ( <c>TWatchThreadKey</c> ) and looked up again, one local per step, and after an evaluation ( which pumps
/// messages, so the debug session can end inside it ) the thread is looked up again before anything else is read.
/// </para>
/// </summary>
unit WatchPropertyGroups;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.SysUtils, Vcl.Menus, Vcl.ActnList, Vcl.Forms,
  ToolsAPI, DesignIntf,
  SimpleXmlIntf, PluginConfig, SettingsDocument, IndexedLifetime, IdeDockableWindow, WatchPropertyGroupsCore, WatchPropertyGroupsViews;

type
  TWatchPropertyGroupsConfig = class;

  /// <summary>The window's registration with the IDE's dockable forms.</summary>
  TWatchGroupsDockable = class( TIdeDockableWindow )
  private
    /// <summary>The feature, told of each frame the IDE makes; nil once detached.</summary>
    FOwner: TWatchPropertyGroupsConfig;
  public
    /// <summary>Makes the registration, which registers itself.</summary>
    /// <param name="AOwner">The feature.</param>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create( const AOwner: TWatchPropertyGroupsConfig );
    /// <summary>Stops calling the feature.</summary>
    procedure Detach;
    /// <summary>Themes the frame and hands it to the feature.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreated( AFrame: TCustomFrame ); override;
    /// <summary>The window's caption.</summary>
    /// <returns><c>Watch Property Groups</c>.</returns>
    function GetCaption: string; override;
    /// <summary>The frame class the IDE makes.</summary>
    /// <returns><c>TWatchPropertyGroupsFrame</c>.</returns>
    function GetFrameClass: TCustomFrameClass; override;
    /// <summary>The window's identifier in desktop files.</summary>
    /// <returns><c>DDevExtensions.WatchPropertyGroups</c>.</returns>
    function GetIdentifier: string; override;
  end;

  /// <summary>The Watch Property Groups feature: its settings, its window, its run, the debugger notifier, its menu
  /// items with their action, and the editor key binding.</summary>
  TWatchPropertyGroupsConfig = class( TPluginConfig, IWatchGroupsPresenter )
  private
    /// <summary>The groups as stored; text that cannot be read is kept and refuses every change.</summary>
    FStore: TWatchGroupStore;
    /// <summary>The stored text last read from or written to the settings file: <c>FStore</c> differs from it only
    /// after a save that failed.</summary>
    FStoredText: string;
    /// <summary>The Modify Property Group dialog's client width as stored.</summary>
    FEditWidth: Integer;
    /// <summary>The Modify Property Group dialog's client height as stored.</summary>
    FEditHeight: Integer;
    /// <summary>The shortcut that opens the window; 0 for none ( the default ).</summary>
    FShortCut: TShortCut;
    /// <summary>Set when shutdown starts, so nothing is registered or run after it.</summary>
    FShutDown: Boolean;
    /// <summary>True while <c>StoreGroups</c> saves: the groups written are its own.</summary>
    FStoring: Boolean;
    /// <summary>The user has been told that this session saves no settings.</summary>
    FToldNotSaved: Boolean;
    /// <summary>The debugger as the run uses it, as an object; owned through <c>FEvaluator</c>.</summary>
    FEvaluatorObject: TObject;
    /// <summary>The same, held as the interface that keeps it alive.</summary>
    FEvaluator: IWatchEvaluator;
    /// <summary>The run of the group shown.</summary>
    FRun: TWatchGroupRun;
    /// <summary>The object box's text when the group shown was shown.</summary>
    FShownObject: string;
    /// <summary>The dockable form registration; nil when not registered.</summary>
    FDockable: TWatchGroupsDockable;
    /// <summary>The same, held as the interface that keeps it alive.</summary>
    FDockableIntf: INTACustomDockableForm;
    /// <summary>The frame the IDE made last; nil while there is none.</summary>
    FFrame: TWatchPropertyGroupsFrame;
    /// <summary>The debugger notifier's registration by its index; nil when none.</summary>
    FDebugger: TIndexedLifetime;
    /// <summary>The debugger notifier object, to detach it before its registration is released; nil when none.  Not
    /// owned: <c>FDebugger</c> and the IDE hold it.</summary>
    FDebuggerObject: TObject;
    /// <summary>The editor key binding's registration; nil when none.</summary>
    FBinding: TIndexedLifetime;
    /// <summary>The binding object, to detach it before its registration is released; nil when none.  Not owned.
    /// </summary>
    FBindingObject: TObject;
    /// <summary>Holds the window's action; frees it.</summary>
    FActions: TActionList;
    /// <summary>The action that opens the window; owned by <c>FActions</c>.</summary>
    FShowAction: TAction;
    /// <summary>View > Debug Windows > Watch Property Groups; nil when not made, or freed by the IDE.</summary>
    FViewItem: TMenuItem;
    /// <summary>Tools > DDevExtensions > Debugger > Watch Property Groups; nil when not made, or freed with the
    /// DDevExtensions menu.</summary>
    FToolsItem: TMenuItem;
    /// <summary>Getter for <see cref="Groups"/>.</summary>
    /// <returns>The stored text.</returns>
    function GetGroupsText: string;
    /// <summary>Setter for <see cref="Groups"/>: reads the groups, keeping text that cannot be read.</summary>
    /// <param name="AValue">The stored text.</param>
    procedure SetGroupsText( const AValue: string );
    /// <summary>Registers the dockable form, once.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    procedure RegisterDockable;
    /// <summary>Registers the debugger notifier.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no debugger services.</exception>
    procedure RegisterDebugger;
    /// <summary>Detaches the debugger notifier and releases its registration, if any.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the notifier; it is let go of all
    /// the same.</exception>
    procedure UnregisterDebugger;
    /// <summary>Makes the action and the two menu items.</summary>
    procedure InstallMenus;
    /// <summary>Takes the two menu items and the action out.</summary>
    /// <exception cref="MenuGroups.EMenuGroupError">The DDevExtensions submenu no longer holds the Tools item.
    /// </exception>
    procedure RemoveMenus;
    /// <summary>Registers the editor key binding for the shortcut.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure RegisterBinding;
    /// <summary>Detaches the binding object and releases its registration, if any.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the binding; it is let go of all
    /// the same.</exception>
    procedure UnregisterBinding;
    /// <summary>Opens ( or brings forward ) the window, the object box filled from the editor's selection.</summary>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE did not make the window.</exception>
    procedure ShowWindow;
    /// <summary>Opens the window from a menu item or the shortcut.</summary>
    /// <param name="Sender">The action.</param>
    procedure ShowExecute( Sender: TObject );
    /// <summary>Shows the run in the frame.</summary>
    procedure RunChanged;
    /// <summary>Stores the groups and lists them in the frame.</summary>
    /// <param name="AGroups">The groups.</param>
    /// <param name="ASelect">The group to choose in the list; empty keeps the choice.</param>
    procedure StoreGroups( const AGroups: TWatchPropertyGroups; const ASelect: string );
    /// <summary>Takes the groups as the settings file holds them now: the other IDE may have changed them.  A change
    /// made here that could not be saved is kept.  Nothing when this session saves no settings, or the file holds none
    /// of the feature's yet.</summary>
    /// <exception cref="System.SysUtils.EInOutError">The settings file cannot be read.</exception>
    procedure TakeStoredGroups;
    /// <summary>Takes the stored groups before a change is applied to them, telling the user when that cannot be done.
    /// </summary>
    /// <returns>True when a change can be applied: the file was read, and its groups can be.</returns>
    function ReadyToChange: Boolean;
    /// <summary>Lists the groups again after they changed.</summary>
    /// <param name="ASelect">The group to choose in the list; empty keeps the choice.</param>
    procedure ListGroups( const ASelect: string );
    /// <summary>Shows the group shown as it is stored now, or nothing when it is no longer there.  An edited one is
    /// evaluated, which runs code in the debugged program and handles messages: never called inside a save.</summary>
    procedure FollowShownGroup;
    /// <summary>Writes the settings file, saying so when it cannot be written.</summary>
    procedure SaveSettings;
    /// <summary>Tells the user, once a session, that a change to the groups is lost when the IDE closes, when this
    /// session saves no settings ( the save itself is then left out without an error ).</summary>
    procedure TellNotSavedOnce;
    /// <summary>Opens the Modify Property Group dialog and stores the group.  What was typed is not lost when it cannot
    /// be stored ( the stored groups cannot be read, the name is taken, or the user does not want another IDE's change to
    /// the group replaced ): the dialog opens again with it.</summary>
    /// <param name="AIndex">The group's index, or -1 for a new group.</param>
    procedure RunEditDialog( const AIndex: Integer );
    /// <summary>Says the stored groups cannot be changed while they cannot be read.</summary>
    /// <returns>True when they cannot ( and the user has been told ).</returns>
    function StoreRefused: Boolean;
    /// <summary>Tells the user how to repair stored groups that cannot be read, naming the settings file and node.
    /// </summary>
    /// <returns>The sentences.</returns>
    function StoreRepairText: string;
    /// <summary>Checks a group index from the frame.</summary>
    /// <param name="AIndex">The index.</param>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">No such group.</exception>
    procedure CheckIndex( const AIndex: Integer );
  protected
    /// <summary>Sets the defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>Forgets a menu item the IDE freed.</summary>
    /// <param name="AComponent">The component.</param>
    /// <param name="Operation">Inserted or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Writes the settings.  The groups written are the ones the settings file holds now: only
    /// <c>StoreGroups</c> changes them, and a save for another reason ( the dialog's size, the shortcut ) must not put
    /// back what this IDE read at its start.</summary>
    /// <param name="Node">The feature's node.</param>
    procedure SaveToXml( Node: IXmlNode ); override;
    /// <summary>Loads the settings, makes the run and registers the dockable form ( the expert loader ).</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create;
    /// <summary>Takes out whatever the late loader added, stops any wait for a completion, then unregisters the
    /// dockable form ( the IDE frees its window and the frame with it ).</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration; the rest is taken
    /// out and the feature freed all the same.</exception>
    destructor Destroy; override;
    /// <summary>Adds the debugger notifier, the menu items with their action and the editor key binding ( the late
    /// loader ).</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no debugger or keyboard services.
    /// </exception>
    procedure InstallLate;
    /// <summary>Takes out what <see cref="InstallLate"/> added, newest first; every step runs.</summary>
    /// <exception cref="System.SysUtils.Exception">The first failure, after every step has run.</exception>
    procedure UninstallLate;
    /// <summary>Sets the action's shortcut from the settings and binds it in the code editor again: a changed
    /// shortcut takes effect at once.  An unusable shortcut ( no Ctrl or Alt, not a function key ) is not set.
    /// </summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure ApplySettings;
    /// <summary>The shortcut the binding and the action use: the stored one when usable, else none.</summary>
    /// <returns>The shortcut; 0 for none.</returns>
    function BindableShortCut: TShortCut;
    /// <summary>Opens the window through the action, as its menu item would.</summary>
    /// <returns>True when the action ran.</returns>
    function ExecuteShow: Boolean;
    /// <summary>The IDE dropped the debugger notifier: lets go of the registration without removing it again.
    /// </summary>
    procedure DebuggerDestroyed;
    /// <summary>The IDE dropped the key binding: lets go of the registration without removing it again.</summary>
    procedure BindingDestroyed;
    /// <summary>Takes the frame the IDE made.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreatedByIDE( AFrame: TCustomFrame );
    /// <summary>The debugged process changed state: the end is taken at once ( so a wait is removed while its thread
    /// exists ), running and paused are posted so nothing is evaluated inside the debugger's notification.</summary>
    /// <param name="AState">The state.</param>
    procedure DebugStateReported( const AState: TWatchDebugState );
    /// <summary>A process ended: a wait on it is abandoned, whichever process is current.</summary>
    /// <param name="AProcessId">The process's id.</param>
    procedure ProcessEndedReported( const AProcessId: Cardinal );
    { IWatchGroupsPresenter }
    /// <summary>Evaluates a group on an object.</summary>
    /// <param name="AObject">The object box's text.</param>
    /// <param name="AIndex">The group's index.</param>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">No such group.</exception>
    procedure ShowGroup( const AObject: string; const AIndex: Integer );
    /// <summary>Opens the Modify Property Group dialog for a new group.</summary>
    procedure NewGroup;
    /// <summary>Opens the Modify Property Group dialog on a group.</summary>
    /// <param name="AIndex">The group's index.</param>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">No such group.</exception>
    procedure EditGroup( const AIndex: Integer );
    /// <summary>Deletes a group.</summary>
    /// <param name="AName">The group's name; nothing happens when no group has it.</param>
    procedure DeleteGroup( const AName: string );
    /// <summary>Evaluates the group shown again.</summary>
    procedure RefreshValues;
    /// <summary>Lets go of the frame being freed, when it is the frame held.</summary>
    /// <param name="AFrame">The frame being freed.</param>
    procedure FrameDestroyed( const AFrame: TObject );
  published
    /// <summary>The groups, as the JSON <c>WatchPropertyGroupsCore.GroupsToText</c> writes.</summary>
    property Groups: string read GetGroupsText write SetGroupsText;
    /// <summary>The Modify Property Group dialog's client width.</summary>
    property EditWidth: Integer read FEditWidth write FEditWidth;
    /// <summary>The Modify Property Group dialog's client height.</summary>
    property EditHeight: Integer read FEditHeight write FEditHeight;
    /// <summary>The shortcut that opens the window; 0 for none ( the default: XE Plus Pack's Ctrl+Shift+W is CnPack's
    /// Create a Snapshot ).  Edited on the Key Bindings page.</summary>
    property ShortCut: TShortCut read FShortCut write FShortCut;
  end;

/// <summary>Starts or stops the feature's first half ( an expert loader ): the settings, the run and the dockable
/// form.</summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration at shutdown.
/// </exception>
procedure InitPlugin( Unload: Boolean );

/// <summary>Starts or stops the feature's second half ( a late loader ): the debugger notifier, the menu items and
/// the key binding.  Does nothing when the first half is not running.</summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no debugger or keyboard services.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration at shutdown.
/// </exception>
procedure InitLatePlugin( Unload: Boolean );

var
  /// <summary>The feature while it is started; nil when it is not ( switched off by <c>DisabledFeatures</c>, or
  /// before load and after shutdown ).  The Key Bindings page edits its shortcut through it.</summary>
  WatchPropertyGroupsConfig: TWatchPropertyGroupsConfig;

implementation

uses
  Winapi.Windows, Winapi.Messages, System.UITypes, System.Win.ComObj, Vcl.Controls, Vcl.Dialogs,
  IDEDialogs, Main, MenuGroups, ActivateProjectCore, ToolsAPIHelpers, ShortCutUses, KeyFaultGuard;

const
  /// <summary>The IDE's View > Debug Windows > Watches item, which the window's item follows.  Declared in
  /// <c>coreide370.bpl</c> ( not in <c>bds.exe</c> ), checked in both IDEs' <c>bin</c> folders on 2026-12-14.</summary>
  cWatchesMenuItemName = 'ViewWatchesItem';
  /// <summary>The window's identifier in the IDE's desktop files.</summary>
  cDockableIdentifier = 'DDevExtensions.WatchPropertyGroups';
  /// <summary>The window's caption and its menu items' caption.</summary>
  cWindowCaption    = 'Watch Property Groups';
  /// <summary>The size of the evaluation buffer, in characters ( as gllIdeAutomation's debug_eval passes it ).
  /// </summary>
  cEvaluateBufferChars = 65536;
  /// <summary>Posted to the evaluator's window when a deferred evaluation completes.</summary>
  cWatchCompletedMessage = WM_APP + 1;
  /// <summary>Posted to the evaluator's window when the process runs or pauses; WParam is the
  /// <c>TWatchDebugState</c>, LParam the run's epoch when it was posted.</summary>
  cWatchStateMessage = WM_APP + 2;
  /// <summary>Posted to the evaluator's window when the stored groups changed inside a save.</summary>
  cWatchFollowMessage = WM_APP + 3;
  /// <summary>The evaluator's timer that takes the run up again.</summary>
  cRetryTimer       = 1;

var
  /// <summary>The evaluation buffer, kept until the DLL unloads.  ToolsAPI calls its contents undefined after
  /// <c>erDeferred</c> and delivers the deferred value through <c>EvaluateComplete</c>'s own <c>ResultStr</c>, but does
  /// not say the debugger never writes to the buffer later; a buffer that outlives every evaluation, a shutdown during
  /// a deferred one included, makes the question moot.</summary>
  GEvaluateBuffer   : TArray<Char>;

type
  /// <summary>Receives a deferred evaluation's completion from the IDE.  It takes only the awaited expression's
  /// completion ( <c>TWatchCompletionLatch</c>: the Watches pane, tooltips and Evaluate/Modify complete on the same
  /// thread ) and hands it on outside the IDE's notifier call: posted to the evaluator's window, or, when the post
  /// fails, queued to the main thread.  It never raises into the debugger's callback.</summary>
  TWatchThreadNotifier = class( TNotifierObject, IOTAThreadNotifier, IOTAThreadNotifier160 )
  private
    /// <summary>The window the completion is posted to; 0 once detached.</summary>
    FWindow: HWND;
    /// <summary>Takes the awaited completion; its values are read by the evaluator.</summary>
    FLatch: TWatchCompletionLatch;
    /// <summary>Hands the completion on when the post fails ( run from the main thread's queue ); nil once detached.
    /// </summary>
    FDeliver: TProc;
  public
    /// <summary>Makes the notifier, armed for one expression.</summary>
    /// <param name="AWindow">The window the completion is posted to.</param>
    /// <param name="AAwaited">The expression whose completion is awaited.</param>
    /// <param name="ADeliver">Hands the completion on when it cannot be posted.</param>
    constructor Create( const AWindow: HWND; const AAwaited: string; const ADeliver: TProc );
    /// <summary>Nothing: the thread's own state changes are followed through the debugger notifier.</summary>
    /// <param name="Reason">Why.</param>
    procedure ThreadNotify( Reason: TOTANotifyReason );
    /// <summary>The 32-bit-address form of the completion: passed on to the other.</summary>
    /// <param name="ExprStr">The expression.</param>
    /// <param name="ResultStr">The value, or the reason.</param>
    /// <param name="CanModify">Whether it can be modified.</param>
    /// <param name="ResultAddress">Its address.</param>
    /// <param name="ResultSize">Its size.</param>
    /// <param name="ReturnCode">0 when it succeeded.</param>
    procedure EvaluateComplete( const ExprStr, ResultStr: string; CanModify: Boolean; ResultAddress,
      ResultSize: LongWord; ReturnCode: Integer ); overload;
    /// <summary>Takes the awaited completion and posts <c>cWatchCompletedMessage</c> ( queued instead when the post
    /// fails ); another expression's completion is ignored.</summary>
    /// <param name="ExprStr">The expression.</param>
    /// <param name="ResultStr">The value, or the reason.</param>
    /// <param name="CanModify">Whether it can be modified.</param>
    /// <param name="ResultAddress">Its address.</param>
    /// <param name="ResultSize">Its size.</param>
    /// <param name="ReturnCode">0 when it succeeded.</param>
    procedure EvaluateComplete( const ExprStr, ResultStr: string; CanModify: Boolean; ResultAddress: TOTAAddress;
      ResultSize: LongWord; ReturnCode: Integer ); overload;
    /// <summary>Nothing: the window never modifies a value.</summary>
    /// <param name="ExprStr">The expression.</param>
    /// <param name="ResultStr">The result.</param>
    /// <param name="ReturnCode">0 when it succeeded.</param>
    procedure ModifyComplete( const ExprStr, ResultStr: string; ReturnCode: Integer );
    /// <summary>Lets go of the window and the fallback: a completion that comes afterwards ( the IDE can still hold the
    /// notifier ) is dropped.</summary>
    procedure Detach;
  end;

  /// <summary>The IDE's debugger as <c>IWatchEvaluator</c>: <c>IOTAThread.Evaluate</c> on the current thread of the
  /// current process, and an <c>IOTAThreadNotifier</c> on that thread while a deferred evaluation is awaited, removed
  /// by <c>StopAwaiting</c> on every path ( completion, a new run, the process ending, shutdown ).  No IDE thread or
  /// process object is kept past the call that reads it.</summary>
  TOTAWatchEvaluator = class( TInterfacedObject, IWatchEvaluator )
  private
    /// <summary>The thread of the last evaluation, which a deferred one completes on.</summary>
    FLastThread: TWatchThreadKey;
    /// <summary>True once something has been evaluated, so <c>FLastThread</c> names a thread.</summary>
    FHasLastThread: Boolean;
    /// <summary>The expression of the last evaluation, whose completion a deferred one awaits.</summary>
    FLastExpression: string;
    /// <summary>Where the current thread was stopped before the last evaluation.</summary>
    FLastBefore: TWatchStopPlace;
    /// <summary>Where the current thread was stopped before the deferred evaluation awaited, for the halt test at its
    /// completion.</summary>
    FWaitBefore: TWatchStopPlace;
    /// <summary>The thread the awaited completion's notifier was added to.</summary>
    FWaitKey: TWatchThreadKey;
    /// <summary>The awaited thread's process has ended: its notifier is not removed through a thread looked up by id
    /// ( the id may be a new thread's ).</summary>
    FWaitGone: Boolean;
    /// <summary>The notifier awaiting a completion; nil when none is awaited.  Held by <c>FWait</c>.</summary>
    FNotifier: TWatchThreadNotifier;
    /// <summary>Removes the notifier from its thread; nil when none is awaited.</summary>
    FWait: TIndexedLifetime;
    /// <summary>The window completions are posted to; 0 after <c>Shutdown</c>.</summary>
    FWindow: HWND;
    /// <summary>Hands a completion ( expression, value, return code, and whether the evaluation left the process
    /// somewhere else ) to the run; nil after <c>Shutdown</c>.</summary>
    FOnCompleted: TProc<string, string, Integer, Boolean>;
    /// <summary>Hands a posted running or paused state, with the run's epoch when it was posted, to the run; nil after
    /// <c>Shutdown</c>.</summary>
    FOnState: TProc<TWatchDebugState, Cardinal>;
    /// <summary>Tells whether the window can be seen; nil after <c>Shutdown</c>.</summary>
    FCanBeSeen: TFunc<Boolean>;
    /// <summary>Takes the run up again after <c>RetryLater</c>; nil after <c>Shutdown</c>.</summary>
    FOnRetry: TProc;
    /// <summary>Follows the group shown after <c>PostFollow</c>; nil after <c>Shutdown</c>.</summary>
    FOnFollow: TProc;
    /// <summary>The window procedure: takes a posted completion or state to the run, and a posted follow to the
    /// feature.  What they raise is shown by the application: nothing unwinds into the message loop.</summary>
    /// <param name="AMessage">The message.</param>
    procedure WindowProc( var AMessage: TMessage );
    /// <summary>Hands the awaited completion the notifier took to the run, from the posted message or, when the post
    /// failed, from the main thread's queue; dropped when the wait has stopped meanwhile.</summary>
    procedure DeliverCompletion;
    /// <summary>Makes the lifetime that removes the completion notifier.  Its remover captures only the thread's key
    /// and looks the thread up again: a thread that is gone, or whose process has ended, is not called.</summary>
    /// <param name="AKey">The thread the notifier was added to.</param>
    /// <param name="ANotifier">The notifier.</param>
    /// <param name="AIndex">The index <c>AddNotifier</c> returned.</param>
    /// <returns>The lifetime.</returns>
    function MakeWait( const AKey: TWatchThreadKey; const ANotifier: IOTAThreadNotifier;
      const AIndex: Integer ): TIndexedLifetime;
  public
    /// <summary>Makes the evaluator and its message window.</summary>
    /// <param name="AOnCompleted">Hands a completion's expression, text, return code and halt to the run.</param>
    /// <param name="AOnState">Hands a posted state and its epoch to the run.</param>
    /// <param name="ACanBeSeen">Tells whether the window can be seen.</param>
    /// <param name="AOnRetry">Takes the run up again after <c>RetryLater</c>.</param>
    /// <param name="AOnFollow">Follows the group shown after <c>PostFollow</c>.</param>
    constructor Create( const AOnCompleted: TProc<string, string, Integer, Boolean>;
      const AOnState: TProc<TWatchDebugState, Cardinal>; const ACanBeSeen: TFunc<Boolean>;
      const AOnRetry, AOnFollow: TProc );
    /// <summary>Destroys the message window if <c>Shutdown</c> did not.</summary>
    destructor Destroy; override;
    /// <summary>Hands a running or paused state to the run after the debugger's notification has returned, so nothing
    /// is evaluated inside it; states and completions reach the run in the order they were posted.</summary>
    /// <param name="AState">The state.</param>
    /// <param name="AEpoch">The run's <c>Epoch</c> now, so a state its own evaluations caused is dropped.</param>
    /// <remarks>Never raises into the debugger's notification: when the message cannot be posted the state goes
    /// through the main thread's queue instead.</remarks>
    procedure PostState( const AState: TWatchDebugState; const AEpoch: Cardinal );
    /// <summary>Has the group shown followed once the caller has returned to the message loop: a save must not evaluate.
    /// Dropped by <c>Shutdown</c>.</summary>
    procedure PostFollow;
    /// <summary>Stops awaiting, destroys the message window ( a completion posted later is dropped with it ) and lets
    /// go of the run.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the completion notifier; the rest
    /// is done all the same.</exception>
    procedure Shutdown;
    /// <summary>Takes note that a process has ended: a wait on one of its threads is not removed through a thread
    /// looked up by id afterwards ( <c>WaitEndsWithProcess</c> ).</summary>
    /// <param name="AProcessId">The process's id.</param>
    /// <returns>True when the awaited completion was on that process, so the run must abandon it.</returns>
    function ProcessEnded( const AProcessId: Cardinal ): Boolean;
    { IWatchEvaluator }
    /// <summary>Tells whether a process is paused with a current thread.</summary>
    /// <param name="AReason">Why not, for the user.</param>
    /// <returns>True when expressions can be evaluated.</returns>
    function CanEvaluate( out AReason: string ): Boolean;
    /// <summary>Evaluates one expression on the current thread, letting the debugger call property getters.</summary>
    /// <param name="AExpression">The expression.</param>
    /// <param name="AText">The value or the debugger's reason.</param>
    /// <returns>What the debugger did.</returns>
    /// <exception cref="System.SysUtils.EInvalidOpException">No process is paused ( the run asks
    /// <c>CanEvaluate</c> first ).</exception>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">An evaluate result this unit does not know.
    /// </exception>
    function Evaluate( const AExpression: string; out AText: string ): TWatchEvalOutcome;
    /// <summary>Adds the completion notifier to the thread of the last evaluation.</summary>
    /// <exception cref="System.SysUtils.EInvalidOpException">Nothing was evaluated, or a completion is already
    /// awaited.</exception>
    /// <exception cref="WatchPropertyGroupsCore.EWatchThreadGone">The thread has gone.</exception>
    procedure AwaitCompletion;
    /// <summary>Removes the completion notifier, if one is added, and detaches it so a late completion is dropped.
    /// </summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing it; it is let go of all the same.
    /// </exception>
    procedure StopAwaiting;
    /// <summary>Tells whether the window can be seen.</summary>
    /// <returns>False after <c>Shutdown</c> too.</returns>
    function CanBeSeen: Boolean;
    /// <summary>Compares the current process with the one of the last evaluation, by id.</summary>
    /// <returns>True when another process is current now.</returns>
    function ProcessSwitched: Boolean;
    /// <summary>Starts the timer that calls the run again once.</summary>
    /// <param name="ADelayMs">How long until then, in milliseconds.</param>
    /// <exception cref="System.SysUtils.EOSError">Windows has no timer left.</exception>
    procedure RetryLater( const ADelayMs: Cardinal );
    /// <summary>Stops that timer.</summary>
    procedure StopRetry;
  end;

  /// <summary>Tells the feature of the debugged process's state.  Registered with <c>IOTADebuggerServices</c> and
  /// removed there, by the index it returned, through a <c>TIndexedLifetime</c>.</summary>
  TWatchDebuggerNotifier = class( TNotifierObject, IOTADebuggerNotifier, IOTADebuggerNotifier90 )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TWatchPropertyGroupsConfig;
    /// <summary>Passes the state of a process on, when it is the current one ( or there is none ).</summary>
    /// <param name="AProcess">The process.</param>
    procedure Report( const AProcess: IOTAProcess );
  public
    /// <summary>Makes the notifier for the feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TWatchPropertyGroupsConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
    procedure Detach;
    /// <summary>The IDE dropped the notifier: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
    /// <summary>Nothing.</summary>
    /// <param name="Process">The process.</param>
    procedure ProcessCreated( const Process: IOTAProcess );
    /// <summary>Reports the process ended, by its id, and the state when it was the current one.</summary>
    /// <param name="Process">The process.</param>
    procedure ProcessDestroyed( const Process: IOTAProcess );
    /// <summary>Nothing.</summary>
    /// <param name="Breakpoint">The breakpoint.</param>
    procedure BreakpointAdded( const Breakpoint: IOTABreakpoint );
    /// <summary>Nothing.</summary>
    /// <param name="Breakpoint">The breakpoint.</param>
    procedure BreakpointDeleted( const Breakpoint: IOTABreakpoint );
    /// <summary>Nothing.</summary>
    /// <param name="Breakpoint">The breakpoint.</param>
    procedure BreakpointChanged( const Breakpoint: IOTABreakpoint );
    /// <summary>Reports the new current process's state.</summary>
    /// <param name="Process">The process.</param>
    procedure CurrentProcessChanged( const Process: IOTAProcess );
    /// <summary>Reports the process's new state.</summary>
    /// <param name="Process">The process.</param>
    procedure ProcessStateChanged( const Process: IOTAProcess );
    /// <summary>Lets every program launch.</summary>
    /// <param name="Project">The project.</param>
    /// <returns>True.</returns>
    function BeforeProgramLaunch( const Project: IOTAProject ): Boolean;
    /// <summary>Nothing.</summary>
    procedure ProcessMemoryChanged;
  end;

  /// <summary>The editor key binding for the window's shortcut: the code editor's own key handling takes a chord
  /// before the main menu sees it ( Activate Project's live test, 4.6.4 ), so the action's shortcut alone does nothing
  /// there.</summary>
  TWatchGroupsBinding = class( TNotifierObject, IOTAKeyboardBinding )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TWatchPropertyGroupsConfig;
    /// <summary>The key handler: opens the window.</summary>
    /// <param name="Context">The key context.</param>
    /// <param name="KeyCode">The shortcut pressed.</param>
    /// <param name="BindingResult">Handled when the action ran, else unhandled.</param>
    procedure ShowKey( const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult );
  public
    /// <summary>Creates the binding for the feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TWatchPropertyGroupsConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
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
    /// <summary>Binds the shortcut, when it can be bound.</summary>
    /// <param name="BindingServices">The IDE's binding services.</param>
    procedure BindKeyboard( const BindingServices: IOTAKeyBindingServices );
    /// <summary>The IDE dropped the binding: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
  end;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
  begin
    WatchPropertyGroupsConfig := TWatchPropertyGroupsConfig.Create;
    RegisterShortCutSource( cWatchGroupsShortCuts,
      function: TArray<TShortCutUse>
      begin
        Result      := [ TShortCutUse.Make( cWatchGroupsShortCuts, 'Watch Property Groups',
          WatchPropertyGroupsConfig.ShortCut ) ];
      end );
  end
  else
  begin
    UnregisterShortCutSource( cWatchGroupsShortCuts );
    FreeAndNil( WatchPropertyGroupsConfig );
  end;

end;

procedure InitLatePlugin( Unload: Boolean );
begin

  // The first half failed to start ( or is switched off with it ): nothing to add or take out
  if WatchPropertyGroupsConfig = nil then Exit;
  if not Unload then
    WatchPropertyGroupsConfig.InstallLate
  else
    WatchPropertyGroupsConfig.UninstallLate;

end;

/// <summary>The window's state for a process.</summary>
/// <param name="AProcess">The process; nil for none.</param>
/// <returns>Paused, running or no process.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A process state this unit does not know.
/// </exception>
function DebugStateOf( const AProcess: IOTAProcess ): TWatchDebugState;
begin

  if AProcess = nil then Exit( wdsNoProcess );
  case AProcess.ProcessState of
    // Qualified: Vcl.Graphics' TProgressStage also declares psRunning
    TOTAProcessState.psStopped, TOTAProcessState.psException, TOTAProcessState.psFault, TOTAProcessState.psResFault:
      Result        := wdsPaused;
    TOTAProcessState.psRunning, TOTAProcessState.psStopping:
      Result        := wdsRunning;
    TOTAProcessState.psNothing, TOTAProcessState.psTerminated, TOTAProcessState.psNoProcess:
      Result        := wdsNoProcess;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown debugger process state %d',
      [ Ord( AProcess.ProcessState ) ] );
  end;

end;

/// <summary>The text selected in the editor's top view, when it is one line.</summary>
/// <returns>The selection trimmed, or empty.</returns>
function EditorSelection: string;
var
  intfEditors       : IOTAEditorServices;
begin

  Result            := '';
  if not Supports( BorlandIDEServices, IOTAEditorServices, intfEditors ) then Exit;
  // One local per step: no hidden interface temporaries
  var intfView      := intfEditors.TopView;
  if intfView = nil then Exit;
  var intfBlock     := intfView.Block;
  if ( intfBlock = nil ) or not intfBlock.IsValid then Exit;
  Result            := Trim( intfBlock.Text );
  if ( Pos( #13, Result ) > 0 ) or ( Pos( #10, Result ) > 0 ) then Result := '';

end;

/// <summary>Where a thread is stopped ( <c>IOTAThread.CurrentFile</c> and <c>CurrentLine</c>, documented for a
/// stopped process ).</summary>
/// <param name="AThread">The thread; nil for none.</param>
/// <returns>Its place, or an unknown place for no thread.</returns>
function StopPlaceOf( const AThread: IOTAThread ): TWatchStopPlace;
begin

  if AThread = nil then Exit( TWatchStopPlace.Unknown );
  Result            := TWatchStopPlace.At( AThread.OSThreadID, AThread.CurrentFile, AThread.CurrentLine );

end;

/// <summary>Where the current thread of the current process is stopped.  Nothing read is kept.</summary>
/// <returns>Its place, or an unknown place when there is no current process or thread.</returns>
function CurrentStopPlace: TWatchStopPlace;
var
  intfDebugger      : IOTADebuggerServices;
  intfProcess       : IOTAProcess;
  intfThread        : IOTAThread;
begin

  if not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then Exit( TWatchStopPlace.Unknown );
  // One local per step: no hidden interface temporaries
  intfProcess       := intfDebugger.CurrentProcess;
  if intfProcess = nil then Exit( TWatchStopPlace.Unknown );
  intfThread        := intfProcess.CurrentThread;
  Result            := StopPlaceOf( intfThread );

end;

/// <summary>Finds a thread the debugger has now, by key.  The reference returned is for the caller's call only: it
/// must never be kept.</summary>
/// <param name="AKey">The thread.</param>
/// <returns>The thread, or nil when it or its process has gone.</returns>
function FindDebugThread( const AKey: TWatchThreadKey ): IOTAThread;
var
  intfDebugger      : IOTADebuggerServices;
  intfProcess       : IOTAProcess;
  intfThread        : IOTAThread;
begin

  Result            := nil;
  if not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then Exit;
  for var iProcess := 0 to intfDebugger.ProcessCount - 1 do
  begin
    intfProcess     := intfDebugger.Processes[ iProcess ];
    if intfProcess.ProcessId <> AKey.ProcessId then Continue;
    for var iThread := 0 to intfProcess.ThreadCount - 1 do
    begin
      intfThread    := intfProcess.Threads[ iThread ];
      var rLive     := TWatchThreadKey.Make( intfProcess.ProcessId, intfThread.OSThreadID );
      if IndexOfWatchThread( AKey, [ rLive ] ) = 0 then Exit( intfThread );
    end;
  end;

end;

/// <summary>Tells whether the debugger still has a thread; the reference looked up is released inside, while it is
/// valid.</summary>
/// <param name="AKey">The thread.</param>
/// <returns>True when it and its process are still there.</returns>
function DebugThreadAlive( const AKey: TWatchThreadKey ): Boolean;
begin

  var intfThread    := FindDebugThread( AKey );
  Result            := intfThread <> nil;

end;

{ TWatchThreadNotifier }

constructor TWatchThreadNotifier.Create( const AWindow: HWND; const AAwaited: string; const ADeliver: TProc );
begin

  inherited Create;
  FWindow           := AWindow;
  FDeliver          := ADeliver;
  FLatch.Arm( AAwaited );

end;

procedure TWatchThreadNotifier.ThreadNotify( Reason: TOTANotifyReason );
begin

  // Not followed: the debugger notifier reports the process's state

end;

procedure TWatchThreadNotifier.EvaluateComplete( const ExprStr, ResultStr: string; CanModify: Boolean; ResultAddress,
  ResultSize: LongWord; ReturnCode: Integer );
begin

  EvaluateComplete( ExprStr, ResultStr, CanModify, TOTAAddress( ResultAddress ), ResultSize, ReturnCode );

end;

procedure TWatchThreadNotifier.EvaluateComplete( const ExprStr, ResultStr: string; CanModify: Boolean;
  ResultAddress: TOTAAddress; ResultSize: LongWord; ReturnCode: Integer );
begin

  // Only the awaited expression's completion is taken; the IDE's own evaluations on this thread leave it armed
  if ( FWindow = 0 ) or not FLatch.Offer( ExprStr, ResultStr, ReturnCode ) then Exit;
  // Never raised into the debugger's callback: a failed post is handed on through the main thread's queue instead
  if not PostMessage( FWindow, cWatchCompletedMessage, 0, 0 ) then
  begin
    // The reference keeps the notifier alive until the queued call has run
    var intfKeep    : IOTAThreadNotifier := Self;
    var oSelf       := Self;
    TThread.ForceQueue( nil,
      procedure
      begin
        // Detached meanwhile ( a new run, the process ending, shutdown ): dropped.  A local copy, since handing the
        // completion on detaches the notifier
        var pDeliver := oSelf.FDeliver;
        if Assigned( pDeliver ) then pDeliver( );
        intfKeep    := nil;
      end );
  end;
  // Sealed only once handed on, so a completion is never marked taken and then lost
  FLatch.Seal;

end;

procedure TWatchThreadNotifier.ModifyComplete( const ExprStr, ResultStr: string; ReturnCode: Integer );
begin

  // Never modifies

end;

procedure TWatchThreadNotifier.Detach;
begin

  FWindow           := 0;
  FDeliver          := nil;
  FLatch.Disarm;

end;

{ TOTAWatchEvaluator }

constructor TOTAWatchEvaluator.Create( const AOnCompleted: TProc<string, string, Integer, Boolean>;
  const AOnState: TProc<TWatchDebugState, Cardinal>; const ACanBeSeen: TFunc<Boolean>;
  const AOnRetry, AOnFollow: TProc );
begin

  inherited Create;
  FOnCompleted      := AOnCompleted;
  FOnState          := AOnState;
  FCanBeSeen        := ACanBeSeen;
  FOnRetry          := AOnRetry;
  FOnFollow         := AOnFollow;
  FWindow           := AllocateHWnd( WindowProc );

end;

destructor TOTAWatchEvaluator.Destroy;
begin

  // A queued fallback that runs later finds the notifier detached
  if FNotifier <> nil then FNotifier.Detach;
  if FWindow <> 0 then DeallocateHWnd( FWindow );
  inherited Destroy;

end;

procedure TOTAWatchEvaluator.Shutdown;
begin

  try
    StopAwaiting;
  finally
    FOnCompleted    := nil;
    FOnState        := nil;
    FCanBeSeen      := nil;
    FOnRetry        := nil;
    FOnFollow       := nil;
    FHasLastThread  := False;
    if FWindow <> 0 then
    begin
      var hWindow   := FWindow;
      FWindow       := 0;
      DeallocateHWnd( hWindow );
    end;
  end;

end;

procedure TOTAWatchEvaluator.PostState( const AState: TWatchDebugState; const AEpoch: Cardinal );
begin

  if FWindow = 0 then Exit;
  if PostMessage( FWindow, cWatchStateMessage, WPARAM( Ord( AState ) ), LPARAM( AEpoch ) ) then Exit;
  // Never raised into the debugger's notification: a failed post goes through the main thread's queue instead
  var intfKeep      : IWatchEvaluator := Self;
  var oSelf         := Self;
  var eState        := AState;
  var iEpoch        := AEpoch;
  TThread.ForceQueue( nil,
    procedure
    begin
      // Shut down meanwhile: dropped.  A local copy, since the run can shut the feature down
      var pState    := oSelf.FOnState;
      if Assigned( pState ) then pState( eState, iEpoch );
      intfKeep      := nil;
    end );

end;

procedure TOTAWatchEvaluator.PostFollow;
begin

  // Not posted ( the message queue is full ), the group shown stays as it was until it is shown again
  if FWindow <> 0 then PostMessage( FWindow, cWatchFollowMessage, 0, 0 );

end;

function TOTAWatchEvaluator.CanBeSeen: Boolean;
begin

  Result            := Assigned( FCanBeSeen ) and FCanBeSeen( );

end;

function TOTAWatchEvaluator.ProcessSwitched: Boolean;
var
  intfDebugger      : IOTADebuggerServices;
  intfProcess       : IOTAProcess;
begin

  Result            := False;
  if not FHasLastThread or not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then Exit;
  intfProcess       := intfDebugger.CurrentProcess;
  Result            := ( intfProcess <> nil ) and ( intfProcess.ProcessId <> FLastThread.ProcessId );

end;

procedure TOTAWatchEvaluator.RetryLater( const ADelayMs: Cardinal );
begin

  if ( FWindow <> 0 ) and ( SetTimer( FWindow, cRetryTimer, ADelayMs, nil ) = 0 ) then RaiseLastOSError;

end;

procedure TOTAWatchEvaluator.StopRetry;
begin

  if FWindow <> 0 then KillTimer( FWindow, cRetryTimer );

end;

procedure TOTAWatchEvaluator.WindowProc( var AMessage: TMessage );
begin

  var bRetry        := ( AMessage.Msg = WM_TIMER ) and ( AMessage.WParam = cRetryTimer );
  if not bRetry and ( AMessage.Msg <> cWatchStateMessage ) and ( AMessage.Msg <> cWatchFollowMessage ) and
    ( AMessage.Msg <> cWatchCompletedMessage ) then
  begin
    AMessage.Result := DefWindowProc( FWindow, AMessage.Msg, AMessage.WParam, AMessage.LParam );
    Exit;
  end;

  // Kept alive to the end, and each handler copied: the run can shut the feature down, and let go of this evaluator,
  // while it goes on
  var intfKeep      : IWatchEvaluator := Self;
  try
    if bRetry then
    begin
      // Once only
      StopRetry;
      var pRetry    := FOnRetry;
      if Assigned( pRetry ) then pRetry( );
    end
    else if AMessage.Msg = cWatchStateMessage then
    begin
      var pState    := FOnState;
      if Assigned( pState ) then pState( TWatchDebugState( AMessage.WParam ), Cardinal( AMessage.LParam ) );
    end
    else if AMessage.Msg = cWatchFollowMessage then
    begin
      var pFollow   := FOnFollow;
      if Assigned( pFollow ) then pFollow( );
    end
    else
      DeliverCompletion;
  except
    // AllocateHWnd's window has no handler of its own: the exception would unwind through the message loop that sent
    // this, which can be the debugger's, inside another evaluation
    Application.HandleException( Self );
  end;

end;

procedure TOTAWatchEvaluator.DeliverCompletion;
begin

  // Kept alive to the end: the run can shut the feature down, and let go of this evaluator, while it goes on
  var intfKeep      : IWatchEvaluator := Self;
  // A completion handed on for a wait that has since stopped finds no notifier: dropped
  if ( FNotifier = nil ) or not FNotifier.FLatch.Done or not Assigned( FOnCompleted ) then Exit;
  var sExpression   := FNotifier.FLatch.Expression;
  var sResult       := FNotifier.FLatch.Result;
  var iReturnCode   := FNotifier.FLatch.ReturnCode;
  // A getter that reached a breakpoint during a deferred evaluation leaves the process elsewhere too
  var bHalted       := EvaluationHalted( FWaitBefore, CurrentStopPlace, sResult, iReturnCode <> 0 );
  // A local copy: Shutdown clears the field while the run is inside it.  The run removes the notifier
  // ( StopAwaiting ) before it goes on
  var pCompleted    := FOnCompleted;
  pCompleted( sExpression, sResult, iReturnCode, bHalted );

end;

function TOTAWatchEvaluator.CanEvaluate( out AReason: string ): Boolean;
var
  intfDebugger      : IOTADebuggerServices;
  intfProcess       : IOTAProcess;
  intfThread        : IOTAThread;
begin

  Result            := False;
  AReason           := 'No process is being debugged: run the program in the debugger and pause it.';
  if not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then Exit;
  // One local per step: no hidden interface temporaries
  intfProcess       := intfDebugger.CurrentProcess;
  if intfProcess = nil then Exit;
  case DebugStateOf( intfProcess ) of
    wdsNoProcess:
      ;
    wdsRunning:
      AReason       := 'The process is running: the values are shown when it pauses.';
    wdsPaused:
      begin
        intfThread  := intfProcess.CurrentThread;
        if intfThread = nil then
          AReason   := 'The debugger has no current thread.'
        else
        begin
          AReason   := '';
          Result    := True;
        end;
      end;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'A process cannot be in debug state %d',
      [ Ord( DebugStateOf( intfProcess ) ) ] );
  end;

end;

function TOTAWatchEvaluator.Evaluate( const AExpression: string; out AText: string ): TWatchEvalOutcome;
var
  intfDebugger      : IOTADebuggerServices;
  intfProcess       : IOTAProcess;
  intfThread        : IOTAThread;
  bCanModify        : Boolean;
  iAddress          : TOTAAddress;
  iSize, iValue     : LongWord;
begin

  // Locals only, each step into its own ( a chained call such as CurrentProcess.CurrentThread keeps a hidden interface
  // temporary until the routine ends, where it could not be dropped below ), and only their ids kept: the IDE frees
  // its IOTAProcess and IOTAThread objects when the debug session ends, whatever references are left, so none may be
  // kept past the call ( Plus Pack 1.8.8: a kept IOTAThread released at shutdown corrupted the IDE's heap )
  if not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then
    raise EInvalidOpException.Create( 'Watch Property Groups evaluated with no debugger' );
  intfProcess       := intfDebugger.CurrentProcess;
  if intfProcess = nil then
    raise EInvalidOpException.Create( 'Watch Property Groups evaluated with no paused process' );
  intfThread        := intfProcess.CurrentThread;
  if intfThread = nil then
    raise EInvalidOpException.Create( 'Watch Property Groups evaluated with no current thread' );
  FLastThread       := TWatchThreadKey.Make( intfProcess.ProcessId, intfThread.OSThreadID );
  FHasLastThread    := True;
  FLastExpression   := AExpression;
  var rBefore       := StopPlaceOf( intfThread );
  FLastBefore       := rBefore;
  if Length( GEvaluateBuffer ) <> cEvaluateBufferChars then SetLength( GEvaluateBuffer, cEvaluateBufferChars );
  GEvaluateBuffer[ 0 ] := #0;

  // Side effects allowed: a property read through a getter is a call into the process.  The debugger pumps messages
  // during the call, so the session can end inside it ( Program Reset during a slow getter )
  var eResult       := intfThread.Evaluate( AExpression, PChar( GEvaluateBuffer ), Length( GEvaluateBuffer ),
    bCanModify, True, nil, iAddress, iSize, iValue );
  if not DebugThreadAlive( FLastThread ) then
  begin
    // The session ended during the evaluation, so the IDE has freed these objects: the references are dropped without
    // _Release ( a deliberate leak of a count on memory that is no longer ours ), never released
    Pointer( intfThread ) := nil;
    Pointer( intfProcess ) := nil;
    // FLastThread is kept: by it a process the user turned to meanwhile is told from the one that ended
    AText           := 'The process ended during the evaluation.';
    Exit( weoError );
  end;

  // Terminated whatever the debugger wrote, so the text never runs past the buffer
  GEvaluateBuffer[ High( GEvaluateBuffer ) ] := #0;
  // A value that fills the buffer was cut by the debugger: marked, so it is never taken for the whole value
  AText             := MarkIfCut( PChar( GEvaluateBuffer ), Length( GEvaluateBuffer ) );
  // An evaluation that answered at once but left the process elsewhere ( a getter reached a breakpoint ) is reported
  // as such, so the run stops evaluating there and does not evaluate again by itself
  if ( eResult in [ erOK, erError ] ) and EvaluationHalted( rBefore, CurrentStopPlace, AText, eResult = erError ) then
    Exit( weoHalted );
  case eResult of
    erOK:
      Result        := weoValue;
    erError:
      Result        := weoError;
    erDeferred:
      Result        := weoDeferred;
    erBusy:
      Result        := weoBusy;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown evaluate result %d', [ Ord( eResult ) ] );
  end;

end;

procedure TOTAWatchEvaluator.AwaitCompletion;
begin

  if not FHasLastThread or ( FWait <> nil ) then
    raise EInvalidOpException.Create( 'Watch Property Groups awaited a completion it cannot' );
  var intfThread    := FindDebugThread( FLastThread );
  if intfThread = nil then
    raise EWatchThreadGone.Create( 'The thread of the deferred evaluation has gone' );
  // Its fallback, for a completion that cannot be posted, runs the same path as the posted message
  var oNotifier     := TWatchThreadNotifier.Create( FWindow, FLastExpression, DeliverCompletion );
  var intfNotifier  : IOTAThreadNotifier := oNotifier;
  var iIndex        := intfThread.AddNotifier( intfNotifier );
  FNotifier         := oNotifier;
  FWaitKey          := FLastThread;
  FWaitBefore       := FLastBefore;
  FWaitGone         := False;
  FWait             := MakeWait( FLastThread, intfNotifier, iIndex );

end;

function TOTAWatchEvaluator.MakeWait( const AKey: TWatchThreadKey; const ANotifier: IOTAThreadNotifier;
  const AIndex: Integer ): TIndexedLifetime;
begin

  // The remover captures only the key ( this routine holds no thread for it to capture ) and looks the thread up again
  var rKey          := AKey;
  Result            := TIndexedLifetime.Create( ANotifier, AIndex,
    procedure( const AIndex: Integer )
    begin
      // A thread whose process has ended, or that the debugger no longer has, is not called
      if FWaitGone then Exit;
      var intfThread := FindDebugThread( rKey );
      if intfThread <> nil then intfThread.RemoveNotifier( AIndex );
    end );

end;

function TOTAWatchEvaluator.ProcessEnded( const AProcessId: Cardinal ): Boolean;
begin

  Result            := WaitEndsWithProcess( FWait <> nil, FWaitKey, AProcessId );
  if Result then FWaitGone := True;

end;

procedure TOTAWatchEvaluator.StopAwaiting;
begin

  if FNotifier <> nil then FNotifier.Detach;
  FNotifier         := nil;
  TIndexedLifetime.ReleaseAndNil( FWait );

end;

{ TWatchDebuggerNotifier }

constructor TWatchDebuggerNotifier.Create( const AOwner: TWatchPropertyGroupsConfig );
begin

  inherited Create;
  FOwner            := AOwner;

end;

procedure TWatchDebuggerNotifier.Detach;
begin

  FOwner            := nil;

end;

procedure TWatchDebuggerNotifier.Destroyed;
begin

  // Last statement: telling the feature can let go of the last reference to this object
  var oOwner        := FOwner;
  FOwner            := nil;
  if oOwner <> nil then oOwner.DebuggerDestroyed;

end;

procedure TWatchDebuggerNotifier.Report( const AProcess: IOTAProcess );
var
  intfDebugger      : IOTADebuggerServices;
  intfCurrent       : IOTAProcess;
begin

  if ( FOwner = nil ) or not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then Exit;
  intfCurrent       := intfDebugger.CurrentProcess;
  // Another process's state, while one is current, is not the window's
  if ( intfCurrent <> nil ) and ( AProcess <> nil ) and ( ( intfCurrent as IInterface ) <> ( AProcess as IInterface ) )
    then Exit;
  if AProcess = nil then
    FOwner.DebugStateReported( DebugStateOf( intfCurrent ) )
  else
    FOwner.DebugStateReported( DebugStateOf( AProcess ) );

end;

procedure TWatchDebuggerNotifier.ProcessCreated( const Process: IOTAProcess );
begin

  // Its first pause is reported as a state change

end;

procedure TWatchDebuggerNotifier.ProcessDestroyed( const Process: IOTAProcess );
var
  intfDebugger      : IOTADebuggerServices;
  intfCurrent       : IOTAProcess;
begin

  if FOwner = nil then Exit;
  // Whichever process is current: a wait on this one's threads ends with it
  FOwner.ProcessEndedReported( Process.ProcessId );
  if ( FOwner = nil ) or not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then Exit;
  intfCurrent       := intfDebugger.CurrentProcess;
  if ( intfCurrent = nil ) or ( ( intfCurrent as IInterface ) = ( Process as IInterface ) ) then
    FOwner.DebugStateReported( wdsNoProcess );

end;

procedure TWatchDebuggerNotifier.BreakpointAdded( const Breakpoint: IOTABreakpoint );
begin

  // Not followed

end;

procedure TWatchDebuggerNotifier.BreakpointDeleted( const Breakpoint: IOTABreakpoint );
begin

  // Not followed

end;

procedure TWatchDebuggerNotifier.BreakpointChanged( const Breakpoint: IOTABreakpoint );
begin

  // Not followed

end;

procedure TWatchDebuggerNotifier.CurrentProcessChanged( const Process: IOTAProcess );
begin

  if FOwner <> nil then FOwner.DebugStateReported( DebugStateOf( Process ) );

end;

procedure TWatchDebuggerNotifier.ProcessStateChanged( const Process: IOTAProcess );
begin

  Report( Process );

end;

function TWatchDebuggerNotifier.BeforeProgramLaunch( const Project: IOTAProject ): Boolean;
begin

  Result            := True;

end;

procedure TWatchDebuggerNotifier.ProcessMemoryChanged;
begin

  if FOwner <> nil then FOwner.DebugStateReported( wdsMemoryChanged );

end;

{ TWatchGroupsBinding }

constructor TWatchGroupsBinding.Create( const AOwner: TWatchPropertyGroupsConfig );
begin

  inherited Create;
  FOwner            := AOwner;

end;

procedure TWatchGroupsBinding.Detach;
begin

  FOwner            := nil;

end;

procedure TWatchGroupsBinding.BindKeyboard( const BindingServices: IOTAKeyBindingServices );
begin

  if FOwner = nil then Exit;
  var iKey          := FOwner.BindableShortCut;
  if iKey <> scNone then BindingServices.AddKeyBinding( [ iKey ], ShowKey, nil );

end;

procedure TWatchGroupsBinding.ShowKey( const Context: IOTAKeyContext; KeyCode: TShortCut;
  var BindingResult: TKeyBindingResult );
begin

  BindingResult     := krUnhandled;
  if ( FOwner = nil ) or ( FOwner.BindableShortCut = scNone ) or ( FOwner.BindableShortCut <> KeyCode ) then Exit;
  if KeyFaults.Run( 'Watch Property Groups',
    function: Boolean
    begin
      Result        := FOwner.ExecuteShow;
    end ) then
    BindingResult   := krHandled;

end;

procedure TWatchGroupsBinding.Destroyed;
begin

  // Last statement: telling the feature can let go of the last reference to this object
  var oOwner        := FOwner;
  FOwner            := nil;
  if oOwner <> nil then oOwner.BindingDestroyed;

end;

function TWatchGroupsBinding.GetBindingType: TBindingType;
begin

  Result            := btPartial;

end;

function TWatchGroupsBinding.GetDisplayName: string;
begin

  Result            := 'DDevExtensions Watch Property Groups';

end;

function TWatchGroupsBinding.GetName: string;
begin

  Result            := 'DDevExtensions.WatchPropertyGroups';

end;

{ TWatchGroupsDockable }

constructor TWatchGroupsDockable.Create( const AOwner: TWatchPropertyGroupsConfig );
begin

  FOwner            := AOwner;
  // Registers itself
  inherited Create;

end;

procedure TWatchGroupsDockable.Detach;
begin

  FOwner            := nil;

end;

procedure TWatchGroupsDockable.FrameCreated( AFrame: TCustomFrame );
begin

  inherited FrameCreated( AFrame );
  if FOwner <> nil then FOwner.FrameCreatedByIDE( AFrame );

end;

function TWatchGroupsDockable.GetCaption: string;
begin

  Result            := cWindowCaption;

end;

function TWatchGroupsDockable.GetFrameClass: TCustomFrameClass;
begin

  Result            := TWatchPropertyGroupsFrame;

end;

function TWatchGroupsDockable.GetIdentifier: string;
begin

  Result            := cDockableIdentifier;

end;

{ TWatchPropertyGroupsConfig }

constructor TWatchPropertyGroupsConfig.Create;
begin

  inherited Create( AppDataDirectory + '\WatchPropertyGroups.xml', cWatchSettingsNode );
  // A raise here runs the destructor, which takes out whatever was made
  var oEvaluator    := TOTAWatchEvaluator.Create(
    procedure( AExpression, AResult: string; AReturnCode: Integer; AHalted: Boolean )
    begin
      if not FShutDown then FRun.Completed( AExpression, AResult, AReturnCode, AHalted );
    end,
    procedure( AState: TWatchDebugState; AEpoch: Cardinal )
    begin
      if not FShutDown then FRun.QueuedStateChanged( AState, AEpoch );
    end,
    function: Boolean
    begin
      // Asked of Windows: the frame's own Showing stays True when its window closes or another tab is chosen
      Result        := ( FFrame <> nil ) and FFrame.HandleAllocated and IsWindowVisible( FFrame.Handle );
    end,
    procedure
    begin
      if not FShutDown then FRun.Retry;
    end,
    procedure
    begin
      if not FShutDown then FollowShownGroup;
    end );
  FEvaluatorObject  := oEvaluator;
  FEvaluator        := oEvaluator;
  FRun              := TWatchGroupRun.Create( FEvaluator, RunChanged );
  // Registered now, inside InitWizard, so a desktop that holds the window can restore it
  RegisterDockable;

end;

destructor TWatchPropertyGroupsConfig.Destroy;
begin

  FShutDown         := True;
  try
    try
      try
        // Normally done by the late loader already; taken out here too if it was not
        UninstallLate;
      finally
        // The wait for a completion first: its notifier is on a debugger thread
        if FRun <> nil then FRun.Cancel;
      end;
    finally
      try
        if FEvaluatorObject <> nil then TOTAWatchEvaluator( FEvaluatorObject ).Shutdown;
      finally
        // UnregisterDockableForm frees the form the IDE made for the registration, docked or floating, and with it
        // the frame; the frame is detached first, so it tells nobody
        if FFrame <> nil then FFrame.Detach;
        FFrame      := nil;
        var oDockable := FDockable;
        FDockable   := nil;
        try
          if oDockable <> nil then
          begin
            oDockable.Detach;
            oDockable.Unregister;
          end;
        finally
          FDockableIntf := nil;
        end;
      end;
    end;
  finally
    // Freed now, or, when the IDE shut the feature down inside one of its evaluations, as that evaluation unwinds
    TWatchGroupRun.ReleaseWhenIdle( FRun );
    FEvaluatorObject := nil;
    FEvaluator      := nil;
    inherited Destroy;
  end;

end;

procedure TWatchPropertyGroupsConfig.Init;
begin

  inherited Init;
  FStore            := TWatchGroupStore.FromText( '' );
  FStoredText       := '';
  FEditWidth        := cDefaultEditWidth;
  FEditHeight       := cDefaultEditHeight;
  // No default: XE Plus Pack's Ctrl+Shift+W is CnPack's Create a Snapshot ( plan section 3, Shortcut clashes )
  FShortCut         := scNone;

end;

procedure TWatchPropertyGroupsConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin

  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FViewItem then FViewItem := nil;
    if AComponent = FToolsItem then FToolsItem := nil;
  end;

end;

function TWatchPropertyGroupsConfig.GetGroupsText: string;
begin

  Result            := FStore.Text;

end;

procedure TWatchPropertyGroupsConfig.SetGroupsText( const AValue: string );
begin

  FStore            := TWatchGroupStore.FromText( AValue );
  FStoredText       := AValue;

end;

procedure TWatchPropertyGroupsConfig.RegisterDockable;
begin

  if FShutDown or ( FDockable <> nil ) then Exit;
  var oDockable     := TWatchGroupsDockable.Create( Self );
  FDockable         := oDockable;
  FDockableIntf     := oDockable;

end;

procedure TWatchPropertyGroupsConfig.InstallLate;
begin

  if FShutDown or ( FActions <> nil ) then Exit;
  RegisterDebugger;
  InstallMenus;
  ApplySettings;

end;

procedure TWatchPropertyGroupsConfig.UninstallLate;
begin

  try
    try
      // The binding first, so no key reaches an action being taken out
      UnregisterBinding;
    finally
      RemoveMenus;
    end;
  finally
    UnregisterDebugger;
  end;

end;

procedure TWatchPropertyGroupsConfig.RegisterDebugger;
var
  intfDebugger      : IOTADebuggerServices;
begin

  if not Supports( BorlandIDEServices, IOTADebuggerServices, intfDebugger ) then
    raise ENotSupportedException.Create( 'Watch Property Groups: the IDE has no debugger services' );
  var oNotifier     := TWatchDebuggerNotifier.Create( Self );
  var intfNotifier  : IOTADebuggerNotifier := oNotifier;
  // The service is looked up again when removing, not held from here ( Plus Pack 1.8.8: removed from the debugger
  // services that returned the index, never another service )
  FDebugger         := TIndexedLifetime.Create( intfNotifier, intfDebugger.AddNotifier( intfNotifier ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTADebuggerServices ).RemoveNotifier( AIndex );
    end );
  FDebuggerObject   := oNotifier;

end;

procedure TWatchPropertyGroupsConfig.UnregisterDebugger;
begin

  if FDebuggerObject <> nil then TWatchDebuggerNotifier( FDebuggerObject ).Detach;
  FDebuggerObject   := nil;
  TIndexedLifetime.ReleaseAndNil( FDebugger );

end;

procedure TWatchPropertyGroupsConfig.DebuggerDestroyed;
begin

  FDebuggerObject   := nil;
  if FDebugger <> nil then FDebugger.Abandon;

end;

procedure TWatchPropertyGroupsConfig.InstallMenus;
var
  intfServices      : INTAServices;
begin

  FActions          := TActionList.Create( nil );
  FShowAction       := TAction.Create( FActions );
  FShowAction.Caption := cWindowCaption;
  FShowAction.Hint  := 'Show the values of a group of properties of one object while debugging';
  FShowAction.Category := 'DDevExtensions';
  FShowAction.OnExecute := ShowExecute;
  FShowAction.ActionList := FActions;

  // Tools > DDevExtensions > Debugger first: it needs no IDE anchor.  The DDevExtensions menu is made before the late
  // loaders run
  var oGroup        := DDevExtensionsMenuGroup( mgDebugger );
  if oGroup = nil then
    NoteInMessages( 'Watch Property Groups: the Tools > DDevExtensions menu was not found, so Tools > DDevExtensions ' +
      '> Debugger > Watch Property Groups is left out.  View > Debug Windows opens the window.' )
  else
  begin
    FToolsItem      := TMenuItem.Create( nil );
    FToolsItem.FreeNotification( Self );
    FToolsItem.Action := FShowAction;
    oGroup.Add( FToolsItem );
  end;

  // View > Debug Windows > Watch Property Groups, after Watches; left out, and said, when Watches cannot be found
  if not Supports( BorlandIDEServices, INTAServices, intfServices ) or
    ( FindMenuItem( cWatchesMenuItemName ) = nil ) then
  begin
    NoteInMessages( 'Watch Property Groups: the IDE''s View > Debug Windows > Watches item was not found, so View > ' +
      'Debug Windows > Watch Property Groups is left out.  Tools > DDevExtensions > Debugger opens the window.' );
    Exit;
  end;
  FViewItem         := TMenuItem.Create( nil );
  FViewItem.FreeNotification( Self );
  FViewItem.Action  := FShowAction;
  intfServices.AddActionMenu( cWatchesMenuItemName, FShowAction, FViewItem, True, False );

end;

procedure TWatchPropertyGroupsConfig.RemoveMenus;
begin

  try
    // Freeing the items takes them out of their menus ( the Debugger group goes too when this was its last item )
    DDevExtensionsMenuRemove( FToolsItem );
  finally
    FreeAndNil( FViewItem );
    // The list frees its action
    FShowAction     := nil;
    FreeAndNil( FActions );
  end;

end;

function TWatchPropertyGroupsConfig.BindableShortCut: TShortCut;
begin

  if ( FShortCut <> scNone ) and IsUsableShortCut( FShortCut ) then
    Result          := FShortCut
  else
    Result          := scNone;

end;

procedure TWatchPropertyGroupsConfig.ApplySettings;
begin

  // The action's shortcut is its menu items': the IDE's main menu runs it from any window it sees keys for
  if FShowAction <> nil then FShowAction.ShortCut := BindableShortCut;
  // The code editor swallows such chords before the menu: the same key bound there too
  UnregisterBinding;
  if ( BindableShortCut <> scNone ) and ( FActions <> nil ) then RegisterBinding;

end;

procedure TWatchPropertyGroupsConfig.RegisterBinding;
var
  intfKeyboard      : IOTAKeyboardServices;
begin

  if not Supports( BorlandIDEServices, IOTAKeyboardServices, intfKeyboard ) then
    raise ENotSupportedException.Create( 'Watch Property Groups: the IDE has no keyboard services' );
  var oBinding      := TWatchGroupsBinding.Create( Self );
  var intfBinding   : IOTAKeyboardBinding := oBinding;
  // The service is looked up again when removing, not held from here
  FBinding          := TIndexedLifetime.Create( intfBinding, intfKeyboard.AddKeyboardBinding( intfBinding ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAKeyboardServices ).RemoveKeyboardBinding( AIndex );
    end );
  FBindingObject    := oBinding;

end;

procedure TWatchPropertyGroupsConfig.UnregisterBinding;
begin

  if FBindingObject <> nil then TWatchGroupsBinding( FBindingObject ).Detach;
  FBindingObject    := nil;
  TIndexedLifetime.ReleaseAndNil( FBinding );

end;

procedure TWatchPropertyGroupsConfig.BindingDestroyed;
begin

  FBindingObject    := nil;
  if FBinding <> nil then FBinding.Abandon;

end;

function TWatchPropertyGroupsConfig.ExecuteShow: Boolean;
begin

  // TCustomAction.Execute runs OnUpdate first and the handler only when enabled, as the menu does
  Result            := ( FShowAction <> nil ) and FShowAction.Execute;

end;

procedure TWatchPropertyGroupsConfig.ShowExecute( Sender: TObject );
begin

  ShowWindow;

end;

procedure TWatchPropertyGroupsConfig.ShowWindow;
begin

  if FShutDown or ( FDockable = nil ) then Exit;
  // Read before the window takes the focus from the editor
  var sSelection    := EditorSelection;
  if FFrame = nil then FDockable.OpenWindow;
  if FFrame = nil then
    raise EInvalidOpException.Create( 'The IDE did not make the Watch Property Groups window' );
  var oForm         := GetParentForm( FFrame, False );
  if oForm <> nil then oForm.Show;
  if sSelection <> '' then FFrame.ObjectText := sSelection;
  FFrame.FocusObject;

end;

procedure TWatchPropertyGroupsConfig.FrameCreatedByIDE( AFrame: TCustomFrame );
begin

  if FShutDown then Exit;
  FFrame            := AFrame as TWatchPropertyGroupsFrame;
  FFrame.Attach( Self, ApplyIDETheme );
  FFrame.ShowGroups( FStore.Groups, '' );
  RunChanged;

end;

procedure TWatchPropertyGroupsConfig.FrameDestroyed( const AFrame: TObject );
begin

  if AFrame = FFrame then FFrame := nil;

end;

procedure TWatchPropertyGroupsConfig.DebugStateReported( const AState: TWatchDebugState );
begin

  if FShutDown then Exit;
  // The process ending is taken at once, so a completion wait is removed from its thread while the thread still
  // exists; running and paused are posted, so nothing is evaluated inside the debugger's notification
  if AState = wdsNoProcess then
    FRun.DebugStateChanged( AState )
  else
    TOTAWatchEvaluator( FEvaluatorObject ).PostState( AState, FRun.Epoch );

end;

procedure TWatchPropertyGroupsConfig.ProcessEndedReported( const AProcessId: Cardinal );
begin

  // A wait on the ended process is abandoned even when another process is current
  if not FShutDown and TOTAWatchEvaluator( FEvaluatorObject ).ProcessEnded( AProcessId ) then
    FRun.DebugStateChanged( wdsNoProcess );

end;

procedure TWatchPropertyGroupsConfig.RunChanged;
begin

  if ( FFrame = nil ) or ( FRun = nil ) then Exit;
  var sStatus       := FRun.Status;
  // An unreadable store stays in view: the groups listed are none of the user's
  if not FStore.CanChange then
    sStatus         := Trim( 'The stored groups cannot be read, so none can be changed: ' + FStore.Problem + '.  ' +
      StoreRepairText + '  ' + sStatus );
  FFrame.ShowRun( FRun.GroupName, FRun.Rows, sStatus, FRun.Busy );

end;

procedure TWatchPropertyGroupsConfig.CheckIndex( const AIndex: Integer );
begin

  if ( AIndex < 0 ) or ( AIndex > High( FStore.Groups ) ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'No watch property group %d', [ AIndex ] );

end;

procedure TWatchPropertyGroupsConfig.ShowGroup( const AObject: string; const AIndex: Integer );
begin

  if FShutDown then Exit;
  CheckIndex( AIndex );
  var rGroup        := FStore.Groups[ AIndex ];
  FShownObject      := AObject;
  FRun.Show( rGroup.Name, BuildWatchExpressions( AObject, rGroup.Properties ) );

end;

procedure TWatchPropertyGroupsConfig.RefreshValues;
begin

  if not FShutDown then FRun.Refresh;

end;

function TWatchPropertyGroupsConfig.StoreRepairText: string;
begin

  // Every IDE closed first: the stored text is written back unchanged whenever DDevExtensions saves its settings
  Result            := Format( 'To repair them, close every IDE, open %s, and in its WatchPropertyGroups node edit the ' +
    'Groups value as the reason says ( or delete the value to start with no groups ), then start the IDE again.',
    [ ConfigurationFileName ] );

end;

function TWatchPropertyGroupsConfig.StoreRefused: Boolean;
begin

  Result            := not FStore.CanChange;
  if Result then
    WatchMessageBox( 'DDevExtensions cannot read the stored watch property groups, so it changes none of them:' +
      sLineBreak + sLineBreak + FStore.Problem + '.' + sLineBreak + sLineBreak + StoreRepairText, mtError, [ mbOK ],
      mbOK, ApplyIDETheme );

end;

procedure TWatchPropertyGroupsConfig.SaveSettings;

  // Says why the settings file could not be written
  procedure Tell( const AError: Exception );
  begin

    WatchMessageBox( 'Watch Property Groups could not save its settings: ' + AError.Message, mtError, [ mbOK ], mbOK,
      ApplyIDETheme );

  end;

begin

  try
    Save;
    if not Configuration.SavesBlocked then FStoredText := FStore.Text;
  except
    // The settings file: read-only, locked or gone.  Anything else is a defect and reaches the IDE
    on E: EInOutError do Tell( E );
    on E: EStreamError do Tell( E );
    on E: EOSError do Tell( E );
    // MSXML writes the file, and its failures arrive as this
    on E: EOleError do Tell( E );
  end;

end;

procedure TWatchPropertyGroupsConfig.StoreGroups( const AGroups: TWatchPropertyGroups; const ASelect: string );
begin

  FStore.Replace( AGroups );
  // The groups have changed even when the save fails, so the lists show them either way
  try
    FStoring        := True;
    try
      SaveSettings;
    finally
      FStoring      := False;
    end;
  finally
    ListGroups( ASelect );
    TellNotSavedOnce;
    FollowShownGroup;
  end;

end;

procedure TWatchPropertyGroupsConfig.TellNotSavedOnce;
begin

  if FToldNotSaved or not Configuration.SavesBlocked then Exit;
  FToldNotSaved     := True;
  WatchMessageBox( 'The changed watch property groups are in use now, and are lost when the IDE closes: DDevExtensions ' +
    'saves no settings until the IDE is restarted.', mtWarning, [ mbOK ], mbOK, ApplyIDETheme );

end;

procedure TWatchPropertyGroupsConfig.ListGroups( const ASelect: string );
begin

  if FFrame <> nil then FFrame.ShowGroups( FStore.Groups, ASelect );

end;

procedure TWatchPropertyGroupsConfig.FollowShownGroup;
begin

  if FShutDown or ( FRun = nil ) or not FStore.CanChange or ( FRun.GroupName = '' ) then Exit;
  // A group deleted, here or in the other IDE, is evaluated no more; one edited is shown as it is now
  var iShown        := IndexOfGroup( FStore.Groups, FRun.GroupName );
  if iShown < 0 then
    FRun.Clear
  else
    FRun.Follow( BuildWatchExpressions( FShownObject, FStore.Groups[ iShown ].Properties ) );

end;

procedure TWatchPropertyGroupsConfig.TakeStoredGroups;
begin

  // With saving blocked this session's groups live in memory only, and the file is not to be trusted
  if Configuration.SavesBlocked then Exit;
  var sText         : string;
  if not ReadStoredGroupsText( Configuration.Filename, sText ) or ( sText = FStoredText ) then Exit;
  var rStore        := MergedGroupStore( FStoredText, FStore, sText );
  FStoredText       := sText;
  Configuration.RecordTaken( RootNodeName,
    procedure( Node: IXmlNode )
    begin
      TConfiguration.GetNode( Node, 'Groups' ).NodeValue := sText;
    end,
    procedure( Node: IXmlNode )
    begin
      TConfiguration.GetNode( Node, 'Groups' ).NodeValue := rStore.Text;
    end );
  if rStore.Text = FStore.Text then Exit;
  FStore            := rStore;
  ListGroups( '' );
  // Posted: this runs inside a save of the settings, or before a change is applied, and an evaluation lets both the
  // debugged program and other messages in
  if FEvaluatorObject <> nil then TOTAWatchEvaluator( FEvaluatorObject ).PostFollow;

end;

procedure TWatchPropertyGroupsConfig.SaveToXml( Node: IXmlNode );
begin

  if not FStoring then
    try
      TakeStoredGroups;
    except
      // The save that follows cannot merge with such a file either, and notes it the same way
      on E: EInOutError do
        OutputDebugString( PChar( 'WatchPropertyGroups: the groups were saved as this IDE last read them - ' +
          E.Message ) );
    end;
  inherited SaveToXml( Node );

end;

function TWatchPropertyGroupsConfig.ReadyToChange: Boolean;
begin

  try
    TakeStoredGroups;
  except
    on E: EInOutError do
    begin
      WatchMessageBox( 'Watch Property Groups changed nothing, because another IDE may have changed the groups and ' +
        'they could not be read again: ' + E.Message, mtError, [ mbOK ], mbOK, ApplyIDETheme );
      Exit( False );
    end;
  end;
  Result            := not StoreRefused;

end;

procedure TWatchPropertyGroupsConfig.RunEditDialog( const AIndex: Integer );
var
  rGroup, rStored   : TWatchPropertyGroup;
begin

  if FShutDown or StoreRefused then Exit;
  if AIndex >= 0 then
  begin
    CheckIndex( AIndex );
    var sName       := FStore.Groups[ AIndex ].Name;
    // The other IDE's changes are taken in first, so the edit starts from the group as it is stored now
    if not ReadyToChange or FShutDown then Exit;
    var iGroup      := IndexOfGroup( FStore.Groups, sName );
    if iGroup < 0 then
    begin
      WatchMessageBox( Format( 'Another IDE has deleted the group %s.', [ sName ] ), mtInformation, [ mbOK ], mbOK,
        ApplyIDETheme );
      Exit;
    end;
    rGroup          := FStore.Groups[ iGroup ];
  end
  else
    rGroup          := TWatchPropertyGroup.New( '', [ ] );
  // The group is known by its name from here on: the other IDE can change the groups while the dialog is open
  var sOriginal     := rGroup.Name;
  var rBefore       := rGroup;

  var iWidth        := FEditWidth;
  var iHeight       := FEditHeight;
  ClampEditSize( iWidth, iHeight );
  // Until the group can be stored, or the user cancels: the dialog opens again with what was typed
  var bEdit         := True;
  while True do
  begin
    if bEdit then
    begin
      var bAccepted := TWatchGroupEditForm.Execute( rGroup, sOriginal, FStore.Groups, iWidth, iHeight, ApplyIDETheme );
      // The feature may have shut down while the dialog, or a box below, was open ( the IDE closing behind it )
      if FShutDown then Exit;
      FEditWidth    := iWidth;
      FEditHeight   := iHeight;
      if not bAccepted then
      begin
        SaveSettings;
        Exit;
      end;
    end;
    bEdit           := True;

    var bReady      := ReadyToChange;
    if FShutDown then Exit;
    if not bReady then Continue;
    // The name checked again, against what the other IDE stored meanwhile
    if GroupNameProblem( rGroup.Name, sOriginal, FStore.Groups ) <> '' then
    begin
      WatchMessageBox( Format( 'Another IDE has stored a group named %s meanwhile: give this one another name.',
        [ rGroup.Name ] ), mtWarning, [ mbOK ], mbOK, ApplyIDETheme );
      if FShutDown then Exit;
      Continue;
    end;
    if not EditUndoesStored( FStore.Groups, rBefore, rGroup, rStored ) then Break;
    var bReplace    := WatchMessageBox( Format( 'Another IDE has changed the group %s while you were editing it.  It now ' +
      'holds:', [ rStored.Name ] ) + sLineBreak + sLineBreak + string.Join( ', ', rStored.Properties ) + sLineBreak +
      sLineBreak + 'Replace it with yours?  No takes you back to your changes.', mtWarning, [ mbYes, mbNo ], mbNo,
      ApplyIDETheme ) = mrYes;
    if FShutDown then Exit;
    if bReplace then
    begin
      // Agreed for the group as shown: the stored groups are read once more, as they can have changed behind the box
      rBefore       := rStored;
      bEdit         := False;
    end;
  end;
  // A group renamed while its values are shown is followed under its new name
  if ( sOriginal <> '' ) and SameText( FRun.GroupName, sOriginal ) then FRun.Rename( rGroup.Name );
  StoreGroups( WithGroup( FStore.Groups, sOriginal, rGroup ), rGroup.Name );

end;

procedure TWatchPropertyGroupsConfig.NewGroup;
begin

  RunEditDialog( -1 );

end;

procedure TWatchPropertyGroupsConfig.EditGroup( const AIndex: Integer );
begin

  RunEditDialog( AIndex );

end;

procedure TWatchPropertyGroupsConfig.DeleteGroup( const AName: string );
begin

  if FShutDown or StoreRefused then Exit;
  // The other IDE's change is taken in here: the group can have gone with it
  if not ReadyToChange or FShutDown or ( IndexOfGroup( FStore.Groups, AName ) < 0 ) then Exit;
  StoreGroups( WithoutGroup( FStore.Groups, AName ), '' );

end;

end.
