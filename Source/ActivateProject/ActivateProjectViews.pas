{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Activate Project add-in, by Jeremy North ( JED *}
{* Software ): its project list, its Alt+Tab-style switcher and its preview   *}
{* from the clipboard.  Written anew for Plus Pack                            *}
{* ( PP.ActivateProjectViews ), a later project, and moved here in 4.6.4; no  *}
{* code of XE Plus Pack's is used.                                            *}
{*                                                                            *}
{******************************************************************************}

unit ActivateProjectViews;

/// <summary>
/// Activate Project's windows, free of <c>ToolsAPI</c>: the Switch Project popup, the Activate Project list and the
/// preview confirmation, and the loading of a project's picture.  The feature unit ( <c>ActivateProject</c> ) gathers
/// the projects from the IDE and hands them over as <see cref="ActivateProjectCore.TProjectEntry"/>s.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.Types,
  Winapi.Windows, Winapi.Messages,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.Themes, Vcl.Imaging.pngimage,
  ActivateProjectCore, GuideForms;

type
  /// <summary>Themes a dialog as its host is themed ( the IDE's theming ); the views know nothing of the IDE.</summary>
  /// <param name="AForm">The dialog, made but not yet shown.</param>
  TFormThemer = reference to procedure( const AForm: TCustomForm );

  /// <summary>Called when a project is chosen on the Switch Project popup.</summary>
  /// <param name="AIndex">The chosen project's index in the list the popup was given.</param>
  TProjectChosenEvent = reference to procedure( const AIndex: Integer );

  /// <summary>The Switch Project popup ( XE Plus Pack's Alt+Tab-style switcher ): a button per project with its
  /// picture and name, the selected project's name and folder above them.  It is made once and hidden between uses.
  /// It chooses the selection when the opening shortcut's modifiers are let go of ( polled, so a release the popup
  /// never saw as a key message still counts ), on a click, or on Enter or Space; Esc, a click away from the buttons,
  /// or the popup losing the focus cancels.  The next and prior shortcuts, Left, Right and Tab step the selection.
  /// </summary>
  TSwitchProjectForm = class( TGuideForm )
  private
    /// <summary>The projects shown.</summary>
    FProjects: TArray<TProjectEntry>;
    /// <summary>Each project's picture, or nil for none; owned, freed when the popup closes.</summary>
    FGraphics: TArray<TGraphic>;
    /// <summary>The selected project.</summary>
    FSelection: TSwitchSelection;
    /// <summary>The picture size, in pixels.</summary>
    FIconSize: Integer;
    /// <summary>The number of buttons on a full row.</summary>
    FColumns: Integer;
    /// <summary>The shortcut that steps forwards; 0 for none.</summary>
    FNextShortCut: TShortCut;
    /// <summary>The shortcut that steps backwards; 0 for none.</summary>
    FPriorShortCut: TShortCut;
    /// <summary>The opening shortcut's modifiers that were held as the popup opened; empty when opened from the
    /// menu.</summary>
    FHeldAtOpen: TShiftState;
    /// <summary>Called with the chosen project.</summary>
    FOnChosen: TProjectChosenEvent;
    /// <summary>The style whose colours the popup is painted in.</summary>
    FStyle: TCustomStyleServices;
    /// <summary>Polls the modifier keys while the popup is open.</summary>
    FTimer: TTimer;
    /// <summary>Whether the popup is open: guards against closing twice ( hiding it deactivates it ).</summary>
    FOpen: Boolean;
    /// <summary>The cursor position when the popup opened: a window appearing under a still cursor gets a mouse
    /// move, which must not move the selection.</summary>
    FCursorAtOpen: TPoint;
    /// <summary>The popup's size and the place of its buttons, set by <c>LayOut</c>.</summary>
    FLayout: TSwitchLayout;
    /// <summary>Frees the pictures.</summary>
    procedure ClearGraphics;
    /// <summary>Sizes and places the popup for the projects shown.</summary>
    procedure LayOut;
    /// <summary>Chooses the selected project: closes the popup, then reports the choice.</summary>
    procedure Choose;
    /// <summary>Closes the popup without choosing.</summary>
    procedure Finish;
    /// <summary>Chooses the selection once the held modifiers are let go of.</summary>
    /// <param name="Sender">The timer, or nil from <c>KeyUp</c>.</param>
    procedure TimerTick( Sender: TObject );
    /// <summary>Cancels when the popup loses the focus.</summary>
    /// <param name="Message">The activation message.</param>
    procedure WMActivate( var Message: TWMActivate ); message WM_ACTIVATE;
    /// <summary>Takes Tab and the arrow keys for the popup: otherwise the form's dialog-key handling moves the focus
    /// with them ( the popup has no controls ), and <c>KeyDown</c> never sees them.</summary>
    /// <param name="Message">The key; its result is 1 for a key the popup wants.</param>
    procedure CMWantSpecialKey( var Message: TCMWantSpecialKey ); message CM_WANTSPECIALKEY;
  protected
    /// <summary>Makes the window a borderless tool popup with a drop shadow.</summary>
    /// <param name="Params">The window's creation parameters.</param>
    procedure CreateParams( var Params: TCreateParams ); override;
    /// <summary>Steps, chooses or cancels from the keyboard.</summary>
    /// <param name="Key">The key; set to 0 when handled.</param>
    /// <param name="Shift">The modifiers held.</param>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A key action this form does not know: a defect,
    /// raised only if <c>TSwitchKeyAction</c> gains a value.</exception>
    procedure KeyDown( var Key: Word; Shift: TShiftState ); override;
    /// <summary>Chooses when a modifier held at the start is let go of.</summary>
    /// <param name="Key">The key let go of.</param>
    /// <param name="Shift">The modifiers still held.</param>
    procedure KeyUp( var Key: Word; Shift: TShiftState ); override;
    /// <summary>Selects the button under the moving cursor.</summary>
    /// <param name="Shift">The keys and buttons held.</param>
    /// <param name="X">The cursor's horizontal position.</param>
    /// <param name="Y">The cursor's vertical position.</param>
    procedure MouseMove( Shift: TShiftState; X, Y: Integer ); override;
    /// <summary>Chooses the button clicked, or cancels for a click elsewhere.</summary>
    /// <param name="Button">The mouse button.</param>
    /// <param name="Shift">The keys and buttons held.</param>
    /// <param name="X">The cursor's horizontal position.</param>
    /// <param name="Y">The cursor's vertical position.</param>
    procedure MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer ); override;
    /// <summary>Paints the header and the buttons.</summary>
    procedure Paint; override;
  public
    /// <summary>Creates the popup, hidden.</summary>
    /// <param name="AOwner">The component that owns it; nil when the feature frees it itself.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Frees the pictures.</summary>
    destructor Destroy; override;
    /// <summary>Opens the popup with the selection one step from the active project, or, when it is already open,
    /// steps it.</summary>
    /// <param name="AProjects">The group's projects; the popup does not open for none.</param>
    /// <param name="AActiveIndex">The active project's index, or -1.</param>
    /// <param name="AForward">Step forwards ( Switch next ) or backwards ( Switch prior ).</param>
    /// <param name="ASettings">The picture size, buttons per row and the two switch shortcuts.</param>
    /// <param name="AHeldAtOpen">The opening shortcut's modifiers held now; empty when opened from the menu.</param>
    /// <param name="AStyle">The style to paint in; nil for the application's.</param>
    /// <param name="AOnChosen">Called with the chosen project once the popup has closed.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">ASettings is nil while the popup is closed.</exception>
    procedure Popup( const AProjects: TArray<TProjectEntry>; const AActiveIndex: Integer; const AForward: Boolean;
      const ASettings: TActivateProjectSettings; const AHeldAtOpen: TShiftState; const AStyle: TCustomStyleServices;
      const AOnChosen: TProjectChosenEvent );
    /// <summary>Closes the popup without choosing, when it is open.</summary>
    procedure Cancel;
    /// <summary>Whether the popup is open.</summary>
    property IsOpen: Boolean read FOpen;
  end;

