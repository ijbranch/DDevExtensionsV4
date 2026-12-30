{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>DfmLinkGuardCore</c>, the decision behind the DFM Link Guard: each test
/// feeds the text of a form before and after a save and asserts exactly which links to another
/// module's components are reported as lost, so a missed loss and a false alarm both fail a test.
/// </summary>
unit TestDfmLinkGuardCoreDUnitX;

interface

uses
  DUnitX.TestFramework, System.SysUtils, gllDfmCompare, DfmLinkGuardCore;

type
  /// <summary>Tests of <c>FindLostModuleLinks</c>, <c>DfmRootName</c>, <c>LinkTargetOf</c> and the message.</summary>
  [ TestFixture ]
  TTestDfmLinkGuardCore = class
  public
    /// <summary>
    /// Proves the case the guard exists for: a grid's <c>DataSource = dmMain.dsCustomers</c> removed while the
    /// grid stays is reported once, with the grid's path, the property, the value and both halves of the name.
    /// </summary>
    [ Test ]
    procedure TestRemovedLinkIsReported;
    /// <summary>Proves the existence check is asked with the module and component names, and a False answer suppresses the report.</summary>
    [ Test ]
    procedure TestDeletedTargetIsNotReported;
    /// <summary>Proves a nil existence check reports every candidate rather than none.</summary>
    [ Test ]
    procedure TestNilTargetCheckReportsCandidate;
    /// <summary>Proves deleting the component that held the link is an edit, not a lost link.</summary>
    [ Test ]
    procedure TestDeletedHolderIsNotReported;
    /// <summary>
    /// Proves a link whose value still appears elsewhere in the new text ( a renamed property, or moved to
    /// another component ) is not reported.
    /// </summary>
    [ Test ]
    procedure TestMovedLinkIsNotReported;
    /// <summary>Proves a link changed to another target, and a removed link within the same form ( no dot ), are not reported.</summary>
    [ Test ]
    procedure TestChangedAndLocalLinksAreNotReported;
    /// <summary>Proves identical texts, and noise-only changes, report nothing and never ask the existence check.</summary>
    [ Test ]
    procedure TestNoiseOnlySaveReportsNothing;
    /// <summary>Proves the root name is read from the header, and a component is found at any depth but the root itself is not.</summary>
    [ Test ]
    procedure TestRootNameAndDeclaredComponents;
    /// <summary>
    /// Proves a name with letters outside ASCII reads the same from a form saved as UTF-8 and one saved as ANSI: read
    /// byte by byte, a link from the one to the other was reported as gone.
    /// </summary>
    [ Test ]
    procedure TestNamesReadAlikeInEveryEncoding;
    /// <summary>Proves the warning names the component path, the property and the removed value.</summary>
    [ Test ]
    procedure TestMessageNamesTheLink;
    /// <summary>
    /// Proves a link lost from one grid is reported although a second grid still holds the same value: the
    /// value surviving elsewhere hides a loss only when it appears as often as before.
    /// </summary>
    [ Test ]
    procedure TestLossBesideSurvivingTwinIsReported;
    /// <summary>Proves a text with no root object raises <c>EDfmCompareError</c>, not an access violation.</summary>
    [ Test ]
    procedure TestTextWithoutRootRaises;
    /// <summary>
    /// Proves a link lost inside a collection item ( an action bar's <c>Action = dmMain.actSave</c> ) is reported on
    /// its component as <c>ActionBars.Action</c>, and a link that only moved to another item is not ( review 2026-12-10, parser
    /// Low #12: the compare sees only the whole collection value change ).  A deleted item is not a loss, and a DFM with
    /// lone CR line ends is inspected too.
    /// </summary>
    [ Test ]
    procedure TestLinkLostInsideCollectionIsReported;
    /// <summary>
    /// Proves a component missing from its module's file reads as gone, but not when the file cannot tell: an
    /// inherited module leaves out what it takes from its ancestor, and a dotted name is inside a frame.
    /// </summary>
    [ Test ]
    procedure TestTargetOf_GoneOnlyWhenTheFileCanTell;
    /// <summary>
    /// Proves the reasons: a gone target is reported whether its module is open or not ( Delphi 13 drops that link
    /// without asking ), a present one only while its module is closed, and an unknown one never.  With two modules of
    /// one name, the target is gone only when both lack it, and an open module that has it settles the matter.
    /// </summary>
    [ Test ]
    procedure TestLossOf_EveryCase;
    /// <summary>Proves the message for a gone target says so and never claims it still exists, and a deliberate removal has none.</summary>
    [ Test ]
    procedure TestMessage_TargetGone;
  end;

implementation

const
  /// <summary>A form whose grid is bound to a data module's data source.</summary>
  COld =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '    object grdCustomers: TDBGrid' + #13#10 +
    '      Left = 8' + #13#10 +
    '      DataSource = dmMain.dsCustomers' + #13#10 +
    '      TabOrder = 0' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;

  /// <summary><see cref="COld"/> after a save that dropped the grid's binding.</summary>
  CLost =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '    object grdCustomers: TDBGrid' + #13#10 +
    '      Left = 8' + #13#10 +
    '      TabOrder = 0' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;

/// <summary>An existence check that always answers yes.</summary>
/// <returns>A check returning True.</returns>
function AlwaysExists: TDfmLinkTargetExists;
begin
  Result            :=
    function( const ModuleName, ComponentName: string ): Boolean
    begin
      Result        := True;
    end;
end;

procedure TTestDfmLinkGuardCore.TestRemovedLinkIsReported;
begin
  var aLinks        := FindLostModuleLinks( COld, CLost, AlwaysExists() );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'one lost link' );
  Assert.AreEqual( 'frmMain.pnlTop.grdCustomers', aLinks[ 0 ].Path, False );
  Assert.AreEqual( 'DataSource', aLinks[ 0 ].PropName, False );
  Assert.AreEqual( 'dmMain.dsCustomers', aLinks[ 0 ].Value, False );
  Assert.AreEqual( 'dmMain', aLinks[ 0 ].ModuleName, False );
  Assert.AreEqual( 'dsCustomers', aLinks[ 0 ].ComponentName, False );
