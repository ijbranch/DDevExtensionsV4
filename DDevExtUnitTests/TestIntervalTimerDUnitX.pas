{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestIntervalTimerDUnitX;

/// <summary>
/// Tests for <c>IntervalTimer</c>, which was written to pass them ( 4.4.16 ): ticks while enabled, none while stopped or
/// once released, a nil handler refused, a running timer started again by Enable.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The interval timer, which Structure View's auto-collapse retries run on: it calls its procedure on each tick
  /// while enabled, never while disabled, and not once it is released.  Ticks come through this thread's message
  /// queue, which the tests pump.</summary>
  [ TestFixture ]
  TTestIntervalTimer = class
  private
    /// <summary>The number of ticks seen.</summary>
    FTicks: Integer;
    /// <summary>Pumps this thread's messages for a time, or until a tick has come.</summary>
    /// <param name="AMilliseconds">The longest to pump.</param>
    /// <param name="AUntilTick">Stop at the first tick.</param>
    procedure Pump( const AMilliseconds: Cardinal; const AUntilTick: Boolean );
  public
    /// <summary>Resets the tick count.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Proves a timer created enabled ticks.</summary>
    [ Test ]
    procedure CreatedEnabled_Ticks;
    /// <summary>Proves a timer created disabled does not tick until enabled, then does: Structure View creates its
    /// retry timers stopped and arms them on an editor switch.</summary>
    [ Test ]
    procedure CreatedDisabled_TicksOnlyOnceEnabled;
    /// <summary>Proves disabling stops the ticks, enabling starts them again, and releasing the last reference stops
    /// them for good, so the feature's shutdown leaves no timer running.</summary>
    [ Test ]
    procedure DisableOrRelease_StopsTicks;
    /// <summary>Proves Restart on a running timer starts its interval again: a 400 ms timer restarted about every 100 ms
    /// for 800 ms never ticks before 400 ms have gone by since the last restart.  A tick is judged by the time since then,
    /// not by there being none, because a busy machine can stretch one of the pauses past the interval.  Structure View
    /// relies on it when an editor switch re-arms a retry.</summary>
    [ Test ]
    procedure EnableWhileRunning_RestartsInterval;
    /// <summary>Proves a nil handler is refused at creation rather than failing on the first tick.</summary>
    [ Test ]
    procedure NilHandler_Raises;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils,
  IntervalTimer;

{ TTestIntervalTimer }

procedure TTestIntervalTimer.Setup;
begin
  FTicks            := 0;
end;

procedure TTestIntervalTimer.Pump( const AMilliseconds: Cardinal; const AUntilTick: Boolean );
begin
  var Start         := GetTickCount64;
  while GetTickCount64 - Start < AMilliseconds do
  begin
    var Msg         : TMsg;
    while PeekMessage( Msg, 0, 0, 0, PM_REMOVE ) do
    begin
      TranslateMessage( Msg );
      DispatchMessage( Msg );
    end;
    if AUntilTick and ( FTicks > 0 ) then
      Exit;
    Sleep( 5 );
  end;
end;

procedure TTestIntervalTimer.CreatedEnabled_Ticks;
begin
  var Timer         : IIntervalTimer := TIntervalTimer.Create( 10,
    procedure
    begin
      Inc( FTicks );
    end );
  Timer.Restart;
  Pump( 3000, True );
  Assert.IsTrue( FTicks > 0, 'ticked' );
end;

procedure TTestIntervalTimer.CreatedDisabled_TicksOnlyOnceEnabled;
begin
  var Timer         : IIntervalTimer := TIntervalTimer.Create( 10,
    procedure
    begin
      Inc( FTicks );
    end );
  Pump( 200, False );
  Assert.AreEqual( 0, FTicks, 'no tick while disabled' );
  Timer.Restart;
  Pump( 3000, True );
  Assert.IsTrue( FTicks > 0, 'ticked once enabled' );
end;

procedure TTestIntervalTimer.DisableOrRelease_StopsTicks;
begin
  var Timer         : IIntervalTimer := TIntervalTimer.Create( 10,
    procedure
    begin
      Inc( FTicks );
    end );
  Timer.Restart;
  Pump( 3000, True );
  Assert.IsTrue( FTicks > 0, 'ticked' );
  Timer.Stop;
  // A tick already queued may still arrive: let it, then count
  Pump( 50, False );
  var After         := FTicks;
  Pump( 200, False );
  Assert.AreEqual( After, FTicks, 'no tick while disabled' );
  Timer.Restart;
  FTicks            := 0;
  Pump( 3000, True );
  Assert.IsTrue( FTicks > 0, 'ticks again' );
  Timer             := nil;
  Pump( 50, False );
  After             := FTicks;
  Pump( 200, False );
  Assert.AreEqual( After, FTicks, 'no tick once released' );
end;

procedure TTestIntervalTimer.EnableWhileRunning_RestartsInterval;
const
  INTERVAL_MS       = 400;
  // Windows' timer and the tick count are each exact to about 16 ms
  TOLERANCE_MS      = 50;
begin
  var Restarted     : UInt64 := 0;
  var EarlyTicks    := 0;
  var Timer         : IIntervalTimer := TIntervalTimer.Create( INTERVAL_MS,
    procedure
    begin
      Inc( FTicks );
      if GetTickCount64 - Restarted < INTERVAL_MS - TOLERANCE_MS then
        Inc( EarlyTicks );
    end );
  Restarted         := GetTickCount64;
  Timer.Restart;
  for var I := 1 to 8 do
  begin
    Pump( 100, False );
    // Takes in a tick that fell due while the thread was held up in the pause's last sleep
    Pump( 1, False );
    Restarted       := GetTickCount64;
    Timer.Restart;
  end;
  Assert.AreEqual( 0, EarlyTicks, 'no tick before its interval had gone by since the last restart' );
  FTicks            := 0;
  Pump( 3000, True );
  Assert.IsTrue( FTicks > 0, 'ticks once left alone' );
end;

procedure TTestIntervalTimer.NilHandler_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      // Freed at once should it ever be created: no reference is taken
      TIntervalTimer.Create( 10, nil ).Free;
    end, EArgumentNilException );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestIntervalTimer );

end.
