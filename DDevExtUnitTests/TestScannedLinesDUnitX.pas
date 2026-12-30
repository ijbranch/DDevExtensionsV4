{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>ScannedLines</c>: where a line of a scanned unit is after the unit was edited.  The code
/// checkers' windows used to open the old line, which after a fix higher up is other code.
/// </summary>
unit TestScannedLinesDUnitX;

interface

uses
  DUnitX.TestFramework, ScannedLines;

type
  /// <summary>DUnitX test fixture exercising <c>TScannedLines</c>.</summary>
  [ TestFixture ]
  TTestScannedLines = class
  private
    /// <summary>Holds the unit as it was scanned.</summary>
    FLines: TScannedLines;
    /// <summary>Where a line is after an edit.</summary>
    /// <param name="ANow">The unit's lines now, one character each.</param>
    /// <param name="ALine">The line when it was scanned.</param>
    /// <returns>Its line now, 0 when it cannot be told.</returns>
    function Where( const ANow: string; ALine: Integer ): Integer;
  public
    /// <summary>Remembers a unit of nine lines: a to e, x, f, x, g.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees it.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the lines of a unit that was not edited stay where they are, whatever its line ends and the
    /// letter case of its path.</summary>
    [ Test ]
    procedure TestUnchanged;
    /// <summary>Proves the lines below a deletion or an insertion move with it and those above stay, also a line whose
    /// text stands there twice.</summary>
    [ Test ]
    procedure TestLinesBelowMove;
    /// <summary>Proves a line between two edits is found by its text, and that one which was deleted, changed, or stood
    /// there twice is not guessed at.</summary>
    [ Test ]
    procedure TestBetweenTwoEdits;
    /// <summary>Proves a unit the scan did not read, a line it does not have, and a unit forgotten by a new scan give the
    /// line that was asked for.</summary>
    [ Test ]
    procedure TestUnknownIsLeftAlone;
  end;

implementation

uses
  System.SysUtils;

const
  cUnit             = 'C:\p\Unit1.pas';
  cScanned          = 'abcdexfxg';

/// <summary>Puts each character of a text on a line of its own.</summary>
/// <param name="AText">The characters.</param>
/// <param name="ALineEnd">What ends a line.</param>
/// <returns>The unit's text.</returns>
function AsLines( const AText: string; const ALineEnd: string = #13#10 ): UTF8String;
begin
  var sText         := '';
  for var cLine in AText do
    sText           := sText + ALineEnd + cLine;
  Result            := UTF8String( sText.Substring( Length( ALineEnd ) ) );
end;

procedure TTestScannedLines.Setup;
begin
  FLines            := TScannedLines.Create;
  FLines.Remember( cUnit, AsLines( cScanned ) );
end;

procedure TTestScannedLines.TearDown;
begin
  FLines.Free;
end;

function TTestScannedLines.Where( const ANow: string; ALine: Integer ): Integer;
begin
  Result            := FLines.CurrentLine( cUnit, AsLines( ANow ), ALine );
end;

procedure TTestScannedLines.TestUnchanged;
begin
  for var i := 1 to Length( cScanned ) do
  begin
    Assert.AreEqual( i, Where( cScanned, i ) );
    Assert.AreEqual( i, FLines.CurrentLine( 'c:\P\UNIT1.PAS', AsLines( cScanned, #10 ), i ), 'other line ends' );
  end;
end;

procedure TTestScannedLines.TestLinesBelowMove;
begin
  Assert.AreEqual( 2, Where( 'abexfxg', 2 ), 'above a deletion' );
  Assert.AreEqual( 3, Where( 'abexfxg', 5 ), 'below a deletion' );
  Assert.AreEqual( 6, Where( 'abexfxg', 8 ), 'the second x below a deletion' );
  Assert.AreEqual( 11, Where( '12abcdexfxg', 9 ), 'below an insertion' );
  Assert.AreEqual( 0, Where( 'abexfxg', 3 ), 'the deleted line' );
end;

procedure TTestScannedLines.TestBetweenTwoEdits;
begin
  Assert.AreEqual( 3, Where( 'bcdexf', 4 ), 'd, a line up' );
  Assert.AreEqual( 0, Where( 'AbcdexfxG', 1 ), 'the first line, changed' );
  Assert.AreEqual( 0, Where( 'AbcdexfxG', 9 ), 'the last line, changed' );
  Assert.AreEqual( 0, Where( 'bcDexf', 4 ), 'd, changed' );
  Assert.AreEqual( 0, Where( 'bcdexf', 6 ), 'x stood there twice' );
  Assert.AreEqual( 0, Where( 'bcddexf', 4 ), 'd stands there twice now' );
  Assert.AreEqual( 6, Where( 'Abcdexfx2', 6 ), 'x stands there twice, but the edits moved nothing' );
end;

procedure TTestScannedLines.TestUnknownIsLeftAlone;
begin
  Assert.AreEqual( 7, FLines.CurrentLine( 'C:\p\Unit2.pas', AsLines( 'a' ), 7 ), 'not scanned' );
  Assert.AreEqual( 0, Where( 'a', 0 ), 'no line' );
  Assert.AreEqual( 10, Where( 'a', 10 ), 'past the end' );
  FLines.Clear;
  Assert.AreEqual( 5, Where( 'abexfxg', 5 ), 'forgotten' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestScannedLines );

end.
