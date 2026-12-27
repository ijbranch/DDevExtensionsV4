{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit UnusedUnitCore;

/// <summary>
/// Pure analysis core of the Unused Unit Detector: decides which entries of a unit's uses clauses
/// nothing in the unit (or its form) refers to.
/// </summary>
/// <remarks>
/// RTL and <c>DelphiLexer</c> only - no ToolsAPI, no VCL - so it is unit-testable outside the IDE.
/// <para>
/// A false "unused" leads the user to delete a uses entry the program needs - silently, when the
/// unit only registers a class, a graphic format or a database driver in its initialization - so
/// every doubt resolves to "used".  A uses entry is reported only when ALL of these hold: its
/// source can be found (through <see cref="TUnitAnalyzer.OnResolveUnit"/>) and its interface read to a sound end; it has no
/// initialization or finalization section, class constructor or destructor, Register procedure, exports clause,
/// helper, operator overload or interface-section include file; it does not merely bring in another unit
/// that has one of these; it is not inside a
/// conditional-compilation block; and not one name its interface declares appears in the using
/// unit's code (outside its uses clauses, comments and strings), in the condition of a compiler
/// directive or in the unit's form; and neither names the used unit's own form or data module.
/// </para>
/// </remarks>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, DelphiLexer;

type
  /// <summary>One reference to a unit appearing in a uses clause.</summary>
  TUsedUnitInfo = record
    /// <summary>Name of the unit being used.</summary>
    UnitName: string;
    /// <summary>True when the reference appears in the interface uses clause.</summary>
    IsInterface: Boolean;
    /// <summary>True when the entry sits inside a conditional-compilation block ($IF / $IFDEF ...).</summary>
    IsConditional: Boolean;
    /// <summary>1-based source line of the unit reference.</summary>
    LineNumber: Integer;
  end;

  /// <summary>A potentially unused uses entry detected by the analyser.</summary>
  TUnusedUnitInfo = record
    /// <summary>Name of the unit containing the suspected unused reference.</summary>
    SourceUnit: string;
    /// <summary>Path of the unit containing the reference.</summary>
    SourceFileName: string;
    /// <summary>Name of the unit that appears to be unused.</summary>
    UnusedUnit: string;
    /// <summary>True when the unused reference is in the interface uses clause.</summary>
    IsInterface: Boolean;
    /// <summary>1-based source line number of the unused reference.</summary>
    LineNumber: Integer;
  end;

  /// <summary>Supplies the source text of a used unit, by unit name.</summary>
  /// <param name="UnitName">The unit name as written in the uses clause.</param>
  /// <param name="Source">Receives the unit's text.</param>
  /// <returns>True when the source was found; False makes the unit "used" (never reported).</returns>
  TResolveUnitSourceFunc = reference to function( const UnitName: string; out Source: string ): Boolean;

  /// <summary>Supplies the form or data module of a used unit as text, by unit name.</summary>
  /// <param name="UnitName">The unit name as written in the uses clause.</param>
  /// <param name="FormText">Receives the form's text; empty when the unit has none.</param>
  /// <returns>False when there is a form that cannot be read; the unit is then "used" (never reported).</returns>
  TResolveUnitFormFunc = reference to function( const UnitName: string; out FormText: string ): Boolean;

  /// <summary>What a used unit offers: the names its interface declares, and whether it must be kept regardless.</summary>
  TUnitExports = class
  public
    /// <summary>True when the unit's source was found.</summary>
    Resolved: Boolean;
    /// <summary>True when the unit must never be reported (side effects, helpers, operators, includes, an interface not read to a sound end).</summary>
    MustKeep: Boolean;
    /// <summary>Names declared in the unit's interface (case-insensitive, sorted).</summary>
    Names: TStringList;
    /// <summary>Those of <see cref="Names"/> that belong to no class or record (case-insensitive, sorted).</summary>
    OwnNames: TStringList;
    /// <summary>Creates an empty, unresolved record.</summary>
    constructor Create;
    /// <summary>Frees the name lists.</summary>
    destructor Destroy; override;
  end;

  /// <summary>
  /// Analyser for unused uses entries.  Set <see cref="OnResolveUnit"/>, then call
  /// <see cref="AnalyseSource"/> per unit; resolved units are cached until OnResolveUnit is set again.
  /// </summary>
  TUnitAnalyzer = class
  private
    /// <summary>Unit names never reported.</summary>
    FIgnoreList: TStringList;
    /// <summary>Backing field for <see cref="OnResolveUnit"/>.</summary>
    FOnResolveUnit: TResolveUnitSourceFunc;
    /// <summary>Backing field for <see cref="OnResolveForm"/>.</summary>
    FOnResolveForm: TResolveUnitFormFunc;
    /// <summary>Exports of every unit resolved so far, by upper-case unit name (owned).</summary>
    FExports: TObjectDictionary<string, TUnitExports>;
    /// <summary>Property setter: replaces the resolver and drops the cache built with the old one.</summary>
    /// <param name="Value">The new resolver.</param>
    procedure SetOnResolveUnit( const Value: TResolveUnitSourceFunc );
    /// <summary>Returns (resolving and caching on first use) what UnitName exports.</summary>
    /// <param name="UnitName">The used unit's name.</param>
    /// <returns>The unit's exports record (owned by the cache).</returns>
    function GetUnitExports( const UnitName: string ): TUnitExports;
    /// <summary>True when the code or its form names the used unit's own form or data module.</summary>
    /// <param name="UnitName">The used unit's name.</param>
    /// <param name="References">Every name the code and its form use; a sorted, case-insensitive list.</param>
    /// <returns>True also when the used unit has a form that cannot be read; False when it has none.</returns>
    function ModuleIsNamed( const UnitName: string; References: TStringList ): Boolean;
    /// <summary>True when a unit seems to be there for the start-up code of another one: it lists a unit that must be kept, or one
    /// that brings in such a unit in turn, and names nothing of it.  Members do not count: a <c>Create</c> or <c>Name</c> in its code
    /// is most likely another class's.</summary>
    /// <param name="UnitName">The used unit's name.</param>
    /// <param name="Seen">The units that need no look: those the analysed unit lists itself, and on the way down those already
    /// followed.  A sorted, case-insensitive list; units are added.</param>
    /// <returns>True when the unit's entry may be what links that code in.</returns>
    /// <remarks>A unit the resolver cannot find is no reason, because nearly every unit lists some, except those of
    /// <see cref="IsStartUpLibraryUnit"/>.</remarks>
    function BringsInStartUpCode( const UnitName: string; Seen: TStringList ): Boolean;
    /// <summary>True when an entry of a unit may be there for the start-up code the used unit brings in: code that the unit's
    /// other entries link anyway does not count.</summary>
    /// <param name="SourceUnit">The unit holding the entry.</param>
    /// <param name="oUsed">Its uses entries; the unconditional ones count as listed.</param>
    /// <param name="UnitName">The used unit's name.</param>
    /// <returns>True when the entry may be what links that code in.</returns>
    function MayLinkStartUpCode( const SourceUnit: string; oUsed: TList<TUsedUnitInfo>; const UnitName: string ): Boolean;
  public
    /// <summary>Creates an analyser with an empty ignore list and no resolver.</summary>
    constructor Create;
    /// <summary>Releases all owned resources.</summary>
    destructor Destroy; override;
    /// <summary>Replaces the list of unit names that are never reported.</summary>
    /// <param name="Names">The unit names.</param>
    procedure SetIgnoreList( const Names: TStrings );
    /// <summary>Analyses one unit's uses clauses.</summary>
    /// <param name="FileName">Full path of the unit, for reporting.</param>
    /// <param name="Content">The unit's source text.</param>
    /// <param name="DfmText">The text of the unit's form file; empty when it has none.</param>
    /// <param name="UnusedUnits">Receives the uses entries nothing refers to.</param>
    /// <returns>True when the unit was analysed; False when it cannot be judged safely (an include file after "interface").</returns>
    function AnalyseSource( const FileName, Content, DfmText: string; out UnusedUnits: TArray<TUnusedUnitInfo> ): Boolean;
    /// <summary>The rule <see cref="AnalyseSource"/> applies to an entry nothing names, for a caller that found one by itself ( the
    /// Decirculariser ): it may be there for the start-up code of a unit that the used unit lists and names nothing of.</summary>
    /// <param name="SourceUnit">The unit holding the entry.</param>
    /// <param name="Content">Its text.</param>
    /// <param name="UnitName">The used unit's name; <see cref="OnResolveUnit"/> must be set.</param>
    /// <returns>True when removing the entry may leave that code out of the program.</returns>
    function EntryMayLinkStartUpCode( const SourceUnit, Content, UnitName: string ): Boolean;
    /// <summary>Supplies used units' source; a unit it cannot find is never reported.</summary>
    property OnResolveUnit: TResolveUnitSourceFunc read FOnResolveUnit write SetOnResolveUnit;
    /// <summary>Supplies used units' forms.  A form that points to a component of another module names that module
    /// ( <c>DataSource = dmMain.dsOrders</c> ), which need be neither a variable nor any other declaration of the unit: only the
    /// module's own form tells its name.  Asked only about a unit whose source was found; nil: no unit has a form.</summary>
    property OnResolveForm: TResolveUnitFormFunc read FOnResolveForm write FOnResolveForm;
  end;

/// <summary>
/// Returns the names a unit's interface declares (types, enumeration values, constants, variables,
/// routines, fields, properties), and whether the unit must be kept whatever its names' use.
/// </summary>
/// <param name="Source">The unit's text.</param>
/// <param name="Names">Receives the declared names (the list is not cleared).</param>
/// <returns>True when the unit must be kept regardless: it has side effects (initialization,
/// finalization, class constructor / destructor, Register, an exports clause), declares a helper or an operator,
/// includes a file after <c>interface</c>, or could not be read to a sound end, so that names may be missing.</returns>
function CollectInterfaceDeclarations( const Source: string; Names: TStrings ): Boolean;

/// <summary>
/// The one "must keep" rule for a used unit, shared with the Decirculariser: True when the unit is
/// needed whatever use is made of its names.
/// </summary>
/// <param name="Source">The used unit's text.</param>
/// <returns>True for a unit with side effects ( initialization, finalization, an old-style
/// <c>begin ... end.</c> block, a class constructor or destructor, <c>Register</c>, an <c>exports</c> clause ), an interface
/// that could not be read to a sound end, a helper or an operator overload, a file included after <c>interface</c>, or a linked resource or object file
/// ( <c>{$R}</c>, <c>{$L}</c> ) other than its own form ( <c>{$R *.dfm}</c> ).</returns>
function UnitMustBeKept( const Source: string ): Boolean; overload;

/// <summary>As the overload that takes the text, for a caller that reads the unit for other things too: the tokens the lexer
/// already has are not made again.</summary>
/// <param name="Lexer">A lexer of the unit's text; it is read from the start, wherever it stands.</param>
/// <returns>True when the unit must be kept.</returns>
function UnitMustBeKept( Lexer: TDelphiLexer ): Boolean; overload;

/// <summary>
/// True when a unit includes a file after its <c>interface</c> keyword: the included text may hold
/// code that uses any unit, so which of its uses entries are needed cannot be judged from the unit.
/// </summary>
/// <param name="Source">The unit's text.</param>
/// <returns>True when an <c>{$I file}</c> or <c>{$INCLUDE file}</c> follows <c>interface</c>.</returns>
function IncludesFileAfterInterface( const Source: string ): Boolean; overload;

/// <summary>As the overload that takes the text, on tokens another reading may already have made.</summary>
/// <param name="Lexer">A lexer of the unit's text; it is read from the start, wherever it stands.</param>
/// <returns>True when a file is included after <c>interface</c>.</returns>
function IncludesFileAfterInterface( Lexer: TDelphiLexer ): Boolean; overload;

/// <summary>
/// Adds every word of a form's text to a list: streamed class names ( <c>object X: TFoo</c> ) and
/// identifier property values ( <c>DataSource = DM.dsOrders</c> ) alike, each of which can be what a
/// uses entry is for.  Shared by the Unused Unit Detector and the Decirculariser.
/// </summary>
/// <param name="FormText">The form as text.</param>
/// <param name="Words">Receives the words; the list is not cleared.</param>
/// <remarks>A word is an identifier as Delphi spells one, letters beyond ASCII included: a component
/// called <c>DMÜbersicht</c> is one word, not two pieces that name nothing.</remarks>
procedure CollectFormWords( const FormText: string; Words: TStrings );

/// <summary>The name of the form or data module a form's text describes: <c>dmMain</c> of <c>object dmMain: TdmMain</c>.  Another
/// form's link to one of its components is written with that name.</summary>
/// <param name="FormText">The form as text.</param>
/// <returns>The name; empty when the text is empty or has no heading.</returns>
function FormRootName( const FormText: string ): string;

/// <summary>The names of several chosen rows that go on an ignore list.</summary>
/// <param name="ANames">The names, in the order chosen; a name may come more than once.</param>
/// <param name="AListed">What the list already holds.</param>
/// <returns>Each name the list does not hold yet, once, case ignored.</returns>
function NamesNotListed( const ANames: TArray<string>; const AListed: TStrings ): TArray<string>;

/// <summary>What Add to Ignore List tells the user afterwards.</summary>
/// <param name="AAdded">The names it added.</param>
/// <returns>The text.</returns>
function IgnoreListReport( const AAdded: TArray<string> ): string;

implementation

uses
  System.Character, DirectiveRules, ConditionalTokens, UsesClauseManagerCore;

/// <summary>True for a token that can be an identifier in code: a plain identifier or a context-sensitive directive word.</summary>
/// <param name="Token">The token.</param>
/// <returns>True when the token can name something.</returns>
function IsNameToken( Token: TToken ): Boolean;
begin
  Result            := ( Token <> nil ) and
    ( ( Token.Kind = tkIdent ) or
    ( Token.Kind in [ tkI_read, tkI_write, tkI_add, tkI_remove, tkI_default, tkI_name, tkI_index, tkI_message,
      tkI_platform, tkI_local, tkI_reference, tkI_package, tkI_contains, tkI_requires,
      tkI_at, tkI_on, tkI_out, tkI_helper, tkI_strict, tkI_final, tkI_sealed, tkI_static ] ) );
end;

/// <summary>True for a token that can name something where a directive word cannot be meant: an
/// enumeration value, or a word in code.  Adds the directive words <c>IsNameToken</c> leaves out
/// ( <c>ReadOnly</c>, <c>Stored</c>, <c>Virtual</c>... ), so a unit used only for an enumeration value
/// spelled like one is not reported as unused.  An extra word only ever makes a unit look used.</summary>
/// <param name="Token">The token.</param>
/// <returns>True when the token can be a name here.</returns>
function IsNameOrDirectiveToken( Token: TToken ): Boolean;
begin
  Result            := IsNameToken( Token ) or ( ( Token <> nil ) and
    ( Token.Kind in [ tkI_absolute, tkI_abstract, tkI_assembler, tkI_automated, tkI_cdecl, tkI_deprecated, tkI_dispid,
      tkI_dynamic, tkI_experimental, tkI_export, tkI_external, tkI_far, tkI_forward, tkI_implements, tkI_near,
      tkI_nodefault, tkI_operator, tkI_overload, tkI_override, tkI_pascal, tkI_private, tkI_protected, tkI_public,
      tkI_published, tkI_readonly, tkI_register, tkI_reintroduce, tkI_resident, tkI_safecall, tkI_stdcall,
      tkI_stored, tkI_unsafe, tkI_varargs, tkI_virtual, tkI_writeonly ] ) );
end;

/// <summary>True for a token that can refer to something in code.  As <c>IsNameOrDirectiveToken</c> without
/// the directive words nearly every unit writes as directives ( visibility, calling conventions,
/// <c>virtual</c>, <c>override</c>... ): counted as references, they would make any unit declaring an
/// enumeration value of that name look used everywhere.</summary>
/// <param name="Token">The token.</param>
/// <returns>True when the token is counted as a reference.</returns>
function IsReferenceToken( Token: TToken ): Boolean;
begin
  Result            := IsNameOrDirectiveToken( Token ) and
    ( Token.Kind not in [ tkI_private, tkI_protected, tkI_public, tkI_published, tkI_automated, tkI_cdecl, tkI_pascal,
      tkI_register, tkI_safecall, tkI_stdcall, tkI_virtual, tkI_dynamic, tkI_abstract, tkI_override, tkI_overload,
      tkI_reintroduce ] );
end;

/// <summary>The upper-case directive name of a directive token ("IFDEF" for "{$IFDEF X}").</summary>
/// <param name="Token">A tkDirective token.</param>
/// <returns>The directive name.</returns>
function DirectiveName( Token: TToken ): string;
begin
  Result            := UpperCase( LeadingIdentifier( Copy( Token.Value, Pos( '$', Token.Value ) + 1, MaxInt ) ) );
end;

/// <summary>
/// True for an include-file directive: <c>{$INCLUDE file}</c> or <c>{$I file}</c>, but not the
/// I/O-checking switch <c>{$I+}</c> / <c>{$I-}</c>.
/// </summary>
/// <param name="Token">A tkDirective token.</param>
/// <returns>True when the directive names a file to include.</returns>
function IsIncludeDirective( Token: TToken ): Boolean;
begin
  Result            := IsIncludeDirectiveText( Copy( Token.Value, Pos( '$', Token.Value ) + 1, MaxInt ) );
end;

/// <summary>
/// True for a directive that makes a used unit necessary whatever its names' use: an included file
/// (unknown declarations) or a linked resource or object file ({$R}, {$RESOURCE}, {$L}, {$LINK}), but not the unit's own form
/// ({$R *.dfm}).
/// </summary>
/// <param name="Token">A tkDirective token.</param>
/// <returns>True when the unit must be kept.</returns>
function IsKeepDirective( Token: TToken ): Boolean;
begin
  var sName         := DirectiveName( Token );
  var iAfter        := Pos( '$', Token.Value ) + 2; // just after a one-letter name
  if ( ( sName = 'R' ) or ( sName = 'RESOURCE' ) ) and
    SameText( Copy( Token.Value, iAfter + Length( sName ) - 1, MaxInt ).Trim( [ ' ', #9, '}', '*', ')' ] ), '.dfm' ) then
    Exit( False ); // the unit's own form, "*.dfm": it is made through the unit's class, whose use is what counts
  Result            := IsIncludeDirective( Token ) or
    ( ( ( sName = 'R' ) or ( sName = 'L' ) ) and ( iAfter <= Length( Token.Value ) ) and
    CharInSet( Token.Value[ iAfter ], [ ' ', #9 ] ) ) or // not the {$R+} / {$L-} switches
    ( sName = 'RESOURCE' ) or ( sName = 'LINK' );
end;

/// <summary>Returns the next token of a declaration that is not a comment or directive.</summary>
/// <param name="Lexer">The lexer.</param>
/// <param name="Token">Receives the token; nil at the end of the interface.</param>
/// <param name="SawKeep">Set to True when a directive that makes the unit necessary is passed over (see <see cref="IsKeepDirective"/>),
/// and when the interface or the text ends in the middle of the declaration: what it declares is then not known.</param>
/// <returns>True when a token was read; False at the end of the interface, where <c>implementation</c> is left for the caller.</returns>
function NextCode( Lexer: TDelphiLexer; out Token: TToken; var SawKeep: Boolean ): Boolean;
begin
  repeat
    Result          := Lexer.NextToken( Token );
    if Result and ( Token.Kind = tkDirective ) and IsKeepDirective( Token ) then
      SawKeep       := True;
  until not Result or ( Token.Kind not in [ tkComment, tkDirective ] );
  if Result and ( Token.Kind = tkI_implementation ) then
  begin
    Lexer.RewindLastToken;
    Token           := nil;
    Result          := False;
  end;
  if not Result then
    SawKeep         := True;
end;

/// <summary>
/// True when more than one branch of a conditional block in the interface opens a bracket and leaves it open, or closes one opened
/// before the block that holds a list of values.  Read one after another, the first ( <c>{$IFDEF X} procedure P( A: string; {$ELSE}
/// procedure P( A: Integer; {$ENDIF} B: Byte );</c> ) leave a bracket open, and the declarations after it are taken for its
/// contents; of the second ( <c>( kA {$IFDEF X} ); {$ELSE} , kB ); {$ENDIF}</c> ), a value before the later closing bracket is not
/// seen as one.
/// </summary>
/// <param name="Lexer">A lexer of the unit's text; it is read from the start.</param>
/// <returns>True when names can be missing from a reading that takes all branches.</returns>
function BranchesSplitABracket( Lexer: TDelphiLexer ): Boolean;
type
  TBlock = record
    DepthBefore: Integer; // before the current branch
    Opened: Integer; // the branches that left a bracket open
    Closed: Integer; // the branches that closed one opened before the block
    InValues: Boolean; // the block stands in a list of values
    HasElse: Boolean;
  end;
var
  Token             : TToken;
  Block             : TBlock;
  bIsElse           : Boolean;
begin
  Result            := False;

  Lexer.RestartLexer;
  var iDepth        := 0;
  var bInValues     := False; // in the brackets of an enumeration or of a constant's value, which were opened at iValuesDepth
  var iValuesDepth  := 0;
  var ePrev         := tkNone;
  var oBlocks       := TStack<TBlock>.Create;
  try
    while not Result and Lexer.NextToken( Token ) and ( Token.Kind <> tkI_implementation ) do
    begin
      case Token.Kind of
        tkLParan, tkLBracket:
          begin
            Inc( iDepth );
            if not bInValues and ( ePrev in [ tkEqual, tkColon, tkI_of ] ) then
            begin
              bInValues := True;
              iValuesDepth := iDepth;
            end;
          end;
        tkRParan, tkRBracket:
          begin
            Dec( iDepth );
            bInValues := bInValues and ( iDepth >= iValuesDepth );
          end;
        tkDirective:
          begin
            var iNesting := DirectiveNesting( Token.Value, bIsElse );
            if iNesting > 0 then
            begin
              Block.DepthBefore := iDepth;
              Block.Opened := 0;
              Block.Closed := 0;
              Block.InValues := bInValues;
              Block.HasElse := False;
              oBlocks.Push( Block );
            end
            else if ( bIsElse or ( iNesting < 0 ) ) and ( oBlocks.Count > 0 ) then
            begin
              Block := oBlocks.Pop;
              if iDepth > Block.DepthBefore then
                Inc( Block.Opened )
              else if Block.InValues and ( iDepth < Block.DepthBefore ) then
                Inc( Block.Closed );
              Block.HasElse := Block.HasElse or bIsElse;
              // Without an else the other end of the list stands in a block of its own
              Result := ( Block.Opened > 1 ) or ( Block.Closed > 1 ) or ( ( Block.Closed = 1 ) and not Block.HasElse );
              Block.DepthBefore := iDepth;
              if bIsElse then
                oBlocks.Push( Block );
            end;
          end;
      end;
      if Token.Kind not in [ tkComment, tkDirective ] then
        ePrev       := Token.Kind;
    end;
  finally
    oBlocks.Free;
  end;
end;

/// <summary>True for a unit of Delphi's own library that is listed for its start-up code: an image format or a database driver.
/// Its source is not on a project's search path, so this is known by name only.</summary>
/// <param name="UnitName">The unit name as written in a uses clause.</param>
/// <returns>True when listing the unit is likely to be all that is wanted of it.</returns>
function IsStartUpLibraryUnit( const UnitName: string ): Boolean;
const
  UNITS: array[ 0..8 ] of string = ( 'jpeg', 'pngimage', 'GIFImg', 'FireDAC.Stan.Def', 'FireDAC.Stan.Pool', 'FireDAC.Stan.Async',
    'FireDAC.Stan.ExprFuncs', 'FireDAC.DApt', 'MidasLib' );
  GROUPS: array[ 0..4 ] of string = ( 'Vcl.Imaging.', 'FireDAC.Phys.', 'FireDAC.VCLUI.', 'FireDAC.ConsoleUI.', 'Data.Dbx' );
begin
  Result            := False;
  for var sUnit in UNITS do
    Result          := Result or SameText( sUnit, UnitName );
  for var sGroup in GROUPS do
    Result          := Result or UnitName.StartsWith( sGroup, True );
end;

/// <summary>As <c>CollectInterfaceDeclarations</c>, on tokens another reading may already have made.</summary>
/// <param name="oLexer">A lexer of the unit's text; it is read from the start.</param>
/// <param name="Names">Receives the declared names.</param>
/// <param name="OwnNames">Receives those that belong to no class or record.</param>
/// <returns>True when the unit must be kept regardless.</returns>
function CollectDeclarations( oLexer: TDelphiLexer; Names, OwnNames: TStrings ): Boolean;
type
  TSection = ( secNone, secType, secConst, secVar );
var
  Token             : TToken;
begin
  // The section each open body was entered from: a class var / nested const / nested type inside a
  // body must not leak out (the type section's later enumerations would be skipped as "constants").
  var bMustKeep   := BranchesSplitABracket( oLexer ); // the unit is necessary: a directive (include, resource, link), or names missed
  oLexer.RestartLexer;
  var oSections     := TStack<TSection>.Create;
  try
    var bInInterface := False;
    var bInImplementation := False;
    var eSection    := secNone;
    var iBody       := 0; // nesting of class / record / interface bodies

    // Adds a declared name; an attribute class TFooAttribute is used as [TFoo] / [Foo].
    var AddName: TProc<string> :=
    procedure( AName: string )
      begin
        AName       := BareName( AName );
        var sShort  := '';
        if ( Length( AName ) > 9 ) and SameText( Copy( AName, Length( AName ) - 8, 9 ), 'Attribute' ) then
          sShort    := Copy( AName, 1, Length( AName ) - 9 );
        for var sName in [ AName, sShort ] do
          if sName <> '' then
          begin
            Names.Add( sName );
            if iBody = 0 then
              OwnNames.Add( sName );
          end;
      end;

    // Skips past the semicolon that ends the current declaration at bracket depth 0, or up to (not
    // past) an "end" that closes the enclosing body first.  Adds the values of an enumeration with no name of its own
    // on the way: "set of ( A, B )", "array[ ( A, B ) ]", "Mode: ( A, B )".
    var SkipToSemicolon: TProc :=
    procedure
      begin
        var iDepth  := 0;
        var iEnumDepth := 0; // the depth of the enumeration being read, 0 outside one
        var ePrev   := tkNone;
        if Token <> nil then
          ePrev     := Token.Kind;
        var bInValue := ePrev = tkEqual; // past the "=" of a constant: names there are used, not declared
        while NextCode( oLexer, Token, bMustKeep ) do
        begin
          if Token.Kind in [ tkLParan, tkLBracket ] then
          begin
            Inc( iDepth );
            if ( Token.Kind = tkLParan ) and ( iEnumDepth = 0 ) and ( not bInValue ) and
              ( ( ePrev in [ tkI_of, tkColon, tkLBracket ] ) or ( ( ePrev = tkComma ) and ( iDepth > 1 ) ) ) then
              iEnumDepth := iDepth;
          end
          else if Token.Kind in [ tkRParan, tkRBracket ] then
          begin
            if iDepth = iEnumDepth then
              iEnumDepth := 0;
            Dec( iDepth );
          end
          else if ( Token.Kind = tkEqual ) and ( iDepth <= 0 ) then
            bInValue := True
          else if ( Token.Kind = tkColon ) and ( iDepth = iEnumDepth ) then
            iEnumDepth := 0 // the fields of a variant part, where a field can have an enumeration of its own
          else if ( Token.Kind = tkSemicolon ) and ( iDepth <= 0 ) then
            Break
          else if ( Token.Kind = tkI_record ) and ( ePrev in [ tkI_of, tkI_packed ] ) then
          begin
            // "array[ 0..3 ] of record": a body of its own, whose end is not that of what is around it
            Inc( iBody );
            oSections.Push( eSection );
            eSection := secNone;
            Break;
          end
          else if ( Token.Kind = tkI_end ) and ( iDepth <= 0 ) then
          begin
            oLexer.RewindLastToken; // "X: Integer end" - let the caller see the end
            Break;
          end
          else if ( iEnumDepth > 0 ) and ( iDepth = iEnumDepth ) and ( ePrev in [ tkLParan, tkComma ] ) and
            IsNameOrDirectiveToken( Token ) then
          begin
            // A value follows "(" or ","; after its "=" stands an expression.  Not through AddName: one anonymous method
            // capturing the other keeps the frame they share alive for ever.
            // Such a value needs no class in front, even when a field declares it.
            Names.Add( BareName( Token.Value ) );
            OwnNames.Add( BareName( Token.Value ) );
          end;
          ePrev     := Token.Kind;
        end;
      end;

    while oLexer.NextToken( Token ) do
    begin
      if Token.Kind = tkDirective then
      begin
        // a linked resource or object file anywhere, or a file included after "interface": one in the implementation
        // can hold the initialization section.  Before "interface" it is a settings file.
        if IsKeepDirective( Token ) and ( bInInterface or not IsIncludeDirective( Token ) ) then
          bMustKeep := True;
        Continue;
      end;
      if Token.Kind = tkComment then
        Continue;

      // Side effects anywhere in the unit
      if Token.Kind in [ tkI_initialization, tkI_finalization, tkI_exports ] then
        Exit( True );
      if ( Token.Kind = tkI_class ) and ( oLexer.LookAheadNoComment <> nil ) and
        ( oLexer.LookAheadNoComment.Kind in [ tkI_constructor, tkI_destructor, tkI_operator ] ) then
        Exit( True );
      // "class helper" / "record helper" ("Helper" alone is also an ordinary name)
      if Token.Kind = tkI_helper then
      begin
        var oPrev   := oLexer.PreTokenNoCommentOf( Token );
        if ( oPrev <> nil ) and ( oPrev.Kind in [ tkI_class, tkI_record ] ) then
          Exit( True );
      end;

      if Token.Kind = tkI_interface then
      begin
        if not bInInterface and ( iBody = 0 ) and ( eSection = secNone ) then
        begin
          bInInterface := True;
          Continue;
        end;
      end;

      if ( Token.Kind = tkI_implementation ) and not bInImplementation then
      begin
        bInImplementation := True;
        bMustKeep := bMustKeep or ( iBody > 0 ); // a type that did not end: what stands after it was read as its members
      end;

      // Past "implementation" only the side-effect checks above apply: nothing there is exported.
      if not bInInterface or bInImplementation then
        Continue;

      if Token.Kind = tkI_uses then
      begin
        SkipToSemicolon( );
        Continue;
      end;

      case Token.Kind of
        tkI_type:
          begin
            eSection := secType;
            Continue;
          end;
        tkI_const, tkI_resourcestring:
          begin
            eSection := secConst;
            Continue;
          end;
        tkI_var, tkI_threadvar:
          begin
            eSection := secVar;
            Continue;
          end;
      end;

      // Routine headers: the name only, then skip parameters, result type and directives.
      if Token.Kind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor ] then
      begin
        if NextCode( oLexer, Token, bMustKeep ) then
        begin
          // "Register" lexes as the calling-convention keyword, so test it before the name is taken
          if ( Token.Kind = tkI_register ) and ( iBody = 0 ) then
            Exit( True ); // a design-time registration unit
          if IsNameOrDirectiveToken( Token ) then
            AddName( Token.Value );
        end;
        if ( Token <> nil ) and ( Token.Kind <> tkSemicolon ) then
          SkipToSemicolon( );
        Continue;
      end;

      if Token.Kind = tkI_property then
      begin
        if NextCode( oLexer, Token, bMustKeep ) and IsNameOrDirectiveToken( Token ) then
          AddName( Token.Value );
        SkipToSemicolon( );
        Continue;
      end;

      if Token.Kind = tkI_end then
      begin
        if iBody > 0 then
        begin
          Dec( iBody );
          eSection  := oSections.Pop;
        end;
        Continue;
      end;

      // A directive word is a name where one is declared, before ":", "=" or ","; "private" or "stdcall;" is none
      if not IsNameToken( Token ) then
      begin
        var oAfter  := oLexer.LookAheadNoComment;
        if not IsNameOrDirectiveToken( Token ) or ( oAfter = nil ) or ( oAfter.Kind not in [ tkColon, tkEqual, tkComma ] ) then
          Continue;
      end;

      // A declared name: a list of names followed by ":" (field / variable / typed constant) or a
      // single name followed by "=" (type / constant), possibly generic ("TList<T> =").
      var oFirst    := Token;
      var oNames    := TList<string>.Create;
      try
        oNames.Add( oFirst.Value );
        var bOk     := True;
        while bOk and NextCode( oLexer, Token, bMustKeep ) do
        begin
          if Token.Kind = tkComma then
          begin
            if NextCode( oLexer, Token, bMustKeep ) and IsNameOrDirectiveToken( Token ) then
              oNames.Add( Token.Value )
            else
              bOk   := False;
          end
          else if Token.Kind = tkLessThan then
          begin
            // generic parameters of a type name
            var iAngle := 1;
            while ( iAngle > 0 ) and NextCode( oLexer, Token, bMustKeep ) do
              if Token.Kind = tkLessThan then
                Inc( iAngle )
              else if Token.Kind = tkGreaterThan then
                Dec( iAngle );
          end
          else
            Break;
        end;

        if not bOk or ( Token = nil ) then
          Continue;

        if Token.Kind in [ tkColon, tkEqual ] then
          for var sName in oNames do
            AddName( sName );

        if Token.Kind = tkColon then
        begin
          // a field or variable whose type is an inline record opens a body
          var oNext := oLexer.LookAheadNoComment;
          if ( oNext <> nil ) and ( oNext.Kind in [ tkI_record, tkI_packed ] ) then
          begin
            NextCode( oLexer, Token, bMustKeep );
            if Token.Kind = tkI_packed then
              NextCode( oLexer, Token, bMustKeep );
            Inc( iBody );
            oSections.Push( eSection );
            eSection := secNone;
          end
          else
            SkipToSemicolon( );
        end
        else if Token.Kind = tkEqual then
        begin
          if eSection <> secType then // a nested type opens a body of its own, like any other
          begin
            SkipToSemicolon( ); // a constant's value
            Continue;
          end;

          // type TName = ...
          if not NextCode( oLexer, Token, bMustKeep ) then
            Break;
          if Token.Kind = tkI_type then
            NextCode( oLexer, Token, bMustKeep ); // "type TName = type Integer"
          if ( Token <> nil ) and ( Token.Kind = tkI_packed ) then
            NextCode( oLexer, Token, bMustKeep );
          if Token = nil then
            Break;

          if Token.Kind = tkLParan then
          begin
            // enumeration: every value is a name (an explicit ordinal's identifiers are kept too -
            // an extra name only ever makes the unit look used)
            while NextCode( oLexer, Token, bMustKeep ) and ( Token.Kind <> tkRParan ) do
              if IsNameOrDirectiveToken( Token ) then
                AddName( Token.Value );
            SkipToSemicolon( );
          end
          else if Token.Kind in [ tkI_class, tkI_record, tkI_interface, tkI_dispinterface, tkI_object ] then
          begin
            // a body unless it is a forward declaration, "class of", or "class( TBase );"
            var oNext := oLexer.LookAheadNoComment;
            while ( oNext <> nil ) and ( oNext.Kind in [ tkI_sealed, tkI_abstract ] ) do
            begin
              NextCode( oLexer, Token, bMustKeep );
              oNext := oLexer.LookAheadNoComment;
            end;
            if ( oNext <> nil ) and ( oNext.Kind in [ tkSemicolon, tkI_of ] ) then
              SkipToSemicolon( )
            else
            begin
              if ( oNext <> nil ) and ( oNext.Kind = tkLParan ) then
              begin
                // heritage list: references, not declarations
                NextCode( oLexer, Token, bMustKeep );
                var iDepth := 1;
                while ( iDepth > 0 ) and NextCode( oLexer, Token, bMustKeep ) do
                  if Token.Kind = tkLParan then
                    Inc( iDepth )
                  else if Token.Kind = tkRParan then
                    Dec( iDepth );
                oNext := oLexer.LookAheadNoComment;
                if ( oNext <> nil ) and ( oNext.Kind = tkSemicolon ) then
                begin
                  NextCode( oLexer, Token, bMustKeep );
                  Continue; // "EFoo = class( Exception );"
                end;
              end;
              Inc( iBody );
              oSections.Push( eSection );
              eSection := secNone;
            end;
          end
          else
            SkipToSemicolon( ); // an alias, array, set, pointer or procedural type: references
        end;
      finally
        oNames.Free;
      end;
    end;

    Result          := bMustKeep or ( bInInterface and not bInImplementation ); // or only a part of a unit
  finally
    oSections.Free;
  end;
end;

function CollectInterfaceDeclarations( const Source: string; Names: TStrings ): Boolean;
begin
  var oOwnNames     := TStringList.Create;
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( Source ) );
  try
    Result          := CollectDeclarations( oLexer, Names, oOwnNames );
  finally
    oLexer.Free;
    oOwnNames.Free;
  end;
end;

/// <summary>Creates a sorted, case-insensitive list without duplicates.</summary>
/// <returns>The list; the caller frees it.</returns>
function CreateNameList: TStringList;
begin
  Result            := TStringList.Create;
  Result.CaseSensitive := False;
  Result.Sorted     := True;
  Result.Duplicates := dupIgnore;
end;

{ TUnitExports }

constructor TUnitExports.Create;
begin
  inherited Create;
  Names             := CreateNameList;
  OwnNames          := CreateNameList;
end;

destructor TUnitExports.Destroy;
begin
  OwnNames.Free;
  Names.Free;
  inherited Destroy;
end;

{ TUnitAnalyzer }

constructor TUnitAnalyzer.Create;
begin
  inherited Create;
  FIgnoreList       := TStringList.Create;
  FIgnoreList.CaseSensitive := False;
  FExports          := TObjectDictionary<string, TUnitExports>.Create( [ doOwnsValues ] );
end;

destructor TUnitAnalyzer.Destroy;
begin
  FExports.Free;
  FIgnoreList.Free;
  inherited Destroy;
end;

procedure TUnitAnalyzer.SetIgnoreList( const Names: TStrings );
begin
  FIgnoreList.Assign( Names );
end;

procedure TUnitAnalyzer.SetOnResolveUnit( const Value: TResolveUnitSourceFunc );
begin
  FOnResolveUnit    := Value;
  FExports.Clear;
end;

function UnitMustBeKept( Lexer: TDelphiLexer ): Boolean;
begin
  var oNames        := TStringList.Create;
  try
    Result          := CollectDeclarations( Lexer, oNames, oNames ) or HasInitializationBlock( Lexer );
  finally
    oNames.Free;
  end;
end;

function UnitMustBeKept( const Source: string ): Boolean;
begin
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( Source ) );
  try
    Result          := UnitMustBeKept( oLexer );
  finally
    oLexer.Free;
  end;
end;

function IncludesFileAfterInterface( Lexer: TDelphiLexer ): Boolean;
var
  Token             : TToken;
begin
  Result            := False;
  var bAfterInterface := False;
  Lexer.RestartLexer;
  while Lexer.NextToken( Token ) do
    if Token.Kind = tkI_interface then
      bAfterInterface := True // the first one is the unit's; a later one ( a type ) changes nothing
    else if bAfterInterface and ( Token.Kind = tkDirective ) and IsIncludeDirective( Token ) then
      Exit( True );
end;

function IncludesFileAfterInterface( const Source: string ): Boolean;
begin
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( Source ) );
  try
    Result          := IncludesFileAfterInterface( oLexer );
  finally
    oLexer.Free;
  end;
end;

function FormRootName( const FormText: string ): string;
begin
  var aHeading      := FormText.Substring( 0, 400 ).Split( [ ' ', ':', #9, #13, #10 ], 3, TStringSplitOptions.ExcludeEmpty );
  if Length( aHeading ) > 1 then
    Result          := aHeading[ 1 ]
  else
    Result          := '';
end;

procedure CollectFormWords( const FormText: string; Words: TStrings );
begin
  var i             := 1;
  while i <= Length( FormText ) do
    if FormText[ i ].IsLetter or ( FormText[ i ] = '_' ) then
    begin
      var iStart    := i;
      while ( i <= Length( FormText ) ) and ( FormText[ i ].IsLetterOrDigit or ( FormText[ i ] = '_' ) ) do
        Inc( i );
      Words.Add( Copy( FormText, iStart, i - iStart ) );
    end
    else
      Inc( i );
end;

function TUnitAnalyzer.GetUnitExports( const UnitName: string ): TUnitExports;
begin
  if FExports.TryGetValue( UpperCase( UnitName ), Result ) then
    Exit;

  Result            := TUnitExports.Create;
  FExports.Add( UpperCase( UnitName ), Result );

  var sSource: string;
  if Assigned( FOnResolveUnit ) and FOnResolveUnit( UnitName, sSource ) then
  begin
    Result.Resolved := True;
    var oLexer      := TDelphiLexer.Create( '', UTF8Encode( sSource ) );
    try
      Result.MustKeep := CollectDeclarations( oLexer, Result.Names, Result.OwnNames ) or HasInitializationBlock( oLexer );
    finally
      oLexer.Free;
    end;
  end;
end;

function TUnitAnalyzer.ModuleIsNamed( const UnitName: string; References: TStringList ): Boolean;
begin
  if not Assigned( FOnResolveForm ) then
    Exit( False );
  var sForm: string;
  if not FOnResolveForm( UnitName, sForm ) then
    Exit( True );
  var sModule       := FormRootName( sForm );
  Result            := ( sModule <> '' ) and ( References.IndexOf( sModule ) >= 0 );
end;

/// <summary>Reads a unit once: its uses entries, with their conditional state, and every name its code refers to.</summary>
/// <param name="Lexer">A lexer of the unit's text; it is read from the start.</param>
/// <param name="oUsed">Receives the uses entries.</param>
/// <param name="oReferences">Receives the names: a sorted, case-insensitive list.</param>
/// <returns>True when the unit includes a file after <c>interface</c>, which can hold code that uses any unit.</returns>
function ReadUsesAndReferences( Lexer: TDelphiLexer; oUsed: TList<TUsedUnitInfo>; oReferences: TStringList ): Boolean;
var
  Token             : TToken;
begin
  Result            := False;

  Lexer.RestartLexer;
  var bInInterface  := False;
  var bInImpl       := False;
  var bInUses       := False;
  var bExpectName   := False;
  var iCondDepth    := 0;
  var sUnitName     := '';
  var iUnitLine     := 0;
  var bUnitCond     := False;

  while Lexer.NextToken( Token ) do
  begin
    if Token.Kind = tkComment then
      Continue;

    if Token.Kind = tkDirective then
    begin
      var sName     := DirectiveName( Token );
      if ( sName = 'IF' ) or ( sName = 'IFDEF' ) or ( sName = 'IFNDEF' ) or ( sName = 'IFOPT' ) then
        Inc( iCondDepth )
      else if ( ( sName = 'ENDIF' ) or ( sName = 'IFEND' ) ) and ( iCondDepth > 0 ) then
        Dec( iCondDepth )
      else if IsIncludeDirective( Token ) then
      begin
        // an include file after "interface" may hold code that uses any unit: do not judge
        if bInInterface or bInImpl then
          Result    := True;
      end;
      for var rName in ConditionNames( Token.Value ) do
        oReferences.Add( rName.Name );
      Continue;
    end;

    if bInUses then
    begin
      if bExpectName and IsNameToken( Token ) then
      begin
        if sUnitName = '' then
        begin
          iUnitLine := Token.Line + 1;
          bUnitCond := iCondDepth > 0;
        end;
        sUnitName   := sUnitName + BareName( Token.Value );
        bExpectName := False;
      end
      else if Token.Kind = tkQualifier then
      begin
        sUnitName   := sUnitName + '.';
        bExpectName := True;
      end
      else if Token.Kind in [ tkComma, tkSemicolon ] then
      begin
        if sUnitName <> '' then
        begin
          var rInfo: TUsedUnitInfo;
          rInfo.UnitName := sUnitName;
          rInfo.IsInterface := not bInImpl;
          rInfo.IsConditional := bUnitCond or ( iCondDepth > 0 );
          rInfo.LineNumber := iUnitLine;
          oUsed.Add( rInfo );
        end;
        sUnitName   := '';
        bExpectName := True;
        if Token.Kind = tkSemicolon then
          bInUses   := False;
      end;
      // "in 'path'" and anything else inside the clause is skipped
      Continue;
    end;

    case Token.Kind of
      tkI_interface:
        if not bInImpl then
          bInInterface := True;
      tkI_implementation:
        begin
          bInInterface := False;
          bInImpl   := True;
        end;
      tkI_uses:
        if bInInterface or bInImpl then
        begin
          bInUses   := True;
          bExpectName := True;
          sUnitName := '';
        end;
    else
      if IsReferenceToken( Token ) then
        oReferences.Add( BareName( Token.Value ) );
    end;
  end;
end;

/// <summary>True when code names a used unit, or something its interface declares.</summary>
/// <param name="UnitName">The unit name as written in the uses clause.</param>
/// <param name="oNames">What the unit offers.</param>
/// <param name="oReferences">Every name the code uses; a sorted, case-insensitive list.</param>
/// <returns>True when the unit is used.</returns>
function UnitIsNamed( const UnitName: string; oNames, oReferences: TStringList ): Boolean;
begin
  // A qualified reference (UnitB.Thing) names the unit itself.
  Result            := ( oReferences.IndexOf( UnitName ) >= 0 ) or
    ( oReferences.IndexOf( Copy( UnitName, LastDelimiter( '.', UnitName ) + 1, MaxInt ) ) >= 0 );
  if not Result then
    for var sName in oNames do
      if oReferences.IndexOf( sName ) >= 0 then
        Exit( True );
end;

function TUnitAnalyzer.BringsInStartUpCode( const UnitName: string; Seen: TStringList ): Boolean;
var
  sSource, sForm    : string;
begin
  Result            := False;

  Seen.Add( UnitName );
  if not FOnResolveUnit( UnitName, sSource ) then
    Exit;

  var oUsed         := TList<TUsedUnitInfo>.Create;
  var oReferences   := CreateNameList;
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( sSource ) );
  try
    ReadUsesAndReferences( oLexer, oUsed, oReferences );
    if Assigned( FOnResolveForm ) and FOnResolveForm( UnitName, sForm ) then
      CollectFormWords( sForm, oReferences );

    for var rUsed in oUsed do
    begin
      if Seen.IndexOf( rUsed.UnitName ) >= 0 then
        Continue;
      var oExports  := GetUnitExports( rUsed.UnitName );
      if not oExports.Resolved then
        Result      := IsStartUpLibraryUnit( rUsed.UnitName )
      else if not UnitIsNamed( rUsed.UnitName, oExports.OwnNames, oReferences ) then
        Result      := oExports.MustKeep or BringsInStartUpCode( rUsed.UnitName, Seen );
      if Result then
        Exit;
    end;
  finally
    oLexer.Free;
    oReferences.Free;
    oUsed.Free;
  end;
end;

function TUnitAnalyzer.MayLinkStartUpCode( const SourceUnit: string; oUsed: TList<TUsedUnitInfo>; const UnitName: string ): Boolean;
begin
  var oSeen         := CreateNameList;
  try
    oSeen.Add( SourceUnit ); // it brings in itself, whatever lists it
    for var rOwn in oUsed do
      if not rOwn.IsConditional then
        oSeen.Add( rOwn.UnitName );
    Result          := BringsInStartUpCode( UnitName, oSeen );
  finally
    oSeen.Free;
  end;
end;

function TUnitAnalyzer.EntryMayLinkStartUpCode( const SourceUnit, Content, UnitName: string ): Boolean;
begin
  var oUsed         := TList<TUsedUnitInfo>.Create;
  var oReferences   := CreateNameList;
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( Content ) );
  try
    ReadUsesAndReferences( oLexer, oUsed, oReferences );
    Result          := MayLinkStartUpCode( SourceUnit, oUsed, UnitName );
  finally
    oLexer.Free;
    oReferences.Free;
    oUsed.Free;
  end;
end;

function TUnitAnalyzer.AnalyseSource( const FileName, Content, DfmText: string;
  out UnusedUnits: TArray<TUnusedUnitInfo> ): Boolean;
begin
  UnusedUnits       := nil;

  var oUsed         := TList<TUsedUnitInfo>.Create;
  var oReferences   := CreateNameList;
  var oLexer        := TDelphiLexer.Create( FileName, UTF8Encode( Content ) );
  try
    if ReadUsesAndReferences( oLexer, oUsed, oReferences ) then
      Exit( False );

    // Every word of the form text counts as a reference: streamed class names (object X: TFoo)
    // and identifier property values (Align = alClient) alike.
    CollectFormWords( DfmText, oReferences );

    var sSourceUnit := ChangeFileExt( ExtractFileName( FileName ), '' );
    var oUnused     := TList<TUnusedUnitInfo>.Create;
    try
      for var rUsed in oUsed do
      begin
        if rUsed.IsConditional or ( FIgnoreList.IndexOf( rUsed.UnitName ) >= 0 ) then
          Continue;

        var oExports := GetUnitExports( rUsed.UnitName );
        if not oExports.Resolved or oExports.MustKeep or ( oExports.Names.Count = 0 ) then
          Continue;

        if UnitIsNamed( rUsed.UnitName, oExports.Names, oReferences ) or ModuleIsNamed( rUsed.UnitName, oReferences ) then
          Continue;

        if MayLinkStartUpCode( sSourceUnit, oUsed, rUsed.UnitName ) then
          Continue;

        var rInfo: TUnusedUnitInfo;
        rInfo.SourceUnit := sSourceUnit;
        rInfo.SourceFileName := FileName;
        rInfo.UnusedUnit := rUsed.UnitName;
        rInfo.IsInterface := rUsed.IsInterface;
        rInfo.LineNumber := rUsed.LineNumber;
        oUnused.Add( rInfo );
      end;

      UnusedUnits   := oUnused.ToArray;
    finally
      oUnused.Free;
    end;

    Result          := True;
  finally
    oLexer.Free;
    oReferences.Free;
    oUsed.Free;
  end;
end;

function NamesNotListed( const ANames: TArray<string>; const AListed: TStrings ): TArray<string>;
begin
  Result            := nil;
  for var sName in ANames do
  begin
    var bListed     := AListed.IndexOf( sName ) >= 0;
    for var sTaken in Result do
      bListed       := bListed or SameText( sTaken, sName );
    if not bListed then
      Result        := Result + [ sName ];
  end;
end;

function IgnoreListReport( const AAdded: TArray<string> ): string;
begin
  case Length( AAdded ) of
    0: Result := 'Every selected name is already in the ignore list.';
    1: Result := Format( '"%s" added to ignore list. Re-scan to update results.', [ AAdded[ 0 ] ] );
  else
    Result          := Format( '%d names added to ignore list. Re-scan to update results.', [ Length( AAdded ) ] );
  end;
end;

end.

