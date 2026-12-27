{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestUseUnitCoreDUnitX;

/// <summary>Tests UseUnitCore: the uses-clause edits of Find/Use Unit, and its filter.</summary>

interface

uses
  DUnitX.TestFramework, UsesClauseManagerCore, UseUnitCore;

type
  /// <summary>Plans edits on a small unit and compares the text they give.</summary>
  [ TestFixture ]
  TTestUseUnitCore = class( TObject )
  private
    /// <summary>The interface's uses clause.</summary>
    FInterface: string;
    /// <summary>The implementation's uses clause.</summary>
    FImplementation: string;
    /// <summary>The one-unit-a-line option of the next plan.</summary>
    FEveryUnitOnSingleLine: Boolean;
    /// <summary>The project's unit scope names.</summary>
    FScopeNames: TArray<string>;
    /// <summary>The names of the units the project has.</summary>
    FKnownUnits: TArray<string>;
    /// <summary>The text the last plan was made for.</summary>
    FSource: UTF8String;
    /// <summary>The last plan's edits.</summary>
    FEdits: TArray<TUsesEdit>;
    /// <summary>The last plan's outcome.</summary>
    FOutcome: TUseUnitOutcome;
    /// <summary>The last plan's message.</summary>
    FMessage: string;
    /// <summary>Builds the unit and plans adding units to it.</summary>
    /// <param name="ANames">The units.</param>
    /// <param name="AToImplementation">The target section.</param>
    /// <param name="AAllowMove">The move option.</param>
    procedure Plan( const ANames: TArray<string>; AToImplementation, AAllowMove: Boolean );
    /// <summary>Checks the last plan.</summary>
    /// <param name="AOutcome">The outcome expected.</param>
    /// <param name="AText">The whole text expected after the edits; '' when there must be none.</param>
    procedure Expect( AOutcome: TUseUnitOutcome; const AText: string );
    /// <summary>Checks that the last plan was refused without edits.</summary>
    /// <param name="AWhy">Text the message must hold.</param>
    procedure ExpectRefusal( const AWhy: string );
    /// <summary>Moves every non-empty subset of four units from one clause to the other and checks both clauses.</summary>
    /// <param name="AToImplementation">The target section.</param>
    procedure MoveEverySubset( AToImplementation: Boolean );
  public
    /// <summary>Sets the plain unit: interface uses A, no implementation uses.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Empties the fields, which the leak check would count against the test.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Units go before the clause's ";", wrapped or one to a line as asked; a wrong text here corrupts the user's
    /// source.</summary>
    [ Test ]
    procedure TestAppendsToAnExistingClause;
    /// <summary>A section without a uses clause gets one after its keyword, in each section.</summary>
    [ Test ]
    procedure TestAddsANewClause;
    /// <summary>Every set of units of a four-unit clause can be moved, whatever their positions: the clause keeps exactly the
    /// others.  The last two units used to leave a stray comma.</summary>
    [ Test ]
    procedure TestMovesEveryPositionToTheImplementation;
    /// <summary>The same in the other direction, where the removal comes after the insertion and its positions are mapped
    /// back.</summary>
    [ Test ]
    procedure TestMovesEveryPositionToTheInterface;
    /// <summary>Pins the text of the reported failure: "A, B, C" losing B and C must become "A;", which compiles.</summary>
    [ Test ]
    procedure TestMovingTheLastTwoLeavesNoStrayComma;
    /// <summary>A unit the interface uses serves the implementation too: without the move option nothing changes.</summary>
    [ Test ]
    procedure TestUnitStaysWhereItIsWithoutTheMoveOption;
    /// <summary>The same unit chosen from two folders is written once: twice does not compile.</summary>
    [ Test ]
    procedure TestUnitChosenTwiceIsAddedOnce;
    /// <summary>A clause whose "uses" or ";" depends on a directive must not be edited: the added text would be missing, or a
    /// second clause, under the other condition.</summary>
    [ Test ]
    procedure TestRefusesAConditionalClause;
    /// <summary>A unit named in an excluded branch is used under the other condition: adding it again gives a duplicate
    /// there.</summary>
    [ Test ]
    procedure TestRefusesAUnitInAnExcludedBranch;
    /// <summary>Taking a unit out from under a condition that holds now would change the clause under the other one.</summary>
    [ Test ]
    procedure TestRefusesToMoveAConditionalUnit;
    /// <summary>Positions in an include file are not positions in the unit, and a missing include file hides units: both must
    /// be refused, not written into the unit.</summary>
    [ Test ]
    procedure TestRefusesIncludeFiles;
    /// <summary>A branch the parser's symbols leave out may hold the unit in the other clause: added to this one, it is used
    /// twice there, which does not compile.</summary>
    [ Test ]
    procedure TestRefusesAUnitTheOtherClauseListsInAnotherBuild;
    /// <summary>An include file in a branch that is left out is not even opened, and may hold a whole clause or the unit
    /// itself.  One before a "uses" that is there can hold neither, and is everyday code.</summary>
    [ Test ]
    procedure TestRefusesAnIncludeFileInAnExcludedBranch;
    /// <summary>A project lists resource scripts and text files too.  Use Unit wrote their names into the uses clause, which
    /// then did not compile.</summary>
    [ Test ]
    procedure TestOnlyUnitsCanBeUsed;
    /// <summary>The folder filter finds the files of its folder, a drive's root included, and not those of a folder whose name
    /// only starts the same.  A root got a second backslash, which no file name has.</summary>
    [ Test ]
    procedure TestFolderPrefixCoversExactlyItsFolder;
    /// <summary>The unit being edited and the project's own name are told apart from a unit that is used already: "already
    /// used" was said of all three.</summary>
    [ Test ]
    procedure TestUnitThatCannotBeUsedSaysWhy;
    /// <summary>A chosen unit that was left out is named whatever became of the others: with units added beside it, it used to
    /// be dropped without a word.</summary>
    [ Test ]
    procedure TestLeftOutUnitsAreReportedForEveryOutcome;
    /// <summary>Without a ";" there is no safe place to add a unit.</summary>
    [ Test ]
    procedure TestRefusesAClauseWithoutAnEnd;
    /// <summary>Directives outside the clauses are everyday code: they must not stop an edit.</summary>
    [ Test ]
    procedure TestDirectivesElsewhereDoNotRefuse;
    /// <summary>"?" is exactly one character and "*" any run, also when the first place "*" could stop leads nowhere.</summary>
    [ Test ]
    procedure TestWildcardMatching;
    /// <summary>What the filter box promises: text anywhere, "." for the end of the name, "?" at the end for the last
    /// character.</summary>
    [ Test ]
    procedure TestFilterParts;
    /// <summary>Added line breaks are those of the text: a CR LF in a buffer of line feeds gave the file mixed line ends.</summary>
    [ Test ]
    procedure TestLineBreaksAreThoseOfTheText;
    /// <summary>Over every layout of the two clauses: a unit added, and one moved, leaves a text that reads again as exactly the
    /// wanted units, with every other token, comment and directive it had.</summary>
    [ Test ]
    procedure TestEveryLayoutKeepsTheUnitReadable;
    /// <summary>Over conditions round every one and every two parts of a unit: a unit added, and one moved, is right under
    /// every definition of their symbols, not only under those the parser assumes.  Eight tests, not one, so that they
    /// can run side by side.</summary>
    /// <param name="ACase">Bit 0: into the implementation; bit 1: the unit is moved, not added; bit 2: the parser knows X.</param>
    [ Test ]
    [ NamedTestCase( 'Case0', '0' ) ]
    [ NamedTestCase( 'Case1', '1' ) ]
    [ NamedTestCase( 'Case2', '2' ) ]
    [ NamedTestCase( 'Case3', '3' ) ]
    [ NamedTestCase( 'Case4', '4' ) ]
    [ NamedTestCase( 'Case5', '5' ) ]
    [ NamedTestCase( 'Case6', '6' ) ]
    [ NamedTestCase( 'Case7', '7' ) ]
    procedure TestEditsAreRightUnderEveryCondition( const ACase: Integer );
    /// <summary>Proves the form's kind is read from its class however the declaration is written ( spacing, case, a unit
    /// name before the ancestor ), and only from the class of that form.</summary>
    [ Test ]
    procedure TestFormResourceTypeOf;
    /// <summary>Proves a moved unit keeps its "in" path in both directions, alone in the clause and among others: without it the
    /// compiler may not find the unit.</summary>
    [ Test ]
    procedure TestAMovedUnitKeepsItsPath;
    /// <summary>A unit moved to the implementation goes before the units there, and a new one after them: last in the clause, a
    /// moved unit would win every name it shares with one of them.</summary>
    [ Test ]
    procedure TestAUnitMovedDownGoesFirst;
    /// <summary>The first added unit and those after it are wrapped by one rule: the later ones ran over the right margin.</summary>
    [ Test ]
    procedure TestNoAddedUnitRunsOverTheRightMargin;
    /// <summary>Proves a unit added in the same edit as one moved to the front of the clause's line still wraps at the margin.</summary>
    [ Test ]
    procedure TestMovedAndAddedTogetherStayInTheMargin;
    /// <summary>A clause may name a unit without its scope: <c>Bar</c> for <c>Foo.Bar</c>.  Adding the full name lists the unit
    /// twice, which does not compile.  A project's own unit of the short name is another unit.</summary>
    [ Test ]
    procedure TestAUnitListedWithoutItsScopeIsFound;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, DelphiDesignerParser, UsesClauseShapes;

const
  Heading           = 'unit U;'#13#10'interface'#13#10;
  Middle            = #13#10'implementation';
  Tail              = #13#10'end.'#13#10;

  { TTestUseUnitCore }

procedure TTestUseUnitCore.Setup;
begin
  FInterface        := 'uses A;';
  FImplementation   := '';
  FEveryUnitOnSingleLine := False;
  FScopeNames       := nil;
  FKnownUnits       := nil;
end;

procedure TTestUseUnitCore.TearDown;
begin
  FScopeNames       := nil; // kept to the next test, they would count as this one's leak
  FKnownUnits       := nil;
  FInterface        := '';
  FImplementation   := '';
  FSource           := '';
  FEdits            := nil;
  FMessage          := '';
end;

procedure TTestUseUnitCore.Plan( const ANames: TArray<string>; AToImplementation, AAllowMove: Boolean );
begin
  FSource           := UTF8Encode( Heading + FInterface + Middle + FImplementation + Tail );
  var oParser       := TDesignerParser.Create( 'C:\NoSuchFolder\U.pas', FSource );
  try
    oParser.ParseUsesOnly;
    Assert.IsFalse( oParser.ParseError, 'the source must parse' );
    var rRequest    := Default( TUseUnitRequest );
    rRequest.UnitNames := ANames;
    rRequest.ToImplementation := AToImplementation;
    rRequest.AllowMoveFromInterface := AAllowMove;
    rRequest.EveryUnitOnSingleLine := FEveryUnitOnSingleLine;
    rRequest.RightMargin := 80;
    rRequest.ScopeNames := FScopeNames;
    rRequest.KnownUnits := FKnownUnits;
    FOutcome        := PlanUseUnits( oParser, rRequest, FEdits, FMessage );
  finally
    oParser.Free;
  end;
end;

procedure TTestUseUnitCore.Expect( AOutcome: TUseUnitOutcome; const AText: string );
begin
  Assert.AreEqual( Ord( AOutcome ), Ord( FOutcome ), FMessage );
  if AText = '' then
    Assert.AreEqual( 0, Integer( Length( FEdits ) ), 'no edits' )
  else
    Assert.AreEqual( AText, UTF8ToString( TUsesClauseRefactorer.ApplyEdits( FSource, FEdits ) ) );
end;

procedure TTestUseUnitCore.ExpectRefusal( const AWhy: string );
begin
  Expect( uoRefused, '' );
  Assert.Contains( FMessage, AWhy );
end;

procedure TTestUseUnitCore.MoveEverySubset( AToImplementation: Boolean );
const
  UNITS: array[ 0..3 ] of string = ( 'A', 'Foo.B', 'C', 'D' );
  CLAUSES: array[ 0..1 ] of string = ( 'uses A, Foo.B, C, D;', 'uses'#13#10'  A, Foo.B,'#13#10'  C,'#13#10'  D;' );
begin
  for var sClause in CLAUSES do
    for var iSet := 1 to 15 do
    begin
      var aMoved    : TArray<string> := nil;
      var sStays    := '';
      for var I := 0 to 3 do
        if ( iSet and ( 1 shl I ) ) <> 0 then
          aMoved    := aMoved + [ UNITS[ I ] ]
        else
          sStays    := sStays + UNITS[ I ] + ',';
      if AToImplementation then
      begin
        FInterface  := sClause;
        FImplementation := #13#10'uses Z;';
      end
      else
      begin
        FInterface  := 'uses Z;';
        FImplementation := #13#10 + sClause;
      end;
      Plan( aMoved, AToImplementation, True );
      var sWhat     := Format( 'set %d of %s', [ iSet, sClause ] );
      Assert.AreEqual( Ord( uoPlanned ), Ord( FOutcome ), sWhat + ': ' + FMessage );
      var sResult   := UTF8ToString( TUsesClauseRefactorer.ApplyEdits( FSource, FEdits ) );

      // Compared as text, not through the parser, which reads over a stray comma
      var sFlat     := sResult.Replace( #13, '' ).Replace( #10, '' ).Replace( ' ', '' );
      var sFrom     := '';
      if sStays <> '' then
        sFrom       := 'uses' + sStays.TrimRight( [ ',' ] ) + ';';
      var sTo       := 'usesZ,' + string.Join( ',', aMoved ) + ';';
      if AToImplementation then
        sTo         := 'uses' + string.Join( ',', aMoved ) + ',Z;';
      if AToImplementation then
        Assert.AreEqual( 'unitU;interface' + sFrom + 'implementation' + sTo + 'end.', sFlat, sWhat )
      else
        Assert.AreEqual( 'unitU;interface' + sTo + 'implementation' + sFrom + 'end.', sFlat, sWhat );
    end;
end;

procedure TTestUseUnitCore.TestAppendsToAnExistingClause;
begin
  Plan( [ 'B', 'C' ], False, True );
  Expect( uoPlanned, Heading + 'uses A, B, C;' + Middle + Tail );
  FEveryUnitOnSingleLine := True;
  Plan( [ 'B', 'C' ], False, True );
  Expect( uoPlanned, Heading + 'uses A,'#13#10'  B,'#13#10'  C;' + Middle + Tail );
end;

procedure TTestUseUnitCore.TestAddsANewClause;
begin
  Plan( [ 'B', 'C' ], True, True );
  Expect( uoPlanned, Heading + 'uses A;' + Middle + #13#10#13#10'uses'#13#10'  B, C;' + Tail );
  FInterface        := '';
  Plan( [ 'B' ], False, True );
  Expect( uoPlanned, 'unit U;'#13#10'interface'#13#10#13#10'uses'#13#10'  B;'#13#10 + Middle + Tail );
end;

procedure TTestUseUnitCore.TestMovesEveryPositionToTheImplementation;
begin
  MoveEverySubset( True );
end;

procedure TTestUseUnitCore.TestMovesEveryPositionToTheInterface;
begin
  MoveEverySubset( False );
end;

procedure TTestUseUnitCore.TestMovingTheLastTwoLeavesNoStrayComma;
begin
  FInterface        := 'uses A, B, C;';
  Plan( [ 'B', 'C' ], True, True );
  Expect( uoPlanned, Heading + 'uses A;' + Middle + #13#10#13#10'uses'#13#10'  B, C;' + Tail );
end;

procedure TTestUseUnitCore.TestUnitStaysWhereItIsWithoutTheMoveOption;
begin
  Plan( [ 'A' ], True, False );
  Expect( uoNothingToAdd, '' );
  Plan( [ 'A', 'a' ], False, True );
  Expect( uoNothingToAdd, '' );
end;

procedure TTestUseUnitCore.TestUnitChosenTwiceIsAddedOnce;
begin
  Plan( [ 'B', 'b' ], False, True );
  Expect( uoPlanned, Heading + 'uses A, B;' + Middle + Tail );
end;

procedure TTestUseUnitCore.TestRefusesAConditionalClause;
begin
  FInterface        := '{$IFDEF X}uses A;{$ENDIF}';
  Plan( [ 'B' ], False, True );
  ExpectRefusal( 'compiler directive' );
  FInterface        := '{$IFNDEF X}uses A;{$ENDIF}';
  Plan( [ 'B' ], False, True );
  ExpectRefusal( 'compiler directive' );
  FInterface        := 'uses A{$IFDEF X}, C;{$ELSE};{$ENDIF}';
  Plan( [ 'B' ], False, True );
  ExpectRefusal( 'compiler directive' );
end;

procedure TTestUseUnitCore.TestRefusesAUnitInAnExcludedBranch;
begin
  FInterface        := 'uses A{$IFDEF X}, Foo.B{$ENDIF}, C;';
  Plan( [ 'foo.b' ], False, True );
  ExpectRefusal( 'conditional block' );
  Plan( [ 'Foo.B' ], True, True );
  ExpectRefusal( 'conditional block' );
  Plan( [ 'D' ], False, True );
  Expect( uoPlanned, Heading + 'uses A{$IFDEF X}, Foo.B{$ENDIF}, C, D;' + Middle + Tail );
end;

procedure TTestUseUnitCore.TestRefusesToMoveAConditionalUnit;
begin
  FInterface        := 'uses A{$IFNDEF X}, B{$ENDIF}, C;';
  Plan( [ 'B' ], True, True );
  ExpectRefusal( 'B sits inside a conditional block' );
end;

procedure TTestUseUnitCore.TestRefusesIncludeFiles;
begin
  var sFile         := TPath.Combine( TPath.GetTempPath, 'DDevExtUseUnit_' + TGUID.NewGuid.ToString.Trim( [ '{', '}' ] ) + '.inc' );
  TFile.WriteAllText( sFile, 'uses A, B;' );
  try
    FInterface      := '{$I ''' + sFile + '''}';
    Plan( [ 'C' ], False, True );
    ExpectRefusal( 'include file' );
    Plan( [ 'A' ], True, True );
    ExpectRefusal( 'include file' );
  finally
    TFile.Delete( sFile );
  end;
  FInterface        := 'uses A {$I NoSuchFile_DDevExt.inc};';
  Plan( [ 'C' ], False, True );
  ExpectRefusal( 'was not found' );
end;

procedure TTestUseUnitCore.TestRefusesAUnitTheOtherClauseListsInAnotherBuild;
const
  CLAUSES: array[ 0..2 ] of string = ( '{$IFDEF CPUX86}{$DEFINE A}{$ELSE}{$DEFINE A}{$ENDIF}{$IFDEF A} uses A; {$ELSE} uses Foo; {$ENDIF}',
    '{$DEFINE A} uses A {$IFDEF A}; {$ELSE}, Foo; {$ENDIF}', '{$IFDEF X} uses Foo; {$ENDIF}' );
begin
  for var sClause in CLAUSES do
  begin
    FInterface      := sClause;
    FImplementation := #13#10'uses B;';
    Plan( [ 'Foo' ], True, True );
    ExpectRefusal( 'conditional block' );
    FInterface      := 'uses B;';
    FImplementation := #13#10 + sClause;
    Plan( [ 'Foo' ], False, True );
    ExpectRefusal( 'conditional block' );
  end;
end;

procedure TTestUseUnitCore.TestRefusesAnIncludeFileInAnExcludedBranch;
const
  CLAUSES: array[ 0..3 ] of string = ( '{$IFDEF X} {$I ImplUses.inc} {$ENDIF}', 'uses A, {$IFDEF X}{$I More.inc}{$ENDIF} B;',
    'uses A {$IFDEF X}{$I More.inc}{$ENDIF};', '{$IFDEF X} {$I ImplUses.inc} {$ELSE} const cOne = 1; {$ENDIF}' );
begin
  for var sClause in CLAUSES do
    for var bImplementation := False to True do
    begin
      FInterface    := sClause;
      FImplementation := #13#10'uses C;';
      Plan( [ 'Foo' ], bImplementation, True );
      ExpectRefusal( 'include file' );
      FInterface    := 'uses C;';
      FImplementation := #13#10 + sClause;
      Plan( [ 'Foo' ], bImplementation, True );
      ExpectRefusal( 'include file' );
    end;
  FInterface        := '{$IFDEF X}{$I Symbols.inc}{$ENDIF}'#13#10'uses A;'#13#10'{$IFDEF X}{$I Types.inc}{$ENDIF}';
  FImplementation   := '';
  Plan( [ 'Foo' ], False, True );
  Expect( uoPlanned, Heading + FInterface.Replace( 'uses A;', 'uses A, Foo;' ) + Middle + Tail );
end;

procedure TTestUseUnitCore.TestOnlyUnitsCanBeUsed;
begin
  Assert.IsTrue( IsUnitFile( 'C:\p\Main.pas' ), '.pas' );
  Assert.IsTrue( IsUnitFile( 'Main.PAS' ), 'any case' );
  Assert.IsTrue( IsUnitFile( 'C:\p\Main.dcu' ), '.dcu' );
  for var sName in TArray<string>.Create( 'C:\p\Icons.rc', 'C:\p\ReadMe.txt', 'C:\p\Main.dfm', 'C:\p\App.dpr', 'Main', '' ) do
    Assert.IsFalse( IsUnitFile( sName ), sName );
end;

procedure TTestUseUnitCore.TestFolderPrefixCoversExactlyItsFolder;
begin
  for var sFile in TArray<string>.Create( 'D:\Main.pas', 'D:\Lib\Main.pas', '\\server\share\Main.pas' ) do
    Assert.IsTrue( sFile.StartsWith( FolderPrefix( ExtractFileDir( sFile ) ) ), sFile );
  Assert.IsFalse( 'D:\Library\Main.pas'.StartsWith( FolderPrefix( 'D:\Lib' ) ), 'another folder' );
  Assert.AreEqual( '', FolderPrefix( '' ), 'no folder' );
end;

procedure TTestUseUnitCore.TestLeftOutUnitsAreReportedForEveryOutcome;
const
  cLeftOut          = #13#10'Main is the unit being edited, and a unit cannot use itself.';
begin
  for var Outcome := Low( TUseUnitOutcome ) to High( TUseUnitOutcome ) do
    Assert.EndsWith( cLeftOut, UseUnitsReport( Outcome, 'Reason.', cLeftOut ), Format( 'outcome %d', [ Ord( Outcome ) ] ) );
  Assert.AreEqual( '', UseUnitsReport( uoPlanned, '', '' ), 'everything was planned: no box' );
  Assert.AreEqual( 'No changes were made: Reason.', UseUnitsReport( uoRefused, 'Reason.', '' ), 'refused' );
  Assert.AreEqual( 'Nothing to add: the chosen units are already used.', UseUnitsReport( uoNothingToAdd, '', '' ), 'nothing' );
end;

procedure TTestUseUnitCore.TestUnitThatCannotBeUsedSaysWhy;
begin
  Assert.Contains( UnusableUnitReason( 'main', 'Main', 'App' ), 'cannot use itself' );
  Assert.Contains( UnusableUnitReason( 'app', 'Main', 'App' ), 'name of the project' );
  Assert.AreEqual( '', UnusableUnitReason( 'Other', 'Main', 'App' ), 'usable' );
  Assert.AreEqual( '', UnusableUnitReason( 'Other', 'Main', '' ), 'no project' );
end;

procedure TTestUseUnitCore.TestRefusesAClauseWithoutAnEnd;
begin
  FInterface        := 'uses A';
  Plan( [ 'B' ], False, True );
  ExpectRefusal( 'has no ";"' );
end;

procedure TTestUseUnitCore.TestDirectivesElsewhereDoNotRefuse;
begin
  FInterface        := '{$R-}{$IFDEF X}const N = 1;{$ENDIF}'#13#10'uses A;';
  Plan( [ 'B' ], False, True );
  Expect( uoPlanned, Heading + FInterface.Replace( 'uses A;', 'uses A, B;' ) + Middle + Tail );
  FInterface        := 'uses A;'#13#10'{$IFDEF X}type B = Integer;{$ENDIF}';
  FImplementation   := '{$R *.res}'#13#10'uses C;{$IFDEF X}type D = Integer;{$ENDIF}';
  Plan( [ 'B' ], False, True );
  Expect( uoPlanned, Heading + FInterface.Replace( 'uses A;', 'uses A, B;' ) + Middle + FImplementation + Tail );
  Plan( [ 'D' ], True, True );
  Expect( uoPlanned, Heading + FInterface + Middle + FImplementation.Replace( 'uses C;', 'uses C, D;' ) + Tail );
end;

procedure TTestUseUnitCore.TestWildcardMatching;
begin
  Assert.IsTrue( MatchesWildcard( 'axcxb', 'a*?b' ), 'star then question mark' );
  Assert.IsTrue( MatchesWildcard( 'abcabd', 'a*abd' ), 'backtracking' );
  Assert.IsFalse( MatchesWildcard( 'abcxbd', 'a*abd' ), 'backtracking starts again right after the star' );
  Assert.IsTrue( MatchesWildcard( '', '**' ), 'stars match nothing' );
  Assert.IsFalse( MatchesWildcard( 'ab', 'a*?b' ), 'the question mark needs a character' );
  Assert.IsFalse( MatchesWildcard( 'abc', 'ab' ), 'a rest of the name' );
  Assert.IsFalse( MatchesWildcard( 'ab', 'abc' ), 'a rest of the pattern' );
end;

procedure TTestUseUnitCore.TestFilterParts;
begin
  Assert.IsTrue( MatchesFilterPart( 'frma', 'frm?' ), 'frm? finds frma' );
  Assert.IsFalse( MatchesFilterPart( 'frm', 'frm?' ), 'frm? needs one more character' );
  Assert.IsTrue( MatchesFilterPart( 'sysutils', 'utils' ), 'text anywhere' );
  Assert.IsTrue( MatchesFilterPart( 'sysutils', 'utils.' ), 'end of the name' );
  Assert.IsFalse( MatchesFilterPart( 'utilstest', 'utils.' ), 'not at the end' );
  Assert.IsTrue( MatchesFilterPart( 'sysutils', 'sy*ls.' ), 'wildcard up to the end' );
  Assert.IsFalse( MatchesFilterPart( 'sysutilsx', 'sy*ls.' ), 'wildcard, not at the end' );
  Assert.IsTrue( MatchesFilterPart( 'mysysutils', 's?su*' ), 'a pattern starts anywhere' );
  Assert.IsTrue( MatchesFilterPart( 'sysutils', 'utils.*' ), 'the end of the name before a star' );
end;

procedure TTestUseUnitCore.TestLineBreaksAreThoseOfTheText;
begin
  for var bEveryUnit := False to True do
    for var bImplementation := False to True do
    begin
      FSource       := 'unit U;'#10'interface'#10'uses A;'#10'implementation'#10'end.'#10;
      var oParser   := TDesignerParser.Create( 'C:\NoSuchFolder\U.pas', FSource );
      try
        oParser.ParseUsesOnly;
        var rRequest := Default( TUseUnitRequest );
        rRequest.UnitNames := [ 'B', 'C' ];
        rRequest.ToImplementation := bImplementation;
        rRequest.EveryUnitOnSingleLine := bEveryUnit;
        rRequest.RightMargin := 5;
        Assert.AreEqual( Ord( uoPlanned ), Ord( PlanUseUnits( oParser, rRequest, FEdits, FMessage ) ), FMessage );
      finally
        oParser.Free;
      end;
      var sResult   := UTF8ToString( TUsesClauseRefactorer.ApplyEdits( FSource, FEdits ) );
      Assert.Contains( sResult, 'B,'#10'  C;' );
      Assert.AreEqual( 0, sResult.CountChar( #13 ), 'no carriage return' );
    end;
end;

procedure TTestUseUnitCore.TestEditsAreRightUnderEveryCondition( const ACase: Integer );
begin
  var bTarget     := Odd( ACase );
  var bMoves      := Odd( ACase shr 1 );
  var bDefined    := Odd( ACase shr 2 ); // X, for the parser, which then does not see the second branches
  var sName       := 'New';
  if bMoves and bTarget then
    sName         := 'A'
  else if bMoves then
    sName         := 'C';
  // What the other branches list: units of no interest, or the one that is asked for
  var sInterfaceOther: string := 'E';
  var sImplementationOther: string := 'F';
  if bDefined then
  begin
    sInterfaceOther := sName;
    sImplementationOther := sName;
  end;
  var iPlanned    := 0;
  ForEachConditionalUnit( [
      TUnitPiece.Make( 'unit U;', 'unit U;' ),
      TUnitPiece.Make( 'interface', 'interface' ),
      TUnitPiece.Make( 'uses A, B;', 'uses ' + sInterfaceOther + ';' ),
      TUnitPiece.Make( 'type TA = class end;', 'const cA = 1;' ),
      TUnitPiece.Make( 'implementation', 'implementation' ),
      TUnitPiece.Make( 'uses C', 'uses ' + sImplementationOther ),
      TUnitPiece.Make( ', D;', ', ' + sImplementationOther + ';' ),
      TUnitPiece.Make( 'procedure Local; begin end;', 'uses G;' ),
      TUnitPiece.Make( 'end.', 'begin end.' ) ], True,
    procedure( ASource: UTF8String )
    var
      Edits       : TArray<TUsesEdit>;
      sMessage    : string;
    begin
      var oParser := TDesignerParser.Create( 'C:\NoSuchFolder\U.pas', ASource );
      try
        if bDefined then
          oParser.Defines.Add( 'X' );
        oParser.ParseUsesOnly;
        var rRequest := Default( TUseUnitRequest );
        rRequest.UnitNames := [ sName ];
        rRequest.ToImplementation := bTarget;
        rRequest.AllowMoveFromInterface := True;
        rRequest.RightMargin := 80;
        if PlanUseUnits( oParser, rRequest, Edits, sMessage ) <> uoPlanned then
          Exit;
      finally
        oParser.Free;
      end;
      Inc( iPlanned );
      var sFault := ConditionalEditFault( ASource, TUsesClauseRefactorer.ApplyEdits( ASource, Edits ), sName, bTarget, True, bTarget and bMoves );
      if sFault <> '' then
        Assert.Fail( sFault );
    end );
  Assert.IsTrue( iPlanned > 150, Format( 'case %d: only %d edits were planned', [ ACase, iPlanned ] ) );
end;

procedure TTestUseUnitCore.TestEveryLayoutKeepsTheUnitReadable;
begin
  for var bImplementation := False to True do
    for var sUnit in [ 'New', 'A', 'B', 'C', 'D', 'E', 'F' ] do
    begin
      var iPlanned  := 0;
      var bTarget   := bImplementation;
      var sName     := sUnit;
      var bMoves    := ( sUnit <> 'New' ) and ( CharInSet( sUnit[ 1 ], [ 'A'..'C' ] ) = bImplementation );
      if ( sUnit <> 'New' ) and not bMoves then
        Continue; // already there
      ForEachUsesLayout( [ 'A', 'B', 'C' ], [ 'D', 'E', 'F' ],
        procedure( ASource: UTF8String )
        var
          Edits     : TArray<TUsesEdit>;
          sMessage  : string;
        begin
          var oParser := TDesignerParser.Create( 'C:\NoSuchFolder\U.pas', ASource );
          try
            oParser.ParseUsesOnly;
            var rRequest := Default( TUseUnitRequest );
            rRequest.UnitNames := [ sName ];
            rRequest.ToImplementation := bTarget;
            rRequest.AllowMoveFromInterface := True;
            rRequest.RightMargin := 80;
            if PlanUseUnits( oParser, rRequest, Edits, sMessage ) <> uoPlanned then
            begin
              Assert.IsTrue( bMoves, 'an addition is never refused: ' + sMessage + #13#10 + UTF8ToString( ASource ) );
              Exit;
            end;
          finally
            oParser.Free;
          end;
          Inc( iPlanned );
          var sResult := TUsesClauseRefactorer.ApplyEdits( ASource, Edits );
          var Before := TUnitParts.Read( ASource );
          var After := TUnitParts.Read( sResult );
          var sWhat := #13#10 + sName + #13#10 + UTF8ToString( ASource ) + #13#10'became'#13#10 + UTF8ToString( sResult );
          if bTarget then
          begin
            Assert.AreEqual( ChangedUses( Before.InterfaceUses, [ sName ], [], [] ), After.InterfaceUses, False, 'interface' + sWhat );
            if bMoves then
              Assert.AreEqual( ChangedUses( Before.ImplementationUses, [], [ sName ], [] ), After.ImplementationUses, False, 'implementation' + sWhat )
            else
              Assert.AreEqual( ChangedUses( Before.ImplementationUses, [], [], [ sName ] ), After.ImplementationUses, False, 'implementation' + sWhat );
          end
          else
          begin
            Assert.AreEqual( ChangedUses( Before.InterfaceUses, [], [], [ sName ] ), After.InterfaceUses, False, 'interface' + sWhat );
            Assert.AreEqual( ChangedUses( Before.ImplementationUses, [ sName ], [], [] ), After.ImplementationUses, False, 'implementation' + sWhat );
          end;
          Assert.AreEqual( Before.Code, After.Code, False, 'the other code' + sWhat );
          Assert.AreEqual( Before.Remarks, After.Remarks, False, 'comments and directives' + sWhat );
        end );
      Assert.IsTrue( iPlanned > 1000, Format( '%s: only %d layouts could be changed', [ sUnit, iPlanned ] ) );
    end;
end;

procedure TTestUseUnitCore.TestFormResourceTypeOf;
const
  cUnit             = 'unit A;'#13#10'interface'#13#10'type'#13#10'  TOther = class( TFrame )'#13#10'  end;'#13#10'%s'#13#10'  end;'#13#10;

  function TypeOf( const ADeclaration: string ): TFormResourceType;
  begin
    Result          := FormResourceTypeOf( Format( cUnit, [ ADeclaration ] ), 'Orders' );
  end;

begin
  Assert.IsTrue( TypeOf( '  TOrders = class(TFrame)' ) = ftFrame, 'the plain style' );
  Assert.IsTrue( TypeOf( '  TOrders          = class( TFrame )' ) = ftFrame, 'aligned' );
  Assert.IsTrue( TypeOf( '  torders = CLASS( Vcl.Forms.TFrameBase, IOne )' ) = ftFrame, 'case and unit name' );
  Assert.IsTrue( TypeOf( 'type TOrders = class( TFrame )' ) = ftFrame, 'after type on one line' );
  Assert.IsTrue( TypeOf( '  TOrders = class( TDataModule )' ) = ftDataModule, 'data module' );
  Assert.IsTrue( TypeOf( '  TOrders = class( TForm )' ) = ftForm, 'form' );
  Assert.IsTrue( TypeOf( '  TOrders = class;' ) = ftForm, 'no ancestor' );
  Assert.IsTrue( TypeOf( '  TMyOrders = class( TFrame )' ) = ftForm, 'another class' );
end;

procedure TTestUseUnitCore.TestAMovedUnitKeepsItsPath;
begin
  FInterface        := 'uses A, B in ''..\Foo\B.pas'', C;';
  Plan( [ 'B' ], True, True );
  Expect( uoPlanned, Heading + 'uses A, C;' + Middle + #13#10#13#10'uses'#13#10'  B in ''..\Foo\B.pas'';' + Tail );
  FImplementation   := #13#10'uses Z;';
  Plan( [ 'B', 'New' ], True, True );
  Expect( uoPlanned, Heading + 'uses A, C;' + Middle + #13#10'uses B in ''..\Foo\B.pas'', Z, New;' + Tail );
  FInterface        := 'uses A;';
  FImplementation   := #13#10'uses Z, B in ''it''''s\B.pas'';';
  Plan( [ 'B' ], False, True );
  Expect( uoPlanned, Heading + 'uses A, B in ''it''''s\B.pas'';' + Middle + #13#10'uses Z;' + Tail );
end;

procedure TTestUseUnitCore.TestAUnitMovedDownGoesFirst;
begin
  FInterface        := 'uses A, B, C;';
  FImplementation   := #13#10'uses Y, Z;';
  Plan( [ 'New', 'B', 'C' ], True, True );
  Expect( uoPlanned, Heading + 'uses A;' + Middle + #13#10'uses B, C, Y, Z, New;' + Tail );
  FEveryUnitOnSingleLine := True;
  Plan( [ 'New', 'B', 'C' ], True, True );
  Expect( uoPlanned, Heading + 'uses A;' + Middle + #13#10'uses B,'#13#10'  C,'#13#10'  Y, Z,'#13#10'  New;' + Tail );
  // No clause there yet: the moved ones first here too
  FEveryUnitOnSingleLine := False;
  FImplementation   := '';
  Plan( [ 'New', 'B' ], True, True );
  Expect( uoPlanned, Heading + 'uses A, C;' + Middle + #13#10#13#10'uses'#13#10'  B, New;' + Tail );
end;

procedure TTestUseUnitCore.TestNoAddedUnitRunsOverTheRightMargin;
begin
  for var bNewClause := False to True do
    for var iLength := 1 to 40 do
    begin
      FImplementation := #13#10'uses Z;';
      if bNewClause then
        FImplementation := '';
      var aNames    : TArray<string> := nil;
      for var I := 1 to 12 do
        aNames      := aNames + [ 'U' + I.ToString + StringOfChar( 'x', iLength ) ];
      Plan( aNames, True, True );
      Assert.AreEqual( Ord( uoPlanned ), Ord( FOutcome ), FMessage );
      var sResult   := UTF8ToString( TUsesClauseRefactorer.ApplyEdits( FSource, FEdits ) );
      var aLines    := sResult.Split( [ #13#10 ] );
      for var I := 0 to High( aLines ) do
      begin
        Assert.IsTrue( Length( aLines[ I ] ) <= 80, Format( '%d characters: %s', [ Length( aLines[ I ] ), aLines[ I ] ] ) );
        // Not wrapped early either: the next line's first unit has no room here
        if aLines[ I ].StartsWith( '  U' ) and ( I < High( aLines ) ) and aLines[ I + 1 ].StartsWith( '  U' ) then
        begin
          var sNext := aLines[ I + 1 ].Trim.Split( [ ',', ';' ] )[ 0 ];
          Assert.IsTrue( Length( aLines[ I ] ) + 1 + Length( sNext ) >= 78, 'wrapped early: ' + aLines[ I ] );
        end;
      end;
    end;
end;

procedure TTestUseUnitCore.TestMovedAndAddedTogetherStayInTheMargin;
begin
  for var iLength := 1 to 60 do
  begin
    var sMoved      := 'M' + StringOfChar( 'm', iLength );
    FInterface      := 'uses A, ' + sMoved + ';';
    FImplementation := #13#10'uses Z;';
    Plan( [ sMoved, 'New' + StringOfChar( 'n', 12 ) ], True, True );
    Assert.AreEqual( Ord( uoPlanned ), Ord( FOutcome ), FMessage );
    for var sLine in UTF8ToString( TUsesClauseRefactorer.ApplyEdits( FSource, FEdits ) ).Split( [ #13#10 ] ) do
      Assert.IsTrue( Length( sLine ) <= 80, Format( '%d characters: %s', [ Length( sLine ), sLine ] ) );
  end;
end;

procedure TTestUseUnitCore.TestAUnitListedWithoutItsScopeIsFound;
begin
  FInterface        := 'uses A, Bar;';
  FScopeNames       := [ 'System', 'Foo' ];
  Plan( [ 'Foo.Bar' ], False, True );
  Expect( uoNothingToAdd, '' );
  Plan( [ 'Other.Bar' ], False, True );
  Expect( uoPlanned, Heading + 'uses A, Bar, Other.Bar;' + Middle + Tail );
  // Moved as it is written
  Plan( [ 'foo.bar' ], True, True );
  Expect( uoPlanned, Heading + 'uses A;' + Middle + #13#10#13#10'uses'#13#10'  Bar;' + Tail );
  // The project has a unit of the short name too, and the clause means that one
  FKnownUnits       := [ 'Foo.Bar', 'BAR' ];
  Plan( [ 'Foo.Bar' ], False, True );
  Expect( uoPlanned, Heading + 'uses A, Bar, Foo.Bar;' + Middle + Tail );
  // A short name that a condition leaves out is still in the clause
  FKnownUnits       := nil;
  FInterface        := 'uses A{$IFDEF X}, Bar{$ENDIF};';
  Plan( [ 'Foo.Bar' ], True, True );
  ExpectRefusal( 'Bar' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestUseUnitCore );

end.
