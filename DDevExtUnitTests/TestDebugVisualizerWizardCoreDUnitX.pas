{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Debug Visualizer Wizard's IDE-free rules ( <c>DebugVisualizerCore</c> ): the identifier and literal rules, the
/// names suggested and derived, every problem that stops the files being made, the files each kind of visualizer
/// makes and what their source holds ( Delphi 13's interfaces, unit scope names, no <c>{$IMAGEBASE}</c>, the
/// debugger-object rule in the Evaluate frame, the viewers closed before the package unloads ), the default folder,
/// writing the files all or none ( a temporary folder per test ), and every variant compiled with <c>dcc64</c>.
/// Brought from Plus Pack's <c>PlusPack.Tests.DebugVisualizer</c> with the code.
/// </summary>
unit TestDebugVisualizerWizardCoreDUnitX;

interface

uses
  DUnitX.TestFramework,
  DebugVisualizerCore;

type
  /// <summary>The visualizer's names, checks, generated files and writing.</summary>
  [ TestFixture ]
  TTestDebugVisualizerCore = class
  private
    /// <summary>The test's temporary folder.</summary>
    FFolder: string;
    /// <summary>A spec with every required field filled in, for the kind given.</summary>
    /// <param name="AKind">The kind.</param>
    /// <returns>The spec.</returns>
    function CompleteSpec( const AKind: TVisualizerKind ): TDebugVisualizerSpec;
    /// <summary>Whether the problems name a text.</summary>
    /// <param name="AProblems">The problems.</param>
    /// <param name="AText">The start of the problem's text.</param>
    /// <param name="ASection">The page it must be on.</param>
    /// <returns>True when one problem starts with the text and is on that page.</returns>
    function HasProblem( const AProblems: TArray<TVisualizerProblem>; const AText: string;
      const ASection: TVisualizerSection ): Boolean;
    /// <summary>The text of the generated file of a name.</summary>
    /// <param name="AFiles">The files.</param>
    /// <param name="AFileName">The name.</param>
    /// <returns>The text; the test fails when there is no such file.</returns>
    function FileText( const AFiles: TArray<TVisualizerFile>; const AFileName: string ): string;
    /// <summary>Writes every variant ( each kind, with and without the frame and its Evaluate method ) and one with
    /// awkward names ( quotes, <c>&lt;</c>, <c>&amp;</c>, <c>}</c>, letters outside ASCII ), each in a subfolder,
    /// checking each generated line is 160 characters or fewer.</summary>
    /// <param name="ARoot">The folder the subfolders go in.</param>
    /// <returns>The packages written.</returns>
    function WriteVariants( const ARoot: string ): TArray<string>;
  public
    /// <summary>Makes a new, empty folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves which kinds replace, which view, and that only a viewer asked for one gets the frame: the
    /// wizard's page skipping and the file list rest on it.</summary>
    [ Test ]
    procedure Kinds_ReplaceViewAndFrame;
    /// <summary>Proves an identifier is a valid Delphi name and no reserved word, dotted only when allowed, each part
    /// checked ( an empty part, which <c>IsValidIdent</c> accepts, refused ): the class, unit and package names are
    /// refused on it.</summary>
    [ Test ]
    procedure IsPascalIdentifier_RefusesReservedAndInvalid;
    /// <summary>Proves the generated string expression doubles quotes, is <c>''</c> for nothing, joins lines ( any
    /// break ) with <c>sLineBreak</c>, and cuts a long line into literals of at most 120 characters, never between the
    /// halves of a surrogate pair: a literal over 255 characters does not compile.</summary>
    [ Test ]
    procedure PascalStringExpression_QuotesJoinsAndCuts;
    /// <summary>Proves the names suggested from the visualizer's name ( identifier, class, base and package names )
    /// fill only empty fields, end in Visualizer once, and never start with a digit.</summary>
    [ Test ]
    procedure SuggestNames_FillOnlyEmptyFields;
    /// <summary>Proves an empty spec lists every required field on its page, the menu text only for a viewer and the
    /// package name only when a package is made; a complete spec of each kind has none.</summary>
    [ Test ]
    procedure Problems_ListEveryMissingField;
    /// <summary>Proves the wrong values are refused: a reserved or invalid class name, one the generated code uses
    /// itself, an empty, repeated ( in another case ) or control-character type, a line break in the name, a backslash
    /// in the identifier, a relative folder, a file name that makes no unit name, a package named as a unit, an
    /// over-long package description, and an external viewer with neither a frame nor Show code.</summary>
    [ Test ]
    procedure Problems_RefuseWrongValues;
    /// <summary>Proves generation refuses a spec with problems, listing them, rather than writing broken code.
    /// </summary>
    [ Test ]
    procedure Generate_RefusesSpecWithProblems;
    /// <summary>Proves the files each kind makes, in order: the visualizer unit; the frame's unit and form only for a
    /// viewer with a frame; the package only when asked.  Source is written with a BOM, the form without.</summary>
    [ Test ]
    procedure Generate_FilesPerKind;
    /// <summary>Proves the visualizer unit is Delphi 13's: unit scope names, <c>IOTADebuggerVisualizer250</c> with
    /// <c>IsGeneric</c>, the kind's interfaces only, the types as a constant array, the descendants flag, the
    /// identifier joined by a dot, the typed code indented as the body and the defaults when none is typed,
    /// registration kept only once the debugger has it and taken out in <c>finalization</c> ( the viewers closed
    /// first when there is a frame ), no token left and only CRLF line breaks.</summary>
    [ Test ]
    procedure Generate_VisualizerUnit;
    /// <summary>Proves the text typed in is put in as it is, never scanned for tokens again, and quoted where it is a
    /// literal.</summary>
    [ Test ]
    procedure Generate_TypedTextIsNotExpanded;
    /// <summary>Proves the frame unit: the frame and its window class named from the base name, the window identifier,
    /// the entry point <c>OpenViewer</c> taking the value as one record, the form's object, the
    /// theming, the closed callback called once; the open viewers listed so <c>CloseAllViewers</c> can close them
    /// before the package unloads; and the Evaluate variant keeping no debugger object ( no chained
    /// <c>CurrentProcess.CurrentThread</c>, each object dropped without release when its thread has gone, the
    /// notifier removed, a deadline on the wait, another expression's result ignored ), with the plain variant having
    /// none of it.  A window that cannot be closed keeps the package in memory.</summary>
    [ Test ]
    procedure Generate_FrameUnit;
    /// <summary>Proves the package is design-only, with no <c>{$IMAGEBASE}</c>, requires designide and rtl ( and vcl
    /// only with the frame ), contains the units ( the frame with its form ), quotes its description, and names
    /// DDevExtensions as its maker.</summary>
    [ Test ]
    procedure Generate_Package;
    /// <summary>Proves the templates are filled in one pass: a description, menu text, replacement code, package
    /// description or name the user typed that holds a token of the templates ( <c>{{UnitName}}</c> ) is written as
    /// typed, never replaced, while the templates' own tokens are.</summary>
    [ Test ]
    procedure Generate_SubstitutionIsOnePass;
    /// <summary>Proves every token is given a value: no file of any kind of visualizer, with or without the frame and
    /// its Evaluate method, holds <c>{{</c> or <c>}}</c>, nor a token of the old <c>%NAME%</c> scheme.</summary>
    [ Test ]
    procedure Generate_NoTokenLeftInAnyFile;
    /// <summary>Proves the name the IDE knows the viewer's windows by is ours, <c>DDevExtVisualizer_</c> and the file
    /// name without its dots, a plain identifier, written into the frame unit; and that the visualizer's own
    /// identifier is the user's prefix and identifier joined by a dot.</summary>
    [ Test ]
    procedure ViewerWindowIdentifier_OursAndPlain;
    /// <summary>Proves the default folder is the active project's, or Delphi 13's projects folder under Documents,
    /// never XE Plus Pack's <c>c:\test\</c>.</summary>
    [ Test ]
    procedure DefaultVisualizerFolder_ProjectOrDocuments;
    /// <summary>Proves writing makes the folder when asked and refuses a missing one otherwise, writes UTF-8 with and
    /// without a BOM as each file asks, leaves no temporary file, lists the files that exist, and refuses a read-only
    /// target before writing anything, naming it, the target left as it was.</summary>
    [ Test ]
    procedure WriteFiles_FolderEncodingAndFailures;
    /// <summary>Proves every kind with and without the frame, the Evaluate method and the package generates and
    /// writes.  With the environment variable <c>DDEVEXT_DV_KEEP</c> naming a folder, the files are kept there ( one
    /// subfolder per variant ), for a compile check by hand.</summary>
    [ Test ]
    procedure AllVariants_GenerateAndWrite;
    /// <summary>Proves the code generated for every variant, the awkward names included, compiles with no hint or
    /// warning, by running Delphi 13's dcc64 on each package ( a <c>}</c> in the description once ended its
    /// directive: E2029; a long text once made a line too long: F2069 ).  A missing compiler fails the test, naming the path looked for.</summary>
    [ Test ]
    procedure AllVariants_CompileWithDcc64;
    /// <summary>Proves only open generic types are reported as generic: empty or single-letter parameters, never a
    /// concrete type such as <c>TArray&lt;Byte&gt;</c>, and the generated array says so per type.</summary>
    [ Test ]
    procedure IsOpenGenericType_OnlyOpenParameters;
    /// <summary>Proves a <c>}</c> in the package description is refused ( it would end the directive ) and the
    /// description suggested from the name drops it; a file name outside ASCII is refused only when the frame's form
    /// file, written without a BOM, takes names from it.</summary>
    [ Test ]
    procedure Problems_DirectiveAndFormFileCharacters;
    /// <summary>Proves the writing is all or none: a file locked part-way through the set leaves every file as it
    /// was, the ones already put in place taken out and the replaced ones put back, with no temporary or backup file
    /// left, and a user's own <c>.tmp</c> file untouched.</summary>
    [ Test ]
    procedure WriteFiles_MidSetFailureRestoresAll;
    /// <summary>Proves that when a file already put in place is held by another program for good, so the user's own file
    /// cannot go back, that file is kept and the message names the copy it is in, whichever way the write failed.</summary>
    /// <exception cref="EArgumentException">Raised and expected here: the write that fails.</exception>
    [Test]
    procedure WriteFiles_HeldFileNamesTheKeptBackup;
    /// <summary>Proves a hold of a moment, as a virus scanner's on a file just written, does not stop the user's own file
    /// from being put back, nor a new file from being taken out.</summary>
    /// <exception cref="EArgumentException">Raised and expected here: the write that fails.</exception>
    [Test]
    procedure WriteFiles_FileHeldForAMomentIsPutBack;
    /// <summary>Proves the output folder goes through the Code Template Wizard's folder rule: a character no folder
    /// may hold ( <c>|</c>, a control character ), a colon past the drive and a folder over 247 characters are each
    /// listed as a problem, so generation refuses them with its own error instead of a path routine's exception.
    /// </summary>
    [ Test ]
    procedure Problems_FolderCharactersAndLength;
    /// <summary>Proves a package or file name Windows keeps for a device ( <c>CON</c>, <c>PRN</c>, <c>AUX</c>,
    /// <c>NUL</c>, <c>COM1</c>-<c>COM9</c>, <c>LPT1</c>-<c>LPT9</c>, any case, with or without an extension ) is
    /// refused, and names that only look like one ( <c>COM0</c>, <c>COM10</c>, <c>Console</c> ) are not.</summary>
    [ Test ]
    procedure Problems_DeviceNames;
    /// <summary>Proves a class name, or a name made from the file name, that equals an identifier the templates write
    /// ( a ToolsAPI interface, <c>BorlandIDEServices</c>, <c>Supports</c>, <c>TStopwatch</c> from the Evaluate
    /// template ) is refused, since it would shadow it and the unit would not compile; and a package named as a
    /// package the generated one requires ( <c>rtl</c>, <c>vcl</c>, <c>designide</c> ) or a unit it uses is refused.
    /// A name the templates do not write is accepted.</summary>
    [ Test ]
    procedure Problems_TemplateNameClashes;
    /// <summary>Proves a failure of a class the write does not expect ( an <c>EArgumentException</c> raised part-way,
    /// once after a temporary is written and once after a file is put in place ) still restores everything: the
    /// replaced file put back, the new ones taken out, no temporary or backup left, and the exception raised as it
    /// was.</summary>
    /// <exception cref="System.SysUtils.EArgumentException">Raised on purpose by the test's own write step, as the
    /// injected failure; <c>Assert.WillRaise</c> catches it, so it never leaves the test.</exception>
    [ Test ]
    procedure WriteFiles_NonIOFailureRestoresAll;
    /// <summary>Proves the folders made for the files are taken out again when the writing fails, at the first temporary
    /// or once files are in place, but never one that was there before, nor one another program has put a file in, which
    /// the message names: a new folder stayed although the message said that nothing was changed.</summary>
    /// <exception cref="System.SysUtils.EArgumentException">Raised on purpose by the test's own write step.</exception>
    [ Test ]
    procedure WriteFiles_FailureTakesOutTheNewFolders;
    /// <summary>Proves a full path that, with its temporary copy's name, passes <c>MAX_PATH</c> is refused before
    /// anything is made or written, naming the file; one character shorter is written.</summary>
    [ Test ]
    procedure WriteFiles_OverLongPathRefused;
    /// <summary>Proves the names the wizard fills in on leaving the details page never overwrite the user's input:
    /// a field the user typed in keeps its text ( a refused class name included, so going back shows what was
    /// validated ), a field the user cleared stays blank, and only a blank, unedited field takes the suggestion
    /// ( live test of 4.11.4: going back after a refusal must not bring the suggestion back ).</summary>
    [ Test ]
    procedure SuggestUneditedNames_KeepsUserInput;
    /// <summary>Proves a package source is looked for under its own name and its project's, a form file under its unit,
    /// and any other file under its own name: a package open as a project was replaced under the IDE.</summary>
    [Test]
    procedure OpenModuleNames_PackageAlsoAsProject;
    /// <summary>Proves a name with characters XML keeps for itself does not break the generated unit's documentation.
    /// </summary>
    [Test]
    procedure Generate_NameEscapedInTheComment;
    /// <summary>Proves each problem is told on the page where it can be fixed, and only there.</summary>
    [Test]
    procedure PageProblems_OnlyThatPages;
    /// <summary>Proves a package is refused beside a project of its name that is not its own, and that its own project is
    /// named as kept: the package was written there without a word.</summary>
    [Test]
    procedure PackageProject_RefusedOrNamed;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.SyncObjs, System.IOUtils, System.StrUtils, System.RegularExpressions,
  Winapi.Windows, GllDUnitX.Concurrent;

{ TTestDebugVisualizerCore }

procedure TTestDebugVisualizerCore.Setup;
begin

  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtDebugVisualizerTests-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );

end;

procedure TTestDebugVisualizerCore.TearDown;
begin

  if TDirectory.Exists( FFolder ) then
  begin
    // A read-only file left by a test would stop the delete
    for var sFile in TDirectory.GetFiles( FFolder, '*', TSearchOption.soAllDirectories ) do
      SetFileAttributes( PChar( sFile ), FILE_ATTRIBUTE_NORMAL );
    TDirectory.Delete( FFolder, True );
  end;
  // Cleared here, or the per-test leak check charges the path to the test
  FFolder           := '';

end;

function TTestDebugVisualizerCore.CompleteSpec( const AKind: TVisualizerKind ): TDebugVisualizerSpec;
begin

  Result            := TDebugVisualizerSpec.New;
  Result.Kind       := AKind;
  Result.Name       := 'Strings Visualizer';
  Result.Description := 'Shows a TStrings';
  Result.IdentifierPrefix := 'Acme';
  Result.Identifier := 'StringsVisualizer';
  Result.MenuText   := 'Show Strings';
  Result.VisualizerClassName := 'TStringsVisualizer';
  Result.TypeNames  := [ 'TStrings' ];
  Result.Folder     := FFolder;
  Result.BaseName   := 'StringsVisualizer';
  Result.PackageName := 'StringsVisualizerPackage';
  Result.PackageDescription := 'Strings Visualizer';

end;

function TTestDebugVisualizerCore.HasProblem( const AProblems: TArray<TVisualizerProblem>; const AText: string;
  const ASection: TVisualizerSection ): Boolean;
begin

  for var rProblem in AProblems do
    if rProblem.Text.StartsWith( AText ) and ( rProblem.Section = ASection ) then Exit( True );
  Result            := False;

end;

function TTestDebugVisualizerCore.FileText( const AFiles: TArray<TVisualizerFile>; const AFileName: string ): string;
begin

  Result            := '';
  for var rFile in AFiles do
    if rFile.FileName = AFileName then Exit( rFile.Text );
  Assert.Fail( 'No generated file ' + AFileName );

end;

procedure TTestDebugVisualizerCore.Kinds_ReplaceViewAndFrame;
begin

  Assert.IsTrue( KindReplaces( vkValueReplacer ) );
  Assert.IsFalse( KindReplaces( vkExternalViewer ) );
  Assert.IsTrue( KindReplaces( vkBoth ) );
  Assert.IsFalse( KindViews( vkValueReplacer ) );
  Assert.IsTrue( KindViews( vkExternalViewer ) );
  Assert.IsTrue( KindViews( vkBoth ) );
  var rSpec         := CompleteSpec( vkValueReplacer );
  rSpec.CreateFrame := True;
  Assert.IsFalse( GeneratesFrame( rSpec ), 'a replacer never has a frame' );
  rSpec.Kind        := vkExternalViewer;
  Assert.IsTrue( GeneratesFrame( rSpec ), 'a viewer asked for one' );
  rSpec.CreateFrame := False;
  Assert.IsFalse( GeneratesFrame( rSpec ), 'a viewer not asked' );

end;

procedure TTestDebugVisualizerCore.IsPascalIdentifier_RefusesReservedAndInvalid;
begin

  Assert.IsTrue( IsPascalIdentifier( 'TMyVisualizer' ) );
  Assert.IsTrue( IsPascalIdentifier( '_x1' ) );
  Assert.IsFalse( IsPascalIdentifier( '' ), 'empty' );
  Assert.IsFalse( IsPascalIdentifier( '1Abc' ), 'leading digit' );
  Assert.IsFalse( IsPascalIdentifier( 'My Vis' ), 'space' );
  Assert.IsFalse( IsPascalIdentifier( 'begin' ), 'reserved' );
  Assert.IsFalse( IsPascalIdentifier( 'Type' ), 'reserved, any case' );
  Assert.IsFalse( IsPascalIdentifier( 'My.Strings' ), 'dotted not allowed' );
  Assert.IsTrue( IsPascalIdentifier( 'My.Strings', True ), 'dotted allowed' );
  Assert.IsFalse( IsPascalIdentifier( 'My.end', True ), 'a reserved part' );
  Assert.IsFalse( IsPascalIdentifier( 'My.Unit', True ), 'unit is reserved too' );
  Assert.IsFalse( IsPascalIdentifier( 'My..Strings', True ), 'an empty part' );

end;