/// <summary>Loads a project's picture.  A picture file that cannot be read, or an executable without a main icon, is
/// no picture: the caller shows the project's initial instead.</summary>
/// <param name="APicture">The picture to load.</param>
/// <param name="ASize">The icon size wanted, in pixels, for an executable's main icon.</param>
/// <returns>The picture, owned by the caller; nil for none.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">APicture's kind is one this routine does not know
/// ( one added to the type without a loader here ).</exception>
/// <exception cref="System.SysUtils.EArgumentException">APicture is a file with an extension Activate Project never
/// offers.</exception>
function LoadProjectGraphic( const APicture: TProjectPicture; const ASize: Integer ): TGraphic;

/// <summary>The Activate Project dialog ( XE Plus Pack's ): the group's projects with picture, name, personality and
/// path; OK or a double-click chooses.</summary>
/// <param name="AGroupName">The project group's name.</param>
/// <param name="AProjects">The group's projects.</param>
/// <param name="AActiveIndex">The active project's index, selected at the start; -1 for none.</param>
/// <param name="AThemer">Themes the dialog; nil for none.</param>
/// <param name="AChosen">The chosen project's index; -1 when the result is False.</param>
/// <returns>True when a project was chosen.</returns>
function ExecuteActivateProject( const AGroupName: string; const AProjects: TArray<TProjectEntry>;
  const AActiveIndex: Integer; const AThemer: TFormThemer; out AChosen: Integer ): Boolean;

/// <summary>The modifiers of a shortcut that were down when the key or click being handled was made.  Read it before
/// anything slow: it is the keyboard as of the message being handled ( <c>GetKeyState</c> ), so a quick tap still
/// counts, though the keys may be up by now; a menu click has none.</summary>
/// <param name="AShortCut">The shortcut.</param>
/// <returns>Those of its Shift, Ctrl and Alt that were down.</returns>
function HeldModifiers( const AShortCut: TShortCut ): TShiftState;

/// <summary>Makes a project's preview of a bitmap, scaled down to <see cref="ActivateProjectCore.PreviewSize"/>.
/// </summary>
/// <param name="ABitmap">The bitmap.</param>
/// <returns>The preview, owned by the caller.</returns>
/// <exception cref="Vcl.Graphics.EInvalidGraphic">The bitmap is empty.</exception>
/// <exception cref="System.Classes.EOutOfResources">GDI cannot make or scale a bitmap.</exception>
function MakePreview( const ABitmap: TBitmap ): TPngImage;

