{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>The one code-editor notifier the features share ( Method Separators, Bookmark Guide ): it is registered
/// with the IDE when its first client is added and taken out when its last is removed, and it passes each event to
/// its clients through a guarded fan-out, so a client that raises is dropped and told once while the others go on.
/// A gutter column belongs to the notifier it was asked for with, so the columns are asked for here, and a client's
/// columns go with it.</summary>
/// <remarks>The notifier asks the IDE once, at registration, for the union of what its clients use: window, mouse,
/// keyboard, begin and end of paint, the end of each line's paint and the end of each line's gutter paint.  A client
/// filters what it does not want.  A client needing another stage widens the union here.  It implements
/// <c>INTACodeEditorEvents370</c> beside <c>INTACodeEditorEvents</c> for the keyboard events, the shape of Delphi 13's
/// own <c>TNTACodeEditorNotifier</c>, which Plus Pack's Bookmark Guide ran in both IDEs.</remarks>
unit CodeEditorEventsHub;

interface

uses
  System.SysUtils, System.Classes, System.Types, Vcl.Controls, ToolsAPI, ToolsAPI.Editor;

type
  /// <summary>A feature that takes code-editor events from the shared notifier.  Every event is a no-op until
  /// overridden.  Events arrive on the main thread, often inside the IDE's own painting or mouse handling: a client
  /// adds or removes no client and changes no column inside one ( queue it ).</summary>
  TCodeEditorClient = class abstract
  public
    /// <summary>The editor scrolled.</summary>
    /// <param name="AEditor">The editor control.</param>
    procedure Scrolled( const AEditor: TWinControl ); virtual;
    /// <summary>The editor changed size.</summary>
    /// <param name="AEditor">The editor control.</param>
    procedure Resized( const AEditor: TWinControl ); virtual;
    /// <summary>The mouse moved over the editor.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AX">The horizontal position, in the editor.</param>
    /// <param name="AY">The vertical position, in the editor.</param>
    procedure MouseMoved( const AEditor: TWinControl; const AX, AY: Integer ); virtual;
    /// <summary>A key went down in the editor.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AKey">The key.</param>
    /// <param name="AShift">The keys held.</param>
    procedure KeyDown( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState ); virtual;
    /// <summary>A key came up in the editor.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AKey">The key.</param>
    /// <param name="AShift">The keys held.</param>
    procedure KeyUp( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState ); virtual;
    /// <summary>The editor is about to paint.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AForceFullRepaint">True when all of it is painted.</param>
    procedure BeginPaint( const AEditor: TWinControl; const AForceFullRepaint: Boolean ); virtual;
    /// <summary>A line's paint stage, before or after the IDE paints it ( only <c>plsEndPaint</c> is asked for ).
    /// </summary>
    /// <param name="ARect">The line's bounds.</param>
    /// <param name="AStage">The stage.</param>
    /// <param name="ABeforeEvent">True before the IDE paints it.</param>
    /// <param name="AContext">The editor and line.</param>
    procedure PaintLine( const ARect: TRect; const AStage: TPaintLineStage; const ABeforeEvent: Boolean;
      const AContext: INTACodeEditorPaintContext ); virtual;
    /// <summary>A line's gutter paint stage, before or after the IDE paints it ( only <c>pgsEndPaint</c> is asked
    /// for ).</summary>
    /// <param name="ARect">The gutter's bounds on the line.</param>
    /// <param name="AStage">The stage.</param>
    /// <param name="ABeforeEvent">True before the IDE paints it.</param>
    /// <param name="AContext">The editor and line.</param>
    procedure PaintGutter( const ARect: TRect; const AStage: TPaintGutterStage; const ABeforeEvent: Boolean;
      const AContext: INTACodeEditorPaintContext ); virtual;
    /// <summary>An event raised: the client has been dropped and is called no more.  It may be inside the IDE's
    /// painting, so it changes no registration here: it queues its clean-up ( removing the client, which takes its
    /// columns with it ).  It must not raise.</summary>
    /// <param name="AError">What the event raised; freed after this call.</param>
    procedure Faulted( const AError: Exception ); virtual; abstract;
  end;

/// <summary>Adds a client, registering the shared notifier with the IDE when it is the first.</summary>
/// <param name="AClient">The client; not owned.</param>
/// <exception cref="System.SysUtils.EArgumentNilException">AClient is nil.</exception>
/// <exception cref="System.SysUtils.EInvalidOpException">The client is added already, or an event is going round
/// ( queue the call ).</exception>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no code-editor services, or refused the
/// notifier.</exception>
procedure AddCodeEditorClient( const AClient: TCodeEditorClient );

/// <summary>Removes a client and the gutter columns asked for for it, taking the shared notifier out of the IDE when
/// it was the last.  When it raises, the client is still added only if the call was refused before it began ( see
/// <see cref="CodeEditorClientAdded"/> before freeing the client ).</summary>
/// <param name="AClient">The client.</param>
/// <exception cref="System.SysUtils.EInvalidOpException">The client is not added ( removed already, or never ), or an
/// event is going round ( queue the call; nothing was changed ).</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a column or the notifier; every
/// removal is still tried.</exception>
procedure RemoveCodeEditorClient( const AClient: TCodeEditorClient );

/// <summary>Whether a client has been added and not removed ( a client dropped for raising still counts until it
/// is removed ).</summary>
/// <param name="AClient">The client.</param>
/// <returns>True when it has.</returns>
function CodeEditorClientAdded( const AClient: TCodeEditorClient ): Boolean;

/// <summary>Whether a code-editor event is going round now, when adding or removing a client or a column is
/// refused.</summary>
/// <returns>True inside an event.</returns>
function CodeEditorEventsDispatching: Boolean;

/// <summary>Repaints every code editor the IDE has, for a changed setting; nothing when it offers no code-editor
/// services.</summary>
procedure InvalidateCodeEditors;

/// <summary>Asks the IDE for a gutter column of the shared notifier's, for a client.</summary>
/// <param name="AClient">The client, added.</param>
/// <param name="AWidth">The column's width at 96 DPI; the editor scales it.</param>
/// <param name="APosition">Where the column goes.</param>
/// <returns>The column's index, or -1 when the IDE refused it.</returns>
/// <exception cref="System.SysUtils.EInvalidOpException">The client is not added, or an event is going round.
/// </exception>
function RequestCodeEditorGutterColumn( const AClient: TCodeEditorClient; const AWidth: Integer;
  const APosition: TGutterColumnPosition ): Integer;

/// <summary>Gives back a gutter column a client asked for.</summary>
/// <param name="AClient">The client.</param>
/// <param name="AColumn">The column's index, as <see cref="RequestCodeEditorGutterColumn"/> gave it.</param>
/// <exception cref="System.SysUtils.EInvalidOpException">The client holds no such column, or an event is going
/// round.</exception>
procedure RemoveCodeEditorGutterColumn( const AClient: TCodeEditorClient; const AColumn: Integer );

/// <summary>Tells which lines of an editor are hidden in a fold.  <c>ToolsAPI</c> knows that only of the lines on
/// screen, so the editor itself is asked.</summary>
/// <param name="AEditor">The editor control.</param>
/// <returns>True for a hidden line; nil when this IDE does not export the editor's method, and folds are then not
/// allowed for.</returns>
function HiddenLinesOf( const AEditor: TWinControl ): TFunc<Integer, Boolean>;

implementation

uses
  Winapi.Windows, System.Generics.Collections, IndexedLifetime, CodeEditorFanOut, IDEHooks;

type
  TCodeEditorHub = class;

  /// <summary>The notifier the IDE is given: it passes each event to the hub, and nothing once detached ( the IDE
  /// may call it a little after its removal ).</summary>
  TCodeEditorHubNotifier = class( TNotifierObject, INTACodeEditorEvents, INTACodeEditorEvents370 )
  private
    /// <summary>The hub; nil once detached.</summary>
    FHub: TCodeEditorHub;
  public
    /// <summary>Creates the notifier for a hub.</summary>
    /// <param name="AHub">The hub.</param>
    constructor Create( const AHub: TCodeEditorHub );
    /// <summary>Stops passing events on.</summary>
    procedure Detach;
    /// <summary>Passed on as <c>Scrolled</c>.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Direction">The direction.</param>
    procedure EditorScrolled( const Editor: TWinControl; const Direction: TCodeEditorScrollDirection );
    /// <summary>Passed on as <c>Resized</c>.</summary>
    /// <param name="Editor">The editor control.</param>
    procedure EditorResized( const Editor: TWinControl );
    /// <summary>Not passed on.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="LogicalLineNum">The line folded.</param>
    procedure EditorElided( const Editor: TWinControl; const LogicalLineNum: Integer );
    /// <summary>Not passed on.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="LogicalLineNum">The line unfolded.</param>
    procedure EditorUnElided( const Editor: TWinControl; const LogicalLineNum: Integer );
    /// <summary>Not passed on: no client takes clicks.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Button">The button.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    procedure EditorMouseDown( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer ); overload;
    /// <summary>Passed on as <c>MouseMoved</c>.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    procedure EditorMouseMove( const Editor: TWinControl; Shift: TShiftState; X, Y: Integer );
    /// <summary>Not passed on: no client takes clicks.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Button">The button.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    procedure EditorMouseUp( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
      X, Y: Integer ); overload;
    /// <summary>Passed on as <c>BeginPaint</c>.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="ForceFullRepaint">True when all of it is painted.</param>
    procedure BeginPaint( const Editor: TWinControl; const ForceFullRepaint: Boolean );
    /// <summary>Not passed on.</summary>
    /// <param name="Editor">The editor control.</param>
    procedure EndPaint( const Editor: TWinControl );
    /// <summary>Passed on as <c>PaintLine</c>; the IDE always paints the line.</summary>
    /// <param name="Rect">The line's bounds.</param>
    /// <param name="Stage">The stage.</param>
    /// <param name="BeforeEvent">True before the IDE paints it.</param>
    /// <param name="AllowDefaultPainting">Left as it is.</param>
    /// <param name="Context">The editor and line.</param>
    procedure PaintLine( const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext );
    /// <summary>Passed on as <c>PaintGutter</c>; the IDE always paints the gutter.</summary>
    /// <param name="Rect">The gutter's bounds.</param>
    /// <param name="Stage">The stage.</param>
    /// <param name="BeforeEvent">True before the IDE paints it.</param>
    /// <param name="AllowDefaultPainting">Left as it is.</param>
    /// <param name="Context">The editor and line.</param>
    procedure PaintGutter( const Rect: TRect; const Stage: TPaintGutterStage; const BeforeEvent: Boolean;
      var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext );
    /// <summary>Not asked for.</summary>
    /// <param name="Rect">The text's bounds.</param>
    /// <param name="ColNum">The first column.</param>
    /// <param name="Text">The text.</param>
    /// <param name="SyntaxCode">Its kind.</param>
    /// <param name="Hilight">True when selected.</param>
    /// <param name="BeforeEvent">True before the IDE paints it.</param>
    /// <param name="AllowDefaultPainting">Left as it is.</param>
    /// <param name="Context">The editor and line.</param>
    procedure PaintText( const Rect: TRect; const ColNum: SmallInt; const Text: string;
      const SyntaxCode: TOTASyntaxCode; const Hilight, BeforeEvent: Boolean; var AllowDefaultPainting: Boolean;
      const Context: INTACodeEditorPaintContext );
    /// <summary>The union of what the clients use ( see the unit's remarks ).</summary>
    /// <returns>The events asked for.</returns>
    function AllowedEvents: TCodeEditorEvents;
    /// <summary>The end of each line's gutter paint.</summary>
    /// <returns>The gutter stages asked for.</returns>
    function AllowedGutterStages: TPaintGutterStages;
    /// <summary>The end of each line's paint.</summary>
    /// <returns>The line stages asked for.</returns>
    function AllowedLineStages: TPaintLineStages;
    /// <summary>None.</summary>
    /// <returns>An empty set.</returns>
    function UIOptions: TCodeEditorUIOptions;
    /// <summary>Not passed on: no client takes clicks.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Button">The button.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    /// <param name="Handled">Left as it is.</param>
    procedure EditorMouseDown( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer;
      var Handled: Boolean ); overload;
    /// <summary>Not passed on: no client takes clicks.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Button">The button.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">The horizontal position.</param>
    /// <param name="Y">The vertical position.</param>
    /// <param name="Handled">Left as it is.</param>
    procedure EditorMouseUp( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState; X, Y: Integer;
      var Handled: Boolean ); overload;
    /// <summary>Passed on as <c>KeyDown</c>; the key goes on to the editor.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Key">The key.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="Handled">Left as it is.</param>
    procedure EditorKeyDown( const Editor: TWinControl; Key: Word; Shift: TShiftState; var Handled: Boolean );
    /// <summary>Passed on as <c>KeyUp</c>; the key goes on to the editor.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="Key">The key.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="Handled">Left as it is.</param>
    procedure EditorKeyUp( const Editor: TWinControl; Key: Word; Shift: TShiftState; var Handled: Boolean );
    /// <summary>Not passed on.</summary>
    /// <param name="Editor">The editor control.</param>
    /// <param name="X">The column.</param>
    /// <param name="Y">The line.</param>
    procedure EditorSetCaretPos( const Editor: TWinControl; X, Y: Integer );
  end;

  /// <summary>A gutter column and the client it was asked for.</summary>
  TClientColumn = record
    /// <summary>The client.</summary>
    Client: TCodeEditorClient;
    /// <summary>The column's index with the IDE.</summary>
    Column: Integer;
  end;

  /// <summary>The registration with the IDE and the clients; one while any client is added.</summary>
  TCodeEditorHub = class
  private
    /// <summary>The services the notifier was registered with, kept so it is taken out of the same.</summary>
    FServices: INTACodeEditorServices;
    /// <summary>The notifier the IDE holds.</summary>
    FNotifier: TCodeEditorHubNotifier;
    /// <summary>The notifier's registration.</summary>
    FLifetime: TIndexedLifetime;
    /// <summary>The clients still called.</summary>
    FFanOut: TGuardedFanOut<TCodeEditorClient>;
    /// <summary>Every client added and not removed, those dropped for raising too.</summary>
    FClients: TList<TCodeEditorClient>;
    /// <summary>The columns asked for, with their clients.</summary>
    FColumns: TList<TClientColumn>;
  public
    /// <summary>Registers the notifier with the IDE.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">No code-editor services, or the notifier refused.
    /// </exception>
    constructor Create;
    /// <summary>Takes the notifier out of the IDE and frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Refuses a change while an event is going round.</summary>
    /// <param name="AWhat">The change, for the message.</param>
    /// <exception cref="System.SysUtils.EInvalidOpException">An event is going round.</exception>
    procedure CheckNotDispatching( const AWhat: string );
    /// <summary>Gives back one column.</summary>
    /// <param name="AIndex">Its index in <see cref="FColumns"/>.</param>
    procedure DropColumn( const AIndex: Integer );
  end;

