{******************************************************************************}
{*                                                                            *}
{* DDevExtensions unit tests - DfmLinkCheck ( DfmNoiseMeasure links )         *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Tests the decisions of <c>DfmNoiseMeasure links</c>: the module index, the links in today's file without a
/// target, and the state today of a link a past save lost.
/// </summary>
unit TestDfmLinkCheckDUnitX;

interface

uses
  DUnitX.TestFramework, System.SysUtils, DfmLinkGuardCore, DfmLinkCheck;

type
  /// <summary>Tests of <c>DfmLinkCheck</c>.</summary>
  [TestFixture]
  TTestDfmLinkCheck = class
  private
    /// <summary>The index the tests share: dmMain ( repo A, dsCustomers ), dmMain ( repo B, dsOrders ), dmShared ( repo S, dsCommon ).</summary>
    FIndex: TDfmModuleIndex;
  public
    /// <summary>Builds the shared index.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Frees the shared index.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>
    /// Proves a target is looked for in the link's own repository first: repo A's dmMain has dsCustomers but not
    /// dsOrders, even though repo B's dmMain has dsOrders; a module only another repository has ( dmShared ) is
    /// still found.  Without the same-repository rule every application's MainForm would answer for every other's.
    /// </summary>
    [Test]
    procedure TestTargetLookedForInOwnRepoFirst;
    /// <summary>Proves the index knows each root name once, ignores a text with no root, and answers IsKnownModule.</summary>
    [Test]
    procedure TestIndexKnowsRootsAndIgnoresRootlessText;
    /// <summary>
    /// Proves a form's links are counted and only those without a target returned, each with its kind: a missing
    /// component in a known module, and a module no text has.
    /// </summary>
    [Test]
    procedure TestDanglingLinksFoundWithKind;
    /// <summary>
    /// Proves a dotted value that is not a link to another module is not counted: one naming the form's own root,
    /// one naming a component of the form ( an embedded frame's button ), and a number.
    /// </summary>
    [Test]
    procedure TestLocalDottedValuesAreNotLinks;
    /// <summary>
    /// Proves a value naming the form's own root is checked, not counted as a link to another module: a component
    /// the form does not declare is reported missing ( review finding: such values were never checked ).
    /// </summary>
    [Test]
    procedure TestOwnRootLinkIsChecked;
    /// <summary>
    /// Proves a text with no object header has no links and does not fail: the parser gives it an empty root
    /// ( a review claimed a nil root would crash the run ).
    /// </summary>
    [Test]
    procedure TestRootlessTextHasNoLinks;
    /// <summary>Proves each state today of a lost link: restored, value elsewhere, component gone, file gone, still lost.</summary>
    [Test]
    procedure TestLossTodayStates;
    /// <summary>
    /// Proves a link lost inside a collection item ( reported as <c>ActionBars.Action</c> on its component ) reads as
    /// restored when an item holds it again, as moved when another item property holds it, and as still lost when none does ( review 2026-12-10, parser Low
    /// #12 ).
    /// </summary>
    [ Test ]
    procedure TestCollectionLinkToday;
    /// <summary>
    /// Proves "value elsewhere" means another property holds exactly that link: the link text inside a caption, or
    /// as the start of a longer name, leaves the loss still lost ( review finding: any text match hid it ).
    /// </summary>
    [Test]
    procedure TestValueElsewhereNeedsTheSameValue;
    /// <summary>Proves the CSV names: each state and kind has its own, non-empty name.</summary>
    [Test]
    procedure TestNames;
    /// <summary>Proves a link held by a collection item ( a grid column's list source ) is counted and checked like any other.</summary>
    [ Test ]
    procedure TestLinksInCollectionItemsAreChecked;
    /// <summary>
    /// Proves a link that may lead to a component of an ancestor is not called broken: one into an inherited data module
    /// that does not name it, one from an inherited form to its own root, and one to what may be the ancestor's frame.
    /// One the inherited module does name is found.
    /// </summary>
    [ Test ]
    procedure TestInheritedModulesCannotTell;
    /// <summary>
    /// Proves a name with letters outside ASCII is a link like any other, and is found whether the two files were saved
    /// as UTF-8 or as ANSI: such links were passed over, or read as broken.
    /// </summary>
    [ Test ]
    procedure TestNamesOutsideAscii;
    /// <summary>
    /// Proves a component that moved to another parent since, or whose form was renamed, is still found: its lost link was
    /// called "component gone", an all-clear.  One whose name only a frame's component has now is gone.
    /// </summary>
    [ Test ]
    procedure TestMovedHolderIsStillFound;
    /// <summary>
    /// Proves the holder of a frame that is no longer in the form is gone, although the form has a component of its name.
    /// </summary>
    [ Test ]
    procedure TestHolderGoneWithItsFrame;
    /// <summary>
    /// Proves an inherited holder that the file does not list is still there, with no change of its own, so that its link is
    /// still lost; it is gone with its frame, and when the form inherits from nothing any more.
    /// </summary>
    [ Test ]
    procedure TestUnlistedInheritedHolderIsStillThere;
  end;

implementation

const
  CNL               = #13#10;

/// <summary>A data module text declaring the given components.</summary>
/// <param name="Root">Its root name.</param>
/// <param name="Components">The data sources it declares.</param>
/// <returns>The text.</returns>
function DataModule( const Root: string; const Components: array of string ): string;
begin
  Result            := 'object ' + Root + ': T' + Root + CNL;
  for var sName in Components do
    Result          := Result + '  object ' + sName + ': TDataSource' + CNL + '  end' + CNL;
  Result            := Result + 'end' + CNL;
end;

/// <summary>The link <c>dmMain.dsCustomers</c> that a save lost, as <c>FindLostModuleLinks</c> reports it.</summary>
/// <param name="Before">The form's text up to the line of the link.</param>
/// <param name="After">The text after it.</param>
/// <returns>The link.</returns>
function LostLinkOf( const Before, After: string ): TDfmLostLink;
begin
  var aLinks        := FindLostModuleLinks( Before + 'DataSource = dmMain.dsCustomers' + CNL + After, Before + After, nil );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'the text of the test loses one link' );
  Result            := aLinks[ 0 ];
