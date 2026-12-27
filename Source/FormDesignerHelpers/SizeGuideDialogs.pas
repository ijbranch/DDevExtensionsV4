{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit SizeGuideDialogs;

/// <summary>
/// The two small dialogs of the Window Size Guides options: Add Size Guide ( name, width, height, and the aspect ratio
/// worked out as they are typed ) and Colours ( the colours the outlines take in turn ).  Taken from Plus Pack's
/// <c>PP.ResolutionDialogs</c>, itself after XE Plus Pack's Add Resolution and Colors dialogs.  Built in code, laid
/// out for the IDE's default font with room to spare.
/// </summary>

interface

uses
  System.UITypes,
  SizeGuideSettings;

/// <summary>Asks for a new size guide.  OK is enabled only once the name is filled in and both sizes are from 1 to
/// <see cref="cMaxSizeGuideSize"/> ( <see cref="IsValidSizeGuideEntry"/> ).</summary>
/// <param name="AGuide">The guide entered, enabled; undefined when the result is False.</param>
/// <returns>True when the user pressed OK.</returns>
function ExecuteAddSizeGuide( out AGuide: TSizeGuide ): Boolean;

/// <summary>Edits the list of outline colours: Add... picks a colour, Remove takes out the selected one, Clear empties
/// the list.</summary>
/// <param name="AColors">The colours; replaced by the edited list when the result is True.</param>
/// <returns>True when the user pressed OK.</returns>
function ExecuteEditSizeGuideColors( var AColors: TArray<TColor> ): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons, Vcl.Graphics, Vcl.Dialogs, GuideForms;

const
  /// <summary>The left edge of the Add dialog's edit boxes: room for the longest label in a larger font.</summary>
  cEditLeft = 110;

type
  /// <summary>The Add Size Guide dialog's form.</summary>
  TAddSizeGuideForm = class( TGuideForm )
  private
    /// <summary>The guide's name.</summary>
    FNameEdit: TEdit;
    /// <summary>The width, digits only.</summary>
    FWidthEdit: TEdit;
    /// <summary>The height, digits only.</summary>
    FHeightEdit: TEdit;
    /// <summary>Shows the aspect ratio of the size typed.</summary>
    FRatioLabel: TLabel;
    /// <summary>Accepts the entry; enabled only while it is valid.</summary>
    FOkButton: TBitBtn;
    /// <summary>Change handler of every edit box: updates the ratio and the OK button.</summary>
    /// <param name="Sender">The edit box changed; not used.</param>
    procedure EditChange( Sender: TObject );
    /// <summary>Adds a labelled edit box.</summary>
    /// <param name="ACaption">The label's caption.</param>
    /// <param name="ATop">The edit box's top.</param>
    /// <param name="ANumbersOnly">True to accept digits only.</param>
    /// <returns>The edit box.</returns>
    function AddEdit( const ACaption: string; const ATop: Integer; const ANumbersOnly: Boolean ): TEdit;
  public
    /// <summary>Creates the dialog with its controls.</summary>
    /// <param name="AOwner">The owner.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>The guide entered.</summary>
    /// <returns>The guide, enabled.</returns>
    /// <exception cref="System.SysUtils.EConvertError">A size is not a number ( OK was not allowed then ).</exception>
    function Guide: TSizeGuide;
  end;

  /// <summary>The Colours dialog's form.</summary>
  TEditSizeGuideColorsForm = class( TGuideForm )
  private
    /// <summary>The colours, each item's object its TColor.</summary>
    FList: TListBox;
    /// <summary>Picks a colour to add.</summary>
    FColorDialog: TColorDialog;
    /// <summary>Adds a colour picked in the colour dialog.</summary>
    /// <param name="Sender">The Add button.</param>
    procedure AddClick( Sender: TObject );
    /// <summary>Removes the selected colour.</summary>
    /// <param name="Sender">The Remove button.</param>
    procedure RemoveClick( Sender: TObject );
    /// <summary>Empties the list, after asking.</summary>
    /// <param name="Sender">The Clear button.</param>
    procedure ClearClick( Sender: TObject );
    /// <summary>Draws a colour swatch and the colour's name.</summary>
    /// <param name="Control">The list box.</param>
    /// <param name="Index">The item drawn.</param>
    /// <param name="Rect">The item's rectangle.</param>
    /// <param name="State">The item's state.</param>
    procedure ListDrawItem( Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState );
  public
    /// <summary>Creates the dialog with its controls.</summary>
    /// <param name="AOwner">The owner.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Fills the list.</summary>
    /// <param name="AColors">The colours.</param>
    procedure SetColors( const AColors: TArray<TColor> );
    /// <summary>The colours listed.</summary>
    /// <returns>The colours, in list order.</returns>
    function GetColors: TArray<TColor>;
  end;

/// <summary>Adds a button to a dialog.</summary>
/// <param name="AForm">The dialog.</param>
/// <param name="ACaption">The caption.</param>
/// <param name="ALeft">The left edge.</param>
/// <param name="ATop">The top edge.</param>
/// <param name="AModalResult">The modal result it sets.</param>
/// <param name="AOnClick">Its click handler, if any.</param>
/// <returns>The button.</returns>
function AddButton( const AForm: TForm; const ACaption: string; const ALeft, ATop: Integer; const AModalResult: TModalResult;
  const AOnClick: TNotifyEvent = nil ): TBitBtn;
begin
  Result            := TBitBtn.Create( AForm );
  Result.Parent     := AForm;
  Result.Caption    := ACaption;
  Result.SetBounds( ALeft, ATop, 80, 25 );
  Result.ModalResult := AModalResult;
  Result.OnClick    := AOnClick;
end;

{ TAddSizeGuideForm }

constructor TAddSizeGuideForm.Create( AOwner: TComponent );
begin
  inherited CreateNew( AOwner );
  Caption           := 'Add Size Guide';
  BorderStyle       := bsDialog;
  Position          := poOwnerFormCenter;
  ClientWidth       := 300;
  ClientHeight      := 170;
  FNameEdit         := AddEdit( '&Name:', 12, False );
  FWidthEdit        := AddEdit( '&Width:', 42, True );
  FHeightEdit       := AddEdit( '&Height:', 72, True );
  var oLabel        := TLabel.Create( Self );
  oLabel.Parent     := Self;
  oLabel.Caption    := 'Aspect ratio:';
  oLabel.SetBounds( 12, 106, 90, 15 );
  FRatioLabel       := TLabel.Create( Self );
  FRatioLabel.Parent := Self;
  FRatioLabel.SetBounds( cEditLeft, 106, 170, 15 );
  FOkButton         := AddButton( Self, 'OK', 118, 134, mrOk );
  FOkButton.Default := True;
  AddButton( Self, 'Cancel', 206, 134, mrCancel ).Cancel := True;
  EditChange( nil );
end;

function TAddSizeGuideForm.AddEdit( const ACaption: string; const ATop: Integer; const ANumbersOnly: Boolean ): TEdit;
begin
  var oLabel        := TLabel.Create( Self );
  oLabel.Parent     := Self;
  oLabel.Caption    := ACaption;
  oLabel.SetBounds( 12, ATop + 3, 90, 15 );
  Result            := TEdit.Create( Self );
  Result.Parent     := Self;
  Result.SetBounds( cEditLeft, ATop, 176, 23 );
  Result.NumbersOnly := ANumbersOnly;
  Result.OnChange   := EditChange;
  oLabel.FocusControl := Result;
end;

procedure TAddSizeGuideForm.EditChange( Sender: TObject );
begin
  var sRatio        := AspectRatioOf( StrToIntDef( FWidthEdit.Text, 0 ), StrToIntDef( FHeightEdit.Text, 0 ) );
  if sRatio = '' then
    sRatio          := 'Unknown';
  FRatioLabel.Caption := sRatio;
  FOkButton.Enabled := IsValidSizeGuideEntry( FNameEdit.Text, FWidthEdit.Text, FHeightEdit.Text );
end;

function TAddSizeGuideForm.Guide: TSizeGuide;
begin
  Result            := TSizeGuide.Make( Trim( FNameEdit.Text ), StrToInt( FWidthEdit.Text ), StrToInt( FHeightEdit.Text ), True );
end;

function ExecuteAddSizeGuide( out AGuide: TSizeGuide ): Boolean;
begin
  var oForm         := TAddSizeGuideForm.Create( Screen.ActiveForm );
  try
    Result          := oForm.ShowModal = mrOk;
    if Result then
      AGuide        := oForm.Guide;
  finally
    oForm.Free;
  end;
end;

{ TEditSizeGuideColorsForm }

constructor TEditSizeGuideColorsForm.Create( AOwner: TComponent );
begin
  inherited CreateNew( AOwner );
  Caption           := 'Colours';
  BorderStyle       := bsDialog;
  Position          := poOwnerFormCenter;
  ClientWidth       := 300;
  ClientHeight      := 260;
  FList             := TListBox.Create( Self );
  FList.Parent      := Self;
  FList.SetBounds( 12, 12, 180, 236 );
  FList.Style       := lbOwnerDrawFixed;
  FList.ItemHeight  := 20;
  FList.OnDrawItem  := ListDrawItem;
  FColorDialog      := TColorDialog.Create( Self );
  AddButton( Self, '&Add...', 206, 12, mrNone, AddClick );
  AddButton( Self, '&Remove', 206, 44, mrNone, RemoveClick );
  AddButton( Self, '&Clear', 206, 76, mrNone, ClearClick );
  AddButton( Self, 'OK', 206, 191, mrOk ).Default := True;
  AddButton( Self, 'Cancel', 206, 223, mrCancel ).Cancel := True;
end;

procedure TEditSizeGuideColorsForm.SetColors( const AColors: TArray<TColor> );
begin
  FList.Items.Clear;
  for var iColor in AColors do
    FList.Items.AddObject( ColorToString( iColor ), TObject( NativeInt( iColor ) ) );
end;

function TEditSizeGuideColorsForm.GetColors: TArray<TColor>;
begin
  Result            := nil;
  for var iI := 0 to FList.Items.Count - 1 do
    Result          := Result + [ TColor( NativeInt( FList.Items.Objects[ iI ] ) ) ];
end;

procedure TEditSizeGuideColorsForm.AddClick( Sender: TObject );
begin
  if FColorDialog.Execute( Handle ) then
  begin
    FList.Items.AddObject( ColorToString( FColorDialog.Color ), TObject( NativeInt( FColorDialog.Color ) ) );
    FList.ItemIndex := FList.Items.Count - 1;
  end;
end;

procedure TEditSizeGuideColorsForm.RemoveClick( Sender: TObject );
begin
  if FList.ItemIndex >= 0 then
    FList.Items.Delete( FList.ItemIndex );
end;

procedure TEditSizeGuideColorsForm.ClearClick( Sender: TObject );
begin
  if ( FList.Items.Count > 0 ) and ( MessageDlg( 'Clear all colours?', mtConfirmation, [ mbYes, mbNo ], 0 ) = mrYes ) then
    FList.Items.Clear;
end;

procedure TEditSizeGuideColorsForm.ListDrawItem( Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState );
begin
  var oCanvas       := FList.Canvas;
  // VCL has set the brush colour for the item's state, but the style is left from the last item's text
  oCanvas.Brush.Style := bsSolid;
  oCanvas.FillRect( Rect );
  oCanvas.Brush.Color := TColor( NativeInt( FList.Items.Objects[ Index ] ) );
  oCanvas.Pen.Color := clBlack;
  oCanvas.Rectangle( Rect.Left + 2, Rect.Top + 2, Rect.Left + 30, Rect.Bottom - 2 );
  oCanvas.Brush.Style := bsClear;
  oCanvas.TextOut( Rect.Left + 36, Rect.Top + 2, FList.Items[ Index ] );
end;

function ExecuteEditSizeGuideColors( var AColors: TArray<TColor> ): Boolean;
begin
  var oForm         := TEditSizeGuideColorsForm.Create( Screen.ActiveForm );
  try
    oForm.SetColors( AColors );
    Result          := oForm.ShowModal = mrOk;
    if Result then
      AColors       := oForm.GetColors;
  finally
    oForm.Free;
  end;
end;

end.
