{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's File Actions add-in, by Jeremy North ( JED     *}
{* Software ).  Written anew for Plus Pack ( PP.AddIn.FileActions ), a later  *}
{* project, and moved here in 4.7.4; Copy File To is re-implemented from XE   *}
{* Plus Pack's idea.  No code of XE Plus Pack's is used.                      *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// File Actions: commands on a file, in four places.  The Project Manager's right-click menu ( file, folder and project
/// nodes, through <c>IOTAProjectMenuItemCreatorNotifier</c> ) and the code editor's local menu, which Delphi 13 shows
/// on the editor tab's right-click menu, leave out what Delphi 13 already shows there; the top-level File Actions menu
/// after Component and Tools > DDevExtensions > Files > File Actions carry the full set, for the file the editor shows.  The
/// commands: Copy Filename, Copy File Path, Copy File To, Command Line Here, Open Containing Folder, Open With, Open in
/// Notepad, Delete File ( with its associates, to the Recycle Bin only ), Read Only, Execute and Execute as Admin.
/// Everything it registers ( the Project Manager notifier by its index, the editor local menu, both menus and their
/// actions ) comes out when the feature is destroyed at wizard shutdown.  It keeps file names only: every IDE project
/// or module is looked up again inside the call that uses it.  The rules are in <see cref="FileActionsCore"/>, the
/// shell calls in <c>FileActionsShell</c>.
/// </summary>
unit FileActions;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Menus, Vcl.ActnList,
  TreePages, PluginConfig, IndexedLifetime, FileActionsCore;

type
  /// <summary>The File Actions feature: its settings, its menus and actions, and its Project Manager notifier.
  /// </summary>
  TFileActionsConfig = class( TPluginConfig )
  private
    /// <summary>The settings the published properties read and write; made in <see cref="Init"/>.</summary>
    FSettings: TFileActionsSettings;
    /// <summary>The Windows calls the commands make.</summary>
    FShell: IFileActionsShell;
    /// <summary>The actions of the main and Tools menus, which share them: a root and one per command.</summary>
    FMenuActions: TActionList;
    /// <summary>The main and Tools menus' action per command; owned by <see cref="FMenuActions"/>.</summary>
    FCommandActions: array[ TFileActionCommand ] of TAction;
    /// <summary>The editor local menu's actions, registered under the File Actions category.</summary>
    FLocalActions: TActionList;
    /// <summary>The local menu's actions are registered with the IDE.</summary>
    FLocalRegistered: Boolean;
    /// <summary>The top-level File Actions menu after Component; nil when not made, or freed by the IDE.</summary>
    FMainItem: TMenuItem;
    /// <summary>Tools > DDevExtensions > Files > File Actions; nil when not made, or freed with the DDevExtensions menu.
    /// </summary>
    FToolsItem: TMenuItem;
    /// <summary>The Project Manager notifier's registration by its index; nil when none.</summary>
    FProjectMenu: TIndexedLifetime;
    /// <summary>The notifier object, to detach it before its registration is released; nil when none.  Not owned:
    /// <c>FProjectMenu</c> and the IDE hold it.</summary>
    FProjectMenuObject: TObject;
    /// <summary>Getter for <see cref="Associates"/>.</summary>
    /// <returns>The associates as stored.</returns>
    function GetAssociates: string;
    /// <summary>Setter for <see cref="Associates"/>.</summary>
    /// <param name="AValue">The associates as stored.</param>
    procedure SetAssociates( const AValue: string );
    /// <summary>Getter for <see cref="MenuNameLength"/>.</summary>
    /// <returns>The length.</returns>
    function GetMenuNameLength: Integer;
    /// <summary>Setter for <see cref="MenuNameLength"/>; keeps it within its range.</summary>
    /// <param name="AValue">The length asked for.</param>
    procedure SetMenuNameLength( const AValue: Integer );
    /// <summary>Makes an action without a command: a submenu's root or a separator.</summary>
    /// <param name="AList">Its list, which owns it.</param>
    /// <param name="ACaption">Its caption.</param>
    /// <param name="ACategory">Its category ( the local menu's nesting ).</param>
    /// <param name="AExecute">Runs it; nil for none.</param>
    /// <returns>The action.</returns>
    function AddAction( const AList: TActionList; const ACaption, ACategory: string;
      const AExecute: TNotifyEvent ): TAction;
    /// <summary>Makes a command's action.</summary>
    /// <param name="AList">Its list, which owns it.</param>
    /// <param name="ACommand">The command.</param>
    /// <param name="ACategory">Its category ( the local menu's nesting ).</param>
    /// <returns>The action.</returns>
    function AddCommandAction( const AList: TActionList; const ACommand: TFileActionCommand;
      const ACategory: string ): TAction;
    /// <summary>Makes the action lists ( plain VCL objects, nothing registered ).</summary>
    procedure CreateActions;
    /// <summary>Registers the editor local menu and makes the top-level and Tools menus.  When the IDE has no Component
    /// menu, or no services to add a main menu with, only the top-level menu is left out, with a note in the Messages
    /// view saying which.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no editor services.</exception>
    procedure InstallMenus;
    /// <summary>Fills a File Actions submenu of the main or Tools menu from the shared actions, with an Options item
    /// last.</summary>
    /// <param name="ARoot">The submenu.</param>
    procedure FillMenu( const ARoot: TMenuItem );
    /// <summary>Registers the Project Manager notifier.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no Project Manager services.</exception>
    procedure RegisterProjectMenu;
    /// <summary>Detaches the Project Manager notifier and releases its registration, if any.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the notifier; it is let go of all
    /// the same.</exception>
    procedure UnregisterProjectMenu;
    /// <summary>The IDE dropped the Project Manager notifier itself: lets go of the registration without removing it
    /// again.</summary>
    procedure ProjectMenuDestroyed;
    /// <summary>Nothing: the submenu opens itself; the handler keeps the root action enabled.</summary>
    /// <param name="Sender">The root action.</param>
    procedure RootExecute( Sender: TObject );
    /// <summary>Runs a main, Tools or local menu command on the editor's file.</summary>
    /// <param name="Sender">The command's action.</param>
    procedure CommandExecute( Sender: TObject );
    /// <summary>Gives a command's action its caption, state and check mark for the editor's file.</summary>
    /// <param name="Sender">The command's action.</param>
    procedure CommandUpdate( Sender: TObject );
    /// <summary>Opens the File Actions options page.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure OptionsExecute( Sender: TObject );
    /// <summary>Runs a command, reporting by class what the disk, the shell or another program refused.</summary>
    /// <param name="ACommand">The command.</param>
    /// <param name="AKind">What it acts on.</param>
    /// <param name="AFileName">Its full path.</param>
    procedure RunCommand( const ACommand: TFileActionCommand; const AKind: TFileActionsTargetKind;
      const AFileName: string );
    /// <summary>For a command that reads the file from disk ( see <see cref="FileActionsCore.NeedsSaveFirst"/> ) on
    /// a file open with changes: asks "Save it first?", Yes ( the default ) saving, No going on with the file on disk,
    /// Cancel stopping.  The module is looked up again after the question.</summary>
    /// <param name="ACommand">The command.</param>
    /// <param name="AFileName">The file.</param>
    /// <returns>False when the user cancelled.</returns>
    /// <exception cref="FileActionsCore.EFileActionsError">The file was closed meanwhile, or Delphi did not save it.
    /// </exception>
    function SaveFirst( const ACommand: TFileActionCommand; const AFileName: string ): Boolean;
    /// <summary>Delete File: checks every file can go to the Recycle Bin, confirms, recycles, and only then closes each
    /// module whose own file went and takes the chosen file out of every project holding it ( each project found again
    /// by its file name after the dialog; a project that refuses does not stop the rest ); when a file was left, an editor
    /// would not close or a project kept the file, reports what became of every file.</summary>
    /// <param name="ATarget">The file.</param>
    /// <exception cref="FileActionsCore.EFileActionsError">The file is gone or a project file, or a file cannot go to
    /// the Recycle Bin.</exception>
    /// <exception cref="System.Win.ComObj.EOleSysError">The shell could not set the recycle up.</exception>
    procedure DeleteFiles( const ATarget: TFileActionsTarget );
    /// <summary>Read Only: switches the attribute without losing a change in the editor, in the order
    /// <see cref="FileActionsCore.ReadOnlySteps"/> gives; a refused save stops it, with a message.</summary>
    /// <param name="ATarget">The file.</param>
    /// <exception cref="FileActionsCore.EFileActionsError">The file is gone.</exception>
    /// <exception cref="System.SysUtils.EOSError">Windows could not switch the attribute.</exception>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A step with no rule here.</exception>
    procedure SwitchReadOnly( const ATarget: TFileActionsTarget );
    /// <summary>Copy File To: a folder picker, the copy of the file and, for a unit, its form ( asking before replacing
    /// what is there, refusing the file itself and a target open with changes not saved ), a reload of a replaced file
    /// that is open, then an offer to open the copy in the IDE.</summary>
    /// <param name="ATarget">The file.</param>
    /// <exception cref="FileActionsCore.EFileActionsError">The file is gone, the folder picked is its own, a target is
    /// open in the IDE with changes not saved, or only one of a unit's two files could be copied.</exception>
    /// <exception cref="System.SysUtils.EOSError">Windows refused the copy.</exception>
    /// <exception cref="System.SysUtils.EInOutError">Windows refused to replace a file.</exception>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A decision with no rule here.</exception>
    procedure CopyFileTo( const ATarget: TFileActionsTarget );
  protected
    /// <summary>Makes the settings with their defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>Returns the File Actions options page.</summary>
    /// <returns>The page.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Forgets a menu the IDE freed itself ( the main menu, or the DDevExtensions menu with its children ).
    /// </summary>
    /// <param name="AComponent">The component being removed.</param>
    /// <param name="Operation">Whether it is being removed or inserted.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates the feature: loads its settings, makes its actions and menus and registers its Project
    /// Manager notifier.  Nothing is shown.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no editor services or Project Manager
    /// services.</exception>
    constructor Create;
    /// <summary>Takes out the Project Manager notifier, the editor local menu and both menus with their actions, then
    /// frees the settings.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration; the rest is taken
    /// out and the feature freed all the same.</exception>
    destructor Destroy; override;
    /// <summary>The settings, for the options page.</summary>
    property Settings: TFileActionsSettings read FSettings;
  published
    /// <summary>The extensions Delete File takes with a file, joined with <c>;</c>; empty for none.</summary>
    property Associates: string read GetAssociates write SetAssociates;
    /// <summary>How many characters of a file name a menu caption shows.</summary>
    property MenuNameLength: Integer read GetMenuNameLength write SetMenuNameLength;
  end;

/// <summary>Starts or stops File Actions by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no editor services or Project Manager
/// services.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration at shutdown.
/// </exception>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Winapi.Windows, System.SysUtils, System.Variants, System.UITypes, System.Win.ComObj,
  Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.Clipbrd,
  ToolsAPI,
  Main, MenuGroups, ToolsAPIHelpers, DDevExtOptionsPages, ProjectActivation, ActivateProjectCore, FileActionsShell,
  FileActionsMenuAction,
  IDEDialogs, IDEModules,
  FrmeOptionPageFileActions;

const
  /// <summary>The IDE's Component menu, after which the top-level File Actions menu goes ( XE Plus Pack's place ).
  /// </summary>
  cComponentMenuName = 'ComponentMenu';
  /// <summary>File Actions' category in the editor's local menu; its items' category is this with <c>.Items</c>.
  /// </summary>
  cLocalMenuCategory = 'DDevExtFileActions';
  /// <summary>Where the Project Manager's File Actions submenu goes: after Copy File Path, before Add.</summary>
  cProjectManagerPosition = pmmpCopyFilePath + 10;
  /// <summary>The caption of every File Actions submenu, and of its options page.</summary>
  cFileActionsCaption = 'File Actions';
  /// <summary>The project option holding the unit output folder.</summary>
  cUnitOutputOption = 'DCC_DcuOutput';

type
  /// <summary>What a Project Manager item calls to run its command.  The item holds this interface, not the feature,
  /// so a call after the feature is gone finds it detached rather than freed.</summary>
  IFileActionsRunner = interface
    ['{0D3E5B7A-6C41-4A8E-9E2B-7F1C35A9D402}']
    /// <summary>Runs a command on a file, doing nothing once detached.</summary>
    /// <param name="ACommand">The command.</param>
    /// <param name="AKind">What the file is.</param>
    /// <param name="AFileName">The file's full path.</param>
    procedure RunCommand( const ACommand: TFileActionCommand; const AKind: TFileActionsTargetKind;
      const AFileName: string );
  end;

  /// <summary>One item of the Project Manager's right-click menu, made for one right-click and freed by the IDE.
  /// </summary>
  TFileActionsProjectMenuItem = class( TNotifierObject, IOTALocalMenu, IOTAProjectManagerMenu )
  private
    /// <summary>The caption; <c>-</c> for a separator.</summary>
    FCaption: string;
    /// <summary>The verb, unique within the menu.</summary>
    FVerb: string;
    /// <summary>The parent item's verb; empty at the top.</summary>
    FParent: string;
    /// <summary>The position ( the IDE's <c>pmmp</c> sections ).</summary>
    FPosition: Integer;
    /// <summary>Whether it can be chosen.</summary>
    FEnabled: Boolean;
    /// <summary>Whether it shows a check mark.</summary>
    FChecked: Boolean;
    /// <summary>Runs the command; nil for the submenu and separators.</summary>
    FOnExecute: TProc;
  public
    /// <summary>Makes an item.</summary>
    /// <param name="ACaption">The caption; <c>-</c> for a separator.</param>
    /// <param name="AVerb">A verb unique within the menu.</param>
    /// <param name="AParent">The parent's verb, or empty.</param>
    /// <param name="APosition">The position.</param>
    /// <param name="AEnabled">Whether it can be chosen.</param>
    /// <param name="AChecked">Whether it shows a check mark.</param>
    /// <param name="AOnExecute">Runs the command, or nil.</param>
    constructor Create( const ACaption, AVerb, AParent: string; const APosition: Integer; const AEnabled,
      AChecked: Boolean; const AOnExecute: TProc );
    /// <summary>The caption.</summary>
    /// <returns>The caption.</returns>
    function GetCaption: string;
    /// <summary>Whether checked.</summary>
    /// <returns>Whether checked.</returns>
    function GetChecked: Boolean;
    /// <summary>Whether enabled.</summary>
    /// <returns>Whether enabled.</returns>
    function GetEnabled: Boolean;
    /// <summary>The help context.</summary>
    /// <returns>0.</returns>
    function GetHelpContext: Integer;
    /// <summary>The name.</summary>
    /// <returns>The verb.</returns>
    function GetName: string;
    /// <summary>The parent's verb.</summary>
    /// <returns>The parent's verb.</returns>
    function GetParent: string;
    /// <summary>The position.</summary>
    /// <returns>The position.</returns>
    function GetPosition: Integer;
    /// <summary>The verb.</summary>
    /// <returns>The verb.</returns>
    function GetVerb: string;
    /// <summary>Sets the caption.</summary>
    /// <param name="Value">The caption.</param>
    procedure SetCaption( const Value: string );
    /// <summary>Sets the check mark.</summary>
    /// <param name="Value">Whether checked.</param>
    procedure SetChecked( Value: Boolean );
    /// <summary>Sets whether it can be chosen.</summary>
    /// <param name="Value">Whether enabled.</param>
    procedure SetEnabled( Value: Boolean );
    /// <summary>Ignored: no help.</summary>
    /// <param name="Value">Ignored.</param>
    procedure SetHelpContext( Value: Integer );
    /// <summary>Ignored: the name is the verb.</summary>
    /// <param name="Value">Ignored.</param>
    procedure SetName( const Value: string );
    /// <summary>Sets the parent's verb.</summary>
    /// <param name="Value">The parent's verb.</param>
    procedure SetParent( const Value: string );
    /// <summary>Sets the position.</summary>
    /// <param name="Value">The position.</param>
    procedure SetPosition( Value: Integer );
    /// <summary>Sets the verb.</summary>
    /// <param name="Value">The verb.</param>
    procedure SetVerb( const Value: string );
    /// <summary>The commands work on one node.</summary>
    /// <returns>False.</returns>
    function GetIsMultiSelectable: Boolean;
    /// <summary>Ignored: never multi-selectable.</summary>
    /// <param name="Value">Ignored.</param>
    procedure SetIsMultiSelectable( Value: Boolean );
    /// <summary>Runs the command.</summary>
    /// <param name="MenuContextList">The selected nodes; the command already knows its file.</param>
    procedure Execute( const MenuContextList: IInterfaceList ); overload;
    /// <summary>Lets the command run.</summary>
    /// <param name="MenuContextList">The selected nodes.</param>
    /// <returns>True.</returns>
    function PreExecute( const MenuContextList: IInterfaceList ): Boolean;
    /// <summary>Nothing after the command.</summary>
    /// <param name="MenuContextList">The selected nodes.</param>
    /// <returns>True.</returns>
    function PostExecute( const MenuContextList: IInterfaceList ): Boolean;
  end;

  /// <summary>Adds the File Actions submenu to the Project Manager's right-click menu, and runs its items' commands
  /// through the feature until detached.</summary>
  TFileActionsProjectMenuCreator = class( TNotifierObject, IOTAProjectMenuItemCreatorNotifier, IFileActionsRunner )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TFileActionsConfig;
  public
    /// <summary>Creates the notifier for the feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TFileActionsConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
    procedure Detach;
    /// <summary>The IDE dropped the notifier: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
    /// <summary>Adds File Actions to the Project Manager's menu for one file, folder or project node.</summary>
    /// <param name="Project">The node's project; only its file name is read.</param>
    /// <param name="IdentList">The kinds of node chosen.</param>
    /// <param name="ProjectManagerMenuList">The menu's items, added to.</param>
    /// <param name="IsMultiSelect">More than one node is chosen: nothing is added.</param>
    procedure AddMenu( const Project: IOTAProject; const IdentList: TStrings; const ProjectManagerMenuList:
      IInterfaceList; IsMultiSelect: Boolean );
    /// <summary>Runs a command through the feature; nothing once detached.</summary>
    /// <param name="ACommand">The command.</param>
    /// <param name="AKind">What the file is.</param>
    /// <param name="AFileName">The file's full path.</param>
    procedure RunCommand( const ACommand: TFileActionCommand; const AKind: TFileActionsTargetKind;
      const AFileName: string );
  end;

var
  /// <summary>The feature, while it is started.</summary>
  FileActionsConfig : TFileActionsConfig;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    FileActionsConfig := TFileActionsConfig.Create
  else
    FreeAndNil( FileActionsConfig );
end;

/// <summary>Asks the user a question with two buttons, the second the default.</summary>
/// <param name="AText">The question.</param>
/// <param name="ATitle">The dialog's title.</param>
/// <param name="AYesCaption">The first button's caption.</param>
/// <param name="ANoButton">The second button: <c>mbNo</c> or <c>mbCancel</c>.</param>
/// <returns>True when the first button was chosen.</returns>
/// <exception cref="System.SysUtils.EInvalidOpException">The dialog has no Yes button to rename.</exception>
function AskUser( const AText, ATitle, AYesCaption: string; const ANoButton: TMsgDlgBtn ): Boolean;
begin
  var Form          := CreateMessageDialog( AText, mtConfirmation, [ mbYes, ANoButton ], ANoButton );
  try
    Form.Caption    := ATitle;
    var Button      := Form.FindComponent( 'Yes' );
    if Button is not TButton then
      raise EInvalidOpException.Create( 'File Actions: the question has no Yes button to rename' );
    TButton( Button ).Caption := AYesCaption;
    ApplyIDETheme( Form );
    Result          := Form.ShowModal = mrYes;
  finally
    Form.Free;
  end;
end;

/// <summary>Reports what the disk, the shell or another program refused.</summary>
/// <param name="AMessage">What happened.</param>
procedure ShowError( const AMessage: string );
begin
  MessageDlg( 'File Actions: ' + AMessage, mtError, [ mbOK ], 0 );
end;

/// <summary>A project of the open group, found by its file name; used inside one call and never kept.</summary>
/// <param name="AProjectFile">The project file's full path.</param>
/// <returns>The project; nil when no group is open or the project is no longer in it.</returns>
function FindGroupProject( const AProjectFile: string ): IOTAProject;
begin
  Result            := nil;
  var Group         := MainProjectGroup;
  if Group = nil then
    Exit;
  for var Project in GroupProjects( Group ) do
    if SameFileName( Project.FileName, AProjectFile ) then
      Exit( Project );
end;

/// <summary>A project's platforms and configurations with their unit output folders, as the IDE holds the options
/// now ( unsaved changes included ): the active platform and configuration first, then every configuration but Base
/// on each of its platforms.</summary>
/// <param name="AProject">The project; read here and not kept.</param>
/// <returns>The settings; only the active one when the project has no configurations to list.</returns>
function UnitOutputSettings( const AProject: IOTAProject ): TArray<TUnitOutputSetting>;
var
  Configurations    : IOTAProjectOptionsConfigurations;
begin
  Result            := nil;
  if AProject.ProjectOptions = nil then
    Exit;
  Result            := [ TUnitOutputSetting.Make( AProject.CurrentPlatform, AProject.CurrentConfiguration,
    VarToStrDef( AProject.ProjectOptions.Values[ 'UnitOutputDir' ], '' ) ) ];
  if not Supports( AProject.ProjectOptions, IOTAProjectOptionsConfigurations, Configurations ) then
    Exit;
  var BaseKey       := '';
  if Configurations.BaseConfiguration <> nil then
    BaseKey         := Configurations.BaseConfiguration.Key;
  for var C := 0 to Configurations.ConfigurationCount - 1 do
  begin
    var Config      := Configurations.Configurations[ C ];
    if ( Config = nil ) or ( Config.Key = BaseKey ) then
      Continue;
    for var PlatformName in Config.Platforms do
    begin
      var PlatformConfig := Config.PlatformConfiguration[ PlatformName ];
      if PlatformConfig <> nil then
        Result      := Result + [ TUnitOutputSetting.Make( PlatformName, Config.Name,
          PlatformConfig.GetValue( cUnitOutputOption, True ) ) ];
    end;
  end;
end;

/// <summary>The open group's projects that hold a file, by file name, and every unit output folder of theirs ( each
/// platform and configuration ).  No project is kept.</summary>
/// <param name="AFileName">The file.</param>
/// <param name="AProjectFiles">The holding projects' files, in the group's order.</param>
/// <param name="AOutputFolders">Their unit output folders, expanded.</param>
procedure HoldingProjects( const AFileName: string; out AProjectFiles, AOutputFolders: TArray<string> );
begin
  AProjectFiles     := nil;
  AOutputFolders    := nil;
  var Group         := MainProjectGroup;
  if Group = nil then
    Exit;
  var Listed        : TArray<TProjectFiles> := nil;
  for var Project in GroupProjects( Group ) do
  begin
    var Files       : TArray<string>;
    SetLength( Files, Project.GetModuleCount );
    for var J := 0 to High( Files ) do
      Files[ J ]    := Project.GetModule( J ).FileName;
    Listed          := Listed + [ TProjectFiles.Make( Project.FileName, Files ) ];
  end;
  AProjectFiles     := ProjectsHolding( AFileName, Listed );
  for var ProjectFile in AProjectFiles do
  begin
    var Project     := FindGroupProject( ProjectFile );
    if Project <> nil then
      for var Folder in UnitOutputFolders( ProjectFile, UnitOutputSettings( Project ), EnvironmentMacro ) do
        AOutputFolders := AOutputFolders + [ Folder ];
  end;
end;

/// <summary>The file the editor shows, or empty ( no module, or a view that is no file such as the Welcome page ).  For a
/// project's source that is the <c>.dpr</c> or <c>.dpk</c>, not the <c>.dproj</c> its module is named after.</summary>
/// <returns>Its full path.</returns>
function CurrentEditorFile: string;
var
  Modules           : IOTAModuleServices;
begin
  Result            := '';
  if not Supports( BorlandIDEServices, IOTAModuleServices, Modules ) then
    Exit;
  var Module        := Modules.CurrentModule;
  if Module = nil then
    Exit;
  Result            := Module.FileName;
  if Supports( Module, IOTAProject ) then
  begin
    var Editors     := BorlandIDEServices as IOTAEditorServices;
    var Buffer      := Editors.TopBuffer;
    // The buffer in front can be another module's while this one shows no text
    if ( Buffer <> nil ) and SameFileName( ChangeFileExt( Buffer.FileName, '' ), ChangeFileExt( Result, '' ) ) then
      Result        := Buffer.FileName;
  end;
  if ExtractFilePath( Result ) = '' then
    Result          := '';
end;

/// <summary>Copy File To's folder picker, starting in the file's own folder.</summary>
/// <param name="ATarget">The file to copy.</param>
/// <param name="AFolder">The folder picked; empty when the result is False.</param>
/// <returns>False when the user cancelled.</returns>
function PickFolder( const ATarget: TFileActionsTarget; out AFolder: string ): Boolean;
begin
  AFolder           := '';
  var Picker        := TFileOpenDialog.Create( nil );
  try
    Picker.Options  := [ fdoPickFolders, fdoForceFileSystem, fdoPathMustExist ];
    Picker.Title    := Format( 'Copy %s to', [ ExtractFileName( ATarget.FileName ) ] );
    Picker.OkButtonLabel := 'Copy Here';
    Picker.DefaultFolder := ATarget.Folder;
    Result          := Picker.Execute( Application.ActiveFormHandle );
    if Result then
      AFolder       := Picker.FileName;
  finally
    Picker.Free;
  end;
end;

/// <summary>A Project Manager item's command, bound to its node's file.  A routine of its own, so each item captures
/// its own arguments and the runner's interface, never the feature object.</summary>
/// <param name="ARunner">The notifier, as the runner.</param>
/// <param name="ACommand">The command.</param>
/// <param name="AKind">The node's kind.</param>
/// <param name="AFileName">The node's file or folder.</param>
/// <returns>The procedure the item runs.</returns>
function BindCommand( const ARunner: IFileActionsRunner; const ACommand: TFileActionCommand;
  const AKind: TFileActionsTargetKind; const AFileName: string ): TProc;
begin
  Result            :=
    procedure
    begin
      ARunner.RunCommand( ACommand, AKind, AFileName );
    end;
end;

{ TFileActionsProjectMenuItem }

constructor TFileActionsProjectMenuItem.Create( const ACaption, AVerb, AParent: string; const APosition: Integer;
  const AEnabled, AChecked: Boolean; const AOnExecute: TProc );
begin
  inherited Create;
  FCaption          := ACaption;
  FVerb             := AVerb;
  FParent           := AParent;
  FPosition         := APosition;
  FEnabled          := AEnabled;
  FChecked          := AChecked;
  FOnExecute        := AOnExecute;
end;

procedure TFileActionsProjectMenuItem.Execute( const MenuContextList: IInterfaceList );
begin
  if Assigned( FOnExecute ) then
    FOnExecute( );
end;

function TFileActionsProjectMenuItem.GetCaption: string;
begin
  Result            := FCaption;
end;

function TFileActionsProjectMenuItem.GetChecked: Boolean;
begin
  Result            := FChecked;
end;

function TFileActionsProjectMenuItem.GetEnabled: Boolean;
begin
  Result            := FEnabled;
end;

function TFileActionsProjectMenuItem.GetHelpContext: Integer;
begin
  Result            := 0;
end;

function TFileActionsProjectMenuItem.GetIsMultiSelectable: Boolean;
begin
  Result            := False;
end;

function TFileActionsProjectMenuItem.GetName: string;
begin
  Result            := FVerb;
end;

function TFileActionsProjectMenuItem.GetParent: string;
begin
  Result            := FParent;
end;

function TFileActionsProjectMenuItem.GetPosition: Integer;
begin
  Result            := FPosition;
end;

function TFileActionsProjectMenuItem.GetVerb: string;
begin
  Result            := FVerb;
end;

function TFileActionsProjectMenuItem.PostExecute( const MenuContextList: IInterfaceList ): Boolean;
begin
  Result            := True;
end;

function TFileActionsProjectMenuItem.PreExecute( const MenuContextList: IInterfaceList ): Boolean;
begin
  Result            := True;
end;

procedure TFileActionsProjectMenuItem.SetCaption( const Value: string );
begin
  FCaption          := Value;
end;

procedure TFileActionsProjectMenuItem.SetChecked( Value: Boolean );
begin
  FChecked          := Value;
end;

procedure TFileActionsProjectMenuItem.SetEnabled( Value: Boolean );
begin
  FEnabled          := Value;
end;

procedure TFileActionsProjectMenuItem.SetHelpContext( Value: Integer );
begin
  // No help
end;

procedure TFileActionsProjectMenuItem.SetIsMultiSelectable( Value: Boolean );
begin
  // Always one node
end;

procedure TFileActionsProjectMenuItem.SetName( const Value: string );
begin
  // The name is the verb
end;

procedure TFileActionsProjectMenuItem.SetParent( const Value: string );
begin
  FParent           := Value;
end;

procedure TFileActionsProjectMenuItem.SetPosition( Value: Integer );
begin
  FPosition         := Value;
end;

procedure TFileActionsProjectMenuItem.SetVerb( const Value: string );
begin
  FVerb             := Value;
end;

{ TFileActionsProjectMenuCreator }

constructor TFileActionsProjectMenuCreator.Create( const AOwner: TFileActionsConfig );
begin
  inherited Create;
  FOwner            := AOwner;
end;

procedure TFileActionsProjectMenuCreator.Detach;
begin
  FOwner            := nil;
end;

procedure TFileActionsProjectMenuCreator.Destroyed;
begin
  // Last statement: telling the feature can let go of the last reference to this object
  var Owner         := FOwner;
  FOwner            := nil;
  if Owner <> nil then
    Owner.ProjectMenuDestroyed;
end;

procedure TFileActionsProjectMenuCreator.RunCommand( const ACommand: TFileActionCommand;
  const AKind: TFileActionsTargetKind; const AFileName: string );
begin
  // An item the IDE still held when the feature was taken out does nothing
  if FOwner <> nil then
    FOwner.RunCommand( ACommand, AKind, AFileName );
end;

procedure TFileActionsProjectMenuCreator.AddMenu( const Project: IOTAProject; const IdentList: TStrings;
  const ProjectManagerMenuList: IInterfaceList; IsMultiSelect: Boolean );
begin
  if ( FOwner = nil ) or IsMultiSelect then
    Exit;
  var Kind          : TFileActionsTargetKind;
  if IdentList.IndexOf( sFileContainer ) >= 0 then
    Kind            := ftkFile
  else if IdentList.IndexOf( sProjectContainer ) >= 0 then
    Kind            := ftkProject
  else if IdentList.IndexOf( sDirectoryContainer ) >= 0 then
    Kind            := ftkFolder
  else
    Exit;
  // Only file names are kept: the items run long after this call, on a project that may be gone by then
  var FileName      := '';
  if Kind = ftkProject then
  begin
    if Project <> nil then
      FileName      := Project.FileName;
  end
  else
    ( BorlandIDEServices as IOTAProjectManager ).GetCurrentSelection( FileName );
  var Target        := TFileActionsTarget.Make( Kind, FileName );
  if Target.Kind = ftkNone then
    Exit;
  var Shown         := CommandsShown( fapProjectManager, Kind );
  if Shown = [ ] then
    Exit;
  var Runner        : IFileActionsRunner := Self;
  var NameLength    := FOwner.Settings.MenuNameLength;
  // Each item's verb is also its component name: ProjectManagerItemName gives valid, distinct identifiers
  var RootVerb      := ProjectManagerItemName( 0 );
  ProjectManagerMenuList.Add( TFileActionsProjectMenuItem.Create( cFileActionsCaption, RootVerb, '',
    cProjectManagerPosition, True, False, nil ) );
  var Position      := cProjectManagerPosition;
  for var Entry in MenuLayout( Shown ) do
  begin
    Inc( Position );
    var Verb        := ProjectManagerItemName( Position - cProjectManagerPosition );
    if Entry.IsSeparator then
      ProjectManagerMenuList.Add( TFileActionsProjectMenuItem.Create( '-', Verb, RootVerb, Position, True, False, nil ) )
    else
      ProjectManagerMenuList.Add( TFileActionsProjectMenuItem.Create( CommandCaption( Entry.Command, Target,
        NameLength ), Verb, RootVerb, Position, CommandEnabled( Entry.Command, Target ),
        CommandChecked( Entry.Command, Target ), BindCommand( Runner, Entry.Command, Kind, Target.FileName ) ) );
  end;
end;

{ TFileActionsConfig }

constructor TFileActionsConfig.Create;
begin
  inherited Create( AppDataDirectory + '\FileActions.xml', 'FileActions' );
  FShell            := WindowsFileActionsShell(
    function: HWND
    begin
      Result        := Application.ActiveFormHandle;
    end );
  // A raise here runs the destructor, which takes out whatever was made
  CreateActions;
  InstallMenus;
  RegisterProjectMenu;
end;

destructor TFileActionsConfig.Destroy;
begin
  try
    try
      try
        // The notifier first, so no new Project Manager item reaches the feature while it is taken apart
        UnregisterProjectMenu;
      finally
        if FLocalRegistered then
        begin
          FLocalRegistered := False;
          ( BorlandIDEServices as IOTAEditorServices ).GetEditorLocalMenu.UnregisterActionList( cLocalMenuCategory );
        end;
      end;
    finally
      // Freeing the items takes them out of their menus ( the Files group goes too when this was its last item );
      // the lists free their actions
      DDevExtensionsMenuRemove( FToolsItem );
      FreeAndNil( FMainItem );
      for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
        FCommandActions[ Command ] := nil;
      FreeAndNil( FLocalActions );
      FreeAndNil( FMenuActions );
    end;
  finally
    try
      FShell        := nil;
      FreeAndNil( FSettings );
    finally
      inherited Destroy;
    end;
  end;
end;

procedure TFileActionsConfig.Init;
begin
  inherited Init;
  if FSettings = nil then
    FSettings       := TFileActionsSettings.Create
  else
    FSettings.SetDefaults;
end;

function TFileActionsConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( cFileActionsCaption, TFrameOptionPageFileActions, Self );
end;

procedure TFileActionsConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FMainItem then
      FMainItem     := nil;
    if AComponent = FToolsItem then
      FToolsItem    := nil;
  end;
end;

function TFileActionsConfig.GetAssociates: string;
begin
  Result            := FSettings.AssociatesText;
end;

procedure TFileActionsConfig.SetAssociates( const AValue: string );
begin
  FSettings.AssociatesText := AValue;
end;

function TFileActionsConfig.GetMenuNameLength: Integer;
begin
  Result            := FSettings.MenuNameLength;
end;

procedure TFileActionsConfig.SetMenuNameLength( const AValue: Integer );
begin
  FSettings.MenuNameLength := AValue;
end;

function TFileActionsConfig.AddAction( const AList: TActionList; const ACaption, ACategory: string;
  const AExecute: TNotifyEvent ): TAction;
begin
  Result            := TAction.Create( AList );
  Result.Caption    := ACaption;
  Result.Category   := ACategory;
  Result.OnExecute  := AExecute;
  Result.ActionList := AList;
end;

function TFileActionsConfig.AddCommandAction( const AList: TActionList; const ACommand: TFileActionCommand;
  const ACategory: string ): TAction;
begin
  Result            := TFileActionMenuAction.CreateForCommand( AList, ACommand );
  Result.Caption    := CommandName( ACommand );
  Result.Category   := ACategory;
  Result.OnExecute  := CommandExecute;
  Result.OnUpdate   := CommandUpdate;
  Result.ActionList := AList;
end;

procedure TFileActionsConfig.CreateActions;
begin
  FMenuActions      := TActionList.Create( nil );
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
    FCommandActions[ Command ] := AddCommandAction( FMenuActions, Command, '' );
  // The local menu: the root first, its items after it in the root's category plus '.Items' ( the
  // INTAEditorLocalMenu contract; one level of nesting only )
  FLocalActions     := TActionList.Create( nil );
  AddAction( FLocalActions, cFileActionsCaption, cLocalMenuCategory, RootExecute );
  var Items         := cLocalMenuCategory + '.Items';
  for var Entry in MenuLayout( CommandsShown( fapEditorTab, ftkFile ) ) do
    if Entry.IsSeparator then
      AddAction( FLocalActions, '-', Items, nil ).Enabled := False
    else
      AddCommandAction( FLocalActions, Entry.Command, Items );
end;

procedure TFileActionsConfig.InstallMenus;
var
  EditorServices    : IOTAEditorServices;
  Services          : INTAServices;
begin
  if not Supports( BorlandIDEServices, IOTAEditorServices, EditorServices ) then
    raise ENotSupportedException.Create( 'File Actions: the IDE has no editor services' );
  // After the IDE's Module category ( View Messages, Show in Explorer ), where the tab menu shows it
  EditorServices.GetEditorLocalMenu.RegisterActionList( FLocalActions, cLocalMenuCategory, cEdMenuCatModule );
  FLocalRegistered  := True;

  // The top-level menu alone is left out when its place cannot be found; the other three menus do not need it
  if not Supports( BorlandIDEServices, INTAServices, Services ) then
    NoteInMessages( 'File Actions: the IDE offers no services to add a main menu with, so the File Actions menu ' +
      'after Component is left out.  The Project Manager, editor tab and Tools > DDevExtensions menus work.' )
  else if FindMenuItem( cComponentMenuName ) = nil then
    NoteInMessages( 'File Actions: the IDE''s Component menu was not found, so the File Actions menu that goes after ' +
      'it is left out.  The Project Manager, editor tab and Tools > DDevExtensions menus work.' )
  else
  begin
    FMainItem       := TMenuItem.Create( nil );
    FMainItem.FreeNotification( Self );
    FillMenu( FMainItem );
    var Root        := AddAction( FMenuActions, cFileActionsCaption, '', RootExecute );
    Services.AddActionMenu( cComponentMenuName, Root, FMainItem, True, False );
  end;

  // Tools > DDevExtensions > Files > File Actions, one entry in the Files group; the DDevExtensions menu is made
  // before the late loaders run
  var Group         := DDevExtensionsMenuGroup( mgFiles );
  if Group <> nil then
  begin
    FToolsItem      := TMenuItem.Create( nil );
    FToolsItem.FreeNotification( Self );
    FillMenu( FToolsItem );
    Group.Add( FToolsItem );
  end;
end;

procedure TFileActionsConfig.FillMenu( const ARoot: TMenuItem );
begin
  ARoot.Caption     := cFileActionsCaption;
  for var Entry in MenuLayout( CommandsShown( fapMainMenu, ftkFile ) ) do
  begin
    if Entry.IsSeparator then
    begin
      ARoot.Add( NewLine );
      Continue;
    end;
    var Item        := TMenuItem.Create( ARoot );
    Item.Action     := FCommandActions[ Entry.Command ];
    ARoot.Add( Item );
  end;
  ARoot.Add( NewLine );
  var OptionsItem   := TMenuItem.Create( ARoot );
  OptionsItem.Caption := 'File Actions Options...';
  OptionsItem.OnClick := OptionsExecute;
  ARoot.Add( OptionsItem );
end;

procedure TFileActionsConfig.RegisterProjectMenu;
var
  ProjectManager    : IOTAProjectManager;
begin
  if not Supports( BorlandIDEServices, IOTAProjectManager, ProjectManager ) then
    raise ENotSupportedException.Create( 'File Actions: the IDE has no Project Manager services' );
  var Creator       := TFileActionsProjectMenuCreator.Create( Self );
  var Notifier      : IOTAProjectMenuItemCreatorNotifier := Creator;
  // The service is looked up again when removing, not held from here
  FProjectMenu      := TIndexedLifetime.Create( Notifier, ProjectManager.AddMenuItemCreatorNotifier( Notifier ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAProjectManager ).RemoveMenuItemCreatorNotifier( AIndex );
    end );
  FProjectMenuObject := Creator;
end;

procedure TFileActionsConfig.UnregisterProjectMenu;
begin
  if FProjectMenuObject <> nil then
    TFileActionsProjectMenuCreator( FProjectMenuObject ).Detach;
  FProjectMenuObject := nil;
  TIndexedLifetime.ReleaseAndNil( FProjectMenu );
end;

procedure TFileActionsConfig.ProjectMenuDestroyed;
begin
  FProjectMenuObject := nil;
  if FProjectMenu <> nil then
    FProjectMenu.Abandon;
end;

procedure TFileActionsConfig.RootExecute( Sender: TObject );
begin
  // The submenu opens by itself; the handler keeps the action enabled
end;

procedure TFileActionsConfig.CommandUpdate( Sender: TObject );
begin
  // Never the Tag: Delphi writes the cursor's line there for the editor's menu ( see FileActionsMenuAction )
  var Action        := Sender as TFileActionMenuAction;
  var Command       := Action.Command;
  var Target        := TFileActionsTarget.Make( ftkFile, CurrentEditorFile );
  Action.Caption    := CommandCaption( Command, Target, FSettings.MenuNameLength );
  Action.Enabled    := CommandEnabled( Command, Target );
  Action.Checked    := CommandChecked( Command, Target );
end;

procedure TFileActionsConfig.CommandExecute( Sender: TObject );
begin
  RunCommand( ( Sender as TFileActionMenuAction ).Command, ftkFile, CurrentEditorFile );
end;

procedure TFileActionsConfig.OptionsExecute( Sender: TObject );
begin
  ShowOptionPage( cFileActionsCaption );
end;

procedure TFileActionsConfig.RunCommand( const ACommand: TFileActionCommand; const AKind: TFileActionsTargetKind;
  const AFileName: string );
begin
  try
    // A command that reads the file from disk offers to save the editor's changes first
    if not SaveFirst( ACommand, AFileName ) then
      Exit;
    // Looked up again: the file may have changed since the menu was made, or just been saved
    var Target      := TFileActionsTarget.Make( AKind, AFileName );
    case ACommand of
      facCopyFileTo:
        CopyFileTo( Target );
      facDeleteFile:
        DeleteFiles( Target );
      facReadOnly:
        SwitchReadOnly( Target );
    else
      RunShellCommand( ACommand, Target, FShell, GetEnvironmentVariable( 'ComSpec' ) );
    end;
  except
    // What the disk, the shell or another program refused; anything else is a defect and reaches the IDE
    on E: EFileActionsError do
      ShowError( E.Message );
    on E: EOSError do
      ShowError( Format( '%s: %s ( Windows error %d )', [ CommandName( ACommand ), E.Message, E.ErrorCode ] ) );
    on E: EInOutError do
      ShowError( Format( '%s: %s ( error %d )', [ CommandName( ACommand ), E.Message, E.ErrorCode ] ) );
    on E: EOleSysError do
      ShowError( Format( '%s: %s ( HRESULT $%.8x )', [ CommandName( ACommand ), E.Message, Cardinal( E.ErrorCode ) ] ) );
    on E: EClipboardException do
      ShowError( Format( '%s: the clipboard is in use by another program ( %s )', [ CommandName( ACommand ),
        E.Message ] ) );
  end;
end;

function TFileActionsConfig.SaveFirst( const ACommand: TFileActionCommand; const AFileName: string ): Boolean;
begin
  Result            := True;
  if AFileName = '' then
    Exit;
  // The unit's module for a form file: saving the unit saves its form
  var Module        := FindOpenModule( AFileName );
  if not NeedsSaveFirst( ACommand, ( Module <> nil ) and IsModuleModified( Module ) ) then
    Exit;
  // Not kept across the question: looked up again after it
  Module            := nil;
  var Answer        := MessageDlg( Format( 'Save %s first?%s%s%s uses the file as it is on disk.  Yes saves your ' +
    'changes first; No goes on with the file on disk, without them.', [ ExtractFileName( AFileName ), sLineBreak,
    sLineBreak, CommandName( ACommand ) ] ), mtConfirmation, [ mbYes, mbNo, mbCancel ], 0, mbYes );
  case Answer of
    mrYes:
      begin
        Module      := FindOpenModule( AFileName );
        if Module = nil then
          raise EFileActionsError.CreateFmt( '%s was closed meanwhile; nothing was saved.', [ AFileName ] );
        if not Module.Save( False, True ) then
          raise EFileActionsError.CreateFmt( '%s: Delphi did not save %s, so nothing was done.  Your changes are still ' +
            'in the editor.', [ CommandName( ACommand ), AFileName ] );
      end;
    mrNo:
      ;
  else
    // Cancel, or the dialog closed
    Result          := False;
  end;
end;

procedure TFileActionsConfig.DeleteFiles( const ATarget: TFileActionsTarget );
begin
  if not CommandEnabled( facDeleteFile, ATarget ) then
    raise EFileActionsError.CreateFmt( 'Delete File cannot delete %s: it is gone, or a project file.',
      [ ATarget.FileName ] );
  var ProjectFiles  : TArray<string>;
  var OutputFolders : TArray<string>;
  HoldingProjects( ATarget.FileName, ProjectFiles, OutputFolders );
  var Files         := FilesToDelete( ATarget.FileName, FSettings.Associates, OutputFolders,
    function( AFile: string ): Boolean
    begin
      Result        := FileExists( AFile );
    end );
  // Checked before the question, so a file that cannot go is reported before anything is changed
  var Reason        : string;
  if not FShell.CanRecycle( Files, Reason ) then
    raise EFileActionsError.Create( 'Delete File: nothing was deleted: ' + Reason );
  if not AskUser( DeleteConfirmationText( Files, ProjectFiles ), 'File Actions: Delete File', '&Delete', mbCancel ) then
    Exit;
  // Recycled FIRST: the IDE is changed only for files that went.  Closing or removing first would lose the editor's
  // changes and the project entry of a file the shell then refused to recycle
  var ShellResult   : HRESULT;
  var Outcome       := DeleteOutcome( Files, FShell.Recycle( Files, False, ShellResult ) );
  // A module is closed only when its own ( primary ) file is gone: a recycled .dfm leaves its unit's .pas on disk,
  // and that module stays open
  var Closed        : TArray<string> := nil;
  var StillOpen     : TArray<string> := nil;
  var Modules       := BorlandIDEServices as IOTAModuleServices;
  for var FileName in Outcome.Recycled do
    try
      var Module    := Modules.FindModule( FileName );
      if ( Module <> nil ) and not FileExists( Module.FileName ) then
      begin
        // Read first: the module is gone once it is closed
        var ModuleFile := Module.FileName;
        if Module.CloseModule( True ) then
          Closed    := Closed + [ ModuleFile ]
        else
          StillOpen := StillOpen + [ ModuleFile ];
      end;
    except
      // Of the IDE or another plug-in, of a class we cannot know.  The files are gone: the projects and the report must follow
      on E: Exception do
        StillOpen   := StillOpen + [ Format( '%s: %s ( %s )', [ FileName, E.Message, E.ClassName ] ) ];
    end;
  // Each project found again by its file name: the dialog ran in between, and one closed meanwhile is skipped.  A
  // project the IDE refuses is noted and the rest still done; every refusal is reported at the end
  var RemovedFrom   : TArray<string> := nil;
  var NotRemovedFrom : TArray<string> := nil;
  if Outcome.ChosenFileGone then
    for var ProjectFile in ProjectFiles do
    begin
      var Project   := FindGroupProject( ProjectFile );
      if Project = nil then
      begin
        NotRemovedFrom := NotRemovedFrom + [ ExtractFileName( ProjectFile ) + ': no longer in the project group' ];
        Continue;
      end;
      try
        for var FileName in Outcome.Recycled do
          if Project.FindModuleInfo( FileName ) <> nil then
            Project.RemoveFile( FileName );
        if Project.FindModuleInfo( ATarget.FileName ) <> nil then
          NotRemovedFrom := NotRemovedFrom + [ ExtractFileName( ProjectFile ) + ': the file is still listed' ]
        else
          RemovedFrom := RemovedFrom + [ ProjectFile ];
      except
        // The IDE's own refusal, of a class we cannot know: kept, with its class and message, and reported below
        on E: Exception do
          NotRemovedFrom := NotRemovedFrom + [ Format( '%s: %s ( %s )', [ ExtractFileName( ProjectFile ), E.Message,
            E.ClassName ] ) ];
      end;
    end;
  var Report        := DeleteOutcomeText( Outcome, Closed, StillOpen, RemovedFrom, NotRemovedFrom );
  if Report = '' then
    Exit;
  if Failed( ShellResult ) then
    Report          := Report + sLineBreak + sLineBreak + Format( 'The shell reported: %s ( HRESULT $%.8x ).',
      [ SysErrorMessage( Cardinal( ShellResult ) ), Cardinal( ShellResult ) ] );
  ShowError( Report );
end;

procedure TFileActionsConfig.SwitchReadOnly( const ATarget: TFileActionsTarget );
begin
  if not CommandEnabled( facReadOnly, ATarget ) then
    raise EFileActionsError.CreateFmt( 'Read Only cannot change %s: it is not there.', [ ATarget.FileName ] );
  // A project's file: the attribute, and the open editor to match; never a save or reload of the project module
  if SwitchesAttributeOnly( ATarget ) then
  begin
    SetOpenEditorReadOnly( ATarget.FileName, ToggleReadOnly( ATarget.FileName ) );
    Exit;
  end;
  // The unit's module for a form file: its save writes the form, and its reload reads the form's attribute
  var Module        := FindOpenModule( ATarget.FileName );
  var Steps         := ReadOnlySteps( ATarget.IsReadOnly, Module <> nil, ( Module <> nil ) and
    IsModuleModified( Module ) );
  // Never kept across a call that can show UI ( a save can ask, an error is a dialog ): looked up again at each step
  Module            := nil;
  var Toggled       := False;
  for var Step in Steps do
    case Step of
      rosSave:
        begin
          Module    := FindOpenModule( ATarget.FileName );
          // Stopped here, so nothing reloads over the editor's changes
          var Saved := ( Module <> nil ) and Module.Save( False, True );
          Module    := nil;
          if not Saved then
          begin
            if Toggled then
              ShowError( Format( '%s is writable now, but Delphi did not save your changes ( or the file was ' +
                'closed meanwhile ): any that were open are still in the editor.  Save them yourself.',
                [ ATarget.FileName ] ) )
            else
              ShowError( Format( 'Read Only was not switched on for %s: Delphi did not save your changes ( or the ' +
                'file was closed meanwhile ).', [ ATarget.FileName ] ) );
            Exit;
          end;
        end;
      rosToggle:
        begin
          ToggleReadOnly( ATarget.FileName );
          Toggled   := True;
        end;
      rosRefresh:
        begin
          // Closed meanwhile: nothing to reload
          Module    := FindOpenModule( ATarget.FileName );
          if Module <> nil then
            Module.Refresh( True );
          Module    := nil;
        end;
    else
      raise EArgumentOutOfRangeException.CreateFmt( 'Read Only has no rule for step %d', [ Ord( Step ) ] );
    end;
end;

procedure TFileActionsConfig.CopyFileTo( const ATarget: TFileActionsTarget );
begin
  if not CommandEnabled( facCopyFileTo, ATarget ) then
    raise EFileActionsError.CreateFmt( 'Copy File To cannot copy %s: it is not there.', [ ATarget.FileName ] );
  var Folder        : string;
  if not PickFolder( ATarget, Folder ) then
    Exit;
  var Files         := CopyToFiles( ATarget.FileName, Folder,
    function( AFile: string ): Boolean
    begin
      Result        := FileExists( AFile );
    end );
  var Targets       : TArray<string> := nil;
  var AnyThere      := False;
  for var Item in Files do
  begin
    Targets         := Targets + [ Item.Target ];
    AnyThere        := AnyThere or Item.TargetExists;
  end;
  var Decision      := CopyToDecision( ATarget.FileName, Files[ 0 ].Target, AnyThere );
  var MustAsk       : Boolean;
  case Decision of
    ctdCopy:
      MustAsk       := False;
    ctdAskReplace:
      MustAsk       := True;
    ctdSameFile:
      raise EFileActionsError.CreateFmt( 'Copy File To: %s is the file itself.  Pick another folder.', [
        Files[ 0 ].Target ] );
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Copy File To has no rule for decision %d', [ Ord( Decision ) ] );
  end;
  // Changes in an editor can be neither kept nor merged once its file is another one
  for var Target in Targets do
    if IsOpenWithChanges( Target ) then
      raise EFileActionsError.CreateFmt( 'Copy File To: %s is open in Delphi with changes not saved, so nothing was ' +
        'copied.  Save or close it first.', [ Target ] );
  // Never a silent overwrite: a file that is there is replaced only when the user says so
  if MustAsk and not AskUser( CopyToReplaceText( Files ), 'File Actions: Copy File To', '&Replace', mbNo ) then
    Exit;
  CopyFilesToTargets( Files );
  // A replaced file that is open would otherwise show, and later save, what it held before
  RefreshOpenFiles( Targets );
  if AskUser( CopyToDoneText( Files ) + sLineBreak + 'Open the copy in Delphi?', 'File Actions: Copy File To', '&Open',
    mbNo ) then
    ( BorlandIDEServices as IOTAActionServices ).OpenFile( Files[ 0 ].Target );
end;

end.
