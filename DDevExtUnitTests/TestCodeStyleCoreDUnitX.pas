{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>CodeStyleCore</c>, the analysis core of the Code Style Checker.  Each case
/// feeds a small unit through <c>CheckStyleSource</c> with the checks under test switched on and
/// counts the violations of one rule.  Most cases prove correct code is NOT reported, each with a
/// control proving the rule still fires on the defect it exists for.
/// </summary>
unit TestCodeStyleCoreDUnitX;

interface

uses
  DUnitX.TestFramework, CodeStyleCore;

type
  /// <summary>DUnitX test fixture for the Code Style Checker's analysis core.</summary>
  [ TestFixture ]
  TTestCodeStyleCore = class
  private
    /// <summary>Checks a unit and counts the violations of one rule.</summary>
    /// <param name="Source">Text of the unit.</param>
    /// <param name="Options">Checks to run.</param>
    /// <param name="Rule">Rule name to count, such as <c>DeepNesting</c>.</param>
    /// <returns>The number of violations of <paramref name="Rule"/>.</returns>
    function CountRule( const Source: string; const Options: TStyleCheckOptions; const Rule: string ): Integer;
    /// <summary>Returns the defaults with the anti-pattern checks switched on.</summary>
    /// <returns>Options for the anti-pattern cases.</returns>
    function AntiPatternOptions: TStyleCheckOptions;
    /// <summary>Returns options with only the field and variable prefix checks on, and a few type rules.</summary>
    /// <returns>Options for the field-rule cases: String=s, Integer=i, Boolean=l.</returns>
    function PrefixOptions: TStyleCheckOptions;
  public
    /// <summary>
    /// Proves single-statement <c>if</c>s in sequence do not add up to "deep nesting": the depth
    /// rose on every <c>if</c> and fell only on <c>end</c>, so five of them anywhere in a unit made
    /// every later <c>if</c> a violation.
    /// </summary>
    [ Test ]
    procedure TestSequentialIfsAreNotDeepNesting;
    /// <summary>Control: control statements really nested past the limit are reported, once per level past it.</summary>
    [ Test ]
    procedure TestTrulyNestedIfsAreDeepNesting;
    /// <summary>
    /// Proves an <c>if .. else if .. else if</c> chain is one level, not one more per <c>else if</c>:
    /// <c>else</c> kept its <c>if</c> open, so a chain inside a <c>for</c> reached DeepNesting.
    /// </summary>
    [ Test ]
    procedure TestElseIfChainIsOneLevel;
    /// <summary>
    /// Proves a <c>begin</c> in both branches of an <c>$IFDEF</c> ( both are lexed ) does not stop
    /// LongMethod for the rest of the unit, and that each routine body is reported under its own
    /// name: an outer routine whose nested routine closed first used to be reported with no name,
    /// as was a program's main block.
    /// </summary>
    [ Test ]
    procedure TestLongMethodAfterIfdefBeginsAndNestedRoutine;
    /// <summary>
    /// Proves the violations come back in file order ( line, then column ) although the naming
    /// checks and the statement checks run as separate passes.
    /// </summary>
    [ Test ]
    procedure TestViolationsAreInFileOrder;
    /// <summary>
    /// Proves a <c>case</c> left open in the initialization section by both branches of an
    /// <c>$IFDEF</c> does not add a nesting level to the finalization section: each section starts
    /// with no code open.
    /// </summary>
    [ Test ]
    procedure TestSectionStartsWithNothingOpen;
    /// <summary>
    /// Proves two <c>with</c> statements one after the other are not "nested with": the with depth
    /// fell only on <c>end</c>, so <c>with A do Foo;</c> made the next <c>with</c> nested.
    /// </summary>
    [ Test ]
    procedure TestSequentialWithsAreNotNested;
    /// <summary>Control: a <c>with</c> inside another <c>with</c>'s statement is reported.</summary>
    [ Test ]
    procedure TestWithInsideWithIsNested;
    /// <summary>
    /// Proves a long routine is reported in a unit that declares a class: every <c>end</c>, the
    /// class's and a try's included, lowered the begin/end depth, so it never returned to zero and
    /// LongMethod never fired in a normal unit.  The short routine beside it is not reported.
    /// </summary>
    [ Test ]
    procedure TestLongMethodIsReportedInUnitWithClass;
    /// <summary>
    /// Proves each parameter list is counted on its own, and by parameter names: the count never reset ( the list's
    /// closing bracket had already lowered the depth when the check ran ), so it ran on across the unit into figures
    /// like "491 parameters", and <c>A, B: Integer</c> counted once.  Two short lists, then one of seven names
    /// ( six colons ) with a limit of six, give exactly one finding, of seven.
    /// </summary>
    [ Test ]
    procedure TestEachParameterListIsCountedOnItsOwn;
    /// <summary>
    /// Proves the parameter-list pass reads only headings: an anonymous method with no parameters took the next
    /// identifier as its name and counted a CALL's arguments ( "Log has 7 parameters" ), a generic constraint's colon
    /// ( <c>Foo&lt;T: class&gt;</c> ) ended the heading so the routine was never counted, and a <c>class operator</c>
    /// was never looked at.
    /// </summary>
    [ Test ]
    procedure TestParameterListsOfHeadingsOnly;
    /// <summary>
    /// Proves an anonymous method, with and without parameters, does not end the routine around it: a long routine
    /// holding one is reported by its own name, and nesting open around it still counts.
    /// </summary>
    [ Test ]
    procedure TestAnonymousMethodKeepsTheRoutine;
    /// <summary>Proves a property in a protected section is not reported as a field without F.</summary>
    [ Test ]
    procedure TestPropertyIsNotAField;
    /// <summary>
    /// Proves an attribute before a field ( <c>[Weak]</c> ) and an indexed property do not stop
    /// the checks after them: a field without F after both is still reported, once.
    /// </summary>
    [ Test ]
    procedure TestAttributeAndIndexedPropertyDoNotHideLaterFields;
    /// <summary>
    /// Proves an enumeration type does not switch the type checks off for the declarations after
    /// it ( the look-ahead used to leave the parenthesis depth at -1 ), and that an exception
    /// class ( <c>EOops = class( Exception )</c> ) is not told to start with T.
    /// </summary>
    [ Test ]
    procedure TestEnumerationDoesNotHideLaterDeclarations;
    /// <summary>
    /// Proves a field typed <c>string</c> is checked: the lexer reads <c>string</c> as a keyword,
    /// so the type name came out empty and the field was skipped by the F rule and by the
    /// <c>String=s</c> variable rule.
    /// </summary>
    [ Test ]
    procedure TestStringFieldAndVariableAreChecked;
    /// <summary>
    /// Proves a lowercase prefix rule is case-sensitive: <c>Item: Integer</c> used to pass the
    /// <c>i</c> rule and <c>LastName: Boolean</c> the <c>l</c> rule.  <c>iCount</c> and <c>lDone</c> pass.
    /// </summary>
    [ Test ]
    procedure TestLowercasePrefixIsCaseSensitive;
    /// <summary>
    /// Proves names the lexer reads as directive words ( <c>Name</c>, <c>Index</c>, <c>Default</c> )
    /// are checked like any other field name, and that a field after a parameterless method
    /// declaration is still checked.
    /// </summary>
    [ Test ]
    procedure TestDirectiveWordFieldNamesAreChecked;
    /// <summary>
    /// Proves units already written with their scope ( <c>System.SysUtils</c> ) are not reported:
    /// the part after the dot was looked up again as an unscoped name.
    /// </summary>
    [ Test ]
    procedure TestScopedUnitNamesAreNotReported;
    /// <summary>
    /// Control: unscoped names are reported with the right scoped name, a dotted unscoped name
    /// ( <c>Generics.Collections</c> ) included.
    /// </summary>
    [ Test ]
    procedure TestUnscopedUnitNamesAreReported;
    /// <summary>
    /// Proves the rule editor's conflict warning names only a shorter pattern listed before a longer one it starts
    /// ( the first matching rule wins ), ignoring case, and not the harmless reverse order ( review 2026-12-10, parser
    /// Low #14 ).
    /// </summary>
    [ Test ]
    procedure TestTypePatternConflictsNeedTheShorterFirst;
    /// <summary>Proves the parameter rule reports names only, of methods and of standalone routines, once each: a type
    /// followed by a semicolon ( <c>Sender: TObject; ...</c> ) was reported as a parameter without A.</summary>
    [ Test ]
    procedure TestParameterRuleReportsNamesOnly;
    /// <summary>Proves a <c>var</c> parameter of a standalone routine is no variable declaration: it was reported under
    /// VariablePrefix.  The local variable after it still is.</summary>
    [ Test ]
    procedure TestVarParameterIsNoVariable;
    /// <summary>A ")" directly after a name ( <c>= ( cMax )</c> ) closes its "(": left open, it turned the variable checks off
    /// for the rest of the unit.</summary>
    [ Test ]
    procedure TestBracketsAfterANameDoNotEndTheVariableChecks;
    /// <summary>Proves an exception class is recognised by its ancestor ( <c>Exception</c>, dotted, or an E class ) and told to
    /// start with E, not with T, and that a class with another ancestor keeps the T rule.</summary>
    [ Test ]
    procedure TestExceptionClassIsKnownByItsAncestor;
    /// <summary>Proves enumerations, sets and generic types are checked for T, and a parenthesised class constant is not
    /// taken for an enumeration.</summary>
    [ Test ]
    procedure TestEnumerationsSetsAndGenericsNeedT;
    /// <summary>Proves the statements of an initialization and of a finalization section are no type declarations when the
    /// unit's last declaration was a type: <c>if Foo = Bar then</c> was reported as a badly named type Foo.</summary>
    [ Test ]
    procedure TestTypesEndAtInitializationAndFinalization;
    /// <summary>Proves the stored text gives the same rules back, switched-off ones included, and that an empty list stays
    /// empty: stored as an empty text, it came back as the thirteen defaults.</summary>
    [ Test ]
    procedure TestTypePrefixRulesSurviveStoring;
    /// <summary>Proves the rule editor's text is read whole or refused with the line named: a malformed line was dropped
    /// silently, and a ";" or "|" split the stored text.</summary>
    [ Test ]
    procedure TestBadRuleLineIsRefused;
    /// <summary>Proves the methods of an interface or a record do not end the type section: every type after them went unchecked.</summary>
    [ Test ]
    procedure TestTypesAfterAnInterfaceOrARecordAreChecked;
    /// <summary>Proves <c>class procedure</c> in the implementation, or a forward class, does not switch the variable checks off.</summary>
    [ Test ]
    procedure TestLocalsOfAClassMethodAreChecked;
    /// <summary>Proves <c>A, B: string</c> checks both names, for variables and for fields, and that type arguments are no names.</summary>
    [ Test ]
    procedure TestEveryNameOfAListIsChecked;
    /// <summary>Proves <c>class var</c> and a nested record leave the section private, and that the record's own fields need no F.</summary>
    [ Test ]
    procedure TestPrivateHoldsPastClassVarAndANestedRecord;
    /// <summary>Proves the results list's rows: every cell, each filter, Line sorted as a number, equal rows left in the order
    /// found, and a unit found by the letters typed.</summary>
    [ Test ]
    procedure TestResultRowsAreFilteredSortedAndFound;
    /// <summary>Proves the constants of a record or class are taken neither for types nor for fields.</summary>
    [ Test ]
    procedure TestConstantsInATypeAreNoTypes;
    /// <summary>Proves "A: Integer end;" closes the type: what follows it is no longer read as types.</summary>
    [ Test ]
    procedure TestATypeEndsWithoutASemicolonBeforeItsEnd;
    /// <summary>Proves a type with a heading in each {$IFDEF} branch closes at its one "end".</summary>
    [ Test ]
    procedure TestTwoHeadingsOfOneTypeHaveOneEnd;
    /// <summary>Proves a comment or directive between a name and its comma, colon or "=" loses no name, and that a record in an array
    /// keeps its fields out of the variable check.</summary>
    [ Test ]
    procedure TestACommentAfterANameHidesNothing;
    /// <summary>Proves the word <c>function</c> in <c>reference to function</c> does not end the type or variable section, and that a method
    /// resolution clause ( <c>function IFoo.Bar = Baz;</c> ) is no type.</summary>
    [ Test ]
    procedure TestReferenceToAFunctionEndsNoSection;
    /// <summary>Proves looking past a name takes no keyword away: <c>private</c> and <c>const</c> after a commented heading still count, and
    /// a source that ends inside a declaration is read without an error.</summary>
    [ Test ]
    procedure TestLookingPastANameTakesNoKeyword;
    /// <summary>Proves two headings of different kinds share one "end", and that an enumeration in a class is checked.</summary>
    [ Test ]
    procedure TestHeadingsOfTwoKindsAndNestedEnumerations;
    /// <summary>Proves the parameters of a procedure variable, and labels after an inline variable, are no variables.</summary>
    [ Test ]
    procedure TestParametersAndLabelsAreNoVariables;
    /// <summary>
    /// Proves a private field whose type is no plain name ( an array, a set, a pointer, a method type ) is held to the F rule,
    /// and that one with the F, a public one and the parameters of a method type stay silent.
    /// </summary>
    [ Test ]
    procedure TestFieldsWithoutATypeNameNeedTheF;
    /// <summary>
    /// Proves an <c>array of String</c> rule replaces the F rule for a field as it does for a variable, and that a comment
    /// before a field's type does not hide the type from its rule.
    /// </summary>
    [ Test ]
    procedure TestTypeRuleOfAnArrayField;
    /// <summary>
    /// Proves a unit of the project that is called as one of the RTL is ( <c>Types</c> ) is not told to take a scope, while
    /// the RTL's units still are.
    /// </summary>
    [ Test ]
    procedure TestOwnUnitNeedsNoScope;
    /// <summary>Proves thousands of findings of two passes are merged in file order.</summary>
    [ Test ]
    procedure TestManyFindingsKeepTheFileOrder;
    /// <summary>
    /// Proves an alias keeps the I, P or E its target has ( the last part of <c>Other.IFoo</c>, the name before type
    /// arguments ), and P for <c>Pointer</c>: it was told to start with T, against the rules for those letters.  One whose
    /// target has another prefix, or whose own name only begins with the letter, is still reported.
    /// </summary>
    [ Test ]
    procedure TestAliasKeepsThePrefixOfItsTarget;
    /// <summary>Proves an alias of <c>Exception</c> needs the E also when the target is written with its unit or after
    /// <c>type</c>, where it was told to start with T.</summary>
    [ Test ]
    procedure TestAliasOfExceptionNeedsTheE;
    /// <summary>Proves a finally section is empty with nothing, a comment or a switch in it, but not with an include file, whose
    /// code is not read here.</summary>
    [ Test ]
    procedure TestIncludeFileFillsAFinally;
  end;

implementation

uses
  System.SysUtils, System.Classes;

/// <summary>The offending names one rule reports for a unit, in file order, joined with commas.</summary>
/// <param name="ALines">The unit's lines after <c>interface</c>.</param>
/// <param name="AOptions">Checks to run.</param>
/// <param name="ARule">Rule name.</param>
/// <returns>The names, such as <c>Count,Index</c>.</returns>
function NamesReported( const ALines: array of string; const AOptions: TStyleCheckOptions; const ARule: string ): string;
begin
  Result            := '';
  var sUnit         := 'unit Sample;'#13#10'interface'#13#10 + string.Join( #13#10, ALines );
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), AOptions ) do
    if Violation.Rule = ARule then
      Result        := Result + ',' + Violation.Actual;
  Result            := Copy( Result, 2, MaxInt );
