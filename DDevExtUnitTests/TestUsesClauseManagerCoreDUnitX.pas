{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixtures for <c>UsesClauseManagerCore</c> — the RTL-only analysis behind the
/// Uses Clause Manager. Covers the exports database, the interface/implementation identifier
/// usage analyser, and the placement recommendations and source rewrite built on top of them.
/// </summary>
/// <remarks>
/// The core takes its source as text rather than as a file name, and its scan directories from
/// the caller, so every test here runs with no IDE, no project and nothing on disk.
///
/// <c>TUsesClauseRefactorer.Analyze</c> hands the caller two owned <c>TStringList</c> instances
/// per placement, so every test that calls it disposes of them through <c>FreePlacements</c>.
/// The FastMM5 leak gate in the runner turns a missed one into a failure.
/// </remarks>
unit TestUsesClauseManagerCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the unit exports database.</summary>
  [ TestFixture ]
  TTestUnitExportsDatabase = class
  public
    /// <summary>Constants declared in the interface are recorded as ekConst.</summary>
    [ Test ]
    procedure TestInterfaceConstIsExported;
    /// <summary>Procedures and functions are recorded with their own kinds.</summary>
    [ Test ]
    procedure TestRoutineKindsAreDistinguished;
    /// <summary>Declarations below the implementation keyword are not exported.</summary>
    [ Test ]
    procedure TestImplementationDeclarationsAreNotExported;
    /// <summary>A const or var PARAMETER must not be read as a section keyword, or the
    /// routine's return type is recorded as an export of the unit.</summary>
    [ Test ]
    procedure TestParameterModifiersDoNotLeakIntoSectionState;
    /// <summary>A unit that exports nothing is known to export nothing: taken for an unknown unit, it would block every move past
    /// it.</summary>
    [ Test ]
    procedure TestUnitWithNoExportsIsKnown;
    /// <summary>Unit lookup ignores the case of the supplied name.</summary>
    [ Test ]
    procedure TestGetExportsIsCaseInsensitive;
    /// <summary>The reverse lookup maps an identifier back to its declaring unit.</summary>
    [ Test ]
    procedure TestFindUnitsForIdentifier;
    /// <summary>An identifier nothing declares resolves to nil, not an empty list.</summary>
    [ Test ]
    procedure TestFindUnitsForUnknownIdentifierReturnsNil;

    /// <summary>Clear empties both the exports and the reverse lookup.</summary>
    [ Test ]
    procedure TestClearEmptiesDatabase;
    /// <summary>Scanning a path that does not exist is a no-op, not an exception.</summary>
    [ Test ]
    procedure TestScanUnitOfMissingFileIsSilent;
    /// <summary>A nil directory list is tolerated and simply clears the database.</summary>
    [ Test ]
    procedure TestBuildFromDirectoriesAcceptsNil;
    /// <summary>
    /// Proves a second unit of a name already scanned is skipped, not added: the first one found
    /// wins, as it does for the compiler.  It used to raise EListError out of Build Database.
    /// </summary>
    [ Test ]
    procedure TestDuplicateUnitNameFirstOneWins;
    /// <summary>
    /// Proves only declared type names are exported: field types, field and member names,
    /// parameter types and generic parameters inside a type body are not, and the scan resumes
    /// correctly after a forward class, a generic record and a procedural type.
    /// </summary>
    [ Test ]
    procedure TestFieldAndMemberNamesAreNotExported;
    /// <summary>Proves every name of a "A, B: Integer" var list is exported, and the type is not.</summary>
    [ Test ]
    procedure TestVarListNamesAreExported;
    /// <summary>
    /// Proves BuildFromDirectories resolves a relative entry against the base directory, scans a
    /// repeated directory once, and keeps the first unit of a name when two directories hold one.
    /// </summary>
    [ Test ]
    procedure TestBuildFromDirectoriesResolvesRelativeAndSkipsRepeats;
    /// <summary>Only files whose extension is <c>.pas</c> are units: a folder of such a name, or a <c>Foo.pas_old</c> that Windows
    /// finds by its short name, took the place of the real unit further along the path.</summary>
    [ Test ]
    procedure TestBuildFromDirectoriesTakesPascalFilesOnly;
    /// <summary>
    /// Proves ResolveDirectory makes a relative entry absolute under the base, puts a root-relative one on the base's drive
    /// ( not the current drive ), and leaves an absolute one alone.
    /// </summary>
    [ Test ]
    procedure TestResolveDirectory;
    /// <summary>Proves the values of an enumerated type are exported ( fsBold, and one with an explicit ordinal ), not only the type.</summary>
    [ Test ]
    procedure TestEnumValuesAreExported;
    /// <summary>Proves a forward-declared class and an overloaded routine list their unit once: listed twice, the
    /// Decirculariser took the name for one that several units declare, and called a certain use "cannot tell".</summary>
    [ Test ]
    procedure TestRepeatedDeclarationListsItsUnitOnce;
    /// <summary>Proves names spelled like directive words ( ReadOnly, Index ) are exported where they are declared, and that
    /// a calling convention after a procedural type is not taken for a type name.</summary>
    [ Test ]
    procedure TestDirectiveWordNamesAreExported;
    /// <summary>Enumeration values are names of the whole unit wherever the enumeration stands, in a set, an index, a field or a
    /// class ( the compiler was asked ); the fields of a variant part and constant expressions are not.</summary>
    [ Test ]
    procedure TestEnumValuesAreExportedWhereverTheyStand;
    /// <summary>"TFoo = type Integer" declares TFoo only.  It exported Integer too, so every interface that writes Integer
    /// seemed to need the unit.</summary>
    [ Test ]
    procedure TestTypeOfItsOwnExportsItsNameOnly;
    /// <summary>Two headings under a condition with one body between them: the declarations after it were lost, so the unit's use
    /// was not seen.</summary>
    [ Test ]
    procedure TestConditionalHeadingsHideNothing;
    /// <summary>A class that each branch of a condition ends for itself, or a section one branch leaves, hid the declarations
    /// after it, and the unit counted as read completely.</summary>
    [ Test ]
    procedure TestBranchesThatEndABodyHideNothing;
    /// <summary>An <c>end</c> or bracket without a beginning means that something before it was not understood: the unit must
    /// not count as read completely.</summary>
    [ Test ]
    procedure TestEndWithoutABeginningIsIncomplete;
    /// <summary>Over conditions round every one and every two parts of an interface ( headings, members, <c>end;</c>,
    /// declarations, uses clause ): what the unit exports and uses under any of them is known, or the unit is marked
    /// incomplete, and that only when it cannot be read under one of them.</summary>
    [ Test ]
    procedure TestNoConditionHidesAnExport;
    /// <summary>Proves the units the project lists come before the search path: one in a folder that is on no path is known,
    /// and of two copies the listed one, which is the one compiled, is read.</summary>
    [ Test ]
    procedure TestTheProjectsOwnUnitsComeFirst;
    /// <summary>Proves a copy later in the search order never stands in for the unit the compiler takes when that one cannot be
    /// read or is not there: the unit stays unknown, so it is not moved on what the other copy declares.  Once it can be read,
    /// it is known.</summary>
    [ Test ]
    procedure TestNoCopyStandsInForAnUnreadUnit;
    /// <summary>Proves an escaped name is recorded without its escape: <c>&amp;Begin</c> and <c>Unit.Begin</c> are one name.</summary>
    [ Test ]
    procedure TestEscapedNamesAreExportedBare;
  end;

  /// <summary>DUnitX test fixture exercising the identifier usage analyser.</summary>
  [ TestFixture ]
  TTestIdentifierUsageAnalyzer = class
  public
    /// <summary>Units listed in the interface uses clause are captured with that section.</summary>
    [ Test ]
    procedure TestInterfaceUsesAreCaptured;
    /// <summary>Units listed in the implementation uses clause are captured separately.</summary>
    [ Test ]
    procedure TestImplementationUsesAreCaptured;
    /// <summary>An identifier appearing in the interface is recorded against the interface.</summary>
    [ Test ]
    procedure TestInterfaceIdentifierIsRecorded;
    /// <summary>An identifier appearing only below implementation is recorded there.</summary>
    [ Test ]
    procedure TestImplementationIdentifierIsRecorded;
    /// <summary>A qualified Unit.Identifier reference records its qualifying unit.</summary>
    [ Test ]
    procedure TestQualifiedReferenceIsRecorded;
    /// <summary>Clear resets every collection so the analyser can be reused.</summary>
    [ Test ]
    procedure TestClearResetsAllCollections;
  end;

  /// <summary>The placement traps the 2026-12-10 review found ( uses H3, M1, M2 ): each made Apply
  /// move a unit where the build breaks, or silently stops working.</summary>
  [ TestFixture ]
  TTestUsesPlacementTraps = class
  public
    /// <summary>A unit whose file cannot be read is listed as skipped; any other failure while reading is a fault of
    /// ours and ends the scan.  It was listed as an unreadable file.</summary>
    /// <exception cref="EFOpenError">Raised on purpose by the reader the test passes in, as a file that cannot be read.</exception>
    [ Test ]
    procedure TestOnlyUnreadableFilesAreSkipped;
    /// <summary>A unit used in the interface only for an attribute ( [TestFixture] is
    /// TestFixtureAttribute ) stays there: moved down, the compiler only warns ( W1074 ) and drops
    /// the attribute, so a DUnitX suite registers no tests and runs green.</summary>
    [ Test ]
    procedure TestAttributeKeepsUnitInInterface;
    /// <summary>A name the interface declares ( procedure Log ) is no use of a unit that exports
    /// the same name: moving that unit up could make a circular unit reference.</summary>
    [ Test ]
    procedure TestDeclaredNameDoesNotMoveUnitUp;
    /// <summary>A type an interface-clause unit also exports does not move another unit up: the
    /// interface already binds it, and appending the other unit would silently rebind it.</summary>
    [ Test ]
    procedure TestNameAnInterfaceUnitExportsDoesNotMoveUnitUp;
    /// <summary>The control: a type only an implementation-clause unit exports, referenced by the
    /// interface, still moves that unit up.</summary>
    [ Test ]
    procedure TestReferencedTypeStillMovesUnitUp;
    /// <summary>The interface's references leave out every name it declares, also where it is
    /// referenced ( read FValue ), and keep the types it refers to.</summary>
    [ Test ]
    procedure TestInterfaceReferencesLeaveOutDeclaredNames;
    /// <summary>Only a used unit is a qualifier: Self.Count and TAlign.alClient are not, and
    /// recording them hid a real unqualified use of Count or alClient.</summary>
    [ Test ]
    procedure TestOnlyAUsedUnitIsAQualifier;
    /// <summary>Clear empties BuiltFor, so a failed or partial build never passes for a finished one.</summary>
    [ Test ]
    procedure TestClearForgetsWhatTheDatabaseWasBuiltFor;
    /// <summary>ScanUnit takes a unit's text from OnReadSource ( the IDE's open buffer ) in place of
    /// the file on disk, so unsaved interface edits count.</summary>
    [ Test ]
    procedure TestScanUnitReadsThroughOnReadSource;
    /// <summary>The review's harder shapes: a type declared straight after an attribute, an
    /// enumeration's members and a name list split by a directive are declarations; the interface of
    /// a method resolution clause is a reference.</summary>
    [ Test ]
    procedure TestDeclarationShapesFromTheReview;
    /// <summary>Only a name written as an attribute counts for an attribute class: a plain reference
    /// to Count is no use of a unit exporting CountAttribute, so that unit stays below.</summary>
    [ Test ]
    procedure TestOnlyAWrittenAttributeCountsForItsClass;
    /// <summary>A member chain ending in a unit's name ( Form.Controls.Count with "uses Controls" ) is no
    /// qualified reference; System.SysUtils.Format with "uses SysUtils" is.</summary>
    [ Test ]
    procedure TestMemberChainIsNoUnitQualifier;
    /// <summary>A unit the database does not know is never moved because the implementation qualifies it once: what the
    /// interface needs of it ( Exception of System.SysUtils ) cannot be seen, and the moved unit no longer compiled.</summary>
    [ Test ]
    procedure TestUnknownUnitIsNotMovedOnAQualifiedUse;
    /// <summary>A dotted unit is not judged by the exports of a project unit named like its last part: the compiler never
    /// takes Vcl.Graphics for Graphics.pas.</summary>
    [ Test ]
    procedure TestDottedUnitIsNotJudgedByItsLeaf;
    /// <summary>With an interface unit the database does not know, a name may come from there, so no unit moves up for it:
    /// it would silently take the name over ( TBitmap ).</summary>
    [ Test ]
    procedure TestUnknownInterfaceUnitBlocksAMoveUp;
    /// <summary>A unit is not moved down past one that exports the same name, when the implementation uses that name: the
    /// last unit in scope wins, so the call would bind to the moved unit without an error.</summary>
    [ Test ]
    procedure TestMoveDownThatRebindsANameIsNotRecommended;
    /// <summary>The control: with the moved unit already after the other one the winner stays the same, so it moves.</summary>
    [ Test ]
    procedure TestMoveDownThatKeepsTheWinnerIsRecommended;
    /// <summary>Moving past a unit the database does not know cannot be proved to keep every name's meaning, and the reason
    /// names that unit.</summary>
    [ Test ]
    procedure TestMoveDownPastAnUnknownUnitIsNotRecommended;
    /// <summary>One qualified mention of another unit's name ( B.TFoo in the implementation ) does not hide the
    /// unqualified TFoo of the interface, which is A's.</summary>
    [ Test ]
    procedure TestQualifiedMentionDoesNotHideAnUnqualifiedOne;
    /// <summary>An include file in the interface may use any unit, so none is moved out of the interface clause.</summary>
    [ Test ]
    procedure TestIncludeInTheInterfaceBlocksAMoveDown;
    /// <summary>A used unit whose interface includes a file may export more than was seen, so it is not moved.</summary>
    [ Test ]
    procedure TestIncludeInTheUsedUnitBlocksAMoveDown;
    /// <summary>A unit behind a ";" of one branch, or in an include file, is none the analysis knows: passing it can change
    /// what a name means in that build, without any error.</summary>
    [ Test ]
    procedure TestUnitsThatCannotBeSeenBlockEveryMove;
    /// <summary>An interface that uses only an enumeration value spelled like a directive word ( ReadOnly ) keeps its unit.</summary>
    [ Test ]
    procedure TestDirectiveWordValueKeepsUnitInInterface;
    /// <summary>An attribute after a nested bracket in the same list ( [A( [1] ), Keep] ), and one written with its unit,
    /// are seen as attributes too.</summary>
    [ Test ]
    procedure TestEveryAttributeOfAListIsSeen;
    /// <summary>Two units that both declare a helper do not change places: the last helper in scope wins, and no name in
    /// the code shows it.</summary>
    [ Test ]
    procedure TestHelperUnitsDoNotChangePlaces;
    /// <summary>A unit is not moved up past an implementation unit exporting the same name: the implementation's use
    /// would bind to the other one.</summary>
    [ Test ]
    procedure TestMoveUpThatRebindsANameIsNotRecommended;
    /// <summary>A unit whose interface uses the analysed unit, here through another one, is not moved up: that is a
    /// circular unit reference ( F2047 ).</summary>
    [ Test ]
    procedure TestMoveUpThatMakesACircleIsNotRecommended;
    /// <summary>A unit moving down and one moving up in the same analysis change places as well: with a shared name only
    /// one of the two moves is recommended.</summary>
    [ Test ]
    procedure TestOppositeMovesThatRebindAreNotBothRecommended;
    /// <summary>A used unit edited after the database was built is judged on its current text.</summary>
    [ Test ]
    procedure TestUsedUnitEditedSinceTheBuildIsReadAgain;
    /// <summary>The search for a circular reference judges the units behind a used one on their current text too: one that came to
    /// use the analysed unit after the build was missed, and the move up stopped the next compile ( F2047 ).  Each is read once
    /// in an analysis, however many units lead to it.</summary>
    [ Test ]
    procedure TestUnitBehindAUsedOneIsReadAgainOnce;
    /// <summary>A unit behind a used one that can no longer be read leaves the circle open, so the move up is refused and the reason
    /// names it.</summary>
    [ Test ]
    procedure TestUnitBehindAUsedOneThatCannotBeReadRefusesTheMoveUp;
    /// <summary>A unit behind a used one whose interface uses clause may hold a unit that was not seen ( it includes a file, or the
    /// conditions are too many to read it under each ) refuses the move up and is named: the unseen unit may
    /// close the circle.</summary>
    [ Test ]
    procedure TestUnitBehindAUsedOneWithUnseenUsesRefusesTheMoveUp;
    /// <summary>An include file outside the uses clause does not refuse a move: it holds declarations or defines.</summary>
    [ Test ]
    procedure TestIncludeOutsideTheUsesClauseDoesNotRefuseTheMoveUp;
    /// <summary>A hint directive in the heading ( <c>unit Foo platform;</c> ) is no part of the unit's name: with it there the
    /// search for a circular reference found nothing, and the move up stopped the next compile ( F2047 ).</summary>
    [ Test ]
    procedure TestHeadingWithAHintIsKnownByItsName;
    /// <summary>An attribute named like a directive word ( <c>[Default( 5 )]</c> ) holds its unit in the interface: without the
    /// unit the compiler drops the attribute and only warns.  The index parameter of a property is no attribute.</summary>
    [ Test ]
    procedure TestAttributeNamedLikeADirectiveWordIsSeen;
    /// <summary>A name that only a directive of the interface asks for ( <c>{$IF Declared( TFoo )}</c> ) holds the unit there:
    /// after a move the other branch is compiled, without a word.</summary>
    [ Test ]
    procedure TestNameInAnInterfaceDirectiveKeepsTheUnit;
    /// <summary>The reverse: a unit may not move up when the interface asks whether one of its names is declared.</summary>
    [ Test ]
    procedure TestMoveUpThatAnswersADirectiveIsNotRecommended;
    /// <summary>An unfinished unit, whose last class never ends, is not taken for fully known.</summary>
    [ Test ]
    procedure TestUnitThatCannotBeReadToItsEndIsNotPassed;
    /// <summary>The unit an interface needs for a type that stands after a class with an <c>end;</c> in each branch was moved
    /// down, and the unit no longer compiled.</summary>
    [ Test ]
    procedure TestTypeAfterAClassEndedInEachBranchIsSeen;
    /// <summary>Proves an escaped name is the name without the escape on both sides: a unit whose <c>&amp;Object</c> the interface
    /// needs was not seen to be needed there, whether the use is escaped or written with the unit's name.</summary>
    [ Test ]
    procedure TestEscapedNamesMatchTheirUse;
    /// <summary>A name the interface has from <c>System</c> ( <c>THandle</c> ), which every unit sees, is no reason to move up a unit
    /// that declares one too: the variable would change its type and size without a message.</summary>
    [ Test ]
    procedure TestSystemNameDoesNotMoveUnitUp;
    /// <summary>A unit the interface does need is not moved up when it also declares a <c>System</c> name the interface uses.</summary>
    [ Test ]
    procedure TestMoveUpThatReplacesASystemNameIsNotRecommended;
    /// <summary>The name after a dot belongs to what stands before it: <c>TBase.TItem</c> is no reason to move up a unit that has a
    /// TItem of its own.</summary>
    [ Test ]
    procedure TestNestedNameDoesNotMoveUnitUp;
    /// <summary>A unit with an inline routine is not moved down out of the interface of a unit that has inline routines too: the
    /// compiler no longer expands the one inside the other ( H2445 ), nor the outer one in its callers ( H2443 ).</summary>
    [ Test ]
    procedure TestMoveDownThatStopsInlineExpansionIsNotRecommended;
    /// <summary>The control: with inline routines on one side only, the move changes nothing and is recommended.</summary>
    [ Test ]
    procedure TestInlineRoutinesOnOneSideDoNotStopAMoveDown;
  end;

  /// <summary>DUnitX test fixture exercising placement recommendations and the rewrite.</summary>
  [ TestFixture ]
  TTestUsesClauseRefactorer = class
  public
    /// <summary>A unit with start-up code of any kind is left where it is, down or up, and the reason names that code: a move
    /// changes when it runs, which no compiler checks.  The same unit without it moves.</summary>
    [ Test ]
    procedure TestUnitWithStartUpCodeIsNotMoved;
    /// <summary>A unit in the interface clause used only below implementation should move down.</summary>
    [ Test ]
    procedure TestInterfaceUnitUsedOnlyInImplementationMovesDown;
    /// <summary>A unit genuinely used in the interface stays in the interface.</summary>
    [ Test ]
    procedure TestInterfaceUnitUsedInInterfaceStays;
    /// <summary>A unit with no detected usage is left alone and flagged for review.</summary>
    [ Test ]
    procedure TestUnusedUnitIsFlaggedForReview;
    /// <summary>A unit in the implementation clause whose identifiers appear in the interface moves up.</summary>
    [ Test ]
    procedure TestImplementationUnitUsedInInterfaceMovesUp;
    /// <summary>The rewritten source really does relocate the unit between the two clauses.</summary>
    [ Test ]
    procedure TestGenerateRefactoredSourceRelocatesUnit;
    /// <summary>Analysing a source with no uses clause at all yields no placements.</summary>
    [ Test ]
    procedure TestSourceWithoutUsesClauseYieldsNoPlacements;
    /// <summary>
    /// Proves a move edits only the moved entry: a {$IFDEF} block and a comment in the same clause
    /// survive byte for byte, and a missing implementation clause is created.
    /// </summary>
    [ Test ]
    procedure TestConditionalBlockAndCommentSurviveAMove;
    /// <summary>Proves a unit inside a {$IFDEF} block is refused, with the source unchanged and the reason given.</summary>
    [ Test ]
    procedure TestEntryInsideConditionalIsRefused;
    /// <summary>Proves an entry's "in '...'" path moves with it instead of being dropped.</summary>
    [ Test ]
    procedure TestInPathMovesWithItsEntry;
    /// <summary>Proves placements whose unit has since left the clause are refused, not applied blindly.</summary>
    [ Test ]
    procedure TestStalePlacementsAreRefused;
    /// <summary>Proves a unit added to the clause after the analysis survives the rewrite ( it used to be deleted ).</summary>
    [ Test ]
    procedure TestUnitAddedAfterAnalysisSurvives;
    /// <summary>
    /// Proves moving a unit up into an interface with no uses clause creates the clause, and the
    /// emptied implementation clause is removed ( the unit used to vanish from both ).
    /// </summary>
    [ Test ]
    procedure TestMoveUpCreatesInterfaceClause;
    /// <summary>Proves multi-byte UTF-8 text before the clauses does not shift the edits ( byte offsets ).</summary>
    [ Test ]
    procedure TestNonAsciiBeforeClausesKeepsOffsets;
    /// <summary>Proves a dotted unit name moves intact and is found in the database by its full name.</summary>
    [ Test ]
    procedure TestDottedNameMovesIntact;
    /// <summary>Proves an entry appended to a clause whose line would pass 160 characters starts a new line.</summary>
    [ Test ]
    procedure TestLongTargetClauseWraps;
    /// <summary>Proves a program source ( no interface or implementation ) is refused with a reason.</summary>
    [ Test ]
    procedure TestProgramSourceIsRefused;
    /// <summary>
    /// Proves an implementation unit is not recommended for the interface because one of its
    /// classes has an Integer field and the interface uses Integer ( the field type was exported ).
    /// </summary>
    [ Test ]
    procedure TestFieldTypeDoesNotPullUnitIntoInterface;
    /// <summary>
    /// Proves an implementation unit is not recommended for the interface when the interface
    /// reaches the identifier through another unit ( Other.TThing ).
    /// </summary>
    [ Test ]
    procedure TestQualifiedReferenceToAnotherUnitDoesNotCount;
    /// <summary>
    /// Proves a unit whose only interface use is an enumeration value ( [fsBold] ) stays in the
    /// interface clause; moving it down made the interface fail to compile ( E2003 ).
    /// </summary>
    [ Test ]
    procedure TestEnumValueKeepsUnitInInterface;
    /// <summary>
    /// Proves an "IFoo = interface" type in the implementation section does not switch the analyser
    /// back to the interface section.
    /// </summary>
    [ Test ]
    procedure TestInterfaceTypeInImplementationKeepsSection;
    /// <summary>Proves no uses clause is created after an include directive that may hold the section's clause.</summary>
    [ Test ]
    procedure TestIncludeBeforeSectionIsRefused;
    /// <summary>Proves text inserted into an LF-only buffer uses LF, not CRLF.</summary>
    [ Test ]
    procedure TestLineFeedBufferGetsLineFeeds;
    /// <summary>Proves a trailing "//" comment on a moved entry's own line goes with the entry into its new clause: it was
    /// deleted with the line, without a word.</summary>
    [ Test ]
    procedure TestTrailingLineCommentGoesWithItsEntry;
    /// <summary>The comment of a moved entry stands behind it wherever it lands: first or last in a clause, in one that is
    /// created or whose own units all leave, and beside others that move.  The "," or ";" never ends up inside it, and a
    /// comment of the unit that was last goes on describing that one.</summary>
    [ Test ]
    procedure TestLineCommentLandsBehindItsEntry;
    /// <summary>Where the comment has no place ( the target lists the unit already, or code follows its ";" on the line ), the
    /// move is refused with the reason, and nothing changes.</summary>
    [ Test ]
    procedure TestLineCommentWithoutAPlaceIsRefused;
    /// <summary>Proves a trailing "//" comment that shares its line with more than the entry makes the move refuse.</summary>
    [ Test ]
    procedure TestTrailingLineCommentOnSharedLineIsRefused;
    /// <summary>A comment on a line of its own between two entries that leave describes neither: it must not go with
    /// them.</summary>
    [ Test ]
    procedure TestCommentLineBetweenLeavingEntriesIsKept;
    /// <summary>A comment that closes an entry's line, or stands between it and its comma, describes that entry: a move that would
    /// leave it behind the entry before, or before the next one, is refused.  One that stands before the next entry on its
    /// line describes that one, and stays.</summary>
    [ Test ]
    procedure TestACommentIsNotLeftDescribingAnotherUnit;
    /// <summary>Proves a unit moved down is put before the implementation's own units, also when the first of them is
    /// conditional: last in the clause, it would win every name it shares with one of them.</summary>
    [ Test ]
    procedure TestMovedDownUnitGoesFirst;
    /// <summary>A comment or directive may stand directly after "uses": the moved unit was glued to the word, which the
    /// compiler cannot read.</summary>
    [ Test ]
    procedure TestMovedUnitIsNotGluedToUses;
    /// <summary>One unit moves up with the comment of its line while another moves down to its place: the two edits collided and
    /// both moves were refused.</summary>
    [ Test ]
    procedure TestMovesInBothDirectionsAtOnePlace;
    /// <summary>One unit moves up from above a comment line while another moves down to its place: the comment, which
    /// describes the unit below it, ended up behind the one that came in.</summary>
    [ Test ]
    procedure TestCommentAboveAUnitStaysAboveIt;
    /// <summary>A // comment that goes on in the line below was split by a move: its second line ended up beside another unit.
    /// Such a move is refused, and a comment that belongs to the next unit still stops none.</summary>
    [ Test ]
    procedure TestCommentOverTwoLinesIsNotSplit;
    /// <summary>Proves what opens without an <c>end</c> of its own is not taken for a block: each case made the whole unit
    /// count as one that runs start-up code, so that it was never recommended for a move.  Real blocks behind the same
    /// declarations are still found.</summary>
    [ Test ]
    procedure TestInitializationBlockIsNotGuessed;
    /// <summary>Proves an initialization block is found when conditional branches each close it, when there are two endings,
    /// when an include file may hold it and when text follows the final <c>end.</c>: missed, the unit was recommended for a
    /// move that changes the order of the start-up code.  Units without one are still told apart.</summary>
    [ Test ]
    procedure TestInitializationBlockBehindDirectives;
    /// <summary>A unit the target lists only under a condition is not there under the others: taking it out of the other
    /// clause left the unit without it.</summary>
    [ Test ]
    procedure TestUnitListedUnderAConditionInTheTargetIsRefused;
    /// <summary>The same when the condition holds the whole target clause, or chooses between two of them.</summary>
    [ Test ]
    procedure TestUnitInAConditionalTargetClauseIsRefused;
    /// <summary>With an <c>implementation</c> in each branch, what one of them declares before it was judged as code of the
    /// implementation.</summary>
    [ Test ]
    procedure TestConditionalHeadingIsRefused;
    /// <summary>The check itself, on edits none of the planners makes: an entry that leaves its block, and a block that is
    /// left with a comma in one branch only.</summary>
    [ Test ]
    procedure TestEditCheckSeesEveryBuild;
    /// <summary>Over conditions round every one and every two parts of a unit ( headings, whole clauses, halves of a clause,
    /// declarations ): a planned move is right under every definition of their symbols.</summary>
    [ Test ]
    procedure TestMovesAreRightUnderEveryCondition;
    /// <summary>Conditions that hold other units only do not have to be tried against each other: a clause with thirty of them
    /// is changed like any other.</summary>
    [ Test ]
    procedure TestManyConditionalEntriesDoNotStopAMove;
    /// <summary>A block that asks for a compiler switch holds the same units before and after an edit, wherever the edit
    /// is.  One that asks what is declared may not, as the edit changes that: the refusal says so.</summary>
    [ Test ]
    procedure TestOnlyAQuestionTheEditCanAnswerIsRefused;
    /// <summary>Over every layout of the two clauses and every set of moves: the result read again has exactly the wanted units
    /// in both clauses, and every other token, comment and directive it had.</summary>
    [ Test ]
    procedure TestEveryLayoutKeepsTheUnitReadable;
  end;

  /// <summary>The line above the list of placements.</summary>
  [ TestFixture ]
  TTestPlacementSummary = class
  public
    /// <summary>Only the units whose recommended clause differs from their present one count as moves, in either direction.  The
    /// line used to give the number of units alone.</summary>
    [ Test ]
    procedure TestCountsTheMoves;
    /// <summary>With nothing to move the line says so, rather than leaving the user to read every row.</summary>
    [ Test ]
    procedure TestSaysWhenNothingMoves;
    /// <summary>A unit without uses clauses has no rows to explain the empty list, so the line does.</summary>
    [ Test ]
    procedure TestSaysWhenNoUnitIsUsed;
    /// <summary>A project or package has no two clauses, so the line does not say that it "uses no other unit".</summary>
    [ Test ]
    procedure TestSaysWhenItIsNoUnit;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.IOUtils,
  UsesClauseManagerCore, DelphiLexer, UsesClauseShapes;

{ ---------------------------------------------------------------------------
  Helpers
  --------------------------------------------------------------------------- }

/// <summary>Joins the supplied lines with CRLF and returns them as UTF-8 source text.</summary>
function Src( const ALines: array of string ): UTF8String;
var
  sb                : TStringBuilder;
  I                 : Integer;
begin
  sb                := TStringBuilder.Create;
  try
    for I := Low( ALines ) to High( ALines ) do
      sb.Append( ALines[ I ] ).Append( sLineBreak );
    Result          := UTF8Encode( sb.ToString );
  finally
    sb.Free;
  end;
end;

/// <summary>Releases the two TStringList instances each placement hands to the caller.</summary>
procedure FreePlacements( const APlacements: TArray<TUnitPlacement> );
var
  P                 : TUnitPlacement;
begin
  for P in APlacements do
  begin
    P.IdentifiersUsedInInterface.Free;
    P.IdentifiersUsedInImplementation.Free;
  end;
end;

/// <summary>Finds the placement for a named unit; fails the test when it is absent.</summary>
function PlacementFor( const APlacements: TArray<TUnitPlacement>;
  const AUnitName: string ): TUnitPlacement;
var
  P                 : TUnitPlacement;
begin
  for P in APlacements do
    if SameText( P.UnitName, AUnitName ) then
      Exit( P );
  Assert.Fail( 'No placement returned for unit ' + AUnitName );
  Result            := Default( TUnitPlacement );
end;

/// <summary>True when the unit declares the identifier with the given kind.</summary>
function HasExport( ADB: TUnitExportsDatabase; const AUnitName, AIdentifier: string;
  AKind: TExportKind ): Boolean;
var
  L                 : TList<TUnitExport>;
  E                 : TUnitExport;
begin
  Result            := False;
  L                 := ADB.GetExports( AUnitName );
  if L = nil then
    Exit;
  for E in L do
    if SameText( E.Identifier, AIdentifier ) and ( E.Kind = AKind ) then
      Exit( True );
end;

{ TTestUnitExportsDatabase }

procedure TTestUnitExportsDatabase.TestInterfaceConstIsExported;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'AppConsts', 'AppConsts.pas', Src( [
          'unit AppConsts;', 'interface', 'const', '  APP_TITLE = 1;', 'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'AppConsts', 'APP_TITLE', ekConst ),
      'APP_TITLE should be recorded as a const export' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestRoutineKindsAreDistinguished;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Helpers', 'Helpers.pas', Src( [
          'unit Helpers;', 'interface',
          'procedure DoThing;',
          'function GetThing: Integer;',
          'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Helpers', 'DoThing', ekProcedure ),
      'DoThing should be recorded as a procedure' );
    Assert.IsTrue( HasExport( DB, 'Helpers', 'GetThing', ekFunction ),
      'GetThing should be recorded as a function' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestImplementationDeclarationsAreNotExported;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Hidden', 'Hidden.pas', Src( [
          'unit Hidden;', 'interface',
          'const', '  PUBLIC_VALUE = 1;',
          'implementation',
          'const', '  PRIVATE_VALUE = 2;',
          'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Hidden', 'PUBLIC_VALUE', ekConst ),
      'the interface constant should be exported' );
    Assert.IsFalse( HasExport( DB, 'Hidden', 'PRIVATE_VALUE', ekConst ),
      'an implementation-section constant must not be exported' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestParameterModifiersDoNotLeakIntoSectionState;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Parsing', 'Parsing.pas', Src( [
          'unit Parsing;', 'interface',
          'function ParseValue( const AName: string; var AValue: string ): Boolean;',
          'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Parsing', 'ParseValue', ekFunction ),
      'the function itself is exported' );
    Assert.IsFalse( HasExport( DB, 'Parsing', 'Boolean', ekVar ),
      'the return type must NOT be recorded as a var export - the "var AValue" parameter'
      + ' must not put the scanner into a var section' );
    Assert.IsFalse( HasExport( DB, 'Parsing', 'Boolean', ekConst ),
      'nor as a const export, via the "const AName" parameter' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestUnitWithNoExportsIsKnown;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Empty', 'Empty.pas', Src( [
          'unit Empty;', 'interface', 'implementation', 'end.' ] ) );
    Assert.AreEqual( 1, DB.UnitCount, 'the unit was scanned' );
    Assert.IsNotNull( DB.GetExports( 'Empty' ), 'so it is known' );
    Assert.AreEqual<Integer>( 0, DB.GetExports( 'Empty' ).Count, 'to export nothing' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestGetExportsIsCaseInsensitive;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'MixedCase', 'MixedCase.pas', Src( [
          'unit MixedCase;', 'interface', 'const', '  VALUE = 1;', 'implementation', 'end.' ] ) );
    Assert.IsNotNull( DB.GetExports( 'MIXEDCASE' ), 'upper-case lookup should succeed' );
    Assert.IsNotNull( DB.GetExports( 'mixedcase' ), 'lower-case lookup should succeed' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestFindUnitsForIdentifier;
var
  DB                : TUnitExportsDatabase;
  Units             : TStringList;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Provider', 'Provider.pas', Src( [
          'unit Provider;', 'interface', 'procedure UniqueRoutine;', 'implementation', 'end.' ] ) );
    Units           := DB.FindUnitsForIdentifier( 'UniqueRoutine' );
    Assert.IsNotNull( Units, 'the identifier should be in the reverse lookup' );
    Assert.IsTrue( Units.IndexOf( 'Provider' ) >= 0, 'Provider should be listed as the declaring unit' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestFindUnitsForUnknownIdentifierReturnsNil;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    Assert.IsNull( DB.FindUnitsForIdentifier( 'NothingDeclaresThis' ),
      'an unknown identifier should resolve to nil' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestClearEmptiesDatabase;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Provider', 'Provider.pas', Src( [
          'unit Provider;', 'interface', 'procedure UniqueRoutine;', 'implementation', 'end.' ] ) );
    Assert.AreEqual( 1, DB.UnitCount, 'the unit should be stored before Clear' );

    DB.Clear;

    Assert.AreEqual( 0, DB.UnitCount, 'Clear should empty the exports' );
    Assert.IsNull( DB.FindUnitsForIdentifier( 'UniqueRoutine' ),
      'Clear should empty the reverse lookup too' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestScanUnitOfMissingFileIsSilent;
var
  DB                : TUnitExportsDatabase;
  Probe             : TProc;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    Probe           :=
      procedure
      begin
        DB.ScanUnit( 'X:\no\such\directory\NoSuchUnit.pas' );
      end;
    Assert.WillNotRaiseAny( Probe, 'scanning a missing file should be a silent no-op' );
    Assert.AreEqual( 0, DB.UnitCount, 'nothing should have been added' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestBuildFromDirectoriesAcceptsNil;
var
  DB                : TUnitExportsDatabase;
  Probe             : TProc;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Provider', 'Provider.pas', Src( [
          'unit Provider;', 'interface', 'procedure UniqueRoutine;', 'implementation', 'end.' ] ) );
    Probe           :=
      procedure
      begin
        DB.BuildFromDirectories( nil, nil );
      end;
    Assert.WillNotRaiseAny( Probe, 'a nil directory list should be tolerated' );
    Assert.AreEqual( 0, DB.UnitCount, 'it should still have cleared the database' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestDuplicateUnitNameFirstOneWins;
var
  DB                : TUnitExportsDatabase;
  Probe             : TProc;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Utils', 'A\Utils.pas', Src( [
          'unit Utils;', 'interface', 'procedure FromA;', 'implementation', 'end.' ] ) );
    Probe           :=
      procedure
      begin
        DB.ScanSource( 'Utils', 'B\Utils.pas', Src( [
              'unit Utils;', 'interface', 'procedure FromB;', 'implementation', 'end.' ] ) );
      end;
    Assert.WillNotRaiseAny( Probe, 'a second unit of the same name must not raise' );
    Assert.AreEqual( 1, DB.UnitCount, 'the name is stored once' );
    Assert.IsTrue( HasExport( DB, 'Utils', 'FromA', ekProcedure ), 'the first unit found is the one kept' );
    Assert.IsFalse( HasExport( DB, 'Utils', 'FromB', ekProcedure ), 'the second one is skipped' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestFieldAndMemberNamesAreNotExported;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Shapes', 'Shapes.pas', Src( [
          'unit Shapes;', 'interface', 'uses Classes;', 'type',
          '  TFoo = class( TObject )',
          '    FCount: Integer;',
          '    FList: TStringList;',
          '    procedure Run( A: Integer );',
          '    property Count: Integer read FCount;',
          '  end;',
          '  TFwd = class;',
          '  TBar<T> = record',
          '    Value: T;',
          '  end;',
          '  TProc = procedure( A: Integer ) of object;',
          '  TAfter = Integer;',
          'implementation', 'end.' ] ) );
    for var Name in [ 'TFoo', 'TFwd', 'TBar', 'TProc', 'TAfter' ] do
      Assert.IsTrue( HasExport( DB, 'Shapes', Name, ekType ), Name + ' is a declared type and must be exported' );
    for var Name in [ 'Integer', 'TStringList', 'TObject', 'FCount', 'FList', 'Run', 'Count', 'Value', 'T', 'A' ] do
      Assert.IsNull( DB.FindUnitsForIdentifier( Name ), Name + ' is not declared by Shapes and must not be exported' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestVarListNamesAreExported;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Globals', 'Globals.pas', Src( [
          'unit Globals;', 'interface', 'var', '  First, Second: Integer;', 'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Globals', 'First', ekVar ), 'the first name of the list is exported' );
    Assert.IsTrue( HasExport( DB, 'Globals', 'Second', ekVar ), 'and so is the second' );
    Assert.IsNull( DB.FindUnitsForIdentifier( 'Integer' ), 'the type of the list is not' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestBuildFromDirectoriesTakesPascalFilesOnly;
begin
  var sBase         := TPath.Combine( TPath.GetTempPath, 'DDevExtUses' + TGUID.NewGuid.ToString );
  var oDirs         := TStringList.Create;
  var DB            := TUnitExportsDatabase.Create;
  try
    TDirectory.CreateDirectory( TPath.Combine( sBase, 'first\Thing.pas' ) );
    TDirectory.CreateDirectory( TPath.Combine( sBase, 'second' ) );
    TFile.WriteAllText( TPath.Combine( sBase, 'first\Other.pas_old' ), 'unit Other; interface const cOld = 1; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sBase, 'second\Thing.pas' ), 'unit Thing; interface const cThing = 1; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sBase, 'second\Other.pas' ), 'unit Other; interface const cNew = 1; implementation end.' );
    oDirs.Add( 'first' );
    oDirs.Add( 'second' );
    DB.BuildFromDirectories( oDirs, nil, sBase );
    Assert.AreEqual( 2, DB.UnitCount );
    Assert.IsNotNull( DB.FindUnitsForIdentifier( 'cThing' ), 'the unit behind the folder' );
    Assert.IsNotNull( DB.FindUnitsForIdentifier( 'cNew' ), 'the unit behind the old copy' );
  finally
    DB.Free;
    oDirs.Free;
    TDirectory.Delete( sBase, True );
  end;
