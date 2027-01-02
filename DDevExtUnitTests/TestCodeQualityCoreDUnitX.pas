{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>CodeQualityCore</c>, the analysis core of the Code Quality Analyser.  Each
/// case feeds a small unit through <c>AnalyzeCodeQuality</c> with one check switched on and counts
/// the issues of that check's category.  A false finding costs the user's trust in every other
/// finding, so most cases prove ordinary code is NOT reported, each with a control proving the
/// check still fires on the defect it exists for.
/// </summary>
unit TestCodeQualityCoreDUnitX;

interface

uses
  DUnitX.TestFramework, CodeQualityCore;

type
  /// <summary>DUnitX test fixture for the Code Quality Analyser's analysis core.</summary>
  [ TestFixture ]
  TTestCodeQualityCore = class
  private
    /// <summary>Analyses a unit with only one check on and counts the issues of one category.</summary>
    /// <param name="Source">Text of the unit.</param>
    /// <param name="Category">Category to count; its check is the only one switched on.</param>
    /// <returns>The number of issues of <paramref name="Category"/>.</returns>
    function CountIssues( const Source: string; Category: TIssueCategory ): Integer;
  public
    /// <summary>
    /// Proves a <c>raise EFoo.Create</c> after an unrelated assignment is not reported as that
    /// variable's creation without try/finally: the last assigned name used to survive the end of
    /// its statement, so the raise was blamed on it.
    /// </summary>
    [ Test ]
    procedure TestRaiseAfterAssignmentIsNotMissingTryFinally;
    /// <summary>
    /// Proves creations the owner frees elsewhere are not reported: a field ( <c>FList</c> ) and
    /// any qualified target ( <c>Self.Items</c> ) set in a constructor, and <c>Result</c> set in a factory.
    /// </summary>
    [ Test ]
    procedure TestOwnerHeldCreationsAreNotMissingTryFinally;
    /// <summary>
    /// Proves a LOCAL whose name looks like a field ( <c>FS: TFileStream</c>, and an inline
    /// <c>var FW := ...</c> ) is still reported when created with no try/finally: the field rule
    /// used to skip every F-name.
    /// </summary>
    [ Test ]
    procedure TestLocalWithFieldLikeNameIsReported;
    /// <summary>
    /// Proves fields and globals are not taken for locals: a <c>class var</c> and a
    /// <c>private var</c> of a class declared in the implementation section, and a unit-level
    /// <c>var</c> ( after an external routine, whose heading has no body ), were collected as locals, so a singleton's <c>FInstance := TFoo.Create</c>
    /// was reported as a creation without try/finally.
    /// </summary>
    [ Test ]
    procedure TestClassAndUnitVarsAreNotLocals;
    /// <summary>Control: a local created with no try/finally is still reported, once, on its line.</summary>
    [ Test ]
    procedure TestUnprotectedLocalCreationIsReported;
    /// <summary>
    /// Proves an object assigned to a variable declared as an interface is not reported ( it is counted, and has no
    /// <c>Free</c> ), in a var section, inline, unit-qualified and generic; and that a variable of a class declared beside
    /// it still is, by its own name.
    /// </summary>
    [ Test ]
    procedure TestInterfaceVariableIsNotMissingTryFinally;
    /// <summary>
    /// Proves creating a well-known RTL record or a dynamic array is not reported, plain, unit-qualified and generic:
    /// there is nothing to free.  And that the list hides no object: an object given a record in its constructor, a
    /// generic class with a record as type argument, and an object created after a record still are.
    /// </summary>
    [ Test ]
    procedure TestRecordCreationIsNotMissingTryFinally;
    /// <summary>
    /// Proves creating a record the unit declares itself is not reported ( public issue 2 ): plain, packed, generic,
    /// nested, and declared with <c>&gt;=</c> run together.  A class declared the same ways still is, and so is a name
    /// that is a record and a class in one unit.
    /// </summary>
    [ Test ]
    procedure TestOwnRecordCreationIsNotMissingTryFinally;
    /// <summary>
    /// Proves a record another unit of the project declares is not reported either, that a name which is a class in any
    /// of those units, or another name for one, still is, and that the unit's own declaration counts before the project's.
    /// </summary>
    [ Test ]
    procedure TestProjectRecordCreationIsNotMissingTryFinally;
    /// <summary>
    /// Proves the types of a library the project uses count ( public issue 2 ): its record and its interface with any name
    /// are not reported.  And that they come last: the project's or the unit's own class of that name still is, a
    /// well-known record stays one when a library gives it another name, and what a library declares in its
    /// implementation section is not seen.
    /// </summary>
    [ Test ]
    procedure TestLibraryTypesAreAskedLast;
    /// <summary>
    /// Proves a variable of an interface whose name does not start with <c>I</c> and a capital is not reported when the
    /// interface's declaration is known, the unit's own or the project's; and that a class of that name is, as is a name
    /// that is an interface in one unit and a class in another.
    /// </summary>
    [ Test ]
    procedure TestDeclaredInterfaceIsKnownByAnyName;
    /// <summary>
    /// Proves an inline variable with no type of its own is known for an interface by its value ( public issue 2 ): a
    /// parameter, a local, another such variable, or anything cast with <c>as</c>.  And that a variable that takes a
    /// class from there still is reported, the nearest declaration of a name counts, and a routine's parameters are gone
    /// after it.
    /// </summary>
    [ Test ]
    procedure TestInlineVariableTakesTheTypeOfItsValue;
    /// <summary>
    /// Proves an object assigned to a parameter itself is still not reported, whatever its type and also where a local of
    /// the routine around has the same name; and that a local which hides a parameter of the routine around it is.
    /// </summary>
    [ Test ]
    procedure TestParameterIsNoLocal;
    /// <summary>
    /// Proves the parameters of an anonymous method count inside it, before those of the routine around it, and no longer
    /// after it.
    /// </summary>
    [ Test ]
    procedure TestAnonymousMethodHasItsOwnParameters;
    /// <summary>
    /// Proves a source that breaks off anywhere in a declaration or a value, or ends a routine within one, is read to its
    /// end without an error: the code scanned may be half typed.
    /// </summary>
    [ Test ]
    procedure TestSourceMayBreakOffAnywhere;
    /// <summary>
    /// Proves a record declared inside a class is known by the class it is called through ( <c>TClass.TItem.Create</c>,
    /// issue 2 of the public repository ), though another unit has a class with the same short name; that the nested class
    /// of the other one is still reported; and that what stands between the two declarations does not lose the nesting.
    /// </summary>
    [ Test ]
    procedure TestNestedRecordIsKnownByItsOuterType;
    /// <summary>
    /// Proves a component created with an owner of any name, alone or before other parameters, is not reported ( issue 2 of
    /// the public repository ), its class being known by its ancestors, through other units as well; and that without an
    /// owner, or when the class is no component, the creation still is.
    /// </summary>
    [ Test ]
    procedure TestComponentWithAnOwnerIsNotMissingTryFinally;
    /// <summary>
    /// Proves prose comments are not reported as commented-out code: "beginning" used to match
    /// <c>begin</c> and a DocInsight line's "function" the routine keyword, each scoring the
    /// default threshold alone.
    /// </summary>
    [ Test ]
    procedure TestProseCommentsAreNotCommentedCode;
    /// <summary>
    /// Proves the word <c>end</c> in prose with a <c>;</c> somewhere in it is not code: only the
    /// shape of code ( <c>end;</c>, <c>end else</c>, and <c>end.</c> only where the comment ends ) counts.
    /// </summary>
    [ Test ]
    procedure TestProseEndWithSemicolonIsNotCommentedCode;
    /// <summary>Control: comments holding real statements and declarations are still reported.</summary>
    [ Test ]
    procedure TestCodeInCommentsIsReported;
    /// <summary>
    /// Proves a handler that only cleans up and re-raises ( <c>except Log; raise; end</c> ) is not reported as a
    /// catch-all, while one that swallows the exception still is ( review 2026-12-10, parser Low #10 ).
    /// </summary>
    [ Test ]
    procedure TestLogAndReraiseIsNotCatchAll;
    /// <summary>
    /// Proves a negative whitelist entry ( <c>-7</c> ) matches a negative literal, which the lexer gives as two
    /// tokens, while a positive 7 and a subtraction <c>A - 7</c> are still reported ( review 2026-12-10, parser
    /// Low #10 ).
    /// </summary>
    [ Test ]
    procedure TestNegativeWhitelistEntryMatches;
    /// <summary>
    /// Proves a <c>try</c> protects only the object created just before it: in
    /// <c>A := TA.Create; B := TB.Create; try</c> A still leaks if TB.Create raises, so A is reported and B is not
    /// ( review 2026-12-10, parser Low #10 ).
    /// </summary>
    [ Test ]
    procedure TestTryProtectsOnlyTheLastCreation;
    /// <summary>
    /// Proves a type of the implementation section that has no <c>end</c> of its own ( an exception class that ends at
    /// its ancestor list, a forward interface, a metaclass ) and a record with a variant part do not stop the check
    /// for later routines: each used to leave a block open, so no later routine was seen to end, and a guarded
    /// creation in the next routine hid the unguarded one before it.
    /// </summary>
    [ Test ]
    procedure TestTypesWithoutOwnEndKeepTheCreationCheck;
    /// <summary>
    /// Proves an inline <c>const</c> ends at its <c>;</c>, so the literals after it are reported again, while the
    /// const section of a routine or of a class still covers every constant in it.
    /// </summary>
    [ Test ]
    procedure TestInlineConstEndsWithItsStatement;
    /// <summary>
    /// Proves a comment between two statements of a handler changes nothing: <c>Log; // why</c> followed by
    /// <c>raise;</c> re-raises, and was reported as a catch-all.
    /// </summary>
    [ Test ]
    procedure TestCommentBeforeReraiseIsNotCatchAll;
    /// <summary>Proves a value outside the two enumerations is refused, not shown as "Unknown".</summary>
    [ Test ]
    procedure TestUnknownCategoryAndSeverityAreRefused;
    /// <summary>Proves the two filters work alone and together, and that the rows keep the order they were found in.</summary>
    [ Test ]
    procedure TestFilterIssues;
    /// <summary>
    /// Proves lines sort by value ( 9 before 10 ), text without regard to case, descending reverses it, and equal rows
    /// keep the order they were found in both ways: more than sixteen of them, where <c>TArray.Sort</c> mixes them.
    /// </summary>
    [ Test ]
    procedure TestSortIssues;
    /// <summary>Proves each column shows its own field, and that a column that does not exist is refused.</summary>
    [ Test ]
    procedure TestIssueCell;
    /// <summary>
    /// Proves typing letters finds the next unit that starts with them, in the order shown and without regard to case,
    /// and that it goes on at the top only when asked to.
    /// </summary>
    [ Test ]
    procedure TestFindIssueRow;
    /// <summary>Proves a text with dots in it ( <c>Loading... please wait</c> ) is reported, while real relative paths still are not.</summary>
    [ Test ]
    procedure TestEllipsisIsNoFilePath;
    /// <summary>
    /// Proves a <c>begin</c>, <c>try</c> or parenthesis in both branches of an <c>$IFDEF</c> ( both are lexed ) ends with
    /// its routine: the block left open switched the creation check off for the rest of the unit, and the parenthesis made
    /// later constants magic numbers.  An anonymous method and a class with methods are no such heading.
    /// </summary>
    [ Test ]
    procedure TestIfdefBranchesDoNotSwitchLaterChecksOff;
    /// <summary>
    /// Proves the code of a program is checked, and that its <c>uses</c> and <c>exports</c> clauses are not: the file
    /// names there are no hard-coded strings.
    /// </summary>
    [ Test ]
    procedure TestProgramIsCheckedWithoutItsUsesClause;
    /// <summary>
    /// Proves an object given to anything but a local of the routine is not reported: a unit variable whatever its name, set in a
    /// routine or in the initialization section, an <c>out</c> parameter and a function's own name.  Whoever holds it frees
    /// it.  A local, also of the routine around a nested one, and an inline variable in the initialization section still are.
    /// </summary>
    [ Test ]
    procedure TestOnlyLocalsNeedTryFinally;
    /// <summary>
    /// Proves the summary names the files that could not be read whatever the filters show, and says how many of the issues a
    /// filter leaves: changing a filter used to drop the unread files from it.
    /// </summary>
    [ Test ]
    procedure TestSummaryKeepsTheUnreadFiles;
    /// <summary>
    /// Proves an <c>on ... do</c> with nothing after it is an empty handler, on its own line, however the nothing is written
    /// ( <c>;</c>, <c>end</c>, <c>begin end</c> ) and, as for <c>except end</c>, whatever comment stands there; and that one with
    /// a statement, an include file or a conditional branch in it is not.  Each <c>on</c> is judged alone.
    /// </summary>
    [ Test ]
    procedure TestEmptyOnHandlerIsReported;
    /// <summary>Proves an empty handler for <c>Exception</c>, however it is written, is a warning, and one for a particular class
    /// only a remark: ignoring one known error is mostly deliberate, ignoring them all is not.  An empty <c>else</c> after the
    /// handlers is a warning too.</summary>
    [ Test ]
    procedure TestEmptyOnHandlerSeverity;
    /// <summary>Proves <c>except begin end; end</c> is an empty handler, not a catch-all, and that a block with a statement in
    /// it still is a catch-all.</summary>
    [ Test ]
    procedure TestEmptyBlockIsAnEmptyExcept;
    /// <summary>Proves a variable named <c>Operator</c> does not hide the ones declared after it from the creation check: the
    /// word was taken for the heading of an operator.</summary>
    [ Test ]
    procedure TestVariableNamedOperatorKeepsTheLocals;
    /// <summary>
    /// Proves only an object that is the assigned value is charged to the variable: one handed to a call, an index, an
    /// array or an operator, and one in the statement of a <c>for</c>, belong to something else.  "for I := 0 to 3 do
    /// L.Add( TObject.Create )" was reported as "I.Create".
    /// </summary>
    [ Test ]
    procedure TestACreationInsideTheValueIsNotTheVariables;
    /// <summary>
    /// Proves the counterpart: a creation that is the assigned value is still reported, alone, with <c>as</c>, with calls
    /// among its parameters, through a cast or brackets, of a class a call or an index returns, and in a conditional
    /// expression.
    /// </summary>
    [ Test ]
    procedure TestACreationThatIsTheValueIsReported;
    /// <summary>
    /// Proves an object created inside a try that protects another one, or only catches, is reported, and that one freed in
    /// a finally or except section, returned, assigned, raised, handed on, given an owner or a thread that frees itself is not.
    /// Every creation inside any open try was passed over.
    /// </summary>
    [ Test ]
    procedure TestACreationInsideAnotherObjectsTry;
    /// <summary>
    /// Proves an object the routine must not free is left out with no try around it too: a thread that frees itself and an
    /// exception that is raised.  Following the advice would free them twice.  One returned or passed on stays reported:
    /// it leaks when something raises before the hand-over.  So does a thread whose <c>FreeOnTerminate</c> is only read or
    /// set to False, an exception still used after a <c>raise</c> that did not come about, and another variable of the
    /// same name in a block of its own.
    /// </summary>
    [ Test ]
    procedure TestACreationOutsideATryThatFreesItselfOrIsRaised;
    /// <summary>
    /// Proves the texts no resource string can take the place of are not hard-coded strings: the library and entry names of
    /// an <c>external</c> declaration, the text of <c>deprecated</c> and an interface's GUID.  The statements after them
    /// are checked as ever.
    /// </summary>
    [ Test ]
    procedure TestDeclarationTextsAreNoHardcodedStrings;
    /// <summary>
    /// Proves a new installation reports an empty handler and an unprotected creation, but neither a number nor a
    /// text: those two checks gave 98 of 100 findings on real code and hid the rest.  Switched on, they do report.
    /// </summary>
    [ Test ]
    procedure TestNumbersAndTextsAreOffByDefault;
  end;

implementation

uses
  System.SysUtils;

const
  CRLF              = #13#10;

function TTestCodeQualityCore.CountIssues( const Source: string; Category: TIssueCategory ): Integer;
begin
  var Options       := Default( TCodeQualityOptions );
  Options.CommentCodeThreshold := TCodeQualityOptions.Defaults.CommentCodeThreshold;
  case Category of
    icCommentedCode: Options.CheckCommentedCode := True;
    icMissingTryFinally: Options.CheckMissingTryFinally := True;
    icCatchAllException: Options.CheckCatchAllException := True;
    icEmptyExcept: Options.CheckEmptyExcept := True;
  end;

  Result            := 0;
  for var Issue in AnalyzeCodeQuality( UTF8String( Source ), 'C:\p\Sample.pas', Options ) do
    if Issue.Category = Category then
      Inc( Result );
end;

procedure TTestCodeQualityCore.TestRaiseAfterAssignmentIsNotMissingTryFinally;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Check( X: Integer );' + CRLF +
    'var' + CRLF + '  Y: Integer;' + CRLF +
    'begin' + CRLF +
    '  Y := X + 1;' + CRLF +
    '  if Y > 5 then' + CRLF +
    '    raise Exception.Create( ''too big'' );' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountIssues( sUnit, icMissingTryFinally ), 'a raise is not an unprotected creation' );
