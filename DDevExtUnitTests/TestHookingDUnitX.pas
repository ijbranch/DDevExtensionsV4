{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>Hooking</c>: the instruction-length decoder that sizes Win32
/// trampolines, the redirection ref-count, and the full-replacement hook used by the three DFM
/// cleaners on both IDEs.  The hook tests patch functions inside this test executable.
/// </summary>
unit TestHookingDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising <c>Hooking</c>.</summary>
  [ TestFixture ]
  TTestHooking = class
  public
    /// <summary>
    /// Proves instructions with a SIB byte whose base is not EBP are measured in full: 2, 3 or
    /// 6 bytes of ModRM/SIB/displacement by Mod.  The decoder returned 1 for all three, so a
    /// trampoline built over such a prologue split an instruction.
    /// </summary>
    [ Test ]
    procedure TestModRmSibLengths;
    /// <summary>Proves the SIB forms the decoder already handled (base EBP) keep their lengths.</summary>
    [ Test ]
    procedure TestModRmSibEbpBaseUnchanged;
    /// <summary>
    /// Proves CodeRestore on a record that was never redirected leaves Count at 0.  It used to
    /// drop to -1, after which the next CodeRedirect only incremented it and installed nothing.
    /// </summary>
    [ Test ]
    procedure TestCodeRestoreWithoutRedirectKeepsCountZero;
    /// <summary>Proves CodeRestore raises, and still counts the hook as installed, when the original cannot be written back,
    /// whether our jump or another expert's patch is there: a hook that then called the original would call itself without
    /// end.  With the original there already there is nothing to write, and it does not raise.</summary>
    [ Test ]
    procedure TestCodeRestoreThatCannotWriteRaises;
    /// <summary>Proves InstallFullReplaceHook redirects the target and RemoveFullReplaceHook restores it.</summary>
    [ Test ]
    procedure TestFullReplaceHookInstallAndRemove;
    /// <summary>
    /// Proves a second InstallFullReplaceHook on a hook that is still installed is ignored, so
    /// one RemoveFullReplaceHook restores the original.  On Win64 the second install used to
    /// capture the jump itself as the "original" bytes, so the jump survived the removal.
    /// </summary>
    [ Test ]
    procedure TestFullReplaceHookDoubleInstall;
    /// <summary>
    /// Proves the bytes the full-replacement hook writes are exactly the documented patch - on
    /// Win64 the 14-byte <c>FF 25 00000000 &lt;abs64&gt;</c>, on Win32 the 5-byte <c>E9 rel32</c> - and
    /// that removal restores the original bytes verbatim.  Guards the self-loop write sequence,
    /// which changes only the order of the writes, never the result.
    /// </summary>
    [ Test ]
    procedure TestFullReplaceHookBytes;
    /// <summary>
    /// Proves <c>call dword ptr fs:[disp32]</c> ( 64 FF 15 disp32 ) is measured as 7 bytes.  It was
    /// counted as 6, one short, so a trampoline copied a split instruction.
    /// </summary>
    [ Test ]
    procedure TestFsCallLength;
    /// <summary>
    /// Proves FindMethodPtr, started part-way into an executable region, scans only what is left
    /// of it, tries no match whose tail would leave the region, and goes on to the next executable
    /// region.  It used the whole region's size from the start address, so it read into the
    /// inaccessible page beyond, raised, and found nothing.
    /// </summary>
    [ Test ]
    procedure TestFindMethodPtrStartsInsideRegion;
    /// <summary>
    /// Proves CreateOrgCallMethodPtr refuses a call from a worker thread: the trampoline block it
    /// carves from is unlocked, so two threads could be handed the same bytes.
    /// </summary>
    [ Test ]
    procedure TestCreateOrgCallMethodPtrRefusesWorkerThread;
    /// <summary>
    /// Proves a full-replacement hook another expert has patched over since is left alone, and can still be removed once
    /// that patch has gone.  Removal wrote our saved bytes back whatever was there, which destroyed the other hook.
    /// </summary>
    [ Test ]
    procedure TestFullReplaceHookLeavesForeignPatch;
    /// <summary>Proves an option's hook that could not be removed when the option was switched off, as another expert's patch
    /// sat on it, is removed when the plug-in unloads: the option was off already, so nothing was tried, and the jump led into
    /// the unloaded DLL.</summary>
    [ Test ]
    procedure TestHookOfAnOptionSwitchedOffIsRemovedAtUnload;
    /// <summary>Proves a form is saved without TextHeight while the option is on and with it again once it is off, and that a
    /// form file that holds one still loads while it is on.</summary>
    [ Test ]
    procedure TestTextHeightIsReadButNotWritten;
    /// <summary>Proves a full-replacement hook whose removal was refused is installed again when the other expert has put the
    /// function's original bytes back since: our record still said "installed", so nothing was done.</summary>
    [ Test ]
    procedure TestFullReplaceHookInstallsAfterTheOriginalCameBack;
    /// <summary>Proves the full-replacement hook says whether it is in: a function that cannot be patched ( here nil ) gives
    /// False, an install and one more on top of it True.</summary>
    [ Test ]
    procedure TestFullReplaceHookReportsWhetherItIsIn;
    /// <summary>Proves a suspended full-replacement hook lets the original run, and is in again afterwards; a second
    /// suspension or resumption changes nothing.  This is how a replacement calls the IDE's own function.</summary>
    [ Test ]
    procedure TestSuspendedHookLetsTheOriginalRun;
    /// <summary>Proves a hook removed while it is suspended ( the option switched off, the plug-in unloaded ) stays out when
    /// the call of the original ends.</summary>
    [ Test ]
    procedure TestHookRemovedWhileSuspendedStaysOut;
    /// <summary>Proves a hook installed again while it is suspended ( the option switched off and on during the call ) counts
    /// once: counted twice, the next call of the original would come back to the replacement without end.</summary>
    [ Test ]
    procedure TestHookInstalledWhileSuspendedIsInOnce;
    /// <summary>Proves the original runs also when another expert's patch lies on our jump, that its patch is back afterwards,
    /// and that our hook still comes out once that patch has gone.</summary>
    [ Test ]
    procedure TestSuspendPutsForeignPatchBack;
    /// <summary>Proves a hook removed while it is suspended puts another expert's patch back at once, and does not wait for the
    /// end of the call: that patch leads to our hook, which comes out when it has gone.</summary>
    [ Test ]
    procedure TestRemovalWhileSuspendedPutsForeignPatchBack;
    /// <summary>Proves our hook is not forgotten when another expert takes its patch off while ours is suspended, which writes
    /// our jump back: a later call still reaches the original, and the hook still comes out.</summary>
    [ Test ]
    procedure TestForeignPatchGoesDuringSuspension;
    /// <summary>Proves the same when the other expert puts its patch back itself while ours is suspended.</summary>
    [ Test ]
    procedure TestForeignPatchReturnsDuringSuspension;
    /// <summary>Proves a removal that another expert's patch had stopped is finished at the end of the suspension during which
    /// that patch went: otherwise the feature stays on although its option is off.</summary>
    [ Test ]
    procedure TestRefusedRemovalIsFinishedAfterSuspension;
    /// <summary>Proves suspending and resuming a hook that was never installed writes nothing.</summary>
    [ Test ]
    procedure TestSuspendWithoutHookDoesNothing;
    /// <summary>Proves a hook that cannot be taken out, because another expert has patched the function since and may call
    /// ours, keeps this module loaded, and that nothing else does: not a hook taken out, nor one whose function holds its
    /// original bytes again.  The module was unloaded with that jump still leading into it.</summary>
    [ Test ]
    procedure TestOnlyHookLeftBehindKeepsModuleLoaded;
{$IFDEF CPUX64}
    /// <summary>Proves the 32-bit jumps are refused in a 64-bit process where they would not arrive: RedirectOrg always, and
    /// a call re-pointed to a routine more than 2 GB away.  Both wrote a cut-off distance.</summary>
    [ Test ]
    procedure TestRel32RefusedOutOfReach;
{$ENDIF}
{$IFDEF CPUX86}
    /// <summary>Proves RedirectOrgCall switched off and on again while another expert's patch sits on ours leaves both hooks
    /// as they were and returns the first trampoline.  It made a new one from the other expert's jump, which leads back to
    /// our hook, so a call never ended.</summary>
    [ Test ]
    procedure TestRedirectOrgCallAgainUnderForeignPatch;
    /// <summary>Proves the same for RedirectOrg, which callers that kept their trampoline use: it wrote over the other
    /// expert's patch.</summary>
    [ Test ]
    procedure TestRedirectOrgAgainUnderForeignPatch;
    /// <summary>Proves RedirectOrgCall and CodeRedirect install again when the other expert has put the function's original
    /// bytes back since a refused removal: then our hook is not there any more, whatever the record says.</summary>
    [ Test ]
    procedure TestRedirectsInstallAfterTheOriginalCameBack;
    /// <summary>Proves RedirectOrg refuses another replacement for a function it still redirects, as that one would never
    /// be called.</summary>
    [ Test ]
    procedure TestRedirectOrgRefusesAnotherReplacement;
    /// <summary>Proves the same for RemoveCodeRedirect, and that CodeRestore, which a hook uses to call the original for a
    /// moment, still writes the original back.</summary>
    [ Test ]
    procedure TestRemoveCodeRedirectLeavesForeignPatch;
    /// <summary>Proves a redirection whose removal was refused can be switched on again: one CodeRestore then still gives
    /// the original back.  It was counted twice, so a hook calling its original came back to itself for ever.</summary>
    [ Test ]
    procedure TestRedirectAfterRefusedRemovalIsNotNested;
    /// <summary>Proves a hook of ours that steps aside to call the original leaves another expert's patch on top of it in
    /// place: it wrote the original back and then its own jump, so the other hook was gone after one call.</summary>
    [ Test ]
    procedure TestStepAsideKeepsForeignPatch;
    /// <summary>Proves the same after a refused removal, and that our hook, switched off, is not put back by such a call.
    /// </summary>
    [ Test ]
    procedure TestStepAsideAfterRefusedRemoval;
    /// <summary>Proves our hook goes on working when the other expert takes its patch out, writing our jump back, while our
    /// hook has stepped aside: our own jump was then taken for the original, and the next call never ended.</summary>
    [ Test ]
    procedure TestForeignPatchGoesWhileAside;
    /// <summary>Proves the same when the other expert puts its own patch back while our hook has stepped aside.</summary>
    [ Test ]
    procedure TestForeignPatchReturnsWhileAside;
    /// <summary>Proves that, when our hook was switched off before, it is really out then: its jump was left behind and
    /// forgotten, leading into a DLL that is unloaded later.</summary>
    [ Test ]
    procedure TestForeignPatchGoesWhileAsideAfterRefusedRemoval;
    /// <summary>Proves the same for RestoreOrgCall, and that a second RestoreOrgCall does nothing.</summary>
    [ Test ]
    procedure TestRestoreOrgCallLeavesForeignPatch;
    /// <summary>
    /// Proves hooking a function again after it was restored reuses its trampoline, that the trampoline still calls the
    /// original, and that its memory is execute-read: each switching on used to take new memory, writable and executable
    /// for good.
    /// </summary>
    [ Test ]
    procedure TestTrampolineReusedAndNotWritable;
{$ENDIF CPUX86}
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, Hooking, ModulePin, RemoveExplicitProperty,
  RemoveTextHeightProperty;

{$O-} // keep the hook targets as real, separate functions of comfortable length

/// <summary>Hook target: returns 1 + A * 3 through a short loop, so its body is well over 14 bytes.</summary>
/// <param name="A">Input value.</param>
/// <returns>1 + A * 3.</returns>
function TargetFunction( A: Integer ): Integer;
begin
  Result            := 1;
  for var iIndex: Integer := 1 to 3 do
    Result          := Result + A;
end;

/// <summary>Replacement for TargetFunction: returns -A, so a redirected call is obvious.</summary>
/// <param name="A">Input value.</param>
/// <returns>-A.</returns>
function ReplacementFunction( A: Integer ): Integer;
begin
  Result            := -A;
end;

{$O+}

type
  /// <summary>Signature of TargetFunction, called through a variable so the call is not inlined.</summary>
  TIntFunction = function( A: Integer ): Integer;

/// <summary>Calls TargetFunction through a procedure variable.</summary>
/// <param name="A">Input value.</param>
/// <returns>Whatever the (possibly redirected) target returns.</returns>
function CallTarget( A: Integer ): Integer;
begin
  var fTarget: TIntFunction := TargetFunction;
  Result            := fTarget( A );
end;

/// <summary>Returns GetStartCodeSize( Bytes, 1 ): the length of the first instruction in Bytes.</summary>
/// <param name="Bytes">Machine code, padded with RET.</param>
/// <returns>Length of the first instruction.</returns>
function FirstInstructionLength( const Bytes: array of Byte ): Integer;
begin
  var aCode: TBytes;
  SetLength( aCode, Length( Bytes ) + 16 );
  FillChar( aCode[ 0 ], Length( aCode ), $C3 );
  Move( Bytes[ 0 ], aCode[ 0 ], Length( Bytes ) );
  Result            := GetStartCodeSize( @aCode[ 0 ], 1 );
end;

/// <summary>Writes one byte of code, as another expert's patch would.</summary>
/// <param name="Proc">The code.</param>
/// <param name="Value">The byte.</param>
/// <returns>The byte that was there.</returns>
function PatchFirstByte( Proc: Pointer; Value: Byte ): Byte;
begin
  Result            := PByte( Proc )^;
  var iProtect: DWORD;
  if not VirtualProtect( Proc, 1, PAGE_EXECUTE_READWRITE, iProtect ) then
    RaiseLastOSError;
  PByte( Proc )^    := Value;
  if not VirtualProtect( Proc, 1, iProtect, iProtect ) then
    RaiseLastOSError;
  FlushInstructionCache( GetCurrentProcess, Proc, 1 );
end;

procedure TTestHooking.TestModRmSibLengths;
begin
  Assert.AreEqual( 4, FirstInstructionLength( [ $0F, $B6, $04, $24 ] ), 'movzx eax, byte ptr [esp]' );
  Assert.AreEqual( 5, FirstInstructionLength( [ $0F, $B6, $44, $24, $04 ] ), 'movzx eax, byte ptr [esp+4]' );
  Assert.AreEqual( 8, FirstInstructionLength( [ $0F, $B7, $84, $24, $10, $00, $00, $00 ] ), 'movzx eax, word ptr [esp+$10]' );
end;

procedure TTestHooking.TestModRmSibEbpBaseUnchanged;
begin
  Assert.AreEqual( 8, FirstInstructionLength( [ $0F, $B6, $04, $25, $00, $10, $00, $00 ] ), 'movzx eax, byte ptr [$1000] via SIB' );
  Assert.AreEqual( 4, FirstInstructionLength( [ $0F, $B6, $45, $08 ] ), 'movzx eax, byte ptr [ebp+8] (no SIB)' );
end;

procedure TTestHooking.TestCodeRestoreWithoutRedirectKeepsCountZero;
begin
  var rData: TRedirectCode;
  FillChar( rData, SizeOf( rData ), 0 );
  CodeRestore( rData );
  Assert.AreEqual( 0, rData.Count );

  // A probe: RealProc points at known bytes and Code holds others.  With no redirect ( Count 0 ) a restore must
  // write nothing there; reading Count alone cannot see a write.
  var aTarget: array[ 0..15 ] of Byte;
  FillChar( aTarget, SizeOf( aTarget ), $CC );
  FillChar( rData, SizeOf( rData ), 0 );
  rData.RealProc    := @aTarget[ 0 ];
  FillChar( rData.Code, SizeOf( rData.Code ), $90 );
  CodeRestore( rData );
  for var I := Low( aTarget ) to High( aTarget ) do
    Assert.AreEqual<Byte>( $CC, aTarget[ I ], Format( 'byte %d of the target was written', [ I ] ) );
  Assert.AreEqual( 0, rData.Count, 'the count stays at zero' );
end;

procedure TTestHooking.TestCodeRestoreThatCannotWriteRaises;
const
  cJump             : Int64 = $1090901122334455;
  cOriginal         : Int64 = $5566778899AABBCC;
  cForeign          : Int64 = $0102030405060708;
begin
  // A second, read-only view of the memory: Windows refuses to make it writable
  var hMap          := CreateFileMapping( INVALID_HANDLE_VALUE, nil, PAGE_READWRITE, 0, 4096, nil );
  if hMap = 0 then
    RaiseLastOSError;
  try
    var pWrite: PInt64 := MapViewOfFile( hMap, FILE_MAP_WRITE, 0, 0, 0 );
    var pRead: PInt64 := MapViewOfFile( hMap, FILE_MAP_READ, 0, 0, 0 );
    try
      Assert.IsTrue( ( pWrite <> nil ) and ( pRead <> nil ), 'both views' );
      for var iThere in [ cJump, cForeign ] do
      begin
        pWrite^     := iThere;
        var rData: TRedirectCode;
        FillChar( rData, SizeOf( rData ), 0 );
        rData.RealProc := pRead;
        rData.Count := 1;
        Move( cJump, rData.Jump, SizeOf( rData.Jump ) );
        rData.Code2 := cOriginal;
        var bRaised := False;
        try
          CodeRestore( rData );
        except
          on E: EOSError do
            bRaised := True;
        end;
        Assert.IsTrue( bRaised, 'raised' );
        Assert.AreEqual( 1, rData.Count, 'still installed' );
        Assert.IsFalse( rData.Suspended, 'not suspended' );
        pWrite^     := cOriginal;
        CodeRestore( rData );
        Assert.AreEqual( 0, rData.Count, 'the original is there' );
      end;
    finally
      UnmapViewOfFile( pRead );
      UnmapViewOfFile( pWrite );
    end;
  finally
    CloseHandle( hMap );
  end;
end;

procedure TTestHooking.TestFullReplaceHookInstallAndRemove;
begin
  Assert.AreEqual( 7, CallTarget( 2 ), 'Before the hook' );

  var rHook: TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  try
    Assert.AreEqual( -2, CallTarget( 2 ), 'While hooked' );
  finally
    RemoveFullReplaceHook( rHook );
  end;
  Assert.AreEqual( 7, CallTarget( 2 ), 'After removal' );
end;

procedure TTestHooking.TestFullReplaceHookReportsWhetherItIsIn;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  Assert.IsFalse( InstallFullReplaceHook( nil, @ReplacementFunction, rHook ), 'nothing to patch' );
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ), 'installed' );
  try
    Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ), 'still installed' );
  finally
    RemoveFullReplaceHook( rHook );
  end;
