{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestFileActionsCoreDUnitX;

/// <summary>
/// Tests for <c>FileActionsCore</c>, File Actions' rules free of the IDE, taken from Plus Pack's
/// <c>PlusPack.Tests.FileActions</c> with the feature ( its registry round trip replaced by the settings' text round
/// trip that <c>TPluginConfig</c> streams ), plus Copy File To's naming, overwrite decision and copy, and the unit
/// output folders of every platform and configuration.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>File Actions' IDE-free rules: which commands each menu shows and when each can run, the menu layout and
  /// captions, the associate files Delete File takes, the unit output folders, the command lines given to the shell
  /// ( through a recorder in place of Windows ), the read-only switch and Copy File To on real files, the confirmation
  /// text and the settings.  Files live in a temporary folder per test.</summary>
  [ TestFixture ]
  TTestFileActionsCore = class
  private
    /// <summary>The test's temporary folder.</summary>
    FFolder: string;
    /// <summary>Makes a file in the test's folder.</summary>
    /// <param name="AName">The file's name, relative to the folder.</param>
    /// <param name="AText">Its content.</param>
    /// <returns>Its full path.</returns>
    function Touch( const AName: string; const AText: string = '' ): string;
  public
    /// <summary>Creates a new, empty folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's folder ( each test leaves its files writable ).</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves each menu's set: the Project Manager file menu without Delphi 13's duplicates ( Copy Filename,
    /// Copy File Path, Open Containing Folder ) but with Copy File To, a project node's four, a folder node's Command
    /// Line Here alone, no Project Manager menu for nothing, the editor tab without the duplicates and Read Only, the
    /// main and Tools menus with all eleven, and a folder or project refused on an editor menu.</summary>
    [ Test ]
    procedure CommandsShown_PerPlaceAndKind;
    /// <summary>Proves the layout: separators only where the group changes, never first or last, the full menu
    /// sixteen lines, the Project Manager file menu thirteen, one command alone with none, an empty set empty; and each
    /// command's group, Copy File To with the copy commands.</summary>
    [ Test ]
    procedure MenuLayout_SeparatorsBetweenGroups;
    /// <summary>Proves when each command can run on real files: an existing unit ( everything but Execute ), an
    /// executable ( Execute too ), a gone file ( only the folder commands: no Copy File To ), a folder, a project file
    /// ( no Delete, no Execute ), a <c>.dpr</c> opened as a file ( no Delete ) and nothing ( none ).</summary>
    [ Test ]
    procedure CommandEnabled_ByTargetOnDisk;
    /// <summary>Proves Read Only alone carries a check mark, and only on a read-only file.</summary>
    [ Test ]
    procedure CommandChecked_ReadOnlyOnly;
    /// <summary>Proves the captions: the file named after Copy File To, Open With, Open in Notepad and Delete File
    /// only, shortened to the length given, its ampersands doubled, and no name for nothing or a folder.</summary>
    [ Test ]
    procedure CommandCaption_NamesShortensEscapes;
    /// <summary>Proves the shortening at its boundaries: a name of exactly the length kept, one character more cut to
    /// exactly the length with its start and extension kept, the shortest allowed length, and under it refused.
    /// </summary>
    [ Test ]
    procedure ShortenName_Boundaries;
    /// <summary>Proves the shortening never halves a surrogate pair: a cut through one drops the lone half at the head
    /// and at the tail, and a pair that fits is kept whole.</summary>
    [ Test ]
    procedure ShortenName_KeepsSurrogatePairs;
    /// <summary>Proves the executable and project extensions, matched without regard to case, and their near misses.
    /// </summary>
    [ Test ]
    procedure ExecutableAndProjectFiles;
    /// <summary>Proves the associates list is trimmed, dotted, lower-cased, de-duplicated, rid of empty and invalid
    /// entries and of project extensions, and written back joined with semicolons.</summary>
    [ Test ]
    procedure ParseAssociates_NormalisesAndDrops;
    /// <summary>Proves file masks and commas are understood, as External Mod Monitor's list understands them ( such a list
    /// was taken as empty, and Delete File then left the form behind ), and that every part that cannot be used is named, so
    /// that the options page can refuse it: one with a path character or a second dot, and a project's extension.</summary>
    [ Test ]
    procedure ParseAssociates_MasksCommasAndUnusableParts;
    /// <summary>Proves the files Delete File takes: the file first, its existing associates beside it, the
    /// <c>.dcu</c> in every unit output folder too, none listed twice, a missing associate left out, nothing looked
    /// for with no output folder, no associates for a file whose own extension is not one, and never a project file.
    /// </summary>
    [ Test ]
    procedure FilesToDelete_AssociatesAndOutputFolders;
    /// <summary>Proves the unit output folder: the project's folder when empty, a relative folder with
    /// <c>$(Platform)</c> and <c>$(Config)</c> expanded under the project's, an absolute one as it is without its
    /// trailing delimiter, another macro through the resolver, and False for an unknown macro or a character no path
    /// may hold.</summary>
    [ Test ]
    procedure TryUnitOutputFolder_ExpandsAndRefuses;
    /// <summary>Proves the unit output folders of every platform and configuration: one per pair, in order, a folder
    /// two pairs share named once ( without regard to case ), and a pair whose folder cannot be resolved skipped, so
    /// Delete File takes the <c>.dcu</c> of Win32 and Win64, Debug and Release.</summary>
    [ Test ]
    procedure UnitOutputFolders_EveryPlatformAndConfig;
    /// <summary>Proves the shell commands: Command Line Here starts ComSpec ( quotes removed; blank gives cmd.exe ) in
    /// the folder, Explorer selects an existing file or opens the folder, Notepad gets the quoted file, Execute runs
    /// the file in its folder with open or runas, a batch file run elevated goes through ComSpec and
    /// changes to its folder itself ( an elevated cmd.exe starts in System32 ), and a path holding a
    /// quote is refused.</summary>
    [ Test ]
    procedure ShellCommands_Built;
    /// <summary>Proves each shell command reaches the shell with the right call, nothing reaches it for a command that
    /// cannot run or for nothing, and Copy File To, Delete File and Read Only are refused as not shell commands.
    /// </summary>
    [ Test ]
    procedure RunShellCommand_DispatchesThroughShell;
    /// <summary>Proves the read-only switch on a real file: on, then off, the file's hidden attribute kept, and a
    /// missing file raising EOSError.</summary>
    [ Test ]
    procedure ToggleReadOnly_FlipsOnlyReadOnly;
    /// <summary>Proves the confirmation names every file on a line of its own, says one file or the count, says
    /// whether the file leaves its projects, says of a form file chosen alone that its unit stays open and can write the
    /// file again ( it claimed the file was closed ), and is refused with no files.</summary>
    [ Test ]
    procedure DeleteConfirmationText_ListsEveryFile;
    /// <summary>Proves the projects holding a file: every project that lists it, each named once, matched without
    /// regard to case, none when no project lists it.</summary>
    [ Test ]
    procedure ProjectsHolding_EveryProjectWithTheFile;
    /// <summary>Proves Delete File's outcome after the recycle: everything gone, the chosen file kept ( so nothing is
    /// closed or taken out of a project ), only an associate kept, nothing gone, and no files refused; and the
    /// message: none when all went and closed, else every file named under what became of it, the recycled ones too
    /// ( a form file that went while its unit stayed was not mentioned ), and an editor that would not close.</summary>
    [ Test ]
    procedure DeleteOutcome_RecycleFirstDecisions;
    /// <summary>Proves the Read Only steps never reload over unsaved changes: a closed file only switched, an open
    /// unmodified one switched and reloaded, a modified writable one saved before it is switched, a modified read-only
    /// one switched before it is saved; the reload always last.</summary>
    [ Test ]
    procedure ReadOnlySteps_SaveBeforeReload;
    /// <summary>
    /// Proves a project's source is only switched, like the project itself, and a unit is not.  The IDE's module for a
    /// <c>.dpr</c> is the project, so Read Only reloaded the project and Project Options not yet saved were lost without a
    /// word ( seen live 2026-12-24 ).
    /// </summary>
    [ Test ]
    procedure SwitchesAttributeOnly_ProjectSourceToo;
    /// <summary>Proves the settings: the defaults, the text round trip the stored properties make ( associates and
    /// name length written and read back into fresh settings ), a stored empty associates text read as none ( not the
    /// default ), the name length clamped at both ends, a copy by Assign, and Assign from nothing refused.</summary>
    [ Test ]
    procedure Settings_DefaultsRoundTripAndClamp;
    /// <summary>Proves a target: an empty name is nothing, a kind of nothing with a name refused, a trailing delimiter
    /// dropped, the folder the folder itself or the file's, a read-only folder never a read-only file, and a name that
    /// is not a full path nothing.</summary>
    [ Test ]
    procedure Target_MakeAndFolder;
    /// <summary>Proves the Project Manager items' names, which the IDE gives their menu components: every one a valid
    /// identifier, all distinct, a negative number refused.</summary>
    [ Test ]
    procedure ProjectManagerItemName_ValidAndDistinct;
    /// <summary>Proves Copy File To's target: the file's name in the folder picked, with or without its trailing
    /// delimiter, a drive's root, and a relative folder or file refused rather than resolved against the IDE's
    /// current folder.</summary>
    [ Test ]
    procedure CopyToTarget_NamesTheCopy;
    /// <summary>Proves Copy File To's decision: a free name copied, a name that is there asked about ( never
    /// overwritten silently ), and the file itself refused, also when the names differ in case or by a <c>..</c>.
    /// </summary>
    [ Test ]
    procedure CopyToDecision_AsksBeforeReplacing;
    /// <summary>Proves what Copy File To copies: a unit with its form ( a copy without it does not compile ), each
    /// marked when its target is there, so an older form in the folder is asked about too; a unit with no form, and a
    /// form chosen alone, by itself.</summary>
    [ Test ]
    procedure CopyToFiles_UnitTakesItsForm;
    /// <summary>Proves the texts: the question names every file that is there and only those, and is refused with none;
    /// the result names every copy, and says of a unit that it keeps its unit name.</summary>
    [ Test ]
    procedure CopyToTexts_NameEveryFile;
    /// <summary>Proves the copy on real files: new copies made with the sources' content, a read-only one included; a
    /// file that appeared since the question left as it was with EOSError raised; a file replaced when agreed; nothing
    /// changed when the second file cannot be read; and no temporary file left by any of them.</summary>
    [ Test ]
    procedure CopyFilesToTargets_AllOrNoneNeverUnasked;
    /// <summary>Proves a read-only unit and form replace the ones there when agreed: the copy of a read-only file is
    /// read-only itself, and could not be written to the disk before it was moved into place.</summary>
    [ Test ]
    procedure CopyFilesToTargets_ReadOnlySourceReplaces;
    /// <summary>Proves the pair goes together: when the unit cannot be put in place after its form was, the folder is as
    /// it was: an older form back with its content and attributes, a form that was not there gone, the unit untouched
    /// and no temporary file left.  A new form beside an old unit would not open.</summary>
    [ Test ]
    procedure CopyFilesToTargets_UnitRefusedPutsTheFormBack;
    /// <summary>Proves Delete File's drive rule through a stand-in for <c>GetDriveType</c>: a fixed drive allowed;
    /// a mapped network drive, a removable drive, a CD, a RAM disk and an unknown drive refused; a UNC name refused
    /// whatever the drive type says; a relative name refused; and the volume root each is asked about.</summary>
    [ Test ]
    procedure IsOnFixedDrive_RefusesNetworkAndRemovable;
    /// <summary>Proves the primary files that take their associates: <c>.pas</c>, <c>.dpr</c> and <c>.dpk</c> in any
    /// case, and not <c>.dfm</c>, <c>.dcu</c>, <c>.inc</c> or a name with no extension.</summary>
    [ Test ]
    procedure IsSourceFile_PrimaryFilesOnly;
    /// <summary>Proves who asks "Save it first?": Copy File To, Open With, Open in Notepad, Execute and Execute as
    /// Admin on a modified file; never on an unmodified one; never the commands that do not read the file
    /// ( Copy Filename, Copy File Path, Command Line Here, Open Containing Folder, Delete File, Read Only ).</summary>
    [ Test ]
    procedure NeedsSaveFirst_CommandsThatReadTheFile;
    /// <summary>Proves a batch file whose path holds %NAME% is not run elevated: cmd would put the variable's value there and run
    /// another file with full rights.  One percent sign is harmless, and so is a program, which cmd never sees.</summary>
    [ Test ]
    procedure ExecuteAsAdmin_RefusesAVariableInABatchPath;
    /// <summary>Proves a left-over file goes to the Recycle Bin, is left when it cannot, and a missing one asks the shell nothing.</summary>
    [ Test ]
    procedure RecycleLeftover_NeverDeletesForGood;
    /// <summary>Proves an empty folder is removed, one with files or a missing one passes without a word,
    /// and an empty folder Windows refuses to remove is reported by name.</summary>
    [ Test ]
    procedure RemoveEmptyFolder_ReportsOnlyARefusal;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils,
  FileActionsCore;

type
  /// <summary>Records every call made to it in place of Windows' shell.</summary>
  TRecordingShell = class( TInterfacedObject, IFileActionsShell )
  public
    /// <summary>The calls, as <c>Copy:</c>, <c>Run:verb|file|parameters|folder</c>, <c>OpenWith:</c>,
    /// <c>CanRecycle:</c> and <c>Recycle:</c> lines.</summary>
    Calls: TArray<string>;
    /// <summary>What CanRecycle answers; empty for yes.</summary>
    Refusal: string;
    /// <summary>True to have Recycle leave every file.</summary>
    Leaves: Boolean;
    /// <summary>Records the text.</summary>
    /// <param name="AText">The text.</param>
    procedure CopyText( const AText: string );
    /// <summary>Records the command.</summary>
    /// <param name="ACommand">The command.</param>
    procedure Run( const ACommand: TShellCommand );
    /// <summary>Records the file.</summary>
    /// <param name="AFileName">The file.</param>
    procedure OpenWith( const AFileName: string );
    /// <summary>Records the files and says they can go, unless there is a <see cref="Refusal"/>.</summary>
    /// <param name="AFiles">The files.</param>
    /// <param name="AReason">The refusal.</param>
    /// <returns>True without one.</returns>
    function CanRecycle( const AFiles: TArray<string>; out AReason: string ): Boolean;
    /// <summary>Records the files and says every one went, or with <see cref="Leaves"/> none.</summary>
    /// <param name="AFiles">The files.</param>
    /// <param name="AUnattended">True adds an <c>Unattended</c> line.</param>
    /// <param name="AResult"><c>S_OK</c>, or <c>E_FAIL</c>.</param>
    /// <returns>The files left.</returns>
    function Recycle( const AFiles: TArray<string>; const AUnattended: Boolean; out AResult: HRESULT ): TArray<string>;
  end;

procedure TRecordingShell.CopyText( const AText: string );
begin
  Calls             := Calls + [ 'Copy:' + AText ];
end;

procedure TRecordingShell.Run( const ACommand: TShellCommand );
begin
  Calls             := Calls + [ 'Run:' + ACommand.Verb + '|' + ACommand.FileName + '|' + ACommand.Parameters + '|' +
    ACommand.Directory ];
end;

procedure TRecordingShell.OpenWith( const AFileName: string );
begin
  Calls             := Calls + [ 'OpenWith:' + AFileName ];
end;

function TRecordingShell.CanRecycle( const AFiles: TArray<string>; out AReason: string ): Boolean;
begin
  Calls             := Calls + [ 'CanRecycle:' + string.Join( ';', AFiles ) ];
  AReason           := Refusal;
  Result            := Refusal = '';
end;

function TRecordingShell.Recycle( const AFiles: TArray<string>; const AUnattended: Boolean;
  out AResult: HRESULT ): TArray<string>;
begin
  if AUnattended then
    Calls           := Calls + [ 'Unattended' ];
  Calls             := Calls + [ 'Recycle:' + string.Join( ';', AFiles ) ];
  AResult           := S_OK;
  Result            := nil;
  if Leaves then
  begin
    AResult         := E_FAIL;
    Result          := AFiles;
  end;
end;

/// <summary>A commands set as text, for readable failures.</summary>
/// <param name="ACommands">The set.</param>
/// <returns>The ordinals, comma separated.</returns>
function SetText( const ACommands: TFileActionCommands ): string;
begin
  Result            := '';
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
    if Command in ACommands then
      Result        := Result + IntToStr( Ord( Command ) ) + ',';
end;

/// <summary>Says every file asked about exists.</summary>
/// <param name="AFile">The file.</param>
/// <returns>True.</returns>
function EveryFileThere( AFile: string ): Boolean;
begin
  Result            := True;
end;

{ TTestFileActionsCore }

procedure TTestFileActionsCore.Setup;
begin
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtFileActionsTests-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );
end;