end;

const
  CRLF              = #13#10;

function TTestCodeStyleCore.CountRule( const Source: string; const Options: TStyleCheckOptions;
  const Rule: string ): Integer;
begin
  Result            := 0;
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( Source ), Options ) do
    if Violation.Rule = Rule then
      Inc( Result );
end;

function TTestCodeStyleCore.AntiPatternOptions: TStyleCheckOptions;
begin
  Result            := TStyleCheckOptions.Defaults;
  Result.CheckAntiPatterns := True;
end;

function TTestCodeStyleCore.PrefixOptions: TStyleCheckOptions;
begin
  Result            := Default( TStyleCheckOptions );
  Result.CheckFields := True;
  Result.CheckVariablePrefixes := True;
  Result.UseTypePrefixRules := True;
  SetLength( Result.TypePrefixRules, 3 );
  Result.TypePrefixRules[ 0 ].TypePattern := 'String';
  Result.TypePrefixRules[ 0 ].Prefix := 's';
  Result.TypePrefixRules[ 0 ].Enabled := True;
  Result.TypePrefixRules[ 1 ].TypePattern := 'Integer';
  Result.TypePrefixRules[ 1 ].Prefix := 'i';
  Result.TypePrefixRules[ 1 ].Enabled := True;
  Result.TypePrefixRules[ 2 ].TypePattern := 'Boolean';
  Result.TypePrefixRules[ 2 ].Prefix := 'l';
  Result.TypePrefixRules[ 2 ].Enabled := True;
