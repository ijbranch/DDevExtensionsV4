{******************************************************************************}
{*                                                                            *}
{* (C) 2006-2013 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit Hooking;

/// <summary>
/// Low-level x86/x64 code patching primitives used to redirect, hook and unhook procedure calls
/// in-process. Provides VMT manipulation, relative call/jump rewriting, WinAPI hot-patch
/// detection and a small disassembler used to compute trampoline sizes. Range and overflow checks are
/// disabled throughout because this unit performs deliberate pointer arithmetic with Integer overflows.
/// </summary>

// Don't ever activate them here. This unit depends on pointer arithmetic with Integer overflows.
{$RANGECHECKS OFF}
{$OVERFLOWCHECKS OFF}

interface

uses
  Winapi.Windows, System.SysUtils;

type
{$IF not declared(SIZE_T)}
  /// <summary>Fallback declaration of SIZE_T for older Delphi versions where Windows.pas omits it.</summary>
  SIZE_T = DWORD;
{$IFEND}

  /// <summary>A function cannot be hooked: its code is not of a kind that can be moved, or the call was wrong.</summary>
  EHookError = class( Exception );

  /// <summary>Five-byte "JMP rel32" instruction layout used to redirect a function entry point.</summary>
  TXRedirCode = packed record
    /// <summary>Opcode byte; always $E9 for an unconditional rel32 jump.</summary>
    Jump: Byte;
    /// <summary>Signed 32-bit relative displacement to the new target.</summary>
    Offset: Integer;
  end;

  /// <summary>
  /// Saved state for a code redirection. RealProc points at the patched function; Code holds the
  /// overwritten bytes so the original prologue can be restored. Count is a redirection ref-count
  /// allowing nested CodeRedirect/CodeRestore calls.
  /// </summary>
  TRedirectCode = packed record
    /// <summary>Address of the original function whose prologue was patched.</summary>
    RealProc: Pointer;
    /// <summary>Reference count tracking nested redirections.</summary>
    Count: Integer;
    /// <summary>The jump CodeRedirect wrote: RemoveCodeRedirect only takes out a patch that is still ours.</summary>
    Jump: TXRedirCode;
    /// <summary>RemoveCodeRedirect was called but had to leave the patch in: the next CodeRedirect takes it over
    /// instead of nesting on it.</summary>
    Released: Boolean;
    /// <summary>CodeRestore took another expert's patch out along with our jump: the next CodeRedirect puts it back.</summary>
    Suspended: Boolean;
    /// <summary>The first eight bytes of the function with that patch in place; only read while Suspended.</summary>
    Foreign: Int64;
    case Byte of
      /// <summary>The original five bytes captured as a TXRedirCode record.</summary>
      0: ( Code: TXRedirCode );
      /// <summary>Convenience 8-byte view used to copy Code as a single Int64.</summary>
      1: ( Code2: Int64 );
  end;

  /// <summary>
  /// Saved state for a full-replacement entry-point hook - one whose replacement function calls
  /// the original only between SuspendFullReplaceHook and ResumeFullReplaceHook, or never. Platform-neutral
  /// wrapper: on Win32 it carries the classic
  /// TRedirectCode (5-byte JMP rel32); on Win64 it carries the 14 original bytes overwritten by a
  /// 14-byte absolute indirect jump. See InstallFullReplaceHook for why the no-chain-back
  /// restriction makes this safe on x64 where the general CodeRedirect is not.
  /// </summary>
  TFullReplaceHook = record
{$IFDEF CPUX64}
    /// <summary>Address whose entry bytes were overwritten (nil when not installed).</summary>
    RealProc: Pointer;
    /// <summary>The 14 original bytes, restored verbatim by RemoveFullReplaceHook.</summary>
    OrgBytes: array[ 0..13 ] of Byte;
    /// <summary>The 14 bytes written over them: the hook is only removed while they are still there.</summary>
    JumpBytes: array[ 0..13 ] of Byte;
    /// <summary>What was at the entry when it was suspended: our jump, or another expert's patch on top of it.  Only read
    /// while Suspended.</summary>
    EntryBytes: array[ 0..13 ] of Byte;
    /// <summary>RemoveFullReplaceHook had to leave the jump in, under another expert's patch: it goes at the end of the
    /// first suspension that finds that patch gone.</summary>
    Released: Boolean;
{$ELSE}
    /// <summary>Underlying Win32 redirection state (delegates to CodeRedirect/RemoveCodeRedirect).</summary>
    Redir: TRedirectCode;
{$ENDIF CPUX64}
    /// <summary>SuspendFullReplaceHook put the original function back for a call of it.</summary>
    Suspended: Boolean;
  end;

/// <summary>Patches the first five bytes of Proc to JMP NewProc and stores the original bytes in Data.</summary>
/// <remarks>
/// On Win64 this is a no-op: the 5-byte JMP rel32 rewrite is not portable to x64
/// (rel32 may be out of range and the prologue layout / SEH unwind info would be
/// invalidated). Data is zeroed (RealProc=nil, Count=0) so a paired CodeRestore
/// becomes harmless.
/// </remarks>
/// <param name="Proc">Function to redirect.</param>
/// <param name="NewProc">Replacement function.</param>
/// <param name="Data">Saved prologue and ref-count.  Must be zero-initialised before the first
/// call (a global or a field is; a local record must be cleared): a non-zero Count means "already
/// redirected" and only increments it.</param>
procedure CodeRedirect( Proc: Pointer; NewProc: Pointer; var Data: TRedirectCode ); overload;
/// <summary>Convenience overload of CodeRedirect that returns the redirection record by value.</summary>
/// <param name="Proc">Function to redirect.</param>
/// <param name="NewProc">Replacement function.</param>
/// <returns>Redirection record holding the saved prologue.</returns>
function CodeRedirect( Proc: Pointer; NewProc: Pointer ): TRedirectCode; overload;
/// <summary>
/// Restores the original prologue captured in Data, decrementing the redirection ref-count.  A
/// call with Count already 0 (never redirected, or restored already) does nothing.
/// For a hook that suspends itself to call the original: the original runs even when another expert
/// has patched the function since.  That patch is remembered, and the CodeRedirect that ends the
/// suspension puts it back; its way to our hook is the jump it was written over.  To take a hook out
/// for good, call RemoveCodeRedirect.
/// </summary>
/// <param name="Data">State previously populated by CodeRedirect.</param>
/// <exception cref="System.SysUtils.EOSError">The original could not be put back; the redirection still counts as in place.
/// Going on to call the original would lead to the replacement again, without end.</exception>
procedure CodeRestore( var Data: TRedirectCode );
/// <summary>
/// Takes the redirection out for good, however often it was nested, but only while the jump at the
/// function is still ours.  When another expert has patched the function since, writing our saved
/// bytes would destroy its hook: the redirection is then left in place and logged, and Data still
/// says it is installed, so a later call can try again, and a later CodeRedirect takes it over.  This DLL then
/// stays loaded until the process ends ( <c>ModulePin</c> ), because the other hook may still call ours.
/// Does nothing when Count is 0.
/// </summary>
/// <param name="Data">State previously populated by CodeRedirect.</param>
procedure RemoveCodeRedirect( var Data: TRedirectCode );

/// <summary>Re-applies a redirection that UnhookFunction suspended.</summary>
/// <param name="NewProc">The replacement function.  It only takes effect while the redirection is out ( Data.Count = 0 );
/// one that is still in place keeps the function it was made with, and is only counted.</param>
/// <param name="Data">Existing redirection state for the original function.</param>
procedure RehookFunction( NewProc: Pointer; var Data: TRedirectCode );
/// <summary>Looks up SymbolName via GetProcAddress on ModuleHandle and redirects it to NewProc.</summary>
/// <param name="ModuleHandle">Loaded module handle.</param>
/// <param name="SymbolName">Exported symbol name.</param>
/// <param name="NewProc">Replacement function.</param>
/// <param name="Data">Redirection state; must be zero-initialised before the first call.</param>
procedure HookFunction( ModuleHandle: THandle; const SymbolName: string; NewProc: Pointer; var Data: TRedirectCode ); overload;
/// <summary>Looks up SymbolName in ModuleName via GetProcAddress and redirects it to NewProc.</summary>
/// <param name="ModuleName">DLL/module name.</param>
/// <param name="SymbolName">Exported symbol name.</param>
/// <param name="NewProc">Replacement function.</param>
/// <param name="Data">Redirection state; must be zero-initialised before the first call.</param>
procedure HookFunction( const ModuleName, SymbolName: string; NewProc: Pointer; var Data: TRedirectCode ); overload;
/// <summary>Restores the prologue captured by HookFunction.</summary>
/// <param name="Data">Existing redirection state.</param>
/// <exception cref="System.SysUtils.EOSError">As for <see cref="CodeRestore"/>.</exception>
procedure UnhookFunction( var Data: TRedirectCode );

/// <summary>
/// Installs an entry-point redirect from Proc to NewProc for a full-replacement hook (NewProc may
/// call Proc only while the hook is suspended, see SuspendFullReplaceHook). On Win32 this delegates to CodeRedirect. On Win64 it overwrites the
/// first 14 bytes of Proc with an absolute indirect jump (FF 25 00000000 + 8-byte target), which -
/// unlike the general CodeRedirect, a deliberate no-op on x64 - is safe here precisely because the
/// original body is never executed while it is in place: control transfers with JMP (not CALL), so Proc never appears on
/// a call stack and its unwind metadata is irrelevant, and no prologue is relocated or re-run. Use
/// ONLY for hooks that fully replace the target, or suspend the hook to call it; a hook that calls the
/// original while installed needs a real trampoline.
/// </summary>
/// <param name="Proc">Function to redirect (its entry is overwritten).</param>
/// <param name="NewProc">Replacement function; must not call Proc unless the hook is suspended.</param>
/// <param name="Hook">Receives the saved state needed to revert the redirect.  A second install on
/// a Hook that is still installed does nothing, so it can never capture the already-patched bytes
/// as the "original" ones.</param>
/// <returns>True when Proc now leads to a replacement; False when it could not be patched ( or is nil ), which leaves
/// everything as it was.</returns>
function InstallFullReplaceHook( Proc, NewProc: Pointer; var Hook: TFullReplaceHook ): Boolean;
/// <summary>Reverts a redirect installed by InstallFullReplaceHook, restoring the original entry bytes,
/// under the same condition as RemoveCodeRedirect: only while our jump is still there.</summary>
/// <param name="Hook">State previously populated by InstallFullReplaceHook.</param>
procedure RemoveFullReplaceHook( var Hook: TFullReplaceHook );
/// <summary>Puts the original function back for as long as the replacement calls it.  The original runs even when another
/// expert has patched the function since; that patch is remembered.  Does nothing when the hook is not installed, or is
/// suspended already.  Always pair it with ResumeFullReplaceHook in a try..finally.</summary>
/// <remarks>Main thread only: while the hook is suspended every caller reaches the original.</remarks>
/// <param name="Hook">State previously populated by InstallFullReplaceHook.</param>
/// <exception cref="System.SysUtils.EOSError">Raised when the original could not be put back: calling it would lead
/// to the replacement again, without end.</exception>
procedure SuspendFullReplaceHook( var Hook: TFullReplaceHook );
/// <summary>Ends the suspension: what SuspendFullReplaceHook found at the function goes back, our jump or the patch on top of
/// it.  A hook removed while it was suspended stays out.  When a new patch of someone else is there, Win64 leaves it and our
/// hook counts as removed; Win32 puts our jump on top, and takes that patch for the original.</summary>
/// <param name="Proc">The function given to InstallFullReplaceHook.</param>
/// <param name="NewProc">The replacement given to InstallFullReplaceHook.</param>
/// <param name="Hook">State previously populated by InstallFullReplaceHook.</param>
procedure ResumeFullReplaceHook( Proc, NewProc: Pointer; var Hook: TFullReplaceHook );

/// <summary>Resolves an indirect "JMP [rel]" thunk (such as an import-table stub) to the underlying function.</summary>
/// <param name="Proc">Possibly thunked address.</param>
/// <returns>The resolved function address, or Proc if it is not a thunk.</returns>
function GetActualAddr( Proc: Pointer ): Pointer; //inline;
/// <summary>Replaces every VMT slot of AClass that points at OldProc (or a thunk to it) with NewProc.</summary>
/// <param name="AClass">Class whose VMT is patched.</param>
/// <param name="OldProc">Original method address.</param>
/// <param name="NewProc">Replacement method address.</param>
/// <returns>True when a slot was patched.</returns>
function ReplaceVmtField( AClass: TClass; OldProc, NewProc: Pointer ): Boolean;
/// <summary>Returns the number of virtual method slots in the VMT of AClass.</summary>
/// <param name="AClass">Class to inspect.</param>
/// <returns>Slot count.</returns>
function GetVirtualMethodCount( AClass: TClass ): Integer;
/// <summary>Reads the address of one virtual method from the VMT.</summary>
/// <param name="AClass">Owning class.</param>
/// <param name="Index">Zero-based slot number, below <see cref="GetVirtualMethodCount"/>; not a byte offset.</param>
/// <returns>Method address.</returns>
function GetVirtualMethod( AClass: TClass; const Index: Integer ): Pointer;
/// <summary>
/// Scans executable memory starting at Start for a byte pattern and returns the matching address.
/// Bytes entries equal to -1 act as wildcards. Note: FindMethodPtr does not call GetActualAddr.
/// </summary>
/// <param name="Start">First address to scan.</param>
/// <param name="Bytes">Pattern (entries set to -1 match any byte).</param>
/// <param name="MaxOffset">Optional limit on scan distance from Start (0 means unlimited within the region).</param>
/// <returns>Matching address, or nil when no match is found.</returns>
function FindMethodPtr( Start: Pointer; const Bytes: array of SmallInt; MaxOffset: Integer = 0 ): Pointer; overload;
/// <summary>Convenience overload that accepts a module handle as the start address.</summary>
/// <param name="Start">Module handle treated as the start address.</param>
/// <param name="Bytes">Pattern (entries set to -1 match any byte).</param>
/// <param name="MaxOffset">Optional limit on scan distance from Start.</param>
/// <returns>Matching address, or nil when no match is found.</returns>
function FindMethodPtr( Start: THandle; const Bytes: array of SmallInt; MaxOffset: Integer = 0 ): Pointer; overload;
type
  /// <summary>Pointer to a TOffsetTable.</summary>
  POffsetTable = ^TOffsetTable;
  /// <summary>Collects the addresses of relative offset fields encountered while disassembling a function prologue.</summary>
  TOffsetTable = record
  public
    /// <summary>Captured pointers to the rel32 fields that need fix-up when relocating code.</summary>
    Offsets: array of PInteger;
    /// <summary>Appends a captured offset pointer to the table.</summary>
    /// <param name="P">Pointer to the rel32 field within the relocated code.</param>
    procedure Add( P: PInteger );
  end;

/// <summary>
/// Walks a function prologue starting at CodePtr and returns the smallest number of complete
/// instruction bytes that totals at least RequiredSize. When OffsetTable is non-nil any rel32
/// call/jump fields encountered are recorded for later fix-up.
/// </summary>
/// <param name="CodePtr">Start of the prologue to disassemble.</param>
/// <param name="RequiredSize">Minimum number of bytes required.</param>
/// <param name="OffsetTable">Optional collector for rel32 offset pointers.</param>
/// <returns>Number of bytes covered by full instructions.</returns>
/// <exception cref="EHookError">Raised when an unsupported instruction or a debug breakpoint is encountered.</exception>
function GetStartCodeSize( CodePtr: Pointer; RequiredSize: Integer; OffsetTable: POffsetTable = nil ): Integer;
/// <summary>Allocates an executable trampoline that calls the original prologue of Proc followed by a JMP back into Proc.</summary>
/// <param name="Proc">Function whose original behaviour must remain callable.</param>
/// <returns>Address of the generated trampoline.</returns>
/// <remarks>
/// Main thread only: the trampoline block it carves from is shared and unlocked.  A function whose
/// bytes are unchanged gets the trampoline made for it before, so switching a feature off and on
/// does not use up memory.
/// </remarks>
/// <exception cref="EHookError">Raised when called from another thread, when Proc is nil, or when its prologue
/// cannot be relocated.</exception>
function CreateOrgCallMethodPtr( Proc: Pointer ): Pointer;
/// <summary>Redirects OrgProc to NewProc and returns a trampoline that still invokes the original implementation.</summary>
/// <remarks>
/// On Win64 this is a no-op: the x86 5-byte JMP rel32 rewrite is not portable to x64
/// (rel32 may be out of range and overwriting an x64 function prologue breaks the ABI
/// unwind/SEH info). The function silently returns <c>nil</c> on Win64; callers should
/// treat that as "feature inactive" rather than fatal.
/// </remarks>
/// <param name="OrgProc">Function to redirect.</param>
/// <param name="NewProc">Replacement function.</param>
/// <returns>Trampoline that calls the original OrgProc, or <c>nil</c> on Win64.  While an earlier redirection is still
/// there ( see RedirectOrg ) it is that one's trampoline.</returns>
/// <exception cref="EHookError">Raised on Win32 when called from another thread, or when the prologue of OrgProc cannot
/// be relocated.</exception>
function RedirectOrgCall( OrgProc, NewProc: Pointer ): Pointer;
/// <summary>Restores the prologue of OrgProc using the bytes captured in OrgCall, undoing RedirectOrgCall,
/// but only while our jump is still there: a patch another expert has put on top stays, and is logged.
/// Does nothing when OrgProc is not redirected.</summary>
/// <param name="OrgProc">Function whose prologue was patched.</param>
/// <param name="OrgCall">Trampoline returned by RedirectOrgCall.</param>
procedure RestoreOrgCall( OrgProc, OrgCall: Pointer );
/// <summary>Patches the prologue of OrgProc with a JMP to NewProc without producing a trampoline.  Writes nothing while an
/// earlier redirection is still there, also one that could not be removed because another expert's patch sits on it.</summary>
/// <param name="OrgProc">Function to patch.</param>
/// <param name="NewProc">Replacement function; the same one while OrgProc is still redirected.</param>
/// <exception cref="EArgumentException">OrgProc is still redirected to another function.</exception>
/// <exception cref="ENotSupportedException">Always on Win64, where a rel32 jump need not reach NewProc; nothing is
/// written.  Use InstallFullReplaceHook there.</exception>
procedure RedirectOrg( OrgProc, NewProc: Pointer );

/// <summary>Replaces the offset of an existing call/jmp rel32 instruction at CallJmpPtr to point at NewFunction.</summary>
/// <param name="CallJmpPtr">Pointer to the $E8 (call) or $E9 (jmp) opcode.</param>
/// <param name="NewFunction">New target address.</param>
/// <returns>The absolute address that the call/jmp originally targeted; nil, with nothing written, when there is no such
/// instruction, it cannot be written, or NewFunction is out of its reach ( more than 2 GB away, Win64 only ).</returns>
function ReplaceRelCallOffset( CallJmpPtr: PByte; NewFunction: Pointer ): Pointer;
/// <summary>Returns the absolute target address of a call/jmp rel32 instruction at CallJmpPtr.</summary>
/// <param name="CallJmpPtr">Pointer to the $E8 or $E9 opcode.</param>
/// <returns>Absolute target address, or nil when CallJmpPtr is not a recognised opcode.</returns>
function GetCallTargetAddress( CallJmpPtr: PByte ): Pointer;
implementation

uses
  ModulePin;

// ------- BEGIN Memory manipulation functions ----------

function WriteProtectedMemory( BaseAddress, Buffer: Pointer; Size: SIZE_T;
  var WrittenBytes: SIZE_T ): Boolean;
begin
  Result            := WriteProcessMemory( GetCurrentProcess, BaseAddress, Buffer, Size, WrittenBytes );
end;

/// <summary>
/// Replaces the first eight bytes at Dest with the first eight of ANew using one locked 8-byte
/// compare-exchange, keeping whatever bytes ANew does not cover ( AHeadSize below 8 ).
/// </summary>
/// <param name="Dest">Code address.</param>
/// <param name="ANew">New bytes.</param>
/// <param name="AHeadSize">Number of bytes of ANew to place, 1..8.</param>
procedure ExchangeHead( Dest: Pointer; const ANew; AHeadSize: Integer );
begin
  repeat
  var
    iOld            : Int64 := PInt64( Dest )^;
  var
    iNew            : Int64 := iOld;
    Move( ANew, iNew, AHeadSize );
    if ( AtomicCmpExchange( PInt64( Dest )^, iNew, iOld ) = iOld ) then
      Break;
  until False;
end;

/// <summary>
/// Overwrites Size bytes of live code at Dest with Source so that a thread entering the code
/// never executes a mix of old and new bytes.
/// <para>Up to eight bytes: one locked 8-byte compare-exchange.</para>
/// <para>More than eight ( the 14-byte absolute jump, padded jumps and calls ): the hot-patch
/// self-loop sequence - (a) the first two bytes become <c>EB FE</c> ( jmp $-0 ), so a thread that
/// enters spins there; (b) bytes 2..Size-1 are written; (c) bytes 0..7 are exchanged for the
/// final head, releasing any spinning thread into complete new code.</para>
/// </summary>
/// <remarks>
/// The compare-exchange is unaligned.  x86/x64 keep a locked access atomic even when it spans a
/// cache line ( a "split lock", which costs a bus lock; an OS that enables split-lock detection
/// may log it ).  The eight bytes may also run past the end of a short function into the next
/// page: when that range cannot be made writable, the patch falls back to the old non-atomic
/// WriteProcessMemory of exactly Size bytes rather than failing the hook.
/// </remarks>
/// <param name="Dest">Code address to patch.</param>
/// <param name="Source">New bytes.</param>
/// <param name="Size">Number of bytes to write (at least 1).</param>
/// <returns>True when the bytes were written.</returns>
function PatchCodeAtomic( Dest: Pointer; const Source; Size: Integer ): Boolean;
const
  cHead             = SizeOf( Int64 );
  cSelfLoop         : array[ 0..1 ] of Byte = ( $EB, $FE ); // jmp $-0
begin
  Result            := False;
  if ( Dest = nil ) or ( Size <= 0 ) then
    Exit;

  var iSpan: Integer := Size;
  if ( iSpan < cHead ) then
    iSpan           := cHead;
  var iOldProtect: DWORD;
  if not VirtualProtect( Dest, iSpan, PAGE_EXECUTE_READWRITE, iOldProtect ) then
  begin
    // The 8-byte window reaches memory that cannot be made writable: fall back to the old write.
    var iWritten: SIZE_T := 0;
    Result          := WriteProcessMemory( GetCurrentProcess, Dest, @Source, Size, iWritten ) and ( iWritten = SIZE_T( Size ) );
    FlushInstructionCache( GetCurrentProcess, Dest, Size );
    Exit;
  end;
  try
    if ( Size <= cHead ) then
      ExchangeHead( Dest, Source, Size )
    else
    begin
      ExchangeHead( Dest, cSelfLoop, SizeOf( cSelfLoop ) ); // (a)
      FlushInstructionCache( GetCurrentProcess, Dest, iSpan );
      Move( PByte( @Source )[ 2 ], PByte( Dest )[ 2 ], Size - 2 ); // (b)
      FlushInstructionCache( GetCurrentProcess, Dest, iSpan );
      ExchangeHead( Dest, Source, cHead ); // (c)
    end;
    Result          := True;
  finally
    VirtualProtect( Dest, iSpan, iOldProtect, iOldProtect );
    FlushInstructionCache( GetCurrentProcess, Dest, iSpan );
  end;
end;

type
{$IFDEF CPUX64}
  PAbsoluteIndirectJmp64 = ^TAbsoluteIndirectJmp64;
  TAbsoluteIndirectJmp64 = packed record
    OpCode: Word; //$FF25(Jmp, FF /4)
    Rel: Integer;
  end;
{$ELSE}
  {PWin9xDebugThunk = ^TWin9xDebugThunk;
  TWin9xDebugThunk = packed record
    PUSH: Byte;    // PUSH instruction opcode ($68)
    Addr: Pointer; // The actual address of the DLL routine
    JMP: Byte;     // JMP instruction opcode ($E9)
    Rel: Integer;  // Relative displacement (a Kernel32 address)
  end;}

  PAbsoluteIndirectJmp32 = ^TAbsoluteIndirectJmp32;
  TAbsoluteIndirectJmp32 = packed record
    OpCode: Word; //$FF25(Jmp, FF /4)
    Addr: ^Pointer;
  end;
{$ENDIF CPUX64}

function GetActualAddr( Proc: Pointer ): Pointer;
begin
  Result            := Proc;
  if Result <> nil then
  begin
{$IFDEF CPUX64}
    if ( PAbsoluteIndirectJmp64( Result ).OpCode = $25FF ) then
      Result        := PPointer( PByte( @PAbsoluteIndirectJmp64( Result ).OpCode ) + SizeOf( TAbsoluteIndirectJmp64 ) + PAbsoluteIndirectJmp64( Result ).Rel )^;
{$ELSE}
    {if (Win32Platform <> VER_PLATFORM_WIN32_NT) and
       (PWin9xDebugThunk(Result).PUSH = $68) and
       (PWin9xDebugThunk(Result).JMP = $E9) then
      Result := PWin9xDebugThunk(Result).Addr;}
    if ( PAbsoluteIndirectJmp32( Result ).OpCode = $25FF ) then
      Result        := PAbsoluteIndirectJmp32( Result ).Addr^;
{$ENDIF CPUX64}
  end;
end;

procedure CodeRedirect( Proc: Pointer; NewProc: Pointer; var Data: TRedirectCode );
begin
  if Proc = nil then
  begin
    Data.RealProc   := nil;
    Exit;
  end;
{$IFDEF CPUX64}
  // Win64: TXRedirCode is a 5-byte JMP rel32. Three problems on x64:
  //   1) The rel32 displacement is only ±2 GB, but our plugin DLL can easily be
  //      farther than that from the IDE BPL we're hooking, so the JMP truncates
  //      and we corrupt the IDE function with an invalid branch target.
  //   2) Even when in range, overwriting an x64 function's prologue breaks the
  //      ABI's unwind/seh info — leading to deterministic AVs the next time the
  //      compiler walks call stacks during dependency checks.
  //   3) The captured Data.Code (8 bytes) is then "restored" later, but if the
  //      original prologue was longer than what we saved, restore is wrong too.
  // Silently no-op so plugin startup completes; the feature that wanted the
  // hook is simply inactive on Win64.
  Data.RealProc     := nil;
  Data.Count        := 0;
  Exit;
{$ENDIF}
  if Data.Suspended then
  begin
    // The end of a suspension: the other expert's patch goes back, and with it the way to our hook
    Data.Suspended  := False;
    var bBack       := ( PInt64( Data.RealProc )^ = Data.Code2 )
      and PatchCodeAtomic( Data.RealProc, Data.Foreign, SizeOf( Data.Foreign ) );
    // The other expert can have been at work meanwhile: it put its patch back itself, or took it out, which writes our
    // jump.  Taking either for the original would make our hook call itself for ever.  ( One that took it out and then
    // hooked again with another target cannot be told from a new expert on the original. )
    var bOurJump    := CompareMem( Data.RealProc, @Data.Jump, SizeOf( Data.Jump ) );
    if bBack or bOurJump or ( PInt64( Data.RealProc )^ = Data.Foreign ) then
    begin
      Data.Count    := 1;
      if bOurJump and Data.Released then
        RemoveCodeRedirect( Data ); // switched off, and now it can go
      Exit;
    end;
  end;
  if Data.Released and ( Data.Count = 0 ) then
  begin
    // The end of a suspension of a hook that was switched off: the original is in place, and stays
    Data.Released   := False;
    Exit;
  end;
  if Data.Released and CompareMem( Data.RealProc, @Data.Code, SizeOf( Data.Code ) ) then
  begin
    // The other expert, whose patch stopped the removal, has put the original back: our jump is not there any more
    Data.Released   := False;
    Data.Count      := 0;
  end;
  if Data.Count = 0 then // do not overwrite already backed-up code
  begin
    Proc            := GetActualAddr( Proc );
    var rJump: TXRedirCode;
    rJump.Jump      := $E9;
    rJump.Offset    := PAnsiChar( NewProc ) - PAnsiChar( Proc ) - ( SizeOf( Data.Code ) );
    var iOriginal: Int64 := PInt64( Proc )^;
    // One locked write, so a thread entering Proc never sees a half-written jump.
    if not PatchCodeAtomic( Proc, rJump, SizeOf( rJump ) ) then
      Exit; // nothing patched: leave Count at 0 so a paired CodeRestore stays harmless
    Data.RealProc   := Proc;
    Data.Jump       := rJump;
    Data.Code2      := iOriginal;
  end
  else if Data.Released then
  begin
    // Still there from a removal that was refused.  Counting it again would make the hook's own CodeRestore
    // leave the jump in, and its call to the original come straight back to it.
    Data.Released   := False;
    Exit;
  end;
  Inc( Data.Count );
end;

function CodeRedirect( Proc: Pointer; NewProc: Pointer ): TRedirectCode;
begin
  Result.Count      := 0;
  Result.Released   := False;
  Result.Suspended  := False;
  Result.RealProc   := nil;
  CodeRedirect( Proc, NewProc, Result );
end;

procedure CodeRestore( var Data: TRedirectCode );
begin
  // A restore without a matching redirect used to drive Count negative, after which the next
  // CodeRedirect only incremented it and silently installed nothing.
  if ( Data.Count <= 0 ) then
    Exit;
  if ( Data.RealProc <> nil ) and ( Data.Count = 1 ) then
  begin
    var bOriginal   := CompareMem( Data.RealProc, @Data.Code, SizeOf( Data.Code ) ); // there already: nothing to write
    var bForeign    := not bOriginal and not CompareMem( Data.RealProc, @Data.Jump, SizeOf( Data.Jump ) );
    if bForeign then
    begin
      // All eight bytes: a patch can fill the rest of the last instruction it cuts, or be longer than a jump
      Data.Foreign  := PInt64( Data.RealProc )^;
      bOriginal     := PatchCodeAtomic( Data.RealProc, Data.Code2, SizeOf( Data.Code2 ) );
    end
    else if not bOriginal then
      bOriginal     := PatchCodeAtomic( Data.RealProc, Data.Code, SizeOf( Data.Code ) );
    if not bOriginal then
      raise EOSError.Create( 'The IDE function could not be put back to be called' );
    Data.Suspended  := bForeign;
  end;
  Dec( Data.Count );
end;

/// <summary>
/// Puts the original bytes back at Proc when the patch written there is still in place.
/// </summary>
/// <param name="Proc">The patched function.</param>
/// <param name="Patch">The bytes the hook wrote.</param>
/// <param name="PatchSize">Number of bytes in Patch.</param>
/// <param name="Original">The bytes to put back.</param>
/// <param name="OriginalSize">Number of bytes in Original.</param>
/// <returns>False, after logging it, when something else has patched Proc since, or when it cannot be written.  Unless the
/// original bytes are there again, our code can then still be reached, and this module stays loaded for it.</returns>
function RemovePatch( Proc: Pointer; const Patch; PatchSize: Integer; const Original; OriginalSize: Integer ): Boolean;
begin
  Result            := False;
  if not CompareMem( Proc, @Patch, PatchSize ) then
    OutputDebugString( PChar( Format( 'DDevExtensions: the hook at %p was left in place: another expert has patched the function since', [ Proc ] ) ) )
  else if not PatchCodeAtomic( Proc, Original, OriginalSize ) then
    OutputDebugString( PChar( Format( 'DDevExtensions: the hook at %p could not be removed: %s', [ Proc, SysErrorMessage( GetLastError ) ] ) ) )
  else
    Result          := True;
  if not Result and not CompareMem( Proc, @Original, OriginalSize ) then
    KeepThisModuleLoaded( Format( 'its hook at %p is still in use', [ Proc ] ) );
end;

procedure RemoveCodeRedirect( var Data: TRedirectCode );
begin
  if Data.Count <= 0 then
    Exit;
  Data.Released     := not RemovePatch( Data.RealProc, Data.Jump, SizeOf( Data.Jump ), Data.Code, SizeOf( Data.Code ) );
  Data.Count        := Ord( Data.Released );
end;

procedure RehookFunction( NewProc: Pointer; var Data: TRedirectCode );
begin
  CodeRedirect( Data.RealProc, NewProc, Data );
end;

procedure HookFunction( ModuleHandle: THandle; const SymbolName: string; NewProc: Pointer; var Data: TRedirectCode );
begin
  CodeRedirect( GetProcAddress( ModuleHandle, PAnsiChar( AnsiString( SymbolName ) ) ), NewProc, Data );
end;

procedure HookFunction( const ModuleName, SymbolName: string; NewProc: Pointer; var Data: TRedirectCode );
begin
  CodeRedirect( GetProcAddress( GetModuleHandle( PChar( ModuleName ) ), PAnsiChar( AnsiString( SymbolName ) ) ), NewProc, Data );
end;

procedure UnhookFunction( var Data: TRedirectCode );
begin
  CodeRestore( Data );
end;

function InstallFullReplaceHook( Proc, NewProc: Pointer; var Hook: TFullReplaceHook ): Boolean;
{$IFDEF CPUX64}
const
  JmpSize           = 14; // FF 25 <rel32=0> <abs64 target>
var
  Patch             : packed record
    OpCode: Word; // byte stream FF 25  (JMP qword ptr [rip+rel32])
    Rel: Integer; // 0 -> operand follows the instruction immediately
    Target: Pointer; // absolute 64-bit destination
  end;
begin
  Hook.Released     := False;
  // Suspended is still installed: the original bytes at the function are our own doing
  if Hook.Suspended then
  begin
    ResumeFullReplaceHook( Proc, NewProc, Hook );
    if Hook.RealProc <> nil then
      Exit( True );
  end;
  // Still installed: a second install would capture our own jump as the "original" bytes, and
  // RemoveFullReplaceHook would then leave the jump in place, pointing into this DLL.  With the original bytes there,
  // another expert has taken the jump out.
  if ( Hook.RealProc <> nil ) and not CompareMem( Hook.RealProc, @Hook.OrgBytes, SizeOf( Hook.OrgBytes ) ) then
    Exit( True );
  Result            := False;
  Hook.RealProc     := nil;
  FillChar( Hook.OrgBytes, SizeOf( Hook.OrgBytes ), 0 );
  if ( Proc = nil ) or ( NewProc = nil ) then
    Exit;

  Proc              := GetActualAddr( Proc );

  // Capture the bytes we are about to overwrite so the patch can be reverted verbatim. We never
  // re-run them, so they need not fall on an instruction boundary.
  Move( Proc^, Hook.OrgBytes[ 0 ], JmpSize );

  Patch.OpCode      := $25FF;
  Patch.Rel         := 0;
  Patch.Target      := NewProc;

  // PatchCodeAtomic parks entering threads on a self-loop while bytes 2..13 ( including the whole
  // 8-byte target ) are written, so no thread can jump through a half-written target.
  Move( Patch, Hook.JumpBytes[ 0 ], JmpSize );
  Result            := PatchCodeAtomic( Proc, Patch, JmpSize );
  if Result then
    Hook.RealProc   := Proc;
end;
{$ELSE}
begin
  // Suspended is still installed: installing over it would count the hook twice
  ResumeFullReplaceHook( Proc, NewProc, Hook );
  // Already installed is no error: see the Win64 branch
  if ( Hook.Redir.Count = 0 ) or Hook.Redir.Released then
    CodeRedirect( Proc, NewProc, Hook.Redir );
  Result            := Hook.Redir.Count > 0;
end;
{$ENDIF CPUX64}

procedure RemoveFullReplaceHook( var Hook: TFullReplaceHook );
{$IFDEF CPUX64}
begin
  // Another expert's patch that lay on top goes back first; without one, our jump does, and is taken out below
  if Hook.Suspended then
    ResumeFullReplaceHook( Hook.RealProc, nil, Hook );
  if Hook.RealProc = nil then
    Exit;
  Hook.Released     := not RemovePatch( Hook.RealProc, Hook.JumpBytes[ 0 ], SizeOf( Hook.JumpBytes ),
    Hook.OrgBytes[ 0 ], SizeOf( Hook.OrgBytes ) );
  if not Hook.Released then
    Hook.RealProc   := nil;
end;
{$ELSE}
begin
  // As on Win64; the target is read from the jump itself
  if Hook.Suspended then
    ResumeFullReplaceHook( Hook.Redir.RealProc, PByte( Hook.Redir.RealProc ) + SizeOf( TXRedirCode ) + Hook.Redir.Jump.Offset, Hook );
  RemoveCodeRedirect( Hook.Redir );
end;
{$ENDIF CPUX64}

procedure SuspendFullReplaceHook( var Hook: TFullReplaceHook );
{$IFDEF CPUX64}
begin
  if ( Hook.RealProc = nil ) or Hook.Suspended then
    Exit;
  Move( Hook.RealProc^, Hook.EntryBytes[ 0 ], SizeOf( Hook.EntryBytes ) );
  if not PatchCodeAtomic( Hook.RealProc, Hook.OrgBytes[ 0 ], SizeOf( Hook.OrgBytes ) ) then
    raise EOSError.Create( 'The IDE function could not be put back to be called' );
  Hook.Suspended    := True;
end;
{$ELSE}
begin
  if ( Hook.Redir.Count <= 0 ) or Hook.Suspended then
    Exit;
  CodeRestore( Hook.Redir );
  Hook.Suspended    := True;
end;
{$ENDIF CPUX64}

procedure ResumeFullReplaceHook( Proc, NewProc: Pointer; var Hook: TFullReplaceHook );
{$IFDEF CPUX64}
begin
  if not Hook.Suspended then
    Exit;
  Hook.Suspended    := False;
  var bBack         := CompareMem( Hook.RealProc, @Hook.OrgBytes, SizeOf( Hook.OrgBytes ) ) and
    PatchCodeAtomic( Hook.RealProc, Hook.EntryBytes[ 0 ], SizeOf( Hook.EntryBytes ) );
  // The other expert can have been at work meanwhile: it took its patch out, which writes our jump, or put it back itself.
  // Either way our jump is there and must not be forgotten.
  var bOurJump      := CompareMem( Hook.RealProc, @Hook.JumpBytes, SizeOf( Hook.JumpBytes ) );
  if bBack or bOurJump or CompareMem( Hook.RealProc, @Hook.EntryBytes, SizeOf( Hook.EntryBytes ) ) then
  begin
    if bOurJump and Hook.Released then
      RemoveFullReplaceHook( Hook ); // switched off, and now it can go
  end
  else
  begin
    OutputDebugString( 'DDevExtensions: a hook could not be put back after a call of the original' );
    Hook.RealProc   := nil;
  end;
end;
{$ELSE}
begin
  if not Hook.Suspended then
    Exit;
  Hook.Suspended    := False;
  CodeRedirect( Proc, NewProc, Hook.Redir );
end;
{$ENDIF CPUX64}

function GetVirtualMethodCount( AClass: TClass ): Integer;
type
  PPAnsiChar = ^PAnsiChar;
var
  BeginVMT          : PAnsiChar;
  EndVMT            : PAnsiChar;
  TablePointer      : PAnsiChar;
  I                 : Integer;
begin
  BeginVMT          := PAnsiChar( AClass );

  // Scan the offset entries in the class table for the various fields,
  // namely vmtIntfTable, vmtAutoTable, ..., vmtDynamicTable
  // The last entry is always the vmtClassName, so stop once we got there
  // After the last virtual method there is one of these entries.

  EndVMT            := PPAnsiChar( PAnsiChar( AClass ) + vmtClassName )^;
  // Set iterator to first item behind VMT table pointer
  I                 := vmtSelfPtr + SizeOf( Pointer );
  repeat
    TablePointer    := PPAnsiChar( PAnsiChar( AClass ) + I )^;
    if ( TablePointer <> nil ) and ( TablePointer >= BeginVMT ) and
      ( TablePointer < EndVMT ) then
      EndVMT        := PAnsiChar( TablePointer );
    Inc( I, SizeOf( Pointer ) );
  until I >= vmtClassName;

  Result            := ( EndVMT - BeginVMT ) div SizeOf( Pointer );
end;

function GetVirtualMethod( AClass: TClass; const Index: Integer ): Pointer;
begin
  Result            := PPointer( PAnsiChar( AClass ) + Index * SizeOf( Pointer ) )^;
end;

function ReplaceVmtField( AClass: TClass; OldProc, NewProc: Pointer ): Boolean;
type
  PVmt = ^TVmt;
  TVmt = array[ 0..MaxInt div SizeOf( Pointer ) - 1 ] of Pointer;
var
  I                 : Integer;
  Vmt               : PVmt;
  n                 : SIZE_T;
  P                 : Pointer;
begin
  OldProc           := GetActualAddr( OldProc );
  NewProc           := GetActualAddr( NewProc );

  I                 := vmtSelfPtr div SizeOf( Pointer );
  Vmt               := Pointer( AClass );
  while ( I < 0 ) or ( Vmt[ I ] <> nil ) do
  begin
    P               := Vmt[ I ];
    if ( P <> OldProc ) and ( DWORD_PTR( P ) > $10000 ) and not IsBadReadPtr( P, 6 ) then
      P             := GetActualAddr( P );
    if P = OldProc then
    begin
      Result        := WriteProtectedMemory( @Vmt[ I ], @NewProc, SizeOf( NewProc ), n );
      Exit;
    end;
    Inc( I );
  end;
  Result            := False;
end;

function FindOtherBytesPtr( P: PByte; Bytes: PSmallInt; BytesLen: Integer ): Boolean;
var
  Index             : Integer;
  C                 : SmallInt;
begin
  Result            := False;
  for Index := 1 to BytesLen - 1 do
  begin
    C               := Bytes^;
    if ( C <> -1 ) and ( Byte( C ) <> P^ ) then
      Exit;
    Inc( P );
    Inc( Bytes );
  end;
  Result            := True;
end;

function FindPtr( P: PByte; RegionSize: NativeInt; Bytes: PSmallInt; BytesLen: Integer ): Pointer;
var
  FirstByte         : Byte;
begin
  FirstByte         := Byte( Bytes^ );
  Inc( Bytes );
  while True do
  begin
    // fast forward
    while ( RegionSize > 0 ) and ( P^ <> FirstByte ) do
    begin
      Dec( RegionSize );
      Inc( P );
    end;
    if RegionSize = 0 then
      Break;

    if FindOtherBytesPtr( P + 1, Bytes, BytesLen ) then
    begin
      Result        := P;
      Exit;
    end;
    Inc( P );
    Dec( RegionSize );
  end;
  Result            := nil;
end;

function FindMethodPtr( Start: Pointer; const Bytes: array of SmallInt; MaxOffset: Integer = 0 ): Pointer;
var
  P, Address        : PAnsiChar;
  MemInfo           : TMemoryBasicInformation;
  StartOffset       : Integer;
  BytesLen          : Integer;
  AllocBase         : Pointer;
begin
  Result            := nil;
  BytesLen          := Length( Bytes );
  if ( Start <> nil ) and ( BytesLen >= 4 ) then
  begin
    StartOffset     := 0;
    while ( StartOffset < BytesLen ) and ( Bytes[ StartOffset ] = -1 ) do
      Inc( StartOffset );
    if StartOffset = BytesLen then
      Exit;

    try
      Address       := PAnsiChar( Start );

      // "not VirtualQuery(...) = SizeOf(...)" parsed as "(not VirtualQuery(...)) = ...", so a
      // failed query went on with an uninitialised MemInfo.
      if ( VirtualQuery( Address, MemInfo, SizeOf( MemInfo ) ) <> SizeOf( MemInfo ) ) then
        Exit;

      AllocBase     := MemInfo.AllocationBase;
      repeat
        P           := Address;
        // RegionSize counts from BaseAddress; the first region is entered at Start, part-way in.
        var iAvailable: NativeInt := PAnsiChar( MemInfo.BaseAddress ) + MemInfo.RegionSize - P;
        if MemInfo.Protect and $000000F0 <> 0 then // PAGE_EXECUTE | ...
        begin
          // A match must fit in the region: its tail would otherwise be read from the next one.
          var iScan : NativeInt := iAvailable - ( BytesLen - StartOffset - 1 );
          // MaxOffset limits where a match starts, as before; its tail may run past it.
          if ( MaxOffset > 0 ) and ( PAnsiChar( Start ) + MaxOffset < P + iScan ) then
            iScan   := PAnsiChar( Start ) + MaxOffset - P;

          if iScan > 0 then
            Result  := FindPtr( PByte( P ), iScan, @Bytes[ StartOffset ], BytesLen - StartOffset );
          if Result <> nil then
          begin
            Result  := PAnsiChar( Result ) - StartOffset;
            Exit;
          end;
        end;
        Inc( Address, iAvailable );
        { Cancel if we exceed the allowed offset }
        if ( MaxOffset > 0 ) and ( PAnsiChar( Address ) >= PAnsiChar( Start ) + MaxOffset ) then
          Exit;
      until ( VirtualQuery( Address, MemInfo, SizeOf( MemInfo ) ) <> SizeOf( MemInfo ) ) or
        ( MemInfo.AllocationBase <> AllocBase );
    except
      on E: EAccessViolation do
        ;
      on E: EPrivilege do
        ;
    end;
  end;
end;

{function FindMethodPtr(Start: Pointer; const Bytes: array of SmallInt; MaxOffset: Integer = 0): Pointer;
begin
  Result := InternFindMethodPtr(Start, Bytes, MaxOffset);
  if Result = nil then
    Write;
end;}

function FindMethodPtr( Start: THandle; const Bytes: array of SmallInt; MaxOffset: Integer ): Pointer;
begin
  Result            := FindMethodPtr( Pointer( Start ), Bytes, MaxOffset );
end;

{ TOffsetTable }

procedure TOffsetTable.Add( P: PInteger );
var
  Len               : Integer;
begin
  Len               := Length( Offsets );
  SetLength( Offsets, Len + 1 );
  Offsets[ Len ]    := P;
end;

{$IFDEF DEBUG}
{$IF not declared(IsDebuggerPresent)}
function IsDebuggerPresent: BOOL; stdcall;
  external kernel32 name 'IsDebuggerPresent';
{$IFEND}
{$ENDIF DEBUG}

function ModRmSize( P: PByte ): Integer;
var
  ModRm             : Byte;
begin
  ModRm             := P[ 0 ];
  if ModRm >= $C0 then
    Result          := 1 // ModRm
  else if ModRm and $07 = $04 then
  begin
    // A SIB byte follows.  The displacement depends on Mod, and for Mod 00 on the SIB base:
    // base 101 then means "no base, disp32".  ( The old code returned 1 for every SIB whose
    // base was not 101, so "movzx eax, byte ptr [esp+4]" measured 3 bytes instead of 5. )
    case ModRm and $C0 of
      $40:
        Result      := 3; // ModRm + SIB + Byte displacement
      $80:
        Result      := 6; // ModRm + SIB + DWord displacement
    else
      if P[ 1 ] and $07 = $05 then
        Result      := 6 // ModRm + SIB + DWord displacement (no base)
      else
        Result      := 2; // ModRm + SIB
    end;
  end
  else
  begin
    case ModRm and $C0 of
      $00:
        if ModRm and $07 = $05 then
          Result    := 5 // 1 + 4;  // ModRm + DWord displacement
        else
          Result    := 1; // ModRM
      $80:
        Result      := 5; // 1 + 4; // ModRm + DWord offset
    else
      Result        := 2; // 1 + 1; // ModRm + Byte offset
    end;
  end;
end;

function GetStartCodeSize( CodePtr: Pointer; RequiredSize: Integer; OffsetTable: POffsetTable ): Integer;
// TODO: "Jcc rel": convert to Jcc dword-rel and adjust offsets
var
  RetFound          : Boolean;
  Code              : PByte;

  procedure Failed;
  var
    P               : PByte;
  begin
    if RetFound then
      raise EHookError.Create( 'Function is too small' )
    else
    begin
      P             := Code;
{$IFDEF DEBUG}
      if IsDebuggerPresent then
      begin
{$IFDEF CPUX64}
        DebugBreak;
        TProcedure( P )( );
{$ELSE}
        asm
          int 3
          call [P]
        end;
{$ENDIF CPUX64}
      end;
{$ENDIF DEBUG}
      raise EHookError.CreateFmt( 'Cannot handle opcode %.2x %.2x %.2x %.2x', [ P[ 0 ], P[ 1 ], P[ 2 ], P[ 3 ] ] );
    end;
  end;

  procedure Int3Found;
  begin
    raise EHookError.Create( 'Breakpoint found. Remove the breakpoint before hooking the function' );
  end;

var
  Size              : Integer;
begin
  Code              := CodePtr;
  Result            := 0;
  RetFound          := False;

  while Result < RequiredSize do
  begin
    if RetFound then
      Failed;
    Size            := 0;
    case Code[ 0 ] of
      $03:
        case Code[ 1 ] of
          $FF: Size := 2; // add edi,edi
        end;

      $0F:
        case Code[ 1 ] of
          $B6: Size := 2 + ModRmSize( @Code[ 2 ] ); // movzx r32, r/m8
          $B7: Size := 2 + ModRmSize( @Code[ 2 ] ); // movzx r32, r/m16
        end;

      $04:
        case Code[ 1 ] of
          $FD: Size := 1 + 1; // add al, ByteConst
        end;

      $24: Size     := 1 + 1; // and al, ByteCOnst

      $29:
        case Code[ 1 ] of
          $C2: Size := 2; // sub edx,eax
        end;

      $2C: Size     := 1 + 1; // sub al, ByteConst

      $31:
        case Code[ 1 ] of
          $C0: Size := 2; // xor eax, eax
        end;

      $33:
        case Code[ 1 ] of
          $C0: Size := 2; // xor eax, eax
          $C9: Size := 2; // xor ecx, ecx
          $D2: Size := 2; // xor edx, edx
          $DB: Size := 2; // xor ebx, ebx
        end;

      $3B:
        case Code[ 1 ] of
          $05: Size := 2 + 4; // cmp eax, [DwordConst]
        end;

      $50: Size     := 1; // push eax
      $51: Size     := 1; // push ecx
      $52: Size     := 1; // push edx
      $53: Size     := 1; // push ebx
      $54: Size     := 1; // push esp
      $55: Size     := 1; // push ebp
      $56: Size     := 1; // push esi
      $57: Size     := 1; // push edi

      $5D: Size     := 1; // pop ebp
      $64:
        case Code[ 1 ] of
          $FF:
            case Code[ 2 ] of
              $15: Size := 3 + 4; // call dword ptr fs:[DwordConst]: prefix, opcode, ModRM, disp32
            end;
        end;
      $68: Size     := 1 + 4; // push DwordConst
      $6A: Size     := 1 + 1; // push ByteConst

      $74: if OffsetTable = nil then Size := 1 + 1; // jz ByteConst  // fail if we want that code as OrgCall code
      $75: if OffsetTable = nil then Size := 1 + 1; // jnz ByteConst  // fail if we want that code as OrgCall code

      $80:
        case Code[ 1 ] of
          $38: Size := 2 + 1; // cmp byte ptr [eax], ByteConst
          $3D: Size := 2 + 4 + 1; // cmp byte ptr [DWordConst], ByteConst
          $4B: Size := 2 + 1 + 1; // or byte ptr [ebx+ByteConst], ByteConst
          $7B: Size := 2 + 1 + 1; // cmp byte ptr [ebx+ByteConst], ByteConst
          $B8: Size := 2 + 4 + 1; // cmp byte ptr [eax+DWordConst], ByteConst
          $E1: Size := 2 + 1; // and cl, ByteConst
          $E2: Size := 2 + 1; // and dl, ByteConst
          $E9: Size := 2 + 1; // sub cl, ByteConst
          $EA: Size := 2 + 1; // sub dl, ByteConst
        end;

      $81:
        case Code[ 1 ] of
          $C4: Size := 2 + 4; // add esp, DWordConst
          $C6: Size := 2 + 4; // add esi, DWordConst
          $C7: Size := 2 + 4; // add edi, DWordConst
          $FE: Size := 2 + 4; // cmp esi, DWordConst
        end;

      $83:
        case Code[ 1 ] of
          $04:
            case Code[ 2 ] of
              $24: Size := 3 + 1; // add dword ptr [esp], ByteConst
            end;
          $3C:
            case Code[ 2 ] of
              $24: Size := 3 + 1; // cmp dword ptr [esp], ByteConst
            end;
          $3D: Size := 2 + 4 + 1; // cmp dword ptr [DWordConst], ByteConst
          $7C:
            case Code[ 2 ] of
              $24: Size := 3 + 1 + 1; // cmp dword ptr [esp+ByteConst], ByteConst
            end;
          $7D: Size := 2 + 1 + 1; // cmp dword ptr [ebp+ByteConst], ByteConst
          $BB: Size := 2 + 4 + 1; // cmp dword ptr [ebx+DWordConst], ByteConst
          $C4: Size := 2 + 1; // add esp, ByteConst
          $CF: Size := 2 + 1; // or edi, ByteConst
          $E4: Size := 2 + 1; // and esp, ByteConst
          $EC: Size := 2 + 1; // sub esp, ByteConst
        end;

      $85:
        case Code[ 1 ] of
          $35: Size := 2 + 4; // test [DWordConst], esi
          $3D: Size := 2 + 4; // test [DWordConst], edi
          $D2: Size := 2; // test edx, edx
          $C0: Size := 2; // test eax, eax
          $C9: Size := 2; // test ecx, ecx
          $DB: Size := 2; // test ebx, ebx
        end;

      $87:
        case Code[ 1 ] of
          $CA: Size := 2; // xchg edx, ecx
        end;

      $88:
        case Code[ 1 ] of
          $04:
            case Code[ 2 ] of
              $24: // mov [esp], al
            end;
          $0C:
            case Code[ 2 ] of
              $24: // mov [esp], cl
            end;
        end;

      $89:
        case Code[ 1 ] of
          $04:
            case Code[ 2 ] of
              $24: Size := 3; // mov [esp], eax
            end;
          $0C:
            case Code[ 2 ] of
              $24: Size := 3; // mov [esp], ecx
            end;
          $50: Size := 2 + 1; // mov [eax+ByteConst], edx
          $5A: Size := 2 + 1; // mov [edx+ByteConst], ebx
          $C3: Size := 2; // mov ebx, eax
          $C6: Size := 2; // mov esi, eax
          $D6: Size := 2; // mov esi, edx
          $D7: Size := 2; // mov edi, edx
        end;

      $8A:
        case Code[ 1 ] of
          $46: Size := 2 + 1; // mov al, [esi+ByteConst]
          $47: Size := 2 + 1; // mov al, [edi+ByteConst]
          $4A: Size := 2 + 1; // mov cl, [edx+ByteConst]
          $4D: Size := 2 + 1; // mov cl, [ebp+ByteConst]
          $4E: Size := 2 + 1; // mov cl, [esi+ByteConst]
          $4F: Size := 2 + 1; // mov cl, [edi+ByteConst]
          $50: Size := 2 + 1; // mov dl, [eax+ByteConst]
          $53: Size := 2 + 1; // mov dl, [ebx+ByteConst]
          $55: Size := 2 + 1; // mov dl, [ebp+ByteConst]
          $56: Size := 2 + 1; // mov dl, [esi+ByteConst]
          $57: Size := 2 + 1; // mov dl, [edi+ByteConst]
          $8A: Size := 2 + 4; // mov cl, [edx+DwordConst]
        end;

      $8B:
        case Code[ 1 ] of
          $00: Size := 2; // mov eax, [eax]
          $08: Size := 2; // mov ecx, [eax]
          $0A: Size := 2; // mov ecx, [edx]
          $0D: Size := 2 + 4; // mov ecx, [DwordConst]
          $10: Size := 2; // mov edx, [eax]
          $15: Size := 2 + 4; // mov edx, [DwordConst]
          $1D: Size := 2 + 4; // mov ebx, [DwordConst]

          $40: Size := 2 + 1; // mov eax, [eax+ByteConst]
          $43: Size := 2 + 1; // mov eax, [ebx+ByteConst]
          $44:
            case Code[ 2 ] of
              $24: Size := 3 + 1; // mov eax,[esp+ByteConst]
            end;
          $45: Size := 2 + 1; // mov eax, [ebp+ByteConst]

          $48: Size := 2 + 1; // mov ecx, [eax+ByteConst]
          $4D: Size := 2 + 1; // mov ecx, [ebp+ByteConst]

          $50: Size := 2 + 1; // mov edx, [eax+ByteConst]
          $52: Size := 2 + 1; // mov edx, [edx+ByteConst]
          $53: Size := 2 + 1; // mov edx, [ebx+ByteConst]
          $55: Size := 2 + 1; // mov edx, [ebp+ByteConst]
          $57: Size := 2 + 1; // mov edx, [edi+ByteConst]
          $75: Size := 2 + 1; // mov esi, [ebp+ByteConst]

          $80: Size := 2 + 4; // mov eax, [eax+DwordConst]
          $86: Size := 2 + 4; // mov eax, [esi+DwordConst]

          $B3: Size := 2 + 4; // mov esi, [ebx+DwordConst]
          $B5: Size := 2 + 4; // mov esi, [ebp+DwordConst]
          $C3: Size := 2; // mov eax, ebx
          $C5: Size := 2; // mov eax, ebp
          $C6: Size := 2; // mov eax, esi
          $C7: Size := 2; // mov eax, edi
          $C8: Size := 2; // mov ecx, eax
          $CB: Size := 2; // mov ecx, ebx

          $D0: Size := 2; // mov edx, eax
          $D3: Size := 2; // mov edx, ebx
          $D4: Size := 2; // mov edx, esp
          $D6: Size := 2; // mov edx, esi
          $D8: Size := 2; // mov ebx, eax
          $D9: Size := 2; // mov ebx, ecx
          $DA: Size := 2; // mov ebx, edx

          $E8: Size := 2; // mov ebp, eax
          $E9: Size := 2; // mov ebp, ecx
          $EA: Size := 2; // mov ebp, edx
          $EC: Size := 2; // mov ebp, esp

          $F0: Size := 2; // mov esi, eax
          $F1: Size := 2; // mov esi, ecx
          $F2: Size := 2; // mov esi, edx

          $F4: Size := 2; // mov esi, esp
          $F8: Size := 2; // mov edi, eax
          $F9: Size := 2; // mov edi, ecx
          $FA: Size := 2; // mov edi, edx
          $FC: Size := 2; // mov edi, esp
          $FF: Size := 2; // mov edi, edi
        end;

      $8D:
        case Code[ 1 ] of
          $44:
            case Code[ 2 ] of
              $24: Size := 3 + 1; // lea eax, [esp+ByteConst]
            end;
          $4C:
            case Code[ 2 ] of
              $24: Size := 3 + 1; // lea ecx, [esp+ByteConst]
            end;
          $54:
            case Code[ 2 ] of
              $24: Size := 3 + 1 // lea edx, [esp+ByteConst]
            end;
          $7D: Size := 2 + 1; // lea edi, [ebp+ByteConst]
          $88: Size := 2 + 4; // lea ecx, [eax+DwordConst]
          $46: Size := 2 + 1; // lea eax, [esi+ByteConst]
        end;

      $90: Size     := 1; // nop
      $91: Size     := 1; // xchg eax, ecx

      $A1: Size     := 1 + 4; // mov eax, [DwordConst]
      $A3: Size     := 1 + 4; // mov [DwordConst], eax

      $B0: Size     := 1 + 1; // mov al, ByteConst
      $B1: Size     := 1 + 1; // mov cl, ByteConst

      $B8: Size     := 1 + 4; // mov eax, DwordConst
      $B9: Size     := 1 + 4; // mov ecx, DwordConst
      $BA: Size     := 1 + 4; // mov edx, DwordConst
      $BB: Size     := 1 + 4; // mov ebx, DwordConst
      $BE: Size     := 1 + 4; // mov esi, DwordConst
      $BF: Size     := 1 + 4; // mov edi, DwordConst

      $C2:
        begin
          Size      := 1 + 2; RetFound := True;
        end; // retn WordConst
      $C3:
        begin
          Size      := 1; RetFound := True;
        end; // ret

      $C6:
        case Code[ 1 ] of
          $02: Size := 2 + 1; // mov byte ptr [edx], ByteConst
          $06: Size := 2 + 1; // mov byte ptr [esi], ByteConst
          $04:
            case Code[ 2 ] of
              $24: Size := 3 + 1; // mov byte ptr [esp], ByteConst
            end;
          $80: Size := 2 + 4 + 1; // mov byte ptr [eax+DwordConst], ByteConst
        end;

      $CC: Int3Found;

      $EB: if OffsetTable = nil then Size := 1 + 1; // jmp ByteConst  // fail if we want that code as OrgCall code

      $E8, $E9: // call/jmp DwordConst
        begin
          Size      := 1 + 4;
          if OffsetTable <> nil then
            OffsetTable.Add( PInteger( Code + 1 ) );
        end;

      $F6:
        case Code[ 1 ] of
          $40: Size := 2 + 1 + 1; // test byte ptr [eax+ByteConst], ByteConst
          $46: Size := 2 + 1 + 1; // test byte ptr [esi+ByteConst], ByteConst
        end;

      $FF:
        case Code[ 1 ] of
          $25: Size := 2 + 4; // call dword ptr [DwordConst]
          $51: Size := 2 + 1; // call dword ptr [ecx+ByteConst]
          $52: Size := 2 + 1; // call dword ptr [edx+ByteConst]
          $56: Size := 2 + 1; // call dword ptr [esi+ByteConst]
          $75: Size := 2 + 1; // push dword ptr [ebp+ByteConst]
          $93: Size := 2 + 4; // call dword ptr [ebx+DwordConst]
          $96: Size := 2 + 4; // call dword ptr [esi+DwordConst]
        end;
    end;

    if Size = 0 then
      Failed;

    Inc( Result, Size );
    Inc( Code, Size );
  end;
end;

type
  /// <summary>A trampoline and the function bytes it was made from.</summary>
  TTrampoline = record
    /// <summary>The function.</summary>
    OrgProc: Pointer;
    /// <summary>The whole instructions that were copied, as they stood in the function.</summary>
    Original: TBytes;
    /// <summary>The trampoline.</summary>
    Code: Pointer;
  end;

  /// <summary>A function RedirectOrg has patched, and the jump it wrote there.</summary>
  TOrgRedirect = record
    /// <summary>The function.</summary>
    OrgProc: Pointer;
    /// <summary>The jump now at its start, unless something else has patched it since.</summary>
    Jump: TXRedirCode;
    /// <summary>The whole instructions the jump was written over.</summary>
    Original: TBytes;
  end;

var
  OrgCallBlock      : PByte;
  OrgCallBlockOffset: Integer;
  Trampolines       : TArray<TTrampoline>;
  OrgRedirects      : TArray<TOrgRedirect>;

/// <summary>Finds what RedirectOrg recorded for a function.</summary>
/// <param name="OrgProc">The function.</param>
/// <returns>Index in OrgRedirects; -1 when the function is not redirected.</returns>
function IndexOfOrgRedirect( OrgProc: Pointer ): Integer;
begin
  for Result := 0 to High( OrgRedirects ) do
    if OrgRedirects[ Result ].OrgProc = OrgProc then
      Exit;
  Result            := -1;
end;

/// <summary>
/// Finds the redirection of a function that still leads to our hook.  That is so after a refused removal as well: another
/// expert's patch lies on top then, and its way to "the original" is our jump.  Those bytes must never be taken for the
/// original, nor be written over.  Only the original bytes themselves say that our jump has gone.
/// </summary>
/// <param name="OrgProc">The function.</param>
/// <returns>Index in OrgRedirects; -1 when the function is to be redirected afresh.</returns>
function IndexOfLiveRedirect( OrgProc: Pointer ): Integer;
begin
  Result            := IndexOfOrgRedirect( OrgProc );
  if ( Result >= 0 ) and CompareMem( OrgProc, OrgRedirects[ Result ].Original, SizeOf( TXRedirCode ) ) then
    Result          := -1;
end;

function CreateOrgCallMethodPtr( Proc: Pointer ): Pointer;
const
  BlockSize         = 4096;
var
  P                 : PByte;
  StartCodeSize, CodeSize, FullCodeSize: Integer;
  I                 : Integer;
  JmpRelOffset      : Integer;
  OffsetTable       : TOffsetTable;
  RelPos            : Integer;
  OldProtect        : DWORD;
begin
  // OrgCallBlock and OrgCallBlockOffset are unlocked: two threads would be handed the same bytes.
  if GetCurrentThreadId <> MainThreadID then
    raise EHookError.Create( 'CreateOrgCallMethodPtr called outside the main thread' );
  if Proc = nil then
    raise EHookError.Create( 'CreateOrgCallMethodPtr called with nil' );

  var Live          := IndexOfLiveRedirect( Proc );
  if Live >= 0 then
  begin
    // Our jump is there already: the original is what it was written over
    var aOriginal   := OrgRedirects[ Live ].Original;
    for var Known in Trampolines do
      if ( Known.OrgProc = Proc ) and ( Length( Known.Original ) = Length( aOriginal ) ) and
        CompareMem( Known.Original, aOriginal, Length( aOriginal ) ) then
        Exit( Known.Code );
    raise EHookError.Create( 'CreateOrgCallMethodPtr: the function is redirected, but has no trampoline' );
  end;

  StartCodeSize     := GetStartCodeSize( Proc, 5, @OffsetTable );
  if StartCodeSize = 0 then
    raise EHookError.Create( 'Cannot create OrgCallMethod for the specified function' );
  for var Known in Trampolines do
    if ( Known.OrgProc = Proc ) and ( Length( Known.Original ) = StartCodeSize ) and
      CompareMem( Proc, Known.Original, StartCodeSize ) then
      Exit( Known.Code );

  // space for "jmp rel"
  CodeSize          := StartCodeSize;
  JmpRelOffset      := StartCodeSize;
  Inc( CodeSize, 5 );

  // alignment for the next OrgCallMethodPtr (filled with "INT 3")
  FullCodeSize      := ( ( CodeSize + 1 ) + 3 ) and not $3;

  if ( OrgCallBlock = nil ) or ( OrgCallBlockOffset + FullCodeSize > BlockSize ) then
  begin
    // Append the next block, if possible.
    P               := OrgCallBlock;
    if P <> nil then
      Inc( P, BlockSize );
    OrgCallBlock    := VirtualAlloc( P, BlockSize, MEM_COMMIT, PAGE_EXECUTE_READ );
    if OrgCallBlock = nil then
      OrgCallBlock  := VirtualAlloc( nil, BlockSize, MEM_COMMIT, PAGE_EXECUTE_READ );
    if OrgCallBlock = nil then
      System.Error( reOutOfMemory );
    OrgCallBlockOffset := 0;
  end;

  // Writable only while it is written.  Still executable then: a trampoline already in the block may be running.
  if not VirtualProtect( OrgCallBlock, BlockSize, PAGE_EXECUTE_READWRITE, OldProtect ) then
    RaiseLastOSError;
  P                 := OrgCallBlock + OrgCallBlockOffset;
  Inc( OrgCallBlockOffset, FullCodeSize );

  // Adjust the relative address to the new code position
  Move( Proc^, P^, StartCodeSize );
  if OffsetTable.Offsets <> nil then // in 5 bytes only 1 call/jmp can be in it
  begin
    RelPos          := PByte( OffsetTable.Offsets[ 0 ] ) - PByte( Proc );
    PInteger( P + RelPos )^ := ( PByte( Proc ) - P ) + OffsetTable.Offsets[ 0 ]^;
  end;

  P[ JmpRelOffset ] := $E9;
  PInteger( @P[ JmpRelOffset + 1 ] )^ := ( PByte( Proc ) + StartCodeSize ) - ( P + JmpRelOffset + 5 );
  // Fill gap
  for I := CodeSize to FullCodeSize - 1 do
    Byte( PAnsiChar( P )[ I ] ) := $CC; // int 3
  if not VirtualProtect( OrgCallBlock, BlockSize, PAGE_EXECUTE_READ, OldProtect ) then
    RaiseLastOSError;
  FlushInstructionCache( GetCurrentProcess, P, FullCodeSize );

  var Made: TTrampoline;
  Made.OrgProc      := Proc;
  SetLength( Made.Original, StartCodeSize );
  Move( Proc^, Made.Original[ 0 ], StartCodeSize );
  Made.Code         := P;
  Trampolines       := Trampolines + [ Made ];

  Result            := P;
end;

{$IFDEF CPUX64}
function RedirectOrgCall( OrgProc, NewProc: Pointer ): Pointer;
begin
  // Win64: x86 5-byte JMP rewrite is not portable to x64 (rel32 can be out of range
  // and the prologue layout differs). Silently return nil so plugin startup completes
  // when a feature tries to install a hook the x64 redirector cannot do; the feature
  // is simply inactive on Win64.
  Result            := nil;
end;

{$ELSE}
function RedirectOrgCall( OrgProc, NewProc: Pointer ): Pointer;
begin
  Result            := CreateOrgCallMethodPtr( GetActualAddr( OrgProc ) );
  RedirectOrg( OrgProc, NewProc );
end;
{$ENDIF}

procedure RestoreOrgCall( OrgProc, OrgCall: Pointer );
var
  StartCodeSize     : Integer;
  Buffer            : array[ 0..63 ] of Byte;
  RelPos            : Integer;
  OffsetTable       : TOffsetTable;
begin
  if OrgCall = nil then
    Exit;

  OrgProc           := GetActualAddr( OrgProc );
  var Redirect      := IndexOfOrgRedirect( OrgProc );
  if Redirect < 0 then
    Exit;

  StartCodeSize     := GetStartCodeSize( OrgCall, 5, @OffsetTable );
  Move( OrgCall^, Buffer[ 0 ], StartCodeSize );
  if OffsetTable.Offsets <> nil then // in 5 bytes only 1 call/jmp can be in it
  begin
    // Adjust the relative address to the original code position
    RelPos          := PByte( OffsetTable.Offsets[ 0 ] ) - PByte( OrgCall );
    PInteger( @Buffer[ RelPos ] )^ := OffsetTable.Offsets[ 0 ]^ - ( PByte( OrgProc ) - PByte( OrgCall ) );
  end;
  if RemovePatch( OrgProc, OrgRedirects[ Redirect ].Jump, SizeOf( TXRedirCode ), Buffer[ 0 ], StartCodeSize ) then
    Delete( OrgRedirects, Redirect, 1 );
end;

{$IFDEF CPUX64}
procedure RedirectOrg( OrgProc, NewProc: Pointer );
begin
  raise ENotSupportedException.Create( 'RedirectOrg writes a 32-bit jump, which cannot be relied on in a 64-bit process' );
end;

{$ELSE}
procedure RedirectOrg( OrgProc, NewProc: Pointer );
var
  StartCodeSize     : Integer;
  Buffer            : array[ 0..63 ] of Byte;
  I                 : Integer;
begin
  OrgProc           := GetActualAddr( OrgProc );
  NewProc           := GetActualAddr( NewProc );

  Buffer[ 0 ]       := $E9;
  PInteger( @Buffer[ 1 ] )^ := PByte( NewProc ) - ( PByte( OrgProc ) + 5 );
  var Live          := IndexOfLiveRedirect( OrgProc );
  if Live >= 0 then
  begin
    if not CompareMem( @Buffer, @OrgRedirects[ Live ].Jump, SizeOf( TXRedirCode ) ) then
      raise EArgumentException.Create( 'RedirectOrg: the function is still redirected to another one' );
    Exit;
  end;

  StartCodeSize     := GetStartCodeSize( OrgProc, 5 );
  var aOriginal: TBytes;
  SetLength( aOriginal, StartCodeSize );
  Move( OrgProc^, aOriginal[ 0 ], StartCodeSize );
  for I := 5 to StartCodeSize - 1 do
    Buffer[ I ]     := $90;
  // Only the jump and the padding inside the first eight bytes are written, in one locked
  // write: padding beyond that is unreachable after the jump, and leaving it untouched means no
  // thread still executing the old instructions there sees them change.
  if StartCodeSize > SizeOf( Int64 ) then
    StartCodeSize   := SizeOf( Int64 );
  if not PatchCodeAtomic( OrgProc, Buffer[ 0 ], StartCodeSize ) then
    RaiseLastOSError;

  var Redirect      := IndexOfOrgRedirect( OrgProc );
  if Redirect < 0 then
  begin
    Redirect        := Length( OrgRedirects );
    SetLength( OrgRedirects, Redirect + 1 );
    OrgRedirects[ Redirect ].OrgProc := OrgProc;
  end;
  Move( Buffer[ 0 ], OrgRedirects[ Redirect ].Jump, SizeOf( TXRedirCode ) );
  OrgRedirects[ Redirect ].Original := aOriginal;
end;
{$ENDIF}

function ReplaceRelCallOffset( CallJmpPtr: PByte; NewFunction: Pointer ): Pointer;
begin
  Result            := GetCallTargetAddress( CallJmpPtr );
  if Result <> nil then
  begin
    if Result <> NewFunction then
    begin
      var iDistance := NativeInt( NewFunction ) - NativeInt( CallJmpPtr + 5 );
{$IFDEF CPUX64}
      if iDistance <> Integer( iDistance ) then
        Exit( nil );
{$ENDIF}
      // Rewrite opcode and offset together in one locked write, so a thread executing the
      // call never sees half an offset.
      var aInstruction: array[ 0..4 ] of Byte;
      aInstruction[ 0 ] := CallJmpPtr^;
      PInteger( @aInstruction[ 1 ] )^ := Integer( iDistance );
      if not PatchCodeAtomic( CallJmpPtr, aInstruction[ 0 ], SizeOf( aInstruction ) ) then
        Result      := nil;
    end;
  end;
end;

function GetCallTargetAddress( CallJmpPtr: PByte ): Pointer;
begin
  if ( CallJmpPtr <> nil ) and ( CallJmpPtr^ in [ $E8, $E9 ] ) then
    Result          := Pointer( PByte( CallJmpPtr + 5 ) + PInteger( @CallJmpPtr[ 1 ] )^ )
  else
    Result          := nil;
end;

end.
