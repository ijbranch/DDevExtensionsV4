{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>DUnitX tests for <c>KeyFaultGuard</c>: no exception leaves a shortcut's handler.</summary>
unit TestKeyFaultGuardDUnitX;

interface

uses
  System.SysUtils, DUnitX.TestFramework, KeyFaultGuard;

type
  /// <summary>Runs made-up shortcut handlers.</summary>
  [ TestFixture ]
  TTestKeyFaultGuard = class
  private
    /// <summary>The guard under test.</summary>
    FGuard: TKeyFaultGuard;
    /// <summary>How many faults were shown.</summary>
    FCount: Integer;
    /// <summary>The last fault shown.</summary>
    FLast: string;
  public
    /// <summary>Makes a guard that shows into FLast.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the guard.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a handler's own answer comes back, and nothing is shown, when it does not fail.</summary>
    [ Test ]
    procedure NoFault_TheHandlersAnswer;
    /// <summary>Proves the first fault stays inside, is shown with the feature and the error, and uses up the key; a
    /// second one of the same feature is not shown and leaves its key to the IDE.</summary>
    [ Test ]
    procedure AFault_ShownOncePerFeature;
    /// <summary>Proves one feature's fault does not hide another's.</summary>
    [ Test ]
    procedure AnotherFeature_ShownToo;
    /// <summary>Proves a cancel ( <c>EAbort</c> ) is no fault: the key is used up, nothing is shown, and the feature's one
    /// notice is still there for a real fault.</summary>
    [ Test ]
    procedure ACancel_NotShown;
    /// <summary>Proves a missing way to show a fault is refused when the guard is made.</summary>
    [ Test ]
    procedure NoShow_Raises;
  end;

implementation

/// <summary>A handler that fails.</summary>
/// <returns>Never returns.</returns>
function Failing: Boolean;
begin
  raise ENotSupportedException.Create( 'no tree' );
end;

procedure TTestKeyFaultGuard.Setup;
begin
  FCount            := 0;
  FLast             := '';
  FGuard            := TKeyFaultGuard.Create(
    procedure( AText: string )
    begin
      Inc( FCount );
      FLast         := AText;
    end );
end;

procedure TTestKeyFaultGuard.TearDown;
begin
  FreeAndNil( FGuard );
  FLast             := ''; // the runner counts what the fixture still holds as a leak
end;

procedure TTestKeyFaultGuard.NoFault_TheHandlersAnswer;
begin
  Assert.IsTrue( FGuard.Run( 'A', function: Boolean begin Result := True end ) );
  Assert.IsFalse( FGuard.Run( 'A', function: Boolean begin Result := False end ) );
  Assert.AreEqual( 0, FCount );
end;

procedure TTestKeyFaultGuard.AFault_ShownOncePerFeature;
begin
  Assert.IsTrue( FGuard.Run( 'Structure View', Failing ), 'the first' );
  Assert.Contains( FLast, 'Structure View' );
  Assert.Contains( FLast, 'no tree ( ENotSupportedException )' );
  Assert.IsFalse( FGuard.Run( 'Structure View', Failing ), 'the second' );
  Assert.AreEqual( 1, FCount );
end;

procedure TTestKeyFaultGuard.AnotherFeature_ShownToo;
begin
  FGuard.Run( 'A', Failing );
  Assert.IsTrue( FGuard.Run( 'B', Failing ) );
  Assert.AreEqual( 2, FCount );
end;

procedure TTestKeyFaultGuard.ACancel_NotShown;
begin
  Assert.IsTrue( FGuard.Run( 'A', function: Boolean begin raise EAbort.Create( 'cancelled' ) end ), 'the key is used up' );
  Assert.AreEqual( 0, FCount, 'nothing is shown' );
  Assert.IsTrue( FGuard.Run( 'A', Failing ) );
  Assert.AreEqual( 1, FCount, 'a real fault afterwards is' );
end;

procedure TTestKeyFaultGuard.NoShow_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TKeyFaultGuard.Create( nil ).Free;
    end, EArgumentNilException );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestKeyFaultGuard );

end.