procedure TTestDebugVisualizerCore.PascalStringExpression_QuotesJoinsAndCuts;
begin

  Assert.AreEqual( '''''', PascalStringExpression( '' ) );
  Assert.AreEqual( '''It''''s''', PascalStringExpression( 'It''s' ) );
  var sExpected     := '''One'' + sLineBreak +' + sLineBreak + '  ''Two'' + sLineBreak +' + sLineBreak + '  ''Three''';
  Assert.AreEqual( sExpected, PascalStringExpression( 'One'#13#10'Two'#10'Three', 2 ), 'CRLF and LF' );
  Assert.AreEqual( '''A'' + sLineBreak +' + sLineBreak + '''B''', PascalStringExpression( 'A'#13'B', 0 ), 'CR' );

  // 300 characters: three literals of 120, 120 and 60, each on a source line of its own
  const cJoin       = ' +' + sLineBreak + '    ';
  var saPieces      := PascalStringExpression( StringOfChar( 'x', 300 ) ).Split( [ cJoin ] );
  Assert.AreEqual( 3, Integer( Length( saPieces ) ) );
  Assert.AreEqual( QuotedStr( StringOfChar( 'x', 120 ) ), saPieces[ 0 ] );
  Assert.AreEqual( QuotedStr( StringOfChar( 'x', 60 ) ), saPieces[ 2 ] );

  // A surrogate pair across the 120th character stays whole, in the second piece
  saPieces          := PascalStringExpression( StringOfChar( 'y', 119 ) + #$D83D#$DE00 + 'z' ).Split( [ cJoin ] );
  Assert.AreEqual( 2, Integer( Length( saPieces ) ) );
  Assert.AreEqual( QuotedStr( StringOfChar( 'y', 119 ) ), saPieces[ 0 ] );
  Assert.AreEqual( QuotedStr( #$D83D#$DE00'z' ), saPieces[ 1 ] );

end;

procedure TTestDebugVisualizerCore.SuggestNames_FillOnlyEmptyFields;
begin

  Assert.AreEqual( 'MyStringsView', IdentifierFromText( 'my strings-view' ) );
  Assert.AreEqual( '_3DPoint', IdentifierFromText( '3D point' ) );
  Assert.AreEqual( '', IdentifierFromText( ' -- ' ) );
  var rSpec         := TDebugVisualizerSpec.New;
  rSpec.Name        := 'strings';
  var rSuggested    := SuggestNames( rSpec );
  Assert.AreEqual( 'StringsVisualizer', rSuggested.Identifier );
  Assert.AreEqual( 'TStringsVisualizer', rSuggested.VisualizerClassName );
  Assert.AreEqual( 'StringsVisualizer', rSuggested.BaseName );
  Assert.AreEqual( 'StringsVisualizerPackage', rSuggested.PackageName );

  // Visualizer is not added twice, and typed names are kept
  rSpec.Name        := 'Bytes Visualizer';
  rSpec.VisualizerClassName := 'TMine';
  rSpec.BaseName    := 'Mine';
  rSuggested        := SuggestNames( rSpec );
  Assert.AreEqual( 'BytesVisualizer', rSuggested.Identifier );
  Assert.AreEqual( 'TMine', rSuggested.VisualizerClassName );
  Assert.AreEqual( 'Mine', rSuggested.BaseName );
  Assert.AreEqual( 'BytesVisualizerPackage', rSuggested.PackageName );

  // No name: nothing suggested
  rSpec             := TDebugVisualizerSpec.New;
  Assert.AreEqual( '', SuggestNames( rSpec ).Identifier );

end;

procedure TTestDebugVisualizerCore.Problems_ListEveryMissingField;
begin

  var rSpec         := TDebugVisualizerSpec.New;
  var raProblems    := DebugVisualizerProblems( rSpec );
  Assert.IsTrue( HasProblem( raProblems, 'Give the visualizer''s name', vsDetails ), 'name' );
  Assert.IsTrue( HasProblem( raProblems, 'Give the identifier', vsDetails ), 'identifier' );
  Assert.IsFalse( HasProblem( raProblems, 'Give the menu text', vsDetails ), 'no menu text for a replacer' );
  Assert.IsTrue( HasProblem( raProblems, 'Give the class name', vsClass ), 'class' );
  Assert.IsTrue( HasProblem( raProblems, 'Add at least one supported type', vsClass ), 'types' );
  Assert.IsTrue( HasProblem( raProblems, 'Give the output folder', vsOutput ), 'folder' );
  Assert.IsTrue( HasProblem( raProblems, 'Give the file name', vsOutput ), 'file name' );
  Assert.IsTrue( HasProblem( raProblems, 'Give the package name', vsOutput ), 'package' );
  Assert.AreEqual( 7, Integer( Length( raProblems ) ), 'nothing else for a new replacer' );

  rSpec.Kind        := vkExternalViewer;
  rSpec.CreatePackage := False;
  raProblems        := DebugVisualizerProblems( rSpec );
  Assert.IsTrue( HasProblem( raProblems, 'Give the menu text', vsDetails ), 'menu text for a viewer' );
  Assert.IsFalse( HasProblem( raProblems, 'Give the package name', vsOutput ), 'no package asked for' );
  for var eKind := Low( TVisualizerKind ) to High( TVisualizerKind ) do
    Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( CompleteSpec( eKind ) ) ) ), 'complete' );

end;

procedure TTestDebugVisualizerCore.Problems_RefuseWrongValues;
begin

  var rSpec         := CompleteSpec( vkBoth );
  rSpec.VisualizerClassName := 'class';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The class name class is not', vsClass ), 'reserved' );
  rSpec.VisualizerClassName := 'T Vis';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The class name T Vis is not', vsClass ), 'invalid' );
  for var sTaken in [ 'GVisualizer', 'register', 'TStringsVisualizerFrame', 'StringsVisualizerImpl',
    'TStringsVisualizerViewerWindow', 'TStringsVisualizerEvaluateNotifier', 'fmStringsVisualizer' ] do
  begin
    rSpec.VisualizerClassName := sTaken;
    Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The class name ' + sTaken + ' is a name', vsClass ),
      sTaken );
  end;
  // Without the frame its names are free
  rSpec.CreateFrame := False;
  rSpec.ShowCode    := 'Result := nil;';
  rSpec.VisualizerClassName := 'TStringsVisualizerFrame';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'frame names free without a frame' );

  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.TypeNames   := [ 'TStrings', ' ' ];
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'A supported type is empty', vsClass ), 'empty type' );
  rSpec.TypeNames   := [ 'TStrings', 'tstrings' ];
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The supported type tstrings is listed twice',
    vsClass ), 'repeated' );
  rSpec.TypeNames   := [ 'T'#9'X' ];
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'A supported type holds a control', vsClass ),
    'control' );

  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.Name        := 'Two'#13#10'lines';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The visualizer''s name holds a line break',
    vsDetails ), 'line break in the name' );
  // Both go whole on a source line ( the name escaped in a comment ), which the compiler takes up to 1023 characters
  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.Name        := StringOfChar( 'n', 151 );
  rSpec.VisualizerClassName := StringOfChar( 'T', 151 );
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The visualizer''s name is longer than 150 characters',
    vsDetails ), 'a name over the limit' );
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The class name is longer than 150 characters',
    vsClass ), 'a class name over the limit' );
  rSpec.Name        := StringOfChar( 'n', 150 );
  rSpec.VisualizerClassName := StringOfChar( 'T', 150 );
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'both at the limit' );
  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.Description := 'Line one'#13#10'Line two';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'a description may run over lines' );
  rSpec.Description := 'Bell'#7;
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The description holds', vsDetails ), 'bell' );
  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.Identifier  := 'A\B';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The identifier holds a backslash', vsDetails ),
    'slash' );

  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.Folder      := 'relative\folder';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The output folder relative\folder is not', vsOutput ),
    'relative' );
  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.BaseName    := 'My File';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The file name My File does not', vsOutput ),
    'file name' );
  rSpec.BaseName    := 'Acme.Strings';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'a dotted unit name' );
  rSpec             := CompleteSpec( vkExternalViewer );
  rSpec.PackageName := 'StringsVisualizerframe';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The package name StringsVisualizerframe is also',
    vsOutput ), 'package named as the frame unit' );
  rSpec.PackageName := 'StringsVisualizerImpl';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The package name StringsVisualizerImpl is also',
    vsOutput ), 'package named as the unit' );
  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.PackageDescription := StringOfChar( 'd', 256 );
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The package description is longer', vsOutput ),
    '256' );
  rSpec.PackageDescription := StringOfChar( 'd', 255 );
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), '255 is allowed' );
  rSpec.CreatePackage := False;
  rSpec.PackageName := 'begin';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'no package: its name is not checked' );

  rSpec             := CompleteSpec( vkExternalViewer );
  rSpec.CreateFrame := False;
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'An external viewer needs', vsViewer ),
    'no frame, no code' );
  rSpec.ShowCode    := 'Result := nil;';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'its own Show code' );

end;

procedure TTestDebugVisualizerCore.Generate_RefusesSpecWithProblems;
begin

  var rSpec         := CompleteSpec( vkValueReplacer );
  rSpec.VisualizerClassName := '';
  rSpec.Folder      := '';
  Assert.WillRaiseWithMessage(
    procedure
    begin
      GenerateDebugVisualizer( rSpec );
    end, EDebugVisualizerError, 'The visualizer cannot be made: Give the class name; Give the output folder' );

end;

/// <summary>The files' names in order, each marked when written with a BOM.</summary>
/// <param name="AFiles">The files.</param>
/// <returns>The names, each followed by a semicolon.</returns>
function FileNames( const AFiles: TArray<TVisualizerFile> ): string;
begin

  Result            := '';
  for var rFile in AFiles do
    Result          := Result + rFile.FileName + IfThen( rFile.WithBom, '+bom', '' ) + ';';

end;

procedure TTestDebugVisualizerCore.Generate_FilesPerKind;
begin

  Assert.AreEqual( 'StringsVisualizerImpl.pas+bom;StringsVisualizerPackage.dpk+bom;',
    FileNames( GenerateDebugVisualizer( CompleteSpec( vkValueReplacer ) ) ), 'replacer' );
  var sViewer       := 'StringsVisualizerImpl.pas+bom;StringsVisualizerFrame.pas+bom;StringsVisualizerFrame.dfm;' +
    'StringsVisualizerPackage.dpk+bom;';
  Assert.AreEqual( sViewer, FileNames( GenerateDebugVisualizer( CompleteSpec( vkExternalViewer ) ) ), 'viewer' );
  Assert.AreEqual( sViewer, FileNames( GenerateDebugVisualizer( CompleteSpec( vkBoth ) ) ), 'both' );
  var rSpec         := CompleteSpec( vkBoth );
  rSpec.CreatePackage := False;
  rSpec.CreateFrame := False;
  rSpec.ShowCode    := 'Result := nil;';
  Assert.AreEqual( 'StringsVisualizerImpl.pas+bom;', FileNames( GenerateDebugVisualizer( rSpec ) ),
    'no frame, no package' );

end;

procedure TTestDebugVisualizerCore.Generate_VisualizerUnit;
begin

  var rSpec         := CompleteSpec( vkValueReplacer );
  rSpec.TypeNames   := [ 'TStrings', 'TList<T>' ];
  rSpec.AllDescendants := False;
  var sText         := FileText( GenerateDebugVisualizer( rSpec ), 'StringsVisualizerImpl.pas' );
  Assert.StartsWith( 'unit StringsVisualizerImpl;' + sLineBreak, sText );
  Assert.Contains( sText, 'made by DDevExtensions'' Debug Visualizer Wizard.' );
  Assert.Contains( sText, '  System.SysUtils,' + sLineBreak + '  ToolsAPI;' + sLineBreak );
  Assert.Contains( sText, '  TStringsVisualizer = class(TInterfacedObject, IOTADebuggerVisualizer, ' +
    'IOTADebuggerVisualizer250,' + sLineBreak + '    IOTADebuggerVisualizerValueReplacer)' );
  Assert.DoesNotContain( sText, 'IOTADebuggerVisualizerExternalViewer' );
  Assert.Contains( sText, 'var IsGeneric: Boolean); overload;' );
  Assert.Contains( sText, '  IsGeneric := cGenericTypes[Index];' );
  Assert.Contains( sText, '  cGenericTypes: array [0 .. 1] of Boolean = (False, True);' );
  Assert.DoesNotContain( sText, 'CloseAllViewers', 'no frame, no viewers to close' );
  Assert.Contains( sText, '  cSupportedTypes: array [0 .. 1] of string = (''TStrings'',' + sLineBreak +
    '    ''TList<T>'');' );
  Assert.Contains( sText, '  cIncludeDescendants = False;' );
  Assert.Contains( sText, '  AllDescendants := cIncludeDescendants;' );
  Assert.Contains( sText, '  cIdentifier = ''Acme.StringsVisualizer'';' );
  Assert.Contains( sText, '  cDisplayName = ''Strings Visualizer'';' );
  Assert.Contains( sText, '  cDescription = ''Shows a TStrings'';' );
  Assert.DoesNotContain( sText, 'cMenuCaption', 'no viewer, no menu caption' );
  Assert.Contains( sText, 'begin' + sLineBreak + '  // The text the debugger shows in place of EvalResult' +
    sLineBreak + '  Result := EvalResult;' + sLineBreak + 'end;' );
  Assert.Contains( sText, '    LDebugger.RegisterDebugVisualizer(LVisualizer);' + sLineBreak +
    '    // Kept only once the debugger has it, so finalization unregisters only what was registered' + sLineBreak +
    '    GVisualizer := LVisualizer;' );
  Assert.Contains( sText, 'finalization' + sLineBreak + '  UnregisterVisualizer;' );
  Assert.Contains( sText, '      LDebugger.UnregisterDebugVisualizer(GVisualizer);' + sLineBreak + '  finally' +
    sLineBreak + '    GVisualizer := nil;' );
  Assert.DoesNotContain( sText, '{{' );
  Assert.DoesNotContain( sText, 'IMAGEBASE' );
  Assert.AreEqual( Length( sText.Split( [ #10 ] ) ), Length( sText.Split( [ #13#10 ] ) ), 'only CRLF breaks' );
  Assert.IsFalse( sText.Contains( #13#13 ) or sText.Replace( #13#10, '' ).Contains( #13 ), 'no lone CR' );

  // Typed code, indented as the body; an unprefixed identifier; a viewer showing the frame by default
  rSpec             := CompleteSpec( vkBoth );
  rSpec.IdentifierPrefix := '';
  rSpec.ReplacementCode := 'if EvalResult = '''' then'#13#10'  Result := ''empty'''#13#10'else'#13#10 +
    '  Result := EvalResult;'#13#10#13#10;
  sText             := FileText( GenerateDebugVisualizer( rSpec ), 'StringsVisualizerImpl.pas' );
  Assert.Contains( sText, 'IOTADebuggerVisualizer250,' + sLineBreak +
    '    IOTADebuggerVisualizerValueReplacer, IOTADebuggerVisualizerExternalViewer)' );
  Assert.Contains( sText, '  ToolsAPI,' + sLineBreak + '  StringsVisualizerFrame;' );
  Assert.Contains( sText, '      CloseAllViewers;' + sLineBreak + '    finally' + sLineBreak +
    '      if Supports(BorlandIDEServices, IOTADebuggerServices, LDebugger) then' + sLineBreak +
    '        LDebugger.UnregisterDebugVisualizer(GVisualizer);', 'viewers closed, then unregistered' );
  Assert.Contains( sText, 'begin' + sLineBreak + '  if EvalResult = '''' then' + sLineBreak +
    '    Result := ''empty''' + sLineBreak + '  else' + sLineBreak + '    Result := EvalResult;' + sLineBreak +
    'end;' );
  Assert.Contains( sText, '  cIdentifier = ''StringsVisualizer'';' );
  Assert.Contains( sText, '  cMenuCaption = ''Show Strings'';' );
  Assert.Contains( sText, '  Result := cMenuCaption;' );
  Assert.Contains( sText, '  Result := OpenViewer(TWatchedValue.Create(Expression, TypeName, EvalResult), ' +
    'SuggestedLeft, SuggestedTop);' );

end;

procedure TTestDebugVisualizerCore.Generate_TypedTextIsNotExpanded;
begin

  var rSpec         := CompleteSpec( vkExternalViewer );
  rSpec.Name        := 'Bob''s {{DisplayName}} viewer';
  rSpec.ShowCode    := '// {{VisualizerClass}} stays'#13#10'Result := nil;';
  rSpec.CreateFrame := False;
  var sText         := FileText( GenerateDebugVisualizer( rSpec ), 'StringsVisualizerImpl.pas' );
  Assert.Contains( sText, '  // {{VisualizerClass}} stays' + sLineBreak + '  Result := nil;' );
  Assert.Contains( sText, '  cDisplayName = ''Bob''''s {{DisplayName}} viewer'';' );
  Assert.Contains( sText, '// Bob''s {{DisplayName}} viewer: a debugger visualizer' );
  Assert.DoesNotContain( sText, 'TStringsVisualizerFrame', 'no frame unit used' );

end;

procedure TTestDebugVisualizerCore.Generate_FrameUnit;
begin

  var rSpec         := CompleteSpec( vkExternalViewer );
  rSpec.BaseName    := 'Acme.Strings';
  var raFiles       := GenerateDebugVisualizer( rSpec );
  var sText         := FileText( raFiles, 'Acme.StringsFrame.pas' );
  Assert.StartsWith( 'unit Acme.StringsFrame;' + sLineBreak, sText );
  Assert.Contains( sText, 'made by DDevExtensions'' Debug' + sLineBreak + '// Visualizer Wizard.' );
  Assert.Contains( sText, '  TAcmeStringsFrame = class(TFrame, IOTADebuggerVisualizerExternalViewerUpdater)' );
  Assert.Contains( sText, '  TAcmeStringsViewerWindow = class(TInterfacedObject, INTACustomDockableForm)' );
  Assert.Contains( sText, '  cWindowIdentifier = ''DDevExtVisualizer_AcmeStrings'';' );
  Assert.Contains( sText, '  Result := cWindowIdentifier;' );
  Assert.Contains( sText, '  Result := ''Strings Visualizer'' + '' - '' + FValue.Expression;' );
  // The entry point is the unit's own routine, taking the value as one record
  Assert.Contains( sText, 'function OpenViewer(const AValue: TWatchedValue; ALeft, ATop: Integer): ' +
    'IOTADebuggerVisualizerExternalViewerUpdater;' );
  Assert.Contains( sText, '  FViewer := AFrame as TAcmeStringsFrame;' + sLineBreak + '  FViewer.Display(FValue);' );
  Assert.Contains( sText, '  Display(TWatchedValue.Create(Expression, TypeName, EvalResult));' );
  Assert.Contains( sText, '    LTheming.ApplyTheme(LForm);' );
  Assert.Contains( sText, '    FOnClosed := nil;' + sLineBreak + '    LClosed();' );
  Assert.DoesNotContain( sText, 'Evaluate' );
  Assert.DoesNotContain( sText, 'System.Diagnostics' );
  // The open viewers are listed, and closed before the package unloads: their code is in it
  Assert.Contains( sText, 'procedure CloseAllViewers;' + sLineBreak + sLineBreak + 'implementation' );
  Assert.Contains( sText, '  inherited;' + sLineBreak + '  GViewers.Add(Self);' );
  Assert.Contains( sText, '  GViewers.Remove(Self);' + sLineBreak + '  inherited;' );
  Assert.Contains( sText, '        var LForm := GetParentForm(LViewer, False);' + sLineBreak + '        LForm.Free;' );
  // One that cannot be closed keeps its code: the package is loaded a second time and the Messages view says so
  Assert.Contains( sText, 'if (LReason = '''') and ((GViewers.Count > 0) or ViewerOnScreen) then' );
  Assert.Contains( sText, '  if LReason <> '''' then' + sLineBreak + '    KeepPackageLoaded(LReason);' );
  Assert.Contains( sText, '  if LoadLibrary(PChar(GetModuleName(HInstance))) = 0 then' );
  Assert.Contains( sText, '    LMessages.AddTitleMessage(''Strings Visualizer'' + '': '' + sPackageKept + AReason);' );
  Assert.Contains( sText, 'initialization' + sLineBreak + '  GViewers := TList<TAcmeStringsFrame>.Create;' );
  Assert.Contains( sText, '  if GViewers.Count = 0 then' + sLineBreak + '    FreeAndNil(GViewers);' );
  Assert.DoesNotContain( sText, '{{' );
  var sForm         := FileText( raFiles, 'Acme.StringsFrame.dfm' );
  Assert.StartsWith( 'object fmAcmeStrings: TAcmeStringsFrame' + sLineBreak, sForm );
  Assert.Contains( sForm, '  object ValueMemo: TMemo' );

  // The Evaluate variant
  rSpec.FrameEvaluates := True;
  sText             := FileText( GenerateDebugVisualizer( rSpec ), 'Acme.StringsFrame.pas' );
  Assert.Contains( sText, '    function Evaluate(const AExpression: string; out AValue: string): Boolean;' );
  Assert.Contains( sText, '  TAcmeStringsEvaluateNotifier = class(TNotifierObject, IOTAThreadNotifier, ' +
    'IOTAThreadNotifier160)' );
  Assert.DoesNotContain( sText, 'CurrentProcess.CurrentThread', 'no chained debugger call' );
  Assert.Contains( sText, '  LProcess := LDebugger.CurrentProcess;' );
  Assert.Contains( sText, '  LThread := LProcess.CurrentThread;' );
  // A value as long as the buffer was cut by the debugger: marked, as Watch Property Groups does
  Assert.Contains( sText, '  cEvaluateBufferChars = 65536;' );
  Assert.Contains( sText, '  SetLength(LBuffer, cEvaluateBufferChars);' );
  Assert.Contains( sText, '        if Length(AValue) >= High(LBuffer) then' + sLineBreak +
    '          AValue := AValue + sValueCut;' );
  Assert.AreEqual( 2, Integer( Length( sText.Split( [ 'Pointer(LThread) := nil;' ] ) ) ) - 1, 'dropped on both paths' );
  // The notifier is taken off however the wait ends, but never on a thread the IDE has freed
  Assert.Contains( sText, '        finally' );
  Assert.Contains( sText, '          if LAlive then' + sLineBreak + '            LThread.RemoveNotifier(LIndex)' + sLineBreak +
    '          else' );
  Assert.Contains( sText, '              Sleep(1);', 'the wait leaves the processor alone' );
  Assert.Contains( sText, '          AValue := sTimedOut;' );
  // Only the awaited expression's result is taken, however the debugger spaces it; another's ends the wait with a
  // reason instead of leaving the IDE waiting for the time limit
  Assert.Contains( sText, 'TAcmeStringsEvaluateNotifier.Create(AExpression);' );
  Assert.Contains( sText, '  if FDone then' + sLineBreak + '    Exit;' + sLineBreak + '  FDone := True;' );
  Assert.Contains( sText, '  if (LExpression = '''') or SameText(LExpression, FAwaited) then' );
  Assert.Contains( sText, '    FResult := sOtherResult + ExprStr;' );
  Assert.Contains( sText, '  FAwaited := WithoutSpaces(AExpression);' );
  Assert.Contains( sText, '  var LExpression := WithoutSpaces(ExprStr);' );
  Assert.Contains( sText, '  cEvaluateTimeout = 10000;' );
  Assert.Contains( sText, 'not LNotifier.Done and (LClock.ElapsedMilliseconds < cEvaluateTimeout) do' );
  Assert.Contains( sText, 'System.Diagnostics,' );
  Assert.Contains( sText, 'function DebugThreadAlive(const AProcessId, AThreadId: Cardinal): Boolean;' );
  Assert.DoesNotContain( sText, '{{' );

end;

procedure TTestDebugVisualizerCore.Generate_Package;
begin

  var rSpec         := CompleteSpec( vkValueReplacer );
  rSpec.PackageDescription := 'Bob''s visualizers';
  var sText         := FileText( GenerateDebugVisualizer( rSpec ), 'StringsVisualizerPackage.dpk' );
  Assert.StartsWith( 'package StringsVisualizerPackage;' + sLineBreak, sText );
  Assert.Contains( sText, 'made by DDevExtensions'' Debug Visualizer Wizard.' );
  Assert.Contains( sText, '{$DESCRIPTION ''Bob''''s visualizers''}' );
  Assert.Contains( sText, '{$DESIGNONLY}' );
  Assert.DoesNotContain( sText, 'IMAGEBASE' );
  Assert.Contains( sText, '{$LIBSUFFIX AUTO}' );
  Assert.Contains( sText, 'requires' + sLineBreak + '  designide,' + sLineBreak + '  rtl;' );
  Assert.Contains( sText, 'contains' + sLineBreak + '  StringsVisualizerImpl in ''StringsVisualizerImpl.pas'';' );
  sText             := FileText( GenerateDebugVisualizer( CompleteSpec( vkBoth ) ), 'StringsVisualizerPackage.dpk' );
  Assert.Contains( sText, 'requires' + sLineBreak + '  designide,' + sLineBreak + '  vcl,' + sLineBreak + '  rtl;' );
  Assert.Contains( sText, '  StringsVisualizerImpl in ''StringsVisualizerImpl.pas'',' + sLineBreak +
    '  StringsVisualizerFrame in ''StringsVisualizerFrame.pas'' {fmStringsVisualizer: TFrame};' );
  Assert.DoesNotContain( sText, '{{' );

end;

procedure TTestDebugVisualizerCore.Generate_SubstitutionIsOnePass;
begin

  // Every text the user types, each holding a token of the templates: none may be taken for one
  var rSpec         := CompleteSpec( vkBoth );
  rSpec.Description := 'Shows {{UnitName}} and {{Description}}';
  rSpec.MenuText    := 'Show {{ViewerClass}}';
  rSpec.ReplacementCode := 'Result := ''{{VisualizerClass}}'';';
  rSpec.PackageDescription := '{{PackageName';
  var raFiles       := GenerateDebugVisualizer( rSpec );
  var sText         := FileText( raFiles, 'StringsVisualizerImpl.pas' );
  Assert.StartsWith( 'unit StringsVisualizerImpl;' + sLineBreak, sText, 'the template''s own token is replaced' );
  Assert.Contains( sText, '  cDescription = ''Shows {{UnitName}} and {{Description}}'';' );
  Assert.Contains( sText, '  cMenuCaption = ''Show {{ViewerClass}}'';' );
  Assert.Contains( sText, '  Result := ''{{VisualizerClass}}'';' );
  Assert.Contains( FileText( raFiles, 'StringsVisualizerPackage.dpk' ), '{$DESCRIPTION ''{{PackageName''}' );

  // A token name as the whole of a typed text, which a second pass would replace
  rSpec             := CompleteSpec( vkExternalViewer );
  rSpec.Name        := '{{Identifier}}';
  raFiles           := GenerateDebugVisualizer( rSpec );
  Assert.Contains( FileText( raFiles, 'StringsVisualizerImpl.pas' ), '  cDisplayName = ''{{Identifier}}'';' );
  Assert.Contains( FileText( raFiles, 'StringsVisualizerFrame.pas' ),
    '  Result := ''{{Identifier}}'' + '' - '' + FValue.Expression;' );

end;

procedure TTestDebugVisualizerCore.Generate_NoTokenLeftInAnyFile;
begin

  var iFiles        := 0;
  for var eKind := Low( TVisualizerKind ) to High( TVisualizerKind ) do
    for var bFrame := False to True do
      for var bEvaluate := False to True do
      begin
        var rSpec   := CompleteSpec( eKind );
        rSpec.CreateFrame := bFrame;
        rSpec.FrameEvaluates := bEvaluate;
        if not bFrame then rSpec.ShowCode := 'Result := nil;';
        for var rFile in GenerateDebugVisualizer( rSpec ) do
        begin
          Inc( iFiles );
          var sWhich := Format( '%s, kind %d, frame %s, evaluate %s', [ rFile.FileName, Ord( eKind ),
            BoolToStr( bFrame, True ), BoolToStr( bEvaluate, True ) ] );
          Assert.IsFalse( rFile.Text.Contains( '{{' ) or rFile.Text.Contains( '}}' ), 'a token left in ' + sWhich );
          Assert.IsFalse( TRegEx.IsMatch( rFile.Text, '%[A-Z]+%' ), 'a token of the old scheme in ' + sWhich );
        end;
      end;
  // Replacer: 2 files in each of 4; viewer and both: 2 without the frame ( twice ), 4 with it ( twice )
  Assert.AreEqual( 32, iFiles, 'every file of every variant was looked at' );

end;

procedure TTestDebugVisualizerCore.ViewerWindowIdentifier_OursAndPlain;
begin

  var rSpec         := CompleteSpec( vkExternalViewer );
  Assert.AreEqual( 'DDevExtVisualizer_StringsVisualizer', ViewerWindowIdentifier( rSpec ) );
  // A dotted file name: the dots go, so the identifier stays a plain name
  rSpec.BaseName    := ' Acme.Strings ';
  Assert.AreEqual( 'DDevExtVisualizer_AcmeStrings', ViewerWindowIdentifier( rSpec ) );
  Assert.IsTrue( IsPascalIdentifier( ViewerWindowIdentifier( rSpec ) ), 'a plain identifier' );
  // The visualizer's own identifier is the user's: prefix and identifier joined by a dot
  Assert.AreEqual( 'Acme.StringsVisualizer', VisualizerIdentifier( rSpec ) );
  var sFrame        := FileText( GenerateDebugVisualizer( rSpec ), 'Acme.StringsFrame.pas' );
  Assert.Contains( sFrame, '  cWindowIdentifier = ''DDevExtVisualizer_AcmeStrings'';' );
  Assert.DoesNotContain( sFrame, 'DebugVisualizer''', 'no identifier ending in DebugVisualizer' );

end;

procedure TTestDebugVisualizerCore.DefaultVisualizerFolder_ProjectOrDocuments;
begin

  Assert.AreEqual( 'C:\Work\App', DefaultVisualizerFolder( 'C:\Work\App\App.dproj', 'C:\Users\Me\Documents' ) );
  Assert.AreEqual( 'C:\Users\Me\Documents\Embarcadero\Studio\Projects', DefaultVisualizerFolder( '',
    'C:\Users\Me\Documents' ) );
  Assert.AreEqual( 'C:\Users\Me\Documents\Embarcadero\Studio\Projects', DefaultVisualizerFolder( '  ',
    'C:\Users\Me\Documents' ), 'blank is no project' );

end;

procedure TTestDebugVisualizerCore.WriteFiles_FolderEncodingAndFailures;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  var sMissing      := TPath.Combine( FFolder, 'new\deeper' );
  Assert.WillRaiseWithMessage(
    procedure
    begin
      WriteVisualizerFiles( sMissing, raFiles, False );
    end, EDebugVisualizerError, 'The folder ' + sMissing + ' does not exist' );
  Assert.IsFalse( TDirectory.Exists( sMissing ), 'not made' );
  Assert.AreEqual( 0, Integer( Length( ExistingVisualizerFiles( sMissing, raFiles ) ) ) );

  WriteVisualizerFiles( sMissing, raFiles, True );
  var naPas         := TFile.ReadAllBytes( TPath.Combine( sMissing, 'StringsVisualizerImpl.pas' ) );
  Assert.AreEqual( Integer( $EF ), Integer( naPas[ 0 ] ), 'source has a BOM' );
  Assert.AreEqual( Integer( $BB ), Integer( naPas[ 1 ] ) );
  Assert.AreEqual( Integer( $BF ), Integer( naPas[ 2 ] ) );
  Assert.AreEqual( raFiles[ 0 ].Text, TEncoding.UTF8.GetString( naPas, 3, Length( naPas ) - 3 ), 'source as generated' );
  var naDfm         := TFile.ReadAllBytes( TPath.Combine( sMissing, 'StringsVisualizerFrame.dfm' ) );
  Assert.AreEqual( Integer( Ord( 'o' ) ), Integer( naDfm[ 0 ] ), 'form without a BOM' );
  Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( sMissing, '*.dvtmp' ) ) ), 'no temporary file left' );
  Assert.AreEqual( Integer( Length( raFiles ) ), Integer( Length( ExistingVisualizerFiles( sMissing, raFiles ) ) ),
    'all exist' );

  // A read-only target: refused before anything is written, named, and every file left as it was
  var sFramePas     := TPath.Combine( sMissing, 'StringsVisualizerFrame.pas' );
  TFile.WriteAllText( sFramePas, 'old' );
  var sImplPas      := TPath.Combine( sMissing, 'StringsVisualizerImpl.pas' );
  TFile.WriteAllText( sImplPas, 'old impl' );
  Assert.IsTrue( SetFileAttributes( PChar( sFramePas ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
  var sMessage      := '';
  try
    WriteVisualizerFiles( sMissing, raFiles, False );
  except
    on E: EDebugVisualizerError do sMessage := E.Message;
  end;
  Assert.AreEqual( sFramePas + ' is read-only.  Nothing was changed.', sMessage );
  Assert.AreEqual( 'old', TFile.ReadAllText( sFramePas ), 'left as it was' );
  Assert.AreEqual( 'old impl', TFile.ReadAllText( sImplPas ), 'the file before it left as it was' );
  Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( sMissing, '*.dvtmp' ) ) ),
    'no temporary file left on failure' );