var
  /// <summary>The hub, while any client is added.</summary>
  GHub: TCodeEditorHub;

{ TCodeEditorClient }

procedure TCodeEditorClient.Scrolled( const AEditor: TWinControl );
begin
end;

procedure TCodeEditorClient.Resized( const AEditor: TWinControl );
begin
end;

procedure TCodeEditorClient.MouseMoved( const AEditor: TWinControl; const AX, AY: Integer );
begin
end;

procedure TCodeEditorClient.KeyDown( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState );
begin
end;

procedure TCodeEditorClient.KeyUp( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState );
begin
end;

procedure TCodeEditorClient.BeginPaint( const AEditor: TWinControl; const AForceFullRepaint: Boolean );
begin
end;

procedure TCodeEditorClient.PaintLine( const ARect: TRect; const AStage: TPaintLineStage; const ABeforeEvent: Boolean;
  const AContext: INTACodeEditorPaintContext );
begin
end;

procedure TCodeEditorClient.PaintGutter( const ARect: TRect; const AStage: TPaintGutterStage;
  const ABeforeEvent: Boolean; const AContext: INTACodeEditorPaintContext );
begin
end;

{ TCodeEditorHubNotifier }

constructor TCodeEditorHubNotifier.Create( const AHub: TCodeEditorHub );
begin

  inherited Create;
  FHub              := AHub;