end;

/// <summary>The lost link <c>frmMain.grdA.DataSource = dmMain.dsCustomers</c>.</summary>
/// <returns>The link.</returns>
function LostLink: TDfmLostLink;
begin
  Result            := LostLinkOf( 'object frmMain: TfrmMain' + CNL + 'object grdA: TDBGrid' + CNL, 'end' + CNL + 'end' + CNL );
end;

procedure TTestDfmLinkCheck.Setup;
begin
  FIndex            := TDfmModuleIndex.Create;
  FIndex.Add( 'A', DataModule( 'dmMain', [ 'dsCustomers' ] ) );
  FIndex.Add( 'B', DataModule( 'dmMain', [ 'dsOrders' ] ) );
  FIndex.Add( 'S', DataModule( 'dmShared', [ 'dsCommon' ] ) );
end;

procedure TTestDfmLinkCheck.TearDown;
begin
  FreeAndNil( FIndex );
end;

procedure TTestDfmLinkCheck.TestTargetLookedForInOwnRepoFirst;
begin
  Assert.AreEqual( Ord( ltPresent ), Ord( FIndex.TargetOf( 'A', 'dmMain', 'dsCustomers' ) ), 'own repo has it' );
  Assert.AreEqual( Ord( ltGone ), Ord( FIndex.TargetOf( 'A', 'dmMain', 'dsOrders' ) ), 'only another repo''s dmMain has it' );
  Assert.AreEqual( Ord( ltPresent ), Ord( FIndex.TargetOf( 'B', 'DMMAIN', 'DSORDERS' ) ), 'case-insensitive' );
  Assert.AreEqual( Ord( ltPresent ), Ord( FIndex.TargetOf( 'C', 'dmMain', 'dsOrders' ) ), 'no dmMain in repo C: any repo''s answers' );
  Assert.AreEqual( Ord( ltPresent ), Ord( FIndex.TargetOf( 'A', 'dmShared', 'dsCommon' ) ), 'shared module' );
  Assert.AreEqual( Ord( ltGone ), Ord( FIndex.TargetOf( 'A', 'dmShared', 'dsGone' ) ), 'shared module without it' );
  Assert.AreEqual( Ord( ltGone ), Ord( FIndex.TargetOf( 'A', 'dmNone', 'dsCommon' ) ), 'unknown module' );
