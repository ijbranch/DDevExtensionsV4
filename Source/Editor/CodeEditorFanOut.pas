{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit CodeEditorFanOut;

/// <summary>A guarded fan-out: one source of events ( the shared code-editor notifier ) calling several clients in
/// turn.  A client that raises is dropped and told once, and the others go on being called, so one feature's fault
/// can neither stop another's nor raise into the IDE again and again.  Free of <c>ToolsAPI</c>, so its rules are
/// tested outside the IDE.</summary>

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>Told that a client raised and has been dropped.</summary>
  /// <param name="AClient">The client dropped.</param>
  /// <param name="AError">What it raised; freed by the RTL after the call.</param>
  TFanOutFaultEvent<T: class> = reference to procedure( const AClient: T; const AError: Exception );

  /// <summary>Calls each of its clients in the order they were added.  Adding or removing a client while a call is
  /// going round is allowed ( a client removed then is not called again; one added then is first called in the next
  /// round ), and a call may go round inside another ( a client that repaints the editor during an event ).  The
  /// main thread only.</summary>
  TGuardedFanOut<T: class> = class
  private
    /// <summary>The clients in order; a nil is a client removed while a call was going round, taken out when the
    /// outermost call ends.</summary>
    FClients: TList<T>;
    /// <summary>How many calls are going round now, nested ones included.</summary>
    FDepth: Integer;
    /// <summary>Told of each client dropped for raising.</summary>
    FOnFault: TFanOutFaultEvent<T>;
    /// <summary>Takes out the places of clients removed during a call.</summary>
    procedure Compact;
    /// <summary>The index of a client, or -1.</summary>
    /// <param name="AClient">The client.</param>
    /// <returns>Its index in <see cref="FClients"/>.</returns>
    function IndexOf( const AClient: T ): Integer;
  public
    /// <summary>Creates an empty fan-out.</summary>
    /// <param name="AOnFault">Told of each client dropped for raising.  It must not raise: an exception from it goes
    /// to the caller of <see cref="ForEach"/>.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">AOnFault is not assigned.</exception>
    constructor Create( const AOnFault: TFanOutFaultEvent<T> );
    /// <summary>Frees the list; the clients are not owned.</summary>
    destructor Destroy; override;
    /// <summary>Adds a client at the end.</summary>
    /// <param name="AClient">The client.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">AClient is nil.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">AClient is in the fan-out already.</exception>
    procedure Add( const AClient: T );
    /// <summary>Removes a client, if it is there.</summary>
    /// <param name="AClient">The client.</param>
    /// <returns>True when it was there; False when it was not ( never added, removed, or dropped for raising ).
    /// </returns>
    /// <exception cref="System.SysUtils.EArgumentNilException">AClient is nil.</exception>
    function Remove( const AClient: T ): Boolean;
    /// <summary>Whether a client is in the fan-out.</summary>
    /// <param name="AClient">The client.</param>
    /// <returns>True when it is.</returns>
    function Contains( const AClient: T ): Boolean;
    /// <summary>How many clients are in the fan-out.</summary>
    /// <returns>The count, without the places of clients removed during a call.</returns>
    function Count: Integer;
    /// <summary>Whether a call is going round now.</summary>
    /// <returns>True inside <see cref="ForEach"/>.</returns>
    function Dispatching: Boolean;
    /// <summary>Calls AProc for each client that was there when the call began and is still there when its turn
    /// comes.  A client whose call raises is dropped, then the fault event is called with it; the next client is
    /// called after that.</summary>
    /// <param name="AProc">The call.</param>
    procedure ForEach( const AProc: TProc<T> );
  end;

implementation

{ TGuardedFanOut<T> }

constructor TGuardedFanOut<T>.Create( const AOnFault: TFanOutFaultEvent<T> );
begin

  inherited Create;
  if not Assigned( AOnFault ) then
    raise EArgumentNilException.Create( 'A fan-out needs its fault event' );
  FOnFault          := AOnFault;
  FClients          := TList<T>.Create;

end;

destructor TGuardedFanOut<T>.Destroy;
begin

  FClients.Free;
  inherited Destroy;

end;

function TGuardedFanOut<T>.IndexOf( const AClient: T ): Integer;
begin

  for var iIndex    := 0 to FClients.Count - 1 do
    if FClients[ iIndex ] = AClient then
      Exit( iIndex );
  Result            := -1;

end;

procedure TGuardedFanOut<T>.Add( const AClient: T );
begin

  if AClient = nil then
    raise EArgumentNilException.Create( 'A fan-out client cannot be nil' );
  if IndexOf( AClient ) >= 0 then
    raise EInvalidOpException.Create( 'The client is in the fan-out already' );
  // At the end, past the count a call going round has taken: it is first called in the next round
  FClients.Add( AClient );

end;

function TGuardedFanOut<T>.Remove( const AClient: T ): Boolean;
begin

  if AClient = nil then
    raise EArgumentNilException.Create( 'A fan-out client cannot be nil' );
  var iIndex        := IndexOf( AClient );
  Result            := iIndex >= 0;
  if not Result then
    Exit;
  // A call going round holds indexes into the list, so its place is only emptied until the call ends
  if FDepth > 0 then
    FClients[ iIndex ] := nil
  else
    FClients.Delete( iIndex );

end;

function TGuardedFanOut<T>.Contains( const AClient: T ): Boolean;
begin

  Result            := ( AClient <> nil ) and ( IndexOf( AClient ) >= 0 );

end;

function TGuardedFanOut<T>.Count: Integer;
begin

  Result            := 0;
  for var oClient in FClients do
    if oClient <> nil then
      Inc( Result );

end;

function TGuardedFanOut<T>.Dispatching: Boolean;
begin

  Result            := FDepth > 0;

end;

procedure TGuardedFanOut<T>.Compact;
begin

  for var iIndex    := FClients.Count - 1 downto 0 do
    if FClients[ iIndex ] = nil then
      FClients.Delete( iIndex );

end;

procedure TGuardedFanOut<T>.ForEach( const AProc: TProc<T> );
begin

  Inc( FDepth );
  try
    // The count when the call began: a client added during it waits for the next round
    var iCount      := FClients.Count;
    for var iIndex  := 0 to iCount - 1 do
    begin
      var oClient   := FClients[ iIndex ];
      if oClient = nil then
        Continue;
      try
        AProc( oClient );
      except
        on E: Exception do
        begin
          // Dropped first, so the fault event may add it back or remove others without meeting it again here
          var iAt   := IndexOf( oClient );
          if iAt >= 0 then
            FClients[ iAt ] := nil;
          FOnFault( oClient, E );
        end;
      end;
    end;
  finally
    Dec( FDepth );
    if FDepth = 0 then
      Compact;
  end;

end;

end.
