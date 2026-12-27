{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestFrmScanResultsDUnitX;

/// <summary>
/// DUnitX coverage of <c>TFormScanResults</c>, the base of the six code-analysis result windows, through a small
/// descendant built in code.  The windows themselves need the IDE.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests of the scan guard, the kept sort order and the exported rows.</summary>
  [ TestFixture ]
  TTestFrmScanResults = class
  public
    /// <summary>
    /// Proves the list keeps the order the user sorted it in when it is refilled ( a filter, a new scan ), that a number
    /// column sorts by value, and that the first click on the first column sorts ascending.
    /// </summary>
    [ Test ]
    procedure TestSortIsKeptWhenTheListIsRefilled;
    /// <summary>Proves a list nobody sorted stays in scan order.</summary>
    [ Test ]
    procedure TestUnsortedListKeepsScanOrder;
    /// <summary>
    /// Proves a window closed while its scan is on the stack stops the scan and is freed only once that has ended ( the scan
    /// would go on in freed memory ).  The close used to be ignored without a word.
    /// </summary>
    [ Test ]
    procedure TestCloseWhileScanningStopsTheScanThenFrees;
    /// <summary>
    /// Proves an unload during a scan ( CloseInstance ) cancels the scan and hides the window without freeing it, and that
    /// the window is freed after the scan has ended.
    /// </summary>
    [ Test ]
    procedure TestCloseInstanceDuringAScanFreesTheWindowAfterIt;
    /// <summary>
    /// Proves the Scan button reads Cancel while a scan runs and gets its caption back, and that a cancel reaches the
    /// scan's progress callback.
    /// </summary>
    [ Test ]
    procedure TestScanButtonCancels;
    /// <summary>Proves choosing the menu item of a window that is open but minimised restores it, to maximised when it was
    /// that, and does not make a second one: the window used to stay minimised, so the menu item seemed to do nothing.
    /// </summary>
    [ Test ]
    procedure TestExecuteRestoresAMinimisedWindow;
    /// <summary>Proves the exported rows are those shown, in the order shown, with the wanted number of cells.</summary>
    [ Test ]
    procedure TestRowsAreExportedAsShown;
    /// <summary>
    /// Proves the base has a form file of its own: without one the IDE cannot open any of the six windows in its form
    /// designer ( "Ancestor for 'TFormScanResults' not found" ), though they compile and run.
    /// </summary>
    [ Test ]
    procedure TestTheBaseHasAFormFile;
    /// <summary>Proves a window read from its form file, as the IDE makes them, can keep the lines of a scan.  The other tests
    /// make theirs with <c>CreateNew</c>, which <c>Create</c> does not call: with the lines made there every Scan button
    /// failed in the IDE while they all passed ( 4.4.11 ).</summary>
    [ Test ]
    procedure TestAWindowFromItsFormFileKeepsLines;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Buttons, Vcl.ComCtrls, FrmScanResults;

type
  /// <summary>A results window read from the base's form file.</summary>
  TFormFromFile = class( TFormScanResults );

  /// <summary>A results window with a list of two columns, the second a number.</summary>
  TFormScanProbe = class( TFormScanResults )
  private
    /// <summary>Starts and cancels a scan.</summary>
    FButton: TBitBtn;
    /// <summary>The list.</summary>
    FRows: TListView;
    /// <summary>Set to True by the destructor, when assigned.</summary>
    FFreed: PBoolean;
  public
    /// <summary>Creates the window and its controls; there is no form file.</summary>
    /// <param name="AOwner">The owner.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Reports that the window is gone.</summary>
    destructor Destroy; override;
    /// <summary>Fills the list.</summary>
    /// <param name="Numbers">The second column; the first is "n" and the number.</param>
    procedure Fill( const Numbers: TArray<Integer> );
    /// <summary>Clicks a column heading.</summary>
    /// <param name="Index">The column.</param>
    procedure ClickColumn( Index: Integer );
    /// <summary>The second column as shown.</summary>
    /// <returns>The numbers, comma-separated.</returns>
    function Shown: string;
  end;

constructor TFormScanProbe.Create( AOwner: TComponent );
begin
  inherited CreateNew( AOwner );
  FButton           := TBitBtn.Create( Self );
  FButton.Parent    := Self;
  FButton.Caption   := 'Scan';
  FRows             := TListView.Create( Self );
  FRows.Parent      := Self;
  FRows.ViewStyle   := vsReport;
  FRows.Columns.Add.Caption := 'Name';
  FRows.Columns.Add.Caption := 'Line';
  var oLabel        := TLabel.Create( Self );
  oLabel.Parent     := Self;
  AttachControls( FButton, nil, FRows, oLabel, nil, [ 1 ] );
  FRows.HandleNeeded;
end;

destructor TFormScanProbe.Destroy;
begin
  if FFreed <> nil then
    FFreed^         := True;
  inherited Destroy;
end;

procedure TFormScanProbe.Fill( const Numbers: TArray<Integer> );
begin
  FillList(
    procedure
    begin
      for var iNumber in Numbers do
      begin
        var oItem   := FRows.Items.Add;
        oItem.Caption := 'n' + IntToStr( iNumber );
        oItem.SubItems.Add( IntToStr( iNumber ) );
      end;
    end );
end;

procedure TFormScanProbe.ClickColumn( Index: Integer );
begin
  FRows.OnColumnClick( FRows, FRows.Columns[ Index ] );
end;

function TFormScanProbe.Shown: string;
begin
  Result            := '';
  for var oItem in FRows.Items do
    Result          := Result + ',' + oItem.SubItems[ 0 ];
  Delete( Result, 1, 1 );
end;

procedure TTestFrmScanResults.TestSortIsKeptWhenTheListIsRefilled;
begin
  var oForm         := TFormScanProbe.Create( nil );
  try
    oForm.Fill( [ 10, 9, 100 ] );
    oForm.ClickColumn( 1 );
    Assert.AreEqual( '9,10,100', oForm.Shown, 'by value, ascending' );
    oForm.ClickColumn( 1 );
    Assert.AreEqual( '100,10,9', oForm.Shown, 'the second click turns it round' );
    oForm.Fill( [ 5, 70, 8 ] );
    Assert.AreEqual( '70,8,5', oForm.Shown, 'refilled' );
    oForm.ClickColumn( 0 );
    Assert.AreEqual( '5,70,8', oForm.Shown, 'the first click on the first column: text, ascending' );
  finally
    oForm.Free;
  end;
end;

procedure TTestFrmScanResults.TestUnsortedListKeepsScanOrder;
begin
  var oForm         := TFormScanProbe.Create( nil );
  try
    oForm.Fill( [ 10, 9, 100 ] );
    Assert.AreEqual( '10,9,100', oForm.Shown );
  finally
    oForm.Free;
  end;
end;

procedure TTestFrmScanResults.TestCloseWhileScanningStopsTheScanThenFrees;
begin
  var bFreed        := False;
  var oForm         := TFormScanProbe.Create( nil );
  oForm.FFreed      := @bFreed;
  oForm.Show;
  oForm.BeginScan( 'x' );
  oForm.Close;
  Application.ProcessMessages;
  Assert.IsFalse( bFreed, 'the scan is on the stack' );
  Assert.IsFalse( oForm.Visible, 'the window is gone at once' );
  var bCancel       := False;
  oForm.ScanProgress( 'y', bCancel );
  Assert.IsTrue( bCancel, 'the scan is told to stop' );
  oForm.EndScan;
  Application.ProcessMessages;
  Assert.IsTrue( bFreed, 'freed when the scan has ended' );
end;

procedure TTestFrmScanResults.TestCloseInstanceDuringAScanFreesTheWindowAfterIt;
begin
  var bFreed        := False;
  var oForm         := TFormScanProbe.Create( nil );
  oForm.FFreed      := @bFreed;
  oForm.BeginScan( 'x' );
  TFormScanProbe.CloseInstance;
  var bCancel       := False;
  oForm.ScanProgress( 'y', bCancel );
  Assert.IsTrue( bCancel, 'the scan is told to stop' );
  Assert.IsFalse( bFreed, 'the scan is on the stack' );
  oForm.EndScan;
  Application.ProcessMessages;
  Assert.IsTrue( bFreed, 'freed when the scan has ended' );
end;

procedure TTestFrmScanResults.TestScanButtonCancels;
begin
  var oForm         := TFormScanProbe.Create( nil );
  try
    Assert.IsFalse( oForm.CancelRunningScan, 'nothing runs' );
    oForm.BeginScan( 'x' );
    Assert.AreEqual( '&Cancel', oForm.FButton.Caption );
    var bCancel     := True;
    oForm.ScanProgress( 'y', bCancel );
    Assert.IsFalse( bCancel, 'not asked yet' );
    Assert.IsTrue( oForm.CancelRunningScan );
    oForm.ScanProgress( 'z', bCancel );
    Assert.IsTrue( bCancel, 'asked' );
    oForm.EndScan;
    Assert.AreEqual( 'Scan', oForm.FButton.Caption );
  finally
    oForm.Free;
  end;
end;

procedure TTestFrmScanResults.TestExecuteRestoresAMinimisedWindow;
begin
  var oForm         := TFormScanProbe.Create( nil );
  try
    oForm.Show;
    ShowWindow( oForm.Handle, SW_MINIMIZE );
    Assert.IsTrue( IsIconic( oForm.Handle ), 'minimised' );
    TFormScanProbe.Execute;
    Assert.IsFalse( IsIconic( oForm.Handle ), 'restored' );
    ShowWindow( oForm.Handle, SW_MAXIMIZE );
    ShowWindow( oForm.Handle, SW_MINIMIZE );
    TFormScanProbe.Execute;
    Assert.IsTrue( IsZoomed( oForm.Handle ), 'restored to maximised' );
    var iCount      := 0;
    for var I := 0 to Screen.CustomFormCount - 1 do
      if Screen.CustomForms[ I ] is TFormScanProbe then
        Inc( iCount );
    Assert.AreEqual( 1, iCount, 'the same window' );
  finally
    oForm.Free;
  end;
end;

procedure TTestFrmScanResults.TestRowsAreExportedAsShown;
begin
  var oRows         := TStringList.Create;
  var oForm         := TFormScanProbe.Create( nil );
  try
    oForm.Fill( [ 10, 9 ] );
    oForm.ClickColumn( 1 );
    oForm.GetCsvRows( [ 'Name', 'Line', 'Other' ], oRows );
    Assert.AreEqual( 'Name,Line,Other'#13#10'"n9","9",""'#13#10'"n10","10",""'#13#10, oRows.Text );
    Assert.AreEqual( 'Name'#9'Line'#13#10'n9'#9'9'#13#10'n10'#9'10'#13#10, oForm.RowsAsText( [ 'Name', 'Line' ] ) );
  finally
    oForm.Free;
    oRows.Free;
  end;
end;

procedure TTestFrmScanResults.TestAWindowFromItsFormFileKeepsLines;
begin
  var oForm         := TFormFromFile.Create( nil );
  try
    Assert.IsNotNull( oForm.Lines );
    oForm.Lines.Remember( 'C:\U.pas', 'a'#13#10'b' );
    Assert.AreEqual( 3, oForm.Lines.CurrentLine( 'C:\U.pas', 'x'#13#10'a'#13#10'b', 2 ) );
  finally
    oForm.Free;
  end;
end;

procedure TTestFrmScanResults.TestTheBaseHasAFormFile;
begin
  Assert.AreNotEqual<HRSRC>( 0, FindResource( HInstance, PChar( TFormScanResults.ClassName ), RT_RCDATA ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFrmScanResults );

end.
