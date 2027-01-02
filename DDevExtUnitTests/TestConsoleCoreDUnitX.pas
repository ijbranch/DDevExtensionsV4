{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Console's engine without the IDE ( <c>ConsoleCore</c> ): shell names and command lines, the run command,
/// clearing commands, prompt reading, the history, the output decoder and buffer, the settings as stored, and sessions
/// against real shells.  Brought from Plus Pack's <c>PlusPack.Tests.ConsoleSession</c> with the code; its
/// <c>PlusPack.Tests.ConsoleSettings</c> ( an options store ) replaced by <c>TConsoleSettings.FromStored</c>, since
/// V4 keeps the settings in DDevExtensions' settings file.
/// </summary>
unit TestConsoleCoreDUnitX;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  ConsoleCore;

type
  /// <summary>The Console's rules, against hand-typed expected values.</summary>
  [TestFixture]
  TTestConsoleRules = class
  public
    /// <summary>Proves each shell's stored name, by hand, and that a stored name reads back in any case and with space
    /// around it; an unknown name reads as False and cmd, so a damaged setting falls back to cmd.</summary>
    [Test]
    procedure ShellKeys_RoundTrip_UnknownIsCmd;
    /// <summary>Proves the command lines that start each shell reading commands: cmd bare, both PowerShells with
    /// <c>-NoLogo -NoProfile -File -</c> ( which, unlike <c>-Command -</c>, prints its own prompt ), the program always
    /// quoted.</summary>
    [Test]
    procedure ShellCommandLine_IsExact;
    /// <summary>Proves the cmd run command: change drive and folder, then the quoted program, then the parameters as
    /// typed; no trailing space when there are none.</summary>
    [Test]
    procedure RunCommand_Cmd;
    /// <summary>Proves a program or a folder whose path could hold a variable ( two percent signs ) is refused for cmd,
    /// which would run another path; one sign is not, nor are the parameters, nor any path in PowerShell.</summary>
    [Test]
    procedure RunCommand_RefusesAVariableInAPathForCmd;
    /// <summary>Proves a network folder is refused for cmd, which cannot make one its current folder, so that Run in Console
    /// says so before the make; a program there with a local working folder is not, nor is either in PowerShell.</summary>
    [Test]
    procedure RunCommand_RefusesANetworkFolderForCmd;
    /// <summary>Proves the PowerShell run command: literal single-quoted paths with an embedded quote doubled ( the
    /// typographic one too ), the call operator, and the parameters after <c>--%</c> so PowerShell does not parse
    /// them.</summary>
    [Test]
    procedure RunCommand_PowerShell;
    /// <summary>Proves which typed commands only clear the window: <c>cls</c> in every shell ( any case, with space ),
    /// <c>clear</c> and <c>Clear-Host</c> only in PowerShell, and nothing that merely starts like one.</summary>
    [Test]
    procedure ClearCommands;
    /// <summary>Proves the cmd prompt is read for its folder ( a drive root, a folder, a UNC share ) and that text
    /// which is not a prompt ( no drive, a trailing space, a PowerShell prompt ) is not.</summary>
    [Test]
    procedure PromptFolder_Cmd;
    /// <summary>Proves a prompt whose folder the code page cannot show ( <c>?</c> for each letter ) is still a prompt, with
    /// no folder read from it: the console stayed busy there, and Run in Console never ran.</summary>
    [Test]
    procedure PromptFolder_NotShownByTheCodePage;
    /// <summary>Proves the PowerShell prompt the Console asks for is read for its folder, and that cmd's prompt or one
    /// without the trailing space is not.</summary>
    [Test]
    procedure PromptFolder_PowerShell;
    /// <summary>Proves the history keeps commands newest first, trimmed, ignores blanks, moves a repeat to the top
    /// instead of keeping two, treats a different case as a different command, and drops the oldest past 24.
    /// </summary>
    [Test]
    procedure History_Order_Repeats_Capacity;
    /// <summary>Proves line ends: CR LF stays, a lone LF gains a CR, several CRs before an LF are one line end, and a bell
    /// is dropped.</summary>
    [Test]
    procedure Decoder_LineEnds;
    /// <summary>Proves a CR at the end of one chunk pairs with an LF at the start of the next ( one line break, not two
    /// and not none ), and starts a new line when the next chunk starts with anything else.</summary>
    [Test]
    procedure Decoder_CRAcrossChunks;
    /// <summary>Proves a program that redraws its line with a lone CR shows each version on a line of its own instead of
    /// all run together, with no empty line when it starts with the CR or ends with a line end, wherever a chunk ends.
    /// </summary>
    [Test]
    procedure Decoder_LoneCRStartsANewLine;
    /// <summary>Proves backspaces are followed, not put into the text: the line is shown again as it then reads, the part
    /// before the backspaces kept, wherever a chunk ends; and backspaces with nothing written after them, or more of them
    /// than there are characters, do no harm.</summary>
    [Test]
    procedure Decoder_BackspaceShowsTheLineAgain;
    /// <summary>Proves a redrawn line longer than the decoder keeps starts a new line without its beginning, instead of
    /// reading past what is kept.</summary>
    [Test]
    procedure Decoder_BackspaceInAVeryLongLine;
    /// <summary>Proves a form feed ( cmd's <c>cls</c> ) sets the clear flag and keeps only the text after the last
    /// one, and that a chunk without one does not set it.</summary>
    [Test]
    procedure Decoder_FormFeedClears;
    /// <summary>Proves bytes are read in the given code page: 850's $82 is e acute and $9C the pound sign, by hand.
    /// </summary>
    [Test]
    procedure Decoder_OemCodePage;
    /// <summary>Proves a double-byte character ( code page 932 ) cut between two chunks comes out once, whole, in the
    /// second, instead of as two broken characters.</summary>
    [Test]
    procedure Decoder_DoubleByteAcrossChunks;
    /// <summary>Proves a byte count outside the buffer raises instead of reading past it.</summary>
    [Test]
    procedure Decoder_CountOutsideBuffer_Raises;
    /// <summary>Proves NUL characters and ANSI sequences are dropped wherever a chunk ends inside them: a colour, a
    /// title ended by a bell or by <c>ESC \</c>, a two-character one; and that a sequence broken off by a line end
    /// loses no more than its line, so one bad byte cannot silence the window.</summary>
    [Test]
    procedure Decoder_DropsNulAndEscapeSequences;
    /// <summary>Proves the pending output gives text back in order, in pieces no longer than asked, never cutting a line
    /// end or a surrogate pair in two, and is signalled only while something waits.</summary>
    [Test]
    procedure Pending_PiecesKeepOrderAndPairs;
    /// <summary>Proves a clearing piece drops what waits and is handed over once as a clear.</summary>
    [Test]
    procedure Pending_ClearDropsWhatWaits;
    /// <summary>Proves the pending output is bounded: a Put into a full one waits, goes on once room is made, and a
    /// waiting one is let go by Close, saying the text was not taken, so a session can be freed at any moment.
    /// </summary>
    [Test]
    procedure Pending_FullMakesPutWait;
    /// <summary>Proves the output buffer keeps everything up to its capacity ( Append says nothing was dropped ), and
    /// past it drops the oldest lines down to three quarters, cut at a line start, keeping the newest text and saying
    /// exactly how much it dropped; a capacity below 1,000 is refused.</summary>
    [Test]
    procedure OutputBuffer_CapsAtLineStart;
    /// <summary>Proves a UTF-8 character ( code page 65001 ) cut between two chunks, at each of its cut points, comes
    /// out once and whole instead of as replacement characters, while a stray continuation byte is not held back.
    /// </summary>
    [Test]
    procedure Decoder_Utf8AcrossChunks;
    /// <summary>Proves the unfinished line follows the last line break, grows by text without one, and is capped at its
    /// last 1,024 characters, so a progress line redrawn with lone CRs for hours stays small.</summary>
    [Test]
    procedure PromptTail_FollowsLastLineAndIsCapped;
    /// <summary>Proves a note is bracketed, ends its line, and starts a line of its own after an unfinished prompt,
    /// but adds no blank line after a finished one or at the start.</summary>
    [Test]
    procedure NoteText_OnALineOfItsOwn;
    /// <summary>Proves the defaults by hand: cmd, Consolas 10, light grey ( $CCCCCC ) on black.</summary>
    [Test]
    procedure Settings_Defaults;
    /// <summary>Proves stored settings are taken as stored when usable: each shell by its name ( in any case ), a font
    /// name trimmed, both size limits, and any colour.</summary>
    [Test]
    procedure Settings_FromStored_KeepsUsableValues;
    /// <summary>Proves each stored setting that cannot be used takes its default on its own: an unknown shell name, an
    /// empty or blank font name, a size one below the smallest or one above the largest, while the others are kept.
    /// </summary>
    [Test]
    procedure Settings_FromStored_ReplacesUnusableValues;
  end;

  /// <summary>The Console's session against real shells: output arrives, the prompt is followed, the exit code is
  /// reported, stopping ends what the shell started, and freeing a session delivers nothing more.</summary>
  [TestFixture]
  TTestConsoleSession = class
  private
    /// <summary>All output received.</summary>
    FOutput: string;
    /// <summary>The end was reported.</summary>
    FEnded: Boolean;
    /// <summary>The reported exit code.</summary>
    FExitCode: Cardinal;
    /// <summary>The reported reading problem.</summary>
    FProblem: string;
    /// <summary>How many times output was delivered.</summary>
    FDeliveries: Integer;
    /// <summary>The longest piece delivered at once, in characters.</summary>
    FLongest: Integer;
    /// <summary>A folder of the test's own.</summary>
    FFolder: string;
    /// <summary>Makes a session whose callbacks record into the fields.</summary>
    /// <param name="AShell">The shell.</param>
    /// <returns>The session, not started.</returns>
    function NewSession( const AShell: TConsoleShell ): TConsoleSession;
    /// <summary>Runs queued calls until a condition holds or the time is up.</summary>
    /// <param name="ACondition">The condition.</param>
    /// <param name="ATimeoutMs">The longest wait.</param>
    /// <returns>Whether the condition held.</returns>
    function PumpUntil( const ACondition: TFunc<Boolean>; const ATimeoutMs: Cardinal = 15000 ): Boolean;
  public
    /// <summary>Clears the record and makes the folder.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Deletes the folder and clears the record.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Proves cmd starts in the given folder ( its prompt shows it ), runs a command whose output arrives,
    /// follows <c>cd</c> to the parent, and reports the exit code given to <c>exit</c>, after which it is not running.
    /// </summary>
    [Test]
    procedure Cmd_RunsFollowsFolderAndReportsExit;
    /// <summary>Proves a program that writes far faster than the window can show neither floods the main thread nor
    /// grows without bound: with the main thread busy for a second one call is waiting, not thousands, each call
    /// carries a limited piece, and Stop then ends the run promptly.</summary>
    [Test]
    procedure Flood_OneCallWaiting_StopIsPrompt;
    /// <summary>Proves nothing is lost or reordered by the bounded buffer: a file larger than it arrives whole, every
    /// line in order, and the end is reported only after the last of it.</summary>
    [Test]
    procedure Flood_ArrivesWholeThenTheEnd;
    /// <summary>Proves the run ends when the shell does, with its last output and exit code, although a program it left
    /// behind still holds the output pipe; that the session says a program is left; and that freeing the session ends
    /// it.</summary>
    [Test]
    procedure Exit_EndsRunWhileProgramHoldsPipe;
    /// <summary>Proves the run ends when the shell does although a program it left behind writes without a pause: the
    /// session used to see only that text, and went on as if the shell ran.  The shell's own last line still arrives.</summary>
    [Test]
    procedure Exit_EndsRunWhileProgramKeepsWriting;
    /// <summary>Proves a session whose shell left nothing behind says so, so the Console does not warn for nothing.
    /// After a silent command the end is reported at once, while the console host, which is in the job too, still runs:
    /// it is no program the shell started.</summary>
    /// <param name="ACommand">The command that ends the shell.</param>
    [Test]
    [NamedTestCase( 'Exit', 'exit' )]
    [NamedTestCase( 'AfterASilentCommand', 'ping -n 3 127.0.0.1 >nul & exit' )]
    procedure Exit_NothingLeft( const ACommand: string );
    /// <summary>Proves a session can be freed while the output flood has filled the buffer ( its reader waiting for
    /// room ) and a call is waiting for the main thread: promptly, and delivering nothing.</summary>
    [Test]
    procedure Free_DuringFlood_DeliversNothing;
    /// <summary>Proves a program started from PowerShell that asks twice gets the two lines typed and nothing else: its
    /// second question waits for the user instead of being answered by a prompt command.</summary>
    [Test]
    procedure PowerShell_ProgramGetsOnlyTypedLines;
    /// <summary>Proves a block typed over several lines in PowerShell runs, and the prompt comes back after it.
    /// </summary>
    [Test]
    procedure PowerShell_BlockOverSeveralLines;
    /// <summary>Proves Windows PowerShell shows the typed command, runs it, shows the prompt with its folder, and
    /// reports its exit code.</summary>
    [Test]
    procedure WindowsPowerShell_EchoesRunsAndPrompts;
    /// <summary>Proves Windows PowerShell looks for modules in its own folders, not in the module path the IDE
    /// inherited.  An IDE started from PowerShell 7 has that one's, whose modules Windows PowerShell cannot load: it
    /// warned about PSReadline at every start, and built-in commands failed.  A module that fails to load stands in for
    /// PowerShell 7's.</summary>
    [Test]
    procedure WindowsPowerShell_IgnoresInheritedModulePath;
    /// <summary>Proves Stop ends the shell AND the program it is running ( a long ping ), reported with exit code 1:
    /// the job takes the whole tree, so nothing is left running behind the IDE.</summary>
    [Test]
    procedure Stop_EndsShellAndItsChildren;
    /// <summary>Proves sending to a session not started, or one that has ended, raises; and starting a session twice
    /// raises.</summary>
    [Test]
    procedure WrongState_Raises;
    /// <summary>Proves freeing a running session returns promptly and delivers nothing, during the free or after:
    /// output already queued ( cmd's banner ) and the end never reach a caller that is tearing down.</summary>
    [Test]
    procedure Free_WhileRunning_DeliversNothingMore;
    /// <summary>Proves a shell program that does not exist fails to start with an error naming CreateProcess, and the
    /// session can still be freed.</summary>
    [Test]
    procedure Start_MissingProgram_Raises;
    /// <summary>Proves a command holding a character the console's code page cannot carry is refused before it is
    /// sent or shown, instead of reaching the shell with the character turned into a look-alike.</summary>
    [Test]
    procedure SendLine_CharacterOutsideCodePage_Raises;
    /// <summary>Proves the shells are never looked for in the current folder or through a relative PATH entry: a
    /// planted <c>pwsh.exe</c> there is not found, and Windows PowerShell comes from the system folder.</summary>
    [Test]
    procedure FindShell_IgnoresCurrentFolder;
    /// <summary>Proves an app execution alias, as the Microsoft Store's PowerShell 7 has, is found, although it cannot be
    /// opened as a file, while a folder and a link to nothing of that name are passed over for the next folder of
    /// <c>PATH</c>.  The alias is made here, so no installed one is needed.</summary>
    [Test]
    procedure FindShell_FindsAnAppExecutionAlias;
    /// <summary>Proves the PowerShell 7 installed here starts in the Console's job, answers a command, and ends with the
    /// session.  It is the Store's alias where that is how it was installed; without PowerShell 7 the test says so and
    /// proves nothing.</summary>
    [Test]
    procedure PowerShell7_RunsACommandAndEndsWithTheSession;
    /// <summary>Proves the prompt is still recognised after PowerShell has moved to a network folder, so the Console is not
    /// taken as busy there; without the computer's own administrative share the test says so and proves nothing.
    /// </summary>
    [Test]
    procedure PowerShell_NetworkFolderPromptIsRecognised;
    /// <summary>Proves <c>cls</c> is the Console's to handle before the first prompt and at one, and is the program's own
    /// input while a program is asking for some.</summary>
    [Test]
    procedure ClearCommand_IsInputForARunningProgram;
    /// <summary>Proves <c>cls</c> clears at a PowerShell prompt that shares its line with a program's last output, and at
    /// one in a place that is no folder ( the registry ): PowerShell was sent it and cannot clear the window.</summary>
    [Test]
    procedure ClearCommand_AtAnyPowerShellPrompt;
    /// <summary>Proves a shell that stops reading ( busy with a program that never reads its input ) makes commands
    /// sent after the pipe and the queue are full be refused at once, saying the shell has not read them, instead of
    /// blocking the IDE's main thread; and that the shell can still be stopped.</summary>
    [Test]
    procedure SendLine_ShellNotReading_QueueFullRefused;
    /// <summary>Proves a <c>PROMPT</c> of the user's own does not reach cmd: the prompt was then never recognised, so Run in Console
    /// said the console was busy for good.  The other variables still arrive.</summary>
    [ Test ]
    procedure Cmd_OwnPromptIsNotInherited;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.Diagnostics, System.UITypes, System.SyncObjs, System.Generics.Collections,
  System.RegularExpressions, Winapi.Windows, Winapi.TlHelp32;

{ TTestConsoleRules }

procedure TTestConsoleRules.ShellKeys_RoundTrip_UnknownIsCmd;
begin

  Assert.AreEqual( 'cmd', ShellKey( csCmd ), False );
  Assert.AreEqual( 'powershell', ShellKey( csWindowsPowerShell ), False );
  Assert.AreEqual( 'pwsh', ShellKey( csPowerShell ), False );
  var eShell        : TConsoleShell;
  Assert.IsTrue( TryShellFromKey( ' PWSH ', eShell ) );
  Assert.AreEqual( csPowerShell, eShell );
  Assert.IsTrue( TryShellFromKey( 'powershell', eShell ) );
  Assert.AreEqual( csWindowsPowerShell, eShell );
  eShell            := csPowerShell;
  Assert.IsFalse( TryShellFromKey( 'bash', eShell ) );
  Assert.AreEqual( csCmd, eShell );

end;

procedure TTestConsoleRules.ShellCommandLine_IsExact;
begin

  Assert.AreEqual( '"C:\W\cmd.exe"', ShellCommandLine( csCmd, 'C:\W\cmd.exe' ), False );
  Assert.AreEqual( '"C:\P S\powershell.exe" -NoLogo -NoProfile -File -',
    ShellCommandLine( csWindowsPowerShell, 'C:\P S\powershell.exe' ), False );
  Assert.AreEqual( '"C:\P\pwsh.exe" -NoLogo -NoProfile -File -', ShellCommandLine( csPowerShell, 'C:\P\pwsh.exe' ),
    False );

end;

procedure TTestConsoleRules.RunCommand_Cmd;
begin

  Assert.AreEqual( 'cd /d "D:\My App" && "D:\My App\Win64\Debug\App.exe" -x "two words"',
    RunProgramCommand( csCmd, 'D:\My App\Win64\Debug\App.exe', '-x "two words"', 'D:\My App' ), False );
  Assert.AreEqual( 'cd /d "D:\A" && "D:\A\B.exe"', RunProgramCommand( csCmd, 'D:\A\B.exe', '  ', 'D:\A' ), False );

end;

procedure TTestConsoleRules.RunCommand_RefusesAVariableInAPathForCmd;
begin

  Assert.WillRaise(
    procedure
    begin
      RunProgramCommand( csCmd, 'D:\100%TEMP%x\App.exe', '', 'D:\Work' );
    end, EConsoleError, 'program' );
  Assert.WillRaise(
    procedure
    begin
      RunProgramCommand( csCmd, 'D:\App.exe', '', 'D:\%a%' );
    end, EConsoleError, 'folder' );
  Assert.AreEqual( 'cd /d "D:\50%" && "D:\50%\B.exe" -t %TEMP%', RunProgramCommand( csCmd, 'D:\50%\B.exe', '-t %TEMP%',
    'D:\50%' ), False );
  Assert.Contains( RunProgramCommand( csPowerShell, 'D:\%a%\B.exe', '', 'D:\%a%' ), 'D:\%a%\B.exe', False );

end;

procedure TTestConsoleRules.RunCommand_RefusesANetworkFolderForCmd;
begin

  for var sFolder in TArray<string>.Create( '\\srv\share\App', '//srv/share', '\\?\D:\App' ) do
  begin
    var sMessage    := '';
    try
      CheckRunProgramPaths( csCmd, 'D:\App.exe', sFolder );
    except
      on E: EConsoleError do
        sMessage    := E.Message;
    end;
    Assert.Contains( sMessage, sFolder, False, 'Not refused: ' + sFolder );
    Assert.WillRaise(
      procedure
      begin
        RunProgramCommand( csCmd, 'D:\App.exe', '', sFolder );
      end, EConsoleError, sFolder );
  end;
  Assert.AreEqual( 'cd /d "D:\A" && "\\srv\share\B.exe"', RunProgramCommand( csCmd, '\\srv\share\B.exe', '', 'D:\A' ), False );
  Assert.AreEqual( 'Set-Location -LiteralPath ''\\srv\share'' -ErrorAction Stop; & ''\\srv\share\B.exe''',
    RunProgramCommand( csWindowsPowerShell, '\\srv\share\B.exe', '', '\\srv\share' ), False );

end;

procedure TTestConsoleRules.RunCommand_PowerShell;
begin

  Assert.AreEqual( 'Set-Location -LiteralPath ''D:\Bob''''s'' -ErrorAction Stop; & ''D:\Bob''''s\App.exe'' --% -x $y ' +
    '"two words"', RunProgramCommand( csWindowsPowerShell, 'D:\Bob''s\App.exe', '-x $y "two words"', 'D:\Bob''s' ),
    False );
  Assert.AreEqual( 'Set-Location -LiteralPath ''D:\A'' -ErrorAction Stop; & ''D:\A\B.exe''',
    RunProgramCommand( csPowerShell, 'D:\A\B.exe', '', 'D:\A' ), False );
  // PowerShell reads a typographic apostrophe ( U+2019 ) as a quote too, so it is doubled like one
  Assert.AreEqual( 'Set-Location -LiteralPath ''D:\Bob'#$2019#$2019's'' -ErrorAction Stop; & ''D:\Bob'#$2019#$2019
    + 's\X.exe''', RunProgramCommand( csPowerShell, 'D:\Bob'#$2019's\X.exe', '', 'D:\Bob'#$2019's' ), False );

end;

procedure TTestConsoleRules.ClearCommands;
begin

  Assert.IsTrue( IsClearCommand( csCmd, 'cls' ) );
  Assert.IsTrue( IsClearCommand( csCmd, '  CLS ' ) );
  Assert.IsFalse( IsClearCommand( csCmd, 'clear' ) );
  Assert.IsFalse( IsClearCommand( csCmd, 'Clear-Host' ) );
  Assert.IsFalse( IsClearCommand( csCmd, 'cls2' ) );
  Assert.IsTrue( IsClearCommand( csWindowsPowerShell, 'cls' ) );
  Assert.IsTrue( IsClearCommand( csWindowsPowerShell, 'clear' ) );
  Assert.IsTrue( IsClearCommand( csPowerShell, 'clear-host' ) );
  Assert.IsFalse( IsClearCommand( csPowerShell, 'Clear-Hostx' ) );

end;

procedure TTestConsoleRules.PromptFolder_Cmd;
begin

  var sFolder       : string;
  Assert.IsTrue( TryPromptFolder( csCmd, 'C:\>', sFolder ) );
  Assert.AreEqual( 'C:\', sFolder, False );
  Assert.IsTrue( TryPromptFolder( csCmd, 'd:\Work Area\x>', sFolder ) );
  Assert.AreEqual( 'd:\Work Area\x', sFolder, False );
  Assert.IsTrue( TryPromptFolder( csCmd, '\\server\share\dir>', sFolder ) );
  Assert.AreEqual( '\\server\share\dir', sFolder, False );
  Assert.IsFalse( TryPromptFolder( csCmd, 'hello>', sFolder ) );
  Assert.AreEqual( '', sFolder, False );
  Assert.IsFalse( TryPromptFolder( csCmd, 'C:\x> ', sFolder ) );
  Assert.IsFalse( TryPromptFolder( csCmd, 'PS C:\x> ', sFolder ) );

end;

procedure TTestConsoleRules.PromptFolder_NotShownByTheCodePage;
begin

  var sFolder       : string := 'x';
  Assert.IsTrue( TryPromptFolder( csCmd, 'C:\Work\???>', sFolder ) );
  Assert.AreEqual( '', sFolder, False );
  sFolder           := 'x';
  Assert.IsTrue( TryPromptFolder( csPowerShell, 'PS C:\???\Sub> ', sFolder ) );
  Assert.AreEqual( '', sFolder, False );
  Assert.IsFalse( TryPromptFolder( csCmd, 'Continue?>', sFolder ) );

end;

procedure TTestConsoleRules.PromptFolder_PowerShell;
begin

  var sFolder       : string;
  Assert.IsTrue( TryPromptFolder( csWindowsPowerShell, 'PS C:\Users\Me> ', sFolder ) );
  Assert.AreEqual( 'C:\Users\Me', sFolder, False );
  Assert.IsTrue( TryPromptFolder( csPowerShell, 'PS \\srv\share> ', sFolder ) );
  Assert.AreEqual( '\\srv\share', sFolder, False );
  Assert.IsTrue( TryPromptFolder( csPowerShell, 'PS Microsoft.PowerShell.Core\FileSystem::\\srv\share\a b> ', sFolder ) );
  Assert.AreEqual( '\\srv\share\a b', sFolder, False );
  Assert.IsFalse( TryPromptFolder( csPowerShell, 'PS HKLM:\Software> ', sFolder ) );
  Assert.IsFalse( TryPromptFolder( csPowerShell, 'C:\Users\Me>', sFolder ) );
  Assert.IsFalse( TryPromptFolder( csPowerShell, 'PS C:\Users\Me>', sFolder ) );

end;

procedure TTestConsoleRules.History_Order_Repeats_Capacity;
begin

  var oHistory      := TConsoleHistory.Create;
  try
    oHistory.Add( ' dir ' );
    oHistory.Add( '' );
    oHistory.Add( '   ' );
    oHistory.Add( 'ver' );
    oHistory.Add( 'DIR' );
    Assert.AreEqual( 3, Length( oHistory.Items ) );
    Assert.AreEqual( 'DIR', oHistory.Items[ 0 ], False );
    Assert.AreEqual( 'ver', oHistory.Items[ 1 ], False );
    Assert.AreEqual( 'dir', oHistory.Items[ 2 ], False );
    oHistory.Add( 'dir' );
    Assert.AreEqual( 3, Length( oHistory.Items ) );
    Assert.AreEqual( 'dir', oHistory.Items[ 0 ], False );
    Assert.AreEqual( 'DIR', oHistory.Items[ 1 ], False );
    for var iI := 1 to 30 do
      oHistory.Add( 'c' + iI.ToString );
    Assert.AreEqual( 24, Length( oHistory.Items ) );
    Assert.AreEqual( 'c30', oHistory.Items[ 0 ], False );
    Assert.AreEqual( 'c7', oHistory.Items[ 23 ], False );
  finally
    oHistory.Free;
  end;

end;

/// <summary>The bytes of an ASCII text.</summary>
/// <param name="AText">The text.</param>
/// <returns>Its bytes.</returns>
function AsciiBytes( const AText: string ): TBytes;
begin

  Result            := TEncoding.ASCII.GetBytes( AText );

end;

procedure TTestConsoleRules.Decoder_LineEnds;
begin

  var oDecoder      := TConsoleTextDecoder.Create( 850 );
  try
    var bClear      : Boolean;
    var naBytes     := AsciiBytes( 'a'#13#10'b'#10'c'#13#13#10'd'#7'e'#10#10 );
    Assert.AreEqual( 'a'#13#10'b'#13#10'c'#13#10'de'#13#10#13#10, oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    Assert.IsFalse( bClear );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_CRAcrossChunks;
begin

  var oDecoder      := TConsoleTextDecoder.Create( 850 );
  try
    var bClear      : Boolean;
    var naBytes     := AsciiBytes( 'one'#13 );
    Assert.AreEqual( 'one', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    naBytes         := AsciiBytes( #10'two'#13 );
    Assert.AreEqual( #13#10'two', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    naBytes         := AsciiBytes( 'x' );
    Assert.AreEqual( #13#10'x', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
  finally
    oDecoder.Free;
  end;

end;

/// <summary>Decodes a text cut in two at every place, and checks each result.</summary>
/// <param name="AText">The text as the program writes it, ASCII.</param>
/// <param name="AExpected">The text the window is to show.</param>
procedure CheckDecodedAtEveryCut( const AText, AExpected: string );
begin

  for var iCut := 0 to Length( AText ) do
  begin
    var oDecoder    := TConsoleTextDecoder.Create( 850 );
    try
      var bClear    : Boolean;
      var naFirst   := AsciiBytes( Copy( AText, 1, iCut ) );
      var naRest    := AsciiBytes( Copy( AText, iCut + 1 ) );
      var sText     := oDecoder.Decode( naFirst, Length( naFirst ), bClear );
      sText         := sText + oDecoder.Decode( naRest, Length( naRest ), bClear );
      Assert.AreEqual( AExpected, sText, False, Format( 'Cut after %d', [ iCut ] ) );
    finally
      oDecoder.Free;
    end;
  end;

end;

procedure TTestConsoleRules.Decoder_LoneCRStartsANewLine;
begin

  CheckDecodedAtEveryCut( 'Copy'#13#10#13'10%'#13'20%'#13'100%'#13#10'Done', 'Copy'#13#10'10%'#13#10'20%'#13#10'100%'#13#10'Done' );

end;

procedure TTestConsoleRules.Decoder_BackspaceShowsTheLineAgain;
begin

  CheckDecodedAtEveryCut( 'Done 1%'#8#8'2%'#8#8#13#10'x', 'Done 1%'#13#10'Done 2%'#13#10'x' );
  CheckDecodedAtEveryCut( #8'ab'#8#8#8#8'c', 'ab'#13#10'c' );

end;

procedure TTestConsoleRules.Decoder_BackspaceInAVeryLongLine;
begin

  var oDecoder      := TConsoleTextDecoder.Create( 850 );
  try
    var bClear      : Boolean;
    var sLong       := StringOfChar( 'a', 5000 );
    var naBytes     := AsciiBytes( sLong + #8'b' );
    Assert.AreEqual( sLong + #13#10'b', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    // The next line is followed from its start again
    naBytes         := AsciiBytes( #10'cd'#8'e' );
    Assert.AreEqual( #13#10'cd'#13#10'ce', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_FormFeedClears;
begin

  var oDecoder      := TConsoleTextDecoder.Create( 850 );
  try
    var bClear      : Boolean;
    var naBytes     := AsciiBytes( 'old'#12'mid'#12'new'#13#10 );
    Assert.AreEqual( 'new'#13#10, oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    Assert.IsTrue( bClear );
    naBytes         := AsciiBytes( 'more' );
    Assert.AreEqual( 'more', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    Assert.IsFalse( bClear );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_OemCodePage;
begin

  var oDecoder      := TConsoleTextDecoder.Create( 850 );
  try
    var bClear      : Boolean;
    var naBytes     : TBytes := [ Ord( 'c' ), Ord( 'a' ), Ord( 'f' ), $82, Ord( ' ' ), $9C ];
    Assert.AreEqual( 'caf'#$00E9' '#$00A3, oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_DoubleByteAcrossChunks;
begin

  // Code page 932: $82 $A0 is HIRAGANA LETTER A, U+3042
  var oDecoder      := TConsoleTextDecoder.Create( 932 );
  try
    var bClear      : Boolean;
    var naBytes     : TBytes := [ Ord( 'x' ), $82 ];
    Assert.AreEqual( 'x', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
    naBytes         := [ $A0, Ord( 'y' ) ];
    Assert.AreEqual( #$3042'y', oDecoder.Decode( naBytes, Length( naBytes ), bClear ), False );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_CountOutsideBuffer_Raises;
begin

  var oDecoder      := TConsoleTextDecoder.Create( 850 );
  try
    var naBytes     := AsciiBytes( 'ab' );
    Assert.WillRaise(
      procedure
      var
        bClear      : Boolean;
      begin
        oDecoder.Decode( naBytes, 3, bClear );
      end, EArgumentOutOfRangeException );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.OutputBuffer_CapsAtLineStart;
begin

  Assert.WillRaise(
    procedure
    begin
      TConsoleOutputBuffer.Create( 999 ).Free;
    end, EArgumentOutOfRangeException );
  var oBuffer       := TConsoleOutputBuffer.Create( 1000 );
  try
    // 99 lines of 10 characters ( 8 + CR LF ): 990, within the capacity
    for var iI := 1 to 99 do
      Assert.AreEqual( 0, oBuffer.Append( Format( 'L%.7d', [ iI ] ) + sLineBreak ), 'Dropped at line ' + iI.ToString );
    Assert.AreEqual( 990, Length( oBuffer.Text ) );
    var iDropped    := oBuffer.Append( Format( 'L%.7d', [ 100 ] ) + sLineBreak + 'tail' );
    var sText       := oBuffer.Text;
    Assert.AreEqual( 1004 - Length( sText ), iDropped );
    Assert.IsTrue( Length( sText ) <= 750, 'Kept ' + Length( sText ).ToString );
    Assert.StartsWith( 'L', sText, False );
    Assert.AreEqual( 0, ( Length( sText ) - Length( 'tail' ) ) mod 10, 'Not cut at a line start: ' +
      sText.Substring( 0, 12 ) );
    Assert.EndsWith( 'L0000100' + sLineBreak + 'tail', sText, False );
    oBuffer.Clear;
    Assert.AreEqual( '', oBuffer.Text, False );
  finally
    oBuffer.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_Utf8AcrossChunks;
begin

  // U+20AC ( euro, three bytes E2 82 AC ) and U+1F600 ( four bytes F0 9F 98 80 ), cut after every byte
  var naWhole       : TBytes := [ Ord( 'a' ), $E2, $82, $AC, $F0, $9F, $98, $80, Ord( 'z' ) ];
  for var iCut := 1 to Length( naWhole ) - 1 do
  begin
    var oDecoder    := TConsoleTextDecoder.Create( CP_UTF8 );
    try
      var bClear    : Boolean;
      var sText     := oDecoder.Decode( Copy( naWhole, 0, iCut ), iCut, bClear );
      var naRest    := Copy( naWhole, iCut, Length( naWhole ) - iCut );
      sText         := sText + oDecoder.Decode( naRest, Length( naRest ), bClear );
      Assert.AreEqual( 'a'#$20AC#$D83D#$DE00'z', sText, False, Format( 'Cut after byte %d', [ iCut ] ) );
    finally
      oDecoder.Free;
    end;
  end;
  // A continuation byte with no lead is not held back for ever: it comes out ( replaced ) at once
  var oDecoder      := TConsoleTextDecoder.Create( CP_UTF8 );
  try
    var bClear      : Boolean;
    Assert.AreEqual( #$FFFD'b', oDecoder.Decode( [ $82, Ord( 'b' ) ], 2, bClear ), False );
  finally
    oDecoder.Free;
  end;

end;

procedure TTestConsoleRules.Decoder_DropsNulAndEscapeSequences;
const
  cText             = 'a'#27'[31;1mred'#27'[0m'#0'b'#27']0;title'#7'c'#27']0;t2'#27'\d'#27'(Be'#27'7f'#27'[12'#13#10'g';
begin

  for var iCut := 1 to Length( cText ) - 1 do
  begin
    var oDecoder    := TConsoleTextDecoder.Create( 850 );
    try
      var bClear    : Boolean;
      var naFirst   := AsciiBytes( Copy( cText, 1, iCut ) );
      var naRest    := AsciiBytes( Copy( cText, iCut + 1 ) );
      var sText     := oDecoder.Decode( naFirst, Length( naFirst ), bClear );
      sText         := sText + oDecoder.Decode( naRest, Length( naRest ), bClear );
      Assert.AreEqual( 'aredbcdef'#13#10'g', sText, False, Format( 'Cut after %d', [ iCut ] ) );
    finally
      oDecoder.Free;
    end;
  end;

end;

procedure TTestConsoleRules.Pending_PiecesKeepOrderAndPairs;
begin

  var oPending      := TConsolePendingOutput.Create;
  try
    var sText       : string;
    var bClear      : Boolean;
    Assert.IsFalse( oPending.Take( 4, sText, bClear ), 'Something waited in an empty buffer' );
    Assert.AreEqual( wrTimeout, oPending.Filled.WaitFor( 0 ) );
    Assert.IsTrue( oPending.Put( 'abc'#13#10, False ) );
    Assert.IsTrue( oPending.Put( 'de'#$D83D#$DE00'f', False ) );
    Assert.AreEqual( wrSignaled, oPending.Filled.WaitFor( 0 ) );
    // A piece of 4 would end between CR and LF, then between the two halves of the character
    for var sPiece in TArray<string>.Create( 'abc', #13#10'de', #$D83D#$DE00'f' ) do
    begin
      Assert.IsTrue( oPending.Take( 4, sText, bClear ) );
      Assert.AreEqual( sPiece, sText, False );
      Assert.IsFalse( bClear );
    end;
    Assert.IsFalse( oPending.Take( 4, sText, bClear ) );
    Assert.AreEqual( wrTimeout, oPending.Filled.WaitFor( 0 ), 'Still signalled when empty' );
  finally
    oPending.Free;
  end;

end;

procedure TTestConsoleRules.Pending_ClearDropsWhatWaits;
begin

  var oPending      := TConsolePendingOutput.Create;
  try
    var sText       : string;
    var bClear      : Boolean;
    oPending.Put( 'old', False );
    oPending.Put( '', True );
    Assert.AreEqual( wrSignaled, oPending.Filled.WaitFor( 0 ), 'A clear with no text was not signalled' );
    oPending.Put( 'new', False );
    Assert.IsTrue( oPending.Take( 100, sText, bClear ) );
    Assert.AreEqual( 'new', sText, False );
    Assert.IsTrue( bClear );
    oPending.Put( 'more', False );
    Assert.IsTrue( oPending.Take( 100, sText, bClear ) );
    Assert.IsFalse( bClear, 'Cleared twice' );
  finally
    oPending.Free;
  end;

end;

procedure TTestConsoleRules.Pending_FullMakesPutWait;
begin

  var oPending      := TConsolePendingOutput.Create( 10 );
  try
    var iTaken      := 0;
    var oThread     := TThread.CreateAnonymousThread(
      procedure
      begin
        while oPending.Put( '0123456789', False ) do
          TInterlocked.Increment( iTaken );
      end );
    oThread.FreeOnTerminate := False;
    try
      oThread.Start;
      Sleep( 300 );
      Assert.AreEqual( 1, TInterlocked.CompareExchange( iTaken, 0, 0 ), 'A full buffer took more' );
      var sText     : string;
      var bClear    : Boolean;
      Assert.IsTrue( oPending.Take( 10, sText, bClear ) );
      var rWatch    := TStopwatch.StartNew;
      while ( TInterlocked.CompareExchange( iTaken, 0, 0 ) < 2 ) and ( rWatch.ElapsedMilliseconds < 5000 ) do
        Sleep( 5 );
      Assert.AreEqual( 2, TInterlocked.CompareExchange( iTaken, 0, 0 ), 'Room did not let the next one in' );
    finally
      oPending.Close;
      oThread.WaitFor;
      oThread.Free;
    end;
    Assert.AreEqual( 2, iTaken, 'A closed buffer took text' );
  finally
    oPending.Free;
  end;

end;

procedure TTestConsoleRules.PromptTail_FollowsLastLineAndIsCapped;
begin

  Assert.AreEqual( 'C:\>', PromptTail( 'old', 'line one'#13#10'line two'#13#10'C:\>' ), False );
  Assert.AreEqual( 'C:\Fo', PromptTail( 'C:\', 'Fo' ), False );
  Assert.AreEqual( '', PromptTail( 'old', 'done'#13#10 ), False );
  var sLong         := PromptTail( StringOfChar( 'a', 2000 ), StringOfChar( 'b', 100 ) );
  Assert.AreEqual( cPromptTailLength, Length( sLong ) );
  Assert.AreEqual( StringOfChar( 'a', cPromptTailLength - 100 ) + StringOfChar( 'b', 100 ), sLong, False );

end;

procedure TTestConsoleRules.NoteText_OnALineOfItsOwn;
begin

  Assert.AreEqual( #13#10'[Stopped]'#13#10, ConsoleNoteText( 'C:\Proj>', '  Stopped ' ), False );
  Assert.AreEqual( '[Stopped]'#13#10, ConsoleNoteText( 'done'#13#10, 'Stopped' ), False );
  Assert.AreEqual( '[Stopped]'#13#10, ConsoleNoteText( '', 'Stopped' ), False );

end;

procedure TTestConsoleRules.Settings_Defaults;
begin

  var rSettings     := TConsoleSettings.Defaults;
  Assert.AreEqual( csCmd, rSettings.Shell );
  Assert.AreEqual( 'Consolas', rSettings.FontName, False );
  Assert.AreEqual( 10, rSettings.FontSize );
  Assert.AreEqual( Integer( $CCCCCC ), Integer( rSettings.TextColor ) );
  Assert.AreEqual( Integer( $000000 ), Integer( rSettings.BackColor ) );

end;

procedure TTestConsoleRules.Settings_FromStored_KeepsUsableValues;
begin

  var rSettings     := TConsoleSettings.FromStored( 'PWSH', '  Cascadia Mono ', 6, TColor( $00FF00 ),
    TColor( $112233 ) );
  Assert.AreEqual( csPowerShell, rSettings.Shell );
  Assert.AreEqual( 'Cascadia Mono', rSettings.FontName, False );
  Assert.AreEqual( 6, rSettings.FontSize );
  Assert.AreEqual( Integer( $00FF00 ), Integer( rSettings.TextColor ) );
  Assert.AreEqual( Integer( $112233 ), Integer( rSettings.BackColor ) );
  rSettings         := TConsoleSettings.FromStored( 'powershell', 'Lucida Console', 48, TColors.SysWindowText,
    TColors.SysWindow );
  Assert.AreEqual( csWindowsPowerShell, rSettings.Shell );
  Assert.AreEqual( 48, rSettings.FontSize );
  Assert.AreEqual( Integer( TColors.SysWindowText ), Integer( rSettings.TextColor ) );
  Assert.AreEqual( Integer( TColors.SysWindow ), Integer( rSettings.BackColor ) );

end;

procedure TTestConsoleRules.Settings_FromStored_ReplacesUnusableValues;
begin

  var rSettings     := TConsoleSettings.FromStored( 'bash', 'Courier New', 12, TColor( $010203 ), TColor( $040506 ) );
  Assert.AreEqual( csCmd, rSettings.Shell, 'Unknown shell' );
  Assert.AreEqual( 'Courier New', rSettings.FontName, False );
  Assert.AreEqual( 12, rSettings.FontSize );
  rSettings         := TConsoleSettings.FromStored( 'pwsh', '   ', 12, TColor( 0 ), TColor( 0 ) );
  Assert.AreEqual( csPowerShell, rSettings.Shell );
  Assert.AreEqual( 'Consolas', rSettings.FontName, False, 'Blank font name' );
  rSettings         := TConsoleSettings.FromStored( 'pwsh', '', 12, TColor( 0 ), TColor( 0 ) );
  Assert.AreEqual( 'Consolas', rSettings.FontName, False, 'Empty font name' );
  rSettings         := TConsoleSettings.FromStored( 'pwsh', 'Courier New', cMinConsoleFontSize - 1, TColor( 0 ),
    TColor( 0 ) );
  Assert.AreEqual( 10, rSettings.FontSize, 'Below the smallest size' );
  Assert.AreEqual( 'Courier New', rSettings.FontName, False );
  rSettings         := TConsoleSettings.FromStored( 'pwsh', 'Courier New', cMaxConsoleFontSize + 1, TColor( 0 ),
    TColor( 0 ) );
  Assert.AreEqual( 10, rSettings.FontSize, 'Above the largest size' );

end;

{ TTestConsoleSession }

/// <summary>The ids of the running processes with a given file name.</summary>
/// <param name="AExeName">The file name, such as <c>PING.EXE</c>, in any case.</param>
/// <returns>The ids of those this test program started, directly or through a shell; another program's are not ours to
/// count.</returns>
/// <exception cref="System.SysUtils.EOSError">Windows refuses the process snapshot.</exception>
function ProcessIds( const AExeName: string ): TArray<Cardinal>;
begin

  Result            := nil;
  var naNamed       : TArray<Cardinal> := nil;
  var oParents      := TDictionary<Cardinal, Cardinal>.Create;
  try
    var hSnapshot   := CreateToolhelp32Snapshot( TH32CS_SNAPPROCESS, 0 );
    if hSnapshot = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      var rEntry    := Default( TProcessEntry32 );
      rEntry.dwSize := SizeOf( rEntry );
      if Process32First( hSnapshot, rEntry ) then
        repeat
          oParents.AddOrSetValue( rEntry.th32ProcessID, rEntry.th32ParentProcessID );
          if SameText( rEntry.szExeFile, AExeName ) then naNamed := naNamed + [ rEntry.th32ProcessID ];
        until not Process32Next( hSnapshot, rEntry );
    finally
      CloseHandle( hSnapshot );
    end;
    for var iId in naNamed do
    begin
      // Windows reuses ids, so the parents of long-gone processes can form a ring: never more steps than processes
      var iParent   := iId;
      for var iStep := 1 to oParents.Count do
      begin
        if not oParents.TryGetValue( iParent, iParent ) then Break;
        if iParent = GetCurrentProcessId then
        begin
          Result    := Result + [ iId ];
          Break;
        end;
      end;
    end;
  finally
    oParents.Free;
  end;

end;

/// <summary>Whether a process id still names a running process.</summary>
/// <param name="AId">The id.</param>
/// <returns>True while it runs.</returns>
function ProcessRuns( const AId: Cardinal ): Boolean;
begin

  var hProcess      := OpenProcess( SYNCHRONIZE, False, AId );
  if hProcess = 0 then Exit( False );
  try
    Result          := WaitForSingleObject( hProcess, 0 ) = WAIT_TIMEOUT;
  finally
    CloseHandle( hProcess );
  end;

end;

procedure TTestConsoleSession.Setup;
begin

  FOutput           := '';
  FEnded            := False;
  FExitCode         := 0;
  FProblem          := '';
  FDeliveries       := 0;
  FLongest          := 0;
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtConsoleTest-' + TGUID.NewGuid.ToString.Substring( 1, 8 ) );
  TDirectory.CreateDirectory( FFolder );

end;

procedure TTestConsoleSession.TearDown;
begin

  if TDirectory.Exists( FFolder ) then TDirectory.Delete( FFolder, True );
  FOutput           := '';
  FProblem          := '';
  FFolder           := '';

end;

function TTestConsoleSession.NewSession( const AShell: TConsoleShell ): TConsoleSession;
begin

  Result            := TConsoleSession.Create( AShell,
    procedure( AText: string; AClear: Boolean )
    begin
      if AClear then FOutput := '';
      FOutput       := FOutput + AText;
      Inc( FDeliveries );
      if Length( AText ) > FLongest then FLongest := Length( AText );
    end,
    procedure( AExitCode: Cardinal; AProblem: string )
    begin
      FEnded        := True;
      FExitCode     := AExitCode;
      FProblem      := AProblem;
    end );

end;

function TTestConsoleSession.PumpUntil( const ACondition: TFunc<Boolean>; const ATimeoutMs: Cardinal ): Boolean;
begin

  var rWatch        := TStopwatch.StartNew;
  repeat
    CheckSynchronize( 20 );
    if ACondition then Exit( True );
  until rWatch.ElapsedMilliseconds > ATimeoutMs;
  Result            := False;

end;

procedure TTestConsoleSession.Cmd_RunsFollowsFolderAndReportsExit;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsFalse( oSession.AtPrompt, 'At the prompt before the shell printed one' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.EndsWith( FFolder + '>' ) end ),
      'No prompt for the folder: ' + FOutput );
    Assert.IsTrue( oSession.AtPrompt, 'The prompt was not seen' );
    // The command ( 6*7 ) and its output ( 42 ) differ, so the output is told apart from cmd writing the command back
    oSession.SendLine( 'set /a 6*7' );
    Assert.IsFalse( oSession.AtPrompt, 'Still at the prompt after a command was sent' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'set /a 6*7' + sLineBreak + '42' ) end
      ), 'No output: ' + FOutput );
    oSession.SendLine( 'cd ..' );
    var sParent     := ExcludeTrailingPathDelimiter( TPath.GetDirectoryName( FFolder ) );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := SameText( oSession.Folder, sParent ) end ),
      'The folder did not follow cd: ' + oSession.Folder );
    oSession.SendLine( 'exit 7' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end ), 'No end reported' );
    Assert.AreEqual( Cardinal( 7 ), FExitCode );
    Assert.AreEqual( '', FProblem, False );
    Assert.IsFalse( oSession.Running );
  finally
    oSession.Free;
  end;

end;

/// <summary>Writes a text file of numbered lines.</summary>
/// <param name="AFile">The file.</param>
/// <param name="ALines">How many lines.</param>
/// <returns>The file's text.</returns>
function WriteNumberedLines( const AFile: string; const ALines: Integer ): string;
begin

  var oText         := TStringBuilder.Create;
  try
    for var iI := 1 to ALines do
      oText.Append( Format( 'line %.7d of a big file', [ iI ] ) ).Append( sLineBreak );
    Result          := oText.ToString;
  finally
    oText.Free;
  end;
  TFile.WriteAllText( AFile, Result, TEncoding.ASCII );

end;

procedure TTestConsoleSession.Flood_OneCallWaiting_StopIsPrompt;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  WriteNumberedLines( TPath.Combine( FFolder, 'big.txt' ), 200000 );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end ), 'No prompt: ' + FOutput );
    oSession.SendLine( 'for /l %i in (1,1,1000) do @type big.txt' );
    Sleep( 1000 );
    // All that waited while the main thread was busy
    FDeliveries     := 0;
    CheckSynchronize;
    Assert.AreEqual( 1, FDeliveries, 'Calls waiting for the main thread' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FDeliveries >= 6 end ), 'The output stopped' );
    Assert.IsTrue( FLongest <= TConsoleUpdater.cUpdateLength, 'One piece held ' + FLongest.ToString );
    oSession.Stop;
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end, 5000 ), 'No end within 5 s of Stop' );
    Assert.AreEqual( Cardinal( 1 ), FExitCode );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.Flood_ArrivesWholeThenTheEnd;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  // 600,000 characters, more than twice what may wait
  var sFile         := WriteNumberedLines( TPath.Combine( FFolder, 'big.txt' ), 20000 );
  Assert.IsTrue( Length( sFile ) > 2 * TConsolePendingOutput.cDefaultCapacity, 'The file is too small to prove it' );
  var iLengthAtEnd  := -1;
  var oSession      := TConsoleSession.Create( csCmd,
    procedure( AText: string; AClear: Boolean )
    begin
      FOutput       := FOutput + AText;
    end,
    procedure( AExitCode: Cardinal; AProblem: string )
    begin
      FEnded        := True;
      iLengthAtEnd  := Length( FOutput );
    end );
  try
    oSession.Start( sPath, FFolder );
    oSession.SendLine( 'type big.txt& echo DDevLast& exit' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end, 30000 ), 'No end reported' );
    Assert.AreEqual( Length( FOutput ), iLengthAtEnd, 'Output came after the end' );
    Assert.IsTrue( FOutput.EndsWith( sFile + 'DDevLast' + sLineBreak ), 'The file did not arrive whole and in order' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.Exit_EndsRunWhileProgramHoldsPipe;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var naBefore      := ProcessIds( 'PING.EXE' );
  var naStarted     : TArray<Cardinal> := nil;
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    // The ping inherits the pipe as its error output
    oSession.SendLine( 'start /b ping -n 30 127.0.0.1 >nul' );
    Assert.IsTrue( PumpUntil(
      function: Boolean
      begin
        naStarted   := nil;
        for var iId in ProcessIds( 'PING.EXE' ) do
          if not TArray.Contains<Cardinal>( naBefore, iId ) then naStarted := naStarted + [ iId ];
        Result      := Length( naStarted ) = 1;
      end ), 'The ping did not start' );
    oSession.SendLine( 'echo DDevLast& exit 3' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end, 5000 ),
      'No end while the ping runs; the output: ' + FOutput );
    Assert.AreEqual( Cardinal( 3 ), FExitCode );
    Assert.AreEqual( '', FProblem, False );
    Assert.IsTrue( FOutput.EndsWith( 'DDevLast' + sLineBreak ), 'The last output is missing: ' + FOutput );
    Assert.IsFalse( oSession.Running );
    Assert.IsTrue( ProcessRuns( naStarted[ 0 ] ), 'The ping ended with the shell' );
    Assert.IsTrue( oSession.ProgramsLeft, 'The session does not know a program is left' );
  finally
    oSession.Free;
  end;
  var iPing         := naStarted[ 0 ];
  Assert.IsTrue( PumpUntil( function: Boolean begin Result := not ProcessRuns( iPing ) end, 5000 ),
    'The ping outlived the session' );

end;

procedure TTestConsoleSession.Exit_EndsRunWhileProgramKeepsWriting;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    // A step of 0: it never ends by itself
    oSession.SendLine( 'start /b cmd /d /c "for /L %i in (1,0,2) do @echo DDevTick"' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( sLineBreak + 'DDevTick' ) end ),
      'The program did not start: ' + FOutput );
    oSession.SendLine( 'echo DDevLast& exit 3' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end, 10000 ), 'No end while the program writes' );
    Assert.AreEqual( Cardinal( 3 ), FExitCode );
    Assert.AreEqual( '', FProblem, False );
    // The program's lines can stand around it, and between its characters and its line break
    Assert.IsTrue( FOutput.LastIndexOf( 'DDevLast' ) > FOutput.IndexOf( 'DDevLast& exit' ), 'The last output is missing' );
    Assert.IsTrue( oSession.ProgramsLeft, 'The session does not know a program is left' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.Exit_NothingLeft( const ACommand: string );
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var bLeft         := True;
  var oSession      : TConsoleSession := nil;
  // Asked inside the end callback, where the Console asks
  oSession          := TConsoleSession.Create( csCmd,
    procedure( AText: string; AClear: Boolean )
    begin
      FOutput       := FOutput + AText;
    end,
    procedure( AExitCode: Cardinal; AProblem: string )
    begin
      bLeft         := oSession.ProgramsLeft;
      FEnded        := True;
    end );
  try
    oSession.Start( sPath, FFolder );
    oSession.SendLine( ACommand );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end ), 'No end reported' );
    Assert.IsFalse( bLeft, 'A program is said to be left' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.Free_DuringFlood_DeliversNothing;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  WriteNumberedLines( TPath.Combine( FFolder, 'big.txt' ), 200000 );
  var oSession      := NewSession( csCmd );
  oSession.Start( sPath, FFolder );
  oSession.SendLine( 'type big.txt' );
  // Nothing is pumped: the buffer fills and one call waits
  Sleep( 1500 );
  var rWatch        := TStopwatch.StartNew;
  oSession.Free;
  Assert.IsTrue( rWatch.ElapsedMilliseconds < 15000, 'Freeing took ' + rWatch.ElapsedMilliseconds.ToString + ' ms' );
  PumpUntil( function: Boolean begin Result := False end, 300 );
  Assert.AreEqual( 0, FDeliveries );
  Assert.IsFalse( FEnded, 'The end was reported after the session was freed' );

end;

procedure TTestConsoleSession.PowerShell_ProgramGetsOnlyTypedLines;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'powershell.exe not found' );
  var oSession      := NewSession( csWindowsPowerShell );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 30000 ), 'No prompt: ' + FOutput );
    // The questions are put together, so they are told apart from the command written back
    oSession.SendLine( ( 'powershell -NoProfile -Command `[Console]::Write(``One`` + ``?``); ' +
      '$a = [Console]::ReadLine(); [Console]::Write(``Two`` + ``?``); $b = [Console]::ReadLine(); ' +
      '[Console]::WriteLine(``got[`` + $a + ``][`` + $b + ``]``)`' ).Replace( '`', #39 ) );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.EndsWith( 'One?' ) end, 30000 ),
      'The first question is missing: ' + FOutput );
    Assert.IsFalse( oSession.AtPrompt );
    oSession.SendLine( 'Ian' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'Two?' ) end, 30000 ),
      'The second question is missing: ' + FOutput );
    PumpUntil( function: Boolean begin Result := False end, 500 );
    Assert.EndsWith( 'Two?', FOutput, False, 'The second question was answered before the user did' );
    oSession.SendLine( 'Bob' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'got[Ian][Bob]' ) end, 30000 ),
      'Not the typed answers: ' + FOutput );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end ), 'The prompt did not return' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.PowerShell_BlockOverSeveralLines;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'powershell.exe not found' );
  var oSession      := NewSession( csWindowsPowerShell );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 30000 ), 'No prompt: ' + FOutput );
    oSession.SendLine( 'foreach ($x in 1..2) {' );
    oSession.SendLine( '"n" + $x' );
    oSession.SendLine( '}' );
    oSession.SendLine( '' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'n1'#13#10'n2'#13#10 ) end, 30000 ),
      'The block did not run: ' + FOutput );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end ), 'No prompt after it: ' + FOutput );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.WindowsPowerShell_EchoesRunsAndPrompts;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'powershell.exe not found' );
  var oSession      := NewSession( csWindowsPowerShell );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.EndsWith( 'PS ' + FFolder + '> ' ) end, 30000 ),
      'No prompt for the folder: ' + FOutput );
    oSession.SendLine( 'Write-Output ("DDev" + "Probe")' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'DDevProbe' + sLineBreak ) end,
      30000 ), 'No output: ' + FOutput );
    // The command itself is shown after the prompt, as cmd would show it
    Assert.Contains( FOutput, '> Write-Output ("DDev" + "Probe")' + sLineBreak );
    oSession.SendLine( 'exit 5' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end, 30000 ), 'No end reported' );
    Assert.AreEqual( Cardinal( 5 ), FExitCode );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.WindowsPowerShell_IgnoresInheritedModulePath;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'powershell.exe not found' );
  for var sModule in TArray<string>.Create( 'PSReadLine', 'Microsoft.PowerShell.Security' ) do
  begin
    var sModuleFolder := TPath.Combine( FFolder, 'Modules\' + sModule );
    TDirectory.CreateDirectory( sModuleFolder );
    TFile.WriteAllText( TPath.Combine( sModuleFolder, sModule + '.psd1' ), '@{ ModuleVersion = "9.0"; RootModule = "' +
      sModule + '.psm1"; FunctionsToExport = @(); CmdletsToExport = @( "Get-ExecutionPolicy" ) }' );
    TFile.WriteAllText( TPath.Combine( sModuleFolder, sModule + '.psm1' ), 'throw "not for this PowerShell"' );
  end;
  var sBefore       := GetEnvironmentVariable( 'PSModulePath' );
  if not SetEnvironmentVariable( 'PSModulePath', PChar( TPath.Combine( FFolder, 'Modules' ) + ';' + sBefore ) ) then
    RaiseLastOSError;
  try
    var oSession    := NewSession( csWindowsPowerShell );
    try
      oSession.Start( sPath, FFolder );
      Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.EndsWith( 'PS ' + FFolder + '> ' ) end,
        30000 ), 'No prompt for the folder: ' + FOutput );
      Assert.DoesNotContain( FOutput, 'PSReadline' );
      oSession.SendLine( 'Write-Output ("DDev" + [string](Get-ExecutionPolicy).GetType().Name)' );
      oSession.SendLine( 'exit 5' );
      Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end, 30000 ), 'No end reported' );
      Assert.Contains( FOutput, 'DDevExecutionPolicy' + sLineBreak );
    finally
      oSession.Free;
    end;
  finally
    if sBefore = '' then
      SetEnvironmentVariable( 'PSModulePath', nil )
    else
      SetEnvironmentVariable( 'PSModulePath', PChar( sBefore ) );
  end;

end;

procedure TTestConsoleSession.Stop_EndsShellAndItsChildren;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var naBefore      := ProcessIds( 'PING.EXE' );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    oSession.SendLine( 'ping -n 60 127.0.0.1' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( '127.0.0.1:' ) end ),
      'ping did not start: ' + FOutput );
    var naStarted   : TArray<Cardinal> := nil;
    for var iId in ProcessIds( 'PING.EXE' ) do
      if not TArray.Contains<Cardinal>( naBefore, iId ) then naStarted := naStarted + [ iId ];
    Assert.AreEqual( 1, Length( naStarted ), 'Expected exactly one new ping' );
    oSession.Stop;
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end ), 'No end reported' );
    Assert.AreEqual( Cardinal( 1 ), FExitCode );
    // The job ends each process on its own, so the shell's end can be reported a moment before the ping's
    var iPing       := naStarted[ 0 ];
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := not ProcessRuns( iPing ) end, 5000 ),
      'The ping the shell started is still running' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.SendLine_CharacterOutsideCodePage_Raises;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end ), 'No prompt: ' + FOutput );
    // A CJK character is in no single-byte OEM code page
    var bRaised     := False;
    try
      oSession.SendLine( 'echo DDevProbe '#$4E2D );
    except
      on E: EConsoleError do
      begin
        bRaised     := True;
        Assert.Contains( E.Message, 'code page' );
      end;
    end;
    Assert.IsTrue( bRaised, 'A character outside the code page was sent' );
    Assert.IsTrue( oSession.AtPrompt, 'A refused command counted as sent' );
    oSession.SendLine( 'echo DDevProbe ok' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'DDevProbe ok'#13#10 ) end ),
      'The next command did not run: ' + FOutput );
    Assert.DoesNotContain( FOutput, 'DDevProbe ?' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.FindShell_IgnoresCurrentFolder;
begin

  TFile.WriteAllText( TPath.Combine( FFolder, 'pwsh.exe' ), 'not a program' );
  var sOldFolder    := GetCurrentDir;
  var sOldPath      := GetEnvironmentVariable( 'PATH' );
  SetCurrentDir( FFolder );
  try
    SetEnvironmentVariable( 'PATH', PChar( '.;pwsh-folder;' + sOldPath ) );
    var sPath       : string;
    if FindShell( csPowerShell, sPath ) then
      Assert.IsFalse( SameText( ExtractFileDir( sPath ), FFolder ), 'pwsh.exe was taken from the current folder' );
    Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'Windows PowerShell not found' );
    var caSystem    : array[ 0..MAX_PATH ] of Char;
    GetSystemDirectory( caSystem, Length( caSystem ) );
    Assert.AreEqual( TPath.Combine( caSystem, 'WindowsPowerShell\v1.0\powershell.exe' ), sPath, True,
      'Not the system folder''s Windows PowerShell' );
  finally
    SetEnvironmentVariable( 'PATH', PChar( sOldPath ) );
    SetCurrentDir( sOldFolder );
  end;

end;

/// <summary>Makes an empty file that is a reparse point: a link, or a stand-in for a file kept elsewhere.</summary>
/// <param name="AFile">The file.</param>
/// <param name="ATag">The kind of reparse point.</param>
/// <param name="AData">What it holds.</param>
/// <exception cref="System.SysUtils.EOSError">Windows refuses it.</exception>
procedure MakeReparsePoint( const AFile: string; const ATag: DWORD; const AData: TBytes );
const
  FSCTL_SET_REPARSE_POINT = $000900A4;
  // Declared here because the RTL's own constant is marked as platform-specific and gives a warning
  OPEN_REPARSE_POINT = $00200000;
begin

  // The tag, the length of the data and two reserved bytes come first
  var naBuffer      : TBytes;
  SetLength( naBuffer, 8 + Length( AData ) );
  PDWORD( @naBuffer[ 0 ] )^ := ATag;
  PWord( @naBuffer[ 4 ] )^ := Length( AData );
  Move( AData[ 0 ], naBuffer[ 8 ], Length( AData ) );
  var hFile         := CreateFile( PChar( AFile ), GENERIC_WRITE, 0, nil, CREATE_NEW, OPEN_REPARSE_POINT, 0 );
  if hFile = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    var iReturned   : DWORD := 0;
    if not DeviceIoControl( hFile, FSCTL_SET_REPARSE_POINT, @naBuffer[ 0 ], Length( naBuffer ), nil, 0, iReturned, nil ) then
      RaiseLastOSError;
  finally
    CloseHandle( hFile );
  end;

end;

procedure TTestConsoleSession.FindShell_FindsAnAppExecutionAlias;
const
  IO_REPARSE_TAG_APPEXECLINK = $8000001B;
  // Microsoft's tag of a file kept elsewhere and never fetched: nothing here serves it
  IO_REPARSE_TAG_HSM = $C0000004;
begin

  var sFolderFirst  := TPath.Combine( FFolder, 'a-folder' );
  var sDeadLink     := TPath.Combine( FFolder, 'b-link' );
  var sAlias        := TPath.Combine( FFolder, 'c-alias' );
  TDirectory.CreateDirectory( TPath.Combine( sFolderFirst, 'pwsh.exe' ) );
  TDirectory.CreateDirectory( sDeadLink );
  TDirectory.CreateDirectory( sAlias );
  MakeReparsePoint( TPath.Combine( sDeadLink, 'pwsh.exe' ), IO_REPARSE_TAG_HSM, [ 1, 2, 3, 4 ] );
  var naAlias       : TBytes := [ 3, 0, 0, 0 ];
  naAlias           := naAlias + TEncoding.Unicode.GetBytes( 'No.Package'#0'No.Package!App'#0'C:\none\pwsh.exe'#0'0'#0 );
  MakeReparsePoint( TPath.Combine( sAlias, 'pwsh.exe' ), IO_REPARSE_TAG_APPEXECLINK, naAlias );
  Assert.IsFalse( TFile.Exists( TPath.Combine( sAlias, 'pwsh.exe' ) ), 'The RTL opens this alias, so it proves nothing' );
  var sOldPath      := GetEnvironmentVariable( 'PATH' );
  SetEnvironmentVariable( 'PATH', PChar( sFolderFirst + ';' + sDeadLink + ';' + sAlias ) );
  try
    var sPath       : string;
    Assert.IsTrue( FindShell( csPowerShell, sPath ), 'The alias was not found' );
    Assert.AreEqual( TPath.Combine( sAlias, 'pwsh.exe' ), sPath );
  finally
    SetEnvironmentVariable( 'PATH', PChar( sOldPath ) );
    // TearDown's delete reads what it deletes, and nothing can read these two
    Winapi.Windows.DeleteFile( PChar( TPath.Combine( sDeadLink, 'pwsh.exe' ) ) );
    Winapi.Windows.DeleteFile( PChar( TPath.Combine( sAlias, 'pwsh.exe' ) ) );
  end;

end;

procedure TTestConsoleSession.PowerShell7_RunsACommandAndEndsWithTheSession;
begin

  var sOldPath      := GetEnvironmentVariable( 'PATH' );
  // The Store's alias first, so it is the one tried where there is one
  SetEnvironmentVariable( 'PATH', PChar( GetEnvironmentVariable( 'LOCALAPPDATA' ) + '\Microsoft\WindowsApps;' + sOldPath ) );
  var sPath         : string;
  try
    if not FindShell( csPowerShell, sPath ) then
    begin
      Assert.Pass( 'PowerShell 7 is not installed here' );
      Exit;
    end;
  finally
    SetEnvironmentVariable( 'PATH', PChar( sOldPath ) );
  end;
  var iShell        : Cardinal := 0;
  var oSession      := NewSession( csPowerShell );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 60000 ), 'No prompt: ' + FOutput );
    oSession.SendLine( '"v" + $PSVersionTable.PSVersion.Major + "p" + $PID + "e"' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 30000 ), 'No answer: ' + FOutput );
    var rMatch      := TRegEx.Match( FOutput, '^v(\d+)p(\d+)e\r?$', [ roMultiLine ] );
    Assert.IsTrue( rMatch.Success, 'Not the answer from ' + sPath + ': ' + FOutput );
    Assert.IsTrue( rMatch.Groups[ 1 ].Value.ToInteger >= 7, FOutput );
    iShell          := Cardinal( rMatch.Groups[ 2 ].Value.ToInteger );
    Assert.IsTrue( ProcessRuns( iShell ), 'The shell''s id is not a running process' );
  finally
    oSession.Free;
  end;
  Assert.IsTrue( PumpUntil( function: Boolean begin Result := not ProcessRuns( iShell ) end, 5000 ),
    'PowerShell 7 outlived the session' );

