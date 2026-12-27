{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestSmartDesktopCoreDUnitX;

/// <summary>
/// Tests for <c>SmartDesktopCore</c>, Smart Desktop's rules, taken from Plus Pack's
/// <c>PlusPack.Tests.DesktopSettings</c> with it, plus the value-scoped Session write.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Smart Desktop's rules: the monitor-count rows, the stored form of the choices, the Session values chosen
  /// for a start-up, the desktop files found in a folder ( a temporary folder per test ), and the registry write ( a
  /// stand-in Session key of its own per test under HKCU, never the IDE's ).</summary>
  [ TestFixture ]
  TTestSmartDesktopCore = class
  private
    /// <summary>The test's stand-in for the IDE's <c>Session</c> key, below HKCU.</summary>
    FKey: string;
    /// <summary>The test's temporary folder.</summary>
    FFolder: string;
    /// <summary>Reads a string value of the test's key directly.</summary>
    /// <param name="AName">The value's name.</param>
    /// <returns>Its text, or <c>&lt;none&gt;</c> when the key or value does not exist.</returns>
    function Peek( const AName: string ): string;
  public
    /// <summary>Chooses a new, empty key and makes a new, empty folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's key ( and the shared parent when left empty ) and folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the rows: 1, 2 and 3 monitors their own, 4 and more the last row, and a count below 1 refused as
    /// the bug it would be.</summary>
    [ Test ]
    procedure RowFor_ClampsAndRefusesZero;
    /// <summary>Proves the stored form: new settings are on with nothing chosen; every choice saved is read back in its
    /// own row and kind after a <c>CommaText</c> round trip ( how the settings file holds the list ), under the key
    /// names Plus Pack stored; nothing chosen stores no line; a hand-edited name with spaces round it is trimmed and a
    /// line naming no row and kind is ignored.</summary>
    [ Test ]
    procedure Choices_SaveLoad_RoundTrip;
    /// <summary>Proves the Session values for a start-up: the row for the monitor count only, each kind under the name
    /// Delphi 13 reads, then DesktopName from the Startup desktop, or from the Editing one when no Startup desktop
    /// applies ( as XE Plus Pack did ), and the desktop written as its file names it.</summary>
    [ Test ]
    procedure SessionWrites_RowKindsAndOrder;
    /// <summary>Proves nothing is written when switched off or when nothing is chosen, and a desktop whose file has gone
    /// is left out.</summary>
    [ Test ]
    procedure SessionWrites_OffEmptyOrMissing_Nothing;
    /// <summary>Proves the desktops in a folder: the <c>.dst</c> files' names without extension, sorted without regard
    /// to case, other files ( a longer extension included ) ignored, and none for a missing folder.</summary>
    [ Test ]
    procedure DesktopsIn_DstOnlySorted;
    /// <summary>Proves the write is value-scoped: the values asked for are written, a value already there is replaced,
    /// and the key's other values stay as they were ( the key is never recreated ).</summary>
    [ Test ]
    procedure WriteSessionValues_WritesOnlyItsValues;
    /// <summary>Proves nothing to write opens nothing: a key that does not exist is not created.</summary>
    [ Test ]
    procedure WriteSessionValues_NothingToWrite_CreatesNoKey;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Win.Registry, Winapi.Windows,
  SmartDesktopCore;

const
  /// <summary>The key every test writes under, below HKCU.</summary>
  cTestRoot         = 'Software\GITLAK\DDevExtTests';
  /// <summary>What <see cref="TTestSmartDesktopCore.Peek"/> returns for a missing key or value.</summary>
  cNone             = '<none>';

{ TTestSmartDesktopCore }

procedure TTestSmartDesktopCore.Setup;
begin
  FKey              := cTestRoot + '\' + TGUID.NewGuid.ToString + '\Session';
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtTests-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );
end;

procedure TTestSmartDesktopCore.TearDown;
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
  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  // Cleared here, or the per-test leak check charges the strings to the test
  FKey              := '';
  FFolder           := '';
end;

function TTestSmartDesktopCore.Peek( const AName: string ): string;
begin
  Result            := cNone;
  var oReg          := TRegistry.Create( KEY_READ );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    if oReg.OpenKeyReadOnly( FKey ) and oReg.ValueExists( AName ) then
      Result        := oReg.ReadString( AName );
  finally
    oReg.Free;
  end;
end;

