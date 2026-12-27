{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* After TetzkatLipHoka's VclAtomSweep.pas ( DDevExtensions fork, commit      *}
{* 8866a6e ).                                                                 *}
{*                                                                            *}
{******************************************************************************}

unit VclAtomSweep;

/// <summary>
/// Runs the atom sweep of <see cref="VclAtomSweepCore"/> on this machine: the global atom table, the Toolhelp snapshots and
/// the processes' memory behind <c>IAtomSystem</c>, one sweep at a time per Windows session, and the background thread that
/// repeats it.  Free of the IDE, so it can be tested outside it.
/// </summary>

interface

uses
  System.Classes, System.SyncObjs, System.SysUtils, VclAtomSweepCore;

type
  /// <summary>The waits of <see cref="TAtomSweepThread"/>, in milliseconds.</summary>
  TAtomSweepTimes = record
    /// <summary>From the thread's start to the first sweep.</summary>
    First: Cardinal;
    /// <summary>From a request to the sweep it asks for.</summary>
    Requested: Cardinal;
    /// <summary>From one sweep to the next when nothing asks for one.</summary>
    Interval: Cardinal;
    /// <summary>The waits the IDE uses.</summary>
    /// <returns>30 seconds, 1.5 seconds, 5 minutes.</returns>
    class function Defaults: TAtomSweepTimes; static;
  end;

  /// <summary>Sweeps in the background, at lowest priority: after a first wait, then at an interval, and soon after each
  /// request.  Freeing it ends it at once, or as soon as the sweep it is in asks <c>TThread.CheckTerminated</c>.</summary>
  TAtomSweepThread = class( TThread )
  private
    /// <summary>Wakes the thread for a request or its end.</summary>
    FWake: TEvent;
    /// <summary>One sweep.</summary>
    FSweep: TProc;
    /// <summary>The waits.</summary>
    FTimes: TAtomSweepTimes;
  protected
    /// <summary>Waits and sweeps until it is terminated.</summary>
    procedure Execute; override;
    /// <summary>Wakes the thread, so it sees that it is terminated.</summary>
    procedure TerminatedSet; override;
  public
    /// <summary>Starts the thread.</summary>
    /// <param name="ASweep">One sweep, run on this thread.  An exception it raises is written to the debug output and the
    /// next sweep tries again: the thread would otherwise end, and nothing be swept until the IDE is started anew.</param>
    /// <param name="ATimes">The waits.</param>
    constructor Create( const ASweep: TProc; const ATimes: TAtomSweepTimes );
    /// <summary>Ends the thread and waits for it, without running the calls queued for the main thread.</summary>
    destructor Destroy; override;
    /// <summary>Asks for a sweep soon.  Requests made before it runs share it.  Any thread may call it.</summary>
    procedure RequestSweep;
  end;

/// <summary>The real table and the real processes.</summary>
/// <returns>The system to hand to <c>FindStaleVclAtoms</c> or <c>SweepStaleVclAtoms</c>.</returns>
function WindowsAtomSystem: IAtomSystem;

/// <summary>Sweeps the real table, unless another IDE of this Windows session is doing so.</summary>
/// <param name="ACancelled">Asked between two entries whether to end the sweep there.</param>
/// <exception cref="System.SysUtils.EOSError">Windows refused something it needs to know; what is left is judged again at the next sweep.</exception>
procedure SweepWindowsAtoms( const ACancelled: TSweepCancelled );

implementation

uses
  Winapi.Windows, Winapi.TlHelp32, System.Math;

const
  cFirstGlobalAtom  = $C000;
  cLastGlobalAtom   = $FFFF;
  /// <summary>The longest name an atom can have.</summary>
  cMaxAtomName      = 255;
  /// <summary>4 GB: no 32-bit program has a module there.</summary>
  cEndOf32Bit       = UInt64( $100000000 );
  /// <summary>STATUS_INVALID_HANDLE: the table has no such atom.</summary>
  cNoSuchAtom       = LongInt( $C0000008 );
  /// <summary>Held during a sweep.  Two sweeps of one table could otherwise delete an atom just given to another name.</summary>
  cSweepMutex       = 'Local\DDevExtensions.VclAtomSweep';