end;

procedure TTestUnitExportsDatabase.TestBuildFromDirectoriesResolvesRelativeAndSkipsRepeats;
var
  DB                : TUnitExportsDatabase;
  Base              : string;
  Dirs              : TStringList;
  Probe             : TProc;

  procedure WriteUnit( const ADir, AName, ARoutine: string );
  begin
    TDirectory.CreateDirectory( TPath.Combine( Base, ADir ) );
    TFile.WriteAllText( TPath.Combine( TPath.Combine( Base, ADir ), AName + '.pas' ),
      'unit ' + AName + ';'#13#10'interface'#13#10'procedure ' + ARoutine + ';'#13#10'implementation'#13#10'end.'#13#10,
      TEncoding.UTF8 );
  end;

begin
  Base              := TPath.Combine( TPath.GetTempPath, 'DDevExtUCM_' + TGUID.NewGuid.ToString.Substring( 1, 8 ) );
  DB                := TUnitExportsDatabase.Create;
  Dirs              := TStringList.Create;
  try
    WriteUnit( 'First', 'Utils', 'FromFirst' );
    WriteUnit( 'Second', 'Utils', 'FromSecond' );
    WriteUnit( 'Second', 'Extra', 'ExtraRoutine' );
    Dirs.Add( 'First' );
    Dirs.Add( '.\First\' );
    Dirs.Add( 'Second' );
    Probe           :=
      procedure
      begin
        DB.BuildFromDirectories( Dirs, nil, Base );
      end;
    Assert.WillNotRaiseAny( Probe, 'a repeated directory and a repeated unit name must not raise' );
    Assert.AreEqual( 2, DB.UnitCount, 'Utils once and Extra' );
    Assert.IsTrue( HasExport( DB, 'Utils', 'FromFirst', ekProcedure ),
      'relative entries resolve against the base, and the first Utils wins' );
    Assert.IsFalse( HasExport( DB, 'Utils', 'FromSecond', ekProcedure ), 'the second Utils is skipped' );
    Assert.IsTrue( HasExport( DB, 'Extra', 'ExtraRoutine', ekProcedure ), 'the rest of the second directory is still scanned' );
  finally
    Dirs.Free;
    DB.Free;
    if TDirectory.Exists( Base ) then
      TDirectory.Delete( Base, True );
  end;
end;

procedure TTestUnitExportsDatabase.TestTheProjectsOwnUnitsComeFirst;
var
  Base              : string;

  function WriteUnit( const ADir, AName, ARoutine: string ): string;
  begin
    TDirectory.CreateDirectory( TPath.Combine( Base, ADir ) );
    Result          := TPath.Combine( TPath.Combine( Base, ADir ), AName + '.pas' );
    TFile.WriteAllText( Result, 'unit ' + AName + ';'#13#10'interface'#13#10'procedure ' + ARoutine + ';'#13#10'implementation'#13#10'end.'#13#10,
      TEncoding.UTF8 );
  end;

begin
  Base              := TPath.Combine( TPath.GetTempPath, 'DDevExtUCM_' + TGUID.NewGuid.ToString.Substring( 1, 8 ) );
  var DB            := TUnitExportsDatabase.Create;
  var Dirs          := TStringList.Create;
  try
    WriteUnit( 'Lib', 'Utils', 'Stale' );
    WriteUnit( 'Lib', 'Extra', 'ExtraRoutine' );
    var sListed     := WriteUnit( 'Shared', 'Utils', 'Compiled' );
    var sElsewhere  := WriteUnit( 'Shared', 'Elsewhere', 'FarRoutine' );
    Dirs.Add( 'Lib' );
    DB.BuildFromDirectories( Dirs, nil, Base, [ sListed, sElsewhere ] );
    Assert.IsTrue( HasExport( DB, 'Elsewhere', 'FarRoutine', ekProcedure ), 'a listed unit outside the search path is known' );
    Assert.IsTrue( HasExport( DB, 'Utils', 'Compiled', ekProcedure ), 'the listed copy is read' );
    Assert.IsFalse( HasExport( DB, 'Utils', 'Stale', ekProcedure ), 'the copy on the search path is not' );
    Assert.IsTrue( HasExport( DB, 'Extra', 'ExtraRoutine', ekProcedure ), 'the search path is still scanned' );
  finally
    Dirs.Free;
    DB.Free;
    if TDirectory.Exists( Base ) then
      TDirectory.Delete( Base, True );
  end;
end;

procedure TTestUnitExportsDatabase.TestNoCopyStandsInForAnUnreadUnit;
var
  Base              : string;

  function WriteUnit( const ADir, ARoutine: string ): string;
  begin
    TDirectory.CreateDirectory( TPath.Combine( Base, ADir ) );
    Result          := TPath.Combine( TPath.Combine( Base, ADir ), 'Utils.pas' );
    TFile.WriteAllText( Result, 'unit Utils;'#13#10'interface'#13#10'procedure ' + ARoutine + ';'#13#10'implementation'#13#10'end.'#13#10,
      TEncoding.UTF8 );
  end;

begin
  Base              := TPath.Combine( TPath.GetTempPath, 'DDevExtUCM_' + TGUID.NewGuid.ToString.Substring( 1, 8 ) );
  var DB            := TUnitExportsDatabase.Create;
  var Dirs          := TStringList.Create;
  try
    WriteUnit( 'Lib', 'Stale' );
    var sListed     := WriteUnit( 'Shared', 'Compiled' );
    Dirs.Add( 'Lib' );
    var oLock       := TFileStream.Create( sListed, fmOpenRead or fmShareExclusive );
    try
      DB.BuildFromDirectories( Dirs, nil, Base, [ sListed ] );
      Assert.IsTrue( DB.FindUnit( 'Utils' ) = nil, 'the listed unit is locked: the copy on the search path is not what is compiled' );
      Assert.AreEqual<Integer>( 1, DB.SkippedFiles.Count, 'and it is named as unread' );

      var R         := TUsesClauseRefactorer.Create( DB );
      try
        var Placements := R.Analyze( Src( [ 'unit Subject;', 'interface', 'uses Utils;', 'implementation', 'procedure Local;', 'begin',
              '  Stale;', 'end;', 'end.' ] ) );
        try
          Assert.IsTrue( Placements[ 0 ].RecommendedSection = usInterface, 'not moved: ' + Placements[ 0 ].Reason );
        finally
          FreePlacements( Placements );
        end;
      finally
        R.Free;
      end;

      Dirs.Insert( 0, 'Shared' );
      DB.BuildFromDirectories( Dirs, nil, Base );
      Assert.IsTrue( DB.FindUnit( 'Utils' ) = nil, 'the first on the search path is locked' );
    finally
      oLock.Free;
    end;

    DB.ScanUnit( sListed );
    Assert.IsTrue( HasExport( DB, 'Utils', 'Compiled', ekProcedure ), 'the same file, once it can be read' );

    Dirs.Delete( 0 );
    DB.BuildFromDirectories( Dirs, nil, Base, [ TPath.Combine( Base, 'Gone\Utils.pas' ) ] );
    Assert.IsTrue( DB.FindUnit( 'Utils' ) = nil, 'the listed unit is not there' );
    DB.BuildFromDirectories( Dirs, nil, Base );
    Assert.IsTrue( HasExport( DB, 'Utils', 'Stale', ekProcedure ), 'the next build starts afresh' );
  finally
    Dirs.Free;
    DB.Free;
    if TDirectory.Exists( Base ) then
      TDirectory.Delete( Base, True );
  end;
end;

procedure TTestUnitExportsDatabase.TestEscapedNamesAreExportedBare;
begin
  var DB            := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Words', 'Words.pas', Src( [ 'unit Words;', 'interface', 'uses &Other.&Unit;', 'type &Object = class end;',
          'procedure &Begin;', 'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Words', 'Begin', ekProcedure ), 'the routine' );
    Assert.IsTrue( HasExport( DB, 'Words', 'Object', ekType ), 'the class' );
    Assert.IsTrue( DB.FindUnitsForIdentifier( 'begin' ) <> nil, 'found by its name' );
    Assert.IsTrue( DB.FindUnit( 'Words' ).InterfaceUses.IndexOf( 'Other.Unit' ) >= 0, 'the unit it uses' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestResolveDirectory;
begin
  Assert.AreEqual( 'C:\Base\Sub', TUnitExportsDatabase.ResolveDirectory( ' Sub\ ', 'C:\Base' ), False,
    'a relative entry is resolved under the base directory' );
  Assert.AreEqual( 'C:\Base', TUnitExportsDatabase.ResolveDirectory( 'Sub\..', 'C:\Base' ), False,
    'and normalised' );
  Assert.AreEqual( 'D:\Lib', TUnitExportsDatabase.ResolveDirectory( 'D:\Lib', 'C:\Base' ), False,
    'an absolute entry is left alone' );
  Assert.AreEqual( '', TUnitExportsDatabase.ResolveDirectory( '   ', 'C:\Base' ), False,
    'a blank entry resolves to nothing' );
  // The base is on a drive that is not the current one, so the IDE's current drive cannot pass for it
  Assert.AreEqual( 'Q:\Lib', TUnitExportsDatabase.ResolveDirectory( '\Lib', 'Q:\Base\Proj' ), False,
    'a root-relative entry is on the base directory''s drive' );
end;

{ TTestIdentifierUsageAnalyzer }

procedure TTestIdentifierUsageAnalyzer.TestInterfaceUsesAreCaptured;
var
  A                 : TIdentifierUsageAnalyzer;
  Found             : Boolean;
  U                 : TUsedUnitInfo;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [
          'unit Subject;', 'interface', 'uses SysUtils, Classes;', 'implementation', 'end.' ] ) );
    Found           := False;
    for U in A.InterfaceUsedUnits do
      if SameText( U.UnitName, 'Classes' ) then
      begin
        Found       := True;
        Assert.IsTrue( U.Section = usInterface, 'Classes should be marked as an interface use' );
      end;
    Assert.IsTrue( Found, 'Classes should appear in the interface uses list' );
  finally
    A.Free;
  end;
