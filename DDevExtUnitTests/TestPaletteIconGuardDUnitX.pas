{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestPaletteIconGuardDUnitX;

/// <summary>
/// DUnitX test fixture for <c>PaletteIconGuard.SilenceImport</c>, which stops the 64-bit IDE's palette icon search at
/// close.  Win64 only, like the guard.  It silences an import of this test executable itself, and puts it back
/// afterwards, because the suite runs every test twice.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising <c>SilenceImport</c>.</summary>
  [ TestFixture ]
  TTestPaletteIconGuard = class
  public
    /// <summary>Proves a silenced import does nothing any more and returns to its caller.</summary>
    [ Test ]
    procedure TestSilencedImportDoesNothing;
    /// <summary>
    /// Proves a routine that does not exist, one that is not imported, and a module that is not loaded are each reported
    /// ( False ): after a RAD Studio update renames the symbol, the guard must know it did nothing.
    /// </summary>
    [ Test ]
    procedure TestNothingToSilenceIsReported;
  end;

implementation

uses
  Winapi.Windows, Hooking, ImportHooking, PaletteIconGuard;

const
  /// <summary>The routine the test silences.</summary>
  cClockRoutine     = 'GetSystemTimePreciseAsFileTime';

/// <summary>Fills in the time: something the test can see not happening.</summary>
/// <param name="FileTime">Receives the time.</param>
procedure ReadClock( var FileTime: UInt64 ); stdcall; external kernel32 name cClockRoutine;

procedure TTestPaletteIconGuard.TestSilencedImportDoesNothing;
begin
  var iTime: UInt64 := 0;
  ReadClock( iTime );
  Assert.IsTrue( iTime <> 0, 'Before' );
  Assert.IsTrue( SilenceImport( HInstance, kernel32, cClockRoutine ), 'The import was not found' );
  iTime             := 0;
  ReadClock( iTime );
  Assert.IsTrue( TJclPeMapImgHooks.ReplaceImport( Pointer( HInstance ), kernel32, GetActualAddr( @ReadClock ),
    GetProcAddress( GetModuleHandle( kernel32 ), cClockRoutine ) ), 'Not put back' );
  Assert.IsTrue( iTime = 0, 'The silenced routine still ran' );
end;

procedure TTestPaletteIconGuard.TestNothingToSilenceIsReported;
begin
  Assert.IsFalse( SilenceImport( HInstance, kernel32, 'NoSuchRoutine' ), 'No such routine' );
  Assert.IsFalse( SilenceImport( HInstance, kernel32, 'GetSystemDEPPolicy' ), 'Not imported here' );
  Assert.IsFalse( SilenceImport( 0, kernel32, cClockRoutine ), 'No module' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestPaletteIconGuard );

end.
