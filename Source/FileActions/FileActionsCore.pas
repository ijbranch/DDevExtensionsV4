{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's File Actions add-in, by Jeremy North ( JED     *}
{* Software ).  Written anew for Plus Pack ( PP.FileActions ), a later        *}
{* project, and moved here in 4.7.4; Copy File To is re-implemented from XE   *}
{* Plus Pack's idea.  No code of XE Plus Pack's is used.                      *}
{*                                                                            *}
{******************************************************************************}

unit FileActionsCore;

/// <summary>
/// File Actions' rules, free of <c>ToolsAPI</c> and tested: which commands each menu shows and when each can run, the
/// menu layout and captions, the files Delete File takes ( its associates, and each <c>.dcu</c> in the unit output
/// folder of every platform and configuration of the projects holding the file ), Copy File To's target and overwrite
/// decision, the command lines handed to the shell, the Read Only steps, and the settings.  The Windows calls sit
/// behind <see cref="IFileActionsShell"/>, so the tests pass a recorder in place of the shell.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, System.SysUtils,
  ActivateProjectCore;

const
  /// <summary>The associate extensions Delete File takes with a file unless the options say otherwise ( XE Plus
  /// Pack's, without <c>.h</c>: C++ is out of scope ).</summary>
  cDefaultAssociates = '.pas;.dfm;.dcu';
  /// <summary>How many characters of a file name a menu caption shows before the name is shortened ( XE Plus Pack's
  /// Show Letter Count ).</summary>
  cDefaultMenuNameLength = 30;
  /// <summary>The fewest characters a shortened name may be given.</summary>
  cMinMenuNameLength = 10;
  /// <summary>The most characters a shortened name may be given.</summary>
  cMaxMenuNameLength = 120;
  /// <summary>The extensions Execute and Execute as Admin run.</summary>
  cExecutableExtensions: array[ 0..3 ] of string = ( '.exe', '.bat', '.cmd', '.com' );
  /// <summary>The extensions of project and group files, which Delete File never takes: a project is removed with the
  /// IDE's own Remove Project, never deleted from under it.</summary>
  cProjectExtensions: array[ 0..3 ] of string = ( '.dpr', '.dpk', '.dproj', '.groupproj' );

type
  /// <summary>Raised for what File Actions cannot do because of the file system or the shell: a file that is gone, a
  /// drive with no Recycle Bin, a copy onto the file itself.  The feature reports it to the user; it is not a defect.
  /// </summary>
  EFileActionsError = class( Exception );

  /// <summary>Returns <c>GetDriveType</c>'s answer ( <c>DRIVE_FIXED</c>, <c>DRIVE_REMOTE</c>, ... ) for a volume root
  /// such as <c>C:\</c>.</summary>
  TDriveTypeFunction = reference to function( const ARoot: string ): UINT;

  /// <summary>The commands File Actions offers, in menu order.</summary>
  TFileActionCommand = (
    /// <summary>Copy Filename: the file's full path to the clipboard.</summary>
    facCopyFileName,
    /// <summary>Copy File Path: the file's folder, with its trailing backslash, to the clipboard.</summary>
    facCopyFilePath,
    /// <summary>Copy File To...: the file copied into a folder the user picks, then offered to open.</summary>
    facCopyFileTo,
    /// <summary>Command Line Here: a command prompt in the file's folder.</summary>
    facCommandLineHere,
    /// <summary>Open Containing Folder: Explorer with the file selected.</summary>
    facOpenContainingFolder,
    /// <summary>Open With...: the Windows chooser of a program to open the file with.</summary>
    facOpenWith,
    /// <summary>Open in Notepad.</summary>
    facOpenInNotepad,
    /// <summary>Delete File...: the file and its associates to the Recycle Bin, after a confirmation.</summary>
    facDeleteFile,
    /// <summary>Read Only: switches the file's read-only attribute.</summary>
    facReadOnly,
    /// <summary>Execute: runs an executable file.</summary>
    facExecute,
    /// <summary>Execute as Admin: runs an executable file elevated.</summary>
    facExecuteAsAdmin );

  /// <summary>A set of commands.</summary>
  TFileActionCommands = set of TFileActionCommand;

  /// <summary>Where a File Actions menu is shown.</summary>
  TFileActionsPlace = (
    /// <summary>The Project Manager's right-click menu.</summary>
    fapProjectManager,
    /// <summary>The code editor's local menu, which Delphi 13 shows on the editor tab's right-click menu, for the file
    /// the editor shows.</summary>
    fapEditorTab,
    /// <summary>The top-level File Actions menu after Component, for the file the editor shows.</summary>
    fapMainMenu,
    /// <summary>Tools > DDevExtensions > Files > File Actions, for the file the editor shows.</summary>
    fapToolsMenu );

  /// <summary>What a command acts on.</summary>
  TFileActionsTargetKind = (
    /// <summary>Nothing: no file is open, or the node is not one File Actions handles.</summary>
    ftkNone,
    /// <summary>A file.</summary>
    ftkFile,
    /// <summary>A folder ( a Project Manager folder node ).</summary>
    ftkFolder,
    /// <summary>A project file ( a Project Manager project node ).</summary>
    ftkProject );

  /// <summary>The thing a command acts on, with what the disk said of it when it was made.</summary>
  TFileActionsTarget = record
    /// <summary>What it is.</summary>
    Kind: TFileActionsTargetKind;
    /// <summary>The file's, project file's or folder's full path; empty for <c>ftkNone</c>.</summary>
    FileName: string;
    /// <summary>The file ( or, for a folder, the folder ) exists.</summary>
    Exists: Boolean;
    /// <summary>The folder the commands that work on a folder use exists.</summary>
    FolderExists: Boolean;
    /// <summary>The file exists and is read-only.</summary>
    IsReadOnly: Boolean;
    /// <summary>Nothing to act on.</summary>
    /// <returns>A target of kind <c>ftkNone</c>.</returns>
    class function None: TFileActionsTarget; static;
    /// <summary>A target, looked up on disk now.  An empty name, or one that is not a full path ( see
    /// <see cref="IsAbsoluteFilePath"/> ), gives <c>ftkNone</c>: a relative name would be resolved against the IDE's
    /// current folder.</summary>
    /// <param name="AKind">The kind: file, folder or project.</param>
    /// <param name="AFileName">The full path.</param>
    /// <returns>The target.</returns>
    /// <exception cref="System.SysUtils.EArgumentException">AKind is <c>ftkNone</c> with a name.</exception>
    class function Make( const AKind: TFileActionsTargetKind; const AFileName: string ): TFileActionsTarget; static;
    /// <summary>The folder the folder commands work in: the folder itself, else the file's folder.</summary>
    /// <returns>The folder, without a trailing delimiter; empty for <c>ftkNone</c>.</returns>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A kind with no rule here.</exception>
    function Folder: string;
  end;

  /// <summary>One line of a File Actions menu: a command or a separator.</summary>
  TFileActionMenuEntry = record
    /// <summary>The line is a separator.</summary>
    IsSeparator: Boolean;
    /// <summary>The command; for a separator, the command after it.</summary>
    Command: TFileActionCommand;
  end;

  /// <summary>A program to start through the shell: what <c>ShellExecuteEx</c> is given.</summary>
  TShellCommand = record
    /// <summary>The verb: <c>open</c>, or <c>runas</c> to run elevated.</summary>
    Verb: string;
    /// <summary>The program or file to start.</summary>
    FileName: string;
    /// <summary>The program's arguments; empty for none.</summary>
    Parameters: string;
    /// <summary>The folder it starts in ( the IDE's own current folder is never changed ).</summary>
    Directory: string;
  end;

  /// <summary>The Windows calls the commands make, behind one seam: the feature passes the real shell
  /// ( <c>FileActionsShell</c> ), the tests a recorder.</summary>
  IFileActionsShell = interface
    ['{6C0B9F53-3B0E-4F5D-9F1A-2E7C1D4A8B61}']
    /// <summary>Puts text on the clipboard.</summary>
    /// <param name="AText">The text.</param>
    procedure CopyText( const AText: string );
    /// <summary>Starts a program through the shell.</summary>
    /// <param name="ACommand">What to start.</param>
    procedure Run( const ACommand: TShellCommand );
    /// <summary>Shows Windows' Open With chooser for a file.</summary>
    /// <param name="AFileName">The file.</param>
    procedure OpenWith( const AFileName: string );
    /// <summary>Checks, before anything is changed, that files can be sent to the Recycle Bin: each exists, is a full
    /// path, its drive has a Recycle Bin, and the shell can find it.</summary>
    /// <param name="AFiles">Their full paths.</param>
    /// <param name="AReason">Why not, naming the file; empty when the result is True.</param>
    /// <returns>True when every file can go.</returns>
    function CanRecycle( const AFiles: TArray<string>; out AReason: string ): Boolean;
    /// <summary>Sends files to the Recycle Bin, never deleting one for good: a file the shell could only delete
    /// permanently ( too big for the Recycle Bin, or recycling off on its drive ) is left where it is.</summary>
    /// <param name="AFiles">Their full paths.</param>
    /// <param name="AUnattended">True when nobody asked for it now: the shell then shows no window at all.</param>
    /// <param name="AResult">What the shell's operation returned; a failure when any file was left.</param>
    /// <returns>The files still on disk afterwards; empty when every one went.</returns>
    function Recycle( const AFiles: TArray<string>; const AUnattended: Boolean; out AResult: HRESULT ): TArray<string>;
  end;

  /// <summary>A project and the files it holds, as the IDE lists them.</summary>
  TProjectFiles = record
    /// <summary>The project file's full path.</summary>
    ProjectFile: string;
    /// <summary>The full paths of the files in the project.</summary>
    Files: TArray<string>;
    /// <summary>Makes one.</summary>
    /// <param name="AProjectFile">The project file's full path.</param>
    /// <param name="AFiles">The files in it.</param>
    /// <returns>The record.</returns>
    class function Make( const AProjectFile: string; const AFiles: TArray<string> ): TProjectFiles; static;
  end;

  /// <summary>One platform and configuration of a project, with its unit output folder as the project options hold
  /// it.</summary>
  TUnitOutputSetting = record
    /// <summary>The platform, such as Win64.</summary>
    Platform: string;
    /// <summary>The configuration, such as Release.</summary>
    Config: string;
    /// <summary>The unit output folder ( <c>DCC_DcuOutput</c> ) unexpanded; empty for the project's folder.</summary>
    UnitOutputDir: string;
    /// <summary>Makes one.</summary>
    /// <param name="APlatform">The platform.</param>
    /// <param name="AConfig">The configuration.</param>
    /// <param name="AUnitOutputDir">The unit output folder, unexpanded.</param>
    /// <returns>The record.</returns>
    class function Make( const APlatform, AConfig, AUnitOutputDir: string ): TUnitOutputSetting; static;
  end;

  /// <summary>What Delete File did, worked out from what is still on disk after the recycle.</summary>
  TDeleteOutcome = record
    /// <summary>The chosen file: the first listed.</summary>
    ChosenFile: string;
    /// <summary>The listed files that went to the Recycle Bin, in the order listed.</summary>
    Recycled: TArray<string>;
    /// <summary>The listed files still on disk, in the order listed.</summary>
    Remaining: TArray<string>;
    /// <summary>The chosen file itself went, so its module is closed and it is taken out of its
    /// projects.</summary>
    ChosenFileGone: Boolean;
  end;

  /// <summary>One file Copy File To copies.</summary>
  TCopyToFile = record
    /// <summary>The file, full path.</summary>
    Source: string;
    /// <summary>The copy's full path.</summary>
    Target: string;
    /// <summary>A file was at the target when the copy was planned: it is replaced only when the user agreed.</summary>
    TargetExists: Boolean;
  end;

  /// <summary>One step of switching Read Only on a file the IDE may have open.</summary>
  TReadOnlyStep = (
    /// <summary>Save the module, so no change in the editor is lost.</summary>
    rosSave,
    /// <summary>Switch the file's read-only attribute.</summary>
    rosToggle,
    /// <summary>Reload the module from disk, so the editor shows the file's new state.</summary>
    rosRefresh );

  /// <summary>What Copy File To does once a folder is picked.</summary>
  TCopyToDecision = (
    /// <summary>Nothing is there: copy.</summary>
    ctdCopy,
    /// <summary>A file of that name is there: ask before replacing it.</summary>
    ctdAskReplace,
    /// <summary>The folder is the file's own: the copy would be the file itself, so it is refused.</summary>
    ctdSameFile );

  /// <summary>File Actions' settings, as its options page edits them and its <c>TPluginConfig</c> stores them
  /// ( <c>Associates</c> as text, <c>MenuNameLength</c> as a number ).</summary>
  TFileActionsSettings = class
  private
    /// <summary>Backing field for <see cref="Associates"/>.</summary>
    FAssociates: TArray<string>;
    /// <summary>Backing field for <see cref="MenuNameLength"/>.</summary>
    FMenuNameLength: Integer;
    /// <summary>Getter for <see cref="AssociatesText"/>.</summary>
    /// <returns>The associates joined with <c>;</c>.</returns>
    function GetAssociatesText: string;
    /// <summary>Setter for <see cref="AssociatesText"/>: reads the list as <see cref="ParseAssociates"/> does.</summary>
    /// <param name="AValue">The list.</param>
    procedure SetAssociatesText( const AValue: string );
    /// <summary>Setter for <see cref="MenuNameLength"/>: keeps it within its range.</summary>
    /// <param name="AValue">The length asked for.</param>
    procedure SetMenuNameLength( const AValue: Integer );
  public
    /// <summary>Creates the settings with their defaults.</summary>
    constructor Create;
    /// <summary>Sets every setting to its default: <see cref="cDefaultAssociates"/> and
    /// <see cref="cDefaultMenuNameLength"/>.</summary>
    procedure SetDefaults;
    /// <summary>Copies another's settings.</summary>
    /// <param name="ASource">The settings to copy.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">ASource is nil.</exception>
    procedure Assign( const ASource: TFileActionsSettings );
    /// <summary>The extensions whose files Delete File takes with a file of one of them, each lower case with its
    /// leading dot; empty for none.</summary>
    property Associates: TArray<string> read FAssociates write FAssociates;
    /// <summary>The associates as stored: extensions joined with <c>;</c>.  An empty text means none ( not the
    /// default ): a setting never stored keeps the default because it is never read.</summary>
    property AssociatesText: string read GetAssociatesText write SetAssociatesText;
    /// <summary>How many characters of a file name a menu caption shows, from <see cref="cMinMenuNameLength"/> to
    /// <see cref="cMaxMenuNameLength"/>; a value beyond either end is kept to it.</summary>
    property MenuNameLength: Integer read FMenuNameLength write SetMenuNameLength;
  end;

