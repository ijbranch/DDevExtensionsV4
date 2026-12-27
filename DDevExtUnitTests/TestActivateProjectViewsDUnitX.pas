{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestActivateProjectViewsDUnitX;

/// <summary>
/// Tests for the Switch Project popup's rules ( <c>ActivateProjectCore</c>'s layout and keys ) and for how
/// <c>ActivateProjectViews</c> loads a project's picture, taken from Plus Pack's <c>PlusPack.Tests.SwitchPopup</c>.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The popup's layout, place and keys, and picture loading ( a temporary folder per test ).</summary>
  [ TestFixture ]
  TTestActivateProjectViews = class
  private
    /// <summary>The test's temporary folder.</summary>
    FFolder: string;
    /// <summary>A path in the test's folder.</summary>
    /// <param name="AName">The file's name.</param>
    /// <returns>Its full path.</returns>
    function PathOf( const AName: string ): string;
  public
    /// <summary>Creates a new, empty folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves five projects on a large monitor: five 64 x 82 buttons for 48-pixel pictures in one row, the
    /// client area 364 x 150, the row 10 pixels in.</summary>
    [ Test ]
    procedure TestLayoutFitsAsAsked;
    /// <summary>Proves a narrow monitor holds fewer buttons to a row, the row takes more again as the pictures shrink ( it
    /// kept the number that fitted at the first size, and so more rows than needed ), the popup is never narrower than 320
    /// pixels, and the pictures stop at the smallest size.</summary>
    [ Test ]
    procedure TestLayoutNarrowMonitor;
    /// <summary>Proves a short monitor shrinks the pictures one offered size at a time until the popup fits: exactly
    /// the work area's height fits, one pixel less shrinks once more.</summary>
    [ Test ]
    procedure TestLayoutShortMonitorShrinksUntilItFits;
    /// <summary>Proves a row count below one is refused.</summary>
    [ Test ]
    procedure TestLayoutNoColumnsRefused;
    /// <summary>Proves the buttons' places row by row with their gaps, and the hit test: inside, the right edge
    /// ( outside ), a gap, the header, and past the last project.</summary>
    [ Test ]
    procedure TestTileRectAndTileAt;
    /// <summary>Proves the popup is centred over the given rectangle and kept inside the work area on every side, at
    /// its top-left when larger than the area ( a second monitor's offset included ).</summary>
    [ Test ]
    procedure TestOriginCentredThenKeptOnTheMonitor;
    /// <summary>Proves the keys: the next and prior shortcuts first ( even over Esc ), then Esc cancels, Enter and
    /// Space choose, Right and Tab step on, Left and Shift+Tab step back, anything else does nothing, and a key that
    /// makes no shortcut never matches a command without one.</summary>
    [ Test ]
    procedure TestKeysShortCutsFirstThenTheFixedKeys;
    /// <summary>Proves a picture file is read by its extension as PNG, JPEG or bitmap at its own size; no picture is
    /// nil; a damaged or missing file is nil ( shown as no picture ); an extension never offered raises.</summary>
    [ Test ]
    procedure TestPictureFileReadOrNilOrRefused;
    /// <summary>Proves a damaged <c>SwitchProject.png</c>, and one whose header claims 60000 x 60000, is no picture:
    /// <c>Vcl.Imaging.pngimage</c>'s own exception classes descend from <c>Exception</c> and must not escape.
    /// </summary>
    [ Test ]
    procedure TestDamagedPngIsNoPicture;
    /// <summary>Proves a JPEG file with a sound header is no picture when it cannot be decoded: its decoding tables
    /// are missing, or it claims 65000 x 65000.  Only the header was read here, so every paint raised.</summary>
    [ Test ]
    procedure TestJpegThatCannotBeDecodedIsNoPicture;
    /// <summary>Proves an executable's <c>MAINICON</c> is read at the size asked for ( 32 and 16 ), while a module with
    /// none, a file that is no program, or a missing file, gives nil.</summary>
    [ Test ]
    procedure TestExeIconMainIconAtSizeElseNil;
    /// <summary>Proves the shortcut's modifiers are read from the keyboard as of the message being handled: a tap
    /// whose keys are already up still counts ( the popup then chooses at once instead of waiting ), and only the
    /// shortcut's own modifiers do.</summary>
    [ Test ]
    procedure TestHeldModifiersAsOfTheMessage;
    /// <summary>Proves a screenshot of three monitors becomes a preview the popup can show: scaled to its largest
    /// picture size with its shape and colours kept, and read back where the picture as it was is refused; a small
    /// picture keeps its size, and an empty one is refused.</summary>
    [ Test ]
    procedure TestPreviewAlwaysShown;
    /// <summary>Proves how the Projects and File Actions pages save a number typed in a box: the number, kept in range,
    /// and for a box emptied or holding no number the setting as it was, not the least allowed.</summary>
    [ Test ]
    procedure TestTypedNumberOrTheSettingAsItWas;
    /// <summary>
    /// Proves a limit on the Code Style and Code Quality pages takes a whole number of 1 or more, and that anything else
    /// leaves the setting and is told to the user, one line each: it was thrown away without a word.  A box still holding
    /// the setting as it is never complains.
    /// </summary>
    [ Test ]
    procedure TestTypedLimitRefusesWithAMessage;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Types, System.IOUtils, System.UITypes,
  Winapi.Windows,
  Vcl.Graphics, Vcl.Menus, Vcl.Imaging.pngimage, Vcl.Imaging.jpeg,
  ActivateProjectCore, ActivateProjectViews, TypedNumber, System.Math;

/// <summary>A 32 x 32, 32-bit icon image as an <c>RT_ICON</c> resource holds it: header, colours and mask.</summary>
/// <returns>The image's bytes.</returns>
function IconImage: TBytes;
const
  cSize             = 32;
begin
  var Header        := Default( TBitmapInfoHeader );
  Header.biSize     := SizeOf( Header );
  Header.biWidth    := cSize;
  // An icon image's height counts the colour and mask bitmaps together
  Header.biHeight   := 2 * cSize;
  Header.biPlanes   := 1;
  Header.biBitCount := 32;
  var Colours       := cSize * cSize * 4;
  var Mask          := cSize * 4;
  SetLength( Result, SizeOf( Header ) + Colours + Mask );
  FillChar( Result[ 0 ], Length( Result ), 0 );
  Move( Header, Result[ 0 ], SizeOf( Header ) );
  for var I := 0 to cSize * cSize - 1 do
    PCardinal( @Result[ SizeOf( Header ) + I * 4 ] )^ := $FFFF0000;
end;

/// <summary>Copies this test program and gives the copy a <c>MAINICON</c> icon group of one 32 x 32 image.</summary>
/// <param name="ATarget">The copy's full path.</param>
/// <exception cref="System.SysUtils.EOSError">Windows refused to update the copy's resources.</exception>
procedure CopyWithMainIcon( const ATarget: string );
begin
  TFile.Copy( ParamStr( 0 ), ATarget );
  var Image         := IconImage;
  // GRPICONDIR: reserved, type 1 ( icon ), one entry; GRPICONDIRENTRY: 32 x 32, no palette, 1 plane, 32 bits, the
  // image's size, and the id of the RT_ICON that holds it
  var Group         := TBytesStream.Create;
  try
    var W           : Word := 0;
    Group.WriteBuffer( W, 2 );
    W               := 1;
    Group.WriteBuffer( W, 2 );
    Group.WriteBuffer( W, 2 );
    var B           : Byte := 32;
    Group.WriteBuffer( B, 1 );
    Group.WriteBuffer( B, 1 );
    B               := 0;
    Group.WriteBuffer( B, 1 );
    Group.WriteBuffer( B, 1 );
    W               := 1;
    Group.WriteBuffer( W, 2 );
    W               := 32;
    Group.WriteBuffer( W, 2 );
    var Size        : Cardinal := Length( Image );
    Group.WriteBuffer( Size, 4 );
    W               := 1;
    Group.WriteBuffer( W, 2 );
    var Update      := BeginUpdateResource( PChar( ATarget ), False );
    if Update = 0 then
      RaiseLastOSError;
    var Language    := MAKELANGID( LANG_NEUTRAL, SUBLANG_NEUTRAL );
    if not UpdateResource( Update, RT_ICON, MakeIntResource( 1 ), Language, @Image[ 0 ], Length( Image ) ) or
      not UpdateResource( Update, RT_GROUP_ICON, 'MAINICON', Language, Group.Memory, Group.Size ) then
    begin
      EndUpdateResource( Update, True );
      RaiseLastOSError;
    end;
    if not EndUpdateResource( Update, False ) then
      RaiseLastOSError;
  finally
    Group.Free;
  end;
end;

/// <summary>A project picture of a kind and file.</summary>
/// <param name="AKind">The kind.</param>
/// <param name="AFileName">The file.</param>
/// <returns>The picture.</returns>
function Picture( const AKind: TProjectPictureKind; const AFileName: string ): TProjectPicture;
begin
  Result.Kind       := AKind;
  Result.FileName   := AFileName;
end;

{ TTestActivateProjectViews }

procedure TTestActivateProjectViews.Setup;
begin
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtTests-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );
end;