end;

procedure TTestCodeQualityCore.TestOwnerHeldCreationsAreNotMissingTryFinally;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'constructor TThing.Create;' + CRLF +
    'begin' + CRLF +
    '  FList := TList.Create;' + CRLF +
    '  Self.Items := TStringList.Create;' + CRLF +
    'end;' + CRLF +
    'function MakeThing: TThing;' + CRLF +
    'begin' + CRLF +
    '  Result := TThing.Create;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountIssues( sUnit, icMissingTryFinally ), 'fields and Result are owned elsewhere' );
end;

procedure TTestCodeQualityCore.TestLocalWithFieldLikeNameIsReported;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Save;' + CRLF +
    'var' + CRLF + '  FS: TFileStream;' + CRLF +
    'begin' + CRLF +
    '  FS := TFileStream.Create( ''a.txt'', fmCreate );' + CRLF +
    '  var FW := TStreamWriter.Create( FS );' + CRLF +
    '  FW.Write( ''x'' );' + CRLF +
    'end;' + CRLF +
    'procedure Load;' + CRLF +
    'begin' + CRLF +
    '  FData := TList.Create;' + CRLF +
    'end;' + CRLF + 'end.';

  var sNames        := '';
  for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults ) do
    if Issue.Category = icMissingTryFinally then
      sNames        := sNames + Issue.CodePreview + ';';
  Assert.AreEqual( 'FS := ...Create;FW := ...Create;', sNames, False,
    'the locals are reported; FData, declared in no var section of Load, is taken as a field' );
end;

procedure TTestCodeQualityCore.TestClassAndUnitVarsAreNotLocals;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'type' + CRLF +
    '  TFoo = class' + CRLF +
    '  private' + CRLF +
    '    class var FInstance: TFoo;' + CRLF +
    '  private var' + CRLF +
    '    FItems: TList;' + CRLF +
    '  end;' + CRLF +
    'procedure Ext; external ''x.dll'';' + CRLF +
    'var' + CRLF +
    '  FCache: TList;' + CRLF +
    'procedure Setup;' + CRLF +
    'begin' + CRLF +
    '  TFoo.FInstance := nil;' + CRLF +
    '  FInstance := TFoo.Create;' + CRLF +
    '  FItems := TList.Create;' + CRLF +
    '  FCache := TList.Create;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountIssues( sUnit, icMissingTryFinally ), 'class vars, fields and unit vars are freed by their owner' );

  // A method declared in a class body ( it has no body there ) must not leave the unit var that follows read as a local
  sUnit             := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'type' + CRLF +
    '  TFoo = class' + CRLF +
    '    procedure M;' + CRLF +
    '  end;' + CRLF +
    'var' + CRLF +
    '  FCache: TList;' + CRLF +
    'procedure Setup;' + CRLF +
    'begin' + CRLF +
    '  FCache := TList.Create;' + CRLF +
    'end;' + CRLF + 'end.';
  Assert.AreEqual( 0, CountIssues( sUnit, icMissingTryFinally ), 'a unit var after a class with a method is not a local' );
end;

procedure TTestCodeQualityCore.TestUnprotectedLocalCreationIsReported;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Fill;' + CRLF +
    'var' + CRLF + '  L: TList;' + CRLF +
    'begin' + CRLF +
    '  L := TList.Create;' + CRLF +
    '  L.Add( nil );' + CRLF +
    'end;' + CRLF + 'end.';

  var aIssues       := AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults );
  var iFound        := 0;
  for var Issue in aIssues do
    if Issue.Category = icMissingTryFinally then
    begin
      Inc( iFound );
      Assert.AreEqual( 8, Issue.Line, 'reported on the creation''s 1-based line' );
      Assert.StartsWith( 'L.Create', Issue.Description );
    end;
  Assert.AreEqual( 1, iFound, 'the unprotected local is reported once' );
end;

procedure TTestCodeQualityCore.TestProseCommentsAreNotCommentedCode;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    '/// <summary>This function returns the number of items in the list.</summary>' + CRLF +
    '/// <param name="List">The list whose items are counted.</param>' + CRLF +
    'function CountOf( List: TObject ): Integer;' + CRLF +
    'implementation' + CRLF +
    'function CountOf( List: TObject ): Integer;' + CRLF +
    'begin' + CRLF +
    '  // Reset to the beginning of the list' + CRLF +
    '  // Reset to the beginning; then count' + CRLF +
    '  /// <code>X := 1</code>' + CRLF +
    '  Result := 0;' + CRLF +
    '  { This procedure is called by the timer: it must be quick. }' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountIssues( sUnit, icCommentedCode ), 'prose and DocInsight are not code' );
end;

procedure TTestCodeQualityCore.TestProseEndWithSemicolonIsNotCommentedCode;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  // That covers the end case; see Run' + CRLF +
    'end;' + CRLF +
    'procedure Walk;' + CRLF +
    'begin' + CRLF +
    '  // Reads to the end.  Then call Foo;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountIssues( sUnit, icCommentedCode ), 'the word end in prose is not code' );
end;

procedure TTestCodeQualityCore.TestCodeInCommentsIsReported;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  // Total := Total + 1;' + CRLF +
    '  { if Done then' + CRLF + '      Exit; }' + CRLF +
    '  // procedure OldRun;' + CRLF +
    '  (* begin' + CRLF + '    Run;' + CRLF + '  end; *)' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 4, CountIssues( sUnit, icCommentedCode ), 'each commented-out statement is reported' );
end;

procedure TTestCodeQualityCore.TestLogAndReraiseIsNotCatchAll;
const
  CHead             = 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure Run;' + CRLF +
    'begin' + CRLF + '  try' + CRLF + '    Work;' + CRLF + '  except' + CRLF;
  CTail             = '  end;' + CRLF + 'end;' + CRLF + 'end.';
