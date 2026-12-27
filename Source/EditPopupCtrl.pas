unit EditPopupCtrl;

/// <summary>
/// Drop-down edit primitives used by DDevExtensions search/selector UIs:
/// a borderless popup panel, a borderless list box embedded in it, and a
/// <c>TEdit</c> descendant that displays the panel just below the edit.
/// </summary>
/// <remarks>
/// The popup uses <c>WS_POPUP</c>/<c>HWND_TOPMOST</c> so it floats over IDE
/// tool windows without stealing focus from the underlying edit.
/// </remarks>

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.Contnrs, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.ActnList, Winapi.MultiMon, Vcl.Menus;

const
  /// <summary>Custom message posted to a <see cref="TDropDownEditBase"/> to open its drop-down.</summary>
  WM_DROPDOWN       = WM_USER + 101;

type
  TDropDownEditBase = class;

  /// <summary>Borderless top-most panel that hosts the popup list box.</summary>
  TPopupPanel = class( TPanel )
  private
    /// <summary>Owning edit control whose drop-down this panel implements.</summary>
    FEdit: TDropDownEditBase;
    /// <summary>Suppresses focus activation when the user clicks the panel.</summary>
    /// <param name="Message"><c>WM_MOUSEACTIVATE</c> message; its result is set to <c>MA_NOACTIVATE</c>.</param>
    procedure WMMouseActivate( var Message: TMessage ); message WM_MOUSEACTIVATE;
    /// <summary>Closes the drop-down when the panel is deactivated.</summary>
    /// <param name="Msg"><c>WM_ACTIVATE</c> message; only <c>WA_INACTIVE</c> closes the drop-down.</param>
    procedure WMActivate( var Msg: TWMActivate ); message WM_ACTIVATE;
  protected
    /// <summary>Adds <c>WS_POPUP</c>/<c>WS_EX_TOOLWINDOW</c> style flags so the panel floats and saves bits.</summary>
    /// <param name="Params">Window creation parameters to adjust.</param>
    procedure CreateParams( var Params: TCreateParams ); override;
    /// <summary>Closes the drop-down on a left-mouse-up.</summary>
    /// <param name="Button">Mouse button released; only <c>mbLeft</c> closes the drop-down.</param>
    /// <param name="Shift">Shift state, passed to the inherited handler.</param>
    /// <param name="X">Client X co-ordinate, passed to the inherited handler.</param>
    /// <param name="Y">Client Y co-ordinate, passed to the inherited handler.</param>
    procedure MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer ); override;
  public
    /// <summary>Marks the panel <c>csNoDesignVisible</c>/<c>csReplicatable</c>.</summary>
    /// <param name="AOwner">Component that owns and frees this control.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>The owning drop-down edit.</summary>
    property Edit: TDropDownEditBase read FEdit write FEdit;
  end;

  /// <summary>Borderless list box rendered inside <see cref="TPopupPanel"/>.</summary>
  TPopupListBox = class( TListBox )
  private
    /// <summary>Owning edit control.</summary>
    FEdit: TDropDownEditBase;
    /// <summary>If True, a mouse click in the list executes the selected item rather than just selecting it.</summary>
    FAllowMouseExecute: Boolean;
    /// <summary>Suppresses focus activation when the user clicks the list.</summary>
    /// <param name="Message"><c>WM_MOUSEACTIVATE</c> message; its result is set to <c>MA_NOACTIVATE</c>.</param>
    procedure WMMouseActivate( var Message: TMessage ); message WM_MOUSEACTIVATE;
    /// <summary>Closes the drop-down when the list loses activation.</summary>
    /// <param name="Msg"><c>WM_ACTIVATE</c> message; only <c>WA_INACTIVE</c> closes the drop-down.</param>
    procedure WMActivate( var Msg: TWMActivate ); message WM_ACTIVATE;
  protected
    /// <summary>Closes the drop-down on a left-mouse-up.</summary>
    /// <param name="Button">Mouse button released; only <c>mbLeft</c> closes the drop-down.</param>
    /// <param name="Shift">Shift state, passed to the inherited handler.</param>
    /// <param name="X">Client X co-ordinate, passed to the inherited handler.</param>
    /// <param name="Y">Client Y co-ordinate, passed to the inherited handler.</param>
    procedure MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer ); override;
  public
    /// <summary>Releases the control without re-creating the window handle.</summary>
    destructor Destroy; override;
    /// <summary>Clears the list contents.</summary>
    procedure ClearList;
    /// <summary>The owning drop-down edit.</summary>
    property Edit: TDropDownEditBase read FEdit write FEdit;
    /// <summary>Controls whether a mouse click executes the highlighted item.</summary>
    property AllowMouseExecute: Boolean read FAllowMouseExecute write FAllowMouseExecute;
  end;

  /// <summary>
  /// Base class for edit controls with a custom popup list. Manages the
  /// <see cref="TPopupPanel"/>/<see cref="TPopupListBox"/> lifecycle, drop-down
  /// positioning, focus juggling and key/mouse forwarding to the list.
  /// </summary>
  TDropDownEditBase = class( TEdit )
  private
    /// <summary>List box rendered inside <see cref="FPanel"/>.</summary>
    FListBox: TPopupListBox;
    /// <summary>Floating popup panel that hosts the list box.</summary>
    FPanel: TPopupPanel;
    /// <summary>True while the drop-down is showing.</summary>
    FListVisible: Boolean;
    /// <summary>Fired immediately before the drop-down is shown so the host can populate the list.</summary>
    FOnBeforeDropDown: TNotifyEvent;
    /// <summary>Alignment used to position the panel relative to the edit (left- or right-justify).</summary>
    FListAlignment: TAlignment;
    /// <summary>If True, the drop-down may be shown even when the list has no items.</summary>
    FAllowEmptyList: Boolean;
    /// <summary>Closes the drop-down when the IDE broadcasts a cancel-mode targeted outside the popup.</summary>
    /// <param name="Msg"><c>CM_CANCELMODE</c> message; its <c>Sender</c> is the control that requested cancel mode.</param>
    procedure CMCancelMode( var Msg: TCMCancelMode ); message CM_CANCELMODE;
    /// <summary>Repaints when the edit gains focus.</summary>
    /// <param name="Message"><c>WM_SETFOCUS</c> message, passed to the inherited handler.</param>
    procedure WMSetFocus( var Message: TWMSetFocus ); message WM_SETFOCUS;
    /// <summary>Closes the drop-down when focus moves outside the popup.</summary>
    /// <param name="Message"><c>WM_KILLFOCUS</c> message; its <c>FocusedWnd</c> says where focus went.</param>
    procedure WMKillFocus( var Message: TWMKillFocus ); message WM_KILLFOCUS;
    /// <summary>Handles <see cref="WM_DROPDOWN"/> by opening the popup if the edit is focused.</summary>
    /// <param name="Msg"><see cref="WM_DROPDOWN"/> message (no parameters used).</param>
    procedure WMDropDown( var Msg: TMessage ); message WM_DROPDOWN;
    /// <summary>Paints the edit background (Delphi 2009+ no longer does this implicitly).</summary>
    /// <param name="Message"><c>WM_ERASEBKGND</c> message; its <c>DC</c> is filled and its result set to 1.</param>
    procedure WMEraseBkgnd( var Message: TWMEraseBkgnd ); message WM_ERASEBKGND;
    /// <summary>Returns the current drop-down panel height.</summary>
    /// <returns>The height of the popup panel in pixels.</returns>
    function GetDropDownHeight: Integer;
    /// <summary>Returns the current drop-down panel width.</summary>
    /// <returns>The width of the popup panel in pixels.</returns>
    function GetDropDownWidth: Integer;
    /// <summary>Sets the drop-down height and re-positions if visible.</summary>
    /// <param name="Value">New height in pixels.</param>
    procedure SetDropDownHeight( const Value: Integer );
    /// <summary>Sets the drop-down width and re-positions if visible.</summary>
    /// <param name="Value">New width in pixels.</param>
    procedure SetDropDownWidth( const Value: Integer );
  protected
    /// <summary>Routes navigation/character keys to the list box and opens the drop-down on first key.</summary>
    /// <param name="Key">Virtual key code; set to 0 when the key is consumed.</param>
    /// <param name="Shift">Modifier keys held down.</param>
    procedure KeyDown( var Key: Word; Shift: TShiftState ); override;
    /// <summary>Selects all text when the edit gains keyboard focus.</summary>
    procedure DoEnter; override;
    /// <summary>Posts a <see cref="WM_DROPDOWN"/> when the user clicks the edit while the popup is hidden.</summary>
    /// <param name="Button">Mouse button pressed.</param>
    /// <param name="Shift">Shift state at the click.</param>
    /// <param name="X">Client X co-ordinate of the click.</param>
    /// <param name="Y">Client Y co-ordinate of the click.</param>
    procedure MouseDown( Button: TMouseButton; Shift: TShiftState; X, Y: Integer ); override;
    /// <summary>Suppresses the Beep when the user presses Esc.</summary>
    /// <param name="Key">Character typed; Esc (#27) is replaced with #0.</param>
    procedure KeyPress( var Key: Char ); override;
  public
    /// <summary>Creates the popup panel/list-box pair and applies default styles.</summary>
    /// <param name="AOwner">Component that owns and frees this control.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Hides the drop-down (no-op if already hidden).</summary>
    procedure CloseUp;
    /// <summary>Displays the drop-down (raises <see cref="OnBeforeDropDown"/> first).</summary>
    procedure DropDown;
    /// <summary>Width of the drop-down panel in pixels.</summary>
    property DropDownWidth: Integer read GetDropDownWidth write SetDropDownWidth;
    /// <summary>Height of the drop-down panel in pixels.</summary>
    property DropDownHeight: Integer read GetDropDownHeight write SetDropDownHeight;
    /// <summary>Embedded list box; populate this in <see cref="OnBeforeDropDown"/>.</summary>
    property ListBox: TPopupListBox read FListBox;
    /// <summary>Hosting popup panel.</summary>
    property Panel: TPopupPanel read FPanel;
    /// <summary>True while the drop-down is shown.</summary>
    property ListVisible: Boolean read FListVisible;
    /// <summary>Alignment used when positioning the popup (left or right-justified to the edit).</summary>
    property ListAlignment: TAlignment read FListAlignment write FListAlignment;

    /// <summary>Recomputes the popup panel's screen position and size: below the edit, or above it when only there is room
    /// for it, and inside the edit's monitor from side to side.</summary>
    procedure UpdateDropDownBounds; virtual;

    /// <summary>Fired immediately before the drop-down is shown so the host can populate the list.</summary>
    property OnBeforeDropDown: TNotifyEvent read FOnBeforeDropDown write FOnBeforeDropDown;
  end;