end;

procedure TTestCodeStyleCore.TestSequentialIfsAreNotDeepNesting;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run( A: Integer );' + CRLF +
    'begin' + CRLF +
    '  if A = 1 then Exit;' + CRLF +
    '  if A = 2 then Exit;' + CRLF +
    '  for var I := 1 to A do Beep;' + CRLF +
    '  while A > 9 do Dec( A );' + CRLF +
    '  if A = 3 then Exit;' + CRLF +
    '  if A = 4 then Exit;' + CRLF +
    '  if A = 5 then Exit;' + CRLF +
    '  if A = 6 then Exit else Beep;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountRule( sUnit, AntiPatternOptions, 'DeepNesting' ), 'statements in sequence are not nested' );
end;

procedure TTestCodeStyleCore.TestTrulyNestedIfsAreDeepNesting;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run( A: Integer );' + CRLF +
    'begin' + CRLF +
    '  if A > 1 then' + CRLF +
    '    for var I := 1 to A do' + CRLF +
    '    begin' + CRLF +
    '      while A > 2 do' + CRLF +
    '        if A > 3 then' + CRLF +
    '          if A > 4 then' + CRLF +
    '            Dec( A );' + CRLF +
    '    end;' + CRLF +
    '  if A = 0 then Exit;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 1, CountRule( sUnit, AntiPatternOptions, 'DeepNesting' ), 'only the fifth level is past a limit of 4' );
end;

procedure TTestCodeStyleCore.TestElseIfChainIsOneLevel;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run( A: Integer );' + CRLF +
    'begin' + CRLF +
    '  for var I := 1 to A do' + CRLF +
    '    if A = 1 then Beep' + CRLF +
    '    else if A = 2 then Beep' + CRLF +
    '    else if A = 3 then Beep' + CRLF +
    '    else if A = 4 then Beep' + CRLF +
    '    else if A = 5 then Beep' + CRLF +
    '    else Beep;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountRule( sUnit, AntiPatternOptions, 'DeepNesting' ), 'an else-if chain is two levels deep here' );
end;

procedure TTestCodeStyleCore.TestLongMethodAfterIfdefBeginsAndNestedRoutine;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure First;' + CRLF +
    '{$IFDEF A}' + CRLF + 'begin' + CRLF + '{$ELSE}' + CRLF + 'begin' + CRLF + '{$ENDIF}' + CRLF +
    '  Beep;' + CRLF +
    'end;' + CRLF +
    'procedure Outer;' + CRLF +
    '  procedure Inner;' + CRLF +
    '  begin' + CRLF +
    '  end;' + CRLF +
    'begin' + CRLF +
    '  Beep;' + CRLF +
    '  Beep;' + CRLF +
    '  Beep;' + CRLF +
    '  Beep;' + CRLF +
    '  Beep;' + CRLF +
    'end;' + CRLF + 'end.';

  var Options       := AntiPatternOptions;
  Options.MaxMethodLines := 5;
  var sFound        := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    if Violation.Rule = 'LongMethod' then
      sFound        := sFound + Violation.Actual + ';';
  Assert.AreEqual( 'Outer is 7 lines;', sFound, False, 'Outer is reported, under its own name' );

  // A program's main block has a label of its own.
  var sProgram      := 'program Sample;' + CRLF + 'procedure Run;' + CRLF + 'begin' + CRLF + 'end;' + CRLF +
    'begin' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + 'end.';
  sFound            := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.dpr', UTF8String( sProgram ), Options ) do
    if Violation.Rule = 'LongMethod' then
      sFound        := sFound + Violation.Actual + ';';
  Assert.AreEqual( 'main block is 7 lines;', sFound, False, 'the main block is named' );

  // Headings with no body of their own ( a class's methods, an external routine, a procedural
  // type ) do not lend their name to the main block.
  for var sDeclarations in [
    'type' + CRLF + '  TFoo = class' + CRLF + '    procedure A;' + CRLF + '    procedure B;' + CRLF + '  end;',
    'type' + CRLF + '  TProc = procedure( X: Integer );',
    'procedure Ext; external ''x.dll'';',
    'procedure Fwd; forward;' ] do
  begin
    sProgram        := 'program Sample;' + CRLF + sDeclarations + CRLF +
      'begin' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + '  Run;' + CRLF + 'end.';
    sFound          := '';
    for var Violation in CheckStyleSource( 'C:\p\Sample.dpr', UTF8String( sProgram ), Options ) do
      if Violation.Rule = 'LongMethod' then
        sFound      := sFound + Violation.Actual + ';';
    Assert.AreEqual( 'main block is 7 lines;', sFound, False, 'after: ' + sDeclarations );
  end;
end;

procedure TTestCodeStyleCore.TestSectionStartsWithNothingOpen;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'initialization' + CRLF +
    '{$IFDEF X}' + CRLF + '  case A of' + CRLF + '{$ELSE}' + CRLF + '  case A + 1 of' + CRLF + '{$ENDIF}' + CRLF +
    '    1: Beep;' + CRLF +
    '  end;' + CRLF +
    'finalization' + CRLF +
    '  if A then if B then Beep;' + CRLF +
    'end.';

  var Options       := AntiPatternOptions;
  Options.MaxNestingDepth := 2;
  Assert.AreEqual( 0, CountRule( sUnit, Options, 'DeepNesting' ), 'two ifs are two levels' );
end;