procedure TTestSmartDesktopCore.RowFor_ClampsAndRefusesZero;
begin
  Assert.AreEqual( 1, Integer( TSmartDesktopSettings.RowFor( 1 ) ) );
  Assert.AreEqual( 2, Integer( TSmartDesktopSettings.RowFor( 2 ) ) );
  Assert.AreEqual( 3, Integer( TSmartDesktopSettings.RowFor( 3 ) ) );
  Assert.AreEqual( 4, Integer( TSmartDesktopSettings.RowFor( 4 ) ) );
  Assert.AreEqual( 4, Integer( TSmartDesktopSettings.RowFor( 9 ) ) );
  Assert.WillRaise(
    procedure
    begin
      TSmartDesktopSettings.RowFor( 0 );
    end, EArgumentOutOfRangeException );
end;

procedure TTestSmartDesktopCore.Choices_SaveLoad_RoundTrip;
begin
  var oIn           := TSmartDesktopSettings.Create;
  var oOut          := TSmartDesktopSettings.Create;
  var oStored       := TStringList.Create;
  var oReloaded     := TStringList.Create;
  try
    Assert.IsTrue( oOut.Enabled, 'default on' );
    Assert.AreEqual( '', oOut.Choice[ 2, dkDebug ], 'default nothing chosen' );
    oIn.SaveChoices( oStored );
    Assert.AreEqual( 0, oStored.Count, 'nothing chosen stores nothing' );

    oIn.Choice[ 1, dkStartup ] := 'Laptop Start';
    oIn.Choice[ 2, dkEditing ] := 'Two Screens';
    oIn.Choice[ 2, dkDebug ] := 'Two Screens, Debug';
    oIn.Choice[ 4, dkEditing ] := 'Wall';
    oIn.SaveChoices( oStored );
    // The settings file holds the list as CommaText
    oReloaded.CommaText := oStored.CommaText;
    oOut.Choice[ 3, dkDebug ] := 'stale';
    oOut.LoadChoices( oReloaded );
    Assert.AreEqual( 'Laptop Start', oOut.Choice[ 1, dkStartup ] );
    Assert.AreEqual( '', oOut.Choice[ 1, dkEditing ] );
    Assert.AreEqual( 'Two Screens', oOut.Choice[ 2, dkEditing ] );
    Assert.AreEqual( 'Two Screens, Debug', oOut.Choice[ 2, dkDebug ] );
    Assert.AreEqual( '', oOut.Choice[ 3, dkDebug ], 'a row not stored loads as Delphi''s own' );
    Assert.AreEqual( 'Wall', oOut.Choice[ 4, dkEditing ] );
    // The stored names are a contract with every saved setting: a rename would lose them silently
    Assert.AreEqual( 'Two Screens, Debug', oReloaded.Values[ 'Monitors2.Debug' ] );
    Assert.AreEqual( 'Laptop Start', oReloaded.Values[ 'Monitors1.Startup' ] );
    Assert.AreEqual( 4, oReloaded.Count, 'one line per choice' );

    oReloaded.Values[ 'Monitors3.Editing' ] := '  Padded  ';
    oReloaded.Add( 'Monitors9.Editing=Nowhere' );
    oOut.LoadChoices( oReloaded );
    Assert.AreEqual( 'Padded', oOut.Choice[ 3, dkEditing ] );
    Assert.WillRaise(
      procedure
      begin
        oOut.LoadChoices( nil );
      end, EArgumentNilException );
  finally
    oReloaded.Free;
    oStored.Free;
    oOut.Free;
    oIn.Free;
  end;
end;

procedure TTestSmartDesktopCore.SessionWrites_RowKindsAndOrder;
begin
  var oSettings     := TSmartDesktopSettings.Create;
  try
    oSettings.Choice[ 1, dkEditing ] := 'One';
    oSettings.Choice[ 2, dkStartup ] := 'two start';
    oSettings.Choice[ 2, dkEditing ] := 'Two Edit';
    oSettings.Choice[ 2, dkDebug ] := 'Two Debug';
    oSettings.Choice[ 4, dkDebug ] := 'Many Debug';
    var saAvailable: TArray<string> := [ 'One', 'Two Start', 'Two Edit', 'Two Debug', 'Many Debug' ];

    var aWrites     := oSettings.SessionWrites( 2, saAvailable );
    Assert.AreEqual( 4, Length( aWrites ) );
    Assert.AreEqual( 'StartupDesktopName', aWrites[ 0 ].Key );
    Assert.AreEqual( 'Two Start', aWrites[ 0 ].Value, 'written as the file names it' );
    Assert.AreEqual( 'DefaultDesktopName', aWrites[ 1 ].Key );
    Assert.AreEqual( 'Two Edit', aWrites[ 1 ].Value );
    Assert.AreEqual( 'RuntimeDesktopName', aWrites[ 2 ].Key );
    Assert.AreEqual( 'Two Debug', aWrites[ 2 ].Value );
    Assert.AreEqual( 'DesktopName', aWrites[ 3 ].Key );
    Assert.AreEqual( 'Two Start', aWrites[ 3 ].Value, 'the Startup desktop opens' );

    // No Startup desktop: Delphi opens with the Editing one
    aWrites         := oSettings.SessionWrites( 1, saAvailable );
    Assert.AreEqual( 2, Length( aWrites ) );
    Assert.AreEqual( 'DefaultDesktopName', aWrites[ 0 ].Key );
    Assert.AreEqual( 'One', aWrites[ 0 ].Value );
    Assert.AreEqual( 'DesktopName', aWrites[ 1 ].Key );
    Assert.AreEqual( 'One', aWrites[ 1 ].Value );

    // Debug only, on the 4-or-more row: nothing to open with
    aWrites         := oSettings.SessionWrites( 6, saAvailable );
    Assert.AreEqual( 1, Length( aWrites ) );
    Assert.AreEqual( 'RuntimeDesktopName', aWrites[ 0 ].Key );
    Assert.AreEqual( 'Many Debug', aWrites[ 0 ].Value );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSmartDesktopCore.SessionWrites_OffEmptyOrMissing_Nothing;
