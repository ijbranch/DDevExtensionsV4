{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestOptionsPageGroupsDUnitX;

/// <summary>Tests of <c>OptionsPageGroups</c>: the group each DDevExtensions options page sits in.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The options page group table.</summary>
  [ TestFixture ]
  TTestOptionsPageGroups = class
  public
    /// <summary>Proves a page is filed as <c>DDevExtensions.&lt;group&gt;.&lt;page&gt;</c>, the dotted path the IDE
    /// turns into nested nodes, and that the match ignores case as the IDE's tree does.</summary>
    [ Test ]
    procedure Path_IsRootGroupPage;
    /// <summary>Proves a page the table does not name is refused with <c>EArgumentException</c>, so a new page cannot
    /// fall back into the flat list unnoticed.</summary>
    [ Test ]
    procedure UnknownPage_Refused;
    /// <summary>Proves the table keeps the tree sound and short: no page or group caption holds a dot ( it would
    /// split the node ), no page is named twice, every group holds at least two pages, and there are far fewer
    /// groups than pages.</summary>
    [ Test ]
    procedure Table_IsSoundAndShort;
    /// <summary>Proves the page last opened is the one opened again, by the caption it is registered under whatever
    /// the case it was stored in, so Tools > DDevExtensions > Options returns to where the user was.</summary>
    [ Test ]
    procedure RememberedPage_Opened;
    /// <summary>Proves that with no page remembered, or one no longer added ( its feature switched off ), the first page
    /// by full path opens ( group, then page ), so Build comes before Code Analysis.</summary>
    [ Test ]
    procedure NoOrGoneRememberedPage_FirstInTree;
    /// <summary>Proves an empty page list is refused with <c>EArgumentException</c> rather than an empty name that
    /// would open the Options dialog nowhere.</summary>
    [ Test ]
    procedure NoPages_Refused;
    /// <summary>Proves a stored name is matched to an added page whatever its case, and that a name no added page
    /// carries, or none, matches nothing, so <c>OptionsPageToOpen</c> falls back rather than open a missing page.
    /// </summary>
    [ Test ]
    procedure Named_MatchesOnlyAddedPages;
  end;

implementation

uses
  System.SysUtils, System.Generics.Collections, OptionsPageGroups;

{ TTestOptionsPageGroups }

procedure TTestOptionsPageGroups.Path_IsRootGroupPage;
begin

  Assert.AreEqual( 'DDevExtensions.Code Analysis.Dead Code Detector', OptionsPagePath( 'Dead Code Detector' ) );
  Assert.AreEqual( 'DDevExtensions.Forms.Form Designer', OptionsPagePath( 'Form Designer' ) );
  Assert.AreEqual( 'IDE', OptionsPageGroup( 'export options' ), 'Case is ignored' );

end;

procedure TTestOptionsPageGroups.UnknownPage_Refused;
begin

  Assert.WillRaise(
    procedure
    begin
      OptionsPagePath( 'A Page Nobody Grouped' );
    end, EArgumentException );

end;

procedure TTestOptionsPageGroups.Table_IsSoundAndShort;
begin

  var aPages        := OptionsPages;
  Assert.IsTrue( Length( aPages ) >= 30, 'Every page is in the table' );
  var oSeen         := TDictionary<string, Boolean>.Create;
  var oGroups       := TDictionary<string, Integer>.Create;
  try
    for var sPage in aPages do
    begin
      Assert.IsFalse( sPage.Contains( '.' ), sPage + ': a dot would split the node' );
      Assert.IsFalse( oSeen.ContainsKey( sPage.ToLower ), sPage + ' is named twice' );
      oSeen.Add( sPage.ToLower, True );
      var sGroup    := OptionsPageGroup( sPage );
      Assert.IsFalse( sGroup.Contains( '.' ), sGroup + ': a dot would split the node' );
      var iCount    := 0;
      oGroups.TryGetValue( sGroup, iCount );
      oGroups.AddOrSetValue( sGroup, iCount + 1 );
    end;
    for var rGroup in oGroups do
      Assert.IsTrue( rGroup.Value >= 2, rGroup.Key + ' holds a single page' );
    Assert.IsTrue( oGroups.Count <= Length( aPages ) div 4, Format( '%d groups for %d pages',
      [ oGroups.Count, Length( aPages ) ] ) );
  finally
    oGroups.Free;
    oSeen.Free;
  end;

end;

procedure TTestOptionsPageGroups.RememberedPage_Opened;
begin

  var aPages        := TArray<string>.Create( 'Projects', 'Console', 'Dead Code Detector' );
  Assert.AreEqual( 'Console', OptionsPageToOpen( 'Console', aPages ) );
  Assert.AreEqual( 'Dead Code Detector', OptionsPageToOpen( 'dead code DETECTOR', aPages ),
    'The registered caption, whatever the stored case' );

end;

procedure TTestOptionsPageGroups.NoOrGoneRememberedPage_FirstInTree;
begin

  var aPages        := TArray<string>.Create( 'Console', 'Dead Code Detector', 'Projects' );
  Assert.AreEqual( 'Projects', OptionsPageToOpen( '', aPages ), 'Nothing remembered: Build comes first by name' );
  Assert.AreEqual( 'Projects', OptionsPageToOpen( 'File Cleaner', aPages ), 'A page no longer added' );
  Assert.AreEqual( 'Projects', OptionsPageToOpen( 'A Page Nobody Grouped', aPages ), 'A name in no group' );

end;

procedure TTestOptionsPageGroups.NoPages_Refused;
begin

  Assert.WillRaise(
    procedure
    begin
      OptionsPageToOpen( 'Console', [ ] );
    end, EArgumentException );

end;

procedure TTestOptionsPageGroups.Named_MatchesOnlyAddedPages;
begin

  var aPages        := TArray<string>.Create( 'Projects', 'Compilation' );
  Assert.AreEqual( 'Compilation', OptionsPageNamed( 'COMPILATION', aPages ) );
  Assert.AreEqual( '', OptionsPageNamed( 'Default Folders', aPages ), 'A page not added' );
  Assert.AreEqual( '', OptionsPageNamed( '', aPages ), 'No name' );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestOptionsPageGroups );

end.