end;

function TTestDebugVisualizerCore.WriteVariants( const ARoot: string ): TArray<string>;
var
  saPackages        : TArray<string>;

  procedure WriteOne( const ASpec: TDebugVisualizerSpec; const AMaxLine: Integer = 160 );
  begin

    var sFolder     := TPath.Combine( ARoot, ASpec.BaseName );
    var raFiles     := GenerateDebugVisualizer( ASpec );
    // The estate's line limit holds for the generated code too
    for var rFile in raFiles do
      for var sLine in rFile.Text.Split( [ sLineBreak ] ) do
        Assert.IsTrue( Length( sLine ) <= AMaxLine, Format( '%s has a line over %d characters: %s', [ rFile.FileName,
          AMaxLine, sLine ] ) );
    Assert.AreEqual( 0, Integer( Length( WriteVisualizerFiles( sFolder, raFiles, True ) ) ), 'no backup left' );
    Assert.AreEqual( Integer( Length( raFiles ) ), Integer( Length( ExistingVisualizerFiles( sFolder, raFiles ) ) ),
      ASpec.BaseName );
    saPackages      := saPackages + [ TPath.Combine( sFolder, ASpec.PackageName + '.dpk' ) ];

  end;

begin

  saPackages        := [ ];
  for var eKind := Low( TVisualizerKind ) to High( TVisualizerKind ) do
    for var bFrame := False to True do
      for var bEvaluate := False to True do
      begin
        if bEvaluate and not bFrame then Continue;
        var rSpec   := CompleteSpec( eKind );
        rSpec.CreateFrame := bFrame;
        rSpec.FrameEvaluates := bEvaluate;
        if not bFrame then rSpec.ShowCode := 'Result := nil;';
        rSpec.BaseName := Format( 'V%d%d%d', [ Ord( eKind ), Ord( bFrame ), Ord( bEvaluate ) ] );
        rSpec.VisualizerClassName := 'T' + rSpec.BaseName + 'Visualizer';
        rSpec.PackageName := rSpec.BaseName + 'Package';
        WriteOne( rSpec );
      end;

  // Awkward names: every text the user types goes into a literal, a comment or a directive
  var rSpec         := CompleteSpec( vkBoth );
  rSpec.Name        := 'Zähler''s <&> {Ü} %NAME% {{UnitName}}';
  rSpec.Description := 'Ähm <&> } '' %';
  rSpec.MenuText    := 'Show &Zähler <&>';
  rSpec.IdentifierPrefix := 'Äcme';
  rSpec.Identifier  := 'Zähler<&>';
  rSpec.VisualizerClassName := 'TZählerVisualizer';
  rSpec.TypeNames   := [ 'TList<T>', 'TArray<Byte>', 'TDictionary<,>' ];
  rSpec.FrameEvaluates := True;
  rSpec.BaseName    := 'Zaehler';
  rSpec.PackageName := 'ZählerPackage';
  rSpec.PackageDescription := PackageDescriptionFromName( rSpec.Name );
  WriteOne( rSpec );

  // Long texts: each once went whole on one source line, which the compiler refuses past 1023 characters ( F2069 ).  The
  // names, and a name's escaped ampersands in a comment, are as long as the wizard takes
  rSpec.Name        := StringOfChar( '&', 150 );
  rSpec.Description := StringOfChar( 'd', 5000 ) + #13#10 + StringOfChar( '''', 2000 );
  rSpec.MenuText    := StringOfChar( 'm', 2000 );
  rSpec.Identifier  := StringOfChar( 'i', 1500 );
  rSpec.VisualizerClassName := 'T' + StringOfChar( 'c', 149 );
  rSpec.TypeNames   := [ 'TList<' + StringOfChar( 'L', 1500 ) + '>' ];
  for var iType := 1 to 250 do
    rSpec.TypeNames := rSpec.TypeNames + [ 'TType' + iType.ToString ];
  rSpec.BaseName    := 'LongTexts';
  rSpec.PackageName := 'LongTextsPackage';
  rSpec.PackageDescription := StringOfChar( 'p', 255 );
  WriteOne( rSpec, 1023 );
  Result            := saPackages;

