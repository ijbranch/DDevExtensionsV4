{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Code Template Wizard, by Jeremy North ( JED    *}
{* Software ).  Written anew for Plus Pack ( PP.AddIn.CodeTemplateWizard ),   *}
{* a later project, and moved here in 4.9.4; no code of XE Plus Pack's is     *}
{* used.                                                                      *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Code Template Wizard feature: a four-page wizard that makes or edits an IDE code template, opened from File >
/// New > Other ( a gallery item, category Other ), from Edit > Edit Code Template ( when the active file is an
/// <c>.xml</c> ) and from Tools > DDevExtensions > Files > New Code Template.  It remembers the author and folder last
/// used in DDevExtensions' settings file; it has no options page.  Everything it registers ( the gallery wizard by its
/// index, the Edit menu item and its action, the Tools menu item ) comes out when the feature is destroyed at wizard
/// shutdown.  It keeps no IDE module: the active one is looked up inside each call.  The rules are in
/// <see cref="CodeTemplateCore"/>, the windows in <see cref="CodeTemplateViews"/>.
/// </summary>
unit CodeTemplateWizard;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.SysUtils, Vcl.Menus, Vcl.ActnList,
  PluginConfig, GalleryItem, CodeTemplateCore, CodeTemplateViews;

type
  /// <summary>The Code Template Wizard feature: its remembered details, its gallery item and its menu items.</summary>
  TCodeTemplateWizardConfig = class( TPluginConfig )
  private
    /// <summary>The details the published properties read and write.</summary>
    FSettings: TCodeTemplateWizardSettings;
    /// <summary>The user has been told that this session saves no settings.</summary>
    FToldNotSaved: Boolean;
    /// <summary>The File > New > Other item; nil when none.</summary>
    FGallery: TGalleryItem;
    /// <summary>Holds the Edit Code Template action; frees it.</summary>
    FActions: TActionList;
    /// <summary>Edit > Edit Code Template; nil when not made, or freed by the IDE.</summary>
    FEditItem: TMenuItem;
    /// <summary>Tools > DDevExtensions > Files > New Code Template; nil when not made, or freed with the
    /// DDevExtensions menu.</summary>
    FToolsItem: TMenuItem;
    /// <summary>Getter for <see cref="Author"/>.</summary>
    /// <returns>The author.</returns>
    function GetAuthor: string;
    /// <summary>Setter for <see cref="Author"/>.</summary>
    /// <param name="AValue">The author.</param>
    procedure SetAuthor( const AValue: string );
    /// <summary>Getter for <see cref="Folder"/>.</summary>
    /// <returns>The folder.</returns>
    function GetFolder: string;
    /// <summary>Setter for <see cref="Folder"/>.</summary>
    /// <param name="AValue">The folder.</param>
    procedure SetFolder( const AValue: string );
    /// <summary>Registers the File > New > Other gallery item.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the gallery item.</exception>
    procedure RegisterGallery;
    /// <summary>Adds Tools > DDevExtensions > Files > New Code Template, then Edit > Edit Code Template after Select
    /// All.  The Tools item is left out when the DDevExtensions menu is not there, and the Edit item when the IDE has no
    /// Select All item or no services to add one with, each with a note in the Messages view.</summary>
    procedure InstallMenus;
    /// <summary>Opens the wizard for a new template, with the author and folder last used.</summary>
    procedure NewTemplate;
    /// <summary>Opens the wizard on a template file, or says why the file cannot be edited.</summary>
    /// <param name="AFileName">The file.</param>
    procedure EditTemplate( const AFileName: string );
    /// <summary>Fills in the host services and shows the wizard.</summary>
    /// <param name="AContext">What it starts from; its host services are filled in here.</param>
    procedure Run( var AContext: TCodeTemplateWizardContext );
    /// <summary>Stores the details the wizard remembers.</summary>
    /// <param name="ASettings">The details.</param>
    procedure Remember( const ASettings: TCodeTemplateWizardSettings );
    /// <summary>Says the author and folder could not be saved after a template was written.</summary>
    /// <param name="AReason">Why not.</param>
    procedure TellNotRemembered( const AReason: string );
    /// <summary>Opens a new template's wizard from the Tools menu.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure NewClick( Sender: TObject );
    /// <summary>Opens the wizard on the active <c>.xml</c> file.</summary>
    /// <param name="Sender">The action.</param>
    procedure EditExecute( Sender: TObject );
    /// <summary>Enables Edit Code Template only when the active file is an <c>.xml</c>.</summary>
    /// <param name="Sender">The action.</param>
    procedure EditUpdate( Sender: TObject );
  protected
    /// <summary>Sets the details to their defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>Forgets a menu item the IDE freed itself.</summary>
    /// <param name="AComponent">The component being removed.</param>
    /// <param name="Operation">Whether it is being removed or inserted.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates the feature: loads its details, registers the gallery item and adds the menu items.  Nothing
    /// is shown.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the gallery item.</exception>
    constructor Create;
    /// <summary>Takes out the gallery item and the menu items with their action.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration; the rest is taken
    /// out and the feature freed all the same.</exception>
    destructor Destroy; override;
  published
    /// <summary>The author last used for a new template.</summary>
    property Author: string read GetAuthor write SetAuthor;
    /// <summary>The folder a new template was last saved to.</summary>
    property Folder: string read GetFolder write SetFolder;
  end;

/// <summary>Starts or stops the Code Template Wizard by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
/// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the gallery item.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration at shutdown.
/// </exception>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  System.UITypes, System.IOUtils, System.Win.ComObj,
  Vcl.Dialogs,
  ToolsAPI,
  Main, MenuGroups, ToolsAPIHelpers, IDEDialogs, IDEModules, StartParameterClasses;

const
  /// <summary>The IDE menu Edit Code Template goes after on the Edit menu ( XE Plus Pack's place ).</summary>
  cSelectAllActionName = 'EditSelectAll';
  /// <summary>The gallery item's unique identifier.</summary>
  cGalleryId = 'DDevExtensions.CodeTemplateWizard';
  /// <summary>The feature's name, in its menu items, boxes and gallery item.</summary>
  cFeatureCaption = 'Code Template Wizard';

var
  /// <summary>The feature, while it is started.</summary>
  CodeTemplateWizardConfig: TCodeTemplateWizardConfig;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    CodeTemplateWizardConfig := TCodeTemplateWizardConfig.Create
  else
    FreeAndNil( CodeTemplateWizardConfig );

end;

/// <summary>Opens a written template in the IDE's editor, saying so when the IDE cannot.</summary>
/// <param name="AFileName">The file.</param>
procedure OpenInIDE( const AFileName: string );
var
  intfActions       : IOTAActionServices;
begin

  if ( not Supports( BorlandIDEServices, IOTAActionServices, intfActions ) ) or
    ( not intfActions.OpenFile( AFileName ) ) then
    TellUser( cFeatureCaption, Format( 'Code Template Wizard wrote %s, but the IDE could not open it.', [ AFileName ] ),
      mtWarning );

end;

/// <summary>The file name the IDE's editor shows, and whether any of its editors holds changes not saved.  The module
/// is looked up here and not kept.</summary>
/// <param name="AModified">Set True when the file has changes not saved.</param>
/// <returns>The file name; empty when no file is open.</returns>
function CurrentFile( out AModified: Boolean ): string;
var
  intfModules       : IOTAModuleServices;
begin

  Result            := '';
  AModified         := False;
  if not Supports( BorlandIDEServices, IOTAModuleServices, intfModules ) then Exit;

  var intfModule    := intfModules.CurrentModule;
  if intfModule = nil then Exit;

  Result            := intfModule.FileName;
  AModified         := IsModuleModified( intfModule );

end;

/// <summary>The file name of the editor buffer in front, for the menu's enabled state: one lookup, run on every idle
/// update, so it reads nothing else.  The buffer is not kept.</summary>
/// <returns>The file name; empty when no editor is open.</returns>
function ActiveEditorFile: string;
var
  intfEditors       : IOTAEditorServices;
begin

  Result            := '';
  if not Supports( BorlandIDEServices, IOTAEditorServices, intfEditors ) then Exit;
  var intfBuffer    := intfEditors.TopBuffer;
  if intfBuffer <> nil then Result := intfBuffer.FileName;

end;

/// <summary>Whether a file is a code template by its name: the IDE reads only <c>.xml</c>.</summary>
/// <param name="AFileName">The file.</param>
/// <returns>True for an <c>.xml</c>.</returns>
function IsTemplateFile( const AFileName: string ): Boolean;
begin

  Result            := SameText( ExtractFileExt( AFileName ), cTemplateExtension );

end;

{ TCodeTemplateWizardConfig }

constructor TCodeTemplateWizardConfig.Create;
begin

  inherited Create( AppDataDirectory + '\CodeTemplateWizard.xml', 'CodeTemplateWizard' );
  // A raise here runs the destructor, which takes out whatever was made
  RegisterGallery;
  InstallMenus;

end;

destructor TCodeTemplateWizardConfig.Destroy;
begin

  try
    try
      // The gallery item first, so the IDE runs no new wizard while the feature is taken apart
      TGalleryItem.ReleaseAndNil( FGallery );
    finally
      // Freeing the items takes them out of their menus ( the Files group goes too when this was its last item ); the
      // list frees its action
      DDevExtensionsMenuRemove( FToolsItem );
      FreeAndNil( FEditItem );
      FreeAndNil( FActions );
    end;
  finally
    inherited Destroy;
  end;

end;

procedure TCodeTemplateWizardConfig.Init;
begin

  inherited Init;
  FSettings         := TCodeTemplateWizardSettings.Defaults;

end;

procedure TCodeTemplateWizardConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin

  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FEditItem then FEditItem := nil;
    if AComponent = FToolsItem then FToolsItem := nil;
  end;

end;

function TCodeTemplateWizardConfig.GetAuthor: string;
begin

  Result            := FSettings.Author;

end;

procedure TCodeTemplateWizardConfig.SetAuthor( const AValue: string );
begin

  FSettings.Author  := AValue;

end;

function TCodeTemplateWizardConfig.GetFolder: string;
begin

  Result            := FSettings.Folder;

end;

procedure TCodeTemplateWizardConfig.SetFolder( const AValue: string );
begin

  FSettings.Folder  := AValue;

end;

procedure TCodeTemplateWizardConfig.RegisterGallery;
begin

  var rDetails      : TGalleryItemDetails;
  rDetails.Id       := cGalleryId;
  rDetails.Name     := cFeatureCaption;
  rDetails.Comment  := 'Use a wizard to create a new code template.';
  rDetails.Page     := 'Other';
  rDetails.Personality := sDefaultPersonality;
  rDetails.Categories := [ sCategoryGalileoOther ];
  FGallery          := TGalleryItem.Create( cFeatureCaption, rDetails,
    procedure
    begin
      NewTemplate;
    end );

end;

procedure TCodeTemplateWizardConfig.InstallMenus;
var
  intfServices      : INTAServices;
begin

  // Tools > DDevExtensions > Files > New Code Template first: it needs no IDE anchor.  The DDevExtensions menu is
  // made before the late loaders run
  var oGroup        := DDevExtensionsMenuGroup( mgFiles );
  // The ways in that are there, for the notes about the Edit item
  var sOtherWays    := 'File > New > Other works.';
  if oGroup = nil then
    NoteInMessages( 'Code Template Wizard: the Tools > DDevExtensions menu was not found, so Tools > DDevExtensions > ' +
      'Files > New Code Template is left out.  File > New > Other > Code Template Wizard works.' )
  else
  begin
    sOtherWays      := 'File > New > Other and Tools > DDevExtensions > Files work.';
    FToolsItem      := TMenuItem.Create( nil );
    FToolsItem.FreeNotification( Self );
    FToolsItem.Caption := '&New Code Template...';
    FToolsItem.OnClick := NewClick;
    oGroup.Add( FToolsItem );
  end;

  // Edit > Edit Code Template alone is left out when its place cannot be found
  if not Supports( BorlandIDEServices, INTAServices, intfServices ) then
  begin
    NoteInMessages( 'Code Template Wizard: the IDE offers no services to add a main menu item with, so Edit > Edit ' +
      'Code Template is left out.  ' + sOtherWays );
    Exit;
  end;
  if FindMenuItem( cSelectAllActionName ) = nil then
  begin
    NoteInMessages( 'Code Template Wizard: the IDE''s Edit > Select All item was not found, so Edit > Edit Code ' +
      'Template, which goes after it, is left out.  ' + sOtherWays );
    Exit;
  end;

  FActions          := TActionList.Create( nil );
  var oAction       := TAction.Create( FActions );
  oAction.Caption   := 'Edit Code Template...';
  oAction.Hint      := 'Edit the active code template file with the Code Template Wizard';
  oAction.OnExecute := EditExecute;
  oAction.OnUpdate  := EditUpdate;
  oAction.ActionList := FActions;
  FEditItem         := TMenuItem.Create( nil );
  FEditItem.FreeNotification( Self );
  FEditItem.Action  := oAction;
  intfServices.AddActionMenu( cSelectAllActionName, oAction, FEditItem, True, False );

end;

procedure TCodeTemplateWizardConfig.Run( var AContext: TCodeTemplateWizardContext );
begin

  AContext.DocumentsFolder := TPath.GetDocumentsPath;
  AContext.Remembered := FSettings;
  AContext.Themer   := ApplyIDETheme;
  AContext.HasUnsavedChanges := IsOpenWithChanges;
  AContext.Reloader :=
    procedure( const AFileName: string )
    begin
      RefreshOpenFiles( [ AFileName ] );
    end;
  AContext.Opener   := OpenInIDE;
  AContext.Rememberer := Remember;
  ExecuteCodeTemplateWizard( AContext );

end;

procedure TCodeTemplateWizardConfig.Remember( const ASettings: TCodeTemplateWizardSettings );
begin

  FSettings         := ASettings;
  try
    Save;
    // Saves are blocked for the session: Save left the file alone without an error, so it is said here, once
    if Configuration.SavesBlocked and not FToldNotSaved then
    begin
      FToldNotSaved := True;
      TellNotRemembered( 'DDevExtensions saves no settings until the IDE is restarted.' );
    end;
  except
    // The template is already written: a settings file that cannot be saved is said, and the wizard closes as written
    on E: EInOutError do TellNotRemembered( E.Message );
    on E: EStreamError do TellNotRemembered( E.Message );
    on E: EOSError do TellNotRemembered( E.Message );
    on E: EOleError do TellNotRemembered( E.Message ); // the XML document's own errors
  end;

end;

procedure TCodeTemplateWizardConfig.TellNotRemembered( const AReason: string );
begin

  TellUser( cFeatureCaption, 'The template was written, but the Code Template Wizard could not remember its author ' +
    'and folder for next time.' + sLineBreak + sLineBreak + AReason, mtWarning );

end;

procedure TCodeTemplateWizardConfig.NewTemplate;
begin

  var rContext      := Default( TCodeTemplateWizardContext );
  rContext.Template := TCodeTemplate.New;
  rContext.Template.Author := FSettings.Author;
  rContext.Folder   := FSettings.Folder;
  Run( rContext );

end;

procedure TCodeTemplateWizardConfig.EditTemplate( const AFileName: string );
begin

  var rContext      := Default( TCodeTemplateWizardContext );
  // Before the file is read, so a change that comes while it is read counts as one
  rContext.EditedState := TFileSnapshot.Take( TPath.GetFullPath( AFileName ) );
  try
    rContext.Template := LoadCodeTemplate( AFileName, rContext.Dropped );
  except
    // Not a template, or unreadable: said in the feature's words, naming the file
    on E: ECodeTemplateError do
    begin
      TellUser( cFeatureCaption, 'Code Template Wizard cannot edit this file.' + sLineBreak + sLineBreak +
        E.Message.TrimRight( [ '.' ] ) + '.', mtError );
      Exit;
    end;
  end;

  // A language the wizard does not know is never used as a folder name: the template opens with none chosen
  if KnownTemplateLanguage( rContext.Template.Language ) = '' then
    TellUser( cFeatureCaption, Format( '%s names no language the Code Template Wizard knows ( %s ).  It opens ' +
      'with none chosen: choose one on the Code page before writing it.', [ TPath.GetFileName( AFileName ),
      string.Join( ', ', cTemplateLanguages ) ] ), mtWarning );

  rContext.FileName := TPath.GetFileName( AFileName );
  rContext.Folder   := TPath.GetDirectoryName( AFileName );
  rContext.EditedFile := TPath.GetFullPath( AFileName );
  Run( rContext );

end;

procedure TCodeTemplateWizardConfig.NewClick( Sender: TObject );
begin

  NewTemplate;

end;

procedure TCodeTemplateWizardConfig.EditUpdate( Sender: TObject );
begin

  ( Sender as TAction ).Enabled := IsTemplateFile( ActiveEditorFile );

end;

procedure TCodeTemplateWizardConfig.EditExecute( Sender: TObject );
begin

  var bModified     : Boolean;
  var sFileName     := CurrentFile( bModified );
  if sFileName = '' then Exit;

  // Checked again: the menu's state was set at the last idle moment, and the front file may have changed since
  if not IsTemplateFile( sFileName ) then
  begin
    TellUser( cFeatureCaption, Format( '%s is not a code template: the Code Template Wizard edits only .xml files.',
      [ TPath.GetFileName( sFileName ) ] ), mtInformation );
    Exit;
  end;

  // The wizard reads and writes the file on disk, so changes still in the editor would be lost
  if bModified then
  begin
    TellUser( cFeatureCaption, Format( 'Save %s first: the Code Template Wizard edits the file as it is on disk.',
      [ TPath.GetFileName( sFileName ) ] ), mtInformation );
    Exit;
  end;

  EditTemplate( sFileName );

end;

end.
