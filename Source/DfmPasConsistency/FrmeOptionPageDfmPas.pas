{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch                                                        *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageDfmPas;

/// <summary>
/// Tree-page options frame for the DFM/PAS Consistency plugin. Presents a single enable toggle
/// and persists it via the underlying plugin.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.Classes, Vcl.Controls, Vcl.StdCtrls, TreePages, FrmeBase, Vcl.ExtCtrls;

type
  /// <summary>Options frame for the DFM/PAS Consistency plugin.</summary>
  TFrameOptionPageDfmPas = class( TFrameBase, ITreePageComponent )
    /// <summary>Enable toggle for the plugin.</summary>
    chkEnabled: TCheckBox;
    /// <summary>Informational label describing the consistency check.</summary>
    lblInfo: TLabel;
  private
    /// <summary>Generic reference to the plugin instance (typed at runtime).</summary>
    FPlugin: TObject;
    /// <summary>The plugin edited, checked.</summary>
    /// <returns>A <c>TDfmPasConsistencyPlugin</c>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given none.</exception>
    function Plugin: TObject;
  public
    /// <summary>Captures the plugin instance passed in by the options dialog.</summary>
    /// <param name="UserData">The owning <c>TDfmPasConsistencyPlugin</c>.</param>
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
  System.SysUtils, DfmPasConsistency;

{ TFrameOptionPageDfmPas }

function TFrameOptionPageDfmPas.Plugin: TObject;
begin
  if FPlugin is not TDfmPasConsistencyPlugin then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageDfmPas: no TDfmPasConsistencyPlugin to edit' );
  Result            := FPlugin;
end;

procedure TFrameOptionPageDfmPas.SetUserData( UserData: TObject );
begin
  FPlugin           := UserData;
end;

procedure TFrameOptionPageDfmPas.LoadData;
begin
  chkEnabled.Checked := TDfmPasConsistencyPlugin( Plugin ).Enabled;
end;

procedure TFrameOptionPageDfmPas.SaveData;
begin
  var oPlugin       := TDfmPasConsistencyPlugin( Plugin );
  oPlugin.Enabled   := chkEnabled.Checked;
  oPlugin.Save;
end;

procedure TFrameOptionPageDfmPas.Selected;
begin
end;

procedure TFrameOptionPageDfmPas.Unselected;
begin
end;

end.