begin
  var Options       := Default( TCodeQualityOptions );
  Options.CheckCatchAllException := True;
  var iCount        := 0;
  for var Issue in AnalyzeCodeQuality( UTF8String( CHead + '    Log;' + CRLF + '    raise;' + CRLF + CTail ), 'C:\p\Sample.pas',
    Options ) do
    if Issue.Category = icCatchAllException then
      Inc( iCount );
  Assert.AreEqual( 0, iCount, 'log and re-raise' );
  iCount            := 0;
  for var Issue in AnalyzeCodeQuality( UTF8String( CHead + '    Log;' + CRLF + '    raise' + CRLF + CTail ), 'C:\p\Sample.pas',
    Options ) do
    if Issue.Category = icCatchAllException then
      Inc( iCount );
  Assert.AreEqual( 0, iCount, 'a re-raise without its semicolon' );
  iCount            := 0;
  for var Issue in AnalyzeCodeQuality( UTF8String( CHead + '    Log;' + CRLF + CTail ), 'C:\p\Sample.pas', Options ) do
    if Issue.Category = icCatchAllException then
      Inc( iCount );
  Assert.AreEqual( 1, iCount, 'a handler that swallows' );
  iCount            := 0;
  for var Issue in AnalyzeCodeQuality( UTF8String( CHead + '    if not Handled then' + CRLF + '      raise;' + CRLF + CTail ),
    'C:\p\Sample.pas', Options ) do
    if Issue.Category = icCatchAllException then
      Inc( iCount );
  Assert.AreEqual( 1, iCount, 'a conditional re-raise still swallows on the other path' );
end;

procedure TTestCodeQualityCore.TestNegativeWhitelistEntryMatches;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  X := -7;' + CRLF + // line 6: whitelisted
    '  Y := 7;' + CRLF + // line 7: reported
    '  Z := A - 7;' + CRLF + // line 8: a subtraction, reported
    '  W := ( -7 );' + CRLF + // line 9: whitelisted
    '  V := P^ - 7;' + CRLF + // line 10: a subtraction after a dereference, reported
    '  U := A { c } - 7;' + CRLF + // line 11: a comment between does not make it negative, reported
    'end;' + CRLF + 'end.';
  var Options       := Default( TCodeQualityOptions );
  Options.CheckMagicNumbers := True;
  Options.MagicNumberWhitelist := [ '-7' ];
  var sLines        := '';
  for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', Options ) do
    if Issue.Category = icMagicNumber then
      sLines        := sLines + IntToStr( Issue.Line ) + ';';
  Assert.AreEqual( '7;8;10;11;', sLines );
end;

procedure TTestCodeQualityCore.TestTryProtectsOnlyTheLastCreation;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure Run;' + CRLF +
    'var' + CRLF + '  A, B: TList;' + CRLF +
    'begin' + CRLF +
    '  A := TList.Create;' + CRLF + // line 8
    '  B := TList.Create;' + CRLF +
    '  try' + CRLF +
    '    A.Add( B );' + CRLF +
    '  finally' + CRLF +
    '    B.Free;' + CRLF +
    '    A.Free;' + CRLF +
    '  end;' + CRLF +
    'end;' + CRLF + 'end.';
  var sFound        := '';
  for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults ) do
    if Issue.Category = icMissingTryFinally then
      sFound        := sFound + IntToStr( Issue.Line ) + ':' + Issue.Description + ';';
  Assert.AreEqual( '8:A.Create without try/finally/Free protection;', sFound );

  // Both branches of a conditional creation are protected by the try; an owned component needs none.
  sUnit             := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure TForm1.Run;' + CRLF +
    'var' + CRLF + '  A, L: TList;' + CRLF + '  Btn: TButton;' + CRLF +
    'begin' + CRLF +
    '  Btn := TButton.Create( Self );' + CRLF +
    '  if X then' + CRLF + '    A := TList.Create' + CRLF + '  else' + CRLF + '    A := TObjectList.Create;' + CRLF +
    '  try' + CRLF + '    A.Add( Btn );' + CRLF + '  finally' + CRLF + '    A.Free;' + CRLF + '  end;' + CRLF +
    'end;' + CRLF + 'end.';
  sFound            := '';
  for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults ) do
    if Issue.Category = icMissingTryFinally then
      sFound        := sFound + IntToStr( Issue.Line ) + ':' + Issue.Description + ';';
  Assert.AreEqual( '', sFound, 'conditional creation and an owned component' );
end;

procedure TTestCodeQualityCore.TestInterfaceVariableIsNotMissingTryFinally;

  // The code previews of the creations reported in a routine, each followed by a bar
  function Reported( const AVars, ABody: string ): string;
  begin
    Result          := '';
    var Options     := Default( TCodeQualityOptions );
    Options.CheckMissingTryFinally := True;
    var sUnit       := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
      'procedure Run;' + CRLF + AVars + CRLF + 'begin' + CRLF + ABody + CRLF + 'end;' + CRLF + 'end.';
    for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', Options ) do
      if Issue.Category = icMissingTryFinally then
        Result      := Result + Issue.Description.Split( [ '.' ] )[ 0 ] + '|';
  end;

begin
  Assert.AreEqual( '', Reported( 'var oA, oB: IStream; oC: Winapi.ActiveX.IStream; oD: IList<TObject>;',
    'oA := TS.Create( S ); oB := TS.Create( S ); oC := TS.Create( S ); oD := TL.Create;' ), 'a var section' );
  Assert.AreEqual( '', Reported( '', 'var oA: IStream := TS.Create( S ); var oD: IList<TObject> := TL.Create;' ), 'inline' );
  Assert.AreEqual( 'oB|oD|', Reported( 'var oA: IStream; oB: TStringList; oC: IStream; oD: TList<IStream>;',
    'oA := TS.Create( S ); oB := TStringList.Create; oC := TS.Create( S ); oD := TL.Create;' ), 'classes beside them' );
  Assert.AreEqual( 'oA|oB|', Reported( '', 'var oA := TStringList.Create; var oC: IStream := TS.Create( S ); ' +
    'var oB: TStringList := TStringList.Create;' ), 'inline classes' );
  Assert.AreEqual( 'oC|', Reported( '', 'for var oA: TItem in oList do FLast := TFoo.Create( oA ); ' +
    'var oB: TFunc<TFoo> := function: TFoo begin Result := TFoo.Create; end; var oC: TList<TFoo> := TList<TFoo>.Create;' ),
    'a for loop and a function give the name to no other assignment' );
  Assert.AreEqual( '', Reported( '', 'var oB: TFunc<TFoo> := function: TFoo begin Exit( TFoo.Create ); end;' ), 'a result' );
  Assert.AreEqual( '', Reported( '', 'var : TFoo := TFoo.Create;' ), 'a declaration still being typed' );
end;

procedure TTestCodeQualityCore.TestRecordCreationIsNotMissingTryFinally;

  function Run( const AStatement: string ): Integer;
  begin
    Result          := CountIssues( 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
      'procedure Run;' + CRLF + 'begin' + CRLF + '  ' + AStatement + CRLF + 'end;' + CRLF + 'end.', icMissingTryFinally );
  end;

begin
  Assert.AreEqual( 0, Run( 'var R := TRect.Create( 0, 0, 10, 10 );' ), 'TRect' );
  Assert.AreEqual( 0, Run( 'var R := System.Types.TSize.Create( 1, 2 );' ), 'unit-qualified' );
  Assert.AreEqual( 0, Run( 'var P := TPair<string, TList<Integer>>.Create( S, L );' ), 'generic record' );
  Assert.AreEqual( 0, Run( 'var A := TArray<string>.Create( S );' ), 'dynamic array' );
  Assert.AreEqual( 0, Run( 'var T := Tuple<string, Integer>.Create( S, 1 );' ), 'Spring4D''s tuple' );
  Assert.AreEqual( 1, Run( 'var L := TShape.Create( TRect.Create( 0, 0, 1, 1 ) );' ), 'an object given a record' );
  Assert.AreEqual( 1, Run( 'var L := TList<TPoint>.Create;' ), 'a record as type argument' );
  Assert.AreEqual( 1, Run( 'var R := TRect.Create( 0, 0, 1, 1 ); var L := TList.Create;' ), 'an object after a record' );
end;

procedure TTestCodeQualityCore.TestOwnRecordCreationIsNotMissingTryFinally;

  function Run( const ATypes, AStatement: string ): Integer;
  begin
    Result          := CountIssues( 'unit Sample;' + CRLF + 'interface' + CRLF + 'type' + CRLF + ATypes + CRLF +
      'implementation' + CRLF + 'procedure Run;' + CRLF + 'begin' + CRLF + '  ' + AStatement + CRLF + 'end;' + CRLF + 'end.',
      icMissingTryFinally );
  end;

const
  CMembers          = ' X: Integer; constructor Create( A: Integer ); end;';
begin
  Assert.AreEqual( 0, Run( 'TMoney = record' + CMembers, 'var M := TMoney.Create( 1 );' ), 'record' );
  Assert.AreEqual( 0, Run( 'TMoney = record' + CMembers, 'var M := Sample.TMONEY.Create( 1 );' ), 'unit-qualified, other case' );
  Assert.AreEqual( 0, Run( 'TMoney = packed record' + CMembers, 'var M := TMoney.Create( 1 );' ), 'packed record' );
  Assert.AreEqual( 0, Run( 'TBox<T: class; U: record> = record' + CMembers, 'var M := TBox<TFoo, Integer>.Create( 1 );' ), 'generic record' );
  Assert.AreEqual( 0, Run( 'TBox<T: IComparable<string>> = record' + CMembers, 'var M := TBox<TFoo>.Create( 1 );' ), 'string in a constraint' );
  Assert.AreEqual( 0, Run( 'TBox<T>= record' + CMembers, 'var M := TBox<TFoo>.Create( 1 );' ), '">=" run together' );
  Assert.AreEqual( 0, Run( 'TOuter = class type TInner = record' + CMembers + ' end;', 'var M := TOuter.TInner.Create( 1 );' ), 'nested record' );
  Assert.AreEqual( 1, Run( 'TMoney = record' + CMembers, 'var L := TList.Create; var M := TMoney.Create( 1 );' ), 'an object before a record' );
  Assert.AreEqual( 0, Run( 'TMoney = record' + CMembers,
    'var L := TList.Create; var M := TMoney.Create( 1 ); try finally L.Free; end;' ), 'the try is the object''s, not the record''s' );

  Assert.AreEqual( 1, Run( 'TMoney = class' + CMembers, 'var M := TMoney.Create( 1 );' ), 'class' );
  Assert.AreEqual( 1, Run( 'TSize = class' + CMembers, 'var M := TSize.Create( 1 );' ), 'the unit''s own class with an RTL record''s name' );
  Assert.AreEqual( 1, Run( 'TBox<T: record> = class' + CMembers, 'var M := TBox<Integer>.Create( 1 );' ), 'class with a record constraint' );
  Assert.AreEqual( 1, Run( 'TBox = record' + CMembers + ' TBox<T> = class' + CMembers, 'var M := TBox<Integer>.Create( 1 );' ), 'both' );
  Assert.AreEqual( 0, Run( 'TMoney = record' + CMembers,
    'if A < B then Exit; var M := TMoney.Create( 1 );' ), 'a comparison opens no type arguments' );
end;

procedure TTestCodeQualityCore.TestProjectRecordCreationIsNotMissingTryFinally;
var
  oTypes            : TDeclaredTypes;

  function Run( const AOwnTypes: string ): Integer;
  begin
    Result          := 0;
    for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF + AOwnTypes + CRLF +
      'implementation' + CRLF + 'procedure Run;' + CRLF + 'begin' + CRLF + '  var M := TMoney.Create( 1 );' + CRLF +
      'end;' + CRLF + 'end.' ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults, oTypes ) do
      if Issue.Category = icMissingTryFinally then
        Inc( Result );
  end;