end;

procedure TTestHooking.TestSuspendedHookLetsTheOriginalRun;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  try
    SuspendFullReplaceHook( rHook );
    Assert.AreEqual( 7, CallTarget( 2 ), 'suspended' );
    SuspendFullReplaceHook( rHook );
    Assert.AreEqual( 7, CallTarget( 2 ), 'suspended twice' );
    ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
    Assert.AreEqual( -2, CallTarget( 2 ), 'resumed' );
  finally
    RemoveFullReplaceHook( rHook );
  end;
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
end;

procedure TTestHooking.TestHookRemovedWhileSuspendedStaysOut;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  SuspendFullReplaceHook( rHook );
  RemoveFullReplaceHook( rHook );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iResult       := CallTarget( 2 );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual( 7, iResult, 'still out' );
end;

procedure TTestHooking.TestSuspendPutsForeignPatchBack;
const
  cForeign          = $CC;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  try
    var iOurs       := PatchFirstByte( @TargetFunction, cForeign );
    try
      SuspendFullReplaceHook( rHook );
      Assert.AreEqual( 7, CallTarget( 2 ), 'the original runs' );
      ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
      Assert.AreEqual<Byte>( cForeign, PByte( @TargetFunction )^, 'the other patch is back' );
    finally
      PatchFirstByte( @TargetFunction, iOurs );
    end;
    Assert.AreEqual( -2, CallTarget( 2 ), 'ours is under it' );
  finally
    RemoveFullReplaceHook( rHook );
  end;
  Assert.AreEqual( 7, CallTarget( 2 ), 'and comes out' );