/// <summary>Which commands a menu shows for a kind of target.  The Project Manager and editor tab menus leave out
/// what Delphi 13 already shows there ( Copy File Path, Show in Explorer, and Read Only on the editor tab ); a project
/// node gets only what suits a project file, a folder node only Command Line Here; nothing shows for <c>ftkNone</c>
/// in the Project Manager.  The editor and main menus show their set with no file too ( disabled ).</summary>
/// <param name="APlace">The menu.</param>
/// <param name="AKind">What the menu is for.</param>
/// <returns>The commands, in menu order ( the enumeration's ).</returns>
/// <exception cref="System.SysUtils.EArgumentException">A kind the menu never shows ( a folder or project on an
/// editor menu ).</exception>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A place or kind with no rule here.</exception>
function CommandsShown( const APlace: TFileActionsPlace; const AKind: TFileActionsTargetKind ): TFileActionCommands;

/// <summary>The group a command belongs to on a menu: commands of one group stand together, between separators.
/// </summary>
/// <param name="ACommand">The command.</param>
/// <returns>0 copy, 1 locate, 2 open, 3 delete, 4 read only, 5 execute.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A command with no rule here.</exception>
function CommandGroup( const ACommand: TFileActionCommand ): Integer;

/// <summary>Lays out a menu: the commands in order, with a separator wherever the group changes, never one first or
/// last.</summary>
/// <param name="ACommands">The commands shown.</param>
/// <returns>The menu's lines.</returns>
function MenuLayout( const ACommands: TFileActionCommands ): TArray<TFileActionMenuEntry>;

/// <summary>Whether a command can run on a target now ( as the disk was when the target was made ).</summary>
/// <param name="ACommand">The command.</param>
/// <param name="ATarget">The target.</param>
/// <returns>True when it can.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A command with no rule here.</exception>
function CommandEnabled( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget ): Boolean;

/// <summary>Whether a command's menu item shows a check mark: Read Only on a read-only file.</summary>
/// <param name="ACommand">The command.</param>
/// <param name="ATarget">The target.</param>
/// <returns>True for a check mark.</returns>
function CommandChecked( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget ): Boolean;

/// <summary>A command's caption, without a file name.</summary>
/// <param name="ACommand">The command.</param>
/// <returns>Such as <c>Copy File To...</c>.</returns>
function CommandName( const ACommand: TFileActionCommand ): string;

/// <summary>A command's menu caption.  Copy File To, Open With, Open in Notepad and Delete File name the file,
/// shortened to the length given, with any <c>&amp;</c> doubled so it is not taken for an accelerator.</summary>
/// <param name="ACommand">The command.</param>
/// <param name="ATarget">The target.</param>
/// <param name="AMaxNameLength">The longest the file name may be; 5 or more.</param>
/// <returns>The caption.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AMaxNameLength is under 5 for a caption that names
/// the file.</exception>
function CommandCaption( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget;
  const AMaxNameLength: Integer ): string;

/// <summary>Shortens a file name for a menu: unchanged when it fits, else its start and end ( the extension kept )
/// either side of <c>...</c>, the length given, or one or two less where a cut would split a surrogate pair.</summary>
/// <param name="AName">The name.</param>
/// <param name="AMaxLength">The longest it may be; 5 or more.</param>
/// <returns>The name, at most AMaxLength characters.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AMaxLength is under 5.</exception>
function ShortenName( const AName: string; const AMaxLength: Integer ): string;

/// <summary>Doubles every <c>&amp;</c>, so a menu shows it rather than taking it for an accelerator.</summary>
/// <param name="AText">The text.</param>
/// <returns>The escaped text.</returns>
function EscapeAmpersands( const AText: string ): string;

/// <summary>Whether a file is one Execute runs: <c>.exe</c>, <c>.bat</c>, <c>.cmd</c> or <c>.com</c>, matched
/// without regard to case.</summary>
/// <param name="AFileName">The file name.</param>
/// <returns>True when it is.</returns>
function IsExecutableFile( const AFileName: string ): Boolean;

/// <summary>Whether a file is a project's or group's own file ( <c>.dpr</c>, <c>.dpk</c>, <c>.dproj</c>,
/// <c>.groupproj</c> ), matched without regard to case.  Delete File refuses them.</summary>
/// <param name="AFileName">The file name.</param>
/// <returns>True when it is.</returns>
function IsProjectFile( const AFileName: string ): Boolean;

