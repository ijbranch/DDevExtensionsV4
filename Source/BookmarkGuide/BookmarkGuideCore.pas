{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Bookmark Guide, by Jeremy North ( JED          *}
{* Software ).  Written anew for Plus Pack ( PP.BookmarkGuide, 1.11.8 ), our  *}
{* own project, and moved here in 4.13.5; no code of XE Plus Pack's is used.  *}
{*                                                                            *}
{******************************************************************************}

unit BookmarkGuideCore;

/// <summary>The Bookmark Guide's rules, free of the IDE so they are tested outside it: its settings, which bookmarks
/// lie above or below the lines on screen, where a bookmark goes to, and the code a preview shows.  XE Plus Pack's
/// guide strip, rebuilt on Delphi 13's own editor: the IDE draws each bookmark's glyph and marks
/// it on the scroll bar itself, and Parnassus Bookmarks drops and clears bookmarks by a gutter click, so the guide
/// adds only what they lack.  Moved here from Plus Pack 1.11.8's
/// <c>PP.BookmarkGuide</c>, our own unit, written anew there; its options store is replaced by <see cref="TBookmarkGuideSettings.FromStored"/>, as the
/// settings live in DDevExtensions' own settings file.</summary>

interface

uses
  System.SysUtils;

const
  /// <summary>The bookmarks the editor has: 0 to 9.</summary>
  cBookmarkCount = 10;
  /// <summary>The most lines a preview shows before or after a bookmark.</summary>
  cMaxPreviewLines = 20;
  /// <summary>The shortest hover delay, in milliseconds.</summary>
  cMinHoverDelay = 100;
  /// <summary>The longest hover delay, in milliseconds.</summary>
  cMaxHoverDelay = 3000;

type
  /// <summary>Where the guide's column sits in the editor's gutter ( Delphi 13's four places for a column of one's
  /// own ).</summary>
  TBookmarkGuideColumnPlace = (
    /// <summary>Before the breakpoint marks, at the gutter's left edge.</summary>
    bcpBeforeBreakpoints,
    /// <summary>After the breakpoint marks.</summary>
    bcpAfterBreakpoints,
    /// <summary>Before the line numbers.</summary>
    bcpBeforeLineNumbers,
    /// <summary>After the line numbers, next to the code.</summary>
    bcpAfterLineNumbers );

  /// <summary>Where the line of a bookmark the guide goes to is put.</summary>
  TBookmarkGoToPlace = (
    /// <summary>Scrolled only as far as needed to show it.</summary>
    bgpIntoView,
    /// <summary>In the middle of the window.</summary>
    bgpCentre,
    /// <summary>At the top of the window.</summary>
    bgpTop );

  /// <summary>The line of each bookmark, 0 to 9; 0 where a bookmark is not set.  Lines count from 1.</summary>
  TBookmarkLines = array[ 0..cBookmarkCount - 1 ] of Integer;

  /// <summary>The Bookmark Guide's settings.</summary>
  TBookmarkGuideSettings = record
    /// <summary>The guide's column is shown.</summary>
    Enabled: Boolean;
    /// <summary>Where the column sits; a change makes the column again.</summary>
    ColumnPlace: TBookmarkGuideColumnPlace;
    /// <summary>Lines of code a preview shows before each bookmark, 0 to <see cref="cMaxPreviewLines"/>.</summary>
    LinesBefore: Integer;
    /// <summary>Lines of code a preview shows after each bookmark, 0 to <see cref="cMaxPreviewLines"/>.</summary>
    LinesAfter: Integer;
    /// <summary>Where a bookmark chosen in a preview is put on screen.</summary>
    GoToPlace: TBookmarkGoToPlace;
    /// <summary>How long the mouse rests on an arrow before its preview shows, in milliseconds, from
    /// <see cref="cMinHoverDelay"/> to <see cref="cMaxHoverDelay"/>.</summary>
    HoverDelay: Integer;
    /// <summary>The defaults: on, after the breakpoint marks, three lines either side, centred, 400 ms.</summary>
    /// <returns>The default settings.</returns>
    class function Defaults: TBookmarkGuideSettings; static;
    /// <summary>The settings from their stored values.  A place name not known, or a count or delay out of its
    /// range, takes its default, each on its own.</summary>
    /// <param name="AEnabled">The stored on or off.</param>
    /// <param name="AColumnPlaceKey">The stored column place, as <see cref="ColumnPlaceKey"/> writes it ( case
    /// ignored ).</param>
    /// <param name="ALinesBefore">The stored lines before.</param>
    /// <param name="ALinesAfter">The stored lines after.</param>
    /// <param name="AGoToPlaceKey">The stored go-to place, as <see cref="GoToPlaceKey"/> writes it ( case ignored ).
    /// </param>
    /// <param name="AHoverDelay">The stored hover delay.</param>
    /// <returns>The settings.</returns>
    class function FromStored( const AEnabled: Boolean; const AColumnPlaceKey: string; const ALinesBefore,
      ALinesAfter: Integer; const AGoToPlaceKey: string; const AHoverDelay: Integer ): TBookmarkGuideSettings; static;
    /// <summary>Refuses a value <see cref="FromStored"/> would replace, so what is stored always reads back.</summary>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A line count or the hover delay is out of its
    /// range ( a programming error: the options page offers only values in range ).</exception>
    procedure CheckRanges;
  end;

  /// <summary>What a preview shows for one bookmark: its number and line, the routine it is in, and lines of code
  /// around it.</summary>
  TBookmarkPreview = record
    /// <summary>The bookmark, 0 to 9.</summary>
    Bookmark: Integer;
    /// <summary>Its line, counted from 1.</summary>
    Line: Integer;
    /// <summary>The routine heading above it ( <c>procedure TForm1.Button1Click</c> ), or empty when there is none,
    /// as in the interface section or a file that is not Pascal.</summary>
    Routine: string;
    /// <summary>The line of the first entry of <see cref="Lines"/>.</summary>
    FirstLine: Integer;
    /// <summary>The code shown, the bookmarked line among it; tabs become spaces.</summary>
    Lines: TArray<string>;
  end;

/// <summary>The stored name of a column place.</summary>
/// <param name="APlace">The place.</param>
/// <returns>Such as <c>AfterBreakpoints</c>.</returns>
function ColumnPlaceKey( const APlace: TBookmarkGuideColumnPlace ): string;

/// <summary>The stored name of a go-to place.</summary>
/// <param name="APlace">The place.</param>
/// <returns>Such as <c>Centre</c>.</returns>
function GoToPlaceKey( const APlace: TBookmarkGoToPlace ): string;

/// <summary>Whether any bookmark is set: without one there is no arrow to work out.</summary>
/// <param name="ALines">The bookmarks' lines.</param>
/// <returns>True when at least one has a line.</returns>
function AnyBookmarkSet( const ALines: TBookmarkLines ): Boolean;

/// <summary>The bookmarks above a line, nearest first.</summary>
/// <param name="ALines">The bookmarks' lines.</param>
/// <param name="AFirstLine">The first line on screen.</param>
/// <returns>The bookmarks on lines before it.</returns>
function BookmarksAbove( const ALines: TBookmarkLines; const AFirstLine: Integer ): TArray<Integer>;

/// <summary>The bookmarks below a line, nearest first.</summary>
/// <param name="ALines">The bookmarks' lines.</param>
/// <param name="ALastLine">The last line on screen.</param>
/// <returns>The bookmarks on lines after it.</returns>
function BookmarksBelow( const ALines: TBookmarkLines; const ALastLine: Integer ): TArray<Integer>;

/// <summary>The line to show at the top of the window so a line is placed as chosen.</summary>
/// <param name="APlace">Where the line goes.</param>
/// <param name="ALine">The line, counted from 1.</param>
/// <param name="ATopLine">The line at the top now.</param>
/// <param name="ARows">How many rows the window shows; below 1 counts as 1.</param>
/// <param name="AIsHidden">Whether a line is hidden in a fold, so takes no row; nil when no line is.</param>
/// <returns>The new top line, at least 1.  Into view keeps the top when the line is already shown.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A place this version does not know ( a programming
/// error ).</exception>
function TopLineForGoTo( const APlace: TBookmarkGoToPlace; const ALine, ATopLine, ARows: Integer;
  const AIsHidden: TFunc<Integer, Boolean> = nil ): Integer;

/// <summary>The routine heading the code at a line belongs to: the nearest heading above it that starts in the first
/// column ( a <c>procedure</c>, <c>function</c>, <c>constructor</c>, <c>destructor</c> or <c>operator</c>,
/// <c>class</c> ones included ), cut at its parameter list ( a generic's constraints are kept ).  Indented headings
/// ( a class's method declarations, a nested routine ) are passed over, so a nested routine's line names the routine
/// around it.  Nothing when an <c>implementation</c>, <c>interface</c>, <c>type</c>, <c>initialization</c> or
/// <c>finalization</c> line, a first-column <c>end;</c> or <c>end.</c> above the line ( the end of the previous
/// routine ), or the file's start, comes first.  A plain reading, not a parse: a first-column heading inside a
/// multi-line comment or string is taken as one.  The main thread only: the patterns are shared.</summary>
/// <param name="ALines">The file's lines.</param>
/// <param name="AIndex">The line's index in them, from 0.  One past the end is read as the last line; one before the
/// start, or an empty file, gives nothing.</param>
/// <returns>Such as <c>procedure TForm1.Button1Click</c>, or empty.</returns>
function EnclosingRoutine( const ALines: TArray<string>; const AIndex: Integer ): string;

/// <summary>The preview of a bookmark.</summary>
/// <param name="ALines">The file's lines.</param>
/// <param name="ABookmark">The bookmark, 0 to 9.</param>
/// <param name="ALine">Its line, counted from 1.</param>
/// <param name="ABefore">Lines to show before it; below 0 counts as 0, above <see cref="cMaxPreviewLines"/> as that.
/// </param>
/// <param name="AAfter">Lines to show after it, held to the same range.</param>
/// <returns>The preview; lines past either end of the file are left out.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The line is not in the file.</exception>
function BuildBookmarkPreview( const ALines: TArray<string>; const ABookmark, ALine, ABefore,
  AAfter: Integer ): TBookmarkPreview;

/// <summary>The previews with only as many lines around each bookmark as let all of them fit a height: every bookmark
/// is shown before any has much code around it.  The most lines either side that fit are kept, the same for each.
/// </summary>
/// <param name="APreviews">The previews.</param>
/// <param name="AHeight">The height they may take together.</param>
/// <param name="AHeadingHeight">The height of a preview's heading.</param>
/// <param name="ALineHeight">The height of a line of code.</param>
/// <param name="AGap">The space below each preview.</param>
/// <returns>The previews in the same order; when even their bookmarked lines alone are too tall, those.</returns>
function FitPreviews( const APreviews: TArray<TBookmarkPreview>; const AHeight, AHeadingHeight, ALineHeight,
  AGap: Integer ): TArray<TBookmarkPreview>;

/// <summary>The lines of a file's text: CR LF, LF or a lone CR each end a line.</summary>
/// <param name="AText">The text.</param>
/// <returns>Its lines; an empty text gives one empty line, as the editor shows it.</returns>
function SplitEditorLines( const AText: string ): TArray<string>;

implementation

uses
  System.Math, System.Generics.Collections, System.Generics.Defaults, System.RegularExpressions;

const
  /// <summary>The stored names of the column places, in order.</summary>
  cColumnPlaceKeys  : array[ TBookmarkGuideColumnPlace ] of string = ( 'BeforeBreakpoints', 'AfterBreakpoints',
    'BeforeLineNumbers', 'AfterLineNumbers' );
  /// <summary>The words the patterns below can start with, each in a line's first column.</summary>
  cPatternWords     : array[ 0..11 ] of string = ( 'class', 'procedure', 'function', 'constructor', 'destructor',
    'operator', 'implementation', 'interface', 'type', 'initialization', 'finalization', 'end' );
  /// <summary>The stored names of the go-to places, in order.</summary>
  cGoToPlaceKeys    : array[ TBookmarkGoToPlace ] of string = ( 'IntoView', 'Centre', 'Top' );

function ColumnPlaceKey( const APlace: TBookmarkGuideColumnPlace ): string;
begin

  Result            := cColumnPlaceKeys[ APlace ];

end;

function GoToPlaceKey( const APlace: TBookmarkGoToPlace ): string;
begin

  Result            := cGoToPlaceKeys[ APlace ];

end;

{ TBookmarkGuideSettings }

class function TBookmarkGuideSettings.Defaults: TBookmarkGuideSettings;
begin

  Result.Enabled    := True;
  Result.ColumnPlace := bcpAfterBreakpoints;
  Result.LinesBefore := 3;
  Result.LinesAfter := 3;
  Result.GoToPlace  := bgpCentre;
  Result.HoverDelay := 400;

end;

class function TBookmarkGuideSettings.FromStored( const AEnabled: Boolean; const AColumnPlaceKey: string;
  const ALinesBefore, ALinesAfter: Integer; const AGoToPlaceKey: string;
  const AHoverDelay: Integer ): TBookmarkGuideSettings;
begin

  Result            := Defaults;
  Result.Enabled    := AEnabled;
  for var ePlace    := Low( TBookmarkGuideColumnPlace ) to High( TBookmarkGuideColumnPlace ) do
    if SameText( AColumnPlaceKey.Trim, cColumnPlaceKeys[ ePlace ] ) then
      Result.ColumnPlace := ePlace;
  for var ePlace    := Low( TBookmarkGoToPlace ) to High( TBookmarkGoToPlace ) do
    if SameText( AGoToPlaceKey.Trim, cGoToPlaceKeys[ ePlace ] ) then
      Result.GoToPlace := ePlace;
  if InRange( ALinesBefore, 0, cMaxPreviewLines ) then
    Result.LinesBefore := ALinesBefore;
  if InRange( ALinesAfter, 0, cMaxPreviewLines ) then
    Result.LinesAfter := ALinesAfter;
  if InRange( AHoverDelay, cMinHoverDelay, cMaxHoverDelay ) then
    Result.HoverDelay := AHoverDelay;

end;

procedure TBookmarkGuideSettings.CheckRanges;
begin

  if not InRange( LinesBefore, 0, cMaxPreviewLines ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'LinesBefore %d is outside 0 to %d', [ LinesBefore,
      cMaxPreviewLines ] );
  if not InRange( LinesAfter, 0, cMaxPreviewLines ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'LinesAfter %d is outside 0 to %d', [ LinesAfter,
      cMaxPreviewLines ] );
  if not InRange( HoverDelay, cMinHoverDelay, cMaxHoverDelay ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'HoverDelay %d is outside %d to %d', [ HoverDelay,
      cMinHoverDelay, cMaxHoverDelay ] );

end;

/// <summary>The set bookmarks a test accepts, nearest a line first.</summary>
/// <param name="ALines">The bookmarks' lines.</param>
/// <param name="AAccept">Whether a bookmark's line counts.</param>
/// <param name="AFrom">The line distance is measured from.</param>
/// <returns>The bookmarks, by distance, then by number.</returns>
function BookmarksWhere( const ALines: TBookmarkLines; const AAccept: TFunc<Integer, Boolean>;
  const AFrom: Integer ): TArray<Integer>;
begin

  var oFound        := TList<Integer>.Create;
  try
    for var iBookmark := 0 to cBookmarkCount - 1 do
      if ( ALines[ iBookmark ] > 0 ) and AAccept( ALines[ iBookmark ] ) then
        oFound.Add( iBookmark );
    var naLines     := ALines;
    oFound.Sort( TComparer<Integer>.Construct(
      function( const ALeft, ARight: Integer ): Integer
      begin
        Result      := CompareValue( Abs( naLines[ ALeft ] - AFrom ), Abs( naLines[ ARight ] - AFrom ) );
        if Result = 0 then
          Result    := CompareValue( ALeft, ARight );
      end ) );
    Result          := oFound.ToArray;
  finally
    oFound.Free;
  end;

end;

function AnyBookmarkSet( const ALines: TBookmarkLines ): Boolean;
begin

  for var iLine in ALines do
    if iLine > 0 then
      Exit( True );
  Result            := False;

end;

function BookmarksAbove( const ALines: TBookmarkLines; const AFirstLine: Integer ): TArray<Integer>;
begin

  Result            := BookmarksWhere( ALines,
    function( ALine: Integer ): Boolean
    begin
      Result        := ALine < AFirstLine;
    end, AFirstLine );

end;

function BookmarksBelow( const ALines: TBookmarkLines; const ALastLine: Integer ): TArray<Integer>;
begin

  Result            := BookmarksWhere( ALines,
    function( ALine: Integer ): Boolean
    begin
      Result        := ALine > ALastLine;
    end, ALastLine );

end;

function TopLineForGoTo( const APlace: TBookmarkGoToPlace; const ALine, ATopLine, ARows: Integer;
  const AIsHidden: TFunc<Integer, Boolean> ): Integer;

  // The line shown the given number of rows above ALine, or line 1
  function LineAbove( const ARowsAbove: Integer ): Integer;
  begin
    if not Assigned( AIsHidden ) then
      Exit( ALine - ARowsAbove );
    Result          := ALine;
    var iRowsLeft   := ARowsAbove;
    while ( iRowsLeft > 0 ) and ( Result > 1 ) do
    begin
      Dec( Result );
      if not AIsHidden( Result ) then
        Dec( iRowsLeft );
    end;
  end;

begin

  var iRows         := Max( 1, ARows );
  case APlace of
    bgpIntoView:
      if ALine < ATopLine then
        Result      := ALine
      else
        // The lowest top line that still shows it, unless the present one does already
        Result      := Max( ATopLine, LineAbove( iRows - 1 ) );
    bgpCentre:
      Result        := LineAbove( iRows div 2 );
    bgpTop:
      Result        := ALine;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown go-to place %d', [ Ord( APlace ) ] );
  end;
  Result            := Max( 1, Result );

end;

var
  /// <summary>A routine heading: optional <c>class</c>, the kind, then the name ( dots and generic brackets
  /// allowed ).</summary>
  GRoutineHeading: TRegEx;
  /// <summary>A line that ends the search: a section keyword, or a <c>type</c> block's start.</summary>
  GSearchStop: TRegEx;
  /// <summary>The first-column end of a routine ( or of the unit ).</summary>
  GRoutineEnd: TRegEx;

/// <summary>Whether a line starts with one of <c>cPatternWords</c>, so a pattern is worth trying.  In a long file with no
/// heading ( JSON, SQL, XML ) every line above the bookmark is looked at: the patterns alone took 33 ms for 50,000
/// lines, for each bookmark.</summary>
/// <param name="ALine">The line.</param>
/// <returns>False when no pattern can match it.</returns>
function MayMatchPattern( const ALine: string ): Boolean;
begin

  Result            := False;
  if ( ALine = '' ) or not CharInSet( ALine[ 1 ], [ 'A'..'Z', 'a'..'z' ] ) then
    Exit;
  for var sWord in cPatternWords do
    if StrLIComp( PChar( ALine ), PChar( sWord ), Length( sWord ) ) = 0 then
      Exit( True );

end;

function EnclosingRoutine( const ALines: TArray<string>; const AIndex: Integer ): string;
begin

  var iStart        := Min( AIndex, High( ALines ) );
  for var iIndex    := iStart downto 0 do
  begin
    var sText       := ALines[ iIndex ];
    if not MayMatchPattern( sText ) then
      Continue;
    var rMatch      := GRoutineHeading.Match( sText );
    if rMatch.Success then
      Exit( rMatch.Value.Trim );
    if GSearchStop.IsMatch( sText ) then
      Exit( '' );
    // The routine's own last line still belongs to it; an end above the line closes the routine before it
    if ( iIndex < iStart ) and GRoutineEnd.IsMatch( sText ) then
      Exit( '' );
  end;
  Result            := '';

end;

function BuildBookmarkPreview( const ALines: TArray<string>; const ABookmark, ALine, ABefore,
  AAfter: Integer ): TBookmarkPreview;
begin

  if ( ALine < 1 ) or ( ALine > Length( ALines ) ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'Line %d is outside the file''s %d lines', [ ALine,
      Length( ALines ) ] );
  Result.Bookmark   := ABookmark;
  Result.Line       := ALine;
  Result.Routine    := EnclosingRoutine( ALines, ALine - 1 );
  Result.FirstLine  := Max( 1, ALine - EnsureRange( ABefore, 0, cMaxPreviewLines ) );
  var iLast         := Min( Length( ALines ), ALine + EnsureRange( AAfter, 0, cMaxPreviewLines ) );
  SetLength( Result.Lines, iLast - Result.FirstLine + 1 );
  for var iLine     := Result.FirstLine to iLast do
    Result.Lines[ iLine - Result.FirstLine ] := ALines[ iLine - 1 ].Replace( #9, '  ' ).TrimRight;

end;

function FitPreviews( const APreviews: TArray<TBookmarkPreview>; const AHeight, AHeadingHeight, ALineHeight,
  AGap: Integer ): TArray<TBookmarkPreview>;
begin

  Result            := APreviews;
  var iContext      := cMaxPreviewLines;
  while iContext > 0 do
  begin
    var iHeight     := 0;
    for var rPreview in Result do
      Inc( iHeight, AHeadingHeight + Length( rPreview.Lines ) * ALineHeight + AGap );
    if iHeight <= AHeight then
      Exit;
    Dec( iContext );
    Result          := Copy( APreviews );
    for var iIndex  := 0 to High( Result ) do
    begin
      var rWhole    := APreviews[ iIndex ];
      var iFirst    := Max( rWhole.FirstLine, rWhole.Line - iContext );
      var iLast     := Min( rWhole.FirstLine + High( rWhole.Lines ), rWhole.Line + iContext );
      Result[ iIndex ].FirstLine := iFirst;
      Result[ iIndex ].Lines := Copy( rWhole.Lines, iFirst - rWhole.FirstLine, iLast - iFirst + 1 );
    end;
  end;

end;

function SplitEditorLines( const AText: string ): TArray<string>;
begin

  Result            := AText.Replace( #13#10, #10 ).Replace( #13, #10 ).Split( [ #10 ] );
  if Result = nil then
    Result          := [ '' ];

end;

initialization
  // A name: parts of any characters but separators ( so accented identifiers are whole ), each part with an optional
  // generic list, which may hold constraints ( <T: class, constructor> ), joined by dots
  GRoutineHeading   := TRegEx.Create( '^(class\s+)?(procedure|function|constructor|destructor|operator)\s+' +
    '[^\s(:;<>.,]+(<[^<>()]*>)?(\.[^\s(:;<>.,]+(<[^<>()]*>)?)*', [ roIgnoreCase ] );
  GSearchStop       := TRegEx.Create( '^(implementation|interface|type|initialization|finalization)\b',
    [ roIgnoreCase ] );
  GRoutineEnd       := TRegEx.Create( '^end\s*[;.]', [ roIgnoreCase ] );

end.