begin
  oTypes            := TDeclaredTypes.Create;
  try
    Assert.AreEqual( 1, Run( '' ), 'nothing known of it' );
    oTypes.Add( 'unit A; interface type TMoney = record X: Integer; end; implementation end.' );
    Assert.AreEqual( 0, Run( '' ), 'a record of another unit' );
    Assert.AreEqual( 1, Run( 'type TMoney = class end;' ), 'the unit''s own class' );
    oTypes.Add( 'unit B; interface type TMoney = class end; implementation end.' );
    Assert.AreEqual( 1, Run( '' ), 'a class in a third unit' );
    Assert.AreEqual( 0, Run( 'type TMoney = record end;' ), 'the unit''s own record' );
    oTypes.Add( 'unit C; interface type TMoney = record X: Integer; end; implementation end.' );
    Assert.AreEqual( 1, Run( '' ), 'a record read after the class' );

    oTypes.Free;
    oTypes          := TDeclaredTypes.Create;
    oTypes.Add( 'unit A; interface type TMoney = record X: Integer; end; implementation end.' );
    Assert.AreEqual( 1, Run( 'type TMoney = Lib.TListItem;' ), 'the unit''s own name for a class' );
    Assert.AreEqual( 1, Run( 'type TMoney = TObjectList<TFoo>;' ), 'its own name for a generic class' );
    Assert.AreEqual( 0, Run( 'type TMoney = type System.Types.TPoint;' ), 'its own name for a well-known record' );
    oTypes.Add( 'unit B; interface type TMoney = A.TMoney; implementation end.' );
    Assert.AreEqual( 0, Run( '' ), 'passed on under its own name' );
    oTypes.Add( 'unit C; interface type TMoney = A.TMoney deprecated; implementation end.' );
    Assert.AreEqual( 0, Run( '' ), 'the same with a hint directive' );
  finally
    oTypes.Free;
  end;
end;

procedure TTestCodeQualityCore.TestLibraryTypesAreAskedLast;
var
  oProject, oLibrary: TDeclaredTypes;

  function Run( const AOwnTypes, AType: string ): Integer;
  begin
    Result          := 0;
    for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF + AOwnTypes + CRLF +
      'implementation' + CRLF + 'procedure Run;' + CRLF + 'var M: ' + AType + ';' + CRLF + 'begin' + CRLF +
      '  M := ' + AType.Replace( 'Intf', 'Impl' ) + '.Create( 1 );' + CRLF + 'end;' + CRLF + 'end.' ),
      'C:\p\Sample.pas', TCodeQualityOptions.Defaults, oProject, oLibrary ) do
      if Issue.Category = icMissingTryFinally then
        Inc( Result );
  end;

begin
  oLibrary          := nil;
  oProject          := TDeclaredTypes.Create;
  try
    oLibrary        := TDeclaredTypes.Create;
    Assert.AreEqual( 1, Run( '', 'TMoney' ), 'nothing known of the record' );
    Assert.AreEqual( 1, Run( '', 'MoneyIntf' ), 'nothing known of the interface' );
    oLibrary.Add( 'unit Lib; interface type TMoney = record X: Integer; end; MoneyIntf = interface end; TSize = tagSIZE; ' +
      'TKnown = class end; implementation type THidden = record X: Integer; end; end.', True );
    Assert.AreEqual( 0, Run( '', 'TMoney' ), 'a library record' );
    Assert.AreEqual( 0, Run( '', 'MoneyIntf' ), 'a library interface' );
    Assert.AreEqual( 1, Run( '', 'TKnown' ), 'a library class' );
    Assert.AreEqual( 0, Run( '', 'TSize' ), 'a well-known record a library gives another name' );
    Assert.AreEqual( 1, Run( '', 'THidden' ), 'a record of the library''s implementation section' );
    Assert.AreEqual( 1, Run( 'type TMoney = class end;', 'TMoney' ), 'the unit''s own class' );
    oProject.Add( 'unit A; interface type TMoney = class end; MoneyIntf = class end; implementation end.' );
    Assert.AreEqual( 1, Run( '', 'TMoney' ), 'the project''s class' );
    Assert.AreEqual( 1, Run( '', 'MoneyIntf' ), 'the project''s class with the interface''s name' );
  finally
    oLibrary.Free;
    oProject.Free;
  end;
end;

procedure TTestCodeQualityCore.TestDeclaredInterfaceIsKnownByAnyName;
var
  oTypes            : TDeclaredTypes;

  function Run( const AOwnTypes: string ): Integer;
  begin
    Result          := 0;
    for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF + AOwnTypes + CRLF +
      'implementation' + CRLF + 'procedure Run;' + CRLF + 'var F: MyIntf;' + CRLF + 'begin' + CRLF +
      '  F := TImpl.Create;' + CRLF + 'end;' + CRLF + 'end.' ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults, oTypes ) do
      if Issue.Category = icMissingTryFinally then
        Inc( Result );
  end;

begin
  oTypes            := TDeclaredTypes.Create;
  try
    Assert.AreEqual( 1, Run( '' ), 'nothing known of it' );
    Assert.AreEqual( 0, Run( 'type MyIntf = interface procedure P; end;' ), 'the unit''s own interface' );
    Assert.AreEqual( 0, Run( 'type MyIntf = interface; MyIntf = interface( IInterface ) end;' ), 'with a forward declaration' );
    Assert.AreEqual( 0, Run( 'type MyIntf = dispinterface end;' ), 'a dispinterface' );
    Assert.AreEqual( 1, Run( 'type MyIntf = class end;' ), 'a class' );
    oTypes.Add( 'unit A; interface type MyIntf = interface end; implementation end.' );
    Assert.AreEqual( 0, Run( '' ), 'an interface of another unit' );
    oTypes.Add( 'unit B; interface type MyIntf = class end; implementation end.' );
    Assert.AreEqual( 1, Run( '' ), 'a class in a third unit' );
  finally
    oTypes.Free;
  end;
end;

// The names of the variables reported in the routines of a unit that declares the interface Intf and the class TTest, each
// followed by a bar
function ReportedIn( const ARoutines: string ): string;
begin
  Result            := '';
  var Options       := Default( TCodeQualityOptions );
  Options.CheckMissingTryFinally := True;
  for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type Intf = interface end; TTest = class( TInterfacedObject, Intf ) end;' + CRLF + 'implementation' + CRLF + ARoutines +
    CRLF + 'end.' ), 'C:\p\Sample.pas', Options ) do
    if Issue.Category = icMissingTryFinally then
      Result        := Result + Issue.Description.Split( [ '.' ] )[ 0 ] + '|';
end;

procedure TTestCodeQualityCore.TestInlineVariableTakesTheTypeOfItsValue;

  // What is reported in one routine
  function Run( const AParameters, ABody: string; const AVars: string = '' ): string;
  begin
    Result          := ReportedIn( 'procedure Run' + AParameters + ';' + CRLF + AVars + CRLF + 'begin' + CRLF + ABody + CRLF + 'end;' );
  end;

const
  CCreate           = ' if V = nil then begin V := TTest.Create( 0 ); end; Use( V );';
begin
  Assert.AreEqual( '', Run( '( ATest: Intf )', 'var V := ATest;' + CCreate ), 'the example of the issue' );
  Assert.AreEqual( '', Run( '( ATest: ITest )', 'var V := ATest;' + CCreate ), 'known by its name alone' );
  Assert.AreEqual( '', Run( '( const [ Ref ] AOne: TTest; var ATwo, ATest: Sample.Intf; out AEnd: TTest )',
    'var V := ATest;' + CCreate ), 'among others, with modifiers and a unit name' );
  Assert.AreEqual( '', Run( '( AOne: Integer = Max( 1, 2 ); ATest: IList<Intf> = nil )', 'var V := ATest;' + CCreate ), 'after a default value' );
  Assert.AreEqual( '', Run( '', 'var V := oTest;' + CCreate, 'var oTest: Intf;' ), 'a local' );
  Assert.AreEqual( '', Run( '( ATest: Intf )', 'var U := ATest; var V := U;' + CCreate ), 'a chain' );
  Assert.AreEqual( '', Run( '( V: Intf )', 'begin var V := V; end; begin var V := V;' + CCreate + ' end;' ), 'its own name' );
  Assert.AreEqual( '', Run( '', 'var V := Find( 1 ) as Intf;' + CCreate ), 'as' );
  Assert.AreEqual( '', Run( '', 'var V := Find( 1 ) as Spring.Collections.IList<Intf>;' + CCreate ), 'as a generic one of a unit' );
  Assert.AreEqual( '', Run( '', 'var V := TTest.Create( 0 ) as Intf; Use( V );' ), 'created and cast' );

  Assert.AreEqual( 'V|', Run( '( ATest: TTest )', 'var V := ATest;' + CCreate ), 'a class' );
  Assert.AreEqual( 'V|', Run( '( AOther: Intf; ATest: TTest )', 'var V := ATest;' + CCreate ), 'a class after an interface' );
  Assert.AreEqual( 'V|', Run( '( ATest: TTest = nil; AOther: Intf = nil )', 'var V := ATest;' + CCreate ), 'a class before an interface' );
  Assert.AreEqual( 'V|', Run( '( ATest: array of Intf )', 'var V := ATest;' + CCreate ), 'an array' );
  Assert.AreEqual( 'V|', Run( '( ATest: TFunc<Sample.Intf> )', 'var V := ATest;' + CCreate ), 'a type argument' );
  Assert.AreEqual( 'V|', Run( '( ATest: Intf )', 'var V := ATest.Owner;' + CCreate ), 'something of the interface' );
  Assert.AreEqual( 'V|', Run( '( ATest: Intf )', 'var V := Find( ATest );' + CCreate ), 'something found with it' );
  Assert.AreEqual( 'V|', Run( '', 'var V := TTest.Create( X as Intf );' ), 'as in a parameter' );
  Assert.AreEqual( 'V|', Run( '', 'var V := ( X as Intf ).Item;' + CCreate ), 'as in parentheses' );
  Assert.AreEqual( 'V|', Run( '', 'var V := X as TTest;' + CCreate ), 'as a class' );
  Assert.AreEqual( 'V|', Run( '', 'var V := TTest.Create( 0 ); Use( X as Intf );' ), 'as in the next statement' );

  Assert.AreEqual( 'V|', ReportedIn( 'procedure A( ATest: Intf ); begin end; ' +
    'procedure B; begin var V := ATest;' + CCreate + ' end;' ), 'a parameter of the routine before' );
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A( ATest: Intf ); external ''a.dll''; ' +
    'procedure B; begin var V := ATest;' + CCreate + ' end;' ), 'a parameter of an external routine' );
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A( ATest: Intf ); procedure B( ATest: TTest ); begin var V := ATest;' +
    CCreate + ' end; begin end;' ), 'the nearest parameter counts' );
  Assert.AreEqual( '', ReportedIn( 'procedure A( ATest: Intf ); procedure B( AOther: TTest ); begin var V := ATest;' +
    CCreate + ' end; begin end;' ), 'a parameter of the routine around' );
  Assert.AreEqual( '', ReportedIn( 'function TFoo.A( ATest: Intf ): TTest; begin var V := ATest;' + CCreate + ' end;' ), 'a method' );
end;

procedure TTestCodeQualityCore.TestParameterIsNoLocal;
begin
  Assert.AreEqual( '', ReportedIn( 'procedure A( ATest: TTest; out AOut: TTest ); begin ATest := TTest.Create; AOut := TTest.Create; end;' ),
    'a parameter' );
  Assert.AreEqual( '', ReportedIn( 'procedure A; var X: TTest; procedure B( out X: TTest ); begin X := TTest.Create; end; begin end;' ),
    'a parameter that hides a local' );
  Assert.AreEqual( 'X|', ReportedIn( 'procedure A( X: TTest ); procedure B; var X: TTest; begin X := TTest.Create; end; begin end;' ),
    'a local that hides a parameter' );
  Assert.AreEqual( 'X|', ReportedIn( 'procedure A( AOne: TTest ); var X: TTest; begin X := TTest.Create; end;' ), 'a local beside one' );
end;