/// <summary>Whether a file is a unit's source, the primary file whose associates Delete File takes:
/// <c>.pas</c>, <c>.dpr</c> or <c>.dpk</c>, matched without regard to case ( Delete File refuses the last two
/// itself ).</summary>
/// <param name="AFileName">The file name.</param>
/// <returns>True when it is.</returns>
function IsSourceFile( const AFileName: string ): Boolean;

/// <summary>The root of the volume a file is on, as <c>GetDriveType</c> takes it: <c>C:\</c>, or
/// <c>\\server\share\</c> for a UNC name.</summary>
/// <param name="AFileName">The file's full path.</param>
/// <returns>The root with its trailing delimiter; empty when the name has no drive.</returns>
function VolumeRoot( const AFileName: string ): string;

/// <summary>Whether Delete File may send a file to the Recycle Bin: only from a fixed drive.  A network drive
/// ( mapped or UNC ), a removable drive, a CD and a RAM disk are refused, because the shell deletes there for good
/// ( or asks, on a removable drive ) instead of recycling.</summary>
/// <param name="AFileName">The file's full path.</param>
/// <param name="ADriveType">Returns <c>GetDriveType</c>'s answer for a volume root; passed in so a test can stand in
/// for Windows.</param>
/// <returns>True when the file is on a fixed drive.</returns>
function IsOnFixedDrive( const AFileName: string; const ADriveType: TDriveTypeFunction ): Boolean;

/// <summary>Whether a command reads the file from disk, so an editor holding changes not saved must first be asked
/// about ( "Save it first?" ): Copy File To, Open With, Open in Notepad, Execute and Execute as Admin, on a file open
/// in the IDE with changes.</summary>
/// <param name="ACommand">The command.</param>
/// <param name="AIsModified">The IDE has the file open with changes not saved.</param>
/// <returns>True when the user is asked.</returns>
function NeedsSaveFirst( const ACommand: TFileActionCommand; const AIsModified: Boolean ): Boolean;

/// <summary>Whether a name is a full path: a drive letter, a colon and a delimiter ( <c>C:\</c> ), or a UNC name
/// ( <c>\\server\share</c> ).  A relative name, a drive-relative one ( <c>C:Unit1.pas</c> ) and a rooted one with no
/// drive ( <c>\Unit1.pas</c> ) are not.</summary>
/// <param name="AFileName">The name.</param>
/// <returns>True when it is a full path.</returns>
function IsAbsoluteFilePath( const AFileName: string ): Boolean;

/// <summary>Reads an associates list as the options page and settings hold it.  It is written as External Mod Monitor's
/// ( <see cref="ExternalModMonitorCore.ParseExtensionList"/> ); duplicates are dropped, and a project's or group's own
/// extension cannot be used.</summary>
/// <param name="AText">The list.</param>
/// <returns>The extensions, in the order given.</returns>
function ParseAssociates( const AText: string ): TArray<string>; overload;

/// <summary>Reads an associates list and tells what in it cannot be used.</summary>
/// <param name="AText">The list.</param>
/// <param name="AUnusable">The parts left out because they cannot be used: first those that are no extension, as typed, then
/// the projects' own.</param>
/// <returns>The extensions, in the order given.</returns>
function ParseAssociates( const AText: string; out AUnusable: TArray<string> ): TArray<string>; overload;

/// <summary>Writes an associates list the way the settings store it.</summary>
/// <param name="AAssociates">The extensions.</param>
/// <returns>The extensions joined with <c>;</c>.</returns>
function AssociatesText( const AAssociates: TArray<string> ): string;

/// <summary>The files Delete File takes: the file first, then, only when the file is a unit's source ( see
/// <see cref="IsSourceFile"/> ), each associate's file beside it that exists, and for <c>.dcu</c> also the one in each
/// unit output folder given ( one per platform and configuration of each project holding the file ).  Any other file
/// ( a <c>.dfm</c>, a <c>.dcu</c> ) is deleted alone.  No file is listed twice, and a project's or group's own file is
/// never added.</summary>
/// <param name="AFileName">The file chosen, full path.</param>
/// <param name="AAssociates">The associate extensions ( see <see cref="ParseAssociates"/> ).</param>
/// <param name="AUnitOutputFolders">The unit output folders, expanded ( see <see cref="UnitOutputFolders"/> ); empty
/// entries are skipped.</param>
/// <param name="AFileExists">Says whether a file exists.</param>
/// <returns>The files, the chosen one first.</returns>
function FilesToDelete( const AFileName: string; const AAssociates: TArray<string>;
  const AUnitOutputFolders: TArray<string>; const AFileExists: TPredicate<string> ): TArray<string>;

/// <summary>The projects that hold a file, each named once, in the order given.</summary>
/// <param name="AFileName">The file, full path.</param>
/// <param name="AProjects">Every project of the group with its files.</param>
/// <returns>The project files' full paths.</returns>
function ProjectsHolding( const AFileName: string; const AProjects: TArray<TProjectFiles> ): TArray<string>;

/// <summary>Works out what Delete File did from what is still on disk after the recycle.  The feature recycles first
/// and closes a module and takes a file out of its projects only once the file is gone, so a refused recycle leaves
/// the IDE as it was.</summary>
/// <param name="AFiles">The files listed for deletion, the chosen one first.</param>
/// <param name="AStillOnDisk">The files the recycle left.</param>
/// <returns>The outcome.</returns>
/// <exception cref="System.SysUtils.EArgumentException">No files.</exception>
function DeleteOutcome( const AFiles, AStillOnDisk: TArray<string> ): TDeleteOutcome;

/// <summary>What to tell the user after Delete File, saying only what happened: nothing when every file went, every
/// editor of one closed and the chosen one left every project; else every file listed, under what became of it ( still
/// on disk, or in the Recycle Bin ), which were closed, which are still open, the projects the chosen one was taken out
/// of, and each project it could not be taken out of with the reason.</summary>
/// <param name="AOutcome">The outcome.</param>
/// <param name="AClosed">The files gone whose editor was closed.</param>
/// <param name="AStillOpen">The files gone whose editor the IDE would not close, each with the error if it raised one.</param>
/// <param name="ARemovedFrom">The projects the chosen file was taken out of.</param>
/// <param name="ANotRemovedFrom">The projects it could not be taken out of, each with its reason.</param>
/// <returns>The message; empty when there is nothing to report.</returns>
function DeleteOutcomeText( const AOutcome: TDeleteOutcome; const AClosed, AStillOpen, ARemovedFrom,
  ANotRemovedFrom: TArray<string> ): string;

/// <summary>Tells whether Read Only switches the attribute and nothing else: for a project, which saving or reloading
/// touches as a whole, Project Options included.  Its source file ( <c>.dpr</c>, <c>.dpk</c> ) counts: the IDE's module for
/// it is the project.</summary>
/// <param name="ATarget">The file.</param>
/// <returns>True for a project node, a project or group file, or a project's source.</returns>
function SwitchesAttributeOnly( const ATarget: TFileActionsTarget ): Boolean;

/// <summary>The order of the steps that switch Read Only without losing a change in the editor.  A file that is not
/// open is only switched.  An open, unmodified one is switched and reloaded.  A modified one is saved while it can be
/// written ( before setting read-only, after clearing it ), then reloaded; if the save is refused, the feature stops
/// there, so nothing reloads over the editor's changes.</summary>
/// <param name="AIsReadOnly">The file is read-only now.</param>
/// <param name="AIsOpen">The IDE has the file open.</param>
/// <param name="AIsModified">The open file has changes not yet saved.</param>
/// <returns>The steps, in order.</returns>
function ReadOnlySteps( const AIsReadOnly, AIsOpen, AIsModified: Boolean ): TArray<TReadOnlyStep>;

/// <summary>Works out a project's unit output folder for one platform and configuration: the folder with its macros
/// expanded, relative to the project's folder unless absolute.</summary>
/// <param name="AProjectFile">The project file's full path.</param>
/// <param name="AUnitOutputDir">The folder as the project options hold it; empty for the project's folder.</param>
/// <param name="APlatform">The platform, such as Win64.</param>
/// <param name="AConfig">The configuration, such as Release.</param>
/// <param name="AOtherMacros">Looks up any macro other than the project's own; nil when there are none.</param>
/// <param name="AFolder">The folder, full path without a trailing delimiter; empty when the result is False.</param>
/// <returns>False when a macro has no value or the folder holds a character no path may.</returns>
function TryUnitOutputFolder( const AProjectFile, AUnitOutputDir, APlatform, AConfig: string;
  const AOtherMacros: TMacroResolver; out AFolder: string ): Boolean;

/// <summary>Every unit output folder of a project: one per platform and configuration given, expanded as
/// <see cref="TryUnitOutputFolder"/> does, each named once ( compared as file names ); one that cannot be expanded is
/// left out.</summary>
/// <param name="AProjectFile">The project file's full path.</param>
/// <param name="ASettings">The project's platforms and configurations with their unit output folders.</param>
/// <param name="AOtherMacros">Looks up any macro other than the project's own; nil when there are none.</param>
/// <returns>The folders, in the order given.</returns>
function UnitOutputFolders( const AProjectFile: string; const ASettings: TArray<TUnitOutputSetting>;
  const AOtherMacros: TMacroResolver ): TArray<string>;

