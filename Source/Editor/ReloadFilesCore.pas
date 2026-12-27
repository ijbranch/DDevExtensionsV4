{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ReloadFilesCore;

/// <summary>
/// The part of Reload Changed Files that needs no IDE: the copy of an editor's text a diff tool compares with the file
/// on disk.
/// </summary>

interface

uses
  System.SysUtils;

/// <summary>An editor's text in the encoding its file has on disk, so that a diff tool compares like with like: with
/// the same byte-order mark, else as UTF-8 without one when the file is valid UTF-8, else as ANSI.</summary>
/// <param name="AText">The editor's text, UTF-8 encoded.</param>
/// <param name="ADiskBytes">The whole file as it is on disk.</param>
/// <returns>The text's bytes, with the byte-order mark the file has.</returns>
function EncodeLikeDisk( const AText: UTF8String; const ADiskBytes: TBytes ): TBytes;

implementation

uses
  TextDecoding;

function EncodeLikeDisk( const AText: UTF8String; const ADiskBytes: TBytes ): TBytes;
begin

  var oEncoding     : TEncoding := nil;
  if TEncoding.GetBufferEncoding( ADiskBytes, oEncoding, nil ) > 0 then
    Exit( oEncoding.GetPreamble + oEncoding.GetBytes( UTF8ToString( AText ) ) );

  var bHasBom       : Boolean;
  try
    DecodeUtf8Strict( ADiskBytes, bHasBom );
    Result          := BytesOf( AText );
  except
    // Not UTF-8: a unit saved in the system's ANSI code page
    on EEncodingError do
      Result        := TEncoding.ANSI.GetBytes( UTF8ToString( AText ) );
  end;

end;

end.