end;

procedure TTestIdentifierUsageAnalyzer.TestImplementationUsesAreCaptured;
var
  A                 : TIdentifierUsageAnalyzer;
  Found             : Boolean;
  U                 : TUsedUnitInfo;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation', 'uses Dialogs;', 'end.' ] ) );
    Found           := False;
    for U in A.ImplementationUsedUnits do
      if SameText( U.UnitName, 'Dialogs' ) then
        Found       := True;
    Assert.IsTrue( Found, 'Dialogs should appear in the implementation uses list' );

    for U in A.InterfaceUsedUnits do
      Assert.IsFalse( SameText( U.UnitName, 'Dialogs' ),
        'Dialogs must not also be listed as an interface use' );
  finally
    A.Free;
  end;
end;

procedure TTestIdentifierUsageAnalyzer.TestInterfaceIdentifierIsRecorded;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'type', '  TThing = class( TComponent )', '  end;',
          'implementation', 'end.' ] ) );
    Assert.IsTrue( A.InterfaceIdentifiers.IndexOf( 'TComponent' ) >= 0,
      'TComponent is referenced in the interface and should be recorded there' );
  finally
    A.Free;
  end;
end;

procedure TTestIdentifierUsageAnalyzer.TestImplementationIdentifierIsRecorded;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation',
          'procedure Local;', 'var', '  L: TStringList;', 'begin', '  L := nil;', 'end;',
          'end.' ] ) );
    Assert.IsTrue( A.ImplementationIdentifiers.IndexOf( 'TStringList' ) >= 0,
      'TStringList appears only below implementation and should be recorded there' );
    Assert.IsTrue( A.InterfaceIdentifiers.IndexOf( 'TStringList' ) < 0,
      'and must not be recorded as an interface identifier' );
  finally
    A.Free;
  end;
end;

procedure TTestIdentifierUsageAnalyzer.TestQualifiedReferenceIsRecorded;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [
          'unit Subject;', 'interface', 'implementation', 'uses SysUtils;',
          'procedure Local;', 'begin', '  SysUtils.FreeAndNil( Obj );', 'end;',
          'end.' ] ) );
    Assert.IsTrue( A.ImplementationQualified.IndexOf( 'SysUtils.FreeAndNil' ) >= 0, 'the qualified reference is recorded with its unit' );
    Assert.IsTrue( A.ImplementationUnqualified.IndexOf( 'FreeAndNil' ) < 0, 'and is no unqualified use' );
  finally
    A.Free;
  end;
end;

procedure TTestIdentifierUsageAnalyzer.TestClearResetsAllCollections;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Classes;', 'implementation', 'end.' ] ) );
    Assert.IsTrue( A.InterfaceUsedUnits.Count > 0, 'there should be something to clear' );

    A.Clear;

    Assert.AreEqual<Integer>( 0, A.InterfaceUsedUnits.Count, 'interface uses should be cleared' );
    Assert.AreEqual<Integer>( 0, A.ImplementationUsedUnits.Count, 'implementation uses should be cleared' );
    Assert.AreEqual( 0, A.InterfaceIdentifiers.Count, 'interface identifiers should be cleared' );
    Assert.AreEqual( 0, A.ImplementationIdentifiers.Count, 'implementation identifiers should be cleared' );
    Assert.AreEqual( 0, A.ImplementationQualified.Count, 'qualified references should be cleared' );
  finally
    A.Free;
  end;
end;

{ TTestUsesPlacementTraps }

/// <summary>Analyses ASource against a database of the given units and returns AUnit's placement.</summary>
/// <param name="AUnits">Pairs of unit name and one-line interface declarations.</param>
/// <param name="ASource">The subject unit.</param>
/// <param name="AUnit">The used unit whose placement is wanted.</param>
/// <param name="AReason">Receives the placement's reason.</param>
/// <param name="AInterfaceUse">Receives the identifiers credited to the interface, joined with "|".</param>
/// <returns>The recommended section.</returns>
function PlacementOf( const AUnits: array of string; const ASource: array of string; const AUnit: string;
  out AReason, AInterfaceUse: string ): TUsesSection;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  I                 : Integer;
begin
  DB                := TUnitExportsDatabase.Create;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    I               := Low( AUnits );
    while I < High( AUnits ) do
    begin
      DB.ScanSource( AUnits[ I ], AUnits[ I ] + '.pas', Src( [ 'unit ' + AUnits[ I ] + ';', 'interface',
            AUnits[ I + 1 ], 'implementation', 'end.' ] ) );
      Inc( I, 2 );
    end;
    Placements      := R.Analyze( Src( ASource ) );
    try
      var P         := PlacementFor( Placements, AUnit );
      AReason       := P.Reason;
      AInterfaceUse := string.Join( '|', P.IdentifiersUsedInInterface.ToStringArray );
      Result        := P.RecommendedSection;
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestAttributeKeepsUnitInInterface;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Attrs', 'type TestFixtureAttribute = class end; procedure Check;' ],
      [ 'unit Subject;', 'interface', 'uses Attrs;', 'type', '  [ TestFixture ]', '  TFoo = class', '  end;',
        'implementation', 'procedure Local;', 'begin', '  Check;', 'end;', 'end.' ],
      'Attrs', sReason, sUse ) = usInterface, 'the attribute is a use in the interface: ' + sReason );
  Assert.IsTrue( Pos( 'TestFixtureAttribute', sUse ) > 0, 'credited to the attribute class: ' + sUse );
end;

procedure TTestUsesPlacementTraps.TestEscapedNamesMatchTheirUse;
var
  sReason, sUse     : string;
begin
  for var sName in [ '&Object', 'Words.Object', '&Words.&Object' ] do
  begin
    Assert.IsTrue( PlacementOf( [ 'Words', 'type &Object = class end;' ],
        [ 'unit Subject;', 'interface', 'uses &Words;', 'procedure Show( W: ' + sName + ' );', 'implementation', 'end.' ],
        'Words', sReason, sUse ) = usInterface, sName + ': ' + sReason );
    Assert.Contains( sUse, 'Object', sName );
    Assert.IsFalse( sUse.Contains( '&' ), sUse );
  end;
end;

procedure TTestUsesPlacementTraps.TestDeclaredNameDoesNotMoveUnitUp;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Logger', 'procedure Log; procedure Flush;' ],
      [ 'unit Subject;', 'interface', 'procedure Log( const AText: string );',
        'implementation', 'uses Logger;', 'procedure Log( const AText: string );', 'begin', '  Flush;', 'end;', 'end.' ],
      'Logger', sReason, sUse ) = usImplementation, 'the interface declares its own Log: ' + sReason + ' / ' + sUse );
end;

procedure TTestUsesPlacementTraps.TestNameAnInterfaceUnitExportsDoesNotMoveUnitUp;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Base', 'type TSettings = class end;', 'Other', 'type TSettings = class end; procedure OtherThing;' ],
      [ 'unit Subject;', 'interface', 'uses Base;', 'procedure Load( S: TSettings );',
        'implementation', 'uses Other;', 'procedure Load( S: TSettings );', 'begin', '  OtherThing;', 'end;', 'end.' ],
      'Other', sReason, sUse ) = usImplementation, 'Base already gives the interface its TSettings: ' + sReason + ' / ' + sUse );
end;

procedure TTestUsesPlacementTraps.TestReferencedTypeStillMovesUnitUp;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Widgets', 'type TWidget = class end;' ],
      [ 'unit Subject;', 'interface', 'procedure Show( W: TWidget );',
        'implementation', 'uses Widgets;', 'procedure Show( W: TWidget );', 'begin', 'end;', 'end.' ],
      'Widgets', sReason, sUse ) = usInterface, 'the interface needs TWidget: ' + sReason );
  Assert.AreEqual( 'TWidget', sUse );
end;

