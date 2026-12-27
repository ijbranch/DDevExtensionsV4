{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IconData;

/// <summary>
/// Reads an <c>.ico</c> file and hands out its images.  Free of ToolsAPI, so it can be tested; <c>ProjectResource</c>
/// adds loading from and saving to a project.
/// </summary>

interface

uses
  Winapi.Windows, System.Classes;

type
  /// <summary>Decoded metadata for a single image inside an icon resource.</summary>
  TIconResourceItem = record
    /// <summary>Image width and height in pixels (zero in the directory means 256).</summary>
    Width, Height: Integer;
    /// <summary>Number of colours in the palette (0 means truecolour).</summary>
    Colors: Integer;
    /// <summary>Bitplane count.</summary>
    Planes: Integer;
    /// <summary>Bits per pixel.</summary>
    BitCount: Integer;
    /// <summary>True when the image payload is PNG/MNG rather than DIB.</summary>
    IsPng: Boolean;
    /// <summary>Size in bytes of the image payload.</summary>
    ImageDataSize: LongInt;
    /// <summary>Pointer into the icon stream where the image payload begins.</summary>
    ImageData: Pointer;
  end;

  /// <summary>
  /// In-memory representation of a Win32 icon group resource (.ico file).
  /// </summary>
  TIconData = class( TObject )
  private
    /// <summary>Owned TMemoryStream holding the raw .ico bytes.</summary>
    FStream: TStream;
    /// <summary>Cached HICON returned by GetPaintIcon; freed lazily.</summary>
    FPaintIcon: HICON;
    /// <summary>Image index that FPaintIcon was created for; -1 when invalid.</summary>
    FPaintIconIndex: Integer;
    /// <summary>Last loaded source filename; empty when no icon is loaded.</summary>
    FFileName: string;
    /// <summary>Returns the number of images in the icon directory.</summary>
    /// <returns>Number of images the icon directory declares; 0 when the stream is shorter than the header.</returns>
    function GetCount: Integer;
    /// <summary>Returns the start pointer of the underlying memory buffer.</summary>
    /// <returns>Start of the icon bytes, or nil when the stream is empty.</returns>
    function GetData: Pointer;
    /// <summary>Decodes the icon directory entry at Index.</summary>
    /// <param name="Index">Image index within the icon directory.</param>
    /// <returns>The decoded metadata, with ImageData pointing into the stream.</returns>
    /// <exception cref="EListError">Raised when Index is outside 0..Count-1.</exception>
    /// <exception cref="EReadError">Raised when the entry or its image lies outside the icon data.</exception>
    function GetImage( Index: Integer ): TIconResourceItem;
    /// <summary>Releases the cached HICON and resets FPaintIconIndex to -1.</summary>
    procedure DestroyPaintIcon;
  protected
    /// <summary>Direct access to the underlying memory buffer.</summary>
    property Data: Pointer read GetData;
  public
    /// <summary>Initialises an empty icon resource.</summary>
    constructor Create;
    /// <summary>Releases the cached HICON and the backing stream.</summary>
    destructor Destroy; override;

    /// <summary>Returns (and caches) an HICON for the image at Index.</summary>
    /// <param name="Index">Image index within the icon directory.</param>
    /// <returns>The icon handle (owned by this object; 0 when the image could not be converted).</returns>
    function GetPaintIcon( Index: Integer ): HICON;

    /// <summary>Replaces the contents with an .ico file on disk, once all of it has been checked: when the file cannot
    /// be read or is not an icon, the icon held now and its file name stay.</summary>
    /// <param name="AFileName">Path of the .ico file.</param>
    /// <exception cref="EFOpenError">Raised when the file cannot be opened.</exception>
    /// <exception cref="EReadError">Raised when the file is not an icon, or is cut short.</exception>
    procedure LoadFromIconFile( const AFileName: string );
    /// <summary>Empties the buffer and releases the cached HICON.</summary>
    procedure Clear;

    /// <summary>Number of images in the icon directory.</summary>
    property Count: Integer read GetCount;
    /// <summary>Indexed accessor for decoded image metadata.</summary>
    property Images[ Index: Integer ]: TIconResourceItem read GetImage;
    /// <summary>The file the icon was loaded from; empty when no icon is loaded.</summary>
    property FileName: string read FFileName;
    /// <summary>Underlying memory stream containing the .ico bytes.</summary>
    property Stream: TStream read FStream;
  end;

implementation

uses
  System.SysUtils, System.RTLConsts;

type
{$ALIGN 2}
  PIconHeader = ^TIconHeader;
  TIconHeader = record
    wReserved: Word;
    wType: Word;
    cwCount: Word;
  end;

  PIconResDirectory = ^TIconResDirectory;
  TIconResDirectory = packed record
    bWidth: Byte;
    bHeight: Byte;
    bColorCount: Byte;
    bReserved: Byte;
    wPlanes: Word;
    wBitCount: Word;
    lBytesInRes: LongInt;
    wNameOrdinal: Word;
  end;

  PIconDirectory = ^TIconDirectory;
  TIconDirectory = record
    bWidth: Byte;
    bHeight: Byte;
    wColors: Word;
    lReserved: LongInt;
    lDIBSize: LongInt;
    lDIBOffset: LongInt;
  end;
{$ALIGN 8}

  { TIconData }

constructor TIconData.Create;
begin
  inherited Create;
  FStream           := TMemoryStream.Create;
  FPaintIconIndex   := -1;
end;

destructor TIconData.Destroy;
begin
  DestroyPaintIcon;
  FStream.Free;
  inherited Destroy;
end;

procedure TIconData.DestroyPaintIcon;
begin
  if FPaintIcon <> 0 then
    DestroyIcon( FPaintIcon );
  FPaintIconIndex   := -1;
  FPaintIcon        := 0;
end;

procedure TIconData.Clear;
begin
  DestroyPaintIcon;
  Stream.Size       := 0;
  FFileName         := '';
end;

function TIconData.GetCount: Integer;
begin
  if ( Data = nil ) or ( Stream.Size < SizeOf( TIconHeader ) ) then
    Result          := 0
  else
    Result          := PIconHeader( Data ).cwCount;
end;

function TIconData.GetData: Pointer;
begin
  if Stream.Size = 0 then
    Result          := nil
  else
    Result          := TMemoryStream( Stream ).Memory;
end;

function TIconData.GetImage( Index: Integer ): TIconResourceItem;
type
  PInt64 = ^Int64;
  TPngHeader = array[ 0..7 ] of AnsiChar;
const
  PNGHeader         : TPngHeader = #137'PNG'#13#10#26#10;
  MNGHeader         : TPngHeader = #138'MNG'#13#10#26#10;
var
  Directory         : PIconHeader;
  P                 : PIconDirectory;
begin
  if ( Data <> nil ) and ( Index >= 0 ) and ( Index < Count ) then
  begin
    Directory       := Data;
    Inc( Directory );
    P               := PIconDirectory( Directory );
    Inc( P, Index );

    // The directory entry and the image it points to come from the .ico file: check both lie
    // inside the stream before anything is read through them.
    if ( SizeOf( TIconHeader ) + Int64( Index + 1 ) * SizeOf( TIconDirectory ) > Stream.Size ) or
      ( P.lDIBOffset < 0 ) or ( P.lDIBSize <= 0 ) or
      ( Int64( P.lDIBOffset ) + P.lDIBSize > Stream.Size ) or
      ( P.lDIBSize < SizeOf( TBitmapInfoHeader ) ) then
      raise EReadError.CreateFmt( 'Icon image %d lies outside the icon data (corrupt icon file)', [ Index ] );

    Result.Width    := P.bWidth;
    if Result.Width = 0 then
      Result.Width  := 256;
    Result.Height   := P.bHeight;
    if Result.Height = 0 then
      Result.Height := 256;

    Result.Colors   := P.wColors;
    Result.ImageDataSize := P.lDIBSize;
    Result.ImageData := PAnsiChar( Data ) + P.lDIBOffset;

    { Handle BMP and PNG icons }
    Result.IsPng    := ( Result.ImageDataSize > SizeOf( Int64 ) ) and
      ( ( PInt64( Result.ImageData )^ = PInt64( @PngHeader )^ ) or
      ( PInt64( Result.ImageData )^ = PInt64( @MngHeader )^ ) );
    if Result.IsPng then
    begin
      Result.Planes := 1;
      Result.BitCount := 32;
    end
    else
    begin
      Result.Planes := PBitmapInfoHeader( Result.ImageData ).biPlanes;
      Result.BitCount := PBitmapInfoHeader( Result.ImageData ).biBitCount;
    end;
  end
  else
    raise EListError.CreateFmt( SListIndexError, [ Index ] );
end;

function TIconData.GetPaintIcon( Index: Integer ): HICON;
var
  Item              : TIconResourceItem;
begin
  if FPaintIconIndex <> Index then
  begin
    DestroyPaintIcon;
    Item            := Images[ Index ];
    FPaintIcon      := CreateIconFromResourceEx( Item.ImageData, Item.ImageDataSize, True, $00030000,
      Item.Width, Item.Height, 0 );
    FPaintIconIndex := Index;
  end;
  Result            := FPaintIcon;
end;

procedure TIconData.LoadFromIconFile( const AFileName: string );
begin
  var Loaded        := TIconData.Create;
  try
    TMemoryStream( Loaded.FStream ).LoadFromFile( AFileName );
    if ( Loaded.Count = 0 ) or ( PIconHeader( Loaded.Data ).wReserved <> 0 ) or
      ( PIconHeader( Loaded.Data ).wType <> IMAGE_ICON ) then
      raise EReadError.CreateFmt( '"%s" is not an icon file', [ AFileName ] );
    for var I := 0 to Loaded.Count - 1 do
      Loaded.GetImage( I ); // raises when the image lies outside the file

    DestroyPaintIcon;
    var Previous    := FStream;
    FStream         := Loaded.FStream;
    Loaded.FStream  := Previous;
    FFileName       := AFileName;
  finally
    Loaded.Free;
  end;
end;

end.
