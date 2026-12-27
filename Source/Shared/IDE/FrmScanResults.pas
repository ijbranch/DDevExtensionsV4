{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmScanResults;

/// <summary>
/// Common ancestor of the code-analysis result windows ( Dead Code, Unreachable Code, Unused Unit, Empty Event
/// Handler, TODO/FIXME, DFM/PAS ): one window per class, a scan that can be cancelled and during which the window
/// cannot be freed, a list that keeps its sort order when it is refilled, and the copy and CSV export of its rows.
/// </summary>
/// <remarks>
/// Its form file holds no controls; it is there because the IDE opens a window in its form designer only when every
/// ancestor has one.  Each window streams its own controls and hands them over with <c>AttachControls</c>, so no
/// published name of a window's form file depends on this class.  It does not use the ToolsAPI, so it is
/// unit-testable outside the IDE.
/// </remarks>

{$I ..\..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.Buttons, Vcl.ComCtrls,
  FrmBase, ScannedLines;

type
  /// <summary>Base class of a window that scans the project and lists what it found.</summary>
  TFormScanResults = class( TFormBase )
  private
    /// <summary>Starts a scan; see <see cref="AttachControls"/>.</summary>
    FScanButton: TBitBtn;
    /// <summary>Stops a scan; nil when the Scan button does it.</summary>
    FCancelButton: TBitBtn;
    /// <summary>The result list.</summary>
    FList: TListView;
    /// <summary>Names the file being scanned.</summary>
    FProgressLabel: TLabel;
    /// <summary>Holds the outcome of a scan; nil when the progress label shows it.</summary>
    FSummaryLabel: TLabel;
    /// <summary>The lines of the units the last scan read.</summary>
    FLines: TScannedLines;
    /// <summary>The columns sorted as numbers.</summary>
    FNumericColumns: TArray<Integer>;
    /// <summary>Caption of the Scan button, restored when a scan ends.</summary>
    FScanCaption: string;
    /// <summary>True while a scan is on the stack: the window must not be freed.</summary>
    FScanning: Boolean;
    /// <summary>Set to stop the running scan at its next step.</summary>
    FCancelRequested: Boolean;
    /// <summary>True when the window is on its way out, so it is no longer the one to show.</summary>
    FDisowned: Boolean;
    /// <summary>The column the list is sorted by; -1 while it is in scan order.</summary>
    FSortColumn: Integer;
    /// <summary>Sort direction.</summary>
    FSortAscending: Boolean;
    /// <summary>The open window of this class.</summary>
    /// <returns>The window, or nil when there is none.</returns>
    class function FindInstance: TFormScanResults;
    /// <summary>Sorts by the clicked column, or turns the order round when the list is sorted by it already.</summary>
    /// <param name="Sender">The list.</param>
    /// <param name="Column">The column whose heading was clicked.</param>
    procedure ListColumnClick( Sender: TObject; Column: TListColumn );
    /// <summary>Compares two rows in the sort column and direction.</summary>
    /// <param name="Sender">The list.</param>
    /// <param name="Item1">The first row.</param>
    /// <param name="Item2">The second row.</param>
    /// <param name="Data">Not used.</param>
    /// <param name="Compare">Receives a negative, zero or positive value.</param>
    procedure ListCompare( Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer );
  protected
    /// <summary>The lines of the units the last scan read; the scan adds each unit, and a result is opened by them.</summary>
    property Lines: TScannedLines read FLines;
    /// <summary>Stops a running scan, which frees the window when it ends; otherwise the window is freed, unless its OnClose handler asks for
    /// something else.</summary>
    /// <param name="Action">Receives what closing does.</param>
    procedure DoClose( var Action: TCloseAction ); override;
    /// <summary>Hands the window's controls over.  Call it from OnCreate.</summary>
    /// <param name="ScanButton">Starts a scan.  With no CancelButton it reads Cancel while one runs.</param>
    /// <param name="CancelButton">Takes the Scan button's place while a scan runs; may be nil.</param>
    /// <param name="List">The result list.</param>
    /// <param name="ProgressLabel">Names the file being scanned.</param>
    /// <param name="SummaryLabel">Holds the outcome; hidden while a scan runs, as the progress label is when none does.
    /// Nil when the progress label shows the outcome too.</param>
    /// <param name="NumericColumns">The columns to sort as numbers.</param>
    procedure AttachControls( ScanButton, CancelButton: TBitBtn; List: TListView; ProgressLabel, SummaryLabel: TLabel;
      const NumericColumns: array of Integer );
    /// <summary>Asks a running scan to stop.</summary>
    /// <returns>False when no scan is running.</returns>
    function CancelRunningScan: Boolean;
    /// <summary>Puts the window into its scanning state.  It pumps no messages, so the project is still the one the
    /// caller asked the IDE for.  Follow it with a try..finally that calls <see cref="EndScan"/>.</summary>
    /// <param name="Step">Text for the progress label.</param>
    procedure BeginScan( const Step: string );
    /// <summary>Takes the window out of its scanning state, and releases it when it was closed for good meanwhile.</summary>
    procedure EndScan;
    /// <summary>Progress callback of a scan: shows the step, pumps messages and reports a requested cancel.</summary>
    /// <param name="Step">Text describing the current step.</param>
    /// <param name="Cancel">Set to True when the scan must stop.</param>
    procedure ScanProgress( const Step: string; var Cancel: Boolean );
    /// <summary>Shows the outcome of a scan.</summary>
    /// <param name="Text">The text.</param>
    procedure ShowSummary( const Text: string );
    /// <summary>Replaces the rows of the list, keeping the order the user sorted it in.</summary>
    /// <param name="AddRows">Adds the rows.</param>
    procedure FillList( const AddRows: TProc );
    /// <summary>Compares two cells of a column: as numbers in a numeric column, else as text, case ignored.</summary>
    /// <param name="Column">The column.</param>
    /// <param name="Cell1">The first row's cell.</param>
    /// <param name="Cell2">The second row's cell.</param>
    /// <returns>A negative, zero or positive value, for ascending order.</returns>
    function CompareCells( Column: Integer; const Cell1, Cell2: string ): Integer; virtual;
    /// <summary>The cells of a row that is exported.</summary>
    /// <param name="Item">The row.</param>
    /// <param name="Count">The number of cells wanted.</param>
    /// <returns>The first Count cells of the row; a window overrides it to export more than it shows.</returns>
    function ExportCells( Item: TListItem; Count: Integer ): TArray<string>; virtual;
    /// <summary>The selected rows ( all of them when none is selected ) as tab-separated text.</summary>
    /// <param name="Headings">The column headings; as many cells of each row are taken.</param>
    /// <returns>The heading row and the rows.</returns>
    function RowsAsText( const Headings: array of string ): string;
    /// <summary>The rows shown, in the order shown, as the lines of a CSV file.</summary>
    /// <param name="Headings">The column headings.</param>
    /// <param name="Rows">Receives the heading row and the rows.</param>
    procedure GetCsvRows( const Headings: array of string; Rows: TStrings );
    /// <summary>Asks for a file and exports the rows shown to it, telling the user how it went.  The dialog asks before it
    /// replaces a file.</summary>
    /// <param name="Dialog">The window's save dialog.</param>
    /// <param name="Headings">The column headings.</param>
    procedure ExportRows( Dialog: TSaveDialog; const Headings: array of string );
  public
    /// <summary>Runs after Create and after CreateNew, neither of which calls the other; before OnCreate.</summary>
    procedure AfterConstruction; override;
    /// <summary>Frees the window.</summary>
    destructor Destroy; override;
    /// <summary>Shows the window of this class, creating it when there is none and restoring it when it is minimised.
    /// </summary>
    class procedure Execute;
    /// <summary>
    /// Frees the window of this class, if open, so it cannot outlive the plug-in on unload.
    /// It covers an unload outside a scan.  An unload reached through a running scan's own message
    /// pump cannot be made safe here: the scan is cancelled and the window hidden, and the window is
    /// released when the scan unwinds - safe only while the plug-in's code is still loaded.
    /// </summary>
    class procedure CloseInstance;
  end;

/// <summary>A cell of a list row.</summary>
/// <param name="Item">The row.</param>
/// <param name="Column">The column; 0 is the caption.</param>
/// <returns>Its text; empty when the row has no such cell.</returns>
function ListCell( Item: TListItem; Column: Integer ): string;

implementation

uses
  CsvFormat;

{$R *.dfm}

function ListCell( Item: TListItem; Column: Integer ): string;
begin
  if Column = 0 then
    Result          := Item.Caption
  else if Column <= Item.SubItems.Count then
    Result          := Item.SubItems[ Column - 1 ]
  else
    Result          := '';
end;

procedure TFormScanResults.AfterConstruction;
begin
  FLines            := TScannedLines.Create;
  inherited AfterConstruction;
end;

destructor TFormScanResults.Destroy;
begin
  inherited Destroy;
  FLines.Free;
end;

class function TFormScanResults.FindInstance: TFormScanResults;
begin
  for var i := 0 to Screen.CustomFormCount - 1 do
    if Screen.CustomForms[ i ].ClassType = Self then
    begin
      Result        := TFormScanResults( Screen.CustomForms[ i ] );
      if not Result.FDisowned then
        Exit;
    end;
  Result            := nil;
end;

class procedure TFormScanResults.Execute;
begin
  var oForm         := FindInstance;
  if oForm = nil then
    oForm           := Create( Application );
  oForm.ShowInFront; // not modal: the IDE stays usable while the list is open
end;

class procedure TFormScanResults.CloseInstance;
begin
  var oForm         := FindInstance;
  if oForm = nil then
    Exit;

  if oForm.FScanning then
  begin
    // The scan is still on the stack ( this call arrived through its message pump ): freeing the window now would
    // free its state under it.  Stop the scan and let EndScan release the window.
    oForm.FDisowned := True;
    oForm.FCancelRequested := True;
    oForm.Hide;
  end
  else
    oForm.Free;
end;

procedure TFormScanResults.DoClose( var Action: TCloseAction );
begin
  // The scan pumps messages, so a close can arrive while it is on the stack.
  if FScanning then
  begin
    // Stop the scan and let EndScan release the window, as CloseInstance does.
    FDisowned       := True;
    FCancelRequested := True;
    Action          := caHide;
    Exit;
  end;

  Action            := caFree;
  inherited DoClose( Action );
  FDisowned         := Action = caFree;
end;

procedure TFormScanResults.AttachControls( ScanButton, CancelButton: TBitBtn; List: TListView; ProgressLabel,
  SummaryLabel: TLabel; const NumericColumns: array of Integer );
begin
  FScanButton       := ScanButton;
  FCancelButton     := CancelButton;
  FList             := List;
  FProgressLabel    := ProgressLabel;
  FSummaryLabel     := SummaryLabel;
  for var iColumn in NumericColumns do
    FNumericColumns := FNumericColumns + [ iColumn ];
  FScanCaption      := ScanButton.Caption;
  FSortColumn       := -1;
  FSortAscending    := True;
  List.OnColumnClick := ListColumnClick;
  List.OnCompare    := ListCompare;
end;

function TFormScanResults.CancelRunningScan: Boolean;
begin
  Result            := FScanning;
  if Result then
    FCancelRequested := True;
end;

procedure TFormScanResults.BeginScan( const Step: string );
begin
  FScanning         := True;
  FCancelRequested  := False;
  FLines.Clear;
  Screen.Cursor     := crHourGlass;
  if FCancelButton <> nil then
  begin
    FScanButton.Visible := False;
    FCancelButton.Visible := True;
  end
  else
    FScanButton.Caption := '&Cancel';
  FList.Selected    := nil; // it names a row of the last result
  if FSummaryLabel <> nil then
    FSummaryLabel.Visible := False;
  FProgressLabel.Caption := Step;
  FProgressLabel.Hint := '';
  FProgressLabel.Visible := True;
  FProgressLabel.Update;
end;

procedure TFormScanResults.EndScan;
begin
  FScanning         := False;
  Screen.Cursor     := crDefault;
  if FCancelButton <> nil then
  begin
    FCancelButton.Visible := False;
    FScanButton.Visible := True;
  end
  else
    FScanButton.Caption := FScanCaption;
  if FSummaryLabel <> nil then
    FProgressLabel.Visible := False;

  if FDisowned then
    Release; // CloseInstance arrived during the scan
end;

procedure TFormScanResults.ScanProgress( const Step: string; var Cancel: Boolean );
begin
  FProgressLabel.Caption := Step;
  Application.ProcessMessages;
  Cancel            := FCancelRequested;
end;

procedure TFormScanResults.ShowSummary( const Text: string );
begin
  if FSummaryLabel = nil then
  begin
    FProgressLabel.Caption := Text;
    FProgressLabel.Hint := Text;
  end
  else
  begin
    FSummaryLabel.Caption := Text;
    FSummaryLabel.Hint := Text; // whole, where the line is too short for the names in it
    FProgressLabel.Visible := False;
    FSummaryLabel.Visible := True;
  end;
end;

procedure TFormScanResults.FillList( const AddRows: TProc );
begin
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    AddRows( );
    if FSortColumn >= 0 then
      FList.AlphaSort;
  finally
    FList.Items.EndUpdate;
  end;
end;

procedure TFormScanResults.ListColumnClick( Sender: TObject; Column: TListColumn );
begin
  FSortAscending    := ( FSortColumn <> Column.Index ) or ( not FSortAscending );
  FSortColumn       := Column.Index;
  FList.AlphaSort;
end;

procedure TFormScanResults.ListCompare( Sender: TObject; Item1, Item2: TListItem; Data: Integer; var Compare: Integer );
begin
  Compare           := CompareCells( FSortColumn, ListCell( Item1, FSortColumn ), ListCell( Item2, FSortColumn ) );
  if not FSortAscending then
    Compare         := -Compare;
end;

function TFormScanResults.CompareCells( Column: Integer; const Cell1, Cell2: string ): Integer;
begin
  for var iColumn in FNumericColumns do
    if iColumn = Column then
      Exit( StrToIntDef( Cell1, 0 ) - StrToIntDef( Cell2, 0 ) ); // "-" stands for no line
  Result            := CompareText( Cell1, Cell2 );
end;

function TFormScanResults.ExportCells( Item: TListItem; Count: Integer ): TArray<string>;
begin
  SetLength( Result, Count );
  for var i := 0 to Count - 1 do
    Result[ i ]     := ListCell( Item, i );
end;

function TFormScanResults.RowsAsText( const Headings: array of string ): string;
begin
  var oRows         := TStringList.Create;
  try
    oRows.Add( TsvRow( Headings ) );
    for var oItem in FList.Items do
      if oItem.Selected or ( FList.SelCount = 0 ) then
      begin
        var aCells: TArray<string>;
        SetLength( aCells, Length( Headings ) );
        for var i := 0 to High( aCells ) do
          aCells[ i ] := ListCell( oItem, i );
        oRows.Add( TsvRow( aCells ) );
      end;
    Result          := oRows.Text;
  finally
    oRows.Free;
  end;
end;

procedure TFormScanResults.GetCsvRows( const Headings: array of string; Rows: TStrings );
begin
  Rows.Add( string.Join( ',', Headings ) );
  for var oItem in FList.Items do
    Rows.Add( CsvRow( ExportCells( oItem, Length( Headings ) ) ) );
end;

procedure TFormScanResults.ExportRows( Dialog: TSaveDialog; const Headings: array of string );
begin
  if FList.Items.Count = 0 then
  begin
    ShowMessage( 'No data to export.' );
    Exit;
  end;

  Dialog.Options    := Dialog.Options + [ ofOverwritePrompt ];
  if not Dialog.Execute then
    Exit;

  var oRows         := TStringList.Create;
  try
    GetCsvRows( Headings, oRows );
    try
      SaveCsvFile( Dialog.FileName, oRows );
    except
      on E: EStreamError do
      begin
        ShowMessage( 'Error saving file: ' + E.Message );
        Exit;
      end;
    end;
    ShowMessage( Format( 'Exported %d items to %s', [ oRows.Count - 1, Dialog.FileName ] ) );
  finally
    oRows.Free;
  end;
end;

end.
