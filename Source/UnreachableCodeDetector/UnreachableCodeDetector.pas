{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2025 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit UnreachableCodeDetector;

/// <summary>
/// Implements the Unreachable Code Detector DDevExtensions plugin: scans implementation
/// sections looking for code that follows an unconditional control-flow terminator
/// (Exit, Raise, Break, Continue, Halt, Abort) before the next end/else/finally/until.
/// </summary>
/// <remarks>
/// Honours $IFDEF/$IFNDEF/$IF blocks and skips terminators that are conditional (e.g.
/// "if X then Exit;"), assignments to variables named like keywords, and case labels.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Generics.Collections, Vcl.Menus,
  ToolsAPI, TreePages, PluginConfig, Main, MenuGroups, UnreachableCodeCore, ProjectSources, ScannedLines;

type
  /// <summary>
  /// Plugin host: registers the menu item and exposes the entry point for the detector form.
  /// </summary>
  TUnreachableCodeDetectorPlugin = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Enabled"/>.</summary>
    FEnabled: Boolean;
    /// <summary>Owned menu item under the DDevExtensions submenu.</summary>
    FMenuItem: TMenuItem;
    /// <summary>Menu click handler that opens the detector form.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure MenuItemClick( Sender: TObject );
  protected
    /// <summary>Returns the IDE Tools options page for this plugin.</summary>
    /// <returns>The page shown under this plugin in the DDevExtensions options.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises default option values.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the plugin and adds its menu item.</summary>
    constructor Create;
    /// <summary>Frees the menu item.</summary>
    destructor Destroy; override;
    /// <summary>Opens the Unreachable Code Detector form.</summary>
    procedure ShowUnreachableCodeDetector;
  published
    /// <summary>Whether the plugin's features are enabled.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
  end;

/// <summary>
/// Scans every .pas unit of Project and its .dpr, honouring the compiler's predefined symbols for the project's
/// active platform and the project's conditional defines.  Each unit is read from its open editor
/// buffer when it has one, else from disk; a unit that cannot be read is skipped and named.
/// </summary>
/// <param name="Scanner">The scanner; its previous items are discarded.</param>
/// <param name="Project">The project to scan.</param>
/// <param name="OnProgress">Optional progress callback; it can cancel the scan.</param>
/// <param name="Lines">Receives the lines of each unit read.</param>
/// <param name="Unread">Receives the files that could not be read.</param>
/// <returns>True when the scan ran to the end; False when there was no project or it was cancelled.</returns>
function ScanProject( Scanner: TUnreachableCodeScanner; const Project: IOTAProject; OnProgress: TSourceScanProgressEvent;
  Lines: TScannedLines; out Unread: TArray<string> ): Boolean;

/// <summary>Plugin entry point invoked by the IDE host to load or unload the plugin singleton.</summary>
/// <param name="Unload">When True the plugin is unloaded; otherwise it is loaded.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton instance of the Unreachable Code Detector plugin.</summary>
  UnreachableCodeDetectorPlugin: TUnreachableCodeDetectorPlugin;

implementation

uses
  Vcl.Controls, Vcl.Dialogs, ToolsAPIHelpers, AppConsts, IdeUnitSource,
  FrmUnreachableCodeDetector, FrmeOptionPageUnreachableCode;

function ScanProject( Scanner: TUnreachableCodeScanner; const Project: IOTAProject; OnProgress: TSourceScanProgressEvent;
  Lines: TScannedLines; out Unread: TArray<string> ): Boolean;
begin
  Result            := False;
  Unread            := nil;

  if Project = nil then
    Exit;

  Scanner.Clear;

  Scanner.SetTarget( Project.CurrentPlatform, ProjectActiveDefines( Project ) );

  var oIdentity     := ProjectIdentity( Project );
  var oSources      := TList<TPair<string, string>>.Create; // file name, text
  try
    // Pass 1: the routines the project declares, whichever unit they are in
    for var sFileName in GetProjectCodeFiles( Project, [ '.pas' ] ) do
    begin
      if ScanShouldStop( oIdentity, OnProgress, 'Reading: ' + ExtractFileName( sFileName ) ) then
        Exit;

      var sSource: UTF8String;
      if TryReadSource( sFileName, sSource ) then
      begin
        Lines.Remember( sFileName, sSource );
        oSources.Add( TPair<string, string>.Create( sFileName, UTF8ToString( sSource ) ) );
        Scanner.AddProjectSource( oSources.Last.Value );
      end
      else
        Unread      := Unread + [ sFileName ];
    end;

    for var oSource in oSources do
    begin
      if ScanShouldStop( oIdentity, OnProgress, 'Scanning: ' + ExtractFileName( oSource.Key ) ) then
        Exit;
      Scanner.ScanSource( oSource.Value, oSource.Key, ChangeFileExt( ExtractFileName( oSource.Key ), '' ) );
    end;
  finally
    oSources.Free;
  end;

  Result            := True;
end;

{ TUnreachableCodeDetectorPlugin }

constructor TUnreachableCodeDetectorPlugin.Create;
begin

  inherited Create( AppDataDirectory + '\UnreachableCodeDetector.xml', 'UnreachableCodeDetector' );

  // Tools > DDevExtensions > Code Analysis
  var Group         := DDevExtensionsMenuGroup( mgCodeAnalysis );
  if Group <> nil then
  begin
    FMenuItem       := TMenuItem.Create( Group );
    FMenuItem.Caption := 'Un&reachable Code Detector...';
    FMenuItem.OnClick := MenuItemClick;
    Group.Add( FMenuItem );
  end;

end;

destructor TUnreachableCodeDetectorPlugin.Destroy;
begin

  DDevExtensionsMenuRemove( FMenuItem );
  inherited Destroy;

end;

procedure TUnreachableCodeDetectorPlugin.Init;
begin

  FEnabled          := True;

end;

function TUnreachableCodeDetectorPlugin.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'Unreachable Code', TFrameOptionPageUnreachableCode, Self );

end;

procedure TUnreachableCodeDetectorPlugin.MenuItemClick( Sender: TObject );
begin
  if not FEnabled then
  begin
    ShowMessage( 'The Unreachable Code Detector is disabled. Enable it in the DDevExtensions options.' );
    Exit;
  end;

  ShowUnreachableCodeDetector;
end;

procedure TUnreachableCodeDetectorPlugin.ShowUnreachableCodeDetector;
begin

  TFormUnreachableCodeDetector.Execute;

end;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    UnreachableCodeDetectorPlugin := TUnreachableCodeDetectorPlugin.Create
  else
  begin
    // Close the form first: it is owned by the IDE's Application and would otherwise outlive the
    // plugin (and, on package unload, its own code).
    TFormUnreachableCodeDetector.CloseInstance;
    FreeAndNil( UnreachableCodeDetectorPlugin );
  end;

end;

end.