procedure TTestFileActionsCore.TearDown;
begin
  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  // Cleared here, or the per-test leak check charges it to the test
  FFolder           := '';
end;

function TTestFileActionsCore.Touch( const AName, AText: string ): string;
begin
  Result            := TPath.Combine( FFolder, AName );
  TDirectory.CreateDirectory( TPath.GetDirectoryName( Result ) );
  TFile.WriteAllText( Result, AText );
end;

procedure TTestFileActionsCore.CommandsShown_PerPlaceAndKind;
begin
  Assert.AreEqual( SetText( [ facCopyFileTo, facCommandLineHere, facOpenWith, facOpenInNotepad, facDeleteFile,
    facReadOnly, facExecute, facExecuteAsAdmin ] ), SetText( CommandsShown( fapProjectManager, ftkFile ) ),
    'Project Manager file' );
  Assert.AreEqual( SetText( [ facCommandLineHere, facOpenWith, facOpenInNotepad, facReadOnly ] ),
    SetText( CommandsShown( fapProjectManager, ftkProject ) ), 'Project Manager project' );
  Assert.AreEqual( SetText( [ facCommandLineHere ] ), SetText( CommandsShown( fapProjectManager, ftkFolder ) ),
    'Project Manager folder' );
  Assert.AreEqual( '', SetText( CommandsShown( fapProjectManager, ftkNone ) ), 'Project Manager nothing' );
  var Tab           : TFileActionCommands := [ facCopyFileTo, facCommandLineHere, facOpenWith, facOpenInNotepad,
    facDeleteFile, facExecute, facExecuteAsAdmin ];
  Assert.AreEqual( SetText( Tab ), SetText( CommandsShown( fapEditorTab, ftkFile ) ), 'editor tab' );
  Assert.AreEqual( SetText( Tab ), SetText( CommandsShown( fapEditorTab, ftkNone ) ), 'editor tab, no file' );
  var All           : TFileActionCommands := [ Low( TFileActionCommand )..High( TFileActionCommand ) ];
  Assert.AreEqual( SetText( All ), SetText( CommandsShown( fapMainMenu, ftkFile ) ), 'main menu' );
  Assert.AreEqual( SetText( All ), SetText( CommandsShown( fapToolsMenu, ftkNone ) ), 'Tools menu' );
  Assert.WillRaise(
    procedure
    begin
      CommandsShown( fapEditorTab, ftkFolder );
    end, EArgumentException );
  Assert.WillRaise(
    procedure
    begin
      CommandsShown( fapMainMenu, ftkProject );
    end, EArgumentException );
end;

procedure TTestFileActionsCore.MenuLayout_SeparatorsBetweenGroups;
begin
  var Full          := MenuLayout( [ Low( TFileActionCommand )..High( TFileActionCommand ) ] );
  Assert.AreEqual( 16, Length( Full ), 'eleven commands, five separators' );
  var Separators    := '';
  for var I := 0 to High( Full ) do
    if Full[ I ].IsSeparator then
      Separators    := Separators + IntToStr( I ) + ',';
  Assert.AreEqual( '3,6,9,11,13,', Separators, 'separators between the six groups' );
  Assert.AreEqual( Ord( facCopyFileName ), Ord( Full[ 0 ].Command ) );
  Assert.AreEqual( Ord( facCopyFileTo ), Ord( Full[ 2 ].Command ) );
  Assert.AreEqual( Ord( facExecuteAsAdmin ), Ord( Full[ 15 ].Command ) );
  var FileMenu      := MenuLayout( CommandsShown( fapProjectManager, ftkFile ) );
  Assert.AreEqual( 13, Length( FileMenu ) );
  Assert.IsFalse( FileMenu[ 0 ].IsSeparator, 'never a separator first' );
  Assert.AreEqual( Ord( facCopyFileTo ), Ord( FileMenu[ 0 ].Command ) );
  Assert.IsTrue( FileMenu[ 1 ].IsSeparator );
  Assert.AreEqual( Ord( facCommandLineHere ), Ord( FileMenu[ 2 ].Command ) );
  Assert.IsFalse( FileMenu[ 12 ].IsSeparator, 'never a separator last' );
  var One           := MenuLayout( [ facCommandLineHere ] );
  Assert.AreEqual( 1, Length( One ) );
  Assert.IsFalse( One[ 0 ].IsSeparator );
  Assert.AreEqual( 0, Length( MenuLayout( [ ] ) ) );
  Assert.AreEqual( 2, Length( MenuLayout( [ facOpenWith, facOpenInNotepad ] ) ), 'one group, no separator' );
  Assert.AreEqual( 0, CommandGroup( facCopyFileName ) );
  Assert.AreEqual( 0, CommandGroup( facCopyFilePath ) );
  Assert.AreEqual( 0, CommandGroup( facCopyFileTo ) );
  Assert.AreEqual( 1, CommandGroup( facCommandLineHere ) );
  Assert.AreEqual( 1, CommandGroup( facOpenContainingFolder ) );
  Assert.AreEqual( 2, CommandGroup( facOpenWith ) );
  Assert.AreEqual( 2, CommandGroup( facOpenInNotepad ) );
  Assert.AreEqual( 3, CommandGroup( facDeleteFile ) );
  Assert.AreEqual( 4, CommandGroup( facReadOnly ) );
  Assert.AreEqual( 5, CommandGroup( facExecute ) );
  Assert.AreEqual( 5, CommandGroup( facExecuteAsAdmin ) );
