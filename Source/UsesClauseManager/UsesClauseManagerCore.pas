{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Pure analysis core for the Uses Clause Manager: builds a database of what each unit exports
/// from its interface section, records which identifiers a unit actually uses in its own interface
/// and implementation sections, and from those two facts decides where each used unit belongs and
/// rewrites the uses clauses accordingly.
/// </summary>
/// <remarks>
/// RTL and <c>DelphiLexer</c> only by design - no ToolsAPI, no VCL and no IDE - so the interesting
/// logic is unit-testable outside the IDE, in the same way as <c>PathCompactorCore</c> and
/// <c>ProjectGroupSorterCore</c>.
///
/// The one thing the IDE knows and this unit does not is which directories to scan, so the caller
/// supplies them to <see cref="TUnitExportsDatabase.BuildFromDirectories"/>. That, and
/// <see cref="TUnitExportsDatabase.ScanSource"/> taking source text rather than a file name, are
/// what keep this unit free of the IDE.
/// </remarks>
unit UsesClauseManagerCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, DelphiLexer;

type
  /// <summary>Identifies which uses-clause section a unit appears in.</summary>
  TUsesSection = ( usInterface, usImplementation );

  /// <summary>A name that the condition of a compiler directive uses.</summary>
  TConditionName = record
    /// <summary>The name, without an escape.</summary>
    Name: string;
    /// <summary>What it is written with ( <c>SysUtils</c> of <c>SysUtils.Foo</c> ); empty for none.</summary>
    Qualifier: string;
  end;

  /// <summary>Categorises an identifier exported from a unit's interface section.</summary>
  TExportKind = ( ekType, ekProcedure, ekFunction, ekConst, ekVar );

  /// <summary>One identifier exported from a unit's interface section.</summary>
  TUnitExport = record
    /// <summary>The exported identifier name.</summary>
    Identifier: string;
    /// <summary>The kind of declaration (type, procedure, function, const, var).</summary>
    Kind: TExportKind;
  end;

  /// <summary>
  /// Result for a single used unit: where it currently lives, where it should live and why.
  /// The two TStringList fields are owned and must be freed by the caller.
  /// </summary>
  TUnitPlacement = record
    /// <summary>Name of the used unit.</summary>
    UnitName: string;
    /// <summary>Section in which the unit currently appears.</summary>
    CurrentSection: TUsesSection;
    /// <summary>Section the analyser recommends.</summary>
    RecommendedSection: TUsesSection;
    /// <summary>Human-readable explanation of the recommendation.</summary>
    Reason: string;
    /// <summary>Identifiers from this unit detected in the interface section.</summary>
    IdentifiersUsedInInterface: TStringList;
    /// <summary>Identifiers from this unit detected in the implementation section.</summary>
    IdentifiersUsedInImplementation: TStringList;
  end;

  /// <summary>Reads a unit's text for <see cref="TUnitExportsDatabase.ScanUnit"/>, so the IDE can
  /// give an open unit's editor buffer in place of the file on disk.</summary>
  /// <param name="UnitPath">Full path of the unit.</param>
  /// <param name="Source">Receives the text as UTF-8 without a BOM.</param>
  /// <returns>False when the unit can be read neither from an editor nor from disk.</returns>
  TReadUnitSourceFunc = reference to function( const UnitPath: string; out Source: UTF8String ): Boolean;

  /// <summary>What the database knows about one scanned unit.</summary>
  TScannedUnit = class
  private
    /// <summary>Backing field for <see cref="Name"/>.</summary>
    FName: string;
    /// <summary>The file the unit was read from; empty when its text was handed over.</summary>
    FFileName: string;
    /// <summary>Hash of the text that was scanned, to notice an edit made since.</summary>
    FSourceHash: Integer;
    /// <summary>Backing field for <see cref="ExportList"/>.</summary>
    FExports: TList<TUnitExport>;
    /// <summary>Backing field for <see cref="InterfaceUses"/>.</summary>
    FInterfaceUses: TStringList;
    /// <summary>Backing field for <see cref="IncludesFile"/>.</summary>
    FIncludesFile: Boolean;
    /// <summary>Backing field for <see cref="Incomplete"/>.</summary>
    FIncomplete: Boolean;
    /// <summary>Backing field for <see cref="HasUnseenUses"/>.</summary>
    FHasUnseenUses: Boolean;
    /// <summary>Backing field for <see cref="DeclaresHelper"/>.</summary>
    FDeclaresHelper: Boolean;
    /// <summary>Backing field for <see cref="DeclaresInline"/>.</summary>
    FDeclaresInline: Boolean;
    /// <summary>The text that was scanned, when it came from no file, until the start-up code is asked for.</summary>
    FSource: UTF8String;
    /// <summary>True once <see cref="FRunsStartUpCode"/> is known.</summary>
    FStartUpCodeRead: Boolean;
    /// <summary>What <see cref="TUnitExportsDatabase.RunsStartUpCode"/> found.</summary>
    FRunsStartUpCode: Boolean;
  public
    /// <summary>Creates an entry with no exports.</summary>
    /// <param name="AUnitName">The unit's name.</param>
    constructor Create( const AUnitName: string );
    /// <summary>Releases the owned lists.</summary>
    destructor Destroy; override;
    /// <summary>The unit's name.</summary>
    property Name: string read FName;
    /// <summary>The identifiers the interface section declares; may be empty.</summary>
    property ExportList: TList<TUnitExport> read FExports;
    /// <summary>The units named in the interface uses clause.</summary>
    property InterfaceUses: TStringList read FInterfaceUses;
    /// <summary>True when the interface section includes a file ( {$I file} ), which is not read: the unit may
    /// then export more than <see cref="ExportList"/> says.</summary>
    property IncludesFile: Boolean read FIncludesFile;
    /// <summary>True when a type or bracket of the interface does not end, or an <c>end</c> has no type, under some conditions
    /// at least, or when these are too many to read it under each: the unit may export more than was seen.</summary>
    property Incomplete: Boolean read FIncomplete;
    /// <summary>True when the interface may use a unit that is not in <see cref="InterfaceUses"/>: its uses clause includes a file, which
    /// is not read, or the conditions are too many to read the interface under each.</summary>
    /// <remarks>An include anywhere else does not count, unlike for <see cref="IncludesFile"/>, though one in front of the
    /// declarations could hold a whole clause: it nearly always holds defines, as in two units that <c>System.SysUtils</c> leads
    /// to, and with the RTL's source in the database that would refuse nearly every move up.</remarks>
    property HasUnseenUses: Boolean read FHasUnseenUses;
    /// <summary>True when the interface declares a class or record helper.  Of two helpers for one type only the
    /// last in scope works, and no name in the using code shows which.</summary>
    property DeclaresHelper: Boolean read FDeclaresHelper;
    /// <summary>True when the interface declares an <c>inline</c> routine or method.</summary>
    property DeclaresInline: Boolean read FDeclaresInline;
  end;

  /// <summary>
  /// Database of what identifiers each unit exports. Built by scanning the interface
  /// sections of every .pas file found in the project's search path.
  /// </summary>
  TUnitExportsDatabase = class
  private
    /// <summary>Maps lower-case unit name -&gt; what was read of it.</summary>
    FUnits: TObjectDictionary<string, TScannedUnit>;
    /// <summary>Reverse lookup: lower-case identifier -&gt; list of unit names that export it.</summary>
    FIdentifierToUnits: TDictionary<string, TStringList>;
    /// <summary>Lower-case unit name -&gt; the file the compiler takes for it, when that could not be read or was not there: no
    /// other file of the name is read in its place.</summary>
    FUnreadUnits: TDictionary<string, string>;
    /// <summary>Backing field for <see cref="SkippedFiles"/>.</summary>
    FSkippedFiles: TStringList;
    /// <summary>Backing field for <see cref="ProgressFileName"/>.</summary>
    FProgressFileName: string;
    /// <summary>Backing field for <see cref="BuiltFor"/>.</summary>
    FBuiltFor: string;
    /// <summary>Backing field for <see cref="OnReadSource"/>.</summary>
    FOnReadSource: TReadUnitSourceFunc;
    /// <summary>Reads a unit through <see cref="OnReadSource"/> or from disk; a failure is added to <see cref="SkippedFiles"/>.</summary>
    /// <param name="UnitPath">Full path of the unit.</param>
    /// <param name="Source">Receives the text as UTF-8 without a BOM.</param>
    /// <returns>False when the unit could not be read.</returns>
    function ReadUnit( const UnitPath: string; out Source: UTF8String ): Boolean;
    /// <summary>Scans the text of a file, and remembers the file.</summary>
    /// <param name="UnitName">The unit's name; the database does not hold it yet.</param>
    /// <param name="UnitPath">Full path of the file.</param>
    /// <param name="Source">Its text as UTF-8 without a BOM.</param>
    procedure ScanFile( const UnitName, UnitPath: string; const Source: UTF8String );
    /// <summary>Forgets one unit and its place in the reverse lookup.</summary>
    /// <param name="AUnit">The unit; freed by this call.</param>
    procedure RemoveUnit( AUnit: TScannedUnit );
  public
    /// <summary>Creates an empty database.</summary>
    constructor Create;
    /// <summary>Releases all owned resources.</summary>
    destructor Destroy; override;
    /// <summary>Empties the exports and reverse-lookup dictionaries.</summary>
    procedure Clear;
    /// <summary>Builds the database by scanning every .pas file in each of the supplied directories.</summary>
    /// <param name="ADirectories">Directories to scan, in search order. Entries are trimmed and expanded,
    /// a relative entry against <paramref name="ABaseDirectory"/>; missing and repeated ones are skipped.</param>
    /// <param name="AOnProgress">Optional callback fired per file (read <see cref="ProgressFileName"/> for the current file).</param>
    /// <param name="ABaseDirectory">Directory relative entries are resolved against ( the project's
    /// folder ); empty to resolve them against the process's current directory.</param>
    /// <param name="AFirstFiles">Units scanned before any directory, by full path: those the project itself lists.  The compiler
    /// takes them from where the project says, whatever the search path holds.</param>
    /// <remarks>The IDE-facing <c>BuildFromSearchPath</c>, which derives these directories from an
    /// <c>IOTAProject</c>, is a class helper in the <c>UsesClauseManager</c> unit. Keeping it there is
    /// what leaves this unit free of ToolsAPI, and therefore testable outside the IDE.  When two
    /// directories hold a unit of the same name, the first one found wins, as it does for the compiler.</remarks>
    procedure BuildFromDirectories( ADirectories: TStrings; AOnProgress: TNotifyEvent; const ABaseDirectory: string = '';
      const AFirstFiles: TArray<string> = nil );
    /// <summary>Returns the absolute form of one search-path entry.</summary>
    /// <param name="ADirectory">The entry, absolute or relative.</param>
    /// <param name="ABaseDirectory">Directory a relative entry is resolved against; empty for the current directory.</param>
    /// <returns>The expanded directory without a trailing delimiter, or an empty string for a blank entry.</returns>
    class function ResolveDirectory( const ADirectory, ABaseDirectory: string ): string;
    /// <summary>Scans a single unit file and adds its interface exports to the database.</summary>
    /// <param name="UnitPath">Full path of the .pas file. A file that does not exist or whose unit name was
    /// already scanned is skipped; one that fails to load is skipped and listed in <see cref="SkippedFiles"/>.</param>
    /// <remarks>The first file of a name is the one the compiler takes.  When it is not there or cannot be read, the unit stays
    /// unknown: until <see cref="Clear"/>, only that same file is tried again.</remarks>
    procedure ScanUnit( const UnitPath: string );
    /// <summary>Reads a unit scanned from a file again, and scans it again when its text has changed since.  A unit that
    /// can no longer be read is forgotten: what it exports now is unknown.  A unit that changed, or is forgotten, is freed.</summary>
    /// <param name="UnitName">Unit name, matched case-insensitively; one the database does not know is ignored.</param>
    procedure RefreshUnit( const UnitName: string );
    /// <summary>True when the unit's file is known but could not be read, at the build or since: what it uses is unknown.</summary>
    /// <param name="UnitName">Unit name, matched case-insensitively.</param>
    /// <returns>False for a unit that was scanned, and for one the database never met.</returns>
    function IsUnread( const UnitName: string ): Boolean;
    /// <summary>Adds the interface exports of an already-loaded unit source to the database.</summary>
    /// <param name="UnitName">Name to record the exports under, without path or extension.</param>
    /// <param name="UnitPath">Path the lexer reports in diagnostics. Any label will do when the source
    /// did not come from disk.</param>
    /// <param name="Source">UTF-8 source text of the unit.</param>
    /// <remarks>This is the seam the unit tests use: it needs no file on disk.  Only declared names
    /// are recorded: the name starting each type, const and var declaration and each routine's
    /// name, never a parameter, return, field or member.  A second unit of a name already in the
    /// database is skipped and logged, never added.</remarks>
    /// <exception cref="EProgrammerNotFound">A value no branch handles: a fault in the plug-in itself.</exception>
    procedure ScanSource( const UnitName, UnitPath: string; const Source: UTF8String );
    /// <summary>Returns what is known about a unit, or nil if the unit was not scanned.</summary>
    /// <param name="UnitName">Unit name, matched case-insensitively.</param>
    /// <returns>The scanned unit, owned by the database, or nil.</returns>
    function FindUnit( const UnitName: string ): TScannedUnit;
    /// <summary>True when a scanned unit runs code of its own at start-up or shut-down ( <see cref="HasStartupCode"/>,
    /// <see cref="HasInitializationBlock"/> ).  The whole unit is read for it, so only when asked, and once.</summary>
    /// <param name="AUnit">A unit of this database.</param>
    /// <returns>True also when the unit cannot be read again.</returns>
    function RunsStartUpCode( AUnit: TScannedUnit ): Boolean;
    /// <summary>Returns the list of exports for a unit ( empty when it exports nothing ), or nil if the unit was not scanned.</summary>
    /// <param name="UnitName">Unit name, matched case-insensitively.</param>
    /// <returns>The unit's exports, owned by the database, or nil.</returns>
    function GetExports( const UnitName: string ): TList<TUnitExport>;
    /// <summary>Returns the units that export the given identifier, or nil if unknown.</summary>
    /// <param name="Identifier">Identifier, matched case-insensitively.</param>
    /// <returns>The providing units, owned by the database, or nil.</returns>
    function FindUnitsForIdentifier( const Identifier: string ): TStringList;

    /// <summary>Returns the number of units currently held in the database.</summary>
    /// <returns>The number of units scanned into the database.</returns>
    function GetUnitCount: Integer;
    /// <summary>Name of the file currently being scanned (updated for the <c>OnProgress</c> callback).</summary>
    property ProgressFileName: string read FProgressFileName;
    /// <summary>Number of units in the database.</summary>
    property UnitCount: Integer read GetUnitCount;
    /// <summary>What the database was built for ( the project's file ), set by its builder once a
    /// build has finished; empty after <see cref="Clear"/>, so a failed or partial build never
    /// passes for a finished one.  A caller compares it with the project it is about to judge.</summary>
    property BuiltFor: string read FBuiltFor write FBuiltFor;
    /// <summary>The files that could not be read since the last <see cref="Clear"/>, one "path: reason" line each.  Their
    /// exports are unknown, so no unit is moved on the strength of them.</summary>
    property SkippedFiles: TStringList read FSkippedFiles;
    /// <summary>Reads each unit for <see cref="ScanUnit"/>; when not assigned, the file on disk is read.</summary>
    property OnReadSource: TReadUnitSourceFunc read FOnReadSource write FOnReadSource;
  end;

  /// <summary>One reference to a unit appearing in a uses clause, along with its line number.</summary>
  TUsedUnitInfo = record
    /// <summary>Name of the unit (may include dotted prefixes).</summary>
    UnitName: string;
    /// <summary>The section (interface/implementation) in which the unit was used.</summary>
    Section: TUsesSection;
    /// <summary>Source line number of the unit reference.</summary>
    LineNumber: Integer;
  end;

  /// <summary>
  /// Tokenises a unit's source and records which identifiers are used in the interface
  /// vs implementation sections, plus any qualified references (UnitName.Identifier).
  /// </summary>
  TIdentifierUsageAnalyzer = class
  private
    /// <summary>Backing field for <see cref="AnalysedUnit"/>.</summary>
    FAnalysedUnit: string;
    /// <summary>Identifiers seen in the interface section.</summary>
    FInterfaceIdentifiers: TStringList;
    /// <summary>Identifiers seen in the implementation section.</summary>
    FImplementationIdentifiers: TStringList;
    /// <summary>Backing field for <see cref="InterfaceUnqualified"/>.</summary>
    FInterfaceUnqualified: TStringList;
    /// <summary>Backing field for <see cref="ImplementationUnqualified"/>.</summary>
    FImplementationUnqualified: TStringList;
    /// <summary>Backing field for <see cref="InterfaceQualified"/>.</summary>
    FInterfaceQualified: TStringList;
    /// <summary>Backing field for <see cref="ImplementationQualified"/>.</summary>
    FImplementationQualified: TStringList;
    /// <summary>Backing field for <see cref="InterfaceIncludesFile"/>.</summary>
    FInterfaceIncludesFile: Boolean;
    /// <summary>Backing field for <see cref="InterfaceConditionNames"/>.</summary>
    FInterfaceConditionNames: TStringList;
    /// <summary>Backing field for <see cref="ImplementationIncludesFile"/>.</summary>
    FImplementationIncludesFile: Boolean;
    /// <summary>Backing field for <see cref="HasUnseenUnits"/>.</summary>
    FHasUnseenUnits: Boolean;
    /// <summary>Backing field for <see cref="DeclaresInline"/>.</summary>
    FDeclaresInline: Boolean;
    /// <summary>Units listed in the interface uses clause.</summary>
    FInterfaceUsedUnits: TList<TUsedUnitInfo>;
    /// <summary>Units listed in the implementation uses clause.</summary>
    FImplementationUsedUnits: TList<TUsedUnitInfo>;
    /// <summary>Identifiers the interface section REFERENCES: <see cref="FInterfaceIdentifiers"/>
    /// without the names it declares ( a routine, parameter, field, property, type or constant ).</summary>
    FInterfaceReferences: TStringList;
    /// <summary>Used units the interface section names as a qualifier ( <c>SysUtils.Exception</c> ).</summary>
    FInterfaceQualifiers: TStringList;
    /// <summary>Used units the implementation section names as a qualifier.</summary>
    FImplementationQualifiers: TStringList;
    /// <summary>Names written as attributes in the interface section ( <c>[TestFixture]</c> ).</summary>
    FInterfaceAttributes: TStringList;
    /// <summary>Names written as attributes in the implementation section.</summary>
    FImplementationAttributes: TStringList;
  public
    /// <summary>Creates the analyser with empty result collections.</summary>
    constructor Create;
    /// <summary>Releases all owned collections.</summary>
    destructor Destroy; override;
    /// <summary>Tokenises the supplied source and populates all result properties.</summary>
    /// <param name="Source">UTF-8 source code of a single Pascal unit.</param>
    procedure Analyze( const Source: UTF8String ); overload;
    /// <summary>As the overload that takes the text, on tokens another reading may already have made.</summary>
    /// <param name="Lexer">A lexer of the unit's text; it is read from the start, wherever it stands.</param>
    procedure Analyze( Lexer: TDelphiLexer ); overload;
    /// <summary>Clears all collected identifiers and unit references.</summary>
    procedure Clear;
    /// <summary>The name after <c>unit</c>; empty for a source that has none.</summary>
    property AnalysedUnit: string read FAnalysedUnit;
    /// <summary>Identifiers detected in the interface section of the analysed source.</summary>
    property InterfaceIdentifiers: TStringList read FInterfaceIdentifiers;
    /// <summary>Identifiers detected in the implementation section of the analysed source.</summary>
    property ImplementationIdentifiers: TStringList read FImplementationIdentifiers;
    /// <summary>Identifiers the interface section writes without a used unit in front of them at least once; the others
    /// say themselves which unit they come from.</summary>
    property InterfaceUnqualified: TStringList read FInterfaceUnqualified;
    /// <summary>The same for the implementation section.</summary>
    property ImplementationUnqualified: TStringList read FImplementationUnqualified;
    /// <summary>The "Unit.Identifier" references of the interface section, as written.  Only a
    /// qualifier that names a used unit counts: <c>Self.X</c>, <c>TAlign.alClient</c> or
    /// <c>Config.MaxItems</c> is no unit reference, and recording one hid a real unqualified use.</summary>
    property InterfaceQualified: TStringList read FInterfaceQualified;
    /// <summary>The "Unit.Identifier" references of the implementation section, as written.</summary>
    property ImplementationQualified: TStringList read FImplementationQualified;
    /// <summary>True when the interface section includes a file ( {$I file} ), whose text is not read.</summary>
    property InterfaceIncludesFile: Boolean read FInterfaceIncludesFile;
    /// <summary>The names the conditions of the interface's <c>{$IF}</c> directives use, such as TFoo of
    /// <c>{$IF Declared( TFoo )}</c>; they are among the interface's identifiers too.</summary>
    property InterfaceConditionNames: TStringList read FInterfaceConditionNames;
    /// <summary>True when the implementation section includes a file, whose text is not read.</summary>
    property ImplementationIncludesFile: Boolean read FImplementationIncludesFile;
    /// <summary>True when a uses clause may hold a unit that is in neither list: in an include file, or behind a ";" that
    /// stands in one branch of a conditional block only.</summary>
    property HasUnseenUnits: Boolean read FHasUnseenUnits;
    /// <summary>True when either section has an <c>inline</c> routine.  What such a routine calls inline has to come from a unit of
    /// the interface clause, or it is not expanded there.</summary>
    property DeclaresInline: Boolean read FDeclaresInline;
    /// <summary>Identifiers the interface section references unqualified, never the names it declares: a used
    /// unit that exports <c>Log</c> is not needed by an interface that declares its own
    /// <c>procedure Log</c>.  Directive words are left out: most are the directive ( <c>read</c>, <c>stored</c> ).  So is a name
    /// after a dot, which belongs to what stands before it ( <c>TBase.TItem</c> ), unless that is a unit of the implementation clause.</summary>
    property InterfaceReferences: TStringList read FInterfaceReferences;
    /// <summary>Used units named as a qualifier in the interface section.</summary>
    property InterfaceQualifiers: TStringList read FInterfaceQualifiers;
    /// <summary>Used units named as a qualifier in the implementation section.</summary>
    property ImplementationQualifiers: TStringList read FImplementationQualifiers;
    /// <summary>Names written as attributes in the interface section: <c>TestFixture</c> for
    /// <c>[TestFixture]</c>, which is the class <c>TestFixtureAttribute</c>.</summary>
    property InterfaceAttributes: TStringList read FInterfaceAttributes;
    /// <summary>Names written as attributes in the implementation section.</summary>
    property ImplementationAttributes: TStringList read FImplementationAttributes;
    /// <summary>Units found in the interface uses clause.</summary>
    property InterfaceUsedUnits: TList<TUsedUnitInfo> read FInterfaceUsedUnits;
    /// <summary>Units found in the implementation uses clause.</summary>
    property ImplementationUsedUnits: TList<TUsedUnitInfo> read FImplementationUsedUnits;
  end;

  /// <summary>
  /// One text edit of a uses clause: <see cref="DeleteCount"/> bytes at byte offset
  /// <see cref="Offset"/> of the UTF-8 source are replaced by <see cref="Text"/>.
  /// </summary>
  /// <remarks>Offsets are 0-based UTF-8 byte offsets into the ORIGINAL source, which is what an
  /// <c>IOTAEditWriter</c> takes, so a list sorted by offset can be replayed through one writer
  /// ( CopyTo, DeleteTo, Insert ) without touching any other part of the buffer.</remarks>
  TUsesEdit = record
    /// <summary>0-based byte offset of the first byte replaced ( or of the insertion point ).</summary>
    Offset: Integer;
    /// <summary>Number of bytes removed at <see cref="Offset"/>; 0 for a pure insertion.</summary>
    DeleteCount: Integer;
    /// <summary>UTF-8 text inserted at <see cref="Offset"/>; empty for a pure deletion.</summary>
    Text: UTF8String;
  end;

  /// <summary>
  /// Combines the exports database and a usage analyser to compute placement
  /// recommendations for each used unit and to rewrite the source's uses clauses.
  /// </summary>
  TUsesClauseRefactorer = class
  private
    /// <summary>Reference to the project-wide exports database (not owned).</summary>
    FExportsDB: TUnitExportsDatabase;
    /// <summary>Owned analyser used to inspect the source.</summary>
    FUsageAnalyzer: TIdentifierUsageAnalyzer;
    /// <summary>Backing field for <see cref="RightMargin"/>.</summary>
    FRightMargin: Integer;
    /// <summary>Backing field for <see cref="EveryUnitOnSingleLine"/>.</summary>
    FEveryUnitOnSingleLine: Boolean;

  public
    /// <summary>Creates a refactorer that consults the supplied exports database.</summary>
    /// <param name="AExportsDB">Database to consult; not owned by this instance.</param>
    constructor Create( AExportsDB: TUnitExportsDatabase );
    /// <summary>Releases the owned analyser.</summary>
    destructor Destroy; override;
    /// <summary>Analyses the source and returns one <see cref="TUnitPlacement"/> per used unit.</summary>
    /// <remarks>The caller takes ownership of the TStringList fields inside each returned record.
    /// <para>A move is recommended only when it changes no name's meaning: the unit's exports are known, the section it
    /// leaves does not use it, and no name either section uses would come from another unit afterwards ( the last unit in
    /// scope wins ), nor does the unit run start-up code, whose order a move would change.  Otherwise the unit stays, and the
    /// reason says what is in the way.  Start-up code of the units it brings in is not looked for.  A used unit edited since the
    /// database was built is read again first.</para></remarks>
    /// <returns>One placement per unit in either uses clause.</returns>
    /// <param name="Source">The unit's source as UTF-8.</param>
    function Analyze( const Source: UTF8String ): TArray<TUnitPlacement>;
    /// <summary>
    /// Plans the uses-clause edits that move every unit whose placement differs from its current
    /// section, entry by entry: the entry's own text ( a dotted name, an <c>in '...'</c> path ) is
    /// moved, a "//" comment that describes it on its line with it, and every other part of both clauses - comments,
    /// compiler directives, layout - is kept.
    /// </summary>
    /// <param name="Source">UTF-8 source the placements were computed from.</param>
    /// <param name="Placements">Placements; those with CurrentSection &lt;&gt; RecommendedSection move.</param>
    /// <param name="Edits">On success, the edits sorted by offset, non-overlapping; empty when nothing moves.</param>
    /// <param name="ErrorMessage">On refusal, why the source cannot be edited safely.</param>
    /// <returns>True with the edits, or False ( and no edits ) when the clause shape cannot be edited
    /// safely: a moved unit inside a conditional block or missing from the source, a deletion that
    /// would swallow a comment or directive, a moved unit's comment without a place in the target clause, a clause
    /// whose conditional blocks do not balance, or a result that <see cref="UsesChangeProblem"/> finds wrong.</returns>
    function PlanMoves( const Source: UTF8String; const Placements: TArray<TUnitPlacement>;
      out Edits: TArray<TUsesEdit>; out ErrorMessage: string ): Boolean;
    /// <summary>Applies planned edits to a copy of the source.</summary>
    /// <param name="Source">The source the edits were planned against.</param>
    /// <param name="Edits">Edits sorted by offset, as <see cref="PlanMoves"/> returns them.</param>
    /// <returns>The edited source.</returns>
    class function ApplyEdits( const Source: UTF8String; const Edits: TArray<TUsesEdit> ): UTF8String;
    /// <summary>Returns a rewritten copy of <paramref name="Source"/> with uses clauses adjusted to match the placements.</summary>
    /// <param name="Source">UTF-8 source the placements were computed from.</param>
    /// <param name="Placements">Placements; those with CurrentSection &lt;&gt; RecommendedSection move.</param>
    /// <param name="ErrorMessage">Empty on success; on refusal, why the source was left unchanged.</param>
    /// <returns>The rewritten source, or <paramref name="Source"/> itself when nothing moves or the
    /// edit was refused.</returns>
    function GenerateRefactoredSource( const Source: UTF8String;
      const Placements: TArray<TUnitPlacement>; out ErrorMessage: string ): UTF8String; overload;
    /// <summary>As the three-parameter overload, discarding the refusal reason.</summary>
    /// <param name="Source">UTF-8 source the placements were computed from.</param>
    /// <param name="Placements">Placements; those with CurrentSection &lt;&gt; RecommendedSection move.</param>
    /// <returns>The rewritten source, or <paramref name="Source"/> unchanged.</returns>
    function GenerateRefactoredSource( const Source: UTF8String;
      const Placements: TArray<TUnitPlacement> ): UTF8String; overload;
    /// <summary>The column a line of a uses clause is wrapped at when <see cref="PlanMoves"/> adds to it; 160 at first.</summary>
    property RightMargin: Integer read FRightMargin write FRightMargin;
    /// <summary>True to start a line for every unit <see cref="PlanMoves"/> puts into the implementation's clause.</summary>
    property EveryUnitOnSingleLine: Boolean read FEveryUnitOnSingleLine write FEveryUnitOnSingleLine;
  end;

/// <summary>True when code that uses the given names uses an export: by its name, or, for an attribute class, by the name
/// the attribute is written with ( <c>[TestFixture]</c> is <c>TestFixtureAttribute</c> ).</summary>
/// <param name="ANames">The names the code uses; a sorted, case-insensitive list.</param>
/// <param name="AAttributes">The names it writes as attributes; a sorted, case-insensitive list.  Only these count
/// without the suffix: the word "stored" is no use of a <c>StoredAttribute</c>.</param>
/// <param name="AExport">The exported identifier.</param>
/// <returns>True when the export is used.</returns>
function ExportIsMentioned( ANames, AAttributes: TStringList; const AExport: string ): Boolean;

/// <summary>Removes the escape of an &amp;-escaped identifier: <c>&amp;Type</c> is the name <c>Type</c>, and may be written without
/// the escape after a dot.  The lexer keeps it, so every name is passed through here before it is compared or kept.</summary>
/// <param name="AName">The identifier as written.</param>
/// <returns>The name without a leading &amp;.</returns>
function BareName( const AName: string ): string;

/// <summary>What an analysis found, in one line: how many units the clauses use, and how many of them ought to move.</summary>
/// <param name="APlacements">The result of <c>TUsesClauseRefactorer.Analyze</c>.</param>
/// <param name="AIsUnit">False for a project, package or include file, which has no two uses clauses.</param>
/// <returns>The line, without a full stop.</returns>
function PlacementSummary( const APlacements: TArray<TUnitPlacement>; AIsUnit: Boolean ): string;

/// <summary>The names a compiler directive's condition ( <c>{$IF}</c>, <c>{$ELSEIF}</c> ) uses: the compiler looks them up where
/// the directive stands, so a unit can be needed for them alone.  <c>Defined( X )</c> asks for a symbol, not for a name.</summary>
/// <param name="ADirective">The directive as written.</param>
/// <returns>The names in order; none for any other directive.</returns>
function ConditionNames( const ADirective: string ): TArray<TConditionName>;

/// <summary>True when a qualifier written in the code names a unit: in full, by the last part of a dotted unit name, or as a
/// scoped name ( <c>System.SysUtils</c> ) of a unit listed without its scope.</summary>
/// <param name="AQualifier">The qualifier, without the escape of any part.</param>
/// <param name="AUnitName">The unit's name.</param>
/// <returns>True when it can stand for the unit.</returns>
function QualifierNamesUnit( const AQualifier, AUnitName: string ): Boolean;

type
  /// <summary>What an edit does to a unit in the uses clauses.</summary>
  TUsesAction = (
    /// <summary>Wherever it was used, it ends in the named clause, once, and in no other.</summary>
    uaMove,
    /// <summary>It ends in the named clause, once, and in no other, also where it was not used before.</summary>
    uaAdd,
    /// <summary>It leaves the named clause; the other one stays as it is.</summary>
    uaRemove
  );

  /// <summary>One thing an edit of the uses clauses is to do.</summary>
  TUsesChange = record
    /// <summary>The unit.</summary>
    UnitName: string;
    /// <summary>What is to happen to it.</summary>
    Action: TUsesAction;
    /// <summary>The clause it goes to, or leaves when it is removed.</summary>
    Section: TUsesSection;
  end;

/// <summary>Checks an edit of the uses clauses before it is made.  Under every combination of the compiler conditions the
/// clauses depend on, each changed unit must end where its <see cref="TUsesAction"/> says, every other entry must be where it
/// was, and the clauses must be such as the compiler takes.  What cannot be seen is refused: an include file in a clause, or
/// at the start of a section without one, in any branch, and a condition that the edit itself may answer.</summary>
/// <param name="ABefore">The unit's source.</param>
/// <param name="AAfter">The source after the edit.</param>
/// <param name="AChanges">What the edit is to do.</param>
/// <returns>Why the edit must not be made; '' when it is right.  A combination under which the clauses could not be read
/// before is no combination the unit compiles under, and is not checked.</returns>
/// <exception cref="EProgrammerNotFound">A value no branch handles: a fault in the plug-in itself.</exception>
function UsesChangeProblem( const ABefore, AAfter: UTF8String; const AChanges: TArray<TUsesChange> ): string;

/// <summary>The line break a text uses, so that text put into it does not give it mixed line ends.</summary>
/// <param name="ASource">The text.</param>
/// <returns>LF when the first line ends with it alone, else CR LF.</returns>
function LineBreakOf( const ASource: UTF8String ): UTF8String;

/// <summary>
/// True when the source runs code of its own at start-up or shut-down: an
/// <c>initialization</c> or <c>finalization</c> section, or a class constructor or destructor.
/// </summary>
/// <param name="ASource">UTF-8 source text of one unit, without a BOM.</param>
/// <returns>True when any of them is present; words inside comments and strings do not count.</returns>
/// <remarks>An old-style unit body ( <c>begin ... end.</c> in place of an <c>initialization</c>
/// section ) is not detected; <see cref="HasInitializationBlock"/> finds it.</remarks>
function HasStartupCode( const ASource: UTF8String ): Boolean; overload;

/// <summary>As the overload that takes the text, on tokens another reading may already have made.</summary>
/// <param name="ALexer">A lexer of the unit's text; it is read from the start, wherever it stands.</param>
/// <returns>True when the unit runs code of its own.</returns>
function HasStartupCode( ALexer: TDelphiLexer ): Boolean; overload;

/// <summary>
/// True when the unit ends with an old-style initialization block, <c>begin ... end.</c>: the
/// final <c>end</c> closes a <c>begin</c> that belongs to no routine.
/// </summary>
/// <param name="Lexer">A lexer of the unit's text; it is read from the start.</param>
/// <returns>True when the final end closes a block (any doubt about the structure also gives True).</returns>
function HasInitializationBlock( Lexer: TDelphiLexer ): Boolean;

implementation

uses
  Winapi.Windows, System.StrUtils, System.Generics.Defaults, System.Hash, ConditionalTokens, DirectiveRules;

function ExportIsMentioned( ANames, AAttributes: TStringList; const AExport: string ): Boolean;
const
  ATTRIBUTE_SUFFIX  = 'Attribute';
begin
  Result            := ANames.IndexOf( AExport ) >= 0;
  if not Result and ( Length( AExport ) > Length( ATTRIBUTE_SUFFIX ) ) and AExport.EndsWith( ATTRIBUTE_SUFFIX, True ) then
    Result          := AAttributes.IndexOf( Copy( AExport, 1, Length( AExport ) - Length( ATTRIBUTE_SUFFIX ) ) ) >= 0;
end;

function PlacementSummary( const APlacements: TArray<TUnitPlacement>; AIsUnit: Boolean ): string;
begin
  if not AIsUnit then
    Exit( 'Not a unit: only a unit has two uses clauses to move units between' );
  if APlacements = nil then
    Exit( 'This unit uses no other unit' );

  var iMoves        := 0;
  for var rPlacement in APlacements do
    if rPlacement.CurrentSection <> rPlacement.RecommendedSection then
      Inc( iMoves );

  if Length( APlacements ) = 1 then
    Result          := '1 unit, '
  else
    Result          := Format( '%d units, ', [ Length( APlacements ) ] );
  if iMoves = 0 then
    Result          := Result + 'none to move'
  else
    Result          := Result + Format( '%d to move (in bold)', [ iMoves ] );
end;

function BareName( const AName: string ): string;
begin
  if ( AName <> '' ) and ( AName[ 1 ] = '&' ) then
    Result          := Copy( AName, 2, MaxInt )
  else
    Result          := AName;
end;

function QualifierNamesUnit( const AQualifier, AUnitName: string ): Boolean;
begin
  Result            := SameText( AQualifier, AUnitName ) or
    SameText( AQualifier, Copy( AUnitName, LastDelimiter( '.', AUnitName ) + 1, MaxInt ) ) or
    SameText( Copy( AQualifier, LastDelimiter( '.', AQualifier ) + 1, MaxInt ), AUnitName );
end;

function LineBreakOf( const ASource: UTF8String ): UTF8String;
begin
  Result            := #13#10;
  var iFeed         := Pos( UTF8String( #10 ), ASource );
  if ( iFeed = 1 ) or ( iFeed > 1 ) and ( ASource[ iFeed - 1 ] <> #13 ) then
    Result          := #10;
end;

/// <summary>True when a token kind can be a name.</summary>
/// <param name="AKind">The token kind.</param>
/// <returns>True for an identifier, including the directive words ( name, index, readonly, ... ).</returns>
function IsNameKind( AKind: TTokenKind ): Boolean;
begin
  Result            := ( AKind >= tkIdent ) and ( AKind < tkIdentStrictReserved );
end;

function ConditionNames( const ADirective: string ): TArray<TConditionName>;
var
  Part              : TToken;
begin
  Result            := nil;
  var sCondition    := DirectiveCondition( ADirective );
  if sCondition = '' then
    Exit;

  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( sCondition ) );
  try
    var sChain      := ''; // "SysUtils." of SysUtils.Foo
    var bSymbol     := False;
    while oLexer.NextTokenNoComment( Part ) do
      if IsNameKind( Part.Kind ) and SameText( Part.Value, 'Defined' ) then
        bSymbol     := True
      else if Part.Kind = tkRParan then
        bSymbol     := False
      else if IsNameKind( Part.Kind ) and not bSymbol then
      begin
        var rName: TConditionName;
        rName.Name  := BareName( Part.Value );
        rName.Qualifier := sChain.TrimRight( [ '.' ] );
        Result      := Result + [ rName ];
        var Next    := oLexer.LookAheadNoComment;
        if ( Next <> nil ) and ( Next.Kind = tkDot ) then
          sChain    := sChain + rName.Name + '.'
        else
          sChain    := '';
      end;
  finally
    oLexer.Free;
  end;
end;

/// <summary>Creates a sorted, case-insensitive list without duplicates.</summary>
/// <returns>The list; the caller frees it.</returns>
function CreateNameList: TStringList;
begin
  Result            := TStringList.Create;
  Result.CaseSensitive := False;
  Result.Duplicates := dupIgnore;
  Result.Sorted     := True;
end;

{ TScannedUnit }

constructor TScannedUnit.Create( const AUnitName: string );
begin
  inherited Create;
  FName             := AUnitName;
  FExports          := TList<TUnitExport>.Create;
  FInterfaceUses    := CreateNameList;
end;

destructor TScannedUnit.Destroy;
begin
  FInterfaceUses.Free;
  FExports.Free;
  inherited Destroy;
end;

{ TUnitExportsDatabase }

constructor TUnitExportsDatabase.Create;
begin
  inherited Create;
  FUnits            := TObjectDictionary<string, TScannedUnit>.Create( [ doOwnsValues ] );
  FIdentifierToUnits := TDictionary<string, TStringList>.Create;
  FUnreadUnits      := TDictionary<string, string>.Create;
  FSkippedFiles     := TStringList.Create;
end;

destructor TUnitExportsDatabase.Destroy;
begin
  Clear;
  FUnits.Free;
  FIdentifierToUnits.Free;
  FUnreadUnits.Free;
  FSkippedFiles.Free;
  inherited Destroy;
end;

procedure TUnitExportsDatabase.Clear;
var
  Pair              : TPair<string, TStringList>;
begin
  FUnits.Clear;
  for Pair in FIdentifierToUnits do
    Pair.Value.Free;
  FIdentifierToUnits.Clear;
  FUnreadUnits.Clear;
  FSkippedFiles.Clear;
  FBuiltFor         := '';
end;

function TUnitExportsDatabase.ReadUnit( const UnitPath: string; out Source: UTF8String ): Boolean;
begin
  Result            := False;
  try
    if Assigned( FOnReadSource ) then
    begin
      Result        := FOnReadSource( UnitPath, Source );
      if not Result then
        FSkippedFiles.Add( UnitPath + ': its source could not be read' );
    end
    else
    begin
      Source        := LoadTextFileToUtf8String( UnitPath, 0 );
      Result        := True;
    end;
  except
    // A file that cannot be read.  Anything else is a fault of ours and ends the scan.
    on E: EStreamError do
      FSkippedFiles.Add( Format( '%s: %s', [ UnitPath, E.Message ] ) );
    on E: EInOutError do
      FSkippedFiles.Add( Format( '%s: %s', [ UnitPath, E.Message ] ) );
    on E: EOSError do
      FSkippedFiles.Add( Format( '%s: %s', [ UnitPath, E.Message ] ) );
    on E: EEncodingError do
      FSkippedFiles.Add( Format( '%s: %s', [ UnitPath, E.Message ] ) );
  end;
end;

procedure TUnitExportsDatabase.ScanUnit( const UnitPath: string );
var
  Source            : UTF8String;
  sUnitName         : string;
begin
  // The first unit of a name found on the search path is the one the compiler uses; a later
  // one of the same name is not read at all, not even when the first could not be.
  sUnitName         := ChangeFileExt( ExtractFileName( UnitPath ), '' );
  var sUnread: string;
  if FUnits.ContainsKey( LowerCase( sUnitName ) ) or
    ( FUnreadUnits.TryGetValue( LowerCase( sUnitName ), sUnread ) and not SameText( sUnread, UnitPath ) ) then
  begin
    OutputDebugString( PChar( Format( 'UsesClauseManager: skipped %s - a unit of that name was found earlier on the path',
          [ UnitPath ] ) ) );
    Exit;
  end;

  // Said before the reading, which may raise
  FUnreadUnits.AddOrSetValue( LowerCase( sUnitName ), UnitPath );
  if not FileExists( UnitPath ) or not ReadUnit( UnitPath, Source ) then
    Exit;
  FUnreadUnits.Remove( LowerCase( sUnitName ) );
  ScanFile( sUnitName, UnitPath, Source );
end;

procedure TUnitExportsDatabase.ScanFile( const UnitName, UnitPath: string; const Source: UTF8String );
begin
  ScanSource( UnitName, UnitPath, Source );
  var oUnit         := FUnits[ LowerCase( UnitName ) ];
  oUnit.FFileName   := UnitPath;
  oUnit.FSource     := ''; // it can be read again
end;

function TUnitExportsDatabase.RunsStartUpCode( AUnit: TScannedUnit ): Boolean;
begin
  if not AUnit.FStartUpCodeRead then
  begin
    var Source      := AUnit.FSource;
    if ( AUnit.FFileName <> '' ) and not ReadUnit( AUnit.FFileName, Source ) then
      Exit( True );
    var Lexer       := TDelphiLexer.Create( AUnit.FFileName, Source );
    try
      AUnit.FRunsStartUpCode := HasStartupCode( Lexer ) or HasInitializationBlock( Lexer );
    finally
      Lexer.Free;
    end;
    AUnit.FStartUpCodeRead := True;
    AUnit.FSource   := '';
  end;
  Result            := AUnit.FRunsStartUpCode;
end;

procedure TUnitExportsDatabase.RefreshUnit( const UnitName: string );
var
  Source            : UTF8String;
begin
  var oUnit         := FindUnit( UnitName );
  if ( oUnit = nil ) or ( oUnit.FFileName = '' ) then
    Exit;
  var sFileName     := oUnit.FFileName;
  if not ReadUnit( sFileName, Source ) then
  begin
    FUnreadUnits.AddOrSetValue( LowerCase( oUnit.Name ), sFileName );
    RemoveUnit( oUnit );
  end
  else if THashBobJenkins.GetHashValue( PAnsiChar( Source )^, Length( Source ), 0 ) <> oUnit.FSourceHash then
  begin
    RemoveUnit( oUnit );
    ScanFile( ChangeFileExt( ExtractFileName( sFileName ), '' ), sFileName, Source );
  end;
end;

function TUnitExportsDatabase.IsUnread( const UnitName: string ): Boolean;
begin
  Result            := FUnreadUnits.ContainsKey( LowerCase( UnitName ) );
end;

procedure TUnitExportsDatabase.RemoveUnit( AUnit: TScannedUnit );
var
  UnitList          : TStringList;
begin
  for var Item in AUnit.ExportList do
    if FIdentifierToUnits.TryGetValue( LowerCase( Item.Identifier ), UnitList ) then
    begin
      var iIndex    := UnitList.IndexOf( AUnit.Name );
      if iIndex >= 0 then
        UnitList.Delete( iIndex );
      if UnitList.Count = 0 then
      begin
        FIdentifierToUnits.Remove( LowerCase( Item.Identifier ) );
        UnitList.Free;
      end;
    end;
  FUnits.Remove( LowerCase( AUnit.Name ) );
end;

procedure TUnitExportsDatabase.ScanSource( const UnitName, UnitPath: string;
  const Source: UTF8String );
const
  MAX_SCANS         = 512;
  NO_BODY           = -1; // between the declarations
  BEFORE_INTERFACE  = -2;
type
  TScanSection = ( ssNone, ssType, ssConst, ssVar );
  TScanSections = set of TScanSection;
  { Tokens inside a body, a pair of brackets, a class heading or a uses clause. }
  TEnclosure = record
    First, Last: Integer;
    Opener: Integer; // identifies it
  end;
var
  Lexer             : TDelphiLexer;
  Token             : TToken;
  FileTokens        : TList<TToken>; // up to the implementation, without comments
  Conditional       : TConditionalTokens;
  Sig               : TList<TToken>; // the tokens being scanned
  OpenBlocks        : TList<TOpenBlock>; // the conditional blocks of which Sig holds several branches
  Enclosures        : TList<TEnclosure>; // an inner one before the one round it
  Enclosing         : TArray<Integer>; // for each place in Sig, the innermost enclosure's opener
  SectionAt         : TDictionary<Integer, TScanSection>; // the section at each token read between the declarations
  Unbalanced        : Boolean; // a body or bracket ran to the end of the section, or an end had no beginning
  InInterface       : Boolean;
  Section           : TScanSection;
  P                 : Integer;
  Scanned           : TScannedUnit; // what the current scan finds
  Whole             : TScannedUnit; // what all scans find
  Known             : TDictionary<string, Boolean>; // the names in Whole
  UnitList          : TStringList;
  LowerIdent        : string;
  UsedName          : string;

  function Kind( AIndex: Integer ): TTokenKind;
  begin
    if ( AIndex >= 0 ) and ( AIndex < Sig.Count ) then
      Result        := Sig[ AIndex ].Kind
    else
      Result        := tkNone;
  end;

  procedure AddExport( const AIdentifier: string; AKind: TExportKind );
  var
    Item            : TUnitExport;
  begin
    Item.Identifier := BareName( AIdentifier );
    Item.Kind       := AKind;
    Scanned.ExportList.Add( Item );
  end;

  // True where a scan of the interface must stop: the source may hold another branch's interface after it.
  function AtEnd( AIndex: Integer ): Boolean;
  begin
    Result          := ( AIndex >= Sig.Count ) or ( Kind( AIndex ) = tkI_implementation );
  end;

  // Records that the tokens AFirst to ALast, and the place before each, are inside something that AOpener starts.
  procedure Enclose( AFirst, ALast, AOpener: Integer );
  var
    Item            : TEnclosure;
  begin
    Item.First      := AFirst;
    Item.Last       := ALast;
    Item.Opener     := AOpener;
    Enclosures.Add( Item );
  end;

  // AIndex is on AOpen; returns the index after the matching AClose.
  function SkipPair( AIndex: Integer; AOpen, AClose: TTokenKind ): Integer;
  var
    Depth           : Integer;
  begin
    Depth           := 0;
    Result          := AIndex;
    while not AtEnd( Result ) do
    begin
      if Kind( Result ) = AOpen then
        Inc( Depth )
      else if Kind( Result ) = AClose then
      begin
        Dec( Depth );
        if Depth = 0 then
        begin
          Enclose( AIndex + 1, Result, AIndex );
          Exit( Result + 1 );
        end;
      end;
      Inc( Result );
    end;
    Enclose( AIndex + 1, Result, AIndex );
    Unbalanced      := True;
  end;

  // AIndex is just after a routine keyword; returns the index of the ";" ending the header.
  function SkipHeader( AIndex: Integer ): Integer;
  begin
    Result          := AIndex;
    while not AtEnd( Result ) and ( Kind( Result ) <> tkSemicolon ) do
      if Kind( Result ) = tkLParan then
        Result      := SkipPair( Result, tkLParan, tkRParan )
      else
        Inc( Result );
  end;

  // AIndex is on "(" of an enumerated type; exports each value and returns the index after ")".
  // A unit's enumeration values are as much its exports as its types: an interface that uses
  // only [fsBold] needs Vcl.Graphics.
  function ExportEnumValues( AIndex: Integer ): Integer;
  var
    Depth           : Integer;
  begin
    Depth           := 0;
    Result          := AIndex;
    while not AtEnd( Result ) do
    begin
      case Kind( Result ) of
        tkLParan:
          Inc( Depth );
        tkRParan:
          begin
            Dec( Depth );
            if Depth = 0 then
            begin
              Enclose( AIndex + 1, Result, AIndex );
              Exit( Result + 1 );
            end;
          end;
      else
        // A value name follows "(" or "," at the enumeration's own level ( not "= Expression" ).
        if IsNameKind( Kind( Result ) ) and ( Depth = 1 ) and ( Kind( Result - 1 ) in [ tkLParan, tkComma ] ) then
          AddExport( Sig[ Result ].Value, ekConst );
      end;
      Inc( Result );
    end;
    Enclose( AIndex + 1, Result, AIndex );
    Unbalanced      := True;
  end;

  // True when "(" at AIndex opens the values of an enumerated type: after "set of", "array of", a field's or variable's ":"
  // or the "=" of a type declaration.  Not a variant part ( "0: ( A: Integer )" ) or a typed constant's value.
  function IsEnumeration( AIndex: Integer ): Boolean;
  begin
    case Kind( AIndex - 1 ) of
      tkI_of, tkColon:
        ;
      tkEqual:
        if not IsNameKind( Kind( AIndex - 2 ) ) or ( Kind( AIndex - 3 ) in [ tkColon, tkDot, tkI_of ] ) then
          Exit( False ); // "cMask: TMask = ( A, B )"
      tkLBracket, tkComma:
        ; // an array's index type, which the caller knows
    else
      Exit( False );
    end;
    if not IsNameKind( Kind( AIndex + 1 ) ) then
      Exit( False );
    var iDepth      := 0;
    repeat
      case Kind( AIndex ) of
        tkLParan:
          Inc( iDepth );
        tkRParan:
          Dec( iDepth );
        tkColon, tkSemicolon, tkNone:
          Exit( False );
      end;
      Inc( AIndex );
    until iDepth = 0;
    Result          := True;
  end;

  // AIndex is on "[" or "("; exports the values of an enumeration there or in an array's index; returns the index after it.
  function SkipBrackets( AIndex: Integer ): Integer;
  begin
    if Kind( AIndex ) = tkLBracket then
    begin
      Result        := SkipPair( AIndex, tkLBracket, tkRBracket );
      if Kind( AIndex - 1 ) = tkI_array then
        for var I := AIndex + 1 to Result - 1 do
          if ( Kind( I ) = tkLParan ) and ( Kind( I - 1 ) in [ tkLBracket, tkComma ] ) and IsEnumeration( I ) then
            ExportEnumValues( I );
    end
    else if IsEnumeration( AIndex ) then
      Result        := ExportEnumValues( AIndex )
    else
      Result        := SkipPair( AIndex, tkLParan, tkRParan );
  end;

  // True when "record" at AIndex opens a body ( not the generic constraint "<T: record>" ).
  function IsRecordBody( AIndex: Integer ): Boolean;
  begin
    Result          := ( Kind( AIndex ) = tkI_record ) and ( Kind( AIndex + 1 ) not in [ tkGreaterThan, tkComma, tkSemicolon ] );
  end;

  // True when the structured-type keyword at AIndex follows "=" or "= packed".
  function FollowsEqual( AIndex: Integer ): Boolean;
  begin
    Result          := ( Kind( AIndex - 1 ) = tkEqual ) or ( ( Kind( AIndex - 1 ) = tkI_packed ) and ( Kind( AIndex - 2 ) = tkEqual ) );
  end;

  // AIndex is on class / object / interface / dispinterface / record after "=".  Returns the
  // index after the body's "end", or of the token ending a body-less declaration.
  function SkipTypeBody( AIndex: Integer ): Integer;
  var
    Depth, Body     : Integer;
  begin
    Result          := AIndex + 1;
    if Kind( AIndex ) <> tkI_record then
    begin
      if ( Kind( AIndex ) = tkI_class ) and ( Kind( Result ) = tkI_of ) then
        Exit; // "class of TFoo"
      if ( Kind( AIndex ) = tkI_class ) and ( Kind( Result ) = tkI_helper ) then
        Scanned.FDeclaresHelper := True;
      // Modifiers: sealed, abstract, "helper for TType".
      while ( ( Kind( Result ) >= tkIdent ) and ( Kind( Result ) < tkIdentStrictReserved ) ) or ( Kind( Result ) in [ tkI_for, tkQualifier ] ) do
      begin
        if Kind( Result + 1 ) = tkColon then
          Break; // A field directly after "class": the body has started.
        Inc( Result );
      end;
      if Kind( Result ) = tkLParan then
      begin
        Result      := SkipPair( Result, tkLParan, tkRParan );
        Enclose( AIndex + 1, Result - 1, AIndex ); // the heading, which is not the body
      end;
      if Kind( Result ) = tkSemicolon then
        Exit; // Forward declaration or "TFoo = class( TBar );"
    end
    else if ( Kind( Result ) = tkI_helper ) and ( Kind( Result + 1 ) in [ tkI_for, tkLParan ] ) then
      Scanned.FDeclaresHelper := True;

    Depth           := 1;
    Body            := Result;
    while not AtEnd( Result ) do
    begin
      case Kind( Result ) of
        tkLParan:
          if ( Kind( Result - 1 ) <> tkColon ) or IsEnumeration( Result ) then
          begin
            Result  := SkipBrackets( Result );
            Continue;
          end; // else a variant part, whose fields may hold an enumeration
        tkLBracket:
          begin
            Result  := SkipBrackets( Result );
            Continue;
          end;
        tkI_end:
          begin
            Dec( Depth );
            if Depth = 0 then
            begin
              Enclose( Body, Result, Body );
              Exit( Result + 1 );
            end;
          end;
        tkI_record:
          if IsRecordBody( Result ) and not FollowsEqual( Result ) then
            Inc( Depth ); // An anonymous record field type.
      end;
      if ( Kind( Result ) in [ tkI_class, tkI_object, tkI_interface, tkI_dispinterface, tkI_record ] ) and FollowsEqual( Result ) then
      begin
        // A nested type declaration with a body of its own.
        Result      := SkipTypeBody( Result );
        Continue;
      end;
      Inc( Result );
    end;
    Enclose( Body, Result, Body );
    Unbalanced      := True;
  end;

  // True when "type" at AIndex starts a section, and does not belong to a declaration ( "TFoo = type Integer" ).
  function IsTypeSection( AIndex: Integer ): Boolean;
  begin
    Result          := ( Kind( AIndex ) = tkI_type ) and ( Kind( AIndex - 1 ) <> tkEqual );
  end;

  // True when the name at AIndex starts a declaration of the current section.
  function IsDeclarationStart( AIndex: Integer ): Boolean;
  begin
    // A directive word ( Index, Name ) is a name only where a declaration goes on after it: "TProc = procedure; stdcall;"
    // declares no "stdcall".
    if ( Kind( AIndex ) <> tkIdent ) and ( Kind( AIndex + 1 ) not in [ tkEqual, tkColon, tkComma, tkLessThan ] ) then
      Exit( False );
    case Kind( AIndex - 1 ) of
      tkNone, tkSemicolon, tkRBracket, tkI_const, tkI_resourcestring, tkI_var, tkI_threadvar:
        Result      := True;
      tkI_type:
        Result      := IsTypeSection( AIndex - 1 );
      tkComma:
        Result      := Section = ssVar; // "A, B: Integer;"
    else
      Result        := False;
    end;
  end;

  // AIndex is on a declared type name; returns the index to resume scanning at.
  function SkipTypeDeclaration( AIndex: Integer ): Integer;
  begin
    Result          := AIndex + 1;
    if Kind( Result ) = tkLessThan then
      Result        := SkipPair( Result, tkLessThan, tkGreaterThan );
    if Kind( Result ) <> tkEqual then
      Exit;
    Inc( Result );
    if Kind( Result ) = tkI_packed then
      Inc( Result );
    if Kind( Result ) = tkLParan then
      Result        := ExportEnumValues( Result )
    else if Kind( Result ) in [ tkI_class, tkI_object, tkI_interface, tkI_dispinterface, tkI_record ] then
      Result        := SkipTypeBody( Result );
  end;

  // True when the token at AIndex, between the declarations, starts a section; a routine ends the one before it.
  function StartsSection( AIndex: Integer; out ASection: TScanSection ): Boolean;
  begin
    ASection        := ssNone;
    Result          := True;
    case Kind( AIndex ) of
      tkI_type:
        begin
          Result    := IsTypeSection( AIndex );
          if Result then
            ASection := ssType;
        end;
      tkI_const, tkI_resourcestring:
        ASection    := ssConst;
      tkI_var, tkI_threadvar:
        ASection    := ssVar;
      tkI_uses:
        ;
      tkI_procedure, tkI_function:
        // Not a procedural type ( "= procedure", "reference to function", ": procedure" ).
        Result      := Kind( AIndex - 1 ) not in [ tkEqual, tkColon, tkI_to, tkI_of ];
    else
      Result        := False;
    end;
  end;

  procedure ScanDeclarations;
  var
    NewSection      : TScanSection;
  begin
    { Only DECLARED names are exports: the name that starts each declaration of a type, const or
      var section, and each routine's name.  Everything inside parentheses, brackets and type
      bodies is skipped, so a parameter type, a return type, a field type or a member name is
      never recorded.  "FCount: Integer" inside a class used to export Integer, which made the
      placement analysis believe any unit with an Integer field provided Integer. }
    Section         := ssNone;
    P               := 0;
    while ( P < Sig.Count ) and ( Kind( P ) <> tkI_interface ) do
      Inc( P );
    Enclose( 0, P, BEFORE_INTERFACE );
    if P < Sig.Count then
      Inc( P );
    while not AtEnd( P ) do
    begin
      SectionAt.Add( P, Section );
      var bStarts   := StartsSection( P, NewSection );
      if bStarts then
        Section     := NewSection;
      case Kind( P ) of
        tkLParan:
          begin
            P       := SkipBrackets( P );
            Continue;
          end;
        tkLBracket:
          begin
            P       := SkipBrackets( P );
            Continue;
          end;
        tkRParan, tkRBracket, tkI_end:
          Unbalanced := True;
        tkI_uses:
          begin
            var iUses := P;
            while not AtEnd( P ) and ( Kind( P ) <> tkSemicolon ) do
            begin
              if Kind( P ) in [ tkI_uses, tkComma ] then
              begin
                UsedName := '';
                while IsNameKind( Kind( P + 1 ) ) or ( Kind( P + 1 ) = tkDot ) do
                begin
                  Inc( P );
                  UsedName := UsedName + BareName( Sig[ P ].Value );
                end;
                if ( UsedName <> '' ) and ( Scanned.InterfaceUses.IndexOf( UsedName ) < 0 ) then
                  Scanned.InterfaceUses.Add( UsedName );
              end;
              Inc( P );
            end;
            Enclose( iUses + 1, P, iUses );
            Continue;
          end;
        tkI_class, tkI_object, tkI_interface, tkI_dispinterface:
          if FollowsEqual( P ) then
          begin
            // The name before it stands in another branch, or was no declaration to this scan.
            P       := SkipTypeBody( P );
            Continue;
          end;
        tkI_record:
          if IsRecordBody( P ) then
          begin
            // An anonymous record type of a var or typed constant.
            P       := SkipTypeBody( P );
            Continue;
          end;
        tkI_procedure, tkI_function:
          begin
            if bStarts and IsNameKind( Kind( P + 1 ) ) then
              if Kind( P ) = tkI_procedure then
                AddExport( Sig[ P + 1 ].Value, ekProcedure )
              else
                AddExport( Sig[ P + 1 ].Value, ekFunction );
            P       := SkipHeader( P + 1 );
            Continue;
          end;
      else
        if ( Section <> ssNone ) and IsNameKind( Kind( P ) ) and IsDeclarationStart( P ) then
          case Section of
            ssType:
              begin
                AddExport( Sig[ P ].Value, ekType );
                P := SkipTypeDeclaration( P );
                Continue;
              end;
            ssConst:
              AddExport( Sig[ P ].Value, ekConst );
            ssVar:
              AddExport( Sig[ P ].Value, ekVar );
          else
            raise EProgrammerNotFound.CreateFmt( 'TUnitExportsDatabase.ScanSource: unexpected section %d', [ Ord( Section ) ] );
          end;
      end;
      Inc( P );
    end;
    if P < Sig.Count then
      Enclose( P + 1, Sig.Count, P ); // not the interface any more
  end;

  // Where the places in Sig are: the inner enclosures were recorded first.
  procedure FindEnclosing;
  begin
    SetLength( Enclosing, Sig.Count + 1 );
    for var I := 0 to High( Enclosing ) do
      Enclosing[ I ] := NO_BODY;
    for var I := Enclosures.Count - 1 downto 0 do
      for var iPlace := Enclosures[ I ].First to Enclosures[ I ].Last do
        Enclosing[ iPlace ] := Enclosures[ I ].Opener;
  end;

  // True when a list entry or declaration may start at AIndex: not in the middle of another one.
  function StartsItem( AIndex: Integer ): Boolean;
  begin
    var iOpener     := Enclosing[ AIndex ];
    if iOpener = NO_BODY then
      Result        := Kind( AIndex - 1 ) in [ tkSemicolon, tkRBracket, tkI_type, tkI_const, tkI_resourcestring, tkI_var,
          tkI_threadvar, tkI_interface, tkComma ]
    else if ( Kind( iOpener ) = tkI_uses ) or ( Kind( iOpener ) = tkLParan ) and IsEnumeration( iOpener ) then
      Result        := Kind( AIndex - 1 ) in [ tkComma, tkLParan, tkI_uses ]
    else
      Result        := False; // no names of the unit there
  end;

  // True when the name of a routine of the unit stands at AIndex.
  function StartsRoutineName( AIndex: Integer ): Boolean;
  var
    Ignored         : TScanSection;
  begin
    Result          := ( Enclosing[ AIndex ] = NO_BODY ) and ( Kind( AIndex - 1 ) in [ tkI_procedure, tkI_function ] ) and
      StartsSection( AIndex - 1, Ignored );
  end;

  // True when a branch of the open block hides something from a scan that reads all branches one after another: the next
  // branch, or what follows, does not start in the same enclosure, or starts in the middle of a declaration.
  function BranchesDiffer( const ABlock: TOpenBlock ): Boolean;
  const
    BEFORE_TYPE     = [ tkEqual, tkColon, tkI_of ];
  begin
    var iStart      := ABlock.Bounds[ 0 ];
    for var I := 1 to High( ABlock.Bounds ) do
    begin
      var iBound    := ABlock.Bounds[ I ];
      if ( Enclosing[ iBound ] <> Enclosing[ iStart ] ) or StartsItem( iStart ) and not StartsItem( iBound ) or
        ( StartsRoutineName( iStart ) <> StartsRoutineName( iBound ) ) then
        Exit( True );
      if I = High( ABlock.Bounds ) then
        Break;
      // "TKind {$IFDEF X} = ( eOne ) {$ELSE} = ( eTwo ) {$ENDIF}", and the same after the "=": a type in each branch
      if ( Kind( iBound ) = tkEqual ) or ( Kind( iStart - 1 ) in BEFORE_TYPE ) and not ( Kind( iBound - 1 ) in BEFORE_TYPE ) and
        ( Kind( iBound ) in [ tkLParan, tkI_array, tkI_set, tkI_class, tkI_record, tkI_object, tkI_interface, tkI_dispinterface, tkI_packed ] ) then
        Exit( True );
    end;
    Result          := False;
  end;

  // Index of the open block after whose branches a declaration may stand in another section than this scan had there; -1
  // without one.  "TA = Integer; {$IFDEF X} procedure P; {$ELSE} TB = Integer; {$ENDIF}": TB is still a type.
  function FindSectionSplit: Integer;
  type
    TOpenSections = record
      Block: Integer;
      Branch: Integer;
      AtStart, AtEnd: TScanSections;
    end;
  var
    Walked          : TStack<TOpenSections>;
    Item            : TOpenSections;
    NewSection, ScanSection: TScanSection;
  begin
    Result          := -1;
    var iSplit      := -1;
    var iNext       := 0;
    var Current: TScanSections := [ ssNone ];
    Walked          := TStack<TOpenSections>.Create;
    try
      for var I := 0 to Sig.Count - 1 do
      begin
        // The branches that end here, the inner blocks first, and the blocks that start here
        var bMore   := True;
        while bMore do
        begin
          bMore     := ( Walked.Count > 0 ) and ( OpenBlocks[ Walked.Peek.Block ].Bounds[ Walked.Peek.Branch + 1 ] = I );
          if bMore then
          begin
            Item    := Walked.Pop;
            Item.AtEnd := Item.AtEnd + Current;
            Inc( Item.Branch );
            if Current <> Item.AtStart then
              iSplit := Item.Block;
            if Item.Branch < High( OpenBlocks[ Item.Block ].Bounds ) then
            begin
              Current := Item.AtStart;
              Walked.Push( Item );
            end
            else
            begin
              Current := Item.AtEnd + Item.AtStart;
            end;
          end
          else if ( iNext < OpenBlocks.Count ) and ( OpenBlocks[ iNext ].Bounds[ 0 ] = I ) then
          begin
            Item.Block := iNext;
            Item.Branch := 0;
            Item.AtStart := Current;
            Item.AtEnd := [];
            Walked.Push( Item );
            Inc( iNext );
            bMore   := True;
          end;
        end;

        if not SectionAt.TryGetValue( I, ScanSection ) then
          Continue;
        if StartsSection( I, NewSection ) then
          Current   := [ NewSection ]
        else if ( Current <> [ ScanSection ] ) and IsNameKind( Kind( I ) ) and IsDeclarationStart( I ) then
          Exit( iSplit );
      end;
    finally
      Walked.Free;
    end;
  end;

  // Scans the interface with the branches of all blocks one after another, as far as AChoices leaves them open.  That finds
  // every name as long as each branch leaves the scan where it found it.  Returns the condition of a block that does not; ''
  // when the scan counts, and its names are known then.
  function Scan( AChoices: TConditionChoices ): string;
  begin
    Conditional.Select( AChoices, Sig, OpenBlocks );
    Enclosures.Clear;
    SectionAt.Clear;
    Unbalanced      := False;
    Scanned         := TScannedUnit.Create( UnitName );
    try
      ScanDeclarations;
      FindEnclosing;
      Result        := '';
      for var Block in OpenBlocks do
        if ( Result = '' ) and BranchesDiffer( Block ) then
          Result    := Block.Key;
      if Result = '' then
      begin
        var iSplit  := FindSectionSplit;
        if iSplit >= 0 then
          Result    := OpenBlocks[ iSplit ].Key
        else if Unbalanced and ( OpenBlocks.Count > 0 ) then
          Result    := OpenBlocks[ 0 ].Key;
      end;
      if Result = '' then
      begin
        Whole.FIncomplete := Whole.FIncomplete or Unbalanced;
        Whole.FDeclaresHelper := Whole.FDeclaresHelper or Scanned.DeclaresHelper;
        Whole.InterfaceUses.AddStrings( Scanned.InterfaceUses );
        var bFirst  := Known.Count = 0;
        for var Item in Scanned.ExportList do
          if bFirst or not Known.ContainsKey( Item.Identifier ) then
          begin
            Whole.ExportList.Add( Item );
            Known.AddOrSetValue( Item.Identifier, True );
          end;
      end;
    finally
      Scanned.Free;
    end;
  end;

begin
  // The first unit of a name is the one the compiler finds; a second one is reported and skipped,
  // never added twice ( which raised EListError into the IDE ).
  if FUnits.ContainsKey( LowerCase( UnitName ) ) then
  begin
    OutputDebugString( PChar( Format( 'UsesClauseManager: skipped %s - a unit named %s was already scanned',
          [ UnitPath, UnitName ] ) ) );
    Exit;
  end;

  Whole             := TScannedUnit.Create( UnitName );
  FUnits.Add( LowerCase( UnitName ), Whole );
  Whole.FSource     := Source;
  Whole.FSourceHash := THashBobJenkins.GetHashValue( PAnsiChar( Source )^, Length( Source ), 0 );
  Conditional       := nil;
  FileTokens        := TList<TToken>.Create;
  Sig               := TList<TToken>.Create;
  OpenBlocks        := TList<TOpenBlock>.Create;
  Enclosures        := TList<TEnclosure>.Create;
  SectionAt         := TDictionary<Integer, TScanSection>.Create;
  Known             := TDictionary<string, Boolean>.Create( TIStringComparer.Ordinal );
  try
    Lexer           := TDelphiLexer.Create( UnitPath, Source );
    try
      // Up to the implementation that no condition holds.  The lexer owns the tokens, so they are used before it is freed.
      InInterface   := False;
      var iDepth    := 0;
      var bIsElse: Boolean;
      var iUsesDepth := -1; // the conditional depth of the uses clause the token is in; -1 outside one
      while Lexer.NextToken( Token ) and not ( ( Token.Kind = tkI_implementation ) and ( iDepth <= 0 ) ) do
      begin
        if Token.Kind = tkComment then
          Continue;
        FileTokens.Add( Token );
        if Token.Kind = tkDirective then
        begin
          Inc( iDepth, DirectiveNesting( Token.Value, bIsElse ) );
          if InInterface and IsIncludeDirective( Token.Value ) then
          begin
            Whole.FIncludesFile := True;
            Whole.FHasUnseenUses := Whole.FHasUnseenUses or ( iUsesDepth >= 0 );
          end;
        end
        else if Token.Kind = tkI_uses then
          iUsesDepth := iDepth
        else if ( Token.Kind = tkSemicolon ) and ( iDepth <= iUsesDepth ) then // one in a branch ends the clause there only
          iUsesDepth := -1;
        InInterface := InInterface or ( Token.Kind = tkI_interface );
        Whole.FDeclaresInline := Whole.FDeclaresInline or InInterface and ( Token.Kind = tkI_inline );
      end;

      Conditional   := TConditionalTokens.Create( FileTokens.ToArray, False );
      var oWalk     := TConditionWalk.Create( MAX_SCANS );
      try
        var sOpen: string;
        repeat
          sOpen     := Scan( oWalk.Choices );
        until not oWalk.Next( sOpen );
        Whole.FIncomplete := Whole.FIncomplete or oWalk.TooMany;
        Whole.FHasUnseenUses := Whole.FHasUnseenUses or oWalk.TooMany;
      finally
        oWalk.Free;
      end;
    finally
      Lexer.Free;
    end;

    // The reverse lookup lists a unit once for a name, however often it declares it ( a forward class, an overload ).
    for var Item in Whole.ExportList do
    begin
      LowerIdent    := LowerCase( Item.Identifier );
      if not FIdentifierToUnits.TryGetValue( LowerIdent, UnitList ) then
      begin
        UnitList    := TStringList.Create;
        UnitList.CaseSensitive := False;
        FIdentifierToUnits.Add( LowerIdent, UnitList );
      end;
      if UnitList.IndexOf( UnitName ) < 0 then
        UnitList.Add( UnitName );
    end;
  finally
    Known.Free;
    SectionAt.Free;
    Enclosures.Free;
    OpenBlocks.Free;
    Sig.Free;
    FileTokens.Free;
    Conditional.Free;
  end;
end;

procedure TUnitExportsDatabase.BuildFromDirectories( ADirectories: TStrings;
  AOnProgress: TNotifyEvent; const ABaseDirectory: string; const AFirstFiles: TArray<string> );
var
  I                 : Integer;
  SR                : TSearchRec;
  Path              : string;
  Seen              : TStringList;
begin
  Clear;

  for var sFile in AFirstFiles do
  begin
    FProgressFileName := ExtractFileName( sFile );
    if Assigned( AOnProgress ) then
      AOnProgress( Self );
    ScanUnit( sFile );
  end;

  if ADirectories = nil then
    Exit;

  Seen              := TStringList.Create;
  try
    Seen.CaseSensitive := False;
    Seen.Sorted     := True;

    // Scan all .pas files in the supplied directories, in order: the first unit of a name wins.
    for I := 0 to ADirectories.Count - 1 do
    begin
      Path          := ResolveDirectory( ADirectories[ I ], ABaseDirectory );
      if ( Path = '' ) or not DirectoryExists( Path ) then
        Continue;
      // A directory listed twice ( Base and configuration search paths concatenated ) is scanned once.
      if Seen.IndexOf( Path ) >= 0 then
        Continue;
      Seen.Add( Path );

      if FindFirst( IncludeTrailingPathDelimiter( Path ) + '*.pas', faAnyFile and not faDirectory, SR ) = 0 then
        try
          repeat
            // Windows matches the short name too, which finds "Foo.pas_old"
            if not SameText( ExtractFileExt( SR.Name ), '.pas' ) then
              Continue;
            FProgressFileName := SR.Name;
            if Assigned( AOnProgress ) then
              AOnProgress( Self );

            ScanUnit( IncludeTrailingPathDelimiter( Path ) + SR.Name );
          until FindNext( SR ) <> 0;
        finally
          // Qualified: Winapi.Windows also exports FindClose, taking a THandle, and it is in
          // this unit's implementation uses clause - so an unqualified call resolves to the
          // wrong overload. The original unit was shielded by its uses-clause order.
          System.SysUtils.FindClose( SR );
        end;
    end;
  finally
    Seen.Free;
  end;
end;

class function TUnitExportsDatabase.ResolveDirectory( const ADirectory, ABaseDirectory: string ): string;
begin
  Result            := Trim( ADirectory );
  if Result = '' then
    Exit;
  // A relative search-path entry is relative to the project, not to the IDE's current directory.
  if ( ABaseDirectory <> '' ) and ( ExtractFileDrive( Result ) = '' ) then
  begin
    if not Result.StartsWith( PathDelim ) then
      Result        := IncludeTrailingPathDelimiter( ABaseDirectory ) + Result
    else
      // A root-relative entry ( \Lib ) is on the project's drive, not the IDE's current one
      Result        := ExtractFileDrive( ABaseDirectory ) + Result;
  end;
  Result            := ExcludeTrailingPathDelimiter( ExpandFileName( Result ) );
end;

function TUnitExportsDatabase.FindUnit( const UnitName: string ): TScannedUnit;
begin
  if not FUnits.TryGetValue( LowerCase( UnitName ), Result ) then
    Result          := nil;
end;

function TUnitExportsDatabase.GetExports( const UnitName: string ): TList<TUnitExport>;
begin
  var oUnit         := FindUnit( UnitName );
  if oUnit = nil then
    Result          := nil
  else
    Result          := oUnit.ExportList;
end;

function TUnitExportsDatabase.FindUnitsForIdentifier( const Identifier: string ): TStringList;
begin
  if not FIdentifierToUnits.TryGetValue( LowerCase( Identifier ), Result ) then
    Result          := nil;
end;

function TUnitExportsDatabase.GetUnitCount: Integer;
begin
  Result            := FUnits.Count;
end;

{ TIdentifierUsageAnalyzer }

constructor TIdentifierUsageAnalyzer.Create;
begin
  inherited Create;
  FInterfaceUsedUnits := TList<TUsedUnitInfo>.Create;
  FImplementationUsedUnits := TList<TUsedUnitInfo>.Create;
  FInterfaceIdentifiers := CreateNameList;
  FImplementationIdentifiers := CreateNameList;
  FInterfaceUnqualified := CreateNameList;
  FImplementationUnqualified := CreateNameList;
  FInterfaceQualified := CreateNameList;
  FImplementationQualified := CreateNameList;
  FInterfaceReferences := CreateNameList;
  FInterfaceQualifiers := CreateNameList;
  FImplementationQualifiers := CreateNameList;
  FInterfaceAttributes := CreateNameList;
  FInterfaceConditionNames := CreateNameList;
  FImplementationAttributes := CreateNameList;
end;

destructor TIdentifierUsageAnalyzer.Destroy;
begin
  FInterfaceUsedUnits.Free;
  FImplementationUsedUnits.Free;
  FInterfaceIdentifiers.Free;
  FImplementationIdentifiers.Free;
  FInterfaceUnqualified.Free;
  FImplementationUnqualified.Free;
  FInterfaceQualified.Free;
  FImplementationQualified.Free;
  FInterfaceReferences.Free;
  FInterfaceQualifiers.Free;
  FImplementationQualifiers.Free;
  FInterfaceConditionNames.Free;
  FInterfaceAttributes.Free;
  FImplementationAttributes.Free;
  inherited Destroy;
end;

procedure TIdentifierUsageAnalyzer.Clear;
begin
  FInterfaceUsedUnits.Clear;
  FImplementationUsedUnits.Clear;
  FInterfaceIdentifiers.Clear;
  FImplementationIdentifiers.Clear;
  FInterfaceUnqualified.Clear;
  FImplementationUnqualified.Clear;
  FInterfaceQualified.Clear;
  FImplementationQualified.Clear;
  FInterfaceReferences.Clear;
  FInterfaceQualifiers.Clear;
  FImplementationQualifiers.Clear;
  FInterfaceAttributes.Clear;
  FInterfaceConditionNames.Clear;
  FImplementationAttributes.Clear;
  FAnalysedUnit     := '';
  FInterfaceIncludesFile := False;
  FImplementationIncludesFile := False;
  FHasUnseenUnits   := False;
  FDeclaresInline   := False;
end;

procedure TIdentifierUsageAnalyzer.Analyze( const Source: UTF8String );
begin
  var oLexer        := TDelphiLexer.Create( '', Source );
  try
    Analyze( oLexer );
  finally
    oLexer.Free;
  end;
end;

procedure TIdentifierUsageAnalyzer.Analyze( Lexer: TDelphiLexer );
var
  Token             : TToken;
  InInterface, InImplementation: Boolean;
  InUses            : Boolean;
  CurrentIdentList  : TStringList;
  CurrentUnqualified: TStringList;
  CurrentUnitList   : TList<TUsedUnitInfo>;
  UsedUnit          : TUsedUnitInfo;
  TokenList         : TList<TToken>;
  I                 : Integer;
  DeclaredNames     : TStringList;
  QualifiedIndex    : Integer;
  Brackets          : TStack<TTokenKind>; // The "[" and "(" open at the current token.
  Branches          : TStack<Integer>; // The conditional branches open there, each with a number of its own.
  AfterDot          : TList<Integer>; // The interface's names that stand after a dot.
  BranchCount, UsesBranch: Integer; // UsesBranch is the one the uses clause starts in.

  function LeafOf( const AName: string ): string;
  begin
    Result          := Copy( AName, LastDelimiter( '.', AName ) + 1, MaxInt );
  end;

  { True when a dotted qualifier is a unit-scope name and a unit ( System.SysUtils ): only then may its
    last part stand for an undotted uses entry ( SysUtils ).  Form.Controls is a member, not Controls. }
  function IsScopedUnitName( const AQualifier: string ): Boolean;
  const
    UNIT_SCOPES: array[ 0..11 ] of string = ( 'System', 'Vcl', 'Winapi', 'Data', 'Xml', 'Soap', 'Web', 'Datasnap',
      'FireDAC', 'REST', 'IBX', 'Bde' );
  begin
    var iDot        := Pos( '.', AQualifier );
    if iDot = 0 then
      Exit( False );
    var sScope      := Copy( AQualifier, 1, iDot - 1 );
    for var sKnown in UNIT_SCOPES do
      if SameText( sScope, sKnown ) then
        Exit( True );
    Result          := False;
  end;

  { True when a qualifier written in the code names a unit of either uses clause: in full, by the last
    part of a dotted entry ( SysUtils for System.SysUtils ), or as a scoped name whose last part is an
    undotted entry ( System.SysUtils for SysUtils ). }
  function IsUsedUnit( const AQualifier: string ): Boolean;

    function Names( const AUsed: TUsedUnitInfo ): Boolean;
    begin
      Result        := SameText( AQualifier, AUsed.UnitName ) or SameText( AQualifier, LeafOf( AUsed.UnitName ) ) or
        ( IsScopedUnitName( AQualifier ) and SameText( LeafOf( AQualifier ), AUsed.UnitName ) );
    end;

  var
    Used            : TUsedUnitInfo;
  begin
    for Used in FInterfaceUsedUnits do
      if Names( Used ) then
        Exit( True );
    for Used in FImplementationUsedUnits do
      if Names( Used ) then
        Exit( True );
    Result          := False;
  end;

  { Index of the next token after AFrom that is not a directive; TokenList.Count past the end. }
  function NextCodeIndex( AFrom: Integer ): Integer;
  begin
    Result          := AFrom + 1;
    while ( Result < TokenList.Count ) and ( TokenList[ Result ].Kind = tkDirective ) do
      Inc( Result );
  end;

  { Index of the previous token before AFrom that is not a directive; -1 past the start. }
  function PrevCodeIndex( AFrom: Integer ): Integer;
  begin
    Result          := AFrom - 1;
    while ( Result >= 0 ) and ( TokenList[ Result ].Kind = tkDirective ) do
      Dec( Result );
  end;

  { The nearest token that is not a directive, AStep = -1 backwards or +1 forwards; nil past an end. }
  function CodeAt( AFrom, AStep: Integer ): TToken;
  var
    J               : Integer;
  begin
    J               := AFrom;
    while ( J >= 0 ) and ( J < TokenList.Count ) do
    begin
      if TokenList[ J ].Kind <> tkDirective then
        Exit( TokenList[ J ] );
      Inc( J, AStep );
    end;
    Result          := nil;
  end;

  { Records a qualified reference starting at AIndex, a chain "A.B.C.Name": the longest prefix that
    names a used unit is the qualifier.  A chain that names none ( Self.X, TAlign.alClient ) is no
    unit reference at all. }
  procedure RecordQualifier( AIndex: Integer );
  var
    J               : Integer;
    sChain, sFound  : string;
    iFound          : Integer;
  begin
    sChain          := BareName( TokenList[ AIndex ].Value );
    sFound          := '';
    iFound          := -1;
    J               := AIndex;
    while True do
    begin
      var iDot      := NextCodeIndex( J );
      var iName     := NextCodeIndex( iDot );
      if ( iName >= TokenList.Count ) or ( TokenList[ iDot ].Kind <> tkDot ) or not IsNameKind( TokenList[ iName ].Kind ) then
        Break;
      if IsUsedUnit( sChain ) then
      begin
        sFound      := sChain;
        iFound      := iName;
      end;
      sChain        := sChain + '.' + BareName( TokenList[ iName ].Value );
      J             := iName;
    end;
    if iFound < 0 then
      Exit;
    QualifiedIndex  := iFound;
    if InInterface then
    begin
      FInterfaceQualifiers.Add( sFound );
      FInterfaceQualified.Add( sFound + '.' + BareName( TokenList[ iFound ].Value ) );
    end
    else
    begin
      FImplementationQualifiers.Add( sFound );
      FImplementationQualified.Add( sFound + '.' + BareName( TokenList[ iFound ].Value ) );
    end;
  end;

  { What stands before the name at AIndex in a chain: "A.B" for the C of "A.B.C". }
  function QualifierBefore( AIndex: Integer ): string;
  begin
    Result          := '';
    while True do
    begin
      var iDot      := PrevCodeIndex( AIndex );
      var iName     := PrevCodeIndex( iDot );
      if ( iName < 0 ) or ( TokenList[ iDot ].Kind <> tkDot ) or not IsNameKind( TokenList[ iName ].Kind ) then
        Exit( Result.TrimRight( [ '.' ] ) );
      Result        := BareName( TokenList[ iName ].Value ) + '.' + Result;
      AIndex        := iName;
    end;
  end;

  { The last name of the chain "A.B.C" that starts at AIndex: an attribute may be written with its unit. }
  function LastNameOfChain( AIndex: Integer ): string;
  begin
    while True do
    begin
      var iDot      := NextCodeIndex( AIndex );
      var iName     := NextCodeIndex( iDot );
      if ( iName >= TokenList.Count ) or ( TokenList[ iDot ].Kind <> tkDot ) or not IsNameKind( TokenList[ iName ].Kind ) then
        Exit( BareName( TokenList[ AIndex ].Value ) );
      AIndex        := iName;
    end;
  end;

  { True when the interface identifier at AIndex is a name being declared rather than a reference:
    a routine's or property's name, a name list ending in ":" ( fields, parameters, variables ),
    or a type or constant declaration ( "TFoo = ", "TFoo<T> = ", "Max = " ). }
  function IsDeclaredName( AIndex: Integer ): Boolean;
  var
    Prev, Next      : TToken;
    J               : Integer;
  begin
    Prev            := CodeAt( AIndex - 1, -1 );
    Next            := CodeAt( AIndex + 1, +1 );
    { A method resolution clause, "procedure IFoo.Bar = MyBar;", names the interface it maps. }
    if ( Prev <> nil ) and ( Prev.Kind in [ tkI_procedure, tkI_function ] ) and ( Next <> nil ) and
      ( Next.Kind = tkDot ) then
      Exit( False );
    if ( Prev <> nil ) and ( Prev.Kind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor,
      tkI_property, tkI_operator ] ) then
      Exit( True );
    if ( Prev <> nil ) and ( Prev.Kind = tkDot ) then
      Exit( False );
    { "TFoo = ", also straight after an attribute: "[TestFixture] TFoo = class". }
    if ( Next <> nil ) and ( Next.Kind in [ tkEqual, tkLessThan ] ) and
      ( ( Prev = nil ) or ( Prev.Kind in [ tkSemicolon, tkI_type, tkI_const, tkRBracket ] ) ) then
      Exit( True );

    { An enumeration's members, "TKind = ( kA, kB )". }
    J               := AIndex;
    while True do
    begin
      var iComma    := PrevCodeIndex( J );
      var iName     := PrevCodeIndex( iComma );
      if ( iName < 0 ) or ( TokenList[ iComma ].Kind <> tkComma ) or not IsNameKind( TokenList[ iName ].Kind ) then
        Break;
      J             := iName;
    end;
    var iParen      := PrevCodeIndex( J );
    var iBefore     := PrevCodeIndex( iParen );
    if ( iBefore >= 0 ) and ( TokenList[ iParen ].Kind = tkLParan ) and ( TokenList[ iBefore ].Kind = tkEqual ) then
      Exit( True );

    { "A, B, C:" declares all three; "class( TBase, IFoo )" references both.  A directive between
      them ( an IFDEF around B in "A, B, C: T" ) is stepped over. }
    J               := AIndex;
    while True do
    begin
      var iComma    := NextCodeIndex( J );
      var iName     := NextCodeIndex( iComma );
      if ( iName >= TokenList.Count ) or ( TokenList[ iComma ].Kind <> tkComma ) or not IsNameKind( TokenList[ iName ].Kind ) then
        Break;
      J             := iName;
    end;
    Next            := CodeAt( J + 1, +1 );
    Result          := ( Next <> nil ) and ( Next.Kind = tkColon );
  end;

  { The innermost conditional branch open now; 0 outside all. }
  function CurrentBranch: Integer;
  begin
    Result          := 0;
    if Branches.Count > 0 then
      Result        := Branches.Peek;
  end;

  { Enters or leaves a conditional branch. }
  procedure FollowBranch( const ADirective: string );
  var
    IsElse          : Boolean;
  begin
    var iNesting    := DirectiveNesting( ADirective, IsElse );
    if ( Branches.Count > 0 ) and ( IsElse or ( iNesting < 0 ) ) then
      Branches.Pop;
    if IsElse or ( iNesting > 0 ) then
    begin
      Inc( BranchCount );
      Branches.Push( BranchCount );
    end;
  end;

  // Records the names an {$IF} condition uses.
  procedure RecordCondition( const ADirective: string );
  begin
    for var rName in ConditionNames( ADirective ) do
    begin
      CurrentIdentList.Add( rName.Name );
      if InInterface then
        FInterfaceConditionNames.Add( rName.Name );
      if rName.Qualifier = '' then
        CurrentUnqualified.Add( rName.Name )
      else if InInterface then
      begin
        FInterfaceQualifiers.Add( rName.Qualifier );
        FInterfaceQualified.Add( rName.Qualifier + '.' + rName.Name );
      end
      else
      begin
        FImplementationQualifiers.Add( rName.Qualifier );
        FImplementationQualified.Add( rName.Qualifier + '.' + rName.Name );
      end;
    end;
  end;

begin
  Clear;

  // First pass: collect all tokens ( the lexer owns them )
  Lexer.RestartLexer;
  TokenList         := TList<TToken>.Create;
  DeclaredNames     := CreateNameList;
  Brackets          := TStack<TTokenKind>.Create;
  Branches          := TStack<Integer>.Create;
  AfterDot          := TList<Integer>.Create;
  BranchCount       := 0;
  UsesBranch        := 0;
  try
    while Lexer.NextToken( Token ) do
    begin
      // Skip comments but keep directives for tracking
      if Token.Kind = tkComment then
        Continue;
      TokenList.Add( Token );
    end;

    // Second pass: analyse tokens
    InInterface     := False;
    InImplementation := False;
    InUses          := False;
    CurrentIdentList := nil;
    CurrentUnqualified := nil;
    CurrentUnitList := nil;
    QualifiedIndex  := -1;
    I               := 0;

    while I < TokenList.Count do
    begin
      Token         := TokenList[ I ];

      // Skip directives.  An included file is not read, so what it uses is unknown.
      if Token.Kind = tkDirective then
      begin
        if ( InInterface or InImplementation ) and IsIncludeDirective( Token.Value ) then
          if InInterface then
            FInterfaceIncludesFile := True
          else
            FImplementationIncludesFile := True;
        FHasUnseenUnits := FHasUnseenUnits or InUses and IsIncludeDirective( Token.Value );
        FollowBranch( Token.Value );
        if CurrentIdentList <> nil then
          RecordCondition( Token.Value );
        Inc( I );
        Continue;
      end;

      if ( Token.Kind = tkI_unit ) and not InInterface and not InImplementation and ( FAnalysedUnit = '' ) then
      begin
        // The name ends where no "." joins the next one: a hint directive may follow ( "unit Foo platform;" ).
        I           := NextCodeIndex( I );
        var bName   := True;
        while ( I < TokenList.Count ) and ( TokenList[ I ].Kind <> tkSemicolon ) do
        begin
          if bName then
            FAnalysedUnit := FAnalysedUnit + BareName( TokenList[ I ].Value );
          var iNext := NextCodeIndex( I );
          bName     := bName and ( iNext < TokenList.Count ) and ( ( TokenList[ I ].Kind = tkDot ) or ( TokenList[ iNext ].Kind = tkDot ) );
          I         := iNext;
        end;
        Continue;
      end;

      // Track sections
      // Only the first "interface" is the section keyword: a later one is a type ( IFoo = interface ),
      // and one in the implementation section used to switch the analyser back to the interface.
      if ( Token.Kind = tkI_interface ) and not InInterface and not InImplementation and
        not ( ( I > 0 ) and ( TokenList[ I - 1 ].Kind in [ tkEqual, tkI_packed ] ) ) then
      begin
        InInterface := True;
        InImplementation := False;
        CurrentIdentList := FInterfaceIdentifiers;
        CurrentUnqualified := FInterfaceUnqualified;
        CurrentUnitList := FInterfaceUsedUnits;
        Inc( I );
        Continue;
      end;

      if Token.Kind = tkI_implementation then
      begin
        InInterface := False;
        InImplementation := True;
        CurrentIdentList := FImplementationIdentifiers;
        CurrentUnqualified := FImplementationUnqualified;
        CurrentUnitList := FImplementationUsedUnits;
        Inc( I );
        Continue;
      end;

      // Track uses clauses - extract unit names
      if Token.Kind = tkI_uses then
      begin
        FHasUnseenUnits := FHasUnseenUnits or InUses; // a branch left the clause before it without an end
        InUses      := True;
        UsesBranch  := CurrentBranch;
        Inc( I );
        Continue;
      end;

      if InUses then
      begin
        if Token.Kind = tkSemicolon then
        begin
          FHasUnseenUnits := FHasUnseenUnits or ( CurrentBranch <> UsesBranch );
          InUses    := False;
          Inc( I );
          Continue;
        end;

        // Collect unit names in uses clause
        if IsNameKind( Token.Kind ) and ( CurrentUnitList <> nil ) then
        begin
          UsedUnit.UnitName := BareName( Token.Value );

          // Handle dotted unit names (e.g., System.SysUtils)
          while ( I + 2 < TokenList.Count ) and ( TokenList[ I + 1 ].Kind = tkDot ) do
          begin
            UsedUnit.UnitName := UsedUnit.UnitName + '.' + BareName( TokenList[ I + 2 ].Value );
            Inc( I, 2 );
          end;

          if InInterface and not InImplementation then
            UsedUnit.Section := usInterface
          else
            UsedUnit.Section := usImplementation;

          UsedUnit.LineNumber := Token.Line;
          CurrentUnitList.Add( UsedUnit );
        end;

        Inc( I );
        Continue;
      end;

      FDeclaresInline := FDeclaresInline or ( Token.Kind = tkI_inline );

      // "[" opens an attribute list ( or a set or an index, whose names are no attribute of a unit's ).
      if Token.Kind in [ tkLBracket, tkLParan ] then
        Brackets.Push( Token.Kind )
      else if ( Token.Kind in [ tkRBracket, tkRParan ] ) and ( Brackets.Count > 0 ) then
        Brackets.Pop;

      // Collect identifiers outside of uses clauses.  A directive word counts as a name ( an enumeration value ReadOnly ):
      // where it is the directive, it only makes the analysis more careful.
      if ( CurrentIdentList <> nil ) and IsNameKind( Token.Kind ) then
      begin
        // The start of a chain "Unit.Name" ( not a later part of one ) may name a used unit.
        var iPrev   := PrevCodeIndex( I );
        var iNext   := NextCodeIndex( I );
        var bAfterDot := ( iPrev >= 0 ) and ( TokenList[ iPrev ].Kind = tkDot );
        if ( iNext < TokenList.Count ) and ( TokenList[ iNext ].Kind = tkDot ) and not bAfterDot then
          RecordQualifier( I );

        // An attribute's name: first in its brackets or after a comma there ( [Test, Ignore] ).
        // A directive word may be one too ( [Default( 5 )] ); the parameter of "property Items[ Index: Integer ]" is none.
        if ( Brackets.Count > 0 ) and ( Brackets.Peek = tkLBracket ) and
          ( iPrev >= 0 ) and ( TokenList[ iPrev ].Kind in [ tkLBracket, tkComma ] ) and not IsDeclaredName( I ) then
          if InInterface then
            FInterfaceAttributes.Add( LastNameOfChain( I ) )
          else
            FImplementationAttributes.Add( LastNameOfChain( I ) );

        var sName   := BareName( Token.Value );
        CurrentIdentList.Add( sName );
        if I <> QualifiedIndex then
          CurrentUnqualified.Add( sName );
        if InInterface and ( Token.Kind = tkIdent ) then
          if IsDeclaredName( I ) then
            DeclaredNames.Add( sName )
          else if not bAfterDot then
            FInterfaceReferences.Add( sName )
          else if I <> QualifiedIndex then
            AfterDot.Add( I );
      end;
      Inc( I );
    end;

    { "Widgets.TWidget" before Widgets was read, further down in the implementation clause, is a reference after all. }
    for var iName in AfterDot do
      if IsUsedUnit( QualifierBefore( iName ) ) then
        FInterfaceReferences.Add( BareName( TokenList[ iName ].Value ) );

    { A name the interface declares anywhere is its own, also where it is referenced ( "read FValue" ). }
    for I := FInterfaceReferences.Count - 1 downto 0 do
      if DeclaredNames.IndexOf( FInterfaceReferences[ I ] ) >= 0 then
        FInterfaceReferences.Delete( I );
  finally
    AfterDot.Free;
    Branches.Free;
    Brackets.Free;
    DeclaredNames.Free;
    TokenList.Free;
  end;
end;

/// <summary>True for a name every unit sees without a uses entry: a type or constant of the unit <c>System</c>, or one the
/// compiler has built in.</summary>
/// <param name="AIdentifier">The name, matched case-insensitively.</param>
/// <returns>True for a name of the list.</returns>
/// <remarks>From the interface of Delphi 13's System.pas: what a declaration can name, without the names of C++ and of the
/// run-time library's own machinery.  A name missing here only leaves the name to the units, as for any other.</remarks>
function IsSystemName( const AIdentifier: string ): Boolean;
const
  NAMES: array[ 0..13 ] of string = (
    ' Boolean ByteBool WordBool LongBool Byte ShortInt SmallInt Word Integer Cardinal LongInt LongWord Int64 UInt64 NativeInt NativeUInt ',
    ' Int8 UInt8 Int16 UInt16 Int32 UInt32 IntPtr UIntPtr FixedInt FixedUInt Single Double Extended Real Real48 Comp Currency Float32 Float64 ',
    ' Char AnsiChar WideChar UTF8Char UCS2Char UCS4Char string ShortString AnsiString WideString UnicodeString RawByteString UTF8String ',
    ' UCS4String Pointer Variant OleVariant Text TextFile TObject TClass TInterfacedObject TInterfacedClass TAggregatedObject ',
    ' TContainedObject TNoRefCountObject TCustomAttribute TCustomAttributeClass TClassHelperBase IInterface IUnknown IDispatch IInvokable ',
    ' IEnumerator IEnumerable IComparable IEquatable TArray TGUID TDateTime TDate TTime THandle TThreadID TMethod TMonitor TMarshal ',
    ' TPtrWrapper TVarData TVarRec TVarType TVarOp TVarArray TVarArrayBound TDispatchMessage TResStringRec TTextBuf TTextRec TFileRec ',
    ' TTypeKind TVisibilityClass TVisibilityClasses TTextLineBreakStyle TRuntimeError TFloatSpecial TBoundArray ',
    ' TMemoryManager TMemoryManagerEx THeapStatus HRESULT HINST HMODULE HGLOBAL HRSRC MarshaledString MarshaledAString PointerArray IntegerArray ',
    ' PChar PAnsiChar PWideChar PUTF8Char PString PAnsiString PWideString PUnicodeString PRawByteString PUTF8String PShortString PByte PShortInt ',
    ' PSmallInt PWord PInteger PCardinal PLongInt PLongWord PInt64 PUInt64 PNativeInt PNativeUInt PSingle PDouble PExtended PCurrency PBoolean ',
    ' PWordBool PLongBool PDate PDateTime PVariant POleVariant PGUID PPointer PInterface PUnknown PDispatch PVarData PVarRec PMethod PMonitor ',
    ' WeakAttribute UnsafeAttribute VolatileAttribute RefAttribute AlignAttribute StoredAttribute HPPGENAttribute ',
    ' True False MaxInt MaxLongInt Pi sLineBreak S_OK S_FALSE E_NOINTERFACE E_UNEXPECTED E_NOTIMPL CP_ACP CP_UTF7 CP_UTF8 INFINITE ' );
begin
  Result            := False;
  for var sNames in NAMES do
    Result          := Result or ContainsText( sNames, ' ' + AIdentifier + ' ' );
end;

{ TUsesClauseRefactorer }

constructor TUsesClauseRefactorer.Create( AExportsDB: TUnitExportsDatabase );
begin
  inherited Create;
  FExportsDB        := AExportsDB;
  FUsageAnalyzer    := TIdentifierUsageAnalyzer.Create;
  FRightMargin      := 160;
end;

destructor TUsesClauseRefactorer.Destroy;
begin
  FUsageAnalyzer.Free;
  inherited Destroy;
end;

function TUsesClauseRefactorer.Analyze( const Source: UTF8String ): TArray<TUnitPlacement>;
const
  NOT_IN_DATABASE   = 'Not in the exports database, so what uses it is unknown - review manually';
  STARTUP_CODE      = 'it runs start-up code ( initialization, finalization or a class constructor ), and a move changes when that runs';
  UNSEEN_UNITS      = 'a uses clause includes a file, or ends in a conditional block ( {$IFDEF} ... ), so not every unit it uses is known';
var
  InterfaceUnits, ImplementationUnits: TArray<TUsedUnitInfo>;
  Placements        : TArray<TUnitPlacement>; // The interface clause's units, then the implementation clause's.
  Checked           : TStringList;
  Refreshed         : TStringList; // the units read again by this analysis
  sUnseen           : string; // a unit on the way of which not every used unit is known

  { Brings a unit up to date, once in an analysis: a second time would cost another read, and could free a unit that
    InterfaceReaches is going through. }
  procedure RefreshOnce( const AUnitName: string );
  begin
    if Refreshed.IndexOf( AUnitName ) >= 0 then
      Exit;
    Refreshed.Add( AUnitName );
    FExportsDB.RefreshUnit( AUnitName );
  end;

  { What is known of a used unit, only when that is everything it exports; nil otherwise. }
  function KnownUnit( const AUnitName: string ): TScannedUnit;
  begin
    Result          := FExportsDB.FindUnit( AUnitName );
    if ( Result <> nil ) and ( Result.IncludesFile or Result.Incomplete ) then
      Result        := nil;
  end;

  { Records in AFound the names of the unit that a section uses: those it qualifies with the unit, and those of
    its exports the section writes unqualified.  Returns True when there are any. }
  function CollectUsage( const AUnitName: string; ANames, AAttributes, AQualifiers, AQualified, AFound: TStringList ): Boolean;
  begin
    for var sQualifier in AQualifiers do
      if QualifierNamesUnit( sQualifier, AUnitName ) then
      begin
        AFound.Add( '(qualified reference)' );
        for var sReference in AQualified do
        begin
          var iDot  := LastDelimiter( '.', sReference );
          if SameText( Copy( sReference, 1, iDot - 1 ), sQualifier ) then
            AFound.Add( Copy( sReference, iDot + 1, MaxInt ) );
        end;
      end;
    var oUnit       := FExportsDB.FindUnit( AUnitName );
    if oUnit <> nil then
      for var Item in oUnit.ExportList do
        if ExportIsMentioned( ANames, AAttributes, Item.Identifier ) and ( AFound.IndexOf( Item.Identifier ) < 0 ) then
          AFound.Add( Item.Identifier );
    Result          := AFound.Count > 0;
  end;

  { Why AUnit may not change places with AOther, seen from one section's code; empty when that changes nothing.  The last
    unit in scope wins, so a name both export would come from the other one afterwards, without any error. }
  function SwapProblem( AUnit: TScannedUnit; const AOther: string; ANames, AAttributes: TStringList; AIncludesFile: Boolean ): string;
  begin
    Result          := '';
    var oOther      := KnownUnit( AOther );
    if AUnit.DeclaresHelper and ( ( oOther = nil ) or oOther.DeclaresHelper ) then
      Exit( Format( '%s may declare a class or record helper too, and the last helper in scope wins', [ AOther ] ) );
    for var Item in AUnit.ExportList do
      if AIncludesFile or ExportIsMentioned( ANames, AAttributes, Item.Identifier ) then
      begin
        if oOther = nil then
          Exit( Format( '%s is not fully known to the exports database and may declare %s too', [ AOther, Item.Identifier ] ) );
        var Providers := FExportsDB.FindUnitsForIdentifier( Item.Identifier );
        if ( Providers <> nil ) and ( Providers.IndexOf( oOther.Name ) >= 0 ) then
          Exit( Format( '%s declares %s too, and the last unit in scope wins', [ AOther, Item.Identifier ] ) );
      end;
  end;

  { True when the interface of AUnit uses ATarget, directly or through the interfaces of other units, as they are now.
    sUnseen receives one of those units of which not every used unit is known. }
  function InterfaceReaches( const AUnit, ATarget: string ): Boolean;
  begin
    Result          := False;
    if Checked.IndexOf( AUnit ) >= 0 then
      Exit;
    Checked.Add( AUnit );
    RefreshOnce( AUnit );
    var oUnit       := FExportsDB.FindUnit( AUnit );
    if FExportsDB.IsUnread( AUnit ) or ( oUnit <> nil ) and oUnit.HasUnseenUses then
      sUnseen       := AUnit;
    if oUnit <> nil then
      for var sUsed in oUnit.InterfaceUses do
        if SameText( sUsed, ATarget ) or InterfaceReaches( sUsed, ATarget ) then
          Exit( True );
  end;

  { Why the implementation unit at AIndex, which the interface uses, may not move to the end of the interface clause. }
  function MoveUpProblem( AIndex: Integer ): string;
  begin
    var sUnitName   := ImplementationUnits[ AIndex ].UnitName;
    var oUnit       := KnownUnit( sUnitName );
    if oUnit = nil then
      Exit( NOT_IN_DATABASE );
    if FUsageAnalyzer.HasUnseenUnits then
      Exit( UNSEEN_UNITS );
    Checked.Clear;
    sUnseen         := '';
    if ( FUsageAnalyzer.AnalysedUnit <> '' ) and InterfaceReaches( sUnitName, FUsageAnalyzer.AnalysedUnit ) then
      Exit( 'its interface uses this unit, so moving it up would make a circular unit reference' );
    if sUnseen <> '' then
      Exit( Format( 'its interface uses %0:s, itself or through other units, and %0:s could not be read, or not in full ( an include file ' +
        'can hold a part of its uses clause ), so moving it up might make a circular unit reference', [ sUnseen ] ) );
    for var Item in oUnit.ExportList do
      if FUsageAnalyzer.InterfaceConditionNames.IndexOf( Item.Identifier ) >= 0 then
        Exit( Format( 'a compiler directive of the interface asks for %s, and would then find it', [ Item.Identifier ] ) )
      else if ( FUsageAnalyzer.InterfaceReferences.IndexOf( Item.Identifier ) >= 0 ) and IsSystemName( Item.Identifier ) then
        Exit( Format( 'the interface has %s from System, and would then take the one declared here', [ Item.Identifier ] ) );
    { The interface starts to see it, after every unit of the interface clause. }
    for var Other in InterfaceUnits do
    begin
      Result        := SwapProblem( oUnit, Other.UnitName, FUsageAnalyzer.InterfaceUnqualified, FUsageAnalyzer.InterfaceAttributes,
        FUsageAnalyzer.InterfaceIncludesFile );
      if Result <> '' then
        Exit;
    end;
    { And the implementation sees it before the units that came first there. }
    for var I := 0 to AIndex - 1 do
    begin
      Result        := SwapProblem( oUnit, ImplementationUnits[ I ].UnitName, FUsageAnalyzer.ImplementationUnqualified,
        FUsageAnalyzer.ImplementationAttributes, FUsageAnalyzer.ImplementationIncludesFile );
      if Result <> '' then
        Exit;
    end;
    Result          := '';
    if FExportsDB.RunsStartUpCode( oUnit ) then
      Result        := STARTUP_CODE;
  end;

  { Why the interface unit at AIndex, which only the implementation uses, may not move to the front of the implementation
    clause: it passes the interface units after it, and the units this analysis moves up. }
  function MoveDownProblem( AIndex: Integer ): string;
  begin
    var oUnit       := KnownUnit( InterfaceUnits[ AIndex ].UnitName );
    if oUnit = nil then
      Exit( 'its own interface includes a file that is not read, or could not be read to its end, so what it declares is not fully known' );
    if FUsageAnalyzer.HasUnseenUnits then
      Exit( UNSEEN_UNITS );
    if FUsageAnalyzer.InterfaceIncludesFile then
      Exit( 'the interface section includes a file that is not read and may use it' );
    if oUnit.DeclaresInline and FUsageAnalyzer.DeclaresInline then
      Exit( 'both units have inline routines, and the compiler does not expand one inside another when its unit is in the ' +
        'implementation uses clause ( hints H2445 and H2443 )' );
    for var I := AIndex + 1 to High( Placements ) do
      if ( I <= High( InterfaceUnits ) ) or ( Placements[ I ].RecommendedSection = usInterface ) then
      begin
        Result      := SwapProblem( oUnit, Placements[ I ].UnitName, FUsageAnalyzer.ImplementationUnqualified,
          FUsageAnalyzer.ImplementationAttributes, FUsageAnalyzer.ImplementationIncludesFile );
        if Result <> '' then
          Exit;
      end;
    Result          := '';
    if FExportsDB.RunsStartUpCode( oUnit ) then
      Result        := STARTUP_CODE;
  end;

  { True when the interface has the identifier without the implementation clause: from System, or from a known unit of its own
    clause. }
  function InterfaceHasAlready( const AIdentifier: string ): Boolean;
  begin
    if IsSystemName( AIdentifier ) then
      Exit( True );
    var Providers   := FExportsDB.FindUnitsForIdentifier( AIdentifier );
    if Providers <> nil then
      for var Used in InterfaceUnits do
        if Providers.IndexOf( Used.UnitName ) >= 0 then
          Exit( True );
    Result          := False;
  end;

begin
  FUsageAnalyzer.Analyze( Source );
  InterfaceUnits    := FUsageAnalyzer.InterfaceUsedUnits.ToArray;
  ImplementationUnits := FUsageAnalyzer.ImplementationUsedUnits.ToArray;

  SetLength( Placements, Length( InterfaceUnits ) + Length( ImplementationUnits ) );
  for var I := 0 to High( Placements ) do
  begin
    var Used        := Default( TUsedUnitInfo );
    if I <= High( InterfaceUnits ) then
      Used          := InterfaceUnits[ I ]
    else
      Used          := ImplementationUnits[ I - Length( InterfaceUnits ) ];
    Placements[ I ].UnitName := Used.UnitName;
    Placements[ I ].CurrentSection := Used.Section;
    Placements[ I ].RecommendedSection := Used.Section;
    Placements[ I ].IdentifiersUsedInInterface := TStringList.Create;
    Placements[ I ].IdentifiersUsedInImplementation := TStringList.Create;
  end;

  Checked           := CreateNameList;
  Refreshed         := CreateNameList;
  try
    for var Used in InterfaceUnits + ImplementationUnits do
      RefreshOnce( Used.UnitName );

    { The implementation clause first: a unit that moves up is one more a unit moving down passes.  A unit is needed by the
      interface only for names the interface references, never one it declares, that neither System nor a unit of its own
      clause provides. }
    for var I := Length( InterfaceUnits ) to High( Placements ) do
    begin
      var Names     := Placements[ I ].IdentifiersUsedInInterface;
      CollectUsage( Placements[ I ].UnitName, FUsageAnalyzer.ImplementationUnqualified, FUsageAnalyzer.ImplementationAttributes,
        FUsageAnalyzer.ImplementationQualifiers, FUsageAnalyzer.ImplementationQualified, Placements[ I ].IdentifiersUsedInImplementation );
      var bNeeded   := CollectUsage( Placements[ I ].UnitName, FUsageAnalyzer.InterfaceReferences, FUsageAnalyzer.InterfaceAttributes,
        FUsageAnalyzer.InterfaceQualifiers, FUsageAnalyzer.InterfaceQualified, Names );
      if bNeeded and ( Names[ 0 ] <> '(qualified reference)' ) then
      begin
        for var J := Names.Count - 1 downto 0 do
          if InterfaceHasAlready( Names[ J ] ) then
            Names.Delete( J );
        bNeeded     := Names.Count > 0;
      end;
      if not bNeeded then
        Placements[ I ].Reason := 'OK - only used in implementation'
      else
      begin
        var sProblem := MoveUpProblem( I - Length( InterfaceUnits ) );
        if sProblem = '' then
        begin
          Placements[ I ].RecommendedSection := usInterface;
          Placements[ I ].Reason := 'Identifiers used in interface section';
        end
        else if sProblem = NOT_IN_DATABASE then
          Placements[ I ].Reason := sProblem
        else
          Placements[ I ].Reason := Format( 'Not moved up ( the interface may use it ): %s - review manually', [ sProblem ] );
      end;
    end;

    for var I := 0 to High( InterfaceUnits ) do
    begin
      var bInterface := CollectUsage( Placements[ I ].UnitName, FUsageAnalyzer.InterfaceUnqualified, FUsageAnalyzer.InterfaceAttributes,
        FUsageAnalyzer.InterfaceQualifiers, FUsageAnalyzer.InterfaceQualified, Placements[ I ].IdentifiersUsedInInterface );
      var bImplementation := CollectUsage( Placements[ I ].UnitName, FUsageAnalyzer.ImplementationUnqualified,
        FUsageAnalyzer.ImplementationAttributes, FUsageAnalyzer.ImplementationQualifiers, FUsageAnalyzer.ImplementationQualified,
        Placements[ I ].IdentifiersUsedInImplementation );
      if bInterface and bImplementation then
        Placements[ I ].Reason := 'OK - used in both sections'
      else if bInterface then
        Placements[ I ].Reason := 'OK - used in interface section'
      else if FExportsDB.FindUnit( Placements[ I ].UnitName ) = nil then
        Placements[ I ].Reason := NOT_IN_DATABASE
      else if not bImplementation then
        Placements[ I ].Reason := 'No direct usage detected - review manually'
      else
      begin
        var sProblem := MoveDownProblem( I );
        if sProblem = '' then
        begin
          Placements[ I ].RecommendedSection := usImplementation;
          Placements[ I ].Reason := 'Only used in implementation section';
        end
        else
          Placements[ I ].Reason := Format( 'Only used in implementation section, but not moved: %s - review manually', [ sProblem ] );
      end;
    end;
  finally
    Refreshed.Free;
    Checked.Free;
  end;
  Result            := Placements;
end;

function HasStartupCode( ALexer: TDelphiLexer ): Boolean;
var
  Token             : TToken;
  bAfterClass       : Boolean;
  PrevKind          : TTokenKind;
begin
  Result            := False;
  bAfterClass       := False;
  PrevKind          := tkComment;
  ALexer.RestartLexer;
  while ALexer.NextToken( Token ) do
  begin
    if Token.Kind in [ tkComment, tkDirective ] then
      Continue;

    case Token.Kind of
      tkI_initialization, tkI_finalization:
        Exit( True );
      tkI_constructor, tkI_destructor:
        if bAfterClass then
          Exit( True );
    end;
    { "class" straight after "=" or "packed" opens a type ( "TA = class" ), and its first
      member may well be an ordinary constructor; only elsewhere is it the modifier of a
      class constructor or destructor. }
    bAfterClass     := ( Token.Kind = tkI_class ) and ( PrevKind not in [ tkEqual, tkI_packed ] );
    PrevKind        := Token.Kind;
  end;
end;

function HasStartupCode( const ASource: UTF8String ): Boolean;
begin
  var oLexer        := TDelphiLexer.Create( '', ASource );
  try
    Result          := HasStartupCode( oLexer );
  finally
    oLexer.Free;
  end;
end;

function HasInitializationBlock( Lexer: TDelphiLexer ): Boolean;
type
  // One $IF ... $ENDIF block the walk is in
  TConditional = record
    Before: TArray<TTokenKind>; // what was open where it started
    Deepest: TArray<TTokenKind>; // of its branches so far, the one that left most open
    IncludeBefore: Boolean; // bInclude where it started
    IncludeInBranch: Boolean; // True when one of its branches so far left bInclude True
  end;
var
  oCode             : TList<TToken>;
  oConditionals     : TStack<TConditional>;
  aOpen             : TArray<TTokenKind>;
  bInclude          : Boolean; // an include file stands where the block could begin

  // True when a class or interface type has a body, and so an end: "class;", "class of T" and "class( TBase );" have none.
  // AIdx is the token after the word class or interface; the last token bounds the walk.
  function OpensBody( AIdx: Integer ): Boolean;
  begin
    while ( AIdx < oCode.Count - 1 ) and ( oCode[ AIdx ].Kind in [ tkI_abstract, tkI_sealed ] ) do
      Inc( AIdx );
    if ( AIdx < oCode.Count - 1 ) and ( oCode[ AIdx ].Kind = tkLParan ) then
    begin
      var iDepth    := 0;
      repeat
        case oCode[ AIdx ].Kind of
          tkLParan: Inc( iDepth );
          tkRParan: Dec( iDepth );
        end; // anything else is part of the list
        Inc( AIdx );
      until ( iDepth = 0 ) or ( AIdx = oCode.Count - 1 );
    end;
    Result          := ( AIdx < oCode.Count ) and ( oCode[ AIdx ].Kind not in [ tkSemicolon, tkI_of ] );
  end;

  function Deeper( const AFirst, ASecond: TArray<TTokenKind> ): TArray<TTokenKind>;
  begin
    if Length( AFirst ) > Length( ASecond ) then
      Result        := AFirst
    else
      Result        := ASecond;
  end;

  // Only one branch of a condition is compiled: each starts from what was open before it, and the one that leaves most open
  // counts, so that an "end" in every branch closes one block and no more.
  procedure FollowDirective( const AText: string );
  begin
    var sText       := AText.Substring( AText.IndexOf( '$' ) + 1 );
    var sName       := LeadingIdentifier( sText );
    if IsIncludeDirectiveText( sText ) then
      bInclude      := bInclude or ( aOpen = nil )
    else if MatchText( sName, [ 'IF', 'IFDEF', 'IFNDEF', 'IFOPT' ] ) then
    begin
      var rNew      := Default( TConditional );
      rNew.Before   := Copy( aOpen );
      rNew.IncludeBefore := bInclude;
      oConditionals.Push( rNew );
    end
    else if ( oConditionals.Count > 0 ) and MatchText( sName, [ 'ELSE', 'ELSEIF' ] ) then
    begin
      var rThis     := oConditionals.Pop;
      rThis.Deepest := Deeper( rThis.Deepest, aOpen );
      aOpen         := Copy( rThis.Before );
      rThis.IncludeInBranch := rThis.IncludeInBranch or bInclude;
      bInclude      := rThis.IncludeBefore;
      // The last branch is judged at the end; without an ELSE, "nothing compiled" is a branch as well
      if SameText( sName, 'ELSE' ) then
      begin
        rThis.Before := nil;
        rThis.IncludeBefore := False;
      end;
      oConditionals.Push( rThis );
    end
    else if ( oConditionals.Count > 0 ) and MatchText( sName, [ 'ENDIF', 'IFEND' ] ) then
    begin
      var rThis     := oConditionals.Pop;
      aOpen         := Copy( Deeper( Deeper( rThis.Deepest, rThis.Before ), aOpen ) );
      bInclude      := bInclude or rThis.IncludeInBranch or rThis.IncludeBefore;
    end;
  end;

begin
  Result            := False;

  Lexer.RestartLexer;
  oConditionals     := nil;
  var oDirectives   := TList<TPair<Integer, string>>.Create; // the text, and the code token it stands before
  oCode             := TList<TToken>.Create;
  try
    oConditionals   := TStack<TConditional>.Create;
    var iImpl       := -1;
    var oToken: TToken;
    while Lexer.NextToken( oToken ) do
      if oToken.Kind = tkDirective then
        oDirectives.Add( TPair<Integer, string>.Create( oCode.Count, string( oToken.Value ) ) )
      else if oToken.Kind <> tkComment then
      begin
        if ( oToken.Kind = tkI_implementation ) and ( iImpl < 0 ) then
          iImpl     := oCode.Count;
        oCode.Add( oToken );
      end;
    if iImpl < 0 then
      Exit;

    aOpen           := nil;
    bInclude        := False;
    var bEnding     := False; // an "end." was found
    var iDirective  := 0;
    while ( iDirective < oDirectives.Count ) and ( oDirectives[ iDirective ].Key <= iImpl ) do
      Inc( iDirective );

    // Forward through what opens and what closes it.  In a unit without an initialization block the final end closes nothing.
    for var i := iImpl + 1 to oCode.Count - 2 do
    begin
      while ( iDirective < oDirectives.Count ) and ( oDirectives[ iDirective ].Key = i ) do
      begin
        FollowDirective( oDirectives[ iDirective ].Value );
        Inc( iDirective );
      end;

      var eKind     := oCode[ i ].Kind;
      if ( eKind = tkI_end ) and ( oCode[ i + 1 ].Kind = tkQualifier ) then
      begin
        // The unit's "end.".  Left open: a begin with no routine, or a structure this walk cannot follow: keep the unit
        if ( aOpen <> nil ) or bInclude then
          Exit( True );
        if oConditionals.Count = 0 then
          Exit; // what follows is not compiled
        bEnding     := True;
        Continue; // another branch may have an ending of its own
      end;

      // A routine with a name never stands inside a statement block: what still seems open there came from a condition
      if ( eKind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor ] ) and ( oCode[ i + 1 ].Kind = tkIdent ) and
        ( aOpen <> nil ) and ( aOpen[ High( aOpen ) ] in [ tkI_begin, tkI_try, tkI_case, tkI_asm ] ) then
        aOpen       := nil;
      // A declaration or a body after the include file: the block did not begin in it
      if ( aOpen = nil ) and ( eKind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_uses, tkI_type,
          tkI_const, tkI_var, tkI_threadvar, tkI_resourcestring, tkI_begin, tkI_asm ] ) then
        bInclude    := False;

      case eKind of
        tkI_end:
          if aOpen <> nil then
            SetLength( aOpen, Length( aOpen ) - 1 );
        tkI_begin, tkI_try, tkI_asm:
          aOpen     := aOpen + [ eKind ];
        tkI_record:
          // "T: record" in a generic's parameters is a constraint, without an end
          if oCode[ i + 1 ].Kind not in [ tkGreaterThan, tkComma, tkSemicolon ] then
            aOpen   := aOpen + [ eKind ];
        tkI_case:
          // The variant part of a record ends with the record
          if ( aOpen = nil ) or ( aOpen[ High( aOpen ) ] <> tkI_record ) then
            aOpen   := aOpen + [ eKind ];
        tkI_class, tkI_object, tkI_interface, tkI_dispinterface:
          if ( oCode[ i - 1 ].Kind in [ tkEqual, tkI_packed ] ) and OpensBody( i + 1 ) then
            aOpen   := aOpen + [ eKind ];
      end; // no other word opens or closes anything
    end;
    // The end of the unit is in an include file, and a block may be there too
    Result          := not bEnding;
  finally
    oCode.Free;
    oDirectives.Free;
    oConditionals.Free;
  end;
end;

{ Uses-clause editing }

type
  /// <summary>An inclusive range of 1-based byte indexes.</summary>
  TByteRange = record
    /// <summary>First byte of the range.</summary>
    First: Integer;
    /// <summary>Last byte of the range.</summary>
    Last: Integer;
    /// <summary>True for a "//" comment, which runs to the end of its line.</summary>
    LineComment: Boolean;
    /// <summary>True for a compiler directive, False for a comment.</summary>
    Directive: Boolean;
  end;

  /// <summary>One entry of a uses clause.</summary>
  TClauseEntry = record
    /// <summary>The unit name, dotted parts joined with ".".</summary>
    Name: string;
    /// <summary>1-based byte index of the entry's first byte.</summary>
    StartIdx: Integer;
    /// <summary>1-based byte index of the entry's last byte ( the name, or the "in" path string ).</summary>
    EndIdx: Integer;
    /// <summary>Conditional-directive nesting depth at the entry, relative to the clause.</summary>
    Depth: Integer;
    /// <summary>1-based byte index of the "," after the entry; 0 when the ";" follows it.</summary>
    CommaIdx: Integer;
  end;

  /// <summary>What the editor needs to know about one section's uses clause.</summary>
  TClauseInfo = record
    /// <summary>True when the section keyword exists.</summary>
    SectionFound: Boolean;
    /// <summary>1-based byte index of the section keyword's last byte.</summary>
    SectionEnd: Integer;
    /// <summary>True when the section starts with a uses clause.</summary>
    Present: Boolean;
    /// <summary>1-based byte index of "uses".</summary>
    UsesIdx: Integer;
    /// <summary>1-based byte index of the terminating ";" ( 0 when none was found ).</summary>
    SemicolonIdx: Integer;
    /// <summary>Conditional depth at the ";", relative to the clause.</summary>
    SemicolonDepth: Integer;
    /// <summary>True when the clause can be edited at all: its conditional blocks balance, no
    /// {$ELSE} sits at its own level, its entries have the expected shape, and the clause itself
    /// is not inside a conditional block.</summary>
    Editable: Boolean;
    /// <summary>The entries, in source order.</summary>
    Entries: TArray<TClauseEntry>;
    /// <summary>Byte ranges of the comments and directives inside the clause.</summary>
    Noise: TArray<TByteRange>;
    /// <summary>Byte ranges of the comments directly after the ";", before the next code or directive.</summary>
    AfterClause: TArray<TByteRange>;
    /// <summary>Byte ranges of the comments directly after the section keyword, before the next code or directive.</summary>
    AfterKeyword: TArray<TByteRange>;
    /// <summary>True when an include directive ( {$I file} ) sits between the section keyword and
    /// its first significant token: the included file may hold the section's uses clause.</summary>
    IncludeBeforeClause: Boolean;
  end;

/// <summary>Reads the uses clause that starts a section.</summary>
/// <param name="Tokens">Every token of the source, comments and directives included.</param>
/// <param name="ASection">tkI_interface or tkI_implementation.</param>
/// <returns>The clause description; SectionFound is False for a program, library or package.</returns>
function ReadClause( Tokens: TList<TToken>; ASection: TTokenKind ): TClauseInfo;
type
  TEntryState = ( esExpectName, esInName, esExpectPart, esExpectPath, esAfterEntry );
var
  I, K              : Integer;
  OuterDepth, Depth, Delta: Integer;
  IsElse            : Boolean;
  Token             : TToken;
  State             : TEntryState;
  Entry             : TClauseEntry;
  Entries           : TList<TClauseEntry>;
  Noise             : TList<TByteRange>;
  Range             : TByteRange;

  // The comments from AIndex on, up to the next code or directive.
  function CommentsFrom( AIndex: Integer ): TArray<TByteRange>;
  begin
    Result          := nil;
    while ( AIndex < Tokens.Count ) and ( Tokens[ AIndex ].Kind = tkComment ) do
    begin
      var rComment  := Default( TByteRange );
      rComment.First := Tokens[ AIndex ].Index;
      rComment.Last := Tokens[ AIndex ].EndIndex;
      rComment.LineComment := Tokens[ AIndex ].Value.StartsWith( '//' );
      Result        := Result + [ rComment ];
      Inc( AIndex );
    end;
  end;

begin
  Result            := Default( TClauseInfo );

  // Only a unit has sections.
  I                 := 0;
  while ( I < Tokens.Count ) and ( Tokens[ I ].Kind in [ tkComment, tkDirective ] ) do
    Inc( I );
  if ( I >= Tokens.Count ) or ( Tokens[ I ].Kind <> tkI_unit ) then
    Exit;

  // The section keyword, tracking the conditional depth around it.
  OuterDepth        := 0;
  while ( I < Tokens.Count ) and ( Tokens[ I ].Kind <> ASection ) do
  begin
    if Tokens[ I ].Kind = tkDirective then
      Inc( OuterDepth, DirectiveNesting( Tokens[ I ].Value, IsElse ) );
    Inc( I );
  end;
  if I >= Tokens.Count then
    Exit;
  Result.SectionFound := True;
  Result.SectionEnd := Tokens[ I ].EndIndex;
  Result.AfterKeyword := CommentsFrom( I + 1 );

  // A uses clause is the first significant token of the section.
  Inc( I );
  while ( I < Tokens.Count ) and ( Tokens[ I ].Kind in [ tkComment, tkDirective ] ) do
  begin
    if Tokens[ I ].Kind = tkDirective then
    begin
      Inc( OuterDepth, DirectiveNesting( Tokens[ I ].Value, IsElse ) );
      if IsIncludeDirective( Tokens[ I ].Value ) then
        Result.IncludeBeforeClause := True;
    end;
    Inc( I );
  end;
  if ( I >= Tokens.Count ) or ( Tokens[ I ].Kind <> tkI_uses ) then
    Exit;
  Result.Present    := True;
  Result.UsesIdx    := Tokens[ I ].Index;
  Result.Editable   := OuterDepth = 0;

  Entries           := TList<TClauseEntry>.Create;
  Noise             := TList<TByteRange>.Create;
  try
    Depth           := 0;
    State           := esExpectName;
    Entry           := Default( TClauseEntry );
    for K := I + 1 to Tokens.Count - 1 do
    begin
      Token         := Tokens[ K ];
      case Token.Kind of
        tkComment, tkDirective:
          begin
            Range.First := Token.Index;
            Range.Last := Token.EndIndex;
            Range.LineComment := ( Token.Kind = tkComment ) and Token.Value.StartsWith( '//' );
            Range.Directive := Token.Kind = tkDirective;
            Noise.Add( Range );
            if Token.Kind = tkDirective then
            begin
              Delta := DirectiveNesting( Token.Value, IsElse );
              if IsElse and ( Depth = 0 ) then
                Result.Editable := False; // An {$ELSE} of a block opened outside the clause.
              Inc( Depth, Delta );
              if Depth < 0 then
                Result.Editable := False;
            end;
          end;
        tkSemicolon, tkComma:
          begin
            if State in [ esInName, esAfterEntry ] then
            begin
              if Token.Kind = tkComma then
                Entry.CommaIdx := Token.Index
              else
                Entry.CommaIdx := 0;
              Entries.Add( Entry );
            end
            else
              Result.Editable := False; // ",," or a dangling "in".
            State   := esExpectName;
            if Token.Kind = tkSemicolon then
            begin
              Result.SemicolonIdx := Token.Index;
              Result.SemicolonDepth := Depth;
              Result.AfterClause := CommentsFrom( K + 1 );
              Break;
            end;
          end;
        tkQualifier:
          if State = esInName then
            State   := esExpectPart
          else
            Result.Editable := False;
        tkI_in:
          if State = esInName then
            State   := esExpectPath
          else
            Result.Editable := False;
        tkString:
          if State = esExpectPath then
          begin
            Entry.EndIdx := Token.EndIndex;
            State   := esAfterEntry;
          end
          else
            Result.Editable := False;
      else
        if IsNameKind( Token.Kind ) and ( State = esExpectName ) then
        begin
          Entry.Name := BareName( Token.Value );
          Entry.StartIdx := Token.Index;
          Entry.EndIdx := Token.EndIndex;
          Entry.Depth := Depth;
          State     := esInName;
        end
        else if IsNameKind( Token.Kind ) and ( State = esExpectPart ) then
        begin
          Entry.Name := Entry.Name + '.' + BareName( Token.Value );
          Entry.EndIdx := Token.EndIndex;
          State     := esInName;
        end
        else
          Result.Editable := False; // Not a shape this editor understands.
      end;
    end;
    if Result.SemicolonIdx = 0 then
      Result.Editable := False;
    Result.Entries  := Entries.ToArray;
    Result.Noise    := Noise.ToArray;
  finally
    Noise.Free;
    Entries.Free;
  end;
end;

/// <summary>True when no comment or directive of the clause overlaps a byte range.</summary>
/// <param name="AInfo">The clause.</param>
/// <param name="AFirst">First byte of the range ( 1-based ).</param>
/// <param name="ALast">Last byte of the range ( 1-based ).</param>
/// <returns>True when the range holds code and white space only.</returns>
function RangeIsPlain( const AInfo: TClauseInfo; AFirst, ALast: Integer ): Boolean;
begin
  for var Range in AInfo.Noise do
    if ( Range.First <= ALast ) and ( Range.Last >= AFirst ) then
      Exit( False );
  Result            := True;
end;

/// <summary>Returns an edit replacing the 1-based inclusive byte range with a text.</summary>
/// <param name="AFirst">First byte replaced ( 1-based ).</param>
/// <param name="ALast">Last byte replaced; AFirst - 1 for a pure insertion before AFirst.</param>
/// <param name="AText">The replacement text.</param>
/// <returns>The edit, in 0-based offsets.</returns>
function MakeEdit( AFirst, ALast: Integer; const AText: UTF8String ): TUsesEdit;
begin
  Result.Offset     := AFirst - 1;
  Result.DeleteCount := ALast - AFirst + 1;
  Result.Text       := AText;
end;

type
  /// <summary>An entry on its way to the other clause.</summary>
  TMovingEntry = record
    /// <summary>The entry's own text, its <c>in</c> path included.</summary>
    Text: UTF8String;
    /// <summary>The "//" comment that describes it; empty without one.</summary>
    Comment: UTF8String;
  end;

/// <summary>Joins entries: with ", ", but each that has a comment on a line that ends with it.</summary>
/// <param name="AEntries">The entries; one at least.</param>
/// <param name="ALineBreak">The line break to use, with the indent of the next line.</param>
/// <param name="ATail">Receives the last entry's comment, which belongs behind the "," or ";" the caller writes; empty
/// without one.</param>
/// <returns>The joined text, without that comment.</returns>
function JoinEntries( AEntries: TList<TMovingEntry>; const ALineBreak: UTF8String; out ATail: UTF8String ): UTF8String;
begin
  Result            := '';
  ATail             := '';
  for var I := 0 to AEntries.Count - 1 do
  begin
    if ATail <> '' then
      Result        := Result + UTF8String( ',' ) + ATail + ALineBreak
    else if ( I > 0 ) and ( AEntries[ I ].Comment <> '' ) then
      Result        := Result + UTF8String( ',' ) + ALineBreak // on the line of the one before, it would describe that too
    else if I > 0 then
      Result        := Result + UTF8String( ', ' );
    Result          := Result + AEntries[ I ].Text;
    ATail           := '';
    if AEntries[ I ].Comment <> '' then
      ATail         := UTF8String( ' ' ) + AEntries[ I ].Comment;
  end;
end;

type
  /// <summary>One entry of a uses clause as the check compares it.</summary>
  TUsedEntry = record
    /// <summary>The unit; '' for a mark where a branch ends that need not be decided.</summary>
    Name: string;
    /// <summary>The whole entry with its <c>in '...'</c> path, or the mark.</summary>
    Text: string;
  end;

  /// <summary>The units of both clauses under one combination of conditions.</summary>
  TUsedUnits = record
    /// <summary>False when the clauses cannot be read, so that the unit does not compile under that combination.</summary>
    Valid: Boolean;
    /// <summary>True when an include file may hold a clause or a part of one.</summary>
    Unseen: Boolean;
    /// <summary>The entries of each clause, in order.</summary>
    Entries: array[ TUsesSection ] of TArray<TUsedEntry>;
  end;

  /// <summary>Reads the uses clauses of a source under each combination of the conditions they depend on.</summary>
  TConditionalUses = class
  private
    /// <summary>Owns the tokens.</summary>
    FLexer: TDelphiLexer;
    /// <summary>The section keywords, the clauses and the conditions round and in them.</summary>
    FConditional: TConditionalTokens;
    /// <summary>The tokens of the current combination.</summary>
    FSelected: TList<TToken>;
    /// <summary>The blocks the current combination leaves open.</summary>
    FOpen: TList<TOpenBlock>;
    /// <summary>Backing field for <see cref="HasConditionalSection"/>.</summary>
    FHasConditionalSection: Boolean;
    /// <summary>Backing field for <see cref="DependsOnDeclarations"/>.</summary>
    FDependsOnDeclarations: Boolean;
    /// <summary>Finds the tokens that matter to the clauses.</summary>
    /// <param name="ATokens">All tokens.</param>
    /// <returns>For each token whether it matters.</returns>
    function FindRelevant( ATokens: TList<TToken> ): TArray<Boolean>;
  public
    /// <summary>Reads a source.</summary>
    /// <param name="ASource">The unit.</param>
    constructor Create( const ASource: UTF8String );
    /// <summary>Releases the tokens.</summary>
    destructor Destroy; override;
    /// <summary>Reads the clauses under some choices.</summary>
    /// <param name="AChoices">The decided conditions.</param>
    /// <param name="AChanges">The units of which it matters which branch they are in.</param>
    /// <param name="AUnits">Receives the units, when everything is decided.</param>
    /// <returns>A condition that must be decided first; '' when none is left.  A block that holds whole entries only, and none
    /// of the units, need not be: the clause reads the same with it and without it.</returns>
    function Read( AChoices: TConditionChoices; const AChanges: TArray<TUsesChange>; out AUnits: TUsedUnits ): string;
    /// <summary>True when a condition holds the heading of the interface or the implementation: what belongs to which section
    /// is then another question under each combination.</summary>
    property HasConditionalSection: Boolean read FHasConditionalSection;
    /// <summary>True when a condition at the clauses asks what is declared: the units in them may answer it.</summary>
    property DependsOnDeclarations: Boolean read FDependsOnDeclarations;
  end;

constructor TConditionalUses.Create( const ASource: UTF8String );
var
  Token             : TToken;
begin
  inherited Create;
  FSelected         := TList<TToken>.Create;
  FOpen             := TList<TOpenBlock>.Create;
  FLexer            := TDelphiLexer.Create( '', ASource );
  var oTokens       := TList<TToken>.Create;
  try
    while FLexer.NextToken( Token ) do
      if Token.Kind <> tkComment then
        oTokens.Add( Token );
    var aRelevant   := FindRelevant( oTokens );
    for var I := 0 to oTokens.Count - 1 do
      if aRelevant[ I ] and ( oTokens[ I ].Kind = tkDirective ) then
        FDependsOnDeclarations := FDependsOnDeclarations or AsksForDeclarations( oTokens[ I ].Value );
    FConditional    := TConditionalTokens.Create( oTokens.ToArray, True, aRelevant );
  finally
    oTokens.Free;
  end;
end;

destructor TConditionalUses.Destroy;
begin
  FConditional.Free;
  FLexer.Free;
  FOpen.Free;
  FSelected.Free;
  inherited Destroy;
end;

function TConditionalUses.FindRelevant( ATokens: TList<TToken> ): TArray<Boolean>;
type
  { Where a place may be, under one combination of conditions or another. }
  TPlace = ( plStart, plClause, plOutside ); // directly after a section keyword, in its clause, anywhere else
  TPlaces = set of TPlace;

  { A conditional block being read. }
  TBlock = record
    Directives: TArray<Integer>;
    Relevant: Boolean; // a token in it is
    AtStart, AtEnd: TPlaces;
  end;
var
  Blocks            : TStack<TBlock>;
  Block             : TBlock;
  IsElse            : Boolean;

  procedure Mark( AIndex: Integer );
  begin
    Result[ AIndex ] := True;
    if Blocks.Count > 0 then
    begin
      Block         := Blocks.Pop;
      Block.Relevant := True;
      Blocks.Push( Block );
    end;
  end;

  // Block has ended: its directives matter when a token in it does, and then it matters to the block round it.
  procedure MarkBlock;
  begin
    if not Block.Relevant then
      Exit;
    for var iDirective in Block.Directives do
      Result[ iDirective ] := True;
    Mark( Block.Directives[ 0 ] );
  end;

begin
  Result            := nil;
  SetLength( Result, ATokens.Count );
  var bInterface    := False;
  var Places: TPlaces := [ plOutside ];
  Blocks            := TStack<TBlock>.Create;
  try
    for var I := 0 to ATokens.Count - 1 do
    begin
      var eKind     := ATokens[ I ].Kind;
      if eKind = tkDirective then
      begin
        var iNesting := DirectiveNesting( ATokens[ I ].Value, IsElse );
        if iNesting > 0 then
        begin
          Block     := Default( TBlock );
          Block.Directives := [ I ];
          Block.AtStart := Places;
          Blocks.Push( Block );
        end
        else if ( iNesting < 0 ) or IsElse then
        begin
          if Blocks.Count = 0 then
            Continue;
          Block     := Blocks.Pop;
          Block.Directives := Block.Directives + [ I ];
          Block.AtEnd := Block.AtEnd + Places;
          if IsElse then
          begin
            Places  := Block.AtStart;
            Blocks.Push( Block );
          end
          else
          begin
            Places  := Block.AtStart + Block.AtEnd;
            MarkBlock;
          end;
        end
        else if ( Places <> [ plOutside ] ) and IsIncludeDirective( ATokens[ I ].Value ) then
          Mark( I );
      end
      else if ( eKind = tkI_implementation ) or ( eKind = tkI_interface ) and not bInterface then
      begin
        FHasConditionalSection := FHasConditionalSection or ( Blocks.Count > 0 );
        bInterface  := True;
        Mark( I );
        Places      := [ plStart ];
      end
      else if eKind = tkI_uses then
      begin
        Mark( I ); // also where no clause may be: it makes the combination one that does not compile
        if plStart in Places then
          Places    := Places - [ plStart ] + [ plClause ];
      end
      else if Places <> [ plOutside ] then
      begin
        Mark( I );
        if ( plClause in Places ) and ( IsNameKind( eKind ) or ( eKind in [ tkComma, tkDot, tkI_in, tkString ] ) ) then
          Places    := [ plClause, plOutside ]
        else
          Places    := [ plOutside ];
      end;
    end;
    while Blocks.Count > 0 do // without an end
    begin
      Block         := Blocks.Pop;
      MarkBlock;
    end;
  finally
    Blocks.Free;
  end;
end;

function TConditionalUses.Read( AChoices: TConditionChoices; const AChanges: TArray<TUsesChange>; out AUnits: TUsedUnits ): string;
type
  { What may follow at a place; only before and after a whole entry does it matter which. }
  TPlaceState = ( psOther, psEntry, psSeparator );
var
  Place             : Integer;
  States            : TArray<TPlaceState>;
  Changed           : TArray<Boolean>; // the entry that starts at a place is one of the units

  function Kind( AIndex: Integer ): TTokenKind;
  begin
    if AIndex < FSelected.Count then
      Result        := FSelected[ AIndex ].Kind
    else
      Result        := tkNone;
  end;

  // Place is after "uses"; returns False when the clause is none the compiler takes, or is not seen to its end.
  function ReadEntries( out AEntries: TArray<TUsedEntry> ): Boolean;
  var
    rEntry          : TUsedEntry;
  begin
    AEntries        := nil;
    var bName       := False; // the entry has its name
    while Place < FSelected.Count do
    begin
      if bName then
        States[ Place ] := psSeparator
      else
        States[ Place ] := psEntry;
      for var Block in FOpen do
        for var iBound in Block.Bounds do
          if iBound = Place then
          begin
            rEntry.Name := '';
            rEntry.Text := '{' + Block.Key + '}';
            AEntries := AEntries + [ rEntry ];
          end;
      var oToken    := FSelected[ Place ];
      Inc( Place );
      if oToken.Kind = tkDirective then
      begin
        AUnits.Unseen := True;
        Exit( False );
      end
      else if oToken.Kind in [ tkComma, tkSemicolon ] then
      begin
        if not bName then
          Exit( False );
        if oToken.Kind = tkSemicolon then
          Exit( True );
        bName       := False;
      end
      else if IsNameKind( oToken.Kind ) and not bName then
      begin
        var iEntry  := Place - 1;
        rEntry.Name := BareName( oToken.Value );
        rEntry.Text := oToken.Value;
        while ( Kind( Place ) = tkDot ) and IsNameKind( Kind( Place + 1 ) ) do
        begin
          rEntry.Name := rEntry.Name + '.' + BareName( FSelected[ Place + 1 ].Value );
          rEntry.Text := rEntry.Text + '.' + FSelected[ Place + 1 ].Value;
          Inc( Place, 2 );
        end;
        if ( Kind( Place ) = tkI_in ) and ( Kind( Place + 1 ) = tkString ) then
        begin
          rEntry.Text := rEntry.Text + ' in ' + FSelected[ Place + 1 ].Value;
          Inc( Place, 2 );
        end;
        AEntries    := AEntries + [ rEntry ];
        for var rChange in AChanges do
          Changed[ iEntry ] := Changed[ iEntry ] or SameText( rChange.UnitName, rEntry.Name );
        bName       := True;
      end
      else
        Exit( False );
    end;
    Result          := False;
  end;

  function ReadClauses: Boolean;
  begin
    var eSection    := usInterface;
    var bStart      := False; // nothing but include files since the section keyword
    var bIncluded   := False; // and one at least: before a "uses" it can only hold directives
    var bInterface  := False;
    Place           := 0;
    while Place < FSelected.Count do
    begin
      var eKind     := FSelected[ Place ].Kind;
      Inc( Place );
      if eKind = tkDirective then
        bIncluded   := bStart
      else if eKind = tkI_uses then
      begin
        if not bStart or not ReadEntries( AUnits.Entries[ eSection ] ) then
          Exit( False );
        bStart      := False;
      end
      else
      begin
        AUnits.Unseen := AUnits.Unseen or bStart and bIncluded;
        bStart      := ( eKind = tkI_implementation ) or ( eKind = tkI_interface ) and not bInterface;
        bInterface  := bInterface or bStart;
        bIncluded   := False;
        if eKind = tkI_implementation then
          eSection  := usImplementation;
      end;
    end;
    AUnits.Unseen   := AUnits.Unseen or bStart and bIncluded;
    Result          := True;
  end;

  // True when the clause reads the same with any branch of the block, or none.
  function HoldsWholeEntries( const ABlock: TOpenBlock ): Boolean;
  begin
    var eState      := States[ ABlock.Bounds[ 0 ] ];
    if eState = psOther then
      Exit( False );
    for var iBound in ABlock.Bounds do
      if States[ iBound ] <> eState then
        Exit( False );
    for var I := ABlock.Bounds[ 0 ] to ABlock.Bounds[ High( ABlock.Bounds ) ] - 1 do
      if Changed[ I ] then
        Exit( False );
    Result          := True;
  end;

begin
  AUnits            := Default( TUsedUnits );
  FConditional.Select( AChoices, FSelected, FOpen );
  States            := nil;
  SetLength( States, FSelected.Count + 1 );
  Changed           := nil;
  SetLength( Changed, FSelected.Count + 1 );
  AUnits.Valid      := ReadClauses;
  for var Block in FOpen do
    if not ( AUnits.Valid and HoldsWholeEntries( Block ) ) then
      Exit( Block.Key );
  Result            := '';
end;

function UsesChangeProblem( const ABefore, AAfter: UTF8String; const AChanges: TArray<TUsesChange> ): string;
const
  MAX_COMBINATIONS  = 4096;
  BROKEN            = 'Because of a conditional block ( {$IFDEF} ... ), the uses clauses would not be right in some builds; change them by hand.';

  function CountOf( const AEntries: TArray<TUsedEntry>; const AName: string ): Integer;
  begin
    Result          := 0;
    for var rEntry in AEntries do
      if SameText( rEntry.Name, AName ) then
        Inc( Result );
  end;

  // The entries but those of the changed units.
  function Others( const AEntries: TArray<TUsedEntry> ): string;
  begin
    Result          := '';
    for var rEntry in AEntries do
    begin
      var bChanged  := False;
      for var rChange in AChanges do
        bChanged    := bChanged or SameText( rEntry.Name, rChange.UnitName );
      if not bChanged then
        Result      := Result + rEntry.Text + ',';
    end;
  end;

  // What is wrong with the clauses under one combination of conditions; '' when nothing is.
  function ProblemOf( const AOld, ANew: TUsedUnits ): string;
  begin
    if not ANew.Valid then
      Exit( BROKEN );
    for var eSection := Low( TUsesSection ) to High( TUsesSection ) do
      if Others( AOld.Entries[ eSection ] ) <> Others( ANew.Entries[ eSection ] ) then
        Exit( BROKEN );
    for var rChange in AChanges do
    begin
      var eOther    := usInterface;
      if rChange.Section = usInterface then
        eOther      := usImplementation;
      var iOldOther := CountOf( AOld.Entries[ eOther ], rChange.UnitName );
      var iOld      := iOldOther + CountOf( AOld.Entries[ rChange.Section ], rChange.UnitName );
      var iOther    := CountOf( ANew.Entries[ eOther ], rChange.UnitName );
      var iNew      := CountOf( ANew.Entries[ rChange.Section ], rChange.UnitName );
      var bRight    : Boolean;
      case rChange.Action of
        uaAdd:
          bRight    := ( iNew = 1 ) and ( iOther = 0 );
        uaMove:
          bRight    := ( iNew = Ord( iOld > 0 ) ) and ( iOther = 0 );
        uaRemove:
          bRight    := ( iNew = 0 ) and ( iOther = iOldOther );
      else
        raise EProgrammerNotFound.CreateFmt( 'UsesChangeProblem: unexpected action %d', [ Ord( rChange.Action ) ] );
      end;
      if not bRight then
        Exit( Format( 'Because of a conditional block ( {$IFDEF} ... ), %s would be missing from the uses clauses, or listed twice, '
              + 'in some builds; change them by hand.', [ rChange.UnitName ] ) );
    end;
    Result          := '';
  end;

var
  Before, After     : TConditionalUses;
  OldUnits, NewUnits: TUsedUnits;
  Walk              : TConditionWalk;
begin
  After             := nil;
  Walk              := nil;
  Before            := TConditionalUses.Create( ABefore );
  try
    if Before.HasConditionalSection then
      Exit( 'The heading of the interface or the implementation is in a conditional block ( {$IFDEF} ... ); change the uses clauses by hand.' );
    if Before.DependsOnDeclarations then
      Exit( 'A condition at the uses clauses ( {$IF} ... ) asks what is declared, and the units they list may answer it; change them by hand.' );
    After           := TConditionalUses.Create( AAfter );
    Walk            := TConditionWalk.Create( MAX_COMBINATIONS );
    var bRead       := False;
    var sOpen: string;
    repeat
      sOpen         := Before.Read( Walk.Choices, AChanges, OldUnits );
      if sOpen = '' then
      begin
        if OldUnits.Unseen then
          Exit( 'An include file ( {$I ...} ) may hold a uses clause or a part of one, in some builds at least; change the clauses by hand.' );
        sOpen       := After.Read( Walk.Choices, AChanges, NewUnits );
      end;
      if ( sOpen <> '' ) or not OldUnits.Valid then
        Continue;
      bRead         := True;
      Result        := ProblemOf( OldUnits, NewUnits );
      if Result <> '' then
        Exit;
    until not Walk.Next( sOpen );
    if Walk.TooMany then
      Exit( 'The uses clauses depend on too many conditional blocks ( {$IFDEF} ... ) to check every build; change them by hand.' );
    if not bRead then
      Exit( 'The uses clauses cannot be read with their conditional blocks ( {$IFDEF} ... ); change them by hand.' );
    Result          := '';
  finally
    Walk.Free;
    After.Free;
    Before.Free;
  end;
end;

function TUsesClauseRefactorer.PlanMoves( const Source: UTF8String; const Placements: TArray<TUnitPlacement>;
  out Edits: TArray<TUsesEdit>; out ErrorMessage: string ): Boolean;
const
  SectionNames      : array[ TUsesSection ] of string = ( 'interface', 'implementation' );
var
  Tokens            : TList<TToken>;
  Lexer             : TDelphiLexer;
  Token             : TToken;
  Clauses           : array[ TUsesSection ] of TClauseInfo;
  Removed           : array[ TUsesSection ] of TArray<Boolean>;
  Incoming          : array[ TUsesSection ] of TList<TMovingEntry>;
  EditList          : TList<TUsesEdit>;
  Section, Target   : TUsesSection;
  Placement         : TUnitPlacement;
  Index, Found, I, J, K, Last: Integer;
  AnyMove           : Boolean;
  LineBreak         : UTF8String;
  Change            : TUsesChange;
  Changes           : TArray<TUsesChange>;
  Moving            : TMovingEntry;
  Tail              : UTF8String;

  function Fail( const AMessage: string ): Boolean;
  begin
    ErrorMessage    := AMessage;
    Edits           := nil;
    Result          := False;
  end;

  function FailComment( const AUnitName: string; ASection: TUsesSection ): Boolean;
  begin
    Result          := Fail( Format( 'Removing %s from the %s uses clause would leave the comment beside it describing something '
          + 'else; move it by hand.', [ AUnitName, SectionNames[ ASection ] ] ) );
  end;

  function EntryText( const AEntry: TClauseEntry ): UTF8String;
  begin
    Result          := Copy( Source, AEntry.StartIdx, AEntry.EndIdx - AEntry.StartIdx + 1 );
  end;

  function FindEntry( const AInfo: TClauseInfo; const AName: string; out AIndex: Integer ): Integer;
  begin
    AIndex          := -1;
    Result          := 0;
    for var N := 0 to High( AInfo.Entries ) do
      if SameText( AInfo.Entries[ N ].Name, AName ) then
      begin
        AIndex      := N;
        Inc( Result );
      end;
  end;

  // Column ( in bytes ) of a 1-based byte index on its line.
  function ColumnOf( AIdx: Integer ): Integer;
  var
    P               : Integer;
  begin
    P               := AIdx - 1;
    while ( P >= 1 ) and ( Source[ P ] not in [ #10, #13 ] ) do
      Dec( P );
    Result          := AIdx - P;
  end;

  // 1-based index of the first byte of the line holding AIdx.
  function LineStartOf( AIdx: Integer ): Integer;
  begin
    Result          := AIdx;
    while ( Result > 1 ) and ( Source[ Result - 1 ] not in [ #10, #13 ] ) do
      Dec( Result );
  end;

  // 1-based index of the last byte of the line holding AIdx, its line break included.
  function LineEndOf( AIdx: Integer ): Integer;
  begin
    Result          := AIdx;
    while ( Result < Length( Source ) ) and ( Source[ Result + 1 ] not in [ #10, #13 ] ) do
      Inc( Result );
    if ( Result < Length( Source ) ) and ( Source[ Result + 1 ] = #13 ) then
      Inc( Result );
    if ( Result < Length( Source ) ) and ( Source[ Result + 1 ] = #10 ) then
      Inc( Result );
  end;

  // True when bytes AFirst..ALast are spaces and tabs only ( an empty range included ).
  function IsBlank( AFirst, ALast: Integer ): Boolean;
  begin
    for var P := AFirst to ALast do
      if Source[ P ] not in [ #9, ' ' ] then
        Exit( False );
    Result          := True;
  end;

  // True when a "//" comment follows one of the entries AFirst..ALast on that entry's own line.
  function RunHasLineComment( const AInfo: TClauseInfo; AFirst, ALast: Integer ): Boolean;
  begin
    for var N := AFirst to ALast do
    begin
      var LineEnd   := LineEndOf( AInfo.Entries[ N ].EndIdx );
      for var Range in AInfo.Noise do
        if Range.LineComment and ( Range.First > AInfo.Entries[ N ].EndIdx ) and ( Range.First <= LineEnd ) then
          Exit( True );
    end;
    Result          := False;
  end;

  // The "//" comment that describes an entry: the one behind it on its line, when no other entry stands between.
  function LineCommentOf( const AInfo: TClauseInfo; AEntry: Integer ): UTF8String;
  begin
    var iEnd        := AInfo.Entries[ AEntry ].EndIdx;
    var iLineEnd    := LineEndOf( iEnd );
    if ( AEntry < High( AInfo.Entries ) ) and ( AInfo.Entries[ AEntry + 1 ].StartIdx <= iLineEnd ) then
      Exit( '' );
    for var Range in AInfo.Noise do
      if Range.LineComment and ( Range.First > iEnd ) and ( Range.First <= iLineEnd ) then
      begin
        // In bytes: a round trip through string would change text that is not valid UTF-8
        var iLast   := Range.Last;
        while ( iLast > Range.First ) and ( Source[ iLast ] <= ' ' ) do
          Dec( iLast );
        Exit( Copy( Source, Range.First, iLast - Range.First + 1 ) );
      end;
    Result          := '';
  end;

  // True when nothing but white space follows AIdx on its line.
  function EndsLine( AIdx: Integer ): Boolean;
  begin
    var P           := AIdx + 1;
    while ( P <= Length( Source ) ) and ( Source[ P ] in [ #9, ' ' ] ) do
      Inc( P );
    Result          := ( P > Length( Source ) ) or ( Source[ P ] in [ #10, #13 ] );
  end;

  // The last byte of the comments that follow AIdx and close its line; AIdx itself without such comments.
  function CommentsEndAfter( const AComments: TArray<TByteRange>; AIdx: Integer ): Integer;
  begin
    Result          := AIdx;
    for var Range in AComments do
    begin
      if Range.Directive or ( Range.First <= AIdx ) then
        Continue;
      if not IsBlank( Result + 1, Range.First - 1 ) then
        Break;
      Result        := Range.Last;
    end;
    if not EndsLine( Result ) then
      Result        := AIdx;
  end;

  // Column of the first byte that is no white space on the line holding AIdx.
  function LineIndentOf( AIdx: Integer ): Integer;
  begin
    var P           := LineStartOf( AIdx );
    while ( P < AIdx ) and ( Source[ P ] in [ #9, ' ' ] ) do
      Inc( P );
    Result          := ColumnOf( P );
  end;

  // True when the "//" comment behind AIdx on its line goes on in the line below: a "//" comment that starts that line,
  // below the first one or further in than AColumn, where the code beside it starts.
  function CommentGoesOn( const AComments: TArray<TByteRange>; AIdx, AColumn: Integer ): Boolean;
  begin
    Result          := False;
    var iLineEnd    := LineEndOf( AIdx );
    var iFirst      := 0;
    for var Range in AComments do // in the order of the source
      if Range.LineComment and ( Range.First > AIdx ) then
        if Range.First <= iLineEnd then
          iFirst    := Range.First
        else
          Exit( ( iFirst > 0 ) and IsBlank( iLineEnd + 1, Range.First - 1 ) and
              ( ( ColumnOf( Range.First ) = ColumnOf( iFirst ) ) or ( ColumnOf( Range.First ) > AColumn ) ) );
  end;

  function FailGoesOn( ASection: TUsesSection ): Boolean;
  begin
    Result          := Fail( Format( 'A // comment in or beside the %s uses clause goes on in the line below, and the move would split it; '
          + 'move the units by hand.', [ SectionNames[ ASection ] ] ) );
  end;

  function FailNoPlace( ASection: TUsesSection ): Boolean;
  begin
    Result          := Fail( Format( 'Code follows on the line where the %s uses clause ends or would start, so the // comment of a moved unit '
          + 'has no place there; move the units by hand.', [ SectionNames[ ASection ] ] ) );
  end;

  // True when a comment that describes an entry would stay without it: one between the entry and its "," or ";", or one
  // that closes the line of that separator.  A comment that code follows on its line describes that code.
  function LeavesItsComment( const AInfo: TClauseInfo; AEntry: Integer ): Boolean;
  begin
    var iSeparator  := AInfo.Entries[ AEntry ].CommaIdx;
    if iSeparator = 0 then
      iSeparator    := AInfo.SemicolonIdx;
    for var Range in AInfo.Noise do
      if not Range.Directive and ( Range.First > AInfo.Entries[ AEntry ].EndIdx ) and ( Range.First < iSeparator ) then
        Exit( True );
    Result          := CommentsEndAfter( AInfo.Noise + AInfo.AfterClause, iSeparator ) > iSeparator;
  end;

  // True when a comment or directive starts at AIdx and nothing else follows it on its last line.
  function OwnsRestOfLine( const AInfo: TClauseInfo; AIdx: Integer ): Boolean;
  begin
    Result          := False;
    for var Range in AInfo.Noise do // in the order of the source
    begin
      while ( AIdx <= Length( Source ) ) and ( Source[ AIdx ] in [ #9, ' ' ] ) do
        Inc( AIdx );
      if Range.First = AIdx then
      begin
        if EndsLine( Range.Last ) then
          Exit( True );
        AIdx        := Range.Last + 1; // another comment may follow on the line
      end;
    end;
  end;

  // True when every comment or directive overlapping the bytes AFirst..ALast is a "//" comment that follows one of the
  // entries AFirstEntry..ALastEntry on that entry's own line.
  function OnlyEntryComments( const AInfo: TClauseInfo; AFirst, ALast, AFirstEntry, ALastEntry: Integer ): Boolean;
  begin
    for var Range in AInfo.Noise do
      if ( Range.First <= ALast ) and ( Range.Last >= AFirst ) then
      begin
        var bEntry  := False;
        for var N := AFirstEntry to ALastEntry do
          bEntry    := bEntry or Range.LineComment and ( Range.First > AInfo.Entries[ N ].EndIdx ) and
            ( Range.First <= LineEndOf( AInfo.Entries[ N ].EndIdx ) );
        if not bEntry then
          Exit( False );
      end;
    Result          := True;
  end;

begin
  Edits             := nil;
  ErrorMessage      := '';

  // Inserted text uses the buffer's own line break, so an LF buffer does not get mixed endings.
  LineBreak         := LineBreakOf( Source );

  AnyMove           := False;
  for Placement in Placements do
    if Placement.CurrentSection <> Placement.RecommendedSection then
      AnyMove       := True;
  if not AnyMove then
    Exit( True );

  Incoming[ usInterface ] := nil;
  Incoming[ usImplementation ] := nil;
  Tokens            := TList<TToken>.Create;
  Lexer             := TDelphiLexer.Create( '', Source );
  try
    while Lexer.NextToken( Token ) do
      Tokens.Add( Token );
    Clauses[ usInterface ] := ReadClause( Tokens, tkI_interface );
    Clauses[ usImplementation ] := ReadClause( Tokens, tkI_implementation );
  finally
    // The clause descriptions hold copies, not tokens, so the lexer can go.
    Lexer.Free;
    Tokens.Free;
  end;

  if not ( Clauses[ usInterface ].SectionFound and Clauses[ usImplementation ].SectionFound ) then
    Exit( Fail( 'The source has no interface and implementation sections, so no unit can be moved between them.' ) );

  Incoming[ usInterface ] := TList<TMovingEntry>.Create;
  Incoming[ usImplementation ] := TList<TMovingEntry>.Create;
  EditList          := TList<TUsesEdit>.Create;
  try
    for Section := Low( TUsesSection ) to High( TUsesSection ) do
      SetLength( Removed[ Section ], Length( Clauses[ Section ].Entries ) );

    // Which entries leave which clause, and what each target clause receives.
    for Placement in Placements do
    begin
      if Placement.CurrentSection = Placement.RecommendedSection then
        Continue;
      Section       := Placement.CurrentSection;
      Target        := Placement.RecommendedSection;
      if not Clauses[ Section ].Present then
        Exit( Fail( Format( '%s is not in the %s uses clause any more; analyse the unit again.',
              [ Placement.UnitName, SectionNames[ Section ] ] ) ) );
      Found         := FindEntry( Clauses[ Section ], Placement.UnitName, Index );
      if Found = 0 then
        Exit( Fail( Format( '%s is not in the %s uses clause any more; analyse the unit again.',
              [ Placement.UnitName, SectionNames[ Section ] ] ) ) );
      if Found > 1 then
        Exit( Fail( Format( '%s is listed more than once in the %s uses clause; tidy the clause first.',
              [ Placement.UnitName, SectionNames[ Section ] ] ) ) );
      if not Clauses[ Section ].Editable then
        Exit( Fail( Format( 'The %s uses clause has conditional blocks ( {$IFDEF} ... ) or a layout that '
              + 'cannot be edited safely; move %s by hand.', [ SectionNames[ Section ], Placement.UnitName ] ) ) );
      if Clauses[ Section ].Entries[ Index ].Depth <> 0 then
        Exit( Fail( Format( '%s sits inside a conditional block ( {$IFDEF} ... ) of the %s uses clause; move it by hand.',
              [ Placement.UnitName, SectionNames[ Section ] ] ) ) );
      Removed[ Section ][ Index ] := True;
      Moving.Text   := EntryText( Clauses[ Section ].Entries[ Index ] );
      Moving.Comment := LineCommentOf( Clauses[ Section ], Index );
      // A unit already listed in the target clause is only removed from the source clause.
      if FindEntry( Clauses[ Target ], Placement.UnitName, J ) = 0 then
        Incoming[ Target ].Add( Moving )
      else if Moving.Comment <> '' then
        Exit( Fail( Format( '%s is in the %s uses clause too, so its // comment in the %s one would be lost; tidy the clauses by hand.',
              [ Placement.UnitName, SectionNames[ Target ], SectionNames[ Section ] ] ) ) );
      Change.UnitName := Placement.UnitName;
      Change.Action := uaMove;
      Change.Section := Target;
      Changes       := Changes + [ Change ];
    end;

    for Section := Low( TUsesSection ) to High( TUsesSection ) do
    begin
      var Info      := Clauses[ Section ];
      Last          := High( Info.Entries );

      var AllRemoved := Info.Present;
      for I := 0 to Last do
        if not Removed[ Section ][ I ] then
          AllRemoved := False;

      if Info.Present and ( Incoming[ Section ].Count > 0 ) and not Info.Editable then
        Exit( Fail( Format( 'The %s uses clause has conditional blocks ( {$IFDEF} ... ) or a layout that '
              + 'cannot be edited safely; move the units by hand.', [ SectionNames[ Section ] ] ) ) );

      if AllRemoved and ( Last >= 0 ) then
      begin
        if LeavesItsComment( Info, Last ) then
          Exit( FailComment( Info.Entries[ Last ].Name, Section ) );
        if Incoming[ Section ].Count > 0 then
        begin
          // Every entry leaves and others arrive: replace the entries, keeping "uses" and ";".
          if not RangeIsPlain( Info, Info.Entries[ 0 ].StartIdx, Info.Entries[ Last ].EndIdx ) then
            Exit( Fail( Format( 'Moving the units of the %s uses clause would delete a comment or compiler '
                  + 'directive inside it; move them by hand.', [ SectionNames[ Section ] ] ) ) );
          EditList.Add( MakeEdit( Info.Entries[ 0 ].StartIdx, Info.Entries[ Last ].EndIdx,
              JoinEntries( Incoming[ Section ], LineBreak + UTF8String( '  ' ), Tail ) ) );
          if Tail <> '' then
          begin
            if not EndsLine( Info.SemicolonIdx ) then
              Exit( FailNoPlace( Section ) );
            EditList.Add( MakeEdit( Info.SemicolonIdx + 1, Info.SemicolonIdx, Tail ) );
          end;
        end
        else
        begin
          // The clause empties: delete it, with the white space that follows it.
          if not RangeIsPlain( Info, Info.UsesIdx, Info.SemicolonIdx ) then
            Exit( Fail( Format( 'Emptying the %s uses clause would delete a comment or compiler directive '
                  + 'inside it; move the units by hand.', [ SectionNames[ Section ] ] ) ) );
          K         := Info.SemicolonIdx;
          while ( K < Length( Source ) ) and ( Source[ K + 1 ] in [ #9, #10, #13, ' ' ] ) do
            Inc( K );
          EditList.Add( MakeEdit( Info.UsesIdx, K, '' ) );
        end;
        Continue;
      end;

      // Remove each run of consecutive leaving entries with one separating comma.
      I             := 0;
      while I <= Last do
      begin
        if not Removed[ Section ][ I ] then
        begin
          Inc( I );
          Continue;
        end;
        J           := I;
        while ( J < Last ) and Removed[ Section ][ J + 1 ] do
          Inc( J );

        // A "//" comment after an entry on its line describes that entry: it goes with it ( Incoming holds
        // it ), and then only when the entries have their lines to themselves; otherwise the comment would
        // be left describing the next unit, so the move is refused.
        if RunHasLineComment( Info, I, J ) then
        begin
          var LineFirst := LineStartOf( Info.Entries[ I ].StartIdx );
          var LineLast := LineEndOf( Info.Entries[ J ].EndIdx );
          if ( J < Last ) and ( Info.Entries[ J ].CommaIdx > 0 ) and ( Info.Entries[ J ].CommaIdx <= LineLast ) and
            ( Info.Entries[ J + 1 ].StartIdx > LineLast ) and IsBlank( LineFirst, Info.Entries[ I ].StartIdx - 1 ) and
            OnlyEntryComments( Info, LineFirst, LineLast, I, J ) then
          begin
            if CommentGoesOn( Info.Noise, Info.Entries[ J ].EndIdx, ColumnOf( Info.Entries[ J + 1 ].StartIdx ) ) then
              Exit( FailGoesOn( Section ) );
            EditList.Add( MakeEdit( LineFirst, LineLast, '' ) );
          end
          else
            Exit( Fail( Format( 'Removing %s from the %s uses clause would leave its trailing // comment behind, or delete '
                  + 'another comment or directive; move it by hand.', [ Info.Entries[ I ].Name, SectionNames[ Section ] ] ) ) );
        end
        else if LeavesItsComment( Info, J ) then
          Exit( FailComment( Info.Entries[ J ].Name, Section ) )
          // Forward: the run, the "," after it and the white space after that ( "B, " of "A, B, C" ),
          // so a comment or directive before the next entry stays.  Backward: the "," after the kept
          // entry before the run, and the run ( ", B" ); the only choice for a run ending the clause.
        else if ( J < Last ) and ( Info.Entries[ J ].CommaIdx > 0 ) and
          RangeIsPlain( Info, Info.Entries[ I ].StartIdx, Info.Entries[ J ].CommaIdx ) then
        begin
          K         := Info.Entries[ J ].CommaIdx;
          while ( K < Length( Source ) ) and ( Source[ K + 1 ] in [ #9, #10, #13, ' ' ] ) do
            Inc( K );
          var First := Info.Entries[ I ].StartIdx;
          if ( K >= LineEndOf( Info.Entries[ J ].CommaIdx ) ) and not RangeIsPlain( Info, K + 1, K + 1 ) and
            not IsBlank( LineStartOf( First ), First - 1 ) then
          begin
            // A comment on the line below stays there: brought up to this line, it would describe the unit before
            K       := Info.Entries[ J ].CommaIdx;
            while ( First > 1 ) and ( Source[ First - 1 ] in [ #9, ' ' ] ) do
              Dec( First );
          end;
          EditList.Add( MakeEdit( First, K, '' ) );
        end
        else if ( I > 0 ) and ( Info.Entries[ I - 1 ].CommaIdx > 0 ) and
          RangeIsPlain( Info, Info.Entries[ I - 1 ].CommaIdx, Info.Entries[ J ].EndIdx ) then
          EditList.Add( MakeEdit( Info.Entries[ I - 1 ].CommaIdx, Info.Entries[ J ].EndIdx, '' ) )
        else
          Exit( Fail( Format( 'Removing %s from the %s uses clause would delete a comment or compiler directive '
                + 'next to it; move it by hand.', [ Info.Entries[ I ].Name, SectionNames[ Section ] ] ) ) );
        I           := J + 1;
      end;

      if Incoming[ Section ].Count = 0 then
        Continue;

      if Info.Present and ( Section = usImplementation ) then
      begin
        { First in the clause: the units there came after the moved one before, and go on winning the names they share. }
        K           := Info.UsesIdx + Length( 'uses' );
        var bDeleted: Boolean;
        repeat
          while ( K < Length( Source ) ) and ( Source[ K ] in [ #9, #10, #13, ' ' ] ) do
            Inc( K );
          // A unit that leaves with the comment of its line takes the whole line: go on after it.
          bDeleted  := False;
          for var Edit in EditList do
            if ( K > Edit.Offset + 1 ) and ( K <= Edit.Offset + Edit.DeleteCount ) then
            begin
              K     := Edit.Offset + Edit.DeleteCount + 1;
              bDeleted := True;
            end;
        until not bDeleted;
        // What will stand behind the units: when the one at K leaves, what follows it
        var Next    := K;
        for var Edit in EditList do
          if Edit.Offset + 1 = K then
            Next    := K + Edit.DeleteCount;
        var LineFirst := LineStartOf( K );
        var Indent: UTF8String := '  ';
        if IsBlank( LineFirst, K - 1 ) then
          Indent    := Copy( Source, LineFirst, K - LineFirst );
        var OwnLine := UTF8String( ',' ) + LineBreak + Indent;
        var Added: UTF8String := '';
        var Column  := K - LineFirst; // the characters on the line so far
        var bNewLine := False; // a comment ended the line before
        for var Entry in Incoming[ Section ] do
        begin
          if ( Added <> '' ) and not bNewLine then
            if FEveryUnitOnSingleLine or ( Entry.Comment <> '' ) or ( Column + 2 + Length( Entry.Text ) + 1 > FRightMargin ) then
            begin
              Added := Added + OwnLine;
              Column := Length( Indent );
            end
            else
            begin
              Added := Added + UTF8String( ', ' );
              Inc( Column, 2 );
            end;
          Added     := Added + Entry.Text;
          Inc( Column, Length( Entry.Text ) );
          bNewLine  := Entry.Comment <> '';
          if bNewLine then
          begin
            Added   := Added + UTF8String( ', ' ) + Entry.Comment + LineBreak + Indent;
            Column  := Length( Indent );
          end;
        end;
        if not bNewLine then
          if FEveryUnitOnSingleLine or OwnsRestOfLine( Info, Next ) or
            ( Column + 2 + LineEndOf( Next ) - Next + 1 - Length( LineBreak ) > FRightMargin ) then
            Added   := Added + OwnLine
          else
            Added   := Added + UTF8String( ', ' );
        if K = Info.UsesIdx + Length( 'uses' ) then
          Added     := UTF8String( ' ' ) + Added; // a comment or directive stands directly after "uses"
        EditList.Add( MakeEdit( K, K - 1, Added ) );
      end
      else if Info.Present then
      begin
        // Append before the ";", which must not sit inside a conditional block.
        if Info.SemicolonDepth <> 0 then
          Exit( Fail( Format( 'The %s uses clause ends inside a conditional block ( {$IFDEF} ... ); move the units by hand.',
                [ SectionNames[ Section ] ] ) ) );
        var OwnLine := LineBreak + UTF8String( '  ' );
        var Added   := JoinEntries( Incoming[ Section ], OwnLine, Tail );
        var iEnd    := CommentsEndAfter( Info.AfterClause, Info.SemicolonIdx );
        if ( Tail <> '' ) and not EndsLine( iEnd ) then
          Exit( FailNoPlace( Section ) );
        if iEnd > Info.SemicolonIdx then
        begin
          if CommentGoesOn( Info.AfterClause, Info.SemicolonIdx, LineIndentOf( Info.SemicolonIdx ) ) then
            Exit( FailGoesOn( Section ) );
          // The comment behind the ";" describes the unit that was last: it stays behind that one
          EditList.Add( MakeEdit( Info.SemicolonIdx, Info.SemicolonIdx, UTF8String( ',' ) ) );
          EditList.Add( MakeEdit( iEnd + 1, iEnd, OwnLine + Added + UTF8String( ';' ) + Tail ) );
        end
        else
        begin
          if ( Incoming[ Section ][ 0 ].Comment <> '' ) or ( ColumnOf( Info.SemicolonIdx ) + Length( Added ) + 2 > FRightMargin ) then
            Added   := UTF8String( ',' ) + OwnLine + Added
          else
            Added   := UTF8String( ', ' ) + Added;
          EditList.Add( MakeEdit( Info.SemicolonIdx, Info.SemicolonIdx - 1, Added ) );
          if Tail <> '' then
            EditList.Add( MakeEdit( Info.SemicolonIdx + 1, Info.SemicolonIdx, Tail ) );
        end;
      end
      else
      begin
        // No clause yet: create one after the section keyword - unless an include file
        // there may hold the section's clause, which a second clause would duplicate.
        if Info.IncludeBeforeClause then
          Exit( Fail( Format( 'An include file ( {$I ...} ) starts the %s section and may hold its uses clause; '
                + 'move the units by hand.', [ SectionNames[ Section ] ] ) ) );
        // A comment behind the keyword describes the section, so the clause goes below it
        var iEnd    := CommentsEndAfter( Info.AfterKeyword, Info.SectionEnd );
        if CommentGoesOn( Info.AfterKeyword, Info.SectionEnd, LineIndentOf( Info.SectionEnd ) ) then
          Exit( FailGoesOn( Section ) );
        var OwnLine := LineBreak + UTF8String( '  ' );
        var Added   := JoinEntries( Incoming[ Section ], OwnLine, Tail );
        if ( Tail <> '' ) and not EndsLine( iEnd ) then
          Exit( FailNoPlace( Section ) );
        EditList.Add( MakeEdit( iEnd + 1, iEnd,
            LineBreak + LineBreak + UTF8String( 'uses' ) + OwnLine + Added + UTF8String( ';' ) + Tail ) );
      end;
    end;

    // Sorted by offset, an insertion before a deletion at the same offset.
    EditList.Sort( TComparer<TUsesEdit>.Construct(
        function( const ALeft, ARight: TUsesEdit ): Integer
        begin
          Result    := ALeft.Offset - ARight.Offset;
          if Result = 0 then
            Result  := ALeft.DeleteCount - ARight.DeleteCount;
        end ) );
    for I := 1 to EditList.Count - 1 do
      if EditList[ I - 1 ].Offset + EditList[ I - 1 ].DeleteCount > EditList[ I ].Offset then
        Exit( Fail( 'The planned uses-clause edits overlap; nothing was changed.' ) );

    Edits           := EditList.ToArray;
    var sProblem    := UsesChangeProblem( Source, ApplyEdits( Source, Edits ), Changes );
    if sProblem <> '' then
      Exit( Fail( sProblem ) );
    Result          := True;
  finally
    EditList.Free;
    Incoming[ usInterface ].Free;
    Incoming[ usImplementation ].Free;
  end;
end;

class function TUsesClauseRefactorer.ApplyEdits( const Source: UTF8String; const Edits: TArray<TUsesEdit> ): UTF8String;
var
  Size, Done, Written: Integer;
begin
  Size              := Length( Source );
  for var Edit in Edits do
    Inc( Size, Length( Edit.Text ) - Edit.DeleteCount );
  SetLength( Result, Size );

  Done              := 0; // Bytes of Source consumed.
  Written           := 0; // Bytes of Result written.
  for var Edit in Edits do
  begin
    if Edit.Offset > Done then
    begin
      Move( Source[ Done + 1 ], Result[ Written + 1 ], Edit.Offset - Done );
      Inc( Written, Edit.Offset - Done );
    end;
    if Edit.Text <> '' then
    begin
      Move( Edit.Text[ 1 ], Result[ Written + 1 ], Length( Edit.Text ) );
      Inc( Written, Length( Edit.Text ) );
    end;
    Done            := Edit.Offset + Edit.DeleteCount;
  end;
  if Done < Length( Source ) then
    Move( Source[ Done + 1 ], Result[ Written + 1 ], Length( Source ) - Done );
end;

function TUsesClauseRefactorer.GenerateRefactoredSource( const Source: UTF8String;
  const Placements: TArray<TUnitPlacement>; out ErrorMessage: string ): UTF8String;
var
  Edits             : TArray<TUsesEdit>;
begin
  if PlanMoves( Source, Placements, Edits, ErrorMessage ) and ( Length( Edits ) > 0 ) then
    Result          := ApplyEdits( Source, Edits )
  else
    Result          := Source;
end;

function TUsesClauseRefactorer.GenerateRefactoredSource( const Source: UTF8String;
  const Placements: TArray<TUnitPlacement> ): UTF8String;
var
  Ignored           : string;
begin
  Result            := GenerateRefactoredSource( Source, Placements, Ignored );
end;

end.

