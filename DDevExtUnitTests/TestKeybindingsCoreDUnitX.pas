{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>KeybindingsCore</c>: which lines Tab and Move Line/Block act on, and that a move gives
/// exactly the text the lines give when they change places.
/// </summary>
unit TestKeybindingsCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising <c>KeybindingsCore</c>.</summary>
  [ TestFixture ]
  TTestKeybindingsCore = class
  private
    /// <summary>Moves a block as the editor does, with the steps of an edit writer.</summary>
    /// <param name="ASource">The text.</param>
    /// <param name="AFirstRow">The block's first row.</param>
    /// <param name="ALastRow">The block's last row.</param>
    /// <param name="ADown">True to move down.</param>
    /// <returns>The text after the move.</returns>
    function Moved( const ASource: UTF8String; AFirstRow, ALastRow: Integer; ADown: Boolean ): UTF8String;
    /// <summary>Checks a move in a text of five different lines, the last without a break, for each kind of break.</summary>
    /// <param name="AFirstRow">The block's first row.</param>
    /// <param name="ALastRow">The block's last row.</param>
    /// <param name="ADown">True to move down.</param>
    /// <param name="AOrder">The lines' old numbers in their new order.</param>
    procedure CheckOrder( AFirstRow, ALastRow: Integer; ADown: Boolean; const AOrder: TArray<Integer> );
  public
    /// <summary>Proves that, with Persistent Blocks on, a key leaves a block alone once the caret is off its rows: Move
    /// Line/Block moved lines the user was not looking at, and left the caret's line where it was.</summary>
    [ Test ]
    procedure TestPersistentBlockOnlyWithCaretOnIt;
    /// <summary>Proves the first line does not move up and the last takes no part in any move, and that the lines beside
    /// them do move.</summary>
    [ Test ]
    procedure TestFirstAndLastLineStay;
    /// <summary>Proves one line and a block of lines change places with the line beside them, up and down, the first line
    /// of the text included, with CRLF, LF and CR breaks and with letters of more than one byte.</summary>
    [ Test ]
    procedure TestMoveSwapsWithTheLineBeside;
    /// <summary>Proves every line keeps its own break when a text mixes them, and that empty lines move too.</summary>
    [ Test ]
    procedure TestEachLineKeepsItsBreak;
    /// <summary>Proves only the line beside the block is rewritten: the block's bytes were deleted and inserted again,
    /// which gave the breakpoints on them no line to stay with.</summary>
    [ Test ]
    procedure TestOnlyTheLineBesideIsRewritten;
    /// <summary>Proves a text with fewer lines than the move needs is left alone.</summary>
    [ Test ]
    procedure TestMissingLinesMoveNothing;
    /// <summary>Proves a fold is in the way when the move would part its heading from its hidden lines, or put a line
    /// among them: a collapsed method lost its heading, or swallowed the moved line out of sight.</summary>
    [ Test ]
    procedure TestTornFoldIsInTheWay;
    /// <summary>Proves a fold that moves whole with the block, or is not touched at all, is not in the way, nor is
    /// anything when the IDE cannot tell which lines are hidden.</summary>
    [ Test ]
    procedure TestWholeFoldIsNotInTheWay;
    /// <summary>Proves the line beside the block is put in at the end of the line above its new place, as Enter does it:
    /// put in at the start of the line below, the IDE left the red dot of a breakpoint behind.  At the top
    /// of the text, or where the breaks differ, it still goes in at that start.</summary>
    [ Test ]
    procedure TestPutInAtTheEndOfTheLineAbove;
    /// <summary>Proves where each line is after a move, for the breakpoints put back there.</summary>
    [ Test ]
    procedure TestRowAfterMove;
    /// <summary>Proves a breakpoint waits on the nearest line without one, inside the text, or not at all.</summary>
    [ Test ]
    procedure TestWaitingRow;
    /// <summary>Proves a breakpoint is taken for the file's own by the IDE's rules: one kept by its bare name, or from a
    /// folder since moved, would else be deleted with its line; one of another file of that name must be left alone.</summary>
    [ Test ]
    procedure TestBreakpointOfFile;
  end;

implementation

uses
  System.SysUtils, KeybindingsCore;

/// <summary>Tells the rows of one fold that are hidden: all but its heading.</summary>
/// <param name="AHeading">The heading's row, which stays in sight.</param>
/// <param name="ALast">The last hidden row.</param>
/// <returns>The test.</returns>
function Fold( const AHeading, ALast: Integer ): TFunc<Integer, Boolean>;
begin
  Result            :=
    function( ARow: Integer ): Boolean
    begin
      Result        := ( ARow > AHeading ) and ( ARow <= ALast );
    end;
end;

function TTestKeybindingsCore.Moved( const ASource: UTF8String; AFirstRow, ALastRow: Integer; ADown: Boolean ): UTF8String;
begin
  var rPlan         : TLineMovePlan;
  Assert.IsTrue( PlanLineMove( ASource, AFirstRow, ALastRow, ADown, rPlan ), 'planned' );
  var sAfter        : UTF8String := '';
  var iAt           := 0;
  WriteLineMove( rPlan, Length( ASource ),
    procedure( AOffset: Integer )
    begin
      Assert.IsTrue( AOffset >= iAt, 'a writer only goes forward' );
      sAfter        := sAfter + Copy( ASource, iAt + 1, AOffset - iAt );
      iAt           := AOffset;
    end,
    procedure( AOffset: Integer )
    begin
      Assert.IsTrue( AOffset >= iAt, 'a writer only goes forward' );
      iAt           := AOffset;
    end,
    procedure( AText: UTF8String )
    begin
      sAfter        := sAfter + AText;
    end );
  Result            := sAfter;
end;

procedure TTestKeybindingsCore.CheckOrder( AFirstRow, ALastRow: Integer; ADown: Boolean; const AOrder: TArray<Integer> );
begin
  for var sBreak in TArray<string>.Create( #13#10, #10, #13 ) do
  begin
    var saLines     := TArray<string>.Create( 'one' + sBreak, '  zw'#$00F6'lf '#$20AC + sBreak, sBreak, #9'four' + sBreak,
      'end.' );
    var sAfter      := '';
    for var iLine in AOrder do
      sAfter        := sAfter + saLines[ iLine - 1 ];
    Assert.AreEqual( sAfter, UTF8ToString( Moved( UTF8Encode( string.Join( '', saLines ) ), AFirstRow, ALastRow, ADown ) ),
      Format( '%d-%d, break $%x', [ AFirstRow, ALastRow, Ord( sBreak[ 1 ] ) ] ) );
  end;
end;

procedure TTestKeybindingsCore.TestPersistentBlockOnlyWithCaretOnIt;
begin
  Assert.IsFalse( KeyActsOnBlock( 400, 5, 10, 20, 8, True ), 'below it' );
  Assert.IsFalse( KeyActsOnBlock( 9, 5, 10, 20, 8, True ), 'above it' );
  Assert.IsTrue( KeyActsOnBlock( 10, 5, 10, 20, 8, True ), 'first row' );
  Assert.IsTrue( KeyActsOnBlock( 20, 30, 10, 20, 8, True ), 'last row' );
  Assert.IsFalse( KeyActsOnBlock( 20, 30, 10, 20, 1, True ), 'in the line below a block of whole lines' );
  Assert.IsTrue( KeyActsOnBlock( 20, 1, 10, 20, 1, True ), 'at the end of a block of whole lines' );
  Assert.IsTrue( KeyActsOnBlock( 19, 30, 10, 20, 1, True ), 'on the last of the whole lines' );
  Assert.IsTrue( KeyActsOnBlock( 400, 5, 10, 20, 8, False ), 'option off' );
end;

procedure TTestKeybindingsCore.TestFirstAndLastLineStay;
begin
  Assert.IsFalse( LineMoveAllowed( 1, 1, 5, False ), 'first line up' );
  Assert.IsTrue( LineMoveAllowed( 2, 4, 5, False ), 'up to the top' );
  Assert.IsFalse( LineMoveAllowed( 5, 5, 5, False ), 'last line up' );
  Assert.IsFalse( LineMoveAllowed( 5, 5, 5, True ), 'last line down' );
  Assert.IsFalse( LineMoveAllowed( 1, 4, 5, True ), 'below the last line' );
  Assert.IsTrue( LineMoveAllowed( 1, 3, 5, True ), 'down to the line before the last' );
end;

procedure TTestKeybindingsCore.TestMoveSwapsWithTheLineBeside;
begin
  CheckOrder( 1, 1, True, [ 2, 1, 3, 4, 5 ] );
  CheckOrder( 2, 2, True, [ 1, 3, 2, 4, 5 ] );
  CheckOrder( 1, 3, True, [ 4, 1, 2, 3, 5 ] );
  CheckOrder( 2, 2, False, [ 2, 1, 3, 4, 5 ] );
  CheckOrder( 2, 4, False, [ 2, 3, 4, 1, 5 ] );
  CheckOrder( 4, 4, False, [ 1, 2, 4, 3, 5 ] );
end;

procedure TTestKeybindingsCore.TestEachLineKeepsItsBreak;
begin
  Assert.AreEqual( 'b'#10'a'#13#10#13'd', string( Moved( 'a'#13#10'b'#10#13'd', 1, 1, True ) ), 'down' );
  Assert.AreEqual( 'a'#13#10#13'b'#10'd', string( Moved( 'a'#13#10'b'#10#13'd', 3, 3, False ) ), 'an empty line up' );
end;

procedure TTestKeybindingsCore.TestOnlyTheLineBesideIsRewritten;
begin
  var rPlan         : TLineMovePlan;
  Assert.IsTrue( PlanLineMove( 'a'#13#10'bb'#13#10'ccc'#13#10'd', 1, 2, True, rPlan ), 'down' );
  Assert.AreEqual( 'ccc'#13#10, string( rPlan.LineText ), 'down: the line' );
  Assert.AreEqual( rPlan.BlockEnd, rPlan.LineStart, 'down: it follows the block' );
  Assert.IsTrue( PlanLineMove( 'a'#13#10'bb'#13#10'ccc'#13#10'd', 2, 3, False, rPlan ), 'up' );
  Assert.AreEqual( 'a'#13#10, string( rPlan.LineText ), 'up: the line' );
  Assert.AreEqual( rPlan.BlockStart, rPlan.LineEnd, 'up: the block follows it' );
end;

procedure TTestKeybindingsCore.TestMissingLinesMoveNothing;
begin
  var rPlan         : TLineMovePlan;
  Assert.IsTrue( PlanLineMove( 'a'#10'b'#10, 1, 1, True, rPlan ), 'control: both lines are there' );
  Assert.IsFalse( PlanLineMove( 'a'#10, 1, 1, True, rPlan ), 'no line below' );
  Assert.IsFalse( PlanLineMove( 'a'#10'b'#10, 3, 3, False, rPlan ), 'no such block' );
  Assert.IsFalse( PlanLineMove( '', 1, 1, True, rPlan ), 'empty text' );
end;

procedure TTestKeybindingsCore.TestTornFoldIsInTheWay;
begin
  // Rows 11 to 15 are hidden below the heading in row 10
  Assert.AreEqual( 11, FoldRowInTheWay( 10, 10, True, Fold( 10, 15 ) ), 'the heading down' );
  Assert.AreEqual( 11, FoldRowInTheWay( 10, 10, False, Fold( 10, 15 ) ), 'the heading up' );
  Assert.AreEqual( 11, FoldRowInTheWay( 9, 9, True, Fold( 10, 15 ) ), 'a line down past the heading' );
  Assert.AreEqual( 15, FoldRowInTheWay( 16, 16, False, Fold( 10, 15 ) ), 'a line up past the fold' );
  Assert.AreEqual( 11, FoldRowInTheWay( 8, 10, True, Fold( 10, 15 ) ), 'a block that ends with the heading' );
end;

procedure TTestKeybindingsCore.TestWholeFoldIsNotInTheWay;
begin
  Assert.AreEqual( 0, FoldRowInTheWay( 10, 15, True, Fold( 10, 15 ) ), 'the whole fold down' );
  Assert.AreEqual( 0, FoldRowInTheWay( 10, 15, False, Fold( 10, 15 ) ), 'the whole fold up' );
  Assert.AreEqual( 0, FoldRowInTheWay( 8, 8, True, Fold( 10, 15 ) ), 'down to just above it' );
  Assert.AreEqual( 0, FoldRowInTheWay( 17, 17, False, Fold( 10, 15 ) ), 'up to just below it' );
  Assert.AreEqual( 0, FoldRowInTheWay( 10, 10, True, nil ), 'not known' );
end;

procedure TTestKeybindingsCore.TestPutInAtTheEndOfTheLineAbove;
begin
  var rPlan         : TLineMovePlan;
  Assert.IsTrue( PlanLineMove( 'a'#13#10'bb'#13#10'ccc'#13#10'd', 2, 2, True, rPlan ), 'down' );
  Assert.AreEqual( 1, rPlan.InsertAt, 'down: behind a' );
  Assert.AreEqual( #13#10'ccc', string( rPlan.InsertText ), 'down' );
  Assert.IsTrue( PlanLineMove( 'a'#13#10'bb'#13#10'ccc'#13#10'd', 2, 2, False, rPlan ), 'up' );
  Assert.AreEqual( 5, rPlan.InsertAt, 'up: behind bb' );
  Assert.AreEqual( #13#10'a', string( rPlan.InsertText ), 'up' );
  Assert.IsTrue( PlanLineMove( 'a'#13#10'bb'#13#10'ccc', 1, 1, True, rPlan ), 'first line' );
  Assert.AreEqual( 0, rPlan.InsertAt, 'first line: nothing above' );
  Assert.AreEqual( 'bb'#13#10, string( rPlan.InsertText ), 'first line' );
  Assert.IsTrue( PlanLineMove( 'a'#10'bb'#13#10'ccc'#13#10'd', 2, 2, True, rPlan ), 'other break' );
  Assert.AreEqual( 2, rPlan.InsertAt, 'other break: at the start of bb' );
end;

procedure TTestKeybindingsCore.TestRowAfterMove;
begin
  // Rows 10 to 12 move down past 13, and up past 9
  Assert.AreEqual( 11, RowAfterMove( 10, 10, 12, True ), 'first down' );
  Assert.AreEqual( 13, RowAfterMove( 12, 10, 12, True ), 'last down' );
  Assert.AreEqual( 10, RowAfterMove( 13, 10, 12, True ), 'the line beside, down' );
  Assert.AreEqual( 9, RowAfterMove( 9, 10, 12, True ), 'above, down' );
  Assert.AreEqual( 14, RowAfterMove( 14, 10, 12, True ), 'below, down' );
  Assert.AreEqual( 9, RowAfterMove( 10, 10, 12, False ), 'first up' );
  Assert.AreEqual( 12, RowAfterMove( 9, 10, 12, False ), 'the line beside, up' );
  Assert.AreEqual( 13, RowAfterMove( 13, 10, 12, False ), 'below, up' );
end;

procedure TTestKeybindingsCore.TestWaitingRow;
begin
  Assert.AreEqual( 4, WaitingRow( [ 5 ], 5, 9 ), 'the line above' );
  Assert.AreEqual( 6, WaitingRow( [ 5, 4 ], 5, 9 ), 'the line below' );
  Assert.AreEqual( 2, WaitingRow( [ 1 ], 1, 9 ), 'at the top' );
  Assert.AreEqual( 7, WaitingRow( [ 9, 8 ], 9, 9 ), 'at the end' );
  Assert.AreEqual( 0, WaitingRow( [ 1, 2 ], 1, 2 ), 'none' );
end;

procedure TTestKeybindingsCore.TestBreakpointOfFile;
begin
  var sThere        := ParamStr( 0 );
  var sName         := ExtractFileName( sThere );
  Assert.IsTrue( IsBreakpointOfFile( 'C:\P\Unit1.pas', 'c:\p\unit1.PAS' ), 'the same file' );
  Assert.IsTrue( IsBreakpointOfFile( 'Unit1.pas', 'C:\P\Unit1.pas' ), 'the bare name' );
  Assert.IsTrue( IsBreakpointOfFile( 'C:\NoSuchFolder4711\Unit1.pas', 'C:\P\Unit1.pas' ), 'its folder was moved' );
  Assert.IsFalse( IsBreakpointOfFile( sThere, 'C:\P\' + sName ), 'another file of that name that is there' );
  Assert.IsFalse( IsBreakpointOfFile( 'C:\NoSuchFolder4711\Unit2.pas', 'C:\P\Unit1.pas' ), 'another name' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestKeybindingsCore );

end.
