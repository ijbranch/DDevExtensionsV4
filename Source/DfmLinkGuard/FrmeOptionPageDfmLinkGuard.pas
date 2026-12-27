{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageDfmLinkGuard;

/// <summary>Options page of the DFM Link Guard: one switch and what the guard does.</summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, TreePages, FrmeBase;

type
  /// <summary>Options frame of the DFM Link Guard.</summary>
  TFrameOptionPageDfmLinkGuard = class( TFrameBase, ITreePageComponent )
    /// <summary>Turns the guard on or off.</summary>
    chkActive: TCheckBox;
    /// <summary>What the guard checks and where its warnings appear.</summary>
    lblInfo: TLabel;
  private
    /// <summary>The <c>TDfmLinkGuardPlugin</c> passed in by the options dialog.</summary>
    FPlugin: TObject;
    /// <summary>The plugin edited, checked.</summary>
    /// <returns>A <c>TDfmLinkGuardPlugin</c>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given none.</exception>
    function Plugin: TObject;
  public
    /// <summary>Keeps the plug-in the options dialog passes in.</summary>
    /// <param name="UserData">The owning <c>TDfmLinkGuardPlugin</c>.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Shows the plug-in's setting.</summary>
    procedure LoadData;
    /// <summary>Writes the setting back to the plug-in and saves it.</summary>
    procedure SaveData;
    /// <summary>Called when the page is shown; nothing to do.</summary>
    procedure Selected;
    /// <summary>Called when the page is hidden; nothing to do.</summary>
    procedure Unselected;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, DfmLinkGuard;

function TFrameOptionPageDfmLinkGuard.Plugin: TObject;
begin
  if FPlugin is not TDfmLinkGuardPlugin then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageDfmLinkGuard: no TDfmLinkGuardPlugin to edit' );
  Result            := FPlugin;
end;

procedure TFrameOptionPageDfmLinkGuard.SetUserData( UserData: TObject );
begin
  FPlugin           := UserData;
end;

procedure TFrameOptionPageDfmLinkGuard.LoadData;
begin
  chkActive.Checked := TDfmLinkGuardPlugin( Plugin ).Active;
end;

procedure TFrameOptionPageDfmLinkGuard.SaveData;
begin
  var oPlugin       := TDfmLinkGuardPlugin( Plugin );
  oPlugin.Active    := chkActive.Checked;
  oPlugin.Save;
end;

procedure TFrameOptionPageDfmLinkGuard.Selected;
begin
end;

procedure TFrameOptionPageDfmLinkGuard.Unselected;
begin
end;

end.
