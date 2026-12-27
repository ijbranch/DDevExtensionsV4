{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestCodeEditorFanOutDUnitX;

/// <summary>
/// Tests for <c>CodeEditorFanOut</c>, the guarded fan-out the shared code-editor notifier passes each event through
/// to Method Separators and Bookmark Guide.
/// </summary>

interface

uses
  DUnitX.TestFramework, System.Classes, CodeEditorFanOut;

type
  /// <summary>A client that writes its name to a shared log when called.</summary>
  TFanOutProbe = class
  public
    /// <summary>The name written.</summary>
    Name: string;
    /// <summary>Creates a client.</summary>
    /// <param name="AName">Its name.</param>
    constructor Create( const AName: string );
  end;

  /// <summary>The fan-out's rules: order, the guard against a client that raises, and clients added or removed while
  /// a call goes round ( the IDE calls the notifier inside its own paint, and a client may repaint inside an event ).
  /// </summary>
  [ TestFixture ]
  TTestCodeEditorFanOut = class
  private
    /// <summary>The calls and faults, in order.</summary>
    FLog: TStringList;
    /// <summary>Three clients.</summary>
    FA, FB, FC: TFanOutProbe;
    /// <summary>The fan-out under test, logging faults as <c>fault:Name:Message</c>.</summary>
    FFanOut: TGuardedFanOut<TFanOutProbe>;
    /// <summary>Calls every client, logging each name.</summary>
    procedure Round;
    /// <summary>Raises inside a round, as a faulty client does; the fan-out under test catches it.</summary>
    /// <param name="AText">The message.</param>
    /// <exception cref="System.SysUtils.EInvalidOpException">Always.</exception>
    class procedure ClientFails( const AText: string ); static;
  public
    /// <summary>Makes the log, the clients and a fan-out.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees them.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves every client is called once per round, in the order added, and a removed one no more.
    /// </summary>
    [ Test ]
    procedure ForEach_CallsEachInOrder;
    /// <summary>Proves a client that raises is dropped and the fault event told once with it and its message, the
    /// clients after it are still called in that round, and it is not called again: one feature's fault never stops
    /// another's painting nor repeats into the IDE.</summary>
    [ Test ]
    procedure RaisingClient_DroppedToldOnce_OthersGoOn;
    /// <summary>Proves a client removed by another during a round is not called later in it, leaves the count at
    /// once, and its place is gone when the round ends; and a client removing itself is not called again.</summary>
    [ Test ]
    procedure RemoveDuringRound_NotCalledAfter;
    /// <summary>Proves a client added during a round is first called in the next one.</summary>
    [ Test ]
    procedure AddDuringRound_CalledNextRound;
    /// <summary>Proves a round inside a round calls every client, and a removal inside the inner round keeps the
    /// outer round's places in step ( the client after it is still called, the removed one not ).</summary>
    [ Test ]
    procedure NestedRound_KeepsPlaces;
    /// <summary>Proves the fault event may add the dropped client back, and it is called from the next round.
    /// </summary>
    [ Test ]
    procedure FaultEventReAdds_CalledNextRound;
    /// <summary>Proves the refusals: a nil fault event, a nil client added or removed, a client added twice; and that
    /// removing a client not there says so.</summary>
    [ Test ]
    procedure Refusals;
    /// <summary>Proves Dispatching is True only inside a round, nested rounds included, and False after a round
    /// whose client raised.</summary>
    [ Test ]
    procedure Dispatching_OnlyInsideRound;
  end;

implementation

uses
  System.SysUtils;

{ TFanOutProbe }

constructor TFanOutProbe.Create( const AName: string );
begin

  inherited Create;
  Name              := AName;

end;

{ TTestCodeEditorFanOut }

procedure TTestCodeEditorFanOut.Setup;
begin

  FLog              := TStringList.Create;
  FA                := TFanOutProbe.Create( 'A' );
  FB                := TFanOutProbe.Create( 'B' );
  FC                := TFanOutProbe.Create( 'C' );
  var oLog          := FLog;
  FFanOut           := TGuardedFanOut<TFanOutProbe>.Create(
    procedure( const AClient: TFanOutProbe; const AError: Exception )
    begin
      oLog.Add( 'fault:' + AClient.Name + ':' + AError.Message );
    end );

end;

procedure TTestCodeEditorFanOut.TearDown;
begin

  FreeAndNil( FFanOut );
  FreeAndNil( FA );
  FreeAndNil( FB );
  FreeAndNil( FC );
  FreeAndNil( FLog );

end;

class procedure TTestCodeEditorFanOut.ClientFails( const AText: string );
begin

  raise EInvalidOpException.Create( AText );

end;

procedure TTestCodeEditorFanOut.Round;
begin

  var oLog          := FLog;
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      oLog.Add( AClient.Name );
    end );

