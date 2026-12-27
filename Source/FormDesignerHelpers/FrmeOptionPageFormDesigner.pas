{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2007 Andreas Hausladen                                                 *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageFormDesigner;

/// <summary>
/// Configuration class and options-page frame for the Form Designer plug-in. Persists user
/// preferences for the various designer hooks (label margin, ExplicitLeft/Top/Width/Height
/// suppression, TextHeight suppression, window size guides) and
/// (un)installs the hooks when settings change.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, TreePages, PluginConfig, Vcl.StdCtrls, Vcl.Buttons,
  ModuleData, FrmeBase, Vcl.ExtCtrls, Vcl.CheckLst,
  SizeGuideSettings;

type
  /// <summary>
  /// Persistent configuration for the Form Designer hooks. Wraps the boolean flags that
  /// determine which DFM-streaming patches are installed at any moment.
  /// </summary>
  TFormDesigner = class( TPluginConfig )
  private
    /// <summary>Master on/off switch for the entire Form Designer feature set.</summary>
    FActive: Boolean;
    /// <summary>True to default TLabel.Margins.Bottom to zero in the designer.</summary>
    FLabelMargin: Boolean;
    /// <summary>True to suppress streaming of ExplicitLeft/Top/Width/Height to the DFM.</summary>
    FRemoveExplicitProperty: Boolean;
    /// <summary>True to suppress streaming of TCustomForm.TextHeight (Delphi 11+).</summary>
    FRemoveTextHeightProperty: Boolean;
    /// <summary>True to draw the window size guides on the form designer.</summary>
    FSizeGuides: Boolean;
    /// <summary>The window size guides' settings as stored: the list, colours, line style and window-size caption
    /// ( see <c>SizeGuideSettings</c> ).</summary>
    FSizeGuideStored: TSizeGuideStored;
    /// <summary>The options whose hook was refused, each told to the user once.</summary>
    FRefusedHooks: TArray<string>;
    /// <summary>Tells the user, once, that an option is switched on but has no effect.</summary>
    /// <param name="AOption">The option, as the page names it.</param>
    /// <param name="AAsked">It is to be on.</param>
    /// <param name="ADone">Its hook is as asked.</param>
    procedure NoteRefusedHook( const AOption: string; const AAsked, ADone: Boolean );
  protected
    /// <summary>Returns the option-page descriptor that the IDE should display for this plug-in.</summary>
    /// <returns>A new TTreePage owned by the caller.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises the configuration values to their factory defaults.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the configuration, loads its settings and installs the hooks they ask for.</summary>
    constructor Create;
    /// <summary>Deactivates the feature (removes hooks) and frees the instance.</summary>
    destructor Destroy; override;
    /// <summary>Installs or removes each individual designer hook to match the current settings; the Messages view
    /// says, once each, which option the IDE refused.  Setting a property changes no hook: whoever sets them calls this
    /// once after the last.</summary>
    procedure UpdateHooks;
    /// <summary>Every size guide setting in its stored form; the options page reads and writes them through
    /// <c>TSizeGuideSettings.LoadStored</c> and <c>ToStored</c>.</summary>
    property SizeGuideStored: TSizeGuideStored read FSizeGuideStored write FSizeGuideStored;
  published
    /// <summary>Master on/off switch that gates every other Form Designer option.</summary>
    property Active: Boolean read FActive write FActive;
    /// <summary>Enables the TLabel bottom-margin override.</summary>
    property LabelMargin: Boolean read FLabelMargin write FLabelMargin;
    /// <summary>Enables suppression of the ExplicitLeft/Top/Width/Height DFM properties.</summary>
    property RemoveExplicitProperty: Boolean read FRemoveExplicitProperty write FRemoveExplicitProperty;
    /// <summary>Enables suppression of TCustomForm.TextHeight in the DFM (Delphi 11+).</summary>
    property RemoveTextHeightProperty: Boolean read FRemoveTextHeightProperty write FRemoveTextHeightProperty;
    /// <summary>Draws dotted outlines of standard window sizes around the designed form or frame.</summary>
    property SizeGuides: Boolean read FSizeGuides write FSizeGuides;
    /// <summary>The names of the enabled guides, separated by semicolons: 4.1.x's only guide setting.  Read only when
    /// <see cref="SizeGuideList"/> holds no list ( settings written by 4.1.x ); still written, so an older version
    /// reading the same file draws the guides it knows.</summary>
    property SizeGuideNames: string read FSizeGuideStored.LegacyNames write FSizeGuideStored.LegacyNames;
    /// <summary>Every guide offered, in order, enabled or not ( 4.2.3 ).</summary>
    property SizeGuideList: string read FSizeGuideStored.List write FSizeGuideStored.List;
    /// <summary>Draw every outline in <see cref="SizeGuideColor"/>; otherwise each takes the next of
    /// <see cref="SizeGuideColors"/>.</summary>
    property SizeGuideUseSameColor: Boolean read FSizeGuideStored.UseSameColor write FSizeGuideStored.UseSameColor;
    /// <summary>The one outline colour.</summary>
    property SizeGuideColor: TColor read FSizeGuideStored.SameColor write FSizeGuideStored.SameColor;
    /// <summary>The outline colours used in turn, separated by semicolons.</summary>
    property SizeGuideColors: string read FSizeGuideStored.Colors write FSizeGuideStored.Colors;
    /// <summary>The outline line style.</summary>
    property SizeGuidePenStyle: TPenStyle read FSizeGuideStored.PenStyle write FSizeGuideStored.PenStyle;
    /// <summary>Show the designed window's own size under its bottom-left corner.</summary>
    property SizeGuideShowWindowSize: Boolean read FSizeGuideStored.ShowWindowSize write FSizeGuideStored.ShowWindowSize;
  end;

  /// <summary>
  /// Designer frame providing the user interface for the Form Designer options page hosted in
  /// the IDE's Tools > Options dialog.
  /// </summary>
  TFrameOptionPageFormDesigner = class( TFrameBase, ITreePageComponent )
    /// <summary>Master on/off check box.</summary>
    cbxActive: TCheckBox;
    /// <summary>Toggle for the TLabel margin override.</summary>
    cbxLabelMargin: TCheckBox;
    /// <summary>Toggle for the ExplicitLeft/Top/Width/Height removal.</summary>
    chkRemoveExplicitProperties: TCheckBox;
    /// <summary>Toggle for the TextHeight removal (Delphi 11+).</summary>
    chkRemoveTextHeightProperty: TCheckBox;
    /// <summary>Toggle for the window size guides.</summary>
    chkSizeGuides: TCheckBox;
    /// <summary>The window size guides offered, each checked when it is drawn.</summary>
    clbSizeGuides: TCheckListBox;
    /// <summary>Adds a size guide through the Add Size Guide dialog, enabled.</summary>
    btnSizeGuideAdd: TBitBtn;
    /// <summary>Removes the selected size guide, after asking.</summary>
    btnSizeGuideRemove: TBitBtn;
    /// <summary>Draws every outline in one colour; otherwise each takes the next of the colour list.</summary>
    chkSizeGuideSameColor: TCheckBox;
    /// <summary>Picks the one outline colour, or edits the colour list.</summary>
    btnSizeGuideColor: TBitBtn;
    /// <summary>Captions the line style box.</summary>
    lblSizeGuidePenStyle: TLabel;
    /// <summary>The outline line style, its items in <c>TPenStyle</c> order from solid.</summary>
    cbSizeGuidePenStyle: TComboBox;
    /// <summary>Previews the outline in the chosen line style and the first colour it would take.</summary>
    shpSizeGuidePreview: TShape;
    /// <summary>Shows the designed window's own size under its bottom-left corner.</summary>
    chkSizeGuideWindowSize: TCheckBox;
    /// <summary>Picks the one outline colour.</summary>
    dlgSizeGuideColor: TColorDialog;
    /// <summary>Re-evaluates the enabled state of dependent check boxes when Active changes.</summary>
    /// <param name="Sender">The "Active" check box.</param>
    procedure cbxActiveClick( Sender: TObject );
    /// <summary>Enables the guide controls only while the guides are switched on.</summary>
    /// <param name="Sender">The size guides check box.</param>
    procedure chkSizeGuidesClick( Sender: TObject );
    /// <summary>Adds a guide entered in the Add Size Guide dialog to the end of the list, enabled.</summary>
    /// <param name="Sender">The Add button.</param>
    procedure btnSizeGuideAddClick( Sender: TObject );
    /// <summary>Removes the selected guide, after asking.</summary>
    /// <param name="Sender">The Remove button.</param>
    procedure btnSizeGuideRemoveClick( Sender: TObject );
    /// <summary>Switches the colour button between one colour and the colour list.</summary>
    /// <param name="Sender">The same-colour check box.</param>
    procedure chkSizeGuideSameColorClick( Sender: TObject );
    /// <summary>Picks the one outline colour, or edits the colour list.</summary>
    /// <param name="Sender">The colour button.</param>
    procedure btnSizeGuideColorClick( Sender: TObject );
    /// <summary>Shows the chosen line style in the preview.</summary>
    /// <param name="Sender">The line style box.</param>
    procedure cbSizeGuidePenStyleChange( Sender: TObject );
  private
    /// <summary>Configuration object passed in via SetUserData.</summary>
    FFormDesigner: TFormDesigner;
    /// <summary>The size guide settings being edited, kept in step with the list: each list item is the guide at the
    /// same index.  Saved by <see cref="SaveData"/>.</summary>
    FSizeGuideSettings: TSizeGuideSettings;
    /// <summary>Adds a guide to the list, checked when it is enabled.</summary>
    /// <param name="AGuide">The guide.</param>
    procedure AddSizeGuideItem( const AGuide: TSizeGuide );
    /// <summary>Checks that the page has a configuration to edit.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">It was given no TFormDesigner.</exception>
    procedure CheckConfig;
    /// <summary>Brings the colour button's caption and the preview up to date.</summary>
    procedure UpdateSizeGuideColorControls;
  public
    /// <summary>Constructs the frame and the settings copy it edits.</summary>
    /// <param name="AOwner">Owner component.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Frees the settings copy.</summary>
    destructor Destroy; override;
    /// <summary>Receives the TFormDesigner configuration object that backs this page.</summary>
    /// <param name="UserData">Must be a TFormDesigner instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Copies current configuration values into the controls.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFormDesigner.</exception>
    procedure LoadData;
    /// <summary>Persists control values back into the configuration object and saves to disk.</summary>
    /// <exception cref="System.Classes.EInvalidOperation">The size guide list no longer holds one item per guide edited
    /// ( a defect: the page keeps them in step ).</exception>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFormDesigner.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes visible. No-op.</summary>
    procedure Selected;
    /// <summary>Called when the page is hidden. No-op.</summary>
    procedure Unselected;
  end;

{$IFDEF INCLUDE_FORMDESIGNER}

/// <summary>
/// Plug-in entry point. Creates the global TFormDesigner instance on load and frees it on unload.
/// </summary>
/// <param name="Unload">False during initialisation, True during plug-in shutdown.</param>
procedure InitPlugin( Unload: Boolean );

{$ENDIF INCLUDE_FORMDESIGNER}

implementation

uses
  System.UITypes, System.StrUtils,
  Main, ToolsAPIHelpers, LabelMarginHelper, DesignerSizeGuides, SizeGuideDialogs,
  RemoveExplicitProperty,
  RemoveTextHeightProperty;

{$R *.dfm}

{$IFDEF INCLUDE_FORMDESIGNER}

var
  FormDesigner      : TFormDesigner;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    FormDesigner    := TFormDesigner.Create
  else
    FreeAndNil( FormDesigner );
end;

{$ENDIF INCLUDE_FORMDESIGNER}

{ TFrameOptionPageFormDesigner }

constructor TFrameOptionPageFormDesigner.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  FSizeGuideSettings := TSizeGuideSettings.Create;
  // The three DFM cleaners now install via InstallFullReplaceHook, which uses an
  // x64-safe 14-byte absolute-jump redirect (see Shared\Hooking.pas), so they
  // function on both the 32- and 64-bit IDE and the controls stay enabled.
end;

destructor TFrameOptionPageFormDesigner.Destroy;
begin
  FSizeGuideSettings.Free;
  inherited Destroy;
end;

procedure TFrameOptionPageFormDesigner.AddSizeGuideItem( const AGuide: TSizeGuide );
begin
  var iIndex        := clbSizeGuides.Items.Add( Format( '%s  %s  ( %s )', [ AGuide.Name, AGuide.SizeText, AGuide.AspectRatio ] ) );
  clbSizeGuides.Checked[ iIndex ] := AGuide.Enabled;
end;

procedure TFrameOptionPageFormDesigner.UpdateSizeGuideColorControls;
begin
  FSizeGuideSettings.UseSameColor := chkSizeGuideSameColor.Checked;
  if FSizeGuideSettings.UseSameColor then
    btnSizeGuideColor.Caption := 'C&olour...'
  else
    btnSizeGuideColor.Caption := 'C&olours...';
  shpSizeGuidePreview.Pen.Color := FSizeGuideSettings.ColorOf( 0 );
end;

procedure TFrameOptionPageFormDesigner.btnSizeGuideAddClick( Sender: TObject );
begin
  var rGuide: TSizeGuide;
  if ExecuteAddSizeGuide( rGuide ) then
  begin
    FSizeGuideSettings.Guides := FSizeGuideSettings.Guides + [ rGuide ];
    AddSizeGuideItem( rGuide );
    clbSizeGuides.ItemIndex := clbSizeGuides.Count - 1;
  end;
end;

procedure TFrameOptionPageFormDesigner.btnSizeGuideRemoveClick( Sender: TObject );
begin
  var iIndex        := clbSizeGuides.ItemIndex;
  if ( iIndex >= 0 ) and ( MessageDlg( Format( 'Remove %s?', [ clbSizeGuides.Items[ iIndex ] ] ), mtConfirmation, [ mbYes, mbNo ], 0 ) = mrYes ) then
  begin
    Delete( FSizeGuideSettings.Guides, iIndex, 1 );
    clbSizeGuides.Items.Delete( iIndex );
  end;
end;

procedure TFrameOptionPageFormDesigner.chkSizeGuideSameColorClick( Sender: TObject );
begin
  UpdateSizeGuideColorControls;
end;

procedure TFrameOptionPageFormDesigner.btnSizeGuideColorClick( Sender: TObject );
begin
  if FSizeGuideSettings.UseSameColor then
  begin
    dlgSizeGuideColor.Color := FSizeGuideSettings.SameColor;
    if dlgSizeGuideColor.Execute( Handle ) then
      FSizeGuideSettings.SameColor := dlgSizeGuideColor.Color;
  end
  else
    ExecuteEditSizeGuideColors( FSizeGuideSettings.Colors );
  UpdateSizeGuideColorControls;
end;

procedure TFrameOptionPageFormDesigner.cbSizeGuidePenStyleChange( Sender: TObject );
begin
  if cbSizeGuidePenStyle.ItemIndex >= 0 then
    shpSizeGuidePreview.Pen.Style := TPenStyle( cbSizeGuidePenStyle.ItemIndex );
end;

procedure TFrameOptionPageFormDesigner.cbxActiveClick( Sender: TObject );
begin
  cbxLabelMargin.Enabled := cbxActive.Checked;
  // Every dependent box's Enabled state follows Active (and its compiler-version
  // availability). The x64-safe redirect means this is identical on Win32 and Win64.
  chkRemoveExplicitProperties.Enabled := cbxActive.Checked;
  chkRemoveTextHeightProperty.Enabled := cbxActive.Checked;
  chkSizeGuides.Enabled := cbxActive.Checked;
  chkSizeGuidesClick( chkSizeGuides );
end;

procedure TFrameOptionPageFormDesigner.chkSizeGuidesClick( Sender: TObject );
begin
  var bEnabled      := chkSizeGuides.Enabled and chkSizeGuides.Checked;
  clbSizeGuides.Enabled := bEnabled;
  btnSizeGuideAdd.Enabled := bEnabled;
  btnSizeGuideRemove.Enabled := bEnabled;
  chkSizeGuideSameColor.Enabled := bEnabled;
  btnSizeGuideColor.Enabled := bEnabled;
  lblSizeGuidePenStyle.Enabled := bEnabled;
  cbSizeGuidePenStyle.Enabled := bEnabled;
  chkSizeGuideWindowSize.Enabled := bEnabled;
end;

procedure TFrameOptionPageFormDesigner.SetUserData( UserData: TObject );
begin
  // LoadData and SaveData refuse a wrong object with a message rather than an access violation.
  if ( UserData is TFormDesigner ) then
    FFormDesigner   := TFormDesigner( UserData )
  else
    FFormDesigner   := nil;
end;

procedure TFrameOptionPageFormDesigner.CheckConfig;
begin
  if not Assigned( FFormDesigner ) then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageFormDesigner: no TFormDesigner to edit' );
end;

procedure TFrameOptionPageFormDesigner.LoadData;
begin
  CheckConfig;

  cbxActive.Checked := FFormDesigner.Active;
  cbxLabelMargin.Checked := FFormDesigner.LabelMargin;
  chkRemoveExplicitProperties.Checked := FFormDesigner.RemoveExplicitProperty;
  chkRemoveTextHeightProperty.Checked := FFormDesigner.RemoveTextHeightProperty;
  chkSizeGuides.Checked := FFormDesigner.SizeGuides;
  FSizeGuideSettings.LoadStored( FFormDesigner.SizeGuideStored );
  clbSizeGuides.Items.Clear;
  for var rGuide in FSizeGuideSettings.Guides do
    AddSizeGuideItem( rGuide );
  chkSizeGuideSameColor.Checked := FSizeGuideSettings.UseSameColor;
  cbSizeGuidePenStyle.ItemIndex := Ord( FSizeGuideSettings.PenStyle );
  cbSizeGuidePenStyleChange( cbSizeGuidePenStyle );
  chkSizeGuideWindowSize.Checked := FSizeGuideSettings.ShowWindowSize;
  UpdateSizeGuideColorControls;
  // cbxActiveClick synchronises every dependent check box's Enabled state.
  cbxActiveClick( cbxActive );
end;

procedure TFrameOptionPageFormDesigner.SaveData;
begin
  CheckConfig;

  // The list holds the same guides in the same order as FSizeGuideSettings.Guides; only the check marks change there.
  // Checked before anything is applied, so a defect here leaves every setting as it was, not half applied
  if clbSizeGuides.Count <> Length( FSizeGuideSettings.Guides ) then
    raise EInvalidOperation.CreateFmt( 'Size guide list out of step: %d items, %d guides', [ clbSizeGuides.Count,
      Length( FSizeGuideSettings.Guides ) ] );
  FFormDesigner.LabelMargin := cbxLabelMargin.Checked;
  FFormDesigner.RemoveExplicitProperty := chkRemoveExplicitProperties.Checked;
  FFormDesigner.RemoveTextHeightProperty := chkRemoveTextHeightProperty.Checked;
  FFormDesigner.SizeGuides := chkSizeGuides.Checked;
  for var iI := 0 to clbSizeGuides.Count - 1 do
    FSizeGuideSettings.Guides[ iI ].Enabled := clbSizeGuides.Checked[ iI ];
  FSizeGuideSettings.UseSameColor := chkSizeGuideSameColor.Checked;
  if cbSizeGuidePenStyle.ItemIndex >= 0 then
    FSizeGuideSettings.PenStyle := TPenStyle( cbSizeGuidePenStyle.ItemIndex );
  FSizeGuideSettings.ShowWindowSize := chkSizeGuideWindowSize.Checked;
  FFormDesigner.SizeGuideStored := FSizeGuideSettings.ToStored;

  FFormDesigner.Active := cbxActive.Checked;
  FFormDesigner.UpdateHooks;
  FFormDesigner.Save;
end;

procedure TFrameOptionPageFormDesigner.Selected;
begin
end;

procedure TFrameOptionPageFormDesigner.Unselected;
begin
end;

{ TFormDesigner }

constructor TFormDesigner.Create;
begin
  inherited Create( AppDataDirectory + '\FormDesigner.xml', 'FormDesigner' );
  // Only now, with the stored settings read, or the defaults kept when there are none
  UpdateHooks;
end;

destructor TFormDesigner.Destroy;
begin
  // Also when it is off already: a hook may still wait for its removal
  FActive           := False;
  UpdateHooks;
  inherited Destroy;
end;

procedure TFormDesigner.Init;
begin
  inherited Init;
  FLabelMargin      := True;
  FRemoveExplicitProperty := False;
  FRemoveTextHeightProperty := False;
  FSizeGuides       := True;
  FSizeGuideStored  := TSizeGuideSettings.DefaultStored;
  FActive           := True;
end;

procedure TFormDesigner.NoteRefusedHook( const AOption: string; const AAsked, ADone: Boolean );
begin
  if not AAsked or ADone or MatchStr( AOption, FRefusedHooks ) then
    Exit;
  FRefusedHooks     := FRefusedHooks + [ AOption ];
  NoteInMessages( 'Form Designer: ' + AOption + ' is switched on but has no effect: the IDE''s code could not be patched.' );
end;

procedure TFormDesigner.UpdateHooks;
begin
{$IFDEF INCLUDE_FORMDESIGNER}
  var bOn           := Active and LabelMargin;
  NoteRefusedHook( 'the zero bottom margin of new labels', bOn, SetLabelMarginActive( bOn ) );
  // RemoveExplicit / TextHeight install via InstallFullReplaceHook,
  // which redirects with an x64-safe absolute jump, so they apply on both Win32 and Win64.
  bOn               := Active and RemoveExplicitProperty;
  NoteRefusedHook( 'leaving out the Explicit properties', bOn, SetRemoveExplicitPropertyActive( bOn ) );
  bOn               := Active and RemoveTextHeightProperty;
  NoteRefusedHook( 'leaving out TextHeight', bOn, SetRemoveTextHeightPropertyActive( bOn ) );
  var oSizeGuides    := TSizeGuideSettings.Create;
  try
    oSizeGuides.LoadStored( FSizeGuideStored );
    SetSizeGuidesActive( Active and SizeGuides, oSizeGuides );
  finally
    oSizeGuides.Free;
  end;
{$ENDIF INCLUDE_FORMDESIGNER}
end;

function TFormDesigner.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Form Designer', TFrameOptionPageFormDesigner, Self );
end;

end.