procedure TTestUsesPlacementTraps.TestInterfaceReferencesLeaveOutDeclaredNames;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [ 'unit Subject;', 'interface', 'type', '  TFoo = class( TBase, IThing )', '  private',
          '    FValue, FOther: TBar;', '  public', '    procedure Log( const AText: TText; Count: Integer );',
          '    property Value: TBar read FValue;', '  end;', 'const', '  Limit = High( Byte );',
          'implementation', 'end.' ] ) );
    for var sDeclared in [ 'TFoo', 'FValue', 'FOther', 'Log', 'AText', 'Count', 'Value', 'Limit' ] do
      Assert.IsTrue( A.InterfaceReferences.IndexOf( sDeclared ) < 0, sDeclared + ' is declared, not referenced' );
    for var sReferenced in [ 'TBase', 'IThing', 'TBar', 'TText', 'Integer', 'High', 'Byte' ] do
      Assert.IsTrue( A.InterfaceReferences.IndexOf( sReferenced ) >= 0, sReferenced + ' is referenced' );
    Assert.IsTrue( A.InterfaceIdentifiers.IndexOf( 'Log' ) >= 0, 'InterfaceIdentifiers still holds every name' );
  finally
    A.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestOnlyAUsedUnitIsAQualifier;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [ 'unit Subject;', 'interface', 'implementation', 'uses System.SysUtils;',
          'procedure TFoo.Local;', 'begin', '  Self.Count := 1;', '  Align := TAlign.alClient;',
          '  System.SysUtils.FreeAndNil( Obj );', 'end;', 'end.' ] ) );
    Assert.AreEqual( 'System.SysUtils.FreeAndNil', string.Join( '|', A.ImplementationQualified.ToStringArray ),
      'Self and TAlign are no units; a used unit is' );
    Assert.IsTrue( A.ImplementationQualifiers.IndexOf( 'System.SysUtils' ) >= 0 );
    Assert.AreEqual<Integer>( 0, A.InterfaceQualifiers.Count );
  finally
    A.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestClearForgetsWhatTheDatabaseWasBuiltFor;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.BuiltFor     := 'C:\Projects\A.dproj';
    DB.Clear;
    Assert.AreEqual( '', DB.BuiltFor );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestDeclarationShapesFromTheReview;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [ 'unit Subject;', 'interface', 'type', '  [ TestFixture ]', '  TFixture = class( TInterfacedObject, IRunner )',
          '    procedure IRunner.Run = DoRun;', '    procedure DoRun;', '    FA, {$IFDEF X} FB, {$ENDIF} FC: TCell;', '  end;',
          '  TKind = ( kFirst, kSecond );', 'implementation', 'end.' ] ) );
    for var sDeclared in [ 'TFixture', 'DoRun', 'FA', 'FB', 'FC', 'TKind', 'kFirst', 'kSecond' ] do
      Assert.IsTrue( A.InterfaceReferences.IndexOf( sDeclared ) < 0, sDeclared + ' is declared, not referenced' );
    for var sReferenced in [ 'TInterfacedObject', 'IRunner', 'TCell' ] do
      Assert.IsTrue( A.InterfaceReferences.IndexOf( sReferenced ) >= 0, sReferenced + ' is referenced' );
    Assert.IsTrue( A.InterfaceAttributes.IndexOf( 'TestFixture' ) >= 0, 'TestFixture is written as an attribute' );
  finally
    A.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestOnlyAWrittenAttributeCountsForItsClass;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Streaming', 'type CountAttribute = class end; procedure Persist;' ],
      [ 'unit Subject;', 'interface', 'const', '  Total = Count;', 'implementation', 'uses Streaming;', 'procedure Local;',
        'begin', '  Persist;', 'end;', 'end.' ],
      'Streaming', sReason, sUse ) = usImplementation, 'Count is no attribute: ' + sReason + ' / ' + sUse );
end;

procedure TTestUsesPlacementTraps.TestMemberChainIsNoUnitQualifier;
var
  A                 : TIdentifierUsageAnalyzer;
begin
  A                 := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [ 'unit Subject;', 'interface', 'implementation', 'uses Controls, SysUtils;', 'procedure Local;', 'begin',
          '  N := Form.Controls.Count;', '  System.SysUtils.FreeAndNil( Obj );', 'end;', 'end.' ] ) );
    Assert.AreEqual( 'System.SysUtils.FreeAndNil', string.Join( '|', A.ImplementationQualified.ToStringArray ),
      'Form.Controls is a member, not the unit Controls; System.SysUtils is SysUtils' );
  finally
    A.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestOnlyUnreadableFilesAreSkipped;
begin
  var DB            := TUnitExportsDatabase.Create;
  try
    var FailWith    : ExceptClass := EFOpenError;
    DB.OnReadSource := function( const UnitPath: string; out Source: UTF8String ): Boolean
      begin
        raise FailWith.Create( 'made to fail by the test' );
      end;
    DB.ScanUnit( ParamStr( 0 ) ); // any file that is there: only then is it read
    Assert.AreEqual( 1, Integer( DB.SkippedFiles.Count ), 'a locked file is skipped and listed' );

    FailWith        := EListError;
    Assert.WillRaise(
      procedure
      begin
        DB.ScanUnit( ParamStr( 0 ) );
      end, EListError, 'a fault of ours was listed as an unreadable file' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestScanUnitReadsThroughOnReadSource;
var
  DB                : TUnitExportsDatabase;
  sFile             : string;
begin
  sFile             := TPath.Combine( TPath.GetTempPath, 'UcmBufferUnit.pas' );
  TFile.WriteAllText( sFile, 'unit UcmBufferUnit; interface procedure OnDisk; implementation end.' );
  DB                := TUnitExportsDatabase.Create;
  try
    DB.OnReadSource := function( const UnitPath: string; out Source: UTF8String ): Boolean
      begin
        Source      := 'unit UcmBufferUnit; interface procedure InTheBuffer; implementation end.';
        Result      := True;
      end;
    DB.ScanUnit( sFile );
    Assert.IsTrue( HasExport( DB, 'UcmBufferUnit', 'InTheBuffer', ekProcedure ), 'the buffer is read' );
    Assert.IsFalse( HasExport( DB, 'UcmBufferUnit', 'OnDisk', ekProcedure ), 'not the file' );
  finally
    DB.Free;
    TFile.Delete( sFile );
  end;
end;

procedure TTestUsesPlacementTraps.TestUnknownUnitIsNotMovedOnAQualifiedUse;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [],
      [ 'unit Subject;', 'interface', 'uses System.SysUtils;', 'type', '  EMyError = class( Exception );',
        'implementation', 'procedure Local;', 'begin', '  System.SysUtils.FindClose( SR );', 'end;', 'end.' ],
      'System.SysUtils', sReason, sUse ) = usInterface, 'the interface may need it: ' + sReason );
  Assert.Contains( sReason, 'exports database', 'and the reason says what is not known' );
end;

procedure TTestUsesPlacementTraps.TestDottedUnitIsNotJudgedByItsLeaf;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Graphics', 'procedure Paint;' ],
      [ 'unit Subject;', 'interface', 'uses Vcl.Graphics;', 'var', '  B: TBitmap;',
        'implementation', 'procedure Local;', 'begin', '  Paint;', 'end;', 'end.' ],
      'Vcl.Graphics', sReason, sUse ) = usInterface, 'Graphics.pas is another unit: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestUnknownInterfaceUnitBlocksAMoveUp;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'MyBitmaps', 'type TBitmap = class end;' ],
      [ 'unit Subject;', 'interface', 'uses Vcl.Graphics;', 'var', '  Logo: TBitmap;',
        'implementation', 'uses MyBitmaps;', 'end.' ],
      'MyBitmaps', sReason, sUse ) = usImplementation, 'TBitmap may be the one of Vcl.Graphics: ' + sReason );
  Assert.Contains( sReason, 'Vcl.Graphics', 'and the reason names the unknown unit' );
end;

procedure TTestUsesPlacementTraps.TestMoveDownThatRebindsANameIsNotRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'A', 'procedure Log; procedure OnlyA;', 'B', 'type TB = class end; procedure Log;' ],
      [ 'unit Subject;', 'interface', 'uses A, B;', 'var', '  X: TB;',
        'implementation', 'procedure Local;', 'begin', '  Log;', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usInterface, 'Log is B''s now and would become A''s: ' + sReason );
  Assert.Contains( sReason, 'Log', 'and the reason names the shared name' );
end;

procedure TTestUsesPlacementTraps.TestMoveDownThatKeepsTheWinnerIsRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'A', 'procedure Log; procedure OnlyA;', 'B', 'type TB = class end; procedure Log;' ],
      [ 'unit Subject;', 'interface', 'uses B, A;', 'var', '  X: TB;',
        'implementation', 'procedure Local;', 'begin', '  Log;', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usImplementation, 'Log is A''s before and after: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestMoveDownPastAnUnknownUnitIsNotRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'A', 'procedure OnlyA;' ],
      [ 'unit Subject;', 'interface', 'uses A, Mystery;',
        'implementation', 'procedure Local;', 'begin', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usInterface, 'Mystery may export OnlyA too: ' + sReason );
  Assert.Contains( sReason, 'Mystery', 'and the reason names it' );
  Assert.IsTrue( PlacementOf( [ 'A', 'procedure OnlyA;' ],
      [ 'unit Subject;', 'interface', 'uses Mystery, A;',
        'implementation', 'uses Another;', 'procedure Local;', 'begin', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usImplementation, 'A passes no unit here, so it still moves: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestQualifiedMentionDoesNotHideAnUnqualifiedOne;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'A', 'type TFoo = class end; procedure OnlyA;', 'B', 'type TFoo = class end;' ],
      [ 'unit Subject;', 'interface', 'uses A;', 'var', '  X: TFoo;',
        'implementation', 'uses B;', 'procedure Local;', 'begin', '  B.TFoo.Create;', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usInterface, 'the interface''s TFoo is A''s: ' + sReason );
  Assert.AreEqual( 'TFoo', sUse );
end;

procedure TTestUsesPlacementTraps.TestIncludeInTheInterfaceBlocksAMoveDown;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'U', 'type TU = class end; procedure OnlyU;' ],
      [ 'unit Subject;', 'interface', 'uses U;', '{$I Types.inc}',
        'implementation', 'procedure Local;', 'begin', '  OnlyU;', 'end;', 'end.' ],
      'U', sReason, sUse ) = usInterface, 'Types.inc may use TU: ' + sReason );
  Assert.Contains( sReason, 'includes a file' );
end;

procedure TTestUsesPlacementTraps.TestUnitsThatCannotBeSeenBlockEveryMove;
const
  UNSEEN: array[ 0..4 ] of string = ( 'uses A, B {$IFDEF X}; {$ELSE}, Foo; {$ENDIF}',
    '{$IFDEF X} uses A, B; {$ELSE} uses A, B {$ENDIF} {$IFNDEF X}, Foo; {$ENDIF}',
    '{$IFDEF X} uses A, B, {$ELSE} uses A, B; {$ENDIF} {$IFDEF X} Foo; {$ENDIF}', 'uses A, B {$IFDEF X}{$I More.inc}{$ENDIF};',
    'uses {$I More.inc} A, B;' );
  UNITS: array[ 0..5 ] of string = ( 'A', 'type TA = class end; procedure OnlyA;', 'B', 'type TB = class end;', 'C', 'type TC = class end;' );
var
  sReason, sUse     : string;
begin
  for var sClause in UNSEEN do
  begin
    Assert.IsTrue( PlacementOf( UNITS, [ 'unit Subject;', 'interface', sClause, 'var X: TB;', 'implementation', 'procedure Local;', 'begin',
          '  OnlyA;', 'end;', 'end.' ], 'A', sReason, sUse ) = usInterface, 'down: ' + sClause + ': ' + sReason );
    Assert.IsTrue( PlacementOf( UNITS, [ 'unit Subject;', 'interface', sClause, 'var X: TC;', 'implementation', 'uses C;', 'end.' ],
        'C', sReason, sUse ) = usImplementation, 'up, past the interface''s: ' + sClause + ': ' + sReason );
    Assert.Contains( sReason, 'not every unit', sClause );
    Assert.IsTrue( PlacementOf( UNITS, [ 'unit Subject;', 'interface', 'var X: TA;', 'implementation', sClause, 'end.' ],
        'A', sReason, sUse ) = usImplementation, 'up, past the implementation''s: ' + sClause + ': ' + sReason );
  end;
end;

procedure TTestUsesPlacementTraps.TestIncludeInTheUsedUnitBlocksAMoveDown;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'U', '{$I UTypes.inc} procedure OnlyU;' ],
      [ 'unit Subject;', 'interface', 'uses U;', 'var', '  X: TFromTheInclude;',
        'implementation', 'procedure Local;', 'begin', '  OnlyU;', 'end;', 'end.' ],
      'U', sReason, sUse ) = usInterface, 'U may export TFromTheInclude: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestDirectiveWordValueKeepsUnitInInterface;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Modes', 'type TMode = ( Normal, ReadOnly ); procedure OnlyModes;' ],
      [ 'unit Subject;', 'interface', 'uses Modes;', 'const', '  Start = ReadOnly;',
        'implementation', 'procedure Local;', 'begin', '  OnlyModes;', 'end;', 'end.' ],
      'Modes', sReason, sUse ) = usInterface, 'ReadOnly is a value of Modes: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestEveryAttributeOfAListIsSeen;
var
  sReason, sUse     : string;
begin
  for var sAttributes in [ '[ Other( [ 1 ] ), Keep ]', '[ Attrs.Keep ]' ] do
    Assert.IsTrue( PlacementOf( [ 'Attrs', 'type KeepAttribute = class end; procedure OnlyAttrs;' ],
        [ 'unit Subject;', 'interface', 'uses Attrs;', 'type', '  ' + sAttributes, '  TFoo = class', '  end;',
          'implementation', 'procedure Local;', 'begin', '  OnlyAttrs;', 'end;', 'end.' ],
        'Attrs', sReason, sUse ) = usInterface, sAttributes + ' uses Attrs: ' + sReason );
  var A             := TIdentifierUsageAnalyzer.Create;
  try
    A.Analyze( Src( [ 'unit Subject;', 'interface', 'uses Attrs;', 'type', '  [ Attrs.Keep ]', '  TFoo = class', '  end;',
          'implementation', 'end.' ] ) );
    Assert.IsTrue( A.InterfaceAttributes.IndexOf( 'Keep' ) >= 0, 'the attribute is Keep, not only its unit' );
  finally
    A.Free;
  end;
end;

procedure TTestUsesPlacementTraps.TestHelperUnitsDoNotChangePlaces;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'A', 'type THelpA = record helper for string end; procedure OnlyA;',
      'B', 'type THelpB = record helper for string end; TB = class end;' ],
      [ 'unit Subject;', 'interface', 'uses A, B;', 'var', '  X: TB;',
        'implementation', 'procedure Local;', 'begin', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usInterface, 'A''s helper would replace B''s: ' + sReason );
  Assert.Contains( sReason, 'helper' );
end;

procedure TTestUsesPlacementTraps.TestMoveUpThatRebindsANameIsNotRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'First', 'procedure Log;', 'Widgets', 'type TWidget = class end; procedure Log;' ],
      [ 'unit Subject;', 'interface', 'var', '  W: TWidget;',
        'implementation', 'uses First, Widgets;', 'procedure Local;', 'begin', '  Log;', 'end;', 'end.' ],
      'Widgets', sReason, sUse ) = usImplementation, 'Log would become First''s: ' + sReason );
  Assert.Contains( sReason, 'Log' );
end;

procedure TTestUsesPlacementTraps.TestMoveUpThatMakesACircleIsNotRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Middle', 'uses Subject; procedure Mid;', 'Widgets', 'uses Middle; type TWidget = class end;' ],
      [ 'unit Subject;', 'interface', 'var', '  W: TWidget;', 'implementation', 'uses Widgets;', 'end.' ],
      'Widgets', sReason, sUse ) = usImplementation, 'Widgets reaches Subject through Middle: ' + sReason );
  Assert.Contains( sReason, 'circular' );
end;

procedure TTestUsesPlacementTraps.TestOppositeMovesThatRebindAreNotBothRecommended;
const
  Units             : array[ 0..3 ] of string = ( 'Down', 'procedure Log; procedure OnlyDown;',
    'Up', 'type TUp = class end; procedure Log;' );
  Source            : array[ 0..10 ] of string = ( 'unit Subject;', 'interface', 'uses Down;', 'var', '  X: TUp;',
    'implementation', 'uses Up;', 'procedure Local;', 'begin', '  Log; OnlyDown;', 'end; end.' );
var
  sReason, sUse     : string;
