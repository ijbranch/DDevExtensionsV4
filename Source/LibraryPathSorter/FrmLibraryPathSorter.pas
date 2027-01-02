{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Hosts the IDE Path Sorter dialog: lets the user view, reorder, deduplicate, sort, validate and
/// apply Library/Browsing/etc. paths per platform, with platform-category filtering and an
/// integrated backup history view.
/// </summary>
unit FrmLibraryPathSorter;

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Types, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.Buttons, System.Generics.Collections,
  // PathCompactorCore is required directly, not merely via LibraryPathSorter's
  // alias: a type alias re-exports neither the enumeration's members
  // (lptSearchPath and friends) nor the record helper that supplies
  // ToDisplayName / ToRegistryValueName.
  FrmBase, LibraryPathSorter, PathCompactorCore, PathListMoves, FolderProbe;

type
  /// <summary>
  /// Modeless dialog with two side-by-side panels (Original vs Working) that lets the user safely
  /// edit the IDE's library paths for any installed platform and roll back via the backup history.
  /// </summary>
  TFormLibraryPathSorter = class( TFormBase )
    /// <summary>Top container panel hosting the path-type and platform pickers.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom strip panel hosting Apply/Close/status.</summary>
    pnlBottom: TPanel;
    /// <summary>Main panel hosting the Original/Working split.</summary>
    pnlMain: TPanel;
    /// <summary>Splitter between the main panel and the backups panel.</summary>
    Splitter: TSplitter;
    /// <summary>Container panel for the Original (read-only) paths list.</summary>
    pnlCurrent: TPanel;
    /// <summary>Splitter between the Original and Working panels.</summary>
    SplitterPanels: TSplitter;
    /// <summary>Container panel for the editable Working paths list and its action bar.</summary>
    pnlWorking: TPanel;
    /// <summary>Caption label for cboPathType.</summary>
    lblPathType: TLabel;
    /// <summary>Path-type picker (Library, Browsing, Debug DCU, ...).</summary>
    cboPathType: TComboBox;
    /// <summary>Caption label for cboPlatform.</summary>
    lblPlatform: TLabel;
    /// <summary>Platform picker, filtered by the platform-category checkboxes.</summary>
    cboPlatform: TComboBox;
    /// <summary>Caption label for lstCurrent (updated with item count and legend).</summary>
    lblCurrent: TLabel;
    /// <summary>Read-only list of paths currently stored in the registry.</summary>
    lstCurrent: TListBox;
    /// <summary>Caption label for lstWorking (updated with item count and legend).</summary>
    lblWorking: TLabel;
    /// <summary>Editable working list of paths (drag-and-drop reorderable).</summary>
    lstWorking: TListBox;
    /// <summary>Closes the dialog (warning the user when changes were applied).</summary>
    btnClose: TBitBtn;
    /// <summary>Writes the working list back to the registry (with verification and backup).</summary>
    btnApply: TBitBtn;
    /// <summary>Restores the selected backup snapshot into the registry.</summary>
    btnRestore: TBitBtn;
    /// <summary>Manually creates a backup snapshot of the current registry value.</summary>
    btnBackup: TBitBtn;
    /// <summary>Container panel for the backups history list.</summary>
    pnlBackups: TPanel;
    /// <summary>Caption label for lvBackups.</summary>
    lblBackups: TLabel;
    /// <summary>List view of available backup snapshots.</summary>
    lvBackups: TListView;
    /// <summary>Deletes the selected backup snapshot.</summary>
    btnDeleteBackup: TBitBtn;
    /// <summary>Status label updated with operation outcomes.</summary>
    lblStatus: TLabel;
    /// <summary>Label that surfaces the count of paths deleted from the working list.</summary>
    lblDeleted: TLabel;
    /// <summary>Static caution label warning the user about path-order side effects.</summary>
    lblCaution: TLabel;
    /// <summary>If checked, an automatic backup is created before each Apply.</summary>
    chkAutoBackup: TCheckBox;
    /// <summary>Strip hosting the working-list reorder/sort/copy speed buttons.</summary>
    pnlWorkingButtons: TPanel;
    /// <summary>Moves the selected working item up by one.</summary>
    btnWorkingUp: TSpeedButton;
    /// <summary>Moves the selected working item down by one.</summary>
    btnWorkingDown: TSpeedButton;
    /// <summary>Moves the selected working item to the top.</summary>
    btnWorkingTop: TSpeedButton;
    /// <summary>Moves the selected working item to the bottom.</summary>
    btnWorkingBottom: TSpeedButton;
    /// <summary>Copies the Original list into the Working list (resetting deletions).</summary>
    btnCopyToWorking: TSpeedButton;
    /// <summary>Alphabetises the Working list (case-insensitive, duplicates preserved).</summary>
    btnSortAlpha: TSpeedButton;
    /// <summary>Popup menu shown for the Working list.</summary>
    pmWorking: TPopupMenu;
    /// <summary>Deletes the selected working list entries (multi-select).</summary>
    mnuDeleteEntry: TMenuItem;
    /// <summary>Popup menu shown for the Original list.</summary>
    pmCurrent: TPopupMenu;
    /// <summary>Reports paths in Original that are not in Working with diff hints.</summary>
    mnuShowMissing: TMenuItem;
    /// <summary>Reports raw vs parsed counts and other diagnostics about the registry value.</summary>
    mnuShowDiagnostic: TMenuItem;
    /// <summary>Strip panel hosting the dynamically created platform-category checkboxes.</summary>
    pnlPlatformFilter: TPanel;
    /// <summary>Caption label for the platform-category filter strip.</summary>
    lblPlatformFilter: TLabel;
    /// <summary>Closes the dialog.</summary>
    /// <param name="Sender">The Close button.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Shows raw vs parsed registry counts and other diagnostics.</summary>
    /// <param name="Sender">The Show Diagnostic menu item.</param>
    procedure mnuShowDiagnosticClick( Sender: TObject );
    /// <summary>Shows paths from Original that are missing in Working (with diff hints).</summary>
    /// <param name="Sender">The Show Missing menu item.</param>
    procedure mnuShowMissingClick( Sender: TObject );
    /// <summary>Deletes the selected working entries after confirmation.</summary>
    /// <param name="Sender">The Delete Entry menu item.</param>
    procedure mnuDeleteEntryClick( Sender: TObject );
    /// <summary>Validates the working list and writes it back to the registry.</summary>
    /// <param name="Sender">The Apply button.</param>
    procedure btnApplyClick( Sender: TObject );
    /// <summary>Restores the selected backup snapshot into the registry.</summary>
    /// <param name="Sender">The Restore button.</param>
    procedure btnRestoreClick( Sender: TObject );
    /// <summary>Creates a manual backup snapshot of the current registry value.</summary>
    /// <param name="Sender">The Backup button.</param>
    procedure btnBackupClick( Sender: TObject );
    /// <summary>Deletes the selected backup snapshot from the history.</summary>
    /// <param name="Sender">The Delete Backup button.</param>
    procedure btnDeleteBackupClick( Sender: TObject );
    /// <summary>Asks about an arrangement not applied, saves the form layout and reminds the user to restart.</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="Action">Set to caFree ( the dialog is modeless and frees itself ), or caNone to stay open.</param>
    procedure FormClose( Sender: TObject; var Action: TCloseAction );
    /// <summary>
    /// Frees the per-form data. Runs however the form goes away, including when
    /// CloseInstance frees it on package unload without a Close.
    /// </summary>
    /// <param name="Sender">The form.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Initialises form fields, populates the pickers and loads paths.</summary>
    /// <param name="Sender">The form being created.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>OnCanResize handler of the splitter over the backup list: stops it where the buttons of the main panel
    /// would no longer fit.</summary>
    /// <param name="Sender">The splitter.</param>
    /// <param name="NewSize">The size it asks for; kept between the least and the greatest that fit.</param>
    /// <param name="Accept">Not changed.</param>
    procedure SplitterCanResize( Sender: TObject; var NewSize: Integer; var Accept: Boolean );
    /// <summary>Reloads the path lists when the path type changes.</summary>
    /// <param name="Sender">The path-type combo box.</param>
    procedure cboPathTypeChange( Sender: TObject );
    /// <summary>Reloads the path lists when the platform changes.</summary>
    /// <param name="Sender">The platform combo box.</param>
    procedure cboPlatformChange( Sender: TObject );
    /// <summary>Updates Restore/Delete button states for the selected backup.</summary>
    /// <param name="Sender">The backups list view.</param>
    /// <param name="Item">The item whose selection changed.</param>
    /// <param name="Selected">True when Item became selected, False when it lost the selection.</param>
    procedure lvBackupsSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
    /// <summary>Moves the selected working entries up by one position.</summary>
    /// <param name="Sender">The Up button.</param>
    procedure btnWorkingUpClick( Sender: TObject );
    /// <summary>Moves the selected working entries down by one position.</summary>
    /// <param name="Sender">The Down button.</param>
    procedure btnWorkingDownClick( Sender: TObject );
    /// <summary>Moves the selected working entries to the top of the list.</summary>
    /// <param name="Sender">The Top button.</param>
    procedure btnWorkingTopClick( Sender: TObject );
    /// <summary>Moves the selected working entries to the bottom of the list.</summary>
    /// <param name="Sender">The Bottom button.</param>
    procedure btnWorkingBottomClick( Sender: TObject );
    /// <summary>Resets the working list to a copy of the original list.</summary>
    /// <param name="Sender">The Copy to Working button.</param>
    procedure btnCopyToWorkingClick( Sender: TObject );
    /// <summary>Alphabetises the working list with safety checks against path loss.</summary>
    /// <param name="Sender">The Sort button.</param>
    procedure btnSortAlphaClick( Sender: TObject );
    /// <summary>Highlights matching items in the original list when working items are selected.</summary>
    /// <param name="Sender">The working list box.</param>
    procedure lstWorkingClick( Sender: TObject );
    /// <summary>Drag-over handler: only accepts drags originating in the working list.</summary>
    /// <param name="Sender">The working list box.</param>
    /// <param name="Source">The drag source.</param>
    /// <param name="X">Horizontal mouse position in client coordinates.</param>
    /// <param name="Y">Vertical mouse position in client coordinates.</param>
    /// <param name="State">The drag state.</param>
    /// <param name="Accept">Set True only when Source is the working list box.</param>
    procedure lstWorkingDragOver( Sender, Source: TObject; X, Y: Integer;
      State: TDragState; var Accept: Boolean );
    /// <summary>Drag-drop handler that reorders the working list to the drop position.</summary>
    /// <param name="Sender">The working list box.</param>
    /// <param name="Source">The drag source.</param>
    /// <param name="X">Horizontal drop position in client coordinates.</param>
    /// <param name="Y">Vertical drop position in client coordinates.</param>
    procedure lstWorkingDragDrop( Sender, Source: TObject; X, Y: Integer );
    /// <summary>Initiates an internal drag on plain left-click in the working list; a right-click selects the entry
    /// the menu is opened on.</summary>
    /// <param name="Sender">The working list box.</param>
    /// <param name="Button">The mouse button pressed.</param>
    /// <param name="Shift">The modifier keys and buttons held.</param>
    /// <param name="X">Horizontal mouse position in client coordinates.</param>
    /// <param name="Y">Vertical mouse position in client coordinates.</param>
    procedure lstWorkingMouseDown( Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer );
    /// <summary>Owner-draws working items, colouring duplicates red and invalid paths blue.</summary>
    /// <param name="Control">The working list box.</param>
    /// <param name="Index">The index of the item to draw.</param>
    /// <param name="Rect">The item's rectangle.</param>
    /// <param name="State">The item's owner-draw state.</param>
    procedure lstWorkingDrawItem( Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState );
    /// <summary>Owner-draws original items, marking missing-in-working pink and invalid blue.</summary>
    /// <param name="Control">The original (current) list box.</param>
    /// <param name="Index">The index of the item to draw.</param>
    /// <param name="Rect">The item's rectangle.</param>
    /// <param name="State">The item's owner-draw state.</param>
    procedure lstCurrentDrawItem( Control: TWinControl; Index: Integer;
      Rect: TRect; State: TOwnerDrawState );
  private
    /// <summary>The height the user gave the backup list, which it gets back when a window made lower is made higher.
    /// </summary>
    FBackupsHeight: Integer;
    /// <summary>Index of the working item currently being dragged (-1 when idle).</summary>
    FDragIndex: Integer;
    /// <summary>Snapshot of the original registry value used for diffing and backup.</summary>
    FOriginalPaths: string;
    /// <summary>The path type whose value is loaded; the picker may already show another one.</summary>
    FLoadedPathType: TLibraryPathType;
    /// <summary>The platform whose value is loaded; empty before the first load.</summary>
    FLoadedPlatform: string;
    /// <summary>Number of entries explicitly deleted by the user from the working list.</summary>
    FDeletedCount: Integer;
    /// <summary>True once a successful Apply has occurred (drives the close-time prompt).</summary>
    FChangesApplied: Boolean;
    /// <summary>Cache of (lower-cased path) -&gt; validity to keep owner-draw fast.</summary>
    FPathValidityCache: TDictionary<string, Boolean>;
    /// <summary>Asks the disc for the folders; a server that is off is tried once until the cache is cleared.</summary>
    FFolders: TFolderProbe;
    /// <summary>The macros the two IDEs resolve differently, so this IDE cannot judge an entry that uses one.  Built and
    /// dropped with FMacroTable.</summary>
    FDivergentNames: TStringList;
    /// <summary>Each entry's duplicate key ( <c>PathIdentity</c> ), by its raw text: the list repaints often, and each
    /// key costs a macro expansion.  Cleared with the validity cache.</summary>
    FDuplicateKeys: TDictionary<string, string>;
    /// <summary>
    /// Macro table used to expand entries for validity checking: this IDE's
    /// user overrides, the IDE built-ins and the process environment. Built on
    /// demand and dropped whenever the validity cache is invalidated.
    /// </summary>
    FMacroTable: TStringList;
    /// <summary>Full list of installed platforms (used to refill cboPlatform after filtering).</summary>
    FAllPlatforms: TStringList;
    /// <summary>Maps platform category -&gt; list of platforms in that category.</summary>
    FPlatformCategories: TDictionary<string, TStringList>;
    /// <summary>Dynamically created platform-category checkboxes (excluding the "All" one).</summary>
    FPlatformCheckboxes: TList<TCheckBox>;
    /// <summary>Dynamically created "All" checkbox above the category checkboxes.</summary>
    FChkAll: TCheckBox;
    /// <summary>The backups listed in lvBackups, in list order; Restore and Delete act on these records.</summary>
    FShownBackups: TArray<TPathBackup>;
    /// <summary>Returns True if the path at Index appears elsewhere in the listbox (case-insensitive).</summary>
    /// <param name="AListBox">The list box to search.</param>
    /// <param name="Index">The index of the item to test.</param>
    /// <returns>True when another item in AListBox has the same path.</returns>
    function IsDuplicatePath( AListBox: TListBox; Index: Integer ): Boolean;
    /// <summary>The key the Path Compactor marks duplicates by, for one entry of the selected platform.</summary>
    /// <param name="APath">The entry as listed.</param>
    /// <returns>Its <c>PathIdentity</c>.</returns>
    function DuplicateKey( const APath: string ): string;
    /// <summary>Returns True if APath also appears in the working listbox (trimmed compare).</summary>
    /// <param name="APath">The path to look for.</param>
    /// <returns>True when the working list contains APath.</returns>
    function IsPathInWorkingPanel( const APath: string ): Boolean;
    /// <summary>Tells whether APath is an existing folder, or one this dialog cannot judge (results are cached).</summary>
    /// <returns>False only when its folder was asked for and not found, or its server did not answer.</returns>
    /// <param name="APath">The library-path entry to check, macros unexpanded.</param>
    function IsPathValid( const APath: string ): Boolean;
    /// <summary>Clears FPathValidityCache (called on platform/path-type change).</summary>
    procedure InvalidatePathCache;
    /// <summary>Expands $(PLATFORM) and $(BDS)-style macros in APath for validity checking.</summary>
    /// <param name="APath">The library-path entry, macros unexpanded.</param>
    /// <returns>APath with the known macros expanded, $(PLATFORM) as the loaded platform; an unresolvable macro is left intact.</returns>
    function ExpandPathMacros( const APath: string ): string;
    /// <summary>Returns the macro table, building it on first use.</summary>
    /// <returns>The cached Name=Value macro table; owned by the form.</returns>
    function MacroTable: TStrings;
    /// <summary>Updates the panel-header captions with current counts and warning markers.</summary>
    procedure UpdatePanelLabels;
    /// <summary>Populates cboPlatform from the path handler.</summary>
    procedure LoadPlatforms;
    /// <summary>Populates cboPathType with the user-friendly path-type display names.</summary>
    procedure LoadPathTypes;
    /// <summary>Reads the current path value from the registry into both the original and working lists.</summary>
    procedure LoadCurrentPaths;
    /// <summary>Gives both lists a scroll bar for the longest original path, and scrolls them to the start.  The working list
    /// never holds another path.</summary>
    procedure SetScrollWidths;
    /// <summary>Initialises the working list with a copy of the original paths, in their stored order.</summary>
    procedure LoadWorkingPaths;
    /// <summary>Refreshes lvBackups from the backup manager, newest first.</summary>
    procedure LoadBackupHistory;
    /// <summary>Sets lblStatus.Caption.</summary>
    /// <param name="AMessage">The text to show.</param>
    procedure UpdateStatus( const AMessage: string );
    /// <summary>Recomputes the enabled state of the working-list and Apply buttons.</summary>
    procedure UpdateButtonStates;
    /// <summary>Returns the path type currently selected in cboPathType.</summary>
    /// <returns>The selected path type.</returns>
    function GetSelectedPathType: TLibraryPathType;
    /// <summary>Returns the platform currently selected in cboPlatform.</summary>
    /// <returns>The selected platform name, or Win32 when nothing is selected.</returns>
    function GetSelectedPlatform: string;
    /// <summary>Reads the working panel's rows with their selection.</summary>
    /// <returns>One row for each entry.</returns>
    function WorkingRows: TArray<TPathRow>;
    /// <summary>Moves the working panel's selected entries.</summary>
    /// <param name="AMove">Where they go.</param>
    procedure MoveSelection( AMove: TPathListMove );
    /// <summary>Tells whether the working panel differs from the value it was loaded from.</summary>
    /// <returns>True when there is an arrangement that has not been applied.</returns>
    function WorkingPanelChanged: Boolean;
    /// <summary>Asks before an arrangement that has not been applied is lost.</summary>
    /// <returns>True when there is none, or the user lets it go.</returns>
    function ConfirmDiscard: Boolean;
    /// <summary>Loads the value the two pickers show, or puts the pickers back when the user keeps the
    /// arrangement.</summary>
    procedure PickerChanged;
    /// <summary>The platforms the category boxes let through.</summary>
    /// <param name="AList">Receives the platform names.</param>
    procedure ListOfferedPlatforms( AList: TStrings );
    /// <summary>Joins listbox items with semicolons (no quoting; matches Delphi's native format).</summary>
    /// <param name="AListBox">The list box to read.</param>
    /// <returns>The items joined with semicolons.</returns>
    function GetPathsFromListBox( AListBox: TListBox ): string;
    /// <summary>Writes APaths to the registry, performs a read-back verification and reloads.</summary>
    /// <param name="APaths">The new semicolon-separated value.</param>
    /// <returns>True when the value was written; False when the user cancelled or the write was refused or failed.</returns>
    function ApplyPaths( const APaths: string ): Boolean;
    /// <summary>Asks whether every backup of a compaction is to be restored, when the chosen one is part of it.</summary>
    /// <param name="AChosen">The backup selected.</param>
    /// <returns>The backups to restore; nil when the user cancelled.</returns>
    function ChooseBackupsToRestore( const AChosen: TPathBackup ): TArray<TPathBackup>;
    /// <summary>Backs up the values that backups replace, then writes the backups: all of them, or none.</summary>
    /// <param name="ABackups">The backups to restore.</param>
    /// <returns>True when they were written; False when not, and the user has been told why.</returns>
    function RestoreBackups( const ABackups: TArray<TPathBackup> ): Boolean;
    /// <summary>Restores the form geometry and split-pane sizes from the registry.</summary>
    procedure LoadFormSettings;
    /// <summary>The least height at which the main panel shows all its buttons.</summary>
    /// <returns>The height in pixels.</returns>
    function LeastMainHeight: Integer;
    /// <summary>The least height at which the backup list shows its heading and a few rows.</summary>
    /// <returns>The height in pixels.</returns>
    function LeastBackupsHeight: Integer;
    /// <summary>The height the backup list can have while the main panel still shows all its buttons.</summary>
    /// <returns>The height in pixels, never under <c>LeastBackupsHeight</c>.</returns>
    function GreatestBackupsHeight: Integer;
    /// <summary>Gives the backup list a height, within the room there is.</summary>
    /// <param name="AHeight">The height wanted, in pixels.</param>
    procedure SetBackupsHeight( const AHeight: Integer );
    /// <summary>Persists the form geometry, split-pane sizes and category-checkbox states.</summary>
    procedure SaveFormSettings;
    /// <summary>Returns the high-level category of APlatform (Windows, Android, iOS, ...).</summary>
    /// <param name="APlatform">The platform name.</param>
    /// <returns>ARM, Windows, Android, iOS, macOS, Linux or Other.</returns>
    function CategorizePlatform( const APlatform: string ): string;
    /// <summary>(Re)builds the FPlatformCategories dictionary from FAllPlatforms.</summary>
    procedure BuildPlatformCategories;
    /// <summary>Creates the dynamic platform-category checkboxes on pnlPlatformFilter.</summary>
    procedure CreatePlatformCheckboxes;
    /// <summary>OnClick for an individual category checkbox; refilters the platform dropdown.</summary>
    /// <param name="Sender">The category checkbox clicked.</param>
    procedure PlatformCheckboxClick( Sender: TObject );
    /// <summary>OnClick for the "All" checkbox; toggles the category checkboxes' enabled state.</summary>
    /// <param name="Sender">The All checkbox.</param>
    procedure AllCheckboxClick( Sender: TObject );
    /// <summary>Synchronises the category checkboxes with the "All" checkbox state.</summary>
    procedure UpdateCategoryCheckboxes;
    /// <summary>Refilters cboPlatform to only contain platforms in the checked categories.</summary>
    procedure FilterPlatformDropdown;
  protected
    /// <summary>Lowers the backup list when a lower window leaves the main panel too little room, and gives it its height
    /// back in a higher one.</summary>
    procedure Resize; override;
  public
    /// <summary>Shows (or activates) the singleton sorter dialog.</summary>
    class procedure Execute;
    /// <summary>
    /// Destroys the open dialog, if any. Called when the design-time package is
    /// unloaded: the form is modeless and owned by Application, so it outlives
    /// the plugin, and leaving it standing means its code is unloaded from under
    /// a live window.
    /// </summary>
    class procedure CloseInstance;
  end;

  /// <summary>Singleton instance of the sorter dialog (nil while not shown).</summary>
var
  FormLibraryPathSorterInstance: TFormLibraryPathSorter = nil;

implementation

{$R *.dfm}

uses
  System.Math, System.Win.Registry, IDEUtils, Main, LibraryPathBackups, LibraryPathRegistry,
  // BuildMacroTable lives here: the Sorter needs the same IDE macro table the
  // Compactor uses, so that validity checking resolves what the IDE resolves.
  PathCompactorEnvVars;

const
  /// <summary>The most paths one question or message names.</summary>
  MaxPathsNamed     = 10;

  /// <summary>The pixels before the text of a row in either list.</summary>
  TextIndent        = 2;

  /// <summary>What to do once the paths are written.  Every running IDE holds the values from before in memory: saving its
  /// Library options before the restart writes those back over ours.</summary>
  RestartAdvice     = 'For the changes to take effect, you must close and reopen Delphi.' + #13#10#13#10 +
    'Until then, do not press Save in Tools > Options ( Language > Delphi > Library ), in this IDE or in any other running ' +
    'IDE ( 32-bit or 64-bit ): it would write the old paths back over these changes.';

/// <summary>The plug-in the window works for.</summary>
/// <returns>The plug-in; it closes the window before it goes.</returns>
/// <exception cref="EProgrammerNotFound">There is none.</exception>
function SorterPlugin: TLibraryPathSorterPlugin;
begin
  if LibraryPathSorterPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormLibraryPathSorter: no LibraryPathSorterPlugin' );
  Result            := LibraryPathSorterPlugin;
end;

class procedure TFormLibraryPathSorter.CloseInstance;
var
  Instance          : TFormLibraryPathSorter;
begin
  // Clear the singleton first: FormClose would otherwise try to clear it again
  // while the form is already being destroyed.
  Instance          := FormLibraryPathSorterInstance;
  FormLibraryPathSorterInstance := nil;
  Instance.Free;
end;

class procedure TFormLibraryPathSorter.Execute;
begin
  if FormLibraryPathSorterInstance <> nil then
  begin
    FormLibraryPathSorterInstance.ShowInFront;
    Exit;
  end;

  // Create into a local first: FormCreate does substantial work (registry reads,
  // dictionary builds) that can raise. The VCL frees the form on a constructor
  // exception, so assigning the global only after success avoids leaving it as a
  // dangling non-nil pointer that a later Execute would Show on freed memory.
  var Instance      := TFormLibraryPathSorter.Create( Application );
  FormLibraryPathSorterInstance := Instance;
  FormLibraryPathSorterInstance.Show;
end;

procedure TFormLibraryPathSorter.FormCreate( Sender: TObject );
begin

  FDragIndex        := -1;
  FDeletedCount     := 0;
  FChangesApplied   := False;
  FPathValidityCache := TDictionary<string, Boolean>.Create;
  FFolders          := TFolderProbe.Create;
  FDuplicateKeys    := TDictionary<string, string>.Create;
  FMacroTable       := TStringList.Create;
  FMacroTable.CaseSensitive := False;
  FMacroTable.NameValueSeparator := '=';
  FDivergentNames   := TStringList.Create;
  FAllPlatforms     := TStringList.Create;
  FPlatformCategories := TDictionary<string, TStringList>.Create;
  FPlatformCheckboxes := TList<TCheckBox>.Create;

  // The window can be made no lower than shows every button.  Before the saved size, which may be lower.
  FBackupsHeight    := pnlBackups.Height;
  Constraints.MinHeight := Height - ClientHeight + pnlTop.Height + LeastMainHeight + Splitter.Height + LeastBackupsHeight +
    pnlBottom.Height;

  // Load saved form position and size
  LoadFormSettings;

  // Enable owner-draw for duplicate highlighting and missing path detection
  lstWorking.Style  := lbOwnerDrawFixed;
  lstCurrent.Style  := lbOwnerDrawFixed;
  // An owner-drawn row keeps the height in the .dfm, which is too low for the IDE's font.  Both lists use the form's font.
  Canvas.Font       := Font;
  lstWorking.ItemHeight := Canvas.TextHeight( 'Wg' ) + 2;
  lstCurrent.ItemHeight := lstWorking.ItemHeight;

  // Enable multi-select on both panels
  lstCurrent.MultiSelect := True;
  lstWorking.MultiSelect := True;

  LoadPathTypes;
  LoadPlatforms;
  if cboPathType.Items.Count > 0 then
    cboPathType.ItemIndex := 0;

  // Build platform category checkboxes and apply filter
  BuildPlatformCategories;
  CreatePlatformCheckboxes;
  ListOfferedPlatforms( cboPlatform.Items );
  if cboPlatform.Items.Count > 0 then
    cboPlatform.ItemIndex := 0;

  chkAutoBackup.Checked := True;

  LoadCurrentPaths;
  LoadBackupHistory;
  UpdateButtonStates;
end;

procedure TFormLibraryPathSorter.FormClose( Sender: TObject; var Action: TCloseAction );
begin
  if not ConfirmDiscard then
  begin
    Action          := caNone;
    Exit;
  end;

  // Save form position, size, and panel width
  SaveFormSettings;

  // Said after each Apply and Restore as well; again here, because Delphi is still to be restarted
  if FChangesApplied then
    ShowMessage( 'Library paths have been updated.' + #13#10#13#10 + RestartAdvice );

  FormLibraryPathSorterInstance := nil;
  Action            := caFree;
end;

procedure TFormLibraryPathSorter.FormDestroy( Sender: TObject );
begin
  if FormLibraryPathSorterInstance = Self then
    FormLibraryPathSorterInstance := nil; // freed by its owner rather than through Close / CloseInstance
  FreeAndNil( FPathValidityCache );
  FreeAndNil( FFolders );
  FreeAndNil( FDuplicateKeys );
  FreeAndNil( FMacroTable );
  FreeAndNil( FDivergentNames );
  FreeAndNil( FPlatformCheckboxes );

  if ( FPlatformCategories <> nil ) then
    for var CatList in FPlatformCategories.Values do
      CatList.Free;
  FreeAndNil( FPlatformCategories );

  FreeAndNil( FAllPlatforms );
end;

procedure TFormLibraryPathSorter.LoadPathTypes;
var
  PathType          : TLibraryPathType;
begin
  cboPathType.Items.Clear;
  for PathType := Low( TLibraryPathType ) to High( TLibraryPathType ) do
    cboPathType.Items.Add( PathType.ToDisplayName );
end;

procedure TFormLibraryPathSorter.LoadPlatforms;
var
  Platforms         : TStringList;
begin

  cboPlatform.Items.Clear;
  FAllPlatforms.Clear;

  Platforms         := SorterPlugin.PathHandler.GetAvailablePlatforms;
  try
    FAllPlatforms.Assign( Platforms );
    cboPlatform.Items.Assign( Platforms );
  finally
    Platforms.Free;
  end;

end;

function TFormLibraryPathSorter.GetSelectedPathType: TLibraryPathType;
begin
  if ( cboPathType.ItemIndex >= 0 ) and
    ( cboPathType.ItemIndex <= Ord( High( TLibraryPathType ) ) ) then
    Result          := TLibraryPathType( cboPathType.ItemIndex )
  else
    Result          := lptSearchPath;
end;

function TFormLibraryPathSorter.GetSelectedPlatform: string;
begin
  if cboPlatform.ItemIndex >= 0 then
    Result          := cboPlatform.Items[ cboPlatform.ItemIndex ]
  else
    Result          := 'Win32';
end;

procedure TFormLibraryPathSorter.LoadCurrentPaths;
var
  PathList          : TStringList;
begin
  lstCurrent.Items.Clear;
  lstWorking.Items.Clear;
  FOriginalPaths    := '';
  FDeletedCount     := 0;
  FLoadedPathType   := GetSelectedPathType;
  FLoadedPlatform   := GetSelectedPlatform;
  InvalidatePathCache;

  FOriginalPaths    := SorterPlugin.PathHandler.ReadPaths( FLoadedPathType, FLoadedPlatform );

  PathList          := TStringList.Create;
  try
    SplitPaths( PathList, FOriginalPaths, False );
    RemoveBlankEntries( PathList );
    lstCurrent.Items.Assign( PathList );
  finally
    PathList.Free;
  end;
  SetScrollWidths;

  UpdateStatus( Format( '%d paths loaded', [ lstCurrent.Items.Count ] ) );
  LoadWorkingPaths;
  UpdatePanelLabels;
  UpdateButtonStates;
end;

procedure TFormLibraryPathSorter.SetScrollWidths;
begin
  // The IDE's font, in bold: a row turns bold while the window is open
  Canvas.Font       := Font;
  Canvas.Font.Style := [ fsBold ];
  var Widest        := 0;
  for var I := 0 to lstCurrent.Items.Count - 1 do
    Widest          := Max( Widest, Canvas.TextWidth( lstCurrent.Items[ I ] ) );
  for var ListBox in [ lstCurrent, lstWorking ] do
  begin
    ListBox.Perform( WM_HSCROLL, SB_LEFT, 0 );
    ListBox.ScrollWidth := Widest + 2 * TextIndent;
  end;
end;

procedure TFormLibraryPathSorter.LoadWorkingPaths;
begin
  lstWorking.Items.Clear;

  if FOriginalPaths = '' then
    Exit;

  // Every path type starts in its stored order: the order decides which unit or DCU is found first, so
  // sorting is the user's explicit act ( A-Z ).  The working panel started sorted, and an Apply made only to
  // delete one path silently rewrote the whole value in alphabetical order.
  lstWorking.Items.Assign( lstCurrent.Items );

  // Refresh original panel to update missing path highlighting
  lstCurrent.Invalidate;

  if ( GetSelectedPathType = lptNamespacePrefixes ) then
    UpdateStatus( 'Namespace prefixes are shown in their stored order: their order decides unit resolution.' )
  else
    UpdateStatus( Format( '%d paths loaded, in their stored order ( A-Z sorts them )', [ lstWorking.Items.Count ] ) );
end;

procedure TFormLibraryPathSorter.LoadBackupHistory;
var
  Backups           : TArray<TPathBackup>;
  Backup            : TPathBackup;
  Item              : TListItem;
begin
  lvBackups.Items.Clear;

  // Read fresh: the Compactor, or the other IDE, may have added backups since.
  try
    Backups         := SorterPlugin.BackupManager.GetAllBackups;
  except
    on E: ELibraryPathBackupError do
    begin
      Backups       := nil;
      UpdateStatus( 'Backup history unavailable: ' + E.Message );
    end;
  end;
  FShownBackups     := NewestFirst( Backups );

  var Notice        := SorterPlugin.BackupManager.TakeNotice;
  if ( Notice <> '' ) then
    MessageDlg( Notice, mtWarning, [ mbOK ], 0 );

  for Backup in FShownBackups do
  begin
    Item := lvBackups.Items.Add;
    Item.Caption    := Backup.DisplayTime;
    Item.SubItems.Add( Backup.PathTypeName );
    Item.SubItems.Add( Backup.Platform );
    if Backup.Pinned then
      Item.SubItems.Add( Backup.Description + ' (kept)' )
    else
      Item.SubItems.Add( Backup.Description );
    // Restore and Delete act on FShownBackups[Item.Index], the record shown here.
  end;

  btnRestore.Enabled := False;
  btnDeleteBackup.Enabled := False;
end;

procedure TFormLibraryPathSorter.UpdateStatus( const AMessage: string );
begin
  lblStatus.Caption := AMessage;
end;

procedure TFormLibraryPathSorter.UpdateButtonStates;
begin
  // Working list buttons: from the selection, not the focused row, which a multi-select list always has
  var Rows          := WorkingRows;
  btnWorkingUp.Enabled := CanMoveSelectedRows( Rows, plmUp );
  btnWorkingDown.Enabled := CanMoveSelectedRows( Rows, plmDown );
  btnWorkingTop.Enabled := CanMoveSelectedRows( Rows, plmTop );
  btnWorkingBottom.Enabled := CanMoveSelectedRows( Rows, plmBottom );
  mnuDeleteEntry.Enabled := lstWorking.SelCount > 0;

  // Copy and sort buttons
  btnCopyToWorking.Enabled := lstCurrent.Items.Count > 0;
  btnSortAlpha.Enabled := lstWorking.Items.Count > 0;
  btnApply.Enabled  := lstWorking.Items.Count > 0;
end;

function TFormLibraryPathSorter.WorkingRows: TArray<TPathRow>;
begin
  SetLength( Result, lstWorking.Items.Count );
  for var I := 0 to High( Result ) do
  begin
    Result[ I ].Text := lstWorking.Items[ I ];
    Result[ I ].Selected := lstWorking.Selected[ I ];
  end;
end;

procedure TFormLibraryPathSorter.MoveSelection( AMove: TPathListMove );
begin
  var Rows          := WorkingRows;
  if not CanMoveSelectedRows( Rows, AMove ) then
    Exit;
  Rows              := MoveSelectedRows( Rows, AMove );

  var Focus         := -1;
  var Top           := lstWorking.TopIndex;
  lstWorking.Items.BeginUpdate;
  try
    for var I := 0 to High( Rows ) do
      if lstWorking.Items[ I ] <> Rows[ I ].Text then
        lstWorking.Items[ I ] := Rows[ I ].Text;
    // After the texts: replacing one clears its selection
    for var I := 0 to High( Rows ) do
    begin
      lstWorking.Selected[ I ] := Rows[ I ].Selected;
      // Keep the end that leads the move in view
      if Rows[ I ].Selected and ( ( Focus < 0 ) or ( AMove in [ plmDown, plmBottom ] ) ) then
        Focus       := I;
    end;
  finally
    lstWorking.Items.EndUpdate;
  end;
  lstWorking.TopIndex := Top;
  lstWorking.ItemIndex := Focus; // the focused row, which scrolls into view; the selection is as set above
  UpdateButtonStates;
end;

function TFormLibraryPathSorter.WorkingPanelChanged: Boolean;
begin
  Result            := GetPathsFromListBox( lstWorking ) <> GetPathsFromListBox( lstCurrent );
end;

function TFormLibraryPathSorter.ConfirmDiscard: Boolean;
begin
  Result            := not WorkingPanelChanged or ( MessageDlg( Format( 'The working panel''s arrangement of %s / %s has ' +
    'not been applied and will be lost.' + #13#10#13#10 + 'Continue without applying it?',
    [ FLoadedPlatform, FLoadedPathType.ToDisplayName ] ), mtConfirmation, [ mbYes, mbNo ], 0, mbNo ) = mrYes );
end;

function TFormLibraryPathSorter.GetPathsFromListBox( AListBox: TListBox ): string;
var
  I                 : Integer;
begin
  // Delphi's native format does NOT use quotes - just semicolon-separated paths
  Result            := '';
  for I := 0 to AListBox.Items.Count - 1 do
  begin
    if I = 0 then
      Result        := AListBox.Items[ I ]
    else
      Result        := Result + ';' + AListBox.Items[ I ];
  end;
end;

function TFormLibraryPathSorter.ApplyPaths( const APaths: string ): Boolean;
begin
  Result            := False;
  // The working list was built from the value read when this path set was loaded.
  // Anything that changed it since (the Compactor, an installer, the other IDE) would
  // be overwritten without trace, so refuse and show the value as it now stands.
  if ( SorterPlugin.PathHandler.ReadPaths( GetSelectedPathType, GetSelectedPlatform ) <> FOriginalPaths ) then
  begin
    MessageDlg( 'This library path has been changed outside the Path Sorter since it was loaded.' + #13#10#13#10 +
      'Nothing was written. The current value has been reloaded; arrange it again and press Apply.',
      mtWarning, [ mbOK ], 0 );
    LoadCurrentPaths;
    LoadBackupHistory;
    Exit;
  end;

  // Create backup if auto-backup is enabled
  if chkAutoBackup.Checked and ( FOriginalPaths <> '' ) then
  begin
    if not SorterPlugin.BackupManager.CreateBackup(
      GetSelectedPathType, GetSelectedPlatform, FOriginalPaths, 'Before apply' ) then
    begin
      if MessageDlg( 'Failed to create backup: ' + SorterPlugin.BackupManager.LastError + #13#10#13#10 +
        'Continue anyway?', mtWarning, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
        Exit;
    end;
  end;

  // Apply the paths. The registry write is the most destructive step; guard it so
  // a failure (permissions, locked hive) reports cleanly and resyncs the UI with
  // the actual registry contents instead of leaving stale, half-applied state.
  var Problem       := '';
  try
    // WritePaths reads the value back and raises when it is not what was written.
    SorterPlugin.PathHandler.WritePaths(
      GetSelectedPathType, GetSelectedPlatform, APaths );
  except
    on E: ELibraryPathError do
      Problem       := E.Message;
    on E: ERegistryException do
      Problem       := E.Message;
  end;
  if Problem <> '' then
  begin
    ShowMessage( 'Failed to write the library paths to the registry:'#13#10 + Problem );
    LoadCurrentPaths; // resync the Original panel with what is really stored
    UpdateStatus( 'Save failed - paths reloaded from registry' );
    Exit;
  end;

  // Reload
  LoadCurrentPaths;
  LoadBackupHistory;

  FChangesApplied   := True;
  UpdateStatus( 'Paths saved successfully' );
  Result            := True;
end;

procedure TFormLibraryPathSorter.PickerChanged;
begin
  if ( GetSelectedPathType = FLoadedPathType ) and ( GetSelectedPlatform = FLoadedPlatform ) then
    Exit; // the same one picked again: nothing to load
  if ConfirmDiscard then
    LoadCurrentPaths
  else
  begin
    cboPathType.ItemIndex := Ord( FLoadedPathType );
    cboPlatform.ItemIndex := cboPlatform.Items.IndexOf( FLoadedPlatform );
  end;
end;

procedure TFormLibraryPathSorter.cboPathTypeChange( Sender: TObject );
begin
  PickerChanged;
end;

procedure TFormLibraryPathSorter.cboPlatformChange( Sender: TObject );
begin
  PickerChanged;
end;

procedure TFormLibraryPathSorter.lstWorkingClick( Sender: TObject );
var
  SelectedPath      : string;
  I, J              : Integer;
begin

  UpdateButtonStates;

  // Clear previous selections in original panel
  lstCurrent.ClearSelection;

  // Highlight matching entries in original panel for all selected working items
  for I := 0 to lstWorking.Items.Count - 1 do
  begin
    if lstWorking.Selected[ I ] then
    begin
      SelectedPath  := lstWorking.Items[ I ];

      for J := 0 to lstCurrent.Items.Count - 1 do
      begin
        if SameText( lstCurrent.Items[ J ], SelectedPath ) then
          lstCurrent.Selected[ J ] := True;
      end;
    end;
  end;

end;

function TFormLibraryPathSorter.IsDuplicatePath( AListBox: TListBox; Index: Integer ): Boolean;
var
  I                 : Integer;
  CurrentPath       : string;
begin
  Result            := False;
  if ( Index < 0 ) or ( Index >= AListBox.Items.Count ) then
    Exit;

  CurrentPath       := DuplicateKey( AListBox.Items[ Index ] );

  // The Path Compactor's rule: the same folder after macros are expanded, case ignored
  for I := 0 to AListBox.Items.Count - 1 do
  begin
    if ( I <> Index ) and SameText( DuplicateKey( AListBox.Items[ I ] ), CurrentPath ) then
    begin
      Result        := True;
      Exit;
    end;
  end;
end;

procedure TFormLibraryPathSorter.lstWorkingDrawItem( Control: TWinControl;
  Index: Integer; Rect: TRect; State: TOwnerDrawState );
var
  ListBox           : TListBox;
  ItemText          : string;
  IsDuplicate, IsInvalid: Boolean;
begin
  ListBox           := Control as TListBox;

  // Safety checks
  if ( Index < 0 ) or ( Index >= ListBox.Items.Count ) then
    Exit;
  if not ListBox.HandleAllocated then
    Exit;

  try
    ItemText        := ListBox.Items[ Index ];
    IsDuplicate     := IsDuplicatePath( ListBox, Index );
    IsInvalid       := not IsPathValid( ItemText );

    // Set background
    if odSelected in State then
      ListBox.Canvas.Brush.Color := clHighlight
    else
      ListBox.Canvas.Brush.Color := clWindow;

    ListBox.Canvas.FillRect( Rect );

    // Set text colour (Invalid takes priority)
    if odSelected in State then
      ListBox.Canvas.Font.Color := clHighlightText
    else if IsInvalid then
      ListBox.Canvas.Font.Color := clBlue
    else if IsDuplicate then
      ListBox.Canvas.Font.Color := clRed
    else
      ListBox.Canvas.Font.Color := clWindowText;

    // Make duplicates or invalid paths bold
    if IsDuplicate or IsInvalid then
      ListBox.Canvas.Font.Style := [ fsBold ]
    else
      ListBox.Canvas.Font.Style := [ ];

    // Draw the text
    ListBox.Canvas.TextOut( Rect.Left + TextIndent, Rect.Top + 1, ItemText );

    // Draw focus rectangle if focused
    if odFocused in State then
      ListBox.Canvas.DrawFocusRect( Rect );
  except
    // Windows refused to draw, or the registry to answer: a message box here would come again with every repaint
    on E: EOutOfResources do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
    on E: EInvalidGraphicOperation do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
    on E: ERegistryException do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
    on E: EOSError do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
  end;
end;

function TFormLibraryPathSorter.IsPathInWorkingPanel( const APath: string ): Boolean;
var
  I                 : Integer;
  TrimmedPath       : string;
begin
  Result            := False;
  TrimmedPath       := Trim( APath );

  for I := 0 to lstWorking.Items.Count - 1 do
  begin
    // Compare trimmed versions to handle any whitespace differences
    if SameText( Trim( lstWorking.Items[ I ] ), TrimmedPath ) then
    begin
      Result        := True;
      Exit;
    end;
  end;
end;

function TFormLibraryPathSorter.DuplicateKey( const APath: string ): string;
begin
  if not FDuplicateKeys.TryGetValue( APath, Result ) then
  begin
    Result          := PathIdentity( APath, ExpandPathMacros( Trim( APath ) ) );
    FDuplicateKeys.Add( APath, Result );
  end;
end;

function TFormLibraryPathSorter.MacroTable: TStrings;
begin
  if FMacroTable.Count = 0 then
  begin
    // $(PLATFORM) is the loaded platform, not the active project's - this dialog is examining one
    // platform's registry key, which is not necessarily the one the current project targets.
    BuildMacroTable( FMacroTable,
      SorterPlugin.PathHandler.BaseRegistryKey, FLoadedPlatform );
    BuildDivergentNames( FDivergentNames, SorterPlugin.PathHandler.BaseRegistryKey );
  end;
  Result            := FMacroTable;
end;

function TFormLibraryPathSorter.ExpandPathMacros( const APath: string ): string;
begin
  // Not IDEUtils.ExpandDirMacros: it knows nothing of the IDE's own Environment
  // Variables keys, which MacroTable holds.  ExpandLibraryMacros leaves an
  // unresolvable macro intact, which is what makes the "cannot verify, treat as
  // valid" branch below reachable.
  Result            := ExpandLibraryMacros( APath, MacroTable );
  // This IDE's value says nothing about the other's: such an entry stays as written, as in the Path Compactor
  if UsesAnyMacro( APath, FDivergentNames ) then
    Result          := APath;
end;

function TFormLibraryPathSorter.IsPathValid( const APath: string ): Boolean;
var
  TrimmedPath, LowerPath, ExpandedPath: string;
begin
  TrimmedPath       := Trim( APath );

  // Empty paths are invalid
  if TrimmedPath = '' then
  begin
    Result          := False;
    Exit;
  end;

  // Check cache (case-insensitive key)
  LowerPath         := AnsiLowerCase( TrimmedPath );
  if FPathValidityCache.TryGetValue( LowerPath, Result ) then
    Exit;

  // What the disc cannot tell is not marked: a macro left in the entry, a relative one, a namespace prefix, an output
  // folder the first build makes.  The Path Compactor has the same rule, and reports a dead macro on its own.
  ExpandedPath      := NormalisePath( ExpandPathMacros( TrimmedPath ) );
  Result            := not IsCheckableFolder( FLoadedPathType, ExpandedPath ) or ( FFolders.State( ExpandedPath ) = fsExists );

  // Cache the result
  FPathValidityCache.Add( LowerPath, Result );
end;

procedure TFormLibraryPathSorter.InvalidatePathCache;
begin
  FPathValidityCache.Clear;
  FFolders.Clear;
  FDuplicateKeys.Clear;
  // The macro table is rebuilt with the cache: a variable may have been added
  // or changed in the IDE since it was last read.
  FMacroTable.Clear;
  FDivergentNames.Clear;
end;

procedure TFormLibraryPathSorter.UpdatePanelLabels;
var
  Difference        : Integer;
begin
  lblCurrent.Caption := Format( '  Original Paths (Pink = not in Working, Blue = invalid): %d',
    [ lstCurrent.Items.Count ] );
  lblWorking.Caption := Format( '  Working Panel (Red = duplicate, Blue = invalid): %d',
    [ lstWorking.Items.Count ] );

  // Update deleted count label and compare with actual difference
  Difference        := lstCurrent.Items.Count - lstWorking.Items.Count;

  if ( FDeletedCount > 0 ) or ( Difference > 0 ) then
  begin
    if FDeletedCount = Difference then
      // Counts match - normal display
      lblDeleted.Caption := Format( 'Deleted: %d', [ FDeletedCount ] )
    else
      // Mismatch - flag it! Paths were lost/added unexpectedly
      lblDeleted.Caption := Format( 'Deleted: %d (Expected: %d) WARNING!', [ FDeletedCount, Difference ] );
  end
  else
    lblDeleted.Caption := '';
end;

procedure TFormLibraryPathSorter.lstCurrentDrawItem( Control: TWinControl;
  Index: Integer; Rect: TRect; State: TOwnerDrawState );
var
  ListBox           : TListBox;
  ItemText          : string;
  IsMissing, IsInvalid: Boolean;
begin
  ListBox           := Control as TListBox;

  // Safety checks
  if ( Index < 0 ) or ( Index >= ListBox.Items.Count ) then
    Exit;
  if not ListBox.HandleAllocated then
    Exit;

  try
    ItemText        := ListBox.Items[ Index ];
    IsMissing       := not IsPathInWorkingPanel( ItemText );
    IsInvalid       := not IsPathValid( ItemText );

    // Set background (pink preserved for missing regardless of validity)
    if odSelected in State then
      ListBox.Canvas.Brush.Color := clHighlight
    else if IsMissing then
      ListBox.Canvas.Brush.Color := $CCCCFF // Light red/pink background for missing
    else
      ListBox.Canvas.Brush.Color := clWindow;

    ListBox.Canvas.FillRect( Rect );

    // Set text colour (Invalid takes priority)
    if odSelected in State then
      ListBox.Canvas.Font.Color := clHighlightText
    else if IsInvalid then
      ListBox.Canvas.Font.Color := clBlue
    else if IsMissing then
      ListBox.Canvas.Font.Color := clMaroon
    else
      ListBox.Canvas.Font.Color := clWindowText;

    // Make missing or invalid items bold
    if IsMissing or IsInvalid then
      ListBox.Canvas.Font.Style := [ fsBold ]
    else
      ListBox.Canvas.Font.Style := [ ];

    // Draw the text
    ListBox.Canvas.TextOut( Rect.Left + TextIndent, Rect.Top + 1, ItemText );

    // Draw focus rectangle if focused
    if odFocused in State then
      ListBox.Canvas.DrawFocusRect( Rect );
  except
    // Windows refused to draw, or the registry to answer: a message box here would come again with every repaint
    on E: EOutOfResources do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
    on E: EInvalidGraphicOperation do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
    on E: ERegistryException do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
    on E: EOSError do
      OutputDebugString( PChar( 'DDevExtensions LibraryPathSorter draw: ' + E.Message ) );
  end;
end;

procedure TFormLibraryPathSorter.lstWorkingMouseDown( Sender: TObject;
  Button: TMouseButton; Shift: TShiftState; X, Y: Integer );
var
  Idx               : Integer;
begin

  if Button = mbRight then
  begin
    // The menu acts on the selection: a row outside it becomes the selection, one inside it leaves the others selected
    Idx             := lstWorking.ItemAtPos( Point( X, Y ), True );
    if ( Idx >= 0 ) and not lstWorking.Selected[ Idx ] then
    begin
      lstWorking.ClearSelection;
      lstWorking.ItemIndex := Idx;
      lstWorking.Selected[ Idx ] := True;
      lstWorkingClick( Sender );
    end;
  end;

  if Button = mbLeft then
  begin
    // Only start drag on plain left click; Ctrl/Shift are for multi-select
    if not ( ( ssCtrl in Shift ) or ( ssShift in Shift ) ) then
    begin
      Idx           := lstWorking.ItemAtPos( Point( X, Y ), True );
      if Idx >= 0 then
      begin
        FDragIndex  := Idx;
        lstWorking.BeginDrag( False, 5 ); // Start drag after 5 pixel movement
      end;
    end;
  end;

end;

procedure TFormLibraryPathSorter.lstWorkingDragOver( Sender, Source: TObject;
  X, Y: Integer; State: TDragState; var Accept: Boolean );
begin
  Accept            := ( Source = lstWorking ) and ( FDragIndex >= 0 );
end;

procedure TFormLibraryPathSorter.lstWorkingDragDrop( Sender, Source: TObject;
  X, Y: Integer );
var
  DropIdx           : Integer;
  Item              : string;
begin
  if Source <> lstWorking then
    Exit;

  DropIdx           := lstWorking.ItemAtPos( Point( X, Y ), False );

  // Below the last row ItemAtPos( ..., False ) already gives Count; -1 means outside the client area, which is
  // taken as the end too ( Count - 1 there landed the item second-to-last after the Dec below )
  if DropIdx < 0 then
    DropIdx         := lstWorking.Items.Count;

  // Don't do anything if dropping on same position
  if DropIdx = FDragIndex then
    Exit;

  // Move the item
  Item              := lstWorking.Items[ FDragIndex ];
  lstWorking.Items.Delete( FDragIndex );

  // Adjust index if we deleted before the drop position
  if FDragIndex < DropIdx then
    Dec( DropIdx );

  lstWorking.Items.Insert( DropIdx, Item );
  lstWorking.ItemIndex := DropIdx;
  lstWorking.Selected[ DropIdx ] := True; // the row focused is not the row selected in a multi-select list

  FDragIndex        := -1;
  lstCurrent.Invalidate; // Refresh to update missing path highlighting
  UpdateButtonStates;
end;

procedure TFormLibraryPathSorter.btnWorkingUpClick( Sender: TObject );
begin
  MoveSelection( plmUp );
end;

procedure TFormLibraryPathSorter.btnWorkingDownClick( Sender: TObject );
begin
  MoveSelection( plmDown );
end;

procedure TFormLibraryPathSorter.btnWorkingTopClick( Sender: TObject );
begin
  MoveSelection( plmTop );
end;

procedure TFormLibraryPathSorter.btnWorkingBottomClick( Sender: TObject );
begin
  MoveSelection( plmBottom );
end;

procedure TFormLibraryPathSorter.btnCopyToWorkingClick( Sender: TObject );
begin
  lstWorking.Items.Assign( lstCurrent.Items );
  FDeletedCount     := 0; // Reset deleted count
  lstCurrent.Invalidate; // Refresh to update missing path highlighting
  UpdatePanelLabels;
  UpdateButtonStates;
  UpdateStatus( 'Copied original order to working panel' );
end;

procedure TFormLibraryPathSorter.btnSortAlphaClick( Sender: TObject );
begin
  if lstWorking.Items.Count = 0 then
    Exit;

  // Sorted aside: SortedPaths raises rather than give back a list that lacks a path, and the panel then stays as it is
  var Sorted        := SortedPaths( lstWorking.Items.ToStringArray );
  lstWorking.Items.BeginUpdate;
  try
    lstWorking.Items.Clear;
    lstWorking.Items.AddStrings( Sorted );
  finally
    lstWorking.Items.EndUpdate;
  end;

  lstCurrent.Invalidate; // Refresh to update missing path highlighting
  UpdatePanelLabels;
  UpdateButtonStates;
  UpdateStatus( 'Working panel sorted alphabetically' );
end;

procedure TFormLibraryPathSorter.btnCloseClick( Sender: TObject );
begin
  Close;
end;

procedure TFormLibraryPathSorter.mnuDeleteEntryClick( Sender: TObject );
var
  I, DeleteCount    : Integer;
  Msg               : string;
begin

  if lstWorking.SelCount = 0 then
    Exit;

  if lstWorking.SelCount = 1 then
    Msg             := 'Delete this path from working panel?' + #13#10
  else
    Msg             := Format( 'Delete %d selected paths from working panel?', [ lstWorking.SelCount ] ) + #13#10;
  var Named         := 0;
  for var Row in WorkingRows do
    if Row.Selected then
    begin
      Inc( Named );
      if Named <= MaxPathsNamed then
        Msg         := Msg + #13#10 + Row.Text;
    end;
  if Named > MaxPathsNamed then
    Msg             := Msg + #13#10 + Format( '... and %d more', [ Named - MaxPathsNamed ] );

  if MessageDlg( Msg, mtConfirmation, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
    Exit;

  DeleteCount       := 0;
  for I := lstWorking.Items.Count - 1 downto 0 do
  begin
    if lstWorking.Selected[ I ] then
    begin
      lstWorking.Items.Delete( I );
      Inc( DeleteCount );
    end;
  end;

  Inc( FDeletedCount, DeleteCount );
  lstCurrent.Invalidate; // Refresh to update missing path highlighting
  lstWorking.Invalidate; // The entry left of two duplicates is one no more
  UpdatePanelLabels;
  UpdateButtonStates;

  if DeleteCount = 1 then
    UpdateStatus( '1 entry deleted from working panel' )
  else
    UpdateStatus( Format( '%d entries deleted from working panel', [ DeleteCount ] ) );

end;

procedure TFormLibraryPathSorter.mnuShowMissingClick( Sender: TObject );
var
  I, J              : Integer;
  MissingPaths      : TStringList;
  OrigPath, WorkPath: string;
  Msg               : string;
begin
  MissingPaths      := TStringList.Create;
  try
    for I := 0 to lstCurrent.Items.Count - 1 do
    begin
      if not IsPathInWorkingPanel( lstCurrent.Items[ I ] ) then
        MissingPaths.Add( lstCurrent.Items[ I ] );
    end;

    if MissingPaths.Count = 0 then
      ShowMessage( 'No paths are missing from the working panel.' )
    else
    begin
      Msg           := Format( '%d path(s) missing from working panel:'#13#10#13#10, [ MissingPaths.Count ] );
      for I := 0 to MissingPaths.Count - 1 do
      begin
        OrigPath    := MissingPaths[ I ];
        Msg         := Msg + OrigPath + #13#10;

        // Try to find a close match to explain why it doesn't match
        for J := 0 to lstWorking.Items.Count - 1 do
        begin
          WorkPath  := lstWorking.Items[ J ];
          // Check if paths differ only by whitespace
          if SameText( Trim( OrigPath ), Trim( WorkPath ) ) and
            not SameText( OrigPath, WorkPath ) then
          begin
            Msg     := Msg + '  ^ Has whitespace difference with: ' + WorkPath + #13#10;
            Break;
          end;
          // Check if paths differ only in length (possible truncation)
          if ( Length( OrigPath ) > 5 ) and ( Length( WorkPath ) > 5 ) and
            ( Copy( OrigPath, 1, Length( WorkPath ) ) = WorkPath ) then
          begin
            Msg     := Msg + '  ^ Partial match (truncated?): ' + WorkPath + #13#10;
            Break;
          end;
        end;

        if ( I = MaxPathsNamed - 1 ) and ( MissingPaths.Count > MaxPathsNamed ) then
        begin
          Msg       := Msg + Format( '... and %d more', [ MissingPaths.Count - MaxPathsNamed ] );
          Break;
        end;
      end;

      ShowMessage( Msg );
    end;
  finally
    MissingPaths.Free;
  end;
end;

procedure TFormLibraryPathSorter.mnuShowDiagnosticClick( Sender: TObject );
var
  RawPaths          : string;
  ParsedList        : TStringList;
  I, MissingCount   : Integer;
  Msg               : string;
begin
  // Read raw registry value
  RawPaths          := SorterPlugin.PathHandler.ReadPaths(
    GetSelectedPathType, GetSelectedPlatform );

  // Count missing paths
  MissingCount      := 0;
  for I := 0 to lstCurrent.Items.Count - 1 do
    if not IsPathInWorkingPanel( lstCurrent.Items[ I ] ) then
      Inc( MissingCount );

  // Parse paths
  ParsedList        := TStringList.Create;
  try
    SplitPaths( ParsedList, RawPaths, False );
    RemoveBlankEntries( ParsedList );

    Msg             := 'DIAGNOSTIC INFO' + #13#10 +
      '===============' + #13#10#13#10 +
      Format( 'Raw registry string length: %d chars', [ Length( RawPaths ) ] ) + #13#10 +
      Format( 'Paths in the registry now: %d', [ ParsedList.Count ] ) + #13#10 +
      Format( 'Original panel count: %d', [ lstCurrent.Items.Count ] ) + #13#10 +
      Format( 'Working panel count: %d', [ lstWorking.Items.Count ] ) + #13#10 +
      Format( 'Paths in Original not in Working: %d', [ MissingCount ] ) + #13#10#13#10;

    if ParsedList.Count <> lstCurrent.Items.Count then
      Msg           := Msg + 'WARNING: The registry has changed since the paths were loaded!' + #13#10;

    if lstWorking.Items.Count < lstCurrent.Items.Count then
      Msg           := Msg + Format( 'WARNING: Working panel has %d fewer paths!',
        [ lstCurrent.Items.Count - lstWorking.Items.Count ] ) + #13#10;

    if MissingCount > 0 then
      Msg           := Msg + Format( 'WARNING: %d paths in Original are not matched in Working!', [ MissingCount ] ) + #13#10 +
        '(Use "Show Missing Paths" for details)' + #13#10;

    // Show first few and last few chars of raw string
    Msg             := Msg + #13#10 + 'Raw string preview:' + #13#10;
    if Length( RawPaths ) > 200 then
      Msg           := Msg + Copy( RawPaths, 1, 100 ) + #13#10 + '...' + #13#10 +
        Copy( RawPaths, Length( RawPaths ) - 99, 100 )
    else
      Msg           := Msg + RawPaths;

    ShowMessage( Msg );
  finally
    ParsedList.Free;
  end;
end;

procedure TFormLibraryPathSorter.btnBackupClick( Sender: TObject );
var
  Description       : string;
begin
  var Handler       := SorterPlugin.PathHandler;
  if Handler.ReadPaths( FLoadedPathType, FLoadedPlatform ) = '' then
  begin
    ShowMessage( 'No paths to backup.' );
    Exit;
  end;

  // InputQuery returns False on Cancel (InputBox cannot distinguish Cancel from
  // an unedited default), so a cancelled dialog no longer creates a backup.
  Description       := 'Manual backup';
  if not InputQuery( 'Backup Description', 'Enter a description for this backup:', Description ) then
    Exit;

  // Read now, not when the window loaded it: the Compactor, an installer or the other IDE can have changed it since, and
  // restoring a backup of the older value would lose that change
  var Current       := Handler.ReadPaths( FLoadedPathType, FLoadedPlatform );
  // Pinned: only the automatic backups make room for newer ones, the user's own stay until deleted
  if not SorterPlugin.BackupManager.CreateBackup( FLoadedPathType, FLoadedPlatform, Current, Description, True ) then
  begin
    ShowMessage( 'Failed to create backup: ' + SorterPlugin.BackupManager.LastError );
    Exit;
  end;

  if Current <> FOriginalPaths then
  begin
    var Notice      := 'This library path has been changed outside the Path Sorter since it was loaded.' + #13#10#13#10 +
      'The backup holds the paths as they are stored now, not the ones shown here.  ';
    if WorkingPanelChanged then
      Notice        := Notice + 'Your arrangement has been left as it is, but Apply will not write it: it was made from the older paths.'
    else
    begin
      Notice        := Notice + 'The window now shows them.';
      LoadCurrentPaths;
    end;
    MessageDlg( Notice, mtWarning, [ mbOK ], 0 );
  end;
  LoadBackupHistory;
  UpdateStatus( 'Backup created successfully' );
end;

procedure TFormLibraryPathSorter.btnApplyClick( Sender: TObject );
var
  NewPaths          : string;
  OriginalCount, WorkingCount, Difference: Integer;
  WarningMsg, BackupNote: string;
begin
  if lstWorking.Items.Count = 0 then
  begin
    ShowMessage( 'No paths to apply.' );
    Exit;
  end;

  NewPaths          := GetPathsFromListBox( lstWorking );

  if NewPaths = FOriginalPaths then
  begin
    ShowMessage( 'No changes detected.' );
    Exit;
  end;

  // Safety check: verify path counts
  OriginalCount     := lstCurrent.Items.Count;
  WorkingCount      := lstWorking.Items.Count;
  Difference        := OriginalCount - WorkingCount;

  if chkAutoBackup.Checked then
    BackupNote      := 'A backup will be created first.'
  else
    BackupNote      := 'WARNING: Auto-backup is off, so NO BACKUP will be made.';

  var Question      := Format( 'Write the working panel to the registry as the %s of %s?', [ FLoadedPathType.ToDisplayName,
    FLoadedPlatform ] ) + #13#10 + #13#10;
  WarningMsg        := Question +
    'WARNING: Path order affects unit resolution.' + #13#10 +
    'The first matching unit found wins.' + #13#10 + #13#10 + BackupNote;

  // Add extra warning if paths are being lost
  if Difference > 0 then
  begin
    if Difference <> FDeletedCount then
    begin
      // Paths disappeared without being explicitly deleted - this is dangerous!
      if MessageDlg(
        Format( 'CRITICAL WARNING!' + #13#10 + #13#10 +
          'The working panel has %d fewer paths than the original.' + #13#10 +
          'Only %d paths were explicitly deleted.' + #13#10 +
          '%d paths may have been LOST!' + #13#10 + #13#10 +
          'It is STRONGLY recommended to click the ">>" button ' +
          'to copy all original paths back before applying.' + #13#10 + #13#10 +
          'Do you REALLY want to continue anyway?',
          [ Difference, FDeletedCount, Difference - FDeletedCount ] ),
        mtError, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
        Exit;
    end
    else
    begin
      // User explicitly deleted these paths
      WarningMsg    := Question + Format( 'You have deleted %d path(s).' + #13#10 +
        'Original: %d paths, Working: %d paths' + #13#10 + #13#10 +
        'WARNING: Path order affects unit resolution.' + #13#10 +
        'The first matching unit found wins.' + #13#10 + #13#10,
        [ Difference, OriginalCount, WorkingCount ] ) + BackupNote;
    end;
  end;

  // One confirmation: an OK-only "About to write ... Click OK to proceed" box followed it, with no way to cancel
  // Enter answers No when paths go, or when no backup is made of the value replaced
  var DefaultAnswer := mbYes;
  if ( Difference > 0 ) or not chkAutoBackup.Checked then
    DefaultAnswer   := mbNo;
  if MessageDlg( WarningMsg, mtConfirmation, [ mbYes, mbNo ], 0, DefaultAnswer ) <> mrYes then
    Exit;

  if ApplyPaths( NewPaths ) then
    ShowMessage( 'Library paths have been updated.' + #13#10#13#10 + RestartAdvice );
end;

/// <summary>Lists the variables that backups use and nothing defines now.</summary>
/// <param name="ABackups">The backups.</param>
/// <returns>The variables as <c>$(NAME)</c>, separated by commas; empty when there are none.</returns>
function UndefinedMacrosIn( const ABackups: TArray<TPathBackup> ): string;
begin
  var Found         := TStringList.Create;
  var Entries       := TStringList.Create;
  var Variables     : TIdeVariables := nil;
  try
    var Platform    := '';
    for var Backup in ABackups do
    begin
      if Backup.PathType = lptNamespacePrefixes then
        Continue;
      if ( Variables = nil ) or ( Backup.Platform <> Platform ) then
      begin
        FreeAndNil( Variables );
        Variables   := TIdeVariables.Create( SorterPlugin.PathHandler.BaseRegistryKey, Backup.Platform );
        Platform    := Backup.Platform;
      end;
      SplitPathValue( Entries, Backup.Paths );
      for var Entry in Entries do
        for var Name in UndefinedMacroNames( Entry, Variables.Macros, Variables.Defined ) do
          if Found.IndexOf( '$(' + Name + ')' ) < 0 then
            Found.Add( '$(' + Name + ')' );
    end;
    Result          := string.Join( ', ', Found.ToStringArray );
  finally
    Variables.Free;
    Entries.Free;
    Found.Free;
  end;
end;

function TFormLibraryPathSorter.ChooseBackupsToRestore( const AChosen: TPathBackup ): TArray<TPathBackup>;
begin
  Result            := BackupsOfCompaction( FShownBackups, AChosen );
  if Length( Result ) > 1 then
    case MessageDlg( Format( 'This backup is one of %d made before the same compaction ( "%s" ).' + #13#10#13#10 +
      'Restore all of them, so the compaction is undone?' + #13#10 +
      'Yes restores all %d.  No restores only the selected one, %s / %s.',
      [ Length( Result ), AChosen.Description, Length( Result ), AChosen.Platform, AChosen.PathType.ToDisplayName ] ),
      mtConfirmation, [ mbYes, mbNo, mbCancel ], 0 ) of
      mrYes:
        ;
      mrNo:
        Result      := [ AChosen ];
    else
      Result        := nil;
    end;
end;

function TFormLibraryPathSorter.RestoreBackups( const ABackups: TArray<TPathBackup> ): Boolean;
begin
  Result            := False;
  var Handler       := SorterPlugin.PathHandler;

  // Restoring the wrong entry must itself be undoable: keep the values being replaced.  They are read now, so a change
  // made since the window loaded them is kept as well, and is no reason to refuse: replacing what is there, whatever put
  // it there, is what a restore is for.
  var Replaced      : TArray<TPathBackup> := nil;
  for var Backup in ABackups do
  begin
    var Current     := Handler.ReadPaths( Backup.PathType, Backup.Platform );
    if ( Current <> '' ) and ( Current <> Backup.Paths ) then
      Replaced      := Replaced + [ TPathBackup.Snapshot( Backup.PathType, Backup.Platform, Current ) ];
  end;
  if not SorterPlugin.BackupManager.CreateBackups( Replaced, 'Before restore', False ) then
  begin
    MessageDlg( 'The current value could not be backed up, so nothing was restored:' + #13#10#13#10 +
      SorterPlugin.BackupManager.LastError, mtError, [ mbOK ], 0 );
    Exit;
  end;

  try
    Handler.WriteAll( ABackups );
    Result          := True;
  except
    on E: ELibraryPathError do
    begin
      var Advice    := '';
      if Length( ABackups ) > 1 then
        Advice      := #13#10#13#10 + 'To restore the others, restore them one at a time: answer No when asked about the whole ' +
          'compaction.';
      MessageDlg( 'Failed to restore the backup:' + #13#10#13#10 + E.Message + Advice, mtError, [ mbOK ], 0 );
    end;
  end;
end;

procedure TFormLibraryPathSorter.btnRestoreClick( Sender: TObject );
begin
  if lvBackups.Selected = nil then
  begin
    ShowMessage( 'Please select a backup to restore.' );
    Exit;
  end;

  var BackupIndex   := lvBackups.Selected.Index;
  if ( BackupIndex < 0 ) or ( BackupIndex >= Length( FShownBackups ) ) then
  begin
    ShowMessage( 'Invalid backup selection.' );
    Exit;
  end;

  var Backup        := FShownBackups[ BackupIndex ];
  if not Backup.HasKnownPathType then
  begin
    MessageDlg( Format( 'This backup is of "%s", a path type this version does not know, so it cannot be restored here.',
      [ Backup.PathTypeName ] ), mtWarning, [ mbOK ], 0 );
    Exit;
  end;

  var ToRestore     := ChooseBackupsToRestore( Backup );
  if ToRestore = nil then
    Exit;

  // A variable the Path Compactor created can have been removed since the backup was taken
  var Notes         := '';
  var Undefined     := UndefinedMacrosIn( ToRestore );
  if Undefined <> '' then
    Notes           := #13#10#13#10 + 'WARNING: it uses variables that are no longer defined, so those entries will not be ' +
      'found: ' + Undefined;
  var DefaultAnswer := mbYes;
  if WorkingPanelChanged then
  begin
    Notes           := Notes + #13#10#13#10 + 'The working panel''s arrangement has not been applied and will be lost.';
    DefaultAnswer   := mbNo;
  end;

  var What          := Format( 'Path Type: %s' + #13#10 + 'Platform: %s', [ Backup.PathType.ToDisplayName, Backup.Platform ] );
  if Length( ToRestore ) > 1 then
    What            := Format( 'All %d values of that compaction', [ Length( ToRestore ) ] );
  if MessageDlg( Format( 'Restore backup from %s?' + #13#10 + '%s' + #13#10 + 'Description: %s' + #13#10#13#10 +
    'Each value it replaces is backed up first.', [ Backup.DisplayTime, What, Backup.Description ] ) + Notes,
    mtConfirmation, [ mbYes, mbNo ], 0, DefaultAnswer ) <> mrYes then
    Exit;

  var Restored      := RestoreBackups( ToRestore );
  if Restored then
  begin
    FChangesApplied := True;
    // Show the value restored, also when the platform boxes hide its platform: the write proved it is installed here
    cboPathType.ItemIndex := Ord( Backup.PathType );
    if cboPlatform.Items.IndexOf( Backup.Platform ) < 0 then
      cboPlatform.Items.Add( Backup.Platform );
    cboPlatform.ItemIndex := cboPlatform.Items.IndexOf( Backup.Platform );
  end;
  LoadCurrentPaths;
  LoadBackupHistory;
  if Restored then
  begin
    UpdateStatus( 'Backup restored successfully' );
    ShowMessage( 'Library paths have been restored from backup.' + #13#10#13#10 + RestartAdvice );
  end;
end;

procedure TFormLibraryPathSorter.btnDeleteBackupClick( Sender: TObject );
var
  Backup            : TPathBackup;
  BackupIndex       : Integer;
begin
  if lvBackups.Selected = nil then
  begin
    ShowMessage( 'Please select a backup to delete.' );
    Exit;
  end;

  BackupIndex       := lvBackups.Selected.Index;
  if ( BackupIndex < 0 ) or ( BackupIndex >= Length( FShownBackups ) ) then
  begin
    ShowMessage( 'Invalid backup selection.' );
    Exit;
  end;

  Backup            := FShownBackups[ BackupIndex ];

  if MessageDlg(
    Format( 'Delete backup from %s?', [ Backup.DisplayTime ] ),
    mtConfirmation, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
    Exit;

  if SorterPlugin.BackupManager.DeleteBackup( Backup.Id ) then
    UpdateStatus( 'Backup deleted' )
  else
    MessageDlg( 'Failed to delete the backup: ' + SorterPlugin.BackupManager.LastError, mtError,
      [ mbOK ], 0 );
  LoadBackupHistory;
end;

procedure TFormLibraryPathSorter.lvBackupsSelectItem( Sender: TObject;
  Item: TListItem; Selected: Boolean );
begin
  btnRestore.Enabled := ( lvBackups.Selected <> nil );
  btnDeleteBackup.Enabled := ( lvBackups.Selected <> nil );
end;

function TFormLibraryPathSorter.CategorizePlatform( const APlatform: string ): string;
var
  UpperPlatform     : string;
begin

  UpperPlatform     := AnsiUpperCase( APlatform );

  // ARM check first — catches WinArm64C, OSXARM64, etc.
  if Pos( 'ARM', UpperPlatform ) > 0 then
    Result          := 'ARM'
  else if Copy( UpperPlatform, 1, 3 ) = 'WIN' then
    Result          := 'Windows'
  else if Copy( UpperPlatform, 1, 7 ) = 'ANDROID' then
    Result          := 'Android'
  else if Copy( UpperPlatform, 1, 3 ) = 'IOS' then
    Result          := 'iOS'
  else if Copy( UpperPlatform, 1, 3 ) = 'OSX' then
    Result          := 'macOS'
  else if Copy( UpperPlatform, 1, 5 ) = 'LINUX' then
    Result          := 'Linux'
  else
    Result          := 'Other';

end;

procedure TFormLibraryPathSorter.BuildPlatformCategories;
var
  I                 : Integer;
  Category          : string;
  CatList           : TStringList;
begin

  // Clear existing categories
  for CatList in FPlatformCategories.Values do
    CatList.Free;
  FPlatformCategories.Clear;

  // Categorise each installed platform
  for I := 0 to FAllPlatforms.Count - 1 do
  begin
    Category        := CategorizePlatform( FAllPlatforms[ I ] );

    if not FPlatformCategories.TryGetValue( Category, CatList ) then
    begin
      CatList       := TStringList.Create;
      FPlatformCategories.Add( Category, CatList );
    end;

    CatList.Add( FAllPlatforms[ I ] );
  end;

end;

procedure TFormLibraryPathSorter.CreatePlatformCheckboxes;
var
  Categories        : TStringList;
  Category          : string;
  ChkBox            : TCheckBox;
  XPos              : Integer;
  Reg               : TRegistry;
  ValueName         : string;
begin

  // Remove any existing dynamic checkboxes
  FreeAndNil( FChkAll );
  for ChkBox in FPlatformCheckboxes do
    ChkBox.Free;
  FPlatformCheckboxes.Clear;

  // Collect and sort category names, with Windows first
  Categories        := TStringList.Create;
  try
    for Category in FPlatformCategories.Keys do
    begin
      if Category <> 'Windows' then
        Categories.Add( Category );
    end;
    Categories.Sort;
    if FPlatformCategories.ContainsKey( 'Windows' ) then
      Categories.Insert( 0, 'Windows' );

    // Load saved filter states from registry
    Reg             := TRegistry.Create;
    try
      Reg.RootKey   := HKEY_CURRENT_USER;
      Reg.OpenKeyReadOnly( 'Software\DDevExtensions\LibraryPathSorter' );

      // Create the "All" checkbox first
      FChkAll       := TCheckBox.Create( Self );
      FChkAll.Parent := pnlPlatformFilter;
      FChkAll.Left  := 4;
      FChkAll.Top   := 3;
      FChkAll.Width := 50;
      FChkAll.Height := 17;
      FChkAll.Caption := 'All';
      FChkAll.Font.Style := [ fsBold ];

      // Load saved state; default to unchecked
      if ( Reg.CurrentKey <> 0 ) and Reg.ValueExists( 'PlatformFilter_All' ) then
        FChkAll.Checked := ( Reg.ReadInteger( 'PlatformFilter_All' ) <> 0 )
      else
        FChkAll.Checked := False;

      FChkAll.OnClick := AllCheckboxClick;

      // Create category checkboxes after "All"
      XPos          := 60;
      for Category in Categories do
      begin
        ChkBox := TCheckBox.Create( Self );
        ChkBox.Parent := pnlPlatformFilter;
        ChkBox.Left := XPos;
        ChkBox.Top  := 3;
        ChkBox.Width := 90;
        ChkBox.Height := 17;
        ChkBox.Caption := Category;

        // Load saved state; default to unchecked
        ValueName   := 'PlatformFilter_' + Category;
        if ( Reg.CurrentKey <> 0 ) and Reg.ValueExists( ValueName ) then
          ChkBox.Checked := ( Reg.ReadInteger( ValueName ) <> 0 )
        else
          ChkBox.Checked := False;

        ChkBox.OnClick := PlatformCheckboxClick;
        FPlatformCheckboxes.Add( ChkBox );
        XPos        := XPos + 100;
      end;

      // If "All" is checked, enable all category checkboxes visually
      UpdateCategoryCheckboxes;

      if Reg.CurrentKey <> 0 then
        Reg.CloseKey;
    finally
      Reg.Free;
    end;
  finally
    Categories.Free;
  end;

end;

procedure TFormLibraryPathSorter.AllCheckboxClick( Sender: TObject );
begin

  UpdateCategoryCheckboxes;
  FilterPlatformDropdown;

end;

procedure TFormLibraryPathSorter.PlatformCheckboxClick( Sender: TObject );
begin

  // Only a change that takes the loaded platform out of the list loads another one
  var Offered       := TStringList.Create;
  try
    ListOfferedPlatforms( Offered );
    if ( Offered.Count > 0 ) and ( Offered.IndexOf( FLoadedPlatform ) < 0 ) and not ConfirmDiscard then
    begin
      var ChkBox    := Sender as TCheckBox;
      ChkBox.OnClick := nil; // setting Checked raises it
      try
        ChkBox.Checked := not ChkBox.Checked;
      finally
        ChkBox.OnClick := PlatformCheckboxClick;
      end;
      Exit;
    end;
  finally
    Offered.Free;
  end;

  FilterPlatformDropdown;

end;

procedure TFormLibraryPathSorter.UpdateCategoryCheckboxes;
var
  ChkBox            : TCheckBox;
begin

  // When "All" is checked, check and disable all individual checkboxes
  // When "All" is unchecked, enable individual checkboxes for selective filtering
  if FChkAll.Checked then
  begin
    for ChkBox in FPlatformCheckboxes do
    begin
      ChkBox.Checked := True;
      ChkBox.Enabled := False;
    end;
  end
  else
  begin
    for ChkBox in FPlatformCheckboxes do
      ChkBox.Enabled := True;
  end;

end;

procedure TFormLibraryPathSorter.ListOfferedPlatforms( AList: TStrings );
begin

  var Checked       := TStringList.Create;
  try
    for var ChkBox in FPlatformCheckboxes do
      if ChkBox.Checked then
        Checked.Add( ChkBox.Caption );

    AList.Clear;
    // "All", or no category checked ( safety fallback ), shows every platform
    for var PlatformName in FAllPlatforms do
      if FChkAll.Checked or ( Checked.Count = 0 ) or ( Checked.IndexOf( CategorizePlatform( PlatformName ) ) >= 0 ) then
        AList.Add( PlatformName );
  finally
    Checked.Free;
  end;

end;

procedure TFormLibraryPathSorter.FilterPlatformDropdown;
begin

  // Remember current selection
  var PreviousSelection := GetSelectedPlatform;

  cboPlatform.Items.BeginUpdate;
  try
    ListOfferedPlatforms( cboPlatform.Items );
  finally
    cboPlatform.Items.EndUpdate;
  end;

  // Try to restore previous selection
  cboPlatform.ItemIndex := cboPlatform.Items.IndexOf( PreviousSelection );
  if ( cboPlatform.ItemIndex < 0 ) and ( cboPlatform.Items.Count > 0 ) then
    cboPlatform.ItemIndex := 0;

  // Load only when the platform has changed: reloading the same one threw the working arrangement away
  if GetSelectedPlatform <> FLoadedPlatform then
    LoadCurrentPaths;

end;

function TFormLibraryPathSorter.LeastMainHeight: Integer;
begin
  Result            := lblWorking.Height + btnSortAlpha.Top + btnSortAlpha.Height + btnWorkingTop.Top + btnApply.Height;
end;

function TFormLibraryPathSorter.LeastBackupsHeight: Integer;
begin
  Result            := 5 * lblBackups.Height;
end;

function TFormLibraryPathSorter.GreatestBackupsHeight: Integer;
begin
  Result            := Max( LeastBackupsHeight, ClientHeight - pnlTop.Height - LeastMainHeight - Splitter.Height -
    pnlBottom.Height );
end;

procedure TFormLibraryPathSorter.SetBackupsHeight( const AHeight: Integer );
begin
  var NewHeight     := EnsureRange( AHeight, LeastBackupsHeight, GreatestBackupsHeight );
  // The bottom edge stays: the VCL orders panels aligned to the bottom by it, and would put this one under the button bar
  pnlBackups.SetBounds( pnlBackups.Left, pnlBackups.Top + pnlBackups.Height - NewHeight, pnlBackups.Width, NewHeight );
end;

procedure TFormLibraryPathSorter.SplitterCanResize( Sender: TObject; var NewSize: Integer; var Accept: Boolean );
begin
  NewSize           := EnsureRange( NewSize, LeastBackupsHeight, GreatestBackupsHeight );
  FBackupsHeight    := NewSize;
end;

procedure TFormLibraryPathSorter.Resize;
begin
  inherited Resize;
  // A lower window takes the room from the backup list once the main panel has none to give, a higher one gives it back.
  // Zero until FormCreate: the form is resized while it loads too.
  if FBackupsHeight > 0 then
    SetBackupsHeight( FBackupsHeight );
end;

procedure TFormLibraryPathSorter.LoadFormSettings;
var
  Reg               : TRegistry;
begin

  Reg               := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_CURRENT_USER;

    if Reg.OpenKeyReadOnly( 'Software\DDevExtensions\LibraryPathSorter' ) then
    begin
      try
        if Reg.ValueExists( 'Left' ) then
          Left      := Reg.ReadInteger( 'Left' );
        if Reg.ValueExists( 'Top' ) then
          Top       := Reg.ReadInteger( 'Top' );
        if Reg.ValueExists( 'Width' ) then
          Width     := Reg.ReadInteger( 'Width' );
        if Reg.ValueExists( 'Height' ) then
          Height    := Reg.ReadInteger( 'Height' );
        if Reg.ValueExists( 'PanelWidth' ) then
          pnlCurrent.Width := Reg.ReadInteger( 'PanelWidth' );
        // Keep the form on the monitor it was on, or the nearest one left, and inside its work area
        var Area    := Screen.MonitorFromRect( BoundsRect ).WorkareaRect;
        Width       := Min( Width, Area.Width );
        Height      := Min( Height, Area.Height );
        Left        := EnsureRange( Left, Area.Left, Area.Right - Width );
        Top         := EnsureRange( Top, Area.Top, Area.Bottom - Height );
        // A width stored with a wider window would push the working panel, its buttons and the splitter out of this one
        pnlCurrent.Width := EnsureRange( pnlCurrent.Width, SplitterPanels.MinSize, Max( SplitterPanels.MinSize,
          ClientWidth - SplitterPanels.Width - SplitterPanels.MinSize ) );
        // After the window's height, which decides how much room there is
        if Reg.ValueExists( 'BackupsHeight' ) then
          FBackupsHeight := Reg.ReadInteger( 'BackupsHeight' );
        SetBackupsHeight( FBackupsHeight );

        // Set position to default if we loaded settings
        Position    := poDesigned;
      finally
        Reg.CloseKey;
      end;
    end;
  finally
    Reg.Free;
  end;

end;

procedure TFormLibraryPathSorter.SaveFormSettings;
var
  Reg               : TRegistry;
  ChkBox            : TCheckBox;
begin

  Reg               := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_CURRENT_USER;

    if Reg.OpenKey( 'Software\DDevExtensions\LibraryPathSorter', True ) then
    begin
      try
        Reg.WriteInteger( 'Left', Left );
        Reg.WriteInteger( 'Top', Top );
        Reg.WriteInteger( 'Width', Width );
        Reg.WriteInteger( 'Height', Height );
        Reg.WriteInteger( 'PanelWidth', pnlCurrent.Width );
        Reg.WriteInteger( 'BackupsHeight', FBackupsHeight );

        // Save platform filter checkbox states
        if FChkAll <> nil then
          Reg.WriteInteger( 'PlatformFilter_All', Ord( FChkAll.Checked ) );
        for ChkBox in FPlatformCheckboxes do
          Reg.WriteInteger( 'PlatformFilter_' + ChkBox.Caption, Ord( ChkBox.Checked ) );
      finally
        Reg.CloseKey;
      end;
    end;
  finally
    Reg.Free;
  end;

end;

end.