begin
  var oSettings     := TSmartDesktopSettings.Create;
  try
    Assert.AreEqual( 0, Length( oSettings.SessionWrites( 1, [ 'A' ] ) ), 'nothing chosen' );
    oSettings.Choice[ 1, dkEditing ] := 'A';
    oSettings.Choice[ 1, dkDebug ] := 'Gone';
    var aWrites     := oSettings.SessionWrites( 1, [ 'A' ] );
    Assert.AreEqual( 2, Length( aWrites ), 'the missing desktop left out' );
    Assert.AreEqual( 'DefaultDesktopName', aWrites[ 0 ].Key );
    Assert.AreEqual( 'A', aWrites[ 0 ].Value );
    Assert.AreEqual( 'DesktopName', aWrites[ 1 ].Key );
    oSettings.Enabled := False;
    Assert.AreEqual( 0, Length( oSettings.SessionWrites( 1, [ 'A' ] ) ), 'switched off' );
  finally
    oSettings.Free;
  end;
end;

procedure TTestSmartDesktopCore.DesktopsIn_DstOnlySorted;
begin
  for var sName in [ 'beta.dst', 'Alpha.dst', 'gamma.DST', 'notes.txt', 'longer.dstx', 'Debug Layout.dst' ] do
    TFile.WriteAllText( TPath.Combine( FFolder, sName ), '[Main Window]' );
  var saDesktops    := TSmartDesktopSettings.DesktopsIn( FFolder );
  Assert.AreEqual( 4, Length( saDesktops ), string.Join( '|', saDesktops ) );
  Assert.AreEqual( 'Alpha', saDesktops[ 0 ] );
  Assert.AreEqual( 'beta', saDesktops[ 1 ] );
  Assert.AreEqual( 'Debug Layout', saDesktops[ 2 ] );
  Assert.AreEqual( 'gamma', saDesktops[ 3 ] );
  Assert.AreEqual( 0, Length( TSmartDesktopSettings.DesktopsIn( TPath.Combine( FFolder, 'missing' ) ) ) );
end;

procedure TTestSmartDesktopCore.WriteSessionValues_WritesOnlyItsValues;
begin
  var oReg          := TRegistry.Create( KEY_ALL_ACCESS );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    Assert.IsTrue( oReg.OpenKey( FKey, True ), 'test key' );
    oReg.WriteString( 'DesktopName', 'Old' );
    oReg.WriteString( 'SomethingElse', 'Keep me' );
  finally
    oReg.Free;
  end;
  WriteSessionValues( FKey, [ TSessionWrite.Create( 'DefaultDesktopName', 'Two Edit' ),
    TSessionWrite.Create( 'DesktopName', 'Two Edit' ) ] );
  Assert.AreEqual( 'Two Edit', Peek( 'DefaultDesktopName' ) );
  Assert.AreEqual( 'Two Edit', Peek( 'DesktopName' ), 'replaced' );
  Assert.AreEqual( 'Keep me', Peek( 'SomethingElse' ), 'another value left alone' );
  Assert.AreEqual( cNone, Peek( 'RuntimeDesktopName' ), 'nothing written that was not asked for' );
end;

procedure TTestSmartDesktopCore.WriteSessionValues_NothingToWrite_CreatesNoKey;
begin
  WriteSessionValues( FKey, nil );
  var oReg          := TRegistry.Create( KEY_READ );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    Assert.IsFalse( oReg.KeyExists( FKey ), 'no key created' );
  finally
    oReg.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestSmartDesktopCore );

end.
