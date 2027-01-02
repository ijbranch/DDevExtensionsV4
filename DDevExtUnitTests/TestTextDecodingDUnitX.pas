{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>Tests of <c>TextDecoding</c>: the two ways a file's bytes become text.</summary>
unit TestTextDecodingDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The shared decoding rules.</summary>
  [ TestFixture ]
  TTestTextDecoding = class
  public
    /// <summary>Proves a file DDevExtensions writes is decoded as UTF-8 with its byte-order mark reported and left
    /// out, and that one invalid byte raises <c>EEncodingError</c> instead of becoming U+FFFD.  The settings file
    /// was decoded leniently, so its callers' handlers for a non-UTF-8 file never ran and the replacement
    /// character was saved back.</summary>
    [ Test ]
    procedure Strict_RefusesInvalidUtf8;
    /// <summary>Proves a source file is decoded by its byte-order mark ( UTF-8, UTF-16 LE and BE ), otherwise as
    /// UTF-8 when valid, otherwise as ANSI, so an older unit with an accented letter is still read.</summary>
    [ Test ]
    procedure Source_BomThenUtf8ThenAnsi;
    /// <summary>Proves an invalid byte after a UTF-8 mark raises <c>EEncodingError</c>, as the unit says, and is not read as
    /// ANSI.</summary>
    [ Test ]
    procedure Source_InvalidAfterTheMark_Raises;
    /// <summary>Proves a UTF-16 file cut in the middle of a character raises <c>EEncodingError</c> in either byte order: its
    /// last byte was dropped without a word.  A file of the mark alone is an empty text.</summary>
    [ Test ]
    procedure Source_Utf16CutInACharacter_Raises;
    /// <summary>Proves the Decirculariser, which works on UTF-8 bytes, reads through the same rule: valid UTF-8
    /// comes back byte for byte, a byte-order mark is dropped, and an ANSI unit is turned into UTF-8 rather than
    /// passed on as invalid bytes.</summary>
    [ Test ]
    procedure Decirculariser_UsesTheSourceRule;
    /// <summary>A source text written is read back the same, mark first, and an empty one writes nothing.</summary>
    [ Test ]
    procedure WriteSource_IsReadBackAndEmptyWritesNothing;
    /// <summary>A disk that takes only part of the text raises, wherever it fills up.  The short count was ignored, so
    /// Compile Backup put a cut-off copy in place of the last good one.</summary>
    [ Test ]
    procedure WriteSource_RaisesWhenTheDiskIsFull;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Math, TextDecoding, DecirculariserCore;

type
  /// <summary>A stream on a disk that fills up: it takes what fits and says so, without an exception, as a file does.</summary>
  TFullDiskStream = class( TStream )
  private
    /// <summary>How many bytes still fit.</summary>
    FLeft: Integer;
  public
    /// <summary>Creates the stream.</summary>
    /// <param name="ACapacity">How many bytes fit.</param>
    constructor Create( ACapacity: Integer );
    /// <summary>Takes as many bytes as still fit.</summary>
    /// <param name="Buffer">The bytes; not kept.</param>
    /// <param name="Count">How many there are.</param>
    /// <returns>How many were taken.</returns>
    function Write( const Buffer; Count: Longint ): Longint; override;
  end;

procedure TTestTextDecoding.Strict_RefusesInvalidUtf8;
begin
  var bHasBom       : Boolean;
  Assert.AreEqual( 'caf'#$00E9, DecodeUtf8Strict( TBytes.Create( $63, $61, $66, $C3, $A9 ), bHasBom ) );
  Assert.IsFalse( bHasBom );
  Assert.AreEqual( 'x', DecodeUtf8Strict( TBytes.Create( $EF, $BB, $BF, $78 ), bHasBom ), 'the mark is not text' );
  Assert.IsTrue( bHasBom );
  Assert.AreEqual( '', DecodeUtf8Strict( nil, bHasBom ), 'an empty file' );
  Assert.WillRaise(
    procedure
    var
      bBom          : Boolean;
    begin
      DecodeUtf8Strict( TBytes.Create( $63, $61, $66, $E9 ), bBom ); // "café" in ANSI
    end, EEncodingError );
  Assert.WillRaise(
    procedure
    var
      bBom          : Boolean;
    begin
      DecodeUtf8Strict( TBytes.Create( $EF, $BB, $BF, $FF ), bBom );
    end, EEncodingError, 'an invalid byte after the mark' );
end;

procedure TTestTextDecoding.Source_BomThenUtf8ThenAnsi;
begin
  Assert.AreEqual( 'x'#$00E9, DecodeSourceText( TBytes.Create( $EF, $BB, $BF, $78, $C3, $A9 ) ), 'UTF-8 mark' );
  Assert.AreEqual( 'xy', DecodeSourceText( TBytes.Create( $FF, $FE, $78, $00, $79, $00 ) ), 'UTF-16 LE mark' );
  Assert.AreEqual( 'xy', DecodeSourceText( TBytes.Create( $FE, $FF, $00, $78, $00, $79 ) ), 'UTF-16 BE mark' );
  Assert.AreEqual( 'x'#$00E9, DecodeSourceText( TBytes.Create( $78, $C3, $A9 ) ), 'valid UTF-8 with no mark' );
  Assert.AreEqual( TEncoding.ANSI.GetString( TBytes.Create( $78, $E9 ) ), DecodeSourceText( TBytes.Create( $78, $E9 ) ),
    'not UTF-8: ANSI' );
  Assert.AreEqual( '', DecodeSourceText( nil ), 'an empty file' );
end;

procedure TTestTextDecoding.Source_InvalidAfterTheMark_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      DecodeSourceText( TBytes.Create( $EF, $BB, $BF, $78, $E9 ) );
    end, EEncodingError );
end;

procedure TTestTextDecoding.Source_Utf16CutInACharacter_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      DecodeSourceText( TBytes.Create( $FF, $FE, $41, $00, $42 ) );
    end, EEncodingError, 'little-endian' );
  Assert.WillRaise(
    procedure
    begin
      DecodeSourceText( TBytes.Create( $FE, $FF, $00, $41, $00 ) );
    end, EEncodingError, 'big-endian' );
  Assert.AreEqual( '', DecodeSourceText( TBytes.Create( $FF, $FE ) ), 'the mark alone' );
end;

procedure TTestTextDecoding.Decirculariser_UsesTheSourceRule;
begin
  var sUtf8         := DecodeSourceBytes( TBytes.Create( $78, $C3, $A9 ) );
  Assert.AreEqual( 3, Length( sUtf8 ), 'valid UTF-8 keeps its three bytes' );
  Assert.AreEqual( 'x'#$00E9, UTF8ToString( sUtf8 ) );
  sUtf8             := DecodeSourceBytes( TBytes.Create( $EF, $BB, $BF, $78 ) );
  Assert.AreEqual( 1, Length( sUtf8 ), 'the mark is dropped' );
  sUtf8             := DecodeSourceBytes( TBytes.Create( $78, $E9 ) );
  Assert.AreEqual( TEncoding.ANSI.GetString( TBytes.Create( $78, $E9 ) ), UTF8ToString( sUtf8 ),
    'an ANSI unit becomes UTF-8' );
end;

constructor TFullDiskStream.Create( ACapacity: Integer );
begin
  inherited Create;
  FLeft             := ACapacity;
end;

function TFullDiskStream.Write( const Buffer; Count: Longint ): Longint;
begin
  Result            := Min( Count, FLeft );
  Dec( FLeft, Result );
end;

procedure TTestTextDecoding.WriteSource_IsReadBackAndEmptyWritesNothing;
begin
  var oStream       := TBytesStream.Create;
  try
    WriteUtf8Source( oStream, '' );
    Assert.AreEqual<Int64>( 0, oStream.Size, 'an empty text' );
    WriteUtf8Source( oStream, UTF8String( 'unit X; // caf'#$00E9 ) );
    var aBytes      := Copy( oStream.Bytes, 0, Integer( oStream.Size ) );
    Assert.AreEqual<Byte>( $EF, aBytes[ 0 ], 'the mark comes first' );
    Assert.AreEqual( 'unit X; // caf'#$00E9, DecodeSourceText( aBytes ) );
  finally
    oStream.Free;
  end;
end;

procedure TTestTextDecoding.WriteSource_RaisesWhenTheDiskIsFull;
const
  cText             = UTF8String( 'unit X;' );
begin
  for var iCapacity := 0 to 3 + Length( cText ) do
  begin
    var oStream     := TFullDiskStream.Create( iCapacity );
    try
      var bRaised   := False;
      try
        WriteUtf8Source( oStream, cText );
      except
        on EWriteError do
          bRaised   := True;
      end;
      Assert.AreEqual( iCapacity < 3 + Length( cText ), bRaised, Format( 'room for %d bytes', [ iCapacity ] ) );
    finally
      oStream.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestTextDecoding );

end.
