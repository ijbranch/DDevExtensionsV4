{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Moves the selected rows of a list, for the IDE Path Sorter's working panel: a multi-select list box knows which
/// rows are selected, and which row has the focus is another matter.
/// </summary>
unit PathListMoves;

interface

type
  /// <summary>One row of the list.</summary>
  TPathRow = record
    /// <summary>The row's text.</summary>
    Text: string;
    /// <summary>True when the row is selected.</summary>
    Selected: Boolean;
  end;

  /// <summary>Where the selected rows go.</summary>
  TPathListMove = (
    /// <summary>One position up.</summary>
    plmUp,
    /// <summary>One position down.</summary>
    plmDown,
    /// <summary>To the top.</summary>
    plmTop,
    /// <summary>To the bottom.</summary>
    plmBottom );

/// <summary>Tells whether a move would change the order.</summary>
/// <param name="ARows">The rows.</param>
/// <param name="AMove">The move.</param>
/// <returns>False when nothing is selected, or the selected rows are already at that end.</returns>
function CanMoveSelectedRows( const ARows: TArray<TPathRow>; AMove: TPathListMove ): Boolean;

/// <summary>Moves every selected row, keeping their order among themselves and their selection.</summary>
/// <param name="ARows">The rows.</param>
/// <param name="AMove">The move; a row with no unselected row in front of it stays where it is.</param>
/// <returns>The same rows in their new order.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A value no branch handles: a fault in the plug-in itself.</exception>
function MoveSelectedRows( const ARows: TArray<TPathRow>; AMove: TPathListMove ): TArray<TPathRow>;

implementation

uses
  System.SysUtils;

function CanMoveSelectedRows( const ARows: TArray<TPathRow>; AMove: TPathListMove ): Boolean;
begin
  // Up needs a selected row right after an unselected one, down the reverse; to an end is the same question
  var FrontSelected := AMove in [ plmDown, plmBottom ];
  for var I := 1 to High( ARows ) do
    if ( ARows[ I - 1 ].Selected = FrontSelected ) and ( ARows[ I ].Selected <> FrontSelected ) then
      Exit( True );
  Result            := False;
end;

/// <summary>Exchanges two rows.</summary>
/// <param name="ARows">The rows.</param>
/// <param name="AFirst">One index.</param>
/// <param name="ASecond">The other.</param>
procedure SwapRows( var ARows: TArray<TPathRow>; AFirst, ASecond: Integer );
begin
  var Row           := ARows[ AFirst ];
  ARows[ AFirst ]   := ARows[ ASecond ];
  ARows[ ASecond ]  := Row;
end;

/// <summary>Returns the rows that are selected, or those that are not, in their order.</summary>
/// <param name="ARows">The rows.</param>
/// <param name="ASelected">Which of the two.</param>
/// <returns>The rows.</returns>
function RowsWhere( const ARows: TArray<TPathRow>; ASelected: Boolean ): TArray<TPathRow>;
begin
  Result            := nil;
  for var Row in ARows do
    if Row.Selected = ASelected then
      Result        := Result + [ Row ];
end;

function MoveSelectedRows( const ARows: TArray<TPathRow>; AMove: TPathListMove ): TArray<TPathRow>;
begin
  Result            := Copy( ARows );
  case AMove of
    plmUp:
      for var I := 1 to High( Result ) do
        if Result[ I ].Selected and not Result[ I - 1 ].Selected then
          SwapRows( Result, I, I - 1 );
    plmDown:
      for var I := High( Result ) - 1 downto 0 do
        if Result[ I ].Selected and not Result[ I + 1 ].Selected then
          SwapRows( Result, I, I + 1 );
    plmTop:
      Result        := RowsWhere( ARows, True ) + RowsWhere( ARows, False );
    plmBottom:
      Result        := RowsWhere( ARows, False ) + RowsWhere( ARows, True );
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown path list move %d', [ Ord( AMove ) ] );
  end;
end;

end.
