{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>DependencyViewerCore</c> - the uses-clause parser with conditional
/// compilation, cycle detection, and the layer rules.
/// </summary>
/// <remarks>
/// Units are fed as text through <c>ScanSource</c>, and include files through <c>OnReadSource</c>,
/// so nothing touches the disk or the IDE.
/// </remarks>
unit TestDependencyViewerCoreDUnitX;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Classes, DependencyViewerCore;

type
  /// <summary>DUnitX test fixture exercising the dependency viewer core.</summary>
  [ TestFixture ]
  TTestDependencyViewerCore = class
  private
    /// <summary>Scanner created per test.</summary>
    FScanner: TDependencyScanner;
    /// <summary>True when the named unit depends on the other.</summary>
    /// <param name="AFrom">The using unit.</param>
    /// <param name="ATo">The used unit.</param>
    /// <returns>True when AFrom's dependencies list ATo.</returns>
    function DependsOn( const AFrom, ATo: string ): Boolean;
  public
    /// <summary>Creates the scanner.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the scanner.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the compiler's own symbols count: a unit used under {$IFDEF MSWINDOWS} is a
    /// dependency for Win64, and the {$ELSE} branch is not.</summary>
    [ Test ]
    procedure TestPredefinedSymbolsAreDefined;
    /// <summary>Proves {$DEFINE} and {$UNDEF} inside the unit change what follows.</summary>
    [ Test ]
    procedure TestDefineAndUndefInTheUnitCount;
    /// <summary>Proves a {$DEFINE} in an {$I} include file counts.</summary>
    [ Test ]
    procedure TestIncludeFileDefinesCount;
    /// <summary>Proves a damaged unit ( a UTF-8 mark, then bytes that are not UTF-8 ) is taken as unreadable, as a locked one
    /// is: it ended the scan of the whole project.</summary>
    [ Test ]
    procedure TestDamagedUnitIsUnreadable;
    /// <summary>Proves {$IFOPT} ... {$ENDIF} does not close the enclosing {$IFDEF}.</summary>
    [ Test ]
    procedure TestIfOptKeepsTheConditionalStack;
    /// <summary>Proves a directive written in (*$ ... *) form is honoured like {$ ... }.</summary>
    [ Test ]
    procedure TestParenStarDirectiveIsHonoured;
    /// <summary>Proves two units using each other are ONE circular reference, not one per member.</summary>
    [ Test ]
    procedure TestEachCycleIsReportedOnce;
    /// <summary>Proves a group of three entangled units is one reference listing all three members.</summary>
    [ Test ]
    procedure TestGroupListsEveryMember;
    /// <summary>Proves a rule line matches its layer whatever the case it is written in.</summary>
    [ Test ]
    procedure TestRulesAreCaseInsensitive;
    /// <summary>Proves showing the rules in the Layers dialog and pressing OK keeps "no rules = allow
    /// all" for a layer that had no rule line.</summary>
    [ Test ]
    procedure TestRulesMatrixRoundTripKeepsAllowAll;
    /// <summary>Proves NOT binds to its own term: "not Defined(A) and Defined(B)" is (not A) and B.</summary>
    [ Test ]
    procedure TestNotBindsToItsTerm;
    /// <summary>Proves a comparison without spaces ( CompilerVersion>=36 ) is unknown and included,
    /// in $IF and in $ELSEIF alike, and is never taken for a define name.</summary>
    [ Test ]
    procedure TestComparisonIsUnknownAndIncluded;
    /// <summary>Proves both branches of $IFOPT count, the $ELSE as well as the $IFOPT.</summary>
    [ Test ]
    procedure TestIfOptElseBranchCounts;
    /// <summary>Proves both branches of an $IF or $ELSEIF that cannot be judged count: its $ELSE was taken for dead, so a unit
    /// the program uses was missing from the list.  And that one that holds still ends the chain.</summary>
    [ Test ]
    procedure TestBothBranchesOfAnUnknownIfCount;
    /// <summary>Proves a fully ticked row is stored as no rule line, and a rule line for a layer the
    /// file never defined survives the dialog.</summary>
    [ Test ]
    procedure TestAllTickedRowAndUnknownLayerRule;
    /// <summary>
    /// Proves every member of a cycle has the same depth, one more than the deepest unit the cycle uses outside
    /// itself, and a unit using the cycle is one deeper again; the depth of a member once depended on which member
    /// the walk met first ( review 2026-12-10, paths L13 ).
    /// </summary>
    [ Test ]
    procedure TestCycleMembersShareOneDepth;
    /// <summary>
    /// Proves a second file with the same unit name adds no dependencies: the first one scanned is the unit, so
    /// the tree and the DOT export do not list each dependency twice ( review 2026-12-10, paths L14 ).
    /// </summary>
    [ Test ]
    procedure TestSameUnitNameIsParsedOnce;
    /// <summary>
    /// Proves a layer file that cannot be replaced ( read-only ) raises <c>EFCreateError</c>, the class the layer
    /// dialog reports, leaves the file as it was and no temporary file beside it: the save now goes through the
    /// shared <c>ReplaceFileAtomically</c>, which raises <c>EInOutError</c>, so the class is mapped back.
    /// </summary>
    [ Test ]
    procedure TestSaveOverReadOnlyFileRaisesTheReportedClass;
    /// <summary>
    /// Proves a directive is known by its first word: <c>{$ELSE !MSWINDOWS}</c> is an ELSE, <c>{$IFDEF X comment}</c>
    /// tests X, and a tab separates as a blank does.  The text after ELSE used to hide it, so both branches counted.
    /// </summary>
    [ Test ]
    procedure TestTextAfterADirectiveNameIsIgnored;
    /// <summary>
    /// Proves a <c>;</c> in a branch that is not compiled does not end the uses clause, and that where both branches
    /// count ( conditionals ignored, or <c>{$IFOPT}</c> ) the ELSE branch still belongs to the clause after the first
    /// branch closed it.
    /// </summary>
    [ Test ]
    procedure TestSemicolonInOneBranchKeepsTheOther;
    /// <summary>Proves a unit name with a letter outside ASCII is one name, not two halves.</summary>
    [ Test ]
    procedure TestUnitNameWithNonAsciiLetter;
    /// <summary>
    /// Proves a unit in a circle is not counted among the units its own change affects: the walk came back to it
    /// round the circle, which also raised the risk level at the limits.
    /// </summary>
    [ Test ]
    procedure TestImpactLeavesOutTheUnitItself;
    /// <summary>
    /// Proves a layer file that cannot be written at all ( no such folder ) is reported by the layer file's own name,
    /// not the temporary file's.
    /// </summary>
    [ Test ]
    procedure TestSaveThatCannotBeWrittenNamesTheLayerFile;
    /// <summary>
    /// Proves adding a layer keeps "may use every layer" for a layer that had no rule line: OK used to write a rule
    /// that left the new layer out, and every use of it became a violation.  A layer with a real rule is not
    /// given the new one.
    /// </summary>
    [ Test ]
    procedure TestNewLayerKeepsAllowAll;
    /// <summary>
    /// Proves a name the layer file could not give back is refused: <c>#Old</c> was saved and read back as a comment,
    /// so the layer was gone at the next start.
    /// </summary>
    [ Test ]
    procedure TestLayerNamesTheFileCannotHoldAreRefused;
    /// <summary>Proves an apostrophe inside a multi-line string does not hide the uses clause after it.</summary>
    [ Test ]
    procedure TestApostropheInAMultiLineStringHidesNothing;
    /// <summary>Proves the units and the layer violations come sorted by unit name, whatever order they were scanned in: they came
    /// in the dictionary's order, so a list was hard to read and two exports hard to compare.</summary>
    [ Test ]
    procedure TestUnitsAndViolationsComeByName;
    /// <summary>
    /// Proves a uses entry written without its unit scope name ( <c>uses Rules</c> for <c>App.Rules</c> ) is the project's
    /// unit everywhere: in its dependents and risk, in the depth and in a circle.  It was linked to nothing, so a unit others
    /// use could be called safe to change.
    /// </summary>
    [ Test ]
    procedure TestScopeNamesLinkAShortName;
    /// <summary>
    /// Proves a unit of exactly the written name comes before any scope name, that the scope names are tried in order, that a
    /// unit is never linked to itself, and that a name no scope name completes stays as written.
    /// </summary>
    [ Test ]
    procedure TestExactNameComesBeforeScopeNames;
    /// <summary>
    /// Proves patterns typed with blanks, commas and empty lines are stored as the layer file gives them back, so the rules that
    /// apply now are those that apply after a restart.
    /// </summary>
    [ Test ]
    procedure TestLayerPatternsAreTidied;
    /// <summary>
    /// Proves an export that fails half-way ( a full disk ) or cannot replace its file raises the class the window reports and
    /// leaves the old file whole, with no temporary file beside it, and that one that succeeds writes UTF-8 with the mark the
    /// caller chose.  The export used to empty the old file first.
    /// </summary>
    [ Test ]
    procedure TestSaveLinesKeepsTheOldFileOnFailure;
    /// <summary>A unit that matches the patterns of two layers belongs to the one that stands first in the list, and to the other
    /// one when the order is reversed.  The guide explains the default set with this very name.</summary>
    [ Test ]
    procedure TestTheFirstMatchingLayerTakesTheUnit;
  end;

implementation

uses
  Winapi.Windows, DelphiPreproc, System.Generics.Collections, System.IOUtils;

procedure TTestDependencyViewerCore.Setup;
begin
  FScanner          := TDependencyScanner.Create;
end;

procedure TTestDependencyViewerCore.TearDown;
begin
  FreeAndNil( FScanner );
end;

function TTestDependencyViewerCore.DependsOn( const AFrom, ATo: string ): Boolean;
begin
  Result            := False;
  var Info          := FScanner.GetUnitInfo( AFrom );
  if ( Info = nil ) then
    Exit;
  for var Dep in Info.Dependencies do
    if SameText( Dep.UnitName, ATo ) then
      Exit( True );
end;

procedure TTestDependencyViewerCore.TestPredefinedSymbolsAreDefined;
begin
  for var sSymbol in PredefinedSymbols( 'Win64' ) do
    FScanner.AddDefine( sSymbol );
  FScanner.ScanSource( 'A', '', 'unit A; interface uses {$IFDEF MSWINDOWS} WinOnly {$ELSE} PosixOnly {$ENDIF}; ' +
    'implementation {$IF DEFINED(WIN64)} uses Wide; {$IFEND} end.' );
  Assert.IsTrue( DependsOn( 'A', 'WinOnly' ), 'MSWINDOWS is predefined' );
  Assert.IsFalse( DependsOn( 'A', 'PosixOnly' ), 'the ELSE branch is out' );
  Assert.IsTrue( DependsOn( 'A', 'Wide' ), 'WIN64 is predefined for Win64' );
end;

procedure TTestDependencyViewerCore.TestDefineAndUndefInTheUnitCount;
begin
  FScanner.AddDefine( 'OLD' );
  FScanner.ScanSource( 'A', '', 'unit A; {$DEFINE NEWER} {$UNDEF OLD} interface uses ' +
    '{$IFDEF NEWER} Newer, {$ENDIF} {$IFDEF OLD} Older, {$ENDIF} Always; implementation end.' );
  Assert.IsTrue( DependsOn( 'A', 'Newer' ), '$DEFINE took effect' );
  Assert.IsFalse( DependsOn( 'A', 'Older' ), '$UNDEF took effect' );
  Assert.IsTrue( DependsOn( 'A', 'Always' ) );
end;

procedure TTestDependencyViewerCore.TestDamagedUnitIsUnreadable;
begin
  var sFile         := TPath.GetTempFileName;
  try
    TFile.WriteAllBytes( sFile, TBytes.Create( $EF, $BB, $BF, $78, $E9 ) );
    FScanner.ScanUnit( 'Damaged', sFile );
    var oUnit       := FScanner.GetUnitInfo( 'Damaged' );
    Assert.IsNotNull( oUnit, 'the unit is still in the graph' );
  finally
    TFile.Delete( sFile );
  end;
end;

procedure TTestDependencyViewerCore.TestIncludeFileDefinesCount;
begin
  FScanner.OnReadSource :=
    function( const AFileName: string; out AContent: string ): Boolean
    begin
      Result        := SameText( ExtractFileName( AFileName ), 'Settings.inc' );
      if Result then
        AContent    := '{$DEFINE USE_EXTRA}';
    end;
  FScanner.ScanSource( 'A', 'C:\Proj\A.pas', 'unit A; {$I Settings.inc} interface uses ' +
    '{$IFDEF USE_EXTRA} Extra, {$ENDIF} Base; implementation end.' );
  Assert.IsTrue( DependsOn( 'A', 'Extra' ), 'the include file defined USE_EXTRA' );
  Assert.IsTrue( DependsOn( 'A', 'Base' ) );
  FScanner.ScanSource( 'Settings', 'C:\Proj\Settings.pas', 'unit Settings; {$I *.inc} interface uses ' +
    '{$IFDEF USE_EXTRA} Extra, {$ENDIF} Base; implementation end.' );
  Assert.IsTrue( DependsOn( 'Settings', 'Extra' ), '{$I *.inc} is the file named after the unit' );
end;

procedure TTestDependencyViewerCore.TestIfOptKeepsTheConditionalStack;
begin
  FScanner.ScanSource( 'A', '', 'unit A; interface uses Base {$IFDEF NOT_SET} {$IFOPT R+} {$ENDIF} , Hidden ' +
    '{$ENDIF}; implementation end.' );
  Assert.IsTrue( DependsOn( 'A', 'Base' ) );
  Assert.IsFalse( DependsOn( 'A', 'Hidden' ), 'still inside IFDEF NOT_SET after the IFOPT block' );
end;

procedure TTestDependencyViewerCore.TestParenStarDirectiveIsHonoured;
begin
  FScanner.ScanSource( 'A', '', 'unit A; interface uses Base (*$IFDEF NOT_SET*) , Hidden (*$ENDIF*); ' +
    'implementation end.' );
  Assert.IsTrue( DependsOn( 'A', 'Base' ) );
  Assert.IsFalse( DependsOn( 'A', 'Hidden' ), '(*$IFDEF*) is a directive, not a comment' );
end;

procedure TTestDependencyViewerCore.TestEachCycleIsReportedOnce;
begin
  FScanner.ScanSource( 'A', '', 'unit A; interface implementation uses B; end.' );
  FScanner.ScanSource( 'B', '', 'unit B; interface implementation uses A; end.' );
  FScanner.Analyse;
  Assert.AreEqual( 1, FScanner.CircularReferences.Count, 'A<->B is one circular reference' );
end;

procedure TTestDependencyViewerCore.TestGroupListsEveryMember;
begin
  FScanner.ScanSource( 'A', '', 'unit A; interface uses B; implementation end.' );
  FScanner.ScanSource( 'B', '', 'unit B; interface uses C; implementation uses A; end.' );
  FScanner.ScanSource( 'C', '', 'unit C; interface implementation uses A, B; end.' );
  FScanner.Analyse;
  Assert.AreEqual( 1, FScanner.CircularReferences.Count, 'one entangled group' );
  var Ref           := FScanner.CircularReferences[ 0 ];
  Assert.AreEqual( 3, Length( Ref.Members ) );
  Assert.AreEqual( 'A', Ref.Members[ 0 ] );
  Assert.AreEqual( 'C', Ref.Members[ 2 ] );
  Assert.IsTrue( SameText( Ref.Steps[ 0 ].UnitName, Ref.Steps[ High( Ref.Steps ) ].UnitName ), 'the chain closes' );
end;

procedure TTestDependencyViewerCore.TestRulesAreCaseInsensitive;
begin
  var Config        := TLayerConfig.Create( '' );
  var Lines         := TStringList.Create;
  try
    Lines.Text      := '[Layers]'#13#10'UI=Frm*'#13#10'Core=*Utils'#13#10'Business=*Logic'#13#10 +
      '[Rules]'#13#10'ui=Core';
    Config.LoadFromStrings( Lines );
    Assert.IsTrue( Config.IsDependencyAllowed( 'UI', 'Core' ) );
    Assert.IsFalse( Config.IsDependencyAllowed( 'UI', 'Business' ), 'the "ui" rule applies to layer UI' );
  finally
    Lines.Free;
    Config.Free;
  end;
end;

procedure TTestDependencyViewerCore.TestRulesMatrixRoundTripKeepsAllowAll;
begin
  var Config        := TLayerConfig.Create( '' );
  var Lines         := TStringList.Create;
  try
    Lines.Text      := '[Layers]'#13#10'UI=Frm*'#13#10'Core=*Utils'#13#10'[Rules]'#13#10'Core=';
    Config.LoadFromStrings( Lines );
    Assert.IsTrue( Config.IsDependencyAllowed( 'UI', 'Core' ), 'no rule line for UI: all allowed' );

    var Names: TArray<string> := [ 'UI', 'Core' ];
    var Matrix      := LayerRulesMatrix( Config, Names );
    ApplyLayerRulesMatrix( Config, Names, Matrix );
    Assert.IsTrue( Config.IsDependencyAllowed( 'UI', 'Core' ), 'unchanged dialog, unchanged meaning' );
    Assert.IsFalse( Config.IsDependencyAllowed( 'Core', 'UI' ), 'an explicit empty rule stays empty' );
  finally
    Lines.Free;
    Config.Free;
  end;
end;

procedure TTestDependencyViewerCore.TestNotBindsToItsTerm;
begin
  FScanner.AddDefine( 'B' );
  FScanner.ScanSource( 'X', '', 'unit X; interface uses {$IF not Defined(A) and Defined(B)} Yes, {$IFEND} ' +
    '{$IF not Defined(B) and Defined(A)} No, {$IFEND} Base; implementation end.' );
  Assert.IsTrue( DependsOn( 'X', 'Yes' ), '(not A) and B is true' );
  Assert.IsFalse( DependsOn( 'X', 'No' ), '(not B) and A is false' );
end;

procedure TTestDependencyViewerCore.TestComparisonIsUnknownAndIncluded;
begin
  FScanner.ScanSource( 'X', '', 'unit X; interface uses {$IF CompilerVersion>=36} Newer, {$IFEND} ' +
    '{$IF Defined(NOT_SET)} Never, {$ELSEIF RTLVersion>=36} ViaElseIf, {$IFEND} Base; implementation end.' );
  Assert.IsTrue( DependsOn( 'X', 'Newer' ), 'a comparison is unknown, so included' );
  Assert.IsFalse( DependsOn( 'X', 'Never' ) );
  Assert.IsTrue( DependsOn( 'X', 'ViaElseIf' ), 'unknown in $ELSEIF is included as in $IF' );
end;

procedure TTestDependencyViewerCore.TestBothBranchesOfAnUnknownIfCount;
begin
  FScanner.ScanSource( 'X', '', 'unit X; interface uses {$IF CompilerVersion >= 40} Newer, {$ELSE} Older, {$IFEND} ' +
    '{$IF Defined(NOT_SET)} Never, {$ELSEIF RTLVersion >= 40} ViaElseIf, {$ELSEIF not Defined(NOT_SET)} Holds, {$ELSE} Dead, {$IFEND} ' +
    'Base; implementation end.' );
  Assert.IsTrue( DependsOn( 'X', 'Newer' ), '$IF' );
  Assert.IsTrue( DependsOn( 'X', 'Older' ), '$ELSE of an unknown $IF' );
  Assert.IsTrue( DependsOn( 'X', 'ViaElseIf' ), 'unknown $ELSEIF' );
  Assert.IsTrue( DependsOn( 'X', 'Holds' ), '$ELSEIF after an unknown one' );
  Assert.IsFalse( DependsOn( 'X', 'Never' ), 'false $IF' );
  Assert.IsFalse( DependsOn( 'X', 'Dead' ), '$ELSE after a branch that holds' );
  Assert.IsTrue( DependsOn( 'X', 'Base' ) );
  FScanner.ScanSource( 'Y', '', 'unit Y; interface uses A {$IF CompilerVersion >= 40}, B; {$ELSE}, C; {$IFEND} implementation end.' );
  Assert.IsTrue( DependsOn( 'Y', 'B' ) and DependsOn( 'Y', 'C' ), 'the clause goes on in the $ELSE' );
end;

procedure TTestDependencyViewerCore.TestIfOptElseBranchCounts;
begin
  FScanner.ScanSource( 'X', '', 'unit X; interface uses {$IFOPT R+} Checked, {$ELSE} Unchecked, {$ENDIF} Base; ' +
    'implementation end.' );
  Assert.IsTrue( DependsOn( 'X', 'Checked' ) );
  Assert.IsTrue( DependsOn( 'X', 'Unchecked' ), 'the switch is unknown: both branches count' );
end;

procedure TTestDependencyViewerCore.TestAllTickedRowAndUnknownLayerRule;
begin
  var Config        := TLayerConfig.Create( '' );
  var Lines         := TStringList.Create;
  try
    Lines.Text      := '[Layers]'#13#10'UI=Frm*'#13#10'Core=*Utils'#13#10'[Rules]'#13#10'UI=Core'#13#10 +
      'Core='#13#10'Ghost=Core';
    Config.LoadFromStrings( Lines );

    // What the Layers dialog does on OK: redefine the layers, then store the ticks.
    var Names: TArray<string> := [ 'UI', 'Core' ];
    var Matrix      := LayerRulesMatrix( Config, Names );
    Config.ClearLayers;
    Config.AddLayer( 'UI', [ 'Frm*' ] );
    Config.AddLayer( 'Core', [ '*Utils' ] );
    ApplyLayerRulesMatrix( Config, Names, Matrix );

    Config.SaveToStrings( Lines );
    var iRules      := Lines.IndexOf( '[Rules]' );
    Assert.IsTrue( iRules > 0 );
    for var I := iRules + 1 to Lines.Count - 1 do
      Assert.IsFalse( Lines[ I ].StartsWith( 'UI=' ), 'every box ticked: no rule line' );
    Assert.IsTrue( Config.IsDependencyAllowed( 'UI', 'Core' ) );
    Assert.AreEqual( 'Core', Lines.Values[ 'Ghost' ], 'a rule for an undefined layer is kept' );
    Assert.IsFalse( Config.IsDependencyAllowed( 'Core', 'UI' ), 'the explicit empty rule stays' );
  finally
    Lines.Free;
    Config.Free;
  end;
end;

procedure TTestDependencyViewerCore.TestCycleMembersShareOneDepth;
begin
  FScanner.ScanSource( 'P', '', 'unit P; interface uses Q; implementation end.' );
  FScanner.ScanSource( 'Q', '', 'unit Q; interface uses R; implementation uses P; end.' );
  FScanner.ScanSource( 'R', '', 'unit R; interface implementation end.' );
  FScanner.ScanSource( 'S', '', 'unit S; interface uses P; implementation end.' );
  FScanner.ScanSource( 'T', '', 'unit T; interface uses Q; implementation end.' );
  FScanner.Analyse;
  Assert.AreEqual( 0, FScanner.GetUnitDepth( 'R' ), 'R uses no project unit' );
  Assert.AreEqual( 1, FScanner.GetUnitDepth( 'P' ), 'P is in the cycle above R' );
  Assert.AreEqual( 1, FScanner.GetUnitDepth( 'Q' ), 'Q is in the same cycle as P' );
  Assert.AreEqual( 2, FScanner.GetUnitDepth( 'S' ), 'S uses the cycle through P' );
  Assert.AreEqual( 2, FScanner.GetUnitDepth( 'T' ), 'T uses the cycle through Q' );
end;

procedure TTestDependencyViewerCore.TestSameUnitNameIsParsedOnce;
begin
  FScanner.ScanSource( 'A', 'C:\One\A.pas', 'unit A; interface uses B; implementation end.' );
  FScanner.ScanSource( 'A', 'C:\Two\A.pas', 'unit A; interface uses B; implementation end.' );
  FScanner.ScanSource( 'B', '', 'unit B; interface implementation end.' );
  FScanner.Analyse;
  Assert.AreEqual( 1, FScanner.GetUnitInfo( 'A' ).Dependencies.Count, 'the second copy of A added its uses again' );
end;

procedure TTestDependencyViewerCore.TestSaveOverReadOnlyFileRaisesTheReportedClass;
begin
  var sFolder       := TPath.Combine( TPath.GetTempPath, 'DDevExtLayerSave' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( sFolder );
  var sFile         := TPath.Combine( sFolder, 'LayerConfig.txt' );
  TFile.WriteAllText( sFile, 'before' );
  var Config        := TLayerConfig.Create( sFile );
  try
    SetFileAttributes( PChar( sFile ), FILE_ATTRIBUTE_READONLY );
    Assert.WillRaise(
      procedure
      begin
        Config.SaveToFile;
      end, EFCreateError );
    Assert.AreEqual( 'before', TFile.ReadAllText( sFile ), 'The file is unchanged' );
    Assert.AreEqual( 1, Length( TDirectory.GetFiles( sFolder ) ), 'No temporary file is left beside it' );
  finally
    Config.Free;
    SetFileAttributes( PChar( sFile ), FILE_ATTRIBUTE_NORMAL );
    TDirectory.Delete( sFolder, True );
  end;
end;

procedure TTestDependencyViewerCore.TestTextAfterADirectiveNameIsIgnored;
const
  CUnit             = 'interface uses {$IFDEF MSWINDOWS the usual} Win {$ELSE !MSWINDOWS} Posix {$ENDIF MSWINDOWS}, ' +
    'Base {$IFNDEF'#9'MSWINDOWS}, Other {$ENDIF}; implementation end.';
begin
  FScanner.ScanSource( 'A', '', 'unit A; ' + CUnit );
  Assert.IsFalse( DependsOn( 'A', 'Win' ), 'MSWINDOWS is not defined' );
  Assert.IsTrue( DependsOn( 'A', 'Posix' ), 'the ELSE branch, undefined' );
  Assert.IsTrue( DependsOn( 'A', 'Other' ), 'IFNDEF and a tab' );
  FScanner.AddDefine( 'MSWINDOWS' );
  FScanner.ScanSource( 'B', '', 'unit B; ' + CUnit );
  Assert.IsTrue( DependsOn( 'B', 'Win' ), 'text after the symbol' );
  Assert.IsFalse( DependsOn( 'B', 'Posix' ), 'the ELSE branch, defined' );
  Assert.IsTrue( DependsOn( 'B', 'Base' ) );
  Assert.IsFalse( DependsOn( 'B', 'Other' ), 'IFNDEF of a defined symbol' );
end;

procedure TTestDependencyViewerCore.TestSemicolonInOneBranchKeepsTheOther;
const
  CUnit             = 'interface uses A {$IFDEF X}, B; {$ELSE}, C; {$ENDIF} var Counter: Integer; implementation end.';
begin
  FScanner.ScanSource( 'U1', '', 'unit U1; ' + CUnit );
  Assert.IsTrue( DependsOn( 'U1', 'C' ), 'X undefined: the ELSE branch' );
  Assert.IsFalse( DependsOn( 'U1', 'B' ) );
  Assert.IsFalse( DependsOn( 'U1', 'Counter' ), 'the clause ended' );

  FScanner.AddDefine( 'X' );
  FScanner.ScanSource( 'U2', '', 'unit U2; ' + CUnit );
  Assert.IsTrue( DependsOn( 'U2', 'B' ), 'X defined: the IFDEF branch' );
  Assert.IsFalse( DependsOn( 'U2', 'C' ) );
  Assert.IsFalse( DependsOn( 'U2', 'Counter' ), 'the clause ended, X defined' );

  FScanner.ScanSource( 'U3', '', 'unit U3; interface uses A {$IFOPT R+}, B; {$ELSE}, C; {$ENDIF} var Counter: Integer; ' +
    'implementation end.' );
  Assert.IsTrue( DependsOn( 'U3', 'B' ) and DependsOn( 'U3', 'C' ), 'both branches of IFOPT' );
  Assert.IsFalse( DependsOn( 'U3', 'Counter' ), 'the clause ended, IFOPT' );

  FScanner.RespectConditionals := False;
  FScanner.ScanSource( 'U4', '', 'unit U4; ' + CUnit );
  Assert.IsTrue( DependsOn( 'U4', 'B' ) and DependsOn( 'U4', 'C' ), 'conditionals ignored: every possible use' );
  Assert.IsFalse( DependsOn( 'U4', 'Counter' ), 'the clause ended, conditionals ignored' );
  FScanner.ScanSource( 'U5', '', 'unit U5; interface {$IFDEF X} uses A; {$ELSE} var Counter: Integer; {$ENDIF} ' +
    'implementation end.' );
  Assert.IsFalse( DependsOn( 'U5', 'Counter' ), 'a clause wholly inside one branch does not go on in the other' );
end;

procedure TTestDependencyViewerCore.TestUnitNameWithNonAsciiLetter;
const
  CName             = 'uPr'#$00FC'fung';
begin
  FScanner.ScanSource( 'A', '', 'unit A; interface uses ' + CName + '; implementation end.' );
  Assert.AreEqual( 1, FScanner.GetUnitInfo( 'A' ).Dependencies.Count );
  Assert.AreEqual( CName, FScanner.GetUnitInfo( 'A' ).Dependencies[ 0 ].UnitName );
end;

procedure TTestDependencyViewerCore.TestImpactLeavesOutTheUnitItself;
begin
  FScanner.ScanSource( 'A', '', 'unit A; interface implementation uses B; end.' );
  FScanner.ScanSource( 'B', '', 'unit B; interface implementation uses A; end.' );
  FScanner.ScanSource( 'C', '', 'unit C; interface uses B; implementation end.' );
  FScanner.Analyse;
  var Impact        := FScanner.AnalyseImpact( 'a' );
  Assert.AreEqual( 1, Impact.DirectCount );
  Assert.AreEqual( 'B,C', string.Join( ',', Impact.TransitiveDependents ) );
  Assert.AreEqual( 'Low', Impact.RiskLevelText );
  // The project file is not read, so the text may not claim that nothing at all uses the unit
  Assert.AreEqual( 'Safe ( no other unit uses it )', FScanner.AnalyseImpact( 'C' ).RiskLevelText );
  Assert.AreEqual( 2, Impact.TransitiveCount );
end;

procedure TTestDependencyViewerCore.TestSaveThatCannotBeWrittenNamesTheLayerFile;
begin
  var sFile         := TPath.Combine( TPath.GetTempPath, 'DDevExtNoSuchFolder' + TGUID.NewGuid.ToString + '\LayerConfig.txt' );
  var Config        := TLayerConfig.Create( sFile );
  try
    var sMessage    := '';
    try
      Config.SaveToFile;
    except
      on E: EFCreateError do
        sMessage    := E.Message;
    end;
    Assert.StartsWith( 'Could not save ' + sFile + ':', sMessage );
  finally
    Config.Free;
  end;
end;

procedure TTestDependencyViewerCore.TestNewLayerKeepsAllowAll;
begin
  var Config        := TLayerConfig.Create( '' );
  var Lines         := TStringList.Create;
  try
    Lines.Text      := '[Layers]'#13#10'UI=Frm*'#13#10'Core=*Utils'#13#10'[Rules]'#13#10'Core=';
    Config.LoadFromStrings( Lines );
    var Matrix      := LayerRulesMatrix( Config, [ 'UI', 'Core' ] );
    // The dialog assigns the result to the matrix it passes
    Matrix          := LayerRulesMatrixWithNewLayer( Matrix );
    Config.AddLayer( 'Infra', [ 'Infra*' ] );
    ApplyLayerRulesMatrix( Config, [ 'UI', 'Core', 'Infra' ], Matrix );
    Assert.IsTrue( Config.IsDependencyAllowed( 'UI', 'Infra' ), 'UI had no rule: it may use the new layer' );
    Assert.IsFalse( Config.HasRules( 'UI' ), 'and it still has none' );
    Assert.IsFalse( Config.IsDependencyAllowed( 'Core', 'Infra' ), 'Core may use nothing, the new layer included' );
    Assert.IsFalse( Config.IsDependencyAllowed( 'Infra', 'Core' ), 'the new layer starts with no box ticked' );
  finally
    Lines.Free;
    Config.Free;
  end;
end;

procedure TTestDependencyViewerCore.TestLayerNamesTheFileCannotHoldAreRefused;
begin
  for var sName in TArray<string>.Create( '#Old', 'A=B', 'A,B' ) do
    Assert.AreNotEqual( '', LayerNameProblem( sName ), sName );
  for var sName in TArray<string>.Create( 'Core', 'C# bridge', '+Core' ) do
    Assert.AreEqual( '', LayerNameProblem( sName ), sName );
end;

procedure TTestDependencyViewerCore.TestApostropheInAMultiLineStringHidesNothing;
begin
  FScanner.ScanSource( 'A', '', 'unit A;'#13#10'interface'#13#10'const'#13#10'  cText = '''''''#13#10'    don''t; uses Fake;'#13#10 +
    '    '''''';'#13#10'implementation'#13#10'uses After;'#13#10'end.' );
  Assert.IsTrue( DependsOn( 'A', 'After' ), 'the clause after the string is read' );
  Assert.IsFalse( DependsOn( 'A', 'Fake' ), 'the text of the string is not' );
end;

procedure TTestDependencyViewerCore.TestUnitsAndViolationsComeByName;
begin
  for var sUnit in TArray<string>.Create( 'CoreZ', 'CoreB', 'coreY', 'CoreM', 'CoreA', 'CoreK', 'CoreC' ) do
    FScanner.ScanSource( sUnit, '', 'unit ' + sUnit + '; interface uses FrmTwo, FrmOne; implementation end.' );
  var sUnits        := '';
  for var oUnit in FScanner.GetAllUnits do
    sUnits          := sUnits + oUnit.Name + ' ';
  Assert.AreEqual( 'CoreA CoreB CoreC CoreK CoreM coreY CoreZ ', sUnits );

  var Config        := TLayerConfig.Create( '' );
  var Lines         := TStringList.Create;
  try
    Lines.Text      := '[Layers]'#13#10'UI=Frm*'#13#10'Core=Core*'#13#10'[Rules]'#13#10'Core=';
    Config.LoadFromStrings( Lines );
    var sFound      := '';
    for var rViolation in FScanner.DetectLayerViolations( Config ) do
      sFound        := sFound + rViolation.SourceUnit + '>' + rViolation.TargetUnit + ' ';
    Assert.AreEqual( 'CoreA>FrmTwo CoreA>FrmOne CoreB>FrmTwo CoreB>FrmOne CoreC>FrmTwo CoreC>FrmOne CoreK>FrmTwo CoreK>FrmOne ' +
      'CoreM>FrmTwo CoreM>FrmOne coreY>FrmTwo coreY>FrmOne CoreZ>FrmTwo CoreZ>FrmOne ', sFound, 'each unit in uses order' );
  finally
    Lines.Free;
    Config.Free;
  end;
end;

procedure TTestDependencyViewerCore.TestScopeNamesLinkAShortName;
begin
  FScanner.AddScopeName( 'System' );
  FScanner.AddScopeName( 'app' );
  FScanner.ScanSource( 'App.Rules', '', 'unit App.Rules; interface implementation uses Main; end.' );
  FScanner.ScanSource( 'Main', '', 'unit Main; interface uses Rules, SysUtils; implementation end.' );
  FScanner.ScanSource( 'Top', '', 'unit Top; interface uses Main; implementation end.' );
  FScanner.Analyse;

  var rImpact       := FScanner.AnalyseImpact( 'App.Rules' );
  Assert.AreEqual( 'Main', string.Join( ',', rImpact.DirectDependents ), False );
  Assert.AreEqual( 2, rImpact.TransitiveCount, 'Main and Top' );
  Assert.IsTrue( DependsOn( 'Main', 'App.Rules' ), 'listed by its own name' );
  Assert.IsTrue( DependsOn( 'Main', 'SysUtils' ), 'a unit outside the project stays as written' );
  Assert.AreEqual( 1, FScanner.CircularReferences.Count, 'Main and App.Rules use each other' );
  Assert.AreEqual( 1, FScanner.GetUnitDepth( 'Top' ), 'one above the circle' );

  FScanner.Clear;
  FScanner.ScanSource( 'App.Rules', '', 'unit App.Rules; interface implementation end.' );
  FScanner.ScanSource( 'Main', '', 'unit Main; interface uses Rules; implementation end.' );
  FScanner.Analyse;
  Assert.IsNull( FScanner.GetReverseDependencies( 'App.Rules' ), 'Clear drops the scope names' );
end;

procedure TTestDependencyViewerCore.TestExactNameComesBeforeScopeNames;
begin
  FScanner.AddScopeName( 'B' );
  FScanner.AddScopeName( 'A' );
  FScanner.ScanSource( 'Exact', '', 'unit Exact; interface implementation end.' );
  FScanner.ScanSource( 'B.Exact', '', 'unit B.Exact; interface implementation end.' );
  FScanner.ScanSource( 'A.Order', '', 'unit A.Order; interface implementation end.' );
  FScanner.ScanSource( 'B.Order', '', 'unit B.Order; interface uses Order; implementation end.' );
  FScanner.ScanSource( 'User', '', 'unit User; interface uses Exact, Order, Other; implementation end.' );
  FScanner.Analyse;
  Assert.IsTrue( DependsOn( 'User', 'Exact' ), 'the exact name' );
  Assert.IsTrue( DependsOn( 'User', 'B.Order' ), 'the first scope name' );
  Assert.IsTrue( DependsOn( 'User', 'Other' ), 'no unit of the project' );
  Assert.IsTrue( DependsOn( 'B.Order', 'A.Order' ), 'a unit does not use itself' );
end;

procedure TTestDependencyViewerCore.TestLayerPatternsAreTidied;
begin
  Assert.AreEqual( 'Frm*|*Form|A|B', string.Join( '|', LayerPatternsOf( [ '  Frm* ', '', '*Form, A,,', '   ', ' ,B' ] ) ), False );
  Assert.AreEqual<Integer>( 0, Length( LayerPatternsOf( [ '', ' , ' ] ) ) );

  var Config        := TLayerConfig.Create( '' );
  var Lines         := TStringList.Create;
  try
    Lines.Text      := '[Layers]'#13#10'UI= Frm* ,, *Form '#13#10'None=';
    Config.LoadFromStrings( Lines );
    Assert.AreEqual( 'Frm*|*Form', string.Join( '|', Config.GetLayers[ 0 ].Patterns ), False, 'as the file is read' );
    Assert.AreEqual<Integer>( 0, Length( Config.GetLayers[ 1 ].Patterns ) );
  finally
    Lines.Free;
    Config.Free;
  end;
end;

type
  /// <summary>Lines whose save fails after its first byte, as on a full disk.</summary>
  TFailingLines = class( TStringList )
  public
    /// <summary>Writes one byte and fails.</summary>
    /// <param name="Stream">The file being written.</param>
    /// <param name="Encoding">Not used.</param>
    /// <exception cref="EWriteError">Always raised.</exception>
    procedure SaveToStream( Stream: TStream; Encoding: TEncoding ); override;
  end;

procedure TFailingLines.SaveToStream( Stream: TStream; Encoding: TEncoding );
begin
  Stream.WriteData( Byte( 0 ) );
  raise EWriteError.Create( 'disk full' );
end;

procedure TTestDependencyViewerCore.TestSaveLinesKeepsTheOldFileOnFailure;
begin
  var sDir          := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sDir );
  var Lines         := TStringList.Create;
  try
    var sFile       := TPath.Combine( sDir, 'Report.txt' );
    Lines.Text      := 'old';
    SaveLines( sFile, Lines );
    Assert.AreEqual<Integer>( $EF, TFile.ReadAllBytes( sFile )[ 0 ], 'with the UTF-8 mark' );

    var Failing     := TFailingLines.Create;
    try
      Assert.WillRaise(
        procedure
        begin
          SaveLines( sFile, Failing );
        end, EFCreateError );
    finally
      Failing.Free;
    end;
    Assert.AreEqual( 'old', Trim( TFile.ReadAllText( sFile ) ), False, 'after half a write' );

    Assert.IsTrue( SetFileAttributes( PChar( sFile ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
    try
      Lines.Text    := 'new';
      Assert.WillRaise(
        procedure
        begin
          SaveLines( sFile, Lines );
        end, EFCreateError );
    finally
      SetFileAttributes( PChar( sFile ), FILE_ATTRIBUTE_NORMAL );
    end;
    Assert.AreEqual( 'old', Trim( TFile.ReadAllText( sFile ) ), False );
    Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( sDir ) ), 'no temporary file left' );

    Lines.WriteBOM  := False;
    SaveLines( sFile, Lines );
    Assert.AreEqual<Integer>( Ord( 'n' ), TFile.ReadAllBytes( sFile )[ 0 ], 'without it' );
  finally
    Lines.Free;
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDependencyViewerCore.TestTheFirstMatchingLayerTakesTheUnit;
begin
  var Config        := TLayerConfig.Create( '' );
  try
    Config.LoadDefaults;
    Assert.AreEqual( 'Business', Config.GetLayerForUnit( 'dmManager' ) );
    Assert.AreEqual( 'DataAccess', Config.GetLayerForUnit( 'dmOrders' ) );

    Config.Clear;
    Config.AddLayer( 'DataAccess', [ 'dm*' ] );
    Config.AddLayer( 'Business', [ '*Manager' ] );
    Assert.AreEqual( 'DataAccess', Config.GetLayerForUnit( 'dmManager' ), 'the order decides, not the name' );
  finally
    Config.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDependencyViewerCore );

end.

