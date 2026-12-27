{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* The sweep and its first rules: TetzkatLipHoka's VclAtomSweep.pas           *}
{* ( DDevExtensions fork, commit 8866a6e ).                                   *}
{*                                                                            *}
{******************************************************************************}

unit VclAtomSweepCore;

/// <summary>
/// Decides which entries of the global atom table were left behind by a VCL program that was killed.  Every copy of the
/// VCL in a process ( the program itself, a runtime package, a DLL with its own VCL ) adds three names when it is
/// initialised and deletes them only when it is finalised:
/// <para><c>Delphi&lt;pid&gt;</c> ( <c>Vcl.Controls.InitControls</c>; one entry per process, one reference per copy );</para>
/// <para><c>ControlOfs&lt;hinstance&gt;&lt;threadid&gt;</c> ( the same routine, straight after it );</para>
/// <para><c>WndProcPtr&lt;hinstance&gt;&lt;threadid&gt;</c> ( <c>Vcl.Dialogs</c> ).</para>
/// FireMonkey ( <c>FMX.Platform.Win</c> ) writes <c>FIREMONKEY&lt;pid&gt;_&lt;threadid&gt;</c>, and then a
/// <c>ControlOfs</c> name exactly like the VCL's.  A killed program leaves them, Windows does not clean the table, and a
/// full table ( 16,384 entries ) breaks the clipboard and the UAC prompt.
/// </summary>
/// <remarks>
/// A living program must never lose an entry: its <c>FindControl</c> would stop working.  A thread id is no proof either
/// way.  Windows reuses it within minutes, and a DLL loaded by a worker thread keeps its entries after that thread has
/// ended.  So a <c>ControlOfs</c> or <c>WndProcPtr</c> entry is stale only when no living process can be its owner, and
/// whatever cannot be found out counts as "can be", with one exception: <c>TStaleAtomFinder.IsSettledUninspected</c>.
/// <para>No Windows call is made here: everything comes through <see cref="IAtomSystem"/>, so the rules are tested
/// without touching the real table.</para>
/// </remarks>

interface

type
  /// <summary>What an atom name belongs to: a process ( the VCL's name for it, or FireMonkey's ), or the thread a copy of
  /// the VCL or FireMonkey was initialised on.</summary>
  TVclAtomKind = ( vakProcess, vakFmxProcess, vakControl, vakDialog );

  /// <summary>The parts of a VCL atom's name.</summary>
  TVclAtomName = record
    /// <summary>Which of the names it is.</summary>
    Kind: TVclAtomKind;
    /// <summary>The process id ( <c>vakProcess</c>, <c>vakFmxProcess</c> ) or the thread id.</summary>
    Id: Cardinal;
    /// <summary>The load address of the module holding the VCL or FireMonkey; 0 for a process.</summary>
    Instance: UInt64;
    /// <summary>Takes a name apart, accepting only what the VCL itself can have written: upper-case hex without
    /// padding beyond 8 digits, an id Windows can issue ( a multiple of 4 ) and an address a module can have.</summary>
    /// <param name="AText">The atom's name.</param>
    /// <param name="AName">The parts; undefined when the result is False.</param>
    /// <returns>True for a VCL atom; False for anything else, which must be left alone.</returns>
    class function TryParse( const AText: string; out AName: TVclAtomName ): Boolean; static;
  end;

  /// <summary>An entry of the global atom table.</summary>
  TGlobalAtom = record
    /// <summary>The atom.</summary>
    Atom: Word;
    /// <summary>Its name.</summary>
    Name: string;
    /// <summary>How many references it has; 0 when Windows does not tell.</summary>
    UsageCount: Cardinal;
    /// <summary>Fills a record.</summary>
    /// <param name="AAtom">The atom.</param>
    /// <param name="AName">Its name.</param>
    /// <param name="AUsageCount">Its references.</param>
    /// <returns>The record.</returns>
    class function Make( const AAtom: Word; const AName: string; const AUsageCount: Cardinal ): TGlobalAtom; static;
    /// <summary>Whether two readings of the table show the same entry, with the same references.</summary>
    /// <param name="AOther">The other reading.</param>
    /// <returns>True when nothing changed between them.</returns>
    function SameAs( const AOther: TGlobalAtom ): Boolean;
  end;

  /// <summary>A living thread and its process.</summary>
  TThreadOwner = record
    /// <summary>The thread id.</summary>
    ThreadId: Cardinal;
    /// <summary>The id of the process it belongs to.</summary>
    ProcessId: Cardinal;
    /// <summary>Fills a record.</summary>
    /// <param name="AThreadId">The thread id.</param>
    /// <param name="AProcessId">The process id.</param>
    /// <returns>The record.</returns>
    class function Make( const AThreadId, AProcessId: Cardinal ): TThreadOwner; static;
  end;

  /// <summary>A running process that can be looked into.</summary>
  IInspectedProcess = interface
    [ '{0B7B8C0E-5B0F-4B0C-9E53-6B8E1D0C1F27}' ]
    /// <summary>Where its program is loaded.</summary>
    /// <returns>The address.</returns>
    function ProgramBase: UInt64;
    /// <summary>Whether nothing at all is at an address, so that no module can be.  A module list is no proof: a DLL loaded
    /// from memory is in none.</summary>
    /// <param name="AAddress">The address.</param>
    /// <returns>True only when that is certain.</returns>
    function IsFree( const AAddress: UInt64 ): Boolean;
  end;

  /// <summary>What the rules need to know of the machine, and the one thing they change.</summary>
  IAtomSystem = interface
    [ '{6C1D7B0A-6D2B-4C0E-9E0B-3B0E0B7C7F51}' ]
    /// <summary>Reads the whole global atom table.</summary>
    /// <returns>Every entry.</returns>
    /// <exception cref="System.SysUtils.EOSError">Windows refused to read it.</exception>
    function ListAtoms: TArray<TGlobalAtom>;
    /// <summary>Looks one name up in the table as it is now.</summary>
    /// <param name="AName">The name.</param>
    /// <param name="AUsageCount">Its references; 0 when Windows does not tell.</param>
    /// <returns>Whether the table has it.</returns>
    function TryUsageOf( const AName: string; out AUsageCount: Cardinal ): Boolean;
    /// <summary>The processes running now.</summary>
    /// <returns>Their ids.</returns>
    /// <exception cref="System.SysUtils.EOSError">Windows refused the list.</exception>
    function ListProcesses: TArray<Cardinal>;
    /// <summary>The threads running now, each process's in the order they were started.</summary>
    /// <returns>The threads.</returns>
    /// <exception cref="System.SysUtils.EOSError">Windows refused the list.</exception>
    function ListThreads: TArray<TThreadOwner>;
    /// <summary>Looks into a process.</summary>
    /// <param name="AProcessId">The process.</param>
    /// <param name="AProcess">The process; nil when the result is False.</param>
    /// <returns>False when it cannot be inspected ( elevated, protected, 64-bit seen from 32-bit, gone ).</returns>
    function TryInspect( const AProcessId: Cardinal; out AProcess: IInspectedProcess ): Boolean;
    /// <summary>Deletes the references an entry was read with, and stops at once when the atom has another name.</summary>
    /// <param name="AAtom">The entry.</param>
    /// <returns>The references deleted.</returns>
    function ReleaseAtom( const AAtom: TGlobalAtom ): Cardinal;
  end;

type
  /// <summary>Asked between two steps of a sweep whether to give it up.</summary>
  /// <returns>True to end the sweep there; what it has deleted by then stays deleted.</returns>
  TSweepCancelled = reference to function: Boolean;

/// <summary>Finds the entries whose program is gone.  Deletes nothing.</summary>
/// <param name="ASystem">The machine.</param>
/// <param name="ACancelled">Asked before each entry is judged; nil for a search that always goes on to the end.</param>
/// <returns>The stale entries; empty when there are none, when no process or no thread was listed, or when cancelled.</returns>
/// <exception cref="System.SysUtils.EOSError">The atoms, processes or threads cannot be read.</exception>
function FindStaleVclAtoms( const ASystem: IAtomSystem; const ACancelled: TSweepCancelled = nil ): TArray<TGlobalAtom>;

/// <summary>Deletes the entries whose program is gone.  Each is judged twice, on two complete readings of the machine, and
/// kept unless both call it stale and nothing about it changed.</summary>
/// <param name="ASystem">The machine.</param>
/// <param name="ACancelled">Asked before each entry is judged or deleted; nil for a sweep that always goes on to the
/// end.</param>
/// <returns>The references deleted.</returns>
/// <exception cref="System.SysUtils.EOSError">The atoms, processes or threads cannot be read.</exception>
function SweepStaleVclAtoms( const ASystem: IAtomSystem; const ACancelled: TSweepCancelled = nil ): Cardinal;

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

const
  cProcessPrefix    = 'Delphi';
  cFmxProcessPrefix = 'FIREMONKEY';
  cControlPrefix    = 'ControlOfs';
  cDialogPrefix     = 'WndProcPtr';
  /// <summary>The digits of an id, and the fewest of an address ( <c>%.8X</c> ).</summary>
  cIdDigits         = 8;
  /// <summary>The digits of the highest address a 64-bit program can load a module at ( 47 bits ).</summary>
  cMaxInstanceDigits = 12;
  /// <summary>Windows loads every module at a multiple of 64 KB.</summary>
  cModuleAlignment  = $10000;

type
  /// <summary>One reading of the machine, and the rules applied to it.</summary>
  TStaleAtomFinder = class
  private
    type
      /// <summary>A table entry with its name taken apart.</summary>
      TVclAtom = record
        Entry: TGlobalAtom;
        Name: TVclAtomName;
      end;
      /// <summary>A living process with a copy of the VCL or of FireMonkey in it.</summary>
      TOwner = record
        ProcessId: Cardinal;
        /// <summary>It has a <c>Delphi&lt;pid&gt;</c> entry.</summary>
        HasVcl: Boolean;
        /// <summary>The copies of the VCL in it: the references of that entry; 0 for unknown.</summary>
        VclCopies: Cardinal;
        /// <summary>It has a <c>FIREMONKEY&lt;pid&gt;</c> entry.</summary>
        HasFmx: Boolean;
      end;
    var
      FSystem: IAtomSystem;
      /// <summary>The entries to judge: the first reading of the table.</summary>
      FAtoms: TList<TVclAtom>;
      /// <summary>The same table read again after everything else but the modules.</summary>
      FAtomsAfter: TList<TVclAtom>;
      FThreads: TDictionary<Cardinal, Cardinal>;
      /// <summary>The first thread of each process: the one its program, and all it links, is initialised on.</summary>
      FMainThreads: TDictionary<Cardinal, Cardinal>;
      FProcesses: TDictionary<Cardinal, Boolean>;
      FOwners: TList<TOwner>;
      /// <summary>The processes looked into; nil for one that cannot be.</summary>
      FInspected: TDictionary<Cardinal, IInspectedProcess>;
      /// <summary>What IsSettledUninspected answered for a process: it reads both lists to the end, and is asked about
      /// every entry.</summary>
      FSettled: TDictionary<Cardinal, Boolean>;
    /// <summary>Reads the machine, in an order that matters.  The names to judge come first: a program that starts after
    /// that is not among them, and a process's references, read after the names, include every copy of the VCL that a name
    /// read before belongs to.  The table is read again last: the copies counted are there before and after the
    /// count.</summary>
    procedure ReadSystem;
    /// <summary>Takes the names of one reading of the table apart.</summary>
    /// <param name="AAtoms">The entries of the VCL and FireMonkey go here.</param>
    /// <param name="AFmxProcesses">The processes FireMonkey has a name for go here, also in a format that is not judged.</param>
    procedure ReadNames( const AAtoms: TList<TVclAtom>; const AFmxProcesses: TDictionary<Cardinal, Boolean> );
    /// <summary>Looks into a process, once.</summary>
    /// <returns>nil when it cannot be inspected.</returns>
    function Inspected( const AProcessId: Cardinal ): IInspectedProcess;
    /// <summary>Finds the one <c>ControlOfs</c> entry of a thread.</summary>
    /// <returns>False when there is none, or more than one, or it has not exactly one reference.</returns>
    function TryOnlyControlAtom( const AAtoms: TList<TVclAtom>; const AThreadId: Cardinal; out AEntry: TGlobalAtom ): Boolean;
    /// <summary>The exception: whether a process that cannot be inspected is taken to have its only copy of the VCL on its
    /// main thread, so that no entry of another thread is its own.  An elevated program that runs all day would otherwise
    /// switch the sweep off.  It has one copy of the VCL, none of FireMonkey, and its main thread has one entry, with one
    /// reference, before and after the copies were counted.</summary>
    /// <remarks>The risk taken: that one entry can be a dead program's, left under the same thread id, while the process's
    /// only copy of the VCL is a DLL's whose loading thread has ended.  Nothing read here can tell.</remarks>
    function IsSettledUninspected( const AOwner: TOwner ): Boolean;
    /// <summary>Whether a program's own copy of the VCL is accounted for by an entry of its main thread at its own address.
    /// A program is initialised once, and no DLL is ever at its address, so no other entry there is its own.</summary>
    function IsProgramOnMainThread( const AProcessId: Cardinal; const AProgramBase: UInt64 ): Boolean;
    /// <summary>Whether an entry of a thread the process does not have can still be the process's own: a DLL's, whose
    /// loading thread has ended.</summary>
    function CanBeFromEndedThread( const AOwner: TOwner; const AName: TVclAtomName ): Boolean;
    function IsStale( const AName: TVclAtomName ): Boolean;
  public
    constructor Create( const ASystem: IAtomSystem );
    destructor Destroy; override;
    function Find( const ACancelled: TSweepCancelled ): TArray<TGlobalAtom>;
  end;

{ TVclAtomName }

/// <summary>Reads upper-case hex digits.</summary>
/// <param name="ADigits">The digits, at most 16.</param>
/// <param name="AValue">The number.</param>
/// <returns>False when a character is not an upper-case hex digit.</returns>
function TryReadHex( const ADigits: string; out AValue: UInt64 ): Boolean;
begin
  AValue            := 0;
  for var cDigit in ADigits do
    case cDigit of
      '0'..'9':
        AValue      := ( AValue shl 4 ) or UInt64( Ord( cDigit ) - Ord( '0' ) );
      'A'..'F':
        AValue      := ( AValue shl 4 ) or UInt64( Ord( cDigit ) - Ord( 'A' ) + 10 );
    else
      Exit( False );
    end;
  Result            := ADigits <> '';
end;

/// <summary>Whether Windows can issue a number as a process or thread id.</summary>
/// <param name="AId">The number.</param>
/// <returns>True for a multiple of 4 other than 0.</returns>
function IsIssuedId( const AId: UInt64 ): Boolean;
begin
  Result            := ( AId <> 0 ) and ( AId mod 4 = 0 );
end;

class function TVclAtomName.TryParse( const AText: string; out AName: TVclAtomName ): Boolean;
var
  iId, iInstance    : UInt64;
begin
  if AText.StartsWith( cProcessPrefix ) then
  begin
    if ( Length( AText ) <> Length( cProcessPrefix ) + cIdDigits ) or
      not TryReadHex( AText.Substring( Length( cProcessPrefix ) ), iId ) or not IsIssuedId( iId ) then
      Exit( False );
    AName.Kind      := vakProcess;
    AName.Id        := Cardinal( iId );
    AName.Instance  := 0;
    Exit( True );
  end;

  if AText.StartsWith( cFmxProcessPrefix ) then
  begin
    // The thread id behind the underscore says nothing the process id does not, but must be one
    var sIds        := AText.Substring( Length( cFmxProcessPrefix ) ).Split( [ '_' ] );
    if ( Length( sIds ) <> 2 ) or ( Length( sIds[ 0 ] ) <> cIdDigits ) or ( Length( sIds[ 1 ] ) <> cIdDigits ) or
      not TryReadHex( sIds[ 1 ], iId ) or not IsIssuedId( iId ) or
      not TryReadHex( sIds[ 0 ], iId ) or not IsIssuedId( iId ) then
      Exit( False );
    AName.Kind      := vakFmxProcess;
    AName.Id        := Cardinal( iId );
    AName.Instance  := 0;
    Exit( True );
  end;

  if AText.StartsWith( cControlPrefix ) then
    AName.Kind      := vakControl
  else if AText.StartsWith( cDialogPrefix ) then
    AName.Kind      := vakDialog
  else
    Exit( False );

  // The two prefixes have the same length.  The id is the last 8 digits, the address all before it
  var sDigits       := AText.Substring( Length( cControlPrefix ) );
  var iAddressDigits := Length( sDigits ) - cIdDigits;
  if ( iAddressDigits < cIdDigits ) or ( iAddressDigits > cMaxInstanceDigits ) then
    Exit( False );
  // %.8X pads to 8 digits and no further
  if ( iAddressDigits > cIdDigits ) and sDigits.StartsWith( '0' ) then
    Exit( False );
  if not TryReadHex( sDigits.Substring( 0, iAddressDigits ), iInstance ) or
    not TryReadHex( sDigits.Substring( iAddressDigits ), iId ) then
    Exit( False );
  if ( iInstance = 0 ) or ( iInstance mod cModuleAlignment <> 0 ) or not IsIssuedId( iId ) then
    Exit( False );
  AName.Id          := Cardinal( iId );
  AName.Instance    := iInstance;
  Result            := True;
end;

{ TGlobalAtom }

class function TGlobalAtom.Make( const AAtom: Word; const AName: string; const AUsageCount: Cardinal ): TGlobalAtom;
begin
  Result.Atom       := AAtom;
  Result.Name       := AName;
  Result.UsageCount := AUsageCount;
end;

function TGlobalAtom.SameAs( const AOther: TGlobalAtom ): Boolean;
begin
  Result            := ( Atom = AOther.Atom ) and ( UsageCount = AOther.UsageCount ) and ( Name = AOther.Name );
end;

{ TThreadOwner }

class function TThreadOwner.Make( const AThreadId, AProcessId: Cardinal ): TThreadOwner;
begin
  Result.ThreadId   := AThreadId;
  Result.ProcessId  := AProcessId;
end;

{ TStaleAtomFinder }

constructor TStaleAtomFinder.Create( const ASystem: IAtomSystem );
begin
  inherited Create;
  FSystem           := ASystem;
  FAtoms            := TList<TVclAtom>.Create;
  FAtomsAfter       := TList<TVclAtom>.Create;
  FThreads          := TDictionary<Cardinal, Cardinal>.Create;
  FMainThreads      := TDictionary<Cardinal, Cardinal>.Create;
  FProcesses        := TDictionary<Cardinal, Boolean>.Create;
  FOwners           := TList<TOwner>.Create;
  FInspected        := TDictionary<Cardinal, IInspectedProcess>.Create;
  FSettled          := TDictionary<Cardinal, Boolean>.Create;
end;

destructor TStaleAtomFinder.Destroy;
begin
  FSettled.Free;
  FInspected.Free;
  FOwners.Free;
  FProcesses.Free;
  FMainThreads.Free;
  FThreads.Free;
  FAtomsAfter.Free;
  FAtoms.Free;
  inherited Destroy;
end;

procedure TStaleAtomFinder.ReadNames( const AAtoms: TList<TVclAtom>; const AFmxProcesses: TDictionary<Cardinal, Boolean> );
var
  rAtom             : TVclAtom;
  iProcess          : UInt64;
begin
  for var rEntry in FSystem.ListAtoms do
  begin
    if TVclAtomName.TryParse( rEntry.Name, rAtom.Name ) then
    begin
      rAtom.Entry   := rEntry;
      AAtoms.Add( rAtom );
    end;
    // Whatever follows the process id, so that another FireMonkey version's name makes its process an owner too
    if rEntry.Name.StartsWith( cFmxProcessPrefix ) and
      TryReadHex( rEntry.Name.Substring( Length( cFmxProcessPrefix ), cIdDigits ), iProcess ) then
      AFmxProcesses.AddOrSetValue( Cardinal( iProcess ), True );
  end;
end;

procedure TStaleAtomFinder.ReadSystem;
var
  rOwner            : TOwner;
begin
  var oFmxProcesses := TDictionary<Cardinal, Boolean>.Create;
  try
    ReadNames( FAtoms, oFmxProcesses );
    if FAtoms.Count = 0 then
      Exit;

    for var iProcess in FSystem.ListProcesses do
      FProcesses.AddOrSetValue( iProcess, True );
    if FProcesses.Count = 0 then
      Exit;
    for var rThread in FSystem.ListThreads do
    begin
      FThreads.AddOrSetValue( rThread.ThreadId, rThread.ProcessId );
      FMainThreads.TryAdd( rThread.ProcessId, rThread.ThreadId );
      // A process started between the two lists
      FProcesses.AddOrSetValue( rThread.ProcessId, True );
    end;

    for var iProcess in FProcesses.Keys do
    begin
      rOwner.ProcessId := iProcess;
      rOwner.HasVcl := FSystem.TryUsageOf( cProcessPrefix + IntToHex( iProcess, cIdDigits ), rOwner.VclCopies );
      rOwner.HasFmx := False;
      FOwners.Add( rOwner );
    end;

    // The table is read atom by atom, so the first reading can have a FireMonkey DLL's second name and not its first
    ReadNames( FAtomsAfter, oFmxProcesses );
    for var iOwner := FOwners.Count - 1 downto 0 do
    begin
      rOwner        := FOwners[ iOwner ];
      rOwner.HasFmx := oFmxProcesses.ContainsKey( rOwner.ProcessId );
      if rOwner.HasVcl or rOwner.HasFmx then
        FOwners[ iOwner ] := rOwner
      else
        FOwners.Delete( iOwner );
    end;
  finally
    oFmxProcesses.Free;
  end;
end;

function TStaleAtomFinder.Inspected( const AProcessId: Cardinal ): IInspectedProcess;
begin
  if FInspected.TryGetValue( AProcessId, Result ) then
    Exit;
  if not FSystem.TryInspect( AProcessId, Result ) then
    Result          := nil;
  FInspected.Add( AProcessId, Result );
end;

function TStaleAtomFinder.TryOnlyControlAtom( const AAtoms: TList<TVclAtom>; const AThreadId: Cardinal;
  out AEntry: TGlobalAtom ): Boolean;
begin
  var iFound        := 0;
  for var rAtom in AAtoms do
    if ( rAtom.Name.Kind = vakControl ) and ( rAtom.Name.Id = AThreadId ) then
    begin
      AEntry        := rAtom.Entry;
      Inc( iFound );
    end;
  Result            := ( iFound = 1 ) and ( AEntry.UsageCount = 1 );
end;

function TStaleAtomFinder.IsSettledUninspected( const AOwner: TOwner ): Boolean;
var
  iMainThread       : Cardinal;
  rBefore, rAfter   : TGlobalAtom;
begin
  if FSettled.TryGetValue( AOwner.ProcessId, Result ) then
    Exit;
  Result            := not AOwner.HasFmx and ( AOwner.VclCopies = 1 ) and
    FMainThreads.TryGetValue( AOwner.ProcessId, iMainThread ) and
    TryOnlyControlAtom( FAtoms, iMainThread, rBefore ) and TryOnlyControlAtom( FAtomsAfter, iMainThread, rAfter ) and
    rBefore.SameAs( rAfter );
  FSettled.Add( AOwner.ProcessId, Result );
end;

function TStaleAtomFinder.IsProgramOnMainThread( const AProcessId: Cardinal; const AProgramBase: UInt64 ): Boolean;
var
  iMainThread       : Cardinal;
begin
  Result            := False;
  if FMainThreads.TryGetValue( AProcessId, iMainThread ) then
    for var rAtom in FAtoms do
      if ( rAtom.Name.Kind = vakControl ) and ( rAtom.Name.Id = iMainThread ) and ( rAtom.Name.Instance = AProgramBase ) then
        Exit( True );
end;

function TStaleAtomFinder.CanBeFromEndedThread( const AOwner: TOwner; const AName: TVclAtomName ): Boolean;
begin
  // FireMonkey has no WndProcPtr
  if ( AName.Kind = vakDialog ) and not AOwner.HasVcl then
    Exit( False );
  var intfProcess   := Inspected( AOwner.ProcessId );
  if intfProcess = nil then
    Exit( not IsSettledUninspected( AOwner ) );
  if intfProcess.IsFree( AName.Instance ) then
    Exit( False );
  Result            := ( AName.Instance <> intfProcess.ProgramBase ) or
    not IsProgramOnMainThread( AOwner.ProcessId, AName.Instance );
end;

function TStaleAtomFinder.IsStale( const AName: TVclAtomName ): Boolean;
var
  iThreadOwner      : Cardinal;
begin
  if AName.Kind in [ vakProcess, vakFmxProcess ] then
    Exit( not FProcesses.ContainsKey( AName.Id ) );

  // The thread id is in use: by the program itself, or by another one since
  if FThreads.TryGetValue( AName.Id, iThreadOwner ) then
  begin
    var intfProcess := Inspected( iThreadOwner );
    if ( intfProcess = nil ) or not intfProcess.IsFree( AName.Instance ) then
      Exit( False );
  end;

  for var rOwner in FOwners do
    if CanBeFromEndedThread( rOwner, AName ) then
      Exit( False );
  Result            := True;
end;

/// <summary>Whether a sweep is to end now.</summary>
/// <param name="ACancelled">What to ask, or nil.</param>
/// <returns>True to end it.</returns>
function IsCancelled( const ACancelled: TSweepCancelled ): Boolean;
begin
  Result            := Assigned( ACancelled ) and ACancelled( );
end;

function TStaleAtomFinder.Find( const ACancelled: TSweepCancelled ): TArray<TGlobalAtom>;
begin
  Result            := nil;
  ReadSystem;
  // No facts, no deletions
  if ( FProcesses.Count = 0 ) or ( FThreads.Count = 0 ) then
    Exit;
  // Unknown references cannot be given back exactly, so such an entry stays
  for var rAtom in FAtoms do
  begin
    if IsCancelled( ACancelled ) then
      Exit( nil );
    if ( rAtom.Entry.UsageCount > 0 ) and IsStale( rAtom.Name ) then
      Result        := Result + [ rAtom.Entry ];
  end;
end;

function FindStaleVclAtoms( const ASystem: IAtomSystem; const ACancelled: TSweepCancelled ): TArray<TGlobalAtom>;
begin
  var oFinder       := TStaleAtomFinder.Create( ASystem );
  try
    Result          := oFinder.Find( ACancelled );
  finally
    oFinder.Free;
  end;
end;

function SweepStaleVclAtoms( const ASystem: IAtomSystem; const ACancelled: TSweepCancelled ): Cardinal;
begin
  Result            := 0;
  var aFirst        := FindStaleVclAtoms( ASystem, ACancelled );
  if Length( aFirst ) = 0 then
    Exit;
  // A second, fresh reading: a process can have started, or loaded or unloaded a DLL, between two of the lists
  for var rAgain in FindStaleVclAtoms( ASystem, ACancelled ) do
  begin
    if IsCancelled( ACancelled ) then
      Exit;
    for var rFirst in aFirst do
      if rAgain.SameAs( rFirst ) then
      begin
        Inc( Result, ASystem.ReleaseAtom( rAgain ) );
        Break;
      end;
  end;
end;

end.
