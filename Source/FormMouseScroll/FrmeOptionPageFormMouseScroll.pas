{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for Form Mouse Scroll                                         *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Options page frame for Form Mouse Scroll ( its Active tick box ), shown under Tools > Options > Third Party >
/// DDevExtensions.
/// </summary>
unit FrmeOptionPageFormMouseScroll;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  TreePages, FrmeBase;

type
  /// <summary>Frame implementing ITreePageComponent for the Form Mouse Scroll options page.</summary>
  TFrameOptionPageFormMouseScroll = class( TFrameBase, ITreePageComponent )
    /// <summary>Switches the feature on or off; bound to TFormMouseScrollConfig.Active.</summary>
    cbxActive: TCheckBox;
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).</summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TFormMouseScrollConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFormMouseScrollConfig.</exception>
    function Config: TObject;
  public
    /// <summary>Receives the TFormMouseScrollConfig instance to edit.</summary>
    /// <param name="UserData">A TFormMouseScrollConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the tick box.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFormMouseScrollConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the tick box into the configuration and installs or removes the hook at once.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TFormMouseScrollConfig.</exception>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to install or remove the hook.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils,
  FormMouseScroll;

{$R *.dfm}

{ TFrameOptionPageFormMouseScroll }

function TFrameOptionPageFormMouseScroll.Config: TObject;
begin
  if FConfig is not TFormMouseScrollConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageFormMouseScroll: no TFormMouseScrollConfig to edit' );
  Result            := FConfig;
end;

procedure TFrameOptionPageFormMouseScroll.SetUserData( UserData: TObject );
begin
  FConfig           := UserData;
end;

procedure TFrameOptionPageFormMouseScroll.LoadData;
begin
  cbxActive.Checked := TFormMouseScrollConfig( Config ).Active;
end;

procedure TFrameOptionPageFormMouseScroll.SaveData;
begin
  var Settings      := TFormMouseScrollConfig( Config );
  Settings.Active   := cbxActive.Checked;
  Settings.Save;
  Settings.ApplySettings;
end;

procedure TFrameOptionPageFormMouseScroll.Selected;
begin
end;

procedure TFrameOptionPageFormMouseScroll.Unselected;
begin
end;

end.