end;

type
  /// <summary>The first bytes of the target, as many as either platform's jump covers.</summary>
  TEntryBytes = array[ 0..13 ] of Byte;

/// <summary>Reads them.</summary>
/// <returns>The bytes.</returns>
function EntryBytes: TEntryBytes;
begin
  Move( PByte( @TargetFunction )^, Result, SizeOf( Result ) );
end;

/// <summary>Writes them, as another expert does that patches the function or takes its patch out.</summary>
/// <param name="ABytes">The bytes.</param>
procedure WriteEntry( const ABytes: TEntryBytes );
begin
  var iWritten: SIZE_T;
  if not WriteProcessMemory( GetCurrentProcess, @TargetFunction, @ABytes, SizeOf( ABytes ), iWritten ) then
    RaiseLastOSError;
  FlushInstructionCache( GetCurrentProcess, @TargetFunction, SizeOf( ABytes ) );
end;

procedure TTestHooking.TestRemovalWhileSuspendedPutsForeignPatchBack;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  var aOriginal     := EntryBytes;
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  var aOurs         := EntryBytes;
  PatchFirstByte( @TargetFunction, $CC );
  SuspendFullReplaceHook( rHook );
  RemoveFullReplaceHook( rHook );
  var iFirst        := PByte( @TargetFunction )^;
  WriteEntry( aOurs );
  RemoveFullReplaceHook( rHook );
  var iRemoved      := CallTarget( 2 );
  WriteEntry( aOriginal ); // whatever happened, the other tests need it
  Assert.AreEqual<Byte>( $CC, iFirst, 'the other patch is back' );
  Assert.AreEqual( 7, iRemoved, 'removed' );
