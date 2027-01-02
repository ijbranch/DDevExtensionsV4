{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Keeps the breakpoints that the IDE loses or misplaces when Move Line/Block takes a line out of the text and puts it in
/// again elsewhere, as it loses them when a line is cut and pasted.
/// </summary>
/// <remarks>Bookmarks are left to the IDE.  It moves them only after the key press, by comparing the text, and drops the one
/// on the line it takes for new: one put right during the key press is moved once more, and one set beforehand on a line
/// that stays remains on that line ( both tried live, 2027-01-02 ).</remarks>
unit LineMoveBreakpoints;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Generics.Collections, ToolsAPI;

type
  /// <summary>The breakpoints of one move: taken before the text is changed, put back after it, and freed in the same key press,
  /// so that no debugger object is kept longer.</summary>
  TLineMoveBreakpoints = class
  private
    /// <summary>The block's first row before the move.</summary>
    FFirstRow: Integer;
    /// <summary>The block's last row before the move.</summary>
    FLastRow: Integer;
    /// <summary>True for a move down.</summary>
    FIsDown: Boolean;
    /// <summary>True when a move down puts the line below the block in at the start of the block's first line.</summary>
    FIsAtBlockStart: Boolean;
    /// <summary>A row without a breakpoint that takes no part in the move; 0 when there is none.</summary>
    FFreeRow: Integer;
    /// <summary>The breakpoints of the line beside the block while they wait on the free row.</summary>
    FWaiting: TArray<IOTASourceBreakpoint>;
    /// <summary>The breakpoints of the block's lines by their row before the move.</summary>
    FOfBlock: TArray<TPair<Integer, IOTASourceBreakpoint>>;
    /// <summary>Ends the wait of the breakpoints on the free row.</summary>
    /// <param name="ARow">The row they go to.</param>
    procedure EndWait( ARow: Integer );
    /// <summary>Sets the block's breakpoints again when the IDE left one behind, as it does when the move reaches the first line
    /// of the text, or may have left a red dot.  All by way of the free row: the IDE draws a dot only for a row that changes,
    /// and takes away the one of the row left, whosever it is.</summary>
    procedure CorrectBlock;
    /// <summary>The row of the line beside the block before the move.</summary>
    /// <returns>The row.</returns>
    function LineRow: Integer;
  public
    /// <summary>Takes the breakpoints of the line beside the block out of the way.</summary>
    /// <param name="ABuffer">The text's buffer.</param>
    /// <param name="AFirstRow">The block's first row, from 1.</param>
    /// <param name="ALastRow">The block's last row.</param>
    /// <param name="ADown">True to move down, False to move up.</param>
    /// <param name="AIsAtBlockStart">Whether a move down puts the line in at the start of the block's first line.</param>
    constructor Create( const ABuffer: IOTAEditBuffer; AFirstRow, ALastRow: Integer; ADown, AIsAtBlockStart: Boolean );
    /// <summary>Gives the waiting breakpoints their old line again when the text was not changed.</summary>
    destructor Destroy; override;
    /// <summary>Puts every breakpoint on the line it was on, where that line is now.  To be called right after the change.</summary>
    procedure PutBack;
  end;

implementation

uses
  System.SysUtils, System.Math, KeybindingsCore;

constructor TLineMoveBreakpoints.Create( const ABuffer: IOTAEditBuffer; AFirstRow, ALastRow: Integer; ADown, AIsAtBlockStart: Boolean );
begin
  inherited Create;
  FFirstRow         := AFirstRow;
  FLastRow          := ALastRow;
  FIsDown           := ADown;
  FIsAtBlockStart   := ADown and AIsAtBlockStart;
  var Services      : IOTADebuggerServices;
  if not Supports( BorlandIDEServices, IOTADebuggerServices, Services ) then
    Exit;
  var aOfLine       : TArray<IOTASourceBreakpoint> := [ ];
  var aiTaken       : TArray<Integer> := [ ];
  for var iI := 0 to Services.SourceBkptCount - 1 do
  begin
    var Breakpoint  := Services.SourceBkpts[ iI ];
    if not IsBreakpointOfFile( Breakpoint.FileName, ABuffer.FileName ) then
      Continue;
    var iRow        := Breakpoint.LineNumber;
    aiTaken         := aiTaken + [ iRow ];
    if iRow = LineRow then
      aOfLine       := aOfLine + [ Breakpoint ]
    else if InRange( iRow, FFirstRow, FLastRow ) then
      FOfBlock      := FOfBlock + [ TPair<Integer, IOTASourceBreakpoint>.Create( iRow, Breakpoint ) ];
  end;
  if ( aOfLine = nil ) and ( FOfBlock = nil ) then
    Exit;
  for var iBlockRow := FFirstRow to FLastRow do
    aiTaken         := aiTaken + [ iBlockRow ];
  FFreeRow          := WaitingRow( aiTaken, LineRow, ABuffer.GetLinesInBuffer );
  if FFreeRow = 0 then
    Exit;
  FWaiting          := aOfLine;
  for var Waiting in FWaiting do
    Waiting.LineNumber := FFreeRow;
end;

destructor TLineMoveBreakpoints.Destroy;
begin
  try
    EndWait( LineRow );
  finally
    inherited Destroy;
  end;
end;

function TLineMoveBreakpoints.LineRow: Integer;
begin
  if FIsDown then
    Result          := FLastRow + 1
  else
    Result          := FFirstRow - 1;
end;

procedure TLineMoveBreakpoints.EndWait( ARow: Integer );
begin
  var aWaiting      := FWaiting;
  FWaiting          := nil; // once only, also when the IDE raises
  for var Waiting in aWaiting do
    Waiting.LineNumber := ARow;
end;

procedure TLineMoveBreakpoints.CorrectBlock;
begin
  var bIsWrong      := FIsAtBlockStart;
  for var rOne in FOfBlock do
    bIsWrong        := bIsWrong or ( rOne.Value.LineNumber <> RowAfterMove( rOne.Key, FFirstRow, FLastRow, FIsDown ) );
  if not bIsWrong then
    Exit;
  if FFreeRow > 0 then
    for var rOne in FOfBlock do
    begin
      if FIsAtBlockStart then // the IDE can have left a dot on this row, and only leaving it takes that away
        rOne.Value.LineNumber := FFirstRow;
      rOne.Value.LineNumber := FFreeRow;
    end;
  for var rOne in FOfBlock do
    rOne.Value.LineNumber := RowAfterMove( rOne.Key, FFirstRow, FLastRow, FIsDown );
end;

procedure TLineMoveBreakpoints.PutBack;
begin
  try
    CorrectBlock;
  finally
    EndWait( RowAfterMove( LineRow, FFirstRow, FLastRow, FIsDown ) );
  end;
end;

end.
