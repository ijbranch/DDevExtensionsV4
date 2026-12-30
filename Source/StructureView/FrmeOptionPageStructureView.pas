{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for Structure View collapse                                   *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Options page frame for Structure View collapse ( Active, give the tree the focus after the shortcut, auto-collapse
/// on an editor switch ), shown under Tools > Options > Third Party > DDevExtensions.  The shortcut itself is edited
/// on the Key Bindings page; this page shows it.
/// </summary>
unit FrmeOptionPageStructureView;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  TreePages, FrmeBase;

type
  /// <summary>Frame implementing ITreePageComponent for the Structure View options page.</summary>
  TFrameOptionPageStructureView = class( TFrameBase, ITreePageComponent )
    /// <summary>Switches the feature on or off; bound to TStructureViewConfig.Active.</summary>
    cbxActive: TCheckBox;
    /// <summary>Gives the tree the focus after the shortcut; bound to TStructureViewConfig.MakeActive.</summary>
    cbxMakeActive: TCheckBox;
    /// <summary>Collapses on a switch to the source editor; bound to TStructureViewConfig.AutoCollapse.</summary>
    cbxAutoCollapse: TCheckBox;
    /// <summary>Shows the collapse shortcut and where to change it.</summary>
    lblShortCut: TLabel;
    /// <summary>Enables the dependent tick boxes to match Active.</summary>
    /// <param name="Sender">The Active tick box.</param>
    procedure cbxActiveClick( Sender: TObject );
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).</summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TStructureViewConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TStructureViewConfig.</exception>
    function Config: TObject;
    /// <summary>Shows the stored collapse shortcut.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TStructureViewConfig.</exception>
    procedure ShowShortCut;
  public
    /// <summary>Receives the TStructureViewConfig instance to edit.</summary>
    /// <param name="UserData">A TStructureViewConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the tick boxes and shows the shortcut.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TStructureViewConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the tick boxes into the configuration and applies them at once.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TStructureViewConfig.</exception>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard or editor services.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page: shows the shortcut again, which the Key Bindings page
    /// may have changed.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TStructureViewConfig.</exception>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils,
  StructureViewCollapse, StructureViewCollapseCore;

{$R *.dfm}

{ TFrameOptionPageStructureView }

function TFrameOptionPageStructureView.Config: TObject;
begin
  if FConfig is not TStructureViewConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageStructureView: no TStructureViewConfig to edit' );
  Result            := FConfig;
end;

procedure TFrameOptionPageStructureView.SetUserData( UserData: TObject );
begin
  FConfig           := UserData;
end;

procedure TFrameOptionPageStructureView.ShowShortCut;
begin
  lblShortCut.Caption := Format( 'Collapse shortcut: %s ( set it on the Key Bindings page )',
    [ CollapseShortCutText( TStructureViewConfig( Config ).CollapseShortCut ) ] );
end;

procedure TFrameOptionPageStructureView.cbxActiveClick( Sender: TObject );
begin
  cbxMakeActive.Enabled := cbxActive.Checked;
  cbxAutoCollapse.Enabled := cbxActive.Checked;
end;

procedure TFrameOptionPageStructureView.LoadData;
begin
  var Settings      := TStructureViewConfig( Config );
  cbxActive.Checked := Settings.Active;
  cbxMakeActive.Checked := Settings.MakeActive;
  cbxAutoCollapse.Checked := Settings.AutoCollapse;
  cbxActiveClick( cbxActive );
  ShowShortCut;
end;

procedure TFrameOptionPageStructureView.SaveData;
begin
  var Settings      := TStructureViewConfig( Config );
  Settings.Active   := cbxActive.Checked;
  Settings.MakeActive := cbxMakeActive.Checked;
  Settings.AutoCollapse := cbxAutoCollapse.Checked;
  Settings.Save;
  Settings.ApplySettings;
end;

procedure TFrameOptionPageStructureView.Selected;
begin
  ShowShortCut;
end;

procedure TFrameOptionPageStructureView.Unselected;
begin
end;

end.
