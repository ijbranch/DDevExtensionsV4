{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestDirectiveRulesDUnitX;

/// <summary>Tests of the directive rules the source scanners share: <c>DirectiveRules</c> and
/// <c>DelphiPreproc.JudgeDefinedCondition</c>.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The shared directive rules.</summary>
  [ TestFixture ]
  TTestDirectiveRules = class
  public
    /// <summary>Proves the name of a directive, or the symbol it tests, is read up to the first character no identifier
    /// holds, case kept, letters outside ASCII included, and that nothing is skipped in front.  Three scanners each had
    /// their own reader, one of which stopped at a letter outside ASCII.</summary>
    [ Test ]
    procedure LeadingIdentifier_IsTheWordAtTheStart;
    /// <summary>Proves an include is recognised after a space or a tab, as <c>I</c> or <c>INCLUDE</c> in any case
    /// and with either comment ending, and that the <c>{$I+}</c> / <c>{$I-}</c> switch ( also written
    /// <c>{$I -}</c> ), an include naming no file and other directives are not.  The Dependency Viewer missed a tab
    /// and the Uses Clause Manager took <c>{$I -}</c> for an include.</summary>
    [ Test ]
    procedure Include_OnlyADirectiveThatNamesAFile;
    /// <summary>Proves the <c>*</c> of <c>{$I *.inc}</c> becomes the name of the unit the directive stands in, as the
    /// compiler reads it, and that any other name is left alone.</summary>
    [ Test ]
    procedure IncludeName_StarIsTheUnit;
    /// <summary>Proves Defined() terms joined by and / or are judged, and/before/or, each <c>not</c> binding to its
    /// own term or group, <c>Defined (X)</c> with a space accepted.  The Unreachable Code Detector judged no condition with
    /// an and / or at all.</summary>
    [ Test ]
    procedure Condition_AndOrOfDefinedTerms;
    /// <summary>Proves a condition the defines alone cannot settle is reported as unknown: a bare name ( the compiler
    /// reads it as a constant, not a define; the Unreachable Code Detector took it for one ), a comparison,
    /// <c>Declared</c>, an empty condition; and that a true branch still wins over an
    /// unknown one.</summary>
    [ Test ]
    procedure Condition_UnknownWhenNotJudgeable;
  end;

implementation

uses
  System.SysUtils, System.TypInfo, DelphiExpr, DelphiPreproc, DirectiveRules;

/// <summary>The defines the condition tests use: A and B are defined, nothing else is.</summary>
/// <param name="AName">The symbol.</param>
/// <returns>True for A and B, in any case.</returns>
function AorB( const AName: string ): Boolean;
begin
  Result            := SameText( AName, 'A' ) or SameText( AName, 'B' );
end;

/// <summary>Fails unless a condition was judged as expected, naming both judgements.</summary>
/// <param name="AExpected">The judgement the condition must get.</param>
/// <param name="AJudged">The judgement it got.</param>
/// <param name="AMessage">What the condition shows.</param>
procedure AssertJudged( const AExpected, AJudged: TJudgement; const AMessage: string = '' );
begin
  Assert.AreEqual( GetEnumName( TypeInfo( TJudgement ), Ord( AExpected ) ), GetEnumName( TypeInfo( TJudgement ), Ord( AJudged ) ),
    AMessage );
end;

procedure TTestDirectiveRules.LeadingIdentifier_IsTheWordAtTheStart;
begin
  Assert.AreEqual( 'IFDEF', LeadingIdentifier( 'IFDEF MSWINDOWS}' ), False );
  Assert.AreEqual( 'I', LeadingIdentifier( 'I+}' ), False, 'a switch' );
  Assert.AreEqual( 'endif', LeadingIdentifier( 'endif}' ), False, 'the case is kept' );
  Assert.AreEqual( 'MY_DEFINE2', LeadingIdentifier( 'MY_DEFINE2// why' ), False, 'underscore and digit' );
  Assert.AreEqual( 'GR'#$00D6'SSE', LeadingIdentifier( 'GR'#$00D6'SSE}' ), False, 'a letter outside ASCII' );
  Assert.AreEqual( '', LeadingIdentifier( ' IFDEF X' ), False, 'a blank in front is not skipped' );
  Assert.AreEqual( '', LeadingIdentifier( '' ), False );
end;

procedure TTestDirectiveRules.Include_OnlyADirectiveThatNamesAFile;
begin
  Assert.IsTrue( IsIncludeDirectiveText( 'I Common.inc}' ), 'space' );
  Assert.IsTrue( IsIncludeDirectiveText( 'I'#9'Common.inc}' ), 'tab' );
  Assert.IsTrue( IsIncludeDirectiveText( 'i Common.inc*)' ), 'lower case, (*$ *) comment' );
  Assert.IsTrue( IsIncludeDirectiveText( 'INCLUDE ''My File.inc''' ), 'INCLUDE, quoted name, no closing brace' );
  Assert.IsTrue( IsIncludeDirectiveText( '  include Common.inc  }' ), 'leading and trailing space' );
  Assert.IsTrue( IsIncludeDirectiveText( 'I *.inc}' ), 'the unit''s own name' );
  Assert.IsFalse( IsIncludeDirectiveText( 'I *}' ), 'a star alone' );
  Assert.IsFalse( IsIncludeDirectiveText( 'I+}' ), '{$I+}' );
  Assert.IsFalse( IsIncludeDirectiveText( 'I-}' ), '{$I-}' );
  Assert.IsFalse( IsIncludeDirectiveText( 'I -}' ), '{$I -}' );
  Assert.IsFalse( IsIncludeDirectiveText( 'I}' ), '{$I} names no file' );
  Assert.IsFalse( IsIncludeDirectiveText( 'INCLUDE }' ), '{$INCLUDE } names no file' );
  Assert.IsFalse( IsIncludeDirectiveText( 'IFDEF Common}' ), 'another directive' );
  Assert.IsFalse( IsIncludeDirectiveText( 'IMPLICITBUILD OFF}' ), 'a longer name starting with I' );
end;

procedure TTestDirectiveRules.Condition_AndOrOfDefinedTerms;
begin
  AssertJudged( jgTrue, JudgeDefinedCondition( 'Defined(A)', AorB ) );
  AssertJudged( jgFalse, JudgeDefinedCondition( 'Defined(C)', AorB ) );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'defined( a ) and DEFINED(B)', AorB ), 'and, any case' );
  AssertJudged( jgFalse, JudgeDefinedCondition( 'Defined(A) and Defined(C)', AorB ) );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'Defined(C) or Defined(B)', AorB ), 'or' );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'Defined(C) and Defined(A) or Defined(B)', AorB ), 'and before or' );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'not Defined(C) and Defined(A)', AorB ), 'not binds to its term' );
  AssertJudged( jgFalse, JudgeDefinedCondition( 'not Defined(A)', AorB ) );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'Defined (A)', AorB ), 'a space before the parenthesis' );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'True', AorB ) );
  AssertJudged( jgFalse, JudgeDefinedCondition( 'False or Defined(C)', AorB ) );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'Defined(A) and (Defined(B) or Defined(C))', AorB ), 'grouping' );
  AssertJudged( jgTrue, JudgeDefinedCondition( '(CompilerVersion >= 36) or Defined(A)', AorB ), 'a comparison beside it' );
  AssertJudged( jgFalse, JudgeDefinedCondition( 'not (Defined(A) or Defined(C))', AorB ), 'not before a group' );