procedure TTestCodeStyleCore.TestViolationsAreInFileOrder;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    Count: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  with A do with B do Foo;' + CRLF +
    'end;' + CRLF +
    'type' + CRLF +
    '  TOther = class' + CRLF +
    '  private' + CRLF +
    '    Size: Integer;' + CRLF +
    '  end;' + CRLF +
    'end.';

  var Options       := AntiPatternOptions;
  var sOrder        := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    sOrder          := sOrder + IntToStr( Violation.Line ) + ' ' + Violation.Rule + ';';
  Assert.AreEqual( '6 FieldPrefix;11 NestedWith;16 FieldPrefix;', sOrder, False );
end;

procedure TTestCodeStyleCore.TestSequentialWithsAreNotNested;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  with A do Foo;' + CRLF +
    '  with B do Bar;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 0, CountRule( sUnit, AntiPatternOptions, 'NestedWith' ), 'withs in sequence are not nested' );
end;

procedure TTestCodeStyleCore.TestWithInsideWithIsNested;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  with A do' + CRLF +
    '  begin' + CRLF +
    '    Foo;' + CRLF +
    '    with B do Bar;' + CRLF +
    '  end;' + CRLF +
    '  with C do Baz;' + CRLF +
    'end;' + CRLF + 'end.';

  Assert.AreEqual( 1, CountRule( sUnit, AntiPatternOptions, 'NestedWith' ), 'only the with inside A''s block is nested' );
end;

procedure TTestCodeStyleCore.TestLongMethodIsReportedInUnitWithClass;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '    procedure Long;' + CRLF +
    '    procedure Short;' + CRLF +
    '  end;' + CRLF +
    '  TPoint2 = record X, Y: Integer; end;' + CRLF +
    'implementation' + CRLF +
    'procedure TThing.Long;' + CRLF +
    'begin' + CRLF +
    '  try' + CRLF +
    '    case X of' + CRLF +
    '      1: Beep;' + CRLF +
    '    end;' + CRLF +
    '  finally' + CRLF +
    '    Beep;' + CRLF +
    '  end;' + CRLF +
    'end;' + CRLF +
    'procedure TThing.Short;' + CRLF +
    'begin' + CRLF +
    '  Beep;' + CRLF +
    'end;' + CRLF + 'end.';

  var Options       := AntiPatternOptions;
  Options.MaxMethodLines := 5;
  var iFound        := 0;
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    if Violation.Rule = 'LongMethod' then
    begin
      Inc( iFound );
      Assert.AreEqual( 11, Violation.Line, 'reported at the body''s begin' );
      Assert.Contains( Violation.Actual, 'is 9 lines' );
      Assert.AreEqual( 'Method should have at most 5 lines', Violation.Expected, False, 'a method of exactly 5 is accepted' );
    end;
  Assert.AreEqual( 1, iFound, 'the long routine, and only it, is reported' );
end;

procedure TTestCodeStyleCore.TestPropertyIsNotAField;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    FCount: Integer;' + CRLF +
    '  protected' + CRLF +
    '    property Count: Integer read FCount;' + CRLF +
    '    property Size: Integer read FCount write FCount;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF + 'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckFields := True;
  Assert.AreEqual( 0, CountRule( sUnit, Options, 'FieldPrefix' ), 'a property is not a field' );
end;

procedure TTestCodeStyleCore.TestAttributeAndIndexedPropertyDoNotHideLaterFields;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    [Weak] FOwner: TObject;' + CRLF +
    '    function GetItem( Index: Integer ): string;' + CRLF +
    '  protected' + CRLF +
    '    property Items[ Index: Integer; const Name: string ]: string read GetItem; default;' + CRLF +
    '    Count: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF + 'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckFields := True;
  Assert.AreEqual( 1, CountRule( sUnit, Options, 'FieldPrefix' ), 'only Count lacks F' );
end;

procedure TTestCodeStyleCore.TestEnumerationDoesNotHideLaterDeclarations;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TKind = ( kOne, kTwo = High( Byte ) );' + CRLF +
    '  EOops = class( Exception );' + CRLF +
    '  Widget = class' + CRLF +
    '  private' + CRLF +
    '    Count: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF + 'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckFields := True;
  Options.CheckTypes := True;
  Assert.AreEqual( 1, CountRule( sUnit, Options, 'FieldPrefix' ), 'Count after the enumeration is checked' );
  var sNames        := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    if Violation.Rule = 'TypePrefix' then
      sNames        := sNames + Violation.Actual + ';';
  Assert.AreEqual( 'Widget;', sNames, False, 'Widget lacks T; EOops is an exception class' );
end;

procedure TTestCodeStyleCore.TestStringFieldAndVariableAreChecked;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    Caption: string;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'var' + CRLF +
    '  Title: string;' + CRLF +
    '  sName: string;' + CRLF +
    'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckFields := True;
  Assert.AreEqual( 1, CountRule( sUnit, Options, 'FieldPrefix' ), 'a string field without F is reported' );
  Assert.AreEqual( 1, CountRule( sUnit, PrefixOptions, 'VariablePrefix' ), 'the String=s rule reports Title only' );
end;

procedure TTestCodeStyleCore.TestLowercasePrefixIsCaseSensitive;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
    'var' + CRLF +
    '  Item: Integer;' + CRLF +
    '  LastName: Boolean;' + CRLF +
    '  iCount: Integer;' + CRLF +
    '  lDone: Boolean;' + CRLF +
    'end.';

  Assert.AreEqual( 2, CountRule( sUnit, PrefixOptions, 'VariablePrefix' ), 'Item and LastName lack the lowercase prefix' );
end;

procedure TTestCodeStyleCore.TestDirectiveWordFieldNamesAreChecked;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  strict private' + CRLF +
    '    Name: Integer;' + CRLF +
    '    Index: Integer;' + CRLF +
    '    FOk: Integer;' + CRLF +
    '  protected' + CRLF +
    '    procedure Refresh;' + CRLF +
    '    Default: Integer;' + CRLF +
    '    procedure Read; virtual;' + CRLF +
    '    Count: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF + 'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckFields := True;
  Assert.AreEqual( 4, CountRule( sUnit, Options, 'FieldPrefix' ), 'Name, Index, Default and Count lack F' );
end;

procedure TTestCodeStyleCore.TestEachParameterListIsCountedOnItsOwn;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'procedure P1( A: Integer; B: Integer; C: Integer; D: Integer );' + CRLF +
    'procedure P2( A: Integer; B: Integer; C: Integer; D: Integer );' + CRLF +
    'function P3( A, B: Integer; C: string; D: Boolean; E: Integer; F: Integer; G: Integer ): Integer;' + CRLF +
    'type' + CRLF + '  TFoo = class' + CRLF +
    '    procedure M( out A: Integer; const [ Ref ] B: Integer; var C, D, E, F: Integer );' + CRLF +
    '  end;' + CRLF +
    '  TProc = procedure( A, B, C, D, E, F, G: Integer ) of object;' + CRLF +
    'implementation' + CRLF +
    'function P3( A, B: Integer; C: string; D: Boolean; E: Integer; F: Integer; G: Integer ): Integer;' + CRLF +
    'begin Result := 0; end;' + CRLF +
    'procedure TFoo.M( out A: Integer; const [ Ref ] B: Integer; var C, D, E, F, G: Integer );' + CRLF +
    'begin end;' + CRLF +
    'end.';

  var Options       := AntiPatternOptions;
  Options.MaxParameters := 6;
  var sFound        := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    if Violation.Rule = 'LongParamList' then
      sFound        := sFound + IntToStr( Violation.Line ) + ':' + Violation.Actual + ';';
  Assert.AreEqual( '5:7 parameters;', sFound,
    'only P3''s declaration, on line 5: M has six ( out and [ Ref ] are not names ), a procedural type, the repeated ' +
    'P3 heading and the method body are not counted' );
end;

