{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestVclAtomSweepDUnitX;

/// <summary>
/// Tests for <c>VclAtomSweepCore</c> ( which atoms of killed VCL programs may go ) and <c>VclAtomSweep</c> ( the real
/// table, and the sweep's thread ).  The rules run against a stand-in machine.  Only <c>RealTable_*</c> touches the real
/// table, and there only names this test adds itself: no test runs a sweep over the real table.
/// </summary>

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  DUnitX.TestFramework,
  VclAtomSweepCore;

type
  /// <summary>A stand-in process.</summary>
  TFakeProcess = class( TInterfacedObject, IInspectedProcess )
  private
    /// <summary>Its modules, the program first, then any DLL loaded from memory.</summary>
    FInUse: TArray<UInt64>;
  public
    /// <summary>Makes one.</summary>
    /// <param name="AInUse">The addresses in use, the program's first.</param>
    constructor Create( const AInUse: TArray<UInt64> );
    /// <summary>Where the program is.</summary>
    /// <returns>The first address.</returns>
    function ProgramBase: UInt64;
    /// <summary>Whether an address is not in use.</summary>
    /// <param name="AAddress">The address.</param>
    /// <returns>True when it is none of them.</returns>
    function IsFree( const AAddress: UInt64 ): Boolean;
  end;

  /// <summary>A stand-in machine.</summary>
  TFakeAtomSystem = class( TInterfacedObject, IAtomSystem )
  public
    /// <summary>The table, in the order of its atoms.</summary>
    Atoms: TList<TGlobalAtom>;
    /// <summary>The processes running.</summary>
    Processes: TList<Cardinal>;
    /// <summary>The threads running.</summary>
    Threads: TList<TThreadOwner>;
    /// <summary>The modules of each process that can be inspected.</summary>
    Modules: TDictionary<Cardinal, TArray<UInt64>>;
    /// <summary>Addresses in use that no module list shows, by process: DLLs loaded from memory.</summary>
    Unlisted: TDictionary<Cardinal, UInt64>;
    /// <summary>Run as the processes are listed: after the names, before the references are looked up.</summary>
    AfterNames: TProc;
    /// <summary>The names handed to <c>ReleaseAtom</c>, in order.</summary>
    Released: TList<string>;
    /// <summary>The order the lists were read in.</summary>
    Reads: string;
    /// <summary>Run before each reading of the table, with its number from 1.</summary>
    BeforeRead: TProc<Integer>;
    /// <summary>How often the table was read.</summary>
    ReadCount: Integer;
    /// <summary>Makes an empty machine.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Adds an entry.</summary>
    /// <param name="AName">Its name.</param>
    /// <param name="AUsageCount">Its references.</param>
    procedure AddAtom( const AName: string; const AUsageCount: Cardinal = 1 );
    /// <summary>Adds a running process.</summary>
    /// <param name="AProcessId">Its id.</param>
    /// <param name="AThreadIds">Its threads, the main thread first.</param>
    /// <param name="AModules">Its modules; none means it cannot be inspected.</param>
    procedure AddProcess( const AProcessId: Cardinal; const AThreadIds: TArray<Cardinal>; const AModules: TArray<UInt64> );
    /// <summary>The table.</summary>
    /// <returns>Its entries.</returns>
    function ListAtoms: TArray<TGlobalAtom>;
    /// <summary>Looks a name up.</summary>
    /// <param name="AName">The name.</param>
    /// <param name="AUsageCount">Its references.</param>
    /// <returns>Whether it is there.</returns>
    function TryUsageOf( const AName: string; out AUsageCount: Cardinal ): Boolean;
    /// <summary>The processes.</summary>
    /// <returns>Their ids.</returns>
    function ListProcesses: TArray<Cardinal>;
    /// <summary>The threads.</summary>
    /// <returns>The threads.</returns>
    function ListThreads: TArray<TThreadOwner>;
    /// <summary>Looks into a process.</summary>
    /// <param name="AProcessId">The process.</param>
    /// <param name="AProcess">The process.</param>
    /// <returns>False when it cannot be inspected.</returns>
    function TryInspect( const AProcessId: Cardinal; out AProcess: IInspectedProcess ): Boolean;
    /// <summary>Notes the name.</summary>
    /// <param name="AAtom">The entry.</param>
    /// <returns>Its references.</returns>
    function ReleaseAtom( const AAtom: TGlobalAtom ): Cardinal;
  end;

  /// <summary>The rules.  In every test process 1000 ( main thread 1004, worker 1008 ) runs a VCL program loaded at
  /// 00400000, and process 2000 ( threads 2004, 2008 ) is one without the VCL.</summary>
  [ TestFixture ]
  TTestVclAtomRules = class
  private
    /// <summary>The machine.</summary>
    FFake: TFakeAtomSystem;
    /// <summary>Keeps the machine alive.</summary>
    FSystem: IAtomSystem;
    /// <summary>The names found stale.</summary>
    /// <returns>The names, separated by spaces.</returns>
    function Stale: string;
  public
    /// <summary>Makes the two processes.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Lets go of the machine.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the three names the VCL writes are read, from 32-bit and 64-bit programs: the id is the last 8
    /// digits, the address the 8 to 12 before it.  And FireMonkey's name for a process, whose id comes first.</summary>
    [ Test ]
    procedure Parse_VclNames;
    /// <summary>Proves the parser's format is the VCL's own: the names this very process holds, written by its own
    /// <c>Vcl.Controls</c>, are in the table and are taken apart to this process, module and thread.</summary>
    [ Test ]
    procedure Parse_NamesOfThisProgram;
    /// <summary>Proves a name that only resembles a VCL atom is refused, so a foreign atom is never a candidate.</summary>
    /// <param name="AName">The name.</param>
    [ Test ]
    [ NamedTestCase( 'Empty', '' ) ]
    [ NamedTestCase( 'Prefix only', 'Delphi' ) ]
    [ NamedTestCase( 'Text after Delphi', 'DelphiXE' ) ]
    [ NamedTestCase( '7 digits', 'Delphi00003E8' ) ]
    [ NamedTestCase( '9 digits', 'Delphi0000003E8' ) ]
    [ NamedTestCase( 'Lower-case hex', 'Delphi000003e8' ) ]
    [ NamedTestCase( 'Lower-case prefix', 'delphi000003E8' ) ]
    [ NamedTestCase( 'Not hex', 'Delphi000003EX' ) ]
    [ NamedTestCase( 'Id 0', 'Delphi00000000' ) ]
    [ NamedTestCase( 'Id no multiple of 4', 'Delphi000003E9' ) ]
    [ NamedTestCase( 'Control 7-digit address', 'ControlOfs0400000000003EC' ) ]
    [ NamedTestCase( 'Control not hex', 'ControlOfsXX400000000003EC' ) ]
    [ NamedTestCase( 'Control address 0', 'ControlOfs00000000000003EC' ) ]
    [ NamedTestCase( 'Control unaligned address', 'ControlOfs00401000000003EC' ) ]
    [ NamedTestCase( 'Control padded address', 'ControlOfs0000000140000000000003EC' ) ]
    [ NamedTestCase( 'Control padded short address', 'ControlOfs000140000000000003EC' ) ]
    [ NamedTestCase( 'Control sign-extended address', 'ControlOfsFFFFFFFF80000000000003EC' ) ]
    [ NamedTestCase( 'Control thread no multiple of 4', 'ControlOfs00400000000003ED' ) ]
    [ NamedTestCase( 'FireMonkey without thread', 'FIREMONKEY000003E8' ) ]
    [ NamedTestCase( 'FireMonkey 7-digit process', 'FIREMONKEY00003E8_000003EC' ) ]
    [ NamedTestCase( 'FireMonkey 9-digit thread', 'FIREMONKEY000003E8_0000003EC' ) ]
    [ NamedTestCase( 'FireMonkey third part', 'FIREMONKEY000003E8_000003EC_' ) ]
    [ NamedTestCase( 'FireMonkey process no multiple of 4', 'FIREMONKEY000003E9_000003EC' ) ]
    [ NamedTestCase( 'FireMonkey thread no multiple of 4', 'FIREMONKEY000003E8_000003ED' ) ]
    [ NamedTestCase( 'Other atom', 'UIAE400000000003EC' ) ]
    procedure Parse_OtherNamesRefused( const AName: string );
    /// <summary>Proves a program killed long ago loses all three entries, and only it.</summary>
    [ Test ]
    procedure KilledProgram_AllThreeStale;
    /// <summary>Proves a living VCL program keeps its three entries.</summary>
    [ Test ]
    procedure LivingProgram_Kept;
    /// <summary>Proves a killed program's entry goes although a living one is loaded at the same address, as every program
    /// with a fixed base is: the living one's only copy of the VCL is accounted for by its main thread.</summary>
    [ Test ]
    procedure KilledProgram_SameAddressAsLiving_Stale;
    /// <summary>Proves an entry whose thread id now belongs to a process without a module at its address is stale.</summary>
    [ Test ]
    procedure ReusedThreadId_NoModuleThere_Stale;
    /// <summary>Proves the entry of a DLL that came on a worker thread is kept while that thread runs.</summary>
    [ Test ]
    procedure DllOnLivingWorker_Kept;
    /// <summary>Proves the entries of a DLL with its own VCL are kept after the thread that loaded it has ended, also when
    /// its id belongs to another process by then: the DLL is still there and its <c>FindControl</c> needs them.</summary>
    [ Test ]
    procedure DllOfEndedWorker_Kept;
    /// <summary>Proves the same for a host that is no Delphi program, which has a <c>Delphi</c> entry all the same.</summary>
    [ Test ]
    procedure DllOfEndedWorker_ForeignHost_Kept;
    /// <summary>Proves an entry is kept when its thread belongs to a process that cannot be inspected.</summary>
    [ Test ]
    procedure ThreadOfUninspectableProcess_Kept;
    /// <summary>Proves a living process that cannot be inspected protects every entry that may be its own: with two copies of
    /// the VCL, or an unknown number, one may have come on a thread that has ended.</summary>
    /// <param name="AVclCopies">The references of its <c>Delphi</c> entry.</param>
    [ Test ]
    [ NamedTestCase( 'Two', '2' ) ]
    [ NamedTestCase( 'Unknown', '0' ) ]
    procedure UninspectableProcess_HiddenCopy_AllKept( const AVclCopies: Cardinal );
    /// <summary>Proves a process that cannot be inspected protects everything when its one copy of the VCL is not on its
    /// main thread.</summary>
    [ Test ]
    procedure UninspectableProcess_CopyNotOnMainThread_AllKept;
    /// <summary>Proves a process that cannot be inspected does not keep the table full when its one copy of the VCL is
    /// accounted for; an elevated program that runs all day would otherwise switch the sweep off.</summary>
    [ Test ]
    procedure UninspectableProcess_OnlyCopyOnMainThread_OthersStale;
    /// <summary>Proves an entry that a dead program left under the main thread's id is not counted as the living process's
    /// copy: its DLL on an ended worker stays protected.</summary>
    [ Test ]
    procedure LeftoverUnderMainThreadId_DoesNotHideDll;
    /// <summary>Proves the same where the process cannot be inspected, so the leftover cannot be told from its own: two
    /// copies and two entries under the main thread settle nothing.</summary>
    [ Test ]
    procedure LeftoverUnderMainThreadId_Uninspectable_AllKept;
    /// <summary>Proves the entry of a FireMonkey DLL is kept after the thread that loaded it has ended, in a host without
    /// the VCL: FireMonkey writes the VCL's <c>ControlOfs</c> name, but <c>FIREMONKEY&lt;pid&gt;_&lt;tid&gt;</c> instead of
    /// <c>Delphi&lt;pid&gt;</c>.</summary>
    /// <param name="AInspected">Whether the host can be inspected.</param>
    [ Test ]
    [ NamedTestCase( 'Inspected', 'True' ) ]
    [ NamedTestCase( 'Not inspected', 'False' ) ]
    procedure FmxDllOfEndedWorker_Kept( const AInspected: Boolean );
    /// <summary>Proves a FireMonkey name in a format not known here still makes its process a possible owner, and is itself
    /// left alone.</summary>
    [ Test ]
    procedure FmxNameOfAnotherVersion_Kept;
    /// <summary>Proves a process's FireMonkey entry is seen when it is only in the second reading of the table: the table is
    /// read atom by atom, so a DLL starting meanwhile can show the second of its names and not the first.</summary>
    [ Test ]
    procedure FmxNameMissedByFirstReading_Kept;
    /// <summary>Proves a FireMonkey process does not protect a <c>WndProcPtr</c> entry, which only the VCL writes.</summary>
    [ Test ]
    procedure FmxProcess_DialogEntryStale;
    /// <summary>Proves a DLL's entry is kept in a host at 00400000 without the VCL, although a dead program at the same
    /// address left an entry under the host's main thread id: one copy and one entry are not proof that they belong
    /// together.  The host can be inspected; <c>AcceptedRisk_*</c> is the same where it cannot.</summary>
    [ Test ]
    procedure LeftoverAtProgramAddress_DoesNotHideDll;
    /// <summary>Names the one risk Ian accepted and proves it is exactly this: a process that cannot be
    /// inspected, whose only copy of the VCL is a DLL's, whose loading thread has ended, and whose main thread has the id of
    /// a dead program's leftover.  The DLL's living entry is then found stale.  When this test fails because nothing is
    /// stale, the risk is gone: turn it round.</summary>
    [ Test ]
    procedure AcceptedRisk_UninspectableHost_OnlyCopyInDllOfEndedWorker_LeftoverUnderMainThreadId;
    /// <summary>Proves the entry of a VCL DLL from an ended worker is kept in a FireMonkey program, whose own main-thread
    /// entry must not be taken for that copy of the VCL.</summary>
    /// <param name="AInspected">Whether the program can be inspected.</param>
    [ Test ]
    [ NamedTestCase( 'Inspected', 'True' ) ]
    [ NamedTestCase( 'Not inspected', 'False' ) ]
    procedure FmxProgram_VclDllOfEndedWorker_Kept( const AInspected: Boolean );
    /// <summary>Proves the entry of a FireMonkey DLL from an ended worker is kept in a VCL program, whose only copy of the
    /// VCL is accounted for but says nothing of FireMonkey.</summary>
    /// <param name="AInspected">Whether the program can be inspected.</param>
    [ Test ]
    [ NamedTestCase( 'Inspected', 'True' ) ]
    [ NamedTestCase( 'Not inspected', 'False' ) ]
    procedure VclProgram_FmxDllOfEndedWorker_Kept( const AInspected: Boolean );
    /// <summary>Proves a DLL loaded from memory, which no module list shows, keeps its entry, whether the thread that loaded
    /// it runs or not.</summary>
    /// <param name="AThreadId">The thread: the program's worker, or one that has ended.</param>
    [ Test ]
    [ NamedTestCase( 'Thread runs', '1008' ) ]
    [ NamedTestCase( 'Thread ended', '3004' ) ]
    procedure DllLoadedFromMemory_Kept( const AThreadId: Cardinal );
    /// <summary>Proves a program protects the entries at its own address when none is its main thread's: its main thread may
    /// have ended, and then any of them may be its own.</summary>
    [ Test ]
    procedure ProgramWithoutMainThreadEntry_SameAddress_Kept;
    /// <summary>Proves a process that cannot be inspected protects everything when its main thread is not known.</summary>
    [ Test ]
    procedure UninspectableProcess_UnknownMainThread_AllKept;
    /// <summary>Proves a process that cannot be inspected protects everything when its main thread's id has two entries and
    /// it one copy of the VCL: which of them is its own cannot be told.</summary>
    [ Test ]
    procedure UninspectableProcess_TwoMainThreadEntriesOneCopy_AllKept;
    /// <summary>Proves the same when its main thread's one entry has two references: one of them is a dead program's, or
    /// both are.</summary>
    [ Test ]
    procedure UninspectableProcess_MainThreadEntryTwice_AllKept;
    /// <summary>Proves a single reading does not match a name read early with a count read late: the copy on the main thread
    /// goes in between, and the one copy left is the DLL's.</summary>
    [ Test ]
    procedure UninspectableProcess_CopyGoesBetweenNamesAndCount_AllKept;
    /// <summary>Proves the name FireMonkey leaves for a process goes with the process, under the same rule as the VCL's: the
    /// process id alone decides.</summary>
    [ Test ]
    procedure FmxProcessName_StaleOnlyWhenProcessIsGone;
    /// <summary>Proves an entry whose references Windows does not tell is kept, since they cannot be given back exactly.</summary>
    [ Test ]
    procedure UnknownReferences_Kept;
    /// <summary>Proves nothing is stale when a list comes back empty: no facts, no deletions.</summary>
    [ Test ]
    procedure EmptyLists_NothingStale;
    /// <summary>Proves the order of the readings: the names before the processes, so a program starting in between cannot
    /// lose one; the processes before the threads; then the references; and the table again after them, so that an entry
    /// matched with a count was there on both sides of it.</summary>
    [ Test ]
    procedure OrderOfReadings;
    /// <summary>Proves a sweep releases the stale entries, with all their references, and nothing else.</summary>
    [ Test ]
    procedure Sweep_ReleasesStaleOnly;
    /// <summary>Proves an entry is kept when the second reading finds its program alive.</summary>
    [ Test ]
    procedure Sweep_AliveAtSecondReading_Kept;
    /// <summary>Proves an entry is kept when it has gained a reference, or its atom another name, by the second
    /// reading.</summary>
    [ Test ]
    procedure Sweep_ChangedAtSecondReading_Kept;
  end;

  /// <summary>The real table and the thread.</summary>
  [ TestFixture ]
  TTestVclAtomSweep = class
  public
    /// <summary>Proves the real readings tell a running program from a killed one: entries added in the name of a helper
    /// process are kept while it runs and stale once it is killed.  Then proves the release gives back exactly the
    /// references that were read ( one added since stays ), and nothing when the atom has another name.  Only this test's
    /// own entries are changed.</summary>
    [ Test ]
    procedure RealTable_HelperProcess;
    /// <summary>Proves what is said of this very process: its program's address, and that an address is free only while
    /// nothing is there, memory that is no module included.  And that a process nobody can look into is refused.</summary>
    [ Test ]
    procedure Inspect_ThisProcess;
    /// <summary>Proves a 32-bit program is looked into from either build: its program is found and not free, and an address
    /// above 4 GB is free in it, also one whose lower half is the program's.</summary>
    [ Test ]
    procedure Inspect_32BitProgram;
    /// <summary>Proves the first sweep comes after the first wait, and others follow at the interval.</summary>
    [ Test ]
    procedure Thread_SweepsAtInterval;
    /// <summary>Proves a request brings the sweep forward, and that requests arriving faster than the wait do not put it
    /// off.</summary>
    [ Test ]
    procedure Thread_RequestIsNotPutOff;
    /// <summary>Proves the thread goes on after Windows refused a list.</summary>
    [ Test ]
    procedure Thread_SurvivesOSError;
    /// <summary>Proves any other exception is survived too: the thread ended on it, and nothing was swept until the IDE was
    /// started anew.</summary>
    /// <exception cref="EArgumentException">Raised and expected here: the fault the thread must survive.</exception>
    [ Test ]
    procedure Thread_SurvivesAnyException;
    /// <summary>Proves a sweep that is asked to end does so at once: before the next entry is judged, or deleted.</summary>
    [ Test ]
    procedure Cancelled_SweepEndsAndDeletesNothingMore;
    /// <summary>Proves freeing the thread ends its wait at once, so the IDE does not hang at close, and no sweep runs after
    /// it.</summary>
    [ Test ]
    procedure Thread_FreeEndsWaitAtOnce;
    /// <summary>Proves freeing the thread runs no call queued for the main thread, also when a sweep is still under way.  At
    /// the IDE's close such a call can lead into a package already unloaded.</summary>
    [ Test ]
    procedure Thread_FreeRunsNoQueuedCall;
  end;

implementation

uses
  System.Classes,
  System.SyncObjs,
  System.Diagnostics,
  Winapi.Windows,
  Vcl.Controls,
  VclAtomSweep;

const
  cProgramBase      = $400000;
  cDllBase          = $7FFA12340000;

{ TFakeProcess }

constructor TFakeProcess.Create( const AInUse: TArray<UInt64> );
begin
  inherited Create;
  FInUse            := AInUse;
end;

function TFakeProcess.ProgramBase: UInt64;
begin
  Result            := FInUse[ 0 ];
end;

function TFakeProcess.IsFree( const AAddress: UInt64 ): Boolean;
begin
  Result            := True;
  for var iInUse in FInUse do
    if iInUse = AAddress then
      Exit( False );
end;

{ TFakeAtomSystem }

constructor TFakeAtomSystem.Create;
begin
  inherited Create;
  Atoms             := TList<TGlobalAtom>.Create;
  Processes         := TList<Cardinal>.Create;
  Threads           := TList<TThreadOwner>.Create;
  Modules           := TDictionary<Cardinal, TArray<UInt64>>.Create;
  Unlisted          := TDictionary<Cardinal, UInt64>.Create;
  Released          := TList<string>.Create;
end;

destructor TFakeAtomSystem.Destroy;
begin
  Released.Free;
  Unlisted.Free;
  Modules.Free;
  Threads.Free;
  Processes.Free;
  Atoms.Free;
  inherited Destroy;
end;

procedure TFakeAtomSystem.AddAtom( const AName: string; const AUsageCount: Cardinal );
begin
  Atoms.Add( TGlobalAtom.Make( Word( $C000 + Atoms.Count ), AName, AUsageCount ) );
end;

procedure TFakeAtomSystem.AddProcess( const AProcessId: Cardinal; const AThreadIds: TArray<Cardinal>;
  const AModules: TArray<UInt64> );
begin
  Processes.Add( AProcessId );
  for var iThread in AThreadIds do
    Threads.Add( TThreadOwner.Make( iThread, AProcessId ) );
  if AModules <> nil then
    Modules.Add( AProcessId, AModules );
end;

function TFakeAtomSystem.ListAtoms: TArray<TGlobalAtom>;
begin
  Inc( ReadCount );
  Reads             := Reads + 'A';
  if Assigned( BeforeRead ) then
    BeforeRead( ReadCount );
  Result            := Atoms.ToArray;
end;

function TFakeAtomSystem.TryUsageOf( const AName: string; out AUsageCount: Cardinal ): Boolean;
begin
  // Once for all the processes asked about in a row
  if not Reads.EndsWith( 'U' ) then
    Reads           := Reads + 'U';
  Result            := False;
  AUsageCount       := 0;
  for var rAtom in Atoms do
    if rAtom.Name = AName then
    begin
      AUsageCount   := rAtom.UsageCount;
      Exit( True );
    end;
end;

function TFakeAtomSystem.ListProcesses: TArray<Cardinal>;
begin
  Reads             := Reads + 'P';
  if Assigned( AfterNames ) then
    AfterNames( );
  Result            := Processes.ToArray;
end;

function TFakeAtomSystem.ListThreads: TArray<TThreadOwner>;
begin
  Reads             := Reads + 'T';
  Result            := Threads.ToArray;
end;

function TFakeAtomSystem.TryInspect( const AProcessId: Cardinal; out AProcess: IInspectedProcess ): Boolean;
var
  aInUse            : TArray<UInt64>;
  iUnlisted         : UInt64;
begin
  Result            := Modules.TryGetValue( AProcessId, aInUse );
  if not Result then
    Exit;
  if Unlisted.TryGetValue( AProcessId, iUnlisted ) then
    aInUse          := aInUse + [ iUnlisted ];
  AProcess          := TFakeProcess.Create( aInUse );
end;

function TFakeAtomSystem.ReleaseAtom( const AAtom: TGlobalAtom ): Cardinal;
begin
  Released.Add( AAtom.Name );
  Result            := AAtom.UsageCount;
end;

{ TTestVclAtomRules }

procedure TTestVclAtomRules.Setup;
begin
  FFake             := TFakeAtomSystem.Create;
  FSystem           := FFake;
  FFake.AddProcess( 1000, [ 1004, 1008 ], [ cProgramBase, $77000000 ] );
  FFake.AddProcess( 2000, [ 2004, 2008 ], [ $7FF700000000 ] );
  FFake.AddAtom( 'Delphi000003E8' );
  FFake.AddAtom( 'ControlOfs00400000000003EC' );
  FFake.AddAtom( 'WndProcPtr00400000000003EC' );
end;

procedure TTestVclAtomRules.TearDown;
begin
  FFake             := nil;
  FSystem           := nil;
end;

function TTestVclAtomRules.Stale: string;
begin
  Result            := '';
  for var rAtom in FindStaleVclAtoms( FSystem ) do
    Result          := ( Result + ' ' + rAtom.Name ).Trim;
end;

procedure TTestVclAtomRules.Parse_VclNames;
var
  rName             : TVclAtomName;
begin
  Assert.IsTrue( TVclAtomName.TryParse( 'Delphi000003E8', rName ) );
  Assert.IsTrue( rName.Kind = vakProcess );
  Assert.AreEqual<Cardinal>( 1000, rName.Id );
  Assert.AreEqual<UInt64>( 0, rName.Instance );

  Assert.IsTrue( TVclAtomName.TryParse( 'ControlOfs00400000000003EC', rName ) );
  Assert.IsTrue( rName.Kind = vakControl );
  Assert.AreEqual<Cardinal>( 1004, rName.Id );
  Assert.AreEqual<UInt64>( $400000, rName.Instance );

  // A 64-bit program at its default base ( 9 digits ) and at a random one ( 12 )
  Assert.IsTrue( TVclAtomName.TryParse( 'ControlOfs140000000000003EC', rName ) );
  Assert.AreEqual<UInt64>( $140000000, rName.Instance );
  Assert.IsTrue( TVclAtomName.TryParse( 'WndProcPtr7FFA12340000000003EC', rName ) );
  Assert.IsTrue( rName.Kind = vakDialog );
  Assert.AreEqual<Cardinal>( 1004, rName.Id );
  Assert.AreEqual<UInt64>( cDllBase, rName.Instance );

  Assert.IsTrue( TVclAtomName.TryParse( 'FIREMONKEY000003E8_000003EC', rName ) );
  Assert.IsTrue( rName.Kind = vakFmxProcess );
  Assert.AreEqual<Cardinal>( 1000, rName.Id );
  Assert.AreEqual<UInt64>( 0, rName.Instance );
end;

procedure TTestVclAtomRules.Parse_NamesOfThisProgram;
var
  rName             : TVclAtomName;
begin
  var bProcess      := False;
  var bControl      := False;
  // The module the VCL is linked into: this program, or the VCL package
  var iVclModule    := UInt64( FindClassHInstance( TControl ) );
  for var rAtom in WindowsAtomSystem.ListAtoms do
    if TVclAtomName.TryParse( rAtom.Name, rName ) then
      case rName.Kind of
        vakProcess:
          bProcess  := bProcess or ( rName.Id = GetCurrentProcessId );
        vakControl:
          bControl  := bControl or ( ( rName.Id = MainThreadID ) and ( rName.Instance = iVclModule ) );
        vakFmxProcess, vakDialog:
          ;
      end;
  Assert.IsTrue( bProcess, 'Delphi<pid>' );
  Assert.IsTrue( bControl, 'ControlOfs<hinstance><threadid>' );
end;

procedure TTestVclAtomRules.Parse_OtherNamesRefused( const AName: string );
var
  rName             : TVclAtomName;
begin
  Assert.IsFalse( TVclAtomName.TryParse( AName, rName ), AName );
end;

procedure TTestVclAtomRules.KilledProgram_AllThreeStale;
begin
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs7FF61234000000000BBC' );
  FFake.AddAtom( 'WndProcPtr7FF61234000000000BBC' );
  FFake.AddAtom( 'Someone else''s atom' );
  Assert.AreEqual( 'Delphi00000BB8 ControlOfs7FF61234000000000BBC WndProcPtr7FF61234000000000BBC', Stale );
end;

procedure TTestVclAtomRules.LivingProgram_Kept;
begin
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.KilledProgram_SameAddressAsLiving_Stale;
begin
  FFake.AddAtom( 'ControlOfs0040000000000BBC' );
  FFake.AddAtom( 'WndProcPtr0040000000000BBC' );
  Assert.AreEqual( 'ControlOfs0040000000000BBC WndProcPtr0040000000000BBC', Stale );
end;

procedure TTestVclAtomRules.ReusedThreadId_NoModuleThere_Stale;
begin
  FFake.AddAtom( 'ControlOfs00400000000007D8' ); // 2008, in the process without the VCL
  FFake.AddAtom( 'ControlOfs7FF612340000000003F0' ); // 1008, in the VCL program
  Assert.AreEqual( 'ControlOfs00400000000007D8 ControlOfs7FF612340000000003F0', Stale );
end;

procedure TTestVclAtomRules.DllOnLivingWorker_Kept;
begin
  FFake.Modules[ 1000 ] := [ cProgramBase, cDllBase ];
  FFake.Atoms[ 0 ]  := TGlobalAtom.Make( $C000, 'Delphi000003E8', 2 );
  FFake.AddAtom( 'ControlOfs7FFA12340000000003F0' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.DllOfEndedWorker_Kept;
begin
  FFake.Modules[ 1000 ] := [ cProgramBase, cDllBase ];
  FFake.Atoms[ 0 ]  := TGlobalAtom.Make( $C000, 'Delphi000003E8', 2 );
  FFake.AddAtom( 'ControlOfs7FFA1234000000000BBC' );
  FFake.AddAtom( 'WndProcPtr7FFA1234000000000BBC' );
  Assert.AreEqual( '', Stale, 'the thread has ended' );
  FFake.AddAtom( 'ControlOfs7FFA12340000000007D8' );
  Assert.AreEqual( '', Stale, 'its id belongs to another process' );
end;

procedure TTestVclAtomRules.DllOfEndedWorker_ForeignHost_Kept;
begin
  FFake.Modules[ 2000 ] := [ $7FF700000000, cDllBase ];
  FFake.AddAtom( 'Delphi000007D0' );
  FFake.AddAtom( 'ControlOfs7FFA1234000000000BBC' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.ThreadOfUninspectableProcess_Kept;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'ControlOfs7FF61234000000000BBC' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.UninspectableProcess_HiddenCopy_AllKept( const AVclCopies: Cardinal );
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8', AVclCopies );
  FFake.AddAtom( 'ControlOfs7FF611110000' + IntToHex( 3004, 8 ) );
  FFake.AddAtom( 'ControlOfs7FF612340000' + IntToHex( 5000, 8 ) );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.UninspectableProcess_CopyNotOnMainThread_AllKept;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs7FF612340000' + IntToHex( 5000, 8 ) );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.UninspectableProcess_OnlyCopyOnMainThread_OthersStale;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs7FF611110000' + IntToHex( 3004, 8 ) );
  var sStale        := 'ControlOfs7FF612340000' + IntToHex( 5000, 8 );
  FFake.AddAtom( sStale );
  Assert.AreEqual( sStale, Stale );
end;

procedure TTestVclAtomRules.LeftoverUnderMainThreadId_DoesNotHideDll;
begin
  FFake.Modules[ 1000 ] := [ cProgramBase, cDllBase ];
  FFake.Atoms[ 0 ]  := TGlobalAtom.Make( $C000, 'Delphi000003E8', 2 );
  FFake.AddAtom( 'ControlOfs7FFA1234000000000BBC' ); // the DLL's, from an ended worker
  FFake.AddAtom( 'ControlOfs7FF699990000000003EC' ); // a dead program's, under the main thread's id
  Assert.AreEqual( 'ControlOfs7FF699990000000003EC', Stale );
end;

procedure TTestVclAtomRules.LeftoverUnderMainThreadId_Uninspectable_AllKept;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8', 2 );
  FFake.AddAtom( 'ControlOfs7FF61111000000000BBC' ); // the program's
  FFake.AddAtom( 'ControlOfs7FF69999000000000BBC' ); // a dead program's, under the same thread id
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' ); // its DLL's, from an ended worker ( 5000 )
  Assert.AreEqual( '', Stale );
end;

/// <summary>The modules to add a process with.</summary>
/// <param name="AInspected">Whether it can be inspected.</param>
/// <param name="AModules">The modules it has.</param>
/// <returns>The modules, or none for a process that cannot be inspected.</returns>
function ModulesWhen( const AInspected: Boolean; const AModules: TArray<UInt64> ): TArray<UInt64>;
begin
  Result            := nil;
  if AInspected then
    Result          := AModules;
end;

procedure TTestVclAtomRules.FmxDllOfEndedWorker_Kept( const AInspected: Boolean );
begin
  FFake.AddProcess( 3000, [ 3004 ], ModulesWhen( AInspected, [ $7FF700000000, cDllBase ] ) );
  FFake.AddAtom( 'FIREMONKEY00000BB8_00001388' );
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388', 2 );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.FmxNameOfAnotherVersion_Kept;
begin
  FFake.AddProcess( 3000, [ 3004 ], [ $7FF700000000, cDllBase ] );
  FFake.AddAtom( 'FIREMONKEY00000BB8' );
  FFake.AddAtom( 'FIREMONKEY00000FA0' ); // process 4000 has gone
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388', 2 );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.FmxNameMissedByFirstReading_Kept;
begin
  FFake.AddProcess( 3000, [ 3004 ], [ $7FF700000000, cDllBase ] );
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388', 2 );
  FFake.AfterNames  :=
    procedure
    begin
      FFake.AddAtom( 'FIREMONKEY00000BB8_00001388' );
    end;
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.FmxProcess_DialogEntryStale;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'FIREMONKEY00000BB8_00000BBC' );
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' );
  FFake.AddAtom( 'WndProcPtr7FFA1234000000001388' );
  Assert.AreEqual( 'WndProcPtr7FFA1234000000001388', Stale );
end;

procedure TTestVclAtomRules.LeftoverAtProgramAddress_DoesNotHideDll;
begin
  FFake.AddProcess( 3000, [ 3004 ], [ cProgramBase, cDllBase ] );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs0040000000000BBC' ); // a dead program's, under the host's main thread id
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' ); // the DLL's, from an ended worker ( 5000 )
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.AcceptedRisk_UninspectableHost_OnlyCopyInDllOfEndedWorker_LeftoverUnderMainThreadId;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs0040000000000BBC' ); // a dead program's, under the host's main thread id
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' ); // the DLL's, from an ended worker ( 5000 ): alive
  Assert.AreEqual( 'ControlOfs7FFA1234000000001388', Stale );
end;

procedure TTestVclAtomRules.FmxProgram_VclDllOfEndedWorker_Kept( const AInspected: Boolean );
begin
  FFake.AddProcess( 3000, [ 3004 ], ModulesWhen( AInspected, [ $7FF611110000, cDllBase ] ) );
  FFake.AddAtom( 'FIREMONKEY00000BB8_00000BBC' );
  FFake.AddAtom( 'ControlOfs7FF61111000000000BBC' ); // the program's
  FFake.AddAtom( 'Delphi00000BB8' ); // the DLL's, from an ended worker ( 5000 ), and the next two
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' );
  FFake.AddAtom( 'WndProcPtr7FFA1234000000001388' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.VclProgram_FmxDllOfEndedWorker_Kept( const AInspected: Boolean );
begin
  FFake.AddProcess( 3000, [ 3004 ], ModulesWhen( AInspected, [ $7FF611110000, cDllBase ] ) );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs7FF61111000000000BBC' ); // the program's
  FFake.AddAtom( 'FIREMONKEY00000BB8_00001388' ); // the DLL's, from an ended worker ( 5000 ), and the next
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.DllLoadedFromMemory_Kept( const AThreadId: Cardinal );
begin
  FFake.Unlisted.Add( 1000, cDllBase );
  FFake.Atoms[ 0 ]  := TGlobalAtom.Make( $C000, 'Delphi000003E8', 2 );
  FFake.AddAtom( 'ControlOfs7FFA12340000' + IntToHex( AThreadId, 8 ) );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.ProgramWithoutMainThreadEntry_SameAddress_Kept;
begin
  FFake.Threads.Delete( 0 ); // 1004, the main thread
  Assert.AreEqual( '', Stale );
  FFake.Modules[ 1000 ] := [ cProgramBase, $50120000 ];
  FFake.AddAtom( 'ControlOfs50120000000003F0' ); // a DLL's, under the thread listed first now
  Assert.AreEqual( '', Stale, 'a DLL''s entry says nothing of the program' );
end;

procedure TTestVclAtomRules.UninspectableProcess_UnknownMainThread_AllKept;
begin
  FFake.AddProcess( 3000, [], nil );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs7FF61111000000000BBC' );
  FFake.AddAtom( 'ControlOfs7FF61234000000001388' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.UninspectableProcess_TwoMainThreadEntriesOneCopy_AllKept;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs7FF61111000000000BBC' );
  FFake.AddAtom( 'ControlOfs0040000000000BBC' );
  FFake.AddAtom( 'ControlOfs7FF61234000000001388' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.UninspectableProcess_MainThreadEntryTwice_AllKept;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'ControlOfs0040000000000BBC', 2 );
  FFake.AddAtom( 'ControlOfs7FF61234000000001388' );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.UninspectableProcess_CopyGoesBetweenNamesAndCount_AllKept;
begin
  FFake.AddProcess( 3000, [ 3004 ], nil );
  FFake.AddAtom( 'Delphi00000BB8', 2 );
  FFake.AddAtom( 'ControlOfs7FFA1234000000001388' ); // a DLL's, from an ended worker ( 5000 )
  FFake.AddAtom( 'ControlOfs7FF61111000000000BBC' ); // another DLL's, on the main thread
  FFake.AfterNames  :=
    procedure
    begin
      FFake.Atoms.Delete( 5 );
      FFake.Atoms[ 3 ] := TGlobalAtom.Make( $C003, 'Delphi00000BB8', 1 );
    end;
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.FmxProcessName_StaleOnlyWhenProcessIsGone;
begin
  FFake.AddAtom( 'FIREMONKEY000007D0_00001388' ); // process 2000 runs, the thread does not
  FFake.AddAtom( 'FIREMONKEY00000BB8_000007D4' ); // process 3000 has gone, its thread id is in use again
  Assert.AreEqual( 'FIREMONKEY00000BB8_000007D4', Stale );
end;

procedure TTestVclAtomRules.UnknownReferences_Kept;
begin
  FFake.AddAtom( 'Delphi00000BB8', 0 );
  Assert.AreEqual( '', Stale );
end;

procedure TTestVclAtomRules.EmptyLists_NothingStale;
begin
  FFake.AddAtom( 'Delphi00000BB8' );
  Assert.AreEqual( 'Delphi00000BB8', Stale, 'stale while the lists are there' );
  var aThreads      := FFake.Threads.ToArray;
  FFake.Threads.Clear;
  Assert.AreEqual( '', Stale, 'no threads' );
  FFake.Threads.AddRange( aThreads );
  FFake.Processes.Clear;
  Assert.AreEqual( '', Stale, 'no processes' );
end;

procedure TTestVclAtomRules.OrderOfReadings;
begin
  FindStaleVclAtoms( FSystem );
  Assert.AreEqual( 'APTUA', FFake.Reads );
end;

procedure TTestVclAtomRules.Sweep_ReleasesStaleOnly;
begin
  FFake.AddAtom( 'Delphi00000BB8', 3 );
  FFake.AddAtom( 'ControlOfs0040000000000BBC', 2 );
  Assert.AreEqual<Cardinal>( 5, SweepStaleVclAtoms( FSystem ) );
  Assert.AreEqual( 'Delphi00000BB8 ControlOfs0040000000000BBC', string.Join( ' ', FFake.Released.ToArray ) );
end;

procedure TTestVclAtomRules.Sweep_AliveAtSecondReading_Kept;
begin
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.BeforeRead  :=
    procedure( ARead: Integer )
    begin
      if ARead = 3 then // each judgement reads the table twice
        FFake.AddProcess( 3000, [ 3004 ], [ cProgramBase ] );
    end;
  Assert.AreEqual<Cardinal>( 0, SweepStaleVclAtoms( FSystem ) );
  Assert.AreEqual( 4, FFake.ReadCount );
  Assert.AreEqual<NativeInt>( 0, FFake.Released.Count );
end;

procedure TTestVclAtomRules.Sweep_ChangedAtSecondReading_Kept;
begin
  FFake.AddAtom( 'Delphi00000BB8' );
  FFake.AddAtom( 'Delphi00000FA0' );
  FFake.BeforeRead  :=
    procedure( ARead: Integer )
    begin
      if ARead <> 3 then // each judgement reads the table twice
        Exit;
      FFake.Atoms[ 3 ] := TGlobalAtom.Make( $C003, 'Delphi00000BB8', 2 );
      FFake.Atoms[ 4 ] := TGlobalAtom.Make( $C004, 'Delphi00001388', 1 );
    end;
  Assert.AreEqual<Cardinal>( 0, SweepStaleVclAtoms( FSystem ) );
  Assert.AreEqual( 4, FFake.ReadCount );
  Assert.AreEqual<NativeInt>( 0, FFake.Released.Count );
end;

{ TTestVclAtomSweep }

/// <summary>Finds an entry by name.</summary>
/// <param name="AAtoms">The entries.</param>
/// <param name="AName">The name.</param>
/// <param name="AAtom">The entry.</param>
/// <returns>Whether it is among them.</returns>
function FindByName( const AAtoms: TArray<TGlobalAtom>; const AName: string; out AAtom: TGlobalAtom ): Boolean;
begin
  Result            := False;
  for var rAtom in AAtoms do
    if rAtom.Name = AName then
    begin
      AAtom         := rAtom;
      Exit( True );
    end;
end;

/// <summary>Starts a helper process, suspended, whose names no dead program has left in the table: Windows gives ids out
/// again, and a reference this test did not add is not its own to delete.</summary>
/// <param name="AProcess">Its handles, for the caller to close, and its ids.</param>
/// <param name="AProcessName">The VCL's name for it.</param>
/// <param name="AControlName">The VCL's name for a module on its thread.</param>
procedure StartHelper( out AProcess: TProcessInformation; out AProcessName, AControlName: string );
var
  rStartup          : TStartupInfo;
  iUsage            : Cardinal;
begin
  var oSystem       := WindowsAtomSystem;
  for var iTry := 1 to 50 do
  begin
    rStartup        := Default( TStartupInfo );
    rStartup.cb     := SizeOf( rStartup );
    var sCommand    := 'cmd.exe /c exit';
    UniqueString( sCommand );
    if not CreateProcess( nil, PChar( sCommand ), nil, nil, False, CREATE_SUSPENDED or CREATE_NO_WINDOW, nil, nil, rStartup,
      AProcess ) then
      RaiseLastOSError;
    AProcessName    := 'Delphi' + IntToHex( AProcess.dwProcessId, 8 );
    AControlName    := 'ControlOfs12340000' + IntToHex( AProcess.dwThreadId, 8 );
    if not oSystem.TryUsageOf( AProcessName, iUsage ) and not oSystem.TryUsageOf( AControlName, iUsage ) then
      Exit;
    TerminateProcess( AProcess.hProcess, 1 );
    CloseHandle( AProcess.hThread );
    CloseHandle( AProcess.hProcess );
  end;
  Assert.Fail( 'Every helper process got the id of a dead program''s entry' );
end;

procedure TTestVclAtomSweep.RealTable_HelperProcess;
var
  rProcess          : TProcessInformation;
  rAtom             : TGlobalAtom;
  iUsage            : Cardinal;
  sProcess, sControl : string;
begin
  StartHelper( rProcess, sProcess, sControl );
  // The handles stay open to the end, so Windows cannot give the ids to anyone else meanwhile
  try
    var oSystem     := WindowsAtomSystem;
    var iAdded      := 0;
    var iControl    : ATOM := 0;
    var iProcess    : ATOM := 0;
    try
      try
        iProcess    := GlobalAddAtom( PChar( sProcess ) );
        Inc( iAdded );
        GlobalAddAtom( PChar( sProcess ) );
        Inc( iAdded );
        iControl    := GlobalAddAtom( PChar( sControl ) );
        Assert.IsTrue( ( iProcess <> 0 ) and ( iControl <> 0 ), 'the atoms were added' );

        var aStale  := FindStaleVclAtoms( oSystem );
        Assert.IsFalse( FindByName( aStale, sProcess, rAtom ), 'running: ' + sProcess );
        Assert.IsFalse( FindByName( aStale, sControl, rAtom ), 'running: ' + sControl );
      finally
        TerminateProcess( rProcess.hProcess, 1 );
      end;
      Assert.AreEqual<Cardinal>( WAIT_OBJECT_0, WaitForSingleObject( rProcess.hProcess, 10000 ), 'the helper ended' );

      // Only the process's entry: the thread's is rightly kept while any program that cannot be judged runs
      Assert.IsTrue( FindByName( FindStaleVclAtoms( oSystem ), sProcess, rAtom ), 'killed: ' + sProcess );
      Assert.AreEqual<Cardinal>( 2, rAtom.UsageCount, 'its references' );

      GlobalAddAtom( PChar( sProcess ) );
      Inc( iAdded );
      Assert.AreEqual<Cardinal>( 2, oSystem.ReleaseAtom( rAtom ), 'released' );
      Dec( iAdded, 2 );
      Assert.IsTrue( oSystem.TryUsageOf( sProcess, iUsage ), 'the reference added since stays' );
      Assert.AreEqual<Cardinal>( 1, iUsage );

      Assert.AreEqual<Cardinal>( 0, oSystem.ReleaseAtom( TGlobalAtom.Make( rAtom.Atom, sControl, 1 ) ), 'another name' );
      Assert.IsTrue( oSystem.TryUsageOf( sProcess, iUsage ), 'untouched under another name' );
    finally
      // What this test added and has not released, by its own atoms
      for var iReference := 1 to iAdded do
        if GlobalFindAtom( PChar( sProcess ) ) = iProcess then
          GlobalDeleteAtom( iProcess );
      if iControl <> 0 then
        GlobalDeleteAtom( iControl );
    end;
    Assert.IsFalse( oSystem.TryUsageOf( sProcess, iUsage ), 'nothing is left behind' );
    Assert.IsFalse( oSystem.TryUsageOf( sControl, iUsage ), 'nothing is left behind' );
  finally
    CloseHandle( rProcess.hThread );
    CloseHandle( rProcess.hProcess );
  end;
end;

procedure TTestVclAtomSweep.Inspect_ThisProcess;
var
  intfProcess       : IInspectedProcess;
begin
  var oSystem       := WindowsAtomSystem;
  Assert.IsTrue( oSystem.TryInspect( GetCurrentProcessId, intfProcess ), 'this process' );
  Assert.AreEqual<UInt64>( MainInstance, intfProcess.ProgramBase );
  Assert.IsFalse( intfProcess.IsFree( MainInstance ), 'the program' );
  Assert.IsFalse( intfProcess.IsFree( GetModuleHandle( 'kernel32.dll' ) ), 'a DLL' );

  // Another thread can take the address the moment it is given back, so more than one try
  var bFreed        := False;
  for var iTry := 1 to 20 do
  begin
    var pMemory     := VirtualAlloc( nil, 4096, MEM_RESERVE, PAGE_NOACCESS );
    Assert.IsTrue( pMemory <> nil );
    Assert.IsFalse( intfProcess.IsFree( UInt64( NativeUInt( pMemory ) ) ), 'reserved, no module' );
    VirtualFree( pMemory, 0, MEM_RELEASE );
    bFreed          := bFreed or intfProcess.IsFree( UInt64( NativeUInt( pMemory ) ) );
  end;
  Assert.IsTrue( bFreed, 'given back' );

  Assert.IsFalse( oSystem.TryInspect( 0, intfProcess ), 'the idle process' );
  Assert.IsFalse( oSystem.TryInspect( 4, intfProcess ), 'the System process' );
end;

procedure TTestVclAtomSweep.Inspect_32BitProgram;
var
  rStartup          : TStartupInfo;
  rProcess          : TProcessInformation;
  intfProcess       : IInspectedProcess;
begin
  rStartup          := Default( TStartupInfo );
  rStartup.cb       := SizeOf( rStartup );
  // Waits for a key its hidden console never gets
  var sCommand      := '"' + GetEnvironmentVariable( 'windir' ) + '\SysWOW64\cmd.exe" /c pause';
  UniqueString( sCommand );
  if not CreateProcess( nil, PChar( sCommand ), nil, nil, False, CREATE_NO_WINDOW, nil, nil, rStartup, rProcess ) then
    RaiseLastOSError;
  try
    // It cannot be looked into until Windows has set it up, and for a moment more its first module need not be the program
    var oWatch      := TStopwatch.StartNew;
    while ( not WindowsAtomSystem.TryInspect( rProcess.dwProcessId, intfProcess ) or ( intfProcess.ProgramBase = 0 ) or
      ( intfProcess.ProgramBase >= $100000000 ) ) and ( oWatch.ElapsedMilliseconds < 10000 ) do
      TThread.Sleep( 10 );
    Assert.IsTrue( intfProcess <> nil, 'inspected' );
    Assert.IsTrue( ( intfProcess.ProgramBase > 0 ) and ( intfProcess.ProgramBase < $100000000 ), 'its program' );
    Assert.IsFalse( intfProcess.IsFree( intfProcess.ProgramBase ), 'its program is there' );
    Assert.IsTrue( intfProcess.IsFree( $100000000 ), '4 GB' );
    Assert.IsTrue( intfProcess.IsFree( cDllBase ), 'where a 64-bit DLL would be' );
    Assert.IsTrue( intfProcess.IsFree( UInt64( $7FFA00000000 ) + intfProcess.ProgramBase ), 'not cut to 32 bits' );
  finally
    intfProcess     := nil;
    TerminateProcess( rProcess.hProcess, 1 );
    CloseHandle( rProcess.hThread );
    CloseHandle( rProcess.hProcess );
  end;
end;

/// <summary>Waits of a test thread.</summary>
/// <param name="AFirst">The first wait.</param>
/// <param name="ARequested">The wait after a request.</param>
/// <param name="AInterval">The interval.</param>
/// <returns>The record.</returns>
function Times( const AFirst, ARequested, AInterval: Cardinal ): TAtomSweepTimes;
begin
  Result.First      := AFirst;
  Result.Requested  := ARequested;
  Result.Interval   := AInterval;
end;

procedure TTestVclAtomSweep.Thread_SweepsAtInterval;
begin
  var oSwept        := TCountdownEvent.Create( 3 );
  try
    var oWatch      := TStopwatch.StartNew;
    var oThread     := TAtomSweepThread.Create(
      procedure
      begin
        if not oSwept.IsSet then
          oSwept.Signal;
      end, Times( 100, 60000, 50 ) );
    try
      Assert.IsTrue( oSwept.WaitFor( 10000 ) = wrSignaled, 'three sweeps' );
      // 100 + 50 + 50, less the clock's grain
      Assert.IsTrue( oWatch.ElapsedMilliseconds >= 150, 'not before they were due' );
    finally
      oThread.Free;
    end;
  finally
    oSwept.Free;
  end;
end;

procedure TTestVclAtomSweep.Thread_RequestIsNotPutOff;
begin
  var oSwept        := TEvent.Create( nil, True, False, '' );
  try
    var oThread     := TAtomSweepThread.Create(
      procedure
      begin
        oSwept.SetEvent;
      end, Times( 60000, 300, 60000 ) );
    try
      Assert.IsTrue( oSwept.WaitFor( 50 ) = wrTimeout, 'nothing is due yet' );
      for var iRequest := 1 to 200 do
      begin
        oThread.RequestSweep;
        if oSwept.WaitFor( 50 ) = wrSignaled then
          Break;
      end;
      Assert.IsTrue( oSwept.WaitFor( 0 ) = wrSignaled, 'swept while requests kept coming' );
    finally
      oThread.Free;
    end;
  finally
    oSwept.Free;
  end;
end;

procedure TTestVclAtomSweep.Thread_SurvivesOSError;
begin
  var iRuns         := 0;
  var oSwept        := TEvent.Create( nil, True, False, '' );
  try
    var oThread     := TAtomSweepThread.Create(
      procedure
      begin
        Inc( iRuns );
        if iRuns = 1 then
          RaiseLastOSError( ERROR_ACCESS_DENIED );
        oSwept.SetEvent;
      end, Times( 0, 0, 10 ) );
    try
      Assert.IsTrue( oSwept.WaitFor( 10000 ) = wrSignaled, 'the next sweep ran' );
    finally
      oThread.Free;
    end;
  finally
    oSwept.Free;
  end;
end;

procedure TTestVclAtomSweep.Thread_SurvivesAnyException;
begin
  var iRuns         := 0;
  var oSwept        := TEvent.Create( nil, True, False, '' );
  try
    var oThread     := TAtomSweepThread.Create(
      procedure
      begin
        Inc( iRuns );
        if iRuns = 1 then
          raise EArgumentException.Create( 'a mistake' );
        oSwept.SetEvent;
      end, Times( 0, 0, 10 ) );
    try
      Assert.IsTrue( oSwept.WaitFor( 5000 ) = wrSignaled, 'the next sweep ran' );
    finally
      oThread.Free;
    end;
  finally
    oSwept.Free;
  end;
end;

procedure TTestVclAtomSweep.Cancelled_SweepEndsAndDeletesNothingMore;
begin
  var oFake         := TFakeAtomSystem.Create;
  var intfFake      : IAtomSystem := oFake;
  oFake.AddProcess( 1000, [ 1004 ], [ cProgramBase ] );
  // Three entries of programs that are gone
  oFake.AddAtom( 'Delphi00000BB8' );
  oFake.AddAtom( 'Delphi00000BBC' );
  oFake.AddAtom( 'Delphi00000BC0' );
  // Two readings judge three entries each; the seventh and eighth questions come before a deletion each
  var iAsked        := 0;
  SweepStaleVclAtoms( intfFake,
    function: Boolean
    begin
      Inc( iAsked );
      Result        := iAsked >= 8;
    end );
  Assert.AreEqual( 8, iAsked, 'asked before each step, and not again' );
  Assert.AreEqual( 1, Integer( oFake.Released.Count ), 'one deleted before it was cancelled' );

  oFake.Released.Clear;
  Assert.AreEqual<Cardinal>( 0, SweepStaleVclAtoms( intfFake,
    function: Boolean
    begin
      Result        := True;
    end ) );
  Assert.AreEqual( 0, Integer( oFake.Released.Count ) );
end;

procedure TTestVclAtomSweep.Thread_FreeEndsWaitAtOnce;
begin
  var iRuns         := 0;
  var oThread       := TAtomSweepThread.Create(
    procedure
    begin
      Inc( iRuns );
    end, Times( 60000, 60000, 60000 ) );
  TThread.Sleep( 50 );
  var oWatch        := TStopwatch.StartNew;
  oThread.Free;
  Assert.IsTrue( oWatch.ElapsedMilliseconds < 5000, 'ended without waiting for the sweep' );
  Assert.AreEqual( 0, iRuns );
end;

procedure TTestVclAtomSweep.Thread_FreeRunsNoQueuedCall;
begin
  var bCalled       := False;
  var oSweeping     := TEvent.Create( nil, True, False, '' );
  try
    var oThread     := TAtomSweepThread.Create(
      procedure
      begin
        oSweeping.SetEvent;
        TThread.Sleep( 300 );
      end, Times( 0, 60000, 60000 ) );
    try
      Assert.IsTrue( oSweeping.WaitFor( 10000 ) = wrSignaled, 'a sweep is under way' );
      TThread.ForceQueue( nil,
        procedure
        begin
          bCalled   := True;
        end );
    finally
      oThread.Free;
    end;
    Assert.IsFalse( bCalled, 'run while the thread was ended' );
    // The probe: it was queued, and runs when the main thread asks for it
    CheckSynchronize;
    Assert.IsTrue( bCalled, 'still queued' );
  finally
    oSweeping.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestVclAtomRules );
  TDUnitX.RegisterTestFixture( TTestVclAtomSweep );

end.
