{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Visual Forms, by Jeremy North ( JED            *}
{* Software ).                                                                *}
{*                                                                            *}
{******************************************************************************}

unit VisualFormsCore;

/// <summary>The rules of Visual Forms, free of the IDE so they are tested outside it: where a form's picture is kept
/// and when it is out of date, which forms the window shows, how they are laid out, and what typing finds.  A fresh
/// implementation of XE Plus Pack's Visual Forms.  Two differences are deliberate: a picture is named after the form
/// file's whole path, not its file name alone, so two units of one name each keep their own, and the date it was taken
/// from is kept in an index, not in the picture file's own date.</summary>

interface

uses
  System.Generics.Collections, System.SysUtils, System.Types;

const
  /// <summary>The window's caption, and its menu items' caption.</summary>
  cWindowCaption = 'Visual Forms';
  /// <summary>The narrowest a thumbnail is zoomed to, in pixels.</summary>
  cMinThumbWidth = 40;
  /// <summary>The widest a thumbnail is zoomed to, in pixels.</summary>
  cMaxThumbWidth = 800;
  /// <summary>The lowest thumbnail height the options page takes, in pixels; zooming can go lower.</summary>
  cMinThumbHeight = 20;
  /// <summary>The highest thumbnail height, in pixels.</summary>
  cMaxThumbHeight = 800;
  /// <summary>The smallest zoom step, in percent.</summary>
  cMinZoomPercent = 5;
  /// <summary>The largest zoom step, in percent.</summary>
  cMaxZoomPercent = 100;
  /// <summary>The most thumbnails the fixed layout puts on a row.</summary>
  cMaxPerRow = 50;
  /// <summary>A thumbnail's width until the user changes it, and after Default Size, in pixels.</summary>
  cDefaultThumbWidth = 160;
  /// <summary>A thumbnail's height until the user changes it, and after Default Size, in pixels.</summary>
  cDefaultThumbHeight = 100;
  /// <summary>The box the larger picture shown under the mouse is fitted to, in pixels:  XE Plus Pack's size.</summary>
  cPreviewWidth = 320;
  /// <summary>The box the larger picture shown under the mouse is fitted to, in pixels.</summary>
  cPreviewHeight = 240;

