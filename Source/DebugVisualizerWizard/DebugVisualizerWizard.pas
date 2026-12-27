{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea: XE Plus Pack's Debug Visualizer Wizard ( JED Software, Jeremy        *}
{* North ).  The generated source follows Embarcadero's visualizer samples.   *}
{*                                                                            *}
{******************************************************************************}

unit DebugVisualizerWizard;

/// <summary>
/// The Debug Visualizer Wizard feature: a wizard that writes a Delphi 13 debugger visualizer, its viewer frame and a
/// design-only package to install it with.  It is opened from File > New > Other ( a gallery item, Delphi > New ) and
/// from Tools > DDevExtensions > Debugger > New Debug Visualizer.  It has no settings and no options page.
/// Everything it registers ( the gallery wizard by its index, the Tools menu item ) comes out when the feature is
/// destroyed at wizard shutdown.  It keeps no IDE module, and nothing of a visualizer it generated: that code runs
/// in the generated package, not in DDevExtensions.  The rules are in <see cref="DebugVisualizerCore"/>, the window
/// in <see cref="DebugVisualizerViews"/>.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.SysUtils, Vcl.Menus,
  PluginConfig, GalleryItem;

type
  /// <summary>The Debug Visualizer Wizard feature: its gallery item and its menu item.</summary>
  TDebugVisualizerWizardConfig = class( TPluginConfig )
  private
    /// <summary>The File > New > Other item; nil when none.</summary>
    FGallery: TGalleryItem;
    /// <summary>Tools > DDevExtensions > Debugger > New Debug Visualizer; nil when not made, or freed with the
    /// DDevExtensions menu.</summary>
    FToolsItem: TMenuItem;
    /// <summary>Registers the File > New > Other gallery item.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the gallery item.</exception>
    procedure RegisterGallery;
    /// <summary>Adds Tools > DDevExtensions > Debugger > New Debug Visualizer; when the DDevExtensions menu is not
    /// there, says so in the Messages view and leaves it out ( the gallery item still works ).</summary>
    procedure InstallMenu;
    /// <summary>Shows the wizard, then opens what it wrote when asked.</summary>
    /// <exception cref="System.SysUtils.EInvalidOpException">The wizard reported files written but listed no unit: a
    /// broken assumption.</exception>
    procedure Run;
    /// <summary>Opens the wizard from the Tools menu.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure NewClick( Sender: TObject );
  protected
    /// <summary>Forgets the menu item when the IDE freed it itself.</summary>
    /// <param name="AComponent">The component being removed.</param>
    /// <param name="Operation">Whether it is being removed or inserted.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates the feature: registers the gallery item and adds the menu item.  Nothing is shown.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the gallery item.</exception>
    constructor Create;
    /// <summary>Takes out the gallery item and the menu item.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the gallery item; the menu item is
    /// taken out and the feature freed all the same.</exception>
    destructor Destroy; override;
  end;

/// <summary>Starts or stops the Debug Visualizer Wizard by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
/// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the gallery item.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing the gallery item at shutdown.
/// </exception>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  System.UITypes, System.IOUtils, Vcl.Dialogs,
  ToolsAPI,
  IDEDialogs, IDEModules, Main, MenuGroups, ToolsAPIHelpers, DebugVisualizerCore, DebugVisualizerViews;

const
  /// <summary>The gallery item's unique identifier.</summary>
  cGalleryId        = 'DDevExtensions.DebugVisualizerWizard';
  /// <summary>The feature's name, in its message boxes.</summary>
  cFeatureCaption   = 'Debug Visualizer Wizard';

var
  /// <summary>The feature, while it is started.</summary>
  DebugVisualizerWizardConfig: TDebugVisualizerWizardConfig;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    DebugVisualizerWizardConfig := TDebugVisualizerWizardConfig.Create
  else
    FreeAndNil( DebugVisualizerWizardConfig );

end;

/// <summary>The active project's file, looked up here and not kept.</summary>
/// <returns>The file; empty when there is no active project.</returns>
function ActiveProjectFile: string;
begin

  Result            := '';
  var intfProject   := GetActiveProject;
  if intfProject <> nil then Result := intfProject.FileName;

end;

/// <summary>Which of some files the IDE has open, so the wizard does not replace them under the editor.  Each is
/// looked for under every name it may be open as ( <c>OpenModuleNames</c> ).  The modules are looked up here and not kept.</summary>
/// <param name="APaths">The files' full paths.</param>
/// <returns>Those open, each marked when it has unsaved changes.</returns>
function FilesOpenInIDE( const APaths: TArray<string> ): TArray<string>;
var
  intfModules       : IOTAModuleServices;
begin

  Result            := [ ];
  if not Supports( BorlandIDEServices, IOTAModuleServices, intfModules ) then Exit;

  for var sPath in APaths do
  begin
    var bOpen       := False;
    var bModified   := False;
    for var sModulePath in OpenModuleNames( sPath ) do
    begin
      var intfModule := intfModules.FindModule( sModulePath );
      if intfModule = nil then Continue;

      bOpen         := True;
      if IsModuleModified( intfModule ) then bModified := True;
    end;
    if bModified then
      Result        := Result + [ sPath + ' (with unsaved changes)' ]
    else if bOpen then
      Result        := Result + [ sPath ];
  end;

end;

/// <summary>Opens what the wizard wrote: the package joins the project group ( the user's projects stay open ), then
/// the units open in the editor.  What the IDE cannot open is said, naming the file.</summary>
/// <param name="AResult">What was written.</param>
procedure OpenWritten( const AResult: TDebugVisualizerWizardResult );
var
  intfActions       : IOTAActionServices;
begin

  if not Supports( BorlandIDEServices, IOTAActionServices, intfActions ) then
  begin
    TellUser( cFeatureCaption, 'The Debug Visualizer Wizard wrote its files, but the IDE offers no way to open them.', mtWarning );
    Exit;
  end;

  if ( AResult.PackageFile <> '' ) and not intfActions.OpenProject( AResult.PackageFile, False ) then
    TellUser( cFeatureCaption, Format( 'The Debug Visualizer Wizard wrote %s, but the IDE could not open it.', [ AResult.PackageFile ] ),
      mtWarning );
  for var sUnit in AResult.Units do
    if not intfActions.OpenFile( sUnit ) then
      TellUser( cFeatureCaption, Format( 'The Debug Visualizer Wizard wrote %s, but the IDE could not open it.', [ sUnit ] ), mtWarning );

end;

{ TDebugVisualizerWizardConfig }

constructor TDebugVisualizerWizardConfig.Create;
begin

  // No settings are stored: the node name only keeps the feature's place in DDevExtensions' settings file
  inherited Create( AppDataDirectory + '\DebugVisualizerWizard.xml', 'DebugVisualizerWizard' );
  // A raise here runs the destructor, which takes out whatever was made
  RegisterGallery;
  InstallMenu;

end;

destructor TDebugVisualizerWizardConfig.Destroy;
begin

  try
    try
      // The gallery item first, so the IDE runs no new wizard while the feature is taken apart
      TGalleryItem.ReleaseAndNil( FGallery );
    finally
      // Freeing the item takes it out of its menu ( the Debugger group goes too when this was its last item )
      DDevExtensionsMenuRemove( FToolsItem );
    end;
  finally
    inherited Destroy;
  end;

end;

procedure TDebugVisualizerWizardConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin

  inherited Notification( AComponent, Operation );
  if ( Operation = opRemove ) and ( AComponent = FToolsItem ) then FToolsItem := nil;

end;

procedure TDebugVisualizerWizardConfig.RegisterGallery;
begin

  var rDetails      : TGalleryItemDetails;
  rDetails.Id       := cGalleryId;
  rDetails.Name     := 'Debug Visualizer';
  rDetails.Comment  := 'Use a wizard to create a new debugger visualizer.';
  rDetails.Page     := 'New';
  // Delphi's: the wizard writes Delphi
  rDetails.Personality := sDelphiPersonality;
  // Delphi > New, as XE Plus Pack's, else the root
  rDetails.Categories := [ sCategoryDelphiNew, sCategoryRoot ];
  FGallery          := TGalleryItem.Create( cFeatureCaption, rDetails,
    procedure
    begin
      Run;
    end );

end;

procedure TDebugVisualizerWizardConfig.InstallMenu;
begin

  // The DDevExtensions menu is made before the late loaders run
  var oGroup        := DDevExtensionsMenuGroup( mgDebugger );
  if oGroup = nil then
  begin
    NoteInMessages( 'Debug Visualizer Wizard: the Tools > DDevExtensions menu was not found, so Tools > ' +
      'DDevExtensions > Debugger > New Debug Visualizer is left out.  File > New > Other > Debug Visualizer works.' );
    Exit;
  end;

  FToolsItem        := TMenuItem.Create( nil );
  FToolsItem.FreeNotification( Self );
  FToolsItem.Caption := 'New Debug &Visualizer...';
  FToolsItem.OnClick := NewClick;
  oGroup.Add( FToolsItem );

end;

procedure TDebugVisualizerWizardConfig.Run;
begin

  var rContext      := Default( TDebugVisualizerWizardContext );
  rContext.Spec     := TDebugVisualizerSpec.New;
  // Beside the active project, or in Delphi 13's projects folder; never XE Plus Pack's c:\test\
  rContext.Spec.Folder := DefaultVisualizerFolder( ActiveProjectFile, TPath.GetDocumentsPath );
  rContext.Themer   := ApplyIDETheme;
  rContext.OpenFiles := FilesOpenInIDE;

  var rResult       : TDebugVisualizerWizardResult;
  if not ExecuteDebugVisualizerWizard( rContext, rResult ) then Exit;

  // The wizard always writes the visualizer unit: none listed is a broken assumption, not a user's mistake
  if Length( rResult.Units ) = 0 then
    raise EInvalidOpException.Create( 'Debug Visualizer Wizard: the wizard reported files written, but listed ' +
      'no unit' );

  if rResult.OpenInIDE then
    OpenWritten( rResult )
  else
    TellUser( cFeatureCaption, Format( 'The Debug Visualizer Wizard wrote its files to %s.', [ TPath.GetDirectoryName( rResult.Units[ 0 ] ) ]
      ), mtInformation );

end;

procedure TDebugVisualizerWizardConfig.NewClick( Sender: TObject );
begin

  Run;

end;

end.