begin
  var bUpMoves      := PlacementOf( Units, Source, 'Up', sReason, sUse ) = usInterface;
  var bDownMoves    := PlacementOf( Units, Source, 'Down', sReason, sUse ) = usImplementation;
  Assert.IsTrue( bUpMoves, 'Up is needed by the interface' );
  Assert.IsFalse( bDownMoves, 'then Down may not pass it, or Log would become Down''s: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestUsedUnitEditedSinceTheBuildIsReadAgain;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  sFile             : string;
  Buffer            : UTF8String;
begin
  { A folder of its own: a Win32 and a Win64 run may go on at the same time. }
  var sDir          := TPath.Combine( TPath.GetTempPath, 'UcmEdited_' + TGUID.NewGuid.ToString.Trim( [ '{', '}' ] ) );
  TDirectory.CreateDirectory( sDir );
  sFile             := TPath.Combine( sDir, 'UcmEditedUnit.pas' );
  TFile.WriteAllText( sFile, 'unit UcmEditedUnit; interface implementation end.' );
  DB                := TUnitExportsDatabase.Create;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    DB.OnReadSource := function( const UnitPath: string; out Source: UTF8String ): Boolean
      begin
        Source      := Buffer;
        Result      := True;
      end;
    Buffer          := 'unit UcmEditedUnit; interface procedure Work; implementation end.';
    DB.ScanUnit( sFile );
    Buffer          := 'unit UcmEditedUnit; interface procedure Work; type TNew = class end; implementation end.';
    var Placements  := R.Analyze( Src( [ 'unit Subject;', 'interface', 'uses UcmEditedUnit;', 'var', '  X: TNew;',
          'implementation', 'procedure Local;', 'begin', '  Work;', 'end;', 'end.' ] ) );
    try
      var P         := PlacementFor( Placements, 'UcmEditedUnit' );
      Assert.IsTrue( P.RecommendedSection = usInterface, 'TNew was added after the build: ' + P.Reason );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
    TDirectory.Delete( sDir, True );
  end;
end;

/// <summary>Builds a database of Widgets, which uses Left and Right, which both use Behind; changes Behind; then analyses a unit
/// that needs Widgets in its interface and has it in its implementation.</summary>
/// <param name="ABehindNow">What the interface of Behind holds after the build; empty when Behind can no longer be read.</param>
/// <param name="AReason">Receives the reason given for Widgets.</param>
/// <param name="ABehindReads">Receives how often the analysis read Behind.</param>
/// <returns>The section recommended for Widgets.</returns>
function PlacementAfterBehindChanged( const ABehindNow: string; out AReason: string; out ABehindReads: Integer ): TUsesSection;
var
  Placements        : TArray<TUnitPlacement>;
  sSubject          : string;
begin
  { A folder of its own: a Win32 and a Win64 run may go on at the same time. }
  var sDir          := TPath.Combine( TPath.GetTempPath, 'UcmBehind_' + TGUID.NewGuid.ToString.Trim( [ '{', '}' ] ) );
  TDirectory.CreateDirectory( sDir );
  var oSources      := TStringList.Create;
  var DB            := TUnitExportsDatabase.Create;
  var R             := TUsesClauseRefactorer.Create( DB );
  try
    oSources.Values[ 'Widgets' ] := 'uses Left, Right; type TWidget = class end;';
    oSources.Values[ 'Left' ] := 'uses Behind;';
    oSources.Values[ 'Right' ] := 'uses Behind;';
    oSources.Values[ 'Behind' ] := 'procedure Work;';
    var iReads      := 0;
    DB.OnReadSource := function( const UnitPath: string; out Source: UTF8String ): Boolean
      begin
        var sName   := ChangeFileExt( ExtractFileName( UnitPath ), '' );
        if sName = 'Behind' then
          Inc( iReads );
        Source      := UTF8Encode( Format( 'unit %s; interface %s implementation end.', [ sName, oSources.Values[ sName ] ] ) );
        Result      := oSources.IndexOfName( sName ) >= 0;
      end;
    for var I := 0 to oSources.Count - 1 do
    begin
      var sFile     := TPath.Combine( sDir, oSources.Names[ I ] + '.pas' );
      TFile.WriteAllText( sFile, '' ); // it only has to be there
      DB.ScanUnit( sFile );
    end;

    oSources.Values[ 'Behind' ] := ABehindNow; // an empty value takes the name out
    iReads          := 0;
    sSubject        := 'unit Subject; interface var W: TWidget; implementation uses Widgets; end.';
    Placements      := R.Analyze( UTF8Encode( sSubject ) );
    try
      var P         := PlacementFor( Placements, 'Widgets' );
      AReason       := P.Reason;
      Result        := P.RecommendedSection;
    finally
      FreePlacements( Placements );
    end;
    ABehindReads    := iReads;
  finally
    R.Free;
    DB.Free;
    oSources.Free;
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestUsesPlacementTraps.TestUnitBehindAUsedOneIsReadAgainOnce;
var
  sReason           : string;
  iReads            : Integer;
begin
  Assert.IsTrue( PlacementAfterBehindChanged( 'uses Subject;', sReason, iReads ) = usImplementation,
    'Behind came to use Subject after the build: ' + sReason );
  Assert.Contains( sReason, 'circular' );

  Assert.IsTrue( PlacementAfterBehindChanged( 'procedure Work; procedure More;', sReason, iReads ) = usInterface,
    'control: a change that makes no circle: ' + sReason );
  Assert.AreEqual( 1, iReads, 'Left and Right both lead to Behind' );
end;

procedure TTestUsesPlacementTraps.TestUnitBehindAUsedOneThatCannotBeReadRefusesTheMoveUp;
var
  sReason           : string;
  iReads            : Integer;
begin
  Assert.IsTrue( PlacementAfterBehindChanged( '', sReason, iReads ) = usImplementation, sReason );
  Assert.Contains( sReason, 'Behind' );
end;

/// <summary>Judges Widgets, which the analysed unit needs in its interface and which uses Middle.</summary>
/// <param name="AMiddle">What the interface of Middle holds.</param>
/// <param name="AReason">Receives the reason given for Widgets.</param>
/// <returns>The section recommended for Widgets.</returns>
function PlacementBefore( const AMiddle: string; out AReason: string ): TUsesSection;
var
  sUse              : string;
begin
  Result            := PlacementOf( [ 'Middle', AMiddle, 'Widgets', 'uses Middle; type TWidget = class end;' ],
    [ 'unit Subject;', 'interface', 'var', '  W: TWidget;', 'implementation', 'uses Widgets;', 'end.' ], 'Widgets', AReason, sUse );
end;

/// <summary>Classes that end inside a conditional block, each of which doubles the readings the interface needs.</summary>
/// <param name="ACount">How many.</param>
/// <returns>The declarations.</returns>
function ClassesEndedInBranches( ACount: Integer ): string;
begin
  Result            := '';
  for var I := 1 to ACount do
    Result          := Result + Format( 'type T%d = class {$IFDEF S%d} procedure A; end; {$ELSE} procedure B; end; {$ENDIF} ', [ I, I ] );
end;

procedure TTestUsesPlacementTraps.TestUnitBehindAUsedOneWithUnseenUsesRefusesTheMoveUp;
var
  sReason           : string;
begin
  for var sMiddle in [ 'uses Other, {$I More.inc};', 'uses {$IFDEF X} {$INCLUDE More.inc} {$ELSE} Other {$ENDIF};',
    'uses Other {$IFDEF X} , Another; {$ELSE} , {$I More.inc}; {$ENDIF}', ClassesEndedInBranches( 12 ) ] do
  begin
    Assert.IsTrue( PlacementBefore( sMiddle, sReason ) = usImplementation, sMiddle + ': ' + sReason );
    Assert.Contains( sReason, 'Middle', sMiddle );
  end;
end;

procedure TTestUsesPlacementTraps.TestIncludeOutsideTheUsesClauseDoesNotRefuseTheMoveUp;
var
  sReason           : string;
begin
  for var sMiddle in [ 'uses Other; {$I Decls.inc}', '{$I Defines.inc} uses Other;', '{$I Defines.inc} procedure Mid;', 'procedure Mid; {$I Decls.inc}',
    'uses {$I+} Other;',
    'uses {$IFDEF X} Other, {$ENDIF} More; {$I Decls.inc}', ClassesEndedInBranches( 3 ) ] do
    Assert.IsTrue( PlacementBefore( sMiddle, sReason ) = usInterface, sMiddle + ': ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestHeadingWithAHintIsKnownByItsName;
var
  sReason, sUse     : string;
begin
  for var sHint in [ 'platform', 'deprecated ''use Bar''', 'library' ] do
  begin
    Assert.IsTrue( PlacementOf( [ 'Middle', 'uses Subject; procedure Mid;', 'Widgets', 'uses Middle; type TWidget = class end;' ],
        [ 'unit Subject ' + sHint + ';', 'interface', 'procedure Show( W: TWidget );', 'implementation', 'uses Widgets;', 'end.' ],
        'Widgets', sReason, sUse ) = usImplementation, sHint );
    Assert.Contains( sReason, 'circular', sHint );
  end;
end;

procedure TTestUsesPlacementTraps.TestAttributeNamedLikeADirectiveWordIsSeen;
var
  sReason, sUse     : string;
begin
  for var sList in [ '[Default( 5 )]', '[Other, Default]', '[Attrs.Default]' ] do
    Assert.IsTrue( PlacementOf( [ 'Attrs', 'type DefaultAttribute = class end; procedure OnlyAttrs;' ],
        [ 'unit Subject;', 'interface', 'uses Attrs;', 'type', '  ' + sList + ' TFoo = class end;',
          'implementation', 'procedure Local;', 'begin', '  OnlyAttrs;', 'end;', 'end.' ],
        'Attrs', sReason, sUse ) = usInterface, sList + ': ' + sReason );

  Assert.IsTrue( PlacementOf( [ 'Attrs', 'type IndexAttribute = class end;' ],
      [ 'unit Subject;', 'interface', 'type', '  IFoo = interface', '    property Items[ Index, Sub: Integer ]: Integer read GetItem;', '  end;',
        'implementation', 'uses Attrs;', 'end.' ],
      'Attrs', sReason, sUse ) = usImplementation, 'a property''s index: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestNameInAnInterfaceDirectiveKeepsTheUnit;
var
  sReason, sUse     : string;
begin
  for var sCondition in [ '{$IF Declared( TWidget )}', '{$IF cLevel > 3}', '(*$if Widgets.cLevel > 3*)', '{$IFDEF X}{$ELSEIF cLevel > 3}' ] do
    Assert.IsTrue( PlacementOf( [ 'Widgets', 'type TWidget = class end; const cLevel = 4; procedure OnlyWidgets;' ],
        [ 'unit Subject;', 'interface', 'uses Widgets;', sCondition, 'const cWide = True;', '{$IFEND}',
          'implementation', 'procedure Local;', 'begin', '  OnlyWidgets;', 'end;', 'end.' ],
        'Widgets', sReason, sUse ) = usInterface, sCondition + ': ' + sReason );

  Assert.IsTrue( PlacementOf( [ 'Widgets', 'const cLevel = 4; procedure OnlyWidgets;' ],
      [ 'unit Subject;', 'interface', 'uses Widgets;', '{$IF Defined( cLevel )}', '{$IFEND}', '{$IFDEF cLevel}', '{$ENDIF}',
        'implementation', 'procedure Local;', 'begin', '  OnlyWidgets;', 'end;', 'end.' ],
      'Widgets', sReason, sUse ) = usImplementation, 'a conditional symbol is no name of a unit: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestMoveUpThatAnswersADirectiveIsNotRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Widgets', 'type TWidget = class end; const cWide = 1;' ],
      [ 'unit Subject;', 'interface', '{$IF not Declared( cWide )}', 'const cOwn = 1;', '{$IFEND}', 'procedure Show( W: TWidget );',
        'implementation', 'uses Widgets;', 'end.' ],
      'Widgets', sReason, sUse ) = usImplementation, sReason );
  Assert.Contains( sReason, 'cWide' );
end;

procedure TTestUsesPlacementTraps.TestTypeAfterAClassEndedInEachBranchIsSeen;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Gfx', 'type TFoo = class {$IFDEF X} procedure A; end; {$ELSE} procedure B; end; {$ENDIF}' +
        ' TBar = class FX: Integer; end; procedure Draw;' ],
      [ 'unit Subject;', 'interface', 'uses Gfx;', 'var', '  Bar: TBar;',
        'implementation', 'procedure Local;', 'begin', '  Draw;', 'end;', 'end.' ],
      'Gfx', sReason, sUse ) = usInterface, 'the interface needs TBar: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestUnitThatCannotBeReadToItsEndIsNotPassed;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'A', 'procedure OnlyA;', 'B', 'type TB = class procedure Open;' ],
      [ 'unit Subject;', 'interface', 'uses A, B;', 'var', '  X: TB;',
        'implementation', 'procedure Local;', 'begin', '  OnlyA;', 'end;', 'end.' ],
      'A', sReason, sUse ) = usInterface, 'B may declare OnlyA after the class: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestSystemNameDoesNotMoveUnitUp;
var
  sReason, sUse     : string;
begin
  for var sName in [ 'THandle', 'Integer', 'string', 'TDateTime' ] do
    Assert.IsTrue( PlacementOf( [ 'Other', 'type &' + sName + ' = Byte; procedure OtherThing;' ],
        [ 'unit Subject;', 'interface', 'var', '  H: ' + sName + ';',
          'implementation', 'uses Other;', 'procedure Local;', 'begin', '  OtherThing;', 'end;', 'end.' ],
        'Other', sReason, sUse ) = usImplementation, sName + ' is System''s: ' + sReason + ' / ' + sUse );

  // Neither is visible from System, so the interface does need the unit
  for var sName in [ 'TObjectArray', 'TSize_T' ] do
    Assert.IsTrue( PlacementOf( [ 'Other', 'type ' + sName + ' = Byte;' ],
        [ 'unit Subject;', 'interface', 'var', '  H: ' + sName + ';', 'implementation', 'uses Other;', 'end.' ],
        'Other', sReason, sUse ) = usInterface, sName + ' is the unit''s: ' + sReason + ' / ' + sUse );
end;

procedure TTestUsesPlacementTraps.TestMoveUpThatReplacesASystemNameIsNotRecommended;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Widgets', 'type TWidget = class end; THandle = Byte;' ],
      [ 'unit Subject;', 'interface', 'var', '  W: TWidget;', '  H: THandle;', 'implementation', 'uses Widgets;', 'end.' ],
      'Widgets', sReason, sUse ) = usImplementation, 'H would change its type: ' + sReason );
  Assert.Contains( sReason, 'THandle', 'and the reason names it' );
end;

procedure TTestUsesPlacementTraps.TestNestedNameDoesNotMoveUnitUp;
var
  sReason, sUse     : string;
begin
  Assert.IsTrue( PlacementOf( [ 'Base', 'type TBase = class type TItem = Integer; end;', 'Other', 'type TItem = class end; procedure OtherThing;' ],
      [ 'unit Subject;', 'interface', 'uses Base;', 'procedure Load( Item: TBase.TItem );',
        'implementation', 'uses Other;', 'procedure Load( Item: TBase.TItem );', 'begin', '  OtherThing;', 'end;', 'end.' ],
      'Other', sReason, sUse ) = usImplementation, 'the item is TBase''s: ' + sReason + ' / ' + sUse );
  for var sName in [ 'Other.TItem', 'My.Other.TItem' ] do
    Assert.IsTrue( PlacementOf( [ 'My.Other', 'type TItem = class end;' ],
        [ 'unit Subject;', 'interface', 'procedure Load( Item: ' + sName + ' );', 'implementation', 'uses My.Other;', 'end.' ],
        'My.Other', sReason, sUse ) = usInterface, 'control: ' + sName + ' is written with its unit: ' + sReason );
end;

/// <summary>Judges the unit Fast, which only the implementation of the analysed unit uses.</summary>
/// <param name="AUsedDirective">What follows the heading of the routine Fast declares.</param>
/// <param name="AInterface">What the analysed unit's interface declares.</param>
/// <param name="AImplementation">What its implementation holds.</param>
/// <param name="AReason">Receives the reason given.</param>
/// <returns>The section recommended for Fast.</returns>
function PlacementOfFast( const AUsedDirective, AInterface, AImplementation: string; out AReason: string ): TUsesSection;
var
  sUse              : string;
begin
  Result            := PlacementOf( [ 'Fast', 'function Twice( X: Integer ): Integer;' + AUsedDirective ],
    [ 'unit Subject;', 'interface', 'uses Fast;', AInterface, 'implementation', AImplementation, 'end.' ], 'Fast', AReason, sUse );
end;

const
  OUTER_HEADING     = 'function Outer( X: Integer ): Integer;';
  OUTER_BODY        = ' begin Result := Twice( X ); end;';

procedure TTestUsesPlacementTraps.TestMoveDownThatStopsInlineExpansionIsNotRecommended;
var
  sReason           : string;
begin
  Assert.IsTrue( PlacementOfFast( ' inline;', OUTER_HEADING + ' inline;', OUTER_HEADING + OUTER_BODY, sReason ) = usInterface,
    'declared in the interface: ' + sReason );
  Assert.Contains( sReason, 'inline', 'and the reason says so' );
  Assert.IsTrue( PlacementOfFast( ' inline;', '', OUTER_HEADING + ' inline;' + OUTER_BODY, sReason ) = usInterface,
    'an inline routine of the implementation: ' + sReason );
end;

procedure TTestUsesPlacementTraps.TestInlineRoutinesOnOneSideDoNotStopAMoveDown;
var
  sReason           : string;
begin
  Assert.IsTrue( PlacementOfFast( '', OUTER_HEADING + ' inline;', OUTER_HEADING + OUTER_BODY, sReason ) = usImplementation, sReason );
  Assert.IsTrue( PlacementOfFast( ' inline;', OUTER_HEADING, OUTER_HEADING + OUTER_BODY, sReason ) = usImplementation, sReason );
end;

{ TTestUsesClauseRefactorer }

/// <summary>Builds a database holding one provider unit that exports a single routine, and the units used beside it.</summary>
function ProviderDB: TUnitExportsDatabase;
begin
  Result            := TUnitExportsDatabase.Create;
  Result.ScanSource( 'Provider', 'Provider.pas', Src( [
        'unit Provider;', 'interface', 'procedure ProviderRoutine;', 'implementation', 'end.' ] ) );
  { A move past a unit the database does not know is not recommended. }
  for var sOther in [ 'Classes', 'SysUtils', 'Cond' ] do
    Result.ScanSource( sOther, sOther + '.pas', Src( [
          'unit ' + sOther + ';', 'interface', 'procedure ' + sOther + 'Routine;', 'implementation', 'end.' ] ) );
end;

procedure TTestUsesClauseRefactorer.TestUnitWithStartUpCodeIsNotMoved;

  { The clause Runner is recommended for, and the reason. }
  function Advice( const ATail: string; ADown: Boolean; out AReason: string ): TUsesSection;
  begin
    var DB          := TUnitExportsDatabase.Create;
    var R           := TUsesClauseRefactorer.Create( DB );
    try
      DB.ScanSource( 'Runner', 'Runner.pas', Src( [ 'unit Runner;', 'interface', 'type', '  TRunner = class', '  end;',
            'procedure Run;', 'implementation', 'procedure Run;', 'begin', 'end;', ATail, 'end.' ] ) );
      var sSource   := Src( [ 'unit Subject;', 'interface', 'uses Runner;', 'implementation', 'procedure Local;', 'begin', '  Run;', 'end;', 'end.' ] );
      if not ADown then
        sSource     := Src( [ 'unit Subject;', 'interface', 'type', '  TMine = class( TRunner )', '  end;', 'implementation', 'uses Runner;', 'end.' ] );
      var aPlacements := R.Analyze( sSource );
      try
        AReason     := aPlacements[ 0 ].Reason;
        Result      := aPlacements[ 0 ].RecommendedSection;
      finally
        FreePlacements( aPlacements );
      end;
    finally
      R.Free;
      DB.Free;
    end;
  end;

var
  sReason           : string;
begin
  Assert.IsTrue( Advice( '', True, sReason ) = usImplementation, 'down without start-up code: ' + sReason );
  Assert.IsTrue( Advice( '', False, sReason ) = usInterface, 'up without start-up code: ' + sReason );
  for var sTail in [ 'initialization', 'finalization', 'class constructor TRunner.Create; begin end;', 'begin' ] do
  begin
    Assert.IsTrue( Advice( sTail, True, sReason ) = usInterface, 'down: ' + sTail );
    Assert.Contains( sReason, 'start-up code', sTail );
    Assert.IsTrue( Advice( sTail, False, sReason ) = usImplementation, 'up: ' + sTail );
    Assert.Contains( sReason, 'start-up code', sTail );
  end;
end;