end;

procedure TTestCodeEditorFanOut.ForEach_CallsEachInOrder;
begin

  FFanOut.Add( FA );
  FFanOut.Add( FB );
  FFanOut.Add( FC );
  Round;
  Assert.AreEqual( 'A,B,C', FLog.CommaText );
  Assert.IsTrue( FFanOut.Remove( FB ) );
  FLog.Clear;
  Round;
  Assert.AreEqual( 'A,C', FLog.CommaText );
  Assert.AreEqual( 2, FFanOut.Count );

end;

procedure TTestCodeEditorFanOut.RaisingClient_DroppedToldOnce_OthersGoOn;
begin

  FFanOut.Add( FA );
  FFanOut.Add( FB );
  FFanOut.Add( FC );
  var oLog          := FLog;
  var oB            := FB;
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      if AClient = oB then
        ClientFails( 'boom' );
      oLog.Add( AClient.Name );
    end );
  Assert.AreEqual( 'A,fault:B:boom,C', FLog.CommaText );
  Assert.IsFalse( FFanOut.Contains( FB ), 'Dropped' );
  Assert.AreEqual( 2, FFanOut.Count );
  FLog.Clear;
  Round;
  Assert.AreEqual( 'A,C', FLog.CommaText, 'Not called again, and not told again' );

end;

procedure TTestCodeEditorFanOut.RemoveDuringRound_NotCalledAfter;
begin

  FFanOut.Add( FA );
  FFanOut.Add( FB );
  FFanOut.Add( FC );
  var oLog          := FLog;
  var oFanOut       := FFanOut;
  var oA            := FA;
  var oC            := FC;
  var iCountInside  := -1;
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      oLog.Add( AClient.Name );
      if AClient = oA then
      begin
        oFanOut.Remove( oC );
        iCountInside := oFanOut.Count;
      end;
    end );
  Assert.AreEqual( 'A,B', FLog.CommaText, 'C removed by A is not called' );
  Assert.AreEqual( 2, iCountInside, 'The count drops at once' );
  Assert.IsFalse( FFanOut.Contains( FC ) );
  // A client removing itself
  FLog.Clear;
  var oB            := FB;
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      oLog.Add( AClient.Name );
      if AClient = oB then
        oFanOut.Remove( oB );
    end );
  Assert.AreEqual( 'A,B', FLog.CommaText );
  FLog.Clear;
  Round;
  Assert.AreEqual( 'A', FLog.CommaText );
  Assert.AreEqual( 1, FFanOut.Count );

end;

procedure TTestCodeEditorFanOut.AddDuringRound_CalledNextRound;
begin

  FFanOut.Add( FA );
  var oLog          := FLog;
  var oFanOut       := FFanOut;
  var oB            := FB;
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      oLog.Add( AClient.Name );
      oFanOut.Add( oB );
    end );
  Assert.AreEqual( 'A', FLog.CommaText, 'B added during the round waits' );
  FLog.Clear;
  Round;
  Assert.AreEqual( 'A,B', FLog.CommaText );

end;

