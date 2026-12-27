{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageCompilerProgress;

/// <summary>
/// Options page frame that exposes the user-configurable settings of the CompileProgress
/// plug-in ( progress bar, build statistics, style checks, compiler unit-cache release,
/// auto-save, etc. ) inside the DDevExtensions options dialog.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, FrmeBase, Vcl.StdCtrls, Vcl.ExtCtrls,
  TreePages, CompileProgress;

type
  /// <summary>
  /// Frame implementing ITreePageComponent for the "Compilation" page in the options tree.
  /// Loads and saves settings against the associated TCompileProgress instance.
  /// </summary>
  TFrameOptionPageCompilerProgress = class( TFrameBase, ITreePageComponent )
    /// <summary>Saves all modified files automatically after a successful compile.</summary>
    chkAutoSaveAfterSuccessfulCompile: TCheckBox;
    /// <summary>Releases the compiler unit cache of other projects to recover memory.</summary>
    chkReleaseCompilerUnitCache: TCheckBox;
    /// <summary>Limits cache release to high-memory situations only.</summary>
    chkReleaseCompilerUnitCacheHigh: TCheckBox;
    /// <summary>Enables the per-unit build statistics tracker.</summary>
    chkEnableBuildStatistics: TCheckBox;
    /// <summary>Shows the build statistics dialog automatically after each compile.</summary>
    chkShowBuildStatisticsAfterCompile: TCheckBox;
    /// <summary>Runs the code-style checker after each successful compile.</summary>
    chkRunStyleCheckAfterCompile: TCheckBox;
    /// <summary>Enables or disables the high-memory-only check box based on the parent option.</summary>
    /// <param name="Sender">The check box that was clicked.</param>
    procedure chkReleaseCompilerUnitCacheClick( Sender: TObject );
    /// <summary>Enables or disables build-statistics related options based on the parent option.</summary>
    /// <param name="Sender">The check box that was clicked.</param>
    procedure chkEnableBuildStatisticsClick( Sender: TObject );
  private
    /// <summary>Plug-in configuration object whose properties are bound to this frame.</summary>
    FCompileProgress: TCompileProgress;
    /// <summary>Stacks the visible controls top to bottom and gives each the page's width ( anchored to its right
    /// edge ), so a caption is not cut off in the IDE's wider font.</summary>
    procedure ArrangeControls;
    /// <summary>Refuses to go on without the settings to edit.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TCompileProgress.</exception>
    procedure CheckConfig;
  public
    /// <summary>Loads the plug-in settings into the visual controls.</summary>
    procedure LoadData;
    /// <summary>Persists the values from the visual controls back into the plug-in configuration.</summary>
    procedure SaveData;
    /// <summary>Called when this options page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when this options page is no longer selected.</summary>
    procedure Unselected;
    /// <summary>Receives the TCompileProgress instance that this page edits.</summary>
    /// <param name="UserData">A TCompileProgress instance.</param>
    procedure SetUserData( UserData: TObject );
  end;

implementation

uses
  System.Math;

{$R *.dfm}

{ TFrameOptionPageCompilerProgress }

procedure TFrameOptionPageCompilerProgress.SetUserData( UserData: TObject );
begin
  // LoadData and SaveData refuse a wrong object with a message rather than an access violation
  if ( UserData is TCompileProgress ) then
    FCompileProgress := TCompileProgress( UserData )
  else
    FCompileProgress := nil;
end;

procedure TFrameOptionPageCompilerProgress.CheckConfig;
begin
  if not Assigned( FCompileProgress ) then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageCompilerProgress: no TCompileProgress to edit' );
end;

procedure TFrameOptionPageCompilerProgress.chkReleaseCompilerUnitCacheClick( Sender: TObject );
begin
  inherited;
  chkReleaseCompilerUnitCacheHigh.Enabled := chkReleaseCompilerUnitCache.Checked;
end;

procedure TFrameOptionPageCompilerProgress.chkEnableBuildStatisticsClick( Sender: TObject );
begin
  inherited;
  chkShowBuildStatisticsAfterCompile.Enabled := chkEnableBuildStatistics.Checked;
  chkRunStyleCheckAfterCompile.Enabled := chkEnableBuildStatistics.Checked;
end;

procedure TFrameOptionPageCompilerProgress.ArrangeControls;
const
  cMargin           = 8;
  cGap              = 4;
begin
  var Top           := chkReleaseCompilerUnitCache.Top;
  // In the order the page shows them
  for var Control in TArray<TControl>.Create( chkReleaseCompilerUnitCache, chkReleaseCompilerUnitCacheHigh,
    chkAutoSaveAfterSuccessfulCompile, chkEnableBuildStatistics, chkShowBuildStatisticsAfterCompile, chkRunStyleCheckAfterCompile ) do
    if Control.Visible then
    begin
      Control.SetBounds( Control.Left, Top, Max( pnlClient.ClientWidth - Control.Left - cMargin, Control.Width ),
        Control.Height );
      Control.Anchors := [ akLeft, akTop, akRight ];
      Inc( Top, Control.Height + cGap );
    end;
end;

procedure TFrameOptionPageCompilerProgress.LoadData;
begin
  CheckConfig;

  chkReleaseCompilerUnitCache.Checked := FCompileProgress.ReleaseCompilerUnitCache;
  chkReleaseCompilerUnitCacheHigh.Checked := FCompileProgress.ReleaseCompilerUnitCacheHigh;
  chkReleaseCompilerUnitCacheHigh.Enabled := chkReleaseCompilerUnitCache.Checked;

  chkAutoSaveAfterSuccessfulCompile.Checked := FCompileProgress.AutoSaveAfterSuccessfulCompile;

  chkEnableBuildStatistics.Checked := FCompileProgress.EnableBuildStatistics;
  chkShowBuildStatisticsAfterCompile.Checked := FCompileProgress.ShowBuildStatisticsAfterCompile;
  chkShowBuildStatisticsAfterCompile.Enabled := chkEnableBuildStatistics.Checked;
  chkRunStyleCheckAfterCompile.Checked := FCompileProgress.RunStyleCheckAfterCompile;
  chkRunStyleCheckAfterCompile.Enabled := chkEnableBuildStatistics.Checked;

  ArrangeControls;
{$IFDEF CPUX64}
  // Release compiler unit cache needs a code redirect, which installs nothing on the 64-bit IDE.  Make that
  // explicit rather than letting the user rely on an option that never runs.  The other options run there.
  for var LControl in TArray<TControl>.Create( chkReleaseCompilerUnitCache, chkReleaseCompilerUnitCacheHigh ) do
  begin
    LControl.Enabled := False;
    LControl.Hint   := 'Not available on the 64-bit IDE';
    LControl.ShowHint := True;
  end;
{$ENDIF}
end;

procedure TFrameOptionPageCompilerProgress.SaveData;
begin
  CheckConfig;

  FCompileProgress.ReleaseCompilerUnitCache := chkReleaseCompilerUnitCache.Checked;
  FCompileProgress.ReleaseCompilerUnitCacheHigh := chkReleaseCompilerUnitCacheHigh.Checked;
  FCompileProgress.AutoSaveAfterSuccessfulCompile := chkAutoSaveAfterSuccessfulCompile.Checked;
  FCompileProgress.EnableBuildStatistics := chkEnableBuildStatistics.Checked;
  FCompileProgress.ShowBuildStatisticsAfterCompile := chkShowBuildStatisticsAfterCompile.Checked;
  FCompileProgress.RunStyleCheckAfterCompile := chkRunStyleCheckAfterCompile.Checked;
  FCompileProgress.Save;
end;

procedure TFrameOptionPageCompilerProgress.Selected;
begin
end;

procedure TFrameOptionPageCompilerProgress.Unselected;
begin
end;

end.