type
  /// <summary>What a form file holds.</summary>
  TVisualFormKind = (
    /// <summary>A form.</summary>
    vfkForm,
    /// <summary>A frame.</summary>
    vfkFrame,
    /// <summary>A data module.</summary>
    vfkDataModule );

  /// <summary>A set of kinds, for the window's filter.</summary>
  TVisualFormKinds = set of TVisualFormKind;

  /// <summary>What is known of a form's picture, for the window's status bar.</summary>
  TVisualFormPictureState = (
    /// <summary>None has been taken.</summary>
    vpsNone,
    /// <summary>Taken since the form file last changed.</summary>
    vpsCurrent,
    /// <summary>Taken, but the form file has changed since.</summary>
    vpsOutOfDate,
    /// <summary>One the user chose with Replace Picture.</summary>
    vpsReplacement );

  /// <summary>What the cache records of one form's picture.</summary>
  TVisualFormPicture = record
    /// <summary>The form file ( <c>.dfm</c> ) with its full path.</summary>
    FormFile: string;
    /// <summary>The form's name, such as <c>MainForm</c>.</summary>
    FormName: string;
    /// <summary>What the form file holds.</summary>
    Kind: TVisualFormKind;
    /// <summary>The form file's date when the picture was taken, from <see cref="TryGetFormStamp"/>.</summary>
    Stamp: Int64;
    /// <summary>The user chose this picture in place of a capture.</summary>
    IsReplacement: Boolean;
  end;

  /// <summary>When to try again to read a picture index that could not be read:  at each look at first, as another IDE
  /// holds it only for a moment, then now and then, so a damaged disk or a refused folder is not asked every second.
  /// </summary>
  TVisualFormIndexRetry = record
  public const
    /// <summary>How many failures in a row pass before the user is told and the tries slow down.</summary>
    cQuickTries     = 3;
    /// <summary>The wait between later tries, in milliseconds.</summary>
    cSlowWaitMs     = 30000;
  strict private
    /// <summary>The failures in a row so far.</summary>
    FFailures: Integer;
    /// <summary>The tick count from which it may be tried again; 0 for at once.</summary>
    FNextTry: UInt64;
  public
    /// <summary>Forgets the failures:  the index was read, another one is wanted, or the user asked for it.</summary>
    procedure Reset;
    /// <summary>Whether it may be tried now.</summary>
    /// <param name="ANow">The tick count now ( <c>GetTickCount64</c> ).</param>
    /// <returns>True when it may.</returns>
    function Due( const ANow: UInt64 ): Boolean;
    /// <summary>Counts a failure.</summary>
    /// <param name="ANow">The tick count now ( <c>GetTickCount64</c> ).</param>
    /// <returns>True when the user is to be told:  once, at failure <see cref="cQuickTries"/> in a row.</returns>
    function Failed( const ANow: UInt64 ): Boolean;
  end;

  /// <summary>The answers to "take a saved form's picture again?":  each save of a form is asked about once, and asked
  /// about again only when the form is saved again.</summary>
  TVisualFormSaveAnswers = class( TObject )
  strict private
    type
      /// <summary>One answer.</summary>
      TAnswer = record
        /// <summary>The form file's stamp when the user answered.</summary>
        Stamp: Int64;
        /// <summary>Whether the user said Yes.</summary>
        Yes: Boolean;
      end;
    var
      /// <summary>The last answer for each form, by its form file in lower case.</summary>
      FAnswers: TDictionary<string, TAnswer>;
  public
    /// <summary>Makes it, with no answers.</summary>
    constructor Create;
    /// <summary>Frees it.</summary>
    destructor Destroy; override;
    /// <summary>The answer already given for this save of a form.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AStamp">The form file's stamp now.</param>
    /// <param name="AYes">Whether the user said Yes; False when there is no answer.</param>
    /// <returns>True when the save with this stamp was answered.</returns>
    function TryGetAnswer( const AFormFile: string; const AStamp: Int64; out AYes: Boolean ): Boolean;
    /// <summary>Keeps an answer, for the save with this stamp only.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AStamp">The form file's stamp when the user answered.</param>
    /// <param name="AYes">Whether the user said Yes.</param>
    procedure Answered( const AFormFile: string; const AStamp: Int64; const AYes: Boolean );
    /// <summary>Forgets every answer, for another project.</summary>
    procedure Clear;
  end;

  /// <summary>One form of the project, as the window lists it.</summary>
  TVisualForm = record
    /// <summary>The form file with its full path.</summary>
    FormFile: string;
    /// <summary>The form's name.</summary>
    FormName: string;
    /// <summary>What the form file holds.</summary>
    Kind: TVisualFormKind;
    /// <summary>The form is open in the IDE.</summary>
    IsOpen: Boolean;
  end;

  /// <summary>The pictures of one project's forms: a folder of PNG files and an index of what each was taken from.
  /// Not for use from two threads.  Every method given a form file raises <c>EArgumentException</c> for an empty path or
  /// one with characters no file name can have.</summary>
  /// <remarks>Every change reads the index again first and writes it in one step, so a second IDE with the same project
  /// loses nothing but a change made in the same instant.</remarks>
  TVisualFormCache = class( TObject )
  private
    /// <summary>Backs <see cref="Folder"/>.</summary>
    FFolder: string;
    /// <summary>The index as last read or changed, by <c>PathHash</c> of the form file.</summary>
    FPictures: TDictionary<string, TVisualFormPicture>;
    /// <summary>The hash of each full path asked for, by the path as it was written:  the window asks for its open forms'
    /// every second.</summary>
    FHashes: TDictionary<string, string>;
    /// <summary><c>PathHash</c>, worked out once for each full path.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>16 hexadecimal digits.</returns>
    function HashOf( const AFormFile: string ): string;
    /// <summary>The index file.</summary>
    /// <returns>Its full name.</returns>
    function IndexFile: string;
    /// <summary>Writes the index.</summary>
    /// <exception cref="System.SysUtils.EInOutError">The folder could not be made or the index not replaced; the old
    /// index is unchanged.</exception>
    procedure Save;
    /// <summary>Deletes a form's picture file, if there is one.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <exception cref="System.SysUtils.EOSError">The file is there and could not be deleted.</exception>
    procedure DeletePicture( const AFormFile: string );
  public
    /// <summary>Opens the cache in a folder and reads its index; the folder is not made yet.</summary>
    /// <param name="AFolder">The folder, with its full path ( <c>C:\...</c> or <c>\\server\...</c> ).</param>
    /// <exception cref="System.SysUtils.EArgumentException">AFolder is empty or has no full path.</exception>
    /// <exception cref="System.Classes.EFOpenError">Another program holds the index.</exception>
    constructor Create( const AFolder: string );
    /// <summary>Frees the index.</summary>
    destructor Destroy; override;
    /// <summary>Makes the folder if it is not there.  Call it before writing a picture.</summary>
    /// <exception cref="System.SysUtils.EInOutError">The folder could not be made.</exception>
    procedure PrepareFolder;
    /// <summary>Reads the index again.  A file that is not UTF-8 text counts as empty, and an entry that cannot be used
    /// is passed over: the pictures are only taken again.</summary>
    /// <exception cref="System.Classes.EFOpenError">Another program holds the index; what was read before is kept.
    /// </exception>
    procedure Refresh;
    /// <summary>The picture file of a form, whether or not it exists: the form file's name and a hash of its whole path.
    /// </summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>A PNG file in <see cref="Folder"/>.</returns>
    function PictureFile( const AFormFile: string ): string;
    /// <summary>What is recorded of a form's picture.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="APicture">The record, when found.</param>
    /// <returns>True when the index has the form.</returns>
    function TryGetPicture( const AFormFile: string; out APicture: TVisualFormPicture ): Boolean;
    /// <summary>Whether a form's picture can be shown as it is: it is recorded, its file exists, and it was taken from
    /// the form file as it is now.  A replacement stays current whatever happens to the form.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when no new capture is needed.</returns>
    function IsCurrent( const AFormFile: string ): Boolean;
    /// <summary>Records pictures already written to <see cref="PictureFile"/>, each in place of what was recorded of that
    /// form.  The index is written once, so a capture of many forms stores them together.</summary>
    /// <param name="APictures">What to record.</param>
    /// <exception cref="System.SysUtils.EArgumentException">A form file or a form name is empty, or a path is
    /// not a valid one; nothing is recorded.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The index could not be written; nothing is recorded.</exception>
    procedure Store( const APictures: array of TVisualFormPicture );
    /// <summary>Writes a form's picture and records it.  Whatever fails, the picture that was there stays, with its
    /// record:  one the user chose cannot be taken again.</summary>
    /// <param name="APicture">What to record.</param>
    /// <param name="AWrite">Writes the picture to the file it is given; when it raises, the file there must be as it was.
    /// </param>
    /// <exception cref="System.SysUtils.EArgumentException">The form file or the form's name is empty, or the path is not
    /// a valid one.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The folder could not be made, the old picture could not be kept
    /// aside, or the index could not be written.</exception>
    procedure StorePicture( const APicture: TVisualFormPicture; const AWrite: TProc<string> );
    /// <summary>Forgets a form and deletes its picture; a form not recorded is passed over.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <exception cref="System.SysUtils.EOSError">The picture could not be deleted; the record is unchanged.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The index could not be written.</exception>
    procedure Remove( const AFormFile: string );
    /// <summary>Moves a form's record and picture to its new file name; a form not recorded is passed over.  Whatever
    /// fails, no form is left with another's picture: the old form keeps its own, and what was recorded under the new name
    /// may be forgotten.</summary>
    /// <param name="AOldFormFile">The form file's old name.</param>
    /// <param name="ANewFormFile">The form file's new name.</param>
    /// <exception cref="System.SysUtils.EOSError">The picture could not be moved.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The index could not be written.</exception>
    procedure Rename( const AOldFormFile, ANewFormFile: string );
    /// <summary>Clears up after forms that were renamed or deleted:  the picture of a form file that is gone goes to the
    /// one form of the same name that has none yet ( a renamed unit keeps its form's name ), and with no such form it is
    /// deleted.  Two things are kept:  a picture the user chose, which cannot be taken again and goes only to a form in the
    /// same folder ( it would never be replaced by itself on a wrong one ), and everything of a folder
    /// that is not there, since its drive or share may only be away.</summary>
    /// <param name="AForms">The project's forms as they are now.</param>
    /// <exception cref="System.SysUtils.EOSError">A picture could not be moved or deleted.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The index could not be written.</exception>
    /// <exception cref="System.Classes.EFOpenError">Another program holds the index.</exception>
    procedure Tidy( const AForms: TArray<TVisualForm> );
    /// <summary>Forgets every replacement and deletes its picture, so the form itself is captured next.  The index is
    /// written first, so a picture that cannot be deleted is only a file no form uses.</summary>
    /// <returns>How many there were.</returns>
    /// <exception cref="System.SysUtils.EOSError">A picture could not be deleted; every other one still is, and the
    /// message counts them.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The index could not be written; nothing is changed.</exception>
    function ClearReplacements: Integer;
    /// <summary>Forgets every form and deletes every picture it recorded, then the index, then the folder if nothing else
    /// is left in it.  The index goes first, so a picture that cannot be deleted is only a file no form uses; files the
    /// cache did not write are left alone.</summary>
    /// <returns>How many forms were recorded.</returns>
    /// <exception cref="System.SysUtils.EOSError">The index, or a picture, could not be deleted.  When the index could
    /// not, nothing is changed; when a picture could not, every other one is still deleted and the message counts them.
    /// </exception>
    function Clear: Integer;
    /// <summary>How many forms the index records, as last read or changed.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>How many of them are replacements, as last read or changed.</summary>
    /// <returns>The count.</returns>
    function ReplacementCount: Integer;
    /// <summary>The folder the pictures are in.</summary>
    property Folder: string read FFolder;
  end;

  /// <summary>Which forms the window shows.</summary>
  TVisualFormFilter = record
    /// <summary>Text the form's name or its file's name must contain, case ignored; empty for any.</summary>
    Text: string;
    /// <summary>The kinds shown.</summary>
    Kinds: TVisualFormKinds;
    /// <summary>Only forms open in the IDE.</summary>
    OpenOnly: Boolean;
    /// <summary>The filter that shows every form.</summary>
    /// <returns>No text, every kind, open or not.</returns>
    class function All: TVisualFormFilter; static;
    /// <summary>Whether a form is shown.</summary>
    /// <param name="AForm">The form.</param>
    /// <returns>True when it meets all three conditions.</returns>
    function Shows( const AForm: TVisualForm ): Boolean;
  end;

  /// <summary>How the thumbnails are laid out.</summary>
  TVisualFormLayout = (
    /// <summary>As many to a row as the window is wide.</summary>
    vflFitWidth,
    /// <summary>All on one row.</summary>
    vflOneRow,
    /// <summary>A fixed number to a row.</summary>
    vflPerRow );

  /// <summary>What the feature writes to its tab of the Messages view.</summary>
  TVisualFormMessages = (
    /// <summary>Nothing, not even what went wrong.</summary>
    vfmNone,
    /// <summary>What went wrong, or could not be done ( the default ).</summary>
    vfmProblems,
    /// <summary>That, and each thing it does:  a picture taken, replaced or deleted, and Capture All's total.</summary>
    vfmActivity );

  /// <summary>The kind of a note the feature writes.</summary>
  TVisualFormNote = (
    /// <summary>Something went wrong, or could not be done.</summary>
    vfnProblem,
    /// <summary>Something it did.</summary>
    vfnActivity );

  /// <summary>How the window draws the thumbnails, as the options page sets it.</summary>
  TVisualFormsLook = record
    /// <summary>The thumbnails' size.</summary>
    ThumbSize: TSize;
    /// <summary>One zoom step, in percent.</summary>
    ZoomPercent: Integer;
    /// <summary>How they are laid out.</summary>
    Layout: TVisualFormLayout;
    /// <summary>How many go to a row in the fixed layout.</summary>
    PerRow: Integer;
    /// <summary>Makes one from stored settings, each brought into its range, so a hand-edited settings file cannot
    /// give the window a size or step it cannot use.</summary>
    /// <param name="AWidth">The thumbnails' width: from <see cref="cMinThumbWidth"/> to <see cref="cMaxThumbWidth"/>.
    /// </param>
    /// <param name="AHeight">Their height: from 1 ( a zoomed-out thumbnail can be lower than the page allows ) to
    /// <see cref="cMaxThumbHeight"/>.</param>
    /// <param name="AZoomPercent">The zoom step: from <see cref="cMinZoomPercent"/> to <see cref="cMaxZoomPercent"/>.
    /// </param>
    /// <param name="ALayout">The layout; one out of the type's range is the fit-to-width layout.</param>
    /// <param name="APerRow">The fixed number to a row: from 1 to <see cref="cMaxPerRow"/>.</param>
    /// <returns>The look.</returns>
    class function Make( const AWidth, AHeight, AZoomPercent, ALayout, APerRow: Integer ): TVisualFormsLook; static;
  end;