end;

procedure TTestDfmLinkGuardCore.TestLossBesideSurvivingTwinIsReported;
const
  CTwinsOld =
    'object frmMain: TfrmMain' + #13#10 +
    '  object grdA: TDBGrid' + #13#10 +
    '    DataSource = dmMain.dsCustomers' + #13#10 +
    '  end' + #13#10 +
    '  object grdB: TDBGrid' + #13#10 +
    '    DataSource = dmMain.dsCustomers' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
  CTwinsNew =
    'object frmMain: TfrmMain' + #13#10 +
    '  object grdA: TDBGrid' + #13#10 +
    '  end' + #13#10 +
    '  object grdB: TDBGrid' + #13#10 +
    '    DataSource = dmMain.dsCustomers' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  var aLinks        := FindLostModuleLinks( CTwinsOld, CTwinsNew, AlwaysExists() );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'grdA lost its link' );
  Assert.AreEqual( 'frmMain.grdA', aLinks[ 0 ].Path, False );
end;

procedure TTestDfmLinkGuardCore.TestTextWithoutRootRaises;
begin
  Assert.WillRaise(
    procedure
    begin
      FindLostModuleLinks( COld, '', AlwaysExists() );
    end, EDfmCompareError );
end;

procedure TTestDfmLinkGuardCore.TestDeletedTargetIsNotReported;
begin
  var sAsked        := '';
  var aLinks        := FindLostModuleLinks( COld, CLost,
    function( const ModuleName, ComponentName: string ): Boolean
    begin
      sAsked        := sAsked + ModuleName + '/' + ComponentName + ';';
      Result        := False;
    end );
  Assert.AreEqual( 0, Integer( Length( aLinks ) ), 'a deleted target is a deliberate edit' );
  Assert.IsTrue( sAsked = 'dmMain/dsCustomers;', 'asked once, with both names: ' + sAsked );
end;