end;

procedure TCodeEditorHubNotifier.Detach;
begin

  FHub              := nil;

end;

procedure TCodeEditorHubNotifier.EditorScrolled( const Editor: TWinControl; const Direction: TCodeEditorScrollDirection );
begin

  if FHub <> nil then
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.Scrolled( Editor );
      end );

end;

procedure TCodeEditorHubNotifier.EditorResized( const Editor: TWinControl );
begin

  if FHub <> nil then
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.Resized( Editor );
      end );

end;

procedure TCodeEditorHubNotifier.EditorElided( const Editor: TWinControl; const LogicalLineNum: Integer );
begin
end;

procedure TCodeEditorHubNotifier.EditorUnElided( const Editor: TWinControl; const LogicalLineNum: Integer );
begin
end;

procedure TCodeEditorHubNotifier.EditorMouseDown( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer );
begin
end;

procedure TCodeEditorHubNotifier.EditorMouseMove( const Editor: TWinControl; Shift: TShiftState; X, Y: Integer );
begin

  if FHub <> nil then
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.MouseMoved( Editor, X, Y );
      end );

end;

procedure TCodeEditorHubNotifier.EditorMouseUp( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer );
begin
end;

procedure TCodeEditorHubNotifier.BeginPaint( const Editor: TWinControl; const ForceFullRepaint: Boolean );
begin

  if FHub <> nil then
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.BeginPaint( Editor, ForceFullRepaint );
      end );