procedure TTestCodeQualityCore.TestAnonymousMethodHasItsOwnParameters;
const
  CTake             = ' begin var V := ATest; if V = nil then V := TTest.Create; end';
begin
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A( ATest: Intf ); begin F := procedure( ATest: TTest )' + CTake + '; end;' ),
    'a class, an interface outside' );
  Assert.AreEqual( '', ReportedIn( 'procedure A( ATest: TTest ); begin F := procedure( ATest: Intf )' + CTake + '; end;' ),
    'an interface, a class outside' );
  Assert.AreEqual( '', ReportedIn( 'procedure A( ATest: Intf ); begin F := procedure( AOther: TTest )' + CTake + '; end;' ),
    'the parameter of the routine around' );
  Assert.AreEqual( '', ReportedIn( 'procedure A( ATest: Intf ); begin F := procedure( ATest: TTest ) begin if X then begin end; end;' +
    CTake + '; end;' ), 'after it the outer one counts, an interface' );
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A( ATest: TTest ); begin F := function( ATest: Intf ): Integer begin end;' +
    CTake + '; end;' ), 'after it the outer one counts, a class' );
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A; var V: TTest; begin F := procedure( V: TTest ) begin V := TTest.Create; end; ' +
    'V := TTest.Create; end;' ), 'only the local outside is one' );
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A; var V: TTest; begin var H: array of procedure( V: Integer ); V := TTest.Create; end;' ),
    'an array of a procedural type is no method' );
end;

procedure TTestCodeQualityCore.TestSourceMayBreakOffAnywhere;
const
  CSource           = 'unit Sample; interface implementation procedure A( const [ Ref ] X: B.IList<Intf>; Y: Integer = 1 ); ' +
    'begin var V := X; var W := Find( 1 ) as B.IList<Intf>; F := procedure( Z: Intf ) begin var U := Z; end; end; end.';
begin
  var Options       := Default( TCodeQualityOptions );
  Options.CheckMissingTryFinally := True;
  for var i := 1 to Length( CSource ) do
  begin
    AnalyzeCodeQuality( UTF8String( Copy( CSource, 1, i ) ), 'C:\p\Sample.pas', Options );
    // And with the routine ended right there
    AnalyzeCodeQuality( UTF8String( Copy( CSource, 1, i ) + ' end end begin Z := W' ), 'C:\p\Sample.pas', Options );
  end;
  AnalyzeCodeQuality( 'unit S; interface implementation procedure A( X: Intf ); begin var end begin Z := W', 'C:\p\S.pas', Options );
  Assert.AreEqual( 'V|', ReportedIn( 'procedure A( X: Intf ); begin var end; procedure B; begin var V := TTest.Create; end;' ),
    'and the next routine is still read' );
end;

procedure TTestCodeQualityCore.TestNestedRecordIsKnownByItsOuterType;
const
  CNested           = 'type TItem = record X: Integer; end; ';
var
  oTypes            : TDeclaredTypes;

  function Run( const AType, AOuterBody: string ): Integer;
  begin
    Result          := 0;
    oTypes          := TDeclaredTypes.Create;
    try
      oTypes.Add( UTF8String( 'unit A; interface type TOuter = class' + AOuterBody + ' end; TLast = class end; implementation end.' ) );
      oTypes.Add( 'unit B; interface type TOther = class public type TItem = class end; end; implementation end.' );
      for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
        'procedure Run;' + CRLF + 'begin' + CRLF + '  var M := ' + AType + '.Create( 1 );' + CRLF + 'end;' + CRLF + 'end.' ),
        'C:\p\Sample.pas', TCodeQualityOptions.Defaults, oTypes ) do
        if Issue.Category = icMissingTryFinally then
          Inc( Result );
    finally
      oTypes.Free;
    end;
  end;

begin
  Assert.AreEqual( 0, Run( 'TOuter.TItem', ' public ' + CNested ), 'a nested record' );
  Assert.AreEqual( 0, Run( 'A.TOuter.TItem', ' public ' + CNested ), 'with the unit as well' );
  Assert.AreEqual( 1, Run( 'TOther.TItem', ' public ' + CNested ), 'the nested class of the other one' );
  Assert.AreEqual( 1, Run( 'TItem', ' public ' + CNested ), 'no outer type to tell them apart' );
  Assert.AreEqual( 0, Run( 'TOuter.TItem', '( TBase, IFoo ) public ' + CNested ), 'a class with ancestors' );
  Assert.AreEqual( 0, Run( 'TOuter.TItem', ' sealed ( TBase<Integer> ) public ' + CNested ), 'a sealed class' );
  Assert.AreEqual( 0, Run( 'TOuter<Integer>.TItem', ' public ' + CNested ), 'a generic outer type' );
  Assert.AreEqual( 0, Run( 'TOuter.TItem', ' F: record Y: Integer; end; class var G: Byte; class function H: Byte; public ' + CNested ),
    'after a record without a name and class members' );
  Assert.AreEqual( 0, Run( 'TOuter.TItem', ' public type TFwd = class; TRef = class of TOuter; TErr = class( Exception ); ' +
    'TFwd = class end; ' + CNested ), 'after nested types with and without a body' );
  Assert.AreEqual( 0, Run( 'TOuter.TMid.TItem', ' public type TMid = class ' + CNested + ' end;' ), 'two levels down' );
  Assert.AreEqual( 1, Run( 'TLast.TItem', ' public ' + CNested ), 'a class that does not declare it' );
end;

procedure TTestCodeQualityCore.TestComponentWithAnOwnerIsNotMissingTryFinally;
var
  oProject, oLibrary: TDeclaredTypes;

  function Run( const ACreation: string ): Integer;
  begin
    Result          := 0;
    for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF +
      'type TOwn = class( TMine ) end;' + CRLF + 'implementation' + CRLF + 'procedure Run;' + CRLF + 'begin' + CRLF +
      '  var M := ' + ACreation + ';' + CRLF + 'end;' + CRLF + 'end.' ), 'C:\p\Sample.pas', TCodeQualityOptions.Defaults,
      oProject, oLibrary ) do
      if Issue.Category = icMissingTryFinally then
        Inc( Result );
  end;

begin
  oLibrary          := nil;
  oProject          := TDeclaredTypes.Create;
  try
    oLibrary        := TDeclaredTypes.Create;
    oProject.Add( 'unit A; interface type TMine = class; TMine = class( Lib.TGauge, IFoo ) end; TPlain = class( TObject ) end; ' +
      'TBare = class end; TLoop = class( TLoop2 ) end; TLoop2 = class( TLoop ) end; TTwice = class( TComponent ) end; ' +
      'implementation end.' );
    oProject.Add( 'unit B; interface type TTwice = class( TStream ) end; implementation end.' );
    oProject.Add( 'unit C; interface type TFrame = class( TObject ) end; TDataSet = class end; ' +
      'TForm = class( Vcl.Forms.TForm ) end; TPart = class( TComponent ) end; implementation end.' );
    oLibrary.Add( 'unit Lib; interface type TGauge = class( TGraphicControl ) end; TPart = class end; TOuter = class ' +
      'type TPart = class( TStream ) end; TPiece = class( TComponent ) end; end; TPiece = class end; implementation end.', True );

    Assert.AreEqual( 0, Run( 'TOwn.Create( Form1 )' ), 'an owner of any name' );
    Assert.AreEqual( 0, Run( 'TOwn.Create( Self, 1 )' ), 'an owner before other parameters' );
    Assert.AreEqual( 0, Run( 'TOwn.Create( Self.Owner )' ), 'a qualified owner' );
    Assert.AreEqual( 0, Run( 'TGauge.Create( FOwner, 1 )' ), 'a library component' );
    Assert.AreEqual( 0, Run( 'TComponent.Create( Form1 )' ), 'a component of the VCL' );
    Assert.AreEqual( 0, Run( 'TPlain.Create( Self )' ), 'Self alone, as before' );
    Assert.AreEqual( 0, Run( 'TForm.Create( Main )' ), 'a class the project puts in front of the VCL''s own' );
    Assert.AreEqual( 0, Run( 'TOuter.TPiece.Create( Main )' ), 'a nested component' );

    Assert.AreEqual( 1, Run( 'TOwn.Create( nil )' ), 'no owner' );
    Assert.AreEqual( 1, Run( 'TOwn.Create' ), 'no parameters' );
    Assert.AreEqual( 1, Run( 'TOwn.Create( 1 )' ), 'a number' );
    Assert.AreEqual( 1, Run( 'TOwn.Create( True )' ), 'a Boolean' );
    Assert.AreEqual( 1, Run( 'TOwn.Create( Find( 1 ) )' ), 'a call, which may give nil' );
    Assert.AreEqual( 1, Run( 'TPlain.Create( Form1 )' ), 'a class that is no component' );
    Assert.AreEqual( 1, Run( 'TPlain.Create( Self, 1 )' ), 'the same with Self' );
    Assert.AreEqual( 1, Run( 'TBare.Create( Form1 )' ), 'a class without an ancestor' );
    Assert.AreEqual( 1, Run( 'TUnknown.Create( Form1 )' ), 'a class nothing is known of' );
    Assert.AreEqual( 1, Run( 'TFrame.Create( Data )' ), 'the project''s own class, named like a component' );
    Assert.AreEqual( 1, Run( 'TDataSet.Create( Data )' ), 'the same without an ancestor' );
    Assert.AreEqual( 1, Run( 'TOuter.TPart.Create( Data )' ), 'a nested class, named like a component elsewhere' );
    Assert.AreEqual( 1, Run( 'TTwice.Create( Form1 )' ), 'a name with two ancestors' );
    Assert.AreEqual( 1, Run( 'TLoop.Create( Form1 )' ), 'ancestors that go in a circle' );
  finally
    oLibrary.Free;
    oProject.Free;
  end;
end;

procedure TTestCodeQualityCore.TestTypesWithoutOwnEndKeepTheCreationCheck;
const
  CTypes            : array[ 0..7 ] of string = (
    'EFoo = class( Exception );',
    'EFoo = class( Exception ) { no body } ;',
    'IFoo = interface;',
    'TFooClass = class of TObject;',
    'TFoo = class;',
    'TFoo = record A: Byte; case Byte of 0: ( B: Byte ); 1: ( C: Word ); end;',
    'TFoo = class( TObject ) FX: Integer; end;',
    'IFoo = interface( IInterface ) procedure Run; end;' );
begin
  for var sType in CTypes do
    Assert.AreEqual( 1, CountIssues( 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
      'type' + CRLF + '  ' + sType + CRLF +
      'procedure Fill;' + CRLF +
      'var' + CRLF + '  L: TList;' + CRLF +
      'begin' + CRLF +
      '  L := TList.Create;' + CRLF +
      'end;' + CRLF +
      'procedure Guarded;' + CRLF +
      'var' + CRLF + '  L: TList;' + CRLF +
      'begin' + CRLF +
      '  L := TList.Create;' + CRLF +
      '  try' + CRLF + '    L.Add( nil );' + CRLF + '  finally' + CRLF + '    L.Free;' + CRLF + '  end;' + CRLF +
      'end;' + CRLF + 'end.', icMissingTryFinally ), sType );
end;

procedure TTestCodeQualityCore.TestInlineConstEndsWithItsStatement;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'type' + CRLF + '  TFoo = class' + CRLF + '  const' + CRLF + '    cA = 41;' + CRLF + '    cB = 42;' + CRLF +
    '  end;' + CRLF + // line 9
    'procedure Run;' + CRLF +
    'const' + CRLF + '  cC = 43;' + CRLF + '  cD = 44;' + CRLF +
    'begin' + CRLF +
    '  const cMax: TRange = ( Low: 5; High: 6 );' + CRLF + // line 15: the constant itself
    '  Sleep( 5000 );' + CRLF + // line 16: reported
    '  const cName = 7;' + CRLF +
    '  Level := 8;' + CRLF + // line 18: reported
    'end;' + CRLF +
    'const' + CRLF + '  cE = 45; { c }' + CRLF + '  cF: Integer = 46;' + CRLF + 'end.';
  var Options       := Default( TCodeQualityOptions );
  Options.CheckMagicNumbers := True;
  var sFound        := '';
  for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', Options ) do
    sFound          := sFound + IntToStr( Issue.Line ) + ':' + Issue.CodePreview + ';';
  Assert.AreEqual( '16:5000;18:8;', sFound );