procedure TTestCodeEditorFanOut.NestedRound_KeepsPlaces;
begin

  FFanOut.Add( FA );
  FFanOut.Add( FB );
  FFanOut.Add( FC );
  var oLog          := FLog;
  var oFanOut       := FFanOut;
  var oA            := FA;
  var oB            := FB;
  var bNested       := False;
  // Not nested in the method below: the 32-bit compiler now and then stops there with an internal error ( F2084 )
  var fInnerRound: TProc<TFanOutProbe> :=
    procedure( AInner: TFanOutProbe )
    begin
      oLog.Add( 'inner' + AInner.Name );
      if AInner = oA then
        oFanOut.Remove( oA );
    end;
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      oLog.Add( AClient.Name );
      if ( AClient = oA ) and not bNested then
      begin
        bNested     := True;
        // A repaint inside an event: an inner round, removing A itself on the way
        oFanOut.ForEach( fInnerRound );
      end;
      if AClient = oB then
        oLog.Add( 'count' + oFanOut.Count.ToString );
    end );
  fInnerRound       := nil; // it stands in the frame it captured: kept, the two would hold each other
  Assert.AreEqual( 'A,innerA,innerB,innerC,B,count2,C', FLog.CommaText );
  FLog.Clear;
  Round;
  Assert.AreEqual( 'B,C', FLog.CommaText );

end;

procedure TTestCodeEditorFanOut.FaultEventReAdds_CalledNextRound;
begin

  var oLog          := FLog;
  var oFanOut       : TGuardedFanOut<TFanOutProbe> := nil;
  var oReAdding     := TGuardedFanOut<TFanOutProbe>.Create(
    procedure( const AClient: TFanOutProbe; const AError: Exception )
    begin
      oLog.Add( 'fault:' + AClient.Name );
      oFanOut.Add( AClient );
    end );
  oFanOut           := oReAdding;
  try
    oReAdding.Add( FA );
    oReAdding.Add( FB );
    var oA          := FA;
    var bRaised     := False;
    oReAdding.ForEach(
      procedure( AClient: TFanOutProbe )
      begin
        if ( AClient = oA ) and not bRaised then
        begin
          bRaised   := True;
          ClientFails( 'once' );
        end;
        oLog.Add( AClient.Name );
      end );
    Assert.AreEqual( 'fault:A,B', FLog.CommaText, 'A is not called again in the round it raised in' );
    FLog.Clear;
    oReAdding.ForEach(
      procedure( AClient: TFanOutProbe )
      begin
        oLog.Add( AClient.Name );
      end );
    Assert.AreEqual( 'B,A', FLog.CommaText, 'Added back at the end' );
  finally
    oReAdding.Free;
  end;

end;

procedure TTestCodeEditorFanOut.Refusals;
begin

  Assert.WillRaise(
    procedure
    begin
      TGuardedFanOut<TFanOutProbe>.Create( nil ).Free;
    end, EArgumentNilException );
  Assert.WillRaise(
    procedure
    begin
      FFanOut.Add( nil );
    end, EArgumentNilException );
  FFanOut.Add( FA );
  Assert.WillRaise(
    procedure
    begin
      FFanOut.Add( FA );
    end, EInvalidOpException );
  Assert.IsFalse( FFanOut.Remove( FB ), 'Never added' );
  Assert.WillRaise(
    procedure
    begin
      FFanOut.Remove( nil );
    end, EArgumentNilException );
  Assert.IsTrue( FFanOut.Remove( FA ) );
  Assert.IsFalse( FFanOut.Remove( FA ), 'Removed already' );
  Assert.AreEqual( 0, FFanOut.Count );

end;

procedure TTestCodeEditorFanOut.Dispatching_OnlyInsideRound;
begin

  FFanOut.Add( FA );
  var oFanOut       := FFanOut;
  var bOuter        := False;
  var bInner        := False;
  Assert.IsFalse( FFanOut.Dispatching );
  FFanOut.ForEach(
    procedure( AClient: TFanOutProbe )
    begin
      bOuter        := oFanOut.Dispatching;
      oFanOut.ForEach(
        procedure( AInner: TFanOutProbe )
        begin
          bInner    := oFanOut.Dispatching;
        end );
      ClientFails( 'after the inner round' );
    end );
  Assert.IsTrue( bOuter );
  Assert.IsTrue( bInner );
  Assert.IsFalse( FFanOut.Dispatching, 'Back to False after a round whose client raised' );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestCodeEditorFanOut );

end.
