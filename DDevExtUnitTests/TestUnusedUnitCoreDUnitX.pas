{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>UnusedUnitCore</c>, the analyser behind the Unused Unit Detector.  A
/// false "unused" leads the user to delete a uses entry the program needs - silently, when the
/// unit only registers something in its initialization section - so the analyser must err on
/// "used".  One case proves a genuinely unused unit IS reported (the detector used to report
/// nothing at all); every other case is a way a unit is needed without being named in the code.
/// </summary>
unit TestUnusedUnitCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture for the Unused Unit Detector's analyser.</summary>
  [ TestFixture ]
  TTestUnusedUnitCore = class
  public
    /// <summary>
    /// Proves a used unit none of whose declarations the code refers to is reported, on the 1-based
    /// line of its uses entry.  The detector used to find the unit's own name in the uses clause and
    /// so never reported anything.
    /// </summary>
    [ Test ]
    procedure TestUnreferencedUnitIsReported;
    /// <summary>Proves a unit whose routine the code calls is not reported.</summary>
    [ Test ]
    procedure TestReferencedUnitIsNotReported;
    /// <summary>Proves a unit with an initialization section (side effects: class registration, drivers) is never reported.</summary>
    [ Test ]
    procedure TestUnitWithInitializationIsNotReported;
    /// <summary>Proves a unit whose source cannot be found is never reported: unknown means "used".</summary>
    [ Test ]
    procedure TestUnresolvedUnitIsNotReported;
    /// <summary>Proves a uses entry inside a conditional-compilation block is never reported (the other platform or configuration may need it).</summary>
    [ Test ]
    procedure TestConditionalUsesEntryIsNotReported;
    /// <summary>Proves a unit that declares a class streamed by the unit's form (.dfm) is not reported.</summary>
    [ Test ]
    procedure TestUnitDeclaringFormStreamedClassIsNotReported;
    /// <summary>Proves a reference inside a comment or a string does not count as a use.</summary>
    [ Test ]
    procedure TestReferenceInCommentOrStringDoesNotCount;
    /// <summary>Proves a unit referred to by a qualified name (<c>UnitB.Thing</c>) is not reported.</summary>
    [ Test ]
    procedure TestQualifiedReferenceCounts;
    /// <summary>
    /// Proves a nested section inside a class body (<c>const</c>, <c>class var</c>) does not leak out:
    /// an enumeration declared after the class is still collected, so a unit used only for one of its
    /// values is not reported.
    /// </summary>
    [ Test ]
    procedure TestNestedSectionDoesNotHideLaterEnumeration;
    /// <summary>Proves a used unit with an old-style <c>begin ... end.</c> initialization block is kept.</summary>
    [ Test ]
    procedure TestOldStyleInitializationBlockKeepsUnit;
    /// <summary>Proves a design-time unit declaring <c>procedure Register;</c> is kept (Register lexes as a keyword).</summary>
    [ Test ]
    procedure TestRegisterProcedureKeepsUnit;
    /// <summary>Proves a used unit that links a resource or object file (<c>{$R}</c>, <c>{$L}</c>) is kept.</summary>
    [ Test ]
    procedure TestLinkedResourceKeepsUnit;
    /// <summary>Proves a unit is kept when it includes a file in its implementation: the file can hold the initialization
    /// section the unit is used for.  A settings file before <c>interface</c> and the switch <c>{$I-}</c> keep nothing.</summary>
    [Test]
    procedure TestIncludeInTheImplementationKeepsTheUnit;
    /// <summary>Proves the I/O switch <c>{$I-}</c> is not an include file: the unit is still analysed.</summary>
    [ Test ]
    procedure TestIoSwitchIsNotAnInclude;
    /// <summary>Proves a name declared with an <c>&amp;</c> escape matches its unescaped use.</summary>
    [ Test ]
    procedure TestEscapedNameMatchesPlainUse;
    /// <summary>
    /// Proves a unit declaring a class helper is kept, while a routine merely named "Helper" (the
    /// word lexes as a keyword) does not make a unit look like a helper unit.
    /// </summary>
    [ Test ]
    procedure TestClassHelperKeepsUnitButRoutineNamedHelperDoesNot;
    /// <summary>
    /// Proves a form word with letters beyond ASCII is one word: split at the Ü, a component called
    /// DMÜbersicht named nothing, and the unit it came from looked unused.
    /// </summary>
    [ Test ]
    procedure TestFormWordsKeepNonAsciiLetters;
    /// <summary>
    /// Proves an enumeration value spelled like a directive word ( ReadOnly, Stored ) still counts: the
    /// lexer makes them directive tokens, and the unit declaring them was reported unused.  And proves a
    /// directive word every unit writes ( public, stdcall ) is not counted as a use.
    /// </summary>
    [ Test ]
    procedure TestEnumValueSpelledLikeADirectiveKeepsItsUnit;
    /// <summary>
    /// Proves the enumeration values of a type declared after a class that holds a nested record and a nested constant
    /// are known: a unit that uses only such a value still needs the uses entry.
    /// </summary>
    [ Test ]
    procedure TestEnumerationAfterANestedTypeIsExported;
    /// <summary>
    /// Proves the values of an enumeration with no name of its own are known, wherever one can stand: a set, an array's
    /// index, a variable, a field.  The unit declaring them was reported unused, and without it the program does not build.
    /// </summary>
    [ Test ]
    procedure TestValuesOfAnUnnamedEnumerationKeepTheirUnit;
    /// <summary>
    /// Proves only declared values are taken from such a declaration: a constant's value and an ordinal's expression name
    /// things declared elsewhere, and a unit that merely uses a name must still be reported.
    /// </summary>
    [ Test ]
    procedure TestNamesAConstantUsesDoNotKeepItsUnit;
    /// <summary>
    /// Proves a declaration named with a directive word is known, whatever it declares: a unit needed only for a routine called
    /// <c>Export</c> was reported unused.  The words after a routine's heading are still no declarations.
    /// </summary>
    [ Test ]
    procedure TestDeclarationsNamedLikeADirectiveKeepTheirUnit;
    /// <summary>
    /// Proves <c>{$R *.dfm}</c> alone keeps no unit: it links the unit's own form, which is only made through the unit's class.
    /// Every form unit was taken for one that must stay.
    /// </summary>
    [ Test ]
    procedure TestTheUnitsOwnFormDoesNotKeepIt;
    /// <summary>Proves every chosen row goes on the ignore list, once, and one already listed does not: only the first of several
    /// was added.</summary>
    [ Test ]
    procedure TestEveryChosenNameIsAddedOnce;
    /// <summary>
    /// Proves a name asked for in an <c>{$IF}</c> or <c>{$ELSEIF}</c> condition, <c>Declared( ... )</c> included, keeps its unit:
    /// without the unit the program still builds, and the other branch is compiled.  A symbol ( <c>Defined( ... )</c> ) is no
    /// name of a unit.
    /// </summary>
    [ Test ]
    procedure TestNameInADirectiveConditionKeepsItsUnit;
    /// <summary>
    /// Proves a data module that only a form names keeps its unit, though the unit declares no variable of that name and the
    /// component is an inherited one: without the entry the form designer drops the link.
    /// </summary>
    [ Test ]
    procedure TestModuleNamedOnlyByAFormKeepsItsUnit;
    /// <summary>Proves a unit whose own form cannot be read is not reported: what the module is called is then not known.</summary>
    [ Test ]
    procedure TestUnreadableModuleKeepsItsUnit;
    /// <summary>Proves a uses entry written with the escape ( <c>&amp;UnitB</c> ) is the unit without it.</summary>
    [ Test ]
    procedure TestEscapedUsesEntryIsFound;
    /// <summary>
    /// Proves a bracket opened in both branches of a conditional and closed once does not hide what follows: the reading took it for
    /// open to the end of the file, so neither the routine the code calls nor the start-up code was seen.
    /// </summary>
    [ Test ]
    procedure TestBracketOpenedInEachBranchKeepsItsUnit;
    /// <summary>Proves the same where a later conditional closes the surplus bracket again, so that the reading ends in order but has
    /// passed over the declarations between.</summary>
    [ Test ]
    procedure TestSurplusBracketClosedLaterKeepsItsUnit;
    /// <summary>Proves a unit whose last declaration or type does not end, as while it is being written, is kept: what it declares is
    /// not known.</summary>
    [ Test ]
    procedure TestUnfinishedUnitIsKept;
    /// <summary>The control: conditional branches that open and close their own brackets, or close one opened before them, hide
    /// nothing, and an unused unit that has them is still reported.</summary>
    [ Test ]
    procedure TestBranchesWithWholeBracketsAreStillReported;
    /// <summary>Proves a unit with an <c>exports</c> clause, in either section, is kept: the library loses the exported routine with
    /// the entry, without a message.</summary>
    [ Test ]
    procedure TestExportsClauseKeepsItsUnit;
    /// <summary>
    /// Proves a unit that only brings in another unit's start-up code is kept, directly or through a second unit of its kind, and
    /// also when that unit is one of Delphi's image formats or database drivers, whose source is not on the search path.
    /// </summary>
    [ Test ]
    procedure TestUnitThatBringsInStartUpCodeIsKept;
    /// <summary>The control: a unit that uses the names of the unit with start-up code has that one for its own needs, and the
    /// analysed unit may name it itself; both are still reported.</summary>
    [ Test ]
    procedure TestStartUpCodeAUnitUsesItselfDoesNotKeepIt;
    /// <summary>Proves that calling a member of the same name, such as <c>Create</c>, is not taken for a use of the unit with the
    /// start-up code: the entry that brings it in would be called unused.</summary>
    [ Test ]
    procedure TestMemberNameIsNoUseOfStartUpCode;
    /// <summary>Proves that a unit is not kept for bringing in the analysed unit itself, when the two list each other.</summary>
    [ Test ]
    procedure TestCircleDoesNotKeepAnUnusedUnit;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections, UnusedUnitCore;

const
  CRLF              = #13#10;

  /// <summary>A used unit exporting one routine and one class.</summary>
  UnitBSource       =
    'unit UnitB;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TBWidget = class' + CRLF +
    '  end;' + CRLF +
    'procedure BRoutine;' + CRLF +
    'implementation' + CRLF +
    'procedure BRoutine;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';

/// <summary>Analyses AContent with a resolver that knows only the units in AKnownUnits.</summary>
/// <param name="AContent">The analysed unit's source.</param>
/// <param name="AKnownUnits">Unit name and source pairs the resolver can find.</param>
/// <param name="ADfmText">The analysed unit's form text; empty for none.</param>
/// <param name="AItems">Receives the reported entries.</param>
/// <returns>The reported unit names, comma-separated.</returns>
function Analyse( const AContent: string; const AKnownUnits: array of string; const ADfmText: string;
  out AItems: TArray<TUnusedUnitInfo> ): string;
begin
  var oKnown        := TDictionary<string, string>.Create;
  var oAnalyzer     := TUnitAnalyzer.Create;
  try
    var i           := 0;
    while i < High( AKnownUnits ) do
    begin
      oKnown.Add( UpperCase( AKnownUnits[ i ] ), AKnownUnits[ i + 1 ] );
      Inc( i, 2 );
    end;

    oAnalyzer.OnResolveUnit :=
      function( const UnitName: string; out Source: string ): Boolean
      begin
        Result      := oKnown.TryGetValue( UpperCase( UnitName ), Source );
      end;

    Assert.IsTrue( oAnalyzer.AnalyseSource( 'C:\p\UnitA.pas', AContent, ADfmText, AItems ), 'analysis ran' );
    oAnalyzer.OnResolveUnit := nil;
  finally
    oAnalyzer.Free;
    oKnown.Free;
  end;

  Result            := '';
  for var rItem in AItems do
  begin
    if Result <> '' then
      Result        := Result + ', ';
    Result          := Result + rItem.UnusedUnit;
  end;
end;

/// <summary>Shorthand for <see cref="Analyse"/> with UnitB known and no form, returning only the names.</summary>
/// <param name="AContent">The analysed unit's source.</param>
/// <returns>The reported unit names, comma-separated.</returns>
function UnusedNames( const AContent: string ): string;
begin
  var aItems: TArray<TUnusedUnitInfo>;
  Result            := Analyse( AContent, [ 'UnitB', UnitBSource ], '', aItems );
end;

{ TTestUnusedUnitCore }

procedure TTestUnusedUnitCore.TestUnreferencedUnitIsReported;
begin
  var sUnitA        :=
    'unit UnitA;' + CRLF + // 1
    'interface' + CRLF + // 2
    'uses' + CRLF + // 3
    '  System.SysUtils,' + CRLF + // 4
    '  UnitB;' + CRLF + // 5
    'implementation' + CRLF +
    'procedure Local;' + CRLF +
    'begin' + CRLF +
    '  FreeAndNil( X );' + CRLF +
    'end;' + CRLF +
    'end.';

  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( 'UnitB', Analyse( sUnitA, [ 'UnitB', UnitBSource ], '', aItems ),
    'UnitB is resolved and nothing it declares is used; System.SysUtils is unresolved, so not reported' );
  Assert.AreEqual<Integer>( 5, aItems[ 0 ].LineNumber, 'reported on the 1-based line of its uses entry' );
  Assert.IsTrue( aItems[ 0 ].IsInterface, 'it is an interface uses entry' );
end;

procedure TTestUnusedUnitCore.TestReferencedUnitIsNotReported;
begin
  Assert.AreEqual( '', UnusedNames(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'implementation' + CRLF +
      'uses UnitB;' + CRLF +
      'procedure Local;' + CRLF +
      'begin' + CRLF +
      '  BRoutine;' + CRLF +
      'end;' + CRLF +
      'end.' ), 'BRoutine is called' );
end;

procedure TTestUnusedUnitCore.TestUnitWithInitializationIsNotReported;
begin
  var sRegistering  :=
    'unit Registering;' + CRLF +
    'interface' + CRLF +
    'type TPlugin = class end;' + CRLF +
    'implementation' + CRLF +
    'initialization' + CRLF +
    '  RegisterClass( TPlugin );' + CRLF +
    'end.';

  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( '', Analyse(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'uses Registering;' + CRLF +
      'implementation' + CRLF +
      'end.', [ 'Registering', sRegistering ], '', aItems ),
    'a unit with an initialization section is kept for its side effects' );
end;

procedure TTestUnusedUnitCore.TestUnresolvedUnitIsNotReported;
begin
  Assert.AreEqual( '', UnusedNames(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'uses Vcl.Imaging.pngimage;' + CRLF +
      'implementation' + CRLF +
      'end.' ), 'no source for Vcl.Imaging.pngimage: unknown means used' );
end;

procedure TTestUnusedUnitCore.TestConditionalUsesEntryIsNotReported;
begin
  Assert.AreEqual( '', UnusedNames(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'uses' + CRLF +
      '  {$IFDEF MSWINDOWS}' + CRLF +
      '  UnitB,' + CRLF +
      '  {$ENDIF}' + CRLF +
      '  System.SysUtils;' + CRLF +
      'implementation' + CRLF +
      'end.' ), 'an entry inside $IFDEF is never reported' );
end;

procedure TTestUnusedUnitCore.TestUnitDeclaringFormStreamedClassIsNotReported;
begin
  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( '', Analyse(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'uses Vcl.Forms, UnitB;' + CRLF +
      'type TFormA = class( TForm ) end;' + CRLF +
      'implementation' + CRLF +
      '{$R *.dfm}' + CRLF +
      'end.', [ 'UnitB', UnitBSource ],
      'object FormA: TFormA' + CRLF +
      '  object Widget1: TBWidget' + CRLF +
      '  end' + CRLF +
      'end', aItems ),
    'the form streams a TBWidget, which UnitB declares' );
end;

procedure TTestUnusedUnitCore.TestReferenceInCommentOrStringDoesNotCount;
begin
  Assert.AreEqual( 'UnitB', UnusedNames(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'implementation' + CRLF +
      'uses UnitB;' + CRLF +
      '{ BRoutine used to be called here }' + CRLF +
      'const S = ''BRoutine'';' + CRLF +
      'end.' ), 'mentions in a comment and a string are not uses' );
end;

procedure TTestUnusedUnitCore.TestQualifiedReferenceCounts;
begin
  Assert.AreEqual( '', UnusedNames(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'implementation' + CRLF +
      'uses UnitB;' + CRLF +
      'procedure Local;' + CRLF +
      'begin' + CRLF +
      '  UnitB.BRoutine;' + CRLF +
      'end;' + CRLF +
      'end.' ), 'a qualified call uses the unit' );
end;

/// <summary>Analyses a unit that uses only UnitC and calls ACall, with UnitC's source given.</summary>
/// <param name="AUnitCSource">UnitC's source.</param>
/// <param name="ACall">A statement placed in UnitA's implementation.</param>
/// <returns>The reported unit names, comma-separated.</returns>
function AnalyseWithUnitC( const AUnitCSource, ACall: string ): string;
begin
  var aItems: TArray<TUnusedUnitInfo>;
  Result            := Analyse(
    'unit UnitA;' + CRLF +
    'interface' + CRLF +
    'implementation' + CRLF +
    'uses UnitC;' + CRLF +
    'procedure Local;' + CRLF +
    'begin' + CRLF +
    '  ' + ACall + CRLF +
    'end;' + CRLF +
    'end.', [ 'UnitC', AUnitCSource ], '', aItems );
end;

procedure TTestUnusedUnitCore.TestNestedSectionDoesNotHideLaterEnumeration;
begin
  var sUnitC        :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  THolder = class' + CRLF +
    '  const' + CRLF +
    '    Limit = 10;' + CRLF +
    '  class var Count: Integer;' + CRLF +
    '  end;' + CRLF +
    '  TShade = ( shLight, shDark );' + CRLF +
    'implementation' + CRLF +
    'end.';
  Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'X := shDark;' ), 'shDark comes from UnitC' );
