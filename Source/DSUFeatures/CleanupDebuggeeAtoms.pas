{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* After TetzkatLipHoka's CleanupDebuggeeAtoms.pas ( DDevExtensions fork,     *}
{* commit 8866a6e ).                                                          *}
{*                                                                            *}
{******************************************************************************}

unit CleanupDebuggeeAtoms;

/// <summary>
/// Runs the atom sweep ( <see cref="VclAtomSweep"/> ) while the IDE is open: soon after it starts, every few minutes, and
/// moments after a debugged program ends, because Program Reset kills it before its VCL can delete its global atoms.
/// </summary>

interface

/// <summary>Switches the sweeping on or off.  Off removes the debugger notifier, ends the thread and waits for it.</summary>
/// <param name="AValue">True to sweep.  Asking for the state it already has does nothing.</param>
/// <exception cref="System.SysUtils.EIntfCastError">Switched on where the IDE has no debugger services.</exception>
procedure InstallCleanupDebuggeeAtoms( const AValue: Boolean );

implementation

uses
  System.SysUtils, System.Classes, ToolsAPI, IndexedLifetime, VclAtomSweep;

type
  /// <summary>Asks for a sweep when a debugged process ends.  Keeps nothing of the process.</summary>
  TAtomSweepNotifier = class( TNotifierObject, IOTANotifier, IOTADebuggerNotifier )
  public
    /// <summary>The IDE dropped the notifier: it must not be removed again by its old index.</summary>
    procedure Destroyed;
    procedure ProcessCreated( const Process: IOTAProcess );
    procedure ProcessDestroyed( const Process: IOTAProcess );
    procedure BreakpointAdded( const Breakpoint: IOTABreakpoint );
    procedure BreakpointDeleted( const Breakpoint: IOTABreakpoint );
  end;

var
  SweepThread       : TAtomSweepThread;
  Registration      : TIndexedLifetime;

procedure TAtomSweepNotifier.Destroyed;
begin
  if Registration <> nil then
    Registration.Abandon;
end;

procedure TAtomSweepNotifier.ProcessCreated( const Process: IOTAProcess );
begin
end;

procedure TAtomSweepNotifier.ProcessDestroyed( const Process: IOTAProcess );
begin
  // nil only while the feature is being switched on or off
  if SweepThread <> nil then
    SweepThread.RequestSweep;
end;

procedure TAtomSweepNotifier.BreakpointAdded( const Breakpoint: IOTABreakpoint );
begin
end;

procedure TAtomSweepNotifier.BreakpointDeleted( const Breakpoint: IOTABreakpoint );
begin
end;

procedure InstallCleanupDebuggeeAtoms( const AValue: Boolean );
begin
  if not AValue then
  begin
    try
      TIndexedLifetime.ReleaseAndNil( Registration );
    finally
      FreeAndNil( SweepThread );
    end;
    Exit;
  end;
  if SweepThread <> nil then
    Exit;

  if Registration = nil then
  begin
    var intfNotifier : IOTADebuggerNotifier := TAtomSweepNotifier.Create;
    Registration    := TIndexedLifetime.Create( intfNotifier,
      ( BorlandIDEServices as IOTADebuggerServices ).AddNotifier( intfNotifier ),
      procedure( const AIndex: Integer )
      begin
        ( BorlandIDEServices as IOTADebuggerServices ).RemoveNotifier( AIndex );
      end );
  end;
  SweepThread       := TAtomSweepThread.Create(
    procedure
    begin
      SweepWindowsAtoms(
        function: Boolean
        begin
          // This thread's own flag: closing the IDE need not wait for the sweep
          Result    := TThread.CheckTerminated;
        end );
    end, TAtomSweepTimes.Defaults );
end;

end.
