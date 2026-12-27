{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ScannedLines;

/// <summary>
/// Remembers the lines of the units a scan read, so that a result can still be opened at the right line after the
/// unit was edited: its results are worked through one by one, and each fix moves the lines below it.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Generics.Collections;

type
  /// <summary>The lines of the units of one scan, kept as one hash for each line.</summary>
  TScannedLines = class
  private
    /// <summary>File name in upper case, and the hashes of its lines.</summary>
    FFiles: TDictionary<string, TArray<Integer>>;
    /// <summary>One hash for each line of a text, line ends left out.</summary>
    /// <param name="ASource">The text.</param>
    /// <returns>The hashes; one for an empty text.</returns>
    class function HashLines( const ASource: UTF8String ): TArray<Integer>; static;
  public
    /// <summary>Creates it with no unit remembered.</summary>
    constructor Create;
    /// <summary>Frees the lines.</summary>
    destructor Destroy; override;
    /// <summary>Forgets every unit; call it when a scan starts.</summary>
    procedure Clear;
    /// <summary>Remembers a unit as the scan read it.</summary>
    /// <param name="AFileName">The unit's file.</param>
    /// <param name="ASource">Its text.</param>
    procedure Remember( const AFileName: string; const ASource: UTF8String );
    /// <summary>
    /// Says where a line of a scanned unit is now.  Lines above the first change and below the last one are certain;
    /// between two changes the line is found by its text, when that stood there once then and once now.
    /// </summary>
    /// <param name="AFileName">The unit's file.</param>
    /// <param name="ASource">Its text now.</param>
    /// <param name="ALine">The one-based line when it was scanned.</param>
    /// <returns>The one-based line now; 0 when it cannot be told; ALine for a unit that is not remembered, or when it
    /// is no line of it.</returns>
    function CurrentLine( const AFileName: string; const ASource: UTF8String; ALine: Integer ): Integer;
  end;

implementation

uses
  System.SysUtils, System.Hash, System.Math;

constructor TScannedLines.Create;
begin
  inherited Create;
  FFiles            := TDictionary<string, TArray<Integer>>.Create;
end;

destructor TScannedLines.Destroy;
begin
  FFiles.Free;
  inherited Destroy;
end;

procedure TScannedLines.Clear;
begin
  FFiles.Clear;
end;

class function TScannedLines.HashLines( const ASource: UTF8String ): TArray<Integer>;
begin
  var iLines        := 1;
  for var cChar in ASource do
    if cChar = #10 then
      Inc( iLines );
  SetLength( Result, iLines );

  var pStart        := PAnsiChar( ASource );
  var pEnd          := pStart + Length( ASource );
  for var i := 0 to iLines - 1 do
  begin
    var pStop       := pStart;
    while ( pStop < pEnd ) and ( pStop^ <> #10 ) do
      Inc( pStop );
    var iLength     := pStop - pStart;
    if ( iLength > 0 ) and ( pStart[ iLength - 1 ] = #13 ) then
      Dec( iLength );
    Result[ i ]     := THashBobJenkins.GetHashValue( pStart^, iLength, 0 );
    pStart          := pStop + 1;
  end;
end;

procedure TScannedLines.Remember( const AFileName: string; const ASource: UTF8String );
begin
  FFiles.AddOrSetValue( AnsiUpperCase( AFileName ), HashLines( ASource ) );
end;

function TScannedLines.CurrentLine( const AFileName: string; const ASource: UTF8String; ALine: Integer ): Integer;
var
  aOld              : TArray<Integer>;
begin
  if ( not FFiles.TryGetValue( AnsiUpperCase( AFileName ), aOld ) ) or ( ALine < 1 ) or ( ALine > Length( aOld ) ) then
    Exit( ALine );
  var aNew          := HashLines( ASource );

  // The lines both texts begin with, and those both end with
  var iShorter      := Min( Length( aOld ), Length( aNew ) );
  var iTop          := 0;
  while ( iTop < iShorter ) and ( aOld[ iTop ] = aNew[ iTop ] ) do
    Inc( iTop );
  if ALine <= iTop then
    Exit( ALine );
  var iBottom       := 0;
  while ( iBottom < iShorter - iTop ) and ( aOld[ High( aOld ) - iBottom ] = aNew[ High( aNew ) - iBottom ] ) do
    Inc( iBottom );
  if ALine > Length( aOld ) - iBottom then
    Exit( ALine + Length( aNew ) - Length( aOld ) );

  // Edited in place: with as many lines as before, one that reads the same between the same two has not moved.
  // The line itself is compared first: when it is the first or the last one it differs here, or an Exit above had it
  if ( Length( aNew ) = Length( aOld ) ) and ( aNew[ ALine - 1 ] = aOld[ ALine - 1 ] ) and ( aNew[ ALine - 2 ] = aOld[ ALine - 2 ] ) and
    ( aNew[ ALine ] = aOld[ ALine ] ) then
    Exit( ALine );

  // Between two changes: only a text that stood there once, and does now, names its line
  var iWanted       := aOld[ ALine - 1 ];
  for var i := iTop to High( aOld ) - iBottom do
    if ( aOld[ i ] = iWanted ) and ( i <> ALine - 1 ) then
      Exit( 0 );
  Result            := 0;
  for var i := iTop to High( aNew ) - iBottom do
    if aNew[ i ] = iWanted then
    begin
      if Result <> 0 then
        Exit( 0 );
      Result        := i + 1;
    end;
end;

end.
