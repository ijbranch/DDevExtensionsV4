{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestSizeGuideSettingsDUnitX;

/// <summary>
/// Tests for <c>SizeGuideSettings</c>, the Window Size Guides' settings and rules.  The rules and settings cases are
/// Plus Pack's <c>PlusPack.Tests.ResolutionRules</c> and <c>PlusPack.Tests.ResolutionSettings</c>, ported with the unit
/// ( its registry store replaced by the stored strings ); the migration and stored-string cases are new.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two rules outside the settings: what the Add dialog lets through, and where the overlay goes.</summary>
  [ TestFixture ]
  TTestSizeGuideRules = class
  public
    /// <summary>Proves an entry needs a name that is not blank and a whole width and height from 1 to 16383: 0, -1,
    /// 16384, an empty or non-numeric size, and a blank name are each refused on their own.</summary>
    [ Test ]
    procedure Entry_NameAndSizesInRange;
    /// <summary>Proves the overlay starts at the window's corner and reaches the window's edge or the largest outline,
    /// whichever is further, in each direction separately, plus 28 pixels for the captions; with no outlines it covers
    /// the window and the caption room.</summary>
    [ Test ]
    procedure OverlayBounds_WindowOrLargestOutlinePlusCaptionRoom;
  end;

  /// <summary>The settings: the stored form of a guide, the aspect ratio shown for it, the defaults, the colours, and
  /// the stored strings <c>TFormDesigner</c> streams to the XML settings, with 4.1.x's names migrated.</summary>
  [ TestFixture ]
  TTestSizeGuideSettings = class
  public
    /// <summary>Proves the ratio shown: a common ratio exactly ( 1280 x 800 is 16:10, not 8:5 ) or within 1% ( 1366 x
    /// 768 is 16:9 ), else the reduced terms when small ( 10:7 ), else a decimal ( 1.43:1 ), and nothing for a zero
    /// size.</summary>
    [ Test ]
    procedure AspectRatio_CommonReducedOrDecimal;
    /// <summary>Proves a guide is written as <c>Name,WxH,Ratio,Flag</c>, typed out here, and survives it, a name
    /// holding commas included: the name is everything before the last three commas.</summary>
    [ Test ]
    procedure Guide_RoundTrip_NameWithCommas;
    /// <summary>Proves every part of a well-formed stored guide is read: name, width, height, ratio and flag; spaces
    /// round the size and the flag are accepted; and the ratio is kept as stored, not worked out again.</summary>
    [ Test ]
    procedure TryParse_WellFormed_EveryPart;
    /// <summary>Proves malformed stored forms are refused: nothing, garbage, too few parts, a zero, negative,
    /// unreadable or over-the-cap width or height ( the cap itself accepted ), a size with one or three numbers, an
    /// enabled flag other than 0 or 1, a blank name.</summary>
    [ Test ]
    procedure TryParse_Malformed_Refused;
    /// <summary>Proves every one of the 17 default guides, typed out here: its name, size, ratio and whether it is
    /// enabled ( VGA, SVGA, XGA and WXGA only ), in order of width then height; a typo in any entry fails it.</summary>
    [ Test ]
    procedure DefaultGuides_EveryEntry;
    /// <summary>Proves the other defaults: one grey dotted colour ( 4.1.x's look ), each of the twelve per-guide
    /// colours typed out here in order, the window size shown.</summary>
    [ Test ]
    procedure Defaults_ColourStyleWindowSize;
    /// <summary>Proves the outline colours: the one colour when it is chosen or the list is empty, else the list in
    /// turn, starting again after the last.</summary>
    [ Test ]
    procedure ColorOf_SameOrCycling;
    /// <summary>Proves only enabled guides are drawn, in list order, and their names are joined for 4.1.x.</summary>
    [ Test ]
    procedure EnabledGuides_InOrder;
    /// <summary>Proves the stored list gives back every guide in order, enabled or not, with names holding commas, the
    /// separator, a percent sign and the text of an escape ( %7C, %25 ) unchanged.</summary>
    [ Test ]
    procedure GuideList_RoundTrip_AwkwardNames;
    /// <summary>Proves an emptied list is stored as a list and reads back empty, rather than as the defaults or a
    /// migration.</summary>
    [ Test ]
    procedure GuideList_Empty_StaysEmpty;
    /// <summary>Proves text that is not a stored list ( nothing, or no format field ) is refused, a list whose entries
    /// are all unreadable is refused too ( damage, so the legacy names are used, not an empty list ), and a stored
    /// list keeps the guides it can read and leaves out the rest.</summary>
    [ Test ]
    procedure GuideList_NotAListOrBadEntries;
    /// <summary>Proves each of the 11 names 4.1.x wrote that the default list still has, typed out here with its
    /// size, enables exactly the default guide of that size and no other, case and spaces ignored.</summary>
    [ Test ]
    procedure Migration_EveryLegacyName_EnablesItsSize;
    /// <summary>Proves <c>HD</c> still means 1366 x 768, as in every earlier version: named in a 4.1.x setting it
    /// enables that guide alone, and not 1280 x 720 ( 720p ), whatever its case, alone or among other names.</summary>
    [ Test ]
    procedure Migration_LegacyHD_Enables1366x768;
    /// <summary>Proves each of the four names 4.1.x offered that the default list no longer has ( QVGA, WGA, XGA+ and
    /// SXGA+, typed out here with their sizes ) is added as an enabled guide of that size at its place by width then
    /// height, once even when named twice, so no guide enabled in 4.1.x is lost; and that the names round it are
    /// still enabled.</summary>
    [ Test ]
    procedure Migration_DroppedNames_RestLoad;
    /// <summary>Proves a name in neither the default list nor 4.1.x's four retired names, typed out here, is passed
    /// over without an exception: it adds no guide and enables none, and the names round it are still enabled.
    /// </summary>
    [ Test ]
    procedure Migration_UnknownName_Skipped;
    /// <summary>Proves a 4.1.x setting naming several guides enables exactly those, in the default list's order, an
    /// unknown name is ignored, and an empty setting enables none.</summary>
    [ Test ]
    procedure Migration_SeveralUnknownOrNone;
    /// <summary>Proves the load decision: with no list stored the 4.1.x names decide; with a list stored, even an empty
    /// one, the names are not read.</summary>
    [ Test ]
    procedure LoadGuides_ListWinsOverLegacyNames;
    /// <summary>Proves nothing stored ( <c>DefaultStored</c>, as <c>TFormDesigner.Init</c> sets it ) reads as the
    /// defaults, through the 4.1.x default names.</summary>
    [ Test ]
    procedure LoadStored_NothingStored_Defaults;
    /// <summary>Proves every setting written to its stored form is read back unchanged, and the names written for
    /// 4.1.x are the enabled guides'.</summary>
    [ Test ]
    procedure Stored_RoundTrip;
    /// <summary>Proves stored values that cannot be read are left out or replaced by the default: a bad colour in the
    /// list, and a line style outside solid to dash-dot-dot.</summary>
    [ Test ]
    procedure LoadStored_BadValues_SkippedOrDefaulted;
    /// <summary>Proves Assign copies every setting, and the copy's guides and colours do not share the source's arrays.
    /// </summary>
    [ Test ]
    procedure Assign_CopiesEverySetting;
  end;

implementation

uses
  System.SysUtils, System.Types, System.UITypes,
  Vcl.Graphics,
  SizeGuideSettings;

{ TTestSizeGuideRules }

procedure TTestSizeGuideRules.Entry_NameAndSizesInRange;
begin
  Assert.IsTrue( IsValidSizeGuideEntry( 'SVGA', '800', '600' ), 'ordinary' );
  Assert.IsTrue( IsValidSizeGuideEntry( 'Tiny', '1', '1' ), 'smallest' );
  Assert.IsTrue( IsValidSizeGuideEntry( 'Huge', '16383', '16383' ), 'largest' );
  Assert.IsTrue( IsValidSizeGuideEntry( ' padded ', '800', '600' ), 'a name with spaces round it' );
  Assert.IsFalse( IsValidSizeGuideEntry( '', '800', '600' ), 'no name' );
  Assert.IsFalse( IsValidSizeGuideEntry( '   ', '800', '600' ), 'blank name' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'W0', '0', '600' ), 'width 0' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'H0', '800', '0' ), 'height 0' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'Wneg', '-1', '600' ), 'width -1' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'Hneg', '800', '-1' ), 'height -1' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'Wbig', '16384', '600' ), 'width past the largest' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'Hbig', '800', '16384' ), 'height past the largest' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'Wempty', '', '600' ), 'no width' );
  Assert.IsFalse( IsValidSizeGuideEntry( 'Htext', '800', 'abc' ), 'height not a number' );
