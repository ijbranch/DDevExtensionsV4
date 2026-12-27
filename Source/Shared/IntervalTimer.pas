{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IntervalTimer;

/// <summary>A timer that calls a procedure at an interval and stops by itself when its last reference goes.  Written
/// from its callers and its tests alone ( 4.4.16 ), on a Windows timer of a hidden window of its own; ticks arrive on
/// the thread that made it, through its message queue.</summary>

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes;

type
  /// <summary>A running or stopped interval timer; released, it ticks no more.</summary>
  IIntervalTimer    = interface
    ['{6C0E7A52-5F0B-4B5D-9C55-0B1E0A1C7D34}']
    /// <summary>Starts the timer; a running one counts its interval from now.</summary>
    /// <exception cref="System.SysUtils.EOSError">Windows gave no timer.</exception>
    procedure Restart;
    /// <summary>Stops the timer; a stopped one stays stopped.</summary>
    procedure Stop;
  end;

  /// <summary>The timer.  Hold it through <see cref="IIntervalTimer"/>.</summary>
  TIntervalTimer    = class( TInterfacedObject, IIntervalTimer )
  private const
    /// <summary>The one Windows timer of the window.</summary>
    cTimerId        = 1;
  private
    /// <summary>The hidden window the ticks are sent to.</summary>
    FWindow: HWND;
    /// <summary>Milliseconds between ticks.</summary>
    FIntervalMs: Cardinal;
    /// <summary>True while the Windows timer exists.</summary>
    FRunning: Boolean;
    /// <summary>What each tick calls.</summary>
    FOnTick: TProc;
    /// <summary>The hidden window's messages.</summary>
    /// <param name="AMessage">The message; a tick is answered here, the rest goes to Windows.</param>
    procedure WindowMessage( var AMessage: TMessage );
  public
    /// <summary>Makes the timer, stopped: <see cref="Restart"/> starts it.</summary>
    /// <param name="AIntervalMs">Milliseconds between ticks.</param>
    /// <param name="AOnTick">Called on each tick.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">No procedure was given.</exception>
    constructor Create( const AIntervalMs: Cardinal; const AOnTick: TProc );
    /// <summary>Ends the timer and its window.</summary>
    destructor Destroy; override;
    /// <summary>Starts the timer; a running one counts its interval from now.</summary>
    /// <exception cref="System.SysUtils.EOSError">Windows gave no timer.</exception>
    procedure Restart;
    /// <summary>Stops the timer; a stopped one stays stopped.</summary>
    procedure Stop;
  end;

implementation

{ TIntervalTimer }

constructor TIntervalTimer.Create( const AIntervalMs: Cardinal; const AOnTick: TProc );
begin
  if not Assigned( AOnTick ) then
    raise EArgumentNilException.Create( 'TIntervalTimer.Create: no procedure to call' );
  inherited Create;
  FOnTick           := AOnTick;
  FIntervalMs       := AIntervalMs;
  FWindow           := System.Classes.AllocateHWnd( WindowMessage );
end;

destructor TIntervalTimer.Destroy;
begin
  if FWindow <> 0 then
  begin
    Stop;
    System.Classes.DeallocateHWnd( FWindow );
  end;
  inherited Destroy;
end;

procedure TIntervalTimer.Stop;
begin
  if FRunning then
  begin
    FRunning        := False;
    Winapi.Windows.KillTimer( FWindow, cTimerId );
  end;
end;

procedure TIntervalTimer.Restart;
begin
  // Windows replaces a timer set again under the same number, so a running one counts from now
  if Winapi.Windows.SetTimer( FWindow, cTimerId, FIntervalMs, nil ) = 0 then
    RaiseLastOSError;
  FRunning          := True;
end;

procedure TIntervalTimer.WindowMessage( var AMessage: TMessage );
begin
  if AMessage.Msg <> WM_TIMER then
  begin
    AMessage.Result := DefWindowProc( FWindow, AMessage.Msg, AMessage.WParam, AMessage.LParam );
    Exit;
  end;
  // A tick queued before the timer was stopped
  if not FRunning then
    Exit;
  // The procedure may release this timer: nothing of it is touched after the call
  var OnTick        := FOnTick;
  try
    OnTick( );
  except
    // No exception may leave a window procedure; the application reports it as it does any other
    System.Classes.ApplicationHandleException( nil );
  end;
end;

end.
