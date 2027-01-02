{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>DeadCodeCore</c>, the analysis core of the Dead Code Detector.  Each case
/// feeds one or two small units through the collect and reference passes and asserts which
/// symbols are reported.  The detector's danger is a false "never referenced": a user who trusts
/// it deletes code that something still uses, so most cases prove a used symbol is NOT reported.
/// </summary>
unit TestDeadCodeCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture for the Dead Code Detector's analysis core.</summary>
  [ TestFixture ]
  TTestDeadCodeCore = class
  public
    /// <summary>
    /// Proves a routine declared in a unit's interface and called only from another unit is not
    /// reported.  The implementation header used to be collected as a second, unit-scoped symbol
    /// that only a call in the same file could mark as used.
    /// </summary>
    [ Test ]
    procedure TestInterfaceRoutineUsedFromOtherUnitIsNotReported;
    /// <summary>
    /// Proves a protected field used only by a descendant class in another unit is not reported:
    /// protected members are visible to descendants anywhere, not only in their own unit.
    /// </summary>
    [ Test ]
    procedure TestProtectedMemberUsedByDescendantInOtherUnitIsNotReported;
    /// <summary>
    /// Proves a private field read and written only by a property of a class declared in the
    /// interface section is not reported; references in the interface used to be ignored.
    /// </summary>
    [ Test ]
    procedure TestFieldUsedOnlyByInterfacePropertyIsNotReported;
    /// <summary>
    /// Proves the analyser still finds real dead code - an implementation-only routine nobody
    /// calls - and reports it on its 1-based line (it used to report the 0-based token line, so
    /// the list and navigation were one line off).
    /// </summary>
    [ Test ]
    procedure TestUnusedImplementationRoutineIsReportedOnOneBasedLine;
    /// <summary>
    /// Proves that with "Check procedures" off, a private method's parameter is not collected as a
    /// field, and that a private property is never collected as a field.
    /// </summary>
    [ Test ]
    procedure TestParametersAndPropertiesAreNotFields;
    /// <summary>
    /// Proves the declaration shapes the 2026-12-10 review found mis-collected ( parser Low #9 ): a routine declared
    /// <c>forward</c> and then defined is one symbol, reported once; the parameter of a method-pointer field
    /// ( <c>FOnX: procedure( Sender: TObject ) of object</c> ) is not a field; and <c>FA, FB: Integer</c> collects both
    /// fields, not only the last.
    /// </summary>
    [ Test ]
    procedure TestForwardMethodPointerAndFieldListShapes;
    /// <summary>A method of a record is reported with its type's name and visibility, not as a routine of the unit, and it does
    /// not hide an unused routine of the same name in the implementation.</summary>
    [ Test ]
    procedure TestRecordMethodsBelongToTheirType;
    /// <summary>
    /// Proves a member named by a directive word that is not reserved ( <c>Add</c>, <c>Remove</c>, <c>Index</c> ) is
    /// collected and its uses counted: an unused one is reported and a used one is not.  Before, such a name was never
    /// collected, so it could never be reported ( review 2026-12-10, parser Low #9 ).
    /// </summary>
    [ Test ]
    procedure TestDirectiveWordNamesAreCollected;
    /// <summary>
    /// Proves the shapes the 3.26.38 review found: an inline record field does not end its class ( a later field
    /// and method are still collected, the record's own field is not ); a forward routine's body is matched by its
    /// parameters, so a different overload in between is still collected; a directive word in a declaration
    /// ( <c>read</c>, <c>default</c>, <c>message</c> ) is not a use of a member of that name; and an include
    /// directive inside a field type does not swallow the next field.
    /// </summary>
    [ Test ]
    procedure TestInlineRecordForwardOverloadAndDirectiveContext;
    /// <summary>
    /// Proves a private method nobody calls is reported while one that is called is not: the name
    /// in the method's own implementation header (<c>procedure TThing.Unused;</c>) used to count as
    /// a reference, so no method with a body was ever reported.
    /// </summary>
    [ Test ]
    procedure TestUnusedPrivateMethodIsReported;
    /// <summary>Proves a message handler (<c>message WM_SIZE</c>), which the VCL calls by message number, is never reported.</summary>
    [ Test ]
    procedure TestMessageHandlerIsNotReported;
    /// <summary>Proves a field carrying an attribute (used through RTTI) is never reported.</summary>
    [ Test ]
    procedure TestAttributedFieldIsNotReported;
    /// <summary>Proves a reference inside an include file, scanned on behalf of its unit, marks a unit-local routine as used.</summary>
    [ Test ]
    procedure TestReferenceInIncludeFileCounts;
    /// <summary>
    /// Proves an include file is found through the search directories when it is not beside the
    /// unit ( a shared <c>jedi.inc</c> ), that a copy beside the unit wins, and that a name found
    /// nowhere resolves to nothing.  It used to be looked for only beside the unit, and every miss
    /// cut the whole report down to private and unit-local symbols.  <c>{$I *.inc}</c> names the
    /// unit's own include file.
    /// </summary>
    [ Test ]
    procedure TestIncludeFileResolvedThroughSearchDirs;
    /// <summary>Proves that, when some units could not be read, only private and unit-local symbols are reported.</summary>
    [ Test ]
    procedure TestLocalOnlyReportWhenUnitsSkipped;
    /// <summary>Proves a routine declared with an &amp; escape (<c>&amp;Sample</c>) is matched by its unescaped call.</summary>
    [ Test ]
    procedure TestEscapedNameMatchesPlainCall;
    /// <summary>
    /// Proves a method declared in a class's default section ( before any visibility keyword, which is public )
    /// and called only from another unit is not reported.  It used to be scoped private, so only a call in its
    /// own unit counted.
    /// </summary>
    [ Test ]
    procedure TestDefaultSectionMethodUsedFromOtherUnitIsNotReported;
    /// <summary>
    /// Proves members of a class declared after a class without a body ( <c>EFoo = class( Exception );</c>,
    /// the forward <c>TFwd = class;</c> or the metaclass <c>TFwdClass = class of TObject;</c> ) are reported
    /// under their own class name.  The class state used to stay on after a declaration with no body, so the
    /// next class's name was never taken and its unused method was reported as <c>EFoo.Unused</c>.
    /// </summary>
    [ Test ]
    procedure TestMembersAfterBodylessClassKeepTheirClassName;
    /// <summary>
    /// Proves a method in the default section of a class that may stream is not reported: it is published, so a form
    /// file can wire it without any code naming it.  A class whose whole ancestry is known and streams nothing, and a
    /// public method of a form, are still reported.
    /// </summary>
    [ Test ]
    procedure TestDefaultSectionOfAStreamedClassIsNotReported;
    /// <summary>
    /// Proves the methods of a class that lists an interface the project does not declare are not reported: the caller
    /// is outside, and a method such as AfterSave can be deleted without a compile error, so the notification silently
    /// stops.  That covers a method inherited from a project class, one reached through an interface that descends from an
    /// unknown one, and an implements delegate.
    /// </summary>
    [ Test ]
    procedure TestInterfaceFromOutsideTheProjectIsNotJudged;
    /// <summary>
    /// Proves methods the compiler calls without naming them are not reported: for..in calls GetEnumerator and
    /// MoveNext, and an interface reference calls QueryInterface, _AddRef and _Release.
    /// </summary>
    [ Test ]
    procedure TestMethodsTheCompilerCallsAreNotReported;
    /// <summary>
    /// Proves a routine whose name is also a directive word counts as used when it is called as a bare statement after
    /// a semicolon or a case label, while the directive itself after a header is still no reference.
    /// </summary>
    [ Test ]
    procedure TestDirectiveNamedRoutineCalledAsAStatementIsUsed;
    /// <summary>
    /// Proves a name in a unit's form file counts as a use, for the unit's own private symbols too, and that a name the
    /// form does not hold stays reported.
    /// </summary>
    [ Test ]
    procedure TestFormFileReferenceMarksTheSymbolUsed;
    /// <summary>
    /// Proves an include file's own includes are followed ( a routine used only there is not dead ), that two files
    /// including each other end, and that a missing and an unreadable file are both counted.
    /// </summary>
    [ Test ]
    procedure TestIncludeInsideAnIncludeIsScanned;
    /// <summary>
    /// Proves the parameters of a routine type declared inside a class are not reported as unused fields, and that the
    /// fields after the nested types are still collected.
    /// </summary>
    [ Test ]
    procedure TestParametersOfANestedRoutineTypeAreNotFields;
    /// <summary>
    /// Proves a method that implements an interface the project declares is not reported, though it is private or its class is
    /// in an implementation section, where no other unit can name it: other units call it through the interface, and the
    /// class does not compile without it.  A method of an ancestor may be the one that implements it.
    /// </summary>
    [ Test ]
    procedure TestMethodOfAProjectInterfaceIsUsed;
    /// <summary>
    /// Proves two units that each declare <c>TForm = class( Vcl.Forms.TForm )</c> do not multiply the walk up the
    /// ancestry: types are found by their last name part, so each is its own parent, and the walk went through both at
    /// every level ( the scan never ended ).  Such a class may stream, so its default section is not judged.
    /// </summary>
    [ Test ]
    procedure TestSameNamedInterposersEndTheAncestryWalk;
    /// <summary>
    /// Proves classes, delegates and interfaces that lead back to each other end each walk, and that the methods of the
    /// interface are still found on every class of the circle.
    /// </summary>
    [ Test ]
    procedure TestTypesThatNameEachOtherEndTheWalk;
    /// <summary>
    /// Proves each name is walked once per question: with every class and interface of a 40-level ancestry declared in
    /// two units there are 2^40 paths, which every walk that only counts levels would follow.
    /// </summary>
    [ Test ]
    procedure TestManySameNamedAncestorsAreWalkedOnce;
    /// <summary>
    /// Proves the methods an interface declares are never reported, called or not, while a dead routine beside them is.
    /// An imported COM interface has no class here that implements it; deleting a method nobody calls compiles, and
    /// every later call then goes to the wrong slot of its method table.
    /// </summary>
    [ Test ]
    procedure TestMethodsOfAnInterfaceNobodyImplementsAreNotReported;
    /// <summary>
    /// Proves two unused symbols of one name are both reported: each declaration counted as a use of the other.  A use of
    /// the name anywhere still keeps both, and so does the name of a variable.
    /// </summary>
    [ Test ]
    procedure TestUnusedSymbolsOfOneNameAreBothReported;
    /// <summary>
    /// Proves an include file no unit can read is named once, however often it is included, and that a readable one is read
    /// once for all units and counts for each of them.
    /// </summary>
    [ Test ]
    procedure TestSharedIncludeIsReadAndNamedOnce;
    /// <summary>Proves the summary names the first unread files, and how many more there are.</summary>
    [ Test ]
    procedure TestUnreadFilesAreNamed;
    /// <summary>
    /// Proves a routine of a unit that links an object file ( <c>{$L}</c>, <c>{$LINK}</c>, also in an include file ) is not
    /// reported: the object may call it, and then the unit no longer links without it.  Its private methods and fields
    /// still are, and so are the routines of a unit with only the <c>{$L+}</c> switch.
    /// </summary>
    [ Test ]
    procedure TestRoutinesALinkedObjectMayCallAreNotReported;
    /// <summary>
    /// Proves the <c>Register</c> procedure of a design-time unit is not reported: the IDE calls it when it loads the package,
    /// and no source names it.  A method, a routine with parameters and an implementation routine of that name are not
    /// what the IDE calls, so they are still reported.
    /// </summary>
    [ Test ]
    procedure TestRegisterOfADesignTimeUnitIsNotReported;
    /// <summary>
    /// Proves the public methods of a class in a unit that switches <c>{$METHODINFO ON}</c>, and of a class descending
    /// from one, are not reported: a remote caller finds them through RTTI.  Its private methods still are, and so are
    /// the public methods of a unit without the switch.
    /// </summary>
    [ Test ]
    procedure TestMethodInfoMakesPublicMethodsUsed;
    /// <summary>
    /// Proves the public methods of a remote data module are not reported, though the class that switches method information on
    /// is the RTL's and not among the scanned units; its private ones are, and so are those of an ordinary data module.
    /// </summary>
    [ Test ]
    procedure TestRemoteDataModuleHasMethodInfo;
    /// <summary>
    /// Proves an ignore pattern may hold a <c>*</c> anywhere and more than once ( <c>*Item*</c>, <c>On*Click</c> ), whatever its
    /// case, and that a pattern without one is the whole name.  Only one at the very start or end used to work.
    /// </summary>
    [ Test ]
    procedure TestIgnorePatternTakesAStarAnywhere;
    /// <summary>
    /// Proves a member whose name is also a directive word counts as used after <c>inherited</c>, <c>of</c>,
    /// <c>initialization</c>, <c>finalization</c> and <c>exports</c>, and as either end of a range.
    /// </summary>
    [ Test ]
    procedure TestDirectiveNamedRoutineAfterEveryKeywordIsUsed;
    /// <summary>
    /// Proves nothing is reported for a unit whose own text is incomplete: a private routine may be used in the include file
    /// that exists but could not be read, or in the form that could not be.  A unit read in full is still judged.
    /// </summary>
    [ Test ]
    procedure TestUnitWithUnreadTextOfItsOwnIsNotJudged;
    /// <summary>
    /// Proves the units found only on the search path that can see the project are named: one that uses a project unit by its
    /// full or its scope-less name, and one that reaches it through another such unit, a circle of them included.  A library
    /// unit that sees no project unit is left out, and one that cannot be read is named as unread.
    /// </summary>
    [ Test ]
    procedure TestSearchPathUnitsThatSeeTheProjectAreFound;
    /// <summary>Proves the search stops when it is asked to.</summary>
    [ Test ]
    procedure TestSearchPathWalkCanBeStopped;
    /// <summary>
    /// Proves the units outside the project that it names itself are found, each once: by name, through a unit scope name,
    /// in either branch of a conditional and from the main source, the first folder first.  And that a project unit, a
    /// unit only a library uses, one nobody uses and one with no source are not.
    /// </summary>
    [ Test ]
    procedure TestUsedSearchPathUnitsAreFound;
    /// <summary>
    /// Proves a unit outside the project marks what it uses, and nothing else: its own symbols are never reported, and the
    /// names it declares itself are not taken for uses.
    /// </summary>
    [ Test ]
    procedure TestUnitOutsideTheProjectOnlyMarksUses;
    /// <summary>
    /// Proves the classes of a unit outside the project count for the interfaces they implement: a public method their project
    /// ancestor declares may be the one an interface needs, whether that interface is known or not, and also when the class has
    /// its ancestor's name.  A method no known interface asks for is still reported.
    /// </summary>
    [ Test ]
    procedure TestDescendantOutsideTheProjectImplementsWithInheritedMethods;
    /// <summary>
    /// Proves a type of a unit outside the project does not stand in for another of its name: an interface or ancestor the
    /// project takes from a library that is not scanned stays unknown, so nothing that may depend on it is reported.  The same
    /// for an outside class whose interface only another outside unit declares.
    /// </summary>
    [ Test ]
    procedure TestTypeOutsideTheProjectDoesNotStandInForAnUnknownOne;
    /// <summary>
    /// Proves an interface with an include directive in its body is not taken for known: the methods in that file are not seen,
    /// so a method of a class that implements it is not reported.
    /// </summary>
    [ Test ]
    procedure TestInterfaceWithAnIncludeInItsBodyIsNotKnown;
    /// <summary>
    /// Proves an unused field with a used one after it in its class says so in its reason: it may be there only to keep the
    /// layout of another class, and deleting it moves the used one.  A public field counts as used.  An unused field after
    /// the last used one, and one whose neighbour in another class is used, keep the plain reason.
    /// </summary>
    [ Test ]
    procedure TestUnusedFieldBeforeAUsedOneNamesTheLayout;
    /// <summary>
    /// Proves a typed constant of a class is no field, as an untyped one never was: an unused one is not listed as such, and
    /// a public one is no later field that the layout could hang on.  The fields after the constants are judged as before.
    /// </summary>
    [ Test ]
    procedure TestTypedConstantOfAClassIsNoField;
    /// <summary>Proves a field and a routine named <c>Operator</c> are judged like any other: the word is reserved only
    /// after <c>class</c>.</summary>
    [ Test ]
    procedure TestOperatorIsAnOrdinaryName;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.IOUtils, DeadCodeCore, ResultRows;

/// <summary>Runs both passes over the given units and returns the reported element names, comma-separated.</summary>
/// <param name="AUnits">File name and source pairs: name0, source0, name1, source1, ...</param>
/// <param name="ACheckProcedures">Whether procedures are checked.</param>
/// <param name="AItems">Receives the reported items.</param>
/// <returns>The reported element names in report order, joined with ", ".</returns>
function RunAnalysis( const AUnits: array of string; ACheckProcedures: Boolean; out AItems: TArray<TDeadCodeItem> ): string;
begin
  var oAnalyzer     := TDeadCodeAnalyzer.Create;
  try
    oAnalyzer.CheckProcedures := ACheckProcedures;

    var i           := 0;
    while i < High( AUnits ) do
    begin
      oAnalyzer.CollectSymbols( AUnits[ i ], UTF8String( AUnits[ i + 1 ] ) );
      Inc( i, 2 );
    end;

    i               := 0;
    while i < High( AUnits ) do
    begin
      oAnalyzer.ScanForReferences( AUnits[ i ], UTF8String( AUnits[ i + 1 ] ) );
      Inc( i, 2 );
    end;

    AItems          := oAnalyzer.GetDeadCode;
  finally
    oAnalyzer.Free;
  end;

  Result            := '';
  for var rItem in AItems do
  begin
    if Result <> '' then
      Result        := Result + ', ';
    Result          := Result + rItem.ElementName;
  end;
end;

/// <summary>Shorthand for <see cref="RunAnalysis"/> with procedures checked, returning only the names.</summary>
/// <param name="AUnits">File name and source pairs.</param>
/// <returns>The reported element names, comma-separated.</returns>
function DeadNames( const AUnits: array of string ): string;
begin
  var aItems: TArray<TDeadCodeItem>;
  Result            := RunAnalysis( AUnits, True, aItems );
end;

const
  CRLF              = #13#10;

  { TTestDeadCodeCore }

procedure TTestDeadCodeCore.TestInterfaceRoutineUsedFromOtherUnitIsNotReported;
begin
  var sUnitA        :=
    'unit UnitA;' + CRLF +
    'interface' + CRLF +
    'procedure SharedHelper;' + CRLF +
    'const' + CRLF +
    '  Limit = 10;' + CRLF +
    'implementation' + CRLF +
    'procedure SharedHelper;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  var sUnitB        :=
    'unit UnitB;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'uses UnitA;' + CRLF +
    'procedure Caller;' + CRLF +
    'begin' + CRLF +
    '  SharedHelper;' + CRLF +
    'end;' + CRLF +
    'initialization' + CRLF +
    '  Caller;' + CRLF +
    'end.';

  Assert.AreEqual( '', DeadNames( [ 'C:\p\UnitA.pas', sUnitA, 'C:\p\UnitB.pas', sUnitB ] ),
    'SharedHelper is called from UnitB, so nothing is dead' );
end;

procedure TTestDeadCodeCore.TestProtectedMemberUsedByDescendantInOtherUnitIsNotReported;
begin
  var sBase         :=
    'unit BaseUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TBase = class' + CRLF +
    '  protected' + CRLF +
    '    FWorkCount: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.';
  var sChild        :=
    'unit ChildUnit;' + CRLF +
    'interface' + CRLF +
    'uses BaseUnit;' + CRLF +
    'type' + CRLF +
    '  TChild = class( TBase )' + CRLF +
    '  public' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TChild.Run;' + CRLF +
    'begin' + CRLF +
    '  Inc( FWorkCount );' + CRLF +
    'end;' + CRLF +
    'end.';

  var sDead         := DeadNames( [ 'C:\p\BaseUnit.pas', sBase, 'C:\p\ChildUnit.pas', sChild ] );
  Assert.IsFalse( sDead.Contains( 'FWorkCount' ), 'protected FWorkCount is used by TChild in another unit; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestFieldUsedOnlyByInterfacePropertyIsNotReported;
begin
  var sUnit         :=
    'unit PropUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    FCaption: string;' + CRLF +
    '  public' + CRLF +
    '    property Caption: string read FCaption write FCaption;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.';

  var sDead         := DeadNames( [ 'C:\p\PropUnit.pas', sUnit ] );
  Assert.IsFalse( sDead.Contains( 'FCaption' ), 'FCaption is read and written by the Caption property; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestUnusedImplementationRoutineIsReportedOnOneBasedLine;
begin
  var sUnit         :=
    'unit DeadUnit;' + CRLF + // line 1
    'interface' + CRLF + // line 2
    'implementation' + CRLF + // line 3
    'procedure NobodyCallsMe;' + CRLF + // line 4
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';

  var aItems: TArray<TDeadCodeItem>;
  Assert.AreEqual( 'NobodyCallsMe', RunAnalysis( [ 'C:\p\DeadUnit.pas', sUnit ], True, aItems ),
    'an implementation-only routine nobody calls is dead' );
  Assert.AreEqual<Integer>( 4, aItems[ 0 ].Line, 'the declaration is reported on its 1-based line' );
end;

procedure TTestDeadCodeCore.TestParametersAndPropertiesAreNotFields;
begin
  var sUnit         :=
    'unit FieldUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    FValue: Integer;' + CRLF +
    '    procedure SetValue( AValue: Integer );' + CRLF +
    '    property Value: Integer read FValue write SetValue;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.';

  var aItems: TArray<TDeadCodeItem>;
  var sDead         := RunAnalysis( [ 'C:\p\FieldUnit.pas', sUnit ], False, aItems );
  Assert.IsFalse( sDead.Contains( 'AValue' ), 'a method parameter is not a field; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'TThing.Value' ), 'a property is not a field; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestUnusedPrivateMethodIsReported;
begin
  var sUnit         :=
    'unit MethodUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    procedure Used;' + CRLF +
    '    procedure Unused;' + CRLF +
    '  public' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TThing.Used;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure TThing.Unused;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure TThing.Run;' + CRLF +
    'begin' + CRLF +
    '  Used;' + CRLF +
    'end;' + CRLF +
    'initialization' + CRLF +
    '  TThing.Create.Run;' + CRLF +
    'end.';

  var sDead         := DeadNames( [ 'C:\p\MethodUnit.pas', sUnit ] );
  Assert.IsTrue( sDead.Contains( 'TThing.Unused' ), 'Unused is never called; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'TThing.Used' ), 'Used is called by Run; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'TThing.Run' ), 'Run is called at start-up; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestMessageHandlerIsNotReported;
begin
  var sUnit         :=
    'unit MsgUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TPanelEx = class( TPanel )' + CRLF +
    '  private' + CRLF +
    '    procedure WMSize( var Msg: TWMSize ); message WM_SIZE;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TPanelEx.WMSize( var Msg: TWMSize );' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';

  var sDead         := DeadNames( [ 'C:\p\MsgUnit.pas', sUnit ] );
  Assert.IsFalse( sDead.Contains( 'WMSize' ), 'a message handler is called by message number; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestAttributedFieldIsNotReported;
begin
  var sUnit         :=
    'unit AttrUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    [Weak] FOwner: TObject;' + CRLF +
    '    [JSONName( ''id'' )]' + CRLF +
    '    FId: Integer;' + CRLF +
    '    FPlain: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.';

  var sDead         := DeadNames( [ 'C:\p\AttrUnit.pas', sUnit ] );
  Assert.IsFalse( sDead.Contains( 'FOwner' ), 'an attributed field is used through RTTI; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'FId' ), 'an attribute on the line before counts too; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'FPlain' ), 'a plain unused field is still reported; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestReferenceInIncludeFileCounts;
begin
  var sUnit         :=
    'unit IncUnit;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'procedure CalledFromInclude;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    '{$I IncUnit.inc}' + CRLF +
    'end.';
  var sInclude      := 'initialization' + CRLF + '  CalledFromInclude;' + CRLF;

  Assert.AreEqual( 'IncUnit.inc', string.Join( ',', ExtractIncludeFileNames( UTF8String( sUnit ) ) ),
    'the include file name is found' );

  var oAnalyzer     := TDeadCodeAnalyzer.Create;
  try
    oAnalyzer.CollectSymbols( 'C:\p\IncUnit.pas', UTF8String( sUnit ) );
    oAnalyzer.ScanForReferences( 'C:\p\IncUnit.pas', UTF8String( sUnit ) );
    oAnalyzer.ScanForReferences( 'C:\p\IncUnit.inc', UTF8String( sInclude ), 'C:\p\IncUnit.pas' );
    Assert.AreEqual<Integer>( 0, Length( oAnalyzer.GetDeadCode ), 'the include calls the unit-local routine' );
  finally
    oAnalyzer.Free;
  end;
end;

procedure TTestDeadCodeCore.TestIncludeFileResolvedThroughSearchDirs;
begin
  var sRoot         := TPath.Combine( TPath.GetTempPath, 'DDevExtIncTest' + TGUID.NewGuid.ToString );
  var sUnitDir      := TPath.Combine( sRoot, 'src' );
  var sIncDir       := TPath.Combine( sRoot, 'inc' );
  try
    TDirectory.CreateDirectory( sUnitDir );
    TDirectory.CreateDirectory( sIncDir );
    TFile.WriteAllText( TPath.Combine( sIncDir, 'jedi.inc' ), '{$DEFINE X}' );
    TFile.WriteAllText( TPath.Combine( sIncDir, 'both.inc' ), '{$DEFINE Y}' );
    TFile.WriteAllText( TPath.Combine( sUnitDir, 'both.inc' ), '{$DEFINE Z}' );
    var sUnit       := TPath.Combine( sUnitDir, 'U.pas' );

    Assert.AreEqual( TPath.Combine( sIncDir, 'jedi.inc' ), ResolveIncludeFile( 'jedi.inc', sUnit, [ sUnitDir, sIncDir ] ),
      'found on the search path' );
    Assert.AreEqual( TPath.Combine( sUnitDir, 'both.inc' ), ResolveIncludeFile( 'both.inc', sUnit, [ sIncDir ] ),
      'the copy beside the unit wins' );
    Assert.AreEqual( '', ResolveIncludeFile( 'jedi.inc', sUnit, [] ), 'not beside the unit and no search path' );
    Assert.AreEqual( '', ResolveIncludeFile( 'missing.inc', sUnit, [ sIncDir ] ), 'found nowhere' );

    // {$I *.inc} names the including unit's own .inc
    TFile.WriteAllText( TPath.Combine( sIncDir, 'U.inc' ), '{$DEFINE W}' );
    Assert.AreEqual( TPath.Combine( sIncDir, 'U.inc' ), ResolveIncludeFile( '*.inc', sUnit, [ sIncDir ] ),
      'the * is the unit''s own name' );

    // A name with no extension is a .pas file, as the compiler reads it ( F1026 'foo.pas' otherwise ).
    TFile.WriteAllText( TPath.Combine( sIncDir, 'Shared.pas' ), 'const C = 1;' );
    Assert.AreEqual( TPath.Combine( sIncDir, 'Shared.pas' ), ResolveIncludeFile( 'Shared', sUnit, [ sIncDir ] ),
      'no extension means .pas' );
    TFile.WriteAllText( TPath.Combine( sIncDir, 'U.pas' ), 'const D = 1;' );
    Assert.AreEqual( TPath.Combine( sIncDir, 'U.pas' ), ResolveIncludeFile( '*', TPath.Combine( sIncDir, 'U.inc' ), [] ),
      '{$I *} is the including file''s name with .pas' );
  finally
    TDirectory.Delete( sRoot, True );
  end;
end;

procedure TTestDeadCodeCore.TestLocalOnlyReportWhenUnitsSkipped;
begin
  var sUnit         :=
    'unit MixUnit;' + CRLF +
    'interface' + CRLF +
    'procedure PublicHelper;' + CRLF +
    'implementation' + CRLF +
    'procedure PublicHelper;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure LocalHelper;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';

  var oAnalyzer     := TDeadCodeAnalyzer.Create;
  try
    oAnalyzer.CollectSymbols( 'C:\p\MixUnit.pas', UTF8String( sUnit ) );
    oAnalyzer.ScanForReferences( 'C:\p\MixUnit.pas', UTF8String( sUnit ) );

    var sAll        := '';
    for var rItem in oAnalyzer.GetDeadCode( False ) do
      sAll          := sAll + rItem.ElementName + ' ';
    Assert.AreEqual( 'PublicHelper LocalHelper', Trim( sAll ), 'with every unit read both are reported' );

    var sLocal      := '';
    for var rItem in oAnalyzer.GetDeadCode( True ) do
      sLocal        := sLocal + rItem.ElementName + ' ';
    Assert.AreEqual( 'LocalHelper', Trim( sLocal ), 'an unread unit might call PublicHelper, so only LocalHelper' );
  finally
    oAnalyzer.Free;
  end;
end;

procedure TTestDeadCodeCore.TestEscapedNameMatchesPlainCall;
begin
  var sUnit         :=
    'unit EscUnit;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'procedure &Sample;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure Other;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'initialization' + CRLF +
    '  Sample;' + CRLF +
    '  &Other;' + CRLF +
    'end.';
  Assert.AreEqual( '', DeadNames( [ 'C:\p\EscUnit.pas', sUnit ] ), '&Sample is called as Sample, Other as &Other' );
end;

procedure TTestDeadCodeCore.TestDefaultSectionMethodUsedFromOtherUnitIsNotReported;
begin
  var sUnitA        :=
    'unit UnitA;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TFoo = class' + CRLF +
    '    procedure Bar;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TFoo.Bar;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  var sUnitB        :=
    'unit UnitB;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'uses UnitA;' + CRLF +
    'initialization' + CRLF +
    '  TFoo.Create.Bar;' + CRLF +
    'end.';

  Assert.AreEqual( '', DeadNames( [ 'C:\p\UnitA.pas', sUnitA, 'C:\p\UnitB.pas', sUnitB ] ),
    'TFoo.Bar is public by default and called from UnitB, so nothing is dead' );
end;

procedure TTestDeadCodeCore.TestMembersAfterBodylessClassKeepTheirClassName;
begin
  for var sBodyless in [ '  EFoo = class( Exception );', '  TFwd = class;', '  TFwdClass = class of TObject;' ] do
  begin
    var sUnit       :=
      'unit BodyUnit;' + CRLF +
      'interface' + CRLF +
      'uses System.SysUtils;' + CRLF +
      'type' + CRLF +
      sBodyless + CRLF +
      '  TThing = class' + CRLF +
      '  private' + CRLF +
      '    procedure Unused;' + CRLF +
      '  public' + CRLF +
      '    procedure Run;' + CRLF +
      '  end;' + CRLF +
      'implementation' + CRLF +
      'procedure TThing.Unused;' + CRLF +
      'begin' + CRLF +
      'end;' + CRLF +
      'procedure TThing.Run;' + CRLF +
      'begin' + CRLF +
      'end;' + CRLF +
      'initialization' + CRLF +
      '  TThing.Create.Run;' + CRLF +
      'end.';

    Assert.AreEqual( 'TThing.Unused', DeadNames( [ 'C:\p\BodyUnit.pas', sUnit ] ), False,
      'only TThing.Unused is dead, reported under its own class, after: ' + Trim( sBodyless ) );
  end;
end;

procedure TTestDeadCodeCore.TestForwardMethodPointerAndFieldListShapes;
begin
  var sUnit         :=
    'unit ShapeUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    FA, FB: Integer;' + CRLF +
    '    FOnX: procedure( Sender: TObject ) of object;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure LocalWork; forward;' + CRLF +
    'procedure LocalWork;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';

  var aItems: TArray<TDeadCodeItem>;
  var sDead         := RunAnalysis( [ 'C:\p\ShapeUnit.pas', sUnit ], True, aItems );
  var iLocalWork       := 0;
  for var rItem in aItems do
    if rItem.ElementName.EndsWith( 'LocalWork' ) then
      Inc( iLocalWork );
  Assert.AreEqual( 1, iLocalWork, 'a forward routine is one symbol; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.FA' ), 'the first field of a list; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.FB' ), 'the last field of a list; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.FOnX' ), 'the method-pointer field; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'Sender' ), 'a method-pointer parameter is not a field; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestDirectiveWordNamesAreCollected;
begin
  var sUnit         :=
    'unit WordUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    Index: Integer;' + CRLF +
    '    procedure Add;' + CRLF +
    '    procedure Remove;' + CRLF +
    '  public' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TThing.Add;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure TThing.Remove;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure TThing.Run;' + CRLF +
    'begin' + CRLF +
    '  Remove;' + CRLF +
    'end;' + CRLF +
    'end.';

  var aItems: TArray<TDeadCodeItem>;
  var sDead         := RunAnalysis( [ 'C:\p\WordUnit.pas', sUnit ], True, aItems );
  Assert.IsTrue( sDead.Contains( 'TThing.Add' ), 'an unused Add; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.Index' ), 'an unused Index field; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'TThing.Remove' ), 'a used Remove; reported: ' + sDead );
end;

procedure TTestDeadCodeCore.TestInlineRecordForwardOverloadAndDirectiveContext;
begin
  var sUnit         :=
    'unit CtxUnit;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    FR: record Inner: Integer; end;' + CRLF +
    '    FAfter: Integer;' + CRLF +
    '    FInc: Integer {$I Nothing.inc};' + CRLF +
    '    FNext: Integer;' + CRLF +
    '    FX: Integer;' + CRLF +
    '    procedure Read;' + CRLF +
    '    procedure Default;' + CRLF +
    '    procedure Write;' + CRLF +
    '    procedure WMX( var M: TMessage ); message 1024;' + CRLF +
    '    property X: Integer read FX write FX; default;' + CRLF +
    '  public' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure P( I: Integer ); overload; forward;' + CRLF + // line 20
    'procedure P( const S: string ); overload;' + CRLF + // line 21
    'begin' + CRLF + 'end;' + CRLF +
    'procedure P( I: Integer );' + CRLF +
    'begin' + CRLF + 'end;' + CRLF +
    'procedure TThing.Read; begin end;' + CRLF +
    'procedure TThing.Default; begin end;' + CRLF +
    'procedure TThing.Write; begin end;' + CRLF +
    'procedure TThing.WMX( var M: TMessage ); begin end;' + CRLF +
    'procedure TThing.Run;' + CRLF +
    'begin' + CRLF +
    '  Run; Write;' + CRLF +
    'end;' + CRLF +
    'end.';

  var aItems: TArray<TDeadCodeItem>;
  var sDead         := RunAnalysis( [ 'C:\p\CtxUnit.pas', sUnit ], True, aItems );
  Assert.IsTrue( sDead.Contains( 'TThing.FAfter' ), 'a field after an inline record; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'Inner' ), 'the inline record''s own field; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.FNext' ), 'a field after an include in a field type; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.Read' ), 'an unused Read beside a property''s read; reported: ' + sDead );
  Assert.IsTrue( sDead.Contains( 'TThing.Default' ), 'an unused Default beside a default directive; reported: ' + sDead );
  Assert.IsFalse( sDead.Contains( 'TThing.Write' ), 'Write called as a statement after ";"; reported: ' + sDead );
  var sLines        := '';
  for var rItem in aItems do
    if rItem.ElementName = 'P' then
      sLines        := sLines + IntToStr( rItem.Line ) + ';';
  Assert.AreEqual( '20;21;', sLines, 'the forward P and the other overload, each once' );
end;

procedure TTestDeadCodeCore.TestDefaultSectionOfAStreamedClassIsNotReported;
begin
  Assert.AreEqual( 'TForm1.Dead', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TForm1 = class( TForm )' + CRLF +
    '    procedure QryBeforeInsert( DataSet: TDataSet );' + CRLF +
    '  public' + CRLF +
    '    procedure Dead;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'the default section of a form is published; its public section is not' );
  Assert.AreEqual( 'TB.Dead', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TA = class( TObject )' + CRLF +
    '  end;' + CRLF +
    '  TB = class( TA )' + CRLF +
    '    procedure Dead;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'a chain that ends at TObject inside the project streams nothing' );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    '{$M+}' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TA = class' + CRLF +
    '    procedure Wired;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'the $M+ switch publishes the default section of a plain class' );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TForm1 = class( TForm )' + CRLF +
    '  type' + CRLF +
    '    TInner = class' + CRLF +
    '    end;' + CRLF +
    '    TRec = packed record' + CRLF +
    '      X: Integer;' + CRLF +
    '    end;' + CRLF +
    '  published' + CRLF +
    '    procedure Wired;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'a nested class does not end the default section of the form around it' );
end;

procedure TTestDeadCodeCore.TestInterfaceFromOutsideTheProjectIsNotJudged;
begin
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TMyNotifier = class( TNotifierObject, IOTAIDENotifier )' + CRLF +
    '  private' + CRLF +
    '    procedure Modified;' + CRLF +
    '  public' + CRLF +
    '    procedure AfterSave;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'AfterSave may implement IOTANotifier' );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TBase = class' + CRLF +
    '  public' + CRLF +
    '    procedure AfterSave;' + CRLF +
    '  end;' + CRLF +
    '  TMine = class( TBase, IOTANotifier<TFoo, TBar> )' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'the inherited method may implement it' );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IMine = interface( IOTANotifier )' + CRLF +
    '  end;' + CRLF +
    '  TMine = class( TInterfacedObject, IMine )' + CRLF +
    '  public' + CRLF +
    '    procedure AfterSave;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'the project interface descends from an unknown one' );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TImpl = class' + CRLF +
    '  public' + CRLF +
    '    procedure AfterSave;' + CRLF +
    '  end;' + CRLF +
    '  TMine = class( TObject, IOTANotifier )' + CRLF +
    '  public' + CRLF +
    '    property Impl: TImpl read GetImpl implements IOTANotifier;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'the delegate implements the interface for the class that names it' );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TMine = class( TObject, IOTANotifier )' + CRLF +
    '  private type' + CRLF +
    '    TInner = record' + CRLF +
    '      X: Integer;' + CRLF +
    '    end;' + CRLF +
    '  public' + CRLF +
    '    procedure AfterSave;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'a method after a nested type still belongs to its class' );
  Assert.AreEqual( 'TMine.Dead', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IMine = interface' + CRLF +
    '    procedure Used;' + CRLF +
    '  end;' + CRLF +
    '  TMine = class( TInterfacedObject, IMine )' + CRLF +
    '  public' + CRLF +
    '    procedure Used;' + CRLF +
    '    procedure Dead;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'every method of an interface the project declares is known, so Dead is dead' );
end;

procedure TTestDeadCodeCore.TestMethodsTheCompilerCallsAreNotReported;
begin
  Assert.AreEqual( 'TList1.Dead', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TList1 = class' + CRLF +
    '  public' + CRLF +
    '    function GetEnumerator: TEnum;' + CRLF +
    '    function MoveNext: Boolean;' + CRLF +
    '    function _AddRef: Integer; stdcall;' + CRLF +
    '    function _Release: Integer; stdcall;' + CRLF +
    '    function QueryInterface( const IID: TGUID; out Obj ): HResult; stdcall;' + CRLF +
    '    procedure Dead;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), False, 'only Dead is dead' );
end;

procedure TTestDeadCodeCore.TestDirectiveNamedRoutineCalledAsAStatementIsUsed;
begin
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    procedure Export;' + CRLF +
    '    procedure Message;' + CRLF +
    '  public' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TThing.Run;' + CRLF +
    'begin' + CRLF +
    '  Run; Export;' + CRLF +
    '  case X of' + CRLF +
    '    1: Message;' + CRLF +
    '  end;' + CRLF +
    'end;' + CRLF +
    'end.' ] ), False, 'Export; and 1: Message; are calls' );
  Assert.AreEqual( 'TThing.Export', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TThing = class' + CRLF +
    '  private' + CRLF +
    '    procedure Export;' + CRLF +
    '  end;' + CRLF +
    'procedure Work; export;' + CRLF +
    'implementation' + CRLF +
    'initialization' + CRLF +
    '  Work;' + CRLF +
    'end.' ] ), False, 'the export directive after a header names nothing' );
end;

procedure TTestDeadCodeCore.TestFormFileReferenceMarksTheSymbolUsed;
const
  SRC               = 'unit U1;'#13#10'interface'#13#10'type'#13#10'  TThing = class( TObject )'#13#10 +
    '  private'#13#10'    procedure Wired;'#13#10'    procedure Dead;'#13#10'  end;'#13#10'implementation'#13#10'end.';
begin
  var oAnalyzer     := TDeadCodeAnalyzer.Create;
  try
    oAnalyzer.CollectSymbols( 'C:\p\U1.pas', SRC );
    oAnalyzer.ScanForReferences( 'C:\p\U1.pas', SRC );
    oAnalyzer.ScanFormText( 'C:\p\U1.pas', 'object F: TF'#13#10'  OnClick = Wired'#13#10'end' );
    var aItems      := oAnalyzer.GetDeadCode( False );
    Assert.AreEqual<Integer>( 1, Length( aItems ) );
    Assert.AreEqual( 'TThing.Dead', aItems[ 0 ].ElementName );
  finally
    oAnalyzer.Free;
  end;
end;

procedure TTestDeadCodeCore.TestIncludeInsideAnIncludeIsScanned;
const
  SRC               = 'unit U1;'#13#10'interface'#13#10'implementation'#13#10'procedure Used;'#13#10'begin'#13#10'end;'#13#10 +
    '{$I a.inc}'#13#10'{$I missing.inc}'#13#10'{$I locked.inc}'#13#10'end.';
begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sDir );
  try
    TFile.WriteAllText( TPath.Combine( sDir, 'a.inc' ), '{$I b.inc}' );
    TFile.WriteAllText( TPath.Combine( sDir, 'b.inc' ), '{$I a.inc}'#13#10'initialization Used;' );
    TFile.WriteAllText( TPath.Combine( sDir, 'locked.inc' ), '' );
    var sUnit       := TPath.Combine( sDir, 'U1.pas' );
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    try
      oAnalyzer.CollectSymbols( sUnit, SRC );
      oAnalyzer.ScanForReferences( sUnit, SRC );
      Assert.AreEqual<Integer>( 1, Length( oAnalyzer.GetDeadCode( False ) ), 'control: not used in the unit itself' );
      var aUnread   := oAnalyzer.ScanIncludes( sUnit, SRC, [ ],
        function( const FileName: string; out Source: UTF8String ): Boolean
        begin
          Source    := '';
          Result    := not FileName.EndsWith( 'locked.inc' );
          if Result then
            Source  := UTF8Encode( TFile.ReadAllText( FileName ) );
        end );
      Assert.AreEqual( 'missing.inc|' + TPath.Combine( sDir, 'locked.inc' ), string.Join( '|', aUnread ) );
      Assert.AreEqual<Integer>( 0, Length( oAnalyzer.GetDeadCode( False ) ), 'used in b.inc' );
    finally
      oAnalyzer.Free;
    end;
  finally
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDeadCodeCore.TestRecordMethodsBelongToTheirType;
const
  SOURCE            = 'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TRec = %s' + CRLF +
    '    procedure Open;' + CRLF +
    '  private' + CRLF +
    '    FValue: Integer;' + CRLF +
    '    procedure Dead;' + CRLF +
    '  end;' + CRLF +
    'procedure Lonely;' + CRLF +
    'implementation' + CRLF +
    'procedure TRec.Open; begin end;' + CRLF +
    'procedure TRec.Dead; begin end;' + CRLF +
    'procedure Lonely; begin end;' + CRLF +
    'procedure Dead( A: Integer ); begin end;' + CRLF +
    'end.';
begin
  for var sKind in [ 'record', 'packed record', 'object' ] do
  begin
    var aItems: TArray<TDeadCodeItem>;
    RunAnalysis( [ 'C:\p\U1.pas', Format( SOURCE, [ sKind ] ) ], True, aItems );
    var sFound      := '';
    for var rItem in aItems do
      sFound        := sFound + Format( '%s(%s) ', [ rItem.ElementName, rItem.Scope ] );
    Assert.AreEqual( 'TRec.Open(public) TRec.Dead(private) Lonely(interface) Dead(unit) ', sFound, sKind );
  end;
end;

procedure TTestDeadCodeCore.TestParametersOfANestedRoutineTypeAreNotFields;
begin
  Assert.AreEqual( 'TLib.FDead', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TLib = class( TObject )' + CRLF +
    '  private type' + CRLF +
    '    TResize = function( wand: Pointer; const columns, rows: Integer ): Integer; cdecl;' + CRLF +
    '    TRec = record' + CRLF +
    '      Call: procedure( blur: Integer ) of object' + CRLF +
    '    end;' + CRLF +
    '  private' + CRLF +
    '    FDead: Integer;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ) );
end;

procedure TTestDeadCodeCore.TestMethodOfAProjectInterfaceIsUsed;
begin
  Assert.AreEqual( 'Dead', DeadNames( [ 'C:\p\U1.pas',
    'unit U1;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IBase = interface' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    '  IJob = interface( IBase )' + CRLF +
    '    procedure Stop;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.',
    'C:\p\U2.pas',
    'unit U2;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'uses U1;' + CRLF +
    'type' + CRLF +
    '  TBase = class( TObject )' + CRLF +
    '  public' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    '  TJob = class( TBase, IJob )' + CRLF +
    '  private' + CRLF +
    '    procedure Stop;' + CRLF +
    '    procedure Dead;' + CRLF +
    '  end;' + CRLF +
    'end.',
    'C:\p\U3.pas',
    'unit U3;' + CRLF +
    'implementation' + CRLF +
    'uses U1;' + CRLF +
    'procedure TUser.UseClick( Sender: TObject );' + CRLF +
    'begin' + CRLF +
    '  Job.Run; Job.Stop;' + CRLF +
    'end;' + CRLF +
    'end.' ] ) );
end;

procedure TTestDeadCodeCore.TestSameNamedInterposersEndTheAncestryWalk;
const
  INTERPOSER        = 'unit %0:s; interface type TForm = class( Vcl.Forms.TForm ) private procedure Dead%0:s; end; implementation end.';
begin
  Assert.AreEqual( 'TForm.DeadA, TForm.DeadB, TMainForm.DeadMain', DeadNames( [
    'C:\p\A.pas', Format( INTERPOSER, [ 'A' ] ),
    'C:\p\B.pas', Format( INTERPOSER, [ 'B' ] ),
    'C:\p\Main.pas',
    'unit Main;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IMyThing = interface' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    '  TMainForm = class( TForm, IMyThing )' + CRLF +
    '    procedure Streamed;' + CRLF +
    '  private' + CRLF +
    '    procedure Run;' + CRLF +
    '    procedure DeadMain;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TOther.Go;' + CRLF +
    'begin' + CRLF +
    '  Thing.Run;' + CRLF +
    'end;' + CRLF +
    'end.' ] ) );
end;

procedure TTestDeadCodeCore.TestTypesThatNameEachOtherEndTheWalk;
begin
  Assert.AreEqual( 'TA.Dead', DeadNames( [ 'C:\p\A.pas',
    'unit A;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IRun = interface' + CRLF +
    '    procedure Run;' + CRLF +
    '  end;' + CRLF +
    '  TA = class( TB, IRun )' + CRLF +
    '  private' + CRLF +
    '    FB: TB;' + CRLF +
    '    procedure Dead;' + CRLF +
    '  public' + CRLF +
    '    property Runner: TB read FB implements IRun;' + CRLF +
    '  end;' + CRLF +
    '  TB = class( TA )' + CRLF +
    '  private' + CRLF +
    '    FA: TA;' + CRLF +
    '    procedure Run;' + CRLF +
    '  public' + CRLF +
    '    property Runner: TA read FA implements IRun;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TOther.Go;' + CRLF +
    'begin' + CRLF +
    '  Thing.Run; FA := FB;' + CRLF +
    'end;' + CRLF +
    'end.' ] ),
    'classes' );

  // An interface that is its own ancestor is declared elsewhere too, so the class's methods are not judged.
  Assert.AreEqual( '', DeadNames( [ 'C:\p\A.pas',
    'unit A;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IOne = interface( ITwo )' + CRLF +
    '  end;' + CRLF +
    '  ITwo = interface( IOne )' + CRLF +
    '  end;' + CRLF +
    '  TJob = class( TObject, IOne )' + CRLF +
    '  private' + CRLF +
    '    procedure Unknown;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'end.' ] ), 'interfaces' );
end;

procedure TTestDeadCodeCore.TestManySameNamedAncestorsAreWalkedOnce;
const
  LEVELS            = 40;
begin
  var sTypes        := '  TL0 = class( TObject ) end;' + CRLF + '  IL0 = interface procedure Run; end;' + CRLF;
  for var i := 1 to LEVELS do
    sTypes          := sTypes + Format( '  TL%0:d = class( TL%1:d ) end;' + CRLF + '  IL%0:d = interface( IL%1:d ) end;' + CRLF, [ i, i - 1 ] );
  var sTail         := CRLF + 'implementation' + CRLF + 'end.';

  Assert.AreEqual( 'TTop.Dead', DeadNames( [ 'C:\p\A.pas', 'unit A;' + CRLF + 'interface' + CRLF + 'type' + CRLF + sTypes + sTail,
    'C:\p\B.pas', 'unit B;' + CRLF + 'interface' + CRLF + 'type' + CRLF + sTypes + sTail,
    'C:\p\C.pas', Format( 'unit C;' + CRLF + 'interface' + CRLF + 'type' + CRLF +
    '  TTop = class( TL%0:d ) procedure Dead; end;' + CRLF +
    '  TJob = class( TL%0:d, IL%0:d ) private procedure Run; end;', [ LEVELS ] ) + CRLF +
    'implementation' + CRLF + 'procedure TOther.Go;' + CRLF + 'begin' + CRLF + '  Thing.Run;' + CRLF + 'end;' + CRLF + 'end.' ] ) );
end;

procedure TTestDeadCodeCore.TestMethodsOfAnInterfaceNobodyImplementsAreNotReported;
begin
  Assert.AreEqual( 'Unused', DeadNames( [ 'C:\p\Com.pas',
    'unit Com;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  IPlayer = interface( IUnknown )' + CRLF +
    '    function Pause: HResult; stdcall;' + CRLF +
    '    procedure Rewind( ASteps: Integer ); safecall;' + CRLF +
    '    function Play: HResult; stdcall;' + CRLF +
    '  end;' + CRLF +
    '  IPlayerDisp = dispinterface' + CRLF +
    '    procedure Eject;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure Unused;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'procedure Start( const APlayer: IPlayer );' + CRLF +
    'begin' + CRLF +
    '  APlayer.Play;' + CRLF +
    'end;' + CRLF +
    'initialization' + CRLF +
    '  Start( nil );' + CRLF +
    'end.' ] ) );
end;

procedure TTestDeadCodeCore.TestUnusedSymbolsOfOneNameAreBothReported;
const
  HEAD              = 'unit U1; interface type TOne = class( TObject ) private FCount: Integer; procedure Work; end;'#13#10 +
    'TTwo = class( TObject ) private FCount: Integer; procedure Work; public procedure Load( A: Integer ); overload;'#13#10 +
    'procedure Load( A: string ); overload; end; implementation'#13#10 +
    'procedure TOne.Work; begin end; procedure TTwo.Work; begin end;'#13#10 +
    'procedure TTwo.Load( A: Integer ); begin end; procedure TTwo.Load( A: string ); begin end;'#13#10;
begin
  Assert.AreEqual( 'TOne.FCount, TOne.Work, TTwo.FCount, TTwo.Work, TTwo.Load, TTwo.Load', DeadNames( [ 'C:\p\U1.pas', HEAD + 'end.' ] ), False );
  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas', HEAD + 'initialization FCount := 1; Work; Load( 1 ); end.' ] ), False, 'used' );
  Assert.AreEqual( 'TOne.Work, TTwo.Work', DeadNames( [ 'C:\p\U1.pas', HEAD + 'var FCount: Integer; initialization Load( 1 ); end.' ] ), False,
    'another declaration of the name' );
end;

procedure TTestDeadCodeCore.TestSharedIncludeIsReadAndNamedOnce;
const
  SRC               = 'unit %s; interface implementation procedure Used; begin end; procedure Dead; begin end;'#13#10 +
    '{$I shared.inc}'#13#10'{$I fpc.inc}'#13#10'{$I FPC.inc}'#13#10'end.';
begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sDir );
  try
    TFile.WriteAllText( TPath.Combine( sDir, 'shared.inc' ), '{$I inner.inc}' );
    TFile.WriteAllText( TPath.Combine( sDir, 'inner.inc' ), 'initialization Used;' );
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    var oUnread     := TStringList.Create( dupIgnore, True, False );
    try
      var iReads    := 0;
      for var sName in [ 'A', 'B' ] do
        oAnalyzer.CollectSymbols( TPath.Combine( sDir, sName + '.pas' ), UTF8String( Format( SRC, [ sName ] ) ) );
      for var sName in [ 'A', 'B' ] do
        oUnread.AddStrings( oAnalyzer.ScanIncludes( TPath.Combine( sDir, sName + '.pas' ), UTF8String( Format( SRC, [ sName ] ) ), [ ],
          function( const FileName: string; out Source: UTF8String ): Boolean
          begin
            Inc( iReads );
            Source  := UTF8Encode( TFile.ReadAllText( FileName ) );
            Result  := True;
          end ) );
      Assert.AreEqual( 'fpc.inc', oUnread.CommaText, True );
      Assert.AreEqual( 2, iReads, 'shared.inc and inner.inc' );
      var sDead     := '';
      for var rItem in oAnalyzer.GetDeadCode( False ) do
        sDead       := sDead + rItem.UnitName + '.' + rItem.ElementName + ' ';
      Assert.AreEqual( 'A.Dead B.Dead ', sDead, False );
    finally
      oUnread.Free;
      oAnalyzer.Free;
    end;
  finally
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDeadCodeCore.TestRoutinesALinkedObjectMayCallAreNotReported;

  function Unit1( const ADirective: string ): string;
  begin
    Result          := 'unit U1; interface'#13#10'procedure Shared;'#13#10 +
      'type TFoo = class strict private FOld: Integer; procedure Hidden; end;'#13#10'implementation'#13#10 + ADirective + #13#10 +
      'function malloc( A: Integer ): Pointer; cdecl; begin end;'#13#10'procedure Shared; begin end;'#13#10 +
      'procedure TFoo.Hidden; begin end;'#13#10'end.';
  end;

const
  ALL_DEAD          = 'Shared, TFoo.FOld, TFoo.Hidden, malloc';
begin
  for var sDirective in [ '{$L zip.obj}', '{$l ''lzma\obj64\zip.obj''}', '(*$L zip.obj*)', '{$LINK zip.obj}', '{$link'#9'zip}' ] do
    Assert.AreEqual( 'TFoo.FOld, TFoo.Hidden', DeadNames( [ 'C:\p\U1.pas', Unit1( sDirective ) ] ), False, sDirective );
  for var sDirective in [ '', '{$}', '{$ }', '(*$*)', '{$L+}', '{$L-,R-}', '{$LOCALSYMBOLS ON}', '{$LIBSUFFIX ''x''}', '{$REGION ''Open, link and close''}',
    '{$MESSAGE HINT ''Old code, link to the new one''}' ] do
    Assert.AreEqual( ALL_DEAD, DeadNames( [ 'C:\p\U1.pas', Unit1( sDirective ) ] ), False, sDirective );

  // The object is named in an include file
  var sDir          := TPath.Combine( TPath.GetTempPath, 'DDevExtObj' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( sDir );
  try
    TFile.WriteAllText( TPath.Combine( sDir, 'objects.inc' ), '{$L zip.obj}' );
    var sFile       := TPath.Combine( sDir, 'U1.pas' );
    var sSource     := UTF8String( Unit1( '{$I objects.inc}' ) );
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    try
      oAnalyzer.CollectSymbols( sFile, sSource );
      oAnalyzer.ScanIncludes( sFile, sSource, [ ],
        function( const FileName: string; out Source: UTF8String ): Boolean
        begin
          Source    := UTF8Encode( TFile.ReadAllText( FileName ) );
          Result    := True;
        end );
      var sDead     := '';
      for var rItem in oAnalyzer.GetDeadCode( False ) do
        sDead       := sDead + rItem.ElementName + ' ';
      Assert.AreEqual( 'TFoo.FOld TFoo.Hidden ', sDead, False, 'an include file' );
    finally
      oAnalyzer.Free;
    end;
  finally
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDeadCodeCore.TestUnreadFilesAreNamed;
begin
  Assert.AreEqual( 'fpc.inc', UnreadFilesText( [ 'fpc.inc' ] ), False );
  Assert.AreEqual( 'a.inc, b.inc, c.inc', UnreadFilesText( [ 'C:\p\a.inc', 'b.inc', 'c.inc' ] ), False );
  Assert.AreEqual( 'a.inc, b.inc, c.inc and 2 more', UnreadFilesText( [ 'a.inc', 'b.inc', 'c.inc', 'd.inc', 'e.inc' ] ), False );
end;

procedure TTestDeadCodeCore.TestRegisterOfADesignTimeUnitIsNotReported;
begin
  Assert.AreEqual( '', DeadNames( [ 'C:\p\Reg.pas',
    'unit Reg; interface'#13#10'procedure Register;'#13#10'implementation'#13#10'procedure Register;'#13#10 +
    'begin RegisterComponents( ''A'', [ ] ); end;'#13#10'end.' ] ), False );
  for var sBrackets in [ '()', '( )', '( { none } )' ] do
    Assert.AreEqual( '', DeadNames( [ 'C:\p\Reg.pas',
      'unit Reg; interface'#13#10'procedure Register' + sBrackets + ';'#13#10'implementation'#13#10'procedure Register' + sBrackets + ';'#13#10 +
      'begin RegisterComponents( ''A'', [ ] ); end;'#13#10'end.' ] ), False, 'empty brackets ' + sBrackets );
  Assert.AreEqual( 'Register', DeadNames( [ 'C:\p\U1.pas',
    'unit U1; interface'#13#10'procedure Register( A: Integer );'#13#10'implementation'#13#10'procedure Register( A: Integer );'#13#10 +
    'begin end;'#13#10'end.' ] ), False, 'with a parameter' );
  Assert.AreEqual( 'Register', DeadNames( [ 'C:\p\U1.pas',
    'unit U1; interface implementation'#13#10'procedure Register;'#13#10'begin end;'#13#10'end.' ] ), False, 'not in the interface' );
  Assert.AreEqual( 'TA.Register', DeadNames( [ 'C:\p\U1.pas',
    'unit U1; interface'#13#10'type TA = class( TObject ) public procedure Register; end;'#13#10'implementation'#13#10 +
    'procedure TA.Register;'#13#10'begin end;'#13#10'end.' ] ), False, 'a method' );
end;

procedure TTestDeadCodeCore.TestMethodInfoMakesPublicMethodsUsed;
const
  CLASS_TEXT        = 'type TServer = class( TObject ) private procedure Hidden; public function Echo: string; end;'#13#10 +
    'implementation'#13#10'procedure TServer.Hidden; begin end;'#13#10'function TServer.Echo: string; begin end;'#13#10'end.';
begin
  Assert.AreEqual( 'TServer.Hidden, TServer.Echo', DeadNames( [ 'C:\p\U1.pas', 'unit U1; interface'#13#10 + CLASS_TEXT ] ), False, 'control' );
  Assert.AreEqual( 'TServer.Hidden', DeadNames( [ 'C:\p\U1.pas', 'unit U1; interface'#13#10'{$METHODINFO ON}'#13#10 + CLASS_TEXT ] ), False );
  Assert.AreEqual( 'TServer.Hidden', DeadNames( [ 'C:\p\U1.pas', 'unit U1; interface'#13#10'{$M+}{$MethodInfo  On}'#13#10 + CLASS_TEXT ] ), False,
    'two blanks' );
  Assert.AreEqual( 'TServer.Hidden, TServer.Echo', DeadNames( [ 'C:\p\U1.pas', 'unit U1; interface'#13#10'{$METHODINFO OFF}'#13#10 +
    CLASS_TEXT ] ), False, 'switched off' );
  Assert.AreEqual( 'TServer.Hidden', DeadNames( [ 'C:\p\Base.pas',
    'unit Base; interface'#13#10'{$METHODINFO ON}'#13#10'type TBase = class( TObject ) end; implementation end.',
    'C:\p\U1.pas', 'unit U1; interface'#13#10 + StringReplace( CLASS_TEXT, 'TObject', 'TBase', [ ] ) ] ), False, 'a descendant' );
end;

procedure TTestDeadCodeCore.TestRemoteDataModuleHasMethodInfo;

  function DeadOf( const AAncestor: string ): string;
  begin
    Result          := DeadNames( [ 'C:\p\U1.pas', 'unit U1; interface'#13#10'type TServer = class( ' + AAncestor + ' ) ' +
      'private procedure Hidden; public function Echo: string; end;'#13#10'implementation'#13#10 +
      'procedure TServer.Hidden; begin end;'#13#10'function TServer.Echo: string; begin end;'#13#10'end.' ] );
  end;

begin
  Assert.AreEqual( 'TServer.Hidden, TServer.Echo', DeadOf( 'TDataModule' ), False, 'control' );
  Assert.AreEqual( 'TServer.Hidden', DeadOf( 'TRemoteDataModule' ), False );
  Assert.AreEqual( 'TServer.Hidden', DeadOf( 'Datasnap.Win.MtsRdm.TMtsDataModule' ), False, 'its descendant in the RTL' );
end;

procedure TTestDeadCodeCore.TestIgnorePatternTakesAStarAnywhere;
const
  SRC               = 'unit U1; interface implementation'#13#10'procedure LoadItemText; begin end;'#13#10'procedure OnGridClick; begin end;'#13#10 +
    'procedure Other; begin end;'#13#10'end.';

  function Reported( const APattern: string ): string;
  begin
    Result          := '';
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    try
      oAnalyzer.AddIgnorePattern( APattern );
      oAnalyzer.CollectSymbols( 'C:\p\U1.pas', SRC );
      oAnalyzer.ScanForReferences( 'C:\p\U1.pas', SRC );
      for var rItem in oAnalyzer.GetDeadCode do
        Result      := Result + rItem.ElementName + ' ';
    finally
      oAnalyzer.Free;
    end;
  end;

begin
  Assert.AreEqual( 'OnGridClick Other ', Reported( '*item*' ), False, 'both ends' );
  Assert.AreEqual( 'LoadItemText Other ', Reported( 'On*Click' ), False, 'in the middle' );
  Assert.AreEqual( 'LoadItemText Other ', Reported( '*click' ), False, 'at the start' );
  Assert.AreEqual( 'OnGridClick Other ', Reported( 'LOAD*' ), False, 'at the end' );
  Assert.AreEqual( 'LoadItemText OnGridClick ', Reported( 'other' ), False, 'the whole name' );
  Assert.AreEqual( 'LoadItemText OnGridClick Other ', Reported( 'Item' ), False, 'part of a name without a star' );
end;

procedure TTestDeadCodeCore.TestDirectiveNamedRoutineAfterEveryKeywordIsUsed;
const
  HEAD              = 'unit U1; interface implementation'#13#10'procedure Remove; begin end;'#13#10;
begin
  Assert.AreEqual( 'Remove', DeadNames( [ 'C:\p\U1.pas', HEAD + 'end.' ] ), False, 'control' );
  for var sUse in TArray<string>.Create( 'initialization Remove; end.', 'initialization finalization Remove; end.',
      'exports Remove; end.', 'initialization if X in [ 1..Remove ] then; end.', 'initialization case X of Remove: Y; end; end.',
      'initialization if X is Remove then; end.', 'initialization Y := X as Remove; end.' ) do
    Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas', HEAD + sUse ] ), False, sUse );

  Assert.AreEqual( '', DeadNames( [ 'C:\p\U1.pas',
    'unit U1; interface'#13#10'type TA = class( TObject ) protected procedure Add; end; TB = class( TA ) public procedure Go; end;'#13#10 +
    'implementation'#13#10'procedure TA.Add; begin end;'#13#10'procedure TB.Go; begin inherited Add; end;'#13#10'initialization B.Go; end.' ] ),
    False, 'inherited Add' );
end;

procedure TTestDeadCodeCore.TestUnitWithUnreadTextOfItsOwnIsNotJudged;
const
  SRC               = 'unit U; interface implementation procedure LocalHelper; begin end;'#13#10'{$I locked.inc}'#13#10'end.';
  PLAIN             = 'unit P; interface implementation procedure PlainHelper; begin end; end.';

  function Names( AAnalyzer: TDeadCodeAnalyzer; ALocalOnly: Boolean ): string;
  begin
    Result          := '';
    for var rItem in AAnalyzer.GetDeadCode( ALocalOnly ) do
      Result        := Result + rItem.ElementName + ' ';
  end;

begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sDir );
  try
    TFile.WriteAllText( TPath.Combine( sDir, 'locked.inc' ), '' );
    var sUnit       := TPath.Combine( sDir, 'U.pas' );
    var sPlain      := TPath.Combine( sDir, 'P.pas' );
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    try
      oAnalyzer.CollectSymbols( sUnit, SRC );
      oAnalyzer.CollectSymbols( sPlain, PLAIN );
      Assert.AreEqual( 'LocalHelper PlainHelper ', Names( oAnalyzer, True ), False, 'control' );
      oAnalyzer.ScanIncludes( sUnit, SRC, [ ],
        function( const FileName: string; out Source: UTF8String ): Boolean
        begin
          Source    := '';
          Result    := False;
        end );
      Assert.AreEqual( 'PlainHelper ', Names( oAnalyzer, True ), False, 'the unread include file may use LocalHelper' );
      oAnalyzer.MarkIncomplete( UpperCase( sPlain ) );
      Assert.AreEqual( '', Names( oAnalyzer, True ), False, 'so may an unread form' );
      oAnalyzer.ClearSymbols;
      oAnalyzer.CollectSymbols( sPlain, PLAIN );
      Assert.AreEqual( 'PlainHelper ', Names( oAnalyzer, True ), False, 'a new scan starts afresh' );
    finally
      oAnalyzer.Free;
    end;
  finally
    TDirectory.Delete( sDir, True );
  end;
end;

/// <summary>Reads a file of a test's folder.</summary>
/// <param name="FileName">The file; one named <c>Locked.pas</c> cannot be read.</param>
/// <param name="Source">Receives its text.</param>
/// <returns>False for the file that cannot be read.</returns>
function ReadUnlessLocked( const FileName: string; out Source: UTF8String ): Boolean;
begin
  Source            := '';
  Result            := not SameText( ExtractFileName( FileName ), 'Locked.pas' );
  if Result then
    Source          := UTF8Encode( TFile.ReadAllText( FileName ) );
end;

procedure TTestDeadCodeCore.TestSearchPathUnitsThatSeeTheProjectAreFound;
begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sDir );
  var oSources      := TDictionary<string, UTF8String>.Create;
  var oUnread       := TStringList.Create;
  try
    oSources.Add( 'C:\p\App.Rules.pas', 'unit App.Rules; interface uses Full, Library1, Locked; implementation uses Chain; end.' );
    oSources.Add( 'C:\p\Main.dpr', 'program Main; uses App.Rules in ''App.Rules.pas'', Scoped; begin end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Full.pas' ), 'unit Full; interface implementation uses App.Rules; end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'My.Scoped.pas' ), 'unit My.Scoped; interface uses Rules; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Library1.pas' ), 'unit Library1; interface uses Library2; implementation procedure X; begin end; end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Library2.pas' ), 'unit Library2; interface uses System.SysUtils; implementation uses Library1; end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Chain.pas' ), 'unit Chain; interface uses {$IFDEF X} Link2, {$ENDIF} System.Classes; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Link2.pas' ), 'unit Link2; interface implementation uses Chain, Full; end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Unused.pas' ), 'unit Unused; interface uses App.Rules; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'Locked.pas' ), '' );
    // A copy of a project unit: the project's own is the one meant
    TFile.WriteAllText( TPath.Combine( sDir, 'App.Rules.pas' ), 'unit App.Rules; interface uses Unused; implementation end.' );

    var aUsers: TArray<string>;
    Assert.IsTrue( FindSearchPathUsers( oSources, [ TPath.Combine( sDir, 'none' ), sDir ], [ 'System', 'My', 'App' ], ReadUnlessLocked, nil,
      oUnread, aUsers ) );
    var oNames      := TStringList.Create( dupError, True, False );
    try
      for var sUser in aUsers do
        oNames.Add( ExtractFileName( sUser ) );
      Assert.AreEqual( 'Chain.pas,Full.pas,Link2.pas,My.Scoped.pas', oNames.CommaText, False );
    finally
      oNames.Free;
    end;
    Assert.AreEqual( TPath.Combine( sDir, 'Locked.pas' ), Trim( oUnread.Text ), True );
  finally
    oUnread.Free;
    oSources.Free;
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDeadCodeCore.TestUsedSearchPathUnitsAreFound;
begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  var sFirst        := TPath.Combine( sDir, 'first' );
  TDirectory.CreateDirectory( sFirst );
  var oSources      := TDictionary<string, UTF8String>.Create;
  try
    oSources.Add( 'C:\p\A.pas', 'unit A; interface uses B, Lib1, NoSource; implementation uses {$IFDEF X} Lib2 {$ELSE} Lib3 {$ENDIF}; end.' );
    oSources.Add( 'C:\p\B.pas', 'unit B; interface uses lib1, Scoped; implementation end.' );
    oSources.Add( 'C:\p\Main.dpr', 'program Main; uses A in ''A.pas'', Lib4; begin end.' );
    for var sName in [ 'B', 'Lib1', 'Lib2', 'Lib3', 'Lib4', 'My.Scoped', 'Deeper', 'Unused' ] do
      TFile.WriteAllText( TPath.Combine( sDir, sName + '.pas' ), 'unit ' + sName + '; interface uses Deeper; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sFirst, 'Lib2.pas' ), 'unit Lib2; interface implementation end.' );

    var sFound      := '';
    for var sUnit in FindUsedSearchPathUnits( oSources, [ sFirst, TPath.Combine( sDir, 'none' ), sDir ], [ 'System', 'My' ] ) do
      sFound        := sFound + sUnit.Substring( Length( sDir ) + 1 ) + ' ';
    Assert.AreEqual( 'first\Lib2.pas Lib1.pas Lib3.pas Lib4.pas My.Scoped.pas ', sFound, True );
  finally
    oSources.Free;
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDeadCodeCore.TestSearchPathWalkCanBeStopped;
begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sDir );
  var oSources      := TDictionary<string, UTF8String>.Create;
  var oUnread       := TStringList.Create;
  try
    oSources.Add( 'C:\p\A.pas', 'unit A; interface uses B; implementation end.' );
    TFile.WriteAllText( TPath.Combine( sDir, 'B.pas' ), 'unit B; interface implementation uses A; end.' );
    var sAsked      := '';
    var aUsers: TArray<string>;
    Assert.IsFalse( FindSearchPathUsers( oSources, [ sDir ], [ ], ReadUnlessLocked,
      function( FileName: string ): Boolean
      begin
        sAsked      := ExtractFileName( FileName );
        Result      := True;
      end, oUnread, aUsers ) );
    Assert.AreEqual( 'B.pas', sAsked, True );
    Assert.AreEqual<Integer>( 0, Length( aUsers ) );
  finally
    oUnread.Free;
    oSources.Free;
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDeadCodeCore.TestUnitOutsideTheProjectOnlyMarksUses;
const
  SRC               = 'unit U1; interface'#13#10'procedure CalledOutside;'#13#10'procedure Save;'#13#10'implementation'#13#10 +
    'procedure CalledOutside; begin end;'#13#10'procedure Save; begin end;'#13#10'procedure Hidden; begin end;'#13#10'end.';
  OUTSIDE           = 'unit Lib; interface'#13#10'type TLib = class( TObject ) private FDead: Integer; public procedure Save; end;'#13#10 +
    'implementation uses U1;'#13#10'procedure TLib.Save;'#13#10'begin CalledOutside; Hidden; end;'#13#10'end.';
begin
  var oAnalyzer     := TDeadCodeAnalyzer.Create;
  try
    oAnalyzer.CollectSymbols( 'C:\p\U1.pas', SRC );
    oAnalyzer.ScanForReferences( 'C:\p\U1.pas', SRC );
    oAnalyzer.ScanOutsideUnit( 'C:\lib\Lib.pas', OUTSIDE );
    var sDead       := '';
    for var rItem in oAnalyzer.GetDeadCode do
      sDead         := sDead + rItem.ElementName + ' ';
    Assert.AreEqual( 'Save Hidden ', sDead, False, 'TLib.Save declares a method of its own, and no other unit can see Hidden' );
  finally
    oAnalyzer.Free;
  end;
end;

procedure TTestDeadCodeCore.TestDescendantOutsideTheProjectImplementsWithInheritedMethods;
const
  SRC               = 'unit U1; interface'#13#10'type TBase = class( TObject ) public procedure Run; procedure Other; end;'#13#10 +
    'implementation'#13#10'procedure TBase.Run; begin end;'#13#10'procedure TBase.Other; begin end;'#13#10'end.';

  function DeadWith( const AOutsideTypes: string ): string;
  begin
    Result          := '';
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    try
      oAnalyzer.CollectSymbols( 'C:\p\U1.pas', SRC );
      oAnalyzer.ScanForReferences( 'C:\p\U1.pas', SRC );
      oAnalyzer.ScanOutsideUnit( 'C:\lib\Lib.pas', UTF8String( 'unit Lib; interface uses U1;'#13#10'type'#13#10 + AOutsideTypes +
        #13#10'implementation end.' ) );
      for var rItem in oAnalyzer.GetDeadCode do
        Result      := Result + rItem.ElementName + ' ';
    finally
      oAnalyzer.Free;
    end;
  end;

begin
  Assert.AreEqual( 'TBase.Run TBase.Other ', DeadWith( 'TOut = class( TBase ) end;' ), False, 'control: no interface' );
  Assert.AreEqual( '', DeadWith( 'TOut = class( TBase, IRunOut ) end;' ), False, 'an interface that is not known may need either' );
  Assert.AreEqual( '', DeadWith( 'TBase = class( U1.TBase, IRunOut ) end;' ), False, 'a class of its ancestor''s name' );
  Assert.AreEqual( 'TBase.Other ', DeadWith( 'IRunOut = interface procedure Run; end; TMid = class( TBase ) end;'#13#10 +
    'TOut = class( TMid, IRunOut ) end;' ), False, 'a known one needs only its own' );
end;

procedure TTestDeadCodeCore.TestTypeOutsideTheProjectDoesNotStandInForAnUnknownOne;

  function DeadWith( const AProjectTypes, AOutsideTypes, AOtherOutsideTypes: string ): string;
  begin
    Result          := '';
    var sSource     := UTF8String( 'unit U1; interface uses LibThird;'#13#10'type'#13#10 + AProjectTypes + #13#10'implementation end.' );
    var oAnalyzer   := TDeadCodeAnalyzer.Create;
    try
      oAnalyzer.CollectSymbols( 'C:\p\U1.pas', sSource );
      oAnalyzer.ScanForReferences( 'C:\p\U1.pas', sSource );
      oAnalyzer.ScanOutsideUnit( 'C:\lib\Lib.pas', UTF8String( 'unit Lib; interface uses U1;'#13#10'type'#13#10 + AOutsideTypes +
        #13#10'implementation end.' ) );
      oAnalyzer.ScanOutsideUnit( 'C:\lib\Lib2.pas', UTF8String( 'unit Lib2; interface uses U1;'#13#10'type'#13#10 +
        AOtherOutsideTypes + #13#10'implementation end.' ) );
      for var rItem in oAnalyzer.GetDeadCode do
        Result      := Result + rItem.ElementName + ' ';
    finally
      oAnalyzer.Free;
    end;
  end;

const
  WORK              = 'TWork = class( TInterfacedObject, ILogger ) public procedure WriteEntry; end;';
  BAG               = 'TBag = class( TBagBase ) procedure Streamed; end;';
  BASE              = 'TBase = class( TObject ) public procedure Run; end;';
  LOGGER            = 'ILogger = interface procedure Log; end;';
  NOTHING           = 'TNone = Integer;';
begin
  Assert.AreEqual( 'TWork.WriteEntry ', DeadWith( WORK + ' ' + LOGGER, NOTHING, NOTHING ), False, 'control: the project''s interface' );
  Assert.AreEqual( '', DeadWith( WORK, LOGGER, NOTHING ), False, 'another ILogger' );
  Assert.AreEqual( 'TBag.Streamed ', DeadWith( BAG + ' TBagBase = class( TObject ) end;', NOTHING, NOTHING ), False,
    'control: the project''s ancestor' );
  Assert.AreEqual( '', DeadWith( BAG, 'TBagBase = class( TObject ) end;', NOTHING ), False, 'another TBagBase' );
  Assert.AreEqual( 'TBase.Run ', DeadWith( BASE, 'TOut = class( TBase, ILogger ) end; ' + LOGGER, NOTHING ), False,
    'control: the interface beside the class' );
  Assert.AreEqual( '', DeadWith( BASE, 'TOut = class( TBase, ILogger ) end;', LOGGER ), False, 'an ILogger of another outside unit' );
  Assert.AreEqual( '', DeadWith( BASE + ' IProj = interface( ILogger ) end;', 'TOut = class( TBase, IProj ) end; ' + LOGGER, NOTHING ),
    False, 'the ancestor of a project''s interface is not the outside unit''s ILogger' );
end;

procedure TTestDeadCodeCore.TestInterfaceWithAnIncludeInItsBodyIsNotKnown;

  function Unit1( const ABody: string ): string;
  begin
    Result          := 'unit U1; interface'#13#10'type ILogger = interface ' + ABody + ' end;'#13#10 +
      'TWork = class( TInterfacedObject, ILogger ) private procedure WriteEntry; end;'#13#10'implementation end.';
  end;

begin
  Assert.AreEqual( 'TWork.WriteEntry', DeadNames( [ 'U1.pas', Unit1( 'procedure Log;' ) ] ), False, 'control: no include' );
  Assert.AreEqual( '', DeadNames( [ 'U1.pas', Unit1( '{$I Methods.inc}' ) ] ), False, 'nothing but the include' );
  Assert.AreEqual( '', DeadNames( [ 'U1.pas', Unit1( 'procedure Log; {$I Methods.inc}' ) ] ), False, 'after a method' );
  Assert.AreEqual( '', DeadNames( [ 'U1.pas', 'unit U1; interface'#13#10'type ILogger = interface {$I Body.inc}'#13#10 +
    'TWork = class( TInterfacedObject, ILogger ) private procedure WriteEntry; end;'#13#10'implementation end.' ] ), False,
    'the included file holds the end too' );
  Assert.AreEqual( '', DeadNames( [ 'U1.pas', 'unit U1; interface'#13#10'type {$IFDEF X} ILogger = interface {$I Methods.inc} ' +
    '{$ELSE} ILogger = interface {$ENDIF} procedure Log; end;'#13#10 +
    'TWork = class( TInterfacedObject, ILogger ) private procedure WriteEntry; end;'#13#10'implementation end.' ] ), False,
    'in the first of two headers' );
end;

procedure TTestDeadCodeCore.TestUnusedFieldBeforeAUsedOneNamesTheLayout;

  function Reasons( const ATypes: string ): string;
  begin
    var aItems: TArray<TDeadCodeItem>;
    RunAnalysis( [ 'U1.pas', 'unit U1; interface'#13#10'type'#13#10 + ATypes + #13#10'implementation'#13#10 +
      'procedure Run; begin Use( FUsed ); end;'#13#10'initialization Run; end.' ], False, aItems );
    Result          := '';
    for var rItem in aItems do
      Result        := Result + rItem.ElementName + '=' + rItem.Reason + '|';
  end;

const
  PLAIN             = 'Never referenced';
  LAYOUT            = 'Never referenced (check layout)';
begin
  Assert.AreEqual( 'TA.FOne=' + LAYOUT + '|TA.FTwo=' + LAYOUT + '|TA.FLast=' + PLAIN + '|',
    Reasons( 'TA = class private FOne, FTwo: Integer; protected FUsed: Integer; FLast: Integer; end;' ), False, 'a used field' );
  Assert.AreEqual( 'TA.FOne=' + LAYOUT + '|', Reasons( 'TA = class private FOne: Integer; public Count: Integer; end;' ), False, 'a public field' );
  Assert.AreEqual( 'TA.FOne=' + LAYOUT + '|',
    Reasons( 'TA = class private FOne: Integer; type TIn = class private FUsed: Integer; end; public A, B: Integer; end;' ), False, 'past a nested class' );
  Assert.AreEqual( 'TA.FOne=' + PLAIN + '|TA.FTwo=' + PLAIN + '|', Reasons( 'TA = class private FOne: Integer; FTwo: Integer; ' +
      'public procedure Go( A: Integer; B: Integer ); property P: Integer read GetP; end;' ), False, 'no field after it' );
  Assert.AreEqual( 'TA.FOne=' + PLAIN + '|', Reasons( 'TA = class private FOne: Integer; end; TB = class private FUsed: Integer; public C: Integer; end;' ),
    False, 'a field of another class' );
end;

procedure TTestDeadCodeCore.TestTypedConstantOfAClassIsNoField;

  function Found( const AMembers: string ): string;
  begin
    var aItems: TArray<TDeadCodeItem>;
    RunAnalysis( [ 'U1.pas', 'unit U1; interface'#13#10'type TA = class ' + AMembers + ' end;'#13#10'implementation end.' ], False, aItems );
    Result          := '';
    for var rItem in aItems do
      Result        := Result + rItem.ElementName + '=' + rItem.Reason + '|';
  end;

const
  PLAIN             = 'Never referenced|';
begin
  Assert.AreEqual( '', Found( 'private const cMax: Integer = 5; cOther = 6; cAt: TPoint = ( X: 1; Y: 2 );' ), False, 'typed and untyped' );
  for var sEnd in TArray<string>.Create( 'var', 'class var', 'private', 'strict private', 'protected' ) do
    Assert.AreEqual( 'TA.FOne=' + PLAIN, Found( 'private const cMax: Integer = 5; cRun: procedure = nil; cLast: Byte = 1; ' + sEnd +
        ' FOne: Integer;' ), False, sEnd );
  Assert.AreEqual( 'TA.FTwo=' + PLAIN, Found( 'private const cMax: Integer = 5; type TIn = class public const cIn: Byte = 1; end; var FTwo: Integer;' ),
    False, 'past a nested class' );
  Assert.AreEqual( 'TA.FOne=' + PLAIN, Found( 'private FOne: Integer; public const cMax: Integer = 5; cNext: Integer = 6;' ), False, 'the layout' );
  for var sRoutine in TArray<string>.Create( 'procedure', 'function: Byte' ) do
    Assert.AreEqual( 'TA.FOne=' + PLAIN, Found( 'private FOne: Integer; public const cS: array[ 0..0 ] of ' + sRoutine +
        ' = ( nil ); cM: Integer = 4;' ), False, 'an array of ' + sRoutine );
end;

procedure TTestDeadCodeCore.TestOperatorIsAnOrdinaryName;
begin
  Assert.AreEqual( 'TA.Operator, Operator', DeadNames( [ 'U1.pas', 'unit U1; interface'#13#10 +
      'type TA = class private Operator: Integer; end;'#13#10'TR = record class operator Implicit( A: TR ): Integer; end;'#13#10 +
      'implementation'#13#10'procedure Operator; begin end;'#13#10 +
      'class operator TR.Implicit( A: TR ): Integer; begin end;'#13#10'end.' ] ), False, 'unused' );
  Assert.AreEqual( '', DeadNames( [ 'U1.pas', 'unit U1; interface implementation'#13#10'procedure Operator; begin end;'#13#10 +
      'initialization Operator; end.' ] ), False, 'used' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDeadCodeCore );

end.