end;

procedure TTestDirectiveRules.Condition_UnknownWhenNotJudgeable;
begin
  AssertJudged( jgUnknown, JudgeDefinedCondition( 'A', AorB ), 'a bare name is a constant to the compiler' );
  AssertJudged( jgUnknown, JudgeDefinedCondition( 'CompilerVersion >= 36', AorB ) );
  AssertJudged( jgUnknown, JudgeDefinedCondition( 'Declared(A)', AorB ) );
  AssertJudged( jgUnknown, JudgeDefinedCondition( '  ', AorB ) );
  AssertJudged( jgUnknown, JudgeDefinedCondition( 'Defined(A', AorB ), 'unclosed' );
  AssertJudged( jgUnknown, JudgeDefinedCondition( 'Defined(A) and X', AorB ), 'and with an unknown term' );
  // Text being typed, or no condition at all: not judged, and nothing raised
  for var sText in TArray<string>.Create( 'Defined(A) ''x', '''', '#', '$', '?', '1 / 0 = 1', '99999999999999999999 > 1',
    'Defined()', 'Defined(A, B)', 'and', ')', '$FFFFFFFFFFFFFFFFFFFF = 1' ) do
    AssertJudged( jgUnknown, JudgeDefinedCondition( sText, AorB ), sText );
  AssertJudged( jgFalse, JudgeDefinedCondition( 'Defined(C) and X', AorB ), 'a false term settles an and' );
  AssertJudged( jgTrue, JudgeDefinedCondition( 'X or Defined(A)', AorB ), 'a true branch settles an or' );
  AssertJudged( jgFalse, JudgeDefinedCondition( '(CompilerVersion >= 36) and Defined(C)', AorB ), 'the compiler''s own constant is declared' );
  AssertJudged( jgUnknown, JudgeDefinedCondition( '(X >= 36) and Defined(C)', AorB ), 'True to the compiler if X is not declared' );
end;

procedure TTestDirectiveRules.IncludeName_StarIsTheUnit;
begin
  Assert.AreEqual( 'My.Unit1.inc', ExpandIncludeName( '*.inc', 'C:\x\My.Unit1.pas' ), False );
  Assert.AreEqual( 'Common.inc', ExpandIncludeName( 'Common.inc', 'C:\x\Unit1.pas' ), False );
  Assert.AreEqual( '*.inc', ExpandIncludeName( '*.inc', '' ), False, 'no file to take the name from' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDirectiveRules );

end.