end;

procedure TTestUnusedUnitCore.TestOldStyleInitializationBlockKeepsUnit;
begin
  var sUnitC        :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'procedure Helper;' + CRLF +
    'implementation' + CRLF +
    'procedure Helper;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'begin' + CRLF +
    '  RegisterSomething;' + CRLF +
    'end.';
  Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'X := 1;' ), 'the begin..end. block runs at start-up' );
end;

procedure TTestUnusedUnitCore.TestRegisterProcedureKeepsUnit;
begin
  var sUnitC        :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'procedure Helper;' + CRLF +
    'procedure Register;' + CRLF +
    'implementation' + CRLF +
    'procedure Register;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'X := 1;' ), 'a registration unit is kept' );
end;

procedure TTestUnusedUnitCore.TestLinkedResourceKeepsUnit;
begin
  var sUnitC        :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'procedure Helper;' + CRLF +
    'implementation' + CRLF +
    '{$R UnitC.res}' + CRLF +
    'procedure Helper;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'X := 1;' ), 'a unit that links a resource is kept' );
  Assert.AreEqual( '', AnalyseWithUnitC( StringReplace( sUnitC, '{$R UnitC.res}', '{$L helper.obj}', [ ] ), 'X := 1;' ),
    'a unit that links an object file is kept' );
