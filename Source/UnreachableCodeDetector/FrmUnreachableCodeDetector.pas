{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2025 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FrmUnreachableCodeDetector;

/// <summary>
/// Non-modal main form of the Unreachable Code Detector plugin. Scans the active
/// project, lists every detected unreachable code block, and supports filtering by
/// terminator type, sorting, opening the source location and CSV export.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, System.Generics.Collections,
  FrmScanResults, UnreachableCodeDetector, UnreachableCodeCore, Vcl.Buttons;

type
  /// <summary>Main detector form for the Unreachable Code Detector plugin.</summary>
  TFormUnreachableCodeDetector = class( TFormScanResults )
    /// <summary>Top toolbar panel.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom panel hosting buttons and labels.</summary>
    pnlBottom: TPanel;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Scans the active project and populates the list.</summary>
    btnScan: TBitBtn;
    /// <summary>Lists detected unreachable code blocks (filtered by <see cref="cmbFilter"/>).</summary>
    ListView: TListView;
    /// <summary>Progress / status label.</summary>
    lblProgress: TLabel;
    /// <summary>Filter combo restricting the visible items by terminator reason.</summary>
    cmbFilter: TComboBox;
    /// <summary>Label for the filter combo.</summary>
    lblFilter: TLabel;
    /// <summary>Exports the rows shown to a CSV file.</summary>
    btnExport: TBitBtn;
    /// <summary>Shows "Showing X of Y items".</summary>
    lblCount: TLabel;
    /// <summary>Shows the project name being analysed.</summary>
    lblProject: TLabel;
    /// <summary>Save dialog used by the export button.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>The menu of the list.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Opens the selected result, as a double click does.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Separator.</summary>
    N1: TMenuItem;
    /// <summary>Copies the rows shown.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Closes the form.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Runs the scanner against the active project; while a scan runs, the button reads Cancel and stops it.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Form OnCreate handler: creates the scanner and fills the filter items.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Form OnDestroy handler: frees the scanner.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Opens the source file at the offending line when a row is double-clicked.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Re-applies the filter when the combo selection changes.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure cmbFilterChange( Sender: TObject );
    /// <summary>Exports the rows shown to a CSV file.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Opens the selected row's unit at its line.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Copies the rows shown to the clipboard, tab-separated.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
  private
    /// <summary>Owned scanner used to perform the analysis.</summary>
    FScanner: TUnreachableCodeScanner;
    /// <summary>Most recent scan result.</summary>
    FItems: TArray<TUnreachableCodeItem>;
    /// <summary>Refreshes the list view from <see cref="FItems"/>, applying the current filter.</summary>
    procedure PopulateList;
    /// <summary>Opens the unit of the selected row at its line; nothing when no row is selected.</summary>
    procedure OpenSelectedFile;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, ProjectSources, IdeUnitSource, ResultRows;

const
  /// <summary>Headings of the copied and exported rows: the columns shown, then the unit's file ( a hidden cell ).</summary>
  CExportHeadings   : array[ 0..4 ] of string = ( 'Unit', 'Line', 'Reason', 'Code Preview', 'File Path' );

procedure TFormUnreachableCodeDetector.FormCreate( Sender: TObject );
begin

  FScanner          := TUnreachableCodeScanner.Create;
  AttachControls( btnScan, nil, ListView, lblProgress, nil, [ 1 ] );

  cmbFilter.Items.Add( 'All' );
  cmbFilter.Items.Add( 'After Exit' );
  cmbFilter.Items.Add( 'After Raise' );
  cmbFilter.Items.Add( 'After Break' );
  cmbFilter.Items.Add( 'After Continue' );
  cmbFilter.Items.Add( 'After Halt' );
  cmbFilter.Items.Add( 'After Abort' );
  cmbFilter.ItemIndex := 0;

end;

procedure TFormUnreachableCodeDetector.FormDestroy( Sender: TObject );
begin

  FScanner.Free;

end;

procedure TFormUnreachableCodeDetector.btnCloseClick( Sender: TObject );
begin

  Close;

end;

procedure TFormUnreachableCodeDetector.btnScanClick( Sender: TObject );
begin

  if CancelRunningScan then
    Exit;

  var oProject      := ActiveProjectToScan;
  if oProject = nil then
    Exit;

  lblProject.Caption := 'Project: ' + ChangeFileExt( ExtractFileName( oProject.FileName ), '' );

  BeginScan( 'Scanning project...' );
  try
    var aUnread: TArray<string>;
    var bCompleted  := ScanProject( FScanner, oProject, ScanProgress, Lines, aUnread );
    FItems          := FScanner.GetItems;

    PopulateList;

    if not bCompleted then
      ShowSummary( 'Scan cancelled.' )
    else if aUnread <> nil then
      ShowSummary( Format( 'Found %d unreachable code blocks (%d files could not be read: %s)',
        [ Length( FItems ), Length( aUnread ), UnreadFilesText( aUnread ) ] ) )
    else
      ShowSummary( Format( 'Found %d unreachable code blocks', [ Length( FItems ) ] ) );
  finally
    EndScan;
  end;

end;

procedure TFormUnreachableCodeDetector.PopulateList;
begin

  FillList(
    procedure
    begin
      for var i := 0 to High( FItems ) do
        // the first entry is "All", the others follow the order of TUnreachableReason
        if ( cmbFilter.ItemIndex <= 0 ) or ( Ord( FItems[ i ].Reason ) = cmbFilter.ItemIndex - 1 ) then
        begin
          var oItem := ListView.Items.Add;
          oItem.Caption := FItems[ i ].UnitName;
          oItem.SubItems.Add( IntToStr( FItems[ i ].Line ) );
          oItem.SubItems.Add( FItems[ i ].ReasonText );
          oItem.SubItems.Add( FItems[ i ].CodePreview );
          oItem.SubItems.Add( FItems[ i ].FileName ); // no column: for the copy and the export
          oItem.Data := Pointer( NativeInt( i ) ); // the row moves when the list is sorted
        end;
    end );

  lblCount.Caption  := Format( 'Showing %d of %d items', [ ListView.Items.Count, Length( FItems ) ] );

end;

procedure TFormUnreachableCodeDetector.cmbFilterChange( Sender: TObject );
begin

  PopulateList;

end;

procedure TFormUnreachableCodeDetector.ListViewDblClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormUnreachableCodeDetector.OpenSelectedFile;
begin

  if ListView.Selected = nil then
    Exit;

  // Resolved through the index kept with the row, not its position: sorting moves the rows.
  var iItem         := NativeInt( ListView.Selected.Data );
  if ( iItem >= 0 ) and ( iItem <= High( FItems ) ) then
    OpenScannedLine( Lines, FItems[ iItem ].FileName, FItems[ iItem ].Line, 1 );

end;

procedure TFormUnreachableCodeDetector.mnuOpenFileClick( Sender: TObject );
begin

  OpenSelectedFile;

end;

procedure TFormUnreachableCodeDetector.mnuCopyToClipboardClick( Sender: TObject );
begin

  CopyTextToClipboard( RowsAsText( CExportHeadings ) );

end;

procedure TFormUnreachableCodeDetector.btnExportClick( Sender: TObject );
begin

  ExportRows( SaveDialog, CExportHeadings );

end;

end.