procedure TTestDfmLinkGuardCore.TestNilTargetCheckReportsCandidate;
begin
  Assert.AreEqual( 1, Integer( Length( FindLostModuleLinks( COld, CLost, nil ) ) ) );
end;

procedure TTestDfmLinkGuardCore.TestDeletedHolderIsNotReported;
const
  CNoGrid =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( COld, CNoGrid, AlwaysExists() ) ) ) );
end;

procedure TTestDfmLinkGuardCore.TestMovedLinkIsNotReported;
const
  CRenamedProp =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '    object grdCustomers: TDBGrid' + #13#10 +
    '      Left = 8' + #13#10 +
    '      DataLink = dmMain.dsCustomers' + #13#10 +
    '      TabOrder = 0' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
  CMovedToPanel =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '    DataSource = dmMain.dsCustomers' + #13#10 +
    '    object grdCustomers: TDBGrid' + #13#10 +
    '      Left = 8' + #13#10 +
    '      TabOrder = 0' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( COld, CRenamedProp, AlwaysExists() ) ) ), 'renamed property' );
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( COld, CMovedToPanel, AlwaysExists() ) ) ), 'moved component' );
end;

procedure TTestDfmLinkGuardCore.TestChangedAndLocalLinksAreNotReported;
const
  CChanged =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '    object grdCustomers: TDBGrid' + #13#10 +
    '      Left = 8' + #13#10 +
    '      DataSource = dmMain.dsOrders' + #13#10 +
    '      TabOrder = 0' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
  CLocalOld =
    'object frmMain: TfrmMain' + #13#10 +
    '  object grdCustomers: TDBGrid' + #13#10 +
    '    DataSource = dsLocal' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
  CLocalNew =
    'object frmMain: TfrmMain' + #13#10 +
    '  object grdCustomers: TDBGrid' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( COld, CChanged, AlwaysExists() ) ) ), 'changed target' );
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( CLocalOld, CLocalNew, AlwaysExists() ) ) ), 'same-form link' );
end;

procedure TTestDfmLinkGuardCore.TestNoiseOnlySaveReportsNothing;
const
  CNoise =
    'object frmMain: TfrmMain' + #13#10 +
    '  Caption = ''Main''' + #13#10 +
    '  TextHeight = 15' + #13#10 +
    '  object pnlTop: TPanel' + #13#10 +
    '    Left = 0' + #13#10 +
    '    ExplicitWidth = 640' + #13#10 +
    '    object grdCustomers: TDBGrid' + #13#10 +
    '      Left = 8' + #13#10 +
    '      DataSource = dmMain.dsCustomers' + #13#10 +
    '      TabOrder = 0' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  var iAsked        := 0;
  var fnCount       : TDfmLinkTargetExists :=
    function( const ModuleName, ComponentName: string ): Boolean
    begin
      Inc( iAsked );
      Result        := True;
    end;
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( COld, COld, fnCount ) ) ), 'identical' );
  Assert.AreEqual( 0, Integer( Length( FindLostModuleLinks( COld, CNoise, fnCount ) ) ), 'noise only' );
  Assert.AreEqual( 0, iAsked, 'no candidate, so no existence check' );
end;

procedure TTestDfmLinkGuardCore.TestRootNameAndDeclaredComponents;
const
  CModule =
    'object dmMain: TdmMain' + #13#10 +
    '  OldCreateOrder = False' + #13#10 +
    '  object qryCustomers: TFDQuery' + #13#10 +
    '    object qryCustomersName: TStringField' + #13#10 +
    '      FieldName = ''Name''' + #13#10 +
    '    end' + #13#10 +
    '  end' + #13#10 +
    '  object dsCustomers: TDataSource' + #13#10 +
    '    DataSet = qryCustomers' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  Assert.IsTrue( DfmRootName( CModule ) = 'dmMain', 'root name: ' + DfmRootName( CModule ) );
  Assert.AreEqual( Ord( ltPresent ), Ord( LinkTargetOf( CModule, 'dsCustomers' ) ), 'top-level child' );
  Assert.AreEqual( Ord( ltPresent ), Ord( LinkTargetOf( CModule, 'QRYCUSTOMERSNAME' ) ), 'nested, any case' );
  Assert.AreEqual( Ord( ltGone ), Ord( LinkTargetOf( CModule, 'dsOrders' ) ), 'absent' );
  Assert.AreEqual( Ord( ltGone ), Ord( LinkTargetOf( CModule, 'dmMain' ) ), 'the root is the module, not a component of it' );
