{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Watch Property Groups' IDE-free rules ( <c>WatchPropertyGroupsCore</c> ): property lines parsed and checked, the
/// expression built for each property, group names, the groups' stored text read back, damaged text kept and refusing
/// every change, the Modify Property Group dialog's size, the text of each evaluation outcome, and the run that
/// evaluates a group through a fake debugger.  Brought from Plus Pack's <c>PlusPack.Tests.WatchPropertyGroups</c> with
/// the code ( its registry store tests replaced: V4 keeps the groups as text in DDevExtensions' settings file ).
/// </summary>
unit TestWatchPropertyGroupsCoreDUnitX;

interface

uses
  System.SysUtils, System.Generics.Collections,
  DUnitX.TestFramework,
  WatchPropertyGroupsCore;

type
  /// <summary>One scripted answer of the fake evaluator.</summary>
  TFakeAnswer = record
    /// <summary>What the fake reports.</summary>
    Outcome: TWatchEvalOutcome;
    /// <summary>The text it gives with it.</summary>
    Text: string;
  end;

  /// <summary>A debugger that answers each expression as scripted ( a value of <c>v:</c> plus the expression when not
  /// scripted ) and logs every call, so a test sees what the run asked and in which order.</summary>
  TFakeWatchEvaluator = class( TInterfacedObject, IWatchEvaluator )
  private
    /// <summary>The scripted answers, by expression.</summary>
    FAnswers: TDictionary<string, TFakeAnswer>;
    /// <summary>Every call, as <c>eval:X</c>, <c>await</c> or <c>stop</c>, joined by <c>;</c>.</summary>
    FLog: string;
    /// <summary>Whether <c>CanEvaluate</c> says yes.</summary>
    FReady: Boolean;
    /// <summary>The reason <c>CanEvaluate</c> gives when it says no.</summary>
    FReason: string;
    /// <summary>True between <c>AwaitCompletion</c> and <c>StopAwaiting</c>.</summary>
    FAwaiting: Boolean;
    /// <summary>The number of <c>Evaluate</c> calls.</summary>
    FEvaluations: Integer;
    /// <summary>When True, <c>AwaitCompletion</c> raises, as the real one does when the thread has gone.</summary>
    FFailAwait: Boolean;
    /// <summary>True between <c>RetryLater</c> and <c>StopRetry</c>.</summary>
    FRetryDue: Boolean;
    /// <summary>The delay the last <c>RetryLater</c> asked for, in milliseconds.</summary>
    FRetryDelay: Cardinal;
    /// <summary>Whether <c>CanBeSeen</c> says yes.</summary>
    FSeen: Boolean;
    /// <summary>The process the user has made current.</summary>
    FProcess: Integer;
    /// <summary>The process of the last evaluation; 0 before the first.</summary>
    FLastProcess: Integer;
    /// <summary>Called inside <c>Evaluate</c> with the expression, as the debugger can pump messages or report states
    /// there; nil for none.</summary>
    FOnEvaluate: TProc<string>;
    /// <summary>Appends a call to the log.</summary>
    /// <param name="AEntry">The call.</param>
    procedure Note( const AEntry: string );
  public
    /// <summary>Makes a ready fake with nothing scripted.</summary>
    constructor Create;
    /// <summary>Frees the script.</summary>
    destructor Destroy; override;
    /// <summary>Scripts the answer for an expression.</summary>
    /// <param name="AExpression">The expression.</param>
    /// <param name="AOutcome">What to report.</param>
    /// <param name="AText">The text to give.</param>
    procedure Script( const AExpression: string; const AOutcome: TWatchEvalOutcome; const AText: string = '' );
    { IWatchEvaluator }
    /// <summary>Says yes when ready, else gives the reason.</summary>
    /// <param name="AReason">The reason, when not ready.</param>
    /// <returns>Whether ready.</returns>
    function CanEvaluate( out AReason: string ): Boolean;
    /// <summary>Logs the call and answers as scripted.</summary>
    /// <param name="AExpression">The expression.</param>
    /// <param name="AText">The scripted text, or <c>v:</c> plus the expression.</param>
    /// <returns>The scripted outcome, or a value.</returns>
    function Evaluate( const AExpression: string; out AText: string ): TWatchEvalOutcome;
    /// <summary>Logs the call and starts awaiting, or raises when <c>FailAwait</c>.</summary>
    /// <exception cref="WatchPropertyGroupsCore.EWatchThreadGone"><c>FailAwait</c> is set.</exception>
    procedure AwaitCompletion;
    /// <summary>Logs the call when awaiting, and stops.</summary>
    procedure StopAwaiting;
    /// <summary>Says whether the window can be seen.</summary>
    /// <returns><c>Seen</c>.</returns>
    function CanBeSeen: Boolean;
    /// <summary>Says whether <c>Process</c> changed since the last evaluation.</summary>
    /// <returns>True when it did.</returns>
    function ProcessSwitched: Boolean;
    /// <summary>The process the user has made current; 1 at first.</summary>
    property Process: Integer read FProcess write FProcess;
    /// <summary>Whether <c>CanBeSeen</c> says yes; True at first.</summary>
    property Seen: Boolean read FSeen write FSeen;
    /// <summary>Logs <c>later</c>; a retry is due.</summary>
    /// <param name="ADelayMs">Kept as <c>RetryDelay</c>.</param>
    procedure RetryLater( const ADelayMs: Cardinal );
    /// <summary>No retry is due any more.</summary>
    procedure StopRetry;
    /// <summary>True between <c>RetryLater</c> and <c>StopRetry</c>.</summary>
    property RetryDue: Boolean read FRetryDue;
    /// <summary>The delay the last <c>RetryLater</c> asked for, in milliseconds.</summary>
    property RetryDelay: Cardinal read FRetryDelay;
    /// <summary>True between <c>AwaitCompletion</c> and <c>StopAwaiting</c>.</summary>
    property Awaiting: Boolean read FAwaiting;
    /// <summary>The number of <c>Evaluate</c> calls.</summary>
    property Evaluations: Integer read FEvaluations;
    /// <summary>Every call so far.</summary>
    property CallLog: string read FLog write FLog;
    /// <summary>Whether <c>CanEvaluate</c> says yes.</summary>
    property Ready: Boolean read FReady write FReady;
    /// <summary>The reason <c>CanEvaluate</c> gives when it says no.</summary>
    property Reason: string read FReason write FReason;
    /// <summary>Called inside <c>Evaluate</c> with the expression; nil for none.</summary>
    property OnEvaluate: TProc<string> read FOnEvaluate write FOnEvaluate;
    /// <summary>When True, <c>AwaitCompletion</c> raises <c>EWatchThreadGone</c>.</summary>
    property FailAwait: Boolean read FFailAwait write FFailAwait;
  end;

  /// <summary>The groups, their stored text, the expressions they give and the text each evaluation result shows as.
  /// </summary>
  [ TestFixture ]
  TTestWatchPropertyGroupsCore = class
  public
    /// <summary>Proves typed property lines are trimmed, blank lines ( empty, spaces, a tab ) dropped, a repeat in
    /// another case dropped with the first kept, and every line-break kind split: XE Plus Pack read
    /// <c>LProps[I][1]</c> of an empty line ( an access violation ) and kept everything else as typed.</summary>
    [ Test ]
    procedure ParsePropertyLines_TrimsDropsBlanksAndRepeats;
    /// <summary>Proves the edit text is one name per line and reads back as the same list.</summary>
    [ Test ]
    procedure PropertyLinesText_ReadsBack;
    /// <summary>Proves the Modify Property Group dialog refuses a group with no property name ( nothing typed, or
    /// only blank lines ) and accepts one with any: a group of nothing would evaluate nothing.</summary>
    [ Test ]
    procedure PropertyLinesProblem_NeedsOneName;
    /// <summary>Proves the expression rules: <c>object.property</c>, a blank object is <c>Self</c>, a property
    /// starting with a dot is appended as it is, both sides trimmed, and a blank property refused.</summary>
    [ Test ]
    procedure BuildWatchExpression_Rules;
    /// <summary>Proves a group's expressions come in its order, built on one object.</summary>
    [ Test ]
    procedure BuildWatchExpressions_InOrder;
    /// <summary>Proves an object that is not a plain dotted identifier is put in parentheses, so the property applies to
    /// the whole of it ( <c>a as TFoo</c>, <c>@x</c>, <c>a + b</c>, an index, a cast ), while identifiers joined by dots
    /// ( an escaped reserved word included ) are left as they are.</summary>
    [ Test ]
    procedure BuildWatchExpression_ParenthesisesAnExpression;
    /// <summary>Proves a value that fills the evaluation buffer is marked as cut, and a shorter one is left whole.
    /// </summary>
    [ Test ]
    procedure MarkIfCut_MarksOnlyAFullBuffer;
    /// <summary>Proves the latch a deferred wait uses takes only the awaited expression's completion: an unrelated
    /// completion on the same thread ( the IDE's Watches pane, a tooltip, Evaluate/Modify ) arriving first is ignored
    /// and the latch stays armed, so the awaited one is still taken; nothing is taken before it is armed or after it is
    /// sealed or disarmed.</summary>
    [ Test ]
    procedure CompletionLatch_IgnoresAnUnrelatedCompletion;
    /// <summary>Proves two stored groups of one name ( in another case ) are refused with a message saying how to
    /// repair it.</summary>
    [ Test ]
    procedure GroupsFromText_DuplicateName_SaysHowToRepair;
    /// <summary>Proves the name check: blank refused, another group's name refused in any case, the group's own name
    /// ( in any case ) accepted, a new name accepted.</summary>
    [ Test ]
    procedure GroupNameProblem_Cases;
    /// <summary>Proves the lookup is case-insensitive, trims the name, and gives -1 for a missing one.</summary>
    [ Test ]
    procedure IndexOfGroup_FindsByName;
    /// <summary>Proves groups written to the store and read back from its text are the same, in order, with names and
    /// properties holding quotes, backslashes, semicolons, commas, brackets and non-ASCII text: the settings file keeps
    /// only that text.</summary>
    [ Test ]
    procedure Store_RoundTrip;
    /// <summary>Proves nothing stored, blank text and an emptied list read as no groups, and the store can be changed.
    /// </summary>
    [ Test ]
    procedure Store_NothingStored_NoGroups;
    /// <summary>Proves damaged stored text gives no groups and a problem, is kept as it is to be written back, and
    /// refuses every change with <c>EWatchGroupStoreError</c>: a save of fewer groups would wipe the user's.</summary>
    [ Test ]
    procedure Store_Damaged_KeptAndRefusesChange;
    /// <summary>Proves every unreadable stored form is refused with <c>EWatchGroupStoreError</c>, never read as fewer
    /// groups.</summary>
    [ Test ]
    procedure GroupsFromText_Unreadable_Raises;
    /// <summary>Proves a hand-edited stored group with blank, padded and repeated properties reads as the dialog would
    /// leave it, element by element: a stored name holding a line break stays one name, not two.</summary>
    [ Test ]
    procedure GroupsFromText_CleansProperties;
    /// <summary>Proves the Modify Property Group dialog's stored size is kept within bounds: a size inside is kept, and
    /// stored values are clamped at both ends ( a hand-edited or another screen's size ).</summary>
    [ Test ]
    procedure ClampEditSize_KeepsAndClamps;
    /// <summary>Proves what each evaluation outcome shows: the value as it is, the debugger's reason, a sentence for
    /// an error with no reason, and the deferred and busy sentences; and a completion's text by return code.</summary>
    [ Test ]
    procedure OutcomeText_EachOutcome;
    /// <summary>Proves one edit is applied to the groups as they are now, whatever the other IDE did to them: changed
    /// in its place, added at the end when new or deleted meanwhile, and every other group kept.</summary>
    [ Test ]
    procedure WithGroup_KeepsTheOthers;
    /// <summary>Proves a deletion goes by name and keeps the rest, and does nothing for a group already gone.</summary>
    [ Test ]
    procedure WithoutGroup_ByName;
    /// <summary>Proves what becomes of the groups when the settings file is read again.  A change whose save failed
    /// stays ( it was lost at the next change ), alone and beside the other IDE's changes; with nothing unsaved the
    /// file's groups are taken; and where both changed one group, the unsaved change wins over the other IDE's, but an
    /// unsaved deletion does not remove a group the other IDE has edited since.</summary>
    [ Test ]
    procedure MergedGroupStore_KeepsUnsavedChanges;
    /// <summary>Proves an edit is told apart that would undo what another IDE stored in the same group meanwhile ( a
    /// property added, another order ), and that nothing is asked when the group is as the edit started from it, as it
    /// was edited here too, gone, or new: the other IDE's change was replaced without a word.</summary>
    [ Test ]
    procedure EditUndoesStored_OnlyAnotherIdesChange;
    /// <summary>Proves stored text that cannot be read is taken as it is and refuses every change, so the unsaved
    /// groups never replace it.</summary>
    [ Test ]
    procedure MergedGroupStore_UnreadableTextIsTaken;
    /// <summary>Proves the groups are read from the settings file as it is now: the stored text, empty when the node
    /// holds none, False with no file or node, and an unreadable file raised, not taken for no groups.</summary>
    [ Test ]
    procedure ReadStoredGroupsText_AsTheFileIs;
  end;

  /// <summary>The run that evaluates a group through a fake debugger: one expression at a time, waiting for a deferred
  /// one without blocking, re-evaluating at the next pause after the process ran, and every wait removed on every
  /// path.</summary>
  [ TestFixture ]
  TTestWatchGroupRun = class
  private
    /// <summary>The fake debugger, as an object.</summary>
    FFake: TFakeWatchEvaluator;
    /// <summary>The fake held as an interface, which keeps it alive.</summary>
    FEvaluator: IWatchEvaluator;
    /// <summary>The run under test.</summary>
    FRun: TWatchGroupRun;
    /// <summary>The number of change notices the run sent.</summary>
    FChanges: Integer;
    /// <summary>The rows' values joined by <c>|</c>.</summary>
    /// <returns>The values.</returns>
    function Values: string;
  public
    /// <summary>Makes a run over a ready fake.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the run and the fake.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a nil evaluator is refused.</summary>
    [ Test ]
    procedure Create_NilEvaluator_Raises;
    /// <summary>Proves every expression is evaluated, in order, each row showing its value, its error or the busy
    /// sentence, the status empty and a change notice sent.</summary>
    [ Test ]
    procedure Show_EvaluatesEveryRowInOrder;
    /// <summary>Proves nothing is evaluated when no process is paused: the rows are empty, the reason is the status,
    /// and the next pause evaluates them.</summary>
    [ Test ]
    procedure Show_CannotEvaluate_WaitsForThePause;
    /// <summary>Proves a group with no properties evaluates nothing and says so.</summary>
    [ Test ]
    procedure Show_EmptyGroup_SaysSo;
    /// <summary>Proves a deferred evaluation stops the run: the rows after it are not evaluated, the completion is
    /// awaited, and the status says so.</summary>
    [ Test ]
    procedure Deferred_StopsAndAwaits;
    /// <summary>Proves an evaluation that raises leaves the window usable: the last notice comes with the run not busy,
    /// so Show and Refresh are on again, the status names the error, the exception still reaches the caller, and
    /// Refresh evaluates as usual.</summary>
    [ Test ]
    procedure EvaluateRaises_SaidAndNotBusy;
    /// <summary>Proves the process ending inside an evaluation that then raises is not lost: the values are emptied and
    /// the status says it ended.</summary>
    [ Test ]
    procedure EvaluateRaises_ProcessEnded;
    /// <summary>Proves an error of the group shown before is not put against a group chosen during the evaluation, which was
    /// never tried, and that Refresh reads the new one.</summary>
    [ Test ]
    procedure EvaluateRaises_NewGroupChosen;
    /// <summary>Proves a completion fills the awaited row, stops the wait and goes on with the next rows; an error
    /// completion with no text shows the no-reason sentence.</summary>
    [ Test ]
    procedure Completed_FillsRowAndContinues;
    /// <summary>Proves a completion when nothing is awaited changes nothing.</summary>
    [ Test ]
    procedure Completed_NoneAwaited_Ignored;
    /// <summary>Proves the running and pausing the debugger does for the run's own deferred evaluation does not
    /// evaluate the group again, during or after the wait.</summary>
    [ Test ]
    procedure OwnDeferredRun_NoReEvaluation;
    /// <summary>Proves the group is evaluated again at a pause after the process ran, and not at a pause without one.
    /// </summary>
    [ Test ]
    procedure PauseAfterRunning_ReEvaluates;
    /// <summary>Proves a value the user changed in Evaluate/Modify is read again, once however often it is reported,
    /// and that a change the run's own evaluation caused, queued during it, evaluates nothing ( it would loop ).
    /// </summary>
    [ Test ]
    procedure MemoryChanged_ReEvaluatesOnce;
    /// <summary>Proves a change of memory evaluates nothing by itself after a halt or while a completion is awaited,
    /// and is taken up later when the window is hidden.</summary>
    [ Test ]
    procedure MemoryChanged_HaltedAwaitedOrHidden;
    /// <summary>Proves the group is read again when the user makes another paused process current, also when a
    /// completion of the first process is still awaited: its values are not the ones shown any more.</summary>
    [ Test ]
    procedure ProcessSwitched_ReEvaluates;
    /// <summary>Proves a switch made during an evaluation is not lost: the group is read again in the new process,
    /// once, whether the report arrives during the run or after it.</summary>
    [ Test ]
    procedure ProcessSwitchedDuringEvaluation_ReEvaluates;
    /// <summary>Proves a halt belongs to the process it happened in: the group is read again when the user turns to
    /// another one, whether the halt was real or only the current thread being another process's after the evaluation or
    /// at its completion.</summary>
    [ Test ]
    procedure ProcessSwitchedWhenHalted_ReEvaluates;
    /// <summary>Proves no row of the first process stays above rows of the second: when the switch comes at a row in
    /// the middle, unreported so far, the group starts again.</summary>
    [ Test ]
    procedure ProcessSwitchedBetweenRows_StartsAgain;
    /// <summary>Proves a change reported to a hidden window while a busy debugger is to be asked again starts the group
    /// from its first row, not from the busy one.</summary>
    [ Test ]
    procedure MemoryChanged_HiddenWhileBusy_StartsAgain;
    /// <summary>Proves the process ending stops the wait, empties the values and says so; the next session's first
    /// pause evaluates the group again.  The window must survive a debug session ending while it evaluates.</summary>
    [ Test ]
    procedure NoProcess_ClearsAndStopsWaiting;
    /// <summary>Proves showing a group while a completion is awaited stops that wait first, and the old completion
    /// arriving late is ignored.</summary>
    [ Test ]
    procedure ShowWhileAwaiting_StopsTheWait;
    /// <summary>Proves Cancel stops a wait, and asks nothing of the debugger when none is awaited: the feature's
    /// shutdown cancels first, while the awaited thread can still be looked up.</summary>
    [ Test ]
    procedure Cancel_StopsOnlyAWait;
    /// <summary>Proves the running and pausing an evaluation causes when it calls a getter and still answers at once,
    /// queued during the run's evaluations and handled after them, evaluates nothing again ( it looped for ever in
    /// Plus Pack's adversarial review ), while a state queued after them still does.</summary>
    [ Test ]
    procedure QueuedStateFromOwnEvaluation_Dropped;
    /// <summary>Proves a Refresh that comes during an evaluation ( the debugger can pump messages ) is ignored, and a
    /// new group starts the run again once the evaluation returns, instead of resetting the rows under it ( a range
    /// error ); and that the run is Busy, saying so, while it evaluates, so the window turns Show and Refresh off.
    /// </summary>
    [ Test ]
    procedure ReentrantRefreshOrShow_StartsAgainAfterTheEvaluation;
    /// <summary>Proves states reported during an evaluation do not cut in: running and paused are the evaluation's own
    /// and change nothing, and the process ending ( Program Reset during a slow getter ) stops the run once the
    /// evaluation returns.</summary>
    [ Test ]
    procedure StateDuringEvaluation_Deferred;
    /// <summary>Proves a completion naming another expression is not taken for the awaited one, while the same
    /// expression in another case or with spaces at either end, or an empty one, is.</summary>
    [ Test ]
    procedure Completed_OtherExpression_Ignored;
    /// <summary>Proves an evaluation that leaves the process elsewhere ( a getter at a breakpoint ) stops the run there
    /// and halts automatic evaluation: running keeps the Refresh sentence, a pause evaluates nothing ( each stop would
    /// call the getter again ), and only Refresh, a group shown or the process ending ends the halt.</summary>
    [ Test ]
    procedure Halted_NoAutomaticEvaluationUntilTheUserAsks;
    /// <summary>Proves the halt test: a changed thread, file or line, or no thread left, is a halt; the same place
    /// ( the file name in another case ) is not; the debugger's words are a halt wherever the thread is; and with the
    /// place before unknown only the words count.</summary>
    [ Test ]
    procedure EvaluationHalted_Cases;
    /// <summary>Proves an awaited thread is found again only while the debugger still has it: by both its process's id
    /// and its own, not by the thread id alone ( a later process can reuse it ), and not at all once its process has
    /// gone, so a thread the IDE has freed is never called.</summary>
    [ Test ]
    procedure IndexOfWatchThread_OnlyALiveThread;
    /// <summary>Proves a deferred evaluation whose completion left the process elsewhere fills its row and halts the
    /// run there: the rows after it are not evaluated, the status says halted, and a pause does not evaluate by
    /// itself.</summary>
    [ Test ]
    procedure Completed_Halted_StopsTheRun;
    /// <summary>Proves a wait that cannot be started ( the thread has gone ) leaves no row pending: no exception comes
    /// out, the row says the process ended, nothing is awaited, the run is not busy, and a later completion is ignored.
    /// </summary>
    [ Test ]
    procedure AwaitFails_NoPendingRow;
    /// <summary>Proves a process that ends takes the wait with it only when the wait is on that process, whichever
    /// process is current, and never when nothing is awaited.</summary>
    [ Test ]
    procedure WaitEndsWithProcess_Cases;
    /// <summary>Proves the process ending says so, and a running state queued before it, handled after it, does not
    /// replace that with "running".</summary>
    [ Test ]
    procedure ProcessEnded_StatusSaysSo;
    /// <summary>Proves a run released while one of its evaluations is on the stack ( the IDE shut the feature down
    /// inside it ) is not freed under it: nothing more is evaluated, awaited or reported, and it is freed as the
    /// evaluation unwinds ( the leak check would charge it otherwise ).</summary>
    [ Test ]
    procedure ReleasedDuringEvaluation_FreedAfterItUnwinds;
    /// <summary>Proves a run cancelled during an evaluation that the debugger deferred does not start the wait: the
    /// shutdown has already removed what it could.</summary>
    [ Test ]
    procedure CancelledDuringDeferredEvaluation_NoWait;
    /// <summary>Proves steps and pauses evaluate nothing while the window is hidden, and that the group is evaluated
    /// once when it is shown again after a pause, but not when no pause was missed.</summary>
    [ Test ]
    procedure Hidden_NothingEvaluatedUntilShown;
    /// <summary>Proves hiding the window during an evaluation stops the run before the next row, also when that
    /// evaluation was deferred, and showing it again evaluates the whole group.</summary>
    [ Test ]
    procedure HiddenDuringRun_StopsBeforeTheNextRow;
    /// <summary>Proves the looks at a window that stays hidden slow down after <c>cWatchQuickLooks</c> but never stop,
    /// so it is still taken up after a long time, and that the next missed pause is looked at quickly again: the window
    /// was looked at five times a second for as long as the program stayed paused.</summary>
    [ Test ]
    procedure HiddenForLong_LooksSlowDownNeverStop;
    /// <summary>Proves showing the window while the process runs does not evaluate, nor empty the last values.</summary>
    [ Test ]
    procedure ShownWhileRunning_WaitsForThePause;
    /// <summary>Proves a deleted group is evaluated no more: no rows, no status, nothing at the next pause, and a run
    /// in progress stops.</summary>
    [ Test ]
    procedure Clear_StopsTheGroup;
    /// <summary>Proves a busy debugger is asked again from the row it refused, with the status saying so, and the run
    /// goes on once it answers.</summary>
    [ Test ]
    procedure Busy_TriedAgainFromThatRow;
    /// <summary>Proves a debugger that stays busy is asked a bounded number of times, and the user is then told to
    /// click Refresh, which starts the count again.</summary>
    [ Test ]
    procedure Busy_GivesUpAndSaysSo;
    /// <summary>Proves a retry that is due is taken back when the process runs or ends, another group is shown or the
    /// run is cancelled, and one that comes all the same does nothing.</summary>
    [ Test ]
    procedure Busy_RetryTakenBack;
    /// <summary>Proves an edited group is evaluated with its new expressions, order included, that one saved unchanged is not
    /// evaluated again, and that nothing starts when no group is shown.</summary>
    [ Test ]
    procedure Follow_ShowsTheEditedGroup;
  end;

implementation

uses
  System.IOUtils,
  SimpleXmlIntf, SimpleXmlImport;

{ TFakeWatchEvaluator }

constructor TFakeWatchEvaluator.Create;
begin

  inherited Create;
  FAnswers          := TDictionary<string, TFakeAnswer>.Create;
  FSeen             := True;
  FProcess          := 1;
  FReady            := True;

end;

destructor TFakeWatchEvaluator.Destroy;
begin

  FAnswers.Free;
  inherited Destroy;

end;

procedure TFakeWatchEvaluator.Note( const AEntry: string );
begin

  if FLog = '' then
    FLog            := AEntry
  else
    FLog            := FLog + ';' + AEntry;

end;

procedure TFakeWatchEvaluator.Script( const AExpression: string; const AOutcome: TWatchEvalOutcome;
  const AText: string );
var
  rAnswer           : TFakeAnswer;
begin

  rAnswer.Outcome   := AOutcome;
  rAnswer.Text      := AText;
  FAnswers.AddOrSetValue( AExpression, rAnswer );

end;

function TFakeWatchEvaluator.CanEvaluate( out AReason: string ): Boolean;
begin

  Result            := FReady;
  if Result then
    AReason         := ''
  else
    AReason         := FReason;

end;

function TFakeWatchEvaluator.Evaluate( const AExpression: string; out AText: string ): TWatchEvalOutcome;
var
  rAnswer           : TFakeAnswer;
begin

  Inc( FEvaluations );
  FLastProcess      := FProcess;
  Note( 'eval:' + AExpression );
  // The answer is the one scripted when the call came, whatever happens during it
  var bScripted     := FAnswers.TryGetValue( AExpression, rAnswer );
  if Assigned( FOnEvaluate ) then FOnEvaluate( AExpression );
  if bScripted then
  begin
    AText           := rAnswer.Text;
    Result          := rAnswer.Outcome;
  end
  else
  begin
    AText           := 'v:' + AExpression;
    Result          := weoValue;
  end;

end;

procedure TFakeWatchEvaluator.AwaitCompletion;
begin

  Note( 'await' );
  if FFailAwait then raise EWatchThreadGone.Create( 'The thread of the deferred evaluation has gone' );
  FAwaiting         := True;

end;

procedure TFakeWatchEvaluator.StopAwaiting;
begin

  // The real one does nothing when nothing is awaited; the log shows only a real removal
  if FAwaiting then Note( 'stop' );
  FAwaiting         := False;

end;

function TFakeWatchEvaluator.CanBeSeen: Boolean;
begin

  Result            := FSeen;

end;

function TFakeWatchEvaluator.ProcessSwitched: Boolean;
begin

  Result            := ( FLastProcess <> 0 ) and ( FProcess <> FLastProcess );

end;

procedure TFakeWatchEvaluator.RetryLater( const ADelayMs: Cardinal );
begin

  Note( 'later' );
  FRetryDelay       := ADelayMs;
  FRetryDue         := True;

end;

procedure TFakeWatchEvaluator.StopRetry;
begin

  FRetryDue         := False;

end;

{ TTestWatchPropertyGroupsCore }

procedure TTestWatchPropertyGroupsCore.ParsePropertyLines_TrimsDropsBlanksAndRepeats;
begin

  var aNames        := ParsePropertyLines( '  Caption ' + #13#10 + #13#10 + 'Width' + #10 + '   ' + #13 + #9 + #13#10 +
    '.Items.Count' + #13#10 + 'caption' + #13#10 + 'Height' + #13#10 );
  Assert.AreEqual( 4, Length( aNames ), string.Join( '|', aNames ) );
  Assert.AreEqual( 'Caption', aNames[ 0 ], False );
  Assert.AreEqual( 'Width', aNames[ 1 ], False );
  Assert.AreEqual( '.Items.Count', aNames[ 2 ], False );
  Assert.AreEqual( 'Height', aNames[ 3 ], False );
  Assert.AreEqual( 0, Length( ParsePropertyLines( '' ) ), 'nothing typed' );
  Assert.AreEqual( 0, Length( ParsePropertyLines( #13#10'  '#13#10 ) ), 'only blank lines' );

end;

procedure TTestWatchPropertyGroupsCore.PropertyLinesText_ReadsBack;
begin

  Assert.AreEqual( 'Caption' + sLineBreak + 'Width', PropertyLinesText( [ 'Caption', 'Width' ] ), False );
  Assert.AreEqual( '', PropertyLinesText( [ ] ), False );
  var aNames        := ParsePropertyLines( PropertyLinesText( [ 'A', '.B[0]', 'C.D' ] ) );
  Assert.AreEqual( 'A|.B[0]|C.D', string.Join( '|', aNames ), False );

end;

procedure TTestWatchPropertyGroupsCore.PropertyLinesProblem_NeedsOneName;
begin

  Assert.AreEqual( sWatchNoProperties, PropertyLinesProblem( '' ), 'nothing typed' );
  Assert.AreEqual( sWatchNoProperties, PropertyLinesProblem( #13#10'   '#13#10#9 ), 'only blank lines' );
  Assert.AreEqual( '', PropertyLinesProblem( '  Caption  ' ), 'one name' );
  Assert.AreEqual( '', PropertyLinesProblem( #13#10'Left'#13#10'Top' ), 'two names after a blank line' );

end;

procedure TTestWatchPropertyGroupsCore.BuildWatchExpression_Rules;
begin

  Assert.AreEqual( 'Form1.Caption', BuildWatchExpression( 'Form1', 'Caption' ), False );
  Assert.AreEqual( 'Self.Caption', BuildWatchExpression( '', 'Caption' ), False );
  Assert.AreEqual( 'Self.Caption', BuildWatchExpression( '   ', 'Caption' ), False );
  Assert.AreEqual( 'ListBox1.Items.Count', BuildWatchExpression( 'ListBox1', '.Items.Count' ), False );
  Assert.AreEqual( 'Self.Items.Count', BuildWatchExpression( '', '.Items.Count' ), False );
  Assert.AreEqual( 'Edit1.Text', BuildWatchExpression( '  Edit1 ', ' Text  ' ), False );
  Assert.AreEqual( 'Self', WatchObjectText( #9 ), False );
  Assert.WillRaise(
    procedure
    begin
      BuildWatchExpression( 'Form1', '  ' );
    end, EArgumentException );

end;

procedure TTestWatchPropertyGroupsCore.BuildWatchExpressions_InOrder;
begin

  var aExpressions  := BuildWatchExpressions( 'Button1', [ 'Left', '.Font.Size', 'Top' ] );
  Assert.AreEqual( 'Button1.Left|Button1.Font.Size|Button1.Top', string.Join( '|', aExpressions ), False );
  Assert.AreEqual( 0, Length( BuildWatchExpressions( 'Button1', [ ] ) ) );

end;

procedure TTestWatchPropertyGroupsCore.GroupNameProblem_Cases;
begin

  var aGroups       : TWatchPropertyGroups := [ TWatchPropertyGroup.New( 'Bounds', [ 'Left' ] ),
    TWatchPropertyGroup.New( 'Text', [ 'Caption' ] ) ];
  Assert.AreEqual( 'Give the group a name.', GroupNameProblem( '  ', '', aGroups ), False );
  Assert.AreEqual( 'There is already a group named bounds.', GroupNameProblem( ' bounds ', '', aGroups ), False );
  Assert.AreEqual( 'There is already a group named Text.', GroupNameProblem( 'Text', 'Bounds', aGroups ), False );
  Assert.AreEqual( '', GroupNameProblem( 'BOUNDS', 'Bounds', aGroups ), 'its own name, in another case' );
  Assert.AreEqual( '', GroupNameProblem( 'Sizes', '', aGroups ), 'a new name' );
  Assert.AreEqual( '', GroupNameProblem( 'Sizes', 'Bounds', aGroups ), 'a rename' );

end;

procedure TTestWatchPropertyGroupsCore.IndexOfGroup_FindsByName;
begin

  var aGroups       : TWatchPropertyGroups := [ TWatchPropertyGroup.New( 'Bounds', [ ] ),
    TWatchPropertyGroup.New( 'Text', [ ] ) ];
  Assert.AreEqual( 1, IndexOfGroup( aGroups, ' TEXT ' ) );
  Assert.AreEqual( 0, IndexOfGroup( aGroups, 'bounds' ) );
  Assert.AreEqual( -1, IndexOfGroup( aGroups, 'Colours' ) );
  Assert.AreEqual( -1, IndexOfGroup( [ ], 'Bounds' ) );

end;

procedure TTestWatchPropertyGroupsCore.Store_RoundTrip;
begin

  var aSaved        : TWatchPropertyGroups := [
    TWatchPropertyGroup.New( 'Bounds "main"; a,b', [ 'Left', '.Items[0]', 'Path\Name', 'Width;Height' ] ),
    TWatchPropertyGroup.New( 'Größe €', [ 'Caption', 'Format(''%d'', [1])' ] ),
    TWatchPropertyGroup.New( 'Empty', [ ] ) ];
  var rStore        := TWatchGroupStore.FromText( '' );
  rStore.Replace( aSaved );
  // Only the text reaches the settings file: read back as the next IDE session would
  var rLoaded       := TWatchGroupStore.FromText( rStore.Text );
  Assert.IsTrue( rLoaded.CanChange, rLoaded.Problem );
  Assert.AreEqual( 3, Length( rLoaded.Groups ) );
  for var iIndex := 0 to High( aSaved ) do
  begin
    Assert.AreEqual( aSaved[ iIndex ].Name, rLoaded.Groups[ iIndex ].Name, False );
    Assert.AreEqual( string.Join( #1, aSaved[ iIndex ].Properties ),
      string.Join( #1, rLoaded.Groups[ iIndex ].Properties ), False );
  end;

end;

procedure TTestWatchPropertyGroupsCore.Store_NothingStored_NoGroups;
begin

  for var sText in [ '', '  ', '[]' ] do
  begin
    var rStore      := TWatchGroupStore.FromText( sText );
    Assert.AreEqual( 0, Length( rStore.Groups ), sText );
    Assert.IsTrue( rStore.CanChange, sText );
    Assert.AreEqual( '', rStore.Problem, False, sText );
  end;
  var rStore        := TWatchGroupStore.FromText( '' );
  rStore.Replace( [ TWatchPropertyGroup.New( 'A', [ 'B' ] ) ] );
  rStore.Replace( [ ] );
  Assert.AreEqual( 0, Length( TWatchGroupStore.FromText( rStore.Text ).Groups ), 'the emptied list' );

end;

procedure TTestWatchPropertyGroupsCore.Store_Damaged_KeptAndRefusesChange;
begin

  const cDamaged    = '[{"name":"Bounds","properties":["Left"]},{"name":';
  var rStore        := TWatchGroupStore.FromText( cDamaged );
  Assert.IsFalse( rStore.CanChange );
  Assert.AreNotEqual( '', rStore.Problem, 'the reason is kept for the user' );
  Assert.AreEqual( 0, Length( rStore.Groups ), 'none of the user''s groups is offered' );
  Assert.AreEqual( cDamaged, rStore.Text, False, 'written back unchanged' );
  Assert.WillRaise(
    procedure
    begin
      rStore.Replace( [ TWatchPropertyGroup.New( 'New', [ 'Caption' ] ) ] );
    end, EWatchGroupStoreError );
  Assert.AreEqual( cDamaged, rStore.Text, False, 'still unchanged after the refusal' );

end;

procedure TTestWatchPropertyGroupsCore.GroupsFromText_Unreadable_Raises;
begin

  for var sText in [ 'not json', '[', '{}', '"text"', '[1]', '[{"properties":[]}]', '[{"name":" ","properties":[]}]',
    '[{"name":7,"properties":[]}]', '[{"name":"A"}]', '[{"name":"A","properties":"B"}]',
    '[{"name":"A","properties":[1]}]', '[{"name":"A","properties":[]},{"name":"a","properties":[]}]',
    '[] trailing' ] do
    Assert.WillRaise(
      procedure
      begin
        GroupsFromText( sText );
      end, EWatchGroupStoreError, sText );

end;

procedure TTestWatchPropertyGroupsCore.GroupsFromText_CleansProperties;
begin

  var aGroups       := GroupsFromText( '[{"name":"  Bounds ","properties":[" Left ","","Top","left","  "]}]' );
  Assert.AreEqual( 1, Length( aGroups ) );
  Assert.AreEqual( 'Bounds', aGroups[ 0 ].Name, False );
  Assert.AreEqual( 'Left|Top', string.Join( '|', aGroups[ 0 ].Properties ), False );
  aGroups           := GroupsFromText( '[{"name":"G","properties":["A\r\nB"," A\r\nB ","C"]}]' );
  Assert.AreEqual( 2, Length( aGroups[ 0 ].Properties ), 'a line break inside a name does not split it' );
  Assert.AreEqual( 'A'#13#10'B', aGroups[ 0 ].Properties[ 0 ], False );
  Assert.AreEqual( 'C', aGroups[ 0 ].Properties[ 1 ], False );

end;

procedure TTestWatchPropertyGroupsCore.ClampEditSize_KeepsAndClamps;
begin

  var iWidth        := cDefaultEditWidth;
  var iHeight       := cDefaultEditHeight;
  ClampEditSize( iWidth, iHeight );
  Assert.AreEqual( 420, iWidth, 'default width' );
  Assert.AreEqual( 320, iHeight, 'default height' );
  iWidth            := 640;
  iHeight           := 480;
  ClampEditSize( iWidth, iHeight );
  Assert.AreEqual( 640, iWidth );
  Assert.AreEqual( 480, iHeight );
  iWidth            := 10;
  iHeight           := -5;
  ClampEditSize( iWidth, iHeight );
  Assert.AreEqual( 300, iWidth, 'width clamped up' );
  Assert.AreEqual( 240, iHeight, 'height clamped up' );
  iWidth            := 99999;
  iHeight           := 4001;
  ClampEditSize( iWidth, iHeight );
  Assert.AreEqual( 4000, iWidth, 'width clamped down' );
  Assert.AreEqual( 4000, iHeight, 'height clamped down' );

end;

procedure TTestWatchPropertyGroupsCore.OutcomeText_EachOutcome;
begin

  Assert.AreEqual( '''abc''', OutcomeText( weoValue, '''abc''' ), False );
  Assert.AreEqual( '', OutcomeText( weoValue, '' ), 'an empty value stays empty' );
  Assert.AreEqual( 'Undeclared identifier: ''Foo''', OutcomeText( weoError, 'Undeclared identifier: ''Foo''' ),
    False );
  Assert.AreEqual( '(the debugger could not evaluate this, and gave no reason)', OutcomeText( weoError, '  ' ), False );
  Assert.AreEqual( '(evaluating...)', OutcomeText( weoDeferred, 'junk' ), False );
  Assert.AreEqual( '(the debugger is busy evaluating something else)',
    OutcomeText( weoBusy, 'junk' ), False );
  Assert.AreEqual( 'hit a breakpoint', OutcomeText( weoHalted, 'hit a breakpoint' ), False );
  Assert.AreEqual( sWatchNoReason, OutcomeText( weoHalted, ' ' ), False );
  Assert.AreEqual( '42', CompletionText( 0, '42' ), False );
  Assert.AreEqual( 'Access violation', CompletionText( 1, 'Access violation' ), False );
  Assert.AreEqual( '(the debugger could not evaluate this, and gave no reason)', CompletionText( -1, '' ), False );

end;

procedure TTestWatchPropertyGroupsCore.BuildWatchExpression_ParenthesisesAnExpression;
begin

  Assert.AreEqual( '(a as TFoo).Caption', BuildWatchExpression( 'a as TFoo', 'Caption' ), False );
  Assert.AreEqual( '(@x).Caption', BuildWatchExpression( '@x', 'Caption' ), False );
  Assert.AreEqual( '(a + b).Caption', BuildWatchExpression( ' a + b ', 'Caption' ), False );
  Assert.AreEqual( '(List[0]).Items.Count', BuildWatchExpression( 'List[0]', '.Items.Count' ), False );
  Assert.AreEqual( '(TButton(Sender)).Caption', BuildWatchExpression( 'TButton(Sender)', 'Caption' ), False );
  Assert.AreEqual( '(a..b).Caption', BuildWatchExpression( 'a..b', 'Caption' ), False, 'an empty part' );
  Assert.AreEqual( 'Form1.Button1.Caption', BuildWatchExpression( 'Form1.Button1', 'Caption' ), False );
  Assert.AreEqual( 'Obj.&type.Name', BuildWatchExpression( 'Obj.&type', 'Name' ), False );
  Assert.AreEqual( '_x1.Caption', BuildWatchExpression( '_x1', 'Caption' ), False );
  Assert.IsFalse( IsPlainWatchObject( '' ), 'empty' );
  Assert.IsFalse( IsPlainWatchObject( '1abc' ), 'a digit first' );

end;

procedure TTestWatchPropertyGroupsCore.MarkIfCut_MarksOnlyAFullBuffer;
begin

  Assert.AreEqual( 'abcd' + cWatchCutMarker, MarkIfCut( 'abcd', 5 ), False, 'the buffer filled' );
  Assert.AreEqual( 'abc', MarkIfCut( 'abc', 5 ), False, 'one short of full' );
  Assert.AreEqual( '', MarkIfCut( '', 5 ), False, 'empty' );

end;

procedure TTestWatchPropertyGroupsCore.CompletionLatch_IgnoresAnUnrelatedCompletion;
var
  rLatch            : TWatchCompletionLatch;
begin

  rLatch            := Default( TWatchCompletionLatch );
  Assert.IsFalse( rLatch.Offer( 'Self.Width', '1', 0 ), 'not armed' );
  rLatch.Arm( 'Self.Width' );
  Assert.IsFalse( rLatch.Offer( 'Form1.Caption', 'x', 0 ), 'the Watches pane''s completion' );
  Assert.IsFalse( rLatch.Done, 'still armed' );
  Assert.IsTrue( rLatch.Offer( 'self.width', '42', 0 ), 'the awaited one' );
  Assert.AreEqual( '42', rLatch.Result, False );
  Assert.AreEqual( 'self.width', rLatch.Expression, False );
  Assert.AreEqual( 0, rLatch.ReturnCode );
  Assert.IsFalse( rLatch.Done, 'not done until handed on' );
  rLatch.Seal;
  Assert.IsTrue( rLatch.Done );
  Assert.IsFalse( rLatch.Offer( 'Self.Width', '43', 0 ), 'after the seal' );
  Assert.AreEqual( '42', rLatch.Result, False, 'the taken value kept' );
  rLatch.Arm( 'Self.Height' );
  rLatch.Disarm;
  Assert.IsFalse( rLatch.Offer( 'Self.Height', '9', 0 ), 'disarmed' );

end;

procedure TTestWatchPropertyGroupsCore.GroupsFromText_DuplicateName_SaysHowToRepair;
begin

  Assert.WillRaiseWithMessage(
    procedure
    begin
      GroupsFromText( '[{"name":"Bounds","properties":[]},{"name":"bounds","properties":[]}]' );
    end, EWatchGroupStoreError, 'Two stored groups are named bounds ( names are compared without regard to case ): ' +
    'rename or delete one of them' );

end;

{ TTestWatchGroupRun }

/// <summary>The groups' names, each with its first property.</summary>
/// <param name="AGroups">The groups.</param>
/// <returns>The list, as in <c>A=P;B=Q;</c>.</returns>
function Listed( const AGroups: TWatchPropertyGroups ): string;
begin

  Result            := '';
  for var rGroup in AGroups do
    Result          := Result + rGroup.Name + '=' + rGroup.Properties[ 0 ] + ';';

end;

procedure TTestWatchPropertyGroupsCore.WithGroup_KeepsTheOthers;
begin

  var rStored       : TWatchPropertyGroups := [ TWatchPropertyGroup.New( 'A', [ 'P' ] ),
    TWatchPropertyGroup.New( 'Other IDE', [ 'Q' ] ) ];
  Assert.AreEqual( 'A=X;Other IDE=Q;', Listed( WithGroup( rStored, 'a', TWatchPropertyGroup.New( 'A', [ 'X' ] ) ) ),
    False );
  Assert.AreEqual( 'New=X;Other IDE=Q;', Listed( WithGroup( rStored, 'A', TWatchPropertyGroup.New( 'New', [ 'X' ] ) ) ),
    False );
  Assert.AreEqual( 'A=P;Other IDE=Q;B=X;', Listed( WithGroup( rStored, '', TWatchPropertyGroup.New( 'B', [ 'X' ] ) ) ),
    False );
  Assert.AreEqual( 'A=P;Other IDE=Q;B=X;', Listed( WithGroup( rStored, 'Gone',
    TWatchPropertyGroup.New( 'B', [ 'X' ] ) ) ), False );
  Assert.AreEqual( 'A=P;Other IDE=Q;', Listed( rStored ), False, 'the stored groups themselves are not changed' );

end;

procedure TTestWatchPropertyGroupsCore.WithoutGroup_ByName;
begin

  var rStored       : TWatchPropertyGroups := [ TWatchPropertyGroup.New( 'Other IDE', [ 'Q' ] ),
    TWatchPropertyGroup.New( 'A', [ 'P' ] ) ];
  Assert.AreEqual( 'Other IDE=Q;', Listed( WithoutGroup( rStored, 'a' ) ), False );
  Assert.AreEqual( 'Other IDE=Q;A=P;', Listed( WithoutGroup( rStored, 'Gone' ) ), False );

end;

/// <summary>The text of groups written as <see cref="Listed"/> writes them.</summary>
/// <param name="AListed">Such as <c>A=P;B=Q;</c>.</param>
/// <returns>The text as it is stored.</returns>
function StoredText( const AListed: string ): string;
begin

  var raGroups      : TWatchPropertyGroups := nil;
  for var sGroup in AListed.Split( [ ';' ], TStringSplitOptions.ExcludeEmpty ) do
  begin
    var saParts     := sGroup.Split( [ '=' ] );
    raGroups        := raGroups + [ TWatchPropertyGroup.New( saParts[ 0 ], [ saParts[ 1 ] ] ) ];
  end;
  Result            := GroupsToText( raGroups );

end;

procedure TTestWatchPropertyGroupsCore.MergedGroupStore_KeepsUnsavedChanges;

  procedure Check( const ABase, AOurs, AStored, AExpected, ACase: string );
  begin
    var rMerged     := MergedGroupStore( StoredText( ABase ), TWatchGroupStore.FromText( StoredText( AOurs ) ),
      StoredText( AStored ) );
    Assert.AreEqual( AExpected, Listed( rMerged.Groups ), False, ACase );
    Assert.AreEqual( StoredText( AExpected ), rMerged.Text, False, ACase + ', the text' );
  end;

begin

  Check( 'A=1;', 'A=1;B=2;', 'A=1;', 'A=1;B=2;', 'unsaved new group' );
  Check( 'A=1;B=2;', 'A=1;', 'A=1;B=2;', 'A=1;', 'unsaved deletion' );
  Check( 'A=1;', 'A=1;', 'A=1;C=3;', 'A=1;C=3;', 'nothing unsaved' );
  Check( 'A=1;', 'A=1;B=2;', 'A=1;B=2;', 'A=1;B=2;', 'saved since' );
  Check( '', 'B=2;', 'C=3;', 'C=3;B=2;', 'both added the first' );
  Check( 'A=1;D=4;', 'A=9;B=2;', 'A=1;D=4;C=3;', 'A=9;C=3;B=2;', 'changed, deleted and added against an addition' );
  Check( 'A=1;D=4;', 'A=1;D=4;B=2;', 'A=1;', 'A=1;B=2;', 'the other IDE deleted one' );
  Check( 'A=1;', 'a=1;', 'A=1;C=3;', 'a=1;C=3;', 'renamed in case only' );
  Check( 'A=1;', 'A=2;', 'A=3;', 'A=2;', 'both changed one' );
  Check( 'A=1;B=2;', 'B=2;', 'A=3;B=2;', 'A=3;B=2;', 'deleted here, edited there' );
  Check( 'A=1;B=2;', 'A=9;B=2;', 'B=2;', 'B=2;A=9;', 'edited here, deleted there' );

end;

procedure TTestWatchPropertyGroupsCore.EditUndoesStored_OnlyAnotherIdesChange;
var
  rStored           : TWatchPropertyGroup;
begin

  var rOther        := TWatchPropertyGroup.New( 'Other', [ 'X' ] );
  var rBefore       := TWatchPropertyGroup.New( 'Position', [ 'Left', 'Top' ] );
  var rEdited       := TWatchPropertyGroup.New( 'Place', [ 'Left' ] );
  Assert.IsFalse( EditUndoesStored( [ rOther, rBefore ], rBefore, rEdited, rStored ), 'as the edit started' );
  Assert.IsTrue( EditUndoesStored( [ rOther, TWatchPropertyGroup.New( 'position', [ 'Left', 'Top', 'Width' ] ) ],
    rBefore, rEdited, rStored ), 'a property added' );
  Assert.AreEqual( 'Left,Top,Width', string.Join( ',', rStored.Properties ), False, 'what is stored' );
  Assert.IsTrue( EditUndoesStored( [ TWatchPropertyGroup.New( 'Position', [ 'Top', 'Left' ] ) ], rBefore, rEdited,
    rStored ), 'another order' );
  Assert.IsFalse( EditUndoesStored( [ TWatchPropertyGroup.New( 'Position', [ 'Width' ] ) ], rBefore,
    TWatchPropertyGroup.New( 'Position', [ 'Width' ] ), rStored ), 'the same change made here' );
  Assert.IsFalse( EditUndoesStored( [ rOther ], rBefore, rEdited, rStored ), 'gone' );
  Assert.IsFalse( EditUndoesStored( [ rOther ], TWatchPropertyGroup.New( '', [ ] ), rEdited, rStored ), 'a new group' );

end;

procedure TTestWatchPropertyGroupsCore.MergedGroupStore_UnreadableTextIsTaken;
begin

  var rMerged       := MergedGroupStore( StoredText( 'A=1;' ), TWatchGroupStore.FromText( StoredText( 'A=1;B=2;' ) ),
    'not groups' );
  Assert.AreEqual( 'not groups', rMerged.Text, False );
  Assert.IsFalse( rMerged.CanChange );
  // And readable again, the file's groups are taken
  Assert.AreEqual( 'C=3;', Listed( MergedGroupStore( 'not groups', rMerged, StoredText( 'C=3;' ) ).Groups ), False );

end;

procedure TTestWatchPropertyGroupsCore.ReadStoredGroupsText_AsTheFileIs;
begin

  // In a folder of its own, as the settings file is: security software can refuse a rename in the temporary folder itself
  var sFolder       := TPath.Combine( TPath.GetTempPath, 'DDevExtWatchTest-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( sFolder );
  var sFile         := TPath.Combine( sFolder, 'Settings.xml' );
  try
    var sText       := GroupsToText( [ TWatchPropertyGroup.New( 'A & <B>', [ 'P' ] ) ] );
    var sRead       : string;
    var intfDocument := NewXmlDocument( );
    intfDocument.DocumentElement := intfDocument.CreateElement( 'DDevExtensions', '' );
    intfDocument.SaveToFile( sFile );
    Assert.IsFalse( ReadStoredGroupsText( sFile, sRead ), 'no node yet' );
    var intfNode    := intfDocument.DocumentElement.AddChild( 'WatchPropertyGroups' );
    intfDocument.SaveToFile( sFile );
    Assert.IsTrue( ReadStoredGroupsText( sFile, sRead ) );
    Assert.AreEqual( '', sRead, 'a node with no groups' );
    intfNode.AddChild( 'Groups' ).NodeValue := sText;
    intfDocument.SaveToFile( sFile );
    Assert.IsTrue( ReadStoredGroupsText( sFile, sRead ) );
    Assert.AreEqual( sText, sRead, False );

    TFile.WriteAllText( sFile, '<DDevExtensions><WatchProp' );
    Assert.WillRaise(
      procedure
      begin
        ReadStoredGroupsText( sFile, sRead );
      end, EInOutError );
    TFile.Delete( sFile );
    Assert.IsFalse( ReadStoredGroupsText( sFile, sRead ), 'no file' );
  finally
    if TFile.Exists( sFile ) then TFile.Delete( sFile );
    // Empty now, or the delete fails and shows a temporary file left behind
    TDirectory.Delete( sFolder );
  end;

end;

procedure TTestWatchGroupRun.Setup;
begin

  FFake             := TFakeWatchEvaluator.Create;
  FEvaluator        := FFake;
  FChanges          := 0;
  FRun              := TWatchGroupRun.Create( FEvaluator,
    procedure
    begin
      Inc( FChanges );
    end );

end;

procedure TTestWatchGroupRun.TearDown;
begin

  FreeAndNil( FRun );
  FFake             := nil;
  FEvaluator        := nil;

end;

function TTestWatchGroupRun.Values: string;
begin

  Result            := '';
  for var iIndex := 0 to High( FRun.Rows ) do
  begin
    if iIndex > 0 then Result := Result + '|';
    Result          := Result + FRun.Rows[ iIndex ].Value;
  end;

end;

procedure TTestWatchGroupRun.Create_NilEvaluator_Raises;
begin

  Assert.WillRaise(
    procedure
    begin
      TWatchGroupRun.Create( nil, nil ).Free;
    end, EArgumentNilException );

end;

procedure TTestWatchGroupRun.Show_EvaluatesEveryRowInOrder;
begin

  FFake.Script( 'S.B', weoError, 'Undeclared identifier' );
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C', 'S.D' ] );
  Assert.AreEqual( 'eval:S.A;eval:S.B;eval:S.C;eval:S.D', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|Undeclared identifier|v:S.C|v:S.D', Values, False );
  Assert.AreEqual( 'S.C', FRun.Rows[ 2 ].Expression, False );
  Assert.AreEqual( 'G', FRun.GroupName, False );
  Assert.AreEqual( '', FRun.Status, False );
  Assert.IsFalse( FRun.Awaiting );
  Assert.IsTrue( FChanges > 0, 'a change notice' );

end;

procedure TTestWatchGroupRun.Show_CannotEvaluate_WaitsForThePause;
begin

  FFake.Ready       := False;
  FFake.Reason      := 'No process is paused.';
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  Assert.AreEqual( 0, FFake.Evaluations, 'nothing evaluated' );
  Assert.AreEqual( '|', Values, False );
  Assert.AreEqual( 'No process is paused.', FRun.Status, False );
  Assert.AreEqual( 1, FChanges, 'one change notice' );
  FFake.Ready       := True;
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 'v:S.A|v:S.B', Values, False );
  Assert.AreEqual( '', FRun.Status, False );

end;

procedure TTestWatchGroupRun.Show_EmptyGroup_SaysSo;
begin

  FRun.Show( 'G', [ ] );
  Assert.AreEqual( 0, FFake.Evaluations );
  Assert.AreEqual( sWatchStatusEmptyGroup, FRun.Status, False );
  FRun.DebugStateChanged( wdsRunning );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 0, FFake.Evaluations, 'still nothing at a pause' );

end;

procedure TTestWatchGroupRun.Deferred_StopsAndAwaits;
begin

  FFake.Script( 'S.B', weoDeferred, 'stale buffer' );
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C' ] );
  Assert.AreEqual( 'eval:S.A;eval:S.B;await', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|' + sWatchEvaluating + '|', Values, False );
  Assert.IsTrue( FRun.Awaiting );
  Assert.IsTrue( FFake.Awaiting );
  Assert.AreEqual( sWatchStatusEvaluating, FRun.Status, False );

end;

procedure TTestWatchGroupRun.Completed_FillsRowAndContinues;
begin

  FFake.Script( 'S.B', weoDeferred );
  FFake.Script( 'S.D', weoDeferred );
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C', 'S.D', 'S.E' ] );
  FFake.CallLog     := '';
  FRun.Completed( 'S.B', '42', 0 );
  Assert.AreEqual( 'stop;eval:S.C;eval:S.D;await', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|42|v:S.C|' + sWatchEvaluating + '|', Values, False );
  FFake.CallLog     := '';
  FRun.Completed( 'S.D', '', 3 );
  Assert.AreEqual( 'stop;eval:S.E', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|42|v:S.C|' + sWatchNoReason + '|v:S.E', Values, False );
  Assert.IsFalse( FRun.Awaiting );
  Assert.AreEqual( '', FRun.Status, False );

end;

procedure TTestWatchGroupRun.Completed_NoneAwaited_Ignored;
begin

  FRun.Show( 'G', [ 'S.A' ] );
  var iChanges      := FChanges;
  FFake.CallLog     := '';
  FRun.Completed( 'S.A', 'late', 0 );
  Assert.AreEqual( '', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A', Values, False );
  Assert.AreEqual( iChanges, FChanges, 'no change notice' );

end;

procedure TTestWatchGroupRun.OwnDeferredRun_NoReEvaluation;
begin

  FFake.Script( 'S.A', weoDeferred );
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  // The debugger runs the process for the getter, then pauses it again
  FRun.DebugStateChanged( wdsRunning );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 1, FFake.Evaluations, 'nothing evaluated while waiting' );
  Assert.IsTrue( FRun.Awaiting, 'still waiting' );
  // A pause during the wait may be the evaluation's own or the user's: the wait goes on, and Refresh is offered
  Assert.AreEqual( sWatchStatusStalled, FRun.Status, False );
  FRun.Completed( 'S.A', '1', 0 );
  Assert.AreEqual( '', FRun.Status, 'the completion clears the stall' );
  Assert.AreEqual( 2, FFake.Evaluations );
  // A pause reported after the completion
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 2, FFake.Evaluations, 'no evaluation for the run''s own pause' );

end;

procedure TTestWatchGroupRun.PauseAfterRunning_ReEvaluates;
begin

  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 2, FFake.Evaluations, 'a pause without running' );
  FRun.DebugStateChanged( wdsRunning );
  Assert.AreEqual( sWatchStatusRunning, FRun.Status, False );
  Assert.AreEqual( 'v:S.A|v:S.B', Values, 'the last pause''s values kept while running' );
  FFake.Script( 'S.A', weoValue, 'new' );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 4, FFake.Evaluations, 'evaluated again' );
  Assert.AreEqual( 'new|v:S.B', Values, False );
  Assert.AreEqual( '', FRun.Status, False );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 4, FFake.Evaluations, 'once per pause' );

end;

procedure TTestWatchGroupRun.MemoryChanged_ReEvaluatesOnce;
var
  iQueued           : Cardinal;
begin

  iQueued           := High( Cardinal );
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      iQueued       := FRun.Epoch;
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.OnEvaluate  := nil;
  FRun.QueuedStateChanged( wdsMemoryChanged, iQueued );
  Assert.AreEqual( 2, FFake.Evaluations, 'a getter''s own change' );
  FFake.Script( 'S.A', weoValue, 'new' );
  var iNow          := FRun.Epoch;
  FRun.QueuedStateChanged( wdsMemoryChanged, iNow );
  FRun.QueuedStateChanged( wdsMemoryChanged, iNow );
  Assert.AreEqual( 'new|v:S.B', Values, False );
  Assert.AreEqual( 4, FFake.Evaluations, 'once for both reports' );
  Assert.AreEqual( '', FRun.Status, False );
  FRun.Clear;
  FRun.QueuedStateChanged( wdsMemoryChanged, FRun.Epoch );
  Assert.AreEqual( 4, FFake.Evaluations, 'no group shown' );

end;

procedure TTestWatchGroupRun.MemoryChanged_HaltedAwaitedOrHidden;
begin

  FFake.Script( 'S.A', weoHalted, 'stopped' );
  FRun.Show( 'G', [ 'S.A' ] );
  FRun.DebugStateChanged( wdsMemoryChanged );
  Assert.AreEqual( 1, FFake.Evaluations, 'halted' );
  Assert.AreEqual( sWatchStatusHalted, FRun.Status, False );
  FFake.Script( 'S.A', weoDeferred );
  FRun.Refresh;
  FRun.DebugStateChanged( wdsMemoryChanged );
  Assert.AreEqual( 2, FFake.Evaluations, 'awaited' );
  Assert.AreEqual( sWatchStatusEvaluating, FRun.Status, False );
  FRun.Completed( 'S.A', 'a', 0 );
  Assert.AreEqual( 'a', Values, False );
  FFake.Script( 'S.A', weoValue, 'b' );
  FFake.Seen        := False;
  FRun.DebugStateChanged( wdsMemoryChanged );
  Assert.AreEqual( 2, FFake.Evaluations, 'hidden' );
  FFake.Seen        := True;
  FRun.Retry;
  Assert.AreEqual( 'b', Values, 'shown again' );

end;

procedure TTestWatchGroupRun.ProcessSwitched_ReEvaluates;
begin

  FRun.Show( 'G', [ 'S.A' ] );
  FFake.Process     := 2;
  FFake.Script( 'S.A', weoValue, 'second' );
  FRun.QueuedStateChanged( wdsPaused, FRun.Epoch );
  Assert.AreEqual( 'second', Values, False );
  FRun.QueuedStateChanged( wdsPaused, FRun.Epoch );
  Assert.AreEqual( 2, FFake.Evaluations, 'the same process again' );
  FFake.Script( 'S.A', weoDeferred );
  FRun.Refresh;
  FFake.Process     := 1;
  FFake.Script( 'S.A', weoValue, 'first' );
  FFake.CallLog     := '';
  FRun.QueuedStateChanged( wdsPaused, FRun.Epoch );
  Assert.AreEqual( 'stop;eval:S.A', FFake.CallLog, 'the other process''s wait stops first' );
  Assert.AreEqual( 'first', Values, False );

end;

procedure TTestWatchGroupRun.ProcessSwitchedDuringEvaluation_ReEvaluates;
var
  iQueued           : Cardinal;
begin

  // The report is posted during the evaluation, and handled after the run
  iQueued           := High( Cardinal );
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FFake.OnEvaluate := nil;
      FFake.Process := 2;
      FFake.Script( 'S.A', weoValue, 'second' );
      iQueued       := FRun.Epoch;
    end;
  FRun.Show( 'G', [ 'S.A' ] );
  Assert.AreEqual( 'second', Values, 'before the report' );
  FRun.QueuedStateChanged( wdsPaused, iQueued );
  Assert.AreEqual( 2, FFake.Evaluations, 'the report adds nothing' );
  // The report is handled during the evaluation, whose messages the debugger pumps
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FFake.OnEvaluate := nil;
      FFake.Process := 1;
      FFake.Script( 'S.B', weoValue, 'first' );
      FRun.QueuedStateChanged( wdsPaused, FRun.Epoch );
    end;
  FRun.Show( 'G', [ 'S.B' ] );
  Assert.AreEqual( 4, FFake.Evaluations, 'handled during the run' );
  Assert.AreEqual( 'first', Values, False );
  Assert.IsFalse( FRun.Busy );

end;

procedure TTestWatchGroupRun.ProcessSwitchedWhenHalted_ReEvaluates;
begin

  FFake.Script( 'S.A', weoHalted, 'stopped' );
  FRun.Show( 'G', [ 'S.A' ] );
  FFake.Process     := 2;
  FFake.Script( 'S.A', weoValue, 'second' );
  FRun.QueuedStateChanged( wdsPaused, FRun.Epoch );
  Assert.AreEqual( 'second', Values, 'after a halt' );
  Assert.IsFalse( FRun.Halted );
  // The real evaluator compares the place before with that of the other process's thread, and reports a halt
  FFake.Script( 'S.A', weoHalted, 'stopped' );
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FFake.OnEvaluate := nil;
      FFake.Process := 1;
      FFake.Script( 'S.A', weoValue, 'first' );
    end;
  FRun.Refresh;
  Assert.AreEqual( 'first', Values, 'during an evaluation' );
  Assert.IsFalse( FRun.Halted );
  FFake.Script( 'S.A', weoDeferred );
  FRun.Refresh;
  FFake.Process     := 2;
  FFake.Script( 'S.A', weoValue, 'again' );
  FRun.Completed( 'S.A', 'old', 0, True );
  Assert.AreEqual( 'again', Values, 'at a completion' );
  Assert.IsFalse( FRun.Halted );

end;

procedure TTestWatchGroupRun.ProcessSwitchedBetweenRows_StartsAgain;
begin

  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if AExpression <> 'S.B' then Exit;
      FFake.OnEvaluate := nil;
      FFake.Process := 2;
      FFake.Script( 'S.A', weoValue, 'second' );
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C' ] );
  Assert.AreEqual( 'second|v:S.B|v:S.C', Values, False );
  Assert.AreEqual( 5, FFake.Evaluations );
  Assert.AreEqual( '', FRun.Status, False );

end;

procedure TTestWatchGroupRun.MemoryChanged_HiddenWhileBusy_StartsAgain;
begin

  FFake.Script( 'S.B', weoBusy );
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.Seen        := False;
  FRun.DebugStateChanged( wdsMemoryChanged );
  FFake.Seen        := True;
  FFake.Script( 'S.A', weoValue, 'new' );
  FFake.Script( 'S.B', weoValue, 'b' );
  FRun.Retry;
  Assert.AreEqual( 'new|b', Values, False );
  Assert.AreEqual( '', FRun.Status, False );
  Assert.IsFalse( FFake.RetryDue );

end;

procedure TTestWatchGroupRun.NoProcess_ClearsAndStopsWaiting;
begin

  FFake.Script( 'S.B', weoDeferred );
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.CallLog     := '';
  FRun.DebugStateChanged( wdsNoProcess );
  Assert.AreEqual( 'stop', FFake.CallLog, False );
  Assert.IsFalse( FFake.Awaiting );
  Assert.IsFalse( FRun.Awaiting );
  Assert.AreEqual( '|', Values, False );
  Assert.AreEqual( sWatchStatusNoProcess, FRun.Status, False );
  FFake.Script( 'S.B', weoValue, 'b' );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 'v:S.A|b', Values, 'the next session''s first pause' );

end;

procedure TTestWatchGroupRun.ShowWhileAwaiting_StopsTheWait;
begin

  FFake.Script( 'S.A', weoDeferred );
  FRun.Show( 'G', [ 'S.A' ] );
  FFake.CallLog     := '';
  FRun.Show( 'H', [ 'T.X' ] );
  Assert.AreEqual( 'stop;eval:T.X', FFake.CallLog, False );
  Assert.AreEqual( 'H', FRun.GroupName, False );
  FRun.Completed( 'S.A', 'old', 0 );
  Assert.AreEqual( 'v:T.X', Values, 'the late completion is not taken' );
  FFake.Script( 'T.X', weoDeferred );
  FRun.Refresh;
  FFake.CallLog     := '';
  FRun.Refresh;
  Assert.AreEqual( 'stop;eval:T.X;await', FFake.CallLog, 'Refresh stops the wait first' );
  // Awaiting the third row, then a group of one: the wait goes before the rows shrink
  FFake.Script( 'T.X', weoValue, 'x' );
  FFake.Script( 'U.C', weoDeferred );
  FRun.Show( 'U', [ 'U.A', 'U.B', 'U.C' ] );
  FFake.CallLog     := '';
  FRun.Show( 'V', [ 'V.A' ] );
  Assert.AreEqual( 'stop;eval:V.A', FFake.CallLog, False );
  Assert.AreEqual( 'v:V.A', Values, False );

end;

procedure TTestWatchGroupRun.Cancel_StopsOnlyAWait;
begin

  FFake.Script( 'S.A', weoDeferred );
  FRun.Show( 'G', [ 'S.A' ] );
  FFake.CallLog     := '';
  FRun.Cancel;
  Assert.AreEqual( 'stop', FFake.CallLog, False );
  Assert.IsFalse( FRun.Awaiting );
  // Cancelled again, with nothing awaited now: nothing is asked of the debugger
  FFake.CallLog     := '';
  FRun.Cancel;
  Assert.AreEqual( '', FFake.CallLog, 'nothing awaited' );

end;

procedure TTestWatchGroupRun.QueuedStateFromOwnEvaluation_Dropped;
var
  iQueued           : Cardinal;
begin

  // The getter behind S.A runs the process; the debugger reports it, and the feature posts both states
  iQueued           := High( Cardinal );
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if AExpression = 'S.A' then iQueued := FRun.Epoch;
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.OnEvaluate  := nil;
  Assert.AreEqual( 2, FFake.Evaluations );
  FRun.QueuedStateChanged( wdsRunning, iQueued );
  FRun.QueuedStateChanged( wdsPaused, iQueued );
  Assert.AreEqual( 2, FFake.Evaluations, 'the evaluation''s own states evaluate nothing' );
  Assert.AreEqual( '', FRun.Status, 'not reported as running' );
  // The user steps: states posted now are taken
  var iNow          := FRun.Epoch;
  FRun.QueuedStateChanged( wdsRunning, iNow );
  Assert.AreEqual( sWatchStatusRunning, FRun.Status, False );
  FRun.QueuedStateChanged( wdsPaused, iNow );
  Assert.AreEqual( 4, FFake.Evaluations, 'the user''s pause evaluates again' );

end;

procedure TTestWatchGroupRun.ReentrantRefreshOrShow_StartsAgainAfterTheEvaluation;
var
  bDone             : Boolean;
begin

  bDone             := False;
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if not bDone and ( AExpression = 'S.A' ) then
      begin
        bDone       := True;
        FRun.Refresh;
      end;
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  Assert.AreEqual( 'eval:S.A;eval:S.B', FFake.CallLog, 'the Refresh during the evaluation is ignored' );
  Assert.AreEqual( 'v:S.A|v:S.B', Values, False );
  Assert.AreEqual( '', FRun.Status, False );
  Assert.IsFalse( FRun.Busy, 'not busy afterwards' );
  var bBusy         := False;
  var sStatus       := '';
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      bBusy         := FRun.Busy;
      sStatus       := FRun.Status;
    end;
  FRun.Refresh;
  Assert.IsTrue( bBusy, 'busy while evaluating' );
  Assert.AreEqual( sWatchStatusEvaluating, sStatus, False );
  // A shorter group shown while the second of three rows is evaluated
  FFake.CallLog     := '';
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if AExpression = 'U.B' then FRun.Show( 'V', [ 'V.A' ] );
    end;
  FRun.Show( 'U', [ 'U.A', 'U.B', 'U.C' ] );
  Assert.AreEqual( 'eval:U.A;eval:U.B;eval:V.A', FFake.CallLog, False );
  Assert.AreEqual( 'V', FRun.GroupName, False );
  Assert.AreEqual( 'v:V.A', Values, False );

end;

procedure TTestWatchGroupRun.StateDuringEvaluation_Deferred;
begin

  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FRun.DebugStateChanged( wdsRunning );
      FRun.DebugStateChanged( wdsPaused );
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  Assert.AreEqual( 'eval:S.A;eval:S.B', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|v:S.B', Values, False );
  Assert.AreEqual( '', FRun.Status, False );
  FFake.CallLog     := '';
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FRun.DebugStateChanged( wdsNoProcess );
    end;
  FRun.Refresh;
  Assert.AreEqual( 'eval:S.A', FFake.CallLog, 'the run stops when the evaluation returns' );
  Assert.AreEqual( '|', Values, False );
  Assert.AreEqual( sWatchStatusNoProcess, FRun.Status, False );

end;

procedure TTestWatchGroupRun.Completed_OtherExpression_Ignored;
begin

  FFake.Script( 'Self.Font.Size', weoDeferred );
  FRun.Show( 'G', [ 'Self.Font.Size', 'Self.Width' ] );
  FFake.CallLog     := '';
  FRun.Completed( 'Self.Height', '9', 0 );
  Assert.AreEqual( '', FFake.CallLog, 'another expression''s completion' );
  Assert.IsTrue( FRun.Awaiting );
  FRun.Completed( '  self.font.SIZE ', '8', 0 );
  Assert.AreEqual( 'stop;eval:Self.Width', FFake.CallLog, False );
  Assert.AreEqual( '8|v:Self.Width', Values, False );
  Assert.IsTrue( SameWatchExpression( 'Self.Width', '' ), 'no expression given' );
  Assert.IsFalse( SameWatchExpression( 'Self.Width', 'Self.Widths' ) );
  Assert.IsTrue( SameWatchExpression( '(a as TFoo).Items[ 1 ]', '(a as TFoo).Items[1]' ), 'spaced by the debugger' );

end;

procedure TTestWatchGroupRun.Halted_NoAutomaticEvaluationUntilTheUserAsks;
begin

  FFake.Script( 'S.B', weoHalted, 'Expression execution hit a breakpoint' );
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C' ] );
  Assert.AreEqual( 'eval:S.A;eval:S.B', FFake.CallLog, 'nothing evaluated where the process was left' );
  Assert.AreEqual( 'v:S.A|Expression execution hit a breakpoint|', Values, False );
  Assert.IsTrue( FRun.Halted );
  Assert.AreEqual( sWatchStatusHalted, FRun.Status, False );
  FRun.DebugStateChanged( wdsRunning );
  Assert.AreEqual( sWatchStatusHalted, FRun.Status, 'running keeps the Refresh sentence' );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 2, FFake.Evaluations, 'a pause evaluates nothing' );
  FFake.Script( 'S.B', weoValue, 'b' );
  FRun.Refresh;
  Assert.AreEqual( 5, FFake.Evaluations, 'Refresh evaluates' );
  Assert.IsFalse( FRun.Halted );
  Assert.AreEqual( '', FRun.Status, False );
  // Halted again, then the process ends: the next session evaluates by itself
  FFake.Script( 'S.B', weoHalted );
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  Assert.IsTrue( FRun.Halted );
  FRun.DebugStateChanged( wdsNoProcess );
  Assert.IsFalse( FRun.Halted );
  FFake.Script( 'S.B', weoValue, 'b' );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 'v:S.A|b', Values, 'the next session''s first pause' );

end;

procedure TTestWatchGroupRun.IndexOfWatchThread_OnlyALiveThread;
begin

  var aLive         : TArray<TWatchThreadKey> := [ TWatchThreadKey.Make( 10, 100 ), TWatchThreadKey.Make( 20, 200 ),
    TWatchThreadKey.Make( 20, 201 ) ];
  Assert.AreEqual( 2, IndexOfWatchThread( TWatchThreadKey.Make( 20, 201 ), aLive ), 'a live thread of a live process' );
  Assert.AreEqual( 0, IndexOfWatchThread( TWatchThreadKey.Make( 10, 100 ), aLive ), 'the first' );
  Assert.AreEqual( -1, IndexOfWatchThread( TWatchThreadKey.Make( 10, 200 ), aLive ),
    'the thread id alone, in another process, is not the thread' );
  Assert.AreEqual( -1, IndexOfWatchThread( TWatchThreadKey.Make( 20, 202 ), aLive ), 'a thread that has ended' );
  Assert.AreEqual( -1, IndexOfWatchThread( TWatchThreadKey.Make( 10, 100 ), [ ] ), 'the process has gone' );

end;

procedure TTestWatchGroupRun.Completed_Halted_StopsTheRun;
begin

  FFake.Script( 'S.B', weoDeferred );
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C' ] );
  FFake.CallLog     := '';
  FRun.Completed( 'S.B', '5', 0, True );
  Assert.AreEqual( 'stop', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|5|', Values, False );
  Assert.IsTrue( FRun.Halted );
  Assert.IsFalse( FRun.Awaiting );
  Assert.AreEqual( sWatchStatusHalted, FRun.Status, False );
  FRun.DebugStateChanged( wdsRunning );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 'stop', FFake.CallLog, False, 'nothing evaluated by itself after the halt' );

end;

procedure TTestWatchGroupRun.AwaitFails_NoPendingRow;
begin

  FFake.Script( 'S.B', weoDeferred );
  FFake.FailAwait   := True;
  Assert.WillNotRaiseAny(
    procedure
    begin
      FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C' ] );
    end, 'the thread having gone is shown, not raised' );
  Assert.AreEqual( 'v:S.A|' + sWatchProcessEnded + '|', Values, False, 'the row says the process ended' );
  Assert.AreEqual( 'eval:S.A;eval:S.B;await', FFake.CallLog, False, 'nothing evaluated after it' );
  Assert.IsFalse( FRun.Awaiting, 'no row pending' );
  Assert.IsFalse( FRun.Busy );
  FFake.FailAwait   := False;
  FFake.CallLog     := '';
  FRun.Completed( 'S.B', 'late', 0 );
  Assert.AreEqual( '', FFake.CallLog, False, 'a completion with nothing pending is ignored' );

end;

procedure TTestWatchGroupRun.EvaluateRaises_SaidAndNotBusy;
begin

  var bShownBusy    := False;
  var oRun          : TWatchGroupRun := nil;
  oRun              := TWatchGroupRun.Create( FEvaluator,
    procedure
    begin
      bShownBusy    := oRun.Busy;
    end );
  try
    FFake.OnEvaluate :=
      procedure( AExpression: string )
      begin
        if AExpression = 'S.B' then raise EInvalidOpException.Create( 'no current thread' );
      end;
    Assert.WillRaiseWithMessage(
      procedure
      begin
        oRun.Show( 'G', [ 'S.A', 'S.B' ] );
      end, EInvalidOpException, 'no current thread' );
    Assert.IsFalse( bShownBusy, 'the last notice says not busy' );
    Assert.Contains( oRun.Status, 'no current thread' );
    Assert.AreEqual( 'v:S.A', oRun.Rows[ 0 ].Value, False, 'the row read before it stays' );
    FFake.OnEvaluate := nil;
    oRun.Refresh;
    Assert.AreEqual( 'v:S.B', oRun.Rows[ 1 ].Value, False, 'Refresh works' );
    Assert.AreEqual( '', oRun.Status, False );
  finally
    FFake.OnEvaluate := nil;
    oRun.Free;
  end;

end;

procedure TTestWatchGroupRun.EvaluateRaises_ProcessEnded;
begin

  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if AExpression <> 'S.B' then Exit;
      FRun.DebugStateChanged( wdsNoProcess );
      raise EInvalidOpException.Create( 'no paused process' );
    end;
  Assert.WillRaise(
    procedure
    begin
      FRun.Show( 'G', [ 'S.A', 'S.B' ] );
    end, EInvalidOpException );
  FFake.OnEvaluate  := nil;
  Assert.AreEqual( '|', Values, False );
  Assert.AreEqual( sWatchStatusNoProcess, FRun.Status, False );

end;

procedure TTestWatchGroupRun.EvaluateRaises_NewGroupChosen;
begin

  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if AExpression <> 'S.A' then Exit;
      FRun.Show( 'New', [ 'S.C' ] );
      raise EInvalidOpException.Create( 'no current thread' );
    end;
  Assert.WillRaise(
    procedure
    begin
      FRun.Show( 'G', [ 'S.A' ] );
    end, EInvalidOpException );
  FFake.OnEvaluate  := nil;
  Assert.AreEqual( sWatchStatusNotRead, FRun.Status, False );
  Assert.IsFalse( FRun.Busy );
  FRun.Refresh;
  Assert.AreEqual( 'v:S.C', FRun.Rows[ 0 ].Value, False );

end;

procedure TTestWatchGroupRun.WaitEndsWithProcess_Cases;
begin

  var rWait         := TWatchThreadKey.Make( 20, 200 );
  Assert.IsTrue( WaitEndsWithProcess( True, rWait, 20 ), 'the awaited process ended' );
  Assert.IsFalse( WaitEndsWithProcess( True, rWait, 21 ), 'another process ended' );
  Assert.IsFalse( WaitEndsWithProcess( False, rWait, 20 ), 'nothing awaited' );

end;

procedure TTestWatchGroupRun.EvaluationHalted_Cases;
begin

  var rHere         := TWatchStopPlace.At( 7, 'C:\P\Unit1.pas', 40 );
  Assert.IsFalse( EvaluationHalted( rHere, rHere, 'Width = 10', False ), 'the same place' );
  Assert.IsFalse( EvaluationHalted( rHere, TWatchStopPlace.At( 7, 'c:\p\UNIT1.PAS', 40 ), '', False ), 'file case' );
  Assert.IsTrue( EvaluationHalted( rHere, TWatchStopPlace.At( 7, 'C:\P\Unit1.pas', 12 ), '', False ), 'another line' );
  Assert.IsTrue( EvaluationHalted( rHere, TWatchStopPlace.At( 8, 'C:\P\Unit1.pas', 40 ), '', False ),
    'another thread' );
  Assert.IsTrue( EvaluationHalted( rHere, TWatchStopPlace.At( 7, 'C:\P\Unit2.pas', 40 ), '', False ), 'another file' );
  Assert.IsTrue( EvaluationHalted( rHere, TWatchStopPlace.Unknown, '', False ), 'no thread left' );
  Assert.IsTrue( EvaluationHalted( rHere, rHere,
    'The process has been Left at the point where it was interrupted, use "thread return -x"', True ), 'the words' );
  Assert.IsFalse( EvaluationHalted( TWatchStopPlace.Unknown, TWatchStopPlace.Unknown, 'x', True ), 'unknown before' );
  Assert.IsTrue( EvaluationHalted( TWatchStopPlace.Unknown, rHere, cWatchLeftInterruptedText, True ),
    'words, unknown before' );
  Assert.IsFalse( EvaluationHalted( rHere, rHere,
    'Expression execution was interrupted. The process has been returned to the state before expression ' +
    'evaluation.', True ), 'returned to where it was' );
  Assert.IsFalse( EvaluationHalted( rHere, rHere, '''' + cWatchLeftInterruptedText + '''', False ),
    'a string value holding the words is no halt' );
  Assert.IsFalse( EvaluationHalted( TWatchStopPlace.Unknown, rHere, cWatchLeftInterruptedText, False ),
    'nor with the place before unknown' );

end;

procedure TTestWatchGroupRun.ProcessEnded_StatusSaysSo;
begin

  FRun.Show( 'G', [ 'S.A' ] );
  var iQueued       := FRun.Epoch;
  FRun.DebugStateChanged( wdsNoProcess );
  Assert.AreEqual( sWatchStatusNoProcess, FRun.Status, False );
  Assert.AreEqual( 'The process has ended.', sWatchStatusNoProcess, False );
  FRun.QueuedStateChanged( wdsRunning, iQueued );
  Assert.AreEqual( sWatchStatusNoProcess, FRun.Status, 'a running queued before the end is past' );
  Assert.AreEqual( '', Values, False );

end;

procedure TTestWatchGroupRun.ReleasedDuringEvaluation_FreedAfterItUnwinds;
begin

  FFake.Script( 'S.B', weoDeferred );
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      if AExpression = 'S.A' then TWatchGroupRun.ReleaseWhenIdle( FRun );
    end;
  var iChanges      := FChanges;
  // The run's own variable is cleared inside; the run is held here only to call it
  var oRun          := FRun;
  oRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.OnEvaluate  := nil;
  Assert.IsNull( FRun, 'released' );
  Assert.AreEqual( 'eval:S.A', FFake.CallLog, False, 'nothing evaluated or awaited after the release' );
  Assert.IsFalse( FFake.Awaiting );
  Assert.AreEqual( iChanges + 1, FChanges, 'only the evaluating notice, sent before the release' );

end;

procedure TTestWatchGroupRun.CancelledDuringDeferredEvaluation_NoWait;
begin

  FFake.Script( 'S.A', weoDeferred );
  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FRun.Cancel;
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.OnEvaluate  := nil;
  Assert.AreEqual( 'eval:S.A', FFake.CallLog, False, 'no wait started' );
  Assert.IsFalse( FRun.Awaiting );
  FRun.Refresh;
  Assert.AreEqual( 1, FFake.Evaluations, 'nothing runs after Cancel' );

end;

procedure TTestWatchGroupRun.Hidden_NothingEvaluatedUntilShown;
begin

  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.Seen        := False;
  Assert.IsFalse( FFake.RetryDue, 'no pause was missed, so nothing is looked at again' );
  for var iStep := 1 to 3 do
  begin
    FRun.DebugStateChanged( wdsRunning );
    Assert.IsFalse( FFake.RetryDue, 'running' );
    FRun.DebugStateChanged( wdsPaused );
    Assert.IsTrue( FFake.RetryDue, 'paused' );
    FRun.Retry;
    FRun.Retry;
  end;
  Assert.AreEqual( 2, FFake.Evaluations, 'hidden' );
  Assert.IsTrue( FFake.RetryDue );
  FFake.Seen        := True;
  FRun.Retry;
  Assert.AreEqual( 4, FFake.Evaluations, 'evaluated once when shown' );
  Assert.AreEqual( 'v:S.A|v:S.B', Values, False );
  Assert.AreEqual( '', FRun.Status, False );
  Assert.IsFalse( FFake.RetryDue );
  FRun.Retry;
  Assert.AreEqual( 4, FFake.Evaluations );

  FFake.Seen        := False;
  FRun.DebugStateChanged( wdsRunning );
  FRun.DebugStateChanged( wdsPaused );
  FRun.DebugStateChanged( wdsNoProcess );
  FFake.Seen        := True;
  Assert.IsFalse( FFake.RetryDue, 'the process ended' );
  FRun.Retry;
  Assert.AreEqual( 4, FFake.Evaluations, 'the process ended meanwhile' );
  Assert.AreEqual( sWatchStatusNoProcess, FRun.Status, False );

end;

procedure TTestWatchGroupRun.HiddenDuringRun_StopsBeforeTheNextRow;
begin

  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FFake.Seen    := False;
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.OnEvaluate  := nil;
  Assert.AreEqual( 'eval:S.A;later', FFake.CallLog, False );
  Assert.IsFalse( FRun.Busy );
  FFake.Seen        := True;
  FRun.Retry;
  Assert.AreEqual( 'eval:S.A;later;eval:S.A;eval:S.B', FFake.CallLog, False );

  FFake.CallLog     := '';
  FFake.Script( 'S.A', weoDeferred );
  FRun.Refresh;
  FFake.Seen        := False;
  FRun.Completed( 'S.A', '1', 0 );
  Assert.AreEqual( 'eval:S.A;await;stop;later', FFake.CallLog, False, 'the next row after a completion' );

end;

procedure TTestWatchGroupRun.HiddenForLong_LooksSlowDownNeverStop;
begin

  FRun.Show( 'G', [ 'S.A' ] );
  FFake.Seen        := False;
  for var iRound := 1 to 2 do
  begin
    FRun.DebugStateChanged( wdsRunning );
    FRun.DebugStateChanged( wdsPaused );
    Assert.AreEqual( cWatchRetryMs, Integer( FFake.RetryDelay ), 'the first look' );
    for var iLook := 1 to cWatchQuickLooks - 1 do
      FRun.Retry;
    Assert.AreEqual( cWatchRetryMs, Integer( FFake.RetryDelay ), 'still quick' );
    FRun.Retry;
    Assert.AreEqual( cWatchSlowRetryMs, Integer( FFake.RetryDelay ), 'slower' );
    for var iLook := 1 to 1000 do
      FRun.Retry;
    Assert.AreEqual( cWatchSlowRetryMs, Integer( FFake.RetryDelay ), 'no slower than that' );
    Assert.IsTrue( FFake.RetryDue, 'never given up' );
  end;
  Assert.AreEqual( 1, FFake.Evaluations, 'nothing evaluated while hidden' );
  FFake.Seen        := True;
  FRun.Retry;
  Assert.AreEqual( 2, FFake.Evaluations, 'taken up once shown' );

  // A busy debugger is asked again at the quick pace
  FFake.Script( 'S.A', weoBusy );
  FRun.Refresh;
  Assert.AreEqual( cWatchRetryMs, Integer( FFake.RetryDelay ), 'busy' );

end;

procedure TTestWatchGroupRun.ShownWhileRunning_WaitsForThePause;
begin

  FRun.Show( 'G', [ 'S.A' ] );
  FFake.Seen        := False;
  FRun.DebugStateChanged( wdsRunning );
  FRun.DebugStateChanged( wdsPaused );
  FRun.DebugStateChanged( wdsRunning );
  FFake.Seen        := True;
  FRun.Retry;
  Assert.AreEqual( 1, FFake.Evaluations );
  Assert.AreEqual( 'v:S.A', Values, False );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 2, FFake.Evaluations );

end;

procedure TTestWatchGroupRun.Clear_StopsTheGroup;
begin

  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FRun.Clear;
  Assert.AreEqual( '', FRun.GroupName, False );
  Assert.AreEqual( 0, Integer( Length( FRun.Rows ) ) );
  Assert.AreEqual( '', FRun.Status, False );
  FRun.DebugStateChanged( wdsRunning );
  FRun.DebugStateChanged( wdsPaused );
  Assert.AreEqual( 2, FFake.Evaluations, 'nothing at the next pause' );

  FFake.OnEvaluate  :=
    procedure( AExpression: string )
    begin
      FRun.Clear;
    end;
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FFake.OnEvaluate  := nil;
  Assert.AreEqual( 3, FFake.Evaluations, 'the run in progress stopped' );
  Assert.AreEqual( '', FRun.Status, False );
  Assert.IsFalse( FRun.Busy );

end;

procedure TTestWatchGroupRun.Busy_TriedAgainFromThatRow;
begin

  FFake.Script( 'S.B', weoBusy );
  FRun.Show( 'G', [ 'S.A', 'S.B', 'S.C' ] );
  Assert.AreEqual( 'eval:S.A;eval:S.B;later', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|' + sWatchBusy + '|', Values, False );
  Assert.AreEqual( sWatchStatusBusy, FRun.Status, False );
  FFake.CallLog     := '';
  FFake.Script( 'S.B', weoValue, 'b' );
  FRun.Retry;
  Assert.AreEqual( 'eval:S.B;eval:S.C', FFake.CallLog, False );
  Assert.AreEqual( 'v:S.A|b|v:S.C', Values, False );
  Assert.AreEqual( '', FRun.Status, False );
  FRun.Retry;
  Assert.AreEqual( 'eval:S.B;eval:S.C', FFake.CallLog, 'no retry is due' );

end;

procedure TTestWatchGroupRun.Busy_GivesUpAndSaysSo;
begin

  FFake.Script( 'S.A', weoBusy );
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  for var iTry := 1 to 3 * cWatchBusyTries do
    FRun.Retry;
  Assert.AreEqual( cWatchBusyTries, FFake.Evaluations );
  Assert.AreEqual( sWatchStatusStayedBusy, FRun.Status, False );
  FRun.Refresh;
  Assert.AreEqual( cWatchBusyTries + 1, FFake.Evaluations );
  Assert.AreEqual( sWatchStatusBusy, FRun.Status, False );

end;

procedure TTestWatchGroupRun.Busy_RetryTakenBack;
begin

  for var iCase := 0 to 3 do
  begin
    FFake.Script( 'S.A', weoBusy );
    FRun.Show( 'G', [ 'S.A' ] );
    Assert.IsTrue( FFake.RetryDue );
    FFake.Script( 'S.A', weoValue, 'a' );
    case iCase of
      0:
        FRun.DebugStateChanged( wdsRunning );
      1:
        FRun.DebugStateChanged( wdsNoProcess );
      2:
        FRun.Show( 'H', [ 'S.B' ] );
    else
      FRun.Cancel;
    end;
    Assert.IsFalse( FFake.RetryDue, iCase.ToString );
    var iBefore     := FFake.Evaluations;
    FRun.Retry;
    Assert.AreEqual( iBefore, FFake.Evaluations, iCase.ToString );
  end;

end;

procedure TTestWatchGroupRun.Follow_ShowsTheEditedGroup;
begin

  FRun.Follow( [ 'S.A' ] );
  Assert.AreEqual( 0, FFake.Evaluations, 'no group shown' );
  FRun.Show( 'G', [ 'S.A', 'S.B' ] );
  FRun.Follow( [ 'S.A', 'S.B' ] );
  Assert.AreEqual( 2, FFake.Evaluations, 'the same expressions' );
  FRun.Follow( [ 'S.B', 'S.A', 'S.C' ] );
  Assert.AreEqual( 5, FFake.Evaluations, 'evaluated again' );
  Assert.AreEqual( 'G', FRun.GroupName, False );
  Assert.AreEqual( 'S.C', FRun.Rows[ 2 ].Expression, False );
  FRun.Follow( [ 'S.B' ] );
  Assert.AreEqual( 1, Integer( Length( FRun.Rows ) ), 'shorter' );
  FRun.Follow( nil );
  Assert.AreEqual( 0, Integer( Length( FRun.Rows ) ), 'emptied' );
  Assert.AreEqual( 6, FFake.Evaluations );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestWatchPropertyGroupsCore );
  TDUnitX.RegisterTestFixture( TTestWatchGroupRun );

end.
