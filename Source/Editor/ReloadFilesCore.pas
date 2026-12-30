{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ReloadFilesCore;

/// <summary>
/// The part of Reload Changed Files that needs no IDE: what happens to a changed file, and the copy of an editor's text a diff tool compares with the file
/// on disk.
/// </summary>

interface

uses
  System.SysUtils;

type
  /// <summary>What happens to an open file that has changed on disk.</summary>
  TReloadChoice = (
    /// <summary>Nothing: the IDE never reloads it, so asking about it would not end.</summary>
    rcIgnore,
    /// <summary>It is listed in the window.</summary>
    rcAsk,
    /// <summary>It is reloaded without a question.</summary>
    rcReload
    );

/// <summary>Decides as the IDE does, but for unsaved changes, which are never given up without a question.</summary>
/// <param name="ACanReload">The IDE can reload the file now.</param>
/// <param name="AHasDependents">Other open files depend on it, which is why the IDE cannot reload it now.</param>
/// <param name="AModified">It has unsaved changes.</param>
/// <param name="ANoPrompt">The IDE asks for no question.</param>
/// <param name="AAskForUnmodified">The IDE's option to ask before it reloads a file without unsaved changes.</param>
/// <returns>What to do with it.</returns>
function ChooseReload( ACanReload, AHasDependents, AModified, ANoPrompt, AAskForUnmodified: Boolean ): TReloadChoice;

/// <summary>An editor's text in the encoding its file has on disk, so that a diff tool compares like with like: with
/// the same byte-order mark, else as UTF-8 without one when the file is valid UTF-8, else as ANSI.</summary>
/// <param name="AText">The editor's text, UTF-8 encoded.</param>
/// <param name="ADiskBytes">The whole file as it is on disk.</param>
/// <returns>The text's bytes, with the byte-order mark the file has.</returns>
function EncodeLikeDisk( const AText: UTF8String; const ADiskBytes: TBytes ): TBytes;

implementation

uses
  TextDecoding;

function ChooseReload( ACanReload, AHasDependents, AModified, ANoPrompt, AAskForUnmodified: Boolean ): TReloadChoice;
begin
  if not ACanReload and not AHasDependents then // a project group
    Result          := rcIgnore
  else if AModified or ( AAskForUnmodified and not ANoPrompt ) then
    Result          := rcAsk
  else
    Result          := rcReload;
end;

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