procedure TTestActivateProjectViews.TearDown;
begin
  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  FFolder           := '';
end;

function TTestActivateProjectViews.PathOf( const AName: string ): string;
begin
  Result            := TPath.Combine( FFolder, AName );
end;

procedure TTestActivateProjectViews.TestLayoutFitsAsAsked;
begin
  var Layout        := TSwitchLayout.Compute( Rect( 0, 0, 1920, 1040 ), 16, 39, 5, 5, 48 );
  Assert.AreEqual( 48, Layout.IconSize, 'picture size' );
  Assert.AreEqual( 5, Layout.Columns, 'columns' );
  Assert.AreEqual( 64, Layout.TileWidth, 'tile width' );
  Assert.AreEqual( 82, Layout.TileHeight, 'tile height' );
  Assert.AreEqual( 364, Layout.ClientWidth, 'client width' );
  Assert.AreEqual( 150, Layout.ClientHeight, 'client height' );
  Assert.AreEqual( 10, Layout.RowLeft, 'row left' );
end;

procedure TTestActivateProjectViews.TestLayoutNarrowMonitor;
begin
  var Layout        := TSwitchLayout.Compute( Rect( 0, 0, 300, 2000 ), 0, 0, 10, 10, 48 );
  Assert.AreEqual( 16, Layout.IconSize, 'stops at the smallest' );
  Assert.AreEqual( 7, Layout.Columns, 'only four fit at 48 pixels, seven at 16' );
  Assert.AreEqual( 32, Layout.TileWidth );
  Assert.AreEqual( 50, Layout.TileHeight );
  Assert.AreEqual( 320, Layout.ClientWidth, 'never narrower than 320' );
  Assert.AreEqual( 174, Layout.ClientHeight, 'two rows' );
  Assert.AreEqual( 30, Layout.RowLeft, 'the row centred' );