implementation

{ TPopupPanel }

constructor TPopupPanel.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  ControlStyle      := ControlStyle + [ csNoDesignVisible, csReplicatable ];
end;

procedure TPopupPanel.CreateParams( var Params: TCreateParams );
begin
  inherited CreateParams( Params );
  Params.Style      := Params.Style or WS_POPUP or WS_BORDER or WS_CLIPCHILDREN;
  Params.ExStyle    := WS_EX_TOOLWINDOW;
  Params.WindowClass.Style := Params.WindowClass.Style or CS_SAVEBITS;
end;

procedure TPopupPanel.MouseUp( Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer );
begin
  inherited MouseUp( Button, Shift, X, Y );
  if Button = mbLeft then
    FEdit.CloseUp;
end;

procedure TPopupPanel.WMActivate( var Msg: TWMActivate );
begin
  if Msg.Active = WA_INACTIVE then
    FEdit.CloseUp;
end;

procedure TPopupPanel.WMMouseActivate( var Message: TMessage );
begin
  //  Message.Result := MA_NOACTIVATEANDEAT;
  Message.Result    := MA_NOACTIVATE;
end;

{ TPopupListBox }

destructor TPopupListBox.Destroy;
begin
  // ClearList; can't be called here because the hWnd is already destroyed and accessing Items[] recreates the control => exception
  inherited Destroy;