end;

procedure TTestHooking.TestForeignPatchGoesDuringSuspension;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  var aOriginal     := EntryBytes;
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  var aOurs         := EntryBytes;
  PatchFirstByte( @TargetFunction, $CC );
  SuspendFullReplaceHook( rHook );
  WriteEntry( aOurs );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iHooked       := CallTarget( 2 );
  SuspendFullReplaceHook( rHook );
  var iSuspended    := CallTarget( 2 );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  RemoveFullReplaceHook( rHook );
  var iRemoved      := CallTarget( 2 );
  WriteEntry( aOriginal ); // whatever happened, the other tests need it
  Assert.AreEqual( -2, iHooked, 'ours is in' );
  Assert.AreEqual( 7, iSuspended, 'the next call reaches the original' );
  Assert.AreEqual( 7, iRemoved, 'removed' );
end;

procedure TTestHooking.TestForeignPatchReturnsDuringSuspension;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  var aOriginal     := EntryBytes;
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  var aOurs         := EntryBytes;
  PatchFirstByte( @TargetFunction, $CC );
  var aForeign      := EntryBytes;
  SuspendFullReplaceHook( rHook );
  WriteEntry( aForeign );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iFirst        := PByte( @TargetFunction )^;
  WriteEntry( aOurs );
  SuspendFullReplaceHook( rHook );
  var iSuspended    := CallTarget( 2 );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  RemoveFullReplaceHook( rHook );
  var iRemoved      := CallTarget( 2 );
  WriteEntry( aOriginal ); // whatever happened, the other tests need it
  Assert.AreEqual<Byte>( $CC, iFirst, 'the other patch stays' );
  Assert.AreEqual( 7, iSuspended, 'the next call reaches the original' );
  Assert.AreEqual( 7, iRemoved, 'removed' );
end;

procedure TTestHooking.TestRefusedRemovalIsFinishedAfterSuspension;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  var aOriginal     := EntryBytes;
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  var aOurs         := EntryBytes;
  PatchFirstByte( @TargetFunction, $CC );
  RemoveFullReplaceHook( rHook );
  var iRefused      := PByte( @TargetFunction )^;
  SuspendFullReplaceHook( rHook );
  WriteEntry( aOurs );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iAfter        := CallTarget( 2 );
  WriteEntry( aOriginal ); // whatever happened, the other tests need it
  Assert.AreEqual<Byte>( $CC, iRefused, 'the probe: the removal was refused' );
  Assert.AreEqual( 7, iAfter, 'ours is out' );
end;

procedure TTestHooking.TestOnlyHookLeftBehindKeepsModuleLoaded;
const
  cForeign          = $CC;
  cLongestJump      = 14;
begin
  var aOriginal: array[ 0..cLongestJump - 1 ] of Byte;
  Move( PByte( @TargetFunction )^, aOriginal[ 0 ], SizeOf( aOriginal ) );
  var rHook: TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  var iBefore       := KeepLoadedRequests;
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual( iBefore, KeepLoadedRequests, 'taken out' );

  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  for var I := 0 to High( aOriginal ) do
    PatchFirstByte( PByte( @TargetFunction ) + I, aOriginal[ I ] );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual( iBefore, KeepLoadedRequests, 'the original was back already' );

  FillChar( rHook, SizeOf( rHook ), 0 );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iOurs         := PatchFirstByte( @TargetFunction, cForeign );
  RemoveFullReplaceHook( rHook );
  PatchFirstByte( @TargetFunction, iOurs );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed in the end' );
  Assert.AreEqual( iBefore + 1, KeepLoadedRequests, 'left behind once' );
end;

procedure TTestHooking.TestSuspendWithoutHookDoesNothing;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  SuspendFullReplaceHook( rHook );
  Assert.AreEqual( 7, CallTarget( 2 ) );
  ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iResult       := CallTarget( 2 );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual( 7, iResult, 'nothing was installed by the resumption' );
end;