/// <summary>The folder a project's pictures are kept in: one under the root for each project file, named after it and a
/// hash of its whole path.</summary>
/// <param name="ARoot">The folder all projects' pictures are under, with its full path.</param>
/// <param name="AProjectFile">The project file.</param>
/// <returns>The folder; it may not exist yet.</returns>
/// <exception cref="System.SysUtils.EArgumentException">Either is empty.</exception>
function ProjectCacheFolder( const ARoot, AProjectFile: string ): string;

/// <summary>Why a folder typed for the pictures cannot be used.</summary>
/// <param name="AText">The text typed; spaces round it are ignored, and empty means the default folder.</param>
/// <returns>Empty when it can be used: empty, or a full path that starts with a drive or a share, with no character a
/// path cannot have.  Otherwise what is wrong, in a sentence.</returns>
function PictureFolderProblem( const AText: string ): string;

/// <summary>The folder all projects' pictures are kept under.</summary>
/// <param name="ASetting">The folder chosen on the options page; empty for the default.</param>
/// <param name="ADefault">The default folder, with its full path.</param>
/// <returns>The folder, full path, with no path delimiter at its end but a drive root's ( <c>C:\</c>: without it, a
/// folder joined to <c>C:</c> would be relative to that drive's current folder ).</returns>
/// <exception cref="System.SysUtils.EArgumentException">ASetting cannot be used ( <see cref="PictureFolderProblem"/> ),
/// or ADefault is empty.</exception>
function PictureFolder( const ASetting, ADefault: string ): string;

/// <summary>A form file's date, to compare with the one its picture was taken from.</summary>
/// <param name="AFormFile">The form file.</param>
/// <param name="AStamp">Its last write time as Windows holds it, when there is one.</param>
/// <returns>False when the file is not there or cannot be read.</returns>
function TryGetFormStamp( const AFormFile: string; out AStamp: Int64 ): Boolean;

/// <summary>Whether a form's file is still to be written:  the project names a form, but neither its <c>.dfm</c> nor the
/// <c>.fmx</c> of a form of another framework is there.</summary>
/// <param name="AFormFile">The <c>.dfm</c> the form would have.</param>
/// <returns>True until one of the two files is there.</returns>
function AwaitsFormFile( const AFormFile: string ): Boolean;

/// <summary>Whether a form file that was still to be written is there now.</summary>
/// <param name="AFormFiles">The form files <see cref="AwaitsFormFile"/> was True for.</param>
/// <returns>True when at least one no longer waits.</returns>
function AnyFormFileMade( const AFormFiles: TArray<string> ): Boolean;

/// <summary>What a form file holds, from the design class its project records for it.</summary>
/// <param name="ADesignClass">The class, such as <c>TFrame</c>; empty for a form.</param>
/// <returns>The kind.  One made from a frame or data module of the project's own is recorded by that class and counts as
/// a form here; its first picture puts that right.</returns>
function KindOfDesignClass( const ADesignClass: string ): TVisualFormKind;

/// <summary>The forms a filter shows, by name ( case ignored ), two of one name by their file.</summary>
/// <param name="AForms">The project's forms.</param>
/// <param name="AFilter">Which to show.</param>
/// <returns>The forms to show, in order.</returns>
function FormsToShow( const AForms: TArray<TVisualForm>; const AFilter: TVisualFormFilter ): TArray<TVisualForm>;

/// <summary>The first form whose name starts with the typed text, case ignored.</summary>
/// <param name="AForms">The forms shown, in the order of <see cref="FormsToShow"/>.</param>
/// <param name="ATyped">The text typed.</param>
/// <param name="AIndex">The form's place, when found.</param>
/// <returns>False when nothing is typed or no name starts with it.</returns>
function TryFindTyped( const AForms: TArray<TVisualForm>; const ATyped: string; out AIndex: Integer ): Boolean;

/// <summary>How many thumbnails go to a row.</summary>
/// <param name="ALayout">The layout.</param>
/// <param name="APerRow">The fixed number, for <see cref="TVisualFormLayout.vflPerRow"/>.</param>
/// <param name="AWidth">The width there is, in pixels.</param>
/// <param name="ACellWidth">The width one thumbnail takes with its margins, in pixels.</param>
/// <param name="ACount">How many thumbnails there are.</param>
/// <returns>At least 1.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">ACellWidth, or for the fixed layout APerRow, is less
/// than 1, or the layout is unknown.</exception>
function ThumbColumns( const ALayout: TVisualFormLayout; const APerRow, AWidth, ACellWidth, ACount: Integer ): Integer;