end;

procedure TPopupListBox.ClearList;
begin
  Items.Clear;
end;

procedure TPopupListBox.MouseUp( Button: TMouseButton; Shift: TShiftState; X, Y: Integer );
begin
  inherited MouseUp( Button, Shift, X, Y );
  if Button = mbLeft then
    FEdit.CloseUp;
end;

procedure TPopupListBox.WMActivate( var Msg: TWMActivate );
begin
  if Msg.Active = WA_INACTIVE then
    FEdit.CloseUp;
end;

procedure TPopupListBox.WMMouseActivate( var Message: TMessage );
begin
  //  Message.Result := MA_NOACTIVATEANDEAT;
  Message.Result    := MA_NOACTIVATE;
end;

{ TDropDownEditBase }

constructor TDropDownEditBase.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  ControlStyle      := ControlStyle + [ csCaptureMouse ];
  FListAlignment    := taRightJustify;
  FAllowEmptyList   := True;

  FPanel            := TPopupPanel.Create( Self );
  FPanel.ParentBackground := False;
  FPanel.Color      := clBtnFace;
  FPanel.Visible    := False;
  FPanel.Edit       := Self;
  FPanel.Parent     := Self;

  FListBox          := TPopupListBox.Create( Self );
  FListBox.Edit     := Self;
  FListBox.BorderStyle := bsNone;
  FListBox.Align    := alClient;
  FListBox.Parent   := FPanel;
  Text              := '';