type
  /// <summary>ATOM_BASIC_INFORMATION: what <c>GlobalGetAtomName</c> reads too, with the reference count it leaves out.</summary>
  TAtomBasicInformation = record
    case Integer of
      0: ( UsageCount: Word;
        Flags: Word;
        /// <summary>In bytes.</summary>
        NameLength: Word;
        Name: array[ 0..cMaxAtomName ] of Char );
      // Windows refuses a buffer that is not aligned to 4 bytes
      1: ( Alignment: Cardinal );
  end;

  /// <summary>A process kept open while it is judged, so its id cannot pass to another one meanwhile.</summary>
  TWindowsProcess = class( TInterfacedObject, IInspectedProcess )
  private
    FHandle: THandle;
    FIs32Bit: Boolean;
    FProgramBase: UInt64;
  public
    /// <summary>Takes the handle over.</summary>
    constructor Create( const AHandle: THandle; const AIs32Bit: Boolean; const AProgramBase: UInt64 );
    destructor Destroy; override;
    function ProgramBase: UInt64;
    function IsFree( const AAddress: UInt64 ): Boolean;
  end;

  TWindowsAtomSystem = class( TInterfacedObject, IAtomSystem )
  private
    /// <summary>Reads one entry; False when there is none.</summary>
    /// <exception cref="System.SysUtils.EOSError">Windows refused: without names and references nothing can be judged.</exception>
    class function TryReadAtom( const AAtom: Word; out AEntry: TGlobalAtom ): Boolean; static;
  public
    function ListAtoms: TArray<TGlobalAtom>;
    function TryUsageOf( const AName: string; out AUsageCount: Cardinal ): Boolean;
    function ListProcesses: TArray<Cardinal>;
    function ListThreads: TArray<TThreadOwner>;
    function TryInspect( const AProcessId: Cardinal; out AProcess: IInspectedProcess ): Boolean;
    function ReleaseAtom( const AAtom: TGlobalAtom ): Cardinal;
  end;

function NtQueryInformationAtom( AAtom: ATOM; AInformationClass: Integer; out AInformation: TAtomBasicInformation;
  ALength: ULONG; AReturnLength: PULONG ): LongInt; stdcall; external 'ntdll.dll';

// Not Winapi.PsAPI's: that unit fills its function pointers at the first call, which is not safe from a second thread
function K32EnumProcessModules( AProcess: THandle; AModules: PHMODULE; ASize: DWORD; out ANeeded: DWORD ): BOOL; stdcall;
  external kernel32;

function WindowsAtomSystem: IAtomSystem;
begin
  Result            := TWindowsAtomSystem.Create;
end;

procedure SweepWindowsAtoms( const ACancelled: TSweepCancelled );
begin
  var hMutex        := CreateMutex( nil, False, cSweepMutex );
  if hMutex = 0 then
  begin
    // An elevated IDE is sweeping: it made the mutex, and only for its own kind
    if GetLastError = ERROR_ACCESS_DENIED then
      Exit;
    RaiseLastOSError;
  end;
  try
    case WaitForSingleObject( hMutex, 0 ) of
      WAIT_OBJECT_0, WAIT_ABANDONED:
        try
          SweepStaleVclAtoms( WindowsAtomSystem, ACancelled );
        finally
          ReleaseMutex( hMutex );
        end;
      WAIT_TIMEOUT:
        ; // another IDE is sweeping
    else
      RaiseLastOSError;
    end;
  finally
    CloseHandle( hMutex );
  end;
end;

{ TWindowsProcess }

constructor TWindowsProcess.Create( const AHandle: THandle; const AIs32Bit: Boolean; const AProgramBase: UInt64 );
begin
  inherited Create;
  FHandle           := AHandle;
  FIs32Bit          := AIs32Bit;
  FProgramBase      := AProgramBase;
end;

destructor TWindowsProcess.Destroy;
begin
  CloseHandle( FHandle );
  inherited Destroy;
end;

function TWindowsProcess.ProgramBase: UInt64;
begin
  Result            := FProgramBase;
end;

function TWindowsProcess.IsFree( const AAddress: UInt64 ): Boolean;
var
  rMemory           : TMemoryBasicInformation;
