{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for Action Hints                                              *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Options page frame for Action Hints ( its Active tick box, and whether the feature has joined the IDE's hint event
/// ), shown under Tools > Options > Third Party > DDevExtensions.
/// </summary>
unit FrmeOptionPageActionHints;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  TreePages, FrmeBase;

type
  /// <summary>Frame implementing ITreePageComponent for the Action Hints options page.</summary>
  TFrameOptionPageActionHints = class( TFrameBase, ITreePageComponent )
    /// <summary>Switches the feature on or off; bound to TActionHintsConfig.Active.</summary>
    cbxActive: TCheckBox;
    /// <summary>Says whether the feature is in place, or why not.</summary>
    lblState: TLabel;
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).
    /// </summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TActionHintsConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActionHintsConfig.</exception>
    function Config: TObject;
    /// <summary>Shows whether the feature is in place.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActionHintsConfig.</exception>
    procedure ShowState;
  public
    /// <summary>Receives the TActionHintsConfig instance to edit.</summary>
    /// <param name="UserData">A TActionHintsConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the tick box.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActionHintsConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the tick box into the configuration and joins or leaves the hint event at once.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TActionHintsConfig.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils,
  ActionHintsFeature;

{$R *.dfm}

{ TFrameOptionPageActionHints }

function TFrameOptionPageActionHints.Config: TObject;
begin

  if FConfig is not TActionHintsConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageActionHints: no TActionHintsConfig to edit' );
  Result            := FConfig;

end;

procedure TFrameOptionPageActionHints.ShowState;
begin

  var oSettings     := TActionHintsConfig( Config );
  if oSettings.Joined then
    lblState.Caption := 'In place: hints of controls bound to an action show the action''s own text.'
  else if oSettings.Active then
    lblState.Caption := 'Not in place: the IDE''s hint event no longer reaches TApplicationEvents handlers ( see the '
      + 'Messages view ).'
  else
    lblState.Caption := 'Off.';

end;

procedure TFrameOptionPageActionHints.SetUserData( UserData: TObject );
begin

  FConfig           := UserData;

end;

procedure TFrameOptionPageActionHints.LoadData;
begin

  cbxActive.Checked := TActionHintsConfig( Config ).Active;
  ShowState;

end;

procedure TFrameOptionPageActionHints.SaveData;
begin

  var oSettings     := TActionHintsConfig( Config );
  oSettings.Active  := cbxActive.Checked;
  oSettings.Save;
  oSettings.ApplySettings;

end;

procedure TFrameOptionPageActionHints.Selected;
begin
end;

procedure TFrameOptionPageActionHints.Unselected;
begin
end;

end.
