{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>VersionInfoKeys</c>, the <c>VerInfo_Keys</c> parser behind the Set
/// Version Info dialog and the "Last Compile" stamp written after every compile.
/// </summary>
unit TestVersionInfoKeysDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising <c>VersionInfoKeys</c>.</summary>
  [ TestFixture ]
  TTestVersionInfoKeys = class
  public
    /// <summary>
    /// Proves an apostrophe in a value does not merge the keys after it.  The RTL
    /// <c>ExtractStrings</c> used before treated <c>'</c> as a quote and returned one item for
    /// everything from <c>Ian's</c> to the end, so FileVersion read back blank.
    /// </summary>
    [ Test ]
    procedure TestApostropheDoesNotMergeKeys;
    /// <summary>Proves a double quote inside a value is kept verbatim and does not merge keys either.</summary>
    [ Test ]
    procedure TestDoubleQuoteKept;
    /// <summary>
    /// Proves setting a key to an empty value keeps it as <c>Name=</c>.  <c>TStrings.Values</c>
    /// deletes the line instead, which stripped the IDE's blank keys from the project.
    /// </summary>
    [ Test ]
    procedure TestEmptyValueKeepsKey;
    /// <summary>
    /// Proves updating the same key repeatedly replaces it rather than appending: with the old
    /// parser "Last Compile" was appended once per compile when an earlier value held an apostrophe.
    /// </summary>
    [ Test ]
    procedure TestRepeatedUpdateDoesNotGrow;
    /// <summary>Proves an unchanged update round-trips the original string byte for byte.</summary>
    [ Test ]
    procedure TestRoundTripUnchanged;
    /// <summary>
    /// Proves an icon beside the project is stored as a bare file name.  The folder used to be passed
    /// to <c>ExtractRelativePath</c> without a trailing delimiter, which takes the folder of its first
    /// argument, so the path came back relative to the project folder's PARENT ( <c>proj\icon.ico</c> ),
    /// which the IDE resolved to <c>C:\proj\proj\icon.ico</c>.
    /// </summary>
    [ Test ]
    procedure TestIconBesideProjectIsBareName;
    /// <summary>
    /// Proves an icon in a subfolder and one in a sibling folder are stored relative to the project
    /// folder, so resolving the stored value against that folder gives the original file back.
    /// </summary>
    [ Test ]
    procedure TestIconPathResolvesBackToFile;
    /// <summary>
    /// An icon on another drive or UNC share has no relative path, so it is stored whole; a project path that differs
    /// only in case from the icon's still gives the bare name ( file names compare without regard to case ).
    /// </summary>
    [ Test ]
    procedure TestIconOnAnotherDriveOrCaseIsHandled;
    /// <summary>Proves an icon of the IDE itself ( the default icon ) is stored as <c>$(BDS)\...</c>, with or without a
    /// delimiter on the root and whatever its case, and any other icon relative to the project.  The 64-bit IDE compared
    /// with <c>bin64</c>, so it wrote this PC's installation path into the project.</summary>
    [ Test ]
    procedure TestIconOfTheIdeKeepsTheMacro;
    /// <summary>
    /// Proves a value with a <c>;</c> is refused and the keys stay as they were.  It was joined in as it stood, so the
    /// rest of the text became a key of its own, and each later Apply added another.
    /// </summary>
    [ Test ]
    procedure TestValueWithASemicolonIsRefused;
    /// <summary>
    /// Proves a value written in the order of <c>TOwnersFirst</c>, where it differs, is stored only at the level that
    /// owned it.  Debug and Release came before the platform settings they inherit from, so one Apply gave each its own
    /// copy, and a later change in Project Options for all configurations no longer reached them ( seen live on the
    /// sample project, 2026-12-24 ).
    /// </summary>
    [ Test ]
    procedure TestOneWriteStaysWithTheOwner;
    /// <summary>Proves each configuration comes once, and its platforms before its children.</summary>
    [ Test ]
    procedure TestOwnersFirstVisitsEachOnce;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections, VersionInfoKeys;

const
  cKeys             = 'CompanyName=Ian''s Co;FileDescription=Tool;FileVersion=1.2.3.4;LegalTrademarks=;Comments=';

procedure TTestVersionInfoKeys.TestApostropheDoesNotMergeKeys;
begin
  var oList         := TStringList.Create;
  try
    SplitVersionInfoKeys( cKeys, oList );
    Assert.AreEqual( 5, oList.Count );
    Assert.AreEqual( 'Ian''s Co', oList.Values[ 'CompanyName' ] );
    Assert.AreEqual( '1.2.3.4', oList.Values[ 'FileVersion' ] );
  finally
    oList.Free;
  end;
end;

procedure TTestVersionInfoKeys.TestDoubleQuoteKept;
begin
  var oList         := TStringList.Create;
  try
    SplitVersionInfoKeys( 'FileDescription=The "Pro" tool;ProductName=X', oList );
    Assert.AreEqual( 2, oList.Count );
    Assert.AreEqual( 'The "Pro" tool', oList.Values[ 'FileDescription' ] );
    Assert.AreEqual( 'X', oList.Values[ 'ProductName' ] );
  finally
    oList.Free;
  end;
end;

procedure TTestVersionInfoKeys.TestEmptyValueKeepsKey;
begin
  var sKeys         := UpdateVersionInfoKey( cKeys, 'FileDescription', '' );
  Assert.AreEqual( 'CompanyName=Ian''s Co;FileDescription=;FileVersion=1.2.3.4;LegalTrademarks=;Comments=', sKeys );
end;

procedure TTestVersionInfoKeys.TestRepeatedUpdateDoesNotGrow;
begin
  var sKeys         := cKeys;
  for var iIndex: Integer := 1 to 3 do
    sKeys           := UpdateVersionInfoKey( sKeys, 'Last Compile', IntToStr( iIndex ) );
  Assert.AreEqual( cKeys + ';Last Compile=3', sKeys );
end;

procedure TTestVersionInfoKeys.TestRoundTripUnchanged;
begin
  Assert.AreEqual( cKeys, UpdateVersionInfoKey( cKeys, 'FileVersion', '1.2.3.4' ) );
end;

procedure TTestVersionInfoKeys.TestIconBesideProjectIsBareName;
begin
  Assert.AreEqual( 'icon.ico', ProjectRelativePath( 'C:\proj\a.dproj', 'C:\proj\icon.ico' ), False );
end;

procedure TTestVersionInfoKeys.TestIconPathResolvesBackToFile;
begin
  Assert.AreEqual( 'res\icon.ico', ProjectRelativePath( 'C:\proj\a.dproj', 'C:\proj\res\icon.ico' ), False );
  Assert.AreEqual( '..\shared\icon.ico', ProjectRelativePath( 'C:\proj\a.dproj', 'C:\shared\icon.ico' ), False );
  // The way LoadFromProjectResource resolves the stored value must give the original file back
  var sStored       := ProjectRelativePath( 'C:\proj\a.dproj', 'C:\shared\icon.ico' );
  Assert.AreEqual( 'C:\shared\icon.ico', ExpandFileName( IncludeTrailingPathDelimiter( ExtractFilePath( 'C:\proj\a.dproj' ) ) + sStored ),
    False );
end;

procedure TTestVersionInfoKeys.TestIconOnAnotherDriveOrCaseIsHandled;
begin
  Assert.AreEqual( 'D:\art\icon.ico', ProjectRelativePath( 'C:\proj\a.dproj', 'D:\art\icon.ico' ), False, 'other drive' );
  Assert.AreEqual( '\\server\share\icon.ico', ProjectRelativePath( 'C:\proj\a.dproj', '\\server\share\icon.ico' ), False, 'UNC' );
  Assert.AreEqual( 'icon.ico', ProjectRelativePath( 'C:\PROJ\a.dproj', 'c:\proj\icon.ico' ), False, 'case' );
end;

procedure TTestVersionInfoKeys.TestIconOfTheIdeKeepsTheMacro;
begin
  Assert.AreEqual( '$(BDS)\bin\delphi_PROJECTICON.ico',
    ProjectIconPath( 'C:\proj\a.dproj', 'C:\Studio\37.0\bin\delphi_PROJECTICON.ico', 'C:\Studio\37.0' ), False );
  Assert.AreEqual( '$(BDS)\bin\delphi_PROJECTICON.ico',
    ProjectIconPath( 'C:\proj\a.dproj', 'c:\studio\37.0\bin\delphi_PROJECTICON.ico', 'C:\Studio\37.0\' ), False );
  Assert.AreEqual( 'app.ico', ProjectIconPath( 'C:\proj\a.dproj', 'C:\proj\app.ico', 'C:\Studio\37.0' ), False );
  Assert.AreEqual( '..\Studio\37.0x\app.ico', ProjectIconPath( 'C:\proj\a.dproj', 'C:\Studio\37.0x\app.ico', 'C:\Studio\37.0' ),
    False, 'a folder whose name only starts like the root' );
end;

procedure TTestVersionInfoKeys.TestValueWithASemicolonIsRefused;
begin
  Assert.IsTrue( IsVersionInfoValue( 'Ian''s "Pro" tool, 100% = $(X)' ), 'every other character may stand in a value' );
  Assert.IsTrue( IsVersionInfoValue( '' ), 'empty' );
  Assert.IsFalse( IsVersionInfoValue( '(C) 2026 A; B' ) );
  var oList         := TStringList.Create;
  try
    SplitVersionInfoKeys( 'CompanyName=X;LegalCopyright=old', oList );
    Assert.WillRaise(
      procedure
      begin
        SetVersionInfoKey( oList, 'LegalCopyright', '(C) 2026 A; B' );
      end, EArgumentException );
    Assert.AreEqual( 'CompanyName=X;LegalCopyright=old', JoinVersionInfoKeys( oList ), False );
  finally
    oList.Free;
  end;
end;

type
  /// <summary>A stand-in for the IDE's build configurations: a value not set here is read from the owners.</summary>
  TFakeConfig = class
  strict private
    FName: string;
    FOwn: string;
    FOwners: TArray<TFakeConfig>;
  public
    /// <summary>The configurations below this one.</summary>
    Children: TArray<TFakeConfig>;
    /// <summary>Its platform settings.</summary>
    Platforms: TArray<TFakeConfig>;
    /// <summary>Creates a configuration.</summary>
    /// <param name="AName">Its name, such as <c>Cfg_1_Win64</c>.</param>
    /// <param name="AOwners">Where an unset value is looked up, nearest first.</param>
    constructor Create( const AName: string; const AOwners: TArray<TFakeConfig> );
    /// <summary>The value set here, or the first one set at an owner.</summary>
    /// <returns>The value; empty when it is set nowhere.</returns>
    function Value: string;
    /// <summary>The value set here; empty when it is inherited.</summary>
    property Own: string read FOwn write FOwn;
    /// <summary>The configuration's name.</summary>
    property Name: string read FName;
  end;

constructor TFakeConfig.Create( const AName: string; const AOwners: TArray<TFakeConfig> );
begin
  inherited Create;
  FName             := AName;
  FOwners           := AOwners;
end;

function TFakeConfig.Value: string;
begin
  Result            := FOwn;
  for var oOwner in FOwners do
    if ( Result = '' ) then
      Result        := oOwner.Value;
end;

/// <summary>Builds the tree a new project has: Base and Debug, each with Win32 and Win64 settings.</summary>
/// <param name="AAll">Owns the configurations.</param>
/// <returns>Base.</returns>
function BuildFakeConfigs( const AAll: TObjectList<TFakeConfig> ): TFakeConfig;

  function Add( const AName: string; const AOwners: TArray<TFakeConfig> ): TFakeConfig;
  begin
    Result          := TFakeConfig.Create( AName, AOwners );
    AAll.Add( Result );
  end;

begin
  Result            := Add( 'Base', nil );
  var oBase32       := Add( 'Base_Win32', [ Result ] );
  var oBase64       := Add( 'Base_Win64', [ Result ] );
  var oDebug        := Add( 'Cfg_1', [ Result ] );
  Result.Platforms  := [ oBase32, oBase64 ];
  Result.Children   := [ oDebug ];
  oDebug.Platforms  := [ Add( 'Cfg_1_Win32', [ oDebug, oBase32 ] ), Add( 'Cfg_1_Win64', [ oDebug, oBase64 ] ) ];
end;

/// <summary>Lists the fake configurations as the version writers get the real ones.</summary>
/// <param name="ABase">The root.</param>
/// <returns>The configurations in writing order.</returns>
function FakeOwnersFirst( const ABase: TFakeConfig ): TArray<TFakeConfig>;
begin
  Result            := TOwnersFirst<TFakeConfig>.List( ABase,
    function( AConfig: TFakeConfig ): TArray<TFakeConfig>
    begin
      Result        := AConfig.Platforms;
    end,
    function( AConfig: TFakeConfig ): TArray<TFakeConfig>
    begin
      Result        := AConfig.Children;
    end );
end;

procedure TTestVersionInfoKeys.TestOneWriteStaysWithTheOwner;
begin
  var oAll          := TObjectList<TFakeConfig>.Create( True );
  try
    var oBase       := BuildFakeConfigs( oAll );
    oBase.Platforms[ 0 ].Own := 'old';
    oBase.Platforms[ 1 ].Own := 'old';

    // What SetProjectVersion does: only settings that have version info, and only where the value differs
    for var oConfig in FakeOwnersFirst( oBase ) do
      if ( oConfig.Value <> '' ) and ( oConfig.Value <> 'new' ) then
        oConfig.Own := 'new';

    var sOwners     := '';
    for var oConfig in oAll do
      if ( oConfig.Own <> '' ) then
        sOwners     := sOwners + oConfig.Name + '=' + oConfig.Own + ' ';
    Assert.AreEqual( 'Base_Win32=new Base_Win64=new ', sOwners, False );
  finally
    oAll.Free;
  end;
end;

procedure TTestVersionInfoKeys.TestOwnersFirstVisitsEachOnce;
begin
  var oAll          := TObjectList<TFakeConfig>.Create( True );
  try
    var sOrder      := '';
    for var oConfig in FakeOwnersFirst( BuildFakeConfigs( oAll ) ) do
      sOrder        := sOrder + oConfig.Name + ' ';
    Assert.AreEqual( 'Base Base_Win32 Base_Win64 Cfg_1 Cfg_1_Win32 Cfg_1_Win64 ', sOrder, False );
  finally
    oAll.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestVersionInfoKeys );

end.

