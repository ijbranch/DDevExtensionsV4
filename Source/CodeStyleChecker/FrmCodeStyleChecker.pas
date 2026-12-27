{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FrmCodeStyleChecker;

/// <summary>
/// Results window for the Code Style Checker. Triggers project-wide scans, displays the
/// violations in a sortable, filterable list view, and supports navigating to the offending
/// source line as well as copying or exporting the data.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.Buttons, System.Generics.Collections,
  System.Generics.Defaults, System.Types, FrmBase, CodeStyleChecker, CodeStyleCore, ToolsAPI;

type
  /// <summary>Singleton results form for the Code Style Checker.</summary>
  TFormCodeStyleChecker = class( TFormBase )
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
    /// <summary>List view displaying violations.</summary>
    ListView: TListView;
    /// <summary>Status text shown while a scan is in progress.</summary>
    lblProgress: TLabel;
    /// <summary>Context menu attached to the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Copies the selected (or all) violations to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Navigates the IDE editor to the selected violation.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports all visible violations to CSV.</summary>
    btnExport: TBitBtn;
    /// <summary>File-save dialog used by <see cref="btnExport"/>.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Result summary text displayed after a scan completes.</summary>
    lblSummary: TLabel;
    /// <summary>Filter combo for the violation category.</summary>
    cboCategory: TComboBox;
    /// <summary>Label for <see cref="cboCategory"/>.</summary>
    lblCategory: TLabel;
    /// <summary>Filter combo for individual rules.</summary>
    cboRule: TComboBox;
    /// <summary>Label for <see cref="cboRule"/>.</summary>
    lblRule: TLabel;
    /// <summary>Filter combo for severity.</summary>
    cboSeverity: TComboBox;
    /// <summary>Label for <see cref="cboSeverity"/>.</summary>
    lblSeverity: TLabel;
    /// <summary>OnClick handler for <see cref="btnClose"/>.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>OnClick handler for <see cref="btnScan"/> — runs a project scan.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Asks the running scan to stop at the next unit.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCancelScanClick( Sender: TObject );
    /// <summary>Releases the singleton instance when the form closes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <param name="Action">Set to caNone while a scan runs, which keeps the form open; otherwise caFree.</param>
    procedure FormClose( Sender: TObject; var Action: TCloseAction );
    /// <summary>Creates the checker engine and populates the filter combos.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Frees the checker engine.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Opens the file represented by the double-clicked row.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Context-menu handler that copies violation data to the clipboard.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>Context-menu handler that opens the source file at the violation line.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Exports the visible violations to a CSV file.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Cycles sort direction when a column header is clicked.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <param name="Column">The column whose header was clicked.</param>
    procedure ListViewColumnClick( Sender: TObject; Column: TListColumn );
    /// <summary>Supplies the text of a row as it comes into view: the list holds no rows of its own, because adding
    /// thousands of them at every change of a filter kept the IDE busy for seconds.</summary>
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
    /// <summary>Re-applies filters when the rule combo changes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure cboRuleChange( Sender: TObject );
    /// <summary>Re-applies filters when the severity combo changes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure cboSeverityChange( Sender: TObject );
  private
    /// <summary>Engine performing the analysis.</summary>
    FChecker: TStyleChecker;
    /// <summary>True while a project scan is running; the form may not be freed mid-scan (the scan pumps the
    /// message queue, so an unguarded close would free the form and FChecker underneath it).</summary>
    FScanning: Boolean;
    /// <summary>Set by Cancel Scan; the running scan stops at the next unit.</summary>
    FCancelRequested: Boolean;
    /// <summary>Latest scan results.</summary>
    FViolations: TArray<TStyleViolation>;
    /// <summary>The rows shown, as indexes in <see cref="FViolations"/>.</summary>
    FRows: TArray<Integer>;
    /// <summary>True while the list holds a finished scan, whose summary follows the filters.</summary>
    FScanFinished: Boolean;
    /// <summary>Index of the column currently being sorted; -1 until a header is clicked.</summary>
    FSortColumn: Integer;
    /// <summary>Sort direction flag.</summary>
    FSortAscending: Boolean;
    /// <summary>Empties the list, takes over new violations and shows those the filters let through.</summary>
    /// <param name="AViolations">The violations to show; nil for none.</param>
    procedure PopulateList( const AViolations: TArray<TStyleViolation> );
    /// <summary>Shows the violations the filters let through, in the chosen order, and the summary of a finished scan.</summary>
    procedure ApplyFilters;
    /// <summary>Sorts <see cref="FRows"/> by the chosen column and shows them, with nothing selected.</summary>
    /// <remarks>Set <c>ListView.Items.Count</c> to 0 before changing <see cref="FRows"/> or <see cref="FViolations"/>:
    /// the list can ask for a row of the old count at any time, and the selection belongs to row numbers.</remarks>
    procedure ShowRows;
    /// <summary>The cells of one row, in column order, then the unit's file.</summary>
    /// <param name="Row">The row number in the list.</param>
    /// <returns>Its eight cells.</returns>
    function RowCells( Row: Integer ): TArray<string>;
    /// <summary>Progress callback invoked by <see cref="TStyleChecker"/> between files.</summary>
    /// <param name="Sender">The TStyleChecker; its ProgressFileName names the file about to be checked.</param>
    procedure CheckerProgress( Sender: TObject );
    /// <summary>Opens the file/line of the currently selected list item in the IDE.</summary>
    procedure OpenSelectedFile;
  public
    /// <summary>Displays the singleton form, creating it if required.</summary>
    class procedure Execute;
    /// <summary>Frees the singleton form, if open, so it cannot outlive the plugin on unload.</summary>
    class procedure CloseInstance;
  end;

var
  /// <summary>Singleton form reference; <c>nil</c> when the form is not visible.</summary>
  FormInstance      : TFormCodeStyleChecker = nil;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, IdeUnitSource, ProjectSources, CsvFormat, ResultRows;

const
  /// <summary>Headings of the copied and exported rows: the columns shown, then the unit's file.</summary>
  CExportHeadings   : array[ 0..cViolationColumnCount - 1 ] of string = ( 'Unit', 'Category', 'Rule', 'Line', 'Expected', 'Actual',
    'Severity', 'File' );

class procedure TFormCodeStyleChecker.Execute;
begin

  // If already open, bring to front
  if FormInstance <> nil then
  begin
    FormInstance.ShowInFront;
    Exit;
  end;

  FormInstance      := TFormCodeStyleChecker.Create( Application );
  FormInstance.Show;

end;

class procedure TFormCodeStyleChecker.CloseInstance;
begin
  if FormInstance = nil then
    Exit;

  var oForm         := FormInstance;
  FormInstance := nil;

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

procedure TFormCodeStyleChecker.btnCancelScanClick( Sender: TObject );
begin

  FCancelRequested  := True;

end;

procedure TFormCodeStyleChecker.FormCreate( Sender: TObject );
begin

  FChecker          := TStyleChecker.Create;
  FSortColumn       := -1;
  FSortAscending    := True;

  // Set up category filter
  cboCategory.Items.Add( cAllViolations );
  cboCategory.Items.Add( 'NamingConvention' );
  cboCategory.Items.Add( 'AntiPattern' );
  cboCategory.ItemIndex := 0;

  // Set up rule filter - naming conventions
  cboRule.Items.Add( cAllViolations );
  cboRule.Items.Add( 'TypePrefix' );
  cboRule.Items.Add( 'InterfacePrefix' );
  cboRule.Items.Add( 'FieldPrefix' );
  cboRule.Items.Add( 'FieldTypePrefix' );
  cboRule.Items.Add( 'ExceptionPrefix' );
  cboRule.Items.Add( 'PointerPrefix' );
  cboRule.Items.Add( 'ParameterPrefix' );
  cboRule.Items.Add( 'VariablePrefix' );
  cboRule.Items.Add( 'UnitScopePrefix' );
  // Anti-pattern rules
  cboRule.Items.Add( 'EmptyFinally' );
  cboRule.Items.Add( 'NestedWith' );
  cboRule.Items.Add( 'DeepNesting' );
  cboRule.Items.Add( 'LongMethod' );
  cboRule.Items.Add( 'LongParamList' );
  cboRule.ItemIndex := 0;

  // Set up severity filter
  cboSeverity.Items.Add( cAllViolations );
  cboSeverity.Items.Add( 'Warning' );
  cboSeverity.Items.Add( 'Info' );
  cboSeverity.ItemIndex := 0;

end;

procedure TFormCodeStyleChecker.FormDestroy( Sender: TObject );
begin

  if FormInstance = Self then
    FormInstance    := nil; // freed by its owner rather than through Close / CloseInstance
  FChecker.Free;

end;

procedure TFormCodeStyleChecker.CheckerProgress( Sender: TObject );
begin

  if Sender is TStyleChecker then
    lblProgress.Caption := 'Checking: ' + TStyleChecker( Sender ).ProgressFileName;

  Application.ProcessMessages;

  // Stop on Cancel Scan, and when the IDE is closing: the pump above swallowed its WM_QUIT.
  if FCancelRequested or Application.Terminated then
    Abort;

end;

procedure TFormCodeStyleChecker.btnCloseClick( Sender: TObject );
begin

  Close;

end;

procedure TFormCodeStyleChecker.FormClose( Sender: TObject; var Action: TCloseAction );
begin

  // A scan pumps the message queue (ProcessMessages in CheckerProgress), so the
  // user can trigger a close mid-scan.
  if FScanning then
  begin
    // The scan is still on the stack: freeing the form now would free it under the scan.  Stop the scan and let it
    // release the form as it unwinds, as CloseInstance does.
    FCancelRequested := True;
    FormInstance := nil;
    Action          := caHide;
    Exit;
  end;

  FormInstance      := nil;
  Action            := caFree;

end;

procedure TFormCodeStyleChecker.btnScanClick( Sender: TObject );
var
  Project           : IOTAProject;
begin

  Project           := GetActiveProject;

  if Project = nil then
  begin
    ShowMessage( 'No active project.' );
    Exit;
  end;

  Screen.Cursor     := crHourGlass;
  btnScan.Visible   := False;
  btnCancelScan.Visible := True;
  FCancelRequested  := False;
  FScanning         := True;
  FScanFinished     := False;

  try
    lblProgress.Caption := 'Checking project...';
    lblProgress.Visible := True;
    lblSummary.Visible := False;
    Application.ProcessMessages;

    var rFound: TArray<TStyleViolation>;
    try
      FChecker.CheckProject( Project, rFound, CheckerProgress );
    except
      on EAbort do
      begin
        PopulateList( nil );
        lblProgress.Visible := False;
        lblSummary.Caption := 'Scan cancelled.';
        lblSummary.Visible := True;
        Exit;
      end;
    end;
    FScanFinished   := True;
    PopulateList( rFound );

    lblProgress.Visible := False;
    lblSummary.Visible := True;
    Screen.Cursor   := crDefault;
    ReportSkippedFiles( FChecker.SkippedFiles );
  finally
    FScanning       := False;
    btnCancelScan.Visible := False;
    btnScan.Visible := True;
    Screen.Cursor   := crDefault;
    // CloseInstance arrived during the scan: the form is no longer the singleton and must go.
    if FormInstance <> Self then
      Release;
  end;

end;

procedure TFormCodeStyleChecker.PopulateList( const AViolations: TArray<TStyleViolation> );
begin

  ListView.Items.Count := 0;
  FViolations       := AViolations;
  ApplyFilters;

end;

procedure TFormCodeStyleChecker.ApplyFilters;
begin

  ListView.Items.Count := 0;
  FRows             := FilterViolations( FViolations, cboCategory.Text, cboRule.Text, cboSeverity.Text );
  ShowRows;
  if FScanFinished then // else the line says the scan was cancelled
    lblSummary.Caption := FoundText( Length( FRows ), Length( FViolations ), ( cboCategory.ItemIndex > 0 ) or
      ( cboRule.ItemIndex > 0 ) or ( cboSeverity.ItemIndex > 0 ), 'style violations' );

end;

procedure TFormCodeStyleChecker.ShowRows;
begin

  ListView.Items.Count := 0;
  if FSortColumn >= 0 then
    SortViolations( FViolations, FRows, FSortColumn, FSortAscending );
  ListView.Items.Count := Length( FRows );
  ListView.Invalidate;

end;

function TFormCodeStyleChecker.RowCells( Row: Integer ): TArray<string>;
begin

  SetLength( Result, cViolationColumnCount );
  for var I := 0 to High( Result ) do
    Result[ I ]     := ViolationCell( FViolations[ FRows[ Row ] ], I );

end;

procedure TFormCodeStyleChecker.ListViewData( Sender: TObject; Item: TListItem );
begin

  var Cells         := RowCells( Item.Index );
  Item.Caption      := Cells[ 0 ];
  for var I := 1 to High( Cells ) do
    Item.SubItems.Add( Cells[ I ] );

end;

procedure TFormCodeStyleChecker.ListViewDataFind( Sender: TObject; Find: TItemFind; const FindString: string;
  const FindPosition: TPoint; FindData: TCustomData; StartIndex: Integer; Direction: TSearchDirection; Wrap: Boolean;
  var Index: Integer );
begin

  Index             := -1;
  if Find in [ ifPartialString, ifExactString ] then
    Index           := FindViolationRow( FViolations, FRows, FindString, StartIndex, Wrap );

end;

procedure TFormCodeStyleChecker.cboCategoryChange( Sender: TObject );
begin

  ApplyFilters;

end;

procedure TFormCodeStyleChecker.cboRuleChange( Sender: TObject );
begin

  ApplyFilters;

end;

procedure TFormCodeStyleChecker.cboSeverityChange( Sender: TObject );
begin

  ApplyFilters;

end;

procedure TFormCodeStyleChecker.ListViewColumnClick( Sender: TObject;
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

procedure TFormCodeStyleChecker.ListViewDblClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormCodeStyleChecker.OpenSelectedFile;
begin

  if ListView.ItemIndex < 0 then
    Exit;

  var Violation     := FViolations[ FRows[ ListView.ItemIndex ] ];

  // Synthetic violations (LongMethod, EmptyFinally) carry Column 0; the opener clamps it to 1.  The lexer's
  // column counts UTF-8 bytes with a tab as 1, so it is converted to the editor's column.
  OpenScannedLine( FChecker.Lines, Violation.FileName, Violation.Line, Violation.Column, True );

end;

procedure TFormCodeStyleChecker.mnuOpenFileClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormCodeStyleChecker.mnuCopyToClipboardClick( Sender: TObject );
var
  SL                : TStringList;
begin

  SL                := TStringList.Create;

  try
    SL.Add( TsvRow( CExportHeadings ) );

    var bAll        := ListView.SelCount = 0;
    for var I := 0 to High( FRows ) do
      if bAll or ListView.Items[ I ].Selected then
        SL.Add( TsvRow( RowCells( I ) ) );

    CopyTextToClipboard( SL.Text );
  finally
    SL.Free;
  end;

end;

procedure TFormCodeStyleChecker.btnExportClick( Sender: TObject );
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
      SL.Add( CsvRow( CExportHeadings ) );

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

