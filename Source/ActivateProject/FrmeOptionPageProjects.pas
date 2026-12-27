{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for the project lists                                         *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageProjects;

/// <summary>
/// The Projects options page ( plan item 9: "one Projects options page" ), shown under Tools > Options > Third Party >
/// DDevExtensions: Activate Project's picture size and buttons per row, the Switch Project for File question, and
/// Show project for active file.  The last two moved here from the Compiler Progress and Extended IDE Settings pages
/// in 4.6.4 and stay stored where they always were ( the <c>CompileProgress</c> and <c>DSUFeatures</c> settings ), so
/// a user's values carry over untouched.  Activate Project's shortcuts are edited on the Key Bindings page; this page
/// shows them.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  TreePages, FrmeBase;

type
  /// <summary>Frame implementing ITreePageComponent for the Projects options page.</summary>
  TFrameOptionPageProjects = class( TFrameBase, ITreePageComponent )
    /// <summary>Heading over Activate Project's settings.</summary>
    lblActivateHeading: TLabel;
    /// <summary>Caption for cbxIconSize.</summary>
    lblIconSize: TLabel;
    /// <summary>The Switch Project popup's picture size, one item per offered size.</summary>
    cbxIconSize: TComboBox;
    /// <summary>Caption for edtButtonsPerRow.</summary>
    lblButtonsPerRow: TLabel;
    /// <summary>The Switch Project popup's buttons per row, as text.</summary>
    edtButtonsPerRow: TEdit;
    /// <summary>Steps the buttons per row within its range.</summary>
    udButtonsPerRow: TUpDown;
    /// <summary>Shows Activate Project's four shortcuts and where to change them.</summary>
    lblShortCuts: TLabel;
    /// <summary>Heading over Switch Project for File's option.</summary>
    lblSwitchToModuleHeading: TLabel;
    /// <summary>Switch Project for File's question before a compile; bound to
    /// <c>CompileProgress.TCompileProgress.AskCompileFromDiffProject</c>.</summary>
    chkAskCompileFromDiffProject: TCheckBox;
    /// <summary>Heading over Show project for active file.</summary>
    lblShowProjectHeading: TLabel;
    /// <summary>Show project for active file; bound to
    /// <c>FrmeOptionPageDSUFeatures.TDSUFeaturesConfig.ShowFileProjectInPrjMgr</c>.</summary>
    chkShowFileProjectInPrjMgr: TCheckBox;
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).
    /// </summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TActivateProjectConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActivateProjectConfig.</exception>
    function Config: TObject;
    /// <summary>Shows the four shortcuts.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActivateProjectConfig.</exception>
    procedure ShowShortCuts;
    /// <summary>Lays the controls out top to bottom in the page's font: each control's left edge clears the widest
    /// label beside it, and each row starts below the tallest control of the one above, so nothing overlaps whatever
    /// font the IDE lends the page.</summary>
    procedure ArrangeControls;
    /// <summary>Lays the page out again when the IDE gives it its final size: a wrapped label measured while the page
    /// was still narrow kept a height of many lines ( a gap of about 100 pixels, live test of 4.6.4 ).</summary>
    /// <param name="Sender">The client panel.</param>
    procedure ClientResize( Sender: TObject );
    /// <summary>Enables a moved option's tick box when it can be edited, else greys it with the reason as its hint.
    /// </summary>
    /// <param name="ACheckBox">The tick box.</param>
    /// <param name="AFeatureRunning">True when the feature that owns the option is started.</param>
    procedure ShowMovedOption( const ACheckBox: TCheckBox; const AFeatureRunning: Boolean );
  public
    /// <summary>Receives the TActivateProjectConfig instance to edit.</summary>
    /// <param name="UserData">A TActivateProjectConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads Activate Project's settings and the two moved options into the controls.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActivateProjectConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the controls: Activate Project's settings into its own, each moved option into the feature that
    /// stores it ( only while that feature runs ).</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActivateProjectConfig.</exception>
    /// <exception cref="System.SysUtils.Exception">The first save that failed, raised again once all three have been
    /// tried ( a settings file that cannot be written ).</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page: shows the shortcuts again, which the Key Bindings page
    /// may have changed.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActivateProjectConfig.</exception>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, System.Math, System.UITypes, Vcl.Menus,
  ActivateProjectCore, ActivateProject, CompileProgress, FrmeOptionPageDSUFeatures, TypedNumber;

