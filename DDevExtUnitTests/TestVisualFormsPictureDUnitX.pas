{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestVisualFormsPictureDUnitX;

/// <summary>Tests for <c>VisualFormsPicture</c>: real forms that are never shown, drawn and read back by pixel.</summary>

interface

uses
  DUnitX.TestFramework, Winapi.Windows, Vcl.Forms, Vcl.Graphics;

type
  /// <summary>Pictures of forms, and their thumbnails.</summary>
  [ TestFixture ]
  TTestVisualFormsPicture = class
  private
    /// <summary>This test's own temporary folder.</summary>
    FRoot: string;
    /// <summary>The form drawn: 200 x 100, yellow, a red panel with an edit on it at its right, never shown.</summary>
    FForm: TForm;
    /// <summary>The picture a test made.</summary>
    FPicture: TBitmap;
    /// <summary>Checks the form's corners and its panel are where they belong in <see cref="FPicture"/>.</summary>
    /// <param name="AWhat">What was drawn, for a failure's message.</param>
    procedure CheckPicture( const AWhat: string );
  public
    /// <summary>Makes the folder and the form.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the form and the picture, and deletes the folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a form that was never shown is drawn whole, its windowed children included, and lands exactly on
    /// the bitmap whatever border it has: <c>PaintTo</c> shifts it by a frame of its own.</summary>
    /// <param name="AStyle">The border style's ordinal.</param>
    [ Test ]
    [ NamedTestCase( 'None', '0' ) ]
    [ NamedTestCase( 'Single', '1' ) ]
    [ NamedTestCase( 'Sizeable', '2' ) ]
    [ NamedTestCase( 'Dialog', '3' ) ]
    procedure Drawn_WholeAndInPlace( const AStyle: Integer );
    /// <summary>Proves drawing a hidden form does not show it.</summary>
    [ Test ]
    procedure Drawn_ShowsNothing;
    /// <summary>Proves a window on the form that is no VCL control is drawn, in its place, when asked for and only then, one
    /// on a panel too, and a hidden one never: the form designer puts the icons of a data module's components there so.
    /// </summary>
    [ Test ]
    procedure Drawn_ForeignWindows_WhenAskedFor;
    /// <summary>Proves nil and a form without a client area are refused, not drawn as an empty picture.</summary>
    [ Test ]
    procedure Drawn_NothingToDraw_Raises;
    /// <summary>Proves a saved picture is a PNG file that reads back the same, replaces an older one, and leaves no
    /// temporary file.</summary>
    [ Test ]
    procedure Save_ReadsBack;
    /// <summary>Proves a thumbnail keeps the proportions, is not enlarged, and averages the pixels: fine black and white
    /// lines come out grey.</summary>
    [ Test ]
    procedure Shrunk_KeepsProportionsAndAverages;
    /// <summary>Proves a file that is not there, is no PNG, is empty, is cut short or is held gives no thumbnail and no
    /// error, and a good one does.</summary>
    [ Test ]
    procedure TryLoad_BadFiles_GiveNone;
    /// <summary>Proves a picture file with one changed byte, wherever it is, gives no picture and comes back at all: Delphi's
    /// PNG decoder can loop for ever on one, which would stop the IDE each time the picture is drawn.</summary>
    [ Test ]
    procedure TryLoadPicture_ChangedByte_GivesNone;
    /// <summary>Proves a picture is read back at its full size, as Copy Form and Print Form need it, and that a file
    /// that is not there gives none.</summary>
    [ Test ]
    procedure TryLoadPicture_FullSize;
    /// <summary>Proves a picture drawn as a device-independent bitmap fills exactly the rectangle it is given, stretched,
    /// the right way up and round ( a quarter of each colour lands in its own corner ), and touches nothing outside it
    /// ( Print Form draws it on the printer this way ).</summary>
    [ Test ]
    procedure DrawStretched_FillsTheRect;
  end;

implementation

uses
  System.Classes, System.Generics.Collections, System.IOUtils, System.SysUtils, System.Types, Vcl.Controls, Vcl.ExtCtrls, Vcl.StdCtrls, GllDUnitX.Station,
  VisualFormsPicture;

procedure TTestVisualFormsPicture.Setup;
begin
  FRoot             := TPath.Combine( TPath.GetTempPath, 'VisualFormsPicture-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FRoot );
  FForm             := TForm.CreateNew( nil );
  FForm.ClientWidth := 200;
  FForm.ClientHeight := 100;
  FForm.Color       := clYellow;
  var oPanel        := TPanel.Create( FForm );
  oPanel.Parent     := FForm;
  oPanel.ParentBackground := False;
  oPanel.BevelOuter := bvNone;
  oPanel.Color      := clRed;
  oPanel.SetBounds( 150, 0, 50, 100 );
  var oEdit         := TEdit.Create( FForm );
  oEdit.Parent      := oPanel;
  oEdit.Color       := clBlue;
  oEdit.SetBounds( 10, 10, 30, 24 );
end;

procedure TTestVisualFormsPicture.TearDown;
begin
  FreeAndNil( FPicture );
  FreeAndNil( FForm );
  if FRoot <> '' then
    TDirectory.Delete( FRoot, True );
  FRoot             := '';
end;

procedure TTestVisualFormsPicture.CheckPicture( const AWhat: string );
begin
  Assert.AreEqual( 200, FPicture.Width, AWhat + ': width' );
  Assert.AreEqual( 100, FPicture.Height, AWhat + ': height' );
  Assert.AreEqual<TColor>( clYellow, FPicture.Canvas.Pixels[ 0, 0 ], AWhat + ': top left, no frame' );
  Assert.AreEqual<TColor>( clYellow, FPicture.Canvas.Pixels[ 149, 99 ], AWhat + ': beside the panel' );
  Assert.AreEqual<TColor>( clRed, FPicture.Canvas.Pixels[ 150, 99 ], AWhat + ': the panel starts' );
  Assert.AreEqual<TColor>( clRed, FPicture.Canvas.Pixels[ 199, 99 ], AWhat + ': bottom right' );
  Assert.AreEqual<TColor>( clBlue, FPicture.Canvas.Pixels[ 175, 22 ], AWhat + ': the edit on the panel' );
end;

procedure TTestVisualFormsPicture.Drawn_WholeAndInPlace( const AStyle: Integer );
begin
  FForm.BorderStyle := TFormBorderStyle( AStyle );
  FForm.ClientWidth := 200;
  FForm.ClientHeight := 100;
  FPicture          := DrawnPicture( FForm );
  CheckPicture( 'Style ' + AStyle.ToString );
end;

procedure TTestVisualFormsPicture.Drawn_ShowsNothing;
begin
  FPicture          := DrawnPicture( FForm );
  Assert.IsFalse( FForm.Visible, 'The form is still hidden' );
  // The style bit, not IsWindowVisible: that is False for every window when the suite runs in a service's session
  Assert.AreEqual<Integer>( 0, GetWindowLong( FForm.Handle, GWL_STYLE ) and WS_VISIBLE, 'So is its window' );
end;

procedure TTestVisualFormsPicture.Drawn_ForeignWindows_WhenAskedFor;

const
  cClass            = 'VisualFormsTestWindow';

  // A black window, made without the VCL
  procedure AddWindow( const AOn: HWND; const ALeft: Integer; const AStyle: DWORD );
  begin
    Assert.AreNotEqual<HWND>( 0, CreateWindowEx( 0, cClass, nil, WS_CHILD or AStyle, ALeft, 20, 30, 30, AOn, 0,
      HInstance, nil ), 'The window was made' );
  end;

begin
  RequireInteractiveStation( 'windows that are showing' );
  // Not one of Windows' own classes: PrintWindow refuses those that draw on their parent's device context, as STATIC does
  var rClass        := Default( TWndClass );
  rClass.lpfnWndProc := @DefWindowProc;
  rClass.hInstance  := HInstance;
  rClass.hbrBackground := GetStockObject( BLACK_BRUSH );
  rClass.lpszClassName := cClass;
  Assert.AreNotEqual<Integer>( 0, Winapi.Windows.RegisterClass( rClass ), 'The class was registered' );
  try
    FForm.BorderStyle := bsNone;
    FForm.Position    := poDesigned;
    FForm.SetBounds( -3000, -3000, 200, 100 );
    ShowWindow( FForm.Handle, SW_SHOWNOACTIVATE );
    FForm.Controls[ 0 ].Visible := True;
    ShowWindow( TWinControl( FForm.Controls[ 0 ] ).Handle, SW_SHOWNA );
    AddWindow( FForm.Handle, 60, WS_VISIBLE );
    AddWindow( FForm.Handle, 110, 0 );
    AddWindow( TWinControl( FForm.Controls[ 0 ] ).Handle, 15, WS_VISIBLE );
    FPicture          := DrawnPicture( FForm );
    Assert.AreEqual<TColor>( clYellow, FPicture.Canvas.Pixels[ 75, 35 ], 'Not asked for' );
    FreeAndNil( FPicture );
    FPicture          := DrawnPicture( FForm, True );
    Assert.AreEqual<TColor>( clBlack, FPicture.Canvas.Pixels[ 61, 21 ], 'Its first corner' );
    Assert.AreEqual<TColor>( clBlack, FPicture.Canvas.Pixels[ 88, 48 ], 'Its last corner' );
    Assert.AreEqual<TColor>( clYellow, FPicture.Canvas.Pixels[ 58, 18 ], 'Beside it' );
    Assert.AreEqual<TColor>( clYellow, FPicture.Canvas.Pixels[ 125, 35 ], 'The hidden one' );
    Assert.AreEqual<TColor>( clBlack, FPicture.Canvas.Pixels[ 180, 45 ], 'The one on the panel' );
  finally
    // The form's windows go first: a class in use cannot be unregistered
    FreeAndNil( FForm );
    Winapi.Windows.UnregisterClass( cClass, HInstance );
  end;
end;

procedure TTestVisualFormsPicture.Drawn_NothingToDraw_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      FPicture      := DrawnPicture( nil );
    end, EArgumentNilException );
  FForm.BorderStyle := bsNone;
  FForm.ClientHeight := 0;
  Assert.WillRaise(
    procedure
    begin
      FPicture      := DrawnPicture( FForm );
    end, EInvalidOpException );
end;

procedure TTestVisualFormsPicture.Save_ReadsBack;
begin
  var sFile         := TPath.Combine( FRoot, 'Form.png' );
  TFile.WriteAllText( sFile, 'an older picture' );
  FPicture          := DrawnPicture( FForm );
  SavePicture( FPicture, sFile );
  FreeAndNil( FPicture );
  Assert.AreEqual( 'PNG', TEncoding.ASCII.GetString( Copy( TFile.ReadAllBytes( sFile ), 1, 3 ) ), 'A PNG file' );
  Assert.AreEqual<NativeInt>( 1, Length( TDirectory.GetFiles( FRoot ) ), 'No temporary file is left' );
  Assert.IsTrue( TryLoadThumbnail( sFile, TSize.Create( 400, 400 ), FPicture ) );
  CheckPicture( 'Read back' );
end;

procedure TTestVisualFormsPicture.Shrunk_KeepsProportionsAndAverages;
begin
  var oLines        := TBitmap.Create;
  try
    oLines.PixelFormat := pf24bit;
    oLines.SetSize( 400, 200 );
    for var iX := 0 to 399 do
    begin
      oLines.Canvas.Pen.Color := TColor( Ord( Odd( iX ) ) * $FFFFFF );
      oLines.Canvas.MoveTo( iX, 0 );
      oLines.Canvas.LineTo( iX, 200 );
    end;
    FPicture        := ShrunkPicture( oLines, TSize.Create( 100, 100 ) );
    Assert.AreEqual( 100, FPicture.Width );
    Assert.AreEqual( 50, FPicture.Height, 'Half as high as it is wide, like the picture' );
    var iGrey       := GetGValue( FPicture.Canvas.Pixels[ 50, 25 ] );
    Assert.IsTrue( ( iGrey > 100 ) and ( iGrey < 156 ), 'Averaged, not ' + IntToStr( iGrey ) );
    FreeAndNil( FPicture );
    FPicture        := ShrunkPicture( oLines, TSize.Create( 1000, 1000 ) );
    Assert.AreEqual( 400, FPicture.Width, 'Not enlarged' );
  finally
    oLines.Free;
  end;
end;

procedure TTestVisualFormsPicture.TryLoadPicture_FullSize;
begin
  var sFile         := TPath.Combine( FRoot, 'Form.png' );
  Assert.IsFalse( TryLoadPicture( sFile, FPicture ), 'Not there' );
  Assert.IsNull( FPicture );
  var oWhole        := DrawnPicture( FForm );
  try
    SavePicture( oWhole, sFile );
  finally
    oWhole.Free;
  end;
  Assert.IsTrue( TryLoadPicture( sFile, FPicture ), 'Saved' );
  Assert.AreEqual( 200, FPicture.Width, 'Full width' );
  Assert.AreEqual( 100, FPicture.Height, 'Full height' );
  CheckPicture( 'Read at full size' );
end;

procedure TTestVisualFormsPicture.TryLoadPicture_ChangedByte_GivesNone;
begin
  var sFile         := TPath.Combine( FRoot, 'Form.png' );
  var oWhole        := DrawnPicture( FForm );
  try
    SavePicture( oWhole, sFile );
  finally
    oWhole.Free;
  end;
  var aBytes        := TFile.ReadAllBytes( sFile );
  for var I := 0 to High( aBytes ) do
  begin
    var aChanged    := Copy( aBytes );
    aChanged[ I ]   := aChanged[ I ] xor $10;
    TFile.WriteAllBytes( sFile, aChanged );
    Assert.IsFalse( TryLoadPicture( sFile, FPicture ), 'Byte ' + IntToStr( I ) );
    Assert.IsNull( FPicture );
  end;
end;

procedure TTestVisualFormsPicture.DrawStretched_FillsTheRect;
begin
  FPicture          := TBitmap.Create;
  FPicture.PixelFormat := pf24bit;
  FPicture.SetSize( 10, 10 );
  for var rQuarter in [ TPair<TRect, TColor>.Create( TRect.Create( 0, 0, 5, 5 ), clRed ),
    TPair<TRect, TColor>.Create( TRect.Create( 5, 0, 10, 5 ), clLime ),
    TPair<TRect, TColor>.Create( TRect.Create( 0, 5, 5, 10 ), clBlue ),
    TPair<TRect, TColor>.Create( TRect.Create( 5, 5, 10, 10 ), clYellow ) ] do
  begin
    FPicture.Canvas.Brush.Color := rQuarter.Value;
    FPicture.Canvas.FillRect( rQuarter.Key );
  end;
  var oPage         := TBitmap.Create;
  try
    oPage.PixelFormat := pf24bit;
    oPage.SetSize( 60, 40 );
    oPage.Canvas.Brush.Color := clWhite;
    oPage.Canvas.FillRect( TRect.Create( 0, 0, 60, 40 ) );
    // Twice as wide as tall:  each quarter covers 20 x 10, the first at ( 5, 5 )
    DrawStretched( oPage.Canvas, TRect.Create( 5, 5, 45, 25 ), FPicture );
    Assert.AreEqual<TColor>( clRed, oPage.Canvas.Pixels[ 10, 8 ], 'Top left' );
    Assert.AreEqual<TColor>( clLime, oPage.Canvas.Pixels[ 38, 8 ], 'Top right' );
    Assert.AreEqual<TColor>( clBlue, oPage.Canvas.Pixels[ 10, 22 ], 'Bottom left' );
    Assert.AreEqual<TColor>( clYellow, oPage.Canvas.Pixels[ 38, 22 ], 'Bottom right' );
    Assert.AreEqual<TColor>( clWhite, oPage.Canvas.Pixels[ 4, 4 ], 'Before it' );
    Assert.AreEqual<TColor>( clWhite, oPage.Canvas.Pixels[ 45, 15 ], 'Right of it' );
    Assert.AreEqual<TColor>( clWhite, oPage.Canvas.Pixels[ 25, 25 ], 'Below it' );
  finally
    oPage.Free;
  end;
end;

procedure TTestVisualFormsPicture.TryLoad_BadFiles_GiveNone;
begin
  var rBox          := TSize.Create( 50, 50 );
  var sFile         := TPath.Combine( FRoot, 'Form.png' );
  Assert.IsFalse( TryLoadThumbnail( sFile, rBox, FPicture ), 'Not there' );
  TFile.WriteAllText( sFile, '' );
  Assert.IsFalse( TryLoadThumbnail( sFile, rBox, FPicture ), 'Empty' );
  TFile.WriteAllText( sFile, 'This is no picture at all' );
  Assert.IsFalse( TryLoadThumbnail( sFile, rBox, FPicture ), 'No PNG' );
  var oWhole        := DrawnPicture( FForm );
  try
    SavePicture( oWhole, sFile );
  finally
    oWhole.Free;
  end;
  var aBytes        := TFile.ReadAllBytes( sFile );
  for var iKeep in [ 8, 20, 40, Length( aBytes ) div 2 ] do
  begin
    TFile.WriteAllBytes( sFile, Copy( aBytes, 0, iKeep ) );
    Assert.IsFalse( TryLoadThumbnail( sFile, rBox, FPicture ), 'Cut to ' + IntToStr( iKeep ) );
    Assert.IsNull( FPicture );
  end;
  TFile.WriteAllBytes( sFile, aBytes );
  var oHold         := TFileStream.Create( sFile, fmOpenRead or fmShareExclusive );
  try
    Assert.IsFalse( TryLoadThumbnail( sFile, rBox, FPicture ), 'Held' );
  finally
    oHold.Free;
  end;
  Assert.IsTrue( TryLoadThumbnail( sFile, rBox, FPicture ), 'Whole again' );
  Assert.AreEqual( 50, FPicture.Width );
  Assert.AreEqual( 25, FPicture.Height );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestVisualFormsPicture );

end.