end;

procedure TTestDebugVisualizerCore.AllVariants_GenerateAndWrite;
begin

  var sRoot         := GetEnvironmentVariable( 'DDEVEXT_DV_KEEP' );
  if sRoot = '' then sRoot := FFolder;
  // Replacer: frame ignored, so 3 variants each; viewer and both: no frame, frame, frame with Evaluate; one awkward;
  // one of long texts
  Assert.AreEqual( 11, Integer( Length( WriteVariants( sRoot ) ) ) );

end;

procedure TTestDebugVisualizerCore.AllVariants_CompileWithDcc64;
begin

  var sStudio       := GetEnvironmentVariable( 'BDS' );
  if sStudio = '' then sStudio := 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
  var sCompiler     := TPath.Combine( sStudio, 'bin\dcc64.exe' );
  var saPackages    := WriteVariants( FFolder );
  // This suite runs where Delphi 13 is installed: a missing compiler is a failure, never a silent pass
  if not TFile.Exists( sCompiler ) then
    Assert.Fail( 'NOT COMPILED: dcc64 was looked for at ' + sCompiler + ' ( from BDS, else Delphi 13''s default ' +
      'folder ) and is not there, so the ' + IntToStr( Length( saPackages ) ) + ' generated packages were not ' +
      'compiled' );

  var sLib          := TPath.Combine( sStudio, 'lib\win64\release' );
  var sInclude      := TPath.Combine( sStudio, 'include' );
  for var sPackage in saPackages do
  begin
    var sFolder     := TPath.GetDirectoryName( sPackage );
    var sOutput     := TPath.Combine( sFolder, 'dcc64.txt' );
    // The units and resources from the library folder; every output beside the package
    var sCommand    := Format( 'cmd.exe /s /c ""%0:s" -B -Q -W+ -H+ -U"%1:s" -I"%2:s" -R"%1:s" -LE"%3:s" ' +
      '-LN"%3:s" -NU"%3:s" "%4:s" > "%5:s" 2>&1"', [ sCompiler, sLib, sInclude, sFolder, sPackage, sOutput ] );
    var rStartup    : TStartupInfo;
    var rProcess    : TProcessInformation;
    FillChar( rStartup, SizeOf( rStartup ), 0 );
    rStartup.cb     := SizeOf( rStartup );
    rStartup.dwFlags := STARTF_USESHOWWINDOW;
    rStartup.wShowWindow := SW_HIDE;
    UniqueString( sCommand );
    Assert.IsTrue( CreateProcess( nil, PChar( sCommand ), nil, nil, False, CREATE_NO_WINDOW, nil, PChar( sFolder ),
      rStartup, rProcess ), 'dcc64 started: ' + SysErrorMessage( Winapi.Windows.GetLastError ) );
    var iExitCode   : DWORD := 1;
    try
      Assert.AreEqual( WAIT_OBJECT_0, WaitForSingleObject( rProcess.hProcess, 120000 ), 'dcc64 finished in time' );
      Assert.IsTrue( GetExitCodeProcess( rProcess.hProcess, iExitCode ), 'exit code read' );
    finally
      CloseHandle( rProcess.hThread );
      CloseHandle( rProcess.hProcess );
    end;
    var sText       := TFile.ReadAllText( sOutput, TEncoding.Default );
    Assert.AreEqual( 0, Integer( iExitCode ), sPackage + ' compiles: ' + sText );
    Assert.IsFalse( sText.Contains( ' Warning: ' ) or sText.Contains( ' Hint: ' ) or sText.Contains( ' Error: ' ),
      sPackage + ' compiles clean: ' + sText );
  end;

