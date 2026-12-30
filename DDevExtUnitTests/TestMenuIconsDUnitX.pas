{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>MenuIcons</c>: every icon of the Tools menu items is in the resources, in every size, and is a
/// picture with a transparent background.
/// </summary>
unit TestMenuIconsDUnitX;

interface

uses
  System.SysUtils, System.TypInfo, Vcl.Graphics, Vcl.Imaging.pngimage, DUnitX.TestFramework, MenuIcons;

type
  /// <summary>A name in the unit that no longer matches the resource file would show only as an item without its icon.
  /// </summary>
  [ TestFixture ]
  TTestMenuIcons = class
  public
    /// <summary>Proves each icon loads in each size, as large as its name says, so none is missing from the resource
    /// file.</summary>
    [ Test ]
    procedure EveryIcon_EverySize_Loads;
    /// <summary>Proves each picture has fully transparent and fully opaque pixels: one without transparency would be a box
    /// on the menu, one without opaque pixels would not show.</summary>
    [ Test ]
    procedure EveryIcon_TransparentBackground_VisiblePicture;
    /// <summary>Proves no two icons are the same picture in any size, as they would be with a file named twice in the
    /// resource script.</summary>
    [ Test ]
    procedure Icons_AllDifferent;
    /// <summary>Proves freeing empties the array, so the pictures cannot be used or freed again.</summary>
    [ Test ]
    procedure FreeMenuIcon_EmptiesTheArray;
  end;

implementation

/// <summary>An icon's name for a message.</summary>
/// <param name="AIcon">The icon.</param>
/// <returns>The name.</returns>
function NameOf( const AIcon: TMenuIcon ): string;
begin
  Result            := GetEnumName( TypeInfo( TMenuIcon ), Ord( AIcon ) );
end;

/// <summary>A picture's colours and transparency, pixel by pixel.</summary>
/// <param name="AImage">The picture; it must have an alpha channel.</param>
/// <returns>The pixels as text.</returns>
function PixelsOf( const AImage: TPngImage ): string;
begin
  Result            := '';
  for var Y := 0 to AImage.Height - 1 do
    for var X := 0 to AImage.Width - 1 do
      Result        := Result + IntToHex( AImage.Pixels[ X, Y ], 6 ) + IntToHex( AImage.AlphaScanline[ Y ]^[ X ], 2 );
end;

procedure TTestMenuIcons.EveryIcon_EverySize_Loads;
begin
  for var Icon := Low( TMenuIcon ) to High( TMenuIcon ) do
  begin
    var Images      := LoadMenuIcon( Icon );
    try
      Assert.AreEqual<Integer>( Length( MenuIconSizes ), Length( Images ), NameOf( Icon ) );
      for var I := 0 to High( Images ) do
      begin
        Assert.AreEqual<Integer>( MenuIconSizes[ I ], Images[ I ].Width, NameOf( Icon ) + ' width' );
        Assert.AreEqual<Integer>( MenuIconSizes[ I ], Images[ I ].Height, NameOf( Icon ) + ' height' );
      end;
    finally
      FreeMenuIcon( Images );
    end;
  end;
end;

procedure TTestMenuIcons.EveryIcon_TransparentBackground_VisiblePicture;
begin
  for var Icon := Low( TMenuIcon ) to High( TMenuIcon ) do
  begin
    var Images      := LoadMenuIcon( Icon );
    try
      for var Image in Images do
      begin
        var Png     := Image as TPngImage;
        var Name    := Format( '%s %d', [ NameOf( Icon ), Png.Width ] );
        Assert.IsTrue( Png.AlphaScanline[ 0 ] <> nil, Name + ' has no alpha channel' );
        var Clear   := 0;
        var Solid   := 0;
        for var Y := 0 to Png.Height - 1 do
          for var X := 0 to Png.Width - 1 do
            case Png.AlphaScanline[ Y ]^[ X ] of
              0: Inc( Clear );
              255: Inc( Solid );
            end;
        Assert.IsTrue( Clear > 0, Name + ' has no transparent pixel' );
        Assert.IsTrue( Solid > 0, Name + ' has no opaque pixel' );
      end;
    finally
      FreeMenuIcon( Images );
    end;
  end;
end;

procedure TTestMenuIcons.Icons_AllDifferent;
begin
  var Seen: TArray<string> := [ ];
  for var Icon := Low( TMenuIcon ) to High( TMenuIcon ) do
  begin
    var Images      := LoadMenuIcon( Icon );
    try
      for var Image in Images do
      begin
        var Pixels  := PixelsOf( Image as TPngImage );
        for var Other in Seen do
          Assert.IsFalse( Other = Pixels, Format( '%s %d is the same picture as another icon', [ NameOf( Icon ), Image.Width ] ) );
        Seen        := Seen + [ Pixels ];
      end;
    finally
      FreeMenuIcon( Images );
    end;
  end;
end;

procedure TTestMenuIcons.FreeMenuIcon_EmptiesTheArray;
begin
  var Images        := LoadMenuIcon( miPathSorter );
  FreeMenuIcon( Images );
  Assert.AreEqual<Integer>( 0, Length( Images ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestMenuIcons );

end.