end;

procedure TTestUnusedUnitCore.TestIncludeInTheImplementationKeepsTheUnit;
begin
  Assert.IsTrue( UnitMustBeKept( 'unit B; interface implementation {$I B_impl.inc} end.' ), 'an include in the implementation' );
  Assert.IsFalse( UnitMustBeKept( 'unit B; {$I Settings.inc} interface implementation end.' ), 'a settings file' );
  Assert.IsFalse( UnitMustBeKept( 'unit B; interface implementation {$I-} {$I+} end.' ), 'the I/O switch' );
end;

procedure TTestUnusedUnitCore.TestIoSwitchIsNotAnInclude;
begin
  Assert.AreEqual( 'UnitB', UnusedNames(
      'unit UnitA;' + CRLF +
      'interface' + CRLF +
      'implementation' + CRLF +
      'uses UnitB;' + CRLF +
      '{$I-}' + CRLF +
      'procedure Local;' + CRLF +
      'begin' + CRLF +
      'end;' + CRLF +
      '{$I+}' + CRLF +
      'end.' ), '{$I-} / {$I+} switch I/O checking; UnitB is still judged unused' );
end;

procedure TTestUnusedUnitCore.TestEscapedNameMatchesPlainUse;
begin
  var sUnitC        :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'procedure &Sample;' + CRLF +
    'implementation' + CRLF +
    'procedure &Sample;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'Sample;' ), '&Sample is the routine Sample' );