end;

procedure TTestActivateProjectViews.TestLayoutShortMonitorShrinksUntilItFits;
begin
  var Layout        := TSwitchLayout.Compute( Rect( 0, 0, 1920, 389 ), 16, 39, 40, 10, 96 );
  Assert.AreEqual( 32, Layout.IconSize, 'exactly the height fits' );
  Assert.AreEqual( 10, Layout.Columns );
  Assert.AreEqual( 554, Layout.ClientWidth );
  Assert.AreEqual( 350, Layout.ClientHeight );
  Layout            := TSwitchLayout.Compute( Rect( 0, 0, 1920, 388 ), 16, 39, 40, 10, 96 );
  Assert.AreEqual( 16, Layout.IconSize, 'one pixel less shrinks again' );
  Assert.AreEqual( 394, Layout.ClientWidth );
  Assert.AreEqual( 286, Layout.ClientHeight );
end;

procedure TTestActivateProjectViews.TestLayoutNoColumnsRefused;
begin
  Assert.WillRaise(
    procedure
    begin
      TSwitchLayout.Compute( Rect( 0, 0, 1920, 1040 ), 0, 0, 3, 0, 48 );
    end, EArgumentOutOfRangeException );
end;

procedure TTestActivateProjectViews.TestTileRectAndTileAt;
begin
  var Layout        := TSwitchLayout.Compute( Rect( 0, 0, 300, 2000 ), 0, 0, 10, 4, 48 );
  // Four to a row, 32 x 50, 6 apart, the rows from x 87, below the 58-pixel header
  Assert.AreEqual<TRect>( Rect( 87, 58, 119, 108 ), Layout.TileRect( 0 ), 'first' );
  Assert.AreEqual<TRect>( Rect( 125, 114, 157, 164 ), Layout.TileRect( 5 ), 'second row, second column' );
  Assert.AreEqual<TRect>( Rect( 125, 170, 157, 220 ), Layout.TileRect( 9 ), 'third row, second column' );
  Assert.AreEqual( 5, Layout.TileAt( Point( 130, 120 ), 10 ), 'inside' );
  Assert.AreEqual( 5, Layout.TileAt( Point( 125, 114 ), 10 ), 'top-left corner' );
  Assert.AreEqual( -1, Layout.TileAt( Point( 157, 120 ), 10 ), 'right edge is outside' );
  Assert.AreEqual( -1, Layout.TileAt( Point( 121, 60 ), 10 ), 'gap' );
  Assert.AreEqual( -1, Layout.TileAt( Point( 100, 10 ), 10 ), 'header' );
  Assert.AreEqual( 9, Layout.TileAt( Point( 126, 171 ), 10 ), 'last project' );
  Assert.AreEqual( -1, Layout.TileAt( Point( 165, 175 ), 10 ), 'past the last project' );