end;

procedure TTestSizeGuideRules.OverlayBounds_WindowOrLargestOutlinePlusCaptionRoom;
begin
  Assert.AreEqual( 28, cCaptionRoom );
  var rWindow       := Rect( 100, 50, 100 + 400, 50 + 300 );
  // No outlines: the window and the caption room
  var rBounds       := SizeGuideOverlayBounds( rWindow, nil );
  Assert.AreEqual( 100, rBounds.Left );
  Assert.AreEqual( 50, rBounds.Top );
  Assert.AreEqual( 100 + 400 + 28, rBounds.Right );
  Assert.AreEqual( 50 + 300 + 28, rBounds.Bottom );
  // One outline wider but shorter, one taller but narrower: each direction takes its own largest
  var aGuides: TArray<TSizeGuide> := [ TSizeGuide.Make( 'Wide', 640, 200, True ), TSizeGuide.Make( 'Tall', 300, 480, True ),
    TSizeGuide.Make( 'Small', 320, 240, True ) ];
  rBounds           := SizeGuideOverlayBounds( rWindow, aGuides );
  Assert.AreEqual( 100, rBounds.Left );
  Assert.AreEqual( 50, rBounds.Top );
  Assert.AreEqual( 100 + 640 + 28, rBounds.Right, 'widest outline' );
  Assert.AreEqual( 50 + 480 + 28, rBounds.Bottom, 'tallest outline' );
  // An outline exactly the window's size changes nothing
  aGuides           := [ TSizeGuide.Make( 'Same', 400, 300, True ) ];
  rBounds           := SizeGuideOverlayBounds( rWindow, aGuides );
  Assert.AreEqual( 100 + 400 + 28, rBounds.Right );
  Assert.AreEqual( 50 + 300 + 28, rBounds.Bottom );
end;

{ TTestSizeGuideSettings }