procedure TTestCodeStyleCore.TestAnonymousMethodKeepsTheRoutine;
begin
  var Options       := AntiPatternOptions;
  Options.MaxMethodLines := 5;
  Options.MaxNestingDepth := 2;
  for var sAnonymous in [ 'procedure begin Beep; end', 'procedure var X: Integer; begin Beep; end',
    'function: Integer begin Result := 1; end', 'procedure( A: Integer ) begin Beep; end' ] do
  begin
    var sUnit       := 'unit Sample;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF +
      'procedure TFoo.Big;' + CRLF + 'begin' + CRLF +
      '  if A then' + CRLF + '    if B then' + CRLF + '    begin' + CRLF +
      '      Queue( ' + sAnonymous + ' );' + CRLF +
      '      if C then' + CRLF + '        Beep;' + CRLF +
      '    end;' + CRLF + 'end;' + CRLF + 'end.';
    var sLong       := '';
    for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
      if Violation.Rule = 'LongMethod' then
        sLong       := sLong + Violation.Actual + '|';
    Assert.IsTrue( Pos( 'TFoo.Big', sLong ) > 0, sAnonymous + ': the long routine is reported by name, not "' + sLong + '"' );
    Assert.AreEqual( 1, CountRule( sUnit, Options, 'DeepNesting' ), sAnonymous + ': the third if is too deep' );
  end;
end;

procedure TTestCodeStyleCore.TestParameterListsOfHeadingsOnly;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'function Foo<T: class>( A, B, C, D, E, F, G: Integer ): Integer;' + CRLF +
    'type' + CRLF + '  TRec = record' + CRLF +
    '    class operator Add( A, B, C, D, E, F, G: TRec ): TRec;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure Run;' + CRLF +
    'begin' + CRLF +
    '  TThread.Queue( nil, procedure begin Log( A, B, C, D, E, F, G ); end );' + CRLF +
    'end;' + CRLF +
    'end.';

  var Options       := AntiPatternOptions;
  Options.MaxParameters := 6;
  var sFound        := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    if Violation.Rule = 'LongParamList' then
      sFound        := sFound + IntToStr( Violation.Line ) + ':' + Violation.Actual + ';';
  Assert.AreEqual( '3:7 parameters;6:7 parameters;', sFound,
    'Foo ( line 3 ) and the operator ( line 6 ) have seven; the call inside the anonymous method is not a heading' );
end;

procedure TTestCodeStyleCore.TestScopedUnitNamesAreNotReported;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'uses' + CRLF + '  System.SysUtils, Vcl.Forms, System.Generics.Collections, Web.HTTPApp;' + CRLF +
    'implementation' + CRLF +
    'uses' + CRLF + '  Winapi.Windows {$IFDEF X}, Data.DB{$ENDIF};' + CRLF +
    'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckUnitScopeNames := True;
  Assert.AreEqual( 0, CountRule( sUnit, Options, 'UnitScopePrefix' ), 'scoped names are already right' );
end;

procedure TTestCodeStyleCore.TestUnscopedUnitNamesAreReported;
begin
  var sUnit         := 'unit Sample;' + CRLF + 'interface' + CRLF +
    'uses' + CRLF + '  SysUtils, Generics.Collections, HTTPApp, Registry, Samples, OmniXML, MyOwnUnit in ''MyOwnUnit.pas'', Forms;' + CRLF +
    'implementation' + CRLF + 'end.';

  var Options       := Default( TStyleCheckOptions );
  Options.CheckUnitScopeNames := True;
  var sExpected     := '';
  for var Violation in CheckStyleSource( 'C:\p\Sample.pas', UTF8String( sUnit ), Options ) do
    if Violation.Rule = 'UnitScopePrefix' then
    begin
      sExpected     := sExpected + Violation.Actual + '=' + Violation.Expected + ';';
      // The list's category filter compares this value ( review 2026-12-10, parser Low #7 ).
      Assert.AreEqual( 'NamingConvention', Violation.Category, 'the category the filter matches' );
    end;
  Assert.AreEqual( 'SysUtils=System.SysUtils;Generics.Collections=System.Generics.Collections;' +
    'HTTPApp=Web.HTTPApp;Registry=System.Win.Registry;Forms=Vcl.Forms;', sExpected, False );
end;

procedure TTestCodeStyleCore.TestTypePatternConflictsNeedTheShorterFirst;
begin
  Assert.AreEqual( 'TList -> TListView', string.Join( ';', TypePatternConflicts( [ 'TList', 'TObject', 'TListView' ] ) ) );
  Assert.AreEqual( '', string.Join( ';', TypePatternConflicts( [ 'TListView', 'TList' ] ) ), 'longer first is harmless' );
  Assert.AreEqual( 'tlist -> TListView', string.Join( ';', TypePatternConflicts( [ 'tlist', 'TListView' ] ) ), 'any case' );
  Assert.AreEqual( '', string.Join( ';', TypePatternConflicts( [ 'TList', 'TLIST' ] ) ), 'same length is no conflict' );
end;

procedure TTestCodeStyleCore.TestParameterRuleReportsNamesOnly;
begin
  var Options       := Default( TStyleCheckOptions );
  Options.CheckParameters := True;
  Assert.AreEqual( 'Sender,Count,Extra,Low,High', NamesReported( [
        'type', '  TFoo = class', '    procedure KeyDown( Sender: TObject; var AKey: Word; AShift: TShiftState );',
        '    procedure Add( const AItem: TItem = cNone; Count, Extra: Integer = cMax );', '  end;',
        'procedure Run( Low: Integer; const AValues: array of Integer );', 'implementation',
        'procedure TFoo.KeyDown( Sender: TObject; var AKey: Word; AShift: TShiftState );', 'begin', 'end;',
        'procedure Run( Low: Integer; const AValues: array of Integer );', 'begin', 'end;',
        'function Local( [ ref ] const High: Integer; out AResult: Integer ): Boolean;', 'begin', 'end;', 'end.' ],
      Options, 'ParameterPrefix' ), False );
end;