end;

procedure TTestActivateProjectViews.TestOriginCentredThenKeptOnTheMonitor;
begin
  var Area          := Rect( 0, 0, 1920, 1040 );
  Assert.AreEqual<TPoint>( Point( 300, 250 ), SwitchPopupOrigin( Rect( 0, 0, 1000, 800 ), Area, 400, 300 ), 'centred' );
  Assert.AreEqual<TPoint>( Point( 1520, 740 ), SwitchPopupOrigin( Rect( 1700, 900, 2700, 1700 ), Area, 400, 300 ),
    'kept inside on the right and bottom' );
  Assert.AreEqual<TPoint>( Point( 0, 0 ), SwitchPopupOrigin( Rect( -800, -500, 200, 300 ), Area, 400, 300 ),
    'kept inside on the left and top' );
  var Second        := Rect( 1920, 100, 3840, 1140 );
  Assert.AreEqual<TPoint>( Point( 2600, 470 ), SwitchPopupOrigin( Second, Second, 560, 300 ), 'centred on the area' );
  Assert.AreEqual<TPoint>( Point( 1920, 100 ), SwitchPopupOrigin( Second, Second, 2000, 1100 ), 'larger than the area' );
end;

procedure TTestActivateProjectViews.TestKeysShortCutsFirstThenTheFixedKeys;
begin
  var Next          : TShortCut := scCtrl or scAlt or scShift or Ord( 'D' );
  var Prior         : TShortCut := scCtrl or scAlt or scShift or Ord( 'B' );
  var Held          : TShiftState := [ ssCtrl, ssAlt, ssShift ];
  Assert.AreEqual<TSwitchKeyAction>( skaNext, SwitchKeyAction( Ord( 'D' ), Held, Next, Prior ), 'next shortcut' );
  Assert.AreEqual<TSwitchKeyAction>( skaNext, SwitchKeyAction( Ord( 'D' ), Held + [ ssLeft ], Next, Prior ),
    'a mouse button held' );
  Assert.AreEqual<TSwitchKeyAction>( skaPrior, SwitchKeyAction( Ord( 'B' ), Held, Next, Prior ), 'prior shortcut' );
  Assert.AreEqual<TSwitchKeyAction>( skaNone, SwitchKeyAction( Ord( 'D' ), [ ssCtrl, ssAlt ], Next, Prior ),
    'without its Shift' );
  Assert.AreEqual<TSwitchKeyAction>( skaCancel, SwitchKeyAction( vkEscape, [ ], Next, Prior ), 'Esc' );
  Assert.AreEqual<TSwitchKeyAction>( skaChoose, SwitchKeyAction( vkReturn, [ ], Next, Prior ), 'Enter' );
  Assert.AreEqual<TSwitchKeyAction>( skaChoose, SwitchKeyAction( vkSpace, [ ], Next, Prior ), 'Space' );
  Assert.AreEqual<TSwitchKeyAction>( skaNext, SwitchKeyAction( vkRight, [ ], Next, Prior ), 'Right' );
  Assert.AreEqual<TSwitchKeyAction>( skaPrior, SwitchKeyAction( vkLeft, [ ], Next, Prior ), 'Left' );
  Assert.AreEqual<TSwitchKeyAction>( skaNext, SwitchKeyAction( vkTab, [ ], Next, Prior ), 'Tab' );
  Assert.AreEqual<TSwitchKeyAction>( skaPrior, SwitchKeyAction( vkTab, [ ssShift ], Next, Prior ), 'Shift+Tab' );
  Assert.AreEqual<TSwitchKeyAction>( skaNone, SwitchKeyAction( vkUp, [ ], Next, Prior ), 'Up' );
  Assert.AreEqual<TSwitchKeyAction>( skaNone, SwitchKeyAction( Ord( 'A' ), [ ], Next, Prior ), 'a letter' );
  Assert.AreEqual<TSwitchKeyAction>( skaNext, SwitchKeyAction( vkEscape, [ ], vkEscape, 0 ), 'Esc as the next shortcut' );
  Assert.AreEqual<TSwitchKeyAction>( skaPrior, SwitchKeyAction( vkRight, [ ], 0, vkRight ), 'Right as the prior one' );
  Assert.AreEqual<TSwitchKeyAction>( skaNone, SwitchKeyAction( $0141, [ ], 0, 0 ), 'no shortcut never matches' );
