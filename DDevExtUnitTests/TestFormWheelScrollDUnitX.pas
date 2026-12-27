{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestFormWheelScrollDUnitX;

/// <summary>
/// Tests for <c>FormWheelScroll</c>, the rules of Form Mouse Scroll: Plus Pack's
/// <c>PlusPack.Tests.FormWheelScroll</c>, ported with the unit.
/// </summary>

interface

uses
  Winapi.Windows,
  DUnitX.TestFramework,
  Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls,
  FormWheelScroll;

type
  /// <summary>
  /// Stands in for the IDE's private designer container: TWheelScroller recognises the container by its class name, so
  /// a form class of the same name is the container as far as it can tell.
  /// </summary>
  TFormContainerForm = class( TForm );

  /// <summary>
  /// TWheelScroller scrolls the IDE window hosting a form designer by wheel messages aimed at the designer, which
  /// Delphi 13 does not do itself ( proved live 2026-12-12 ).  The scroll position is read back from the container's
  /// own scroll bars.
  /// </summary>
  [ TestFixture ]
  TTestFormWheelScroll = class
  private
    /// <summary>The designer container: 400 x 300 client pixels over a 2000 x 2000 range.</summary>
    FContainer: TFormContainerForm;
    /// <summary>Stands in for the designed form, a child of the container.</summary>
    FDesigned: TPanel;
    /// <summary>Stands in for a component on the designed form.</summary>
    FButton: TButton;
    /// <summary>The object under test.</summary>
    FScroller: TWheelScroller;
    /// <summary>Builds a wheel message for a window.</summary>
    /// <param name="AMessage">WM_MOUSEWHEEL or WM_MOUSEHWHEEL.</param>
    /// <param name="AHandle">The window the message is sent to.</param>
    /// <param name="ADelta">The signed wheel delta ( 120 a notch ).</param>
    /// <param name="AKeys">The MK_* key flags.</param>
    /// <returns>The message.</returns>
    function WheelMsg( const AMessage: Cardinal; const AHandle: THandle; const ADelta: SmallInt;
      const AKeys: Word = 0 ): TMsg;
  public
    /// <summary>Creates the container, the designed panel with a button on it, and the scroller.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees them.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>
    /// Proves the container is found from a control nested two levels inside it, so a wheel over a component scrolls
    /// the designer too.
    /// </summary>
    [ Test ]
    procedure FindContainer_FromNestedControl_FindsIt;
    /// <summary>
    /// Proves a control in any other form, and nil, give no container: the hook must leave every other window's wheel
    /// alone.
    /// </summary>
    [ Test ]
    procedure FindContainer_OtherFormOrNil_ReturnsNil;
    /// <summary>Proves one notch down ( wheel towards the user ) scrolls down by 32 pixels, and one notch up returns.</summary>
    [ Test ]
    procedure Wheel_OneNotch_ScrollsVertically32;
    /// <summary>Proves the position stops at the top, so scrolling up at the top does not go negative.</summary>
    [ Test ]
    procedure Wheel_UpAtTop_StaysAtZero;
    /// <summary>Proves Shift and Ctrl turn the wheel sideways, and leave the vertical position alone.</summary>
    [ Test ]
    procedure Wheel_ShiftOrCtrl_ScrollsHorizontally;
    /// <summary>Proves a tilt to the right ( WM_MOUSEHWHEEL, positive ) scrolls right.</summary>
    [ Test ]
    procedure HorizontalWheel_TiltRight_ScrollsRight;
    /// <summary>
    /// Proves fifteen small deltas of 8 ( one notch in all, as a touch pad sends ) scroll the same 32 pixels as one
    /// notch: without the remainder each would round down to 2 pixels, 30 in all.
    /// </summary>
    [ Test ]
    procedure SmallDeltas_AddUpToOneNotch;
    /// <summary>Proves a remainder left on one container is not carried to another.</summary>
    [ Test ]
    procedure Remainder_NotCarriedToAnotherContainer;
    /// <summary>
    /// Proves a wheel message for a window outside the container, or any other message, is left alone ( not handled,
    /// nothing scrolled ).
    /// </summary>
    [ Test ]
    procedure HandleMessage_NotForDesigner_LeftAlone;
    /// <summary>
    /// Proves a wheel aimed at a window VCL does not own, inside a designed control ( a combo box's edit ), still
    /// scrolls the designer: FindControl gives nil for it, so the window's parents are followed.
    /// </summary>
    [ Test ]
    procedure Wheel_OverNonVclChild_ScrollsDesigner;
  end;

implementation

uses
  Winapi.Messages,
  Vcl.Controls;

{ TTestFormWheelScroll }

procedure TTestFormWheelScroll.Setup;
begin
  FContainer        := TFormContainerForm.CreateNew( nil );
  FContainer.AutoScroll := False;
  FContainer.ClientWidth := 400;
  FContainer.ClientHeight := 300;
  FContainer.VertScrollBar.Range := 2000;
  FContainer.HorzScrollBar.Range := 2000;
  FDesigned         := TPanel.Create( FContainer );
  FDesigned.SetBounds( 0, 0, 2000, 2000 );
  FDesigned.Parent  := FContainer;
  FButton           := TButton.Create( FContainer );
  FButton.Parent    := FDesigned;
  FScroller         := TWheelScroller.Create;
end;

procedure TTestFormWheelScroll.TearDown;
begin
  FScroller.Free;
  FContainer.Free;
end;

function TTestFormWheelScroll.WheelMsg( const AMessage: Cardinal; const AHandle: THandle; const ADelta: SmallInt;
  const AKeys: Word ): TMsg;
begin
  Result            := Default( TMsg );
  Result.hwnd       := AHandle;
  Result.message    := AMessage;
  Result.wParam     := MakeWParam( AKeys, Word( ADelta ) );
end;

procedure TTestFormWheelScroll.FindContainer_FromNestedControl_FindsIt;
begin
  Assert.AreSame( FContainer, TWheelScroller.FindDesignerContainer( FButton ) );
  Assert.AreSame( FContainer, TWheelScroller.FindDesignerContainer( FContainer ) );
end;

procedure TTestFormWheelScroll.FindContainer_OtherFormOrNil_ReturnsNil;
begin
  var Other         := TForm.CreateNew( nil );
  try
    var Panel       := TPanel.Create( Other );
    Panel.Parent    := Other;
    Assert.IsNull( TWheelScroller.FindDesignerContainer( Panel ) );
    Assert.IsNull( TWheelScroller.FindDesignerContainer( nil ) );
  finally
    Other.Free;
  end;
end;

procedure TTestFormWheelScroll.Wheel_OneNotch_ScrollsVertically32;
begin
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, FButton.Handle, -WHEEL_DELTA ) ) );
  Assert.AreEqual( 32, FContainer.VertScrollBar.Position );
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, FButton.Handle, WHEEL_DELTA ) ) );
  Assert.AreEqual( 0, FContainer.VertScrollBar.Position );
