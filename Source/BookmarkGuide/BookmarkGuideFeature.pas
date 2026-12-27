{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Bookmark Guide, by Jeremy North ( JED          *}
{* Software ).  Written anew for Plus Pack ( PP.AddIn.BookmarkGuide,          *}
{* 1.11.8 ), a later project, and moved here in 4.13.5; no code of XE Plus    *}
{* Pack's is used.                                                            *}
{*                                                                            *}
{******************************************************************************}

unit BookmarkGuideFeature;

/// <summary>The Bookmark Guide: a column of its own in the editor's gutter that shows an arrow on the top row when a
/// bookmark lies above the lines on screen, and on the bottom row when one lies below.  Resting the mouse on an arrow
/// shows those bookmarks' code in a preview; clicking one there goes to it.  A client of the shared code-editor
/// notifier ( <c>CodeEditorEventsHub</c> ), as Method Separators is.</summary>
/// <remarks>An event that raises drops the client at once ( the shared notifier's guard ); the column and the client
/// are then taken out by a one-shot timer, never inside the paint the fault came from, where removing a column would
/// change the list the IDE is painting.  Applying the settings again starts the guide afresh.</remarks>

interface

uses
  System.SysUtils, System.Classes, System.Types, System.Generics.Collections, Vcl.Controls, Vcl.ExtCtrls, Vcl.Graphics,
  ToolsAPI, ToolsAPI.Editor, TreePages, PluginConfig, CodeEditorEventsHub, BookmarkGuideCore, BookmarkGuideViews;

type
  TBookmarkGuideConfig = class;

  /// <summary>Which arrow, if any, a row shows.</summary>
  TBookmarkGuideArrow = (
    /// <summary>None.</summary>
    bgaNone,
    /// <summary>Bookmarks above the lines on screen ( the top row ).</summary>
    bgaAbove,
    /// <summary>Bookmarks below them ( the bottom row ).</summary>
    bgaBelow );

  /// <summary>The guide's client of the shared code-editor notifier: it passes the events the guide uses to its
  /// configuration, and nothing once detached.</summary>
  TBookmarkGuideClient = class( TCodeEditorClient )
  private
    /// <summary>The configuration; nil once detached.</summary>
    FOwner: TBookmarkGuideConfig;
  public
    /// <summary>Creates a client for a configuration.</summary>
    /// <param name="AOwner">The configuration.</param>
    constructor Create( const AOwner: TBookmarkGuideConfig );
    /// <summary>Stops passing events on.</summary>
    procedure Detach;
    /// <summary>Hides the preview and repaints the arrows' rows.</summary>
    /// <param name="AEditor">The editor control.</param>
    procedure Scrolled( const AEditor: TWinControl ); override;
    /// <summary>As <see cref="Scrolled"/>.</summary>
    /// <param name="AEditor">The editor control.</param>
    procedure Resized( const AEditor: TWinControl ); override;
    /// <summary>Starts or cancels the wait for a preview.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AX">The horizontal position.</param>
    /// <param name="AY">The vertical position.</param>
    procedure MouseMoved( const AEditor: TWinControl; const AX, AY: Integer ); override;
    /// <summary>Hides the preview.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AKey">The key.</param>
    /// <param name="AShift">The keys held.</param>
    procedure KeyDown( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState ); override;
    /// <summary>Repaints the arrows' rows: a key may have moved the view.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AKey">The key.</param>
    /// <param name="AShift">The keys held.</param>
    procedure KeyUp( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState ); override;
    /// <summary>Draws a row's arrow, after the IDE has painted the row's gutter.</summary>
    /// <param name="ARect">The gutter's bounds on the row.</param>
    /// <param name="AStage">The stage.</param>
    /// <param name="ABeforeEvent">True before the IDE paints it.</param>
    /// <param name="AContext">The editor and row.</param>
    procedure PaintGutter( const ARect: TRect; const AStage: TPaintGutterStage; const ABeforeEvent: Boolean;
      const AContext: INTACodeEditorPaintContext ); override;
    /// <summary>Passes the fault to the configuration, which switches the guide off.</summary>
    /// <param name="AError">What the event raised.</param>
    procedure Faulted( const AError: Exception ); override;
  end;

  /// <summary>Forgets an editor control when it is freed, so a timer never reaches a freed one.</summary>
  TBookmarkGuideEditorWatch = class( TComponent )
  private
    /// <summary>The editor watched; nil when none.</summary>
    FEditor: TWinControl;
    /// <summary>Called once the watched editor is freed.</summary>
    FOnGone: TProc;
  protected
    /// <summary>Forgets the editor being freed.</summary>
    /// <param name="AComponent">The component.</param>
    /// <param name="Operation">Inserted or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates a watch.</summary>
    /// <param name="AOnGone">Called when the editor watched is freed.</param>
    constructor Create( const AOnGone: TProc ); reintroduce;
    /// <summary>Stops watching.</summary>
    destructor Destroy; override;
    /// <summary>Watches an editor in place of the one before.</summary>
    /// <param name="AEditor">The editor; nil to watch none.</param>
    procedure Watch( const AEditor: TWinControl );
    /// <summary>The editor watched, or nil.</summary>
    property Editor: TWinControl read FEditor;
  end;

  /// <summary>The Bookmark Guide's settings and its working parts.</summary>
  TBookmarkGuideConfig = class( TPluginConfig )
  private
    /// <summary>Stored: the column is shown.</summary>
    FEnabled: Boolean;
    /// <summary>Stored: where it sits, by <see cref="BookmarkGuideCore.ColumnPlaceKey"/>.</summary>
    FColumnPlaceName: string;
    /// <summary>Stored: preview lines before each bookmark.</summary>
    FLinesBefore: Integer;
    /// <summary>Stored: preview lines after each bookmark.</summary>
    FLinesAfter: Integer;
    /// <summary>Stored: where a bookmark gone to is put, by <see cref="BookmarkGuideCore.GoToPlaceKey"/>.</summary>
    FGoToPlaceName: string;
    /// <summary>Stored: the hover delay, in milliseconds.</summary>
    FHoverDelay: Integer;
    /// <summary>The settings in force, from the stored values when last applied.</summary>
    FSettings: TBookmarkGuideSettings;
    /// <summary>The code-editor services the column was asked of; nil while the client is not added.</summary>
    FServices: INTACodeEditorServices;
    /// <summary>The client of the shared notifier; nil while not added.</summary>
    FClient: TBookmarkGuideClient;
    /// <summary>The gutter column, or -1.</summary>
    FColumn: Integer;
    /// <summary>The place the column was asked for at.</summary>
    FColumnPlace: TBookmarkGuideColumnPlace;
    /// <summary>An event raised: the guide is off until the settings are applied again.</summary>
    FFaulted: Boolean;
    /// <summary>The feature is being freed.</summary>
    FShutDown: Boolean;
    /// <summary>What the fault raised, for the note in Messages.</summary>
    FFaultProblem: string;
    /// <summary>Takes the column and the client out after a fault, outside the event it came from.</summary>
    FFaultTimer: TTimer;
    /// <summary>Waits the hover delay before a preview shows.</summary>
    FHoverTimer: TTimer;
    /// <summary>Hides the preview once the mouse leaves it and the arrow, or Delphi loses the focus.</summary>
    FHideTimer: TTimer;
    /// <summary>The preview; made the first time it shows.</summary>
    FPreview: TBookmarkPreviewWindow;
    /// <summary>The editor of the arrow the mouse rests on.</summary>
    FWatch: TBookmarkGuideEditorWatch;
    /// <summary>The arrow the mouse rests on.</summary>
    FHoverArrow: TBookmarkGuideArrow;
    /// <summary>That arrow's bookmarks, nearest first.</summary>
    FHoverBookmarks: TArray<Integer>;
    /// <summary>That arrow's part of the column, in screen pixels.</summary>
    FHoverZone: TRect;
    /// <summary>The editors an arrow was painted in since their rows were last repainted for one: they need another
    /// repaint when the last bookmark goes.  Addresses only, never used as controls.</summary>
    FArrowEditors: TList<Pointer>;
    /// <summary>Whether an editor has an arrow to show or to take away; without bookmarks nothing else is done for
    /// it.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <returns>True when its arrows' rows are to be repainted.</returns>
    function ArrowsDue( const AEditor: TWinControl ): Boolean;
    /// <summary>The settings from the stored values.</summary>
    /// <returns>The settings.</returns>
    function GetSettings: TBookmarkGuideSettings;
    /// <summary>Stores settings; nothing is applied until <see cref="ApplySettings"/>.</summary>
    /// <param name="AValue">The settings.</param>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A value is out of its range.</exception>
    procedure SetSettings( const AValue: TBookmarkGuideSettings );
    /// <summary>Adds the client and asks for the column, or takes them out, as the settings say.</summary>
    procedure ApplyColumn;
    /// <summary>Takes the column and the client out.</summary>
    procedure RemoveClient;
    /// <summary>Switches the guide off after an event raised, once; the clean-up waits for the fault timer.</summary>
    /// <param name="AError">The exception.</param>
    procedure Fault( const AError: Exception );
    /// <summary>Runs a timer's or the preview's work, switching the guide off should it raise.</summary>
    /// <param name="AProc">The work.</param>
    procedure Guarded( const AProc: TProc );
    /// <summary>The fault timer: takes the column and the client out once no event is going round.</summary>
    /// <param name="Sender">The timer.</param>
    procedure FaultTimerFired( Sender: TObject );
    /// <summary>The hover timer: shows the preview when the mouse still rests on the arrow.</summary>
    /// <param name="Sender">The timer.</param>
    procedure HoverTimerFired( Sender: TObject );
    /// <summary>The hide timer: hides the preview once the mouse is off both it and the arrow, or Delphi is not the
    /// active application.</summary>
    /// <param name="Sender">The timer.</param>
    procedure HideTimerFired( Sender: TObject );
    /// <summary>The editor's state.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <returns>Its state, or nil.</returns>
    function EditorState( const AEditor: TWinControl ): INTACodeEditorState;
    /// <summary>The first and last file lines on screen.</summary>
    /// <param name="AState">The editor's state.</param>
    /// <param name="AFirst">The first line.</param>
    /// <param name="ALast">The last line; a folded bottom row counts to its fold's end.</param>
    /// <returns>False when the rows have no lines.</returns>
    function VisibleRange( const AState: INTACodeEditorState; out AFirst, ALast: Integer ): Boolean;
    /// <summary>The arrow a row shows.</summary>
    /// <param name="AState">The editor's state.</param>
    /// <param name="AVisibleLine">The row.</param>
    /// <param name="ALines">The bookmarks' lines.</param>
    /// <param name="ABookmarks">The arrow's bookmarks, nearest first.</param>
    /// <returns>The arrow, or none.</returns>
    function ArrowOn( const AState: INTACodeEditorState; const AVisibleLine: Integer; const ALines: TBookmarkLines;
      out ABookmarks: TArray<Integer> ): TBookmarkGuideArrow;
    /// <summary>Draws an arrow in a row's part of the column, putting the canvas back as it was.</summary>
    /// <param name="ACanvas">The editor's canvas.</param>
    /// <param name="ARect">The row's part of the column.</param>
    /// <param name="AUp">Pointing up.</param>
    procedure DrawArrow( const ACanvas: TCanvas; const ARect: TRect; const AUp: Boolean );
    /// <summary>Whether a point in an editor is on the column, and where.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AX">The horizontal position.</param>
    /// <param name="AY">The vertical position.</param>
    /// <param name="AState">The editor's state, refreshed.</param>
    /// <param name="AVisibleLine">The row.</param>
    /// <param name="AColumnRect">The row's part of the column.</param>
    /// <returns>True when the point is on the column.</returns>
    function HitColumn( const AEditor: TWinControl; const AX, AY: Integer; out AState: INTACodeEditorState;
      out AVisibleLine: Integer; out AColumnRect: TRect ): Boolean;
    /// <summary>Starts the wait for an arrow's preview.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AArrow">The arrow.</param>
    /// <param name="ABookmarks">Its bookmarks.</param>
    /// <param name="AColumnRect">Its part of the column, in the editor's pixels.</param>
    procedure StartHover( const AEditor: TWinControl; const AArrow: TBookmarkGuideArrow;
      const ABookmarks: TArray<Integer>; const AColumnRect: TRect );
    /// <summary>Stops the wait, and forgets the arrow unless its preview shows.</summary>
    procedure CancelHover;
    /// <summary>Shows the preview of the arrow the mouse rests on.</summary>
    procedure ShowPreview;
    /// <summary>Hides the preview and forgets the arrow.</summary>
    procedure HidePreview;
    /// <summary>The watched editor was freed: the preview goes.</summary>
    procedure EditorGone;
    /// <summary>Goes to a bookmark of the watched editor and puts its line where the settings say.</summary>
    /// <param name="ABookmark">The bookmark.</param>
    procedure GoToBookmark( const ABookmark: Integer );
  protected
    /// <summary>Sets the defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>The options page.</summary>
    /// <returns>The Bookmark Guide page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Loads the settings and applies them ( a late loader: the editor is up ).  Should the IDE refuse the
    /// shared code-editor notifier or the column, a note in the Messages view says so and the feature stays, without
    /// the column.</summary>
    constructor Create;
    /// <summary>Hides the preview and takes the column and the client out.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing them; the rest is freed all the
    /// same.</exception>
    destructor Destroy; override;
    /// <summary>Applies the stored settings: the column goes where they say, or goes; after a fault the guide
    /// starts afresh.</summary>
    procedure ApplySettings;
    /// <summary>Handles a scroll or resize.</summary>
    /// <param name="AEditor">The editor control.</param>
    procedure Scrolled( const AEditor: TWinControl );
    /// <summary>Handles a mouse move.</summary>
    /// <param name="AEditor">The editor control.</param>
    /// <param name="AX">The horizontal position.</param>
    /// <param name="AY">The vertical position.</param>
    procedure MouseMoved( const AEditor: TWinControl; const AX, AY: Integer );
    /// <summary>Handles a key let go.</summary>
    /// <param name="AEditor">The editor control.</param>
    procedure KeyReleased( const AEditor: TWinControl );
    /// <summary>Draws a row's arrow, if it has one.</summary>
    /// <param name="ARect">Where the row is painted, which says which row it is.</param>
    /// <param name="AContext">The row being painted.</param>
    procedure PaintGutterLine( const ARect: TRect; const AContext: INTACodeEditorPaintContext );
    /// <summary>The settings, as the options page edits them.</summary>
    property Settings: TBookmarkGuideSettings read GetSettings write SetSettings;
  published
    /// <summary>The column is shown.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Where it sits: <c>BeforeBreakpoints</c>, <c>AfterBreakpoints</c> ( the default ),
    /// <c>BeforeLineNumbers</c> or <c>AfterLineNumbers</c>.</summary>
    property ColumnPlace: string read FColumnPlaceName write FColumnPlaceName;
    /// <summary>Preview lines before each bookmark, 0 to 20.</summary>
    property LinesBefore: Integer read FLinesBefore write FLinesBefore;
    /// <summary>Preview lines after each bookmark, 0 to 20.</summary>
    property LinesAfter: Integer read FLinesAfter write FLinesAfter;
    /// <summary>Where a bookmark gone to is put: <c>IntoView</c>, <c>Centre</c> ( the default ) or <c>Top</c>.
    /// </summary>
    property GoToPlace: string read FGoToPlaceName write FGoToPlaceName;
    /// <summary>The hover delay in milliseconds, 100 to 3000.</summary>
    property HoverDelay: Integer read FHoverDelay write FHoverDelay;
  end;

/// <summary>Starts or stops the feature ( a late loader ).</summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises taking the column out at shutdown.</exception>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>The feature while it is started; nil when it is not.</summary>
  BookmarkGuideConfig: TBookmarkGuideConfig;

implementation

uses
  Winapi.Windows, System.Math, Vcl.Forms, Main, ToolsAPIHelpers, IDEHooks, FrmeOptionPageBookmarkGuide;

const
  /// <summary>The column's width at 96 DPI.</summary>
  cColumnWidth      = 12;
  /// <summary>How often the hide timer looks at the mouse, in milliseconds.</summary>
  cHideCheckInterval = 150;
  /// <summary>How soon after a fault the fault timer first tries to take the column out, in milliseconds.</summary>
  cFaultCleanUpDelay = 50;
  /// <summary>The page's caption, and the start of each note in Messages.</summary>
  cCaption          = 'Bookmark Guide';

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    BookmarkGuideConfig := TBookmarkGuideConfig.Create
  else
    FreeAndNil( BookmarkGuideConfig );

end;

/// <summary>The line of each bookmark in a view.</summary>
/// <param name="AView">The view.</param>
/// <returns>The lines; 0 for a bookmark not set.</returns>
function ViewBookmarkLines( const AView: IOTAEditView ): TBookmarkLines;
begin

  for var iBookmark := 0 to cBookmarkCount - 1 do
    Result[ iBookmark ] := AView.BookmarkPos[ iBookmark ].Line;

end;

{ TBookmarkGuideClient }

constructor TBookmarkGuideClient.Create( const AOwner: TBookmarkGuideConfig );
begin

  inherited Create;
  FOwner            := AOwner;

end;

procedure TBookmarkGuideClient.Detach;
begin

  FOwner            := nil;

end;

procedure TBookmarkGuideClient.Scrolled( const AEditor: TWinControl );
begin

  if FOwner <> nil then
    FOwner.Scrolled( AEditor );

end;

procedure TBookmarkGuideClient.Resized( const AEditor: TWinControl );
begin

  if FOwner <> nil then
    FOwner.Scrolled( AEditor );

end;

procedure TBookmarkGuideClient.MouseMoved( const AEditor: TWinControl; const AX, AY: Integer );
begin

  if FOwner <> nil then
    FOwner.MouseMoved( AEditor, AX, AY );

end;

procedure TBookmarkGuideClient.KeyDown( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState );
begin

  if FOwner <> nil then
    FOwner.HidePreview;

end;

procedure TBookmarkGuideClient.KeyUp( const AEditor: TWinControl; const AKey: Word; const AShift: TShiftState );
begin

  if FOwner <> nil then
    FOwner.KeyReleased( AEditor );

end;

procedure TBookmarkGuideClient.PaintGutter( const ARect: TRect; const AStage: TPaintGutterStage;
  const ABeforeEvent: Boolean; const AContext: INTACodeEditorPaintContext );
begin

  if ( FOwner <> nil ) and not ABeforeEvent and ( AStage = pgsEndPaint ) then
    FOwner.PaintGutterLine( ARect, AContext );

end;

procedure TBookmarkGuideClient.Faulted( const AError: Exception );
begin

  var oOwner        := FOwner;
  FOwner            := nil;
  if oOwner <> nil then
    oOwner.Fault( AError );

end;

{ TBookmarkGuideEditorWatch }

constructor TBookmarkGuideEditorWatch.Create( const AOnGone: TProc );
begin

  inherited Create( nil );
  FOnGone           := AOnGone;

end;

destructor TBookmarkGuideEditorWatch.Destroy;
begin

  Watch( nil );
  inherited Destroy;

end;

procedure TBookmarkGuideEditorWatch.Watch( const AEditor: TWinControl );
begin

  if AEditor = FEditor then
    Exit;
  if FEditor <> nil then
    FEditor.RemoveFreeNotification( Self );
  FEditor           := AEditor;
  if FEditor <> nil then
    FEditor.FreeNotification( Self );

end;

procedure TBookmarkGuideEditorWatch.Notification( AComponent: TComponent; Operation: TOperation );
begin

  inherited Notification( AComponent, Operation );
  if ( Operation = opRemove ) and ( AComponent = FEditor ) then
  begin
    FEditor         := nil;
    FOnGone( );
  end;

end;

{ TBookmarkGuideConfig }

constructor TBookmarkGuideConfig.Create;
begin

  FColumn           := -1;
  FArrowEditors     := TList<Pointer>.Create;
  FWatch            := TBookmarkGuideEditorWatch.Create( EditorGone );
  FFaultTimer       := TTimer.Create( nil );
  FFaultTimer.Enabled := False;
  FFaultTimer.Interval := cFaultCleanUpDelay;
  FFaultTimer.OnTimer := FaultTimerFired;
  FHoverTimer       := TTimer.Create( nil );
  FHoverTimer.Enabled := False;
  FHoverTimer.OnTimer := HoverTimerFired;
  FHideTimer        := TTimer.Create( nil );
  FHideTimer.Enabled := False;
  FHideTimer.Interval := cHideCheckInterval;
  FHideTimer.OnTimer := HideTimerFired;
  inherited Create( AppDataDirectory + '\BookmarkGuide.xml', 'BookmarkGuide' );
  ApplySettings;

end;

destructor TBookmarkGuideConfig.Destroy;
begin

  FShutDown         := True;
  try
    FreeAndNil( FFaultTimer );
    FreeAndNil( FHoverTimer );
    FreeAndNil( FHideTimer );
    FreeAndNil( FPreview );
    FreeAndNil( FWatch );
  finally
    try
      RemoveClient;
    finally
      FArrowEditors.Free;
      inherited Destroy;
    end;
  end;

end;

procedure TBookmarkGuideConfig.Init;
begin

  inherited Init;
  Settings          := TBookmarkGuideSettings.Defaults;

end;

function TBookmarkGuideConfig.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( cCaption, TFrameOptionPageBookmarkGuide, Self );

end;

function TBookmarkGuideConfig.GetSettings: TBookmarkGuideSettings;
begin

  Result            := TBookmarkGuideSettings.FromStored( FEnabled, FColumnPlaceName, FLinesBefore, FLinesAfter,
    FGoToPlaceName, FHoverDelay );

end;

procedure TBookmarkGuideConfig.SetSettings( const AValue: TBookmarkGuideSettings );
begin

  AValue.CheckRanges;
  FEnabled          := AValue.Enabled;
  FColumnPlaceName  := ColumnPlaceKey( AValue.ColumnPlace );
  FLinesBefore      := AValue.LinesBefore;
  FLinesAfter       := AValue.LinesAfter;
  FGoToPlaceName    := GoToPlaceKey( AValue.GoToPlace );
  FHoverDelay       := AValue.HoverDelay;

end;

procedure TBookmarkGuideConfig.ApplySettings;
begin

  if FShutDown then
    Exit;
  FSettings         := Settings;
  // A guide switched off by a fault starts afresh: its column and client are taken out first, if the fault timer has
  // not done it yet
  if FFaulted then
  begin
    FFaultTimer.Enabled := False;
    RemoveClient;
    FFaulted        := False;
  end;
  ApplyColumn;

end;

procedure TBookmarkGuideConfig.ApplyColumn;
const
  cPositions        : array[ TBookmarkGuideColumnPlace ] of TGutterColumnPosition = ( gclBeforeBreakPoint,
    gclAfterBreakPoint, gclBeforeLineNumbers, gclAfterLineNumbers );
begin

  HidePreview;
  if not FSettings.Enabled then
  begin
    RemoveClient;
    InvalidateCodeEditors;
    Exit;
  end;
  if FClient = nil then
  begin
    if not Supports( BorlandIDEServices, INTACodeEditorServices, FServices ) then
    begin
      NoteInMessages( cCaption + ': the IDE offers no code-editor services, so the guide is not shown.' );
      Exit;
    end;
    FClient         := TBookmarkGuideClient.Create( Self );
    try
      AddCodeEditorClient( FClient );
    except
      // The IDE refusing the notifier is the IDE's: the feature and its page stay, without the column
      on E: ENotSupportedException do
      begin
        FreeAndNil( FClient );
        FServices   := nil;
        NoteInMessages( cCaption + ': ' + E.Message + ', so the guide is not shown.' );
        Exit;
      end
      else
      begin
        FreeAndNil( FClient );
        FServices   := nil;
        raise;
      end;
    end;
  end;
  if ( FColumn >= 0 ) and ( FColumnPlace <> FSettings.ColumnPlace ) then
  begin
    var iColumn     := FColumn;
    FColumn         := -1;
    RemoveCodeEditorGutterColumn( FClient, iColumn );
  end;
  if FColumn < 0 then
  begin
    FColumn         := RequestCodeEditorGutterColumn( FClient, cColumnWidth, cPositions[ FSettings.ColumnPlace ] );
    FColumnPlace    := FSettings.ColumnPlace;
    if FColumn < 0 then
      NoteInMessages( cCaption + ': the IDE refused its gutter column, so the guide is not shown.  Applying its ' +
        'options again asks again.' );
  end;
  InvalidateCodeEditors;

end;

procedure TBookmarkGuideConfig.RemoveClient;
begin

  FColumn           := -1;
  if FClient = nil then
    Exit;
  FClient.Detach;
  try
    // Its column goes with it
    RemoveCodeEditorClient( FClient );
  finally
    // A removal refused before it began leaves the client with the shared notifier: it is kept ( detached, it does
    // nothing ) rather than freed under it
    if not CodeEditorClientAdded( FClient ) then
    begin
      FreeAndNil( FClient );
      FServices     := nil;
    end;
  end;

end;

procedure TBookmarkGuideConfig.Fault( const AError: Exception );
begin

  if FFaulted or FShutDown then
    Exit;
  FFaulted          := True;
  if FClient <> nil then
    FClient.Detach;
  if FHoverTimer <> nil then
    FHoverTimer.Enabled := False;
  if FHideTimer <> nil then
    FHideTimer.Enabled := False;
  // The rest waits for the timer: this may be inside the IDE's gutter paint, where removing the column would change
  // the list being painted, and where a note in Messages would paint another window
  FFaultProblem     := Format( '%s: %s', [ AError.ClassName, AError.Message ] );
  FFaultTimer.Enabled := True;

end;

procedure TBookmarkGuideConfig.FaultTimerFired( Sender: TObject );
begin

  // A paint that pumps messages can run a timer inside an event of ours: the column waits for it to end.  A timer
  // inside the IDE's paint outside our events is not caught here ( nor was it by Plus Pack's queued call )
  if CodeEditorEventsDispatching then
    Exit;
  FFaultTimer.Enabled := False;
  if FShutDown then
    Exit;
  var sProblem      := FFaultProblem;
  try
    HidePreview;
    RemoveClient;
    NoteInMessages( cCaption + ': switched off after an error ( ' + sProblem + ' ).  Applying its options again ' +
      'switches it on; please report the error.' );
  except
    on E: Exception do
      NoteInMessages( cCaption + ': switched off after an error ( ' + sProblem + ' ); taking its column out failed ' +
        'too ( ' + E.ClassName + ': ' + E.Message + ' ), so the column may stay until Delphi restarts.' );
  end;

end;

procedure TBookmarkGuideConfig.Guarded( const AProc: TProc );
begin

  if FFaulted or FShutDown then
    Exit;
  try
    AProc( );
  except
    on E: Exception do
      Fault( E );
  end;

end;

function TBookmarkGuideConfig.EditorState( const AEditor: TWinControl ): INTACodeEditorState;
begin

  if ( AEditor <> nil ) and ( FServices <> nil ) then
    Result          := FServices.EditorState[ AEditor ]
  else
    Result          := nil;

end;

function TBookmarkGuideConfig.VisibleRange( const AState: INTACodeEditorState; out AFirst, ALast: Integer ): Boolean;
begin

  AFirst            := 0;
  ALast             := 0;
  var intfTop       := AState.LineState[ AState.TopLine ];
  if intfTop = nil then
    Exit( False );
  AFirst            := intfTop.LogicalLineNum;
  // Rows past the end of a short file have no line: the last row that has one ends the range
  var iRow          := AState.BottomLine;
  var intfBottom    := AState.LineState[ iRow ];
  while ( intfBottom = nil ) and ( iRow > AState.TopLine ) do
  begin
    Dec( iRow );
    intfBottom      := AState.LineState[ iRow ];
  end;
  if intfBottom = nil then
    Exit( False );
  if intfBottom.IsElidedLine then
    ALast           := intfBottom.ElidedLineEnd
  else
    ALast           := intfBottom.LogicalLineNum;
  Result            := ( AFirst > 0 ) and ( ALast >= AFirst );

end;

function TBookmarkGuideConfig.ArrowOn( const AState: INTACodeEditorState; const AVisibleLine: Integer;
  const ALines: TBookmarkLines; out ABookmarks: TArray<Integer> ): TBookmarkGuideArrow;
begin

  ABookmarks        := nil;
  var iFirst, iLast : Integer;
  if not VisibleRange( AState, iFirst, iLast ) then
    Exit( bgaNone );
  if AVisibleLine = AState.TopLine then
  begin
    ABookmarks      := BookmarksAbove( ALines, iFirst );
    if ABookmarks <> nil then
      Exit( bgaAbove );
  end;
  if AVisibleLine = AState.BottomLine then
  begin
    ABookmarks      := BookmarksBelow( ALines, iLast );
    if ABookmarks <> nil then
      Exit( bgaBelow );
  end;
  Result            := bgaNone;

end;

procedure TBookmarkGuideConfig.DrawArrow( const ACanvas: TCanvas; const ARect: TRect; const AUp: Boolean );
begin

  var iSize         := Min( ARect.Width, ARect.Height ) - 4;
  if iSize < 4 then
    Exit;
  var iHalf         := iSize div 2;
  var rCentre       := ARect.CenterPoint;
  // The editor paints the rest of the gutter with this canvas: its brush and pen are put back
  var eBrushColor   := ACanvas.Brush.Color;
  var eBrushStyle   := ACanvas.Brush.Style;
  var ePenColor     := ACanvas.Pen.Color;
  try
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Brush.Color := IDEThemeColor( clHighlight );
    ACanvas.Pen.Color := ACanvas.Brush.Color;
    if AUp then
      ACanvas.Polygon( [ Point( rCentre.X - iHalf, rCentre.Y + iHalf div 2 ), Point( rCentre.X + iHalf,
        rCentre.Y + iHalf div 2 ), Point( rCentre.X, rCentre.Y - iHalf div 2 - 1 ) ] )
    else
      ACanvas.Polygon( [ Point( rCentre.X - iHalf, rCentre.Y - iHalf div 2 ), Point( rCentre.X + iHalf,
        rCentre.Y - iHalf div 2 ), Point( rCentre.X, rCentre.Y + iHalf div 2 + 1 ) ] );
  finally
    ACanvas.Brush.Color := eBrushColor;
    ACanvas.Brush.Style := eBrushStyle;
    ACanvas.Pen.Color := ePenColor;
  end;

end;

procedure TBookmarkGuideConfig.PaintGutterLine( const ARect: TRect; const AContext: INTACodeEditorPaintContext );

  // The context's own EditorLineNum is no use here: below folded code the IDE gives the file's line, not the row
  function IsPaintedRow( const AState: INTACodeEditorState; const ARow: Integer ): Boolean;
  begin

    var intfRow     := AState.LineState[ ARow ];
    Result          := ( intfRow <> nil ) and ( intfRow.WholeRect.Top = ARect.Top );

  end;

begin

  if ( FColumn < 0 ) or FFaulted then
    Exit;
  var intfState     := AContext.EditorState;
  if intfState = nil then
    Exit;
  var iVisibleLine  := intfState.TopLine;
  if not IsPaintedRow( intfState, iVisibleLine ) then
  begin
    iVisibleLine    := intfState.BottomLine;
    if not IsPaintedRow( intfState, iVisibleLine ) then
      Exit;
  end;
  var intfView      := AContext.EditView;
  if intfView = nil then
    Exit;
  var naBookmarks   : TArray<Integer>;
  var eArrow        := ArrowOn( intfState, iVisibleLine, ViewBookmarkLines( intfView ), naBookmarks );
  if eArrow = bgaNone then
    Exit;
  var rRect         := intfState.GetGutterColumnRect( AContext.EditControl, iVisibleLine, FColumn );
  if rRect.IsEmpty then
    Exit;
  if not FArrowEditors.Contains( AContext.EditControl ) then
    FArrowEditors.Add( AContext.EditControl );
  DrawArrow( AContext.Canvas, rRect, eArrow = bgaAbove );

end;

function TBookmarkGuideConfig.HitColumn( const AEditor: TWinControl; const AX, AY: Integer;
  out AState: INTACodeEditorState; out AVisibleLine: Integer; out AColumnRect: TRect ): Boolean;
begin

  AVisibleLine      := 0;
  AColumnRect       := TRect.Empty;
  AState            := nil;
  if ( FColumn < 0 ) or ( AY < 0 ) or ( AY > High( SmallInt ) ) then
    Exit( False );
  AState            := EditorState( AEditor );
  // Most moves are over the text: they end here, before anything is worked out.  Not GutterWidth: that is the width set in
  // the editor's options, and the columns added to it ( this one, the line numbers ) reach further right.
  if ( AState = nil ) or ( AX < 0 ) or ( AX >= AState.CodeLeftEdge ) then
    Exit( False );
  if ( AState.View = nil ) or not AnyBookmarkSet( ViewBookmarkLines( AState.View ) ) then
    Exit( False );
  // The state can lag a jump made without the mouse ( Go to Line ), so a hover would read the old top and bottom rows
  AState.Refresh;
  AVisibleLine      := AState.LineFromY( SmallInt( AY ), True );
  if ( AVisibleLine < AState.TopLine ) or ( AVisibleLine > AState.BottomLine ) then
    Exit( False );
  AColumnRect       := AState.GetGutterColumnRect( AEditor, AVisibleLine, FColumn );
  Result            := ( AX >= AColumnRect.Left ) and ( AX < AColumnRect.Right );

end;

function TBookmarkGuideConfig.ArrowsDue( const AEditor: TWinControl ): Boolean;
begin

  if ( FColumn < 0 ) or ( FServices = nil ) or ( AEditor = nil ) then
    Exit( False );
  // The paint that follows adds the editor again when it still shows an arrow
  Result            := FArrowEditors.Remove( AEditor ) >= 0;
  if Result then
    Exit;
  var intfView      := FServices.GetViewForEditor( AEditor );
  Result            := ( intfView <> nil ) and AnyBookmarkSet( ViewBookmarkLines( intfView ) );

end;

procedure TBookmarkGuideConfig.Scrolled( const AEditor: TWinControl );
begin

  HidePreview;
  // An arrow scrolled with the text into the middle; the new top and bottom rows need theirs
  if ArrowsDue( AEditor ) then
    FServices.InvalidateEditor( AEditor );

end;

procedure TBookmarkGuideConfig.MouseMoved( const AEditor: TWinControl; const AX, AY: Integer );
begin

  var intfState     : INTACodeEditorState;
  var iVisibleLine  : Integer;
  var rRect         : TRect;
  if not HitColumn( AEditor, AX, AY, intfState, iVisibleLine, rRect ) or ( intfState.View = nil ) then
  begin
    CancelHover;
    Exit;
  end;
  var naBookmarks   : TArray<Integer>;
  var eArrow        := ArrowOn( intfState, iVisibleLine, ViewBookmarkLines( intfState.View ), naBookmarks );
  if eArrow = bgaNone then
    CancelHover
  else if ( eArrow <> FHoverArrow ) or ( FWatch.Editor <> AEditor ) then
    StartHover( AEditor, eArrow, naBookmarks, rRect );

end;

procedure TBookmarkGuideConfig.KeyReleased( const AEditor: TWinControl );
begin

  if not ArrowsDue( AEditor ) then
    Exit;
  var intfState     := EditorState( AEditor );
  if intfState = nil then
    Exit;
  // A key may have moved the view ( as Go to Line does ) without the state following yet
  intfState.Refresh;
  var iFirst, iLast : Integer;
  if not VisibleRange( intfState, iFirst, iLast ) then
    Exit;
  // The arrows' rows: the top one, and the bottom one ( its first line when it is folded )
  FServices.InvalidateEditorLogicalLine( AEditor, iFirst );
  var intfBottom    := intfState.LineState[ intfState.BottomLine ];
  if intfBottom <> nil then
    FServices.InvalidateEditorLogicalLine( AEditor, intfBottom.LogicalLineNum );

end;

procedure TBookmarkGuideConfig.StartHover( const AEditor: TWinControl; const AArrow: TBookmarkGuideArrow;
  const ABookmarks: TArray<Integer>; const AColumnRect: TRect );
begin

  HidePreview;
  FWatch.Watch( AEditor );
  FHoverArrow       := AArrow;
  FHoverBookmarks   := ABookmarks;
  FHoverZone        := TRect.Create( AEditor.ClientToScreen( AColumnRect.TopLeft ),
    AEditor.ClientToScreen( AColumnRect.BottomRight ) );
  FHoverTimer.Interval := FSettings.HoverDelay;
  FHoverTimer.Enabled := True;

end;

procedure TBookmarkGuideConfig.CancelHover;
begin

  FHoverTimer.Enabled := False;
  if ( FPreview = nil ) or not FPreview.Showing then
  begin
    FHoverArrow     := bgaNone;
    FWatch.Watch( nil );
  end;

end;

procedure TBookmarkGuideConfig.HoverTimerFired( Sender: TObject );
begin

  FHoverTimer.Enabled := False;
  Guarded(
    procedure
    begin
      var rCursor   : TPoint;
      // Where Windows cannot say where the mouse is ( a locked desktop ), no preview shows
      if ( FWatch.Editor <> nil ) and Application.Active and Winapi.Windows.GetCursorPos( rCursor ) and
        FHoverZone.Contains( rCursor ) then
        ShowPreview
      else
        CancelHover;
    end );

end;

procedure TBookmarkGuideConfig.HideTimerFired( Sender: TObject );
begin

  Guarded(
    procedure
    begin
      var rCursor   : TPoint;
      // Where the mouse cannot be read ( a locked desktop ), or Delphi has lost the focus, the preview goes
      if Application.Active and Winapi.Windows.GetCursorPos( rCursor ) then
      begin
        // The preview overlaps the arrow's column by a pixel, so the mouse never crosses a gap between them
        var rZone   := FHoverZone;
        rZone.Inflate( 2, 2 );
        if rZone.Contains( rCursor ) or ( ( FPreview <> nil ) and FPreview.BoundsRect.Contains( rCursor ) ) then
          Exit;
      end;
      HidePreview;
    end );

end;

procedure TBookmarkGuideConfig.ShowPreview;
begin

  // Each way out without a preview forgets the arrow, so resting on it again starts a new wait
  if ( FWatch.Editor = nil ) or ( FHoverBookmarks = nil ) or ( FServices = nil ) then
  begin
    CancelHover;
    Exit;
  end;
  var intfView      := FServices.GetViewForEditor( FWatch.Editor );
  if ( intfView = nil ) or ( intfView.Buffer = nil ) then
  begin
    CancelHover;
    Exit;
  end;
  var naLines       := ViewBookmarkLines( intfView );
  var saText        := SplitEditorLines( UTF8ToString( GetEditorSource( intfView.Buffer ) ) );
  var raPreviews    : TArray<TBookmarkPreview>;
  for var iBookmark in FHoverBookmarks do
    if ( naLines[ iBookmark ] >= 1 ) and ( naLines[ iBookmark ] <= Length( saText ) ) then
      raPreviews    := raPreviews + [ BuildBookmarkPreview( saText, iBookmark, naLines[ iBookmark ],
        FSettings.LinesBefore, FSettings.LinesAfter ) ];
  if raPreviews = nil then
  begin
    CancelHover;
    Exit;
  end;
  var rColors       : TBookmarkPreviewColors;
  rColors.Back      := IDEThemeColor( clWindow );
  rColors.Text      := IDEThemeColor( clWindowText );
  rColors.HeadingBack := IDEThemeColor( clBtnFace );
  rColors.HeadingText := IDEThemeColor( clBtnText );
  rColors.MarkBack  := IDEThemeColor( clHighlight );
  rColors.MarkText  := IDEThemeColor( clHighlightText );
  rColors.Border    := IDEThemeColor( clBtnShadow );
  var oFont         := TFont.Create;
  try
    oFont.Name      := 'Consolas';
    var oEditorFont := oFont;
    FServices.Options.GetEditorFont( oEditorFont );
    if FPreview = nil then
    begin
      FPreview      := TBookmarkPreviewWindow.Create( nil );
      FPreview.OnChosen :=
        procedure( const ABookmark: Integer )
        begin
          Guarded(
            procedure
            begin
              GoToBookmark( ABookmark );
            end );
        end;
    end;
    FPreview.ShowPreviews( raPreviews, oEditorFont, rColors, Point( FHoverZone.Right - 1, FHoverZone.Top ) );
  finally
    oFont.Free;
  end;
  FHideTimer.Enabled := True;

end;

procedure TBookmarkGuideConfig.HidePreview;
begin

  if FHoverTimer <> nil then
    FHoverTimer.Enabled := False;
  if FHideTimer <> nil then
    FHideTimer.Enabled := False;
  if FPreview <> nil then
    FPreview.HidePreviews;
  FHoverArrow       := bgaNone;
  if FWatch <> nil then
    FWatch.Watch( nil );

end;

procedure TBookmarkGuideConfig.EditorGone;
begin

  // The watch has already forgotten the editor
  if FHoverTimer <> nil then
    FHoverTimer.Enabled := False;
  if FHideTimer <> nil then
    FHideTimer.Enabled := False;
  if FPreview <> nil then
    FPreview.HidePreviews;
  FHoverArrow       := bgaNone;

end;

/// <summary>Tells which lines of an editor are hidden in a fold.  <c>ToolsAPI</c> knows that only of the lines on
/// screen, so the editor itself is asked.</summary>
/// <param name="AEditor">The editor control.</param>
/// <returns>True for a hidden line; nil when this IDE does not export the editor's method, and folds are then not
/// allowed for.</returns>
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

procedure TBookmarkGuideConfig.GoToBookmark( const ABookmark: Integer );
begin

  // Read before HidePreview, which forgets the editor
  var oEditor       := FWatch.Editor;
  HidePreview;
  if ( oEditor = nil ) or ( FServices = nil ) then
    Exit;
  var intfState     := EditorState( oEditor );
  var intfView      := FServices.GetViewForEditor( oEditor );
  if ( intfState = nil ) or ( intfView = nil ) then
    Exit;
  var iLine         := intfView.BookmarkPos[ ABookmark ].Line;
  if iLine <= 0 then
    Exit;
  var iTopBefore    := intfView.TopRow;
  // Rows on screen; the top is a file line, and folds put more file lines than that on them
  var iRows         := intfState.BottomLine - intfState.TopLine + 1;
  intfView.BookmarkGoto( ABookmark );
  // Folds asked for only now: going to a bookmark inside one opens it
  intfView.SetTopLeft( TopLineForGoTo( FSettings.GoToPlace, iLine, iTopBefore, iRows, HiddenLinesOf( oEditor ) ),
    intfView.LeftColumn );
  intfView.Paint;
  if oEditor.CanFocus then
    oEditor.SetFocus;

end;

end.
