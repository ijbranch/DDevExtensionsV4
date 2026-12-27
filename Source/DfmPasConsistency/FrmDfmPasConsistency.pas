{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch                                                        *}
{*                                                                            *}
{******************************************************************************}

unit FrmDfmPasConsistency;

/// <summary>
/// Singleton results form for the DFM/PAS Consistency plugin. Initiates project-wide scans,
/// presents inconsistencies in a sortable, filterable list view, and supports navigation,
/// clipboard copy, and CSV export.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.Buttons, System.Generics.Collections,
  FrmScanResults, DfmPasConsistency, DfmPasConsistencyCore, ToolsAPI;

type
  /// <summary>Filter applied to the displayed inconsistency list.</summary>
  TFilterMode = (
    /// <summary>Show every inconsistency.</summary>
    fmAll,
    /// <summary>Show only input controls that typically need PAS declarations.</summary>
    fmInputControls,
    /// <summary>Show only non-input/passive controls.</summary>
    fmPassiveControls
    );

  /// <summary>Singleton results form for the DFM/PAS Consistency plugin.</summary>
  TFormDfmPasConsistency = class( TFormScanResults )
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
    /// <summary>List view displaying inconsistencies.</summary>
    ListView: TListView;
    /// <summary>Status text shown while scanning.</summary>
    lblProgress: TLabel;
    /// <summary>Context menu attached to the list view.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Copies the selected (or all) results to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Navigates the IDE to the selected inconsistency.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Exports the visible results to CSV.</summary>
    btnExport: TBitBtn;
    /// <summary>File-save dialog used by <see cref="btnExport"/>.</summary>
    SaveDialog: TSaveDialog;
    /// <summary>Result summary text.</summary>
    lblSummary: TLabel;
    /// <summary>Label for <see cref="cboFilter"/>.</summary>
    lblFilter: TLabel;
    /// <summary>Combo controlling the active <see cref="TFilterMode"/>.</summary>
    cboFilter: TComboBox;
    /// <summary>OnClick handler for <see cref="btnClose"/>.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>OnClick handler for <see cref="btnScan"/> — runs a project scan.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Asks the running scan to stop at the next unit.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCancelScanClick( Sender: TObject );
    /// <summary>Hands the controls to the base form and sets the default filter mode.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Clears the result set when the form closes ( the base form refuses to close while a scan runs ).</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="Action">Set to caHide: the form is kept for the next time.</param>
    procedure FormClose( Sender: TObject; var Action: TCloseAction );
    /// <summary>Opens the file referenced by the double-clicked row.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure ListViewDblClick( Sender: TObject );
    /// <summary>Context-menu handler that copies result data to the clipboard.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
    /// <summary>Context-menu handler that opens the source file at the relevant line.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Exports the visible results to a CSV file.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Updates <see cref="FFilterMode"/> and refreshes the list.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <exception cref="EInvalidOpException">A value no branch handles: a fault in the plug-in itself.</exception>
    procedure cboFilterChange( Sender: TObject );
  private
    /// <summary>Latest scan results.</summary>
    FResults: TArray<TInconsistencyInfo>;
    /// <summary>Currently active filter mode.</summary>
    FFilterMode: TFilterMode;
    /// <summary>The project of the last scan, named in the summary.</summary>
    FScannedProject: string;
    /// <summary>Files the last scan could not read, kept in the summary whatever the filter.</summary>
    FSkippedCount: Integer;
    /// <summary>Rebuilds the list view from <see cref="FResults"/> using <see cref="FFilterMode"/>.</summary>
    procedure PopulateList;
    /// <summary>
    /// Opens the file/line of the currently selected list item. For "missing in PAS" entries,
    /// attempts to launch the form designer and select the offending component.
    /// </summary>
    procedure OpenSelectedFile;
  end;

implementation

{$R *.dfm}

uses
  ToolsAPIHelpers, DesignIntf, ProjectSources, IdeUnitSource;