end;

procedure TTestActivateProjectViews.TestPictureFileReadOrNilOrRefused;
begin
  Assert.IsNull( LoadProjectGraphic( Picture( ppkNone, '' ), 48 ), 'no picture' );
  var Bitmap        := TBitmap.Create;
  try
    Bitmap.SetSize( 40, 30 );
    Bitmap.Canvas.Brush.Color := clRed;
    Bitmap.Canvas.FillRect( Rect( 0, 0, 40, 30 ) );
    Bitmap.SaveToFile( PathOf( 'SwitchProject.bmp' ) );
    var Png         := TPngImage.Create;
    try
      Png.Assign( Bitmap );
      Png.SaveToFile( PathOf( 'SwitchProject.png' ) );
    finally
      Png.Free;
    end;
    var Jpeg        := TJPEGImage.Create;
    try
      Jpeg.Assign( Bitmap );
      Jpeg.SaveToFile( PathOf( 'SwitchProject.jpg' ) );
    finally
      Jpeg.Free;
    end;
  finally
    Bitmap.Free;
  end;
  var Expected      : TArray<TGraphicClass> := [ TPngImage, TJPEGImage, TBitmap ];
  var Names         : TArray<string> := [ 'SwitchProject.png', 'SwitchProject.jpg', 'SwitchProject.bmp' ];
  for var I := 0 to 2 do
  begin
    var Graphic     := LoadProjectGraphic( Picture( ppkFile, PathOf( Names[ I ] ) ), 48 );
    try
      Assert.IsNotNull( Graphic, Names[ I ] );
      Assert.IsTrue( Graphic.ClassType = Expected[ I ], Names[ I ] + ' is a ' + Graphic.ClassName );
      Assert.AreEqual( 40, Graphic.Width, Names[ I ] );
      Assert.AreEqual( 30, Graphic.Height, Names[ I ] );
    finally
      Graphic.Free;
    end;
  end;
  for var Name in [ 'Damaged.jpg', 'Damaged.bmp' ] do
  begin
    TFile.WriteAllText( PathOf( Name ), 'this is not a picture of any kind at all' );
    Assert.IsNull( LoadProjectGraphic( Picture( ppkFile, PathOf( Name ) ), 48 ), Name );
  end;
  Assert.IsNull( LoadProjectGraphic( Picture( ppkFile, PathOf( 'Gone.png' ) ), 48 ), 'missing' );
  var Gif           := PathOf( 'SwitchProject.gif' );
  TFile.WriteAllText( Gif, 'GIF89a' );
  Assert.WillRaise(
    procedure
    begin
      LoadProjectGraphic( Picture( ppkFile, Gif ), 48 ).Free;
    end, EArgumentException );
