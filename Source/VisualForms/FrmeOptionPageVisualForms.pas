{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Visual Forms, by Jeremy North ( JED            *}
{* Software ).                                                                *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageVisualForms;

/// <summary>The Visual Forms options page: whether open forms are captured by themselves, the thumbnails' size, zoom
/// step and layout, and the folder the pictures are kept in.  The shortcut that opens the window is on the Key Bindings
/// page, with the other features' shortcuts.</summary>

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ComCtrls, TreePages, FrmeBase;

type
  /// <summary>The page; its user data is the feature ( <c>VisualFormsFeature.TVisualFormsConfig</c> ).</summary>
  TFrameOptionPageVisualForms = class( TFrameBase, ITreePageComponent )
    /// <summary>Whether open forms are captured as they are opened and saved.</summary>
    cbxCaptureOpenForms: TCheckBox;
    /// <summary>Whether to ask before a saved form's picture is taken again; offered while forms are captured.</summary>
    cbxAskAfterSave: TCheckBox;
    /// <summary>Whether a larger picture of the form under the mouse is shown.</summary>
    cbxShowPreview: TCheckBox;
    /// <summary>Whether only while Ctrl is held; offered while the larger picture is shown.</summary>
    cbxPreviewNeedsCtrl: TCheckBox;
    /// <summary>Whether the window's caption names the project.</summary>
    cbxProjectInCaption: TCheckBox;
    /// <summary>Caption for edtThumbWidth.</summary>
    lblThumbWidth: TLabel;
    /// <summary>The thumbnails' width.</summary>
    edtThumbWidth: TEdit;
    /// <summary>Steps edtThumbWidth.</summary>
    udThumbWidth: TUpDown;
    /// <summary>Caption for edtThumbHeight.</summary>
    lblThumbHeight: TLabel;
    /// <summary>The thumbnails' height.</summary>
    edtThumbHeight: TEdit;
    /// <summary>Steps edtThumbHeight.</summary>
    udThumbHeight: TUpDown;
    /// <summary>Caption for edtZoomPercent.</summary>
    lblZoomPercent: TLabel;
    /// <summary>One zoom step, in percent.</summary>
    edtZoomPercent: TEdit;
    /// <summary>Steps edtZoomPercent.</summary>
    udZoomPercent: TUpDown;
    /// <summary>Caption for cboLayout.</summary>
    lblLayout: TLabel;
    /// <summary>Caption for cboMessages.</summary>
    lblMessages: TLabel;
    /// <summary>What is written to the Visual Forms tab of the Messages view.</summary>
    cboMessages: TComboBox;
    /// <summary>The layout, in the order of <c>VisualFormsCore.TVisualFormLayout</c>.</summary>
    cboLayout: TComboBox;
    /// <summary>Caption for edtPerRow.</summary>
    lblPerRow: TLabel;
    /// <summary>How many to a row in the fixed layout.</summary>
    edtPerRow: TEdit;
    /// <summary>Steps edtPerRow.</summary>
    udPerRow: TUpDown;
    /// <summary>Caption for edtPictureFolder.</summary>
    lblPictureFolder: TLabel;
    /// <summary>The folder the pictures are kept in; empty for the default, which it shows greyed.</summary>
    edtPictureFolder: TEdit;
    /// <summary>What a change of folder does, and where the shortcut is.</summary>
    lblNote: TLabel;
    /// <summary>Enables the number to a row for the fixed layout only.</summary>
    /// <param name="Sender">The layout box.</param>
    procedure cboLayoutChange( Sender: TObject );
    /// <summary>Offers the question after a save only while forms are captured as they are saved.</summary>
    /// <param name="Sender">The capture box.</param>
    procedure cbxCaptureOpenFormsClick( Sender: TObject );
    /// <summary>Offers "only while Ctrl is held" only while the larger picture is shown.</summary>
    /// <param name="Sender">The preview box.</param>
    procedure cbxShowPreviewClick( Sender: TObject );
  private
    /// <summary>The feature, as the IDE's options dialog passed it.</summary>
    FConfig: TObject;
    /// <summary>The feature.</summary>
    /// <returns>The user data.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no Visual Forms feature.</exception>
    function Config: TObject;
  public
    /// <summary>Takes the feature.</summary>
    /// <param name="UserData">The feature.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Shows the settings.</summary>
    procedure LoadData;
    /// <summary>Saves the settings and puts them into effect.  A folder typed that cannot be used is refused, said in
    /// a message, and the stored one kept; a stored one left unchanged is not complained of again.</summary>
    procedure SaveData;
    /// <summary>Nothing to do when the page is shown.</summary>
    procedure Selected;
    /// <summary>Nothing to do when another page is shown.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, System.Math, System.UITypes, Vcl.Dialogs, Main, TypedNumber, VisualFormsCore, VisualFormsFeature;

{$R *.dfm}

{ TFrameOptionPageVisualForms }

function TFrameOptionPageVisualForms.Config: TObject;
begin
  if FConfig is not TVisualFormsConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageVisualForms: no TVisualFormsConfig to edit' );
  Result            := FConfig;
end;

procedure TFrameOptionPageVisualForms.SetUserData( UserData: TObject );
begin
  FConfig           := UserData;
end;

procedure TFrameOptionPageVisualForms.LoadData;
begin
  var oConfig       := TVisualFormsConfig( Config );
  var rLook         := oConfig.Look;
  udThumbWidth.Min  := cMinThumbWidth;
  udThumbWidth.Max  := cMaxThumbWidth;
  // A thumbnail zoomed out can be lower than the page offers: that height is kept as it is
  udThumbHeight.Min := Min( cMinThumbHeight, rLook.ThumbSize.cy );
  udThumbHeight.Max := cMaxThumbHeight;
  udZoomPercent.Min := cMinZoomPercent;
  udZoomPercent.Max := cMaxZoomPercent;
  udPerRow.Min      := 1;
  udPerRow.Max      := cMaxPerRow;
  cbxCaptureOpenForms.Checked := oConfig.CaptureOpenForms;
  cbxAskAfterSave.Checked := oConfig.AskAfterSave;
  cbxCaptureOpenFormsClick( cbxCaptureOpenForms );
  cbxShowPreview.Checked := oConfig.ShowPreview;
  cbxPreviewNeedsCtrl.Checked := oConfig.PreviewNeedsCtrl;
  cbxShowPreviewClick( cbxShowPreview );
  cbxProjectInCaption.Checked := oConfig.ProjectInCaption;
  udThumbWidth.Position := rLook.ThumbSize.cx;
  udThumbHeight.Position := rLook.ThumbSize.cy;
  udZoomPercent.Position := rLook.ZoomPercent;
  cboLayout.ItemIndex := Ord( rLook.Layout );
  cboMessages.ItemIndex := Ord( oConfig.Messages );
  udPerRow.Position := rLook.PerRow;
  edtPictureFolder.Text := oConfig.PictureFolder;
  edtPictureFolder.TextHint := AppDataDirectory + '\VisualForms';
  cboLayoutChange( cboLayout );
end;

procedure TFrameOptionPageVisualForms.SaveData;
begin
  var oConfig       := TVisualFormsConfig( Config );
  var rLook         := oConfig.Look;
  oConfig.CaptureOpenForms := cbxCaptureOpenForms.Checked;
  oConfig.AskAfterSave := cbxAskAfterSave.Checked;
  oConfig.ShowPreview := cbxShowPreview.Checked;
  oConfig.PreviewNeedsCtrl := cbxPreviewNeedsCtrl.Checked;
  oConfig.ProjectInCaption := cbxProjectInCaption.Checked;
  oConfig.ThumbWidth := TypedNumberOr( edtThumbWidth.Text, rLook.ThumbSize.cx, cMinThumbWidth, cMaxThumbWidth );
  oConfig.ThumbHeight := TypedNumberOr( edtThumbHeight.Text, rLook.ThumbSize.cy,
    Min( cMinThumbHeight, rLook.ThumbSize.cy ), cMaxThumbHeight );
  oConfig.ZoomPercent := TypedNumberOr( edtZoomPercent.Text, rLook.ZoomPercent, cMinZoomPercent, cMaxZoomPercent );
  if InRange( cboMessages.ItemIndex, Ord( Low( TVisualFormMessages ) ), Ord( High( TVisualFormMessages ) ) ) then
    oConfig.Messages := TVisualFormMessages( cboMessages.ItemIndex );
  if InRange( cboLayout.ItemIndex, Ord( Low( TVisualFormLayout ) ), Ord( High( TVisualFormLayout ) ) ) then
    oConfig.Layout  := TVisualFormLayout( cboLayout.ItemIndex );
  oConfig.PerRow    := TypedNumberOr( edtPerRow.Text, rLook.PerRow, 1, cMaxPerRow );
  // A folder left as it was is not complained of at every OK: the Messages view said it once, and the default is used
  var sFolder       := Trim( edtPictureFolder.Text );
  var sProblem      := '';
  if not SameText( sFolder, Trim( oConfig.PictureFolder ) ) then
    sProblem        := PictureFolderProblem( sFolder );
  if sProblem = '' then
    oConfig.PictureFolder := sFolder;
  oConfig.Save;
  oConfig.ApplySettings;
  // Last, so that nothing waits for the answer
  if sProblem <> '' then
    MessageDlg( Format( 'Visual Forms' + sLineBreak + sLineBreak + 'Pictures folder "%s": %s  It stays as it was.',
      [ sFolder, sProblem ] ), mtWarning, [ mbOK ], 0 );
end;

procedure TFrameOptionPageVisualForms.Selected;
begin
end;

procedure TFrameOptionPageVisualForms.Unselected;
begin
end;

procedure TFrameOptionPageVisualForms.cboLayoutChange( Sender: TObject );
begin
  var bFixed        := cboLayout.ItemIndex = Ord( vflPerRow );
  lblPerRow.Enabled := bFixed;
  edtPerRow.Enabled := bFixed;
  udPerRow.Enabled  := bFixed;
end;

procedure TFrameOptionPageVisualForms.cbxCaptureOpenFormsClick( Sender: TObject );
begin
  cbxAskAfterSave.Enabled := cbxCaptureOpenForms.Checked;
end;

procedure TFrameOptionPageVisualForms.cbxShowPreviewClick( Sender: TObject );
begin
  cbxPreviewNeedsCtrl.Enabled := cbxShowPreview.Checked;
end;

end.
