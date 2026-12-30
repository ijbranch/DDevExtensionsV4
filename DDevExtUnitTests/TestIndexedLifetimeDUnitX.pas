{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>IndexedLifetime</c>, brought from Plus Pack's suite ( <c>PlusPack.Tests.IndexedLifetime</c>
/// ) with the code, plus <c>Abandon</c>.
/// </summary>
unit TestIndexedLifetimeDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>TIndexedLifetime removes its registration exactly once by its index, whether by Unregister or on
  /// destruction, and lets go of what it holds: a registration left behind faulted the IDE at close ( Plus Pack
  /// 1.1.2 ), and a swallowed removal failure hid our own bugs ( 1.1.6 ).</summary>
  [ TestFixture ]
  TTestIndexedLifetime = class
  private
    /// <summary>The indexes the remover was called with, in order.</summary>
    FRemoved: TArray<Integer>;
  public
    /// <summary>Empties the record of removals.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Empties the record of removals, so the per-test leak check does not charge it.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves destroying the lifetime removes the registration once, by the index it was given, and
    /// releases what it holds.</summary>
    [ Test ]
    procedure Destroy_RemovesByIndexOnceAndReleases;
    /// <summary>Proves an explicit Unregister removes once and sets Index to -1, and neither a second Unregister nor
    /// the destructor removes again.</summary>
    [ Test ]
    procedure Unregister_ThenDestroy_RemovesOnce;
    /// <summary>Proves index 0 is a registration ( removed ) while -1, or no remover ( no IDE service ), removes
    /// nothing.  IDENotifiers relies on it: its old bare index started at 0 and would have removed another expert's
    /// notifier after a failed registration.</summary>
    [ Test ]
    procedure IndexZeroRemoved_MinusOneOrNoRemoverNot;
    /// <summary>Proves Unregister lets go of the remover, and with it the IDE service it holds, there and then, not
    /// only when the lifetime is freed: a service held past shutdown is what faulted the IDE at close.</summary>
    [ Test ]
    procedure Unregister_LetsGoOfTheRemover;
    /// <summary>Proves a remover that raises reaches the caller instead of being swallowed, the held registration is
    /// still released, and the destructor neither removes again nor raises.</summary>
    /// <exception cref="ETestRemove">Raised by the test's remover, inside the assertion that expects it.</exception>
    [ Test ]
    procedure RemoverRaises_ReachesCallerOnce;
    /// <summary>Proves ReleaseAndNil sets the variable to nil before removing, removes once and frees the lifetime
    /// ( the per-test leak check sees a lost one ), and passes on the remover's exception with the variable already
    /// nil.</summary>
    /// <exception cref="ETestRemove">Raised by the test's remover, inside the assertion that expects it.</exception>
    [ Test ]
    procedure ReleaseAndNil_RaisingRemover_VariableNilAndFreed;
    /// <summary>Proves ReleaseAndNil on a nil variable does nothing.</summary>
    [ Test ]
    procedure ReleaseAndNil_Nil_DoesNothing;
    /// <summary>Proves Abandon lets go of what it holds and of the remover without calling it, sets Index to -1, and
    /// neither Unregister nor the destructor removes afterwards: the IDE's <c>Destroyed</c> means the index may
    /// already be another expert's.</summary>
    [ Test ]
    procedure Abandon_NeverRemovesAndReleases;
    /// <summary>Proves the path IDENotifiers relies on: the IDE calls <c>Destroyed</c> from inside our
    /// <c>RemoveNotifier</c>, and <c>Destroyed</c> abandons the lifetime only when its field is still set.  Through
    /// <c>ReleaseAndNil</c> the field is already nil there, so the remover runs once, nothing raises and the
    /// lifetime is freed.</summary>
    [ Test ]
    procedure ReleaseAndNil_RemoverReentersThroughTheField_RemovesOnce;
  end;

implementation

uses
  System.SysUtils, IndexedLifetime;

type
  /// <summary>A registered object that sets a flag when it is destroyed.</summary>
  TFakeHeld = class( TInterfacedObject )
  private
    /// <summary>Set True when the object is destroyed.</summary>
    FDestroyed: PBoolean;
  public
    /// <summary>Creates the object.</summary>
    /// <param name="ADestroyed">Set True on destruction.</param>
    constructor Create( const ADestroyed: PBoolean );
    /// <summary>Sets the destroyed flag.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Raised by a test remover.</summary>
  ETestRemove = class( Exception );

{ TFakeHeld }

constructor TFakeHeld.Create( const ADestroyed: PBoolean );
begin
  inherited Create;
  FDestroyed := ADestroyed;
  FDestroyed^ := False;
end;

destructor TFakeHeld.Destroy;
begin
  FDestroyed^ := True;
  inherited;
end;

/// <summary>A remover that holds an object, as a real remover holds an IDE service.</summary>
/// <param name="ADestroyed">Set True when the held object is destroyed.</param>
/// <param name="ACalls">Counts the remover's calls.</param>
/// <returns>The remover.  Only it refers to the held object ( made here, so no caller's temporary holds it too ).
/// </returns>
function RemoverHolding( const ADestroyed: PBoolean; const ACalls: PInteger ): TIndexedRemover;
begin
  var LService: IInterface := TFakeHeld.Create( ADestroyed );
  Result :=
    procedure( const AIndex: Integer )
    begin
      if LService <> nil then
        Inc( ACalls^ );
    end;
end;

{ TTestIndexedLifetime }

procedure TTestIndexedLifetime.Setup;
begin
  FRemoved := nil;
end;

procedure TTestIndexedLifetime.TearDown;
begin
  FRemoved := nil;
end;

procedure TTestIndexedLifetime.Destroy_RemovesByIndexOnceAndReleases;
begin
  var LDestroyed := False;
  var LLifetime := TIndexedLifetime.Create( TFakeHeld.Create( @LDestroyed ), 7,
    procedure( const AIndex: Integer )
    begin
      FRemoved := FRemoved + [ AIndex ];
    end );
  Assert.AreEqual( 7, LLifetime.Index );
  Assert.IsFalse( LDestroyed, 'held while registered' );
  LLifetime.Free;
  Assert.AreEqual( 1, Length( FRemoved ), 'removed once' );
  Assert.AreEqual( 7, FRemoved[ 0 ], 'by its index' );
  Assert.IsTrue( LDestroyed, 'released' );
end;

procedure TTestIndexedLifetime.Unregister_ThenDestroy_RemovesOnce;
begin
  var LDestroyed := False;
  var LLifetime := TIndexedLifetime.Create( TFakeHeld.Create( @LDestroyed ), 3,
    procedure( const AIndex: Integer )
    begin
      FRemoved := FRemoved + [ AIndex ];
    end );
  try
    LLifetime.Unregister;
    Assert.AreEqual( 1, Length( FRemoved ), 'removed by Unregister' );
    Assert.AreEqual( 3, FRemoved[ 0 ] );
    Assert.AreEqual( -1, LLifetime.Index, 'index cleared' );
    Assert.IsTrue( LDestroyed, 'released by Unregister' );
    LLifetime.Unregister;
  finally
    LLifetime.Free;
  end;
  Assert.AreEqual( 1, Length( FRemoved ), 'never removed again' );
end;

procedure TTestIndexedLifetime.IndexZeroRemoved_MinusOneOrNoRemoverNot;
begin
  var LRemover: TIndexedRemover :=
    procedure( const AIndex: Integer )
    begin
      FRemoved := FRemoved + [ AIndex ];
    end;
  TIndexedLifetime.Create( nil, 0, LRemover ).Free;
  Assert.AreEqual( 1, Length( FRemoved ), 'index 0 is a registration' );
  Assert.AreEqual( 0, FRemoved[ 0 ] );
  TIndexedLifetime.Create( nil, -1, LRemover ).Free;
  Assert.AreEqual( 1, Length( FRemoved ), 'index -1 is none' );
  var LDestroyed := False;
  var LLifetime := TIndexedLifetime.Create( TFakeHeld.Create( @LDestroyed ), 5, nil );
  LLifetime.Free;
  Assert.IsTrue( LDestroyed, 'released with no remover' );
  // The closure refers to this routine's frame, which holds the closure: let go, or the frame leaks
  LRemover := nil;
end;

procedure TTestIndexedLifetime.Unregister_LetsGoOfTheRemover;
begin
  var LCalls := 0;
  var LDestroyed := False;
  var LRemover := RemoverHolding( @LDestroyed, @LCalls );
  var LLifetime := TIndexedLifetime.Create( nil, 1, LRemover );
  // From here only the lifetime holds the remover
  LRemover := nil;
  try
    Assert.IsFalse( LDestroyed, 'the service is held while registered' );
    LLifetime.Unregister;
    Assert.AreEqual( 1, LCalls, 'removed once' );
    Assert.IsTrue( LDestroyed, 'the service is let go of by Unregister' );
  finally
    LLifetime.Free;
  end;
end;

procedure TTestIndexedLifetime.RemoverRaises_ReachesCallerOnce;
begin
  var LCalls := 0;
  var LDestroyed := False;
  var LLifetime := TIndexedLifetime.Create( TFakeHeld.Create( @LDestroyed ), 2,
    procedure( const AIndex: Integer )
    begin
      Inc( LCalls );
      raise ETestRemove.Create( 'remove failed' );
    end );
  try
    Assert.WillRaise(
      procedure
      begin
        LLifetime.Unregister;
      end, ETestRemove );
    Assert.AreEqual( 1, LCalls, 'asked once' );
    Assert.IsTrue( LDestroyed, 'released all the same' );
  finally
    LLifetime.Free;
  end;
  Assert.AreEqual( 1, LCalls, 'the destructor does not ask again' );
end;

procedure TTestIndexedLifetime.ReleaseAndNil_RaisingRemover_VariableNilAndFreed;
var
  LLifetime: TIndexedLifetime;
begin
  var LCalls := 0;
  var LSeenNil := False;
  var LDestroyed := False;
  LLifetime := TIndexedLifetime.Create( TFakeHeld.Create( @LDestroyed ), 4,
    procedure( const AIndex: Integer )
    begin
      Inc( LCalls );
      LSeenNil := LLifetime = nil;
      raise ETestRemove.Create( 'remove failed' );
    end );
  Assert.WillRaise(
    procedure
    begin
      TIndexedLifetime.ReleaseAndNil( LLifetime );
    end, ETestRemove );
  Assert.IsNull( LLifetime, 'variable nil' );
  Assert.IsTrue( LSeenNil, 'nil before the remover ran' );
  Assert.AreEqual( 1, LCalls, 'removed once' );
  Assert.IsTrue( LDestroyed, 'released' );
end;

procedure TTestIndexedLifetime.ReleaseAndNil_Nil_DoesNothing;
var
  LLifetime: TIndexedLifetime;
begin
  LLifetime := nil;
  Assert.WillNotRaiseAny(
    procedure
    begin
      TIndexedLifetime.ReleaseAndNil( LLifetime );
    end );
  Assert.IsNull( LLifetime );
end;

procedure TTestIndexedLifetime.Abandon_NeverRemovesAndReleases;
begin
  var LCalls := 0;
  var LServiceGone := False;
  var LHeldGone := False;
  var LRemover := RemoverHolding( @LServiceGone, @LCalls );
  var LLifetime := TIndexedLifetime.Create( TFakeHeld.Create( @LHeldGone ), 6, LRemover );
  // From here only the lifetime holds the remover
  LRemover := nil;
  try
    LLifetime.Abandon;
    Assert.AreEqual( -1, LLifetime.Index, 'index cleared' );
    Assert.IsTrue( LHeldGone, 'what it held is let go of' );
    Assert.IsTrue( LServiceGone, 'the remover is let go of' );
    LLifetime.Unregister;
  finally
    LLifetime.Free;
  end;
  Assert.AreEqual( 0, LCalls, 'never removed' );
end;

procedure TTestIndexedLifetime.ReleaseAndNil_RemoverReentersThroughTheField_RemovesOnce;
var
  LLifetime: TIndexedLifetime;
begin
  var LCalls := 0;
  var LAbandoned := False;
  LLifetime := TIndexedLifetime.Create( nil, 9,
    procedure( const AIndex: Integer )
    begin
      Inc( LCalls );
      // As TIDENotifierList.Destroyed does, from inside the IDE's RemoveNotifier
      if LLifetime <> nil then
      begin
        LLifetime.Abandon;
        LAbandoned := True;
      end;
    end );
  Assert.WillNotRaiseAny(
    procedure
    begin
      TIndexedLifetime.ReleaseAndNil( LLifetime );
    end );
  Assert.AreEqual( 1, LCalls, 'removed once' );
  Assert.IsFalse( LAbandoned, 'the field was already nil inside the remover' );
  Assert.IsNull( LLifetime );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestIndexedLifetime );

end.
