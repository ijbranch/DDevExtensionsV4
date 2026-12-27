{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit PathCompactorCore;

/// <summary>
/// Pure analysis core for the IDE Path Compactor: expands and normalises the
/// entries of the IDE's per-platform library path values, proposes
/// <c>$(NAME)</c> macro substitutions for repeated directory prefixes, and
/// reports duplicate, missing and undefined-macro entries.
/// </summary>
/// <remarks>
/// RTL-only by design — no ToolsAPI, no VCL and no registry access — so the
/// interesting logic is unit-testable by a standalone console executable, in
/// the same way as <c>ProjectGroupSorterCore</c>. The caller supplies the macro
/// table (see <see cref="TPathCompactorAnalysis.SetMacros"/>), which is what
/// keeps this unit free of the IDE.
///
/// The single most important rule in here is that saving is measured in
/// <b>stored</b> space, never expanded space. Candidates must be generated from
/// expanded ancestors so that a prefix can be matched across entries written in
/// different forms, but an entry already stored as <c>$(BDS)\...</c> has a
/// stored prefix only a few characters long, and re-expressing it under a new
/// variable would make it longer. Scoring in expanded space silently inverts
/// the feature.
/// </remarks>

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, FolderProbe;

type
  /// <summary>Identifies which Library-key value name a path operation targets.</summary>
  TLibraryPathType = (
    /// <summary>"Search Path" registry value (the Library Path).</summary>
    lptSearchPath,
    /// <summary>"Browsing Path" registry value.</summary>
    lptBrowsingPath,
    /// <summary>"Debug DCU Path" registry value.</summary>
    lptDebugDCUPath,
    /// <summary>"HPP Output Directory" registry value.</summary>
    lptHPPOutputDirectory,
    /// <summary>"Namespace Search Path" registry value: unit-scope prefixes, not folders.</summary>
    lptNamespacePrefixes,
    /// <summary>"Package DCP Output" registry value.</summary>
    lptPackageDCPOutput,
    /// <summary>"Package DPL Output" registry value.</summary>
    lptPackageDPLOutput,
    /// <summary>"Translated Debug Library Path" registry value.</summary>
    lptTranslatedDebugLibraryPath,
    /// <summary>"Translated Library Path" registry value.</summary>
    lptTranslatedLibraryPath,
    /// <summary>"Translated Resource Path" registry value.</summary>
    lptTranslatedResourcePath
    );

  /// <summary>Helper that exposes the registry value name and display name of a path-type value.</summary>
  TLibraryPathTypeHelper = record helper for TLibraryPathType
    /// <summary>Returns the registry value name corresponding to the path type.</summary>
    /// <returns>The registry value name, such as "Search Path".</returns>
    function ToRegistryValueName: string;
    /// <summary>Returns a user-facing display name for the path type.</summary>
    /// <returns>The display name, such as "Library Path".</returns>
    function ToDisplayName: string;
    /// <summary>Tells whether the value names one folder the compiler writes to, not a list it reads.</summary>
    /// <returns>True for Package DCP Output, Package DPL Output and HPP Output Directory.</returns>
    /// <remarks>Such a folder may not exist until the first build creates it, so it is never "missing".</remarks>
    function IsOutputFolder: Boolean;
  end;

  /// <summary>Raised when the compactor is asked to do something it must refuse.</summary>
  EPathCompactorError = class( Exception );

  /// <summary>Links one path entry to a candidate prefix it matches.</summary>
  TEntryMatch = record
    /// <summary>Index into the analysis's candidate array.</summary>
    CandidateIndex: Integer;
    /// <summary>Length of the RAW text in this entry that the candidate prefix replaces.</summary>
    StoredPrefixLen: Integer;
    /// <summary>Length of the candidate's expanded prefix (used for longest-prefix-wins).</summary>
    ExpandedPrefixLen: Integer;
  end;

  /// <summary>One entry from a semicolon-separated path value, with its analysis state.</summary>
  TPathEntry = record
    /// <summary>Exactly as stored in the registry, macros intact.</summary>
    Raw: string;
    /// <summary>Fully expanded and normalised: absolute, no trailing separator.</summary>
    Expanded: string;
    /// <summary>
    /// Cannot be judged here ( it reaches a build-time macro, or one known but without a value here ); never
    /// rewritten, never deduplicated.
    /// </summary>
    Opaque: Boolean;
    /// <summary>Directory present on disc. False also when existence cannot be determined.</summary>
    Exists: Boolean;
    /// <summary>The disc could not be asked ( a server that is off ), so the entry is not known to be missing.</summary>
    Unreachable: Boolean;
    /// <summary>An earlier entry in the same set expands to the same path.</summary>
    Duplicate: Boolean;
    /// <summary>References a macro that resolves nowhere at all — not deferred, simply dead.</summary>
    UndefinedMacro: Boolean;
    /// <summary>
    /// References a macro that does not resolve the same in both IDE bitnesses ( one list
    /// only, or different values ).  Reported and left as it is: the entry is live in the
    /// other IDE, so the fix is to define the variable the same in both lists.
    /// </summary>
    DivergentMacro: Boolean;
    /// <summary>Proposed replacement for Raw; empty means unchanged.</summary>
    NewRaw: string;
    /// <summary>Proposed for removal (duplicate or missing).</summary>
    Drop: Boolean;
    /// <summary>Candidate prefixes this entry matches, with their stored-space cost.</summary>
    Matches: TArray<TEntryMatch>;
  end;

  /// <summary>A candidate directory prefix that could be replaced by a $(NAME) macro.</summary>
  TVarCandidate = record
    /// <summary>Variable name without the surrounding <c>$(</c> and <c>)</c>.</summary>
    Name: string;
    /// <summary>Expanded prefix, no trailing separator.</summary>
    Prefix: string;
    /// <summary>Number of entries whose stored text can be written with it: they lie in Prefix or are it, and, for a new
    /// variable, name no other variable in the part it would replace.</summary>
    Occurrences: Integer;
    /// <summary>Number of entries rewritten with it as things are ticked now; a longer variable takes its entries first.
    /// </summary>
    UseCount: Integer;
    /// <summary>Characters those entries lose in STORED length.</summary>
    NetSaving: Integer;
    /// <summary>Selected for use by <see cref="TPathCompactorAnalysis.Analyse"/>.</summary>
    Accepted: Boolean;
    /// <summary>An IDE variable or built-in of this name already holds exactly this value.</summary>
    PreExisting: Boolean;
    /// <summary>
    /// An accepted variable the user has kept ticked. Only enabled variables are used in
    /// the rewritten entries; see <see cref="TPathCompactorAnalysis.SetVariableEnabled"/>.
    /// </summary>
    Enabled: Boolean;
  end;

  /// <summary>One platform/path-type registry value and its parsed entries.</summary>
  TPathSet = class( TObject )
  private
    /// <summary>Platform name the value belongs to (e.g. "Win64").</summary>
    FPlatformName: string;
    /// <summary>Path type the value belongs to.</summary>
    FPathType: TLibraryPathType;
    /// <summary>The value exactly as read from the registry.</summary>
    FOriginal: string;
    /// <summary>Parsed entries, in registry order.</summary>
    FEntries: TArray<TPathEntry>;
  public
    /// <summary>Creates the set and splits AValue on semicolons, discarding empty entries.</summary>
    /// <param name="APlatformName">The platform the value belongs to.</param>
    /// <param name="APathType">The path type of the value.</param>
    /// <param name="AValue">The semicolon-separated value as read from the registry.</param>
    constructor Create( const APlatformName: string; APathType: TLibraryPathType;
      const AValue: string );

    /// <summary>Rebuilds the semicolon-separated value from the entries, honouring NewRaw and Drop.</summary>
    /// <remarks>Joins with a plain <c>;</c> and never quotes — Delphi's native format uses no quotes.</remarks>
    /// <returns>The rebuilt semicolon-separated value.</returns>
    /// <exception cref="EPathCompactorError">The value does not split back into the entries kept, so a path would be lost.</exception>
    function BuildResult: string;
    /// <summary>Number of entries that survive into <see cref="BuildResult"/>.</summary>
    /// <returns>The number of entries not marked for removal.</returns>
    function KeptCount: Integer;
    /// <summary>Stored length of the value as it currently stands in the registry.</summary>
    /// <returns>The length of the original value in characters.</returns>
    function OriginalLength: Integer;
    /// <summary>Stored length of the value <see cref="BuildResult"/> would produce.</summary>
    /// <returns>The length of the rebuilt value in characters.</returns>
    function ResultLength: Integer;

    /// <summary>Platform name the value belongs to.</summary>
    property PlatformName: string read FPlatformName;
    /// <summary>Path type the value belongs to.</summary>
    property PathType: TLibraryPathType read FPathType;
    /// <summary>The value exactly as read from the registry.</summary>
    property Original: string read FOriginal;
    /// <summary>Parsed entries, in registry order.</summary>
    property Entries: TArray<TPathEntry> read FEntries write FEntries;
  end;

  /// <summary>
  /// Analyses a collection of path sets, proposes macro variables and rewrites
  /// the entries. Nothing here touches the registry — the caller reads the
  /// values in, and writes <see cref="TPathSet.BuildResult"/> back out.
  /// </summary>
  TPathCompactorAnalysis = class( TObject )
  private
    /// <summary>Owned path sets in the analysis scope.</summary>
    FSets: TObjectList<TPathSet>;
    /// <summary>Macro table (Name=Value), highest precedence first. Never modified.</summary>
    FMacros: TStringList;
    /// <summary>Names that must never be redefined (IDE built-ins and process environment).</summary>
    FReservedNames: TStringList;
    /// <summary>Candidate prefixes discovered by <see cref="GenerateCandidates"/>.</summary>
    FCandidates: TArray<TVarCandidate>;
    /// <summary>Indices into FCandidates, in acceptance order.</summary>
    FAccepted: TArray<Integer>;
    /// <summary>Maximum number of variables to propose.</summary>
    FMaxVariables: Integer;
    /// <summary>Minimum occurrences before a prefix is considered at all.</summary>
    FMinOccurrences: Integer;
    /// <summary>Minimum stored-space saving before a candidate is accepted.</summary>
    FMinNetSaving: Integer;
    /// <summary>When False, <c>$(Platform)</c> entries are treated as opaque.</summary>
    FBakePlatformMacro: Boolean;
    /// <summary>When True, duplicate entries are marked for removal.</summary>
    FRemoveDuplicates: Boolean;
    /// <summary>When True, entries whose directory is absent are marked for removal.</summary>
    FRemoveMissing: Boolean;
    /// <summary>When True, entries referencing a macro that resolves nowhere are marked for removal.</summary>
    FRemoveUndefinedMacros: Boolean;
    /// <summary>Macro names this IDE cannot resolve but the other IDE bitness can.</summary>
    FDivergentNames: TStringList;
    /// <summary>When False, existence is not probed (used by tests, which have no disc layout).</summary>
    FCheckExistence: Boolean;
    /// <summary>Macro names that may be reused as an existing variable; see SetReusableNames.</summary>
    FReusableNames: TStringList;
    /// <summary>True once SetReusableNames has been called: only the listed names are then reused.</summary>
    FRestrictReuse: Boolean;

    /// <summary>Expands, normalises and classifies every entry in every set.</summary>
    procedure ExpandEntries;
    /// <summary>Asks the disc for the folder of every entry it can judge, unless CheckExistence is False.</summary>
    procedure ProbeFolders;
    /// <summary>Flags entries whose expanded path repeats earlier in the SAME set.</summary>
    procedure DetectDuplicates;
    /// <summary>Tallies ancestor prefixes across the scope and builds the candidate array.</summary>
    procedure GenerateCandidates;
    /// <summary>Counts every ancestor folder of the entries that can be rewritten.</summary>
    /// <param name="ATally">Receives the number of entries, by prefix in lower case.</param>
    /// <param name="ACanonical">Receives each prefix as first written, by the same key.</param>
    procedure TallyPrefixes( ATally: TDictionary<string, Integer>; ACanonical: TDictionary<string, string> );
    /// <summary>Records, per entry, the candidates it can be written with and the stored text each would replace, and
    /// counts them per candidate.</summary>
    /// <remarks>A variable, new or already there, never replaces another: <c>$(BDS)\source</c> written as
    /// <c>$(SOURCE)</c> would no longer move with <c>$(BDS)</c>.</remarks>
    procedure MatchCandidates;
    /// <summary>Greedily accepts candidates by incremental stored-space saving.</summary>
    procedure SelectVariables;
    /// <summary>Gives up accepted variables that later, longer ones have made not worth having.</summary>
    procedure DropOvertakenVariables;
    /// <summary>Applies the accepted variables, longest expanded prefix first, and counts what each does.</summary>
    procedure RewriteEntries;
    /// <summary>Marks entries for removal according to the RemoveDuplicates/RemoveMissing flags.</summary>
    procedure ApplyHygiene;

    /// <summary>Stored length of AEntry's raw text once AAcceptedSet has been applied.</summary>
    /// <param name="AEntry">The entry to measure.</param>
    /// <param name="AAcceptedSet">Indices of the candidates taken as accepted.</param>
    /// <returns>
    /// The entry's stored length with its longest matching accepted prefix replaced by $(NAME); its raw length when it is opaque or matches none.
    /// </returns>
    function StoredLengthUnder( const AEntry: TPathEntry;
      const AAcceptedSet: TArray<Integer> ): Integer;
    /// <summary>Stored characters of every entry kept once AAcceptedSet has been applied.</summary>
    /// <param name="AAcceptedSet">Indices of the candidates taken as accepted.</param>
    /// <returns>The sum of <see cref="StoredLengthUnder"/>.</returns>
    function StoredTotalUnder( const AAcceptedSet: TArray<Integer> ): Integer;
    /// <summary>Stored characters saved across the scope by accepting each candidate next to those already accepted.
    /// </summary>
    /// <returns>The characters saved, by candidate index; 0 for one already accepted.</returns>
    /// <remarks>All of them in one pass over the entries: only the entries a candidate matches change with it, so a total
    /// for each candidate in turn took most of the analysis's time.</remarks>
    function IncrementalSavings: TArray<Integer>;
    /// <summary>Returns the length of the raw prefix of AEntry.Raw that expands to APrefix, or 0.</summary>
    /// <param name="AEntry">The entry whose raw text is examined.</param>
    /// <param name="APrefix">The expanded, normalised prefix.</param>
    /// <returns>The length of the shortest raw segment prefix that expands to APrefix, or 0 when none does.</returns>
    function StoredPrefixLengthFor( const AEntry: TPathEntry; const APrefix: string ): Integer;
    /// <summary>Chooses a unique, legal variable name for APrefix.</summary>
    /// <returns>A legal variable name not used in either IDE list, the environment or this analysis.</returns>
    /// <param name="APrefix">The expanded path prefix the variable will stand for.</param>
    function UniqueVariableName( const APrefix: string ): string;
    /// <summary>Returns the name of an existing macro whose value equals APrefix, or an empty string.</summary>
    /// <returns>The macro's name, or an empty string when none matches.</returns>
    /// <param name="APrefix">The expanded path prefix to find a macro for.</param>
    function ExistingMacroFor( const APrefix: string ): string;
    /// <summary>Tells whether the macro at AIndex may be written for APrefix: it has a plain name, is the value that
    /// name resolves to, resolves the same in both IDEs and in every session, and expands to APrefix.</summary>
    /// <param name="AIndex">Index into the macro table.</param>
    /// <param name="APrefix">The expanded path prefix.</param>
    /// <returns>True when $(NAME) can stand for APrefix.</returns>
    function MacroStandsFor( AIndex: Integer; const APrefix: string ): Boolean;
    /// <summary>Tells whether AName already means something, so a new variable must not take it.</summary>
    /// <param name="AName">The variable name.</param>
    /// <returns>True for a reserved name, a macro in the table or one only the other IDE defines.</returns>
    function IsNameInUse( const AName: string ): Boolean;
  protected
    /// <summary>Makes the probe that asks the disc for folders; virtual so a test can answer.</summary>
    /// <returns>A new probe, owned by the caller.</returns>
    function CreateProbe: TFolderProbe; virtual;
  public
    /// <summary>Creates an empty analysis with the documented defaults.</summary>
    constructor Create;
    /// <summary>Frees the owned path sets and string lists.</summary>
    destructor Destroy; override;

    /// <summary>Replaces the macro table. The supplied list is copied, never retained or modified.</summary>
    /// <param name="AMacros">The Name=Value macro table, highest precedence first.</param>
    procedure SetMacros( AMacros: TStrings );
    /// <summary>Replaces the reserved-name list (IDE built-ins plus the process environment).</summary>
    /// <param name="ANames">The names that must never be redefined.</param>
    procedure SetReservedNames( ANames: TStrings );
    /// <summary>
    /// Supplies the macro names that do not resolve the same in both IDE bitnesses ( defined
    /// in one list only, or in both with different values ). An entry using one of these is
    /// flagged <c>DivergentMacro</c> and made opaque: never removed, never counted as a
    /// duplicate and never rewritten, because this IDE's value says nothing about the other's.
    /// </summary>
    /// <param name="ANames">The macro names that resolve differently, or only, in one IDE bitness.</param>
    procedure SetDivergentNames( ANames: TStrings );
    /// <summary>
    /// Restricts which existing macros may be reused for a prefix. Without this call any
    /// macro in the table is reused. The dialog passes only names that resolve
    /// identically in BOTH IDE bitnesses and in every future session: the IDE built-ins,
    /// variables defined with the same value in both IDE lists, and persisted Windows
    /// variables. A variable only one IDE list defines, or one present only in this
    /// process's environment, would leave the rewritten entries dead elsewhere.
    /// </summary>
    /// <param name="ANames">The reusable names; copied, never retained.</param>
    procedure SetReusableNames( ANames: TStrings );
    /// <summary>
    /// Includes or excludes one accepted variable from the rewrite, and re-runs the
    /// rewrite so <see cref="TPathSet.BuildResult"/> never refers to a variable that
    /// will not be defined.
    /// </summary>
    /// <param name="AIndex">Index into <see cref="AcceptedVariables"/>.</param>
    /// <param name="AEnabled">True to use the variable, False to leave its entries as they were.</param>
    /// <exception cref="EPathCompactorError">AIndex is out of range.</exception>
    procedure SetVariableEnabled( AIndex: Integer; AEnabled: Boolean );
    /// <summary>Adds one platform/path-type value to the analysis scope.</summary>
    /// <exception cref="EPathCompactorError">
    /// Raised for <c>lptNamespacePrefixes</c>, which is a list of unit-scope
    /// prefixes rather than directories; compacting it would corrupt it.
    /// </exception>
    /// <param name="APlatformName">The platform the value belongs to.</param>
    /// <param name="APathType">The path type of the value.</param>
    /// <param name="AValue">The semicolon-separated value as read from the registry.</param>
    procedure AddPathSet( const APlatformName: string; APathType: TLibraryPathType;
      const AValue: string );

    /// <summary>Runs the full analysis: expand, detect, generate, select, rewrite, hygiene.</summary>
    procedure Analyse;

    /// <summary>Returns the accepted candidates, in acceptance order.</summary>
    /// <returns>Copies of the accepted candidates.</returns>
    function AcceptedVariables: TArray<TVarCandidate>;
    /// <summary>Total stored characters across every set before rewriting.</summary>
    /// <returns>The sum of every set's original length.</returns>
    function TotalStoredBefore: Integer;
    /// <summary>Total stored characters across every set after rewriting.</summary>
    /// <returns>The sum of every set's rebuilt length.</returns>
    function TotalStoredAfter: Integer;
    /// <summary>Number of entries flagged as duplicates across the whole scope.</summary>
    /// <returns>The number of duplicate entries.</returns>
    function DuplicateCount: Integer;
    /// <summary>Number of entries whose directory is absent across the whole scope.</summary>
    /// <returns>The number of entries whose directory is absent.</returns>
    function MissingCount: Integer;
    /// <summary>Number of entries whose directory could not be asked for ( a server that is off ).</summary>
    /// <returns>The number of such entries; none of them counts as missing or is removed as missing.</returns>
    function UnreachableCount: Integer;
    /// <summary>Number of entries referencing a macro that resolves nowhere.</summary>
    /// <returns>The number of entries with an undefined macro.</returns>
    function UndefinedMacroCount: Integer;
    /// <summary>Number of entries whose macro resolves only in the other IDE bitness.</summary>
    /// <returns>The number of entries with a divergent macro.</returns>
    function DivergentMacroCount: Integer;
    /// <summary>Number of entries currently marked for removal.</summary>
    /// <returns>The number of entries marked for removal.</returns>
    function DropCount: Integer;
    /// <summary>Returns a description of every entry currently marked for removal.</summary>
    /// <returns>One line per entry marked for removal.</returns>
    function DropSummary: TArray<string>;

    /// <summary>
    /// Re-tests every entry marked for removal and clears the mark on any that
    /// now passes, or whose folder can no longer be asked for. Call immediately before writing: a directory can appear
    /// between Analyse and Apply — a share reconnects, an install finishes —
    /// and nothing should be deleted on the strength of a stale probe. Only the disc is
    /// asked again: for the variables use <see cref="OutdatedBy"/>.
    /// </summary>
    /// <returns>The number of entries rescued (previously marked, now kept).</returns>
    function RevalidateDrops: Integer;

    /// <summary>
    /// Lists what this analysis relied on that the IDE's variables no longer give: entries that now resolve or are
    /// classified differently, and proposed variables whose name or value no longer stands. Call immediately before
    /// writing; anything listed means the analysis must be run again.
    /// </summary>
    /// <param name="ACurrent">A new, empty analysis given the macro lists as they are now; it is filled with this
    /// one's path sets.</param>
    /// <returns>One line for each entry or variable; empty when the analysis still holds.</returns>
    /// <exception cref="EPathCompactorError">ACurrent already has path sets.</exception>
    function OutdatedBy( ACurrent: TPathCompactorAnalysis ): TArray<string>;

    /// <summary>Owned path sets in the analysis scope.</summary>
    property Sets: TObjectList<TPathSet> read FSets;
    /// <summary>Every candidate considered, whether accepted or not.</summary>
    property Candidates: TArray<TVarCandidate> read FCandidates;

    /// <summary>Maximum number of variables to propose. Default 12.</summary>
    property MaxVariables: Integer read FMaxVariables write FMaxVariables;
    /// <summary>Minimum occurrences before a prefix is considered. Default 2.</summary>
    property MinOccurrences: Integer read FMinOccurrences write FMinOccurrences;
    /// <summary>Minimum stored-space saving before acceptance. Default 40.</summary>
    property MinNetSaving: Integer read FMinNetSaving write FMinNetSaving;
    /// <summary>When False (the default), <c>$(Platform)</c> entries are opaque.</summary>
    property BakePlatformMacro: Boolean read FBakePlatformMacro write FBakePlatformMacro;
    /// <summary>Remove duplicate entries. Default False — detection is always on, removal is opt-in.</summary>
    property RemoveDuplicates: Boolean read FRemoveDuplicates write FRemoveDuplicates;
    /// <summary>Remove entries whose directory is absent. Default False.</summary>
    property RemoveMissing: Boolean read FRemoveMissing write FRemoveMissing;
    /// <summary>
    /// Remove entries referencing a macro that resolves nowhere. Default False.
    /// Never removes a <c>DivergentMacro</c> entry, which is live in the other IDE.
    /// </summary>
    property RemoveUndefinedMacros: Boolean read FRemoveUndefinedMacros
      write FRemoveUndefinedMacros;
    /// <summary>Probe the file system for entry existence. Default True; tests set False.</summary>
    property CheckExistence: Boolean read FCheckExistence write FCheckExistence;
  end;

/// <summary>
/// Expands <c>$(NAME)</c> macros in APath using AMacros (Name=Value,
/// case-insensitive). An unknown macro is left intact and terminates the pass
/// ( <c>IDEUtils.ExpandDirMacros</c> has kept an unknown macro too since 3.26.41 ).
/// Cycles are broken by AMaxDepth.
/// </summary>
/// <param name="APath">The text to expand.</param>
/// <param name="AMacros">Name=Value macro table; nil leaves APath unchanged.</param>
/// <param name="AMaxDepth">The most substitutions to make, over all passes.</param>
/// <returns>APath with the known macros expanded.</returns>
function ExpandLibraryMacros( const APath: string; AMacros: TStrings;
  AMaxDepth: Integer = 16 ): string;

/// <summary>Returns APath with <c>..</c> resolved and any trailing separator removed.</summary>
/// <remarks>A bare drive root such as <c>D:\</c> keeps its separator.  A path that is not absolute, a drive alone
/// ( <c>D:</c> ) included, or that still has a macro in it only loses the separator: Windows would resolve it against
/// this process's current directory, which has nothing to do with it.</remarks>
/// <param name="APath">The expanded path.</param>
/// <returns>The normalised path.</returns>
function NormalisePath( const APath: string ): string;

/// <summary>What two path entries are compared by to decide they are duplicates: the expanded path normalised, as
/// the Path Compactor marks duplicates, compared with <c>SameText</c>; while a macro is left unexpanded, the raw
/// text ( the same text resolves the same way ).</summary>
/// <remarks>One rule for the Path Compactor and the Path Sorter ( 2026-12-15: the Sorter compared the raw text, so
/// <c>$(BDS)\source</c> and the same folder written out were not duplicates there, but were in the Compactor ).
/// The Compactor is more careful in one point: it never counts, or removes, an entry whose macro is left unexpanded,
/// while the Sorter marks two such entries with the same text.</remarks>
/// <param name="ARaw">The entry as stored.</param>
/// <param name="AExpanded">The entry with every macro the caller can resolve expanded.</param>
/// <returns>The key: equal keys ( case ignored ) are duplicates.</returns>
function PathIdentity( const ARaw, AExpanded: string ): string;

/// <summary>True when the disc can tell whether an entry's folder is missing.  Both tools ask here, so one never marks
/// what the other calls sound.</summary>
/// <param name="APathType">The path type of the value the entry is in.</param>
/// <param name="AExpanded">The entry with every macro the caller can resolve expanded.</param>
/// <returns>False for a namespace prefix, an output folder ( the first build makes it ), an entry with a macro left in
/// it, and a relative one ( the project being built decides where it is ).</returns>
function IsCheckableFolder( APathType: TLibraryPathType; const AExpanded: string ): Boolean;

/// <summary>True when an entry refers to one of the macros in a list.</summary>
/// <param name="ARaw">The entry as stored.</param>
/// <param name="ANames">The macro names; case is ignored when the list ignores it.</param>
/// <returns>True when one of its <c>$(NAME)</c> references is listed.</returns>
function UsesAnyMacro( const ARaw: string; ANames: TStrings ): Boolean;

/// <summary>True when APath equals APrefix or continues it at a directory-separator boundary.</summary>
/// <param name="APath">The path to test.</param>
/// <param name="APrefix">The directory prefix.</param>
/// <returns>True when APath starts with APrefix at a segment boundary.</returns>
function StartsWithSegment( const APath, APrefix: string ): Boolean;

/// <summary>True when ASegment is a platform name or a build configuration name.</summary>
/// <param name="ASegment">One path segment.</param>
/// <returns>True for a platform or configuration name.</returns>
function IsPlatformOrConfigToken( const ASegment: string ): Boolean;

/// <summary>
/// True when ASegment is a structural folder name that says nothing about
/// <i>which</i> library a path belongs to — <c>packages</c>, <c>lib</c>,
/// <c>src</c> and the like. Skipped when folding a parent in to break a name
/// collision, so <c>...\tms.vcl.uipack\packages\d13</c> widens to
/// <c>TMS_VCL_UIPACK_D13</c> rather than the useless <c>PACKAGES_D13</c>.
/// </summary>
/// <param name="ASegment">One path segment.</param>
/// <returns>True for a structural folder name.</returns>
function IsNoiseSegment( const ASegment: string ): Boolean;

/// <summary>
/// True when AName is a common word that would be a poor choice for a
/// machine-wide environment variable — <c>SRC</c>, <c>COMMON</c>, <c>CODE</c>
/// and similar. Such a name is harmless inside the IDE's own variable list but
/// collides readily once every process on the machine inherits it.
/// </summary>
/// <param name="AName">A candidate variable name.</param>
/// <returns>True for a common word.</returns>
function IsGenericVariableName( const AName: string ): Boolean;

/// <summary>
/// True when a form's class is the IDE's Options dialog, which holds its own copy of the library path.  A title is no
/// sign of it: the main window's names the active unit, and <c>MyOptions</c> blocked Apply.
/// </summary>
/// <param name="AClassName">The form's class name.</param>
/// <returns>True for the Options dialog.</returns>
function IsIdeOptionsDialogClass( const AClassName: string ): Boolean;

/// <summary>
/// True when ASegment is nothing but digits and separators — a version folder
/// such as <c>37.0</c>, <c>13</c> or <c>8.0.2</c>. Such a segment names nothing
/// on its own and must not become a variable name.
/// </summary>
/// <param name="ASegment">One path segment.</param>
/// <returns>True when the segment is only digits and separators.</returns>
function IsVersionLikeSegment( const ASegment: string ): Boolean;

/// <summary>
/// Derives a candidate variable name from APrefix's trailing segment, widening
/// to earlier segments while the trailing one is a platform token, a config
/// token or a bare version number — so <c>...\Dcp\Win32</c> yields
/// <c>DCP_WIN32</c> rather than <c>WIN32</c>, and <c>...\Florence\37.0</c>
/// does not yield <c>V37_0</c>.
/// </summary>
/// <param name="AExtraSegments">
/// Additional parent segments to fold in beyond the automatic widening. Used to
/// resolve a collision with a meaningful name rather than a <c>_2</c> suffix.
/// </param>
/// <param name="AMaxLength">Longest name to emit; widened names are allowed to run longer.</param>
/// <param name="APrefix">The expanded directory prefix.</param>
/// <returns>An upper-case variable name; PATH when APrefix has no segments.</returns>
function DeriveVariableName( const APrefix: string; AExtraSegments: Integer = 0;
  AMaxLength: Integer = 0 ): string;

/// <summary>Splits a semicolon-separated path value, trimming entries and discarding empty ones.</summary>
/// <param name="AList">Receives the entries.</param>
/// <param name="AValue">The semicolon-separated value.</param>
procedure SplitPathValue( AList: TStrings; const AValue: string );

/// <summary>Returns the name of every <c>$(NAME)</c> in AText, read as <c>DirMacros</c> reads them.</summary>
/// <param name="AText">The text to search.</param>
/// <returns>The names without $( and ), upper-cased, in order; a <c>$(</c> that is not closed has none.</returns>
function MacroNames( const AText: string ): TArray<string>;

/// <summary>True for a macro only a build gives a value: <c>Platform</c>, <c>Config</c> and <c>LangDir</c>.</summary>
/// <param name="AName">The macro name, case ignored.</param>
/// <returns>True for one of the three.</returns>
function IsBuildTimeMacro( const AName: string ): Boolean;

const
  /// <summary>In a list of known names: any name may be defined, because a file that defines some could not be read.  No
  /// macro is then called undefined.</summary>
  cAnyMacroName     = '*';

/// <summary>
/// Returns the macros of one path entry that nothing defines: those left once AMacros has expanded it, without the
/// build-time ones and those AKnownNames lists, which exist but have no value here.
/// </summary>
/// <param name="AEntry">The entry as stored.</param>
/// <param name="AMacros">Name=Value macro table.</param>
/// <param name="AKnownNames">Names the IDE or Windows defines, whether or not AMacros has a value for them; none is
/// undefined when it holds <see cref="cAnyMacroName"/>.</param>
/// <returns>The undefined names, upper-cased, in order.</returns>
function UndefinedMacroNames( const AEntry: string; AMacros, AKnownNames: TStrings ): TArray<string>;

/// <summary>Tells whether a text refers to a variable, as <c>$(NAME)</c> or as Windows' <c>%NAME%</c>.</summary>
/// <param name="AUpperText">The text to search, already upper-cased: it can be megabytes, searched once a name.</param>
/// <param name="AName">The variable name, case ignored.</param>
/// <returns>True when either form is found.</returns>
function RefersToVariable( const AUpperText, AName: string ): Boolean;

/// <summary>Tells whether any of several texts refers to a variable.  An undo asks it before it deletes a variable it
/// created: a path value that could not be put back still needs its variables.</summary>
/// <param name="ATexts">The texts, in any case.</param>
/// <param name="AName">The variable name, case ignored.</param>
/// <returns>True when one of them refers to it; False for no texts.</returns>
function AnyRefersToVariable( const ATexts: TArray<string>; const AName: string ): Boolean;

/// <summary>The part of Remove Unused's search report that names the files that could not be read.</summary>
/// <param name="AFiles">The files.</param>
/// <returns>A paragraph with one file a line, starting with a blank line; '' for no files.</returns>
function UnreadFilesText( const AFiles: TArray<string> ): string;

/// <summary>
/// Makes each entry of a semicolon-separated folder list absolute against BaseDir by name, never by setting the
/// process's current directory, which every thread of the IDE shares.  Absolute entries are kept and empty ones
/// dropped.
/// </summary>
/// <param name="DirList">The folders, separated by semicolons.</param>
/// <param name="BaseDir">
/// The folder a relative entry is taken from, and whose drive a root-relative <c>\x</c> takes; empty to take the
/// current directory.
/// </param>
/// <returns>The absolute folders, separated by semicolons.</returns>
function AbsoluteDirList( const DirList, BaseDir: string ): string;

/// <summary>
/// Looks for a file in each folder of a list, in order.  Unlike <c>FileSearch</c> it never looks in the current
/// directory first: put that folder in the list where it belongs.
/// </summary>
/// <param name="FileName">
/// The file name, which may carry a relative folder.  A rooted name is only checked, a root-relative <c>\x</c> on
/// BaseDir's drive.
/// </param>
/// <param name="DirList">Absolute folders, separated by semicolons.</param>
/// <param name="BaseDir">The folder whose drive a root-relative name takes; empty for the current drive.</param>
/// <returns>The full name of the first match, or an empty string when there is none.</returns>
function FindFileInDirs( const FileName, DirList, BaseDir: string ): string;

/// <summary>Drops the folders that are not there from a list, asking for each once.  For a list that is searched for many
/// names in turn: a server that does not answer costs seconds at every question.</summary>
/// <param name="DirList">Absolute folders, separated by semicolons.</param>
/// <returns>The folders that exist, in the same order.</returns>
function ExistingDirs( const DirList: string ): string;

implementation

uses
  System.IOUtils, System.StrUtils, DirMacros;

const
  /// <summary>Registry value names, indexed by TLibraryPathType.</summary>
  PathTypeRegistryNames: array[ TLibraryPathType ] of string = (
    'Search Path',
    'Browsing Path',
    'Debug DCU Path',
    'HPP Output Directory',
    'Namespace Search Path',
    'Package DCP Output',
    'Package DPL Output',
    'Translated Debug Library Path',
    'Translated Library Path',
    'Translated Resource Path'
    );

  /// <summary>User-facing display names, indexed by TLibraryPathType.</summary>
  PathTypeDisplayNames: array[ TLibraryPathType ] of string = (
    'Library Path',
    'Browsing Path',
    'Debug DCU Path',
    'HPP Output Directory',
    'Namespace Prefixes',
    'Package DCP Output',
    'Package DPL Output',
    'Translated Debug Library Path',
    'Translated Library Path',
    'Translated Resource Path'
    );

  /// <summary>Platform names that must never become a variable name on their own.</summary>
  PlatformTokens    : array[ 0..12 ] of string = (
    'Win32', 'Win64', 'Win64x', 'WinArm64EC', 'Android32', 'Android64',
    'iOSDevice32', 'iOSDevice64', 'iOSSimARM64', 'iOSSimulator',
    'Linux64', 'OSX64', 'OSXARM64'
    );

  /// <summary>Build configuration names that must never become a variable name on their own.</summary>
  ConfigTokens      : array[ 0..1 ] of string = ( 'Debug', 'Release' );

  /// <summary>Structural folder names that identify no particular library.</summary>
  NoiseSegments     : array[ 0..13 ] of string = (
    'packages', 'package', 'lib', 'libs', 'bin', 'src', 'source', 'sources',
    'build', 'out', 'output', 'dcu', 'obj', 'units'
    );

  /// <summary>Names too common to be safe as machine-wide environment variables.</summary>
  GenericNames      : array[ 0..21 ] of string = (
    'SRC', 'SOURCE', 'SOURCES', 'LIB', 'LIBS', 'BIN', 'DATA', 'COMMON', 'CODE',
    'DOC', 'DOCS', 'INCLUDE', 'TEMP', 'TMP', 'HOME', 'ROOT', 'DEV', 'TEST',
    'TESTS', 'BUILD', 'OUT', 'OUTPUT'
    );

  /// <summary>Shortest prefix worth replacing with a macro.</summary>
  MinPrefixLength   = 8;

  /// <summary>Longest generated variable name.</summary>
  MaxVariableNameLength = 16;

  /// <summary>Longest name allowed once segments have been folded in to break a collision.</summary>
  MaxWidenedNameLength = 28;

  /// <summary>How many parent segments may be folded in before falling back to a numeric suffix.</summary>
  MaxWidenSteps     = 3;

  { TLibraryPathTypeHelper }

function TLibraryPathTypeHelper.ToRegistryValueName: string;
begin
  Result            := PathTypeRegistryNames[ Self ];
end;

function TLibraryPathTypeHelper.ToDisplayName: string;
begin
  Result            := PathTypeDisplayNames[ Self ];
end;

function TLibraryPathTypeHelper.IsOutputFolder: Boolean;
begin
  Result            := Self in [ lptHPPOutputDirectory, lptPackageDCPOutput, lptPackageDPLOutput ];
end;

{ Unit-level helpers }

function ExpandLibraryMacros( const APath: string; AMacros: TStrings;
  AMaxDepth: Integer ): string;
begin
  Result            := APath;
  if AMacros = nil then
    Exit;

  // A pass replaces the known macros; a value that names another macro is expanded by the next pass.  An unknown
  // macro is left intact, so the caller can see it.  AMaxDepth caps the substitutions over all passes, so a macro
  // that names itself twice ( A=$(A)$(A) ) grows the text by at most AMaxDepth values, not doubling it every pass.
  var Remaining     := AMaxDepth;
  while ( Remaining > 0 ) and ( Pos( '$(', Result ) > 0 ) do
  begin
    var Expanded    := ExpandDirMacroText( Result,
      function( const AName: string; out AValue: string ): Boolean
      begin
        Result      := False;
        if Remaining <= 0 then
          Exit;
        var Index   := AMacros.IndexOfName( AName );
        if Index < 0 then
          Exit;
        AValue      := AMacros.ValueFromIndex[ Index ];
        Dec( Remaining );
        Result      := True;
      end );
    if Expanded = Result then
      Exit;
    Result          := Expanded;
  end;
end;

/// <summary>True for a drive-absolute (<c>C:\x</c>) or UNC (<c>\\server\share</c>) path.</summary>
/// <param name="APath">An expanded path.</param>
/// <returns>False for a relative or root-relative (<c>\x</c>) path, and for a drive alone (<c>C:</c>).</returns>
function IsAbsolutePath( const APath: string ): Boolean;
begin
  var Path          := Trim( APath );
  Result            := ( ( Length( Path ) >= 3 ) and CharInSet( Path[ 1 ], [ 'A'..'Z', 'a'..'z' ] ) and ( Path[ 2 ] = ':' ) and
    CharInSet( Path[ 3 ], [ '\', '/' ] ) ) or StartsText( '\\', Path );
end;

function NormalisePath( const APath: string ): string;
begin
  Result            := Trim( APath );
  if Result = '' then
    Exit;

  // A path still carrying a macro cannot be made absolute; leave it alone.
  if Pos( '$(', Result ) > 0 then
    Exit;

  // GetFullPath would take the current directory for the rest of a relative one, and for the folder "D:" stands for
  if IsAbsolutePath( Result ) then
    try
      Result        := TPath.GetFullPath( Result );
    except
      // Malformed ( or too long ) paths are left as they were rather than aborting the analysis.  Never
      // EArgumentException, the parent of the first: it would hide an index of ours that is out of range.
      on EInOutArgumentException do ;
      on EInOutError do ;
    end;

  // Strip a trailing separator, but never from a bare drive root such as "D:\".
  if ( Length( Result ) > 3 ) and ( Result[ Length( Result ) ] = PathDelim ) then
    SetLength( Result, Length( Result ) - 1 );
end;

function PathIdentity( const ARaw, AExpanded: string ): string;
begin
  if Pos( '$(', AExpanded ) > 0 then
    Result          := Trim( ARaw )
  else
    Result          := NormalisePath( AExpanded );
end;

function StartsWithSegment( const APath, APrefix: string ): Boolean;
begin
  Result            := False;
  if ( APrefix = '' ) or ( Length( APath ) < Length( APrefix ) ) then
    Exit;

  if not SameText( Copy( APath, 1, Length( APrefix ) ), APrefix ) then
    Exit;

  Result            := ( Length( APath ) = Length( APrefix ) ) or
    ( APath[ Length( APrefix ) + 1 ] = PathDelim );
end;

function IsPlatformOrConfigToken( const ASegment: string ): Boolean;
var
  I                 : Integer;
begin
  Result            := True;
  for I := Low( PlatformTokens ) to High( PlatformTokens ) do
    if SameText( ASegment, PlatformTokens[ I ] ) then
      Exit;
  for I := Low( ConfigTokens ) to High( ConfigTokens ) do
    if SameText( ASegment, ConfigTokens[ I ] ) then
      Exit;
  Result            := False;
end;

function IsVersionLikeSegment( const ASegment: string ): Boolean;
var
  I                 : Integer;
  HasDigit          : Boolean;
begin
  Result            := False;
  HasDigit          := False;
  if ASegment = '' then
    Exit;

  for I := 1 to Length( ASegment ) do
  begin
    if CharInSet( ASegment[ I ], [ '0'..'9' ] ) then
      HasDigit      := True
    else if not CharInSet( ASegment[ I ], [ '.', '-', '_', ' ' ] ) then
      Exit;
  end;

  Result            := HasDigit;
end;

function IsNoiseSegment( const ASegment: string ): Boolean;
var
  I                 : Integer;
begin
  Result            := True;
  for I := Low( NoiseSegments ) to High( NoiseSegments ) do
    if SameText( ASegment, NoiseSegments[ I ] ) then
      Exit;
  Result            := False;
end;

function IsIdeOptionsDialogClass( const AClassName: string ): Boolean;
begin
  Result            := SameText( AClassName, 'TDefaultEnvironmentDialog' );
end;

function IsGenericVariableName( const AName: string ): Boolean;
var
  I                 : Integer;
begin
  Result            := True;
  for I := Low( GenericNames ) to High( GenericNames ) do
    if SameText( AName, GenericNames[ I ] ) then
      Exit;
  Result            := False;
end;

function DeriveVariableName( const APrefix: string; AExtraSegments: Integer;
  AMaxLength: Integer ): string;
var
  Segments          : TArray<string>;
  Chosen            : TArray<Integer>;
  Last, First, Next, I, J, Limit: Integer;
  Raw               : string;
  Ch                : Char;
begin
  Segments          := APrefix.Split( [ PathDelim ] );

  Last              := High( Segments );
  while ( Last > 0 ) and ( Segments[ Last ] = '' ) do
    Dec( Last );
  if Last < 0 then
    Exit( 'PATH' );

  // Widen while the trailing segment names nothing on its own: a platform or
  // config token ("...\Dcp\Win32" -> DCP_WIN32, not WIN32) or a bare version
  // folder ("...\Florence\37.0" -> FLORENCE_37_0, not V37_0).
  First             := Last;
  while ( First > 0 ) and
    ( IsPlatformOrConfigToken( Segments[ First ] ) or
    IsVersionLikeSegment( Segments[ First ] ) ) do
    Dec( First );

  // Everything from First to Last is part of the base name: the trailing
  // segment plus any token/version segments the loop above reached past.
  SetLength( Chosen, 0 );
  for I := First to Last do
  begin
    SetLength( Chosen, Length( Chosen ) + 1 );
    Chosen[ High( Chosen ) ] := I;
  end;

  // Fold in further parents on request, to break a collision with a name that
  // actually distinguishes the two paths instead of a bare _2 - skipping any
  // parent that names nothing. "37.0" folded in to break a clash on "source"
  // gives V37_0_SOURCE, no better than the suffix it replaced; "packages"
  // folded in gives PACKAGES_D13, which identifies no library at all. Reach
  // past both to a segment that actually names something.
  Next              := First;
  for I := 1 to AExtraSegments do
  begin
    if Next <= 1 then
      Break;
    Dec( Next );
    while ( Next > 1 ) and
      ( IsPlatformOrConfigToken( Segments[ Next ] ) or
      IsVersionLikeSegment( Segments[ Next ] ) or
      IsNoiseSegment( Segments[ Next ] ) ) do
      Dec( Next );

    // Prepend it, keeping path order.
    SetLength( Chosen, Length( Chosen ) + 1 );
    for J := High( Chosen ) downto 1 do
      Chosen[ J ]   := Chosen[ J - 1 ];
    Chosen[ 0 ]     := Next;
  end;

  Raw               := '';
  for J := Low( Chosen ) to High( Chosen ) do
  begin
    if Raw <> '' then
      Raw           := Raw + '_';
    Raw             := Raw + Segments[ Chosen[ J ] ];
  end;

  Result            := '';
  for J := 1 to Length( Raw ) do
  begin
    Ch              := Raw[ J ];
    if CharInSet( Ch, [ 'A'..'Z', 'a'..'z', '0'..'9' ] ) then
      Result        := Result + UpCase( Ch )
    else
      Result        := Result + '_';
  end;

  // A name must start with a letter to be a legal macro identifier.
  if ( Result = '' ) or not CharInSet( Result[ 1 ], [ 'A'..'Z' ] ) then
    Result          := 'V' + Result;

  Limit             := AMaxLength;
  if Limit <= 0 then
    if AExtraSegments > 0 then
      Limit         := MaxWidenedNameLength
    else
      Limit         := MaxVariableNameLength;

  if Length( Result ) > Limit then
    SetLength( Result, Limit );

  // Never end on a separator left behind by truncation.
  while ( Result <> '' ) and ( Result[ Length( Result ) ] = '_' ) do
    SetLength( Result, Length( Result ) - 1 );
end;

procedure SplitPathValue( AList: TStrings; const AValue: string );
var
  Parts             : TArray<string>;
  I                 : Integer;
  Item              : string;
begin
  AList.Clear;
  Parts             := AValue.Split( [ ';' ] );
  for I := Low( Parts ) to High( Parts ) do
  begin
    // The IDE stores paths unquoted, but tolerate quotes on the read side.
    Item            := Trim( Parts[ I ] ).DeQuotedString( '"' );
    Item            := Trim( Item );
    if Item <> '' then
      AList.Add( Item );
  end;
end;

function MacroNames( const AText: string ): TArray<string>;
begin
  var Names         : TArray<string> := nil;
  ExpandDirMacroText( AText,
    function( const AName: string; out AValue: string ): Boolean
    begin
      Names         := Names + [ AName ];
      Result        := False; // only collecting: the text is left as it is
    end );
  Result            := Names;
end;

function IsBuildTimeMacro( const AName: string ): Boolean;
begin
  Result            := MatchText( AName, [ 'PLATFORM', 'CONFIG', 'LANGDIR' ] );
end;

/// <summary>Tells whether a macro left in an expanded entry exists all the same, so the entry is not dead.</summary>
/// <param name="AName">The macro name.</param>
/// <param name="AMacros">Name=Value macro table; a name in it was left by the depth cap.</param>
/// <param name="AKnownNames">Names the IDE or Windows defines, or <c>cAnyMacroName</c>.</param>
/// <returns>True for a build-time or a known macro, and for a name the scanner cut short at a bracket
/// ( <c>$(ProgramFiles(x86))</c> ), which says nothing about the variable meant.</returns>
function IsLiveMacro( const AName: string; AMacros, AKnownNames: TStrings ): Boolean;
begin
  Result            := IsBuildTimeMacro( AName ) or ( AKnownNames.IndexOf( AName ) >= 0 ) or
    ( AKnownNames.IndexOf( cAnyMacroName ) >= 0 ) or ( AMacros.IndexOfName( AName ) >= 0 ) or ( Pos( '(', AName ) > 0 );
end;

function UndefinedMacroNames( const AEntry: string; AMacros, AKnownNames: TStrings ): TArray<string>;
begin
  Result            := nil;
  for var Name in MacroNames( ExpandLibraryMacros( AEntry, AMacros ) ) do
    if not IsLiveMacro( Name, AMacros, AKnownNames ) then
      Result        := Result + [ Name ];
end;

function AnyRefersToVariable( const ATexts: TArray<string>; const AName: string ): Boolean;
begin
  Result            := False;
  for var Text in ATexts do
    if RefersToVariable( AnsiUpperCase( Text ), AName ) then
      Exit( True );
end;

function UnreadFilesText( const AFiles: TArray<string> ): string;
begin
  Result            := '';
  if AFiles = nil then
    Exit;
  Result            := #13#10#13#10 + 'COULD NOT BE READ, so a variable used only there would stop resolving:';
  for var FileName in AFiles do
    Result          := Result + #13#10 + '    ' + FileName;
end;

function RefersToVariable( const AUpperText, AName: string ): Boolean;
begin
  var UpperName     := AnsiUpperCase( AName );
  Result            := ( Pos( '$(' + UpperName + ')', AUpperText ) > 0 ) or ( Pos( '%' + UpperName + '%', AUpperText ) > 0 );
end;

function IsCheckableFolder( APathType: TLibraryPathType; const AExpanded: string ): Boolean;
begin
  Result            := ( APathType <> lptNamespacePrefixes ) and not APathType.IsOutputFolder and
    ( Pos( '$(', AExpanded ) = 0 ) and IsAbsolutePath( AExpanded );
end;

function UsesAnyMacro( const ARaw: string; ANames: TStrings ): Boolean;
begin
  for var Name in MacroNames( ARaw ) do
    if ANames.IndexOf( Name ) >= 0 then
      Exit( True );
  Result            := False;
end;

{ TPathSet }

constructor TPathSet.Create( const APlatformName: string; APathType: TLibraryPathType;
  const AValue: string );
var
  List              : TStringList;
  I                 : Integer;
begin
  inherited Create;
  FPlatformName     := APlatformName;
  FPathType         := APathType;
  FOriginal         := AValue;

  List              := TStringList.Create;
  try
    SplitPathValue( List, AValue );
    SetLength( FEntries, List.Count );
    for I := 0 to List.Count - 1 do
      FEntries[ I ].Raw := List[ I ];
  finally
    List.Free;
  end;
end;

function TPathSet.BuildResult: string;
begin
  var Changed       := False;
  var Kept          : TArray<string> := nil;
  for var Entry in FEntries do
  begin
    var Item        := Entry.Raw;
    if Entry.NewRaw <> '' then
      Item          := Entry.NewRaw;
    Changed         := Changed or Entry.Drop or ( Item <> Entry.Raw );
    if not Entry.Drop then
      Kept          := Kept + [ Item ];
  end;
  // Nothing dropped or rewritten: the stored value is kept as it is, so a set that differs only in the
  // splitter's tidying ( spaces, empty entries ) is neither rewritten nor backed up.
  if not Changed then
    Exit( FOriginal );
  Result            := string.Join( ';', Kept );

  // Losing a library path silently is the worst failure this feature has, so the value is read back the way the
  // next reader will: every entry kept must come out of it, whole and in its place.
  var Read          := TStringList.Create;
  try
    SplitPathValue( Read, Result );
    var Same        := Read.Count = Length( Kept );
    for var I := 0 to High( Kept ) do
      Same          := Same and ( Read[ I ] = Kept[ I ] );
    if not Same then
      raise EPathCompactorError.CreateFmt( 'The rebuilt value of %s / %s does not hold the %d paths it should.',
        [ FPlatformName, FPathType.ToDisplayName, Length( Kept ) ] );
  finally
    Read.Free;
  end;
end;

function TPathSet.KeptCount: Integer;
var
  I                 : Integer;
begin
  Result            := 0;
  for I := Low( FEntries ) to High( FEntries ) do
    if not FEntries[ I ].Drop then
      Inc( Result );
end;

function TPathSet.OriginalLength: Integer;
begin
  Result            := Length( FOriginal );
end;

function TPathSet.ResultLength: Integer;
begin
  Result            := Length( BuildResult );
end;

{ TPathCompactorAnalysis }

constructor TPathCompactorAnalysis.Create;
begin
  inherited Create;
  FSets             := TObjectList<TPathSet>.Create( True );

  FMacros           := TStringList.Create;
  FMacros.CaseSensitive := False;
  FMacros.NameValueSeparator := '=';

  FReservedNames    := TStringList.Create;
  FReservedNames.CaseSensitive := False;
  FReservedNames.Duplicates := dupIgnore;
  FReservedNames.Sorted := True;

  FDivergentNames   := TStringList.Create;
  FDivergentNames.CaseSensitive := False;
  FDivergentNames.Duplicates := dupIgnore;
  FDivergentNames.Sorted := True;

  FReusableNames    := TStringList.Create;
  FReusableNames.CaseSensitive := False;
  FReusableNames.Duplicates := dupIgnore;
  FReusableNames.Sorted := True;
  FRestrictReuse    := False;

  FMaxVariables     := 12;
  FMinOccurrences   := 2;
  FMinNetSaving     := 40;
  FBakePlatformMacro := False;
  FRemoveDuplicates := False;
  FRemoveMissing    := False;
  FRemoveUndefinedMacros := False;
  FCheckExistence   := True;
end;

destructor TPathCompactorAnalysis.Destroy;
begin
  FReusableNames.Free;
  FDivergentNames.Free;
  FReservedNames.Free;
  FMacros.Free;
  FSets.Free;
  inherited Destroy;
end;

procedure TPathCompactorAnalysis.SetMacros( AMacros: TStrings );
begin
  FMacros.Clear;
  if AMacros <> nil then
    FMacros.Assign( AMacros );
  FMacros.CaseSensitive := False;
  FMacros.NameValueSeparator := '=';
end;

procedure TPathCompactorAnalysis.SetReservedNames( ANames: TStrings );
var
  I                 : Integer;
begin
  FReservedNames.Clear;
  if ANames = nil then
    Exit;
  for I := 0 to ANames.Count - 1 do
    if Trim( ANames[ I ] ) <> '' then
      FReservedNames.Add( Trim( ANames[ I ] ) );
end;

procedure TPathCompactorAnalysis.SetDivergentNames( ANames: TStrings );
var
  I                 : Integer;
begin
  FDivergentNames.Clear;
  if ANames = nil then
    Exit;
  for I := 0 to ANames.Count - 1 do
    if Trim( ANames[ I ] ) <> '' then
      FDivergentNames.Add( Trim( ANames[ I ] ) );
end;

procedure TPathCompactorAnalysis.SetReusableNames( ANames: TStrings );
begin
  FReusableNames.Clear;
  FRestrictReuse    := True;
  if ( ANames = nil ) then
    Exit;
  for var I := 0 to ANames.Count - 1 do
    if ( Trim( ANames[ I ] ) <> '' ) then
      FReusableNames.Add( Trim( ANames[ I ] ) );
end;

procedure TPathCompactorAnalysis.SetVariableEnabled( AIndex: Integer; AEnabled: Boolean );
begin
  if ( AIndex < Low( FAccepted ) ) or ( AIndex > High( FAccepted ) ) then
    raise EPathCompactorError.CreateFmt( 'No accepted variable has index %d.', [ AIndex ] );
  FCandidates[ FAccepted[ AIndex ] ].Enabled := AEnabled;
  RewriteEntries;
end;

procedure TPathCompactorAnalysis.AddPathSet( const APlatformName: string;
  APathType: TLibraryPathType; const AValue: string );
begin
  // Enforced here rather than only in the dialog: the dialog is not the only
  // caller, and a stale or hand-edited configuration must not reach the
  // compactor with a value that is a unit-scope prefix list, not directories.
  if APathType = lptNamespacePrefixes then
    raise EPathCompactorError.Create(
      'Namespace Prefixes is a list of unit-scope prefixes, not directories, ' +
      'and must never be compacted.' );

  FSets.Add( TPathSet.Create( APlatformName, APathType, AValue ) );
end;

function TPathCompactorAnalysis.CreateProbe: TFolderProbe;
begin
  Result            := TFolderProbe.Create;
end;

procedure TPathCompactorAnalysis.ExpandEntries;
var
  SetIndex, I       : Integer;
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
  Expanded          : string;
begin
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    PathSet         := FSets[ SetIndex ];
    Entries         := PathSet.Entries;

    for I := Low( Entries ) to High( Entries ) do
    begin
      Entries[ I ].Exists := False;
      Entries[ I ].Unreachable := False;
      // $(Config) and $(LangDir) are always deferred to build time; $(Platform)
      // is too unless the caller has explicitly asked for it to be baked.
      // $(LangDir) is resolved per translation language and appears only in the
      // three Translated* path types — it is genuinely deferred, not undefined,
      // and must not be reported as a dead macro reference.
      Entries[ I ].Opaque :=
        ContainsText( Entries[ I ].Raw, '$(Config)' ) or
        ContainsText( Entries[ I ].Raw, '$(LangDir)' ) or
        ( not FBakePlatformMacro and ContainsText( Entries[ I ].Raw, '$(Platform)' ) );

      // A macro the other IDE bitness defines differently ( or only it defines ) cannot be
      // judged with this IDE's value: two entries that are duplicates here may be different
      // folders there, and a rewrite would bake this IDE's folder into both.  Such an entry
      // is left exactly as it is ( review 2026-12-10, High #4 ).
      if not Entries[ I ].Opaque and UsesAnyMacro( Entries[ I ].Raw, FDivergentNames ) then
      begin
        Entries[ I ].Opaque := True;
        Entries[ I ].UndefinedMacro := False;
        Entries[ I ].DivergentMacro := True;
        Entries[ I ].Expanded := Trim( Entries[ I ].Raw );
        Continue;
      end;

      Expanded      := ExpandLibraryMacros( Entries[ I ].Raw, FMacros );

      // A relative entry resolves against the directory of whatever is being built,
      // not against anything known here. Resolving it against this process's current
      // directory would make it look missing, a duplicate of an unrelated entry, or a
      // candidate for rewriting into an absolute path - so it is left exactly as it is.
      if ( Pos( '$(', Expanded ) = 0 ) and not IsAbsolutePath( Expanded ) then
      begin
        Entries[ I ].Opaque := True;
        Entries[ I ].UndefinedMacro := False;
        Entries[ I ].DivergentMacro := False;
        Entries[ I ].Expanded := Trim( Expanded );
        Continue;
      end;

      // A macro that resolves nowhere is not "deferred", it simply does not
      // exist — but it still cannot be rewritten, so it is opaque as well. The
      // build-time macros handled above are already opaque and are deliberately
      // never counted here, or every Translated* entry would be a false report.
      Entries[ I ].UndefinedMacro := False;
      Entries[ I ].DivergentMacro := False;

      if ( Pos( '$(', Expanded ) > 0 ) and not Entries[ I ].Opaque then
      begin
        // Every macro left is looked at, not only the first: a variable's value can bring in a
        // build-time one.  A macro the OTHER IDE bitness defines still resolves there, so the entry
        // is live and must never be removed — the fix for it is to define the variable in both
        // lists.  One that is known but has no value here says nothing either.
        var HasLive := False;
        for var Name in MacroNames( Expanded ) do
          HasLive   := HasLive or IsLiveMacro( Name, FMacros, FReservedNames );
        if UsesAnyMacro( Expanded, FDivergentNames ) then
          Entries[ I ].DivergentMacro := True
        else if not HasLive then
          Entries[ I ].UndefinedMacro := True;
        Entries[ I ].Opaque := True;
      end;

      Entries[ I ].Expanded := NormalisePath( Expanded );
    end;

    PathSet.Entries := Entries;
  end;
end;

procedure TPathCompactorAnalysis.ProbeFolders;
begin
  if not FCheckExistence then
    Exit;
  // One probe for every set: a folder in several of them, and a server that is off, are asked for once
  var Probe         := CreateProbe;
  try
    for var PathSet in FSets do
    begin
      var Entries   := PathSet.Entries;
      for var I := 0 to High( Entries ) do
        if not Entries[ I ].Opaque and IsCheckableFolder( PathSet.PathType, Entries[ I ].Expanded ) then
        begin
          var State := Probe.State( Entries[ I ].Expanded );
          Entries[ I ].Exists := State = fsExists;
          Entries[ I ].Unreachable := State = fsUnreachable;
        end;
      PathSet.Entries := Entries;
    end;
  finally
    Probe.Free;
  end;
end;

procedure TPathCompactorAnalysis.DetectDuplicates;
var
  SetIndex, I       : Integer;
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
  Seen              : TStringList;
begin
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    PathSet         := FSets[ SetIndex ];
    Entries         := PathSet.Entries;

    Seen            := TStringList.Create;
    try
      Seen.CaseSensitive := False;
      Seen.Duplicates := dupIgnore;
      Seen.Sorted   := True;

      for I := Low( Entries ) to High( Entries ) do
      begin
        Entries[ I ].Duplicate := False;
        // Opaque entries are never deduplicated — two $(Config) entries may
        // resolve to different directories at build time.
        if Entries[ I ].Opaque or ( Entries[ I ].Expanded = '' ) then
          Continue;

        if Seen.IndexOf( Entries[ I ].Expanded ) >= 0 then
          Entries[ I ].Duplicate := True
        else
          Seen.Add( Entries[ I ].Expanded );
      end;
    finally
      Seen.Free;
    end;

    PathSet.Entries := Entries;
  end;
end;

function TPathCompactorAnalysis.StoredPrefixLengthFor( const AEntry: TPathEntry;
  const APrefix: string ): Integer;
var
  Segments          : TArray<string>;
  I                 : Integer;
  Trial             : string;
begin
  Result            := 0;
  if APrefix = '' then
    Exit;

  // Find the shortest RAW prefix of the entry that expands to APrefix. For an
  // entry stored as "$(BDS)\source" that is 6 characters, not 46 — which is
  // exactly why saving must be scored here and not in expanded space.
  // Joined by position, so the empty segments that open a UNC path ( \\server\share ) keep their separators.
  Segments          := AEntry.Raw.Split( [ PathDelim ] );
  Trial             := '';
  for I := Low( Segments ) to High( Segments ) do
  begin
    if I = Low( Segments ) then
      Trial         := Segments[ I ]
    else
      Trial         := Trial + PathDelim + Segments[ I ];

    if SameText( NormalisePath( ExpandLibraryMacros( Trial, FMacros ) ), APrefix ) then
      Exit( Length( Trial ) );
  end;
end;

procedure TPathCompactorAnalysis.TallyPrefixes( ATally: TDictionary<string, Integer>;
  ACanonical: TDictionary<string, string> );
begin
  // Ancestors only: a prefix equal to the entry itself saves nothing worth a
  // variable, and walking segments gives boundary alignment for free.
  for var PathSet in FSets do
    for var Entry in PathSet.Entries do
    begin
      // A dropped entry is not going to be written, so it neither votes for a
      // candidate nor contributes to its saving.
      if Entry.Opaque or Entry.Drop or ( Entry.Expanded = '' ) then
        Continue;

      // Joined by position, so a UNC path keeps its leading \\ ( "", "", server, share, ... ).
      var Segments  := Entry.Expanded.Split( [ PathDelim ] );
      var Prefix    := '';
      for var J := 0 to High( Segments ) - 1 do
      begin
        if J = 0 then
          Prefix    := Segments[ J ]
        else
          Prefix    := Prefix + PathDelim + Segments[ J ];

        if Length( Prefix ) < MinPrefixLength then
          Continue;
        // A bare drive root is never worth a variable, nor is a bare server ( \\server ) or a device or
        // long-path prefix ( \\?\C:, \\.\C: ): a UNC prefix starts at \\server\share.
        if ( Length( Prefix ) <= 3 ) or ( Pos( PathDelim, Prefix ) = 0 ) then
          Continue;
        if Prefix.StartsWith( '\\' ) and ( ( J < 3 ) or
          ( ( Prefix.StartsWith( '\\?\' ) or Prefix.StartsWith( '\\.\' ) ) and ( J < 4 ) ) ) then
          Continue;

        // Tally case-insensitively, but remember the first casing seen so the
        // proposed variable value reads the way the user wrote it.
        var Key     := Prefix.ToLower;
        var Count   : Integer;
        if ATally.TryGetValue( Key, Count ) then
          ATally[ Key ] := Count + 1
        else
        begin
          ATally.Add( Key, 1 );
          ACanonical.Add( Key, Prefix );
        end;
      end;
    end;
end;

procedure TPathCompactorAnalysis.GenerateCandidates;
begin
  FCandidates       := nil;
  FAccepted         := nil;

  var Tally         := TDictionary<string, Integer>.Create;
  var Canonical     := TDictionary<string, string>.Create;
  try
    TallyPrefixes( Tally, Canonical );
    for var Pair in Tally do
    begin
      if Pair.Value < FMinOccurrences then
        Continue;

      var Candidate := Default( TVarCandidate );
      Candidate.Prefix := Canonical[ Pair.Key ];
      Candidate.Occurrences := Pair.Value;

      // Reuse an existing macro of the same value where one exists, rather than
      // defining a redundant new variable; this is where the real wins are.
      Candidate.Name := ExistingMacroFor( Candidate.Prefix );
      Candidate.PreExisting := Candidate.Name <> '';
      // Provisional name only. The final, collision-free name is assigned at
      // acceptance time (see SelectVariables) so that the highest-value
      // candidate gets the clean name rather than whichever one happened to
      // be generated first — otherwise the 499-use prefix ends up as
      // $(SOURCE_4) while a 50-use one takes $(SOURCE).
      if not Candidate.PreExisting then
        Candidate.Name := DeriveVariableName( Candidate.Prefix );

      FCandidates   := FCandidates + [ Candidate ];
    end;
  finally
    Canonical.Free;
    Tally.Free;
  end;

  MatchCandidates;
end;

procedure TPathCompactorAnalysis.MatchCandidates;
begin
  // The tally counted every entry below a prefix, also those that cannot be written with its variable
  for var K := 0 to High( FCandidates ) do
    FCandidates[ K ].Occurrences := 0;

  // Doing it once keeps the selection loop cheap.
  for var PathSet in FSets do
  begin
    var Entries     := PathSet.Entries;
    for var I := 0 to High( Entries ) do
    begin
      Entries[ I ].Matches := nil;
      if Entries[ I ].Opaque or Entries[ I ].Drop or ( Entries[ I ].Expanded = '' ) then
        Continue;
      for var K := 0 to High( FCandidates ) do
        if StartsWithSegment( Entries[ I ].Expanded, FCandidates[ K ].Prefix ) then
        begin
          var Match : TEntryMatch;
          Match.CandidateIndex := K;
          Match.StoredPrefixLen := StoredPrefixLengthFor( Entries[ I ], FCandidates[ K ].Prefix );
          Match.ExpandedPrefixLen := Length( FCandidates[ K ].Prefix );
          // Another variable in the place of $(BDS)\... would no longer move with BDS; BDS itself is already there, and
          // counts as a use of it
          var Replaced := Copy( Entries[ I ].Raw, 1, Match.StoredPrefixLen );
          if ( Replaced <> '' ) and ( ( Pos( '$(', Replaced ) = 0 ) or
            ( FCandidates[ K ].PreExisting and SameText( Replaced, '$(' + FCandidates[ K ].Name + ')' ) ) ) then
          begin
            Entries[ I ].Matches := Entries[ I ].Matches + [ Match ];
            Inc( FCandidates[ K ].Occurrences );
          end;
        end;
    end;
    PathSet.Entries := Entries;
  end;
end;

function TPathCompactorAnalysis.StoredLengthUnder( const AEntry: TPathEntry;
  const AAcceptedSet: TArray<Integer> ): Integer;
var
  I, J, BestMatch   : Integer;
begin
  Result            := Length( AEntry.Raw );
  if AEntry.Opaque then
    Exit;

  // Longest accepted expanded prefix wins, so $(GITLAKTHIRD) is not pre-empted
  // by $(GITLAK).
  BestMatch         := -1;
  for I := Low( AEntry.Matches ) to High( AEntry.Matches ) do
    for J := Low( AAcceptedSet ) to High( AAcceptedSet ) do
      if AEntry.Matches[ I ].CandidateIndex = AAcceptedSet[ J ] then
      begin
        if ( BestMatch < 0 ) or
          ( AEntry.Matches[ I ].ExpandedPrefixLen >
          AEntry.Matches[ BestMatch ].ExpandedPrefixLen ) then
          BestMatch := I;
        Break;
      end;

  if BestMatch < 0 then
    Exit;

  Result            := Length( AEntry.Raw ) - AEntry.Matches[ BestMatch ].StoredPrefixLen +
    Length( FCandidates[ AEntry.Matches[ BestMatch ].CandidateIndex ].Name ) + 3;
end;

function TPathCompactorAnalysis.StoredTotalUnder( const AAcceptedSet: TArray<Integer> ): Integer;
begin
  Result            := 0;
  for var PathSet in FSets do
    for var Entry in PathSet.Entries do
      if not Entry.Drop then
        Inc( Result, StoredLengthUnder( Entry, AAcceptedSet ) );
end;

function TPathCompactorAnalysis.IncrementalSavings: TArray<Integer>;
begin
  Result            := nil;
  SetLength( Result, Length( FCandidates ) );
  for var PathSet in FSets do
  begin
    var Entries     := PathSet.Entries;
    for var I := 0 to High( Entries ) do
    begin
      if Entries[ I ].Opaque or Entries[ I ].Drop then
        Continue;
      // The longest accepted prefix has the entry now; only a longer one would take it over
      var Taken     := 0;
      for var Match in Entries[ I ].Matches do
        if FCandidates[ Match.CandidateIndex ].Accepted and ( Match.ExpandedPrefixLen > Taken ) then
          Taken     := Match.ExpandedPrefixLen;
      var LengthNow := StoredLengthUnder( Entries[ I ], FAccepted );
      for var Match in Entries[ I ].Matches do
        if Match.ExpandedPrefixLen > Taken then
          Inc( Result[ Match.CandidateIndex ], LengthNow - ( Length( Entries[ I ].Raw ) - Match.StoredPrefixLen +
            Length( FCandidates[ Match.CandidateIndex ].Name ) + 3 ) );
    end;
  end;
end;

procedure TPathCompactorAnalysis.DropOvertakenVariables;
begin
  // Each variable was worth its place when it was taken.  Longer ones taken later may have left it a few entries, or
  // none, and it would be defined all the same.  The least useful goes first: what it leaves can make another worth more.
  while Length( FAccepted ) > 0 do
  begin
    var Total       := StoredTotalUnder( FAccepted );
    var Least       := -1;
    var LeastLoss   := FMinNetSaving;
    for var I := 0 to High( FAccepted ) do
    begin
      var Without   := Copy( FAccepted );
      Delete( Without, I, 1 );
      var Loss      := StoredTotalUnder( Without ) - Total;
      if Loss < LeastLoss then
      begin
        Least       := I;
        LeastLoss   := Loss;
      end;
    end;
    if Least < 0 then
      Exit;
    FCandidates[ FAccepted[ Least ] ].Accepted := False;
    FCandidates[ FAccepted[ Least ] ].Enabled := False;
    Delete( FAccepted, Least, 1 );
  end;
end;

procedure TPathCompactorAnalysis.SelectVariables;
var
  Best, BestGain    : Integer;
begin
  while Length( FAccepted ) < FMaxVariables do
  begin
    Best            := -1;
    BestGain        := 0;

    // Re-score after every acceptance: prefixes nest, so a static ranking is
    // wrong the moment the first candidate is taken.
    var Gains       := IncrementalSavings;
    for var I := 0 to High( Gains ) do
      if ( FCandidates[ I ].Occurrences >= FMinOccurrences ) and ( Gains[ I ] > BestGain ) then
      begin
        BestGain    := Gains[ I ];
        Best        := I;
      end;

    if ( Best < 0 ) or ( BestGain < FMinNetSaving ) then
      Break;

    // Assign the final name now, in descending order of value, so the most
    // valuable prefix gets the unsuffixed name and only genuine collisions
    // between ACCEPTED variables ever pick up a _2/_3 suffix.
    if not FCandidates[ Best ].PreExisting then
      FCandidates[ Best ].Name := UniqueVariableName( FCandidates[ Best ].Prefix );

    FCandidates[ Best ].Accepted := True;
    FCandidates[ Best ].Enabled := True;
    FAccepted       := FAccepted + [ Best ];
  end;
end;

procedure TPathCompactorAnalysis.RewriteEntries;
var
  SetIndex, I       : Integer;
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
  J, K, BestMatch   : Integer;
begin
  for I := Low( FCandidates ) to High( FCandidates ) do
  begin
    FCandidates[ I ].UseCount := 0;
    FCandidates[ I ].NetSaving := 0;
  end;

  for SetIndex := 0 to FSets.Count - 1 do
  begin
    PathSet         := FSets[ SetIndex ];
    Entries         := PathSet.Entries;

    for I := Low( Entries ) to High( Entries ) do
    begin
      Entries[ I ].NewRaw := '';
      if Entries[ I ].Opaque or Entries[ I ].Drop then
        Continue;

      BestMatch     := -1;
      for J := Low( Entries[ I ].Matches ) to High( Entries[ I ].Matches ) do
        for K := Low( FAccepted ) to High( FAccepted ) do
          if ( Entries[ I ].Matches[ J ].CandidateIndex = FAccepted[ K ] ) and FCandidates[ FAccepted[ K ] ].Enabled then
          begin
            if ( BestMatch < 0 ) or
              ( Entries[ I ].Matches[ J ].ExpandedPrefixLen >
              Entries[ I ].Matches[ BestMatch ].ExpandedPrefixLen ) then
              BestMatch := J;
            Break;
          end;

      if BestMatch < 0 then
        Continue;

      var Index     := Entries[ I ].Matches[ BestMatch ].CandidateIndex;
      var Rest      := Copy( Entries[ I ].Raw, Entries[ I ].Matches[ BestMatch ].StoredPrefixLen + 1, MaxInt );

      // Rewrite from the RAW text, replacing the raw prefix that maps to the
      // accepted expanded prefix. Rewriting from the expanded path instead
      // would lengthen every entry that was already stored as a macro.
      var NewRaw    := '$(' + FCandidates[ Index ].Name + ')' + Rest;

      // Never emit a change that makes the stored string longer, or one that names another folder.
      if ( Length( NewRaw ) >= Length( Entries[ I ].Raw ) ) or
        not SameText( NormalisePath( ExpandLibraryMacros( FCandidates[ Index ].Prefix + Rest, FMacros ) ),
        Entries[ I ].Expanded ) then
        Continue;

      Entries[ I ].NewRaw := NewRaw;
      Inc( FCandidates[ Index ].UseCount );
      Inc( FCandidates[ Index ].NetSaving, Length( Entries[ I ].Raw ) - Length( NewRaw ) );
    end;

    PathSet.Entries := Entries;
  end;
end;

procedure TPathCompactorAnalysis.ApplyHygiene;
var
  SetIndex, I       : Integer;
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
begin
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    PathSet         := FSets[ SetIndex ];
    Entries         := PathSet.Entries;

    for I := Low( Entries ) to High( Entries ) do
    begin
      Entries[ I ].Drop := False;

      // An output folder is one value the compiler writes to: nothing is ever removed
      // from it, or the setting would be written back empty.  A folder not created yet
      // is normal ( review 2026-12-10, paths M2 ), and a dead macro there is a setting
      // to correct, not to blank.
      if PathSet.PathType.IsOutputFolder then
        Continue;

      // A dead macro reference is removable even though it is opaque — there is
      // nothing behind it to preserve. A DIVERGENT one never is.
      if FRemoveUndefinedMacros and Entries[ I ].UndefinedMacro then
      begin
        Entries[ I ].Drop := True;
        Continue;
      end;

      if Entries[ I ].Opaque then
        Continue;

      if FRemoveDuplicates and Entries[ I ].Duplicate then
        Entries[ I ].Drop := True;

      // One whose server did not answer is not known to be missing
      if FRemoveMissing and FCheckExistence and not Entries[ I ].Exists and not Entries[ I ].Unreachable then
        Entries[ I ].Drop := True;
    end;

    PathSet.Entries := Entries;
  end;
end;

function TPathCompactorAnalysis.MacroStandsFor( AIndex: Integer; const APrefix: string ): Boolean;
begin
  var Name          := FMacros.Names[ AIndex ];
  // The macro scanner ends a name at the first bracket, so $(ProgramFiles(x86)) cannot be written.
  if not IsValidIdent( Name ) then
    Exit( False );
  // Only the first of a name's values is the one it resolves to: an IDE override hides a process variable.
  if FMacros.IndexOfName( Name ) <> AIndex then
    Exit( False );
  // Only a macro that resolves the same in both IDEs and in every session may be
  // reused; anything else would leave the rewritten entries dead somewhere.
  if ( FDivergentNames.IndexOf( Name ) >= 0 ) or ( FRestrictReuse and ( FReusableNames.IndexOf( Name ) < 0 ) ) then
    Exit( False );

  // Compare fully expanded, so "InterBase=$(BDS)\InterBase2020" is matched
  // by its resolved value rather than its literal text.
  var Value         := NormalisePath( ExpandLibraryMacros( FMacros.ValueFromIndex[ AIndex ], FMacros ) );
  Result            := ( Value <> '' ) and SameText( Value, APrefix );
end;

function TPathCompactorAnalysis.ExistingMacroFor( const APrefix: string ): string;
begin
  for var I := 0 to FMacros.Count - 1 do
    if MacroStandsFor( I, APrefix ) then
      Exit( FMacros.Names[ I ] );
  Result            := '';
end;

function TPathCompactorAnalysis.IsNameInUse( const AName: string ): Boolean;
begin
  // Never shadow an IDE built-in or a process environment variable: the IDE's own expander consults the
  // process environment first, so shadowing one would break path resolution well beyond this feature.
  // Nor an existing IDE variable holding a different value.  Nor a variable only the OTHER IDE bitness
  // defines: the new variable is written to both lists, and would replace that IDE's value.
  Result            := ( FReservedNames.IndexOf( AName ) >= 0 ) or ( FMacros.IndexOfName( AName ) >= 0 ) or
    ( FDivergentNames.IndexOf( AName ) >= 0 );
end;

function TPathCompactorAnalysis.UniqueVariableName( const APrefix: string ): string;

  function NameIsTaken( const AName: string ): Boolean;
  begin
    if IsNameInUse( AName ) then
      Exit( True );
    // Only ALREADY-ACCEPTED variables can genuinely collide. Testing every
    // candidate would compare against provisional names — including this
    // candidate's own — so every name would pick up a needless _2 suffix.
    for var Index in FAccepted do
      if SameText( FCandidates[ Index ].Name, AName ) then
        Exit( True );
    Result          := False;
  end;

begin
  // Prefer a name that distinguishes the path: fold in another parent segment
  // before resorting to a numeric suffix, so two libraries that both end in
  // "...\Delphi 13 Florence\37.0" get their own names rather than X and X_2.
  for var Widen := 0 to MaxWidenSteps do
  begin
    Result          := DeriveVariableName( APrefix, Widen );
    if not NameIsTaken( Result ) then
      Exit;
  end;

  var Base          := Result;
  var Suffix        := 1;
  repeat
    Inc( Suffix );
    Result          := Base + '_' + IntToStr( Suffix );
  until not NameIsTaken( Result );
end;

procedure TPathCompactorAnalysis.Analyse;
begin
  ExpandEntries;
  ProbeFolders;
  DetectDuplicates;

  // Hygiene BEFORE candidate selection. An entry that is about to be removed
  // must not vote for a variable: doing so can define a variable whose every
  // user then disappears, and it overstates the saving by counting characters
  // that were never going to be written.
  ApplyHygiene;

  GenerateCandidates;
  SelectVariables;
  DropOvertakenVariables;
  RewriteEntries;
end;

function TPathCompactorAnalysis.AcceptedVariables: TArray<TVarCandidate>;
var
  I                 : Integer;
begin
  SetLength( Result, Length( FAccepted ) );
  for I := Low( FAccepted ) to High( FAccepted ) do
    Result[ I ]     := FCandidates[ FAccepted[ I ] ];
end;

function TPathCompactorAnalysis.TotalStoredBefore: Integer;
var
  I                 : Integer;
begin
  Result            := 0;
  for I := 0 to FSets.Count - 1 do
    Inc( Result, FSets[ I ].OriginalLength );
end;

function TPathCompactorAnalysis.TotalStoredAfter: Integer;
var
  I                 : Integer;
begin
  Result            := 0;
  for I := 0 to FSets.Count - 1 do
    Inc( Result, FSets[ I ].ResultLength );
end;

function TPathCompactorAnalysis.DuplicateCount: Integer;
var
  SetIndex, I       : Integer;
  Entries           : TArray<TPathEntry>;
begin
  Result            := 0;
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    Entries         := FSets[ SetIndex ].Entries;
    for I := Low( Entries ) to High( Entries ) do
      if Entries[ I ].Duplicate then
        Inc( Result );
  end;
end;

function TPathCompactorAnalysis.MissingCount: Integer;
var
  SetIndex, I       : Integer;
  Entries           : TArray<TPathEntry>;
begin
  Result            := 0;
  if not FCheckExistence then
    Exit;

  for SetIndex := 0 to FSets.Count - 1 do
  begin
    // An output folder not created yet is normal, not "missing" ( see ApplyHygiene ).
    if FSets[ SetIndex ].PathType.IsOutputFolder then
      Continue;
    Entries         := FSets[ SetIndex ].Entries;
    for I := Low( Entries ) to High( Entries ) do
      if not Entries[ I ].Opaque and not Entries[ I ].Exists and not Entries[ I ].Unreachable then
        Inc( Result );
  end;
end;

function TPathCompactorAnalysis.UnreachableCount: Integer;
begin
  Result            := 0;
  for var PathSet in FSets do
    for var Entry in PathSet.Entries do
      if Entry.Unreachable then
        Inc( Result );
end;

function TPathCompactorAnalysis.RevalidateDrops: Integer;
var
  SetIndex, I       : Integer;
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
begin
  Result            := 0;
  if not FCheckExistence then
    Exit;

  var Probe         := CreateProbe; // a new one: the analysis's answers are what is being checked
  try
    for SetIndex := 0 to FSets.Count - 1 do
    begin
      PathSet         := FSets[ SetIndex ];
      Entries         := PathSet.Entries;

      for I := Low( Entries ) to High( Entries ) do
      begin
        // A duplicate cannot stop being a duplicate, and a macro defined since the analysis
        // makes the whole analysis out of date ( OutdatedBy ), so only the disc is asked again.
        if not Entries[ I ].Drop or Entries[ I ].UndefinedMacro or Entries[ I ].Duplicate then
          Continue;

        // Re-probe the file system: a share may have reconnected, or an
        // installer finished, since the analysis ran.
        var State     := Probe.State( Entries[ I ].Expanded );
        if State = fsMissing then
          Continue;
        Entries[ I ].Drop := False;
        Entries[ I ].Exists := State = fsExists;
        Entries[ I ].Unreachable := State = fsUnreachable;
        Inc( Result );
      end;

      PathSet.Entries := Entries;
    end;
  finally
    Probe.Free;
  end;
end;

function TPathCompactorAnalysis.OutdatedBy( ACurrent: TPathCompactorAnalysis ): TArray<string>;
begin
  Result            := nil;
  if ACurrent.Sets.Count > 0 then
    raise EPathCompactorError.Create( 'OutdatedBy needs an analysis without path sets.' );

  // The disc is RevalidateDrops' business: only what the variables decide is compared.
  ACurrent.CheckExistence := False;
  ACurrent.BakePlatformMacro := FBakePlatformMacro;
  for var PathSet in FSets do
    ACurrent.AddPathSet( PathSet.PlatformName, PathSet.PathType, PathSet.Original );
  ACurrent.ExpandEntries;

  for var SetIndex := 0 to FSets.Count - 1 do
  begin
    var Mine        := FSets[ SetIndex ].Entries;
    var Theirs      := ACurrent.Sets[ SetIndex ].Entries;
    for var I := 0 to High( Mine ) do
      if ( Mine[ I ].Expanded <> Theirs[ I ].Expanded ) or ( Mine[ I ].Opaque <> Theirs[ I ].Opaque ) or
        ( Mine[ I ].UndefinedMacro <> Theirs[ I ].UndefinedMacro ) or
        ( Mine[ I ].DivergentMacro <> Theirs[ I ].DivergentMacro ) then
        Result      := Result + [ Format( '%s / %s  %s', [ FSets[ SetIndex ].PlatformName,
          FSets[ SetIndex ].PathType.ToDisplayName, Mine[ I ].Raw ] ) ];
  end;

  for var Variable in AcceptedVariables do
  begin
    if not Variable.Enabled then
      Continue; // unticked: nothing is written with it
    var Stands      := not ACurrent.IsNameInUse( Variable.Name );
    if Variable.PreExisting then
    begin
      var Index     := ACurrent.FMacros.IndexOfName( Variable.Name );
      Stands        := ( Index >= 0 ) and ACurrent.MacroStandsFor( Index, Variable.Prefix );
    end;
    if not Stands then
      Result        := Result + [ Format( '$(%s)  =  %s', [ Variable.Name, Variable.Prefix ] ) ];
  end;
end;

function TPathCompactorAnalysis.DropCount: Integer;
var
  SetIndex, I       : Integer;
  Entries           : TArray<TPathEntry>;
begin
  Result            := 0;
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    Entries         := FSets[ SetIndex ].Entries;
    for I := Low( Entries ) to High( Entries ) do
      if Entries[ I ].Drop then
        Inc( Result );
  end;
end;

function TPathCompactorAnalysis.DropSummary: TArray<string>;
var
  SetIndex, I       : Integer;
  PathSet           : TPathSet;
  Entries           : TArray<TPathEntry>;
  Reason            : string;
begin
  SetLength( Result, 0 );
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    PathSet         := FSets[ SetIndex ];
    Entries         := PathSet.Entries;
    for I := Low( Entries ) to High( Entries ) do
    begin
      if not Entries[ I ].Drop then
        Continue;

      if Entries[ I ].UndefinedMacro then
        Reason      := 'undefined macro'
      else if Entries[ I ].Duplicate then
        Reason      := 'duplicate'
      else
        Reason      := 'directory missing';

      SetLength( Result, Length( Result ) + 1 );
      Result[ High( Result ) ] := Format( '%s / %s  [%s]  %s',
        [ PathSet.PlatformName, PathSet.PathType.ToDisplayName, Reason, Entries[ I ].Raw ] );
    end;
  end;
end;

function TPathCompactorAnalysis.DivergentMacroCount: Integer;
var
  SetIndex, I       : Integer;
  Entries           : TArray<TPathEntry>;
begin
  Result            := 0;
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    Entries         := FSets[ SetIndex ].Entries;
    for I := Low( Entries ) to High( Entries ) do
      if Entries[ I ].DivergentMacro then
        Inc( Result );
  end;
end;

function TPathCompactorAnalysis.UndefinedMacroCount: Integer;
var
  SetIndex, I       : Integer;
  Entries           : TArray<TPathEntry>;
begin
  Result            := 0;
  for SetIndex := 0 to FSets.Count - 1 do
  begin
    Entries         := FSets[ SetIndex ].Entries;
    for I := Low( Entries ) to High( Entries ) do
      if Entries[ I ].UndefinedMacro then
        Inc( Result );
  end;
end;

/// <summary>
/// True for a name with a drive, a UNC share or a leading separator ( <c>\</c> or <c>/</c> ).  Unlike
/// <c>IsAbsolutePath</c>, a root-relative <c>\x</c> counts: joined to a base folder it would be wrong.
/// </summary>
/// <param name="Path">The name.</param>
/// <returns>True when Path is not to be joined to a base folder.</returns>
function IsRootedSearchName( const Path: string ): Boolean;
begin
  Result            := ( ExtractFileDrive( Path ) <> '' ) or Path.StartsWith( '\' ) or Path.StartsWith( '/' );
end;

/// <summary>
/// Path made independent of the current directory: a relative name is joined to BaseDir, and a root-relative
/// <c>\x</c> takes BaseDir's drive or UNC share, as it did when the current directory was BaseDir.
/// </summary>
/// <param name="Path">The name.</param>
/// <param name="BaseDir">The folder to resolve against; empty to leave Path as it is.</param>
/// <returns>The name, not yet expanded.</returns>
function AnchoredPath( const Path, BaseDir: string ): string;
begin
  if ( BaseDir = '' ) or ( ExtractFileDrive( Path ) <> '' ) or Path.StartsWith( '\\' ) or Path.StartsWith( '//' ) then
    Result          := Path
  else if Path.StartsWith( '\' ) or Path.StartsWith( '/' ) then
    Result          := ExtractFileDrive( BaseDir ) + Path
  else
    Result          := IncludeTrailingPathDelimiter( BaseDir ) + Path;
end;

function AbsoluteDirList( const DirList, BaseDir: string ): string;
begin
  Result            := '';
  for var sDir in DirList.Split( [ ';' ] ) do
  begin
    if sDir = '' then
      Continue;
    if Result <> '' then
      Result        := Result + ';';
    Result          := Result + ExpandFileName( AnchoredPath( sDir, BaseDir ) );
  end;
end;

function FindFileInDirs( const FileName, DirList, BaseDir: string ): string;
begin
  Result            := '';
  if IsRootedSearchName( FileName ) then
  begin
    var sName       := ExpandFileName( AnchoredPath( FileName, BaseDir ) );
    if FileExists( sName ) then
      Result        := sName;
    Exit;
  end;
  for var sDir in DirList.Split( [ ';' ] ) do
  begin
    if sDir = '' then
      Continue;
    var sCandidate  := IncludeTrailingPathDelimiter( sDir ) + FileName;
    if FileExists( sCandidate ) then
      Exit( ExpandFileName( sCandidate ) );
  end;
end;

function ExistingDirs( const DirList: string ): string;
begin
  Result            := '';
  for var sDir in DirList.Split( [ ';' ] ) do
    if ( sDir <> '' ) and DirectoryExists( sDir ) then
      if Result = '' then
        Result      := sDir
      else
        Result      := Result + ';' + sDir;
end;

end.
