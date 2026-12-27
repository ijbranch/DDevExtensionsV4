{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestTopSearchBarSettingDUnitX;

/// <summary>
/// Tests for <c>TopSearchBarSetting</c>, the IDE's own search-bar-at-the-top value, taken from Plus Pack's
/// <c>PlusPack.Tests.IDETweaksSettings</c> with it.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The search bar setting, read and written below a stand-in <c>Globals</c> key of its own per test under
  /// HKCU, never the IDE's.</summary>
  [ TestFixture ]
  TTestTopSearchBarSetting = class
  private
    /// <summary>The test's stand-in for the IDE's <c>Globals</c> key, below HKCU.</summary>
    FKey: string;
    /// <summary>Writes a value straight into the test's key, creating it.</summary>
    /// <param name="AValue">The text to store as a string value.</param>
    procedure PutString( const AValue: string );
    /// <summary>Writes a DWORD straight into the test's key, which must exist.</summary>
    /// <param name="AValue">The number to store.</param>
    procedure PutInteger( const AValue: Integer );
    /// <summary>Reads the test's key directly.</summary>
    /// <param name="AExists">Whether the key exists.</param>
    /// <param name="AValueExists">Whether it holds <c>TopSearchBar</c>.</param>
    /// <returns>The value's text when it is a string; empty otherwise.</returns>
    function Peek( out AExists, AValueExists: Boolean ): string;
  public
    /// <summary>Chooses a new, empty key.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's key, and the shared parent when it is left empty.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves only the string <c>1</c> reads as the top: no key, no value, <c>0</c>, <c>11</c>, <c> 1</c>,
    /// empty and the DWORD 1 all read as False, so the tick box never shows a value the code did not write.</summary>
    [ Test ]
    procedure Read_OnlyTheStringOneIsTop;
    /// <summary>Proves switching on writes the string <c>1</c> ( creating the key when it is missing, as for a new
    /// <c>-r</c> profile ), and switching off deletes the value rather than writing <c>0</c>.</summary>
    [ Test ]
    procedure Write_OnWritesOne_OffDeletesValue;
    /// <summary>Proves switching off when the key does not exist writes nothing: the key is not created.</summary>
    [ Test ]
    procedure WriteOff_WhenAlreadyOff_CreatesNothing;
    /// <summary>Proves switching on over another text ( <c>0</c> ) or a DWORD replaces it with the string <c>1</c>, the
    /// form the IDE reads.</summary>
    [ Test ]
    procedure WriteOn_OverOtherValue_ReplacesIt;
  end;

implementation

uses
  System.SysUtils,
  System.Win.Registry,
  Winapi.Windows,
  TopSearchBarSetting;

const
  /// <summary>The key every test writes under, below HKCU.</summary>
  cTestRoot = 'Software\GITLAK\DDevExtTests';

{ TTestTopSearchBarSetting }

procedure TTestTopSearchBarSetting.Setup;
begin
  FKey              := cTestRoot + '\' + TGUID.NewGuid.ToString + '\Globals';
end;

procedure TTestTopSearchBarSetting.TearDown;
begin
  var oReg          := TRegistry.Create( KEY_ALL_ACCESS );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    oReg.DeleteKey( ExtractFileDir( FKey ) );
    if oReg.OpenKey( cTestRoot, False ) then
    begin
      var rInfo: TRegKeyInfo;
      var bEmpty    := oReg.GetKeyInfo( rInfo ) and ( rInfo.NumSubKeys = 0 ) and ( rInfo.NumValues = 0 );
      oReg.CloseKey;
      if bEmpty then
        oReg.DeleteKey( cTestRoot );
    end;
  finally
    oReg.Free;
  end;
  // Cleared here, or the per-test leak check charges the string to the test
  FKey              := '';
end;

procedure TTestTopSearchBarSetting.PutString( const AValue: string );
begin
  var oReg          := TRegistry.Create( KEY_ALL_ACCESS );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    Assert.IsTrue( oReg.OpenKey( FKey, True ), 'test key' );
    oReg.WriteString( cTopSearchBarValue, AValue );
  finally
    oReg.Free;
  end;
end;

procedure TTestTopSearchBarSetting.PutInteger( const AValue: Integer );
begin
  var oReg          := TRegistry.Create( KEY_ALL_ACCESS );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    Assert.IsTrue( oReg.OpenKey( FKey, False ), 'test key' );
    oReg.WriteInteger( cTopSearchBarValue, AValue );
  finally
    oReg.Free;
  end;
end;

function TTestTopSearchBarSetting.Peek( out AExists, AValueExists: Boolean ): string;
begin
  Result            := '';
  AValueExists      := False;
  var oReg          := TRegistry.Create( KEY_READ );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    AExists         := oReg.OpenKeyReadOnly( FKey );
    if AExists then
    begin
      AValueExists  := oReg.ValueExists( cTopSearchBarValue );
      if AValueExists and ( oReg.GetDataType( cTopSearchBarValue ) = rdString ) then
        Result      := oReg.ReadString( cTopSearchBarValue );
    end;
  finally
    oReg.Free;
  end;
end;

procedure TTestTopSearchBarSetting.Read_OnlyTheStringOneIsTop;
begin
  Assert.IsFalse( ReadTopSearchBar( FKey ), 'no key' );
  PutString( '1' );
  Assert.IsTrue( ReadTopSearchBar( FKey ), '"1"' );
  var aOthers: TArray<string> := [ '0', '11', ' 1', '' ];
  for var sOther in aOthers do
  begin
    PutString( sOther );
    Assert.IsFalse( ReadTopSearchBar( FKey ), '"' + sOther + '"' );
  end;
  var oReg          := TRegistry.Create( KEY_ALL_ACCESS );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    Assert.IsTrue( oReg.OpenKey( FKey, False ), 'test key' );
    oReg.DeleteValue( cTopSearchBarValue );
  finally
    oReg.Free;
  end;
  Assert.IsFalse( ReadTopSearchBar( FKey ), 'no value' );
  PutInteger( 1 );
  Assert.IsFalse( ReadTopSearchBar( FKey ), 'DWORD 1' );
end;

procedure TTestTopSearchBarSetting.Write_OnWritesOne_OffDeletesValue;
begin
  var bExists, bValueExists: Boolean;
  WriteTopSearchBar( FKey, True );
  Assert.AreEqual( '1', Peek( bExists, bValueExists ), False );
  Assert.IsTrue( bExists and bValueExists, 'key and value made' );
  Assert.IsTrue( ReadTopSearchBar( FKey ), 'reads back' );
  WriteTopSearchBar( FKey, False );
  Peek( bExists, bValueExists );
  Assert.IsTrue( bExists, 'the key stays' );
  Assert.IsFalse( bValueExists, 'the value is deleted, not written as 0' );
  Assert.IsFalse( ReadTopSearchBar( FKey ), 'reads back' );
end;

procedure TTestTopSearchBarSetting.WriteOff_WhenAlreadyOff_CreatesNothing;
begin
  var bExists, bValueExists: Boolean;
  WriteTopSearchBar( FKey, False );
  Peek( bExists, bValueExists );
  Assert.IsFalse( bExists, 'no key created' );
end;

procedure TTestTopSearchBarSetting.WriteOn_OverOtherValue_ReplacesIt;
begin
  var bExists, bValueExists: Boolean;
  PutString( '0' );
  WriteTopSearchBar( FKey, True );
  Assert.AreEqual( '1', Peek( bExists, bValueExists ), False );
  PutInteger( 1 );
  WriteTopSearchBar( FKey, True );
  Assert.AreEqual( '1', Peek( bExists, bValueExists ), False );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestTopSearchBarSetting );

end.
