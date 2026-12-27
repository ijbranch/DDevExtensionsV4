{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2025 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit UnreachableCodeCore;

/// <summary>
/// Pure analysis core of the Unreachable Code Detector: scans a unit's implementation for code that
/// follows an unconditional control-flow terminator (Exit, Raise, Break, Continue, Halt, Abort).
/// </summary>
/// <remarks>
/// RTL and <c>DelphiPreproc</c> only - no ToolsAPI, no VCL - so it is unit-testable outside the IDE.
/// A report invites the user to delete code, so every doubt resolves to "reachable": a terminator
/// reached through <c>then</c>, <c>else</c>, <c>do</c> or a case / statement label is conditional;
/// code after a conditional-compilation directive belongs to another configuration; a qualified
/// call (<c>Printer.Abort</c>) is not a terminator, nor is a name the project declares a routine or
/// method of; every branch of a <c>$IF</c> the scanner cannot evaluate, from that condition on, and an <c>asm</c>
/// block are skipped rather than scanned.  Symbols an include file defines are not seen.
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, DelphiExpr;

type
  /// <summary>Identifies which terminator keyword preceded a block of unreachable code.</summary>
  TUnreachableReason = (
    /// <summary>Code follows an unconditional Exit.</summary>
    urAfterExit,
    /// <summary>Code follows a Raise statement.</summary>
    urAfterRaise,
    /// <summary>Code follows a Break statement.</summary>
    urAfterBreak,
    /// <summary>Code follows a Continue statement.</summary>
    urAfterContinue,
    /// <summary>Code follows a Halt call.</summary>
    urAfterHalt,
    /// <summary>Code follows an Abort call.</summary>
    urAfterAbort
    );

  /// <summary>One detected block of unreachable code.</summary>
  TUnreachableCodeItem = record
    /// <summary>Full path of the file containing the unreachable code.</summary>
    FileName: string;
    /// <summary>Unit name (without extension).</summary>
    UnitName: string;
    /// <summary>1-based source line of the unreachable code.</summary>
    Line: Integer;
    /// <summary>Source column (currently always 1).</summary>
    Column: Integer;
    /// <summary>Terminator type that made this code unreachable.</summary>
    Reason: TUnreachableReason;
    /// <summary>1-based source line of the terminator statement that preceded the unreachable code.</summary>
    TerminatorLine: Integer;
    /// <summary>Up to 50 characters of the unreachable code, used for display.</summary>
    CodePreview: string;
    /// <summary>
    /// True for an unqualified Abort or Halt in a unit's methods or after a <c>with</c>: a class from outside the project
    /// may declare a method of that name, and that one returns.
    /// </summary>
    MayBeMethod: Boolean;
    /// <summary>Returns the reason as a human-readable phrase ("After Exit", "After Raise", ...), with "(?)" when
    /// <see cref="MayBeMethod"/> is set.</summary>
    /// <returns>The phrase shown in the result list.</returns>
    /// <exception cref="EProgrammerNotFound">A value no branch handles: a fault in the plug-in itself.</exception>
    function ReasonText: string;
  end;

  /// <summary>A stretch of a text.</summary>
  TTextSpan = record
    /// <summary>Position of its first character.</summary>
    First: Integer;
    /// <summary>Position just after its last character.</summary>
    After: Integer;
  end;

  /// <summary>
  /// Source-level scanner that detects unreachable code following unconditional control-flow terminators.
  /// </summary>
  TUnreachableCodeScanner = class
  private
    /// <summary>List of detected unreachable code items.</summary>
    FItems: TList<TUnreachableCodeItem>;
    /// <summary>The symbols every unit starts with: the compiler's predefined ones for the target plus the project's.</summary>
    FDefines: TStringList;
    /// <summary>The symbols defined at the scan position: <c>$DEFINE</c> and <c>$UNDEF</c> of the unit change them.</summary>
    FUnitDefines: TStringList;
    /// <summary>The symbols not known at the scan position: a block that cannot be judged may have changed them.</summary>
    FUnsettledDefines: TStringList;
    /// <summary>Routine and method names the unit being scanned declares itself; a call to its own Abort or Halt is not the System one.</summary>
    FOwnRoutines: TStringList;
    /// <summary>Routine and method names of the whole project: an inherited Abort declared in another unit returns too.</summary>
    FProjectRoutines: TStringList;
    /// <summary>Position of the first method body header in the unit being scanned; 0 when it has none.</summary>
    FFirstMethodPos: Integer;
    /// <summary>True once the scan has passed a <c>with</c>: an unqualified Abort after it may be a method of its object.</summary>
    FWithSeen: Boolean;
    /// <summary>The comments and directives of the unit being scanned, for the walk backwards from a statement.</summary>
    FComments: TArray<TTextSpan>;
    /// <summary>Skips an <c>asm</c> block.</summary>
    /// <param name="Source">The unit text.</param>
    /// <param name="Pos">Position just after <c>asm</c>.</param>
    /// <returns>The position just after its <c>end</c>.</returns>
    function SkipAssembler( const Source: string; Pos: Integer ): Integer;
    /// <summary>Notes what a <c>$DEFINE</c> or <c>$UNDEF</c> does to its symbol.</summary>
    /// <param name="Name">The directive's name; any other directive does nothing.</param>
    /// <param name="Argument">Its argument.</param>
    /// <param name="Settled">True when the directive is compiled; False when that is not known, which leaves the symbol
    /// unsettled unless it was as the directive makes it already.</param>
    procedure ApplyDefine( const Name, Argument: string; Settled: Boolean );
    /// <summary>Judges the condition of a directive that opens a conditional block.</summary>
    /// <param name="Name">The directive's name.</param>
    /// <param name="Argument">Its argument.</param>
    /// <param name="Judgement">Receives the judgement; jgUnknown for <c>$IFOPT</c>, as compiler options are not known here.</param>
    /// <returns>False when the directive opens no block.</returns>
    function JudgeOpening( const Name, Argument: string; out Judgement: TJudgement ): Boolean;
    /// <summary>Handles the compiler directive starting at Pos while scanning active code.</summary>
    /// <param name="Source">The unit text.</param>
    /// <param name="Pos">Position of the directive's opening brace or parenthesis.</param>
    /// <returns>The position where scanning continues: after the directive, or after the inactive block it opens.</returns>
    function HandleDirective( const Source: string; Pos: Integer ): Integer;
    /// <summary>Judges the condition of an $IF or $ELSEIF, for the compiler of this IDE.</summary>
    /// <param name="Condition">The condition.</param>
    /// <returns>The judgement; jgUnknown when the defines and the compiler's version do not settle it, or when it asks for a
    /// symbol that is not settled.</returns>
    function Judge( const Condition: string ): TJudgement;
    /// <summary>Skips an inactive conditional block to its end, or to an active $ELSE / $ELSEIF branch.  After an $ELSEIF
    /// that cannot be judged no later branch is active either.</summary>
    /// <param name="Source">The unit text.</param>
    /// <param name="Pos">Position just after the directive that opened the inactive block.</param>
    /// <param name="AllowElse">True when an $ELSE or a true $ELSEIF at this level starts active code (False when the active branch has already run).</param>
    /// <param name="InBranch">Receives True when the position is in such a branch, False when it is after the block.</param>
    /// <returns>The position where scanning continues.</returns>
    function SkipInactiveBlock( const Source: string; Pos: Integer; AllowElse: Boolean; out InBranch: Boolean ): Integer;
    /// <summary>Skips every branch of a conditional block that cannot be judged, to its end.  The symbols its directives may
    /// change are not settled afterwards; what stands in a nested block that is plainly inactive changes none.</summary>
    /// <param name="Source">The unit text.</param>
    /// <param name="Pos">Position just after the directive that could not be judged.</param>
    /// <returns>The position after the block.</returns>
    function SkipUnjudgedBlock( const Source: string; Pos: Integer ): Integer;
    /// <summary>Checks the identifier at WordStart and, when it is an unconditional terminator followed by code, records that code.</summary>
    /// <param name="Source">The unit text.</param>
    /// <param name="WordStart">Position of the identifier.</param>
    /// <param name="WordEnd">Position just after the identifier.</param>
    /// <returns>The position where scanning continues.</returns>
    function CheckTerminator( const Source: string; WordStart, WordEnd: Integer ): Integer;
  public
    /// <summary>Creates a new scanner; until <see cref="SetTarget"/> is called it assumes Win64 and no project defines.</summary>
    constructor Create;
    /// <summary>Releases all owned resources.</summary>
    destructor Destroy; override;
    /// <summary>Discards all previously detected items and the names collected by <see cref="AddProjectSource"/>.</summary>
    procedure Clear;
    /// <summary>
    /// Collects the routine and method names a unit of the project declares, so that a call to one of them is not
    /// taken for a terminator in any unit.  Call it for every unit before scanning the first.
    /// </summary>
    /// <param name="Source">The unit text.</param>
    procedure AddProjectSource( const Source: string );
    /// <summary>Sets the conditional symbols the scan honours: the compiler's predefined symbols for Platform plus the project's own.</summary>
    /// <param name="Platform">Target platform name, "Win32" or "Win64".</param>
    /// <param name="ProjectDefines">The project's conditional defines, separated by semicolons.</param>
    procedure SetTarget( const Platform, ProjectDefines: string );
    /// <summary>Scans the supplied source text for unreachable code in its implementation section (the whole text for a program or library).</summary>
    /// <param name="Source">The unit text.</param>
    /// <param name="FileName">Full path of the unit, for reporting.</param>
    /// <param name="UnitName">Unit name, for reporting.</param>
    procedure ScanSource( const Source, FileName, UnitName: string );
    /// <summary>Returns a snapshot of all detected unreachable code items.</summary>
    /// <returns>The items in detection order.</returns>
    function GetItems: TArray<TUnreachableCodeItem>;
  end;

implementation

uses
  System.Character, System.StrUtils, DelphiPreproc, DirectiveRules, TextDecoding, System.IOUtils;

const
  /// <summary>Control-flow terminators, lower case, with the reason each reports.</summary>
  Terminators       : array[ 0..5 ] of record
    Keyword: string;
    Reason: TUnreachableReason;
  end               = (
    ( Keyword: 'exit'; Reason: urAfterExit ),
    ( Keyword: 'raise'; Reason: urAfterRaise ),
    ( Keyword: 'break'; Reason: urAfterBreak ),
    ( Keyword: 'continue'; Reason: urAfterContinue ),
    ( Keyword: 'halt'; Reason: urAfterHalt ),
    ( Keyword: 'abort'; Reason: urAfterAbort )
    );

{ Lexical helpers }

/// <summary>True for a character that can start an identifier.</summary>
/// <param name="C">The character.</param>
/// <returns>True for a letter or underscore.</returns>
function IsIdentStart( C: Char ): Boolean;
begin
  Result            := CharInSet( C, [ 'A'..'Z', 'a'..'z', '_' ] ) or ( ( Ord( C ) >= 128 ) and C.IsLetter );
end;

/// <summary>True for a character that can continue an identifier.</summary>
/// <param name="C">The character.</param>
/// <returns>True for a letter, digit or underscore.</returns>
function IsIdentChar( C: Char ): Boolean;
begin
  Result            := CharInSet( C, [ 'A'..'Z', 'a'..'z', '0'..'9', '_' ] ) or ( ( Ord( C ) >= 128 ) and C.IsLetterOrDigit );
end;

/// <summary>True when a brace or parenthesis-star comment starting at Pos is a compiler directive.</summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position of the opening character.</param>
/// <returns>True for "{$" and "(*$".</returns>
function IsDirectiveAt( const Source: string; Pos: Integer ): Boolean;
begin
  var iLen          := Length( Source );
  Result            := ( ( Source[ Pos ] = '{' ) and ( Pos < iLen ) and ( Source[ Pos + 1 ] = '$' ) ) or
    ( ( Source[ Pos ] = '(' ) and ( Pos + 2 <= iLen ) and ( Source[ Pos + 1 ] = '*' ) and ( Source[ Pos + 2 ] = '$' ) );
end;

/// <summary>True when a comment (or directive) starts at Pos.</summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position to test.</param>
/// <returns>True for "{", "(*" and "//".</returns>
function IsCommentStart( const Source: string; Pos: Integer ): Boolean;
begin
  var iLen          := Length( Source );
  Result            := ( Source[ Pos ] = '{' ) or
    ( ( Pos < iLen ) and ( Source[ Pos ] = '(' ) and ( Source[ Pos + 1 ] = '*' ) ) or
    ( ( Pos < iLen ) and ( Source[ Pos ] = '/' ) and ( Source[ Pos + 1 ] = '/' ) );
end;

/// <summary>Returns the position just after the comment or directive starting at Pos.</summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position of "{", "(*" or "//".</param>
/// <returns>The position after it; past the end of the text when it is unterminated.</returns>
function SkipComment( const Source: string; Pos: Integer ): Integer;
begin
  var iLen          := Length( Source );
  if Source[ Pos ] = '{' then
  begin
    Result          := Pos + 1;
    while ( Result <= iLen ) and ( Source[ Result ] <> '}' ) do
      Inc( Result );
    Inc( Result );
  end
  else if Source[ Pos ] = '(' then
  begin
    Result          := Pos + 2;
    while ( Result < iLen ) and not ( ( Source[ Result ] = '*' ) and ( Source[ Result + 1 ] = ')' ) ) do
      Inc( Result );
    Inc( Result, 2 );
  end
  else
  begin
    Result          := Pos + 2;
    while ( Result <= iLen ) and not CharInSet( Source[ Result ], [ #10, #13 ] ) do
      Inc( Result );
  end;
end;

/// <summary>Splits the directive at Pos into its upper-case name and its argument text.</summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position of the directive's opening "{" or "(".</param>
/// <param name="Name">Receives the directive name, upper case (IFDEF, ENDIF, ...).</param>
/// <param name="Argument">Receives the trimmed text after the name.</param>
/// <returns>The position just after the directive.</returns>
function ReadDirective( const Source: string; Pos: Integer; out Name, Argument: string ): Integer;
begin
  Result            := SkipComment( Source, Pos );

  var iBodyStart    := Pos + 2; // after "{$"
  var iBodyEnd      := Result - 2; // before "}"
  if Source[ Pos ] = '(' then
  begin
    iBodyStart      := Pos + 3; // after "(*$"
    iBodyEnd        := Result - 3; // before "*)"
  end;

  var sBody         := Copy( Source, iBodyStart, iBodyEnd - iBodyStart + 1 );
  Name              := LeadingIdentifier( sBody );
  Argument          := Trim( Copy( sBody, Length( Name ) + 1, MaxInt ) );
  Name              := UpperCase( Name );
end;

/// <summary>Returns the position of the first character after whitespace and comments (directives are NOT skipped).</summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Starting position.</param>
/// <returns>The position of the next code character or directive; past the end of the text at its end.</returns>
function SkipBlanksAndComments( const Source: string; Pos: Integer ): Integer;
begin
  var iLen          := Length( Source );
  Result            := Pos;
  while Result <= iLen do
  begin
    if CharInSet( Source[ Result ], [ ' ', #9, #10, #13 ] ) then
      Inc( Result )
    else if IsCommentStart( Source, Result ) and not IsDirectiveAt( Source, Result ) then
      Result        := SkipComment( Source, Result )
    else
      Break;
  end;
end;

/// <summary>Returns the word (identifier) starting at Pos, or '' when none starts there.</summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position to read from.</param>
/// <returns>The identifier text.</returns>
function WordAt( const Source: string; Pos: Integer ): string;
begin
  Result            := '';
  if ( Pos > Length( Source ) ) or not IsIdentStart( Source[ Pos ] ) then
    Exit;
  var i             := Pos;
  while ( i <= Length( Source ) ) and IsIdentChar( Source[ i ] ) do
    Inc( i );
  Result            := Copy( Source, Pos, i - Pos );
end;

/// <summary>True when Word ends a statement list (end, else, until, except, finally, finalization).</summary>
/// <param name="Word">The identifier.</param>
/// <returns>True for a block-closing keyword.</returns>
function IsBlockEndWord( const Word: string ): Boolean;
begin
  Result            := SameText( Word, 'end' ) or SameText( Word, 'else' ) or SameText( Word, 'until' ) or
    SameText( Word, 'except' ) or SameText( Word, 'finally' ) or SameText( Word, 'finalization' );
end;

/// <summary>
/// Finds the end of the statement that starts at Pos: the semicolon at bracket depth 0, skipping
/// strings, comments and directives.
/// </summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position just after the terminator keyword.</param>
/// <returns>The position of the semicolon, or 0 when the statement is instead closed by a block keyword (end, else, ...) or the text ends.</returns>
function FindStatementEnd( const Source: string; Pos: Integer ): Integer;
begin
  var iLen          := Length( Source );
  var iDepth        := 0;
  var i             := Pos;
  while i <= iLen do
  begin
    var C           := Source[ i ];
    if C = '''' then
      i             := SkipStringLiteral( Source, i )
    else if IsCommentStart( Source, i ) then
      i             := SkipComment( Source, i )
    else if CharInSet( C, [ '(', '[' ] ) then
    begin
      Inc( iDepth );
      Inc( i );
    end
    else if CharInSet( C, [ ')', ']' ] ) then
    begin
      Dec( iDepth );
      Inc( i );
    end
    else if ( C = ';' ) and ( iDepth <= 0 ) then
      Exit( i )
    else if IsIdentStart( C ) then
    begin
      var sWord     := WordAt( Source, i );
      if ( iDepth <= 0 ) and IsBlockEndWord( sWord ) then
        Exit( 0 ); // "begin Exit end" - nothing follows inside this block
      Inc( i, Length( sWord ) );
    end
    else
      Inc( i );
  end;
  Result            := 0;
end;

/// <summary>
/// True when the text at Pos is a case label or statement label: a list of constants, ranges,
/// qualified names and character literals up to a ":" that is not ":=".
/// </summary>
/// <param name="Source">The text.</param>
/// <param name="Pos">Position of the first code character after the terminator's statement.</param>
/// <returns>True for "tkB, tkC:", "'a'..'z':", "TKind.B:", "-1:", "Lbl:".</returns>
function IsLabelAt( const Source: string; Pos: Integer ): Boolean;
begin
  Result            := False;
  var iLen          := Length( Source );
  var i             := Pos;
  // "var I: Integer := 5;", "case X of 1: ...": the colon belongs to a statement
  if MatchText( WordAt( Source, Pos ), [ 'var', 'const', 'case', 'for', 'if', 'while', 'with' ] ) then
    Exit;
  while ( i <= iLen ) and ( i - Pos < 1000 ) do
  begin
    var C           := Source[ i ];
    if C = '''' then
      i             := SkipStringLiteral( Source, i )
    else if IsCommentStart( Source, i ) then
      i             := SkipComment( Source, i )
    else if C = ':' then
      Exit( ( i = iLen ) or ( Source[ i + 1 ] <> '=' ) )
    else if IsIdentChar( C ) or CharInSet( C, [ '.', ',', ' ', #9, #10, #13, '+', '-', '#', '$', '%' ] ) then
      Inc( i )
    else
      Exit; // ";", "(", ":=" ... - a statement, not a label
  end;
end;

/// <summary>Finds the comments and compiler directives of a text.</summary>
/// <param name="Source">The text.</param>
/// <returns>Their places, in text order.</returns>
function CommentsOf( const Source: string ): TArray<TTextSpan>;
begin
  var oSpans        := TList<TTextSpan>.Create;
  try
    var i           := 1;
    while i <= Length( Source ) do
      if Source[ i ] = '''' then
        i           := SkipStringLiteral( Source, i )
      else if IsCommentStart( Source, i ) then
      begin
        var rSpan: TTextSpan;
        rSpan.First := i;
        i           := SkipComment( Source, i );
        rSpan.After := i;
        oSpans.Add( rSpan );
      end
      else
        Inc( i );
    Result          := oSpans.ToArray;
  finally
    oSpans.Free;
  end;
end;

/// <summary>Returns the position of the last code character before Pos, past blanks, line breaks and comments.</summary>
/// <param name="Source">The text.</param>
/// <param name="Comments">Its comments ( <see cref="CommentsOf"/> ).</param>
/// <param name="Pos">The position to walk back from.</param>
/// <returns>The position; 0 at the start of the text or when a compiler directive comes first: the text before a
/// directive may be another configuration's, which a backward walk cannot tell apart from active code.</returns>
function PrevCodePos( const Source: string; const Comments: TArray<TTextSpan>; Pos: Integer ): Integer;
begin
  Result            := Pos - 1;
  // The number of comments that start before Pos: only the last of those can hold the character looked at
  var iBefore       := 0;
  var iEnd          := Length( Comments );
  while iBefore < iEnd do
  begin
    var iMiddle     := ( iBefore + iEnd ) div 2;
    if Comments[ iMiddle ].First < Pos then
      iBefore       := iMiddle + 1
    else
      iEnd          := iMiddle;
  end;

  while Result >= 1 do
    if ( iBefore > 0 ) and ( Result < Comments[ iBefore - 1 ].After ) and ( Result >= Comments[ iBefore - 1 ].First ) then
    begin
      if IsDirectiveAt( Source, Comments[ iBefore - 1 ].First ) then
        Exit( 0 );
      Result        := Comments[ iBefore - 1 ].First - 1;
      Dec( iBefore );
    end
    else if CharInSet( Source[ Result ], [ ' ', #9, #10, #13 ] ) then
      Dec( Result )
    else
      Exit;
  Result            := 0;
end;

/// <summary>
/// True when the word at Pos starts a statement that always runs once the one before it has ended: it follows a
/// semicolon or a word that opens a statement list.  After <c>then</c>, <c>else</c>, <c>do</c>, a label's colon or a
/// compiler directive it is conditional; after anything else ( a comma, a bracket, <c>=</c>, <c>@</c>, <c>.</c>,
/// <c>procedure</c> ) it is a name, not a statement.
/// </summary>
/// <param name="Source">The text.</param>
/// <param name="Comments">Its comments ( <see cref="CommentsOf"/> ).</param>
/// <param name="Pos">Position of the word.</param>
/// <returns>False when the word is no statement or may be skipped.</returns>
function IsUnconditionalStatement( const Source: string; const Comments: TArray<TTextSpan>; Pos: Integer ): Boolean;
begin
  var i             := PrevCodePos( Source, Comments, Pos );
  if i = 0 then
    Exit( False );
  if Source[ i ] = ';' then
    Exit( True );
  if not IsIdentChar( Source[ i ] ) then
    Exit( False );

  var iEnd          := i;
  while ( i > 1 ) and IsIdentChar( Source[ i - 1 ] ) do
    Dec( i );
  var sPrev         := Copy( Source, i, iEnd - i + 1 );
  Result            := SameText( sPrev, 'begin' ) or SameText( sPrev, 'try' ) or SameText( sPrev, 'repeat' ) or
    SameText( sPrev, 'finally' ) or SameText( sPrev, 'except' ) or SameText( sPrev, 'initialization' ) or
    SameText( sPrev, 'finalization' );
end;

/// <summary>
/// Collects the names of the routines and methods Source declares (the last part of a qualified
/// header name), skipping strings and comments.
/// </summary>
/// <param name="Source">The unit text.</param>
/// <param name="Names">Receives the declared names; the list is not cleared.</param>
/// <returns>The position of the first method body header ( <c>procedure TFoo.Bar</c> ), or 0 when there is none.</returns>
function CollectRoutineNames( const Source: string; Names: TStrings ): Integer;
begin
  Result            := 0;
  var iLen          := Length( Source );
  var i             := 1;
  var bHeader       := False; // reading the name after procedure / function / constructor / destructor
  var sLastName     := '';
  while i <= iLen do
  begin
    var C           := Source[ i ];
    if C = '''' then
      i             := SkipStringLiteral( Source, i )
    else if IsCommentStart( Source, i ) then
      i             := SkipComment( Source, i )
    else if CharInSet( C, [ ' ', #9, #10, #13 ] ) then
      Inc( i )
    else if IsIdentStart( C ) then
    begin
      var sWord     := WordAt( Source, i );
      Inc( i, Length( sWord ) );
      if bHeader and ( sLastName = '' ) then
        sLastName   := sWord
      else
      begin
        // A second word with no dot between ends the heading: a directive ( procedure Foo stdcall; ), or the code of an
        // anonymous method ( procedure begin if X.Y then Exit; ), whose "begin" is listed but matches nothing.
        if sLastName <> '' then
          Names.Add( sLastName );
        sLastName   := '';
        bHeader     := SameText( sWord, 'procedure' ) or SameText( sWord, 'function' ) or
          SameText( sWord, 'constructor' ) or SameText( sWord, 'destructor' );
      end;
    end
    else if ( C = '.' ) and bHeader then
    begin
      if Result = 0 then
        Result      := i;
      sLastName     := ''; // TFoo.Abort: the name part follows
      Inc( i );
    end
    else
    begin
      if bHeader and ( C = '<' ) and ( Result = 0 ) then
        Result      := i; // TFoo<T>.Bar
      if bHeader and ( sLastName <> '' ) then
        Names.Add( sLastName );
      bHeader       := False;
      sLastName     := '';
      Inc( i );
    end;
  end;
end;

/// <summary>Returns the 1-based line number of Position in Source.</summary>
/// <param name="Source">The text.</param>
/// <param name="Position">1-based character position.</param>
/// <returns>The line number.</returns>
function GetLineNumber( const Source: string; Position: Integer ): Integer;
begin
  Result            := 1;
  for var i := 1 to Position - 1 do
  begin
    if i > Length( Source ) then
      Break;
    if Source[ i ] = #10 then
      Inc( Result )
    else if ( Source[ i ] = #13 ) and ( i < Length( Source ) ) and ( Source[ i + 1 ] <> #10 ) then
      Inc( Result );
  end;
end;

/// <summary>Returns up to 50 characters of the line starting at StartPos, for display.</summary>
/// <param name="Source">The text.</param>
/// <param name="StartPos">Position of the first character.</param>
/// <returns>The trimmed text, with "..." when it was cut short.</returns>
function GetCodePreview( const Source: string; StartPos: Integer ): string;
begin
  var iEnd          := StartPos;
  var iCount        := 0;
  while ( iEnd <= Length( Source ) ) and ( iCount < 50 ) and not CharInSet( Source[ iEnd ], [ #10, #13 ] ) do
  begin
    Inc( iEnd );
    Inc( iCount );
  end;

  // Truncated only when the 50-char cap was hit with more non-EOL content remaining.
  var bTruncated    := ( iCount >= 50 ) and ( iEnd <= Length( Source ) ) and not CharInSet( Source[ iEnd ], [ #10, #13 ] );

  Result            := Trim( Copy( Source, StartPos, iEnd - StartPos ) );
  if bTruncated then
    Result          := Result + '...';
end;

{ TUnreachableCodeItem }

function TUnreachableCodeItem.ReasonText: string;
begin
  case Reason of
    urAfterExit: Result := 'After Exit';
    urAfterRaise: Result := 'After Raise';
    urAfterBreak: Result := 'After Break';
    urAfterContinue: Result := 'After Continue';
    urAfterHalt: Result := 'After Halt';
    urAfterAbort: Result := 'After Abort';
  else
    raise EProgrammerNotFound.CreateFmt( 'TUnreachableCodeItem.ReasonText: unexpected reason %d', [ Ord( Reason ) ] );
  end;
  if MayBeMethod then
    Result          := Result + ' (?)';
end;

{ TUnreachableCodeScanner }

constructor TUnreachableCodeScanner.Create;
begin
  inherited Create;
  FItems            := TList<TUnreachableCodeItem>.Create;
  FOwnRoutines      := TStringList.Create;
  FOwnRoutines.CaseSensitive := False;
  FOwnRoutines.Sorted := True;
  FOwnRoutines.Duplicates := dupIgnore;
  FProjectRoutines  := TStringList.Create;
  FProjectRoutines.CaseSensitive := False;
  FProjectRoutines.Sorted := True;
  FProjectRoutines.Duplicates := dupIgnore;
  FDefines          := TStringList.Create;
  FDefines.CaseSensitive := False;
  FDefines.Sorted   := True;
  FDefines.Duplicates := dupIgnore;
  FUnitDefines      := TStringList.Create( dupIgnore, True, False );
  FUnsettledDefines := TStringList.Create( dupIgnore, True, False );
  SetTarget( 'Win64', '' );
end;

destructor TUnreachableCodeScanner.Destroy;
begin
  FUnsettledDefines.Free;
  FUnitDefines.Free;
  FDefines.Free;
  FProjectRoutines.Free;
  FOwnRoutines.Free;
  FItems.Free;
  inherited Destroy;
end;

procedure TUnreachableCodeScanner.Clear;
begin
  FItems.Clear;
  FProjectRoutines.Clear;
end;

procedure TUnreachableCodeScanner.AddProjectSource( const Source: string );
begin
  CollectRoutineNames( Source, FProjectRoutines );
end;

procedure TUnreachableCodeScanner.SetTarget( const Platform, ProjectDefines: string );
begin
  FDefines.Clear;
  FDefines.AddStrings( PredefinedSymbols( Platform ) );
  for var sDefine in ProjectDefines.Split( [ ';' ] ) do
    if ( Trim( sDefine ) <> '' ) and ( Pos( '$(', sDefine ) = 0 ) then // an unexpanded $(DCC_Define) is no symbol
      FDefines.Add( Trim( sDefine ) );
end;

procedure TUnreachableCodeScanner.ApplyDefine( const Name, Argument: string; Settled: Boolean );
begin
  if ( Name <> 'DEFINE' ) and ( Name <> 'UNDEF' ) then
    Exit;
  var sSymbol       := LeadingIdentifier( Argument );
  var iDefine       := FUnitDefines.IndexOf( sSymbol );
  if not Settled then
  begin
    if ( iDefine >= 0 ) <> ( Name = 'DEFINE' ) then
      FUnsettledDefines.Add( sSymbol );
    Exit;
  end;

  var iUnsettled    := FUnsettledDefines.IndexOf( sSymbol );
  if iUnsettled >= 0 then
    FUnsettledDefines.Delete( iUnsettled );
  if Name = 'DEFINE' then
    FUnitDefines.Add( sSymbol )
  else if iDefine >= 0 then
    FUnitDefines.Delete( iDefine );
end;

function TUnreachableCodeScanner.Judge( const Condition: string ): TJudgement;
begin
  var bUnsettled    := False;
  Result            := JudgeDefinedCondition( Condition,
    function( const AName: string ): Boolean
    begin
      bUnsettled    := bUnsettled or ( FUnsettledDefines.IndexOf( AName ) >= 0 );
      Result        := FUnitDefines.IndexOf( AName ) >= 0;
    end, True );
  if bUnsettled then
    Result          := jgUnknown;
end;

function TUnreachableCodeScanner.JudgeOpening( const Name, Argument: string; out Judgement: TJudgement ): Boolean;
begin
  Result            := True;
  Judgement         := jgUnknown;
  if ( Name = 'IFDEF' ) or ( Name = 'IFNDEF' ) then
  begin
    var sSymbol     := LeadingIdentifier( Argument );
    if FUnsettledDefines.IndexOf( sSymbol ) >= 0 then
      Exit;
    if ( FUnitDefines.IndexOf( sSymbol ) >= 0 ) = ( Name = 'IFDEF' ) then
      Judgement     := jgTrue
    else
      Judgement     := jgFalse;
  end
  else if Name = 'IF' then
    Judgement       := Judge( Argument )
  else
    Result          := Name = 'IFOPT';
end;

function TUnreachableCodeScanner.SkipUnjudgedBlock( const Source: string; Pos: Integer ): Integer;
begin
  var iLevel        := 1; // the block itself, and the nested ones a compiled branch of which is being read
  Result            := Pos;
  while Result <= Length( Source ) do
    if Source[ Result ] = '''' then
      Result        := SkipStringLiteral( Source, Result )
    else if IsDirectiveAt( Source, Result ) then
    begin
      var sName, sArg: string;
      Result        := ReadDirective( Source, Result, sName, sArg );
      var eJudgement: TJudgement;
      var bInBranch: Boolean;
      if ( sName = 'ENDIF' ) or ( sName = 'IFEND' ) then
      begin
        Dec( iLevel );
        if iLevel = 0 then
          Exit;
      end
      else if JudgeOpening( sName, sArg, eJudgement ) then
        case eJudgement of
          jgTrue: Inc( iLevel );
          jgFalse:
            begin
              Result := SkipInactiveBlock( Source, Result, True, bInBranch );
              if bInBranch then
                Inc( iLevel );
            end;
        else
          Result    := SkipUnjudgedBlock( Source, Result );
        end
      else if ( sName = 'ELSE' ) or ( sName = 'ELSEIF' ) then
      begin
        if iLevel > 1 then // of a nested block whose compiled branch has been read
        begin
          Result    := SkipInactiveBlock( Source, Result, False, bInBranch );
          Dec( iLevel );
        end;
      end
      else
        ApplyDefine( sName, sArg, False );
    end
    else if IsCommentStart( Source, Result ) then
      Result        := SkipComment( Source, Result )
    else
      Inc( Result );
end;

function TUnreachableCodeScanner.SkipInactiveBlock( const Source: string; Pos: Integer; AllowElse: Boolean; out InBranch: Boolean ): Integer;
begin
  InBranch          := False;
  var iLen          := Length( Source );
  var iLevel        := 1;
  Result            := Pos;
  while Result <= iLen do
  begin
    var C           := Source[ Result ];
    if C = '''' then
      Result        := SkipStringLiteral( Source, Result )
    else if IsCommentStart( Source, Result ) then
    begin
      if not IsDirectiveAt( Source, Result ) then
      begin
        Result      := SkipComment( Source, Result );
        Continue;
      end;

      var sName, sArg: string;
      var iAfter    := ReadDirective( Source, Result, sName, sArg );
      Result        := iAfter;

      // ENDIF / IFEND are tested by exact name before any IF: "IFEND" starts with "IF" and used to
      // count as a new nested block, so the inactive block never closed.
      if ( sName = 'ENDIF' ) or ( sName = 'IFEND' ) then
      begin
        Dec( iLevel );
        if iLevel = 0 then
          Exit;
      end
      else if ( sName = 'IF' ) or ( sName = 'IFDEF' ) or ( sName = 'IFNDEF' ) or ( sName = 'IFOPT' ) then
        Inc( iLevel )
      else if ( iLevel = 1 ) and AllowElse and ( ( sName = 'ELSE' ) or ( sName = 'ELSEIF' ) ) then
      begin
        var eJudgement := jgTrue;
        if sName = 'ELSEIF' then
          eJudgement := Judge( sArg );
        case eJudgement of
          jgTrue:
            begin
              InBranch := True;
              Exit;
            end;
          jgUnknown: Exit( SkipUnjudgedBlock( Source, Result ) ); // it may be the branch the compiler takes, and then none after it is
          // jgFalse: the search for the end goes on
        end;
      end;
    end
    else
      Inc( Result );
  end;
end;

function TUnreachableCodeScanner.HandleDirective( const Source: string; Pos: Integer ): Integer;
begin
  var sName, sArg: string;
  Result            := ReadDirective( Source, Pos, sName, sArg );

  var bInBranch: Boolean; // either way the scan carries on where the skipping ends
  var eJudgement: TJudgement;
  if JudgeOpening( sName, sArg, eJudgement ) then
    case eJudgement of
      jgFalse: Result := SkipInactiveBlock( Source, Result, True, bInBranch );
      jgUnknown: Result := SkipUnjudgedBlock( Source, Result ); // its $ELSE too: which of them is compiled is not known
      // jgTrue: the branch is read
    end
  else if ( sName = 'ELSE' ) or ( sName = 'ELSEIF' ) then
    Result          := SkipInactiveBlock( Source, Result, False, bInBranch ) // the active branch has run: skip to the $ENDIF
  else
    ApplyDefine( sName, sArg, True );
  // ENDIF, IFEND and every other directive: carry on after it
end;

function TUnreachableCodeScanner.SkipAssembler( const Source: string; Pos: Integer ): Integer;
begin
  var iLen          := Length( Source );
  Result            := Pos;
  while Result <= iLen do
  begin
    var C           := Source[ Result ];
    if C = '''' then
      Result        := SkipStringLiteral( Source, Result )
    else if C = '"' then
    begin
      // the assembler's other string form: "'" is one character
      repeat
        Inc( Result );
      until ( Result > iLen ) or CharInSet( Source[ Result ], [ '"', #10, #13 ] );
      Inc( Result );
    end
    else if IsDirectiveAt( Source, Result ) then
      Result        := HandleDirective( Source, Result )
    else if IsCommentStart( Source, Result ) then
      Result        := SkipComment( Source, Result )
    else if ( C = '@' ) or IsIdentChar( C ) then
    begin
      // a whole word, with a label's @ marks: @@End is not the block's end
      var iStart    := Result;
      while ( Result <= iLen ) and ( ( Source[ Result ] = '@' ) or IsIdentChar( Source[ Result ] ) ) do
        Inc( Result );
      if SameText( Copy( Source, iStart, Result - iStart ), 'end' ) then
        Exit;
    end
    else
      Inc( Result );
  end;
end;

function TUnreachableCodeScanner.CheckTerminator( const Source: string; WordStart, WordEnd: Integer ): Integer;
begin
  Result            := WordEnd;
  var iLen          := Length( Source );
  var sWord         := LowerCase( Copy( Source, WordStart, WordEnd - WordStart ) );

  var iTerminator   := -1;
  for var j := Low( Terminators ) to High( Terminators ) do
    if Terminators[ j ].Keyword = sWord then
      iTerminator   := j;
  if iTerminator < 0 then
  begin
    FWithSeen       := FWithSeen or ( sWord = 'with' );
    Exit;
  end;

  if not IsUnconditionalStatement( Source, FComments, WordStart ) then
    Exit;

  // Raise is a keyword; the others are only names the compiler knows.
  if sWord <> 'raise' then
  begin
    // The unit or the project declares a routine or method of this name (procedure Abort; ...): an
    // unqualified call may well be that one, which returns.
    if ( FOwnRoutines.IndexOf( sWord ) >= 0 ) or ( FProjectRoutines.IndexOf( sWord ) >= 0 ) then
      Exit;

    // An assignment target (Continue := False) or a declaration (Break: Boolean; Break, Other: Integer)
    var iAfter      := SkipBlanksAndComments( Source, WordEnd );
    if ( iAfter > iLen ) or not CharInSet( Source[ iAfter ], [ ';', '(' ] ) then
      Exit;
  end;

  var iSemicolon    := FindStatementEnd( Source, WordEnd );
  if iSemicolon = 0 then
    Exit;
  Result            := iSemicolon + 1;

  var iNext         := SkipBlanksAndComments( Source, iSemicolon + 1 );
  if iNext > iLen then
    Exit;

  // A directive next means the following code belongs to another configuration's view of this
  // block ({$ENDIF}, {$ELSE}): reachable wherever the terminator is not compiled.
  if IsDirectiveAt( Source, iNext ) then
    Exit;

  if IsBlockEndWord( WordAt( Source, iNext ) ) then
    Exit;

  // The next case label (or a goto label) is reachable from elsewhere
  if IsLabelAt( Source, iNext ) then
    Exit;

  var rItem: TUnreachableCodeItem;
  rItem.FileName    := '';
  rItem.UnitName    := '';
  rItem.Line        := GetLineNumber( Source, iNext );
  rItem.Column      := 1;
  rItem.Reason      := Terminators[ iTerminator ].Reason;
  rItem.TerminatorLine := GetLineNumber( Source, WordStart );
  rItem.CodePreview := GetCodePreview( Source, iNext );
  rItem.MayBeMethod := ( Terminators[ iTerminator ].Reason in [ urAfterAbort, urAfterHalt ] ) and
    ( FWithSeen or ( ( FFirstMethodPos > 0 ) and ( WordStart > FFirstMethodPos ) ) );
  FItems.Add( rItem );
end;

procedure TUnreachableCodeScanner.ScanSource( const Source, FileName, UnitName: string );
begin
  var iFirstNew     := FItems.Count;
  FOwnRoutines.Clear;
  FFirstMethodPos   := CollectRoutineNames( Source, FOwnRoutines );
  FWithSeen         := False;
  FUnitDefines.Assign( FDefines );
  FUnsettledDefines.Clear;
  FComments         := CommentsOf( Source );
  var iLen          := Length( Source );
  var i             := 1;
  var bInCode       := False; // in the implementation section (or anywhere in a program / library)
  var bSawFirst     := False;

  while i <= iLen do
  begin
    var C           := Source[ i ];

    if C = '''' then
      i             := SkipStringLiteral( Source, i )
    else if IsCommentStart( Source, i ) then
    begin
      if IsDirectiveAt( Source, i ) then
        i           := HandleDirective( Source, i )
      else
        i           := SkipComment( Source, i );
    end
    else if ( C = '&' ) and ( i < iLen ) and IsIdentStart( Source[ i + 1 ] ) then
    begin
      // &-escaped identifier: never a keyword
      Inc( i );
      while ( i <= iLen ) and IsIdentChar( Source[ i ] ) do
        Inc( i );
    end
    else if IsIdentStart( C ) then
    begin
      var iStart    := i;
      while ( i <= iLen ) and IsIdentChar( Source[ i ] ) do
        Inc( i );

      if not bSawFirst then
      begin
        // a unit's code starts at "implementation"; a program's or library's at once
        bSawFirst   := True;
        bInCode     := not SameText( Copy( Source, iStart, i - iStart ), 'unit' );
      end
      else if not bInCode then
        bInCode     := SameText( Copy( Source, iStart, i - iStart ), 'implementation' )
      else if SameText( Copy( Source, iStart, i - iStart ), 'asm' ) then
        i           := SkipAssembler( Source, i )
      else
        i           := CheckTerminator( Source, iStart, i );
    end
    else if CharInSet( C, [ '0'..'9', '$', '#', '%' ] ) then
    begin
      // a number or character code: its letters ($FF, 1E5) are not identifiers
      Inc( i );
      while ( i <= iLen ) and IsIdentChar( Source[ i ] ) do
        Inc( i );
    end
    else
      Inc( i );
  end;

  for var j := iFirstNew to FItems.Count - 1 do
  begin
    var rItem       := FItems[ j ];
    rItem.FileName  := FileName;
    rItem.UnitName  := UnitName;
    FItems[ j ]     := rItem;
  end;
end;

function TUnreachableCodeScanner.GetItems: TArray<TUnreachableCodeItem>;
begin
  Result            := FItems.ToArray;
end;

end.