/// <summary>Shows the clipboard's picture and asks whether to save it as the active project's preview.</summary>
/// <param name="AGraphic">The picture.</param>
/// <param name="AProjectName">The active project's name.</param>
/// <param name="ATargetFile">The file it would be saved as.</param>
/// <param name="AThemer">Themes the dialog; nil for none.</param>
/// <returns>True when the user said Yes.</returns>
function ExecuteConfirmPreview( const AGraphic: TGraphic; const AProjectName, ATargetFile: string;
  const AThemer: TFormThemer ): Boolean;

implementation

uses
  System.SysUtils, System.Math, System.IOUtils, System.UITypes,
  Vcl.StdCtrls, Vcl.Buttons, Vcl.Imaging.jpeg;

const
  /// <summary>Load a module's resources only, never its code: Windows SDK value, not declared by Winapi.Windows.
  /// </summary>
  LOAD_LIBRARY_AS_IMAGE_RESOURCE = $20;
  /// <summary>How often the popup polls the modifier keys, in milliseconds.</summary>
  cPollInterval     = 30;
  /// <summary>The most pixels a JPEG picture may have, its bitmap then taking 300 MB: any camera's photo is smaller, a
  /// damaged header may claim 65500 x 65500.</summary>
  cMaxJpegPixels    = 100 * 1000 * 1000;
  /// <summary>The picture size in the Activate Project list, in pixels.</summary>
  cListIconSize     = 32;

/// <summary>Reads an executable's main icon as a resource image, never running any of its code.</summary>
/// <param name="AExeFile">The executable.</param>
/// <param name="ASize">The icon size wanted, in pixels.</param>
/// <returns>The icon, owned by the caller; nil when the file cannot be mapped or has no <c>MAINICON</c>.</returns>
function LoadExeIcon( const AExeFile: string; const ASize: Integer ): TGraphic;
begin
  Result            := nil;
  // As a resource image only: LoadLibrary would run the executable's TLS callbacks and DLL imports inside the IDE
  var Module        := LoadLibraryEx( PChar( AExeFile ), 0, LOAD_LIBRARY_AS_DATAFILE or LOAD_LIBRARY_AS_IMAGE_RESOURCE );
  // A file Windows cannot map ( being written by a build, or not an image ) has no picture
  if Module = 0 then
    Exit;
  try
    // Not LR_SHARED, so the icon is a copy that outlives the module
    var Icon        := HICON( LoadImage( Module, 'MAINICON', IMAGE_ICON, ASize, ASize, 0 ) );
    if Icon <> 0 then
    begin
      var Graphic   := TIcon.Create;
      Graphic.Handle := Icon;
      Result        := Graphic;
    end;
  finally
    FreeLibrary( Module );
  end;
end;

/// <summary>Refuses a PNG file whose header claims a size no project picture has ( <c>PngHeaderTooLarge</c> ), before
/// <c>Vcl.Imaging.pngimage</c> allocates for it.</summary>
/// <param name="AFileName">The PNG file.</param>
/// <exception cref="Vcl.Graphics.EInvalidGraphic">The header claims a width or height above
/// <c>cMaxPictureSide</c>.</exception>
/// <exception cref="System.Classes.EStreamError">The file cannot be opened or read.</exception>
procedure CheckPngSize( const AFileName: string );
var
  Header            : TBytes;
begin
  SetLength( Header, cPngSizeHeaderLength );
  var Stream        := TFileStream.Create( AFileName, fmOpenRead or fmShareDenyWrite );
  try
    SetLength( Header, Stream.Read( Header, cPngSizeHeaderLength ) );
  finally
    Stream.Free;
  end;
  if PngHeaderTooLarge( Header ) then
    raise EInvalidGraphic.CreateFmt( '%s claims a picture larger than %d pixels a side', [ AFileName, cMaxPictureSide ] );
end;

/// <summary>Reads a picture file by its extension.</summary>
/// <param name="AFileName">The file: <c>.png</c>, <c>.jpg</c> or <c>.bmp</c>.</param>
/// <returns>The picture, owned by the caller.</returns>
/// <exception cref="System.SysUtils.EArgumentException">Another extension.</exception>
/// <exception cref="Vcl.Graphics.EInvalidGraphic">A damaged picture, a PNG one included.</exception>
/// <exception cref="System.Classes.EStreamError">The file cannot be opened or read.</exception>
function LoadPictureFile( const AFileName: string ): TGraphic;
begin
  var Extension     := TPath.GetExtension( AFileName );
  if SameText( Extension, '.png' ) then
  begin
    CheckPngSize( AFileName );
    Result          := TPngImage.Create;
  end
  else if SameText( Extension, '.jpg' ) then
    Result          := TJPEGImage.Create
  else if SameText( Extension, '.bmp' ) then
    Result          := TBitmap.Create
  else
    raise EArgumentException.CreateFmt( '%s is not a picture file Activate Project reads', [ AFileName ] );
  try
    Result.LoadFromFile( AFileName );
    // LoadFromFile reads only a JPEG's header; the rest is decoded at the first paint, which would raise there
    if Result is TJPEGImage then
    begin
      if Int64( Result.Width ) * Result.Height > cMaxJpegPixels then
        raise EInvalidGraphic.CreateFmt( '%s claims a picture of more than %d pixels', [ AFileName, cMaxJpegPixels ] );
      TJPEGImage( Result ).DIBNeeded;
    end;
  except
    on E: Exception do
    begin
      Result.Free;
      // Vcl.Imaging.pngimage raises some twenty classes for a damaged file, each straight from Exception ( only one
      // is EPngError ): every one of them is turned into EInvalidGraphic, the class a damaged picture raises elsewhere
      if E.ClassType.UnitName = TPngImage.UnitName then
        raise EInvalidGraphic.CreateFmt( '%s is not a readable PNG picture: %s', [ AFileName, E.Message ] );
      raise;
    end;
  end;