end;

procedure TTestDfmLinkGuardCore.TestNamesReadAlikeInEveryEncoding;
const
  CModule =
    'object dmMaß: TdmMaß' + #13#10 +
    '  object dsCafé: TDataSource' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  for var aBytes in TArray<TBytes>.Create( TEncoding.UTF8.GetBytes( CModule ), TEncoding.ANSI.GetBytes( CModule ) ) do
  begin
    Assert.AreEqual( 'dmMaß', DfmRootName( LinkTextOf( aBytes ) ), False );
    Assert.AreEqual( Ord( ltPresent ), Ord( LinkTargetOf( LinkTextOf( aBytes ), 'dsCafé' ) ) );
  end;
end;

procedure TTestDfmLinkGuardCore.TestMessageNamesTheLink;
begin
  var aLinks        := FindLostModuleLinks( COld, CLost, AlwaysExists() );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ) );
  var sMessage      := FormatLostLinkMessage( aLinks[ 0 ], llModuleNotLoaded );
  Assert.Contains( sMessage, 'frmMain.pnlTop.grdCustomers.DataSource', False );
  Assert.Contains( sMessage, 'dmMain.dsCustomers', False );
  Assert.Contains( sMessage, 'still exists in dmMain', False );
end;

procedure TTestDfmLinkGuardCore.TestTargetOf_GoneOnlyWhenTheFileCanTell;
const
  CModule =
    'object dmMain: TdmMain' + #13#10 +
    '  object dsClients: TDataSource' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
begin
  Assert.IsTrue( LinkTargetOf( CModule, 'DSCLIENTS' ) = ltPresent, 'declared, any case' );
  Assert.IsTrue( LinkTargetOf( CModule, 'dsCustomers' ) = ltGone, 'renamed' );
  Assert.IsTrue( LinkTargetOf( CModule, 'fraA.dsCustomers' ) = ltUnknown, 'inside a frame' );
  var sInherited    := StringReplace( CModule, 'object dmMain', 'inherited dmMain', [] );
  Assert.IsTrue( LinkTargetOf( sInherited, 'dsCustomers' ) = ltUnknown, 'may come from the ancestor' );
  Assert.IsTrue( LinkTargetOf( sInherited, 'dsClients' ) = ltPresent, 'declared by the descendant' );
end;

procedure TTestDfmLinkGuardCore.TestLossOf_EveryCase;
begin
  var OpenGone      := TDfmLinkCandidate.Make( True, ltGone );
  var OpenPresent   := TDfmLinkCandidate.Make( True, ltPresent );
  var OpenUnknown   := TDfmLinkCandidate.Make( True, ltUnknown );
  var ShutGone      := TDfmLinkCandidate.Make( False, ltGone );
  var ShutPresent   := TDfmLinkCandidate.Make( False, ltPresent );
  var ShutUnknown   := TDfmLinkCandidate.Make( False, ltUnknown );

  Assert.IsTrue( LinkLossOf( nil ) = llDeliberate, 'module not found' );
  Assert.IsTrue( LinkLossOf( [ OpenGone ] ) = llTargetGone, 'open, gone' );
  Assert.IsTrue( LinkLossOf( [ ShutGone ] ) = llTargetGone, 'closed, gone' );
  Assert.IsTrue( LinkLossOf( [ ShutPresent ] ) = llModuleNotLoaded, 'closed, present' );
  Assert.IsTrue( LinkLossOf( [ OpenPresent ] ) = llDeliberate, 'open, present' );
  Assert.IsTrue( LinkLossOf( [ OpenUnknown ] ) = llDeliberate, 'open, unknown' );
  Assert.IsTrue( LinkLossOf( [ ShutUnknown ] ) = llDeliberate, 'closed, unknown' );

  Assert.IsTrue( LinkLossOf( [ OpenGone, ShutPresent ] ) = llModuleNotLoaded, 'the closed one of two has it' );
  Assert.IsTrue( LinkLossOf( [ OpenGone, ShutUnknown ] ) = llDeliberate, 'the closed one of two cannot tell' );
  Assert.IsTrue( LinkLossOf( [ OpenGone, OpenPresent ] ) = llDeliberate, 'the second open one has it' );
  Assert.IsTrue( LinkLossOf( [ OpenGone, ShutGone ] ) = llTargetGone, 'both lack it' );
