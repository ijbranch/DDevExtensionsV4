{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for External Mod Monitor                                       *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageExternalModMonitor;

/// <summary>
/// Options page frame that exposes the user-configurable settings of the External Mod
/// Monitor plug-in ( active flag, debounce window, monitored extensions, notifications
/// and project-load grace period ) inside the DDevExtensions options dialog.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Dialogs, Vcl.StdCtrls, TreePages, FrmeBase;

type
  /// <summary>
  /// Frame implementing ITreePageComponent for the External Mod Monitor options page.
  /// </summary>
  TFrameOptionPageExternalModMonitor = class( TFrameBase, ITreePageComponent )
    /// <summary>Master enable check box bound to TExternalModMonitorConfig.Active.</summary>
    cbxActive: TCheckBox;
    /// <summary>Caption label for edtDebounceMs.</summary>
    lblDebounceMs: TLabel;
    /// <summary>Edit holding the debounce window in milliseconds ( minimum 50 ).</summary>
    edtDebounceMs: TEdit;
    /// <summary>Caption label for edtExtensions.</summary>
    lblExtensions: TLabel;
    /// <summary>Edit holding the semicolon-separated list of monitored file extensions.</summary>
    edtExtensions: TEdit;
    /// <summary>Bound to TExternalModMonitorConfig.ShowNotifications.</summary>
    cbxShowNotifications: TCheckBox;
    /// <summary>Caption label for edtProjectLoadGraceMs.</summary>
    lblProjectLoadGraceMs: TLabel;
    /// <summary>Edit holding the project-load grace period in milliseconds ( minimum 500 ).</summary>
    edtProjectLoadGraceMs: TEdit;
    /// <summary>Enables or disables dependent controls when the master switch changes.</summary>
    /// <param name="Sender">The "Active" check box.</param>
    procedure cbxActiveClick( Sender: TObject );
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).</summary>
    FConfig: TObject; { TExternalModMonitorConfig - forward avoidance }
  public
    /// <summary>Receives the TExternalModMonitorConfig instance to edit.</summary>
    /// <param name="UserData">A TExternalModMonitorConfig instance.</param>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">It is not one.</exception>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads configuration values into the visual controls.</summary>
    procedure LoadData;
    /// <summary>Persists values from the visual controls back into the configuration; a number out of range is refused
    /// with a message and the old one kept.</summary>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  ExternalModMonitor, ExternalModMonitorCore;

{$R *.dfm}

{ TFrameOptionPageExternalModMonitor }

procedure TFrameOptionPageExternalModMonitor.SetUserData( UserData: TObject );
begin

  if UserData is not TExternalModMonitorConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageExternalModMonitor: no TExternalModMonitorConfig to edit' );
  FConfig           := UserData;

end;

procedure TFrameOptionPageExternalModMonitor.LoadData;
begin

  cbxActive.Checked := ( FConfig as TExternalModMonitorConfig ).Active;
  edtDebounceMs.Text := IntToStr( ( FConfig as TExternalModMonitorConfig ).DebounceMs );
  edtExtensions.Text := ( FConfig as TExternalModMonitorConfig ).MonitoredExtensions;
  cbxShowNotifications.Checked := ( FConfig as TExternalModMonitorConfig ).ShowNotifications;
  edtProjectLoadGraceMs.Text := IntToStr( ( FConfig as TExternalModMonitorConfig ).ProjectLoadGraceMs );
  cbxActiveClick( cbxActive );

end;

procedure TFrameOptionPageExternalModMonitor.SaveData;
var
  Val               : Integer;
  Config            : TExternalModMonitorConfig;
  WasActive         : Boolean;
begin

  Config            := FConfig as TExternalModMonitorConfig;

  // Detect an Active transition so the live watch set is brought in sync rather
  // than only flipping the flag (which left the watch thread running on disable
  // and never picked up open projects on enable until an IDE restart).
  WasActive         := Config.Active;
  Config.Active     := cbxActive.Checked;

  // A number the file already holds is accepted as it is, so an untouched page never complains
  var Refused       := '';
  if TryStrToInt( edtDebounceMs.Text, Val ) and ( ( Val >= 50 ) or ( Val = Config.DebounceMs ) ) then
    Config.DebounceMs := Val
  else
    Refused         := Format( 'Debounce interval "%s": enter a whole number of 50 or more.  It stays at %d.',
      [ edtDebounceMs.Text, Config.DebounceMs ] );

  var Unusable      : TArray<string>;
  var Extensions    := ParseExtensionList( edtExtensions.Text, Unusable );
  if ( edtExtensions.Text = Config.MonitoredExtensions ) or ( ( Extensions <> nil ) and ( Unusable = nil ) ) then
    Config.MonitoredExtensions := edtExtensions.Text
  else if Unusable <> nil then
    Refused         := Trim( Refused + sLineBreak + Format(
      'Monitored extensions: %s cannot be used.  Enter extensions such as .pas;.dfm.  The list stays at %s.',
      [ string.Join( ', ', Unusable ), Config.MonitoredExtensions ] ) )
  else
    Refused         := Trim( Refused + sLineBreak + Format(
      'Monitored extensions "%s": enter at least one, such as .pas.  It stays at %s.',
      [ edtExtensions.Text, Config.MonitoredExtensions ] ) );
  Config.ShowNotifications := cbxShowNotifications.Checked;

  if TryStrToInt( edtProjectLoadGraceMs.Text, Val ) and ( ( Val >= 500 ) or ( Val = Config.ProjectLoadGraceMs ) ) then
    Config.ProjectLoadGraceMs := Val
  else
    Refused         := Trim( Refused + sLineBreak + Format(
      'Load grace period "%s": enter a whole number of 500 or more.  It stays at %d.',
      [ edtProjectLoadGraceMs.Text, Config.ProjectLoadGraceMs ] ) );

  Config.Save;

  if Config.Active <> WasActive then
    Config.ApplyActiveState;

  // Last, so that nothing waits for the answer
  if Refused <> '' then
    MessageDlg( 'External Mod Monitor' + sLineBreak + sLineBreak + Refused, mtWarning, [ mbOK ], 0 );

end;

procedure TFrameOptionPageExternalModMonitor.Selected;
begin
end;

procedure TFrameOptionPageExternalModMonitor.Unselected;
begin
end;

procedure TFrameOptionPageExternalModMonitor.cbxActiveClick( Sender: TObject );
begin

  edtDebounceMs.Enabled := cbxActive.Checked;
  edtExtensions.Enabled := cbxActive.Checked;
  lblDebounceMs.Enabled := cbxActive.Checked;
  lblExtensions.Enabled := cbxActive.Checked;
  cbxShowNotifications.Enabled := cbxActive.Checked;
  lblProjectLoadGraceMs.Enabled := cbxActive.Checked;
  edtProjectLoadGraceMs.Enabled := cbxActive.Checked;

end;

end.