end;

function LoadProjectGraphic( const APicture: TProjectPicture; const ASize: Integer ): TGraphic;
begin
  case APicture.Kind of
    ppkNone:
      Result        := nil;
    ppkFile:
      try
        Result      := LoadPictureFile( APicture.FileName );
      except
        // The user's file, which may be damaged, locked or deleted since: it is shown as no picture.  A damaged PNG
        // arrives as EInvalidGraphic too ( LoadPictureFile )
        on EInvalidGraphic do
          Result    := nil;
        on EStreamError do
          Result    := nil;
        // A header claiming a bitmap larger than GDI will make
        on EOutOfResources do
          Result    := nil;
      end;
    ppkExeIcon:
      Result        := LoadExeIcon( APicture.FileName, ASize );
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Picture kind %d', [ Ord( APicture.Kind ) ] );
  end;
end;

/// <summary>Draws a picture as large as fits in a rectangle, keeping its shape, centred.</summary>
/// <param name="ACanvas">The canvas.</param>
/// <param name="ARect">The rectangle.</param>
/// <param name="AGraphic">The picture; nothing is drawn for one with no size.</param>
procedure DrawFitted( const ACanvas: TCanvas; const ARect: TRect; const AGraphic: TGraphic );
begin
  if ( AGraphic.Width <= 0 ) or ( AGraphic.Height <= 0 ) then
    Exit;
  var Scale         := Min( ARect.Width / AGraphic.Width, ARect.Height / AGraphic.Height );
  var Width         := Max( 1, Round( AGraphic.Width * Scale ) );
  var Height        := Max( 1, Round( AGraphic.Height * Scale ) );
  var Left          := ARect.Left + ( ARect.Width - Width ) div 2;
  var Top           := ARect.Top + ( ARect.Height - Height ) div 2;
  ACanvas.StretchDraw( Rect( Left, Top, Left + Width, Top + Height ), AGraphic );
end;

/// <summary>Draws the stand-in for a project with no picture: its initial on a rounded square.</summary>
/// <param name="ACanvas">The canvas.</param>
/// <param name="ARect">The square.</param>
/// <param name="AName">The project's name.</param>
/// <param name="AFill">The square's colour.</param>
/// <param name="AText">The initial's colour.</param>
procedure DrawInitial( const ACanvas: TCanvas; const ARect: TRect; const AName: string; const AFill, AText: TColor );
begin
  ACanvas.Brush.Style := bsSolid;
  ACanvas.Brush.Color := AFill;
  ACanvas.Pen.Color := AFill;
  ACanvas.RoundRect( ARect, ARect.Width div 5, ARect.Height div 5 );
  var Initial       : string := '?';
  if AName <> '' then
    Initial         := UpperCase( AName[ 1 ] );
  ACanvas.Font.Color := AText;
  ACanvas.Font.Style := [ TFontStyle.fsBold ];
  ACanvas.Font.Height := -Max( 8, ARect.Height * 3 div 5 );
  ACanvas.Brush.Style := bsClear;
  var TextRect      := ARect;
  DrawText( ACanvas.Handle, PChar( Initial ), -1, TextRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE );
end;

{ TSwitchProjectForm }

constructor TSwitchProjectForm.Create( AOwner: TComponent );
begin
  inherited CreateNew( AOwner );
  BorderStyle       := bsNone;
  DoubleBuffered    := True;
  FTimer            := TTimer.Create( Self );
  FTimer.Enabled    := False;
  FTimer.Interval   := cPollInterval;
  FTimer.OnTimer    := TimerTick;
end;

destructor TSwitchProjectForm.Destroy;
begin
  ClearGraphics;
  inherited;
end;

procedure TSwitchProjectForm.CreateParams( var Params: TCreateParams );
begin
  inherited;
  Params.Style      := WS_POPUP or WS_BORDER;
  Params.ExStyle    := WS_EX_TOOLWINDOW;
  Params.WindowClass.Style := Params.WindowClass.Style or CS_DROPSHADOW;
end;

procedure TSwitchProjectForm.ClearGraphics;
begin
  for var Graphic in FGraphics do
    Graphic.Free;
  FGraphics         := nil;
end;

procedure TSwitchProjectForm.Popup( const AProjects: TArray<TProjectEntry>; const AActiveIndex: Integer;
  const AForward: Boolean; const ASettings: TActivateProjectSettings; const AHeldAtOpen: TShiftState;
  const AStyle: TCustomStyleServices; const AOnChosen: TProjectChosenEvent );
