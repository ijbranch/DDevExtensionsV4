{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Implements the IDE Path Compactor plugin: owns the Tools-menu item, the
/// persisted settings, and the macro table that <c>PathCompactorCore</c> needs
/// in order to expand library-path entries the way the IDE does.
/// </summary>
/// <remarks>
/// The registry layer is deliberately not reimplemented — <c>TLibraryPathHandler</c>
/// from <c>LibraryPathSorter</c> reads and writes the per-platform values, and
/// <c>TLibraryPathBackupManager</c> provides the entire backup and rollback
/// story. This unit adds only what the compactor needs on top.
/// </remarks>
unit PathCompactor;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, Vcl.Menus, PluginConfig, SimpleXmlIntf, MenuGroups, CreatedVariables;

type
  /// <summary>Plugin entry point that owns the Tools-menu item and the settings.</summary>
  TPathCompactorPlugin = class( TPluginConfig )
  private
    /// <summary>Tools-menu item that opens the compactor dialog.</summary>
    FMenuItem: TInjectedMenuItem;
    /// <summary>Also define accepted variables in the Windows user environment.</summary>
    FWriteUserEnvironment: Boolean;
    /// <summary>Backing field for CreatedVariables.</summary>
    FCreatedVariables: TCreatedVariables;
    /// <summary>OnClick handler for the Tools-menu item.</summary>
    /// <param name="Sender">The Tools-menu item.</param>
    procedure MenuItemClick( Sender: TObject );
  protected
    /// <summary>Sets the default values and names the record of created variables, before the settings load.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the plugin and inserts the Tools-menu item beneath the Path Sorter.</summary>
    constructor Create;
    /// <summary>Removes the menu item and frees the record of created variables.</summary>
    destructor Destroy; override;

    /// <summary>Opens the compactor dialog.</summary>
    procedure ShowCompactor;

    /// <summary>Reads the settings, and takes over the record of created variables that older builds kept among them.
    /// </summary>
    /// <param name="Node">The plugin's settings node.</param>
    procedure LoadFromXml( Node: IXmlNode ); override;
    /// <summary>Saves the settings, and tells why when they could not be saved.  They stay marked as changed, so the
    /// next change of any setting tries again.</summary>
    /// <returns>The reason for the user; empty when they were saved.</returns>
    function SaveReportingFailure: string;

    /// <summary>The variables this plugin created, in both IDEs; a change is written at once.</summary>
    property CreatedVariables: TCreatedVariables read FCreatedVariables;
  published
    /// <summary>Also define accepted variables in the Windows user environment.</summary>
    property WriteUserEnvironment: Boolean read FWriteUserEnvironment write FWriteUserEnvironment;
  end;

/// <summary>Plugin entry point that creates or frees PathCompactorPlugin.</summary>
/// <param name="Unload">False to create the plugin object at start-up; True to free it at shutdown.</param>
procedure InitPlugin( Unload: Boolean );

/// <summary>Singleton instance of the plugin (nil when not loaded).</summary>
var
  PathCompactorPlugin: TPathCompactorPlugin;

implementation

uses
  System.IOUtils, System.StrUtils, ToolsAPI,
  IDEUtils, ToolsAPIHelpers, MenuIcons, Main, IDEHooks, StartupNotices,
  PathCompactorCore,
  FrmPathCompactor;

const
  /// <summary>Where the record of created variables is kept, under HKEY_CURRENT_USER; the IDE's version follows, as in the
  /// name of the settings file, and a profile other than the normal one has a key of its own below it.</summary>
  cCreatedVariablesKey = 'Software\DDevExtensions\PathCompactor\';

{ TPathCompactorPlugin }

procedure TPathCompactorPlugin.Init;
begin
  inherited Init;
  FWriteUserEnvironment := False;
  FCreatedVariables := TCreatedVariables.CreateForIde( cCreatedVariablesKey + DelphiVersion,
    ( BorlandIDEServices as IOTAServices ).GetBaseRegistryKey );
end;

constructor TPathCompactorPlugin.Create;
var
  ToolsMenu         : TMenuItem;
  I, InsertIndex    : Integer;
begin
  inherited Create( AppDataDirectory + '\PathCompactor.xml', 'PathCompactor' );

  ToolsMenu         := FindMenuItem( 'ToolsMenu' );
  if ToolsMenu <> nil then
  begin
    var Item        := TMenuItem.Create( ToolsMenu );
    FMenuItem       := TInjectedMenuItem.Create( Item );
    Item.Caption    := 'IDE Path &Compactor...';
    SetMenuIcon( Item, miPathCompactor );
    Item.OnClick    := MenuItemClick;

    // Sit directly beneath the Path Sorter. Searching for the sorter's own
    // caption rather than copying its "first item containing Build" scan
    // matters: two plugins both inserting at the Build item land at the same
    // index, so the order would depend on registration order, not intent.
    InsertIndex     := -1;
    for I := 0 to ToolsMenu.Count - 1 do
      if Pos( 'IDE Path &Sorter', ToolsMenu.Items[ I ].Caption ) > 0 then
      begin
        InsertIndex := I + 1;
        Break;
      end;

    // The sorter is skippable via DDevExtensions.DisabledFeatures, so fall
    // back to the Build item when it is not there.
    if InsertIndex < 0 then
      for I := 0 to ToolsMenu.Count - 1 do
        if Pos( 'Build', ToolsMenu.Items[ I ].Caption ) > 0 then
        begin
          InsertIndex := I + 1;
          Break;
        end;

    if InsertIndex > 0 then
      ToolsMenu.Insert( InsertIndex, Item )
    else
      ToolsMenu.Add( Item );
  end;
end;

destructor TPathCompactorPlugin.Destroy;
begin
  FreeAndNil( FMenuItem );
  FreeAndNil( FCreatedVariables );
  inherited Destroy;
end;

procedure TPathCompactorPlugin.MenuItemClick( Sender: TObject );
begin
  ShowCompactor;
end;

procedure TPathCompactorPlugin.ShowCompactor;
begin
  TFormPathCompactor.Execute;
end;

procedure TPathCompactorPlugin.LoadFromXml( Node: IXmlNode );
begin
  inherited LoadFromXml( Node );
  try
    // Only here: without a settings node, or a file that can be read, there is nothing to take over yet
    FCreatedVariables.TakeOverLists( Node );
  except
    on E: ECreatedVariablesError do
      UserNotices.Add( 'The Path Compactor''s record of the variables it created could not be taken over from an older ' +
        'version.  It is tried again when the IDE next starts.' + sLineBreak + sLineBreak + E.Message, nkWarning );
  end;
end;

function TPathCompactorPlugin.SaveReportingFailure: string;
begin
  Configuration.BeginUpdate;
  try
    Save;
  finally
    Result          := Configuration.EndUpdateReportingFailure;
  end;
  if ( Result = '' ) and Configuration.SavesBlocked then
    Result          := 'DDevExtensions saves no settings until the IDE is restarted.';
end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    PathCompactorPlugin := TPathCompactorPlugin.Create
  else
  begin
    // Close the dialog BEFORE freeing the plugin. It is modeless and owned by
    // Application, so it outlives us; unloading the package with the window
    // still up would leave a live window running unloaded code.
    TFormPathCompactor.CloseInstance;
    PathCompactorPlugin.Free;
    PathCompactorPlugin := nil;
  end;
end;

end.

