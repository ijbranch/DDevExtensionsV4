{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch                                                        *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageEmptyHandler;

/// <summary>
/// Tree-page options frame for the Empty Event Handler Detector. Presents a single enable toggle
/// and persists it via the underlying plugin.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.Classes, Vcl.Controls, Vcl.StdCtrls, TreePages, FrmeBase, Vcl.ExtCtrls;

type
  /// <summary>Options frame for the Empty Event Handler Detector plugin.</summary>
  TFrameOptionPageEmptyHandler = class( TFrameBase, ITreePageComponent )
    /// <summary>Enable toggle for the plugin.</summary>
    chkEnabled: TCheckBox;
    /// <summary>Informational label describing the detector.</summary>
    lblInfo: TLabel;
  private
    /// <summary>Generic reference to the plugin instance (typed at runtime).</summary>
    FPlugin: TObject;
    /// <summary>The plugin edited, checked.</summary>
    /// <returns>A <c>TEmptyEventHandlerDetectorPlugin</c>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given none.</exception>
    function Plugin: TObject;
  public
    /// <summary>Captures the plugin instance passed in by the options dialog.</summary>
    /// <param name="UserData">The owning <c>TEmptyEventHandlerDetectorPlugin</c>.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads control state from the plugin.</summary>
    procedure LoadData;
    /// <summary>Writes control state back to the plugin and persists it.</summary>
    procedure SaveData;
    /// <summary>Called when the page becomes visible (no-op).</summary>
    procedure Selected;
    /// <summary>Called when the page is hidden (no-op).</summary>
    procedure Unselected;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, EmptyEventHandlerDetector;

{ TFrameOptionPageEmptyHandler }

function TFrameOptionPageEmptyHandler.Plugin: TObject;
begin
  if FPlugin is not TEmptyEventHandlerDetectorPlugin then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageEmptyHandler: no TEmptyEventHandlerDetectorPlugin to edit' );
  Result            := FPlugin;
end;

procedure TFrameOptionPageEmptyHandler.SetUserData( UserData: TObject );
begin
  FPlugin           := UserData;
end;

procedure TFrameOptionPageEmptyHandler.LoadData;
begin
  chkEnabled.Checked := TEmptyEventHandlerDetectorPlugin( Plugin ).Enabled;
end;

procedure TFrameOptionPageEmptyHandler.SaveData;
begin
  var oPlugin       := TEmptyEventHandlerDetectorPlugin( Plugin );
  oPlugin.Enabled   := chkEnabled.Checked;
  oPlugin.Save;
end;

procedure TFrameOptionPageEmptyHandler.Selected;
begin
end;

procedure TFrameOptionPageEmptyHandler.Unselected;
begin
end;

end.

