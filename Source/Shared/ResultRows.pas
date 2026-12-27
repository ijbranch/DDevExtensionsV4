{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ResultRows;

/// <summary>What the result lists of the code-analysis windows share: the rows of a virtual list ( Code Quality, Code
/// Style ), which holds only a count, the rows being indexes into the results found, sorted and searched here; and the
/// texts of the summary line.</summary>
/// <remarks>RTL only, so the test suite links it.</remarks>

interface

uses
  System.SysUtils;

/// <summary>Sorts rows; rows that compare equal keep the order of their indexes, up or down.</summary>
/// <param name="ARows">The rows: indexes into the results.</param>
/// <param name="AAscending">False turns the order round.</param>
/// <param name="ACompare">Compares two results, by index: negative, zero or positive.</param>
procedure SortResultRows( var ARows: TArray<Integer>; AAscending: Boolean; const ACompare: TFunc<Integer, Integer, Integer> );

/// <summary>Finds the next row whose name starts with the letters typed; case does not matter.</summary>
/// <param name="ARows">The rows, in the order shown.</param>
/// <param name="APrefix">The letters.</param>
/// <param name="AStart">The row to begin at; one outside the list is taken as its nearest end.</param>
/// <param name="AWrap">True goes on at the first row after the last one.</param>
/// <param name="AName">Gives a result's name, by index.</param>
/// <returns>The row number, or -1.</returns>
function FindResultRow( const ARows: TArray<Integer>; const APrefix: string; AStart: Integer; AWrap: Boolean;
  const AName: TFunc<Integer, string> ): Integer;

/// <summary>Says how many results a scan found, and how many of them a filter leaves.</summary>
/// <param name="AShown">How many rows the list shows.</param>
/// <param name="ATotal">How many results were found.</param>
/// <param name="AFiltered">True when a filter is on.</param>
/// <param name="AWhat">What they are, such as <c>style violations</c>.</param>
/// <returns><c>Found 5 style violations</c>, or <c>Showing 2 of 5 style violations</c>.</returns>
function FoundText( AShown, ATotal: Integer; AFiltered: Boolean; const AWhat: string ): string;

/// <summary>Names the files a scan could not read, for its summary: the first three, and how many more there are.</summary>
/// <param name="AFiles">The files; a folder is left out of the text.</param>
/// <returns>The text, such as <c>a.inc, b.inc, c.inc and 2 more</c>.</returns>
function UnreadFilesText( const AFiles: TArray<string> ): string;

implementation

uses
  System.Math, System.StrUtils, System.Generics.Collections, System.Generics.Defaults;

procedure SortResultRows( var ARows: TArray<Integer>; AAscending: Boolean; const ACompare: TFunc<Integer, Integer, Integer> );
begin
  TArray.Sort<Integer>( ARows, TComparer<Integer>.Construct(
    function( const Left, Right: Integer ): Integer
    begin
      Result        := ACompare( Left, Right );
      if not AAscending then
        Result      := -Result;
      if Result = 0 then
        Result      := Left - Right; // TArray.Sort does not keep the order of equal rows by itself
    end ) );
end;

function FindResultRow( const ARows: TArray<Integer>; const APrefix: string; AStart: Integer; AWrap: Boolean;
  const AName: TFunc<Integer, string> ): Integer;
begin
  for var I := Max( AStart, 0 ) to High( ARows ) do
    if StartsText( APrefix, AName( ARows[ I ] ) ) then
      Exit( I );
  if AWrap then
    for var I := 0 to Min( AStart, Length( ARows ) ) - 1 do
      if StartsText( APrefix, AName( ARows[ I ] ) ) then
        Exit( I );
  Result            := -1;
end;

function FoundText( AShown, ATotal: Integer; AFiltered: Boolean; const AWhat: string ): string;
begin
  if AFiltered then
    Result          := Format( 'Showing %d of %d %s', [ AShown, ATotal, AWhat ] )
  else
    Result          := Format( 'Found %d %s', [ ATotal, AWhat ] );
end;

function UnreadFilesText( const AFiles: TArray<string> ): string;
const
  NAMED             = 3;
begin
  Result            := '';
  for var i := 0 to Min( NAMED, Length( AFiles ) ) - 1 do
  begin
    if i > 0 then
      Result        := Result + ', ';
    Result          := Result + ExtractFileName( AFiles[ i ] );
  end;
  if Length( AFiles ) > NAMED then
    Result          := Result + Format( ' and %d more', [ Length( AFiles ) - NAMED ] );
end;

end.