/// <summary>Quotes a path for a command line.</summary>
/// <param name="APath">The path.</param>
/// <returns>The path in double quotes.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The path holds a double quote, which no Windows path may.
/// </exception>
function QuotePath( const APath: string ): string;

/// <summary>The command processor ComSpec names: the variable with blanks and quotes trimmed, or <c>cmd.exe</c> when
/// it is empty.</summary>
/// <param name="AComSpec">The <c>ComSpec</c> environment variable.</param>
/// <returns>The program.</returns>
function CommandProcessor( const AComSpec: string ): string;

/// <summary>Command Line Here: the command processor started in a folder.  It cannot be started in a network folder: it says
/// so and stays in Windows' own.  <c>pushd</c> would reach the share, but a prompt ended by force leaves its drive letter
/// mapped ( measured 2026-12-27 ), so it is not used.</summary>
/// <param name="AFolder">The folder.</param>
/// <param name="AComSpec">The <c>ComSpec</c> environment variable; empty or blank for <c>cmd.exe</c>.</param>
/// <returns>The command.</returns>
function CommandLineHereCommand( const AFolder, AComSpec: string ): TShellCommand;

/// <summary>Open Containing Folder: Explorer with the file selected, or the folder opened when the target is a folder
/// or the file is gone.</summary>
/// <param name="ATarget">The target.</param>
/// <returns>The command.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The path holds a double quote.</exception>
function OpenContainingFolderCommand( const ATarget: TFileActionsTarget ): TShellCommand;

/// <summary>Open in Notepad: Notepad with the file, started in the file's folder.</summary>
/// <param name="AFileName">The file.</param>
/// <returns>The command.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The path holds a double quote.</exception>
function NotepadCommand( const AFileName: string ): TShellCommand;

/// <summary>Execute and Execute as Admin, started in the file's folder.  Execute opens the file itself.  Execute as
/// Admin elevates through <c>runas</c>: on a program ( <c>.exe</c>, <c>.com</c> ) directly, and on a batch file
/// ( <c>.bat</c>, <c>.cmd</c> ) through the command processor ( Windows' <c>batfile</c> class may have no
/// <c>runas</c> verb ).  The batch file's command changes to its folder itself, because Windows starts an elevated
/// command processor in <c>System32</c> whatever folder it is given, where the file's relative paths would act on
/// Windows' own files.  It does so with <c>pushd</c>, which takes a network folder too ( <c>cd</c> does not ), and
/// <c>&amp;&amp;</c> runs nothing when the folder cannot be reached.  cmd strips the outer quotes of the whole and keeps
/// the inner ones.  cmd also puts a variable's value in place of <c>%NAME%</c>, inside quotes too, and nothing on a
/// command line stops it: a batch file whose path could hold one is refused, because another file would run with full
/// rights.</summary>
/// <param name="AFileName">The executable file.</param>
/// <param name="AAsAdmin">Run it elevated.</param>
/// <param name="AComSpec">The <c>ComSpec</c> environment variable, for a batch file run elevated.</param>
/// <returns>The command.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The path holds a double quote.</exception>
/// <exception cref="EFileActionsError">A batch file to run elevated has more than one percent sign in its path.</exception>
function ExecuteCommand( const AFileName: string; const AAsAdmin: Boolean; const AComSpec: string ): TShellCommand;

/// <summary>Sends a left-over file to the Recycle Bin, without a question or an error window.  A file that cannot go there is left where it
/// is, never deleted for good.</summary>
/// <param name="AShell">The shell.</param>
/// <param name="AFileName">The file, full path; one that does not exist is no error.</param>
/// <param name="AReason">Why the file was left; empty when the result is True.</param>
/// <returns>True when the file is gone, or was not there.</returns>
function RecycleLeftover( const AShell: IFileActionsShell; const AFileName: string; out AReason: string ): Boolean;

/// <summary>Removes a folder when it is an empty, real one.  A junction or symbolic link is left alone: removing one takes the
/// link away even when its target holds files.</summary>
/// <param name="AFolder">The folder; one that does not exist is no error.</param>
/// <param name="AReason">Why Windows did not remove an empty folder; empty when the result is True.</param>
/// <returns>False only when Windows refused for another reason than files in it.</returns>
function RemoveEmptyFolder( const AFolder: string; out AReason: string ): Boolean;

/// <summary>The name and verb of a Project Manager File Actions item: <c>DDevExtFileActions</c> for the submenu,
/// that and the item's number for each item in it.  The IDE makes a component of each item and names it with this,
/// so it must be a valid identifier ( a dot made the IDE retry for ever, Plus Pack 1.7.8 ).</summary>
/// <param name="AIndex">0 for the submenu, 1 and up for its items.</param>
/// <returns>The name.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AIndex is negative.</exception>
function ProjectManagerItemName( const AIndex: Integer ): string;

/// <summary>Runs a command that needs only the shell ( every one but Copy File To, Delete File and Read Only, which
/// the IDE or a dialog must take part in ).</summary>
/// <param name="ACommand">The command.</param>
/// <param name="ATarget">The target, as the disk is now.</param>
/// <param name="AShell">The shell.</param>
/// <param name="AComSpec">The <c>ComSpec</c> environment variable, for Command Line Here and a batch file run
/// elevated.</param>
/// <exception cref="EFileActionsError">The command cannot run on the target ( the file or folder is gone, or the file
/// is not executable ).</exception>
/// <exception cref="System.SysUtils.EInvalidOpException">Copy File To, Delete File or Read Only, which this routine
/// does not run.</exception>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A command with no rule here.</exception>
procedure RunShellCommand( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget;
  const AShell: IFileActionsShell; const AComSpec: string );

/// <summary>Switches a file's read-only attribute, leaving its other attributes as they are.</summary>
/// <param name="AFileName">The file.</param>
/// <returns>True when the file is read-only now.</returns>
/// <exception cref="System.SysUtils.EOSError">Windows could not read or set the attributes.</exception>
function ToggleReadOnly( const AFileName: string ): Boolean;

/// <summary>The text of Delete File's confirmation: what goes to the Recycle Bin, one file a line, and what becomes of
/// it in the IDE: the chosen file is closed, but a form file's unit is not.</summary>
/// <param name="AFiles">The files, the chosen one first.</param>
/// <param name="AProjects">The projects holding the chosen file, which it is taken out of; empty for none.</param>
/// <returns>The text.</returns>
/// <exception cref="System.SysUtils.EArgumentException">No files.</exception>
function DeleteConfirmationText( const AFiles, AProjects: TArray<string> ): string;

/// <summary>Copy File To's target: the folder picked with the file's own name.</summary>
/// <param name="AFileName">The file to copy, full path.</param>
/// <param name="AFolder">The folder picked, full path, with or without a trailing delimiter.</param>
/// <returns>The full path of the copy.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The file or the folder is not a full path, or the file has no
/// name.</exception>
function CopyToTarget( const AFileName, AFolder: string ): string;

/// <summary>What Copy File To does with a target: refuses the file itself ( the folder picked is the file's own;
/// compared as file names once expanded ), asks before replacing a file that is there, else copies.</summary>
/// <param name="ASource">The file to copy.</param>
/// <param name="ATarget">The copy's full path ( see <see cref="CopyToTarget"/> ).</param>
/// <param name="ATargetExists">A file of the copy's name is there now.</param>
/// <returns>The decision.</returns>
function CopyToDecision( const ASource, ATarget: string; const ATargetExists: Boolean ): TCopyToDecision;

/// <summary>The files Copy File To copies: the file, and, with a unit that has a form, its <c>.dfm</c>, without which
/// the copy neither compiles nor opens in the designer ( or would take up an older form already in the folder ).
/// </summary>
/// <param name="AFileName">The file to copy, full path.</param>
/// <param name="AFolder">The folder picked, full path.</param>
/// <param name="AFileExists">Says whether a file exists.</param>
/// <returns>The files with their targets, the chosen file first.</returns>
/// <exception cref="System.SysUtils.EArgumentException">As <see cref="CopyToTarget"/>.</exception>
function CopyToFiles( const AFileName, AFolder: string; const AFileExists: TPredicate<string> ): TArray<TCopyToFile>;

/// <summary>The question Copy File To asks before replacing: every file that is there, one a line.</summary>
/// <param name="AFiles">The files copied ( see <see cref="CopyToFiles"/> ), at least one with a file at its target.
/// </param>
/// <returns>The question.</returns>
/// <exception cref="System.SysUtils.EArgumentException">No file is at any target.</exception>
function CopyToReplaceText( const AFiles: TArray<TCopyToFile> ): string;

/// <summary>What Copy File To says when it is done, before offering to open the copy: every copy, one a line, and for a
/// unit, that the copy keeps its unit name, which one project cannot hold twice.</summary>
/// <param name="AFiles">The files copied.</param>
/// <returns>The text.</returns>
function CopyToDoneText( const AFiles: TArray<TCopyToFile> ): string;

/// <summary>Copies files, all or none: each is first copied beside its target under a temporary name, and only when
/// every one is there are they put in place, the chosen file last.  When one is refused, those already in place are
/// taken out again and what they replaced is put back.  A file at a target is replaced only where <c>TargetExists</c>
/// says the user was asked: one that appeared since makes the copy fail.  A replaced file keeps its own attributes; a
/// new copy has its source's.</summary>
/// <param name="AFiles">The files ( see <see cref="CopyToFiles"/> ).</param>
/// <exception cref="System.SysUtils.EOSError">Windows refused a copy ( the folder cannot be written, the disk is full, a
/// file that was not asked about is there ); nothing was changed.</exception>
/// <exception cref="System.SysUtils.EInOutError">Windows refused to replace a file; nothing was changed.</exception>
/// <exception cref="EFileActionsError">One file was put in place, the next refused, and the first could not be put
/// back; the message names both, and the file that holds what the first one replaced.</exception>
procedure CopyFilesToTargets( const AFiles: TArray<TCopyToFile> );

