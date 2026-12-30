{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>BuildStatisticsCore</c>: which files count as part of a build, which unit the time is charged
/// to, and what a group build keeps.  The clock is the test's own, so every time is exact.
/// </summary>
unit TestBuildStatisticsCoreDUnitX;

interface

uses
  DUnitX.TestFramework, BuildStatisticsCore;

type
  /// <summary>Statistics on a clock the test moves.</summary>
  TClockedStatistics = class( TBuildStatistics )
  public
    /// <summary>The clock, in milliseconds.</summary>
    NowMs: Int64;
  protected
    /// <summary>Returns the test's clock.</summary>
    /// <returns><see cref="NowMs"/> in microseconds.</returns>
    function Microseconds: Int64; override;
  end;

  /// <summary>Fixture for the build statistics.</summary>
  [ TestFixture ]
  TTestBuildStatisticsCore = class
  private
    /// <summary>The statistics under test.</summary>
    FStats: TClockedStatistics;
    /// <summary>Reports a file open after some compile time.</summary>
    /// <param name="AAfterMs">Time that passes first.</param>
    /// <param name="AFileName">The file.</param>
    procedure Opened( AAfterMs: Integer; const AFileName: string );
    /// <summary>Reports a file close after some compile time.</summary>
    /// <param name="AAfterMs">Time that passes first.</param>
    /// <param name="AFileName">The file.</param>
    procedure Closed( AAfterMs: Integer; const AFileName: string );
    /// <summary>The recorded units as text.</summary>
    /// <returns>"Name=ms" for each unit, separated by spaces.</returns>
    function Units: string;
    /// <summary>Makes a violation that only its rule tells apart.</summary>
    /// <param name="ARule">The rule.</param>
    /// <returns>The violation.</returns>
    function Violation( const ARule: string ): TStyleViolation;
  public
    /// <summary>Creates the statistics.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the statistics.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>
    /// Proves each unit is charged only with its own time when the compiler nests ( UA uses UB, UB uses UD ), in the
    /// order measured on dcc32.  The old code ended a unit when the next one was opened, so UA's own second part was
    /// charged to the unit opened last.
    /// </summary>
    [ Test ]
    procedure TestNestedUnitsAreChargedTheirOwnTime;
    /// <summary>Proves the time with no source open ( the project file, linking ) counts for the build but for no unit.</summary>
    [ Test ]
    procedure TestLinkingBelongsToNoUnit;
    /// <summary>Proves a source closed while a later one is open stops running, and the later one goes on.</summary>
    [ Test ]
    procedure TestCloseOutOfOrder;
    /// <summary>Proves a name the compiler tried and did not find is no unit, and takes no time from the one compiling.</summary>
    [ Test ]
    procedure TestFileNotFoundIsNoUnit;
    /// <summary>Proves sources left open by a compile that stopped at an error end with the project.</summary>
    [ Test ]
    procedure TestOpenSourcesEndWithTheProject;
    /// <summary>
    /// Proves files opened outside a build's projects are not recorded: before the build, between two projects, and
    /// after it, which is where Code Insight compiles.
    /// </summary>
    [ Test ]
    procedure TestFilesOutsideABuildAreIgnored;
    /// <summary>Proves a group build keeps the units and the time of all its projects.</summary>
    [ Test ]
    procedure TestGroupBuildKeepsAllProjects;
    /// <summary>Proves a second build starts from nothing, so background builds do not add up.</summary>
    [ Test ]
    procedure TestNextBuildStartsEmpty;
    /// <summary>Proves the style findings and faults of every project of a group are kept, and go with the next build.</summary>
    [ Test ]
    procedure TestStyleResultsOfAllProjectsAreKept;
    /// <summary>
    /// Proves a relative name is resolved against the project compiling it: two projects of a group can each name a
    /// <c>Common.pas</c>, and each row must point at its own.
    /// </summary>
    [ Test ]
    procedure TestRelativeNamesUseTheirOwnProject;
    /// <summary>
    /// Proves a name that cannot be a file's ( an invalid character, longer than MAX_PATH, empty ) raises nothing and
    /// the units around it keep their times: the interceptor drops a client that raises, so one such name once
    /// switched the statistics off until the IDE was restarted.
    /// </summary>
    /// <param name="AFileName">The name; "long" stands for one of 300 characters, "empty" for none.</param>
    [ Test ]
    [ NamedTestCase( 'invalid character', 'U<A>|.pas' ) ]
    [ NamedTestCase( 'quote', '"UA.pas' ) ]
    [ NamedTestCase( 'too long', 'long' ) ]
    [ NamedTestCase( 'empty', 'empty' ) ]
    procedure TestNameThatCannotBeAFileRaisesNothing( const AFileName: string );
    /// <summary>Proves the times are called unknown when no close was reported ( an older interceptor DLL ).</summary>
    [ Test ]
    procedure TestTimesUnknownWithoutCloses;
    /// <summary>Proves EndBuild says whether a build was running, so a clean opens no dialog.</summary>
    [ Test ]
    procedure TestEndBuildReportsARunningBuildOnce;
    /// <summary>Proves the project-file filter goes by name in any case, and lets everything pass while it is empty.</summary>
    [ Test ]
    procedure TestIsProjectFile;
    /// <summary>Proves a project named outside a build, as a Clean names one, does not join the last build's filter: its
    /// files were shown among that build's own.</summary>
    [ Test ]
    procedure TestProjectFileOutsideABuildIsIgnored;
  end;

implementation

uses
  System.SysUtils;

{ TClockedStatistics }

function TClockedStatistics.Microseconds: Int64;
begin
  Result            := NowMs * 1000;
end;

{ TTestBuildStatisticsCore }

procedure TTestBuildStatisticsCore.Setup;
begin
  FStats            := TClockedStatistics.Create;
end;

procedure TTestBuildStatisticsCore.TearDown;
begin
  FreeAndNil( FStats );
end;

procedure TTestBuildStatisticsCore.Opened( AAfterMs: Integer; const AFileName: string );
begin
  Inc( FStats.NowMs, AAfterMs );
  FStats.FileOpened( AFileName );
end;

procedure TTestBuildStatisticsCore.Closed( AAfterMs: Integer; const AFileName: string );
begin
  Inc( FStats.NowMs, AAfterMs );
  FStats.FileClosed( AFileName );
end;

function TTestBuildStatisticsCore.Units: string;
begin
  Result            := '';
  for var Info in FStats.GetUnits do
    Result          := Result + Format( ' %s=%d', [ Info.UnitName, Info.DurationMs ] );
  Result            := Trim( Result );
end;

function TTestBuildStatisticsCore.Violation( const ARule: string ): TStyleViolation;
begin
  Result            := Default( TStyleViolation );
  Result.Rule       := ARule;
end;

procedure TTestBuildStatisticsCore.TestNestedUnitsAreChargedTheirOwnTime;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 5, 'C:\P\UA.pas' );
  Opened( 10, 'C:\P\UB.pas' );
  Opened( 20, 'C:\P\UD.pas' );
  Closed( 40, 'C:\P\UD.pas' );
  Closed( 80, 'C:\P\UB.pas' );
  Opened( 0, 'C:\P\UC.pas' );
  Closed( 160, 'C:\P\UC.pas' );
  Closed( 320, 'C:\P\UA.pas' );
  FStats.EndProject;
  FStats.EndBuild;

  Assert.AreEqual( 'UA=330 UB=100 UD=40 UC=160', Units );
  Assert.AreEqual<Int64>( 635, FStats.TotalBuildTime );
  Assert.IsTrue( FStats.UnitTimesKnown );
