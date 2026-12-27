{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestPathListMovesDUnitX;

/// <summary>Tests for <c>PathListMoves</c>, the moves of the IDE Path Sorter's selected entries.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Rows are written as letters: upper case selected, lower case not.</summary>
  [ TestFixture ]
  TTestPathListMoves = class
  public
    /// <summary>Proves every selected row moves, in its order and still selected, for each move; rows already at
    /// that end stay.  Only the focused row moved, selected or not.</summary>
    /// <param name="ARows">The rows before.</param>
    /// <param name="AMove">The move's ordinal.</param>
    /// <param name="AExpected">The rows after.</param>
    [ Test ]
    [ NamedTestCase( 'Up, one', 'abC,0,aCb' ) ]
    [ NamedTestCase( 'Up, several', 'aBcDE,0,BaDEc' ) ]
    [ NamedTestCase( 'Up, first already there', 'AbC,0,ACb' ) ]
    [ NamedTestCase( 'Down, several', 'ABcDe,1,cABeD' ) ]
    [ NamedTestCase( 'Down, last already there', 'AbC,1,bAC' ) ]
    [ NamedTestCase( 'Top', 'aBcD,2,BDac' ) ]
    [ NamedTestCase( 'Bottom', 'AbCd,3,bdAC' ) ]
    procedure SelectedRowsMove( const ARows: string; AMove: Integer; const AExpected: string );
    /// <summary>Proves a move is offered only when it would change the order: never with nothing selected, which is
    /// how the panel opens, nor for rows already at that end.</summary>
    /// <param name="ARows">The rows.</param>
    /// <param name="ACanUp">Expected for Up and Top.</param>
    /// <param name="ACanDown">Expected for Down and Bottom.</param>
    [ Test ]
    [ NamedTestCase( 'Nothing selected', 'abc,False,False' ) ]
    [ NamedTestCase( 'All selected', 'ABC,False,False' ) ]
    [ NamedTestCase( 'First', 'Abc,False,True' ) ]
    [ NamedTestCase( 'Last', 'abC,True,False' ) ]
    [ NamedTestCase( 'Middle', 'aBc,True,True' ) ]
    [ NamedTestCase( 'Both ends', 'AbC,True,True' ) ]
    [ NamedTestCase( 'Empty', ',False,False' ) ]
    procedure MoveOfferedOnlyWhenItChangesTheOrder( const ARows: string; ACanUp, ACanDown: Boolean );
  end;

implementation

uses
  System.SysUtils, System.Character, PathListMoves;

/// <summary>Turns letters into rows.</summary>
/// <param name="AText">One letter a row, upper case for a selected one.</param>
/// <returns>The rows.</returns>
function Rows( const AText: string ): TArray<TPathRow>;
begin
  SetLength( Result, Length( AText ) );
  for var I := 0 to High( Result ) do
  begin
    Result[ I ].Text := AText.Chars[ I ];
    Result[ I ].Selected := AText.Chars[ I ].IsUpper;
  end;
end;

/// <summary>Turns rows back into letters, from their text and their selection separately.</summary>
/// <param name="ARows">The rows.</param>
/// <returns>One letter a row.</returns>
function Letters( const ARows: TArray<TPathRow> ): string;
begin
  Result            := '';
  for var Row in ARows do
    if Row.Selected then
      Result        := Result + Row.Text.ToUpper
    else
      Result        := Result + Row.Text.ToLower;
end;

procedure TTestPathListMoves.SelectedRowsMove( const ARows: string; AMove: Integer; const AExpected: string );
begin
  Assert.AreEqual( AExpected, Letters( MoveSelectedRows( Rows( ARows ), TPathListMove( AMove ) ) ), False );
end;

procedure TTestPathListMoves.MoveOfferedOnlyWhenItChangesTheOrder( const ARows: string; ACanUp, ACanDown: Boolean );
begin
  var Before        := Rows( ARows );
  for var Move := Low( TPathListMove ) to High( TPathListMove ) do
  begin
    var Expected    := ACanDown;
    if Move in [ plmUp, plmTop ] then
      Expected      := ACanUp;
    Assert.AreEqual( Expected, CanMoveSelectedRows( Before, Move ), 'move ' + IntToStr( Ord( Move ) ) );
    // Offered exactly when the move does something
    Assert.AreEqual( Expected, Letters( MoveSelectedRows( Before, Move ) ) <> ARows, 'effect of ' + IntToStr( Ord( Move ) ) );
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestPathListMoves );

end.