procedure TTestSizeGuideSettings.AspectRatio_CommonReducedOrDecimal;
begin
  Assert.AreEqual( '16:10', AspectRatioOf( 1280, 800 ) );
  Assert.AreEqual( '16:9', AspectRatioOf( 1366, 768 ) );
  Assert.AreEqual( '4:3', AspectRatioOf( 640, 480 ) );
  Assert.AreEqual( '9:16', AspectRatioOf( 1080, 1920 ) );
  Assert.AreEqual( '10:7', AspectRatioOf( 1000, 700 ) );
  Assert.AreEqual( '1.43:1', AspectRatioOf( 1001, 700 ) );
  Assert.AreEqual( '', AspectRatioOf( 0, 480 ) );
  Assert.AreEqual( '', AspectRatioOf( 640, -1 ) );
end;

procedure TTestSizeGuideSettings.Guide_RoundTrip_NameWithCommas;
begin
  Assert.AreEqual( 'XGA,1024x768,4:3,1', TSizeGuide.Make( 'XGA', 1024, 768, True ).ToString, False );
  Assert.AreEqual( 'SVGA,800x600,4:3,0', TSizeGuide.Make( 'SVGA', 800, 600, False ).ToString, False );
  var rIn           := TSizeGuide.Make( 'Big, wide, screen', 1920, 1080, True );
  Assert.AreEqual( 'Big, wide, screen,1920x1080,16:9,1', rIn.ToString, False );
  var rOut: TSizeGuide;
  Assert.IsTrue( TSizeGuide.TryParse( rIn.ToString, rOut ), rIn.ToString );
  Assert.AreEqual( 'Big, wide, screen', rOut.Name, False );
  Assert.AreEqual( 1920, rOut.Width );
  Assert.AreEqual( 1080, rOut.Height );
  Assert.AreEqual( '16:9', rOut.AspectRatio, False );
  Assert.IsTrue( rOut.Enabled );
  rIn.Enabled       := False;
  Assert.IsTrue( TSizeGuide.TryParse( rIn.ToString, rOut ) );
  Assert.IsFalse( rOut.Enabled );
end;

procedure TTestSizeGuideSettings.TryParse_WellFormed_EveryPart;
begin
  var rOut: TSizeGuide;
  Assert.IsTrue( TSizeGuide.TryParse( 'XGA,1024x768,4:3,1', rOut ), 'enabled' );
  Assert.AreEqual( 'XGA', rOut.Name, False );
  Assert.AreEqual( 1024, rOut.Width );
  Assert.AreEqual( 768, rOut.Height );
  Assert.AreEqual( '4:3', rOut.AspectRatio, False );
  Assert.IsTrue( rOut.Enabled );
  Assert.IsTrue( TSizeGuide.TryParse( 'Big, wide, screen,1920x1080,16:9,0', rOut ), 'a name with commas, not enabled' );
  Assert.AreEqual( 'Big, wide, screen', rOut.Name, False );
  Assert.AreEqual( 1920, rOut.Width );
  Assert.AreEqual( 1080, rOut.Height );
  Assert.AreEqual( '16:9', rOut.AspectRatio, False );
  Assert.IsFalse( rOut.Enabled );
  // Spaces round the size and the flag are accepted
  Assert.IsTrue( TSizeGuide.TryParse( 'Mine, 500 x 400 ,5:4, 1 ', rOut ), 'spaces' );
  Assert.AreEqual( 'Mine', rOut.Name, False );
  Assert.AreEqual( 500, rOut.Width );
  Assert.AreEqual( 400, rOut.Height );
  Assert.IsTrue( rOut.Enabled );
  // The ratio is kept as stored, even one that does not fit the size ( the file edited by hand )
  Assert.IsTrue( TSizeGuide.TryParse( 'Odd,640x480,16:9,1', rOut ) );
  Assert.AreEqual( '16:9', rOut.AspectRatio, False );
end;

procedure TTestSizeGuideSettings.TryParse_Malformed_Refused;
begin
  var rOut: TSizeGuide;
  Assert.IsFalse( TSizeGuide.TryParse( '', rOut ), 'nothing' );
  Assert.IsFalse( TSizeGuide.TryParse( 'garbage', rOut ), 'garbage' );
  Assert.IsFalse( TSizeGuide.TryParse( ',,,', rOut ), 'separators alone' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x480,4:3', rOut ), 'no enabled flag' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,0x480,4:3,1', rOut ), 'zero width' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x0,4:3,1', rOut ), 'zero height' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,-640x480,4:3,1', rOut ), 'negative width' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,abcx480,4:3,1', rOut ), 'unreadable width' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640,4:3,1', rOut ), 'one number for the size' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x480x2,4:3,1', rOut ), 'three numbers for the size' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x480,4:3,', rOut ), 'an empty flag' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x480,4:3,yes', rOut ), 'a word for the flag' );
  Assert.IsFalse( TSizeGuide.TryParse( ',640x480,4:3,1', rOut ), 'an empty name' );
  Assert.IsTrue( TSizeGuide.TryParse( 'Tiny,1x1,1:1,0', rOut ), 'the smallest' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640by480,4:3,1', rOut ), 'no x' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640xabc,4:3,1', rOut ), 'unreadable height' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x480,4:3,2', rOut ), 'flag not 0 or 1' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,16384x480,4:3,1', rOut ), 'wider than the cap' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x16384,4:3,1', rOut ), 'taller than the cap' );
  Assert.IsFalse( TSizeGuide.TryParse( 'VGA,640x-480,4:3,1', rOut ), 'negative height' );
  Assert.IsFalse( TSizeGuide.TryParse( ' ,640x480,4:3,1', rOut ), 'a blank name' );
  Assert.IsTrue( TSizeGuide.TryParse( 'VGA,16383x16383,1:1,1', rOut ), 'the cap itself' );
  Assert.IsTrue( TSizeGuide.TryParse( 'VGA,640x480,4:3,1', rOut ), 'the well-formed control case' );