end;

procedure TTestDebugVisualizerCore.IsOpenGenericType_OnlyOpenParameters;
begin

  Assert.IsTrue( IsOpenGenericType( 'TList<T>' ) );
  Assert.IsTrue( IsOpenGenericType( 'TList<>' ) );
  Assert.IsTrue( IsOpenGenericType( ' TDictionary<K, V> ' ) );
  Assert.IsTrue( IsOpenGenericType( 'TDictionary<,>' ) );
  Assert.IsFalse( IsOpenGenericType( 'TArray<Byte>' ), 'a concrete type' );
  Assert.IsFalse( IsOpenGenericType( 'TDictionary<K, string>' ), 'one real argument' );
  Assert.IsFalse( IsOpenGenericType( 'TList<TList<T>>' ), 'a nested argument' );
  Assert.IsFalse( IsOpenGenericType( 'TStrings' ), 'not generic' );
  Assert.IsFalse( IsOpenGenericType( '<T>' ), 'no type name' );
  Assert.IsFalse( IsOpenGenericType( 'TList<T' ), 'unclosed' );
  // Delphi's own spelling
  Assert.IsTrue( IsOpenGenericType( 'TDictionary<TKey, TValue>' ), 'the RTL''s dictionary' );
  Assert.IsTrue( IsOpenGenericType( 'TPair<TKey,TValue>' ) );
  Assert.IsTrue( IsOpenGenericType( 'TFunc<T1,T2,TResult>' ) );
  Assert.IsTrue( IsOpenGenericType( 'TFunc<TResult>' ) );
  Assert.IsFalse( IsOpenGenericType( 'TList<TStrings>' ), 'a class starts with T too' );
  Assert.IsFalse( IsOpenGenericType( 'TDictionary<TKey, TStrings>' ), 'one real argument' );
  Assert.IsFalse( IsOpenGenericType( 'TList<TValue>' ), 'System.Rtti''s type' );
  var rSpec         := CompleteSpec( vkValueReplacer );
  rSpec.TypeNames   := [ 'TArray<Byte>', 'TList<>', 'TStrings' ];
  Assert.Contains( FileText( GenerateDebugVisualizer( rSpec ), 'StringsVisualizerImpl.pas' ),
    '  cGenericTypes: array [0 .. 2] of Boolean = (False, True, False);' );

end;

procedure TTestDebugVisualizerCore.Problems_DirectiveAndFormFileCharacters;
begin

  var rSpec         := CompleteSpec( vkBoth );
  rSpec.PackageDescription := 'My {visualizer}';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The package description holds a }', vsOutput ), '}' );
  rSpec.PackageDescription := 'Bob''s <&> {Ü visualizer';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'quotes, <, &, { and non-ASCII are fine' );
  Assert.AreEqual( 'My visualizer', PackageDescriptionFromName( ' My }visualizer} ' ) );
  Assert.AreEqual( 'Zähler <&> {Ü', PackageDescriptionFromName( 'Zähler <&> {Ü}' ) );
  rSpec.CreatePackage := False;
  rSpec.PackageDescription := 'x}';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ),
    'no package: its description is not used' );

  rSpec             := CompleteSpec( vkExternalViewer );
  rSpec.BaseName    := 'Zähler';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The file name Zähler holds a letter outside ASCII',
    vsOutput ), 'the form file takes its names from it' );
  rSpec.CreateFrame := False;
  rSpec.ShowCode    := 'Result := nil;';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ),
    'no frame: the units are UTF-8 with a BOM' );