end;

procedure TTestDfmLinkCheck.TestIndexKnowsRootsAndIgnoresRootlessText;
begin
  FIndex.Add( 'A', 'not a dfm at all' );
  FIndex.Add( 'A', '' );
  Assert.AreEqual( 2, FIndex.ModuleCount, 'dmMain once, dmShared' );
  Assert.IsTrue( FIndex.IsKnownModule( 'DMSHARED' ) );
  Assert.IsFalse( FIndex.IsKnownModule( 'dmNone' ) );
end;

procedure TTestDfmLinkCheck.TestDanglingLinksFoundWithKind;
const
  CForm             = 'object frmMain: TfrmMain' + CNL +
                      '  object grdA: TDBGrid' + CNL +
                      '    DataSource = dmMain.dsCustomers' + CNL +
                      '  end' + CNL +
                      '  object grdB: TDBGrid' + CNL +
                      '    DataSource = dmMain.dsGone' + CNL +
                      '  end' + CNL +
                      '  object grdC: TDBGrid' + CNL +
                      '    DataSource = dmRenamed.dsCustomers' + CNL +
                      '  end' + CNL +
                      'end' + CNL;
begin
  var iLinks        : Integer;
  var aLinks        := FindDanglingLinks( FIndex, 'A', CForm, iLinks );
  Assert.AreEqual( 3, iLinks, 'links counted' );
  Assert.AreEqual( 2, Integer( Length( aLinks ) ), 'without a target' );
  Assert.AreEqual( 'frmMain.grdB', aLinks[ 0 ].Path, False );
  Assert.AreEqual( 'DataSource', aLinks[ 0 ].PropName, False );
  Assert.AreEqual( 'dmMain.dsGone', aLinks[ 0 ].Value, False );
  Assert.AreEqual( Ord( dkComponentMissing ), Ord( aLinks[ 0 ].Kind ) );
  Assert.AreEqual( 'frmMain.grdC', aLinks[ 1 ].Path, False );
  Assert.AreEqual( Ord( dkModuleNotFound ), Ord( aLinks[ 1 ].Kind ) );
end;

procedure TTestDfmLinkCheck.TestLocalDottedValuesAreNotLinks;
const
  CForm             = 'object frmMain: TfrmMain' + CNL +
                      '  ActiveControl = frmMain.grdA' + CNL +
                      '  object Frame1: TFrame1' + CNL +
                      '    object btnGo: TButton' + CNL +
                      '    end' + CNL +
                      '  end' + CNL +
                      '  object grdA: TDBGrid' + CNL +
                      '    PopupMenu = Frame1.pmGrid' + CNL +
                      '    Scale = 1.5' + CNL +
                      '  end' + CNL +
                      'end' + CNL;
begin
  var iLinks        : Integer;
  var aLinks        := FindDanglingLinks( FIndex, 'A', CForm, iLinks );
  Assert.AreEqual( 0, iLinks, 'no link to another module' );
  Assert.AreEqual( 0, Integer( Length( aLinks ) ) );
end;

procedure TTestDfmLinkCheck.TestOwnRootLinkIsChecked;
const
  CForm             = 'object frmMain: TfrmMain' + CNL +
                      '  ActiveControl = frmMain.grdGone' + CNL +
                      '  object grdA: TDBGrid' + CNL +
                      '  end' + CNL +
                      'end' + CNL;
begin
  var iLinks        : Integer;
  var aLinks        := FindDanglingLinks( FIndex, 'A', CForm, iLinks );
  Assert.AreEqual( 0, iLinks, 'not a link to another module' );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'but its component is missing' );
  Assert.AreEqual( 'frmMain.grdGone', aLinks[ 0 ].Value, False );
  Assert.AreEqual( Ord( dkComponentMissing ), Ord( aLinks[ 0 ].Kind ) );
end;

