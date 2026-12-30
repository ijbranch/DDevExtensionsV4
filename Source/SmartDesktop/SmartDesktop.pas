{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Smart Desktops, by Jeremy North ( JED          *}
{* Software ).  Written anew for Plus Pack ( PP.AddIn.SmartDesktop ), a later *}
{* project, and moved here in 4.5.4; no code of XE Plus Pack's is used.       *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Smart Desktop: chooses the desktops Delphi opens with by the number of monitors.  It works once, as the expert
/// loads ( an expert loader, run inside <c>InitWizard</c> ): Delphi 13 reads the <c>Session</c> values naming its
/// desktops only after the experts have loaded ( proved by Plus Pack, 2026-12-12 ), so writing them here decides the
/// desktops this session opens with.  The rules are in <see cref="SmartDesktopCore"/>.
/// </summary>
unit SmartDesktop;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, TreePages, PluginConfig;

type
  /// <summary>The Smart Desktop feature: its settings and the start-up write.</summary>
  TSmartDesktopConfig = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Active"/>.</summary>
    FActive: Boolean;
    /// <summary>Backing field for <see cref="Desktops"/>.</summary>
    FDesktops: TStrings;
    /// <summary>Setter for <see cref="Desktops"/>: copies the lines.</summary>
    /// <param name="Value">The lines to copy.</param>
    procedure SetDesktops( const Value: TStrings );
  protected
    /// <summary>Sets the defaults: on, and no desktop chosen.</summary>
    procedure Init; override;
    /// <summary>Returns the options page used to edit this feature's settings.</summary>
    /// <returns>The Smart Desktop options page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Creates the configuration and loads its settings.  It writes nothing: see
    /// <see cref="ApplyDesktops"/>.</summary>
    constructor Create;
    /// <summary>Frees the configuration and its list.</summary>
    destructor Destroy; override;
    /// <summary>Writes the Session values the settings call for at today's monitor count into the running IDE's own
    /// key ( its base registry key, which follows a <c>-r</c> profile ).  Nothing is written when switched off or
    /// nothing applies.</summary>
    /// <exception cref="System.Win.Registry.ERegistryException">The Session key or a value cannot be written.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The IDE's desktop folder cannot be listed.</exception>
    procedure ApplyDesktops;
  published
    /// <summary>True while Smart Desktop chooses the desktops at start-up.</summary>
    property Active: Boolean read FActive write FActive;
    /// <summary>The desktops chosen, as <c>Monitors2.Debug=Name</c> lines ( see
    /// <see cref="SmartDesktopCore.TSmartDesktopSettings.LoadChoices"/> ).</summary>
    property Desktops: TStrings read FDesktops write SetDesktops;
  end;

/// <summary>
/// Starts or stops Smart Desktop.  Started as the expert loads, it writes the Session values at once; a registry or
/// file-system refusal is reported once the IDE's message loop runs ( never a modal box behind the splash screen ),
/// and the rest of DDevExtensions loads.
/// </summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
procedure InitPlugin( Unload: Boolean );

/// <summary>The IDE's folder of desktop files ( <c>*.dst</c> ).</summary>
/// <returns>The running IDE's application-data folder.</returns>
function DesktopFolder: string;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Math, System.Win.Registry, Vcl.Forms, ToolsAPI,
  Main, SmartDesktopCore, FrmeOptionPageSmartDesktop;

var
  /// <summary>The feature, while it is started.</summary>
  SmartDesktopConfig: TSmartDesktopConfig;

/// <summary>Reports a failure to set the desktops: logged at once, and shown once the IDE's message loop runs.  This
/// runs as the expert loads, behind the splash screen, where a modal box could hide and the IDE look hung.</summary>
/// <param name="E">The failure.</param>
procedure ReportLater( const E: Exception );
begin
  var sText         := Format( 'Smart Desktop could not set this session''s desktops (%s: %s).',
    [ E.ClassName, E.Message ] );
  OutputDebugString( PChar( 'DDevExtensions: ' + sText ) );
  TThread.ForceQueue( nil,
    procedure
    begin
      Application.MessageBox( PChar( sText ), 'DDevExtensions', MB_OK or MB_ICONWARNING );
    end );
end;

procedure InitPlugin( Unload: Boolean );
begin
  if Unload then
  begin
    FreeAndNil( SmartDesktopConfig );
    Exit;
  end;
  try
    SmartDesktopConfig := TSmartDesktopConfig.Create;
    SmartDesktopConfig.ApplyDesktops;
  except
    // The registry or the file system refused ( the environment, not a bug of ours ): say so, and let the rest of
    // DDevExtensions load.  The settings stay, so the options page can still change them
    on E: ERegistryException do
      ReportLater( E );
    on E: EInOutError do
      ReportLater( E );
    on E: EOSError do
      ReportLater( E );
    // Anything else is a defect, and stays loud: raised again once the IDE's message loop runs, so the IDE reports it
    // as its own, rather than here, where a modal box would sit behind the splash screen ( loader lock )
    on Exception do
    begin
      var oFailure  := Exception( AcquireExceptionObject );
      OutputDebugString( PChar( 'DDevExtensions: Smart Desktop failed as it loaded: ' + oFailure.ClassName + ': '
        + oFailure.Message ) );
      TThread.ForceQueue( nil,
        procedure
        begin
          raise oFailure;
        end );
    end;
  end;
end;

function DesktopFolder: string;
begin
  Result            := ( BorlandIDEServices as IOTAServices ).GetApplicationDataDirectory;
end;

{ TSmartDesktopConfig }

constructor TSmartDesktopConfig.Create;
begin
  inherited Create( AppDataDirectory + '\SmartDesktop.xml', 'SmartDesktop' );
end;

destructor TSmartDesktopConfig.Destroy;
begin
  try
    inherited Destroy;
  finally
    FDesktops.Free;
  end;
end;

procedure TSmartDesktopConfig.Init;
begin
  inherited Init;
  // Init runs inside the inherited constructor, before the settings load
  if FDesktops = nil then
    FDesktops       := TStringList.Create;
  FDesktops.Clear;
  FActive           := True;
end;

procedure TSmartDesktopConfig.SetDesktops( const Value: TStrings );
begin
  FDesktops.Assign( Value );
end;

function TSmartDesktopConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Smart Desktop', TFrameOptionPageSmartDesktop, Self );
end;

procedure TSmartDesktopConfig.ApplyDesktops;
begin
  if not FActive then
    Exit;
  var oSettings     := TSmartDesktopSettings.Create;
  try
    oSettings.LoadChoices( FDesktops );
    // Windows reports at least one monitor; a 0 from a remote or headless session is taken as one
    var aWrites     := oSettings.SessionWrites( Max( 1, Screen.MonitorCount ), TSmartDesktopSettings.DesktopsIn( DesktopFolder ) );
    // The base key follows a -r profile, whose desktops are its own
    WriteSessionValues( ( BorlandIDEServices as IOTAServices ).GetBaseRegistryKey + '\' + cSessionKeyName, aWrites );
  finally
    oSettings.Free;
  end;
end;

end.