begin
  // Settled without asking: a 32-bit build, which gets here with 32-bit programs only, would cut the address to 32 bits and
  // ask about another one
  if FIs32Bit and ( AAddress >= cEndOf32Bit ) then
    Exit( True );
  Result            := ( VirtualQueryEx( FHandle, Pointer( NativeUInt( AAddress ) ), rMemory, SizeOf( rMemory ) ) <> 0 ) and
    ( rMemory.State = MEM_FREE );
end;

{ TWindowsAtomSystem }

class function TWindowsAtomSystem.TryReadAtom( const AAtom: Word; out AEntry: TGlobalAtom ): Boolean;
var
  rInformation      : TAtomBasicInformation;
begin
  var iStatus       := NtQueryInformationAtom( AAtom, 0, rInformation, SizeOf( rInformation ), nil );
  if iStatus = cNoSuchAtom then
    Exit( False );
  if iStatus <> 0 then
    raise EOSError.CreateFmt( 'Global atom %.4x cannot be read ( status %.8x )', [ AAtom, iStatus ] );
  AEntry.Atom       := AAtom;
  AEntry.UsageCount := rInformation.UsageCount;
  SetString( AEntry.Name, PChar( @rInformation.Name[ 0 ] ), rInformation.NameLength div SizeOf( Char ) );
  Result            := True;
end;

function TWindowsAtomSystem.ListAtoms: TArray<TGlobalAtom>;
var
  rEntry            : TGlobalAtom;
begin
  Result            := nil;
  for var iAtom := cFirstGlobalAtom to cLastGlobalAtom do
    if TryReadAtom( Word( iAtom ), rEntry ) then
      Result        := Result + [ rEntry ];
end;

function TWindowsAtomSystem.TryUsageOf( const AName: string; out AUsageCount: Cardinal ): Boolean;
var
  rEntry            : TGlobalAtom;
begin
  AUsageCount       := 0;
  var iAtom         := GlobalFindAtom( PChar( AName ) );
  Result            := iAtom <> 0;
  if Result and TryReadAtom( iAtom, rEntry ) and ( rEntry.Name = AName ) then
    AUsageCount     := rEntry.UsageCount;
end;

function TWindowsAtomSystem.ListProcesses: TArray<Cardinal>;
var
  rEntry            : TProcessEntry32;
begin
  Result            := nil;
  var hSnapshot     := CreateToolhelp32Snapshot( TH32CS_SNAPPROCESS, 0 );
  if hSnapshot = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    rEntry.dwSize   := SizeOf( rEntry );
    var bMore       := Process32First( hSnapshot, rEntry );
    while bMore do
    begin
      Result        := Result + [ rEntry.th32ProcessID ];
      bMore         := Process32Next( hSnapshot, rEntry );
    end;
    // A list cut short would make a living process look dead
    if GetLastError <> ERROR_NO_MORE_FILES then
      RaiseLastOSError;
  finally
    CloseHandle( hSnapshot );
  end;
end;

function TWindowsAtomSystem.ListThreads: TArray<TThreadOwner>;
var
  rEntry            : TThreadEntry32;
begin
  Result            := nil;
  var hSnapshot     := CreateToolhelp32Snapshot( TH32CS_SNAPTHREAD, 0 );
  if hSnapshot = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    // Thousands of them: grown in steps
    var iCount      := 0;
    rEntry.dwSize   := SizeOf( rEntry );
    var bMore       := Thread32First( hSnapshot, rEntry );
    while bMore do
    begin
      if iCount = Length( Result ) then
        SetLength( Result, iCount * 2 + 1024 );
      Result[ iCount ] := TThreadOwner.Make( rEntry.th32ThreadID, rEntry.th32OwnerProcessID );
      Inc( iCount );
      bMore         := Thread32Next( hSnapshot, rEntry );
    end;
    if GetLastError <> ERROR_NO_MORE_FILES then
      RaiseLastOSError;
    SetLength( Result, iCount );
  finally
    CloseHandle( hSnapshot );
  end;
end;

function TWindowsAtomSystem.TryInspect( const AProcessId: Cardinal; out AProcess: IInspectedProcess ): Boolean;
var
  bThis32Bit, b32Bit : BOOL;
  hProgram          : HMODULE;
  iNeeded           : DWORD;