procedure TTestHooking.TestHookInstalledWhileSuspendedIsInOnce;
begin
  var rHook         : TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ) );
  try
    SuspendFullReplaceHook( rHook );
    Assert.IsTrue( InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook ), 'installed again' );
    ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
    Assert.AreEqual( -2, CallTarget( 2 ), 'in' );
    SuspendFullReplaceHook( rHook );
    Assert.AreEqual( 7, CallTarget( 2 ), 'one suspension still reaches the original' );
    ResumeFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  finally
    RemoveFullReplaceHook( rHook );
  end;
  Assert.AreEqual( 7, CallTarget( 2 ), 'one removal takes it out' );
end;

{$IFDEF CPUX64}
procedure TTestHooking.TestRel32RefusedOutOfReach;
begin
  Assert.WillRaise(
    procedure
    begin
      RedirectOrg( @TargetFunction, @ReplacementFunction );
    end, ENotSupportedException );

  var pCode         := PByte( VirtualAlloc( nil, 4096, MEM_RESERVE or MEM_COMMIT, PAGE_EXECUTE_READWRITE ) );
  Assert.IsNotNull( pCode, 'VirtualAlloc' );
  try
    pCode^          := $E8; // call, to the instruction after it
    PInteger( pCode + 1 )^ := 0;
    Assert.IsNull( ReplaceRelCallOffset( pCode, Pointer( NativeUInt( pCode ) + 5 + $80000000 ) ), 'just out of reach' );
    Assert.AreEqual( 0, PInteger( pCode + 1 )^, 'nothing written' );
    Assert.AreEqual( NativeUInt( pCode + 5 ), NativeUInt( ReplaceRelCallOffset( pCode, pCode + 5 + $7FFFFFFF ) ), 'just within' );
    Assert.AreEqual( MaxInt, PInteger( pCode + 1 )^ );
  finally
    VirtualFree( pCode, 0, MEM_RELEASE );
  end;
end;
{$ENDIF}

procedure TTestHooking.TestFullReplaceHookDoubleInstall;
begin
  var rHook: TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  try
    Assert.AreEqual( -2, CallTarget( 2 ), 'While hooked' );
  finally
    RemoveFullReplaceHook( rHook );
  end;
  Assert.AreEqual( 7, CallTarget( 2 ), 'One removal must restore the original after a repeated install' );
end;

procedure TTestHooking.TestFullReplaceHookBytes;
const
{$IFDEF CPUX64}
  cPatchSize        = 14;
{$ELSE}
  cPatchSize        = 5;
{$ENDIF CPUX64}
begin
  var aOriginal: array[ 0..cPatchSize - 1 ] of Byte;
  Move( PByte( @TargetFunction )^, aOriginal[ 0 ], cPatchSize );

  var aExpected: array[ 0..cPatchSize - 1 ] of Byte;
{$IFDEF CPUX64}
  aExpected[ 0 ]    := $FF;
  aExpected[ 1 ]    := $25;
  PInteger( @aExpected[ 2 ] )^ := 0;
  PPointer( @aExpected[ 6 ] )^ := @ReplacementFunction;
{$ELSE}
  aExpected[ 0 ]    := $E9;
  PInteger( @aExpected[ 1 ] )^ := PByte( @ReplacementFunction ) - ( PByte( @TargetFunction ) + 5 );
{$ENDIF CPUX64}

  var rHook: TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  try
    Assert.IsTrue( CompareMem( @TargetFunction, @aExpected[ 0 ], cPatchSize ), 'Installed bytes differ from the documented patch' );
  finally
    RemoveFullReplaceHook( rHook );
  end;
  Assert.IsTrue( CompareMem( @TargetFunction, @aOriginal[ 0 ], cPatchSize ), 'Removal did not restore the original bytes' );
end;

procedure TTestHooking.TestFsCallLength;
begin
  Assert.AreEqual( 7, FirstInstructionLength( [ $64, $FF, $15, $00, $00, $00, $00 ] ), 'call dword ptr fs:[0]' );
end;

procedure TTestHooking.TestFindMethodPtrStartsInsideRegion;
const
  cPage             = 4096;
  cPattern          : array[ 0..4 ] of Byte = ( $12, $34, $56, $78, $9A );
begin
  // Three pages of one allocation: executable, inaccessible, executable with the pattern.
  var pBase         := PByte( VirtualAlloc( nil, 3 * cPage, MEM_RESERVE or MEM_COMMIT, PAGE_READWRITE ) );
  Assert.IsNotNull( pBase, 'VirtualAlloc' );
  try
    Move( cPattern[ 0 ], ( pBase + 2 * cPage + 10 )^, Length( cPattern ) );
    // The pattern's first byte as the first page's last: a match tried there runs into page two.
    ( pBase + cPage - 1 )^ := cPattern[ 0 ];
    var iOld        : DWORD;
    Assert.IsTrue( VirtualProtect( pBase, cPage, PAGE_EXECUTE_READ, iOld ), 'protect page 1' );
    Assert.IsTrue( VirtualProtect( pBase + cPage, cPage, PAGE_NOACCESS, iOld ), 'protect page 2' );
    Assert.IsTrue( VirtualProtect( pBase + 2 * cPage, cPage, PAGE_EXECUTE_READ, iOld ), 'protect page 3' );

    var pFound      := FindMethodPtr( pBase + 100, [ $12, $34, $56, $78, $9A ] );
    Assert.AreEqual( NativeUInt( pBase + 2 * cPage + 10 ), NativeUInt( pFound ), 'pattern in the third page' );
  finally
    VirtualFree( pBase, 0, MEM_RELEASE );
  end;
end;

procedure TTestHooking.TestCreateOrgCallMethodPtrRefusesWorkerThread;
begin
  var sMessage      := '';
  var oThread       := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        CreateOrgCallMethodPtr( @TargetFunction );
        sMessage    := 'no exception';
      except
        on E: Exception do
          sMessage  := E.Message;
      end;
    end );
  oThread.FreeOnTerminate := False;
  try
    oThread.Start;
    oThread.WaitFor;
  finally
    oThread.Free;
  end;
  Assert.Contains( sMessage, 'main thread' );
end;

procedure TTestHooking.TestFullReplaceHookLeavesForeignPatch;
const
  cForeign          = $C3; // ret