end;

procedure TCodeEditorHubNotifier.EndPaint( const Editor: TWinControl );
begin
end;

procedure TCodeEditorHubNotifier.PaintLine( const Rect: TRect; const Stage: TPaintLineStage; const BeforeEvent: Boolean;
  var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext );
begin

  if FHub <> nil then
  begin
    var rRect       := Rect;
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.PaintLine( rRect, Stage, BeforeEvent, Context );
      end );
  end;

end;

procedure TCodeEditorHubNotifier.PaintGutter( const Rect: TRect; const Stage: TPaintGutterStage;
  const BeforeEvent: Boolean; var AllowDefaultPainting: Boolean; const Context: INTACodeEditorPaintContext );
begin

  if FHub <> nil then
  begin
    var rRect       := Rect;
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.PaintGutter( rRect, Stage, BeforeEvent, Context );
      end );
  end;

end;

procedure TCodeEditorHubNotifier.PaintText( const Rect: TRect; const ColNum: SmallInt; const Text: string;
  const SyntaxCode: TOTASyntaxCode; const Hilight, BeforeEvent: Boolean; var AllowDefaultPainting: Boolean;
  const Context: INTACodeEditorPaintContext );
begin
end;

function TCodeEditorHubNotifier.AllowedEvents: TCodeEditorEvents;
begin

  Result            := [ cevWindowEvents, cevMouseEvents, cevKeyboardEvents, cevBeginEndPaintEvents,
    cevPaintLineEvents, cevPaintGutterEvents ];

