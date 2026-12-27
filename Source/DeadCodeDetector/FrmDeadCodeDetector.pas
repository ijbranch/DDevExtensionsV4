{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FrmDeadCodeDetector;

/// <summary>
/// Non-modal main form of the Dead Code Detector plugin. Runs the analyser against
/// the active project and lists symbols that appear to be unreferenced, with type
/// and scope filters, sortable columns, source navigation, clipboard copy and
/// CSV export.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, System.Generics.Collections,
  System.Generics.Defaults, FrmScanResults, UnusedUnitCore, DeadCodeDetector, DeadCodeCore, Vcl.Buttons;

type
  /// <summary>Main detector form for the Dead Code Detector plugin.</summary>
  TFormDeadCodeDetector = class( TFormScanResults )
    /// <summary>Top toolbar panel.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom grid panel hosting buttons and labels.</summary>
    pnlBottom: TGridPanel;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Scans the active project and populates the list.</summary>
    btnScan: TBitBtn;
    /// <summary>Lists detected dead-code items, filtered by <see cref="cboType"/> and <see cref="cboScope"/>.</summary>
    ListView: TListView;
    /// <summary>Progress / status label.</summary>
    lblProgress: TLabel;
    /// <summary>Context menu for the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Menu item: copy selected (or all) rows to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Menu item: open the source file at the declaration line.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports the result list to a CSV file.</summary>
    btnExport: TBitBtn;
    /// <summary>Save dialog used by the export button.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Summary line shown after a scan completes.</summary>
    lblSummary: TLabel;
    /// <summary>Filter combo restricting visible items by element type.</summary>
    cboType: TComboBox;
    /// <summary>Label for <see cref="cboType"/>.</summary>
    lblType: TLabel;
    /// <summary>Filter combo restricting visible items by scope.</summary>
    cboScope: TComboBox;
    /// <summary>Label for <see cref="cboScope"/>.</summary>
    lblScope: TLabel;
    /// <summary>Menu item: add the selected symbol's name to the persistent ignore list.</summary>
    mnuAddToIgnoreList: TMenuItem;
    /// <summary>Closes the form.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Runs the analyser against the active project; while a scan runs, the button reads Cancel and stops it.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Form OnCreate handler: creates the analyser and fills the filter combos.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Form OnDestroy handler: frees the analyser.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Opens the source file at the declaration line when a row is double-clicked.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Copies selected (or all) rows to the clipboard as TSV.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>Opens the source file at the declaration line.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Exports the result list to a CSV file.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Re-applies the type filter when the combo selection changes.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure cboTypeChange( Sender: TObject );
    /// <summary>Re-applies the scope filter when the combo selection changes.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure cboScopeChange( Sender: TObject );
    /// <summary>Adds the selected symbol's bare name to the persistent ignore list.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    procedure mnuAddToIgnoreListClick( Sender: TObject );
  private
    /// <summary>Owned analyser used to perform the analysis.</summary>
    FAnalyzer: TDeadCodeAnalyzer;
    /// <summary>Most recent analysis result.</summary>
    FDeadCode: TArray<TDeadCodeItem>;
    /// <summary>The files the last scan could not read.</summary>
    FUnread: TArray<string>;
    /// <summary>True while the list holds a finished scan, whose summary follows the filters.</summary>
    FScanFinished: Boolean;
    /// <summary>Refreshes the list view from <see cref="FDeadCode"/>, applying the current filters, and the summary of a
    /// finished scan.</summary>
    procedure PopulateList;
    /// <summary>Opens the source file for the selected row at its declaration line.</summary>
    procedure OpenSelectedFile;
    /// <summary>Returns True when the supplied item passes both the type and scope filters.</summary>
    /// <param name="Item">The dead-code item to test.</param>
    /// <returns>True when the item matches both the type and the scope filter.</returns>
    function PassesFilter( const Item: TDeadCodeItem ): Boolean;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, ProjectSources, IdeUnitSource, PluginConfig, ResultRows;

const
  /// <summary>Headings of the copied and exported rows: the columns shown, then the unit's file ( a hidden cell ).</summary>
  CExportHeadings   : array[ 0..6 ] of string = ( 'Unit', 'Type', 'Name', 'Scope', 'Line', 'Reason', 'File' );

procedure TFormDeadCodeDetector.FormCreate( Sender: TObject );
begin

  FAnalyzer         := TDeadCodeAnalyzer.Create;
  AttachControls( btnScan, nil, ListView, lblProgress, lblSummary, [ 4 ] );

  // Set up type filter
  cboType.Items.Add( '(All)' );
  cboType.Items.Add( 'Procedure' );
  cboType.Items.Add( 'Function' );
  cboType.Items.Add( 'Field' );
  cboType.ItemIndex := 0;

  // Set up scope filter
  cboScope.Items.Add( '(All)' );
  cboScope.Items.Add( 'private' );
  cboScope.Items.Add( 'protected' );
  cboScope.Items.Add( 'public' );
  cboScope.Items.Add( 'unit' );
  cboScope.Items.Add( 'interface' ); // a unit's interface routines ( published members are never reported )
  cboScope.ItemIndex := 0;

end;

procedure TFormDeadCodeDetector.FormDestroy( Sender: TObject );
begin

  FAnalyzer.Free;

end;

procedure TFormDeadCodeDetector.btnCloseClick( Sender: TObject );
begin

  Close;

end;

procedure TFormDeadCodeDetector.btnScanClick( Sender: TObject );
begin

  if CancelRunningScan then
    Exit;

  var oProject      := ActiveProjectToScan;
  if oProject = nil then
    Exit;

  // Re-read the options on every scan, so an ignore pattern added from the list or the options
  // page applies to this scan rather than only after the form is reopened.
  if DeadCodeDetectorPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormDeadCodeDetector: no DeadCodeDetectorPlugin' );
  DeadCodeDetectorPlugin.ConfigureAnalyzer( FAnalyzer );

  FScanFinished     := False;
  BeginScan( 'Analysing project...' );
  try
    FScanFinished   := AnalyzeProject( FAnalyzer, oProject, ScanProgress, Lines, FDeadCode, FUnread );
    PopulateList;
    if not FScanFinished then
      ShowSummary( 'Scan cancelled.' );
  finally
    EndScan;
  end;

end;

function TFormDeadCodeDetector.PassesFilter( const Item: TDeadCodeItem ): Boolean;
var
  TypeFilter, ScopeFilter: string;
begin

  Result            := True;

  // Check type filter
  if cboType.ItemIndex > 0 then
  begin
    TypeFilter      := cboType.Items[ cboType.ItemIndex ];

    if not SameText( Item.ElementType, TypeFilter ) then
      Result        := False;
  end;

  // Check scope filter
  if Result and ( cboScope.ItemIndex > 0 ) then
  begin
    ScopeFilter     := cboScope.Items[ cboScope.ItemIndex ];

    if not SameText( Item.Scope, ScopeFilter ) then
      Result        := False;
  end;

end;

procedure TFormDeadCodeDetector.PopulateList;
begin

  FillList(
    procedure
    begin
      for var i := 0 to High( FDeadCode ) do
        if PassesFilter( FDeadCode[ i ] ) then
        begin
          var oItem := ListView.Items.Add;
          oItem.Caption := FDeadCode[ i ].UnitName;
          oItem.SubItems.Add( FDeadCode[ i ].ElementType );
          oItem.SubItems.Add( FDeadCode[ i ].ElementName );
          oItem.SubItems.Add( FDeadCode[ i ].Scope );
          oItem.SubItems.Add( IntToStr( FDeadCode[ i ].Line ) );
          oItem.SubItems.Add( FDeadCode[ i ].Reason );
          oItem.SubItems.Add( FDeadCode[ i ].FileName ); // no column: for the copy and the export
          oItem.Data := Pointer( NativeInt( i ) );
        end;
    end );

  if not FScanFinished then
    Exit;
  var sSummary      := FoundText( ListView.Items.Count, Length( FDeadCode ), ( cboType.ItemIndex > 0 ) or ( cboScope.ItemIndex > 0 ),
    'potentially dead code items' );
  if FUnread <> nil then
    ShowSummary( sSummary + Format( ' (could not read %s: only private and unit-local symbols are reported)', [ UnreadFilesText( FUnread ) ] ) )
  else
    ShowSummary( sSummary + ' (code that only another project uses is listed too)' );

end;

procedure TFormDeadCodeDetector.cboTypeChange( Sender: TObject );
begin

  PopulateList;

end;

procedure TFormDeadCodeDetector.cboScopeChange( Sender: TObject );
begin

  PopulateList;

end;

procedure TFormDeadCodeDetector.ListViewDblClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormDeadCodeDetector.OpenSelectedFile;
begin

  if ListView.Selected = nil then
    Exit;

  var Idx           := NativeInt( ListView.Selected.Data );

  if ( Idx < 0 ) or ( Idx >= Length( FDeadCode ) ) then
    Exit;

  // The shared opener takes a unit open in the IDE from its buffer ( even one never saved ) and moves the caret,
  // not only the view, to the line.
  OpenScannedLine( Lines, FDeadCode[ Idx ].FileName, FDeadCode[ Idx ].Line, 1 );

end;

procedure TFormDeadCodeDetector.mnuOpenFileClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormDeadCodeDetector.mnuAddToIgnoreListClick( Sender: TObject );
begin

  if ListView.SelCount = 0 then
    Exit;
  if DeadCodeDetectorPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormDeadCodeDetector: no DeadCodeDetectorPlugin' );

  var aNames        : TArray<string> := nil;
  for var oItem in ListView.Items do
    // While a new scan runs the rows are still the last one's, and their items are gone
    if oItem.Selected and ( NativeInt( oItem.Data ) < Length( FDeadCode ) ) then
    begin
      // The method's or field's name alone, without its class
      var sName     := FDeadCode[ NativeInt( oItem.Data ) ].ElementName;
      aNames        := aNames + [ sName.Substring( sName.LastIndexOf( '.' ) + 1 ) ];
    end;

  if aNames = nil then
    Exit;
  var aNew          := NamesNotListed( aNames, DeadCodeDetectorPlugin.IgnoreList );
  var sProblem      := '';
  if aNew <> nil then
  begin
    DeadCodeDetectorPlugin.IgnoreList.AddStrings( aNew );
    Configuration.BeginUpdate;
    try
      DeadCodeDetectorPlugin.Save;
    finally
      sProblem      := Configuration.EndUpdateReportingFailure;
    end;
  end;
  if sProblem <> '' then
    sProblem        := sLineBreak + sLineBreak + 'The list applies for this session but could not be saved: ' + sProblem;
  ShowMessage( IgnoreListReport( aNew ) + sProblem );

end;

procedure TFormDeadCodeDetector.mnuCopyToClipboardClick( Sender: TObject );
begin

  CopyTextToClipboard( RowsAsText( CExportHeadings ) );

end;

procedure TFormDeadCodeDetector.btnExportClick( Sender: TObject );
begin

  ExportRows( SaveDialog, CExportHeadings );

end;

end.