end;

procedure TTestActivateProjectViews.TestDamagedPngIsNoPicture;
begin
  var Damaged       := PathOf( 'SwitchProject.png' );
  TFile.WriteAllText( Damaged, 'this is not a picture of any kind at all' );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkFile, Damaged ), 48 ), 'not a PNG at all' );
  // A real signature and a valid IHDR ( CRC included ) claiming 60000 x 60000, then nothing
  var Huge          : TBytes := [ $89, $50, $4E, $47, $0D, $0A, $1A, $0A, 0, 0, 0, 13, Ord( 'I' ), Ord( 'H' ),
    Ord( 'D' ), Ord( 'R' ), 0, 0, $EA, $60, 0, 0, $EA, $60, 8, 6, 0, 0, 0, $80, $D2, $75, $42 ];
  TFile.WriteAllBytes( Damaged, Huge );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkFile, Damaged ), 48 ), 'header claims 60000 x 60000' );
end;

procedure TTestActivateProjectViews.TestJpegThatCannotBeDecodedIsNoPicture;

  /// <summary>Finds a marker segment among those before the picture's data.</summary>
  /// <param name="AData">The file.</param>
  /// <param name="ACode">The marker's second byte.</param>
  /// <param name="AFrom">Where to start: at a marker.</param>
  /// <returns>Where the marker is; -1 when there is none.</returns>
  function SegmentAt( const AData: TBytes; const ACode: Byte; AFrom: Integer ): Integer;
  begin
    while ( AFrom + 3 < Length( AData ) ) and ( AData[ AFrom + 1 ] <> $DA ) do
    begin
      if AData[ AFrom + 1 ] = ACode then
        Exit( AFrom );
      Inc( AFrom, 2 + AData[ AFrom + 2 ] shl 8 + AData[ AFrom + 3 ] );
    end;
    Result          := -1;
  end;

begin
  var Sound         := PathOf( 'SwitchProject.jpg' );
  var Bitmap        := TBitmap.Create;
  var Jpeg          := TJPEGImage.Create;
  try
    Bitmap.SetSize( 40, 30 );
    Jpeg.Assign( Bitmap );
    Jpeg.SaveToFile( Sound );
  finally
    Jpeg.Free;
    Bitmap.Free;
  end;

  // The Huffman tables turned into an application's own segments, which every reader skips
  var Data          := TFile.ReadAllBytes( Sound );
  var At            := SegmentAt( Data, $C4, 2 );
  Assert.IsTrue( At > 0, 'no table in the file made' );
  while At > 0 do
  begin
    Data[ At + 1 ]  := $E5;
    At              := SegmentAt( Data, $C4, At );
  end;
  var Damaged       := PathOf( 'Tables.jpg' );
  TFile.WriteAllBytes( Damaged, Data );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkFile, Damaged ), 48 ), 'no tables' );

  Data              := TFile.ReadAllBytes( Sound );
  At                := SegmentAt( Data, $C0, 2 );
  Assert.IsTrue( At > 0, 'no frame header in the file made' );
  for var I := 0 to 1 do
  begin
    Data[ At + 5 + 2 * I ] := Hi( 65000 );
    Data[ At + 6 + 2 * I ] := Lo( 65000 );
  end;
  Damaged           := PathOf( 'Huge.jpg' );
  TFile.WriteAllBytes( Damaged, Data );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkFile, Damaged ), 48 ), 'claims 65000 x 65000' );
