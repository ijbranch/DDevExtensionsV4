{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit BuildStatisticsCore;

/// <summary>
/// The data behind the Build Statistics dialog: what one build compiled, how long each unit took and what the style
/// check found.  Free of the IDE, so it can be unit-tested; <c>CompileProgress</c> feeds it.
/// </summary>
/// <remarks>
/// A build covers every project of a group build.  The compiler opens a unit's source, opens the units it uses while
/// that source is still open, and closes each source once the unit is compiled.  So the unit opened last is the one
/// being compiled: a unit's time runs while it is the last one open, and stands still while a unit it uses is compiled.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.Generics.Collections, UnitMetrics;

type
  /// <summary>
  /// Local copy of CodeStyleChecker.TStyleViolation, declared here so this unit needs nothing of the IDE.  Describes
  /// one detected coding-style violation in a Delphi source file.
  /// </summary>
  TStyleViolation = record
    /// <summary>Absolute file name where the violation was detected.</summary>
    FileName: string;
    /// <summary>Unit name ( file name without extension ) where the violation was detected.</summary>
    UnitName: string;
    /// <summary>1-based line number of the violation.</summary>
    Line: Integer;
    /// <summary>1-based column number of the violation.</summary>
    Column: Integer;
    /// <summary>Identifier of the rule that was violated.</summary>
    Rule: string;
    /// <summary>What the rule expected to see.</summary>
    Expected: string;
    /// <summary>What was actually found in the source.</summary>
    Actual: string;
    /// <summary>Severity label ( e.g. "Warning", "Error" ).</summary>
    Severity: string;
    /// <summary>Category of the violation: "NamingConvention" or "AntiPattern".</summary>
    Category: string;
  end;

  /// <summary>One unit a build compiled.</summary>
  TBuildUnitInfo = record
    /// <summary>Unit name ( file name without extension ).</summary>
    UnitName: string;
    /// <summary>Full path of the source; a path relative to the project was resolved against that project's folder.</summary>
    FileName: string;
    /// <summary>Time spent on the unit itself, without the units compiled while it was open.  Meaningless unless
    /// <c>TBuildStatistics.UnitTimesKnown</c>.</summary>
    DurationMs: Int64;
  end;

  /// <summary>
  /// Thread-safe record of the last build.  The compiler reports its files on its own thread when the IDE compiles in
  /// the background, while the dialog reads on the main thread.
  /// </summary>
  TBuildStatistics = class( TObject )
  private type
    /// <summary>A unit and its time so far.</summary>
    TUnitEntry = record
      /// <summary>Full path of the source.</summary>
      FileName: string;
      /// <summary>Time charged to it, in microseconds.</summary>
      Microseconds: Int64;
    end;
  private
    /// <summary>Guards everything below.</summary>
    FLock: TCriticalSection;
    /// <summary>The units of the build, in the order the compiler first opened them.</summary>
    FUnits: TList<TUnitEntry>;
    /// <summary>The units of the current project by upper-case path, as indexes into <see cref="FUnits"/>.</summary>
    FProjectUnits: TDictionary<string, Integer>;
    /// <summary>The sources the compiler holds open, as indexes into <see cref="FUnits"/>; the last one is compiling.</summary>
    FOpenUnits: TList<Integer>;
    /// <summary>When the time of the unit compiling was last charged, in microseconds.</summary>
    FChargedUntil: Int64;
    /// <summary>When the current project started, in microseconds.</summary>
    FProjectStart: Int64;
    /// <summary>Time of the projects compiled so far, in microseconds.</summary>
    FTotal: Int64;
    /// <summary>Folder of the project being compiled; empty when none is.</summary>
    FProjectDir: string;
    /// <summary>True between BeginBuild and EndBuild.</summary>
    FBuilding: Boolean;
    /// <summary>True once the interceptor reported a close: without closes no unit time can be told.</summary>
    FClosesSeen: Boolean;
    /// <summary>Names of the projects' own files ( upper-case, no path ).</summary>
    FProjectFiles: TStringList;
    /// <summary>What the style check found, of every project of the build.</summary>
    FStyleViolations: TArray<TStyleViolation>;
    /// <summary>Projects the style check broke off on, and why.</summary>
    FStyleFaults: TArray<string>;
    /// <summary>Backing field for Metrics; not guarded by <see cref="FLock"/>.</summary>
    FMetrics: TUnitMetricsCache;
    /// <summary>Charges the time since the last call to the unit compiling.  Call it holding <see cref="FLock"/>.</summary>
    procedure ChargeCompilingUnit;
    /// <summary>Ends the current project, if any.  Call it holding <see cref="FLock"/>.</summary>
    procedure DoEndProject;
    /// <summary>The full path of a name the compiler reported.  Call it holding <see cref="FLock"/>.</summary>
    /// <param name="AFileName">The name, absolute or relative to the project's folder.</param>
    /// <returns>The full path.</returns>
    function ResolveName( const AFileName: string ): string;
    /// <summary>Takes a source off the open ones.  Call it holding <see cref="FLock"/>.</summary>
    /// <param name="AFileName">Full path of the source.</param>
    /// <returns>Its index in <see cref="FUnits"/>, or -1 when it is not open.</returns>
    function TakeOpenUnit( const AFileName: string ): Integer;
    /// <summary>Reads FTotal under the lock.</summary>
    /// <returns>The time in milliseconds.</returns>
    function GetTotalBuildTime: Int64;
    /// <summary>Reads the number of units under the lock.</summary>
    /// <returns>The number of units.</returns>
    function GetUnitCount: Integer;
    /// <summary>Reads FClosesSeen under the lock.</summary>
    /// <returns>True when the unit times are known.</returns>
    function GetUnitTimesKnown: Boolean;
  protected
    /// <summary>The clock the times are taken from; a test replaces it.</summary>
    /// <returns>Microseconds since an arbitrary moment.</returns>
    function Microseconds: Int64; virtual;
  public
    /// <summary>Creates an empty record.</summary>
    constructor Create;
    /// <summary>Frees the record.</summary>
    destructor Destroy; override;
    /// <summary>Starts a build, of one project or of a group: forgets the one before.</summary>
    procedure BeginBuild;
    /// <summary>Ends the build.</summary>
    /// <returns>True when one was running.</returns>
    function EndBuild: Boolean;
    /// <summary>
    /// Starts a project of the build.  Ignored when no build was started ( a clean, or statistics switched on while a
    /// build was running ).
    /// </summary>
    /// <param name="AProjectFileName">Full path of the project.</param>
    procedure BeginProject( const AProjectFileName: string );
    /// <summary>Ends the project: files the compiler opens from here on ( Code Insight ) are no part of the build.</summary>
    procedure EndProject;
    /// <summary>The compiler opens a source file.  Ignored while no project of the build is compiling.</summary>
    /// <param name="AFileName">The name the compiler uses.</param>
    procedure FileOpened( const AFileName: string );
    /// <summary>The compiler closed a source file: its unit is compiled.</summary>
    /// <param name="AFileName">The name the compiler uses.</param>
    procedure FileClosed( const AFileName: string );
    /// <summary>The file just reported as opened does not exist: it is not a unit of the build.</summary>
    /// <param name="AFileName">The name the compiler uses.</param>
    procedure FileNotFound( const AFileName: string );
    /// <summary>Adds a file to the projects' own files; outside a build, as a Clean calls it, it does nothing.</summary>
    /// <param name="AFileName">File that belongs to a project of the build; only its name is kept.</param>
    procedure AddProjectFile( const AFileName: string );
    /// <summary>Whether a file belongs to a project of the build.</summary>
    /// <param name="AFileName">File to test; only its name counts.</param>
    /// <returns>True for a project's file, and for every file when no project file was added.</returns>
    function IsProjectFile( const AFileName: string ): Boolean;
    /// <summary>The units of the build.</summary>
    /// <returns>A copy, in the order the compiler first opened them.</returns>
    function GetUnits: TArray<TBuildUnitInfo>;
    /// <summary>Adds what the style check found in one project.</summary>
    /// <param name="AViolations">The violations.</param>
    procedure AddStyleViolations( const AViolations: TArray<TStyleViolation> );
    /// <summary>Records that the style check broke off or left a unit out, so its tab does not read as "no issues".</summary>
    /// <param name="AText">Which project or unit, and why.</param>
    procedure AddStyleFault( const AText: string );
    /// <summary>What the style check found in the build.</summary>
    /// <returns>A copy.</returns>
    function GetStyleViolations: TArray<TStyleViolation>;
    /// <summary>The projects the style check broke off on and the units it could not read.</summary>
    /// <returns>A copy, one text for each.</returns>
    function GetStyleFaults: TArray<string>;
    /// <summary>Compile time of the build's projects in milliseconds, the parts that belong to no unit included.</summary>
    property TotalBuildTime: Int64 read GetTotalBuildTime;
    /// <summary>Number of units recorded.</summary>
    property UnitCount: Integer read GetUnitCount;
    /// <summary>False when the interceptor reported no close ( a CompileInterceptorW.dll from before closes were
    /// reported ): the units are right then, their times are not.</summary>
    property UnitTimesKnown: Boolean read GetUnitTimesKnown;
    /// <summary>The code figures of the units shown so far.  Kept here from build to build, because the dialog is freed
    /// each time it closes.  Main thread only.</summary>
    property Metrics: TUnitMetricsCache read FMetrics;
  end;

implementation

uses
  System.Diagnostics;

constructor TBuildStatistics.Create;
begin
  inherited Create;
  FLock             := TCriticalSection.Create;
  FMetrics          := TUnitMetricsCache.Create;
  FUnits            := TList<TUnitEntry>.Create;
  FProjectUnits     := TDictionary<string, Integer>.Create;
  FOpenUnits        := TList<Integer>.Create;
  FProjectFiles     := TStringList.Create;
  FProjectFiles.CaseSensitive := False;
  FProjectFiles.Sorted := True;
  FProjectFiles.Duplicates := dupIgnore;
end;

destructor TBuildStatistics.Destroy;
begin
  FProjectFiles.Free;
  FOpenUnits.Free;
  FProjectUnits.Free;
  FUnits.Free;
  FMetrics.Free;
  FLock.Free;
  inherited Destroy;
end;

function TBuildStatistics.Microseconds: Int64;
begin
  Result            := Round( TStopwatch.GetTimeStamp / TStopwatch.Frequency * 1000000 );
end;

procedure TBuildStatistics.ChargeCompilingUnit;
begin
  var Moment        := Microseconds;
  if FOpenUnits.Count > 0 then
  begin
    var Index       := FOpenUnits.Last;
    var Entry       := FUnits[ Index ];
    Inc( Entry.Microseconds, Moment - FChargedUntil );
    FUnits[ Index ] := Entry;
  end;
  FChargedUntil     := Moment;
end;

procedure TBuildStatistics.DoEndProject;
begin
  if FProjectDir = '' then
    Exit;
  // A compile that stopped at an error may leave sources open: they were being compiled until now
  ChargeCompilingUnit;
  FOpenUnits.Clear;
  FProjectUnits.Clear;
  Inc( FTotal, FChargedUntil - FProjectStart );
  FProjectDir       := '';
end;

function TBuildStatistics.ResolveName( const AFileName: string ): string;
begin
  // Not TPath, which raises for an invalid character: the interceptor then drops its client for good
  Result            := AFileName;
  if IsRelativePath( Result ) then
    Result          := FProjectDir + Result;
  Result            := ExpandFileName( Result );
end;

function TBuildStatistics.TakeOpenUnit( const AFileName: string ): Integer;
begin
  // Normally the last one; by name all the same, so one the compiler closes out of order is not left running
  for var I := FOpenUnits.Count - 1 downto 0 do
    if SameText( FUnits[ FOpenUnits[ I ] ].FileName, AFileName ) then
    begin
      Result        := FOpenUnits[ I ];
      FOpenUnits.Delete( I );
      Exit;
    end;
  Result            := -1;
end;

procedure TBuildStatistics.BeginBuild;
begin
  FLock.Enter;
  try
    FUnits.Clear;
    FProjectUnits.Clear;
    FOpenUnits.Clear;
    FProjectFiles.Clear;
    FStyleViolations := nil;
    FStyleFaults    := nil;
    FTotal          := 0;
    FProjectDir     := '';
    FClosesSeen     := False;
    FBuilding       := True;
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.EndBuild: Boolean;
begin
  FLock.Enter;
  try
    DoEndProject;
    Result          := FBuilding;
    FBuilding       := False;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.BeginProject( const AProjectFileName: string );
begin
  FLock.Enter;
  try
    DoEndProject;
    if not FBuilding then
      Exit;
    FProjectDir     := ExtractFilePath( AProjectFileName );
    FProjectStart   := Microseconds;
    FChargedUntil   := FProjectStart;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.EndProject;
begin
  FLock.Enter;
  try
    DoEndProject;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.FileOpened( const AFileName: string );
begin
  FLock.Enter;
  try
    if FProjectDir = '' then
      Exit;
    ChargeCompilingUnit;
    var Entry       := Default( TUnitEntry );
    Entry.FileName  := ResolveName( AFileName );
    var Index: Integer;
    if not FProjectUnits.TryGetValue( AnsiUpperCase( Entry.FileName ), Index ) then
    begin
      Index         := FUnits.Add( Entry );
      FProjectUnits.Add( AnsiUpperCase( Entry.FileName ), Index );
    end;
    FOpenUnits.Add( Index );
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.FileClosed( const AFileName: string );
begin
  FLock.Enter;
  try
    if FProjectDir = '' then
      Exit;
    ChargeCompilingUnit;
    if TakeOpenUnit( ResolveName( AFileName ) ) >= 0 then
      FClosesSeen   := True;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.FileNotFound( const AFileName: string );
begin
  FLock.Enter;
  try
    if FProjectDir = '' then
      Exit;
    ChargeCompilingUnit;
    var FullName    := ResolveName( AFileName );
    var Index       := TakeOpenUnit( FullName );
    // Only the entry its own open added, the last one, is taken back: one that was compiled before stays
    if ( Index >= 0 ) and ( Index = FUnits.Count - 1 ) and not FOpenUnits.Contains( Index ) then
    begin
      FUnits.Delete( Index );
      FProjectUnits.Remove( AnsiUpperCase( FullName ) );
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.AddProjectFile( const AFileName: string );
begin
  FLock.Enter;
  try
    if FBuilding then
      FProjectFiles.Add( AnsiUpperCase( ExtractFileName( AFileName ) ) );
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.IsProjectFile( const AFileName: string ): Boolean;
begin
  FLock.Enter;
  try
    Result          := ( FProjectFiles.Count = 0 ) or
      ( FProjectFiles.IndexOf( AnsiUpperCase( ExtractFileName( AFileName ) ) ) >= 0 );
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.GetUnits: TArray<TBuildUnitInfo>;
begin
  FLock.Enter;
  try
    SetLength( Result, FUnits.Count );
    for var I := 0 to FUnits.Count - 1 do
    begin
      Result[ I ].FileName := FUnits[ I ].FileName;
      Result[ I ].UnitName := ChangeFileExt( ExtractFileName( FUnits[ I ].FileName ), '' );
      Result[ I ].DurationMs := Round( FUnits[ I ].Microseconds / 1000 );
    end;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.AddStyleViolations( const AViolations: TArray<TStyleViolation> );
begin
  FLock.Enter;
  try
    FStyleViolations := FStyleViolations + AViolations;
  finally
    FLock.Leave;
  end;
end;

procedure TBuildStatistics.AddStyleFault( const AText: string );
begin
  FLock.Enter;
  try
    FStyleFaults    := FStyleFaults + [ AText ];
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.GetStyleViolations: TArray<TStyleViolation>;
begin
  FLock.Enter;
  try
    Result          := Copy( FStyleViolations );
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.GetStyleFaults: TArray<string>;
begin
  FLock.Enter;
  try
    Result          := Copy( FStyleFaults );
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.GetTotalBuildTime: Int64;
begin
  FLock.Enter;
  try
    Result          := Round( FTotal / 1000 );
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.GetUnitCount: Integer;
begin
  FLock.Enter;
  try
    Result          := FUnits.Count;
  finally
    FLock.Leave;
  end;
end;

function TBuildStatistics.GetUnitTimesKnown: Boolean;
begin
  FLock.Enter;
  try
    Result          := FClosesSeen;
  finally
    FLock.Leave;
  end;
end;

end.