end;

procedure TTestFormWheelScroll.Wheel_UpAtTop_StaysAtZero;
begin
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, FButton.Handle, WHEEL_DELTA * 3 ) ) );
  Assert.AreEqual( 0, FContainer.VertScrollBar.Position );
end;

procedure TTestFormWheelScroll.Wheel_ShiftOrCtrl_ScrollsHorizontally;
begin
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, FButton.Handle, -WHEEL_DELTA, MK_SHIFT ) ) );
  Assert.AreEqual( 32, FContainer.HorzScrollBar.Position );
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, FButton.Handle, -WHEEL_DELTA, MK_CONTROL ) ) );
  Assert.AreEqual( 64, FContainer.HorzScrollBar.Position );
  Assert.AreEqual( 0, FContainer.VertScrollBar.Position );
end;

procedure TTestFormWheelScroll.HorizontalWheel_TiltRight_ScrollsRight;
begin
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEHWHEEL, FButton.Handle, WHEEL_DELTA ) ) );
  Assert.AreEqual( 32, FContainer.HorzScrollBar.Position );
  Assert.AreEqual( 0, FContainer.VertScrollBar.Position );
end;

procedure TTestFormWheelScroll.SmallDeltas_AddUpToOneNotch;
begin
  for var I := 1 to 15 do
    Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, FButton.Handle, -8 ) ) );
  Assert.AreEqual( 32, FContainer.VertScrollBar.Position );
end;

procedure TTestFormWheelScroll.Remainder_NotCarriedToAnotherContainer;
begin
  var Other         := TFormContainerForm.CreateNew( nil );
  try
    Other.AutoScroll := False;
    Other.ClientHeight := 300;
    Other.VertScrollBar.Range := 2000;
    // 119/120 of a notch is 31.7 pixels: 31 now and 88/120 kept.  1/120 more on the same container would make the
    // 32nd pixel; on another container it must make none
    FScroller.Scroll( FContainer, waVertical, 119 );
    Assert.AreEqual( 31, FContainer.VertScrollBar.Position );
    FScroller.Scroll( Other, waVertical, 1 );
    Assert.AreEqual( 0, Other.VertScrollBar.Position, 'the first container''s remainder moved the second' );
  finally
    Other.Free;
  end;
end;

procedure TTestFormWheelScroll.HandleMessage_NotForDesigner_LeftAlone;
begin
  var Other         := TForm.CreateNew( nil );
  try
    Assert.IsFalse( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, Other.Handle, -WHEEL_DELTA ) ) );
    var Msg         := WheelMsg( WM_MOUSEWHEEL, FButton.Handle, -WHEEL_DELTA );
    Msg.message     := WM_KEYDOWN;
    Assert.IsFalse( FScroller.HandleMessage( Msg ) );
    Assert.AreEqual( 0, FContainer.VertScrollBar.Position );
  finally
    Other.Free;
  end;
end;

procedure TTestFormWheelScroll.Wheel_OverNonVclChild_ScrollsDesigner;
begin
  var Combo         := TComboBox.Create( FContainer );
  Combo.Style       := csDropDown;
  Combo.Parent      := FDesigned;
  var Edit          := FindWindowEx( Combo.Handle, 0, 'Edit', nil );
  Assert.AreNotEqual( THandle( 0 ), THandle( Edit ), 'the combo box has no edit window' );
  Assert.IsNull( FindControl( Edit ), 'the edit is a VCL control after all, so this test proves nothing' );
  Assert.IsTrue( FScroller.HandleMessage( WheelMsg( WM_MOUSEWHEEL, Edit, -WHEEL_DELTA ) ) );
  Assert.AreEqual( 32, FContainer.VertScrollBar.Position );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFormWheelScroll );

end.