end;

procedure TTestActivateProjectViews.TestExeIconMainIconAtSizeElseNil;
begin
  var Exe           := PathOf( 'WithIcon.exe' );
  CopyWithMainIcon( Exe );
  for var Size in [ 32, 16 ] do
  begin
    var Graphic     := LoadProjectGraphic( Picture( ppkExeIcon, Exe ), Size );
    try
      Assert.IsNotNull( Graphic, 'icon at ' + Size.ToString );
      Assert.IsTrue( Graphic.ClassType = TIcon, Graphic.ClassName );
      Assert.AreEqual( Size, Graphic.Width, 'width at ' + Size.ToString );
      Assert.AreEqual( Size, Graphic.Height, 'height at ' + Size.ToString );
    finally
      Graphic.Free;
    end;
  end;
  // This test program has a MAINICON of its own, so a system DLL stands for a module with none
  var NoIcon        := TPath.Combine( TPath.GetDirectoryName( GetModuleName( GetModuleHandle( 'kernel32.dll' ) ) ),
    'version.dll' );
  Assert.IsTrue( TFile.Exists( NoIcon ), NoIcon );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkExeIcon, NoIcon ), 32 ), 'no main icon' );
  var Text          := PathOf( 'NotAProgram.exe' );
  TFile.WriteAllText( Text, 'not a program' );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkExeIcon, Text ), 32 ), 'not a program' );
  Assert.IsNull( LoadProjectGraphic( Picture( ppkExeIcon, PathOf( 'Gone.exe' ) ), 32 ), 'missing' );
end;

/// <summary>What <c>HeldModifiers</c> answers while this thread's own record of the keys, which <c>GetKeyState</c> reads,
/// shows Ctrl and Alt as given and Shift up.  No key is pressed anywhere.  A key somebody really presses meanwhile makes
/// Windows renew that record, so the answer counts only when the record is still the same after it.</summary>
/// <param name="AHeld">True when Ctrl and Alt are to be down.</param>
/// <param name="AShortCut">The shortcut asked about.</param>
/// <returns>The modifiers.</returns>
function ModifiersWhile( const AHeld: Boolean; const AShortCut: TShortCut ): TShiftState;
var
  rKeys, rAfter     : TKeyboardState;
begin
  for var iTry := 1 to 100 do
  begin
    Assert.IsTrue( GetKeyboardState( rKeys ) );
    rKeys[ VK_CONTROL ] := IfThen( AHeld, $80, 0 );
    rKeys[ VK_MENU ] := IfThen( AHeld, $80, 0 );
    rKeys[ VK_SHIFT ] := 0;
    Assert.IsTrue( SetKeyboardState( rKeys ) );
    Result          := HeldModifiers( AShortCut );
    Assert.IsTrue( GetKeyboardState( rAfter ) );
    if ( rAfter[ VK_CONTROL ] = rKeys[ VK_CONTROL ] ) and ( rAfter[ VK_MENU ] = rKeys[ VK_MENU ] ) and
      ( rAfter[ VK_SHIFT ] = rKeys[ VK_SHIFT ] ) then
      Exit;
  end;
  Assert.Fail( 'The keyboard was in use all the time' );
end;

procedure TTestActivateProjectViews.TestHeldModifiersAsOfTheMessage;
var
  rBefore           : TKeyboardState;
