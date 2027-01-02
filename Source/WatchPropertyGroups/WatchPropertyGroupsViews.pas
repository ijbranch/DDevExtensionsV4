{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Watch Property Groups, by Jeremy North         *}
{* ( JED Software ).  Written anew for Plus Pack                              *}
{* ( PP.WatchPropertyGroupsViews, 1.8.8 ), a later project, and moved here in *}
{* 4.10.4; no code of XE Plus Pack's is used.                                 *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Watch Property Groups window's frame and the Modify Property Group dialog.  Plain VCL: the feature unit
/// ( <c>WatchPropertyGroups</c> ) puts the frame in an IDE dockable form and does everything that needs the IDE.  Both
/// are laid out from their font, measured, so nothing is clipped in the IDE's font: the frame again whenever its font
/// changes ( the IDE gives the dockable form its own once the frame is in it ).
/// </summary>
unit WatchPropertyGroupsViews;

interface

uses
  System.Classes, System.SysUtils, System.UITypes,
  Winapi.Messages,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs,
  WatchPropertyGroupsCore, GuideForms, ThemedDialogs;

type
  /// <summary>Themes a form as the IDE is themed.</summary>
  TWatchFormThemer  = TFormThemer;

  /// <summary>What the frame asks of the feature behind it.</summary>
  IWatchGroupsPresenter = interface
    ['{7C2E9B14-5A3D-4E61-B8F0-91D46A2C3E58}']
    /// <summary>Shows a group's values: evaluates it on an object.</summary>
    /// <param name="AObject">The object box's text; blank means <c>Self</c>.</param>
    /// <param name="AIndex">The group's index in the list.</param>
    procedure ShowGroup( const AObject: string; const AIndex: Integer );
    /// <summary>Opens the Modify Property Group dialog for a new group.</summary>
    procedure NewGroup;
    /// <summary>Opens the Modify Property Group dialog on a group.</summary>
    /// <param name="AIndex">The group's index in the list.</param>
    procedure EditGroup( const AIndex: Integer );
    /// <summary>Deletes a group; the frame has already asked the user.</summary>
    /// <param name="AName">The group's name, as the user was asked: the list can have changed behind the question.
    /// Nothing happens when no group has it any more.</param>
    procedure DeleteGroup( const AName: string );
    /// <summary>Evaluates the group shown again.</summary>
    procedure RefreshValues;
    /// <summary>A frame is being destroyed ( with its window ): the feature lets go of it when it is the frame it
    /// holds.</summary>
    /// <param name="AFrame">The frame being destroyed.</param>
    procedure FrameDestroyed( const AFrame: TObject );
  end;

  /// <summary>The Watch Property Groups window: an object box, the groups with Show, New, Edit and Delete, and the
  /// values of the group shown, one row per property, with Refresh.  Its controls are made in code; the form file
  /// holds only the frame.</summary>
  TWatchPropertyGroupsFrame = class( TGuideFrame )
  private
    /// <summary>The feature behind the frame; nil when detached.</summary>
    FPresenter: IWatchGroupsPresenter;
    /// <summary>Themes the frame's message boxes; nil for none.</summary>
    FThemer: TWatchFormThemer;
    /// <summary>The panel holding the object box.</summary>
    pnlObject: TPanel;
    /// <summary>The object box's caption.</summary>
    lblObject: TLabel;
    /// <summary>The object box.</summary>
    edtObject: TEdit;
    /// <summary>The panel holding the groups and their buttons.</summary>
    pnlGroups: TPanel;
    /// <summary>The column of the groups' buttons.</summary>
    pnlButtons: TPanel;
    /// <summary>The groups, by name, in the presenter's order.</summary>
    lstGroups: TListBox;
    /// <summary>Shows the chosen group.</summary>
    btnShow: TBitBtn;
    /// <summary>Opens the Modify Property Group dialog for a new group.</summary>
    btnNew: TBitBtn;
    /// <summary>Opens the Modify Property Group dialog on the chosen group.</summary>
    btnEdit: TBitBtn;
    /// <summary>Deletes the chosen group.</summary>
    btnDelete: TBitBtn;
    /// <summary>The panel holding the status and Refresh.</summary>
    pnlStatus: TPanel;
    /// <summary>Evaluates the group shown again.</summary>
    btnRefresh: TBitBtn;
    /// <summary>The group shown and the run's status.</summary>
    lblStatus: TLabel;
    /// <summary>The values, one row per property: Expression and Value.</summary>
    lvValues: TListView;
    /// <summary>The whole value of the chosen row: the list shows only the first 259 characters of one.</summary>
    mmoValue: TMemo;
    /// <summary>The rows listed.</summary>
    FRows: TWatchRows;
    /// <summary>Makes a button in the groups' button column.</summary>
    /// <param name="ACaption">Its caption.</param>
    /// <param name="AOnClick">Its handler.</param>
    /// <returns>The button.</returns>
    function AddButton( const ACaption: string; const AOnClick: TNotifyEvent ): TBitBtn;
    /// <summary>Makes the controls.</summary>
    procedure BuildControls;
    /// <summary>Sizes and places the controls from the frame's font, measured, so no caption is clipped.</summary>
    procedure ArrangeForFont;
    /// <summary>Gives the status panel the height its text needs at the width it has: one line for a group's
    /// name, up to four for a message, and never less than the Refresh button.</summary>
    procedure ArrangeStatus;
    /// <summary>Lays the controls out again when the frame's font changes.</summary>
    /// <param name="Message">The message.</param>
    procedure CMFontChanged( var Message: TMessage ); message CM_FONTCHANGED;
  protected
    /// <summary>Fits the status panel again: a new width wraps its text differently.</summary>
    procedure Resize; override;
  private
    /// <summary>Puts the chosen row's whole value into its box.</summary>
    procedure ShowChosenValue;
    /// <summary>Shows the value of the row chosen.</summary>
    /// <param name="Sender">The list.</param>
    /// <param name="Item">The row.</param>
    /// <param name="Selected">True when it was chosen, False when it was left.</param>
    procedure ValueSelected( Sender: TObject; Item: TListItem; Selected: Boolean );
    /// <summary>Shows a message box, themed when a themer is set.</summary>
    /// <param name="AText">The message.</param>
    /// <param name="AType">Its kind.</param>
    /// <param name="AButtons">Its buttons.</param>
    /// <param name="ADefault">The default button.</param>
    /// <returns>The button chosen.</returns>
    function Ask( const AText: string; const AType: TMsgDlgType; const AButtons: TMsgDlgButtons;
      const ADefault: TMsgDlgBtn ): TModalResult;
    /// <summary>The chosen group's index, after telling the user when none is chosen.</summary>
    /// <param name="AIndex">The index.</param>
    /// <returns>True when a group is chosen and the frame is attached.</returns>
    function ChosenGroup( out AIndex: Integer ): Boolean;
    /// <summary>Shows the chosen group.</summary>
    /// <param name="Sender">The button or list.</param>
    procedure ShowClick( Sender: TObject );
    /// <summary>Opens the Modify Property Group dialog for a new group.</summary>
    /// <param name="Sender">The button.</param>
    procedure NewClick( Sender: TObject );
    /// <summary>Opens the Modify Property Group dialog on the chosen group.</summary>
    /// <param name="Sender">The button.</param>
    procedure EditClick( Sender: TObject );
    /// <summary>Asks, then deletes the chosen group.</summary>
    /// <param name="Sender">The button.</param>
    procedure DeleteClick( Sender: TObject );
    /// <summary>Evaluates the group shown again.</summary>
    /// <param name="Sender">The button.</param>
    procedure RefreshClick( Sender: TObject );
    /// <summary>Enter in the object box or the group list shows the chosen group.</summary>
    /// <param name="Sender">The control.</param>
    /// <param name="Key">The key.</param>
    /// <param name="Shift">The shift state.</param>
    procedure ShowKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
    /// <summary>Reads the object box.</summary>
    /// <returns>Its text.</returns>
    function GetObjectText: string;
    /// <summary>Writes the object box.</summary>
    /// <param name="AValue">The text.</param>
    procedure SetObjectText( const AValue: string );
  public
    /// <summary>Creates the frame and its controls.</summary>
    /// <param name="AOwner">The owner ( the window's form ).</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Tells the presenter, if attached, that the frame goes.</summary>
    destructor Destroy; override;
    /// <summary>Connects the frame to the feature.</summary>
    /// <param name="APresenter">The feature.</param>
    /// <param name="AThemer">Themes the frame's message boxes; nil for none.</param>
    procedure Attach( const APresenter: IWatchGroupsPresenter; const AThemer: TWatchFormThemer );
    /// <summary>Disconnects the frame: its buttons then do nothing ( the feature has shut down ).</summary>
    procedure Detach;
    /// <summary>Puts the cursor in the object box, when it can take it.</summary>
    procedure FocusObject;
    /// <summary>Lists the groups and chooses one.</summary>
    /// <param name="AGroups">The groups.</param>
    /// <param name="ASelect">The name of the group to choose; empty keeps the choice, by position when its group has
    /// gone.</param>
    procedure ShowGroups( const AGroups: TWatchPropertyGroups; const ASelect: string );
    /// <summary>Shows the group evaluated and its values.  Rows already listed are changed in place, so the row chosen
    /// and the place scrolled to stay through a step.</summary>
    /// <param name="AGroupName">The group's name; empty when none is shown.</param>
    /// <param name="ARows">The rows.</param>
    /// <param name="AStatus">The run's status; empty when the values are current.</param>
    /// <param name="ABusy">True while the run evaluates: Show and Refresh are turned off, so a click the debugger's
    /// message loop lets through does nothing.</param>
    procedure ShowRun( const AGroupName: string; const ARows: TWatchRows; const AStatus: string;
      const ABusy: Boolean );
    /// <summary>The object box's text.</summary>
    property ObjectText: string read GetObjectText write SetObjectText;
  end;

  /// <summary>The Modify Property Group dialog: a group's name and its property names, one per line.  OK checks the
  /// name ( <c>GroupNameProblem</c> ) and that at least one property is given ( <c>PropertyLinesProblem</c> ).
  /// </summary>
  TWatchGroupEditForm = class( TGuideForm )
  private
    /// <summary>The name box's caption.</summary>
    lblName: TLabel;
    /// <summary>The name box.</summary>
    edtName: TEdit;
    /// <summary>The property names' caption, wrapped to the dialog's width.</summary>
    lblProperties: TLabel;
    /// <summary>The property names, one per line.</summary>
    mmoProperties: TMemo;
    /// <summary>Checks and accepts.</summary>
    btnOk: TBitBtn;
    /// <summary>Closes without saving.</summary>
    btnCancel: TBitBtn;
    /// <summary>The group's name before the edit; empty for a new group.</summary>
    FOriginalName: string;
    /// <summary>The groups as they are, for the name check.</summary>
    FGroups: TWatchPropertyGroups;
    /// <summary>Themes the dialog's message boxes; nil for none.</summary>
    FThemer: TWatchFormThemer;
    /// <summary>A button's width, measured for the longer of OK and Cancel.</summary>
    FButtonWidth: Integer;
    /// <summary>A button's height, measured.</summary>
    FButtonHeight: Integer;
    /// <summary>Places the controls for the dialog's client size.</summary>
    procedure Arrange;
    /// <summary>Places the controls again when the dialog is resized.</summary>
    /// <param name="Sender">The dialog.</param>
    procedure FormResize( Sender: TObject );
    /// <summary>Esc cancels from any control.</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="Key">The key; cleared when it is taken.</param>
    /// <param name="Shift">The modifier keys.</param>
    procedure FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
    /// <summary>Checks the entries and closes with OK, or says what is wrong.</summary>
    /// <param name="Sender">The OK button.</param>
    procedure OkClick( Sender: TObject );
    /// <summary>Says what is wrong, themed when a themer is set.</summary>
    /// <param name="AText">The problem.</param>
    procedure Warn( const AText: string );
  public
    /// <summary>Makes the dialog.</summary>
    /// <param name="AGroup">The group the boxes start with; a blank one for a new group.</param>
    /// <param name="AOriginalName">The stored name of the group edited, which it may keep; empty for a new group.</param>
    /// <param name="AGroups">The groups as they are.</param>
    /// <param name="AWidth">The client width; raised to what the font needs.</param>
    /// <param name="AHeight">The client height; raised to what the font needs.</param>
    /// <param name="AThemer">Themes the dialog's message boxes; nil for none.</param>
    constructor CreateFor( const AGroup: TWatchPropertyGroup; const AOriginalName: string;
      const AGroups: TWatchPropertyGroups; const AWidth, AHeight: Integer; const AThemer: TWatchFormThemer );
    /// <summary>Shows the dialog modally.</summary>
    /// <param name="AGroup">In: the group the boxes start with.  Out: the group as entered, when OK is chosen.</param>
    /// <param name="AOriginalName">The stored name of the group edited, which it may keep; empty for a new group.</param>
    /// <param name="AGroups">The groups as they are.</param>
    /// <param name="AWidth">In: the client width to open at.  Out: the width it was closed at.</param>
    /// <param name="AHeight">In: the client height to open at.  Out: the height it was closed at.</param>
    /// <param name="AThemer">Themes the dialog; nil for none.</param>
    /// <returns>True when OK was chosen.</returns>
    class function Execute( var AGroup: TWatchPropertyGroup; const AOriginalName: string;
      const AGroups: TWatchPropertyGroups; var AWidth, AHeight: Integer; const AThemer: TWatchFormThemer ): Boolean;
      static;
  end;

/// <summary>Shows a message box, themed when a themer is given.</summary>
/// <param name="AText">The message.</param>
/// <param name="AType">Its kind.</param>
/// <param name="AButtons">Its buttons.</param>
/// <param name="ADefault">The default button.</param>
/// <param name="AThemer">Themes the box; nil for none.</param>
/// <returns>The button chosen.</returns>
function WatchMessageBox( const AText: string; const AType: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const ADefault: TMsgDlgBtn; const AThemer: TWatchFormThemer ): TModalResult;

implementation

{$R *.dfm}

uses
  System.Math, System.Types,
  Winapi.Windows,
  Vcl.Graphics, Vcl.Menus;

const
  /// <summary>The margin around the controls.</summary>
  cMargin           = 8;
  /// <summary>The gap between neighbouring controls.</summary>
  cGap              = 6;
  /// <summary>The narrowest a button is made.</summary>
  cMinButtonWidth   = 75;
  /// <summary>The window's caption, for its message boxes.</summary>
  cWindowCaption    = 'Watch Property Groups';
  /// <summary>The status while no group is shown.</summary>
  cNothingShown     = 'Choose a group and Show it while the debugger is paused.';

/// <summary>Measures captions in a font.</summary>
/// <param name="AFont">The font.</param>
/// <param name="ACaptions">The captions; accelerator marks are left out.</param>
/// <param name="ALineHeight">The height of a line of text.</param>
/// <returns>The widest caption's width, in pixels.</returns>
function MeasureCaptions( const AFont: TFont; const ACaptions: array of string; out ALineHeight: Integer ): Integer;
begin

  var oBitmap       := TBitmap.Create;
  try
    oBitmap.Canvas.Font.Assign( AFont );
    ALineHeight     := oBitmap.Canvas.TextHeight( 'Wg' );
    Result          := 0;
    for var sCaption in ACaptions do
      Result        := Max( Result, oBitmap.Canvas.TextWidth( StripHotkey( sCaption ) ) );
  finally
    oBitmap.Free;
  end;

end;

function WatchMessageBox( const AText: string; const AType: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const ADefault: TMsgDlgBtn; const AThemer: TWatchFormThemer ): TModalResult;
begin

  Result            := ShowThemedBox( cWindowCaption, AText, AType, AButtons, ADefault, AThemer );

end;

{ TWatchPropertyGroupsFrame }

constructor TWatchPropertyGroupsFrame.Create( AOwner: TComponent );
begin

  inherited Create( AOwner );
  BuildControls;
  ArrangeForFont;

end;

destructor TWatchPropertyGroupsFrame.Destroy;
begin

  // Last use of the presenter: it may let go of its reference to this frame
  var intfPresenter := FPresenter;
  FPresenter        := nil;
  FThemer           := nil;
  if intfPresenter <> nil then intfPresenter.FrameDestroyed( Self );
  inherited Destroy;

end;

function TWatchPropertyGroupsFrame.AddButton( const ACaption: string; const AOnClick: TNotifyEvent ): TBitBtn;
begin

  Result            := TBitBtn.Create( Self );
  Result.Parent     := pnlButtons;
  Result.Caption    := ACaption;
  Result.OnClick    := AOnClick;

end;

procedure TWatchPropertyGroupsFrame.BuildControls;
begin

  // The object box, along the top
  pnlObject         := TPanel.Create( Self );
  pnlObject.Parent  := Self;
  pnlObject.Align   := alTop;
  pnlObject.BevelOuter := bvNone;
  pnlObject.Top     := 0;
  lblObject         := TLabel.Create( Self );
  lblObject.Parent  := pnlObject;
  lblObject.AutoSize := True;
  lblObject.Caption := '&Object:';
  edtObject         := TEdit.Create( Self );
  edtObject.Parent  := pnlObject;
  edtObject.Anchors := [ akLeft, akTop, akRight ];
  edtObject.TextHint := cDefaultWatchObject;
  edtObject.Hint    := 'The object whose properties are shown; blank means Self';
  edtObject.ShowHint := True;
  edtObject.OnKeyDown := ShowKeyDown;
  lblObject.FocusControl := edtObject;

  // The groups and their buttons
  pnlGroups         := TPanel.Create( Self );
  pnlGroups.Parent  := Self;
  pnlGroups.Align   := alTop;
  pnlGroups.BevelOuter := bvNone;
  pnlGroups.Top     := pnlObject.Top + pnlObject.Height;
  pnlButtons        := TPanel.Create( Self );
  pnlButtons.Parent := pnlGroups;
  pnlButtons.Align  := alRight;
  pnlButtons.BevelOuter := bvNone;
  btnShow           := AddButton( '&Show', ShowClick );
  btnShow.Hint      := 'Show the values of the chosen group''s properties';
  btnShow.ShowHint  := True;
  btnNew            := AddButton( '&New...', NewClick );
  btnEdit           := AddButton( '&Edit...', EditClick );
  btnDelete         := AddButton( '&Delete', DeleteClick );
  lstGroups         := TListBox.Create( Self );
  lstGroups.Parent  := pnlGroups;
  lstGroups.AlignWithMargins := True;
  lstGroups.Margins.SetBounds( cMargin, 0, 0, cMargin );
  lstGroups.Align   := alClient;
  lstGroups.OnDblClick := ShowClick;
  lstGroups.OnKeyDown := ShowKeyDown;

  var oSplitter     := TSplitter.Create( Self );
  oSplitter.Parent  := Self;
  oSplitter.Align   := alTop;
  oSplitter.Top     := pnlGroups.Top + pnlGroups.Height;
  oSplitter.Height  := 4;
  oSplitter.MinSize := 60;

  // The group shown and its status, with Refresh
  pnlStatus         := TPanel.Create( Self );
  pnlStatus.Parent  := Self;
  pnlStatus.Align   := alTop;
  pnlStatus.Top     := oSplitter.Top + oSplitter.Height;
  pnlStatus.BevelOuter := bvNone;
  btnRefresh        := TBitBtn.Create( Self );
  btnRefresh.Parent := pnlStatus;
  // Placed by ArrangeForFont, the size of the buttons above it: aligned right it took the panel's whole height
  btnRefresh.Anchors := [ akTop, akRight ];
  btnRefresh.Caption := '&Refresh';
  btnRefresh.Hint   := 'Evaluate the group shown again';
  btnRefresh.ShowHint := True;
  btnRefresh.Enabled := False;
  btnRefresh.OnClick := RefreshClick;
  lblStatus         := TLabel.Create( Self );
  lblStatus.Parent  := pnlStatus;
  lblStatus.AlignWithMargins := True;
  lblStatus.Margins.SetBounds( cMargin, 6, cMargin, 0 ); // the right margin is set by ArrangeForFont, clear of Refresh
  lblStatus.Align   := alClient;
  lblStatus.WordWrap := True;
  // It shows the group's name, whose ampersand is no accelerator mark
  lblStatus.ShowAccelChar := False;
  lblStatus.Layout  := tlTop;
  lblStatus.ShowHint := True;
  lblStatus.Caption := cNothingShown;

  // The whole value of the chosen row, along the bottom
  mmoValue          := TMemo.Create( Self );
  mmoValue.Parent   := Self;
  mmoValue.AlignWithMargins := True;
  mmoValue.Margins.SetBounds( cMargin, 0, cMargin, cMargin );
  mmoValue.Align    := alBottom;
  mmoValue.ReadOnly := True;
  mmoValue.ScrollBars := ssVertical;
  mmoValue.Hint     := 'The whole value of the row chosen above';
  mmoValue.ShowHint := True;
  oSplitter         := TSplitter.Create( Self );
  oSplitter.Parent  := Self;
  oSplitter.Align   := alBottom;
  oSplitter.Top     := mmoValue.Top - 1;
  oSplitter.Height  := 4;

  // The values
  lvValues          := TListView.Create( Self );
  lvValues.Parent   := Self;
  lvValues.AlignWithMargins := True;
  lvValues.Margins.SetBounds( cMargin, 0, cMargin, 0 );
  lvValues.Align    := alClient;
  lvValues.ViewStyle := vsReport;
  lvValues.ReadOnly := True;
  lvValues.RowSelect := True;
  lvValues.HideSelection := False;
  lvValues.OnSelectItem := ValueSelected;
  var oColumn       := lvValues.Columns.Add;
  oColumn.Caption   := 'Expression';
  oColumn           := lvValues.Columns.Add;
  oColumn.Caption   := 'Value';
  oColumn.AutoSize  := True;

end;

procedure TWatchPropertyGroupsFrame.ArrangeForFont;
begin

  // Called from the constructor and on every font change; the controls are made by then
  if lvValues = nil then Exit;
  var iLineHeight   : Integer;
  var iButtonWidth  := Max( cMinButtonWidth, MeasureCaptions( Font, [ '&Show', '&New...', '&Edit...', '&Delete',
    '&Refresh' ], iLineHeight ) + 24 );
  var iButtonHeight := iLineHeight + 12;

  // The object box: its caption's width decides where the box starts; TEdit sizes its own height to the font
  lblObject.Left    := cMargin;
  edtObject.Left    := lblObject.Left + lblObject.Width + cGap;
  edtObject.Top     := cMargin;
  edtObject.Width   := Max( 40, pnlObject.ClientWidth - edtObject.Left - cMargin );
  lblObject.Top     := edtObject.Top + ( edtObject.Height - lblObject.Height ) div 2;
  pnlObject.Height  := edtObject.Top + edtObject.Height + cMargin;

  // The groups' buttons, one under another
  pnlButtons.Width  := iButtonWidth + 2 * cMargin;
  var iTop          := 0;
  for var oButton in [ btnShow, btnNew, btnEdit, btnDelete ] do
  begin
    oButton.SetBounds( cMargin, iTop, iButtonWidth, iButtonHeight );
    Inc( iTop, iButtonHeight + 4 );
  end;
  pnlGroups.Height  := iTop + cMargin;

  // The status panel is as tall as its text needs ( ArrangeStatus ), and the value box keeps two lines ( its
  // splitter gives more ): three lines kept for each left the list under four rows in the floating window
  btnRefresh.SetBounds( pnlStatus.ClientWidth - cMargin - iButtonWidth, 2, iButtonWidth, iButtonHeight );
  lblStatus.Margins.Right := iButtonWidth + 2 * cMargin;
  ArrangeStatus;
  lvValues.Columns[ 0 ].Width := Max( 140, 12 * iLineHeight );
  mmoValue.Height   := 2 * iLineHeight + 10;

end;

procedure TWatchPropertyGroupsFrame.ArrangeStatus;
const
  cMaxStatusLines   = 4;
begin

  // Resize runs while the frame is being made; the controls are made by the time the constructor lays them out
  if lvValues = nil then Exit;
  var iWidth        := Max( 40, pnlStatus.ClientWidth - lblStatus.Margins.Left - lblStatus.Margins.Right );
  var rLine         := Rect( 0, 0, iWidth, 0 );
  var rText         := rLine;
  var hScreen       := GetDC( 0 );
  try
    var hOldFont    := SelectObject( hScreen, Font.Handle );
    try
      Winapi.Windows.DrawText( hScreen, 'Wg', -1, rLine, DT_CALCRECT or DT_SINGLELINE or DT_NOPREFIX );
      Winapi.Windows.DrawText( hScreen, PChar( lblStatus.Caption ), Length( lblStatus.Caption ), rText,
        DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX );
    finally
      SelectObject( hScreen, hOldFont );
    end;
  finally
    ReleaseDC( 0, hScreen );
  end;
  var iTextHeight   := EnsureRange( rText.Height, rLine.Height, cMaxStatusLines * rLine.Height );
  pnlStatus.Height  := Max( lblStatus.Margins.Top + iTextHeight + 4, btnRefresh.Height + 6 );

end;

procedure TWatchPropertyGroupsFrame.Resize;
begin

  inherited Resize;
  ArrangeStatus;

end;

procedure TWatchPropertyGroupsFrame.CMFontChanged( var Message: TMessage );
begin

  inherited;
  ArrangeForFont;

end;

procedure TWatchPropertyGroupsFrame.Attach( const APresenter: IWatchGroupsPresenter; const AThemer: TWatchFormThemer );
begin

  FPresenter        := APresenter;
  FThemer           := AThemer;

end;

procedure TWatchPropertyGroupsFrame.Detach;
begin

  FPresenter        := nil;
  FThemer           := nil;

end;

function TWatchPropertyGroupsFrame.Ask( const AText: string; const AType: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const ADefault: TMsgDlgBtn ): TModalResult;
begin

  Result            := WatchMessageBox( AText, AType, AButtons, ADefault, FThemer );

end;

function TWatchPropertyGroupsFrame.ChosenGroup( out AIndex: Integer ): Boolean;
begin

  AIndex            := lstGroups.ItemIndex;
  if FPresenter = nil then Exit( False );
  if AIndex < 0 then
  begin
    Ask( 'Choose a group first.', mtInformation, [ mbOK ], mbOK );
    Exit( False );
  end;
  Result            := True;

end;

procedure TWatchPropertyGroupsFrame.ShowClick( Sender: TObject );
var
  iIndex            : Integer;
begin

  if ChosenGroup( iIndex ) then FPresenter.ShowGroup( edtObject.Text, iIndex );

end;

procedure TWatchPropertyGroupsFrame.NewClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.NewGroup;

end;

procedure TWatchPropertyGroupsFrame.EditClick( Sender: TObject );
var
  iIndex            : Integer;
begin

  if ChosenGroup( iIndex ) then FPresenter.EditGroup( iIndex );

end;

procedure TWatchPropertyGroupsFrame.DeleteClick( Sender: TObject );
var
  iIndex            : Integer;
begin

  if not ChosenGroup( iIndex ) then Exit;
  var sName         := lstGroups.Items[ iIndex ];
  if Ask( Format( 'Delete the group %s?', [ sName ] ), mtConfirmation, [ mbYes, mbNo ],
    mbNo ) = mrYes then
  begin
    // The box can outlast the feature ( the IDE closing behind it ): asked again
    if FPresenter <> nil then FPresenter.DeleteGroup( sName );
  end;

end;

procedure TWatchPropertyGroupsFrame.RefreshClick( Sender: TObject );
begin

  if FPresenter <> nil then FPresenter.RefreshValues;

end;

procedure TWatchPropertyGroupsFrame.ShowKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
begin

  if ( Key = VK_RETURN ) and ( Shift = [ ] ) then
  begin
    Key             := 0;
    ShowClick( Sender );
  end;

end;

procedure TWatchPropertyGroupsFrame.FocusObject;
begin

  if edtObject.CanFocus then edtObject.SetFocus;

end;

function TWatchPropertyGroupsFrame.GetObjectText: string;
begin

  Result            := edtObject.Text;

end;

procedure TWatchPropertyGroupsFrame.SetObjectText( const AValue: string );
begin

  edtObject.Text    := AValue;

end;

procedure TWatchPropertyGroupsFrame.ShowGroups( const AGroups: TWatchPropertyGroups; const ASelect: string );
begin

  var iIndex        := lstGroups.ItemIndex;
  if ASelect <> '' then
    iIndex          := IndexOfGroup( AGroups, ASelect )
  else if iIndex >= 0 then
  begin
    // The group chosen, wherever it is now; its place when it has gone
    var iNow        := IndexOfGroup( AGroups, lstGroups.Items[ iIndex ] );
    if iNow >= 0 then iIndex := iNow;
  end;
  lstGroups.Items.BeginUpdate;
  try
    lstGroups.Items.Clear;
    for var rGroup in AGroups do
      lstGroups.Items.Add( rGroup.Name );
  finally
    lstGroups.Items.EndUpdate;
  end;
  if iIndex >= lstGroups.Count then iIndex := lstGroups.Count - 1;
  lstGroups.ItemIndex := iIndex;

end;

procedure TWatchPropertyGroupsFrame.ShowRun( const AGroupName: string; const ARows: TWatchRows; const AStatus: string;
  const ABusy: Boolean );
begin

  FRows             := Copy( ARows );
  lvValues.Items.BeginUpdate;
  try
    while lvValues.Items.Count > Length( ARows ) do
      lvValues.Items[ lvValues.Items.Count - 1 ].Delete;
    for var iIndex := 0 to High( ARows ) do
    begin
      var oItem     : TListItem;
      if iIndex < lvValues.Items.Count then
        oItem       := lvValues.Items[ iIndex ]
      else
      begin
        oItem       := lvValues.Items.Add;
        oItem.SubItems.Add( '' );
      end;
      if oItem.Caption <> ARows[ iIndex ].Expression then oItem.Caption := ARows[ iIndex ].Expression;
      if oItem.SubItems[ 0 ] <> ARows[ iIndex ].Value then oItem.SubItems[ 0 ] := ARows[ iIndex ].Value;
    end;
  finally
    lvValues.Items.EndUpdate;
  end;
  ShowChosenValue;
  btnRefresh.Enabled := ( AGroupName <> '' ) and not ABusy;
  btnShow.Enabled   := not ABusy;
  if ( AGroupName = '' ) and ( AStatus = '' ) then
    lblStatus.Caption := cNothingShown
  else if AGroupName = '' then
    lblStatus.Caption := AStatus
  else if AStatus = '' then
    lblStatus.Caption := AGroupName
  else
    lblStatus.Caption := AGroupName + ': ' + AStatus;
  lblStatus.Hint    := lblStatus.Caption;
  ArrangeStatus;

end;

procedure TWatchPropertyGroupsFrame.ShowChosenValue;
begin

  var iIndex        := lvValues.ItemIndex;
  if ( iIndex >= 0 ) and ( iIndex <= High( FRows ) ) then
    mmoValue.Text   := FRows[ iIndex ].Value
  else
    mmoValue.Text   := '';

end;

procedure TWatchPropertyGroupsFrame.ValueSelected( Sender: TObject; Item: TListItem; Selected: Boolean );
begin

  ShowChosenValue;

end;

{ TWatchGroupEditForm }

constructor TWatchGroupEditForm.CreateFor( const AGroup: TWatchPropertyGroup; const AOriginalName: string;
  const AGroups: TWatchPropertyGroups; const AWidth, AHeight: Integer; const AThemer: TWatchFormThemer );
begin

  inherited CreateNew( nil );
  FOriginalName     := AOriginalName;
  FGroups           := AGroups;
  FThemer           := AThemer;
  if AOriginalName = '' then
    Caption         := 'New Property Group'
  else
    Caption         := 'Modify Property Group';
  BorderStyle       := bsSizeable;
  BorderIcons       := [ biSystemMenu ];
  Position          := poMainFormCenter;

  lblName           := TLabel.Create( Self );
  lblName.Parent    := Self;
  lblName.AutoSize  := True;
  lblName.Caption   := 'Group &name:';
  edtName           := TEdit.Create( Self );
  edtName.Parent    := Self;
  edtName.Text      := AGroup.Name;
  lblName.FocusControl := edtName;

  lblProperties     := TLabel.Create( Self );
  lblProperties.Parent := Self;
  lblProperties.WordWrap := True;
  lblProperties.AutoSize := True;
  lblProperties.Caption := '&Property names, one per line ( start one with a dot to add it as it is, as in ' +
    '.Items.Count ):';
  mmoProperties     := TMemo.Create( Self );
  mmoProperties.Parent := Self;
  mmoProperties.ScrollBars := ssBoth;
  mmoProperties.WordWrap := False;
  mmoProperties.Text := PropertyLinesText( AGroup.Properties );
  lblProperties.FocusControl := mmoProperties;

  btnOk             := TBitBtn.Create( Self );
  btnOk.Parent      := Self;
  btnOk.Caption     := 'OK';
  btnOk.Default     := True;
  btnOk.OnClick     := OkClick;
  btnCancel         := TBitBtn.Create( Self );
  btnCancel.Parent  := Self;
  btnCancel.Caption := 'Cancel';
  btnCancel.Cancel  := True;
  btnCancel.ModalResult := mrCancel;

  // Measured in the dialog's font: the buttons, and the narrowest the dialog may be for the name row and the buttons
  var iLineHeight   : Integer;
  FButtonWidth      := Max( cMinButtonWidth, MeasureCaptions( Font, [ 'OK', 'Cancel' ], iLineHeight ) + 24 );
  FButtonHeight     := iLineHeight + 12;
  var iMinWidth     := Max( cMinEditWidth, cMargin + lblName.Width + cGap + 160 + cMargin );
  iMinWidth         := Max( iMinWidth, 2 * FButtonWidth + cGap + 2 * cMargin );
  var iMinHeight    := Max( cMinEditHeight, edtName.Height + 6 * iLineHeight + FButtonHeight + 4 * cMargin );
  ClientWidth       := Max( AWidth, iMinWidth );
  ClientHeight      := Max( AHeight, iMinHeight );
  Constraints.MinWidth := iMinWidth + ( Width - ClientWidth );
  Constraints.MinHeight := iMinHeight + ( Height - ClientHeight );
  OnResize          := FormResize;
  // The memo keeps Esc for itself, so the form takes it first
  KeyPreview        := True;
  OnKeyDown         := FormKeyDown;
  Arrange;
  ActiveControl     := edtName;

end;

procedure TWatchGroupEditForm.Arrange;
begin

  edtName.Top       := cMargin;
  edtName.Left      := cMargin + lblName.Width + cGap;
  edtName.Width     := ClientWidth - edtName.Left - cMargin;
  lblName.Left      := cMargin;
  lblName.Top       := edtName.Top + ( edtName.Height - lblName.Height ) div 2;

  // A wrapped AutoSize label takes its height from the width it is given
  lblProperties.Left := cMargin;
  lblProperties.Top := edtName.Top + edtName.Height + cMargin;
  lblProperties.Width := ClientWidth - 2 * cMargin;

  var iButtonTop    := ClientHeight - FButtonHeight - cMargin;
  btnCancel.SetBounds( ClientWidth - FButtonWidth - cMargin, iButtonTop, FButtonWidth, FButtonHeight );
  btnOk.SetBounds( btnCancel.Left - FButtonWidth - cGap, iButtonTop, FButtonWidth, FButtonHeight );

  var iMemoTop      := lblProperties.Top + lblProperties.Height + 4;
  mmoProperties.SetBounds( cMargin, iMemoTop, ClientWidth - 2 * cMargin, Max( 20, iButtonTop - cMargin - iMemoTop ) );

end;

procedure TWatchGroupEditForm.FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
begin

  if ( Key <> VK_ESCAPE ) or ( Shift <> [ ] ) then Exit;
  Key               := 0;
  ModalResult       := mrCancel;

end;

procedure TWatchGroupEditForm.FormResize( Sender: TObject );
begin

  Arrange;

end;

procedure TWatchGroupEditForm.Warn( const AText: string );
begin

  WatchMessageBox( AText, mtWarning, [ mbOK ], mbOK, FThemer );

end;

procedure TWatchGroupEditForm.OkClick( Sender: TObject );
begin

  var sProblem      := GroupNameProblem( edtName.Text, FOriginalName, FGroups );
  if sProblem <> '' then
  begin
    Warn( sProblem );
    ActiveControl   := edtName;
    Exit;
  end;
  sProblem          := PropertyLinesProblem( mmoProperties.Text );
  if sProblem <> '' then
  begin
    Warn( sProblem );
    ActiveControl   := mmoProperties;
    Exit;
  end;
  ModalResult       := mrOk;

end;

class function TWatchGroupEditForm.Execute( var AGroup: TWatchPropertyGroup; const AOriginalName: string;
  const AGroups: TWatchPropertyGroups; var AWidth, AHeight: Integer; const AThemer: TWatchFormThemer ): Boolean;
begin

  var oForm         := TWatchGroupEditForm.CreateFor( AGroup, AOriginalName, AGroups, AWidth, AHeight, AThemer );
  try
    if Assigned( AThemer ) then AThemer( oForm );
    Result          := oForm.ShowModal = mrOk;
    AWidth          := oForm.ClientWidth;
    AHeight         := oForm.ClientHeight;
    if Result then
      AGroup        := TWatchPropertyGroup.New( Trim( oForm.edtName.Text ),
        ParsePropertyLines( oForm.mmoProperties.Text ) );
  finally
    oForm.Free;
  end;

end;

end.
