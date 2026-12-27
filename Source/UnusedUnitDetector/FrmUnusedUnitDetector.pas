{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmUnusedUnitDetector;

/// <summary>
/// Non-modal main form of the Unused Unit Detector plugin. Scans the active project
/// and lists every uses entry that appears to be unused, with sort, filter, copy,
/// export and "add to ignore list" actions.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, System.Generics.Collections,
  System.Generics.Defaults, FrmScanResults, UnusedUnitDetector, UnusedUnitCore, Vcl.Buttons;

type
  /// <summary>Main detector form for the Unused Unit Detector plugin.</summary>
  TFormUnusedUnitDetector = class( TFormScanResults )
    /// <summary>Top toolbar panel.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom grid panel hosting buttons and progress label.</summary>
    pnlBottom: TGridPanel;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Scans the active project and populates the list.</summary>
    btnScan: TBitBtn;
    /// <summary>Lists suspected unused uses entries.</summary>
    ListView: TListView;
    /// <summary>Progress / status label.</summary>
    lblProgress: TLabel;
    /// <summary>Context menu for the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Menu item: copy selected (or all) rows to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Menu item: add the selected unit name to the persistent ignore list.</summary>
    mnuAddToIgnoreList: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Menu item: open the source file at the offending line.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports the result list to a CSV file.</summary>
    btnExport: TBitBtn;
    /// <summary>Save dialog used by the export button.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Summary line shown after a scan completes.</summary>
    lblSummary: TLabel;
    /// <summary>Closes the form.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Runs the analyser against the active project; while a scan runs, the button reads Cancel and stops it.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Form OnCreate handler: creates the analyser.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Form OnDestroy handler: frees the analyser.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Opens the source file at the offending line when a row is double-clicked.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Copies selected (or all) rows to the clipboard as TSV.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>Adds the selected row's unit name to the persistent ignore list.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    procedure mnuAddToIgnoreListClick( Sender: TObject );
    /// <summary>Re-opens the source file at the offending line.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Exports the result list to a CSV file.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
  private
    /// <summary>Owned analyser used to perform the scan.</summary>
    FAnalyzer: TUnitAnalyzer;
    /// <summary>Most recent scan result.</summary>
    FUnusedUnits: TArray<TUnusedUnitInfo>;
    /// <summary>Refreshes the list view from <see cref="FUnusedUnits"/>.</summary>
    procedure PopulateList;
    /// <summary>Re-opens the source file for the selected row at its offending line.</summary>
    procedure OpenSelectedFile;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, ProjectSources, IdeUnitSource;

procedure TFormUnusedUnitDetector.FormCreate( Sender: TObject );
begin

  FAnalyzer         := TUnitAnalyzer.Create;
  AttachControls( btnScan, nil, ListView, lblProgress, lblSummary, [ 3 ] );

end;

procedure TFormUnusedUnitDetector.FormDestroy( Sender: TObject );
begin

  FAnalyzer.Free;

end;

procedure TFormUnusedUnitDetector.btnCloseClick( Sender: TObject );
begin

  Close;

end;

procedure TFormUnusedUnitDetector.btnScanClick( Sender: TObject );
begin

  if CancelRunningScan then
    Exit;

  var oProject      := ActiveProjectToScan;
  if oProject = nil then
    Exit;

  // Re-read the ignore list on every scan so an entry added since the form opened applies.
  if UnusedUnitDetectorPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormUnusedUnitDetector: no UnusedUnitDetectorPlugin' );
  FAnalyzer.SetIgnoreList( UnusedUnitDetectorPlugin.IgnoreList );

  BeginScan( 'Scanning project...' );
  try
    var iSkipped: Integer;
    var bCompleted  := AnalyzeProject( FAnalyzer, oProject, ScanProgress, Lines, FUnusedUnits, iSkipped );
    PopulateList;

    var sInlineNote := '';
    if Length( FUnusedUnits ) > 0 then
      sInlineNote   := ' - rebuild after removing any (see hint)';

    if not bCompleted then
      ShowSummary( 'Scan cancelled.' )
    else if iSkipped > 0 then
      ShowSummary( Format( 'Found %d potentially unused unit references (%d units not analysed: ' +
        'unreadable unit or form, or an include file)', [ Length( FUnusedUnits ), iSkipped ] ) + sInlineNote )
    else
      ShowSummary( Format( 'Found %d potentially unused unit references', [ Length( FUnusedUnits ) ] ) + sInlineNote );
    lblSummary.Hint := UnusedUnitInlineNote; // in place of the hint ShowSummary gives
    lblSummary.ShowHint := True;
  finally
    EndScan;
  end;

end;

procedure TFormUnusedUnitDetector.PopulateList;
begin

  FillList(
    procedure
    begin
      for var i := 0 to High( FUnusedUnits ) do
      begin
        var oItem   := ListView.Items.Add;
        oItem.Caption := FUnusedUnits[ i ].SourceUnit;
        oItem.SubItems.Add( FUnusedUnits[ i ].UnusedUnit );

        if FUnusedUnits[ i ].IsInterface then
          oItem.SubItems.Add( 'interface' )
        else
          oItem.SubItems.Add( 'implementation' );

        oItem.SubItems.Add( IntToStr( FUnusedUnits[ i ].LineNumber ) );
        oItem.Data  := Pointer( NativeInt( i ) );
      end;
    end );

end;

procedure TFormUnusedUnitDetector.ListViewDblClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormUnusedUnitDetector.OpenSelectedFile;
var
  Idx               : Integer;
begin
  if ListView.Selected = nil then
    Exit;

  Idx               := NativeInt( ListView.Selected.Data );
  if ( Idx < 0 ) or ( Idx >= Length( FUnusedUnits ) ) then
    Exit;

  OpenScannedLine( Lines, FUnusedUnits[ Idx ].SourceFileName, FUnusedUnits[ Idx ].LineNumber, 1 );
end;

procedure TFormUnusedUnitDetector.mnuOpenFileClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormUnusedUnitDetector.mnuCopyToClipboardClick( Sender: TObject );
begin

  CopyTextToClipboard( RowsAsText( [ 'Source Unit', 'Unused Unit', 'Section', 'Line' ] ) );

end;

procedure TFormUnusedUnitDetector.mnuAddToIgnoreListClick( Sender: TObject );
begin

  if ListView.SelCount = 0 then
    Exit;
  if UnusedUnitDetectorPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormUnusedUnitDetector: no UnusedUnitDetectorPlugin' );

  var aNames        : TArray<string> := nil;
  for var oItem in ListView.Items do
    // While a new scan runs the rows are still the last one's, and their items are gone
    if oItem.Selected and ( NativeInt( oItem.Data ) < Length( FUnusedUnits ) ) then
      aNames        := aNames + [ FUnusedUnits[ NativeInt( oItem.Data ) ].UnusedUnit ];

  if aNames = nil then
    Exit;
  var aNew          := NamesNotListed( aNames, UnusedUnitDetectorPlugin.IgnoreList );
  if aNew <> nil then
  begin
    UnusedUnitDetectorPlugin.IgnoreList.AddStrings( aNew );
    var sProblem    := UnusedUnitDetectorPlugin.SaveReportingFailure;
    if sProblem <> '' then
    begin
      ShowMessage( IgnoreListReport( aNew ) + sLineBreak + sLineBreak +
        'The ignore list could not be saved, so the change lasts only until the IDE closes.' + sLineBreak + sProblem );
      Exit;
    end;
  end;
  ShowMessage( IgnoreListReport( aNew ) );

end;

procedure TFormUnusedUnitDetector.btnExportClick( Sender: TObject );
begin

  ExportRows( SaveDialog, [ 'Source Unit', 'Unused Unit', 'Section', 'Line' ] );

end;

end.

