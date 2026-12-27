{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestBookmarkGuideCoreDUnitX;

/// <summary>
/// Tests for <c>BookmarkGuideCore</c>: Plus Pack's <c>PlusPack.Tests.BookmarkGuide</c> rule tests, ported with the
/// unit, and new settings tests for <c>FromStored</c>, which replaced Plus Pack's options store.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The guide's rules: which bookmarks an arrow stands for, where a bookmark gone to is put, and what a
  /// preview shows.</summary>
  [ TestFixture ]
  TTestBookmarkGuideRules = class
  public
    /// <summary>Proves the bookmarks above and below the lines on screen come nearest first, a tie by the lower
    /// number, and that bookmarks on screen ( on its first and last lines too ) and unset ones are neither: an arrow
    /// stands only for what is off screen.</summary>
    [ Test ]
    procedure AboveBelow_NearestFirst;
    /// <summary>Proves the guide sees a file without bookmarks as one with nothing to do, and the first or the last
    /// bookmark alone as enough to show arrows for.</summary>
    [ Test ]
    procedure AnyBookmarkSet_EitherEnd;
    /// <summary>Proves the top line for each go-to place: into view scrolls only as far as needed, centre and top
    /// put the line where they say, never above line 1, and a window of no rows counts as one.</summary>
    [ Test ]
    procedure TopLine_EachPlace;
    /// <summary>Proves lines hidden in a fold take no row:  centre and into view still leave the asked number of rows
    /// above the line, a line on screen only because of a fold is not scrolled, and a fold up to the file's start ends
    /// at line 1.</summary>
    [ Test ]
    procedure TopLine_FoldsTakeNoRow;
    /// <summary>Proves the routine a line belongs to: first-column headings of every kind, a nested routine's line
    /// named by its outer one, generics with constraints kept, a heading cut at its parameter list, the section and
    /// type stops, a first-column end closing the routine before, and names that only start with a keyword passed
    /// over.</summary>
    [ Test ]
    procedure EnclosingRoutine_Headings;
    /// <summary>Proves a preview clips at both ends of the file, makes tabs spaces and drops trailing space, holds
    /// its counts to 0 and the most lines it shows ( MaxInt without overflow ), and refuses a line not in the file.
    /// </summary>
    [ Test ]
    procedure Preview_LinesClippedAndCleaned;
    /// <summary>Proves an editor's text splits into the lines it shows: CR LF, LF and a lone CR each end a line, a
    /// last line ending keeps an empty last line, and an empty text is one empty line.</summary>
    [ Test ]
    procedure SplitEditorLines_EachEnding;
    /// <summary>Proves previews too tall for the screen give up lines around each bookmark, evenly and no more than
    /// needed, so every bookmark is still shown: those that did not fit were left out without a word.</summary>
    [ Test ]
    procedure FitPreviews_ShrinksTheContext;
  end;

  /// <summary>The guide's settings, as DDevExtensions stores them: by name for the two places, and by value.
  /// </summary>
  [ TestFixture ]
  TTestBookmarkGuideSettings = class
  public
    /// <summary>Proves the defaults: on, after the breakpoints, three lines either side, centred, 400 ms.</summary>
    [ Test ]
    procedure Defaults_AreThePlusPackOnes;
    /// <summary>Proves every place's stored name reads back to that place, case and surrounding spaces ignored, so a
    /// settings file edited by hand still works.</summary>
    [ Test ]
    procedure FromStored_EveryKeyRoundTrips;
    /// <summary>Proves an unknown place name and a count or delay outside its range each take their default on their
    /// own, while the range ends are kept: a damaged settings file cannot switch the guide to a nonsense value.
    /// </summary>
    [ Test ]
    procedure FromStored_Unusable_EachFallsBack;
    /// <summary>Proves CheckRanges refuses each value FromStored would replace, and passes the range ends, so what is
    /// stored always reads back as itself.</summary>
    [ Test ]
    procedure CheckRanges_RefusesOutOfRange;
  end;

implementation

uses
  System.SysUtils, BookmarkGuideCore;

/// <summary>Bookmark lines with every bookmark unset.</summary>
/// <returns>Ten zeros.</returns>
function NoBookmarks: TBookmarkLines;
begin

  for var iBookmark := 0 to cBookmarkCount - 1 do
    Result[ iBookmark ] := 0;

end;

{ TTestBookmarkGuideRules }

procedure TTestBookmarkGuideRules.AboveBelow_NearestFirst;
begin

  var naLines       := NoBookmarks;
  naLines[ 1 ]      := 10;
  naLines[ 2 ]      := 90;
  naLines[ 3 ]      := 150;
  naLines[ 4 ]      := 500;
  naLines[ 5 ]      := 120;
  naLines[ 6 ]      := 90;
  naLines[ 7 ]      := 100;
  naLines[ 8 ]      := 130;
  naLines[ 9 ]      := 150;
  naLines[ 0 ]      := -1;
  // On screen: lines 100 to 130 ( bookmarks 5, 7 and 8 are on screen, 7 and 8 on its first and last lines )
  var naAbove       := BookmarksAbove( naLines, 100 );
  Assert.AreEqual( 3, Length( naAbove ) );
  Assert.AreEqual( 2, naAbove[ 0 ], 'Line 90, the lower number first' );
  Assert.AreEqual( 6, naAbove[ 1 ] );
  Assert.AreEqual( 1, naAbove[ 2 ] );
  var naBelow       := BookmarksBelow( naLines, 130 );
  Assert.AreEqual( 3, Length( naBelow ) );
  Assert.AreEqual( 3, naBelow[ 0 ], 'Line 150, the lower number first' );
  Assert.AreEqual( 9, naBelow[ 1 ] );
  Assert.AreEqual( 4, naBelow[ 2 ] );
  Assert.AreEqual( 0, Length( BookmarksAbove( NoBookmarks, 100 ) ), 'Unset bookmarks ( line 0 ) are not above' );

end;

procedure TTestBookmarkGuideRules.AnyBookmarkSet_EitherEnd;
begin

  var naLines       := Default( TBookmarkLines );
  Assert.IsFalse( AnyBookmarkSet( naLines ), 'none set' );
  naLines[ 0 ]      := 1;
  Assert.IsTrue( AnyBookmarkSet( naLines ), 'the first' );
  naLines[ 0 ]      := 0;
  naLines[ cBookmarkCount - 1 ] := 12;
  Assert.IsTrue( AnyBookmarkSet( naLines ), 'the last' );

end;

procedure TTestBookmarkGuideRules.TopLine_EachPlace;
begin

  // A window of 30 lines showing 100 to 129
  Assert.AreEqual( 100, TopLineForGoTo( bgpIntoView, 115, 100, 30 ), 'On screen: no scroll' );
  Assert.AreEqual( 100, TopLineForGoTo( bgpIntoView, 129, 100, 30 ), 'Last line on screen' );
  Assert.AreEqual( 101, TopLineForGoTo( bgpIntoView, 130, 100, 30 ), 'One past: one line' );
  Assert.AreEqual( 40, TopLineForGoTo( bgpIntoView, 40, 100, 30 ), 'Above: at the top' );
  Assert.AreEqual( 171, TopLineForGoTo( bgpIntoView, 200, 100, 30 ), 'Below: at the bottom' );
  Assert.AreEqual( 185, TopLineForGoTo( bgpCentre, 200, 100, 30 ) );
  Assert.AreEqual( 1, TopLineForGoTo( bgpCentre, 5, 100, 30 ), 'Never above line 1' );
  Assert.AreEqual( 200, TopLineForGoTo( bgpTop, 200, 100, 30 ) );
  Assert.AreEqual( 7, TopLineForGoTo( bgpTop, 7, 100, 0 ), 'A window of no rows counts as one' );

end;

procedure TTestBookmarkGuideRules.TopLine_FoldsTakeNoRow;
begin

  // Lines 111 to 190 are folded away, line 110 is the fold's heading
  var fnMiddle: TFunc<Integer, Boolean> :=
    function( ALine: Integer ): Boolean
    begin
      Result        := ( ALine >= 111 ) and ( ALine <= 190 );
    end;
  // Fifteen rows above 200:  199 to 191 are nine, then 110 to 105
  Assert.AreEqual( 105, TopLineForGoTo( bgpCentre, 200, 300, 30, fnMiddle ), 'Centre' );
  // Twenty-nine rows above 200:  nine, then 110 to 91
  Assert.AreEqual( 91, TopLineForGoTo( bgpIntoView, 200, 50, 30, fnMiddle ), 'Below: at the bottom' );
  Assert.AreEqual( 100, TopLineForGoTo( bgpIntoView, 200, 100, 30, fnMiddle ), 'On screen past the fold: no scroll' );
  Assert.AreEqual( 200, TopLineForGoTo( bgpTop, 200, 100, 30, fnMiddle ), 'Top needs no rows above' );
  var fnStart: TFunc<Integer, Boolean> :=
    function( ALine: Integer ): Boolean
    begin
      Result        := ALine < 190;
    end;
  Assert.AreEqual( 1, TopLineForGoTo( bgpCentre, 200, 300, 30, fnStart ), 'Never above line 1' );

end;

procedure TTestBookmarkGuideRules.EnclosingRoutine_Headings;
begin

  var saLines       : TArray<string> := [
    'unit Demo;',                                       // 0
    'interface',                                        // 1
    'type',                                             // 2
    '  TFoo = class',                                   // 3
    '    procedure Bar(A: Integer);',                   // 4
    '  end;',                                           // 5
    'implementation',                                   // 6
    'procedure TFoo.Bar(A: Integer);',                  // 7
    '  procedure Nested;',                              // 8
    '  begin',                                          // 9
    '  end;',                                           // 10
    'begin',                                            // 11
    '  Nested;',                                        // 12
    'end;',                                             // 13
    'class function TFoo.Make<T>: TFoo;',               // 14
    'begin',                                            // 15
    'end;',                                             // 16
    'constructor TFoo.Create;',                         // 17
    'class operator TVec.Add(const A, B: TVec): TVec;', // 18
    '  Result := A;',                                   // 19
    'type',                                             // 20
    '  TBar = record',                                  // 21
    'end;',                                             // 22
    'procedure Größe<T: class, constructor>(A: T);',    // 23
    'var',                                              // 24
    '  procedures: Integer;',                           // 25
    'begin',                                            // 26
    'end;',                                             // 27
    '',                                                 // 28
    'function Foo(A, B: Integer): Integer;',            // 29
    'begin',                                            // 30
    'procedures := 1;',                                 // 31
    'typed := 2;',                                      // 32
    'Interface_x := 3;',                                // 33
    'end.' ];                                           // 34
  Assert.AreEqual( 'procedure TFoo.Bar', EnclosingRoutine( saLines, 12 ), False );
  Assert.AreEqual( 'procedure TFoo.Bar', EnclosingRoutine( saLines, 9 ), False, 'A nested routine names its outer one' );
  Assert.AreEqual( 'class function TFoo.Make<T>', EnclosingRoutine( saLines, 15 ), False );
  Assert.AreEqual( 'constructor TFoo.Create', EnclosingRoutine( saLines, 17 ), False, 'The heading line itself' );
  Assert.AreEqual( 'class operator TVec.Add', EnclosingRoutine( saLines, 19 ), False );
  Assert.AreEqual( '', EnclosingRoutine( saLines, 5 ), False, 'A class declaration: the type line ends the search' );
  Assert.AreEqual( '', EnclosingRoutine( saLines, 6 ), False, 'The implementation line' );
  Assert.AreEqual( '', EnclosingRoutine( saLines, 21 ), False, 'A type block after a routine ends the search' );
  Assert.AreEqual( '', EnclosingRoutine( saLines, 0 ), False );
  Assert.AreEqual( '', EnclosingRoutine( [ 'int main() {', '  return 0;' ], 1 ), False, 'Not Pascal' );
  Assert.AreEqual( 'procedure Größe<T: class, constructor>', EnclosingRoutine( saLines, 26 ), False,
    'Accented name, constraints kept, a column-1 var passed over' );
  Assert.AreEqual( 'procedure Größe<T: class, constructor>', EnclosingRoutine( saLines, 27 ), False,
    'The routine''s own end line is its own' );
  Assert.AreEqual( '', EnclosingRoutine( saLines, 28 ), False, 'After a first-column end: no routine' );
  Assert.AreEqual( 'function Foo', EnclosingRoutine( saLines, 30 ), False, 'Cut at the parameter list' );
  Assert.AreEqual( 'function Foo', EnclosingRoutine( saLines, 34 ), False,
    'Names that start with procedure, type or interface are neither headings nor stops' );
  Assert.AreEqual( 'function Foo', EnclosingRoutine( saLines, 999 ), False, 'Past the end: read as the last line' );
  Assert.AreEqual( '', EnclosingRoutine( saLines, -1 ), False, 'Before the start' );
  Assert.AreEqual( '', EnclosingRoutine( [ ], 0 ), False, 'An empty file' );

end;

procedure TTestBookmarkGuideRules.Preview_LinesClippedAndCleaned;
begin

  var saLines       : TArray<string> := [ 'procedure A;', 'begin', #9'X := 1;   ', 'end;'#9'// done'#9 ];
  var rPreview      := BuildBookmarkPreview( saLines, 4, 3, 1, 5 );
  Assert.AreEqual( 4, rPreview.Bookmark );
  Assert.AreEqual( 3, rPreview.Line );
  Assert.AreEqual( 'procedure A', rPreview.Routine, False );
  Assert.AreEqual( 2, rPreview.FirstLine );
  Assert.AreEqual( 3, Length( rPreview.Lines ), 'Clipped at the end of the file' );
  Assert.AreEqual( 'begin', rPreview.Lines[ 0 ], False );
  Assert.AreEqual( '  X := 1;', rPreview.Lines[ 1 ], False, 'Tab made spaces, trailing space dropped' );
  Assert.AreEqual( 'end;  // done', rPreview.Lines[ 2 ], False, 'Inner tab made spaces, trailing tab dropped' );
  rPreview          := BuildBookmarkPreview( saLines, 0, 1, 3, 0 );
  Assert.AreEqual( 1, rPreview.FirstLine, 'Clipped at the start of the file' );
  Assert.AreEqual( 1, Length( rPreview.Lines ) );
  Assert.AreEqual( 'procedure A;', rPreview.Lines[ 0 ], False );
  rPreview          := BuildBookmarkPreview( saLines, 0, 2, -5, -5 );
  Assert.AreEqual( 2, rPreview.FirstLine, 'A negative count is none' );
  Assert.AreEqual( 1, Length( rPreview.Lines ) );
  var saLong        : TArray<string>;
  SetLength( saLong, 100 );
  rPreview          := BuildBookmarkPreview( saLong, 0, 50, 21, MaxInt );
  Assert.AreEqual( 50 - cMaxPreviewLines, rPreview.FirstLine, 'Held to the most lines a preview shows' );
  Assert.AreEqual( 2 * cMaxPreviewLines + 1, Length( rPreview.Lines ), 'MaxInt after: held, no overflow' );
  Assert.WillRaise(
    procedure
    begin
      BuildBookmarkPreview( saLines, 1, 5, 1, 1 );
    end, EArgumentOutOfRangeException );
  Assert.WillRaise(
    procedure
    begin
      BuildBookmarkPreview( saLines, 1, 0, 1, 1 );
    end, EArgumentOutOfRangeException );

end;

procedure TTestBookmarkGuideRules.FitPreviews_ShrinksTheContext;
begin

  // Lines 30 to 70 and 1 to 22, each line its own number.  Made here, not by BuildBookmarkPreview: its patterns keep the
  // last line they read, which the leak check would lay at another test's door
  var raAsked       : TArray<TBookmarkPreview>;
  SetLength( raAsked, 2 );
  raAsked[ 0 ].Line := 50;
  raAsked[ 0 ].FirstLine := 30;
  SetLength( raAsked[ 0 ].Lines, 41 );
  raAsked[ 1 ].Line := 2;
  raAsked[ 1 ].FirstLine := 1;
  SetLength( raAsked[ 1 ].Lines, 22 );
  for var rAsked in raAsked do
    for var iLine := 0 to High( rAsked.Lines ) do
      rAsked.Lines[ iLine ] := ( rAsked.FirstLine + iLine ).ToString;
  // 41 and 22 lines of 10, with a heading of 15 and a gap of 5 each
  var raFitted      := FitPreviews( raAsked, 670, 15, 10, 5 );
  Assert.AreEqual( 41, Length( raFitted[ 0 ].Lines ), 'They fit exactly' );
  Assert.AreEqual( 22, Length( raFitted[ 1 ].Lines ) );
  raFitted          := FitPreviews( raAsked, 190, 15, 10, 5 );
  Assert.AreEqual( 2, Length( raFitted ), 'Both bookmarks are kept' );
  // Four lines each side make 9 and 6 lines, 190 in all
  Assert.AreEqual( 9, Length( raFitted[ 0 ].Lines ) );
  Assert.AreEqual( 46, raFitted[ 0 ].FirstLine );
  Assert.AreEqual( '46', raFitted[ 0 ].Lines[ 0 ], False );
  Assert.AreEqual( 50, raFitted[ 0 ].Line );
  Assert.AreEqual( 6, Length( raFitted[ 1 ].Lines ) );
  Assert.AreEqual( 1, raFitted[ 1 ].FirstLine, 'Clipped at the start of the file as before' );
  raFitted          := FitPreviews( raAsked, 1, 15, 10, 5 );
  Assert.AreEqual( 1, Length( raFitted[ 0 ].Lines ), 'The bookmarked line is never given up' );
  Assert.AreEqual( '50', raFitted[ 0 ].Lines[ 0 ], False );
  Assert.AreEqual( '2', raFitted[ 1 ].Lines[ 0 ], False );
  Assert.AreEqual( 41, Length( raAsked[ 0 ].Lines ), 'The previews given are left as they were' );

end;

procedure TTestBookmarkGuideRules.SplitEditorLines_EachEnding;
begin

  var saLines       := SplitEditorLines( 'a'#13#10'b'#10'c'#13'd' );
  Assert.AreEqual( 4, Length( saLines ) );
  Assert.AreEqual( 'a', saLines[ 0 ] );
  Assert.AreEqual( 'b', saLines[ 1 ] );
  Assert.AreEqual( 'c', saLines[ 2 ] );
  Assert.AreEqual( 'd', saLines[ 3 ] );
  saLines           := SplitEditorLines( 'x'#13#10 );
  Assert.AreEqual( 2, Length( saLines ), 'A last line ending keeps an empty last line, as the editor shows it' );
  Assert.AreEqual( '', saLines[ 1 ] );
  saLines           := SplitEditorLines( '' );
  Assert.AreEqual( 1, Length( saLines ), 'An empty text is one empty line' );
  Assert.AreEqual( '', saLines[ 0 ] );
  saLines           := SplitEditorLines( #13#10#13#10 );
  Assert.AreEqual( 3, Length( saLines ), 'CR LF is one ending, not two' );

end;

{ TTestBookmarkGuideSettings }

procedure TTestBookmarkGuideSettings.Defaults_AreThePlusPackOnes;
begin

  var rSettings     := TBookmarkGuideSettings.Defaults;
  Assert.IsTrue( rSettings.Enabled );
  Assert.AreEqual( bcpAfterBreakpoints, rSettings.ColumnPlace );
  Assert.AreEqual( 3, rSettings.LinesBefore );
  Assert.AreEqual( 3, rSettings.LinesAfter );
  Assert.AreEqual( bgpCentre, rSettings.GoToPlace );
  Assert.AreEqual( 400, rSettings.HoverDelay );

end;

procedure TTestBookmarkGuideSettings.FromStored_EveryKeyRoundTrips;
begin

  Assert.AreEqual( 'BeforeBreakpoints', ColumnPlaceKey( bcpBeforeBreakpoints ) );
  Assert.AreEqual( 'AfterBreakpoints', ColumnPlaceKey( bcpAfterBreakpoints ) );
  Assert.AreEqual( 'BeforeLineNumbers', ColumnPlaceKey( bcpBeforeLineNumbers ) );
  Assert.AreEqual( 'AfterLineNumbers', ColumnPlaceKey( bcpAfterLineNumbers ) );
  Assert.AreEqual( 'IntoView', GoToPlaceKey( bgpIntoView ) );
  Assert.AreEqual( 'Centre', GoToPlaceKey( bgpCentre ) );
  Assert.AreEqual( 'Top', GoToPlaceKey( bgpTop ) );
  for var eColumn   := Low( TBookmarkGuideColumnPlace ) to High( TBookmarkGuideColumnPlace ) do
    for var eGoTo   := Low( TBookmarkGoToPlace ) to High( TBookmarkGoToPlace ) do
    begin
      var rSettings := TBookmarkGuideSettings.FromStored( False, ColumnPlaceKey( eColumn ), 0, 20,
        GoToPlaceKey( eGoTo ), 1500 );
      Assert.AreEqual( eColumn, rSettings.ColumnPlace );
      Assert.AreEqual( eGoTo, rSettings.GoToPlace );
      Assert.IsFalse( rSettings.Enabled );
      Assert.AreEqual( 0, rSettings.LinesBefore );
      Assert.AreEqual( 20, rSettings.LinesAfter );
      Assert.AreEqual( 1500, rSettings.HoverDelay );
    end;
  var rEdited       := TBookmarkGuideSettings.FromStored( True, '  afterlinenumbers ', 3, 3, 'TOP', 400 );
  Assert.AreEqual( bcpAfterLineNumbers, rEdited.ColumnPlace, 'Case and spaces ignored' );
  Assert.AreEqual( bgpTop, rEdited.GoToPlace );

end;

procedure TTestBookmarkGuideSettings.FromStored_Unusable_EachFallsBack;
begin

  var rSettings     := TBookmarkGuideSettings.FromStored( True, 'Elsewhere', -1, 21, 'Bottom', 99 );
  Assert.AreEqual( bcpAfterBreakpoints, rSettings.ColumnPlace );
  Assert.AreEqual( bgpCentre, rSettings.GoToPlace );
  Assert.AreEqual( 3, rSettings.LinesBefore );
  Assert.AreEqual( 3, rSettings.LinesAfter );
  Assert.AreEqual( 400, rSettings.HoverDelay );
  Assert.AreEqual( 400, TBookmarkGuideSettings.FromStored( True, '', 3, 3, '', 3001 ).HoverDelay );
  // Each on its own: one bad value leaves the others as stored
  rSettings         := TBookmarkGuideSettings.FromStored( True, 'BeforeLineNumbers', 20, 0, 'Nowhere', 100 );
  Assert.AreEqual( bcpBeforeLineNumbers, rSettings.ColumnPlace );
  Assert.AreEqual( bgpCentre, rSettings.GoToPlace );
  Assert.AreEqual( 20, rSettings.LinesBefore, 'The range end is kept' );
  Assert.AreEqual( 0, rSettings.LinesAfter, 'The range end is kept' );
  Assert.AreEqual( 100, rSettings.HoverDelay, 'The range end is kept' );
  Assert.AreEqual( 3000, TBookmarkGuideSettings.FromStored( True, '', 3, 3, '', 3000 ).HoverDelay );

end;

procedure TTestBookmarkGuideSettings.CheckRanges_RefusesOutOfRange;
begin

  var rSettings     := TBookmarkGuideSettings.Defaults;
  rSettings.LinesBefore := 21;
  Assert.WillRaise(
    procedure
    begin
      rSettings.CheckRanges;
    end, EArgumentOutOfRangeException );
  rSettings         := TBookmarkGuideSettings.Defaults;
  rSettings.LinesAfter := -1;
  Assert.WillRaise(
    procedure
    begin
      rSettings.CheckRanges;
    end, EArgumentOutOfRangeException );
  rSettings         := TBookmarkGuideSettings.Defaults;
  rSettings.HoverDelay := 99;
  Assert.WillRaise(
    procedure
    begin
      rSettings.CheckRanges;
    end, EArgumentOutOfRangeException );
  rSettings.HoverDelay := 3001;
  Assert.WillRaise(
    procedure
    begin
      rSettings.CheckRanges;
    end, EArgumentOutOfRangeException );
  rSettings.HoverDelay := 3000;
  rSettings.LinesBefore := 0;
  rSettings.LinesAfter := 20;
  Assert.WillNotRaise(
    procedure
    begin
      rSettings.CheckRanges;
    end, Exception, 'The range ends pass' );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestBookmarkGuideRules );
  TDUnitX.RegisterTestFixture( TTestBookmarkGuideSettings );

end.