/// <summary>A thumbnail size one zoom step larger or smaller, its proportions kept, from <see cref="cMinThumbWidth"/> to
/// <see cref="cMaxThumbWidth"/> wide and at most <see cref="cMaxThumbHeight"/> high.</summary>
/// <param name="ASize">The size now.</param>
/// <param name="APercent">The step, in percent.</param>
/// <param name="ALarger">True to enlarge, False to undo one enlargement.</param>
/// <returns>The new size.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The size or the step is less than 1.</exception>
function ZoomedThumb( const ASize: TSize; const APercent: Integer; const ALarger: Boolean ): TSize;

/// <summary>The size a picture is drawn at in a box: shrunk to fit with its proportions kept, never enlarged.</summary>
/// <param name="APicture">The picture's size.</param>
/// <param name="ABox">The box.</param>
/// <returns>The size to draw; neither side is less than 1.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A side of either is less than 1.</exception>
function FittedSize( const APicture, ABox: TSize ): TSize;

const
  /// <summary>The pixels to an inch a picture is taken at:  the IDE runs DPI-unaware, so a form is drawn at 96.</summary>
  cPictureDpi       = 96;

/// <summary>Where a picture goes on a printed page:  at its real size ( a picture's pixel is 1/<see cref="cPictureDpi"/>
/// inch ), shrunk to fit below the title when that is too large, never enlarged, and centred across the page.</summary>
/// <param name="APicture">The picture's size, in its own pixels.</param>
/// <param name="APage">The part of the page to print on, in the printer's pixels.</param>
/// <param name="ADpiX">The printer's pixels to an inch across ( a printer may have more one way than the other ).</param>
/// <param name="ADpiY">The printer's pixels to an inch down.</param>
/// <param name="ATop">Where the picture starts, below the title, in the printer's pixels.</param>
/// <returns>The rectangle to draw the picture in.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A side of the picture, either resolution or the room
/// left below <paramref name="ATop"/> is less than 1.</exception>
function PrintPlacement( const APicture: TSize; const APage: TRect; const ADpiX, ADpiY, ATop: Integer ): TRect;

/// <summary>Says what is known of a form's picture, in the words of the window's status bar.</summary>
/// <param name="AState">What is known.</param>
/// <param name="ATaken">When the picture was written; not used for <c>vpsNone</c>.</param>
/// <returns>The words, for example "Picture of 21/12/2026 15:36".</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The state is not one of the four.</exception>
function PictureStateText( const AState: TVisualFormPictureState; const ATaken: TDateTime ): string;

/// <summary>A form kind in words, for the window's tips.</summary>
/// <param name="AKind">The kind.</param>
/// <returns>"Form", "Frame" or "Data module".</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The kind is not one of the three.</exception>
function KindText( const AKind: TVisualFormKind ): string;
/// <summary>The window's caption:  the project's name in front of <c>Visual Forms</c> when it is wanted and there is a
/// project.</summary>
/// <param name="AProjectFile">The project file; empty for none.</param>
/// <param name="AWithProject">Whether the project's name is wanted.</param>
/// <returns>For example <c>MyApp - Visual Forms</c>, or <c>Visual Forms</c>.</returns>
function WindowCaption( const AProjectFile: string; const AWithProject: Boolean ): string;
/// <summary>What becomes of the picture of a form with changes not saved, for the note that none was taken.</summary>
/// <param name="AWatching">Open forms are captured by themselves:  the window is showing and the option is on.</param>
/// <param name="AAskFirst">The user is asked before a saved form's picture is taken again.</param>
/// <param name="AHasPicture">The form has a picture already.</param>
/// <param name="AIsReplaced">The user chose that picture, so it is never taken again by itself.</param>
/// <returns>One sentence.</returns>
function AfterSaveText( const AWatching, AAskFirst, AHasPicture, AIsReplaced: Boolean ): string;
/// <summary>Names the forms Capture All took no picture of, because they have changes that are not saved.</summary>
/// <param name="AFormFiles">Their form files, in the order they were met.</param>
/// <returns>One note for all of them, with what to do.</returns>
/// <exception cref="System.SysUtils.EArgumentException">There is no form to name.</exception>
function LeftOutText( const AFormFiles: TArray<string> ): string;
/// <summary>Whether a note is written, as the Messages setting says.</summary>
/// <param name="ASetting">The setting.</param>
/// <param name="ANote">The note's kind.</param>
/// <returns>True when the setting asks for notes of that kind.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The setting or the kind is not one of its values.
/// </exception>
function NoteWanted( const ASetting: TVisualFormMessages; const ANote: TVisualFormNote ): Boolean;
/// <summary>Where the larger picture shown under the mouse goes:  below and to the right of the cursor, or on the other
/// side where that would leave the screen, and always inside it.</summary>
/// <param name="ACursor">The cursor, in screen pixels.</param>
/// <param name="ASize">The window's size.</param>
/// <param name="AWorkArea">The work area of the cursor's monitor.</param>
/// <returns>The window's rectangle, in screen pixels.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A side of the size is less than 1.</exception>
function PreviewPlacement( const ACursor: TPoint; const ASize: TSize; const AWorkArea: TRect ): TRect;

implementation

uses
  Winapi.Windows, System.Classes, System.Generics.Defaults, System.Hash, System.IniFiles,
  System.IOUtils, System.Math, AtomicFileReplace;

const
  /// <summary>The index's name in the cache folder.</summary>
  cIndexName        = 'index.ini';
  /// <summary>The index's value names.</summary>
  cValueFile        = 'FormFile';
  cValueName        = 'FormName';
  cValueKind        = 'Kind';
  cValueStamp       = 'Stamp';
  cValueReplacement = 'Replacement';
  /// <summary>The stored name of each kind.</summary>
  cKindKeys         : array[ TVisualFormKind ] of string = ( 'Form', 'Frame', 'DataModule' );

/// <summary>A short name for a path, the same however it is written.</summary>
/// <param name="AFileName">The path.</param>
/// <returns>16 hexadecimal digits.</returns>
/// <exception cref="System.SysUtils.EInOutArgumentException">The path is empty or has characters no file name can have.
/// </exception>
function PathHash( const AFileName: string ): string;
begin
  Result            := THashSHA2.GetHashString( TPath.GetFullPath( AFileName ).ToLowerInvariant ).Substring( 0, 16 );
end;