end;

procedure TTestUnusedUnitCore.TestClassHelperKeepsUnitButRoutineNamedHelperDoesNot;
begin
  var sHelperUnit   :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TStringsHelper = class helper for TStrings' + CRLF +
    '    function IsBlank: Boolean;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'function TStringsHelper.IsBlank: Boolean;' + CRLF +
    'begin' + CRLF +
    '  Result := True;' + CRLF +
    'end;' + CRLF +
    'end.';
  Assert.AreEqual( '', AnalyseWithUnitC( sHelperUnit, 'X := 1;' ), 'a helper unit is kept' );

  var sPlainUnit    :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    'procedure Helper;' + CRLF +
    'implementation' + CRLF +
    'procedure Helper;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  Assert.AreEqual( 'UnitC', AnalyseWithUnitC( sPlainUnit, 'X := 1;' ), 'a routine named Helper is no helper' );
end;

procedure TTestUnusedUnitCore.TestFormWordsKeepNonAsciiLetters;
begin
  var oWords        := TStringList.Create;
  try
    CollectFormWords( 'object F: TForm1' + CRLF + '  DataSource = DM' + #$00DC + 'bersicht.ds_2' + CRLF +
      '  Link = ' + #$00C4 + 'rger' + CRLF + 'end', oWords );
    Assert.AreEqual( 'object|F|TForm1|DataSource|DM' + #$00DC + 'bersicht|ds_2|Link|' + #$00C4 + 'rger|end',
      string.Join( '|', oWords.ToStringArray ) );
  finally
    oWords.Free;
  end;
end;

procedure TTestUnusedUnitCore.TestEnumValueSpelledLikeADirectiveKeepsItsUnit;
begin
  var sUnitB        :=
    'unit UnitB;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TAccess = ( ReadOnly, Stored );' + CRLF +
    'implementation' + CRLF +
    'end.';
  var sUnitA        :=
    'unit UnitA;' + CRLF +
    'interface' + CRLF +
    'uses' + CRLF +
    '  UnitB;' + CRLF +
    'implementation' + CRLF +
    'procedure Local;' + CRLF +
    'begin' + CRLF +
    '  X := %s;' + CRLF +
    'end;' + CRLF +
    'end.';

  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( '', Analyse( Format( sUnitA, [ 'ReadOnly' ] ), [ 'UnitB', sUnitB ], '', aItems ), 'ReadOnly' );
  Assert.AreEqual( '', Analyse( Format( sUnitA, [ 'Stored' ] ), [ 'UnitB', sUnitB ], '', aItems ), 'Stored' );
  Assert.AreEqual( 'UnitB', Analyse( Format( sUnitA, [ 'Other' ] ), [ 'UnitB', sUnitB ], '', aItems ),
    'control: naming nothing of UnitB still reports it' );

  { A directive word every unit writes is no reference: a class's "public" section and a "stdcall"
    routine do not make a unit declaring enumeration values of those names look used. }
  var sUnitC        :=
    'unit UnitB;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TScope = ( Public, StdCall );' + CRLF +
    'implementation' + CRLF +
    'end.';
  var sUnitD        :=
    'unit UnitA;' + CRLF +
    'interface' + CRLF +
    'uses' + CRLF +
    '  UnitB;' + CRLF +
    'type' + CRLF +
    '  TFoo = class' + CRLF +
    '  public' + CRLF +
    '    procedure Run; stdcall;' + CRLF +
    '  end;' + CRLF +
    'implementation' + CRLF +
    'procedure TFoo.Run;' + CRLF +
    'begin' + CRLF +
    'end;' + CRLF +
    'end.';
  Assert.AreEqual( 'UnitB', Analyse( sUnitD, [ 'UnitB', sUnitC ], '', aItems ), 'public and stdcall name nothing' );
end;

procedure TTestUnusedUnitCore.TestEnumerationAfterANestedTypeIsExported;
begin
  var sUnitB        :=
    'unit UnitB;' + CRLF +
    'interface' + CRLF +
    'type' + CRLF +
    '  TOuter = class' + CRLF +
    '  public type' + CRLF +
    '    TInner = record' + CRLF +
    '      X: Integer;' + CRLF +
    '    end;' + CRLF +
    '  public const' + CRLF +
    '    cMax = 3;' + CRLF +
    '  end;' + CRLF +
    '  TMode = ( mdA, mdB );' + CRLF +
    'implementation' + CRLF +
    'end.';
  var sUnitA        :=
    'unit UnitA;' + CRLF +
    'interface' + CRLF +
    'uses' + CRLF +
    '  UnitB;' + CRLF +
    'implementation' + CRLF +
    'procedure P;' + CRLF +
    'begin' + CRLF +
    '  X := mdA;' + CRLF +
    'end;' + CRLF +
    'end.';
  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( '', Analyse( sUnitA, [ 'UnitB', sUnitB ], '', aItems ), 'mdA comes from UnitB' );
end;

/// <summary>A unit <c>UnitC</c> with one declaration in its interface.</summary>
/// <param name="ADeclaration">The declaration, with its section word.</param>
/// <returns>The unit's source.</returns>
function UnitCDeclaring( const ADeclaration: string ): string;
begin
  Result            :=
    'unit UnitC;' + CRLF +
    'interface' + CRLF +
    ADeclaration + CRLF +
    'implementation' + CRLF +
    'end.';
end;

procedure TTestUnusedUnitCore.TestValuesOfAnUnnamedEnumerationKeepTheirUnit;
const
  cDeclarations     : array[ 0..8 ] of string = (
    'type TOps = record' + CRLF + '  case Boolean of' + CRLF + '    True: ( Size: Integer; Mode: ( opA, opB ) );' + CRLF + 'end;',
    'type TOps = set of ( opA, opB );',
    'type TOps = packed array[ ( opA, opB ) ] of Integer;',
    'type TOps = array[ Boolean, ( opA, opB ) ] of Integer;',
    'type TOps = array of set of ( opA = 1, opB = 2 );',
    'var Mode: ( opA, opB );',
    'var Mode: ( opA, opB ) = opA;',
    'const Modes: set of ( opA, opB ) = [];',
    'type THolder = class' + CRLF + '  FMode: ( opA, opB );' + CRLF + 'end;' );
begin
  for var sDeclaration in cDeclarations do
  begin
    Assert.AreEqual( '', AnalyseWithUnitC( UnitCDeclaring( sDeclaration ), 'X := opA;' ), 'first: ' + sDeclaration );
    Assert.AreEqual( '', AnalyseWithUnitC( UnitCDeclaring( sDeclaration ), 'X := opB;' ), 'last: ' + sDeclaration );
  end;
end;

procedure TTestUnusedUnitCore.TestNamesAConstantUsesDoNotKeepItsUnit;
const
  cDeclarations     : array[ 0..4 ] of string = (
    'const Both = [ ( opA ), opB ];',
    'const Pair: array[ 0..1 ] of Integer = ( opA, opB );',
    'const Item: TItem = ( Mode: ( opA ) );',
    'type TOps = set of ( ocX = Ord( opA ) );',
    'procedure Take( AMode: TMode = ( opA ) );' );
begin
  for var sDeclaration in cDeclarations do
    Assert.AreEqual( 'UnitC', AnalyseWithUnitC( UnitCDeclaring( sDeclaration ), 'X := opA;' ), sDeclaration );
end;

procedure TTestUnusedUnitCore.TestDeclarationsNamedLikeADirectiveKeepTheirUnit;
const
  cUnitA            = 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses' + CRLF + '  UnitB;' + CRLF + 'implementation' + CRLF +
    'procedure Local;' + CRLF + 'begin' + CRLF + '  %s;' + CRLF + 'end;' + CRLF + 'end.';
var
  aItems            : TArray<TUnusedUnitInfo>;
begin
  for var sDeclaration in [
      'procedure Export;',
      'function Export: Boolean; stdcall;',
      'var Export: Integer;',
      'var Other, Export: Integer;',
      'var Export, Other: Integer;',
      'const Export = 1;',
      'const Export: Integer = 1;',
      'type Export = Integer;',
      'type TB = class procedure Export; end;',
      'type TB = class Export: Integer; end;',
      'type TB = class property Export: Integer read F; end;' ] do
  begin
    // Another declaration beside it: a unit that seems to declare nothing is never reported
    var sUnitB      := 'unit UnitB;' + CRLF + 'interface' + CRLF + 'procedure NotCalled;' + CRLF + sDeclaration + CRLF + 'implementation' + CRLF + 'end.';
    Assert.AreEqual( '', Analyse( Format( cUnitA, [ 'Export' ] ), [ 'UnitB', sUnitB ], '', aItems ), sDeclaration );
    Assert.AreEqual( 'UnitB', Analyse( Format( cUnitA, [ 'Elsewhere' ] ), [ 'UnitB', sUnitB ], '', aItems ), 'control: ' + sDeclaration );
  end;
  // "export", "external" and "far" after a heading are directives
  var sDirectives   := 'unit UnitB;' + CRLF + 'interface' + CRLF + 'procedure Run; far; export;' + CRLF +
    'procedure Load; external ''x.dll'' name ''y'';' + CRLF + 'implementation' + CRLF + 'end.';
  Assert.AreEqual( 'UnitB', Analyse( Format( cUnitA, [ 'Export' ] ), [ 'UnitB', sDirectives ], '', aItems ), 'a directive declares nothing' );
end;

procedure TTestUnusedUnitCore.TestTheUnitsOwnFormDoesNotKeepIt;
begin
  for var sDirective in [ '{$R *.dfm}', '{$R *.DFM}', '{$R   *.dfm }', '(*$R *.dfm*)', '{$RESOURCE *.dfm}' ] do
  begin
    var sUnitC      := 'unit UnitC;' + CRLF + 'interface' + CRLF + 'type' + CRLF + '  TFormC = class( TForm )' + CRLF + '  end;' + CRLF +
      'implementation' + CRLF + sDirective + CRLF + 'end.';
    Assert.AreEqual( 'UnitC', AnalyseWithUnitC( sUnitC, 'X := 1;' ), sDirective );
    Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'TFormC.Create( nil );' ), 'used: ' + sDirective );
  end;
  for var sDirective in [ '{$R Other.dfm}', '{$R *.res}', '{$R *.dfm *.rc}', '{$R UnitC.dfm}' ] do
  begin
    var sUnitC      := 'unit UnitC;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + sDirective + CRLF + 'end.';
    Assert.AreEqual( '', AnalyseWithUnitC( sUnitC, 'X := 1;' ), sDirective );
  end;