begin
  var rHook: TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iOurs         := PatchFirstByte( @TargetFunction, cForeign );
  RemoveFullReplaceHook( rHook );
  var iThere        := PByte( @TargetFunction )^;
  PatchFirstByte( @TargetFunction, iOurs );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual<Byte>( cForeign, iThere, 'the other patch stays' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed once the other patch has gone' );
end;

type
  /// <summary>Gives access to the method the option patches.</summary>
  TOpenControl = class( TControl );

procedure TTestHooking.TestHookOfAnOptionSwitchedOffIsRemovedAtUnload;
const
  cForeign          = $C3; // ret
begin
  var pPatched: PInt64 := GetActualAddr( @TOpenControl.DefineProperties );
  var iOriginal     := pPatched^;
  SetRemoveExplicitPropertyActive( True );
  var iHooked       := pPatched^;
  var iOurs         := PatchFirstByte( pPatched, cForeign );
  SetRemoveExplicitPropertyActive( False );
  PatchFirstByte( pPatched, iOurs );
  var iLeft         := pPatched^;
  SetRemoveExplicitPropertyActive( False );
  Assert.AreNotEqual( iOriginal, iHooked, 'hooked' );
  Assert.AreEqual( iHooked, iLeft, 'left while the other patch was there' );
  Assert.AreEqual( iOriginal, pPatched^, 'removed at unload' );
end;

/// <summary>A component as its form file would hold it.</summary>
/// <param name="AComponent">The component.</param>
/// <returns>The text form.</returns>
function FormTextOf( AComponent: TComponent ): string;
begin
  var oBinary       := TMemoryStream.Create;
  var oText         := TStringStream.Create( '' );
  try
    oBinary.WriteComponent( AComponent );
    oBinary.Position := 0;
    ObjectBinaryToText( oBinary, oText );
    Result          := oText.DataString;
  finally
    oText.Free;
    oBinary.Free;
  end;
end;

/// <summary>Reads a component's properties from a form file's text.</summary>
/// <param name="AText">The text form.</param>
/// <param name="AComponent">The component to fill.</param>
procedure ReadFormText( const AText: string; AComponent: TComponent );
begin
  var oText         := TStringStream.Create( AText );
  var oBinary       := TMemoryStream.Create;
  try
    ObjectTextToBinary( oText, oBinary );
    oBinary.Position := 0;
    oBinary.ReadComponent( AComponent );
  finally
    oBinary.Free;
    oText.Free;
  end;
end;

procedure TTestHooking.TestTextHeightIsReadButNotWritten;
begin
  var oForm         := TForm.CreateNew( nil );
  var oRead         := TForm.CreateNew( nil );
  try
    oForm.Caption   := 'Saved';
    var sPlain      := FormTextOf( oForm );
    SetRemoveTextHeightPropertyActive( True );
    try
      Assert.DoesNotContain( FormTextOf( oForm ), 'TextHeight', 'while the option is on' );
      ReadFormText( sPlain, oRead );
    finally
      SetRemoveTextHeightPropertyActive( False );
    end;
    Assert.Contains( sPlain, 'TextHeight', 'before' );
    Assert.AreEqual( 'Saved', oRead.Caption, 'a file with TextHeight loads' );
    Assert.Contains( FormTextOf( oForm ), 'TextHeight', 'after' );
  finally
    oRead.Free;
    oForm.Free;
  end;
end;

procedure TTestHooking.TestFullReplaceHookInstallsAfterTheOriginalCameBack;
const
  cForeign          = $C3; // ret
  cPatched          = 14; // the bytes the hook writes on Win64
begin
  var rHook: TFullReplaceHook;
  FillChar( rHook, SizeOf( rHook ), 0 );
  var aOriginal: array[ 0..cPatched - 1 ] of Byte;
  Move( PByte( @TargetFunction )^, aOriginal, cPatched );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  PatchFirstByte( @TargetFunction, cForeign );
  RemoveFullReplaceHook( rHook );
  for var iIndex := 0 to cPatched - 1 do
    PatchFirstByte( PByte( @TargetFunction ) + iIndex, aOriginal[ iIndex ] );
  InstallFullReplaceHook( @TargetFunction, @ReplacementFunction, rHook );
  var iHooked       := CallTarget( 2 );
  RemoveFullReplaceHook( rHook );
  Assert.AreEqual( -2, iHooked, 'installed again' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
end;

{$IFDEF CPUX86}
var
  /// <summary>The original our chained hook calls.</summary>
  OurOriginal: TIntFunction;
  /// <summary>How deep OurHook is in itself.</summary>
  OurDepth: Integer;

/// <summary>A hook of ours that calls the original: adds 1000.</summary>
/// <param name="A">Input value.</param>
/// <returns>The original's result + 1000; -1000000 when the original leads back here.</returns>
function OurHook( A: Integer ): Integer;
begin
  if OurDepth > 3 then
    Exit( -1000000 );
  Inc( OurDepth );
  try
    Result          := OurOriginal( A ) + 1000;
  finally
    Dec( OurDepth );
  end;
end;

/// <summary>The other expert's hook: adds 100.  It was put on top of ours, so its "original" is our jump, which leads to
/// OurHook.</summary>
/// <param name="A">Input value.</param>
/// <returns>What our hook returns + 100.</returns>
function ForeignHook( A: Integer ): Integer;
begin
  Result            := OurHook( A ) + 100;
end;

type
  /// <summary>The first bytes of a function, as many as a jump takes.</summary>
  TJumpBytes = array[ 0..4 ] of Byte;

/// <summary>Writes the first bytes of TargetFunction, as another expert does.</summary>
/// <param name="ABytes">The bytes.</param>
/// <returns>The bytes that were there.</returns>
function WriteTarget( const ABytes: TJumpBytes ): TJumpBytes;
begin
  for var iIndex := 0 to High( ABytes ) do
    Result[ iIndex ] := PatchFirstByte( PByte( @TargetFunction ) + iIndex, ABytes[ iIndex ] );
end;

/// <summary>The jump the other expert writes at TargetFunction.</summary>
/// <returns>A jump to ForeignHook.</returns>
function ForeignJump: TJumpBytes;
begin
  Result[ 0 ]       := $E9;
  PInteger( @Result[ 1 ] )^ := PByte( @ForeignHook ) - ( PByte( @TargetFunction ) + SizeOf( Result ) );
end;

procedure TTestHooking.TestRedirectOrgCallAgainUnderForeignPatch;
begin
  var pFirst        := RedirectOrgCall( @TargetFunction, @OurHook );
  @OurOriginal      := pFirst;
  var aOurs         := WriteTarget( ForeignJump );
  var iBoth         := CallTarget( 2 );
  RestoreOrgCall( @TargetFunction, pFirst );
  @OurOriginal      := RedirectOrgCall( @TargetFunction, @OurHook );
  var iAgain        := CallTarget( 2 );
  WriteTarget( aOurs );
  var iOurs         := CallTarget( 2 );
  RestoreOrgCall( @TargetFunction, pFirst );
  Assert.AreEqual( 1107, iBoth, 'both hooks, before' );
  Assert.AreEqual( 1107, iAgain, 'both hooks, switched off and on again' );
  Assert.AreEqual<NativeUInt>( NativeUInt( pFirst ), NativeUInt( @OurOriginal ), 'the same trampoline' );
  Assert.AreEqual( 1007, iOurs, 'ours alone, when the other patch goes' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
end;

procedure TTestHooking.TestRedirectOrgAgainUnderForeignPatch;
begin
  @OurOriginal      := RedirectOrgCall( @TargetFunction, @OurHook );
  var aOurs         := WriteTarget( ForeignJump );
  RestoreOrgCall( @TargetFunction, @OurOriginal );
  RedirectOrg( @TargetFunction, @OurHook );
  var iAgain        := CallTarget( 2 );
  WriteTarget( aOurs );
  RestoreOrgCall( @TargetFunction, @OurOriginal );
  Assert.AreEqual( 1107, iAgain, 'the other patch stays' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
end;

procedure TTestHooking.TestRedirectsInstallAfterTheOriginalCameBack;
begin
  var aOriginal: TJumpBytes;
  Move( PByte( @TargetFunction )^, aOriginal, SizeOf( aOriginal ) );

  @OurOriginal      := RedirectOrgCall( @TargetFunction, @OurHook );
  WriteTarget( ForeignJump );
  RestoreOrgCall( @TargetFunction, @OurOriginal );
  WriteTarget( aOriginal );
  @OurOriginal      := RedirectOrgCall( @TargetFunction, @OurHook );
  var iRedirectOrg  := CallTarget( 2 );
  RestoreOrgCall( @TargetFunction, @OurOriginal );

  var rData: TRedirectCode;
  FillChar( rData, SizeOf( rData ), 0 );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  WriteTarget( ForeignJump );
  RemoveCodeRedirect( rData );
  WriteTarget( aOriginal );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  var iCodeRedirect := CallTarget( 2 );
  CodeRestore( rData );
  Assert.AreEqual( 1007, iRedirectOrg, 'RedirectOrgCall' );
  Assert.AreEqual( -2, iCodeRedirect, 'CodeRedirect' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'one CodeRestore takes it out' );
  Assert.AreEqual( 0, rData.Count );
end;

procedure TTestHooking.TestRedirectOrgRefusesAnotherReplacement;
begin
  var pOriginal     := RedirectOrgCall( @TargetFunction, @OurHook );
  try
    Assert.WillRaise(
      procedure
      begin
        RedirectOrg( @TargetFunction, @ReplacementFunction );
      end, EArgumentException );
  finally
    RestoreOrgCall( @TargetFunction, pOriginal );
  end;
end;

procedure TTestHooking.TestRemoveCodeRedirectLeavesForeignPatch;
const
  cForeign          = $C3; // ret
begin
  var rData: TRedirectCode;
  FillChar( rData, SizeOf( rData ), 0 );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  var iOurs         := PatchFirstByte( @TargetFunction, cForeign );
  RemoveCodeRedirect( rData );
  var iThere        := PByte( @TargetFunction )^;
  PatchFirstByte( @TargetFunction, iOurs );
  var iHooked       := CallTarget( 2 );
  CodeRestore( rData );
  var iSuspended    := CallTarget( 2 );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  RemoveCodeRedirect( rData );
  Assert.AreEqual<Byte>( cForeign, iThere, 'the other patch stays' );
  Assert.AreEqual( -2, iHooked, 'still hooked when the other patch goes' );
  Assert.AreEqual( 7, iSuspended, 'CodeRestore gives the original back' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
  Assert.AreEqual( 0, rData.Count );
end;

procedure TTestHooking.TestRedirectAfterRefusedRemovalIsNotNested;
const
  cForeign          = $C3; // ret
begin
  var rData: TRedirectCode;
  FillChar( rData, SizeOf( rData ), 0 );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  var iOurs         := PatchFirstByte( @TargetFunction, cForeign );
  RemoveCodeRedirect( rData );
  PatchFirstByte( @TargetFunction, iOurs );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  var iHooked       := CallTarget( 2 );
  CodeRestore( rData );
  var iSuspended    := CallTarget( 2 );
  CodeRedirect( @TargetFunction, @ReplacementFunction, rData );
  RemoveCodeRedirect( rData );
  Assert.AreEqual( -2, iHooked, 'on again' );
  Assert.AreEqual( 7, iSuspended, 'one CodeRestore gives the original back' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
  Assert.AreEqual( 0, rData.Count );
end;

var
  /// <summary>The redirection of the hook that steps aside.</summary>
  AsideData: TRedirectCode;
  /// <summary>How deep AsideHook is in itself.</summary>
  AsideDepth: Integer;
  /// <summary>True to have the other expert write AsideBytes while the original runs.</summary>
  AsideWrites: Boolean;
  /// <summary>What the other expert writes then.</summary>
  AsideBytes: TJumpBytes;

/// <summary>A hook of ours that steps aside to call the original: adds 1000.</summary>
/// <param name="A">Input value.</param>
/// <returns>The original's result + 1000; -1000000 when the original leads back here.</returns>
function AsideHook( A: Integer ): Integer;
begin
  if AsideDepth > 3 then
    Exit( -1000000 );
  Inc( AsideDepth );
  CodeRestore( AsideData );
  try
    Result          := CallTarget( A ) + 1000;
    if AsideWrites then
      WriteTarget( AsideBytes );
    AsideWrites     := False;
  finally
    CodeRedirect( @TargetFunction, @AsideHook, AsideData );
    Dec( AsideDepth );
  end;
end;

/// <summary>The other expert's hook on top of AsideHook: adds 100.</summary>
/// <param name="A">Input value.</param>
/// <returns>What our hook returns + 100.</returns>
function ForeignOverAside( A: Integer ): Integer;
begin
  Result            := AsideHook( A ) + 100;
end;

/// <summary>Installs AsideHook and the other expert's patch on top of it.</summary>
/// <returns>Our jump, which the other patch was written over.</returns>
function InstallAsideUnderForeign: TJumpBytes;
begin
  FillChar( AsideData, SizeOf( AsideData ), 0 );
  CodeRedirect( @TargetFunction, @AsideHook, AsideData );
  var aJump: TJumpBytes;
  aJump[ 0 ]        := $E9;
  PInteger( @aJump[ 1 ] )^ := PByte( @ForeignOverAside ) - ( PByte( @TargetFunction ) + SizeOf( aJump ) );
  Result            := WriteTarget( aJump );
end;

procedure TTestHooking.TestStepAsideKeepsForeignPatch;
begin
  var aOurs         := InstallAsideUnderForeign;
  var iFirst        := CallTarget( 2 );
  var iSecond       := CallTarget( 2 );
  WriteTarget( aOurs );
  var iOurs         := CallTarget( 2 );
  RemoveCodeRedirect( AsideData );
  Assert.AreEqual( 1107, iFirst, 'both hooks' );
  Assert.AreEqual( 1107, iSecond, 'both hooks, after a call' );
  Assert.AreEqual( 1007, iOurs, 'ours alone, when the other patch goes' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
end;

procedure TTestHooking.TestStepAsideAfterRefusedRemoval;
begin
  var aOurs         := InstallAsideUnderForeign;
  RemoveCodeRedirect( AsideData );
  var iFirst        := CallTarget( 2 );
  var iSecond       := CallTarget( 2 );
  var bReleased     := AsideData.Released;
  WriteTarget( aOurs );
  var iLast         := CallTarget( 2 );
  var iOff          := CallTarget( 2 );
  RemoveCodeRedirect( AsideData );
  Assert.AreEqual( 1107, iFirst, 'the other patch still leads through our jump' );
  Assert.AreEqual( 1107, iSecond, 'and after a call' );
  Assert.IsTrue( bReleased, 'still to be removed' );
  Assert.AreEqual( 1007, iLast, 'the other patch has gone: ours is still there for one call' );
  Assert.AreEqual( 7, iOff, 'which does not put it back' );
  Assert.AreEqual( 7, CallTarget( 2 ), 'removed' );
end;

procedure TTestHooking.TestForeignPatchGoesWhileAside;
begin
  var aOriginal: TJumpBytes;
  Move( PByte( @TargetFunction )^, aOriginal, SizeOf( aOriginal ) );
  AsideBytes        := InstallAsideUnderForeign;
  AsideWrites       := True;
  var iFirst        := CallTarget( 2 );
  var iSecond       := CallTarget( 2 );
  var iThird        := CallTarget( 2 );
  RemoveCodeRedirect( AsideData );
  var iRemoved      := CallTarget( 2 );
  WriteTarget( aOriginal ); // whatever happened, the other tests need it
  Assert.AreEqual( 1107, iFirst, 'both hooks' );
  Assert.AreEqual( 1007, iSecond, 'ours alone' );
  Assert.AreEqual( 1007, iThird, 'and again' );
  Assert.AreEqual( 7, iRemoved, 'removed' );
end;

procedure TTestHooking.TestForeignPatchReturnsWhileAside;
begin
  var aOriginal: TJumpBytes;
  Move( PByte( @TargetFunction )^, aOriginal, SizeOf( aOriginal ) );
  var aOurs         := InstallAsideUnderForeign;
  Move( PByte( @TargetFunction )^, AsideBytes, SizeOf( AsideBytes ) );
  AsideWrites       := True;
  var iFirst        := CallTarget( 2 );
  var iSecond       := CallTarget( 2 );
  WriteTarget( aOurs );
  RemoveCodeRedirect( AsideData );
  var iRemoved      := CallTarget( 2 );
  WriteTarget( aOriginal ); // whatever happened, the other tests need it
  Assert.AreEqual( 1107, iFirst, 'both hooks' );
  Assert.AreEqual( 1107, iSecond, 'and again' );
  Assert.AreEqual( 7, iRemoved, 'removed' );
end;

procedure TTestHooking.TestForeignPatchGoesWhileAsideAfterRefusedRemoval;
begin
  var aOriginal: TJumpBytes;
  Move( PByte( @TargetFunction )^, aOriginal, SizeOf( aOriginal ) );
  AsideBytes        := InstallAsideUnderForeign;
  RemoveCodeRedirect( AsideData );
  AsideWrites       := True;
  var iFirst        := CallTarget( 2 );
  var iSecond       := CallTarget( 2 );
  WriteTarget( aOriginal );
  Assert.AreEqual( 1107, iFirst, 'both hooks' );
  Assert.AreEqual( 7, iSecond, 'ours is out' );
  Assert.AreEqual( 0, AsideData.Count );
end;

procedure TTestHooking.TestRestoreOrgCallLeavesForeignPatch;
const
  cForeign          = $C3; // ret
begin
  var pOriginal     := RedirectOrgCall( @TargetFunction, @ReplacementFunction );
  var iHooked       := CallTarget( 2 );
  var iOurs         := PatchFirstByte( @TargetFunction, cForeign );
  RestoreOrgCall( @TargetFunction, pOriginal );
  var iThere        := PByte( @TargetFunction )^;
  PatchFirstByte( @TargetFunction, iOurs );
  RestoreOrgCall( @TargetFunction, pOriginal );
  var iRestored     := CallTarget( 2 );
  iOurs             := PatchFirstByte( @TargetFunction, cForeign );
  RestoreOrgCall( @TargetFunction, pOriginal );
  var iSecond       := PatchFirstByte( @TargetFunction, iOurs );
  Assert.AreEqual( -2, iHooked, 'hooked' );
  Assert.AreEqual<Byte>( cForeign, iThere, 'the other patch stays' );
  Assert.AreEqual( 7, iRestored, 'restored once the other patch has gone' );
  Assert.AreEqual<Byte>( cForeign, iSecond, 'nothing is written when nothing is redirected' );
end;

procedure TTestHooking.TestTrampolineReusedAndNotWritable;
begin
  var pFirst        := RedirectOrgCall( @TargetFunction, @ReplacementFunction );
  RestoreOrgCall( @TargetFunction, pFirst );
  var pSecond       := RedirectOrgCall( @TargetFunction, @ReplacementFunction );
  var fOriginal: TIntFunction;
  @fOriginal        := pSecond;
  var iOriginal     := fOriginal( 2 );
  RestoreOrgCall( @TargetFunction, pSecond );
  var rInfo: TMemoryBasicInformation;
  if VirtualQuery( pSecond, rInfo, SizeOf( rInfo ) ) <> SizeOf( rInfo ) then
    RaiseLastOSError;
  Assert.AreEqual<NativeUInt>( NativeUInt( pFirst ), NativeUInt( pSecond ), 'the same trampoline' );
  Assert.AreEqual( 7, iOriginal, 'it calls the original' );
  Assert.AreEqual<DWORD>( PAGE_EXECUTE_READ, rInfo.Protect );
end;
{$ENDIF CPUX86}

initialization
  TDUnitX.RegisterTestFixture( TTestHooking );

end.

