{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>ParallelBuildCore</c>: the pure rules behind "Parallel Build All".  It proves
/// what is read from a <c>.dproj</c> and a <c>.groupproj</c>, which projects a plan makes wait for which,
/// what the schedule lets run together, the exact command lines, and how compiler output is classified.
/// The fixture is registered in this unit's initialization section.
/// </summary>
unit TestParallelBuildCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the Parallel Build All core rules.</summary>
  [ TestFixture ]
  TTestParallelBuildCore = class
  public
    /// <summary>Proves <c>AppType</c> maps to a kind, and that a console or unknown type builds as an application.</summary>
    [ Test ]
    procedure TestProjectKind;
    /// <summary>Proves a property set only in Base is found, with <c>$(Platform)</c> and <c>$(Config)</c> replaced.</summary>
    [ Test ]
    procedure TestResolvePropertyFromBase;
    /// <summary>Proves a configuration's own value overrides Base, so Debug and Release can differ.</summary>
    [ Test ]
    procedure TestResolvePropertyConfigOverridesBase;
    /// <summary>Proves a platform-specific group applies only to its platform.</summary>
    [ Test ]
    procedure TestResolvePropertyPlatformGroup;
    /// <summary>Proves a configuration inherits from its parent configuration, not only from Base.</summary>
    [ Test ]
    procedure TestResolvePropertyParentChain;
    /// <summary>Proves an unset property resolves to an empty string rather than a neighbour's value.</summary>
    [ Test ]
    procedure TestResolvePropertyMissing;
    /// <summary>Proves the DCU key is the absolute folder, upper-cased, so two spellings of one folder collide.</summary>
    [ Test ]
    procedure TestDcuLockKeyResolvesRelativeFolder;
    /// <summary>
    /// Proves projects with no DCU folder set never build together, wherever they are: their DCUs go beside each unit's
    /// source, so two of them compiling one shared unit write the same <c>.dcu</c>.  One that sets a DCU folder does.
    /// </summary>
    [ Test ]
    procedure TestDcuLockKeyBesideSourcesIsShared;
    /// <summary>
    /// Proves a DCU folder that is one of the project's own source folders ( <c>.</c>, or the folder of a unit it
    /// lists ) counts as one that sets none: both write a shared unit's <c>.dcu</c> beside its source.  And such a project
    /// still never builds together with one whose DCU folder is the same folder but holds none of its own sources.
    /// </summary>
    [ Test ]
    procedure TestDcuLockKeyOfASourceFolderIsShared;
    /// <summary>Proves two projects in one folder with the same relative DCU folder get the same key.</summary>
    [ Test ]
    procedure TestDcuLockKeySharedFolderCollides;
    /// <summary>Proves the required packages are read from <c>.dcp</c> references, without path or extension.</summary>
    [ Test ]
    procedure TestRequiredPackages;
    /// <summary>Proves group members and their declared dependencies are read, including an empty element.</summary>
    [ Test ]
    procedure TestParseGroupProjects;
    /// <summary>Proves a dependency declared in the group makes the dependent project wait.</summary>
    [ Test ]
    procedure TestPlanHonoursGroupDependencies;
    /// <summary>
    /// Proves a member and a dependency the group names by an absolute path ( a project on another drive ) are
    /// found, so the dependent project waits.  The path was joined to the group folder, matched nothing, and the
    /// declared dependency was dropped without a word.
    /// </summary>
    [ Test ]
    procedure TestPlanHonoursAbsoluteGroupPaths;
    /// <summary>Proves a package waits for the group's packages it requires and for no other package.</summary>
    [ Test ]
    procedure TestPlanPackageRequires;
    /// <summary>Proves every application waits for every package in the group.</summary>
    [ Test ]
    procedure TestPlanApplicationsWaitForPackages;
    /// <summary>Proves independent applications wait for nothing, which is what lets them build together.</summary>
    [ Test ]
    procedure TestPlanIndependentApplications;
    /// <summary>
    /// Proves a package the group makes depend on an application does not form a circle with it: the application's
    /// implied wait for that package is left out, and only that one.
    /// </summary>
    [ Test ]
    procedure TestPlanPackageDependsOnApplication;
    /// <summary>Proves the same when the package reaches the application through another package.</summary>
    [ Test ]
    procedure TestPlanPackageDependsOnApplicationThroughAnother;
    /// <summary>Proves an application waits for both of two packages with the same project name, and so does a package
    /// that requires them.</summary>
    [ Test ]
    procedure TestPlanWaitsForSameNamedPackages;
    /// <summary>Proves two projects that write the same file never build together, though their DCU folders differ.</summary>
    [ Test ]
    procedure TestScheduleSerialisesSharedOutputFile;
    /// <summary>Proves an ampersand in a folder name, written as an entity, is read back in the group file and in a
    /// project's properties.</summary>
    [ Test ]
    procedure TestXmlEntitiesAreDecoded;
    /// <summary>Proves a DLL's possible names include the suffixes and prefix its source and its .dproj declare.</summary>
    [ Test ]
    procedure TestProjectOutputFilesOfASuffixedDll;
    /// <summary>Proves no more projects run at once than the worker count.</summary>
    [ Test ]
    procedure TestScheduleRespectsWorkerLimit;
    /// <summary>Proves two projects that share a DCU folder never run together, and the second runs once the first ends.</summary>
    [ Test ]
    procedure TestScheduleSerialisesSharedDcuFolder;
    /// <summary>Proves a project starts only after the project it depends on has succeeded.</summary>
    [ Test ]
    procedure TestScheduleWaitsForDependency;
    /// <summary>Proves a failure skips every project that depends on it, directly or through another, and says why.</summary>
    [ Test ]
    procedure TestScheduleFailureSkipsDependents;
    /// <summary>Proves a failure does not stop projects that do not depend on it.</summary>
    [ Test ]
    procedure TestScheduleFailureLeavesIndependentProjects;
    /// <summary>Proves projects that depend on each other in a circle are skipped, so the build ends rather than hangs.</summary>
    [ Test ]
    procedure TestScheduleCircularDependenciesSkipped;
    /// <summary>Proves a cancel skips what has not started and leaves a running project to finish.</summary>
    [ Test ]
    procedure TestScheduleCancelWaiting;
    /// <summary>Proves reporting a project that is not running as finished is refused.</summary>
    [ Test ]
    procedure TestScheduleFinishedNeedsRunningProject;
    /// <summary>Proves the worker count for every case: automatic, capped at eight, a setting, and the upper limit.</summary>
    [ Test ]
    procedure TestEffectiveWorkerCount;
    /// <summary>Proves arguments are quoted only when needed and by the rules <c>CommandLineToArgvW</c> reverses.</summary>
    [ Test ]
    procedure TestQuoteArgument;
    /// <summary>Proves the exact MSBuild command line, including a project path with a space.</summary>
    [ Test ]
    procedure TestMSBuildCommandLine;
    /// <summary>Proves the exact <c>ecc32</c> command line.</summary>
    [ Test ]
    procedure TestEcc32CommandLine;
    /// <summary>Proves <c>set</c> output becomes name/value entries and lines without a name are dropped.</summary>
    [ Test ]
    procedure TestParseSetOutput;
    /// <summary>Proves a variable is found whatever its case, and a longer name with the same start is not mistaken for it.</summary>
    [ Test ]
    procedure TestEnvironmentValue;
    /// <summary>Proves the environment block is the entries each ended by #0.</summary>
    [ Test ]
    procedure TestEnvironmentBlock;
    /// <summary>Proves MSBuild is looked for in <c>FrameworkDir</c>, and is not invented when that is unset.</summary>
    [ Test ]
    procedure TestMSBuildExeFromEnvironment;
    /// <summary>Proves a compiler error line gives file, line, code and message, without the project suffix.</summary>
    [ Test ]
    procedure TestParseErrorLine;
    /// <summary>Proves a hint, which MSBuild prints as "Hint warning", is classified as a hint and not dropped.</summary>
    [ Test ]
    procedure TestParseHintLine;
    /// <summary>Proves warnings and fatal errors are classified by their code letter.</summary>
    [ Test ]
    procedure TestParseWarningAndFatalLines;
    /// <summary>Proves MSBuild's own errors and warnings, with and without a position, are recognised.</summary>
    [ Test ]
    procedure TestParseMSBuildLines;
    /// <summary>Proves ordinary build chatter that mentions "error" or "warning" is not a diagnostic.</summary>
    [ Test ]
    procedure TestParseIgnoresChatter;
    /// <summary>Proves the resource compiler's errors and warnings are read, in its own spelling ( a space before each
    /// colon ) and in MSBuild's, each by its word: they were passed over, so a build that failed on a missing icon
    /// showed no error to click.</summary>
    [ Test ]
    procedure TestParseResourceCompilerLines;
    /// <summary>Proves a Delphi hint or warning with no line number, such as a search path that does not exist, is read
    /// and counted as what it is; one was dropped.</summary>
    [ Test ]
    procedure TestParseDelphiLinesWithoutPosition;
    /// <summary>Proves a warning the project turns into an error is an error: it was counted as a warning, and the
    /// project failed without one.</summary>
    [ Test ]
    procedure TestParseWarningTurnedIntoError;
    /// <summary>Proves a line printed twice is reported once, and that errors are detected in a list.</summary>
    [ Test ]
    procedure TestParseBuildOutput;
    /// <summary>Proves what a failing build event printed is shown: its only error is MSBuild's "exited with code 1", which
    /// says nothing of the reason.  A resource compiler's or the Delphi compiler's error speaks for itself.</summary>
    [ Test ]
    procedure TestUnexplainedFailureLinesOfABuildEvent;
    /// <summary>Proves a failure without any error shows the end of the output: the last 15 lines, in order, without
    /// empty ones and without a hint, which has a line of its own.</summary>
    [ Test ]
    procedure TestUnexplainedFailureLinesWithoutAnError;
    /// <summary>Proves a DUnitX runner is recognised from its uses clause.</summary>
    [ Test ]
    procedure TestIsDUnitXRunner;
    /// <summary>Proves a project file cut anywhere, at any byte, is seen as broken off, and a whole one as whole, whatever its
    /// encoding: a judgement by its last characters alone would miss a file that ends in EurekaLog's comment.</summary>
    [ Test ]
    procedure TestSaveBrokeOffAtEveryByte;
    /// <summary>Proves a whole file with other content, longer or shorter, is never called broken, nor is anything when the
    /// file was not whole before the build.</summary>
    [ Test ]
    procedure TestSaveBrokeOffLeavesWholeFiles;
    /// <summary>Proves EurekaLog runs only when every condition holds; each condition is switched off in turn.</summary>
    [ Test ]
    procedure TestShouldRunEurekaLog;
    /// <summary>Proves the option's list leaves out exactly the projects it names, in any case, with or without an
    /// extension or a folder, separated by commas too, and no other whose name only starts the same.</summary>
    [ Test ]
    procedure TestIsLeftOutOfEurekaLog;
    /// <summary>Proves the main source is the .dpr or .dpk the project names, not the word a .dproj repeats elsewhere, and
    /// the project's own name where it names none.</summary>
    [ Test ]
    procedure TestDprojMainSource;
    /// <summary>Proves the built file is named after the main source, as the compiler names it, for a program, a DLL and a
    /// package: it was looked for under the project's name.</summary>
    [ Test ]
    procedure TestOutputIsNamedAfterTheMainSource;
    /// <summary>Proves a package waits for one it requires whose project file has another name: it was built too soon.
    /// </summary>
    [ Test ]
    procedure TestPlanPackageRequiresByMainSourceName;
    /// <summary>Proves a stub profile's <c>ExternalConfig</c> is followed with APPDATA expanded, and a full profile is itself.</summary>
    [ Test ]
    procedure TestEurekaLogProfilePath;
    /// <summary>Proves the built file is found from the exe output folder, as an exe or a DLL.</summary>
    [ Test ]
    procedure TestProjectOutputFile;
    /// <summary>
    /// Proves a macro in the exe output folder is expanded from the build's environment, as MSBuild does, so the
    /// built file is found for EurekaLog; a macro the environment does not define is left as written.  The
    /// folder used to stay literal, and EurekaLog reported "built file not found" after a good build.
    /// </summary>
    [ Test ]
    procedure TestProjectOutputFileExpandsEnvironmentMacros;
    /// <summary>Proves the default <c>ecc32</c> path is EurekaLog's package folder for the given IDE.</summary>
    [ Test ]
    procedure TestDefaultEcc32Path;
    /// <summary>
    /// Proves a loaded package is a project's only when named exactly as it or with a LIBSUFFIX the project declares
    /// ( <c>$(Auto)</c> = digits ): a prefix match took project Foo for a loaded FooBar370 and sent the whole group to
    /// the IDE's serial build, and a digits-only rule missed the estate's <c>.Delphi13</c> and
    /// <c>240rsdelphiwin6413</c> packages, which would then be built over their loaded BPLs.  The IDE gives the name
    /// with <c>.bpl</c>, which matched nothing until 4.6.21.
    /// </summary>
    [ Test ]
    procedure TestIsProjectPackageName;
    /// <summary>
    /// Proves a suffix set only by a directive in the package's source counts too, as a quoted value and as
    /// <c>AUTO</c>: packages such as Zeos and TaurusTLS declare it there and not in the <c>.dproj</c>.
    /// </summary>
    [ Test ]
    procedure TestDeclaredLibSuffixes;
  end;

implementation

uses
  System.SysUtils,
  ParallelBuildCore;

const
  /// <summary>A minimal .dproj with Base, Debug, Release and a Beta configuration whose parent is Release.</summary>
  SAMPLE_DPROJ =
    '<Project>'#13#10 +
    '  <PropertyGroup>'#13#10 +
    '    <AppType>Application</AppType>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Config)''==''Base'' or ''$(Base)''!=''''">'#13#10 +
    '    <Base>true</Base>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Base)''!=''''">'#13#10 +
    '    <DCC_DcuOutput>.\$(Platform)\$(Config)</DCC_DcuOutput>'#13#10 +
    '    <DCC_ExeOutput>..\bin</DCC_ExeOutput>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Base_Win32)''!=''''">'#13#10 +
    '    <DCC_Define>ONLY32</DCC_Define>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_1)''!=''''">'#13#10 +
    '    <DCC_ExeOutput>dbg</DCC_ExeOutput>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <PropertyGroup Condition="''$(Cfg_2_Win64)''!=''''">'#13#10 +
    '    <DCC_ExeOutput>rel64</DCC_ExeOutput>'#13#10 +
    '  </PropertyGroup>'#13#10 +
    '  <ItemGroup>'#13#10 +
    '    <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Release"><Key>Cfg_2</Key><CfgParent>Base</CfgParent></BuildConfiguration>'#13#10 +
    '    <BuildConfiguration Include="Beta"><Key>Cfg_3</Key><CfgParent>Cfg_2</CfgParent></BuildConfiguration>'#13#10 +
    '  </ItemGroup>'#13#10 +
    '</Project>';

/// <summary>Returns a .dproj text with the given AppType and, optionally, .dcp references.</summary>
/// <param name="AAppType">The AppType value.</param>
/// <param name="ADcpReferences">Package names to reference as <c>.dcp</c>.</param>
/// <returns>The text.</returns>
function DprojOf( const AAppType: string; const ADcpReferences: array of string ): string;
begin

  Result := '<Project><PropertyGroup><AppType>' + AAppType + '</AppType></PropertyGroup><ItemGroup>';

  for var sName in ADcpReferences do
    Result := Result + '<DCCReference Include="' + sName + '.dcp"/>';

  Result := Result + '</ItemGroup></Project>';

end;

/// <summary>Builds one plan input.</summary>
/// <param name="AFileName">The .dproj path.</param>
/// <param name="ADprojText">The .dproj text.</param>
/// <returns>The input, for Release and Win64.</returns>
function InputOf( const AFileName, ADprojText: string ): TPlanInput;
begin

  Result.FileName  := AFileName;
  Result.DprojText := ADprojText;
  Result.Config    := 'Release';
  Result.Platform  := 'Win64';

end;

/// <summary>Builds a plan entry by hand, for the schedule tests.</summary>
/// <param name="AName">The project name.</param>
/// <param name="ADependsOn">The plan indexes it waits for.</param>
/// <param name="ALockKey">Its DCU key; empty gives it a key of its own.</param>
/// <returns>The entry.</returns>
function ProjectOf( const AName: string; const ADependsOn: array of Integer; const ALockKey: string = '' ): TParallelProject;
begin

  Result := Default( TParallelProject );
  Result.FileName := 'C:\G\' + AName + '\' + AName + '.dproj';
  Result.Config   := 'Release';
  Result.Platform := 'Win64';
  Result.LockKey  := ALockKey;

  if ALockKey = '' then Result.LockKey := 'C:\G\' + UpperCase( AName );

  SetLength( Result.DependsOn, Length( ADependsOn ) );

  for var iI := 0 to High( ADependsOn ) do
    Result.DependsOn[ iI ] := ADependsOn[ iI ];

end;

/// <summary>True when an integer array holds a value.</summary>
/// <param name="AValues">The array.</param>
/// <param name="AValue">The value.</param>
/// <returns>True when it is there.</returns>
function Holds( const AValues: TArray<Integer>; AValue: Integer ): Boolean;
begin

  Result := False;

  for var iValue in AValues do
    if iValue = AValue then Exit( True );

end;

{ TTestParallelBuildCore }

procedure TTestParallelBuildCore.TestProjectKind;
begin

  Assert.AreEqual( pkPackage, ProjectKindFromDproj( DprojOf( 'Package', [ ] ) ) );
  Assert.AreEqual( pkLibrary, ProjectKindFromDproj( DprojOf( 'Library', [ ] ) ) );
  Assert.AreEqual( pkApplication, ProjectKindFromDproj( DprojOf( 'Application', [ ] ) ) );
  Assert.AreEqual( pkApplication, ProjectKindFromDproj( DprojOf( 'Console', [ ] ) ) );
  Assert.AreEqual( pkApplication, ProjectKindFromDproj( '<Project/>' ) );

end;

procedure TTestParallelBuildCore.TestResolvePropertyFromBase;
begin

  Assert.AreEqual( '.\Win32\Debug', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_DcuOutput', 'Debug', 'Win32' ), False );
  Assert.AreEqual( '.\Win64\Release', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_DcuOutput', 'Release', 'Win64' ), False );

end;

procedure TTestParallelBuildCore.TestResolvePropertyConfigOverridesBase;
begin

  Assert.AreEqual( 'dbg', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_ExeOutput', 'Debug', 'Win64' ), False );
  // Release has a value for Win64 only, so Win32 still takes Base's.
  Assert.AreEqual( '..\bin', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_ExeOutput', 'Release', 'Win32' ), False );

end;

procedure TTestParallelBuildCore.TestResolvePropertyPlatformGroup;
begin

  Assert.AreEqual( 'rel64', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_ExeOutput', 'Release', 'Win64' ), False );
  Assert.AreEqual( 'ONLY32', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_Define', 'Release', 'Win32' ), False );
  Assert.AreEqual( '', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_Define', 'Release', 'Win64' ), False );

end;

procedure TTestParallelBuildCore.TestResolvePropertyParentChain;
begin

  // Beta sets nothing itself; its parent is Release, whose Win64 group sets the folder.
  Assert.AreEqual( 'rel64', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_ExeOutput', 'Beta', 'Win64' ), False );
  Assert.AreEqual( '.\Win64\Beta', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_DcuOutput', 'Beta', 'Win64' ), False );

end;

procedure TTestParallelBuildCore.TestResolvePropertyMissing;
begin

  Assert.AreEqual( '', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_BplOutput', 'Release', 'Win64' ), False );
  // A longer name that starts the same must not match.
  Assert.AreEqual( '', ResolveDprojProperty( SAMPLE_DPROJ, 'DCC_Dcu', 'Release', 'Win64' ), False );

end;

procedure TTestParallelBuildCore.TestDcuLockKeyResolvesRelativeFolder;
begin

  Assert.AreEqual( 'C:\SRC\APP\WIN64\RELEASE', DcuLockKey( 'C:\Src\App\App.dproj', SAMPLE_DPROJ, 'Release', 'Win64' ), False );
  Assert.AreEqual( 'C:\SRC\APP\WIN64\DEBUG', DcuLockKey( 'C:\Src\App\App.dproj', SAMPLE_DPROJ, 'Debug', 'Win64' ), False );

end;

procedure TTestParallelBuildCore.TestDcuLockKeyBesideSourcesIsShared;
begin

  var raPlan := BuildPlan( '', '', [ InputOf( 'C:\Src\App\App.dproj', DprojOf( 'Application', [ ] ) ),
    InputOf( 'D:\Other\Tool\Tool.dproj', DprojOf( 'Library', [ ] ) ), InputOf( 'C:\Src\Own\Own.dproj', SAMPLE_DPROJ ) ] );
  Assert.IsTrue( raPlan[ 0 ].BesideSources, 'App' );
  Assert.IsTrue( raPlan[ 1 ].BesideSources, 'Tool' );
  Assert.IsFalse( raPlan[ 2 ].BesideSources, 'Own' );

  var oSchedule := TParallelSchedule.Create( raPlan, 8 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    Assert.AreEqual( 2, oSchedule.NextToStart, 'Tool waits for App' );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    oSchedule.Finished( 0, True );
    Assert.AreEqual( 1, oSchedule.NextToStart );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestDcuLockKeyOfASourceFolderIsShared;

  // A project with one unit, in a folder beside its own, and a DCU folder
  function DprojWith( const ADcuFolder: string ): string;
  begin
    Result := '<Project><PropertyGroup><DCC_DcuOutput>' + ADcuFolder +
      '</DCC_DcuOutput></PropertyGroup><ItemGroup><DCCReference Include="..\Shared\Unit1.pas"/></ItemGroup></Project>';
  end;

  function Beside( const ADcuFolder: string ): Boolean;
  begin
    Result := BuildPlan( '', '', [ InputOf( 'C:\Src\App\App.dproj', DprojWith( ADcuFolder ) ) ] )[ 0 ].BesideSources;
  end;

begin

  Assert.IsTrue( Beside( '.' ) );
  Assert.IsTrue( Beside( 'c:\src\app\' ) );
  Assert.IsTrue( Beside( '..\Shared' ) );
  Assert.IsFalse( Beside( '.\Dcu' ) );

  // Tests writes into App's folder and has no source there
  var oSchedule := TParallelSchedule.Create( BuildPlan( '', '', [ InputOf( 'C:\Src\App\App.dproj', DprojWith( '.' ) ),
    InputOf( 'C:\Src\App\Tests\Tests.dproj', '<Project><PropertyGroup><DCC_DcuOutput>..</DCC_DcuOutput></PropertyGroup></Project>' ) ] ), 8 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    Assert.AreEqual( -1, oSchedule.NextToStart, 'both write into C:\Src\App' );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestDcuLockKeySharedFolderCollides;
begin

  var sFirst  := DcuLockKey( 'C:\Src\Tools\Open.dproj', SAMPLE_DPROJ, 'Release', 'Win64' );
  var sSecond := DcuLockKey( 'c:\src\TOOLS\Stop.dproj', SAMPLE_DPROJ, 'Release', 'Win64' );
  var sOther  := DcuLockKey( 'C:\Src\Other\Stop.dproj', SAMPLE_DPROJ, 'Release', 'Win64' );

  Assert.AreEqual( sFirst, sSecond, False );
  Assert.AreNotEqual( sFirst, sOther, False );

end;

procedure TTestParallelBuildCore.TestRequiredPackages;
begin

  var saPackages := RequiredPackages(
    '<ItemGroup><DCCReference Include="rtl.dcp"/><DCCReference Include="..\Lib\MyBase.DCP"/>' +
    '<DCCReference Include="Unit1.pas"/></ItemGroup>' );

  Assert.AreEqual( 2, Length( saPackages ) );
  Assert.AreEqual( 'rtl', saPackages[ 0 ], False );
  Assert.AreEqual( 'MyBase', saPackages[ 1 ], False );

end;

procedure TTestParallelBuildCore.TestParseGroupProjects;
var
  saProjects        : TArray<string>;
  saDependencies    : TArray<TArray<string>>;
begin

  ParseGroupProjects(
    '<Project><ItemGroup>'#13#10 +
    '<Projects Include="Lib\Base.dproj"><Dependencies/></Projects>'#13#10 +
    '<Projects Include="App\App.dproj">'#13#10'  <Dependencies>Lib\Base.dproj;Lib\Extra.dproj</Dependencies>'#13#10'</Projects>'#13#10 +
    '<Projects Include="Lib\Extra.dproj"/>'#13#10 +
    '</ItemGroup></Project>', saProjects, saDependencies );

  Assert.AreEqual( 3, Length( saProjects ) );
  Assert.AreEqual( 'Lib\Base.dproj', saProjects[ 0 ], False );
  Assert.AreEqual( 'App\App.dproj', saProjects[ 1 ], False );
  Assert.AreEqual( 'Lib\Extra.dproj', saProjects[ 2 ], False );
  Assert.AreEqual( 0, Length( saDependencies[ 0 ] ) );
  Assert.AreEqual( 2, Length( saDependencies[ 1 ] ) );
  Assert.AreEqual( 'Lib\Base.dproj', saDependencies[ 1 ][ 0 ], False );
  Assert.AreEqual( 'Lib\Extra.dproj', saDependencies[ 1 ][ 1 ], False );
  Assert.AreEqual( 0, Length( saDependencies[ 2 ] ) );

end;

procedure TTestParallelBuildCore.TestPlanHonoursGroupDependencies;
begin

  var sGroup :=
    '<Project><ItemGroup>' +
    '<Projects Include="A\A.dproj"><Dependencies/></Projects>' +
    '<Projects Include="B\B.dproj"><Dependencies>A\A.dproj</Dependencies></Projects>' +
    '</ItemGroup></Project>';
  var raPlan := BuildPlan( 'C:\G\All.groupproj', sGroup, [ InputOf( 'C:\G\A\A.dproj', DprojOf( 'Application', [ ] ) ),
    InputOf( 'C:\G\B\B.dproj', DprojOf( 'Application', [ ] ) ) ] );

  Assert.AreEqual( 2, Length( raPlan ) );
  Assert.AreEqual( 0, Length( raPlan[ 0 ].DependsOn ) );
  Assert.AreEqual( 1, Length( raPlan[ 1 ].DependsOn ) );
  Assert.AreEqual( 0, raPlan[ 1 ].DependsOn[ 0 ] );

end;

procedure TTestParallelBuildCore.TestPlanHonoursAbsoluteGroupPaths;
begin

  // The library lives on another drive, so the IDE writes it into the group as an absolute path.
  var sGroup :=
    '<Project><ItemGroup>' +
    '<Projects Include="D:\Lib\Dll\Dll.dproj"><Dependencies/></Projects>' +
    '<Projects Include="App\App.dproj"><Dependencies>D:\Lib\Dll\Dll.dproj</Dependencies></Projects>' +
    '</ItemGroup></Project>';
  var raPlan := BuildPlan( 'E:\Grp\All.groupproj', sGroup, [ InputOf( 'D:\Lib\Dll\Dll.dproj', DprojOf( 'Library', [ ] ) ),
    InputOf( 'E:\Grp\App\App.dproj', DprojOf( 'Application', [ ] ) ) ] );

  Assert.AreEqual( 0, Length( raPlan[ 0 ].DependsOn ) );
  Assert.AreEqual( 1, Length( raPlan[ 1 ].DependsOn ) );
  Assert.AreEqual( 0, raPlan[ 1 ].DependsOn[ 0 ] );

end;

procedure TTestParallelBuildCore.TestPlanPackageRequires;
begin

  // 0 Base, 1 Extra ( requires Base and the RTL ), 2 Alone ( requires only the RTL ).
  var raPlan := BuildPlan( 'C:\G\All.groupproj', '', [ InputOf( 'C:\G\Base\Base.dproj', DprojOf( 'Package', [ 'rtl' ] ) ),
    InputOf( 'C:\G\Extra\Extra.dproj', DprojOf( 'Package', [ 'rtl', 'base' ] ) ),
    InputOf( 'C:\G\Alone\Alone.dproj', DprojOf( 'Package', [ 'rtl' ] ) ) ] );

  Assert.AreEqual( pkPackage, raPlan[ 1 ].Kind );
  Assert.AreEqual( 0, Length( raPlan[ 0 ].DependsOn ) );
  Assert.AreEqual( 1, Length( raPlan[ 1 ].DependsOn ) );
  Assert.AreEqual( 0, raPlan[ 1 ].DependsOn[ 0 ] );
  Assert.AreEqual( 0, Length( raPlan[ 2 ].DependsOn ) );

end;

procedure TTestParallelBuildCore.TestPlanApplicationsWaitForPackages;
begin

  // The application comes first in the group and still waits for both packages.
  var raPlan := BuildPlan( 'C:\G\All.groupproj', '', [ InputOf( 'C:\G\App\App.dproj', DprojOf( 'Application', [ ] ) ),
    InputOf( 'C:\G\Base\Base.dproj', DprojOf( 'Package', [ ] ) ), InputOf( 'C:\G\Dll\Dll.dproj', DprojOf( 'Library', [ ] ) ),
    InputOf( 'C:\G\Extra\Extra.dproj', DprojOf( 'Package', [ ] ) ) ] );

  Assert.AreEqual( 2, Length( raPlan[ 0 ].DependsOn ) );
  Assert.IsTrue( Holds( raPlan[ 0 ].DependsOn, 1 ) and Holds( raPlan[ 0 ].DependsOn, 3 ) );
  Assert.AreEqual( 2, Length( raPlan[ 2 ].DependsOn ) );
  Assert.IsTrue( Holds( raPlan[ 2 ].DependsOn, 1 ) and Holds( raPlan[ 2 ].DependsOn, 3 ) );
  Assert.AreEqual( 0, Length( raPlan[ 1 ].DependsOn ) );
  Assert.AreEqual( 0, Length( raPlan[ 3 ].DependsOn ) );

end;

procedure TTestParallelBuildCore.TestPlanIndependentApplications;
begin

  var raPlan := BuildPlan( 'C:\G\All.groupproj', '', [ InputOf( 'C:\G\A\A.dproj', SAMPLE_DPROJ ),
    InputOf( 'C:\G\B\B.dproj', SAMPLE_DPROJ ) ] );

  Assert.AreEqual( 0, Length( raPlan[ 0 ].DependsOn ) );
  Assert.AreEqual( 0, Length( raPlan[ 1 ].DependsOn ) );
  Assert.AreEqual( 'C:\G\A\WIN64\RELEASE', raPlan[ 0 ].LockKey, False );
  Assert.AreEqual( 'C:\G\B\WIN64\RELEASE', raPlan[ 1 ].LockKey, False );
  Assert.AreEqual( 'Release', raPlan[ 0 ].Config, False );
  Assert.AreEqual( 'Win64', raPlan[ 0 ].Platform, False );

end;

procedure TTestParallelBuildCore.TestPlanPackageDependsOnApplication;
begin

  var sGroup := '<Project><ItemGroup><Projects Include="P\P.dproj"><Dependencies>Gen\Gen.dproj</Dependencies></Projects>' +
    '<Projects Include="Q\Q.dproj"><Dependencies/></Projects><Projects Include="Gen\Gen.dproj"><Dependencies/></Projects>' +
    '</ItemGroup></Project>';
  var saPlan := BuildPlan( 'C:\G\All.groupproj', sGroup, [ InputOf( 'C:\G\P\P.dproj', DprojOf( 'Package', [ ] ) ),
    InputOf( 'C:\G\Q\Q.dproj', DprojOf( 'Package', [ ] ) ), InputOf( 'C:\G\Gen\Gen.dproj', DprojOf( 'Application', [ ] ) ) ] );

  Assert.IsTrue( Holds( saPlan[ 0 ].DependsOn, 2 ), 'the declared dependency' );
  Assert.IsFalse( Holds( saPlan[ 2 ].DependsOn, 0 ), 'the generator waits for the package that waits for it' );
  Assert.IsTrue( Holds( saPlan[ 2 ].DependsOn, 1 ), 'the generator still waits for the other package' );

end;

procedure TTestParallelBuildCore.TestPlanPackageDependsOnApplicationThroughAnother;
begin

  var sGroup := '<Project><ItemGroup><Projects Include="P\P.dproj"><Dependencies>Gen\Gen.dproj</Dependencies></Projects>' +
    '</ItemGroup></Project>';
  var saPlan := BuildPlan( 'C:\G\All.groupproj', sGroup, [ InputOf( 'C:\G\P\P.dproj', DprojOf( 'Package', [ ] ) ),
    InputOf( 'C:\G\R\R.dproj', DprojOf( 'Package', [ 'P' ] ) ), InputOf( 'C:\G\Gen\Gen.dproj', DprojOf( 'Application', [ ] ) ) ] );

  Assert.IsTrue( Holds( saPlan[ 1 ].DependsOn, 0 ), 'R requires P' );
  Assert.AreEqual<Integer>( 0, Length( saPlan[ 2 ].DependsOn ), 'both packages wait for the generator' );

end;

procedure TTestParallelBuildCore.TestPlanWaitsForSameNamedPackages;
begin

  var saPlan := BuildPlan( 'C:\G\All.groupproj', '', [ InputOf( 'C:\G\D12\Foo.dproj', DprojOf( 'Package', [ ] ) ),
    InputOf( 'C:\G\D13\Foo.dproj', DprojOf( 'Package', [ ] ) ), InputOf( 'C:\G\App\App.dproj', DprojOf( 'Application', [ ] ) ),
    InputOf( 'C:\G\Bar\Bar.dproj', DprojOf( 'Package', [ 'Foo' ] ) ) ] );

  Assert.IsTrue( Holds( saPlan[ 2 ].DependsOn, 0 ), 'the application and the first Foo' );
  Assert.IsTrue( Holds( saPlan[ 2 ].DependsOn, 1 ), 'the application and the second Foo' );
  Assert.IsTrue( Holds( saPlan[ 3 ].DependsOn, 0 ), 'Bar and the first Foo' );
  Assert.IsTrue( Holds( saPlan[ 3 ].DependsOn, 1 ), 'Bar and the second Foo' );

end;

procedure TTestParallelBuildCore.TestScheduleSerialisesSharedOutputFile;
const
  DPROJ = '<Project><PropertyGroup><AppType>Application</AppType><DCC_DcuOutput>dcu</DCC_DcuOutput>' +
    '<DCC_ExeOutput>..\bin</DCC_ExeOutput></PropertyGroup></Project>';
begin

  var saPlan := BuildPlan( '', '', [ InputOf( 'C:\G\One\App.dproj', DPROJ ), InputOf( 'C:\G\Two\App.dproj', DPROJ ),
    InputOf( 'C:\G\Two\Other.dproj', DPROJ.Replace( '>dcu<', '>dcu2<' ) ) ] );
  Assert.AreNotEqual( saPlan[ 0 ].LockKey, saPlan[ 1 ].LockKey, 'the DCU folders differ' );

  var oSchedule := TParallelSchedule.Create( saPlan, 8 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    Assert.AreEqual( 2, oSchedule.NextToStart, 'the second App writes the same exe' );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    oSchedule.Finished( 0, True );
    Assert.AreEqual( 1, oSchedule.NextToStart );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestXmlEntitiesAreDecoded;
var
  saProjects        : TArray<string>;
  saDependencies    : TArray<TArray<string>>;
begin

  ParseGroupProjects( '<Projects Include="R&amp;D\A.dproj"><Dependencies>&apos;x&apos;\B.dproj;S&amp;T\C.dproj</Dependencies></Projects>',
    saProjects, saDependencies );
  Assert.AreEqual( 'R&D\A.dproj', saProjects[ 0 ], False );
  Assert.AreEqual( '''x''\B.dproj|S&T\C.dproj', string.Join( '|', saDependencies[ 0 ] ), False );

  Assert.AreEqual( 'C:\R&D\bin', ResolveDprojProperty( '<PropertyGroup><DCC_ExeOutput>C:\R&amp;D\bin</DCC_ExeOutput></PropertyGroup>',
    'DCC_ExeOutput', 'Release', 'Win64' ), False );
  // Escaped once, so unescaped once
  Assert.AreEqual( '&lt;', ResolveDprojProperty( '<PropertyGroup><X>&amp;lt;</X></PropertyGroup>', 'X', 'Release', 'Win64' ), False );

end;

procedure TTestParallelBuildCore.TestProjectOutputFilesOfASuffixedDll;
begin

  var sDproj := '<PropertyGroup><AppType>Library</AppType><DllSuffix>D130</DllSuffix></PropertyGroup>';
  Assert.AreEqual( 'C:\G\Foo.dll|C:\G\FooD130.dll|C:\G\FooD130x64.dll|C:\G\Foo' + IntToStr( Round( CompilerVersion * 10 ) ) + '.dll',
    string.Join( '|', ProjectOutputFiles( 'C:\G\Foo.dproj', sDproj,
      'library Foo;'#13#10'{$LIBSUFFIX ''D130x64''}'#13#10'{$LIBSUFFIX ''D130''}'#13#10'{$LIBSUFFIX AUTO}',
      'Release', 'Win64', pkLibrary ) ), False );
  Assert.AreEqual( 'C:\G\Foo.dll|C:\G\libFoo.dll', string.Join( '|', ProjectOutputFiles( 'C:\G\Foo.dproj', '',
    '{$LIBPREFIX ''lib''}', 'Release', 'Win64', pkLibrary ) ), False );
  Assert.AreEqual( 'C:\G\Foo.exe', string.Join( '|', ProjectOutputFiles( 'C:\G\Foo.dproj', sDproj, '{$LIBSUFFIX ''X''}',
    'Release', 'Win64', pkApplication ) ), False, 'an exe has no suffix' );

end;

procedure TTestParallelBuildCore.TestScheduleRespectsWorkerLimit;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ ] ), ProjectOf( 'B', [ ] ), ProjectOf( 'C', [ ] ) ], 2 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    Assert.AreEqual( 1, oSchedule.NextToStart );
    Assert.AreEqual( -1, oSchedule.NextToStart, 'a third project started with two workers' );
    Assert.AreEqual( 2, oSchedule.RunningCount );
    Assert.IsFalse( oSchedule.Done );
    oSchedule.Finished( 0, True );
    Assert.AreEqual( 2, oSchedule.NextToStart );
    oSchedule.Finished( 1, True );
    oSchedule.Finished( 2, True );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    Assert.IsTrue( oSchedule.Done );
    Assert.AreEqual( 3, oSchedule.CountOf( psSucceeded ) );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleSerialisesSharedDcuFolder;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ ], 'C:\G\TOOLS\WIN64\RELEASE' ),
    ProjectOf( 'B', [ ], 'C:\G\TOOLS\WIN64\RELEASE' ), ProjectOf( 'C', [ ] ) ], 8 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    // B shares A's DCU folder, so C starts and B does not.
    Assert.AreEqual( 2, oSchedule.NextToStart );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    oSchedule.Finished( 0, True );
    Assert.AreEqual( 1, oSchedule.NextToStart );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleWaitsForDependency;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'App', [ 1 ] ), ProjectOf( 'Pkg', [ ] ) ], 8 );
  try
    Assert.AreEqual( 1, oSchedule.NextToStart );
    Assert.AreEqual( -1, oSchedule.NextToStart, 'the application started before its package finished' );
    oSchedule.Finished( 1, True );
    Assert.AreEqual( 0, oSchedule.NextToStart );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleFailureSkipsDependents;