end;

function TCodeEditorHubNotifier.AllowedGutterStages: TPaintGutterStages;
begin

  Result            := [ pgsEndPaint ];

end;

function TCodeEditorHubNotifier.AllowedLineStages: TPaintLineStages;
begin

  Result            := [ plsEndPaint ];

end;

function TCodeEditorHubNotifier.UIOptions: TCodeEditorUIOptions;
begin

  Result            := [ ];

end;

procedure TCodeEditorHubNotifier.EditorMouseDown( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer; var Handled: Boolean );
begin
end;

procedure TCodeEditorHubNotifier.EditorMouseUp( const Editor: TWinControl; Button: TMouseButton; Shift: TShiftState;
  X, Y: Integer; var Handled: Boolean );
begin
end;

procedure TCodeEditorHubNotifier.EditorKeyDown( const Editor: TWinControl; Key: Word; Shift: TShiftState;
  var Handled: Boolean );
begin

  if FHub <> nil then
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.KeyDown( Editor, Key, Shift );
      end );

end;

procedure TCodeEditorHubNotifier.EditorKeyUp( const Editor: TWinControl; Key: Word; Shift: TShiftState;
  var Handled: Boolean );
begin

  if FHub <> nil then
    FHub.FFanOut.ForEach(
      procedure( AClient: TCodeEditorClient )
      begin
        AClient.KeyUp( Editor, Key, Shift );
      end );