procedure TTestCodeStyleCore.TestVarParameterIsNoVariable;
begin
  Assert.AreEqual( 'Total', NamesReported( [ 'procedure Count( var Number: Integer );', 'implementation',
        'procedure Count( var Number: Integer );', 'var', '  Total: Integer;', 'begin', 'end;', 'end.' ],
      PrefixOptions, 'VariablePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestExceptionClassIsKnownByItsAncestor;
const
  Source            : array[ 0..6 ] of string = ( 'type', '  TMyError = class( Exception );',
    '  MyFault = class sealed( System.SysUtils.Exception ) end;', '  Trouble = class( { base } EDatabaseError ) end;',
    '  EGood = class( Exception );', '  Widget = class( TObject ) end;', 'implementation end.' );
begin
  Assert.AreEqual( 'TMyError,MyFault,Trouble', NamesReported( Source, TStyleCheckOptions.Defaults, 'ExceptionPrefix' ), False );
  Assert.AreEqual( 'Widget', NamesReported( Source, TStyleCheckOptions.Defaults, 'TypePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestEnumerationsSetsAndGenericsNeedT;
begin
  Assert.AreEqual( 'Colour,Colours,Bag,Last', NamesReported( [ 'type', '  Colour = ( Red, Green );', '  Colours = set of TShade;',
        '  TShade = ( Dark );', '  Bag<T: class, constructor> = class', '    const Mask = ( 1 + 2 );',
        '    procedure Put<K>( AKey: K );', '  end;', '  TBag<T> = class end;', '  Last = record end;', 'implementation end.' ],
      TStyleCheckOptions.Defaults, 'TypePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestTypesEndAtInitializationAndFinalization;
begin
  for var sSection in TArray<string>.Create( 'initialization', 'finalization' ) do
    Assert.AreEqual( 'Widget', NamesReported( [ 'implementation', 'type', '  Widget = class end;', sSection, '  if Foo = Bar then',
          '    Beep;', 'end.' ], TStyleCheckOptions.Defaults, 'TypePrefix' ), False, sSection );
end;

procedure TTestCodeStyleCore.TestTypePrefixRulesSurviveStoring;
var
  Rules             : TArray<TTypePrefixRule>;
  sError            : string;
begin
  Assert.IsTrue( ParseTypePrefixRules( [ 'String=s', '', '# TList = l' ], Rules, sError ), sError );
  Rules             := TypePrefixRulesFromText( TypePrefixRulesToText( Rules ) );
  Assert.AreEqual<Integer>( 2, Length( Rules ) );
  Assert.AreEqual( 'String|s|1;TList|l|0', TypePrefixRulesToText( Rules ) );
  Assert.IsFalse( Rules[ 1 ].Enabled, 'the rule after # is off' );

  Assert.AreNotEqual( '', TypePrefixRulesToText( nil ), 'an empty text means the defaults' );
  Assert.AreEqual<Integer>( 0, Length( TypePrefixRulesFromText( TypePrefixRulesToText( nil ) ) ) );
end;

procedure TTestCodeStyleCore.TestBadRuleLineIsRefused;
var
  Rules             : TArray<TTypePrefixRule>;
  sError            : string;
begin
  for var sBad in [ 'Integer', 'Integer=', '=i', 'Array;Of=a', 'Integer=i|j' ] do
  begin
    Assert.IsFalse( ParseTypePrefixRules( [ 'String=s', sBad ], Rules, sError ), sBad );
    Assert.Contains( sError, 'Line 2, "' + sBad + '"' );
    Assert.AreEqual<Integer>( 0, Length( Rules ), 'no half-read list: ' + sBad );
  end;
end;

procedure TTestCodeStyleCore.TestBracketsAfterANameDoNotEndTheVariableChecks;
begin
  for var sFirst in [ 'var X: Integer = ( cMax );', 'var T: array[ 0..1 ] of Integer = ( cA, cB );', 'var E: ( eOne, eTwo );',
      'type TFoo = class private FKind: ( eOne, eTwo ); end;', 'procedure Run; begin var iSum := ( A + B ); end;' ] do
    Assert.EndsWith( 'Total', NamesReported( [ 'implementation', sFirst, 'procedure Local;', 'var', '  Total: Integer;', 'end.' ],
        PrefixOptions, 'VariablePrefix' ),
      False, sFirst );
end;

procedure TTestCodeStyleCore.TestTypesAfterAnInterfaceOrARecordAreChecked;
begin
  Assert.AreEqual( 'Widget,Gadget', NamesReported( [ 'type', '  IRun = interface', '    procedure Go;', '  end;', '  Widget = class end;',
        '  TRec = record', '    procedure Go;', '  end;', '  Gadget = class end;', 'implementation end.' ],
      TStyleCheckOptions.Defaults, 'TypePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestLocalsOfAClassMethodAreChecked;
begin
  Assert.AreEqual( 'Total', NamesReported( [ 'implementation', 'class procedure TFoo.Bar;', 'var', '  Total: Integer;', 'begin', 'end;',
        'end.' ], PrefixOptions, 'VariablePrefix' ), False, 'class method' );
  Assert.AreEqual( 'Total', NamesReported( [ 'type', '  TFoo = class;', 'var', '  Total: Integer;', 'implementation end.' ], PrefixOptions,
      'VariablePrefix' ), False, 'forward class' );
end;

procedure TTestCodeStyleCore.TestEveryNameOfAListIsChecked;
begin
  Assert.AreEqual( 'First,Second,Third', NamesReported( [ 'implementation', 'procedure Run;', 'var', '  First, Second,', '  Third: Integer;',
        'begin', 'end;', 'end.' ], PrefixOptions, 'VariablePrefix' ), False, 'variables' );
  Assert.AreEqual( 'Alpha,Beta', NamesReported( [ 'type', '  TFoo = class', '  private', '    FMap: TDictionary<Key, Value>;',
        '    Alpha, Beta: TObject;', '  end;', 'implementation end.' ], PrefixOptions, 'FieldPrefix' ), False, 'fields' );
end;

procedure TTestCodeStyleCore.TestPrivateHoldsPastClassVarAndANestedRecord;
begin
  Assert.AreEqual( 'Shared,Plain,Later', NamesReported( [ 'type', '  TFoo = class', '  private', '    class var Shared: TObject;',
        '    Plain: TObject;', '    FPos: record', '      Where: TObject;', '    end;', '    Later: TObject;', '  end;',
        'implementation end.' ], PrefixOptions, 'FieldPrefix' ), False );
end;

procedure TTestCodeStyleCore.TestResultRowsAreFilteredSortedAndFound;
  function MakeViolation( const AUnit: string; ALine: Integer; const ACategory, ARule, ASeverity: string ): TStyleViolation;
  begin
    Result          := Default( TStyleViolation );
    Result.UnitName := AUnit;
    Result.FileName := 'C:\p\' + AUnit + '.pas';
    Result.Line     := ALine;
    Result.Category := ACategory;
    Result.Rule     := ARule;
    Result.Severity := ASeverity;
    Result.Expected := 'T...';
    Result.Actual   := 'Widget';
  end;

  function Text( const ARows: TArray<Integer> ): string;
  begin
    Result          := '';
    for var iRow in ARows do
      Result        := Result + IntToStr( iRow );
  end;

begin
  var Found: TArray<TStyleViolation> := [ MakeViolation( 'Main', 100, 'NamingConvention', 'TypePrefix', 'Warning' ),
    MakeViolation( 'Alpha', 9, 'AntiPattern', 'NestedWith', 'Warning' ), MakeViolation( 'main2', 20, 'NamingConvention', 'FieldPrefix', 'Info' ),
    MakeViolation( 'Main', 9, 'NamingConvention', 'TypePrefix', 'Info' ) ];

  var sCells        := '';
  for var I := 0 to cViolationColumnCount - 1 do
    sCells          := sCells + ViolationCell( Found[ 0 ], I ) + '|';
  Assert.AreEqual( 'Main|NamingConvention|TypePrefix|100|T...|Widget|Warning|C:\p\Main.pas|', sCells, False );
  Assert.WillRaise(
    procedure
    begin
      ViolationCell( Found[ 0 ], cViolationColumnCount );
    end, EArgumentOutOfRangeException );

  var Rows          := FilterViolations( Found, cAllViolations, cAllViolations, cAllViolations );
  Assert.AreEqual( '0123', Text( Rows ), 'no filter' );
  Assert.AreEqual( '1', Text( FilterViolations( Found, 'AntiPattern', cAllViolations, cAllViolations ) ), 'category' );
  Assert.AreEqual( '03', Text( FilterViolations( Found, cAllViolations, 'TypePrefix', cAllViolations ) ), 'rule' );
  Assert.AreEqual( '23', Text( FilterViolations( Found, cAllViolations, cAllViolations, 'Info' ) ), 'severity' );
  Assert.AreEqual( '3', Text( FilterViolations( Found, 'NamingConvention', 'TypePrefix', 'Info' ) ), 'all three' );

  SortViolations( Found, Rows, 3, True );
  Assert.AreEqual( '1320', Text( Rows ), 'line, as a number' );
  SortViolations( Found, Rows, 3, False );
  Assert.AreEqual( '0213', Text( Rows ), 'line, down; equal rows as found' );
  SortViolations( Found, Rows, 0, True );
  Assert.AreEqual( '1032', Text( Rows ), 'unit' );
  Assert.AreEqual( 1, FindViolationRow( Found, Rows, 'MA', 0, False ) );
  Assert.AreEqual( 0, FindViolationRow( Found, Rows, 'a', 2, True ), 'round to the top' );
  Assert.AreEqual( -1, FindViolationRow( Found, Rows, 'a', 2, False ) );
end;

/// <summary>Code whose comparison reads as a type declaration while the type section is taken to be open still.</summary>
/// <param name="ABefore">The lines in front of it.</param>
/// <returns>All the lines.</returns>
function WithCode( const ABefore: TArray<string> ): TArray<string>;
begin
  Result            := ABefore + [ 'procedure Run;', 'begin', '  if Foo = Bar then Exit;', 'end;', 'end.' ];
end;

procedure TTestCodeStyleCore.TestConstantsInATypeAreNoTypes;
begin
  Assert.AreEqual( '', NamesReported( WithCode( [ 'type', '  TColours = record', '  const', '    Alpha = Beta;', '    Gamma = Alpha;', '  var',
        '    A: Integer;', '  end;', '  TFoo = class', '  private const', '    Delta = Beta;', '  end;', 'implementation' ] ),
      TStyleCheckOptions.Defaults, 'TypePrefix' ), False, 'types' );
  Assert.AreEqual( 'Later', NamesReported( WithCode( [ 'type', '  TFoo = class', '  private', '    const Alpha: string = ''x'';', '    var Later: TObject;',
        '  end;', 'implementation' ] ), PrefixOptions, 'FieldPrefix' ), False, 'fields' );
  Assert.AreEqual( 'Later', NamesReported( WithCode( [ 'type', '  TFoo = class', '  private', '    type TSetProc = procedure( const Value: TBar ) of object;',
        '    var Later: TObject;', '  end;', 'implementation' ] ), PrefixOptions, 'FieldPrefix' ), False, 'parameters' );
end;

procedure TTestCodeStyleCore.TestATypeEndsWithoutASemicolonBeforeItsEnd;
begin
  Assert.AreEqual( 'Wrong', NamesReported( WithCode( [ 'type', '  TPair = record A: Integer end;', '  Wrong = class end;', 'const', '  Alpha = Beta;',
        'implementation' ] ), TStyleCheckOptions.Defaults, 'TypePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestTwoHeadingsOfOneTypeHaveOneEnd;
begin
  var Implemented: TArray<string> := [ 'implementation' ];
  var Headings: TArray<string> := [ 'type', '{$IFDEF Q}', '  TFoo = class( TOne )', '{$ELSE}', '  TFoo = class( TTwo )', '{$ENDIF}', '    A: Integer;',
    '  end;' ];
  Assert.AreEqual( '', NamesReported( WithCode( Headings + [ 'const', '  Alpha = Beta;', 'implementation' ] ), TStyleCheckOptions.Defaults, 'TypePrefix' ),
    False, 'interface' );
  Assert.AreEqual( '', NamesReported( WithCode( Implemented + Headings + [ 'const', '  Alpha = Beta;' ] ), TStyleCheckOptions.Defaults, 'TypePrefix' ),
    False, 'implementation' );
end;

procedure TTestCodeStyleCore.TestReferenceToAFunctionEndsNoSection;
begin
  var Lines         := WithCode( [ 'type', '  TMaker = reference to function( const A: Integer ): TObject;', '  Wrong = class( TInterfacedObject, IUnknown )',
        '  private', '    Plain: TObject;', '    function IUnknown._Release = Letting;', '  end;', 'implementation', 'var',
        '  Maker: reference to function: Integer;', '  Later: Integer;' ] );
  Assert.AreEqual( 'Wrong', NamesReported( Lines, TStyleCheckOptions.Defaults, 'TypePrefix' ), False, 'types' );
  Assert.AreEqual( 'Plain', NamesReported( Lines, PrefixOptions, 'FieldPrefix' ), False, 'fields' );
  Assert.AreEqual( 'Later', NamesReported( Lines, PrefixOptions, 'VariablePrefix' ), False, 'variables' );
end;

procedure TTestCodeStyleCore.TestLookingPastANameTakesNoKeyword;
begin
  for var sHeading in TArray<string>.Create( 'class abstract // c', 'class sealed { c }', 'class abstract', 'class helper for TBar // c' ) do
    Assert.AreEqual( 'Bad', NamesReported( WithCode( [ 'type', '  TFoo = ' + sHeading, '  private', '    Bad: TObject;', '  end;',
          'implementation' ] ), PrefixOptions, 'FieldPrefix' ), False, sHeading );
  Assert.AreEqual( '', NamesReported( WithCode( [ 'type', '  TFoo = record helper for TBar // c', '  const', '    Max = Other;',
        '    cRun: procedure( A: Integer ) = nil;', '    Least = Other;', '  end;', 'implementation' ] ),
      TStyleCheckOptions.Defaults, 'TypePrefix' ), False, 'constants' );
  for var sCut in TArray<string>.Create( 'Foo', 'Foo =', 'Foo = packed', 'Foo = class', 'Foo:', 'Foo { c }', 'Foo,' ) do
  begin
    NamesReported( [ 'type', sCut ], TStyleCheckOptions.Defaults, 'TypePrefix' );
    NamesReported( [ 'implementation', 'var', sCut, ' array of' ], PrefixOptions, 'VariablePrefix' );
    NamesReported( [ 'type', 'TFoo = class', 'private', sCut ], PrefixOptions, 'FieldPrefix' );
  end;
end;

procedure TTestCodeStyleCore.TestHeadingsOfTwoKindsAndNestedEnumerations;
begin
  Assert.AreEqual( 'Bad', NamesReported( WithCode( [ 'type', '{$IFDEF A}', '  TFoo = record', '{$ELSE}', '  TFoo = class', '{$ENDIF}', '  private',
        '    Bad: TObject;', '  end;', 'implementation' ] ), PrefixOptions, 'FieldPrefix' ), False, 'whole headings' );
  var Lines         := WithCode( [ 'type', '  TFoo = {$IFDEF A} class {$ELSE} record {$ENDIF}', '  private', '    Bad: TObject;', '  end;', 'var',
        '  Later: Integer;', 'implementation' ] );
  Assert.AreEqual( 'Bad', NamesReported( Lines, PrefixOptions, 'FieldPrefix' ), False, 'keywords' );
  Assert.AreEqual( 'Later', NamesReported( Lines, PrefixOptions, 'VariablePrefix' ), False, 'after its end' );
  Assert.AreEqual( 'Kind', NamesReported( WithCode( [ 'type', '  TFoo = class', '    type Kind = ( kOne );', '  end;', 'implementation' ] ),
      TStyleCheckOptions.Defaults, 'TypePrefix' ), False, 'enumeration' );
end;

procedure TTestCodeStyleCore.TestParametersAndLabelsAreNoVariables;
begin
  Assert.AreEqual( 'Later', NamesReported( [ 'implementation', 'var', '  OnGo: procedure( const Name: Integer; const Other: Integer );',
        '  Later: Integer;', 'procedure Run;', 'begin', '  var iOne: Integer := 1;', '  case iOne of', '    cOne, cTwo: Integer( P^ ) := 1;',
        '  end;', 'end;', 'end.' ], PrefixOptions, 'VariablePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestACommentAfterANameHidesNothing;
begin
  Assert.AreEqual( 'Alpha,Beta,Gamma,Delta', NamesReported( WithCode( [ 'type', '  TFoo = class', '  private', '    Alpha { x }, Beta: TObject;',
        '    Gamma {$IFDEF Q}, Delta {$ENDIF}: TObject;', '  end;', 'implementation' ] ), PrefixOptions, 'FieldPrefix' ), False, 'fields' );
  Assert.AreEqual( 'First,Last', NamesReported( [ 'implementation', 'procedure Run;', 'var', '  First { x }: Integer;',
        '  Rows: array of record Inner: Integer; end;', '  Last: Integer;', 'begin', 'end;', 'end.' ], PrefixOptions, 'VariablePrefix' ), False,
    'variables' );
end;

procedure TTestCodeStyleCore.TestFieldsWithoutATypeNameNeedTheF;
begin
  Assert.AreEqual( 'Items,Table,State,Raw,OnDone,Handle', NamesReported( WithCode( [ 'type', '  TFoo = class', '  private', '    Items: array of TObject;',
        '    Table: array[ 0..3 ] of TObject;', '    State: set of TOpt;', '    Raw: ^Byte;',
        '    OnDone: procedure( Sender: TObject; Count: Integer ) of object;', '    Handle: function: Integer;',
        '    FItems: array of TObject;', '    FOnDone: procedure( Sender: TObject; Count: Integer ) of object;', '    procedure Run( Count: Integer );',
        '    property List: TObject read FList;', '  public', '    Open: array of TObject;', '  end;', 'implementation' ] ),
      TStyleCheckOptions.Defaults, 'FieldPrefix' ), False );
end;

procedure TTestCodeStyleCore.TestTypeRuleOfAnArrayField;
begin
  var Options       := PrefixOptions;
  var Rule: TTypePrefixRule;
  Rule.TypePattern  := 'array of String';
  Rule.Prefix       := 'sa';
  Rule.Enabled      := True;
  Options.TypePrefixRules := Options.TypePrefixRules + [ Rule ];
  var Lines         := WithCode( [ 'type', '  TFoo = class', '  private', '    saNames: array of string;', '    Names: array of string;',
        '    sTitle: { shown } string;', '    Title: { shown } string;', '  end;', 'implementation' ] );
  Assert.AreEqual( 'Names,Title', NamesReported( Lines, Options, 'FieldTypePrefix' ), False );
  Assert.AreEqual( '', NamesReported( Lines, Options, 'FieldPrefix' ), False, 'the type rule replaces the F rule' );
end;

procedure TTestCodeStyleCore.TestOwnUnitNeedsNoScope;
begin
  var Options       := Default( TStyleCheckOptions );
  Options.CheckUnitScopeNames := True;
  var Lines: TArray<string> := [ 'uses', '  Types, Messages, SysUtils;', 'implementation', 'end.' ];
  Assert.AreEqual( 'Types,Messages,SysUtils', NamesReported( Lines, Options, 'UnitScopePrefix' ), False, 'control' );
  Options.ProjectUnits := [ 'Main', 'types', 'Messages' ];
  Assert.AreEqual( 'SysUtils', NamesReported( Lines, Options, 'UnitScopePrefix' ), False );
end;

procedure TTestCodeStyleCore.TestManyFindingsKeepTheFileOrder;
const
  COUNT             = 3000;
begin
  var oLines        := TStringList.Create;
  try
    oLines.Add( 'unit Sample; interface type TFoo = class private' );
    for var i := 1 to COUNT do
      oLines.Add( Format( 'procedure Run%0:d( Value%0:d: Integer ); private Item%0:d: TObject;', [ i ] ) );
    oLines.Add( 'end; implementation end.' );
    var Options     := PrefixOptions;
    Options.CheckParameters := True;
    var Found       := CheckStyleSource( 'C:\p\Sample.pas', UTF8String( oLines.Text ), Options );
    Assert.AreEqual<Integer>( 2 * COUNT, Length( Found ) );
    for var i := 1 to High( Found ) do
      Assert.IsTrue( ( Found[ i - 1 ].Line < Found[ i ].Line ) or
        ( ( Found[ i - 1 ].Line = Found[ i ].Line ) and ( Found[ i - 1 ].Column < Found[ i ].Column ) ), 'row ' + i.ToString );
  finally
    oLines.Free;
  end;
end;

procedure TTestCodeStyleCore.TestAliasKeepsThePrefixOfItsTarget;
begin
  var Lines: TArray<string> := [ 'type', '  IFoo = Other.IFoo;', '  PFoo = PInteger;', '  EFoo = Other.EFoo;', '  EData = EDatabaseError;',
    '  IBag = IList<TFoo>;', '  PNew = type PInteger;', '  IInner = Other.TBag<TArray<Integer>>.IInner;', '  PAny = Pointer;', '  PInfo = PExceptionRecord;',
    '  IHandler = { the old name } Other.{ moved } IExceptionHandler;', '  TFoo = Other.TFoo;',
    '  IWrong = TFoo;', '  PWrong = IFoo;', '  EWrong = Integer;', '  Item = IFoo;', '  Panel = PInteger;', '  Wrong = Other.TFoo;', '  IUnit = ITools.TFoo;',
    '  IAny = Pointer;', 'implementation end.' ];
  Assert.AreEqual( 'IWrong,PWrong,EWrong,Item,Panel,Wrong,IUnit,IAny', NamesReported( Lines, TStyleCheckOptions.Defaults, 'TypePrefix' ), False );
  Assert.AreEqual( '', NamesReported( Lines, TStyleCheckOptions.Defaults, 'ExceptionPrefix' ), False );
end;

procedure TTestCodeStyleCore.TestAliasOfExceptionNeedsTheE;
begin
  var Lines: TArray<string> := [ 'type', '  EOne = Exception;', '  ETwo = System.SysUtils.Exception;', '  EThree = type Exception;', '  One = Exception;',
    '  Two = System.SysUtils.Exception;', '  Three = type Exception;', 'implementation end.' ];
  Assert.AreEqual( 'One,Two,Three', NamesReported( Lines, TStyleCheckOptions.Defaults, 'ExceptionPrefix' ), False );
  Assert.AreEqual( '', NamesReported( Lines, TStyleCheckOptions.Defaults, 'TypePrefix' ), False );
  // A target with the word in its name is no exception for that
  Lines             := [ 'type', '  TOne = Vcl.Forms.TExceptionEvent;', '  TTwo = TExceptionEvent;', '  TThree = type TArithmeticException;',
    '  TExceptionRecord = Winapi.Windows.TExceptionRecord;', 'implementation end.' ];
  Assert.AreEqual( '', NamesReported( Lines, TStyleCheckOptions.Defaults, 'ExceptionPrefix' ), False, 'not an exception' );
  Assert.AreEqual( '', NamesReported( Lines, TStyleCheckOptions.Defaults, 'TypePrefix' ), False, 'and rightly named' );
end;

procedure TTestCodeStyleCore.TestIncludeFileFillsAFinally;

  function Reported( const AContent: string ): Integer;
  begin
    Result          := CountRule( 'unit Sample; interface implementation' + CRLF + 'procedure Run; begin' + CRLF + 'try Beep; finally ' +
      AContent + ' end;' + CRLF + 'end;' + CRLF + 'end.', AntiPatternOptions, 'EmptyFinally' );
  end;

begin
  for var sEmpty in TArray<string>.Create( '', '{ later }', '{$R+}', '{$I+}', '{$IFDEF A} {$ENDIF}' ) do
    Assert.AreEqual( 1, Reported( sEmpty ), sEmpty );
  for var sFilled in TArray<string>.Create( 'X.Free;', '{$I Cleanup.inc}', '{$INCLUDE ''Clean up.inc''}', '(*$I Cleanup.inc*)' ) do
    Assert.AreEqual( 0, Reported( sFilled ), sFilled );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestCodeStyleCore );

end.