procedure TTestDfmLinkCheck.TestRootlessTextHasNoLinks;
begin
  var iLinks        : Integer;
  Assert.AreEqual( 0, Integer( Length( FindDanglingLinks( FIndex, 'A', 'not a dfm = dmMain.dsGone', iLinks ) ) ) );
  Assert.AreEqual( 0, iLinks );
end;

procedure TTestDfmLinkCheck.TestValueElsewhereNeedsTheSameValue;
const
  CHead             = 'object frmMain: TfrmMain' + CNL + '  object grdA: TDBGrid' + CNL + '  end' + CNL;
  CTail             = 'end' + CNL;
begin
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( LostLink, CHead + '  Caption = ''Uses dmMain.dsCustomers''' + CNL + CTail ) ),
    'inside a caption' );
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( LostLink, CHead + '  object grdB: TDBGrid' + CNL +
    '    DataSource = dmMain.dsCustomersOld' + CNL + '  end' + CNL + CTail ) ), 'start of a longer name' );
  Assert.AreEqual( Ord( ltValueElsewhere ), Ord( LossToday( LostLink, CHead + '  object grdB: TDBGrid' + CNL +
    '    DataSource = DMMAIN.DSCUSTOMERS' + CNL + '  end' + CNL + CTail ) ), 'held by another component, any case' );
end;

procedure TTestDfmLinkCheck.TestLossTodayStates;
const
  CHead             = 'object frmMain: TfrmMain' + CNL + '  object grdA: TDBGrid' + CNL;
  CTail             = '  end' + CNL + 'end' + CNL;
begin
  Assert.AreEqual( Ord( ltRestored ), Ord( LossToday( LostLink, CHead + '    DataSource = DMMAIN.dsCustomers' + CNL + CTail ) ), 'restored' );
  Assert.AreEqual( Ord( ltValueElsewhere ), Ord( LossToday( LostLink, CHead + '  end' + CNL +
    '  object grdB: TDBGrid' + CNL + '    DataSource = dmMain.dsCustomers' + CNL + CTail ) ), 'held by another component' );
  Assert.AreEqual( Ord( ltComponentGone ), Ord( LossToday( LostLink, 'object frmMain: TfrmMain' + CNL + 'end' + CNL ) ), 'component gone' );
  Assert.AreEqual( Ord( ltFileGone ), Ord( LossToday( LostLink, '' ) ), 'file gone' );
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( LostLink, CHead + '    DataSource = dsLocal' + CNL + CTail ) ), 'still lost' );
end;

procedure TTestDfmLinkCheck.TestCollectionLinkToday;
const
  CHead             = 'object frmMain: TfrmMain' + CNL + '  object ActionManager1: TActionManager' + CNL +
    '    ActionBars = <' + CNL + '      item' + CNL;
  CTail             = '      end>' + CNL + '  end' + CNL + 'end' + CNL;
begin
  var rLink         : TDfmLostLink;
  rLink.Path        := 'frmMain.ActionManager1';
  rLink.PropName    := 'ActionBars.Action';
  rLink.Value       := 'dmMain.actSave';
  rLink.ModuleName  := 'dmMain';
  rLink.ComponentName := 'actSave';
  Assert.AreEqual( Ord( ltRestored ), Ord( LossToday( rLink, CHead + '        Action = dmMain.actSave' + CNL + CTail ) ), 'restored' );
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( rLink, CHead + '        Caption = ''Save''' + CNL + CTail ) ), 'still lost' );
  Assert.AreEqual( Ord( ltValueElsewhere ), Ord( LossToday( rLink, CHead + '        OtherAction = dmMain.actSave' + CNL + CTail ) ),
    'held by another property of a collection item' );

  // A collection of a sub-object is written dotted ( TableView.Columns ): split at the right dot.
  rLink.PropName    := 'TableView.Columns.DataSource';
  Assert.AreEqual( Ord( ltRestored ), Ord( LossToday( rLink, 'object frmMain: TfrmMain' + CNL +
    '  object ActionManager1: TActionManager' + CNL + '    TableView.Columns = <' + CNL + '      item' + CNL +
    '        DataSource = dmMain.actSave' + CNL + CTail ) ), 'restored in a dotted collection' );
end;

