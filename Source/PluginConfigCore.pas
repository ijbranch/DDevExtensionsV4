{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit PluginConfigCore;

/// <summary>
/// IDE-free helpers behind <c>PluginConfig</c>: crash-safe replacement of the settings file, quarantine of a
/// settings file that cannot be read, and the test for "this XML attribute carries a value".
/// </summary>

interface

uses
  System.SysUtils, System.Variants;

type
  /// <summary>Outcome of <see cref="LoadSettingsWithRetry"/>.</summary>
  TSettingsLoadOutcome = (
    /// <summary>The file was opened and parsed.</summary>
    sloLoaded,
    /// <summary>
    /// The file opened but its content could not be parsed (or it was empty) on every attempt: it is damaged,
    /// and may be moved aside.
    /// </summary>
    sloUnreadable,
    /// <summary>
    /// The file could not be opened on any attempt (locked by another process, access denied): its content is
    /// unknown and may be perfectly good, so it must be left where it is.
    /// </summary>
    sloLocked,
    /// <summary>
    /// The parser failed with an exception that does not mean damaged content ( a fault of ours, memory, COM not
    /// available ): the content may be perfectly good, so the file must be left where it is.  Not retried.
    /// </summary>
    sloFailed );

/// <summary>
/// True when an XML attribute or node value read through <c>SimpleXmlIntf</c> carries a value.  The wrapper
/// returns <c>''</c> (not <c>Null</c>) for a missing attribute, so <c>Value &lt;&gt; Null</c> is no test.
/// </summary>
/// <param name="Value">The value read.</param>
/// <returns>False for Null, Unassigned and the empty string; True otherwise.</returns>
function XmlValuePresent( const Value: Variant ): Boolean;

/// <summary>The name a settings file is moved to when it cannot be read: <c>&lt;file&gt;.corrupt-yyyymmdd-hhnnss</c>.</summary>
/// <param name="FileName">The settings file.</param>
/// <param name="Stamp">The time to put in the name.</param>
/// <returns>The quarantine name (not checked for existence).</returns>
function QuarantineFileName( const FileName: string; Stamp: TDateTime ): string;

/// <summary>
/// Moves an unreadable settings file aside, so the next save cannot overwrite it.  A name already taken gets
/// a <c>-1</c>, <c>-2</c>, ... suffix.
/// </summary>
/// <param name="FileName">The settings file.</param>
/// <param name="Stamp">The time to put in the name.</param>
/// <param name="NewName">Where the file now is (empty on failure).</param>
/// <returns>True when the file was moved; False when it could not be (it is then left where it was).</returns>
function QuarantineFile( const FileName: string; Stamp: TDateTime; out NewName: string ): Boolean;

/// <summary>
/// Opens and parses a settings file, retrying briefly (the other-bitness IDE may be saving it at that moment), and
/// tells a file that could not be opened apart from one that opened but would not parse.
/// </summary>
/// <param name="FileName">The settings file (it must exist).</param>
/// <param name="Parse">Parses the file; raises <c>EDOMParseError</c> or <c>EInOutError</c> when the content is
/// not valid, or <c>EStreamError</c> when the file could not be read after all ( tried again, like one that cannot be
/// opened ); any other exception gives <c>sloFailed</c>.  Called only once the file has been opened for reading
/// and found not empty.</param>
/// <param name="Attempts">How many times to try (at least 1).</param>
/// <param name="DelayMs">Pause between attempts, in milliseconds.</param>
/// <param name="LastError">Why the last attempt failed (empty on success).</param>
/// <returns>The outcome of the last attempt.</returns>
function LoadSettingsWithRetry( const FileName: string; const Parse: TProc<string>; Attempts: Integer;
  DelayMs: Cardinal; out LastError: string ): TSettingsLoadOutcome;

/// <summary>
/// Merges this IDE's settings document with the copy now on disk, so the 32-bit and 64-bit IDE, which share one
/// settings file, do not revert each other's changes.  A child of the root element ( a feature ) named in
/// <paramref name="Changed"/> comes from <paramref name="Ours"/>, less the settings in it that still are as in
/// <paramref name="Baseline"/> ( attributes and children alike ), which come from <paramref name="Disk"/>; a child absent
/// from the disk copy is ours; every other child comes from <paramref name="Disk"/>, and a child only the disk copy has is
/// kept, after ours.  The merge is done on
/// the text, so each child keeps its exact bytes; names are matched without regard to case, as
/// <c>IXmlChildNodes.FindNode</c> matches them.
/// </summary>
/// <param name="Ours">This IDE's whole document, as it would be saved.</param>
/// <param name="Disk">The document read from the settings file now.</param>
/// <param name="Changed">Names of the root's children this IDE changed since its last save.</param>
/// <param name="Baseline">This IDE's document as it was last loaded or saved; empty when unknown, and every changed child
/// is then ours whole.  So is one that holds a list ( a repeated name ).</param>
/// <param name="Defaults">A document of the values this IDE started with for the settings it knows.  One that
/// <paramref name="Baseline"/> lacks, because the file never held it, counts as changed here only if it differs from
/// this: otherwise a default nobody chose would replace what the other IDE saved.  Empty when unknown.</param>
/// <returns>The merged document, with the prolog, root tag and closing tag of <paramref name="Ours"/>; or
/// <paramref name="Ours"/> unchanged when either text cannot be split into a root and its children ( check the disk copy
/// with <see cref="SettingsXmlCanBeSplit"/> first ).</returns>
function MergeSettingsXml( const Ours, Disk: string; const Changed: array of string; const Baseline: string = '';
  const Defaults: string = '' ): string;

/// <summary>Whether a settings document has a root and children that can be told apart, as
/// <see cref="MergeSettingsXml"/> needs: it gives this IDE's document unchanged when the other one cannot be split, and the
/// caller must not write that over a file whose settings it has not seen.</summary>
/// <param name="Text">The document.</param>
/// <returns>False for an empty or cut-short text.</returns>
function SettingsXmlCanBeSplit( const Text: string ): Boolean;

/// <summary>A settings document with other values laid over some of its settings, one by one.</summary>
/// <param name="Document">The document.</param>
/// <param name="Values">A document holding those settings only.</param>
/// <returns>The document with the values; unchanged when either text cannot be split.</returns>
function SettingsXmlWith( const Document, Values: string ): string;

/// <summary>
/// Which of <paramref name="Candidates"/> really changed: a name is kept when its children in
/// <paramref name="Ours"/> differ from those in <paramref name="Baseline"/> ( their text, or how many there are ).
/// An options page's OK saves every page it showed, so a name alone does not prove a change; without this, that OK
/// would replace the other IDE's newer copy of a node this IDE never altered.
/// </summary>
/// <param name="Ours">This IDE's whole document, as it would be saved now.</param>
/// <param name="Baseline">The same IDE's document as it was last loaded or saved; empty when unknown.</param>
/// <param name="Candidates">Names of the root's children this IDE marked as changed.</param>
/// <returns>The candidates that changed; all of them when either text cannot be split into a root and its
/// children, so an unknown baseline keeps the old behaviour of writing ours.</returns>
function ChangedSettingsNodes( const Ours, Baseline: string; const Candidates: array of string ): TArray<string>;

/// <summary>
/// Stops every writer of a DDevExtensions settings file in this process until the IDE restarts: an imported file has
/// replaced the one this IDE loaded, and nothing it holds in memory may write older values over it.  Nothing clears
/// it; a reload of the settings does not.
/// </summary>
procedure BlockSettingsSavesUntilRestart;

/// <summary>True after <see cref="BlockSettingsSavesUntilRestart"/>: every writer of a settings file leaves it alone.
/// </summary>
/// <returns>Whether settings files are blocked in this process.</returns>
function SettingsSavesBlockedUntilRestart: Boolean;

implementation

uses
  Winapi.Windows, System.Classes, System.StrUtils, Xml.xmldom;

function XmlValuePresent( const Value: Variant ): Boolean;
begin
  Result            := not ( VarIsNull( Value ) or VarIsEmpty( Value ) ) and ( VarToStr( Value ) <> '' );
end;

function QuarantineFileName( const FileName: string; Stamp: TDateTime ): string;
begin
  Result            := FileName + '.corrupt-' + FormatDateTime( 'yyyymmdd"-"hhnnss', Stamp );
end;

function QuarantineFile( const FileName: string; Stamp: TDateTime; out NewName: string ): Boolean;
begin
  NewName           := '';
  var Base          := QuarantineFileName( FileName, Stamp );
  var Candidate     := Base;
  var Suffix        := 0;
  while FileExists( Candidate ) or DirectoryExists( Candidate ) do
  begin
    Inc( Suffix );
    Candidate       := Base + '-' + IntToStr( Suffix );
  end;
  Result            := MoveFileEx( PChar( FileName ), PChar( Candidate ), MOVEFILE_WRITE_THROUGH );
  if Result then
    NewName         := Candidate;
end;

var
  /// <summary>Set once by <see cref="BlockSettingsSavesUntilRestart"/>, never cleared.</summary>
  GSettingsSavesBlocked: Boolean = False;

procedure BlockSettingsSavesUntilRestart;
begin
  GSettingsSavesBlocked := True;
end;

function SettingsSavesBlockedUntilRestart: Boolean;
begin
  Result            := GSettingsSavesBlocked;
end;

function LoadSettingsWithRetry( const FileName: string; const Parse: TProc<string>; Attempts: Integer;
  DelayMs: Cardinal; out LastError: string ): TSettingsLoadOutcome;
begin
  Result            := sloLocked;
  LastError         := '';
  if Attempts < 1 then
    Attempts        := 1;
  for var Attempt := 1 to Attempts do
  begin
    if Attempt > 1 then
      Sleep( DelayMs );
    var Size: Int64;
    try
      var Probe     := TFileStream.Create( FileName, fmOpenRead or fmShareDenyNone );
      try
        Size        := Probe.Size;
      finally
        Probe.Free;
      end;
    except
      on E: EStreamError do
      begin
        // Could not open it at all: locked or denied, content unknown
        Result      := sloLocked;
        LastError   := E.ClassName + ': ' + E.Message;
        Continue;
      end;
    end;
    if Size = 0 then
    begin
      Result        := sloUnreadable;
      LastError     := 'The file is empty';
      Continue;
    end;
    try
      Parse( FileName );
      LastError     := '';
      Exit( sloLoaded );
    except
      // Only these two say the content is bad: not well-formed, or ( both callers ) no root element
      on E: EDOMParseError do
      begin
        Result      := sloUnreadable;
        LastError   := E.ClassName + ': ' + E.Message;
      end;
      on E: EInOutError do
      begin
        Result      := sloUnreadable;
        LastError   := E.ClassName + ': ' + E.Message;
      end;
      // Held by another program since it was opened above: its content is unknown
      on E: EStreamError do
      begin
        Result      := sloLocked;
        LastError   := E.ClassName + ': ' + E.Message;
      end;
      // Anything else says nothing about the content ( a fault of ours, memory, COM ): it must not pass for damage,
      // because a damaged file is moved aside.  Caught all the same, since this runs while the IDE loads the
      // plug-in; the caller shows the class and leaves the file alone.
      on E: Exception do
      begin
        LastError   := E.ClassName + ': ' + E.Message;
        Exit( sloFailed );
      end;
    end;
  end;
end;

type
  /// <summary>One child of the root element: its name and its text, with the whitespace and comments before it.</summary>
  TXmlChunk = record
    /// <summary>Element name.</summary>
    Name: string;
    /// <summary>The text from the end of the previous child to the end of this one.</summary>
    Text: string;
  end;

/// <summary>True when <paramref name="Sub"/> starts at position <paramref name="P"/> of <paramref name="S"/>.</summary>
/// <param name="S">Text.</param>
/// <param name="P">One-based position.</param>
/// <param name="Sub">Text to look for.</param>
/// <returns>True on a match.</returns>
function StartsAt( const S: string; P: Integer; const Sub: string ): Boolean;
begin
  Result            := ( P + Length( Sub ) - 1 <= Length( S ) ) and CompareMem( @S[ P ], Pointer( Sub ), Length( Sub ) * SizeOf( Char ) );
end;

/// <summary>Moves <paramref name="P"/> past the next <paramref name="Terminator"/>.</summary>
/// <param name="S">Text.</param>
/// <param name="Terminator">Text that ends the construct.</param>
/// <param name="P">Position to search from; past the terminator on return.</param>
/// <returns>False when the terminator is missing ( truncated text ).</returns>
function SkipPast( const S, Terminator: string; var P: Integer ): Boolean;
begin
  var Found         := Pos( Terminator, S, P );
  Result            := Found > 0;
  if Result then
    P               := Found + Length( Terminator );
end;

/// <summary>Moves <paramref name="P"/>, on a <c>&lt;</c>, past the tag's <c>&gt;</c>, ignoring one inside quotes.</summary>
/// <param name="S">Text.</param>
/// <param name="P">Position of the tag's <c>&lt;</c>; past its <c>&gt;</c> on return.</param>
/// <param name="SelfClosing">True for a <c>/&gt;</c> tag.</param>
/// <returns>False when the tag is not closed ( truncated text ).</returns>
function SkipTag( const S: string; var P: Integer; out SelfClosing: Boolean ): Boolean;
begin
  SelfClosing       := False;
  var Quote         := #0;
  Inc( P );
  while P <= Length( S ) do
  begin
    var C           := S[ P ];
    if Quote <> #0 then
    begin
      if C = Quote then
        Quote       := #0;
    end
    else if ( C = '"' ) or ( C = '''' ) then
      Quote         := C
    else if C = '>' then
    begin
      SelfClosing   := S[ P - 1 ] = '/';
      Inc( P );
      Exit( True );
    end;
    Inc( P );
  end;
  Result            := False;
end;

/// <summary>Moves <paramref name="P"/>, on a <c>&lt;</c>, past a comment, CDATA section, processing instruction or declaration.</summary>
/// <param name="S">Text.</param>
/// <param name="P">Position of the <c>&lt;</c>; past the construct on return when it was one.</param>
/// <param name="Skipped">True when <paramref name="P"/> was on such a construct; False for an element tag.</param>
/// <returns>False when the construct is not closed ( truncated text ).</returns>
function SkipMarkup( const S: string; var P: Integer; out Skipped: Boolean ): Boolean;
begin
  Skipped           := True;
  if StartsAt( S, P, '<!--' ) then
    Exit( SkipPast( S, '-->', P ) );
  if StartsAt( S, P, '<![CDATA[' ) then
    Exit( SkipPast( S, ']]>', P ) );
  if StartsAt( S, P, '<?' ) then
    Exit( SkipPast( S, '?>', P ) );
  if StartsAt( S, P, '<!' ) then
    Exit( SkipPast( S, '>', P ) );
  Skipped           := False;
  Result            := True;
end;

/// <summary>Moves <paramref name="P"/> to the next element tag, past any comment, CDATA, instruction or text.</summary>
/// <param name="S">Text.</param>
/// <param name="P">Position to search from; on the tag's <c>&lt;</c> on return.</param>
/// <returns>False when no tag follows ( truncated text ).</returns>
function NextTag( const S: string; var P: Integer ): Boolean;
begin
  repeat
    var Next        := Pos( '<', S, P );
    if Next = 0 then
      Exit( False );
    P               := Next;
    var Skipped: Boolean;
    if not SkipMarkup( S, P, Skipped ) then
      Exit( False );
    if not Skipped then
      Exit( True );
  until False;
end;

/// <summary>Moves <paramref name="P"/>, on an element's start tag, past that element's end tag.</summary>
/// <param name="S">Text.</param>
/// <param name="P">Position of the start tag's <c>&lt;</c>; past the element on return.</param>
/// <returns>False when the element is not closed ( truncated text ).</returns>
function SkipElement( const S: string; var P: Integer ): Boolean;
begin
  var SelfClosing: Boolean;
  if not SkipTag( S, P, SelfClosing ) then
    Exit( False );
  var Depth         := Ord( not SelfClosing );
  while Depth > 0 do
  begin
    if not NextTag( S, P ) then
      Exit( False );
    var EndTag      := StartsAt( S, P, '</' );
    if not SkipTag( S, P, SelfClosing ) then
      Exit( False );
    if EndTag then
      Dec( Depth )
    else if not SelfClosing then
      Inc( Depth );
  end;
  Result            := True;
end;

/// <summary>The name of the element whose start tag begins at <paramref name="P"/>.</summary>
/// <param name="S">Text.</param>
/// <param name="P">Position of the tag's <c>&lt;</c>.</param>
/// <returns>The element name.</returns>
function ElementName( const S: string; P: Integer ): string;
begin
  var Start         := P + 1;
  var Stop          := Start;
  while ( Stop <= Length( S ) ) and not CharInSet( S[ Stop ], [ ' ', #9, #13, #10, '/', '>' ] ) do
    Inc( Stop );
  Result            := Copy( S, Start, Stop - Start );
end;

/// <summary>Splits a document into the text up to the root's start tag, the root's children and the rest.</summary>
/// <param name="S">The document.</param>
/// <param name="Head">The prolog and the root's start tag.</param>
/// <param name="Children">Each child of the root, with the text before it.</param>
/// <param name="Tail">The text after the last child: the root's end tag and what follows it.</param>
/// <returns>False when the text has no root element, or is cut short.  A root without content ( <c>&lt;A/&gt;</c> ) is split
/// as if it had an end tag.</returns>
function SplitSettingsXml( const S: string; out Head: string; out Children: TArray<TXmlChunk>; out Tail: string ): Boolean;
begin
  Head              := '';
  Tail              := '';
  Children          := nil;
  var P             := 1;
  if not NextTag( S, P ) or StartsAt( S, P, '</' ) then
    Exit( False );
  var SelfClosing: Boolean;
  var TagStart      := P;
  if not SkipTag( S, P, SelfClosing ) then
    Exit( False );
  if SelfClosing then
  begin
    Head            := TrimRight( Copy( S, 1, P - 3 ) ) + '>';
    Tail            := '</' + ElementName( S, TagStart ) + '>' + Copy( S, P, MaxInt );
    Exit( True );
  end;
  Head              := Copy( S, 1, P - 1 );
  repeat
    var ChunkStart  := P;
    if not NextTag( S, P ) then
      Exit( False );
    if StartsAt( S, P, '</' ) then
    begin
      if not SkipTag( S, P, SelfClosing ) then
        Exit( False );
      Tail          := Copy( S, ChunkStart, MaxInt );
      Exit( True );
    end;
    var Chunk: TXmlChunk;
    Chunk.Name      := ElementName( S, P );
    if not SkipElement( S, P ) then
      Exit( False );
    Chunk.Text      := Copy( S, ChunkStart, P - ChunkStart );
    Children        := Children + [ Chunk ];
  until False;
end;

function SettingsXmlCanBeSplit( const Text: string ): Boolean;
begin
  var Head, Tail: string;
  var Children: TArray<TXmlChunk>;
  Result            := SplitSettingsXml( Text, Head, Children, Tail );
end;

/// <summary>
/// <paramref name="Text"/> without its indentation: whitespace that runs from a <c>&gt;</c> to the next
/// <c>&lt;</c>, or that leads the text, is dropped.  It cannot be part of a value, because a value holds no bare
/// <c>&lt;</c>; the backend writes a rebuilt node with spaces where the loaded file had tabs.
/// </summary>
function WithoutIndentation( const Text: string ): string;
begin
  var Builder       := TStringBuilder.Create( Length( Text ) );
  try
    var I           := 1;
    var AfterTag    := True;
    while I <= Length( Text ) do
    begin
      var Ch        := Text[ I ];
      if AfterTag and CharInSet( Ch, [ ' ', #9, #13, #10 ] ) then
      begin
        var J       := I;
        while ( J <= Length( Text ) ) and CharInSet( Text[ J ], [ ' ', #9, #13, #10 ] ) do
          Inc( J );
        if ( J > Length( Text ) ) or ( Text[ J ] = '<' ) then
          I         := J
        else
        begin
          Builder.Append( Text, I - 1, J - I );
          I         := J;
        end;
        AfterTag    := False;
        Continue;
      end;
      Builder.Append( Ch );
      AfterTag      := Ch = '>';
      Inc( I );
    end;
    Result          := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

/// <summary>Where a child of that name is.</summary>
/// <param name="Nodes">The children to search.</param>
/// <param name="Name">The name, case ignored.</param>
/// <returns>The index of the first one, or -1.</returns>
function IndexOfNode( const Nodes: TArray<TXmlChunk>; const Name: string ): Integer;
begin
  for Result := 0 to High( Nodes ) do
    if SameText( Nodes[ Result ].Name, Name ) then
      Exit;
  Result            := -1;
end;

/// <summary>The text of a child.</summary>
/// <param name="Nodes">The children to search.</param>
/// <param name="Name">The name, case ignored.</param>
/// <returns>The text of the first one; empty when there is none.</returns>
function TextOfNode( const Nodes: TArray<TXmlChunk>; const Name: string ): string;
begin
  var Index         := IndexOfNode( Nodes, Name );
  if Index < 0 then
    Result          := ''
  else
    Result          := Nodes[ Index ].Text;
end;

/// <summary>Whether a name comes more than once: such a node is a list, whose entries cannot be paired by name.</summary>
/// <param name="Nodes">The children.</param>
/// <returns>True when a name repeats, case ignored.</returns>
function NamesRepeat( const Nodes: TArray<TXmlChunk> ): Boolean;
begin
  for var I := 0 to High( Nodes ) do
    if IndexOfNode( Nodes, Nodes[ I ].Name ) <> I then
      Exit( True );
  Result            := False;
end;

/// <summary>Splits the text up to and including an element's start tag into what precedes its attributes, and those.</summary>
/// <param name="Tag">The text, as <see cref="SplitSettingsXml"/> gives it in its head.</param>
/// <param name="Start">The text up to and including the element's name.</param>
/// <param name="Attributes">Each attribute, its text being <c> Name="value"</c>.</param>
/// <returns>False when the tag is not well formed: the file on disk may have been damaged by hand.</returns>
function SplitStartTag( const Tag: string; out Start: string; out Attributes: TArray<TXmlChunk> ): Boolean;
const
  cSpace            = [ ' ', #9, #13, #10 ];
begin
  Start             := '';
  Attributes        := nil;
  var P             := 1;
  if not NextTag( Tag, P ) then
    Exit( False );
  P                 := P + 1 + Length( ElementName( Tag, P ) );
  Start             := Copy( Tag, 1, P - 1 );
  // Every turn takes one whole attribute or ends.  The text ends with the tag's '>', which stops each inner loop.
  repeat
    var Attribute: TXmlChunk;
    var NameStart   := P;
    while CharInSet( Tag[ NameStart ], cSpace ) do
      Inc( NameStart );
    if Tag[ NameStart ] = '>' then
      Exit( NameStart = Length( Tag ) );
    if NameStart = P then
      Exit( False ); // no space before the name
    P               := NameStart;
    while not CharInSet( Tag[ P ], cSpace + [ '=', '"', '''', '<', '>', '/' ] ) do
      Inc( P );
    Attribute.Name  := Copy( Tag, NameStart, P - NameStart );
    while CharInSet( Tag[ P ], cSpace ) do
      Inc( P );
    if ( Attribute.Name = '' ) or ( Tag[ P ] <> '=' ) then
      Exit( False );
    var ValueStart  := P + 1;
    while CharInSet( Tag[ ValueStart ], cSpace ) do
      Inc( ValueStart );
    if not CharInSet( Tag[ ValueStart ], [ '"', '''' ] ) then
      Exit( False );
    var ValueEnd    := Pos( Tag[ ValueStart ], Tag, ValueStart + 1 );
    if ValueEnd = 0 then
      Exit( False );
    P               := ValueEnd + 1;
    Attribute.Text  := ' ' + Attribute.Name + '=' + Copy( Tag, ValueStart, P - ValueStart );
    Attributes      := Attributes + [ Attribute ];
  until False;
end;

/// <summary>An element put together from its parts.</summary>
/// <param name="Start">The text up to and including its name.</param>
/// <param name="Attributes">The text of its attributes.</param>
/// <param name="Children">The text of its children.</param>
/// <param name="Tail">The rest: its end tag and any text before that.</param>
/// <returns>The element, in the short form ( <c>&lt;A/&gt;</c> ) when it has no content.</returns>
function JoinElement( const Start, Attributes, Children, Tail: string ): string;
begin
  if ( Children = '' ) and StartsStr( '</', TrimLeft( Tail ) ) then
    Result          := Start + Attributes + '/>'
  else
    Result          := Start + Attributes + '>' + Children + Tail;
end;

/// <summary><paramref name="Under"/> with each node that <paramref name="Over"/> has too replaced by that one, then the rest
/// of <paramref name="Over"/>.  A name that repeats ( a list ) is replaced as a whole.</summary>
/// <param name="Under">The attributes or children of an element.</param>
/// <param name="Over">Those that count where both have one.</param>
/// <returns>Their joined text.</returns>
function OverlayNodes( const Under, Over: TArray<TXmlChunk> ): string;
begin
  Result            := '';
  for var I := 0 to High( Under ) do
    if IndexOfNode( Over, Under[ I ].Name ) < 0 then
      Result        := Result + Under[ I ].Text
    else if IndexOfNode( Under, Under[ I ].Name ) = I then
      for var Node in Over do
        if SameText( Node.Name, Under[ I ].Name ) then
          Result    := Result + Node.Text;
  for var Node in Over do
    if IndexOfNode( Under, Node.Name ) < 0 then
      Result        := Result + Node.Text;
end;

/// <summary>An element with another's attributes and children laid over its own.</summary>
/// <param name="Under">The element; may be empty.</param>
/// <param name="Over">The one that counts where both have a setting; may be empty.</param>
/// <returns>The element; when one of them is empty or cannot be split, the other.</returns>
function OverlayElement( const Under, Over: string ): string;
begin
  var UnderHead, UnderTail, OverHead, OverTail, Start, OverStart: string;
  var UnderNodes, OverNodes, UnderAttributes, OverAttributes: TArray<TXmlChunk>;
  if not SplitSettingsXml( Under, UnderHead, UnderNodes, UnderTail ) or not SplitStartTag( UnderHead, Start, UnderAttributes ) then
    Exit( Over );
  if not SplitSettingsXml( Over, OverHead, OverNodes, OverTail ) or not SplitStartTag( OverHead, OverStart, OverAttributes ) then
    Exit( Under );
  Result            := JoinElement( Start, OverlayNodes( UnderAttributes, OverAttributes ), OverlayNodes( UnderNodes, OverNodes ),
    UnderTail );
end;

function SettingsXmlWith( const Document, Values: string ): string;
begin
  var Head, Tail, ValuesHead, ValuesTail: string;
  var Nodes, ValueNodes: TArray<TXmlChunk>;
  if not SplitSettingsXml( Document, Head, Nodes, Tail ) or not SplitSettingsXml( Values, ValuesHead, ValueNodes, ValuesTail ) then
    Exit( Document );
  Result            := Head;
  for var Node in Nodes do
    Result          := Result + OverlayElement( Node.Text, TextOfNode( ValueNodes, Node.Name ) );
  for var Node in ValueNodes do
    if IndexOfNode( Nodes, Node.Name ) < 0 then
      Result        := Result + Node.Text;
  Result            := Result + Tail;
end;

/// <summary>Merges the attributes, or the children, of one element, one at a time.</summary>
/// <param name="Ours">Those this IDE would save.</param>
/// <param name="Disk">Those in the settings file now.</param>
/// <param name="Base">Those this IDE last loaded or saved, or started with.</param>
/// <returns>Their joined text: what this IDE changed since <paramref name="Base"/> from <paramref name="Ours"/>, the rest
/// from <paramref name="Disk"/>.</returns>
function MergeNodes( const Ours, Disk, Base: TArray<TXmlChunk> ): string;
begin
  Result            := '';
  for var Node in Ours do
  begin
    var DiskIndex   := IndexOfNode( Disk, Node.Name );
    var BaseIndex   := IndexOfNode( Base, Node.Name );
    if ( DiskIndex >= 0 ) and ( BaseIndex >= 0 ) and
      ( WithoutIndentation( Node.Text ) = WithoutIndentation( Base[ BaseIndex ].Text ) ) then
      Result        := Result + Disk[ DiskIndex ].Text
    else
      Result        := Result + Node.Text;
  end;
  // One only the disk has: new there, or one this IDE took out, which stays out
  for var Node in Disk do
    if ( IndexOfNode( Ours, Node.Name ) < 0 ) and ( IndexOfNode( Base, Node.Name ) < 0 ) then
      Result        := Result + Node.Text;
end;

/// <summary>Merges one child of the root that this IDE changed with the disk copy of it, one setting at a time: what
/// this IDE changed since <paramref name="Base"/> comes from <paramref name="Ours"/>, the rest from
/// <paramref name="Disk"/>.</summary>
/// <param name="Ours">The element as this IDE would save it.</param>
/// <param name="Disk">The element in the settings file now.</param>
/// <param name="Base">The element as this IDE last loaded or saved it, or started with it.</param>
/// <returns>The merged element; <paramref name="Ours"/> when <paramref name="Base"/> is empty ( unknown ), or any of the
/// three holds a list ( a repeated name ) or cannot be split.</returns>
function MergeElement( const Ours, Disk, Base: string ): string;
begin
  var OurHead, OurTail, DiskHead, DiskTail, BaseHead, BaseTail: string;
  var OurNodes, DiskNodes, BaseNodes: TArray<TXmlChunk>;
  if not SplitSettingsXml( Ours, OurHead, OurNodes, OurTail ) or not SplitSettingsXml( Disk, DiskHead, DiskNodes, DiskTail ) or
    not SplitSettingsXml( Base, BaseHead, BaseNodes, BaseTail ) or NamesRepeat( OurNodes ) or NamesRepeat( DiskNodes ) or
    NamesRepeat( BaseNodes ) then
    Exit( Ours );

  var Start, DiskStart, BaseStart: string;
  var OurAttributes, DiskAttributes, BaseAttributes: TArray<TXmlChunk>;
  if not SplitStartTag( OurHead, Start, OurAttributes ) or not SplitStartTag( DiskHead, DiskStart, DiskAttributes ) or
    not SplitStartTag( BaseHead, BaseStart, BaseAttributes ) then
    Exit( Ours );
  Result            := JoinElement( Start, MergeNodes( OurAttributes, DiskAttributes, BaseAttributes ),
    MergeNodes( OurNodes, DiskNodes, BaseNodes ), OurTail );
end;

function MergeSettingsXml( const Ours, Disk: string; const Changed: array of string; const Baseline, Defaults: string ): string;
begin
  var BaseHead, BaseTail, DefaultHead, DefaultTail: string;
  var BaseNodes, DefaultNodes: TArray<TXmlChunk>;
  var BaseKnown     := SplitSettingsXml( Baseline, BaseHead, BaseNodes, BaseTail );
  if not BaseKnown then
    BaseNodes       := nil;
  // Without a baseline the defaults do not help: what was stored, and changed since, cannot be told
  if not BaseKnown or not SplitSettingsXml( Defaults, DefaultHead, DefaultNodes, DefaultTail ) then
    DefaultNodes    := nil; // a changed child is then ours whole
  var OurHead, OurTail, DiskHead, DiskTail: string;
  var OurNodes, DiskNodes: TArray<TXmlChunk>;
  if not SplitSettingsXml( Ours, OurHead, OurNodes, OurTail ) or not SplitSettingsXml( Disk, DiskHead, DiskNodes, DiskTail ) then
    Exit( Ours );

  var Taken: TArray<Boolean>;
  SetLength( Taken, Length( DiskNodes ) );
  var Builder       := TStringBuilder.Create( OurHead );
  try
    for var Node in OurNodes do
    begin
      // The disk copy of the same occurrence of this name ( names repeat only if the file was edited by hand )
      var DiskIndex := -1;
      for var I := 0 to High( DiskNodes ) do
        if not Taken[ I ] and SameText( DiskNodes[ I ].Name, Node.Name ) then
        begin
          DiskIndex := I;
          Taken[ I ] := True;
          Break;
        end;
      if ( DiskIndex >= 0 ) and not MatchText( Node.Name, Changed ) then
        Builder.Append( DiskNodes[ DiskIndex ].Text )
      else if DiskIndex >= 0 then
        Builder.Append( MergeElement( Node.Text, DiskNodes[ DiskIndex ].Text,
          OverlayElement( TextOfNode( DefaultNodes, Node.Name ), TextOfNode( BaseNodes, Node.Name ) ) ) )
      else
        Builder.Append( Node.Text );
    end;
    for var I := 0 to High( DiskNodes ) do
      if not Taken[ I ] then
        Builder.Append( DiskNodes[ I ].Text );
    Builder.Append( OurTail );
    Result          := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function ChangedSettingsNodes( const Ours, Baseline: string; const Candidates: array of string ): TArray<string>;

  /// <summary>The text of each child named <paramref name="Name"/>, in order, without its indentation.</summary>
  function NodesNamed( const Nodes: TArray<TXmlChunk>; const Name: string ): TArray<string>;
  begin
    Result          := nil;
    for var Node in Nodes do
      if SameText( Node.Name, Name ) then
        Result      := Result + [ WithoutIndentation( Node.Text ) ];
  end;

begin
  Result            := nil;
  var OurHead, OurTail, BaseHead, BaseTail: string;
  var OurNodes, BaseNodes: TArray<TXmlChunk>;
  var Known         := SplitSettingsXml( Ours, OurHead, OurNodes, OurTail ) and
    SplitSettingsXml( Baseline, BaseHead, BaseNodes, BaseTail );
  for var Name in Candidates do
  begin
    var Changed     := not Known;
    if Known then
    begin
      var Now       := NodesNamed( OurNodes, Name );
      var Before    := NodesNamed( BaseNodes, Name );
      Changed       := Length( Now ) <> Length( Before );
      for var I := 0 to High( Now ) do
        if not Changed and ( Now[ I ] <> Before[ I ] ) then
          Changed   := True;
    end;
    if Changed then
      Result        := Result + [ Name ];
  end;
end;

end.