end;

procedure TTestDfmLinkGuardCore.TestMessage_TargetGone;
begin
  var aLinks        := FindLostModuleLinks( COld, CLost, nil );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ) );
  var sMessage      := FormatLostLinkMessage( aLinks[ 0 ], llTargetGone );
  Assert.Contains( sMessage, 'frmMain.pnlTop.grdCustomers.DataSource = dmMain.dsCustomers', False );
  Assert.Contains( sMessage, 'dmMain has no dsCustomers any more', False );
  Assert.IsFalse( sMessage.Contains( 'still exists' ), sMessage );
  Assert.WillRaise(
    procedure
    begin
      FormatLostLinkMessage( aLinks[ 0 ], llDeliberate );
    end, EArgumentException );
end;

/// <summary>An action manager form whose collection holds the given item lines.</summary>
/// <param name="Items">The item text, already indented.</param>
/// <returns>The DFM text.</returns>
function ActionForm( const Items: string ): string;
begin
  Result            :=
    'object frmMain: TfrmMain' + #13#10 +
    '  object ActionManager1: TActionManager' + #13#10 +
    '    ActionBars = <' + #13#10 +
    Items +
    '    end>' + #13#10 +
    '  end' + #13#10 +
    'end' + #13#10;
end;

procedure TTestDfmLinkGuardCore.TestLinkLostInsideCollectionIsReported;
const
  CSave = '      item' + #13#10 + '        Action = dmMain.actSave' + #13#10;
  COpen = '      item' + #13#10 + '        Action = dmMain.actOpen' + #13#10;
  CEmpty = '      item' + #13#10 + '        Caption = ''None''' + #13#10;
begin
  var aLinks        := FindLostModuleLinks( ActionForm( CSave + '      end' + #13#10 + COpen ),
    ActionForm( CEmpty + '      end' + #13#10 + COpen ), AlwaysExists() );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'one lost link' );
  Assert.AreEqual( 'frmMain.ActionManager1', aLinks[ 0 ].Path, False );
  Assert.AreEqual( 'ActionBars.Action', aLinks[ 0 ].PropName, False );
  Assert.AreEqual( 'dmMain.actSave', aLinks[ 0 ].Value, False );
  Assert.AreEqual( 'actSave', aLinks[ 0 ].ComponentName, False );

  aLinks            := FindLostModuleLinks( ActionForm( CSave + '      end' + #13#10 + COpen ),
    ActionForm( COpen + '      end' + #13#10 + CSave ), AlwaysExists() );
  Assert.AreEqual( 0, Integer( Length( aLinks ) ), 'links swapped between items are moved, not lost' );

  // The user deleted the item: its link went with it, not lost by the IDE.
  aLinks            := FindLostModuleLinks( ActionForm( CSave + '      end' + #13#10 + COpen ), ActionForm( COpen ), AlwaysExists() );
  Assert.AreEqual( 0, Integer( Length( aLinks ) ), 'a deleted item is no lost link' );

  // A DFM with lone CR line ends is inspected too.
  aLinks            := FindLostModuleLinks(
    StringReplace( ActionForm( CSave + '      end' + #13#10 + COpen ), #13#10, #13, [ rfReplaceAll ] ),
    StringReplace( ActionForm( CEmpty + '      end' + #13#10 + COpen ), #13#10, #13, [ rfReplaceAll ] ), AlwaysExists() );
  Assert.AreEqual( 1, Integer( Length( aLinks ) ), 'lone CR line ends' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDfmLinkGuardCore );

end.