end;

procedure TTestUnusedUnitCore.TestEveryChosenNameIsAddedOnce;
begin
  var oListed       := TStringList.Create;
  try
    oListed.Add( 'Windows' );
    Assert.AreEqual( 'Foo,Bar', string.Join( ',', NamesNotListed( [ 'Foo', 'WINDOWS', 'Bar', 'foo' ], oListed ) ) );
    Assert.AreEqual( 0, Integer( Length( NamesNotListed( [ 'windows' ], oListed ) ) ) );
    Assert.AreEqual( 0, Integer( Length( NamesNotListed( nil, oListed ) ) ) );
  finally
    oListed.Free;
  end;
end;

procedure TTestUnusedUnitCore.TestNameInADirectiveConditionKeepsItsUnit;
begin
  for var sDirective in [ '{$IF Declared( BRoutine )}', '{$IF CompilerVersion > 99}{$ELSEIF Declared( UnitB.BRoutine )}',
      '(*$IF SizeOf( TBWidget ) > 4*)', '{$if declared( &BRoutine )}' ] do
    Assert.AreEqual( '', UnusedNames( 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses UnitB;' + CRLF + 'implementation' + CRLF +
        sDirective + CRLF + 'const HasIt = True;' + CRLF + '{$ENDIF}' + CRLF + 'end.' ), sDirective );
  Assert.AreEqual( 'UnitB', UnusedNames( 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses UnitB;' + CRLF + 'implementation' + CRLF +
      '{$IF Defined( BRoutine )}' + CRLF + '{$ENDIF}' + CRLF + 'end.' ), 'a symbol of that name is not the routine' );
