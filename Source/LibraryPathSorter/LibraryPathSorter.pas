{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit LibraryPathSorter;

/// <summary>
/// Implements the IDE Path Sorter plugin: reads and writes the per-platform Library/Browsing/etc.
/// path values stored in the Delphi registry, sorts them, and keeps a versioned backup history so
/// any change can be rolled back.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, Vcl.Menus, System.Win.Registry, System.Generics.Collections, System.Variants, ToolsAPI, TreePages,
  PluginConfig, Main, MenuGroups, SimpleXmlIntf, SimpleXmlImport, IDEUtils, IDEHooks, ToolsAPIHelpers, MenuIcons,
  PathCompactorCore, LibraryPathBackups, LibraryPathRegistry;

type
  /// <summary>
  /// Identifies which Library-key value name a path operation targets.
  /// Canonically declared in <c>PathCompactorCore</c> (which is RTL-only, so the
  /// compactor's testable core can use it without pulling in ToolsAPI); aliased
  /// here so existing callers keep compiling.
  /// </summary>
  TLibraryPathType = PathCompactorCore.TLibraryPathType;

  /// <summary>
  /// Registry-value-name and display-name helper for <see cref="TLibraryPathType"/>.
  /// Aliased from <c>PathCompactorCore</c> — a second helper declared for the same
  /// type would not merge with the first, it would silently shadow it.
  /// </summary>
  TLibraryPathTypeHelper = PathCompactorCore.TLibraryPathTypeHelper;

  /// <summary>Snapshot of one path-type/platform value; declared in <c>LibraryPathBackups</c>.</summary>
  TPathBackup = LibraryPathBackups.TPathBackup;

  /// <summary>The shared backup history; declared in the RTL-only, unit-tested <c>LibraryPathBackups</c>.</summary>
  TLibraryPathBackupManager = LibraryPathBackups.TLibraryPathBackupManager;

  /// <summary>Raised when a library-path value cannot be written; declared in <c>LibraryPathRegistry</c>.</summary>
  ELibraryPathError = LibraryPathRegistry.ELibraryPathError;

  /// <summary>Reads and writes the path values of the running IDE.</summary>
  TLibraryPathHandler = class( TLibraryPathRegistry )
  public
    /// <summary>Creates the handler for the running IDE's base registry key.</summary>
    constructor Create;
  end;

  /// <summary>Plugin entry point that owns the menu item, backup manager and path handler.</summary>
  TLibraryPathSorterPlugin = class( TPluginConfig )
  private
    /// <summary>Tools-menu item that opens the sorter dialog.</summary>
    FMenuItem: TInjectedMenuItem;
    /// <summary>Owned backup history manager.</summary>
    FBackupManager: TLibraryPathBackupManager;
    /// <summary>Owned registry path handler.</summary>
    FPathHandler: TLibraryPathHandler;
    /// <summary>OnClick handler for the Tools-menu item.</summary>
    /// <param name="Sender">The Tools-menu item.</param>
    procedure MenuItemClick( Sender: TObject );
  public
    /// <summary>Creates the plugin and inserts the Tools-menu item near "Build Statistics".</summary>
    constructor Create;
    /// <summary>Destroys the menu item, backup manager and path handler.</summary>
    destructor Destroy; override;
    /// <summary>Opens the sorter dialog (TFormLibraryPathSorter).</summary>
    procedure ShowSorter;
    /// <summary>Owned backup history manager.</summary>
    property BackupManager: TLibraryPathBackupManager read FBackupManager;
    /// <summary>Owned registry path handler.</summary>
    property PathHandler: TLibraryPathHandler read FPathHandler;
  end;

/// <summary>Plugin entry point that creates or frees LibraryPathSorterPlugin.</summary>
/// <param name="Unload">False to create the plugin object at start-up; True to free it at shutdown.</param>
procedure InitPlugin( Unload: Boolean );

/// <summary>Singleton instance of the plugin (nil when not loaded).</summary>
var
  LibraryPathSorterPlugin: TLibraryPathSorterPlugin;

implementation

uses
  Vcl.Controls, FrmLibraryPathSorter;

{ TLibraryPathHandler }

constructor TLibraryPathHandler.Create;
begin
  inherited Create( ( BorlandIDEServices as IOTAServices ).GetBaseRegistryKey );
end;

{ TLibraryPathSorterPlugin }

constructor TLibraryPathSorterPlugin.Create;
var
  ToolsMenu         : TMenuItem;
  I, InsertIndex    : Integer;
begin
  FPathHandler      := TLibraryPathHandler.Create;
  FBackupManager    := TLibraryPathBackupManager.Create(
    BackupHistoryFile( AppDataDirectory, DelphiVersion ), OlderBackupHistoryFile( AppDataDirectory, DelphiVersion ) );

  inherited Create( AppDataDirectory + '\LibraryPathSorter.xml', 'LibraryPathSorter' );

  // Add menu item to Tools menu, after Build Statistics
  ToolsMenu         := FindMenuItem( 'ToolsMenu' );
  if ToolsMenu <> nil then
  begin
    var Item        := TMenuItem.Create( ToolsMenu );
    FMenuItem       := TInjectedMenuItem.Create( Item );
    Item.Caption    := 'IDE Path &Sorter...';
    SetMenuIcon( Item, miPathSorter );
    Item.OnClick    := MenuItemClick;

    // Find Build Statistics menu item and insert after it
    InsertIndex     := -1;
    for I := 0 to ToolsMenu.Count - 1 do
    begin
      if Pos( 'Build', ToolsMenu.Items[ I ].Caption ) > 0 then
      begin
        InsertIndex := I + 1;
        Break;
      end;
    end;

    if InsertIndex > 0 then
      ToolsMenu.Insert( InsertIndex, Item )
    else
      ToolsMenu.Add( Item );
  end;
end;

destructor TLibraryPathSorterPlugin.Destroy;
begin
  FreeAndNil( FMenuItem );
  FreeAndNil( FBackupManager );
  FreeAndNil( FPathHandler );
  inherited Destroy;
end;

procedure TLibraryPathSorterPlugin.MenuItemClick( Sender: TObject );
begin
  ShowSorter;
end;

procedure TLibraryPathSorterPlugin.ShowSorter;
begin
  TFormLibraryPathSorter.Execute;
end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    LibraryPathSorterPlugin := TLibraryPathSorterPlugin.Create
  else
  begin
    // Close the dialog BEFORE freeing the plugin. It is modeless and owned by
    // Application, so it outlives us; and it reaches back through
    // LibraryPathSorterPlugin.PathHandler, which is about to become nil.
    TFormLibraryPathSorter.CloseInstance;
    LibraryPathSorterPlugin.Free;
    LibraryPathSorterPlugin := nil;
  end;
end;

end.

