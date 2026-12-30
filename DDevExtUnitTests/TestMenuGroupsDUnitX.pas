{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>MenuGroups</c>, the groups of the Tools > DDevExtensions submenu, on plain <c>TMenuItem</c>s
/// laid out as <c>Main.IDELoaded</c> lays out the submenu: a separator, Options and About.
/// </summary>
unit TestMenuGroupsDUnitX;

interface

uses
  System.SysUtils, System.Classes, Vcl.Menus, DUnitX.TestFramework, MenuGroups;

type
  /// <summary>The groups keep their fixed order whatever order the features load in, sit above the separator over
  /// Options and About, and go when their last item goes.</summary>
  [ TestFixture ]
  TTestMenuGroups = class
  private
    /// <summary>The submenu, laid out as Main lays it out.</summary>
    FRoot: TMenuItem;
    /// <summary>The separator above Options.</summary>
    FSeparator: TMenuItem;
    /// <summary>The groups under test.</summary>
    FGroups: TMenuGroups;
    /// <summary>Adds an item to a group, owned by the group, as a feature does.</summary>
    /// <param name="AGroup">The group.</param>
    /// <param name="ACaption">The item's caption.</param>
    /// <returns>The item.</returns>
    function AddItem( AGroup: TMenuGroup; const ACaption: string ): TMenuItem;
    /// <summary>The submenu's captions from the top, joined with <c>|</c>.</summary>
    /// <returns>The captions.</returns>
    function RootCaptions: string;
  public
    /// <summary>Makes the submenu: separator, Options, About, and the groups over the separator.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the submenu, then the groups, as the teardown does.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the groups come out in their fixed order whatever order their first items arrive in, above the
    /// separator, with Options and About last.</summary>
    /// <param name="AOrder">The order the groups' first items arrive in, as the groups' ordinals.</param>
    [ Test ]
    [ NamedTestCase( 'Shell, Debugger, Files, Units, Code Analysis', '43210' ) ]
    [ NamedTestCase( 'Units, Shell, Debugger, Files, Code Analysis', '14320' ) ]
    [ NamedTestCase( 'Code Analysis, Files, Debugger, Shell, Units', '02341' ) ]
    [ NamedTestCase( 'Fixed order', '01234' ) ]
    procedure AnyLoadOrder_GroupsInFixedOrder( const AOrder: string );
    /// <summary>Proves a group is made once: a second item lands in the same group, which keeps both in the order
    /// added.</summary>
    [ Test ]
    procedure SecondItem_SameGroup;
    /// <summary>Proves a group stays while it has an item and goes with its last, the others keeping their order,
    /// and that a group made again goes back to its place.</summary>
    [ Test ]
    procedure LastItemRemoved_GroupGoes_MadeAgainInPlace;
    /// <summary>Proves the separator shows only while a group is there, so the submenu never starts with a line.
    /// </summary>
    [ Test ]
    procedure Separator_ShownOnlyWithAGroup;
    /// <summary>Proves an item freed with the submenu ( the IDE freed it first ) is only forgotten when removed: not
    /// freed again ( the variable is cleared, nothing raises ), and no group is offered after.</summary>
    [ Test ]
    procedure SubmenuFreedFirst_RemoveForgets_NoGroupOffered;
    /// <summary>Proves removing nil does nothing, and an item that is in no group, while the submenu is there, is
    /// refused: a broken assumption is loud.</summary>
    [ Test ]
    procedure RemoveNil_Nothing_RemoveStranger_Raises;
    /// <summary>Proves an item the IDE freed with its menu is only forgotten by its guard.  The wizard freed it a second
    /// time, which damages the heap.</summary>
    [ Test ]
    procedure InjectedItem_MenuFreedFirst_OnlyForgotten;
    /// <summary>Proves freeing the guard takes the item out of the menu, and that a guard for no item is refused.</summary>
    [ Test ]
    procedure InjectedItem_GuardFreedFirst_ItemLeavesMenu;
    /// <summary>Proves an item below the mark lands just above it with every other item in its order, so the IDE, which
    /// frees what is below its mark, leaves it alone; and that a second call finds nothing to do.</summary>
    [ Test ]
    procedure MoveItemAbove_BelowTheMark_LandsAboveIt;
    /// <summary>Proves an item with no menu, no mark or a mark below it is left alone, and that nil is refused.</summary>
    [ Test ]
    procedure MoveItemAbove_NothingToMove_LeftAlone;
  end;

implementation

function TTestMenuGroups.AddItem( AGroup: TMenuGroup; const ACaption: string ): TMenuItem;
begin
  var Group         := FGroups.Group( AGroup );
  Result            := TMenuItem.Create( Group );
  Result.Caption    := ACaption;
  Group.Add( Result );
end;

function TTestMenuGroups.RootCaptions: string;
begin
  Result            := '';
  if FRoot = nil then
    Exit;
  for var Index := 0 to FRoot.Count - 1 do
  begin
    if Index > 0 then
      Result        := Result + '|';
    Result          := Result + FRoot.Items[ Index ].Caption;
  end;
end;

procedure TTestMenuGroups.Setup;
begin
  FRoot             := TMenuItem.Create( nil );
  FRoot.Caption     := 'DDevExtensions';
  FSeparator        := TMenuItem.Create( FRoot );
  FSeparator.Caption := '-';
  FRoot.Add( FSeparator );
  var Item          := TMenuItem.Create( FRoot );
  Item.Caption      := '&Options...';
  FRoot.Add( Item );
  Item              := TMenuItem.Create( FRoot );
  Item.Caption      := '&About...';
  FRoot.Add( Item );
  FGroups           := TMenuGroups.Create( FRoot, FSeparator );
end;

procedure TTestMenuGroups.TearDown;
begin
  FreeAndNil( FRoot );
  FreeAndNil( FGroups );
end;

procedure TTestMenuGroups.AnyLoadOrder_GroupsInFixedOrder( const AOrder: string );
begin
  for var Ch in AOrder do
    AddItem( TMenuGroup( Ord( Ch ) - Ord( '0' ) ), 'Item' );
  Assert.AreEqual( '&Code Analysis|&Units|&Files|&Debugger|&Shell|-|&Options...|&About...', RootCaptions );
end;

procedure TTestMenuGroups.SecondItem_SameGroup;
begin
  AddItem( mgUnits, 'First' );
  AddItem( mgUnits, 'Second' );
  Assert.AreEqual( '&Units|-|&Options...|&About...', RootCaptions );
  var Group         := FGroups.Existing[ mgUnits ];
  Assert.AreEqual( 2, Group.Count );
  Assert.AreEqual( 'First', Group.Items[ 0 ].Caption );
  Assert.AreEqual( 'Second', Group.Items[ 1 ].Caption );
end;

procedure TTestMenuGroups.LastItemRemoved_GroupGoes_MadeAgainInPlace;
begin
  AddItem( mgCodeAnalysis, 'Analyse' );
  var First         := AddItem( mgUnits, 'One' );
  var Second        := AddItem( mgUnits, 'Two' );
  AddItem( mgFiles, 'Files' );

  FGroups.RemoveItem( First );
  Assert.IsNull( First, 'the variable is cleared' );
  Assert.AreEqual( '&Code Analysis|&Units|&Files|-|&Options...|&About...', RootCaptions, 'a group with an item stays' );
  Assert.AreEqual( 1, FGroups.Existing[ mgUnits ].Count );

  FGroups.RemoveItem( Second );
  Assert.IsNull( FGroups.Existing[ mgUnits ], 'the empty group is forgotten' );
  Assert.AreEqual( '&Code Analysis|&Files|-|&Options...|&About...', RootCaptions, 'the empty group is gone' );

  AddItem( mgUnits, 'Again' );
  Assert.AreEqual( '&Code Analysis|&Units|&Files|-|&Options...|&About...', RootCaptions, 'made again in its place' );
end;

procedure TTestMenuGroups.Separator_ShownOnlyWithAGroup;
begin
  Assert.IsFalse( FSeparator.Visible, 'no group: no line at the top' );
  var Item          := AddItem( mgFiles, 'File Actions' );
  Assert.IsTrue( FSeparator.Visible, 'a group: the line parts it from Options' );
  FGroups.RemoveItem( Item );
  Assert.IsFalse( FSeparator.Visible, 'the last group gone: the line goes too' );
end;

procedure TTestMenuGroups.SubmenuFreedFirst_RemoveForgets_NoGroupOffered;
begin
  var Item          := AddItem( mgCodeAnalysis, 'Analyse' );
  FreeAndNil( FRoot ); // frees the group and the item with it
  Assert.IsNull( FGroups.Existing[ mgCodeAnalysis ], 'the freed group is forgotten' );
  // Freeing the item again would be an invalid pointer operation, or FastMM's double-free report
  FGroups.RemoveItem( Item );
  Assert.IsNull( Item, 'the variable is cleared' );
  Assert.IsNull( FGroups.Group( mgUnits ), 'no submenu, no group' );
end;

procedure TTestMenuGroups.RemoveNil_Nothing_RemoveStranger_Raises;
begin
  var Item: TMenuItem := nil;
  FGroups.RemoveItem( Item );
  Assert.IsNull( Item );
  AddItem( mgUnits, 'Kept' );
  var Stranger      := TMenuItem.Create( nil );
  try
    var Ref         := Stranger;
    Assert.WillRaise(
      procedure
      begin
        FGroups.RemoveItem( Ref );
      end, EMenuGroupError );
    Assert.AreEqual( '&Units|-|&Options...|&About...', RootCaptions, 'the groups are left alone' );
  finally
    Stranger.Free;
  end;
end;

procedure TTestMenuGroups.InjectedItem_MenuFreedFirst_OnlyForgotten;
begin
  var Menu          := TMenuItem.Create( nil );
  var Item          := TMenuItem.Create( nil );
  Menu.Add( Item );
  var Guard         := TInjectedMenuItem.Create( Item );
  try
    Assert.AreSame( Item, Guard.Item );
    Menu.Free; // frees its children, as the IDE does
    Assert.IsNull( Guard.Item );
  finally
    Guard.Free;
  end;
end;

procedure TTestMenuGroups.InjectedItem_GuardFreedFirst_ItemLeavesMenu;
begin
  var Menu          := TMenuItem.Create( nil );
  try
    var Item        := TMenuItem.Create( nil );
    Menu.Add( Item );
    TInjectedMenuItem.Create( Item ).Free;
    Assert.AreEqual( 0, Menu.Count );
  finally
    Menu.Free;
  end;
  Assert.WillRaise(
    procedure
    begin
      TInjectedMenuItem.Create( nil ).Free;
    end, EArgumentNilException );
end;

procedure TTestMenuGroups.MoveItemAbove_BelowTheMark_LandsAboveIt;
begin
  var Menu          := TMenuItem.Create( nil );
  try
    for var Name in [ 'First', 'Mark', 'Other', 'Moved', 'Last' ] do
    begin
      var Item      := TMenuItem.Create( Menu );
      Item.Name     := Name;
      Menu.Add( Item );
    end;
    var Moved       := Menu.Items[ 3 ];
    Assert.IsTrue( MoveItemAbove( Moved, 'mark' ), 'moved, whatever the case of the name' );
    var Names       := '';
    for var Item in Menu do
      Names         := Names + Item.Name + ' ';
    Assert.AreEqual( 'First Moved Mark Other Last ', Names );
    Assert.AreSame( Menu, Moved.Parent );
    Assert.IsFalse( MoveItemAbove( Moved, 'Mark' ), 'above it already' );
    Assert.AreEqual( 1, Moved.MenuIndex, 'and not moved again' );
  finally
    Menu.Free;
  end;
end;

procedure TTestMenuGroups.MoveItemAbove_NothingToMove_LeftAlone;
begin
  var Menu          := TMenuItem.Create( nil );
  try
    var Item        := TMenuItem.Create( Menu );
    Assert.IsFalse( MoveItemAbove( Item, 'Mark' ), 'in no menu' );
    Menu.Add( TMenuItem.Create( Menu ) );
    Menu.Add( Item );
    Assert.IsFalse( MoveItemAbove( Item, 'Mark' ), 'no such mark' );
    var Mark        := TMenuItem.Create( Menu );
    Mark.Name       := 'Mark';
    Menu.Add( Mark );
    Assert.IsFalse( MoveItemAbove( Item, 'Mark' ), 'the mark is below it' );
    Assert.AreEqual( 1, Item.MenuIndex );
  finally
    Menu.Free;
  end;
  Assert.WillRaise(
    procedure
    begin
      MoveItemAbove( nil, 'Mark' );
    end, EArgumentNilException );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestMenuGroups );

end.
