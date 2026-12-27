{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestConditionalTokensDUnitX;

/// <summary>Tests of <c>ConditionalTokens</c>: which tokens each combination of conditions selects, and how many
/// combinations there are.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The combinations a source can be compiled in.</summary>
  [ TestFixture ]
  TTestConditionalTokens = class
  public
    /// <summary>Blocks that ask the same question in any of its spellings get the same answer; different questions are
    /// combined.</summary>
    [ Test ]
    procedure SameQuestion_GetsOneAnswer;
    /// <summary>After something that can change the answer, the same words are another question: taking it for the same one
    /// left out what the compiler sees.</summary>
    [ Test ]
    procedure ChangedSymbol_IsAnotherQuestion;
    /// <summary>One branch of a chain is taken at most, an <c>{$ELSE}</c> when no other is, and a block in a branch left out
    /// asks nothing.</summary>
    [ Test ]
    procedure ChainsAndNesting_TakeOneBranch;
    /// <summary>The places where the branches of an undecided block start, and where it ends.</summary>
    [ Test ]
    procedure OpenBlock_GivesItsBranches;
    /// <summary>A question keeps its name when tokens without a directive come or go before it, and what is left out as
    /// irrelevant still counts: otherwise the same block in a text before and after an edit looked like two.</summary>
    [ Test ]
    procedure Questions_AreTheSameInAnEditedText;
    /// <summary>Only a name that a used unit may declare makes an answer depend on the units; a symbol, the compiler's version
    /// and a size do not.</summary>
    [ Test ]
    procedure AsksForDeclarations_KnowsWhatAUnitMayAnswer;
    /// <summary>The walk stops at its maximum and says so; it does not when the maximum is just enough.</summary>
    [ Test ]
    procedure Walk_StopsAtItsMaximum;
  end;

implementation

uses
  System.SysUtils, System.Generics.Collections, DelphiLexer, ConditionalTokens;

/// <summary>What each combination selects, in the order of the walk ( a true answer first ).</summary>
/// <param name="ASource">The source.</param>
/// <param name="AMaximum">The most sets of choices.</param>
/// <param name="ATooMany">Receives whether the walk stopped there.</param>
/// <returns>The tokens of each combination run together, separated by "|".</returns>
function Combinations( const ASource: string; AMaximum: Integer; out ATooMany: Boolean ): string;
var
  Token             : TToken;
begin
  Result            := '';
  var aTokens       : TArray<TToken> := nil;
  var oConditional  : TConditionalTokens := nil;
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( ASource ) );
  var oSelected     := TList<TToken>.Create;
  var oOpen         := TList<TOpenBlock>.Create;
  var oWalk         := TConditionWalk.Create( AMaximum );
  try
    while oLexer.NextToken( Token ) do
      aTokens       := aTokens + [ Token ];
    oConditional    := TConditionalTokens.Create( aTokens, False );
    var sKey: string;
    repeat
      oConditional.Select( oWalk.Choices, oSelected, oOpen );
      sKey          := '';
      if oOpen.Count > 0 then
        sKey        := oOpen[ 0 ].Key
      else
      begin
        for Token in oSelected do
          Result    := Result + Token.Value;
        Result      := Result + '|';
      end;
    until not oWalk.Next( sKey );
    ATooMany        := oWalk.TooMany;
  finally
    oConditional.Free;
    oWalk.Free;
    oOpen.Free;
    oSelected.Free;
    oLexer.Free;
  end;
end;

/// <summary>Asserts what the combinations of a source select.</summary>
/// <param name="ASource">The source.</param>
/// <param name="AExpected">The tokens of each, separated by "|".</param>
procedure CheckCombinations( const ASource, AExpected: string );
var
  bTooMany          : Boolean;
begin
  Assert.AreEqual( AExpected, Combinations( ASource, 100, bTooMany ), False, ASource );
  Assert.IsFalse( bTooMany, ASource );
end;

{ TTestConditionalTokens }