end;

procedure TTestBuildStatisticsCore.TestLinkingBelongsToNoUnit;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 5, 'C:\P\UA.pas' );
  Closed( 10, 'C:\P\UA.pas' );
  Inc( FStats.NowMs, 500 );
  FStats.EndProject;
  Inc( FStats.NowMs, 1000 );
  FStats.EndBuild;

  Assert.AreEqual( 'UA=10', Units );
  Assert.AreEqual<Int64>( 515, FStats.TotalBuildTime );
end;

procedure TTestBuildStatisticsCore.TestCloseOutOfOrder;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UA.pas' );
  Opened( 1, 'C:\P\UB.pas' );
  Closed( 2, 'C:\P\UA.pas' );
  Closed( 4, 'C:\P\UB.pas' );
  Inc( FStats.NowMs, 100 );
  FStats.EndProject;

  Assert.AreEqual( 'UA=1 UB=6', Units );
end;

procedure TTestBuildStatisticsCore.TestFileNotFoundIsNoUnit;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UA.pas' );
  Opened( 10, 'C:\P\UB.pas' );
  FStats.FileNotFound( 'C:\P\UB.pas' );
  Opened( 0, 'C:\Lib\UB.pas' );
  Closed( 20, 'C:\Lib\UB.pas' );
  Closed( 40, 'C:\P\UA.pas' );
  FStats.EndProject;

  Assert.AreEqual( 'UA=50 UB=20', Units );
  Assert.AreEqual( 'C:\Lib\UB.pas', FStats.GetUnits[ 1 ].FileName );
