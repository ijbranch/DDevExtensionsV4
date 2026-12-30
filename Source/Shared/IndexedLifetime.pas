{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{* Written by us in Plus Pack ( 1.1.6 ) on the release rules of that          *}
{* project's Biota TNotifierLifetime ( Delphi Worlds ); brought into V4,      *}
{* where Abandon was added.                                                   *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The release rules of a registration the IDE keeps by index ( an IDE notifier, a keyboard binding ), apart from
/// the ToolsAPI service that registers it, so they can be compiled and tested outside the IDE.
/// </summary>
unit IndexedLifetime;

interface

type
  /// <summary>Takes a registration out of the IDE service that returned its index.</summary>
  /// <param name="AIndex">The index the service returned.</param>
  TIndexedRemover = reference to procedure( const AIndex: Integer );

  /// <summary>Owns one registration that an IDE service keeps by index: removes it in <c>Unregister</c> or the
  /// destructor, once, letting go of what it holds first, so a feature's shutdown can take it out while the IDE's
  /// services still exist.  A registration left behind faults the IDE at close.</summary>
  TIndexedLifetime = class
  private
    /// <summary>What was registered, held until <c>Unregister</c>; nil when nothing is.</summary>
    FHeld: IInterface;
    /// <summary>The index the service returned, or -1 when nothing is registered.</summary>
    FIndex: Integer;
    /// <summary>Removes the registration from its service; nil when nothing is registered.</summary>
    FRemover: TIndexedRemover;
  public
    /// <summary>Takes over a registration already made.</summary>
    /// <param name="AHeld">What was registered, kept alive until <c>Unregister</c>; may be nil.</param>
    /// <param name="AIndex">The index the service returned; -1 when nothing was registered, which
    /// <c>Unregister</c> then never removes.</param>
    /// <param name="ARemover">Removes the registration; nil when there is no service to remove it from.</param>
    constructor Create( const AHeld: IInterface; const AIndex: Integer; const ARemover: TIndexedRemover );
    /// <summary>Calls <c>Unregister</c>, then frees the object.</summary>
    destructor Destroy; override;
    /// <summary>Lets go of what it holds and calls the remover with the index if both exist, once: a later call, or
    /// the destructor, does nothing.  Call it while the IDE's services exist.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the remover raises: not caught, so a failure is reported as the defect
    /// it is; everything is let go of all the same, and the remover is not called again.</exception>
    procedure Unregister;
    /// <summary>Lets go of what it holds WITHOUT calling the remover: for a registration the service has already
    /// dropped itself ( the IDE calls <c>IOTANotifier.Destroyed</c> when it removes a notifier ), where removing it
    /// again by its old index could take out another expert's registration.  A later <c>Unregister</c>, or the
    /// destructor, does nothing.</summary>
    procedure Abandon;
    /// <summary>Unregisters and frees a lifetime held in a variable, and sets the variable to nil first, so it never
    /// refers to a freed or half-destroyed object, even when the remover raises.  Use it in place of <c>Free</c>.
    /// </summary>
    /// <param name="ALifetime">The variable holding the lifetime; nil is accepted and does nothing.</param>
    /// <exception cref="System.SysUtils.Exception">Whatever <c>Unregister</c> raises; the lifetime is freed all the same.</exception>
    class procedure ReleaseAndNil( var ALifetime: TIndexedLifetime ); static;
    /// <summary>The index of the registration, or -1 when none is registered ( also after <c>Unregister</c> ).
    /// </summary>
    property Index: Integer read FIndex;
  end;

implementation

{ TIndexedLifetime }

constructor TIndexedLifetime.Create( const AHeld: IInterface; const AIndex: Integer; const ARemover: TIndexedRemover );
begin
  inherited Create;
  FHeld := AHeld;
  FIndex := AIndex;
  FRemover := ARemover;
end;

destructor TIndexedLifetime.Destroy;
begin
  Unregister;
  inherited;
end;

class procedure TIndexedLifetime.ReleaseAndNil( var ALifetime: TIndexedLifetime );
var
  LLifetime: TIndexedLifetime;
begin
  LLifetime := ALifetime;
  ALifetime := nil;
  if LLifetime <> nil then
  begin
    try
      LLifetime.Unregister;
    finally
      // Unregister has already let go of everything, so the destructor asks the IDE nothing and cannot raise
      LLifetime.Free;
    end;
  end;
end;

procedure TIndexedLifetime.Abandon;
begin
  FRemover := nil;
  FIndex := -1;
  FHeld := nil;
end;

procedure TIndexedLifetime.Unregister;
var
  LRemover: TIndexedRemover;
  LIndex: Integer;
begin
  // Let go first, so the IDE is asked once: a remover that raises is not retried by the destructor.  The exception
  // is not caught: a failure here is a defect for EurekaLog to report ( a catch-all hid our own bugs as well ).
  LRemover := FRemover;
  LIndex := FIndex;
  FRemover := nil;
  FIndex := -1;
  FHeld := nil;
  if Assigned( LRemover ) and ( LIndex >= 0 ) then
    LRemover( LIndex );
end;

end.
