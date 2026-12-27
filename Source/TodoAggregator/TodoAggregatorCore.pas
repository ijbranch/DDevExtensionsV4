{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TodoAggregatorCore;

/// <summary>
/// Pure core of the TODO/FIXME Aggregator: recognising a tagged comment and collecting every
/// one in a unit's source.  No ToolsAPI and no VCL, so it is unit-testable outside the IDE; the
/// plugin unit decides where the source comes from.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

const
  /// <summary>The tags looked for when none are configured, comma-separated.</summary>
  DefaultTodoPatterns = 'TODO,FIXME,HACK,BUG,NOTE,XXX';

type
  /// <summary>
  /// Single hit produced by the TODO scanner: source location, category (TODO, FIXME, ...),
  /// optional priority and the comment body text.
  /// </summary>
  TTodoItem = record
    /// <summary>Full path to the source file containing the comment.</summary>
    FileName: string;
    /// <summary>Unit name (file name without extension).</summary>
    UnitName: string;
    /// <summary>1-based line number of the comment.</summary>
    Line: Integer;
    /// <summary>
    /// 1-based column where the comment starts ( for a tag on a later line of a block comment, where the tag starts ),
    /// counted as TToken.Column counts it: UTF-8 bytes, a tab counting 1.  Used to place the caret.
    /// </summary>
    Column: Integer;
    /// <summary>Matched category keyword (e.g. TODO, FIXME, HACK, BUG, NOTE, XXX).</summary>
    Category: string;
    /// <summary>Parsed priority text: High, Normal or Low (defaults to Normal).</summary>
    Priority: string;
    /// <summary>Comment body text after the category and optional priority/colon, on one line.</summary>
    Text: string;
  end;

  /// <summary>
  /// Lexer-driven scanner that walks the comment tokens of a Delphi source and extracts the
  /// items matching the configured pattern list.
  /// </summary>
  TTodoScanner = class
  private
    /// <summary>Active list of category keywords to recognise.</summary>
    FPatterns: TStringList;
    /// <summary>Finds the next line of a comment that opens with a tag, so starts a note of its own.</summary>
    /// <param name="CommentText">Text of the comment without delimiters.</param>
    /// <param name="FromPos">Position to search from; the line it lies on is not considered.</param>
    /// <returns>The 1-based position where that line starts; 0 when there is none.</returns>
    function NextTaggedLine( const CommentText: string; FromPos: Integer ): Integer;
  public
    /// <summary>Creates the scanner with the default pattern list (TODO, FIXME, HACK, BUG, NOTE, XXX).</summary>
    constructor Create;
    /// <summary>Releases the pattern list.</summary>
    destructor Destroy; override;
    /// <summary>Replaces the active patterns from a comma-separated string; one named twice counts once.</summary>
    /// <param name="PatternList">Comma-separated list of keywords; with none in it the default list is used.</param>
    procedure SetPatterns( const PatternList: string );
    /// <summary>Parses one comment body for the first configured tag and an optional priority.  A tag
    /// is a whole word written in capitals, opening the comment, or followed by a colon or a
    /// priority ( "TODO fix", "todo: fix", "Fixme(high)" ); a word in prose ( "a bug in" ) is not.  The form of the
    /// IDE's To-Do List ( "TODO 1 -oIan -cUI : fix" ) is read too: its owner and category are added to the text, and so is a
    /// bracket that is no priority ( "TODO(ann)" ).</summary>
    /// <param name="CommentText">Text of the comment without delimiters.</param>
    /// <param name="Category">Receives the matched keyword in its configured case.</param>
    /// <param name="Priority">Receives the parsed priority (High, Normal or Low).</param>
    /// <param name="Text">Receives the remainder of the comment, its line breaks and runs of blanks made single blanks.</param>
    /// <returns>True if a pattern was recognised; False otherwise.</returns>
    function ParseTodoComment( const CommentText: string; out Category, Priority, Text: string ): Boolean; overload;
    /// <summary>As <see cref="ParseTodoComment"/>, also giving where the tag starts.</summary>
    /// <param name="CommentText">Text of the comment without delimiters.</param>
    /// <param name="Category">Receives the matched keyword in its configured case.</param>
    /// <param name="Priority">Receives the parsed priority (High, Normal or Low).</param>
    /// <param name="Text">Receives the remainder of the comment, its line breaks and runs of blanks made single blanks.</param>
    /// <param name="TagPos">Receives the 1-based position of the tag in CommentText; 0 when none.</param>
    /// <returns>True if a pattern was recognised; False otherwise.</returns>
    function ParseTodoComment( const CommentText: string; out Category, Priority, Text: string;
      out TagPos: Integer ): Boolean; overload;
    /// <summary>The configured patterns, in their configured case and order.</summary>
    /// <returns>One entry per pattern.</returns>
    function PatternNames: TArray<string>;
    /// <summary>Collects the tagged comments of one unit's source.  A block comment gives one item for its first tag and
    /// one for each later line that opens with a tag; a tag inside a sentence stays part of the note it is in.</summary>
    /// <param name="Content">The unit's text as UTF-8 without a BOM.</param>
    /// <param name="FileName">The unit's file, recorded in each item.</param>
    /// <returns>The items in source order; empty when there are none.</returns>
    function ScanSource( const Content: UTF8String; const FileName: string ): TArray<TTodoItem>;
  end;

implementation

uses
  System.Character, DelphiLexer;

{ TTodoScanner }

constructor TTodoScanner.Create;
begin

  inherited Create;
  FPatterns         := TStringList.Create;
  FPatterns.CaseSensitive := False;
  SetPatterns( DefaultTodoPatterns );

end;

destructor TTodoScanner.Destroy;
begin

  FPatterns.Free;
  inherited Destroy;

end;

procedure TTodoScanner.SetPatterns( const PatternList: string );
var
  I                 : Integer;
  SL                : TStringList;
begin

  FPatterns.Clear;
  SL                := TStringList.Create;

  try
    SL.Delimiter    := ',';
    SL.StrictDelimiter := True;
    SL.DelimitedText := PatternList;

    for I := 0 to SL.Count - 1 do
    begin
      var sPattern  := Trim( SL[ I ] );
      if ( sPattern <> '' ) and ( FPatterns.IndexOf( sPattern ) < 0 ) then
        FPatterns.Add( sPattern );
    end;
  finally
    SL.Free;
  end;
  if FPatterns.Count = 0 then
    SetPatterns( DefaultTodoPatterns );

end;

function TTodoScanner.PatternNames: TArray<string>;
begin
  Result            := FPatterns.ToStringArray;
end;

function TTodoScanner.ParseTodoComment( const CommentText: string; out Category, Priority, Text: string ): Boolean;
var
  iTagPos           : Integer;
begin
  Result            := ParseTodoComment( CommentText, Category, Priority, Text, iTagPos );
end;

const
  /// <summary>What may stand before a tag that opens a comment or a line: blanks, comment decoration
  /// ( "/// todo", "//- todo", "// @todo" ) and a date or number ( "// 2026-11 fixme" ).</summary>
  LeadInChars       = [ ' ', #9, #13, #10, '/', '@', '-', '*', '#', '!', '~', '=', '>', '<', '.', ':', ';', ',', '+',
    '0'..'9' ];

/// <summary>True for a character that can be part of a tag word.</summary>
/// <param name="AChar">The character.</param>
/// <returns>True for an ASCII letter, a digit or an underscore.</returns>
function IsWordChar( AChar: Char ): Boolean;
begin
  Result            := CharInSet( AChar, [ 'A'..'Z', 'a'..'z', '0'..'9', '_' ] );
end;

function TTodoScanner.NextTaggedLine( const CommentText: string; FromPos: Integer ): Integer;
begin
  var iLen          := Length( CommentText );
  var iPos          := FromPos;
  while iPos <= iLen do
  begin
    while ( iPos <= iLen ) and ( not CharInSet( CommentText[ iPos ], [ #10, #13 ] ) ) do
      Inc( iPos );
    while ( iPos <= iLen ) and CharInSet( CommentText[ iPos ], [ #10, #13 ] ) do
      Inc( iPos );
    Result          := iPos;

    while ( iPos <= iLen ) and CharInSet( CommentText[ iPos ], LeadInChars - [ #10, #13 ] ) do
      Inc( iPos );
    for var sPattern in FPatterns do
    begin
      var iAfter    := iPos + Length( sPattern );
      if ( not SameText( Copy( CommentText, iPos, Length( sPattern ) ), sPattern ) ) or
        ( ( iAfter <= iLen ) and IsWordChar( CommentText[ iAfter ] ) ) then
        Continue;
      { Capitals, a colon or a priority: a sentence can wrap so that a line starts with "note". }
      if Copy( CommentText, iPos, Length( sPattern ) ) = UpperCase( sPattern ) then
        Exit;
      while ( iAfter <= iLen ) and CharInSet( CommentText[ iAfter ], [ ' ', #9 ] ) do
        Inc( iAfter );
      if ( iAfter <= iLen ) and CharInSet( CommentText[ iAfter ], [ ':', '(' ] ) then
        Exit;
    end;
  end;
  Result            := 0;
end;

/// <summary>Reads what the IDE's To-Do List puts between a tag and its colon: <c>1 -oIan -cUI :</c>, each part
/// optional.</summary>
/// <param name="ACommentText">Text of the comment without delimiters.</param>
/// <param name="APos">The position after the tag; receives the one after the colon.  Unchanged when it is another form.</param>
/// <param name="APriority">Receives High for 1, Low for 3 and up, Normal for 0 and 2; unchanged without a number.</param>
/// <param name="AAttributes">Receives the owner and category, as " ( owner Ian, category UI )"; empty without them.</param>
procedure ReadIdeToDoAttributes( const ACommentText: string; var APos: Integer; var APriority: string; out AAttributes: string );
begin
  AAttributes       := '';
  var iColon        := APos;
  while ( iColon <= Length( ACommentText ) ) and not CharInSet( ACommentText[ iColon ], [ ':', #10, #13 ] ) do
    Inc( iColon );
  if ( iColon > Length( ACommentText ) ) or ( ACommentText[ iColon ] <> ':' ) then
    Exit;

  var sPriority     := '';
  var sNames        := '';
  for var sPart in Copy( ACommentText, APos, iColon - APos ).Replace( #9, ' ' ).Split( [ ' ' ], TStringSplitOptions.ExcludeEmpty ) do
    if sPart.StartsWith( '-o', True ) then
      sNames        := sNames + ', owner ' + sPart.Substring( 2 )
    else if sPart.StartsWith( '-c', True ) then
      sNames        := sNames + ', category ' + sPart.Substring( 2 )
    else if sNames <> '' then
      sNames        := sNames + ' ' + sPart // a name of more than one word
    else if ( sPriority = '' ) and CharInSet( sPart[ 1 ], [ '0'..'9' ] ) and ( StrToIntDef( sPart, -1 ) >= 0 ) then
      sPriority     := sPart
    else
      Exit; // a sentence

  if sPriority <> '' then
    case StrToInt( sPriority ) of
      1: APriority  := 'High';
      0, 2: APriority := 'Normal';
    else
      APriority     := 'Low';
    end;
  if sNames <> '' then
    AAttributes     := ' ( ' + sNames.Substring( 2 ) + ' )';
  APos              := iColon + 1;
end;

/// <summary>What a bracket after a tag adds to the note's text when it is no priority.</summary>
/// <param name="ABracket">The text between the brackets, trimmed.</param>
/// <returns><c> ( owner ann )</c> for a name, <c> ( see the wiki )</c> for anything else, empty for an empty bracket and
/// for the plural's in <c>BUG(s)</c>.</returns>
function BracketAttribute( const ABracket: string ): string;
begin
  if ( ABracket = '' ) or ( ABracket = 's' ) or ( ABracket = 'es' ) then
    Exit( '' );
  // "TODO(ann)" is a common form for the note's owner
  var bName         := ABracket[ 1 ].IsLetter;
  for var cChar in ABracket do
    bName           := bName and ( cChar.IsLetterOrDigit or CharInSet( cChar, [ '_', '-', '.' ] ) );
  if bName then
    Result          := ' ( owner ' + ABracket + ' )'
  else
    Result          := ' ( ' + ABracket + ' )';
end;

function TTodoScanner.ParseTodoComment( const CommentText: string;
  out Category, Priority, Text: string; out TagPos: Integer ): Boolean;

  { True when nothing but layout comes before the tag - no word of prose. }
  function OnlyLeadIn( AUpTo: Integer ): Boolean;
  begin
    for var K := 1 to AUpTo - 1 do
      if ( not CharInSet( CommentText[ K ], LeadInChars ) ) then
        Exit( False );
    Result          := True;
  end;

  { A tag counts when it is a whole word AND it is written in capitals, opens the comment ( after
    any lead-in ), or is followed by a colon or a priority - so "a bug in the parser" is prose. }
  function IsTagAt( APos: Integer; const APattern: string ): Boolean;
  var
    iAfter          : Integer;
  begin
    iAfter          := APos + Length( APattern );
    if ( APos > 1 ) and IsWordChar( CommentText[ APos - 1 ] ) then
      Exit( False );
    if ( iAfter <= Length( CommentText ) ) and IsWordChar( CommentText[ iAfter ] ) then
      Exit( False );

    if ( Copy( CommentText, APos, Length( APattern ) ) = UpperCase( APattern ) ) then
      Exit( True );
    if OnlyLeadIn( APos ) then
      Exit( True );
    while ( iAfter <= Length( CommentText ) ) and CharInSet( CommentText[ iAfter ], [ ' ', #9 ] ) do
      Inc( iAfter );
    Result          := ( iAfter <= Length( CommentText ) ) and CharInSet( CommentText[ iAfter ], [ ':', '(' ] );
  end;

var
  I, J              : Integer;
  sPattern          : string;
  sUpperComment     : string;
  iPos, iBestPos, iBestIndex: Integer;
  iPriorityStart, iPriorityEnd: Integer;
  sPriorityText     : string;
  sAttributes       : string;
begin
  Result            := False;
  TagPos            := 0;
  Category          := '';
  Priority          := 'Normal';
  Text              := '';
  sUpperComment     := UpperCase( CommentText );

  { The tag that comes first in the comment wins, whatever the order of the patterns, and every
    occurrence of a pattern is tried ( "BUGFIX ... BUG:" finds the second ). }
  iBestPos          := 0;
  iBestIndex        := -1;
  for I := 0 to FPatterns.Count - 1 do
  begin
    sPattern        := UpperCase( FPatterns[ I ] );
    if ( sPattern = '' ) then
      Continue;
    iPos            := Pos( sPattern, sUpperComment );
    while ( iPos > 0 ) and ( ( iBestIndex < 0 ) or ( iPos < iBestPos ) ) do
    begin
      if IsTagAt( iPos, sPattern ) then
      begin
        iBestPos    := iPos;
        iBestIndex  := I;
        Break;
      end;
      iPos          := Pos( sPattern, sUpperComment, iPos + 1 );
    end;
  end;
  if ( iBestIndex < 0 ) then
    Exit;

  Category          := FPatterns[ iBestIndex ]; // Use original case from patterns
  TagPos            := iBestPos;

  // Check for priority in parentheses: TODO(high): or FIXME(low):
  J                 := iBestPos + Length( Category );

  if ( J <= Length( CommentText ) ) and ( CommentText[ J ] = '(' ) then
  begin
    iPriorityStart  := J + 1;
    iPriorityEnd    := iPriorityStart;

    // To the bracket's own end: "TODO(see Foo(bar))"
    var iOpen       := 1;
    while iPriorityEnd <= Length( CommentText ) do
    begin
      if CommentText[ iPriorityEnd ] = '(' then
        Inc( iOpen )
      else if CommentText[ iPriorityEnd ] = ')' then
        Dec( iOpen );
      if iOpen = 0 then
        Break;
      Inc( iPriorityEnd );
    end;

    if ( iPriorityEnd <= Length( CommentText ) ) then
    begin
      sPriorityText := Trim( Copy( CommentText, iPriorityStart, iPriorityEnd - iPriorityStart ) );

      if SameText( sPriorityText, 'high' ) or SameText( sPriorityText, '!' ) or SameText( sPriorityText, '1' ) then
        Priority    := 'High'
      else if SameText( sPriorityText, 'low' ) or SameText( sPriorityText, '3' ) then
        Priority    := 'Low'
      else if SameText( sPriorityText, 'medium' ) or SameText( sPriorityText, 'normal' ) or SameText( sPriorityText, '2' ) then
        Priority    := 'Normal'
      else
        sAttributes := BracketAttribute( sPriorityText );

      J             := iPriorityEnd + 1;
    end;
  end
  else
    ReadIdeToDoAttributes( CommentText, J, Priority, sAttributes );

  // Skip colon and whitespace after category/priority
  while ( J <= Length( CommentText ) ) and ( CharInSet( CommentText[ J ], [ ':', ' ', #9 ] ) ) do
    Inc( J );

  // On one line: a row of the list and of the exported file is one
  Text              := string.Join( ' ', ( Copy( CommentText, J, MaxInt ) + sAttributes ).Split( [ ' ', #9, #13, #10 ],
    TStringSplitOptions.ExcludeEmpty ) );
  Result            := True;
end;

function TTodoScanner.ScanSource( const Content: UTF8String; const FileName: string ): TArray<TTodoItem>;
var
  Lexer             : TDelphiLexer;
  Token             : TToken;
  TodoList          : TList<TTodoItem>;
  TodoItem          : TTodoItem;
  Category, Priority, Text: string;
  iTagPos, iLines, iLineStart: Integer;
  sBody             : string;
begin
  var sUnitName     := ChangeFileExt( ExtractFileName( FileName ), '' );
  TodoList          := TList<TTodoItem>.Create;
  try
    Lexer           := TDelphiLexer.Create( FileName, Content );
    try
      while Lexer.NextToken( Token ) do
      begin
        if Token.Kind <> tkComment then
          Continue;
        sBody       := Token.GetCommentBody;
        { One pass per note: from its line to the next line that opens with a tag. }
        var iStart  := 1;
        while ( iStart > 0 ) and ParseTodoComment( Copy( sBody, iStart, MaxInt ), Category, Priority, Text, iTagPos ) do
        begin
          iTagPos   := iStart + iTagPos - 1;
          var iNext := NextTaggedLine( sBody, iTagPos );
          if iNext > 0 then
          begin
            var iPart: Integer;
            ParseTodoComment( Copy( sBody, iStart, iNext - iStart ), Category, Priority, Text, iPart );
          end;
          iStart    := iNext;

          { A tag on a later line of a block comment is reported on its own line, so navigation lands on
            it; the body starts on the comment's first line. }
          iLines    := 0;
          iLineStart := 0;
          for var K := 1 to iTagPos - 1 do
            if ( sBody[ K ] = #10 ) or ( ( sBody[ K ] = #13 ) and ( ( K = Length( sBody ) ) or ( sBody[ K + 1 ] <> #10 ) ) ) then
            begin
              Inc( iLines );
              iLineStart := K;
            end;
          TodoItem.FileName := FileName;
          TodoItem.UnitName := sUnitName;
          TodoItem.Line := Token.Line + 1 + iLines; // Token.Line is 0-based
          // The column is the lexer's kind on every line: the 1-based UTF-8 byte position, a tab counting 1.
          if iLines = 0 then
            TodoItem.Column := Token.Column
          else
            TodoItem.Column := 1 + Length( UTF8Encode( Copy( sBody, iLineStart + 1, iTagPos - iLineStart - 1 ) ) );
          TodoItem.Category := Category;
          TodoItem.Priority := Priority;
          TodoItem.Text := Text;
          TodoList.Add( TodoItem );
        end;
      end;
    finally
      Lexer.Free;
    end;
    Result          := TodoList.ToArray;
  finally
    TodoList.Free;
  end;
end;

end.