end;

procedure TDropDownEditBase.CMCancelMode( var Msg: TCMCancelMode );
begin
  if ( Msg.Sender <> Self ) and ( Msg.Sender <> FPanel ) and ( Msg.Sender <> FListBox ) and
    ( Panel <> nil ) and not Panel.ContainsControl( Msg.Sender ) then
    CloseUp;
end;

procedure TDropDownEditBase.CloseUp;
begin
  if FListVisible then
  begin
    if ( GetCapture <> 0 ) then
      SendMessage( GetCapture, WM_CANCELMODE, 0, 0 );

    SetWindowPos( FPanel.Handle, 0, 0, 0, 0, 0, SWP_NOZORDER or
      SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE or SWP_HIDEWINDOW );
    FListVisible    := False;
    FPanel.Visible  := False;
    //SetFocus; steals the focus from the code editor and hides the caret of the edit control
  end;
end;

procedure TDropDownEditBase.UpdateDropDownBounds;
var
  Pt                : TPoint;
begin
  if ListAlignment = taRightJustify then
  begin
    Pt              := ClientToScreen( Point( Width, Height ) );
    Pt.X            := Pt.X - FPanel.Width;
  end
  else
  begin
    Pt              := ClientToScreen( Point( 0, Height ) );
  end;

  var rWork         := Screen.MonitorFromWindow( Handle ).WorkareaRect;
  if Pt.X + Panel.Width > rWork.Right then
    Pt.X            := rWork.Right - Panel.Width;
  if Pt.X < rWork.Left then
    Pt.X            := rWork.Left;
  if Pt.Y + Panel.Height > rWork.Bottom then
  begin
    var iAbove      := ClientToScreen( Point( 0, 0 ) ).Y - Panel.Height;
    if iAbove >= rWork.Top then
      Pt.Y          := iAbove;
  end;

  // The panel's own size, unchanged: the VCL keeps the size set here, so anything added would add up
  SetWindowPos( Panel.Handle, HWND_TOPMOST, Pt.X, Pt.Y, Panel.Width, Panel.Height, SWP_NOACTIVATE );
