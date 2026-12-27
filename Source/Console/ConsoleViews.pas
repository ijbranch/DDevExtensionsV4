{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's ConsoleIDE, by Jeremy North ( JED Software ).  *}
{* Written anew for Plus Pack ( PP.ConsoleViews, 1.10.8 ), a later project,   *}
{* and moved here in 4.12.5; no code of XE Plus Pack's is used.               *}
{*                                                                            *}
{******************************************************************************}

unit ConsoleViews;

/// <summary>
/// The Console window's frame: a toolbar, the output and a command box.  Free of the IDE: it shows what it is given
/// and hands every command to its presenter ( the feature ), which owns the shell.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ComCtrls,
  ConsoleCore, GuideForms;

type
  /// <summary>What the Console frame asks of the feature that owns the shell.</summary>
  IConsolePresenter = interface
    ['{6B0D9F52-1E5C-4C7B-9A43-2F7D0E1A8C51}']
    /// <summary>Starts the shell, when it is not running.</summary>
    procedure StartConsole;
    /// <summary>Stops the shell and what it is running.</summary>
    procedure StopConsole;
    /// <summary>Runs a typed command.</summary>
    /// <param name="ALine">The command.</param>
    /// <exception cref="EConsoleError">The shell cannot be started, or the command is refused ( a character the code page
    /// cannot carry, or the shell has not read the commands already sent ).</exception>
    procedure RunCommand( const ALine: string );
    /// <summary>Clears the output.</summary>
    procedure ClearConsole;
    /// <summary>Opens Explorer at the shell's current folder.</summary>
    procedure OpenFolder;
    /// <summary>Opens the Console's options page.</summary>
    procedure ShowOptions;
    /// <summary>The frame is being destroyed; the presenter drops its reference.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameDestroyed( const AFrame: TObject );
  end;

  /// <summary>The Console window: Start, Stop, Clear, Copy, Folder and Options on a toolbar, the shell's output below
  /// it, and the command box at the bottom ( Enter runs; the drop-down holds the history ).  Controls are made in code;
  /// the form file holds only the frame.</summary>
  TConsoleFrame     = class( TGuideFrame )
  private
    /// <summary>The feature; nil until attached and after detaching.</summary>
    FPresenter: IConsolePresenter;
    /// <summary>The buttons.</summary>
    FToolBar: TToolBar;
    /// <summary>Starts the shell.</summary>
    FStartButton: TToolButton;
    /// <summary>Stops the shell.</summary>
    FStopButton: TToolButton;
    /// <summary>What the shell is doing.</summary>
    FStatusLabel: TLabel;
    /// <summary>The shell's output.</summary>
    FOutput: TMemo;
    /// <summary>The command box.</summary>
    FCommand: TComboBox;
    /// <summary>Makes a toolbar button.</summary>
    /// <param name="ACaption">Its caption.</param>
    /// <param name="AHint">Its hint.</param>
    /// <param name="AOnClick">What it does.</param>
    /// <returns>The button.</returns>
    function AddButton( const ACaption, AHint: string; const AOnClick: TNotifyEvent ): TToolButton;
    /// <summary>Starts the shell.</summary>
    /// <param name="Sender">The button.</param>
    procedure StartClick( Sender: TObject );
    /// <summary>Stops the shell.</summary>
    /// <param name="Sender">The button.</param>
    procedure StopClick( Sender: TObject );
    /// <summary>Clears the output.</summary>
    /// <param name="Sender">The button.</param>
    procedure ClearClick( Sender: TObject );
    /// <summary>Copies the selected output, or all of it when nothing is selected.</summary>
    /// <param name="Sender">The button.</param>
    procedure CopyClick( Sender: TObject );
    /// <summary>Opens Explorer at the shell's folder.</summary>
    /// <param name="Sender">The button.</param>
    procedure FolderClick( Sender: TObject );
    /// <summary>Opens the options page.</summary>
    /// <param name="Sender">The button.</param>
    procedure OptionsClick( Sender: TObject );
    /// <summary>Runs the command on Enter.</summary>
    /// <param name="Sender">The command box.</param>
    /// <param name="Key">The key; cleared for Enter, so no beep follows.</param>
    procedure CommandKeyPress( Sender: TObject; var Key: Char );
    /// <summary>Scrolls the output to its end.</summary>
    procedure ScrollToEnd;
    /// <summary>Whether the window follows the output: its last line is in view and nothing is selected.</summary>
    /// <returns>False while the user reads back or has selected text.</returns>
    function FollowsOutput: Boolean;
  public
    /// <summary>Creates the frame and its controls.</summary>
    /// <param name="AOwner">The owner.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Tells the presenter the frame is going.</summary>
    destructor Destroy; override;
    /// <summary>Connects the frame to its presenter.</summary>
    /// <param name="APresenter">The feature.</param>
    procedure Attach( const APresenter: IConsolePresenter );
    /// <summary>Disconnects it, so no click reaches a presenter that has shut down.</summary>
    procedure Detach;
    /// <summary>Applies the font and colours.</summary>
    /// <param name="ASettings">The settings.</param>
    procedure ApplySettings( const ASettings: TConsoleSettings );
    /// <summary>Replaces the whole output, and scrolls to its end.</summary>
    /// <param name="AText">The text.</param>
    procedure SetOutput( const AText: string );
    /// <summary>Adds output at the end and scrolls to it, unless the user has scrolled back or selected text: then both
    /// the place and the selection stay.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="ADropped">How many characters to drop from the start once the text is added.</param>
    procedure AppendOutput( const AText: string; const ADropped: Integer );
    /// <summary>Shows whether the shell runs, and what it is.</summary>
    /// <param name="ARunning">The shell runs.</param>
    /// <param name="AStatus">One line about it.</param>
    procedure ShowState( const ARunning: Boolean; const AStatus: string );
    /// <summary>Fills the command box's drop-down.</summary>
    /// <param name="AItems">The history, newest first.</param>
    procedure ShowHistory( const AItems: TArray<string> );
    /// <summary>Puts the focus in the command box.</summary>
    procedure FocusCommand;
  end;

implementation

{$R *.dfm}

uses
  System.Math,
  Winapi.Windows, Winapi.Messages,
  Vcl.Clipbrd;

{ TConsoleFrame }

constructor TConsoleFrame.Create( AOwner: TComponent );
begin

  inherited Create( AOwner );
  FToolBar          := TToolBar.Create( Self );
  FToolBar.Parent   := Self;
  FToolBar.Align    := alTop;
  // Not List with AllowTextButtons: without pictures that made the buttons 7 pixels high
  FToolBar.ShowCaptions := True;
  FToolBar.AutoSize := True;
  FToolBar.ShowHint := True;
  FStartButton      := AddButton( 'Start', 'Start the shell', StartClick );
  FStopButton       := AddButton( 'Stop', 'Stop the shell and everything it is running', StopClick );
  AddButton( 'Clear', 'Clear the output', ClearClick );
  AddButton( 'Copy', 'Copy the selected output, or all of it', CopyClick );
  AddButton( 'Folder', 'Open Explorer at the console''s current folder', FolderClick );
  AddButton( 'Options', 'Choose the shell, the font and the colours', OptionsClick );

  FStatusLabel      := TLabel.Create( Self );
  FStatusLabel.Parent := Self;
  // Below the toolbar: of two controls aligned to the top, the one placed higher comes first, and both start at 0
  FStatusLabel.Top  := FToolBar.BoundsRect.Bottom;
  FStatusLabel.Align := alTop;
  FStatusLabel.AlignWithMargins := True;
  FStatusLabel.EllipsisPosition := epPathEllipsis;

  FCommand          := TComboBox.Create( Self );
  FCommand.Parent   := Self;
  FCommand.Align    := alBottom;
  FCommand.AlignWithMargins := True;
  FCommand.Style    := csDropDown;
  // Enter runs what was typed: completion would turn "git reset" into an older "git reset --hard"
  FCommand.AutoComplete := False;
  FCommand.TextHint := 'Type a command and press Enter';
  FCommand.OnKeyPress := CommandKeyPress;

  FOutput           := TMemo.Create( Self );
  FOutput.Parent    := Self;
  FOutput.Align     := alClient;
  FOutput.ReadOnly  := True;
  FOutput.WordWrap  := False;
  FOutput.ScrollBars := ssBoth;
  FOutput.MaxLength := 0;
  // The user's colours, not the IDE theme's
  FOutput.StyleElements := [ seBorder ];
  ShowState( False, 'Not started' );

end;

destructor TConsoleFrame.Destroy;
begin

  if FPresenter <> nil then FPresenter.FrameDestroyed( Self );
  FPresenter        := nil;
  inherited Destroy;

end;

function TConsoleFrame.AddButton( const ACaption, AHint: string; const AOnClick: TNotifyEvent ): TToolButton;
begin

  Result            := TToolButton.Create( Self );
  // Placed after the last button before it joins the toolbar, which orders its buttons by their left edges
  if FToolBar.ButtonCount > 0 then Result.Left := FToolBar.Buttons[ FToolBar.ButtonCount - 1 ].BoundsRect.Right;
  Result.Parent     := FToolBar;
  // Named, so the IDE automation can press it ( every caption is one word )
  Result.Name       := 'btn' + ACaption;
  Result.Caption    := ACaption;
  Result.Hint       := AHint;
  Result.AutoSize   := True;
  Result.OnClick    := AOnClick;

end;

procedure TConsoleFrame.Attach( const APresenter: IConsolePresenter );
begin

  FPresenter        := APresenter;

end;

procedure TConsoleFrame.Detach;
begin

  FPresenter        := nil;

end;

procedure TConsoleFrame.ApplySettings( const ASettings: TConsoleSettings );
begin

  FOutput.Font.Name := ASettings.FontName;
  FOutput.Font.Size := ASettings.FontSize;
  FOutput.Font.Color := ASettings.TextColor;
  FOutput.Color     := ASettings.BackColor;
  FCommand.Font.Name := ASettings.FontName;
  FCommand.Font.Size := ASettings.FontSize;

end;

procedure TConsoleFrame.ScrollToEnd;
begin

  FOutput.SelStart  := FOutput.GetTextLen;
  FOutput.SelLength := 0;
  // Not EM_SCROLLCARET: a box in a hidden window ignores it, and would no longer follow once shown
  FOutput.Perform( WM_VSCROLL, SB_BOTTOM, 0 );

end;

procedure TConsoleFrame.SetOutput( const AText: string );
begin

  FOutput.Lines.BeginUpdate;
  try
    FOutput.Text    := AText;
  finally
    FOutput.Lines.EndUpdate;
  end;
  ScrollToEnd;

end;

function TConsoleFrame.FollowsOutput: Boolean;
begin

  if FOutput.SelLength > 0 then Exit( False );
  var rScroll       := Default( TScrollInfo );
  rScroll.cbSize    := SizeOf( rScroll );
  rScroll.fMask     := SIF_RANGE or SIF_PAGE or SIF_POS;
  // No scroll range yet: everything is in view
  Result            := not GetScrollInfo( FOutput.Handle, SB_VERT, rScroll ) or
    ( rScroll.nPos + Integer( rScroll.nPage ) > rScroll.nMax );

end;

procedure TConsoleFrame.AppendOutput( const AText: string; const ADropped: Integer );
begin

  if AText = '' then Exit;
  var bFollow       := FollowsOutput;
  var iSelStart     := FOutput.SelStart;
  var iSelEnd       := iSelStart + FOutput.SelLength;
  var iFirstLine    := FOutput.Perform( EM_GETFIRSTVISIBLELINE, 0, 0 );
  // Adding text moves the caret to it and scrolls there; a window that stays where it is does not show that
  var bHold         := not bFollow or ( ADropped > 0 );
  if bHold then FOutput.Lines.BeginUpdate;
  try
    FOutput.SelStart := FOutput.GetTextLen;
    FOutput.SelLength := 0;
    FOutput.SelText := AText;
    if ADropped > 0 then
    begin
      Dec( iFirstLine, FOutput.Perform( EM_LINEFROMCHAR, WPARAM( ADropped ), 0 ) );
      FOutput.SelStart := 0;
      FOutput.SelLength := ADropped;
      FOutput.SelText := '';
    end;
    if bFollow then
      ScrollToEnd
    else
    begin
      FOutput.Perform( EM_SETSEL, WPARAM( Max( iSelStart - ADropped, 0 ) ), LPARAM( Max( iSelEnd - ADropped, 0 ) ) );
      FOutput.Perform( EM_LINESCROLL, 0, LPARAM( Max( iFirstLine, 0 ) - FOutput.Perform( EM_GETFIRSTVISIBLELINE, 0, 0 ) ) );
    end;
  finally
    if bHold then
    begin
      FOutput.Lines.EndUpdate;
      // The scroll bars too: they were not drawn meanwhile
      RedrawWindow( FOutput.Handle, nil, 0, RDW_INVALIDATE or RDW_ERASE or RDW_FRAME );
    end;
  end;

end;

procedure TConsoleFrame.ShowState( const ARunning: Boolean; const AStatus: string );
begin

  FStartButton.Enabled := not ARunning;
  FStopButton.Enabled := ARunning;
  FStatusLabel.Caption := AStatus;

end;

procedure TConsoleFrame.ShowHistory( const AItems: TArray<string> );
begin

  var sText         := FCommand.Text;
  FCommand.Items.BeginUpdate;
  try
    FCommand.Items.Clear;
    FCommand.Items.AddStrings( AItems );
  finally
    FCommand.Items.EndUpdate;
  end;
  FCommand.Text     := sText;

end;

procedure TConsoleFrame.FocusCommand;
begin

  if FCommand.CanFocus then FCommand.SetFocus;

end;

procedure TConsoleFrame.StartClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.StartConsole;

end;

procedure TConsoleFrame.StopClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.StopConsole;

end;

procedure TConsoleFrame.ClearClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.ClearConsole;

end;

procedure TConsoleFrame.CopyClick( Sender: TObject );
begin

  if FOutput.SelLength > 0 then
    FOutput.CopyToClipboard
  else
    Clipboard.AsText := FOutput.Text;

end;

procedure TConsoleFrame.FolderClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.OpenFolder;

end;

procedure TConsoleFrame.OptionsClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.ShowOptions;

end;

procedure TConsoleFrame.CommandKeyPress( Sender: TObject; var Key: Char );
begin

  if Key <> #13 then Exit;
  Key               := #0;
  if FCommand.DroppedDown then FCommand.DroppedDown := False;
  var sLine         := FCommand.Text;
  // Cleared only once the command was taken: one refused stays in the box to be corrected
  if FPresenter <> nil then FPresenter.RunCommand( sLine );
  FCommand.Text     := '';

end;

end.
