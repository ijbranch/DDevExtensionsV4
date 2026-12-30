{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit DiagnosticCommand;

/// <summary>
/// Tools > DDevExtensions > Copy Diagnostic Report: collects the facts for <c>DiagnosticReport</c> from the running IDE and
/// puts the report on the clipboard.  Nothing is sent anywhere.
/// </summary>

interface

/// <summary>Puts the diagnostic report on the clipboard and says so.  When another program holds the clipboard, a message
/// says that instead.</summary>
/// <param name="ASettingsFolder">The plug-in's settings folder, where the shutdown log is.</param>
procedure CopyDiagnosticReport( const ASettingsFolder: string );

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Win.Registry, Vcl.Clipbrd, Vcl.Dialogs, ToolsAPI,
  AppConsts, DiagnosticReport, FeatureSwitches, StartupNotices, TextDecoding, UnitVersionInfo;

/// <summary>The file version of a loaded module, for the report.</summary>
/// <param name="AModule">The module.</param>
/// <returns>All four numbers, or <c>unknown</c> when it has no readable version.</returns>
function VersionForReport( AModule: HMODULE ): string;
begin
  try
    Result          := FileVersionOf( AModule );
  except
    // The report is made when something is wrong: a file without a version is a finding, no reason to have none
    on EInvalidVersionResource do
      Result        := 'unknown';
  end;
end;

/// <summary>The names of the other plug-ins registered with the running IDE.</summary>
/// <returns>The names, sorted.</returns>
function OtherPluginNames: TArray<string>;
begin
  var oNames        := TStringList.Create;
  try
    var oRegistry   := TRegistry.Create( KEY_READ );
    try
      var sKey      := ( BorlandIDEServices as IOTAServices ).GetBaseRegistryKey + '\Experts' {$IFDEF WIN64} + ' x64' {$ENDIF};
      if oRegistry.OpenKeyReadOnly( sKey ) then
        oRegistry.GetValueNames( oNames );
    finally
      oRegistry.Free;
    end;
    for var iIndex := oNames.Count - 1 downto 0 do
      if oNames[ iIndex ].StartsWith( 'DDevExtensions', True ) then
        oNames.Delete( iIndex );
    oNames.Sort;
    Result          := oNames.ToStringArray;
  finally
    oNames.Free;
  end;
end;

/// <summary>Reads the shutdown log.  Only the 64-bit IDE writes one.</summary>
/// <param name="ASettingsFolder">The folder it is in.</param>
/// <returns>Its text, or why it cannot be read; empty when there is none.</returns>
function ShutdownLogText( const ASettingsFolder: string ): string;
begin
  Result            := '';
{$IFDEF WIN64}
  var sFile         := ASettingsFolder + '\Win64Shutdown.log';
  if FileExists( sFile ) then
    try
      Result        := DecodeSourceText( TFile.ReadAllBytes( sFile ) ); // a damaged line must not cost the whole report
    except
      // Another program has it open; the rest of the report is still of use
      on E: EInOutError do
        Result      := 'cannot be read: ' + E.Message;
      on E: EStreamError do
        Result      := 'cannot be read: ' + E.Message;
      on E: EEncodingError do
        Result      := 'cannot be read: ' + E.Message;
    end;
{$ENDIF WIN64}
end;

/// <summary>Collects what the report is made of.</summary>
/// <param name="ASettingsFolder">The plug-in's settings folder.</param>
/// <returns>The facts.</returns>
function CollectFacts( const ASettingsFolder: string ): TDiagnosticFacts;
begin
  Result            := Default( TDiagnosticFacts );
  Result.PluginVersion := sPluginVersion;
  Result.Is64Bit    := {$IFDEF WIN64} True {$ELSE} False {$ENDIF};
  Result.IdeVersion := VersionForReport( GetModuleHandle( nil ) );
  // The variable lives in designide, whatever number its file name carries
  Result.DesignIdeVersion := VersionForReport( FindHInstance( @BorlandIDEServices ) );
  Result.WindowsVersion := TOSVersion.ToString;
  var oSwitches     := TFeatureSwitches.Create( GetEnvironmentVariable( CDisabledFeaturesVariable ) );
  try
    for var sFeature in AllFeatureNames do
      if oSwitches.IsDisabled( sFeature ) then
        Result.DisabledFeatures := Result.DisabledFeatures + [ sFeature ];
    Result.UnknownFeatureCount := Length( oSwitches.UnknownNames );
    // The start-up notice about them names them
    Result.PrivateNames := oSwitches.UnknownNames;
  finally
    oSwitches.Free;
  end;
  Result.OtherPlugins := OtherPluginNames;
  Result.Notices    := UserNotices.Given;
  Result.ShutdownLog := ShutdownLogText( ASettingsFolder );
  // The profile folder can carry another name than the user has now
  Result.PrivateNames := Result.PrivateNames + [ GetEnvironmentVariable( 'USERNAME' ),
    ExtractFileName( GetEnvironmentVariable( 'USERPROFILE' ) ), GetEnvironmentVariable( 'COMPUTERNAME' ),
    GetEnvironmentVariable( 'USERDOMAIN' ) ];
end;

procedure CopyDiagnosticReport( const ASettingsFolder: string );
begin
  var sReport       := DiagnosticReportText( CollectFacts( ASettingsFolder ) );
  try
    Clipboard.AsText := sReport;
  except
    // Another program can hold the clipboard for a moment
    on E: EClipboardException do
    begin
      ShowMessage( 'The report could not be copied to the clipboard.  Please try again.' + sLineBreak + sLineBreak + E.Message );
      Exit;
    end;
  end;
  ShowMessage( 'The diagnostic report is on the clipboard.  Paste it into your problem report.' + sLineBreak + sLineBreak +
    'File paths, your user name and the computer''s name are taken out as far as they can be recognised, and nothing was sent ' +
    'anywhere.  Everybody can read a problem report, so please look through the text before you post it.' );
end;

end.