implementation

uses
  System.Math, System.IOUtils, System.Character, System.StrUtils,
  AtomicFileReplace, ChildProcessJob, ExternalModMonitorCore;

const
  /// <summary>Each command's caption, without a file name.</summary>
  cCaptions: array[ TFileActionCommand ] of string = ( 'Copy Filename', 'Copy File Path', 'Copy File To...',
    'Command Line Here', 'Open Containing Folder', 'Open With...', 'Open in Notepad', 'Delete File...', 'Read Only',
    'Execute', 'Execute as Admin' );
  /// <summary>Every command.</summary>
  cAllCommands      = [ Low( TFileActionCommand )..High( TFileActionCommand ) ];
  /// <summary>What Delphi 13's Project Manager file menu already has ( Copy File Path >, Show in Explorer ).</summary>
  cProjectManagerDuplicates = [ facCopyFileName, facCopyFilePath, facOpenContainingFolder ];
  /// <summary>What Delphi 13's editor tab menu already has ( Copy File Path >, Show in Explorer, Read Only ).</summary>
  cEditorTabDuplicates = [ facCopyFileName, facCopyFilePath, facOpenContainingFolder, facReadOnly ];
  /// <summary>What a project node offers: commands that suit the project file itself.</summary>
  cProjectCommands  = [ facCommandLineHere, facOpenWith, facOpenInNotepad, facReadOnly ];
  /// <summary>What a folder node offers.</summary>
  cFolderCommands   = [ facCommandLineHere ];
  /// <summary>The commands whose caption names the file.</summary>
  cNamedCommands    = [ facCopyFileTo, facOpenWith, facOpenInNotepad, facDeleteFile ];
  /// <summary>The commands the IDE or a dialog must take part in, which <see cref="RunShellCommand"/> refuses.
  /// </summary>
  cIDECommands      = [ facCopyFileTo, facDeleteFile, facReadOnly ];
  /// <summary>The commands that read the file from disk, so a modified editor is asked about first.</summary>
  cReadsFileCommands = [ facCopyFileTo, facOpenWith, facOpenInNotepad, facExecute, facExecuteAsAdmin ];

{ TFileActionsTarget }

class function TFileActionsTarget.None: TFileActionsTarget;
begin
  Result            := Default( TFileActionsTarget );
  Result.Kind       := ftkNone;
end;

class function TFileActionsTarget.Make( const AKind: TFileActionsTargetKind; const AFileName: string ):
  TFileActionsTarget;
begin
  if AFileName = '' then
    Exit( None );
  if AKind = ftkNone then
    raise EArgumentException.CreateFmt( 'A File Actions target with no kind cannot name %s', [ AFileName ] );
  if not IsAbsoluteFilePath( AFileName ) then
    Exit( None );
  Result            := Default( TFileActionsTarget );
  Result.Kind       := AKind;
  Result.FileName   := ExcludeTrailingPathDelimiter( AFileName );
  // A drive's root keeps its delimiter: C: alone is the drive's current folder, not its root
  if ( Length( Result.FileName ) = 2 ) and ( Result.FileName[ 2 ] = ':' ) then
    Result.FileName := Result.FileName + PathDelim;
  if AKind = ftkFolder then
    Result.Exists   := DirectoryExists( Result.FileName )
  else
    Result.Exists   := FileExists( Result.FileName );
  Result.FolderExists := DirectoryExists( Result.Folder );
  Result.IsReadOnly := ( AKind <> ftkFolder ) and Result.Exists and FileIsReadOnly( Result.FileName );
end;

function TFileActionsTarget.Folder: string;
begin
  case Kind of
    ftkNone:
      Result        := '';
    ftkFolder:
      Result        := FileName;
    ftkFile, ftkProject:
      Result        := ExtractFileDir( FileName );
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'File Actions target kind %d is not known', [ Ord( Kind ) ] );
  end;
end;

{ TProjectFiles }

class function TProjectFiles.Make( const AProjectFile: string; const AFiles: TArray<string> ): TProjectFiles;
begin
  Result.ProjectFile := AProjectFile;
  Result.Files      := AFiles;
end;

{ TUnitOutputSetting }

class function TUnitOutputSetting.Make( const APlatform, AConfig, AUnitOutputDir: string ): TUnitOutputSetting;
begin
  Result.Platform   := APlatform;
  Result.Config     := AConfig;
  Result.UnitOutputDir := AUnitOutputDir;
end;

{ TFileActionsSettings }

constructor TFileActionsSettings.Create;
begin
  inherited Create;
  SetDefaults;
end;

procedure TFileActionsSettings.SetDefaults;
begin
  FAssociates       := ParseAssociates( cDefaultAssociates );
  FMenuNameLength   := cDefaultMenuNameLength;
end;

procedure TFileActionsSettings.Assign( const ASource: TFileActionsSettings );
begin
  if ASource = nil then
    raise EArgumentNilException.Create( 'TFileActionsSettings.Assign: no settings to copy' );
  FAssociates       := Copy( ASource.FAssociates );
  FMenuNameLength   := ASource.FMenuNameLength;
end;

function TFileActionsSettings.GetAssociatesText: string;
begin
  Result            := FileActionsCore.AssociatesText( FAssociates );
end;

procedure TFileActionsSettings.SetAssociatesText( const AValue: string );
begin
  FAssociates       := ParseAssociates( AValue );
end;

procedure TFileActionsSettings.SetMenuNameLength( const AValue: Integer );
begin
  FMenuNameLength   := EnsureRange( AValue, cMinMenuNameLength, cMaxMenuNameLength );
end;

{ Routines }

function CommandsShown( const APlace: TFileActionsPlace; const AKind: TFileActionsTargetKind ): TFileActionCommands;
begin
  case APlace of
    fapProjectManager:
      case AKind of
        ftkNone:
          Result    := [ ];
        ftkFile:
          Result    := cAllCommands - cProjectManagerDuplicates;
        ftkFolder:
          Result    := cFolderCommands;
        ftkProject:
          Result    := cProjectCommands;
      else
        raise EArgumentOutOfRangeException.CreateFmt( 'File Actions target kind %d is not known', [ Ord( AKind ) ] );
      end;
    fapEditorTab, fapMainMenu, fapToolsMenu:
      begin
        if AKind not in [ ftkNone, ftkFile ] then
          raise EArgumentException.CreateFmt( 'The editor''s File Actions menus act on files, not kind %d',
            [ Ord( AKind ) ] );
        if APlace = fapEditorTab then
          Result    := cAllCommands - cEditorTabDuplicates
        else
          Result    := cAllCommands;
      end;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'File Actions place %d is not known', [ Ord( APlace ) ] );
  end;
end;

function CommandGroup( const ACommand: TFileActionCommand ): Integer;
begin
  case ACommand of
    facCopyFileName, facCopyFilePath, facCopyFileTo:
      Result        := 0;
    facCommandLineHere, facOpenContainingFolder:
      Result        := 1;
    facOpenWith, facOpenInNotepad:
      Result        := 2;
    facDeleteFile:
      Result        := 3;
    facReadOnly:
      Result        := 4;
    facExecute, facExecuteAsAdmin:
      Result        := 5;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'File Actions command %d is not known', [ Ord( ACommand ) ] );
  end;
end;

function MenuLayout( const ACommands: TFileActionCommands ): TArray<TFileActionMenuEntry>;
begin
  Result            := nil;
  var Group         := -1;
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
  begin
    if Command not in ACommands then
      Continue;
    var Entry       : TFileActionMenuEntry;
    Entry.Command   := Command;
    if ( Group >= 0 ) and ( CommandGroup( Command ) <> Group ) then
    begin
      Entry.IsSeparator := True;
      Result        := Result + [ Entry ];
    end;
    Group           := CommandGroup( Command );
    Entry.IsSeparator := False;
    Result          := Result + [ Entry ];
  end;
end;

function CommandEnabled( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget ): Boolean;
begin
  if ATarget.Kind = ftkNone then
    Exit( False );
  var IsFile        := ATarget.Kind in [ ftkFile, ftkProject ];
  case ACommand of
    facCopyFileName, facCopyFileTo, facOpenWith, facOpenInNotepad, facReadOnly:
      Result        := IsFile and ATarget.Exists;
    facDeleteFile:
      Result        := ( ATarget.Kind = ftkFile ) and ATarget.Exists and not IsProjectFile( ATarget.FileName );
    facCopyFilePath, facCommandLineHere, facOpenContainingFolder:
      Result        := ATarget.FolderExists;
    facExecute, facExecuteAsAdmin:
      Result        := IsFile and ATarget.Exists and IsExecutableFile( ATarget.FileName );
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'File Actions command %d is not known', [ Ord( ACommand ) ] );
  end;
end;

function CommandChecked( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget ): Boolean;
begin
  Result            := ( ACommand = facReadOnly ) and ATarget.IsReadOnly;
end;

function CommandName( const ACommand: TFileActionCommand ): string;
begin
  Result            := cCaptions[ ACommand ];
end;

function CommandCaption( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget;
  const AMaxNameLength: Integer ): string;