begin
  if FOpen then
  begin
    if AForward then
      FSelection.Next
    else
      FSelection.Prior;
    Invalidate;
    Exit;
  end;
  if Length( AProjects ) = 0 then
    Exit;
  if ASettings = nil then
    raise EArgumentNilException.Create( 'Switch Project popup: no settings to open with' );
  FProjects         := AProjects;
  FSelection        := TSwitchSelection.Start( Length( AProjects ), AActiveIndex, AForward );
  FIconSize         := ASettings.IconSize;
  FColumns          := Min( Length( AProjects ), ASettings.ButtonsPerRow );
  FNextShortCut     := ASettings.BindableShortCut( apcSwitchNext );
  FPriorShortCut    := ASettings.BindableShortCut( apcSwitchPrior );
  FHeldAtOpen       := AHeldAtOpen;
  FOnChosen         := AOnChosen;
  FStyle            := AStyle;
  if FStyle = nil then
    FStyle          := StyleServices;
  // Laid out first: it may make the pictures smaller to fit the monitor, and they are loaded at that size
  LayOut;
  ClearGraphics;
  SetLength( FGraphics, Length( AProjects ) );
  for var I := 0 to High( AProjects ) do
    FGraphics[ I ]  := LoadProjectGraphic( AProjects[ I ].Picture, FIconSize );
  Color             := FStyle.GetSystemColor( clBtnFace );
  FCursorAtOpen     := Mouse.CursorPos;
  FOpen             := True;
  Show;
  Winapi.Windows.SetFocus( Handle );
  FTimer.Enabled    := FHeldAtOpen <> [ ];
end;

procedure TSwitchProjectForm.LayOut;
begin
  // Centred over the IDE's main window, kept on its monitor
  var Area          : TRect;
  if Application.MainForm <> nil then
    Area            := Screen.MonitorFromRect( Application.MainForm.BoundsRect ).WorkareaRect
  else
    Area            := Screen.WorkAreaRect;
  // The arithmetic is TSwitchLayout's, where the tests reach it; the frame's own width and height, beyond the client
  // area, are measured before the client area is sized
  FLayout           := TSwitchLayout.Compute( Area, Width - ClientWidth, Height - ClientHeight, Length( FProjects ),
    FColumns, FIconSize );
  FIconSize         := FLayout.IconSize;
  FColumns          := FLayout.Columns;
  ClientWidth       := FLayout.ClientWidth;
  ClientHeight      := FLayout.ClientHeight;
  var Origin        : TPoint;
  if Application.MainForm <> nil then
    Origin          := SwitchPopupOrigin( Application.MainForm.BoundsRect, Area, Width, Height )
  else
    Origin          := SwitchPopupOrigin( Area, Area, Width, Height );
  Left              := Origin.X;
  Top               := Origin.Y;
end;

procedure TSwitchProjectForm.Choose;
begin
  if not FOpen then
    Exit;
  var Index         := FSelection.Index;
  var OnChosen      := FOnChosen;
  Finish;
  if ( Index >= 0 ) and Assigned( OnChosen ) then
    OnChosen( Index );
end;

procedure TSwitchProjectForm.Finish;
begin
  if not FOpen then
    Exit;
  FOpen             := False;
  FTimer.Enabled    := False;
  FOnChosen         := nil;
  Hide;
  ClearGraphics;
end;

procedure TSwitchProjectForm.Cancel;
begin
  Finish;
end;

procedure TSwitchProjectForm.TimerTick( Sender: TObject );
begin
  var Held          : TShiftState := [ ];
  if GetAsyncKeyState( VK_SHIFT ) < 0 then
    Include( Held, ssShift );
  if GetAsyncKeyState( VK_CONTROL ) < 0 then
    Include( Held, ssCtrl );
  if GetAsyncKeyState( VK_MENU ) < 0 then
    Include( Held, ssAlt );
  if ReleaseChooses( FHeldAtOpen, Held ) then
    Choose;
end;

procedure TSwitchProjectForm.WMActivate( var Message: TWMActivate );
begin
  inherited;
  if ( Message.Active = WA_INACTIVE ) and FOpen then
    Finish;
end;

procedure TSwitchProjectForm.CMWantSpecialKey( var Message: TCMWantSpecialKey );
begin
  if FOpen and ( Message.CharCode in [ VK_TAB, VK_LEFT, VK_RIGHT, VK_UP, VK_DOWN ] ) then
    Message.Result  := 1
  else
    inherited;
end;

procedure TSwitchProjectForm.KeyDown( var Key: Word; Shift: TShiftState );
begin
  inherited;
  if not FOpen or ( Key = 0 ) then
    Exit;
  // Which key does what is SwitchKeyAction's, where the tests reach it
  case SwitchKeyAction( Key, Shift, FNextShortCut, FPriorShortCut ) of
    skaNone:
      Exit;
    skaCancel:
      begin
        Key         := 0;
        Finish;
        Exit;
      end;
    skaChoose:
      begin
        Key         := 0;
        Choose;
        Exit;
      end;
    skaNext:
      FSelection.Next;
    skaPrior:
      FSelection.Prior;
  else
    raise EArgumentOutOfRangeException.Create( 'Unknown Switch Project key action' );
  end;
  Key               := 0;
  Invalidate;
end;

procedure TSwitchProjectForm.KeyUp( var Key: Word; Shift: TShiftState );
begin
  inherited;
  if FOpen and ( Key in [ VK_SHIFT, VK_CONTROL, VK_MENU ] ) then
    TimerTick( nil );
end;

