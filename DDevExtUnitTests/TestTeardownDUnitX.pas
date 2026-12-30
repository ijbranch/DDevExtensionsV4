{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>TeardownSteps</c>, the loader's shutdown loop: the cases of Plus Pack's
/// <c>PlusPack.Tests.AddIns</c> Shutdown tests, for named steps.
/// </summary>
unit TestTeardownDUnitX;

interface

uses
  DUnitX.TestFramework, TeardownSteps;

type
  /// <summary>RunTeardown runs every step even when one raises ( a registration left behind faults the IDE at close ),
  /// re-raises the first exception after the last step, and reports each failure by step name.</summary>
  [ TestFixture ]
  TTestTeardown = class
  private
    /// <summary>The names of the steps that ran, in order.</summary>
    FRan: TArray<string>;
    /// <summary>The failures reported, as "step:kept" or "step:dropped", in order.</summary>
    FReported: TArray<string>;
    /// <summary>Makes a step that records its name and raises nothing.</summary>
    /// <param name="AName">The step's name.</param>
    /// <returns>The step.</returns>
    function QuietStep( const AName: string ): TTeardownStep;
    /// <summary>Makes a step that records its name and raises an ETestTeardown carrying that name.</summary>
    /// <param name="AName">The step's name, also the exception's message.</param>
    /// <returns>The step.</returns>
    /// <exception cref="ETestTeardown">Raised by the step when it runs, not by this function.</exception>
    function RaisingStep( const AName: string ): TTeardownStep;
  public
    /// <summary>Empties the records.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Empties the records, so the per-test leak check does not charge them.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves every step runs once, in the order given, and nothing is raised or reported when none
    /// raises.</summary>
    [ Test ]
    procedure NoneRaise_EveryStepRunsInOrder;
    /// <summary>Proves the steps after a raising one still run, and its exception ( class and message ) reaches the
    /// caller after the last step, reported as kept.</summary>
    [ Test ]
    procedure OneRaises_LaterStepsRun_ItsExceptionReRaised;
    /// <summary>Proves that with two raising steps the first is re-raised and the second is reported as dropped,
    /// each under its own name: Plus Pack raised one and wrote the rest to the debugger output.</summary>
    [ Test ]
    procedure TwoRaise_FirstReRaised_SecondDropped;
    /// <summary>Proves a failure callback that raises stops neither the remaining steps nor the re-raise of the
    /// step's own exception: reporting must never cut a teardown short.</summary>
    /// <exception cref="ETestReport">Raised by the test's callback and dropped by RunTeardown.</exception>
    [ Test ]
    procedure CallbackRaises_StepsStillRun_StepExceptionReRaised;
    /// <summary>Proves a nil callback still re-raises the first exception after every step has run.</summary>
    [ Test ]
    procedure NilCallback_FirstStillReRaised;
    /// <summary>Proves an empty list runs nothing and raises nothing.</summary>
    [ Test ]
    procedure NoSteps_DoesNothing;
    /// <summary>Proves a step made without a procedure is refused when it is made, not when the teardown
    /// runs.</summary>
    [ Test ]
    procedure TeardownStep_NilProc_Raises;
  end;

implementation

uses
  System.SysUtils;

type
  /// <summary>The exception the test steps raise.</summary>
  ETestTeardown = class( Exception );
  /// <summary>Another exception class, raised by the failure callback.</summary>
  ETestReport = class( Exception );

{ TTestTeardown }

procedure TTestTeardown.Setup;
begin
  FRan              := nil;
  FReported         := nil;
end;

procedure TTestTeardown.TearDown;
begin
  FRan              := nil;
  FReported         := nil;
end;

function TTestTeardown.QuietStep( const AName: string ): TTeardownStep;
begin
  Result            := TeardownStep( AName,
    procedure
    begin
      FRan          := FRan + [ AName ];
    end );
end;

function TTestTeardown.RaisingStep( const AName: string ): TTeardownStep;
begin
  Result            := TeardownStep( AName,
    procedure
    begin
      FRan          := FRan + [ AName ];
      raise ETestTeardown.Create( AName );
    end );
end;

/// <summary>Runs the steps with a callback that records each failure, and returns what reached the caller as
/// "Class:Message", or '' when nothing did.</summary>
/// <param name="ATest">The fixture, whose FReported receives the failures.</param>
/// <param name="ASteps">The steps to run.</param>
/// <returns>The exception that reached the caller, as "Class:Message", or ''.</returns>
function RunRecording( ATest: TTestTeardown; const ASteps: array of TTeardownStep ): string; forward;

procedure TTestTeardown.NoneRaise_EveryStepRunsInOrder;
begin
  var sRaised       := RunRecording( Self, [ QuietStep( 'a' ), QuietStep( 'b' ), QuietStep( 'c' ) ] );
  Assert.AreEqual( '', sRaised, 'Nothing raised' );
  Assert.AreEqual( 'a,b,c', string.Join( ',', FRan ), 'Every step, once, in order' );
  Assert.AreEqual( 0, Integer( Length( FReported ) ), 'Nothing reported' );
end;

procedure TTestTeardown.OneRaises_LaterStepsRun_ItsExceptionReRaised;
begin
  var sRaised       := RunRecording( Self, [ QuietStep( 'a' ), RaisingStep( 'b' ), QuietStep( 'c' ) ] );
  Assert.AreEqual( 'ETestTeardown:b', sRaised, 'The step''s own exception reaches the caller' );
  Assert.AreEqual( 'a,b,c', string.Join( ',', FRan ), 'The step after the raising one still ran' );
  Assert.AreEqual( 'b:kept', string.Join( ',', FReported ), 'Reported once, as kept' );
end;

procedure TTestTeardown.TwoRaise_FirstReRaised_SecondDropped;
begin
  var sRaised       := RunRecording( Self, [ RaisingStep( 'a' ), QuietStep( 'b' ), RaisingStep( 'c' ),
    QuietStep( 'd' ) ] );
  Assert.AreEqual( 'ETestTeardown:a', sRaised, 'The first is re-raised, not the last' );
  Assert.AreEqual( 'a,b,c,d', string.Join( ',', FRan ), 'Every step ran' );
  Assert.AreEqual( 'a:kept,c:dropped', string.Join( ',', FReported ), 'Each reported under its own name' );
end;

procedure TTestTeardown.CallbackRaises_StepsStillRun_StepExceptionReRaised;
begin
  var sRaised: string := '';
  try
    RunTeardown( [ RaisingStep( 'a' ), QuietStep( 'b' ), RaisingStep( 'c' ) ],
      procedure( const AStep: string; E: Exception; AKept: Boolean )
      begin
        FReported   := FReported + [ AStep ];
        raise ETestReport.Create( 'report ' + AStep );
      end );
  except
    on E: Exception do
      sRaised       := E.ClassName + ':' + E.Message;
  end;
  Assert.AreEqual( 'ETestTeardown:a', sRaised, 'The step''s exception, not the callback''s' );
  Assert.AreEqual( 'a,b,c', string.Join( ',', FRan ), 'Every step ran' );
  Assert.AreEqual( 'a,c', string.Join( ',', FReported ), 'The callback was still called for the later failure' );
end;

procedure TTestTeardown.NilCallback_FirstStillReRaised;
begin
  var sRaised: string := '';
  try
    RunTeardown( [ RaisingStep( 'a' ), RaisingStep( 'b' ), QuietStep( 'c' ) ], nil );
  except
    on E: Exception do
      sRaised       := E.ClassName + ':' + E.Message;
  end;
  Assert.AreEqual( 'ETestTeardown:a', sRaised, 'The first is re-raised' );
  Assert.AreEqual( 'a,b,c', string.Join( ',', FRan ), 'Every step ran' );
end;

procedure TTestTeardown.NoSteps_DoesNothing;
begin
  var sRaised       := RunRecording( Self, [ ] );
  Assert.AreEqual( '', sRaised, 'Nothing raised' );
  Assert.AreEqual( 0, Integer( Length( FRan ) ), 'Nothing ran' );
end;

procedure TTestTeardown.TeardownStep_NilProc_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TeardownStep( 'empty', nil );
    end, EArgumentNilException );
end;

function RunRecording( ATest: TTestTeardown; const ASteps: array of TTeardownStep ): string;
begin
  Result            := '';
  try
    RunTeardown( ASteps,
      procedure( const AStep: string; E: Exception; AKept: Boolean )
      const
        CKept: array[ Boolean ] of string = ( 'dropped', 'kept' );
      begin
        ATest.FReported := ATest.FReported + [ AStep + ':' + CKept[ AKept ] ];
      end );
  except
    on E: Exception do
      Result        := E.ClassName + ':' + E.Message;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestTeardown );

end.
