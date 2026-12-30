{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>PathCompactorCore</c> — the RTL-only analysis
/// behind the IDE Path Compactor. Covers macro expansion, segment-boundary
/// matching, candidate scoring in stored space, variable naming, hygiene
/// detection and the two whole-fixture invariants (stored length never grows,
/// and the expanded path set round-trips).
/// </summary>
/// <remarks>
/// The core takes its macro table from the caller and never touches the
/// registry, so every test here runs against a plain <c>TStringList</c> with no
/// IDE present. Existence probing is switched off throughout — these fixtures
/// describe directory layouts that do not exist on the test machine.
/// </remarks>
unit TestPathCompactorDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the path compactor core.</summary>
  [ TestFixture ]
  TTestPathCompactor = class
  public
    /// <summary>A path with a character no path may hold, or one too long, does not stop the analysis: the entries
    /// after it are still found.</summary>
    [ Test ]
    procedure TestMalformedPathDoesNotStopTheAnalysis;
    /// <summary>Proves an unknown macro is left intact, and that a known macro after it is still expanded ( the
    /// Compactor's own copy stopped at the first unknown macro; it now shares <c>DirMacros</c>' scanner ).</summary>
    [ Test ]
    procedure TestUnknownMacroLeftIntact;
    /// <summary>A self-referential macro hits the depth cap instead of hanging.</summary>
    [ Test ]
    procedure TestSelfReferentialMacroTerminates;
    /// <summary>A prefix only matches at a directory-separator boundary.</summary>
    [ Test ]
    procedure TestSegmentBoundaryMatching;
    /// <summary>Nested prefixes: the rewrite applies the longest accepted prefix.</summary>
    [ Test ]
    procedure TestNestedPrefixesUseLongestAccepted;
    /// <summary>An entry containing $(Config) survives byte-for-byte and is never deduplicated.</summary>
    [ Test ]
    procedure TestOpaqueEntrySurvivesUnchanged;
    /// <summary>Duplicate detection is case-insensitive and ignores a trailing separator.</summary>
    [ Test ]
    procedure TestDuplicateDetectionNormalises;
    /// <summary>A name colliding with an existing variable of a different value gains a suffix.</summary>
    [ Test ]
    procedure TestNameCollisionWithExistingVariable;
    /// <summary>An existing variable equal to the candidate prefix is reused, not redefined.</summary>
    [ Test ]
    procedure TestExistingVariableReused;
    /// <summary>A derived name colliding with a reserved built-in is renamed.</summary>
    [ Test ]
    procedure TestReservedNameIsNeverEmitted;
    /// <summary>Output entry count equals input count minus intentional drops.</summary>
    [ Test ]
    procedure TestEntryCountPreserved;
    /// <summary>A platform or config token never becomes a variable name on its own.</summary>
    [ Test ]
    procedure TestPlatformTokenNaming;
    /// <summary>An entry already stored as a macro is not re-expressed under a new one.</summary>
    [ Test ]
    procedure TestAlreadyMacroisedEntryNotLengthened;
    /// <summary>A candidate equal to a built-in's value is emitted as that built-in.</summary>
    [ Test ]
    procedure TestBuiltInMacroPreferredOverNewVariable;
    /// <summary>Namespace Prefixes is refused by the core, not merely hidden by the dialog.</summary>
    [ Test ]
    procedure TestNamespacePrefixesRefused;
    /// <summary>The supplied macro table is never modified.</summary>
    [ Test ]
    procedure TestMacroTableNotModified;
    /// <summary>Stored length never increases, on a fixture designed to tempt it.</summary>
    [ Test ]
    procedure TestStoredLengthNeverIncreases;
    /// <summary>Duplicate removal is off by default: reported, but nothing dropped.</summary>
    [ Test ]
    procedure TestDuplicateRemovalIsOptIn;
    /// <summary>A dead macro reference is removable; a divergent one never is.</summary>
    [ Test ]
    procedure TestDeadMacroRemovableButDivergentIsNot;
    /// <summary>
    /// A variable the analysis relied on that was since defined, changed, reused differently or taken is listed, so
    /// Apply is refused; one nothing uses, and an unticked proposal, are not.
    /// </summary>
    [ Test ]
    procedure TestOutdatedByChangedVariables;
    /// <summary>
    /// A folder that came back since the analysis is kept, counted and marked as existing; one still missing, a
    /// duplicate and a dead macro are removed all the same. It is the last check before entries are deleted.
    /// </summary>
    [ Test ]
    procedure TestRevalidateDropsKeepsFolderThatCameBack;
    /// <summary>A bare version folder never becomes a variable name on its own.</summary>
    [ Test ]
    procedure TestVersionSegmentNaming;
    /// <summary>Widening skips structural folder names that identify no library.</summary>
    [ Test ]
    procedure TestWideningSkipsNoiseSegments;
    /// <summary>Common words are flagged as poor machine-wide variable names.</summary>
    [ Test ]
    procedure TestGenericNameDetection;
    /// <summary>
    /// Proves the Options dialog is known by the class it has in Delphi 13 ( read live 2026-12-24 ) and the main window is
    /// not taken for it.  Only a title holding "Options" found the dialog before, and a unit named <c>MyOptions</c> puts
    /// that in the main window's title.
    /// </summary>
    [ Test ]
    procedure TestIdeOptionsDialogClass;
    /// <summary>Two paths with identical tails get distinguishing names, not X and X_2.</summary>
    [ Test ]
    procedure TestCollisionWidensRatherThanSuffixes;
    /// <summary>An entry that will be removed does not vote for a macro variable.</summary>
    [ Test ]
    procedure TestDroppedEntriesDoNotVoteForVariables;
    /// <summary>Analyse then rewrite then expand yields the original expanded set.</summary>
    [ Test ]
    procedure TestRoundTripInvariant;
    /// <summary>
    /// Unticking an accepted variable removes it from every rewritten entry, so the value
    /// written never names a variable that is not being defined (audit E1).
    /// </summary>
    [ Test ]
    procedure TestDisabledVariableIsNotUsed;
    /// <summary>
    /// A new variable never takes a name that only the other IDE's list defines; writing it to
    /// both lists would replace that IDE's value (audit E7).
    /// </summary>
    [ Test ]
    procedure TestDivergentNameNeverTaken;
    /// <summary>
    /// With reuse restricted, a macro outside the reusable set is not reused for its prefix
    /// (a variable only this IDE defines, or a process-only one, audit E2/E15); a listed one is.
    /// </summary>
    [ Test ]
    procedure TestReuseRestrictedToReusableNames;
    /// <summary>
    /// A relative entry is left exactly as stored: never dropped as missing, never rewritten,
    /// never counted as a duplicate (audit E16).
    /// </summary>
    [ Test ]
    procedure TestRelativeEntryLeftAlone;
    /// <summary>With RemoveMissing on, an absent directory is dropped and an existing one kept.</summary>
    [ Test ]
    procedure TestRemoveMissingDropsOnlyAbsentDirectories;
    /// <summary>
    /// Proves cleanup never empties an output-folder value ( Package DCP Output, Package DPL
    /// Output, HPP Output Directory ): a folder the compiler has not created yet is normal there,
    /// and is not counted as missing; neither it nor a dead macro is removed, which wrote the
    /// setting back empty ( review 2026-12-10, paths M2 ).
    /// </summary>
    /// <param name="APathType">The output-folder path type, as its ordinal.</param>
    [ Test ]
    [ NamedTestCase( 'PackageDCPOutput', '5' ) ]
    [ NamedTestCase( 'PackageDPLOutput', '6' ) ]
    [ NamedTestCase( 'HPPOutputDirectory', '3' ) ]
    procedure TestRemoveMissingKeepsMissingOutputFolder( APathType: Integer );
    /// <summary>
    /// Proves an entry using a macro this IDE defines but the other IDE defines DIFFERENTLY is left
    /// alone: judged with this IDE's value, <c>$(X)\Lib</c> looked like a duplicate of a literal path
    /// that is a different folder in the other IDE, so removing that literal broke the other IDE
    /// ( review 2026-12-10, High #4 ).
    /// </summary>
    [ Test ]
    procedure TestDefinedButDivergentMacroIsLeftAlone;
    /// <summary>
    /// Proves <c>AbsoluteDirList</c> resolves a relative entry against the given folder, keeps an absolute one and
    /// drops an empty one, so Open File at Cursor can resolve a project's search path without setting the IDE's
    /// shared current directory ( review 2026-12-10, Low #15 ).
    /// </summary>
    [ Test ]
    procedure TestAbsoluteDirListResolvesAgainstBase;
    /// <summary>
    /// Proves <c>FindFileInDirs</c> never looks in the current directory: with the same file there and in a listed
    /// folder, the listed one is found, and a file only in the current directory is not found at all.
    /// </summary>
    [ Test ]
    procedure TestFindFileInDirsSkipsCurrentDir;
    /// <summary>Proves <c>ExistingDirs</c> keeps the folders that are there, in their order, and drops the others.</summary>
    [ Test ]
    procedure TestExistingDirsDropsTheMissing;
    /// <summary>Proves <c>IsDeviceName</c> knows every device Windows has, and no longer name.  NUL, COM5 and LPT4 were
    /// missing: opening one of them opened the device.</summary>
    [ Test ]
    procedure TestIsDeviceName;
    /// <summary>
    /// Proves UNC entries are compacted: the proposed variable keeps the leading \\ ( the segment join once dropped
    /// it, so no UNC prefix ever matched and junk "server\share" candidates were tallied ), and every
    /// entry is rewritten to use the variable ( review 2026-12-10, paths L6 ); a bare \\server is never proposed.
    /// </summary>
    [ Test ]
    procedure TestUncEntriesAreCompacted;
    /// <summary>
    /// Proves a set with nothing dropped or rewritten is returned exactly as stored, spaces and empty entries
    /// included, so Apply neither rewrites nor backs it up; once something does change, the tidied form is
    /// written ( review 2026-12-10, paths L7 ).
    /// </summary>
    [ Test ]
    procedure TestUnchangedSetKeepsItsStoredForm;
    /// <summary>
    /// Proves the duplicate key the Path Sorter now shares with the Compactor: a macro form and the folder written
    /// out, a trailing separator, <c>..</c> and letter case all give the same key, while an entry whose macro
    /// cannot be expanded is keyed by its own text, so it matches only itself.  The Sorter compared the raw text.
    /// </summary>
    [ Test ]
    procedure TestPathIdentityIsTheExpandedFolder;
    /// <summary>
    /// An entry that reaches <c>$(Platform)</c>, <c>$(Config)</c> or <c>$(LangDir)</c> only through a variable's
    /// value is left alone, not called a dead macro: it is live, and was removed.  A really undefined macro behind
    /// a variable still counts as dead.
    /// </summary>
    [ Test ]
    procedure TestBuildTimeMacroBehindVariableIsOpaque;
    /// <summary>
    /// A macro this IDE knows of but has no value for ( a reserved name: a projects folder not found, a Windows
    /// variable added since the IDE started ) leaves the entry alone, because nothing says it is dead.
    /// </summary>
    [ Test ]
    procedure TestKnownMacroWithoutValueIsNotDead;
    /// <summary>
    /// A variable the two IDEs resolve differently through a nested macro is not reused, though its own text is the
    /// same in both lists: the rewritten entries would point to another folder in the other IDE.
    /// </summary>
    [ Test ]
    procedure TestDivergentMacroNotReused;
    /// <summary>
    /// A macro whose name is not a plain identifier is never written: the scanner ends <c>$(ProgramFiles(x86))</c>
    /// at the first bracket, so the next analysis would call the rewritten entries dead.
    /// </summary>
    [ Test ]
    procedure TestOnlyPlainNamesAreReused;
    /// <summary>
    /// A macro is reused for the value it resolves to, never for one of the same name lower in the table that an
    /// IDE override hides.
    /// </summary>
    [ Test ]
    procedure TestHiddenValueNotReused;
    /// <summary>
    /// The unit-scope prefixes are read from the value Delphi 13 keeps them in, <c>Namespace Search Path</c>: the
    /// name used before exists in no platform key, so that path type was always empty.
    /// </summary>
    [ Test ]
    procedure TestNamespaceRegistryValueName;
    /// <summary>
    /// A reference is found as <c>$(NAME)</c> and as Windows' <c>%NAME%</c>, whatever the case of the name, and
    /// not inside a longer name: Remove Unused offered to delete a variable the user's own Path named.
    /// </summary>
    [ Test ]
    procedure TestRefersToVariableInEitherForm;
    /// <summary>
    /// The undefined macros of an entry leave out the build-time ones, those known without a value and those
    /// that expand, however deep they are: restoring a backup warns about the others only.
    /// </summary>
    [ Test ]
    procedure TestUndefinedMacroNames;
    /// <summary>Proves the undo is told which variables a value that could not be put back still uses: deleting one of those leaves
    /// dead library paths.</summary>
    [ Test ]
    procedure TestVariablesAStuckValueUsesAreFound;
    /// <summary>Proves Remove Unused names each file it could not read, and says nothing when it read them all.</summary>
    [ Test ]
    procedure TestUnreadFilesAreNamed;
    /// <summary>Proves an entry on a server that does not answer is counted apart, never as missing, and is kept when
    /// missing entries are removed: every library on a share was dropped while its server was off.</summary>
    [ Test ]
    procedure TestUnreachableEntryIsNotMissing;
    /// <summary>Proves an entry marked for removal is kept when its server stops answering before the write.</summary>
    [ Test ]
    procedure TestRevalidateDropsKeepsUnreachable;
    /// <summary>Proves a variable whose every entry later went to a longer one is not defined.</summary>
    [ Test ]
    procedure TestOvertakenVariableIsGivenUp;
    /// <summary>Proves the number of entries and the saving shown for each variable are those of the rewrite, also after
    /// one is unticked and its entries go to a shorter one.</summary>
    [ Test ]
    procedure TestUsesAndSavingAreTheRewrites;
    /// <summary>Proves the rebuilt value is refused when a semicolon would split an entry in two, though the number of
    /// separators is right.</summary>
    [ Test ]
    procedure TestBuildResultChecksTheEntries;
    /// <summary>Proves which entries the disc can judge: both path tools use this rule.</summary>
    [ Test ]
    procedure TestCheckableFolder;
    /// <summary>Proves an entry that starts with a variable keeps it: another one, new or already there, has its own value, so the entry would
    /// no longer follow the variable it was written with.  Its neighbours written out are shortened all the same, and
    /// the uses and the saving count those alone.</summary>
    [ Test ]
    procedure TestVariableInAnEntryIsKept;
    /// <summary>Proves entries that cannot take a new variable do not vote for it: one entry left to use it is under
    /// the least number of uses, however much it would save.</summary>
    [ Test ]
    procedure TestEntriesThatCannotUseAVariableDoNotVote;
    /// <summary>Proves the proposals do not depend on the current directory, which the drive alone ( <c>C:</c> ) stands
    /// for: with it in the shared folder, the saving was counted wrongly and nothing was proposed.</summary>
    [ Test ]
    procedure TestCurrentDirectoryDoesNotCount;
    /// <summary>Proves a variable that holds a bare drive or a relative text is not taken for the current directory, and
    /// written in the place of it.</summary>
    [ Test ]
    procedure TestMacroThatIsNoFolderIsNotReused;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.StrUtils, System.IOUtils,
  CodeTemplateCore, PathCompactorCore, FolderProbe;

const
  BdsDir            = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';

/// <summary>Builds a macro table holding just the entries the fixtures need.</summary>
function MakeMacros( const APairs: array of string ): TStringList;
var
  I                 : Integer;
begin
  Result            := TStringList.Create;
  Result.CaseSensitive := False;
  Result.NameValueSeparator := '=';
  for I := Low( APairs ) to High( APairs ) do
    Result.Add( APairs[ I ] );
end;

/// <summary>Creates an analysis wired to AMacros with existence probing off.</summary>
function MakeAnalysis( AMacros: TStrings ): TPathCompactorAnalysis;
begin
  Result            := TPathCompactorAnalysis.Create;
  Result.SetMacros( AMacros );
  Result.CheckExistence := False;
end;

/// <summary>
/// Returns the expansion the analysis recorded from the ORIGINAL raw text, one
/// surviving entry per line. Never derived from NewRaw, or the round-trip test
/// would be comparing the rewrite against itself.
/// </summary>
function OriginalExpandedOf( APathSet: TPathSet ): string;
var
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
  Text              : string;
begin
  Text              := '';
  Entries           := APathSet.Entries;
  for I := Low( Entries ) to High( Entries ) do
  begin
    if Entries[ I ].Drop then
      Continue;
    if Text <> '' then
      Text          := Text + sLineBreak;
    if Entries[ I ].Expanded <> '' then
      Text          := Text + Entries[ I ].Expanded
    else
      Text          := Text + Entries[ I ].Raw;
  end;
  Result            := Text;
end;

/// <summary>Expands the entries as they would be WRITTEN, one surviving entry per line.</summary>
function RewrittenExpandedOf( APathSet: TPathSet; AMacros: TStrings ): string;
var
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
  Text, Effective, Expanded: string;
begin
  Text              := '';
  Entries           := APathSet.Entries;
  for I := Low( Entries ) to High( Entries ) do
  begin
    if Entries[ I ].Drop then
      Continue;
    if Text <> '' then
      Text          := Text + sLineBreak;

    if Entries[ I ].NewRaw <> '' then
      Effective     := Entries[ I ].NewRaw
    else
      Effective     := Entries[ I ].Raw;

    Expanded        := NormalisePath( ExpandLibraryMacros( Effective, AMacros ) );
    if Expanded <> '' then
      Text          := Text + Expanded
    else
      Text          := Text + Effective;
  end;
  Result            := Text;
end;

/// <summary>
/// Returns AMacros plus every variable the analysis accepted. After Apply those
/// variables exist in the IDE, so the round-trip must resolve them — expanding
/// with the original table alone would leave a newly created macro unresolved
/// and report a false failure.
/// </summary>
function MacrosWithAccepted( AAnalysis: TPathCompactorAnalysis; AMacros: TStrings ): TStringList;
var
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
begin
  Result            := TStringList.Create;
  Result.CaseSensitive := False;
  Result.NameValueSeparator := '=';
  Result.Assign( AMacros );

  Vars              := AAnalysis.AcceptedVariables;
  for I := Low( Vars ) to High( Vars ) do
    if Result.IndexOfName( Vars[ I ].Name ) < 0 then
      Result.Add( Vars[ I ].Name + '=' + Vars[ I ].Prefix );
end;

/// <summary>Asserts the two invariants every fixture must satisfy.</summary>
procedure AssertInvariants( AAnalysis: TPathCompactorAnalysis; AMacros: TStrings;
  const AOriginalExpanded: array of string );
var
  I                 : Integer;
  Effective         : TStringList;
begin
  // Stored length must never grow. A rewrite that lengthens the registry string
  // is a failure however sound its round-trip.
  Assert.IsTrue( AAnalysis.TotalStoredAfter <= AAnalysis.TotalStoredBefore,
    Format( 'stored length grew: %d -> %d',
      [ AAnalysis.TotalStoredBefore, AAnalysis.TotalStoredAfter ] ) );

  // The expanded path set must be unchanged, minus intentional drops.
  Effective         := MacrosWithAccepted( AAnalysis, AMacros );
  try
    for I := 0 to AAnalysis.Sets.Count - 1 do
      Assert.AreEqual( AOriginalExpanded[ I ],
        RewrittenExpandedOf( AAnalysis.Sets[ I ], Effective ),
        'round-trip changed the expanded path set' );
  finally
    Effective.Free;
  end;
end;

{ TTestPathCompactor }

procedure TTestPathCompactor.TestUnknownMacroLeftIntact;
var
  Macros            : TStringList;
begin
  Macros            := MakeMacros( [ 'BDS=' + BdsDir ] );
  try
    // An unknown macro is kept, never deleted: a bare "\x" would name the root of the
    // current drive ( IDEUtils.ExpandDirMacros has behaved the same since 3.26.41 ).
    Assert.AreEqual( '$(NOPE)\x', ExpandLibraryMacros( '$(NOPE)\x', Macros ) );
    Assert.AreEqual( '$(NOPE)\' + BdsDir + '\x', ExpandLibraryMacros( '$(NOPE)\$(BDS)\x', Macros ),
      'A known macro after an unknown one is expanded' );
  finally
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestSelfReferentialMacroTerminates;
var
  Macros            : TStringList;
  Value             : string;
begin
  Macros            := MakeMacros( [ 'A=$(A)\x' ] );
  try
    // The point of this test is that it returns at all.
    Value           := ExpandLibraryMacros( '$(A)', Macros, 8 );
    // AMaxDepth is the most substitutions: eight, each adding one "\x", and the cycle left unresolved
    Assert.AreEqual( '$(A)\x\x\x\x\x\x\x\x', Value,
      'the depth cap stops after exactly eight substitutions rather than hang' );
    // A macro naming itself twice: the cap counts every substitution, so the text grows by at most eight values
    // ( a cap on passes alone doubled it each pass, 2^16 copies at the default depth: review 2026-12-15 )
    Macros.Values[ 'A' ] := '$(A)$(A)';
    Assert.AreEqual( 9, ExpandLibraryMacros( '$(A)', Macros, 8 ).CountChar( '$' ),
      'eight substitutions leave nine macros, not 256' );
  finally
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestSegmentBoundaryMatching;
begin
  Assert.IsFalse( StartsWithSegment( 'D:\Library\Foo', 'D:\Lib' ),
    'D:\Lib must not match D:\Library\Foo' );
  Assert.IsTrue( StartsWithSegment( 'D:\Lib\Foo', 'D:\Lib' ) );
  Assert.IsTrue( StartsWithSegment( 'D:\Lib', 'D:\Lib' ) );
end;

procedure TTestPathCompactor.TestNestedPrefixesUseLongestAccepted;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
  Found             : Boolean;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    // A low threshold so both nesting levels are taken: the outer prefix first
    // (it covers every entry), then the inner one on its incremental gain.
    Analysis.MinNetSaving := 5;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Framework\Core\Alpha;D:\Vendor\Framework\Core\Beta;' +
      'D:\Vendor\Framework\Core\Gamma;D:\Vendor\Framework\Core\Delta;' +
      'D:\Vendor\Framework\Core\Epsilon;D:\Vendor\Framework\Core\Zeta;' +
      'D:\Vendor\Framework\Extras\One;D:\Vendor\Framework\Extras\Two;' +
      'D:\Vendor\Framework\Extras\Three;D:\Vendor\Framework\Extras\Four' );
    Analysis.Analyse;

    // An entry must be rewritten under the LONGEST accepted prefix that matches
    // it, never a shorter ancestor — so a Core entry becomes $(CORE)\Alpha and
    // not $(FRAMEWORK)\Core\Alpha.
    Entries         := Analysis.Sets[ 0 ].Entries;
    Found           := False;
    for I := Low( Entries ) to High( Entries ) do
      if SameText( Entries[ I ].Raw, 'D:\Vendor\Framework\Core\Alpha' ) then
      begin
        Found       := True;
        Assert.AreEqual( '$(CORE)\Alpha', Entries[ I ].NewRaw,
          'the longest accepted prefix should have absorbed the Core segment' );
      end;

    Assert.IsTrue( Found, 'expected the Core\Alpha entry to be present' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestOpaqueEntrySurvivesUnchanged;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Entries           : TArray<TPathEntry>;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.RemoveDuplicates := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Suite\Lib\$(Config);D:\Vendor\Suite\Lib\$(Config);' +
      'D:\Vendor\Suite\Lib\Alpha;D:\Vendor\Suite\Lib\Beta' );
    Analysis.Analyse;

    Entries         := Analysis.Sets[ 0 ].Entries;
    Assert.IsTrue( Entries[ 0 ].Opaque, '$(Config) entry must be opaque' );
    Assert.AreEqual( '', Entries[ 0 ].NewRaw, 'an opaque entry must not be rewritten' );
    Assert.IsFalse( Entries[ 1 ].Duplicate,
      'opaque entries must never be deduplicated — they can differ at build time' );
    Assert.IsFalse( Entries[ 1 ].Drop );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDuplicateDetectionNormalises;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.AddPathSet( 'Win64', lptSearchPath, 'D:\Shared\Units;d:\shared\units\;D:\Other' );
    Analysis.Analyse;

    Assert.AreEqual( 1, Analysis.DuplicateCount,
      'case and a trailing separator must not hide a duplicate' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestNameCollisionWithExistingVariable;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
begin
  // An existing variable named LIB holding a DIFFERENT value.
  Macros            := MakeMacros( [ 'LIB=D:\Somewhere\Unrelated' ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Beta;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Gamma' );
    Analysis.Analyse;

    Vars            := Analysis.AcceptedVariables;
    Assert.IsTrue( Length( Vars ) > 0, 'expected a variable to be proposed' );
    for I := Low( Vars ) to High( Vars ) do
      Assert.AreNotEqual( 'LIB', Vars[ I ].Name,
        'must not reuse the name of an existing variable holding a different value' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestExistingVariableReused;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
  Reused            : Boolean;
begin
  Macros            := MakeMacros( [ 'SUITE=D:\Vendor\ComponentSuite\Delphi13\Lib' ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Beta;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Gamma' );
    Analysis.Analyse;

    Vars            := Analysis.AcceptedVariables;
    Reused          := False;
    for I := Low( Vars ) to High( Vars ) do
      if SameText( Vars[ I ].Name, 'SUITE' ) then
      begin
        Reused      := True;
        Assert.IsTrue( Vars[ I ].PreExisting,
          'an existing variable of the same value must be flagged PreExisting' );
      end;

    Assert.IsTrue( Reused, 'the existing SUITE variable should have been reused' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestReservedNameIsNeverEmitted;
var
  Macros, Reserved  : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  Reserved          := TStringList.Create;
  try
    Reserved.Add( 'BDS' );
    Analysis.SetReservedNames( Reserved );
    Analysis.MinNetSaving := 10;

    // The trailing segment derives the name "BDS", which is reserved.
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Tooling\Bds\Alpha;D:\Vendor\Tooling\Bds\Beta;D:\Vendor\Tooling\Bds\Gamma' );
    Analysis.Analyse;

    Vars            := Analysis.AcceptedVariables;
    // Without this, an analysis that proposes nothing at all would pass
    Assert.IsTrue( Length( Vars ) > 0, 'the common prefix is still worth a variable, under another name' );
    for I := Low( Vars ) to High( Vars ) do
      Assert.AreNotEqual( 'BDS', Vars[ I ].Name,
        'shadowing an IDE built-in would break path resolution IDE-wide' );
  finally
    Reserved.Free;
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestEntryCountPreserved;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Value             : string;
  Parts             : TArray<string>;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Suite\Lib\Alpha;D:\Vendor\Suite\Lib\Beta;D:\Vendor\Suite\Lib\Gamma' );
    Analysis.Analyse;

    Value           := Analysis.Sets[ 0 ].BuildResult;
    Parts           := Value.Split( [ ';' ] );
    Assert.AreEqual( 3, Integer( Length( Parts ) ), 'no entry may be lost while rebuilding' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestPlatformTokenNaming;
begin
  // The last-segment rule alone would produce the misleading WIN32 / RELEASE.
  Assert.AreEqual( 'DCP_WIN32', DeriveVariableName( 'D:\Build\Output\Dcp\Win32' ) );
  Assert.AreEqual( 'BPL_WIN64', DeriveVariableName( 'D:\Build\Output\Bpl\Win64' ) );
  // Recurses while the newly leading segment is itself a token.
  Assert.AreEqual( 'OUT_WIN64_RELEAS', DeriveVariableName( 'D:\Build\Out\Win64\Release' ) );
end;

procedure TTestPathCompactor.TestAlreadyMacroisedEntryNotLengthened;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Entries           : TArray<TPathEntry>;
  I                 : Integer;
begin
  Macros            := MakeMacros( [ 'BDS=' + BdsDir ] );
  Analysis          := MakeAnalysis( Macros );
  try
    // Every entry is already stored as $(BDS)\... — scoring in EXPANDED space
    // would rank the Studio directory top and rewrite all of them LONGER while
    // reporting a large saving. This is the regression test for that defect.
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      '$(BDS)\source\rtl;$(BDS)\source\vcl;$(BDS)\source\fmx;$(BDS)\source\soap;' +
      '$(BDS)\source\databinding;$(BDS)\source\Indy10' );
    Analysis.Analyse;

    Assert.IsTrue( Analysis.TotalStoredAfter <= Analysis.TotalStoredBefore,
      'already-macroised entries must never be made longer' );

    Entries         := Analysis.Sets[ 0 ].Entries;
    for I := Low( Entries ) to High( Entries ) do
      if Entries[ I ].NewRaw <> '' then
        Assert.IsTrue( Length( Entries[ I ].NewRaw ) < Length( Entries[ I ].Raw ),
          'a rewrite must be shorter than what it replaces: ' + Entries[ I ].Raw +
          ' -> ' + Entries[ I ].NewRaw );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestBuiltInMacroPreferredOverNewVariable;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
  UsedBds           : Boolean;
begin
  Macros            := MakeMacros( [ 'BDS=' + BdsDir ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    // Stored as literals directly under the Studio directory, with no common
    // sub-directory below it — so $(BDS) is the only viable prefix and the win
    // is to reuse the built-in rather than invent a second name for it.
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      BdsDir + '\source;' + BdsDir + '\lib;' + BdsDir + '\include;' + BdsDir + '\bin' );
    Analysis.Analyse;

    Vars            := Analysis.AcceptedVariables;
    UsedBds         := False;
    for I := Low( Vars ) to High( Vars ) do
      if SameText( Vars[ I ].Name, 'BDS' ) then
      begin
        UsedBds     := True;
        Assert.IsTrue( Vars[ I ].PreExisting, 'a built-in must be flagged PreExisting' );
      end;

    Assert.IsTrue( UsedBds, 'the existing $(BDS) built-in should have been used' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestNamespacePrefixesRefused;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Raised            : Boolean;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    // Enforced in the core, not just omitted from the dialog: a stale config
    // must not be able to reach the compactor with this path type.
    Raised          := False;
    try
      Analysis.AddPathSet( 'Win64', lptNamespacePrefixes, 'Vcl;System;Winapi' );
    except
      on E: EPathCompactorError do
        Raised      := True;
    end;
    Assert.IsTrue( Raised,
      'the core must refuse Namespace Prefixes, not merely have the dialog hide it' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestMacroTableNotModified;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Before            : string;
begin
  Macros            := MakeMacros( [ 'BDS=' + BdsDir, 'SUITE=D:\Vendor\Suite' ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Before          := Macros.Text;
    Analysis.MinNetSaving := 10;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Suite\Alpha;D:\Vendor\Suite\Beta;D:\Vendor\Suite\Gamma' );
    Analysis.Analyse;

    // The compactor only ever ADDS names; it never edits an existing variable's
    // value. That is what makes "remove created variables" safe.
    Assert.AreEqual( Before, Macros.Text, 'the supplied macro table must not be modified' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestStoredLengthNeverIncreases;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Original          : TArray<string>;
  I                 : Integer;
begin
  Macros            := MakeMacros( [ 'BDS=' + BdsDir ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    // A deliberately mixed fixture: already-macroised entries alongside long
    // literals, which is the shape that tempts the wrong scoring.
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      '$(BDS)\source\rtl;$(BDS)\source\vcl;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Beta;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Gamma' );
    Analysis.AddPathSet( 'Win32', lptBrowsingPath,
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Delta;$(BDS)\source\fmx' );
    Analysis.Analyse;

    SetLength( Original, Analysis.Sets.Count );
    for I := 0 to Analysis.Sets.Count - 1 do
      Original[ I ] := OriginalExpandedOf( Analysis.Sets[ I ] );

    AssertInvariants( Analysis, Macros, Original );
    Assert.IsTrue( Analysis.TotalStoredAfter < Analysis.TotalStoredBefore,
      'this fixture should genuinely compact' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDuplicateRemovalIsOptIn;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Parts             : TArray<string>;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    // RemoveDuplicates defaults to False: detection is always on, removal is not.
    Assert.IsFalse( Analysis.RemoveDuplicates, 'duplicate removal must default to off' );

    Analysis.AddPathSet( 'Win64', lptSearchPath, 'D:\Shared\Units;D:\Shared\Units;D:\Other' );
    Analysis.Analyse;

    Assert.AreEqual( 1, Analysis.DuplicateCount, 'the duplicate must still be reported' );

    Parts           := Analysis.Sets[ 0 ].BuildResult.Split( [ ';' ] );
    Assert.AreEqual( 3, Integer( Length( Parts ) ),
      'nothing may be dropped while removal is off' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDeadMacroRemovableButDivergentIsNot;
var
  Macros, Divergent : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Entries           : TArray<TPathEntry>;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  Divergent         := TStringList.Create;
  try
    // DUNITX is defined in the OTHER IDE bitness only, so the entry is live
    // there; NOPE is defined nowhere at all.
    Divergent.Add( 'DUNITX' );
    Analysis.SetDivergentNames( Divergent );
    Analysis.RemoveUndefinedMacros := True;

    Analysis.AddPathSet( 'Win64', lptSearchPath, '$(DUNITX);$(NOPE)\Lib;D:\Real\Path' );
    Analysis.Analyse;

    Entries         := Analysis.Sets[ 0 ].Entries;

    Assert.IsTrue( Entries[ 0 ].DivergentMacro, '$(DUNITX) should be divergent' );
    Assert.IsFalse( Entries[ 0 ].UndefinedMacro, 'a divergent macro is not dead' );
    Assert.IsFalse( Entries[ 0 ].Drop,
      'a divergent entry must never be removed - it resolves in the other IDE' );

    Assert.IsTrue( Entries[ 1 ].UndefinedMacro, '$(NOPE) resolves nowhere' );
    Assert.IsTrue( Entries[ 1 ].Drop, 'a dead macro reference should be removable' );

    Assert.AreEqual( 1, Analysis.DivergentMacroCount );
    Assert.AreEqual( 1, Analysis.UndefinedMacroCount );
    Assert.AreEqual( 1, Analysis.DropCount );
  finally
    Divergent.Free;
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestRevalidateDropsKeepsFolderThatCameBack;
begin
  var Folder        := TPath.Combine( TPath.GetTempPath, 'DDevExtCompactor-' + TGUID.NewGuid.ToString );
  var Macros        := MakeMacros( [ ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    Analysis.CheckExistence := True;
    Analysis.RemoveMissing := True;
    Analysis.RemoveDuplicates := True;
    Analysis.RemoveUndefinedMacros := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, Folder + ';' + Folder + '-never;' + TPath.GetTempPath + ';' +
      TPath.GetTempPath + ';$(NOWHERE)\Lib' );
    Analysis.Analyse;
    Assert.AreEqual( 4, Analysis.DropCount, 'two missing folders, a duplicate and a dead macro' );
    Assert.AreEqual( 0, Analysis.RevalidateDrops, 'nothing has changed' );
    Assert.AreEqual( 4, Analysis.DropCount );

    Assert.IsTrue( CreateDir( Folder ) );
    try
      Assert.AreEqual( 1, Analysis.RevalidateDrops, 'one folder came back' );
    finally
      RemoveDir( Folder );
    end;
    var Entries     := Analysis.Sets[ 0 ].Entries;
    Assert.IsFalse( Entries[ 0 ].Drop, 'it would still be removed' );
    Assert.IsTrue( Entries[ 0 ].Exists );
    Assert.IsTrue( Entries[ 1 ].Drop, 'a folder still missing' );
    Assert.IsTrue( Entries[ 3 ].Drop, 'a duplicate, though its folder exists' );
    Assert.IsTrue( Entries[ 4 ].Drop, 'a dead macro' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestOutdatedByChangedVariables;
const
  cValue            = '$(LATER)\Lib;$(USED)\A;D:\Vendor\ComponentSuite\One;D:\Vendor\ComponentSuite\Two;' +
    'D:\Vendor\Existing\Three;D:\Vendor\Existing\Four';

  // What an analysis made with AThen lists once the variables are ANow.
  function Outdated( const AThen, ANow: array of string; AUntick: Boolean = False ): string;
  begin
    var Macros      := MakeMacros( AThen );
    var Analysis    := MakeAnalysis( Macros );
    var NowMacros   := MakeMacros( ANow );
    var Current     := MakeAnalysis( NowMacros );
    try
      Analysis.MinNetSaving := 1;
      Analysis.AddPathSet( 'Win64', lptSearchPath, cValue );
      Analysis.Analyse;
      Assert.AreEqual( 2, Integer( Length( Analysis.AcceptedVariables ) ), 'one new and one reused variable' );
      if AUntick then
        for var I := 0 to High( Analysis.AcceptedVariables ) do
          Analysis.SetVariableEnabled( I, False );
      Result        := string.Join( '|', Analysis.OutdatedBy( Current ) );
    finally
      Current.Free;
      NowMacros.Free;
      Analysis.Free;
      Macros.Free;
    end;
  end;

begin
  Assert.AreEqual( '', Outdated( [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing' ],
    [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing', 'OTHER=D:\Other' ] ), 'a variable nothing uses does not matter' );
  Assert.IsTrue( Outdated( [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing' ],
    [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing', 'LATER=D:\Now' ] ).Contains( '$(LATER)\Lib' ),
    'a dead macro that is defined now would still be removed' );
  Assert.IsTrue( Outdated( [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing' ],
    [ 'USED=D:\Moved', 'EXISTING=D:\Vendor\Existing' ] ).Contains( '$(USED)\A' ), 'a changed value' );
  Assert.IsTrue( Outdated( [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing' ],
    [ 'USED=D:\U', 'EXISTING=D:\Elsewhere' ] ).Contains( '$(EXISTING)' ), 'a reused variable that changed' );
  Assert.IsTrue( Outdated( [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing' ],
    [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing', 'COMPONENTSUITE=D:\Mine' ] ).Contains( '$(COMPONENTSUITE)' ),
    'a new variable''s name was taken' );
  Assert.AreEqual( '', Outdated( [ 'USED=D:\U', 'EXISTING=D:\Vendor\Existing' ],
    [ 'USED=D:\U', 'EXISTING=D:\Elsewhere' ], True ), 'an unticked variable is not written' );
end;

procedure TTestPathCompactor.TestVersionSegmentNaming;
begin
  // A bare version folder names nothing, so the rule widens to its parent -
  // otherwise the sanitiser produces the meaningless $(V37_0).
  Assert.AreEqual( 'FLORENCE_37_0',
    DeriveVariableName( 'D:\Libs\Florence\37.0' ) );
  Assert.AreEqual( 'BONUSKSVC_8_0_2',
    DeriveVariableName( 'D:\Vendor\BonusKSVC\8.0.2' ) );
  // Digits alone are version-like; a name with letters is not.
  Assert.IsTrue( IsVersionLikeSegment( '37.0' ) );
  Assert.IsTrue( IsVersionLikeSegment( '13' ) );
  Assert.IsFalse( IsVersionLikeSegment( 'd13' ) );
  Assert.IsFalse( IsVersionLikeSegment( 'Florence' ) );
end;

procedure TTestPathCompactor.TestWideningSkipsNoiseSegments;
begin
  // Base name only - no widening requested.
  Assert.AreEqual( 'D13', DeriveVariableName( 'D:\TMS\Products\tms.vcl.uipack\packages\d13' ) );

  // Widened by one to break a clash: "packages" identifies no library, so the
  // rule must reach past it. PACKAGES_D13 would be no more useful than D13_2.
  Assert.AreEqual( 'TMS_VCL_UIPACK_D13',
    DeriveVariableName( 'D:\TMS\Products\tms.vcl.uipack\packages\d13', 1 ) );

  // Same for lib/src and friends.
  Assert.AreEqual( 'INFOPOWER_LIB',
    DeriveVariableName( 'D:\woll2woll\InfoPower\lib', 1 ) );

  Assert.IsTrue( IsNoiseSegment( 'packages' ) );
  Assert.IsTrue( IsNoiseSegment( 'Lib' ) );
  Assert.IsTrue( IsNoiseSegment( 'SRC' ) );
  Assert.IsFalse( IsNoiseSegment( 'EurekaLog 7' ) );
  Assert.IsFalse( IsNoiseSegment( 'tms.vcl.uipack' ) );
end;

procedure TTestPathCompactor.TestIdeOptionsDialogClass;
begin
  Assert.IsTrue( IsIdeOptionsDialogClass( 'TDefaultEnvironmentDialog' ), 'Delphi 13''s Options dialog' );
  Assert.IsFalse( IsIdeOptionsDialogClass( 'TAppBuilder' ), 'the main window' );
  Assert.IsFalse( IsIdeOptionsDialogClass( 'TFormPathCompactor' ), 'the Compactor' );
end;

procedure TTestPathCompactor.TestGenericNameDetection;
begin
  // These are fine inside the IDE's own list but poor once every process on the
  // machine inherits them.
  Assert.IsTrue( IsGenericVariableName( 'SRC' ) );
  Assert.IsTrue( IsGenericVariableName( 'COMMON' ) );
  Assert.IsTrue( IsGenericVariableName( 'CODE' ) );
  Assert.IsTrue( IsGenericVariableName( 'data' ) );
  Assert.IsFalse( IsGenericVariableName( 'EUREKALOG_7' ) );
  Assert.IsFalse( IsGenericVariableName( 'TMS_VCL_UIPACK' ) );
  Assert.IsFalse( IsGenericVariableName( 'DUNITX' ) );
end;

procedure TTestPathCompactor.TestCollisionWidensRatherThanSuffixes;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
  Suffixed          : Integer;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 5;
    // Two different libraries whose paths end identically. Naming from the tail
    // alone gives both the same name; the second would become X_2, which says
    // nothing about which library it is.
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\gllOmniThreadLibrary\packages\Florence\37.0\Alpha;' +
      'D:\gllOmniThreadLibrary\packages\Florence\37.0\Beta;' +
      'D:\gllOmniThreadLibrary\packages\Florence\37.0\Gamma;' +
      'D:\gllZylIdleTimer\packages\Florence\37.0\Delta;' +
      'D:\gllZylIdleTimer\packages\Florence\37.0\Epsilon;' +
      'D:\gllZylIdleTimer\packages\Florence\37.0\Zeta' );
    Analysis.Analyse;

    Vars            := Analysis.AcceptedVariables;
    Assert.IsTrue( Length( Vars ) >= 2, 'expected a variable for each library' );

    Suffixed        := 0;
    for I := Low( Vars ) to High( Vars ) do
      if EndsText( '_2', Vars[ I ].Name ) or EndsText( '_3', Vars[ I ].Name ) then
        Inc( Suffixed );

    Assert.AreEqual( 0, Suffixed,
      'a collision should widen to a distinguishing name, not append a suffix' );

    // Every accepted name must still be unique.
    for I := Low( Vars ) to High( Vars ) do
      for var J := I + 1 to High( Vars ) do
        Assert.AreNotEqual( Vars[ I ].Name, Vars[ J ].Name, 'names must be unique' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDroppedEntriesDoNotVoteForVariables;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Vars              : TArray<TVarCandidate>;
  I                 : Integer;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    // Only ONE surviving entry sits under this prefix; the other two are exact
    // duplicates that hygiene will drop. Before hygiene ran ahead of candidate
    // selection, the prefix scored three uses and won a variable whose users
    // then vanished - an orphaned variable and an overstated saving.
    Analysis.RemoveDuplicates := True;
    Analysis.MinOccurrences := 2;
    Analysis.MinNetSaving := 5;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Elsewhere\Thing' );
    Analysis.Analyse;

    Assert.AreEqual( 2, Analysis.DropCount, 'the two duplicates should be dropped' );

    Vars            := Analysis.AcceptedVariables;
    for I := Low( Vars ) to High( Vars ) do
      Assert.IsFalse( ContainsText( Vars[ I ].Prefix, 'ComponentSuite' ),
        'a prefix used by only one surviving entry must not become a variable' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestRoundTripInvariant;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Original          : TArray<string>;
  I                 : Integer;
begin
  Macros            := MakeMacros( [ 'BDS=' + BdsDir, 'SUITE=D:\Vendor\ComponentSuite\Delphi13\Lib' ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      '$(BDS)\source\rtl;D:\Vendor\ComponentSuite\Delphi13\Lib\Alpha;' +
      'D:\Vendor\ComponentSuite\Delphi13\Lib\Beta;D:\Vendor\Other\Thing;' +
      'D:\Vendor\Suite\Lib\$(Config)' );
    Analysis.Analyse;

    SetLength( Original, Analysis.Sets.Count );
    for I := 0 to Analysis.Sets.Count - 1 do
      Original[ I ] := OriginalExpandedOf( Analysis.Sets[ I ] );

    AssertInvariants( Analysis, Macros, Original );
    // The invariants hold trivially for an analysis that rewrites nothing: this fixture must really compact
    Assert.IsTrue( Analysis.TotalStoredAfter < Analysis.TotalStoredBefore, 'something was compacted' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDisabledVariableIsNotUsed;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Suite\Lib\Alpha;D:\Vendor\Suite\Lib\Beta;D:\Vendor\Suite\Lib\Gamma' );
    Analysis.Analyse;
    var Vars        := Analysis.AcceptedVariables;
    Assert.IsTrue( Length( Vars ) > 0, 'the fixture must propose a variable' );
    Assert.IsTrue( Pos( '$(' + Vars[ 0 ].Name + ')', Analysis.Sets[ 0 ].BuildResult ) > 0, 'precondition: variable used' );

    Analysis.SetVariableEnabled( 0, False );

    Assert.AreEqual( 0, Pos( '$(' + Vars[ 0 ].Name + ')', Analysis.Sets[ 0 ].BuildResult ),
      'an unticked variable must not appear in the value written' );
    Assert.AreEqual( 'D:\Vendor\Suite\Lib\Alpha;D:\Vendor\Suite\Lib\Beta;D:\Vendor\Suite\Lib\Gamma',
      Analysis.Sets[ 0 ].BuildResult, 'with its only variable unticked the value is unchanged' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDivergentNameNeverTaken;
var
  Macros, Divergent : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  Divergent         := TStringList.Create;
  try
    Divergent.Add( 'BDS' );
    Analysis.SetDivergentNames( Divergent );
    Analysis.MinNetSaving := 10;
    // The trailing segment derives the name "BDS", which only the other IDE's list defines.
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      'D:\Vendor\Tooling\Bds\Alpha;D:\Vendor\Tooling\Bds\Beta;D:\Vendor\Tooling\Bds\Gamma' );
    Analysis.Analyse;

    var Vars        := Analysis.AcceptedVariables;
    Assert.IsTrue( Length( Vars ) > 0, 'the fixture must propose a variable' );
    for var Candidate in Vars do
      Assert.IsFalse( SameText( 'BDS', Candidate.Name ), 'the other IDE''s variable would be overwritten' );
  finally
    Divergent.Free;
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestReuseRestrictedToReusableNames;
var
  Macros, Reusable  : TStringList;
  Analysis          : TPathCompactorAnalysis;
  Value             : string;
begin
  Macros            := MakeMacros( [ 'MINEONLY=D:\Vendor\Suite\Lib' ] );
  Reusable          := TStringList.Create;
  try
    // Restricted, MINEONLY not listed: it must not be reused.
    Analysis        := MakeAnalysis( Macros );
    try
      Analysis.SetReusableNames( Reusable );
      Analysis.MinNetSaving := 10;
      Analysis.AddPathSet( 'Win64', lptSearchPath,
        'D:\Vendor\Suite\Lib\Alpha;D:\Vendor\Suite\Lib\Beta;D:\Vendor\Suite\Lib\Gamma' );
      Analysis.Analyse;
      Value         := Analysis.Sets[ 0 ].BuildResult;
      Assert.AreEqual( 0, Pos( '$(MINEONLY)', Value ), 'a variable not reusable everywhere was reused' );
      for var Candidate in Analysis.AcceptedVariables do
        Assert.IsFalse( SameText( 'MINEONLY', Candidate.Name ), 'the existing name must not be redefined either' );
    finally
      Analysis.Free;
    end;

    // Listed: it is reused.
    Reusable.Add( 'MINEONLY' );
    Analysis        := MakeAnalysis( Macros );
    try
      Analysis.SetReusableNames( Reusable );
      Analysis.MinNetSaving := 10;
      Analysis.AddPathSet( 'Win64', lptSearchPath,
        'D:\Vendor\Suite\Lib\Alpha;D:\Vendor\Suite\Lib\Beta;D:\Vendor\Suite\Lib\Gamma' );
      Analysis.Analyse;
      Assert.IsTrue( Pos( '$(MINEONLY)', Analysis.Sets[ 0 ].BuildResult ) > 0, 'a reusable variable was not reused' );
    finally
      Analysis.Free;
    end;
  finally
    Reusable.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestRelativeEntryLeftAlone;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.CheckExistence := True;
    Analysis.RemoveMissing := True;
    Analysis.RemoveDuplicates := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, '..\Lib;..\Lib;Source' );
    Analysis.Analyse;
    Assert.AreEqual( '..\Lib;..\Lib;Source', Analysis.Sets[ 0 ].BuildResult,
      'relative entries must survive exactly as stored' );
    Assert.AreEqual( 0, Analysis.DropCount, 'no relative entry may be marked for removal' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestRemoveMissingDropsOnlyAbsentDirectories;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  var Existing      := ExcludeTrailingPathDelimiter( TPath.GetTempPath );
  var Missing       := TPath.Combine( Existing, 'DDevExt-missing-' + TGUID.NewGuid.ToString );
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.CheckExistence := True;
    Analysis.RemoveMissing := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, Existing + ';' + Missing );
    Analysis.Analyse;
    Assert.AreEqual( 1, Analysis.DropCount, 'exactly the missing directory is marked' );
    Assert.AreEqual( Existing, Analysis.Sets[ 0 ].BuildResult, 'the existing directory is kept, the missing one dropped' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestRemoveMissingKeepsMissingOutputFolder( APathType: Integer );
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  var PathType      := TLibraryPathType( APathType );
  Assert.IsTrue( PathType in [ lptHPPOutputDirectory, lptPackageDCPOutput, lptPackageDPLOutput ],
    'the test case names an output-folder type' );
  var Missing       := TPath.Combine( ExcludeTrailingPathDelimiter( TPath.GetTempPath ),
    'DDevExt-missing-' + TGUID.NewGuid.ToString );
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.CheckExistence := True;
    Analysis.RemoveMissing := True;
    Analysis.RemoveUndefinedMacros := True;
    Analysis.AddPathSet( 'Win64', PathType, Missing );
    Analysis.AddPathSet( 'Win32', PathType, '$(DDEVEXT_NO_SUCH_MACRO)\Out' );
    Analysis.Analyse;
    Assert.AreEqual( 0, Analysis.DropCount, 'neither a missing folder nor a dead macro is removed from an output folder' );
    Assert.AreEqual( 0, Analysis.MissingCount, 'a folder not created yet is not reported as missing' );
    Assert.AreEqual( Missing, Analysis.Sets[ 0 ].BuildResult, 'the output folder value is kept' );
    Assert.AreEqual( '$(DDEVEXT_NO_SUCH_MACRO)\Out', Analysis.Sets[ 1 ].BuildResult,
      'the dead-macro output folder value is kept' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDefinedButDivergentMacroIsLeftAlone;
var
  Macros, Divergent : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  // INDYX is defined here as D:\Indy64; the other IDE defines it as another folder.
  Macros            := MakeMacros( [ 'INDYX=D:\Indy64' ] );
  Analysis          := MakeAnalysis( Macros );
  Divergent         := TStringList.Create;
  try
    Divergent.Add( 'INDYX' );
    Analysis.SetDivergentNames( Divergent );
    Analysis.RemoveDuplicates := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, '$(INDYX)\Lib;D:\Indy64\Lib' );
    // The literal first: the macro entry must not be taken as its duplicate either.
    Analysis.AddPathSet( 'Win32', lptSearchPath, 'D:\Indy64\Lib;$(INDYX)\Lib' );
    Analysis.Analyse;
    Assert.AreEqual( 0, Analysis.DropCount, 'no entry is removed: they differ in the other IDE' );
    Assert.AreEqual( 2, Analysis.DivergentMacroCount, 'each macro entry is reported as divergent' );
    Assert.AreEqual( '$(INDYX)\Lib;D:\Indy64\Lib', Analysis.Sets[ 0 ].BuildResult, 'the value is unchanged' );
    Assert.AreEqual( 'D:\Indy64\Lib;$(INDYX)\Lib', Analysis.Sets[ 1 ].BuildResult, 'the value is unchanged' );
  finally
    Divergent.Free;
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestAbsoluteDirListResolvesAgainstBase;
begin
  Assert.AreEqual( 'C:\Proj\lib;D:\Abs;C:\Proj\App\sub', AbsoluteDirList( '..\lib;D:\Abs;;sub', 'C:\Proj\App' ) );
  // Root-relative entries take the base folder's drive or share, never the current one; '/' is a separator too.
  Assert.AreEqual( 'Q:\inc;Q:\fwd', AbsoluteDirList( '\inc;/fwd', 'Q:\Proj\App' ) );
  Assert.AreEqual( '\\srv\share\inc', AbsoluteDirList( '\inc', '\\srv\share\Proj' ) );
end;

procedure TTestPathCompactor.TestExistingDirsDropsTheMissing;
begin
  var sTemp         := ExcludeTrailingPathDelimiter( TPath.GetTempPath );
  var sWindows      := GetEnvironmentVariable( 'SystemRoot' );
  var sMissing      := TPath.Combine( sTemp, TPath.GetGUIDFileName );
  Assert.AreEqual( sWindows + ';' + sTemp, ExistingDirs( sMissing + ';' + sWindows + ';;' + sMissing + ';' + sTemp ) );
  Assert.AreEqual( '', ExistingDirs( sMissing ) );
  Assert.AreEqual( '', ExistingDirs( '' ) );
end;

procedure TTestPathCompactor.TestIsDeviceName;
begin
  for var sName in TArray<string>.Create( 'NUL', 'con.pas', 'Aux', 'PRN', 'COM1', 'com9.inc', 'LPT4', 'LPT9.pas', 'con.txt.pas' ) do
    Assert.IsTrue( IsDeviceName( sName ), sName );
  for var sName in TArray<string>.Create( '', 'Console', 'COM', 'COM0', 'COM10', 'LPTX', 'Null.pas', 'My.Con.pas' ) do
    Assert.IsFalse( IsDeviceName( sName ), sName );
end;

procedure TTestPathCompactor.TestFindFileInDirsSkipsCurrentDir;
begin
  var sRoot         := TPath.Combine( TPath.GetTempPath, 'DDevExtFindFile' + TGUID.NewGuid.ToString );
  var sCurrent      := TPath.Combine( sRoot, 'current' );
  var sListed       := TPath.Combine( sRoot, 'listed' );
  TDirectory.CreateDirectory( sCurrent );
  TDirectory.CreateDirectory( sListed );
  var sOldDir       := GetCurrentDir;
  try
    TFile.WriteAllText( TPath.Combine( sCurrent, 'Both.pas' ), 'unit Both;' );
    TFile.WriteAllText( TPath.Combine( sListed, 'Both.pas' ), 'unit Both;' );
    TFile.WriteAllText( TPath.Combine( sCurrent, 'OnlyHere.pas' ), 'unit OnlyHere;' );
    SetCurrentDir( sCurrent );
    var sListedBoth := TPath.Combine( sListed, 'Both.pas' );
    Assert.AreEqual( sListedBoth, FindFileInDirs( 'Both.pas', sListed, sCurrent ) );
    Assert.AreEqual( '', FindFileInDirs( 'OnlyHere.pas', sListed, sCurrent ), 'the current directory was searched' );
    // A root-relative name comes back with its drive: IOTAActionServices.OpenFile needs the full name.
    Assert.AreEqual( sListedBoth, FindFileInDirs( Copy( sListedBoth, 3, MaxInt ), sListed, sCurrent ) );
  finally
    SetCurrentDir( sOldDir );
    TDirectory.Delete( sRoot, True );
  end;
end;

procedure TTestPathCompactor.TestUncEntriesAreCompacted;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 10;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      '\\FileServer\Builds\Vendor\Suite\Lib\Alpha;\\FileServer\Builds\Vendor\Suite\Lib\Beta;' +
      '\\FileServer\Builds\Vendor\Suite\Lib\Gamma' );
    Analysis.Analyse;
    var Vars        := Analysis.AcceptedVariables;
    Assert.IsTrue( Length( Vars ) > 0, 'no variable proposed for UNC entries' );
    Assert.StartsWith( '\\FileServer\Builds\', Vars[ 0 ].Prefix, False, 'the variable lost the UNC form' );
    var Parts       := Analysis.Sets[ 0 ].BuildResult.Split( [ ';' ] );
    Assert.AreEqual( 3, Integer( Length( Parts ) ), 'entry count' );
    for var Part in Parts do
      Assert.StartsWith( '$(' + Vars[ 0 ].Name + ')', Part, False, 'an entry was not rewritten: ' + Part );
  finally
    Analysis.Free;
  end;

  // Three shares on one server: the only common prefix is the bare server, which is no folder.
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.MinNetSaving := 1;
    Analysis.AddPathSet( 'Win64', lptSearchPath,
      '\\BuildFileServerName\ShareOne\Lib;\\BuildFileServerName\ShareTwo\Lib;\\BuildFileServerName\ShareThree\Lib' );
    Analysis.Analyse;
    Assert.AreEqual( 0, Integer( Length( Analysis.AcceptedVariables ) ), 'a bare \\server was proposed as a variable' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestUnchangedSetKeepsItsStoredForm;
var
  Macros            : TStringList;
  Analysis          : TPathCompactorAnalysis;
begin
  Macros            := MakeMacros( [ ] );
  Analysis          := MakeAnalysis( Macros );
  try
    Analysis.RemoveDuplicates := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, ' C:\A ;;C:\B' );
    Analysis.AddPathSet( 'Win64', lptBrowsingPath, ' C:\A ;;C:\A' );
    Analysis.Analyse;
    Assert.AreEqual( ' C:\A ;;C:\B', Analysis.Sets[ 0 ].BuildResult, 'an unchanged set must be returned as stored' );
    Assert.AreEqual( 'C:\A', Analysis.Sets[ 1 ].BuildResult, 'a changed set is written in its tidied form' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestPathIdentityIsTheExpandedFolder;
begin
  var sKey          := PathIdentity( '$(BDS)\source', 'C:\RAD\source' );
  Assert.AreEqual( 'C:\RAD\source', sKey );
  Assert.IsTrue( SameText( sKey, PathIdentity( 'c:\rad\source\', 'c:\rad\source\' ) ), 'case and trailing separator' );
  Assert.IsTrue( SameText( sKey, PathIdentity( 'C:\RAD\lib\..\source', 'C:\RAD\lib\..\source' ) ), '..' );
  Assert.AreEqual( '$(NOPE)\x', PathIdentity( '  $(NOPE)\x ', '$(NOPE)\x' ), 'unexpanded: the raw text, trimmed' );
  Assert.AreNotEqual( PathIdentity( '$(NOPE)\x', '$(NOPE)\x' ), PathIdentity( '$(NOPE)\y', '$(NOPE)\y' ) );
end;

/// <summary>Analyses three entries under one prefix and returns what they would be written as.</summary>
/// <param name="AAnalysis">An analysis with its macro lists set.</param>
/// <param name="APrefix">The shared prefix.</param>
/// <returns>The rewritten value.</returns>
function RewriteUnder( AAnalysis: TPathCompactorAnalysis; const APrefix: string ): string;
begin
  AAnalysis.MinNetSaving := 1;
  AAnalysis.AddPathSet( 'Win64', lptSearchPath, Format( '%0:s\Alpha;%0:s\Beta;%0:s\Gamma', [ APrefix ] ) );
  AAnalysis.Analyse;
  Result            := AAnalysis.Sets[ 0 ].BuildResult;
end;

procedure TTestPathCompactor.TestBuildTimeMacroBehindVariableIsOpaque;
begin
  var Macros        := MakeMacros( [ 'MYLIB=D:\Lib\$(Platform)', 'DEEP=$(MYDCU)', 'MYDCU=D:\Dcu\$(Config)',
    'MYRES=D:\Res\$(LangDir)', 'DEADBEHIND=D:\X\$(NOPE)', 'MIXED=$(NOPE)\$(Platform)' ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    Analysis.RemoveUndefinedMacros := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, '$(MYLIB);$(DEEP)\A;$(MYRES);$(MIXED);$(DEADBEHIND)' );
    Analysis.Analyse;
    var Entries     := Analysis.Sets[ 0 ].Entries;
    for var I := 0 to 3 do
    begin
      Assert.IsFalse( Entries[ I ].UndefinedMacro, Entries[ I ].Raw + ' is not dead' );
      Assert.IsTrue( Entries[ I ].Opaque, Entries[ I ].Raw + ' is left to the build' );
      Assert.IsFalse( Entries[ I ].Drop, Entries[ I ].Raw + ' must be kept' );
    end;
    Assert.IsTrue( Entries[ 4 ].UndefinedMacro, 'an undefined macro behind a variable is dead' );
    Assert.AreEqual( 1, Analysis.DropCount );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestKnownMacroWithoutValueIsNotDead;
begin
  var Macros        := MakeMacros( [ ] );
  var Reserved      := TStringList.Create;
  var Analysis      := MakeAnalysis( Macros );
  try
    Reserved.Add( 'BDSPROJECTSDIR' );
    Analysis.SetReservedNames( Reserved );
    Analysis.RemoveUndefinedMacros := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, '$(BDSPROJECTSDIR)\Lib;$(NOPE)\Lib' );
    Analysis.Analyse;
    var Entries     := Analysis.Sets[ 0 ].Entries;
    Assert.IsFalse( Entries[ 0 ].UndefinedMacro, 'a known name without a value is not dead' );
    Assert.IsTrue( Entries[ 0 ].Opaque );
    Assert.IsTrue( Entries[ 1 ].UndefinedMacro );
    Assert.AreEqual( '$(BDSPROJECTSDIR)\Lib', Analysis.Sets[ 0 ].BuildResult );
  finally
    Analysis.Free;
    Reserved.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestDivergentMacroNotReused;
begin
  var Macros        := MakeMacros( [ 'INDY10=D:\Indy64\Lib', 'INDYSYS=$(INDY10)\System' ] );
  var Divergent     := TStringList.Create;
  var Reusable      := TStringList.Create;
  var Analysis      := MakeAnalysis( Macros );
  try
    Divergent.Add( 'INDY10' );
    Divergent.Add( 'INDYSYS' );
    Reusable.Add( 'INDYSYS' );
    Analysis.SetDivergentNames( Divergent );
    Analysis.SetReusableNames( Reusable );
    var Written     := RewriteUnder( Analysis, 'D:\Indy64\Lib\System' );
    Assert.IsFalse( Written.Contains( '$(INDYSYS)' ), 'a divergent variable was reused: ' + Written );
  finally
    Analysis.Free;
    Reusable.Free;
    Divergent.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestOnlyPlainNamesAreReused;
begin
  var Macros        := MakeMacros( [ 'ProgramFiles(x86)=C:\Program Files (x86)' ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    var Written     := RewriteUnder( Analysis, 'C:\Program Files (x86)' );
    Assert.IsFalse( Written.Contains( '(x86))' ), 'a name the scanner cannot read was written: ' + Written );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestHiddenValueNotReused;
begin
  // The IDE override comes first and decides; the process variable of the same name is hidden by it
  var Macros        := MakeMacros( [ 'SUITE=D:\Override\Suite', 'SUITE=D:\Vendor\ComponentSuite\Lib' ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    var Written     := RewriteUnder( Analysis, 'D:\Vendor\ComponentSuite\Lib' );
    Assert.IsFalse( Written.Contains( '$(SUITE)' ), '$(SUITE) resolves to the override: ' + Written );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestNamespaceRegistryValueName;
begin
  Assert.AreEqual( 'Namespace Search Path', lptNamespacePrefixes.ToRegistryValueName );
end;

procedure TTestPathCompactor.TestMalformedPathDoesNotStopTheAnalysis;
begin
  var Macros        := MakeMacros( [ ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    Analysis.AddPathSet( 'Win64', lptSearchPath, 'D:\Bad|Name\Lib;D:\' + StringOfChar( 'x', 400 ) + ';D:\Good;d:\good\' );
    Analysis.Analyse;
    Assert.AreEqual( 4, Integer( Length( Analysis.Sets[ 0 ].Entries ) ) );
    Assert.IsTrue( Analysis.Sets[ 0 ].Entries[ 3 ].Duplicate, 'the entries after the bad ones were not compared' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestRefersToVariableInEitherForm;
begin
  Assert.IsTrue( RefersToVariable( 'D:\A;$(MYLIB)\B', 'MyLib' ) );
  Assert.IsTrue( RefersToVariable( 'C:\WINDOWS;%MYLIB%\BIN', 'MYLIB' ) );
  Assert.IsFalse( RefersToVariable( '$(MYLIB2)\B;%XMYLIB%;MYLIB', 'MYLIB' ) );
end;

procedure TTestPathCompactor.TestUndefinedMacroNames;
begin
  var Macros        := MakeMacros( [ 'GOOD=D:\Lib\$(GONE)', 'LOOP=$(LOOP)' ] );
  var Known         := TStringList.Create;
  try
    Known.Add( 'BDSUSERDIR' );
    Assert.AreEqual( 'GONE,DEAD', string.Join( ',',
      UndefinedMacroNames( '$(Good)\$(Platform)\$(BDSUSERDIR)\$(Dead)\$(LOOP)\$(ProgramFiles(x86))', Macros, Known ) ) );
    Assert.AreEqual( 0, Integer( Length( UndefinedMacroNames( 'D:\Plain', Macros, Known ) ) ) );
  finally
    Known.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestVariablesAStuckValueUsesAreFound;
begin
  var Stuck         : TArray<string> := [ '$(Source)\A;C:\B', '%Data%\C' ];
  Assert.IsTrue( AnyRefersToVariable( Stuck, 'SOURCE' ), 'case is ignored' );
  Assert.IsTrue( AnyRefersToVariable( Stuck, 'data' ), 'in the last text, in the Windows form' );
  Assert.IsFalse( AnyRefersToVariable( Stuck, 'RTL' ) );
  Assert.IsFalse( AnyRefersToVariable( nil, 'SOURCE' ), 'everything was put back' );
end;

procedure TTestPathCompactor.TestUnreadFilesAreNamed;
begin
  Assert.AreEqual( '', UnreadFilesText( nil ) );
  var Text          := UnreadFilesText( [ 'C:\P\A.dproj', 'C:\P\B.optset' ] );
  Assert.IsTrue( Text.StartsWith( #13#10#13#10 ), 'a paragraph of its own' );
  Assert.Contains( Text, 'C:\P\A.dproj' );
  Assert.Contains( Text, 'C:\P\B.optset' );
end;

type
  /// <summary>An analysis whose folders all give the same answer.</summary>
  TScriptedAnalysis = class( TPathCompactorAnalysis )
  protected
    /// <summary>Makes a probe that gives Answer for every folder.</summary>
    /// <returns>The probe.</returns>
    function CreateProbe: TFolderProbe; override;
  public
    /// <summary>The Windows error every folder gives; 0 when it exists.</summary>
    Answer: Cardinal;
  end;

  /// <summary>A probe that gives one answer.</summary>
  TOneAnswerProbe = class( TFolderProbe )
  protected
    /// <summary>Gives Answer.</summary>
    /// <param name="AFolder">The folder; not looked at.</param>
    /// <returns>Answer.</returns>
    function Ask( const AFolder: string ): Cardinal; override;
  public
    /// <summary>The Windows error to give.</summary>
    Answer: Cardinal;
  end;

function TOneAnswerProbe.Ask( const AFolder: string ): Cardinal;
begin
  Result            := Answer;
end;

function TScriptedAnalysis.CreateProbe: TFolderProbe;
begin
  Result            := TOneAnswerProbe.Create;
  TOneAnswerProbe( Result ).Answer := Answer;
end;

procedure TTestPathCompactor.TestUnreachableEntryIsNotMissing;
begin
  var Analysis      := TScriptedAnalysis.Create;
  try
    Analysis.Answer := ERROR_BAD_NETPATH;
    Analysis.RemoveMissing := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, '\\server\share\A;\\server\share\B' );
    Analysis.Analyse;
    Assert.AreEqual( 2, Analysis.UnreachableCount );
    Assert.AreEqual( 0, Analysis.MissingCount );
    Assert.AreEqual( 0, Analysis.DropCount, 'kept' );

    Analysis.Answer := ERROR_PATH_NOT_FOUND;
    Analysis.Analyse;
    Assert.AreEqual( 0, Analysis.UnreachableCount );
    Assert.AreEqual( 2, Analysis.DropCount, 'the server answered that there are none' );
  finally
    Analysis.Free;
  end;
end;

procedure TTestPathCompactor.TestRevalidateDropsKeepsUnreachable;
begin
  var Analysis      := TScriptedAnalysis.Create;
  try
    Analysis.Answer := ERROR_PATH_NOT_FOUND;
    Analysis.RemoveMissing := True;
    Analysis.AddPathSet( 'Win64', lptSearchPath, '\\server\share\A' );
    Analysis.Analyse;
    Assert.AreEqual( 1, Analysis.DropCount );
    Analysis.Answer := ERROR_BAD_NETPATH;
    Assert.AreEqual( 1, Analysis.RevalidateDrops );
    Assert.AreEqual( 0, Analysis.DropCount );
    Assert.AreEqual( 1, Analysis.UnreachableCount );
  finally
    Analysis.Free;
  end;
end;

/// <summary>Adds six entries under each of two folders of one parent, so the parent's variable is taken first and both
/// folders' longer ones after it.</summary>
/// <param name="AAnalysis">The analysis.</param>
/// <param name="AExtra">More entries, each ending with a semicolon.</param>
procedure AddOvertakingSet( AAnalysis: TPathCompactorAnalysis; const AExtra: string );
begin
  var Paths         := AExtra;
  for var I := 1 to 6 do
    Paths           := Paths + Format( 'C:\Development\Components\Acme\AlphaPackages\P%d;', [ I ] ) +
      Format( 'C:\Development\Components\Acme\GammaPackages\P%d;', [ I ] );
  AAnalysis.MinOccurrences := 2;
  AAnalysis.MinNetSaving := 10;
  AAnalysis.AddPathSet( 'Win64', lptSearchPath, Paths.TrimRight( [ ';' ] ) );
end;

procedure TTestPathCompactor.TestOvertakenVariableIsGivenUp;
begin
  var Macros        := MakeMacros( [ ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    AddOvertakingSet( Analysis, '' );
    Analysis.Analyse;
    var Vars        := Analysis.AcceptedVariables;
    Assert.AreEqual( 2, Integer( Length( Vars ) ), 'one for each folder' );
    for var Variable in Vars do
    begin
      Assert.AreEqual( 6, Variable.UseCount, Variable.Prefix );
      Assert.IsTrue( Variable.Prefix.EndsWith( 'Packages' ), Variable.Prefix );
    end;
    AssertInvariants( Analysis, Macros, [ OriginalExpandedOf( Analysis.Sets[ 0 ] ) ] );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestUsesAndSavingAreTheRewrites;
begin
  var Macros        := MakeMacros( [ ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    AddOvertakingSet( Analysis, 'C:\Development\Components\Acme\Other;C:\Development\Components\Acme\Another;' );
    Analysis.Analyse;
    for var Pass := 1 to 2 do
    begin
      var Vars      := Analysis.AcceptedVariables;
      Assert.AreEqual( 3, Integer( Length( Vars ) ), 'the parent keeps two entries of its own' );
      var InUse     := 0;
      var Saving    := 0;
      for var Variable in Vars do
      begin
        Inc( InUse, Variable.UseCount );
        Inc( Saving, Variable.NetSaving );
      end;
      Assert.AreEqual( 14, InUse, 'every entry counts for one variable' );
      Assert.AreEqual( Length( Analysis.Sets[ 0 ].Original ) - Length( Analysis.Sets[ 0 ].BuildResult ), Saving,
        'the savings add up to what the value loses' );

      for var I := 0 to High( Vars ) do
        if Vars[ I ].Prefix.EndsWith( 'AlphaPackages' ) then
          if Pass = 1 then
            Analysis.SetVariableEnabled( I, False )
          else
            Assert.AreEqual( 0, Vars[ I ].UseCount, 'unticked' );
    end;
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestBuildResultChecksTheEntries;
begin
  var Macros        := MakeMacros( [ ] );
  var Analysis      := MakeAnalysis( Macros );
  try
    Analysis.AddPathSet( 'Win64', lptSearchPath, 'C:\One;C:\Two;C:\Three' );
    Analysis.Analyse;
    var PathSet     := Analysis.Sets[ 0 ];
    var Entries     := PathSet.Entries;
    Entries[ 0 ].NewRaw := 'C:\One;C:\Half';
    Entries[ 1 ].NewRaw := ' ';
    PathSet.Entries := Entries;
    Assert.WillRaise(
      procedure
      begin
        PathSet.BuildResult;
      end, EPathCompactorError );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestCheckableFolder;
begin
  Assert.IsTrue( IsCheckableFolder( lptSearchPath, 'C:\A' ) );
  Assert.IsTrue( IsCheckableFolder( lptSearchPath, '\\server\share\A' ) );
  Assert.IsFalse( IsCheckableFolder( lptSearchPath, '$(GONE)\A' ), 'a macro left in it' );
  Assert.IsFalse( IsCheckableFolder( lptSearchPath, 'C:\A\$(Config)' ), 'a macro at the end' );
  Assert.IsFalse( IsCheckableFolder( lptSearchPath, '..\A' ), 'relative' );
  Assert.IsFalse( IsCheckableFolder( lptPackageDPLOutput, 'C:\A' ), 'the first build makes it' );
  Assert.IsFalse( IsCheckableFolder( lptNamespacePrefixes, 'System' ), 'no folder' );

  var Names         := MakeMacros( [ 'BDSBIN' ] );
  try
    Assert.IsTrue( UsesAnyMacro( '$(BdsBin)\X', Names ) );
    Assert.IsFalse( UsesAnyMacro( '$(BDS)\X', Names ) );
  finally
    Names.Free;
  end;
end;

/// <summary>An analysis that accepts nearly every saving, so that only the rules decide.</summary>
/// <param name="AMacros">The macro table.</param>
/// <param name="AValue">The library path of the one set.</param>
/// <returns>The analysis, run; owned by the caller.</returns>
function AnalysisOf( AMacros: TStrings; const AValue: string ): TPathCompactorAnalysis;
begin
  Result            := MakeAnalysis( AMacros );
  Result.MinNetSaving := 1;
  Result.AddPathSet( 'Win64', lptSearchPath, AValue );
  Result.Analyse;
end;

procedure TTestPathCompactor.TestVariableInAnEntryIsKept;
const
  cByVariable       = '$(LIBROOT)\Packages\Vendor\A;$(LIBROOT)\Packages\Vendor\B;$(LIBROOT)\Packages\Vendor\C';
begin
  var Macros        := MakeMacros( [ 'LIBROOT=D:\Libraries' ] );
  try
    var Analysis    := AnalysisOf( Macros, cByVariable );
    try
      Assert.AreEqual( cByVariable, Analysis.Sets[ 0 ].BuildResult, 'the entries no longer follow LIBROOT' );
      Assert.AreEqual( 0, Integer( Length( Analysis.AcceptedVariables ) ), 'a variable nothing can use' );
    finally
      Analysis.Free;
    end;

    Analysis        := AnalysisOf( Macros, cByVariable + ';D:\Libraries\Packages\Vendor\D;D:\Libraries\Packages\Vendor\E' );
    try
      Assert.AreEqual( cByVariable + ';$(VENDOR)\D;$(VENDOR)\E', Analysis.Sets[ 0 ].BuildResult );
      var Vars      := Analysis.AcceptedVariables;
      Assert.AreEqual( 1, Integer( Length( Vars ) ) );
      Assert.AreEqual( 2, Vars[ 0 ].Occurrences, 'only those that can use it are counted' );
      Assert.AreEqual( 2, Vars[ 0 ].UseCount );
      Assert.AreEqual( Analysis.TotalStoredBefore - Analysis.TotalStoredAfter, Vars[ 0 ].NetSaving );
    finally
      Analysis.Free;
    end;

    // Nor does a variable that exists already, perhaps made by an earlier run: its folder is as fixed as a new one's
    Macros.Add( 'VENDOR=D:\Libraries\Packages\Vendor' );
    Analysis        := AnalysisOf( Macros, cByVariable );
    try
      Assert.AreEqual( cByVariable, Analysis.Sets[ 0 ].BuildResult, 'an existing variable took the place of LIBROOT' );
    finally
      Analysis.Free;
    end;
  finally
    Macros.Free;
  end;
end;

procedure TTestPathCompactor.TestEntriesThatCannotUseAVariableDoNotVote;
const
  cValue            = '$(LIBROOT)\Packages\Vendor\A;$(LIBROOT)\Packages\Vendor\B;D:\Libraries\Packages\Vendor\C';
begin
  var Macros        := MakeMacros( [ 'LIBROOT=D:\Libraries' ] );
  var Analysis      := AnalysisOf( Macros, cValue );
  try
    // LIBROOT is there already, and the two entries that start with it are uses of it
    Assert.AreEqual( '$(LIBROOT)\Packages\Vendor\A;$(LIBROOT)\Packages\Vendor\B;$(LIBROOT)\Packages\Vendor\C',
      Analysis.Sets[ 0 ].BuildResult );
    Assert.AreEqual( 1, Integer( Length( Analysis.AcceptedVariables ) ), 'a new variable for one entry' );
  finally
    Analysis.Free;
    Macros.Free;
  end;
end;

/// <summary>Runs a procedure with another current directory, made for it, and puts the old one back.</summary>
/// <param name="AProc">The procedure; it is given the directory.</param>
procedure InTemporaryDirectory( const AProc: TProc<string> );
begin
  var OldDir        := GetCurrentDir;
  var Folder        := TPath.Combine( TPath.GetTempPath, 'DDevExtCompactor-' + TGUID.NewGuid.ToString );
  Assert.IsTrue( ForceDirectories( Folder ), Folder );
  try
    Assert.IsTrue( SetCurrentDir( Folder ), Folder );
    AProc( GetCurrentDir ); // as Windows gives it, whatever TEMP is written as
  finally
    SetCurrentDir( OldDir );
    RemoveDir( Folder );
  end;
end;

procedure TTestPathCompactor.TestCurrentDirectoryDoesNotCount;
begin
  InTemporaryDirectory(
    procedure( AFolder: string )
    begin
      var Macros    := MakeMacros( [ ] );
      var Analysis  := AnalysisOf( Macros, Format( '%0:s\Alpha;%0:s\Beta;%0:s\Gamma', [ AFolder ] ) );
      try
        var Vars    := Analysis.AcceptedVariables;
        Assert.AreEqual( 1, Integer( Length( Vars ) ), 'proposed anywhere else' );
        Assert.AreEqual( AFolder, Vars[ 0 ].Prefix );
        Assert.AreEqual( 3, Vars[ 0 ].UseCount );
      finally
        Analysis.Free;
        Macros.Free;
      end;
    end );
end;

procedure TTestPathCompactor.TestMacroThatIsNoFolderIsNotReused;
begin
  InTemporaryDirectory(
    procedure( AFolder: string )
    begin
      var Macros    := MakeMacros( [ 'DRIVEONLY=' + Copy( AFolder, 1, 2 ), 'WORD=Sub' ] );
      var Analysis  := AnalysisOf( Macros, Format( '%0:s\Alpha;%0:s\Beta;%0:s\Sub\A;%0:s\Sub\B', [ AFolder ] ) );
      try
        for var Candidate in Analysis.Candidates do
          Assert.IsFalse( Candidate.PreExisting, Candidate.Name + ' was taken for ' + Candidate.Prefix );
      finally
        Analysis.Free;
        Macros.Free;
      end;
      Assert.AreEqual( 'Lib', NormalisePath( 'Lib\' ), 'a relative path has no folder of its own' );
      Assert.AreNotEqual( PathIdentity( 'Lib', 'Lib' ), PathIdentity( AFolder + '\Lib', AFolder + '\Lib' ),
        'a relative path is no duplicate of one below the current directory' );
    end );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestPathCompactor );

end.