begin
  Assert.IsTrue( GetKeyboardState( rBefore ) );
  try
    Assert.IsTrue( ModifiersWhile( True, ShortCut( Ord( 'D' ), [ ssCtrl, ssAlt, ssShift ] ) ) = [ ssCtrl, ssAlt ], 'both' );
    Assert.IsTrue( ModifiersWhile( True, ShortCut( Ord( 'D' ), [ ssCtrl ] ) ) = [ ssCtrl ], 'only the shortcut''s own' );
    Assert.IsTrue( ModifiersWhile( False, ShortCut( Ord( 'D' ), [ ssCtrl, ssAlt, ssShift ] ) ) = [ ], 'a menu click' );
  finally
    SetKeyboardState( rBefore );
  end;
end;

procedure TTestActivateProjectViews.TestPreviewAlwaysShown;
begin
  var Screenshot    := TBitmap.Create;
  try
    Screenshot.PixelFormat := pf24bit;
    Screenshot.SetSize( 5760, 1080 );
    Screenshot.Canvas.Brush.Color := clRed;
    Screenshot.Canvas.FillRect( Rect( 0, 0, 2880, 1080 ) );
    Screenshot.Canvas.Brush.Color := clBlue;
    Screenshot.Canvas.FillRect( Rect( 2880, 0, 5760, 1080 ) );
    var Preview     := MakePreview( Screenshot );
    try
      Assert.AreEqual( 256, Preview.Width );
      Assert.AreEqual( 48, Preview.Height );
      Assert.AreEqual( Integer( clRed ), Integer( Preview.Pixels[ 20, 20 ] ) );
      Assert.AreEqual( Integer( clBlue ), Integer( Preview.Pixels[ 230, 20 ] ) );
      Preview.SaveToFile( PathOf( 'Preview.png' ) );
    finally
      Preview.Free;
    end;
    var Shown       := LoadProjectGraphic( Picture( ppkFile, PathOf( 'Preview.png' ) ), 48 );
    try
      Assert.IsNotNull( Shown, 'the popup shows it' );
    finally
      Shown.Free;
    end;

    Screenshot.SetSize( 100, 40 );
    Preview         := MakePreview( Screenshot );
    try
      Assert.AreEqual( 100, Preview.Width, 'small: as it is' );
      Assert.AreEqual( 40, Preview.Height );
    finally
      Preview.Free;
    end;

    Screenshot.SetSize( 0, 0 );
    Assert.WillRaise(
      procedure
      begin
        MakePreview( Screenshot ).Free;
      end, EInvalidGraphic );
  finally
    Screenshot.Free;
  end;
end;

procedure TTestActivateProjectViews.TestTypedNumberOrTheSettingAsItWas;
begin
  Assert.AreEqual( 45, TypedNumberOr( '45', 30, 10, 120 ) );
  Assert.AreEqual( 45, TypedNumberOr( ' 45 ', 30, 10, 120 ), 'spaces' );
  Assert.AreEqual( 120, TypedNumberOr( '999', 30, 10, 120 ), 'above' );
  Assert.AreEqual( 10, TypedNumberOr( '5', 30, 10, 120 ), 'below' );
  Assert.AreEqual( 30, TypedNumberOr( '', 30, 10, 120 ), 'emptied' );
  Assert.AreEqual( 30, TypedNumberOr( 'abc', 30, 10, 120 ), 'no number' );
end;

procedure TTestActivateProjectViews.TestTypedLimitRefusesWithAMessage;
begin
  var sRefused      := '';
  Assert.AreEqual( 7, TypedLimitOr( ' 7 ', 'Lines', 50, sRefused ) );
  Assert.AreEqual( 0, TypedLimitOr( '0', 'Lines', 0, sRefused ), 'the setting as it is' );
  Assert.AreEqual( '', sRefused );
  Assert.AreEqual( 50, TypedLimitOr( '0', 'Lines', 50, sRefused ) );
  Assert.AreEqual( 5, TypedLimitOr( 'many', 'Parameters', 5, sRefused ) );
  Assert.AreEqual( 'Lines "0": enter a whole number of 1 or more.  It stays at 50.' + sLineBreak +
    'Parameters "many": enter a whole number of 1 or more.  It stays at 5.', sRefused, False );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestActivateProjectViews );

end.