end;

procedure TTestFileActionsCore.CommandEnabled_ByTargetOnDisk;
begin
  var UnitFile      := TFileActionsTarget.Make( ftkFile, Touch( 'Unit1.pas' ) );
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
    Assert.AreEqual( not ( Command in [ facExecute, facExecuteAsAdmin ] ), CommandEnabled( Command, UnitFile ),
      'unit, command ' + IntToStr( Ord( Command ) ) );
  var Exe           := TFileActionsTarget.Make( ftkFile, Touch( 'Tool.EXE' ) );
  Assert.IsTrue( CommandEnabled( facExecute, Exe ) );
  Assert.IsTrue( CommandEnabled( facExecuteAsAdmin, Exe ) );
  var Gone          := TFileActionsTarget.Make( ftkFile, TPath.Combine( FFolder, 'Gone.pas' ) );
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
    Assert.AreEqual( Command in [ facCopyFilePath, facCommandLineHere, facOpenContainingFolder ],
      CommandEnabled( Command, Gone ), 'gone file, command ' + IntToStr( Ord( Command ) ) );
  var GoneFolder    := TFileActionsTarget.Make( ftkFile, TPath.Combine( FFolder, 'NoSuchFolder\Gone.pas' ) );
  Assert.IsFalse( CommandEnabled( facCommandLineHere, GoneFolder ), 'no folder, no command line' );
  var Folder        := TFileActionsTarget.Make( ftkFolder, FFolder );
  Assert.IsTrue( CommandEnabled( facCommandLineHere, Folder ) );
  Assert.IsTrue( CommandEnabled( facCopyFilePath, Folder ) );
  Assert.IsFalse( CommandEnabled( facOpenWith, Folder ), 'a folder is no file to open' );
  Assert.IsFalse( CommandEnabled( facCopyFileTo, Folder ), 'a folder is no file to copy' );
  Assert.IsFalse( CommandEnabled( facDeleteFile, Folder ) );
  Assert.IsFalse( CommandEnabled( facReadOnly, Folder ) );
  var Project       := TFileActionsTarget.Make( ftkProject, Touch( 'Project1.dproj' ) );
  Assert.IsTrue( CommandEnabled( facOpenWith, Project ) );
  Assert.IsTrue( CommandEnabled( facReadOnly, Project ) );
  Assert.IsFalse( CommandEnabled( facDeleteFile, Project ), 'a project node is never deleted' );
  Assert.IsFalse( CommandEnabled( facExecute, Project ) );
  var Source        := TFileActionsTarget.Make( ftkFile, Touch( 'Project1.dpr' ) );
  Assert.IsFalse( CommandEnabled( facDeleteFile, Source ), 'a project''s source is never deleted' );
  Assert.IsTrue( CommandEnabled( facOpenInNotepad, Source ) );
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
    Assert.IsFalse( CommandEnabled( Command, TFileActionsTarget.None ), 'nothing, command ' + IntToStr( Ord( Command ) ) );
end;

procedure TTestFileActionsCore.CommandChecked_ReadOnlyOnly;
begin
  var FileName      := Touch( 'Locked.pas' );
  Assert.IsFalse( CommandChecked( facReadOnly, TFileActionsTarget.Make( ftkFile, FileName ) ) );
  Winapi.Windows.SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_READONLY );
  try
    var Locked      := TFileActionsTarget.Make( ftkFile, FileName );
    Assert.IsTrue( Locked.IsReadOnly );
    Assert.IsTrue( CommandChecked( facReadOnly, Locked ) );
    for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
      if Command <> facReadOnly then
        Assert.IsFalse( CommandChecked( Command, Locked ), 'command ' + IntToStr( Ord( Command ) ) );
  finally
    // Writable again, so the folder can be deleted
    Winapi.Windows.SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_NORMAL );
  end;
end;

procedure TTestFileActionsCore.CommandCaption_NamesShortensEscapes;
begin
  var Target        := TFileActionsTarget.Make( ftkFile, TPath.Combine( FFolder, 'Unit1.pas' ) );
  Assert.AreEqual( 'Copy File To... (Unit1.pas)', CommandCaption( facCopyFileTo, Target, 30 ) );
  Assert.AreEqual( 'Open With... (Unit1.pas)', CommandCaption( facOpenWith, Target, 30 ) );
  Assert.AreEqual( 'Open in Notepad (Unit1.pas)', CommandCaption( facOpenInNotepad, Target, 30 ) );
  Assert.AreEqual( 'Delete File... (Unit1.pas)', CommandCaption( facDeleteFile, Target, 30 ) );
  Assert.AreEqual( 'Copy Filename', CommandCaption( facCopyFileName, Target, 30 ) );
  Assert.AreEqual( 'Copy File Path', CommandCaption( facCopyFilePath, Target, 30 ) );
  Assert.AreEqual( 'Command Line Here', CommandCaption( facCommandLineHere, Target, 30 ) );
  Assert.AreEqual( 'Open Containing Folder', CommandCaption( facOpenContainingFolder, Target, 30 ) );
  Assert.AreEqual( 'Read Only', CommandCaption( facReadOnly, Target, 30 ) );
  Assert.AreEqual( 'Execute', CommandCaption( facExecute, Target, 30 ) );
  Assert.AreEqual( 'Execute as Admin', CommandCaption( facExecuteAsAdmin, Target, 30 ) );
  var Project       := TFileActionsTarget.Make( ftkProject, TPath.Combine( FFolder, 'P&Q.dproj' ) );
  Assert.AreEqual( 'Open With... (P&&Q.dproj)', CommandCaption( facOpenWith, Project, 30 ), 'ampersand doubled' );
  var Long          := TFileActionsTarget.Make( ftkFile, TPath.Combine( FFolder, 'AVeryLongUnitNameIndeed.pas' ) );
  Assert.AreEqual( 'Open With... (AVery...d.pas)', CommandCaption( facOpenWith, Long, 13 ) );
  Assert.AreEqual( 'Open With...', CommandCaption( facOpenWith, TFileActionsTarget.None, 30 ), 'nothing named' );
  Assert.AreEqual( 'Delete File...', CommandCaption( facDeleteFile, TFileActionsTarget.Make( ftkFolder, FFolder ), 30 ),
    'a folder is not named' );
end;

procedure TTestFileActionsCore.ShortenName_Boundaries;
begin
  Assert.AreEqual( 'Unit1.pas', ShortenName( 'Unit1.pas', 9 ), 'exactly the length' );
  var Cut           := ShortenName( 'Unit10.pas', 9 );
  Assert.AreEqual( 9, Length( Cut ) );
  Assert.AreEqual( 'Uni...pas', Cut );
  Assert.AreEqual( 'ABCDEFGHIJ', ShortenName( 'ABCDEFGHIJ', 120 ) );
  Assert.AreEqual( 'ABCD...pas', ShortenName( 'ABCDEFGHIJKLMNOPQRSTUVWXYZ.pas', 10 ) );
  Assert.AreEqual( 'A...s', ShortenName( 'Abcdefghs', 5 ), 'the shortest allowed' );
  Assert.AreEqual( '', ShortenName( '', 5 ) );
  Assert.WillRaise(
    procedure
    begin
      ShortenName( 'Abcdefghs', 4 );
    end, EArgumentOutOfRangeException );
  Assert.AreEqual( 'A&&B', EscapeAmpersands( 'A&B' ) );
  Assert.AreEqual( '&&&&', EscapeAmpersands( '&&' ) );
end;

procedure TTestFileActionsCore.ShortenName_KeepsSurrogatePairs;
const
  // U+1F600, outside the Basic Multilingual Plane: two UTF-16 code units
  cSmile            = #$D83D#$DE00;
begin
  // 12 code units; at 7 the head cut ( 2 ) and the tail cut ( 2 ) each fall inside a pair
  var Name          := 'X' + cSmile + 'middle' + cSmile + 'a';
  Assert.AreEqual( 'X...a', ShortenName( Name, 7 ), 'both halves dropped' );
  // At 9 the head ( 3 ) and the tail ( 3 ) end and start on pair boundaries
  Assert.AreEqual( 'X' + cSmile + '...' + cSmile + 'a', ShortenName( Name, 9 ), 'pairs kept whole' );
  Assert.AreEqual( 'AB...a', ShortenName( 'AB' + cSmile + 'cdefgh' + cSmile + 'a', 7 ), 'only the tail half dropped' );
end;

procedure TTestFileActionsCore.ExecutableAndProjectFiles;
begin
  Assert.IsTrue( IsExecutableFile( 'C:\a\b.exe' ) );
  Assert.IsTrue( IsExecutableFile( 'C:\a\b.BAT' ) );
  Assert.IsTrue( IsExecutableFile( 'C:\a\b.cmd' ) );
  Assert.IsTrue( IsExecutableFile( 'C:\a\b.Com' ) );
  Assert.IsFalse( IsExecutableFile( 'C:\a\b.exe.txt' ) );
  Assert.IsFalse( IsExecutableFile( 'C:\a\b.dll' ) );
  Assert.IsFalse( IsExecutableFile( 'C:\a\exe' ) );
  Assert.IsFalse( IsExecutableFile( '' ) );
  Assert.IsTrue( IsProjectFile( 'C:\a\P.dpr' ) );
  Assert.IsTrue( IsProjectFile( 'C:\a\P.DPK' ) );
  Assert.IsTrue( IsProjectFile( 'C:\a\P.dproj' ) );
  Assert.IsTrue( IsProjectFile( 'C:\a\G.groupproj' ) );
  Assert.IsFalse( IsProjectFile( 'C:\a\P.pas' ) );
  Assert.IsFalse( IsProjectFile( 'C:\a\P.dproj.local' ) );
end;

