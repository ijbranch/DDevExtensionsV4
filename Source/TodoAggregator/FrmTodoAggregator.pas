{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FrmTodoAggregator;

/// <summary>
/// Modeless form that displays the aggregated TODO/FIXME results for the active project.
/// Provides category and priority filters, a sortable list view, double-click navigation
/// into the source editor, copy-to-clipboard and CSV export.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls,
  Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.Buttons, System.Generics.Collections, System.Generics.Defaults,
  FrmScanResults, TodoAggregator, TodoAggregatorCore;

type
  /// <summary>
  /// Singleton aggregator form created by TTodoAggregatorPlugin.ShowAggregator.
  /// </summary>
  TFormTodoAggregator = class( TFormScanResults )
    /// <summary>Top toolbar panel containing the scan button and filters.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom grid panel hosting Close and Export buttons.</summary>
    pnlBottom: TGridPanel;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Scans the active project for TODO comments.</summary>
    btnScan: TBitBtn;
    /// <summary>Stops a running scan; shown only while one runs.</summary>
    btnCancelScan: TBitBtn;
    /// <summary>List view that presents matched TODO items.</summary>
    ListView: TListView;
    /// <summary>Status label showing the file currently being scanned.</summary>
    lblProgress: TLabel;
    /// <summary>Popup menu attached to the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Menu item that copies selected (or all) rows to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Menu separator.</summary>
    N1: TMenuItem;
    /// <summary>Menu item that opens the selected source file at the TODO location.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports the visible rows to a CSV file.</summary>
    btnExport: TBitBtn;
    /// <summary>Save dialog used by the export action.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Summary label showing the total number of matches.</summary>
    lblSummary: TLabel;
    /// <summary>Combo box filtering by category (TODO, FIXME, ...).</summary>
    cboCategory: TComboBox;
    /// <summary>Label for the category combo box.</summary>
    lblCategory: TLabel;
    /// <summary>Combo box filtering by priority (High, Normal, Low).</summary>
    cboPriority: TComboBox;
    /// <summary>Label for the priority combo box.</summary>
    lblPriority: TLabel;
    /// <summary>OnClick handler for the Close button.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>OnClick handler for the Scan button; runs the project scanner and refreshes the list.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Asks the running scan to stop at the next unit.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCancelScanClick( Sender: TObject );
    /// <summary>OnCreate handler that initialises the scanner and filter combo boxes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    procedure FormCreate( Sender: TObject );
    /// <summary>OnDestroy handler that frees the scanner.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Double-click handler that opens the selected file in the IDE editor.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>OnClick handler for the copy-to-clipboard menu item.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>OnClick handler for the open-file menu item.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>OnClick handler for the Export button.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Refreshes the visible list when the category filter changes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure cboCategoryChange( Sender: TObject );
    /// <summary>Refreshes the visible list when the priority filter changes.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure cboPriorityChange( Sender: TObject );
  private
    /// <summary>Owned scanner that performs the TODO extraction.</summary>
    FScanner: TTodoScanner;
    /// <summary>Cached results from the last scan.</summary>
    FTodoItems: TArray<TTodoItem>;
    /// <summary>The files the last scan could not read.</summary>
    FUnread: TArray<string>;
    /// <summary>True while the list holds a finished scan, whose summary follows the filters.</summary>
    FScanFinished: Boolean;
    /// <summary>Refills the category filter from the scanner's configured patterns, keeping the selection
    /// when its pattern is still configured.</summary>
    procedure FillCategories;
    /// <summary>Rebuilds the list view from FTodoItems applying the active filters, and the summary of a finished scan.</summary>
    procedure PopulateList;
    /// <summary>Opens the source file referenced by the currently selected list row.</summary>
    procedure OpenSelectedFile;
    /// <summary>Returns True when an item satisfies both category and priority filters.</summary>
    /// <param name="Item">TODO item to test.</param>
    /// <returns>True when the item should be displayed.</returns>
    function PassesFilter( const Item: TTodoItem ): Boolean;
  protected
    /// <summary>Sorts the priority column High, Normal, Low; the others as the base form does.</summary>
    /// <param name="Column">The column.</param>
    /// <param name="Cell1">The first row's cell.</param>
    /// <param name="Cell2">The second row's cell.</param>
    /// <returns>A negative, zero or positive value, for ascending order.</returns>
    function CompareCells( Column: Integer; const Cell1, Cell2: string ): Integer; override;
  end;

implementation

{$R *.dfm}

uses
  System.Math, ToolsAPIHelpers, ProjectSources, IdeUnitSource, ResultRows;

const
  /// <summary>Headings of the copied and exported rows: the columns shown, then the unit's file ( a hidden cell ).</summary>
  CExportHeadings   : array[ 0..5 ] of string = ( 'Unit', 'Category', 'Priority', 'Line', 'Text', 'File' );

procedure TFormTodoAggregator.FillCategories;
begin
  { The configured patterns, not a fixed six: a custom tag must be selectable too. }
  var sSelected     := '';
  if cboCategory.ItemIndex > 0 then
    sSelected       := cboCategory.Items[ cboCategory.ItemIndex ];
  cboCategory.Items.BeginUpdate;
  try
    cboCategory.Items.Clear;
    cboCategory.Items.Add( '(All)' );
    for var sPattern in FScanner.PatternNames do
      cboCategory.Items.Add( sPattern );
  finally
    cboCategory.Items.EndUpdate;
  end;
  cboCategory.ItemIndex := Max( 0, cboCategory.Items.IndexOf( sSelected ) );
end;

procedure TFormTodoAggregator.FormCreate( Sender: TObject );
begin

  FScanner          := TTodoScanner.Create;
  AttachControls( btnScan, btnCancelScan, ListView, lblProgress, lblSummary, [ 3 ] );

  // Set up priority filter
  cboPriority.Items.Add( '(All)' );
  cboPriority.Items.Add( 'High' );
  cboPriority.Items.Add( 'Normal' );
  cboPriority.Items.Add( 'Low' );
  cboPriority.ItemIndex := 0;

  // Load patterns from plugin config
  if TodoAggregatorPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormTodoAggregator: no TodoAggregatorPlugin to take the patterns from' );
  FScanner.SetPatterns( TodoAggregatorPlugin.Patterns );
  FillCategories;

end;

procedure TFormTodoAggregator.FormDestroy( Sender: TObject );
begin

  FScanner.Free;

end;

procedure TFormTodoAggregator.btnCancelScanClick( Sender: TObject );
begin

  CancelRunningScan;

end;

procedure TFormTodoAggregator.btnCloseClick( Sender: TObject );
begin

  Close;

end;

procedure TFormTodoAggregator.btnScanClick( Sender: TObject );
begin

  var oProject      := ActiveProjectToScan;
  if oProject = nil then
    Exit;

  FScanFinished     := False;
  BeginScan( 'Scanning project...' );
  try
    // Re-apply patterns here, not just in FormCreate: the form stays open, so Options edits made
    // meanwhile must take effect.
    FScanner.SetPatterns( TodoAggregatorPlugin.Patterns ); // there since FormCreate
    FillCategories;

    FScanFinished   := ScanProjectTodos( FScanner, oProject, ScanProgress, Lines, FTodoItems, FUnread );
    PopulateList;
    if not FScanFinished then
      ShowSummary( 'Scan cancelled.' );
  finally
    EndScan;
  end;

end;

function TFormTodoAggregator.PassesFilter( const Item: TTodoItem ): Boolean;
var
  CategoryFilter, PriorityFilter: string;
begin

  Result            := True;

  // Check category filter
  if cboCategory.ItemIndex > 0 then
  begin
    CategoryFilter  := cboCategory.Items[ cboCategory.ItemIndex ];

    if not SameText( Item.Category, CategoryFilter ) then
      Result        := False;
  end;

  // Check priority filter
  if Result and ( cboPriority.ItemIndex > 0 ) then
  begin
    PriorityFilter  := cboPriority.Items[ cboPriority.ItemIndex ];

    if not SameText( Item.Priority, PriorityFilter ) then
      Result        := False;
  end;

end;

procedure TFormTodoAggregator.PopulateList;
begin

  FillList(
    procedure
    begin
      for var i := 0 to High( FTodoItems ) do
        if PassesFilter( FTodoItems[ i ] ) then
        begin
          var oItem := ListView.Items.Add;
          oItem.Caption := FTodoItems[ i ].UnitName;
          oItem.SubItems.Add( FTodoItems[ i ].Category );
          oItem.SubItems.Add( FTodoItems[ i ].Priority );
          oItem.SubItems.Add( IntToStr( FTodoItems[ i ].Line ) );
          oItem.SubItems.Add( FTodoItems[ i ].Text );
          oItem.SubItems.Add( FTodoItems[ i ].FileName ); // no column: for the copy and the export
          oItem.Data := Pointer( NativeInt( i ) );
        end;
    end );

  if not FScanFinished then
    Exit;
  var sSummary      := FoundText( ListView.Items.Count, Length( FTodoItems ),
    ( cboCategory.ItemIndex > 0 ) or ( cboPriority.ItemIndex > 0 ), 'TODO items' );
  if FUnread <> nil then
    sSummary        := sSummary + Format( ' (%d files could not be read: %s)', [ Length( FUnread ), UnreadFilesText( FUnread ) ] );
  ShowSummary( sSummary );

end;

procedure TFormTodoAggregator.cboCategoryChange( Sender: TObject );
begin

  PopulateList;

end;

procedure TFormTodoAggregator.cboPriorityChange( Sender: TObject );
begin

  PopulateList;

end;

/// <summary>Maps a priority string (High/Normal/Low) to a sortable rank; unknown values rank last.</summary>
function PriorityRank( const Priority: string ): Integer;
begin

  if SameText( Priority, 'High' ) then
    Result          := 1
  else if SameText( Priority, 'Normal' ) then
    Result          := 2
  else if SameText( Priority, 'Low' ) then
    Result          := 3
  else
    Result          := High( Integer );

end;

function TFormTodoAggregator.CompareCells( Column: Integer; const Cell1, Cell2: string ): Integer;
begin

  if Column = 2 then
    Result          := PriorityRank( Cell1 ) - PriorityRank( Cell2 )
  else
    Result          := inherited CompareCells( Column, Cell1, Cell2 );

end;

procedure TFormTodoAggregator.ListViewDblClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormTodoAggregator.OpenSelectedFile;
var
  Idx               : Integer;
begin

  if ( ListView.Selected = nil ) then
    Exit;

  Idx               := NativeInt( ListView.Selected.Data );

  if ( Idx < 0 ) or ( Idx >= Length( FTodoItems ) ) then
    Exit;

  // The column counts UTF-8 bytes with a tab as 1 ( the lexer's ), so it is converted to the editor's column.
  OpenScannedLine( Lines, FTodoItems[ Idx ].FileName, FTodoItems[ Idx ].Line, FTodoItems[ Idx ].Column, True );

end;

procedure TFormTodoAggregator.mnuOpenFileClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormTodoAggregator.mnuCopyToClipboardClick( Sender: TObject );
begin

  CopyTextToClipboard( RowsAsText( CExportHeadings ) );

end;

procedure TFormTodoAggregator.btnExportClick( Sender: TObject );
begin

  ExportRows( SaveDialog, CExportHeadings );

end;

end.