end;

procedure TTestCodeQualityCore.TestCommentBeforeReraiseIsNotCatchAll;
const
  CHead             = 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure Run;' + CRLF +
    'begin' + CRLF + '  try' + CRLF + '    Work;' + CRLF + '  except' + CRLF + '    Log; // tidy up' + CRLF;
  CTail             = '  end;' + CRLF + 'end;' + CRLF + 'end.';
begin
  Assert.AreEqual( 0, CountIssues( CHead + '    raise;' + CRLF + CTail, icCatchAllException ), 're-raised' );
  Assert.AreEqual( 1, CountIssues( CHead + CTail, icCatchAllException ), 'control: swallowed' );
end;

procedure TTestCodeQualityCore.TestUnknownCategoryAndSeverityAreRefused;
begin
  Assert.AreEqual( 'Magic Number', IssueCategoryToString( icMagicNumber ) );
  Assert.AreEqual( 'Warning', IssueSeverityToString( isWarning ) );
  Assert.WillRaise(
    procedure
    begin
      IssueCategoryToString( TIssueCategory( Ord( High( TIssueCategory ) ) + 1 ) );
    end, EArgumentOutOfRangeException );
  Assert.WillRaise(
    procedure
    begin
      IssueSeverityToString( TIssueSeverity( Ord( High( TIssueSeverity ) ) + 1 ) );
    end, EArgumentOutOfRangeException );
end;

/// <summary>An issue with the fields the results list shows.</summary>
/// <param name="AUnit">The unit's name.</param>
/// <param name="ALine">The line.</param>
/// <param name="ACategory">The category.</param>
/// <param name="ASeverity">The severity.</param>
/// <returns>The issue.</returns>
function MakeIssue( const AUnit: string; ALine: Integer; ACategory: TIssueCategory; ASeverity: TIssueSeverity ): TCodeQualityIssue;
begin
  Result            := Default( TCodeQualityIssue );
  Result.UnitName   := AUnit;
  Result.Line       := ALine;
  Result.Category   := ACategory;
  Result.Severity   := ASeverity;
  Result.Description := 'about ' + AUnit;
  Result.FileName   := 'C:\p\' + AUnit + '.pas';
end;

/// <summary>Row numbers as text, for a comparison that shows both sides.</summary>
/// <param name="ARows">The rows.</param>
/// <returns>The numbers, separated by commas.</returns>
function RowsText( const ARows: TArray<Integer> ): string;
begin
  Result            := '';
  for var iRow in ARows do
    Result          := Result + ',' + IntToStr( iRow );
  Result            := Copy( Result, 2, MaxInt );
end;

procedure TTestCodeQualityCore.TestFilterIssues;
begin
  var Issues: TArray<TCodeQualityIssue> := [ MakeIssue( 'A', 1, icMagicNumber, isWarning ), MakeIssue( 'B', 2, icHardcodedString, isInfo ),
    MakeIssue( 'C', 3, icMagicNumber, isInfo ) ];

  Assert.AreEqual( '0,1,2', RowsText( FilterIssues( Issues, cAllIssues, cAllIssues ) ), 'no filter' );
  Assert.AreEqual( '0,2', RowsText( FilterIssues( Issues, 'Magic Number', cAllIssues ) ), 'by category' );
  Assert.AreEqual( '1,2', RowsText( FilterIssues( Issues, cAllIssues, 'Info' ) ), 'by severity' );
  Assert.AreEqual( '2', RowsText( FilterIssues( Issues, 'Magic Number', 'Info' ) ), 'by both' );
  Assert.AreEqual( '', RowsText( FilterIssues( Issues, 'Empty Except', cAllIssues ) ), 'nothing matches' );
end;

procedure TTestCodeQualityCore.TestSortIssues;
begin
  var Issues: TArray<TCodeQualityIssue> := [ MakeIssue( 'beta', 10, icMagicNumber, isInfo ), MakeIssue( 'Alpha', 9, icMagicNumber, isInfo ),
    MakeIssue( 'Gamma', 100, icMagicNumber, isInfo ) ];
  var Rows: TArray<Integer> := [ 0, 1, 2 ];

  SortIssues( Issues, Rows, 1, True );
  Assert.AreEqual( '1,0,2', RowsText( Rows ), 'lines by value' );
  SortIssues( Issues, Rows, 1, False );
  Assert.AreEqual( '2,0,1', RowsText( Rows ), 'lines descending' );
  SortIssues( Issues, Rows, 0, True );
  Assert.AreEqual( '1,0,2', RowsText( Rows ), 'units, case ignored' );
  SortIssues( Issues, Rows, 0, False );
  Assert.AreEqual( '2,0,1', RowsText( Rows ), 'units from Z to A' );

  var Same: TArray<TCodeQualityIssue> := nil;
  var AllRows: TArray<Integer> := nil;
  for var I := 0 to 49 do
  begin
    Same            := Same + [ MakeIssue( 'U' + IntToStr( I mod 2 ), I, icMagicNumber, isInfo ) ];
    AllRows         := AllRows + [ I ];
  end;
  var sExpected     := RowsText( AllRows );
  SortIssues( Same, AllRows, 2, True );
  Assert.AreEqual( sExpected, RowsText( AllRows ), 'equal rows keep their order' );
  SortIssues( Same, AllRows, 2, False );
  Assert.AreEqual( sExpected, RowsText( AllRows ), 'and descending too' );
end;

procedure TTestCodeQualityCore.TestIssueCell;
begin
  var Issue         := MakeIssue( 'Main', 12, icHardcodedString, isInfo );
  var Cells: TArray<string> := nil;
  for var I := 0 to cIssueColumnCount - 1 do
    Cells           := Cells + [ IssueCell( Issue, I ) ];

  Assert.AreEqual( 'Main|12|Hardcoded String|Info|about Main|C:\p\Main.pas', string.Join( '|', Cells ) );
  Assert.WillRaise(
    procedure
    begin
      IssueCell( Issue, cIssueColumnCount );
    end, EArgumentOutOfRangeException );
end;

procedure TTestCodeQualityCore.TestFindIssueRow;
begin
  var Issues: TArray<TCodeQualityIssue> := [ MakeIssue( 'Main', 1, icMagicNumber, isInfo ), MakeIssue( 'Alpha', 2, icMagicNumber, isInfo ),
    MakeIssue( 'Model', 3, icMagicNumber, isInfo ) ];
  var Rows: TArray<Integer> := [ 1, 0, 2 ]; // Alpha, Main, Model

  Assert.AreEqual( 1, FindIssueRow( Issues, Rows, 'm', 0, False ), 'the first one' );
  Assert.AreEqual( 2, FindIssueRow( Issues, Rows, 'M', 2, False ), 'from the row asked for' );
  Assert.AreEqual( -1, FindIssueRow( Issues, Rows, 'Al', 1, False ), 'not above it' );
  Assert.AreEqual( 0, FindIssueRow( Issues, Rows, 'Al', 1, True ), 'unless it goes round' );
  Assert.AreEqual( -1, FindIssueRow( Issues, Rows, 'odel', 0, True ), 'only the start of a name counts' );
  Assert.AreEqual( -1, FindIssueRow( Issues, nil, 'M', 0, True ), 'an empty list' );
  Assert.AreEqual( 0, FindIssueRow( Issues, Rows, 'Al', -1, True ), 'a negative start is the first row' );
  Assert.AreEqual( 1, FindIssueRow( Issues, Rows, 'M', 3, True ), 'a start past the end goes round' );
end;

