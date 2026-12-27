{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{* The "run every step, re-raise the first" loop we wrote for Plus Pack's     *}
{* add-in registry ( Biota.AddIns, Delphi Worlds ), made a list of named      *}
{* steps for the loader in DDevExtensions V4.                                 *}
{*                                                                            *}
{******************************************************************************}

unit TeardownSteps;

/// <summary>
/// Runs the expert's shutdown as a list of named steps: every step runs even if one raises, because a registration
/// left behind faults the IDE at close; the first exception is re-raised once all have run.  RTL only, so the suite
/// can test it.
/// </summary>

interface

uses
  System.SysUtils;

type
  /// <summary>Told of each step that raised, in the order they ran, while the exception is still being handled.
  /// It must not raise: an exception it raises is written to the debugger output and dropped, so the remaining steps
  /// still run.</summary>
  /// <param name="AStep">The name of the step that raised.</param>
  /// <param name="E">The exception the step raised.</param>
  /// <param name="AKept">True for the first failure, which is re-raised after every step has run; False for a later
  /// one, which is dropped after this call.</param>
  TTeardownFailure = reference to procedure( const AStep: string; E: Exception; AKept: Boolean );

  /// <summary>One named step of a teardown.  Made with <see cref="TeardownStep"/>.</summary>
  TTeardownStep = record
    /// <summary>The step's name, passed to the failure callback.</summary>
    Name: string;
    /// <summary>What the step does.</summary>
    Proc: TProc;
  end;

/// <summary>Makes a teardown step.</summary>
/// <param name="AName">The step's name, for the failure callback.</param>
/// <param name="AProc">What the step does.</param>
/// <returns>The step.</returns>
/// <exception cref="EArgumentNilException">AProc is nil: a step that does nothing is a bug in the caller.</exception>
function TeardownStep( const AName: string; const AProc: TProc ): TTeardownStep;

/// <summary>
/// Runs every step in the order given, even when one raises.  Each failure is passed to AOnFailure; the first is kept
/// and re-raised after the last step, later ones are dropped after the call.
/// </summary>
/// <param name="ASteps">The steps, in the order they are to run.</param>
/// <param name="AOnFailure">Told of every step that raised; may be nil.</param>
/// <exception cref="Exception">The first exception a step raised, re-raised after every step has run.</exception>
procedure RunTeardown( const ASteps: array of TTeardownStep; const AOnFailure: TTeardownFailure );

implementation

uses
  Winapi.Windows;

function TeardownStep( const AName: string; const AProc: TProc ): TTeardownStep;
begin
  if not Assigned( AProc ) then
    raise EArgumentNilException.CreateFmt( 'Teardown step %s has no procedure', [ AName ] );
  Result.Name       := AName;
  Result.Proc       := AProc;
end;

/// <summary>Passes one failure to the callback; an exception from the callback is written to the debugger output and
/// dropped, so reporting can never stop the teardown.</summary>
/// <param name="AOnFailure">The callback; may be nil.</param>
/// <param name="AStep">The name of the step that raised.</param>
/// <param name="E">The exception the step raised.</param>
/// <param name="AKept">True when it is the first, kept to be re-raised.</param>
procedure ReportFailure( const AOnFailure: TTeardownFailure; const AStep: string; E: Exception; AKept: Boolean );
begin
  if not Assigned( AOnFailure ) then
    Exit; // the caller asked for no report: the first is still re-raised
  try
    AOnFailure( AStep, E, AKept );
  except
    on R: Exception do
      OutputDebugString( PChar( Format( 'Teardown: reporting step %s raised %s: %s ( dropped )',
        [ AStep, R.ClassName, R.Message ] ) ) );
  end;
end;

procedure RunTeardown( const ASteps: array of TTeardownStep; const AOnFailure: TTeardownFailure );
begin
  var oFirstError: TObject := nil;
  for var iStep := Low( ASteps ) to High( ASteps ) do
  begin
    try
      ASteps[ iStep ].Proc( );
    except
      on E: Exception do
      begin
        var bKept   := ( oFirstError = nil );
        ReportFailure( AOnFailure, ASteps[ iStep ].Name, E, bKept );
        if bKept then
          oFirstError := AcquireExceptionObject;
      end;
    end;
  end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

end.