function InconsistencyTypeToStr( IT: TInconsistencyType ): string;
begin
  case IT of
    itMissingInPas: Result := 'Missing in PAS';
    itMissingInDfm: Result := 'Missing in DFM';
    itTypeMismatch: Result := 'Type mismatch';
  else
    raise EInvalidOpException.CreateFmt( 'InconsistencyTypeToStr: type %d', [ Ord( IT ) ] );
  end;
end;

const
  /// <summary>Headings of the copied and exported rows: the columns shown, then the unit's own file ( a hidden cell ).</summary>
  CExportHeadings   : array[ 0..8 ] of string = ( 'Unit', 'Component', 'Issue', 'PAS Type', 'PAS Line', 'DFM Type',
    'DFM Line', 'DFM File', 'PAS File' );

/// <summary>Reads both halves of a form unit ( see <c>ReadFormUnit</c> ) without raising: one locked, vanished or undecodable
/// file must not end the scan of the project.</summary>
/// <param name="FileName">The unit.</param>
/// <param name="HasForm">Receives False when the unit has no form.</param>
/// <param name="PasSource">Receives the unit's text.</param>
/// <param name="DfmBytes">Receives its form.</param>
/// <returns>False when one of them could not be read.</returns>
function TryReadFormUnit( const FileName: string; out HasForm: Boolean; out PasSource: UTF8String; out DfmBytes: TBytes ): Boolean;
begin
  Result            := False;
  HasForm           := False;
  try
    HasForm         := ReadFormUnit( FileName, PasSource, DfmBytes );
    Result          := True;
  except
    on EStreamError do ;
    on EInOutError do ;
    on EOSError do ;
    on EEncodingError do ;
  end;
end;

procedure TFormDfmPasConsistency.btnCancelScanClick( Sender: TObject );
begin
  CancelRunningScan;
end;

procedure TFormDfmPasConsistency.FormCreate( Sender: TObject );
begin
  AttachControls( btnScan, btnCancelScan, ListView, lblProgress, lblSummary, [ 4, 6 ] );
  FFilterMode       := fmAll;
end;

procedure TFormDfmPasConsistency.FormClose( Sender: TObject; var Action: TCloseAction );
begin
  // Hidden, not freed ( only a close during a scan frees it ): it keeps its place and filter for the next time.  The results go.
  Action            := caHide;
  ListView.Items.Clear;
  SetLength( FResults, 0 );
  FScannedProject   := '';
  lblSummary.Visible := False;
  lblProgress.Visible := False;
end;

procedure TFormDfmPasConsistency.cboFilterChange( Sender: TObject );
begin
  case cboFilter.ItemIndex of
    0: FFilterMode  := fmAll;
    1: FFilterMode  := fmInputControls;
    2: FFilterMode  := fmPassiveControls;
  else
    raise EInvalidOpException.CreateFmt( 'TFormDfmPasConsistency.cboFilterChange: item %d', [ cboFilter.ItemIndex ] );
  end;
  PopulateList;
end;

procedure TFormDfmPasConsistency.btnCloseClick( Sender: TObject );
begin
  Close;
end;