procedure TTestConditionalTokens.SameQuestion_GetsOneAnswer;
begin
  for var sSecond in [ '{$IFDEF X}b{$ELSE}c{$ENDIF}', '{$IFNDEF x}c{$ELSE}b{$ENDIF}', '(*$ifdef X *)b(*$else*)c(*$endif*)',
      '{$IF Defined( X )}b{$ELSE}c{$IFEND}', '{$IF not Defined(X)}c{$ELSE}b{$IFEND}' ] do
    CheckCombinations( '{$IFDEF X}a{$ENDIF}' + sSecond, 'ab|c|' );
  CheckCombinations( '{$IF V > 3}a{$IFEND}{$IF V>3}b{$IFEND}', 'ab||' );
  CheckCombinations( '{$IFDEF X}a{$ENDIF}{$IFDEF Y}b{$ENDIF}', 'ab|a|b||' );
  CheckCombinations( '{$IFDEF X}a{$ENDIF}{$IF X}b{$IFEND}', 'ab|a|b||' ); // a constant X is no symbol X
end;

procedure TTestConditionalTokens.ChangedSymbol_IsAnotherQuestion;
begin
  for var sBetween in [ '{$DEFINE X}', '{$UNDEF X}', '{$I Settings.inc}' ] do
    CheckCombinations( '{$IFDEF X}a{$ENDIF}' + sBetween + '{$IFDEF X}b{$ENDIF}', 'ab|a|b||' );
  CheckCombinations( '{$IFDEF X}a{$ENDIF}{$DEFINE Y}{$IFDEF X}b{$ENDIF}', 'ab||' );
  CheckCombinations( '{$IF Declared( T )}a{$IFEND} {$IF Declared( T )}b{$IFEND}', 'ab|a|b||' );
  CheckCombinations( '{$IFOPT C+}a{$ENDIF}{$IFOPT C+}b{$ENDIF}', 'ab|a|b||' );
end;

procedure TTestConditionalTokens.ChainsAndNesting_TakeOneBranch;
begin
  CheckCombinations( '{$IF V > 3}a{$ELSEIF V > 2}b{$ELSE}c{$IFEND}d', 'ad|bd|cd|' );
  CheckCombinations( '{$IFDEF X}a{$IFDEF Y}b{$ENDIF}{$ELSE}c{$ENDIF}', 'ab|a|c|' );
  CheckCombinations( '{$IFDEF X}{$IFNDEF X}a{$ELSE}b{$ENDIF}{$ENDIF}', 'b||' );
  CheckCombinations( '{$ENDIF}a{$ELSE}b{$IFDEF X}c', 'abc|ab|' ); // ends without a start, and the other way round
end;

procedure TTestConditionalTokens.OpenBlock_GivesItsBranches;
var
  Token             : TToken;
begin
  var aTokens       : TArray<TToken> := nil;
  var oConditional  : TConditionalTokens := nil;
  var oLexer        := TDelphiLexer.Create( '', 'a {$IFDEF X} b c {$ELSE} d {$ENDIF} {$IFDEF X} {$IFDEF Y} e {$ENDIF} {$ENDIF} f' );
  var oSelected     := TList<TToken>.Create;
  var oOpen         := TList<TOpenBlock>.Create;
  var oChoices      := TConditionChoices.Create;
  try
    while oLexer.NextToken( Token ) do
      aTokens       := aTokens + [ Token ];
    oConditional    := TConditionalTokens.Create( aTokens, False );
    oConditional.Select( oChoices, oSelected, oOpen );
    Assert.AreEqual<Integer>( 6, oSelected.Count, 'every branch' );
    Assert.AreEqual<Integer>( 3, oOpen.Count );
    Assert.AreEqual<Integer>( 3, Length( oOpen[ 0 ].Bounds ) );
    Assert.AreEqual<Integer>( 1, oOpen[ 0 ].Bounds[ 0 ], 'b' );
    Assert.AreEqual<Integer>( 3, oOpen[ 0 ].Bounds[ 1 ], 'd' );
    Assert.AreEqual<Integer>( 4, oOpen[ 0 ].Bounds[ 2 ], 'after d' );
    Assert.AreEqual( oOpen[ 0 ].Key, oOpen[ 1 ].Key );
    Assert.AreEqual<Integer>( 2, Length( oOpen[ 1 ].Bounds ) );

    oChoices.Add( oOpen[ 0 ].Key, True );
    oConditional.Select( oChoices, oSelected, oOpen );
    Assert.AreEqual<Integer>( 5, oSelected.Count, 'without d' );
    Assert.AreEqual<Integer>( 1, oOpen.Count, 'Y is still open' );
    Assert.AreEqual<Integer>( 3, oOpen[ 0 ].Bounds[ 0 ], 'e' );
  finally
    oConditional.Free;
    oChoices.Free;
    oOpen.Free;
    oSelected.Free;
    oLexer.Free;
  end;
