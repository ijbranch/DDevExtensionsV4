{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The rules of the Key Bindings that act on lines, free of <c>ToolsAPI</c> so they are tested outside the IDE: whether a
/// key acts on the selected block, when Move Line/Block may move, which fold is in its way, and what it changes in the
/// text.
/// </summary>
unit KeybindingsCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils;

type
  /// <summary>What Move Line/Block changes in a text: only the one line beside the block is taken out, and put in again on
  /// the block's other side.  The block's own lines are never rewritten, so the IDE takes the breakpoints on them along.
  /// Offsets are bytes from the start of the UTF-8 text.</summary>
  TLineMovePlan = record
    /// <summary>Where the block's first line starts.</summary>
    BlockStart: Integer;
    /// <summary>Just after the line break of the block's last line.</summary>
    BlockEnd: Integer;
    /// <summary>Where the line beside the block starts: at <c>BlockEnd</c> when the block goes down.</summary>
    LineStart: Integer;
    /// <summary>Just after that line's break: at <c>BlockStart</c> when the block goes up.</summary>
    LineEnd: Integer;
    /// <summary>That line, with its line break.</summary>
    LineText: UTF8String;
    /// <summary>Where it is put in: at the end of the line above its new place, in front of that line's break, so that the
    /// IDE moves the breakpoints below as when Enter is pressed there.  At the start of the line below, it left the red
    /// dot behind.  Only a text with no such line, or with another kind of break there, has
    /// it put in at that start.</summary>
    InsertAt: Integer;
    /// <summary>What is put in there.</summary>
    InsertText: UTF8String;
  end;

/// <summary>Whether Tab, Shift+Tab and Move Line/Block act on the selected block, or as if nothing were selected.  With
/// the editor's Persistent Blocks a block stays selected while the caret moves away, and the key would then change lines
/// the user is not looking at.</summary>
/// <param name="ACaretRow">The caret's row.</param>
/// <param name="AStartRow">The block's first row.</param>
/// <param name="AEndRow">The row the block ends in.  A block of whole lines ends in column 1 of the row below them.</param>
/// <param name="AEndColumn">The column the block ends in.</param>
/// <param name="ACaretColumn">The caret's column.</param>
/// <param name="APersistentBlocks">The editor's Persistent Blocks option.</param>
/// <returns>True when they act on the block: always without that option, else with the caret on one of its rows, or right
/// at its end in the row below whole lines.</returns>
function KeyActsOnBlock( ACaretRow, ACaretColumn, AStartRow, AEndRow, AEndColumn: Integer; APersistentBlocks: Boolean ): Boolean;

/// <summary>Whether Move Line/Block may move a block.  The file's last line takes no part in a move: the IDE's writer puts
/// its own line break there.</summary>
/// <param name="AFirstRow">The block's first row, from 1.</param>
/// <param name="ALastRow">The block's last row.</param>
/// <param name="ALineCount">The lines in the buffer.</param>
/// <param name="ADown">True to move down, False to move up.</param>
/// <returns>True when there is a line to change places with.</returns>
function LineMoveAllowed( AFirstRow, ALastRow, ALineCount: Integer; ADown: Boolean ): Boolean;

/// <summary>Finds the fold a move would tear: one that begins or ends inside what changes places, so that its heading
/// would be parted from its hidden lines, or a line would land among them out of sight.  A fold that lies wholly inside
/// the block moves with it and is not in the way.</summary>
/// <param name="AFirstRow">The block's first row, from 1.</param>
/// <param name="ALastRow">The block's last row.</param>
/// <param name="ADown">True to move down, False to move up.</param>
/// <param name="AIsHidden">Tells whether a row is hidden in a fold; nil when that is not known.</param>
/// <returns>A hidden row of that fold, or 0 when none is in the way.</returns>
function FoldRowInTheWay( AFirstRow, ALastRow: Integer; ADown: Boolean; const AIsHidden: TFunc<Integer, Boolean> ): Integer;

/// <summary>Works out what Move Line/Block changes in a text.</summary>
/// <param name="ASource">The whole text, UTF-8 encoded, with any kind of line break.</param>
/// <param name="AFirstRow">The block's first row, from 1.</param>
/// <param name="ALastRow">The block's last row.</param>
/// <param name="ADown">True to move down, False to move up.</param>
/// <param name="APlan">Receives the change.</param>
/// <returns>False when the text does not have all the lines, and nothing is to be changed.</returns>
function PlanLineMove( const ASource: UTF8String; AFirstRow, ALastRow: Integer; ADown: Boolean;
  out APlan: TLineMovePlan ): Boolean;

/// <summary>Tells where a line is after a move.</summary>
/// <param name="ARow">Its row before the move, from 1.</param>
/// <param name="AFirstRow">The block's first row.</param>
/// <param name="ALastRow">The block's last row.</param>
/// <param name="ADown">True for a move down, False for one up.</param>
/// <returns>Its row after it; the same one when it takes no part in the move.</returns>
function RowAfterMove( ARow, AFirstRow, ALastRow: Integer; ADown: Boolean ): Integer;

/// <summary>Finds a row without a breakpoint, where one can wait while its own line is taken out and put in again: with its
/// line the IDE would delete it.</summary>
/// <param name="ATaken">The rows that have a breakpoint.</param>
/// <param name="ALineRow">The row that is taken out.</param>
/// <param name="ALineCount">The lines in the buffer.</param>
/// <returns>The row nearest to it, or 0 when there is none.</returns>
function WaitingRow( const ATaken: TArray<Integer>; ALineRow, ALineCount: Integer ): Integer;

/// <summary>Whether a breakpoint belongs to a file, by the IDE's own rules: the full names are the same, or it holds only the
/// bare name, or its own file is no longer there and the bare names are the same.</summary>
/// <param name="ABreakpointFile">The breakpoint's file name.</param>
/// <param name="AFile">The full name of the file in the editor.</param>
/// <returns>True when it does.</returns>
function IsBreakpointOfFile( const ABreakpointFile, AFile: string ): Boolean;

/// <summary>Gives an edit writer the steps of a planned move, from the start of the text to its end.  Only the line beside
/// the block is deleted and inserted; everything else is copied.</summary>
/// <param name="APlan">The change, from <c>PlanLineMove</c>.</param>
/// <param name="ALength">The length of the whole text, in bytes.</param>
/// <param name="ACopyTo">Copies the old text up to an offset.</param>
/// <param name="ADeleteTo">Leaves out the old text up to an offset.</param>
/// <param name="AInsert">Inserts a text at the place reached.</param>
procedure WriteLineMove( const APlan: TLineMovePlan; ALength: Integer; const ACopyTo, ADeleteTo: TProc<Integer>;
  const AInsert: TProc<UTF8String> );

implementation

uses
  System.Generics.Collections, System.Math;

function KeyActsOnBlock( ACaretRow, ACaretColumn, AStartRow, AEndRow, AEndColumn: Integer; APersistentBlocks: Boolean ): Boolean;
begin
  if not APersistentBlocks then
    Exit( True );
  // Nothing of that row is selected: the caret further right in it is on a line of its own
  if ( ACaretRow = AEndRow ) and ( AEndRow > AStartRow ) and ( AEndColumn = 1 ) then
    Exit( ACaretColumn = 1 );
  Result            := InRange( ACaretRow, AStartRow, AEndRow );
end;

function LineMoveAllowed( AFirstRow, ALastRow, ALineCount: Integer; ADown: Boolean ): Boolean;
begin
  if ADown then
    Result          := ALastRow < ALineCount - 1
  else
    Result          := ( AFirstRow > 1 ) and ( ALastRow < ALineCount );
end;

function FoldRowInTheWay( AFirstRow, ALastRow: Integer; ADown: Boolean; const AIsHidden: TFunc<Integer, Boolean> ): Integer;
begin
  Result            := 0;
  if not Assigned( AIsHidden ) then
    Exit;
  var iLineRow      := AFirstRow - 1;
  if ADown then
    iLineRow        := ALastRow + 1;
  // The text is parted before three rows: the upper part, the lower part, and what stays below them.  That goes through a
  // fold when the row is hidden
  for var iRow in [ Min( AFirstRow, iLineRow ), Max( AFirstRow, iLineRow ), Max( ALastRow, iLineRow ) + 1 ] do
    if AIsHidden( iRow ) then
      Exit( iRow );
end;

/// <summary>Steps over the rest of a line and its break: CRLF, a lone CR or a lone LF.</summary>
/// <param name="P">A place in a zero-ended text.</param>
/// <returns>The start of the next line, or the end of the text.</returns>
function SkipToNextLine( P: PAnsiChar ): PAnsiChar;
begin
  Result            := P;
  while not ( Result^ in [ #0, #10, #13 ] ) do
    Inc( Result );
  if ( Result^ = #13 ) and ( Result[ 1 ] = #10 ) then
    Inc( Result, 2 )
  else if Result^ <> #0 then
    Inc( Result );
end;

/// <summary>The line break a text has just before a place.</summary>
/// <param name="ASource">The text.</param>
/// <param name="AOffset">The place, in bytes from the start.</param>
/// <returns>CRLF, CR or LF; nothing when there is none.</returns>
function BreakBefore( const ASource: UTF8String; AOffset: Integer ): UTF8String;
begin
  Result            := '';
  if ( AOffset >= 2 ) and ( ASource[ AOffset - 1 ] = #13 ) and ( ASource[ AOffset ] = #10 ) then
    Result          := #13#10
  else if ( AOffset >= 1 ) and ( ASource[ AOffset ] in [ #10, #13 ] ) then
    Result          := ASource[ AOffset ];
end;

function PlanLineMove( const ASource: UTF8String; AFirstRow, ALastRow: Integer; ADown: Boolean;
  out APlan: TLineMovePlan ): Boolean;
begin
  APlan             := Default( TLineMovePlan );
  var pText         := PAnsiChar( ASource );
  var pUpper        := pText;
  var iUpperRow     := AFirstRow;
  if not ADown then
    Dec( iUpperRow );
  for var iRow := 1 to iUpperRow - 1 do
    pUpper          := SkipToNextLine( pUpper );
  // The upper part is the block when it goes down, and the line beside it when it goes up
  var iUpperRows    := 1;
  var iLowerRows    := ALastRow - AFirstRow + 1;
  if ADown then
  begin
    iUpperRows      := iLowerRows;
    iLowerRows      := 1;
  end;
  var pLower        := pUpper;
  for var iRow := 1 to iUpperRows do
    pLower          := SkipToNextLine( pLower );
  var pRest         := pLower;
  for var iRow := 1 to iLowerRows do
    pRest           := SkipToNextLine( pRest );
  Result            := ( pLower > pUpper ) and ( pRest > pLower );
  if not Result then
    Exit;
  if ADown then
  begin
    APlan.BlockStart := pUpper - pText;
    APlan.BlockEnd  := pLower - pText;
    APlan.LineStart := pLower - pText;
    APlan.LineEnd   := pRest - pText;
  end
  else
  begin
    APlan.LineStart := pUpper - pText;
    APlan.LineEnd   := pLower - pText;
    APlan.BlockStart := pLower - pText;
    APlan.BlockEnd  := pRest - pText;
  end;
  APlan.LineText    := Copy( ASource, APlan.LineStart + 1, APlan.LineEnd - APlan.LineStart );

  APlan.InsertAt    := APlan.BlockEnd;
  if ADown then
    APlan.InsertAt  := APlan.BlockStart;
  APlan.InsertText  := APlan.LineText;
  var sBreak        := BreakBefore( ASource, APlan.InsertAt );
  if ( sBreak <> '' ) and ( sBreak = BreakBefore( ASource, APlan.LineEnd ) ) then
  begin
    Dec( APlan.InsertAt, Length( sBreak ) );
    APlan.InsertText := sBreak + Copy( APlan.LineText, 1, Length( APlan.LineText ) - Length( sBreak ) );
  end;
end;

function RowAfterMove( ARow, AFirstRow, ALastRow: Integer; ADown: Boolean ): Integer;
begin
  Result            := ARow;
  if InRange( ARow, AFirstRow, ALastRow ) then
    Inc( Result, IfThen( ADown, 1, -1 ) )
  else if ADown and ( ARow = ALastRow + 1 ) then
    Result          := AFirstRow
  else if not ADown and ( ARow = AFirstRow - 1 ) then
    Result          := ALastRow;
end;

function IsBreakpointOfFile( const ABreakpointFile, AFile: string ): Boolean;
begin
  var sBareName     := ExtractFileName( AFile );
  Result            := SameText( ABreakpointFile, AFile ) or SameText( ABreakpointFile, sBareName ) or
    SameText( ExtractFileName( ABreakpointFile ), sBareName ) and not FileExists( ABreakpointFile );
end;

function WaitingRow( const ATaken: TArray<Integer>; ALineRow, ALineCount: Integer ): Integer;
begin
  for var iAway := 1 to ALineCount - 1 do
    for var iRow in [ ALineRow - iAway, ALineRow + iAway ] do
      if InRange( iRow, 1, ALineCount ) and not TArray.Contains<Integer>( ATaken, iRow ) then
        Exit( iRow );
  Result            := 0;
end;

procedure WriteLineMove( const APlan: TLineMovePlan; ALength: Integer; const ACopyTo, ADeleteTo: TProc<Integer>;
  const AInsert: TProc<UTF8String> );
begin
  if APlan.LineStart >= APlan.BlockEnd then // the line below goes above the block
  begin
    ACopyTo( APlan.InsertAt );
    AInsert( APlan.InsertText );
    ACopyTo( APlan.BlockEnd );
    ADeleteTo( APlan.LineEnd );
  end
  else
  begin
    ACopyTo( APlan.LineStart );
    ADeleteTo( APlan.LineEnd );
    ACopyTo( APlan.InsertAt );
    AInsert( APlan.InsertText );
  end;
  ACopyTo( ALength );
end;

end.
