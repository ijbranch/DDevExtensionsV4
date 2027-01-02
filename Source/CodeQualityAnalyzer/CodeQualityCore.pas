{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Analysis core of the Code Quality Analyser: lexes one Pascal unit and reports magic numbers,
/// hardcoded strings, commented-out code, empty and catch-all exception handlers, and creations
/// without try/finally protection.
/// </summary>
/// <remarks>
/// RTL and <c>DelphiLexer</c> only - no ToolsAPI, no VCL - so it is unit-testable outside the IDE
/// like the other <c>*Core</c> units.  The IDE plug-in ( <c>CodeQualityAnalyzer</c> ) fills a
/// <see cref="TCodeQualityOptions"/> from its persisted settings and calls
/// <see cref="AnalyzeCodeQuality"/>.
/// </remarks>
unit CodeQualityCore;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  /// <summary>Category of code-quality issue produced by the analyser.</summary>
  TIssueCategory = (
    /// <summary>Numeric literal that should be a named constant.</summary>
    icMagicNumber,
    /// <summary>String literal that should be a resource or constant.</summary>
    icHardcodedString,
    /// <summary>Block of comment text that resembles real source code.</summary>
    icCommentedCode,
    /// <summary>Empty <c>except</c> block or <c>on ... do</c> that silently swallows exceptions.</summary>
    icEmptyExcept,
    /// <summary>Generic <c>except</c> block with no <c>on E:</c> clause.</summary>
    icCatchAllException,
    /// <summary>Constructor call without try/finally protection.</summary>
    icMissingTryFinally
    );

  /// <summary>Severity classification for a <see cref="TCodeQualityIssue"/>.</summary>
  TIssueSeverity = (
    /// <summary>Informational note.</summary>
    isInfo,
    /// <summary>Warning that should be addressed.</summary>
    isWarning
    );

  /// <summary>Detected issue with full source location and supporting metadata.</summary>
  TCodeQualityIssue = record
    /// <summary>Absolute path of the file containing the issue.</summary>
    FileName: string;
    /// <summary>Bare unit name for display.</summary>
    UnitName: string;
    /// <summary>One-based line number.</summary>
    Line: Integer;
    /// <summary>Column number reported by the lexer.</summary>
    Column: Integer;
    /// <summary>Issue category.</summary>
    Category: TIssueCategory;
    /// <summary>Issue severity.</summary>
    Severity: TIssueSeverity;
    /// <summary>Human-readable description of the issue.</summary>
    Description: string;
    /// <summary>Snippet from the source illustrating the issue.</summary>
    CodePreview: string;
  end;

  /// <summary>Which checks <see cref="AnalyzeCodeQuality"/> runs, and their thresholds.</summary>
  TCodeQualityOptions = record
    /// <summary>Whether magic-number detection is active.</summary>
    CheckMagicNumbers: Boolean;
    /// <summary>Literal values exempt from the magic-number check, each already trimmed.</summary>
    MagicNumberWhitelist: TArray<string>;
    /// <summary>When set, numeric literals inside <c>[ ]</c> are exempt.</summary>
    AllowMagicInArrayIndex: Boolean;
    /// <summary>Whether hardcoded-string detection is active.</summary>
    CheckHardcodedStrings: Boolean;
    /// <summary>Minimum string length that triggers a finding.</summary>
    MinStringLength: Integer;
    /// <summary>When set, format strings ( containing <c>%s</c>, <c>%d</c>, ... ) are exempt.</summary>
    ExcludeFormatStrings: Boolean;
    /// <summary>When set, strings containing SQL keywords are exempt.</summary>
    ExcludeSQLKeywords: Boolean;
    /// <summary>Whether commented-out-code detection is active.</summary>
    CheckCommentedCode: Boolean;
    /// <summary>Heuristic score at or above which a comment is reported.</summary>
    CommentCodeThreshold: Integer;
    /// <summary>Whether empty-except detection is active, for a whole block and for each <c>on ... do</c>.</summary>
    CheckEmptyExcept: Boolean;
    /// <summary>Whether catch-all-exception detection is active.</summary>
    CheckCatchAllException: Boolean;
    /// <summary>Whether creation-without-try/finally detection is active.</summary>
    CheckMissingTryFinally: Boolean;
    /// <summary>
    /// Returns the plug-in's built-in defaults: every check on, except magic numbers and hard-coded strings.  Those two gave
    /// 98 of 100 findings on real code and hid the ones worth reading.
    /// </summary>
    /// <returns>The default options.</returns>
    class function Defaults: TCodeQualityOptions; static;
  end;

  /// <summary>What a declared type means for an object created without a clean-up.</summary>
  TDeclaredTypeKind = (
    /// <summary>A class, another name for a type, or a name declared in more than one way.</summary>
    dtkOther,
    /// <summary>A record: creating one creates no object.</summary>
    dtkRecord,
    /// <summary>An interface: what a variable of it holds is counted, and has no <c>Free</c>.</summary>
    dtkInterface );

  /// <summary>The names of the types some units declare, which of them are records or interfaces, and what each class
  /// descends from.  Units are known by their text alone, so a name is looked up without its unit.</summary>
  TDeclaredTypes = class
  private
    /// <summary>What each name is, by name in upper case.</summary>
    FKinds: TDictionary<string, TDeclaredTypeKind>;
    /// <summary>The ancestor each class or interface names first, by its own name in upper case; empty when it names none, or
    /// when two declarations of the name differ.</summary>
    FAncestors: TDictionary<string, string>;
    /// <summary>Notes one declaration.  A name declared in two ways counts as <c>dtkOther</c>.</summary>
    /// <param name="AName">The type's name, in any case.</param>
    /// <param name="AKind">What this declaration is.</param>
    procedure Note( const AName: string; AKind: TDeclaredTypeKind );
    /// <summary>Notes what one declaration descends from.</summary>
    /// <param name="AName">The type's name, in any case.</param>
    /// <param name="AAncestor">The ancestor's name without its unit; empty when it names none.</param>
    procedure NoteAncestor( const AName, AAncestor: string );
  public
    /// <summary>Starts with no type known.</summary>
    constructor Create;
    /// <summary>Frees the names.</summary>
    destructor Destroy; override;
    /// <summary>Adds the records, classes, objects and interfaces a unit declares, nested ones included: those by their own
    /// name and by that of the type around them ( <c>TOuter.TItem</c> ).</summary>
    /// <param name="ASource">The unit's UTF-8 text.</param>
    /// <param name="AInterfaceOnly">True leaves out what the unit declares in its implementation section, which no other
    /// unit can see.</param>
    procedure Add( const ASource: UTF8String; AInterfaceOnly: Boolean = False );
    /// <summary>Looks a type up by its name, without regard to case.</summary>
    /// <param name="AName">The name, without its unit and type arguments; <c>TOuter.TItem</c> for a nested type.</param>
    /// <param name="AKind">What every declaration of the name is; <c>dtkOther</c> when they differ.</param>
    /// <returns>False when none of the units declares it.</returns>
    function TryFind( const AName: string; out AKind: TDeclaredTypeKind ): Boolean;
    /// <summary>Looks up what a class descends from, by its name without regard to case.</summary>
    /// <param name="AName">The name, without its unit and type arguments; <c>TOuter.TItem</c> for a nested class.</param>
    /// <param name="AAncestor">The ancestor's name without its unit; empty when it has none or the units differ.</param>
    /// <returns>False when none of the units declares the class.</returns>
    function TryFindAncestor( const AName: string; out AAncestor: string ): Boolean;
  end;

/// <summary>Returns a human-readable label for the supplied <paramref name="Category"/>.</summary>
/// <param name="Category">The category to name.</param>
/// <returns>The label shown in the results list and the category filter.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The value is no category.</exception>
function IssueCategoryToString( Category: TIssueCategory ): string;
/// <summary>Returns a human-readable label for the supplied <paramref name="Severity"/>.</summary>
/// <param name="Severity">The severity to name.</param>
/// <returns>The label shown in the results list and the severity filter.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The value is no severity.</exception>
function IssueSeverityToString( Severity: TIssueSeverity ): string;

const
  /// <summary>The filter entry that lets every category or severity through.</summary>
  cAllIssues        = '(All)';
  /// <summary>Number of cells in one row of the results list.</summary>
  cIssueColumnCount = 6;

/// <summary>The text of one cell of the results list.</summary>
/// <param name="Issue">The issue the row shows.</param>
/// <param name="Column">0 = unit, 1 = line, 2 = category, 3 = severity, 4 = description, 5 = file.</param>
/// <returns>The cell's text.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">There is no such column.</exception>
function IssueCell( const Issue: TCodeQualityIssue; Column: Integer ): string;
/// <summary>The issues a filter lets through.</summary>
/// <param name="Issues">All issues found.</param>
/// <param name="Category">A category label, or <c>cAllIssues</c>.</param>
/// <param name="Severity">A severity label, or <c>cAllIssues</c>.</param>
/// <returns>Their indexes in <paramref name="Issues"/>, in that order.</returns>
function FilterIssues( const Issues: TArray<TCodeQualityIssue>; const Category, Severity: string ): TArray<Integer>;
/// <summary>The line under the results list after a scan.</summary>
/// <param name="Shown">How many issues the filters let through.</param>
/// <param name="Total">How many were found.</param>
/// <param name="Filtered">True when a filter is on.</param>
/// <param name="ProjectName">The project scanned.</param>
/// <param name="Unread">Its files that could not be read; the text names the first three.</param>
/// <returns>The text.</returns>
function IssueSummary( Shown, Total: Integer; Filtered: Boolean; const ProjectName: string; const Unread: TArray<string> ): string;
/// <summary>Sorts rows by one column, the line by value; rows that are equal there keep the order they were found in.</summary>
/// <param name="Issues">All issues found.</param>
/// <param name="Rows">Indexes in <paramref name="Issues"/>; sorted in place.</param>
/// <param name="Column">The column, as in <see cref="IssueCell"/>.</param>
/// <param name="Ascending">False sorts from Z to A.</param>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">There is no such column, and two or more rows to compare.</exception>
procedure SortIssues( const Issues: TArray<TCodeQualityIssue>; var Rows: TArray<Integer>; Column: Integer; Ascending: Boolean );
/// <summary>Finds the row whose unit name starts with the letters typed, without regard to case.</summary>
/// <param name="Issues">All issues found.</param>
/// <param name="Rows">The rows shown, as indexes in <paramref name="Issues"/>.</param>
/// <param name="Prefix">The letters typed.</param>
/// <param name="Start">The row to begin at; a negative one is the first, as in the list view's own messages.</param>
/// <param name="Wrap">True goes on at the first row after the last one.</param>
/// <returns>The row number, or -1 when there is none.</returns>
function FindIssueRow( const Issues: TArray<TCodeQualityIssue>; const Rows: TArray<Integer>; const Prefix: string;
  Start: Integer; Wrap: Boolean ): Integer;

/// <summary>
/// Tokenises <paramref name="Source"/> with the Delphi lexer and returns every issue the checks
/// switched on in <paramref name="Options"/> detect.
/// </summary>
/// <param name="Source">UTF-8 source text to analyse.</param>
/// <param name="FileName">Absolute path of the source file ( used for report metadata ).</param>
/// <param name="Options">Which checks run, and their thresholds.</param>
/// <param name="ProjectTypes">The types the project's units declare, so that a record of another unit is not taken for an
/// object; nil when only this unit's own are known.</param>
/// <param name="LibraryTypes">The types declared by the units outside the project that it uses; asked last, so a name the
/// project declares itself keeps its meaning.  May be nil.</param>
/// <returns>Array of <see cref="TCodeQualityIssue"/> values; empty when no issues are found.</returns>
function AnalyzeCodeQuality( const Source: UTF8String; const FileName: string; const Options: TCodeQualityOptions;
  ProjectTypes: TDeclaredTypes = nil; LibraryTypes: TDeclaredTypes = nil ): TArray<TCodeQualityIssue>;

implementation

uses
  System.StrUtils, DelphiLexer, ResultRows;

const
  /// <summary>RTL records ( and the dynamic array <c>TArray&lt;T&gt;</c> ) with a <c>Create</c>: assigning one creates no
  /// object, so it needs no try/finally.  Only names no class is likely to share; System.Math.Vectors' TVector, for one,
  /// is left out.</summary>
  cRecordsWithCreate: array[ 0..28 ] of string = (
    // System.Types, System.UITypes
    'TPoint', 'TPointF', 'TSmallPoint', 'TRect', 'TRectF', 'TSize', 'TSizeF', 'TAlphaColorF',
    // System, System.SysUtils, System.Generics.Collections
    'TArray', 'TPair', 'TGUID', 'TFormatSettings',
    // Others
    'TPoint3D', 'TPtrWrapper', 'TLightweightMREW', 'TNameValuePair', 'TNetEndpoint',
    'TRegEx', 'Tuple', 'TStopwatch', 'TTimeSpan', 'TRttiContext', 'TSpinLock',
    'THashMD5', 'THashSHA1', 'THashSHA2', 'THashBobJenkins', 'THashFNV1a32', 'THashFNV1a64' );

  /// <summary>Component classes many others descend from, known without the source of their units.</summary>
  cComponentClasses: array[ 0..11 ] of string = (
    'TComponent', 'TControl', 'TGraphicControl', 'TWinControl', 'TCustomControl', 'TCustomForm', 'TForm', 'TCustomFrame',
    'TFrame', 'TDataModule', 'TDataSet', 'TBasicAction' );

  /// <summary>How many ancestors are followed; more means they go in a circle.</summary>
  cMaxAncestors     = 50;

{ TCodeQualityOptions }

class function TCodeQualityOptions.Defaults: TCodeQualityOptions;
begin
  Result            := Default( TCodeQualityOptions );
  Result.CheckMagicNumbers := False;
  Result.MagicNumberWhitelist := [ '0', '1', '-1', '2', '10', '100', '1000' ];
  Result.AllowMagicInArrayIndex := True;
  Result.CheckHardcodedStrings := False;
  Result.MinStringLength := 3;
  Result.ExcludeFormatStrings := True;
  Result.ExcludeSQLKeywords := True;
  Result.CheckCommentedCode := True;
  Result.CommentCodeThreshold := 3;
  Result.CheckEmptyExcept := True;
  Result.CheckCatchAllException := True;
  Result.CheckMissingTryFinally := True;
end;

function IssueCategoryToString( Category: TIssueCategory ): string;
begin
  case Category of
    icMagicNumber: Result := 'Magic Number';
    icHardcodedString: Result := 'Hardcoded String';
    icCommentedCode: Result := 'Commented Code';
    icEmptyExcept: Result := 'Empty Except';
    icCatchAllException: Result := 'Catch-All Exception';
    icMissingTryFinally: Result := 'Missing Try/Finally';
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown issue category %d', [ Ord( Category ) ] );
  end;
end;

function IssueSeverityToString( Severity: TIssueSeverity ): string;
begin
  case Severity of
    isInfo: Result  := 'Info';
    isWarning: Result := 'Warning';
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown issue severity %d', [ Ord( Severity ) ] );
  end;
end;

type
  /// <summary>What an open structural block is.</summary>
  TQABlockKind = (
    /// <summary>A begin, case or asm block.</summary>
    qabOther,
    /// <summary>A try block.</summary>
    qabTry,
    /// <summary>The body of a class, record, object or interface type.</summary>
    qabType
    );

  /// <summary>One open structural block ( begin/case/record/class/asm/try... ), so that each 'end' is matched to the
  /// construct it actually closes.</summary>
  TQABlock = record
    /// <summary>What opened the block.</summary>
    Kind: TQABlockKind;
    /// <summary>This try block has an 'except' section.</summary>
    HadExcept: Boolean;
    /// <summary>Currently inside the except ( not finally ) section.</summary>
    InExcept: Boolean;
    /// <summary>In the except or finally section: where an object is cleaned up.</summary>
    InCleanup: Boolean;
    /// <summary>1-based line of the 'except'.</summary>
    ExceptStartLine: Integer;
    /// <summary>The except section holds at least one statement.</summary>
    ExceptHasStatements: Boolean;
    /// <summary>The except section holds an 'on' clause.</summary>
    ExceptHasOnClause: Boolean;
    /// <summary>A bare "raise" at the except section's own level: cleanup, then pass it on.</summary>
    ExceptReraises: Boolean;
  end;

  /// <summary>A name one of the open routines declares.</summary>
  TQALocal = record
    /// <summary>The variable or parameter.</summary>
    Name: string;
    /// <summary>The type it is declared with, or takes from its first value; empty when that is not known.</summary>
    TypeName: string;
    /// <summary>A parameter: its type counts, but the routine need not free what is assigned to it.</summary>
    IsParameter: Boolean;
    /// <summary>A number of its own, from 1: two blocks can each declare a variable of one name.</summary>
    Id: Integer;
  end;

  /// <summary>One creation that waits for what protects it.</summary>
  TQAPendingCreate = record
    /// <summary>The variable the object was assigned to.</summary>
    Name: string;
    /// <summary>Which declaration of that name it was ( <see cref="TQALocal.Id"/> ); 0 when none is known.</summary>
    LocalId: Integer;
    /// <summary>1-based line of the assignment.</summary>
    Line: Integer;
    /// <summary>Created with a try block open: the cleanup section of that one may free it, not only a try of its own.</summary>
    InTry: Boolean;
    /// <summary>The object was raised, and its variable not used since: not reported.</summary>
    Raised: Boolean;
    /// <summary>Whether it waits for this variable.</summary>
    /// <param name="AName">The variable's name.</param>
    /// <param name="ALocalId">Its declaration.</param>
    /// <returns>True when name and declaration are the same.</returns>
    function IsOf( const AName: string; ALocalId: Integer ): Boolean;
  end;

  /// <summary>One run of the analyser over one unit.  Each token goes first to the trackers ( sections, blocks,
  /// locals ), whose state the checks share, and to the checks that are switched on.</summary>
  TCodeQualityAnalysis = class
  private
    /// <summary>Which checks run, and their thresholds.</summary>
    FOptions: TCodeQualityOptions;
    /// <summary>The unit's file.</summary>
    FFileName: string;
    /// <summary>The unit's name, for display.</summary>
    FUnitName: string;
    /// <summary>The issues found so far.</summary>
    FResults: TList<TCodeQualityIssue>;
    /// <summary>The types the unit declares itself.</summary>
    FOwnTypes: TDeclaredTypes;
    /// <summary>The types the project's units declare; the caller's, and nil when it gave none.</summary>
    FProjectTypes: TDeclaredTypes;
    /// <summary>The types of the units outside the project that it uses; the caller's, and nil when it gave none.</summary>
    FLibraryTypes: TDeclaredTypes;

    /// <summary>The lexer over the unit, while it runs.</summary>
    FLexer: TDelphiLexer;
    /// <summary>The current token.</summary>
    FToken: TToken;
    /// <summary>The code token before FToken; comments and directives are never stored.</summary>
    FPrevToken: TToken;
    /// <summary>The code token before FPrevToken, to see whether an assignment target is qualified.</summary>
    FPrevPrevToken: TToken;

    /// <summary>Past the unit's 'implementation'.</summary>
    FInImplementation: Boolean;
    /// <summary>In a const section, or an inline const.</summary>
    FInConstSection: Boolean;
    /// <summary>Tokens read since the ';' of a constant: 1 the ';', 2 a name; 0 inside a declaration.</summary>
    FConstStep: Integer;
    /// <summary>In a resourcestring section.</summary>
    FInResourceString: Boolean;
    /// <summary>In a uses or exports clause or after a routine's <c>external</c>: the names, indexes and strings there belong
    /// to the clause.</summary>
    FInFileClause: Boolean;
    /// <summary>Parenthesis nesting ( to ignore 'const' parameter modifiers ).</summary>
    FParenDepth: Integer;
    /// <summary>[] nesting ( literals inside an index are treated as array indices ).</summary>
    FBracketDepth: Integer;

    /// <summary>The open blocks; only the first FBlockCount are in use.</summary>
    FBlocks: TArray<TQABlock>;
    /// <summary>Number of open blocks.</summary>
    FBlockCount: Integer;
    /// <summary>How many of the open blocks are try blocks.</summary>
    FOpenTryCount: Integer;
    /// <summary>1-based line of the <c>on</c> whose <c>do</c> is still to come; 0 when there is none.</summary>
    FHandlerLine: Integer;
    /// <summary>A class or interface opener whose body is not confirmed yet.</summary>
    FTypeHeaderPending: Boolean;
    /// <summary>Parenthesis nesting at that opener: deeper is its ancestor list.</summary>
    FTypeHeaderParenDepth: Integer;

    /// <summary>Creations waiting for their try.</summary>
    FPendingCreates: TList<TQAPendingCreate>;
    /// <summary>Target of the assignment being read; empty when its owner frees it.</summary>
    FLastAssignedVar: string;
    /// <summary>1-based line of that assignment.</summary>
    FLastAssignedLine: Integer;
    /// <summary>The last name read in that assignment outside type arguments: before .Create, the type created.</summary>
    FAssignedType: string;
    /// <summary>The name before it, when a point joins them: the outer type, or the unit; else empty.</summary>
    FAssignedOuter: string;
    /// <summary>Nesting of the type arguments being read ( <c>TPair&lt;string, Integer&gt;</c> ).</summary>
    FTypeArgumentDepth: Integer;
    /// <summary>How many brackets are open in the assigned value whose content is not the value itself: a call's
    /// parameters, an index, an array.  Those of a cast do not count.</summary>
    FValueNesting: Integer;
    /// <summary>How many casts and grouping parentheses are open around the part of the value being read.</summary>
    FCastDepth: Integer;
    /// <summary>The cast depth at which the value became an operand or a list, no longer the object assigned; -1 while it is
    /// not.  It ends with the cast: "TFooClass( Base + 1 ).Create" goes on with the value.</summary>
    FOperandDepth: Integer;
    /// <summary>How many conditional expressions of the value still await their <c>else</c>.</summary>
    FValueConditions: Integer;
    /// <summary>After a pending .Create: 1 awaits "(", 2 the owner, 3 the ")" of Create( Self ), 4 what follows a
    /// component's owner.</summary>
    FOwnerStep: Integer;
    /// <summary>The class of that .Create is known to be a component, so its first parameter is taken for its owner.</summary>
    FCreatesComponent: Boolean;

    /// <summary>Parameters and local variables of the open routines ( var sections and inline vars ), so a local named
    /// like a field ( FS ) is still tracked.  The innermost declaration of a name is the last one.</summary>
    FLocals: TList<TQALocal>;
    /// <summary>The last <see cref="TQALocal.Id"/> given out.</summary>
    FLastLocalId: Integer;
    /// <summary>Index in FLocals of the first name of the declaration being read.</summary>
    FDeclarationStart: Integer;
    /// <summary>After the colon of a local's declaration, while its type's name is read.</summary>
    FInLocalType: Boolean;
    /// <summary>Per routine heading, where its locals start in FLocals.</summary>
    FMarks: TList<Integer>;
    /// <summary>Per open anonymous method with parameters: the block count at its heading, and where its names start in
    /// FLocals.</summary>
    FAnonymousMarks: TList<TPair<Integer, Integer>>;
    /// <summary>In a var section ( outside any code ).</summary>
    FInVarSection: Boolean;
    /// <summary>Between an inline var and its ':' or ':='.</summary>
    FInInlineVar: Boolean;
    /// <summary>Between the colon and the ':=' or ';' of an inline var that names its type.</summary>
    FInlineTyped: Boolean;
    /// <summary>A routine body's begin / asm is open.</summary>
    FBodyOpen: Boolean;

    procedure AddIssue( ALine, AColumn: Integer; ACategory: TIssueCategory; ASeverity: TIssueSeverity;
      const ADescription, ACodePreview: string );
    function IsInWhitelist( const Value: string ): Boolean;
    /// <summary>Adds a name to those of the open routines, its type not known yet.</summary>
    /// <param name="AName">The variable or parameter.</param>
    /// <param name="AIsParameter">True for a parameter.</param>
    procedure AddLocal( const AName: string; AIsParameter: Boolean );
    /// <summary>The declaration a name stands for here.</summary>
    /// <param name="AName">The name.</param>
    /// <returns>Its <see cref="TQALocal.Id"/>, or 0 when no open routine declares it.</returns>
    function LocalIdOf( const AName: string ): Integer;
    /// <summary>Gives the names one declaration lists ( <c>A, B: TFoo</c> ) their type.</summary>
    /// <param name="AFirst">Index in FLocals of the first of them; the others are all that follow it.</param>
    /// <param name="ATypeName">The type's name.</param>
    procedure SetLocalType( AFirst: Integer; const ATypeName: string );
    /// <summary>Reads a type's name ahead, with a unit's or an outer type's name before it.</summary>
    /// <param name="AIndex">Index of its first token in the lexer's list; moved to the token after the name, -1 at the
    /// end of the source.</param>
    /// <returns>The last part of the name; empty when no name stands there.</returns>
    function ReadTypeName( var AIndex: Integer ): string;
    /// <summary>Drops the names from an index on, and with them a declaration that was never finished.</summary>
    /// <param name="ACount">How many names stay.</param>
    procedure DropLocals( ACount: Integer );
    /// <summary>At the heading of a routine or an anonymous method: adds the parameters it lists, with their types.</summary>
    procedure AddParameters;
    /// <summary>At the <c>:=</c> of an inline var without a type: the type its value gives it, as far as the routine tells.</summary>
    /// <returns>The type of the parameter or local that is the whole value, or the one after an <c>as</c> that ends it;
    /// otherwise empty.</returns>
    function TypeOfValue: string;
    function IsLocal( const Name: string ): Boolean;
    function IsInterfaceLocal( const Name: string ): Boolean;
    function IsOwnerHeldTarget( const Name: string; Qualified: Boolean ): Boolean;
    function InExceptSection: Boolean;
    /// <summary>Whether nothing is done in the statement that starts at a token: <c>;</c>, a <c>begin</c> with nothing before
    /// its <c>end</c>, or the end of what is around it.</summary>
    /// <param name="AIndex">Index of the token in the lexer's list.</param>
    /// <param name="AToSectionEnd">True to look at every statement up to the <c>end</c> of what is around it.</param>
    /// <returns>False also when a directive stands in it: an include file or the other branch may hold code.</returns>
    function IsEmptyStatement( AIndex: Integer; AToSectionEnd: Boolean = False ): Boolean;
    /// <summary>The next token that is neither a comment nor a directive, read ahead without moving on.</summary>
    /// <param name="AIndex">Index in the lexer's list to look after.</param>
    /// <returns>Its index; -1 at the end of the source.</returns>
    function NextCodeToken( AIndex: Integer ): Integer;
    /// <summary>Whether the <c>on</c> clause that ends at the current <c>do</c> is for <c>Exception</c> or <c>TObject</c>, so for
    /// every error.</summary>
    /// <returns>False when it names a more particular class.</returns>
    function HandlesEveryException: Boolean;
    /// <summary>At the <c>do</c> of an <c>on</c> clause: reports it when no statement follows.  As in an empty
    /// <c>except</c>, a comment is no statement.  One that swallows every error is a warning, one for a particular class only
    /// a remark: that is mostly deliberate.</summary>
    procedure CheckOnHandler;
    procedure PushBlock( AKind: TQABlockKind );
    function PopBlock: TQABlock;

    procedure EnterImplementation;
    function IsNamedHeading: Boolean;
    procedure ResyncAtHeading;
    procedure ReportPendingCreates;
    /// <summary>Drops the creations that wait for a variable.</summary>
    /// <param name="AName">The variable.</param>
    /// <param name="ALocalId">Its declaration.</param>
    /// <param name="AInTryOnly">True to keep those made with no try block open.</param>
    procedure DropPendingCreates( const AName: string; ALocalId: Integer; AInTryOnly: Boolean );
    /// <summary>Drops the creations whose object was raised.</summary>
    /// <param name="AName">The variable; empty: every one.</param>
    /// <param name="ALocalId">Its declaration.</param>
    procedure DropRaisedCreates( const AName: string = ''; ALocalId: Integer = 0 );
    /// <summary>Notes whether the objects of a variable were raised.</summary>
    /// <param name="AName">The variable.</param>
    /// <param name="ALocalId">Its declaration.</param>
    /// <param name="ARaised">True at a <c>raise</c>, False when it is used after one that did not come about.</param>
    procedure MarkRaised( const AName: string; ALocalId: Integer; ARaised: Boolean );
    /// <summary>Whether an except or finally section is open.</summary>
    /// <returns>True also inside a statement nested in one.</returns>
    function InCleanupSection: Boolean;
    /// <summary>At the name of a variable whose creation waits for a try: drops it when the object is raised ( and not used
    /// again ) or frees itself ( <c>FreeOnTerminate := True</c> ).  One created inside an open try is dropped as well when it is freed in a cleanup section, or
    /// when it goes to somebody else ( returned, assigned, a parameter ).</summary>
    procedure TrackWaitingCreation;
    procedure TrackNesting;
    procedure TrackConstSections;
    procedure TrackTypeHeader;
    procedure TrackBlocks;
    procedure TrackLocals;
    procedure CheckMagicNumber;
    procedure CheckHardcodedString;
    procedure CheckCommentedCode;
    procedure CheckClosedHandler( const ABlock: TQABlock );
    procedure SkipOwnedCreation;
    /// <summary>Follows the value being assigned to <c>FLastAssignedVar</c>, to tell the object assigned from one created
    /// inside a call, an index, an array or an operator.</summary>
    procedure TrackAssignedValue;
    /// <summary>At an opening parenthesis of the assigned value: whether what it holds is still that value.</summary>
    /// <returns>True for a cast and for grouping parentheses; False for a call's.</returns>
    function IsCastOrGrouping: Boolean;
    /// <summary>Notes that the value is an operand or a list, unless that is inside a call, an index or an array.</summary>
    procedure ValueIsOperand;
    /// <summary>At the <c>then</c> or <c>else</c> of a conditional expression: the value starts afresh.</summary>
    procedure StartBranch;
    /// <summary>What a type is: the unit's own declaration counts first, then the project's, then the list of well-known
    /// records ( and the dynamic array ), then the libraries'.</summary>
    /// <param name="AName">The type's name, without its unit.</param>
    /// <param name="AOuter">What stands before the name and a point: the type around a nested one, or a unit; else empty.</param>
    /// <returns><c>dtkOther</c> also for a type nobody knows.</returns>
    function DeclaredKind( const AName: string; const AOuter: string = '' ): TDeclaredTypeKind;
    /// <summary>Whether a class descends from <c>TComponent</c>, as far as the units read declare its ancestors.</summary>
    /// <param name="AName">The class's name, without its unit.</param>
    /// <param name="AOuter">What stands before the name and a point: the type around a nested one, or a unit; else empty.</param>
    /// <returns>False also for a class nobody knows.</returns>
    function IsComponent( const AName, AOuter: string ): Boolean;
    procedure CheckCreations;
  public
    /// <summary>Prepares one run.</summary>
    /// <param name="AFileName">The unit's file, for the issues' metadata.</param>
    /// <param name="AOptions">Which checks run, and their thresholds.</param>
    /// <param name="AProjectTypes">The types the project's units declare, or nil; it stays the caller's.</param>
    /// <param name="ALibraryTypes">Those of the units outside the project that it uses, or nil; it stays the caller's.</param>
    constructor Create( const AFileName: string; const AOptions: TCodeQualityOptions;
      AProjectTypes, ALibraryTypes: TDeclaredTypes );
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Analyses the unit.</summary>
    /// <param name="ASource">Its UTF-8 text.</param>
    /// <returns>Every issue found, in source order.</returns>
    function Run( const ASource: UTF8String ): TArray<TCodeQualityIssue>;
  end;

function IsFormatString( const S: string ): Boolean;
begin
  Result          := ( Pos( '%s', S ) > 0 ) or ( Pos( '%d', S ) > 0 ) or
    ( Pos( '%f', S ) > 0 ) or ( Pos( '%g', S ) > 0 ) or
    ( Pos( '%n', S ) > 0 ) or ( Pos( '%x', S ) > 0 ) or
    ( Pos( '%e', S ) > 0 ) or ( Pos( '%.', S ) > 0 ) or
    ( Pos( '%0', S ) > 0 ) or ( Pos( '%1', S ) > 0 ) or
    ( Pos( '%2', S ) > 0 ) or ( Pos( '%3', S ) > 0 );
end;

function IsSQLKeyword( const S: string ): Boolean;
var
  UpperS          : string;
begin
  UpperS          := UpperCase( Trim( S ) );
  Result          := ( Pos( 'SELECT ', UpperS ) > 0 ) or ( Pos( 'INSERT ', UpperS ) > 0 ) or
    ( Pos( 'UPDATE ', UpperS ) > 0 ) or ( Pos( 'DELETE ', UpperS ) > 0 ) or
    ( Pos( 'FROM ', UpperS ) > 0 ) or ( Pos( 'WHERE ', UpperS ) > 0 ) or
    ( Pos( 'CREATE ', UpperS ) > 0 ) or ( Pos( 'DROP ', UpperS ) > 0 ) or
    ( Pos( 'ALTER ', UpperS ) > 0 ) or ( Pos( 'ORDER BY', UpperS ) > 0 ) or
    ( Pos( 'GROUP BY', UpperS ) > 0 ) or ( Pos( 'INNER JOIN', UpperS ) > 0 ) or
    ( Pos( 'LEFT JOIN', UpperS ) > 0 ) or ( Pos( 'RIGHT JOIN', UpperS ) > 0 );
end;

function IsFilePath( const S: string ): Boolean;
begin
  Result          := ( Pos( ':\', S ) > 0 ) or ( Pos( '/', S ) = 1 ) or
    ( Pos( '.\', S ) = 1 ) or ( Pos( './', S ) = 1 ) or
    ( Pos( '\', S ) = 1 ) or ( Pos( '..\', S ) > 0 ) or ( Pos( '../', S ) > 0 );
end;

function HasEndInCodeShape( const Text: string ): Boolean;
// Text lower case; True when the word end is followed by ';' or else, or by the '.' that ends
// the text, as code has it.
var
  iPos            : Integer;
  iAfter          : Integer;
begin
  Result          := False;
  iPos            := Pos( 'end', Text );
  while iPos > 0 do
  begin
    iAfter        := iPos + 3;
    if ( iPos = 1 ) or not CharInSet( Text[ iPos - 1 ], [ 'a'..'z', '0'..'9', '_' ] ) then
    begin
      while ( iAfter <= Length( Text ) ) and ( Text[ iAfter ] = ' ' ) do
        Inc( iAfter );
      if ( iAfter <= Length( Text ) ) and ( Text[ iAfter ] = ';' ) then
        Exit( True );
      // end. closes a unit, so it ends the text too ( "to the end. Then ..." is prose ).
      if ( iAfter <= Length( Text ) ) and ( Text[ iAfter ] = '.' ) and ( Trim( Copy( Text, iAfter + 1, MaxInt ) ) = '' ) then
        Exit( True );
      if ( Copy( Text, iAfter, 4 ) = 'else' ) and ( iAfter > iPos + 3 ) and
        ( ( iAfter + 4 > Length( Text ) ) or not CharInSet( Text[ iAfter + 4 ], [ 'a'..'z', '0'..'9', '_' ] ) ) then
        Exit( True );
    end;
    iPos          := Pos( 'end', Text, iPos + 1 );
  end;
end;

function ContainsWord( const Text, Word: string ): Boolean;
// Text and Word lower case; True when Word occurs with no identifier character either side.
var
  iPos            : Integer;
  iAfter          : Integer;
begin
  Result          := False;
  iPos            := Pos( Word, Text );
  while iPos > 0 do
  begin
    iAfter        := iPos + Length( Word );
    if ( ( iPos = 1 ) or not CharInSet( Text[ iPos - 1 ], [ 'a'..'z', '0'..'9', '_' ] ) ) and
      ( ( iAfter > Length( Text ) ) or not CharInSet( Text[ iAfter ], [ 'a'..'z', '0'..'9', '_' ] ) ) then
      Exit( True );
    iPos          := Pos( Word, Text, iPos + 1 );
  end;
end;

function CalculateCodeScore( const Comment: string ): Integer;
// Keywords alone are prose ( "the beginning", "this function returns" ): they score only when
// the comment also carries Pascal statement punctuation, a ';' or ':='.
var
  Lines           : TStringList;
  Line            : string;
  Lower           : string;
  SemicolonLines  : Integer;
  HasPunctuation  : Boolean;
begin
  Result          := 0;
  SemicolonLines  := 0;
  Lower           := LowerCase( Comment );
  HasPunctuation  := ( Pos( ';', Comment ) > 0 ) or ( Pos( ':=', Comment ) > 0 );

  // Assignment operator
  if Pos( ':=', Comment ) > 0 then
    Inc( Result, 3 );

  if HasPunctuation then
  begin
    // Begin/end keywords ( end only as code has it: "the end case; see X" is prose )
    if ContainsWord( Lower, 'begin' ) or HasEndInCodeShape( Lower ) then
      Inc( Result, 3 );

    // Control flow
    if ContainsWord( Lower, 'if' ) and ContainsWord( Lower, 'then' ) then
      Inc( Result, 2 );

    // Procedure/function declarations
    if ContainsWord( Lower, 'procedure' ) or ContainsWord( Lower, 'function' ) then
      Inc( Result, 3 );

    // Variable declarations (Name: TType pattern)
    if Pos( ': T', Comment ) > 0 then
      Inc( Result, 2 );
  end;

  // Count lines ending with semicolons
  Lines           := TStringList.Create;
  try
    Lines.Text    := Comment;
    for Line in Lines do
    begin
      if ( Length( Trim( Line ) ) > 0 ) and
        ( Trim( Line )[ Length( Trim( Line ) ) ] = ';' ) then
        Inc( SemicolonLines );
    end;
    Inc( Result, SemicolonLines );
  finally
    Lines.Free;
  end;
end;

{ TDeclaredTypes }

constructor TDeclaredTypes.Create;
begin
  inherited Create;
  FKinds            := TDictionary<string, TDeclaredTypeKind>.Create;
  FAncestors        := TDictionary<string, string>.Create;
end;

destructor TDeclaredTypes.Destroy;
begin
  FAncestors.Free;
  FKinds.Free;
  inherited Destroy;
end;

procedure TDeclaredTypes.Note( const AName: string; AKind: TDeclaredTypeKind );
// A name that is a record in one place and something else in another is neither: a leak reported too often is better
// than one not reported.
begin
  var sKey          := AName.TrimLeft( [ '&' ] ).ToUpper;
  var eKnown        : TDeclaredTypeKind;
  if FKinds.TryGetValue( sKey, eKnown ) and ( eKnown <> AKind ) then
    FKinds[ sKey ]  := dtkOther
  else
    FKinds.AddOrSetValue( sKey, AKind );
end;

procedure TDeclaredTypes.NoteAncestor( const AName, AAncestor: string );
begin
  var sKey          := AName.TrimLeft( [ '&' ] ).ToUpper;
  var sKnown        : string;
  if FAncestors.TryGetValue( sKey, sKnown ) and not SameText( sKnown, AAncestor ) then
    FAncestors[ sKey ] := ''
  else
    FAncestors.AddOrSetValue( sKey, AAncestor );
end;

procedure TDeclaredTypes.Add( const ASource: UTF8String; AInterfaceOnly: Boolean );
// Looks for "Name = [packed] record" and the like, with or without type parameters after the name.  Another name for a
// type counts as a record only when the type is a well-known one.
var
  oOuter            : TStringList; // the types whose bodies are open; empty for a record without a name
  sHeader           : string; // the class or interface whose heading is being read, up to its body or semicolon
  sAncestor         : string;
  iParens           : Integer; // open around its ancestors
  bAncestorRead     : Boolean;

  procedure NoteType( const AName: string; AKind: TDeclaredTypeKind );
  begin
    Note( AName, AKind );
    if ( oOuter.Count > 0 ) and ( oOuter[ oOuter.Count - 1 ] <> '' ) then
      Note( oOuter[ oOuter.Count - 1 ] + '.' + AName, AKind );
  end;

  procedure OpenHeader( const AName: string );
  begin
    sHeader         := AName;
    sAncestor       := '';
    iParens         := 0;
    bAncestorRead   := False;
  end;

  procedure NoteHeaderAncestor;
  begin
    NoteAncestor( sHeader, sAncestor );
    if ( oOuter.Count > 0 ) and ( oOuter[ oOuter.Count - 1 ] <> '' ) then
      NoteAncestor( oOuter[ oOuter.Count - 1 ] + '.' + sHeader, sAncestor );
  end;

  { Reads a token of a heading: "sealed ( TBase, IFoo )".  False when it is no part of it, and the heading ended before. }
  function ReadHeader( AToken: TToken ): Boolean;
  begin
    if iParens > 0 then
    begin
      case AToken.Kind of
        tkLParan:
          Inc( iParens );
        tkRParan:
          Dec( iParens );
        tkComma, tkLessThan:
          bAncestorRead := True;
      else
        if AToken.IsFreeUsableIdent and not bAncestorRead then
          sAncestor := string( AToken.Value ); // of "Unit.TBase" the last part
      end;
      Exit( True );
    end;

    case AToken.Kind of
      tkLParan:
        begin
          iParens   := 1;
          Exit( True );
        end;
      tkI_sealed, tkI_abstract, tkI_helper:
        Exit( True );
      tkI_of: // "class of TBase"
        ;
      tkSemicolon: // "class;" is a forward declaration, "class( TBase );" has no body
        if sAncestor <> '' then
          NoteHeaderAncestor;
    else
      NoteHeaderAncestor;
      oOuter.Add( sHeader );
    end;
    sHeader         := '';
    Result          := False;
  end;

begin
  OpenHeader( '' );
  var sName         := '';
  var sAliased      := ''; // the type another name is given to
  var iDepth        := 0; // nesting of the type parameters being read
  var bAfterEqual   := False;
  var Token         : TToken;
  var Lexer         : TDelphiLexer := nil;
  oOuter            := TStringList.Create;
  try
    Lexer           := TDelphiLexer.Create( '', ASource );
    while Lexer.NextToken( Token ) do
    begin
      if Token.Kind in [ tkComment, tkDirective ] then
        Continue;
      if AInterfaceOnly and ( Token.Kind = tkI_implementation ) then
        Break;

      if ( sHeader <> '' ) and ReadHeader( Token ) then
        Continue;
      if ( Token.Kind = tkI_end ) and ( oOuter.Count > 0 ) then
        oOuter.Delete( oOuter.Count - 1 )
      else if ( Token.Kind = tkI_record ) and ( iDepth = 0 ) and not bAfterEqual then
        oOuter.Add( '' ); // "F: record"

      if iDepth > 0 then
        case Token.Kind of
          tkLessThan:
            Inc( iDepth );
          tkGreaterThan:
            Dec( iDepth );
          tkGreaterEqualThan: // "TBox<T>= record"
            begin
              Dec( iDepth );
              bAfterEqual := iDepth = 0;
            end;
          tkComma, tkColon, tkSemicolon, tkQualifier, tkI_class, tkI_record, tkI_constructor, tkI_interface, tkI_string:
            ; // names and constraints
        else
          if not Token.IsFreeUsableIdent then
          begin
            // It was a comparison
            iDepth  := 0;
            sName   := '';
          end;
        end
      else if bAfterEqual then
      begin
        if Token.Kind = tkQualifier then
          sAliased  := '' // "TItem = Unit.TListItem": the last part counts
        else if Token.IsFreeUsableIdent and ( sAliased = '' ) then
          sAliased  := string( Token.Value )
        else if not ( Token.Kind in [ tkI_packed, tkI_type ] ) then // also the "deprecated" after the name
        begin
          if sAliased = '' then
          begin
            case Token.Kind of
              tkI_record:
                begin
                  NoteType( sName, dtkRecord );
                  oOuter.Add( sName );
                end;
              tkI_interface, tkI_dispinterface:
                begin
                  NoteType( sName, dtkInterface );
                  OpenHeader( sName );
                end;
              tkI_class, tkI_object:
                begin
                  NoteType( sName, dtkOther );
                  OpenHeader( sName );
                end;
            end; // any other type is none a Create can be called on
          end
          else if not SameText( sAliased, sName ) then // "TPoint = System.Types.TPoint" says nothing new
            if MatchText( sAliased, cRecordsWithCreate ) then
              NoteType( sName, dtkRecord )
            else
              NoteType( sName, dtkOther );
          bAfterEqual := False;
          sAliased  := '';
          sName     := '';
        end;
      end
      else if ( Token.Kind = tkLessThan ) and ( sName <> '' ) then
        iDepth      := 1
      else if ( Token.Kind = tkEqual ) and ( sName <> '' ) then
        bAfterEqual := True
      else if Token.IsFreeUsableIdent then
        sName       := string( Token.Value )
      else
        sName       := '';
    end;
  finally
    Lexer.Free;
    oOuter.Free;
  end;
end;

function TDeclaredTypes.TryFind( const AName: string; out AKind: TDeclaredTypeKind ): Boolean;
begin
  Result            := FKinds.TryGetValue( AName.TrimLeft( [ '&' ] ).ToUpper, AKind );
end;

function TDeclaredTypes.TryFindAncestor( const AName: string; out AAncestor: string ): Boolean;
begin
  Result            := FAncestors.TryGetValue( AName.TrimLeft( [ '&' ] ).ToUpper, AAncestor );
end;

{ TQAPendingCreate }

function TQAPendingCreate.IsOf( const AName: string; ALocalId: Integer ): Boolean;
begin
  Result            := ( LocalId = ALocalId ) and SameText( Name, AName );
end;

{ TCodeQualityAnalysis }

constructor TCodeQualityAnalysis.Create( const AFileName: string; const AOptions: TCodeQualityOptions;
  AProjectTypes, ALibraryTypes: TDeclaredTypes );
begin
  inherited Create;
  FFileName         := AFileName;
  FUnitName         := ChangeFileExt( ExtractFileName( AFileName ), '' );
  FOptions          := AOptions;
  FProjectTypes     := AProjectTypes;
  FLibraryTypes     := ALibraryTypes;
  FOwnTypes         := TDeclaredTypes.Create;
  FResults          := TList<TCodeQualityIssue>.Create;
  FPendingCreates   := TList<TQAPendingCreate>.Create;
  FLocals           := TList<TQALocal>.Create;
  FMarks            := TList<Integer>.Create;
  FAnonymousMarks   := TList<TPair<Integer, Integer>>.Create;
end;

destructor TCodeQualityAnalysis.Destroy;
begin
  FAnonymousMarks.Free;
  FMarks.Free;
  FLocals.Free;
  FPendingCreates.Free;
  FResults.Free;
  FOwnTypes.Free;
  inherited Destroy;
end;

function TCodeQualityAnalysis.Run( const ASource: UTF8String ): TArray<TCodeQualityIssue>;
begin
  if FOptions.CheckMissingTryFinally then
    FOwnTypes.Add( ASource );
  FLexer            := TDelphiLexer.Create( '', ASource );
  try
    while FLexer.NextToken( FToken ) do
    begin
      // Comments and directives are not code: nothing that looks at the tokens around it may see them.
      if FToken.Kind in [ tkComment, tkDirective ] then
      begin
        if FToken.Kind = tkComment then
          CheckCommentedCode;
        Continue;
      end;

      // A program or library is code from its first line
      if ( FToken.Kind = tkI_implementation ) or
        ( ( FPrevToken = nil ) and ( FToken.Kind in [ tkI_program, tkI_library ] ) ) then
        EnterImplementation
      else
      begin
        if IsNamedHeading then
          ResyncAtHeading;
        if ( FToken.Kind in [ tkI_uses, tkI_exports ] ) or ( ( FToken.Kind = tkI_external ) and ( FBlockCount = 0 ) ) then
          FInFileClause := True
        else if FToken.Kind = tkSemicolon then
          FInFileClause := False;
        TrackNesting;
        TrackConstSections;
        if FInImplementation and not FInConstSection and not FInFileClause then
        begin
          CheckMagicNumber;
          CheckHardcodedString;
        end;
        TrackTypeHeader;
        TrackBlocks;
        if FOptions.CheckMissingTryFinally and FInImplementation then
        begin
          SkipOwnedCreation;
          TrackWaitingCreation;
          TrackLocals;
          CheckCreations;
        end;
      end;

      FPrevPrevToken := FPrevToken;
      FPrevToken    := FToken;
    end;
  finally
    FreeAndNil( FLexer );
  end;
  Result            := FResults.ToArray;
end;

procedure TCodeQualityAnalysis.AddIssue( ALine, AColumn: Integer; ACategory: TIssueCategory;
  ASeverity: TIssueSeverity; const ADescription, ACodePreview: string );
begin
  var Issue         := Default( TCodeQualityIssue );
  Issue.FileName    := FFileName;
  Issue.UnitName    := FUnitName;
  Issue.Line        := ALine;
  Issue.Column      := AColumn;
  Issue.Category    := ACategory;
  Issue.Severity    := ASeverity;
  Issue.Description := ADescription;
  Issue.CodePreview := ACodePreview;
  FResults.Add( Issue );
end;

function TCodeQualityAnalysis.IsInWhitelist( const Value: string ): Boolean;
begin
  Result            := False;
  for var S in FOptions.MagicNumberWhitelist do
    if SameText( Trim( Value ), Trim( S ) ) then
      Exit( True );
end;

function TCodeQualityAnalysis.IsLocal( const Name: string ): Boolean;
// The innermost declaration counts: a parameter hides a local of the routine around, and the other way round.
begin
  Result            := False;
  for var i := FLocals.Count - 1 downto 0 do
    if SameText( FLocals[ i ].Name, Name ) then
      Exit( not FLocals[ i ].IsParameter );
end;

function TCodeQualityAnalysis.IsInterfaceLocal( const Name: string ): Boolean;
// True for a local declared as an interface: what it holds is counted, and has no Free.  The type's declaration tells,
// or else its name ( IStream ).  The innermost declaration of the local counts.
begin
  Result            := False;
  for var i := FLocals.Count - 1 downto 0 do
    if SameText( FLocals[ i ].Name, Name ) then
    begin
      var sType     := FLocals[ i ].TypeName;
      Exit( ( ( Length( sType ) >= 2 ) and ( sType[ 1 ] = 'I' ) and CharInSet( sType[ 2 ], [ 'A'..'Z' ] ) ) or
        ( DeclaredKind( sType ) = dtkInterface ) );
    end;
end;

function TCodeQualityAnalysis.IsOwnerHeldTarget( const Name: string; Qualified: Boolean ): Boolean;
// Only a local of the open routines must be freed by them.  A field, a unit variable, an out parameter, a function's
// Result and any qualified target such as Self.Items outlive the routine: whoever holds them frees them.
begin
  Result            := Qualified or not IsLocal( Name );
end;

function TCodeQualityAnalysis.InExceptSection: Boolean;
// True when the innermost open block is a try in its except section.
begin
  Result            := ( FBlockCount > 0 ) and ( FBlocks[ FBlockCount - 1 ].Kind = qabTry ) and
    FBlocks[ FBlockCount - 1 ].InExcept;
end;

function TCodeQualityAnalysis.InCleanupSection: Boolean;
begin
  Result            := False;
  for var i := 0 to FBlockCount - 1 do
    if FBlocks[ i ].InCleanup then
      Exit( True );
end;

function TCodeQualityAnalysis.IsEmptyStatement( AIndex: Integer; AToSectionEnd: Boolean ): Boolean;
begin
  Result            := False;
  var iDepth        := 0;
  while True do
  begin
    // Lexed ahead, the read position stays
    while ( FLexer.Count <= AIndex ) and ( FLexer.GetToken <> nil ) do
      ;
    if FLexer.Count <= AIndex then
      Exit;
    case FLexer.Tokens[ AIndex ].Kind of
      tkComment:
        ;
      tkI_begin:
        Inc( iDepth );
      tkI_end:
        begin
          Dec( iDepth );
          if ( iDepth < 0 ) or ( ( iDepth = 0 ) and not AToSectionEnd ) then
            Exit( True );
        end;
      tkSemicolon, tkI_else:
        if ( iDepth = 0 ) and not AToSectionEnd then
          Exit( True );
    else
      Exit;
    end;
    Inc( AIndex );
  end;
end;

function TCodeQualityAnalysis.NextCodeToken( AIndex: Integer ): Integer;
begin
  Result            := AIndex;
  repeat
    Inc( Result );
    while ( FLexer.Count <= Result ) and ( FLexer.GetToken <> nil ) do
      ;
    if FLexer.Count <= Result then
      Exit( -1 );
  until FLexer.Tokens[ Result ].Kind not in [ tkComment, tkDirective ];
end;

function TCodeQualityAnalysis.HandlesEveryException: Boolean;
begin
  // The class is the last name before the do, whatever unit or variable stands in front of it
  var iAt           := FToken.TokenIndex - 1;
  while ( iAt > 0 ) and ( FLexer.Tokens[ iAt ].Kind in [ tkComment, tkDirective ] ) do
    Dec( iAt );
  Result            := MatchText( string( FLexer.Tokens[ iAt ].Value ), [ 'Exception', 'TObject' ] );
end;

procedure TCodeQualityAnalysis.CheckOnHandler;
begin
  if FOptions.CheckEmptyExcept and IsEmptyStatement( FToken.TokenIndex + 1 ) then
    if HandlesEveryException then
      AddIssue( FHandlerLine, 1, icEmptyExcept, isWarning,
        'Empty "on ... do" handler - exceptions are silently swallowed', 'on ... do' )
    else
      AddIssue( FHandlerLine, 1, icEmptyExcept, isInfo,
        'Empty "on ... do" handler for one class of exception - is that deliberate?', 'on ... do' );
  FHandlerLine      := 0;
end;

procedure TCodeQualityAnalysis.PushBlock( AKind: TQABlockKind );
begin

  // A nested construct opening inside an except section is itself content,
  // so the enclosing handler is not considered empty.  A block with nothing in it is none.
  if InExceptSection and not ( ( FToken.Kind = tkI_begin ) and IsEmptyStatement( FToken.TokenIndex ) ) then
    FBlocks[ FBlockCount - 1 ].ExceptHasStatements := True;

  if FBlockCount >= Length( FBlocks ) then
    SetLength( FBlocks, FBlockCount + 16 );

  FBlocks[ FBlockCount ] := Default( TQABlock );
  FBlocks[ FBlockCount ].Kind := AKind;
  Inc( FBlockCount );

  if AKind = qabTry then
    Inc( FOpenTryCount );

end;

function TCodeQualityAnalysis.PopBlock: TQABlock;
// Only called with a block open.
begin

  Dec( FBlockCount );
  Result            := FBlocks[ FBlockCount ];

  if Result.Kind = qabTry then
    Dec( FOpenTryCount );

end;

procedure TCodeQualityAnalysis.EnterImplementation;
begin
  FInImplementation := True;
  FInConstSection   := False;
  FInResourceString := False;
  // Reset the structural stack so any imbalance from interface-section
  // type declarations cannot leak into the implementation analysis.
  FBlockCount       := 0;
  FOpenTryCount     := 0;
  FTypeHeaderPending := False;
  FParenDepth       := 0;
  FBracketDepth     := 0;
end;

function TCodeQualityAnalysis.IsNamedHeading: Boolean;
// True at the "procedure" of a routine or method with a name.  An anonymous method has none, and neither has a
// procedural type, so this can stand only where no statement and no parenthesis is open.
begin
  Result            := False;
  if ( FToken.Kind not in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_operator ] ) or
    ( ( FPrevToken <> nil ) and ( FPrevToken.Kind in [ tkEqual, tkColon, tkI_to ] ) ) then
    Exit;
  var oNext         := FLexer.LookAheadNoComment;
  Result            := ( oNext <> nil ) and oNext.IsFreeUsableIdent;
end;

procedure TCodeQualityAnalysis.ResyncAtHeading;
// Both branches of an $IFDEF are read, so a begin, a try or a parenthesis in each of them is open twice and closed
// once.  What is still open at the next routine's heading is such a leftover; only type bodies hold headings.
begin
  FParenDepth       := 0;
  FBracketDepth     := 0;

  var iKept         := 0;
  for var i := 0 to FBlockCount - 1 do
    if FBlocks[ i ].Kind = qabType then
    begin
      FBlocks[ iKept ] := FBlocks[ i ];
      Inc( iKept );
    end;
  if iKept = FBlockCount then
    Exit;

  FBlockCount       := iKept;
  FOpenTryCount     := 0;
  FBodyOpen         := False;
  DropLocals( 0 );
  FMarks.Clear;
  FAnonymousMarks.Clear;
  ReportPendingCreates;
end;

procedure TCodeQualityAnalysis.TrackNesting;
// Parenthesis depth, so a 'const' parameter modifier ( procedure Foo( const X: ... ) ) is not mistaken for a const
// section, and bracket depth, so any literal inside [ ... ] counts as an array index when AllowMagicInArrayIndex is
// on ( not only the token right after '[' ).
begin
  case FToken.Kind of
    tkLParan:
      Inc( FParenDepth );
    tkRParan:
      if FParenDepth > 0 then
        Dec( FParenDepth );
    tkLBracket:
      Inc( FBracketDepth );
    tkRBracket:
      if FBracketDepth > 0 then
        Dec( FBracketDepth );
  end;
end;

procedure TCodeQualityAnalysis.TrackConstSections;
// A const section goes on after a constant's ';' only with another one ( 'Name =' or 'Name:' ).  That ends an inline
// const ( one declaration, then statements ) and leaves a routine's, a class's or the unit's section whole.
begin
  if ( FToken.Kind = tkI_const ) and ( FParenDepth = 0 ) then
  begin
    FInConstSection := True;
    FInResourceString := False;
    FConstStep      := 0;
  end
  else if FToken.Kind = tkI_resourcestring then
  begin
    FInResourceString := True;
    FInConstSection := False;
  end
  else if FToken.Kind in [ tkI_var, tkI_type, tkI_procedure, tkI_function, tkI_begin ] then
  begin
    FInConstSection := False;
    FInResourceString := False;
  end
  else if FInConstSection then
    case FConstStep of
      0:
        if ( FToken.Kind = tkSemicolon ) and ( FParenDepth = 0 ) then
          FConstStep := 1;
      1:
        if FToken.Kind >= tkIdent then
          FConstStep := 2
        else
          FInConstSection := False;
      2:
        if FToken.Kind in [ tkEqual, tkColon ] then
          FConstStep := 0
        else
          FInConstSection := False;
    else
      raise EInvalidOpException.CreateFmt( 'Unknown step %d in a const section', [ FConstStep ] );
    end;
end;

procedure TCodeQualityAnalysis.CheckMagicNumber;
begin
  if not FOptions.CheckMagicNumbers or ( FToken.Kind not in [ tkInt, tkFloat ] ) then
    Exit;

  // Any literal nested inside [ ... ] is treated as an index, not just the token immediately after '[' ( covers
  // A[ I + 5 ] and multi-dim indices ).
  if FOptions.AllowMagicInArrayIndex and ( FBracketDepth > 0 ) then
    Exit;

  // A negative literal is two tokens ( "-" and "1" ): its whitelist entry is "-1".  A minus is unary
  // when nothing it could subtract from precedes it.
  var bNegated      := ( FPrevToken <> nil ) and ( FPrevToken.Kind = tkMinus ) and
    not ( ( FPrevPrevToken <> nil ) and ( ( ( FPrevPrevToken.Kind >= tkIdent ) and not ( FPrevPrevToken.Kind in
    [ tkI_and, tkI_or, tkI_xor, tkI_not, tkI_div, tkI_mod, tkI_shl, tkI_shr, tkI_in, tkI_is, tkI_as, tkI_of,
    tkI_then, tkI_do, tkI_to, tkI_downto, tkI_else, tkI_until, tkI_case, tkI_if, tkI_while, tkI_begin,
    tkI_repeat, tkI_try, tkI_except, tkI_finally, tkI_raise, tkI_with ] ) ) or
    ( FPrevPrevToken.Kind in [ tkInt, tkFloat, tkString, tkRParan, tkRBracket, tkPointer ] ) ) );
  if IsInWhitelist( string( FToken.Value ) ) or ( bNegated and IsInWhitelist( '-' + string( FToken.Value ) ) ) then
    Exit;

  // TToken.Line is 0-based (see DelphiLexer); +1 yields the 1-based
  // editor line used by IOTAEditView navigation.
  AddIssue( FToken.Line + 1, FToken.Column, icMagicNumber, isWarning,
    'Magic number: ' + string( FToken.Value ) + ' should be a named constant', string( FToken.Value ) );
end;

procedure TCodeQualityAnalysis.CheckHardcodedString;
begin
  if not FOptions.CheckHardcodedStrings or FInResourceString or ( FToken.Kind <> tkString ) then
    Exit;

  // No resource string can stand after "deprecated", nor be an interface's GUID: the only text that opens a bracket in
  // a type's body.
  if ( FPrevToken <> nil ) and ( ( FPrevToken.Kind = tkI_deprecated ) or
    ( ( FPrevToken.Kind = tkLBracket ) and ( FBlockCount > 0 ) and ( FBlocks[ FBlockCount - 1 ].Kind = qabType ) ) ) then
    Exit;

  // Only measure simple single-quoted literals. Tokens with #nn char
  // codes (#13#10, 'a'#9'b') are not plain text - blank them so the
  // length check below skips them; un-double embedded '' for the rest.
  var StringValue   := string( FToken.Value );
  if ( Length( StringValue ) >= 2 ) and ( StringValue[ 1 ] = '''' ) and
    ( StringValue[ Length( StringValue ) ] = '''' ) then
    StringValue     := StringReplace( Copy( StringValue, 2, Length( StringValue ) - 2 ), '''''', '''', [ rfReplaceAll ] )
  else
    StringValue     := '';

  if ( Length( StringValue ) < FOptions.MinStringLength ) or
    ( FOptions.ExcludeFormatStrings and IsFormatString( StringValue ) ) or
    ( FOptions.ExcludeSQLKeywords and IsSQLKeyword( StringValue ) ) or IsFilePath( StringValue ) then
    Exit;

  var sDescription  := 'Hardcoded string: ''' + StringValue + '''';
  if Length( StringValue ) > 30 then
    sDescription    := 'Hardcoded string: ''' + Copy( StringValue, 1, 30 ) + '...''';
  AddIssue( FToken.Line + 1, FToken.Column, icHardcodedString, isInfo, sDescription, string( FToken.Value ) );
end;

procedure TCodeQualityAnalysis.CheckCommentedCode;
begin
  // A DocInsight line ( /// ) is documentation, never commented-out code.
  if not FOptions.CheckCommentedCode or ( Copy( string( FToken.Value ), 1, 3 ) = '///' ) then
    Exit;

  // Remove comment delimiters
  var CommentBody   := string( FToken.Value );
  if ( Length( CommentBody ) >= 2 ) and ( CommentBody[ 1 ] = '{' ) then
    CommentBody     := Copy( CommentBody, 2, Length( CommentBody ) - 2 )
  else if ( Length( CommentBody ) >= 4 ) and ( Copy( CommentBody, 1, 2 ) = '(*' ) then
    CommentBody     := Copy( CommentBody, 3, Length( CommentBody ) - 4 )
  else if ( Length( CommentBody ) >= 2 ) and ( Copy( CommentBody, 1, 2 ) = '//' ) then
    CommentBody     := Copy( CommentBody, 3, Length( CommentBody ) - 2 );

  var CodeScore     := CalculateCodeScore( CommentBody );
  if CodeScore < FOptions.CommentCodeThreshold then
    Exit;

  var sPreview      := CommentBody;
  if Length( CommentBody ) > 40 then
    sPreview        := Copy( CommentBody, 1, 40 ) + '...';
  AddIssue( FToken.Line + 1, FToken.Column, icCommentedCode, isInfo,
    'Possible commented-out code (score: ' + IntToStr( CodeScore ) + ')', sPreview );
end;

procedure TCodeQualityAnalysis.TrackTypeHeader;
// A class or interface opener was pushed speculatively.  'class of X' ( metaclass ) and a declaration that ends at its
// ';', with or without an ancestor list ( 'class;', 'class( Exception );' ), open no body and have no 'end', so the
// push is undone.
begin
  if not FTypeHeaderPending then
    Exit;

  // Still in the ancestor list, or at its closing parenthesis
  if ( FParenDepth > FTypeHeaderParenDepth ) or ( FToken.Kind = tkRParan ) then
    Exit;

  if FToken.Kind in [ tkI_of, tkSemicolon ] then
  begin
    PopBlock;
    FTypeHeaderPending := False;
  end
  else if FToken.Kind not in [ tkI_abstract, tkI_sealed ] then
    FTypeHeaderPending := False;
end;

procedure TCodeQualityAnalysis.TrackBlocks;
begin
  if FToken.Kind = tkI_try then
    PushBlock( qabTry )
  else if FToken.Kind in [ tkI_begin, tkI_asm ] then
    PushBlock( qabOther )
  else if FToken.Kind = tkI_case then
  begin
    // The variant part of a record has no 'end' of its own: the record's closes both.
    if ( FBlockCount = 0 ) or ( FBlocks[ FBlockCount - 1 ].Kind <> qabType ) then
      PushBlock( qabOther );
  end
  else if ( FToken.Kind in [ tkI_record, tkI_class, tkI_object, tkI_interface, tkI_dispinterface ] ) and
    ( FPrevToken <> nil ) and ( FPrevToken.Kind in [ tkEqual, tkI_packed ] ) then
  begin
    // A type body: TFoo = class/record/object/interface ... end.
    PushBlock( qabType );
    FTypeHeaderPending := FToken.Kind <> tkI_record;
    FTypeHeaderParenDepth := FParenDepth;
  end
  else if FToken.Kind = tkI_except then
  begin
    if ( FBlockCount > 0 ) and ( FBlocks[ FBlockCount - 1 ].Kind = qabTry ) then
    begin
      FBlocks[ FBlockCount - 1 ].HadExcept := True;
      FBlocks[ FBlockCount - 1 ].InExcept := True;
      FBlocks[ FBlockCount - 1 ].InCleanup := True;
      FBlocks[ FBlockCount - 1 ].ExceptStartLine := FToken.Line + 1;
      FBlocks[ FBlockCount - 1 ].ExceptHasStatements := False;
      FBlocks[ FBlockCount - 1 ].ExceptHasOnClause := False;
      FBlocks[ FBlockCount - 1 ].ExceptReraises := False;
    end;
  end
  else if FToken.Kind = tkI_finally then
  begin
    if ( FBlockCount > 0 ) and ( FBlocks[ FBlockCount - 1 ].Kind = qabTry ) then
    begin
      FBlocks[ FBlockCount - 1 ].InExcept := False;
      FBlocks[ FBlockCount - 1 ].InCleanup := True;
    end;
  end
  else if FToken.Kind = tkI_on then
  begin
    if InExceptSection then
    begin
      FBlocks[ FBlockCount - 1 ].ExceptHasOnClause := True;
      FHandlerLine  := FToken.Line + 1;
    end;
  end
  else if ( FToken.Kind = tkI_do ) and ( FHandlerLine > 0 ) and InExceptSection then
    CheckOnHandler
  else if ( FToken.Kind = tkI_else ) and InExceptSection and FBlocks[ FBlockCount - 1 ].ExceptHasOnClause and
    ( FPrevToken <> nil ) and ( FPrevToken.Kind = tkSemicolon ) then
  begin
    // After a semicolon it can only be the part for every error no "on" names, not that of an "if"; it runs to the end
    if FOptions.CheckEmptyExcept and IsEmptyStatement( FToken.TokenIndex + 1, True ) then
      AddIssue( FToken.Line + 1, 1, icEmptyExcept, isWarning,
        'Empty "else" of the exception handlers - every other exception is silently swallowed', 'on ... else' );
  end
  else if FToken.Kind = tkI_end then
  begin
    if FBlockCount > 0 then
      CheckClosedHandler( PopBlock );
  end
  else if InExceptSection and ( FToken.Kind >= tkIdent ) and ( FToken.Kind <> tkI_else ) then
  begin
    // Any identifier or statement in the except section counts as content.
    FBlocks[ FBlockCount - 1 ].ExceptHasStatements := True;
    // "except Log; raise; end" handles nothing: it passes the exception on.  Only a raise that is a
    // statement of the section itself counts: "if X then raise;" still swallows on the other path.
    if ( FToken.Kind = tkI_raise ) and ( FPrevToken <> nil ) and ( FPrevToken.Kind in [ tkSemicolon, tkI_except ] ) then
    begin
      var oNext     := FLexer.LookAheadNoComment;
      if ( oNext = nil ) or ( oNext.Kind in [ tkSemicolon, tkI_end ] ) then
        FBlocks[ FBlockCount - 1 ].ExceptReraises := True;
    end;
  end;
end;

procedure TCodeQualityAnalysis.CheckClosedHandler( const ABlock: TQABlock );
// Only a try..except that closed while still in its except section ( no trailing finally ) is a candidate for the
// empty / catch-all checks.  One with an "on" is neither: CheckOnHandler looks at each of its handlers.
begin
  if ( ABlock.Kind <> qabTry ) or not ABlock.HadExcept or not ABlock.InExcept or ABlock.ExceptHasOnClause then
    Exit;

  if not ABlock.ExceptHasStatements then
  begin
    if FOptions.CheckEmptyExcept then
      AddIssue( ABlock.ExceptStartLine, 1, icEmptyExcept, isWarning,
        'Empty except block - exceptions are silently swallowed', 'except ... end' );
  end
  else if FOptions.CheckCatchAllException and not ABlock.ExceptReraises then
    AddIssue( ABlock.ExceptStartLine, 1, icCatchAllException, isInfo,
      'Catch-all exception handler without specific "on E:" clause', 'except ... end' );
end;

procedure TCodeQualityAnalysis.SkipOwnedCreation;
// "X := TButton.Create( Self )": the owner frees it, so it needs no try/finally.  Owner, AOwner and
// Application likewise.  Inside an open try any single name may be the owner ( a form's controls are made there:
// "TLabel.Create( Form )" ), and the type is not known here to tell it from a stream.  A class known to be a component
// takes any name as its owner, "Form.Panel" and one before other parameters included.
begin
  case FOwnerStep of
    1:
      if FToken.Kind = tkLParan then
        FOwnerStep  := 2
      else
        FOwnerStep  := 0;
    2:
      if FCreatesComponent and FToken.IsFreeUsableIdent and not MatchText( string( FToken.Value ), [ 'True', 'False' ] ) then
        FOwnerStep  := 4
      else if ( FToken.Kind >= tkIdent ) and ( SameText( string( FToken.Value ), 'Self' ) or
        SameText( string( FToken.Value ), 'Owner' ) or SameText( string( FToken.Value ), 'AOwner' ) or
        SameText( string( FToken.Value ), 'Application' ) or
        ( FPendingCreates.Last.InTry and FToken.IsFreeUsableIdent ) ) then
        FOwnerStep  := 3
      else
        FOwnerStep  := 0;
    3:
      begin
        if ( FToken.Kind = tkRParan ) and ( FPendingCreates.Count > 0 ) then
          FPendingCreates.Delete( FPendingCreates.Count - 1 );
        FOwnerStep  := 0;
      end;
    4:
      if FToken.Kind = tkQualifier then
        FOwnerStep  := 2
      else
      begin
        if ( FToken.Kind in [ tkRParan, tkComma ] ) and ( FPendingCreates.Count > 0 ) then
          FPendingCreates.Delete( FPendingCreates.Count - 1 );
        FOwnerStep  := 0;
      end;
  end; // 0: no creation is being looked at
end;

procedure TCodeQualityAnalysis.AddLocal( const AName: string; AIsParameter: Boolean );
begin
  var rLocal        : TQALocal;
  rLocal.Name       := AName;
  rLocal.TypeName   := '';
  rLocal.IsParameter := AIsParameter;
  Inc( FLastLocalId );
  rLocal.Id         := FLastLocalId;
  FLocals.Add( rLocal );
end;

function TCodeQualityAnalysis.LocalIdOf( const AName: string ): Integer;
begin
  Result            := 0;
  for var i := FLocals.Count - 1 downto 0 do
    if SameText( FLocals[ i ].Name, AName ) then
      Exit( FLocals[ i ].Id );
end;

procedure TCodeQualityAnalysis.SetLocalType( AFirst: Integer; const ATypeName: string );
begin
  for var i := AFirst to FLocals.Count - 1 do
  begin
    var rLocal      := FLocals[ i ];
    rLocal.TypeName := ATypeName;
    FLocals[ i ]    := rLocal;
  end;
end;

function TCodeQualityAnalysis.ReadTypeName( var AIndex: Integer ): string;
begin
  Result            := '';
  while ( AIndex >= 0 ) and ( FLexer.Tokens[ AIndex ].Kind >= tkIdent ) do
  begin
    Result          := string( FLexer.Tokens[ AIndex ].Value );
    AIndex          := NextCodeToken( AIndex );
    if ( AIndex < 0 ) or ( FLexer.Tokens[ AIndex ].Kind <> tkQualifier ) then
      Exit;
    AIndex          := NextCodeToken( AIndex );
  end;
end;

procedure TCodeQualityAnalysis.DropLocals( ACount: Integer );
begin
  FLocals.Count     := ACount;
  FDeclarationStart := ACount;
  FInInlineVar      := False;
  FInlineTyped      := False;
  FInLocalType      := False;
end;

procedure TCodeQualityAnalysis.AddParameters;
// A parameter's name is the word right before a comma, a colon or the end of its group; that leaves out const, var, out
// and an attribute such as [ Ref ].
begin
  var iIndex        := FToken.TokenIndex;
  repeat
    iIndex          := NextCodeToken( iIndex );
    if ( iIndex < 0 ) or ( FLexer.Tokens[ iIndex ].Kind = tkSemicolon ) then
      Exit; // it has none
  until FLexer.Tokens[ iIndex ].Kind = tkLParan;

  var iNesting      := 1;
  var iGroup        := FLocals.Count;
  var bNames        := True; // false from a group's colon to its semicolon: its type and default value
  iIndex            := NextCodeToken( iIndex );
  while iIndex >= 0 do
  begin
    var oToken      := FLexer.Tokens[ iIndex ];
    var iNext       := NextCodeToken( iIndex );
    case oToken.Kind of
      tkLParan, tkLBracket:
        Inc( iNesting );
      tkRParan, tkRBracket:
        begin
          Dec( iNesting );
          if iNesting = 0 then
            Exit;
        end;
      tkSemicolon:
        if iNesting = 1 then
        begin
          iGroup    := FLocals.Count;
          bNames    := True;
        end;
      tkColon:
        if ( iNesting = 1 ) and bNames then
        begin
          bNames    := False;
          SetLocalType( iGroup, ReadTypeName( iNext ) );
        end;
    else
      if bNames and ( iNesting = 1 ) and ( oToken.Kind >= tkIdent ) and ( iNext >= 0 ) and
        ( FLexer.Tokens[ iNext ].Kind in [ tkComma, tkColon, tkSemicolon, tkRParan ] ) then
        AddLocal( string( oToken.Value ), True );
    end;
    iIndex          := iNext;
  end;
end;

function TCodeQualityAnalysis.TypeOfValue: string;
// The type of a function's result, a property or a field is not known here, so a value made of more than one name gives
// none, unless "as" names it.

  // Whether the statement ends at a token
  function IsEnd( AIndex: Integer ): Boolean;
  begin
    Result          := ( AIndex < 0 ) or
      ( FLexer.Tokens[ AIndex ].Kind in [ tkSemicolon, tkI_end, tkI_else, tkI_until, tkI_except, tkI_finally ] );
  end;

  // Moves past the <...> after a generic type's name, when there is one
  procedure SkipTypeArguments( var AIndex: Integer );
  begin
    if ( AIndex < 0 ) or ( FLexer.Tokens[ AIndex ].Kind <> tkLessThan ) then
      Exit;
    var iDepth      := 0;
    repeat
      case FLexer.Tokens[ AIndex ].Kind of
        tkLessThan:
          Inc( iDepth );
        tkGreaterThan:
          Dec( iDepth );
      end;
      AIndex        := NextCodeToken( AIndex );
    until ( iDepth = 0 ) or IsEnd( AIndex );
  end;

begin
  Result            := '';
  var iIndex        := NextCodeToken( FToken.TokenIndex );
  if ( iIndex < 0 ) or ( FLexer.Tokens[ iIndex ].Kind = tkI_if ) then // the branches of a condition may differ
    Exit;

  if ( FLexer.Tokens[ iIndex ].Kind >= tkIdent ) and IsEnd( NextCodeToken( iIndex ) ) then
  begin
    // The name being declared does not count: "var X := X" takes the X around it
    for var i := FDeclarationStart - 1 downto 0 do
      if SameText( FLocals[ i ].Name, string( FLexer.Tokens[ iIndex ].Value ) ) then
        Exit( FLocals[ i ].TypeName );
    Exit;
  end;

  var iNesting      := 0;
  while not IsEnd( iIndex ) do
  begin
    case FLexer.Tokens[ iIndex ].Kind of
      tkLParan, tkLBracket:
        Inc( iNesting );
      tkRParan, tkRBracket:
        Dec( iNesting );
      tkI_begin, tkI_procedure, tkI_function: // an anonymous method
        Exit;
      tkI_as:
        if iNesting = 0 then
        begin
          iIndex    := NextCodeToken( iIndex );
          var sType := ReadTypeName( iIndex );
          SkipTypeArguments( iIndex );
          if IsEnd( iIndex ) then
            Exit( sType );
          Continue; // on the token after the type
        end;
    end;
    iIndex          := NextCodeToken( iIndex );
  end;
end;

procedure TCodeQualityAnalysis.TrackLocals;
// Track the locals of the open routines.  A routine heading outside any code ( not a
// procedural type, after '=', ':' or 'to' ) marks where its locals start; its body's end
// drops them.
begin
  if FInLocalType then
  begin
    // The last part of Winapi.ActiveX.IStream, and the name before the type arguments of IList<T>
    if ( FToken.Kind >= tkIdent ) and ( FPrevToken.Kind in [ tkColon, tkQualifier ] ) then
      SetLocalType( FDeclarationStart, string( FToken.Value ) )
    else if FToken.Kind <> tkQualifier then
      FInLocalType  := False;
  end
  else if ( FToken.Kind = tkColon ) and ( FInVarSection or FInInlineVar ) and ( FParenDepth = 0 ) then
    FInLocalType    := True;

  if ( FToken.Kind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_operator ] ) and
    ( FBlockCount = 0 ) and not ( ( FPrevToken <> nil ) and ( FPrevToken.Kind in [ tkEqual, tkColon, tkI_to ] ) ) then
  begin
    FMarks.Add( FLocals.Count );
    FInVarSection   := False;
    AddParameters;
  end
  else if ( FToken.Kind in [ tkI_procedure, tkI_function ] ) and FBodyOpen and ( FPrevToken <> nil ) and
    not ( FPrevToken.Kind in [ tkEqual, tkColon, tkI_to, tkI_of ] ) and ( FLexer.LookAheadNoComment <> nil ) and
    ( FLexer.LookAheadNoComment.Kind = tkLParan ) then
  begin
    // An anonymous method: its parameters hide the names around it, up to the end of its body
    FAnonymousMarks.Add( TPair<Integer, Integer>.Create( FBlockCount, FLocals.Count ) );
    AddParameters;
  end
  else if ( FToken.Kind in [ tkI_external, tkI_forward ] ) and ( FBlockCount = 0 ) and ( FMarks.Count > 0 ) and
    ( FPrevToken <> nil ) and ( FPrevToken.Kind = tkSemicolon ) then
  begin
    // An external or forward declaration has no body to drop its mark.
    DropLocals( FMarks.Last );
    FMarks.Delete( FMarks.Count - 1 );
  end
  else if ( FToken.Kind = tkI_var ) and ( FParenDepth = 0 ) then
  begin
    // Only a routine's own var section or an inline var in its body declares locals: a unit
    // var, a class var and a class's "private var" declare globals and fields.
    FDeclarationStart := FLocals.Count;
    FInVarSection   := ( FBlockCount = 0 ) and ( FMarks.Count > 0 );
    FInInlineVar    := ( FBlockCount > 0 ) and FBodyOpen;
  end
  else if ( FToken.Kind in [ tkI_begin, tkI_asm, tkI_const, tkI_type, tkI_label, tkI_resourcestring,
    tkI_threadvar ] ) and ( FBlockCount <= 1 ) then
    FInVarSection   := False
  else if FToken.Kind in [ tkColon, tkAssign, tkSemicolon, tkI_in ] then
  begin
    if FToken.Kind = tkColon then
      FInlineTyped  := FInlineTyped or FInInlineVar
    else if FToken.Kind <> tkAssign then // CheckCreations has yet to see that one
      FInlineTyped  := False
    else if FInInlineVar then
      SetLocalType( FDeclarationStart, TypeOfValue );
    FInInlineVar    := False;
  end
  else if ( FToken.Kind >= tkIdent ) and ( FParenDepth = 0 ) and ( FPrevToken <> nil ) and
    ( ( ( FInVarSection or FInInlineVar ) and ( FPrevToken.Kind in [ tkI_var, tkComma ] ) ) or
    ( FInVarSection and ( FPrevToken.Kind = tkSemicolon ) ) ) then
  begin
    if FPrevToken.Kind = tkSemicolon then
      FDeclarationStart := FLocals.Count;
    AddLocal( string( FToken.Value ), False );
  end;

  if ( FToken.Kind in [ tkI_begin, tkI_asm ] ) and ( FBlockCount = 1 ) then
    FBodyOpen       := True
  else if ( FToken.Kind = tkI_end ) and ( FBlockCount = 0 ) and FBodyOpen then
  begin
    FBodyOpen       := False;
    FAnonymousMarks.Clear;
    if FMarks.Count > 0 then
    begin
      DropLocals( FMarks.Last );
      FMarks.Delete( FMarks.Count - 1 );
    end
    else
      DropLocals( 0 );
  end
  else if ( FToken.Kind = tkI_end ) and ( FAnonymousMarks.Count > 0 ) and ( FAnonymousMarks.Last.Key = FBlockCount ) then
  begin
    DropLocals( FAnonymousMarks.Last.Value );
    FAnonymousMarks.Delete( FAnonymousMarks.Count - 1 );
  end;
end;

procedure TCodeQualityAnalysis.ReportPendingCreates;
// At the end of a routine: what no try followed.
begin
  DropRaisedCreates;
  for var Pending in FPendingCreates do
    AddIssue( Pending.Line, 1, icMissingTryFinally, isWarning,
      Pending.Name + '.Create without try/finally/Free protection', Pending.Name + ' := ...Create' );
  FPendingCreates.Clear;
end;

procedure TCodeQualityAnalysis.DropPendingCreates( const AName: string; ALocalId: Integer; AInTryOnly: Boolean );
begin
  for var i := FPendingCreates.Count - 1 downto 0 do
    if FPendingCreates[ i ].IsOf( AName, ALocalId ) and ( FPendingCreates[ i ].InTry or not AInTryOnly ) then
      FPendingCreates.Delete( i );
end;

procedure TCodeQualityAnalysis.DropRaisedCreates( const AName: string; ALocalId: Integer );
begin
  for var i := FPendingCreates.Count - 1 downto 0 do
    if FPendingCreates[ i ].Raised and ( ( AName = '' ) or FPendingCreates[ i ].IsOf( AName, ALocalId ) ) then
      FPendingCreates.Delete( i );
end;

procedure TCodeQualityAnalysis.MarkRaised( const AName: string; ALocalId: Integer; ARaised: Boolean );
begin
  for var i := 0 to FPendingCreates.Count - 1 do
    if FPendingCreates[ i ].IsOf( AName, ALocalId ) then
    begin
      var rPending  := FPendingCreates[ i ];
      rPending.Raised := ARaised;
      FPendingCreates[ i ] := rPending;
    end;
end;

procedure TCodeQualityAnalysis.TrackWaitingCreation;
begin
  if ( FPendingCreates.Count = 0 ) or ( FToken.Kind < tkIdent ) or ( FPrevToken = nil ) or ( FPrevToken.Kind = tkQualifier ) then
    Exit;
  var sName         := string( FToken.Value );
  // "X := TFoo.Create( X )": SkipOwnedCreation has still to judge that one, and takes the last
  if ( FOwnerStep > 0 ) and SameText( FPendingCreates.Last.Name, sName ) then
    Exit;
  var iLocalId      := LocalIdOf( sName );
  var bWaiting      := False;
  for var rPending in FPendingCreates do
    bWaiting        := bWaiting or rPending.IsOf( sName, iLocalId );
  if not bWaiting then
    Exit;

  var iNext         := NextCodeToken( FToken.TokenIndex );
  if iNext < 0 then
    Exit;

  var eNext         := FLexer.Tokens[ iNext ].Kind;
  // Whatever follows it: "raise X at ReturnAddress", "raise X until".  In "raise X.Copy" another object is raised.
  if ( FPrevToken.Kind = tkI_raise ) and ( eNext not in [ tkQualifier, tkLParan, tkLBracket ] ) then
  begin
    MarkRaised( sName, iLocalId, True );
    Exit;
  end;
  // "X := ..." and "on X: ..." go on with another object; any other use means the raise did not come about
  if eNext in [ tkAssign, tkColon ] then
    DropRaisedCreates( sName, iLocalId )
  else
    MarkRaised( sName, iLocalId, False );

  var bGone         := False;
  var bFreesItself  := False;
  case eNext of
    tkQualifier: // X.Free
      begin
        var iMember := NextCodeToken( iNext );
        if iMember >= 0 then
        begin
          var sMember := string( FLexer.Tokens[ iMember ].Value );
          if SameText( sMember, 'FreeOnTerminate' ) then
          begin
            var iAssign := NextCodeToken( iMember );
            if ( iAssign >= 0 ) and ( FLexer.Tokens[ iAssign ].Kind = tkAssign ) then
            begin
              var iFlag := NextCodeToken( iAssign );
              bFreesItself := ( iFlag >= 0 ) and not SameText( string( FLexer.Tokens[ iFlag ].Value ), 'False' );
            end;
          end;
          bGone     := InCleanupSection and MatchText( sMember, [ 'Free', 'DisposeOf', 'Release', 'Destroy' ] );
        end;
      end;
    tkRParan, tkComma, tkRBracket, tkSemicolon, tkI_end, tkI_else, tkI_as:
      if ( FPrevToken.Kind = tkLParan ) and ( FPrevPrevToken <> nil ) and
        MatchText( string( FPrevPrevToken.Value ), [ 'FreeAndNil', 'Assigned' ] ) then
        bGone       := InCleanupSection and SameText( string( FPrevPrevToken.Value ), 'FreeAndNil' )
      else
        bGone       := FPrevToken.Kind in [ tkLParan, tkComma, tkLBracket, tkAssign ];
    tkAssign: // "X := nil" there lets go of a counted interface
      begin
        var iValue  := NextCodeToken( iNext );
        bGone       := InCleanupSection and ( iValue >= 0 ) and ( FLexer.Tokens[ iValue ].Kind = tkI_nil );
      end;
  end;
  // One that frees itself is not the routine's to free, whether a try is open or not
  if bFreesItself or bGone then
    DropPendingCreates( sName, iLocalId, not bFreesItself );
end;

procedure TCodeQualityAnalysis.TrackAssignedValue;
// Which part of "X := ..." is the value itself: only an object created there is X's.  "X := Root.Add( TFoo.Create )" and
// "A := A + [ TFoo.Create ]" hand theirs to something else.
begin
  if FLastAssignedVar = '' then
    Exit;

  case FToken.Kind of
    tkLParan:
      if ( FValueNesting > 0 ) or not IsCastOrGrouping then
        Inc( FValueNesting )
      else
        Inc( FCastDepth );
    tkLBracket:
      Inc( FValueNesting );
    tkRParan, tkRBracket:
      if FValueNesting > 0 then
        Dec( FValueNesting ) // "FindClass( S ).Create" goes on with the value
      else if FCastDepth > 0 then
      begin
        Dec( FCastDepth );
        if FOperandDepth > FCastDepth then
          FOperandDepth := -1;
      end;
    tkPlus, tkMinus, tkMultiply, tkDivide, tkEqual, tkNotEqual, tkGreaterEqualThan, tkLessEqualThan,
    tkI_and, tkI_or, tkI_xor, tkI_not, tkI_div, tkI_mod, tkI_shl, tkI_shr, tkI_in, tkI_is:
      ValueIsOperand;
    tkComma:
      if FTypeArgumentDepth <= 0 then
        ValueIsOperand;
    tkI_if:
      Inc( FValueConditions );
    tkI_then:
      StartBranch;
    tkI_else:
      if FValueConditions > 0 then
      begin
        Dec( FValueConditions );
        StartBranch;
      end
      else
        FLastAssignedVar := ''; // the else of an if statement around the assignment
    tkI_to, tkI_downto, tkI_do: // "for I := 0 to 3 do": the value was the start
      FLastAssignedVar := '';
  end;
end;

/// <summary>Whether a name is spelt as a type's, no declaration being known: one with T unless a, e, h, i, o, r, u, y or a
/// single w follows, as in a word ( <c>TakeOwnership</c>, <c>Track</c>, <c>Two</c> ), one with E or P when a capital, a
/// digit or an underscore follows.</summary>
/// <param name="AName">The name, without its unit.</param>
/// <returns>True for <c>TFoo</c>, <c>TcxGrid</c>, <c>T3DView</c>, <c>tfoo</c>, <c>EFoo</c> and the integers a pointer fits
/// in; False for <c>Table</c> and <c>Parse</c>.</returns>
function IsTypeName( const AName: string ): Boolean;
begin
  var sName         := AName.TrimLeft( [ '&' ] );
  if MatchText( sName, [ 'T', 'Pointer', 'NativeInt', 'NativeUInt', 'IntPtr', 'UIntPtr', 'WPARAM', 'LPARAM' ] ) then
    Exit( True );
  if Length( sName ) < 2 then
    Exit( False );
  case sName[ 1 ] of
    'T', 't':
      Result        := not CharInSet( sName[ 2 ], [ 'a', 'e', 'h', 'i', 'o', 'r', 'u', 'w', 'y' ] ) or
        SameText( Copy( sName, 2, 2 ), 'ww' );
    'E', 'P':
      Result        := CharInSet( sName[ 2 ], [ 'A'..'Z', '0'..'9', '_' ] );
  else
    Result          := False;
  end;
end;

function TCodeQualityAnalysis.IsCastOrGrouping: Boolean;
// At a "(" in the assigned value: True when what is inside is still the value, in "TFoo( X )", "Pointer( X )" and
// "( X )".
begin
  if FPrevToken.Kind in [ tkAssign, tkLParan, tkI_then, tkI_else ] then
    Exit( True );
  Result            := ( FPrevToken.Kind in [ tkIdent, tkGreaterThan ] ) and IsTypeName( FAssignedType );
end;

procedure TCodeQualityAnalysis.ValueIsOperand;
begin
  if ( FValueNesting = 0 ) and ( FOperandDepth < 0 ) then
    FOperandDepth   := FCastDepth;
end;

procedure TCodeQualityAnalysis.StartBranch;
begin
  FTypeArgumentDepth := 0; // "if I < 3 then" compared
  if ( FValueNesting = 0 ) and ( FOperandDepth = FCastDepth ) then
    FOperandDepth   := -1;
end;

function TCodeQualityAnalysis.DeclaredKind( const AName: string; const AOuter: string ): TDeclaredTypeKind;
// The nearest declaration counts.  The well-known records come before the libraries: Winapi.Windows gives TSize another
// name, which would count as no record.  A nested type is looked for with the type around it first: other classes may
// have one of the same name.
begin
  if AOuter <> '' then
    for var oTypes in [ FOwnTypes, FProjectTypes, FLibraryTypes ] do
      if ( oTypes <> nil ) and oTypes.TryFind( AOuter + '.' + AName, Result ) then
        Exit;

  if FOwnTypes.TryFind( AName, Result ) then
    Exit;
  if ( FProjectTypes <> nil ) and FProjectTypes.TryFind( AName, Result ) then
    Exit;
  if MatchText( AName, cRecordsWithCreate ) then
    Exit( dtkRecord );
  if ( FLibraryTypes = nil ) or not FLibraryTypes.TryFind( AName, Result ) then
    Result          := dtkOther;
end;

function TCodeQualityAnalysis.IsComponent( const AName, AOuter: string ): Boolean;
// Follows the ancestors.  The nearest declaration counts, as in DeclaredKind: the project's own TFrame may be a frame of a
// film, so the known component classes come after the project and before the libraries.

  { "TButton = class( Vcl.StdCtrls.TButton )" is passed over: the units further away tell what it descends from. }
  function FindIn( ATypes: TDeclaredTypes; const AClass: string; out AAncestor: string ): Boolean;
  begin
    Result          := ( ATypes <> nil ) and ATypes.TryFindAncestor( AClass, AAncestor ) and not SameText( AAncestor, AClass );
  end;

begin
  var sName         := AName;
  var sNext         : string;
  if AOuter <> '' then
  begin
    var sNested     := AOuter + '.' + AName;
    if FindIn( FOwnTypes, sNested, sNext ) or FindIn( FProjectTypes, sNested, sNext ) or
      FindIn( FLibraryTypes, sNested, sNext ) then
      sName         := sNext;
  end;

  for var i := 1 to cMaxAncestors do
  begin
    if SameText( sName, 'TComponent' ) then
      Exit( True );
    if not FindIn( FOwnTypes, sName, sNext ) and not FindIn( FProjectTypes, sName, sNext ) then
    begin
      if MatchText( sName, cComponentClasses ) then
        Exit( True );
      if not FindIn( FLibraryTypes, sName, sNext ) then
        Exit( False );
    end;
    sName           := sNext; // empty when it has none: nobody declares that
  end;
  Result            := False;
end;

procedure TCodeQualityAnalysis.CheckCreations;
// VarName := Something.Create with no try right after it.
begin
  // What an anonymous method creates is not what is assigned
  if FToken.Kind in [ tkI_begin, tkI_procedure, tkI_function ] then
    FLastAssignedVar := '';

  if ( FToken.Kind = tkAssign ) and ( FPrevToken <> nil ) and ( ( FPrevToken.Kind >= tkIdent ) or FInlineTyped ) then
  begin
    // An object its owner frees elsewhere is not tracked ( IsOwnerHeldTarget ); "var X :=" is a local wherever it
    // stands, an initialization section included.
    // Nor is one a counted interface holds.  In "var X: TFoo := ..." the token before is the type, not the name.
    var sTarget     := string( FPrevToken.Value );
    var bQualified  := ( FPrevPrevToken <> nil ) and ( FPrevPrevToken.Kind = tkQualifier );
    if FInlineTyped then
    begin
      sTarget       := ''; // a declaration still being typed may have no name
      if FLocals.Count > FDeclarationStart then
        sTarget     := FLocals.Last.Name;
      bQualified    := False;
    end;
    var bInline     := ( FPrevPrevToken <> nil ) and ( FPrevPrevToken.Kind = tkI_var );
    if ( not bInline and IsOwnerHeldTarget( sTarget, bQualified ) ) or IsInterfaceLocal( sTarget ) then
      FLastAssignedVar := ''
    else
    begin
      FLastAssignedVar := sTarget;
      FLastAssignedLine := FToken.Line + 1;
      FAssignedType := '';
      FAssignedOuter := '';
      FTypeArgumentDepth := 0;
      FValueNesting := 0;
      FCastDepth    := 0;
      FOperandDepth := -1;
      FValueConditions := 0;
    end;
    FInlineTyped    := False;
  end
    // Detect .Create call
  else if ( FToken.Kind >= tkIdent ) and SameText( string( FToken.Value ), 'Create' ) and
    ( FPrevToken <> nil ) and ( FPrevToken.Kind = tkQualifier ) and ( FLastAssignedVar <> '' ) and
    ( FValueNesting = 0 ) and ( FOperandDepth < 0 ) then
  begin
    // A record has nothing to free.  The other branch of a conditional expression may have been noted for the same assignment already
    var bNoted      := ( FPendingCreates.Count > 0 ) and FPendingCreates.Last.IsOf( FLastAssignedVar, LocalIdOf( FLastAssignedVar ) ) and
      ( FPendingCreates.Last.Line = FLastAssignedLine );
    if not bNoted and ( DeclaredKind( FAssignedType, FAssignedOuter ) <> dtkRecord ) then
    begin
      var rPending: TQAPendingCreate;
      rPending.Name := FLastAssignedVar;
      rPending.LocalId := LocalIdOf( FLastAssignedVar );
      rPending.Raised := False;
      rPending.Line := FLastAssignedLine;
      rPending.InTry := FOpenTryCount > 0;
      FPendingCreates.Add( rPending );
      FOwnerStep    := 1;
      FCreatesComponent := IsComponent( FAssignedType, FAssignedOuter );
    end;
    if FValueConditions = 0 then // else its other branch may create one too
      FLastAssignedVar := '';
  end
    // A try protects the object created just before it ( "A := TA.Create; try" ); one created
    // earlier still leaks if that Create raises.
  else if FToken.Kind = tkI_try then
  begin
    // Every pending creation of that variable: "if X then A := TA.Create else A := TB.Create; try".
    // Those made inside an open try stand apart: the last one made outside is dropped as well, or a second object with
    // its own try inside would bring "A := ...; B := ...; try ... finally" back for A.
    // An object that was raised is not the one this try is for.
    DropRaisedCreates;
    if ( FPendingCreates.Count > 0 ) and FPendingCreates.Last.InTry then
      DropPendingCreates( FPendingCreates.Last.Name, FPendingCreates.Last.LocalId, True );
    for var iP := FPendingCreates.Count - 1 downto 0 do
      if not FPendingCreates[ iP ].InTry then
      begin
        DropPendingCreates( FPendingCreates[ iP ].Name, FPendingCreates[ iP ].LocalId, False );
        Break;
      end;
  end
    // Check for method end - report unprotected creates. The block stack
    // is already updated for this 'end', so a block count of 0 means we
    // have returned to top level (end of the routine body).
  else if ( FToken.Kind = tkI_end ) and ( FBlockCount = 0 ) then
  begin
    ReportPendingCreates;
  end;

  TrackAssignedValue;

  case FToken.Kind of
    tkLessThan:
      Inc( FTypeArgumentDepth );
    tkGreaterThan:
      Dec( FTypeArgumentDepth );
  else
    if ( FToken.Kind >= tkIdent ) and ( FTypeArgumentDepth <= 0 ) then
    begin
      FAssignedOuter := if ( FPrevToken <> nil ) and ( FPrevToken.Kind = tkQualifier ) then FAssignedType else '';
      FAssignedType := string( FToken.Value );
    end;
  end;

  // The assignment ends with its statement, so a later .Create ( raise EFoo.Create ) is
  // not blamed on it.
  if FToken.Kind in [ tkSemicolon, tkI_end, tkI_except, tkI_finally, tkI_until ] then
    FLastAssignedVar := '';
end;

function IssueCell( const Issue: TCodeQualityIssue; Column: Integer ): string;
begin
  case Column of
    0: Result       := Issue.UnitName;
    1: Result       := IntToStr( Issue.Line );
    2: Result       := IssueCategoryToString( Issue.Category );
    3: Result       := IssueSeverityToString( Issue.Severity );
    4: Result       := Issue.Description;
    5: Result       := Issue.FileName;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'The results list has no column %d', [ Column ] );
  end;
end;

function FilterIssues( const Issues: TArray<TCodeQualityIssue>; const Category, Severity: string ): TArray<Integer>;
begin
  SetLength( Result, Length( Issues ) );
  var iCount        := 0;
  for var I := 0 to High( Issues ) do
    if ( ( Category = cAllIssues ) or ( IssueCategoryToString( Issues[ I ].Category ) = Category ) ) and
      ( ( Severity = cAllIssues ) or ( IssueSeverityToString( Issues[ I ].Severity ) = Severity ) ) then
    begin
      Result[ iCount ] := I;
      Inc( iCount );
    end;
  SetLength( Result, iCount );
end;

function IssueSummary( Shown, Total: Integer; Filtered: Boolean; const ProjectName: string; const Unread: TArray<string> ): string;
begin
  Result            := FoundText( Shown, Total, Filtered, 'issue(s) in ' + ProjectName );
  if Unread <> nil then
    Result          := Result + Format( '; %d file(s) could not be read: %s', [ Length( Unread ), UnreadFilesText( Unread ) ] );
end;

procedure SortIssues( const Issues: TArray<TCodeQualityIssue>; var Rows: TArray<Integer>; Column: Integer; Ascending: Boolean );
begin
  SortResultRows( Rows, Ascending,
    function( Left, Right: Integer ): Integer
    begin
      if Column = 1 then
        Result      := Issues[ Left ].Line - Issues[ Right ].Line
      else
        Result      := CompareText( IssueCell( Issues[ Left ], Column ), IssueCell( Issues[ Right ], Column ) );
    end );
end;

function FindIssueRow( const Issues: TArray<TCodeQualityIssue>; const Rows: TArray<Integer>; const Prefix: string;
  Start: Integer; Wrap: Boolean ): Integer;
begin
  Result            := FindResultRow( Rows, Prefix, Start, Wrap,
    function( Index: Integer ): string
    begin
      Result        := Issues[ Index ].UnitName;
    end );
end;

function AnalyzeCodeQuality( const Source: UTF8String; const FileName: string;
  const Options: TCodeQualityOptions; ProjectTypes, LibraryTypes: TDeclaredTypes ): TArray<TCodeQualityIssue>;
begin
  var Analysis      := TCodeQualityAnalysis.Create( FileName, Options, ProjectTypes, LibraryTypes );
  try
    Result          := Analysis.Run( Source );
  finally
    Analysis.Free;
  end;
end;

end.
