{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>IconData</c>, the <c>.ico</c> reader behind Set Versioninfo's Main Icon page, on icon files written
/// to a temporary folder.
/// </summary>
unit TestIconDataDUnitX;

interface

uses
  System.SysUtils, System.Classes, DUnitX.TestFramework, IconData;

type
  /// <summary>A file that is not a whole icon never takes the place of the one that is loaded.</summary>
  [ TestFixture ]
  TTestIconData = class
  private
    /// <summary>Folder of this test.</summary>
    FFolder: string;
    /// <summary>The icon under test.</summary>
    FIcon: TIconData;
    /// <summary>Writes an icon file of one 16x16, 32-bit image.</summary>
    /// <param name="AName">Its name in the folder.</param>
    /// <param name="ACut">How many bytes to leave off its end.</param>
    /// <returns>Its full path.</returns>
    function WriteIcon( const AName: string; ACut: Integer = 0 ): string;
    /// <summary>Checks that loading AFileName raises AException and leaves the loaded icon and its name.</summary>
    /// <param name="AFileName">The file.</param>
    /// <param name="AException">The exception's class.</param>
    /// <param name="ALoaded">The file loaded before.</param>
    procedure CheckRefused( const AFileName: string; AException: ExceptClass; const ALoaded: string );
  public
    /// <summary>Makes the folder and an empty icon.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the icon and deletes the folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a good file is loaded with its image's measures and its name.</summary>
    [ Test ]
    procedure GoodIcon_Loaded;
    /// <summary>Proves a file that is missing, is no icon, is empty or is cut short raises and leaves the loaded icon and
    /// its name.  The name used to change first, and Apply then wrote the bad file into every project.</summary>
    [ Test ]
    procedure BadFile_Raises_LoadedIconStays;
    /// <summary>Proves Clear forgets the file name with the image, so applying a removed icon writes no name.</summary>
    [ Test ]
    procedure Clear_ForgetsName;
  end;

implementation

uses
  System.IOUtils;

const
  /// <summary>Bytes before the image: the header and one directory entry.</summary>
  cDirectorySize    = 6 + 16;
  /// <summary>Bytes of the image: a BITMAPINFOHEADER, the colours and the mask.</summary>
  cImageSize        = 40 + 16 * 16 * 4 + 16 * 4;

function TTestIconData.WriteIcon( const AName: string; ACut: Integer ): string;
begin
  var Bytes: TBytes;
  SetLength( Bytes, cDirectorySize + cImageSize );
  PWord( @Bytes[ 2 ] )^ := 1; // an icon
  PWord( @Bytes[ 4 ] )^ := 1; // one image
  Bytes[ 6 ]        := 16;
  Bytes[ 7 ]        := 16;
  PInteger( @Bytes[ 14 ] )^ := cImageSize;
  PInteger( @Bytes[ 18 ] )^ := cDirectorySize;
  PInteger( @Bytes[ cDirectorySize ] )^ := 40;
  PInteger( @Bytes[ cDirectorySize + 4 ] )^ := 16;
  PInteger( @Bytes[ cDirectorySize + 8 ] )^ := 32; // colours and mask
  PWord( @Bytes[ cDirectorySize + 12 ] )^ := 1;
  PWord( @Bytes[ cDirectorySize + 14 ] )^ := 32;
  SetLength( Bytes, Length( Bytes ) - ACut );
  Result            := TPath.Combine( FFolder, AName );
  TFile.WriteAllBytes( Result, Bytes );
end;

procedure TTestIconData.CheckRefused( const AFileName: string; AException: ExceptClass; const ALoaded: string );
begin
  Assert.WillRaise(
    procedure
    begin
      FIcon.LoadFromIconFile( AFileName );
    end, AException, AFileName );
  Assert.AreEqual( ALoaded, FIcon.FileName, 'the name stays after ' + AFileName );
  Assert.AreEqual( 1, FIcon.Count, 'the image stays after ' + AFileName );
end;

procedure TTestIconData.Setup;
begin
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtTest-' + TGUID.NewGuid.ToString );
  ForceDirectories( FFolder );
  FIcon             := TIconData.Create;
end;

procedure TTestIconData.TearDown;
begin
  FreeAndNil( FIcon );
  if DirectoryExists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  FFolder           := '';
end;

procedure TTestIconData.GoodIcon_Loaded;
begin
  var Good          := WriteIcon( 'good.ico' );
  FIcon.LoadFromIconFile( Good );
  Assert.AreEqual( Good, FIcon.FileName );
  Assert.AreEqual( 1, FIcon.Count );
  Assert.AreEqual( 16, FIcon.Images[ 0 ].Width );
  Assert.AreEqual( 32, FIcon.Images[ 0 ].BitCount );
  Assert.IsTrue( FIcon.GetPaintIcon( 0 ) <> 0, 'the first image can be drawn' );
end;

procedure TTestIconData.BadFile_Raises_LoadedIconStays;
begin
  var Good          := WriteIcon( 'good.ico' );
  FIcon.LoadFromIconFile( Good );
  CheckRefused( TPath.Combine( FFolder, 'missing.ico' ), EFOpenError, Good );
  CheckRefused( WriteIcon( 'cut.ico', 1 ), EReadError, Good );
  CheckRefused( WriteIcon( 'empty.ico', cDirectorySize + cImageSize ), EReadError, Good );
  var Text          := TPath.Combine( FFolder, 'text.ico' );
  TFile.WriteAllText( Text, 'This is no icon, whatever its name says.' );
  CheckRefused( Text, EReadError, Good );
end;

procedure TTestIconData.Clear_ForgetsName;
begin
  FIcon.LoadFromIconFile( WriteIcon( 'good.ico' ) );
  FIcon.Clear;
  Assert.AreEqual( '', FIcon.FileName );
  Assert.AreEqual( 0, FIcon.Count );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestIconData );

end.
