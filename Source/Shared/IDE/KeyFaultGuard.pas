{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit KeyFaultGuard;

/// <summary>
/// Keeps an exception in a shortcut's handler from leaving it.  One that unwound out of the IDE's keystroke processing
/// blocked every later key in the 64-bit IDE until a restart ( 2026-07-13 ), so every <c>IOTAKeyboardBinding</c> handler
/// of the plug-in runs through <see cref="KeyFaults"/>.  Free of ToolsAPI, so it can be tested.
/// </summary>

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>Runs shortcut handlers.  Main thread only.</summary>
  TKeyFaultGuard = class( TObject )
  private
    /// <summary>Tells the user about a fault.</summary>
    FShow: TProc<string>;
    /// <summary>The features whose fault has been shown.</summary>
    FShown: TList<string>;
  public
    /// <summary>Makes a guard that has shown nothing yet.</summary>
    /// <param name="AShow">Tells the user about a fault.</param>
    /// <exception cref="EArgumentNilException">AShow is nil.</exception>
    constructor Create( const AShow: TProc<string> );
    /// <summary>Frees the guard.</summary>
    destructor Destroy; override;
    /// <summary>Runs a handler.  The first fault of each feature is shown and its key is used up.  Later ones are only
    /// logged and their keys go on to the IDE, so a fault that comes with every keystroke cannot open a box per key.
    /// An <c>EAbort</c> is a cancel, not a fault: its key is used up and nothing is shown.</summary>
    /// <param name="AFeature">The feature, as the user knows it.</param>
    /// <param name="AHandler">The handler; returns True when it has dealt with the key.</param>
    /// <returns>True when the key has been dealt with.</returns>
    function Run( const AFeature: string; const AHandler: TFunc<Boolean> ): Boolean;
  end;

/// <summary>The plug-in's guard, which shows a fault in a message box over the IDE.</summary>
/// <returns>The one instance.</returns>
function KeyFaults: TKeyFaultGuard;

implementation

uses
  Winapi.Windows, StartupNotices;

var
  /// <summary>The instance <see cref="KeyFaults"/> gives out.</summary>
  GKeyFaults        : TKeyFaultGuard;

function KeyFaults: TKeyFaultGuard;
begin
  Result            := GKeyFaults;
end;

{ TKeyFaultGuard }

constructor TKeyFaultGuard.Create( const AShow: TProc<string> );
begin
  inherited Create;
  if not Assigned( AShow ) then
    raise EArgumentNilException.Create( 'TKeyFaultGuard needs a way to show a fault' );
  FShow             := AShow;
  FShown            := TList<string>.Create;
end;

destructor TKeyFaultGuard.Destroy;
begin
  FShown.Free;
  inherited Destroy;
end;

function TKeyFaultGuard.Run( const AFeature: string; const AHandler: TFunc<Boolean> ): Boolean;
begin
  try
    Result          := AHandler;
  except
    on EAbort do
      Result        := True; // the handler had taken the key when it was cancelled
    on E: Exception do
    begin
      OutputDebugString( PChar( Format( 'DDevExtensions: shortcut of %s: %s: %s', [ AFeature, E.ClassName, E.Message ] ) ) );
      Result        := not FShown.Contains( AFeature );
      if Result then
      begin
        FShown.Add( AFeature ); // before the box, which pumps messages
        FShow( Format( 'The shortcut of %s failed:'#13#10#13#10'%s ( %s )'#13#10#13#10'This is shown once until the IDE is ' +
          'restarted.', [ AFeature, E.Message, E.ClassName ] ) );
      end;
    end;
  end;
end;

initialization
  GKeyFaults        := TKeyFaultGuard.Create(
    procedure( AText: string )
    begin
      UserNotices.Add( AText, nkError );
    end );

finalization
  FreeAndNil( GKeyFaults );

end.
