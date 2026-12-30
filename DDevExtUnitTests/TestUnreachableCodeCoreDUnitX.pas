{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>UnreachableCodeCore</c>, the scanner behind the Unreachable Code Detector.
/// A false report invites the user to delete live code, so most cases are reachable code that must
/// NOT be reported; the rest prove genuinely unreachable code is still found where the scanner
/// used to lose its place.
/// </summary>
unit TestUnreachableCodeCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture for the Unreachable Code Detector's scanner.</summary>
  [ TestFixture ]
  TTestUnreachableCodeCore = class
  public
    /// <summary>Proves a terminator in an else branch (<c>if A then X else Exit;</c>) does not make the next statement unreachable.</summary>
    [ Test ]
    procedure TestElseBranchTerminatorIsConditional;
    /// <summary>Proves <c>on E: EAbort do Exit;</c> does not make the next exception handler unreachable.</summary>
    [ Test ]
    procedure TestOnHandlerTerminatorIsConditional;
    /// <summary>
    /// Proves a terminating case branch does not make the next label unreachable when that label is
    /// a list (<c>B, C:</c>), a range (<c>'a'..'z':</c>) or a qualified name (<c>TKind.B:</c>).
    /// </summary>
    [ Test ]
    procedure TestCaseLabelListsRangesAndQualifiedNames;
    /// <summary>
    /// Proves a terminator just before <c>{$ENDIF}</c> or <c>{$ELSE}</c> does not report the code
    /// after the directive: it is reachable in the configurations that leave the terminator out.
    /// </summary>
    [ Test ]
    procedure TestTerminatorBeforeConditionalDirective;
    /// <summary>Proves method calls named like terminators (<c>Printer.Abort</c>, <c>LoopState.Break</c>) are not terminators.</summary>
    [ Test ]
    procedure TestQualifiedCallsAreNotTerminators;
    /// <summary>
    /// Proves the compiler's predefined symbols are honoured: on Win64 a
    /// <c>{$IFNDEF MSWINDOWS}</c> block is inactive, so its raise does not report the Windows code after it.
    /// </summary>
    [ Test ]
    procedure TestPredefinedPlatformSymbols;
    /// <summary>
    /// Proves the quote-character literal <c>''''</c> is not taken for a multi-line string opener:
    /// the scanner used to skip everything up to the next <c>'''</c> and miss the real finding.
    /// </summary>
    [ Test ]
    procedure TestQuoteLiteralIsNotMultilineString;
    /// <summary>Proves a real Delphi 12 multi-line string is still skipped, so text inside it is not scanned as code.</summary>
    [ Test ]
    procedure TestMultilineStringIsSkipped;
    /// <summary>
    /// Proves <c>{$IFEND}</c> inside an inactive block closes its <c>{$IF}</c>: it used to count as
    /// a new nested IF, so the block never closed and the rest of the unit was skipped.
    /// </summary>
    [ Test ]
    procedure TestIfendInsideInactiveBlock;
    /// <summary>Proves an inactive <c>{$ELSEIF}</c> branch is skipped instead of being scanned as if it were <c>{$ELSE}</c>.</summary>
    [ Test ]
    procedure TestInactiveElseIfBranchIsSkipped;
    /// <summary>
    /// Proves the scan starts at the real <c>implementation</c> keyword, not at the word in a
    /// comment, where an apostrophe in the prose used to open a string that ran to the end of the file.
    /// </summary>
    [ Test ]
    procedure TestImplementationWordInCommentIsIgnored;
    /// <summary>Proves a line comment after <c>then</c> (<c>then // bail out</c>, the Exit on the next line) does not hide the condition.</summary>
    [ Test ]
    procedure TestLineCommentAfterThen;
    /// <summary>Proves an unqualified <c>Abort;</c> / <c>Halt;</c> is not a terminator when the unit declares its own routine or method of that name.</summary>
    [ Test ]
    procedure TestOwnRoutineNamedLikeTerminator;
    /// <summary>
    /// Proves a directive between the terminator and the code before it ends the backward walk as
    /// conditional: the text behind it may belong to another configuration.
    /// </summary>
    [ Test ]
    procedure TestDirectiveBeforeTerminator;
    /// <summary>
    /// Proves the scanner judges a condition joined by and / or through the shared <c>DirectiveRules</c>: code in
    /// a compiled <c>{$IF Defined(MSWINDOWS) and not Defined(X)}</c> block is scanned and its unreachable line
    /// reported ( the scanner's own evaluator could not judge an and, and skipped the block ), while a bare
    /// <c>{$IF A}</c>, a constant to the compiler, is no longer taken for <c>Defined(A)</c>.
    /// </summary>
    [ Test ]
    procedure TestAndOrConditionIsJudged;
    /// <summary>
    /// Proves only a statement can be a terminator: an enumeration value or an argument on its own line, an address or a
    /// name in a declaration list is not, whatever line breaks and comments stand before it.
    /// </summary>
    [ Test ]
    procedure TestNamesThatAreNotStatementsAreNotTerminators;
    /// <summary>
    /// Proves an asm block is skipped: a label named Exit in it is no statement.  A label named End does not
    /// close the block, and the Pascal code after the block is scanned again.
    /// </summary>
    [ Test ]
    procedure TestAssemblerBlockIsNotScanned;
    /// <summary>
    /// Proves a raise that ends the initialization section does not report the finalization keyword after it.
    /// </summary>
    [ Test ]
    procedure TestFinalizationFollowsInitialization;
    /// <summary>
    /// Proves a call to Abort or Halt is no terminator when any unit of the project declares a method of that name (an
    /// inherited one returns), and that without such a declaration the report in a method says it may be one.
    /// </summary>
    [ Test ]
    procedure TestRoutineDeclaredInAnotherUnitIsNotATerminator;
    /// <summary>
    /// Proves the doubt is not put on every Abort: in a routine before any method, nothing can be inherited.
    /// </summary>
    [ Test ]
    procedure TestAbortInAPlainRoutineIsCertain;
    /// <summary>
    /// Proves an anonymous method without parameters declares nothing: the words after its <c>begin</c> were read as its
    /// name, so <c>if X.Y then Exit;</c> made <c>Exit</c> a routine of the project and hid every statement after an Exit
    /// in all its units.  The dot in <c>X.Y</c> must not count as a method heading either ( the "(?)" ).
    /// </summary>
    [ Test ]
    procedure TestWordsOfAnAnonymousMethodAreNoRoutineNames;
    /// <summary>
    /// Proves an unqualified Abort after a <c>with</c> is marked "(?)" in a unit with no method: it may be the one of the
    /// with's object ( <c>Printer.Abort</c> ), which returns.  An Abort before the first <c>with</c> stays certain, and the
    /// word in a comment or string is no <c>with</c>.
    /// </summary>
    [ Test ]
    procedure TestAbortInsideWithMayBeAMethod;
    /// <summary>
    /// Proves a line comment that ends in a closing brace is not taken for the end of a block comment: the walk back from
    /// Exit skipped the "then" before it, so the reachable line after a conditional Exit was reported.  A real block
    /// comment of several lines, with slashes or a semicolon in it, is still skipped whole.
    /// </summary>
    [ Test ]
    procedure TestLineCommentThatEndsInABrace;
    /// <summary>
    /// Proves a typed inline variable, a constant and a case statement after a terminator are reported: the colon in them
    /// made them read as labels.  Real labels stay silent.
    /// </summary>
    [ Test ]
    procedure TestDeclarationsAndCaseAreNoLabels;
    /// <summary>Proves a program's main block is scanned, and that its last <c>end.</c> is no code.</summary>
    [ Test ]
    procedure TestMainBlockOfAProgram;
    /// <summary>Proves a condition on the compiler's version is answered, so the branch the compiler takes is scanned: the
    /// other one was, and its lines reported.</summary>
    [ Test ]
    procedure TestCompilerVersionIsKnown;
    /// <summary>Proves no branch of a block is scanned from the first condition on that cannot be judged: its $ELSE was, and
    /// for all the scanner knows that branch is never compiled.</summary>
    [ Test ]
    procedure TestNoBranchOfAnUnjudgedConditionIsScanned;
    /// <summary>Proves a symbol the unit defines or undefines itself counts from there on, in that unit alone, and not
    /// when the directive stands in a branch that is not compiled.</summary>
    [ Test ]
    procedure TestDefineAndUndefAreFollowed;
    /// <summary>Proves a symbol that a block which cannot be judged may define or undefine is not settled after it, so no
    /// condition that asks for it is judged, until the unit settles it again.  A nested block that is plainly not compiled
    /// changes nothing, and neither does a directive that leaves the symbol as it was.</summary>
    [ Test ]
    procedure TestDefineInAnUnjudgedBranchUnsettlesTheSymbol;
  end;

implementation

uses
  System.SysUtils, System.Classes, UnreachableCodeCore;

const
  CRLF              = #13#10;

/// <summary>Scans ABody wrapped in a minimal unit and returns the 1-based lines reported, comma-separated.</summary>
/// <param name="ABody">Statements placed inside <c>procedure P; begin ... end;</c> in the implementation.</param>
/// <param name="AProjectDefines">The project's defines, semicolon-separated.</param>
/// <returns>The reported lines, comma-separated; empty when nothing is reported.</returns>
/// <remarks>The unit header is 4 lines, so the first body line is line 5.</remarks>
function ReportedLines( const ABody: string; const AProjectDefines: string = '' ): string;
begin
  var sSource       :=
    'unit T;' + CRLF + // 1
    'interface' + CRLF + // 2
    'implementation' + CRLF + // 3
    'procedure P; begin' + CRLF + // 4
    ABody + CRLF +
    'end;' + CRLF +
    'end.';

  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.SetTarget( 'Win64', AProjectDefines );
    oScanner.ScanSource( sSource, 'C:\p\T.pas', 'T' );

    Result          := '';
    for var rItem in oScanner.GetItems do
    begin
      if Result <> '' then
        Result      := Result + ',';
      Result        := Result + IntToStr( rItem.Line );
    end;
  finally
    oScanner.Free;
  end;
end;

{ TTestUnreachableCodeCore }

procedure TTestUnreachableCodeCore.TestElseBranchTerminatorIsConditional;
begin
  Assert.AreEqual( '', ReportedLines(
      '  if A then DoX else Exit;' + CRLF +
      '  DoY;' ), 'DoY runs whenever A is true' );
  Assert.AreEqual( '', ReportedLines(
      '  if A then DoX else raise EAbort.Create( '''' );' + CRLF +
      '  DoY;' ), 'DoY runs whenever A is true (raise)' );
end;

procedure TTestUnreachableCodeCore.TestOnHandlerTerminatorIsConditional;
begin
  Assert.AreEqual( '', ReportedLines(
      '  try' + CRLF +
      '    DoX;' + CRLF +
      '  except' + CRLF +
      '    on E: EAbort do Exit;' + CRLF +
      '    on E: Exception do Log( E );' + CRLF +
      '  end;' ), 'the second handler runs for any other exception' );
end;

procedure TTestUnreachableCodeCore.TestCaseLabelListsRangesAndQualifiedNames;
begin
  Assert.AreEqual( '', ReportedLines(
      '  case K of' + CRLF +
      '    tkA: Exit;' + CRLF +
      '    tkB, tkC: Foo;' + CRLF +
      '  end;' ), 'label list after a terminating branch' );
  Assert.AreEqual( '', ReportedLines(
      '  case C of' + CRLF +
      '    ''0''..''9'': Exit;' + CRLF +
      '    ''a''..''z'': Foo;' + CRLF +
      '  end;' ), 'character range label after a terminating branch' );
  Assert.AreEqual( '', ReportedLines(
      '  case K of' + CRLF +
      '    TKind.A: Exit;' + CRLF +
      '    TKind.B: Foo;' + CRLF +
      '  end;' ), 'scoped-enum label after a terminating branch' );
end;

procedure TTestUnreachableCodeCore.TestTerminatorBeforeConditionalDirective;
begin
  Assert.AreEqual( '', ReportedLines(
      '  {$IFDEF TRIAL}' + CRLF +
      '  Exit;' + CRLF +
      '  {$ENDIF}' + CRLF +
      '  DoFullVersion;', 'TRIAL' ), 'DoFullVersion runs in every configuration without TRIAL' );
  Assert.AreEqual( '', ReportedLines(
      '  {$IFDEF TRIAL}' + CRLF +
      '  Exit;' + CRLF +
      '  {$ELSE}' + CRLF +
      '  DoFullVersion;' + CRLF +
      '  {$ENDIF}', 'TRIAL' ), 'the ELSE branch is another configuration, not code after the Exit' );
end;

procedure TTestUnreachableCodeCore.TestQualifiedCallsAreNotTerminators;
begin
  Assert.AreEqual( '', ReportedLines(
      '  Printer.Abort;' + CRLF +
      '  ShowMessage( ''Cancelled'' );' ), 'Printer.Abort is a method call' );
  Assert.AreEqual( '', ReportedLines(
      '  LoopState.Break;' + CRLF +
      '  Inc( Count );' ), 'LoopState.Break is a method call' );
end;

procedure TTestUnreachableCodeCore.TestPredefinedPlatformSymbols;
begin
  Assert.AreEqual( '', ReportedLines(
      '  {$IFNDEF MSWINDOWS}' + CRLF +
      '  raise ENotSupportedException.Create( ''Windows only'' );' + CRLF +
      '  {$ENDIF}' + CRLF +
      '  DoWindowsThing;' ), 'MSWINDOWS is predefined for Win64, so the raise is not compiled' );
end;

procedure TTestUnreachableCodeCore.TestQuoteLiteralIsNotMultilineString;
begin
  // Lines: 5 = S := ''''..., 6 = Exit, 7 = Foo (unreachable), 8 = T := ''''.
  Assert.AreEqual( '7', ReportedLines(
      '  S := '''''''' + X;' + CRLF +
      '  Exit;' + CRLF +
      '  Foo;' + CRLF +
      '  T := '''''''';' ), 'Foo after the unconditional Exit is found' );
end;

procedure TTestUnreachableCodeCore.TestMultilineStringIsSkipped;
begin
  Assert.AreEqual( '', ReportedLines(
      '  S := ''''''' + CRLF +
      '    Exit;' + CRLF +
      '    Foo;' + CRLF +
      '    '''''';' + CRLF +
      '  DoIt;' ), 'the Exit inside the multi-line string is text, not code' );
end;

procedure TTestUnreachableCodeCore.TestIfendInsideInactiveBlock;
begin
  // Lines: 5-9 inactive block, 10 = DoA, 11 = Exit, 12 = Foo (unreachable).  (DoA keeps the
  // directive out of the walk back from Exit, which would otherwise call the Exit conditional.)
  Assert.AreEqual( '12', ReportedLines(
      '  {$IFDEF NOT_DEFINED}' + CRLF +
      '  {$IF CompilerVersion > 1}' + CRLF +
      '  DoOld;' + CRLF +
      '  {$IFEND}' + CRLF +
      '  {$ENDIF}' + CRLF +
      '  DoA;' + CRLF +
      '  Exit;' + CRLF +
      '  Foo;' ), 'the scan resumes after the inactive block and finds Foo' );
end;

procedure TTestUnreachableCodeCore.TestInactiveElseIfBranchIsSkipped;
begin
  Assert.AreEqual( '', ReportedLines(
      '  {$IF Defined( NOT_DEFINED )}' + CRLF +
      '  DoA;' + CRLF +
      '  {$ELSEIF Defined( ALSO_NOT_DEFINED )}' + CRLF +
      '  Exit;' + CRLF +
      '  Foo;' + CRLF +
      '  {$ENDIF}' ), 'neither branch is compiled, so nothing in them is reported' );
end;

procedure TTestUnreachableCodeCore.TestImplementationWordInCommentIsIgnored;
begin
  var sSource       :=
    'unit T;' + CRLF + // 1
    '{ implementation note: it''s simple }' + CRLF + // 2
    'interface' + CRLF + // 3
    'implementation' + CRLF + // 4
    'procedure P; begin' + CRLF + // 5
    '  Exit;' + CRLF + // 6
    '  Foo;' + CRLF + // 7
    'end;' + CRLF +
    'end.';

  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.SetTarget( 'Win64', '' );
    oScanner.ScanSource( sSource, 'C:\p\T.pas', 'T' );
    var aItems      := oScanner.GetItems;
    Assert.AreEqual<Integer>( 1, Length( aItems ), 'exactly one finding' );
    Assert.AreEqual<Integer>( 7, aItems[ 0 ].Line, 'Foo on line 7 is the finding' );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestLineCommentAfterThen;
begin
  Assert.AreEqual( '', ReportedLines(
      '  if not Assigned( X ) then // bail out early' + CRLF +
      '    Exit;' + CRLF +
      '  DoWork;' ), 'DoWork runs whenever X is assigned' );
end;

procedure TTestUnreachableCodeCore.TestOwnRoutineNamedLikeTerminator;
begin
  var sSource       :=
    'unit T;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'type TJob = class procedure Abort; end;' + CRLF +
    'procedure TJob.Abort; begin end;' + CRLF +
    'procedure Halt; begin end;' + CRLF +
    'procedure TJob_Run( J: TJob ); begin' + CRLF +
    '  Abort;' + CRLF +
    '  Halt;' + CRLF +
    '  DoMore;' + CRLF +
    'end;' + CRLF +
    'end.';

  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( sSource, 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 0, Length( oScanner.GetItems ), 'the unit''s own Abort and Halt return' );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestDirectiveBeforeTerminator;
begin
  // LOGGING is not defined, so the compiled code is "if A then Exit;" - the walk back from Exit
  // used to read the inactive "Log;" and call the Exit unconditional.
  Assert.AreEqual( '', ReportedLines(
      '  if A then' + CRLF +
      '  {$IFDEF LOGGING}' + CRLF +
      '    Log;' + CRLF +
      '  {$ENDIF}' + CRLF +
      '    Exit;' + CRLF +
      '  DoWork;' ), 'DoWork runs whenever A is false' );
end;

procedure TTestUnreachableCodeCore.TestAndOrConditionIsJudged;
begin
  // Lines: 5 = $IF, 6 = DoA, 7 = Exit, 8 = Foo ( unreachable ), 9 = $ENDIF
  Assert.AreEqual( '8', ReportedLines(
      '  {$IF Defined( MSWINDOWS ) and not Defined( NOT_DEFINED )}' + CRLF +
      '  DoA;' + CRLF +
      '  Exit;' + CRLF +
      '  Foo;' + CRLF +
      '  {$ENDIF}' ), 'the block is compiled, so Foo is unreachable' );
  Assert.AreEqual( '', ReportedLines(
      '  {$IF A}' + CRLF +
      '  DoA;' + CRLF +
      '  Exit;' + CRLF +
      '  Foo;' + CRLF +
      '  {$ENDIF}', 'A' ), 'a bare name cannot be judged from the defines: the block is skipped' );
end;

procedure TTestUnreachableCodeCore.TestNamesThatAreNotStatementsAreNotTerminators;
begin
  Assert.AreEqual( '', ReportedLines(
      'type TAct = (' + CRLF +
      '  Retry,' + CRLF +
      '  Abort, { stop }' + CRLF +
      '  Break );' + CRLF +
      'const C = 1;' ), 'an enumeration value after a line break' );
  Assert.AreEqual( '', ReportedLines(
      '  Foo( 1, // first' + CRLF +
      '    Continue );' + CRLF +
      '  DoY;' ), 'an argument after a line comment' );
  Assert.AreEqual( '', ReportedLines(
      '  P := @Halt;' + CRLF +
      '  DoY;' ), 'an address' );
  Assert.AreEqual( '', ReportedLines(
      '  Job.' + CRLF +
      '    Abort;' + CRLF +
      '  DoY;' ), 'a qualified call split over two lines' );
  Assert.AreEqual( '7', ReportedLines(
      '  DoX;' + CRLF +
      '  Exit( 1 ); // done' + CRLF +
      '  DoY;' ), 'control: a real Exit is still reported' );
end;

procedure TTestUnreachableCodeCore.TestAssemblerBlockIsNotScanned;
begin
  Assert.AreEqual( '10', ReportedLines(
      '  asm' + CRLF +
      '  @@End: jz @@Exit; inc eax' + CRLF +
      '  Exit; dec eax // it''s' + CRLF +
      '  end;' + CRLF +
      '  Exit;' + CRLF +
      '  DoY;' ), 'only the code after the Pascal Exit' );
end;

procedure TTestUnreachableCodeCore.TestFinalizationFollowsInitialization;
begin
  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( 'unit T;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'initialization' + CRLF +
      '  raise EAbort.Create( '''' );' + CRLF + 'finalization' + CRLF + '  Done;' + CRLF + 'end.', 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 0, Length( oScanner.GetItems ) );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestRoutineDeclaredInAnotherUnitIsNotATerminator;
const
  SRC               = 'unit T;'#13#10'interface'#13#10'implementation'#13#10'procedure TJob.Run;'#13#10'begin'#13#10 +
    '  Abort;'#13#10'  DoY;'#13#10'end;'#13#10'end.';
begin
  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( SRC, 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ), 'control: not declared in the project' );
    Assert.AreEqual( 'After Abort (?)', oScanner.GetItems[ 0 ].ReasonText );

    oScanner.Clear;
    oScanner.AddProjectSource( 'unit Base; interface type TBase = class procedure Abort; end; implementation end.' );
    oScanner.AddProjectSource( 'unit Other; interface implementation end.' );
    oScanner.ScanSource( SRC, 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 0, Length( oScanner.GetItems ), 'TBase.Abort returns' );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestAbortInAPlainRoutineIsCertain;
begin
  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( 'unit T;'#13#10'interface'#13#10'implementation'#13#10'procedure Run;'#13#10'begin'#13#10 +
      '  Abort;'#13#10'  DoY;'#13#10'end;'#13#10'end.', 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ) );
    Assert.AreEqual( 'After Abort', oScanner.GetItems[ 0 ].ReasonText );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestWordsOfAnAnonymousMethodAreNoRoutineNames;
const
  ANON              = 'unit Base;'#13#10'interface'#13#10'implementation'#13#10'procedure Run;'#13#10'begin'#13#10 +
    '  Queue( nil, procedure'#13#10'    begin'#13#10'      if not Alive.IsAlive then Exit;'#13#10'      DoX;'#13#10'    end );'#13#10;
  SRC               = 'unit T;'#13#10'interface'#13#10'implementation'#13#10'procedure Run;'#13#10'begin'#13#10 +
    '  Exit;'#13#10'  DoY;'#13#10'end;'#13#10'end.';
begin
  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.AddProjectSource( ANON + 'end;'#13#10'end.' );
    oScanner.ScanSource( SRC, 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ), 'an Exit in another unit' );
    Assert.AreEqual( 'After Exit', oScanner.GetItems[ 0 ].ReasonText );

    oScanner.Clear;
    oScanner.ScanSource( ANON + '  Abort;'#13#10'  DoY;'#13#10'end;'#13#10'end.', 'C:\p\B.pas', 'B' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ), 'the Abort of a unit with an anonymous method' );
    Assert.AreEqual( 'After Abort', oScanner.GetItems[ 0 ].ReasonText, 'the unit has no method' );

    // The name part after a dot is still the name, and a directive without a semicolon before it is not.
    oScanner.Clear;
    oScanner.AddProjectSource( 'unit Base; interface implementation procedure TBase . Exit stdcall; begin end; end.' );
    oScanner.ScanSource( SRC, 'C:\p\T.pas', 'T' );
    Assert.AreEqual<Integer>( 0, Length( oScanner.GetItems ), 'a declared Exit is a routine that returns' );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestAbortInsideWithMayBeAMethod;

  function Reasons( const AFirst: string ): string;
  begin
    var oScanner    := TUnreachableCodeScanner.Create;
    try
      oScanner.ScanSource( 'unit T;'#13#10'interface'#13#10'implementation'#13#10'procedure Run;'#13#10'begin'#13#10 + AFirst + #13#10 +
        '  begin Abort; DoY; end;'#13#10'end;'#13#10'end.', 'C:\p\T.pas', 'T' );
      Result        := '';
      for var rItem in oScanner.GetItems do
        Result      := Result + rItem.ReasonText + ';';
    finally
      oScanner.Free;
    end;
  end;

begin
  Assert.AreEqual( 'After Abort (?);', Reasons( '  with Printer do' ) );
  Assert.AreEqual( 'After Abort;After Abort (?);', Reasons( '  begin Abort; DoX; end;'#13#10'  with Printer do' ), False, 'before the with' );
  Assert.AreEqual( 'After Abort;', Reasons( '  // with care'#13#10'  Log( ''with'' );' ), False, 'no with' );
end;

procedure TTestUnreachableCodeCore.TestLineCommentThatEndsInABrace;
begin
  Assert.AreEqual( '', ReportedLines( '  Foo; { setup }' + CRLF + '  if X then // closes }' + CRLF + '    Exit;' + CRLF + '  Bar;' ),
    'Exit is conditional' );
  Assert.AreEqual( '', ReportedLines( '  Foo; (* setup *)' + CRLF + '  if X then // closes *)' + CRLF + '    Exit;' + CRLF + '  Bar;' ),
    'Exit is conditional, the other comment' );
  Assert.AreEqual( '', ReportedLines( '  if X then { a' + CRLF + '    b; // c }' + CRLF + '    Exit;' + CRLF + '  Bar;' ),
    'slashes inside a block comment' );
  Assert.AreEqual( '8', ReportedLines( '  Foo; { a' + CRLF + '    then // c }' + CRLF + '    Exit;' + CRLF + '  Bar;' ), 'an unconditional Exit' );
  Assert.AreEqual( '6', ReportedLines( '  Foo( '' // }'' ); Exit;' + CRLF + '  Bar;' ), 'a string is no comment' );
end;

procedure TTestUnreachableCodeCore.TestDeclarationsAndCaseAreNoLabels;
begin
  Assert.AreEqual( '6', ReportedLines( '  Exit;' + CRLF + '  var I: Integer := 5; Foo( I );' ), 'inline variable' );
  Assert.AreEqual( '6', ReportedLines( '  Exit;' + CRLF + '  const C: Integer = 5; Foo( C );' ), 'inline constant' );
  Assert.AreEqual( '6', ReportedLines( '  Exit;' + CRLF + '  case X of 1: Foo; end;' ), 'case' );
  Assert.AreEqual( '', ReportedLines( '  case X of' + CRLF + '    1: Exit;' + CRLF + '    Variant, 3: Bar;' + CRLF + '  end;' ), 'case labels' );
  Assert.AreEqual( '', ReportedLines( '  goto Done; Exit;' + CRLF + '  Done: Bar;' ), 'label' );
  Assert.AreEqual( '', ReportedLines( '  case X of' + CRLF + '    1: Exit;' + CRLF + '    Casework: Bar;' + CRLF +
    '  end;' ), 'a label that starts as case does' );
end;

procedure TTestUnreachableCodeCore.TestMainBlockOfAProgram;
begin
  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( 'program P;'#13#10'uses A in ''A.pas'';'#13#10'begin'#13#10'  if X then Halt;'#13#10'  Run;'#13#10'  Halt;'#13#10'  Late;'#13#10'end.',
      'C:\p\P.dpr', 'P' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ) );
    Assert.AreEqual( 7, oScanner.GetItems[ 0 ].Line );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestCompilerVersionIsKnown;
const
  BRANCHES          = '  DoA; Exit;' + CRLF + '  Foo;' + CRLF + '  {$ELSE}' + CRLF + '  DoA; Exit;' + CRLF + '  Foo;' + CRLF + '  {$ENDIF}';
begin
  // Lines: 5 = $IF, 7 = Foo, 8 = $ELSE, 10 = the other Foo
  Assert.AreEqual( '7', ReportedLines( '  {$IF CompilerVersion >= 36}' + CRLF + BRANCHES ) );
  Assert.AreEqual( '10', ReportedLines( '  {$IF CompilerVersion < 36}' + CRLF + BRANCHES ) );
  Assert.AreEqual( '7', ReportedLines( '  {$IF ( RTLVersion >= 36 ) and Defined( MSWINDOWS )}' + CRLF + BRANCHES ) );
end;

procedure TTestUnreachableCodeCore.TestNoBranchOfAnUnjudgedConditionIsScanned;
const
  CODE              = '  DoA; Exit;' + CRLF + '  Foo;' + CRLF;
begin
  Assert.AreEqual( '', ReportedLines( '  {$IF FooVersion > 3}' + CRLF + CODE + '  {$ELSE}' + CRLF + CODE + '  {$ENDIF}' ), '$ELSE' );
  Assert.AreEqual( '', ReportedLines( '  {$IF Declared( TFoo )}' + CRLF + CODE + '  {$ELSEIF Defined( MSWINDOWS )}' + CRLF + CODE +
    '  {$ENDIF}' ), '$ELSEIF' );
  Assert.AreEqual( '', ReportedLines( '  {$IF Defined( NOT_DEFINED )}' + CRLF + CODE + '  {$ELSEIF FooVersion > 3}' + CRLF + CODE +
    '  {$ELSE}' + CRLF + CODE + '  {$ENDIF}' ), 'an $ELSE after an $ELSEIF that is not judged' );
  Assert.AreEqual( '', ReportedLines( '  {$IFOPT R+}' + CRLF + CODE + '  {$ELSE}' + CRLF + CODE + '  {$ENDIF}' ), '$IFOPT' );
  Assert.AreEqual( '10', ReportedLines( '  {$IF FooVersion > 3}' + CRLF + CODE + '  {$ENDIF}' + CRLF + CODE ), 'after the block' );
end;

procedure TTestUnreachableCodeCore.TestDefineAndUndefAreFollowed;
const
  CODE              = '  DoA; Exit;' + CRLF + '  Foo;' + CRLF + '  {$ENDIF}';
begin
  // Lines: 5 = the define, 6 = the condition, 8 = Foo
  Assert.AreEqual( '', ReportedLines( '  {$DEFINE FOO}' + CRLF + '  {$IFNDEF FOO}' + CRLF + CODE ), 'defined' );
  Assert.AreEqual( '8', ReportedLines( '  {$define Foo}' + CRLF + '  {$IFDEF FOO}' + CRLF + CODE ), 'in any case' );
  Assert.AreEqual( '', ReportedLines( '  {$UNDEF FOO}' + CRLF + '  {$IFDEF FOO}' + CRLF + CODE, 'FOO' ), 'undefined' );
  Assert.AreEqual( '8', ReportedLines( '  {$DEFINE FOO}' + CRLF + '  {$IF Defined( FOO )}' + CRLF + CODE ), 'asked by $IF' );
  Assert.AreEqual( '', ReportedLines( '  {$IFDEF NOT_DEFINED}{$DEFINE FOO}{$ENDIF}' + CRLF + '  {$IFDEF FOO}' + CRLF + CODE ),
    'in a branch that is not compiled' );

  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( 'unit A; {$DEFINE FOO} {$UNDEF MSWINDOWS} interface implementation end.', 'A.pas', 'A' );
    oScanner.ScanSource( 'unit B; interface implementation procedure P; begin'#13#10'{$IFDEF FOO} DoA; Exit; Foo; {$ENDIF}'#13#10 +
      '{$IFDEF MSWINDOWS} DoA; Exit; Foo; {$ENDIF} end; end.', 'B.pas', 'B' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ), 'the next unit starts from the project''s symbols' );
    Assert.AreEqual( 3, oScanner.GetItems[ 0 ].Line );
  finally
    oScanner.Free;
  end;
end;

procedure TTestUnreachableCodeCore.TestDefineInAnUnjudgedBranchUnsettlesTheSymbol;
const
  CODE              = ' DoA; Exit;' + CRLF + '  Foo;' + CRLF + '  {$ENDIF}';

  // Lines: 5 = the first directives, 6 = the condition, 7 = Foo
  function After( const AFirst, ACondition: string; const AProjectDefines: string = '' ): string;
  begin
    Result          := ReportedLines( AFirst + CRLF + ACondition + CODE, AProjectDefines );
  end;

begin
  Assert.AreEqual( '7', After( '', '{$IFNDEF Q}' ), 'control' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}', '{$IFNDEF Q}' ), '$IFNDEF' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}', '{$IFDEF q}' ), '$IFDEF' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}', '{$IF not Defined( Q )}' ), '$IF' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}', '{$IFDEF Q} {$ELSE}' ), 'its $ELSE' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}', '{$IFDEF NO} {$ELSEIF not Defined( Q )}' ), '$ELSEIF' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$ELSE}{$DEFINE Q}{$ENDIF}', '{$IFNDEF Q}' ), 'defined in an $ELSE' );
  Assert.AreEqual( '', After( '{$IF FooVersion > 3}{$UNDEF Q}{$ENDIF}', '{$IFDEF Q}', 'Q' ), '$UNDEF' );
  Assert.AreEqual( '', After( '{$IFDEF NO}{$ELSEIF FooVersion > 3}{$ELSE}{$DEFINE Q}{$ENDIF}', '{$IFNDEF Q}' ), 'after an unjudged $ELSEIF' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$DEFINE P}{$IFDEF P}{$DEFINE Q}{$ENDIF}{$ENDIF}', '{$IFNDEF Q}' ), 'nested, unjudged' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$IFDEF MSWINDOWS}{$DEFINE Q}{$ENDIF}{$ENDIF}', '{$IFNDEF Q}' ), 'nested, compiled' );
  Assert.AreEqual( '', After( '{$IFOPT D+}{$IFDEF NO}{$ELSE}{$DEFINE Q}{$ENDIF}{$ENDIF}', '{$IFNDEF Q}' ), 'nested, in the $ELSE compiled' );

  Assert.AreEqual( '7', After( '{$IFOPT D+}{$IFDEF NO}{$DEFINE Q}{$ENDIF}{$ENDIF}', '{$IFNDEF Q}' ), 'nested, not compiled' );
  Assert.AreEqual( '7', After( '{$IFOPT D+}{$IFDEF MSWINDOWS}{$ELSE}{$DEFINE Q}{$ENDIF}{$ENDIF}', '{$IFNDEF Q}' ), 'nested, its $ELSE not compiled' );
  Assert.AreEqual( '7', After( '{$IFDEF NO}{$IFOPT D+}{$DEFINE Q}{$ENDIF}{$ENDIF}', '{$IFNDEF Q}' ), 'unjudged inside one not compiled' );
  Assert.AreEqual( '7', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}', '{$IFDEF Q}', 'Q' ), 'defined before as well' );
  Assert.AreEqual( '7', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}{$DEFINE Q}', '{$IFDEF Q}' ), 'settled by $DEFINE' );
  Assert.AreEqual( '7', After( '{$IFOPT D+}{$DEFINE Q}{$ENDIF}{$UNDEF Q}', '{$IFNDEF Q}' ), 'settled by $UNDEF' );

  var oScanner      := TUnreachableCodeScanner.Create;
  try
    oScanner.ScanSource( 'unit A; {$IFOPT D+}{$DEFINE Q}{$ENDIF} interface implementation end.', 'A.pas', 'A' );
    oScanner.ScanSource( 'unit B; interface implementation procedure P; begin {$IFNDEF Q} DoA; Exit; Foo; {$ENDIF} end; end.', 'B.pas', 'B' );
    Assert.AreEqual<Integer>( 1, Length( oScanner.GetItems ), 'only in the unit that holds the block' );
  finally
    oScanner.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestUnreachableCodeCore );

end.