begin

  // C waits for B, which waits for A.
  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ ] ), ProjectOf( 'B', [ 0 ] ), ProjectOf( 'C', [ 1 ] ) ], 8 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    oSchedule.Finished( 0, False );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    Assert.AreEqual( psFailed, oSchedule.States[ 0 ] );
    Assert.AreEqual( psSkipped, oSchedule.States[ 1 ] );
    Assert.AreEqual( psSkipped, oSchedule.States[ 2 ] );
    Assert.AreEqual( 'not built: A did not build', oSchedule.SkipReasons[ 1 ], False );
    Assert.AreEqual( 'not built: B did not build', oSchedule.SkipReasons[ 2 ], False );
    Assert.IsTrue( oSchedule.Done );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleFailureLeavesIndependentProjects;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ ] ), ProjectOf( 'B', [ ] ) ], 1 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    oSchedule.Finished( 0, False );
    Assert.AreEqual( 1, oSchedule.NextToStart, 'an unrelated project was not built after a failure' );
    oSchedule.Finished( 1, True );
    Assert.AreEqual( psSucceeded, oSchedule.States[ 1 ] );
    Assert.AreEqual( '', oSchedule.SkipReasons[ 1 ], False );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleCircularDependenciesSkipped;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ 1 ] ), ProjectOf( 'B', [ 0 ] ), ProjectOf( 'C', [ ] ) ], 8 );
  try
    Assert.AreEqual( 2, oSchedule.NextToStart );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    Assert.IsFalse( oSchedule.Done, 'C is still running' );
    oSchedule.Finished( 2, True );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    Assert.AreEqual( psSkipped, oSchedule.States[ 0 ] );
    Assert.AreEqual( psSkipped, oSchedule.States[ 1 ] );
    Assert.AreEqual( 'not built: its dependencies form a circle', oSchedule.SkipReasons[ 0 ], False );
    Assert.IsTrue( oSchedule.Done );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleCancelWaiting;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ ] ), ProjectOf( 'B', [ ] ), ProjectOf( 'C', [ ] ) ], 1 );
  try
    Assert.AreEqual( 0, oSchedule.NextToStart );
    oSchedule.CancelWaiting( 'stopped' );
    Assert.AreEqual( psRunning, oSchedule.States[ 0 ] );
    Assert.AreEqual( psSkipped, oSchedule.States[ 1 ] );
    Assert.AreEqual( 'stopped', oSchedule.SkipReasons[ 2 ], False );
    Assert.IsFalse( oSchedule.Done, 'the running project has not finished' );
    oSchedule.Finished( 0, True );
    Assert.AreEqual( -1, oSchedule.NextToStart );
    Assert.IsTrue( oSchedule.Done );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestScheduleFinishedNeedsRunningProject;
