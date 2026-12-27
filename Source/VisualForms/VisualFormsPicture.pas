{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Visual Forms, by Jeremy North ( JED            *}
{* Software ).                                                                *}
{*                                                                            *}
{******************************************************************************}

unit VisualFormsPicture;

/// <summary>Visual Forms' pictures: draws a form or frame into a bitmap, keeps it as a PNG file, and makes the
/// thumbnail shown.  Free of ToolsAPI, so the test suite can link it.
/// <para>The form is drawn by the VCL ( <c>PaintTo</c> ), never copied from the screen: no window is brought to the
/// front, and a form behind others comes out whole ( XE Plus Pack copied the screen for some forms ).</para></summary>

interface

uses
  Winapi.Windows, System.Types, Vcl.Controls, Vcl.Graphics;

/// <summary>Draws a control's client area, with every visible control on it, without its title bar and borders.
/// </summary>
/// <param name="AControl">The form or frame.  Its window, and its visible children's, are made if they are not there.
/// </param>
/// <param name="AWithForeign">Draw the visible windows on it too that are no VCL control: the form designer puts the icons
/// of a data module's components there so.  Windows draws those, and only while the control is showing.</param>
/// <returns>The picture; the caller frees it.</returns>
/// <exception cref="System.SysUtils.EArgumentNilException">AControl is nil.</exception>
/// <exception cref="System.SysUtils.EInvalidOpException">The client area is empty, as a minimised form's is, or Windows could
/// not draw a window on it.</exception>
function DrawnPicture( const AControl: TWinControl; const AWithForeign: Boolean = False ): TBitmap;

/// <summary>Writes a picture as a PNG file, in one step: a failure leaves the file that was there.</summary>
/// <param name="APicture">The picture.</param>
/// <param name="AFileName">The file; its folder must exist.</param>
/// <exception cref="System.Classes.EFCreateError">The folder cannot be written to.</exception>
/// <exception cref="System.Classes.EWriteError">The disk is full.</exception>
/// <exception cref="System.SysUtils.EInOutError">The file could not be replaced.</exception>
procedure SavePicture( const APicture: TBitmap; const AFileName: string );

/// <summary>A picture shrunk into a box, its proportions kept and its pixels averaged; a smaller picture is not
/// enlarged.</summary>
/// <param name="APicture">The picture.</param>
/// <param name="ABox">The box.</param>
/// <returns>The thumbnail, as large as the picture drawn and no larger; the caller frees it.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The picture or the box is empty.</exception>
function ShrunkPicture( const APicture: TBitmap; const ABox: TSize ): TBitmap;

