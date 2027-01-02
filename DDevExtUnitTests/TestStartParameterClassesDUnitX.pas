{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>StartParameterClasses</c>, the reader and writer of the Start Parameters
/// <c>.params</c> files.  It proves that a file macro written by the plug-in reads back as written, that a
/// file written by an older build still reads, and that a parameter's resolved value follows its macros
/// rather than keeping the first value it was resolved to.  Each test works in a fresh temporary folder.
/// </summary>
unit TestStartParameterClassesDUnitX;

interface

uses
  DUnitX.TestFramework, StartParameterClasses;

type
  /// <summary>A temporary folder per test, and the <c>.params</c> files in it.</summary>
  TTestStartParameterFiles = class
  protected
    /// <summary>Temporary folder holding this test's files.</summary>
    FFolder: string;
    /// <summary>The <c>.params</c> file under test.</summary>
    FFileName: string;
    /// <summary>Files written by <c>WriteInclude</c>, so each write gets a time of its own.</summary>
    FWrites: Integer;
    /// <summary>Writes a <c>.params</c> file whose root element holds the given items.</summary>
    /// <param name="AItems">The XML of the items inside <c>&lt;StartParameters&gt;</c>.</param>
    procedure WriteParamsFile( const AItems: string );
    /// <summary>Returns the text of the <c>.params</c> file.</summary>
    /// <returns>The file's text.</returns>
    function ParamsFileText: string;
    /// <summary>Writes another <c>.params</c> file of the test's folder, with a modification time no earlier write
    /// in the test has.</summary>
    /// <param name="AName">The file's name, without a folder.</param>
    /// <param name="AItems">The XML of the items inside <c>&lt;StartParameters&gt;</c>.</param>
    procedure WriteInclude( const AName, AItems: string );
    /// <summary>The full name of a file in the test's folder.</summary>
    /// <param name="AName">The file's name, without a folder.</param>
    /// <returns>The full name.</returns>
    function InFolder( const AName: string ): string;
    /// <summary>The names the list offers, in order.</summary>
    /// <param name="AList">The list.</param>
    /// <returns>The names, separated by commas.</returns>
    function OfferedNames( AList: TStartParamList ): string;
  public
    /// <summary>Initialises COM for MSXML and creates the temporary folder.</summary>
    [ Setup ]
    procedure Setup; virtual;
    /// <summary>Deletes the temporary folder and releases COM.</summary>
    [ TearDown ]
    procedure TearDown; virtual;
  end;

  /// <summary>Tests that <c>.params</c> files round-trip, that resolved parameter values are current, and that the list
  /// follows the disk.</summary>
  [ TestFixture ]
  TTestStartParameterClasses = class( TTestStartParameterFiles )
  public
    /// <summary>
    /// A file macro the plug-in creates is saved with the <c>FromFile</c> attribute the reader looks for, and
    /// loads back as a file macro.  It was saved as <c>FormFile</c>, so it loaded back as a broken value macro.
    /// </summary>
    [ Test ]
    procedure TestNewFileMacroSavedAsFromFile;
    /// <summary>
    /// Changing a loaded file macro's file name changes the file it reads after a save and reload.  The new
    /// name went to <c>FormFile</c> and the old <c>FromFile</c> stayed, so the reload read the old file.
    /// </summary>
    [ Test ]
    procedure TestChangedFileNameSurvivesReload;
    /// <summary>
    /// Turning a loaded file macro into a value macro removes its <c>FromFile</c>, <c>Line</c> and <c>RegEx</c>,
    /// so it reloads as a value macro.  Only <c>FormFile</c> was cleared, so it reloaded as the file macro.
    /// </summary>
    [ Test ]
    procedure TestFileMacroTurnedIntoValueSurvivesReload;
    /// <summary>
    /// A file an older build wrote still reads: a file macro it saved with only <c>FormFile</c> loads as that
    /// file macro, and the junk <c>FormFile</c> beside a real <c>FromFile</c> is dropped at the next save.
    /// </summary>
    [ Test ]
    procedure TestOlderBuildsFormFileStillReads;
    /// <summary>
    /// A node with both attributes was last saved by an older build ( this build drops <c>FormFile</c> when it saves ),
    /// which wrote a changed file name to <c>FormFile</c> and left the old <c>FromFile</c> beside it: the newer
    /// <c>FormFile</c> is read, not the stale <c>FromFile</c>.
    /// </summary>
    [ Test ]
    procedure TestOlderBuildsNewerFormFileWins;
    /// <summary>
    /// An older build that turned a file macro into text kept the stale <c>FormFile</c> beside the new text when the
    /// node had no <c>FromFile</c>: it loads as the value macro, without a load error, and is not revived as the old
    /// file macro.  An older build always saves a file macro with no text.
    /// </summary>
    [ Test ]
    procedure TestOlderBuildsStaleFormFileBesideTextIsAValue;
    /// <summary>
    /// A parameter's resolved value follows the file its macro reads: after the file changes, the next
    /// <c>ResolvedValue</c> gives the new content.  It was cached at first use and never refreshed.
    /// </summary>
    [ Test ]
    procedure TestResolvedValueFollowsMacroFile;
    /// <summary>
    /// A parameter's resolved value follows its own <c>Value</c>: setting a new value changes the next
    /// <c>ResolvedValue</c>.  The cached first value was returned instead.
    /// </summary>
    [ Test ]
    procedure TestResolvedValueFollowsNewValue;
    /// <summary>
    /// A macro can be renamed when its value equals its old name.  <c>SetName</c> compared the value with the old
    /// name instead of the new name with it, so that rename was skipped.
    /// </summary>
    [ Test ]
    procedure TestRenameMacroWhoseValueIsItsName;

    /// <summary>
    /// An include whose file does not exist at load is read once the file has been created.  <c>Reload</c> skipped a
    /// list that had never read a file, so a new <c>.params.local</c> stayed unseen and was then overwritten.
    /// </summary>
    [ Test ]
    procedure TestReloadReadsAnIncludeCreatedLater;
    /// <summary>
    /// An include that could not be parsed is read again once it has been corrected, and so is everything declared
    /// after it: the failed load had left the root list looking up to date.
    /// </summary>
    [ Test ]
    procedure TestReloadReadsARepairedIncludeAndWhatFollowsIt;
    /// <summary>
    /// A file deleted since it was read no longer contributes its parameters, so the list never offers ( or writes
    /// back ) what the user has removed.
    /// </summary>
    [ Test ]
    procedure TestReloadDropsADeletedInclude;
    /// <summary>A list never read from a file refuses to replace an existing one, whose content it does not hold.
    /// </summary>
    [ Test ]
    procedure TestSaveRefusesAFileItDidNotRead;
    /// <summary>A file edited after the list read it is not overwritten: the edit would be lost.</summary>
    [ Test ]
    procedure TestSaveRefusesAFileChangedSinceItWasRead;
    /// <summary>A file that cannot be replaced ( read-only ) keeps its content, the save raises, and no temporary file
    /// is left beside it: the write goes to a temporary file first.</summary>
    [ Test ]
    procedure TestFailedSaveLeavesTheFileAndNoTemporaryFile;

    /// <summary>A macro of an include whose <c>Condition</c> is false is not used; it replaced the real value for
    /// everybody.</summary>
    [ Test ]
    procedure TestMacroOfAnInactiveIncludeIsNotUsed;
    /// <summary>A <c>Force</c> include whose <c>Condition</c> is false may be missing: it is not wanted.</summary>
    [ Test ]
    procedure TestInactiveForcedIncludeMayBeMissing;
    /// <summary>A <c>Force</c> include that was not wanted at load is reported as missing once its <c>Condition</c>
    /// holds, although no <c>.params</c> file has changed.</summary>
    [ Test ]
    procedure TestForcedIncludeIsReportedOnceItsConditionHolds;
    /// <summary>A condition is evaluated afresh at each <c>Reload</c>, also when no <c>.params</c> file changed: the
    /// first result was kept until one did.</summary>
    [ Test ]
    procedure TestConditionFollowsTheDiskAtEachReload;
    /// <summary>A name declared twice is listed once, with the declaration that <c>FindParam</c> uses ( the last ):
    /// both were listed, and the first, overridden one was run.</summary>
    [ Test ]
    procedure TestOverriddenParameterIsListedOnceAsItsOverride;
    /// <summary>A macro that is a whole file does not end in the file's line break, which split the command line.
    /// </summary>
    [ Test ]
    procedure TestWholeFileMacroHasNoTrailingLineBreak;
    /// <summary>A name no macro declares is looked for once in each include.  Every include that missed searched all those
    /// before it again, so the time doubled with each one: 28 of them took over ten seconds.</summary>
    [ Test ]
    procedure TestUnknownNameIsLookedForOncePerInclude;
    /// <summary>A macro of the file above, declared before the <c>Include</c>, is found from inside the included file; one
    /// declared after it is not.</summary>
    [ Test ]
    procedure TestIncludedFileSeesTheMacrosBeforeIt;
    /// <summary>A macro's file with no byte-order mark is read as UTF-8 when it is valid UTF-8, and as ANSI when it is not.
    /// It was always read as ANSI, which garbled accented letters.</summary>
    [ Test ]
    procedure TestFileMacroReadsUtf8WithoutAMark;
    /// <summary>What the Create commands write is a valid file, and the <c>.params</c> one includes the personal file.
    /// </summary>
    [ Test ]
    procedure TestNewFilesAreValid;
    /// <summary>An included file that cannot be read ( broken XML, another kind of file, one that includes itself ) is reported
    /// with its name, and what stands after its Include is still offered.  It ended the load, so those were lost.</summary>
    /// <param name="AContent">What the included file holds.</param>
    [ Test ]
    [ NamedTestCase( 'broken', '<StartParameters><Param' ) ]
    [ NamedTestCase( 'another kind', '<Settings/>' ) ]
    [ NamedTestCase( 'itself', '<StartParameters><Include File="bad.params"/></StartParameters>' ) ]
    [ NamedTestCase( 'its parent', '<StartParameters><Include File="Project.params"/></StartParameters>' ) ]
    procedure TestABadIncludeCostsOnlyItself( const AContent: string );
    /// <summary>A bad included file whose Condition does not hold is not reported, and is once the Condition holds.  It was loaded
    /// and ended the load although it was not in use.</summary>
    [ Test ]
    procedure TestBadIncludeIsReportedOnlyWhileInUse;
    /// <summary>A comment, or a CDATA part, inside a value does not stop the file being read, is no part of the value, and is still there
    /// after a save, also of a changed value.  The comment made the whole file unreadable.</summary>
    [ Test ]
    procedure TestCommentInsideAValueIsKeptOutAndKept;
    /// <summary>A tag inside a value is reported, and the text around it is the value.</summary>
    [ Test ]
    procedure TestTagInsideAValueIsReported;
    /// <summary>A value written over several lines, or taking a macro of several lines, gives a command line of one, with a single
    /// space for each break; the value itself, and so what is saved, keeps its lines.</summary>
    [ Test ]
    procedure TestValueOverSeveralLinesResolvesToOne;
    /// <summary>A <c>Condition</c> that cannot be evaluated costs its own entry only, whatever kind the entry is, and is
    /// named with its reason.  It emptied the whole list.</summary>
    [ Test ]
    procedure TestABadConditionCostsOnlyItsEntry;
    /// <summary>A bad <c>Condition</c> in an included file is named with that file, and not while the include is not in
    /// use.</summary>
    [ Test ]
    procedure TestABadConditionIsNamedWithItsFileWhileInUse;
    /// <summary>A problem goes with its cause: a corrected <c>Condition</c> is evaluated and no longer reported.</summary>
    [ Test ]
    procedure TestACorrectedConditionIsNoProblem;
    /// <summary>A macro's apostrophes stay text inside a quoted string of a <c>Condition</c>.  They ended the string, which
    /// broke the expression or, worse, changed what it says.</summary>
    /// <param name="AValue">The macro's value.</param>
    [ Test ]
    [ NamedTestCase( 'one inside', 'O''Brien' ) ]
    [ NamedTestCase( 'quoted', '''DB''' ) ]
    [ NamedTestCase( 'only one', '''' ) ]
    [ NamedTestCase( 'an expression', 'x'' == ''x' ) ]
    procedure TestApostrophesInAMacroStayText( const AValue: string );
    /// <summary>A path with an apostrophe is found by <c>exists</c>, and a macro outside quotes is still part of the
    /// expression as it stands.</summary>
    [ Test ]
    procedure TestApostropheInAPathAndMacroOutsideQuotes;
    /// <summary>A file named in <c>exists()</c> without a folder is looked for beside the file the Condition is in, also in an
    /// included file of another folder; a full name, written out or from a macro, is looked for as it is.  Relative names
    /// were looked for in the IDE's current folder, which every file dialog changes.</summary>
    [ Test ]
    procedure TestExistsLooksBesideItsOwnFile;
    /// <summary>A problem inside a file is raised at every <c>Reload</c> while it lasts, although nothing is read again, and
    /// no more once the file is corrected.  It was raised only when the file was read, so the mark and the reason in the
    /// toolbar went at the next look.</summary>
    /// <param name="AItem">The bad entry.</param>
    /// <param name="AReason">Part of the message about it.</param>
    [ Test ]
    [ NamedTestCase( 'param', '<Param>-x</Param>|Param-Tag is missing', '|' ) ]
    [ NamedTestCase( 'forced', '<Include File="nowhere.params" Force="true"/>|File not found', '|' ) ]
    procedure TestAProblemLastsUntilItIsCorrected( const AItem, AReason: string );
    /// <summary>A problem in an included file is not raised while the Include's Condition does not hold, also when it was
    /// raised before.</summary>
    [ Test ]
    procedure TestAProblemGoesWithTheConditionOfItsInclude;
    /// <summary>A bad entry and a Condition that cannot be evaluated are told together: the first would otherwise hide the
    /// second for as long as it lasts.</summary>
    [ Test ]
    procedure TestAProblemDoesNotHideABadCondition;
    /// <summary>A save waits for a program that holds the file for a moment, and then changes only the choice.  The file was
    /// written anew, without its formatting, when it could not be read at the first try.</summary>
    [ Test ]
    procedure TestSaveWaitsForAFileThatIsHeld;
    /// <summary>A file that can be replaced but not read is left as it is and the save raises: its text cannot be kept.
    /// </summary>
    [ Test ]
    procedure TestSaveLeavesAFileItCannotRead;
    /// <summary>A file this cannot change as text, UTF-16 without a byte-order mark, is written anew and reads back with the choice
    /// and its entries.</summary>
    [ Test ]
    procedure TestAFileWrittenAnewKeepsItsEntries;
  end;

  /// <summary>Tests that a pick never costs the user a <c>.params.local</c> file.</summary>
  [ TestFixture ]
  TTestProjectStartParams = class( TTestStartParameterFiles )
  private
    /// <summary>The object under test.</summary>
    FProject: TProjectStartParams;
    /// <summary>The full name of the <c>.params.local</c> file.</summary>
    /// <returns>The name.</returns>
    function LocalFileName: string;
    /// <summary>The text of the <c>.params.local</c> file.</summary>
    /// <returns>The text.</returns>
    function LocalText: string;
    /// <summary>Refreshes, and returns what is wrong.</summary>
    /// <returns>The message raised; empty when none was.</returns>
    function RefreshProblem: string;
  public
    /// <summary>Creates the folder and the object under test.</summary>
    [ Setup ]
    procedure Setup; override;
    /// <summary>Frees the object under test, then the folder.</summary>
    [ TearDown ]
    procedure TearDown; override;

    /// <summary>A <c>.params.local</c> written after the project was opened keeps its parameters when one is picked, and afterwards
    /// when none is.  The pick replaced the file with the choice alone, and picking none then deleted it.</summary>
    [ Test ]
    procedure TestPickKeepsALocalFileCreatedLater;
    /// <summary>A <c>.params.local</c> with a typing error is neither overwritten by a pick nor deleted by picking none: both raise,
    /// so the user is told.  Once it is corrected, its parameters are offered and a pick is saved into it.</summary>
    [ Test ]
    procedure TestPickLeavesABrokenLocalFileAlone;
    /// <summary>A <c>.params.local</c> edited after the list was read is read again before the pick is saved, so the edit stays.</summary>
    [ Test ]
    procedure TestPickKeepsAnEditMadeSinceTheListWasRead;
    /// <summary>A read-only <c>.params.local</c> keeps its content, and the pick, or picking none, raises so the user is told.</summary>
    [ Test ]
    procedure TestPickWithAReadOnlyLocalFileRaisesAndLeavesIt;
    /// <summary>A <c>.params.local</c> that held only the choice goes when none is picked, and comes back with the next pick.</summary>
    [ Test ]
    procedure TestPickingNoneDeletesOnlyAFileHoldingJustTheChoice;
    /// <summary>A <c>.params.local</c> the <c>.params</c> file does not include is read all the same, so a pick keeps its content and
    /// adds the missing <c>Include</c>.  It was taken for empty and overwritten.</summary>
    [ Test ]
    procedure TestLocalFileWithoutAnIncludeIsReadAndKept;
    /// <summary>An <c>Include</c> that names the <c>.params.local</c> file in other words is that file: no second one is added.</summary>
    [ Test ]
    procedure TestLocalFileIncludedByAnotherNameIsNotAddedAgain;
    /// <summary>With no <c>.params</c> file the personal file is still the one beside the project.  Its name came out as
    /// <c>\.local</c>, so the Create command offered to write that in the root of the drive.</summary>
    [ Test ]
    procedure TestLocalFileNameWithoutAParamsFile;
    /// <summary>A parameter removed from the file since the list was shown is not saved as the choice, and the old choice stays.</summary>
    [ Test ]
    procedure TestPickOfAVanishedParameterChangesNothing;
    /// <summary>An item with a wrong attribute is reported once, with the name of its file; what is valid is offered and a pick is
    /// saved, as before.</summary>
    [ Test ]
    procedure TestInvalidAttributeDoesNotBlockTheFiles;
    /// <summary>A file that stays broken is one problem however often it is read; changing it, or a success in between, makes the
    /// same message a new one.  The box showing the error returned the focus to the list, which read the file again.</summary>
    [ Test ]
    procedure TestProblemIsNewOncePerStateOfTheFiles;
    /// <summary>A pick writes the <c>.params.local</c> file; with a bad condition in the <c>.params</c> file the same message
    /// came again after every pick.  Proves the pick's own writing does not make a problem new, and a change by hand does.
    /// </summary>
    [ Test ]
    procedure TestAPickDoesNotMakeAProblemNew;
    /// <summary>An entry without its <c>Name</c> or <c>File</c>, or with more than its kind holds, is written back by a pick
    /// as it was found.  What was not read of it, or has no place in the kind it was read as, was lost.</summary>
    [ Test ]
    procedure TestPickKeepsAnEntryThatCouldNotBeRead;
    /// <summary>Picking none keeps a <c>.params.local</c> that holds anything but the choice: a comment, inside or outside
    /// the root, an element or an attribute this version does not know.  It was deleted, comments and all.</summary>
    [ Test ]
    procedure TestPickingNoneKeepsWhatIsNoEntry;
    /// <summary>The first pick adds one line, the <c>Include</c> of the personal file, to a <c>.params</c> file written by hand, and every
    /// other byte stays: indentation, blank lines, attributes on lines of their own, comments, the kind of line end and the
    /// encoding.  The whole file was written anew, a difference in every line for version control.</summary>
    /// <param name="AEncoding">The code page of the file.</param>
    /// <param name="ALineEnd">1 for CRLF, 2 for LF alone.</param>
    [ Test ]
    [ NamedTestCase( 'UTF-8, CRLF', '65001,1' ) ]
    [ NamedTestCase( 'UTF-8, LF', '65001,2' ) ]
    [ NamedTestCase( 'Windows-1252, CRLF', '1252,1' ) ]
    [ NamedTestCase( 'UTF-16, LF', '1200,2' ) ]
    [ NamedTestCase( 'UTF-16 big-endian, CRLF', '1201,1' ) ]
    procedure TestFirstPickAddsOneLineToAParamsFile( const AEncoding, ALineEnd: Integer );
    /// <summary>The Include is added as well where there is no line for it: to a root without content, with and without an
    /// end tag, and to a file on one line.  What was there stays, and the file reads back with the Include.</summary>
    /// <param name="AContent">The .params file.</param>
    /// <param name="AExpected">The file after the pick; <c>~</c> stands for a line break.</param>
    [ Test ]
    [ NamedTestCase( 'no content', '<StartParameters />|' +
      '<StartParameters>~  <Include File="$(ParamFileName).local"/>~</StartParameters>', '|' ) ]
    [ NamedTestCase( 'end tag', '<StartParameters></StartParameters>|' +
      '<StartParameters>~  <Include File="$(ParamFileName).local"/>~</StartParameters>', '|' ) ]
    [ NamedTestCase( 'one line', '<startparameters><!-- </StartParameters> --><Macro Name="a>b">x</Macro></startparameters><!-- end -->|' +
      '<startparameters><!-- </StartParameters> --><Macro Name="a>b">x</Macro>~' +
      '  <Include File="$(ParamFileName).local"/>~</startparameters><!-- end -->', '|' ) ]
    procedure TestIncludeIsAddedToAFileWithNoLineForIt( const AContent, AExpected: string );
    /// <summary>A pick changes only the <c>ActiveParam</c> in a <c>.params.local</c> written by hand, and picking none takes it out
    /// again, leaving the file as it was.  Names with XML characters, and ones the file's code page lacks, read back.
    /// </summary>
    /// <param name="AEncoding">The code page of the file.</param>
    [ Test ]
    [ NamedTestCase( 'UTF-8', '65001' ) ]
    [ NamedTestCase( 'Windows-1252', '1252' ) ]
    procedure TestPickChangesOnlyTheChoiceInALocalFile( const AEncoding: Integer );
    /// <summary>An <c>Include</c> that could not be saved the first time, the file being read-only, is written once it can be.</summary>
    [ Test ]
    procedure TestIncludeIsWrittenOnceTheFileCanBe;
    /// <summary>A problem beside the <c>.params.local</c> is raised at each refresh with the same message, so it is shown once, and it
    /// does not stop a pick, a first one included.</summary>
    [ Test ]
    procedure TestALastingProblemIsToldOnceAndDoesNotStopAPick;
    /// <summary>A problem in a <c>.params.local</c> the <c>.params</c> file does not include gives the same message at the first refresh
    /// and the next: another message would be shown in another box.</summary>
    [ Test ]
    procedure TestAProblemInALocalFileWithoutAnIncludeKeepsItsMessage;
    /// <summary>A forced <c>.params.local</c> is missing until a pick writes it, and again once picking none has deleted it: the
    /// problem goes and comes with the file, although nothing is read again.</summary>
    [ Test ]
    procedure TestAForcedLocalFileIsMissingOnlyWhileItIs;
    /// <summary>A choice whose <c>Condition</c> does not hold for a while is the choice again once it does: it was forgotten
    /// at the first look, although no file had changed.</summary>
    [ Test ]
    procedure TestChoiceReturnsWithItsCondition;
    /// <summary>A read-only <c>.params</c> file without the <c>Include</c> does not cost the choice, and the message says so
    /// and names the file.  It is said once: the choice is kept in the other file each time.</summary>
    [ Test ]
    procedure TestReadOnlyParamsFileKeepsTheChoice;
    /// <summary>A bad file that is neither the <c>.params</c> nor the <c>.params.local</c> does not stop a choice being saved, and is
    /// reported again at the next refresh.</summary>
    [ Test ]
    procedure TestPickIsSavedBesideABadInclude;
    /// <summary>A pick while the <c>.params.local</c> file has edits not saved is refused before anything changes: the file and the
    /// stored choice are as they were.  The pick was written, and saving the editor then undid it.</summary>
    [ Test ]
    procedure TestPickIsRefusedWhileTheLocalFileIsEdited;
    /// <summary>A pick while only the <c>.params</c> file has edits not saved is stored, the <c>.params</c> file is left alone and that
    /// is said; <c>WrittenFiles</c> names just the files written, so no editor with edits is made to read its file again.</summary>
    [ Test ]
    procedure TestParamsFileWithEditsIsLeftAlone;
    /// <summary>A chosen parameter whose <c>Condition</c> is broken is reported by <c>RequireConditions</c> and as unavailable,
    /// so a run can say that it uses others; the stored choice stays.</summary>
    [ Test ]
    procedure TestChoiceWithABadConditionIsUnavailable;
    /// <summary>A broken <c>Condition</c> elsewhere does not make a good choice, or none, unavailable; a
    /// <c>.params.local</c> that cannot be read does, because the choice is in it.</summary>
    [ Test ]
    procedure TestChoiceIsUnavailableOnlyWhenItIsTheOneHidden;
  end;

implementation

uses
  Winapi.Windows, Winapi.ActiveX, System.SysUtils, System.Classes, System.IOUtils, System.DateUtils, System.Diagnostics, Xml.xmldom;

const
  /// <summary>The personal file beside the .params file.</summary>
  cLocal            = 'Project.params.local';

procedure TTestStartParameterFiles.Setup;
begin
  CoInitializeEx( nil, COINIT_APARTMENTTHREADED );
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtParamsTest-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );
  FFileName         := TPath.Combine( FFolder, 'Project.params' );
end;

procedure TTestStartParameterFiles.TearDown;
begin
  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  CoUninitialize;
  // the fixture outlives the test: a string kept here counts as memory the test leaked
  FFolder           := '';
  FFileName         := '';
  FWrites           := 0;
end;

procedure TTestStartParameterFiles.WriteParamsFile( const AItems: string );
begin
  TFile.WriteAllText( FFileName, '<?xml version="1.0" encoding="utf-8"?>'#13#10 + '<StartParameters>'#13#10 + AItems +
    #13#10'</StartParameters>'#13#10, TEncoding.UTF8 );
end;

function TTestStartParameterFiles.ParamsFileText: string;
begin
  Result            := TFile.ReadAllText( FFileName );
end;

procedure TTestStartParameterClasses.TestNewFileMacroSavedAsFromFile;
begin
  var List          := TStartParamList.Create( nil );
  try
    var Macro       := TStartParamMacro( List.Add( TStartParamMacro.Create( List ) ) );
    Macro.Name      := 'PW';
    Macro.Kind      := mkFile;
    Macro.FileName  := 'pw.txt';
    List.SaveToFile( FFileName );
  finally
    List.Free;
  end;

  Assert.Contains( ParamsFileText, 'FromFile="pw.txt"', False );
  Assert.DoesNotContain( ParamsFileText, 'FormFile', False );

  List              := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 1, List.Count );
    var Loaded      := List[ 0 ] as TStartParamMacro;
    Assert.AreEqual( mkFile, Loaded.Kind );
    Assert.AreEqual( 'pw.txt', Loaded.FileName, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestChangedFileNameSurvivesReload;
begin
  WriteParamsFile( '  <Macro Name="PW" FromFile="old.txt" Line="2"/>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    ( List[ 0 ] as TStartParamMacro ).FileName := 'new.txt';
    List.Save;
  finally
    List.Free;
  end;

  List              := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Macro       := List[ 0 ] as TStartParamMacro;
    Assert.AreEqual( 'new.txt', Macro.FileName, False );
    Assert.AreEqual( '2', Macro.Line, False );
  finally
    List.Free;
  end;
  Assert.DoesNotContain( ParamsFileText, 'old.txt', False );
end;

procedure TTestStartParameterClasses.TestFileMacroTurnedIntoValueSurvivesReload;
begin
  WriteParamsFile( '  <Macro Name="PW" FromFile="pw.txt" Line="4" RegEx="[A-Z]+"/>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Macro       := List[ 0 ] as TStartParamMacro;
    Macro.FileName  := '';
    Macro.Kind      := mkValue;
    Macro.Value     := 'secret';
    List.Save;
  finally
    List.Free;
  end;

  List              := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Loaded      := List[ 0 ] as TStartParamMacro;
    Assert.AreEqual( mkValue, Loaded.Kind );
    Assert.AreEqual( 'secret', Loaded.Value, False );
    Assert.AreEqual( '', Loaded.FileName, False );
  finally
    List.Free;
  end;
  Assert.DoesNotContain( ParamsFileText, 'pw.txt', False );
end;

procedure TTestStartParameterClasses.TestOlderBuildsFormFileStillReads;
begin
  WriteParamsFile( '  <Macro Name="A" FormFile="a.txt"/>'#13#10 + '  <Macro Name="B" FromFile="b.txt" FormFile="b.txt"/>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var MacroA      := List[ 0 ] as TStartParamMacro;
    Assert.AreEqual( mkFile, MacroA.Kind );
    Assert.AreEqual( 'a.txt', MacroA.FileName, False );
    var MacroB      := List[ 1 ] as TStartParamMacro;
    Assert.AreEqual( mkFile, MacroB.Kind );
    Assert.AreEqual( 'b.txt', MacroB.FileName, False );
    // Save rewrites every item's node, so both are written as the reader expects.
    List.Save;
  finally
    List.Free;
  end;

  Assert.DoesNotContain( ParamsFileText, 'FormFile', False );
  Assert.Contains( ParamsFileText, 'FromFile="a.txt"', False );
  Assert.Contains( ParamsFileText, 'FromFile="b.txt"', False );
end;

procedure TTestStartParameterClasses.TestOlderBuildsNewerFormFileWins;
begin
  WriteParamsFile( '  <Macro Name="B" FromFile="old.txt" FormFile="new.txt"/>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Macro       := List[ 0 ] as TStartParamMacro;
    Assert.AreEqual( mkFile, Macro.Kind );
    Assert.AreEqual( 'new.txt', Macro.FileName, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestOlderBuildsStaleFormFileBesideTextIsAValue;
begin
  WriteParamsFile( '  <Macro Name="B" FormFile="old.txt">typed</Macro>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Macro       := List[ 0 ] as TStartParamMacro;
    Assert.AreEqual( mkValue, Macro.Kind );
    Assert.AreEqual( 'typed', Macro.Value, False );
    Assert.AreEqual( '', Macro.FileName, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestResolvedValueFollowsMacroFile;
begin
  var ValueFile     := TPath.Combine( FFolder, 'value.txt' );
  TFile.WriteAllText( ValueFile, 'first'#13#10 );
  WriteParamsFile( '  <Macro Name="PW" FromFile="$(ParamFilePath)value.txt" Line="1"/>'#13#10 +
    '  <Param Name="P">-p $(PW)</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Param       := List.FindParam( 'P' );
    Assert.IsNotNull( Param );
    Assert.AreEqual( '-p first', Param.ResolvedValue, False );

    TFile.WriteAllText( ValueFile, 'second'#13#10 );
    Assert.AreEqual( '-p second', Param.ResolvedValue, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestResolvedValueFollowsNewValue;
begin
  WriteParamsFile( '  <Macro Name="DB">ProdDB</Macro>'#13#10 + '  <Param Name="P">-d $(DB)</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Param       := List.FindParam( 'P' );
    Assert.IsNotNull( Param );
    Assert.AreEqual( '-d ProdDB', Param.ResolvedValue, False );

    Param.Value     := '-x $(DB)';
    Assert.AreEqual( '-x ProdDB', Param.ResolvedValue, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestRenameMacroWhoseValueIsItsName;
begin
  var List          := TStartParamList.Create( nil );
  try
    var Macro       := TStartParamMacro( List.Add( TStartParamMacro.Create( List ) ) );
    Macro.Value     := 'Production';
    Macro.Name      := 'DB';
    Assert.AreEqual( 'DB', Macro.Name, False, 'the first name is taken' );
    Macro.Value     := 'DB';
    Macro.Name      := 'Database';
    Assert.AreEqual( 'Database', Macro.Name, False, 'renamed while the value equals the old name' );
  finally
    List.Free;
  end;
end;

function TTestStartParameterFiles.InFolder( const AName: string ): string;
begin
  Result            := TPath.Combine( FFolder, AName );
end;

procedure TTestStartParameterFiles.WriteInclude( const AName, AItems: string );
begin
  TFile.WriteAllText( InFolder( AName ), '<?xml version="1.0" encoding="utf-8"?>'#13#10 + '<StartParameters>'#13#10 +
    AItems + #13#10'</StartParameters>'#13#10, TEncoding.UTF8 );
  Inc( FWrites );
  TFile.SetLastWriteTime( InFolder( AName ), IncSecond( EncodeDate( 2026, 1, 1 ), FWrites ) );
end;

function TTestStartParameterFiles.OfferedNames( AList: TStartParamList ): string;
begin
  Result            := '';
  for var Param in AList.AvailableParams do
  begin
    if Result <> '' then
      Result        := Result + ',';
    Result          := Result + Param.Name;
  end;
end;

procedure TTestStartParameterClasses.TestReloadReadsAnIncludeCreatedLater;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'Shared', OfferedNames( List ), False, 'before the file exists' );

    WriteInclude( 'Project.params.local', '  <Param Name="Mine">-m</Param>' );
    Assert.IsTrue( List.Reload, 'the new file is read' );
    Assert.AreEqual( 'Shared,Mine', OfferedNames( List ), False, 'once it exists' );
    Assert.IsFalse( List.Reload, 'nothing has changed since' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestReloadReadsARepairedIncludeAndWhatFollowsIt;
begin
  WriteParamsFile( '  <Param Name="Before">-b</Param>'#13#10'  <Include File="mine.params"/>'#13#10 +
    '  <Param Name="After">-a</Param>' );
  WriteInclude( 'mine.params', '  <Param Name="Mine">-m</Parm>' );

  var List          := TStartParamList.Create( nil );
  try
    Assert.WillRaise(
      procedure
      begin
        List.LoadFromFile( FFileName );
      end, EStartParameterError );

    WriteInclude( 'mine.params', '  <Param Name="Mine">-m</Param>' );
    Assert.IsTrue( List.Reload );
    Assert.AreEqual( 'Before,Mine,After', OfferedNames( List ), False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestReloadDropsADeletedInclude;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="mine.params"/>' );
  WriteInclude( 'mine.params', '  <Param Name="Mine">-m</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'Shared,Mine', OfferedNames( List ), False );
    TFile.Delete( InFolder( 'mine.params' ) );
    Assert.IsTrue( List.Reload );
    Assert.AreEqual( 'Shared', OfferedNames( List ), False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestSaveRefusesAFileItDidNotRead;
begin
  WriteParamsFile( '  <Param Name="Precious">-p</Param>' );
  var sBefore       := ParamsFileText;

  var List          := TStartParamList.Create( nil );
  try
    List.ActiveParamName := '';
    Assert.WillRaise(
      procedure
      begin
        List.SaveToFile( FFileName );
      end, EStartParameterError );
  finally
    List.Free;
  end;
  Assert.AreEqual( sBefore, ParamsFileText, False );
end;

procedure TTestStartParameterClasses.TestSaveRefusesAFileChangedSinceItWasRead;
begin
  WriteInclude( 'Project.params', '  <Param Name="Old">-o</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    WriteInclude( 'Project.params', '  <Param Name="New">-n</Param>' );
    Assert.WillRaise(
      procedure
      begin
        List.Save;
      end, EStartParameterError );
  finally
    List.Free;
  end;
  Assert.Contains( ParamsFileText, 'Name="New"', False );
end;

procedure TTestStartParameterClasses.TestFailedSaveLeavesTheFileAndNoTemporaryFile;
begin
  WriteParamsFile( '  <Param Name="P">-old</Param>' );
  var sBefore       := ParamsFileText;

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    ( List[ 0 ] as TStartParam ).Value := '-new';
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
    try
      Assert.WillRaise(
        procedure
        begin
          List.Save;
        end, EInOutError );
      Assert.IsTrue( List.Modified, 'still to be saved' );
    finally
      SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL );
    end;
  finally
    List.Free;
  end;
  Assert.AreEqual( sBefore, ParamsFileText, False );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'only the .params file is there' );
end;

procedure TTestStartParameterClasses.TestMacroOfAnInactiveIncludeIsNotUsed;
begin
  WriteParamsFile( '  <Macro Name="DB">Live</Macro>'#13#10 +
    '  <Include File="off.params" Condition="''a'' == ''b''"/>'#13#10 +
    '  <Param Name="Off">-d $(DB)</Param>'#13#10 +
    '  <Include File="on.params" Condition="''a'' == ''a''"/>'#13#10 + '  <Param Name="On">-d $(DB)</Param>' );
  WriteInclude( 'off.params', '  <Macro Name="DB">Test</Macro>' );
  WriteInclude( 'on.params', '  <Macro Name="DB">Other</Macro>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( '-d Live', List.FindParam( 'Off' ).ResolvedValue, False );
    Assert.AreEqual( '-d Other', List.FindParam( 'On' ).ResolvedValue, False, 'a condition that holds' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestInactiveForcedIncludeMayBeMissing;
begin
  WriteParamsFile( '  <Include File="nowhere.params" Force="true" Condition="''a'' == ''b''"/>'#13#10 +
    '  <Param Name="P">-p</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'P', OfferedNames( List ), False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestForcedIncludeIsReportedOnceItsConditionHolds;
begin
  WriteParamsFile( '  <Include File="nowhere.params" Force="true" Condition="exists(''$(ParamFilePath)flag'')"/>'#13#10 +
    '  <Param Name="P">-p</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    TFile.WriteAllText( InFolder( 'flag' ), '' );
    Assert.WillRaise(
      procedure
      begin
        List.Reload;
      end, EStartParameterError );
    Assert.AreEqual( 'P', OfferedNames( List ), False, 'the rest of the file is still offered' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestConditionFollowsTheDiskAtEachReload;
begin
  WriteParamsFile( '  <Include File="mine.params"/>' );
  WriteInclude( 'mine.params', '  <Param Name="Debug" Condition="exists(''$(ParamFilePath)flag'')">-d</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( '', OfferedNames( List ), False, 'before the flag file exists' );
    TFile.WriteAllText( InFolder( 'flag' ), '' );
    List.Reload;
    Assert.AreEqual( 'Debug', OfferedNames( List ), False, 'once it exists' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestABadConditionCostsOnlyItsEntry;
begin
  TFile.WriteAllText( InFolder( 'pw.txt' ), 'secret' );
  WriteParamsFile( '  <Macro Name="PW" FromFile="pw.txt" RegEx="("/>'#13#10'  <Param Name="A">-a</Param>'#13#10 +
    '  <Param Name="Syntax" Condition="''a'' ==">-b</Param>'#13#10 +
    '  <Param Name="Regex" Condition="''$(PW)'' == ''''">-c</Param>'#13#10 +
    '  <Include File="nowhere.params" Condition="1 +"/>'#13#10 +
    '  <Macro Name="DB" Condition="unknown(">x</Macro>'#13#10'  <Param Name="Z">-z$(DB)</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'A,Z', OfferedNames( List ), False );
    Assert.IsNull( List.FindParam( 'Syntax' ) );
    Assert.AreEqual( '-z', List.FindParam( 'Z' ).ResolvedValue, False );

    var Problems    := List.ConditionProblems;
    Assert.AreEqual<Integer>( 4, Length( Problems ) );
    Assert.StartsWith( 'Project.params: Param "Syntax": ', Problems[ 0 ], False );
    Assert.Contains( Problems[ 0 ], '''a'' ==', False );
    Assert.Contains( Problems[ 0 ], 'Unexpected end of file', False );
    Assert.StartsWith( 'Project.params: Param "Regex": ', Problems[ 1 ], False );
    Assert.StartsWith( 'Project.params: Include "nowhere.params": ', Problems[ 2 ], False );
    Assert.StartsWith( 'Project.params: Macro "DB": ', Problems[ 3 ], False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestABadConditionIsNamedWithItsFileWhileInUse;
begin
  WriteParamsFile( '  <Include File="mine.params" Condition="exists(''$(ParamFilePath)flag'')"/>' );
  WriteInclude( 'mine.params', '  <Param Name="Bad" Condition="(">-b</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual<Integer>( 0, Length( List.ConditionProblems ), 'not in use' );
    TFile.WriteAllText( InFolder( 'flag' ), '' );
    List.Reload;
    var Problems    := List.ConditionProblems;
    Assert.AreEqual<Integer>( 1, Length( Problems ), 'in use' );
    Assert.StartsWith( 'mine.params: Param "Bad": ', Problems[ 0 ], False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestACorrectedConditionIsNoProblem;
begin
  WriteParamsFile( '  <Param Name="P" Condition="(">-p</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual<Integer>( 1, Length( List.ConditionProblems ) );
    List[ 0 ].Condition := 'true';
    Assert.AreEqual<Integer>( 0, Length( List.ConditionProblems ) );
    Assert.AreEqual( 'P', OfferedNames( List ), False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestApostrophesInAMacroStayText( const AValue: string );
begin
  WriteParamsFile( '  <Macro Name="DB">' + AValue + '</Macro>'#13#10 +
    '  <Param Name="Same" Condition="''$(DB)'' == ''' + AValue.Replace( '''', '''''' ) + '''">-s</Param>'#13#10 +
    '  <Param Name="Set" Condition="(''$(DB)'' != '''') and (''$(DB)'' != ''y'')">-t</Param>'#13#10 +
    '  <Param Name="Other" Condition="''$(DB)'' == ''x''">-o</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'Same,Set', OfferedNames( List ), False );
    Assert.AreEqual<Integer>( 0, Length( List.ConditionProblems ) );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestApostropheInAPathAndMacroOutsideQuotes;
begin
  TFile.WriteAllText( InFolder( 'O''Brien.txt' ), '' );
  WriteParamsFile( '  <Macro Name="WHO">O''Brien</Macro>'#13#10'  <Macro Name="TEXT">''a''</Macro>'#13#10 +
    '  <Param Name="Path" Condition="exists(''$(ParamFilePath)$(WHO).txt'')">-p</Param>'#13#10 +
    '  <Param Name="Bare" Condition="($(TEXT) == ''a'') and exists(''$(ParamFilePath)$(WHO).txt'')">-b</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'Path,Bare', OfferedNames( List ), False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestOverriddenParameterIsListedOnceAsItsOverride;
begin
  WriteParamsFile( '  <Param Name="Debug">-shared</Param>'#13#10'  <Param Name="Other">-o</Param>'#13#10 +
    '  <Include File="mine.params"/>' );
  WriteInclude( 'mine.params', '  <Param Name="debug">-mine</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'debug,Other', OfferedNames( List ), False );
    for var Param in List.AvailableParams do
      Assert.IsTrue( Param = List.FindParam( Param.Name ), Param.Name );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestWholeFileMacroHasNoTrailingLineBreak;
begin
  TFile.WriteAllText( InFolder( 'pw.txt' ), 'secret'#13#10 );
  WriteParamsFile( '  <Macro Name="PW" FromFile="pw.txt"/>'#13#10'  <Param Name="P">-p $(PW) -x</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( '-p secret -x', List.FindParam( 'P' ).ResolvedValue, False );
  finally
    List.Free;
  end;
end;

{ TTestProjectStartParams }

procedure TTestStartParameterClasses.TestUnknownNameIsLookedForOncePerInclude;
begin
  var Items         := '';
  for var I := 1 to 28 do
  begin
    WriteInclude( Format( 'I%d.params', [ I ] ), '  <Macro Name="Other">x</Macro>' );
    Items           := Items + Format( '  <Include File="$(ParamFilePath)I%d.params"/>'#13#10, [ I ] );
  end;
  WriteParamsFile( Items + '  <Param Name="P">[$(DDEVEXT_NOWHERE)]</Param>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    var Param       := List.FindParam( 'P' );
    var Watch       := TStopwatch.StartNew;
    Assert.AreEqual( '[]', Param.ResolvedValue, False );
    Assert.IsTrue( Watch.ElapsedMilliseconds < 500, Format( 'took %d ms', [ Watch.ElapsedMilliseconds ] ) );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestIncludedFileSeesTheMacrosBeforeIt;
begin
  WriteInclude( 'I.params', '  <Param Name="P">$(BEFORE)|$(DDEVEXT_AFTER)</Param>' );
  WriteParamsFile( '  <Macro Name="BEFORE">b</Macro>'#13#10'  <Include File="$(ParamFilePath)I.params"/>'#13#10 +
    '  <Macro Name="DDEVEXT_AFTER">a</Macro>' );

  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'b|', List.FindParam( 'P' ).ResolvedValue, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestFileMacroReadsUtf8WithoutAMark;
begin
  WriteParamsFile( '  <Macro Name="V" FromFile="$(ParamFilePath)v.txt"/>'#13#10'  <Param Name="P">$(V)</Param>' );
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    TFile.WriteAllBytes( InFolder( 'v.txt' ), [ Ord( 'x' ), $C3, $A9 ] );
    Assert.AreEqual( 'x'#$00E9, List.FindParam( 'P' ).ResolvedValue, False, 'UTF-8' );
    TFile.WriteAllBytes( InFolder( 'v.txt' ), [ Ord( 'x' ), $E9 ] );
    Assert.AreEqual( 'x' + TEncoding.ANSI.GetString( [ $E9 ] ), List.FindParam( 'P' ).ResolvedValue, False, 'ANSI' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestABadIncludeCostsOnlyItself( const AContent: string );
begin
  WriteParamsFile( '  <Param Name="Before">-b</Param>'#13#10'  <Include File="bad.params"/>'#13#10 +
    '  <Param Name="After">-a</Param>' );
  TFile.WriteAllText( InFolder( 'bad.params' ), AContent );
  var List          := TStartParamList.Create( nil );
  try
    var sMessage    := '';
    try
      List.LoadFromFile( FFileName );
    except
      on E: EStartParameterError do
        sMessage    := E.Message;
    end;
    Assert.AreEqual( 'Before,After', OfferedNames( List ), False );
    Assert.Contains( sMessage, 'bad.params: ', False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestBadIncludeIsReportedOnlyWhileInUse;
begin
  WriteParamsFile( '  <Include File="bad.params" Condition="exists(''$(ParamFilePath)flag'')"/>'#13#10 +
    '  <Param Name="P">-p</Param>' );
  TFile.WriteAllText( InFolder( 'bad.params' ), '<StartParameters><Param' );
  var List          := TStartParamList.Create( nil );
  try
    Assert.WillNotRaise(
      procedure
      begin
        List.LoadFromFile( FFileName );
        List.Reload;
      end, nil, 'not in use' );
    Assert.AreEqual( 'P', OfferedNames( List ), False );
    TFile.WriteAllText( InFolder( 'flag' ), '' );
    Assert.WillRaise(
      procedure
      begin
        List.Reload;
      end, EStartParameterError, 'in use' );
    Assert.AreEqual( 'P', OfferedNames( List ), False, 'the rest of the file is still offered' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestCommentInsideAValueIsKeptOutAndKept;
begin
  WriteParamsFile( '  <Macro Name="M"><!--why m-->-m</Macro>'#13#10 +
    '  <Param Name="P">-a<!--why p--> -b<![CDATA[ <c>]]></Param>'#13#10'  <Param Name="Q"><!--why q--></Param>' );
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( '-m', ( List[ 0 ] as TStartParamMacro ).Value, False );
    Assert.AreEqual( '-a -b <c>', List.FindParam( 'P' ).Value, False );
    Assert.AreEqual( '', List.FindParam( 'Q' ).Value, False );
    List.Save;
    Assert.Contains( ParamsFileText, '-a<!--why p--> -b<![CDATA[ <c>]]>', False );
    Assert.Contains( ParamsFileText, '<!--why m-->-m', False );

    ( List[ 0 ] as TStartParamMacro ).Value := '-n';
    List.FindParam( 'P' ).Value := '-new';
    List.FindParam( 'Q' ).Value := '-q';
    List.Save;
  finally
    List.Free;
  end;
  Assert.Contains( ParamsFileText, '<!--why m-->-n<', False );
  Assert.Contains( ParamsFileText, '<!--why p-->', False );
  Assert.Contains( ParamsFileText, '<!--why q-->', False );
  List              := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( '-new', List.FindParam( 'P' ).Value, False );
    Assert.AreEqual( '-q', List.FindParam( 'Q' ).Value, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestTagInsideAValueIsReported;
begin
  WriteParamsFile( '  <Param Name="P">-a<b/> -c</Param>' );
  var List          := TStartParamList.Create( nil );
  try
    var sMessage    := '';
    try
      List.LoadFromFile( FFileName );
    except
      on E: EStartParameterError do
        sMessage    := E.Message;
    end;
    Assert.Contains( sMessage, 'Param-Tag can hold only text', False );
    Assert.AreEqual( '-a -c', List.FindParam( 'P' ).Value, False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestValueOverSeveralLinesResolvesToOne;
begin
  TFile.WriteAllText( InFolder( 'm.txt' ), '-m1'#13#10'-m2'#13#10 );
  WriteParamsFile( '  <Macro Name="M" FromFile="m.txt"/>'#13#10 +
    '  <Param Name="P">'#13#10'    -a "b  c"'#13#10#13#10'    -d $(M)'#13#10'  </Param>'#13#10'  <Param Name="Q"> -x  -y </Param>' );
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( '-a "b  c" -d -m1 -m2', List.FindParam( 'P' ).ResolvedValue, False );
    Assert.AreEqual( List.FindParam( 'Q' ).Value, List.FindParam( 'Q' ).ResolvedValue, False, 'no line break: left alone' );
    Assert.IsTrue( List.FindParam( 'P' ).Value.Contains( #10 ), 'the value keeps its lines' );
  finally
    List.Free;
  end;
end;

procedure TTestProjectStartParams.TestPickIsSavedBesideABadInclude;
begin
  WriteParamsFile( '  <Include File="bad.params"/>'#13#10'  <Param Name="Shared">-s</Param>' );
  WriteInclude( 'bad.params', '  <Param' );
  FProject.Select( FFileName, 'Shared' );
  Assert.Contains( LocalText, 'ActiveParam="Shared"', False );
  Assert.WillRaise(
    procedure
    begin
      FProject.Refresh( FFileName );
    end, EStartParameterError, 'still reported' );
  Assert.AreEqual( 'Shared', FProject.SelectedName, False );
end;

procedure TTestProjectStartParams.TestPickIsRefusedWhileTheLocalFileIsEdited;
begin
  WriteParamsFile( '  <Param Name="A">-a</Param>'#13#10'  <Param Name="B">-b</Param>'#13#10 +
    '  <Include File="$(ParamFileName).local"/>' );
  FProject.Select( FFileName, 'A' );
  var sBefore       := LocalText;
  var sEdited       := LocalFileName;
  FProject.HasUnsavedEdits := function( AFile: string ): Boolean
    begin
      Result        := SameFileName( AFile, sEdited );
    end;
  Assert.WillRaise(
    procedure
    begin
      FProject.Select( FFileName, 'B' );
    end, EStartParameterError );
  Assert.AreEqual( sBefore, LocalText, False );
  Assert.AreEqual( 'A', FProject.StoredName, False );
  Assert.AreEqual<Integer>( 0, Length( FProject.WrittenFiles ) );
end;

procedure TTestProjectStartParams.TestChoiceWithABadConditionIsUnavailable;
begin
  WriteParamsFile( '  <Param Name="A" Condition="(">-a</Param>'#13#10'  <Param Name="B">-b</Param>'#13#10 +
    '  <Include File="$(ParamFileName).local"/>' );
  TFile.WriteAllText( LocalFileName, '<StartParameters ActiveParam="A"/>' );
  FProject.Refresh( FFileName );
  Assert.WillRaiseWithMessageRegex(
    procedure
    begin
      FProject.RequireConditions;
    end, EStartParameterError, 'Param "A"' );
  Assert.IsTrue( FProject.ChoiceUnavailable );
  Assert.AreEqual( 'A', FProject.StoredName, False );
end;

procedure TTestProjectStartParams.TestChoiceIsUnavailableOnlyWhenItIsTheOneHidden;
begin
  WriteParamsFile( '  <Param Name="A" Condition="(">-a</Param>'#13#10'  <Param Name="B">-b</Param>'#13#10 +
    '  <Include File="$(ParamFileName).local"/>' );
  FProject.Refresh( FFileName );
  Assert.IsFalse( FProject.ChoiceUnavailable, 'none chosen' );
  FProject.Select( FFileName, 'B' );
  Assert.AreEqual( 'B', FProject.SelectedName, False );
  Assert.IsFalse( FProject.ChoiceUnavailable, 'another chosen' );

  TFile.WriteAllText( LocalFileName, '<StartParameters' );
  Assert.WillRaise(
    procedure
    begin
      FProject.Refresh( FFileName );
    end, EStartParameterError );
  Assert.IsTrue( FProject.ChoiceUnavailable, 'not readable' );
end;

procedure TTestProjectStartParams.TestParamsFileWithEditsIsLeftAlone;
begin
  WriteParamsFile( '  <Param Name="A">-a</Param>' );
  var sBefore       := ParamsFileText;
  var sEdited       := FFileName;
  FProject.HasUnsavedEdits := function( AFile: string ): Boolean
    begin
      Result        := SameFileName( AFile, sEdited );
    end;
  Assert.WillRaise(
    procedure
    begin
      FProject.Select( FFileName, 'A' );
    end, EStartParameterIncludeError );
  Assert.AreEqual( sBefore, ParamsFileText, False );
  Assert.Contains( LocalText, 'ActiveParam="A"', False );
  Assert.AreEqual( LocalFileName, string.Join( '|', FProject.WrittenFiles ) );

  FProject.HasUnsavedEdits := nil;
  FProject.Select( FFileName, '' );
  Assert.AreEqual( FFileName, string.Join( '|', FProject.WrittenFiles ), 'the .local file was deleted' );
end;

procedure TTestProjectStartParams.Setup;
begin
  inherited Setup;
  FProject          := TProjectStartParams.Create;
end;

procedure TTestProjectStartParams.TearDown;
begin
  // Before COM goes: it holds XML documents
  FreeAndNil( FProject );
  inherited TearDown;
end;

function TTestProjectStartParams.LocalFileName: string;
begin
  Result            := InFolder( cLocal );
end;

function TTestProjectStartParams.LocalText: string;
begin
  Result            := TFile.ReadAllText( LocalFileName );
end;

function TTestProjectStartParams.RefreshProblem: string;
begin
  Result            := '';
  try
    FProject.Refresh( FFileName );
  except
    on E: EStartParameterError do
      Result        := E.Message;
  end;
end;

procedure TTestProjectStartParams.TestPickKeepsALocalFileCreatedLater;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  FProject.Refresh( FFileName );
  WriteInclude( cLocal, '  <Macro Name="DB">Mine</Macro>'#13#10'  <Param Name="Mine">-m $(DB)</Param>' );

  FProject.Select( FFileName, 'Shared' );
  Assert.AreEqual( 'Shared', FProject.SelectedName, False );
  Assert.Contains( LocalText, 'ActiveParam="Shared"', False );
  Assert.Contains( LocalText, '-m $(DB)', False, 'after a pick' );

  FProject.Select( FFileName, '' );
  Assert.AreEqual( '', FProject.SelectedName, False );
  Assert.DoesNotContain( LocalText, 'ActiveParam', False );
  Assert.Contains( LocalText, '-m $(DB)', False, 'after picking none' );
end;

procedure TTestProjectStartParams.TestPickLeavesABrokenLocalFileAlone;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  WriteInclude( cLocal, '  <Param Name="Mine">-m</Parm>' );
  var sBroken       := LocalText;
  Assert.WillRaise(
    procedure
    begin
      FProject.Refresh( FFileName );
    end, EStartParameterError, 'read' );
  Assert.AreEqual( 'Shared', OfferedNames( FProject.Parameters ), False, 'what could be read is offered' );
  Assert.WillRaise(
    procedure
    begin
      FProject.Select( FFileName, 'Shared' );
    end, EStartParameterError, 'pick' );
  Assert.WillRaise(
    procedure
    begin
      FProject.Select( FFileName, '' );
    end, EStartParameterError, 'pick none' );
  Assert.AreEqual( sBroken, LocalText, False );

  WriteInclude( cLocal, '  <Param Name="Mine">-m</Param>' );
  FProject.Select( FFileName, 'Mine' );
  Assert.AreEqual( 'Mine', FProject.SelectedName, False );
  Assert.Contains( LocalText, '-m', False );
  Assert.Contains( LocalText, 'ActiveParam="Mine"', False );
end;

procedure TTestProjectStartParams.TestPickKeepsAnEditMadeSinceTheListWasRead;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  WriteInclude( cLocal, '  <Param Name="Mine">-old</Param>' );
  FProject.Refresh( FFileName );
  WriteInclude( cLocal, '  <Param Name="Mine">-edited</Param>' );

  FProject.Select( FFileName, 'Shared' );
  Assert.Contains( LocalText, '-edited', False );
  Assert.Contains( LocalText, 'ActiveParam="Shared"', False );
end;

procedure TTestProjectStartParams.TestPickWithAReadOnlyLocalFileRaisesAndLeavesIt;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  TFile.WriteAllText( LocalFileName, '<StartParameters ActiveParam="Shared"/>' );
  var sBefore       := LocalText;
  FProject.Refresh( FFileName );
  Assert.AreEqual( 'Shared', FProject.SelectedName, False );
  Assert.IsTrue( SetFileAttributes( PChar( LocalFileName ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
  try
    Assert.WillRaise(
      procedure
      begin
        FProject.Select( FFileName, '' );
      end, EOSError, 'delete' );
    WriteParamsFile( '  <Param Name="Other">-o</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
    Assert.WillRaise(
      procedure
      begin
        FProject.Select( FFileName, 'Other' );
      end, EInOutError, 'replace' );
  finally
    SetFileAttributes( PChar( LocalFileName ), FILE_ATTRIBUTE_NORMAL );
  end;
  Assert.AreEqual( sBefore, LocalText, False );
end;

procedure TTestProjectStartParams.TestPickingNoneDeletesOnlyAFileHoldingJustTheChoice;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  FProject.Refresh( FFileName );
  FProject.Select( FFileName, 'Shared' );
  Assert.IsTrue( FileExists( LocalFileName ), 'written by the pick' );
  FProject.Select( FFileName, '' );
  Assert.IsFalse( FileExists( LocalFileName ), 'nothing left to keep' );
  FProject.Select( FFileName, 'Shared' );
  Assert.Contains( LocalText, 'ActiveParam="Shared"', False );
end;

procedure TTestProjectStartParams.TestLocalFileWithoutAnIncludeIsReadAndKept;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>' );
  WriteInclude( cLocal, '  <Param Name="Mine">-m</Param>' );
  FProject.Refresh( FFileName );
  Assert.AreEqual( 'Shared,Mine', OfferedNames( FProject.Parameters ), False );

  FProject.Select( FFileName, 'Shared' );
  Assert.Contains( LocalText, 'Name="Mine"', False );
  Assert.Contains( ParamsFileText, '$(ParamFileName).local', False );
end;

procedure TTestProjectStartParams.TestLocalFileIncludedByAnotherNameIsNotAddedAgain;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFilePath)project.params.local"/>' );
  var sBefore       := ParamsFileText;
  FProject.Refresh( FFileName );
  FProject.Select( FFileName, 'Shared' );
  Assert.AreEqual( sBefore, ParamsFileText, False );
  Assert.Contains( LocalText, 'ActiveParam="Shared"', False );
end;

procedure TTestProjectStartParams.TestLocalFileNameWithoutAParamsFile;
begin
  FProject.Refresh( FFileName );
  Assert.AreEqual( 1, FProject.Parameters.Count );
  Assert.AreEqual( LocalFileName, ( FProject.Parameters[ 0 ] as TStartParamInclude ).ResolvedFileName, False );
  Assert.IsFalse( FileExists( FFileName ), 'looking writes nothing' );
  Assert.IsFalse( FileExists( LocalFileName ), 'looking writes nothing' );
end;

procedure TTestProjectStartParams.TestPickOfAVanishedParameterChangesNothing;
begin
  WriteInclude( 'Project.params', '  <Param Name="A">-a</Param>'#13#10'  <Param Name="B">-b</Param>' );
  FProject.Refresh( FFileName );
  FProject.Select( FFileName, 'A' );
  WriteInclude( 'Project.params', '  <Param Name="A">-a</Param>' );
  FProject.Select( FFileName, 'B' );
  Assert.AreEqual( 'A', FProject.SelectedName, False );
  Assert.Contains( LocalText, 'ActiveParam="A"', False );
end;

procedure TTestProjectStartParams.TestInvalidAttributeDoesNotBlockTheFiles;
begin
  WriteParamsFile( '  <Include File="$(ParamFileName).local"/>'#13#10'  <Param Name="Shared">-s</Param>' );
  WriteInclude( cLocal, '  <Param Name="Mine" Colour="red">-m</Param>' );
  var sMessage      := '';
  try
    FProject.Refresh( FFileName );
  except
    on E: EStartParameterError do
      sMessage      := E.Message;
  end;
  Assert.Contains( sMessage, cLocal + ': ', False );
  Assert.AreEqual( 'Mine,Shared', OfferedNames( FProject.Parameters ), False );
  FProject.Select( FFileName, 'Shared' );
  Assert.AreEqual( 'Shared', FProject.SelectedName, False );
  Assert.Contains( LocalText, 'Colour="red"', False );
end;

procedure TTestProjectStartParams.TestProblemIsNewOncePerStateOfTheFiles;
begin
  WriteInclude( 'Project.params', '<broken' );
  var fnProblem: TFunc<Boolean> := function: Boolean
    begin
      Result        := False;
      try
        FProject.Refresh( FFileName );
      except
        on E: EDOMParseError do
          Result    := FProject.IsNewProblem( 'same message' );
      end;
    end;
  Assert.IsTrue( fnProblem( ), 'first' );
  Assert.IsFalse( fnProblem( ), 'unchanged' );
  WriteInclude( 'Project.params', '<broken' );
  Assert.IsTrue( fnProblem( ), 'written again' );
  FProject.NoProblem;
  Assert.IsTrue( fnProblem( ), 'after a success' );
end;

procedure TTestProjectStartParams.TestAPickDoesNotMakeAProblemNew;
begin
  WriteParamsFile( '  <Param Name="A">-a</Param>'#13#10'  <Param Name="Broken" Condition="(">-x</Param>'#13#10'  <Param Name="B">-b</Param>' );
  var fnProblem: TFunc<Boolean> := function: Boolean
    begin
      Result        := False;
      FProject.Refresh( FFileName );
      try
        FProject.RequireConditions;
      except
        on E: EStartParameterError do
          Result    := FProject.IsNewProblem( E.Message );
      end;
    end;
  Assert.IsTrue( fnProblem( ), 'first' );
  for var sName in [ 'A', 'B', '', 'B' ] do
  begin
    FProject.Select( FFileName, sName );
    Assert.IsFalse( fnProblem( ), 'after picking "' + sName + '"' );
  end;
  WriteParamsFile( '  <Param Name="Broken" Condition="(">-another</Param>'#13#10'  <Param Name="B">-b</Param>' );
  FProject.Select( FFileName, 'B' );
  Assert.IsTrue( fnProblem( ), 'the file was changed by hand before the pick' );
end;

procedure TTestProjectStartParams.TestPickKeepsAnEntryThatCouldNotBeRead;
const
  cUnreadable       : array[ 0..6 ] of string = ( '<Param>-x -y</Param>', '<Param Condition="true">-c</Param>',
    '<Macro FromFile="C:\a.txt" Line="2"/>', '<Include Force="true"/>',
    '<Macro Name="V" Line="2" RegEx="\d+">text</Macro>', '<Macro Name="W" FromFile="v.txt">fallback</Macro>',
    '<Macro Name="X" FromFile="" Line="2" RegEx="x"/>' );
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  WriteInclude( cLocal, '  ' + string.Join( #13#10'  ', cUnreadable ) + #13#10'  <Param Name="Mine">-m</Param>' );
  Assert.WillRaise(
    procedure
    begin
      FProject.Refresh( FFileName );
    end, EStartParameterError, 'reported' );
  Assert.AreEqual( 'Shared,Mine', OfferedNames( FProject.Parameters ), False, 'an entry with no name is not offered' );

  FProject.Select( FFileName, 'Mine' );
  Assert.Contains( LocalText, 'ActiveParam="Mine"', False );
  // The XML layer may write the end of an empty element as "/>" or as "></Macro>"
  for var sEntry in cUnreadable do
    Assert.Contains( LocalText, sEntry.Replace( '/>', '' ), False );
end;

procedure TTestProjectStartParams.TestPickingNoneKeepsWhatIsNoEntry;
const
  cFiles            : array[ 0..3 ] of string = (
    '<StartParameters><!-- kept --></StartParameters>',
    '<!-- kept --><StartParameters/>',
    '<StartParameters><Parm Name="kept">-a</Parm></StartParameters>',
    '<StartParameters Note="kept"/>' );
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  for var sFile in cFiles do
  begin
    TFile.WriteAllText( LocalFileName, sFile );
    FProject.Select( FFileName, 'Shared' );
    Assert.Contains( LocalText, 'ActiveParam="Shared"', False, sFile );
    FProject.Select( FFileName, '' );
    Assert.IsTrue( FileExists( LocalFileName ), 'deleted: ' + sFile );
    Assert.Contains( LocalText, 'kept', False, sFile );
    Assert.DoesNotContain( LocalText, 'ActiveParam', False, sFile );
  end;
end;

procedure TTestStartParameterClasses.TestNewFilesAreValid;
begin
  var List          := TStartParamList.Create( nil );
  try
    for var Local in [ False, True ] do
    begin
      TFile.WriteAllText( FFileName, NewParamFileText( Local ), TEncoding.UTF8 );
      List.LoadFromFile( FFileName );
      Assert.AreEqual( Local, List.FindIncludeParamList( '$(ParamFileName).local' ) = nil );
      Assert.AreEqual( not Local, NewParamFileText( Local ).Contains( 'Predefined Macros:' ) );
      Assert.IsTrue( NewParamFileText( Local ).Contains( '<Macro Name="DB">MyDB</Macro>' ) );
    end;
  finally
    List.Free;
  end;
end;

procedure TTestProjectStartParams.TestChoiceReturnsWithItsCondition;
begin
  WriteParamsFile( '  <Param Name="Shared" Condition=" exists(''$(ParamFilePath)flag.txt'') ">-s</Param>'#13#10 +
    '  <Include File="$(ParamFileName).local"/>' );
  TFile.WriteAllText( LocalFileName, '<StartParameters ActiveParam="Shared"/>' );
  FProject.Refresh( FFileName );
  Assert.AreEqual( '', FProject.SelectedName, False, 'not offered yet' );
  TFile.WriteAllText( InFolder( 'flag.txt' ), '' );
  FProject.Refresh( FFileName );
  Assert.AreEqual( 'Shared', FProject.SelectedName, False );
end;

procedure TTestProjectStartParams.TestReadOnlyParamsFileKeepsTheChoice;
begin
  WriteParamsFile( '  <Param Name="Shared">-s</Param>'#13#10'  <Param Name="Other">-o</Param>' );
  var sBefore       := ParamsFileText;
  FProject.Refresh( FFileName );
  var sMessage      := '';
  Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
  try
    try
      FProject.Select( FFileName, 'Shared' );
    except
      on E: EStartParameterError do
        sMessage    := E.Message;
    end;
    Assert.Contains( sMessage, 'was saved in ' + LocalFileName, False );
    Assert.Contains( sMessage, FFileName + ' could not be', False );
    Assert.AreEqual( 'Shared', FProject.SelectedName, False );
    Assert.WillNotRaise(
      procedure
      begin
        FProject.Select( FFileName, 'Other' );
      end, nil, 'said once' );
  finally
    SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL );
  end;
  Assert.Contains( LocalText, 'ActiveParam="Other"', False );
  Assert.AreEqual( sBefore, ParamsFileText, False );
end;

procedure TTestStartParameterClasses.TestExistsLooksBesideItsOwnFile;
begin
  TDirectory.CreateDirectory( InFolder( 'sub' ) );
  TFile.WriteAllText( InFolder( 'here.txt' ), '' );
  TFile.WriteAllText( InFolder( 'sub\there.txt' ), '' );
  WriteParamsFile( '  <Param Name="A" Condition="exists(''here.txt'')">-a</Param>'#13#10 +
    '  <Param Name="B" Condition="exists(''sub\there.txt'')">-b</Param>'#13#10 +
    '  <Param Name="Not1" Condition="exists(''there.txt'')">-n</Param>'#13#10 +
    '  <Param Name="C" Condition="exists(''' + InFolder( 'here.txt' ) + ''')">-c</Param>'#13#10 +
    '  <Param Name="D" Condition="exists(''$(ParamFilePath)here.txt'')">-d</Param>'#13#10 +
    '  <Param Name="Not2" Condition="exists('''')">-n</Param>'#13#10'  <Include File="sub\other.params"/>' );
  WriteInclude( 'sub\other.params', '  <Param Name="E" Condition="exists(''there.txt'')">-e</Param>'#13#10 +
    '  <Param Name="F" Condition="exists(''..\here.txt'')">-f</Param>'#13#10 +
    '  <Param Name="Not3" Condition="exists(''here.txt'')">-n</Param>' );
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'A,B,C,D,E,F', OfferedNames( List ), False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestAProblemLastsUntilItIsCorrected( const AItem, AReason: string );
begin
  WriteInclude( 'Project.params', '  <Param Name="P">-p</Param>'#13#10'  ' + AItem );
  var List          := TStartParamList.Create( nil );
  try
    var fnProblem: TFunc<string> := function: string
      begin
        Result      := '';
        try
          List.Reload;
        except
          on E: EStartParameterError do
            Result  := E.Message;
        end;
      end;
    try
      List.LoadFromFile( FFileName );
    except
      on EStartParameterError do ; // the first report, as before
    end;
    var sFirst      := fnProblem( );
    Assert.Contains( sFirst, AReason, False, 'the file was not read again' );
    Assert.AreEqual( sFirst, fnProblem( ), False, 'and again' );
    Assert.AreEqual( 'P', OfferedNames( List ), False );
    WriteInclude( 'Project.params', '  <Param Name="P">-p</Param>' );
    Assert.AreEqual( '', fnProblem( ), False, 'corrected' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestAProblemGoesWithTheConditionOfItsInclude;
begin
  WriteParamsFile( '  <Include File="mine.params" Condition="exists(''flag'')"/>' );
  WriteInclude( 'mine.params', '  <Param>-x</Param>' );
  TFile.WriteAllText( InFolder( 'flag' ), '' );
  var List          := TStartParamList.Create( nil );
  try
    Assert.WillRaise(
      procedure
      begin
        List.LoadFromFile( FFileName );
      end, EStartParameterError, 'in use' );
    TFile.Delete( InFolder( 'flag' ) );
    Assert.WillNotRaise(
      procedure
      begin
        List.Reload;
      end, nil, 'not in use' );
    TFile.WriteAllText( InFolder( 'flag' ), '' );
    Assert.WillRaise(
      procedure
      begin
        List.Reload;
      end, EStartParameterError, 'in use again' );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestAProblemDoesNotHideABadCondition;
begin
  WriteParamsFile( '  <Param>-x</Param>'#13#10'  <Param Name="Bad" Condition="(">-b</Param>' );
  var List          := TStartParamList.Create( nil );
  try
    var sMessage    := '';
    try
      List.LoadFromFile( FFileName );
    except
      on E: EStartParameterError do
        sMessage    := E.Message;
    end;
    Assert.Contains( sMessage, 'Param-Tag is missing', False );
    Assert.Contains( sMessage, 'Param "Bad"', False );
  finally
    List.Free;
  end;
end;

procedure TTestStartParameterClasses.TestSaveWaitsForAFileThatIsHeld;
begin
  WriteParamsFile( '      <Param   Name="A">-a</Param>' );
  var sBefore       := ParamsFileText;
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    List.ActiveParamName := 'A';
    var oHolder     := TFileStream.Create( FFileName, fmOpenRead or fmShareExclusive );
    var oThread     := TThread.CreateAnonymousThread(
      procedure
      begin
        Sleep( 100 );
        oHolder.Free;
      end );
    oThread.FreeOnTerminate := False;
    try
      oThread.Start;
      List.Save;
    finally
      oThread.WaitFor;
      oThread.Free;
    end;
  finally
    List.Free;
  end;
  Assert.AreEqual( sBefore.Replace( '<StartParameters>', '<StartParameters ActiveParam="A">' ), ParamsFileText, False );
end;

procedure TTestStartParameterClasses.TestSaveLeavesAFileItCannotRead;
begin
  WriteParamsFile( '      <Param   Name="A">-a</Param>' );
  var sBefore       := ParamsFileText;
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    List.ActiveParamName := 'A';
    // Shares deletion, so the file can be replaced, but not reading
    var hFile       := CreateFile( PChar( FFileName ), GENERIC_READ, FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0 );
    Assert.IsTrue( hFile <> INVALID_HANDLE_VALUE, 'held' );
    try
      Assert.WillRaise(
        procedure
        begin
          List.Save;
        end, EInOutError );
    finally
      CloseHandle( hFile );
    end;
    Assert.IsTrue( List.Modified, 'still to be saved' );
  finally
    List.Free;
  end;
  Assert.AreEqual( sBefore, ParamsFileText, False );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'only the .params file is there' );
end;

procedure TTestStartParameterClasses.TestAFileWrittenAnewKeepsItsEntries;
begin
  TFile.WriteAllBytes( FFileName, TEncoding.Unicode.GetBytes( '<?xml version="1.0" encoding="utf-16"?>'#13#10 +
    '<StartParameters>'#13#10'      <Param Name="A">-a</Param>'#13#10'</StartParameters>' ) );
  var List          := TStartParamList.Create( nil );
  try
    List.LoadFromFile( FFileName );
    List.ActiveParamName := 'A';
    List.Save;
    List.LoadFromFile( FFileName );
    Assert.AreEqual( 'A', List.ActiveParamName, False );
    Assert.AreEqual( '-a', List.FindParam( 'A' ).Value, False );
  finally
    List.Free;
  end;
  var aBytes        := TFile.ReadAllBytes( FFileName );
  Assert.AreEqual( $FEFF, Integer( PWord( @aBytes[ 0 ] )^ ), 'written anew, now with a byte-order mark' );
end;

procedure TTestProjectStartParams.TestFirstPickAddsOneLineToAParamsFile( const AEncoding, ALineEnd: Integer );
const
  cDeclared         : array[ Boolean ] of string = ( 'utf-8', 'windows-1252' );
begin
  var oEncoding     := TEncoding.GetEncoding( AEncoding );
  try
    var sDeclared   := cDeclared[ AEncoding = 1252 ];
    if ( AEncoding = 1200 ) or ( AEncoding = 1201 ) then
      sDeclared     := 'utf-16';
    var sBefore     := '<?xml version="1.0" encoding="' + sDeclared + '"?>'#10'<!-- team file, caf'#$E9' -->'#10 +
      '<StartParameters'#10'    Note="x">'#10#10'    <Param'#10'        Name="A"'#10'        Condition="true">-a'#9'&#65;</Param>'#10#10 +
      '      <!-- odd  indent -->'#10'    <Macro Name=''M''>1 &gt; 0</Macro>   '#10'    <Param Name="Gr'#$FC'n" ></Param>'#10#10;
    var sAfter      := '</StartParameters>'#10'<!-- the end -->';
    var sInclude    := '    <Include File="$(ParamFileName).local"/>'#10;
    if ALineEnd = 1 then
    begin
      sBefore       := sBefore.Replace( #10, #13#10 );
      sAfter        := sAfter.Replace( #10, #13#10 );
      sInclude      := sInclude.Replace( #10, #13#10 );
    end;
    TFile.WriteAllText( FFileName, sBefore + sAfter, oEncoding );

    FProject.Select( FFileName, 'A' );
    var aExpected   := oEncoding.GetPreamble + oEncoding.GetBytes( sBefore + sInclude + sAfter );
    var aActual     := TFile.ReadAllBytes( FFileName );
    Assert.AreEqual( oEncoding.GetString( aExpected ), oEncoding.GetString( aActual ), False );
    Assert.AreEqual<Integer>( Length( aExpected ), Length( aActual ), 'byte-order mark' );
    Assert.Contains( LocalText, 'ActiveParam="A"', False );

    var oFresh      := TProjectStartParams.Create;
    try
      oFresh.Refresh( FFileName );
      Assert.AreEqual( 'A', oFresh.SelectedName, False );
      Assert.AreEqual( 'A,Gr'#$FC'n', OfferedNames( oFresh.Parameters ), False );
      Assert.AreEqual( 4, oFresh.Parameters.Count, 'no second Include' );
    finally
      oFresh.Free;
    end;
  finally
    oEncoding.Free;
  end;
end;

procedure TTestProjectStartParams.TestIncludeIsAddedToAFileWithNoLineForIt( const AContent, AExpected: string );
begin
  TFile.WriteAllText( FFileName, AContent );
  WriteInclude( cLocal, '  <Param Name="Mine">-m</Param>' );
  FProject.Select( FFileName, 'Mine' );
  Assert.AreEqual( AExpected.Replace( '~', sLineBreak ), ParamsFileText, False );
  var oFresh        := TStartParamList.Create( nil );
  try
    oFresh.LoadFromFile( FFileName );
    Assert.AreEqual( 'Mine', OfferedNames( oFresh ), False );
  finally
    oFresh.Free;
  end;
end;

procedure TTestProjectStartParams.TestPickChangesOnlyTheChoiceInALocalFile( const AEncoding: Integer );
const
  cCopyright        = #$A9;
  cOmega            = #$3A9;
  cNames            : array[ 0..3 ] of string = ( 'Plain', 'a & <b> "c" ''d''', 'caf' + #$E9 + ' ' + cOmega + ' ' + #$D83D#$DE00, 'Plain' );
begin
  WriteParamsFile( '  <Param Name="Plain">-1</Param>'#13#10'  <Param Name="a &amp; &lt;b> &quot;c&quot; ''d''">-2</Param>'#13#10 +
    '  <Param Name="caf&#xE9; &#x3A9; &#x1F600;">-3</Param>'#13#10'  <Include File="$(ParamFileName).local"/>' );
  var oEncoding     := TEncoding.GetEncoding( AEncoding );
  try
    var sDeclared   := 'utf-8';
    if AEncoding = 1252 then
      sDeclared     := 'windows-1252';
    var sText       := '<?xml version="1.0" encoding="' + sDeclared + '"?>'#10'<StartParameters>'#10#10'      <!-- ' + cCopyright +
      ' mine -->'#10'  <Param'#10'    Name="Mine" >-m</Param>'#10'</StartParameters>';
    var aBytes      := oEncoding.GetBytes( sText );
    TFile.WriteAllBytes( LocalFileName, aBytes );
    for var sName in cNames do
    begin
      FProject.Select( FFileName, sName );
      var oFresh    := TProjectStartParams.Create;
      try
        oFresh.Refresh( FFileName );
        Assert.AreEqual( sName, oFresh.SelectedName, False );
      finally
        oFresh.Free;
      end;
      var sNow      := oEncoding.GetString( TFile.ReadAllBytes( LocalFileName ) );
      Assert.StartsWith( sText.Substring( 0, sText.IndexOf( '>'#10#10 ) ) + ' ActiveParam=', sNow, False );
      Assert.EndsWith( sText.Substring( sText.IndexOf( '>'#10#10 ) ), sNow, False );
    end;
    FProject.Select( FFileName, '' );
    Assert.AreEqual( aBytes, TFile.ReadAllBytes( LocalFileName ), 'as it was' );
  finally
    oEncoding.Free;
  end;
end;

procedure TTestProjectStartParams.TestIncludeIsWrittenOnceTheFileCanBe;
begin
  WriteParamsFile( '  <Param Name="A">-a</Param>'#13#10'  <Param Name="B">-b</Param>' );
  Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
  try
    Assert.WillRaise(
      procedure
      begin
        FProject.Select( FFileName, 'A' );
      end, EStartParameterIncludeError );
  finally
    SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL );
  end;
  FProject.Select( FFileName, 'B' );
  Assert.Contains( ParamsFileText, '<Include File="$(ParamFileName).local"', False );
end;

procedure TTestProjectStartParams.TestALastingProblemIsToldOnceAndDoesNotStopAPick;
begin
  WriteParamsFile( '  <Param>-x</Param>'#13#10'  <Param Name="A">-a</Param>'#13#10'  <Param Name="B">-b</Param>' );
  FProject.Select( FFileName, 'A' );
  Assert.Contains( LocalText, 'ActiveParam="A"', False, 'a first pick, before any refresh' );
  var sProblem      := RefreshProblem;
  Assert.Contains( sProblem, 'Param-Tag is missing', False );
  Assert.IsTrue( FProject.IsNewProblem( sProblem ), 'told' );
  Assert.AreEqual( sProblem, RefreshProblem, False, 'it lasts' );
  Assert.IsFalse( FProject.IsNewProblem( RefreshProblem ), 'told once' );
  FProject.Select( FFileName, 'B' );
  Assert.Contains( LocalText, 'ActiveParam="B"', False );
  Assert.IsFalse( FProject.IsNewProblem( RefreshProblem ), 'nor again after a pick' );
end;

procedure TTestProjectStartParams.TestAProblemInALocalFileWithoutAnIncludeKeepsItsMessage;
begin
  WriteParamsFile( '  <Param Name="A">-a</Param>' );
  WriteInclude( cLocal, '  <Param>-x</Param>' );
  var sFirst        := RefreshProblem;
  Assert.Contains( sFirst, 'Param-Tag is missing', False );
  Assert.AreEqual( sFirst, RefreshProblem, False );
end;

procedure TTestProjectStartParams.TestAForcedLocalFileIsMissingOnlyWhileItIs;
begin
  WriteParamsFile( '  <Param Name="A">-a</Param>'#13#10'  <Include File="$(ParamFileName).local" Force="true"/>' );
  Assert.Contains( RefreshProblem, 'File not found', False, 'not there yet' );
  FProject.Select( FFileName, 'A' );
  Assert.IsTrue( FileExists( LocalFileName ), 'written by the pick' );
  Assert.AreEqual( '', RefreshProblem, False, 'there' );
  FProject.Select( FFileName, '' );
  Assert.IsFalse( FileExists( LocalFileName ), 'deleted by picking none' );
  Assert.Contains( RefreshProblem, 'File not found', False, 'gone again' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestStartParameterClasses );
  TDUnitX.RegisterTestFixture( TTestProjectStartParams );

end.
