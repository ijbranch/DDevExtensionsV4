{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit DesignerSizeGuides;

/// <summary>
/// Window size guides: outlines of window sizes ( VGA, SVGA, XGA ... ) drawn on the IDE's design surface around a VCL
/// form or frame being designed, each captioned with its size, and the designed window's own size under its
/// bottom-left corner.  The idea is XE Plus Pack's Resolution Selector ( JED Software, Jeremy North ),
/// written anew for Plus Pack, a later project; the list, colours, line style and window-size caption were moved here
/// from there in 4.2.3 ( settings in <c>SizeGuideSettings</c> ); no code of XE Plus Pack's is used.
/// </summary>
/// <remarks>
/// The guides are painted by one unnamed, disabled graphic control per designer, placed on the IDE's design surface
/// behind the designed window.  It belongs to the IDE's surface, never to the designed form, so it cannot be
/// streamed into a DFM, and being disabled it lets every mouse click through to the surface.  As in the original, a
/// guide shows where it extends beyond the designed window; inside the window it is covered by the window itself.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  SizeGuideSettings;

/// <summary>
/// Shows or hides the size guides on every form designer, and sets which guides are shown.  Showing starts with the
/// next designer activity ( opening a form, selecting or changing a component ); hiding removes every guide at once.
/// </summary>
/// <param name="AActive">True to show the guides, False to remove them and stop watching the designers.</param>
/// <param name="ASettings">The guides, colours and line style to draw, copied; required when AActive is True, not
/// used otherwise ( nil allowed ).</param>
/// <exception cref="System.SysUtils.EArgumentNilException">AActive is True and ASettings is nil.</exception>
procedure SetSizeGuidesActive( const AActive: Boolean; const ASettings: TSizeGuideSettings );

implementation

uses
  Winapi.Windows, Winapi.Messages,
  System.SysUtils, System.Classes, System.Types, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls,
  DesignIntf;

const
  /// <summary>The gap in pixels between a guide's corner and its caption.</summary>
  cCaptionGap = 3;
  /// <summary>The gap in pixels between the designed window's bottom edge and its size caption: clear of the margin
  /// the IDE keeps round the window for its sizing handles, which is drawn over the overlay ( XE Plus Pack used 6; 3
  /// was seen clipped in Delphi 13 ).</summary>
  cWindowCaptionGap = 8;
  /// <summary>The colour of the designed window's size caption.</summary>
  cWindowCaptionColor = clGray;

type
  /// <summary>Paints the enabled guides for one designed window, from that window's top-left corner.</summary>
  TSizeGuideOverlay = class( TGraphicControl )
  private
    /// <summary>The designer root ( form or frame ) this overlay serves; identifies the overlay.</summary>
    FRoot: TComponent;
    /// <summary>The window being designed: the root form, or the IDE's window around a root frame.</summary>
    FAnchor: TWinControl;
    /// <summary>FAnchor's window handle when the overlay was made: tells whether FAnchor still lives.</summary>
    FAnchorWnd: HWND;
    /// <summary>The designed window's outer size when the overlay was last painted for it: a repaint is needed only
    /// when it changes.</summary>
    FWindowSize: TSize;
    /// <summary>Answers "not here", so the overlay is never the control under the mouse ( clicks, drags, hints ).</summary>
    /// <param name="Message">The hit-test message; its result stays 0.</param>
    procedure CMHitTest( var Message: TCMHitTest ); message CM_HITTEST;
  protected
    /// <summary>Draws each enabled guide's right and bottom edges, in its colour and the chosen line style, and its
    /// caption; then the designed window's own size under its bottom-left corner, when that is switched on.</summary>
    procedure Paint; override;
  public
    /// <summary>Creates the overlay on the design surface that holds the designed window.</summary>
    /// <param name="ARoot">The designer root the overlay serves.</param>
    /// <param name="AAnchor">The designed window.</param>
    /// <param name="ASurface">The IDE's design surface holding AAnchor.</param>
    constructor CreateFor( const ARoot: TComponent; const AAnchor, ASurface: TWinControl );
    /// <summary>Removes the overlay from the list of live overlays.</summary>
    destructor Destroy; override;
    /// <summary>Moves the overlay to the designed window's top-left corner and keeps it behind that window, and
    /// repaints it when the window's size has changed since it was last painted.</summary>
    /// <param name="AForce">True to repaint even when the size has not changed ( the settings did ).</param>
    procedure Reposition( const AForce: Boolean );
    /// <summary>
    /// True while the designed window still exists: its handle is a window and still belongs to the same control.  The
    /// IDE can report designer activity after DesignerClosed, so an overlay can outlive its window.
    /// </summary>
    /// <returns>True when FAnchor may be used.</returns>
    function AnchorAlive: Boolean;
    /// <summary>The designer root the overlay serves.</summary>
    property Root: TComponent read FRoot;
  end;

  /// <summary>Follows the form designers: adds an overlay when one shows a VCL form or frame, frees it on close.</summary>
  TSizeGuideNotifier = class( TInterfacedObject, IDesignNotification )
  private
    /// <summary>Finds or creates the overlay for a designer's root and moves it into place; a notification with no
    /// designer is ignored.</summary>
    /// <param name="ADesigner">The designer that reported activity; nil when the IDE names none.</param>
    procedure Attach( const ADesigner: IDesigner );
  public
    /// <summary>Frees the overlay of a designer that closes, and any overlay whose window has gone.</summary>
    /// <param name="ADesigner">The closing designer; nil when the IDE names none.</param>
    /// <param name="AGoingDormant">True when the designer is only going dormant; it is detached either way.</param>
    procedure DesignerClosed( const ADesigner: IDesigner; AGoingDormant: Boolean );
    /// <summary>Adds an overlay to a designer that opens.</summary>
    /// <param name="ADesigner">The opening designer.</param>
    /// <param name="AResurrecting">True when a dormant designer comes back.</param>
    procedure DesignerOpened( const ADesigner: IDesigner; AResurrecting: Boolean );
    /// <summary>Ignored: deleting a component moves no guide.</summary>
    /// <param name="ADesigner">The designer.</param>
    /// <param name="AItem">The deleted item.</param>
    procedure ItemDeleted( const ADesigner: IDesigner; AItem: TPersistent );
    /// <summary>Ignored: inserting a component moves no guide.</summary>
    /// <param name="ADesigner">The designer.</param>
    /// <param name="AItem">The inserted item.</param>
    procedure ItemInserted( const ADesigner: IDesigner; AItem: TPersistent );
    /// <summary>Keeps the overlay in place after a change, such as the designed window being resized.</summary>
    /// <param name="ADesigner">The designer.</param>
    procedure ItemsModified( const ADesigner: IDesigner );
    /// <summary>Adds the overlay to a designer that has none yet, such as one open before the guides were switched on.</summary>
    /// <param name="ADesigner">The designer.</param>
    /// <param name="ASelection">The new selection; not used.</param>
    procedure SelectionChanged( const ADesigner: IDesigner; const ASelection: IDesignerSelections );
  end;

var
  /// <summary>The registered designer notifier while the guides are shown; nil otherwise.</summary>
  GNotifier: IDesignNotification;
  /// <summary>Every live overlay.  An overlay removes itself when freed, also when the IDE frees its surface.</summary>
  GOverlays: TList<TSizeGuideOverlay>;
  /// <summary>The settings the overlays paint: a copy of the last ones passed to SetSizeGuidesActive.</summary>
  GSettings: TSizeGuideSettings;

/// <summary>Returns the overlay serving a designer root.</summary>
/// <param name="ARoot">The designer root.</param>
/// <returns>Its overlay, or nil when it has none.</returns>
function FindOverlay( const ARoot: TComponent ): TSizeGuideOverlay;
begin
  for var LOverlay in GOverlays do
    if LOverlay.Root = ARoot then
      Exit( LOverlay );
  Result := nil;
end;

/// <summary>Frees every overlay whose designed window has gone, before any overlay is looked up or used.</summary>
procedure FreeStaleOverlays;
begin
  for var I := GOverlays.Count - 1 downto 0 do
    if not GOverlays[ I ].AnchorAlive then
      GOverlays[ I ].Free;
end;

/// <summary>Frees every overlay.</summary>
procedure FreeAllOverlays;
begin
  // Each overlay removes itself from GOverlays in its destructor
  while GOverlays.Count > 0 do
    GOverlays.Last.Free;
end;

{ TSizeGuideOverlay }

constructor TSizeGuideOverlay.CreateFor( const ARoot: TComponent; const AAnchor, ASurface: TWinControl );
begin
  inherited Create( nil );
  FRoot := ARoot;
  FAnchor := AAnchor;
  FAnchorWnd := AAnchor.Handle;
  // Disabled, so the surface's mouse handling never finds this control under the cursor
  Enabled := False;
  Parent := ASurface;
  GOverlays.Add( Self );
end;

destructor TSizeGuideOverlay.Destroy;
begin
  GOverlays.Remove( Self );
  inherited Destroy;
end;

function TSizeGuideOverlay.AnchorAlive: Boolean;
begin
  // FindControl reads the handle's own window property, so a freed FAnchor is never dereferenced
  Result := IsWindow( FAnchorWnd ) and ( FindControl( FAnchorWnd ) = FAnchor );
end;

procedure TSizeGuideOverlay.CMHitTest( var Message: TCMHitTest );
begin
  Message.Result := 0;
end;

procedure TSizeGuideOverlay.Reposition( const AForce: Boolean );
begin
  if not FAnchor.HandleAllocated or not Parent.HandleAllocated then
    Exit;
  // The designed window's outer top-left corner, in the surface's client coordinates
  var rWindow: TRect;
  Winapi.Windows.GetWindowRect( FAnchor.Handle, rWindow );
  MapWindowPoints( 0, Parent.Handle, rWindow, 2 );
  // Big enough for the largest guide and for the window's own size caption
  var rBounds       := SizeGuideOverlayBounds( rWindow, GSettings.EnabledGuides );
  if rBounds <> BoundsRect then
    BoundsRect      := rBounds;
  SendToBack;
  // Repainted only when what it draws changed: this runs on every selection change, and the overlay can cover a
  // whole screen ( moving it repaints by itself )
  if AForce or ( rWindow.Size <> FWindowSize ) then
  begin
    FWindowSize     := rWindow.Size;
    Invalidate;
  end;
end;

procedure TSizeGuideOverlay.Paint;
begin
  Canvas.Font       := Font;
  Canvas.Brush.Style := bsClear;
  Canvas.Pen.Style  := GSettings.PenStyle;
  Canvas.Pen.Width  := 1;
  var iIndex        := 0;
  for var rGuide in GSettings.EnabledGuides do
  begin
    var iColor      := GSettings.ColorOf( iIndex );
    Inc( iIndex );
    Canvas.Pen.Color := iColor;
    Canvas.Font.Color := iColor;
    // The right and bottom edges; the top and left ones lie along the designed window's own edges
    Canvas.MoveTo( rGuide.Width, 0 );
    Canvas.LineTo( rGuide.Width, rGuide.Height );
    Canvas.LineTo( -1, rGuide.Height );
    var sCaption    := rGuide.SizeText;
    Canvas.TextOut( rGuide.Width - Canvas.TextWidth( sCaption ) - cCaptionGap, rGuide.Height + cCaptionGap, sCaption );
  end;
  // Windows can ask for a paint after the designed window was freed and before the overlay is
  if GSettings.ShowWindowSize and AnchorAlive then
  begin
    // The designed window's own size under its bottom-left corner ( XE Plus Pack's sat at the right, where it printed
    // over a guide's caption when the window matched a guide )
    var rWindow: TRect;
    Winapi.Windows.GetWindowRect( FAnchorWnd, rWindow );
    var sCaption    := Format( '%d x %d', [ rWindow.Width, rWindow.Height ] );
    Canvas.Font.Color := cWindowCaptionColor;
    Canvas.TextOut( 0, rWindow.Height + cWindowCaptionGap, sCaption );
  end;
end;

{ TSizeGuideNotifier }

procedure TSizeGuideNotifier.Attach( const ADesigner: IDesigner );
begin
  // The IDE sends design notifications with no designer: seen when a package is removed through Install Packages
  // ( 2026-12-14, an access violation reading ADesigner.Root ), so one that names no designer has nothing to attach to
  if ADesigner = nil then
    Exit;
  // A data module has no window, and a root that is not a VCL control ( none should be ) gets no guides
  var LRoot := ADesigner.Root;
  if LRoot is not TWinControl then
    Exit;
  FreeStaleOverlays;
  var LOverlay := FindOverlay( LRoot );
  if LOverlay = nil then
  begin
    // A frame is designed inside a window of the IDE's own; that window is the one the guides measure
    var LAnchor := TWinControl( LRoot );
    if ( LAnchor.Parent <> nil ) and ( LAnchor.Parent.ClassName = 'TWinControlForm' ) then
      LAnchor := LAnchor.Parent;
    // The window is not on a design surface yet ( the designer is still being built ): try again on its next activity
    if not LAnchor.HandleAllocated then
      Exit;
    var LSurface := LAnchor.Parent;
    // A designed form is parented by window only.  GetParent would return a top-level window's OWNER ( the IDE's
    // main form ), so the true parent is taken, and only for a child window.
    if ( LSurface = nil ) and ( GetWindowLong( LAnchor.Handle, GWL_STYLE ) and WS_CHILD <> 0 ) then
      LSurface := FindControl( GetAncestor( LAnchor.Handle, GA_PARENT ) );
    if LSurface = nil then
      Exit;
    LOverlay := TSizeGuideOverlay.CreateFor( LRoot, LAnchor, LSurface );
  end;
  LOverlay.Reposition( False );
end;

procedure TSizeGuideNotifier.DesignerClosed( const ADesigner: IDesigner; AGoingDormant: Boolean );
begin
  FreeStaleOverlays;
  // The IDE can name no designer ( see Attach ): only the stale overlays are freed then
  if ADesigner <> nil then
    FindOverlay( ADesigner.Root ).Free;
end;

procedure TSizeGuideNotifier.DesignerOpened( const ADesigner: IDesigner; AResurrecting: Boolean );
begin
  Attach( ADesigner );
end;

procedure TSizeGuideNotifier.ItemDeleted( const ADesigner: IDesigner; AItem: TPersistent );
begin
end;

procedure TSizeGuideNotifier.ItemInserted( const ADesigner: IDesigner; AItem: TPersistent );
begin
end;

procedure TSizeGuideNotifier.ItemsModified( const ADesigner: IDesigner );
begin
  Attach( ADesigner );
end;

procedure TSizeGuideNotifier.SelectionChanged( const ADesigner: IDesigner; const ASelection: IDesignerSelections );
begin
  Attach( ADesigner );
end;

procedure SetSizeGuidesActive( const AActive: Boolean; const ASettings: TSizeGuideSettings );
begin
  if AActive then
  begin
    if ASettings = nil then
      raise EArgumentNilException.Create( 'SetSizeGuidesActive: no settings to show' );
    GSettings.Assign( ASettings );
    if GNotifier = nil then
    begin
      GNotifier := TSizeGuideNotifier.Create;
      RegisterDesignNotification( GNotifier );
    end;
    // The settings may have changed: resize and repaint every overlay
    FreeStaleOverlays;
    for var LOverlay in GOverlays do
      LOverlay.Reposition( True );
  end
  else
  begin
    if GNotifier <> nil then
    begin
      UnregisterDesignNotification( GNotifier );
      GNotifier := nil;
    end;
    FreeAllOverlays;
  end;
end;

initialization
  GOverlays := TList<TSizeGuideOverlay>.Create;
  GSettings := TSizeGuideSettings.Create;

finalization
  // The form designer plug-in switches the guides off when it unloads; this is the last line of defence, as every
  // overlay's class lives in this DLL
  SetSizeGuidesActive( False, nil );
  FreeAndNil( GOverlays );
  FreeAndNil( GSettings );

end.
