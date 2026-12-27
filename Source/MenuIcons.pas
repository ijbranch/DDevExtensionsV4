{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit MenuIcons;

/// <summary>
/// The icons of the DDevExtensions items in the IDE's Tools menu, each in every size the IDE may ask for.  They are drawn
/// by <c>Tools/MenuIcons/make_icons.py</c>, which also writes <c>MenuIcons.res</c>.
/// Free of ToolsAPI, so the test suite can link it; <c>ToolsAPIHelpers.SetMenuIcon</c> gives them to the IDE.
/// </summary>

interface

uses
  System.SysUtils, Vcl.Graphics, Vcl.Imaging.pngimage;

type
  /// <summary>The Tools menu items that have an icon.</summary>
  TMenuIcon         = ( miDDevExtensions, miPathSorter, miGroupSorter, miPathCompactor, miBuildStatistics );

const
  /// <summary>Each icon's name in the resource names, <c>MENU_name_size</c>.</summary>
  MenuIconNames     : array[ TMenuIcon ] of string = ( 'DDEVEXTENSIONS', 'PATHSORTER', 'GROUPSORTER', 'PATHCOMPACTOR',
    'BUILDSTATISTICS' );
  /// <summary>The widths, equal to the heights, each icon is there in.</summary>
  MenuIconSizes     : array[ 0..4 ] of Integer = ( 16, 20, 24, 32, 48 );

/// <summary>Loads an icon in every size, smallest first.</summary>
/// <param name="AIcon">The icon.</param>
/// <returns>The pictures.  The caller frees them with <see cref="FreeMenuIcon"/>.</returns>
/// <exception cref="System.SysUtils.Exception">A picture is missing from the resources or cannot be read.</exception>
function LoadMenuIcon( const AIcon: TMenuIcon ): TGraphicArray;
/// <summary>Frees an icon's pictures and empties the array.</summary>
/// <param name="AImages">The pictures; an entry may be nil.</param>
procedure FreeMenuIcon( var AImages: TGraphicArray );

implementation

{$R MenuIcons.res}

procedure FreeMenuIcon( var AImages: TGraphicArray );
begin
  for var Image in AImages do
    Image.Free;
  AImages           := nil;
end;

function LoadMenuIcon( const AIcon: TMenuIcon ): TGraphicArray;
begin
  Result            := nil;
  try
    SetLength( Result, Length( MenuIconSizes ) );
    for var I := Low( MenuIconSizes ) to High( MenuIconSizes ) do
    begin
      var Image     := TPngImage.Create;
      Result[ I ]   := Image;
      Image.LoadFromResourceName( HInstance, Format( 'MENU_%s_%d', [ MenuIconNames[ AIcon ], MenuIconSizes[ I ] ] ) );
    end;
  except
    FreeMenuIcon( Result );
    raise;
  end;
end;

end.
