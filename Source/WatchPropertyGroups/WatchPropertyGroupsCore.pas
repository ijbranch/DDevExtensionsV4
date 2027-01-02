{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Watch Property Groups, by Jeremy North         *}
{* ( JED Software ).  Written anew for Plus Pack ( PP.WatchPropertyGroups,    *}
{* 1.8.8 ), a later project, and moved here in 4.10.4; no code of XE Plus     *}
{* Pack's is used.                                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Watch Property Groups without the IDE: the groups and the text they are stored as, the expressions a group gives,
/// the text each evaluation result is shown as, and the run that evaluates a group one expression at a time, waiting
/// for a deferred one.  The feature unit ( <c>WatchPropertyGroups</c> ) supplies the IDE's evaluator; the tests supply
/// a fake one.
/// </summary>
unit WatchPropertyGroupsCore;

interface

uses
  System.SysUtils, System.Classes;

const
  /// <summary>The feature's node in the settings file.</summary>
  cWatchSettingsNode = 'WatchPropertyGroups';
  /// <summary>How many times running a row asks a busy debugger before the run gives up.</summary>
  cWatchBusyTries   = 10;
  /// <summary>How long until a busy debugger, or a window that cannot be seen, is looked at again, in milliseconds.
  /// </summary>
  cWatchRetryMs     = 200;
  /// <summary>How many looks at a hidden window come <c>cWatchRetryMs</c> apart before they slow down.</summary>
  cWatchQuickLooks  = 10;
  /// <summary>How long until a window that stays hidden is looked at again, in milliseconds: the longest its values can
  /// be late once it is shown.</summary>
  cWatchSlowRetryMs = 1000;
  /// <summary>The object watched when the object box is blank ( XE Plus Pack's rule ).</summary>
  cDefaultWatchObject = 'Self';
  /// <summary>The Modify Property Group dialog's client width when none is stored.</summary>
  cDefaultEditWidth = 420;
  /// <summary>The Modify Property Group dialog's client height when none is stored.</summary>
  cDefaultEditHeight = 320;
  /// <summary>The smallest client width the Modify Property Group dialog is given.</summary>
  cMinEditWidth     = 300;
  /// <summary>The smallest client height the Modify Property Group dialog is given.</summary>
  cMinEditHeight    = 240;
  /// <summary>The largest client width or height the Modify Property Group dialog is given from a stored value.
  /// </summary>
  cMaxEditSize      = 4000;
  /// <summary>The words the Win64 debugger uses when an evaluation's interruption left the process where it stopped
  /// ( seen in Plus Pack's live test, 2026-12-12 ).</summary>
  cWatchLeftInterruptedText = 'left at the point where it was interrupted';
  /// <summary>Appended to a value the debugger wrote up to the end of the evaluation buffer, so a cut value is never
  /// taken for the whole one.</summary>
  cWatchCutMarker   = ' '#$2026'(cut)';

type
  /// <summary>The stored groups cannot be read: not JSON, not the expected shape, or two groups of one name; or they
  /// were to be changed while they cannot be read.</summary>
  EWatchGroupStoreError = class( Exception );

  /// <summary>The thread a deferred evaluation was made on has gone ( its process ended ), so its completion cannot be
  /// awaited.  Raised by <c>IWatchEvaluator.AwaitCompletion</c>; the run catches it and shows the row as ended.
  /// </summary>
  EWatchThreadGone = class( Exception );

  /// <summary>Takes the one completion a deferred evaluation is awaiting from the completions the debugger reports on
  /// its thread.  The IDE's Watches pane, tooltips and Evaluate/Modify complete on the same thread, so a completion
  /// for another expression is ignored and the latch stays armed for the awaited one.</summary>
  TWatchCompletionLatch = record
  private
    /// <summary>True between <c>Arm</c> and <c>Disarm</c>.</summary>
    FArmed: Boolean;
    /// <summary>True once the awaited completion was taken and handed on ( <c>Seal</c> ).</summary>
    FDone: Boolean;
    /// <summary>The expression whose completion is awaited.</summary>
    FAwaited: string;
    /// <summary>The expression the taken completion named.</summary>
    FExpression: string;
    /// <summary>The value, or the debugger's reason.</summary>
    FResult: string;
    /// <summary>0 when the evaluation succeeded.</summary>
    FReturnCode: Integer;
  public
    /// <summary>Starts awaiting one expression's completion; anything taken before is forgotten.</summary>
    /// <param name="AAwaited">The expression whose evaluation was deferred.</param>
    procedure Arm( const AAwaited: string );
    /// <summary>Stops awaiting: every later completion is ignored.</summary>
    procedure Disarm;
    /// <summary>Offers a completion.  It is taken ( its values kept ) only while armed, before one was sealed, and when
    /// it names the awaited expression ( <c>SameWatchExpression</c> ).</summary>
    /// <param name="AExpression">The expression the completion names.</param>
    /// <param name="AResult">The value, or the debugger's reason.</param>
    /// <param name="AReturnCode">0 when the evaluation succeeded.</param>
    /// <returns>True when taken: the caller hands it on, then calls <c>Seal</c>.</returns>
    function Offer( const AExpression, AResult: string; const AReturnCode: Integer ): Boolean;
    /// <summary>Marks the taken completion handed on: no later one is taken.</summary>
    procedure Seal;
    /// <summary>True once a completion was taken and handed on.</summary>
    property Done: Boolean read FDone;
    /// <summary>The expression the taken completion named.</summary>
    property Expression: string read FExpression;
    /// <summary>The value, or the debugger's reason.</summary>
    property Result: string read FResult;
    /// <summary>0 when the evaluation succeeded.</summary>
    property ReturnCode: Integer read FReturnCode;
  end;

  /// <summary>A named list of property names, each watched on the object the user names.</summary>
  TWatchPropertyGroup = record
    /// <summary>The group's name, unique among the groups ( case-insensitive ) and never blank.</summary>
    Name: string;
    /// <summary>The property names, trimmed, none blank and none twice ( case-insensitive ), in the order given.
    /// </summary>
    Properties: TArray<string>;
    /// <summary>Makes a group.</summary>
    /// <param name="AName">The name.</param>
    /// <param name="AProperties">The property names.</param>
    /// <returns>The group.</returns>
    class function New( const AName: string; const AProperties: TArray<string> ): TWatchPropertyGroup; static;
  end;

  /// <summary>The groups, in the order the window lists them.</summary>
  TWatchPropertyGroups = TArray<TWatchPropertyGroup>;

  /// <summary>The groups as they are stored: the text kept in DDevExtensions' settings file, and the groups read from
  /// it.  Text that cannot be read is kept as it is and refuses every change, so a later save never replaces the
  /// user's groups with fewer.</summary>
  TWatchGroupStore = record
  private
    /// <summary>The stored text: what was read, or the groups last written.</summary>
    FText: string;
    /// <summary>The groups read from <c>FText</c>; none while it cannot be read.</summary>
    FGroups: TWatchPropertyGroups;
    /// <summary>Why <c>FText</c> cannot be read; empty when it can.</summary>
    FProblem: string;
  public
    /// <summary>Reads stored text.  Never raises: text that cannot be read gives no groups and a problem, and is kept
    /// to be written back unchanged.</summary>
    /// <param name="AText">The stored text; empty for none.</param>
    /// <returns>The store.</returns>
    class function FromText( const AText: string ): TWatchGroupStore; static;
    /// <summary>Replaces the groups, and the text with theirs.</summary>
    /// <param name="AGroups">The groups.</param>
    /// <exception cref="EWatchGroupStoreError">The stored text cannot be read, so nothing may replace it.</exception>
    procedure Replace( const AGroups: TWatchPropertyGroups );
    /// <summary>True when the stored text can be read, so the groups can be changed.</summary>
    /// <returns>True when there is no problem.</returns>
    function CanChange: Boolean;
    /// <summary>The text to store.</summary>
    property Text: string read FText;
    /// <summary>The groups.</summary>
    property Groups: TWatchPropertyGroups read FGroups;
    /// <summary>Why the stored text cannot be read; empty when it can.</summary>
    property Problem: string read FProblem;
  end;

  /// <summary>What the debugger did with one expression.</summary>
  TWatchEvalOutcome = (
    /// <summary>Evaluated; the text is the value.</summary>
    weoValue,
    /// <summary>Not evaluated; the text is the debugger's reason, possibly empty.</summary>
    weoError,
    /// <summary>The debugger has to run code in the process first; the value comes later, through a completion.
    /// </summary>
    weoDeferred,
    /// <summary>The evaluator was busy with another evaluation and did not try.</summary>
    weoBusy,
    /// <summary>The evaluation stopped the process somewhere else ( a getter reached a breakpoint ) and left it there;
    /// the text is the debugger's reason, possibly empty.  Nothing more is evaluated until the user asks.</summary>
    weoHalted );

  /// <summary>What the debugger reports of the process debugged, as far as the window cares.</summary>
  TWatchDebugState = (
    /// <summary>No process is being debugged ( none started, or it ended ).</summary>
    wdsNoProcess,
    /// <summary>The process runs, so nothing can be evaluated.</summary>
    wdsRunning,
    /// <summary>The process is paused ( a breakpoint, a step, an exception ), so expressions can be evaluated.
    /// </summary>
    wdsPaused,
    /// <summary>The process is paused as before, and the user changed something in its memory ( Evaluate/Modify, the
    /// Inspector, the CPU view ), so the values read may be old.</summary>
    wdsMemoryChanged );

  /// <summary>Where a paused thread is stopped, read before and after an evaluation to tell whether the evaluation
  /// left the process somewhere else.</summary>
  TWatchStopPlace = record
    /// <summary>False when no current thread could be read.</summary>
    Known: Boolean;
    /// <summary>The thread's operating-system id.</summary>
    ThreadId: Cardinal;
    /// <summary>The source file it is stopped in; empty with no debug information there.</summary>
    FileName: string;
    /// <summary>The line it is stopped at.</summary>
    Line: Cardinal;
    /// <summary>Makes a known place.</summary>
    /// <param name="AThreadId">The thread's id.</param>
    /// <param name="AFileName">The source file.</param>
    /// <param name="ALine">The line.</param>
    /// <returns>The place.</returns>
    class function At( const AThreadId: Cardinal; const AFileName: string; const ALine: Cardinal ): TWatchStopPlace;
      static;
    /// <summary>The place when no current thread could be read.</summary>
    /// <returns>An unknown place.</returns>
    class function Unknown: TWatchStopPlace; static;
  end;

  /// <summary>Names a debugger thread by its process's and its own operating-system ids, so no reference to the IDE's
  /// thread or process object is kept past the call that read it: the IDE frees those objects when the process ends,
  /// whatever references are left, and releasing one afterwards corrupted the IDE's heap ( Plus Pack's close fault of
  /// 2026-12-12 ).</summary>
  TWatchThreadKey = record
    /// <summary>The process's operating-system id.</summary>
    ProcessId: Cardinal;
    /// <summary>The thread's operating-system id.</summary>
    ThreadId: Cardinal;
    /// <summary>Makes a key.</summary>
    /// <param name="AProcessId">The process's id.</param>
    /// <param name="AThreadId">The thread's id.</param>
    /// <returns>The key.</returns>
    class function Make( const AProcessId, AThreadId: Cardinal ): TWatchThreadKey; static;
  end;

  /// <summary>The debugger, as the run uses it: one expression at a time, and a completion to wait for when an
  /// evaluation is deferred.  The IDE's is <c>IOTAThread.Evaluate</c> with an <c>IOTAThreadNotifier</c>.</summary>
  IWatchEvaluator = interface
    ['{0B6D3A52-6E1F-4C8B-9A47-3D2E8F51B7C4}']
    /// <summary>Tells whether anything can be evaluated now.</summary>
    /// <param name="AReason">Why not, in a sentence for the user; empty when it can.</param>
    /// <returns>True when a process is paused and has a current thread.</returns>
    function CanEvaluate( out AReason: string ): Boolean;
    /// <summary>Evaluates one expression in the paused process.</summary>
    /// <param name="AExpression">The expression.</param>
    /// <param name="AText">The value for <c>weoValue</c>, the debugger's reason for <c>weoError</c> and
    /// <c>weoHalted</c>; otherwise undefined.</param>
    /// <returns>What the debugger did.</returns>
    function Evaluate( const AExpression: string; out AText: string ): TWatchEvalOutcome;
    /// <summary>Starts waiting for the completion of the evaluation that <c>Evaluate</c> has just reported deferred;
    /// the completion reaches the run through <c>TWatchGroupRun.Completed</c>.</summary>
    /// <exception cref="EWatchThreadGone">The thread the evaluation was made on has gone.</exception>
    procedure AwaitCompletion;
    /// <summary>Stops waiting: whatever <c>AwaitCompletion</c> registered is removed.  Does nothing when nothing is
    /// awaited.</summary>
    procedure StopAwaiting;
    /// <summary>Tells whether the window can be seen: open, and its tab chosen.</summary>
    /// <returns>True when the user can see values.</returns>
    function CanBeSeen: Boolean;
    /// <summary>Tells whether the user has made another process current since the last evaluation.</summary>
    /// <returns>True when the values read are another process's; False when nothing was evaluated yet or no process is
    /// current.</returns>
    function ProcessSwitched: Boolean;
    /// <summary>Asks for one call of <c>TWatchGroupRun.Retry</c>, because the debugger was busy or the window cannot be
    /// seen.</summary>
    /// <param name="ADelayMs">How long until then, in milliseconds.</param>
    procedure RetryLater( const ADelayMs: Cardinal );
    /// <summary>Takes back <c>RetryLater</c>.  Does nothing when no retry is due.</summary>
    procedure StopRetry;
  end;

  /// <summary>One row of the values list.</summary>
  TWatchRow = record
    /// <summary>The expression evaluated.</summary>
    Expression: string;
    /// <summary>Its value, the reason it has none, or empty when it was not evaluated.</summary>
    Value: string;
  end;

  /// <summary>The rows of the values list.</summary>
  TWatchRows = TArray<TWatchRow>;

  /// <summary>
  /// Evaluates the group shown, one expression after another.  A deferred evaluation is waited for without blocking:
  /// the run stops at it, and <c>Completed</c> takes it up again.  Only one evaluation is ever in flight, because the
  /// evaluator refuses a second while one is deferred.  At every pause the debugger reports after the process ran ( a
  /// step, a breakpoint ), the group is evaluated again; the running and pausing the debugger does for an evaluation of
  /// the run's own is not taken for one.  A state the feature queues carries the <c>Epoch</c> it was queued in, and one
  /// queued before the run's last evaluations ended is dropped ( <c>QueuedStateChanged</c> ): an evaluation that calls
  /// a getter runs the process even when it answers at once.  A call that comes while the run is evaluating ( the
  /// debugger can pump messages ) does not cut in: a new group starts again once the evaluation returns, Refresh is
  /// ignored, the process ending stops the run then, and a running or paused state then is the evaluation's own.  An
  /// evaluation that leaves the process somewhere else ( <c>weoHalted</c>: a getter reached a breakpoint ) stops the
  /// run, and the group is not evaluated by itself again until the user's Refresh or a group shown, so a breakpoint in
  /// a getter cannot trap the user.  While the window cannot be seen nothing is evaluated: every evaluation can run
  /// code in the process debugged.  A pause it missed is taken up once it can be seen again ( looked at every
  /// <c>cWatchRetryMs</c>, and after <c>cWatchQuickLooks</c> looks every <c>cWatchSlowRetryMs</c>, since no message tells
  /// a control that a window around it was hidden or shown ).  A busy debugger is asked again a
  /// few times ( <c>cWatchBusyTries</c> ).
  /// </summary>
  TWatchGroupRun = class
  private
    /// <summary>True while <c>Advance</c> is evaluating.</summary>
    FAdvancing: Boolean;
    /// <summary>How many <c>Advance</c> calls are on the stack; the run is freed only when none is.</summary>
    FDepth: Integer;
    /// <summary>Set by <c>Cancel</c>: nothing more is evaluated, awaited or reported.</summary>
    FCancelled: Boolean;
    /// <summary>Set by <c>ReleaseWhenIdle</c> while <c>Advance</c> was on the stack: the run frees itself as it
    /// unwinds.</summary>
    FFreeWhenIdle: Boolean;
    /// <summary>A new group or Refresh came while <c>Advance</c> was evaluating: it starts again afterwards.</summary>
    FRestart: Boolean;
    /// <summary>The process ended while <c>Advance</c> was evaluating: the run stops afterwards.</summary>
    FEnded: Boolean;
    /// <summary>Moves on each time a run of evaluations ends.</summary>
    FEpoch: Cardinal;
    /// <summary>An evaluation left the process somewhere else: nothing is evaluated by itself until the user's
    /// Refresh or a group shown.</summary>
    FHalted: Boolean;
    /// <summary>The debugger.</summary>
    FEvaluator: IWatchEvaluator;
    /// <summary>Called after every change of the rows or the status.</summary>
    FOnChanged: TProc;
    /// <summary>The name of the group shown; empty when none is.</summary>
    FGroupName: string;
    /// <summary>The rows of the group shown.</summary>
    FRows: TWatchRows;
    /// <summary>The row evaluated next.</summary>
    FNext: Integer;
    /// <summary>The row whose deferred evaluation is awaited, or -1.</summary>
    FPending: Integer;
    /// <summary>A sentence about the run for the user; empty when the values are current.</summary>
    FStatus: string;
    /// <summary>The process ran since the group was last evaluated ( or could not be ), so the next pause evaluates
    /// it again.</summary>
    FWanted: Boolean;
    /// <summary>The evaluator is to call <c>Retry</c>: the debugger was busy at row <c>FNext</c>, or a pause was
    /// missed.</summary>
    FRetrying: Boolean;
    /// <summary>While <c>FRetrying</c>: the process paused, or rows were left, while the window could not be seen.
    /// </summary>
    FMissed: Boolean;
    /// <summary>How many looks running found the window still hidden.</summary>
    FHiddenLooks: Integer;
    /// <summary>How many times running row <c>FNext</c> found the debugger busy.</summary>
    FBusyTries: Integer;
    /// <summary>Evaluates rows from <c>FNext</c> until the last or a deferred one.</summary>
    /// <exception cref="Exception">Whatever the evaluator raises other than <c>EWatchThreadGone</c> ( which shows the
    /// row as ended ); the run is left not busy, with no row pending, the status names the error, and the change notice
    /// has been sent.</exception>
    procedure Advance;
    /// <summary>The body of <c>Advance</c>, run inside its depth count.</summary>
    /// <exception cref="Exception">As <c>Advance</c>.</exception>
    procedure AdvanceRows;
    /// <summary>Stops waiting for a deferred evaluation, if one is awaited, and leaves its row empty.</summary>
    procedure AbandonPending;
    /// <summary>Takes back a retry asked of the evaluator, if one is due.</summary>
    procedure AbandonRetry;
    /// <summary>Calls <c>FOnChanged</c>.</summary>
    procedure Changed;
    /// <summary>Moves <c>FEpoch</c> on, so states queued before now are dropped.</summary>
    procedure NextEpoch;
    /// <summary>Empties every row's value.</summary>
    procedure ClearValues;
    /// <summary>Reads whether a deferred evaluation is awaited.</summary>
    /// <returns>True while one is.</returns>
    function GetAwaiting: Boolean;
  public
    /// <summary>Makes a run with nothing shown.</summary>
    /// <param name="AEvaluator">The debugger.</param>
    /// <param name="AOnChanged">Called after every change of the rows or the status; nil for none.</param>
    /// <exception cref="EArgumentNilException">No evaluator.</exception>
    constructor Create( const AEvaluator: IWatchEvaluator; const AOnChanged: TProc );
    /// <summary>Stops the run for good, at the feature's shutdown: stops waiting for a deferred evaluation ( call it
    /// while the evaluator's registrations can still be removed ), and nothing more is evaluated, awaited or reported,
    /// even by an <c>Advance</c> still on the stack inside an evaluation.</summary>
    procedure Cancel;
    /// <summary>Shows no group: the one shown was deleted.  Nothing more is evaluated until a group is shown.</summary>
    procedure Clear;
    /// <summary>The group shown has a new name; its rows stay.</summary>
    /// <param name="AGroupName">The name.</param>
    procedure Rename( const AGroupName: string );
    /// <summary>The group shown was edited: when its expressions are no longer those of the rows, it is shown again
    /// with them; when they are the same, nothing is evaluated.  Ignored when no group is shown.</summary>
    /// <param name="AExpressions">The group's expressions now, in order.</param>
    procedure Follow( const AExpressions: TArray<string> );
    /// <summary>Called by the evaluator a moment after <c>RetryLater</c>: goes on with the row that found the debugger
    /// busy, or evaluates the group when a pause was missed and the window can be seen now.  Ignored when no retry is
    /// due.</summary>
    procedure Retry;
    /// <summary>Frees a run now, or, when an evaluation of it is on the stack ( the IDE shut the feature down inside
    /// it ), as that unwinds; cancels it first.  Either way the variable is nil afterwards.</summary>
    /// <param name="ARun">The run; nil does nothing.</param>
    class procedure ReleaseWhenIdle( var ARun: TWatchGroupRun ); static;
    /// <summary>Called with a deferred evaluation's completion.  Fills the awaited row, stops waiting and goes on with
    /// the next rows.  A completion when none is awaited ( it came after the run moved on ), or for another expression
    /// ( <c>SameWatchExpression</c> ), is ignored.</summary>
    /// <param name="AExpression">The expression the completion names.</param>
    /// <param name="AResult">The value, or the debugger's reason when <c>AReturnCode</c> is not 0.</param>
    /// <param name="AReturnCode">0 when the evaluation succeeded.</param>
    /// <param name="AHalted">True when the evaluation left the process somewhere else: the row is filled, but the run
    /// stops there, halted, as for <c>weoHalted</c>.</param>
    procedure Completed( const AExpression, AResult: string; const AReturnCode: Integer;
      const AHalted: Boolean = False );
    /// <summary>Called when the debugged process changes state.  No process: the values are emptied, the halt ends,
    /// and states queued before it are dropped.  Running ( other than for the run's own deferred evaluation ): the next
    /// pause evaluates again.  Paused after that: the group is evaluated again, unless halted.  Paused while a deferred
    /// evaluation is awaited: the wait goes on, and the status says Refresh starts again ( ToolsAPI does not order the
    /// evaluation's own pause against its completion, so evaluating again here could defer for ever ).  Paused with
    /// another process current than the one evaluated: evaluated again at once, a wait on the first given up and a halt
    /// in it forgotten.  Memory
    /// changed by the user: evaluated again, unless halted or a deferred evaluation is awaited.</summary>
    /// <param name="AState">The process's state now.</param>
    /// <exception cref="EArgumentOutOfRangeException">A state this unit does not know.</exception>
    procedure DebugStateChanged( const AState: TWatchDebugState );
    /// <summary>Called with a state the feature queued ( to get out of the debugger's notification ) when it is
    /// handled: dropped when it was queued before the run's last evaluations ended, since those ran the process
    /// themselves ( but not a pause in another process: the user turned to that one ); otherwise as <c>DebugStateChanged</c>.</summary>
    /// <param name="AState">The state queued.</param>
    /// <param name="AEpoch">The <c>Epoch</c> when it was queued.</param>
    /// <exception cref="EArgumentOutOfRangeException">A state this unit does not know.</exception>
    procedure QueuedStateChanged( const AState: TWatchDebugState; const AEpoch: Cardinal );
    /// <summary>Evaluates the group shown again from its first row; when nothing can be evaluated, the rows are left
    /// empty, the reason is the status, and the next pause evaluates them.  Ends a halt.  Ignored while the run is
    /// evaluating ( a click let through by the debugger's message loop ): the run in progress is the refresh.</summary>
    procedure Refresh;
    /// <summary>Shows a group: one row per expression, then evaluates them ( <c>Refresh</c> ).</summary>
    /// <param name="AGroupName">The group's name.</param>
    /// <param name="AExpressions">The expressions, in order.</param>
    procedure Show( const AGroupName: string; const AExpressions: TArray<string> );
    /// <summary>True while a deferred evaluation is awaited.</summary>
    property Awaiting: Boolean read GetAwaiting;
    /// <summary>Moves on each time a run of evaluations ends; a queued state carries the value it had.</summary>
    property Epoch: Cardinal read FEpoch;
    /// <summary>True while the run is evaluating; the window's Show and Refresh are off meanwhile.</summary>
    property Busy: Boolean read FAdvancing;
    /// <summary>True after an evaluation left the process somewhere else, until the user's Refresh or a group shown.
    /// </summary>
    property Halted: Boolean read FHalted;
    /// <summary>The name of the group shown; empty when none is.</summary>
    property GroupName: string read FGroupName;
    /// <summary>The rows of the group shown.</summary>
    property Rows: TWatchRows read FRows;
    /// <summary>A sentence about the run for the user; empty when the values are current.</summary>
    property Status: string read FStatus;
  end;

/// <summary>The groups with one added or changed, by name, as the edit of one group is applied to the groups another
/// IDE may have changed meanwhile.</summary>
/// <param name="AGroups">The groups stored now.</param>
/// <param name="AOriginalName">The name of the group edited; empty for a new one.</param>
/// <param name="AGroup">The group as edited.</param>
/// <returns>The groups with <c>AGroup</c> in the place of the one edited, or at the end when it is new or no longer
/// there.</returns>
function WithGroup( const AGroups: TWatchPropertyGroups; const AOriginalName: string;
  const AGroup: TWatchPropertyGroup ): TWatchPropertyGroups;

/// <summary>The groups without one, by name.</summary>
/// <param name="AGroups">The groups stored now.</param>
/// <param name="AName">The name of the group deleted.</param>
/// <returns>The other groups, in their order; all of them when none has the name.</returns>
function WithoutGroup( const AGroups: TWatchPropertyGroups; const AName: string ): TWatchPropertyGroups;

/// <summary>Whether storing an edited group would undo a change another IDE stored while it was edited.</summary>
/// <param name="AGroups">The groups stored now.</param>
/// <param name="ABefore">The group as the edit started from it; a blank name for a new one.</param>
/// <param name="AEdited">The group as edited.</param>
/// <param name="AStored">The group as it is stored now, when the result is True; otherwise undefined.</param>
/// <returns>True when the stored group is neither the one the edit started from nor the edited one; False when it has
/// gone too, because nothing is undone by storing it again.</returns>
function EditUndoesStored( const AGroups: TWatchPropertyGroups; const ABefore, AEdited: TWatchPropertyGroup;
  out AStored: TWatchPropertyGroup ): Boolean;

/// <summary>The store after the settings file was read again.  What this IDE changed since it last read or wrote the
/// groups, which is so only when a save failed, is applied to what the file holds now, so neither this IDE's nor the
/// other's changes are lost.</summary>
/// <param name="ABaseText">The stored text this IDE last read or wrote.</param>
/// <param name="AOurs">The store in memory.</param>
/// <param name="AStoredText">The text the file holds now.</param>
/// <returns>The store: the file's own when nothing is unsaved, or when the file's text or the one in memory cannot be
/// read.</returns>
function MergedGroupStore( const ABaseText: string; const AOurs: TWatchGroupStore;
  const AStoredText: string ): TWatchGroupStore;

/// <summary>Reads the groups' text as the settings file holds it now, which the other IDE may have written.</summary>
/// <param name="AFileName">The settings file.</param>
/// <param name="AText">The stored text; empty when the feature's node holds none.</param>
/// <returns>True when the file holds the feature's node; False when there is no such file or node yet.</returns>
/// <exception cref="System.SysUtils.EInOutError">The file cannot be opened or read; the message says why.</exception>
function ReadStoredGroupsText( const AFileName: string; out AText: string ): Boolean;

/// <summary>Reads property names typed one per line: each is trimmed, blank lines are dropped, and a name given again
/// ( case-insensitive ) is dropped, the first kept.</summary>
/// <param name="AText">The text, with any line breaks.</param>
/// <returns>The property names, in order.</returns>
function ParsePropertyLines( const AText: string ): TArray<string>;

/// <summary>Writes property names one per line, for editing.</summary>
/// <param name="AProperties">The names.</param>
/// <returns>The names joined by line breaks, with no break after the last.</returns>
function PropertyLinesText( const AProperties: TArray<string> ): string;

/// <summary>Checks the property names the Modify Property Group dialog is to save.</summary>
/// <param name="AText">The text typed, one name per line.</param>
/// <returns>The problem, as a sentence for the user; empty when at least one name is given.</returns>
function PropertyLinesProblem( const AText: string ): string;

/// <summary>The object an expression is built on: the text trimmed, or <c>Self</c> when it is blank.</summary>
/// <param name="AObject">The object box's text.</param>
/// <returns>The object expression.</returns>
function WatchObjectText( const AObject: string ): string;

/// <summary>Builds the expression that reads one property: <c>object.property</c>, or <c>objectproperty</c> when the
/// property already starts with a dot ( XE Plus Pack's rule, for entries such as <c>.Items.Count</c> ).</summary>
/// <param name="AObject">The object box's text; blank means <c>Self</c>.</param>
/// <param name="AProperty">The property name; trimmed.</param>
/// <returns>The expression.</returns>
/// <remarks>An object that is not a plain dotted identifier ( <c>a as TFoo</c>, <c>@x</c>, <c>a + b</c>,
/// <c>List[0]</c> ) is put in parentheses, so the property applies to the whole of it.</remarks>
/// <exception cref="EArgumentException">The property name is blank.</exception>
function BuildWatchExpression( const AObject, AProperty: string ): string;

/// <summary>Builds every expression of a group, in its order.</summary>
/// <param name="AObject">The object box's text; blank means <c>Self</c>.</param>
/// <param name="AProperties">The group's property names.</param>
/// <returns>One expression per property.</returns>
/// <exception cref="EArgumentException">A property name is blank.</exception>
function BuildWatchExpressions( const AObject: string; const AProperties: TArray<string> ): TArray<string>;

/// <summary>Tells whether an object expression is a plain dotted identifier ( <c>Self</c>, <c>Form1.Button1</c>,
/// <c>&amp;type</c> ), which a property can follow as it is.</summary>
/// <param name="AObject">The object expression, trimmed.</param>
/// <returns>True for identifiers joined by dots; False for anything else, the empty text included.</returns>
function IsPlainWatchObject( const AObject: string ): Boolean;

/// <summary>Marks a value the debugger wrote up to the end of the evaluation buffer as cut.</summary>
/// <param name="AText">The text read from the buffer.</param>
/// <param name="ABufferChars">The buffer's size in characters, its terminator included.</param>
/// <returns>The text, with <c>cWatchCutMarker</c> appended when it fills the buffer.</returns>
function MarkIfCut( const AText: string; const ABufferChars: Integer ): string;

/// <summary>Finds a group by name, case-insensitively.</summary>
/// <param name="AGroups">The groups.</param>
/// <param name="AName">The name; trimmed.</param>
/// <returns>The group's index, or -1.</returns>
function IndexOfGroup( const AGroups: TWatchPropertyGroups; const AName: string ): Integer;

/// <summary>Checks the name the Modify Property Group dialog is to save.</summary>
/// <param name="AName">The name typed; trimmed.</param>
/// <param name="AOriginalName">The group's name before the edit; empty for a new group.  Keeping it, in any case, is
/// no clash.</param>
/// <param name="AGroups">The groups as they are.</param>
/// <returns>The problem, as a sentence for the user; empty when the name can be saved.</returns>
function GroupNameProblem( const AName, AOriginalName: string; const AGroups: TWatchPropertyGroups ): string;

/// <summary>Writes the groups as the JSON the store holds.</summary>
/// <param name="AGroups">The groups.</param>
/// <returns>A JSON array of <c>{"name": ..., "properties": [...]}</c> objects.</returns>
function GroupsToText( const AGroups: TWatchPropertyGroups ): string;

/// <summary>Reads the groups from the JSON the store holds.  Empty text is no groups.  Property names are read as
/// <see cref="ParsePropertyLines"/> would leave them ( trimmed, no blanks, no repeats ), each stored name whole: one
/// holding a line break is never split.</summary>
/// <param name="AText">The stored text.</param>
/// <returns>The groups, in stored order.</returns>
/// <exception cref="EWatchGroupStoreError">The text is not a JSON array of groups, a group has no name or a property
/// that is not text, or two groups share a name.</exception>
function GroupsFromText( const AText: string ): TWatchPropertyGroups;

/// <summary>Clamps a stored Modify Property Group dialog size to a usable one.</summary>
/// <param name="AWidth">In: the stored client width.  Out: the width to open at.</param>
/// <param name="AHeight">In: the stored client height.  Out: the height to open at.</param>
procedure ClampEditSize( var AWidth, AHeight: Integer );

/// <summary>The text the values list shows for what the debugger did with an expression.</summary>
/// <param name="AOutcome">What it did.</param>
/// <param name="AText">The value or the debugger's reason, as <c>IWatchEvaluator.Evaluate</c> gave it.</param>
/// <returns>The value; the reason ( or a sentence when the debugger gave none ); or a sentence for a deferred or busy
/// evaluation.</returns>
/// <exception cref="EArgumentOutOfRangeException">An outcome this unit does not know.</exception>
function OutcomeText( const AOutcome: TWatchEvalOutcome; const AText: string ): string;

/// <summary>The text the values list shows for a deferred evaluation's completion.</summary>
/// <param name="AReturnCode">0 when it succeeded.</param>
/// <param name="AResult">The value, or the debugger's reason.</param>
/// <returns>The value, or the reason as <see cref="OutcomeText"/> shows an error.</returns>
function CompletionText( const AReturnCode: Integer; const AResult: string ): string;

/// <summary>Tells whether a completion's expression is the one awaited: the same text, case and spaces ignored, because
/// the debugger may set the spaces in its own way.  An empty completion expression is taken as the awaited one: ToolsAPI does not say the IDE always
/// passes it back.</summary>
/// <param name="AAwaited">The expression whose evaluation was deferred.</param>
/// <param name="ACompleted">The expression the completion names.</param>
/// <returns>True when the completion is the awaited one's.</returns>
function SameWatchExpression( const AAwaited, ACompleted: string ): Boolean;

/// <summary>Tells whether an evaluation that answered at once ( a value or an error ) left the process somewhere else:
/// the current thread, its file or its line changed across it, or no current thread is left; or the debugger's error
/// says the process was left where the evaluation was interrupted.  An unknown place before the evaluation leaves only
/// the text to go by.</summary>
/// <param name="ABefore">Where the current thread was stopped before.</param>
/// <param name="AAfter">Where the current thread is stopped after.</param>
/// <param name="AText">The value or the debugger's reason.</param>
/// <param name="AIsError">True when <c>AText</c> is the debugger's reason ( an error ), the only text whose words
/// count: a value that happens to hold them is not a halt.</param>
/// <returns>True when nothing more should be evaluated until the user asks.</returns>
function EvaluationHalted( const ABefore, AAfter: TWatchStopPlace; const AText: string;
  const AIsError: Boolean ): Boolean;

/// <summary>Finds a thread among the threads the debugger has now, by its process's id and its own: a thread awaited
/// earlier is called ( its completion notifier removed ) only when it is still there, never through a reference kept
/// from before.</summary>
/// <param name="AKey">The thread looked for.</param>
/// <param name="ALive">The threads of every process the debugger has now.</param>
/// <returns>Its index in <c>ALive</c>, or -1 when it is gone ( its thread or its process ended ).</returns>
function IndexOfWatchThread( const AKey: TWatchThreadKey; const ALive: TArray<TWatchThreadKey> ): Integer;

/// <summary>Tells whether a process that has ended takes an awaited completion with it: the wait is on one of its
/// threads.  The wait is then abandoned, whichever process is current, and its notifier is never removed through a
/// thread looked up by id afterwards ( an id the system may give a new thread ).</summary>
/// <param name="AAwaiting">True while a completion is awaited.</param>
/// <param name="AWait">The thread awaited on.</param>
/// <param name="AEndedProcessId">The id of the process that ended.</param>
/// <returns>True when the wait is on the ended process.</returns>
function WaitEndsWithProcess( const AAwaiting: Boolean; const AWait: TWatchThreadKey;
  const AEndedProcessId: Cardinal ): Boolean;

resourcestring
  /// <summary>Shown for an error the debugger gave no reason for.</summary>
  sWatchNoReason    = '(the debugger could not evaluate this, and gave no reason)';
  /// <summary>Shown while a deferred evaluation is awaited.</summary>
  sWatchEvaluating  = '(evaluating...)';
  /// <summary>Shown when the evaluator was busy.</summary>
  sWatchBusy        = '(the debugger is busy evaluating something else)';
  /// <summary>The status while a deferred evaluation is awaited.</summary>
  sWatchStatusEvaluating = 'Waiting for the debugger to finish an evaluation...';
  /// <summary>The status while the run waits to ask a busy debugger again.</summary>
  sWatchStatusBusy  = 'The debugger is busy evaluating something else: trying again...';
  /// <summary>The status when the debugger was still busy at the last try.</summary>
  sWatchStatusStayedBusy = 'The debugger stayed busy evaluating something else, so the rest was not evaluated: click ' +
    'Refresh.';
  /// <summary>The status while the process runs.</summary>
  sWatchStatusRunning = 'The process is running: the values are those of the last pause.';
  /// <summary>The status when no process is being debugged.</summary>
  sWatchStatusNoProcess = 'The process has ended.';
  /// <summary>The status of a group with no properties.</summary>
  sWatchStatusEmptyGroup = 'The group has no properties.';
  /// <summary>The status when the process paused while a deferred evaluation was still awaited.</summary>
  sWatchStatusStalled = 'The process paused before the debugger finished an evaluation: click Refresh if the ' +
    'values do not appear.';
  /// <summary>The status after an evaluation left the process somewhere else.</summary>
  sWatchStatusHalted = 'A property getter stopped at a breakpoint, so the group is not evaluated again by itself: ' +
    'click Refresh to evaluate again.';
  /// <summary>The status after an evaluation raised; <c>%s</c> is the error.</summary>
  sWatchStatusFailed = 'The values could not be read (%s): click Refresh to try again.';
  /// <summary>The status when an error ended the reading of the group shown before this one.</summary>
  sWatchStatusNotRead = 'The values have not been read: click Refresh to read them.';
  /// <summary>The Modify Property Group dialog's answer to a blank name.</summary>
  sWatchNameBlank   = 'Give the group a name.';
  /// <summary>The Modify Property Group dialog's answer to another group's name; <c>%s</c> is the name.</summary>
  sWatchNameTaken   = 'There is already a group named %s.';
  /// <summary>The Modify Property Group dialog's answer to no property names.</summary>
  sWatchNoProperties = 'Give the group at least one property name.';
  /// <summary>Shown in a row whose deferred evaluation cannot be awaited because its thread has gone.</summary>
  sWatchProcessEnded = '(process ended)';

implementation

uses
  System.Generics.Collections, System.JSON, System.Math, System.StrUtils, System.Variants,
  SimpleXmlIntf, SimpleXmlImport, PluginConfigCore;

const
  /// <summary>How many times the settings file is tried before it counts as unreadable.</summary>
  cSettingsReadAttempts = 4;
  /// <summary>The pause between two tries, in milliseconds.</summary>
  cSettingsReadDelayMs = 150;

{ TWatchPropertyGroup }

class function TWatchPropertyGroup.New( const AName: string; const AProperties: TArray<string> ): TWatchPropertyGroup;
begin

  Result.Name       := AName;
  Result.Properties := AProperties;

end;

{ TWatchGroupStore }

class function TWatchGroupStore.FromText( const AText: string ): TWatchGroupStore;
begin

  Result.FText      := AText;
  Result.FGroups    := nil;
  Result.FProblem   := '';
  try
    Result.FGroups  := GroupsFromText( AText );
  except
    // The stored text is the user's, not ours: kept as it is, said when the window is used, and never replaced
    on E: EWatchGroupStoreError do Result.FProblem := E.Message;
  end;

end;

procedure TWatchGroupStore.Replace( const AGroups: TWatchPropertyGroups );
begin

  if FProblem <> '' then
    raise EWatchGroupStoreError.CreateFmt( 'The stored watch property groups cannot be read, so none can be ' +
      'changed: %s', [ FProblem ] );
  FText             := GroupsToText( AGroups );
  FGroups           := Copy( AGroups );

end;

function TWatchGroupStore.CanChange: Boolean;
begin

  Result            := FProblem = '';

end;

{ TWatchCompletionLatch }

procedure TWatchCompletionLatch.Arm( const AAwaited: string );
begin

  FArmed            := True;
  FDone             := False;
  FAwaited          := AAwaited;
  FExpression       := '';
  FResult           := '';
  FReturnCode       := 0;

end;

procedure TWatchCompletionLatch.Disarm;
begin

  FArmed            := False;

end;

function TWatchCompletionLatch.Offer( const AExpression, AResult: string; const AReturnCode: Integer ): Boolean;
begin

  // Another expression's completion ( the Watches pane, a tooltip, Evaluate/Modify ) leaves the latch armed
  Result            := FArmed and not FDone and SameWatchExpression( FAwaited, AExpression );
  if not Result then Exit;
  FExpression       := AExpression;
  FResult           := AResult;
  FReturnCode       := AReturnCode;

end;

procedure TWatchCompletionLatch.Seal;
begin

  FDone             := True;

end;

{ Routines }

function ParsePropertyLines( const AText: string ): TArray<string>;
begin

  Result            := nil;
  var oLines        := TStringList.Create;
  try
    // TStringList.Text splits at CR LF, a lone LF and a lone CR alike
    oLines.Text     := AText;
    for var sLine in oLines do
    begin
      var sName     := Trim( sLine );
      if ( sName <> '' ) and ( IndexText( sName, Result ) < 0 ) then Result := Result + [ sName ];
    end;
  finally
    oLines.Free;
  end;

end;

function PropertyLinesText( const AProperties: TArray<string> ): string;
begin

  Result            := string.Join( sLineBreak, AProperties );

end;

function PropertyLinesProblem( const AText: string ): string;
begin

  if Length( ParsePropertyLines( AText ) ) = 0 then
    Result          := sWatchNoProperties
  else
    Result          := '';

end;

function WatchObjectText( const AObject: string ): string;
begin

  Result            := Trim( AObject );
  if Result = '' then Result := cDefaultWatchObject;

end;

function BuildWatchExpression( const AObject, AProperty: string ): string;
begin

  var sProperty     := Trim( AProperty );
  if sProperty = '' then
    raise EArgumentException.Create( 'A watch property name cannot be blank' );
  var sObject       := WatchObjectText( AObject );
  // An operator, cast, address or index binds looser than the dot: the property must apply to the whole object
  if not IsPlainWatchObject( sObject ) then sObject := '(' + sObject + ')';
  if sProperty.StartsWith( '.' ) then
    Result          := sObject + sProperty
  else
    Result          := sObject + '.' + sProperty;

end;

function IsPlainWatchObject( const AObject: string ): Boolean;
begin

  Result            := False;
  for var sPart in AObject.Split( [ '.' ] ) do
  begin
    // An escaped reserved word ( &type ) is an identifier too
    var sName       := sPart;
    if sName.StartsWith( '&' ) then sName := sName.Substring( 1 );
    if not IsValidIdent( sName ) then Exit;
  end;
  Result            := AObject <> '';

end;

function MarkIfCut( const AText: string; const ABufferChars: Integer ): string;
begin

  // The last character of the buffer is its terminator: a text one shorter filled it
  if Length( AText ) >= ABufferChars - 1 then
    Result          := AText + cWatchCutMarker
  else
    Result          := AText;

end;

function BuildWatchExpressions( const AObject: string; const AProperties: TArray<string> ): TArray<string>;
begin

  SetLength( Result, Length( AProperties ) );
  for var iIndex := 0 to High( AProperties ) do
    Result[ iIndex ] := BuildWatchExpression( AObject, AProperties[ iIndex ] );

end;

function IndexOfGroup( const AGroups: TWatchPropertyGroups; const AName: string ): Integer;
begin

  var sName         := Trim( AName );
  for var iIndex := 0 to High( AGroups ) do
    if SameText( AGroups[ iIndex ].Name, sName ) then Exit( iIndex );
  Result            := -1;

end;

function GroupNameProblem( const AName, AOriginalName: string; const AGroups: TWatchPropertyGroups ): string;
begin

  var sName         := Trim( AName );
  if sName = '' then Exit( sWatchNameBlank );
  if ( IndexOfGroup( AGroups, sName ) >= 0 ) and not SameText( sName, Trim( AOriginalName ) ) then
    Exit( Format( sWatchNameTaken, [ sName ] ) );
  Result            := '';

end;

function GroupsToText( const AGroups: TWatchPropertyGroups ): string;
begin

  var oArray        := TJSONArray.Create;
  try
    for var rGroup in AGroups do
    begin
      var oObject   := TJSONObject.Create;
      // Added first, so the array frees it should a later step raise
      oArray.AddElement( oObject );
      oObject.AddPair( 'name', rGroup.Name );
      var oProperties := TJSONArray.Create;
      oObject.AddPair( 'properties', oProperties );
      for var sProperty in rGroup.Properties do
        oProperties.Add( sProperty );
    end;
    // ToJSON escapes control characters ( ToString writes them raw ); a stored value is never hand-read
    Result          := oArray.ToJSON;
  finally
    oArray.Free;
  end;

end;

/// <summary>Reads one stored group.</summary>
/// <param name="AValue">The JSON element.</param>
/// <param name="AIndex">Its position, for the message.</param>
/// <returns>The group.</returns>
/// <exception cref="EWatchGroupStoreError">The element is not a group.</exception>
function GroupFromJSON( const AValue: TJSONValue; const AIndex: Integer ): TWatchPropertyGroup;
begin

  if AValue is not TJSONObject then
    raise EWatchGroupStoreError.CreateFmt( 'Stored group %d is not an object', [ AIndex + 1 ] );
  var oObject       := TJSONObject( AValue );
  var oName         := oObject.FindValue( 'name' );
  if ( oName is not TJSONString ) or ( Trim( TJSONString( oName ).Value ) = '' ) then
    raise EWatchGroupStoreError.CreateFmt( 'Stored group %d has no name', [ AIndex + 1 ] );
  Result.Name       := Trim( TJSONString( oName ).Value );
  var oProperties   := oObject.FindValue( 'properties' );
  if oProperties is not TJSONArray then
    raise EWatchGroupStoreError.CreateFmt( 'Stored group %s has no property list', [ Result.Name ] );
  Result.Properties := nil;
  for var oProperty in TJSONArray( oProperties ) do
  begin
    if oProperty is not TJSONString then
      raise EWatchGroupStoreError.CreateFmt( 'Stored group %s has a property that is not text', [ Result.Name ] );
    // As the dialog would leave them ( trimmed, no blanks, no repeats ), element by element: a stored name is never
    // split, even one holding a line break
    var sProperty   := Trim( TJSONString( oProperty ).Value );
    if ( sProperty <> '' ) and ( IndexText( sProperty, Result.Properties ) < 0 ) then
      Result.Properties := Result.Properties + [ sProperty ];
  end;

end;

function GroupsFromText( const AText: string ): TWatchPropertyGroups;
var
  oValue            : TJSONValue;
begin

  Result            := nil;
  if Trim( AText ) = '' then Exit;
  try
    oValue          := TJSONObject.ParseJSONValue( AText, False, True );
  except
    on E: EJSONParseException do
      raise EWatchGroupStoreError.CreateFmt( 'The stored groups are not JSON: %s', [ E.Message ] );
  end;
  try
    if oValue is not TJSONArray then
      raise EWatchGroupStoreError.Create( 'The stored groups are not a JSON array' );
    var oArray      := TJSONArray( oValue );
    for var iIndex := 0 to oArray.Count - 1 do
    begin
      var rGroup    := GroupFromJSON( oArray.Items[ iIndex ], iIndex );
      if IndexOfGroup( Result, rGroup.Name ) >= 0 then
        raise EWatchGroupStoreError.CreateFmt( 'Two stored groups are named %s ( names are compared without regard ' +
          'to case ): rename or delete one of them', [ rGroup.Name ] );
      Result        := Result + [ rGroup ];
    end;
  finally
    oValue.Free;
  end;

end;

procedure ClampEditSize( var AWidth, AHeight: Integer );
begin

  AWidth            := EnsureRange( AWidth, cMinEditWidth, cMaxEditSize );
  AHeight           := EnsureRange( AHeight, cMinEditHeight, cMaxEditSize );

end;

function OutcomeText( const AOutcome: TWatchEvalOutcome; const AText: string ): string;
begin

  case AOutcome of
    weoValue:
      Result        := AText;
    weoError, weoHalted:
      // A halt is shown as an error is: the debugger's reason, or a sentence when it gave none
      if Trim( AText ) = '' then
        Result      := sWatchNoReason
      else
        Result      := AText;
    weoDeferred:
      Result        := sWatchEvaluating;
    weoBusy:
      Result        := sWatchBusy;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown watch outcome %d', [ Ord( AOutcome ) ] );
  end;

end;

function CompletionText( const AReturnCode: Integer; const AResult: string ): string;
begin

  if AReturnCode = 0 then
    Result          := OutcomeText( weoValue, AResult )
  else
    Result          := OutcomeText( weoError, AResult );

end;

function WithGroup( const AGroups: TWatchPropertyGroups; const AOriginalName: string;
  const AGroup: TWatchPropertyGroup ): TWatchPropertyGroups;
begin

  Result            := Copy( AGroups );
  var iIndex        := -1;
  if AOriginalName <> '' then iIndex := IndexOfGroup( Result, AOriginalName );
  if iIndex >= 0 then
    Result[ iIndex ] := AGroup
  else
    Result          := Result + [ AGroup ];

end;

function WithoutGroup( const AGroups: TWatchPropertyGroups; const AName: string ): TWatchPropertyGroups;
begin

  Result            := Copy( AGroups );
  var iIndex        := IndexOfGroup( Result, AName );
  if iIndex >= 0 then Delete( Result, iIndex, 1 );

end;

/// <summary>Tells whether two groups are stored alike: the names and the properties, with their case and order.
/// </summary>
/// <param name="AFirst">A group.</param>
/// <param name="ASecond">The other.</param>
/// <returns>True when nothing differs.</returns>
function SameGroup( const AFirst, ASecond: TWatchPropertyGroup ): Boolean;
begin

  Result            := GroupsToText( [ AFirst ] ) = GroupsToText( [ ASecond ] );

end;

function EditUndoesStored( const AGroups: TWatchPropertyGroups; const ABefore, AEdited: TWatchPropertyGroup;
  out AStored: TWatchPropertyGroup ): Boolean;
begin

  var iStored       := IndexOfGroup( AGroups, ABefore.Name );
  Result            := iStored >= 0;
  if not Result then Exit;
  AStored           := AGroups[ iStored ];
  Result            := not SameGroup( AStored, ABefore ) and not SameGroup( AStored, AEdited );

end;

function MergedGroupStore( const ABaseText: string; const AOurs: TWatchGroupStore;
  const AStoredText: string ): TWatchGroupStore;
begin

  if ( AStoredText = AOurs.Text ) or ( AStoredText = ABaseText ) then Exit( AOurs );
  Result            := TWatchGroupStore.FromText( AStoredText );
  if ( AOurs.Text = ABaseText ) or not AOurs.CanChange or not Result.CanChange then Exit;

  // Ours can be changed, so the base it was changed from could be read
  var raBase        := TWatchGroupStore.FromText( ABaseText ).Groups;
  var raMerged      := Result.Groups;
  for var rBase in raBase do
    if IndexOfGroup( AOurs.Groups, rBase.Name ) < 0 then
    begin
      // Deleted here: but not when the other IDE has edited it since
      var iStored   := IndexOfGroup( raMerged, rBase.Name );
      if ( iStored >= 0 ) and SameGroup( raMerged[ iStored ], rBase ) then
        raMerged    := WithoutGroup( raMerged, rBase.Name );
    end;
  for var rOurs in AOurs.Groups do
  begin
    var iBase       := IndexOfGroup( raBase, rOurs.Name );
    if ( iBase < 0 ) or not SameGroup( raBase[ iBase ], rOurs ) then
      raMerged      := WithGroup( raMerged, rOurs.Name, rOurs );
  end;
  Result.Replace( raMerged );

end;

function ReadStoredGroupsText( const AFileName: string; out AText: string ): Boolean;
begin

  AText             := '';
  if not FileExists( AFileName ) then Exit( False );
  // A few short retries: the other IDE may be saving the file right now
  var intfDocument  : IXmlDocument;
  var sReason       : string;
  var eOutcome      := LoadSettingsWithRetry( AFileName,
    procedure( AName: string )
    begin
      intfDocument  := LoadXmlDocument( AName );
      if intfDocument.DocumentElement = nil then raise EInOutError.Create( 'The file has no root element' );
    end, cSettingsReadAttempts, cSettingsReadDelayMs, sReason );
  if eOutcome <> sloLoaded then raise EInOutError.CreateFmt( '%s cannot be read: %s', [ AFileName, sReason ] );

  var intfNode      := intfDocument.DocumentElement.ChildNodes.FindNode( cWatchSettingsNode );
  Result            := intfNode <> nil;
  if not Result then Exit;
  var intfGroups    := intfNode.ChildNodes.FindNode( 'Groups' );
  if intfGroups <> nil then AText := VarToStr( intfGroups.NodeValue );

end;

{ TWatchStopPlace }

class function TWatchStopPlace.At( const AThreadId: Cardinal; const AFileName: string;
  const ALine: Cardinal ): TWatchStopPlace;
begin

  Result.Known      := True;
  Result.ThreadId   := AThreadId;
  Result.FileName   := AFileName;
  Result.Line       := ALine;

end;

class function TWatchStopPlace.Unknown: TWatchStopPlace;
begin

  Result.Known      := False;
  Result.ThreadId   := 0;
  Result.FileName   := '';
  Result.Line       := 0;

end;

{ TWatchThreadKey }

class function TWatchThreadKey.Make( const AProcessId, AThreadId: Cardinal ): TWatchThreadKey;
begin

  Result.ProcessId  := AProcessId;
  Result.ThreadId   := AThreadId;

end;

function IndexOfWatchThread( const AKey: TWatchThreadKey; const ALive: TArray<TWatchThreadKey> ): Integer;
begin

  for var iIndex := 0 to High( ALive ) do
    if ( ALive[ iIndex ].ProcessId = AKey.ProcessId ) and ( ALive[ iIndex ].ThreadId = AKey.ThreadId ) then
      Exit( iIndex );
  Result            := -1;

end;

function WaitEndsWithProcess( const AAwaiting: Boolean; const AWait: TWatchThreadKey;
  const AEndedProcessId: Cardinal ): Boolean;
begin

  Result            := AAwaiting and ( AWait.ProcessId = AEndedProcessId );

end;

function EvaluationHalted( const ABefore, AAfter: TWatchStopPlace; const AText: string;
  const AIsError: Boolean ): Boolean;
begin

  if AIsError and ContainsText( AText, cWatchLeftInterruptedText ) then Exit( True );
  if not ABefore.Known then Exit( False );
  Result            := not AAfter.Known or ( AAfter.ThreadId <> ABefore.ThreadId ) or ( AAfter.Line <> ABefore.Line ) or
    not SameFileName( AAfter.FileName, ABefore.FileName );

end;

function SameWatchExpression( const AAwaited, ACompleted: string ): Boolean;
begin

  var sCompleted    := ACompleted.Replace( ' ', '' );
  Result            := ( sCompleted = '' ) or SameText( AAwaited.Replace( ' ', '' ), sCompleted );

end;

{ TWatchGroupRun }

constructor TWatchGroupRun.Create( const AEvaluator: IWatchEvaluator; const AOnChanged: TProc );
begin

  inherited Create;
  if AEvaluator = nil then
    raise EArgumentNilException.Create( 'A watch group run needs an evaluator' );
  FEvaluator        := AEvaluator;
  FOnChanged        := AOnChanged;
  FPending          := -1;

end;

procedure TWatchGroupRun.AbandonRetry;
begin

  if not FRetrying then Exit;
  FRetrying         := False;
  FMissed           := False;
  FHiddenLooks      := 0;
  FEvaluator.StopRetry;

end;

procedure TWatchGroupRun.AbandonPending;
begin

  if FPending < 0 then Exit;
  FRows[ FPending ].Value := '';
  FPending          := -1;
  FEvaluator.StopAwaiting;

end;

procedure TWatchGroupRun.Advance;
begin

  // The run may be released inside an evaluation ( the IDE shut the feature down while the debugger pumped messages ):
  // it is then freed as the outermost Advance unwinds, never under one
  Inc( FDepth );
  try
    AdvanceRows;
  finally
    Dec( FDepth );
    if ( FDepth = 0 ) and FFreeWhenIdle then Free;
  end;

end;

procedure TWatchGroupRun.AdvanceRows;
begin

  if FCancelled then Exit;
  // Never entered twice: a call that comes during an evaluation only sets FRestart or FEnded
  FRestart          := False;
  FEnded            := False;
  FAdvancing        := True;
  // The window turns Show and Refresh off while the run evaluates
  FStatus           := sWatchStatusEvaluating;
  Changed;
  try
    try
      while FNext < Length( FRows ) do
      begin
        if not FEvaluator.CanBeSeen then
        begin
          // The window was hidden: the rest runs no code in the process until it can be seen again
          FMissed   := True;
          FRetrying := True;
          Break;
        end;
        var sText   : string;
        var eOutcome := FEvaluator.Evaluate( FRows[ FNext ].Expression, sText );
        // Cancelled during the evaluation ( the feature is shutting down ): nothing of the run is touched again
        if FCancelled then Exit;
        // The user turned to another process meanwhile: this answer, and the rows before it, are the first one's
        if FEvaluator.ProcessSwitched then FRestart := True;
        // A new group, Refresh or the process ending came during the evaluation: its answer is for nothing shown
        if FRestart or FEnded then Break;
        FRows[ FNext ].Value := OutcomeText( eOutcome, sText );
        if eOutcome = weoHalted then
        begin
          // The process is somewhere else now: the rows after this one would be evaluated there
          FHalted   := True;
          Break;
        end;
        if eOutcome = weoDeferred then
        begin
          // The wait first: if it cannot be started, no row is left pending with nothing to complete it
          try
            FEvaluator.AwaitCompletion;
          except
            // The thread has gone ( its process ended ): the row says so, and the run stops here
            on EWatchThreadGone do
            begin
              if FCancelled then Exit;
              FRows[ FNext ].Value := sWatchProcessEnded;
              Inc( FNext );
              Break;
            end;
          end;
          if FCancelled then Exit;
          FPending  := FNext;
          Inc( FNext );
          Break;
        end;
        if eOutcome = weoBusy then
        begin
          // Every other row would find it busy too: this one is asked again in a moment, then the rest
          Inc( FBusyTries );
          FRetrying := FBusyTries < cWatchBusyTries;
          Break;
        end;
        FBusyTries  := 0;
        Inc( FNext );
      end;
    finally
      FAdvancing    := False;
      // States queued before this point were the evaluations' own
      NextEpoch;
    end;
  except
    // Said and shown before it goes on: the window would keep its buttons off and wait for ever
    on E: Exception do
    begin
      if FEnded then
        DebugStateChanged( wdsNoProcess )
      else if not FCancelled then
      begin
        // The error is the group's shown before; the one chosen meanwhile was never tried
        if FRestart then
          FStatus   := sWatchStatusNotRead
        else
          FStatus   := Format( sWatchStatusFailed, [ E.Message ] );
        Changed;
      end;
      raise;
    end;
  end;

  if FEnded or FRestart then AbandonRetry;
  if FEnded then
  begin
    FEnded          := False;
    FRestart        := False;
    DebugStateChanged( wdsNoProcess );
  end
  else if FRestart then
  begin
    FRestart        := False;
    Refresh;
  end
  else
  begin
    if FHalted then
      FStatus       := sWatchStatusHalted
    else if FPending >= 0 then
      FStatus       := sWatchStatusEvaluating
    else if FRetrying then
    begin
      if FMissed then
        FStatus     := ''
      else
        FStatus     := sWatchStatusBusy;
    end
    else if FBusyTries >= cWatchBusyTries then
      FStatus       := sWatchStatusStayedBusy
    else
      FStatus       := '';
    Changed;
    // After the notice, so the window's buttons are back even when no retry can be started
    if FRetrying then FEvaluator.RetryLater( cWatchRetryMs );
  end;

end;

procedure TWatchGroupRun.Cancel;
begin

  FCancelled        := True;
  // Nothing is reported to the feature being shut down
  FOnChanged        := nil;
  AbandonRetry;
  AbandonPending;

end;

procedure TWatchGroupRun.Clear;
begin

  Show( '', [ ] );

end;

procedure TWatchGroupRun.Rename( const AGroupName: string );
begin

  FGroupName        := AGroupName;
  Changed;

end;

procedure TWatchGroupRun.Follow( const AExpressions: TArray<string> );
begin

  if FGroupName = '' then Exit;
  var bSame         := Length( AExpressions ) = Length( FRows );
  for var iIndex := 0 to High( AExpressions ) do
    bSame           := bSame and ( AExpressions[ iIndex ] = FRows[ iIndex ].Expression );
  if not bSame then Show( FGroupName, AExpressions );

end;

procedure TWatchGroupRun.Retry;
begin

  if FAdvancing or FCancelled or not FRetrying then Exit;
  if FMissed then
  begin
    if FEvaluator.CanBeSeen then
      Refresh
    else
    begin
      // The program can stay paused for hours behind another tab: fewer looks then, but never none
      if FHiddenLooks < cWatchQuickLooks then Inc( FHiddenLooks );
      if FHiddenLooks < cWatchQuickLooks then
        FEvaluator.RetryLater( cWatchRetryMs )
      else
        FEvaluator.RetryLater( cWatchSlowRetryMs );
    end;
    Exit;
  end;
  FRetrying         := False;
  var sReason       : string;
  if not FEvaluator.CanEvaluate( sReason ) then
  begin
    // Evaluated at the next pause instead
    FWanted         := True;
    FStatus         := sReason;
    Changed;
    Exit;
  end;
  Advance;

end;

class procedure TWatchGroupRun.ReleaseWhenIdle( var ARun: TWatchGroupRun );
begin

  var oRun          := ARun;
  ARun              := nil;
  if oRun = nil then Exit;
  oRun.Cancel;
  if oRun.FDepth > 0 then
    oRun.FFreeWhenIdle := True
  else
    oRun.Free;

end;

procedure TWatchGroupRun.Changed;
begin

  if Assigned( FOnChanged ) then FOnChanged( );

end;

procedure TWatchGroupRun.ClearValues;
begin

  for var iIndex := 0 to High( FRows ) do
    FRows[ iIndex ].Value := '';

end;

procedure TWatchGroupRun.Completed( const AExpression, AResult: string; const AReturnCode: Integer;
  const AHalted: Boolean );
begin

  if FCancelled or ( FPending < 0 ) or not SameWatchExpression( FRows[ FPending ].Expression, AExpression ) then Exit;
  var iRow          := FPending;
  FPending          := -1;
  FEvaluator.StopAwaiting;
  if FEvaluator.ProcessSwitched then
  begin
    // The completion, and a halt it names, are the other process's
    Refresh;
    Exit;
  end;
  FRows[ iRow ].Value := CompletionText( AReturnCode, AResult );
  if AHalted then
  begin
    // The process is somewhere else now: the rows after this one would be evaluated there
    FHalted         := True;
    FStatus         := sWatchStatusHalted;
    Changed;
    Exit;
  end;
  Advance;

end;

procedure TWatchGroupRun.DebugStateChanged( const AState: TWatchDebugState );
begin

  if FAdvancing then
  begin
    // During an evaluation the process runs and pauses for it; only its ending, or the user turning to another process,
    // matters, and only afterwards
    if AState = wdsNoProcess then
      FEnded        := True
    else if ( AState = wdsPaused ) and FEvaluator.ProcessSwitched then
      FRestart      := True;
    Exit;
  end;

  if ( AState = wdsPaused ) and FEvaluator.ProcessSwitched then
  begin
    // The values, a completion still awaited and a halt are the other process's
    AbandonPending;
    FHalted         := False;
    FWanted         := True;
  end;

  case AState of
    wdsNoProcess:
      begin
        AbandonRetry;
        AbandonPending;
        ClearValues;
        // States queued while the process lived are past
        NextEpoch;
        // The halt was about the process that ended; the next session's first pause shows the group again
        FHalted     := False;
        FWanted     := True;
        if Length( FRows ) > 0 then FStatus := sWatchStatusNoProcess;
        Changed;
      end;
    wdsRunning:
      // While a deferred evaluation is awaited the process runs for it: that is not the user moving on
      if FPending < 0 then
      begin
        AbandonRetry;
        FWanted     := True;
        // A halt keeps its sentence: the user still has to click Refresh
        if ( Length( FRows ) > 0 ) and not FHalted then
        begin
          FStatus   := sWatchStatusRunning;
          Changed;
        end;
      end;
    wdsPaused:
      if FPending >= 0 then
      begin
        // The evaluation's own pause or the user's: the wait goes on, and the user can start again
        FStatus     := sWatchStatusStalled;
        Changed;
      end
      else if FWanted and not FHalted and ( Length( FRows ) > 0 ) then
      begin
        // Hidden, the window takes the pause up once it can be seen again
        if FEvaluator.CanBeSeen then
          Refresh
        else
        begin
          // Also when a busy debugger is to be asked again: the group then starts from its first row
          FMissed   := True;
          if not FRetrying then
          begin
            FRetrying := True;
            FEvaluator.RetryLater( cWatchRetryMs );
          end;
        end;
      end;
    wdsMemoryChanged:
      // While a deferred evaluation is awaited the change can be its own
      if FPending < 0 then
      begin
        FWanted     := True;
        DebugStateChanged( wdsPaused );
      end;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown debug state %d', [ Ord( AState ) ] );
  end;

end;

function TWatchGroupRun.GetAwaiting: Boolean;
begin

  Result            := FPending >= 0;

end;

procedure TWatchGroupRun.NextEpoch;
begin

  if FEpoch = High( FEpoch ) then
    FEpoch          := 0
  else
    Inc( FEpoch );

end;

procedure TWatchGroupRun.QueuedStateChanged( const AState: TWatchDebugState; const AEpoch: Cardinal );
begin

  // A switch to another process is the user's, whenever it was queued
  if ( AEpoch = FEpoch ) or ( ( AState = wdsPaused ) and FEvaluator.ProcessSwitched ) then DebugStateChanged( AState );

end;

procedure TWatchGroupRun.Refresh;
begin

  // A click let through while evaluating: the run in progress is the refresh.  Nothing runs after Cancel
  if FAdvancing or FCancelled then Exit;
  AbandonRetry;
  AbandonPending;
  ClearValues;
  FHalted           := False;
  FWanted           := False;
  FBusyTries        := 0;
  FNext             := 0;
  if Length( FRows ) = 0 then
  begin
    if FGroupName = '' then
      FStatus       := ''
    else
      FStatus       := sWatchStatusEmptyGroup;
    Changed;
    Exit;
  end;

  var sReason       : string;
  if not FEvaluator.CanEvaluate( sReason ) then
  begin
    // Evaluated at the next pause instead
    FWanted         := True;
    FStatus         := sReason;
    Changed;
    Exit;
  end;
  Advance;

end;

procedure TWatchGroupRun.Show( const AGroupName: string; const AExpressions: TArray<string> );
begin

  AbandonRetry;
  AbandonPending;
  FGroupName        := AGroupName;
  SetLength( FRows, Length( AExpressions ) );
  for var iIndex := 0 to High( AExpressions ) do
  begin
    FRows[ iIndex ].Expression := AExpressions[ iIndex ];
    FRows[ iIndex ].Value := '';
  end;
  // While evaluating, the run starts again with these rows once the evaluation returns
  if FAdvancing then
  begin
    FRestart        := True;
    Exit;
  end;
  Refresh;

end;

end.