end;

procedure TTestSizeGuideSettings.DefaultGuides_EveryEntry;
type
  TExpected = record
    Name: string;
    Width, Height: Integer;
    Ratio: string;
    Enabled: Boolean;
  end;
const
  cExpected: array[ 0..16 ] of TExpected = (
    ( Name: 'VGA'; Width: 640; Height: 480; Ratio: '4:3'; Enabled: True ),
    ( Name: 'SVGA'; Width: 800; Height: 600; Ratio: '4:3'; Enabled: True ),
    ( Name: 'XGA'; Width: 1024; Height: 768; Ratio: '4:3'; Enabled: True ),
    ( Name: '720p'; Width: 1280; Height: 720; Ratio: '16:9'; Enabled: False ),
    ( Name: 'WXGA'; Width: 1280; Height: 800; Ratio: '16:10'; Enabled: True ),
    ( Name: 'SXGA'; Width: 1280; Height: 1024; Ratio: '5:4'; Enabled: False ),
    ( Name: 'HD'; Width: 1366; Height: 768; Ratio: '16:9'; Enabled: False ),
    ( Name: 'WXGA+'; Width: 1440; Height: 900; Ratio: '16:10'; Enabled: False ),
    ( Name: 'HD+'; Width: 1600; Height: 900; Ratio: '16:9'; Enabled: False ),
    ( Name: 'UXGA'; Width: 1600; Height: 1200; Ratio: '4:3'; Enabled: False ),
    ( Name: 'WSXGA+'; Width: 1680; Height: 1050; Ratio: '16:10'; Enabled: False ),
    ( Name: 'FHD'; Width: 1920; Height: 1080; Ratio: '16:9'; Enabled: False ),
    ( Name: 'WUXGA'; Width: 1920; Height: 1200; Ratio: '16:10'; Enabled: False ),
    ( Name: 'QHD'; Width: 2560; Height: 1440; Ratio: '16:9'; Enabled: False ),
    ( Name: 'WQXGA'; Width: 2560; Height: 1600; Ratio: '16:10'; Enabled: False ),
    ( Name: 'UWQHD'; Width: 3440; Height: 1440; Ratio: '2.39:1'; Enabled: False ),
    ( Name: 'UHD'; Width: 3840; Height: 2160; Ratio: '16:9'; Enabled: False ) );
begin
  var aGuides       := TSizeGuideSettings.DefaultGuides;
  Assert.AreEqual( 17, Length( aGuides ), 'count' );
  // Every default is within the cap and survives its stored form
  for var rDefault in aGuides do
  begin
    var rRead: TSizeGuide;
    Assert.IsTrue( TSizeGuide.TryParse( rDefault.ToString, rRead ), rDefault.ToString );
    Assert.AreEqual( rDefault.ToString, rRead.ToString, False );
  end;
  // In order of width, then height, with no size twice
  for var iI := 1 to High( aGuides ) do
    Assert.IsTrue( ( aGuides[ iI ].Width > aGuides[ iI - 1 ].Width ) or
      ( ( aGuides[ iI ].Width = aGuides[ iI - 1 ].Width ) and ( aGuides[ iI ].Height > aGuides[ iI - 1 ].Height ) ),
      'order at ' + IntToStr( iI ) );
  for var iI := 0 to High( cExpected ) do
  begin
    var sAt         := Format( 'entry %d ( %s )', [ iI, cExpected[ iI ].Name ] );
    Assert.AreEqual( cExpected[ iI ].Name, aGuides[ iI ].Name, False, sAt );
    Assert.AreEqual( cExpected[ iI ].Width, aGuides[ iI ].Width, sAt );
    Assert.AreEqual( cExpected[ iI ].Height, aGuides[ iI ].Height, sAt );
    Assert.AreEqual( cExpected[ iI ].Ratio, aGuides[ iI ].AspectRatio, False, sAt );
    Assert.IsTrue( cExpected[ iI ].Enabled = aGuides[ iI ].Enabled, sAt + ' enabled' );
  end;
end;

procedure TTestSizeGuideSettings.Defaults_ColourStyleWindowSize;
const
  // As $00BBGGRR: red, blue, green, orange, purple, teal, fuchsia, maroon, navy, olive, grey, steel blue
  cExpected: array[ 0..11 ] of Integer = ( $000000FF, $00FF0000, $00008000, $0000A5FF, $00800080, $00808000, $00FF00FF,
    $00000080, $00800000, $00008080, $00808080, $00B48246 );
begin
  var oSettings     := TSizeGuideSettings.Create;
  try
    Assert.AreEqual( 17, Length( oSettings.Guides ) );
    Assert.IsTrue( oSettings.UseSameColor );
    Assert.AreEqual( Integer( clGray ), Integer( oSettings.SameColor ) );
    Assert.AreEqual( Ord( psDot ), Ord( oSettings.PenStyle ) );
    Assert.AreEqual( 12, Length( oSettings.Colors ) );
    for var iI := 0 to High( cExpected ) do
      Assert.AreEqual( cExpected[ iI ], Integer( oSettings.Colors[ iI ] ), 'colour ' + IntToStr( iI ) );
    Assert.IsTrue( oSettings.ShowWindowSize );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.ColorOf_SameOrCycling;
