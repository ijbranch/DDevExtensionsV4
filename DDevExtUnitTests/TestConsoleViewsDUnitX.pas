{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestConsoleViewsDUnitX;

/// <summary>
/// The Console window's frame ( <c>ConsoleViews</c> ) on a window off the screen that never takes the focus: how adding output treats the
/// place and the selection of a user who reads back.
/// </summary>

interface

uses
  Winapi.Windows,
  Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.Graphics,
  DUnitX.TestFramework,
  ConsoleViews;

type
  /// <summary>The frame's output box.</summary>
  [TestFixture]
  TTestConsoleFrame = class
  private
    /// <summary>The window the frame sits on.</summary>
    FHost: HWND;
    /// <summary>The frame.</summary>
    FFrame: TConsoleFrame;
    /// <summary>Its output box.</summary>
    FOutput: TMemo;
    /// <summary>The first line in view.</summary>
    /// <returns>Its index, from 0.</returns>
    function FirstLine: Integer;
    /// <summary>The numbered lines from one number to another, each ended.</summary>
    /// <param name="AFrom">The first number.</param>
    /// <param name="ATo">The last.</param>
    /// <returns>The text: 10 characters a line.</returns>
    function Lines( const AFrom, ATo: Integer ): string;
  public
    /// <summary>Makes the window and the frame, with 200 lines shown.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frees them.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Proves a window left at its end follows the output: added text is there and its last line in view.
    /// </summary>
    [Test]
    procedure Append_AtTheEnd_Follows;
    /// <summary>Proves a user who scrolled back keeps the place while output arrives.</summary>
    [Test]
    procedure Append_ScrolledBack_KeepsThePlace;
    /// <summary>Proves selected text stays selected while output arrives, so it can be copied.</summary>
    [Test]
    procedure Append_Selected_KeepsTheSelection;
    /// <summary>Proves dropping the oldest text moves the place and the selection with the lines they are on, and
    /// leaves exactly the remaining text.</summary>
    [Test]
    procedure Append_Dropping_KeepsLinesAndSelection;
    /// <summary>Proves the command box holds what was typed and no more: an older command that starts with the typed text must
    /// not be completed into it, because Enter would then run that one.</summary>
    [Test]
    procedure Command_Typed_IsNotCompletedFromHistory;
    /// <summary>Proves every toolbar button is tall enough for its whole caption, and lies within the toolbar, in the font it
    /// starts with and in a larger one: the buttons were 7 pixels high, so only the top of a caption could be clicked.</summary>
    [Test]
    procedure ToolBar_Buttons_HoldTheirCaptions;
  end;

implementation

uses
  System.SysUtils, Winapi.Messages;

type
  /// <summary>The frame as a child of a plain window.</summary>
  THostedFrame      = class( TConsoleFrame )
  protected
    /// <summary>Names the window to sit on, which the toolbar needs while the frame is still being made.</summary>
    /// <param name="Params">The window's parameters.</param>
    procedure CreateParams( var Params: TCreateParams ); override;
  end;

var
  /// <summary>The window the next frame sits on.</summary>
  GHost             : HWND;

procedure THostedFrame.CreateParams( var Params: TCreateParams );
begin

  inherited CreateParams( Params );
  Params.WndParent  := GHost;

end;

/// <summary>The height of a line of text.</summary>
/// <param name="AFont">Its font.</param>
/// <returns>The height in pixels.</returns>
function TextHeightIn( const AFont: TFont ): Integer;
begin

  var oBitmap       := TBitmap.Create;
  try
    oBitmap.Canvas.Font := AFont;
    Result          := oBitmap.Canvas.TextHeight( 'Wg' );
  finally
    oBitmap.Free;
  end;

end;

{ TTestConsoleFrame }

procedure TTestConsoleFrame.Setup;
begin

  // Shown, off the screen and never active: the edit control scrolls its caret into view only in a shown window
  FHost             := CreateWindowEx( WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW, 'STATIC', '', WS_POPUP, -4000, 0, 800, 500, 0, 0,
    HInstance, nil );
  Assert.AreNotEqual( HWND( 0 ), FHost, 'No host window' );
  GHost             := FHost;
  ShowWindow( FHost, SW_SHOWNA );
  FFrame            := THostedFrame.Create( nil );
  FFrame.SetBounds( 0, 0, 800, 500 );
  for var iI := 0 to FFrame.ControlCount - 1 do
    if FFrame.Controls[ iI ] is TMemo then FOutput := FFrame.Controls[ iI ] as TMemo;
  Assert.IsNotNull( FOutput, 'No output box' );
  FOutput.HandleNeeded;
  ShowWindow( FFrame.Handle, SW_SHOWNA );
  FFrame.SetOutput( Lines( 1, 200 ) );

end;

procedure TTestConsoleFrame.TearDown;
begin

  FOutput           := nil;
  FreeAndNil( FFrame );
  if FHost <> 0 then DestroyWindow( FHost );
  FHost             := 0;
  GHost             := 0;

end;

function TTestConsoleFrame.FirstLine: Integer;
begin

  Result            := FOutput.Perform( EM_GETFIRSTVISIBLELINE, 0, 0 );

end;

function TTestConsoleFrame.Lines( const AFrom, ATo: Integer ): string;
begin

  Result            := '';
  for var iI := AFrom to ATo do
    Result          := Result + Format( 'L%.7d', [ iI ] ) + sLineBreak;

end;

procedure TTestConsoleFrame.Command_Typed_IsNotCompletedFromHistory;
begin

  var oCommand      : TComboBox := nil;
  for var iI := 0 to FFrame.ControlCount - 1 do
    if FFrame.Controls[ iI ] is TComboBox then oCommand := FFrame.Controls[ iI ] as TComboBox;
  Assert.IsNotNull( oCommand, 'No command box' );
  oCommand.HandleNeeded;
  oCommand.Items.Add( 'git reset --hard' );
  var hEdit         := GetWindow( oCommand.Handle, GW_CHILD );
  Assert.AreNotEqual( HWND( 0 ), hEdit, 'No edit part' );
  for var cChar in 'git reset' do
    SendMessage( hEdit, WM_CHAR, Ord( cChar ), 0 );
  Assert.AreEqual( 'git reset', oCommand.Text, False );

end;

procedure TTestConsoleFrame.ToolBar_Buttons_HoldTheirCaptions;
begin

  var oToolBar      : TToolBar := nil;
  for var iI := 0 to FFrame.ControlCount - 1 do
    if FFrame.Controls[ iI ] is TToolBar then oToolBar := FFrame.Controls[ iI ] as TToolBar;
  Assert.IsNotNull( oToolBar, 'No toolbar' );
  for var iHeight in [ FFrame.Font.Height, -24 ] do
  begin
    FFrame.Font.Height := iHeight;
    oToolBar.HandleNeeded;
    var iText       := TextHeightIn( oToolBar.Font );
    Assert.AreEqual( 6, oToolBar.ButtonCount );
    for var iI := 0 to oToolBar.ButtonCount - 1 do
    begin
      var oButton   := oToolBar.Buttons[ iI ];
      Assert.IsTrue( oButton.Height >= iText, Format( 'Font %d: %s is %d high, its caption %d',
        [ iHeight, oButton.Caption, oButton.Height, iText ] ) );
      Assert.IsTrue( oButton.BoundsRect.Bottom <= oToolBar.ClientHeight, Format( 'Font %d: %s ends at %d, the toolbar at %d',
        [ iHeight, oButton.Caption, oButton.BoundsRect.Bottom, oToolBar.ClientHeight ] ) );
    end;
  end;

end;

procedure TTestConsoleFrame.Append_AtTheEnd_Follows;
begin

  var iBefore       := FirstLine;
  Assert.IsTrue( iBefore > 100, 'The frame does not start at its end: ' + iBefore.ToString );
  FFrame.AppendOutput( Lines( 201, 250 ), 0 );
  Assert.AreEqual( Lines( 1, 250 ), FOutput.Text, False );
  Assert.AreEqual( iBefore + 50, FirstLine );

end;

procedure TTestConsoleFrame.Append_ScrolledBack_KeepsThePlace;
begin

  FOutput.Perform( EM_LINESCROLL, 0, LPARAM( 40 - FirstLine ) );
  Assert.AreEqual( 40, FirstLine );
  FFrame.AppendOutput( Lines( 201, 250 ), 0 );
  Assert.AreEqual( Lines( 1, 250 ), FOutput.Text, False );
  Assert.AreEqual( 40, FirstLine );

end;

procedure TTestConsoleFrame.Append_Selected_KeepsTheSelection;
begin

  var iFirst        := FirstLine;
  FOutput.SelStart  := 1950;
  FOutput.SelLength := 8;
  FFrame.AppendOutput( Lines( 201, 250 ), 0 );
  Assert.AreEqual( 'L0000196', FOutput.SelText, False );
  Assert.AreEqual( iFirst, FirstLine );

end;

procedure TTestConsoleFrame.Append_Dropping_KeepsLinesAndSelection;
begin

  FOutput.Perform( EM_LINESCROLL, 0, LPARAM( 120 - FirstLine ) );
  FOutput.Perform( EM_SETSEL, 1250, 1258 );
  FFrame.AppendOutput( Lines( 201, 210 ), 1000 );
  Assert.AreEqual( Lines( 101, 210 ), FOutput.Text, False );
  Assert.AreEqual( 20, FirstLine );
  Assert.AreEqual( 'L0000126', FOutput.SelText, False );
  // At the end, it still follows
  FOutput.SelLength := 0;
  FFrame.SetOutput( Lines( 1, 200 ) );
  var iFirst        := FirstLine;
  FFrame.AppendOutput( Lines( 201, 210 ), 1000 );
  Assert.AreEqual( iFirst - 90, FirstLine );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestConsoleFrame );

end.
