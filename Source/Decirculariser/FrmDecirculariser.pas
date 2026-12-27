{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmDecirculariser;

/// <summary>
/// Non-modal main form of the Decirculariser plugin.  Scans the active project and lists its
/// entangled unit groups, most dangerous first; for the selected group it lists the edges
/// that could be cut, cheapest first, with what holds each one in place, and deletes the dead
/// ones on request.
/// </summary>
/// <remarks>
/// Only a dead entry to a unit without start-up code ( <c>CanAutoRemove</c> ) is ever deleted,
/// and only after a fresh analysis of the current editor buffers confirms it is still dead.
/// Every other verdict is advice: those are design decisions, not edits a tool should make.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, System.Generics.Collections,
  Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.ComCtrls, Vcl.ExtCtrls,
  Vcl.Menus, Vcl.Buttons, FrmBase, ScannedLines, DecirculariserCore;

type
  /// <summary>Main form of the Decirculariser plugin.</summary>
  TFormDecirculariser = class( TFormBase )
    /// <summary>Top toolbar panel.</summary>
    pnlTop: TPanel;
    /// <summary>Scans the active project.</summary>
    btnScan: TBitBtn;
    /// <summary>Stops a running scan; shown only while one runs.</summary>
    btnCancelScan: TBitBtn;
    /// <summary>Progress during a scan, then the summary of its result.</summary>
    lblSummary: TLabel;
    /// <summary>The entangled groups, most dangerous first.</summary>
    lvGroups: TListView;
    /// <summary>Resizes the group list against the edge list.</summary>
    Splitter: TSplitter;
    /// <summary>The cuttable edges of the selected group, cheapest first.</summary>
    lvCandidates: TListView;
    /// <summary>Advice and crossing identifiers for the selected edge.</summary>
    memoDetails: TMemo;
    /// <summary>Bottom button panel.</summary>
    pnlBottom: TPanel;
    /// <summary>Deletes the selected dead entries.</summary>
    btnRemove: TBitBtn;
    /// <summary>Copies the plain-text report to the clipboard.</summary>
    btnCopyReport: TBitBtn;
    /// <summary>Closes the form.</summary>
    btnClose: TBitBtn;
    /// <summary>Context menu for the edge list.</summary>
    PopupMenu: TPopupMenu;
    /// <summary>Menu item: open the source file at the uses entry.</summary>
    mnuOpenFile: TMenuItem;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>Menu item: copy the selected (or all) edges to the clipboard as TSV.</summary>
    mnuCopyToClipboard: TMenuItem;
    /// <summary>Scans the active project and lists the result.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnScanClick( Sender: TObject );
    /// <summary>Asks the running scan to stop at the next unit.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCancelScanClick( Sender: TObject );
    /// <summary>Deletes the selected dead entries after confirming them against a fresh analysis.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnRemoveClick( Sender: TObject );
    /// <summary>Copies the plain-text report to the clipboard.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCopyReportClick( Sender: TObject );
    /// <summary>Closes the form.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure btnCloseClick( Sender: TObject );
    /// <summary>Releases the singleton instance and frees the form; during a scan, once the scan has stopped.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <param name="Action">Set to caHide while a scan runs, otherwise caFree.</param>
    procedure FormClose( Sender: TObject; var Action: TCloseAction );
    /// <summary>Creates the file map.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Frees the analyser and the file map.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Lists the edges of the newly selected group.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <param name="Item">The row whose selection changed.</param>
    /// <param name="Selected">True when the row became selected.</param>
    procedure lvGroupsSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
    /// <summary>Shows the details of the selected edge and updates the Remove button.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    /// <param name="Item">The row whose selection changed.</param>
    /// <param name="Selected">True when the row became selected.</param>
    procedure lvCandidatesSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
    /// <summary>Opens the source file at the uses entry of the double-clicked edge.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure lvCandidatesDblClick( Sender: TObject );
    /// <summary>Opens the source file at the uses entry of the selected edge.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuOpenFileClick( Sender: TObject );
    /// <summary>Copies the selected (or all) edges to the clipboard as TSV.</summary>
    /// <param name="Sender">The control that raised the event.</param>
    procedure mnuCopyToClipboardClick( Sender: TObject );
  private
    /// <summary>Result of the last scan; nil before the first.</summary>
    FAnalyser: TDecirculariser;
    /// <summary>Each analysed unit's file, keyed by lower-case unit name.</summary>
    FFiles: TDictionary<string, string>;
    /// <summary>The lines of the units the last scan read, so that an edge opens where it is now.</summary>
    FLines: TScannedLines;
    /// <summary>True while a scan runs: it pumps messages, so the form may only be freed after it.</summary>
    FScanning: Boolean;
    /// <summary>Set by Cancel Scan; the running scan stops at the next unit, whether it is read or analysed.</summary>
    FCancelRequested: Boolean;
    /// <summary>Set by <see cref="CloseInstance"/> during a scan: the plug-in's code may be gone when a queued call runs.</summary>
    FUnloading: Boolean;
    /// <summary>Index into the analyser's groups of the group whose edges are listed; -1 for none.</summary>
    FGroupIndex: Integer;
    /// <summary>File of the project the lists were made from; empty when there is no result.</summary>
    FScannedProject: string;
    /// <summary>Tells the user when the lists are not the active project's, so nothing may be removed.</summary>
    /// <returns>True when the scanned project is still the active one.</returns>
    function ScannedProjectIsActive: Boolean;
    /// <summary>Analyses the active project afresh and lists the result.</summary>
    /// <returns>True when the scan ran to the end; False when there is no active project, or the
    /// scan was cancelled or the IDE is closing ( the lists are then left empty ).</returns>
    /// <exception cref="EProgrammerNotFound">The feature is not running: a fault in the plug-in itself.</exception>
    function RunScan: Boolean;
    /// <summary>What a step of the scan calls for each unit: shows it, lets the window work, and stops the scan ( <c>Abort</c> )
    /// on Cancel Scan, when the IDE is closing, and when the project is no longer the active one.</summary>
    /// <param name="AStep">The step's name, shown before the unit's.</param>
    /// <param name="AIdentity">The scanned project's <c>ProjectIdentity</c>.</param>
    /// <returns>The callback; it takes a unit's name or file name.</returns>
    function StepProgress( const AStep: string; const AIdentity: IInterface ): TProc<string>;
    /// <summary>Fills the group list from the analyser and selects the first group.</summary>
    procedure PopulateGroups;
    /// <summary>Fills the edge list from the selected group.</summary>
    procedure PopulateCandidates;
    /// <summary>The edge an edge-list row stands for, checked against the current analysis.</summary>
    /// <param name="AItem">A row of the edge list; nil is allowed.</param>
    /// <param name="ACandidate">The edge, from the group currently listed.</param>
    /// <returns>False when the row does not belong to the current analysis ( mid-scan, or nil ).</returns>
    function TryCandidateOf( AItem: TListItem; out ACandidate: TDcBreakCandidate ): Boolean;
    /// <summary>Shows the details of the selected edge.</summary>
    procedure ShowDetails;
    /// <summary>Enables Remove when a selected edge may be deleted automatically.</summary>
    procedure UpdateButtons;
    /// <summary>Opens the selected edge's source file at its uses entry.</summary>
    procedure OpenSelectedFile;
  public
    /// <summary>Shows or focuses the singleton form.</summary>
    class procedure Execute;
    /// <summary>Force-closes the singleton form, if open, so it cannot outlive the plugin on unload.</summary>
    class procedure CloseInstance;
  end;

var
  /// <summary>Singleton form instance (nil when the form is not open).</summary>
  FormInstance      : TFormDecirculariser = nil;

implementation

{$R *.dfm}

uses
  ToolsAPI, ToolsAPIHelpers, IdeUnitSource, ProjectSources, UnusedUnitDetector, Decirculariser;

class procedure TFormDecirculariser.Execute;
begin
  if FormInstance <> nil then
  begin
    FormInstance.ShowInFront;
    Exit;
  end;

  FormInstance      := TFormDecirculariser.Create( Application );
  FormInstance.Show;
end;

class procedure TFormDecirculariser.CloseInstance;
begin
  if FormInstance = nil then
    Exit;

  var oForm         := FormInstance;
  FormInstance      := nil;

  if oForm.FScanning then
  begin
    // The work is still on the stack (this call arrived through its message pump): freeing the form
    // now would free its state under it.  Stop the work and let it release the form as it unwinds.  That
    // is safe only if the plug-in's code is still loaded when the work unwinds; an unload cannot be
    // refused or postponed from here.
    oForm.FCancelRequested := True;
    oForm.FUnloading := True;
    oForm.Hide;
  end
  else
    oForm.Free;
end;

procedure TFormDecirculariser.FormClose( Sender: TObject; var Action: TCloseAction );
begin
  { The scan pumps the message queue, so a close can arrive mid-scan; freeing the form then
    would free FAnalyser under the running scan. }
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

procedure TFormDecirculariser.FormCreate( Sender: TObject );
begin
  FFiles            := TDictionary<string, string>.Create;
  FLines            := TScannedLines.Create;
  FGroupIndex       := -1;
  UpdateButtons;
end;

procedure TFormDecirculariser.FormDestroy( Sender: TObject );
begin
  if FormInstance = Self then
    FormInstance    := nil; // freed by its owner rather than through Close / CloseInstance
  FAnalyser.Free;
  FLines.Free;
  FFiles.Free;
end;

function TFormDecirculariser.StepProgress( const AStep: string; const AIdentity: IInterface ): TProc<string>;
begin
  Result            :=
    procedure( AName: string )
    begin
      lblSummary.Caption := AStep + ': ' + ExtractFileName( AName );
      Application.ProcessMessages;
      { The pump above swallowed the IDE's WM_QUIT when it is closing. }
      if FCancelRequested or Application.Terminated then
        Abort;
      CheckProjectUnchanged( AIdentity );
    end;
end;

function TFormDecirculariser.ScannedProjectIsActive: Boolean;
begin
  var sActive       := '';
  var Project       := GetActiveProject;
  if Project <> nil then
    sActive         := Project.FileName;
  var sProblem      := RemovalProblem( FScannedProject, sActive );
  Result            := sProblem = '';
  if not Result then
    ShowMessage( sProblem );
end;

function TFormDecirculariser.RunScan: Boolean;
var
  Project           : IOTAProject;
  iUnits            : Integer;
  iSkipped          : Integer;
  iFragile          : Integer;
  Group             : TDcGroup;
begin
  Project           := GetActiveProject;
  Result            := Project <> nil;
  if ( not Result ) then
    Exit;
  if DecirculariserPlugin = nil then
    raise EProgrammerNotFound.Create( 'TFormDecirculariser: no DecirculariserPlugin' );

  Screen.Cursor     := crHourGlass;
  btnScan.Enabled   := False;
  btnRemove.Enabled := False;
  btnCopyReport.Enabled := False; // the analyser is rebuilt under the scan: no report until it ends
  btnScan.Visible   := False;
  btnCancelScan.Visible := True;
  FCancelRequested  := False;
  FScanning         := True;
  var bAnalysed     := False;
  var sNoResult     := 'The scan failed, so there is no result.'; // when an error, shown next, ends it
  try
    { The rows index into the analyser about to be freed: drop them first. }
    FGroupIndex     := -1;
    lvCandidates.Items.Clear;
    lvGroups.Items.Clear;
    memoDetails.Lines.Clear;
    FreeAndNil( FAnalyser );
    FFiles.Clear;
    FLines.Clear;
    { Taken before the scan: its progress callback pumps messages, and the project may close meanwhile. }
    FScannedProject := Project.FileName;
    FAnalyser       := TDecirculariser.Create;
    FAnalyser.FewSymbolsLimit := DecirculariserPlugin.FewSymbolsLimit;

    try
      var oIdentity := ProjectIdentity( Project );
      var oSources  := TProjectUnitSources.Create( Project, GetProjectSourceFiles( Project, [ '.pas' ] ) );
      try
        iUnits      := AddProjectUnits( Project, FAnalyser, FFiles, FLines, StepProgress( 'Reading', oIdentity ), iSkipped );
        FAnalyser.OnResolveUnit := oSources.ResolveUnit;
        FAnalyser.Analyse( StepProgress( 'Analysing', oIdentity ) );
      finally
        FAnalyser.OnResolveUnit := nil;
        oSources.Free;
      end;
    except
      on EAbort do
      begin
        sNoResult   := 'Scan cancelled.';
        Exit( False );
      end;
    end;

    PopulateGroups;

    iFragile        := 0;
    for Group in FAnalyser.Groups do
      if ( Group.Kind = dcgFragile ) then
        Inc( iFragile );
    lblSummary.Caption := Format( '%s: %d units, %d entangled group(s), %d FRAGILE',
      [ ExtractFileName( FScannedProject ), iUnits, Length( FAnalyser.Groups ), iFragile ] );
    if iSkipped > 0 then
      lblSummary.Caption := lblSummary.Caption + Format( ' (%d file(s) could not be read: circles through them are missing)',
        [ iSkipped ] );
    bAnalysed       := True;
  finally
    if not bAnalysed then
    begin
      { Part-filled, it would report that there are no circles.  The rows go first: they index into it. }
      FGroupIndex   := -1;
      lvCandidates.Items.Clear;
      lvGroups.Items.Clear;
      memoDetails.Lines.Clear;
      FreeAndNil( FAnalyser );
      FFiles.Clear;
      FScannedProject := '';
      lblSummary.Caption := sNoResult;
    end;
    FScanning       := False;
    btnCancelScan.Visible := False;
    btnScan.Visible := True;
    btnScan.Enabled := True;
    Screen.Cursor   := crDefault;
    UpdateButtons;
    // CloseInstance arrived during the scan: the form is no longer the singleton and must go.  A
    // caller checks FormInstance before touching the form again or pumping messages.
    if FormInstance <> Self then
      Release;
  end;
end;

procedure TFormDecirculariser.btnScanClick( Sender: TObject );
begin
  if ( GetActiveProject = nil ) then
    ShowMessage( 'No active project.' )
  else
    RunScan;
end;

procedure TFormDecirculariser.btnCancelScanClick( Sender: TObject );
begin
  FCancelRequested  := True;
end;

procedure TFormDecirculariser.PopulateGroups;
var
  I                 : Integer;
  Group             : TDcGroup;
  Item              : TListItem;
begin
  FGroupIndex       := -1;
  lvGroups.Items.BeginUpdate;
  try
    lvGroups.Items.Clear;
    for I := 0 to High( FAnalyser.Groups ) do
    begin
      Group         := FAnalyser.Groups[ I ];
      Item          := lvGroups.Items.Add;
      Item.Caption  := DcGroupKindToStr( Group.Kind );
      Item.SubItems.Add( IntToStr( Length( Group.Units ) ) );
      Item.SubItems.Add( IntToStr( Group.InterfaceEdgeCount ) );
      Item.SubItems.Add( IntToStr( Group.ImplementationEdgeCount ) );
      Item.SubItems.Add( string.Join( ', ', Group.Units ) );
      Item.Data     := Pointer( NativeInt( I ) );
    end;
  finally
    lvGroups.Items.EndUpdate;
  end;

  if lvGroups.Items.Count > 0 then
    lvGroups.Items[ 0 ].Selected := True
  else
    PopulateCandidates;
end;

procedure TFormDecirculariser.lvGroupsSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
begin
  if Selected and ( Item <> nil ) then
  begin
    FGroupIndex     := NativeInt( Item.Data );
    PopulateCandidates;
  end;
end;

procedure TFormDecirculariser.PopulateCandidates;
var
  I                 : Integer;
  Candidate         : TDcBreakCandidate;
  Item              : TListItem;
  sFix              : string;
begin
  lvCandidates.Items.BeginUpdate;
  try
    lvCandidates.Items.Clear;
    if ( FAnalyser <> nil ) and ( FGroupIndex >= 0 ) and ( FGroupIndex <= High( FAnalyser.Groups ) ) then
      for I := 0 to High( FAnalyser.Groups[ FGroupIndex ].Candidates ) do
      begin
        Candidate   := FAnalyser.Groups[ FGroupIndex ].Candidates[ I ];
        Item        := lvCandidates.Items.Add;
        Item.Caption := Candidate.Edge.FromUnit;
        Item.SubItems.Add( Candidate.Edge.ToUnit );
        Item.SubItems.Add( IntToStr( Candidate.Edge.LineNumber ) );
        Item.SubItems.Add( DcVerdictToStr( Candidate.Verdict ) );
        Item.SubItems.Add( IntToStr( Length( Candidate.CrossingSymbols ) ) );
        if Candidate.CanAutoRemove then
          sFix      := 'auto'
        else if ( Candidate.Verdict in [ dcvUnusedEdge, dcvAmbiguous ] ) and Candidate.TargetHasStartupCode then
          sFix      := 'by hand (start-up code)'
        else if Candidate.Verdict in [ dcvUnusedEdge, dcvAmbiguous ] then
          sFix      := 'by hand (see advice)'
        else
          sFix      := 'by hand';
        Item.SubItems.Add( sFix );
        Item.Data   := Pointer( NativeInt( I ) );
      end;
  finally
    lvCandidates.Items.EndUpdate;
  end;
  ShowDetails;
  UpdateButtons;
end;

function TFormDecirculariser.TryCandidateOf( AItem: TListItem; out ACandidate: TDcBreakCandidate ): Boolean;
var
  iIndex            : NativeInt;
begin
  ACandidate        := Default( TDcBreakCandidate );
  Result            := ( AItem <> nil ) and ( FAnalyser <> nil ) and ( FGroupIndex >= 0 ) and
    ( FGroupIndex <= High( FAnalyser.Groups ) );
  if not Result then
    Exit;
  iIndex            := NativeInt( AItem.Data );
  Result            := ( iIndex >= 0 ) and ( iIndex <= High( FAnalyser.Groups[ FGroupIndex ].Candidates ) );
  if Result then
    ACandidate      := FAnalyser.Groups[ FGroupIndex ].Candidates[ iIndex ];
end;

procedure TFormDecirculariser.lvCandidatesSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
begin
  ShowDetails;
  UpdateButtons;
end;

procedure TFormDecirculariser.ShowDetails;
var
  Candidate         : TDcBreakCandidate;
begin
  memoDetails.Lines.BeginUpdate;
  try
    memoDetails.Lines.Clear;
    if not TryCandidateOf( lvCandidates.Selected, Candidate ) then
      Exit;

    memoDetails.Lines.Add( Format( '%s -> %s, implementation uses clause, line %d',
        [ Candidate.Edge.FromUnit, Candidate.Edge.ToUnit, Candidate.Edge.LineNumber ] ) );
    memoDetails.Lines.Add( Candidate.Advice );
    if Length( Candidate.CrossingSymbols ) > 0 then
      memoDetails.Lines.Add( 'Crossing: ' + string.Join( ', ', Candidate.CrossingSymbols ) );
    if Candidate.AmbiguousSymbolCount > 0 then
      memoDetails.Lines.Add( Format( 'Also used: %d identifier(s) that several units declare, ' +
          'so no evidence for this edge.', [ Candidate.AmbiguousSymbolCount ] ) );
  finally
    memoDetails.Lines.EndUpdate;
  end;
end;

procedure TFormDecirculariser.UpdateButtons;
var
  Item              : TListItem;
  Candidate         : TDcBreakCandidate;
  bAny              : Boolean;
begin
  bAny              := False;
  for Item in lvCandidates.Items do
    if Item.Selected and TryCandidateOf( Item, Candidate ) and Candidate.CanAutoRemove then
    begin
      bAny          := True;
      Break;
    end;
  btnRemove.Enabled := bAny;
  btnCopyReport.Enabled := ( FAnalyser <> nil ) and ( not FScanning );
end;

procedure TFormDecirculariser.btnRemoveClick( Sender: TObject );
type
  /// <summary>One edge chosen for removal, by name, so it survives the re-analysis.</summary>
  TEdgeRef = record
    FromUnit, ToUnit: string;
  end;
var
  Wanted            : TList<TEdgeRef>;
  Ref               : TEdgeRef;
  ByFile            : TObjectDictionary<string, TStringList>;
  Names             : TStringList;
  Failures          : TStringList;
  Item              : TListItem;
  Group             : TDcGroup;
  Candidate         : TDcBreakCandidate;
  sList, sFile, sMsg: string;
  sChanged          : string;
  bStillDead        : Boolean;
  iRemoved, iInFile : Integer;
  FilePair          : TPair<string, TStringList>;
begin
  Wanted            := TList<TEdgeRef>.Create;
  ByFile            := TObjectDictionary<string, TStringList>.Create( [ doOwnsValues ] );
  Failures          := TStringList.Create;
  try
    sList           := '';
    for Item in lvCandidates.Items do
      if Item.Selected and TryCandidateOf( Item, Candidate ) and Candidate.CanAutoRemove then
      begin
        Ref.FromUnit := Candidate.Edge.FromUnit;
        Ref.ToUnit  := Candidate.Edge.ToUnit;
        Wanted.Add( Ref );
        sList       := sList + Format( '  %s: remove %s'#13#10, [ Ref.FromUnit, Ref.ToUnit ] );
      end;
    if ( Wanted.Count = 0 ) or not ScannedProjectIsActive then
      Exit;

    if MessageDlg( Format( 'Remove %d dead uses entry(ies)?'#13#10#13#10'%s'#13#10 +
        'The units are changed in the editor and not saved: compile, then save or undo (Ctrl+Z).',
        [ Wanted.Count, sList ] ), mtConfirmation, [ mbYes, mbNo ], 0 ) <> mrYes then
      Exit;

    { Another project can have become active while the question was open; the scan below takes the active one. }
    if not ScannedProjectIsActive then
      Exit;

    { The list may be stale: re-analyse what is in the editors now and delete only what is still dead. }
    var bScanned    := RunScan;
    if FormInstance <> Self then
      Exit; // closed during the scan: released
    if ( not bScanned ) then
    begin
      if ( GetActiveProject = nil ) then
        ShowMessage( 'No active project.' );
      Exit;
    end;

    for Ref in Wanted do
    begin
      bStillDead := False;
      for Group in FAnalyser.Groups do
        for Candidate in Group.Candidates do
          if SameText( Candidate.Edge.FromUnit, Ref.FromUnit ) and
            SameText( Candidate.Edge.ToUnit, Ref.ToUnit ) and Candidate.CanAutoRemove then
            bStillDead := True;

      if not bStillDead or not FFiles.TryGetValue( LowerCase( Ref.FromUnit ), sFile ) then
      begin
        Failures.Add( Format( '%s in %s: no longer a dead entry, skipped', [ Ref.ToUnit, Ref.FromUnit ] ) );
        Continue;
      end;
      if ( sFile = '' ) then
      begin
        { Two project units share this name, so which file the edge lives in is not known. }
        Failures.Add( Format( '%s in %s: the project has more than one unit named %s - remove it by hand',
            [ Ref.ToUnit, Ref.FromUnit, Ref.FromUnit ] ) );
        Continue;
      end;

      if not ByFile.TryGetValue( sFile, Names ) then
      begin
        Names       := TStringList.Create;
        ByFile.Add( sFile, Names );
      end;
      Names.Add( Ref.ToUnit );
    end;

    iRemoved        := 0;
    sChanged        := '';
    try
      for FilePair in ByFile do
      begin
        iInFile     := RemoveDeadEntries( FilePair.Key, FilePair.Value.ToStringArray, Failures );
        Inc( iRemoved, iInFile );
        if ( iInFile > 0 ) then
          sChanged  := sChanged + '  ' + ExtractFileName( FilePair.Key ) + #13#10;
      end;
    except
      { Units changed before the fault are unsaved in the editor: name them before it is reported. }
      if ( sChanged <> '' ) then
        ShowMessage( 'The removal stopped part-way.  These units are already changed in the editor, not saved:'#13#10 + sChanged );
      raise;
    end;

    sMsg            := Format( '%d entry(ies) removed.', [ iRemoved ] );
    if ( sChanged <> '' ) then
      sMsg          := sMsg + '  These units are modified in the editor, not saved: ' +
        'compile to confirm, then save them, or undo with Ctrl+Z in each.  Hint H2443 in that build (an inline routine is ' +
        'not expanded) means the entry was needed: undo.'#13#10 + sChanged;
    if Failures.Count > 0 then
      sMsg          := sMsg + #13#10#13#10'Not removed:'#13#10 + Failures.Text;

    try
      RunScan;
    finally
      // Shown whatever became of the scan: the units are changed.  When the window was closed during it, the form is
      // released, and a message box here would free it with its button's click still on the stack: shown afterwards then,
      // but not when the plug-in is unloading: its code, the queued call's too, would be gone.
      if FormInstance = Self then
        ShowMessage( sMsg )
      else if not FUnloading then
        TThread.ForceQueue( nil,
          procedure
          begin
            ShowMessage( sMsg );
          end );
    end;
  finally
    Failures.Free;
    ByFile.Free;
    Wanted.Free;
  end;
end;

procedure TFormDecirculariser.btnCopyReportClick( Sender: TObject );
begin
  if ( FAnalyser <> nil ) then
    CopyTextToClipboard( FAnalyser.Report );
end;

procedure TFormDecirculariser.btnCloseClick( Sender: TObject );
begin
  Close;
end;

procedure TFormDecirculariser.OpenSelectedFile;
var
  Candidate         : TDcBreakCandidate;
  sFile             : string;
begin
  if ( not TryCandidateOf( lvCandidates.Selected, Candidate ) ) then
    Exit;
  if ( not FFiles.TryGetValue( LowerCase( Candidate.Edge.FromUnit ), sFile ) ) then
    Exit;
  if ( sFile = '' ) then
  begin
    ShowMessage( Format( 'The project has more than one unit named %s.', [ Candidate.Edge.FromUnit ] ) );
    Exit;
  end;
  OpenScannedLine( FLines, sFile, Candidate.Edge.LineNumber, 1 );
end;

procedure TFormDecirculariser.lvCandidatesDblClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormDecirculariser.mnuOpenFileClick( Sender: TObject );
begin
  OpenSelectedFile;
end;

procedure TFormDecirculariser.mnuCopyToClipboardClick( Sender: TObject );
var
  SL                : TStringList;
  Item              : TListItem;
  I                 : Integer;
  sLine             : string;
begin
  SL                := TStringList.Create;
  try
    SL.Add( 'From'#9'To'#9'Line'#9'Verdict'#9'Crossing'#9'Fix' );
    for Item in lvCandidates.Items do
      if Item.Selected or ( lvCandidates.SelCount = 0 ) then
      begin
        sLine       := Item.Caption;
        for I := 0 to Item.SubItems.Count - 1 do
          sLine     := sLine + #9 + Item.SubItems[ I ];
        SL.Add( sLine );
      end;
    CopyTextToClipboard( SL.Text );
  finally
    SL.Free;
  end;
end;

end.

