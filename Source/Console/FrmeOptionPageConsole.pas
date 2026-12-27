{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for the Console                                               *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageConsole;

/// <summary>
/// Options page frame for the Console, shown under Tools > Options > Third Party > DDevExtensions: the shell ( one not
/// installed is listed but cannot be chosen ), the font and the two colours, with a sample.  A change applies to the
/// window at once and to the shell the next time it starts.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.UITypes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  TreePages, FrmeBase, ConsoleCore;

type
  /// <summary>Frame implementing ITreePageComponent for the Console options page.</summary>
  TFrameOptionPageConsole = class( TFrameBase, ITreePageComponent )
    /// <summary>Heads the shell choice.</summary>
    lblShell: TLabel;
    /// <summary>Chooses cmd.</summary>
    rbCmd: TRadioButton;
    /// <summary>Chooses Windows PowerShell.</summary>
    rbWindowsPowerShell: TRadioButton;
    /// <summary>Chooses PowerShell 7.</summary>
    rbPowerShell: TRadioButton;
    /// <summary>Opens the font dialog.</summary>
    btnFont: TBitBtn;
    /// <summary>Labels the text colour.</summary>
    lblTextColor: TLabel;
    /// <summary>The text colour.</summary>
    cbTextColor: TColorBox;
    /// <summary>Labels the background colour.</summary>
    lblBackColor: TLabel;
    /// <summary>The background colour.</summary>
    cbBackColor: TColorBox;
    /// <summary>Shows the font, in the colours.</summary>
    pnlSample: TPanel;
    /// <summary>Lets the user choose the font.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnFontClick( Sender: TObject );
    /// <summary>Takes a colour change.</summary>
    /// <param name="Sender">The colour box.</param>
    procedure ColorChange( Sender: TObject );
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).</summary>
    FConfig: TObject;
    /// <summary>The settings being edited, saved by <see cref="SaveData"/>.</summary>
    FSettings: TConsoleSettings;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TConsoleConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TConsoleConfig.</exception>
    function Config: TObject;
    /// <summary>The radio button of a shell.</summary>
    /// <param name="AShell">The shell.</param>
    /// <returns>Its button.</returns>
    /// <exception cref="ConsoleCore.EConsoleError">A shell this page does not know.</exception>
    function ShellButton( const AShell: TConsoleShell ): TRadioButton;
    /// <summary>Shows the font and colours on the sample.</summary>
    procedure UpdateSample;
  public
    /// <summary>Receives the TConsoleConfig instance to edit.</summary>
    /// <param name="UserData">A TConsoleConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the controls; a shell that is not installed cannot be chosen.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TConsoleConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the controls into the configuration and applies them to the window at once.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TConsoleConfig.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, Vcl.Dialogs,
  ConsoleFeature;

{$R *.dfm}

{ TFrameOptionPageConsole }

function TFrameOptionPageConsole.Config: TObject;
begin

  if FConfig is not TConsoleConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageConsole: no TConsoleConfig to edit' );
  Result            := FConfig;

end;

function TFrameOptionPageConsole.ShellButton( const AShell: TConsoleShell ): TRadioButton;
begin

  case AShell of
    csCmd: Result   := rbCmd;
    csWindowsPowerShell: Result := rbWindowsPowerShell;
    csPowerShell: Result := rbPowerShell;
  else
    raise EConsoleError.CreateFmt( 'TFrameOptionPageConsole: unknown shell %d', [ Ord( AShell ) ] );
  end;

end;

procedure TFrameOptionPageConsole.SetUserData( UserData: TObject );
begin

  FConfig           := UserData;

end;

procedure TFrameOptionPageConsole.LoadData;
begin

  FSettings         := TConsoleConfig( Config ).Settings;
  for var eShell := Low( TConsoleShell ) to High( TConsoleShell ) do
  begin
    var rbShell     := ShellButton( eShell );
    var sPath       : string;
    rbShell.Enabled := FindShell( eShell, sPath );
    // The three names start with different letters, free on this page
    if rbShell.Enabled then
      rbShell.Caption := '&' + ShellDisplayName( eShell )
    else
      rbShell.Caption := '&' + ShellDisplayName( eShell ) + ' (not installed)';
    rbShell.Checked := eShell = FSettings.Shell;
  end;
  cbTextColor.Selected := FSettings.TextColor;
  cbBackColor.Selected := FSettings.BackColor;
  UpdateSample;

end;

procedure TFrameOptionPageConsole.SaveData;
begin

  for var eShell := Low( TConsoleShell ) to High( TConsoleShell ) do
    if ShellButton( eShell ).Checked then FSettings.Shell := eShell;
  TConsoleConfig( Config ).Settings := FSettings;
  TConsoleConfig( Config ).Save;
  TConsoleConfig( Config ).ApplySettings;

end;

procedure TFrameOptionPageConsole.Selected;
begin
end;

procedure TFrameOptionPageConsole.Unselected;
begin
end;

procedure TFrameOptionPageConsole.UpdateSample;
begin

  pnlSample.Caption := Format( 'C:\Projects> dir    (%s, %d pt)', [ FSettings.FontName, FSettings.FontSize ] );
  pnlSample.Font.Name := FSettings.FontName;
  pnlSample.Font.Size := FSettings.FontSize;
  pnlSample.Font.Color := FSettings.TextColor;
  pnlSample.Color   := FSettings.BackColor;

end;

procedure TFrameOptionPageConsole.btnFontClick( Sender: TObject );
begin

  var oDialog       := TFontDialog.Create( nil );
  try
    oDialog.Options := [ fdFixedPitchOnly, fdForceFontExist, fdLimitSize ];
    oDialog.MinFontSize := cMinConsoleFontSize;
    oDialog.MaxFontSize := cMaxConsoleFontSize;
    oDialog.Font.Name := FSettings.FontName;
    oDialog.Font.Size := FSettings.FontSize;
    if oDialog.Execute then
    begin
      FSettings.FontName := oDialog.Font.Name;
      FSettings.FontSize := oDialog.Font.Size;
      UpdateSample;
    end;
  finally
    oDialog.Free;
  end;

end;

procedure TFrameOptionPageConsole.ColorChange( Sender: TObject );
begin

  FSettings.TextColor := cbTextColor.Selected;
  FSettings.BackColor := cbBackColor.Selected;
  UpdateSample;

end;

end.