{$R *.dfm}

const
  /// <summary>True in the 64-bit IDE, where the two moved options' features install nothing.</summary>
  cWin64IDE         = {$IFDEF CPUX64}True{$ELSE}False{$ENDIF};

{ TFrameOptionPageProjects }

function TFrameOptionPageProjects.Config: TObject;
begin
  if FConfig is not TActivateProjectConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageProjects: no TActivateProjectConfig to edit' );
  Result            := FConfig;
end;

procedure TFrameOptionPageProjects.SetUserData( UserData: TObject );
begin
  FConfig           := UserData;
  pnlClient.OnResize := ClientResize;
end;

procedure TFrameOptionPageProjects.ClientResize( Sender: TObject );
begin
  ArrangeControls;
end;

procedure TFrameOptionPageProjects.ShowShortCuts;
begin
  var Settings      := TActivateProjectConfig( Config ).Settings;
  var Text          := '';
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
  begin
    var Key         := '(none)';
    if Settings.ShortCuts[ Command ] <> 0 then
      Key           := ShortCutToText( Settings.ShortCuts[ Command ] );
    Text            := Text + Format( '%s: %s;  ', [ cCommandNames[ Command ], Key ] );
  end;
  lblShortCuts.Caption := 'Shortcuts ( set them on the Key Bindings page ): ' + Text.TrimRight( [ ' ', ';' ] ) + '.';
end;

procedure TFrameOptionPageProjects.ArrangeControls;
const
  cGap              = 8;
  cRowGap           = 6;
  cSectionGap       = 14;
begin
  for var Heading in [ lblActivateHeading, lblSwitchToModuleHeading, lblShowProjectHeading ] do
    Heading.Font.Style := [ TFontStyle.fsBold ];
  // Never narrower than the widest control: a page not yet sized would wrap the text a few letters to a line
  var Right         := Max( pnlClient.ClientWidth - cGap, cbxIconSize.Left + cbxIconSize.Width );
  var ControlLeft   := Max( lblIconSize.Left + lblIconSize.Width, lblButtonsPerRow.Left + lblButtonsPerRow.Width ) + cGap;
  var Top           := cGap;
  lblActivateHeading.Top := Top;
  Inc( Top, lblActivateHeading.Height + cRowGap );
  // A row: the label centred on its control, the row as tall as the taller of the two
  cbxIconSize.SetBounds( ControlLeft, Top, cbxIconSize.Width, cbxIconSize.Height );
  lblIconSize.Top   := Top + ( cbxIconSize.Height - lblIconSize.Height ) div 2;
  Inc( Top, Max( cbxIconSize.Height, lblIconSize.Height ) + cRowGap );
  edtButtonsPerRow.SetBounds( ControlLeft, Top, edtButtonsPerRow.Width, edtButtonsPerRow.Height );
  udButtonsPerRow.SetBounds( edtButtonsPerRow.Left + edtButtonsPerRow.Width, Top, udButtonsPerRow.Width,
    edtButtonsPerRow.Height );
  lblButtonsPerRow.Top := Top + ( edtButtonsPerRow.Height - lblButtonsPerRow.Height ) div 2;
  Inc( Top, Max( edtButtonsPerRow.Height, lblButtonsPerRow.Height ) + cRowGap );
  // Word-wrapped to the page's width, then as tall as its text at that width: AutoSize is switched off and on again so
  // the height is measured anew, never kept from a narrower layout
  lblShortCuts.AutoSize := False;
  lblShortCuts.SetBounds( lblShortCuts.Left, Top, Right - lblShortCuts.Left, lblShortCuts.Height );
  lblShortCuts.AutoSize := True;
  Inc( Top, lblShortCuts.Height + cSectionGap );
  lblSwitchToModuleHeading.Top := Top;
  Inc( Top, lblSwitchToModuleHeading.Height + cRowGap );
  chkAskCompileFromDiffProject.SetBounds( chkAskCompileFromDiffProject.Left, Top, Right -
    chkAskCompileFromDiffProject.Left, chkAskCompileFromDiffProject.Height );
  Inc( Top, chkAskCompileFromDiffProject.Height + cSectionGap );
  lblShowProjectHeading.Top := Top;
  Inc( Top, lblShowProjectHeading.Height + cRowGap );
  chkShowFileProjectInPrjMgr.SetBounds( chkShowFileProjectInPrjMgr.Left, Top, Right - chkShowFileProjectInPrjMgr.Left,
    chkShowFileProjectInPrjMgr.Height );
