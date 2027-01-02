{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Watch Property Groups frame ( <c>WatchPropertyGroupsViews</c> ) without the IDE, on a form off the screen: how
/// its list of values changes from one pause to the next, and its list of groups when they change.
/// </summary>
unit TestWatchPropertyGroupsViewsDUnitX;

interface

uses
  Vcl.Controls, Vcl.Forms, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.Buttons,
  DUnitX.TestFramework,
  WatchPropertyGroupsCore, WatchPropertyGroupsViews;

type
  /// <summary>The frame.</summary>
  [TestFixture]
  TTestWatchGroupsFrame = class
  private
    /// <summary>The window the frame sits on.</summary>
    FForm: TForm;
    /// <summary>The frame.</summary>
    FFrame: TWatchPropertyGroupsFrame;
    /// <summary>Its list of values.</summary>
    FList: TListView;
    /// <summary>Its box for the whole value.</summary>
    FValue: TMemo;
    /// <summary>Rows <c>S.1</c> to <c>S.n</c>.</summary>
    /// <param name="ACount">How many.</param>
    /// <param name="AValue">Put before the number in each value.</param>
    /// <returns>The rows.</returns>
    function Rows( const ACount: Integer; const AValue: string ): TWatchRows;
    /// <summary>The frame's button with a caption, wherever it sits.</summary>
    /// <param name="AParent">Where to look, and below.</param>
    /// <param name="ACaption">The caption, with its ampersand.</param>
    /// <returns>The button, or nil.</returns>
    function ButtonOf( const AParent: TWinControl; const ACaption: string ): TBitBtn;
  public
    /// <summary>Makes the form with the frame on it, and shows it.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frees them.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Proves a step keeps the row chosen and the place scrolled to, and shows the new values.</summary>
    [Test]
    procedure ShowRun_KeepsRowAndPlace;
    /// <summary>Proves rows are added and removed as another group is shown, and none is left from the last.</summary>
    [Test]
    procedure ShowRun_AnotherGroup;
    /// <summary>Proves a value far longer than the list can show is whole in the box below for the row chosen, and
    /// follows it.</summary>
    [Test]
    procedure LongValue_WholeInTheBox;
    /// <summary>Proves the group chosen in the list stays chosen when the other IDE's groups come in before it, and the
    /// next one is chosen when it was deleted.</summary>
    [Test]
    procedure ShowGroups_KeepsTheChosenGroup;
    /// <summary>Proves the dialog opened again with what was typed still knows the group it edits by its stored name: a
    /// new group stays a new one, and a renamed one may take its stored name back ( it was refused as another group's
    /// ).</summary>
    [Test]
    procedure EditForm_OpenedAgainKeepsTheStoredName;
    /// <summary>Proves Refresh is the size of the Show button, ends at the same right edge, and keeps that edge when
    /// the window is made wider: aligned right in its panel it was drawn the panel's whole height.</summary>
    [Test]
    procedure Refresh_IsTheSizeOfTheOtherButtons;
    /// <summary>Proves the list of values has room for six rows in a window the size the IDE first floats it at,
    /// in a font the size of the IDE's, when the status is a group's name: the status line and the value box each
    /// kept three lines, and three rows showed.</summary>
    [Test]
    procedure Values_SixRowsAtTheFloatingSize;
    /// <summary>Proves a status message too long for one line is given the lines it needs, so its instruction can
    /// be read without the hint; that the lines follow the window's width; and that a short one gives them back.</summary>
    [Test]
    procedure Status_GrowsForALongMessage;
    /// <summary>Proves a group named <c>R&amp;D</c> is named so in the status: its ampersand is no accelerator mark.
    /// </summary>
    [Test]
    procedure Status_ShowsAnAmpersand;
  end;

implementation

uses
  System.SysUtils, System.Types, Winapi.Windows, Winapi.CommCtrl;

type
  /// <summary>The frame in a program with no application window, whose handle a frame without a parent sits on.</summary>
  THostedFrame      = class( TWatchPropertyGroupsFrame )
  protected
    /// <summary>Names the owning form's window while the frame is still being made.</summary>
    /// <param name="Params">The window's parameters.</param>
    procedure CreateParams( var Params: TCreateParams ); override;
  end;

procedure THostedFrame.CreateParams( var Params: TCreateParams );
begin

  inherited CreateParams( Params );
  if Parent = nil then Params.WndParent := ( Owner as TForm ).Handle;

end;

{ TTestWatchGroupsFrame }

procedure TTestWatchGroupsFrame.Setup;
begin

  FForm             := TForm.CreateNew( nil );
  FForm.Position    := poDesigned;
  FForm.SetBounds( -4000, 0, 500, 500 );
  FFrame            := THostedFrame.Create( FForm );
  FFrame.Parent     := FForm;
  FFrame.Align      := alClient;
  FList             := nil;
  FValue            := nil;
  for var iI := 0 to FFrame.ControlCount - 1 do
  begin
    if FFrame.Controls[ iI ] is TListView then FList := FFrame.Controls[ iI ] as TListView;
    if FFrame.Controls[ iI ] is TMemo then FValue := FFrame.Controls[ iI ] as TMemo;
  end;
  Assert.IsNotNull( FList, 'No list of values' );
  Assert.IsNotNull( FValue, 'No value box' );
  FForm.HandleNeeded;
  // Never active: the user may be working
  ShowWindow( FForm.Handle, SW_HIDE );
  SetWindowLongPtr( FForm.Handle, GWL_EXSTYLE, GetWindowLongPtr( FForm.Handle, GWL_EXSTYLE ) or WS_EX_NOACTIVATE or
    WS_EX_TOOLWINDOW );
  FForm.Visible     := True;

end;

procedure TTestWatchGroupsFrame.TearDown;
begin

  FreeAndNil( FForm );

end;

function TTestWatchGroupsFrame.ButtonOf( const AParent: TWinControl; const ACaption: string ): TBitBtn;
begin

  Result            := nil;
  for var iI := 0 to AParent.ControlCount - 1 do
  begin
    var oControl    := AParent.Controls[ iI ];
    if ( oControl is TBitBtn ) and ( TBitBtn( oControl ).Caption = ACaption ) then Exit( TBitBtn( oControl ) );
    if oControl is TWinControl then
    begin
      Result        := ButtonOf( TWinControl( oControl ), ACaption );
      if Result <> nil then Exit;
    end;
  end;

end;

procedure TTestWatchGroupsFrame.Refresh_IsTheSizeOfTheOtherButtons;
begin

  var oShow         := ButtonOf( FFrame, '&Show' );
  var oRefresh      := ButtonOf( FFrame, '&Refresh' );
  Assert.IsNotNull( oShow, 'No Show button' );
  Assert.IsNotNull( oRefresh, 'No Refresh button' );
  Assert.AreEqual( oShow.Height, oRefresh.Height, 'Height' );
  Assert.AreEqual( oShow.Width, oRefresh.Width, 'Width' );
  Assert.AreEqual( oShow.ClientToScreen( Point( oShow.Width, 0 ) ).X, oRefresh.ClientToScreen( Point( oRefresh.Width, 0 ) ).X,
    'Right edge' );
  FForm.Width       := FForm.Width + 120;
  Assert.AreEqual( oShow.ClientToScreen( Point( oShow.Width, 0 ) ).X, oRefresh.ClientToScreen( Point( oRefresh.Width, 0 ) ).X,
    'Right edge after widening' );

end;

procedure TTestWatchGroupsFrame.Status_GrowsForALongMessage;
begin

  var oRefresh      := ButtonOf( FFrame, '&Refresh' );
  Assert.IsNotNull( oRefresh, 'No Refresh button' );
  var oPanel        := oRefresh.Parent;
  // About the floating window's width: the message below needs three lines or more there
  FForm.ClientWidth := 360;
  FFrame.ShowRun( 'G', Rows( 2, 'v' ), '', False );
  var iShort        := oPanel.Height;
  FFrame.ShowRun( 'G', Rows( 2, 'v' ), 'the debugger stayed busy and the values were not read: step once more, ' +
    'or click Refresh when it has stopped', False );
  var iLong         := oPanel.Height;
  Assert.IsTrue( iLong > iShort, 'Long: ' + iLong.ToString + ' against ' + iShort.ToString );
  // A wider window needs fewer lines, and the same width again the same lines: the frame fits it as it is sized
  FForm.ClientWidth := 1400;
  Assert.IsTrue( oPanel.Height < iLong, 'Wide: ' + oPanel.Height.ToString + ' against ' + iLong.ToString );
  FForm.ClientWidth := 360;
  Assert.AreEqual( iLong, oPanel.Height, 'Narrow again' );
  FFrame.ShowRun( 'G', Rows( 2, 'v' ), '', False );
  Assert.AreEqual( iShort, oPanel.Height, 'Short again' );

end;

procedure TTestWatchGroupsFrame.Status_ShowsAnAmpersand;
begin

  FFrame.ShowRun( 'R&D', Rows( 1, 'v' ), '', False );
  var oPanel        := ButtonOf( FFrame, '&Refresh' ).Parent;
  var oStatus       : TLabel := nil;
  for var iI := 0 to oPanel.ControlCount - 1 do
    if oPanel.Controls[ iI ] is TLabel then oStatus := oPanel.Controls[ iI ] as TLabel;
  Assert.IsNotNull( oStatus, 'No status' );
  Assert.AreEqual( 'R&D', oStatus.Caption );
  Assert.IsFalse( oStatus.ShowAccelChar );

end;

procedure TTestWatchGroupsFrame.Values_SixRowsAtTheFloatingSize;
begin

  // The IDE's font is larger than a new form's; the window it first floats is 376 by 479 with its frame
  FForm.Font.Size   := 10;
  FForm.ClientWidth := 360;
  FForm.ClientHeight := 440;
  FFrame.ShowRun( 'G', Rows( 8, 'v' ), '', False );
  Assert.IsTrue( ListView_GetCountPerPage( FList.Handle ) >= 6,
    'Rows that fit: ' + ListView_GetCountPerPage( FList.Handle ).ToString );

end;

function TTestWatchGroupsFrame.Rows( const ACount: Integer; const AValue: string ): TWatchRows;
begin

  SetLength( Result, ACount );
  for var iIndex := 0 to High( Result ) do
  begin
    Result[ iIndex ].Expression := 'S.' + ( iIndex + 1 ).ToString;
    Result[ iIndex ].Value := AValue + ( iIndex + 1 ).ToString;
  end;

end;

procedure TTestWatchGroupsFrame.ShowRun_KeepsRowAndPlace;
begin

  FFrame.ShowRun( 'G', Rows( 200, 'a' ), '', False );
  FList.ItemIndex   := 120;
  FList.Items[ 120 ].MakeVisible( False );
  var iTop          := ListView_GetTopIndex( FList.Handle );
  Assert.IsTrue( iTop > 0, 'The list did not scroll' );
  FFrame.ShowRun( 'G', Rows( 200, '' ), 'evaluating', True );
  FFrame.ShowRun( 'G', Rows( 200, 'b' ), '', False );
  Assert.AreEqual( 120, FList.ItemIndex );
  Assert.AreEqual( iTop, ListView_GetTopIndex( FList.Handle ) );
  Assert.AreEqual( 'b121', FList.Items[ 120 ].SubItems[ 0 ], False );
  Assert.AreEqual( 'b121', FValue.Text, False );

end;

procedure TTestWatchGroupsFrame.ShowRun_AnotherGroup;
begin

  FFrame.ShowRun( 'G', Rows( 3, 'a' ), '', False );
  FList.ItemIndex   := 2;
  FFrame.ShowRun( 'H', Rows( 2, 'b' ), '', False );
  Assert.AreEqual( 2, FList.Items.Count );
  Assert.AreEqual( 'S.2', FList.Items[ 1 ].Caption, False );
  Assert.AreEqual( 'b2', FList.Items[ 1 ].SubItems[ 0 ], False );
  Assert.AreEqual( '', FValue.Text, 'the row chosen has gone' );
  FFrame.ShowRun( 'G', Rows( 3, 'c' ), '', False );
  Assert.AreEqual( 'c3', FList.Items[ 2 ].SubItems[ 0 ], False );
  FFrame.ShowRun( '', nil, '', False );
  Assert.AreEqual( 0, FList.Items.Count );

end;

procedure TTestWatchGroupsFrame.LongValue_WholeInTheBox;
begin

  var rRows         := Rows( 2, 'a' );
  rRows[ 1 ].Value  := StringOfChar( 'x', 3000 ) + '!';
  FFrame.ShowRun( 'G', rRows, '', False );
  Assert.AreEqual( '', FValue.Text, 'no row chosen' );
  FList.ItemIndex   := 1;
  Assert.AreEqual( rRows[ 1 ].Value, FValue.Text, False );
  FList.ItemIndex   := 0;
  Assert.AreEqual( 'a1', FValue.Text, False );

end;

procedure TTestWatchGroupsFrame.EditForm_OpenedAgainKeepsTheStoredName;
begin

  var rTyped        := TWatchPropertyGroup.New( 'Place', [ 'Left' ] );
  var rStored       := TWatchPropertyGroup.New( 'Position', [ 'Left', 'Top' ] );
  var oForm         := TWatchGroupEditForm.CreateFor( rTyped, '', [ rStored ], 400, 300, nil );
  try
    Assert.AreEqual( 'New Property Group', oForm.Caption );
  finally
    oForm.Free;
  end;

  oForm             := TWatchGroupEditForm.CreateFor( rTyped, 'Position', [ rStored ], 400, 300, nil );
  try
    Assert.AreEqual( 'Modify Property Group', oForm.Caption );
    for var iIndex := 0 to oForm.ControlCount - 1 do
      if oForm.Controls[ iIndex ] is TEdit then TEdit( oForm.Controls[ iIndex ] ).Text := 'Position';
    ButtonOf( oForm, 'OK' ).Click;
    Assert.AreEqual( Integer( mrOk ), Integer( oForm.ModalResult ), 'the stored name taken back' );
  finally
    oForm.Free;
  end;

end;

procedure TTestWatchGroupsFrame.ShowGroups_KeepsTheChosenGroup;
var
  oGroups           : TListBox;
begin

  var rB            := TWatchPropertyGroup.New( 'B', [ 'P' ] );
  var rC            := TWatchPropertyGroup.New( 'C', [ 'P' ] );
  FFrame.ShowGroups( [ rB, rC ], 'B' );
  oGroups           := nil;
  for var iI := 0 to FFrame.ComponentCount - 1 do
    if FFrame.Components[ iI ] is TListBox then oGroups := FFrame.Components[ iI ] as TListBox;
  Assert.IsNotNull( oGroups, 'No list of groups' );
  Assert.AreEqual( 0, oGroups.ItemIndex );
  FFrame.ShowGroups( [ TWatchPropertyGroup.New( 'A', [ 'P' ] ), rB, rC ], '' );
  Assert.AreEqual( 1, oGroups.ItemIndex );
  FFrame.ShowGroups( [ TWatchPropertyGroup.New( 'A', [ 'P' ] ), rC ], '' );
  Assert.AreEqual( 'C', oGroups.Items[ oGroups.ItemIndex ], False );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestWatchGroupsFrame );

end.