end;

procedure TTestConsoleSession.PowerShell_NetworkFolderPromptIsRecognised;
begin

  var sShare        := '\\localhost\' + FFolder.Replace( ':', '$' );
  if not TDirectory.Exists( sShare ) then
  begin
    Assert.Pass( 'No administrative share here: ' + sShare );
    Exit;
  end;
  TFile.Copy( TPath.Combine( TPath.GetDirectoryName( GetEnvironmentVariable( 'ComSpec' ) ), 'whoami.exe' ),
    TPath.Combine( FFolder, 'App.exe' ) );
  var sPath         : string;
  Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'powershell.exe not found' );
  var oSession      := NewSession( csWindowsPowerShell );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 30000 ), 'No prompt: ' + FOutput );
    oSession.SendLine( RunProgramCommand( csWindowsPowerShell, TPath.Combine( sShare, 'App.exe' ), '', sShare ) );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 30000 ),
      'The prompt in a network folder is not recognised: ' + FOutput );
    Assert.AreEqual( sShare, oSession.Folder );
    // Without case: the account can be spelt otherwise than the variable ( ian, Ian )
    Assert.Contains( FOutput, '\' + GetEnvironmentVariable( 'USERNAME' ), True );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.ClearCommand_IsInputForARunningProgram;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( oSession.ClearsWindow( 'cls' ), 'Before the first prompt' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end ), 'No prompt: ' + FOutput );
    Assert.IsTrue( oSession.ClearsWindow( 'cls' ), 'At the prompt' );
    Assert.IsFalse( oSession.ClearsWindow( 'dir' ) );
    oSession.SendLine( 'set /p DDevAnswer=Name?' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.EndsWith( sLineBreak + 'Name?' ) end ),
      'No question: ' + FOutput );
    Assert.IsFalse( oSession.ClearsWindow( 'cls' ), 'Taken from the program asking' );
    oSession.SendLine( 'cls' );
    oSession.SendLine( 'echo got[%DDevAnswer%]' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'got[cls]' ) end ),
      'The program did not get it: ' + FOutput );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.ClearCommand_AtAnyPowerShellPrompt;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csWindowsPowerShell, sPath ), 'Windows PowerShell not found' );
  var oSession      := NewSession( csWindowsPowerShell );
  try
    oSession.Start( sPath, FFolder );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end ), 'No prompt: ' + FOutput );
    oSession.SendLine( '[Console]::Write( ''a'' + ''bc'' )' );
    Assert.IsFalse( oSession.ClearsWindow( 'cls' ), 'Sent, no prompt yet' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( 'abcPS ' ) and FOutput.EndsWith( '> ' ) end ),
      'No prompt after the text: ' + FOutput );
    Assert.IsTrue( oSession.ClearsWindow( 'cls' ), 'The prompt follows a program''s text' );
    oSession.SendLine( 'Set-Location HKCU:\Software' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.EndsWith( 'PS HKCU:\Software> ' ) end ),
      'No prompt in the registry: ' + FOutput );
    Assert.IsTrue( oSession.ClearsWindow( 'clear' ), 'In the registry' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.SendLine_ShellNotReading_QueueFullRefused;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  try
    oSession.Start( sPath, FFolder );
    oSession.SendLine( 'ping -n 60 127.0.0.1' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( '127.0.0.1:' ) end ),
      'ping did not start: ' + FOutput );
    // Long lines fill the pipe after a few; then the queue's 256 places fill
    var sLine         := 'rem ' + StringOfChar( 'x', 2000 );
    var sMessage      := '';
    var iSent         := 0;
    var rWatch        := TStopwatch.StartNew;
    while ( sMessage = '' ) and ( iSent < 1000 ) do
      try
        oSession.SendLine( sLine );
        Inc( iSent );
      except
        on E: EConsoleError do
          sMessage  := E.Message;
      end;
    Assert.AreEqual( 'The shell has not read the commands already sent', sMessage, False, 'Sent ' + iSent.ToString );
    Assert.IsTrue( iSent >= 256, 'Refused before the queue was full: ' + iSent.ToString );
    Assert.IsTrue( rWatch.ElapsedMilliseconds < 15000, 'Sending blocked for ' + rWatch.ElapsedMilliseconds.ToString + ' ms' );
    oSession.Stop;
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end ), 'No end reported after Stop' );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.WrongState_Raises;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  try
    Assert.WillRaise(
      procedure
      begin
        oSession.SendLine( 'echo x' );
      end, EConsoleError );
    oSession.Start( sPath, FFolder );
    Assert.WillRaise(
      procedure
      begin
        oSession.Start( sPath, FFolder );
      end, EConsoleError );
    oSession.SendLine( 'exit' );
    Assert.IsTrue( PumpUntil( function: Boolean begin Result := FEnded end ), 'No end reported' );
    Assert.WillRaise(
      procedure
      begin
        oSession.SendLine( 'echo x' );
      end, EConsoleError );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.Free_WhileRunning_DeliversNothingMore;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var oSession      := NewSession( csCmd );
  oSession.Start( sPath, FFolder );
  // Nothing is pumped, so cmd's banner and prompt are queued but not delivered when the session is freed; freeing
  // waits for the reader, and a main-thread wait runs queued calls, which must not reach the caller
  Sleep( 1500 );
  Assert.AreEqual( '', FOutput, False );
  var rWatch        := TStopwatch.StartNew;
  oSession.Free;
  Assert.IsTrue( rWatch.ElapsedMilliseconds < 15000, 'Freeing took ' + rWatch.ElapsedMilliseconds.ToString + ' ms' );
  // Anything still queued would arrive now
  PumpUntil( function: Boolean begin Result := False end, 300 );
  Assert.AreEqual( '', FOutput, False );
  Assert.IsFalse( FEnded, 'The end was reported after the session was freed' );