end;

procedure TFrameOptionPageProjects.ShowMovedOption( const ACheckBox: TCheckBox; const AFeatureRunning: Boolean );
begin
  var State         := MovedOptionState( AFeatureRunning, True, cWin64IDE );
  ACheckBox.Enabled := State = mosEditable;
  ACheckBox.Hint    := MovedOptionHint( State );
end;

procedure TFrameOptionPageProjects.LoadData;
begin
  var Settings      := TActivateProjectConfig( Config ).Settings;
  cbxIconSize.Items.Clear;
  for var Size in cIconSizes do
  begin
    cbxIconSize.Items.Add( IntToStr( Size ) );
    if Size = Settings.IconSize then
      cbxIconSize.ItemIndex := cbxIconSize.Items.Count - 1;
  end;
  udButtonsPerRow.Min := cMinButtonsPerRow;
  udButtonsPerRow.Max := cMaxButtonsPerRow;
  udButtonsPerRow.Position := Settings.ButtonsPerRow;
  ShowShortCuts;
  // The moved options, read from the features that store them; a feature switched off keeps its stored value
  var CompileSettings := CompileProgressConfig;
  chkAskCompileFromDiffProject.Checked := ( CompileSettings <> nil ) and CompileSettings.AskCompileFromDiffProject;
  ShowMovedOption( chkAskCompileFromDiffProject, CompileSettings <> nil );
  var IDESettings   := DSUFeaturesConfig;
  chkShowFileProjectInPrjMgr.Checked := ( IDESettings <> nil ) and IDESettings.ShowFileProjectInPrjMgr;
  ShowMovedOption( chkShowFileProjectInPrjMgr, IDESettings <> nil );
  ArrangeControls;
end;

procedure TFrameOptionPageProjects.SaveData;
var
  Failure           : TObject;

  /// <summary>Runs one save step; the first failure is kept to be raised once every step has been tried, and a later
  /// one's class and message are added to its message, so the user sees every step that failed.</summary>
  /// <param name="AStep">The save step.</param>
  procedure Attempt( const AStep: TProc );
  begin
    try
      AStep;
    except
      on E: Exception do
        if Failure = nil then
          Failure   := AcquireExceptionObject
        else
          Exception( Failure ).Message := Exception( Failure ).Message + sLineBreak + 'Also: ' + E.ClassName + ': '
            + E.Message;
    end;
  end;

begin
  Failure           := nil;
  var Feature       := TActivateProjectConfig( Config );
  // Each of the three is saved in its own step, so one that fails does not stop the others
  Attempt(
    procedure
    begin
      if cbxIconSize.ItemIndex >= 0 then
        Feature.IconSize := cIconSizes[ cbxIconSize.ItemIndex ];
      Feature.ButtonsPerRow := TypedNumberOr( edtButtonsPerRow.Text, Feature.ButtonsPerRow, cMinButtonsPerRow,
        cMaxButtonsPerRow );
      Feature.Save;
    end );
  // Each moved option into its own feature, only when changed: the feature saves its whole node
  Attempt(
    procedure
    begin
      var CompileSettings := CompileProgressConfig;
      if ( CompileSettings <> nil ) and chkAskCompileFromDiffProject.Enabled
        and ( CompileSettings.AskCompileFromDiffProject <> chkAskCompileFromDiffProject.Checked ) then
      begin
        CompileSettings.AskCompileFromDiffProject := chkAskCompileFromDiffProject.Checked;
        CompileSettings.Save;
      end;
    end );
  Attempt(
    procedure
    begin
      var IDESettings := DSUFeaturesConfig;
      if ( IDESettings <> nil ) and chkShowFileProjectInPrjMgr.Enabled
        and ( IDESettings.ShowFileProjectInPrjMgr <> chkShowFileProjectInPrjMgr.Checked ) then
      begin
        IDESettings.ShowFileProjectInPrjMgr := chkShowFileProjectInPrjMgr.Checked;
        IDESettings.Save;
      end;
    end );
  if Failure <> nil then
    raise Failure;
end;

procedure TFrameOptionPageProjects.Selected;
begin
  ShowShortCuts;
  // The shortcuts' text may now take more or fewer lines
  ArrangeControls;
end;

procedure TFrameOptionPageProjects.Unselected;
begin
end;

end.
