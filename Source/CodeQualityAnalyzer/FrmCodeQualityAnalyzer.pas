{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch                                                        *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Singleton results window for the Code Quality Analyser plugin. Initiates project-wide scans,
/// shows the issues in a sortable list view with category and severity filters, and supports
/// navigation, clipboard copy, and CSV export.
/// </summary>
unit FrmCodeQualityAnalyzer;

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.Buttons, System.Generics.Collections,
  FrmBase, CodeQualityAnalyzer, CodeQualityCore, ScannedLines, ToolsAPI;

type
  /// <summary>Singleton results form for the Code Quality Analyser.</summary>
  TFormCodeQualityAnalyzer = class( TFormBase )
    /// <summary>Top toolbar panel.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom action-button panel.</summary>
    pnlBottom: TGridPanel;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Initiates a project-wide scan.</summary>
    btnScan: TBitBtn;
    /// <summary>Stops a running scan; shown only while one runs.</summary>
    btnCancelScan: TBitBtn;
    /// <summary>List view displaying issues.</summary>
    ListView: TListView;
    /// <summary>Status text shown while scanning.</summary>
    lblProgress: TLabel;
    /// <summary>Context menu for the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Copies the selected (or all) issues to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Navigates the IDE to the selected issue.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports all visible issues to CSV.</summary>
    btnExport: TBitBtn;
    /// <summary>File-save dialog used by <see cref="btnExport"/>.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Result summary text.</summary>
    lblSummary: TLabel;
    /// <summary>Filter combo for the issue category.</summary>
    cboCategory: TComboBox;
    /// <summary>Label for <see cref="cboCategory"/>.</summary>
    lblCategory: TLabel;
    /// <summary>Filter combo for severity.</summary>
    cboSeverity: TComboBox;
    /// <summary>Label for <see cref="cboSeverity"/>.</summary>
    lblSeverity: TLabel;
    /// <summary>OnClick handler for <see cref="btnClose"/>.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>OnClick handler for <see cref="btnScan"/> — runs a project scan.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Asks the running scan to stop at the next unit.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCancelScanClick( Sender: TObject );
    /// <summary>Initialises sort state and populates the filter combos.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Clears the result set and the filters and hides labels when the form closes; while a scan runs it only
    /// stops that and hides the form.</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="Action">Set to caHide while a scan runs.</param>
    procedure FormClose( Sender: TObject; var Action: TCloseAction );
    /// <summary>Clears the singleton reference when the form is destroyed.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Opens the file referenced by the double-clicked row.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Context-menu handler that copies issue data to the clipboard.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>Context-menu handler that opens the source file at the issue line.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Exports the visible issues to a CSV file.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Cycles the sort direction when a column header is clicked.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <param name="Column">The column whose header was clicked.</param>
    procedure ListViewColumnClick( Sender: TObject; Column: TListColumn );
    /// <summary>Supplies the text of a row as it comes into view: the list holds no rows of its own, because adding
    /// thousands of them kept the IDE busy for many seconds.</summary>
    /// <param name="Sender">The list view.</param>
    /// <param name="Item">The row to fill.</param>
    procedure ListViewData( Sender: TObject; Item: TListItem );
    /// <summary>Finds the unit whose name starts with the letters typed in the list, which a virtual list cannot do
    /// by itself.</summary>
    /// <param name="Sender">The list view.</param>
    /// <param name="Find">What is searched for; only text is answered.</param>
    /// <param name="FindString">The letters typed.</param>
    /// <param name="FindPosition">For a search by position; not used.</param>
    /// <param name="FindData">For a search by data; not used.</param>
    /// <param name="StartIndex">The row to begin at.</param>
    /// <param name="Direction">For a search by position; not used.</param>
    /// <param name="Wrap">True goes on at the first row after the last one.</param>
    /// <param name="Index">Receives the row found, or -1.</param>
    procedure ListViewDataFind( Sender: TObject; Find: TItemFind; const FindString: string; const FindPosition: TPoint;
      FindData: TCustomData; StartIndex: Integer; Direction: TSearchDirection; Wrap: Boolean; var Index: Integer );
    /// <summary>Re-applies filters when the category combo changes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure cboCategoryChange( Sender: TObject );
    /// <summary>Re-applies filters when the severity combo changes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure cboSeverityChange( Sender: TObject );
  private
    /// <summary>Latest scan results.</summary>
    FResults: TArray<TCodeQualityIssue>;
    /// <summary>The lines of the units the last scan read.</summary>
    FLines: TScannedLines;
    /// <summary>The rows shown, as indexes in <see cref="FResults"/>.</summary>
    FRows: TArray<Integer>;
    /// <summary>The project whose results are shown, for the summary; empty when the last scan was cancelled.</summary>
    FProjectName: string;
    /// <summary>Its files that could not be read.</summary>
    FUnread: TArray<string>;
    /// <summary>Index of the column currently being sorted; -1 until a header is clicked.</summary>
    FSortColumn: Integer;
    /// <summary>Sort direction flag.</summary>
    FSortAscending: Boolean;
    /// <summary>True while a scan runs; the scan pumps messages, so the form may not be freed or cleared.</summary>
    FScanning: Boolean;
    /// <summary>Set by Cancel Scan; the running scan stops at the next unit.</summary>
    FCancelRequested: Boolean;
    /// <summary>Empties the list, takes over new results and shows them through <see cref="ApplyFilters"/>.</summary>
    /// <param name="AResults">The issues to show; nil for none.</param>
    procedure PopulateList( const AResults: TArray<TCodeQualityIssue> );
    /// <summary>Opens the file/line of the currently selected list item in the IDE.</summary>
    procedure OpenSelectedFile;
    /// <summary>Re-renders the list view from <see cref="FResults"/> using the active filters and sort column.</summary>
    procedure ApplyFilters;
    /// <summary>Sorts <see cref="FRows"/> by the chosen column and shows them, with nothing selected.</summary>
    /// <remarks>Set <c>ListView.Items.Count</c> to 0 before changing <see cref="FRows"/> or <see cref="FResults"/>:
    /// the list can ask for a row of the old count at any time, and the selection belongs to row numbers.</remarks>
    procedure ShowRows;
    /// <summary>The cells of one row, in column order.</summary>
    /// <param name="Row">The row number in the list.</param>
    /// <returns>Its six cells.</returns>
    function RowCells( Row: Integer ): TArray<string>;
  public
    /// <summary>Displays the singleton form, creating it if required.</summary>
    /// <returns><c>True</c> when the form was shown.</returns>
    class function Execute: Boolean;
    /// <summary>Frees the singleton form, if open, so it cannot outlive the plugin on unload.</summary>
    class procedure CloseInstance;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, IdeUnitSource, ProjectSources, CsvFormat, DeadCodeCore;

var
  FormCodeQualityAnalyzerInstance: TFormCodeQualityAnalyzer = nil;

class function TFormCodeQualityAnalyzer.Execute: Boolean;
begin
  // Use singleton pattern - create once, reuse on subsequent calls
  if FormCodeQualityAnalyzerInstance = nil then
    FormCodeQualityAnalyzerInstance := TFormCodeQualityAnalyzer.Create( Application );

  FormCodeQualityAnalyzerInstance.ShowInFront;
  Result            := True;
end;

class procedure TFormCodeQualityAnalyzer.CloseInstance;
begin
  if FormCodeQualityAnalyzerInstance = nil then
    Exit;

  var oForm         := FormCodeQualityAnalyzerInstance;
  FormCodeQualityAnalyzerInstance := nil;

  if oForm.FScanning then
  begin
    // The scan is still on the stack ( this call arrived through its message pump ): freeing the form now would
    // free it under the scan.  Stop the scan and let btnScanClick release the form, as the Dead Code form does.
    oForm.FCancelRequested := True;
    oForm.Hide;
  end
  else
    oForm.Free;
end;

procedure TFormCodeQualityAnalyzer.btnCancelScanClick( Sender: TObject );
begin
  FCancelRequested  := True;
end;

procedure TFormCodeQualityAnalyzer.FormCreate( Sender: TObject );
begin
  FLines            := TScannedLines.Create;
  FSortColumn       := -1;
  FSortAscending    := True;

  // Populate category filter
  cboCategory.Items.Clear;
  cboCategory.Items.Add( cAllIssues );
  cboCategory.Items.Add( 'Magic Number' );
  cboCategory.Items.Add( 'Hardcoded String' );
  cboCategory.Items.Add( 'Commented Code' );
  cboCategory.Items.Add( 'Empty Except' );
  cboCategory.Items.Add( 'Catch-All Exception' );
  cboCategory.Items.Add( 'Missing Try/Finally' );
  cboCategory.ItemIndex := 0;

  // Populate severity filter
  cboSeverity.Items.Clear;
  cboSeverity.Items.Add( cAllIssues );
  cboSeverity.Items.Add( 'Info' );
  cboSeverity.Items.Add( 'Warning' );
  cboSeverity.ItemIndex := 0;
end;

procedure TFormCodeQualityAnalyzer.FormClose( Sender: TObject; var Action: TCloseAction );
begin
  // The form is kept for the next time, which starts with every result shown, as in the other windows.
  cboCategory.ItemIndex := 0;
  cboSeverity.ItemIndex := 0;
  // The scan pumps messages: closing now would clear the list under it.
  if FScanning then
  begin
    // Stop the scan.  The form is kept for the next time, as after any close.
    FCancelRequested := True;
    Action          := caHide;
    Exit;
  end;
  // Clear results when dialog is closed
  PopulateList( nil );
  lblSummary.Visible := False;
  lblProgress.Visible := False;
end;

procedure TFormCodeQualityAnalyzer.FormDestroy( Sender: TObject );
begin
  FLines.Free;
  // Clear singleton reference when form is destroyed
  if FormCodeQualityAnalyzerInstance = Self then
    FormCodeQualityAnalyzerInstance := nil;
end;

procedure TFormCodeQualityAnalyzer.btnCloseClick( Sender: TObject );
begin
  Close;
end;

procedure TFormCodeQualityAnalyzer.btnScanClick( Sender: TObject );
var
  Project           : IOTAProject;
  J                 : Integer;
  Source            : UTF8String;
  UnitResults       : TArray<TCodeQualityIssue>;
  AllResults        : TList<TCodeQualityIssue>;
  ProjectName       : string;
  Unread            : TArray<string>;
  ProjectTypes      : TDeclaredTypes;
  LibraryTypes      : TDeclaredTypes;
  Contents          : TDictionary<string, UTF8String>;
  SourceDirs, ScopeNames: TArray<string>;
  Identity          : IInterface;

  /// <summary>Shows how far the scan is, lets the window answer, and ends the scan when it has to.</summary>
  /// <param name="AProgress">The progress text.</param>
  /// <returns>False on Cancel Scan, when the IDE is closing ( the pump swallowed its WM_QUIT ), and when the scanned
  /// project was closed or another made active; the window then says so.</returns>
  function GoOn( const AProgress: string ): Boolean;
  begin
    Result          := not ( FCancelRequested or Application.Terminated or ( not IsActiveProject( Identity ) ) );
    if Result then
    begin
      lblProgress.Caption := AProgress;
      Application.ProcessMessages;
    end
    else
    begin
      FProjectName  := '';
      PopulateList( nil );
      lblProgress.Visible := False;
      lblSummary.Caption := 'Scan cancelled.';
      lblSummary.Hint := '';
      lblSummary.Visible := True;
    end;
  end;

begin
  Project           := GetActiveProject;
  if Project = nil then
  begin
    ShowMessage( 'No active project.' );
    Exit;
  end;

  if CodeQualityAnalyzerPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormCodeQualityAnalyzer: no CodeQualityAnalyzerPlugin to take the options from' );

  ProjectName       := ExtractFileName( Project.FileName );

  { The file list and the project's identity are taken now, before the first message pump: the
    project can change or close while the scan runs. }
  Identity          := ProjectIdentity( Project );
  var Files         := GetProjectCodeFiles( Project, [ '.pas', '.pp' ] );
  if CodeQualityAnalyzerPlugin.CheckMissingTryFinally then
  begin
    SourceDirs      := ProjectSourceDirs( Project );
    ScopeNames      := ProjectScopeNames( Project );
  end;

  ProjectTypes      := nil;
  LibraryTypes      := nil;
  Contents          := nil;
  AllResults        := TList<TCodeQualityIssue>.Create;
  try
    ProjectTypes    := TDeclaredTypes.Create;
    LibraryTypes    := TDeclaredTypes.Create;
    Contents        := TDictionary<string, UTF8String>.Create;
    Screen.Cursor   := crHourGlass;
    btnScan.Visible := False;
    btnCancelScan.Visible := True;
    FCancelRequested := False;
    FScanning       := True;
    FLines.Clear;
    try
      lblProgress.Caption := 'Scanning ' + ProjectName + '...';
      lblProgress.Visible := True;
      lblSummary.Visible := False;
      Application.ProcessMessages;

      // First the types of every unit: a unit can create a record that a later one declares.  A file that cannot be read
      // is named by the second pass.  Then those of the units outside the project that it uses; one whose source is not
      // found or cannot be read leaves its types unknown.
      if CodeQualityAnalyzerPlugin.CheckMissingTryFinally then
      begin
        for var sFile in Files do
        begin
          if not GoOn( 'Reading types: ' + ExtractFileName( sFile ) ) then
            Exit;
          if TryReadSource( sFile, Source ) then
          begin
            ProjectTypes.Add( Source );
            Contents.AddOrSetValue( sFile, Source );
          end;
        end;
        for var sFile in FindUsedSearchPathUnits( Contents, SourceDirs, ScopeNames ) do
        begin
          if not GoOn( 'Reading library types: ' + ExtractFileName( sFile ) ) then
            Exit;
          if TryReadSource( sFile, Source ) then
            LibraryTypes.Add( Source, True );
        end;
        Contents.Clear;
      end;

      Unread        := nil;
      for var sFile in Files do
      begin
        if not GoOn( 'Scanning: ' + ExtractFileName( sFile ) ) then
          Exit;

        // The editor buffer of an open unit, otherwise the file on disk ( decoded as the IDE decodes it ); a scan never
        // opens a module.  An empty unit was read: it has nothing to report.
        if not TryReadSource( sFile, Source ) then
          Unread    := Unread + [ sFile ]
        else if Source <> '' then
        begin
          FLines.Remember( sFile, Source );
          UnitResults := TCodeQualityAnalyzerPlugin.AnalyzeUnit( Source, sFile,
            CodeQualityAnalyzerPlugin, ProjectTypes, LibraryTypes );
          for J := 0 to Length( UnitResults ) - 1 do
            AllResults.Add( UnitResults[ J ] );
        end;
      end;

      FProjectName  := ProjectName;
      FUnread       := Unread;
      PopulateList( AllResults.ToArray );

      lblProgress.Visible := False;
      lblSummary.Visible := True;
    finally
      FScanning     := False;
      btnCancelScan.Visible := False;
      btnScan.Visible := True;
      Screen.Cursor := crDefault;
    end;
  finally
    AllResults.Free;
    Contents.Free;
    LibraryTypes.Free;
    ProjectTypes.Free;
    // CloseInstance arrived during the scan: the form is no longer the singleton and must go.
    if FormCodeQualityAnalyzerInstance <> Self then
      Release;
  end;
end;

procedure TFormCodeQualityAnalyzer.PopulateList( const AResults: TArray<TCodeQualityIssue> );
begin
  ListView.Items.Count := 0;
  FResults          := AResults;
  ApplyFilters;
end;

procedure TFormCodeQualityAnalyzer.ApplyFilters;
begin
  ListView.Items.Count := 0;
  FRows             := FilterIssues( FResults, cboCategory.Text, cboSeverity.Text );
  ShowRows;

  if FProjectName <> '' then // else the line says the scan was cancelled
    lblSummary.Caption := IssueSummary( Length( FRows ), Length( FResults ),
      ( cboCategory.Text <> cAllIssues ) or ( cboSeverity.Text <> cAllIssues ), FProjectName, FUnread );
  lblSummary.Hint   := lblSummary.Caption; // whole, where the line is too short for the names in it
end;

procedure TFormCodeQualityAnalyzer.ShowRows;
begin
  ListView.Items.Count := 0;
  if FSortColumn >= 0 then
    SortIssues( FResults, FRows, FSortColumn, FSortAscending );
  ListView.Items.Count := Length( FRows );
  ListView.Invalidate;
end;

procedure TFormCodeQualityAnalyzer.ListViewData( Sender: TObject; Item: TListItem );
begin
  var Cells         := RowCells( Item.Index );
  Item.Caption      := Cells[ 0 ];
  for var I := 1 to High( Cells ) do
    Item.SubItems.Add( Cells[ I ] );
end;

procedure TFormCodeQualityAnalyzer.ListViewDataFind( Sender: TObject; Find: TItemFind; const FindString: string;
  const FindPosition: TPoint; FindData: TCustomData; StartIndex: Integer; Direction: TSearchDirection; Wrap: Boolean;
  var Index: Integer );
begin
  Index             := -1;
  if Find in [ ifPartialString, ifExactString ] then
    Index           := FindIssueRow( FResults, FRows, FindString, StartIndex, Wrap );
end;

function TFormCodeQualityAnalyzer.RowCells( Row: Integer ): TArray<string>;
begin
  SetLength( Result, cIssueColumnCount );
  for var I := 0 to High( Result ) do
    Result[ I ]     := IssueCell( FResults[ FRows[ Row ] ], I );
end;

procedure TFormCodeQualityAnalyzer.cboCategoryChange( Sender: TObject );
begin
  ApplyFilters;
end;

procedure TFormCodeQualityAnalyzer.cboSeverityChange( Sender: TObject );
begin
  ApplyFilters;
end;

procedure TFormCodeQualityAnalyzer.ListViewColumnClick( Sender: TObject;
  Column: TListColumn );
begin
  if FSortColumn = Column.Index then
    FSortAscending  := not FSortAscending
  else
  begin
    FSortColumn     := Column.Index;
    FSortAscending  := True;
  end;
  ShowRows;
end;

procedure TFormCodeQualityAnalyzer.ListViewDblClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormCodeQualityAnalyzer.OpenSelectedFile;
begin
  if ListView.ItemIndex < 0 then
    Exit;

  var Issue         := FResults[ FRows[ ListView.ItemIndex ] ];
  OpenScannedLine( FLines, Issue.FileName, Issue.Line, 1 );
end;

procedure TFormCodeQualityAnalyzer.mnuOpenFileClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormCodeQualityAnalyzer.mnuCopyToClipboardClick( Sender: TObject );
var
  SL                : TStringList;
begin
  SL                := TStringList.Create;
  try
    SL.Add( TsvRow( [ 'Unit', 'Line', 'Category', 'Severity', 'Description', 'File' ] ) );

    var bAll        := ListView.SelCount = 0;
    for var I := 0 to High( FRows ) do
      if bAll or ListView.Items[ I ].Selected then
        SL.Add( TsvRow( RowCells( I ) ) );

    CopyTextToClipboard( SL.Text );
  finally
    SL.Free;
  end;
end;

procedure TFormCodeQualityAnalyzer.btnExportClick( Sender: TObject );
var
  SL                : TStringList;
begin
  if FRows = nil then
  begin
    ShowMessage( 'No data to export.' );
    Exit;
  end;

  if SaveDialog.Execute then
  begin
    SL              := TStringList.Create;
    try
      SL.Add( 'Unit,Line,Category,Severity,Description,File' );

      for var I := 0 to High( FRows ) do
        SL.Add( CsvRow( RowCells( I ) ) );

      try
        SaveCsvFile( SaveDialog.FileName, SL );
        ShowMessage( Format( 'Exported %d items to %s', [ Length( FRows ), SaveDialog.FileName ] ) );
      except
        on E: EStreamError do
          ShowMessage( 'Error saving file: ' + E.Message );
      end;
    finally
      SL.Free;
    end;
  end;
end;

end.