procedure TTestCodeQualityCore.TestEllipsisIsNoFilePath;
  function Hardcoded( const AText: string ): Integer;
  begin
    var Options     := Default( TCodeQualityOptions );
    Options.CheckHardcodedStrings := True;
    Options.MinStringLength := 5;
    Result          := Length( AnalyzeCodeQuality( UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
          'procedure Run;' + CRLF + 'begin' + CRLF + '  Show( ''' + AText + ''' );' + CRLF + 'end;' + CRLF + 'end.' ),
        'C:\p\Sample.pas', Options ) );
  end;

begin
  for var sText in TArray<string>.Create( 'Loading... please wait', 'Rows 1..10 are shown' ) do
    Assert.AreEqual( 1, Hardcoded( sText ), sText );
  for var sPath in TArray<string>.Create( '..\Data\Settings.ini', '../data/settings', 'Data\..\Settings.ini', 'C:\Data' ) do
    Assert.AreEqual( 0, Hardcoded( sPath ), sPath );
end;

/// <summary>The literals and variables of the issues found with every check on, in source order.</summary>
/// <param name="ASource">Text of the unit or program.</param>
/// <returns>Each code preview, joined with "|".</returns>
function Previews( const ASource: string ): string;
begin
  Result            := '';
  var Options       := TCodeQualityOptions.Defaults;
  Options.CheckMagicNumbers := True;
  Options.CheckHardcodedStrings := True;
  for var Issue in AnalyzeCodeQuality( UTF8String( ASource ), 'C:\p\Sample.pas', Options ) do
    Result          := Result + '|' + Issue.CodePreview;
  Result            := Copy( Result, 2, MaxInt );
end;

procedure TTestCodeQualityCore.TestIfdefBranchesDoNotSwitchLaterChecksOff;
const
  LATER             = CRLF + 'procedure TFoo.Later;' + CRLF + 'const' + CRLF + '  cSize = 77;' + CRLF + 'var' + CRLF +
    '  oList: TList;' + CRLF + 'begin' + CRLF +
    '  oList := TList.Create;' + CRLF + 'end;' + CRLF + 'procedure TFoo.Last;' + CRLF + 'var' + CRLF + '  oList: TList;' + CRLF + 'begin' + CRLF +
    '  oList := TList.Create; try Foo; finally oList.Free; end;' + CRLF + 'end;' + CRLF + 'end.';
  HEAD              = 'unit Sample; interface implementation' + CRLF + 'procedure TFoo.First;' + CRLF + 'begin' + CRLF;
begin
  for var sBody in TArray<string>.Create(
      '{$IFDEF A} if X then begin {$ELSE} if Y then begin {$ENDIF} Foo; end;',
      '{$IFDEF A} try {$ELSE} Go; try {$ENDIF} Foo; finally Bar; end;',
      '{$IFDEF A} Foo( X, {$ELSE} Foo( Y, {$ENDIF} Z );' ) do
    Assert.AreEqual( 'oList := ...Create', Previews( HEAD + sBody + CRLF + 'end;' + LATER ), False, sBody );

  // What is no heading ends nothing: the routine around it is guarded all the same
  Assert.AreEqual( '', Previews( HEAD + '  try' + CRLF + '    Queue( nil, procedure begin Foo; end );' + CRLF +
    '    Queue( nil, procedure( A: Integer ) var B: Integer; begin Foo; end );' + CRLF + '    Queue( function: TObject begin Foo; end );' + CRLF +
    '    var oList := TList.Create;' + CRLF + '  finally' + CRLF + '    oList.Free;' + CRLF +
    '  end;' + CRLF + 'end;' + CRLF + 'end.' ), False, 'anonymous methods' );
  Assert.AreEqual( 'oList := ...Create', Previews( 'unit Sample; interface implementation' + CRLF + 'type' + CRLF +
    '  TFoo = class' + CRLF + '    procedure Go( const A: Integer );' + CRLF + '    function Get: Integer;' + CRLF + '  end;' + LATER ), False, 'a class' );
end;

procedure TTestCodeQualityCore.TestProgramIsCheckedWithoutItsUsesClause;
begin
  Assert.AreEqual( '55|oList := ...Create', Previews( 'program Sample;' + CRLF + 'uses' + CRLF + '  Vcl.Forms, Main in ''Main.pas'' {MainForm};' + CRLF +
    '{$R *.res}' + CRLF + 'const' + CRLF + '  cSize = 77;' + CRLF + 'begin' + CRLF +
    '  Run( 55 );' + CRLF + '  var oList := TList.Create;' + CRLF + 'end.' ), False );
  Assert.AreEqual( '', Previews( 'library Sample;' + CRLF + 'uses Main in ''Main.pas'';' + CRLF + 'exports' + CRLF +
    '  Run name ''RunIt'', Stop index 12 name ''StopIt'';' + CRLF + 'begin' + CRLF + 'end.' ), False, 'a library' );
end;

procedure TTestCodeQualityCore.TestOnlyLocalsNeedTryFinally;
const
  HEAD              = 'unit Sample; interface implementation' + CRLF + 'var' + CRLF + '  GCache: TList;' + CRLF;
begin
  Assert.AreEqual( '', Previews( HEAD + 'procedure Setup; begin' + CRLF + '  GCache := TList.Create;' + CRLF + 'end;' + CRLF + 'end.' ), False,
    'a unit variable' );
  Assert.AreEqual( '', Previews( HEAD + 'initialization' + CRLF + '  GCache := TList.Create;' + CRLF + '  TBar.Cache := TList.Create;' + CRLF +
    'finalization' + CRLF + '  GCache.Free;' + CRLF + 'end.' ), False, 'in the initialization section' );
  Assert.AreEqual( '', Previews( HEAD + 'procedure Make( out AList: TList ); begin' + CRLF + '  AList := TList.Create;' + CRLF + 'end;' + CRLF +
    'end.' ), False, 'an out parameter' );
  Assert.AreEqual( '', Previews( HEAD + 'function MakeList: TList; begin' + CRLF + '  MakeList := TList.Create;' + CRLF + 'end;' + CRLF + 'end.' ),
    False, 'the function''s own name' );

  Assert.AreEqual( 'Local := ...Create', Previews( HEAD + 'procedure Outer; var Local: TList;' + CRLF + '  procedure Inner; begin' + CRLF +
    '    Local := TList.Create;' + CRLF + '  end;' + CRLF + 'begin' + CRLF + '  Inner;' + CRLF + 'end;' + CRLF + 'end.' ), False, 'the outer routine''s' );
  Assert.AreEqual( 'Item := ...Create', Previews( HEAD + 'initialization' + CRLF + '  var Item := TList.Create;' + CRLF + '  Item.Free;' + CRLF +
    'end.' ), False, 'an inline variable' );
end;

/// <summary>The variables a routine's creations are reported for.</summary>
/// <param name="AStatement">The routine's statements.</param>
/// <returns>The names, each followed by a bar.</returns>
function CreationsOf( const AStatement: string ): string;
begin
  Result            := '';
  var Options       := Default( TCodeQualityOptions );
  Options.CheckMissingTryFinally := True;
  for var Issue in AnalyzeCodeQuality( UTF8String( 'unit Sample; interface implementation' + CRLF + 'procedure Run;' + CRLF +
    'var X, L: TObject; I: Integer; A: TArray<TObject>;' + CRLF + 'begin' + CRLF + '  ' + AStatement + CRLF + 'end;' + CRLF + 'end.' ),
    'C:\p\Sample.pas', Options ) do
    Result          := Result + Issue.Description.Split( [ '.' ] )[ 0 ] + '|';
end;

procedure TTestCodeQualityCore.TestACreationInsideAnotherObjectsTry;
begin
  for var sStatement in TArray<string>.Create(
      'L := TList.Create; try X := TFoo.Create; X.Go; finally L.Free; end;',
      'L := TList.Create; try X := TFoo.Create( nil ); X.Go; X.Free; finally L.Free; end;',
      'L := TList.Create; try X := TFoo.Create( S + ''a'' ); if Assigned( X ) then X.Go; finally L.Free; end;',
      'try X := TFoo.Create; X.Go; FreeAndNil( X ); except Beep; end;',
      'try X := TFoo.Create; X.Go; except on E: Exception do Log( E ); end;' ) do
    Assert.AreEqual( 'X|', CreationsOf( sStatement ), sStatement );
  Assert.AreEqual( 'L|', CreationsOf( 'try L := TList.Create; X := TFoo.Create( X ); L.Go; except Beep; end;' ), 'its own parameter' );
  Assert.AreEqual( 'X|', CreationsOf( 'X := TFoo.Create; L := TList.Create; try L.Add( nil ); finally L.Free; end;' ), 'outside, as ever' );

  for var sStatement in TArray<string>.Create(
      'L := TList.Create; try X := TFoo.Create; try X.Go; finally X.Free; end; finally L.Free; end;',
      'X := nil; try X := TFoo.Create; X.Go; finally X.Free; end;',
      'X := nil; L := nil; try X := TFoo.Create; L := TList.Create; X.Go; finally L.Free; FreeAndNil( X ); end;',
      'try X := TFoo.Create; X.Go; finally if X <> nil then begin X.Free; end; end;',
      'try X := TFoo.Create; X.Go; X.Free; except X.Free; raise; end;',
      'try X := TFoo.Create; Result := X; except Beep; end;',
      'try X := TFoo.Create; Exit( X ); except Beep; end;',
      'try X := TFoo.Create; FItem := X { kept } ; except Beep; end;',
      'try X := TFoo.Create; L.Add( X ); except Beep; end;',
      'try X := TFoo.Create; L.Add( 1, X as TBar ); except Beep; end;',
      'try X := EFoo.Create( S ); raise X; except Beep; end;',
      'try X := TThread.Create( True ); X.FreeOnTerminate := True; X.Start; except Beep; end;',
      'try X := TLabel.Create( Form ); X.Parent := Form; finally Form.Free; end;',
      'try X := TThing.Create( 1 ); X.Go; finally X := nil; end;',
      'try X := TFoo.Create( S, 1 ); L := TBar.Create( X, 1 ); X.Go; finally L.Free; end;',
      'X := TFoo.Create; L := TFoo.Create; try I := 0; var N := TFoo.Create; try N.Go; finally N.Free; end; finally L.Free; X.Free; end;' ) do
    Assert.AreEqual( '', CreationsOf( sStatement ), sStatement );
end;

procedure TTestCodeQualityCore.TestACreationOutsideATryThatFreesItselfOrIsRaised;
begin
  for var sStatement in TArray<string>.Create(
      'X := TThread.Create( True ); X.FreeOnTerminate := True; X.Start;',
      'X := EFoo.Create( S ); X.ErrorCode := 5; raise X;',
      'X := EFoo.Create( S ); if I = 0 then begin X.ErrorCode := 5; raise X end;',
      'X := EFoo.Create( S ); raise X at ReturnAddress;',
      'X := EFoo.Create( S ); repeat raise X until I = 0;',
      'X := EFoo.Create( S ); if I = 0 then begin X.ErrorCode := 5; raise X end else begin X.ErrorCode := 6; raise X; end;',
      'if I = 0 then begin X := EFoo.Create( S ); raise X; end; X := EBar.Create( S ); X.ErrorCode := 5; raise X;',
      'try X := EFoo.Create( S ); raise X; except on X: Exception do Log( X ); end;',
      'L := TList.Create; if I = 0 then begin X := EFoo.Create( S ); raise X; end; try L.Go; finally L.Free; end;',
      'X := TFoo.Create; if I = 0 then raise X; try X.Go; finally X.Free; end;',
      'if I = 0 then X := TFoo.Create( True ) else X := TBar.Create( True ); X.FreeOnTerminate := True; X.Start;' ) do
    Assert.AreEqual( '', CreationsOf( sStatement ), sStatement );

  for var sStatement in TArray<string>.Create(
      'X := TFoo.Create; X.Go; Result := X;',
      'X := TFoo.Create; L.Add( X );',
      'X := TFoo.Create; X.Go; X.Free;',
      'X := TFoo.Create; X.Go; raise EFoo.Create( S );',
      'X := TFoo.Create; L.FreeOnTerminate := True;',
      'X := TThread.Create( True ); X.FreeOnTerminate := False; X.Start;',
      'X := TThread.Create( True ); if X.FreeOnTerminate then Beep;',
      'try X := TWorker.Create; X.FreeOnTerminate := False; X.Start; except Beep; end;',
      'X := EFoo.Create( S ); if I = 0 then raise X; X.Go; X.Free;',
      'X := EFoo.Create( S ); raise X.Copy;',
      'X := EFoo.Create( S ); raise EFoo.Create( X );' ) do
    Assert.AreEqual( 'X|', CreationsOf( sStatement ), sStatement );

  for var sEnd in TArray<string>.Create( 'W.FreeOnTerminate := True; W.Start;', 'raise W;', 'try W.Go; finally W.Free; end;' ) do
    Assert.AreEqual( 'W|', CreationsOf( 'if I = 0 then begin var W := TFoo.Create; W.Go; end else begin var W := TBar.Create( True ); ' +
        sEnd + ' end;' ), 'two blocks: ' + sEnd );
end;

procedure TTestCodeQualityCore.TestACreationInsideTheValueIsNotTheVariables;
begin
  for var sStatement in TArray<string>.Create(
      'for I := 0 to 3 do L.Add( TObject.Create );',
      'for I := 3 downto 0 do A[ I ] := TObject.Create;',
      'for I := 0 to 3 do raise EFoo.Create( S );',
      'X := Root.Add( TObject.Create );',
      'X := Wrap( TObject.Create );',
      'X := Root.Add( S, ( TObject.Create ) );',
      'X := TPool.Take( TObject.Create );',
      'X := TPool.Take<TObject>( TObject.Create );',
      'A := A + [ TObject.Create ];',
      'A := [ TObject.Create, TObject.Create ];',
      'X := Table[ TKey.Create( 1 ) ];',
      'I := I + TCounter.Create.Next;',
      'X := if I = 0 then Wrap( TObject.Create ) else nil;',
      'X := TakeOwnership( TObject.Create );',
      'X := Track( TObject.Create );',
      'X := TwoOf( TObject.Create );',
      'X := Parse( TObject.Create );',
      'X := Enlist( TObject.Create );',
      'X := A + TFoo( TBar.Create );',
      'X := TFoo( A + TBar.Create );',
      'X := if I < 3 then Wrap( TObject.Create ) else Wrap( TObject.Create );',
      'if I = 0 then X := nil else TObject.Create;',
      'X := if I = 0 then TFoo.Create( Self ) else TBar.Create( Self );',
      'if I = 0 then X := if B then nil else nil else TObject.Create;' ) do
    Assert.AreEqual( '', CreationsOf( sStatement ), sStatement );
end;

procedure TTestCodeQualityCore.TestACreationThatIsTheValueIsReported;
begin
  for var sStatement in TArray<string>.Create(
      'X := TObject.Create;',
      'X := TFoo.Create as TBar;',
      'X := TFoo.Create( Bar( 1 ) );',
      'X := TFoo.Create( A + [ 1 ], 2 );',
      'X := System.Classes.TList.Create;',
      'X := TDictionary<string, TObject>.Create;',
      'X := TFoo( TBar.Create );',
      'X := TFoo( TBase( TBar.Create( 1 ) ) );',
      'X := TList<TObject>( TBar.Create );',
      'X := App.Types.TFoo( TBar.Create );',
      'X := Pointer( TBar.Create );',
      'X := ( TBar.Create );',
      'X := ( TBar.Create as TFoo );',
      'X := TFooClass( FindClass( S ) ).Create;',
      'X := FindClass( S + T ).Create;',
      'X := Classes[ I + 1 ].Create;',
      'X := if I = 0 then TFoo.Create else nil;',
      'X := if ( I = 0 ) and B then TFoo.Create else nil;',
      'X := TcxGrid( TcxGrid.Create( nil ) );',
      'X := TfrxReport( TfrxReport.Create( nil ) );',
      'X := TppReport( TBar.Create );',
      'X := TwwGrid( TBar.Create );',
      'X := T3DView( TBar.Create );',
      'X := T_Foo( TBar.Create );',
      'X := tfoo( TFoo.Create );',
      'X := &TFoo( TBar.Create );',
      'X := EMyError( EMyError.Create( S ) );',
      'X := PFoo( TBar.Create );',
      'X := NativeInt( TFoo.Create );',
      'X := TFooClass( Pointer( NativeInt( P ) + 8 )^ ).Create;',
      'X := TClass( Base + 1 ).Create;',
      'X := if I < 3 then TFoo( TBar.Create ) else nil;',
      'X := if I = 0 then nil else TFoo.Create;',
      'X := if I = 0 then A + B else TFoo.Create;',
      'X := if I = 0 then nil else if I = 1 then nil else TFoo.Create;',
      'if B then X := if I = 0 then nil else TFoo.Create else Beep;',
      'X := if I = 0 then TFoo.Create( Self ) else TBar.Create( nil );',
      'X := if I = 0 then TFoo.Create( nil ) else TBar.Create( Self );',
      'X := if I = 0 then TFoo.Create( nil ) else TBar.Create( nil );',
      'X := if I = 0 then TPoint.Create( 1, 2 ) else TBar.Create;' ) do
    Assert.AreEqual( 'X|', CreationsOf( sStatement ), sStatement );
  Assert.AreEqual( 'L|X|', CreationsOf( 'for I := 0 to 3 do L := TFoo.Create; X := TFoo.Create;' ), 'beside a loop' );
end;

procedure TTestCodeQualityCore.TestDeclarationTextsAreNoHardcodedStrings;
const
  HEAD              = 'unit Sample; interface implementation' + CRLF;
  TAIL              = CRLF + 'procedure Run; begin Show( ''Later'' ); end;' + CRLF + 'end.';
begin
  for var sDeclaration in TArray<string>.Create(
      'function MessageBeep( A: Cardinal ): LongBool; stdcall; external ''user32.dll'' name ''MessageBeep'';',
      'procedure Beep2; external cLib name ''Beep'' + ''Two'' delayed;',
      'procedure Beep3; external ''some.dll'' index 77;',
      'procedure Old; deprecated ''Use NewOne''; begin end;',
      'type TFoo = class procedure Old; deprecated ''Use NewOne''; end;',
      'type IFoo = interface [ ''{3C5D1C1E-53B1-4E0B-8F0B-6A5B7C1D2E3F}'' ] procedure Go; end;',
      'type IFoo = interface( IBar ) [''{3C5D1C1E-53B1-4E0B-8F0B-6A5B7C1D2E3F}''] end;' ) do
    Assert.AreEqual( '''Later''', Previews( HEAD + sDeclaration + TAIL ), False, sDeclaration );
  Assert.AreEqual( '''{ab}''|''Later''', Previews( HEAD + 'procedure First; begin Show( [ ''{ab}'' ] ); end;' + TAIL ), False,
    'a text in braces in code' );
end;

procedure TTestCodeQualityCore.TestSummaryKeepsTheUnreadFiles;
begin
  Assert.AreEqual( 'Found 3 issue(s) in App.dproj', IssueSummary( 3, 3, False, 'App.dproj', nil ), False );
  Assert.AreEqual( 'Found 3 issue(s) in App.dproj; 2 file(s) could not be read: A.pas, B.pas',
    IssueSummary( 3, 3, False, 'App.dproj', [ 'C:\p\A.pas', 'C:\p\B.pas' ] ), False );
  Assert.AreEqual( 'Showing 1 of 3 issue(s) in App.dproj; 1 file(s) could not be read: A.pas',
    IssueSummary( 1, 3, True, 'App.dproj', [ 'C:\p\A.pas' ] ), False );
end;

/// <summary>A unit with one handler, whose <c>except</c> is on line 5 and whose content starts on line 6.</summary>
/// <param name="AContent">What stands between <c>except</c> and its <c>end</c>.</param>
/// <returns>The unit's text.</returns>
function UnitWithHandler( const AContent: string ): string;
begin
  Result            := 'unit Sample; interface implementation' + CRLF + 'procedure Run;' + CRLF + 'begin' + CRLF + '  try Go;' + CRLF +
    '  except' + CRLF + AContent + CRLF + '  end;' + CRLF + 'end;' + CRLF + 'end.';
end;

procedure TTestCodeQualityCore.TestEmptyOnHandlerIsReported;

  { The lines of the empty handlers found. }
  function EmptyLines( const AContent: string ): string;
  begin
    Result          := '';
    var Options     := Default( TCodeQualityOptions );
    Options.CheckEmptyExcept := True;
    Options.CheckCatchAllException := True;
    for var Issue in AnalyzeCodeQuality( UTF8String( UnitWithHandler( AContent ) ), 'C:\p\Sample.pas', Options ) do
    begin
      Assert.IsTrue( Issue.Category = icEmptyExcept, Issue.Description );
      Result        := Result + Issue.Line.ToString + '|';
    end;
  end;

begin
  for var sContent in TArray<string>.Create( 'on E: Exception do ;', 'on Exception do;', 'on E: Exception do', 'on E: Exception do begin end;',
      'on E: Exception do begin ; begin end; end', 'on E: System.SysUtils.EFoo do { on purpose } ;', 'on E: EFoo do ; else raise;',
      'on E: EFoo do begin end else raise;' ) do
    Assert.AreEqual( '6|', EmptyLines( sContent ), False, sContent );
  Assert.AreEqual( '7|9|', EmptyLines( 'on E: EOne do Log( E );' + CRLF + 'on E: ETwo do' + CRLF + '  ;' + CRLF + 'on EThree do begin' + CRLF + 'end;' ), False,
    'each on its own' );
  for var sContent in TArray<string>.Create( 'on E: Exception do Log( E );', 'on E: Exception do begin Log( E ); end;', 'on E: Exception do raise;',
      'on E: Exception do begin begin end; Log( E ); end;', 'on E: Exception do {$I Handler.inc} ;',
      'on E: Exception do {$IFDEF QUIET} ; {$ELSE} Log( E ); {$ENDIF}', 'on E: Exception do begin {$I Handler.inc} end;',
      'on E: Exception do try Go; finally Stop; end;', 'on E: Exception do for I := 0 to 3 do ;' ) do
    Assert.AreEqual( '', EmptyLines( sContent ), False, sContent );
end;

procedure TTestCodeQualityCore.TestEmptyOnHandlerSeverity;

  procedure Check( const AHandler: string; AExpected: TIssueSeverity );
  begin
    var Options     := Default( TCodeQualityOptions );
    Options.CheckEmptyExcept := True;
    var aIssues     := AnalyzeCodeQuality( UTF8String( UnitWithHandler( AHandler ) ), 'C:\p\Sample.pas', Options );
    Assert.AreEqual<NativeInt>( 1, Length( aIssues ), AHandler );
    Assert.IsTrue( aIssues[ 0 ].Severity = AExpected, AHandler );
  end;

begin
  for var sEvery in TArray<string>.Create( 'on E: Exception do ;', 'on exception do ;', 'on E: System.SysUtils.Exception do ;',
      'on E: Exception { all } do ;', 'on E: TObject do ;', 'on EAbort do Beep; else ;', 'on EAbort do Beep; else',
    'on EAbort do Beep; else begin ; end; ;' ) do
    Check( sEvery, isWarning );
  for var sOne in TArray<string>.Create( 'on E: EInOutError do ;', 'on EAbort do ;', 'on Exception: EAbort do ;' ) do
    Check( sOne, isInfo );
  // The "else" of an if in a handler, and one that does something, are none
  for var sFull in TArray<string>.Create( 'on EAbort do if A then Beep else ;', 'on EAbort do Beep; else raise;', 'on EAbort do Beep; else Log; Beep;',
    'on EAbort do Beep; else ; Log;', 'on EAbort do Beep; else begin end; Log;' ) do
    Assert.AreEqual( 0, CountIssues( UnitWithHandler( sFull ), icEmptyExcept ), sFull );
end;

procedure TTestCodeQualityCore.TestEmptyBlockIsAnEmptyExcept;
begin
  for var sContent in TArray<string>.Create( '', ';', 'begin end;', 'begin { nothing } end', 'begin begin end; end; ;' ) do
  begin
    Assert.AreEqual( 1, CountIssues( UnitWithHandler( sContent ), icEmptyExcept ), 'empty: ' + sContent );
    Assert.AreEqual( 0, CountIssues( UnitWithHandler( sContent ), icCatchAllException ), 'no catch-all: ' + sContent );
  end;
  for var sContent in TArray<string>.Create( 'begin Log; end;', 'begin end; Log;', 'Log; begin end;', 'if A then begin end;' ) do
  begin
    Assert.AreEqual( 0, CountIssues( UnitWithHandler( sContent ), icEmptyExcept ), 'not empty: ' + sContent );
    Assert.AreEqual( 1, CountIssues( UnitWithHandler( sContent ), icCatchAllException ), 'catch-all: ' + sContent );
  end;
end;

procedure TTestCodeQualityCore.TestVariableNamedOperatorKeepsTheLocals;
begin
  for var sName in TArray<string>.Create( 'Operation', 'Operator' ) do
    Assert.AreEqual( 1, CountIssues( 'unit Sample; interface implementation' + CRLF + 'procedure Run; var ' + sName + ': Integer; L: TStringList;' + CRLF +
        'begin L := TStringList.Create; end;' + CRLF + 'end.', icMissingTryFinally ), sName );
end;

procedure TTestCodeQualityCore.TestNumbersAndTextsAreOffByDefault;

  // The categories found in a unit with a number, a text, an unprotected creation and an empty handler
  function Categories( const AOptions: TCodeQualityOptions ): string;
  begin
    const sUnit     = 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'procedure Fill;' + CRLF +
      'var' + CRLF + '  L: TList;' + CRLF + 'begin' + CRLF + '  L := TList.Create;' + CRLF + '  L.Add( nil );' + CRLF + 'end;' + CRLF +
      'procedure Run;' + CRLF + 'begin' + CRLF + '  try' + CRLF + '    Send( ''Some text'', 5000 );' + CRLF + '  except' + CRLF + '  end;' + CRLF +
      'end;' + CRLF + 'end.';
    Result          := '';
    for var Issue in AnalyzeCodeQuality( UTF8String( sUnit ), 'C:\p\Sample.pas', AOptions ) do
      Result        := Result + IssueCategoryToString( Issue.Category ) + ';';
  end;

begin
  var Options       := TCodeQualityOptions.Defaults;
  var sDefault      := Categories( Options );
  Assert.Contains( sDefault, 'Empty Except;' );
  Assert.Contains( sDefault, IssueCategoryToString( icMissingTryFinally ) + ';' );
  Assert.DoesNotContain( sDefault, 'Magic Number;' );
  Assert.DoesNotContain( sDefault, 'Hardcoded String;' );

  Options.CheckMagicNumbers := True;
  Options.CheckHardcodedStrings := True;
  var sAll          := Categories( Options );
  Assert.Contains( sAll, 'Magic Number;' );
  Assert.Contains( sAll, 'Hardcoded String;' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestCodeQualityCore );

end.