begin
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.SameColor := clGreen;
    oSettings.Colors := [ clRed, clBlue ];
    oSettings.UseSameColor := True;
    Assert.AreEqual( Integer( clGreen ), Integer( oSettings.ColorOf( 1 ) ) );
    oSettings.UseSameColor := False;
    Assert.AreEqual( Integer( clRed ), Integer( oSettings.ColorOf( 0 ) ) );
    Assert.AreEqual( Integer( clBlue ), Integer( oSettings.ColorOf( 1 ) ) );
    Assert.AreEqual( Integer( clRed ), Integer( oSettings.ColorOf( 2 ) ) );
    Assert.AreEqual( Integer( clBlue ), Integer( oSettings.ColorOf( 3 ) ) );
    oSettings.Colors := nil;
    Assert.AreEqual( Integer( clGreen ), Integer( oSettings.ColorOf( 0 ) ) );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.EnabledGuides_InOrder;
begin
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.Guides := [ TSizeGuide.Make( 'A', 1, 1, True ), TSizeGuide.Make( 'B', 2, 2, False ), TSizeGuide.Make( 'C', 3, 3, True ) ];
    var aEnabled    := oSettings.EnabledGuides;
    Assert.AreEqual( 2, Length( aEnabled ) );
    Assert.AreEqual( 'A', aEnabled[ 0 ].Name, False );
    Assert.AreEqual( 'C', aEnabled[ 1 ].Name, False );
    Assert.AreEqual( 'A;C', oSettings.EnabledNames, False );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.GuideList_RoundTrip_AwkwardNames;
begin
  var aIn: TArray<TSizeGuide> := [ TSizeGuide.Make( 'B', 800, 600, False ), TSizeGuide.Make( 'A; "semi", colon', 1024, 768, True ),
    TSizeGuide.Make( 'Pipe | and %', 640, 480, True ), TSizeGuide.Make( 'Looks escaped %7C %25 %', 320, 240, False ),
    TSizeGuide.Make( '|', 1, 2, True ) ];
  var sStored       := TSizeGuideSettings.EncodeGuides( aIn );
  // The separator splits only between guides: the format plus five
  Assert.AreEqual( 6, Length( sStored.Split( [ cSizeGuideListSeparator ] ) ), sStored );
  var aOut: TArray<TSizeGuide>;
  Assert.IsTrue( TSizeGuideSettings.TryDecodeGuides( sStored, aOut ), sStored );
  Assert.AreEqual( Length( aIn ), Length( aOut ), sStored );
  for var iI := 0 to High( aIn ) do
  begin
    Assert.AreEqual( aIn[ iI ].Name, aOut[ iI ].Name, False, 'name ' + IntToStr( iI ) );
    Assert.AreEqual( aIn[ iI ].Width, aOut[ iI ].Width, 'width ' + IntToStr( iI ) );
    Assert.AreEqual( aIn[ iI ].Height, aOut[ iI ].Height, 'height ' + IntToStr( iI ) );
    Assert.AreEqual( aIn[ iI ].AspectRatio, aOut[ iI ].AspectRatio, False, 'ratio ' + IntToStr( iI ) );
    Assert.IsTrue( aIn[ iI ].Enabled = aOut[ iI ].Enabled, 'enabled ' + IntToStr( iI ) );
  end;
end;

procedure TTestSizeGuideSettings.GuideList_Empty_StaysEmpty;
begin
  var sStored       := TSizeGuideSettings.EncodeGuides( nil );
  Assert.AreEqual( cSizeGuideListFormat, sStored, False );
  var aOut: TArray<TSizeGuide>;
  Assert.IsTrue( TSizeGuideSettings.TryDecodeGuides( sStored, aOut ), 'an empty list is a list' );
  Assert.AreEqual( 0, Length( aOut ) );
  Assert.AreEqual( 0, Length( TSizeGuideSettings.LoadGuides( sStored, cDefaultSizeGuideNames ) ), 'no migration over it' );
end;

procedure TTestSizeGuideSettings.GuideList_NotAListOrBadEntries;
begin
  var aOut: TArray<TSizeGuide>;
  Assert.IsFalse( TSizeGuideSettings.TryDecodeGuides( '', aOut ), 'nothing stored' );
  Assert.IsFalse( TSizeGuideSettings.TryDecodeGuides( 'VGA,640x480,4:3,1', aOut ), 'no format field' );
  Assert.IsFalse( TSizeGuideSettings.TryDecodeGuides( '2|VGA,640x480,4:3,1', aOut ), 'another format' );
  Assert.AreEqual( 0, Length( aOut ), 'nothing given back on refusal' );
  // Entries stored but none readable is damage, not a list the user emptied: refused, so the legacy names are used
  Assert.IsFalse( TSizeGuideSettings.TryDecodeGuides( '1|garbage|X,0x0,?,1', aOut ), 'no entry readable' );
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.Guides := TSizeGuideSettings.LoadGuides( '1|garbage', 'VGA;SVGA' );
    Assert.AreEqual( 'VGA;SVGA', oSettings.EnabledNames, False, 'a damaged list falls back to the legacy names' );
  finally
    oSettings.Free;
  end;
  Assert.IsTrue( TSizeGuideSettings.TryDecodeGuides( '1|VGA,640x480,4:3,1|garbage|X,0x0,?,1||SVGA,800x600,4:3,0', aOut ) );
  Assert.AreEqual( 2, Length( aOut ) );
  Assert.AreEqual( 'VGA', aOut[ 0 ].Name, False );
  Assert.IsTrue( aOut[ 0 ].Enabled );
  Assert.AreEqual( 'SVGA', aOut[ 1 ].Name, False );
  Assert.IsFalse( aOut[ 1 ].Enabled );