procedure TSwitchProjectForm.MouseMove( Shift: TShiftState; X, Y: Integer );
begin
  inherited;
  if not FOpen or ( Mouse.CursorPos = FCursorAtOpen ) then
    Exit;
  var Index         := FLayout.TileAt( Point( X, Y ), Length( FProjects ) );
  if ( Index >= 0 ) and ( Index <> FSelection.Index ) then
  begin
    FSelection.Index := Index;
    Invalidate;
  end;
end;

procedure TSwitchProjectForm.MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer );
begin
  inherited;
  if not FOpen or ( Button <> mbLeft ) then
    Exit;
  var Index         := FLayout.TileAt( Point( X, Y ), Length( FProjects ) );
  if Index >= 0 then
  begin
    FSelection.Index := Index;
    Choose;
  end
  else
    Finish;
end;

procedure TSwitchProjectForm.Paint;
begin
  if not FOpen or ( FSelection.Index < 0 ) then
    Exit;
  var TextColor     := FStyle.GetSystemColor( clBtnText );
  var GreyColor     := FStyle.GetSystemColor( clGrayText );
  var HighlightColor := FStyle.GetSystemColor( clHighlight );
  var HighlightTextColor := FStyle.GetSystemColor( clHighlightText );
  Canvas.Brush.Color := Color;
  Canvas.FillRect( ClientRect );
  // The selected project's name, then its folder
  var Selected      := FProjects[ FSelection.Index ];
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign( Font );
  Canvas.Font.Style := [ TFontStyle.fsBold ];
  Canvas.Font.Size  := 13;
  Canvas.Font.Color := TextColor;
  var TextRect      := Rect( cSwitchMargin, 6, ClientWidth - cSwitchMargin, 32 );
  DrawText( Canvas.Handle, PChar( Selected.Name ), -1, TextRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
    DT_END_ELLIPSIS or DT_NOPREFIX );
  Canvas.Font.Assign( Font );
  Canvas.Font.Color := GreyColor;
  TextRect          := Rect( cSwitchMargin, 32, ClientWidth - cSwitchMargin, cSwitchHeaderHeight - 6 );
  var Folder        := ExtractFileDir( Selected.FileName );
  DrawText( Canvas.Handle, PChar( Folder ), -1, TextRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_PATH_ELLIPSIS
    or DT_NOPREFIX );
  for var I := 0 to High( FProjects ) do
  begin
    var Tile        := FLayout.TileRect( I );
    var NameColor   := TextColor;
    if I = FSelection.Index then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := HighlightColor;
      Canvas.FillRect( Tile );
      NameColor     := HighlightTextColor;
    end;
    var PictureRect := Rect( Tile.Left + cSwitchTilePad, Tile.Top + cSwitchTilePad, Tile.Left + cSwitchTilePad +
      FIconSize, Tile.Top + cSwitchTilePad + FIconSize );
    if FGraphics[ I ] <> nil then
      DrawFitted( Canvas, PictureRect, FGraphics[ I ] )
    else
      // Fixed colours, as the Activate list uses: the style's shadow and highlight were too close to read in the
      // IDE's light theme ( Plus Pack's live test, 2026-12-12 ); white on mid grey reads on light and dark alike
      DrawInitial( Canvas, PictureRect, FProjects[ I ].Name, clGray, clWhite );
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Assign( Font );
    Canvas.Font.Color := NameColor;
    TextRect        := Rect( Tile.Left + 2, PictureRect.Bottom + 2, Tile.Right - 2, Tile.Bottom - 2 );
    DrawText( Canvas.Handle, PChar( FProjects[ I ].Name ), -1, TextRect, DT_CENTER or DT_VCENTER or DT_SINGLELINE or
      DT_END_ELLIPSIS or DT_NOPREFIX );
  end;
end;

{ The Activate Project dialog }

type
  /// <summary>The Activate Project dialog's form.</summary>
  TActivateProjectForm = class( TGuideForm )
  private
    /// <summary>The projects, one item each.</summary>
    FList: TListBox;
    /// <summary>The projects shown.</summary>
    FProjects: TArray<TProjectEntry>;
    /// <summary>Each project's picture, or nil; owned.</summary>
    FGraphics: TArray<TGraphic>;
    /// <summary>Chooses the project double-clicked.</summary>
    /// <param name="Sender">The list.</param>
    procedure ListDblClick( Sender: TObject );
    /// <summary>Draws a project: its picture, name, personality and path.</summary>
    /// <param name="Control">The list.</param>
    /// <param name="Index">The project's index.</param>
    /// <param name="Rect">The item's rectangle.</param>
    /// <param name="State">The item's state.</param>
    procedure ListDrawItem( Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState );
  public
    /// <summary>Makes the dialog for a group's projects.</summary>
    /// <param name="AOwner">The owner: the IDE's main window.</param>
    /// <param name="AGroupName">The group's name.</param>
    /// <param name="AProjects">The projects.</param>
    /// <param name="AActiveIndex">The active project's index, selected at the start; -1 for none.</param>
    constructor CreateFor( const AOwner: TComponent; const AGroupName: string; const AProjects: TArray<TProjectEntry>;
      const AActiveIndex: Integer );
    /// <summary>Frees the pictures.</summary>
    destructor Destroy; override;
  end;