/// <summary>The thumbnail of a picture file.</summary>
/// <param name="AFileName">The PNG file.</param>
/// <param name="ABox">The box it must fit.</param>
/// <param name="AThumbnail">The thumbnail, which the caller frees; nil when there is none.</param>
/// <returns>False when the file is not there, is held by another program, is damaged or is no PNG file: the form is then shown
/// without a picture until it is captured again.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The box is empty.</exception>
function TryLoadThumbnail( const AFileName: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;

/// <summary>A picture file at its full size.</summary>
/// <param name="AFileName">The PNG file.</param>
/// <param name="APicture">The picture, which the caller frees; nil when there is none.</param>
/// <returns>False when the file is not there, is held by another program, is damaged or is no PNG file.</returns>
function TryLoadPicture( const AFileName: string; out APicture: TBitmap ): Boolean;

/// <summary>Draws a picture stretched into a rectangle as a device-independent bitmap, which a printer takes where it
/// may refuse a copy from a screen-compatible bitmap.</summary>
/// <param name="ACanvas">The canvas to draw on, such as the printer's.</param>
/// <param name="ARect">Where the picture goes.</param>
/// <param name="APicture">The picture.</param>
/// <exception cref="System.SysUtils.EOSError">Windows refused to draw it.</exception>
procedure DrawStretched( const ACanvas: TCanvas; const ARect: TRect; const APicture: TBitmap );

implementation

uses
  System.Classes, System.SysUtils, System.ZLib, Vcl.Imaging.pngimage, AtomicFileReplace, VisualFormsCore;

/// <summary>How far in from its corner <c>PaintTo</c> draws a window's client area: it draws a plain frame of its own in
/// place of the window's borders.</summary>
/// <param name="AWindow">The window.</param>
/// <returns>The frame's width, in pixels.</returns>
function PaintToInset( const AWindow: HWND ): Integer;
begin
  if GetWindowLong( AWindow, GWL_EXSTYLE ) and WS_EX_CLIENTEDGE <> 0 then
    Result          := 2
  else if GetWindowLong( AWindow, GWL_STYLE ) and WS_BORDER <> 0 then
    Result          := 1
  else
    Result          := 0;
end;

/// <summary>Has a window draw itself, with the windows on it; <c>Winapi.Windows</c> does not declare it.</summary>
/// <param name="AWindow">The window.</param>
/// <param name="ADC">Where it is drawn, from the corner.</param>
/// <param name="AFlags">0 for the whole window.</param>
/// <returns>False when it was not drawn.</returns>
function PrintWindow( AWindow: HWND; ADC: HDC; AFlags: UINT ): BOOL; stdcall; external user32 name 'PrintWindow';

/// <summary>Draws the visible windows on a control that are no VCL control, which <c>PaintTo</c> leaves out.</summary>
/// <param name="AControl">The control.</param>
/// <param name="AWindow">The window whose children are looked at: the control's to begin with.</param>
/// <param name="ACanvas">Where the control's client area is drawn, from the corner.</param>
procedure DrawForeignWindows( const AControl: TWinControl; const AWindow: HWND; const ACanvas: TCanvas );
var
  rWindow           : TRect;
begin
  // From the bottom one up, each before what stands over it
  var hChild        := GetWindow( AWindow, GW_CHILD );
  if hChild <> 0 then
    hChild          := GetWindow( hChild, GW_HWNDLAST );
  while hChild <> 0 do
  begin
    if IsWindowVisible( hChild ) and GetWindowRect( hChild, rWindow ) and not rWindow.IsEmpty then
      if FindControl( hChild ) <> nil then
        DrawForeignWindows( AControl, hChild, ACanvas )
      else
      begin
        var oWindow := TBitmap.Create;
        try
          oWindow.PixelFormat := pf24bit;
          oWindow.SetSize( rWindow.Width, rWindow.Height );
          oWindow.Canvas.Lock;
          try
            // With the windows on it
            if not PrintWindow( hChild, oWindow.Canvas.Handle, 0 ) then
              raise EInvalidOpException.CreateFmt( 'Windows did not draw a part of %s', [ AControl.Name ] );
          finally
            oWindow.Canvas.Unlock;
          end;
          var rAt   := AControl.ScreenToClient( rWindow.TopLeft );
          ACanvas.Draw( rAt.X, rAt.Y, oWindow );
        finally
          oWindow.Free;
        end;
      end;
    hChild          := GetWindow( hChild, GW_HWNDPREV );
  end;
end;

function DrawnPicture( const AControl: TWinControl; const AWithForeign: Boolean ): TBitmap;
begin
  if AControl = nil then
    raise EArgumentNilException.Create( 'No form to draw' );
  AControl.HandleNeeded;
  var rClient       := AControl.ClientRect;
  if rClient.IsEmpty then
    raise EInvalidOpException.CreateFmt( '%s has no client area to draw', [ AControl.Name ] );
  Result            := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize( rClient.Width, rClient.Height );
    var iInset      := PaintToInset( AControl.Handle );
    // The canvas, never its handle: only this overload locks it, and the VCL frees an unlocked bitmap's device context
    // as the child controls handle messages, which leaves most of them out
    AControl.PaintTo( Result.Canvas, -iInset, -iInset );
    if AWithForeign then
      DrawForeignWindows( AControl, AControl.Handle, Result.Canvas );
  except
    Result.Free;
    raise;
  end;
end;

procedure SavePicture( const APicture: TBitmap; const AFileName: string );
begin
  var oPng          := TPngImage.Create;
  try
    oPng.Assign( APicture );
    // TPngImage ignores how much of it was written, so on a full disk a cut-off file replaced the good one.  A memory
    // stream's SaveToFile raises.
    var oBytes      := TMemoryStream.Create;
    try
      oPng.SaveToStream( oBytes );
      WriteFileAtomically( AFileName,
        procedure( ATempName: string )
        begin
          oBytes.SaveToFile( ATempName );
        end );
    finally
      oBytes.Free;
    end;
  finally
    oPng.Free;
  end;
end;

function ShrunkPicture( const APicture: TBitmap; const ABox: TSize ): TBitmap;
begin
  var rSize         := FittedSize( TSize.Create( APicture.Width, APicture.Height ), ABox );
  Result            := TBitmap.Create;
  try
    Result.PixelFormat := pf24bit;
    Result.SetSize( rSize.cx, rSize.cy );
    APicture.Canvas.Lock;
    Result.Canvas.Lock;
    try
      // Not StretchDraw: it sets its own mode, which drops pixels instead of averaging them
      SetStretchBltMode( Result.Canvas.Handle, HALFTONE );
      SetBrushOrgEx( Result.Canvas.Handle, 0, 0, nil );
      if not StretchBlt( Result.Canvas.Handle, 0, 0, rSize.cx, rSize.cy, APicture.Canvas.Handle, 0, 0, APicture.Width,
        APicture.Height, SRCCOPY ) then
        RaiseLastOSError;
    finally
      Result.Canvas.Unlock;
      APicture.Canvas.Unlock;
    end;
  except
    Result.Free;
    raise;
  end;
end;

/// <summary>True when every block of a PNG file is there and has the checksum stored with it.  Vcl.Imaging.pngimage decodes
/// the pixels before it compares any checksum, and a changed byte can send its decoder into an endless loop.</summary>
/// <param name="AData">The file's bytes.</param>
/// <param name="ASize">How many there are.</param>
/// <returns>False for a damaged or cut-off file, and for one that is no PNG file.</returns>
function PngIsSound( const AData: PByte; const ASize: NativeInt ): Boolean;
const
  cSignature        : array[ 0..7 ] of Byte = ( $89, $50, $4E, $47, $0D, $0A, $1A, $0A );
  cLastBlock        = $49454E44;      // IEND
  cFraming          = 12;             // a block's length, name and checksum, 4 bytes each

  function NumberAt( const AOffset: NativeInt ): Cardinal;
  begin
    Result          := ( Cardinal( AData[ AOffset ] ) shl 24 ) or ( Cardinal( AData[ AOffset + 1 ] ) shl 16 ) or
      ( Cardinal( AData[ AOffset + 2 ] ) shl 8 ) or AData[ AOffset + 3 ];
  end;

begin
  if ( ASize < SizeOf( cSignature ) ) or not CompareMem( AData, @cSignature, SizeOf( cSignature ) ) then
    Exit( False );
  var iAt: NativeInt := SizeOf( cSignature );
  while ASize - iAt >= cFraming do
  begin
    var iLength     := NumberAt( iAt );
    if Int64( iLength ) > ASize - iAt - cFraming then
      Exit( False );
    // The checksum covers the block's name and its data
    if Cardinal( crc32( 0, AData + iAt + 4, iLength + 4 ) ) <> NumberAt( iAt + 8 + NativeInt( iLength ) ) then
      Exit( False );
    if NumberAt( iAt + 4 ) = cLastBlock then
      Exit( True );
    Inc( iAt, NativeInt( iLength ) + cFraming );
  end;
  Result            := False;
end;

function TryLoadPicture( const AFileName: string; out APicture: TBitmap ): Boolean;
begin
  APicture          := nil;
  var oFile: TMemoryStream := nil;
  var oPng          := TPngImage.Create;
  try
    try
      oFile         := TMemoryStream.Create;
      oFile.LoadFromFile( AFileName );
      if not PngIsSound( oFile.Memory, oFile.Size ) then
        Exit( False );
      oPng.LoadFromStream( oFile );
    except
      // Not there or held, cut short, or no PNG file: none of them is ours to prevent
      on EFOpenError do
        Exit( False );
      on EReadError do
        Exit( False );
      // The PNG unit's twenty-odd error classes share no ancestor but Exception
      on E: Exception do
        if E.UnitName = TPngImage.UnitName then
          Exit( False )
        else
          raise;
    end;
    if oPng.Empty then
      Exit( False );
    APicture        := TBitmap.Create;
    try
      APicture.Assign( oPng );
    except
      FreeAndNil( APicture );
      raise;
    end;
  finally
    oPng.Free;
    oFile.Free;
  end;
  Result            := True;
end;

function TryLoadThumbnail( const AFileName: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
var
  oPicture          : TBitmap;
begin
  AThumbnail        := nil;
  Result            := TryLoadPicture( AFileName, oPicture );
  if not Result then
    Exit;
  try
    AThumbnail      := ShrunkPicture( oPicture, ABox );
  finally
    oPicture.Free;
  end;
end;

procedure DrawStretched( const ACanvas: TCanvas; const ARect: TRect; const APicture: TBitmap );
var
  iInfoSize         : DWORD;
  iBitsSize         : DWORD;
begin
  GetDIBSizes( APicture.Handle, iInfoSize, iBitsSize );
  var aInfo         : TBytes;
  var aBits         : TBytes;
  SetLength( aInfo, iInfoSize );
  SetLength( aBits, iBitsSize );
  if not GetDIB( APicture.Handle, APicture.Palette, aInfo[ 0 ], aBits[ 0 ] ) then
    RaiseLastOSError;
  var rInfo         := PBitmapInfo( @aInfo[ 0 ] );
  // Averaged, not every other pixel dropped, when the picture is shrunk to the page
  SetStretchBltMode( ACanvas.Handle, HALFTONE );
  SetBrushOrgEx( ACanvas.Handle, 0, 0, nil );
  // 0 lines, or GDI_ERROR ( -1 ) from some drivers, is a failure
  if StretchDIBits( ACanvas.Handle, ARect.Left, ARect.Top, ARect.Width, ARect.Height, 0, 0, rInfo.bmiHeader.biWidth,
    Abs( rInfo.bmiHeader.biHeight ), @aBits[ 0 ], rInfo^, DIB_RGB_COLORS, SRCCOPY ) <= 0 then
  begin
    var iError      := Winapi.Windows.GetLastError;
    if iError <> 0 then
      RaiseLastOSError( iError );
    raise EOSError.Create( 'Windows drew none of the picture, and gave no reason' );
  end;
end;

end.