end;

procedure TTestDebugVisualizerCore.WriteFiles_MidSetFailureRestoresAll;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  // The first file replaces one of the user's, the second is new, the third is locked
  var sImpl         := TPath.Combine( FFolder, 'StringsVisualizerImpl.pas' );
  var sFramePas     := TPath.Combine( FFolder, 'StringsVisualizerFrame.pas' );
  var sDfm          := TPath.Combine( FFolder, 'StringsVisualizerFrame.dfm' );
  var sOwnTemp      := sImpl + '.tmp';
  TFile.WriteAllText( sImpl, 'old impl' );
  TFile.WriteAllText( sDfm, 'old form' );
  TFile.WriteAllText( sOwnTemp, 'mine' );
  var sMessage      := '';
  var oLock         := TFileStream.Create( sDfm, fmOpenRead or fmShareDenyNone );
  try
    try
      WriteVisualizerFiles( FFolder, raFiles, False );
    except
      on E: EDebugVisualizerError do sMessage := E.Message;
    end;
  finally
    oLock.Free;
  end;
  Assert.StartsWith( sDfm + ' could not be written: ', sMessage );
  Assert.EndsWith( '.  Nothing was changed.', sMessage );
  Assert.AreEqual( 'old impl', TFile.ReadAllText( sImpl ), 'the replaced file put back' );
  Assert.IsFalse( TFile.Exists( sFramePas ), 'the new file taken out' );
  Assert.AreEqual( 'old form', TFile.ReadAllText( sDfm ), 'the locked file as it was' );
  Assert.AreEqual( 'mine', TFile.ReadAllText( sOwnTemp ), 'the user''s own .tmp untouched' );
  Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( FFolder, '*.dvtmp' ) ) ),
    'no temporary or backup file left' );
  Assert.IsFalse( TFile.Exists( TPath.Combine( FFolder, 'StringsVisualizerPackage.dpk' ) ), 'nothing after it' );

  // Unlocked, the same set goes through and replaces them all
  Assert.AreEqual( 0, Integer( Length( WriteVisualizerFiles( FFolder, raFiles, False ) ) ), 'no backup left' );
  Assert.AreEqual( raFiles[ 2 ].Text, TFile.ReadAllText( sDfm, TEncoding.UTF8 ), 'the form replaced' );
  Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( FFolder, '*.dvtmp' ) ) ), 'no backup left after success' );

end;

procedure TTestDebugVisualizerCore.WriteFiles_HeldFileNamesTheKeptBackup;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  var sImpl         := TPath.Combine( FFolder, 'StringsVisualizerImpl.pas' );
  var sFramePas     := TPath.Combine( FFolder, 'StringsVisualizerFrame.pas' );
  for var bOtherFailure in [ False, True ] do
  begin
    TFile.WriteAllText( sImpl, 'old impl' );
    var oHeld       : TFileStream := nil;
    var sMessage    := '';
    try
      try
        WriteVisualizerFiles( FFolder, raFiles, False,
          procedure( const APath: string )
          begin
            // Another program opens the first file once it is in place, and lets nobody delete it
            if SameText( APath, sImpl ) then
            begin
              oHeld := TFileStream.Create( sImpl, fmOpenRead or fmShareDenyNone );
              if bOtherFailure then raise EArgumentException.Create( 'injected' );
              // The second cannot be put in place: a folder has its name
              TDirectory.CreateDirectory( sFramePas );
            end;
          end );
      except
        on E: EDebugVisualizerError do sMessage := E.Message;
      end;
    finally
      oHeld.Free;
    end;
    var saKept      := TDirectory.GetFiles( FFolder, '*.dvtmp' );
    Assert.AreEqual( 1, Integer( Length( saKept ) ), 'only the user''s file is left beside the set' );
    Assert.AreEqual( 'old impl', TFile.ReadAllText( saKept[ 0 ] ), 'the user''s file' );
    Assert.Contains( sMessage, saKept[ 0 ], 'the message names it' );
    if bOtherFailure then
      Assert.StartsWith( 'injected', sMessage )
    else
      Assert.StartsWith( sFramePas + ' could not be written: ', sMessage );
    TFile.Delete( saKept[ 0 ] );
    if not bOtherFailure then Assert.IsTrue( RemoveDir( sFramePas ), 'the folder in the way' );
  end;

end;

procedure TTestDebugVisualizerCore.WriteFiles_FileHeldForAMomentIsPutBack;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  var sImpl         := TPath.Combine( FFolder, 'StringsVisualizerImpl.pas' );
  var sFramePas     := TPath.Combine( FFolder, 'StringsVisualizerFrame.pas' );
  TFile.WriteAllText( sImpl, 'old impl' );
  var oImplHeld     : TFileStream := nil;
  var oFrameHeld    : TFileStream := nil;
  var oBothHeld     := TEvent.Create( nil, True, False, '' );
  try
    TConcurrent.Run( [
      procedure
      begin
        Assert.WillRaise(
          procedure
          begin
            WriteVisualizerFiles( FFolder, raFiles, False,
              procedure( const APath: string )
              begin
                if SameText( APath, sImpl ) then
                  oImplHeld := TFileStream.Create( sImpl, fmOpenRead or fmShareDenyNone );
                if not SameText( APath, sFramePas ) then Exit;
                oFrameHeld := TFileStream.Create( sFramePas, fmOpenRead or fmShareDenyNone );
                oBothHeld.SetEvent;
                raise EArgumentException.Create( 'injected' );
              end );
          end, EArgumentException, 'raised as it was: nothing is left to report' );
      end,
      procedure
      begin
        oBothHeld.WaitFor( 5000 );
        Sleep( 60 );
        FreeAndNil( oFrameHeld );
        FreeAndNil( oImplHeld );
      end ], 10000 );
  finally
    oFrameHeld.Free;
    oImplHeld.Free;
    oBothHeld.Free;
  end;
  Assert.AreEqual( 'old impl', TFile.ReadAllText( sImpl ), 'the user''s file is back' );
  Assert.IsFalse( TFile.Exists( sFramePas ), 'the new file taken out' );
  Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( FFolder, '*.dvtmp' ) ) ), 'no copy left' );

end;

procedure TTestDebugVisualizerCore.Problems_FolderCharactersAndLength;
begin

  var rSpec         := CompleteSpec( vkBoth );
  rSpec.Folder      := 'C:\a|b';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The output folder "C:\a|b" holds a character',
    vsOutput ), 'bar' );
  Assert.WillRaise(
    procedure
    begin
      GenerateDebugVisualizer( rSpec );
    end, EDebugVisualizerError, 'refused by the wizard''s own rule, not a path routine' );
  rSpec.Folder      := 'C:\a:b';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The output folder "C:\a:b" holds a character',
    vsOutput ), 'colon past the drive' );
  rSpec.Folder      := 'C:\a'#9'b';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The output folder', vsOutput ), 'control character' );
  rSpec.Folder      := 'C:\' + StringOfChar( 'f', 245 );
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The output folder', vsOutput ), '248 characters' );
  rSpec.Folder      := 'C:\' + StringOfChar( 'f', 244 );
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), '247 characters is allowed' );

end;

procedure TTestDebugVisualizerCore.Problems_DeviceNames;
begin

  var rSpec         := CompleteSpec( vkValueReplacer );
  for var sDevice in [ 'CON', 'prn', 'Aux', 'NUL', 'COM1', 'com9', 'LPT1', 'Lpt9', 'Con.Strings', 'nul.x' ] do
  begin
    rSpec.PackageName := sDevice;
    Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The package name ' + sDevice + ' is a name Windows',
      vsOutput ), sDevice );
  end;
  for var sFine in [ 'COM0', 'COM10', 'Console', 'LPT', 'Nullable' ] do
  begin
    rSpec.PackageName := sFine;
    Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), sFine );
  end;
  rSpec             := CompleteSpec( vkValueReplacer );
  rSpec.BaseName    := 'Aux.Strings';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The file name Aux.Strings starts with a name Windows',
    vsOutput ), 'Aux.StringsImpl.pas opens the device' );

end;

procedure TTestDebugVisualizerCore.Problems_TemplateNameClashes;
begin

  var rSpec         := CompleteSpec( vkBoth );
  rSpec.FrameEvaluates := True;
  for var sName in [ 'BorlandIDEServices', 'Supports', 'IOTADebuggerServices', 'INTACustomDockableForm',
    'TInterfacedObject', 'TList', 'TStopwatch', 'TAcmeOther' ] do
  begin
    rSpec.VisualizerClassName := sName;
    var bClash      := HasProblem( DebugVisualizerProblems( rSpec ), 'The class name ' + sName + ' is a name',
      vsClass );
    Assert.AreEqual( sName <> 'TAcmeOther', bClash, sName );
  end;
  rSpec.VisualizerClassName := 'TAcmeThing';
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'a name the templates do not write' );

  // A name made from the file name: TCustomFrame is a type the frame template names
  rSpec.BaseName    := 'Custom';
  Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The file name Custom makes the name TCustomFrame',
    vsOutput ), 'frame class' );
  rSpec.CreateFrame := False;
  rSpec.ShowCode    := 'Result := nil;';
  Assert.IsFalse( HasProblem( DebugVisualizerProblems( rSpec ), 'The file name Custom makes', vsOutput ),
    'no frame, no frame class' );

  rSpec             := CompleteSpec( vkBoth );
  for var sPackage in [ 'rtl', 'VCL', 'designide', 'ToolsAPI', 'DesignIntf' ] do
  begin
    rSpec.PackageName := sPackage;
    Assert.IsTrue( HasProblem( DebugVisualizerProblems( rSpec ), 'The package name ' + sPackage +
      ' is a package or unit', vsOutput ), sPackage );
  end;

end;

