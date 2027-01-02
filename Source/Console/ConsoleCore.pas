{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's ConsoleIDE, by Jeremy North ( JED Software ).  *}
{* Written anew for Plus Pack ( PP.ConsoleSession and PP.ConsoleSettings,     *}
{* 1.10.8 ), a later project, and moved here in 4.12.5; no code of XE Plus    *}
{* Pack's is used.                                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Console's engine, free of the IDE so the test suite can link it: the shells it runs, the command that runs a
/// program in each, the decoder for what a shell writes, the command history, the output buffer, the settings and a
/// session that runs one shell hidden behind pipes, in a kill-on-close job, with a thread that reads its output, one that
/// hands the output over and one that writes its input.  What is read waits in one bounded buffer; it reaches the
/// caller on the main thread a limited piece at a time, never more than one call outstanding and with a pause after
/// each, so the main thread keeps answering the user however fast the shell writes.  The end of the shell follows its
/// last output the same way.  Freeing a session drops what is still in the RTL's queue ( <c>TThread.Destroy</c>
/// purges it ) and the session's own guard drops what a pump already took out; a call already taken out by a pump that
/// is running when the session is freed would still arrive, so a session is never freed inside one of its own callbacks.
/// </summary>
unit ConsoleCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.SysUtils, System.UITypes, System.SyncObjs, System.Generics.Collections,
  Winapi.Windows;

type
  /// <summary>A shell the Console can run.</summary>
  TConsoleShell     = (
    /// <summary>The Windows command processor, <c>cmd.exe</c>.</summary>
    csCmd,
    /// <summary>Windows PowerShell 5.1, <c>powershell.exe</c>.</summary>
    csWindowsPowerShell,
    /// <summary>PowerShell 7 and later, <c>pwsh.exe</c> ( installed separately ).</summary>
    csPowerShell );

  /// <summary>The Console cannot start a shell, or a call came in the wrong state.</summary>
  EConsoleError     = class( Exception );

/// <summary>The shell's name as the options page and the window show it.</summary>
/// <param name="AShell">The shell.</param>
/// <returns>Such as <c>Command Prompt (cmd)</c>.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know.</exception>
function ShellDisplayName( const AShell: TConsoleShell ): string;

/// <summary>The shell's name as stored in the settings.</summary>
/// <param name="AShell">The shell.</param>
/// <returns><c>cmd</c>, <c>powershell</c> or <c>pwsh</c>.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know.</exception>
function ShellKey( const AShell: TConsoleShell ): string;

/// <summary>The shell a stored name means.</summary>
/// <param name="AKey">A name <see cref="ShellKey"/> gave, in any case, with or without surrounding space.</param>
/// <param name="AShell">The shell; <c>csCmd</c> when the name is unknown.</param>
/// <returns>True when the name is known.</returns>
function TryShellFromKey( const AKey: string; out AShell: TConsoleShell ): Boolean;

/// <summary>Finds the shell's program: <c>cmd.exe</c> through <c>ComSpec</c> ( else the system folder's ), Windows
/// PowerShell in the system folder, <c>pwsh.exe</c> in the folders of <c>PATH</c> that are full paths, the Microsoft
/// Store's one ( an app execution alias ) included.  Never the
/// IDE's current folder, which follows whatever project or dialog was last used, so a program of the same name planted
/// there is never run as the shell.</summary>
/// <param name="AShell">The shell.</param>
/// <param name="APath">Its full path; empty when it is not installed.</param>
/// <returns>True when found.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know.</exception>
/// <exception cref="System.SysUtils.EOSError">Windows cannot say where its system folder is.</exception>
function FindShell( const AShell: TConsoleShell; out APath: string ): Boolean;

/// <summary>The command line that starts the shell reading commands from its input, a line at a time.  Each shell
/// prints its own prompt, and writes back each command it reads.</summary>
/// <param name="AShell">The shell.</param>
/// <param name="APath">The shell's program, from <see cref="FindShell"/>.</param>
/// <returns>The quoted program and its switches.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know.</exception>
function ShellCommandLine( const AShell: TConsoleShell; const APath: string ): string;

/// <summary>The environment a shell is started with: the IDE's own, but for Windows PowerShell without
/// <c>PSModulePath</c>.  An IDE started from PowerShell 7 inherits that one's, whose modules Windows PowerShell finds
/// first and cannot load ( no <c>Get-ExecutionPolicy</c>, and a PSReadline warning at every start ).  With none it
/// makes its own from the folders set for the machine and the user.</summary>
/// <param name="AShell">The shell.</param>
/// <returns>A Unicode environment block; empty for the IDE's own.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know.</exception>
/// <exception cref="System.SysUtils.EOSError">Windows gives no environment.</exception>
function ShellEnvironment( const AShell: TConsoleShell ): string;

/// <summary>Refuses paths the shell cannot run a program with, so that Run in Console can say so before the make.
/// </summary>
/// <param name="AShell">The shell.</param>
/// <param name="AProgram">The program's full path.</param>
/// <param name="AFolder">The folder to run it in.</param>
/// <exception cref="EConsoleError">For cmd: a path in which it could read a variable, so that it would run another file,
/// or a network folder, which it cannot make its current one.</exception>
procedure CheckRunProgramPaths( const AShell: TConsoleShell; const AProgram, AFolder: string );

/// <summary>The command that runs a program in the shell from a working folder, as Run > Run in Console sends it.
/// </summary>
/// <param name="AShell">The shell.</param>
/// <param name="AProgram">The program's full path.</param>
/// <param name="AParameters">Its parameters, as the project's Run Parameters hold them.  They are read by the shell,
/// not passed on untouched as the IDE's own Run passes them: cmd expands <c>%NAME%</c> and acts on <c>&amp;</c>,
/// <c>|</c>, <c>&lt;</c> and <c>&gt;</c>; PowerShell is given them after <c>--%</c>, which stops its own parsing but
/// still expands <c>%NAME%</c> and ends at a <c>|</c>.</param>
/// <param name="AFolder">The folder to run it in.</param>
/// <returns>One command line for the shell.  The program runs only once the folder has been entered.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know, or paths <see cref="CheckRunProgramPaths"/> refuses.
/// </exception>
function RunProgramCommand( const AShell: TConsoleShell; const AProgram, AParameters, AFolder: string ): string;

/// <summary>Whether a typed command only clears the window ( <c>cls</c>, and in PowerShell <c>clear</c> and
/// <c>Clear-Host</c> ): the Console clears it itself, because a shell behind a pipe cannot.</summary>
/// <param name="AShell">The shell.</param>
/// <param name="ALine">The command as typed.</param>
/// <returns>True for a clearing command, in any case, with or without surrounding space.</returns>
function IsClearCommand( const AShell: TConsoleShell; const ALine: string ): Boolean;

/// <summary>The folder a prompt shows, read from the last, unfinished line of output.</summary>
/// <param name="AShell">The shell.</param>
/// <param name="ALine">The text after the last line break.</param>
/// <param name="AFolder">The folder; empty when the line is not a prompt, or shows <c>?</c> for a letter the console's
/// code page does not have, so that the folder cannot be read from it.</param>
/// <returns>True when the line is the shell's prompt: <c>C:\Folder&gt;</c> or <c>\\server\share&gt;</c> for cmd,
/// <c>PS C:\Folder&gt; </c> for PowerShell, which puts <c>Microsoft.PowerShell.Core\FileSystem::</c> before a network
/// folder.</returns>
function TryPromptFolder( const AShell: TConsoleShell; const ALine: string; out AFolder: string ): Boolean;

const
  /// <summary>The most characters of an unfinished line kept for reading the prompt: a program may write for ever
  /// without ending its line, and a prompt is far shorter.</summary>
  cPromptTailLength = 1024;
  /// <summary>The smallest font size the Console accepts, in points.</summary>
  cMinConsoleFontSize = 6;
  /// <summary>The largest font size the Console accepts, in points.</summary>
  cMaxConsoleFontSize = 48;

/// <summary>The unfinished line after more output: what follows its last line break, else the old one with the text
/// added, keeping only the last <see cref="cPromptTailLength"/> characters.</summary>
/// <param name="ATail">The unfinished line so far.</param>
/// <param name="AText">The new output.</param>
/// <returns>The new unfinished line.</returns>
function PromptTail( const ATail, AText: string ): string;

/// <summary>The text that adds a note of the Console's own ( not the shell's ) to the output: in brackets, on a line
/// of its own, after whatever line the shell left unfinished ( a prompt ).</summary>
/// <param name="AOutput">The output so far.</param>
/// <param name="ANote">The note, one line.</param>
/// <returns>The text to append.</returns>
function ConsoleNoteText( const AOutput, ANote: string ): string;

type
  /// <summary>The Console's settings: the shell it runs and how its text looks.</summary>
  TConsoleSettings  = record
    /// <summary>The shell started by Start and by Run in Console.</summary>
    Shell: TConsoleShell;
    /// <summary>The font of the output and the command box.</summary>
    FontName: string;
    /// <summary>Its size in points, from <see cref="cMinConsoleFontSize"/> to <see cref="cMaxConsoleFontSize"/>.
    /// </summary>
    FontSize: Integer;
    /// <summary>The colour of the text.</summary>
    TextColor: TColor;
    /// <summary>The colour behind it.</summary>
    BackColor: TColor;
    /// <summary>The defaults: cmd, Consolas 10, the Windows console's light grey on black.</summary>
    /// <returns>The default settings.</returns>
    class function Defaults: TConsoleSettings; static;
    /// <summary>The settings as stored, each one that cannot be used replaced by its default: an unknown shell name,
    /// an empty font name, a size outside the accepted range.  Colours are taken as stored.</summary>
    /// <param name="AShellKey">The stored shell name.</param>
    /// <param name="AFontName">The stored font name.</param>
    /// <param name="AFontSize">The stored size.</param>
    /// <param name="ATextColor">The stored text colour.</param>
    /// <param name="ABackColor">The stored background colour.</param>
    /// <returns>Settings fit to use.</returns>
    class function FromStored( const AShellKey, AFontName: string; const AFontSize: Integer; const ATextColor,
      ABackColor: TColor ): TConsoleSettings; static;
  end;

  /// <summary>The commands typed into the Console, newest first, each once, at most <see cref="cCapacity"/>.
  /// </summary>
  TConsoleHistory   = class
  public const
    /// <summary>How many commands are kept ( XE Plus Pack's 24 ).</summary>
    cCapacity       = 24;
  private
    /// <summary>The commands, newest first.</summary>
    FItems: TList<string>;
    /// <summary>Getter for <see cref="Items"/>.</summary>
    /// <returns>A copy of the commands, newest first.</returns>
    function GetItems: TArray<string>;
  public
    /// <summary>Creates an empty history.</summary>
    constructor Create;
    /// <summary>Frees the history.</summary>
    destructor Destroy; override;
    /// <summary>Adds a command at the top.  A blank one is ignored; one already there moves to the top ( compared
    /// exactly: <c>DIR</c> and <c>dir</c> are two ); the oldest drops off beyond the capacity.</summary>
    /// <param name="ACommand">The command; surrounding space is trimmed.</param>
    procedure Add( const ACommand: string );
    /// <summary>The commands, newest first.</summary>
    property Items: TArray<string> read GetItems;
  end;

  /// <summary>Turns the bytes a shell writes into text for the window, a chunk at a time.  Bytes are in a code page
  /// ( the OEM one, as a shell without a console window writes ), and a double-byte character, or a UTF-8 one when the
  /// code page is 65001, cut between two chunks is held until the next.  The code page is fixed: after a <c>chcp</c>
  /// in the shell, other characters show wrongly.  NUL characters and ANSI escape sequences ( colours, the window's
  /// title ) are dropped: a plain text window shows nothing after a NUL, and the sequences as junk; so is a bell.  Line
  /// ends become CR LF: a lone LF gets a CR.  The window only adds text, so a line redrawn with a lone CR or with
  /// backspaces ( a progress display ) is shown again on a new line, as it reads up to where the program writes next.  A
  /// form feed ( what cmd's <c>cls</c> writes ) clears the window: only the text after the last one is returned, with
  /// the clear flag set.</summary>
  TConsoleTextDecoder = class
  private type
    /// <summary>Where the text stands in an ANSI escape sequence.</summary>
    TEscapeState    = (
      /// <summary>Outside one.</summary>
      esNone,
      /// <summary>After the ESC, or the spaces and signs that may follow it.</summary>
      esStart,
      /// <summary>In a control sequence ( <c>ESC [</c> ), such as a colour: ends with a letter or a sign from @ on.
      /// </summary>
      esControl,
      /// <summary>In a string sequence ( <c>ESC ]</c> and its like ), such as a title: ends with a bell or
      /// <c>ESC \</c>.</summary>
      esString,
      /// <summary>After an ESC inside a string sequence.</summary>
      esStringEscape );
  private const
    /// <summary>The most characters of a line kept for showing it again after a backspace.</summary>
    cLineLength     = 1024;
  private
    /// <summary>The code page the bytes are in.</summary>
    FCodePage: Cardinal;
    /// <summary>The start of a character whose other bytes have not arrived; empty when none.</summary>
    FCarry: TBytes;
    /// <summary>The current line's first characters.</summary>
    FLine: array[ 0..cLineLength - 1 ] of Char;
    /// <summary>How many characters the current line shows.</summary>
    FLineLength: Integer;
    /// <summary>Where in the line the next character goes: before its end after a CR or a backspace.</summary>
    FColumn: Integer;
    /// <summary>Where the last chunk left off in an escape sequence.</summary>
    FEscape: TEscapeState;
    /// <summary>Follows escape sequences.  A control character inside one, such as a line end, ends it, so a broken
    /// sequence never swallows more than the rest of its line.</summary>
    /// <param name="AChar">The next character.</param>
    /// <returns>True when the character belongs to a sequence and is dropped.</returns>
    /// <exception cref="EInvalidOpException">The state is one this routine does not know.</exception>
    function InEscape( const AChar: Char ): Boolean;
    /// <summary>Adds a character of the current line, first showing the line again when it goes before the line's end.
    /// </summary>
    /// <param name="AText">The text to add it to.</param>
    /// <param name="AChar">The character.</param>
    procedure AddToLine( const AText: TStringBuilder; const AChar: Char );
    /// <summary>Forgets the current line: what follows starts one.</summary>
    procedure StartLine;
  public
    /// <summary>Creates a decoder for a code page.</summary>
    /// <param name="ACodePage">The code page, such as <c>GetOEMCP</c>.</param>
    constructor Create( const ACodePage: Cardinal );
    /// <summary>Decodes one chunk.</summary>
    /// <param name="ABytes">The chunk.</param>
    /// <param name="ACount">How many of its bytes to take.</param>
    /// <param name="AClear">Set when the chunk held a form feed: the window is cleared before the text is added.
    /// </param>
    /// <returns>The text to add.</returns>
    /// <exception cref="System.SysUtils.EOSError">Windows cannot convert from the code page.</exception>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The count is negative or larger than the
    /// buffer.</exception>
    function Decode( const ABytes: TBytes; const ACount: Integer; out AClear: Boolean ): string;
  end;

  /// <summary>The Console's output, kept by the feature so a window made again shows it, and capped so a shell that
  /// writes for hours does not grow without bound: past the capacity the oldest lines go, down to three quarters of
  /// it, cut at a line start.</summary>
  TConsoleOutputBuffer = class
  public const
    /// <summary>The default capacity, in characters.</summary>
    cDefaultCapacity = 1000000;
  private
    /// <summary>The text.</summary>
    FText: TStringBuilder;
    /// <summary>The most characters kept.</summary>
    FCapacity: Integer;
    /// <summary>Getter for <see cref="Text"/>.</summary>
    /// <returns>The text kept.</returns>
    function GetText: string;
  public
    /// <summary>Creates an empty buffer.</summary>
    /// <param name="ACapacity">The most characters kept; at least 1,000.</param>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The capacity is below 1,000.</exception>
    constructor Create( const ACapacity: Integer = cDefaultCapacity );
    /// <summary>Frees the buffer.</summary>
    destructor Destroy; override;
    /// <summary>Adds text at the end.</summary>
    /// <param name="AText">The text.</param>
    /// <returns>How many characters were dropped from the start, once the text was added, to make room; 0 when it was
    /// only added.</returns>
    function Append( const AText: string ): Integer;
    /// <summary>Empties the buffer.</summary>
    procedure Clear;
    /// <summary>The text kept.</summary>
    property Text: string read GetText;
  end;

  /// <summary>What the shell has written and the window has not taken yet, shared by the thread that reads and the main
  /// thread.  Bounded by making the reader wait: the pipe then fills and the shell waits in its turn, as it does for a
  /// slow console window, so no output is lost and the memory used stays small however much is written.</summary>
  TConsolePendingOutput = class
  public const
    /// <summary>The default capacity, in characters.</summary>
    cDefaultCapacity = 262144;
  private
    /// <summary>Guards every other field.</summary>
    FLock: TCriticalSection;
    /// <summary>The text waiting.</summary>
    FText: TStringBuilder;
    /// <summary>The window is to be cleared before the text waiting is added.</summary>
    FClear: Boolean;
    /// <summary>Nothing more is taken in.</summary>
    FClosed: Boolean;
    /// <summary>How many characters may wait before <see cref="Put"/> does.</summary>
    FCapacity: Integer;
    /// <summary>Set while something waits.</summary>
    FFilled: TEvent;
    /// <summary>Set while there is room, or the buffer is closed.</summary>
    FRoom: TEvent;
    /// <summary>Sets both events from the fields.  Called with the lock held.</summary>
    procedure UpdateEvents;
  public
    /// <summary>Creates an empty buffer.</summary>
    /// <param name="ACapacity">How many characters may wait before <see cref="Put"/> does; one piece may overshoot it.
    /// </param>
    constructor Create( const ACapacity: Integer = cDefaultCapacity );
    /// <summary>Frees the buffer; no thread may be using it.</summary>
    destructor Destroy; override;
    /// <summary>Adds a piece, waiting while the buffer is full.  One that clears the window drops what waits, and does
    /// not wait itself.  Called from one thread only.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AClear">Clear the window before this text.</param>
    /// <returns>False when the buffer is closed, and the piece was not taken.</returns>
    function Put( const AText: string; const AClear: Boolean ): Boolean;
    /// <summary>Takes the oldest text, never cut inside a line end or a surrogate pair.</summary>
    /// <param name="AMaxLength">The most characters to take; at least 2.</param>
    /// <param name="AText">The text.</param>
    /// <param name="AClear">Clear the window before adding it.</param>
    /// <returns>False when nothing waited.</returns>
    function Take( const AMaxLength: Integer; out AText: string; out AClear: Boolean ): Boolean;
    /// <summary>Takes nothing more in and lets a waiting <see cref="Put"/> go; what waits stays.</summary>
    procedure Close;
    /// <summary>Signalled while something waits.</summary>
    property Filled: TEvent read FFilled;
  end;

  TConsoleSession   = class;

  /// <summary>Reads what the shell writes and puts it, decoded, into the pending output.  Once the shell itself has
  /// ended it takes only what was in the pipe by then, because a program the shell left behind may hold the pipe open;
  /// after that, what such a program writes is read and dropped, so the program is neither blocked nor given an error.
  /// </summary>
  TConsoleReader    = class( TThread )
  private
    /// <summary>Where the text goes ( owned by the session ).</summary>
    FPending: TConsolePendingOutput;
    /// <summary>The read end of the shell's output pipe ( owned by the session ).</summary>
    FPipe: THandle;
    /// <summary>The decoder, used only by this thread.</summary>
    FDecoder: TConsoleTextDecoder;
    /// <summary>The shell's process has ended.</summary>
    FShellEnded: Boolean;
    /// <summary>Backing field for <see cref="Finished"/>.</summary>
    FFinished: TEvent;
    /// <summary>Set when what a program left behind writes may be read and dropped.</summary>
    FMayDiscard: TEvent;
    /// <summary>Backing field for <see cref="Problem"/>.</summary>
    FProblem: string;
    /// <summary>Reads until the shell's output is complete.</summary>
    /// <exception cref="System.SysUtils.EOSError">The pipe cannot be read, or Windows cannot convert the text.
    /// </exception>
    procedure ReadOutput;
    /// <summary>Reads and drops what a program left behind writes, until the pipe breaks or the thread is ended.
    /// </summary>
    procedure DiscardOutput;
  protected
    /// <summary>Reads the shell's output, reports it finished, then drops the rest.</summary>
    procedure Execute; override;
    /// <summary>Lets a thread waiting for <see cref="DiscardRest"/> go when it is to end.</summary>
    procedure TerminatedSet; override;
  public
    /// <summary>Creates the reader, suspended.</summary>
    /// <param name="APending">Where the text goes.</param>
    /// <param name="APipe">The pipe to read.</param>
    /// <param name="ACodePage">The code page the shell writes in.</param>
    constructor Create( const APending: TConsolePendingOutput; const APipe: THandle; const ACodePage: Cardinal );
    /// <summary>Waits for the thread and frees the decoder.</summary>
    destructor Destroy; override;
    /// <summary>Tells the reader the shell has ended, waking it from a read.  Called again until
    /// <see cref="Finished"/> is set: a reader only about to read is missed.</summary>
    procedure ShellEnded;
    /// <summary>Lets the thread drop what a program left behind writes.  Called once <see cref="Finished"/> is set and
    /// the last <see cref="ShellEnded"/> has returned.</summary>
    procedure DiscardRest;
    /// <summary>Signalled once all the shell's output is in the pending output, or reading failed.</summary>
    property Finished: TEvent read FFinished;
    /// <summary>Why reading stopped early; empty when the output is complete.  Read once <see cref="Finished"/> is set.
    /// </summary>
    property Problem: string read FProblem;
  end;

  /// <summary>Hands the pending output to the session on the main thread, one call at a time: the next is queued only
  /// when the last has run and a pause has passed, as long as the call took and at least
  /// <see cref="cUpdateIntervalMs"/>.  Without the pause the calls, which Windows serves before mouse and keyboard
  /// input, would keep the user's clicks waiting.  It also watches the shell's process, and reports its end after the
  /// last output.</summary>
  TConsoleUpdater   = class( TThread )
  public const
    /// <summary>The shortest pause between two calls, in milliseconds.</summary>
    cUpdateIntervalMs = 50;
    /// <summary>The most characters handed over in one call.</summary>
    cUpdateLength   = 32768;
  private
    /// <summary>The session; used only from the main thread, in queued calls.  The session must outlive every call
    /// already taken out of the RTL's queue: it is never freed inside one of its own callbacks.</summary>
    FSession: TConsoleSession;
    /// <summary>The text to hand over ( owned by the session ).</summary>
    FPending: TConsolePendingOutput;
    /// <summary>The thread that reads it ( owned by the session ).</summary>
    FReader: TConsoleReader;
    /// <summary>The shell's process ( owned by the session ).</summary>
    FProcess: THandle;
    /// <summary>Set when the thread is to end.</summary>
    FStop: TEvent;
    /// <summary>Set when the queued call has run.</summary>
    FDelivered: TEvent;
    /// <summary>How long the last call took, in milliseconds.</summary>
    FDeliveryMs: Cardinal;
    /// <summary>Hands one piece over, waits until it was taken, then pauses.</summary>
    /// <returns>False when the thread is to end.</returns>
    function DeliverPiece: Boolean;
    /// <summary>Hands pieces over until all the shell's output has been taken.</summary>
    /// <returns>False when the thread is to end.</returns>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses the wait.</exception>
    function DeliverOutput: Boolean;
    /// <summary>Waits for the shell's end and queues it for the session.</summary>
    /// <param name="AProblem">Why its output stopped early, or empty.</param>
    procedure DeliverEnd( const AProblem: string );
  protected
    /// <summary>Hands over all the output, then the end.</summary>
    procedure Execute; override;
    /// <summary>Wakes the thread so it can end.</summary>
    procedure TerminatedSet; override;
  public
    /// <summary>Creates the updater, suspended.</summary>
    /// <param name="ASession">The session.</param>
    /// <param name="APending">The text to hand over.</param>
    /// <param name="AReader">The thread that reads it.</param>
    /// <param name="AProcess">The shell's process.</param>
    constructor Create( const ASession: TConsoleSession; const APending: TConsolePendingOutput;
      const AReader: TConsoleReader; const AProcess: THandle );
    /// <summary>Waits for the thread and purges what it had queued that the RTL still holds.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Writes the commands the session queues to the shell's input pipe, so a shell that is not reading ( busy,
  /// or with a full pipe ) never blocks the IDE.</summary>
  TConsoleWriter    = class( TThread )
  private
    /// <summary>The commands' bytes, waiting to be written.</summary>
    FQueue: TThreadedQueue<TBytes>;
    /// <summary>The write end of the shell's input pipe ( owned by the session ).</summary>
    FPipe: THandle;
  protected
    /// <summary>Writes each queued item until the queue shuts down or a write fails ( the shell has gone ).</summary>
    procedure Execute; override;
  public
    /// <summary>Creates the writer, suspended.</summary>
    /// <param name="AQueue">The queue to take from ( owned by the session ).</param>
    /// <param name="APipe">The pipe to write.</param>
    constructor Create( const AQueue: TThreadedQueue<TBytes>; const APipe: THandle );
  end;

  /// <summary>One run of a shell, hidden, behind pipes: start it, send it lines, stop it.  The shell and everything it
  /// starts are in a job that ends them all when the session stops or is freed.  Created and used on the main thread.
  /// </summary>
  TConsoleSession   = class
  private
    /// <summary>The shell.</summary>
    FShell: TConsoleShell;
    /// <summary>Receives each piece of output and whether to clear first, on the main thread.</summary>
    FOnOutput: TProc<string, Boolean>;
    /// <summary>Receives the shell's exit code and any reading problem, on the main thread.</summary>
    FOnEnded: TProc<Cardinal, string>;
    /// <summary>The kill-on-close job the shell runs in.</summary>
    FJob: THandle;
    /// <summary>The shell's process.</summary>
    FProcess: THandle;
    /// <summary>The session's end of the input pipe.</summary>
    FInput: THandle;
    /// <summary>The session's end of the output pipe.</summary>
    FOutput: THandle;
    /// <summary>What is waiting to be written to the shell.</summary>
    FQueue: TThreadedQueue<TBytes>;
    /// <summary>The output read and not yet handed over.</summary>
    FPending: TConsolePendingOutput;
    /// <summary>The thread that hands the output over.</summary>
    FUpdater: TConsoleUpdater;
    /// <summary>The thread that reads the output.</summary>
    FReader: TConsoleReader;
    /// <summary>The thread that writes the input.</summary>
    FWriter: TConsoleWriter;
    /// <summary>The encoding of the shell's input.</summary>
    FInputEncoding: TEncoding;
    /// <summary>True from a successful start until the end is delivered.</summary>
    FRunning: Boolean;
    /// <summary>Set as the destructor starts: waiting for a thread runs its queued calls ( a main-thread
    /// <c>WaitFor</c> pumps them ), and they must not reach a caller that is tearing down.</summary>
    FDestroying: Boolean;
    /// <summary>The output since the last line break, for reading the prompt.</summary>
    FTail: string;
    /// <summary>The folder the last prompt showed; the starting folder until one has.</summary>
    FFolder: string;
    /// <summary>The output ends with the shell's prompt: it waits for a command.</summary>
    FAtPrompt: Boolean;
    /// <summary>The output ends with what looks like the shell's prompt, also where <see cref="AtPrompt"/> cannot tell:
    /// after a program's text on the same line, or in a place that is no folder.</summary>
    FEndsWithPrompt: Boolean;
    /// <summary>A line has been sent, so until the next prompt a program may be reading.</summary>
    FLineSent: Boolean;
    /// <summary>Ends a thread that may be blocked in a read or write on a pipe: cancels its I/O until it ends, so a
    /// pipe kept open by a process outside the job ( one that inherited it from the IDE meanwhile ) cannot hold it.
    /// </summary>
    /// <param name="AThread">The thread; nil, or one never started, is left alone.</param>
    procedure FinishThread( const AThread: TThread );
    /// <summary>Takes a piece of the pending output, on the main thread: follows the prompt, then hands it on.
    /// </summary>
    procedure HandlePending;
    /// <summary>Takes the end of the shell, on the main thread; when reading stopped early, ends the shell's job too.</summary>
    /// <param name="AExitCode">The exit code.</param>
    /// <param name="AProblem">Why reading stopped early, or empty.</param>
    procedure HandleEnded( const AExitCode: Cardinal; const AProblem: string );
    /// <summary>Queues text for the shell's input.</summary>
    /// <param name="AText">The text, line break included.</param>
    /// <exception cref="EConsoleError">The text holds a character the shell's code page cannot carry, the shell has
    /// not read what was sent before ( the queue is full ), or the queue has shut down.</exception>
    procedure Enqueue( const AText: string );
    /// <summary>Creates the job, the pipes and the process, suspended until it is in the job.</summary>
    /// <param name="ACommandLine">The shell's command line.</param>
    /// <param name="AFolder">The folder to start in, or empty for the IDE's own.</param>
    /// <exception cref="EConsoleError">Any step fails; everything made so far is closed by the destructor.</exception>
    procedure StartProcess( const ACommandLine, AFolder: string );
  public
    /// <summary>Creates a session; nothing runs until <see cref="Start"/>.</summary>
    /// <param name="AShell">The shell.</param>
    /// <param name="AOnOutput">Receives output and the clear flag, on the main thread.</param>
    /// <param name="AOnEnded">Receives the exit code and any reading problem, on the main thread, once.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">A callback is missing.</exception>
    constructor Create( const AShell: TConsoleShell; const AOnOutput: TProc<string, Boolean>;
      const AOnEnded: TProc<Cardinal, string> );
    /// <summary>Stops the shell if it runs, waits for both threads and closes every handle.  Output not yet delivered
    /// is dropped, and the end is not reported.</summary>
    destructor Destroy; override;
    /// <summary>Starts the shell.</summary>
    /// <param name="AShellPath">The shell's program, from <see cref="FindShell"/>.</param>
    /// <param name="AFolder">The folder to start in; empty, or a folder that does not exist, for the IDE's own.
    /// </param>
    /// <exception cref="EConsoleError">The session has run already, or the shell cannot be started.</exception>
    procedure Start( const AShellPath, AFolder: string );
    /// <summary>Sends one line: a command when the shell waits for one, else input for the program it runs.  Nothing
    /// else is sent with it.</summary>
    /// <param name="ALine">The line, without a line break.</param>
    /// <exception cref="EConsoleError">The shell is not running, the command holds a character the shell's code page
    /// cannot carry, or the shell has stopped reading.</exception>
    procedure SendLine( const ALine: string );
    /// <summary>Whether a typed line is a clearing command for the Console to carry out itself.  While a program runs it
    /// is not: the line may be the answer to a question the program asked.</summary>
    /// <param name="ALine">The line as typed.</param>
    /// <returns>True for a clearing command typed at the prompt, or before the first line was sent.</returns>
    function ClearsWindow( const ALine: string ): Boolean;
    /// <summary>Ends the shell and everything it started.  The end arrives through the end callback as usual.
    /// </summary>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to end the job.</exception>
    procedure Stop;
    /// <summary>Whether programs the shell started are still running.  They end with the session.</summary>
    /// <returns>True while the shell's job holds a process other than the shell and the console host, which Windows
    /// starts with the shell and ends a moment after it.</returns>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to say.</exception>
    function ProgramsLeft: Boolean;
    /// <summary>The shell.</summary>
    property Shell: TConsoleShell read FShell;
    /// <summary>The shell runs: started, and its end not yet delivered.</summary>
    property Running: Boolean read FRunning;
    /// <summary>The folder the last prompt showed, or the starting folder.</summary>
    property Folder: string read FFolder;
    /// <summary>The output ends with the shell's prompt, so the shell waits for a command; False from each command
    /// sent until its prompt arrives, so a program still running is not handed the next command as its input.
    /// </summary>
    property AtPrompt: Boolean read FAtPrompt;
  end;

implementation

uses
  System.Character, System.IOUtils, System.Math, System.Diagnostics, System.RegularExpressions, ChildProcessJob;

const
  /// <summary>The exit code a stopped shell reports.</summary>
  cStoppedExitCode  = 1;
  /// <summary>The exit code reported when the shell's own could not be read.</summary>
  cUnknownExitCode  = Cardinal( -1 );
  /// <summary>How many commands may wait for the shell to read them.</summary>
  cQueueDepth       = 256;
  /// <summary>The size of one read, in bytes.</summary>
  cReadSize         = 16384;
  /// <summary>How long the updater waits for the shell to end after its output has closed, in milliseconds.</summary>
  cEndWaitMs        = 5000;
  /// <summary>How long the updater waits before it wakes the reader again, in milliseconds.</summary>
  cWakeRetryMs      = 20;

type
  /// <summary>The processes in a job ( not declared by Winapi.Windows ).</summary>
  TJobProcessIds    = record
    /// <summary>How many processes the job holds.</summary>
    NumberOfAssignedProcesses: DWORD;
    /// <summary>How many of them are listed.</summary>
    NumberOfProcessIdsInList: DWORD;
    /// <summary>Their ids, as many as fit: one program among these answers the only question asked.</summary>
    ProcessIdList: array[ 0..255 ] of ULONG_PTR;
  end;

/// <summary>The error every routine here raises for a shell value outside <see cref="TConsoleShell"/>.</summary>
/// <param name="AShell">The value.</param>
/// <returns>The error, to raise.</returns>
function UnknownShell( const AShell: TConsoleShell ): EConsoleError;
begin

  Result            := EConsoleError.CreateFmt( 'Unknown shell %d', [ Ord( AShell ) ] );

end;

function ShellDisplayName( const AShell: TConsoleShell ): string;
begin

  case AShell of
    csCmd: Result   := 'Command Prompt (cmd)';
    csWindowsPowerShell: Result := 'Windows PowerShell';
    csPowerShell: Result := 'PowerShell 7 (pwsh)';
  else
    raise UnknownShell( AShell );
  end;

end;

function ShellKey( const AShell: TConsoleShell ): string;
begin

  case AShell of
    csCmd: Result   := 'cmd';
    csWindowsPowerShell: Result := 'powershell';
    csPowerShell: Result := 'pwsh';
  else
    raise UnknownShell( AShell );
  end;

end;

function TryShellFromKey( const AKey: string; out AShell: TConsoleShell ): Boolean;
begin

  for var eShell := Low( TConsoleShell ) to High( TConsoleShell ) do
    if SameText( AKey.Trim, ShellKey( eShell ) ) then
    begin
      AShell        := eShell;
      Exit( True );
    end;
  AShell            := csCmd;
  Result            := False;

end;

/// <summary>The shell's program file name.</summary>
/// <param name="AShell">The shell.</param>
/// <returns>Such as <c>pwsh.exe</c>.</returns>
/// <exception cref="EConsoleError">A shell this unit does not know.</exception>
function ShellFileName( const AShell: TConsoleShell ): string;
begin

  case AShell of
    csCmd: Result   := 'cmd.exe';
    csWindowsPowerShell: Result := 'powershell.exe';
    csPowerShell: Result := 'pwsh.exe';
  else
    raise UnknownShell( AShell );
  end;

end;

/// <summary>Whether a program is there to be started: a file that can be opened, or an app execution alias, the kind of
/// link the Microsoft Store makes for a program.  <c>CreateProcess</c> starts one, but it cannot be opened as a file, so
/// <c>TFile.Exists</c> says it is not there.  Any other link must lead to a file.</summary>
/// <param name="APath">The program's full path.</param>
/// <returns>True when it is there; False for a folder.</returns>
function ProgramExists( const APath: string ): Boolean;
const
  IO_REPARSE_TAG_APPEXECLINK = $8000001B;
begin

  Result            := TFile.Exists( APath );
  if Result then Exit;
  var rFind         : TWin32FindData;
  var hFind         := FindFirstFile( PChar( APath ), rFind );
  if hFind = INVALID_HANDLE_VALUE then Exit;
  Winapi.Windows.FindClose( hFind );
  // dwReserved0 holds the kind of link, and only when the file is one
  Result            := ( rFind.dwFileAttributes and ( FILE_ATTRIBUTE_REPARSE_POINT or FILE_ATTRIBUTE_DIRECTORY ) =
    FILE_ATTRIBUTE_REPARSE_POINT ) and ( rFind.dwReserved0 = IO_REPARSE_TAG_APPEXECLINK );

end;

/// <summary>A program in a folder of <c>PATH</c>, taking only folders given as full paths ( a relative entry would
/// name a folder under the IDE's current one ).</summary>
/// <param name="AFileName">The program's file name.</param>
/// <returns>Its full path, or empty.</returns>
function FindOnPath( const AFileName: string ): string;
begin

  for var sEntry in GetEnvironmentVariable( 'PATH' ).Split( [ ';' ] ) do
  begin
    var sFolder     := sEntry.Trim.DeQuotedString( '"' );
    if ( sFolder = '' ) or not TPath.IsPathRooted( sFolder ) or not TPath.IsDriveRooted( sFolder ) and
      not sFolder.StartsWith( '\\' ) then
      Continue;
    var sCandidate  := TPath.Combine( sFolder, AFileName );
    if ProgramExists( sCandidate ) then Exit( sCandidate );
  end;
  Result            := '';

end;

/// <summary>The Windows system folder.</summary>
/// <returns>Such as <c>C:\Windows\System32</c>.</returns>
/// <exception cref="System.SysUtils.EOSError">Windows cannot say.</exception>
function SystemFolder: string;
begin

  var caBuffer      : array[ 0..MAX_PATH ] of Char;
  var iLength       := GetSystemDirectory( caBuffer, Length( caBuffer ) );
  if ( iLength = 0 ) or ( iLength >= Cardinal( Length( caBuffer ) ) ) then RaiseLastOSError;
  SetString( Result, caBuffer, iLength );

end;

function FindShell( const AShell: TConsoleShell; out APath: string ): Boolean;
begin

  APath             := '';
  case AShell of
    csCmd:
      begin
        APath       := GetEnvironmentVariable( 'ComSpec' );
        if ( APath = '' ) or not TPath.IsDriveRooted( APath ) or not TFile.Exists( APath ) then
          APath     := TPath.Combine( SystemFolder, ShellFileName( AShell ) );
      end;
    csWindowsPowerShell: APath := TPath.Combine( SystemFolder, 'WindowsPowerShell\v1.0\' + ShellFileName( AShell ) );
    csPowerShell: APath := FindOnPath( ShellFileName( AShell ) );
  else
    raise UnknownShell( AShell );
  end;
  if ( APath <> '' ) and not ProgramExists( APath ) then APath := '';
  Result            := APath <> '';

end;

function ShellCommandLine( const AShell: TConsoleShell; const APath: string ): string;
begin

  case AShell of
    csCmd: Result   := '"' + APath + '"';
    // -File - reads and runs a line at a time and prints the prompt itself ( -Command - prints none ), so no prompt
    // command has to be sent, which a program reading its input would take as an answer.  No -NonInteractive, which
    // would stop Read-Host from reading
    csWindowsPowerShell, csPowerShell: Result := '"' + APath + '" -NoLogo -NoProfile -File -';
  else
    raise UnknownShell( AShell );
  end;

end;

/// <summary>This process's environment without one variable.</summary>
/// <param name="AName">The variable's name; case does not matter.</param>
/// <returns>A Unicode environment block, its last entry ended by one #0 ( the string's own is the second ).</returns>
/// <exception cref="System.SysUtils.EOSError">Windows gives no environment.</exception>
function EnvironmentWithout( const AName: string ): string;
begin

  var pBlock        := GetEnvironmentStrings;
  if pBlock = nil then RaiseLastOSError;
  try
    Result          := '';
    var pEntry      := pBlock;
    while pEntry^ <> #0 do
    begin
      var sEntry: string := pEntry;
      Inc( pEntry, Length( sEntry ) + 1 );
      if not sEntry.StartsWith( AName + '=', True ) then Result := Result + sEntry + #0;
    end;
  finally
    FreeEnvironmentStrings( pBlock );
  end;

end;

function ShellEnvironment( const AShell: TConsoleShell ): string;
begin

  case AShell of
    // cmd then prints its standard prompt, the one TryPromptFolder knows; a PROMPT of the user's own could be anything
    csCmd: Result   := EnvironmentWithout( 'PROMPT' );
    csPowerShell: Result := '';
    csWindowsPowerShell: Result := EnvironmentWithout( 'PSModulePath' );
  else
    raise UnknownShell( AShell );
  end;

end;

/// <summary>Quotes a path for PowerShell as a literal: in single quotes, each single quote inside doubled.
/// PowerShell takes the typographic ones ( U+2018 to U+201B ) as single quotes too, so they are doubled as well.
/// </summary>
/// <param name="AValue">The path.</param>
/// <returns>The quoted path.</returns>
function PowerShellLiteral( const AValue: string ): string;
begin

  var oBuilder      := TStringBuilder.Create( Length( AValue ) + 8 );
  try
    oBuilder.Append( '''' );
    for var cChar in AValue do
    begin
      if ( cChar = '''' ) or ( ( Ord( cChar ) >= $2018 ) and ( Ord( cChar ) <= $201B ) ) then oBuilder.Append( cChar );
      oBuilder.Append( cChar );
    end;
    oBuilder.Append( '''' );
    Result          := oBuilder.ToString;
  finally
    oBuilder.Free;
  end;

end;

procedure CheckRunProgramPaths( const AShell: TConsoleShell; const AProgram, AFolder: string );
begin

  if AShell <> csCmd then Exit;
  for var sPath in [ AProgram, AFolder ] do
    if CmdCouldExpand( sPath ) then
      raise EConsoleError.CreateFmt( 'The Command Prompt cannot be given %s: it would read the text between the ' +
        'percent signs as a variable, and could run another file.  Choose PowerShell on the Console options page, or ' +
        'rename the folder.', [ sPath ] );
  // Of either slash: \\server\share, and \\?\ paths, which cmd refuses in the same way
  if AFolder.Replace( '/', '\' ).StartsWith( '\\' ) then
    raise EConsoleError.CreateFmt( 'The Command Prompt cannot run a program in the network folder %s.  Choose PowerShell ' +
      'on the Console options page, or name a working folder with a drive letter in Run > Parameters.', [ AFolder ] );

end;

function RunProgramCommand( const AShell: TConsoleShell; const AProgram, AParameters, AFolder: string ): string;
begin

  CheckRunProgramPaths( AShell, AProgram, AFolder );
  case AShell of
    csCmd:
      begin
        Result      := 'cd /d "' + AFolder + '" && "' + AProgram + '"';
        if AParameters.Trim <> '' then Result := Result + ' ' + AParameters;
      end;
    csWindowsPowerShell, csPowerShell:
      begin
        // -ErrorAction Stop: a folder that cannot be entered ends the line before the program runs ( as && does )
        Result      := 'Set-Location -LiteralPath ' + PowerShellLiteral( AFolder ) + ' -ErrorAction Stop; & ' +
          PowerShellLiteral( AProgram );
        if AParameters.Trim <> '' then Result := Result + ' --% ' + AParameters;
      end;
  else
    raise UnknownShell( AShell );
  end;

end;

function IsClearCommand( const AShell: TConsoleShell; const ALine: string ): Boolean;
begin

  var sCommand      := ALine.Trim;
  Result            := SameText( sCommand, 'cls' );
  if not Result and ( AShell in [ csWindowsPowerShell, csPowerShell ] ) then
    Result          := SameText( sCommand, 'clear' ) or SameText( sCommand, 'Clear-Host' );

end;

function TryPromptFolder( const AShell: TConsoleShell; const ALine: string; out AFolder: string ): Boolean;
begin

  AFolder           := '';
  var rMatch        : TMatch;
  if AShell = csCmd then
    rMatch          := TRegEx.Match( ALine, '^([A-Za-z]:\\[^<>|"*]*|\\\\[^<>|"*]+)>$' )
  else
    // In a network folder it names the provider too
    rMatch          := TRegEx.Match( ALine, '^PS (?:Microsoft\.PowerShell\.Core\\FileSystem::)?([A-Za-z]:\\[^<>|"*]*|\\\\[^<>|"*]+)> $' );
  Result            := rMatch.Success;
  if Result and not rMatch.Groups[ 1 ].Value.Contains( '?' ) then AFolder := rMatch.Groups[ 1 ].Value;

end;

function PromptTail( const ATail, AText: string ): string;
begin

  var iBreak        := AText.LastIndexOf( sLineBreak );
  if iBreak >= 0 then
    Result          := AText.Substring( iBreak + Length( sLineBreak ) )
  else
    Result          := ATail + AText;
  if Length( Result ) > cPromptTailLength then Result := Result.Substring( Length( Result ) - cPromptTailLength );

end;

function ConsoleNoteText( const AOutput, ANote: string ): string;
begin

  Result            := '[' + ANote.Trim + ']' + sLineBreak;
  if ( AOutput <> '' ) and not AOutput.EndsWith( sLineBreak ) then Result := sLineBreak + Result;

end;

/// <summary>How many leading bytes of UTF-8 hold only whole characters: a character cut at the end, its lead byte
/// saying more bytes follow than have arrived, is left out.  A byte that cannot start or continue a character counts
/// as whole, for Windows to replace.</summary>
/// <param name="ABytes">The bytes.</param>
/// <returns>The count.</returns>
function CompleteUtf8Length( const ABytes: TBytes ): Integer;
begin

  Result            := Length( ABytes );
  // Back over at most three continuation bytes to the lead byte of the last character
  var iLead         := Result - 1;
  while ( iLead >= 0 ) and ( Result - iLead <= 3 ) and ( ABytes[ iLead ] and $C0 = $80 ) do
    Dec( iLead );
  if iLead < 0 then Exit;
  var iNeeded       := 0;
  case ABytes[ iLead ] of
    $C2..$DF: iNeeded := 2;
    $E0..$EF: iNeeded := 3;
    $F0..$F4: iNeeded := 4;
  end;
  if ( iNeeded > 0 ) and ( Result - iLead < iNeeded ) then Result := iLead;

end;

{ TConsoleSettings }

class function TConsoleSettings.Defaults: TConsoleSettings;
begin

  Result.Shell      := csCmd;
  Result.FontName   := 'Consolas';
  Result.FontSize   := 10;
  Result.TextColor  := TColor( $CCCCCC );
  Result.BackColor  := TColors.Black;

end;

class function TConsoleSettings.FromStored( const AShellKey, AFontName: string; const AFontSize: Integer;
  const ATextColor, ABackColor: TColor ): TConsoleSettings;
begin

  Result            := Defaults;
  var eShell        : TConsoleShell;
  if TryShellFromKey( AShellKey, eShell ) then Result.Shell := eShell;
  if AFontName.Trim <> '' then Result.FontName := AFontName.Trim;
  if ( AFontSize >= cMinConsoleFontSize ) and ( AFontSize <= cMaxConsoleFontSize ) then Result.FontSize := AFontSize;
  Result.TextColor  := ATextColor;
  Result.BackColor  := ABackColor;

end;

{ TConsoleHistory }

constructor TConsoleHistory.Create;
begin

  inherited Create;
  FItems            := TList<string>.Create;

end;

destructor TConsoleHistory.Destroy;
begin

  FItems.Free;
  inherited Destroy;

end;

procedure TConsoleHistory.Add( const ACommand: string );
begin

  var sCommand      := ACommand.Trim;
  if sCommand = '' then Exit;
  var iIndex        := FItems.IndexOf( sCommand );
  if iIndex >= 0 then FItems.Delete( iIndex );
  FItems.Insert( 0, sCommand );
  while FItems.Count > cCapacity do
    FItems.Delete( FItems.Count - 1 );

end;

function TConsoleHistory.GetItems: TArray<string>;
begin

  Result            := FItems.ToArray;

end;

{ TConsoleOutputBuffer }

constructor TConsoleOutputBuffer.Create( const ACapacity: Integer );
begin

  inherited Create;
  if ACapacity < 1000 then
    raise EArgumentOutOfRangeException.CreateFmt( 'An output capacity of %d is below 1,000', [ ACapacity ] );
  FCapacity         := ACapacity;
  FText             := TStringBuilder.Create;

end;

destructor TConsoleOutputBuffer.Destroy;
begin

  FText.Free;
  inherited Destroy;

end;

function TConsoleOutputBuffer.Append( const AText: string ): Integer;
begin

  FText.Append( AText );
  if FText.Length <= FCapacity then Exit( 0 );
  // Down to three quarters, so trimming does not happen at every append; cut after a line break
  var sText         := FText.ToString;
  var iCut          := sText.IndexOf( sLineBreak, sText.Length - ( FCapacity * 3 ) div 4 );
  if iCut < 0 then
    iCut            := sText.Length - ( FCapacity * 3 ) div 4
  else
    Inc( iCut, Length( sLineBreak ) );
  FText.Remove( 0, iCut );
  Result            := iCut;

end;

procedure TConsoleOutputBuffer.Clear;
begin

  FText.Clear;

end;

function TConsoleOutputBuffer.GetText: string;
begin

  Result            := FText.ToString;

end;

{ TConsoleTextDecoder }

constructor TConsoleTextDecoder.Create( const ACodePage: Cardinal );
begin

  inherited Create;
  FCodePage         := ACodePage;

end;

function TConsoleTextDecoder.InEscape( const AChar: Char ): Boolean;
begin

  if FEscape = esStringEscape then
  begin
    if AChar = '\' then
    begin
      FEscape       := esNone;
      Exit( True );
    end;
    // Not the string's end: the ESC starts a sequence of its own
    FEscape         := esStart;
  end;

  Result            := True;
  case FEscape of
    esNone:
      if AChar = #27 then
        FEscape     := esStart
      else
        Result      := False;
    esStart:
      case AChar of
        '[': FEscape := esControl;
        ']', 'P', 'X', '^', '_': FEscape := esString;
        #27, ' '..'/': ;
      else
        FEscape     := esNone;
        Result      := ( AChar >= '0' ) and ( AChar <= '~' );
      end;
    esControl:
      case AChar of
        ' '..'?': ;
        #27: FEscape := esStart;
      else
        FEscape     := esNone;
        Result      := ( AChar >= '@' ) and ( AChar <= '~' );
      end;
    esString:
      case AChar of
        #7: FEscape := esNone;
        #27: FEscape := esStringEscape;
        #0..#6, #8..#26, #28..#31:
          begin
            FEscape := esNone;
            Result  := False;
          end;
      end;
  else
    raise EInvalidOpException.CreateFmt( 'Unknown escape state %d', [ Ord( FEscape ) ] );
  end;

end;

procedure TConsoleTextDecoder.AddToLine( const AText: TStringBuilder; const AChar: Char );
begin

  if FColumn < FLineLength then
  begin
    AText.Append( sLineBreak );
    // Of a line longer than what is kept, the beginning is not known to its column: the new line starts without it
    if FColumn > cLineLength then FColumn := 0;
    AText.Append( FLine, 0, FColumn );
  end;
  AText.Append( AChar );
  if FColumn < cLineLength then FLine[ FColumn ] := AChar;
  Inc( FColumn );
  FLineLength       := FColumn;

end;

procedure TConsoleTextDecoder.StartLine;
begin

  FColumn           := 0;
  FLineLength       := 0;

end;

function TConsoleTextDecoder.Decode( const ABytes: TBytes; const ACount: Integer; out AClear: Boolean ): string;
begin

  AClear            := False;
  if ( ACount < 0 ) or ( ACount > Length( ABytes ) ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'Byte count %d is outside the buffer of %d',
      [ ACount, Length( ABytes ) ] );

  // The carried bytes go first; a character whose bytes have not all arrived waits for the next chunk
  var naBytes       := FCarry + Copy( ABytes, 0, ACount );
  FCarry            := nil;
  var iComplete     := 0;
  if FCodePage = CP_UTF8 then
    iComplete       := CompleteUtf8Length( naBytes )
  else
    while iComplete < Length( naBytes ) do
    begin
      if IsDBCSLeadByteEx( FCodePage, naBytes[ iComplete ] ) then
      begin
        if iComplete + 1 >= Length( naBytes ) then Break;
        Inc( iComplete, 2 );
      end
      else
        Inc( iComplete );
    end;
  if iComplete < Length( naBytes ) then FCarry := Copy( naBytes, iComplete, Length( naBytes ) - iComplete );

  var sRaw          := '';
  if iComplete > 0 then
  begin
    var iChars      := MultiByteToWideChar( FCodePage, 0, PAnsiChar( @naBytes[ 0 ] ), iComplete, nil, 0 );
    if iChars = 0 then RaiseLastOSError;
    SetLength( sRaw, iChars );
    if MultiByteToWideChar( FCodePage, 0, PAnsiChar( @naBytes[ 0 ] ), iComplete, PChar( sRaw ), iChars ) = 0 then
      RaiseLastOSError;
  end;

  var oBuilder      := TStringBuilder.Create( Length( sRaw ) + 16 );
  try
    for var cChar in sRaw do
    begin
      if InEscape( cChar ) then Continue;
      case cChar of
        #8: if FColumn > 0 then Dec( FColumn );
        // Of a CR LF, or alone: what comes next tells them apart
        #13: FColumn := 0;
        #10:
          begin
            oBuilder.Append( sLineBreak );
            StartLine;
          end;
        // A NUL or a bell
        #0, #7: ;
        #12:
          begin
            AClear  := True;
            oBuilder.Clear;
            StartLine;
          end;
      else
        AddToLine( oBuilder, cChar );
      end;
    end;
    Result          := oBuilder.ToString;
  finally
    oBuilder.Free;
  end;

end;

{ TConsolePendingOutput }

constructor TConsolePendingOutput.Create( const ACapacity: Integer );
begin

  inherited Create;
  FCapacity         := ACapacity;
  FLock             := TCriticalSection.Create;
  FText             := TStringBuilder.Create;
  FFilled           := TEvent.Create( nil, True, False, '' );
  FRoom             := TEvent.Create( nil, True, True, '' );

end;

destructor TConsolePendingOutput.Destroy;
begin

  FRoom.Free;
  FFilled.Free;
  FText.Free;
  FLock.Free;
  inherited Destroy;

end;

procedure TConsolePendingOutput.UpdateEvents;
begin

  if FClear or ( FText.Length > 0 ) then
    FFilled.SetEvent
  else
    FFilled.ResetEvent;
  if FClosed or ( FText.Length < FCapacity ) then
    FRoom.SetEvent
  else
    FRoom.ResetEvent;

end;

function TConsolePendingOutput.Put( const AText: string; const AClear: Boolean ): Boolean;
begin

  // Only one thread puts, so the room found here is still there under the lock
  if not AClear then FRoom.WaitFor( INFINITE );
  FLock.Enter;
  try
    Result          := not FClosed;
    if not Result then Exit;
    if AClear then
    begin
      FText.Clear;
      FClear        := True;
    end;
    FText.Append( AText );
    UpdateEvents;
  finally
    FLock.Leave;
  end;

end;

function TConsolePendingOutput.Take( const AMaxLength: Integer; out AText: string; out AClear: Boolean ): Boolean;
begin

  FLock.Enter;
  try
    AClear          := FClear;
    FClear          := False;
    var iLength     := FText.Length;
    if iLength > AMaxLength then
    begin
      iLength       := AMaxLength;
      if ( FText.Chars[ iLength - 1 ] = #13 ) or FText.Chars[ iLength - 1 ].IsHighSurrogate then Dec( iLength );
    end;
    AText           := FText.ToString( 0, iLength );
    FText.Remove( 0, iLength );
    Result          := AClear or ( AText <> '' );
    UpdateEvents;
  finally
    FLock.Leave;
  end;

end;

procedure TConsolePendingOutput.Close;
begin

  FLock.Enter;
  try
    FClosed         := True;
    UpdateEvents;
  finally
    FLock.Leave;
  end;

end;

{ TConsoleReader }

constructor TConsoleReader.Create( const APending: TConsolePendingOutput; const APipe: THandle;
  const ACodePage: Cardinal );
begin

  inherited Create( True );
  FreeOnTerminate   := False;
  FPending          := APending;
  FPipe             := APipe;
  FFinished         := TEvent.Create( nil, True, False, '' );
  FMayDiscard       := TEvent.Create( nil, True, False, '' );
  FDecoder          := TConsoleTextDecoder.Create( ACodePage );

end;

destructor TConsoleReader.Destroy;
begin

  // Waits for Execute
  inherited Destroy;
  FDecoder.Free;
  FMayDiscard.Free;
  FFinished.Free;

end;

procedure TConsoleReader.ShellEnded;
begin

  FShellEnded       := True;
  CancelSynchronousIo( Handle );

end;

procedure TConsoleReader.DiscardRest;
begin

  FMayDiscard.SetEvent;

end;

procedure TConsoleReader.TerminatedSet;
begin

  inherited TerminatedSet;
  FMayDiscard.SetEvent;

end;

procedure TConsoleReader.ReadOutput;
begin

  var naBuffer      : TBytes;
  SetLength( naBuffer, cReadSize );
  var iRead         : DWORD := 0;
  // What was in the pipe when the shell was found ended; not known while it runs
  var iLeft         : DWORD := 0;
  var bLeftKnown    := False;
  while not Terminated do
  begin
    var iWanted     : DWORD := cReadSize;
    if FShellEnded then
    begin
      if not bLeftKnown then
      begin
        // Everything the shell wrote is in the pipe by now; what a program it left behind writes later is not its output
        if not PeekNamedPipe( FPipe, nil, 0, nil, @iLeft, nil ) then
        begin
          case Winapi.Windows.GetLastError of
            ERROR_BROKEN_PIPE: Exit;
            // Woken by ShellEnded once more, now in this call
            ERROR_OPERATION_ABORTED: Continue;
          else
            RaiseLastOSError;
          end;
        end;
        bLeftKnown  := True;
      end;
      if iLeft = 0 then Exit;
      if iLeft < iWanted then iWanted := iLeft;
    end;
    if ReadFile( FPipe, naBuffer[ 0 ], iWanted, iRead, nil ) then
    begin
      if bLeftKnown then Dec( iLeft, iRead );
      if iRead > 0 then
      begin
        var bClear  : Boolean;
        var sText   := FDecoder.Decode( naBuffer, iRead, bClear );
        if ( ( sText <> '' ) or bClear ) and not FPending.Put( sText, bClear ) then Exit;
      end;
    end
    else
      case Winapi.Windows.GetLastError of
        // The normal end: every process holding the write end has ended
        ERROR_BROKEN_PIPE: Exit;
        // Woken by ShellEnded, or by the session's destructor
        ERROR_OPERATION_ABORTED: ;
      else
        RaiseLastOSError;
      end;
  end;

end;

procedure TConsoleReader.DiscardOutput;
begin

  var naBuffer      : TBytes;
  SetLength( naBuffer, cReadSize );
  var iRead         : DWORD := 0;
  while not Terminated do
    if not ReadFile( FPipe, naBuffer[ 0 ], cReadSize, iRead, nil ) and
      ( Winapi.Windows.GetLastError <> ERROR_OPERATION_ABORTED ) then
      Exit;

end;

procedure TConsoleReader.Execute;
begin

  NameThreadForDebugging( 'DDevExtensions Console reader' );
  try
    ReadOutput;
  except
    // Deliberately every exception: nothing raised here may vanish with the thread.  It ends the run, and the end
    // says why
    on E: Exception do
      FProblem      := E.ClassName + ': ' + E.Message;
  end;
  FFinished.SetEvent;
  // CancelSynchronousIo returns only when its thread has nothing left to cancel: a read begun before it returns would
  // hold the updater, and with it the end of the run, until a program left behind writes or ends
  FMayDiscard.WaitFor( INFINITE );
  DiscardOutput;

end;

{ TConsoleUpdater }

constructor TConsoleUpdater.Create( const ASession: TConsoleSession; const APending: TConsolePendingOutput;
  const AReader: TConsoleReader; const AProcess: THandle );
begin

  inherited Create( True );
  FreeOnTerminate   := False;
  FSession          := ASession;
  FPending          := APending;
  FReader           := AReader;
  FProcess          := AProcess;
  FStop             := TEvent.Create( nil, True, False, '' );
  FDelivered        := TEvent.Create( nil, True, False, '' );

end;

destructor TConsoleUpdater.Destroy;
begin

  // Waits for Execute and purges this thread's queued calls the RTL still holds ( not one a running pump took out )
  inherited Destroy;
  FDelivered.Free;
  FStop.Free;

end;

procedure TConsoleUpdater.TerminatedSet;
begin

  inherited TerminatedSet;
  FStop.SetEvent;

end;

function TConsoleUpdater.DeliverPiece: Boolean;
begin

  FDelivered.ResetEvent;
  Queue(
    procedure
    begin
      var rWatch    := TStopwatch.StartNew;
      try
        FSession.HandlePending;
      finally
        FDeliveryMs := rWatch.ElapsedMilliseconds;
        FDelivered.SetEvent;
      end;
    end );
  var ahWait        : array[ 0..1 ] of THandle;
  ahWait[ 0 ]       := FStop.Handle;
  ahWait[ 1 ]       := FDelivered.Handle;
  case WaitForMultipleObjects( 2, @ahWait, False, INFINITE ) of
    WAIT_OBJECT_0: Result := False;
    WAIT_OBJECT_0 + 1: Result := FStop.WaitFor( Max( cUpdateIntervalMs, FDeliveryMs ) ) = wrTimeout;
  else
    RaiseLastOSError;
    Result          := False;
  end;

end;

function TConsoleUpdater.DeliverOutput: Boolean;
const
  cStop             = WAIT_OBJECT_0;
  cFilled           = WAIT_OBJECT_0 + 1;
  cFinished         = WAIT_OBJECT_0 + 2;
  cShellEnded       = WAIT_OBJECT_0 + 3;
begin

  var ahWait        : array[ 0..3 ] of THandle;
  ahWait[ 0 ]       := FStop.Handle;
  // Before the reader's end: the lowest one signalled is reported, so the last text is handed over first
  ahWait[ 1 ]       := FPending.Filled.Handle;
  ahWait[ 2 ]       := FReader.Finished.Handle;
  ahWait[ 3 ]       := FProcess;
  // Once the shell has ended its handle stays signalled: it is left out, and the reader woken until it has noticed
  var iCount        : DWORD := 4;
  var iTimeout      : DWORD := INFINITE;
  while True do
  begin
    var iSignalled  := WaitForMultipleObjects( iCount, @ahWait, False, iTimeout );
    case iSignalled of
      cStop: Exit( False );
      cFilled: if not DeliverPiece then Exit( False );
      cFinished:
        begin
          // No cancel is under way here, and none follows but the session's own
          FReader.DiscardRest;
          Exit( True );
        end;
      // Dealt with below
      cShellEnded, WAIT_TIMEOUT: ;
    else
      RaiseLastOSError;
    end;
    // Asked after a piece too: text in every interval, from a program left behind, would hide the shell's end for good
    if ( iCount = 4 ) and ( ( iSignalled = cShellEnded ) or ( WaitForSingleObject( FProcess, 0 ) = WAIT_OBJECT_0 ) ) then
    begin
      iCount        := 3;
      iTimeout      := cWakeRetryMs;
    end;
    if iCount = 3 then FReader.ShellEnded;
  end;

end;

procedure TConsoleUpdater.DeliverEnd( const AProblem: string );
begin

  var sProblem      := AProblem;
  var iExitCode     : DWORD := cUnknownExitCode;
  // A shell whose output can no longer be read is not waited for: the session ends it
  var iWaitMs       : DWORD := 0;
  if sProblem = '' then iWaitMs := cEndWaitMs;
  var ahWait        : array[ 0..1 ] of THandle;
  ahWait[ 0 ]       := FStop.Handle;
  ahWait[ 1 ]       := FProcess;
  case WaitForMultipleObjects( 2, @ahWait, False, iWaitMs ) of
    WAIT_OBJECT_0: Exit;
    WAIT_OBJECT_0 + 1: if not GetExitCodeProcess( FProcess, iExitCode ) then iExitCode := cUnknownExitCode;
  else
    if sProblem = '' then sProblem := 'the shell closed its output but did not end';
  end;
  Queue(
    procedure
    begin
      FSession.HandleEnded( iExitCode, sProblem );
    end );

end;

procedure TConsoleUpdater.Execute;
begin

  NameThreadForDebugging( 'DDevExtensions Console updater' );
  try
    if DeliverOutput then DeliverEnd( FReader.Problem );
  except
    // Deliberately every exception, as in the reader: the end says why the output stopped
    on E: Exception do
      DeliverEnd( E.ClassName + ': ' + E.Message );
  end;

end;

{ TConsoleWriter }

constructor TConsoleWriter.Create( const AQueue: TThreadedQueue<TBytes>; const APipe: THandle );
begin

  inherited Create( True );
  FreeOnTerminate   := False;
  FQueue            := AQueue;
  FPipe             := APipe;

end;

procedure TConsoleWriter.Execute;
begin

  NameThreadForDebugging( 'DDevExtensions Console writer' );
  var naItem        : TBytes;
  while not Terminated and ( FQueue.PopItem( naItem ) = wrSignaled ) do
  begin
    var iOffset     := 0;
    var iWritten    : DWORD := 0;
    while iOffset < Length( naItem ) do
    begin
      // A failed write means the shell has gone: its end arrives through the reader
      if not WriteFile( FPipe, naItem[ iOffset ], DWORD( Length( naItem ) - iOffset ), iWritten, nil ) then Exit;
      Inc( iOffset, Integer( iWritten ) );
    end;
  end;

end;

{ TConsoleSession }

constructor TConsoleSession.Create( const AShell: TConsoleShell; const AOnOutput: TProc<string, Boolean>;
  const AOnEnded: TProc<Cardinal, string> );
begin

  inherited Create;
  if not Assigned( AOnOutput ) or not Assigned( AOnEnded ) then
    raise EArgumentNilException.Create( 'TConsoleSession needs both callbacks' );
  FShell            := AShell;
  FOnOutput         := AOnOutput;
  FOnEnded          := AOnEnded;
  FInputEncoding    := TEncoding.GetEncoding( GetOEMCP );

end;

destructor TConsoleSession.Destroy;
begin

  FDestroying       := True;
  // Ending the job ends every process in it, so both pipes normally break and both threads finish
  if FJob <> 0 then TerminateJobObject( FJob, cStoppedExitCode );
  if FQueue <> nil then FQueue.DoShutDown;
  // Lets a reader waiting for room go
  if FPending <> nil then FPending.Close;
  FinishThread( FWriter );
  FinishThread( FUpdater );
  FinishThread( FReader );
  FWriter.Free;
  FUpdater.Free;
  FReader.Free;
  FPending.Free;
  FQueue.Free;
  if FInput <> 0 then CloseHandle( FInput );
  if FOutput <> 0 then CloseHandle( FOutput );
  if FProcess <> 0 then CloseHandle( FProcess );
  if FJob <> 0 then CloseHandle( FJob );
  FInputEncoding.Free;
  inherited Destroy;

end;

procedure TConsoleSession.FinishThread( const AThread: TThread );
begin

  if ( AThread = nil ) or not AThread.Started then Exit;
  AThread.Terminate;
  // A thread not yet in its read or write when cancelled is caught at the next pass; its queued calls need no pump
  while WaitForSingleObject( AThread.Handle, 50 ) = WAIT_TIMEOUT do
    CancelSynchronousIo( AThread.Handle );

end;

procedure TConsoleSession.StartProcess( const ACommandLine, AFolder: string );
begin

  // Not inheritable: StartChildInJob makes the child's ends so only for its CreateProcess, and hands the child no
  // other handle of the IDE ( another process the IDE starts meanwhile may still take them, which is why the
  // destructor cancels the threads' I/O )
  var hChildInput   : THandle := 0;
  var hChildOutput  : THandle := 0;
  try
    if not CreatePipe( hChildInput, FInput, nil, 0 ) or not CreatePipe( FOutput, hChildOutput, nil, 0 ) then
      raise EConsoleError.CreateFmt( 'CreatePipe failed: %s', [ SysErrorMessage( Winapi.Windows.GetLastError ) ] );
    var sFolder     := '';
    if ( AFolder <> '' ) and TDirectory.Exists( AFolder ) then sFolder := AFolder;
    try
      var rChild    := StartChildInJob( ACommandLine, sFolder, ShellEnvironment( FShell ), hChildInput, hChildOutput, hChildOutput );
      FJob          := rChild.Job;
      FProcess      := rChild.Process;
    except
      on E: EChildProcessError do
        raise EConsoleError.Create( E.Message );
    end;
  finally
    // The child's ends: kept open here, the output would never end
    if hChildInput <> 0 then CloseHandle( hChildInput );
    if hChildOutput <> 0 then CloseHandle( hChildOutput );
  end;

end;

procedure TConsoleSession.Start( const AShellPath, AFolder: string );
begin

  // A failed start leaves its pipes open, so it counts as a run too
  if ( FJob <> 0 ) or ( FInput <> 0 ) then raise EConsoleError.Create( 'This console session has run already' );
  StartProcess( ShellCommandLine( FShell, AShellPath ), AFolder );
  FFolder           := AFolder;
  if ( FFolder = '' ) or not TDirectory.Exists( FFolder ) then FFolder := GetCurrentDir;
  // Push timeout 0: a full queue is refused at once, never waited on by the main thread
  FQueue            := TThreadedQueue<TBytes>.Create( cQueueDepth, 0, INFINITE );
  FPending          := TConsolePendingOutput.Create;
  FReader           := TConsoleReader.Create( FPending, FOutput, GetOEMCP );
  FUpdater          := TConsoleUpdater.Create( Self, FPending, FReader, FProcess );
  FWriter           := TConsoleWriter.Create( FQueue, FInput );
  FRunning          := True;
  FReader.Start;
  FUpdater.Start;
  FWriter.Start;

end;

procedure TConsoleSession.Enqueue( const AText: string );
begin

  var naBytes       := FInputEncoding.GetBytes( AText );
  // The code page's best fit would turn a character it lacks into ? or a look-alike, naming another path
  if FInputEncoding.GetString( naBytes ) <> AText then
    raise EConsoleError.CreateFmt( 'The command holds characters the console''s code page (%d) cannot carry',
      [ FInputEncoding.CodePage ] );
  case FQueue.PushItem( naBytes ) of
    wrSignaled: ;
    wrTimeout: raise EConsoleError.Create( 'The shell has not read the commands already sent' );
  else
    raise EConsoleError.Create( 'The console is shutting down' );
  end;

end;

procedure TConsoleSession.SendLine( const ALine: string );
begin

  if not FRunning then raise EConsoleError.Create( 'The console is not running' );
  // Queued first, so a command refused does not count as sent
  Enqueue( ALine + sLineBreak );
  FAtPrompt         := False;
  FEndsWithPrompt   := False;
  FLineSent         := True;

end;

function TConsoleSession.ClearsWindow( const ALine: string ): Boolean;
begin

  Result            := ( FEndsWithPrompt or not FLineSent ) and IsClearCommand( FShell, ALine );

end;

procedure TConsoleSession.Stop;
begin

  if FRunning and not TerminateJobObject( FJob, cStoppedExitCode ) then RaiseLastOSError;

end;

function TConsoleSession.ProgramsLeft: Boolean;
begin

  Result            := False;
  if FJob = 0 then Exit;
  var rIds          := Default( TJobProcessIds );
  if not QueryInformationJobObject( FJob, JobObjectBasicProcessIdList, @rIds, SizeOf( rIds ), nil ) and
    ( Winapi.Windows.GetLastError <> ERROR_MORE_DATA ) then
    RaiseLastOSError;
  var iShell        := GetProcessId( FProcess );
  var sConsoleHost  := TPath.Combine( SystemFolder, 'conhost.exe' );
  for var iIndex := 0 to Integer( rIds.NumberOfProcessIdsInList ) - 1 do
  begin
    var iId         := DWORD( rIds.ProcessIdList[ iIndex ] );
    if iId = iShell then Continue;
    var sExeName    : string;
    if ProcessExeName( iId, sExeName ) and SameFileName( sExeName, sConsoleHost ) then Continue;
    // One that has ended or is ending is not left.  The console host is often ending just now, and Windows may then
    // refuse its name with "access denied", as it does for a program that may not be asked and is there
    if ProcessIsRunning( iId ) then Exit( True );
  end;

end;

procedure TConsoleSession.HandlePending;
begin

  if FDestroying then Exit;
  var sText         : string;
  var bClear        : Boolean;
  if not FPending.Take( TConsoleUpdater.cUpdateLength, sText, bClear ) then Exit;
  if bClear then FTail := '';
  FTail             := PromptTail( FTail, sText );
  var sFolder       : string;
  FAtPrompt         := TryPromptFolder( FShell, FTail, sFolder );
  // cmd clears by itself when it is sent cls; PowerShell cannot, so there the Console must not miss a prompt
  FEndsWithPrompt   := FAtPrompt or ( ( FShell <> csCmd ) and TRegEx.IsMatch( FTail, 'PS [^<>|"*]+> $' ) );
  // A folder the prompt could not show leaves the last one known
  if sFolder <> '' then FFolder := sFolder;
  FOnOutput( sText, bClear );

end;

procedure TConsoleSession.HandleEnded( const AExitCode: Cardinal; const AProblem: string );
begin

  FRunning          := False;
  FAtPrompt         := False;
  // Reading stopped early ( a decode failure, or the output closed while the shell runs on ): nothing reads the shell
  // and Stop is no longer offered, so it and everything it started are ended now rather than left behind the IDE
  if ( AProblem <> '' ) and ( FJob <> 0 ) then TerminateJobObject( FJob, cStoppedExitCode );
  if not FDestroying then FOnEnded( AExitCode, AProblem );

end;

end.
