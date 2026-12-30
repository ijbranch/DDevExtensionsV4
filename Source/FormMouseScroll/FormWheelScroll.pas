{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Mouse Scroll Form Designer, by Jeremy North    *}
{* ( JED Software ).  Written anew for Plus Pack ( PP.FormWheelScroll ), our  *}
{* own project, and moved here in 4.3.3; no code of XE Plus Pack's is used.   *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The rules of Form Mouse Scroll, free of the IDE so they can be tested outside it: which window a wheel message
/// over a form designer belongs to, and how far a wheel movement scrolls it.  Taken from Plus Pack's
/// <c>PP.FormWheelScroll</c>.
/// </summary>
unit FormWheelScroll;

interface

uses
  Winapi.Windows,
  Vcl.Controls, Vcl.Forms;

const
  /// <summary>
  /// The class name of the IDE window that hosts an embedded VCL form designer and owns its scroll bars: the designed
  /// form's parent.  Read live from the Delphi 13 IDE ( 2026-12-12 ); the class is IDE-private, so it is matched by
  /// name.
  /// </summary>
  cDesignerContainerClassName = 'TFormContainerForm';
  /// <summary>How far one wheel notch ( <c>WHEEL_DELTA</c>, 120 ) scrolls the designer, in pixels: XE Plus Pack's figure.</summary>
  cPixelsPerNotch   = 32;

type
  /// <summary>The direction a wheel message scrolls in.</summary>
  TWheelAxis = (
    /// <summary>Up and down.</summary>
    waVertical,
    /// <summary>Left and right.</summary>
    waHorizontal );

  /// <summary>
  /// Turns mouse wheel messages aimed at an embedded VCL form designer into scrolling of the IDE window that hosts it,
  /// which does not scroll on its own ( proved live in Delphi 13, 2026-12-12 ).  It needs no <c>ToolsAPI</c>, so it
  /// can be tested outside the IDE.
  /// </summary>
  TWheelScroller = class( TObject )
  private
    /// <summary>
    /// The container the remainders below belong to.  Compared only, never dereferenced: a container destroyed since
    /// is harmless.
    /// </summary>
    FTarget: TScrollingWinControl;
    /// <summary>
    /// Wheel movement too small to make a whole pixel yet, per axis, in units of a 120th of a pixel times
    /// <see cref="cPixelsPerNotch"/>: a high-resolution wheel or touch pad sends deltas well below a notch.
    /// </summary>
    FRemainder: array[ TWheelAxis ] of Integer;
  public
    /// <summary>Finds the designer container a control lies in.</summary>
    /// <param name="AControl">The control the wheel message was sent to, or nil.</param>
    /// <returns>
    /// The nearest parent ( or <paramref name="AControl"/> itself ) whose class is named
    /// <see cref="cDesignerContainerClassName"/> and that scrolls, or nil when there is none.
    /// </returns>
    class function FindDesignerContainer( const AControl: TControl ): TScrollingWinControl; static;
    /// <summary>Scrolls a container by a wheel movement, keeping what is too small to scroll yet for the next one.</summary>
    /// <param name="AContainer">The container to scroll; its scroll bar clamps the position to its range.</param>
    /// <param name="AAxis">The scroll bar to move.</param>
    /// <param name="AForward">
    /// The wheel movement in <c>WHEEL_DELTA</c> units, positive towards the end of the form ( down or right ).
    /// </param>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">
    /// <paramref name="AAxis"/> is a value this routine does not handle: a <see cref="TWheelAxis"/> added without it.
    /// </exception>
    procedure Scroll( const AContainer: TScrollingWinControl; const AAxis: TWheelAxis; const AForward: Integer );
    /// <summary>Handles one message taken from the main thread's queue.</summary>
    /// <param name="AMsg">
    /// The message, for a window VCL owns or a child of one.  <c>WM_MOUSEWHEEL</c> scrolls up and down, or left and
    /// right with Shift or Ctrl held; <c>WM_MOUSEHWHEEL</c> scrolls left and right.  Anything else is left alone.
    /// </param>
    /// <returns>
    /// True when the message was a wheel message for a form designer and has been acted on, so the caller should stop
    /// it reaching its window; False otherwise.
    /// </returns>
    function HandleMessage( const AMsg: TMsg ): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Messages;

{ TWheelScroller }

class function TWheelScroller.FindDesignerContainer( const AControl: TControl ): TScrollingWinControl;
begin
  var Control       := AControl;
  while Control <> nil do
  begin
    if ( Control is TScrollingWinControl ) and ( Control.ClassName = cDesignerContainerClassName ) then
      Exit( TScrollingWinControl( Control ) );
    Control         := Control.Parent;
  end;
  Result            := nil;
end;

procedure TWheelScroller.Scroll( const AContainer: TScrollingWinControl; const AAxis: TWheelAxis;
  const AForward: Integer );
begin
  if AContainer <> FTarget then
  begin
    FTarget         := AContainer;
    FRemainder[ waVertical ] := 0;
    FRemainder[ waHorizontal ] := 0;
  end;
  // div and mod both truncate towards zero, so the remainder keeps the sign of the movement it belongs to
  var Total         := FRemainder[ AAxis ] + AForward * cPixelsPerNotch;
  var Pixels        := Total div WHEEL_DELTA;
  FRemainder[ AAxis ] := Total mod WHEEL_DELTA;
  if Pixels = 0 then
    Exit;
  var ScrollBar     : TControlScrollBar;
  case AAxis of
    waVertical:
      ScrollBar     := AContainer.VertScrollBar;
    waHorizontal:
      ScrollBar     := AContainer.HorzScrollBar;
  else
    raise EProgrammerNotFound.Create( 'TWheelScroller.Scroll: unhandled TWheelAxis' );
  end;
  ScrollBar.Position := ScrollBar.Position + Pixels;
end;

function TWheelScroller.HandleMessage( const AMsg: TMsg ): Boolean;
begin
  if ( AMsg.message <> WM_MOUSEWHEEL ) and ( AMsg.message <> WM_MOUSEHWHEEL ) then
    Exit( False );
  // A window VCL does not own ( a designed combo box's edit, say ) is followed up to the nearest one it does
  var Wnd           := AMsg.hwnd;
  var Control       := FindControl( Wnd );
  while ( Control = nil ) and ( Wnd <> 0 ) do
  begin
    Wnd             := GetParent( Wnd );
    Control         := FindControl( Wnd );
  end;
  var Container     := FindDesignerContainer( Control );
  if Container = nil then
    Exit( False );
  // The high word of wParam is the signed wheel delta: positive is the wheel turned away from the user ( scroll up ),
  // or a tilt to the right ( scroll right )
  var Delta         : Integer := SmallInt( HiWord( AMsg.wParam ) );
  if AMsg.message = WM_MOUSEHWHEEL then
    Scroll( Container, waHorizontal, Delta )
  else if ( LoWord( AMsg.wParam ) and ( MK_SHIFT or MK_CONTROL ) ) <> 0 then
    Scroll( Container, waHorizontal, -Delta )
  else
    Scroll( Container, waVertical, -Delta );
  Result            := True;
end;

end.