procedure TTestUsesClauseRefactorer.TestInterfaceUnitUsedOnlyInImplementationMovesDown;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  P                 : TUnitPlacement;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider;',
          'implementation',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;',
          'end.' ] ) );
    try
      P             := PlacementFor( Placements, 'Provider' );
      Assert.IsTrue( P.CurrentSection = usInterface, 'it is currently in the interface clause' );
      Assert.IsTrue( P.RecommendedSection = usImplementation,
        'used only below implementation, so it should be recommended for the implementation clause' );
      Assert.AreEqual( 'Only used in implementation section', P.Reason, False,
        'and the reason should say so' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestInterfaceUnitUsedInInterfaceStays;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  P                 : TUnitPlacement;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider;',
          'procedure Exposed;', 'begin', '  ProviderRoutine;', 'end;',
          'implementation', 'end.' ] ) );
    try
      P             := PlacementFor( Placements, 'Provider' );
      Assert.IsTrue( P.RecommendedSection = usInterface,
        'its identifier is referenced in the interface, so it should stay there' );
      Assert.IsTrue( P.IdentifiersUsedInInterface.IndexOf( 'ProviderRoutine' ) >= 0,
        'and the identifier that justifies it should be reported' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestUnusedUnitIsFlaggedForReview;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  P                 : TUnitPlacement;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider;', 'implementation', 'end.' ] ) );
    try
      P             := PlacementFor( Placements, 'Provider' );
      Assert.IsTrue( P.RecommendedSection = usInterface,
        'an apparently unused unit should be left where it is' );
      Assert.AreEqual( 'No direct usage detected - review manually', P.Reason, False,
        'and be flagged for manual review rather than moved' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestImplementationUnitUsedInInterfaceMovesUp;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  P                 : TUnitPlacement;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface',
          'procedure Exposed;', 'begin', '  ProviderRoutine;', 'end;',
          'implementation', 'uses Provider;', 'end.' ] ) );
    try
      P             := PlacementFor( Placements, 'Provider' );
      Assert.IsTrue( P.CurrentSection = usImplementation, 'it is currently in the implementation clause' );
      Assert.IsTrue( P.RecommendedSection = usInterface,
        'its identifier is used in the interface, so it should be recommended for the interface clause' );
      Assert.AreEqual( 'Identifiers used in interface section', P.Reason, False,
        'and the reason should say so' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestGenerateRefactoredSourceRelocatesUnit;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  Rewritten         : UTF8String;
  Check             : TIdentifierUsageAnalyzer;
  U                 : TUsedUnitInfo;
  InInterface, InImplementation: Boolean;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Rewritten       := '';
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider;',
          'implementation',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;',
          'end.' ] ) );
    try
      Rewritten     := R.GenerateRefactoredSource( Src( [
            'unit Subject;', 'interface', 'uses Provider;',
            'implementation',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;',
            'end.' ] ), Placements );
    finally
      FreePlacements( Placements );
    end;

    Assert.IsTrue( Length( Rewritten ) > 0, 'the rewrite should produce source' );

    { Verify the outcome by re-reading the generated source rather than by matching text,
      so the test survives any change to layout or formatting. }
    Check           := TIdentifierUsageAnalyzer.Create;
    try
      Check.Analyze( Rewritten );
      InInterface   := False;
      InImplementation := False;
      for U in Check.InterfaceUsedUnits do
        if SameText( U.UnitName, 'Provider' ) then
          InInterface := True;
      for U in Check.ImplementationUsedUnits do
        if SameText( U.UnitName, 'Provider' ) then
          InImplementation := True;

      Assert.IsFalse( InInterface, 'Provider should no longer be in the interface uses clause' );
      Assert.IsTrue( InImplementation, 'Provider should now be in the implementation uses clause' );
    finally
      Check.Free;
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestSourceWithoutUsesClauseYieldsNoPlacements;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'implementation', 'end.' ] ) );
    try
      Assert.AreEqual<Integer>( 0, Length( Placements ),
        'a unit with no uses clause has nothing to place' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

/// <summary>Analyses ASource against ADB and returns the rewrite; AError receives any refusal reason.</summary>
function Rewrite( ADB: TUnitExportsDatabase; const ASource: UTF8String; out AError: string ): UTF8String;
var
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
begin
  R                 := TUsesClauseRefactorer.Create( ADB );
  try
    Placements      := R.Analyze( ASource );
    try
      Result        := R.GenerateRefactoredSource( ASource, Placements, AError );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
  end;
end;

/// <summary>Fails the test, showing both texts, when the rewrite differs from the expected source byte for byte.</summary>
procedure AssertSource( const AExpected, AActual: UTF8String; const AMessage: string );
begin
  Assert.AreEqual( UTF8ToString( AExpected ), UTF8ToString( AActual ), False, AMessage );
  Assert.IsTrue( AExpected = AActual, AMessage + ' ( byte comparison, case included )' );
end;

procedure TTestUsesClauseRefactorer.TestConditionalBlockAndCommentSurviveAMove;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses',
          '  {$IFDEF DEBUG} Cond, {$ENDIF} { keep } Classes;',
          'implementation', '', 'uses', '  Provider;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface', 'uses',
            '  Provider, {$IFDEF DEBUG} Cond, {$ENDIF} { keep } Classes;',
            'implementation',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'only "Provider, " leaves the interface clause, and a new implementation clause receives it' );
    Assert.AreEqual( '', Error, 'and nothing was refused' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestEntryInsideConditionalIsRefused;
var
  DB                : TUnitExportsDatabase;
  Source            : UTF8String;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    Source          := Src( [
        'unit Subject;', 'interface', 'uses {$IFDEF DEBUG} Provider, {$ENDIF} Classes;',
        'implementation',
        'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] );
    AssertSource( Source, Rewrite( DB, Source, Error ), 'a conditional entry must not be moved' );
    Assert.Contains( Error, 'conditional', 'and the refusal says why' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestInPathMovesWithItsEntry;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation', '', 'uses', '  Provider in ''..\Provider.pas'';',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface', 'uses Provider in ''..\Provider.pas'', Classes;',
            'implementation',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'the entry moves with its in-path' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestStalePlacementsAreRefused;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  Edits             : TArray<TUsesEdit>;
  Error             : string;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider, Classes;', 'implementation',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ) );
    try
      // The user has since removed Provider from the clause.
      Assert.IsFalse( R.PlanMoves( Src( [
              'unit Subject;', 'interface', 'uses Classes;', 'implementation',
              'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Placements, Edits, Error ),
        'placements older than the source must be refused' );
      Assert.Contains( Error, 'not in the interface uses clause any more', 'with a reason' );
      Assert.AreEqual<Integer>( 0, Length( Edits ), 'and no edits' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestUnitAddedAfterAnalysisSurvives;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  Rewritten         : UTF8String;
  Error             : string;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider;', 'implementation',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ) );
    try
      // The user has since added Extra to the clause.
      Rewritten     := R.GenerateRefactoredSource( Src( [
            'unit Subject;', 'interface', 'uses Provider, Extra;', 'implementation',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Placements, Error );
    finally
      FreePlacements( Placements );
    end;
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses Extra;', 'implementation', '', 'uses', '  Provider;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Rewritten,
      'Extra, added after the analysis, stays where the user put it' );
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestMoveUpCreatesInterfaceClause;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    AssertSource( Src( [
          'unit Subject;', 'interface', '', 'uses', '  Provider;',
          'procedure Exposed;', 'begin', '  ProviderRoutine;', 'end;',
          'implementation', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface',
            'procedure Exposed;', 'begin', '  ProviderRoutine;', 'end;',
            'implementation', 'uses Provider;', 'end.' ] ), Error ),
      'an interface clause is created for Provider and the emptied implementation clause goes' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestNonAsciiBeforeClausesKeepsOffsets;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    AssertSource( Src( [
          'unit Subject; // Grüße – ½ €',
          'interface', 'uses Classes;',
          'implementation', 'uses Provider, SysUtils;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject; // Grüße – ½ €',
            'interface', 'uses Provider, Classes;',
            'implementation', 'uses SysUtils;',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'multi-byte characters before the clauses must not shift the edits' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestDottedNameMovesIntact;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    DB.ScanSource( 'Acme.Provider', 'Acme.Provider.pas', Src( [
          'unit Acme.Provider;', 'interface', 'procedure ProviderRoutine;', 'implementation', 'end.' ] ) );
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation', 'uses Acme.Provider, SysUtils;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface', 'uses Acme.Provider, Classes;',
            'implementation', 'uses SysUtils;',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'the dotted name is found by its full name and moves intact' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestLongTargetClauseWraps;
var
  DB                : TUnitExportsDatabase;
  Long              : string;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    Long            := StringOfChar( 'L', 150 );
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation', 'uses', '  Provider,', '  ' + Long + ';',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface', 'uses Provider, Classes;',
            'implementation', 'uses', '  ' + Long + ';',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'the clause is broken after the added entry rather than pass 160 characters' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestProgramSourceIsRefused;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
  Edits             : TArray<TUsesEdit>;
  Error             : string;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    SetLength( Placements, 1 );
    Placements[ 0 ].UnitName := 'Provider';
    Placements[ 0 ].CurrentSection := usInterface;
    Placements[ 0 ].RecommendedSection := usImplementation;
    Assert.IsFalse( R.PlanMoves( Src( [ 'program P;', 'uses Provider;', 'begin', 'end.' ] ), Placements, Edits, Error ),
      'a program has no sections to move between' );
    Assert.Contains( Error, 'no interface and implementation', 'and the refusal says so' );
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestFieldTypeDoesNotPullUnitIntoInterface;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
begin
  DB                := TUnitExportsDatabase.Create;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    DB.ScanSource( 'Bar', 'Bar.pas', Src( [
          'unit Bar;', 'interface', 'type', '  TBar = class', '    FCount: Integer;', '  end;', 'implementation', 'end.' ] ) );
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'function Get: Integer;',
          'implementation', 'uses Bar;',
          'function Get: Integer;', 'begin', '  Result := TBar.InstanceSize;', 'end;', 'end.' ] ) );
    try
      Assert.IsTrue( PlacementFor( Placements, 'Bar' ).RecommendedSection = usImplementation,
        'Bar does not declare Integer, so the interface''s Integer must not pull it up' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestQualifiedReferenceToAnotherUnitDoesNotCount;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
begin
  DB                := TUnitExportsDatabase.Create;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    DB.ScanSource( 'Bar', 'Bar.pas', Src( [
          'unit Bar;', 'interface', 'type', '  TThing = class', '  end;', 'implementation', 'end.' ] ) );
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Other;', 'var', '  X: Other.TThing;',
          'implementation', 'uses Bar;',
          'procedure Local;', 'begin', '  TThing.Create;', 'end;', 'end.' ] ) );
    try
      Assert.IsTrue( PlacementFor( Placements, 'Bar' ).RecommendedSection = usImplementation,
        'the interface''s TThing is Other.TThing, so Bar must stay in the implementation clause' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestEnumValuesAreExported;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Gfx', 'Gfx.pas', Src( [
          'unit Gfx;', 'interface', 'type', '  TFontStyle = ( fsBold, fsItalic = 4 );', '  TAfter = Integer;',
          'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Gfx', 'TFontStyle', ekType ), 'the enumerated type is exported' );
    Assert.IsTrue( HasExport( DB, 'Gfx', 'fsBold', ekConst ), 'and so is its first value' );
    Assert.IsTrue( HasExport( DB, 'Gfx', 'fsItalic', ekConst ), 'and a value with an explicit ordinal' );
    Assert.IsTrue( HasExport( DB, 'Gfx', 'TAfter', ekType ), 'and the scan carries on after the enumeration' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestRepeatedDeclarationListsItsUnitOnce;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Shapes', 'Shapes.pas', Src( [
          'unit Shapes;', 'interface', 'type', '  TShape = class;', '  TShape = class', '  end;',
          'procedure Draw( A: Integer ); overload;', 'procedure Draw( A: string ); overload;', 'implementation', 'end.' ] ) );
    Assert.AreEqual<Integer>( 1, DB.FindUnitsForIdentifier( 'TShape' ).Count, 'the forward declaration is the same class' );
    Assert.AreEqual<Integer>( 1, DB.FindUnitsForIdentifier( 'Draw' ).Count, 'the overloads are in one unit' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestDirectiveWordNamesAreExported;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Modes', 'Modes.pas', Src( [
          'unit Modes;', 'interface', 'type', '  TMode = ( Normal, ReadOnly );', '  TProc = procedure; stdcall;',
          'const', '  Default = 1;', 'var', '  Index, Name: Integer;', 'procedure Message;', 'implementation', 'end.' ] ) );
    Assert.IsTrue( HasExport( DB, 'Modes', 'ReadOnly', ekConst ), 'an enumeration value' );
    Assert.IsTrue( HasExport( DB, 'Modes', 'Default', ekConst ), 'a constant' );
    Assert.IsTrue( HasExport( DB, 'Modes', 'Index', ekVar ), 'the first of two variables' );
    Assert.IsTrue( HasExport( DB, 'Modes', 'Name', ekVar ), 'and the second' );
    Assert.IsTrue( HasExport( DB, 'Modes', 'Message', ekProcedure ), 'a routine' );
    Assert.IsFalse( HasExport( DB, 'Modes', 'stdcall', ekType ), 'a calling convention is no type' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestMovedDownUnitGoesFirst;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation', 'uses Provider, {$IFDEF DEBUG} Cond, {$ENDIF} SysUtils;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface', 'uses Provider, Classes;',
            'implementation', 'uses {$IFDEF DEBUG} Cond, {$ENDIF} SysUtils;',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'before the conditional block, and outside it' );
    Assert.AreEqual( '', Error );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestEnumValueKeepsUnitInInterface;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
begin
  DB                := TUnitExportsDatabase.Create;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    DB.ScanSource( 'Gfx', 'Gfx.pas', Src( [
          'unit Gfx;', 'interface', 'type', '  TFontStyle = ( fsBold, fsItalic );', 'implementation', 'end.' ] ) );
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Gfx;', 'const', '  DefaultStyle = [ fsBold ];',
          'implementation',
          'procedure Local;', 'var', '  S: TFontStyle;', 'begin', 'end;', 'end.' ] ) );
    try
      Assert.IsTrue( PlacementFor( Placements, 'Gfx' ).RecommendedSection = usInterface,
        'fsBold is used in the interface, so Gfx must stay in the interface clause' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestInterfaceTypeInImplementationKeepsSection;
var
  DB                : TUnitExportsDatabase;
  R                 : TUsesClauseRefactorer;
  Placements        : TArray<TUnitPlacement>;
begin
  DB                := ProviderDB;
  R                 := TUsesClauseRefactorer.Create( DB );
  try
    Placements      := R.Analyze( Src( [
          'unit Subject;', 'interface', 'uses Provider;',
          'implementation',
          'type', '  IFoo = interface', '  end;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ) );
    try
      Assert.IsTrue( PlacementFor( Placements, 'Provider' ).RecommendedSection = usImplementation,
        'ProviderRoutine is used below "IFoo = interface", which is still the implementation section' );
    finally
      FreePlacements( Placements );
    end;
  finally
    R.Free;
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestIncludeBeforeSectionIsRefused;
var
  DB                : TUnitExportsDatabase;
  Source            : UTF8String;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    Source          := Src( [
        'unit Subject;', 'interface', '{$I SubjectUses.inc}',
        'procedure Exposed;', 'begin', '  ProviderRoutine;', 'end;',
        'implementation', 'uses Provider;', 'end.' ] );
    AssertSource( Source, Rewrite( DB, Source, Error ), 'no second interface clause may be created' );
    Assert.Contains( Error, 'include', 'and the refusal says why' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestLineFeedBufferGetsLineFeeds;
var
  DB                : TUnitExportsDatabase;
  Error             : string;

  function LfSrc( const ALines: array of string ): UTF8String;
  begin
    Result          := UTF8String( string.Join( #10, ALines ) + #10 );
  end;

begin
  DB                := ProviderDB;
  try
    AssertSource( LfSrc( [
          'unit Subject;', 'interface', 'uses Classes;',
          'implementation', '', 'uses', '  Provider;',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, LfSrc( [
            'unit Subject;', 'interface', 'uses Provider, Classes;',
            'implementation',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'the created clause uses the buffer''s LF line breaks' );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestTrailingLineCommentGoesWithItsEntry;
var
  DB                : TUnitExportsDatabase;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    AssertSource( Src( [
          'unit Subject;', 'interface', 'uses',
          '  Classes;',
          'implementation', '', 'uses', '  Provider; // the provider of ProviderRoutine',
          'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ),
      Rewrite( DB, Src( [
            'unit Subject;', 'interface', 'uses',
            '  Provider, // the provider of ProviderRoutine',
            '  Classes;',
            'implementation',
            'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] ), Error ),
      'the comment stands behind its entry in the new clause' );
    Assert.AreEqual( '', Error );
  finally
    DB.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestTrailingLineCommentOnSharedLineIsRefused;
var
  DB                : TUnitExportsDatabase;
  Source            : UTF8String;
  Error             : string;
begin
  DB                := ProviderDB;
  try
    Source          := Src( [
        'unit Subject;', 'interface', 'uses Provider, // the provider of ProviderRoutine',
        '  Classes;',
        'implementation',
        'procedure Local;', 'begin', '  ProviderRoutine;', 'end;', 'end.' ] );
    AssertSource( Source, Rewrite( DB, Source, Error ), 'the comment cannot go with the entry, so nothing changes' );
    Assert.Contains( Error, '// comment', 'and the refusal says why' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestEnumValuesAreExportedWhereverTheyStand;
var
  DB                : TUnitExportsDatabase;
begin
  DB                := TUnitExportsDatabase.Create;
  try
    DB.ScanSource( 'Gfx', 'Gfx.pas', Src( [
          'unit Gfx;', 'interface', 'type',
          '  TShift = set of ( inSet, inSet2 );',
          '  TGrid = array[ Boolean, ( inIndex ) ] of ( inElement, inElement2 );',
          '  TRec = record',
          '    F: ( inField, inField2 );',
          '    case Integer of 0: ( A: Integer; B: ( inVariant ) ); 1: ( C, D: Byte );',
          '  end;',
          '  TFoo = class',
          '  type TNested = ( inNested = 3, inNested2 );',
          '  const cMask: TRec = ( NoExport, NoExport2 );',
          '    procedure Run( X: Integer = ( NoExport3 ) );',
          '  end;',
          'var', '  V: ( inVar );',
          'const', '  cPair: array[ 0..1 ] of TRec = ( NoExport4, NoExport5 );', '  cLast = 1;',
          'implementation', 'end.' ] ) );
    for var sValue in [ 'inSet', 'inSet2', 'inIndex', 'inElement', 'inElement2', 'inField', 'inField2', 'inVariant', 'inNested',
        'inNested2', 'inVar', 'cLast' ] do
      Assert.IsTrue( HasExport( DB, 'Gfx', sValue, ekConst ), sValue );
    for var Item in DB.GetExports( 'Gfx' ) do
      Assert.IsFalse( Item.Identifier.StartsWith( 'NoExport' ) or ( Length( Item.Identifier ) = 1 ) and ( Item.Identifier <> 'V' ),
        Item.Identifier + ' is no name of the unit' );
  finally
    DB.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestBranchesThatEndABodyHideNothing;
const
  Starts            : array[ 0..9 ] of string = (
    'TFoo = class {$IFDEF X} procedure A; end; {$ELSE} procedure B; end; {$ENDIF}',
    'TFoo = record {$IFDEF X} FA: Integer; end; {$ENDIF} {$IFNDEF X} FB: Integer; end; {$ENDIF}',
    '{$IFDEF X} procedure Early; {$ELSE} TLate = class end; {$ENDIF} {$IFDEF X} type {$ENDIF}',
    '{$IFDEF X} TFoo = class( A ) {$ELSE} TFoo = class( B ) {$ENDIF} end; TMid = class end; TLast = class {$IFDEF X} end; {$ELSE} end; {$ENDIF}',
    'TFoo = class {$IFDEF X}( A ){$ELSE}( B ){$ENDIF};',
    '{$IFDEF X}TFoo{$ELSE}TLate{$ENDIF} = class FC: Integer; end;',
    'TFoo = class FKind: {$IFDEF X}( eOne ){$ELSE}( eLate ){$ENDIF}; end;',
    'TFoo = class end; procedure {$IFDEF X} TMid {$ELSE} TLast {$ENDIF}; type',
    'TFoo = class end; function {$IFDEF X} TMid: Byte; {$ELSE} TLast: Word; {$ENDIF} type',
    'TFoo = class end; var A, {$IFDEF X} TMid {$ELSE} TLast {$ENDIF}: Integer; type' );
var
  DB                : TUnitExportsDatabase;
begin
  for var sStart in Starts do
  begin
    DB              := TUnitExportsDatabase.Create;
    try
      DB.ScanSource( 'Gfx', 'Gfx.pas', Src( [ 'unit Gfx;', 'interface', 'type', sStart, '  TBar = class', '    FX: Integer;', '  end;',
            'implementation', 'end.' ] ) );
      Assert.IsTrue( HasExport( DB, 'Gfx', 'TBar', ekType ), sStart );
      for var sName in [ 'TMid', 'TLast', 'TLate', 'eOne', 'eLate' ] do
        if sStart.Contains( sName ) then
          Assert.IsNotNull( DB.FindUnitsForIdentifier( sName ), sName + ' in ' + sStart );
      Assert.IsFalse( DB.FindUnit( 'Gfx' ).Incomplete, 'every branch can be read: ' + sStart );
    finally
      DB.Free;
    end;
  end;
end;

procedure TTestUnitExportsDatabase.TestTypeOfItsOwnExportsItsNameOnly;
begin
  var oDatabase     := TUnitExportsDatabase.Create;
  try
    oDatabase.ScanSource( 'Gfx', 'Gfx.pas', Src( [ 'unit Gfx;', 'interface', 'type', '  TIndex = type Integer;', '  TColor = type Cardinal;',
          '  TRest {$IFDEF X} = type Byte {$ELSE} = type Word {$ENDIF};', 'const cOne = 1;', 'type TLast = Integer;', 'implementation', 'end.' ] ) );
    var aNames: TArray<string> := nil;
    for var Item in oDatabase.GetExports( 'Gfx' ) do
      aNames        := aNames + [ Item.Identifier ];
    Assert.AreEqual( 'TIndex,TColor,TRest,cOne,TLast', string.Join( ',', aNames ) );
  finally
    oDatabase.Free;
  end;
end;

procedure TTestUnitExportsDatabase.TestEndWithoutABeginningIsIncomplete;
begin
  for var sStray in [ '', 'end;', ')', ']' ] do
  begin
    var oDatabase   := TUnitExportsDatabase.Create;
    try
      oDatabase.ScanSource( 'Gfx', 'Gfx.pas', Src( [ 'unit Gfx;', 'interface', 'type', 'TFoo = class end;', sStray, 'implementation', 'end.' ] ) );
      Assert.AreEqual( sStray <> '', oDatabase.FindUnit( 'Gfx' ).Incomplete, '"' + sStray + '"' );
    finally
      oDatabase.Free;
    end;
  end;
end;

procedure TTestUnitExportsDatabase.TestNoConditionHidesAnExport;
var
  iKnown            : Integer;
begin
  iKnown            := 0;
  ForEachConditionalUnit( [
      TUnitPiece.Make( 'unit Gfx;', 'unit Gfx;' ),
      TUnitPiece.Make( 'interface', 'interface' ),
      TUnitPiece.Make( 'uses UA, UB;', 'uses UC;' ),
      TUnitPiece.Make( 'type', 'procedure P; type' ),
      TUnitPiece.Make( 'TFoo = class( TBase )', 'TFoo = record' ),
      TUnitPiece.Make( 'procedure Run;', 'FKind: ( eOne, eTwo );' ),
      TUnitPiece.Make( 'end;', 'FLast: Integer; end;' ),
      TUnitPiece.Make( 'TMid = class;', 'const cMid = 1;' ),
      TUnitPiece.Make( 'TSet = set of ( eThree, eFour );', 'TSub = class end; procedure Q;' ),
      TUnitPiece.Make( 'TBar', 'TBaz' ),
      TUnitPiece.Make( '= class FX: Integer; end;', '= ( eFive, eSix );' ),
      TUnitPiece.Make( 'procedure', 'function' ),
      TUnitPiece.Make( 'Work', 'Rest' ),
      TUnitPiece.Make( '( A: Integer; B: TFoo );', ': Integer;' ),
      TUnitPiece.Make( 'var VA,', 'threadvar VB,' ),
      TUnitPiece.Make( 'VC', 'VD, VE' ),
      TUnitPiece.Make( ': Integer;', ': ( eSeven, eEight );' ),
      TUnitPiece.Make( 'const cLast = 1;', 'function Last: Integer;' ),
      TUnitPiece.Make( 'implementation', 'resourcestring sText = ''x''; implementation' ),
      TUnitPiece.Make( 'procedure Hidden; begin end; end.', 'end.' ) ], False,
    procedure( ASource: UTF8String )
    var
      oPart         : TUnitExportsDatabase;
    begin
      var oWhole    := TUnitExportsDatabase.Create;
      try
        oWhole.ScanSource( 'Gfx', 'Gfx.pas', ASource );
        var oKnown  := oWhole.FindUnit( 'Gfx' );
        var bReadable := True;
        for var bX := False to True do
          for var bY := False to True do
          begin
            var sSeen := Compiled( ASource, bX, bY );
            oPart   := TUnitExportsDatabase.Create;
            try
              oPart.ScanSource( 'Gfx', 'Gfx.pas', sSeen );
              var oSeen := oPart.FindUnit( 'Gfx' );
              bReadable := bReadable and not oSeen.Incomplete;
              if oSeen.Incomplete or oKnown.Incomplete then
                Continue;
              for var Item in oSeen.ExportList do
                if oWhole.FindUnitsForIdentifier( Item.Identifier ) = nil then
                  Assert.Fail( Format( '%s is hidden'#13#10'%s'#13#10'is seen as'#13#10'%s',
                      [ Item.Identifier, UTF8ToString( ASource ), UTF8ToString( sSeen ) ] ) );
              for var sUsed in oSeen.InterfaceUses do
                if oKnown.InterfaceUses.IndexOf( sUsed ) < 0 then
                  Assert.Fail( Format( 'the use of %s is hidden'#13#10'%s', [ sUsed, UTF8ToString( ASource ) ] ) );
            finally
              oPart.Free;
            end;
          end;
        if oKnown.Incomplete = bReadable then
          Assert.Fail( Format( 'Incomplete is %s'#13#10'%s', [ BoolToStr( oKnown.Incomplete, True ), UTF8ToString( ASource ) ] ) );
        if bReadable then
          Inc( iKnown );
      finally
        oWhole.Free;
      end;
    end );
  Assert.IsTrue( iKnown > 2000, Format( 'only %d units could be read under every condition', [ iKnown ] ) );
end;

procedure TTestUnitExportsDatabase.TestConditionalHeadingsHideNothing;
const
  Headings          : array[ 0..5 ] of string = (
    '{$IFDEF X} TFoo = class( A ) {$ELSE} TFoo = class( B ) {$ENDIF}',
    'TFoo = {$IFDEF X} class {$ELSE} record {$ENDIF}',
    'TFoo = class( {$IFDEF X} A ) {$ELSE} B ) {$ENDIF}',
    'TFoo = class {$IFDEF X} ( A {$ELSE} ( B {$ENDIF} )',
    '{$IF V > 3} TFoo = class( A ) {$ELSEIF V > 2} TFoo = class( B ) {$ELSE} TFoo = class( C ) {$IFEND}',
    '{$IFDEF X} {$IFDEF Y} TFoo = class( A ) {$ELSE} TFoo = class( B ) {$ENDIF} {$ELSE} TFoo = class( C ) {$ENDIF}' );
var
  DB                : TUnitExportsDatabase;
begin
  for var sHeading in Headings do
  begin
    DB              := TUnitExportsDatabase.Create;
    try
      DB.ScanSource( 'Gfx', 'Gfx.pas', Src( [
            'unit Gfx;', 'interface', 'type', sHeading, '    procedure Run;', '  end;', '  TAfter = class end;',
            'procedure Work;', '{$IFDEF Z}', 'procedure OnlyZ;', '{$ELSE}', 'procedure NotZ;', '{$ENDIF}',
            'implementation', 'end.' ] ) );
      Assert.IsTrue( HasExport( DB, 'Gfx', 'TFoo', ekType ), sHeading );
      Assert.IsTrue( HasExport( DB, 'Gfx', 'TAfter', ekType ), sHeading );
      for var sRoutine in [ 'Work', 'OnlyZ', 'NotZ' ] do
        Assert.IsTrue( HasExport( DB, 'Gfx', sRoutine, ekProcedure ), sRoutine + ' after ' + sHeading );
      Assert.IsFalse( HasExport( DB, 'Gfx', 'Run', ekProcedure ), 'a method is no name of the unit: ' + sHeading );
    finally
      DB.Free;
    end;
  end;
end;

/// <summary>The text after moves between the clauses of a unit, with no analysis.</summary>
/// <param name="ASource">The unit.</param>
/// <param name="ADown">The units to move to the implementation.</param>
/// <param name="AUp">The units to move to the interface.</param>
/// <param name="AError">Receives the reason of a refusal.</param>
/// <returns>The text; unchanged when refused.</returns>
function Moved( const ASource: UTF8String; const ADown, AUp: TArray<string>; out AError: string ): UTF8String;
var
  Placements        : TArray<TUnitPlacement>;
begin
  SetLength( Placements, Length( ADown ) + Length( AUp ) );
  for var I := 0 to High( Placements ) do
    if I < Length( ADown ) then
    begin
      Placements[ I ].UnitName := ADown[ I ];
      Placements[ I ].RecommendedSection := usImplementation;
    end
    else
    begin
      Placements[ I ].UnitName := AUp[ I - Length( ADown ) ];
      Placements[ I ].CurrentSection := usImplementation;
    end;
  var oRefactorer   := TUsesClauseRefactorer.Create( nil );
  try
    Result          := oRefactorer.GenerateRefactoredSource( ASource, Placements, AError );
  finally
    oRefactorer.Free;
  end;
end;

procedure TTestUsesClauseRefactorer.TestLineCommentLandsBehindItsEntry;
const
  BREAK             = #13#10'  ';

  procedure Check( const AInterface, AImplementation: string; const ADown, AUp: TArray<string>;
    const ANewInterface, ANewImplementation: string );
  var
    sError          : string;

    function UnitWith( const AFirst, ASecond: string ): UTF8String;
    begin
      Result        := Src( [ 'unit Subject;', 'interface' + AFirst, 'implementation' + ASecond, 'end.' ] );
    end;

  begin
    var sResult     := Moved( UnitWith( AInterface, AImplementation ), ADown, AUp, sError );
    Assert.AreEqual( '', sError, AInterface + AImplementation );
    AssertSource( UnitWith( ANewInterface, ANewImplementation ), sResult, AInterface + AImplementation );
  end;

const
  USES_             = #13#10'uses';
  FOO_FIRST         = USES_ + BREAK + 'Foo, // why' + BREAK + 'Bar;';
  BAR_ONLY          = USES_ + BREAK + 'Bar;';
begin
  // Down, to the front
  Check( FOO_FIRST, USES_ + BREAK + 'Z;', [ 'Foo' ], [], BAR_ONLY, USES_ + BREAK + 'Foo, // why' + BREAK + 'Z;' );
  Check( FOO_FIRST, USES_ + ' Y, Z;', [ 'Foo' ], [], BAR_ONLY, USES_ + ' Foo, // why' + BREAK + 'Y, Z;' );
  Check( USES_ + BREAK + 'A,' + BREAK + 'Foo, // why' + BREAK + 'B, // because' + BREAK + 'Bar;', USES_ + BREAK + 'Z;', [ 'Foo', 'B' ], [],
    USES_ + BREAK + 'A,' + BREAK + 'Bar;', USES_ + BREAK + 'Foo, // why' + BREAK + 'B, // because' + BREAK + 'Z;' );
  Check( USES_ + BREAK + 'A,' + BREAK + 'Foo, // why' + BREAK + 'B,' + BREAK + 'Bar;', USES_ + BREAK + 'Z;', [ 'A', 'Foo', 'B' ], [],
    BAR_ONLY, USES_ + BREAK + 'A,' + BREAK + 'Foo, // why' + BREAK + 'B, Z;' );
  // Into a new clause
  Check( USES_ + BREAK + 'A,' + BREAK + 'Foo, // why' + BREAK + 'Bar;', '', [ 'A', 'Foo' ], [], BAR_ONLY,
    #13#10 + USES_ + BREAK + 'A,' + BREAK + 'Foo; // why' );
  Check( FOO_FIRST, ' // the code', [ 'Foo' ], [], BAR_ONLY, ' // the code'#13#10 + USES_ + BREAK + 'Foo; // why' );
  // Up, to the end
  Check( USES_ + ' Bar;', USES_ + BREAK + 'A, // note' + BREAK + 'B;', [], [ 'A' ], USES_ + ' Bar,' + BREAK + 'A; // note', USES_ + BREAK + 'B;' );
  Check( USES_ + BREAK + 'Bar; // about Bar', USES_ + BREAK + 'A, // note' + BREAK + 'B;', [], [ 'A' ],
    USES_ + BREAK + 'Bar, // about Bar' + BREAK + 'A; // note', USES_ + BREAK + 'B;' );
  Check( USES_ + BREAK + 'Bar; // about Bar', USES_ + ' A, B;', [], [ 'A' ], USES_ + BREAK + 'Bar, // about Bar' + BREAK + 'A;', USES_ + ' B;' );
  Check( USES_ + BREAK + 'Bar // about Bar' + BREAK + ';', USES_ + BREAK + 'A, // note' + BREAK + 'B;', [], [ 'A' ],
    USES_ + BREAK + 'Bar // about Bar' + BREAK + ',' + BREAK + 'A; // note', USES_ + BREAK + 'B;' );
  // Every unit of the target leaves
  Check( USES_ + ' Foo;', USES_ + BREAK + 'A, // note' + BREAK + 'B;', [ 'Foo' ], [ 'A' ], USES_ + ' A; // note', USES_ + BREAK + 'Foo, B;' );
end;

procedure TTestUsesClauseRefactorer.TestLineCommentWithoutAPlaceIsRefused;
var
  sError            : string;
begin
  var sSource       := Src( [ 'unit Subject;', 'interface', 'uses', '  Foo, // why', '  Bar;', 'implementation', 'uses Foo, Z;', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), 'the target lists it' );
  Assert.Contains( sError, 'Foo' );
  Assert.Contains( sError, '// comment' );
  sSource           := Src( [ 'unit Subject;', 'interface', 'uses Bar; const cX = 1;', 'implementation', 'uses', '  A, // note', '  B;', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [], [ 'A' ], sError ), 'code follows the clause' );
  Assert.Contains( sError, '// comment' );
  // The same with nothing to lose
  sSource           := Src( [ 'unit Subject;', 'interface', 'uses', '  Foo,', '  Bar;', 'implementation', 'uses Foo, Z;', 'end.' ] );
  Moved( sSource, [ 'Foo' ], [], sError );
  Assert.AreEqual( '', sError );
end;

procedure TTestUsesClauseRefactorer.TestMovedUnitIsNotGluedToUses;
var
  sError            : string;
begin
  for var sClause in [ 'uses{ VCL }Forms;', 'uses{$IFDEF X}A,{$ENDIF} B;', 'uses//note'#13#10'  B;', 'uses(*x*)B;' ] do
  begin
    var sSource     := Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', sClause, 'end.' ] );
    var Before      := TUnitParts.Read( sSource );
    var After       := TUnitParts.Read( Moved( sSource, [ 'Foo' ], [], sError ) );
    Assert.AreEqual( '', sError, sClause );
    Assert.AreEqual( 'Foo,' + Before.ImplementationUses, After.ImplementationUses, sClause );
    Assert.AreEqual( Before.Code, After.Code, sClause );
  end;
end;

procedure TTestUsesClauseRefactorer.TestCommentAboveAUnitStaysAboveIt;
var
  sError            : string;
begin
  var sResult       := Moved( Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', 'uses', '  A,',
        '  // B must come before C', '  B,', '  C;', 'end.' ] ), [ 'Foo' ], [ 'A' ], sError );
  Assert.AreEqual( '', sError );
  AssertSource( Src( [ 'unit Subject;', 'interface', 'uses Bar, A;', 'implementation', 'uses', '  Foo,',
        '  // B must come before C', '  B,', '  C;', 'end.' ] ), sResult, 'the comment is on its own line' );

  // The unit that leaves takes its line, and the comment below is indented more
  sResult           := Moved( Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', 'uses', 'A, // note',
        '  // B must come before C', '  B,', '  C;', 'end.' ] ), [ 'Foo' ], [ 'A' ], sError );
  Assert.AreEqual( '', sError );
  Assert.DoesNotContain( string( sResult ), 'Foo, ', 'nothing behind Foo on its line' );
  Assert.Contains( string( sResult ), '// B must come before C'#13#10'  B,' );

  // Two comments on the line above
  sResult           := Moved( Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', 'uses', '  A,',
        '  { x } // about B', '  B;', 'end.' ] ), [ 'Foo' ], [ 'A' ], sError );
  Assert.AreEqual( '', sError );
  AssertSource( Src( [ 'unit Subject;', 'interface', 'uses Bar, A;', 'implementation', 'uses', '  Foo,',
        '  { x } // about B', '  B;', 'end.' ] ), sResult, 'both comments stay above B' );
end;

procedure TTestUsesClauseRefactorer.TestCommentOverTwoLinesIsNotSplit;
var
  sError            : string;
begin
  var sSource       := Src( [ 'unit Subject;', 'interface', 'uses', '  Foo, // needed for X', '       // and for Y', '  Bar;',
        'implementation', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), 'the comment of the unit that leaves' );
  Assert.Contains( sError, 'line below' );

  sSource           := Src( [ 'unit Subject;', 'interface', 'uses', '  Bar; // about Bar', '     // more', 'implementation', 'uses A, B;', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [], [ 'A' ], sError ), 'the comment of the unit that was last' );
  Assert.Contains( sError, 'line below' );

  sSource           := Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation // the work', '               // and more', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), 'the comment of the section' );
  Assert.Contains( sError, 'line below' );

  sSource           := Src( [ 'unit Subject;', 'interface', 'uses', '  Foo, // needed for X', '  // Bar must come last', '  Bar;',
        'implementation', 'end.' ] );
  Moved( sSource, [ 'Foo' ], [], sError );
  Assert.AreEqual( '', sError, 'a comment of the next unit' );
end;

procedure TTestUsesClauseRefactorer.TestInitializationBlockBehindDirectives;

  function Found( const ATail: array of string ): Boolean;
  begin
    var oLexer      := TDelphiLexer.Create( '', Src( [ 'unit Runner;', 'interface', 'implementation',
          'procedure Go;', 'begin', 'end;' ] ) + #13#10 + Src( ATail ) );
    try
      Result        := HasInitializationBlock( oLexer );
    finally
      oLexer.Free;
    end;
  end;

begin
  Assert.IsTrue( Found( [ 'begin', 'try', 'Go;', '{$IFDEF D}', 'except', 'Go;', 'end;', '{$ELSE}', 'finally', 'Go;', 'end;', '{$ENDIF}', 'end.' ] ),
    'both branches close the try' );
  Assert.IsTrue( Found( [ 'begin', 'try', 'Go;', '{$IFDEF D}', 'finally', 'end;', '{$ENDIF}', '{$IFNDEF D}', 'except', 'end;', '{$ENDIF}', 'end.' ] ),
    'two conditions close the try' );
  Assert.IsTrue( Found( [ '{$IFDEF REG}', 'begin', 'Go;', 'end.', '{$ELSE}', 'end.', '{$ENDIF}' ] ), 'two endings, the block first' );
  Assert.IsTrue( Found( [ '{$IFDEF REG}', 'end.', '{$ELSE}', 'begin', 'Go;', 'end.', '{$ENDIF}' ] ), 'two endings, the block second' );
  Assert.IsTrue( Found( [ 'begin', 'Go;', 'end.', 'old: procedure Go; begin end; end.' ] ), 'text after the end' );
  Assert.IsTrue( Found( [ '{$I init.inc}', 'end.' ] ), 'an include may hold the block' );
  Assert.IsTrue( Found( [ '{$IFDEF D}', 'begin', '{$ELSE}', 'begin', 'Go;', '{$ENDIF}', 'end.' ] ), 'two beginnings' );
  Assert.IsTrue( Found( [ '{$IFDEF D}{$I init.inc}{$ELSE}', 'procedure Last;', 'begin', 'end;', '{$ENDIF}', 'end.' ] ), 'an include in the first branch' );
  Assert.IsTrue( Found( [ '{$I init.inc}', '{$IFDEF D}', 'procedure Last;', 'begin', 'end;', '{$ENDIF}', 'end.' ] ), 'an include before a condition' );
  Assert.IsTrue( Found( [ 'begin', 'asm', 'nop', 'end;', 'end.' ] ), 'a block with assembler' );
  Assert.IsTrue( Found( [ '{$I body.inc}' ] ), 'the end stands in the include' );

  Assert.IsFalse( Found( [ 'end.', 'old: begin end.' ] ), 'no block, text after the end' );
  Assert.IsFalse( Found( [ '{$I routines.inc}', 'procedure Last;', 'begin', 'end;', 'end.' ] ), 'a routine follows the include' );
  Assert.IsFalse( Found( [ '{$I routines.inc}', '{$IFDEF D}', 'procedure Last;', 'begin', 'end;', '{$ELSE}', 'procedure Last;', 'begin', 'end;',
        '{$ENDIF}', 'end.' ] ), 'a routine follows the include in every branch' );
  Assert.IsFalse( Found( [ '{$I+}', 'end.' ] ), 'a switch, not an include' );
  Assert.IsFalse( Found( [ '{$IFDEF REG}', 'end.', '{$ELSE}', 'end.', '{$ENDIF}' ] ), 'two endings, no block' );
  Assert.IsFalse( Found( [ 'procedure P;', '{$IFDEF D}', 'begin', '{$ELSE}', 'begin', 'Go;', '{$ENDIF}', 'end;', 'end.' ] ), 'a routine with two beginnings' );
  Assert.IsFalse( Found( [ 'procedure P;', 'begin', '{$IFDEF D}', 'try', '{$ENDIF}', 'Go;', '{$IFDEF D}', 'finally', 'end;', '{$ENDIF}', 'end;',
        'procedure Last;', 'begin', 'end;', 'end.' ] ), 'a routine with a conditional try, and another routine' );
end;

procedure TTestUsesClauseRefactorer.TestInitializationBlockIsNotGuessed;

  function Found( const ADeclaration, ATail: string ): Boolean;
  begin
    var oLexer      := TDelphiLexer.Create( '', Src( [ 'unit Runner;', 'interface', 'implementation', ADeclaration,
          'procedure Go;', 'begin', '  try', '    case 1 of', '      1: ;', '    end;', '  finally', '  end;', 'end;', ATail, 'end.' ] ) );
    try
      Result        := HasInitializationBlock( oLexer );
    finally
      oLexer.Free;
    end;
  end;

begin
  for var sDeclaration in [ '', 'type TAccess = class( TWinControl );', 'type TFwd = class; TRef = class of TObject;',
      'type TList2 = class( TList<TArray<Integer>> );', 'type TShut = class sealed( TObject );', 'type IFwd = interface;',
      'type TShape = record case Integer of 0: ( A: Integer ); 1: ( B: record case Byte of 0: ( C: Byte ) end ) end;',
      'type TBody = class( TObject ) FA: Integer; procedure P; end;', 'type IBody = interface [ ''{0}'' ] procedure P; end;',
      'type TNested = class type TIn = record FB: Byte; end; end;', 'type TBox<T: record> = class end;', 'type TTwo<K: record; V: class> = class end;',
      'type THelp = record helper for Integer procedure P; end;' ] do
  begin
    Assert.IsFalse( Found( sDeclaration, '' ), 'no block: ' + sDeclaration );
    Assert.IsTrue( Found( sDeclaration, 'begin' ), 'a block: ' + sDeclaration );
  end;
end;

procedure TTestUsesClauseRefactorer.TestMovesInBothDirectionsAtOnePlace;
var
  sError            : string;
begin
  var sResult       := Moved( Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', 'uses', '  A, // note', '  B;', 'end.' ] ),
    [ 'Foo' ], [ 'A' ], sError );
  Assert.AreEqual( '', sError );
  AssertSource( Src( [ 'unit Subject;', 'interface', 'uses Bar,', '  A; // note', 'implementation', 'uses', '  Foo, B;', 'end.' ] ), sResult,
    'Foo goes to the first unit that stays' );
end;

procedure TTestUsesClauseRefactorer.TestUnitListedUnderAConditionInTheTargetIsRefused;
var
  sError            : string;
begin
  var sSource       := Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', 'uses {$IFDEF X}Foo,{$ENDIF} B;', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), 'nothing is changed' );
  Assert.Contains( sError, 'Foo' );
  Assert.Contains( sError, 'conditional' );
end;

procedure TTestUsesClauseRefactorer.TestUnitInAConditionalTargetClauseIsRefused;
var
  sError            : string;
begin
  for var sClause in [ '{$IFDEF X}uses Foo;{$ENDIF}', '{$IFDEF X} uses A, Foo; {$ELSE} uses A; {$ENDIF}',
      '{$IFDEF X} uses A; {$ELSE} uses A, Foo; {$ENDIF}', 'uses {$IFDEF X} Foo; {$ELSE} A; {$ENDIF}',
      '{$IFDEF X}uses A,{$ELSE}uses Foo;{$ENDIF}{$IFDEF X}C;{$ENDIF}' ] do
  begin
    var sSource     := Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', sClause, 'end.' ] );
    AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), 'nothing is changed: ' + sClause );
    Assert.Contains( sError, 'conditional', sClause );
  end;
end;

procedure TTestUsesClauseRefactorer.TestConditionalHeadingIsRefused;
var
  sError            : string;
begin
  var sSource       := Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', '{$IFDEF X}', 'implementation', '{$ELSE}', 'var F: TFoo;',
      'implementation', '{$ENDIF}', 'uses B;', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), 'nothing is changed' );
  Assert.Contains( sError, 'heading' );
end;

procedure TTestUsesClauseRefactorer.TestEditCheckSeesEveryBuild;

  function Problem( const ABefore, AAfter: string; const ARest: string = 'end.'; const ARestAfter: string = 'end.' ): string;
  var
    rChange         : TUsesChange;
  begin
    rChange.UnitName := 'Foo';
    rChange.Action  := uaRemove;
    rChange.Section := usInterface;
    Result          := UsesChangeProblem( Src( [ 'unit Subject;', 'interface', ABefore, 'implementation', ARest ] ),
      Src( [ 'unit Subject;', 'interface', AAfter, 'implementation', ARestAfter ] ), [ rChange ] );
  end;

begin
  Assert.AreEqual( '', Problem( 'uses {$IFDEF X}A,{$ENDIF} Foo, B;', 'uses {$IFDEF X}A,{$ENDIF} B;' ) );
  Assert.Contains( Problem( 'uses {$IFDEF X}A,{$ENDIF} Foo, B;', 'uses {$IFDEF X}{$ENDIF}A, B;' ), 'conditional', 'A is always used now' );
  Assert.Contains( Problem( 'uses A, {$IFDEF X}B,{$ELSE}C,{$ENDIF} Foo;', 'uses A, {$IFDEF X}B,{$ELSE}C{$ENDIF};' ), 'conditional',
    'with X, a comma stands before the ";"' );
  Assert.Contains( Problem( 'uses Foo, A;', 'uses Foo, A;' ), 'Foo', 'it is still there' );
  Assert.Contains( Problem( 'uses Foo, A;', 'uses B;' ), 'would not be right', 'another unit was changed' );
  Assert.Contains( Problem( 'uses Foo, A;', 'uses B; uses A;' ), 'would not be right', 'a second clause' );
  Assert.Contains( Problem( 'uses Foo, A;', '{$IFDEF X}uses B;{$ENDIF} uses A;' ), 'would not be right', 'a second clause with X' );
  Assert.AreEqual( '', Problem( 'uses Foo, A;', 'uses A;', 'uses Foo; end.', 'uses Foo; end.' ) );
  Assert.Contains( Problem( 'uses Foo, A;', 'uses A;', 'uses Foo; end.', 'end.' ), 'Foo', 'it left the other clause too' );
  Assert.Contains( Problem( 'uses Foo, A;', 'uses A;', '{$I All.inc}', '{$I All.inc}' ), 'include file', 'the file holds the rest of the unit' );
end;

procedure TTestUsesClauseRefactorer.TestCommentLineBetweenLeavingEntriesIsKept;
var
  sError            : string;
begin
  var sSource       := Src( [ 'unit Subject;', 'interface', 'uses', '  Foo, // a', '  // --- VCL ---', '  Bar, // b', '  Baz;', 'implementation', 'end.' ] );
  AssertSource( sSource, Moved( sSource, [ 'Foo', 'Bar' ], [], sError ), 'nothing is changed' );
  Assert.Contains( sError, 'comment' );
  Assert.Contains( string( Moved( sSource, [ 'Foo' ], [], sError ) ), '// --- VCL ---', 'one that leaves by itself' );
  Assert.AreEqual( '', sError );
end;

procedure TTestUsesClauseRefactorer.TestOnlyAQuestionTheEditCanAnswerIsRefused;
var
  sError            : string;
begin
  var sSource       := Src( [ 'unit Subject;', 'interface', 'uses Foo, {$IFOPT D+} DebugUnit, {$ENDIF} Bar;', 'implementation',
      'uses {$IFOPT C+} Checks, {$ELSE} NoChecks, {$ENDIF} B;', 'end.' ] );
  AssertSource( Src( [ 'unit Subject;', 'interface', 'uses {$IFOPT D+} DebugUnit, {$ENDIF} Bar;', 'implementation',
        'uses Foo, {$IFOPT C+} Checks, {$ELSE} NoChecks, {$ENDIF} B;', 'end.' ] ), Moved( sSource, [ 'Foo' ], [], sError ), sError );
  for var sCondition in [ 'Declared( TFoo )', 'FooVersion > 3', 'not Declared( TFoo ) and Defined( X )' ] do
  begin
    sSource         := Src( [ 'unit Subject;', 'interface', 'uses Foo, {$IF ' + sCondition + '} Extra, {$IFEND} Bar;', 'implementation', 'end.' ] );
    AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), sCondition );
    Assert.Contains( sError, 'what is declared', sCondition );
  end;
  sSource           := Src( [ 'unit Subject;', 'interface', 'uses Foo, {$IF ( CompilerVersion >= 23.0 ) and not Defined( X )} Extra, {$IFEND} Bar;',
      'implementation', 'end.' ] );
  Moved( sSource, [ 'Foo' ], [], sError );
  Assert.AreEqual( '', sError );
end;

procedure TTestUsesClauseRefactorer.TestACommentIsNotLeftDescribingAnotherUnit;
var
  sError            : string;

  function UnitWith( const AInterface: string; const AImplementation: string = 'uses Z;' ): UTF8String;
  begin
    Result          := Src( [ 'unit Subject;', 'interface', AInterface, 'implementation', AImplementation, 'end.' ] );
  end;

begin
  for var sClause in [
      'uses'#13#10'  A,'#13#10'  Foo; // about Foo',
      'uses'#13#10'  A,'#13#10'  Foo; { about Foo }',
      'uses A, Foo { about Foo };',
      'uses A, Foo {about Foo}, C;',
      'uses A, Foo (* about *) , C;',
      'uses'#13#10'  A,'#13#10'  Foo, { about Foo }'#13#10'  C;',
      'uses'#13#10'  Foo, (* one *) { two }'#13#10'  C;',
      'uses'#13#10'  Foo, (* one *) // two'#13#10'  C;',
      'uses Foo; // about Foo',
      'uses Foo { about Foo };' ] do
  begin
    var sSource     := UnitWith( sClause );
    AssertSource( sSource, Moved( sSource, [ 'Foo' ], [], sError ), sClause );
    Assert.Contains( sError, 'comment', sClause );
    Assert.Contains( sError, 'Foo', sClause );
  end;
  // Every entry of the clause leaves and another takes its place
  var sBoth         := UnitWith( 'uses Foo; // about Foo', 'uses Z, B;' );
  AssertSource( sBoth, Moved( sBoth, [ 'Foo' ], [ 'B' ], sError ), 'replaced' );
  Assert.Contains( sError, 'comment' );

  AssertSource( UnitWith( 'uses A, { about C } C;', 'uses Foo, Z;' ),
    Moved( UnitWith( 'uses A, Foo, { about C } C;' ), [ 'Foo' ], [], sError ), 'before the next unit' );
  Assert.AreEqual( '', sError );
  AssertSource( UnitWith( 'uses A,'#13#10'  // about C'#13#10'  C;', 'uses Foo, Z;' ),
    Moved( UnitWith( 'uses A, Foo,'#13#10'  // about C'#13#10'  C;' ), [ 'Foo' ], [], sError ), 'on the next line' );
  Assert.AreEqual( '', sError );
  AssertSource( UnitWith( 'uses B; // about B', 'uses Foo, Z;' ),
    Moved( UnitWith( 'uses Foo, B; // about B' ), [ 'Foo' ], [], sError ), 'another unit''s' );
  Assert.AreEqual( '', sError );
  AssertSource( UnitWith( 'uses A;'#13#10'// the types', 'uses Foo, Z;' ),
    Moved( UnitWith( 'uses A, Foo;'#13#10'// the types' ), [ 'Foo' ], [], sError ), 'below the clause' );
  Assert.AreEqual( '', sError );
end;

procedure TTestUsesClauseRefactorer.TestManyConditionalEntriesDoNotStopAMove;
var
  sError            : string;
begin
  var sEntries      := '';
  for var I := 1 to 30 do
    sEntries        := sEntries + Format( '{$IFDEF S%d}U%d,{$ENDIF} ', [ I, I ] );
  Assert.AreEqual( string( Src( [ 'unit Subject;', 'interface', 'uses Bar;', 'implementation', 'uses Foo, Baz,', sEntries + 'B;',
        'end.' ] ) ),
    string( Moved( Src( [ 'unit Subject;', 'interface', 'uses Foo, Bar;', 'implementation', 'uses Baz,', sEntries + 'B;', 'end.' ] ),
      [ 'Foo' ], [], sError ) ) );
  Assert.AreEqual( '', sError );
end;

procedure TTestUsesClauseRefactorer.TestMovesAreRightUnderEveryCondition;
var
  iPlanned          : Integer;
begin
  for var bDown := False to True do
    for var bListed := False to True do
    begin
      var bToImplementation := bDown;
      var sOtherUnit: string := 'E';
      if bListed then
        sOtherUnit  := 'Foo';
      var sTarget   := 'uses C, D;';
      if bListed then
        sTarget     := 'uses C, Foo, D;';
      var sInterface := 'uses Foo, B;';
      var sImplementation := sTarget;
      if not bDown then
      begin
        sInterface  := sTarget;
        sImplementation := 'uses Foo, B;';
      end;
      iPlanned      := 0;
      ForEachConditionalUnit( [
          TUnitPiece.Make( 'unit Subject;', 'unit Subject;' ),
          TUnitPiece.Make( 'interface', 'interface' ),
          TUnitPiece.Make( sInterface, 'uses ' + sOtherUnit + ';' ),
          TUnitPiece.Make( 'type TA = class end;', 'const cA = 1;' ),
          TUnitPiece.Make( 'type TB = interface end;', '' ),
          TUnitPiece.Make( 'implementation', 'implementation' ),
          TUnitPiece.Make( sImplementation.Substring( 0, sImplementation.IndexOf( ',' ) ), 'uses ' + sOtherUnit ),
          TUnitPiece.Make( sImplementation.Substring( sImplementation.IndexOf( ',' ) ), ';' ),
          TUnitPiece.Make( 'procedure Local; begin end;', 'uses G;' ),
          TUnitPiece.Make( 'end.', 'begin end.' ) ], True,
        procedure( ASource: UTF8String )
        var
          sResult   : UTF8String;
          sError    : string;
        begin
          if bToImplementation then
            sResult := Moved( ASource, [ 'Foo' ], [], sError )
          else
            sResult := Moved( ASource, [], [ 'Foo' ], sError );
          if sError <> '' then
            Exit;
          Inc( iPlanned );
          var sFault := ConditionalEditFault( ASource, sResult, 'Foo', bToImplementation, False, bToImplementation );
          if sFault <> '' then
            Assert.Fail( sFault );
        end );
      Assert.IsTrue( iPlanned > 150, Format( 'only %d moves were planned', [ iPlanned ] ) );
    end;
end;

procedure TTestUsesClauseRefactorer.TestEveryLayoutKeepsTheUnitReadable;
type
  /// <summary>A pair of clauses and what moves between them.</summary>
  TCase = record
    /// <summary>The interface's units, separated by blanks.</summary>
    InterfaceUnits: string;
    /// <summary>The implementation's units.</summary>
    ImplementationUnits: string;
    /// <summary>The units to move down.</summary>
    Down: string;
    /// <summary>The units to move up.</summary>
    Up: string;
  end;
const
  Cases             : array[ 0..18 ] of TCase = (
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'A'; Up: '' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'B'; Up: '' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'C'; Up: '' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'A B'; Up: '' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: ''; Up: 'D E' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'A B C'; Up: '' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: ''; Up: 'D' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: ''; Up: 'E' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: ''; Up: 'F' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'A'; Up: 'D' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'C'; Up: 'D E' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'A C'; Up: 'D F' ),
    ( InterfaceUnits: 'A B C'; ImplementationUnits: 'D E F'; Down: 'A B C'; Up: 'D E F' ),
    ( InterfaceUnits: 'A B'; ImplementationUnits: ''; Down: 'A'; Up: '' ),
    ( InterfaceUnits: 'A B'; ImplementationUnits: ''; Down: 'A B'; Up: '' ),
    ( InterfaceUnits: ''; ImplementationUnits: 'D E'; Down: ''; Up: 'E' ),
    ( InterfaceUnits: ''; ImplementationUnits: 'D E'; Down: ''; Up: 'D E' ),
    ( InterfaceUnits: 'A'; ImplementationUnits: 'D'; Down: 'A'; Up: '' ),
    ( InterfaceUnits: 'A'; ImplementationUnits: 'D'; Down: ''; Up: 'D' ) );
var
  iRefused          : Integer;
begin
  for var rCase in Cases do
  begin
    var aInterface  := rCase.InterfaceUnits.Split( [ ' ' ], TStringSplitOptions.ExcludeEmpty );
    var aImplementation := rCase.ImplementationUnits.Split( [ ' ' ], TStringSplitOptions.ExcludeEmpty );
    var aDown       := rCase.Down.Split( [ ' ' ], TStringSplitOptions.ExcludeEmpty );
    var aUp         := rCase.Up.Split( [ ' ' ], TStringSplitOptions.ExcludeEmpty );
    var iPlanned    := 0;
    iRefused        := 0;
    ForEachUsesLayout( aInterface, aImplementation,
      procedure( ASource: UTF8String )
      var
        sError      : string;
      begin
        var sResult := Moved( ASource, aDown, aUp, sError );
        if sError <> '' then
        begin
          Assert.DoesNotContain( sError, 'overlap', UTF8ToString( ASource ) );
          Inc( iRefused );
          Exit;
        end;
        Inc( iPlanned );
        var Before  := TUnitParts.Read( ASource );
        var After   := TUnitParts.Read( sResult );
        var sWhat   := #13#10'down: ' + rCase.Down + ', up: ' + rCase.Up + #13#10 + UTF8ToString( ASource ) + #13#10'became'#13#10 + UTF8ToString( sResult );
        Assert.AreEqual( ChangedUses( Before.InterfaceUses, aDown, [], aUp ), After.InterfaceUses, False, 'interface' + sWhat );
        Assert.AreEqual( ChangedUses( Before.ImplementationUses, aUp, aDown, [] ), After.ImplementationUses, False, 'implementation' + sWhat );
        Assert.AreEqual( Before.Code, After.Code, False, 'the other code' + sWhat );
        Assert.AreEqual( Before.Remarks, After.Remarks, False, 'comments and directives' + sWhat );
        Assert.AreEqual( Before.EntryComments, After.EntryComments, False, 'the comments behind entries' + sWhat );
      end );
    Assert.IsTrue( iPlanned > 200, Format( 'down: %s, up: %s: only %d layouts could be changed, %d were refused',
        [ rCase.Down, rCase.Up, iPlanned, iRefused ] ) );
  end;
end;

{ TTestPlacementSummary }

/// <summary>One placement, without names.</summary>
/// <param name="ACurrent">Where the unit is.</param>
/// <param name="ARecommended">Where it ought to be.</param>
/// <returns>The placement; its string lists are nil.</returns>
function Placed( ACurrent, ARecommended: TUsesSection ): TUnitPlacement;
begin
  Result            := Default( TUnitPlacement );
  Result.CurrentSection := ACurrent;
  Result.RecommendedSection := ARecommended;
end;

procedure TTestPlacementSummary.TestCountsTheMoves;
begin
  Assert.AreEqual( '4 units, 2 to move (in bold)', PlacementSummary( [ Placed( usInterface, usInterface ),
    Placed( usInterface, usImplementation ), Placed( usImplementation, usInterface ), Placed( usImplementation, usImplementation ) ], True ) );
end;

procedure TTestPlacementSummary.TestSaysWhenNothingMoves;
begin
  Assert.AreEqual( '2 units, none to move', PlacementSummary( [ Placed( usInterface, usInterface ),
    Placed( usImplementation, usImplementation ) ], True ) );
  Assert.AreEqual( '1 unit, none to move', PlacementSummary( [ Placed( usInterface, usInterface ) ], True ) );
end;

procedure TTestPlacementSummary.TestSaysWhenItIsNoUnit;
begin
  Assert.AreEqual( 'Not a unit: only a unit has two uses clauses to move units between', PlacementSummary( nil, False ) );
end;

procedure TTestPlacementSummary.TestSaysWhenNoUnitIsUsed;
begin
  Assert.AreEqual( 'This unit uses no other unit', PlacementSummary( nil, True ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestUnitExportsDatabase );
  TDUnitX.RegisterTestFixture( TTestIdentifierUsageAnalyzer );
  TDUnitX.RegisterTestFixture( TTestUsesClauseRefactorer );
  TDUnitX.RegisterTestFixture( TTestUsesPlacementTraps );
  TDUnitX.RegisterTestFixture( TTestPlacementSummary );

end.