end;

procedure TTestConditionalTokens.Questions_AreTheSameInAnEditedText;

  // The questions of the blocks in a text, and its tokens.  Those that hold "skip" are left out as irrelevant.
  function Questions( const ASource: string ): string;
  var
    Token           : TToken;
  begin
    Result          := '';
    var aTokens: TArray<TToken> := nil;
    var aRelevant: TArray<Boolean> := nil;
    var oConditional: TConditionalTokens := nil;
    var oLexer      := TDelphiLexer.Create( '', UTF8Encode( ASource ) );
    var oSelected   := TList<TToken>.Create;
    var oOpen       := TList<TOpenBlock>.Create;
    var oChoices    := TConditionChoices.Create;
    try
      while oLexer.NextToken( Token ) do
      begin
        aTokens     := aTokens + [ Token ];
        aRelevant   := aRelevant + [ not Token.Value.Contains( 'skip' ) ];
      end;
      oConditional  := TConditionalTokens.Create( aTokens, False, aRelevant );
      oConditional.Select( oChoices, oSelected, oOpen );
      for var rBlock in oOpen do
        Result      := Result + rBlock.Key + '|';
      for Token in oSelected do
        Result      := Result + Token.Value;
    finally
      oConditional.Free;
      oChoices.Free;
      oOpen.Free;
      oSelected.Free;
      oLexer.Free;
    end;
  end;

const
  BLOCKS            = '{$IFOPT D+} b {$ENDIF} {$IF Declared( T )} c {$IFEND} {$IFDEF X} d {$ENDIF}';
begin
  Assert.AreEqual( Questions( BLOCKS ), Questions( 'skip skip ' + BLOCKS.Replace( ' c ', ' skip c ' ) ), 'tokens in front and between' );
  Assert.AreNotEqual( Questions( BLOCKS ), Questions( '{$DEFINE X skip} ' + BLOCKS ), 'a directive left out still counts' );
  Assert.AreEqual( 'DEFINED(X)#1|d', Questions( '{$UNDEF X skip} {$IFDEF X} d {$ENDIF}' ) );
end;

procedure TTestConditionalTokens.AsksForDeclarations_KnowsWhatAUnitMayAnswer;
begin
  for var sDirective in [ '{$IF Declared( TFoo )}', '{$IF FooVersion > 3}', '(*$elseif not Defined( X ) and declared(T)*)',
      '{$IF SizeOf( TFoo ) = 4}' ] do
    Assert.IsTrue( AsksForDeclarations( sDirective ), sDirective );
  for var sDirective in [ '{$IFDEF Foo}', '{$IFOPT D+}', '{$ENDIF}', '{$DEFINE Foo}', '{$IF Defined( Foo ) or not Defined(Bar)}',
      '{$IF ( CompilerVersion >= 23.0 ) and ( SizeOf( Pointer ) = 8 )}', '{$ELSEIF RTLVersion > $20}' ] do
    Assert.IsFalse( AsksForDeclarations( sDirective ), sDirective );
end;

procedure TTestConditionalTokens.Walk_StopsAtItsMaximum;
const
  SOURCE            = '{$IFDEF X}a{$ENDIF}{$IFDEF Y}b{$ENDIF}'; // 4 combinations, 7 sets of choices
var
  bTooMany          : Boolean;
begin
  Assert.AreEqual( 'ab|a|b||', Combinations( SOURCE, 7, bTooMany ) );
  Assert.IsFalse( bTooMany, 'just enough' );
  Assert.AreEqual( 'ab|a|b|', Combinations( SOURCE, 6, bTooMany ) );
  Assert.IsTrue( bTooMany, 'one too few' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestConditionalTokens );

end.
