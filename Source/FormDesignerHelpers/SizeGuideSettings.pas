{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit SizeGuideSettings;

/// <summary>
/// The Window Size Guides' settings and rules, free of the IDE so they can be tested outside it: the window sizes
/// offered ( each enabled or not ), their outline colours and line style, whether the designed window's own size is
/// shown, the aspect ratio shown for a size, what the Add dialog accepts, and where the overlay goes.  Taken from Plus
/// Pack's Resolution Selector ( <c>PP.ResolutionSettings</c> ), with its registry storage replaced by the strings
/// <c>TFormDesigner</c> streams to DDevExtensions' XML settings ( <see cref="TSizeGuideStored"/> ).
/// </summary>

interface

uses
  System.Types, System.UITypes,
  Vcl.Graphics;

const
  /// <summary>The largest width or height a guide may have, in pixels: far past any screen, and small enough that the
  /// outline's coordinates, with the caption room and the window's offset added, stay inside 16 bits.</summary>
  cMaxSizeGuideSize = 16383;
  /// <summary>Room below and right of the largest outline ( or the window ) for its caption, in pixels.</summary>
  cCaptionRoom = 28;
  /// <summary>The guides 4.1.x and earlier drew until the user chose others, as <c>SizeGuideNames</c> stores them.
  /// </summary>
  cDefaultSizeGuideNames = 'VGA;SVGA;XGA;WXGA';
  /// <summary>The first field of a stored guide list: the format it is written in.  A value without it is not a
  /// stored list ( nothing stored, or a value from elsewhere ).</summary>
  cSizeGuideListFormat = '1';
  /// <summary>Separates the fields of a stored guide list.  A name holding it is stored escaped.</summary>
  cSizeGuideListSeparator = '|';

type
  /// <summary>One window size the guides can outline on the form designer.</summary>
  TSizeGuide = record
    /// <summary>The name shown in the list, such as SVGA.  May hold commas.</summary>
    Name: string;
    /// <summary>The window width in pixels.</summary>
    Width: Integer;
    /// <summary>The window height in pixels.</summary>
    Height: Integer;
    /// <summary>The aspect ratio as shown, such as 16:9.</summary>
    AspectRatio: string;
    /// <summary>Whether its outline is drawn.</summary>
    Enabled: Boolean;
    /// <summary>Makes a guide, its aspect ratio worked out from its size.</summary>
    /// <param name="AName">The name.</param>
    /// <param name="AWidth">The width in pixels.</param>
    /// <param name="AHeight">The height in pixels.</param>
    /// <param name="AEnabled">Whether its outline is drawn.</param>
    /// <returns>The guide.</returns>
    class function Make( const AName: string; const AWidth, AHeight: Integer; const AEnabled: Boolean ): TSizeGuide; static;
    /// <summary>Reads a guide from its stored form <c>Name,WxH,Ratio,1</c> ( the last part 1 or 0 for enabled ).  The
    /// name is everything before the last three commas, so it may hold commas itself.</summary>
    /// <param name="AValue">The stored form.</param>
    /// <param name="AGuide">The guide read; undefined when the result is False.</param>
    /// <returns>True when the value is well formed, with a width and height from 1 to
    /// <see cref="cMaxSizeGuideSize"/>.</returns>
    class function TryParse( const AValue: string; out AGuide: TSizeGuide ): Boolean; static;
    /// <summary>Writes the guide in the form <see cref="TryParse"/> reads.</summary>
    /// <returns>The stored form.</returns>
    function ToString: string;
    /// <summary>The size as the list and the outline captions show it.</summary>
    /// <returns>Such as <c>800 x 600</c>.</returns>
    function SizeText: string;
  end;

  /// <summary>The line styles an outline may take: those a one-pixel pen draws.</summary>
  TSizeGuidePenStyle = psSolid..psDashDotDot;

  /// <summary>Every guide setting as <c>TFormDesigner</c> streams it to the XML settings, one field per published
  /// property.  Read with <see cref="TSizeGuideSettings.LoadStored"/>, written with
  /// <see cref="TSizeGuideSettings.ToStored"/>.</summary>
  TSizeGuideStored = record
    /// <summary>The guide list ( <c>SizeGuideList</c> ), as <see cref="TSizeGuideSettings.EncodeGuides"/> writes it;
    /// empty when the settings were written by 4.1.x or earlier, which had no list.</summary>
    List: string;
    /// <summary>The names of the enabled guides, separated by semicolons ( <c>SizeGuideNames</c> ): 4.1.x's only
    /// setting of which guides are drawn.  Read only when <see cref="List"/> holds no list; still written, so an
    /// older DDevExtensions reading the same file draws the same guides where it knows them.</summary>
    LegacyNames: string;
    /// <summary>Draw every outline in <see cref="SameColor"/> ( <c>SizeGuideUseSameColor</c> ).</summary>
    UseSameColor: Boolean;
    /// <summary>The one outline colour ( <c>SizeGuideColor</c> ).</summary>
    SameColor: TColor;
    /// <summary>The outline colours used in turn, as <see cref="TSizeGuideSettings.EncodeColors"/> writes them
    /// ( <c>SizeGuideColors</c> ).</summary>
    Colors: string;
    /// <summary>The outline line style ( <c>SizeGuidePenStyle</c> ); one outside
    /// <see cref="TSizeGuidePenStyle"/> reads as the default.</summary>
    PenStyle: TPenStyle;
    /// <summary>Show the designed window's own size under its bottom-left corner ( <c>SizeGuideShowWindowSize</c> ).
    /// </summary>
    ShowWindowSize: Boolean;
  end;

  /// <summary>Every Window Size Guides setting, with their defaults.</summary>
  TSizeGuideSettings = class
  public
    /// <summary>The guides in list order, enabled or not.</summary>
    Guides: TArray<TSizeGuide>;
    /// <summary>Draw every outline in <see cref="SameColor"/>; otherwise each takes the next of <see cref="Colors"/>.
    /// </summary>
    UseSameColor: Boolean;
    /// <summary>The outline colour when <see cref="UseSameColor"/> is on, or when <see cref="Colors"/> is empty.
    /// </summary>
    SameColor: TColor;
    /// <summary>The outline colours used in turn when <see cref="UseSameColor"/> is off.</summary>
    Colors: TArray<TColor>;
    /// <summary>The outline line style.</summary>
    PenStyle: TSizeGuidePenStyle;
    /// <summary>Show the designed window's own size under its bottom-left corner.</summary>
    ShowWindowSize: Boolean;
    /// <summary>Creates the settings with their defaults.</summary>
    constructor Create;
    /// <summary>Sets every setting to its default: the 17 default guides ( VGA, SVGA, XGA and WXGA enabled ), one grey
    /// dotted outline colour as 4.1.x drew, twelve colours for the per-guide choice ( red, blue, green, orange,
    /// purple, teal, fuchsia, maroon, navy, olive, grey and steel blue: each distinct on a light or a dark design
    /// surface ), and the window size shown.</summary>
    procedure SetDefaults;
    /// <summary>Copies every setting of another settings object.</summary>
    /// <param name="ASource">The settings to copy.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">ASource is nil.</exception>
    procedure Assign( const ASource: TSizeGuideSettings );
    /// <summary>Reads the settings from their stored form.  The guide list is <see cref="LoadGuides"/>'s ( 4.1.x's
    /// names migrated when no list is stored ); a stored guide or colour that cannot be read ( the file edited by
    /// hand ) is left out rather than stopping the rest, and a line style out of range takes the default.</summary>
    /// <param name="AStored">The stored settings.</param>
    procedure LoadStored( const AStored: TSizeGuideStored );
    /// <summary>The settings in their stored form; <c>LegacyNames</c> holds the enabled guides' names.</summary>
    /// <returns>The stored settings.</returns>
    function ToStored: TSizeGuideStored;
    /// <summary>The guides whose outline is drawn, in list order.</summary>
    /// <returns>The enabled guides.</returns>
    function EnabledGuides: TArray<TSizeGuide>;
    /// <summary>The names of the enabled guides, in list order, separated by semicolons: 4.1.x's
    /// <c>SizeGuideNames</c>.</summary>
    /// <returns>Such as <c>VGA;SVGA</c>; empty when none is enabled.</returns>
    function EnabledNames: string;
    /// <summary>The colour of an outline.</summary>
    /// <param name="AIndex">The outline's place among the enabled guides, from 0.</param>
    /// <returns><see cref="SameColor"/> when it is in use or there are no colours; otherwise the colours in turn,
    /// starting again after the last.</returns>
    function ColorOf( const AIndex: Integer ): TColor;
    /// <summary>The default guide list: 17 desktop screen sizes from VGA to UHD, in order of width and then height.
    /// </summary>
    /// <returns>The 17 guides; VGA, SVGA, XGA and WXGA enabled.</returns>
    class function DefaultGuides: TArray<TSizeGuide>; static;
    /// <summary>The guide list for a setting that names only the enabled guides ( all 4.1.x wrote ): the default list
    /// with exactly the named guides enabled.  Each name ( case ignored, spaces round it trimmed ) enables the default
    /// guide of that name; every name the default list has kept stands for the size it always did ( <c>HD</c> is
    /// 1366 x 768, as in every earlier version ).  Four names 4.1.x offered are no longer in the default list:
    /// QVGA ( 320 x 240 ), WGA ( 800 x 480 ), XGA+ ( 1152 x 864 ) and SXGA+ ( 1400 x 1050 ).  Each one named is added
    /// to the result as an enabled guide of that size, at its place by width and then height, so no guide enabled in
    /// 4.1.x is lost.  Any other name is passed over without a word; that includes iPhone4, iPhone5, QWXGA and QXGA,
    /// which were in the default list of 4.2.3 to 4.4.16 but never among 4.1.x's names.</summary>
    /// <param name="ANames">The stored <c>SizeGuideNames</c>: names separated by semicolons.</param>
    /// <returns>The 17 default guides, those named enabled and the rest not, with each of the four retired guides
    /// that is named among them, enabled; in order of width and then height.</returns>
    class function GuidesFromLegacyNames( const ANames: string ): TArray<TSizeGuide>; static;
    /// <summary>The guide list to use for what is stored: the stored list when there is one, else the list migrated
    /// from 4.1.x's names, so a choice made in 4.1.x is never lost.</summary>
    /// <param name="AList">The stored list ( <c>SizeGuideList</c> ), empty when none was written.</param>
    /// <param name="ALegacyNames">4.1.x's <c>SizeGuideNames</c>.</param>
    /// <returns>The guides.</returns>
    class function LoadGuides( const AList, ALegacyNames: string ): TArray<TSizeGuide>; static;
    /// <summary>Writes a guide list as one string: the format <see cref="cSizeGuideListFormat"/>, then each guide's
    /// <see cref="TSizeGuide.ToString"/>, separated by <see cref="cSizeGuideListSeparator"/>; a <c>%</c> or a
    /// separator in a field is written <c>%25</c> or <c>%7C</c>.  An empty list is the format alone.</summary>
    /// <param name="AGuides">The guides.</param>
    /// <returns>The stored list.</returns>
    class function EncodeGuides( const AGuides: TArray<TSizeGuide> ): string; static;
    /// <summary>Reads a list <see cref="EncodeGuides"/> wrote.  A guide that cannot be read is left out.</summary>
    /// <param name="AText">The stored list.</param>
    /// <param name="AGuides">The guides read, in order; empty when the result is False.</param>
    /// <returns>True when the text is a stored list ( it starts with the format ), even an empty one; False for an
    /// empty text or one in another form.</returns>
    class function TryDecodeGuides( const AText: string; out AGuides: TArray<TSizeGuide> ): Boolean; static;
    /// <summary>Writes colours as one string: each colour's name or hex value, separated by semicolons.</summary>
    /// <param name="AColors">The colours.</param>
    /// <returns>Such as <c>clBlue;$00A00000</c>; empty for no colours.</returns>
    class function EncodeColors( const AColors: TArray<TColor> ): string; static;
    /// <summary>Reads colours <see cref="EncodeColors"/> wrote.  A part that is not a colour is left out.</summary>
    /// <param name="AText">The stored colours.</param>
    /// <returns>The colours read, in order.</returns>
    class function DecodeColors( const AText: string ): TArray<TColor>; static;
    /// <summary>The settings as stored when nothing has been written: no guide list, 4.1.x's default names, and the
    /// other defaults of <see cref="SetDefaults"/>.</summary>
    /// <returns>The default stored settings.</returns>
    class function DefaultStored: TSizeGuideStored; static;
  end;

/// <summary>Works out an aspect ratio for display.</summary>
/// <param name="AWidth">The width in pixels.</param>
/// <param name="AHeight">The height in pixels.</param>
/// <returns>A common ratio when the size matches one exactly or within 1% ( 16:10 for 1280 x 800, 16:9 for
/// 1366 x 768 ); else the reduced ratio when both terms are 21 or less; else the width over the height to two places
/// ( <c>1.33:1</c> ); an empty string when either dimension is not above zero.</returns>
function AspectRatioOf( const AWidth, AHeight: Integer ): string;

/// <summary>Whether the Add dialog's entries make a guide its OK button may accept.</summary>
/// <param name="AName">The name as typed.</param>
/// <param name="AWidth">The width as typed.</param>
/// <param name="AHeight">The height as typed.</param>
/// <returns>True when the name is not blank and the width and height are whole numbers from 1 to
/// <see cref="cMaxSizeGuideSize"/>.</returns>
function IsValidSizeGuideEntry( const AName, AWidth, AHeight: string ): Boolean;

/// <summary>Where the overlay that paints the outlines goes on the design surface: from the designed window's top-left
/// corner, as wide and tall as the window or the largest outline, whichever is larger in each direction, plus
/// <see cref="cCaptionRoom"/> for the captions.</summary>
/// <param name="AWindow">The designed window's outer rectangle, in the surface's client coordinates.</param>
/// <param name="AGuides">The outlines drawn ( the enabled guides ).</param>
/// <returns>The overlay's bounds, in the same coordinates.</returns>
function SizeGuideOverlayBounds( const AWindow: TRect; const AGuides: TArray<TSizeGuide> ): TRect;

implementation

uses
  System.SysUtils;

type
  /// <summary>A named aspect ratio.</summary>
  TCommonRatio = record
    /// <summary>The width term.</summary>
    W: Integer;
    /// <summary>The height term.</summary>
    H: Integer;
  end;

  /// <summary>A guide 4.1.x could name in <c>SizeGuideNames</c> that the default list no longer offers.</summary>
  TRetiredSizeGuide = record
    /// <summary>The name, as <c>SizeGuideNames</c> stores it.</summary>
    Name: string;
    /// <summary>The width in pixels.</summary>
    Width: Integer;
    /// <summary>The height in pixels.</summary>
    Height: Integer;
  end;

const
  /// <summary>The ratios <see cref="AspectRatioOf"/> names, landscape then portrait.</summary>
  cCommonRatios: array[ 0..13 ] of TCommonRatio = (
    ( W: 4; H: 3 ), ( W: 3; H: 2 ), ( W: 5; H: 3 ), ( W: 5; H: 4 ), ( W: 16; H: 9 ), ( W: 16; H: 10 ), ( W: 21; H: 9 ),
    ( W: 3; H: 4 ), ( W: 2; H: 3 ), ( W: 3; H: 5 ), ( W: 4; H: 5 ), ( W: 9; H: 16 ), ( W: 10; H: 16 ), ( W: 9; H: 21 ) );

  /// <summary>The four names 4.1.x offered that are not in <see cref="TSizeGuideSettings.DefaultGuides"/>, with the
  /// standard display size each stands for, kept so a guide enabled in 4.1.x is still drawn.</summary>
  cRetiredSizeGuides: array[ 0..3 ] of TRetiredSizeGuide = (
    ( Name: 'QVGA'; Width: 320; Height: 240 ),
    ( Name: 'WGA'; Width: 800; Height: 480 ),
    ( Name: 'XGA+'; Width: 1152; Height: 864 ),
    ( Name: 'SXGA+'; Width: 1400; Height: 1050 ) );

  /// <summary>The default outline line style: dotted, as 4.1.x drew.</summary>
  cDefaultPenStyle = psDot;
  /// <summary>The default outline colour: grey, as 4.1.x drew.</summary>
  cDefaultSameColor = clGray;

function IsValidSizeGuideEntry( const AName, AWidth, AHeight: string ): Boolean;
begin
  var iWidth        := StrToIntDef( AWidth, 0 );
  var iHeight       := StrToIntDef( AHeight, 0 );
  Result            := ( Trim( AName ) <> '' ) and ( iWidth > 0 ) and ( iHeight > 0 ) and ( iWidth <= cMaxSizeGuideSize ) and
    ( iHeight <= cMaxSizeGuideSize );
end;

function SizeGuideOverlayBounds( const AWindow: TRect; const AGuides: TArray<TSizeGuide> ): TRect;
begin
  var iWidth        := AWindow.Width;
  var iHeight       := AWindow.Height;
  for var rGuide in AGuides do
  begin
    if rGuide.Width > iWidth then
      iWidth        := rGuide.Width;
    if rGuide.Height > iHeight then
      iHeight       := rGuide.Height;
  end;
  Result            := Rect( AWindow.Left, AWindow.Top, AWindow.Left + iWidth + cCaptionRoom, AWindow.Top + iHeight + cCaptionRoom );
end;

/// <summary>The greatest common divisor of two whole numbers above zero.</summary>
/// <param name="A">The first number.</param>
/// <param name="B">The second number.</param>
/// <returns>The greatest number dividing both.</returns>
function GreatestCommonDivisor( A, B: Integer ): Integer;
begin
  while B <> 0 do
  begin
    var iRest       := A mod B;
    A               := B;
    B               := iRest;
  end;
  Result            := A;
end;

function AspectRatioOf( const AWidth, AHeight: Integer ): string;
begin
  if ( AWidth <= 0 ) or ( AHeight <= 0 ) then
    Exit( '' );
  for var rRatio in cCommonRatios do
    if Int64( AWidth ) * rRatio.H = Int64( AHeight ) * rRatio.W then
      Exit( Format( '%d:%d', [ rRatio.W, rRatio.H ] ) );
  var fActual       := AWidth / AHeight;
  for var rRatio in cCommonRatios do
    if Abs( fActual - rRatio.W / rRatio.H ) <= 0.01 * ( rRatio.W / rRatio.H ) then
      Exit( Format( '%d:%d', [ rRatio.W, rRatio.H ] ) );
  var iDivisor      := GreatestCommonDivisor( AWidth, AHeight );
  if ( AWidth div iDivisor <= 21 ) and ( AHeight div iDivisor <= 21 ) then
    Exit( Format( '%d:%d', [ AWidth div iDivisor, AHeight div iDivisor ] ) );
  Result            := FormatFloat( '0.00', fActual, TFormatSettings.Invariant ) + ':1';
end;

/// <summary>Reads a colour by its name ( <c>clBlue</c> ) or number ( <c>$00A00000</c> ).</summary>
/// <param name="AValue">The text.</param>
/// <param name="AColor">The colour read; undefined when the result is False.</param>
/// <returns>True when the text is a colour.</returns>
function TryStringToColor( const AValue: string; out AColor: TColor ): Boolean;
begin
  var iColor: Integer;
  Result            := IdentToColor( AValue, iColor );
  if not Result then
    Result          := TryStrToInt( AValue, iColor );
  if Result then
    AColor          := TColor( iColor );
end;

/// <summary>Escapes a field of a stored guide list, so it holds no separator.</summary>
/// <param name="AValue">The field.</param>
/// <returns>The field with <c>%</c> written <c>%25</c> and the separator <c>%7C</c>.</returns>
function EscapeField( const AValue: string ): string;
begin
  Result            := AValue.Replace( '%', '%25' ).Replace( cSizeGuideListSeparator, '%7C' );
end;

/// <summary>Reverses <see cref="EscapeField"/>.</summary>
/// <param name="AValue">The escaped field.</param>
/// <returns>The field.</returns>
function UnescapeField( const AValue: string ): string;
begin
  // Every % in an escaped field starts %25 or %7C, so %7C is matched only where it was written for a separator
  Result            := AValue.Replace( '%7C', cSizeGuideListSeparator ).Replace( '%25', '%' );
end;

{ TSizeGuide }

class function TSizeGuide.Make( const AName: string; const AWidth, AHeight: Integer; const AEnabled: Boolean ): TSizeGuide;
begin
  Result.Name       := AName;
  Result.Width      := AWidth;
  Result.Height     := AHeight;
  Result.AspectRatio := AspectRatioOf( AWidth, AHeight );
  Result.Enabled    := AEnabled;
end;

class function TSizeGuide.TryParse( const AValue: string; out AGuide: TSizeGuide ): Boolean;
begin
  var saParts       := AValue.Split( [ ',' ] );
  var iCount        := Length( saParts );
  if iCount < 4 then
    Exit( False );
  var saSize        := saParts[ iCount - 3 ].Split( [ 'x' ] );
  if ( Length( saSize ) <> 2 ) or not TryStrToInt( saSize[ 0 ].Trim, AGuide.Width ) or
    not TryStrToInt( saSize[ 1 ].Trim, AGuide.Height ) or ( AGuide.Width <= 0 ) or ( AGuide.Height <= 0 ) or
    ( AGuide.Width > cMaxSizeGuideSize ) or ( AGuide.Height > cMaxSizeGuideSize ) then
    Exit( False );
  var sEnabled      := saParts[ iCount - 1 ].Trim;
  if ( sEnabled <> '0' ) and ( sEnabled <> '1' ) then
    Exit( False );
  AGuide.Enabled    := sEnabled = '1';
  AGuide.AspectRatio := saParts[ iCount - 2 ];
  AGuide.Name       := string.Join( ',', saParts, 0, iCount - 3 );
  // A blank name would show as an empty row in the list
  Result            := Trim( AGuide.Name ) <> '';
end;

function TSizeGuide.ToString: string;
begin
  Result            := Format( '%s,%dx%d,%s,%d', [ Name, Width, Height, AspectRatio, Ord( Enabled ) ] );
end;

function TSizeGuide.SizeText: string;
begin
  Result            := Format( '%d x %d', [ Width, Height ] );
end;

{ TSizeGuideSettings }

constructor TSizeGuideSettings.Create;
begin
  inherited Create;
  SetDefaults;
end;

class function TSizeGuideSettings.DefaultGuides: TArray<TSizeGuide>;
begin
  Result            := [ TSizeGuide.Make( 'VGA', 640, 480, True ), TSizeGuide.Make( 'SVGA', 800, 600, True ),
    TSizeGuide.Make( 'XGA', 1024, 768, True ), TSizeGuide.Make( '720p', 1280, 720, False ),
    TSizeGuide.Make( 'WXGA', 1280, 800, True ), TSizeGuide.Make( 'SXGA', 1280, 1024, False ),
    TSizeGuide.Make( 'HD', 1366, 768, False ), TSizeGuide.Make( 'WXGA+', 1440, 900, False ),
    TSizeGuide.Make( 'HD+', 1600, 900, False ), TSizeGuide.Make( 'UXGA', 1600, 1200, False ),
    TSizeGuide.Make( 'WSXGA+', 1680, 1050, False ), TSizeGuide.Make( 'FHD', 1920, 1080, False ),
    TSizeGuide.Make( 'WUXGA', 1920, 1200, False ), TSizeGuide.Make( 'QHD', 2560, 1440, False ),
    TSizeGuide.Make( 'WQXGA', 2560, 1600, False ), TSizeGuide.Make( 'UWQHD', 3440, 1440, False ),
    TSizeGuide.Make( 'UHD', 3840, 2160, False ) ];
end;

class function TSizeGuideSettings.GuidesFromLegacyNames( const ANames: string ): TArray<TSizeGuide>;
begin
  Result            := DefaultGuides;
  for var iI := 0 to High( Result ) do
    Result[ iI ].Enabled := False;
  for var sStored in ANames.Split( [ ';' ] ) do
  begin
    var sName       := Trim( sStored );
    var bFound      := False;
    for var iI := 0 to High( Result ) do
      if SameText( sName, Result[ iI ].Name ) then
      begin
        // Also finds a retired guide already put in, when its name is stored twice
        Result[ iI ].Enabled := True;
        bFound      := True;
      end;
    if bFound then
      Continue;
    for var rRetired in cRetiredSizeGuides do
      if SameText( sName, rRetired.Name ) then
      begin
        // Put in before the first guide that is wider, or as wide and taller, so the list keeps its order
        var iAt     := Length( Result );
        for var iI := High( Result ) downto 0 do
          if ( Result[ iI ].Width > rRetired.Width ) or
            ( ( Result[ iI ].Width = rRetired.Width ) and ( Result[ iI ].Height > rRetired.Height ) ) then
            iAt     := iI;
        Insert( TSizeGuide.Make( rRetired.Name, rRetired.Width, rRetired.Height, True ), Result, iAt );
      end;
  end;
end;

class function TSizeGuideSettings.LoadGuides( const AList, ALegacyNames: string ): TArray<TSizeGuide>;
begin
  if not TryDecodeGuides( AList, Result ) then
    Result          := GuidesFromLegacyNames( ALegacyNames );
end;

class function TSizeGuideSettings.EncodeGuides( const AGuides: TArray<TSizeGuide> ): string;
begin
  Result            := cSizeGuideListFormat;
  for var rGuide in AGuides do
    Result          := Result + cSizeGuideListSeparator + EscapeField( rGuide.ToString );
end;

class function TSizeGuideSettings.TryDecodeGuides( const AText: string; out AGuides: TArray<TSizeGuide> ): Boolean;
begin
  AGuides           := nil;
  var saFields      := AText.Split( [ cSizeGuideListSeparator ] );
  Result            := ( Length( saFields ) > 0 ) and ( saFields[ 0 ] = cSizeGuideListFormat );
  if not Result then
    Exit;
  for var iI := 1 to High( saFields ) do
  begin
    var rGuide: TSizeGuide;
    if TSizeGuide.TryParse( UnescapeField( saFields[ iI ] ), rGuide ) then
      AGuides       := AGuides + [ rGuide ];
  end;
  // Entries stored but none readable is a damaged list, not one the user emptied ( that is the format field alone ):
  // not read, so the guides come from the legacy names rather than vanishing
  if ( Length( saFields ) > 1 ) and ( AGuides = nil ) then
    Result          := False;
end;

class function TSizeGuideSettings.EncodeColors( const AColors: TArray<TColor> ): string;
begin
  Result            := '';
  for var iI := 0 to High( AColors ) do
  begin
    if iI > 0 then
      Result        := Result + ';';
    Result          := Result + ColorToString( AColors[ iI ] );
  end;
end;

class function TSizeGuideSettings.DecodeColors( const AText: string ): TArray<TColor>;
begin
  Result            := nil;
  for var sValue in AText.Split( [ ';' ] ) do
  begin
    var iColor: TColor;
    if TryStringToColor( Trim( sValue ), iColor ) then
      Result        := Result + [ iColor ];
  end;
end;

class function TSizeGuideSettings.DefaultStored: TSizeGuideStored;
begin
  var oDefaults     := TSizeGuideSettings.Create;
  try
    Result          := oDefaults.ToStored;
  finally
    oDefaults.Free;
  end;
  // No list written: the guides come from the names, as for a file 4.1.x wrote with its defaults
  Result.List       := '';
  Result.LegacyNames := cDefaultSizeGuideNames;
end;

procedure TSizeGuideSettings.SetDefaults;
begin
  Guides            := DefaultGuides;
  UseSameColor      := True;
  SameColor         := cDefaultSameColor;
  // The fourth is orange and the last steel blue
  Colors            := [ TColors.Red, TColors.Blue, TColors.Green, TColor( $0000A5FF ), TColors.Purple, TColors.Teal,
    TColors.Fuchsia, TColors.Maroon, TColors.Navy, TColors.Olive, TColors.Gray, TColor( $00B48246 ) ];
  PenStyle          := cDefaultPenStyle;
  ShowWindowSize    := True;
end;

procedure TSizeGuideSettings.Assign( const ASource: TSizeGuideSettings );
begin
  if ASource = nil then
    raise EArgumentNilException.Create( 'TSizeGuideSettings.Assign: no source' );
  Guides            := Copy( ASource.Guides );
  UseSameColor      := ASource.UseSameColor;
  SameColor         := ASource.SameColor;
  Colors            := Copy( ASource.Colors );
  PenStyle          := ASource.PenStyle;
  ShowWindowSize    := ASource.ShowWindowSize;
end;

procedure TSizeGuideSettings.LoadStored( const AStored: TSizeGuideStored );
begin
  Guides            := LoadGuides( AStored.List, AStored.LegacyNames );
  UseSameColor      := AStored.UseSameColor;
  SameColor         := AStored.SameColor;
  Colors            := DecodeColors( AStored.Colors );
  if ( AStored.PenStyle >= Low( TSizeGuidePenStyle ) ) and ( AStored.PenStyle <= High( TSizeGuidePenStyle ) ) then
    PenStyle        := AStored.PenStyle
  else
    PenStyle        := cDefaultPenStyle;
  ShowWindowSize    := AStored.ShowWindowSize;
end;

function TSizeGuideSettings.ToStored: TSizeGuideStored;
begin
  Result.List       := EncodeGuides( Guides );
  Result.LegacyNames := EnabledNames;
  Result.UseSameColor := UseSameColor;
  Result.SameColor  := SameColor;
  Result.Colors     := EncodeColors( Colors );
  Result.PenStyle   := PenStyle;
  Result.ShowWindowSize := ShowWindowSize;
end;

function TSizeGuideSettings.EnabledGuides: TArray<TSizeGuide>;
begin
  Result            := nil;
  for var rGuide in Guides do
    if rGuide.Enabled then
      Result        := Result + [ rGuide ];
end;

function TSizeGuideSettings.EnabledNames: string;
begin
  var saNames: TArray<string> := nil;
  for var rGuide in EnabledGuides do
    saNames         := saNames + [ rGuide.Name ];
  Result            := string.Join( ';', saNames );
end;

function TSizeGuideSettings.ColorOf( const AIndex: Integer ): TColor;
begin
  if UseSameColor or ( Length( Colors ) = 0 ) then
    Result          := SameColor
  else
    Result          := Colors[ AIndex mod Length( Colors ) ];
end;

end.
