{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>TodoAggregatorCore</c> - recognising a tagged comment ( TODO, FIXME,
/// BUG, NOTE ... ) and collecting every one in a unit's source.
/// </summary>
/// <remarks>
/// The core takes source text, never a file, so every test runs without the IDE.  The tagging rule
/// under test: a tag counts when it is a whole word AND it is written in capitals, or opens the
/// comment, or is followed by a colon or a priority; a word that merely appears in prose ( "a bug
/// in the parser" ) is not a tag.
/// </remarks>
unit TestTodoAggregatorCoreDUnitX;

interface

uses
  DUnitX.TestFramework, TodoAggregatorCore;

type
  /// <summary>DUnitX test fixture exercising the TODO scanner core.</summary>
  [ TestFixture ]
  TTestTodoAggregatorCore = class
  private
    /// <summary>Scanner with the default patterns, created per test.</summary>
    FScanner: TTodoScanner;
  public
    /// <summary>Creates the scanner.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the scanner.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a tag is still found when the same letters first appear inside a longer word
    /// ( "BUGFIX" before "BUG" ): every occurrence is tried, not only the first.</summary>
    [ Test ]
    procedure TestLaterWholeWordOccurrenceIsFound;
    /// <summary>Proves an ordinary word in prose ( "a bug in", "note that" ) is not reported as a tag.</summary>
    [ Test ]
    procedure TestProseWordIsNotATag;
    /// <summary>Proves the tag that comes FIRST in the comment wins, whatever the pattern order.</summary>
    [ Test ]
    procedure TestEarliestTagWins;
    /// <summary>Proves the common forms are still tags: a capitalised tag without a colon, a lower-case
    /// tag with a colon, and a tag opening the comment.</summary>
    [ Test ]
    procedure TestUsualFormsAreTags;
    /// <summary>Proves TODO(high) sets the priority and the text starts after the colon.</summary>
    [ Test ]
    procedure TestPriorityIsParsed;
    /// <summary>Proves the scanner reports 1-based lines and columns from the lexer.</summary>
    [ Test ]
    procedure TestScanSourceReportsOneBasedLines;
    /// <summary>Proves a lower-case tag after comment decoration or a date still opens the comment:
    /// "// @todo", "/// todo" ( body starts "/" ), "//- todo", "// 2026-11 fixme" - while a word of
    /// prose before the tag still makes it prose.</summary>
    [ Test ]
    procedure TestLeadInBeforeLowerCaseTag;
    /// <summary>Proves a tag on a later line of a block comment is reported on its own line and column,
    /// so navigation lands on it rather than on the comment's first line.</summary>
    [ Test ]
    procedure TestTagInsideBlockCommentReportsItsLine;
    /// <summary>Proves the configured patterns are listed in their configured case and order, which the
    /// category filter is filled from: a custom tag must be selectable.</summary>
    [ Test ]
    procedure TestPatternNamesFollowTheConfiguration;
    /// <summary>
    /// Proves each line of a block comment that opens with a tag is an item of its own, with its own line and text,
    /// while a tag inside the sentence and a wrapped line that merely starts with the word stay part of the note.
    /// </summary>
    [ Test ]
    procedure TestEveryTaggedLineOfABlockCommentIsAnItem;
    /// <summary>Proves the form the IDE's own To-Do List writes ( <c>TODO 1 -oIan -cUI : text</c> ) is read: 1 is high,
    /// 0 and 2 normal, anything lower low, and the owner and category follow the text.  Without the colon it is an
    /// ordinary note.</summary>
    [ Test ]
    procedure TestIdeToDoFormatIsRead;
    /// <summary>Proves an empty pattern list means the default one, and that a pattern given twice counts once: an emptied
    /// box switched the scan off without a word.</summary>
    [ Test ]
    procedure TestEmptyPatternListIsTheDefault;
    /// <summary>Proves what stands in brackets after a tag and is no priority stays in the text: a name ( <c>TODO(ann)</c> )
    /// as the owner, as in the IDE's own form, anything else as written.  It used to be dropped without a word.</summary>
    [ Test ]
    procedure TestABracketThatIsNoPriorityIsKept;
    /// <summary>Proves a note over several lines becomes one line of text, with single blanks: the line breaks went raw into
    /// the list and the CSV file.</summary>
    [ Test ]
    procedure TestANoteOverSeveralLinesIsOneLineOfText;
  end;

implementation

uses
  System.SysUtils;

procedure TTestTodoAggregatorCore.Setup;
begin
  FScanner          := TTodoScanner.Create;
end;

procedure TTestTodoAggregatorCore.TearDown;
begin
  FreeAndNil( FScanner );
end;

procedure TTestTodoAggregatorCore.TestLaterWholeWordOccurrenceIsFound;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsTrue( FScanner.ParseTodoComment( ' BUGFIX released; BUG: 12 is still open', sCategory, sPriority, sText ),
    'BUG after BUGFIX must be found' );
  Assert.AreEqual( 'BUG', sCategory );
  Assert.AreEqual( '12 is still open', sText );
end;

procedure TTestTodoAggregatorCore.TestProseWordIsNotATag;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsFalse( FScanner.ParseTodoComment( ' Works round a bug in the parser', sCategory, sPriority, sText ),
    '"a bug in" is prose' );
  Assert.IsFalse( FScanner.ParseTodoComment( ' Remember to note that the caller frees it', sCategory, sPriority, sText ),
    '"to note that" is prose' );
end;

procedure TTestTodoAggregatorCore.TestEarliestTagWins;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsTrue( FScanner.ParseTodoComment( ' NOTE: the TODO list is kept elsewhere', sCategory, sPriority, sText ) );
  Assert.AreEqual( 'NOTE', sCategory );
  Assert.AreEqual( 'the TODO list is kept elsewhere', sText );
end;

procedure TTestTodoAggregatorCore.TestUsualFormsAreTags;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsTrue( FScanner.ParseTodoComment( ' Later TODO fix the rounding', sCategory, sPriority, sText ), 'capitals' );
  Assert.AreEqual( 'TODO', sCategory );
  Assert.IsTrue( FScanner.ParseTodoComment( ' Rounding - fixme: halves go the wrong way', sCategory, sPriority, sText ),
    'lower case with a colon' );
  Assert.AreEqual( 'FIXME', sCategory );
  Assert.AreEqual( 'halves go the wrong way', sText );
  Assert.IsTrue( FScanner.ParseTodoComment( ' hack around the VCL focus bug', sCategory, sPriority, sText ),
    'a tag opening the comment' );
  Assert.AreEqual( 'HACK', sCategory );
end;

procedure TTestTodoAggregatorCore.TestPriorityIsParsed;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsTrue( FScanner.ParseTodoComment( ' TODO(high): ship it', sCategory, sPriority, sText ) );
  Assert.AreEqual( 'High', sPriority );
  Assert.AreEqual( 'ship it', sText );
end;

procedure TTestTodoAggregatorCore.TestScanSourceReportsOneBasedLines;
begin
  var Items         := FScanner.ScanSource( UTF8String( 'unit U;'#13#10'interface'#13#10'  // TODO: one'#13#10'end.' ),
    'C:\x\U.pas' );
  Assert.AreEqual( 1, Length( Items ) );
  Assert.AreEqual( 3, Items[ 0 ].Line );
  Assert.AreEqual( 3, Items[ 0 ].Column );
  Assert.AreEqual( 'U', Items[ 0 ].UnitName );
  Assert.AreEqual( 'one', Items[ 0 ].Text );
end;

procedure TTestTodoAggregatorCore.TestLeadInBeforeLowerCaseTag;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsTrue( FScanner.ParseTodoComment( ' @todo refactor', sCategory, sPriority, sText ), '@todo' );
  Assert.AreEqual( 'refactor', sText );
  Assert.IsTrue( FScanner.ParseTodoComment( '/ todo tidy', sCategory, sPriority, sText ), '/// todo' );
  Assert.AreEqual( 'tidy', sText );
  Assert.IsTrue( FScanner.ParseTodoComment( '- todo x', sCategory, sPriority, sText ), '//- todo' );
  Assert.IsTrue( FScanner.ParseTodoComment( ' 2026-11 fixme later', sCategory, sPriority, sText ), 'dated fixme' );
  Assert.AreEqual( 'FIXME', sCategory );
  Assert.IsTrue( FScanner.ParseTodoComment( ' see the notes: todo: call it', sCategory, sPriority, sText ),
    'a lower-case tag with a colon counts anywhere' );
  Assert.AreEqual( 'TODO', sCategory );
  Assert.IsFalse( FScanner.ParseTodoComment( ' - a bug in the parser', sCategory, sPriority, sText ),
    'prose after decoration is still prose' );
end;

procedure TTestTodoAggregatorCore.TestTagInsideBlockCommentReportsItsLine;
begin
  var Items         := FScanner.ScanSource( UTF8String( 'unit U;'#13#10'{ Header'#13#10'  more'#13#10'    TODO: deep }'#13#10 +
    '(* x'#10'  FIXME: lf only *)'#13#10'end.' ), 'C:\x\U.pas' );
  Assert.AreEqual( 2, Length( Items ) );
  Assert.AreEqual( 4, Items[ 0 ].Line, 'third line of a { } comment' );
  Assert.AreEqual( 5, Items[ 0 ].Column );
  Assert.AreEqual( 'deep', Items[ 0 ].Text, 'text' );
  Assert.AreEqual( 6, Items[ 1 ].Line, 'second line of a (* *) comment with a bare LF' );
  Assert.AreEqual( 3, Items[ 1 ].Column );

  // The column is a UTF-8 byte position on a later line too, as on the first ( the editor converts it ).
  Items             := FScanner.ScanSource( UTF8String( 'unit U;'#13#10'{ Header'#13#10'  '#$00E9' TODO: accent }'#13#10'end.' ),
    'C:\x\U.pas' );
  Assert.AreEqual( 1, Length( Items ) );
  Assert.AreEqual( 6, Items[ 0 ].Column, 'two bytes for the accented letter' );
end;

procedure TTestTodoAggregatorCore.TestPatternNamesFollowTheConfiguration;
begin
  FScanner.SetPatterns( 'Todo, REVIEW,Perf' );
  Assert.AreEqual( 'Todo|REVIEW|Perf', string.Join( '|', FScanner.PatternNames ) );
end;

procedure TTestTodoAggregatorCore.TestEveryTaggedLineOfABlockCommentIsAnItem;
begin
  var Items         := FScanner.ScanSource( UTF8String( 'unit U;'#13#10'{ TODO: check the BUG rate,'#13#10 +
    '  note that it wraps'#13#10'  FIXME: wrong for leap years'#13#10'  * todo(high): and this }'#13#10'end.' ), 'C:\x\U.pas' );
  Assert.AreEqual( 3, Length( Items ) );
  Assert.AreEqual( 'check the BUG rate, note that it wraps', Items[ 0 ].Text );
  Assert.AreEqual( 'FIXME', Items[ 1 ].Category );
  Assert.AreEqual( 'wrong for leap years', Items[ 1 ].Text );
  Assert.AreEqual( 4, Items[ 1 ].Line );
  Assert.AreEqual( 3, Items[ 1 ].Column );
  Assert.AreEqual( 'High', Items[ 2 ].Priority );
  Assert.AreEqual( 5, Items[ 2 ].Line );
end;

procedure TTestTodoAggregatorCore.TestABracketThatIsNoPriorityIsKept;

  function Parsed( const AComment: string ): string;
  var
    sCategory, sPriority, sText: string;
  begin
    Assert.IsTrue( FScanner.ParseTodoComment( AComment, sCategory, sPriority, sText ), AComment );
    Result          := sPriority + '|' + sText;
  end;

begin
  Assert.AreEqual( 'Normal|fix this one ( owner ann )', Parsed( ' TODO(ann): fix this one' ), False );
  Assert.AreEqual( 'Normal|fix ( owner J.O-Neil_2 )', Parsed( ' FIXME( J.O-Neil_2 ) fix' ), False );
  Assert.AreEqual( 'Normal|fix ( #123 )', Parsed( ' TODO(#123): fix' ), False, 'no name' );
  Assert.AreEqual( 'Normal|fix ( see the wiki )', Parsed( ' TODO(see the wiki): fix' ), False, 'a remark' );
  Assert.AreEqual( 'Normal|( owner ann )', Parsed( ' TODO(ann)' ), False, 'nothing else' );
  Assert.AreEqual( 'Normal|fix', Parsed( ' TODO(): fix' ), False, 'empty' );
  Assert.AreEqual( 'Normal|fix ( see Foo(bar) )', Parsed( ' TODO(see Foo(bar)): fix' ), False, 'brackets inside' );
  Assert.AreEqual( 'Normal|fix ( (ann) )', Parsed( ' TODO((ann)): fix' ), False, 'two pairs' );
  Assert.AreEqual( 'Normal|(see Foo(bar: fix', Parsed( ' TODO(see Foo(bar: fix' ), False, 'never closed' );
  Assert.AreEqual( 'Normal|in the parser', Parsed( ' BUG(s) in the parser' ), False, 'a plural' );
  for var sNormal in [ 'medium', 'Normal', '2' ] do
    Assert.AreEqual( 'Normal|fix', Parsed( ' TODO(' + sNormal + '): fix' ), False, sNormal );
  Assert.AreEqual( 'High|fix', Parsed( ' TODO(!): fix' ), False );
  Assert.AreEqual( 'Low|fix', Parsed( ' TODO(low): fix' ), False );
end;

procedure TTestTodoAggregatorCore.TestANoteOverSeveralLinesIsOneLineOfText;
var
  sCategory, sPriority, sText: string;
begin
  Assert.IsTrue( FScanner.ParseTodoComment( ' TODO: first'#13#10'    second'#9'third'#10#10'  fourth  ', sCategory, sPriority, sText ) );
  Assert.AreEqual( 'first second third fourth', sText, False );
  Assert.IsTrue( FScanner.ParseTodoComment( ' TODO:'#13#10'  below', sCategory, sPriority, sText ) );
  Assert.AreEqual( 'below', sText, False, 'the text starts on the next line' );
end;

procedure TTestTodoAggregatorCore.TestIdeToDoFormatIsRead;

  function Parsed( const AComment: string ): string;
  var
    sCategory, sPriority, sText: string;
  begin
    Assert.IsTrue( FScanner.ParseTodoComment( AComment, sCategory, sPriority, sText ), AComment );
    Result          := sPriority + '|' + sText;
  end;

begin
  Assert.AreEqual( 'High|Check the total ( owner Ian, category UI )', Parsed( ' TODO 1 -oIan -cUI : Check the total ' ) );
  Assert.AreEqual( 'High|Check ( owner Ian Branch )', Parsed( ' TODO 1 -oIan Branch: Check' ) );
  Assert.AreEqual( 'Normal|Check', Parsed( ' TODO 0: Check' ) );
  Assert.AreEqual( 'Normal|Check', Parsed( ' TODO 2 : Check' ) );
  Assert.AreEqual( 'Low|Check ( category Data )', Parsed( ' TODO 5 -cData: Check' ) );
  Assert.AreEqual( 'Normal|Check ( owner Ian )', Parsed( ' TODO -oIan : Check' ) );
  Assert.AreEqual( 'Normal|2 files are left', Parsed( ' TODO 2 files are left' ), 'no colon: a sentence' );
  Assert.AreEqual( 'Normal|2 files: a and b', Parsed( ' TODO 2 files: a and b' ), 'a word after the number' );
  Assert.AreEqual( 'Normal|1 Next: line', Parsed( ' TODO 1'#13#10'Next: line' ), 'the colon is on another line' );
end;

procedure TTestTodoAggregatorCore.TestEmptyPatternListIsTheDefault;
begin
  for var sList in TArray<string>.Create( '', '  ', ' , ,' ) do
  begin
    FScanner.SetPatterns( sList );
    Assert.AreEqual( 'TODO|FIXME|HACK|BUG|NOTE|XXX', string.Join( '|', FScanner.PatternNames ), '"' + sList + '"' );
  end;
  FScanner.SetPatterns( 'TODO, Review, todo' );
  Assert.AreEqual( 'TODO|Review', string.Join( '|', FScanner.PatternNames ), 'the second spelling is dropped' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestTodoAggregatorCore );

end.