/// <summary>Adds a dialog button anchored bottom right.</summary>
/// <param name="AForm">The dialog.</param>
/// <param name="ACaption">The button's caption.</param>
/// <param name="AModalResult">The result it closes the dialog with.</param>
/// <returns>The button, owned and parented by the dialog.</returns>
function AddButton( const AForm: TForm; const ACaption: string; const AModalResult: TModalResult ): TBitBtn;
begin
  Result            := TBitBtn.Create( AForm );
  Result.Parent     := AForm;
  Result.Caption    := ACaption;
  Result.ModalResult := AModalResult;
  Result.Width      := 80;
  Result.Height     := 25;
  Result.Anchors    := [ akRight, akBottom ];
end;

constructor TActivateProjectForm.CreateFor( const AOwner: TComponent; const AGroupName: string;
  const AProjects: TArray<TProjectEntry>; const AActiveIndex: Integer );
begin
  inherited CreateNew( AOwner );
  FProjects         := AProjects;
  Caption           := 'Activate Project';
  BorderStyle       := bsSizeable;
  BorderIcons       := [ biSystemMenu ];
  Position          := poOwnerFormCenter;
  ClientWidth       := 480;
  ClientHeight      := 380;
  Constraints.MinWidth := 320;
  Constraints.MinHeight := 240;
  var GroupLabel    := TLabel.Create( Self );
  GroupLabel.Parent := Self;
  GroupLabel.Left   := 12;
  GroupLabel.Top    := 10;
  GroupLabel.ShowAccelChar := False;
  GroupLabel.Caption := Format( 'Project group: %s', [ AGroupName ] );
  FList             := TListBox.Create( Self );
  FList.Parent      := Self;
  FList.SetBounds( 12, 32, 456, 300 );
  FList.Anchors     := [ akLeft, akTop, akRight, akBottom ];
  FList.Style       := lbOwnerDrawFixed;
  FList.ItemHeight  := cListIconSize + 12;
  FList.OnDrawItem  := ListDrawItem;
  FList.OnDblClick  := ListDblClick;
  SetLength( FGraphics, Length( AProjects ) );
  for var I := 0 to High( AProjects ) do
  begin
    FList.Items.Add( AProjects[ I ].Name );
    FGraphics[ I ]  := LoadProjectGraphic( AProjects[ I ].Picture, cListIconSize );
  end;
  if ( AActiveIndex >= 0 ) and ( AActiveIndex < FList.Count ) then
    FList.ItemIndex := AActiveIndex
  else if FList.Count > 0 then
    FList.ItemIndex := 0;
  var CountLabel    := TLabel.Create( Self );
  CountLabel.Parent := Self;
  CountLabel.Left   := 12;
  CountLabel.Top    := 348;
  CountLabel.Anchors := [ akLeft, akBottom ];
  CountLabel.Caption := Format( '%d projects in the group', [ Length( AProjects ) ] );
  var OkButton      := AddButton( Self, 'OK', mrOk );
  OkButton.SetBounds( 302, 344, 80, 25 );
  OkButton.Default  := True;
  var CancelButton  := AddButton( Self, 'Cancel', mrCancel );
  CancelButton.SetBounds( 388, 344, 80, 25 );
  CancelButton.Cancel := True;
  ActiveControl     := FList;
end;

destructor TActivateProjectForm.Destroy;
begin
  for var Graphic in FGraphics do
    Graphic.Free;
  inherited;
end;

procedure TActivateProjectForm.ListDblClick( Sender: TObject );
begin
  if FList.ItemIndex >= 0 then
    ModalResult     := mrOk;
end;

procedure TActivateProjectForm.ListDrawItem( Control: TWinControl; Index: Integer; Rect: TRect;
  State: TOwnerDrawState );
begin
  var Canvas        := FList.Canvas;
  // VCL has set the brush and font colours for the item's state
  Canvas.Brush.Style := bsSolid;
  Canvas.FillRect( Rect );
  var TextColor     := Canvas.Font.Color;
  var Entry         := FProjects[ Index ];
  var PictureRect   := System.Types.Rect( Rect.Left + 6, Rect.Top + 6, Rect.Left + 6 + cListIconSize, Rect.Top + 6 +
    cListIconSize );
  if FGraphics[ Index ] <> nil then
    DrawFitted( Canvas, PictureRect, FGraphics[ Index ] )
  else
    DrawInitial( Canvas, PictureRect, Entry.Name, clGray, clWhite );
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign( FList.Font );
  Canvas.Font.Color := TextColor;
  var TextRect      := System.Types.Rect( PictureRect.Right + 8, Rect.Top + 4, Rect.Right - 6, Rect.Top + 22 );
  DrawText( Canvas.Handle, PChar( PersonalityCaption( Entry.Personality ) ), -1, TextRect, DT_RIGHT or DT_SINGLELINE or
    DT_NOPREFIX );
  Canvas.Font.Style := [ TFontStyle.fsBold ];
  TextRect.Right    := TextRect.Right - 80;
  DrawText( Canvas.Handle, PChar( Entry.Name ), -1, TextRect, DT_LEFT or DT_SINGLELINE or DT_END_ELLIPSIS or
    DT_NOPREFIX );
  Canvas.Font.Style := [ ];
  TextRect          := System.Types.Rect( PictureRect.Right + 8, Rect.Top + 22, Rect.Right - 6, Rect.Bottom - 2 );
  DrawText( Canvas.Handle, PChar( Entry.FileName ), -1, TextRect, DT_LEFT or DT_SINGLELINE or DT_PATH_ELLIPSIS or
    DT_NOPREFIX );