begin

  var oSchedule := TParallelSchedule.Create( [ ProjectOf( 'A', [ ] ) ], 1 );
  try
    Assert.WillRaise(
      procedure
      begin
        oSchedule.Finished( 0, True );
      end, EInvalidOpException );
  finally
    oSchedule.Free;
  end;

end;

procedure TTestParallelBuildCore.TestEffectiveWorkerCount;
begin

  Assert.AreEqual( 8, EffectiveWorkerCount( 0, 12 ), 'automatic is capped at eight' );
  Assert.AreEqual( 8, EffectiveWorkerCount( 0, 8 ) );
  Assert.AreEqual( 4, EffectiveWorkerCount( 0, 4 ), 'automatic is one per CPU' );
  Assert.AreEqual( 1, EffectiveWorkerCount( 0, 0 ), 'never fewer than one' );
  Assert.AreEqual( 2, EffectiveWorkerCount( -1, 2 ), 'a negative setting is automatic' );
  Assert.AreEqual( 3, EffectiveWorkerCount( 3, 12 ), 'a setting wins' );
  Assert.AreEqual( 12, EffectiveWorkerCount( 12, 4 ), 'a setting may exceed the CPU count' );
  Assert.AreEqual( 32, EffectiveWorkerCount( 99, 12 ), 'a setting is capped at the limit' );
  Assert.AreEqual( 32, EffectiveWorkerCount( 32, 12 ) );