begin
  Result            := cCaptions[ ACommand ];
  if ( ACommand in cNamedCommands ) and ( ATarget.Kind in [ ftkFile, ftkProject ] ) then
    Result          := Format( '%s (%s)', [ Result, EscapeAmpersands( ShortenName( ExtractFileName( ATarget.FileName ),
      AMaxNameLength ) ) ] );
end;

function ShortenName( const AName: string; const AMaxLength: Integer ): string;
const
  cEllipsis         = '...';
begin
  if AMaxLength < 5 then
    raise EArgumentOutOfRangeException.CreateFmt( 'A shortened name needs at least 5 characters, not %d',
      [ AMaxLength ] );
  if Length( AName ) <= AMaxLength then
    Exit( AName );
  var Tail          := ( AMaxLength - Length( cEllipsis ) ) div 2;
  var Head          := AMaxLength - Length( cEllipsis ) - Tail;
  // Neither cut may halve a surrogate pair: the head drops a lone high half, the tail a lone low half
  if AName[ Head ].IsHighSurrogate then
    Dec( Head );
  var TailStart     := Length( AName ) - Tail + 1;
  if AName[ TailStart ].IsLowSurrogate then
    Inc( TailStart );
  Result            := Copy( AName, 1, Head ) + cEllipsis + Copy( AName, TailStart, MaxInt );
end;

function EscapeAmpersands( const AText: string ): string;
begin
  Result            := StringReplace( AText, '&', '&&', [ rfReplaceAll ] );
end;

function IsExecutableFile( const AFileName: string ): Boolean;
begin
  var Extension     := ExtractFileExt( AFileName );
  for var Executable in cExecutableExtensions do
    if SameText( Extension, Executable ) then
      Exit( True );
  Result            := False;
end;

function IsProjectFile( const AFileName: string ): Boolean;
begin
  var Extension     := ExtractFileExt( AFileName );
  for var Project in cProjectExtensions do
    if SameText( Extension, Project ) then
      Exit( True );
  Result            := False;
end;