end;

procedure TTestSizeGuideSettings.Migration_EveryLegacyName_EnablesItsSize;
type
  TLegacy = record
    Name: string;
    Width, Height: Integer;
  end;
const
  // The names 4.1.x wrote that are still offered, typed out with their sizes
  cLegacy: array[ 0..10 ] of TLegacy = (
    ( Name: 'VGA'; Width: 640; Height: 480 ), ( Name: 'SVGA'; Width: 800; Height: 600 ),
    ( Name: 'XGA'; Width: 1024; Height: 768 ), ( Name: 'WXGA'; Width: 1280; Height: 800 ),
    ( Name: 'HD'; Width: 1366; Height: 768 ), ( Name: 'WXGA+'; Width: 1440; Height: 900 ),
    ( Name: 'UXGA'; Width: 1600; Height: 1200 ), ( Name: 'WSXGA+'; Width: 1680; Height: 1050 ),
    ( Name: 'FHD'; Width: 1920; Height: 1080 ), ( Name: 'WUXGA'; Width: 1920; Height: 1200 ),
    ( Name: 'QHD'; Width: 2560; Height: 1440 ) );
begin
  for var rLegacy in cLegacy do
  begin
    var saForms: TArray<string> := [ rLegacy.Name, ' ' + LowerCase( rLegacy.Name ) + ' ' ];
    for var sForm in saForms do
    begin
      var aGuides   := TSizeGuideSettings.GuidesFromLegacyNames( sForm );
      Assert.AreEqual( 17, Length( aGuides ), sForm );
      var iEnabled  := 0;
      for var rGuide in aGuides do
        if rGuide.Enabled then
        begin
          Inc( iEnabled );
          Assert.AreEqual( rLegacy.Width, rGuide.Width, '"' + sForm + '" width' );
          Assert.AreEqual( rLegacy.Height, rGuide.Height, '"' + sForm + '" height' );
          Assert.AreEqual( rLegacy.Name, rGuide.Name, False, '"' + sForm + '" keeps its name' );
        end;
      Assert.AreEqual( 1, iEnabled, '"' + sForm + '" enables exactly one guide' );
    end;
  end;
end;

procedure TTestSizeGuideSettings.Migration_LegacyHD_Enables1366x768;
begin
  var saForms: TArray<string> := [ 'HD', ' hd ', 'Hd' ];
  for var sForm in saForms do
  begin
    var iEnabled    := 0;
    for var rGuide in TSizeGuideSettings.GuidesFromLegacyNames( sForm ) do
      if rGuide.Enabled then
      begin
        Inc( iEnabled );
        Assert.AreEqual( 1366, rGuide.Width, '"' + sForm + '" width' );
        Assert.AreEqual( 768, rGuide.Height, '"' + sForm + '" height' );
        Assert.AreEqual( 'HD', rGuide.Name, False, '"' + sForm + '" name' );
      end;
    Assert.AreEqual( 1, iEnabled, '"' + sForm + '" enables exactly one guide: not 1280 x 720 as well' );
  end;
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( 'VGA;HD;FHD' );
    Assert.AreEqual( 'VGA;HD;FHD', oSettings.EnabledNames, False );
    // 1280 x 720 has a name of its own
    oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( '720P' );
    Assert.AreEqual( '720p', oSettings.EnabledNames, False );
    Assert.AreEqual( 1280, oSettings.EnabledGuides[ 0 ].Width );
    Assert.AreEqual( 720, oSettings.EnabledGuides[ 0 ].Height );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.Migration_DroppedNames_RestLoad;
type
  TRetired = record
    Name: string;
    Width, Height: Integer;
    Ratio: string;
    // Its place in the list when it alone is named
    Index: Integer;
  end;
const
  cRetired: array[ 0..3 ] of TRetired = (
    ( Name: 'QVGA'; Width: 320; Height: 240; Ratio: '4:3'; Index: 0 ),
    ( Name: 'WGA'; Width: 800; Height: 480; Ratio: '5:3'; Index: 1 ),
    ( Name: 'XGA+'; Width: 1152; Height: 864; Ratio: '4:3'; Index: 3 ),
    ( Name: 'SXGA+'; Width: 1400; Height: 1050; Ratio: '4:3'; Index: 7 ) );