end;

procedure TTestParallelBuildCore.TestQuoteArgument;
begin

  Assert.AreEqual( '/t:Build', QuoteArgument( '/t:Build' ), False );
  Assert.AreEqual( '"C:\My Projects\App.dproj"', QuoteArgument( 'C:\My Projects\App.dproj' ), False );
  Assert.AreEqual( '""', QuoteArgument( '' ), False );
  Assert.AreEqual( '"say \"hi\""', QuoteArgument( 'say "hi"' ), False );
  // A trailing backslash would otherwise escape the closing quote.
  Assert.AreEqual( '"C:\My Dir\\"', QuoteArgument( 'C:\My Dir\' ), False );
  Assert.AreEqual( '"a\\\"b c"', QuoteArgument( 'a\"b c' ), False );
  Assert.AreEqual( 'C:\NoSpace\', QuoteArgument( 'C:\NoSpace\' ), False );

end;

procedure TTestParallelBuildCore.TestMSBuildCommandLine;
begin

  Assert.AreEqual(
    'C:\Fw\MSBuild.exe "C:\My Projects\App.dproj" /t:Build /p:Config=Release /p:Platform=Win64 /nologo /v:minimal /nr:false',
    MSBuildCommandLine( 'C:\Fw\MSBuild.exe', 'C:\My Projects\App.dproj', 'Release', 'Win64' ), False );
  Assert.AreEqual(
    '"C:\Net Fw\MSBuild.exe" C:\P\App.dproj /t:Build "/p:Config=My Config" /p:Platform=Win32 /nologo /v:minimal /nr:false',
    MSBuildCommandLine( 'C:\Net Fw\MSBuild.exe', 'C:\P\App.dproj', 'My Config', 'Win32' ), False );

end;

procedure TTestParallelBuildCore.TestEcc32CommandLine;
begin

  Assert.AreEqual(
    '"C:\EL 7\ecc32.exe" "--el_alter_exe=C:\P\App.dproj;C:\Out Dir\App.exe" "--el_config=C:\Profiles\App.eof"',
    Ecc32CommandLine( 'C:\EL 7\ecc32.exe', 'C:\P\App.dproj', 'C:\Out Dir\App.exe', 'C:\Profiles\App.eof' ), False );

end;

procedure TTestParallelBuildCore.TestParseSetOutput;
begin

  var saVariables := ParseSetOutput( 'BDS=C:\Studio\37.0'#13#10'PATH=C:\A;C:\B'#13#10#13#10'=C:=C:\Hidden'#13#10'NoEquals'#13#10'X=1=2' );

  Assert.AreEqual( 3, Length( saVariables ) );
  Assert.AreEqual( 'BDS=C:\Studio\37.0', saVariables[ 0 ], False );
  Assert.AreEqual( 'PATH=C:\A;C:\B', saVariables[ 1 ], False );
  Assert.AreEqual( 'X=1=2', saVariables[ 2 ], False );

end;

procedure TTestParallelBuildCore.TestEnvironmentValue;
begin

  var saVariables: TArray<string> := [ 'FrameworkDirOld=C:\Old', 'FrameworkDir=C:\Fw', 'Empty=' ];

  Assert.AreEqual( 'C:\Fw', EnvironmentValue( saVariables, 'FRAMEWORKDIR' ), False );
  Assert.AreEqual( 'C:\Old', EnvironmentValue( saVariables, 'FrameworkDirOld' ), False );
  Assert.AreEqual( '', EnvironmentValue( saVariables, 'Empty' ), False );
  Assert.AreEqual( '', EnvironmentValue( saVariables, 'Framework' ), False );

end;

procedure TTestParallelBuildCore.TestEnvironmentBlock;
begin

  Assert.AreEqual( 'A=1'#0'B=2'#0, EnvironmentBlock( [ 'A=1', 'B=2' ] ), False );
  Assert.AreEqual( '', EnvironmentBlock( [ ] ), False );

end;

procedure TTestParallelBuildCore.TestMSBuildExeFromEnvironment;
begin

  Assert.AreEqual( 'C:\Fw\v4\MSBuild.exe', MSBuildExeFromEnvironment( [ 'FrameworkDir=C:\Fw\v4' ] ), False );
  Assert.AreEqual( 'C:\Fw\v4\MSBuild.exe', MSBuildExeFromEnvironment( [ 'FrameworkDir=C:\Fw\v4\' ] ), False );
  Assert.AreEqual( '', MSBuildExeFromEnvironment( [ 'BDS=C:\Studio' ] ), False );

end;

procedure TTestParallelBuildCore.TestParseErrorLine;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsTrue( ParseBuildLine(
    'C:\P\Unit1.pas(42): error E2003: Undeclared identifier: ''Foo'' [C:\P\App.dproj]', rDiagnostic ) );
  Assert.AreEqual( dkError, rDiagnostic.Kind );
  Assert.AreEqual( 'C:\P\Unit1.pas', rDiagnostic.FileName, False );
  Assert.AreEqual( 42, rDiagnostic.Line );
  Assert.AreEqual( 'E2003', rDiagnostic.Code, False );
  Assert.AreEqual( 'Undeclared identifier: ''Foo''', rDiagnostic.Text, False );

  // A line and column position.
  Assert.IsTrue( ParseBuildLine( 'Unit2.pas(7,15): error E2029: '';'' expected but ''END'' found', rDiagnostic ) );
  Assert.AreEqual( 'Unit2.pas', rDiagnostic.FileName, False );
  Assert.AreEqual( 7, rDiagnostic.Line );

end;

procedure TTestParallelBuildCore.TestParseHintLine;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsTrue( ParseBuildLine(
    'C:\P\Unit1.pas(10): Hint warning H2077: Value assigned to ''X'' never used [C:\P\App.dproj]', rDiagnostic ) );
  Assert.AreEqual( dkHint, rDiagnostic.Kind );
  Assert.AreEqual( 'H2077', rDiagnostic.Code, False );
  Assert.AreEqual( 10, rDiagnostic.Line );
  Assert.AreEqual( 'Value assigned to ''X'' never used', rDiagnostic.Text, False );

end;

procedure TTestParallelBuildCore.TestParseWarningAndFatalLines;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsTrue( ParseBuildLine( 'C:\P\Unit1.pas(3): warning W1000: Symbol ''Old'' is deprecated [C:\P\App.dproj]', rDiagnostic ) );
  Assert.AreEqual( dkWarning, rDiagnostic.Kind );
  Assert.AreEqual( 'W1000', rDiagnostic.Code, False );

  Assert.IsTrue( ParseBuildLine( 'C:\P\App.dpr(9): error F2063: Could not compile used unit ''Unit1.pas'' [C:\P\App.dproj]',
    rDiagnostic ) );
  Assert.AreEqual( dkFatal, rDiagnostic.Kind );
  Assert.AreEqual( 'F2063', rDiagnostic.Code, False );

  // A fatal error with no position.
  Assert.IsTrue( ParseBuildLine( 'App.dpr : fatal error F1026: File not found: ''Missing.dpr''', rDiagnostic ) );
  Assert.AreEqual( dkFatal, rDiagnostic.Kind );
  Assert.AreEqual( 'F1026', rDiagnostic.Code, False );
  Assert.AreEqual( 0, rDiagnostic.Line );

end;

procedure TTestParallelBuildCore.TestParseMSBuildLines;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsTrue( ParseBuildLine(
    'C:\Studio\Bin\CodeGear.Delphi.Targets(429,5): error MSB3073: The command "x" exited with code 1. [C:\P\App.dproj]',
    rDiagnostic ) );
  Assert.AreEqual( dkError, rDiagnostic.Kind );
  Assert.AreEqual( 'MSB3073', rDiagnostic.Code, False );
  Assert.AreEqual( 'The command "x" exited with code 1.', rDiagnostic.Text, False );

  Assert.IsTrue( ParseBuildLine( 'C:\Fw\Microsoft.Common.targets(2123,5): warning MSB3277: Found conflicts', rDiagnostic ) );
  Assert.AreEqual( dkWarning, rDiagnostic.Kind );

  Assert.IsTrue( ParseBuildLine( 'MSBUILD : error MSB1009: Project file does not exist.', rDiagnostic ) );
  Assert.AreEqual( dkError, rDiagnostic.Kind );
  Assert.AreEqual( 'MSB1009', rDiagnostic.Code, False );
  Assert.AreEqual( '', rDiagnostic.FileName, False );

  Assert.IsTrue( ParseBuildLine( 'App.dproj : warning MSB4011: imported twice', rDiagnostic ) );
  Assert.AreEqual( dkWarning, rDiagnostic.Kind );
  Assert.AreEqual( 'MSB4011', rDiagnostic.Code, False );

end;

procedure TTestParallelBuildCore.TestParseIgnoresChatter;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsFalse( ParseBuildLine( '42 lines, 0.05 seconds, 12345 bytes code, 100 bytes data.', rDiagnostic ) );
  Assert.IsFalse( ParseBuildLine( 'Build succeeded with 0 error(s) and 0 warning(s)', rDiagnostic ) );
  Assert.IsFalse( ParseBuildLine( 'warning: this is just a remark', rDiagnostic ) );
  Assert.IsFalse( ParseBuildLine( '', rDiagnostic ) );
  Assert.IsFalse( ParseBuildLine( 'Embarcadero Delphi for Win64 compiler version 37.0', rDiagnostic ) );

end;

procedure TTestParallelBuildCore.TestParseResourceCompilerLines;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsTrue( ParseBuildLine( 'C:\P\foo.rc(12): error RC2135: file not found: missing.ico [C:\P\App.dproj]', rDiagnostic ) );
  Assert.AreEqual( dkError, rDiagnostic.Kind );
  Assert.AreEqual( 'C:\P\foo.rc', rDiagnostic.FileName, False );
  Assert.AreEqual( 12, rDiagnostic.Line );
  Assert.AreEqual( 'RC2135', rDiagnostic.Code, False );
  Assert.AreEqual( 'file not found: missing.ico', rDiagnostic.Text, False );

  Assert.IsTrue( ParseBuildLine( 'foo.rc(3) : fatal error RC1015 : cannot open include file ''x.h''.', rDiagnostic ) );
  Assert.AreEqual( dkError, rDiagnostic.Kind );
  Assert.AreEqual( 'foo.rc', rDiagnostic.FileName, False );
  Assert.AreEqual( 'RC1015', rDiagnostic.Code, False );

  Assert.IsTrue( ParseBuildLine( 'foo.rc(4) : warning RC4005 : ''X'' : redefinition', rDiagnostic ) );
  Assert.AreEqual( dkWarning, rDiagnostic.Kind );

end;

procedure TTestParallelBuildCore.TestParseDelphiLinesWithoutPosition;
var
  rDiagnostic       : TBuildDiagnostic;
begin

  Assert.IsTrue( ParseBuildLine( 'App.dproj : Hint warning H2675: Directory not found: C:\Gone [C:\P\App.dproj]', rDiagnostic ) );
  Assert.AreEqual( dkHint, rDiagnostic.Kind );
  Assert.AreEqual( 'H2675', rDiagnostic.Code, False );
  Assert.AreEqual( 'Directory not found: C:\Gone', rDiagnostic.Text, False );
  Assert.AreEqual( 0, rDiagnostic.Line );

  Assert.IsTrue( ParseBuildLine( 'warning W1055: Published caused RTTI to be added', rDiagnostic ) );
  Assert.AreEqual( dkWarning, rDiagnostic.Kind );
  Assert.AreEqual( 'W1055', rDiagnostic.Code, False );

  Assert.IsFalse( ParseBuildLine( 'Step 2 : warning W12: my own remark', rDiagnostic ), 'not a compiler''s number' );
  Assert.IsFalse( ParseBuildLine( 'warning level4: set', rDiagnostic ), 'not a compiler''s code' );

end;

procedure TTestParallelBuildCore.TestParseWarningTurnedIntoError;
begin

  Assert.IsTrue( HasErrors( ParseBuildOutput( 'U.pas(7): error W1036: Variable ''s'' might not have been initialized' ) ) );

end;

procedure TTestParallelBuildCore.TestIsLeftOutOfEurekaLog;
begin

  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', 'Other; tool' ) );
  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', 'Tool.dproj;' ) );
  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\My.Tool.dproj', 'My.Tool' ), 'a dot in the name is no extension' );
  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', 'Other, Tool' ), 'separated by commas' );
  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', 'tool.exe' ), 'the program' );
  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', 'Tool.dpr' ), 'the source' );
  Assert.IsTrue( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', 'C:\P\Tool.dproj' ), 'a full path' );
  Assert.IsFalse( IsLeftOutOfEurekaLog( 'C:\P\ToolBox.dproj', 'Tool' ) );
  Assert.IsFalse( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', '' ) );
  Assert.IsFalse( IsLeftOutOfEurekaLog( 'C:\P\Tool.dproj', ' ; ' ) );

end;

procedure TTestParallelBuildCore.TestDprojMainSource;
begin

  Assert.AreEqual( 'C:\P\Prog.dpr', DprojMainSource( 'C:\P\App.dproj',
    '<DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>' +
    '<PropertyGroup><MainSource>Prog.dpr</MainSource></PropertyGroup>' ), False );
  Assert.AreEqual( 'C:\Src\R&D.dpk', DprojMainSource( 'C:\P\App.dproj', '<MainSource>..\Src\R&amp;D.dpk</MainSource>' ), False );
  Assert.AreEqual( 'C:\P\App.dpr', DprojMainSource( 'C:\P\App.dproj', '<Project></Project>' ), False );

end;

procedure TTestParallelBuildCore.TestOutputIsNamedAfterTheMainSource;
const
  cMain             = '<MainSource>Prog.dpr</MainSource>';
begin

  Assert.AreEqual( 'C:\P\Prog.exe', ProjectOutputFile( 'C:\P\App.dproj', cMain, 'Release', 'Win64', pkApplication ), False );
  Assert.AreEqual( 'C:\P\Prog.dll', ProjectOutputFiles( 'C:\P\App.dproj', cMain, '', 'Release', 'Win64', pkLibrary )[ 0 ], False );
  Assert.IsTrue( OutputLockKey( 'C:\P\App.dproj', '<MainSource>Pack.dpk</MainSource>', 'Release', 'Win64', pkPackage )
    .EndsWith( '\PACK.BPL' ) );

end;

procedure TTestParallelBuildCore.TestPlanPackageRequiresByMainSourceName;
begin

  var raPlan := BuildPlan( 'C:\G\All.groupproj', '', [
    InputOf( 'C:\G\User.dproj', DprojOf( 'Package', [ 'Core' ] ) ),
    InputOf( 'C:\G\Core_D13.dproj', DprojOf( 'Package', [ ] ) + '<MainSource>Core.dpk</MainSource>' ) ] );

  Assert.IsTrue( Holds( raPlan[ 0 ].DependsOn, 1 ) );

end;

procedure TTestParallelBuildCore.TestParseBuildOutput;
begin

  var raDiagnostics := ParseBuildOutput(
    'Compiling'#13#10 +
    'U.pas(1): Hint warning H2164: Variable ''i'' is declared but never used [P.dproj]'#13#10 +
    'U.pas(2): warning W1036: Variable ''s'' might not have been initialized [P.dproj]'#13#10 +
    'U.pas(1): Hint warning H2164: Variable ''i'' is declared but never used [P.dproj]'#13#10 +
    'Done'#13#10 );

  Assert.AreEqual( 2, Length( raDiagnostics ) );
  Assert.AreEqual( dkHint, raDiagnostics[ 0 ].Kind );
  Assert.AreEqual( dkWarning, raDiagnostics[ 1 ].Kind );
  Assert.IsFalse( HasErrors( raDiagnostics ), 'hints and warnings are not errors' );

  raDiagnostics := ParseBuildOutput( 'U.pas(5): error E2003: Undeclared identifier: ''x'''#10'U.pas(9): warning W1000: old' );

  Assert.AreEqual( 2, Length( raDiagnostics ) );
  Assert.IsTrue( HasErrors( raDiagnostics ) );
  Assert.IsTrue( HasErrors( ParseBuildOutput( 'P.dpr(3): error F2063: Could not compile used unit ''U.pas''' ) ), 'a fatal error is an error' );
  Assert.AreEqual( 0, Length( ParseBuildOutput( '' ) ) );

end;

procedure TTestParallelBuildCore.TestUnexplainedFailureLinesOfABuildEvent;
const
  cEvent            = '  The disk in drive X is not ready'#13#10#13#10 +
    'C:\Studio\Bin\CodeGear.Common.Targets(429,5): error MSB3073: The command "copy a x:" exited with code 1. [C:\P\App.dproj]'#13#10;
begin

  var saLines := UnexplainedFailureLines( cEvent, ParseBuildOutput( cEvent ) );

  Assert.AreEqual( 1, Length( saLines ), 'the event''s own line, not the error again' );
  Assert.AreEqual( '  The disk in drive X is not ready', saLines[ 0 ], False );

  for var sError in [ 'U.pas(5): error E2003: Undeclared identifier: ''x''', 'A.rc(3) : error RC2135 : file not found: a.ico' ] do
    Assert.AreEqual( 0, Length( UnexplainedFailureLines( cEvent + sError, ParseBuildOutput( cEvent + sError ) ) ), sError );

end;

procedure TTestParallelBuildCore.TestUnexplainedFailureLinesWithoutAnError;
begin

  var sOutput := 'U.pas(1): Hint warning H2164: Variable ''i'' is declared but never used [P.dproj]'#13#10;
  for var iI := 1 to 20 do
    sOutput := sOutput + 'line ' + iI.ToString + #13#10' '#13#10;

  var saLines := UnexplainedFailureLines( sOutput, ParseBuildOutput( sOutput ) );

  Assert.AreEqual( 15, Length( saLines ) );
  Assert.AreEqual( 'line 6', saLines[ 0 ], False );
  Assert.AreEqual( 'line 20', saLines[ 14 ], False );

  sOutput := 'U.pas(1): Hint warning H2164: Variable ''i'' is declared but never used [P.dproj]'#13#10'stopped'#13#10;
  saLines := UnexplainedFailureLines( sOutput, ParseBuildOutput( sOutput ) );

  Assert.AreEqual( 1, Length( saLines ), 'the hint is not repeated' );
  Assert.AreEqual( 'stopped', saLines[ 0 ], False );
  Assert.AreEqual( 0, Length( UnexplainedFailureLines( '', nil ) ) );

end;

procedure TTestParallelBuildCore.TestSaveBrokeOffAtEveryByte;
const
  cDproj            = '<?xml version="1.0"?>'#13#10'<Project A="a>b"><!-- <x> --><G N=''/>''/><T>1 '#$FC' <![CDATA[</Project>]]></T></Project>';
  cComment          = #13#10'<!-- EurekaLog <x> -->'#13#10;
begin

  for var sText in TArray<string>.Create( cDproj + #13#10, cDproj + cComment ) do
    for var oEncoding in TArray<TEncoding>.Create( TEncoding.UTF8, TEncoding.Unicode, TEncoding.BigEndianUnicode ) do
    begin
      var naWhole := oEncoding.GetPreamble + oEncoding.GetBytes( sText );
      Assert.IsFalse( ProjectSaveBrokeOff( naWhole, naWhole ), 'whole, ' + oEncoding.EncodingName );
      // Only the line break after the last tag may be missing
      var iWhole := Length( oEncoding.GetPreamble ) + oEncoding.GetByteCount( TrimRight( sText ) );
      for var iLength := 0 to iWhole - 1 do
        if not ProjectSaveBrokeOff( naWhole, Copy( naWhole, 0, iLength ) ) then
          Assert.Fail( Format( '%s cut at %d of %d', [ oEncoding.EncodingName, iLength, iWhole ] ) );
    end;

  // No byte-order mark, and ANSI
  var naAnsi := TEncoding.ANSI.GetBytes( cDproj );
  Assert.IsFalse( ProjectSaveBrokeOff( naAnsi, naAnsi ) );
  Assert.IsTrue( ProjectSaveBrokeOff( naAnsi, Copy( naAnsi, 0, 40 ) ) );

end;

procedure TTestParallelBuildCore.TestSaveBrokeOffLeavesWholeFiles;
begin

  var naBefore := TEncoding.UTF8.GetBytes( '<?xml version="1.0"?><!-- c --><Project><V>10</V></Project>' );
  Assert.IsFalse( ProjectSaveBrokeOff( naBefore, TEncoding.UTF8.GetBytes( '<Project><V>9</V></Project>' ) ), 'shorter' );
  Assert.IsFalse( ProjectSaveBrokeOff( naBefore, TEncoding.UTF8.GetBytes( '<Project/>' ) ), 'one empty element' );
  Assert.IsFalse( ProjectSaveBrokeOff( TEncoding.UTF8.GetBytes( '<Project><V>' ), nil ), 'broken before: nothing better to put back' );
  Assert.IsFalse( ProjectSaveBrokeOff( nil, nil ) );

end;

procedure TTestParallelBuildCore.TestIsDUnitXRunner;
begin

  Assert.IsTrue( IsDUnitXRunner( 'program T; uses System.SysUtils, DUnitX.TestFramework, Tests; begin end.' ) );
  Assert.IsFalse( IsDUnitXRunner( 'program App; uses Vcl.Forms, MainUnit; begin end.' ) );
  Assert.IsFalse( IsDUnitXRunner( 'program App; uses MyDUnitX.TestFrameworkHelper; begin end.' ) );

end;

procedure TTestParallelBuildCore.TestShouldRunEurekaLog;
begin

  Assert.IsTrue( ShouldRunEurekaLog( True, 'Release', pkApplication, True, False ) );
  Assert.IsTrue( ShouldRunEurekaLog( True, 'RELEASE', pkLibrary, True, False ), 'a DLL is post-processed too' );
  Assert.IsFalse( ShouldRunEurekaLog( False, 'Release', pkApplication, True, False ), 'the setting is off' );
  Assert.IsFalse( ShouldRunEurekaLog( True, 'Debug', pkApplication, True, False ), 'a Debug build' );
  Assert.IsFalse( ShouldRunEurekaLog( True, 'Release', pkPackage, True, False ), 'a package' );
  Assert.IsFalse( ShouldRunEurekaLog( True, 'Release', pkApplication, False, False ), 'no .eof' );
  Assert.IsFalse( ShouldRunEurekaLog( True, 'Release', pkApplication, True, True ), 'a DUnitX runner' );

end;

procedure TTestParallelBuildCore.TestEurekaLogProfilePath;
begin

  Assert.AreEqual( 'C:\Users\Me\AppData\Roaming\Neos\Profiles\Suite.eof',
    EurekaLogProfilePath( '[Exception Log]'#13#10'EurekaLog Version=8000'#13#10'ExternalConfig=%%APPDATA%%\Neos\Profiles\Suite.eof'#13#10,
    'C:\P\App.eof', 'C:\Users\Me\AppData\Roaming\' ), False );
  Assert.AreEqual( 'C:\Users\Me\AppData\Roaming\X.eof',
    EurekaLogProfilePath( 'ExternalConfig = %APPDATA%\X.eof', 'C:\P\App.eof', 'C:\Users\Me\AppData\Roaming' ), False );
  // A relative ExternalConfig is relative to the stub.
  Assert.AreEqual( 'C:\P\Shared\Team.eof', EurekaLogProfilePath( 'ExternalConfig=Shared\Team.eof', 'C:\P\App.eof', 'C:\A' ), False );
  // A full profile is its own.
  Assert.AreEqual( 'C:\P\App.eof', EurekaLogProfilePath( '[Exception Log]'#13#10'Activate=1'#13#10, 'C:\P\App.eof', 'C:\A' ), False );

end;

procedure TTestParallelBuildCore.TestProjectOutputFile;
begin

  Assert.AreEqual( 'C:\Src\App\rel64\App.exe',
    ProjectOutputFile( 'C:\Src\App\App.dproj', SAMPLE_DPROJ, 'Release', 'Win64', pkApplication ), False );
  Assert.AreEqual( 'C:\Src\bin\App.exe',
    ProjectOutputFile( 'C:\Src\App\App.dproj', SAMPLE_DPROJ, 'Release', 'Win32', pkApplication ), False );
  Assert.AreEqual( 'C:\Src\App\dbg\Helper.dll',
    ProjectOutputFile( 'C:\Src\App\Helper.dproj', SAMPLE_DPROJ, 'Debug', 'Win64', pkLibrary ), False );
  Assert.AreEqual( 'C:\Src\App\App.exe',
    ProjectOutputFile( 'C:\Src\App\App.dproj', DprojOf( 'Application', [ ] ), 'Release', 'Win64', pkApplication ), False );
  Assert.AreEqual( 'E:\Deploy\App.exe', ProjectOutputFile( 'C:\Src\App\App.dproj',
    '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_ExeOutput>E:\Deploy\</DCC_ExeOutput></PropertyGroup>', 'Release', 'Win64',
    pkApplication ), False );

end;

procedure TTestParallelBuildCore.TestProjectOutputFileExpandsEnvironmentMacros;
begin

  var sDproj := '<PropertyGroup Condition="''$(Base)''!=''''"><DCC_ExeOutput>$(BDSCOMMONDIR)\Bpl\$(Platform)</DCC_ExeOutput>' +
    '</PropertyGroup>';
  Assert.AreEqual( 'C:\Users\Public\Documents\Embarcadero\Studio\37.0\Bpl\Win64\App.exe',
    ProjectOutputFile( 'C:\Src\App\App.dproj', sDproj, 'Release', 'Win64', pkApplication,
    [ 'BDS=C:\Studio', 'BDSCOMMONDIR=C:\Users\Public\Documents\Embarcadero\Studio\37.0' ] ), False );
  Assert.AreEqual( '$(NOT_DEFINED)\Out', ExpandEnvironmentMacros( '$(NOT_DEFINED)\Out', [ 'BDS=C:\Studio' ] ),
    'an undefined macro is left as written' );
  Assert.AreEqual( 'C:\x$(B)\Y\D:\Bds\Z', ExpandEnvironmentMacros( '$(A)\$(B)\$(bds)\$(E)Z',
    [ 'BDSCOMMONDIR=Q:\Wrong', 'A=C:\x$(B)', 'B=Y', 'BDS=D:\Bds', 'E=' ] ),
    'one pass ( A''s value is not re-expanded ), names match case-insensitively and whole, an empty value expands to nothing' );

end;

procedure TTestParallelBuildCore.TestDefaultEcc32Path;
begin

  Assert.AreEqual( 'C:\Program Files (x86)\Neos Eureka S.r.l\EurekaLog 7\Packages\Studio37\ecc32.exe',
    DefaultEcc32Path( 'C:\Program Files (x86)', 'Studio37' ), False );
  Assert.AreEqual( 'D:\PF\Neos Eureka S.r.l\EurekaLog 7\Packages\Studio29\ecc32.exe', DefaultEcc32Path( 'D:\PF\', 'Studio29' ), False );

end;

procedure TTestParallelBuildCore.TestIsProjectPackageName;
begin
  var aAuto         := DprojLibSuffixes( '<PropertyGroup><DllSuffix>$(Auto)</DllSuffix></PropertyGroup>' +
    '<PropertyGroup><DllSuffix>$(Auto)</DllSuffix></PropertyGroup>' );
  Assert.AreEqual( 1, Length( aAuto ), 'a suffix declared twice is listed once' );
  Assert.IsTrue( IsProjectPackageName( 'Foo', 'Foo', nil ), 'the same name' );
  Assert.IsTrue( IsProjectPackageName( 'foo370', 'Foo', aAuto ), '$(Auto): a numeric suffix, case ignored' );
  Assert.IsFalse( IsProjectPackageName( 'FooBar370', 'Foo', aAuto ), 'another package that only starts with the name' );
  Assert.IsFalse( IsProjectPackageName( 'foo370', 'Foo', nil ), 'a suffix the project does not declare' );
  Assert.IsTrue( IsProjectPackageName( 'gdbdesign240rsdelphiwin6413', 'gdbdesign',
    DprojLibSuffixes( '<DllSuffix>240rsdelphiwin6413</DllSuffix>' ) ), 'a declared non-numeric suffix' );
  Assert.IsTrue( IsProjectPackageName( 'Spring.Core.Delphi13', 'Spring.Core',
    DprojLibSuffixes( '<DllSuffix>.Delphi13</DllSuffix>' ) ), 'a declared suffix starting with a dot' );
  Assert.IsFalse( IsProjectPackageName( 'Spring.Core.Base.Delphi13', 'Spring.Core',
    DprojLibSuffixes( '<DllSuffix>.Delphi13</DllSuffix>' ) ), 'a longer package name with the same suffix' );
  // The IDE's package services give the file name, extension included ( seen live 2026-12-25, all 480 names )
  Assert.IsTrue( IsProjectPackageName( 'foo.bpl', 'Foo', nil ), 'the name as the IDE gives it' );
  Assert.IsTrue( IsProjectPackageName( 'foo370.BPL', 'Foo', aAuto ), '$(Auto) before the extension, case ignored' );
  Assert.IsTrue( IsProjectPackageName( 'spring.core.delphi13.bpl', 'Spring.Core',
    DprojLibSuffixes( '<DllSuffix>.Delphi13</DllSuffix>' ) ), 'only .bpl is taken off, not a suffix with a dot' );
  Assert.IsTrue( IsProjectPackageName( 'spring.core.bpl', 'Spring.Core', nil ), 'a dot in the project name' );
  Assert.IsFalse( IsProjectPackageName( 'foobar370.bpl', 'Foo', aAuto ), 'another package, with the extension' );
  Assert.IsFalse( IsProjectPackageName( 'foo370.bpl', 'Foo', nil ), 'an undeclared suffix, with the extension' );
  Assert.IsFalse( IsProjectPackageName( 'Fo', 'Foo', aAuto ), 'a shorter name' );
  Assert.IsFalse( IsProjectPackageName( 'Foo', '', aAuto ), 'no project name' );
end;

procedure TTestParallelBuildCore.TestDeclaredLibSuffixes;
begin
  Assert.AreEqual( '370', string.Join( '|', DeclaredLibSuffixes( '<Project/>', 'package Foo;'#13#10'{$LIBSUFFIX ''370''}' ) ),
    'only in the source' );
  Assert.AreEqual( '$(Auto)', string.Join( '|', DeclaredLibSuffixes( '<Project/>', 'package Foo; {$LibSuffix auto}' ) ), 'AUTO' );
  Assert.AreEqual( '_a|_b', string.Join( '|', DeclaredLibSuffixes( '<DllSuffix>_a</DllSuffix>', '{$LIBSUFFIX ''_b''}' ) ), 'both places' );
  Assert.AreEqual( 0, Length( DeclaredLibSuffixes( '<Project/>', 'package Foo; {$LIBPREFIX ''x''}' ) ), 'a prefix is not a suffix' );
  Assert.IsTrue( IsProjectPackageName( 'foo370.bpl', 'Foo', DeclaredLibSuffixes( '', '{$LIBSUFFIX AUTO}' ) ), 'recognised when loaded' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestParallelBuildCore );

end.