procedure TTestDfmLinkCheck.TestMovedHolderIsStillFound;
const
  CForm             = 'object frmMain: TfrmMain' + CNL;
  CGrid             = 'object grdA: TDBGrid' + CNL;
  CLink             = 'DataSource = dmMain.dsCustomers' + CNL;
  CPanel            = 'object pnlA: TPanel' + CNL;
  CEnd              = 'end' + CNL;
begin
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( LostLink, CForm + CPanel + CGrid + CEnd + CEnd + CEnd ) ), 'moved, lost' );
  Assert.AreEqual( Ord( ltRestored ), Ord( LossToday( LostLink, CForm + CPanel + CGrid + CLink + CEnd + CEnd + CEnd ) ), 'moved, restored' );
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( LostLink, 'object frmNew: TfrmNew' + CNL + CGrid + CEnd + CEnd ) ), 'form renamed' );
  Assert.AreEqual( Ord( ltComponentGone ), Ord( LossToday( LostLink, CForm + 'inline fraA: TfraA' + CNL + CGrid + CEnd + CEnd + CEnd ) ),
    'a frame has a component of that name' );

  // The holder is the frame's own: looked for in the frame, wherever the frame is now, not among the form's
  var rLink         := LostLinkOf( CForm + 'inline fraA: TfraA' + CNL + CGrid, CEnd + CEnd + CEnd );
  Assert.AreEqual( Ord( ltRestored ), Ord( LossToday( rLink, CForm + CGrid + CEnd + CPanel + 'inline fraA: TfraA' + CNL +
    CGrid + CLink + CEnd + CEnd + CEnd + CEnd ) ), 'in a moved frame' );
end;

procedure TTestDfmLinkCheck.TestHolderGoneWithItsFrame;
const
  CForm             = 'object frmMain: TfrmMain' + CNL;
  CGrid             = 'object grdA: TDBGrid' + CNL;
  CEnd              = 'end' + CNL;
begin
  var rLink         := LostLinkOf( CForm + 'inline fraA: TfraA' + CNL + 'inherited grdA: TDBGrid' + CNL + 'Left = 1' + CNL, CEnd + CEnd + CEnd );
  Assert.AreEqual( Ord( ltComponentGone ), Ord( LossToday( rLink, CForm + CGrid + CEnd + CEnd ) ), 'without the link' );
  Assert.AreEqual( Ord( ltComponentGone ), Ord( LossToday( rLink, CForm + CGrid + 'DataSource = dmMain.dsCustomers' + CNL + CEnd + CEnd ) ),
    'with the same link' );
end;

procedure TTestDfmLinkCheck.TestUnlistedInheritedHolderIsStillThere;
const
  CForm             = 'inherited frmMain: TfrmMain' + CNL;
  CFrame            = 'inline fraA: TfraA' + CNL;
  CGrid             = 'inherited grdA: TDBGrid' + CNL;
  CEnd              = 'end' + CNL;
begin
  var rLink         := LostLinkOf( CForm + CGrid, CEnd + CEnd );
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( rLink, CForm + CEnd ) ), 'inherited form' );
  Assert.AreEqual( Ord( ltComponentGone ), Ord( LossToday( rLink, 'object frmMain: TfrmMain' + CNL + CEnd ) ), 'inherits no more' );

  rLink             := LostLinkOf( CForm + CFrame + CGrid, CEnd + CEnd + CEnd );
  Assert.AreEqual( Ord( ltStillLost ), Ord( LossToday( rLink, CForm + CFrame + CEnd + CEnd ) ), 'frame' );
  Assert.AreEqual( Ord( ltComponentGone ), Ord( LossToday( rLink, CForm + CEnd ) ), 'frame deleted' );
end;

procedure TTestDfmLinkCheck.TestNames;
begin
  var sSeen: string := '|';
  for var eState := Low( TDfmLossToday ) to High( TDfmLossToday ) do
  begin
    var sName       := LossTodayName( eState );
    Assert.IsNotEmpty( sName );
    Assert.IsFalse( sSeen.Contains( '|' + sName + '|' ), 'unique: ' + sName );
    sSeen           := sSeen + sName + '|';
  end;
  for var eKind := Low( TDfmDanglingKind ) to High( TDfmDanglingKind ) do
  begin
    var sName       := DanglingKindName( eKind );
    Assert.IsNotEmpty( sName );
    Assert.IsFalse( sSeen.Contains( '|' + sName + '|' ), 'unique: ' + sName );
    sSeen           := sSeen + sName + '|';
  end;