begin
  AProcess          := nil;
  var hProcess      := OpenProcess( PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, AProcessId );
  if hProcess = 0 then
    Exit( False );
  try
    // A 32-bit build on 64-bit Windows cannot look into a 64-bit program; on 32-bit Windows every program is 32-bit
    bThis32Bit      := False;
    b32Bit          := False;
    if not IsWow64Process( GetCurrentProcess, bThis32Bit ) or not IsWow64Process( hProcess, b32Bit ) or
      ( bThis32Bit and not b32Bit ) then
      Exit( False );
    // The first module is the program itself.  Fails while the process is only starting
    if not K32EnumProcessModules( hProcess, @hProgram, SizeOf( hProgram ), iNeeded ) or ( iNeeded < SizeOf( hProgram ) ) then
      Exit( False );
    AProcess        := TWindowsProcess.Create( hProcess, b32Bit{$IFDEF CPUX86} or not bThis32Bit{$ENDIF}, UInt64( hProgram ) );
    hProcess        := 0;
    Result          := True;
  finally
    if hProcess <> 0 then
      CloseHandle( hProcess );
  end;
end;

function TWindowsAtomSystem.ReleaseAtom( const AAtom: TGlobalAtom ): Cardinal;
var
  rNow              : TGlobalAtom;
begin
  Result            := 0;
  // Only the references it was judged with: a program starting now with the same ids adds one more, which stays
  while ( Result < AAtom.UsageCount ) and TryReadAtom( AAtom.Atom, rNow ) and ( rNow.Name = AAtom.Name ) do
  begin
    if GlobalDeleteAtom( AAtom.Atom ) <> 0 then
      Exit;
    Inc( Result );
  end;
end;

{ TAtomSweepTimes }

class function TAtomSweepTimes.Defaults: TAtomSweepTimes;
begin
  // The first sweep waits for the IDE's own start-up work.  A request follows a debugged program's end, whose threads
  // need a moment to go.  The interval is for programs killed outside the debugger ( test runs ): one killed every
  // second leaves some 900 entries in 5 minutes, a twentieth of the table
  Result.First      := 30 * 1000;
  Result.Requested  := 1500;
  Result.Interval   := 5 * 60 * 1000;
end;

{ TAtomSweepThread }

constructor TAtomSweepThread.Create( const ASweep: TProc; const ATimes: TAtomSweepTimes );
begin
  FWake             := TEvent.Create( nil, False, False, '' );
  FSweep            := ASweep;
  FTimes            := ATimes;
  inherited Create( False );
  Priority          := tpLowest;
end;

destructor TAtomSweepThread.Destroy;
begin
  // Waited for here: TThread's own wait runs every call queued for the main thread.  At the IDE's close one can lead into
  // a package already unloaded ( the Welcome page's GetIt feed leaves one ).  With the thread ended it does not wait.
  if Started then
  begin
    Terminate;
    WaitForSingleObject( Handle, INFINITE );
  end;
  inherited Destroy;
  FWake.Free;
end;

procedure TAtomSweepThread.TerminatedSet;
begin
  inherited TerminatedSet;
  FWake.SetEvent;
end;

procedure TAtomSweepThread.RequestSweep;
begin
  FWake.SetEvent;
end;

procedure TAtomSweepThread.Execute;
begin
  NameThreadForDebugging( 'DDevExtensions atom sweep' );
  var iDue          : UInt64 := GetTickCount64 + FTimes.First;
  while not Terminated do
  begin
    var iNow        : UInt64 := GetTickCount64;
    if iNow < iDue then
    begin
      // Never later than already due, so programs ending one after another cannot put the sweep off for ever
      if FWake.WaitFor( Cardinal( iDue - iNow ) ) = wrSignaled then
        iDue        := Min( iDue, GetTickCount64 + FTimes.Requested );
      Continue;
    end;
    try
      FSweep( );
    except
      on E: Exception do
        OutputDebugString( PChar( 'DDevExtensions: the atom sweep could not run: ' + E.ClassName + ': ' + E.Message ) );
    end;
    iDue            := GetTickCount64 + FTimes.Interval;
  end;
end;

end.