end;

procedure TTestConsoleSession.Start_MissingProgram_Raises;
begin

  var oSession      := NewSession( csCmd );
  try
    var sMessage    := '';
    try
      oSession.Start( TPath.Combine( FFolder, 'NoSuchShell.exe' ), FFolder );
    except
      on E: EConsoleError do
        sMessage    := E.Message;
    end;
    Assert.StartsWith( 'CreateProcess failed', sMessage, False );
    Assert.IsFalse( oSession.Running );
  finally
    oSession.Free;
  end;

end;

procedure TTestConsoleSession.Cmd_OwnPromptIsNotInherited;
begin

  var sPath         : string;
  Assert.IsTrue( FindShell( csCmd, sPath ), 'cmd.exe not found' );
  var sBefore       := GetEnvironmentVariable( 'PROMPT' );
  if not SetEnvironmentVariable( 'PROMPT', 'mine $$ ' ) then RaiseLastOSError;
  try
    var oSession    := NewSession( csCmd );
    try
      oSession.Start( sPath, FFolder );
      Assert.IsTrue( PumpUntil( function: Boolean begin Result := oSession.AtPrompt end, 5000 ), 'No prompt seen: ' + FOutput );
      oSession.SendLine( 'echo [%SystemRoot%]' );
      Assert.IsTrue( PumpUntil( function: Boolean begin Result := FOutput.Contains( sLineBreak + '[' +
              GetEnvironmentVariable( 'SystemRoot' ) + ']' ) end ), 'The environment did not arrive: ' + FOutput );
    finally
      oSession.Free;
    end;
  finally
    if sBefore = '' then
      SetEnvironmentVariable( 'PROMPT', nil )
    else
      SetEnvironmentVariable( 'PROMPT', PChar( sBefore ) );
  end;

end;

initialization
  TDUnitX.RegisterTestFixture( TTestConsoleRules );
  TDUnitX.RegisterTestFixture( TTestConsoleSession );

end.