procedure TFormDfmPasConsistency.btnScanClick( Sender: TObject );
begin
  var oProject      := ActiveProjectToScan;
  if oProject = nil then
    Exit;

  { A new scan: nothing of the last one's summary may outlive it ( a cancel leaves no results ). }
  FResults          := nil;
  FScannedProject   := '';
  FSkippedCount     := 0;

  { Taken now, before the first message pump: the project can change or close while the scan runs. }
  var sProjectName  := ExtractFileName( oProject.FileName );
  var oIdentity     := ProjectIdentity( oProject );
  var aFiles        := GetProjectSourceFiles( oProject, [ '.pas' ] );

  var oAllResults   := TList<TInconsistencyInfo>.Create;
  try
    BeginScan( 'Scanning ' + sProjectName + '...' );
    try
      var iSkipped  := 0;
      for var sFile in aFiles do
      begin
        if ScanShouldStop( oIdentity, ScanProgress, 'Scanning: ' + ExtractFileName( sFile ) ) then
        begin
          PopulateList;
          ShowSummary( 'Scan cancelled.' );
          Exit;
        end;

        // Both halves from one place - the open designer and its buffer, or the two files on disk -
        // and never by opening the module: a scan must not load every form of the project.
        var sPasSource: UTF8String;
        var aDfmBytes: TBytes;
        var bHasForm: Boolean;
        if not TryReadFormUnit( sFile, bHasForm, sPasSource, aDfmBytes ) then
        begin
          Inc( iSkipped );
          Continue;
        end;
        if not bHasForm then
          Continue;

        Lines.Remember( sFile, sPasSource );
        try
          oAllResults.AddRange( AnalyseFormUnit( sPasSource, aDfmBytes, sFile ) );
        except
          // A corrupt binary form resource is counted as unreadable, not raised into the IDE.
          on EParserError do
            Inc( iSkipped );
          on EStreamError do // EReadError, and EInvalidImage for a form resource header it rejects
            Inc( iSkipped );
          on EEncodingError do
            Inc( iSkipped );
        end;
      end;

      FResults      := oAllResults.ToArray;
      FScannedProject := sProjectName;
      FSkippedCount := iSkipped;
      PopulateList; // writes the summary
      ShowSummary( lblSummary.Caption );
    finally
      EndScan;
    end;
  finally
    oAllResults.Free;
  end;
end;

procedure TFormDfmPasConsistency.PopulateList;
begin
  FillList(
    procedure
    var
      Info          : TInconsistencyInfo;
      Item          : TListItem;
      DfmLine, PasLine: string;
      IsInput       : Boolean;
    begin
      for Info in FResults do
      begin
        // Apply filter - use DfmType if available, otherwise PasType
        if Info.DfmType <> '' then
          IsInput     := IsInputControl( Info.DfmType )
        else
          IsInput     := IsInputControl( Info.PasType );
        case FFilterMode of // fmAll leaves nothing out
          fmInputControls:
            if not IsInput then
              Continue;
          fmPassiveControls:
            if IsInput then
              Continue;
        end;

        Item          := ListView.Items.Add;
        Item.Caption  := Info.UnitName;
        Item.SubItems.Add( Info.ComponentName );
        Item.SubItems.Add( InconsistencyTypeToStr( Info.InconsistencyType ) );
        // PAS Type
        Item.SubItems.Add( Info.PasType );
        // PAS Line (immediately after PAS Type)
        if Info.PasLineNumber > 0 then
          PasLine     := IntToStr( Info.PasLineNumber )
        else
          PasLine     := '-';
        Item.SubItems.Add( PasLine );
        // DFM Type
        Item.SubItems.Add( Info.DfmType );
        // DFM Line
        if Info.DfmLineNumber > 0 then
          DfmLine     := IntToStr( Info.DfmLineNumber )
        else
          DfmLine     := '-';
        Item.SubItems.Add( DfmLine );
        // Store DFM filename for navigation (DFM is primary for Missing in PAS)
        Item.SubItems.Add( Info.DfmFileName );
        // Store PAS filename as a hidden subitem (index 7). Previously a PChar into
        // the managed string held by FResults was stashed in Item.Data, which
        // dangles if FResults is ever reassigned - store the value instead.
        Item.SubItems.Add( Info.PasFileName );
      end;
    end );

  // With no finished scan there is nothing to count: a cancelled one keeps saying so when the filter changes
  if FScannedProject = '' then
    Exit;

  // Update summary to show the filtered count, restoring the full count for 'All'; the project and
  // the unreadable files stay named whatever the filter.
  var sSummary      := Format( 'Found %d inconsistency(ies)', [ Length( FResults ) ] );
  if FFilterMode <> fmAll then
    sSummary        := Format( 'Showing %d of %d inconsistency(ies)', [ ListView.Items.Count, Length( FResults ) ] );
  if FScannedProject <> '' then
    sSummary        := sSummary + ' in ' + FScannedProject;
  if FSkippedCount > 0 then
    sSummary        := sSummary + Format( '; %d file(s) could not be read', [ FSkippedCount ] );
  lblSummary.Caption := sSummary;
end;

procedure TFormDfmPasConsistency.ListViewDblClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormDfmPasConsistency.OpenSelectedFile;
var
  Item              : TListItem;
  FileName          : string;
  DfmFileName       : string;
  LineNum           : Integer;
  PasLine           : string;
  ComponentName     : string;
  ModuleServices    : IOTAModuleServices;
  Module            : IOTAModule;
  FormEditor        : IOTAFormEditor;
  NTAFormEditor     : INTAFormEditor;
  Designer          : IDesigner;
  OTAComponent      : IOTAComponent;
  Component         : TComponent;
  I                 : Integer;
  FormSelected      : Boolean;
begin
  Item              := ListView.Selected;
  if Item = nil then
    Exit;

  // Cells: 1=Component, 2=Issue, 3=PasType, 4=PasLine, 5=DfmType, 6=DfmLine, 7=DfmFileName, 8=PasFileName
  PasLine           := ListCell( Item, 4 );
  ComponentName     := ListCell( Item, 1 );
  DfmFileName       := ListCell( Item, 7 );

  // If PAS line exists, open PAS file at that line
  if ( PasLine <> '' ) and ( PasLine <> '-' ) then
  begin
    FileName        := ListCell( Item, 8 );
    LineNum         := StrToIntDef( PasLine, 0 );
    FormSelected    := False;
  end
  else
  begin
    // For "Missing in PAS" - try to open form designer and select component
    FileName        := ListCell( Item, 8 ); // PAS file to load form
    LineNum         := StrToIntDef( ListCell( Item, 6 ), 0 );
    FormSelected    := False;

    try
      if FileExists( FileName ) and Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) then
      begin
        Module      := ModuleServices.OpenModule( FileName );
        if Module <> nil then
        begin
          // Try to get form editor and select the component
          for I := 0 to Module.ModuleFileCount - 1 do
          begin
            if Supports( Module.ModuleFileEditors[ I ], IOTAFormEditor, FormEditor ) then
            begin
              // Find the component by name
              OTAComponent := FormEditor.FindComponent( ComponentName );
              if OTAComponent <> nil then
              begin
                // Get the actual TComponent
                Component := TComponent( OTAComponent.GetComponentHandle );
                if Component <> nil then
                begin
                  // Get the designer to select the component
                  if Supports( FormEditor, INTAFormEditor, NTAFormEditor ) then
                  begin
                    Designer := NTAFormEditor.FormDesigner;
                    if Designer <> nil then
                    begin
                      FormEditor.Show;
                      Designer.SelectComponent( Component );
                      FormSelected := True;
                    end;
                  end;
                end;
              end;
              Break;
            end;
          end;
        end;
      end;
    except
      on EAbort do
        raise;
      // The IDE's classes are not known here.  Whatever it was, say so and fall back to the DFM text.
      on E: Exception do
      begin
        FormSelected := False;
        NoteInMessages( 'DFM/PAS Consistency: ' + ComponentName + ' could not be selected in the form designer: ' +
          E.ClassName + ': ' + E.Message );
      end;
    end;

    // If form selection failed, use DFM file for text navigation
    if not FormSelected then
      FileName      := DfmFileName;
  end;

  // If we already selected in form designer, we're done
  if FormSelected then
    Exit;

  // Fall back to opening the file as text; with no known line it is only opened.
  if FileName = DfmFileName then
    OpenFileAtLine( FileName, LineNum, 1 )
  else
    OpenScannedLine( Lines, FileName, LineNum, 1 );
end;

procedure TFormDfmPasConsistency.mnuOpenFileClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormDfmPasConsistency.mnuCopyToClipboardClick( Sender: TObject );
begin
  CopyTextToClipboard( RowsAsText( CExportHeadings ) );
end;

procedure TFormDfmPasConsistency.btnExportClick( Sender: TObject );
begin
  ExportRows( SaveDialog, CExportHeadings );
end;

end.