function IsAbsoluteFilePath( const AFileName: string ): Boolean;
begin
  if ( Length( AFileName ) >= 3 ) and CharInSet( AFileName[ 1 ], [ 'A'..'Z', 'a'..'z' ] ) and ( AFileName[ 2 ] = ':' )
    and CharInSet( AFileName[ 3 ], [ '\', '/' ] ) then
    Exit( True );
  // \\server\share: a name after the two delimiters
  Result            := ( Length( AFileName ) >= 3 ) and AFileName.StartsWith( '\\' ) and ( AFileName[ 3 ] <> '\' );
end;

function ParseAssociates( const AText: string ): TArray<string>;
begin
  var Unusable      : TArray<string>;
  Result            := ParseAssociates( AText, Unusable );
end;

function ParseAssociates( const AText: string; out AUnusable: TArray<string> ): TArray<string>;
begin
  Result            := nil;
  for var Extension in ParseExtensionList( AText, AUnusable ) do
  begin
    // Delete File never takes a project's or group's own file with a unit
    if IsProjectFile( Extension ) then
    begin
      AUnusable     := AUnusable + [ Extension ];
      Continue;
    end;
    var Duplicate   := False;
    for var Kept in Result do
      if Kept = Extension then
        Duplicate   := True;
    if not Duplicate then
      Result        := Result + [ Extension ];
  end;
end;

function AssociatesText( const AAssociates: TArray<string> ): string;
begin
  Result            := string.Join( ';', AAssociates );
end;

function FilesToDelete( const AFileName: string; const AAssociates: TArray<string>;
  const AUnitOutputFolders: TArray<string>; const AFileExists: TPredicate<string> ): TArray<string>;
var
  Files             : TArray<string>;

  /// <summary>Adds a candidate that exists, is no project file and is not listed yet.</summary>
  /// <param name="ACandidate">The file.</param>
  procedure AddIfFound( const ACandidate: string );
  begin
    if IsProjectFile( ACandidate ) then
      Exit;
    for var Kept in Files do
      if SameFileName( Kept, ACandidate ) then
        Exit;
    if AFileExists( ACandidate ) then
      Files         := Files + [ ACandidate ];
  end;

begin
  Files             := [ AFileName ];
  // Only a unit's source takes its associates: a .dfm or .dcu chosen alone is deleted alone
  if IsSourceFile( AFileName ) then
    for var Extension in AAssociates do
    begin
      AddIfFound( ChangeFileExt( AFileName, Extension ) );
      if SameText( Extension, '.dcu' ) then
        for var Folder in AUnitOutputFolders do
          if Folder <> '' then
            AddIfFound( IncludeTrailingPathDelimiter( Folder ) + ChangeFileExt( ExtractFileName( AFileName ),
              Extension ) );
    end;
  Result            := Files;
end;

function IsSourceFile( const AFileName: string ): Boolean;
begin
  var Extension     := ExtractFileExt( AFileName );
  Result            := SameText( Extension, '.pas' ) or SameText( Extension, '.dpr' ) or SameText( Extension, '.dpk' );
end;

function VolumeRoot( const AFileName: string ): string;
begin
  var Drive         := ExtractFileDrive( AFileName );
  if Drive = '' then
    Exit( '' );
  Result            := IncludeTrailingPathDelimiter( Drive );
end;

function IsOnFixedDrive( const AFileName: string; const ADriveType: TDriveTypeFunction ): Boolean;
begin
  if not IsAbsoluteFilePath( AFileName ) then
    Exit( False );
  // A UNC name is a network share whatever GetDriveType says of it
  if AFileName.StartsWith( '\\' ) then
    Exit( False );
  Result            := ADriveType( VolumeRoot( AFileName ) ) = DRIVE_FIXED;
end;

function NeedsSaveFirst( const ACommand: TFileActionCommand; const AIsModified: Boolean ): Boolean;
begin
  Result            := AIsModified and ( ACommand in cReadsFileCommands );
end;

function ProjectsHolding( const AFileName: string; const AProjects: TArray<TProjectFiles> ): TArray<string>;
begin
  Result            := nil;
  for var Project in AProjects do
  begin
    var Holds       := False;
    for var FileName in Project.Files do
      if SameFileName( FileName, AFileName ) then
        Holds       := True;
    var Named       := False;
    for var Kept in Result do
      if SameFileName( Kept, Project.ProjectFile ) then
        Named       := True;
    if Holds and not Named then
      Result        := Result + [ Project.ProjectFile ];
  end;
end;

function DeleteOutcome( const AFiles, AStillOnDisk: TArray<string> ): TDeleteOutcome;
begin
  if Length( AFiles ) = 0 then
    raise EArgumentException.Create( 'Delete File has no files to report on' );
  Result            := Default( TDeleteOutcome );
  Result.ChosenFile := AFiles[ 0 ];
  for var FileName in AFiles do
  begin
    var Left        := False;
    for var Still in AStillOnDisk do
      if SameFileName( Still, FileName ) then
        Left        := True;
    if Left then
      Result.Remaining := Result.Remaining + [ FileName ]
    else
      Result.Recycled := Result.Recycled + [ FileName ];
  end;
  Result.ChosenFileGone := ( Length( Result.Recycled ) > 0 ) and SameFileName( Result.Recycled[ 0 ], AFiles[ 0 ] );
end;

/// <summary>The projects' file names without their folders, joined with commas.</summary>
/// <param name="AProjects">The project files.</param>
/// <returns>Such as <c>App.dproj, Tool.dproj</c>.</returns>
function ProjectNames( const AProjects: TArray<string> ): string;
begin
  var Names         : TArray<string> := nil;
  for var Project in AProjects do
    Names           := Names + [ ExtractFileName( Project ) ];
  Result            := string.Join( ', ', Names );
end;

function DeleteOutcomeText( const AOutcome: TDeleteOutcome; const AClosed, AStillOpen, ARemovedFrom,
  ANotRemovedFrom: TArray<string> ): string;
var
  Builder           : TStringBuilder;

  /// <summary>Adds a heading and the lines under it, with a blank line after; nothing for no lines.</summary>
  /// <param name="AHeading">The heading.</param>
  /// <param name="ALines">The lines.</param>
  procedure AddList( const AHeading: string; const ALines: TArray<string> );
  begin
    if Length( ALines ) = 0 then
      Exit;
    Builder.Append( AHeading ).AppendLine.AppendLine;
    for var Line in ALines do
      Builder.Append( '    ' ).Append( Line ).AppendLine;
    Builder.AppendLine;
  end;

begin
  if ( Length( AOutcome.Remaining ) = 0 ) and ( Length( AStillOpen ) = 0 ) and ( Length( ANotRemovedFrom ) = 0 ) then
    Exit( '' );
  Builder           := TStringBuilder.Create;
  try
    AddList( 'Not deleted: these files did not go to the Recycle Bin ( recycling off on their drive, or open in ' +
      'another program ), so they are still on disk:', AOutcome.Remaining );
    AddList( 'Deleted: these files went to the Recycle Bin, and can be restored from there:', AOutcome.Recycled );
    AddList( 'Closed in Delphi:', AClosed );
    AddList( 'Still open in Delphi, which did not close them.  Saving one there writes the file again:', AStillOpen );
    AddList( 'Taken out of these projects:', ARemovedFrom );
    AddList( ExtractFileName( AOutcome.ChosenFile ) + ' could not be taken out of these projects: remove it yourself.',
      ANotRemovedFrom );
    if not AOutcome.ChosenFileGone then
      Builder.Append( ExtractFileName( AOutcome.ChosenFile ) ).Append( ' was not closed or taken out of a project.' )
        .AppendLine;
    if Length( AOutcome.Remaining ) > 0 then
      Builder.Append( 'Delete the files left yourself if you mean them to be gone for good.' );
    Result          := Builder.ToString.TrimRight;
  finally
    Builder.Free;
  end;
end;

function SwitchesAttributeOnly( const ATarget: TFileActionsTarget ): Boolean;
begin
  Result            := ( ATarget.Kind = ftkProject ) or
    MatchText( ExtractFileExt( ATarget.FileName ), [ '.dproj', '.groupproj', '.dpr', '.dpk' ] );
end;

function ReadOnlySteps( const AIsReadOnly, AIsOpen, AIsModified: Boolean ): TArray<TReadOnlyStep>;
begin
  if not AIsOpen then
    Result          := [ rosToggle ]
  else if not AIsModified then
    Result          := [ rosToggle, rosRefresh ]
  else if AIsReadOnly then
    // The editor's changes can only be saved once the file is writable again
    Result          := [ rosToggle, rosSave, rosRefresh ]
  else
    // Saved while the file can still be written
    Result          := [ rosSave, rosToggle, rosRefresh ];
end;

function TryUnitOutputFolder( const AProjectFile, AUnitOutputDir, APlatform, AConfig: string;
  const AOtherMacros: TMacroResolver; out AFolder: string ): Boolean;
begin
  AFolder           := '';
  var Folder        : string;
  if not TryExpandProjectMacros( AUnitOutputDir.Trim, APlatform, AConfig, AProjectFile, AOtherMacros, Folder ) then
    Exit( False );
  // A macro or environment value may hold characters no path can ( TPath's routines would raise on them )
  if not TPath.HasValidPathChars( Folder, False ) then
    Exit( False );
  var ProjectFolder := TPath.GetDirectoryName( AProjectFile );
  if Folder = '' then
    Folder          := ProjectFolder
  else if TPath.IsRelativePath( Folder ) then
    Folder          := TPath.Combine( ProjectFolder, Folder );
  AFolder           := ExcludeTrailingPathDelimiter( ExpandFileName( Folder ) );
  Result            := True;
end;

function UnitOutputFolders( const AProjectFile: string; const ASettings: TArray<TUnitOutputSetting>;
  const AOtherMacros: TMacroResolver ): TArray<string>;
begin
  Result            := nil;
  for var Setting in ASettings do
  begin
    var Folder      : string;
    if not TryUnitOutputFolder( AProjectFile, Setting.UnitOutputDir, Setting.Platform, Setting.Config, AOtherMacros,
      Folder ) then
      Continue;
    var Named       := False;
    for var Kept in Result do
      if SameFileName( Kept, Folder ) then
        Named       := True;
    if not Named then
      Result        := Result + [ Folder ];
  end;
end;

function QuotePath( const APath: string ): string;
begin
  if APath.Contains( '"' ) then
    raise EArgumentException.CreateFmt( 'A path cannot hold a double quote: %s', [ APath ] );
  Result            := '"' + APath + '"';
end;

function CommandProcessor( const AComSpec: string ): string;
begin
  Result            := AComSpec.Trim.Trim( [ '"' ] );
  if Result = '' then
    Result          := 'cmd.exe';
end;

function CommandLineHereCommand( const AFolder, AComSpec: string ): TShellCommand;
begin
  Result            := Default( TShellCommand );
  Result.Verb       := 'open';
  Result.FileName   := CommandProcessor( AComSpec );
  Result.Directory  := AFolder;
end;

function OpenContainingFolderCommand( const ATarget: TFileActionsTarget ): TShellCommand;
begin
  Result            := Default( TShellCommand );
  Result.Verb       := 'open';
  Result.FileName   := 'explorer.exe';
  if ( ATarget.Kind in [ ftkFile, ftkProject ] ) and ATarget.Exists then
    Result.Parameters := '/select,' + QuotePath( ATarget.FileName )
  else
    Result.Parameters := QuotePath( ATarget.Folder );
  Result.Directory  := ATarget.Folder;
end;

function NotepadCommand( const AFileName: string ): TShellCommand;
begin
  Result            := Default( TShellCommand );
  Result.Verb       := 'open';
  Result.FileName   := 'notepad.exe';
  Result.Parameters := QuotePath( AFileName );
  Result.Directory  := ExtractFileDir( AFileName );
end;

function ExecuteCommand( const AFileName: string; const AAsAdmin: Boolean; const AComSpec: string ): TShellCommand;
begin
  Result            := Default( TShellCommand );
  Result.Directory  := ExtractFileDir( AFileName );
  if not AAsAdmin then
  begin
    Result.Verb     := 'open';
    Result.FileName := AFileName;
    Exit;
  end;
  Result.Verb       := 'runas';
  var Extension     := ExtractFileExt( AFileName );
  if SameText( Extension, '.bat' ) or SameText( Extension, '.cmd' ) then
  begin
    if CmdCouldExpand( AFileName ) then
      raise EFileActionsError.CreateFmt( 'Execute as Admin cannot run %s: Windows'' command processor would read the text '
        + 'between the percent signs as a variable, and could run another file.  Rename the folder or the file.',
        [ AFileName ] );
    Result.FileName := CommandProcessor( AComSpec );
    Result.Parameters := Format( '/c "pushd %s && %s & popd"', [ QuotePath( Result.Directory ), QuotePath(
      AFileName ) ] );
  end
  else
    Result.FileName := AFileName;
end;

function RecycleLeftover( const AShell: IFileActionsShell; const AFileName: string; out AReason: string ): Boolean;
begin
  AReason           := '';
  if not FileExists( AFileName ) then
    Exit( True );
  if not AShell.CanRecycle( [ AFileName ], AReason ) then
    Exit( False );
  var ShellResult   : HRESULT;
  Result            := ( AShell.Recycle( [ AFileName ], True, ShellResult ) = nil );
  if not Result then
    AReason         := Format( '%s did not go to the Recycle Bin ( HRESULT $%.8x ).', [ AFileName, Cardinal( ShellResult ) ] );
end;

function RemoveEmptyFolder( const AFolder: string; out AReason: string ): Boolean;
begin
  AReason           := '';
  Result            := True;
  var Attributes    := Winapi.Windows.GetFileAttributes( PChar( AFolder ) );
  if ( Attributes = INVALID_FILE_ATTRIBUTES ) or ( Attributes and FILE_ATTRIBUTE_DIRECTORY = 0 ) or
    ( Attributes and FILE_ATTRIBUTE_REPARSE_POINT <> 0 ) then
    Exit;
  if Winapi.Windows.RemoveDirectory( PChar( AFolder ) ) then
    Exit;
  var Error         := Winapi.Windows.GetLastError;
  // In use as files, or taken away by another program meanwhile
  if ( Error = ERROR_DIR_NOT_EMPTY ) or ( Error = ERROR_FILE_NOT_FOUND ) or ( Error = ERROR_PATH_NOT_FOUND ) then
    Exit;
  Result            := False;
  AReason           := Format( 'the folder %s could not be removed: %s ( Windows error %d )', [ AFolder,
    SysErrorMessage( Error ), Error ] );
end;

function ProjectManagerItemName( const AIndex: Integer ): string;
begin
  if AIndex < 0 then
    raise EArgumentOutOfRangeException.CreateFmt( 'A File Actions item has no number %d', [ AIndex ] );
  Result            := 'DDevExtFileActions';
  if AIndex > 0 then
    Result          := Result + IntToStr( AIndex );
end;

procedure RunShellCommand( const ACommand: TFileActionCommand; const ATarget: TFileActionsTarget;
  const AShell: IFileActionsShell; const AComSpec: string );
begin
  if ACommand in cIDECommands then
    raise EInvalidOpException.CreateFmt( '%s needs the IDE and is not a shell command', [ cCaptions[ ACommand ] ] );
  if not CommandEnabled( ACommand, ATarget ) then
  begin
    if ATarget.Kind = ftkNone then
      raise EFileActionsError.CreateFmt( '%s: there is no file to act on.', [ cCaptions[ ACommand ] ] );
    raise EFileActionsError.CreateFmt( '%s cannot act on %s: it is not there, or not a file it works on.',
      [ cCaptions[ ACommand ], ATarget.FileName ] );
  end;
  case ACommand of
    facCopyFileName:
      AShell.CopyText( ATarget.FileName );
    facCopyFilePath:
      // XE Plus Pack's meaning: the folder with its trailing delimiter ( ExtractFilePath )
      AShell.CopyText( IncludeTrailingPathDelimiter( ATarget.Folder ) );
    facCommandLineHere:
      AShell.Run( CommandLineHereCommand( ATarget.Folder, AComSpec ) );
    facOpenContainingFolder:
      AShell.Run( OpenContainingFolderCommand( ATarget ) );
    facOpenWith:
      AShell.OpenWith( ATarget.FileName );
    facOpenInNotepad:
      AShell.Run( NotepadCommand( ATarget.FileName ) );
    facExecute:
      AShell.Run( ExecuteCommand( ATarget.FileName, False, AComSpec ) );
    facExecuteAsAdmin:
      AShell.Run( ExecuteCommand( ATarget.FileName, True, AComSpec ) );
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'File Actions command %d is not known', [ Ord( ACommand ) ] );
  end;
end;

function ToggleReadOnly( const AFileName: string ): Boolean;
begin
  var Attributes    := Winapi.Windows.GetFileAttributes( PChar( AFileName ) );
  if Attributes = INVALID_FILE_ATTRIBUTES then
    RaiseLastOSError;
  Attributes        := Attributes xor FILE_ATTRIBUTE_READONLY;
  if not Winapi.Windows.SetFileAttributes( PChar( AFileName ), Attributes ) then
    RaiseLastOSError;
  Result            := ( Attributes and FILE_ATTRIBUTE_READONLY ) <> 0;
end;

function DeleteConfirmationText( const AFiles, AProjects: TArray<string> ): string;
begin
  if Length( AFiles ) = 0 then
    raise EArgumentException.Create( 'Delete File has no files to confirm' );
  var Builder       := TStringBuilder.Create;
  try
    if Length( AFiles ) = 1 then
      Builder.Append( 'Send this file to the Recycle Bin?' )
    else
      Builder.AppendFormat( 'Send these %d files to the Recycle Bin?', [ Length( AFiles ) ] );
    Builder.AppendLine.AppendLine;
    for var FileName in AFiles do
      Builder.Append( '    ' ).Append( FileName ).AppendLine;
    Builder.AppendLine;
    // A form file belongs to its unit's module, which Delete File leaves open while the unit's own file is there
    if SameText( ExtractFileExt( AFiles[ 0 ] ), '.dfm' ) then
      Builder.Append( 'Only the form file goes: its unit stays, open if it is open now, and saving the form there ' +
        'writes this file again' )
    else
      Builder.Append( 'Once it is in the Recycle Bin the file is closed, discarding any unsaved changes to it' );
    if Length( AProjects ) > 0 then
      Builder.Append( ', and taken out of ' ).Append( ProjectNames( AProjects ) );
    Builder.Append( '.  A file that cannot go to the Recycle Bin is never deleted for good: it stays where it is.' );
    Result          := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function CopyToTarget( const AFileName, AFolder: string ): string;
begin
  if not IsAbsoluteFilePath( AFileName ) or ( ExtractFileName( AFileName ) = '' ) then
    raise EArgumentException.CreateFmt( 'Copy File To needs a file''s full path, not "%s"', [ AFileName ] );
  if not IsAbsoluteFilePath( AFolder ) then
    raise EArgumentException.CreateFmt( 'Copy File To needs a folder''s full path, not "%s"', [ AFolder ] );
  Result            := IncludeTrailingPathDelimiter( AFolder ) + ExtractFileName( AFileName );
end;

function CopyToDecision( const ASource, ATarget: string; const ATargetExists: Boolean ): TCopyToDecision;
begin
  if SameFileName( ExpandFileName( ASource ), ExpandFileName( ATarget ) ) then
    Result          := ctdSameFile
  else if ATargetExists then
    Result          := ctdAskReplace
  else
    Result          := ctdCopy;
end;

function CopyToFiles( const AFileName, AFolder: string; const AFileExists: TPredicate<string> ): TArray<TCopyToFile>;
begin
  var Sources       : TArray<string> := [ AFileName ];
  if SameText( ExtractFileExt( AFileName ), '.pas' ) and AFileExists( ChangeFileExt( AFileName, '.dfm' ) ) then
    Sources         := Sources + [ ChangeFileExt( AFileName, '.dfm' ) ];
  SetLength( Result, Length( Sources ) );
  for var I := 0 to High( Sources ) do
  begin
    Result[ I ].Source := Sources[ I ];
    Result[ I ].Target := CopyToTarget( Sources[ I ], AFolder );
    Result[ I ].TargetExists := AFileExists( Result[ I ].Target );
  end;
end;

function CopyToReplaceText( const AFiles: TArray<TCopyToFile> ): string;
begin
  var There         : TArray<string> := nil;
  for var Item in AFiles do
    if Item.TargetExists then
      There         := There + [ '    ' + Item.Target ];
  if Length( There ) = 0 then
    raise EArgumentException.Create( 'Copy File To has nothing to replace' );
  Result            := 'Already there:' + sLineBreak + sLineBreak + string.Join( sLineBreak, There ) + sLineBreak +
    sLineBreak + 'Replace with the copy of ' + AFiles[ 0 ].Source + '?';
end;

function CopyToDoneText( const AFiles: TArray<TCopyToFile> ): string;
begin
  Result            := 'Copied to:' + sLineBreak + sLineBreak;
  for var Item in AFiles do
    Result          := Result + '    ' + Item.Target + sLineBreak;
  if SameText( ExtractFileExt( AFiles[ 0 ].Source ), '.pas' ) then
    Result          := Result + sLineBreak + 'The copy is still unit ' + ChangeFileExt( ExtractFileName(
      AFiles[ 0 ].Source ), '' ) + ': to use it in the same project as the original, open it and save it under another ' +
      'name first.' + sLineBreak;
end;

procedure CopyFilesToTargets( const AFiles: TArray<TCopyToFile> );
var
  Temps, Olds       : TArray<string>;

  /// <summary>Copies a file to a new one.</summary>
  /// <param name="ASource">The file.</param>
  /// <param name="ACopy">The copy, which must not exist.</param>
  procedure CopyNew( const ASource, ACopy: string );
  begin
    if not Winapi.Windows.CopyFile( PChar( ASource ), PChar( ACopy ), True ) then
      RaiseLastOSError;
  end;

  /// <summary>Deletes a file this copy made; a read-only file's copy is read-only, which Windows will not delete.
  /// </summary>
  /// <param name="AFileName">The file.</param>
  /// <returns>True when it is gone.</returns>
  function DeleteOwn( const AFileName: string ): Boolean;
  begin
    Winapi.Windows.SetFileAttributes( PChar( AFileName ), FILE_ATTRIBUTE_NORMAL );
    Result          := Winapi.Windows.DeleteFile( PChar( AFileName ) );
  end;

  /// <summary>Puts one copy in place.</summary>
  /// <param name="AIndex">The file's index.</param>
  procedure PutInPlace( const AIndex: Integer );
  begin
    if AFiles[ AIndex ].TargetExists then
      ReplaceFileAtomically( Temps[ AIndex ], AFiles[ AIndex ].Target )
    // Without replacing: a file that appeared since the question is never overwritten silently
    else if not MoveFileEx( PChar( Temps[ AIndex ] ), PChar( AFiles[ AIndex ].Target ), MOVEFILE_WRITE_THROUGH ) then
      RaiseLastOSError;
  end;

  /// <summary>Puts the folder back as it was after a file was refused: those put in place before it, which are the ones
  /// after it in the list.</summary>
  /// <param name="ARefused">The refused file's index.</param>
  /// <param name="AWhy">Why it was refused.</param>
  /// <exception cref="EFileActionsError">One could not be put back.</exception>
  procedure PutBack( const ARefused: Integer; const AWhy: string );

    /// <summary>Reports a file that could not be put back, keeping the copy of what it held.</summary>
    /// <param name="AIndex">The file's index.</param>
    /// <param name="AReason">Why it could not be put back.</param>
    /// <exception cref="EFileActionsError">Always.</exception>
    procedure NotPutBack( const AIndex: Integer; const AReason: string );
    begin
      var Kept      := Olds[ AIndex ];
      // Not cleaned up: it holds what was there
      Olds[ AIndex ] := '';
      raise EFileActionsError.CreateFmt( '%s was replaced, but %s was not: %s.  The first could not be put back ' +
        '( %s ).  What it held is in %s.', [ AFiles[ AIndex ].Target, AFiles[ ARefused ].Target, AWhy, AReason, Kept ] );
    end;

  begin
    for var I := ARefused + 1 to High( AFiles ) do
    begin
      if not AFiles[ I ].TargetExists then
      begin
        if not DeleteOwn( AFiles[ I ].Target ) then
          raise EFileActionsError.CreateFmt( '%s was copied, but %s was not: %s.  The first could not be taken out ' +
            'again: delete it yourself.', [ AFiles[ I ].Target, AFiles[ ARefused ].Target, AWhy ] );
        Continue;
      end;
      try
        // Through a second copy: a failed replacement deletes the file it was given, and this is the only one left
        var Again   := TempFileNameFor( AFiles[ I ].Target );
        CopyNew( Olds[ I ], Again );
        ReplaceFileAtomically( Again, AFiles[ I ].Target );
      except
        // What the disk can refuse: the copy ( EOSError ) and the replacement ( EInOutError )
        on E: EOSError do NotPutBack( I, E.Message );
        on E: EInOutError do NotPutBack( I, E.Message );
      else
        begin
          // A fault of ours goes on as it is, but the copy of what was there is still the only one: keep it
          Olds[ I ] := '';
          raise;
        end;
      end;
    end;
  end;

begin
  Temps             := nil;
  Olds              := nil;
  try
    for var Item in AFiles do
    begin
      Temps         := Temps + [ TempFileNameFor( Item.Target ) ];
      CopyNew( Item.Source, Temps[ High( Temps ) ] );
    end;
    // What the files put in place before the last one replace, kept until every one is there
    SetLength( Olds, Length( AFiles ) );
    for var I := 1 to High( AFiles ) do
      if AFiles[ I ].TargetExists then
      begin
        Olds[ I ]   := TempFileNameFor( AFiles[ I ].Target );
        CopyNew( AFiles[ I ].Target, Olds[ I ] );
      end;
    // The chosen file last, so a unit is never there without its form
    for var I := High( AFiles ) downto 0 do
      try
        PutInPlace( I );
      except
        on E: EOSError do
        begin
          PutBack( I, E.Message );
          raise;
        end;
        on E: EInOutError do
        begin
          PutBack( I, E.Message );
          raise;
        end;
      end;
  finally
    for var Leftover in Temps + Olds do
      if ( Leftover <> '' ) and FileExists( Leftover ) then
        DeleteOwn( Leftover );
  end;
end;

end.