end;

/// <summary>Analyses a unit whose form links to <c>dmMain.dsOrders</c>, with a data module unit that declares neither name.</summary>
/// <param name="AModuleForm">The data module's form text.</param>
/// <param name="AReadable">Whether that form can be read.</param>
/// <returns>The reported unit names, comma-separated.</returns>
function UnusedWithModule( const AModuleForm: string; AReadable: Boolean ): string;
begin
  Result            := '';
  var oAnalyzer     := TUnitAnalyzer.Create;
  try
    oAnalyzer.OnResolveUnit :=
      function( const UnitName: string; out Source: string ): Boolean
      begin
        Source      := 'unit MainData;' + CRLF + 'interface' + CRLF + 'type TdmMain = class( TdmBase ) end;' + CRLF +
          'implementation' + CRLF + '{$R *.dfm}' + CRLF + 'end.';
        Result      := True;
      end;
    oAnalyzer.OnResolveForm :=
      function( const UnitName: string; out FormText: string ): Boolean
      begin
        FormText    := AModuleForm;
        Result      := AReadable;
      end;
    var aItems: TArray<TUnusedUnitInfo>;
    Assert.IsTrue( oAnalyzer.AnalyseSource( 'C:\p\OrderForm.pas', 'unit OrderForm;' + CRLF + 'interface' + CRLF +
        'type TfrmOrder = class( TForm ) end;' + CRLF + 'implementation' + CRLF + 'uses MainData;' + CRLF + '{$R *.dfm}' + CRLF + 'end.',
        'object frmOrder: TfrmOrder' + CRLF + '  DataSource = dmMain.dsOrders' + CRLF + 'end', aItems ) );
    for var rItem in aItems do
      Result        := Result + rItem.UnusedUnit;
  finally
    oAnalyzer.Free;
  end;
end;