end;

procedure TTestDfmLinkCheck.TestLinksInCollectionItemsAreChecked;
const
  CForm             = 'object frmMain: TfrmMain' + CNL +
                      '  object grdA: TGrid' + CNL +
                      '    Columns = <' + CNL +
                      '      item' + CNL +
                      '        Width = 1.5' + CNL +
                      '        ListSource = dmMain.dsCustomers' + CNL +
                      '      end' + CNL +
                      '      item' + CNL +
                      '        ListSource = dmMain.dsGone' + CNL +
                      '      end>' + CNL +
                      '  end' + CNL +
                      'end' + CNL;
begin
  var iLinks        : Integer;
  var aLinks        := FindDanglingLinks( FIndex, 'A', CForm, iLinks );
  Assert.AreEqual( 2, iLinks, 'links counted' );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'without a target' );
  Assert.AreEqual( 'frmMain.grdA', aLinks[ 0 ].Path, False );
  Assert.AreEqual( 'Columns.ListSource', aLinks[ 0 ].PropName, False );
  Assert.AreEqual( 'dmMain.dsGone', aLinks[ 0 ].Value, False );
  Assert.AreEqual( Ord( dkComponentMissing ), Ord( aLinks[ 0 ].Kind ) );
end;

procedure TTestDfmLinkCheck.TestInheritedModulesCannotTell;
const
  CForm             = 'inherited frmChild: TfrmChild' + CNL +
                      '  ActiveControl = frmChild.grdOfAncestor' + CNL +
                      '  inherited grdA: TDBGrid' + CNL +
                      '    DataSource = dmChild.dsOwn' + CNL +
                      '    PopupMenu = FrameOfAncestor.pmGrid' + CNL +
                      '  end' + CNL +
                      '  inherited grdB: TDBGrid' + CNL +
                      '    DataSource = dmChild.dsOfAncestor' + CNL +
                      '  end' + CNL +
                      'end' + CNL;
begin
  FIndex.Add( 'A', DataModule( 'dmChild', [ 'dsOwn' ] ).Replace( 'object dmChild', 'inherited dmChild' ) );
  var iLinks        : Integer;
  var aLinks        := FindDanglingLinks( FIndex, 'A', CForm, iLinks );
  Assert.AreEqual( 3, Integer( Length( aLinks ) ) );
  for var rLink in aLinks do
    Assert.AreEqual( DanglingKindName( dkCannotTell ), DanglingKindName( rLink.Kind ), rLink.Value );
  Assert.AreEqual( 'frmChild.grdOfAncestor', aLinks[ 0 ].Value, False );
  Assert.AreEqual( 'FrameOfAncestor.pmGrid', aLinks[ 1 ].Value, False );
  Assert.AreEqual( 'dmChild.dsOfAncestor', aLinks[ 2 ].Value, False );
end;

procedure TTestDfmLinkCheck.TestNamesOutsideAscii;
begin
  var sModule       := DataModule( 'dmMaß', [ 'dsCafé' ] );
  var sForm         := 'object frmMain: TfrmMain' + CNL + '  object grdA: TDBGrid' + CNL + '    DataSource = dmMaß.dsCafé' + CNL +
    '    ListSource = dmMaß.dsThé' + CNL + '  end' + CNL + 'end' + CNL;
  FIndex.Add( 'A', LinkTextOf( TEncoding.UTF8.GetBytes( sModule ) ) );
  for var aBytes in TArray<TBytes>.Create( TEncoding.UTF8.GetBytes( sForm ), TEncoding.ANSI.GetBytes( sForm ) ) do
  begin
    var iLinks      : Integer;
    var aLinks      := FindDanglingLinks( FIndex, 'A', LinkTextOf( aBytes ), iLinks );
    Assert.AreEqual( 2, iLinks, 'links counted' );
    Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'without a target' );
    Assert.AreEqual( 'dmMaß.dsThé', aLinks[ 0 ].Value, False );
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDfmLinkCheck );

end.