begin
  var oSettings     := TSizeGuideSettings.Create;
  try
    for var rRetired in cRetired do
    begin
      var saForms: TArray<string> := [ rRetired.Name, ' ' + LowerCase( rRetired.Name ) + ' ' ];
      for var sForm in saForms do
      begin
        oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( sForm );
        Assert.AreEqual( 18, Length( oSettings.Guides ), '"' + sForm + '": the 17 defaults and this one' );
        var rGuide  := oSettings.Guides[ rRetired.Index ];
        Assert.AreEqual( rRetired.Name, rGuide.Name, False, '"' + sForm + '" place and name' );
        Assert.AreEqual( rRetired.Width, rGuide.Width, '"' + sForm + '" width' );
        Assert.AreEqual( rRetired.Height, rGuide.Height, '"' + sForm + '" height' );
        Assert.AreEqual( rRetired.Ratio, rGuide.AspectRatio, False, '"' + sForm + '" ratio' );
        Assert.IsTrue( rGuide.Enabled, '"' + sForm + '" enabled' );
        Assert.AreEqual( rRetired.Name, oSettings.EnabledNames, False, '"' + sForm + '" enables nothing else' );
      end;
      // Among names still offered, and named twice: added once, the others still enabled
      oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( 'UHD;' + rRetired.Name + ';VGA;' + rRetired.Name );
      Assert.AreEqual( 18, Length( oSettings.Guides ), rRetired.Name + ' named twice is added once' );
      Assert.AreEqual( 3, Length( oSettings.EnabledGuides ), rRetired.Name + ' among others' );
    end;
    // All four, out of order, with names still offered: every one enabled, the whole list in order of width then height
    oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( 'SXGA+;VGA;XGA+;HD;QVGA;UXGA;WGA' );
    Assert.AreEqual( 21, Length( oSettings.Guides ) );
    Assert.AreEqual( 'QVGA;VGA;WGA;XGA+;HD;SXGA+;UXGA', oSettings.EnabledNames, False );
    Assert.AreEqual( 'QVGA', oSettings.Guides[ 0 ].Name, False );
    Assert.AreEqual( 'WGA', oSettings.Guides[ 2 ].Name, False );
    Assert.AreEqual( 'XGA+', oSettings.Guides[ 5 ].Name, False );
    Assert.AreEqual( 'SXGA+', oSettings.Guides[ 10 ].Name, False );
    for var iI := 1 to High( oSettings.Guides ) do
      Assert.IsTrue( ( oSettings.Guides[ iI ].Width > oSettings.Guides[ iI - 1 ].Width ) or
        ( ( oSettings.Guides[ iI ].Width = oSettings.Guides[ iI - 1 ].Width ) and
        ( oSettings.Guides[ iI ].Height > oSettings.Guides[ iI - 1 ].Height ) ), 'order at ' + IntToStr( iI ) );
    // The default list itself is not changed by it
    Assert.AreEqual( 17, Length( TSizeGuideSettings.DefaultGuides ) );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.Migration_UnknownName_Skipped;
const
  // Never among 4.1.x's names: the last four were in the default list of 4.2.3 to 4.4.16 only
  cUnknown: array[ 0..6 ] of string = ( 'Nonsense', 'QVGA2', 'XGA +', 'iPhone4', 'iPhone5', 'QWXGA', 'QXGA' );
begin
  var oSettings     := TSizeGuideSettings.Create;
  try
    for var sUnknown in cUnknown do
    begin
      // An exception here fails the test: an unknown name must not raise
      oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( sUnknown );
      Assert.AreEqual( 17, Length( oSettings.Guides ), sUnknown + ' adds nothing' );
      Assert.AreEqual( '', oSettings.EnabledNames, False, sUnknown + ' enables nothing' );
      oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( 'VGA;' + sUnknown + ';QHD' );
      Assert.AreEqual( 17, Length( oSettings.Guides ), 'round ' + sUnknown );
      Assert.AreEqual( 'VGA;QHD', oSettings.EnabledNames, False, 'round ' + sUnknown );
    end;
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.Migration_SeveralUnknownOrNone;
begin
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( 'QHD;HD;Nonsense;;QVGA' );
    Assert.AreEqual( 'QVGA;HD;QHD', oSettings.EnabledNames, False );
    oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( '' );
    Assert.AreEqual( 17, Length( oSettings.Guides ), 'the list is still offered' );
    Assert.AreEqual( 0, Length( oSettings.EnabledGuides ), 'none chosen in 4.1.x, none enabled' );
    oSettings.Guides := TSizeGuideSettings.GuidesFromLegacyNames( cDefaultSizeGuideNames );
    Assert.AreEqual( 'VGA;SVGA;XGA;WXGA', oSettings.EnabledNames, False );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.LoadGuides_ListWinsOverLegacyNames;
begin
  // No list stored ( 4.1.x ): the names decide
  var aGuides       := TSizeGuideSettings.LoadGuides( '', 'FHD' );
  Assert.AreEqual( 17, Length( aGuides ) );
  Assert.AreEqual( 'FHD', aGuides[ 11 ].Name, False );
  Assert.IsTrue( aGuides[ 11 ].Enabled, 'FHD from the names' );
  Assert.AreEqual( 'VGA', aGuides[ 0 ].Name, False );
  Assert.IsFalse( aGuides[ 0 ].Enabled, 'VGA not named' );
  // A list stored: the names are not read
  aGuides           := TSizeGuideSettings.LoadGuides( '1|Mine,500x400,5:4,1', 'FHD' );
  Assert.AreEqual( 1, Length( aGuides ) );
  Assert.AreEqual( 'Mine', aGuides[ 0 ].Name, False );
end;

procedure TTestSizeGuideSettings.LoadStored_NothingStored_Defaults;
begin
  var rStored       := TSizeGuideSettings.DefaultStored;
  Assert.AreEqual( '', rStored.List, 'no list until one is saved' );
  Assert.AreEqual( 'VGA;SVGA;XGA;WXGA', rStored.LegacyNames, False );
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.Guides := nil;
    oSettings.UseSameColor := False;
    oSettings.ShowWindowSize := False;
    oSettings.LoadStored( rStored );
    Assert.AreEqual( 17, Length( oSettings.Guides ) );
    Assert.AreEqual( 'VGA;SVGA;XGA;WXGA', oSettings.EnabledNames, False );
    Assert.IsTrue( oSettings.UseSameColor );
    Assert.AreEqual( Integer( clGray ), Integer( oSettings.SameColor ) );
    Assert.AreEqual( 12, Length( oSettings.Colors ) );
    Assert.AreEqual( Ord( psDot ), Ord( oSettings.PenStyle ) );
    Assert.IsTrue( oSettings.ShowWindowSize );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.Stored_RoundTrip;