procedure TTestFileActionsCore.ParseAssociates_NormalisesAndDrops;
begin
  Assert.AreEqual( '.pas;.dfm;.dcu', AssociatesText( ParseAssociates( ' pas ; .DFM;;.dcu;.pas;a.b;\x;.;  ;.h*' ) ) );
  Assert.AreEqual( 0, Length( ParseAssociates( '' ) ) );
  Assert.AreEqual( 0, Length( ParseAssociates( ' ; ;' ) ) );
  Assert.AreEqual( '.res', AssociatesText( ParseAssociates( 'RES' ) ) );
  Assert.AreEqual( '', AssociatesText( [ ] ) );
  Assert.AreEqual( '.pas;.dfm', AssociatesText( ParseAssociates( '.pas;.dproj;dpr;.DPK;.dfm;groupproj' ) ),
    'project extensions dropped' );
end;

procedure TTestFileActionsCore.ParseAssociates_MasksCommasAndUnusableParts;
begin
  var Unusable      : TArray<string>;
  Assert.AreEqual( '.pas;.dfm', AssociatesText( ParseAssociates( '*.pas;*.dfm', Unusable ) ), 'masks' );
  Assert.AreEqual( '', string.Join( '|', Unusable ), 'masks: all used' );
  Assert.AreEqual( '.pas;.dfm;.dcu', AssociatesText( ParseAssociates( '.pas,.dfm dcu', Unusable ) ), 'commas and spaces' );
  Assert.AreEqual( '', string.Join( '|', Unusable ), 'commas: all used' );
  Assert.AreEqual( '.pas', AssociatesText( ParseAssociates( '.pas;;a.b;.dproj;x\y;.pas;*.*', Unusable ) ) );
  Assert.AreEqual( 'a.b|x\y|*.*|.dproj', string.Join( '|', Unusable ), 'each named; the empty part and the duplicate are no mistake' );
end;

procedure TTestFileActionsCore.FilesToDelete_AssociatesAndOutputFolders;
begin
  var Existing      := TStringList.Create;
  try
    Existing.CaseSensitive := False;
    var Exists      : TPredicate<string> :=
      function( AFile: string ): Boolean
      begin
        Result      := Existing.IndexOf( AFile ) >= 0;
      end;
    Existing.Add( 'C:\P\Unit1.pas' );
    Existing.Add( 'C:\P\Unit1.dfm' );
    Existing.Add( 'C:\P\Unit1.dcu' );
    Existing.Add( 'C:\P\Win64\Debug\Unit1.dcu' );
    Existing.Add( 'C:\P\Win64\Release\Unit1.dcu' );
    Existing.Add( 'C:\P\Win32\Debug\Unit1.dcu' );
    Existing.Add( 'C:\P\Win32\Release\Unit1.dcu' );
    var Associates  := ParseAssociates( cDefaultAssociates );
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dfm;C:\P\Unit1.dcu;C:\P\Win32\Debug\Unit1.dcu;' +
      'C:\P\Win32\Release\Unit1.dcu;C:\P\Win64\Debug\Unit1.dcu;C:\P\Win64\Release\Unit1.dcu',
      string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas', Associates, [ 'C:\P\Win32\Debug', 'C:\P\Win32\Release',
      'C:\P\Win64\Debug', 'C:\P\Win64\Release' ], Exists ) ), 'every platform and configuration' );
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dfm;C:\P\Unit1.dcu',
      string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas', Associates, [ ], Exists ) ), 'no output folder' );
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dfm;C:\P\Unit1.dcu',
      string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas', Associates, [ 'c:\p\' ], Exists ) ), 'the same folder once' );
    Assert.AreEqual( 'C:\P\Unit1.dfm', string.Join( ';', FilesToDelete( 'C:\P\Unit1.dfm', Associates,
      [ 'C:\P\Win64\Debug' ], Exists ) ), 'a form chosen is deleted alone' );
    Assert.AreEqual( 'C:\P\Win64\Debug\Unit1.dcu', string.Join( ';', FilesToDelete( 'C:\P\Win64\Debug\Unit1.dcu',
      Associates, [ 'C:\P\Win64\Release' ], Exists ) ), 'a .dcu chosen is deleted alone' );
    Assert.AreEqual( 'C:\P\Unit1.pas', string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas', [ ], [ 'C:\P\Win64\Debug' ],
      Exists ) ), 'no associates' );
    Assert.AreEqual( 'C:\P\Unit1.txt', string.Join( ';', FilesToDelete( 'C:\P\Unit1.txt', Associates,
      [ 'C:\P\Win64\Debug' ], Exists ) ), 'not a source file' );
    // The source takes its associates even when its own extension is not in the list
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dfm', string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas',
      [ '.dfm' ], [ ], Exists ) ), 'a source file with .dfm alone listed' );
    Existing.Delete( Existing.IndexOf( 'C:\P\Unit1.dfm' ) );
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dcu', string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas', Associates,
      [ ], Exists ) ), 'a missing associate left out' );
    // With no output folder nothing is looked for in the drive's root, even where every file asked about exists
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dfm;C:\P\Unit1.dcu', string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas',
      Associates, [ '' ], EveryFileThere ) ), 'no output folder, every file there' );
    // A list made in code ( not read ) holding a project extension still never adds the project file
    Assert.AreEqual( 'C:\P\Unit1.pas;C:\P\Unit1.dfm', string.Join( ';', FilesToDelete( 'C:\P\Unit1.pas',
      [ '.pas', '.dpr', '.dfm', '.dproj', '.dpk', '.groupproj' ], [ ], EveryFileThere ) ), 'never a project file' );
  finally
    Existing.Free;
  end;
end;

procedure TTestFileActionsCore.TryUnitOutputFolder_ExpandsAndRefuses;
begin
  var Folder        : string;
  Assert.IsTrue( TryUnitOutputFolder( 'C:\P\Project1.dproj', '', 'Win64', 'Debug', nil, Folder ) );
  Assert.AreEqual( 'C:\P', Folder, 'empty is the project''s folder' );
  Assert.IsTrue( TryUnitOutputFolder( 'C:\P\Project1.dproj', '.\$(Platform)\$(Config)', 'Win64', 'Release', nil,
    Folder ) );
  Assert.AreEqual( 'C:\P\Win64\Release', Folder );
  Assert.IsTrue( TryUnitOutputFolder( 'C:\P\Project1.dproj', ' D:\Out\$(platform)\ ', 'Win32', 'Debug', nil, Folder ) );
  Assert.AreEqual( 'D:\Out\Win32', Folder, 'absolute, trimmed, no trailing delimiter' );
  Assert.IsTrue( TryUnitOutputFolder( 'C:\P\Project1.dproj', '$(DCU)\x', 'Win32', 'Debug',
    function( const AName: string; out AValue: string ): Boolean
    begin
      AValue        := 'E:\Units';
      Result        := AName = 'DCU';
    end, Folder ) );
  Assert.AreEqual( 'E:\Units\x', Folder, 'another macro through the resolver' );
  Assert.IsFalse( TryUnitOutputFolder( 'C:\P\Project1.dproj', '$(Nope)\x', 'Win32', 'Debug', nil, Folder ) );
  Assert.IsFalse( TryUnitOutputFolder( 'C:\P\Project1.dproj', 'a|b', 'Win32', 'Debug', nil, Folder ) );
end;