/// <summary>Whether a folder name says where it is whatever the current drive and folder: <c>C:x</c> and <c>\x</c> do
/// not, though <c>TPath.IsPathRooted</c> accepts both.</summary>
/// <param name="AFolder">The folder.</param>
/// <returns>True for a drive with a separator, or a network path.</returns>
function IsFullPath( const AFolder: string ): Boolean;
begin
  Result            := AFolder.StartsWith( '\\' ) or ( ( Length( AFolder ) >= 3 ) and ( AFolder[ 2 ] = ':' ) and
    CharInSet( AFolder[ 3 ], [ '\', '/' ] ) );
end;

/// <summary>Moves a picture over another.  Not <c>ReplaceFileAtomically</c>, which deletes its source when it fails.
/// </summary>
/// <param name="AFrom">The picture to move.</param>
/// <param name="ATo">Its new name; a file there is replaced.</param>
/// <exception cref="System.SysUtils.EOSError">Windows refused; both files are unchanged.</exception>
procedure MoveFileOver( const AFrom, ATo: string );
begin
  if not MoveFileEx( PChar( AFrom ), PChar( ATo ), MOVEFILE_REPLACE_EXISTING ) then
    RaiseLastOSError;
end;

/// <summary>Refuses a size without area.</summary>
/// <param name="ASize">The size.</param>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">A side is less than 1.</exception>
procedure CheckSize( const ASize: TSize );
begin
  if ( ASize.cx < 1 ) or ( ASize.cy < 1 ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'A size of %d x %d has no area', [ ASize.cx, ASize.cy ] );
end;

function ProjectCacheFolder( const ARoot, AProjectFile: string ): string;
begin
  if ( ARoot = '' ) or ( AProjectFile = '' ) then
    raise EArgumentException.Create( 'The cache folder needs a root and a project file' );
  Result            := TPath.Combine( ARoot, TPath.GetFileNameWithoutExtension( AProjectFile ) + '-' + PathHash( AProjectFile ) );
end;

function TryGetFormStamp( const AFormFile: string; out AStamp: Int64 ): Boolean;
var
  rData: TWin32FileAttributeData;
begin
  AStamp            := 0;
  Result            := GetFileAttributesEx( PChar( AFormFile ), GetFileExInfoStandard, @rData );
  if Result then
    AStamp          := ( Int64( rData.ftLastWriteTime.dwHighDateTime ) shl 32 ) or rData.ftLastWriteTime.dwLowDateTime;
end;

function AwaitsFormFile( const AFormFile: string ): Boolean;
begin
  Result            := not FileExists( AFormFile ) and not FileExists( ChangeFileExt( AFormFile, '.fmx' ) );
end;

function AnyFormFileMade( const AFormFiles: TArray<string> ): Boolean;
begin
  for var sFormFile in AFormFiles do
    if not AwaitsFormFile( sFormFile ) then
      Exit( True );
  Result            := False;
end;

function KindOfDesignClass( const ADesignClass: string ): TVisualFormKind;
begin
  if SameText( ADesignClass, 'TFrame' ) then
    Result          := vfkFrame
  else if SameText( ADesignClass, 'TDataModule' ) then
    Result          := vfkDataModule
  else
    Result          := vfkForm;
end;

function FormsToShow( const AForms: TArray<TVisualForm>; const AFilter: TVisualFormFilter ): TArray<TVisualForm>;
begin
  Result            := nil;
  for var rForm in AForms do
    if AFilter.Shows( rForm ) then
      Result        := Result + [ rForm ];
  TArray.Sort<TVisualForm>( Result, TComparer<TVisualForm>.Construct(
    function( const ALeft, ARight: TVisualForm ): Integer
    begin
      Result        := CompareText( ALeft.FormName, ARight.FormName );
      if Result = 0 then
        Result      := CompareText( ALeft.FormFile, ARight.FormFile );
    end ) );
end;

function TryFindTyped( const AForms: TArray<TVisualForm>; const ATyped: string; out AIndex: Integer ): Boolean;
begin
  AIndex            := -1;
  if ATyped <> '' then
    for var iForm := 0 to High( AForms ) do
      if AForms[ iForm ].FormName.StartsWith( ATyped, True ) then
      begin
        AIndex      := iForm;
        Exit( True );
      end;
  Result            := False;
end;

function ThumbColumns( const ALayout: TVisualFormLayout; const APerRow, AWidth, ACellWidth, ACount: Integer ): Integer;
begin
  if ACellWidth < 1 then
    raise EArgumentOutOfRangeException.CreateFmt( 'A thumbnail cannot be %d wide', [ ACellWidth ] );
  case ALayout of
    vflFitWidth:
      Result        := Max( 1, AWidth div ACellWidth );
    vflOneRow:
      Result        := Max( 1, ACount );
    vflPerRow:
      begin
        if APerRow < 1 then
          raise EArgumentOutOfRangeException.CreateFmt( 'A row cannot hold %d thumbnails', [ APerRow ] );
        Result      := APerRow;
      end;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown thumbnail layout %d', [ Ord( ALayout ) ] );
  end;
end;

function PictureFolderProblem( const AText: string ): string;
begin
  var sText         := Trim( AText );
  if sText = '' then
    Exit( '' );
  // Windows' device and long-path forms: a device is no folder, and the long form is not needed for a folder's name
  if sText.StartsWith( '\\.\' ) or sText.StartsWith( '\\?\' ) or sText.StartsWith( '//./' ) or
    sText.StartsWith( '//?/' ) then
    Exit( 'Write it without \\.\ or \\?\ in front.' );
  // A colon is a drive's only: elsewhere Windows reads it as an alternate data stream
  if not TPath.HasValidPathChars( sText, False ) or ( sText.IndexOf( ':', 2 ) >= 0 ) then
    Exit( 'It holds a character a folder''s path cannot have.' );
  var sDrive        := ExtractFileDrive( sText );
  var bDrive        := ( Length( sDrive ) = 2 ) and ( Length( sText ) > 2 ) and CharInSet( sText[ 3 ], [ '\', '/' ] );
  var bShare        := sDrive.StartsWith( '\\' ) and ( sDrive.IndexOf( '\', 2 ) > 2 ) and
    ( sDrive.IndexOf( '\', 2 ) < Length( sDrive ) - 1 );
  if not ( bDrive or bShare ) then
    Exit( 'Give its whole path, from a drive ( C:\... ) or a share ( \\server\share\... ).' );
  Result            := '';
end;

function PictureFolder( const ASetting, ADefault: string ): string;
begin
  if ADefault = '' then
    raise EArgumentException.Create( 'Visual Forms has no default folder for its pictures' );
  var sText         := Trim( ASetting );
  if sText = '' then
    Exit( ExcludeTrailingPathDelimiter( ADefault ) );
  var sProblem      := PictureFolderProblem( sText );
  if sProblem <> '' then
    raise EArgumentException.CreateFmt( 'Visual Forms cannot keep its pictures in "%s": %s', [ sText, sProblem ] );
  Result            := TPath.GetFullPath( sText );
  if not SameText( Result, ExtractFileDrive( Result ) + PathDelim ) then
    Result          := ExcludeTrailingPathDelimiter( Result );
end;

function ZoomedThumb( const ASize: TSize; const APercent: Integer; const ALarger: Boolean ): TSize;
begin
  CheckSize( ASize );
  if APercent < 1 then
    raise EArgumentOutOfRangeException.CreateFmt( 'A zoom step cannot be %d percent', [ APercent ] );
  var dFactor       := 1 + APercent / 100;
  if not ALarger then
    dFactor         := 1 / dFactor;
  // Whichever side reaches its limit first stops both
  dFactor           := Min( dFactor, Min( cMaxThumbWidth / ASize.cx, cMaxThumbHeight / ASize.cy ) );
  dFactor           := Max( dFactor, cMinThumbWidth / ASize.cx );
  Result            := TSize.Create( EnsureRange( Round( ASize.cx * dFactor ), cMinThumbWidth, cMaxThumbWidth ),
    EnsureRange( Round( ASize.cy * dFactor ), 1, cMaxThumbHeight ) );
end;

function PictureStateText( const AState: TVisualFormPictureState; const ATaken: TDateTime ): string;
begin
  var sTaken        := FormatDateTime( 'ddddd t', ATaken );
  case AState of
    vpsNone:
      Result        := 'No picture yet';
    vpsCurrent:
      Result        := 'Picture of ' + sTaken;
    vpsOutOfDate:
      Result        := 'Picture of ' + sTaken + ', out of date';
    vpsReplacement:
      Result        := 'Your picture, of ' + sTaken;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Picture state %d', [ Ord( AState ) ] );
  end;
end;

function AfterSaveText( const AWatching, AAskFirst, AHasPicture, AIsReplaced: Boolean ): string;
begin
  if not AWatching or AIsReplaced then
    Result          := 'Save it, then use Capture Form.'
  else if AAskFirst and AHasPicture then
    Result          := 'You are asked about its picture after you save it.'
  else
    Result          := 'Its picture is taken when you save it.';
end;

function LeftOutText( const AFormFiles: TArray<string> ): string;
begin
  if Length( AFormFiles ) = 0 then
    raise EArgumentException.Create( 'No form was left out' );
  if Length( AFormFiles ) = 1 then
    Exit( Format( 'Capture All left out %s:  it had changes that were not saved.  Once it is saved, use Capture All again.', [
      ExtractFileName( AFormFiles[ 0 ] ) ] ) );
  var saNames       : TArray<string>;
  SetLength( saNames, Length( AFormFiles ) );
  for var iForm := 0 to High( AFormFiles ) do
    saNames[ iForm ] := ExtractFileName( AFormFiles[ iForm ] );
  Result            := Format( 'Capture All left out %d forms with changes that were not saved:  %s.  Once they are ' +
    'saved, use Capture All again.', [ Length( saNames ), string.Join( ', ', saNames ) ] );
end;

function NoteWanted( const ASetting: TVisualFormMessages; const ANote: TVisualFormNote ): Boolean;
begin
  if ANote not in [ Low( TVisualFormNote ) .. High( TVisualFormNote ) ] then
    raise EArgumentOutOfRangeException.CreateFmt( 'Not a note kind: %d', [ Ord( ANote ) ] );
  case ASetting of
    vfmNone:
      Result        := False;
    vfmProblems:
      Result        := ANote = vfnProblem;
    vfmActivity:
      Result        := True;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Not a Messages setting: %d', [ Ord( ASetting ) ] );
  end;
end;

function KindText( const AKind: TVisualFormKind ): string;
begin
  case AKind of
    vfkForm:
      Result        := 'Form';
    vfkFrame:
      Result        := 'Frame';
    vfkDataModule:
      Result        := 'Data module';
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Form kind %d', [ Ord( AKind ) ] );
  end;
end;

function WindowCaption( const AProjectFile: string; const AWithProject: Boolean ): string;
begin
  var sName         := '';
  if AWithProject then
    sName           := ChangeFileExt( ExtractFileName( AProjectFile ), '' );
  if sName = '' then
    Result          := cWindowCaption
  else
    Result          := sName + ' - ' + cWindowCaption;
end;

function PreviewPlacement( const ACursor: TPoint; const ASize: TSize; const AWorkArea: TRect ): TRect;
const
  cGap              = 16; // clear of the cursor's arrow
begin
  if ( ASize.cx < 1 ) or ( ASize.cy < 1 ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'Preview size %d x %d', [ ASize.cx, ASize.cy ] );
  var iLeft         := ACursor.X + cGap;
  if iLeft + ASize.cx > AWorkArea.Right then
    iLeft           := ACursor.X - cGap - ASize.cx;
  var iTop          := ACursor.Y + cGap;
  if iTop + ASize.cy > AWorkArea.Bottom then
    iTop            := ACursor.Y - cGap - ASize.cy;
  // Larger than the work area:  its top left corner shows
  iLeft             := Max( AWorkArea.Left, Min( iLeft, AWorkArea.Right - ASize.cx ) );
  iTop              := Max( AWorkArea.Top, Min( iTop, AWorkArea.Bottom - ASize.cy ) );
  Result            := TRect.Create( iLeft, iTop, iLeft + ASize.cx, iTop + ASize.cy );
end;

function FittedSize( const APicture, ABox: TSize ): TSize;
begin
  CheckSize( APicture );
  CheckSize( ABox );
  var dScale        := Min( 1.0, Min( ABox.cx / APicture.cx, ABox.cy / APicture.cy ) );
  Result            := TSize.Create( Max( 1, Round( APicture.cx * dScale ) ), Max( 1, Round( APicture.cy * dScale ) ) );
end;

function PrintPlacement( const APicture: TSize; const APage: TRect; const ADpiX, ADpiY, ATop: Integer ): TRect;
begin
  CheckSize( APicture );
  if ( ADpiX < 1 ) or ( ADpiY < 1 ) then
    raise EArgumentOutOfRangeException.CreateFmt( 'A printer of %d by %d pixels to an inch', [ ADpiX, ADpiY ] );
  var sRoom         := TSize.Create( APage.Width, APage.Bottom - ATop );
  CheckSize( sRoom );
  // Shrinking both sides by one factor in the printer's pixels keeps the proportions on paper, whatever the two
  // resolutions are
  var sReal         := TSize.Create( Max( 1, MulDiv( APicture.cx, ADpiX, cPictureDpi ) ),
    Max( 1, MulDiv( APicture.cy, ADpiY, cPictureDpi ) ) );
  var sDrawn        := FittedSize( sReal, sRoom );
  Result            := TRect.Create( TPoint.Create( APage.Left + ( APage.Width - sDrawn.cx ) div 2, ATop ), sDrawn.cx,
    sDrawn.cy );
end;

{ TVisualFormsLook }

class function TVisualFormsLook.Make( const AWidth, AHeight, AZoomPercent, ALayout, APerRow: Integer ): TVisualFormsLook;
begin
  Result.ThumbSize  := TSize.Create( EnsureRange( AWidth, cMinThumbWidth, cMaxThumbWidth ),
    EnsureRange( AHeight, 1, cMaxThumbHeight ) );
  Result.ZoomPercent := EnsureRange( AZoomPercent, cMinZoomPercent, cMaxZoomPercent );
  if InRange( ALayout, Ord( Low( TVisualFormLayout ) ), Ord( High( TVisualFormLayout ) ) ) then
    Result.Layout   := TVisualFormLayout( ALayout )
  else
    Result.Layout   := vflFitWidth;
  Result.PerRow     := EnsureRange( APerRow, 1, cMaxPerRow );
end;

{ TVisualFormFilter }

class function TVisualFormFilter.All: TVisualFormFilter;
begin
  Result.Text       := '';
  Result.Kinds      := [ Low( TVisualFormKind )..High( TVisualFormKind ) ];
  Result.OpenOnly   := False;
end;

function TVisualFormFilter.Shows( const AForm: TVisualForm ): Boolean;
begin
  Result            := ( AForm.Kind in Kinds ) and ( AForm.IsOpen or not OpenOnly ) and ( ( Text = '' ) or
    AForm.FormName.ToUpperInvariant.Contains( Text.ToUpperInvariant ) or
    TPath.GetFileNameWithoutExtension( AForm.FormFile ).ToUpperInvariant.Contains( Text.ToUpperInvariant ) );
end;

{ TVisualFormSaveAnswers }

constructor TVisualFormSaveAnswers.Create;
begin
  inherited Create;
  FAnswers          := TDictionary<string, TAnswer>.Create;
end;

destructor TVisualFormSaveAnswers.Destroy;
begin
  FAnswers.Free;
  inherited Destroy;
end;

function TVisualFormSaveAnswers.TryGetAnswer( const AFormFile: string; const AStamp: Int64; out AYes: Boolean ): Boolean;
var
  rAnswer           : TAnswer;
begin
  Result            := FAnswers.TryGetValue( LowerCase( AFormFile ), rAnswer ) and ( rAnswer.Stamp = AStamp );
  AYes              := Result and rAnswer.Yes;
end;

procedure TVisualFormSaveAnswers.Answered( const AFormFile: string; const AStamp: Int64; const AYes: Boolean );
var
  rAnswer           : TAnswer;
begin
  rAnswer.Stamp     := AStamp;
  rAnswer.Yes       := AYes;
  FAnswers.AddOrSetValue( LowerCase( AFormFile ), rAnswer );
end;

procedure TVisualFormSaveAnswers.Clear;
begin
  FAnswers.Clear;
end;

{ TVisualFormIndexRetry }

procedure TVisualFormIndexRetry.Reset;
begin
  FFailures         := 0;
  FNextTry          := 0;
end;

function TVisualFormIndexRetry.Due( const ANow: UInt64 ): Boolean;
begin
  Result            := ANow >= FNextTry;
end;

function TVisualFormIndexRetry.Failed( const ANow: UInt64 ): Boolean;
begin
  Result            := FFailures = cQuickTries - 1;
  if FFailures < cQuickTries then
    Inc( FFailures );
  if FFailures = cQuickTries then
    FNextTry        := ANow + cSlowWaitMs;
end;

{ TVisualFormCache }

constructor TVisualFormCache.Create( const AFolder: string );
begin
  inherited Create;
  if not IsFullPath( AFolder ) then
    raise EArgumentException.CreateFmt( 'The cache folder "%s" has no full path', [ AFolder ] );
  FFolder           := AFolder;
  FPictures         := TDictionary<string, TVisualFormPicture>.Create;
  FHashes           := TDictionary<string, string>.Create;
  Refresh;
end;

destructor TVisualFormCache.Destroy;
begin
  FHashes.Free;
  FPictures.Free;
  inherited Destroy;
end;

function TVisualFormCache.HashOf( const AFormFile: string ): string;
begin
  if FHashes.TryGetValue( AFormFile, Result ) then
    Exit;
  Result            := PathHash( AFormFile );
  if IsFullPath( AFormFile ) then
    FHashes.Add( AFormFile, Result ); // any other depends on the current folder
end;

function TVisualFormCache.IndexFile: string;
begin
  Result            := TPath.Combine( FFolder, cIndexName );
end;

procedure TVisualFormCache.PrepareFolder;
begin
  if not ForceDirectories( FFolder ) then
    raise EInOutError.CreateFmt( 'The folder "%s" could not be made', [ FFolder ] );
end;

procedure TVisualFormCache.Refresh;
var
  Ini: TMemIniFile;
  rPicture: TVisualFormPicture;
begin
  if not FileExists( IndexFile ) then
  begin
    FPictures.Clear;
    Exit;
  end;
  try
    Ini             := TMemIniFile.Create( IndexFile, TEncoding.UTF8 );
  except
    on EEncodingError do
    begin
      FPictures.Clear; // a damaged index: the pictures are taken again
      Exit;
    end;
  end;
  try
    var Sections    := TStringList.Create;
    try
      FPictures.Clear; // only now: an index that cannot be opened leaves what was read before
      Ini.ReadSections( Sections );
      for var sSection in Sections do
      begin
        rPicture.FormFile := Ini.ReadString( sSection, cValueFile, '' );
        rPicture.FormName := Ini.ReadString( sSection, cValueName, '' );
        rPicture.Stamp := StrToInt64Def( Ini.ReadString( sSection, cValueStamp, '' ), 0 );
        rPicture.IsReplacement := Ini.ReadString( sSection, cValueReplacement, '' ) = '1';
        var sKind   := Ini.ReadString( sSection, cValueKind, '' );
        var bKnown  := False;
        for var eKind := Low( TVisualFormKind ) to High( TVisualFormKind ) do
          if SameText( sKind, cKindKeys[ eKind ] ) then
          begin
            rPicture.Kind := eKind;
            bKnown  := True;
          end;
        if bKnown and ( rPicture.FormFile <> '' ) and ( rPicture.FormName <> '' ) then
          try
            FPictures.AddOrSetValue( HashOf( rPicture.FormFile ), rPicture );
          except
            on EInOutArgumentException do
              Continue; // a damaged entry: no file can have that name
          end;
      end;
    finally
      Sections.Free;
    end;
  finally
    Ini.Free;
  end;
end;

procedure TVisualFormCache.Save;
begin
  PrepareFolder;
  WriteFileAtomically( IndexFile,
    procedure( ATempName: string )
    begin
      var Ini       := TMemIniFile.Create( ATempName, TEncoding.UTF8 );
      try
        for var rEntry in FPictures do
        begin
          Ini.WriteString( rEntry.Key, cValueFile, rEntry.Value.FormFile );
          Ini.WriteString( rEntry.Key, cValueName, rEntry.Value.FormName );
          Ini.WriteString( rEntry.Key, cValueKind, cKindKeys[ rEntry.Value.Kind ] );
          Ini.WriteString( rEntry.Key, cValueStamp, IntToStr( rEntry.Value.Stamp ) );
          if rEntry.Value.IsReplacement then
            Ini.WriteString( rEntry.Key, cValueReplacement, '1' );
        end;
        Ini.UpdateFile;
      finally
        Ini.Free;
      end;
    end );
end;

procedure TVisualFormCache.DeletePicture( const AFormFile: string );
begin
  var sFile         := PictureFile( AFormFile );
  if FileExists( sFile ) and not System.SysUtils.DeleteFile( sFile ) then
    RaiseLastOSError;
end;

function TVisualFormCache.PictureFile( const AFormFile: string ): string;
begin
  Result            := TPath.Combine( FFolder, TPath.GetFileNameWithoutExtension( AFormFile ) + '-' + HashOf( AFormFile ) + '.png' );
end;

function TVisualFormCache.TryGetPicture( const AFormFile: string; out APicture: TVisualFormPicture ): Boolean;
begin
  Result            := FPictures.TryGetValue( HashOf( AFormFile ), APicture );
end;

function TVisualFormCache.IsCurrent( const AFormFile: string ): Boolean;
var
  rPicture: TVisualFormPicture;
  iStamp: Int64;
begin
  Result            := TryGetPicture( AFormFile, rPicture ) and FileExists( PictureFile( AFormFile ) ) and
    ( rPicture.IsReplacement or ( TryGetFormStamp( AFormFile, iStamp ) and ( iStamp = rPicture.Stamp ) ) );
end;

procedure TVisualFormCache.Store( const APictures: array of TVisualFormPicture );
var
  aHashes: TArray<string>;
begin
  SetLength( aHashes, Length( APictures ) ); // all worked out first, so one that is refused records none
  for var iPicture := 0 to High( APictures ) do
  begin
    if ( APictures[ iPicture ].FormFile = '' ) or ( APictures[ iPicture ].FormName = '' ) then
      raise EArgumentException.Create( 'A picture needs a form file and a form name' );
    aHashes[ iPicture ] := HashOf( APictures[ iPicture ].FormFile );
  end;
  Refresh;
  var aBefore       := FPictures.ToArray;
  for var iPicture := 0 to High( APictures ) do
    FPictures.AddOrSetValue( aHashes[ iPicture ], APictures[ iPicture ] );
  try
    Save;
  except
    // Not written:  the records are as they were
    FPictures.Clear;
    for var rEntry in aBefore do
      FPictures.Add( rEntry.Key, rEntry.Value );
    raise;
  end;
end;

procedure TVisualFormCache.StorePicture( const APicture: TVisualFormPicture; const AWrite: TProc<string> );
begin
  PrepareFolder;
  var sFile         := PictureFile( APicture.FormFile );
  var sKept         := '';
  if FileExists( sFile ) then
  begin
    sKept           := TempFileNameFor( sFile );
    if not CopyFile( PChar( sFile ), PChar( sKept ), True ) then
    begin
      var iError    := Winapi.Windows.GetLastError;
      System.SysUtils.DeleteFile( sKept ); // cut short, on a full disk
      raise EInOutError.CreateFmt( 'The picture there is could not be kept aside: %s', [ SysErrorMessage( iError ) ] );
    end;
  end;
  var bWritten      := False;
  try
    AWrite( sFile );
    bWritten        := True;
    Store( [ APicture ] );
  except
    on E: Exception do
    begin
      if not bWritten then
      begin
        if sKept <> '' then
          System.SysUtils.DeleteFile( sKept );
        raise;
      end;
      if sKept <> '' then
      begin
        if PutKeptFileBack( sKept, sFile ) = ERROR_SUCCESS then
          raise;
        // The new picture goes all the same, as it would pass for what the record says;  the old one is the only copy
        System.SysUtils.DeleteFile( sFile );
        raise EInOutError.CreateFmt( '%s'#13#10'The picture there was could not be put back;  it is kept as %s', [ E.Message, sKept ] );
      end;
      System.SysUtils.DeleteFile( sFile );
      raise;
    end;
  end;
  if sKept <> '' then
    System.SysUtils.DeleteFile( sKept );
end;

procedure TVisualFormCache.Remove( const AFormFile: string );
begin
  Refresh;
  var sHash         := HashOf( AFormFile );
  if not FPictures.ContainsKey( sHash ) then
    Exit;
  DeletePicture( AFormFile );
  FPictures.Remove( sHash );
  Save;
end;

procedure TVisualFormCache.Rename( const AOldFormFile, ANewFormFile: string );
var
  rOld, rNew: TVisualFormPicture;
begin
  Refresh;
  var sOld          := HashOf( AOldFormFile );
  var sNew          := HashOf( ANewFormFile );
  if not FPictures.TryGetValue( sOld, rOld ) then
    Exit;
  rNew              := rOld;
  rNew.FormFile     := ANewFormFile;
  if sOld = sNew then
  begin
    FPictures[ sOld ] := rNew;
    Save;
    Exit;
  end;
  // The record at the new name goes first, so no step after it can leave that record with this form's picture
  if FPictures.ContainsKey( sNew ) then
  begin
    FPictures.Remove( sNew );
    Save;
  end;
  var bMoved        := FileExists( PictureFile( AOldFormFile ) );
  if bMoved then
    MoveFileOver( PictureFile( AOldFormFile ), PictureFile( ANewFormFile ) )
  else
    DeletePicture( ANewFormFile );
  FPictures.Remove( sOld );
  FPictures.Add( sNew, rNew );
  try
    Save;
  except
    FPictures.Remove( sNew );
    FPictures.Add( sOld, rOld );
    // The failed save is the error to report; should the way back fail too, neither form has a current picture
    if bMoved then
      MoveFileEx( PChar( PictureFile( ANewFormFile ) ), PChar( PictureFile( AOldFormFile ) ), MOVEFILE_REPLACE_EXISTING );
    raise;
  end;
end;

procedure TVisualFormCache.Tidy( const AForms: TArray<TVisualForm> );
var
  rTaken: TVisualFormPicture;
begin
  var aGone         := TArray<TVisualFormPicture>( nil );
  for var rPicture in FPictures.Values do
    if not FileExists( rPicture.FormFile ) and DirectoryExists( ExtractFileDir( rPicture.FormFile ) ) then
      aGone         := aGone + [ rPicture ];
  if Length( aGone ) = 0 then
    Exit;
  Refresh; // another IDE may have done it already
  for var rGone in aGone do
  begin
    var iHeirs      := 0;
    var sHeir       := '';
    for var rForm in AForms do
      if SameText( rForm.FormName, rGone.FormName ) and
        ( not rGone.IsReplacement or SameText( ExtractFileDir( rForm.FormFile ), ExtractFileDir( rGone.FormFile ) ) ) and
        not TryGetPicture( rForm.FormFile, rTaken ) then
      begin
        Inc( iHeirs );
        sHeir       := rForm.FormFile;
      end;
    if iHeirs = 1 then
      Rename( rGone.FormFile, sHeir )
    else if not rGone.IsReplacement then
      Remove( rGone.FormFile );
  end;
end;

function TVisualFormCache.Clear: Integer;
begin
  Refresh;
  var aFiles        := TArray<string>( nil );
  for var rEntry in FPictures do
    aFiles          := aFiles + [ PictureFile( rEntry.Value.FormFile ) ];
  Result            := Length( aFiles );
  if FileExists( IndexFile ) and not System.SysUtils.DeleteFile( IndexFile ) then
    RaiseLastOSError;
  FPictures.Clear;
  var iLeft         := 0;
  var iError        : DWORD := 0;
  for var sFile in aFiles do
    if FileExists( sFile ) and not System.SysUtils.DeleteFile( sFile ) then
    begin
      Inc( iLeft );
      iError        := Winapi.Windows.GetLastError;
    end;
  // Fails, rightly, while another file is in the folder
  RemoveDir( FFolder );
  if iLeft > 0 then
    raise EOSError.CreateFmt( '%d of %d pictures could not be deleted from %s: %s', [ iLeft, Result, FFolder,
      SysErrorMessage( iError ) ] );
end;

function TVisualFormCache.Count: Integer;
begin
  Result            := FPictures.Count;
end;

function TVisualFormCache.ReplacementCount: Integer;
begin
  Result            := 0;
  for var rPicture in FPictures.Values do
    if rPicture.IsReplacement then
      Inc( Result );
end;

function TVisualFormCache.ClearReplacements: Integer;
begin
  Refresh;
  var aGone         := TArray<TPair<string, TVisualFormPicture>>( nil );
  for var rEntry in FPictures.ToArray do
    if rEntry.Value.IsReplacement then
    begin
      aGone         := aGone + [ rEntry ];
      FPictures.Remove( rEntry.Key );
    end;
  Result            := Length( aGone );
  if Result = 0 then
    Exit;
  try
    Save;
  except
    // Not written:  the records are as they were, and so is every picture
    for var rEntry in aGone do
      FPictures.AddOrSetValue( rEntry.Key, rEntry.Value );
    raise;
  end;
  var iLeft         := 0;
  var iError        : DWORD := 0;
  for var rEntry in aGone do
  begin
    var sFile       := PictureFile( rEntry.Value.FormFile );
    if FileExists( sFile ) and not System.SysUtils.DeleteFile( sFile ) then
    begin
      Inc( iLeft );
      iError        := Winapi.Windows.GetLastError;
    end;
  end;
  if iLeft > 0 then
    raise EOSError.CreateFmt( '%d of %d chosen pictures could not be deleted from %s: %s', [ iLeft, Result, FFolder,
      SysErrorMessage( iError ) ] );
end;

end.