end;

procedure TDropDownEditBase.DropDown;
begin
  if not FListVisible then
  begin
    if Assigned( FOnBeforeDropDown ) then
      FOnBeforeDropDown( Self );
    {if (FListBox.Items.Count = 0) then  This doesn't work because the listbox will popup and close all the time
      Exit; // nothing to show}
    UpdateDropDownBounds;

    FListVisible    := True;
    SetWindowPos( FPanel.Handle, HWND_TOPMOST, 0, 0, 0, 0, SWP_SHOWWINDOW or SWP_NOACTIVATE or SWP_NOMOVE or SWP_NOSIZE );
    FPanel.Visible  := True;
  end;
end;

procedure TDropDownEditBase.KeyDown( var Key: Word; Shift: TShiftState );
begin
  if ( Key = VK_ESCAPE ) or ( ( Key = VK_RETURN ) and ( ListBox.ItemIndex <> -1 ) ) then
  begin
    CloseUp;
    Key             := 0;
  end
  else
  begin
    case Key of
      VK_SHIFT, VK_CONTROL, VK_MENU, VK_TAB, VK_PRINT: ;
    else
      DropDown;
    end;
  end;
  inherited KeyDown( Key, Shift );
  if not ( ( ( Key = VK_F4 ) and ( ssAlt in Shift ) ) or
    ( Key in [ VK_DELETE, VK_LEFT, VK_RIGHT ] ) or
    ( ( Key in [ VK_HOME, VK_END ] ) and not ( ssCtrl in Shift ) ) or
    ( ( Key in [ VK_INSERT ] ) and ( ( ssShift in Shift ) or ( ssCtrl in Shift ) ) ) ) then
  begin
    SendMessage( FListBox.Handle, WM_KEYDOWN, Key, 0 );
    Key             := 0;
  end;
end;

procedure TDropDownEditBase.DoEnter;
begin
  inherited DoEnter;
  Invalidate;
  PostMessage( Handle, EM_SETSEL, 0, -1 );
end;

procedure TDropDownEditBase.WMKillFocus( var Message: TWMKillFocus );
begin
  if FListVisible and not FPanel.ContainsControl( FindControl( Message.FocusedWnd ) ) then
    CloseUp;
  inherited;
  Invalidate;
end;

procedure TDropDownEditBase.MouseDown( Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer );
begin
  inherited MouseDown( Button, Shift, X, Y );
  if not FListVisible then
    PostMessage( Handle, WM_DROPDOWN, 0, 0 );
end;

function TDropDownEditBase.GetDropDownHeight: Integer;
begin
  Result            := FPanel.Height;
end;

function TDropDownEditBase.GetDropDownWidth: Integer;
begin
  Result            := FPanel.Width;
end;

procedure TDropDownEditBase.SetDropDownHeight( const Value: Integer );
begin
  FPanel.Height     := Value;
  if ListVisible then
    UpdateDropDownBounds;
end;

procedure TDropDownEditBase.SetDropDownWidth( const Value: Integer );
begin
  FPanel.Width      := Value;
  if ListVisible then
    UpdateDropDownBounds;
end;

procedure TDropDownEditBase.KeyPress( var Key: Char );
begin
  inherited;
  if Key = #27 then
    Key             := #0;
end;

procedure TDropDownEditBase.WMEraseBkgnd( var Message: TWMEraseBkgnd );
begin
  { Delphi 2009 doesn't paint the background anymore }
  FillRect( Message.DC, ClientRect, Brush.Handle );
  Message.Result    := 1;
end;

procedure TDropDownEditBase.WMSetFocus( var Message: TWMSetFocus );
begin
  inherited;
  Invalidate;
end;

procedure TDropDownEditBase.WMDropDown( var Msg: TMessage );
begin
  if Focused and not FListVisible then
    DropDown;
  Invalidate;
end;

end.