procedure TTestUnusedUnitCore.TestModuleNamedOnlyByAFormKeepsItsUnit;
begin
  Assert.AreEqual( '', UnusedWithModule( 'inherited dmMain: TdmMain' + CRLF + 'end', True ), 'the form names dmMain' );
  Assert.AreEqual( 'MainData', UnusedWithModule( 'inherited dmOther: TdmMain' + CRLF + 'end', True ), 'control: it does not name dmOther' );
  Assert.AreEqual( 'MainData', UnusedWithModule( '', True ), 'control: a unit without a form' );
end;

procedure TTestUnusedUnitCore.TestUnreadableModuleKeepsItsUnit;
begin
  Assert.AreEqual( '', UnusedWithModule( '', False ) );
end;

procedure TTestUnusedUnitCore.TestEscapedUsesEntryIsFound;
begin
  Assert.AreEqual( 'UnitB', UnusedNames( 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses &UnitB;' + CRLF + 'implementation' + CRLF + 'end.' ) );
end;

/// <summary>Analyses a unit that uses UnitB and calls <c>Wanted</c> when asked to.</summary>
/// <param name="AInterface">What stands in the interface of UnitB.</param>
/// <param name="ATail">What stands between its <c>implementation</c> and <c>end.</c></param>
/// <param name="ACall">Whether the analysed unit calls <c>Wanted</c>.</param>
/// <returns>The reported unit names, comma-separated.</returns>
function UnusedWithInterface( const AInterface, ATail: string; ACall: Boolean ): string;
begin
  var sCall         := '';
  if ACall then
    sCall           := 'procedure Local; begin Wanted; end;' + CRLF;
  var aItems: TArray<TUnusedUnitInfo>;
  Result            := Analyse( 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses UnitB;' + CRLF + 'implementation' + CRLF + sCall + 'end.',
    [ 'UnitB', 'unit UnitB;' + CRLF + 'interface' + CRLF + AInterface + CRLF + 'implementation' + CRLF + ATail + CRLF + 'end.' ], '', aItems );
end;

procedure TTestUnusedUnitCore.TestBracketOpenedInEachBranchKeepsItsUnit;
begin
  for var sSplit in [
    '{$IFDEF UNICODE} procedure P( const S: string; {$ELSE} procedure P( const S: AnsiString; {$ENDIF} I: Integer );',
      'const cList: array[ 0..1 ] of Byte = {$IFDEF X} ( 1, {$ELSE} ( 2, {$ENDIF} 3 );',
      'type TKind = {$IFDEF X} ( kOne, {$ELSE} ( kTwo, {$ENDIF} kThree );',
      'type TFoo = class {$IFDEF X} ( TBase, {$ELSE} ( TObject, {$ENDIF} IFoo ) end;' ] do
  begin
    Assert.AreEqual( '', UnusedWithInterface( sSplit + CRLF + 'procedure Wanted;', '', True ), 'Wanted is called, after ' + sSplit );
    Assert.AreEqual( '', UnusedWithInterface( sSplit, 'initialization' + CRLF + '  RegisterThings;', False ), 'start-up code, after ' + sSplit );
  end;

  // Closed in each branch, or in two blocks: the value after the first ")" is missed
  for var sClosed in [ '{$IFDEF X} ); {$ELSE} , kThree ); {$ENDIF}', '{$IFDEF X} ); {$ENDIF} {$IFNDEF X} , kThree ); {$ENDIF}' ] do
    Assert.AreEqual( '', AnalyseWithUnitC( 'unit UnitC;' + CRLF + 'interface' + CRLF + 'type TKind = ( kOne, kTwo ' + sClosed + CRLF +
        'implementation' + CRLF + 'end.', 'Go( kThree );' ), sClosed );
end;

procedure TTestUnusedUnitCore.TestSurplusBracketClosedLaterKeepsItsUnit;
begin
  Assert.AreEqual( '', UnusedWithInterface( '{$IFDEF X} procedure P( const S: string; {$ELSE} procedure P( const S: AnsiString; {$ENDIF} I: Integer );' +
      CRLF + 'procedure Wanted;' + CRLF + 'procedure Q( A: Integer {$IFDEF X}; B: Integer ) {$ELSE} ) {$ENDIF};', '', True ) );
end;

procedure TTestUnusedUnitCore.TestUnfinishedUnitIsKept;
begin
  for var sOpen in [ 'procedure P( A: Integer', 'type TFoo = class procedure Run;', 'type TList<T', 'const cTen =' ] do
    Assert.AreEqual( '', UnusedWithInterface( sOpen, '', False ), sOpen );
end;

procedure TTestUnusedUnitCore.TestBranchesWithWholeBracketsAreStillReported;
begin
  for var sWhole in [
    '{$IFDEF X} procedure P( const S: string ); {$ELSE} procedure P( const S: AnsiString ); {$ENDIF}',
      'procedure P( {$IFDEF X} const S: string {$ELSE} const S: AnsiString {$ENDIF} );',
      'procedure P( A: Integer {$IFDEF X}; B: Integer ) {$ELSE} ) {$ENDIF};',
      'procedure P {$IFDEF X} ( A: Integer {$ENDIF} {$IFDEF X} ) {$ENDIF};',
      'const cList: array[ 0..1 ] of Byte = ( {$IFDEF X} ( 1 ), {$ELSE} ( 2 ), {$ENDIF} 3 );',
      'type TFoo = class {$IFDEF X} ( TBase ) {$ELSE} ( TObject ) {$ENDIF} end;',
      'type TFoo = class sealed( TBase );', 'type TFoo = class abstract( TBase ) procedure Run; end;',
      'var Rows: array[ 0..3 ] of record A, B: Integer; end;' ] do
    Assert.AreEqual( 'UnitB', UnusedWithInterface( sWhole, '', False ), sWhole );
end;

procedure TTestUnusedUnitCore.TestExportsClauseKeepsItsUnit;
begin
  Assert.AreEqual( '', UnusedWithInterface( 'procedure Go; stdcall;', 'procedure Go; begin end;' + CRLF + 'exports Go;', False ), 'implementation' );
  Assert.AreEqual( '', UnusedWithInterface( 'procedure Go; stdcall;' + CRLF + 'exports Go;', 'procedure Go; begin end;', False ), 'interface' );
  Assert.AreEqual( 'UnitB', UnusedWithInterface( 'procedure Go; stdcall; export;', 'procedure Go; begin end;', False ),
    'control: the old directive "export" exports nothing' );
end;

const
  /// <summary>A unit that registers something as the program starts, and offers a routine.</summary>
  RegistersSource   = 'unit Registers;' + CRLF + 'interface' + CRLF + 'procedure RegisterMore;' + CRLF + 'implementation' + CRLF +
    'procedure RegisterMore; begin end;' + CRLF + 'initialization' + CRLF + '  RegisterMore;' + CRLF + 'end.';

/// <summary>Analyses a unit that uses Formats and names nothing of it.</summary>
/// <param name="AFormatsUses">The implementation uses clause of Formats, and what follows it.</param>
/// <param name="AOwnUses">What the analysed unit uses besides, with a comma in front.</param>
/// <returns>The reported unit names, comma-separated.</returns>
function UnusedWithFormats( const AFormatsUses: string; const AOwnUses: string = '' ): string;
begin
  var aItems: TArray<TUnusedUnitInfo>;
  Result            := Analyse( 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses Formats' + AOwnUses + ';' + CRLF + 'implementation' + CRLF + 'end.',
    [ 'Formats', 'unit Formats;' + CRLF + 'interface' + CRLF + 'const FORMATS_VERSION = 1;' + CRLF + 'implementation' + CRLF +
    AFormatsUses + CRLF + 'end.', 'Registers', RegistersSource,
      'Second', 'unit Second;' + CRLF + 'interface' + CRLF + 'uses Formats, Registers;' + CRLF + 'const cSecond = 2;' + CRLF +
      'implementation' + CRLF + 'end.' ], '', aItems );
end;

procedure TTestUnusedUnitCore.TestUnitThatBringsInStartUpCodeIsKept;
begin
  Assert.AreEqual( '', UnusedWithFormats( 'uses Registers;' ), 'directly' );
  Assert.AreEqual( '', UnusedWithFormats( 'uses Second;' ), 'through a second unit, which uses the first one again' );
  Assert.AreEqual( '', UnusedWithFormats( 'uses {$IFDEF X} Registers, {$ENDIF} System.SysUtils;' ), 'in some builds' );
  Assert.AreEqual( '', UnusedWithFormats( 'uses Vcl.Imaging.jpeg;' ), 'an image format' );
  Assert.AreEqual( '', UnusedWithFormats( 'uses pngimage;' ), 'an image format without its scope' );
  Assert.AreEqual( '', UnusedWithFormats( 'uses FireDAC.Phys.SQLite;' ), 'a database driver' );
end;

procedure TTestUnusedUnitCore.TestStartUpCodeAUnitUsesItselfDoesNotKeepIt;
begin
  Assert.AreEqual( 'Formats', UnusedWithFormats( 'uses Registers; procedure Go; begin RegisterMore; end;' ), 'Formats calls it' );
  Assert.AreEqual( 'Formats', UnusedWithFormats( 'uses Registers;', ', Registers' ), 'the analysed unit names Registers too' );
  Assert.AreEqual( 'Formats', UnusedWithFormats( 'uses System.SysUtils, Vcl.Graphics, Unknown;' ),
    'units that are not on the search path say nothing: nearly every unit has some' );
end;

procedure TTestUnusedUnitCore.TestMemberNameIsNoUseOfStartUpCode;
const
  cUnit             = 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses Bring;' + CRLF + 'implementation' + CRLF + 'end.';
  cReg              = 'unit Reg;' + CRLF + 'interface' + CRLF + 'type TReg = class Rows: array[ 0..3 ] of record A: Byte; B: Byte; end; ' +
    'Name: string; Mode: ( rmOne, rmTwo ); constructor Create; end;' + CRLF +
    'implementation' + CRLF + 'initialization' + CRLF + '  Go;' + CRLF + 'end.';
  cBring            = 'unit Bring;' + CRLF + 'interface' + CRLF + 'procedure Own;' + CRLF + 'implementation' + CRLF + 'uses Reg;' + CRLF +
    'procedure Own; begin %s end;' + CRLF + 'end.';
begin
  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( '', Analyse( cUnit, [ 'Reg', cReg, 'Bring', Format( cBring, [ 'TObject.Create; Name;' ] ) ], '', aItems ), 'members only' );
  Assert.AreEqual( 'Bring', Analyse( cUnit, [ 'Reg', cReg, 'Bring', Format( cBring, [ 'TReg.Create;' ] ) ], '', aItems ),
    'control: Bring uses the class itself' );
  Assert.AreEqual( 'Bring', Analyse( cUnit, [ 'Reg', cReg, 'Bring', Format( cBring, [ 'Go( rmTwo );' ] ) ], '', aItems ),
    'control: a value of a field''s own enumeration needs no class in front' );
end;

procedure TTestUnusedUnitCore.TestCircleDoesNotKeepAnUnusedUnit;
begin
  var aItems: TArray<TUnusedUnitInfo>;
  Assert.AreEqual( 'Back', Analyse( 'unit UnitA;' + CRLF + 'interface' + CRLF + 'uses Back;' + CRLF + 'implementation' + CRLF + 'initialization' + CRLF +
      '  Go;' + CRLF + 'end.', [ 'UnitA', 'unit UnitA;' + CRLF + 'interface' + CRLF + 'implementation' + CRLF + 'initialization' + CRLF + '  Go;' + CRLF +
      'end.', 'Back', 'unit Back;' + CRLF + 'interface' + CRLF + 'const cBack = 1;' + CRLF + 'implementation' + CRLF + 'uses UnitA;' + CRLF + 'end.' ],
      '', aItems ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestUnusedUnitCore );

end.

