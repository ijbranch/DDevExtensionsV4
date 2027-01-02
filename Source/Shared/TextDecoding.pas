{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>How a file's bytes become text, and an editor's text a file: the two rules every reader uses ( 2026-12-15: five readers had their
/// own, and the settings file's decoded leniently, so a damaged byte was turned into U+FFFD and saved back ).
/// </summary>
/// <remarks>RTL only, so the test suite links it.  A file DDevExtensions writes itself is read strictly, so damage
/// stops the reader instead of being rewritten; a source file someone else wrote is read the way the compiler
/// reads it.</remarks>
unit TextDecoding;

interface

uses
  System.SysUtils, System.Classes;

/// <summary>Decodes a file DDevExtensions writes as UTF-8 ( settings, project groups ), refusing any invalid byte.
/// </summary>
/// <param name="ABytes">The file's bytes.</param>
/// <param name="AHasBom">True when they start with a UTF-8 byte-order mark ( not part of the text ).</param>
/// <returns>The text.</returns>
/// <exception cref="System.SysUtils.EEncodingError">The bytes are not valid UTF-8; decoding them anyway would
/// change the text when it is written back.</exception>
function DecodeUtf8Strict( const ABytes: TBytes; out AHasBom: Boolean ): string;

/// <summary>Decodes a source file: by its byte-order mark when it has one ( UTF-8 or UTF-16 ), otherwise as UTF-8
/// when the bytes are valid UTF-8, otherwise as ANSI ( an older unit ).</summary>
/// <param name="ABytes">The file's bytes.</param>
/// <returns>The text, without the byte-order mark.</returns>
/// <exception cref="System.SysUtils.EEncodingError">The bytes after a byte-order mark are not valid in the encoding it
/// names, a UTF-16 file cut in the middle of a character among them.
/// Not read as ANSI: the mark says they are not, and a reader that writes the text back would damage it.</exception>
function DecodeSourceText( const ABytes: TBytes ): string;

/// <summary>Writes a source text as UTF-8 with its byte-order mark.</summary>
/// <param name="AStream">Receives the mark and the text; nothing for an empty text.</param>
/// <param name="AText">The text, already UTF-8.</param>
/// <exception cref="System.Classes.EWriteError">The stream did not take everything ( a full disk ).</exception>
procedure WriteUtf8Source( AStream: TStream; const AText: UTF8String );

implementation

uses
  Winapi.Windows;

function DecodeUtf8Strict( const ABytes: TBytes; out AHasBom: Boolean ): string;
begin
  AHasBom           := ( Length( ABytes ) >= 3 ) and ( ABytes[ 0 ] = $EF ) and ( ABytes[ 1 ] = $BB ) and
    ( ABytes[ 2 ] = $BF );
  var oStrict       := TUTF8Encoding.Create( CP_UTF8, MB_ERR_INVALID_CHARS, 0 );
  try
    if AHasBom then
      Result        := oStrict.GetString( ABytes, 3, Length( ABytes ) - 3 )
    else
      Result        := oStrict.GetString( ABytes );
  finally
    oStrict.Free;
  end;
end;

function DecodeSourceText( const ABytes: TBytes ): string;
begin
  var oEncoding     : TEncoding := nil;
  var iPreamble     := TEncoding.GetBufferEncoding( ABytes, oEncoding, nil );
  // The RTL drops the odd byte without a word ( TBigEndianUnicodeEncoding descends from TUnicodeEncoding )
  if ( iPreamble > 0 ) and ( oEncoding is TUnicodeEncoding ) and Odd( Length( ABytes ) - iPreamble ) then
    raise EEncodingError.Create( 'The UTF-16 text ends in the middle of a character' );
  if ( oEncoding <> nil ) and ( iPreamble > 0 ) then
    Exit( oEncoding.GetString( ABytes, iPreamble, Length( ABytes ) - iPreamble ) );

  var oStrict       := TUTF8Encoding.Create( CP_UTF8, MB_ERR_INVALID_CHARS, 0 );
  try
    try
      Result        := oStrict.GetString( ABytes );
    except
      // Not UTF-8: a unit saved in the system's ANSI code page
      on EEncodingError do
        Result      := TEncoding.ANSI.GetString( ABytes );
    end;
  finally
    oStrict.Free;
  end;
end;

procedure WriteUtf8Source( AStream: TStream; const AText: UTF8String );
const
  Utf8Bom           : array[ 0..2 ] of Byte = ( $EF, $BB, $BF );
begin
  if AText = '' then
    Exit;
  // Not Write: it reports a full disk only in its result
  AStream.WriteBuffer( Utf8Bom, Length( Utf8Bom ) );
  AStream.WriteBuffer( AText[ 1 ], Length( AText ) );
end;

end.
