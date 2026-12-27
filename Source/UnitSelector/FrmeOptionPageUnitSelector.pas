{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageUnitSelector;

/// <summary>
/// Hosts the Find Unit / Use Unit configuration: persistent options, the hook of the
/// IDE's File Use Unit command, and the matching IDE options page frame.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, TreePages,
  PluginConfig, FrmeBase, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, ToolsAPI;

type
  /// <summary>
  /// Persistent configuration of the Find/Use Unit dialog: its hotkey, and the toggle that
  /// puts it in the place of the IDE's own File Use Unit dialog.
  /// </summary>
  TUnitSelectorConfig = class( TPluginConfig )
  private
    /// <summary>Backing store for <see cref="FindUseUnitHotKey"/>.</summary>
    FFindUseUnitHotKey: TShortCut;
    /// <summary>Backing store for <see cref="ReplaceUseUnit"/>.</summary>
    FReplaceUseUnit: Boolean;
    /// <summary>Why the IDE's command could not be replaced although the option is on; empty when it was, or is not to be.</summary>
    FUseUnitProblem: string;
    /// <summary>True once the stored options are loaded.  Until then the setter also runs for the default, which the stored
    /// option may switch off again, so a problem is not worth a word yet.</summary>
    FOptionsLoaded: Boolean;
    /// <summary>Notes <see cref="FUseUnitProblem"/>, if any, in the Messages view.</summary>
    procedure ReportUseUnitProblem;
    /// <summary>Setter that updates the IDE menu hotkey when changed.</summary>
    /// <param name="Value">The new shortcut; one that would run while typing ( <c>IsUsableShortCut</c> ) becomes none.</param>
    procedure SetFindUseUnitHotKey( const Value: TShortCut );
    /// <summary>Setter that hooks/unhooks the File Use Unit command override when toggled.</summary>
    /// <param name="Value">True to install the override, false to remove it.</param>
    procedure SetReplaceUseUnit( const Value: Boolean );
  protected
    /// <summary>Returns the option page tree node registered for this feature.</summary>
    /// <returns>A new 'Find Unit/Use Unit' page that hosts TFrameOptionPageUnitSelector.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Sets default values when no configuration file exists.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the configuration, loading from the standard XML file.</summary>
    constructor Create;
    /// <summary>Tears down all installed hooks before releasing the configuration.</summary>
    destructor Destroy; override;
  published
    /// <summary>When true, the IDE's File Use Unit command is replaced by the custom selector.</summary>
    property ReplaceUseUnit: Boolean read FReplaceUseUnit write SetReplaceUseUnit;
    /// <summary>Shortcut that opens the Find/Use Unit dialog from anywhere in the IDE.</summary>
    property FindUseUnitHotKey: TShortCut read FFindUseUnitHotKey write SetFindUseUnitHotKey;
  end;

  /// <summary>
  /// IDE options page frame for the Find Unit hotkey and the File Use Unit replacement.
  /// </summary>
  TFrameOptionPageUnitSelector = class( TFrameBase, ITreePageComponent )
    /// <summary>Editor for the Find/Use Unit hotkey.</summary>
    hkFindUseUnit: THotKey;
    /// <summary>Caption for the hotkey editor.</summary>
    lblFindUseUnitHotKey: TLabel;
    /// <summary>Toggles replacement of the IDE's File Use Unit dialog.</summary>
    chkReplaceUseUnit: TCheckBox;
  private
    /// <summary>Configuration object the page edits.</summary>
    FUnitSelectorConfig: TUnitSelectorConfig;
  public
    /// <summary>Receives the <see cref="TUnitSelectorConfig"/> instance edited by this page.</summary>
    /// <param name="UserData">The configuration cast to TObject.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Populates the controls from the configuration's current values.</summary>
    procedure LoadData;
    /// <summary>Writes the control values back to the configuration and persists them.</summary>
    procedure SaveData;
    /// <summary>Called when the page becomes active in the options dialog.</summary>
    procedure Selected;
    /// <summary>Called when the page is deactivated in the options dialog.</summary>
    procedure Unselected;
  end;

  /// <summary>Singleton configuration instance owned by the plugin.</summary>
var
  UnitSelectorConfig: TUnitSelectorConfig;

/// <summary>Plugin entry point; creates or destroys the singleton configuration.</summary>
/// <param name="Unload">When true, the configuration is freed; otherwise it is created.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Hooking, IDEHooks, IDEUtils, Main, IDEMenuHandler,
  FrmFileSelector, ToolsAPIHelpers, ShortCutUses, FrmeOptionPageKeybindings, ActivateProjectCore;

{$R *.dfm}

const
  DelphicmdsDll     = delphicoreide_bpl;
  /// <summary><c>TDelphiCommands.FileUseUnitCommandExecute</c> as the IDE package exports it.</summary>
{$IFDEF CPUX64}
  cUseUnitCommand   = '_ZN10Delphicmds15TDelphiCommands25FileUseUnitCommandExecuteEPN6System7TObjectE';
{$ELSE}
  cUseUnitCommand   = '@Delphicmds@TDelphiCommands@FileUseUnitCommandExecute$qqrp14System@TObject';
{$ENDIF CPUX64}

var
  HookTDelphiCommands_FileUseUnitCommandExecute: TFullReplaceHook;
  TDelphiCommands_FileUseUnitCommandExecute: procedure( Self: TObject; Sender: TObject ) = nil;

procedure Hooked_TDelphiCommands_FileUseUnitCommandExecute( Self: TObject; Sender: TObject );
var
  Project           : IOTAProject;
begin
  Project           := GetActiveProject;
  if ( Project <> nil ) and ( IsDelphiPersonality( Project ) or IsDelphiNetPersonality( Project ) ) then
  begin
    try
      if TFormFileSelector.TryUseUnits then
        Exit;
    except
      // The error is shown; opening the IDE's own Use Unit dialog as well would answer one
      // keystroke with two dialogs.
      Application.HandleException( Self );
      Exit;
    end;
  end;

  // Not Delphi, or a source ours cannot add units to: the IDE's own command, which may be able to
  SuspendFullReplaceHook( HookTDelphiCommands_FileUseUnitCommandExecute );
  try
    TDelphiCommands_FileUseUnitCommandExecute( Self, Sender );
  finally
    ResumeFullReplaceHook( @TDelphiCommands_FileUseUnitCommandExecute, @Hooked_TDelphiCommands_FileUseUnitCommandExecute,
      HookTDelphiCommands_FileUseUnitCommandExecute );
  end;
end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    UnitSelectorConfig := TUnitSelectorConfig.Create;
    RegisterShortCutSource( cUnitSelectorShortCuts,
      function: TArray<TShortCutUse>
      begin
        Result      := [ TShortCutUse.Make( cUnitSelectorShortCuts, 'Find Use Unit', UnitSelectorConfig.FindUseUnitHotKey ) ];
      end );
  end
  else
  begin
    UnregisterShortCutSource( cUnitSelectorShortCuts );
    FreeAndNil( UnitSelectorConfig );
  end;
end;

{ TUnitSelectorConfig }

constructor TUnitSelectorConfig.Create;
begin
  inherited Create( AppDataDirectory + '\UnitSelector.xml', 'UnitSelector' );
  FOptionsLoaded    := True;
  ReportUseUnitProblem;
end;

destructor TUnitSelectorConfig.Destroy;
begin
  ReplaceUseUnit    := False;
  // Again, whatever the option says: while another expert's patch sat on the hook, it could not be removed
  RemoveFullReplaceHook( HookTDelphiCommands_FileUseUnitCommandExecute );
  inherited Destroy;
end;

procedure TUnitSelectorConfig.Init;
begin
  inherited Init;
  FindUseUnitHotKey := scNone;
  ReplaceUseUnit    := True;
end;

function TUnitSelectorConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Find Unit/Use Unit', TFrameOptionPageUnitSelector, Self );
end;

procedure TUnitSelectorConfig.SetFindUseUnitHotKey( const Value: TShortCut );
begin
  // The menu item's key works in the whole IDE, so a bare key that an older build stored would stop working everywhere: it
  // becomes none here, and the next save stores it so.
  var Key           := Value;
  if not IsUsableShortCut( Key ) then
    Key             := scNone;
  if Key <> FFindUseUnitHotKey then
  begin
    FFindUseUnitHotKey := Key;
    TIDEMenuHandler.SetFindUseUnitHotKey( Key );
  end;
end;

/// <summary>Puts our dialog in the place of the IDE's Use Unit command.</summary>
/// <returns>Why it could not; empty when it did.</returns>
function InstallUseUnitHook: string;
begin
  Result            := '';
  if not Assigned( TDelphiCommands_FileUseUnitCommandExecute ) then
    @TDelphiCommands_FileUseUnitCommandExecute := DbgStrictGetProcAddress( GetModuleHandle( PChar( DelphicmdsDll ) ),
      cUseUnitCommand );
  if not Assigned( TDelphiCommands_FileUseUnitCommandExecute ) then
    Result          := 'this version of Delphi does not have the command it replaces'
  else if not InstallFullReplaceHook( @TDelphiCommands_FileUseUnitCommandExecute, @Hooked_TDelphiCommands_FileUseUnitCommandExecute,
    HookTDelphiCommands_FileUseUnitCommandExecute ) then
    Result          := 'the IDE''s command could not be changed';
end;

procedure TUnitSelectorConfig.SetReplaceUseUnit( const Value: Boolean );
begin
  if Value = FReplaceUseUnit then
    Exit;

  // Stored whatever becomes of the hook: the option is the user's choice, and works again once the IDE has the command
  FReplaceUseUnit   := Value;
  FUseUnitProblem   := '';
  if Value then
    FUseUnitProblem := InstallUseUnitHook
  else
    RemoveFullReplaceHook( HookTDelphiCommands_FileUseUnitCommandExecute );
  if FOptionsLoaded then
    ReportUseUnitProblem;
end;

procedure TUnitSelectorConfig.ReportUseUnitProblem;
begin
  if FUseUnitProblem <> '' then
    NoteInMessages( 'DDevExtensions: the option Replace "Use Unit..." has no effect: ' + FUseUnitProblem
      + '.  File > Use Unit opens the IDE''s own dialog.' );
end;

{ TFrameOptionPageUnitSelector }

procedure TFrameOptionPageUnitSelector.SetUserData( UserData: TObject );
begin
  FUnitSelectorConfig := UserData as TUnitSelectorConfig;
end;

procedure TFrameOptionPageUnitSelector.LoadData;
begin
  ShowShortCut( hkFindUseUnit, FUnitSelectorConfig.FindUseUnitHotKey );
  chkReplaceUseUnit.Checked := FUnitSelectorConfig.ReplaceUseUnit;
end;

procedure TFrameOptionPageUnitSelector.SaveData;
begin
  FUnitSelectorConfig.FindUseUnitHotKey := AcceptedShortCut( hkFindUseUnit.HotKey, FUnitSelectorConfig.FindUseUnitHotKey,
    'Find Unit' );
  FUnitSelectorConfig.ReplaceUseUnit := chkReplaceUseUnit.Checked;
  FUnitSelectorConfig.Save;
end;

procedure TFrameOptionPageUnitSelector.Selected;
begin
end;

procedure TFrameOptionPageUnitSelector.Unselected;
begin
end;

end.