end;

procedure TCodeEditorHubNotifier.EditorSetCaretPos( const Editor: TWinControl; X, Y: Integer );
begin
end;

{ TCodeEditorHub }

constructor TCodeEditorHub.Create;
begin

  inherited Create;
  FClients          := TList<TCodeEditorClient>.Create;
  FColumns          := TList<TClientColumn>.Create;
  FFanOut           := TGuardedFanOut<TCodeEditorClient>.Create(
    procedure( const AClient: TCodeEditorClient; const AError: Exception )
    begin
      AClient.Faulted( AError );
    end );
  var intfServices  : INTACodeEditorServices;
  if not Supports( BorlandIDEServices, INTACodeEditorServices, intfServices ) then
    raise ENotSupportedException.Create( 'The IDE offers no code-editor services' );
  FNotifier         := TCodeEditorHubNotifier.Create( Self );
  var intfNotifier  : INTACodeEditorEvents := FNotifier;
  var iIndex        := -1;
  try
    iIndex          := intfServices.AddEditorEventsNotifier( intfNotifier );
  finally
    if iIndex < 0 then
    begin
      // Refused or raised: the local interface frees the notifier on the way out, so the destructor must not reach it
      FNotifier.Detach;
      FNotifier     := nil;
    end;
  end;
  if iIndex < 0 then
    raise ENotSupportedException.Create( 'The IDE refused the code-editor notifier' );
  FLifetime         := TIndexedLifetime.Create( intfNotifier, iIndex,
    procedure( const AIndex: Integer )
    begin
      intfServices.RemoveEditorEventsNotifier( AIndex );
    end );
  FServices         := intfServices;

end;

destructor TCodeEditorHub.Destroy;
begin

  // Detached first: should the IDE call the notifier after its removal, it reaches nothing
  if FNotifier <> nil then
    FNotifier.Detach;
  try
    TIndexedLifetime.ReleaseAndNil( FLifetime );
  finally
    FServices       := nil;
    FFanOut.Free;
    FColumns.Free;
    FClients.Free;
    inherited Destroy;
  end;

end;

procedure TCodeEditorHub.CheckNotDispatching( const AWhat: string );
begin

  if FFanOut.Dispatching then
    raise EInvalidOpException.CreateFmt( 'Cannot %s while a code-editor event is going round: queue it', [ AWhat ] );

end;

procedure TCodeEditorHub.DropColumn( const AIndex: Integer );
begin

  var iColumn       := FColumns[ AIndex ].Column;
  // Out of the list first, so a removal the IDE refuses is not tried again
  FColumns.Delete( AIndex );
  FServices.RemoveGutterColumn( iColumn );

end;

{ The routines }

procedure AddCodeEditorClient( const AClient: TCodeEditorClient );
begin

  if AClient = nil then
    raise EArgumentNilException.Create( 'A code-editor client cannot be nil' );
  if GHub = nil then
    GHub            := TCodeEditorHub.Create
  else
  begin
    GHub.CheckNotDispatching( 'add a code-editor client' );
    if GHub.FClients.Contains( AClient ) then
      raise EInvalidOpException.Create( 'The code-editor client is added already' );
  end;
  GHub.FClients.Add( AClient );
  GHub.FFanOut.Add( AClient );

end;

procedure RemoveCodeEditorClient( const AClient: TCodeEditorClient );
begin

  if not CodeEditorClientAdded( AClient ) then
    raise EInvalidOpException.Create( 'The code-editor client is not added' );
  GHub.CheckNotDispatching( 'remove a code-editor client' );
  // Every removal is tried; the first failure goes on to the caller once the rest are done
  var oFirst        : TObject := nil;
  try
    for var iIndex  := GHub.FColumns.Count - 1 downto 0 do
      if GHub.FColumns[ iIndex ].Client = AClient then
        try
          GHub.DropColumn( iIndex );
        except
          on E: Exception do
            if oFirst = nil then
              oFirst := AcquireExceptionObject;
        end;
  finally
    GHub.FFanOut.Remove( AClient );
    GHub.FClients.Remove( AClient );
    if GHub.FClients.Count = 0 then
      try
        FreeAndNil( GHub );
      except
        on E: Exception do
          if oFirst = nil then
            oFirst  := AcquireExceptionObject;
      end;
  end;
  if oFirst <> nil then
    raise oFirst;