begin
  var oIn           := TSizeGuideSettings.Create;
  var oOut          := TSizeGuideSettings.Create;
  try
    oIn.Guides      := [ TSizeGuide.Make( 'B', 800, 600, False ), TSizeGuide.Make( 'A, | wide', 1024, 768, True ),
      TSizeGuide.Make( 'C', 640, 480, True ) ];
    oIn.UseSameColor := False;
    oIn.SameColor   := clRed;
    oIn.Colors      := [ clBlue, TColor( $00123456 ) ];
    oIn.PenStyle    := psDashDotDot;
    oIn.ShowWindowSize := False;
    var rStored     := oIn.ToStored;
    Assert.AreEqual( 'A, | wide;C', rStored.LegacyNames, False, 'the enabled names, for 4.1.x' );
    oOut.LoadStored( rStored );
    Assert.AreEqual( 3, Length( oOut.Guides ) );
    Assert.AreEqual( 'B', oOut.Guides[ 0 ].Name, False );
    Assert.IsFalse( oOut.Guides[ 0 ].Enabled );
    Assert.AreEqual( 'A, | wide', oOut.Guides[ 1 ].Name, False );
    Assert.AreEqual( 1024, oOut.Guides[ 1 ].Width );
    Assert.IsTrue( oOut.Guides[ 1 ].Enabled );
    Assert.AreEqual( 'C', oOut.Guides[ 2 ].Name, False );
    Assert.IsFalse( oOut.UseSameColor );
    Assert.AreEqual( Integer( clRed ), Integer( oOut.SameColor ) );
    Assert.AreEqual( 2, Length( oOut.Colors ) );
    Assert.AreEqual( Integer( clBlue ), Integer( oOut.Colors[ 0 ] ) );
    Assert.AreEqual( $00123456, Integer( oOut.Colors[ 1 ] ) );
    Assert.AreEqual( Ord( psDashDotDot ), Ord( oOut.PenStyle ) );
    Assert.IsFalse( oOut.ShowWindowSize );
    // An emptied colour list stays empty
    oIn.Colors      := nil;
    oOut.LoadStored( oIn.ToStored );
    Assert.AreEqual( 0, Length( oOut.Colors ) );
  finally
    oOut.Free;
    oIn.Free;
  end;
end;

procedure TTestSizeGuideSettings.LoadStored_BadValues_SkippedOrDefaulted;
begin
  var rStored       := TSizeGuideSettings.DefaultStored;
  rStored.Colors    := 'clRed;not a colour;$0000FF00; clBlue ';
  rStored.PenStyle  := psInsideFrame;
  var oSettings     := TSizeGuideSettings.Create;
  try
    oSettings.PenStyle := psSolid;
    oSettings.LoadStored( rStored );
    Assert.AreEqual( 3, Length( oSettings.Colors ) );
    Assert.AreEqual( Integer( clRed ), Integer( oSettings.Colors[ 0 ] ) );
    Assert.AreEqual( $0000FF00, Integer( oSettings.Colors[ 1 ] ) );
    Assert.AreEqual( Integer( clBlue ), Integer( oSettings.Colors[ 2 ] ) );
    Assert.AreEqual( Ord( psDot ), Ord( oSettings.PenStyle ), 'past dash-dot-dot' );
    rStored.PenStyle := psClear;
    oSettings.PenStyle := psSolid;
    oSettings.LoadStored( rStored );
    Assert.AreEqual( Ord( psDot ), Ord( oSettings.PenStyle ), 'clear' );
    rStored.PenStyle := psDashDotDot;
    oSettings.LoadStored( rStored );
    Assert.AreEqual( Ord( psDashDotDot ), Ord( oSettings.PenStyle ), 'the last in range is kept' );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSizeGuideSettings.Assign_CopiesEverySetting;
begin
  var oSource       := TSizeGuideSettings.Create;
  var oCopy         := TSizeGuideSettings.Create;
  try
    oSource.Guides  := [ TSizeGuide.Make( 'Only', 100, 50, True ) ];
    oSource.UseSameColor := False;
    oSource.SameColor := clLime;
    oSource.Colors  := [ clMaroon ];
    oSource.PenStyle := psDash;
    oSource.ShowWindowSize := False;
    oCopy.Assign( oSource );
    oSource.Guides[ 0 ].Name := 'Changed';
    oSource.Colors[ 0 ] := clNavy;
    Assert.AreEqual( 1, Length( oCopy.Guides ) );
    Assert.AreEqual( 'Only', oCopy.Guides[ 0 ].Name, False, 'not shared' );
    Assert.IsFalse( oCopy.UseSameColor );
    Assert.AreEqual( Integer( clLime ), Integer( oCopy.SameColor ) );
    Assert.AreEqual( Integer( clMaroon ), Integer( oCopy.Colors[ 0 ] ), 'not shared' );
    Assert.AreEqual( Ord( psDash ), Ord( oCopy.PenStyle ) );
    Assert.IsFalse( oCopy.ShowWindowSize );
    Assert.WillRaise(
      procedure
      begin
        oCopy.Assign( nil );
      end, EArgumentNilException );
  finally
    oCopy.Free;
    oSource.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestSizeGuideRules );
  TDUnitX.RegisterTestFixture( TTestSizeGuideSettings );

end.
