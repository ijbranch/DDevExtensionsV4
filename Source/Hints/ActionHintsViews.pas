{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Hints ( HelpTipsIDE ), by Jeremy North ( JED   *}
{* Software ).  Written anew here in 4.14.6 from the draft in Plus Pack       *}
{* ( PP.ActionHints ), a later project; no code of XE Plus Pack's is used.    *}
{*                                                                            *}
{******************************************************************************}

unit ActionHintsViews;

/// <summary>The VCL side of Action Hints, free of the IDE: which hints become action hints, the change made to such
/// a hint, and the hint window that draws it.</summary>
/// <remarks>The application keeps the hint window it last created and frees it when a hint asks for another class.
/// While the feature is on, that window can be a <see cref="TActionHintWindow"/>, whose code is in this DLL: before
/// the DLL can go, <see cref="ReleaseActionHintWindow"/> makes the application free it and create a standard one.
/// </remarks>

interface

uses
  System.Types, System.UITypes, Vcl.Controls, Vcl.ActnList, ActionHintsCore;

type
  /// <summary>A hint window that draws a <see cref="TActionHintText"/>: bold title, shortcut at the right, the
  /// description word-wrapped below, the disabled note in italics.  Its background and text colour follow the active
  /// style as the VCL's own hint window does.  Given no data, or data that does not match the hint string, it shows
  /// the hint string as a plain title.</summary>
  TActionHintWindow = class( THintWindow )
  private
    /// <summary>The text being shown.</summary>
    FText: TActionHintText;
    /// <summary>Where the title is drawn, in client coordinates.</summary>
    FTitleRect: TRect;
    /// <summary>Where the shortcut is drawn; empty when there is none.</summary>
    FShortCutRect: TRect;
    /// <summary>Where the description is drawn; empty when there is none.</summary>
    FDescriptionRect: TRect;
    /// <summary>Where the disabled note is drawn; empty when the command is available.</summary>
    FDisabledRect: TRect;
    /// <summary>The DPI the hint is laid out and drawn at: the active form's when the size was worked out, so the font
    /// and the spacing always agree.</summary>
    FPPI: Integer;
    /// <summary>Takes the text to show from a hint's data, or from the hint string when the data is not the store
    /// <see cref="ApplyActionHint"/> last filled, or belongs to another hint.</summary>
    /// <param name="AHint">The hint string.</param>
    /// <param name="AData">The hint's data: a <see cref="PActionHintText"/>, or nil.</param>
    procedure LoadText( const AHint: string; const AData: TCustomData );
    /// <summary>Sets the canvas font to the hint font at <see cref="FPPI"/>, in the given style.</summary>
    /// <param name="AStyle">The font style ( bold for the title, italic for the note ).</param>
    procedure SelectFont( const AStyle: TFontStyles );
    /// <summary>Lays the parts out and stores where each goes.</summary>
    /// <param name="AMaxWidth">The widest the hint window may be, in pixels, its border included.</param>
    /// <returns>The client size the parts need; never wider than <paramref name="AMaxWidth"/> allows ( a longer title
    /// ends in an ellipsis ).</returns>
    function Layout( const AMaxWidth: Integer ): TSize;
    /// <summary>Scales a length given at 96 DPI to <see cref="FPPI"/>.</summary>
    /// <param name="AValue">The length at 96 DPI.</param>
    /// <returns>The scaled length.</returns>
    function Scaled( const AValue: Integer ): Integer;
  protected
    /// <summary>Draws the styled background, then each part in its place.</summary>
    procedure Paint; override;
  public
    /// <summary>Works out the hint's size for its text.</summary>
    /// <param name="MaxWidth">The widest the VCL allows ( the monitor's width ).</param>
    /// <param name="AHint">The hint string.</param>
    /// <param name="AData">The hint's data, a <see cref="PActionHintText"/>.</param>
    /// <returns>The hint window's rectangle at the origin, its border included.  Its width is at most <c>MaxWidth</c>,
    /// and at most 360 pixels at 96 DPI apart from a title line that is wider on its own.</returns>
    function CalcHintRect( MaxWidth: Integer; const AHint: string; AData: TCustomData ): TRect; override;
    /// <summary>Shows the hint: keeps a copy of its text, so the caller's data may change afterwards.</summary>
    /// <param name="Rect">Where to show it, in screen coordinates.</param>
    /// <param name="AHint">The hint string.</param>
    /// <param name="AData">The hint's data, a <see cref="PActionHintText"/>.</param>
    procedure ActivateHintData( Rect: TRect; const AHint: string; AData: TCustomData ); override;
    /// <summary>The text being shown.</summary>
    property Text: TActionHintText read FText;
  end;

/// <summary>The action a hint about to be shown is for, when the feature should change that hint.</summary>
/// <param name="AHintInfo">The hint information from <c>OnShowHint</c>.</param>
/// <returns>The <c>TCustomAction</c> the hint's control is bound to; nil when there is none, when the control's own
/// <c>Hint</c> is not the action's ( it was set on the control ), or when the hint is already someone else's ( it
/// carries data, or asks for a hint window class other than the application's ).</returns>
function HintAction( const AHintInfo: THintInfo ): TCustomAction;

/// <summary>Turns the hint about to be shown into an action hint: the text built from the action goes into
/// <paramref name="AStore"/>, <c>HintData</c> points at it, the window class becomes <see cref="TActionHintWindow"/>,
/// and the hint string becomes the plain form.</summary>
/// <param name="AAction">The action the hint's control is bound to.</param>
/// <param name="AStore">Holds the text while the hint is shown; must outlive the call ( the caller's field ).  The
/// hint window trusts only the store this routine filled last.</param>
/// <param name="AHintStr">The hint string from <c>OnShowHint</c>.</param>
/// <param name="AHintInfo">The hint information from <c>OnShowHint</c>.</param>
/// <returns>True when the hint was changed; False, with nothing changed, when the action has neither caption nor
/// hint.</returns>
/// <exception cref="System.SysUtils.EArgumentNilException"><paramref name="AAction"/> is nil.</exception>
function ApplyActionHint( const AAction: TCustomAction; var AStore: TActionHintText; var AHintStr: string;
  var AHintInfo: THintInfo ): Boolean;

/// <summary>Makes the application let go of its hint window, which may be a <see cref="TActionHintWindow"/>: the hint
/// on screen goes, the window is freed, and a window of the application's standard class takes its place.  Called
/// when the feature is switched off or freed, before the DLL that holds the window's code can be unloaded.</summary>
/// <remarks>Done by switching <c>Application.ShowHint</c> off and on again, the one public way to free the window;
/// nothing is done while hints are off, since the application then holds no window.</remarks>
procedure ReleaseActionHintWindow;

implementation

uses
  System.SysUtils, System.Math, Winapi.Windows, Vcl.Graphics, Vcl.Forms, Vcl.Themes, Vcl.GraphUtil, Vcl.Menus;

const
  /// <summary>The space around the parts, at 96 DPI.</summary>
  cPadding          = 6;
  /// <summary>The gap between the title and the shortcut, at 96 DPI.</summary>
  cShortCutGap      = 24;
  /// <summary>The gap between lines of different parts, at 96 DPI.</summary>
  cPartGap          = 4;
  /// <summary>The widest a hint grows for its description, at 96 DPI.</summary>
  cMaxTextWidth     = 360;
  /// <summary>The hint window's border on each side, in pixels ( <c>WS_BORDER</c>, the same at any DPI ).</summary>
  cBorder           = 1;

var
  /// <summary>The store <see cref="ApplyActionHint"/> filled last: the only hint data the window trusts, so data
  /// another handler set for a hint of its own is never read as ours.</summary>
  GIssuedData       : Pointer;

function HintAction( const AHintInfo: Vcl.Controls.THintInfo ): TCustomAction;
begin

  Result            := nil;
  if ( AHintInfo.HintControl = nil ) or ( AHintInfo.HintData <> nil ) then
    Exit;
  // A control that asked for a window of its own ( CM_HINTSHOW ) keeps it
  if AHintInfo.HintWindowClass <> Vcl.Forms.HintWindowClass then
    Exit;
  var oAction       := AHintInfo.HintControl.Action;
  if oAction is not TCustomAction then
    Exit;
  // A hint set on the control itself, in place of the action's, is the control's to show
  if AHintInfo.HintControl.Hint <> TCustomAction( oAction ).Hint then
    Exit;
  Result            := TCustomAction( oAction );

end;

function ApplyActionHint( const AAction: TCustomAction; var AStore: TActionHintText; var AHintStr: string;
  var AHintInfo: Vcl.Controls.THintInfo ): Boolean;
begin

  if AAction = nil then
    raise EArgumentNilException.Create( 'ApplyActionHint: no action' );
  var sShortCut     := '';
  if AAction.ShortCut <> 0 then
    sShortCut       := ShortCutToText( AAction.ShortCut );
  var rText         := BuildActionHint( AAction.Caption, AAction.Hint, sShortCut, AAction.Enabled );
  Result            := rText.Title <> '';
  if not Result then
    Exit;
  AStore            := rText;
  GIssuedData       := @AStore;
  AHintStr          := PlainActionHint( AStore );
  AHintInfo.HintStr := AHintStr;
  AHintInfo.HintData := @AStore;
  AHintInfo.HintWindowClass := TActionHintWindow;

end;

procedure ReleaseActionHintWindow;
begin

  if not Application.ShowHint then
    Exit;
  Application.CancelHint;
  // Off frees the window ( ours or not ); on creates one of the standard class, from code that stays loaded
  Application.ShowHint := False;
  Application.ShowHint := True;

end;

{ TActionHintWindow }

function TActionHintWindow.Scaled( const AValue: Integer ): Integer;
begin

  Result            := MulDiv( AValue, FPPI, 96 );

end;

procedure TActionHintWindow.LoadText( const AHint: string; const AData: TCustomData );
begin

  // The data is read only when it is the store our handler filled ( never another handler's data, which may be any
  // type ), and used only when it is the text of this very hint: a handler after ours may have changed the string
  if ( AData <> nil ) and ( AData = GIssuedData ) and ( PlainActionHint( PActionHintText( AData )^ ) = AHint ) then
    FText           := PActionHintText( AData )^
  else
  begin
    FText           := Default( TActionHintText );
    FText.Title     := AHint;
  end;

end;

procedure TActionHintWindow.SelectFont( const AStyle: TFontStyles );
begin

  Canvas.Font       := Screen.HintFont;
  Canvas.Font.ChangeScale( FPPI, Screen.PixelsPerInch, True );
  Canvas.Font.Style := AStyle;

end;

function TActionHintWindow.Layout( const AMaxWidth: Integer ): TSize;
const
  cFlags            = DT_LEFT or DT_NOPREFIX or DT_WORDBREAK or DT_CALCRECT;
begin

  var iPad          := Scaled( cPadding );
  var iGap          := Scaled( cPartGap );
  // The widest the parts may be: the window's width less its border and the padding
  var iMaxContent   := Max( AMaxWidth - 2 * cBorder - 2 * iPad, 1 );

  SelectFont( [ fsBold ] );
  var rTitleSize    := Canvas.TextExtent( FText.Title );
  SelectFont( [] );
  var rShortCutSize := TSize.Create( 0, 0 );
  if FText.ShortCut <> '' then
    rShortCutSize   := Canvas.TextExtent( FText.ShortCut );
  var iShortCutPart := 0;
  if rShortCutSize.cx > 0 then
    iShortCutPart   := Scaled( cShortCutGap ) + rShortCutSize.cx;
  var iTitleLineWidth := Min( rTitleSize.cx + iShortCutPart, iMaxContent );

  // The description wraps at the cap, or at the title line when that is wider, never past the most there is room for
  var iWrapWidth    := Min( Max( Scaled( cMaxTextWidth ), iTitleLineWidth ), iMaxContent );
  var rDescription  := TRect.Empty;
  if FText.Description <> '' then
  begin
    rDescription    := Rect( 0, 0, iWrapWidth, 0 );
    DrawText( Canvas.Handle, PChar( FText.Description ), -1, rDescription, cFlags );
  end;
  var rDisabledSize := TSize.Create( 0, 0 );
  if FText.Disabled then
  begin
    SelectFont( [ fsItalic ] );
    rDisabledSize   := Canvas.TextExtent( cDisabledNote );
  end;

  var iWidth        := Min( Max( Max( iTitleLineWidth, rDescription.Width ), rDisabledSize.cx ), iMaxContent );
  var iTitleHeight  := Max( rTitleSize.cy, rShortCutSize.cy );

  // A title too wide for the room left beside the shortcut ends in an ellipsis ( Paint )
  FTitleRect        := Rect( iPad, iPad, iPad + Max( Min( rTitleSize.cx, iWidth - iShortCutPart ), 0 ),
    iPad + iTitleHeight );
  FShortCutRect     := TRect.Empty;
  if rShortCutSize.cx > 0 then
    FShortCutRect   := Rect( iPad + iWidth - rShortCutSize.cx, iPad, iPad + iWidth, iPad + iTitleHeight );
  var iBottom       := FTitleRect.Bottom;
  FDescriptionRect  := TRect.Empty;
  if FText.Description <> '' then
  begin
    FDescriptionRect := Rect( iPad, iBottom + iGap, iPad + iWidth, iBottom + iGap + rDescription.Height );
    iBottom         := FDescriptionRect.Bottom;
  end;
  FDisabledRect     := TRect.Empty;
  if FText.Disabled then
  begin
    FDisabledRect   := Rect( iPad, iBottom + iGap, iPad + iWidth, iBottom + iGap + rDisabledSize.cy );
    iBottom         := FDisabledRect.Bottom;
  end;
  Result            := TSize.Create( iWidth + 2 * iPad, iBottom + iPad );

end;

function TActionHintWindow.CalcHintRect( MaxWidth: Integer; const AHint: string; AData: TCustomData ): TRect;
begin

  // One DPI for the whole hint, taken now: the active form may change before it is painted
  FPPI              := Screen.PixelsPerInch;
  if Screen.ActiveCustomForm <> nil then
    FPPI            := Screen.ActiveCustomForm.CurrentPPI;
  LoadText( AHint, AData );
  var rSize         := Layout( MaxWidth );
  // The size is the window's: the client area plus the border on each side
  Result            := Rect( 0, 0, rSize.cx + 2 * cBorder, rSize.cy + 2 * cBorder );

end;

procedure TActionHintWindow.ActivateHintData( Rect: TRect; const AHint: string; AData: TCustomData );
begin

  if FPPI = 0 then
    FPPI            := Screen.PixelsPerInch;
  LoadText( AHint, AData );
  Layout( Rect.Width );
  inherited ActivateHintData( Rect, AHint, AData );

end;

procedure TActionHintWindow.Paint;
begin

  // The background as the VCL's own hint window draws it, so the hint matches the IDE's style
  var rRect         := ClientRect;
  var oStyle        := StyleServices( Screen.ActiveForm );
  var eTextColor    := Screen.HintFont.Color;
  if oStyle.Enabled then
  begin
    var rClip       := rRect;
    InflateRect( rRect, 4, 4 );
    if oStyle.IsSystemStyle then
      oStyle.DrawElement( Canvas.Handle, oStyle.GetElementDetails( tttStandardNormal ), rRect, rClip )
    else
    begin
      var rDetails  := oStyle.GetElementDetails( thHintNormal );
      var eColor    : TColor;
      var eStart    := clInfoBk;
      var eEnd      := clInfoBk;
      if oStyle.GetElementColor( rDetails, ecGradientColor1, eColor ) and ( eColor <> clNone ) then
        eStart      := eColor;
      if oStyle.GetElementColor( rDetails, ecGradientColor2, eColor ) and ( eColor <> clNone ) then
        eEnd        := eColor;
      if oStyle.GetElementColor( rDetails, ecTextColor, eColor ) and ( eColor <> clNone ) then
        eTextColor  := eColor;
      GradientFillCanvas( Canvas, eStart, eEnd, rRect, gdVertical );
    end;
  end
  else
  begin
    Canvas.Brush.Color := Color;
    Canvas.FillRect( rRect );
  end;

  Canvas.Brush.Style := bsClear;
  SelectFont( [ fsBold ] );
  Canvas.Font.Color := eTextColor;
  var rTarget       := FTitleRect;
  DrawText( Canvas.Handle, PChar( FText.Title ), -1, rTarget, DT_LEFT or DT_NOPREFIX or DT_SINGLELINE
    or DT_END_ELLIPSIS );
  SelectFont( [] );
  Canvas.Font.Color := eTextColor;
  if FText.ShortCut <> '' then
  begin
    rTarget         := FShortCutRect;
    DrawText( Canvas.Handle, PChar( FText.ShortCut ), -1, rTarget, DT_RIGHT or DT_NOPREFIX or DT_SINGLELINE );
  end;
  if FText.Description <> '' then
  begin
    rTarget         := FDescriptionRect;
    DrawText( Canvas.Handle, PChar( FText.Description ), -1, rTarget, DT_LEFT or DT_NOPREFIX or DT_WORDBREAK );
  end;
  if FText.Disabled then
  begin
    SelectFont( [ fsItalic ] );
    Canvas.Font.Color := eTextColor;
    rTarget         := FDisabledRect;
    DrawText( Canvas.Handle, PChar( cDisabledNote ), -1, rTarget, DT_LEFT or DT_NOPREFIX or DT_SINGLELINE );
  end;

end;

end.