end;

procedure TTestBuildStatisticsCore.TestOpenSourcesEndWithTheProject;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UX.pas' );
  Closed( 1, 'C:\P\UX.pas' );
  Opened( 0, 'C:\P\UA.pas' );
  Opened( 10, 'C:\P\UB.pas' );
  Inc( FStats.NowMs, 20 );
  FStats.EndProject;
  Inc( FStats.NowMs, 1000 );
  FStats.BeginProject( 'C:\Q\Q.dproj' );
  Inc( FStats.NowMs, 1000 );
  FStats.EndProject;

  Assert.AreEqual( 'UX=1 UA=10 UB=20', Units );
end;

procedure TTestBuildStatisticsCore.TestFilesOutsideABuildAreIgnored;
begin
  Opened( 1, 'C:\P\Before.pas' );
  Closed( 1, 'C:\P\Before.pas' );
  FStats.BeginProject( 'C:\P\P.dproj' ); // no build was started
  Opened( 1, 'C:\P\NoBuild.pas' );
  Closed( 1, 'C:\P\NoBuild.pas' );
  FStats.EndProject;
  Assert.AreEqual( '', Units, 'before a build' );

  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UA.pas' );
  Closed( 1, 'C:\P\UA.pas' );
  FStats.EndProject;
  Opened( 1, 'C:\P\Between.pas' );
  Closed( 1, 'C:\P\Between.pas' );
  FStats.EndBuild;
  Opened( 1, 'C:\P\After.pas' );
  Closed( 1, 'C:\P\After.pas' );
  Assert.AreEqual( 'UA=1', Units, 'between projects and after the build' );
end;

procedure TTestBuildStatisticsCore.TestGroupBuildKeepsAllProjects;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UA.pas' );
  Closed( 10, 'C:\P\UA.pas' );
  FStats.EndProject;
  FStats.BeginProject( 'C:\Q\Q.dproj' );
  Opened( 0, 'C:\Q\UQ.pas' );
  Closed( 20, 'C:\Q\UQ.pas' );
  FStats.EndProject;
  FStats.EndBuild;

  Assert.AreEqual( 'UA=10 UQ=20', Units );
  Assert.AreEqual( 2, FStats.UnitCount );
  Assert.AreEqual<Int64>( 30, FStats.TotalBuildTime );
end;

procedure TTestBuildStatisticsCore.TestNextBuildStartsEmpty;
begin
  for var Run := 1 to 2 do
  begin
    FStats.BeginBuild;
    FStats.BeginProject( 'C:\P\P.dproj' );
    Opened( 0, 'C:\P\UA.pas' );
    Closed( 10, 'C:\P\UA.pas' );
    FStats.EndProject;
    FStats.EndBuild;
  end;

  Assert.AreEqual( 'UA=10', Units );
  Assert.AreEqual<Int64>( 10, FStats.TotalBuildTime );
end;

