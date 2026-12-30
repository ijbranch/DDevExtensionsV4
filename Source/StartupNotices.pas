{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit StartupNotices;

/// <summary>
/// What DDevExtensions has to tell the user while the IDE loads its experts: a message box then opens behind the splash
/// screen, the IDE looks hung, and a command-line build waits for a click nobody can give.  So a notice is kept until
/// the IDE's main form is up; after that one is shown at once.
/// </summary>

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>How serious a notice is, for its icon.</summary>
  TNoticeKind       = ( nkWarning, nkError );

  /// <summary>Shows one notice to the user.</summary>
  /// <param name="AText">The notice.</param>
  /// <param name="AKind">How serious it is.</param>
  TShowNotice       = reference to procedure( const AText: string; AKind: TNoticeKind );

  /// <summary>Keeps notices until they can be seen.  Main thread only.</summary>
  TStartupNotices = class( TObject )
  private
    /// <summary>The notices kept, oldest first.</summary>
    FWaiting: TList<TPair<string, TNoticeKind>>;
    /// <summary>Shows a notice.</summary>
    FShow: TShowNotice;
    /// <summary>True from <see cref="Release"/> on: a new notice is shown at once.</summary>
    FReleased: Boolean;
    /// <summary>True from <see cref="Drop"/> on: a new notice is only written to the debugger output.</summary>
    FDropped: Boolean;
    /// <summary>The text of every notice added, oldest first.</summary>
    FGiven: TArray<string>;
  public
    /// <summary>Starts keeping notices.</summary>
    /// <param name="AShow">Shows one notice.</param>
    /// <exception cref="EArgumentNilException">AShow is nil.</exception>
    constructor Create( const AShow: TShowNotice );
    /// <summary>Drops what was never shown.</summary>
    destructor Destroy; override;
    /// <summary>Keeps a notice until <see cref="Release"/>, or shows it at once after that.  After <see cref="Drop"/> it is
    /// not shown.  Every notice also goes to the debugger output.</summary>
    /// <param name="AText">The notice.</param>
    /// <param name="AKind">How serious it is.</param>
    procedure Add( const AText: string; AKind: TNoticeKind );
    /// <summary>The IDE's main form is up: shows every notice kept, oldest first, and each later one at once.</summary>
    procedure Release;
    /// <summary>The wizard is going: forgets the notices kept, and shows no later one: a box would hold up the
    /// IDE's close, and could stay open after the wizard has gone.</summary>
    procedure Drop;
    /// <summary>The text of every notice added since the start, oldest first, for the diagnostic report.</summary>
    property Given: TArray<string> read FGiven;
  end;

/// <summary>The plug-in's notices, shown in a message box over the IDE.</summary>
/// <returns>The one instance.</returns>
function UserNotices: TStartupNotices;

implementation

uses
  Winapi.Windows, Vcl.Forms;

var
  /// <summary>The instance <see cref="UserNotices"/> gives out.</summary>
  GUserNotices      : TStartupNotices;

function UserNotices: TStartupNotices;
begin
  Result            := GUserNotices;
end;

/// <summary>Shows a notice in a message box over the IDE.</summary>
/// <param name="AText">The notice.</param>
/// <param name="AKind">How serious it is.</param>
procedure ShowNoticeBox( const AText: string; AKind: TNoticeKind );
const
  Icons             : array[ TNoticeKind ] of Cardinal = ( MB_ICONWARNING, MB_ICONERROR );
begin
  Application.MessageBox( PChar( AText ), 'DDevExtensions', MB_OK or Icons[ AKind ] );
end;

{ TStartupNotices }

constructor TStartupNotices.Create( const AShow: TShowNotice );
begin
  inherited Create;
  if not Assigned( AShow ) then
    raise EArgumentNilException.Create( 'TStartupNotices needs a way to show a notice' );
  FShow             := AShow;
  FWaiting          := TList<TPair<string, TNoticeKind>>.Create;
end;

destructor TStartupNotices.Destroy;
begin
  FWaiting.Free;
  inherited Destroy;
end;

procedure TStartupNotices.Add( const AText: string; AKind: TNoticeKind );
begin
  OutputDebugString( PChar( 'DDevExtensions: ' + AText ) );
  FGiven            := FGiven + [ AText ];
  if FDropped then
    Exit;
  if FReleased then
    FShow( AText, AKind )
  else
    FWaiting.Add( TPair<string, TNoticeKind>.Create( AText, AKind ) );
end;

procedure TStartupNotices.Release;
begin
  FReleased         := True;
  // Taken out one at a time, before each is shown: a box pumps messages, and the wizard could go while it is up
  while FWaiting.Count > 0 do
  begin
    var rNotice     := FWaiting.ExtractAt( 0 );
    FShow( rNotice.Key, rNotice.Value );
  end;
end;

procedure TStartupNotices.Drop;
begin
  FDropped          := True;
  FWaiting.Clear;
end;

initialization
  GUserNotices      := TStartupNotices.Create( ShowNoticeBox );

finalization
  FreeAndNil( GUserNotices );

end.
