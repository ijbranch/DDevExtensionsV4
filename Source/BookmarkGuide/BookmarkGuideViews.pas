{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Bookmark Guide, by Jeremy North ( JED          *}
{* Software ).  Written anew for Plus Pack ( PP.BookmarkGuideViews, 1.11.8 ), *}
{* a later project, and moved here in 4.13.5; no code of XE Plus Pack's is    *}
{* used.                                                                      *}
{*                                                                            *}
{******************************************************************************}

unit BookmarkGuideViews;

/// <summary>The Bookmark Guide's preview: a popup beside the editor's gutter that lists bookmarks, each with the
/// routine it is in and lines of code around it, and goes to the one clicked.  Free of <c>ToolsAPI</c>: the feature
/// gives it the previews, the font and the colours.</summary>

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes, Winapi.Windows, Winapi.Messages, Vcl.Controls,
  Vcl.Forms, Vcl.Graphics, BookmarkGuideCore;

type
  /// <summary>The colours a preview is drawn in ( the IDE theme's, given by the feature ).</summary>
  TBookmarkPreviewColors = record
    /// <summary>Behind the text.</summary>
    Back: TColor;
    /// <summary>The code.</summary>
    Text: TColor;
    /// <summary>Behind each bookmark's heading.</summary>
    HeadingBack: TColor;
    /// <summary>A bookmark's heading.</summary>
    HeadingText: TColor;
    /// <summary>Behind the bookmarked line, and behind the bookmark under the mouse.</summary>
    MarkBack: TColor;
    /// <summary>The bookmarked line, and the heading under the mouse.</summary>
    MarkText: TColor;
    /// <summary>The border.</summary>
    Border: TColor;
  end;

  /// <summary>Called with the bookmark the user clicked.</summary>
  /// <param name="ABookmark">The bookmark, 0 to 9.</param>
  TBookmarkChosenEvent = reference to procedure( const ABookmark: Integer );

  /// <summary>The preview popup.  It never takes the focus ( the editor keeps it ) and is shown and hidden by its
  /// owner; a click on a bookmark's lines calls <see cref="OnChosen"/>.</summary>
  TBookmarkPreviewWindow = class( TCustomForm )
  private
    /// <summary>The bookmarks shown, in order.</summary>
    FPreviews: TArray<TBookmarkPreview>;
    /// <summary>The top of each bookmark's block, in client pixels, and one more for the bottom of the last.
    /// </summary>
    FBlockTops: TArray<Integer>;
    /// <summary>How many of <see cref="FPreviews"/> fit on screen and are shown.</summary>
    FShownCount: Integer;
    /// <summary>The block under the mouse, or -1.</summary>
    FHot: Integer;
    /// <summary>The colours.</summary>
    FColors: TBookmarkPreviewColors;
    /// <summary>The code's font.</summary>
    FCodeFont: TFont;
    /// <summary>The headings' font.</summary>
    FHeadingFont: TFont;
    /// <summary>The height of a code line, in pixels.</summary>
    FCodeLineHeight: Integer;
    /// <summary>The height of a heading, in pixels.</summary>
    FHeadingHeight: Integer;
    /// <summary>Called when a bookmark is clicked.</summary>
    FOnChosen: TBookmarkChosenEvent;
    /// <summary>The block at a client point.</summary>
    /// <param name="AY">The point's vertical position.</param>
    /// <returns>Its index in <see cref="FPreviews"/>, or -1.</returns>
    function BlockAt( const AY: Integer ): Integer;
    /// <summary>Lays the blocks out for a size limit and sizes the window.</summary>
    /// <param name="AMaxWidth">The widest the window may be.</param>
    /// <param name="AMaxHeight">The tallest it may be.</param>
    procedure Layout( const AMaxWidth, AMaxHeight: Integer );
    /// <summary>Keeps the window from taking the focus when clicked.</summary>
    /// <param name="AMessage">The message.</param>
    procedure WMMouseActivate( var AMessage: TWMMouseActivate ); message WM_MOUSEACTIVATE;
  protected
    /// <summary>A popup tool window that is never activated.</summary>
    /// <param name="AParams">The parameters to adjust.</param>
    procedure CreateParams( var AParams: TCreateParams ); override;
    /// <summary>Draws the blocks.</summary>
    procedure Paint; override;
    /// <summary>Marks the block under the mouse.</summary>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    procedure MouseMove( Shift: TShiftState; X, Y: Integer ); override;
    /// <summary>Chooses the block clicked with the left button.</summary>
    /// <param name="Button">The button.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    procedure MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer ); override;
  public
    /// <summary>Creates the window, hidden.</summary>
    /// <param name="AOwner">Its owner; nil for one freed by its creator.</param>
    constructor Create( AOwner: TComponent ); reintroduce;
    /// <summary>Frees the fonts.</summary>
    destructor Destroy; override;
    /// <summary>Shows previews at a screen point, kept on its monitor's work area.</summary>
    /// <param name="APreviews">The bookmarks, nearest first; each with fewer lines when they do not all fit
    /// ( <c>FitPreviews</c> ).</param>
    /// <param name="ACodeFont">The font for the code ( the editor's ).</param>
    /// <param name="AColors">The colours.</param>
    /// <param name="AAt">The top-left corner wanted, in screen pixels.</param>
    /// <exception cref="System.SysUtils.EArgumentException">There are no previews.</exception>
    procedure ShowPreviews( const APreviews: TArray<TBookmarkPreview>; const ACodeFont: TFont;
      const AColors: TBookmarkPreviewColors; const AAt: TPoint );
    /// <summary>Hides the window.</summary>
    procedure HidePreviews;
    /// <summary>Whether the window is on screen.</summary>
    /// <returns>True while it is shown.</returns>
    function Showing: Boolean;
    /// <summary>Called with the bookmark clicked; the owner goes to it and hides the window.</summary>
    property OnChosen: TBookmarkChosenEvent read FOnChosen write FOnChosen;
  end;

implementation

uses
  System.Math;

const
  /// <summary>Space around and between the blocks, in pixels.</summary>
  cPadding          = 6;
  /// <summary>The widest the window is made, in pixels.</summary>
  cMaxWindowWidth   = 900;
  /// <summary>The space before a heading's text, in pixels.</summary>
  cHeadingInset     = 3;

/// <summary>A bookmark's heading.</summary>
/// <param name="APreview">The bookmark's preview.</param>
/// <returns>Its number, its line and, when it is in one, its routine.</returns>
function HeadingText( const APreview: TBookmarkPreview ): string;
begin

  Result            := Format( '%d: line %d', [ APreview.Bookmark, APreview.Line ] );
  if APreview.Routine <> '' then
    Result          := Result + '  ' + APreview.Routine;

end;

{ TBookmarkPreviewWindow }

constructor TBookmarkPreviewWindow.Create( AOwner: TComponent );
begin

  inherited CreateNew( AOwner );
  BorderStyle       := bsNone;
  FormStyle         := fsStayOnTop;
  DoubleBuffered    := True;
  FCodeFont         := TFont.Create;
  FHeadingFont      := TFont.Create;
  FHot              := -1;

end;

destructor TBookmarkPreviewWindow.Destroy;
begin

  FHeadingFont.Free;
  FCodeFont.Free;
  inherited Destroy;

end;

procedure TBookmarkPreviewWindow.CreateParams( var AParams: TCreateParams );
begin

  inherited CreateParams( AParams );
  AParams.Style     := WS_POPUP;
  AParams.ExStyle   := AParams.ExStyle or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE or WS_EX_TOPMOST;
  AParams.WndParent := Application.MainFormHandle;

end;

procedure TBookmarkPreviewWindow.WMMouseActivate( var AMessage: TWMMouseActivate );
begin

  AMessage.Result   := MA_NOACTIVATE;

end;

function TBookmarkPreviewWindow.Showing: Boolean;
begin

  Result            := HandleAllocated and IsWindowVisible( Handle );

end;

procedure TBookmarkPreviewWindow.ShowPreviews( const APreviews: TArray<TBookmarkPreview>; const ACodeFont: TFont;
  const AColors: TBookmarkPreviewColors; const AAt: TPoint );
begin

  if Length( APreviews ) = 0 then
    raise EArgumentException.Create( 'A bookmark preview needs at least one bookmark' );
  FColors           := AColors;
  FCodeFont.Assign( ACodeFont );
  FHeadingFont.Assign( Screen.MenuFont );
  FHeadingFont.Style := [ fsBold ];
  FHot              := -1;
  Canvas.Font       := FCodeFont;
  FCodeLineHeight   := Canvas.TextHeight( 'Wg' ) + 1;
  Canvas.Font       := FHeadingFont;
  FHeadingHeight    := Canvas.TextHeight( 'Wg' ) + 4;
  var rWork         := Screen.MonitorFromPoint( AAt ).WorkareaRect;
  // Every bookmark is shown, with less code around each when they are many
  FPreviews         := FitPreviews( APreviews, rWork.Height - 2 * cPadding, FHeadingHeight, FCodeLineHeight, cPadding );
  Layout( Min( cMaxWindowWidth, rWork.Width ), rWork.Height );
  var iLeft         := Max( Min( AAt.X, rWork.Right - Width ), rWork.Left );
  var iTop          := Max( Min( AAt.Y, rWork.Bottom - Height ), rWork.Top );
  SetWindowPos( Handle, HWND_TOPMOST, iLeft, iTop, Width, Height, SWP_NOACTIVATE or SWP_SHOWWINDOW );
  Invalidate;

end;

procedure TBookmarkPreviewWindow.HidePreviews;
begin

  if HandleAllocated then
    ShowWindow( Handle, SW_HIDE );
  FHot              := -1;

end;

procedure TBookmarkPreviewWindow.Layout( const AMaxWidth, AMaxHeight: Integer );
begin

  var iWidth        := 0;
  SetLength( FBlockTops, Length( FPreviews ) + 1 );
  var iTop          := cPadding;
  FShownCount       := 0;
  for var iIndex    := 0 to High( FPreviews ) do
  begin
    var rPreview    := FPreviews[ iIndex ];
    var iBlockHeight := FHeadingHeight + Length( rPreview.Lines ) * FCodeLineHeight + cPadding;
    // The first block is always shown, cut if it must be; later ones only whole
    if ( iIndex > 0 ) and ( iTop + iBlockHeight + cPadding > AMaxHeight ) then
      Break;
    FBlockTops[ iIndex ] := iTop;
    Canvas.Font     := FHeadingFont;
    iWidth          := Max( iWidth, Canvas.TextWidth( HeadingText( rPreview ) ) + cHeadingInset );
    Canvas.Font     := FCodeFont;
    for var sLine in rPreview.Lines do
      iWidth        := Max( iWidth, Canvas.TextWidth( sLine ) );
    Inc( iTop, iBlockHeight );
    Inc( FShownCount );
  end;
  FBlockTops[ FShownCount ] := iTop;
  Width             := Min( AMaxWidth, iWidth + 2 * cPadding + 2 );
  Height            := Min( AMaxHeight, iTop + cPadding );

end;

function TBookmarkPreviewWindow.BlockAt( const AY: Integer ): Integer;
begin

  for var iIndex    := 0 to FShownCount - 1 do
    if ( AY >= FBlockTops[ iIndex ] ) and ( AY < FBlockTops[ iIndex + 1 ] ) then
      Exit( iIndex );
  Result            := -1;

end;

procedure TBookmarkPreviewWindow.Paint;
begin

  Canvas.Brush.Color := FColors.Back;
  Canvas.FillRect( ClientRect );
  for var iIndex    := 0 to FShownCount - 1 do
  begin
    var rPreview    := FPreviews[ iIndex ];
    var iTop        := FBlockTops[ iIndex ];
    var rHeading    := Rect( cPadding, iTop, ClientWidth - cPadding, iTop + FHeadingHeight );
    Canvas.Font     := FHeadingFont;
    if iIndex = FHot then
    begin
      Canvas.Brush.Color := FColors.MarkBack;
      Canvas.Font.Color := FColors.MarkText;
    end
    else
    begin
      Canvas.Brush.Color := FColors.HeadingBack;
      Canvas.Font.Color := FColors.HeadingText;
    end;
    Canvas.FillRect( rHeading );
    var sText       := HeadingText( rPreview );
    var rTextRect   := rHeading;
    Inc( rTextRect.Left, cHeadingInset );
    Canvas.TextRect( rTextRect, sText, [ tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix ] );
    Canvas.Font     := FCodeFont;
    var iY          := rHeading.Bottom;
    for var iLineIndex := 0 to High( rPreview.Lines ) do
    begin
      var rLineRect := Rect( cPadding, iY, ClientWidth - cPadding, iY + FCodeLineHeight );
      if rPreview.FirstLine + iLineIndex = rPreview.Line then
      begin
        Canvas.Brush.Color := FColors.MarkBack;
        Canvas.Font.Color := FColors.MarkText;
      end
      else
      begin
        Canvas.Brush.Color := FColors.Back;
        Canvas.Font.Color := FColors.Text;
      end;
      Canvas.FillRect( rLineRect );
      var sCode     := rPreview.Lines[ iLineIndex ];
      Canvas.TextRect( rLineRect, sCode, [ tfSingleLine, tfEndEllipsis, tfNoPrefix, tfExpandTabs ] );
      Inc( iY, FCodeLineHeight );
    end;
  end;
  Canvas.Brush.Color := FColors.Border;
  Canvas.FrameRect( ClientRect );

end;

procedure TBookmarkPreviewWindow.MouseMove( Shift: TShiftState; X, Y: Integer );
begin

  inherited MouseMove( Shift, X, Y );
  var iHot          := BlockAt( Y );
  if iHot <> FHot then
  begin
    FHot            := iHot;
    Invalidate;
  end;
  if FHot >= 0 then
    Cursor          := crHandPoint
  else
    Cursor          := crDefault;

end;

procedure TBookmarkPreviewWindow.MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer );
begin

  inherited MouseUp( Button, Shift, X, Y );
  if Button <> mbLeft then
    Exit;
  var iBlock        := BlockAt( Y );
  // Last: the owner hides this window in the call, so nothing may follow it here
  if ( iBlock >= 0 ) and Assigned( FOnChosen ) then
    FOnChosen( FPreviews[ iBlock ].Bookmark );

end;

end.
