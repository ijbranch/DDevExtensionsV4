{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Tests for <c>IdeFolders</c> and <c>PathCompactorEnvVars</c>: which values the IDE Path Compactor and the IDE Path
/// Sorter give the IDE's variables, and how the variables the Compactor created are told from the user's.  Each test
/// has its own registry key and its own <c>%APPDATA%</c>, so the real IDE settings are neither read nor written.
/// </summary>
unit TestPathVariablesDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Reading and deleting IDE variables, under a base registry key made for the test.</summary>
  [ TestFixture ]
  TTestPathVariables = class
  private
    /// <summary>The base registry key of this test, under HKCU.</summary>
    FBaseKey: string;
    /// <summary>The folder this test has as <c>%APPDATA%</c>.</summary>
    FAppData: string;
    /// <summary>The process environment values replaced by Setup, as NAME=value, put back by TearDown.</summary>
    FSaved: TArray<string>;
    /// <summary>Replaces a process environment variable until TearDown.</summary>
    /// <param name="AName">The variable.</param>
    /// <param name="AValue">The value; empty removes it.</param>
    procedure SetEnv( const AName, AValue: string );
    /// <summary>Writes <c>environment.proj</c> where the base key's IDE would keep it.</summary>
    /// <param name="AProperties">The property elements.</param>
    procedure WriteEnvironmentProject( const AProperties: string );
    /// <summary>The macros of an entry the Compactor and the Sorter would call undefined.</summary>
    /// <param name="AEntry">The path entry.</param>
    /// <returns>Their names, separated by commas.</returns>
    function Undefined( const AEntry: string ): string;
    /// <summary>Writes a text value in one of the two IDE lists.</summary>
    /// <param name="AKey">The list's key.</param>
    /// <param name="AName">The variable.</param>
    /// <param name="AValue">Its value.</param>
    procedure Define( const AKey, AName, AValue: string );
  public
    /// <summary>Makes the registry key name and the folder, and clears the IDE's own variables.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Puts the environment back and removes the key and the folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves an IDE folder comes from <c>environment.proj</c>, entities decoded, and that the process
    /// environment wins over it.  The projects folder was taken to be beside the IDE, where there is none.</summary>
    [ Test ]
    procedure IdeFolder_FromEnvironmentThenProject;
    /// <summary>Proves an IDE folder nothing gives is reported as unknown: no file, no such property, an empty one.
    /// </summary>
    [ Test ]
    procedure IdeFolder_UnknownIsNotGuessed;
    /// <summary>Proves a variable removed since the IDE wrote <c>environment.proj</c> is no longer defined, so that restoring a
    /// backup which uses it warns, while the list for dead entries still knows its name.</summary>
    [ Test ]
    procedure DefinedNames_LeaveOutARemovedVariable;
    /// <summary>Proves the macro table holds the IDE's own folders, and none for a folder it has no value for, whose
    /// name is then reserved, so the analysis leaves such an entry alone.</summary>
    [ Test ]
    procedure MacroTable_HoldsOnlyKnownFolders;
    /// <summary>Proves a Windows or IDE variable called PLATFORM, CONFIG or LANGDIR never gives those macros a value;
    /// only the platform asked for does.</summary>
    [ Test ]
    procedure MacroTable_LeavesBuildTimeMacrosOut;
    /// <summary>Proves a Windows variable only this session has, or one changed since this process started, gives the macro
    /// table no value, while its name stays known; one Windows stores as it is here, and the names Windows sets for
    /// every process, keep theirs.</summary>
    [ Test ]
    procedure MacroTable_LeavesSessionVariablesOut;
    /// <summary>Proves a value that is not text neither stops the reading nor loses its neighbours, and that its name
    /// is reserved, so an entry using it is not called dead.</summary>
    [ Test ]
    procedure NonTextValue_SkippedButReserved;
    /// <summary>Proves divergence: other values, one list only, the WOW64 variables, and values that use one of
    /// these, however deep; not a variable that is the same in both.</summary>
    [ Test ]
    procedure DivergentNames_CarriedThroughValues;
    /// <summary>Proves the names with brackets, which the macro scanner cannot read, are never offered for reuse.
    /// </summary>
    [ Test ]
    procedure ReusableNames_HaveNoBrackets;
    /// <summary>Proves a Windows variable is offered for reuse only while this process has the value Windows stores: one
    /// changed after the IDE started means another folder once the IDE is started again.</summary>
    [Test]
    procedure ReusableNames_LeaveOutAChangedWindowsVariable;
    /// <summary>Proves a variable built on a changed one is dropped with it, through any number of steps and in any order,
    /// while one built on a dependable variable, on itself or on one Windows sets stays.</summary>
    [Test]
    procedure DependentNames_GoWithTheOneTheyUse;
    /// <summary>Proves a created variable is told apart as unchanged, changed by the user, or gone; a value that is
    /// no longer text counts as changed.</summary>
    [ Test ]
    procedure CreatedState_ComparesWithTheRecord;
    /// <summary>Proves an older record, without the value, is trusted only while the recorded places agree, and gives
    /// the value found.</summary>
    [ Test ]
    procedure CreatedState_WithoutRecordedValue;
    /// <summary>Proves a variable is deleted from the given places only while they hold the value written: one that
    /// was changed makes the call fail and leaves every place as it was.</summary>
    [ Test ]
    procedure DeleteVariable_OnlyTheValueWritten;
    /// <summary>Proves defining a variable undoes its first write when the other list already has another value.
    /// </summary>
    [ Test ]
    procedure WriteVariable_UndoesItsFirstWrite;
    /// <summary>Proves a macro only a build defines is not called undefined: <c>ProductVersion</c> and
    /// <c>BDSPLATFORMSDKSDIR</c> without any file, and every property of <c>environment.proj</c> and
    /// <c>EnvOptions.proj</c>.  An entry with one could be removed as dead although each build resolved it.</summary>
    [ Test ]
    procedure BuildProperties_AreNotUndefined;
    /// <summary>Proves that while one of the two files is there but cannot be read, or is only half written, no macro at
    /// all is called undefined; without the files one nobody defines still is.</summary>
    [ Test ]
    procedure UnreadableBuildFile_LeavesNothingUndefined;
    /// <summary>Proves the normal profile is known by its base key, in any case and with or without an outer backslash, and
    /// that every other key gives a name of its own that a file name and a registry key can hold.</summary>
    [ Test ]
    procedure ProfileName_FromTheBaseKey;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Win.Registry, IdeFolders,
  PathCompactorCore, PathCompactorEnvVars;

const
  /// <summary>The key every test writes under, below HKCU.</summary>
  cTestRoot         = 'Software\GITLAK\DDevExtTests';

{ TTestPathVariables }

procedure TTestPathVariables.SetEnv( const AName, AValue: string );
begin
  FSaved            := FSaved + [ AName + '=' + GetEnvironmentVariable( AName ) ];
  if AValue = '' then
    SetEnvironmentVariable( PChar( AName ), nil )
  else
    SetEnvironmentVariable( PChar( AName ), PChar( AValue ) );
end;

procedure TTestPathVariables.Setup;
begin
  FBaseKey          := cTestRoot + '\' + TGUID.NewGuid.ToString;
  FAppData          := TPath.Combine( TPath.GetTempPath, 'DDevExtVariables-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FAppData );
  SetEnv( 'APPDATA', FAppData );
  for var Name in [ 'BDSPROJECTSDIR', 'BDSUSERDIR', 'BDSCOMMONDIR', 'BDSCatalogRepository' ] do
    SetEnv( Name, '' );
end;

procedure TTestPathVariables.TearDown;
begin
  var ProjectFile   := EnvironmentProjectFile( FBaseKey ); // while APPDATA is still this test's
  for var I := High( FSaved ) downto 0 do
  begin
    var Split       := FSaved[ I ].IndexOf( '=' );
    var Value       := FSaved[ I ].Substring( Split + 1 );
    if Value = '' then
      SetEnvironmentVariable( PChar( FSaved[ I ].Substring( 0, Split ) ), nil )
    else
      SetEnvironmentVariable( PChar( FSaved[ I ].Substring( 0, Split ) ), PChar( Value ) );
  end;
  FSaved            := nil;

  var Reg           := TRegistry.Create( KEY_ALL_ACCESS );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if Reg.KeyExists( FBaseKey ) then
      Reg.DeleteKey( FBaseKey );
    if Reg.OpenKey( cTestRoot, False ) then
    begin
      var Info      : TRegKeyInfo;
      var IsEmpty   := Reg.GetKeyInfo( Info ) and ( Info.NumSubKeys = 0 ) and ( Info.NumValues = 0 );
      Reg.CloseKey;
      if IsEmpty then
        Reg.DeleteKey( cTestRoot );
    end;
  finally
    Reg.Free;
  end;
  // Only what this test made: its two files, then the empty folders above them
  for var MadeFile in [ ProjectFile, TPath.Combine( ExtractFileDir( ProjectFile ), 'EnvOptions.proj' ) ] do
    if FileExists( MadeFile ) then
      TFile.Delete( MadeFile );
  var Folder        := ExtractFileDir( ProjectFile );
  while Length( Folder ) >= Length( FAppData ) do
  begin
    if DirectoryExists( Folder ) then
      Assert.IsTrue( RemoveDir( Folder ), Folder );
    Folder          := ExtractFileDir( Folder );
  end;
  // Cleared here, or the per-test leak check charges the strings to the test
  FBaseKey          := '';
  FAppData          := '';
end;

procedure TTestPathVariables.WriteEnvironmentProject( const AProperties: string );
begin
  var FileName      := EnvironmentProjectFile( FBaseKey );
  ForceDirectories( ExtractFileDir( FileName ) );
  TFile.WriteAllText( FileName, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">' + sLineBreak +
    '  <PropertyGroup>' + AProperties + '</PropertyGroup>' + sLineBreak + '</Project>', TEncoding.UTF8 );
end;

function TTestPathVariables.Undefined( const AEntry: string ): string;
begin
  var Variables     := TIdeVariables.Create( FBaseKey );
  try
    Result          := string.Join( ',', UndefinedMacroNames( AEntry, Variables.Macros, Variables.Reserved ) );
  finally
    Variables.Free;
  end;
end;

procedure TTestPathVariables.Define( const AKey, AName, AValue: string );
begin
  var Reg           := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    Assert.IsTrue( Reg.OpenKey( AKey, True ), AKey );
    Reg.WriteString( AName, AValue );
  finally
    Reg.Free;
  end;
end;

procedure TTestPathVariables.IdeFolder_FromEnvironmentThenProject;
begin
  Assert.AreEqual( FAppData + '\Embarcadero\BDS\37.0\environment.proj',
    EnvironmentProjectFile( 'Software\Embarcadero\BDS\37.0' ) );
  WriteEnvironmentProject( '<BDSPROJECTSDIRX>D:\Wrong</BDSPROJECTSDIRX>' +
    '<BDSPROJECTSDIR Condition="''$(BDSPROJECTSDIR)''==''''">D:\R&amp;D\Projects</BDSPROJECTSDIR>' );
  var Folder        : string;
  Assert.IsTrue( TryGetIdeFolder( EnvironmentProjectFile( FBaseKey ), 'BdsProjectsDir', Folder ) );
  Assert.AreEqual( 'D:\R&D\Projects', Folder );
  SetEnv( 'BDSPROJECTSDIR', 'E:\FromTheIde' );
  Assert.IsTrue( TryGetIdeFolder( EnvironmentProjectFile( FBaseKey ), 'BDSPROJECTSDIR', Folder ) );
  Assert.AreEqual( 'E:\FromTheIde', Folder );
end;

procedure TTestPathVariables.IdeFolder_UnknownIsNotGuessed;
begin
  var Folder        : string;
  Assert.IsFalse( TryGetIdeFolder( EnvironmentProjectFile( FBaseKey ), 'BDSPROJECTSDIR', Folder ), 'no file' );
  Assert.AreEqual( '', Folder );
  WriteEnvironmentProject( '<BDSUSERDIR></BDSUSERDIR>' );
  Assert.IsFalse( TryGetIdeFolder( EnvironmentProjectFile( FBaseKey ), 'BDSPROJECTSDIR', Folder ), 'no property' );
  Assert.IsFalse( TryGetIdeFolder( EnvironmentProjectFile( FBaseKey ), 'BDSUSERDIR', Folder ), 'an empty property' );
end;

procedure TTestPathVariables.DefinedNames_LeaveOutARemovedVariable;
begin
  WriteEnvironmentProject( '<DDEVEXT_REMOVED>D:\Gone</DDEVEXT_REMOVED>' );
  Define( EnvironmentVariablesKey( FBaseKey ), 'MYLIB', 'D:\Lib' );
  var Variables     := TIdeVariables.Create( FBaseKey );
  try
    Assert.IsTrue( Variables.Reserved.IndexOf( 'DDEVEXT_REMOVED' ) >= 0, 'not called dead' );
    Assert.AreEqual( -1, Variables.Defined.IndexOf( 'DDEVEXT_REMOVED' ), 'but gone' );
    for var Name in [ 'MYLIB', 'ProductVersion', 'BDSUSERDIR', 'PLATFORM' ] do
      Assert.IsTrue( Variables.Defined.IndexOf( Name ) >= 0, Name );
  finally
    Variables.Free;
  end;
end;

procedure TTestPathVariables.MacroTable_HoldsOnlyKnownFolders;
begin
  WriteEnvironmentProject( '<BDSPROJECTSDIR>D:\Docs\Projects</BDSPROJECTSDIR>' );
  var Variables     := TIdeVariables.Create( FBaseKey );
  try
    Assert.AreEqual( 'D:\Docs\Projects', Variables.Macros.Values[ 'BDSPROJECTSDIR' ] );
    Assert.AreEqual( -1, Variables.Macros.IndexOfName( 'BDSUSERDIR' ), 'a folder the IDE does not give was guessed' );
    Assert.IsTrue( Variables.Reserved.IndexOf( 'BDSUSERDIR' ) >= 0, 'its name is known all the same' );
    Assert.IsTrue( Variables.Macros.IndexOfName( 'BDS' ) >= 0 );
  finally
    Variables.Free;
  end;
end;

procedure TTestPathVariables.MacroTable_LeavesBuildTimeMacrosOut;
begin
  SetEnv( 'PLATFORM', 'BNB' );
  SetEnv( 'Config', 'Elsewhere' );
  Define( EnvironmentVariablesKey( FBaseKey ), 'LANGDIR', 'DE' );
  Define( EnvironmentVariablesKey( FBaseKey ), 'MYLIB', 'D:\Lib' );
  var Macros        := TStringList.Create;
  try
    BuildMacroTable( Macros, FBaseKey, '' );
    for var Name in [ 'PLATFORM', 'CONFIG', 'LANGDIR' ] do
      Assert.AreEqual( -1, Macros.IndexOfName( Name ), Name );
    Assert.AreEqual( 'D:\Lib', Macros.Values[ 'MYLIB' ] );
    BuildMacroTable( Macros, FBaseKey, 'Win64' );
    Assert.AreEqual( 'Win64', Macros.Values[ 'PLATFORM' ] );
  finally
    Macros.Free;
  end;
end;

procedure TTestPathVariables.MacroTable_LeavesSessionVariablesOut;
const
  // Stored machine-wide on every Windows, as %SystemRoot%\system32\cmd.exe
  cStored           = 'ComSpec';
  cSession          = 'DDEVEXT_SESSION_ONLY';
begin
  SetEnv( cSession, 'D:\Session' );
  SetEnv( cStored, GetEnvironmentVariable( 'SystemRoot' ) + '\system32\cmd.exe' );
  // As Windows stores it at logon; a service that runs the suite may have been started without it
  SetEnv( 'HOMEPATH', Copy( GetEnvironmentVariable( 'USERPROFILE' ), 3, MaxInt ) );
  var Variables     := TIdeVariables.Create( FBaseKey );
  try
    Assert.AreEqual( -1, Variables.Macros.IndexOfName( cSession ), 'gone in the next session' );
    Assert.IsTrue( Variables.Reserved.IndexOf( cSession ) >= 0, 'its name is known all the same' );
    for var Name in [ cStored, 'USERPROFILE', 'USERNAME', 'HOMEPATH', 'ProgramFiles' ] do
      Assert.IsTrue( Variables.Macros.IndexOfName( Name ) >= 0, Name );
  finally
    Variables.Free;
  end;

  SetEnv( cStored, 'D:\Old\cmd.exe' );
  Variables         := TIdeVariables.Create( FBaseKey );
  try
    Assert.AreEqual( -1, Variables.Macros.IndexOfName( cStored ), 'another value from the next start of the IDE on' );
  finally
    Variables.Free;
  end;
end;

procedure TTestPathVariables.NonTextValue_SkippedButReserved;
begin
  Define( EnvironmentVariablesKey32( FBaseKey ), 'ZLIB', 'D:\Z' );
  var Reg           := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    Assert.IsTrue( Reg.OpenKey( EnvironmentVariablesKey32( FBaseKey ), False ) );
    Reg.WriteInteger( 'ANUMBER', 7 );
  finally
    Reg.Free;
  end;
  var List          := TStringList.Create;
  try
    ReadIdeVariables( EnvironmentVariablesKey32( FBaseKey ), List );
    Assert.AreEqual( 'ZLIB=D:\Z', List.Text.Trim );
    BuildReservedNames( List, FBaseKey );
    Assert.IsTrue( List.IndexOf( 'ANUMBER' ) >= 0, 'the name exists, whatever its value' );
  finally
    List.Free;
  end;
end;

procedure TTestPathVariables.DivergentNames_CarriedThroughValues;
begin
  var Key32         := EnvironmentVariablesKey32( FBaseKey );
  var Key64         := EnvironmentVariablesKey64( FBaseKey );
  Define( Key32, 'INDY10', 'D:\Indy32' );
  Define( Key64, 'INDY10', 'D:\Indy64' );
  Define( Key64, 'ONLY64', 'D:\Only' );
  Define( Key32, 'ONLY32', 'D:\Only' );
  for var Key in [ Key32, Key64 ] do
  begin
    // Each before the one it uses, so that one pass over the two lists is not enough
    Define( Key, 'DEEPEST', '$(DEEP)\Y' );
    Define( Key, 'DEEP', '$(INDYSYS)\X' );
    Define( Key, 'INDYSYS', '$(Indy10)\System' );
    Define( Key, 'PF', '$(ProgramFiles)\Foo' );
    Define( Key, 'SAME', 'D:\Same' );
  end;
  var List          := TStringList.Create;
  try
    BuildDivergentNames( List, FBaseKey );
    for var Name in [ 'INDY10', 'ONLY64', 'ONLY32', 'INDYSYS', 'DEEP', 'DEEPEST', 'PF', 'ProgramFiles', 'BDSBIN' ] do
      Assert.IsTrue( List.IndexOf( Name ) >= 0, Name );
    Assert.AreEqual( -1, List.IndexOf( 'SAME' ) );
  finally
    List.Free;
  end;
end;

procedure TTestPathVariables.ReusableNames_HaveNoBrackets;
begin
  var List          := TStringList.Create;
  try
    BuildReusableNames( List, FBaseKey );
    Assert.IsTrue( List.IndexOf( 'ProgramW6432' ) >= 0, 'the stable system names are offered' );
    for var Name in List do
      Assert.IsFalse( Name.Contains( '(' ), Name );
  finally
    List.Free;
  end;
end;

procedure TTestPathVariables.ReusableNames_LeaveOutAChangedWindowsVariable;
const
  // Stored machine-wide on every Windows, as %SystemRoot%\system32\cmd.exe
  cName             = 'ComSpec';
begin
  var sBefore       := GetEnvironmentVariable( cName );
  var List          := TStringList.Create;
  try
    Assert.IsTrue( SetEnvironmentVariable( cName, PChar( GetEnvironmentVariable( 'SystemRoot' ) + '\system32\cmd.exe' ) ) );
    BuildReusableNames( List, FBaseKey );
    Assert.IsTrue( List.IndexOf( cName ) >= 0, 'the stored value' );
    Assert.IsTrue( SetEnvironmentVariable( cName, 'D:\Old\cmd.exe' ) );
    BuildReusableNames( List, FBaseKey );
    Assert.AreEqual( -1, List.IndexOf( cName ), 'another value' );
  finally
    SetEnvironmentVariable( cName, PChar( sBefore ) );
    List.Free;
  end;
end;

procedure TTestPathVariables.DependentNames_GoWithTheOneTheyUse;
begin
  var Stored        := TStringList.Create;
  var Names         := TStringList.Create;
  try
    Stored.AddStrings( [ 'DEEP=%MYLIB%\y', 'MYLIB=%LibRoot%\x', 'LIBROOT=D:\New', 'GOOD=D:\Good', 'USES=%GOOD%\z',
      'OWN=%OWN%;D:\A', 'SYS=%SystemRoot%\a' ] );
    Names.AddStrings( [ 'DEEP', 'MYLIB', 'GOOD', 'USES', 'OWN', 'SYS' ] ); // LIBROOT has changed
    RemoveDependentNames( Stored, Names );
    Assert.AreEqual( 'GOOD,USES,OWN,SYS', Names.CommaText );
  finally
    Names.Free;
    Stored.Free;
  end;
end;

procedure TTestPathVariables.CreatedState_ComparesWithTheRecord;
begin
  var Value         : string;
  var Both          : TVariableLocations := [ vlIde32, vlIde64 ];
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', Both, Value ) = cvsAbsent, 'absent' );
  Define( EnvironmentVariablesKey32( FBaseKey ), 'LIBX', 'D:\Lib' );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', Both, Value ) = cvsUnchanged, 'one place left' );
  Define( EnvironmentVariablesKey64( FBaseKey ), 'LIBX', 'D:\Mine' );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', Both, Value ) = cvsChanged, 'one place changed' );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32 ], Value ) = cvsUnchanged,
    'a place that was not recorded does not count' );
  var Reg           := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    Assert.IsTrue( Reg.OpenKey( EnvironmentVariablesKey32( FBaseKey ), False ) );
    Assert.IsTrue( Reg.DeleteValue( 'LIBX' ) );
    Reg.WriteInteger( 'LIBX', 1 );
  finally
    Reg.Free;
  end;
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', '', [ vlIde32 ], Value ) = cvsChanged, 'no longer text' );
end;

procedure TTestPathVariables.CreatedState_WithoutRecordedValue;
begin
  var Value         : string;
  Define( EnvironmentVariablesKey32( FBaseKey ), 'OLD', 'D:\Lib' );
  Define( EnvironmentVariablesKey64( FBaseKey ), 'OLD', 'D:\Lib' );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'OLD', '', [ vlIde32, vlIde64 ], Value ) = cvsUnchanged );
  Assert.AreEqual( 'D:\Lib', Value );
  Define( EnvironmentVariablesKey64( FBaseKey ), 'OLD', 'D:\Other' );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'OLD', '', [ vlIde32, vlIde64 ], Value ) = cvsChanged );
end;

procedure TTestPathVariables.DeleteVariable_OnlyTheValueWritten;
begin
  var Value         : string;
  Define( EnvironmentVariablesKey32( FBaseKey ), 'LIBX', 'D:\Lib' );
  Define( EnvironmentVariablesKey64( FBaseKey ), 'LIBX', 'D:\Mine' );
  Assert.WillRaise(
    procedure
    begin
      DeleteVariable( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32, vlIde64 ] );
    end, EPathVariableError );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32 ], Value ) = cvsUnchanged,
    'a refused delete removed the first place' );
  DeleteVariable( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32 ] );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32 ], Value ) = cvsAbsent );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Mine', [ vlIde64 ], Value ) = cvsUnchanged,
    'a place not given was touched' );
  DeleteVariable( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32 ] ); // already gone: nothing to do
end;

procedure TTestPathVariables.WriteVariable_UndoesItsFirstWrite;
begin
  var Value         : string;
  Define( EnvironmentVariablesKey64( FBaseKey ), 'LIBX', 'D:\Mine' );
  Assert.WillRaise(
    procedure
    begin
      WriteVariable( FBaseKey, 'LIBX', 'D:\Lib', False );
    end, EPathVariableError );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Lib', [ vlIde32 ], Value ) = cvsAbsent,
    'the 32-bit list kept the value' );
  Assert.IsTrue( CreatedVariableState( FBaseKey, 'LIBX', 'D:\Mine', [ vlIde64 ], Value ) = cvsUnchanged );
end;

procedure TTestPathVariables.BuildProperties_AreNotUndefined;
begin
  SetEnv( 'ProductVersion', '' );
  SetEnv( 'BDSPLATFORMSDKSDIR', '' );
  Assert.AreEqual( '', Undefined( 'D:\Lib\$(ProductVersion)\$(BDSPLATFORMSDKSDIR)' ), 'without the files' );
  Assert.AreEqual( 'NOWHERE,FROMIDE', Undefined( '$(Nowhere)\$(FromIde)' ), 'nothing defines these' );

  WriteEnvironmentProject( '<FromIde Condition="''$(FromIde)''==''''">D:\X</FromIde><Empty/>' );
  Assert.AreEqual( 'NOWHERE', Undefined( '$(Nowhere)\$(FromIde)\$(EMPTY)' ), 'environment.proj' );
  TFile.WriteAllText( TPath.Combine( ExtractFileDir( EnvironmentProjectFile( FBaseKey ) ), 'EnvOptions.proj' ),
    '<Project><ProjectExtensions><Personality/></ProjectExtensions><PropertyGroup/>' + sLineBreak +
    '<PropertyGroup Condition="''$(Platform)''==''Win64''"><DelphiDCPOutput>D:\Dcp</DelphiDCPOutput></PropertyGroup></Project>' );
  Assert.AreEqual( 'NOWHERE,PERSONALITY', Undefined( '$(Nowhere)\$(DelphiDcpOutput)\$(FromIde)\$(Personality)' ),
    'EnvOptions.proj, its properties only' );
end;

procedure TTestPathVariables.UnreadableBuildFile_LeavesNothingUndefined;
begin
  Assert.AreEqual( 'NOWHERE', Undefined( '$(Nowhere)\x' ), 'no files: MSBuild has none either' );
  WriteEnvironmentProject( '<FromIde>D:\X</FromIde>' );
  var FileName      := EnvironmentProjectFile( FBaseKey );
  var Lock          := TFileStream.Create( FileName, fmOpenRead or fmShareExclusive );
  try
    Assert.AreEqual( '', Undefined( '$(Nowhere)\x' ), 'in use by another program' );
  finally
    Lock.Free;
  end;
  Assert.AreEqual( 'NOWHERE', Undefined( '$(Nowhere)\x' ), 'readable again' );
  TFile.WriteAllText( TPath.Combine( ExtractFileDir( FileName ), 'EnvOptions.proj' ), '<Project><PropertyGroup><Fro' );
  Assert.AreEqual( '', Undefined( '$(Nowhere)\x' ), 'half written' );
end;

procedure TTestPathVariables.ProfileName_FromTheBaseKey;
begin
  Assert.AreEqual( '', IdeProfileName( 'Software\Embarcadero\BDS\37.0' ) );
  Assert.AreEqual( '', IdeProfileName( '\SOFTWARE\embarcadero\bds\37.0\' ) );
  Assert.AreEqual( 'Test', IdeProfileName( 'Software\Embarcadero\Test\37.0' ) );
  Assert.AreEqual( 'BDS2', IdeProfileName( 'Software\Embarcadero\BDS2\37.0' ) );
  Assert.AreEqual( 'A%5CB%25', IdeProfileName( 'Software\Embarcadero\A\B%\37.0' ) );
  Assert.AreEqual( 'Software%5COther%5CBDS%5C37.0', IdeProfileName( 'Software\Other\BDS\37.0' ), 'another form' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestPathVariables );

end.
