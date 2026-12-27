{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmPathCompactor;

/// <summary>
/// Hosts the IDE Path Compactor dialog: analyses the selected platform ×
/// path-type registry values, proposes <c>$(NAME)</c> macro substitutions for
/// repeated directory prefixes, reports duplicate, missing and undefined-macro
/// entries, and applies the result behind a backup.
/// </summary>
/// <remarks>
/// Nothing is written until Apply, and Apply is refused while the IDE's own
/// Tools ▸ Options dialog is open — that page holds its own in-memory copy of
/// the library path and would write it straight back over anything applied
/// while it was showing.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes,
  System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  Vcl.CheckLst, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Grids,
  FrmBase, PathCompactorCore, LibraryPathSorter, Vcl.Buttons;

type
  /// <summary>
  /// Modeless dialog that analyses the IDE's per-platform library path values and
  /// proposes ways to shorten them: <c>$(NAME)</c> macro substitutions for repeated
  /// directory prefixes, and removal of duplicate, dead-macro and
  /// missing-directory entries.
  /// </summary>
  /// <remarks>
  /// Analysis is read-only and safe to run at any time; nothing is written until
  /// Apply. Every removal is re-verified immediately before it happens and listed
  /// for confirmation, and rollback uses the IDE Path Sorter's backup history.
  /// </remarks>
  TFormPathCompactor = class( TFormBase )
    /// <summary>Top strip hosting the scope pickers, hygiene options and Analyse.</summary>
    pnlScope: TPanel;
    /// <summary>Caption label for clbPlatforms.</summary>
    lblPlatforms: TLabel;
    /// <summary>Platform checklist defining the analysis scope (all ticked by default).</summary>
    clbPlatforms: TCheckListBox;
    /// <summary>Caption label for clbPathTypes.</summary>
    lblPathTypes: TLabel;
    /// <summary>Path-type checklist; Namespace Prefixes is deliberately absent.</summary>
    clbPathTypes: TCheckListBox;
    /// <summary>Group box holding the three cleanup options and the environment-variable option.</summary>
    gbHygiene: TGroupBox;
    /// <summary>Remove entries duplicated within a path set. Opt-in, unticked by default.</summary>
    chkRemoveDuplicates: TCheckBox;
    /// <summary>Remove entries whose directory is absent. Opt-in, unticked by default.</summary>
    chkRemoveMissing: TCheckBox;
    /// <summary>
    /// Remove entries whose macro resolves nowhere. Opt-in, unticked by default.
    /// Never removes a divergent macro, which still resolves in the other IDE bitness.
    /// </summary>
    chkRemoveUndefined: TCheckBox;
    /// <summary>Also define accepted variables in the Windows user environment. Off by default.</summary>
    chkWriteUserEnv: TCheckBox;
    /// <summary>Runs the (read-only) analysis over the selected scope.</summary>
    btnAnalyse: TBitBtn;
    /// <summary>Tab container for the four result views.</summary>
    pgcResults: TPageControl;
    /// <summary>Tab hosting the per-path-set length summary.</summary>
    tabSummary: TTabSheet;
    /// <summary>Stored and expanded lengths before/after, one row per platform and path type.</summary>
    sgSummary: TStringGrid;
    /// <summary>Tab hosting the proposed macro variables.</summary>
    tabVariables: TTabSheet;
    /// <summary>Proposed variables, each tickable; shows name, value, uses and characters saved.</summary>
    lvVariables: TListView;
    /// <summary>Tab hosting the before/after preview.</summary>
    tabPreview: TTabSheet;
    /// <summary>Strip holding the preview path-set selector.</summary>
    pnlPreviewTop: TPanel;
    /// <summary>Selects which platform/path-type pair the preview shows.</summary>
    cboPreviewSet: TComboBox;
    /// <summary>Caption label for cboPreviewSet.</summary>
    lblPreviewSet: TLabel;
    /// <summary>Splitter between the before and after preview panes.</summary>
    splPreview: TSplitter;
    /// <summary>The selected path set exactly as stored now, one entry per line.</summary>
    memBefore: TMemo;
    /// <summary>The same set as it would be written, with removals marked.</summary>
    memAfter: TMemo;
    /// <summary>Bottom strip hosting the status line, hint and buttons.</summary>
    pnlBottom: TPanel;
    /// <summary>Static hint pointing at the shared backup history for rollback.</summary>
    lblHint: TLabel;
    /// <summary>Writes the analysed changes, behind a backup and a confirmation.</summary>
    btnApply: TBitBtn;
    /// <summary>Closes the dialog without writing anything.</summary>
    btnClose: TBitBtn;
    /// <summary>Removes variables this tool created that no library path or IDE variable refers to any more.</summary>
    btnRemoveCreated: TBitBtn;
    /// <summary>Counts line: sets, characters saved, and each hygiene category.</summary>
    lblStatus: TLabel;
    /// <summary>Creates the registry handler and backup manager, and fills the scope lists.</summary>
    /// <param name="Sender">The form being created.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Frees the analysis, backup manager and path handler.</summary>
    /// <param name="Sender">The form being destroyed.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Clears the singleton and frees the form.</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="Action">Set so the form frees itself.</param>
    procedure FormClose( Sender: TObject; var Action: TCloseAction );
    /// <summary>Runs the analysis over the ticked platforms and path types.</summary>
    /// <param name="Sender">The Analyse button.</param>
    procedure btnAnalyseClick( Sender: TObject );
    /// <summary>Re-verifies removals, confirms, then backs up and writes the changes.</summary>
    /// <param name="Sender">The Apply button.</param>
    procedure btnApplyClick( Sender: TObject );
    /// <summary>Closes the dialog.</summary>
    /// <param name="Sender">The Close button.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Refreshes the preview panes for the newly selected path set.</summary>
    /// <param name="Sender">The preview set combo box.</param>
    procedure cboPreviewSetChange( Sender: TObject );
    /// <summary>
    /// Includes or excludes the ticked variable from the rewrite, so the values written never
    /// name a variable that is not being defined, and refreshes the figures and preview.
    /// </summary>
    /// <param name="Sender">The list view.</param>
    /// <param name="Item">The item whose tick changed; its index is the accepted-variable index.</param>
    procedure lvVariablesItemChecked( Sender: TObject; Item: TListItem );
    /// <summary>Removes, after confirmation, created variables that nothing refers to any more.</summary>
    /// <param name="Sender">The button.</param>
    /// <exception cref="EInvalidOpException">A value no branch handles: a fault in the plug-in itself.</exception>
    procedure btnRemoveCreatedClick( Sender: TObject );
    /// <summary>Drops the analysis when the scope or a removal option changes: Apply writes only what is shown.</summary>
    /// <param name="Sender">The check list or check box changed.</param>
    procedure ScopeChanged( Sender: TObject );
  private
    /// <summary>Registry reader/writer, reused from the Path Sorter.</summary>
    FPathHandler: TLibraryPathHandler;
    /// <summary>Backup history, sharing the Path Sorter's file so one Restore list covers both tools.</summary>
    FBackupManager: TLibraryPathBackupManager;
    /// <summary>The current analysis, or nil before the first Analyse.</summary>
    FAnalysis: TPathCompactorAnalysis;
    /// <summary>True while FillVariables populates the list, so the item-checked handler ignores it.</summary>
    FFillingVariables: Boolean;

    /// <summary>Tells the user when a damaged backup history was set aside; the backup manager reports it once.</summary>
    procedure ShowBackupNotice;
    /// <summary>Fills the platform and path-type check lists.</summary>
    procedure PopulateScope;
    /// <summary>Path types offered in the dialog. Namespace Prefixes is deliberately absent.</summary>
    /// <returns>Every path type except Namespace Prefixes.</returns>
    function OfferedPathTypes: TArray<TLibraryPathType>;
    /// <summary>Returns the platforms the user has ticked.</summary>
    /// <returns>The ticked platform names.</returns>
    function SelectedPlatforms: TArray<string>;
    /// <summary>Returns the path types the user has ticked.</summary>
    /// <returns>The ticked path types.</returns>
    function SelectedPathTypes: TArray<TLibraryPathType>;

    /// <summary>Rebuilds the summary grid from the current analysis.</summary>
    procedure FillSummary;
    /// <summary>Rebuilds the proposed-variables list from the current analysis.</summary>
    procedure FillVariables;
    /// <summary>Shows how many entries use each variable, and what it saves, as they are ticked now.</summary>
    procedure ShowVariableFigures;
    /// <summary>Rebuilds the preview set selector.</summary>
    procedure FillPreviewSets;
    /// <summary>Shows the before/after text for the selected preview set.</summary>
    procedure ShowPreview;
    /// <summary>Updates the status line and the enabled state of Apply.</summary>
    procedure UpdateStatus;
    /// <summary>Frees the analysis and empties the result views, so nothing on screen outlives it.</summary>
    procedure ClearAnalysis;
    /// <summary>Creates an analysis given the IDE's variables as they are now, without path sets.</summary>
    /// <returns>The analysis, owned by the caller.</returns>
    function NewAnalysis: TPathCompactorAnalysis;
    /// <summary>Checks that the IDE's variables still give what the analysis found, and says so when not.</summary>
    /// <returns>False when the analysis must be run again; the user has been told why.</returns>
    function VariablesAsAnalysed: Boolean;
    /// <summary>The platforms that have a path set in the analysis.</summary>
    /// <returns>Their names, separated by commas.</returns>
    function AnalysedPlatforms: string;

    /// <summary>Total expanded length of a set, before rewriting.</summary>
    /// <param name="APathSet">The path set to measure.</param>
    /// <returns>The sum of the expanded (or raw, when not expanded) entry lengths plus the separating semicolons.</returns>
    function ExpandedLengthBefore( APathSet: TPathSet ): Integer;
    /// <summary>Total expanded length of a set, after rewriting.</summary>
    /// <param name="APathSet">The path set to measure.</param>
    /// <returns>The same measure as ExpandedLengthBefore, leaving out the entries marked for removal.</returns>
    function ExpandedLengthAfter( APathSet: TPathSet ): Integer;
    /// <summary>Tells whether the IDE's own options dialog is showing, and asks for it to be closed when it is.</summary>
    /// <returns>True when a visible form is the IDE's Options dialog; the user has been told.</returns>
    function IdeOptionsDialogIsOpen: Boolean;
    /// <summary>
    /// Writes the analysed compaction as one unit: builds every value, refuses if any has
    /// changed since the analysis, backs every value up (any failure aborts), then writes
    /// the variables and the paths with read-back verification, undoing all of it on failure.
    /// </summary>
    /// <returns>True when the compaction was written in full.</returns>
    function ApplyCompaction: Boolean;
    /// <summary>
    /// Collects, upper-cased, every text that could refer to a variable: all string values under
    /// the IDE's registry key, the Windows user environment, and every open project's options
    /// (each configuration and platform), .dproj file and imported option sets.
    /// </summary>
    /// <param name="AScanned">Receives a plain description of what was and was not searched.</param>
    /// <returns>The collected text.</returns>
    function CollectReferenceText( out AScanned: string ): string;
  public
    /// <summary>Shows the dialog modelessly, reusing the existing instance if there is one.</summary>
    class procedure Execute;
    /// <summary>
    /// Destroys the open dialog, if any. Called when the design-time package is
    /// unloaded: the form is modeless and owned by Application, so it outlives
    /// the plugin, and leaving it standing means its code is unloaded from under
    /// a live window.
    /// </summary>
    class procedure CloseInstance;
  end;

var
  /// <summary>Auto-created singleton declared by the .dfm; not used directly.</summary>
  FormPathCompactor : TFormPathCompactor;

implementation

{$R *.dfm}

uses
  System.Math, System.UITypes, System.IOUtils,
  IDEHooks, Main,
  System.Win.Registry, System.RegularExpressions, ToolsAPI,
  PathCompactor, PathCompactorEnvVars, CreatedVariables, LibraryPathBackups;

const
  /// <summary>Most removals listed individually in the Apply confirmation.</summary>
  MaxDropsListed    = 25;

var
  /// <summary>The live dialog instance, or nil when it is not showing.</summary>
  FormPathCompactorInstance: TFormPathCompactor;

/// <summary>The feature this dialog belongs to; it closes the dialog before it goes.</summary>
/// <returns>The feature.</returns>
/// <exception cref="System.SysUtils.EProgrammerNotFound">There is none.</exception>
function Plugin: TPathCompactorPlugin;
begin
  if PathCompactorPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormPathCompactor: no Path Compactor feature' );
  Result            := PathCompactorPlugin;
end;

class procedure TFormPathCompactor.Execute;
begin
  if FormPathCompactorInstance <> nil then
  begin
    FormPathCompactorInstance.ShowInFront;
    Exit;
  end;

  // Create into a local first: FormCreate reads the registry and can raise, and
  // the VCL frees the form on a constructor exception — assigning the global
  // only after success avoids leaving a dangling non-nil pointer behind.
  var Instance      := TFormPathCompactor.Create( Application );
  FormPathCompactorInstance := Instance;
  FormPathCompactorInstance.Show;
end;

class procedure TFormPathCompactor.CloseInstance;
var
  Instance          : TFormPathCompactor;
begin
  // Clear the singleton first: FormClose would otherwise try to clear it again
  // while the form is already being destroyed.
  Instance          := FormPathCompactorInstance;
  FormPathCompactorInstance := nil;
  Instance.Free;
end;

procedure TFormPathCompactor.FormCreate( Sender: TObject );
begin
  FPathHandler      := TLibraryPathHandler.Create;
  FBackupManager    := TLibraryPathBackupManager.Create(
    BackupHistoryFile( AppDataDirectory, DelphiVersion ), OlderBackupHistoryFile( AppDataDirectory, DelphiVersion ) );

  sgSummary.ColCount := 7;
  sgSummary.RowCount := 2;
  sgSummary.FixedRows := 1;
  sgSummary.Cells[ 0, 0 ] := 'Platform';
  sgSummary.Cells[ 1, 0 ] := 'Path type';
  sgSummary.Cells[ 2, 0 ] := 'Stored before';
  sgSummary.Cells[ 3, 0 ] := 'Stored after';
  sgSummary.Cells[ 4, 0 ] := 'Expanded before';
  sgSummary.Cells[ 5, 0 ] := 'Expanded after';
  sgSummary.Cells[ 6, 0 ] := 'Saved';
  sgSummary.ColWidths[ 0 ] := 90;
  sgSummary.ColWidths[ 1 ] := 190;
  sgSummary.ColWidths[ 2 ] := 90;
  sgSummary.ColWidths[ 3 ] := 90;
  sgSummary.ColWidths[ 4 ] := 100;
  sgSummary.ColWidths[ 5 ] := 100;
  sgSummary.ColWidths[ 6 ] := 70;

  PopulateScope;

  chkWriteUserEnv.Checked := Plugin.WriteUserEnvironment;

  UpdateStatus;
end;

procedure TFormPathCompactor.FormDestroy( Sender: TObject );
begin
  if FormPathCompactorInstance = Self then
    FormPathCompactorInstance := nil; // freed by its owner rather than through Close / CloseInstance
  FreeAndNil( FAnalysis );
  FreeAndNil( FBackupManager );
  FreeAndNil( FPathHandler );
end;

procedure TFormPathCompactor.FormClose( Sender: TObject; var Action: TCloseAction );
begin
  FormPathCompactorInstance := nil;
  Action            := caFree;
end;

procedure TFormPathCompactor.btnCloseClick( Sender: TObject );
begin
  Close;
end;

function TFormPathCompactor.OfferedPathTypes: TArray<TLibraryPathType>;
begin
  // lptNamespacePrefixes is absent by design: it is a list of unit-scope
  // prefixes, not directories. The core refuses it as well, since the dialog is
  // not its only caller.
  Result            := [
    lptSearchPath,
    lptBrowsingPath,
    lptDebugDCUPath,
    lptPackageDCPOutput,
    lptPackageDPLOutput,
    lptHPPOutputDirectory,
    lptTranslatedDebugLibraryPath,
    lptTranslatedLibraryPath,
    lptTranslatedResourcePath
    ];
end;

procedure TFormPathCompactor.PopulateScope;
var
  Platforms         : TStringList;
  Types             : TArray<TLibraryPathType>;
  I                 : Integer;
begin
  Platforms         := FPathHandler.GetAvailablePlatforms;
  try
    clbPlatforms.Items.Assign( Platforms );
  finally
    Platforms.Free;
  end;

  for I := 0 to clbPlatforms.Items.Count - 1 do
    clbPlatforms.Checked[ I ] := True;

  Types             := OfferedPathTypes;
  clbPathTypes.Items.Clear;
  for I := Low( Types ) to High( Types ) do
  begin
    clbPathTypes.Items.AddObject( Types[ I ].ToDisplayName, TObject( Ord( Types[ I ] ) ) );
    // Default to the three that actually feed the compiler.
    clbPathTypes.Checked[ I ] :=
      Types[ I ] in [ lptSearchPath, lptBrowsingPath, lptDebugDCUPath ];
  end;
end;

function TFormPathCompactor.SelectedPlatforms: TArray<string>;
var
  I                 : Integer;
begin
  SetLength( Result, 0 );
  for I := 0 to clbPlatforms.Items.Count - 1 do
    if clbPlatforms.Checked[ I ] then
    begin
      SetLength( Result, Length( Result ) + 1 );
      Result[ High( Result ) ] := clbPlatforms.Items[ I ];
    end;
end;

function TFormPathCompactor.SelectedPathTypes: TArray<TLibraryPathType>;
var
  I                 : Integer;
begin
  SetLength( Result, 0 );
  for I := 0 to clbPathTypes.Items.Count - 1 do
    if clbPathTypes.Checked[ I ] then
    begin
      SetLength( Result, Length( Result ) + 1 );
      Result[ High( Result ) ] := TLibraryPathType( NativeInt( clbPathTypes.Items.Objects[ I ] ) );
    end;
end;

procedure TFormPathCompactor.ClearAnalysis;
begin
  FreeAndNil( FAnalysis );
  sgSummary.RowCount := 2;
  sgSummary.Rows[ 1 ].Clear;
  lvVariables.Items.Clear;
  cboPreviewSet.Items.Clear;
  ShowPreview;
  UpdateStatus;
end;

procedure TFormPathCompactor.ScopeChanged( Sender: TObject );
begin
  if FAnalysis = nil then
    Exit;
  ClearAnalysis;
  lblStatus.Caption := 'The scope or an option has changed. Press Analyse again; nothing is written until you press Apply.';
end;

function TFormPathCompactor.NewAnalysis: TPathCompactorAnalysis;
begin
  // Without a platform: an entry that reaches $(Platform) is opaque while BakePlatformMacro is off, so one
  // table serves every platform in scope.
  var Variables     := TIdeVariables.Create( FPathHandler.BaseRegistryKey );
  try
    Result          := TPathCompactorAnalysis.Create;
    Result.SetMacros( Variables.Macros );
    Result.SetReservedNames( Variables.Reserved );
    Result.SetDivergentNames( Variables.Divergent );
    // Reuse only macros that resolve the same in both IDEs and in every session.
    Result.SetReusableNames( Variables.Reusable );
  finally
    Variables.Free;
  end;
end;

function TFormPathCompactor.VariablesAsAnalysed: Boolean;
begin
  var Outdated      : TArray<string>;
  var Current       := NewAnalysis;
  try
    Outdated        := FAnalysis.OutdatedBy( Current );
  finally
    Current.Free;
  end;
  Result            := Length( Outdated ) = 0;
  if Result then
    Exit;

  var Listing       := '';
  for var I := 0 to Min( High( Outdated ), MaxDropsListed - 1 ) do
    Listing         := Listing + #13#10 + '    ' + Outdated[ I ];
  if Length( Outdated ) > MaxDropsListed then
    Listing         := Listing + #13#10 + Format( '    ... and %d more', [ Length( Outdated ) - MaxDropsListed ] );
  MessageDlg( 'A variable has been defined, changed or removed since the analysis, so nothing was written. It affects:' +
    #13#10 + Listing + #13#10#13#10 + 'Press Analyse again, then Apply.', mtWarning, [ mbOK ], 0 );
end;

function TFormPathCompactor.AnalysedPlatforms: string;
begin
  Result            := '';
  var Last          := '';
  // The sets were added platform by platform.
  for var PathSet in FAnalysis.Sets do
    if PathSet.PlatformName <> Last then
    begin
      Last          := PathSet.PlatformName;
      if Result <> '' then
        Result      := Result + ', ';
      Result        := Result + Last;
    end;
end;

procedure TFormPathCompactor.btnAnalyseClick( Sender: TObject );
var
  Platforms         : TArray<string>;
  Types             : TArray<TLibraryPathType>;
  P, T              : Integer;
  Value             : string;
begin
  Platforms         := SelectedPlatforms;
  Types             := SelectedPathTypes;

  if ( Length( Platforms ) = 0 ) or ( Length( Types ) = 0 ) then
  begin
    MessageDlg( 'Select at least one platform and one path type.',
      mtInformation, [ mbOK ], 0 );
    Exit;
  end;

  Screen.Cursor     := crHourGlass;
  try
    // Cleared first: if reading anything fails, the old figures must not stay on screen as if they were new.
    ClearAnalysis;
    var Analysis    := NewAnalysis;
    try
      Analysis.RemoveDuplicates := chkRemoveDuplicates.Checked;
      Analysis.RemoveMissing := chkRemoveMissing.Checked;
      Analysis.RemoveUndefinedMacros := chkRemoveUndefined.Checked;

      for P := Low( Platforms ) to High( Platforms ) do
        for T := Low( Types ) to High( Types ) do
        begin
          Value     := FPathHandler.ReadPaths( Types[ T ], Platforms[ P ] );
          if Trim( Value ) <> '' then
            Analysis.AddPathSet( Platforms[ P ], Types[ T ], Value );
        end;

      Analysis.Analyse;
    except
      Analysis.Free;
      raise;
    end;
    FAnalysis       := Analysis;

    FillSummary;
    FillVariables;
    FillPreviewSets;
    ShowPreview;
    UpdateStatus;
  finally
    Screen.Cursor   := crDefault;
  end;
end;

function TFormPathCompactor.ExpandedLengthBefore( APathSet: TPathSet ): Integer;
var
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
begin
  Result            := 0;
  Entries           := APathSet.Entries;
  for I := Low( Entries ) to High( Entries ) do
  begin
    if Entries[ I ].Expanded <> '' then
      Inc( Result, Length( Entries[ I ].Expanded ) )
    else
      Inc( Result, Length( Entries[ I ].Raw ) );
    Inc( Result ); // the separating semicolon
  end;
  if Result > 0 then
    Dec( Result );
end;

function TFormPathCompactor.ExpandedLengthAfter( APathSet: TPathSet ): Integer;
var
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
begin
  { Measured exactly as ExpandedLengthBefore does, less the entries being dropped. Macro
    substitution never shortens the EXPANDED path - only the stored one - so for a set with
    no drops this deliberately equals the before figure. }
  Result            := 0;
  Entries           := APathSet.Entries;
  for I := Low( Entries ) to High( Entries ) do
  begin
    if Entries[ I ].Drop then
      Continue;

    if Entries[ I ].Expanded <> '' then
      Inc( Result, Length( Entries[ I ].Expanded ) )
    else
      Inc( Result, Length( Entries[ I ].Raw ) );
    Inc( Result ); // the separating semicolon
  end;
  if Result > 0 then
    Dec( Result );
end;

procedure TFormPathCompactor.FillSummary;
var
  I, Row            : Integer;
  PathSet           : TPathSet;
  Before, After     : Integer;
begin
  sgSummary.RowCount := Max( 2, FAnalysis.Sets.Count + 1 );
  for I := 1 to sgSummary.RowCount - 1 do
    for Row := 0 to sgSummary.ColCount - 1 do
      sgSummary.Cells[ Row, I ] := '';

  for I := 0 to FAnalysis.Sets.Count - 1 do
  begin
    PathSet         := FAnalysis.Sets[ I ];
    Row             := I + 1;
    Before          := PathSet.OriginalLength;
    After           := PathSet.ResultLength;

    sgSummary.Cells[ 0, Row ] := PathSet.PlatformName;
    sgSummary.Cells[ 1, Row ] := PathSet.PathType.ToDisplayName;
    sgSummary.Cells[ 2, Row ] := IntToStr( Before );
    sgSummary.Cells[ 3, Row ] := IntToStr( After );
    sgSummary.Cells[ 4, Row ] := IntToStr( ExpandedLengthBefore( PathSet ) );
    sgSummary.Cells[ 5, Row ] := IntToStr( ExpandedLengthAfter( PathSet ) );
    if Before > 0 then
      sgSummary.Cells[ 6, Row ] := Format( '%.0f%%', [ ( Before - After ) / Before * 100 ] )
    else
      sgSummary.Cells[ 6, Row ] := '';
  end;
end;

procedure TFormPathCompactor.FillVariables;
var
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
  Item              : TListItem;
begin
  FFillingVariables := True;
  lvVariables.Items.BeginUpdate;
  try
    lvVariables.Items.Clear;
    Vars            := FAnalysis.AcceptedVariables;
    for I := Low( Vars ) to High( Vars ) do
    begin
      Item          := lvVariables.Items.Add;
      Item.Caption  := '$(' + Vars[ I ].Name + ')';
      Item.SubItems.Add( Vars[ I ].Prefix );
      Item.SubItems.Add( IntToStr( Vars[ I ].UseCount ) );
      Item.SubItems.Add( IntToStr( Vars[ I ].NetSaving ) );
      if Vars[ I ].PreExisting then
        Item.SubItems.Add( 'reuses existing macro' )
      else
        Item.SubItems.Add( 'new variable' );
      Item.Checked  := Vars[ I ].Enabled;
    end;
  finally
    lvVariables.Items.EndUpdate;
    FFillingVariables := False;
  end;
end;

procedure TFormPathCompactor.ShowVariableFigures;
begin
  var Vars          := FAnalysis.AcceptedVariables;
  for var I := 0 to High( Vars ) do
  begin
    lvVariables.Items[ I ].SubItems[ 1 ] := IntToStr( Vars[ I ].UseCount );
    lvVariables.Items[ I ].SubItems[ 2 ] := IntToStr( Vars[ I ].NetSaving );
  end;
end;

procedure TFormPathCompactor.FillPreviewSets;
var
  I                 : Integer;
begin
  cboPreviewSet.Items.BeginUpdate;
  try
    cboPreviewSet.Items.Clear;
    for I := 0 to FAnalysis.Sets.Count - 1 do
      cboPreviewSet.Items.Add( FAnalysis.Sets[ I ].PlatformName + '  /  ' +
        FAnalysis.Sets[ I ].PathType.ToDisplayName );
  finally
    cboPreviewSet.Items.EndUpdate;
  end;

  if cboPreviewSet.Items.Count > 0 then
    cboPreviewSet.ItemIndex := 0;
end;

procedure TFormPathCompactor.ShowPreview;
var
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
begin
  memBefore.Lines.BeginUpdate;
  memAfter.Lines.BeginUpdate;
  try
    memBefore.Lines.Clear;
    memAfter.Lines.Clear;

    if ( FAnalysis = nil ) or ( cboPreviewSet.ItemIndex < 0 ) or
      ( cboPreviewSet.ItemIndex >= FAnalysis.Sets.Count ) then
      Exit;

    PathSet         := FAnalysis.Sets[ cboPreviewSet.ItemIndex ];
    Entries         := PathSet.Entries;

    for I := Low( Entries ) to High( Entries ) do
    begin
      memBefore.Lines.Add( Entries[ I ].Raw );

      if Entries[ I ].Drop then
        memAfter.Lines.Add( '(removed)' )
      else if Entries[ I ].NewRaw <> '' then
        memAfter.Lines.Add( Entries[ I ].NewRaw )
      else
        memAfter.Lines.Add( Entries[ I ].Raw );
    end;
  finally
    memAfter.Lines.EndUpdate;
    memBefore.Lines.EndUpdate;
  end;
end;

procedure TFormPathCompactor.cboPreviewSetChange( Sender: TObject );
begin
  ShowPreview;
end;

procedure TFormPathCompactor.lvVariablesItemChecked( Sender: TObject; Item: TListItem );
begin
  if FFillingVariables or ( FAnalysis = nil ) or ( Item = nil ) or
    ( Item.Index >= Length( FAnalysis.AcceptedVariables ) ) then
    Exit;

  // The rewrite is redone without (or with) this variable: an unticked variable is
  // never defined, so no entry may be written using it.
  FAnalysis.SetVariableEnabled( Item.Index, Item.Checked );
  ShowVariableFigures;
  FillSummary;
  ShowPreview;
  UpdateStatus;
end;

procedure TFormPathCompactor.UpdateStatus;
var
  Saved             : Integer;
begin
  if FAnalysis = nil then
  begin
    lblStatus.Caption := 'Press Analyse. Nothing is written until you press Apply.';
    btnApply.Enabled := False;
    Exit;
  end;

  Saved             := FAnalysis.TotalStoredBefore - FAnalysis.TotalStoredAfter;
  lblStatus.Caption := Format(
    '%d path sets  ·  %d stored characters saved  ·  %d duplicates  ·  ' +
    '%d missing directories  ·  %d dead macros  ·  %d divergent macros  ·  %d to remove',
    [ FAnalysis.Sets.Count, Saved, FAnalysis.DuplicateCount, FAnalysis.MissingCount,
      FAnalysis.UndefinedMacroCount, FAnalysis.DivergentMacroCount, FAnalysis.DropCount ] );
  // Rare, and the line is long already
  if FAnalysis.UnreachableCount > 0 then
    lblStatus.Caption := Format( '%d could not be checked ( drive or server not there, or access refused )  ·  ',
      [ FAnalysis.UnreachableCount ] ) + lblStatus.Caption;

  btnApply.Enabled  := ( FAnalysis.Sets.Count > 0 ) and
    ( ( Saved > 0 ) or ( FAnalysis.DropCount > 0 ) );
end;

function TFormPathCompactor.IdeOptionsDialogIsOpen: Boolean;
begin
  Result            := False;
  // The options page holds its own in-memory copy of the library path and the variables, so
  // committing it would write that copy straight over anything written here.
  for var I := 0 to Screen.FormCount - 1 do
    if Screen.Forms[ I ].Visible and IsIdeOptionsDialogClass( Screen.Forms[ I ].ClassName ) then
    begin
      MessageDlg(
        'The IDE''s Options dialog appears to be open. Close it before applying — ' +
        'it holds its own copy of the library path and the variables, and would overwrite these ' +
        'changes when committed.', mtWarning, [ mbOK ], 0 );
      Exit( True );
    end;
end;

procedure TFormPathCompactor.btnApplyClick( Sender: TObject );
var
  I                 : Integer;
  Vars              : TArray<TVarCandidate>;
  DropList, Generic : string;
  Rescued           : Integer;
  Drops             : TArray<string>;
begin
  if FAnalysis = nil then
    Exit;

  if IdeOptionsDialogIsOpen then
    Exit;

  if not VariablesAsAnalysed then
    Exit;

  // Double-check every intended removal against reality as it stands NOW. The
  // analysis may be minutes old; a share can reconnect or an installer finish in
  // between, and nothing should be deleted on the strength of a stale probe.
  Rescued           := FAnalysis.RevalidateDrops;
  if Rescued > 0 then
  begin
    FillSummary;
    ShowPreview;
    UpdateStatus;
    MessageDlg( Format(
        '%d entry(s) marked for removal have been re-checked. Their directory exists now, ' +
        'or it cannot be checked any more. They will be KEPT.' +
        #13#10#13#10 +
        'The remaining counts have been updated.', [ Rescued ] ),
      mtInformation, [ mbOK ], 0 );
    // They were all there was to do
    if not btnApply.Enabled then
      Exit;
  end;

  // Names that are fine inside the IDE's own variable list can be a poor idea
  // once every process on the machine inherits them.
  if chkWriteUserEnv.Checked then
  begin
    Generic         := '';
    Vars            := FAnalysis.AcceptedVariables;
    for I := Low( Vars ) to High( Vars ) do
      if not Vars[ I ].PreExisting and Vars[ I ].Enabled and IsGenericVariableName( Vars[ I ].Name ) then
        Generic     := Generic + #13#10 + '    ' + Vars[ I ].Name + '  =  ' + Vars[ I ].Prefix;

    if Generic <> '' then
      if MessageDlg(
        'These variables have very common names, and you have asked for them to be ' +
        'defined as Windows user environment variables:' + #13#10 + Generic +
        #13#10#13#10 +
        'Every process you launch would inherit them, so a name like SRC or COMMON ' +
        'can collide with build scripts, makefiles and installers - and such a ' +
        'collision is hard to trace back here.' + #13#10#13#10 +
        'The IDE''s own variable list, which is written either way, reaches only the IDE and ' +
        'the MSBuild builds that read its settings. Continue and write them to the Windows environment as well?',
        mtWarning, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
      begin
        chkWriteUserEnv.Checked := False;
        MessageDlg( 'The Windows environment option has been unticked. The IDE ' +
          'variables are unaffected; press Apply again to continue.',
          mtInformation, [ mbOK ], 0 );
        Exit;
      end;
  end;

  // Show exactly what will be deleted, in full, before deleting any of it.
  Drops             := FAnalysis.DropSummary;
  if Length( Drops ) > 0 then
  begin
    DropList        := '';
    for I := Low( Drops ) to High( Drops ) do
    begin
      if I = MaxDropsListed then
      begin
        DropList    := DropList + #13#10 + Format( '... and %d more',
          [ Length( Drops ) - MaxDropsListed ] );
        Break;
      end;
      DropList      := DropList + #13#10 + Drops[ I ];
    end;

    if MessageDlg( Format(
        'These %d entry(s) will be REMOVED from the library path:' + #13#10 +
        '%s' + #13#10#13#10 + 'Remove them?',
        [ Length( Drops ), DropList ] ), mtWarning, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
      Exit;
  end;

  if MessageDlg( Format(
      'Apply the compaction to %d path sets?'#13#10 +
      'Platforms: %s'#13#10#13#10 +
      'Every affected value is backed up first, and the backup history is ' +
      'shared with the IDE Path Sorter. An IDE restart is required afterwards.',
      [ FAnalysis.Sets.Count, AnalysedPlatforms ] ), mtConfirmation, [ mbYes, mbNo ], 0 ) <> mrYes then
    Exit;

  if ApplyCompaction then
    // Re-analyse rather than just disabling Apply. Leaving the pre-Apply figures
    // on screen invites the reader to believe they still describe the registry,
    // and makes the greyed-out Apply look like a fault rather than a completed
    // action. A fresh pass shows what (if anything) is still worth doing.
    btnAnalyseClick( Sender );
end;

function TFormPathCompactor.ApplyCompaction: Boolean;
var
  Results           : TArray<string>;
  Written           : TList<Integer>;
  Created           : TList<TCreatedVariable>;
  RewrittenCount    : Integer;

  function StillAsAnalysed: Boolean;
  begin
    var Changed     := '';
    for var I := 0 to FAnalysis.Sets.Count - 1 do
    begin
      var PathSet   := FAnalysis.Sets[ I ];
      if ( FPathHandler.ReadPaths( PathSet.PathType, PathSet.PlatformName ) <> PathSet.Original ) then
        Changed     := Changed + #13#10 + '    ' + PathSet.PlatformName + ' / ' + PathSet.PathType.ToDisplayName;
    end;
    Result          := ( Changed = '' );
    if not Result then
      MessageDlg( 'These library paths have changed since the analysis, so nothing was written:' + #13#10 + Changed +
        #13#10#13#10 + 'Press Analyse again, then Apply.', mtWarning, [ mbOK ], 0 )
    else
      Result        := VariablesAsAnalysed;
  end;

  // Tells whether a path set's value is the one from before the compaction; one that cannot be read counts as not.
  function HoldsOriginal( const ASet: TPathSet ): Boolean;
  begin
    try
      Result        := ( FPathHandler.ReadPaths( ASet.PathType, ASet.PlatformName ) = ASet.Original );
    except
      // Inside the undo: whatever the read raises, the rest must still be undone
      on E: Exception do
        Result      := False;
    end;
  end;

  // Remembers a variable this tool created, so Remove Unused offers it later.  Returns a line naming one that could
  // not be recorded, otherwise ''.
  function RecordCreated( const AEntry: TCreatedVariable ): string;
  begin
    Result          := '';
    if AEntry.Locations <> [ ] then
      try
        Plugin.CreatedVariables.Add( AEntry );
      except
        // One that fails must not leave the later ones out
        on E: ECreatedVariablesError do
          Result    := #13#10 + '    ' + AEntry.Name + ': ' + E.Message;
      end;
  end;

begin
  Result            := False;

  // 1. Build every value first: a failure here must leave everything untouched.
  SetLength( Results, FAnalysis.Sets.Count );
  try
    for var I := 0 to FAnalysis.Sets.Count - 1 do
      Results[ I ]  := FAnalysis.Sets[ I ].BuildResult;
  except
    on E: EPathCompactorError do
    begin
      MessageDlg( 'The compaction could not be prepared, and nothing was written:' + #13#10#13#10 + E.Message,
        mtError, [ mbOK ], 0 );
      Exit;
    end;
  end;

  // 2. Every value, and every variable used, must still be what was analysed. Writing over a change
  //    made since (the Path Sorter, an installer, the other IDE) would lose it without trace.
  if not StillAsAnalysed then
    Exit;

  // 3. Back up every value the compaction touches. A backup that fails stops the
  //    whole compaction: the backups are the only way back. They are pinned, so
  //    later Path Sorter backups never trim them away.
  //    The description names one compaction, so the Path Sorter can restore all of its values together.
  var Description   := CompactionBackupPrefix + ' ' + FormatDateTime( 'yyyy-mm-dd hh:nn:ss', Now );
  var ToKeep        : TArray<TPathBackup> := nil;
  for var I := 0 to FAnalysis.Sets.Count - 1 do
  begin
    var PathSet     := FAnalysis.Sets[ I ];
    // Only a value that will change needs (and gets) a pinned backup.
    if ( Results[ I ] <> PathSet.Original ) then
      ToKeep        := ToKeep + [ TPathBackup.Snapshot( PathSet.PathType, PathSet.PlatformName, PathSet.Original ) ];
  end;
  if not FBackupManager.CreateBackups( ToKeep, Description, True ) then
  begin
    MessageDlg( 'The backup of the library paths failed, so nothing was written:' + #13#10#13#10 + FBackupManager.LastError,
      mtError, [ mbOK ], 0 );
    Exit;
  end;

  // A damaged history was set aside before the first backup was stored: earlier backups are no longer listed
  ShowBackupNotice;

  // Once more, immediately before the first write: the backups take time.
  if not StillAsAnalysed then
    Exit;

  // 4. Variables into BOTH IDE lists, then the paths; every write is verified by
  //    read-back, and any failure undoes everything already written.
  var Vars          := FAnalysis.AcceptedVariables;
  Written           := TList<Integer>.Create;
  Created           := TList<TCreatedVariable>.Create;
  Screen.Cursor     := crHourGlass;
  try
    try
      for var I := Low( Vars ) to High( Vars ) do
      begin
        if Vars[ I ].PreExisting or not Vars[ I ].Enabled or ( Vars[ I ].UseCount = 0 ) then
          Continue; // reuses an existing macro, unticked, or no entry uses it: nothing to define
        var Entry   := Default( TCreatedVariable );
        Entry.Name  := Vars[ I ].Name;
        Entry.Value := Vars[ I ].Prefix;
        Entry.Locations := WriteVariable( FPathHandler.BaseRegistryKey, Vars[ I ].Name, Vars[ I ].Prefix,
          chkWriteUserEnv.Checked );
        Created.Add( Entry );
      end;

      for var I := 0 to FAnalysis.Sets.Count - 1 do
      begin
        var PathSet := FAnalysis.Sets[ I ];
        if ( Results[ I ] = PathSet.Original ) then
          Continue;
        Written.Add( I );
        FPathHandler.WritePaths( PathSet.PathType, PathSet.PlatformName, Results[ I ] );
      end;
    except
      on E: Exception do
      begin
        // Every class in the undo as well: whatever one value raises, the ones after it must still be put back
        var RollbackErrors := '';
        var Stuck   : TArray<string> := nil; // the compacted values that may still be in the registry
        for var I in Written do
          try
            FPathHandler.WritePaths( FAnalysis.Sets[ I ].PathType, FAnalysis.Sets[ I ].PlatformName,
              FAnalysis.Sets[ I ].Original );
          except
            // The write that failed first is refused here as well, but it never changed anything
            on R: Exception do
              if not HoldsOriginal( FAnalysis.Sets[ I ] ) then
              begin
                RollbackErrors := RollbackErrors + #13#10 + '    ' + R.ClassName + ': ' + R.Message;
                Stuck := Stuck + [ Results[ I ] ];
              end;
          end;
        // A variable such a value uses stays, and is recorded: without it every path of the value would be dead
        var Kept    := '';
        var Unrecorded := '';
        var KeptInEnvironment := False;
        for var Entry in Created do
          try
            if Entry.Locations = [ ] then
              Continue; // it was there already: nothing was written
            if AnyRefersToVariable( Stuck, Entry.Name ) then
            begin
              Kept  := Kept + #13#10 + '    ' + Entry.Name + '  =  ' + Entry.Value;
              KeptInEnvironment := KeptInEnvironment or ( vlUserEnvironment in Entry.Locations );
              Unrecorded := Unrecorded + RecordCreated( Entry );
            end
            else
              DeleteVariable( FPathHandler.BaseRegistryKey, Entry.Name, Entry.Value, Entry.Locations );
          except
            on R: Exception do
              RollbackErrors := RollbackErrors + #13#10 + '    ' + R.ClassName + ': ' + R.Message;
          end;
        if KeptInEnvironment then
          BroadcastEnvironmentChange;
        if Kept <> '' then
          Kept      := #13#10#13#10 + 'These new variables were kept, because paths that could not be put back use them:' + Kept +
            #13#10 + 'Once the paths are restored, Remove Unused... offers to remove them.';
        if Unrecorded <> '' then
          Kept      := Kept + #13#10#13#10 + 'Remove Unused will not offer these, because they could not be recorded:' + Unrecorded;

        // What the writes raise is told here.  Anything else is a fault of ours: undone above, it goes on to the IDE.
        var Expected := ( E is EPathVariableError ) or ( E is ELibraryPathError ) or ( E is ERegistryException );
        if ( RollbackErrors = '' ) and not Expected then
          raise;
        if ( RollbackErrors = '' ) then
          MessageDlg( 'The compaction failed and everything it had written has been undone:' + #13#10#13#10 +
            E.Message, mtError, [ mbOK ], 0 )
        else
          MessageDlg( 'The compaction failed:' + #13#10#13#10 + E.Message + #13#10#13#10 +
            'Undoing it was incomplete:' + RollbackErrors + Kept + #13#10#13#10 +
            'Restore the affected values from the "' + Description + '" backups in the IDE Path Sorter.',
            mtError, [ mbOK ], 0 );
        if not Expected then
          raise;
        Exit;
      end;
    end;

    RewrittenCount  := Written.Count;

    // 5. Committed: remember what was created, so it can be removed later.
    var EnvironmentChanged := False;
    var Unrecorded  := '';
    for var Entry in Created do
    begin
      if ( vlUserEnvironment in Entry.Locations ) then
        EnvironmentChanged := True;
      Unrecorded    := Unrecorded + RecordCreated( Entry );
    end;
    if EnvironmentChanged then
      BroadcastEnvironmentChange;

    var Trouble     := '';
    if Unrecorded <> '' then
      Trouble       := #13#10#13#10 + 'Remove Unused will not offer these variables, because they could not be recorded:' + Unrecorded;
    Plugin.WriteUserEnvironment := chkWriteUserEnv.Checked;
    var Problem     := Plugin.SaveReportingFailure;
    if Problem <> '' then
      Trouble       := Trouble + #13#10#13#10 + 'The Path Compactor settings could not be saved:' + #13#10 + '    ' + Problem;
    if Trouble <> '' then
      MessageDlg( 'The compaction was applied, but:' + Trouble, mtWarning, [ mbOK ], 0 );
  finally
    Screen.Cursor   := crDefault;
    Created.Free;
    Written.Free;
  end;

  MessageDlg( Format(
      'Compaction applied.'#13#10#13#10 +
      '%d path sets rewritten.'#13#10#13#10 +
      'Restart the IDE for the new library paths and variables to take effect. Until then, do not ' +
      'open Tools > Options in this IDE or in any other running IDE (32-bit or 64-bit): pressing Save ' +
      'there can write the old library paths back.'#13#10#13#10 +
      'The results below have been refreshed against the registry as it now ' +
      'stands, so they no longer describe the change you just applied.',
      [ RewrittenCount ] ), mtInformation, [ mbOK ], 0 );
  Result            := True;
end;

/// <summary>Appends every string value under a registry key, and its sub-keys, to AText.</summary>
/// <param name="ARoot">The root key.</param>
/// <param name="AKey">The key path.</param>
/// <param name="AText">Receives the values, one per line.</param>
/// <param name="ADepth">Remaining sub-key depth to descend.</param>
procedure AppendRegistryText( ARoot: HKEY; const AKey: string; AText: TStringBuilder; ADepth: Integer );
begin
  var SubKeys       := TStringList.Create;
  try
    var Reg         := TRegistry.Create( KEY_READ );
    try
      Reg.RootKey   := ARoot;
      if not Reg.OpenKeyReadOnly( AKey ) then
        Exit;
      var Names     := TStringList.Create;
      try
        Reg.GetValueNames( Names );
        for var Name in Names do
          if ( Reg.GetDataType( Name ) in [ rdString, rdExpandString ] ) then
            AText.AppendLine( Reg.ReadString( Name ) );
      finally
        Names.Free;
      end;
      if ( ADepth > 0 ) then
        Reg.GetKeyNames( SubKeys );
    finally
      Reg.Free;
    end;
    for var SubKey in SubKeys do
      AppendRegistryText( ARoot, AKey + '\' + SubKey, AText, ADepth - 1 );
  finally
    SubKeys.Free;
  end;
end;

/// <summary>Appends a text file's content to AText; a file that is missing or cannot be read is left out.</summary>
/// <param name="AFileName">The file.</param>
/// <param name="AText">Receives the content.</param>
/// <param name="AContent">The content read, or empty when the file could not be read.</param>
/// <returns>True when the file was read.</returns>
function AppendFileText( const AFileName: string; AText: TStringBuilder; out AContent: string ): Boolean; overload;
begin
  Result            := False;
  AContent          := '';
  if not FileExists( AFileName ) then
    Exit;
  try
    AContent        := TFile.ReadAllText( AFileName );
    AText.AppendLine( AContent );
    Result          := True;
  except
    on EInOutError do
      ;
    on EFileStreamError do
      ;
    on EOSError do
      ;
    on EEncodingError do
      ;
  end;
end;

/// <summary>Appends a text file's content to AText; a file that is missing or cannot be read is left out.</summary>
/// <param name="AFileName">The file.</param>
/// <param name="AText">Receives the content.</param>
/// <returns>True when the file was read.</returns>
function AppendFileText( const AFileName: string; AText: TStringBuilder ): Boolean; overload;
begin
  var Content       : string;
  Result            := AppendFileText( AFileName, AText, Content );
end;

function TFormPathCompactor.CollectReferenceText( out AScanned: string ): string;
var
  ModuleSvc         : IOTAModuleServices;
  Project           : IOTAProject;
  OptionConfig      : IOTAProjectOptionsConfigurations;
begin
  var Text          := TStringBuilder.Create;
  try
    // 1. Every string value the IDE keeps under its registry key: the library paths of
    //    every platform, both IDE variable lists, and every other setting.
    AppendRegistryText( HKEY_CURRENT_USER, FPathHandler.BaseRegistryKey, Text, 12 );

    // 2. The Windows user environment.
    AppendRegistryText( HKEY_CURRENT_USER, 'Environment', Text, 0 );

    // 3. Every open project: its option values at every configuration and platform, its
    //    .dproj file, and the option sets that file imports.
    var ProjectCount := 0;
    var OptionSets  := 0;
    var Unread      : TArray<string> := nil;
    if Supports( BorlandIDEServices, IOTAModuleServices, ModuleSvc ) then
      for var I := 0 to ModuleSvc.ModuleCount - 1 do
      begin
        if not Supports( ModuleSvc.Modules[ I ], IOTAProject, Project ) then
          Continue;
        Inc( ProjectCount );

        if Supports( Project.ProjectOptions, IOTAProjectOptionsConfigurations, OptionConfig ) then
          for var C := 0 to OptionConfig.ConfigurationCount - 1 do
          begin
            var Config := OptionConfig.Configurations[ C ];
            if ( Config = nil ) then
              Continue;
            var Levels: TArray<IOTABuildConfiguration> := [ Config ];
            for var PlatformName in Config.Platforms do
              if ( Config.PlatformConfiguration[ PlatformName ] <> nil ) then
                Levels := Levels + [ Config.PlatformConfiguration[ PlatformName ] ];
            for var Level in Levels do
              for var P := 0 to Level.PropertyCount - 1 do
                Text.AppendLine( Level.GetValue( Level.Properties[ P ], False ) );
          end;

        // The option sets are found in the text already read, never by reading the file a second time outside
        // AppendFileText's guard ( a file locked between the two reads raised out of the scan ).
        var ProjectText : string;
        if not AppendFileText( Project.FileName, Text, ProjectText ) then
          Unread    := Unread + [ Project.FileName ];
        for var Match in TRegEx.Matches( ProjectText, 'Project="([^"]+\.optset)"', [ roIgnoreCase ] ) do
        begin
          var OptionSet := TPath.Combine( ExtractFilePath( Project.FileName ), Match.Groups[ 1 ].Value );
          if AppendFileText( OptionSet, Text ) then
            Inc( OptionSets )
          else
            Unread  := Unread + [ OptionSet ];
        end;
      end;

    AScanned        := Format(
      'Searched for references in:' + #13#10 +
      '    every value under the IDE''s registry key (library paths of every platform, both IDE ' +
      'variable lists, all other IDE settings),' + #13#10 +
      '    the Windows user environment,' + #13#10 +
      '    %d open project(s): their options for every configuration and platform, their .dproj ' +
      'files and %d option set(s) they import.' + #13#10#13#10 +
      'NOT searched: projects that are not open, and any other file. A variable used only there ' +
      'would stop resolving.', [ ProjectCount, OptionSets ] ) + UnreadFilesText( Unread );
    Result          := AnsiUpperCase( Text.ToString );
  finally
    Text.Free;
  end;
end;

procedure TFormPathCompactor.ShowBackupNotice;
begin
  var Notice        := FBackupManager.TakeNotice;
  if Notice <> '' then
    MessageDlg( Notice, mtWarning, [ mbOK ], 0 );
end;

procedure TFormPathCompactor.btnRemoveCreatedClick( Sender: TObject );
begin
  if IdeOptionsDialogIsOpen then
    Exit;

  var Recorded      : TArray<TCreatedVariable>;
  try
    Recorded        := Plugin.CreatedVariables.List;
  except
    on E: ECreatedVariablesError do
    begin
      MessageDlg( 'The Path Compactor''s record of the variables it created could not be read:' + #13#10#13#10 + E.Message,
        mtError, [ mbOK ], 0 );
      Exit;
    end;
  end;
  if ( Length( Recorded ) = 0 ) then
  begin
    MessageDlg( 'The Path Compactor has not created any variables.', mtInformation, [ mbOK ], 0 );
    Exit;
  end;

  var Scanned       := '';
  Screen.Cursor     := crHourGlass;
  var AllText       := '';
  try
    AllText         := CollectReferenceText( Scanned );
  finally
    Screen.Cursor   := crDefault;
  end;

  // Backups are not a reason to keep a variable, but restoring one of them would need it again.
  var Notes         := '';
  var Backups       : TArray<TPathBackup> := nil;
  try
    Backups         := FBackupManager.GetAllBackups;
  except
    on E: ELibraryPathBackupError do
      Notes         := #13#10#13#10 + 'It is not known whether a backup uses these variables:' + #13#10 + '    ' + E.Message;
  end;
  ShowBackupNotice;

  var Unused        := TList<TCreatedVariable>.Create;
  try
    var Listing     := '';
    var Changed     := '';
    var InUse       := 0;
    var Unforgotten := '';
    for var Entry in Recorded do
    begin
      var Value     : string;
      case CreatedVariableState( FPathHandler.BaseRegistryKey, Entry.Name, Entry.Value, Entry.Locations, Value ) of
        cvsAbsent:
          try
            Plugin.CreatedVariables.Forget( Entry.Name ); // already gone: only the record is left
          except
            on E: ECreatedVariablesError do
              Unforgotten := Unforgotten + #13#10 + '    ' + Entry.Name + ': ' + E.Message;
          end;
        cvsChanged:
          Changed   := Changed + #13#10 + '    ' + Entry.Name;
        cvsUnchanged:
          if RefersToVariable( AllText, Entry.Name ) then
            Inc( InUse )
          else
          begin
            var Shown := Entry;
            Shown.Value := Value;
            Unused.Add( Shown );
            Listing := Listing + #13#10 + '    ' + Entry.Name + '  =  ' + Value;
            if vlUserEnvironment in Entry.Locations then
              Listing := Listing + '   (also in the Windows user environment)';
            var UsedBy := 0;
            for var Backup in Backups do
              if RefersToVariable( AnsiUpperCase( Backup.Paths ), Entry.Name ) then
                Inc( UsedBy );
            if UsedBy > 0 then
              Listing := Listing + Format( '   (used in %d backup(s): restoring one would need it again)', [ UsedBy ] );
          end;
      else
        raise EInvalidOpException.CreateFmt( '%s: the state of this variable has no rule here', [ Entry.Name ] );
      end;
    end;
    if Unforgotten <> '' then
      Notes         := Notes + #13#10#13#10 + 'The record of variables that are already gone could not be updated:' + Unforgotten;

    if Changed <> '' then
      Changed       := #13#10#13#10 + 'Left alone, because their value is no longer the one the Path Compactor wrote:' + Changed;
    if Unused.Count = 0 then
    begin
      MessageDlg( Format( 'There is nothing to remove: %d variable(s) the Path Compactor created are still in use.',
          [ InUse ] ) + Changed + Notes + #13#10#13#10 + Scanned, mtInformation, [ mbOK ], 0 );
      Exit;
    end;

    if ( MessageDlg( 'These variables were created by the Path Compactor and nothing searched refers to them:' +
        Listing + Changed + Notes + #13#10#13#10 + Scanned + #13#10#13#10 +
        'Remove them from the places the Path Compactor wrote them?', mtConfirmation, [ mbYes, mbNo ],
        0, mbNo ) <> mrYes ) then
      Exit;

    var Errors      := '';
    var Removed     := 0;
    Unforgotten     := '';
    var EnvironmentChanged := False;
    for var Entry in Unused do
      try
        // Only where this tool created it, and only the value shown: a list in which it already existed keeps it.
        DeleteVariable( FPathHandler.BaseRegistryKey, Entry.Name, Entry.Value, Entry.Locations );
        if vlUserEnvironment in Entry.Locations then
          EnvironmentChanged := True;
        Inc( Removed );
        Plugin.CreatedVariables.Forget( Entry.Name );
      except
        // The variable is gone: it must not be listed as one that could not be removed
        on E: ECreatedVariablesError do
          Unforgotten := Unforgotten + #13#10 + '    ' + Entry.Name + ': ' + E.Message;
        on E: EPathVariableError do
          Errors    := Errors + #13#10 + '    ' + Entry.Name + ': ' + E.Message;
        on E: ERegistryException do
          Errors    := Errors + #13#10 + '    ' + Entry.Name + ': ' + E.Message;
      end;
    if EnvironmentChanged then
      BroadcastEnvironmentChange;

    var Outcome     := Format( '%d variable(s) removed.', [ Removed ] );
    var Kind        := mtInformation;
    if Removed > 0 then
      Outcome       := Outcome + ' Restart the IDE for the change to take effect.';
    if Unforgotten <> '' then
    begin
      Kind          := mtWarning;
      Outcome       := Outcome + #13#10#13#10 + 'The Path Compactor''s record of them could not be updated:' + Unforgotten;
    end;
    if Errors <> '' then
    begin
      Kind          := mtWarning;
      Outcome       := Outcome + #13#10#13#10 + 'These could not be removed:' + Errors;
    end;
    MessageDlg( Outcome, Kind, [ mbOK ], 0 );
  finally
    Unused.Free;
  end;
end;

end.