end;

function ExecuteActivateProject( const AGroupName: string; const AProjects: TArray<TProjectEntry>;
  const AActiveIndex: Integer; const AThemer: TFormThemer; out AChosen: Integer ): Boolean;
begin
  AChosen           := -1;
  // Owned by the IDE's main window, never by whatever form is active ( the Switch Project popup hides on losing focus )
  var Form          := TActivateProjectForm.CreateFor( Application.MainForm, AGroupName, AProjects, AActiveIndex );
  try
    if Assigned( AThemer ) then
      AThemer( Form );
    Result          := ( Form.ShowModal = mrOk ) and ( Form.FList.ItemIndex >= 0 );
    if Result then
      AChosen       := Form.FList.ItemIndex;
  finally
    Form.Free;
  end;
end;

function HeldModifiers( const AShortCut: TShortCut ): TShiftState;
begin
  Result            := [ ];
  var Wanted        := ShortCutModifiers( AShortCut );
  if ( ssShift in Wanted ) and ( GetKeyState( VK_SHIFT ) < 0 ) then
    Include( Result, ssShift );
  if ( ssCtrl in Wanted ) and ( GetKeyState( VK_CONTROL ) < 0 ) then
    Include( Result, ssCtrl );
  if ( ssAlt in Wanted ) and ( GetKeyState( VK_MENU ) < 0 ) then
    Include( Result, ssAlt );
end;

function MakePreview( const ABitmap: TBitmap ): TPngImage;
begin
  if ABitmap.Empty or ( ABitmap.Width < 1 ) or ( ABitmap.Height < 1 ) then
    raise EInvalidGraphic.Create( 'The picture is empty' );
  var Size          := PreviewSize( ABitmap.Width, ABitmap.Height );
  var Scaled        := TBitmap.Create;
  try
    Scaled.PixelFormat := pf24bit;
    Scaled.SetSize( Size.cx, Size.cy );
    // HALFTONE averages the pixels it drops, where the default keeps every twentieth of a wide screenshot; Windows
    // asks for the brush origin to be set after it
    SetStretchBltMode( Scaled.Canvas.Handle, HALFTONE );
    SetBrushOrgEx( Scaled.Canvas.Handle, 0, 0, nil );
    if not StretchBlt( Scaled.Canvas.Handle, 0, 0, Size.cx, Size.cy, ABitmap.Canvas.Handle, 0, 0, ABitmap.Width,
      ABitmap.Height, SRCCOPY ) then
      raise EOutOfResources.Create( 'Windows could not scale the picture' );
    Result          := TPngImage.Create;
    try
      Result.Assign( Scaled );
    except
      Result.Free;
      raise;
    end;
  finally
    Scaled.Free;
  end;
end;

type
  /// <summary>The question whether to use the clipboard's picture.</summary>
  TConfirmPreviewForm = class( TGuideForm );

function ExecuteConfirmPreview( const AGraphic: TGraphic; const AProjectName, ATargetFile: string;
  const AThemer: TFormThemer ): Boolean;
begin
  var Form          := TConfirmPreviewForm.CreateNew( Application.MainForm );
  try
    Form.Caption    := 'Create Preview from Clipboard';
    Form.BorderStyle := bsSizeable;
    Form.BorderIcons := [ biSystemMenu ];
    Form.Position   := poOwnerFormCenter;
    Form.ClientWidth := 480;
    Form.ClientHeight := 420;
    var Question    := TLabel.Create( Form );
    Question.Parent := Form;
    Question.ShowAccelChar := False;
    Question.WordWrap := True;
    Question.AutoSize := True;
    Question.SetBounds( 12, 10, 456, 45 );
    Question.Anchors := [ akLeft, akTop, akRight ];
    var Replaces    := '';
    if TFile.Exists( ATargetFile ) then
      Replaces      := '  The picture already there is replaced.';
    Question.Caption := Format( 'Use this picture as the Switch Project picture of %s?  It is saved as %s, and every ' +
      'project in that folder shows it.%s',
      [ AProjectName, ATargetFile, Replaces ] );
    var Image       := TImage.Create( Form );
    Image.Parent    := Form;
    Image.SetBounds( 12, 60, 456, 310 );
    Image.Anchors   := [ akLeft, akTop, akRight, akBottom ];
    Image.Center    := True;
    Image.Proportional := True;
    Image.Stretch   := True;
    Image.Picture.Assign( AGraphic );
    var YesButton   := AddButton( Form, 'Yes', mrYes );
    YesButton.SetBounds( 302, 384, 80, 25 );
    YesButton.Default := True;
    var NoButton    := AddButton( Form, 'No', mrNo );
    NoButton.SetBounds( 388, 384, 80, 25 );
    NoButton.Cancel := True;
    if Assigned( AThemer ) then
      AThemer( Form );
    // Below the question, however many lines the file's name and the IDE's font make of it
    var Top         := Question.BoundsRect.Bottom + 8;
    Image.SetBounds( Image.Left, Top, Image.Width, YesButton.Top - 14 - Top );
    Result          := Form.ShowModal = mrYes;
  finally
    Form.Free;
  end;
end;

end.
