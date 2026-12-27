{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch                                                        *}
{*                                                                            *}
{******************************************************************************}

unit FrmEmptyEventHandlerDetector;

/// <summary>
/// Singleton results form for the Empty Event Handler Detector. Initiates project-wide scans and
/// presents the empty handlers in a sortable list view with copy-to-clipboard, CSV export, and
/// double-click navigation to the offending source line.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, System.Generics.Collections,
  FrmScanResults, EmptyEventHandlerDetector, Vcl.Buttons;

type
  /// <summary>Singleton results form for the Empty Event Handler Detector.</summary>
  TFormEmptyEventHandlerDetector = class( TFormScanResults )
    /// <summary>Top toolbar panel.</summary>
    pnlTop: TPanel;
    /// <summary>Bottom action-button panel.</summary>
    pnlBottom: TGridPanel;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Initiates a project-wide scan.</summary>
    btnScan: TBitBtn;
    /// <summary>List view displaying the empty handlers.</summary>
    ListView: TListView;
    /// <summary>Status text shown while scanning.</summary>
    lblProgress: TLabel;
    /// <summary>Context menu attached to the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Copies the selected (or all) results to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Opens the source file at the selected handler's line.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports the visible results to CSV.</summary>
    btnExport: TBitBtn;
    /// <summary>File-save dialog used by <see cref="btnExport"/>.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Result summary text.</summary>
    lblSummary: TLabel;
    /// <summary>Closes the form.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Scans the active project for empty event handlers; while a scan runs, the button reads Cancel and stops it.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Hands the controls to the base form.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Opens the file referenced by the double-clicked row.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Context-menu handler that copies result data to the clipboard.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>Context-menu handler that opens the source file at the handler's line.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Exports the visible results to a CSV file.</summary>
    /// <param name="Sender">The object that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
  private
    /// <summary>Latest scan results.</summary>
    FResults: TArray<TEmptyHandlerInfo>;
    /// <summary>Rebuilds the list view from <see cref="FResults"/>.</summary>
    procedure PopulateList;
    /// <summary>Opens the file/line of the currently selected list item in the IDE.</summary>
    procedure OpenSelectedFile;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, ProjectSources, IdeUnitSource, ResultRows;

procedure TFormEmptyEventHandlerDetector.FormCreate( Sender: TObject );
begin
  AttachControls( btnScan, nil, ListView, lblProgress, lblSummary, [ 2 ] );
end;

procedure TFormEmptyEventHandlerDetector.btnCloseClick( Sender: TObject );
begin
  Close;
end;

procedure TFormEmptyEventHandlerDetector.btnScanClick( Sender: TObject );
begin
  if CancelRunningScan then
    Exit;

  var oProject      := ActiveProjectToScan;
  if oProject = nil then
    Exit;

  // Taken now: the scan pumps messages, so the project may change or close under it.
  var sProjectName  := ExtractFileName( oProject.FileName );
  var oIdentity     := ProjectIdentity( oProject );
  var aFiles        := GetProjectSourceFiles( oProject, [ '.pas', '.pp' ] );

  var oAllResults   := TList<TEmptyHandlerInfo>.Create;
  var oBorrowed     := TStringList.Create( dupIgnore, True, False );
  try
    BeginScan( 'Scanning ' + sProjectName + '...' );
    try
      var bCancelled := False;
      var aUnread: TArray<string> := nil;
      var aUnreadForms: TArray<string> := nil;
      for var sFileName in aFiles do
      begin
        if ScanShouldStop( oIdentity, ScanProgress, 'Scanning: ' + ExtractFileName( sFileName ) ) then
        begin
          bCancelled := True;
          Break;
        end;

        var sSource: UTF8String;
        var sForm: string;
        // The form first, and also when the unit cannot be read: it may use handlers of other units
        if TryReadFormText( sFileName, sForm ) then
          oBorrowed.AddStrings( TEmptyEventHandlerDetectorPlugin.BorrowedHandlers( sForm ) )
        else
          aUnreadForms := aUnreadForms + [ ChangeFileExt( sFileName, '.dfm' ) ];
        if TryReadSource( sFileName, sSource ) then
        begin
          Lines.Remember( sFileName, sSource );
          oAllResults.AddRange( TEmptyEventHandlerDetectorPlugin.AnalyzeUnit( sSource, sFileName, sForm ) );
        end
        else
          aUnread   := aUnread + [ sFileName ];
      end;

      // A form that was not read may use any of them, so then there are no results
      if bCancelled or ( aUnreadForms <> nil ) then
        oAllResults.Clear;
      for var i := oAllResults.Count - 1 downto 0 do
        if oBorrowed.IndexOf( oAllResults[ i ].MethodName ) >= 0 then
          oAllResults.Delete( i );
      FResults      := oAllResults.ToArray;
      PopulateList;

      if bCancelled then
        ShowSummary( 'Scan cancelled.' )
      else if aUnreadForms <> nil then
        ShowSummary( Format( 'Nothing listed: %d form(s) could not be read, and may use any handler: %s',
          [ Length( aUnreadForms ), UnreadFilesText( aUnreadForms ) ] ) )
      else if aUnread <> nil then
        ShowSummary( Format( 'Found %d empty event handler(s) in %s (%d files could not be read: %s)',
          [ Length( FResults ), sProjectName, Length( aUnread ), UnreadFilesText( aUnread ) ] ) )
      else
        ShowSummary( Format( 'Found %d empty event handler(s) in %s', [ Length( FResults ), sProjectName ] ) );
    finally
      EndScan;
    end;
  finally
    oBorrowed.Free;
    oAllResults.Free;
  end;
end;

procedure TFormEmptyEventHandlerDetector.PopulateList;
begin
  FillList(
    procedure
    begin
      for var rInfo in FResults do
      begin
        var oItem   := ListView.Items.Add;
        oItem.Caption := rInfo.UnitName;
        if rInfo.ClassName <> '' then
          oItem.SubItems.Add( rInfo.ClassName + '.' + rInfo.MethodName )
        else
          oItem.SubItems.Add( rInfo.MethodName );
        oItem.SubItems.Add( IntToStr( rInfo.LineNumber ) );
        oItem.SubItems.Add( rInfo.FileName );
      end;
    end );
end;

procedure TFormEmptyEventHandlerDetector.ListViewDblClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormEmptyEventHandlerDetector.OpenSelectedFile;
var
  Item              : TListItem;
begin
  Item              := ListView.Selected;
  if Item = nil then
    Exit;

  // The file path is in column 3, the line in column 2.
  OpenScannedLine( Lines, ListCell( Item, 3 ), StrToIntDef( ListCell( Item, 2 ), 1 ), 1 );
end;

procedure TFormEmptyEventHandlerDetector.mnuOpenFileClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormEmptyEventHandlerDetector.mnuCopyToClipboardClick( Sender: TObject );
begin
  CopyTextToClipboard( RowsAsText( [ 'Unit', 'Method', 'Line', 'File' ] ) );
end;

procedure TFormEmptyEventHandlerDetector.btnExportClick( Sender: TObject );
begin
  ExportRows( SaveDialog, [ 'Unit', 'Method', 'Line', 'File' ] );
end;

end.

