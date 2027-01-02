{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Tests for <c>CreatedVariables</c>, the Path Compactor's record of the IDE variables it created, which the 32-bit and the
/// 64-bit IDE share.  Each test has a registry key of its own, so the real record is neither read nor written.
/// </summary>
unit TestCreatedVariablesDUnitX;

interface

uses
  DUnitX.TestFramework, CreatedVariables;

type
  /// <summary>Two stores on one key stand for two running IDEs.</summary>
  [ TestFixture ]
  TTestCreatedVariables = class
  private
    /// <summary>The key of this test, under HKCU.</summary>
    FKey: string;
    /// <summary>The record as the 32-bit IDE sees it.</summary>
    FIde32: TCreatedVariables;
    /// <summary>The record as the 64-bit IDE sees it.</summary>
    FIde64: TCreatedVariables;
  public
    /// <summary>Names the test's key and makes a store on it for each IDE.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the stores and deletes the key.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves that variables recorded in two running IDEs are both kept, whichever writes last.  In one shared
    /// setting the later save dropped the other's record, and Remove Unused never offered that variable.</summary>
    [ Test ]
    procedure TwoIdes_BothRecordsAreKept;
    /// <summary>Proves that a variable forgotten in an earlier session and then created again in one IDE is not dropped when
    /// the other, which saw it forgotten, records or forgets something else.</summary>
    [ Test ]
    procedure TwoIdes_CreatedAgain_SurvivesTheOthersChange;
    /// <summary>Proves that a variable one IDE created, the other removed, and the first creates again with the same value is
    /// recorded, with its new places only.  A copy in memory took it for unchanged, so nothing was written.</summary>
    [ Test ]
    procedure TwoIdes_CreatedAgainWithTheSameValue_IsRecorded;
    /// <summary>Proves that a variable from the older lists, forgotten in one IDE in the first session after the update, does not
    /// come back when the other IDE, which read the same lists, records another.</summary>
    [ Test ]
    procedure TwoIdes_OlderLists_ForgottenStaysForgotten;
    /// <summary>Proves the lists are taken over once for both IDEs: when an older build saves them again, the IDE that did not
    /// take them over, and the one that did, both leave a forgotten variable forgotten.</summary>
    [ Test ]
    procedure OlderLists_SavedAgain_AreNotReadAgain;
    /// <summary>Proves that settings without lists end the takeover too, so that lists an older build saves later are not
    /// taken for this record.</summary>
    [ Test ]
    procedure OlderLists_NoneThere_CountAsTakenOver;
    /// <summary>Proves the lists are read as each released build wrote them: the places as recorded; both IDE lists, and the
    /// environment when named there, from the first builds, which kept no places; empty names and entries without a place
    /// are left out.</summary>
    [ Test ]
    procedure OlderLists_PlacesAreKept;
    /// <summary>Proves that a takeover that stopped part way loses nothing: the next one, in either IDE, adds what is missing and
    /// keeps what was recorded since.</summary>
    [ Test ]
    procedure OlderLists_InterruptedTakeover_IsRepeated;
    /// <summary>Proves that a store that cannot be written raises its own exception, from each change and from the takeover, and that
    /// the failed takeover is done later.  Windows refuses a lasting key under a volatile one.</summary>
    [ Test ]
    procedure WriteFails_IsReported_AndTheTakeoverIsNotOver;
    /// <summary>Proves the value and the places come back as recorded, a semicolon in the value included, sorted by name.</summary>
    [ Test ]
    procedure ValueAndPlaces_RoundTrip;
    /// <summary>Proves that recording a variable again with the same value, in either IDE, keeps its earlier places.</summary>
    [ Test ]
    procedure RecordedAgain_PlacesAreJoined;
    /// <summary>Proves that recording a variable again with another value drops its earlier places: the variable there was deleted
    /// since, and one found there now is the user's.  Remove Unused offered to delete it.</summary>
    [ Test ]
    procedure RecordedAgainWithAnotherValue_EarlierPlacesAreDropped;
    /// <summary>Proves that a machine without a record gives an empty list, and that forgetting what is not recorded is no
    /// failure.</summary>
    [ Test ]
    procedure NothingRecorded_ListIsEmpty;
    /// <summary>Proves a record damaged by hand is left out, the ones beside it are not, and it can be recorded again.</summary>
    [ Test ]
    procedure DamagedRecord_IsLeftOut;
    /// <summary>Proves a record that could never be used is refused as a programming error and not written.</summary>
    [ Test ]
    procedure Add_WithoutNameOrPlace_IsRefused;
    /// <summary>Proves that an IDE started with <c>-r</c> neither sees nor can drop what the normal profile recorded, nor the
    /// reverse.  Remove Unused judged the records against the running profile's variables, found them gone and forgot them
    /// all.</summary>
    [ Test ]
    procedure OtherProfile_HasItsOwnRecord;
    /// <summary>Proves records as versions up to 4.1.5 wrote them, which name no profile, are the normal profile's and are
    /// used there as before, and that such a version does not see another profile's.</summary>
    [ Test ]
    procedure OlderVersionsRecord_BelongsToTheNormalProfile;
    /// <summary>Proves the lists in the settings file, which all profiles share, wait for the normal profile when another one
    /// starts first.</summary>
    [ Test ]
    procedure OlderLists_NotTakenByAnotherProfile;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Win.Registry, SimpleXmlIntf, SimpleXmlImport, PathCompactorEnvVars;

const
  /// <summary>The key every test writes under, below HKCU.</summary>
  cTestRoot         = 'Software\GITLAK\DDevExtTests';
  /// <summary>The IDE's base key, in the normal profile.</summary>
  cNormalKey        = 'Software\Embarcadero\BDS\37.0';
  /// <summary>The IDE's base key after <c>bds.exe -rTest</c>.</summary>
  cTestKey          = 'Software\Embarcadero\Test\37.0';

/// <summary>Makes one record.</summary>
/// <param name="AName">The variable.</param>
/// <param name="AValue">Its value.</param>
/// <param name="ALocations">Its places.</param>
/// <returns>The record.</returns>
function Variable( const AName, AValue: string; ALocations: TVariableLocations = [ vlIde32, vlIde64 ] ): TCreatedVariable;
begin
  Result.Name       := AName;
  Result.Value      := AValue;
  Result.Locations  := ALocations;
end;

/// <summary>Writes the records as text, in the order the store gives them.</summary>
/// <param name="AVariables">The store.</param>
/// <returns>NAME=places:value for each, separated by a bar; a place is its ordinal.</returns>
function AsText( AVariables: TCreatedVariables ): string;
begin
  Result            := '';
  for var Item in AVariables.List do
  begin
    if Result <> '' then
      Result        := Result + '|';
    Result          := Result + Item.Name + '=';
    for var Location in Item.Locations do
      Result        := Result + IntToStr( Ord( Location ) );
    Result          := Result + ':' + Item.Value;
  end;
end;

/// <summary>Makes the Path Compactor's settings as builds up to 4.18.10 saved it.</summary>
/// <param name="ANames">The list of variables; empty leaves all three lists out.</param>
/// <param name="AInEnvironment">The list of those in the environment.</param>
/// <param name="APlaces">The list of places, NAME=bitmask.</param>
/// <returns>The document, whose root is the Path Compactor's node; a node does not keep its document.</returns>
function Settings( const ANames, AInEnvironment, APlaces: string ): IXmlDocument;
begin
  Result            := NewXmlDocument;
  Result.DocumentElement := Result.CreateElement( 'PathCompactor', '' );
  var Node          := Result.DocumentElement;
  Node.AddChild( 'WriteUserEnvironment' ).Attributes[ 'Value' ] := 'False';
  if ANames = '' then
    Exit;
  Node.AddChild( 'CreatedVariables' ).Text := ANames;
  Node.AddChild( 'CreatedEnvironmentVariables' ).Text := AInEnvironment;
  Node.AddChild( 'CreatedVariableLocations' ).Text := APlaces;
end;

/// <summary>Takes the older lists over, as an IDE does when it loads its settings.</summary>
/// <param name="AVariables">The IDE's store.</param>
/// <param name="ASettings">The settings document, held for the length of the call.</param>
procedure TakeOver( AVariables: TCreatedVariables; const ASettings: IXmlDocument );
begin
  AVariables.TakeOverLists( ASettings.DocumentElement );
end;

{ TTestCreatedVariables }

procedure TTestCreatedVariables.Setup;
begin
  FKey              := cTestRoot + '\' + TGUID.NewGuid.ToString;
  FIde32            := TCreatedVariables.Create( FKey );
  FIde64            := TCreatedVariables.Create( FKey );
end;

procedure TTestCreatedVariables.TearDown;
begin
  FreeAndNil( FIde64 );
  FreeAndNil( FIde32 );
  var Registry      := TRegistry.Create;
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.KeyExists( FKey ) then
      Assert.IsTrue( Registry.DeleteKey( FKey ), FKey );
    if Registry.OpenKey( cTestRoot, False ) then
    begin
      var Info      : TRegKeyInfo;
      var IsEmpty   := Registry.GetKeyInfo( Info ) and ( Info.NumSubKeys = 0 ) and ( Info.NumValues = 0 );
      Registry.CloseKey;
      if IsEmpty then
        Registry.DeleteKey( cTestRoot );
    end;
  finally
    Registry.Free;
  end;
  // the fixture outlives the test: a string kept here counts as memory the test leaked
  FKey              := '';
end;

procedure TTestCreatedVariables.TwoIdes_BothRecordsAreKept;
begin
  FIde32.Add( Variable( 'OLD', 'D:\Old' ) );
  FIde64.Add( Variable( 'LIBB', 'D:\B' ) );
  FIde32.Add( Variable( 'LIBA', 'D:\A' ) );
  FIde64.Add( Variable( 'LIBC', 'D:\C' ) );
  Assert.AreEqual( 'LIBA=01:D:\A|LIBB=01:D:\B|LIBC=01:D:\C|OLD=01:D:\Old', AsText( FIde32 ), 'the 32-bit IDE' );
  Assert.AreEqual( AsText( FIde32 ), AsText( FIde64 ), 'the 64-bit IDE sees the same' );
end;

procedure TTestCreatedVariables.TwoIdes_CreatedAgain_SurvivesTheOthersChange;
begin
  FIde32.Add( Variable( 'LIBX', 'D:\X' ) );
  FIde32.Add( Variable( 'OLD', 'D:\Old' ) );
  FIde32.Forget( 'LIBX' );
  Assert.AreEqual( 'OLD=01:D:\Old', AsText( FIde32 ) );
  FIde64.Add( Variable( 'LIBX', 'D:\X' ) );
  FIde32.Add( Variable( 'LIBA', 'D:\A' ) );
  FIde32.Forget( 'old' );
  Assert.AreEqual( 'LIBA=01:D:\A|LIBX=01:D:\X', AsText( FIde64 ) );
end;

procedure TTestCreatedVariables.TwoIdes_CreatedAgainWithTheSameValue_IsRecorded;
begin
  FIde64.Add( Variable( 'LIBX', 'D:\X', [ vlIde32, vlIde64, vlUserEnvironment ] ) );
  Assert.AreEqual( 'LIBX=012:D:\X', AsText( FIde32 ) );
  FIde32.Forget( 'LIBX' );
  FIde64.Add( Variable( 'LIBX', 'D:\X' ) );
  Assert.AreEqual( 'LIBX=01:D:\X', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.TwoIdes_OlderLists_ForgottenStaysForgotten;
begin
  var Lists         := Settings( 'LIBX;LIBY', '', '' );
  TakeOver( FIde32, Lists );
  TakeOver( FIde64, Lists );
  FIde64.Forget( 'LIBX' );
  FIde32.Add( Variable( 'LIBA', 'D:\A' ) );
  Assert.AreEqual( 'LIBA=01:D:\A|LIBY=01:', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.OlderLists_SavedAgain_AreNotReadAgain;
begin
  TakeOver( FIde32, Settings( 'LIBX;LIBY', '', '' ) );
  FIde32.Forget( 'LIBX' );
  TakeOver( FIde64, Settings( 'LIBX;LIBY;LIBZ', '', '' ) );
  TakeOver( FIde32, Settings( 'LIBX;LIBY;LIBZ', '', '' ) );
  Assert.AreEqual( 'LIBY=01:', AsText( FIde64 ) );
end;

procedure TTestCreatedVariables.OlderLists_NoneThere_CountAsTakenOver;
begin
  TakeOver( FIde32, Settings( '', '', '' ) );
  TakeOver( FIde64, Settings( 'LIBX', '', '' ) );
  Assert.AreEqual( '', AsText( FIde64 ) );
end;

procedure TTestCreatedVariables.OlderLists_PlacesAreKept;
begin
  TakeOver( FIde32, Settings( 'FIRST;ENV;;PLACED;NONE', 'ENV;PLACED', 'PLACED=2;NONE=0' ) );
  Assert.AreEqual( 'ENV=012:|FIRST=01:|PLACED=1:', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.OlderLists_InterruptedTakeover_IsRepeated;
begin
  // As it is left when the IDE ends after the first variable: the end of the takeover is written last
  FIde32.Add( Variable( 'LIBX', '' ) );
  FIde32.Add( Variable( 'LIBY', 'D:\New', [ vlIde64 ] ) );
  TakeOver( FIde64, Settings( 'LIBX;LIBY;LIBZ', '', '' ) );
  Assert.AreEqual( 'LIBX=01:|LIBY=1:D:\New|LIBZ=01:', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.WriteFails_IsReported_AndTheTakeoverIsNotOver;
begin
  var Key           : HKEY;
  // The keys above it must be lasting ones
  FIde32.Forget( 'NOT_RECORDED' );
  var Registry      := TRegistry.Create;
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    Assert.IsTrue( Registry.DeleteKey( FKey ) );
  finally
    Registry.Free;
  end;
  Assert.AreEqual( ERROR_SUCCESS, Integer( RegCreateKeyEx( HKEY_CURRENT_USER, PChar( FKey ), 0, nil, REG_OPTION_VOLATILE,
        KEY_WRITE, nil, Key, nil ) ) );
  RegCloseKey( Key );
  Assert.WillRaise(
    procedure
    begin
      FIde32.Add( Variable( 'LIBX', 'D:\X' ) );
    end, ECreatedVariablesError, 'recorded' );
  Assert.WillRaise(
    procedure
    begin
      TakeOver( FIde32, Settings( 'LIBX', '', '' ) );
    end, ECreatedVariablesError, 'taken over' );
  Assert.AreEqual( '', AsText( FIde32 ) );
  Assert.AreEqual( ERROR_SUCCESS, Integer( RegDeleteKey( HKEY_CURRENT_USER, PChar( FKey ) ) ), 'nothing was made under it' );
  TakeOver( FIde32, Settings( 'LIBX', '', '' ) );
  Assert.AreEqual( 'LIBX=01:', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.ValueAndPlaces_RoundTrip;
begin
  FIde32.Add( Variable( 'SRC', 'D:\R&D <x>;y=1', [ vlIde64, vlUserEnvironment ] ) );
  FIde32.Add( Variable( 'NOVALUE', '', [ vlIde32 ] ) );
  Assert.AreEqual( 'NOVALUE=0:|SRC=12:D:\R&D <x>;y=1', AsText( FIde64 ) );
end;

procedure TTestCreatedVariables.RecordedAgain_PlacesAreJoined;
begin
  FIde32.Add( Variable( 'SRC', 'D:\Same', [ vlIde32, vlIde64 ] ) );
  FIde64.Add( Variable( 'src', 'd:\same', [ vlUserEnvironment ] ) );
  Assert.AreEqual( 'SRC=012:d:\same', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.RecordedAgainWithAnotherValue_EarlierPlacesAreDropped;
begin
  FIde32.Add( Variable( 'SRC', 'D:\Old', [ vlIde32, vlIde64 ] ) );
  FIde64.Add( Variable( 'SRC', 'D:\New', [ vlIde64 ] ) );
  Assert.AreEqual( 'SRC=1:D:\New', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.NothingRecorded_ListIsEmpty;
begin
  Assert.AreEqual( '', AsText( FIde32 ) );
  FIde32.Add( Variable( 'LIBA', 'D:\A' ) );
  FIde32.Forget( 'NOT_RECORDED' );
  Assert.AreEqual( 'LIBA=01:D:\A', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.DamagedRecord_IsLeftOut;
begin
  FIde32.Add( Variable( 'GOOD', 'D:\G' ) );
  var Registry      := TRegistry.Create;
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    Assert.IsTrue( Registry.OpenKey( FKey + '\CreatedVariables', False ) );
    Registry.WriteString( 'NOPLACE', '0;D:\A' );
    Registry.WriteString( 'TEXT', 'D:\B' );
    Registry.WriteString( 'WORD', 'x;D:\C' );
    Registry.WriteString( 'EMPTY', '' );
    Registry.WriteInteger( 'NUMBER', 3 );
  finally
    Registry.Free;
  end;
  Assert.AreEqual( 'GOOD=01:D:\G', AsText( FIde32 ) );
  FIde32.Add( Variable( 'NUMBER', 'D:\N', [ vlIde32 ] ) );
  Assert.AreEqual( 'GOOD=01:D:\G|NUMBER=0:D:\N', AsText( FIde64 ) );
end;

procedure TTestCreatedVariables.Add_WithoutNameOrPlace_IsRefused;
begin
  Assert.WillRaise(
    procedure
    begin
      FIde32.Add( Variable( '', 'D:\A' ) );
    end, EArgumentException );
  Assert.WillRaise(
    procedure
    begin
      FIde32.Add( Variable( 'LIBA', 'D:\A', [ ] ) );
    end, EArgumentException );
  Assert.AreEqual( '', AsText( FIde32 ) );
end;

procedure TTestCreatedVariables.OtherProfile_HasItsOwnRecord;
begin
  var Normal        := TCreatedVariables.CreateForIde( FKey, cNormalKey );
  var Test          := TCreatedVariables.CreateForIde( FKey, cTestKey );
  try
    Normal.Add( Variable( 'LIBA', 'D:\A' ) );
    Assert.AreEqual( '', AsText( Test ), 'not seen' );
    Test.Forget( 'LIBA' );
    Test.Add( Variable( 'LIBB', 'D:\B' ) );
    Assert.AreEqual( 'LIBA=01:D:\A', AsText( Normal ), 'not dropped' );
    Assert.AreEqual( 'LIBB=01:D:\B', AsText( Test ) );
    Normal.Forget( 'LIBB' );
    Assert.AreEqual( 'LIBB=01:D:\B', AsText( Test ), 'nor the other way' );
  finally
    Test.Free;
    Normal.Free;
  end;
end;

procedure TTestCreatedVariables.OlderVersionsRecord_BelongsToTheNormalProfile;
begin
  var Registry      := TRegistry.Create;
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    Assert.IsTrue( Registry.OpenKey( FKey + '\CreatedVariables', True ) );
    Registry.WriteString( 'LIBX', '7;D:\X' );
  finally
    Registry.Free;
  end;
  var Normal        := TCreatedVariables.CreateForIde( FKey, cNormalKey );
  var Test          := TCreatedVariables.CreateForIde( FKey, cTestKey );
  try
    Assert.AreEqual( '', AsText( Test ), 'another profile leaves it alone' );
    Test.Add( Variable( 'LIBY', 'D:\Y' ) );
    Assert.AreEqual( 'LIBX=012:D:\X', AsText( Normal ) );
    Assert.AreEqual( 'LIBX=012:D:\X', AsText( FIde32 ), 'the older version reads the same key' );
    Normal.Forget( 'LIBX' );
    Assert.AreEqual( '', AsText( FIde32 ) );
  finally
    Test.Free;
    Normal.Free;
  end;
end;

procedure TTestCreatedVariables.OlderLists_NotTakenByAnotherProfile;
begin
  var Normal        := TCreatedVariables.CreateForIde( FKey, cNormalKey );
  var Test          := TCreatedVariables.CreateForIde( FKey, cTestKey );
  try
    TakeOver( Test, Settings( 'LIBX', '', '' ) );
    Assert.AreEqual( '', AsText( Test ) );
    TakeOver( Normal, Settings( 'LIBX', '', '' ) );
    Assert.AreEqual( 'LIBX=01:', AsText( Normal ) );
  finally
    Test.Free;
    Normal.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestCreatedVariables );

end.
