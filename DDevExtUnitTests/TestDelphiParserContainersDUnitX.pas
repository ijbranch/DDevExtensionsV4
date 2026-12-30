{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>DelphiParserContainers</c> - <c>THashtable</c>, which the
/// preprocessor keeps its symbol tables in.  Covers key lookup, case sensitivity and
/// ownership-aware removal.
/// </summary>
/// <remarks>
/// Converted from the retired console harness <c>TestDelphiParserContainers.pas</c>.
/// The owning <c>THashtable</c> frees the objects it holds, so the tests hand it new
/// instances and never free them themselves; FastMM5 would report a double free or a
/// leak if ownership were wrong.
/// </remarks>
unit TestDelphiParserContainersDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the parser's hash table.</summary>
  [ TestFixture ]
  TTestDelphiParserContainers = class
  public
    /// <summary>
    /// Proves a case-insensitive owning hashtable finds keys in any casing, returns the
    /// stored object for a key and nil for a missing one, and that Remove deletes the
    /// entry and drops the count.  The preprocessor's define table is built this way,
    /// so <c>{$IFDEF debug}</c> must find <c>DEBUG</c>.
    /// </summary>
    [ Test ]
    procedure TestHashtableCaseInsensitive;
    /// <summary>Proves a case-sensitive hashtable finds the exact casing and rejects a different one.</summary>
    [ Test ]
    procedure TestHashtableCaseSensitive;
  end;

implementation

uses
  System.SysUtils, System.Classes, DelphiParserContainers;

{ TTestDelphiParserContainers }

procedure TTestDelphiParserContainers.TestHashtableCaseInsensitive;
begin
  var oTable        := THashtable.Create( False { CaseSensitive }, True { OwnsObjects } );
  try
    var oAlpha      := TObject.Create;
    oTable.Add( 'alpha', oAlpha );
    oTable.Add( 'beta', TObject.Create );
    Assert.AreEqual<Integer>( 2, oTable.Count, 'count after two adds' );
    Assert.IsTrue( oTable.Contains( 'alpha' ), 'contains alpha' );
    Assert.IsTrue( oTable.Contains( 'ALPHA' ), 'case-insensitive: contains ALPHA' );
    Assert.AreSame( oAlpha, oTable.Values[ 'alpha' ], 'Values[ alpha ] is the stored object' );
    Assert.IsNull( oTable.Values[ 'missing' ], 'a missing key returns nil' );

    oTable.Remove( 'alpha' );
    Assert.IsFalse( oTable.Contains( 'alpha' ), 'alpha removed' );
    Assert.AreEqual<Integer>( 1, oTable.Count, 'count after remove' );
  finally
    oTable.Free;
  end;
end;

procedure TTestDelphiParserContainers.TestHashtableCaseSensitive;
begin
  var oTable        := THashtable.Create( True { CaseSensitive }, True { OwnsObjects } );
  try
    oTable.Add( 'Key', TObject.Create );
    Assert.IsTrue( oTable.Contains( 'Key' ), 'contains the exact-case Key' );
    Assert.IsFalse( oTable.Contains( 'key' ), 'case-sensitive: does not contain key' );
  finally
    oTable.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDelphiParserContainers );

end.