end;

function CodeEditorClientAdded( const AClient: TCodeEditorClient ): Boolean;
begin

  Result            := ( GHub <> nil ) and ( AClient <> nil ) and GHub.FClients.Contains( AClient );

end;

function CodeEditorEventsDispatching: Boolean;
begin

  Result            := ( GHub <> nil ) and GHub.FFanOut.Dispatching;

end;

procedure InvalidateCodeEditors;
begin

  var intfServices  : INTACodeEditorServices;
  if not Supports( BorlandIDEServices, INTACodeEditorServices, intfServices ) then
    Exit;
  // ToolsAPI does not say who owns the list: it is left to the IDE, never freed here
  var oEditors      := intfServices.GetKnownEditors;
  if oEditors <> nil then
    for var iEditor := 0 to oEditors.Count - 1 do
      intfServices.InvalidateEditor( oEditors[ iEditor ] );

end;

function RequestCodeEditorGutterColumn( const AClient: TCodeEditorClient; const AWidth: Integer;
  const APosition: TGutterColumnPosition ): Integer;
begin

  if not CodeEditorClientAdded( AClient ) then
    raise EInvalidOpException.Create( 'A gutter column is asked for only for a code-editor client added' );
  GHub.CheckNotDispatching( 'ask for a gutter column' );
  Result            := GHub.FServices.RequestGutterColumn( GHub.FLifetime.Index, AWidth, APosition );
  if Result < 0 then
    Exit;
  var rColumn       : TClientColumn;
  rColumn.Client    := AClient;
  rColumn.Column    := Result;
  GHub.FColumns.Add( rColumn );

end;

procedure RemoveCodeEditorGutterColumn( const AClient: TCodeEditorClient; const AColumn: Integer );
begin

  if GHub <> nil then
  begin
    GHub.CheckNotDispatching( 'remove a gutter column' );
    for var iIndex  := 0 to GHub.FColumns.Count - 1 do
      if ( GHub.FColumns[ iIndex ].Client = AClient ) and ( GHub.FColumns[ iIndex ].Column = AColumn ) then
      begin
        GHub.DropColumn( iIndex );
        Exit;
      end;
  end;
  raise EInvalidOpException.CreateFmt( 'The code-editor client holds no gutter column %d', [ AColumn ] );

end;

function HiddenLinesOf( const AEditor: TWinControl ): TFunc<Integer, Boolean>;
type
  TLineIsElided     = function( AEditor: TWinControl; ALine: Integer ): Boolean;
const
  {$IFDEF WIN64}
  cLineIsElided     = '_ZN13Editorcontrol18TCustomEditControl12LineIsElidedEi';
  {$ELSE}
  cLineIsElided     = '@Editorcontrol@TCustomEditControl@LineIsElided$qqri';
  {$ENDIF WIN64}
var
  fnElided          : TLineIsElided;
begin

  Result            := nil;
  @fnElided         := GetProcAddress( GetModuleHandle( coreide_bpl ), cLineIsElided );
  if not Assigned( fnElided ) then
    Exit;
  Result            :=
    function( ALine: Integer ): Boolean
    begin
      Result        := fnElided( AEditor, ALine );
    end;

end;

initialization

finalization
  // Every client removes itself when its feature is unloaded; one left is a defect, but its registration still
  // goes before the DLL does
  if GHub <> nil then
  begin
    OutputDebugString( 'DDevExtensions: a code-editor client was still added at unload' );
    try
      FreeAndNil( GHub );
    except
      // The IDE's services may be gone by now: a raise here would fault the IDE's close, and it is only logged
      on E: Exception do
        OutputDebugString( PChar( 'DDevExtensions: the code-editor notifier was not removed at unload: ' + E.Message ) );
    end;
  end;

end.
