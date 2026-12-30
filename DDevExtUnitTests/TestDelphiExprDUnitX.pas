{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>DelphiExpr</c>, the expression-tree evaluator behind
/// <c>{$IF}</c> conditions.  Drives the arithmetic and boolean node classes directly
/// (literals, binary operators, int/float coercion, unary minus, the division-by-zero
/// error path, relational and boolean operators) and runs a few end-to-end
/// <c>TExpressionParser.Parse</c> cases.
/// </summary>
/// <remarks>
/// Converted from the retired console harness <c>TestDelphiExpr.pas</c>.  The legacy
/// harness folded "evaluation succeeded" and "value is right" into one condition; here
/// each is its own assertion, so a failure says which part broke.
/// </remarks>
unit TestDelphiExprDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the $IF expression nodes and parser.</summary>
  [ TestFixture ]
  TTestDelphiExpr = class
  public
    /// <summary>
    /// Proves integer, float and string literal nodes evaluate successfully to their own
    /// value with the matching value kind, which every operator node builds on.
    /// </summary>
    [ Test ]
    procedure TestConstants;
    /// <summary>
    /// Proves integer addition and multiplication stay integers, int plus float is
    /// promoted to float, and unary minus negates; a wrong promotion would make
    /// <c>{$IF CompilerVersion &gt;= 37.0}</c>-style comparisons misbehave.
    /// </summary>
    [ Test ]
    procedure TestArithmetic;
    /// <summary>
    /// Proves float division by zero is reported as a failed evaluation with an error
    /// message, not raised; the preprocessor runs inside the IDE, where an unhandled
    /// exception would surface to the user.
    /// </summary>
    [ Test ]
    procedure TestDivByZero;
    /// <summary>
    /// Proves the boolean constant, not, relational (&gt;, &lt;, =) and and/or nodes each
    /// give the right truth value, and that a successful evaluation leaves the error empty.
    /// </summary>
    [ Test ]
    procedure TestBooleanNodes;
    /// <summary>
    /// Proves the parser turns lexed text into a tree that evaluates correctly, including
    /// operator precedence (<c>10 - 4 * 2 = 2</c> holds only when <c>*</c> binds tighter).
    /// </summary>
    [ Test ]
    procedure TestParserEndToEnd;
    /// <summary>
    /// Proves a comparison of an integer with a float (<c>1 &lt; 2.5</c>) uses the float's value:
    /// the right operand's kind was tested on the left operand, so a float on the right of an
    /// integer read as 0 and <c>1 &lt; 2.5</c> came out False.
    /// </summary>
    [ Test ]
    procedure TestIntegerComparedWithFloat;
    /// <summary>Proves a unary plus does not negate: the Start Parameters condition 3 &lt; +5 was judged as 3 &lt;
    /// -5.</summary>
    [ Test ]
    procedure TestUnaryPlusKeepsTheSign;
    /// <summary>Proves a condition that ends after an operator raises the parsers own message, not an access violation: a
    /// Start Parameters macro that resolves to nothing leaves such a text.</summary>
    [ Test ]
    procedure TestConditionEndingAfterOperatorRaisesMessage;
    /// <summary>An integer division by zero used to raise EDivByZero out of the parser; it must be a message about the
    /// expression, like the floating-point one.</summary>
    [ Test ]
    procedure TestIntegerDivisionByZeroRaisesMessage;
    /// <summary>Proves True and False before and / or / xor are Boolean operands: they were read as arithmetic, so
    /// <c>False or 1 = 1</c> could not be evaluated.  And that another name there still raises the message naming it,
    /// instead of a mistyped Start Parameters condition quietly being false.</summary>
    [ Test ]
    procedure TestBooleanNameBeforeAndOr;
    /// <summary>Proves text left over after a complete condition raises a message: <c>1 = 1 ) or 2 = 3</c> was judged
    /// by its first half, and a <c>not</c> between two terms ended the condition quietly.</summary>
    [ Test ]
    procedure TestTextAfterTheConditionRaisesMessage;
    /// <summary>Proves a string compared with a number raises a message, whichever side it stands on: the string counted
    /// as 0, so <c>'abc' = 0</c> was true.</summary>
    [ Test ]
    procedure TestStringComparedWithNumberRaisesMessage;
    /// <summary>Proves <c>/</c> gives the true quotient: <c>7 / 2</c> was 3.  An exact one stays an integer, so a condition
    /// such as <c>6 / 2</c> can still stand alone.</summary>
    [ Test ]
    procedure TestDivisionOfIntegersIsExact;
    /// <summary>Proves <c>mod</c> of floats gives the remainder with the sign of the dividend; <c>7.5 mod 2</c> gave 0.75, the
    /// fraction of the quotient.</summary>
    [ Test ]
    procedure TestModOfFloatsIsTheRemainder;
    /// <summary>Proves a string counts as the text between its quotes: joined strings kept the inner quotes and never
    /// equalled the text.  The plain comparisons Start Parameters conditions use, with '' among them, are unchanged.</summary>
    [ Test ]
    procedure TestStringsAreComparedByTheirText;
    /// <summary>Proves an operator no string has raises a message, also when the other operand is a number: <c>-'a'</c> went
    /// on as <c>'a'</c>, and <c>'a' + 1</c> as 0.</summary>
    [ Test ]
    procedure TestInvalidOperationOnStringRaisesMessage;
    /// <summary>Proves the digit separator is read in a float as in an integer.</summary>
    [ Test ]
    procedure TestDigitSeparatorInFloat;
  end;

implementation

uses
  System.SysUtils, DelphiLexer, DelphiExpr;

/// <summary>Builds a literal arithmetic node.</summary>
/// <param name="AKind">Token kind of the literal (<c>tkInt</c>, <c>tkFloat</c> or <c>tkString</c>).</param>
/// <param name="AValue">Literal text as the lexer would supply it.</param>
/// <returns>A constant node holding the literal.</returns>
function Lit( AKind: TTokenKind; const AValue: string ): IExprNode;
begin
  Result            := TExprNodeConst.Create( AKind, AValue );
end;

/// <summary>Lexes, parses and evaluates a $IF-style boolean expression.</summary>
/// <param name="AExpression">Expression text, for example <c>5 &gt; 3</c>.</param>
/// <returns>The truth value the parser computes for AExpression.</returns>
function EvalExpr( const AExpression: string ): Boolean;
begin
  var oLexer        := TDelphiLexer.Create( 'expr', UTF8String( AExpression ) );
  try
    var oParser     := TExpressionParser.Create( oLexer );
    try
      Result        := oParser.Parse;
    finally
      oParser.Free;
    end;
  finally
    oLexer.Free;
  end;
end;

{ TTestDelphiExpr }

procedure TTestDelphiExpr.TestConstants;
var
  rValue            : TExprNodeValueRec;
begin
  Assert.IsTrue( Lit( tkInt, '42' ).GetValue( rValue ), 'int 42 evaluates' );
  Assert.AreEqual<TValueKind>( vkIsInt, rValue.Typ, 'int 42 kind' );
  Assert.AreEqual<Int64>( 42, rValue.ValueInt, 'int 42 value' );

  Assert.IsTrue( Lit( tkFloat, '3.5' ).GetValue( rValue ), 'float 3.5 evaluates' );
  Assert.AreEqual<TValueKind>( vkIsFloat, rValue.Typ, 'float 3.5 kind' );
  Assert.AreEqual( 3.5, rValue.ValueFloat, 1E-9, 'float 3.5 value' );

  Assert.IsTrue( Lit( tkString, 'abc' ).GetValue( rValue ), 'string abc evaluates' );
  Assert.AreEqual<TValueKind>( vkIsString, rValue.Typ, 'string abc kind' );
  Assert.AreEqual( 'abc', rValue.ValueStr, 'string abc value' );
end;

procedure TTestDelphiExpr.TestArithmetic;
var
  rValue            : TExprNodeValueRec;
begin
  var intfNode: IExprNode := TExprNodeBinOp.Create( tkPlus, '+', Lit( tkInt, '2' ), Lit( tkInt, '3' ) );
  Assert.IsTrue( intfNode.GetValue( rValue ), '2 + 3 evaluates' );
  Assert.AreEqual<TValueKind>( vkIsInt, rValue.Typ, '2 + 3 stays an integer' );
  Assert.AreEqual<Int64>( 5, rValue.ValueInt, '2 + 3 = 5' );

  intfNode          := TExprNodeBinOp.Create( tkMultiply, '*', Lit( tkInt, '4' ), Lit( tkInt, '5' ) );
  Assert.IsTrue( intfNode.GetValue( rValue ), '4 * 5 evaluates' );
  Assert.AreEqual<Int64>( 20, rValue.ValueInt, '4 * 5 = 20' );

  intfNode          := TExprNodeBinOp.Create( tkPlus, '+', Lit( tkInt, '2' ), Lit( tkFloat, '3.0' ) );
  Assert.IsTrue( intfNode.GetValue( rValue ), '2 + 3.0 evaluates' );
  Assert.AreEqual<TValueKind>( vkIsFloat, rValue.Typ, 'int + float is promoted to float' );
  Assert.AreEqual( 5.0, rValue.ValueFloat, 1E-9, '2 + 3.0 = 5.0' );

  intfNode          := TExprNodeUnaryMinus.Create( Lit( tkInt, '7' ) );
  Assert.IsTrue( intfNode.GetValue( rValue ), '-( 7 ) evaluates' );
  Assert.AreEqual<Int64>( -7, rValue.ValueInt, 'unary minus gives -7' );
end;

procedure TTestDelphiExpr.TestDivByZero;
var
  rValue            : TExprNodeValueRec;
begin
  var intfNode: IExprNode := TExprNodeBinOp.Create( tkDivide, '/', Lit( tkFloat, '1.0' ), Lit( tkFloat, '0.0' ) );
  Assert.IsFalse( intfNode.GetValue( rValue ), 'float / 0 reports failure' );
  Assert.AreNotEqual( '', rValue.Error, 'float / 0 carries an error message' );
end;

procedure TTestDelphiExpr.TestBooleanNodes;
begin
  var sError        := '';
  var intfNode: IBoolNode := TBoolNodeConst.Create( True );
  Assert.IsTrue( intfNode.GetValue( sError ), 'const True' );
  Assert.AreEqual( '', sError, 'const True leaves no error' );

  sError            := '';
  intfNode          := TBoolNodeConst.Create( False );
  Assert.IsFalse( intfNode.GetValue( sError ), 'const False' );

  sError            := '';
  intfNode          := TBoolNodeNot.Create( TBoolNodeConst.Create( True ) );
  Assert.IsFalse( intfNode.GetValue( sError ), 'not True = False' );

  sError            := '';
  intfNode          := TBoolNodeRelOp.Create( tkGreaterThan, '>', Lit( tkInt, '5' ), Lit( tkInt, '3' ) );
  Assert.IsTrue( intfNode.GetValue( sError ), '5 > 3 = True' );
  Assert.AreEqual( '', sError, '5 > 3 leaves no error' );

  sError            := '';
  intfNode          := TBoolNodeRelOp.Create( tkLessThan, '<', Lit( tkInt, '5' ), Lit( tkInt, '3' ) );
  Assert.IsFalse( intfNode.GetValue( sError ), '5 < 3 = False' );

  sError            := '';
  intfNode          := TBoolNodeRelOp.Create( tkEqual, '=', Lit( tkInt, '4' ), Lit( tkInt, '4' ) );
  Assert.IsTrue( intfNode.GetValue( sError ), '4 = 4 = True' );

  sError            := '';
  intfNode          := TBoolNodeOp.Create( tkI_And, 'and', TBoolNodeConst.Create( True ), TBoolNodeConst.Create( False ) );
  Assert.IsFalse( intfNode.GetValue( sError ), 'True and False = False' );

  sError            := '';
  intfNode          := TBoolNodeOp.Create( tkI_Or, 'or', TBoolNodeConst.Create( True ), TBoolNodeConst.Create( False ) );
  Assert.IsTrue( intfNode.GetValue( sError ), 'True or False = True' );
end;

procedure TTestDelphiExpr.TestParserEndToEnd;
begin
  Assert.IsTrue( EvalExpr( '5 > 3' ), '''5 > 3'' = True' );
  Assert.IsFalse( EvalExpr( '3 > 5' ), '''3 > 5'' = False' );
  Assert.IsTrue( EvalExpr( '1 + 2 = 3' ), '''1 + 2 = 3'' = True' );
  Assert.IsTrue( EvalExpr( '2 * 3 = 6' ), '''2 * 3 = 6'' = True' );
  Assert.IsTrue( EvalExpr( '10 - 4 * 2 = 2' ), '''10 - 4 * 2 = 2'' = True (precedence)' );
end;

procedure TTestDelphiExpr.TestIntegerComparedWithFloat;
begin
  Assert.IsTrue( EvalExpr( '1 < 2.5' ), '1 < 2.5' );
  Assert.IsTrue( EvalExpr( '3 < 3.5' ), '3 < 3.5' );
  Assert.IsFalse( EvalExpr( '3 = 3.5' ), '3 = 3.5 is false' );
  Assert.IsTrue( EvalExpr( '2.5 < 3' ), '2.5 < 3 (float on the left already worked)' );
end;

procedure TTestDelphiExpr.TestUnaryPlusKeepsTheSign;
begin
  Assert.IsTrue( EvalExpr( '3 < +5' ), '3 < +5' );
  Assert.IsFalse( EvalExpr( '3 < -5' ), '3 < -5' );
end;

procedure TTestDelphiExpr.TestConditionEndingAfterOperatorRaisesMessage;
begin
  for var sText in TArray<string>.Create( '5 <', '''a'' =', '1 +', '(' ) do
  begin
    var sMessage    := '';
    try
      EvalExpr( sText );
    except
      on E: Exception do
        sMessage    := E.Message;
    end;
    Assert.AreEqual( 'Unexpected end of file', sMessage, sText );
  end;
end;

procedure TTestDelphiExpr.TestIntegerDivisionByZeroRaisesMessage;
begin
  for var sText in TArray<string>.Create( '1 / 0 = 1', '1 mod 0 = 1' ) do
  begin
    var sMessage    := '';
    try
      EvalExpr( sText );
    except
      on E: Exception do
        sMessage    := E.ClassName + ': ' + E.Message;
    end;
    Assert.Contains( sMessage, 'division by zero' );
    Assert.DoesNotContain( sMessage, 'EDivByZero' );
  end;
end;

procedure TTestDelphiExpr.TestBooleanNameBeforeAndOr;
begin
  Assert.IsTrue( EvalExpr( 'False or 1 = 1' ), 'False or' );
  Assert.IsFalse( EvalExpr( 'True and 1 = 2' ), 'True and' );
  Assert.IsTrue( EvalExpr( 'true xor False' ), 'xor, any case' );
  var sMessage      := '';
  try
    EvalExpr( 'Debgu or 1 = 1' );
  except
    on E: Exception do
      sMessage      := E.Message;
  end;
  Assert.AreEqual( 'Unknown identifier Debgu', sMessage );
end;

procedure TTestDelphiExpr.TestTextAfterTheConditionRaisesMessage;
begin
  for var sText in TArray<string>.Create( '1 = 1 ) or 2 = 3', '( 1 = 1 ) )', '1 = 1 not 2 = 3' ) do
    Assert.WillRaise(
      procedure
      begin
        EvalExpr( sText );
      end, EExpressionError, sText );
  Assert.IsTrue( EvalExpr( '( ( 1 = 1 ) )' ), 'balanced' );
  Assert.IsTrue( EvalExpr( '( 1 = 1 ) and not ( 2 = 3 )' ), 'not after and' );
end;

procedure TTestDelphiExpr.TestStringComparedWithNumberRaisesMessage;
begin
  for var sText in TArray<string>.Create( '`abc` = 0', '0 = `abc`', '`5` < 6', '1.5 >= `1`', '`a` <> 1' ) do
    Assert.WillRaise(
      procedure
      begin
        EvalExpr( sText.Replace( '`', '''' ) );
      end, EExpressionError, sText );
  Assert.IsTrue( EvalExpr( '''a'' < ''b''' ), 'two strings' );
end;

procedure TTestDelphiExpr.TestDivisionOfIntegersIsExact;
begin
  Assert.IsTrue( EvalExpr( '7 / 2 = 3.5' ), '7 / 2 = 3.5' );
  Assert.IsFalse( EvalExpr( '7 / 2 = 3' ), '7 / 2 = 3' );
  Assert.IsTrue( EvalExpr( '0 - 7 / 2 = -3.5' ), '0 - 7 / 2 = -3.5' );
  Assert.IsTrue( EvalExpr( '6 / 2 = 3' ), '6 / 2 = 3' );
  Assert.IsTrue( EvalExpr( '6 / 2' ), '6 / 2 by itself' );
end;

procedure TTestDelphiExpr.TestModOfFloatsIsTheRemainder;
begin
  Assert.IsTrue( EvalExpr( '7.5 mod 2 = 1.5' ), '7.5 mod 2' );
  Assert.IsTrue( EvalExpr( '7 mod 2.5 = 2' ), '7 mod 2.5' );
  Assert.IsTrue( EvalExpr( '1 * ( 0 - 7.5 ) mod 2 = -1.5' ), '-7.5 mod 2' );
  Assert.IsTrue( EvalExpr( '7 mod 2 = 1' ), '7 mod 2' );
end;

procedure TTestDelphiExpr.TestStringsAreComparedByTheirText;
begin
  for var sTrue in TArray<string>.Create( '`a` + `b` = `ab`', '`a` + `` = `a`', '`a` < `a b`', '`It``s` = `It``s`', '`` = ``',
    '`abc` = `abc`', '`x` <> ``', '`` < `a`' ) do
    Assert.IsTrue( EvalExpr( sTrue.Replace( '`', '''' ) ), sTrue );
  for var sFalse in TArray<string>.Create( '`x` = ``', '`` = `x`', '`a` = `A`', '`` <> ``', '`` = ` `', '```` = ``' ) do
    Assert.IsFalse( EvalExpr( sFalse.Replace( '`', '''' ) ), sFalse );
end;

procedure TTestDelphiExpr.TestInvalidOperationOnStringRaisesMessage;
begin
  for var sText in TArray<string>.Create( '`a` = -`a`', '`a` = not `a`', '`a` - `b` = `a`', '`a` + 1 = 0', '1 + `a` = 1' ) do
    Assert.WillRaise(
      procedure
      begin
        EvalExpr( sText.Replace( '`', '''' ) );
      end, EExpressionError, sText );
end;

procedure TTestDelphiExpr.TestDigitSeparatorInFloat;
begin
  Assert.IsTrue( EvalExpr( '1_000.5 = 1000.5' ), 'float' );
  Assert.IsTrue( EvalExpr( '1_000 = 1000' ), 'integer' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDelphiExpr );

end.