procedure TTestBuildStatisticsCore.TestStyleResultsOfAllProjectsAreKept;
begin
  FStats.BeginBuild;
  FStats.AddStyleViolations( [ Violation( 'P1' ), Violation( 'P2' ) ] );
  FStats.AddStyleFault( 'X: broken' );
  FStats.AddStyleViolations( [ Violation( 'Q1' ) ] );
  FStats.EndBuild;

  var Found         := FStats.GetStyleViolations;
  Assert.AreEqual<Integer>( 3, Length( Found ) );
  Assert.AreEqual( 'P1 P2 Q1', Found[ 0 ].Rule + ' ' + Found[ 1 ].Rule + ' ' + Found[ 2 ].Rule );
  Assert.AreEqual( 'X: broken', string.Join( '|', FStats.GetStyleFaults ) );

  FStats.BeginBuild;
  Assert.AreEqual<Integer>( 0, Length( FStats.GetStyleViolations ) );
  Assert.AreEqual<Integer>( 0, Length( FStats.GetStyleFaults ) );
end;

procedure TTestBuildStatisticsCore.TestNameThatCannotBeAFileRaisesNothing( const AFileName: string );
begin
  var Odd           := AFileName;
  if Odd = 'long' then
    Odd             := 'C:\P\' + StringOfChar( 'x', 300 ) + '.pas'
  else if Odd = 'empty' then
    Odd             := '';
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UA.pas' );
  Opened( 10, Odd );
  FStats.FileNotFound( Odd );
  Opened( 0, Odd );
  Closed( 20, Odd );
  Closed( 40, 'C:\P\UA.pas' );
  FStats.EndProject;
  FStats.EndBuild;

  Assert.StartsWith( 'UA=50', Units );
  Assert.AreEqual<Int64>( 70, FStats.TotalBuildTime );
end;

procedure TTestBuildStatisticsCore.TestRelativeNamesUseTheirOwnProject;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'Common.pas' );
  Closed( 10, 'Common.pas' );
  FStats.EndProject;
  FStats.BeginProject( 'C:\Q\App\Q.dproj' );
  Opened( 0, '..\Common.pas' );
  Closed( 20, '..\Common.pas' );
  FStats.EndProject;

  Assert.AreEqual( 'C:\P\Common.pas', FStats.GetUnits[ 0 ].FileName );
  Assert.AreEqual( 'C:\Q\Common.pas', FStats.GetUnits[ 1 ].FileName );
end;

procedure TTestBuildStatisticsCore.TestTimesUnknownWithoutCloses;
begin
  FStats.BeginBuild;
  FStats.BeginProject( 'C:\P\P.dproj' );
  Opened( 0, 'C:\P\UA.pas' );
  Opened( 10, 'C:\P\UB.pas' );
  FStats.EndProject;

  Assert.AreEqual( 2, FStats.UnitCount );
  Assert.IsFalse( FStats.UnitTimesKnown );
end;

procedure TTestBuildStatisticsCore.TestEndBuildReportsARunningBuildOnce;
begin
  Assert.IsFalse( FStats.EndBuild, 'no build' );
  FStats.BeginBuild;
  Assert.IsTrue( FStats.EndBuild, 'the build' );
  Assert.IsFalse( FStats.EndBuild, 'already ended' );
end;

procedure TTestBuildStatisticsCore.TestIsProjectFile;
begin
  Assert.IsTrue( FStats.IsProjectFile( 'C:\X\Any.pas' ), 'empty filter' );
  FStats.BeginBuild;
  FStats.AddProjectFile( 'C:\P\Main.pas' );
  Assert.IsTrue( FStats.IsProjectFile( 'D:\Other\MAIN.PAS' ) );
  Assert.IsFalse( FStats.IsProjectFile( 'C:\P\Other.pas' ) );
end;

procedure TTestBuildStatisticsCore.TestProjectFileOutsideABuildIsIgnored;
begin
  FStats.BeginBuild;
  FStats.AddProjectFile( 'C:\A\Main.pas' );
  FStats.EndBuild;
  FStats.AddProjectFile( 'C:\B\Other.pas' );
  Assert.IsTrue( FStats.IsProjectFile( 'C:\A\Main.pas' ) );
  Assert.IsFalse( FStats.IsProjectFile( 'C:\B\Other.pas' ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestBuildStatisticsCore );

end.
