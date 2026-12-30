{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>DelphiPreproc</c>, the conditional-compilation
/// preprocessor layered on the lexer.  Drives <c>$IFDEF</c>, <c>$IFNDEF</c>,
/// <c>$ELSE</c>, <c>$ENDIF</c>, nested blocks and in-source <c>$DEFINE</c> /
/// <c>$UNDEF</c>, plus the <c>Define</c> / <c>Undefine</c> API, asserting which
/// branch's tokens survive.
/// </summary>
/// <remarks>
/// Converted from the retired console harness <c>TestDelphiPreproc.pas</c>.  No
/// include-file or $IF resolver events are needed: every case uses plain symbols.
/// </remarks>
unit TestDelphiPreprocDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the preprocessor's conditional branch selection.</summary>
  [ TestFixture ]
  TTestDelphiPreproc = class
  public
    /// <summary>
    /// Proves <c>$IFDEF</c> keeps only the first branch when the symbol is defined and
    /// only the <c>$ELSE</c> branch when it is not; the analysers would otherwise see
    /// code the compiler never compiles.
    /// </summary>
    [ Test ]
    procedure TestIfdef;
    /// <summary>Proves <c>$IFNDEF</c> selects the branches the opposite way round to <c>$IFDEF</c>.</summary>
    [ Test ]
    procedure TestIfndef;
    /// <summary>
    /// Proves a nested <c>$IFDEF</c> with an undefined symbol is skipped inside a live
    /// outer block, and that a dead outer block skips everything it contains.
    /// </summary>
    [ Test ]
    procedure TestNestedIfdef;
    /// <summary>
    /// Proves an in-source <c>$DEFINE</c> takes effect for later conditions, a following
    /// <c>$UNDEF</c> reverses it, and the <c>Define</c> / <c>Undefine</c> API is reflected
    /// in the <c>Defines</c> table.
    /// </summary>
    [ Test ]
    procedure TestDefineUndef;
    /// <summary>
    /// Proves <c>{$IF ...}</c> may be closed by <c>{$ENDIF}</c> (legal since XE4 and common in
    /// our code): it used to raise "$IFEND expected", which aborted the File Selector's parse.
    /// </summary>
    [ Test ]
    procedure TestIfClosedByEndif;
    /// <summary>
    /// Proves the predefined-symbol table matches the target platform: Win64 gets WIN64, CPUX64 and
    /// MSWINDOWS but not WIN32; Win32 gets WIN32 and CPUX86 but not WIN64.
    /// </summary>
    [ Test ]
    procedure TestPredefinedSymbols;
    /// <summary>
    /// Proves <c>CompareFileName</c> tells different file names apart; it compared two
    /// uninitialised locals and so called every pair of names equal.
    /// </summary>
    [ Test ]
    procedure TestCompareFileName;
    /// <summary>
    /// Proves exactly one branch of an <c>$IF</c> / <c>$ELSEIF</c> / <c>$ELSE</c> chain survives: a
    /// taken <c>$IF</c> skips the <c>$ELSEIF</c> branch (it used to keep it), and a false
    /// <c>$ELSEIF</c> after a false <c>$IF</c> is skipped (it used to be taken without being evaluated).
    /// </summary>
    [ Test ]
    procedure TestElseIfTakesOneBranch;
    /// <summary>
    /// Proves both branches of <c>$IFOPT</c> survive: option states are not tracked, so neither
    /// branch can be dropped (it used to pick one by whether the option letter named a directive).
    /// </summary>
    [ Test ]
    procedure TestIfoptKeepsBothBranches;
    /// <summary>
    /// Proves a <c>$IFDEF</c> or <c>$IFNDEF</c> with no symbol counts as undefined, as its comment always said: the
    /// <c>$IFDEF</c> branch is skipped and the <c>$IFNDEF</c> one kept ( review 2026-12-10, parser Low #3 ).
    /// </summary>
    [ Test ]
    procedure TestIfdefWithoutSymbolIsUndefined;
    /// <summary>
    /// Proves a directive left open at the end of the text keeps its last character: <c>{$DEFINE ABC</c> defines
    /// <c>ABC</c>, not <c>AB</c> ( review 2026-12-10, parser Low #4 ).
    /// </summary>
    [ Test ]
    procedure TestUnterminatedDirectiveKeepsLastCharacter;
    /// <summary>Proves a $IF that cannot be judged ( an unknown constant, SizeOf, an unsupported operator, a half-typed
    /// condition ) keeps every branch and raises nothing: it was judged False, or stopped the whole parse.</summary>
    [ Test ]
    procedure TestUnknownConditionKeepsBothBranches;
    /// <summary>Proves a part that cannot be judged does not matter when the rest decides: False and x is False, True or x
    /// is True.</summary>
    [ Test ]
    procedure TestUnknownOperandDoesNotHideAKnownAnswer;
    /// <summary>Proves a condition is judged as the compiler judges it: every row holds what dcc64 ( Delphi 13 ) answered
    /// for it.  Comparisons bind last in Pascal, so <c>FLAGS and 4 = 0</c> is <c>( FLAGS and 4 ) = 0</c>; read the other way
    /// round, live code was dropped.</summary>
    [ Test ]
    procedure TestConditionsAsTheCompilerJudgesThem;
    /// <summary>Proves no answer is made up where the values are missing: with no constant known, the same conditions are
    /// judged as the compiler does or not at all.</summary>
    [ Test ]
    procedure TestConditionsWithoutTheirConstants;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.StrUtils, DelphiLexer, DelphiParserContainers, DelphiExpr, DelphiPreproc;

/// <summary>Preprocesses ASource and returns the identifiers that survive, space-separated.</summary>
/// <param name="ASource">Source text containing conditional directives.</param>
/// <param name="ADefineName">Symbol to define before preprocessing; empty for none.</param>
/// <returns>The surviving <c>tkIdent</c> token values in source order, joined with a space.</returns>
function SurvivingIdents( const ASource: string; const ADefineName: string ): string;
begin
  Result            := '';

  var oPreprocessor := TDelphiPreprocessor.Create( 'test.pas', UTF8String( ASource ) );
  try
    if ADefineName <> '' then oPreprocessor.Define( ADefineName );

    var iGuard      := 0;
    repeat
    var
      oToken := oPreprocessor.GetToken( False );
      if oToken = nil then Break;

      if oToken.Kind = tkIdent then
      begin
        if Result <> '' then
          Result    := Result + ' ';
        Result      := Result + oToken.Value;
      end;

      Inc( iGuard );
    until iGuard > 10000;
  finally
    oPreprocessor.Free;
  end;
end;

type
  /// <summary>Answers for the constants the table's conditions use.</summary>
  TTableConstants = class
    /// <summary>The preprocessor's <c>OnGetConstValue</c>.</summary>
    /// <param name="Sender">Not used.</param>
    /// <param name="Name">The constant.</param>
    /// <param name="Kind">Receives the kind of its value.</param>
    /// <param name="Value">Receives its value.</param>
    procedure GetConstValue( Sender: TObject; const Name: string; var Kind: TTokenKind; var Value: string );
    /// <summary>The preprocessor's <c>OnGetDeclared</c>.</summary>
    /// <param name="Sender">Not used.</param>
    /// <param name="Name">The name.</param>
    /// <param name="Value">Receives jgTrue for a declared one.</param>
    procedure GetDeclared( Sender: TObject; const Name: string; var Value: TJudgement );
  end;

procedure TTableConstants.GetConstValue( Sender: TObject; const Name: string; var Kind: TTokenKind; var Value: string );
begin
  Kind              := tkInt;
  if SameText( Name, 'FLAGS' ) then
    Value           := '6'
  else if SameText( Name, 'ZERO' ) then
    Value           := '0'
  else if SameText( Name, 'SNAME' ) then
  begin
    Kind            := tkString;
    Value           := '''abc''';
  end
  else if SameText( Name, 'CompilerVersion' ) or SameText( Name, 'RTLVersion' ) then
  begin
    Kind            := tkFloat;
    Value           := '37';
  end
  else
    Kind            := tkNone;
end;

procedure TTableConstants.GetDeclared( Sender: TObject; const Name: string; var Value: TJudgement );
begin
  if SameText( Name, 'FLAGS' ) then
    Value           := jgTrue;
end;

const
  /// <summary>
  /// What dcc64 37.0 made of each condition, with A defined, N not, <c>const FLAGS = 6; ZERO = 0; TFLAG = True; SNAME = 'abc'</c>
  /// and NoSuch not declared.  T, F: its answer.  t, f: its answer, which the evaluator leaves open: a value it cannot have
  /// ( a call, TFLAG, an undeclared name ) or an operation it leaves to the compiler.  E: the compiler refuses it.
  /// A comparison with an undeclared name makes the whole condition True, unless <c>False and</c> or <c>True or</c> skips it.
  /// </summary>
  COMPILER_TABLE: array[ 0..221 ] of string = (
    'F|FLAGS and 4 = 0', 'T|FLAGS and 4 = 4', 'F|FLAGS or 1 = 1', 'T|FLAGS or 8 = 14', 'F|(FLAGS and 4) = 0', 'E|FLAGS and (4 = 0)',
    'E|FLAGS and (4 = 4)', 'F|0 = FLAGS and 4', 'T|4 = FLAGS and 4', 'T|ZERO and 4 = 0', 'E|1 = 1 and 1 = 1', 'T|(1 = 1) and (1 = 1)',
    'E|(1 = 1) and 1 = 1', 'F|(1 = 1) and (1 = 2)', 'E|1 = 2 or 1 = 1', 'T|(1 = 2) or (1 = 1)', 'E|Defined(A) and 1 = 1', 'E|1 = 1 and Defined(A)',
    'T|Defined(A) and (1 = 1)', 'F|Defined(A) = Defined(B)', 'T|Defined(A) and Defined(A) = True', 'T|Defined(A) and Defined(N) = False',
    'F|Defined(N) or Defined(A) = False', 'T|Defined(A) <> Defined(N)', 'T|Defined(A) xor Defined(N)', 'T|Defined(N) and Defined(N) or Defined(A)',
    'T|Defined(A) or Defined(N) and Defined(N)', 'T|not Defined(N) and Defined(A)', 'T|not Defined(A) = False', 'T|not Defined(N) = Defined(A)',
    'T|not (Defined(A) and Defined(N))', 'F|not 1 = 2', 'T|not 1 = -2', 'T|not (1 = 2)', 'F|not FLAGS = 0', 'T|not True = False',
    'T|not not Defined(A)', 'T|True and False = False', 'F|True or False = False', 'T|False = True and False', 'E|True = 1 = 1', 'T|1 = 1 = True',
    'T|(1 = 1) = True', 'T|CompilerVersion >= 24', 'E|CompilerVersion >= 24 and Defined(A)', 'T|(CompilerVersion >= 24) and Defined(A)',
    'T|CompilerVersion >= 24.0 = True', 'T|CompilerVersion = RTLVersion', 'E|RTLVersion > 99 or CompilerVersion > 1',
    'T|(RTLVersion > 99) or (CompilerVersion > 1)', 'E|CompilerVersion and 1 = 1', 'F|CompilerVersion + 1 > 38', 'T|CompilerVersion - 1 = 36',
    'T|1 + 2 * 3 = 7', 'T|7 - 2 - 1 = 4', 'T|1 shl 2 = 4', 'T|1 shl 2 + 1 = 5', 'T|1 + 1 shl 2 = 5', 'T|16 shr 2 = 4', 'T|5 div 2 = 2',
    'T|5 mod 3 = 2', 'T|5 / 2 = 2.5', 'T|4 / 2 = 2', 'T|6 xor 3 = 5', 'T|6 or 1 and 0 = 6', 'T|2 and 3 + 1 = 3', 'T|-FLAGS + 7 = 1', 'T|-1 and 4 = 4',
    'T|- 2 * 3 = -6', 'T|2 * -3 = -6', 'T|2 - -3 = 5', 'T|not FLAGS and 1 = 1', 'E|FLAGS', 'E|ZERO', 'E|1', 'E|0', 'E|FLAGS and 4', 'E|FLAGS and 1',
    'E|FLAGS and Defined(A)', 'E|Defined(A) and FLAGS', 't|TFLAG and Defined(A)', 'F|TFLAG and Defined(N)', 't|TFLAG = True',
    't|TFLAG and TFLAG = True', 'f|NoSuch', 't|NoSuch = 1', 't|NoSuch and 4 = 0', 'E|Defined(A) and NoSuch', 'F|Defined(N) and (NoSuch = 1)',
    't|Defined(A) and (NoSuch = 1)', 'T|Defined(A) or (NoSuch = 1)', 't|Defined(N) or (NoSuch = 1)', 't|(NoSuch = 1) and Defined(N)',
    'T|(NoSuch = 1) or Defined(A)', 'f|Declared(NoSuch) and (NoSuch = 1)', 'T|Declared(FLAGS) and (FLAGS = 6)', 'E|Declared(FLAGS) and FLAGS = 6',
    'T|Declared(FLAGS)', 'f|Declared(NoSuch)', 't|not Declared(NoSuch)', 't|not Declared(NoSuch) and Defined(A)', 'T|0 and NoSuch = 0',
    'T|NoSuch and 0 = 0', 'T|-1 or NoSuch = -1', 't|0 * NoSuch = 0', 'T|''a'' = ''a''', 'T|''a'' < ''b''', 'T|SNAME = ''abc''',
    'T|SNAME + ''d'' = ''abcd''', 'F|''a'' = ''A''', 't|SizeOf(Pointer) = 8', 't|SizeOf(Pointer) and 8 = 8', 't|High(Byte) = 255', 'T|$10 = 16',
    'E|Defined(A) and 4 = 4', 'E|Defined(A) and 4', 'E|4 and Defined(A)', 'T|1 < 2 = True', 'T|1 < 2 and 3', 'T|1 < 2 or 4', 'E|0.5',
    'E|1.0 and 1 = 1', 't|Ord(''a'') = 97', 't|Trunc(CompilerVersion) and 1 = 1', 'F|Defined(A) < Defined(N)', 'T|Defined(N) < Defined(A)', 'T|True',
    'F|False', 't|FLAGS in [6]', 't|%11 = 3', 'T|1_0 = 10', 'E|Defined A', 't|Defined(A) Defined(N)', 'E|FLAGS and 4 <> 0 and Defined(A)',
    'T|(FLAGS and 4 <> 0) and Defined(A)', 'T|Defined(A) and (FLAGS and 4 <> 0)', 'E|Defined(N) and 1 / 0 = 1', 'E|Defined(N) and (1 div 0 = 1)',
    'T|-FLAGS and 4 = 0', 'F|-FLAGS and 4 = -4', 'T|-FLAGS * 2 = -12', 'T|1 - FLAGS and 4 = -3', 'T|4 and -FLAGS = 0', 'T|2 + -FLAGS + 1 = -3',
    'T|not -1 = 0', 'T|- not 0 = 1', 'T|+5 = 5', 'T|- -5 = 5', 'T|not not 5 = 5', 'T|1 shl 31 < 0', 'F|1 shl 31 > 0', 'T|$80000000 > 0',
    'F|$FFFFFFFF = -1', 'E|2000000000 + 2000000000 > 0', 'E|100000 * 100000 = 10000000000', 'T|1 shl 32 = 1', 'F|1 shl 32 > 1', 't|not $80000000 > 0',
    'T|-1 shr 28 = 15', 'F|-1 shr 28 > 15', 'T|7 / 2 * 2 = 7', 'E|5.5 div 2 = 2', 'T|-7 div 2 = -3', 'T|-7 mod 2 = -1', 'F|Defined(REGISTER)',
    'T|not Defined(REGISTER) and Defined(A)', 'E|Defined(and)', 't|#65 = ''A''', 'T|''it''''s'' = ''it''''s''', 'T|''a'' + ''b'' = ''ab''',
    'F|''a'' <= ''B''', 'T|''ab'' < ''abc''', 'T|'''' = ''''', 'E|1 = ''1''', 'T|1 = 1.0', 't|0.1 + 0.2 = 0.3', 'E|5 + ''a'' = 1', 'E|True = 1',
    'E|True + 1 = 2', 'T|(FLAGS)= 6', 'T|((FLAGS and 4)) = 4', 'T|(Defined(A))', 'T|(FLAGS = 6) = Defined(A)', 'T|3 > 2 > False', 'E|3 > 2 > 1',
    'F|Defined(A) = True and Defined(N)', 'E|''A'' and ''B'' = ''A''', 'T|1e3 = 1000', 'T|1E-1 < 1', 'T|Defined(A) and not Defined(N)',
    'T|Defined(A) or not (1 = 1) xor Defined(N)', 'T|FLAGS xor 4 = 2', 'T|FLAGS shl 1 = 12', 'T|FLAGS shl 1 and 8 = 8', 'T|FLAGS and $FF = 6',
    't|(NoSuch = 2) and Defined(N)', 't|(NoSuch > 1) and Defined(N)', 't|(NoSuch <> 1) and Defined(N)', 't|NoSuch = 5', 't|NoSuch = 0',
    't|NoSuch <> 5', 't|NoSuch > 5', 't|NoSuch < 5', 't|(NoSuch > 5)', 't|not (NoSuch = 1)', 't|Defined(N) or (NoSuch > 5)',
    't|Defined(A) and (NoSuch > 5)', 't|Defined(A) and (NoSuch > 5) and Defined(N)', 'F|Defined(N) and (NoSuch > 5) or Defined(N)',
    't|(NoSuch > 5) and (1 = 2)', 'F|(1 = 2) and (NoSuch > 5)', 'T|(NoSuch > 5) or Defined(A)', 't|NoSuch and 0 = 1', 't|0 and NoSuch = 1',
    't|(NoSuch and 0) = 1', 'f|Declared(NoSuch) and (NoSuch > 5) and Defined(N)', 'f|Declared(NoSuch) and (NoSuch > 5) or Defined(N)',
    'F|(SizeOf(Pointer) = 8) and Defined(N)', 'F|(SizeOf(NoSuch) = 8) and Defined(N)', 'F|(FLAGS = 6) and Defined(N)',
    'T|not (Defined(N) and (NoSuch > 5))', 'F|not (Defined(A) or (NoSuch > 5))' );

/// <summary>Judges a condition by the branches that survive it, with A defined.</summary>
/// <param name="ACondition">The condition.</param>
/// <param name="AConstants">Answers for the constants; nil leaves them unknown.</param>
/// <returns>T, F, or ? when both branches are kept.</returns>
function JudgedAs( const ACondition: string; AConstants: TTableConstants ): string;
begin
  var oPreprocessor := TDelphiPreprocessor.Create( 'test.pas', UTF8String( '{$IF ' + ACondition + '}T{$ELSE}F{$IFEND}' ) );
  try
    oPreprocessor.Define( 'A' );
    if AConstants <> nil then
    begin
      oPreprocessor.OnGetConstValue := AConstants.GetConstValue;
      oPreprocessor.OnGetDeclared := AConstants.GetDeclared;
    end;
    Result          := '';
    var oToken      := oPreprocessor.GetToken;
    while oToken <> nil do
    begin
      Result        := Result + oToken.Value;
      oToken        := oPreprocessor.GetToken;
    end;
  finally
    oPreprocessor.Free;
  end;
  if Result = 'TF' then
    Result          := '?';
end;

{ TTestDelphiPreproc }

procedure TTestDelphiPreproc.TestIfdef;
begin
  var sSource       :=
    '{$IFDEF FOO}'#13#10 +
    '  Alpha;'#13#10 +
    '{$ELSE}'#13#10 +
    '  Beta;'#13#10 +
    '{$ENDIF}'#13#10;
  Assert.AreEqual( 'Alpha', SurvivingIdents( sSource, 'FOO' ), 'FOO defined selects the Alpha branch' );
  Assert.AreEqual( 'Beta', SurvivingIdents( sSource, '' ), 'FOO undefined selects the Beta branch' );
end;

procedure TTestDelphiPreproc.TestIfndef;
begin
  var sSource       :=
    '{$IFNDEF BAR}'#13#10 +
    '  NoBar;'#13#10 +
    '{$ELSE}'#13#10 +
    '  HasBar;'#13#10 +
    '{$ENDIF}'#13#10;
  Assert.AreEqual( 'NoBar', SurvivingIdents( sSource, '' ), 'BAR undefined selects the NoBar branch' );
  Assert.AreEqual( 'HasBar', SurvivingIdents( sSource, 'BAR' ), 'BAR defined selects the HasBar branch' );
end;

procedure TTestDelphiPreproc.TestNestedIfdef;
begin
  var sSource       :=
    '{$IFDEF OUTER}'#13#10 +
    '  Outer;'#13#10 +
    '  {$IFDEF INNER}'#13#10 +
    '    Inner;'#13#10 +
    '  {$ENDIF}'#13#10 +
    '{$ENDIF}'#13#10;
  Assert.AreEqual( 'Outer', SurvivingIdents( sSource, 'OUTER' ), 'outer-only define keeps Outer and skips Inner' );
  Assert.AreEqual( '', SurvivingIdents( sSource, '' ), 'outer undefined skips the whole block' );
end;

procedure TTestDelphiPreproc.TestDefineUndef;
begin
  Assert.AreEqual( 'Yes', SurvivingIdents( '{$DEFINE LOCALDEF}{$IFDEF LOCALDEF}Yes{$ENDIF}', '' ),
    'in-source $DEFINE enables the block' );
  Assert.AreEqual( 'No', SurvivingIdents( '{$DEFINE D}{$UNDEF D}{$IFDEF D}Yes{$ELSE}No{$ENDIF}', '' ),
    '$UNDEF after $DEFINE selects the else branch' );

  var oPreprocessor := TDelphiPreprocessor.Create( 'test.pas', UTF8String( '' ) );
  try
    oPreprocessor.Define( 'XYZ' );
    Assert.IsTrue( oPreprocessor.Defines.Contains( 'XYZ' ), 'Define( XYZ ) is reflected in Defines' );

    oPreprocessor.Undefine( 'XYZ' );
    Assert.IsFalse( oPreprocessor.Defines.Contains( 'XYZ' ), 'Undefine( XYZ ) removes it from Defines' );
  finally
    oPreprocessor.Free;
  end;
end;

procedure TTestDelphiPreproc.TestIfClosedByEndif;
begin
  var sSource       :=
    '{$IF Defined( FOO )}'#13#10 +
    '  Alpha'#13#10 +
    '{$ELSE}'#13#10 +
    '  Beta'#13#10 +
    '{$ENDIF}'#13#10 +
    'After'#13#10;
  Assert.AreEqual( 'Alpha After', SurvivingIdents( sSource, 'FOO' ), '$IF closed by $ENDIF, FOO defined' );
  Assert.AreEqual( 'Beta After', SurvivingIdents( sSource, '' ), '$IF closed by $ENDIF, FOO undefined' );
end;

procedure TTestDelphiPreproc.TestPredefinedSymbols;
begin
  var aWin64        := PredefinedSymbols( 'Win64' );
  Assert.IsTrue( MatchText( 'WIN64', aWin64 ), 'Win64 defines WIN64' );
  Assert.IsTrue( MatchText( 'CPUX64', aWin64 ), 'Win64 defines CPUX64' );
  Assert.IsTrue( MatchText( 'MSWINDOWS', aWin64 ), 'Win64 defines MSWINDOWS' );
  Assert.IsTrue( MatchText( 'UNICODE', aWin64 ), 'Win64 defines UNICODE' );
  Assert.IsTrue( MatchText( 'VER' + IntToStr( Trunc( CompilerVersion * 10 ) ), aWin64 ), 'the compiler''s VERnnn is defined' );
  Assert.IsFalse( MatchText( 'WIN32', aWin64 ), 'Win64 does not define WIN32' );

  var aWin32        := PredefinedSymbols( 'Win32' );
  Assert.IsTrue( MatchText( 'WIN32', aWin32 ), 'Win32 defines WIN32' );
  Assert.IsTrue( MatchText( 'CPUX86', aWin32 ), 'Win32 defines CPUX86' );
  Assert.IsFalse( MatchText( 'WIN64', aWin32 ), 'Win32 does not define WIN64' );

  for var sSymbol in TArray<string>.Create( 'WEAKREF', 'WEAKINTFREF', 'WEAK_NATIVEINT', 'MANAGED_RECORD' ) do
    Assert.IsTrue( MatchText( sSymbol, aWin64 ) and MatchText( sSymbol, aWin32 ), sSymbol + ' on both platforms' );
end;

procedure TTestDelphiPreproc.TestCompareFileName;
begin
  Assert.IsTrue( CompareFileName( 'C:\a\Unit1.pas', 'c:\A\UNIT1.PAS' ), 'same name, different case' );
  Assert.IsFalse( CompareFileName( 'C:\a\Unit1.pas', 'C:\a\Unit2.pas' ), 'different names' );
end;

procedure TTestDelphiPreproc.TestElseIfTakesOneBranch;
begin
  var sChain        :=
    '{$IF Defined( %s )}A' +
    '{$ELSEIF Defined( %s )}B' +
    '{$ELSE}C' +
    '{$ENDIF}D';
  Assert.AreEqual( 'A D', SurvivingIdents( Format( sChain, [ 'FOO', 'FOO' ] ), 'FOO' ), '$IF taken: $ELSEIF and $ELSE skipped' );
  Assert.AreEqual( 'B D', SurvivingIdents( Format( sChain, [ 'BAR', 'FOO' ] ), 'FOO' ), '$IF false, $ELSEIF true' );
  Assert.AreEqual( 'C D', SurvivingIdents( Format( sChain, [ 'BAR', 'BAZ' ] ), 'FOO' ), 'both false: the $ELSE branch' );
end;

procedure TTestDelphiPreproc.TestIfoptKeepsBothBranches;
begin
  Assert.AreEqual( 'A B C', SurvivingIdents( '{$IFOPT R+}A{$ELSE}B{$ENDIF}C', '' ), '$IFOPT R+ keeps both branches' );
  Assert.AreEqual( 'A B C', SurvivingIdents( '{$IFOPT I+}A{$ELSE}B{$ENDIF}C', '' ), '$IFOPT I+ keeps both branches' );
  Assert.AreEqual( 'A D', SurvivingIdents( '{$IFDEF NOPE}{$IFOPT R+}X{$ELSE}Y{$ENDIF}{$ELSE}A{$ENDIF}D', '' ),
    'an $IFOPT inside a skipped block stays skipped' );
end;

type
  /// <summary>An OnError handler that ignores the error, as the IDE features do.</summary>
  TIgnoreErrors = class
  public
    /// <summary>Ignores one error.</summary>
    /// <param name="Sender">The preprocessor.</param>
    /// <param name="Msg">The message.</param>
    /// <param name="Token">The token at fault.</param>
    procedure Ignore( Sender: TObject; const Msg: string; Token: TToken );
  end;

procedure TIgnoreErrors.Ignore( Sender: TObject; const Msg: string; Token: TToken );
begin
end;

/// <summary>Preprocesses the source with errors ignored and returns the surviving identifiers and the defines.</summary>
/// <param name="ASource">The source.</param>
/// <param name="Defines">Receives whether ABC and AB are defined afterwards, as "ABC AB" flags.</param>
/// <returns>The surviving <c>tkIdent</c> values joined with a space.</returns>
function IdentsIgnoringErrors( const ASource: string; out Defines: string ): string;
begin
  Result            := '';
  var oSink         := TIgnoreErrors.Create;
  var oPreprocessor := TDelphiPreprocessor.Create( 'test.pas', UTF8String( ASource ) );
  try
    oPreprocessor.OnError := oSink.Ignore;
    var iGuard      := 0;
    repeat
      var oToken    := oPreprocessor.GetToken( False );
      if oToken = nil then Break;
      if oToken.Kind = tkIdent then
        Result      := Trim( Result + ' ' + oToken.Value );
      Inc( iGuard );
    until iGuard > 10000;
    Defines         := BoolToStr( oPreprocessor.Defines.Contains( 'ABC' ), True ) + ' ' +
      BoolToStr( oPreprocessor.Defines.Contains( 'AB' ), True );
  finally
    oPreprocessor.Free;
    oSink.Free;
  end;
end;

procedure TTestDelphiPreproc.TestIfdefWithoutSymbolIsUndefined;
begin
  var sDefines      : string;
  Assert.AreEqual( 'Beta', IdentsIgnoringErrors( '{$IFDEF}'#13#10'Alpha;'#13#10'{$ENDIF}'#13#10'Beta;', sDefines ) );
  Assert.AreEqual( 'Alpha Beta', IdentsIgnoringErrors( '{$IFNDEF}'#13#10'Alpha;'#13#10'{$ENDIF}'#13#10'Beta;', sDefines ) );
end;

procedure TTestDelphiPreproc.TestUnterminatedDirectiveKeepsLastCharacter;
begin
  var sDefines      : string;
  IdentsIgnoringErrors( 'Alpha;'#13#10'{$DEFINE ABC', sDefines );
  Assert.AreEqual( 'True False', sDefines, 'ABC defined, AB not' );
end;

procedure TTestDelphiPreproc.TestUnknownConditionKeepsBothBranches;
const
  CONDITIONS: array[ 0..6 ] of string = ( 'NoSuchConst >= 24', 'NoSuchConst', 'SizeOf(Extended) > SizeOf(Double)', 'Declared(Foo)',
    'High(Integer) shl 2 > 4', 'CompilerVersion >=', 'SomeFlag and not Defined(FOO)' );
begin
  for var sCondition in CONDITIONS do
    Assert.AreEqual( 'A B C', SurvivingIdents( '{$IF ' + sCondition + '}A{$ELSE}B{$IFEND}C', '' ), sCondition );
  Assert.AreEqual( 'B C D E', SurvivingIdents( '{$IF Defined(NOPE)}A{$ELSEIF NoSuchConst > 1}B{$ELSEIF Defined(NOPE)}C{$ELSE}D{$ENDIF}E', '' ),
    'from the first branch that cannot be judged on, every branch is kept' );
end;

procedure TTestDelphiPreproc.TestUnknownOperandDoesNotHideAKnownAnswer;
begin
  Assert.AreEqual( 'B', SurvivingIdents( '{$IF Defined(FPC) and (FPC_VERSION > 3)}A{$ELSE}B{$ENDIF}', '' ), 'False and unknown' );
  Assert.AreEqual( 'B', SurvivingIdents( '{$IF (SizeOf(Pointer) = 8) and Defined(FPC)}A{$ELSE}B{$ENDIF}', '' ), 'unknown and False' );
  Assert.AreEqual( 'B', SurvivingIdents( '{$IF SomeFlag and Defined(FOO)}A{$ELSE}B{$ENDIF}', '' ), 'a bare name and False' );
  Assert.AreEqual( 'A', SurvivingIdents( '{$IF SomeFlag or Defined(FOO)}A{$ELSE}B{$ENDIF}', 'FOO' ), 'a bare name or True' );
  Assert.AreEqual( 'A', SurvivingIdents( '{$IF Defined(FOO) or (SizeOf(Pointer) = 8)}A{$ELSE}B{$ENDIF}', 'FOO' ), 'True or unknown' );
  Assert.AreEqual( 'A B', SurvivingIdents( '{$IF not Declared(X) and Defined(FOO)}A{$ELSE}B{$ENDIF}', 'FOO' ), 'not unknown stays unknown' );
  Assert.AreEqual( 'A B', SurvivingIdents( '{$IF MYFLAGS and 4 = 0}A{$ELSE}B{$ENDIF}', '' ), '( MYFLAGS and 4 ) = 0' );
  Assert.AreEqual( 'A B', SurvivingIdents( '{$IF FLAGS or 1 = 1}A{$ELSE}B{$ENDIF}', '' ), '( FLAGS or 1 ) = 1' );
  Assert.AreEqual( 'A', SurvivingIdents( '{$IF MYFLAGS and 0 = 0}A{$ELSE}B{$ENDIF}', '' ), 'an integer and 0 is 0' );
  Assert.AreEqual( 'A B', SurvivingIdents( '{$IF 1.5 * MYFLAGS = 0}A{$ELSE}B{$ENDIF}', '' ), 'unknown in a product' );
  Assert.AreEqual( 'A B', SurvivingIdents( '{$IF (FPC_VERSION > 3) and Defined(FPC)}A{$ELSE}B{$ENDIF}', '' ), 'True when the name is not declared' );
end;

procedure TTestDelphiPreproc.TestConditionsAsTheCompilerJudgesThem;
begin
  var sWrong        := '';
  var oConstants    := TTableConstants.Create;
  try
    for var sRow in COMPILER_TABLE do
    begin
      var sExpected := sRow.Substring( 0, 1 );
      if ( sExpected <> 'T' ) and ( sExpected <> 'F' ) then
        sExpected   := '?';
      var sJudged   := JudgedAs( sRow.Substring( 2 ), oConstants );
      if sJudged <> sExpected then
        sWrong      := sWrong + sLineBreak + sRow + '  judged ' + sJudged;
    end;
  finally
    oConstants.Free;
  end;
  Assert.AreEqual( '', sWrong );
end;

procedure TTestDelphiPreproc.TestConditionsWithoutTheirConstants;
begin
  var sWrong        := '';
  var iOpen         := 0;
  for var sRow in COMPILER_TABLE do
  begin
    var sJudged     := JudgedAs( sRow.Substring( 2 ), nil );
    if sJudged = '?' then
      Inc( iOpen )
    else if ( sRow.Chars[ 0 ] <> 'E' ) and ( sJudged <> sRow.Substring( 0, 1 ).ToUpper ) then // E: refused for FLAGS' type
      sWrong        := sWrong + sLineBreak + sRow + '  judged ' + sJudged;
  end;
  Assert.AreEqual( '', sWrong );
  Assert.IsTrue( iOpen < Length( COMPILER_TABLE ) * 3 div 4, 'conditions left open: ' + iOpen.ToString );
end;

initialization

  TDUnitX.RegisterTestFixture( TTestDelphiPreproc );

end.