procedure TTestDebugVisualizerCore.WriteFiles_NonIOFailureRestoresAll;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  var sImpl         := TPath.Combine( FFolder, 'StringsVisualizerImpl.pas' );
  var sFramePas     := TPath.Combine( FFolder, 'StringsVisualizerFrame.pas' );
  var sDfm          := TPath.Combine( FFolder, 'StringsVisualizerFrame.dfm' );
  TFile.WriteAllText( sImpl, 'old impl' );
  TFile.WriteAllText( sDfm, 'old form' );

  // Once after the second temporary is written, once after the frame unit is put in place ( the unit before it was
  // already replaced )
  for var sFailAt in [ '.dvtmp#2', sFramePas ] do
  begin
    var iTemporaries := 0;
    Assert.WillRaise(
      procedure
      begin
        WriteVisualizerFiles( FFolder, raFiles, False,
          procedure( const APath: string )
          begin
            if APath.EndsWith( '.dvtmp' ) then Inc( iTemporaries );
            if ( ( sFailAt = '.dvtmp#2' ) and ( iTemporaries = 2 ) ) or SameText( APath, sFailAt ) then
              raise EArgumentException.Create( 'injected' );
          end );
      end, EArgumentException, sFailAt );
    Assert.AreEqual( 'old impl', TFile.ReadAllText( sImpl ), 'the replaced file put back: ' + sFailAt );
    Assert.AreEqual( 'old form', TFile.ReadAllText( sDfm ), 'the form as it was: ' + sFailAt );
    Assert.IsFalse( TFile.Exists( sFramePas ), 'the new file taken out: ' + sFailAt );
    Assert.AreEqual( 0, Integer( Length( TDirectory.GetFiles( FFolder, '*.dvtmp' ) ) ),
      'no temporary or backup left: ' + sFailAt );
  end;

end;

procedure TTestDebugVisualizerCore.WriteFiles_FailureTakesOutTheNewFolders;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  var sThere        := TPath.Combine( FFolder, 'there' );
  TDirectory.CreateDirectory( sThere );
  var sTop          := TPath.Combine( sThere, 'new' );
  var sFolder       := TPath.Combine( sTop, 'deeper' );
  for var sFailAt in [ '.dvtmp', '.dfm' ] do
  begin
    Assert.WillRaise(
      procedure
      begin
        WriteVisualizerFiles( sFolder, raFiles, True,
          procedure( const APath: string )
          begin
            if APath.EndsWith( sFailAt ) then raise EArgumentException.Create( 'injected' );
          end );
      end, EArgumentException, sFailAt );
    Assert.IsFalse( TDirectory.Exists( sTop ), 'the new folders taken out: ' + sFailAt );
    Assert.IsTrue( TDirectory.Exists( sThere ), 'the folder that was there stays: ' + sFailAt );
  end;

  // Another program's file in the new folder: both stay, and the message names the folder
  var sOther        := TPath.Combine( sFolder, 'other.txt' );
  var sMessage      := '';
  try
    WriteVisualizerFiles( sFolder, raFiles, True,
      procedure( const APath: string )
      begin
        TFile.WriteAllText( sOther, 'theirs' );
        raise EArgumentException.Create( 'injected' );
      end );
  except
    on E: EDebugVisualizerError do sMessage := E.Message;
  end;
  Assert.AreEqual( 'theirs', TFile.ReadAllText( sOther ), 'their file untouched' );
  Assert.StartsWith( 'injected.  These could not be put back: ' + sFolder + ' (', sMessage );

  // A folder that cannot be made: a file has the name of one above it
  var sFile         := TPath.Combine( sThere, 'file' );
  TFile.WriteAllText( sFile, 'a file' );
  sMessage          := '';
  try
    WriteVisualizerFiles( TPath.Combine( sFile, 'below' ), raFiles, True );
  except
    on E: EDebugVisualizerError do sMessage := E.Message;
  end;
  Assert.StartsWith( 'The folder ' + TPath.Combine( sFile, 'below' ) + ' could not be made: ', sMessage );

end;

procedure TTestDebugVisualizerCore.WriteFiles_OverLongPathRefused;
begin

  var raFiles       := GenerateDebugVisualizer( CompleteSpec( vkBoth ) );
  // Folder, two separators, StringsVisualizerPackage.dpk ( 28 ) and the 19-character copy suffix: one past 259
  var sFolder       := TPath.Combine( FFolder, StringOfChar( 'd', 259 - Length( FFolder ) - 2 - 28 - 19 + 1 ) );
  var sMessage      := '';
  try
    WriteVisualizerFiles( sFolder, raFiles, True );
  except
    on E: EDebugVisualizerError do sMessage := E.Message;
  end;
  Assert.Contains( sMessage, 'StringsVisualizerPackage.dpk is too long', 'named' );
  Assert.EndsWith( 'Nothing was changed.', sMessage );
  Assert.IsFalse( TDirectory.Exists( sFolder ), 'the folder not made' );

  // One character shorter, it goes through
  sFolder           := TPath.Combine( FFolder, StringOfChar( 'e', 259 - Length( FFolder ) - 2 - 28 - 19 ) );
  Assert.AreEqual( 0, Integer( Length( WriteVisualizerFiles( sFolder, raFiles, True ) ) ), 'at the limit' );

end;

procedure TTestDebugVisualizerCore.SuggestUneditedNames_KeepsUserInput;
begin

  var rSpec         := TDebugVisualizerSpec.New;
  rSpec.Name        := 'P2';
  // Nothing edited, all blank: every name suggested
  var rFilled       := SuggestUneditedNames( rSpec, [ ] );
  Assert.AreEqual( 'TP2Visualizer', rFilled.VisualizerClassName, 'class suggested' );
  Assert.AreEqual( 'P2Visualizer', rFilled.Identifier, 'identifier suggested' );
  Assert.AreEqual( 'P2Visualizer', rFilled.BaseName, 'base name suggested' );
  Assert.AreEqual( 'P2VisualizerPackage', rFilled.PackageName, 'package suggested' );
  Assert.AreEqual( 'P2', rFilled.PackageDescription, 'description suggested' );

  // The user's text is kept, a refused one included
  rSpec.VisualizerClassName := 'BorlandIDEServices';
  rSpec.Folder      := 'C:\a|b';
  rFilled           := SuggestUneditedNames( rSpec, [ nfClass ] );
  Assert.AreEqual( 'BorlandIDEServices', rFilled.VisualizerClassName, 'typed class kept' );
  Assert.AreEqual( 'C:\a|b', rFilled.Folder, 'folder never touched' );
  rFilled           := SuggestUneditedNames( rSpec, [ ] );
  Assert.AreEqual( 'BorlandIDEServices', rFilled.VisualizerClassName, 'not blank: kept even when not marked' );

  // A field the user cleared stays blank; the others still take their suggestion
  rSpec.VisualizerClassName := '';
  rFilled           := SuggestUneditedNames( rSpec, [ nfClass, nfPackageDescription ] );
  Assert.AreEqual( '', rFilled.VisualizerClassName, 'cleared class stays blank' );
  Assert.AreEqual( '', rFilled.PackageDescription, 'cleared description stays blank' );
  Assert.AreEqual( 'P2VisualizerPackage', rFilled.PackageName, 'unedited package still suggested' );

end;

procedure TTestDebugVisualizerCore.OpenModuleNames_PackageAlsoAsProject;
begin

  Assert.AreEqual( 'C:\P\Acme.Pkg.dpk|C:\P\Acme.Pkg.dproj', string.Join( '|', OpenModuleNames( 'C:\P\Acme.Pkg.dpk' ) ) );
  Assert.AreEqual( 'C:\P\A.bFrame.pas', string.Join( '|', OpenModuleNames( 'C:\P\A.bFrame.DFM' ) ) );
  Assert.AreEqual( 'C:\P\AImpl.pas', string.Join( '|', OpenModuleNames( 'C:\P\AImpl.pas' ) ) );

end;

procedure TTestDebugVisualizerCore.Generate_NameEscapedInTheComment;
begin

  var rSpec         := CompleteSpec( vkValueReplacer );
  rSpec.Name        := 'TList<T> & more';
  var sText         := FileText( GenerateDebugVisualizer( rSpec ), 'StringsVisualizerImpl.pas' );
  Assert.Contains( sText, '/// <summary>TList&lt;T&gt; &amp; more.</summary>' );
  Assert.Contains( sText, QuotedStr( 'TList<T> & more' ), 'the name itself is as typed' );

end;

procedure TTestDebugVisualizerCore.PageProblems_OnlyThatPages;
begin

  var rSpec         := CompleteSpec( vkBoth );
  rSpec.Name        := '';
  rSpec.TypeNames   := [ ];
  rSpec.CreateFrame := False;
  rSpec.PackageName := '';
  var raPage        := DebugVisualizerPageProblems( rSpec, vsDetails );
  Assert.AreEqual( 1, Integer( Length( raPage ) ) );
  Assert.AreEqual( 'Give the visualizer''s name', raPage[ 0 ].Text );
  raPage            := DebugVisualizerPageProblems( rSpec, vsClass );
  Assert.AreEqual( 1, Integer( Length( raPage ) ) );
  Assert.AreEqual( 'Add at least one supported type', raPage[ 0 ].Text );
  Assert.AreEqual( 0, Integer( Length( DebugVisualizerPageProblems( rSpec, vsReplacer ) ) ) );
  Assert.AreEqual( 1, Integer( Length( DebugVisualizerPageProblems( rSpec, vsViewer ) ) ) );
  Assert.AreEqual( 1, Integer( Length( DebugVisualizerPageProblems( rSpec, vsOutput ) ) ) );
  Assert.AreEqual( 4, Integer( Length( DebugVisualizerProblems( rSpec ) ) ), 'and all of them together' );

end;

procedure TTestDebugVisualizerCore.PackageProject_RefusedOrNamed;
begin

  var sPackage      := TPath.Combine( FFolder, 'App' );
  Assert.AreEqual( '', PackageProjectProblem( FFolder, 'App' ), 'nothing there' );
  Assert.AreEqual( '', KeptPackageProject( FFolder, 'App' ) );

  TFile.WriteAllText( sPackage + '.dproj', 'x' );
  Assert.StartsWith( sPackage + '.dproj is there already', PackageProjectProblem( FFolder, ' App ' ) );
  Assert.AreEqual( '', KeptPackageProject( FFolder, 'App' ), 'not the package''s' );

  TFile.WriteAllText( sPackage + '.dpk', 'x' );
  Assert.AreEqual( '', PackageProjectProblem( FFolder, 'App' ), 'the package''s own' );
  Assert.AreEqual( sPackage + '.dproj', KeptPackageProject( FFolder, 'App' ) );

  TFile.WriteAllText( TPath.Combine( FFolder, 'Tool.dpr' ), 'x' );
  Assert.Contains( PackageProjectProblem( FFolder, 'Tool' ), 'Tool.dpr is there already' );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestDebugVisualizerCore );

end.