procedure TTestFileActionsCore.UnitOutputFolders_EveryPlatformAndConfig;
begin
  var Settings      : TArray<TUnitOutputSetting> := [
    TUnitOutputSetting.Make( 'Win64', 'Debug', '.\$(Platform)\$(Config)' ),
    TUnitOutputSetting.Make( 'Win32', 'Debug', '.\$(Platform)\$(Config)' ),
    TUnitOutputSetting.Make( 'Win32', 'Release', '.\$(Platform)\$(Config)' ),
    TUnitOutputSetting.Make( 'Win64', 'Release', '.\$(Platform)\$(Config)' ),
    // The active pair is listed first by the feature and again among the configurations: named once
    TUnitOutputSetting.Make( 'win64', 'debug', '.\$(Platform)\$(Config)' ),
    TUnitOutputSetting.Make( 'Win64', 'Odd', '$(Nope)\x' ) ];
  Assert.AreEqual( 'C:\P\Win64\Debug;C:\P\Win32\Debug;C:\P\Win32\Release;C:\P\Win64\Release',
    string.Join( ';', UnitOutputFolders( 'C:\P\Project1.dproj', Settings, nil ) ) );
  Assert.AreEqual( 'D:\Dcu', string.Join( ';', UnitOutputFolders( 'C:\P\Project1.dproj', [
    TUnitOutputSetting.Make( 'Win32', 'Debug', 'D:\Dcu' ), TUnitOutputSetting.Make( 'Win64', 'Release', 'd:\dcu\' ) ],
    nil ) ), 'one folder for every pair' );
  Assert.AreEqual( 0, Length( UnitOutputFolders( 'C:\P\Project1.dproj', [ ], nil ) ), 'no settings' );
end;

procedure TTestFileActionsCore.ShellCommands_Built;
begin
  var Current       := GetCurrentDir;
  var Cmd           := CommandLineHereCommand( 'C:\P', ' "C:\Windows\system32\cmd.exe" ' );
  Assert.AreEqual( 'open', Cmd.Verb );
  Assert.AreEqual( 'C:\Windows\system32\cmd.exe', Cmd.FileName );
  Assert.AreEqual( '', Cmd.Parameters );
  Assert.AreEqual( 'C:\P', Cmd.Directory );
  Assert.AreEqual( 'cmd.exe', CommandLineHereCommand( 'C:\P', '  ' ).FileName );
  Assert.AreEqual( Current, GetCurrentDir, 'the process''s own folder is never changed' );
  var FileName      := Touch( 'My Unit.pas' );
  var Select        := OpenContainingFolderCommand( TFileActionsTarget.Make( ftkFile, FileName ) );
  Assert.AreEqual( 'explorer.exe', Select.FileName );
  Assert.AreEqual( '/select,"' + FileName + '"', Select.Parameters );
  Assert.AreEqual( FFolder, Select.Directory );
  var Gone          := OpenContainingFolderCommand( TFileActionsTarget.Make( ftkFile, TPath.Combine( FFolder,
    'Gone.pas' ) ) );
  Assert.AreEqual( '"' + FFolder + '"', Gone.Parameters, 'a gone file opens its folder' );
  Assert.AreEqual( '"' + FFolder + '"', OpenContainingFolderCommand( TFileActionsTarget.Make( ftkFolder,
    FFolder ) ).Parameters );
  var Notepad       := NotepadCommand( 'C:\P\a b.txt' );
  Assert.AreEqual( 'open', Notepad.Verb );
  Assert.AreEqual( 'notepad.exe', Notepad.FileName );
  Assert.AreEqual( '"C:\P\a b.txt"', Notepad.Parameters );
  Assert.AreEqual( 'C:\P', Notepad.Directory );
  var Run           := ExecuteCommand( 'C:\P\Tool.exe', False, 'C:\W\cmd.exe' );
  Assert.AreEqual( 'open', Run.Verb );
  Assert.AreEqual( 'C:\P\Tool.exe', Run.FileName );
  Assert.AreEqual( '', Run.Parameters );
  Assert.AreEqual( 'C:\P', Run.Directory );
  var Admin         := ExecuteCommand( 'C:\P\Tool.exe', True, 'C:\W\cmd.exe' );
  Assert.AreEqual( 'runas', Admin.Verb );
  Assert.AreEqual( 'C:\P\Tool.exe', Admin.FileName, 'a program runs elevated itself' );
  Assert.AreEqual( 'C:\P\Tool.COM', ExecuteCommand( 'C:\P\Tool.COM', True, 'C:\W\cmd.exe' ).FileName );
  // A batch file run elevated goes through the command processor: batfile may have no runas verb
  var Batch         := ExecuteCommand( 'C:\P Q\Build.bat', True, '"C:\W\cmd.exe"' );
  Assert.AreEqual( 'runas', Batch.Verb );
  Assert.AreEqual( 'C:\W\cmd.exe', Batch.FileName );
  // The folder is part of the command: an elevated cmd.exe starts in System32 whatever folder it is given
  Assert.AreEqual( '/c "pushd "C:\P Q" && "C:\P Q\Build.bat" & popd"', Batch.Parameters );
  Assert.AreEqual( 'C:\P Q', Batch.Directory );
  Assert.AreEqual( 'cmd.exe', ExecuteCommand( 'C:\P\Go.CMD', True, '' ).FileName, 'no ComSpec' );
  var PlainBatch    := ExecuteCommand( 'C:\P\Build.bat', False, 'C:\W\cmd.exe' );
  Assert.AreEqual( 'open', PlainBatch.Verb, 'Execute opens a batch file itself' );
  Assert.AreEqual( 'C:\P\Build.bat', PlainBatch.FileName );
  Assert.AreEqual( '"C:\x"', QuotePath( 'C:\x' ) );
  Assert.WillRaise(
    procedure
    begin
      QuotePath( 'C:\x"y' );
    end, EArgumentException );
end;

procedure TTestFileActionsCore.RunShellCommand_DispatchesThroughShell;
begin
  var FileName      := Touch( 'Unit1.pas' );
  var Exe           := Touch( 'Tool.exe' );
  var Bat           := Touch( 'Go.bat' );
  var Target        := TFileActionsTarget.Make( ftkFile, FileName );
  var Recorder      := TRecordingShell.Create;
  var Shell         : IFileActionsShell := Recorder;
  RunShellCommand( facCopyFileName, Target, Shell, 'cmd.exe' );
  RunShellCommand( facCopyFilePath, Target, Shell, 'cmd.exe' );
  RunShellCommand( facCommandLineHere, Target, Shell, 'X:\cmd.exe' );
  RunShellCommand( facOpenContainingFolder, Target, Shell, '' );
  RunShellCommand( facOpenWith, Target, Shell, '' );
  RunShellCommand( facOpenInNotepad, Target, Shell, '' );
  RunShellCommand( facExecute, TFileActionsTarget.Make( ftkFile, Exe ), Shell, '' );
  RunShellCommand( facExecuteAsAdmin, TFileActionsTarget.Make( ftkFile, Exe ), Shell, '' );
  RunShellCommand( facExecuteAsAdmin, TFileActionsTarget.Make( ftkFile, Bat ), Shell, 'X:\cmd.exe' );
  Assert.AreEqual( 9, Length( Recorder.Calls ) );
  Assert.AreEqual( 'Copy:' + FileName, Recorder.Calls[ 0 ] );
  Assert.AreEqual( 'Copy:' + FFolder + '\', Recorder.Calls[ 1 ], 'the folder with its trailing backslash' );
  Assert.AreEqual( 'Run:open|X:\cmd.exe||' + FFolder, Recorder.Calls[ 2 ] );
  Assert.AreEqual( 'Run:open|explorer.exe|/select,"' + FileName + '"|' + FFolder, Recorder.Calls[ 3 ] );
  Assert.AreEqual( 'OpenWith:' + FileName, Recorder.Calls[ 4 ] );
  Assert.AreEqual( 'Run:open|notepad.exe|"' + FileName + '"|' + FFolder, Recorder.Calls[ 5 ] );
  Assert.AreEqual( 'Run:open|' + Exe + '||' + FFolder, Recorder.Calls[ 6 ] );
  Assert.AreEqual( 'Run:runas|' + Exe + '||' + FFolder, Recorder.Calls[ 7 ] );
  Assert.AreEqual( 'Run:runas|X:\cmd.exe|/c "pushd "' + FFolder + '" && "' + Bat + '" & popd"|' + FFolder, Recorder.Calls[ 8 ], 'ComSpec runs a batch' );
  Assert.WillRaise(
    procedure
    begin
      RunShellCommand( facExecute, Target, Shell, '' );
    end, EFileActionsError );
  Assert.WillRaise(
    procedure
    begin
      RunShellCommand( facOpenWith, TFileActionsTarget.Make( ftkFile, TPath.Combine( FFolder, 'Gone.pas' ) ), Shell,
        '' );
    end, EFileActionsError );
  Assert.WillRaise(
    procedure
    begin
      RunShellCommand( facCopyFileName, TFileActionsTarget.None, Shell, '' );
    end, EFileActionsError );
  for var Command in [ facCopyFileTo, facDeleteFile, facReadOnly ] do
    Assert.WillRaise(
      procedure
      begin
        RunShellCommand( Command, Target, Shell, '' );
      end, EInvalidOpException, 'command ' + IntToStr( Ord( Command ) ) );
  Assert.AreEqual( 9, Length( Recorder.Calls ), 'nothing reached the shell for a refused command' );
end;

procedure TTestFileActionsCore.SwitchesAttributeOnly_ProjectSourceToo;
begin
  for var Name in [ 'App.dpr', 'Lib.DPK', 'App.dproj', 'All.groupproj' ] do
    Assert.IsTrue( SwitchesAttributeOnly( TFileActionsTarget.Make( ftkFile, 'C:\p\' + Name ) ), Name );
  Assert.IsTrue( SwitchesAttributeOnly( TFileActionsTarget.Make( ftkProject, 'C:\p\App.dproj' ) ), 'project node' );
  for var Name in [ 'Unit1.pas', 'Unit1.dfm', 'notes.txt', 'dpr' ] do
    Assert.IsFalse( SwitchesAttributeOnly( TFileActionsTarget.Make( ftkFile, 'C:\p\' + Name ) ), Name );
end;

procedure TTestFileActionsCore.ToggleReadOnly_FlipsOnlyReadOnly;
begin
  var FileName      := Touch( 'Flip.pas' );
  Winapi.Windows.SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_HIDDEN );
  try
    Assert.IsTrue( ToggleReadOnly( FileName ), 'now read-only' );
    Assert.IsTrue( FileIsReadOnly( FileName ) );
    Assert.AreNotEqual( 0, Integer( Winapi.Windows.GetFileAttributes( PChar( FileName ) ) and FILE_ATTRIBUTE_HIDDEN ),
      'hidden kept' );
    Assert.IsFalse( ToggleReadOnly( FileName ), 'now writable' );
    Assert.IsFalse( FileIsReadOnly( FileName ) );
    Assert.AreNotEqual( 0, Integer( Winapi.Windows.GetFileAttributes( PChar( FileName ) ) and FILE_ATTRIBUTE_HIDDEN ),
      'hidden still kept' );
  finally
    Winapi.Windows.SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_NORMAL );
  end;
  Assert.WillRaise(
    procedure
    begin
      ToggleReadOnly( TPath.Combine( FFolder, 'Gone.pas' ) );
    end, EOSError );
end;

procedure TTestFileActionsCore.DeleteConfirmationText_ListsEveryFile;
begin
  var One           := DeleteConfirmationText( [ 'C:\P\Unit1.pas' ], [ 'C:\P\App.dproj', 'C:\Q\Tool.dproj' ] );
  Assert.StartsWith( 'Send this file to the Recycle Bin?', One );
  Assert.Contains( One, sLineBreak + '    C:\P\Unit1.pas' + sLineBreak );
  Assert.Contains( One, 'discarding any unsaved changes to it, and taken out of App.dproj, Tool.dproj.' );
  Assert.EndsWith( 'never deleted for good: it stays where it is.', One );
  var Three         := DeleteConfirmationText( [ 'C:\P\Unit1.pas', 'C:\P\Unit1.dfm', 'C:\P\Win64\Unit1.dcu' ], [ ] );
  Assert.StartsWith( 'Send these 3 files to the Recycle Bin?', Three );
  Assert.Contains( Three, '    C:\P\Unit1.pas' + sLineBreak + '    C:\P\Unit1.dfm' + sLineBreak +
    '    C:\P\Win64\Unit1.dcu' + sLineBreak );
  Assert.Contains( Three, 'discarding any unsaved changes to it.  ' );
  Assert.DoesNotContain( Three, 'taken out of' );
  // A form file alone: its unit, open or not, stays as it is, and the form designer can write the file again
  var Form          := DeleteConfirmationText( [ 'C:\P\Unit1.dfm' ], [ ] );
  Assert.Contains( Form, '    C:\P\Unit1.dfm' + sLineBreak );
  Assert.DoesNotContain( Form, 'the file is closed' );
  Assert.Contains( Form, 'its unit stays' );
  Assert.Contains( Form, 'writes this file again' );
  Assert.EndsWith( 'never deleted for good: it stays where it is.', Form );
  Assert.WillRaise(
    procedure
    begin
      DeleteConfirmationText( [ ], [ ] );
    end, EArgumentException );
end;

procedure TTestFileActionsCore.ProjectsHolding_EveryProjectWithTheFile;
begin
  var Projects      : TArray<TProjectFiles> := [
    TProjectFiles.Make( 'C:\P\App.dproj', [ 'C:\P\App.dpr', 'C:\Shared\Unit1.pas' ] ),
    TProjectFiles.Make( 'C:\Q\Tool.dproj', [ 'C:\Q\Tool.dpr', 'c:\shared\UNIT1.pas' ] ),
    TProjectFiles.Make( 'C:\R\Other.dproj', [ 'C:\R\Other.dpr' ] ),
    TProjectFiles.Make( 'C:\P\App.dproj', [ 'C:\Shared\Unit1.pas' ] ) ];
  Assert.AreEqual( 'C:\P\App.dproj;C:\Q\Tool.dproj', string.Join( ';', ProjectsHolding( 'C:\Shared\Unit1.pas',
    Projects ) ), 'shared, each named once' );
  Assert.AreEqual( 'C:\R\Other.dproj', string.Join( ';', ProjectsHolding( 'C:\R\Other.dpr', Projects ) ) );
  Assert.AreEqual( 0, Length( ProjectsHolding( 'C:\Nowhere.pas', Projects ) ), 'in no project' );
  Assert.AreEqual( 0, Length( ProjectsHolding( 'C:\Shared\Unit1.pas', [ ] ) ), 'no projects' );
end;

procedure TTestFileActionsCore.DeleteOutcome_RecycleFirstDecisions;
begin
  var Files         : TArray<string> := [ 'C:\P\Unit1.pas', 'C:\P\Unit1.dfm', 'C:\P\Win64\Unit1.dcu' ];
  var All           := DeleteOutcome( Files, [ ] );
  Assert.AreEqual( 3, Length( All.Recycled ) );
  Assert.AreEqual( 0, Length( All.Remaining ) );
  Assert.IsTrue( All.ChosenFileGone );
  Assert.AreEqual( '', DeleteOutcomeText( All, [ Files[ 0 ] ], [ ], [ 'C:\P\App.dproj' ], [ ] ), 'nothing to report' );
  var Refused       := DeleteOutcomeText( All, [ Files[ 0 ] ], [ ], [ 'C:\P\App.dproj' ], [
    'Tool.dproj: the file is still listed', 'Other.dproj: no longer in the project group' ] );
  Assert.Contains( Refused, 'Closed in Delphi:' + sLineBreak + sLineBreak + '    C:\P\Unit1.pas' + sLineBreak );
  Assert.Contains( Refused, 'Taken out of these projects:' + sLineBreak + sLineBreak + '    C:\P\App.dproj' );
  Assert.Contains( Refused, 'Unit1.pas could not be taken out of these projects' );
  Assert.Contains( Refused, '    Tool.dproj: the file is still listed' + sLineBreak +
    '    Other.dproj: no longer in the project group', 'every refusal reported, not only the first' );
  Assert.DoesNotContain( Refused, 'Not deleted', 'every file went' );
  var ChosenKept    := DeleteOutcome( Files, [ Files[ 0 ] ] );
  Assert.IsFalse( ChosenKept.ChosenFileGone, 'the chosen file stayed: nothing is closed or removed' );
  Assert.AreEqual( 'C:\P\Unit1.dfm;C:\P\Win64\Unit1.dcu', string.Join( ';', ChosenKept.Recycled ) );
  var KeptText      := DeleteOutcomeText( ChosenKept, [ ], [ ], [ ], [ ] );
  Assert.Contains( KeptText, 'still on disk:' + sLineBreak + sLineBreak + '    C:\P\Unit1.pas' + sLineBreak );
  Assert.Contains( KeptText, 'can be restored from there:' + sLineBreak + sLineBreak + '    C:\P\Unit1.dfm' + sLineBreak
    + '    C:\P\Win64\Unit1.dcu' + sLineBreak, 'the files that did go are named' );
  Assert.Contains( KeptText, 'Unit1.pas was not closed or taken out of a project.' );
  Assert.DoesNotContain( KeptText, 'Closed in Delphi' );
  var DcuKept       := DeleteOutcome( Files, [ 'c:\p\win64\UNIT1.DCU' ] );
  Assert.IsTrue( DcuKept.ChosenFileGone, 'only an associate stayed' );
  Assert.AreEqual( 'C:\P\Win64\Unit1.dcu', string.Join( ';', DcuKept.Remaining ), 'matched without regard to case' );
  var DcuText       := DeleteOutcomeText( DcuKept, [ ], [ ], [ ], [ ] );
  Assert.Contains( DcuText, 'still on disk:' + sLineBreak + sLineBreak + '    C:\P\Win64\Unit1.dcu' + sLineBreak );
  Assert.DoesNotContain( DcuText, 'was not closed', 'the chosen file went' );
  // Every file went, but the IDE kept the editor: saving there would bring the file back, so it is said
  var OpenText      := DeleteOutcomeText( All, [ ], [ Files[ 0 ] ], [ 'C:\P\App.dproj' ], [ ] );
  Assert.Contains( OpenText, 'Still open in Delphi' );
  Assert.Contains( OpenText, 'writes the file again:' + sLineBreak + sLineBreak + '    C:\P\Unit1.pas' );
  var NoneGone      := DeleteOutcome( Files, Files );
  Assert.IsFalse( NoneGone.ChosenFileGone );
  Assert.AreEqual( 0, Length( NoneGone.Recycled ) );
  Assert.AreEqual( 3, Length( NoneGone.Remaining ) );
  Assert.WillRaise(
    procedure
    begin
      DeleteOutcome( [ ], [ ] );
    end, EArgumentException );
end;

procedure TTestFileActionsCore.ReadOnlySteps_SaveBeforeReload;

  function StepsText( const ASteps: TArray<TReadOnlyStep> ): string;
  const
    cNames          : array[ TReadOnlyStep ] of string = ( 'Save', 'Toggle', 'Refresh' );
  begin
    Result          := '';
    for var Step in ASteps do
      Result        := Result + cNames[ Step ] + ',';
  end;

begin
  Assert.AreEqual( 'Toggle,', StepsText( ReadOnlySteps( False, False, False ) ), 'closed, writable' );
  Assert.AreEqual( 'Toggle,', StepsText( ReadOnlySteps( True, False, True ) ), 'closed, read-only' );
  Assert.AreEqual( 'Toggle,Refresh,', StepsText( ReadOnlySteps( False, True, False ) ), 'open, unmodified' );
  Assert.AreEqual( 'Toggle,Refresh,', StepsText( ReadOnlySteps( True, True, False ) ), 'open read-only, unmodified' );
  Assert.AreEqual( 'Save,Toggle,Refresh,', StepsText( ReadOnlySteps( False, True, True ) ), 'modified, writable' );
  Assert.AreEqual( 'Toggle,Save,Refresh,', StepsText( ReadOnlySteps( True, True, True ) ), 'modified, read-only' );
end;

procedure TTestFileActionsCore.Settings_DefaultsRoundTripAndClamp;
begin
  var Settings      := TFileActionsSettings.Create;
  var Loaded        := TFileActionsSettings.Create;
  try
    Assert.AreEqual( '.pas;.dfm;.dcu', Settings.AssociatesText, 'default associates' );
    Assert.AreEqual( 30, Settings.MenuNameLength, 'default name length' );
    // What the stored properties write, read back into settings that start from their defaults
    Settings.AssociatesText := '.PAS;res';
    Settings.MenuNameLength := 44;
    var Stored      := Settings.AssociatesText;
    Assert.AreEqual( '.pas;.res', Stored, 'stored normalised' );
    Loaded.AssociatesText := Stored;
    Loaded.MenuNameLength := Settings.MenuNameLength;
    Assert.AreEqual( '.pas;.res', Loaded.AssociatesText );
    Assert.AreEqual( 44, Loaded.MenuNameLength );
    Loaded.AssociatesText := '';
    Assert.AreEqual( 0, Length( Loaded.Associates ), 'stored empty: none, not the default' );
    Loaded.MenuNameLength := cMinMenuNameLength - 1;
    Assert.AreEqual( cMinMenuNameLength, Loaded.MenuNameLength, 'clamped at the bottom' );
    Loaded.MenuNameLength := cMaxMenuNameLength + 1;
    Assert.AreEqual( cMaxMenuNameLength, Loaded.MenuNameLength, 'clamped at the top' );
    Loaded.MenuNameLength := cMaxMenuNameLength;
    Assert.AreEqual( cMaxMenuNameLength, Loaded.MenuNameLength, 'the top of the range kept' );
    Loaded.Assign( Settings );
    Assert.AreEqual( '.pas;.res', Loaded.AssociatesText, 'assigned' );
    Assert.AreEqual( 44, Loaded.MenuNameLength, 'assigned' );
    Loaded.SetDefaults;
    Assert.AreEqual( '.pas;.dfm;.dcu', Loaded.AssociatesText, 'defaults again' );
    Assert.AreEqual( 30, Loaded.MenuNameLength );
    Assert.WillRaise(
      procedure
      begin
        Loaded.Assign( nil );
      end, EArgumentNilException );
  finally
    Loaded.Free;
    Settings.Free;
  end;
end;

procedure TTestFileActionsCore.Target_MakeAndFolder;
begin
  var NoName        := TFileActionsTarget.Make( ftkFile, '' );
  Assert.AreEqual( Ord( ftkNone ), Ord( NoName.Kind ) );
  Assert.AreEqual( '', NoName.Folder );
  Assert.IsFalse( NoName.Exists );
  Assert.WillRaise(
    procedure
    begin
      TFileActionsTarget.Make( ftkNone, 'C:\x.pas' );
    end, EArgumentException );
  var Folder        := TFileActionsTarget.Make( ftkFolder, IncludeTrailingPathDelimiter( FFolder ) );
  Assert.AreEqual( FFolder, Folder.FileName, 'trailing delimiter dropped' );
  Assert.AreEqual( FFolder, Folder.Folder );
  Assert.IsTrue( Folder.Exists );
  Assert.IsTrue( Folder.FolderExists );
  Assert.IsFalse( Folder.IsReadOnly );
  // A folder's read-only attribute means nothing to Explorer, so it is never shown as a read-only file
  var Locked        := TPath.Combine( FFolder, 'Locked' );
  TDirectory.CreateDirectory( Locked );
  Winapi.Windows.SetFileAttributes( PChar( Locked ), FILE_ATTRIBUTE_READONLY );
  try
    Assert.IsTrue( FileIsReadOnly( Locked ), 'the folder really carries the attribute' );
    Assert.IsFalse( TFileActionsTarget.Make( ftkFolder, Locked ).IsReadOnly, 'a read-only folder' );
  finally
    Winapi.Windows.SetFileAttributes( PChar( Locked ), FILE_ATTRIBUTE_NORMAL );
  end;
  var FileTarget    := TFileActionsTarget.Make( ftkFile, Touch( 'Sub\Unit1.pas' ) );
  Assert.AreEqual( TPath.Combine( FFolder, 'Sub' ), FileTarget.Folder );
  Assert.IsTrue( FileTarget.Exists );
  var Project       := TFileActionsTarget.Make( ftkProject, 'C:\NoSuch\P.dproj' );
  Assert.AreEqual( 'C:\NoSuch', Project.Folder );
  Assert.IsFalse( Project.Exists );
  Assert.IsFalse( Project.FolderExists );
  Assert.IsTrue( IsAbsoluteFilePath( '\\server\share\Unit1.pas' ), 'UNC' );
  Assert.IsFalse( IsAbsoluteFilePath( 'C:Unit1.pas' ), 'drive-relative' );
  Assert.IsFalse( IsAbsoluteFilePath( '\Unit1.pas' ), 'rooted, no drive' );
  Assert.IsFalse( IsAbsoluteFilePath( '\\\x' ), 'three delimiters' );
  Assert.AreEqual( Ord( ftkNone ), Ord( TFileActionsTarget.Make( ftkFile, 'Unit1.pas' ).Kind ), 'relative file' );
  Assert.AreEqual( 'C:\', TFileActionsTarget.Make( ftkFolder, 'C:\' ).FileName, 'a drive root keeps its delimiter' );
  Assert.AreEqual( 'C:\', TFileActionsTarget.Make( ftkFolder, 'C:\' ).Folder );
  Assert.AreEqual( 'C:\', TFileActionsTarget.Make( ftkFile, 'C:\x.pas' ).Folder, 'a file in a drive root' );
end;

procedure TTestFileActionsCore.ProjectManagerItemName_ValidAndDistinct;
begin
  Assert.AreEqual( 'DDevExtFileActions', ProjectManagerItemName( 0 ) );
  Assert.AreEqual( 'DDevExtFileActions1', ProjectManagerItemName( 1 ) );
  var Names         := TStringList.Create;
  try
    Names.Sorted    := True;
    Names.Duplicates := TDuplicates.dupError;
    for var I := 0 to 200 do
    begin
      var Name      := ProjectManagerItemName( I );
      Assert.IsTrue( IsValidIdent( Name ), Name );
      Names.Add( Name );
    end;
    Assert.AreEqual( 201, Names.Count );
  finally
    Names.Free;
  end;
  Assert.WillRaise(
    procedure
    begin
      ProjectManagerItemName( -1 );
    end, EArgumentOutOfRangeException );
end;

procedure TTestFileActionsCore.CopyToTarget_NamesTheCopy;
begin
  Assert.AreEqual( 'D:\Out\Unit1.pas', CopyToTarget( 'C:\P\Unit1.pas', 'D:\Out' ) );
  Assert.AreEqual( 'D:\Out\Unit1.pas', CopyToTarget( 'C:\P\Unit1.pas', 'D:\Out\' ), 'trailing delimiter' );
  Assert.AreEqual( 'E:\Unit1.pas', CopyToTarget( 'C:\P\Unit1.pas', 'E:\' ), 'a drive''s root' );
  Assert.AreEqual( '\\server\share\Unit1.pas', CopyToTarget( 'C:\P\Unit1.pas', '\\server\share' ), 'a share' );
  Assert.WillRaise(
    procedure
    begin
      CopyToTarget( 'C:\P\Unit1.pas', 'Out' );
    end, EArgumentException, 'a relative folder' );
  Assert.WillRaise(
    procedure
    begin
      CopyToTarget( 'Unit1.pas', 'D:\Out' );
    end, EArgumentException, 'a relative file' );
  Assert.WillRaise(
    procedure
    begin
      CopyToTarget( 'C:\P\', 'D:\Out' );
    end, EArgumentException, 'no file name' );
end;

procedure TTestFileActionsCore.CopyToDecision_AsksBeforeReplacing;
begin
  Assert.AreEqual( Ord( ctdCopy ), Ord( CopyToDecision( 'C:\P\Unit1.pas', 'D:\Out\Unit1.pas', False ) ), 'free' );
  Assert.AreEqual( Ord( ctdAskReplace ), Ord( CopyToDecision( 'C:\P\Unit1.pas', 'D:\Out\Unit1.pas', True ) ),
    'there: asked, never overwritten silently' );
  Assert.AreEqual( Ord( ctdSameFile ), Ord( CopyToDecision( 'C:\P\Unit1.pas', 'C:\P\Unit1.pas', True ) ),
    'the file itself' );
  Assert.AreEqual( Ord( ctdSameFile ), Ord( CopyToDecision( 'C:\P\Unit1.pas', 'c:\p\UNIT1.PAS', True ) ),
    'the file itself, in another case' );
  Assert.AreEqual( Ord( ctdSameFile ), Ord( CopyToDecision( 'C:\P\Unit1.pas', 'C:\P\Sub\..\Unit1.pas', True ) ),
    'the file itself, through ..' );
end;

procedure TTestFileActionsCore.CopyToFiles_UnitTakesItsForm;
begin
  var There         : TArray<string> := [ 'C:\P\Unit1.dfm', 'D:\Out\Unit1.dfm' ];
  var Exists        : TPredicate<string> :=
    function( AFile: string ): Boolean
    begin
      Result        := False;
      for var Name in There do
        if SameFileName( Name, AFile ) then
          Result    := True;
    end;
  var Both          := CopyToFiles( 'C:\P\Unit1.pas', 'D:\Out', Exists );
  Assert.AreEqual( 2, Length( Both ) );
  Assert.AreEqual( 'C:\P\Unit1.pas', Both[ 0 ].Source );
  Assert.AreEqual( 'D:\Out\Unit1.pas', Both[ 0 ].Target );
  Assert.IsFalse( Both[ 0 ].TargetExists, 'the unit is new there' );
  Assert.AreEqual( 'C:\P\Unit1.dfm', Both[ 1 ].Source );
  Assert.AreEqual( 'D:\Out\Unit1.dfm', Both[ 1 ].Target );
  Assert.IsTrue( Both[ 1 ].TargetExists, 'an older form is there' );
  Assert.AreEqual( 1, Length( CopyToFiles( 'C:\P\Unit2.pas', 'D:\Out', Exists ) ), 'no form' );
  var Alone         := CopyToFiles( 'C:\P\Unit1.dfm', 'D:\Out', Exists );
  Assert.AreEqual( 1, Length( Alone ), 'a form chosen alone' );
  Assert.IsTrue( Alone[ 0 ].TargetExists );
end;

procedure TTestFileActionsCore.CopyToTexts_NameEveryFile;
begin
  var Files         : TArray<TCopyToFile>;
  SetLength( Files, 2 );
  Files[ 0 ].Source := 'C:\P\Unit1.pas';
  Files[ 0 ].Target := 'D:\Out\Unit1.pas';
  Files[ 1 ].Source := 'C:\P\Unit1.dfm';
  Files[ 1 ].Target := 'D:\Out\Unit1.dfm';
  Files[ 1 ].TargetExists := True;
  var Question      := CopyToReplaceText( Files );
  Assert.Contains( Question, '    D:\Out\Unit1.dfm' );
  Assert.DoesNotContain( Question, 'D:\Out\Unit1.pas', 'not there, so nothing to replace' );
  Assert.EndsWith( 'Replace with the copy of C:\P\Unit1.pas?', Question );
  var Done          := CopyToDoneText( Files );
  Assert.Contains( Done, '    D:\Out\Unit1.pas' + sLineBreak + '    D:\Out\Unit1.dfm' + sLineBreak );
  Assert.Contains( Done, 'still unit Unit1:' );
  Files             := Copy( Files, 1, 1 );
  Assert.DoesNotContain( CopyToDoneText( Files ), 'still unit', 'no unit copied' );
  Files[ 0 ].TargetExists := False;
  Assert.WillRaise(
    procedure
    begin
      CopyToReplaceText( Files );
    end, EArgumentException );
end;

procedure TTestFileActionsCore.CopyFilesToTargets_AllOrNoneNeverUnasked;
begin
  var OutFolder     := TPath.Combine( FFolder, 'Out' );
  TDirectory.CreateDirectory( OutFolder );
  var Source        := Touch( 'Unit1.pas', 'new' );
  var Form          := Touch( 'Unit1.dfm', 'new form' );
  var Exists        : TPredicate<string> :=
    function( AFile: string ): Boolean
    begin
      Result        := FileExists( AFile );
    end;
  var Files         := CopyToFiles( Source, OutFolder, Exists );
  // A read-only source: its copy is read-only, and the temporary file must still go
  ToggleReadOnly( Form );
  CopyFilesToTargets( Files );
  ToggleReadOnly( Form );
  Assert.AreEqual( 'new', TFile.ReadAllText( Files[ 0 ].Target ), 'the unit copied' );
  Assert.AreEqual( 'new form', TFile.ReadAllText( Files[ 1 ].Target ), 'the form copied' );
  Assert.AreEqual( 2, Length( TDirectory.GetFiles( OutFolder ) ), 'nothing else left' );
  ToggleReadOnly( Files[ 1 ].Target );

  // Planned as new, but there by now
  TFile.WriteAllText( Files[ 0 ].Target, 'old' );
  TFile.WriteAllText( Files[ 1 ].Target, 'old form' );
  Assert.WillRaise(
    procedure
    begin
      CopyFilesToTargets( Files );
    end, EOSError, 'not asked about: refused' );
  Assert.AreEqual( 'old', TFile.ReadAllText( Files[ 0 ].Target ), 'the unit left as it was' );
  Assert.AreEqual( 'old form', TFile.ReadAllText( Files[ 1 ].Target ), 'the form left as it was' );

  Files             := CopyToFiles( Source, OutFolder, Exists );
  CopyFilesToTargets( Files );
  Assert.AreEqual( 'new', TFile.ReadAllText( Files[ 0 ].Target ), 'replaced when agreed' );
  Assert.AreEqual( 'new form', TFile.ReadAllText( Files[ 1 ].Target ), 'the form too' );

  // The second file gone before it was copied: the first is not put in place either
  TFile.WriteAllText( Files[ 0 ].Target, 'old' );
  TFile.Delete( Form );
  Assert.WillRaise(
    procedure
    begin
      CopyFilesToTargets( Files );
    end, EOSError, 'a source that cannot be read' );
  Assert.AreEqual( 'old', TFile.ReadAllText( Files[ 0 ].Target ), 'nothing changed' );
  Assert.AreEqual( 2, Length( TDirectory.GetFiles( OutFolder ) ), 'no temporary file left' );
end;

procedure TTestFileActionsCore.CopyFilesToTargets_ReadOnlySourceReplaces;
begin
  var OutFolder     := TPath.Combine( FFolder, 'Out' );
  TDirectory.CreateDirectory( OutFolder );
  var Source        := Touch( 'Unit1.pas', 'new' );
  var Form          := Touch( 'Unit1.dfm', 'new form' );
  var Files         := CopyToFiles( Source, OutFolder,
    function( AFile: string ): Boolean
    begin
      Result        := True;
    end );
  TFile.WriteAllText( Files[ 0 ].Target, 'old' );
  TFile.WriteAllText( Files[ 1 ].Target, 'old form' );
  ToggleReadOnly( Source );
  ToggleReadOnly( Form );
  try
    CopyFilesToTargets( Files );
  finally
    ToggleReadOnly( Source );
    ToggleReadOnly( Form );
  end;
  Assert.AreEqual( 'new', TFile.ReadAllText( Files[ 0 ].Target ) );
  Assert.AreEqual( 'new form', TFile.ReadAllText( Files[ 1 ].Target ) );
  Assert.AreEqual( 2, Length( TDirectory.GetFiles( OutFolder ) ), 'no temporary file left' );
end;

procedure TTestFileActionsCore.CopyFilesToTargets_UnitRefusedPutsTheFormBack;
begin
  var OutFolder     := TPath.Combine( FFolder, 'Out' );
  TDirectory.CreateDirectory( OutFolder );
  var Source        := Touch( 'Unit1.pas', 'new' );
  var Form          := Touch( 'Unit1.dfm', 'new form' );
  var Files         := CopyToFiles( Source, OutFolder,
    function( AFile: string ): Boolean
    begin
      Result        := FileExists( AFile );
    end );
  var Refused       : TProc :=
    procedure
    begin
      CopyFilesToTargets( Files );
    end;
  // The unit appears after the question; the form was not there, and its copy is read-only
  TFile.WriteAllText( Files[ 0 ].Target, 'old' );
  ToggleReadOnly( Form );
  try
    Assert.WillRaise( TTestLocalMethod( Refused ), EOSError );
  finally
    ToggleReadOnly( Form );
  end;
  Assert.AreEqual( 'old', TFile.ReadAllText( Files[ 0 ].Target ) );
  Assert.AreEqual( 1, Length( TDirectory.GetFiles( OutFolder ) ), 'the form taken out again' );

  // Both are there, and the unit is read-only, which Windows does not replace
  TFile.WriteAllText( Files[ 1 ].Target, 'old form' );
  Assert.IsTrue( SetFileAttributes( PChar( Files[ 1 ].Target ), FILE_ATTRIBUTE_HIDDEN ) );
  Files[ 0 ].TargetExists := True;
  Files[ 1 ].TargetExists := True;
  ToggleReadOnly( Files[ 0 ].Target );
  try
    Assert.WillRaise( TTestLocalMethod( Refused ), EInOutError );
  finally
    ToggleReadOnly( Files[ 0 ].Target );
  end;
  Assert.AreEqual( 'old', TFile.ReadAllText( Files[ 0 ].Target ) );
  Assert.AreEqual( 'old form', TFile.ReadAllText( Files[ 1 ].Target ), 'the older form back' );
  Assert.IsTrue( ( GetFileAttributes( PChar( Files[ 1 ].Target ) ) and FILE_ATTRIBUTE_HIDDEN ) <> 0, 'still hidden' );
  Assert.AreEqual( 2, Length( TDirectory.GetFiles( OutFolder ) ), 'no temporary file left' );
end;

procedure TTestFileActionsCore.IsOnFixedDrive_RefusesNetworkAndRemovable;
begin
  var Asked         := '';
  var DriveOf       : TDriveTypeFunction :=
    function( const ARoot: string ): UINT
    begin
      Asked         := Asked + ARoot + ';';
      case UpCase( ARoot[ 1 ] ) of
        'C':
          Result    := DRIVE_FIXED;
        'N':
          Result    := DRIVE_REMOTE;
        'R':
          Result    := DRIVE_REMOVABLE;
        'D':
          Result    := DRIVE_CDROM;
        'M':
          Result    := DRIVE_RAMDISK;
        '\':
          // A UNC name must be refused before Windows is asked
          Result    := DRIVE_FIXED;
      else
        Result      := DRIVE_UNKNOWN;
      end;
    end;
  Assert.IsTrue( IsOnFixedDrive( 'C:\P\Unit1.pas', DriveOf ), 'fixed' );
  Assert.AreEqual( 'C:\;', Asked, 'asked about the volume root' );
  Assert.IsTrue( IsOnFixedDrive( 'c:/P/Unit1.pas', DriveOf ), 'fixed, forward delimiter' );
  Assert.IsFalse( IsOnFixedDrive( 'N:\P\Unit1.pas', DriveOf ), 'mapped network drive' );
  Assert.IsFalse( IsOnFixedDrive( 'R:\P\Unit1.pas', DriveOf ), 'removable drive' );
  Assert.IsFalse( IsOnFixedDrive( 'D:\P\Unit1.pas', DriveOf ), 'CD' );
  Assert.IsFalse( IsOnFixedDrive( 'M:\P\Unit1.pas', DriveOf ), 'RAM disk' );
  Assert.IsFalse( IsOnFixedDrive( 'X:\P\Unit1.pas', DriveOf ), 'unknown' );
  Asked             := '';
  Assert.IsFalse( IsOnFixedDrive( '\\server\share\Unit1.pas', DriveOf ), 'UNC, whatever the drive type says' );
  Assert.IsFalse( IsOnFixedDrive( 'Unit1.pas', DriveOf ), 'relative' );
  Assert.AreEqual( '', Asked, 'Windows not asked about a UNC or relative name' );
  Assert.AreEqual( 'C:\', VolumeRoot( 'C:\P\Unit1.pas' ) );
  Assert.AreEqual( '\\server\share\', VolumeRoot( '\\server\share\P\Unit1.pas' ) );
  Assert.AreEqual( '', VolumeRoot( 'Unit1.pas' ) );
  // The real drive the tests run from is fixed
  Assert.IsTrue( IsOnFixedDrive( Touch( 'Real.pas' ),
    function( const ARoot: string ): UINT
    begin
      Result        := Winapi.Windows.GetDriveType( PChar( ARoot ) );
    end ), 'the temporary folder''s drive' );
end;

procedure TTestFileActionsCore.IsSourceFile_PrimaryFilesOnly;
begin
  Assert.IsTrue( IsSourceFile( 'C:\P\Unit1.pas' ) );
  Assert.IsTrue( IsSourceFile( 'C:\P\Unit1.PAS' ) );
  Assert.IsTrue( IsSourceFile( 'C:\P\App.dpr' ) );
  Assert.IsTrue( IsSourceFile( 'C:\P\Pkg.Dpk' ) );
  Assert.IsFalse( IsSourceFile( 'C:\P\Unit1.dfm' ) );
  Assert.IsFalse( IsSourceFile( 'C:\P\Unit1.dcu' ) );
  Assert.IsFalse( IsSourceFile( 'C:\P\Defs.inc' ) );
  Assert.IsFalse( IsSourceFile( 'C:\P\pas' ) );
end;

procedure TTestFileActionsCore.NeedsSaveFirst_CommandsThatReadTheFile;
begin
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
  begin
    Assert.AreEqual( Command in [ facCopyFileTo, facOpenWith, facOpenInNotepad, facExecute, facExecuteAsAdmin ],
      NeedsSaveFirst( Command, True ), 'modified, command ' + IntToStr( Ord( Command ) ) );
    Assert.IsFalse( NeedsSaveFirst( Command, False ), 'unmodified, command ' + IntToStr( Ord( Command ) ) );
  end;
end;

procedure TTestFileActionsCore.ExecuteAsAdmin_RefusesAVariableInABatchPath;
begin
  for var sPath in [ 'C:\%TEMP%\Build.bat', 'C:\P\%a%.cmd' ] do
    Assert.WillRaise(
      procedure
      begin
        ExecuteCommand( sPath, True, '' );
      end, EFileActionsError, sPath );
  Assert.Contains( ExecuteCommand( 'C:\100% done\Build.bat', True, '' ).Parameters, '"C:\100% done\Build.bat"' );
  Assert.AreEqual( 'C:\%TEMP%\Tool.exe', ExecuteCommand( 'C:\%TEMP%\Tool.exe', True, '' ).FileName );
  Assert.AreEqual( 'C:\%TEMP%\Build.bat', ExecuteCommand( 'C:\%TEMP%\Build.bat', False, '' ).FileName );
end;

procedure TTestFileActionsCore.RecycleLeftover_NeverDeletesForGood;
begin
  var oShell        := TRecordingShell.Create;
  var iShell        : IFileActionsShell := oShell;
  var sFile         := TPath.GetTempFileName;
  try
    var sReason     : string;
    Assert.IsTrue( RecycleLeftover( iShell, sFile, sReason ), sReason );
    Assert.AreEqual( 'CanRecycle:' + sFile + '|Unattended|Recycle:' + sFile, string.Join( '|', oShell.Calls ) );
    Assert.IsTrue( FileExists( sFile ), 'only the shell may take it away' );
    oShell.Refusal  := 'no Recycle Bin';
    oShell.Calls    := nil;
    Assert.IsFalse( RecycleLeftover( iShell, sFile, sReason ) );
    Assert.AreEqual( 'no Recycle Bin', sReason );
    Assert.AreEqual( 'CanRecycle:' + sFile, string.Join( '|', oShell.Calls ), 'nothing is sent there' );
    oShell.Refusal  := '';
    oShell.Leaves   := True;
    Assert.IsFalse( RecycleLeftover( iShell, sFile, sReason ), 'the shell left it' );
    Assert.Contains( sReason, sFile );
    oShell.Calls    := nil;
    Assert.IsTrue( RecycleLeftover( iShell, sFile + '.none', sReason ) );
    Assert.AreEqual( 0, Integer( Length( oShell.Calls ) ), 'no file, nothing asked' );
  finally
    TFile.Delete( sFile );
  end;
end;

procedure TTestFileActionsCore.RemoveEmptyFolder_ReportsOnlyARefusal;
begin
  var Reason        : string;
  var Folder        := TPath.Combine( FFolder, 'Empty' );
  Assert.IsTrue( RemoveEmptyFolder( Folder, Reason ), 'not there' );
  TDirectory.CreateDirectory( Folder );
  Assert.IsTrue( RemoveEmptyFolder( Folder, Reason ), Reason );
  Assert.IsFalse( DirectoryExists( Folder ) );

  TDirectory.CreateDirectory( Folder );
  var Inside        := Touch( 'Empty\Kept.txt' );
  Assert.IsTrue( RemoveEmptyFolder( Folder, Reason ), 'not empty' );
  Assert.AreEqual( '', Reason );
  Assert.IsTrue( FileExists( Inside ) );
  TFile.Delete( Inside );

  // Held open without delete sharing, as a program working in it does
  var Hold          := CreateFile( PChar( Folder ), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0 );
  Assert.IsTrue( Hold <> INVALID_HANDLE_VALUE );
  try
    Assert.IsFalse( RemoveEmptyFolder( Folder, Reason ), 'in use' );
    Assert.Contains( Reason, Folder );
    Assert.Contains( Reason, 'Windows error 32' );
  finally
    CloseHandle( Hold );
  end;
  Assert.IsTrue( DirectoryExists( Folder ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFileActionsCore );

end.
