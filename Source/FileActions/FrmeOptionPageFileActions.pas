{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for File Actions.  Idea credit: XE Plus Pack's File Actions,  *}
{* by Jeremy North ( JED Software ); its settings are Plus Pack's             *}
{* ( PP.NTAAddInOptions.FileActions ).                                        *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageFileActions;

/// <summary>
/// Options page frame for File Actions, shown under Tools > Options > Third Party > DDevExtensions: the extensions
/// Delete File takes with a file, and how long a file name in a menu caption may be.  The controls are laid out in
/// code from the IDE's font: labels size themselves, wrapped notes take the page's width and their text's height, and
/// each row starts below the one above.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  TreePages, FrmeBase;

type
  /// <summary>Frame implementing ITreePageComponent for the File Actions options page.</summary>
  TFrameOptionPageFileActions = class( TFrameBase, ITreePageComponent )
    /// <summary>Heading over Delete File's setting.</summary>
    lblDeleteHeading: TLabel;
    /// <summary>Caption for edtAssociates.</summary>
    lblAssociates: TLabel;
    /// <summary>The associate extensions, separated by <c>;</c>.</summary>
    edtAssociates: TEdit;
    /// <summary>What the associates do.</summary>
    lblAssociatesNote: TLabel;
    /// <summary>Heading over the menus' setting.</summary>
    lblMenusHeading: TLabel;
    /// <summary>Caption for edtNameLength.</summary>
    lblNameLength: TLabel;
    /// <summary>The menu name length, as text.</summary>
    edtNameLength: TEdit;
    /// <summary>Steps the menu name length within its range.</summary>
    udNameLength: TUpDown;
    /// <summary>What the name length does.</summary>
    lblNameLengthNote: TLabel;
    /// <summary>Where deleted files go.</summary>
    lblRecycleNote: TLabel;
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).
    /// </summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TFileActionsConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFileActionsConfig.</exception>
    function Config: TObject;
    /// <summary>Lays the controls out top to bottom in the page's font: each control's left edge clears the widest
    /// label beside it, each wrapped note takes the page's width and its text's height, and each row starts below the
    /// tallest control of the one above.</summary>
    procedure ArrangeControls;
    /// <summary>Lays the page out again when the IDE gives it its final size, so a note measured while the page was
    /// narrow keeps no height of many lines.</summary>
    /// <param name="Sender">The client panel.</param>
    procedure ClientResize( Sender: TObject );
  public
    /// <summary>Receives the TFileActionsConfig instance to edit.</summary>
    /// <param name="UserData">A TFileActionsConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the settings into the controls.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFileActionsConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the controls into the configuration.  The associates are read as
    /// <see cref="FileActionsCore.ParseAssociates"/> reads them; a list with a part that cannot be used is refused with a
    /// message naming it, and the stored list stays.  The name length is the box's text, kept within its range.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFileActionsConfig.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, System.Math, System.UITypes, Vcl.Dialogs,
  FileActionsCore, FileActions, TypedNumber;

{$R *.dfm}

{ TFrameOptionPageFileActions }

function TFrameOptionPageFileActions.Config: TObject;
begin
  if FConfig is not TFileActionsConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageFileActions: no TFileActionsConfig to edit' );
  Result            := FConfig;
end;

procedure TFrameOptionPageFileActions.SetUserData( UserData: TObject );
begin
  FConfig           := UserData;
  pnlClient.OnResize := ClientResize;
end;

procedure TFrameOptionPageFileActions.ClientResize( Sender: TObject );
begin
  ArrangeControls;
end;

procedure TFrameOptionPageFileActions.ArrangeControls;
const
  cGap              = 8;
  cRowGap           = 6;
  cSectionGap       = 14;

  /// <summary>Wraps a note to the page's width, then makes it as tall as its text at that width: AutoSize is
  /// switched off and on again so the height is measured anew, never kept from a narrower layout.</summary>
  /// <param name="ANote">The note.</param>
  /// <param name="ATop">Its top edge.</param>
  /// <param name="ARight">The page's right edge.</param>
  /// <returns>Its height.</returns>
  function PlaceNote( const ANote: TLabel; const ATop, ARight: Integer ): Integer;
  begin
    ANote.AutoSize  := False;
    ANote.SetBounds( ANote.Left, ATop, ARight - ANote.Left, ANote.Height );
    ANote.AutoSize  := True;
    Result          := ANote.Height;
  end;

begin
  for var Heading in [ lblDeleteHeading, lblMenusHeading ] do
    Heading.Font.Style := [ TFontStyle.fsBold ];
  var ControlLeft   := Max( lblAssociates.Left + lblAssociates.Width, lblNameLength.Left + lblNameLength.Width ) + cGap;
  // Never narrower than the widest control: a page not yet sized would wrap the notes a few letters to a line
  var Right         := Max( pnlClient.ClientWidth - cGap, ControlLeft + 160 );
  var Top           := cGap;
  lblDeleteHeading.Top := Top;
  Inc( Top, lblDeleteHeading.Height + cRowGap );
  // A row: the label centred on its control, the row as tall as the taller of the two
  edtAssociates.SetBounds( ControlLeft, Top, Right - ControlLeft, edtAssociates.Height );
  lblAssociates.Top := Top + ( edtAssociates.Height - lblAssociates.Height ) div 2;
  Inc( Top, Max( edtAssociates.Height, lblAssociates.Height ) + cRowGap );
  Inc( Top, PlaceNote( lblAssociatesNote, Top, Right ) + cSectionGap );
  lblMenusHeading.Top := Top;
  Inc( Top, lblMenusHeading.Height + cRowGap );
  edtNameLength.SetBounds( ControlLeft, Top, edtNameLength.Width, edtNameLength.Height );
  udNameLength.SetBounds( edtNameLength.Left + edtNameLength.Width, Top, udNameLength.Width, edtNameLength.Height );
  lblNameLength.Top := Top + ( edtNameLength.Height - lblNameLength.Height ) div 2;
  Inc( Top, Max( edtNameLength.Height, lblNameLength.Height ) + cRowGap );
  Inc( Top, PlaceNote( lblNameLengthNote, Top, Right ) + cSectionGap );
  PlaceNote( lblRecycleNote, Top, Right );
end;

procedure TFrameOptionPageFileActions.LoadData;
begin
  var Settings      := TFileActionsConfig( Config ).Settings;
  edtAssociates.Text := Settings.AssociatesText;
  udNameLength.Min  := cMinMenuNameLength;
  udNameLength.Max  := cMaxMenuNameLength;
  udNameLength.Position := Settings.MenuNameLength;
  lblNameLengthNote.Caption := Format( 'A longer file name is shortened in the middle, such as Open With... ' +
    '(VeryLongUn...Name.pas).  From %d to %d characters.', [ cMinMenuNameLength, cMaxMenuNameLength ] );
  ArrangeControls;
end;

procedure TFrameOptionPageFileActions.SaveData;
begin
  var Feature       := TFileActionsConfig( Config );
  var Unusable      : TArray<string>;
  ParseAssociates( edtAssociates.Text, Unusable );
  if Unusable = nil then
    Feature.Associates := edtAssociates.Text;
  Feature.MenuNameLength := TypedNumberOr( edtNameLength.Text, Feature.MenuNameLength, cMinMenuNameLength,
    cMaxMenuNameLength );
  Feature.Save;
  // Last, so that nothing waits for the answer
  if Unusable <> nil then
    MessageDlg( Format( 'File Actions%s%sAssociated extensions: %s cannot be used.  Enter extensions such as .pas;.dfm, and no ' +
      'project file''s.  The list stays at %s.', [ sLineBreak, sLineBreak, string.Join( ', ', Unusable ),
      Feature.Associates.QuotedString( '"' ) ] ), mtWarning, [ mbOK ], 0 );
end;

procedure TFrameOptionPageFileActions.Selected;
begin
  ArrangeControls;
end;

procedure TFrameOptionPageFileActions.Unselected;
begin
end;

end.
