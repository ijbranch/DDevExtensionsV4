{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Activate Project add-in, by Jeremy North ( JED *}
{* Software ).  Written anew for Plus Pack ( PP.ActivateProjectSettings ),    *}
{* a later project, and moved here in 4.6.4; no code of XE Plus Pack's is     *}
{* used.                                                                      *}
{*                                                                            *}
{******************************************************************************}

unit ActivateProjectCore;

/// <summary>
/// The rules of Activate Project and of the project lists DDevExtensions draws, free of <c>ToolsAPI</c> so they are
/// tested outside the IDE: a project as a list shows it ( <see cref="TProjectEntry"/> ), finding a project again by
/// its file name, the settings and their defaults, the Switch Project popup's selection, layout, placing and keys,
/// where a project's picture comes from, the shortcut checks, and when an option moved to the Projects page can be
/// edited.  Taken from Plus Pack's <c>PP.ActivateProjectSettings</c>, with its registry storage replaced by the
/// published properties <c>ActivateProject.TActivateProjectConfig</c> streams to DDevExtensions' XML settings.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.SysUtils, System.Types;

const
  /// <summary>The picture sizes the Switch Project popup offers, in pixels ( XE Plus Pack's eight ).</summary>
  cIconSizes        : array[ 0..7 ] of Integer = ( 16, 32, 48, 64, 96, 128, 176, 256 );
  /// <summary>The picture size when none is stored: XE Plus Pack's default.</summary>
  cDefaultIconSize  = 48;
  /// <summary>The fewest buttons a row of the Switch Project popup may hold.</summary>
  cMinButtonsPerRow = 1;
  /// <summary>The most buttons a row of the Switch Project popup may hold.</summary>
  cMaxButtonsPerRow = 20;
  /// <summary>The buttons per row when none is stored: XE Plus Pack's default.</summary>
  cDefaultButtonsPerRow = 7;
  /// <summary>The name, without extension, of the picture file a project's folder may hold for its button.</summary>
  cPreviewFileName  = 'SwitchProject';
  /// <summary>The picture files looked for beside a project, in order; the first that exists is used.</summary>
  cPreviewExtensions: array[ 0..2 ] of string = ( '.png', '.jpg', '.bmp' );

type
  /// <summary>The four commands Activate Project offers, each with its own shortcut.</summary>
  TActivateProjectCommand = (
    /// <summary>Activate Project...: the list of the group's projects.</summary>
    apcActivate,
    /// <summary>Switch Project: opens the popup, or steps to the next project in it.</summary>
    apcSwitchNext,
    /// <summary>Switch Project, backwards: opens the popup, or steps to the previous project in it.</summary>
    apcSwitchPrior,
    /// <summary>Create preview from clipboard...: saves the clipboard's picture beside the active project.</summary>
    apcCreatePreview );

const
  /// <summary>Each command's name, as the menu, the Key Bindings page and its warnings show it.</summary>
  cCommandNames     : array[ TActivateProjectCommand ] of string = ( 'Activate Project', 'Switch Project',
    'Switch Project (backwards)', 'Create preview from clipboard' );

type
  /// <summary>Activate Project's settings ( XE Plus Pack's General and Keys pages in one ).  The setters keep every
  /// value within what the popup can use, so a value edited by hand in the settings file is corrected as it is read.
  /// </summary>
  TActivateProjectSettings = class
  private
    /// <summary>Backing field for <see cref="IconSize"/>.</summary>
    FIconSize: Integer;
    /// <summary>Backing field for <see cref="ButtonsPerRow"/>.</summary>
    FButtonsPerRow: Integer;
    /// <summary>Backing field for <see cref="ShortCuts"/>.</summary>
    FShortCuts: array[ TActivateProjectCommand ] of TShortCut;
    /// <summary>Stores a picture size, snapped to the nearest offered one.</summary>
    /// <param name="AValue">A size in pixels.</param>
    procedure SetIconSize( const AValue: Integer );
    /// <summary>Stores the buttons per row, kept within <see cref="cMinButtonsPerRow"/> to
    /// <see cref="cMaxButtonsPerRow"/>.</summary>
    /// <param name="AValue">The number asked for.</param>
    procedure SetButtonsPerRow( const AValue: Integer );
    /// <summary>A command's shortcut.</summary>
    /// <param name="ACommand">The command.</param>
    /// <returns>The shortcut; 0 for none.</returns>
    function GetShortCut( const ACommand: TActivateProjectCommand ): TShortCut;
    /// <summary>Stores a command's shortcut as it is: <see cref="BindableShortCut"/> decides whether it is bound.
    /// </summary>
    /// <param name="ACommand">The command.</param>
    /// <param name="AValue">The shortcut; 0 for none.</param>
    procedure SetShortCut( const ACommand: TActivateProjectCommand; const AValue: TShortCut );
  public
    /// <summary>Creates the settings with their defaults.</summary>
    constructor Create;
    /// <summary>Sets every setting to its default: 48-pixel pictures, seven to a row, Ctrl+Alt+Shift+D and
    /// Ctrl+Alt+Shift+B to switch, and no shortcut to activate or to create a preview ( XE Plus Pack's Ctrl+Alt+A is
    /// GExperts' Insert Date/Time, its Ctrl+Alt+Shift+S Refactoring Light's Change Signature ).</summary>
    procedure SetDefaults;
    /// <summary>Copies every setting from another.</summary>
    /// <param name="ASource">The settings to copy.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">ASource is nil.</exception>
    procedure Assign( const ASource: TActivateProjectSettings );
    /// <summary>A command's shortcut when it may be bound: none for a shortcut that would run while typing ( see
    /// <see cref="IsUsableShortCut"/> ), which only a hand-edited settings file can hold.</summary>
    /// <param name="ACommand">The command.</param>
    /// <returns>The shortcut, or 0.</returns>
    function BindableShortCut( const ACommand: TActivateProjectCommand ): TShortCut;
    /// <summary>A command's default shortcut.</summary>
    /// <param name="ACommand">The command.</param>
    /// <returns>The shortcut; 0 for Activate and Create preview, which have none.</returns>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">ACommand is a command this routine does not
    /// know ( one added to the type without a default here ).</exception>
    class function DefaultShortCut( const ACommand: TActivateProjectCommand ): TShortCut; static;
    /// <summary>The offered picture size nearest a value; between two, the smaller.</summary>
    /// <param name="AValue">A size in pixels.</param>
    /// <returns>One of <see cref="cIconSizes"/>.</returns>
    class function NearestIconSize( const AValue: Integer ): Integer; static;
    /// <summary>The size of the pictures on the Switch Project popup, one of <see cref="cIconSizes"/>.</summary>
    property IconSize: Integer read FIconSize write SetIconSize;
    /// <summary>The most buttons on one row of the Switch Project popup.</summary>
    property ButtonsPerRow: Integer read FButtonsPerRow write SetButtonsPerRow;
    /// <summary>Each command's shortcut; 0 for none.</summary>
    property ShortCuts[ const ACommand: TActivateProjectCommand ]: TShortCut read GetShortCut write SetShortCut;
  end;

  /// <summary>The selection on the Switch Project popup, which steps round the group's projects as Alt+Tab steps
  /// round windows.</summary>
  TSwitchSelection = record
    /// <summary>The number of projects.</summary>
    Count: Integer;
    /// <summary>The selected project's index, or -1 when there are none.</summary>
    Index: Integer;
    /// <summary>Starts a selection one step from the active project: the next one going forwards, the previous one
    /// going backwards, as Alt+Tab starts at the window after the current one.  With no active project it starts
    /// at the first ( forwards ) or the last ( backwards ).</summary>
    /// <param name="ACount">The number of projects.</param>
    /// <param name="AActiveIndex">The active project's index; any value outside 0 to <c>ACount - 1</c> when none is
    /// active.</param>
    /// <param name="AForward">Step forwards ( Switch next ) or backwards ( Switch prior ).</param>
    /// <returns>The selection; its index is -1 when <c>ACount</c> is 0.</returns>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">ACount is negative.</exception>
    class function Start( const ACount, AActiveIndex: Integer; const AForward: Boolean ): TSwitchSelection; static;
    /// <summary>Selects the next project, from the last back to the first; nothing happens with no projects.</summary>
    procedure Next;
    /// <summary>Selects the previous project, from the first round to the last; nothing happens with no projects.
    /// </summary>
    procedure Prior;
  end;

  /// <summary>Where a project's button picture comes from.</summary>
  TProjectPictureKind = (
    /// <summary>No picture: the button shows the project's initial.</summary>
    ppkNone,
    /// <summary>A <c>SwitchProject</c> picture file beside the project.</summary>
    ppkFile,
    /// <summary>The main icon of the project's built executable.</summary>
    ppkExeIcon );

  /// <summary>A project's button picture: its kind and the file it is read from.</summary>
  TProjectPicture = record
    /// <summary>Where the picture comes from.</summary>
    Kind: TProjectPictureKind;
    /// <summary>The picture file or the executable; empty for <c>ppkNone</c>.</summary>
    FileName: string;
  end;

  /// <summary>One project as DDevExtensions' project lists show it ( the Activate Project list, the Switch Project
  /// popup, Switch Project for File ).  It holds the project's file name, never the IDE's project object: the
  /// project is found again by that name ( <see cref="IndexOfProjectFile"/> ) when it is chosen.</summary>
  TProjectEntry = record
    /// <summary>The project file's full path.</summary>
    FileName: string;
    /// <summary>The IDE's personality name, such as <c>Delphi.Personality</c>.</summary>
    Personality: string;
    /// <summary>Where the project's picture comes from.</summary>
    Picture: TProjectPicture;
    /// <summary>The project's name: its file name without folder or extension.</summary>
    /// <returns>Such as <c>DDevExtensions</c>.</returns>
    function Name: string;
  end;

  /// <summary>Looks up a project-file macro that <see cref="TryExpandProjectMacros"/> does not know itself, such as
  /// an environment variable.</summary>
  /// <param name="AName">The macro's name, without <c>$(</c> and <c>)</c>.</param>
  /// <param name="AValue">The macro's value; undefined when the result is False.</param>
  /// <returns>True when the macro has a value.</returns>
  TMacroResolver = reference to function( const AName: string; out AValue: string ): Boolean;

  /// <summary>Whether an option moved to the Projects page can be edited there.</summary>
  TMovedOptionState = (
    /// <summary>It can.</summary>
    mosEditable,
    /// <summary>The feature that owns it is switched off by <c>DDevExtensions.DisabledFeatures</c>: its stored value
    /// is kept, and cannot be changed this session.</summary>
    mosFeatureOff,
    /// <summary>The feature works only in the 32-bit IDE: the value is kept for it, and cannot be changed here.
    /// </summary>
    mosNotOnWin64 );

/// <summary>A project's name as the project lists show it: its file name without folder or extension.</summary>
/// <param name="AFileName">The project file's path.</param>
/// <returns>Such as <c>DDevExtensions</c>; empty for an empty path.</returns>
function ProjectDisplayName( const AFileName: string ): string;

/// <summary>Finds a project again by its file name among a group's projects ( case ignored, as Windows does ), the one
/// way DDevExtensions' project lists set the active project.  Plus Pack's live test found that the project
/// <c>IOTAProjectGroup.FindProject</c> returns never became active, while the group's own did.</summary>
/// <param name="AFileNames">The group's project file names, in the group's order.</param>
/// <param name="AFileName">The project's file name, as it was when the list was made.</param>
/// <returns>Its index, or -1 when it is no longer in the group.</returns>
function IndexOfProjectFile( const AFileNames: TArray<string>; const AFileName: string ): Integer;

/// <summary>An environment variable, for a project macro the expansion does not know itself.</summary>
/// <param name="AName">The variable's name.</param>
/// <param name="AValue">Its value; empty when the result is False.</param>
/// <returns>True when it is set and not empty.</returns>
function EnvironmentMacro( const AName: string; out AValue: string ): Boolean;

/// <summary>Expands the MSBuild macros in a project's output folder: <c>$(Platform)</c>, <c>$(Config)</c>,
/// <c>$(ProjectName)</c> / <c>$(MSBuildProjectName)</c>, <c>$(ProjectDir)</c> and <c>$(MSBuildProjectDirectory)</c>
/// from the arguments, any other through <c>AOtherMacros</c>.  Macro names are matched without regard to case.
/// </summary>
/// <param name="AText">The text to expand.</param>
/// <param name="APlatform">The project's active platform, such as Win64.</param>
/// <param name="AConfig">The project's active configuration, such as Release.</param>
/// <param name="AProjectFile">The project file's full path.</param>
/// <param name="AOtherMacros">Looks up any other macro; nil when there are none.</param>
/// <param name="AExpanded">The expanded text; undefined when the result is False.</param>
/// <returns>False when a macro has no value or is not closed.</returns>
function TryExpandProjectMacros( const AText, APlatform, AConfig, AProjectFile: string;
  const AOtherMacros: TMacroResolver; out AExpanded: string ): Boolean;

/// <summary>Works out where a project's built executable is: its output folder with the macros expanded for the
/// project's active platform and configuration, relative to the project's folder unless absolute, and the project's
/// name with <c>.exe</c>.  The file need not exist.</summary>
/// <param name="AProjectFile">The project file's full path.</param>
/// <param name="AOutputDir">The output folder as the project options hold it; empty for the project's folder.</param>
/// <param name="APlatform">The project's active platform, such as Win64.</param>
/// <param name="AConfig">The project's active configuration, such as Release.</param>
/// <param name="AOtherMacros">Looks up any macro other than the project's own; nil when there are none.</param>
/// <param name="AExePath">The executable's full path; undefined when the result is False.</param>
/// <returns>False when the output folder holds a macro with no value, or, once expanded, a character no path may.
/// </returns>
function TryResolveExePath( const AProjectFile, AOutputDir, APlatform, AConfig: string;
  const AOtherMacros: TMacroResolver; out AExePath: string ): Boolean;

/// <summary>Finds a project's button picture: <c>SwitchProject.png</c>, <c>.jpg</c> or <c>.bmp</c> beside the
/// project, in that order, else the built executable when it exists.</summary>
/// <param name="AProjectFile">The project file's full path.</param>
/// <param name="AExePath">The executable's full path ( see <see cref="TryResolveExePath"/> ); empty when unknown.
/// </param>
/// <returns>The picture; <c>ppkNone</c> when there is none.</returns>
function FindProjectPicture( const AProjectFile, AExePath: string ): TProjectPicture;

/// <summary>The modifier keys a shortcut holds down.</summary>
/// <param name="AShortCut">The shortcut.</param>
/// <returns>Shift, Ctrl and Alt as the shortcut has them.</returns>
function ShortCutModifiers( const AShortCut: TShortCut ): TShiftState;

/// <summary>Whether letting go of keys chooses the selected project, as letting go of Alt does with Alt+Tab: it does
/// once any of the modifiers held when the popup opened is no longer held.  With none held at the start ( the popup
/// opened from the menu ), only a click, Enter or Space chooses.</summary>
/// <param name="AHeldAtOpen">The modifiers ( Shift, Ctrl, Alt ) of the opening shortcut still held as it opened.
/// </param>
/// <param name="AHeldNow">The modifiers held now.</param>
/// <returns>True when the selection is to be chosen.</returns>
function ReleaseChooses( const AHeldAtOpen, AHeldNow: TShiftState ): Boolean;

/// <summary>A project's personality as the Activate Project list shows it: the part of the IDE's personality name
/// before its first dot.</summary>
/// <param name="APersonality">The IDE's name, such as <c>Delphi.Personality</c>.</param>
/// <returns>Such as <c>Delphi</c>; the whole name when it has no dot.</returns>
function PersonalityCaption( const APersonality: string ): string;

/// <summary>The number of rows the Switch Project popup needs.</summary>
/// <param name="ACount">The number of projects.</param>
/// <param name="AButtonsPerRow">The most buttons on a row.</param>
/// <returns>At least 1, so the popup never has no height.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AButtonsPerRow is below 1.</exception>
function RowsFor( const ACount, AButtonsPerRow: Integer ): Integer;

/// <summary>The next offered picture size below a size, for a popup too large for its monitor.</summary>
/// <param name="ASize">A size in pixels.</param>
/// <returns>The largest of <see cref="cIconSizes"/> below it; the smallest when none is.</returns>
function SmallerIconSize( const ASize: Integer ): Integer;

/// <summary>Finds two commands given the same shortcut ( none counts as no shortcut, so two without one do not
/// clash ).</summary>
/// <param name="AShortCuts">Each command's shortcut; 0 for none.</param>
/// <param name="AFirst">The first command of the clash; -1 when the result is False.</param>
/// <param name="ASecond">The later command with the same shortcut; -1 when the result is False.</param>
/// <returns>True when two commands share a shortcut.</returns>
function FindDuplicateShortCut( const AShortCuts: array of TShortCut; out AFirst, ASecond: Integer ): Boolean;

/// <summary>Whether a shortcut can be given to a command: none, a function key, or a key with Ctrl or Alt.  Any
/// other key with only Shift, or with no modifier, would run the command while typing in the editor.</summary>
/// <param name="AShortCut">The shortcut.</param>
/// <returns>True when it is none, a function key ( F1 to F24 ), or holds Ctrl or Alt.</returns>
function IsUsableShortCut( const AShortCut: TShortCut ): Boolean;

/// <summary>Checks the four Activate Project shortcuts as the Key Bindings page saves them: each is none, a function
/// key or holds Ctrl or Alt, and no two are the same.</summary>
/// <param name="AShortCuts">Each command's shortcut; 0 for none.</param>
/// <param name="ACommand">The command whose shortcut is the first problem; undefined when there is none.</param>
/// <returns>The first problem, as the warning says it; empty when the shortcuts can be saved.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AShortCuts does not hold one shortcut per command.
/// </exception>
function ActivateShortCutProblem( const AShortCuts: array of TShortCut; out ACommand: TActivateProjectCommand )
  : string;

/// <summary>Whether an option moved to the Projects page can be edited there.</summary>
/// <param name="AFeatureRunning">True when the feature that owns the option is started this session.</param>
/// <param name="AOnlyWin32">True for an option that works only in the 32-bit IDE.</param>
/// <param name="AWin64IDE">True in the 64-bit IDE.</param>
/// <returns>The state: a feature switched off comes first, since then nothing of it runs in either IDE.</returns>
function MovedOptionState( const AFeatureRunning, AOnlyWin32, AWin64IDE: Boolean ): TMovedOptionState;

/// <summary>The hint a moved option's control shows when it cannot be edited.</summary>
/// <param name="AState">The option's state.</param>
/// <returns>The hint; empty for <c>mosEditable</c>.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AState is a state this routine does not know.
/// </exception>
function MovedOptionHint( const AState: TMovedOptionState ): string;

const
  /// <summary>The Switch Project popup's margin round its buttons, in pixels.</summary>
  cSwitchMargin     = 10;
  /// <summary>The gap between two of the popup's buttons, in pixels.</summary>
  cSwitchSpacing    = 6;
  /// <summary>The padding round a button's picture, in pixels.</summary>
  cSwitchTilePad    = 8;
  /// <summary>The height of a button's name line, in pixels.</summary>
  cSwitchNameHeight = 18;
  /// <summary>The height of the popup's header ( the selected project's name and folder ), in pixels.</summary>
  cSwitchHeaderHeight = 58;
  /// <summary>The narrowest the popup's client area is made, in pixels.</summary>
  cSwitchMinPopupWidth = 320;

type
  /// <summary>What a key pressed on the Switch Project popup does.</summary>
  TSwitchKeyAction = (
    /// <summary>Nothing: the key is left to the form.</summary>
    skaNone,
    /// <summary>Selects the next project.</summary>
    skaNext,
    /// <summary>Selects the prior project.</summary>
    skaPrior,
    /// <summary>Closes the popup without choosing.</summary>
    skaCancel,
    /// <summary>Chooses the selected project.</summary>
    skaChoose );

  /// <summary>The Switch Project popup's size and the place of its buttons, worked out free of any window so it can
  /// be tested: the popup sizes itself and hit-tests clicks from this.</summary>
  TSwitchLayout = record
    /// <summary>The picture size, in pixels: the one asked for, or smaller so the popup fits.</summary>
    IconSize: Integer;
    /// <summary>The number of buttons on a full row.</summary>
    Columns: Integer;
    /// <summary>A button's width, in pixels.</summary>
    TileWidth: Integer;
    /// <summary>A button's height, in pixels.</summary>
    TileHeight: Integer;
    /// <summary>The left edge of every row, in pixels: the rows are centred.</summary>
    RowLeft: Integer;
    /// <summary>The popup's client width, in pixels.</summary>
    ClientWidth: Integer;
    /// <summary>The popup's client height, in pixels.</summary>
    ClientHeight: Integer;
    /// <summary>Lays the popup out on a monitor: no more buttons on a row than the monitor's work area holds ( at
    /// least one ), then, while the popup ( with its frame ) is still taller or wider than the work area, the next
    /// smaller picture size, down to the smallest offered.  A row takes more buttons again as they get smaller.</summary>
    /// <param name="AArea">The monitor's work area.</param>
    /// <param name="AFrameWidth">The window frame's width beyond the client area, in pixels.</param>
    /// <param name="AFrameHeight">The window frame's height beyond the client area, in pixels.</param>
    /// <param name="ACount">The number of projects shown.</param>
    /// <param name="AColumns">The most buttons a row may hold, at least one.</param>
    /// <param name="AIconSize">The picture size asked for.</param>
    /// <returns>The layout.</returns>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AColumns is below one.</exception>
    class function Compute( const AArea: TRect; const AFrameWidth, AFrameHeight, ACount, AColumns, AIconSize: Integer )
      : TSwitchLayout; static;
    /// <summary>A button's place: row by row, left to right, below the header.</summary>
    /// <param name="AIndex">The project's index.</param>
    /// <returns>The button's rectangle in client coordinates.</returns>
    function TileRect( const AIndex: Integer ): TRect;
    /// <summary>The button under a point.</summary>
    /// <param name="APoint">The point in client coordinates.</param>
    /// <param name="ACount">The number of projects shown.</param>
    /// <returns>The project's index, or -1 when no button is there ( the gaps between buttons included ).</returns>
    function TileAt( const APoint: TPoint; const ACount: Integer ): Integer;
  end;

/// <summary>Where the Switch Project popup goes: centred over a rectangle ( the IDE's main window, or the work area
/// when there is none ), then moved, as far as it can be, inside the work area.</summary>
/// <param name="ACentreOn">The rectangle to centre on.</param>
/// <param name="AArea">The monitor's work area.</param>
/// <param name="AWidth">The popup's width, frame included.</param>
/// <param name="AHeight">The popup's height, frame included.</param>
/// <returns>The popup's top-left corner; the work area's top-left when the popup is larger than it.</returns>
function SwitchPopupOrigin( const ACentreOn, AArea: TRect; const AWidth, AHeight: Integer ): TPoint;

/// <summary>What a key pressed on the open Switch Project popup does: the next or prior shortcut ( when it has one;
/// Shift, Ctrl and Alt alone count ), else Esc cancels, Enter or Space chooses, Right and Tab step forwards, Left and
/// Shift+Tab backwards.</summary>
/// <param name="AKey">The virtual key; not 0.</param>
/// <param name="AShift">The shift state as the key came.</param>
/// <param name="ANextShortCut">The shortcut that steps forwards; 0 for none.</param>
/// <param name="APriorShortCut">The shortcut that steps backwards; 0 for none.</param>
/// <returns>The action; <c>skaNone</c> for any other key.</returns>
function SwitchKeyAction( const AKey: Word; const AShift: TShiftState; const ANextShortCut, APriorShortCut: TShortCut )
  : TSwitchKeyAction;

const
  /// <summary>The largest side a project picture file may claim, in pixels.  <c>Vcl.Imaging.pngimage</c> takes the
  /// size from a PNG's header and allocates width times height bytes before reading the pixels: a damaged header ( up
  /// to 65535 a side ) makes that run out of memory, or overflow <c>Integer</c> into a block too small for the pixels
  /// written into it.</summary>
  cMaxPictureSide   = 4096;
  /// <summary>How many bytes from the start of a PNG file <c>PngHeaderTooLarge</c> needs: the signature, then the
  /// first chunk's length, type and the two sizes.</summary>
  cPngSizeHeaderLength = 24;

/// <summary>Says whether the start of a PNG file claims a picture larger than any project picture, so it is refused
/// before <c>TPngImage</c> allocates for it.</summary>
/// <param name="AHeader">The first bytes of the file.</param>
/// <returns>True when the first chunk is <c>IHDR</c> and its width or height is above <c>cMaxPictureSide</c>.  False
/// for anything else, a header too short or a different first chunk included: <c>TPngImage</c> refuses those itself.
/// </returns>
function PngHeaderTooLarge( const AHeader: TBytes ): Boolean;

/// <summary>The size a picture is saved at as a project's preview: its own, or, when either side is above the largest
/// picture size the Switch Project popup offers, scaled down to that size with its shape kept.  The popup never draws
/// it larger, and a screenshot of several monitors can be wider than <see cref="cMaxPictureSide"/>, which the popup
/// refuses.</summary>
/// <param name="AWidth">The picture's width, in pixels.</param>
/// <param name="AHeight">The picture's height, in pixels.</param>
/// <returns>The size, each side at least one pixel.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A side is below one.</exception>
function PreviewSize( const AWidth, AHeight: Integer ): TSize;

implementation

uses
  System.IOUtils, System.Math, System.UITypes,
  Vcl.Menus,
  DirMacros;

{ TActivateProjectSettings }

constructor TActivateProjectSettings.Create;
begin
  inherited Create;
  SetDefaults;
end;

procedure TActivateProjectSettings.SetDefaults;
begin
  FIconSize         := cDefaultIconSize;
  FButtonsPerRow    := cDefaultButtonsPerRow;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
    FShortCuts[ Command ] := DefaultShortCut( Command );
end;

procedure TActivateProjectSettings.Assign( const ASource: TActivateProjectSettings );
begin
  if ASource = nil then
    raise EArgumentNilException.Create( 'TActivateProjectSettings.Assign: no settings to copy' );
  FIconSize         := ASource.FIconSize;
  FButtonsPerRow    := ASource.FButtonsPerRow;
  FShortCuts        := ASource.FShortCuts;
end;

class function TActivateProjectSettings.DefaultShortCut( const ACommand: TActivateProjectCommand ): TShortCut;
begin
  case ACommand of
    // None: XE Plus Pack's Ctrl+Alt+A is GExperts' Insert Date/Time ( ledger, Shortcut audit )
    apcActivate:
      Result        := 0;
    apcSwitchNext:
      Result        := scCtrl or scAlt or scShift or Ord( 'D' );
    // Plus Pack's: XE Plus Pack's Ctrl+Alt+Shift+F is Refactoring Light's Unit References
    apcSwitchPrior:
      Result        := scCtrl or scAlt or scShift or Ord( 'B' );
    // None: XE Plus Pack's Ctrl+Alt+Shift+S is Refactoring Light's Change Signature
    apcCreatePreview:
      Result        := 0;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Activate Project command %d has no default', [ Ord( ACommand ) ] );
  end;
end;

class function TActivateProjectSettings.NearestIconSize( const AValue: Integer ): Integer;
begin
  Result            := cIconSizes[ 0 ];
  for var Size in cIconSizes do
    if Abs( Size - AValue ) < Abs( Result - AValue ) then
      Result        := Size;
end;

procedure TActivateProjectSettings.SetIconSize( const AValue: Integer );
begin
  FIconSize         := NearestIconSize( AValue );
end;

procedure TActivateProjectSettings.SetButtonsPerRow( const AValue: Integer );
begin
  FButtonsPerRow    := EnsureRange( AValue, cMinButtonsPerRow, cMaxButtonsPerRow );
end;

function TActivateProjectSettings.GetShortCut( const ACommand: TActivateProjectCommand ): TShortCut;
begin
  Result            := FShortCuts[ ACommand ];
end;

procedure TActivateProjectSettings.SetShortCut( const ACommand: TActivateProjectCommand; const AValue: TShortCut );
begin
  FShortCuts[ ACommand ] := AValue;
end;

function TActivateProjectSettings.BindableShortCut( const ACommand: TActivateProjectCommand ): TShortCut;
begin
  Result            := FShortCuts[ ACommand ];
  if not IsUsableShortCut( Result ) then
    Result          := 0;
end;

{ TSwitchSelection }

class function TSwitchSelection.Start( const ACount, AActiveIndex: Integer; const AForward: Boolean ): TSwitchSelection;
begin
  if ACount < 0 then
    raise EArgumentOutOfRangeException.CreateFmt( 'Project count %d is negative', [ ACount ] );
  Result.Count      := ACount;
  if ACount = 0 then
  begin
    Result.Index    := -1;
    Exit;
  end;
  if ( AActiveIndex >= 0 ) and ( AActiveIndex < ACount ) then
    Result.Index    := AActiveIndex
  else if AForward then
    // One step forwards lands on the first
    Result.Index    := ACount - 1
  else
    // One step backwards lands on the last
    Result.Index    := 0;
  if AForward then
    Result.Next
  else
    Result.Prior;
end;

procedure TSwitchSelection.Next;
begin
  if Count = 0 then
    Exit;
  Index             := ( Index + 1 ) mod Count;
end;

procedure TSwitchSelection.Prior;
begin
  if Count = 0 then
    Exit;
  Index             := ( Index + Count - 1 ) mod Count;
end;

{ TProjectEntry }

function TProjectEntry.Name: string;
begin
  Result            := ProjectDisplayName( FileName );
end;

{ Routines }

function ProjectDisplayName( const AFileName: string ): string;
begin
  Result            := TPath.GetFileNameWithoutExtension( AFileName );
end;

function IndexOfProjectFile( const AFileNames: TArray<string>; const AFileName: string ): Integer;
begin
  for var I := 0 to High( AFileNames ) do
    if SameFileName( AFileNames[ I ], AFileName ) then
      Exit( I );
  Result            := -1;
end;

function EnvironmentMacro( const AName: string; out AValue: string ): Boolean;
begin
  AValue            := GetEnvironmentVariable( AName );
  Result            := AValue <> '';
end;

function TryExpandProjectMacros( const AText, APlatform, AConfig, AProjectFile: string;
  const AOtherMacros: TMacroResolver; out AExpanded: string ): Boolean;
begin
  // The macro's name arrives upper-cased
  Result            := TryExpandDirMacroText( AText,
    function( const AName: string; out AValue: string ): Boolean
    begin
      Result        := True;
      if AName = 'PLATFORM' then
        AValue      := APlatform
      else if AName = 'CONFIG' then
        AValue      := AConfig
      else if ( AName = 'PROJECTNAME' ) or ( AName = 'MSBUILDPROJECTNAME' ) then
        AValue      := TPath.GetFileNameWithoutExtension( AProjectFile )
      else if AName = 'PROJECTDIR' then
        AValue      := IncludeTrailingPathDelimiter( TPath.GetDirectoryName( AProjectFile ) )
      else if AName = 'MSBUILDPROJECTDIRECTORY' then
        AValue      := TPath.GetDirectoryName( AProjectFile )
      else
        Result      := Assigned( AOtherMacros ) and AOtherMacros( AName, AValue );
    end, AExpanded );
end;

function TryResolveExePath( const AProjectFile, AOutputDir, APlatform, AConfig: string;
  const AOtherMacros: TMacroResolver; out AExePath: string ): Boolean;
begin
  AExePath          := '';
  var Folder        : string;
  if not TryExpandProjectMacros( AOutputDir.Trim, APlatform, AConfig, AProjectFile, AOtherMacros, Folder ) then
    Exit( False );
  // A macro or environment value may hold characters no path can ( TPath's routines would raise on them )
  if not TPath.HasValidPathChars( Folder, False ) then
    Exit( False );
  var ProjectFolder := TPath.GetDirectoryName( AProjectFile );
  if Folder = '' then
    Folder          := ProjectFolder
  else if TPath.IsRelativePath( Folder ) then
    Folder          := TPath.Combine( ProjectFolder, Folder );
  AExePath          := ExpandFileName( TPath.Combine( Folder, TPath.GetFileNameWithoutExtension( AProjectFile ) + '.exe' ) );
  Result            := True;
end;

function FindProjectPicture( const AProjectFile, AExePath: string ): TProjectPicture;
begin
  var Folder        := TPath.GetDirectoryName( AProjectFile );
  for var Extension in cPreviewExtensions do
  begin
    var PictureFile := TPath.Combine( Folder, cPreviewFileName + Extension );
    if TFile.Exists( PictureFile ) then
    begin
      Result.Kind   := ppkFile;
      Result.FileName := PictureFile;
      Exit;
    end;
  end;
  if ( AExePath <> '' ) and TFile.Exists( AExePath ) then
  begin
    Result.Kind     := ppkExeIcon;
    Result.FileName := AExePath;
  end
  else
  begin
    Result.Kind     := ppkNone;
    Result.FileName := '';
  end;
end;

function ShortCutModifiers( const AShortCut: TShortCut ): TShiftState;
begin
  Result            := [ ];
  if AShortCut and scShift <> 0 then
    Include( Result, ssShift );
  if AShortCut and scCtrl <> 0 then
    Include( Result, ssCtrl );
  if AShortCut and scAlt <> 0 then
    Include( Result, ssAlt );
end;

function ReleaseChooses( const AHeldAtOpen, AHeldNow: TShiftState ): Boolean;
begin
  // The empty set is within any set, so a popup opened with nothing held ( from the menu ) never chooses on a release
  Result            := not ( AHeldAtOpen <= AHeldNow );
end;

function PersonalityCaption( const APersonality: string ): string;
begin
  var Dot           := Pos( '.', APersonality );
  if Dot = 0 then
    Result          := APersonality
  else
    Result          := Copy( APersonality, 1, Dot - 1 );
end;

function RowsFor( const ACount, AButtonsPerRow: Integer ): Integer;
begin
  if AButtonsPerRow < 1 then
    raise EArgumentOutOfRangeException.CreateFmt( '%d buttons per row: there must be at least one', [ AButtonsPerRow ] );
  Result            := Max( 1, ( ACount + AButtonsPerRow - 1 ) div AButtonsPerRow );
end;

function SmallerIconSize( const ASize: Integer ): Integer;
begin
  Result            := cIconSizes[ 0 ];
  for var Size in cIconSizes do
    if Size < ASize then
      Result        := Size;
end;

function FindDuplicateShortCut( const AShortCuts: array of TShortCut; out AFirst, ASecond: Integer ): Boolean;
begin
  AFirst            := -1;
  ASecond           := -1;
  for var I := 0 to High( AShortCuts ) - 1 do
    if AShortCuts[ I ] <> 0 then
      for var J := I + 1 to High( AShortCuts ) do
        if AShortCuts[ J ] = AShortCuts[ I ] then
        begin
          AFirst    := I;
          ASecond   := J;
          Exit( True );
        end;
  Result            := False;
end;

function IsUsableShortCut( const AShortCut: TShortCut ): Boolean;
begin
  var Key           := AShortCut and $FF;
  Result            := ( AShortCut = 0 ) or ( AShortCut and ( scCtrl or scAlt ) <> 0 ) or ( ( Key >= vkF1 ) and ( Key <= vkF24 ) );
end;

function ActivateShortCutProblem( const AShortCuts: array of TShortCut; out ACommand: TActivateProjectCommand )
  : string;
begin
  if Length( AShortCuts ) <> Ord( High( TActivateProjectCommand ) ) + 1 then
    raise EArgumentOutOfRangeException.CreateFmt( '%d shortcuts given for %d Activate Project commands',
      [ Length( AShortCuts ), Ord( High( TActivateProjectCommand ) ) + 1 ] );
  ACommand          := Low( TActivateProjectCommand );
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
    if not IsUsableShortCut( AShortCuts[ Ord( Command ) ] ) then
    begin
      ACommand      := Command;
      Exit( Format( '%s cannot be the shortcut of %s, because it would run while you type.  Use Ctrl or Alt with it, '
        + 'or a function key.', [ ShortCutToText( AShortCuts[ Ord( Command ) ] ), cCommandNames[ Command ] ] ) );
    end;
  var First, Second : Integer;
  if FindDuplicateShortCut( AShortCuts, First, Second ) then
  begin
    ACommand        := TActivateProjectCommand( Second );
    Exit( Format( '%s and %s both have the shortcut %s.  Give one of them another.',
      [ cCommandNames[ TActivateProjectCommand( First ) ], cCommandNames[ TActivateProjectCommand( Second ) ],
      ShortCutToText( AShortCuts[ First ] ) ] ) );
  end;
  Result            := '';
end;

function MovedOptionState( const AFeatureRunning, AOnlyWin32, AWin64IDE: Boolean ): TMovedOptionState;
begin
  if not AFeatureRunning then
    Result          := mosFeatureOff
  else if AOnlyWin32 and AWin64IDE then
    Result          := mosNotOnWin64
  else
    Result          := mosEditable;
end;

function MovedOptionHint( const AState: TMovedOptionState ): string;
begin
  case AState of
    mosEditable:
      Result        := '';
    mosFeatureOff:
      Result        := 'Its feature is switched off ( DDevExtensions.DisabledFeatures ): the stored value is kept';
    mosNotOnWin64:
      Result        := 'Not available on the 64-bit IDE: the value is kept for the 32-bit IDE';
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Moved option state %d', [ Ord( AState ) ] );
  end;
end;

{ TSwitchLayout }

class function TSwitchLayout.Compute( const AArea: TRect; const AFrameWidth, AFrameHeight, ACount, AColumns,
  AIconSize: Integer ): TSwitchLayout;
begin
  if AColumns < 1 then
    raise EArgumentOutOfRangeException.CreateFmt( '%d buttons per row: there must be at least one', [ AColumns ] );
  Result            := Default( TSwitchLayout );
  Result.IconSize   := AIconSize;
  var Width, Height, RowWidth: Integer;
  repeat
    Result.TileWidth := Result.IconSize + 2 * cSwitchTilePad;
    Result.TileHeight := Result.IconSize + 2 * cSwitchTilePad + cSwitchNameHeight;
    // No more buttons on a row than the monitor holds
    Result.Columns  := EnsureRange( ( AArea.Width - AFrameWidth - 2 * cSwitchMargin + cSwitchSpacing ) div
      ( Result.TileWidth + cSwitchSpacing ), 1, AColumns );
    var Rows        := RowsFor( ACount, Result.Columns );
    RowWidth        := Result.Columns * Result.TileWidth + ( Result.Columns - 1 ) * cSwitchSpacing;
    Width           := Max( cSwitchMinPopupWidth, RowWidth + 2 * cSwitchMargin );
    Height          := cSwitchHeaderHeight + Rows * Result.TileHeight + ( Rows - 1 ) * cSwitchSpacing + cSwitchMargin;
    // Still too tall ( or one button too wide ): the next smaller picture size, down to the smallest
    if ( ( Height + AFrameHeight <= AArea.Height ) and ( Width + AFrameWidth <= AArea.Width ) ) or
      ( Result.IconSize <= cIconSizes[ 0 ] ) then
      Break;
    Result.IconSize := SmallerIconSize( Result.IconSize );
  until False;
  Result.RowLeft    := ( Width - RowWidth ) div 2;
  Result.ClientWidth := Width;
  Result.ClientHeight := Height;
end;

function TSwitchLayout.TileRect( const AIndex: Integer ): TRect;
begin
  var Row           := AIndex div Columns;
  var Column        := AIndex mod Columns;
  var Left          := RowLeft + Column * ( TileWidth + cSwitchSpacing );
  var Top           := cSwitchHeaderHeight + Row * ( TileHeight + cSwitchSpacing );
  Result            := Rect( Left, Top, Left + TileWidth, Top + TileHeight );
end;

function TSwitchLayout.TileAt( const APoint: TPoint; const ACount: Integer ): Integer;
begin
  for var I := 0 to ACount - 1 do
    if TileRect( I ).Contains( APoint ) then
      Exit( I );
  Result            := -1;
end;

function SwitchPopupOrigin( const ACentreOn, AArea: TRect; const AWidth, AHeight: Integer ): TPoint;
begin
  Result.X          := ACentreOn.Left + ( ACentreOn.Width - AWidth ) div 2;
  Result.Y          := ACentreOn.Top + ( ACentreOn.Height - AHeight ) div 2;
  Result.X          := EnsureRange( Result.X, AArea.Left, Max( AArea.Left, AArea.Right - AWidth ) );
  Result.Y          := EnsureRange( Result.Y, AArea.Top, Max( AArea.Top, AArea.Bottom - AHeight ) );
end;

function SwitchKeyAction( const AKey: Word; const AShift: TShiftState; const ANextShortCut, APriorShortCut: TShortCut )
  : TSwitchKeyAction;
begin
  var Pressed       := ShortCut( AKey, AShift * [ ssShift, ssCtrl, ssAlt ] );
  if ( ANextShortCut <> 0 ) and ( Pressed = ANextShortCut ) then
    Result          := skaNext
  else if ( APriorShortCut <> 0 ) and ( Pressed = APriorShortCut ) then
    Result          := skaPrior
  else
    case AKey of
      vkEscape:
        Result      := skaCancel;
      vkReturn, vkSpace:
        Result      := skaChoose;
      vkRight:
        Result      := skaNext;
      vkLeft:
        Result      := skaPrior;
      vkTab:
        if ssShift in AShift then
          Result    := skaPrior
        else
          Result    := skaNext;
    else
      Result        := skaNone;
    end;
end;

function PngHeaderTooLarge( const AHeader: TBytes ): Boolean;

  function BigEndian( const AOffset: Integer ): UInt32;
  begin
    Result          := ( UInt32( AHeader[ AOffset ] ) shl 24 ) or ( UInt32( AHeader[ AOffset + 1 ] ) shl 16 ) or
      ( UInt32( AHeader[ AOffset + 2 ] ) shl 8 ) or UInt32( AHeader[ AOffset + 3 ] );
  end;

begin
  // The 8-byte signature, then the first chunk: its 4-byte length, its type, and for IHDR the width and height
  Result            := ( Length( AHeader ) >= cPngSizeHeaderLength ) and ( AHeader[ 12 ] = Ord( 'I' ) ) and
    ( AHeader[ 13 ] = Ord( 'H' ) ) and ( AHeader[ 14 ] = Ord( 'D' ) ) and ( AHeader[ 15 ] = Ord( 'R' ) ) and
    ( ( BigEndian( 16 ) > cMaxPictureSide ) or ( BigEndian( 20 ) > cMaxPictureSide ) );
end;

function PreviewSize( const AWidth, AHeight: Integer ): TSize;
begin
  if ( AWidth < 1 ) or ( AHeight < 1 ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'A preview cannot be made of a picture of %d by %d pixels', [ AWidth,
      AHeight ] );
  var Longest       := Max( AWidth, AHeight );
  var Largest       := cIconSizes[ High( cIconSizes ) ];
  if Longest <= Largest then
    Exit( TSize.Create( AWidth, AHeight ) );
  Result            := TSize.Create( Max( 1, Round( AWidth / Longest * Largest ) ), Max( 1, Round( AHeight / Longest *
    Largest ) ) );
end;

end.
