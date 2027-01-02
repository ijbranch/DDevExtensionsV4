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

/// <summary>
/// Visual Forms: a dockable window that shows the active project's forms, frames and data modules as thumbnails.  View >
/// Visual Forms and Tools > DDevExtensions > Units > Visual Forms open it.
/// <para>Pictures are taken of forms as they are opened and saved, while the window is showing, and on request of every
/// form.  Nothing is registered with a form, an editor or a project for this: once a second the window compares the date
/// of each open form's file with the one its picture was taken from.  A notifier left on a closed form is a known way to
/// make the IDE fault, and XE Plus Pack had one on every form, editor and project.</para>
/// <para>Two loaders, as Watch Property Groups: the expert loader registers the dockable form, so a desktop that holds
/// the window can restore it; the late loader adds the menu items.  At wizard shutdown they run in reverse.</para>
/// </summary>
unit VisualFormsFeature;

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, System.Classes, System.Generics.Collections, System.SysUtils, System.Types, Vcl.ActnList, Vcl.ExtCtrls,
  Vcl.Forms, Vcl.Graphics, Vcl.Menus,
  ToolsAPI, DesignIntf,
  PluginConfig, TreePages, IdeDockableWindow, IndexedLifetime, VisualFormsCore, VisualFormsViews;

type
  TVisualFormsConfig = class;

  /// <summary>The window's registration with the IDE's dockable forms.</summary>
  TVisualFormsDockable = class( TIdeDockableWindow )
  private
    /// <summary>The feature, told of each frame the IDE makes; nil once detached.</summary>
    FOwner: TVisualFormsConfig;
  public
    /// <summary>Makes the registration, which registers itself.</summary>
    /// <param name="AOwner">The feature.</param>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create( const AOwner: TVisualFormsConfig );
    /// <summary>Stops calling the feature.</summary>
    procedure Detach;
    /// <summary>Themes the frame and hands it to the feature.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreated( AFrame: TCustomFrame ); override;
    /// <summary>The window's caption, asked by the IDE as it makes the window.</summary>
    /// <returns><c>Visual Forms</c>, with the project's name in front when the setting asks for it.</returns>
    function GetCaption: string; override;
    /// <summary>The frame class the IDE makes.</summary>
    /// <returns><c>TVisualFormsFrame</c>.</returns>
    function GetFrameClass: TCustomFrameClass; override;
    /// <summary>The window's identifier in desktop files.</summary>
    /// <returns><c>DDevExtensions.VisualForms</c>.</returns>
    function GetIdentifier: string; override;
  end;

  /// <summary>The Visual Forms feature: its window, its menu items, the project's list and the captures.</summary>
  TVisualFormsConfig = class( TPluginConfig, IVisualFormsPresenter )
  private
    /// <summary>The thumbnails' width as stored.</summary>
    FThumbWidth: Integer;
    /// <summary>The thumbnails' height as stored.</summary>
    FThumbHeight: Integer;
    /// <summary>Set when shutdown starts, so nothing is made or captured after it.</summary>
    FShutDown: Boolean;
    /// <summary>The dockable form registration; nil when not registered.</summary>
    FDockable: TVisualFormsDockable;
    /// <summary>The same, held as the interface that keeps it alive.</summary>
    FDockableIntf: INTACustomDockableForm;
    /// <summary>The frame the IDE made last; nil while there is none.</summary>
    FFrame: TVisualFormsFrame;
    /// <summary>Looks at the project and the open forms while the window is showing.</summary>
    FTimer: TTimer;
    /// <summary>Holds the window's action; frees it.</summary>
    FActions: TActionList;
    /// <summary>The action that opens the window; owned by <c>FActions</c>.</summary>
    FShowAction: TAction;
    /// <summary>The design editor group the designer's Capture Form verb is registered in; -1 while it is not.</summary>
    FVerbGroup: Integer;
    /// <summary>View > Visual Forms; nil when not made, or freed by the IDE.</summary>
    FViewItem: TMenuItem;
    /// <summary>Tools > DDevExtensions > Units > Visual Forms; nil when not made, or freed with that menu.</summary>
    FToolsItem: TMenuItem;
    /// <summary>The project file shown; empty when none is.</summary>
    FProjectFile: string;
    /// <summary>What the list was made from, to see that it must be made again.</summary>
    FListedFrom: string;
    /// <summary>The project's pictures; nil when no project is shown.</summary>
    FCache: TVisualFormCache;
    /// <summary>The project's forms.</summary>
    FForms: TArray<TVisualForm>;
    /// <summary>The forms a capture of every form has still to take.</summary>
    FPending: TQueue<string>;
    /// <summary>The data module whose designer was asked for and is not showing yet; empty when there is none.</summary>
    FWaitingFile: string;
    /// <summary>How often that designer was found not showing.</summary>
    FWaits: Integer;
    /// <summary>Whether that data module was opened for its picture, and is to be closed again.</summary>
    FOpenedToShow: Boolean;
    /// <summary>The module in front when that capture began; shown again at its end.</summary>
    FReturnTo: string;
    /// <summary>The window went while a capture was running:  the next tick stops it, outside the frame's destructor.
    /// </summary>
    FStopWanted: Boolean;
    /// <summary>Where in the list the next look at the open forms starts.</summary>
    FLookFrom: Integer;
    /// <summary>Stores the thumbnails' size once it has stayed the same for a moment.</summary>
    FSaveTimer: TTimer;
    /// <summary>Forms that could not be captured, in lower case, with their file's date then: not tried again by
    /// themselves until the file changes.</summary>
    FFailed: TDictionary<string, Int64>;
    /// <summary>The saves the user said No to when asked whether to take the picture again.</summary>
    FSaveAnswers: TVisualFormSaveAnswers;
    /// <summary>Whether to ask before taking a saved form's picture again.</summary>
    FAskAfterSave: Boolean;
    /// <summary>Whether a larger picture of the form under the mouse is shown.</summary>
    FShowPreview: Boolean;
    /// <summary>Whether it is shown only while Ctrl is held.</summary>
    FPreviewNeedsCtrl: Boolean;
    /// <summary>Whether the window's caption names the project.</summary>
    FProjectInCaption: Boolean;
    /// <summary>What is written to the Visual Forms tab of the Messages view.</summary>
    FMessages: TVisualFormMessages;
    /// <summary>How many forms Capture All set out to take; 0 while it is not running.</summary>
    FAllCount: Integer;
    /// <summary>How many of them it has taken.</summary>
    FAllTaken: Integer;
    /// <summary>Whether it was stopped before the end.</summary>
    FAllStopped: Boolean;
    /// <summary>The forms it left out because of changes not saved, named together when it ends.</summary>
    FAllLeftOut: TArray<string>;
    /// <summary>Above 0 while the feature works by itself ( a capture after a save, the start-up checks ):  a problem
    /// it meets then is written without bringing the Messages view forward, so it takes no focus from the user.
    /// </summary>
    FQuiet: Integer;
    /// <summary>The form each picture of this session was drawn from, by form file in lower case.  Compared only, never
    /// used: the IDE may have freed it.  A form the IDE loaded again is another one, and is drawn again.</summary>
    FDrawnFrom: TDictionary<string, Pointer>;
    /// <summary>A form is being opened or captured: that can show a dialog, which lets the timer fire inside it.
    /// </summary>
    FBusy: Boolean;
    /// <summary>The form whose replacement the user agreed, in Capture Form, to capture over; '' for none.</summary>
    FReplaceAllowed: string;
    /// <summary>Escape was, or may have been, pressed for a question of the IDE or for another program: it does not stop
    /// a capture of every form until the key has been let go.</summary>
    FEscapeElsewhere: Boolean;
    /// <summary>The zoom step as stored, in percent.</summary>
    FZoomPercent: Integer;
    /// <summary>The layout as stored.</summary>
    FLayout: TVisualFormLayout;
    /// <summary>The fixed number to a row as stored.</summary>
    FPerRow: Integer;
    /// <summary>Whether open forms are captured as they are opened and saved, while the window shows.</summary>
    FCaptureOpenForms: Boolean;
    /// <summary>The shortcut that opens the window; <c>scNone</c> for none.</summary>
    FShortCut: TShortCut;
    /// <summary>The folder chosen for the pictures; empty for the default.</summary>
    FPictureFolder: string;
    /// <summary>Whether the window's toolbar shows.</summary>
    FShowToolbar: Boolean;
    /// <summary>Whether the window's status bar shows.</summary>
    FShowStatusBar: Boolean;
    /// <summary>The folder the shown project's pictures are kept under; empty while no project is shown.</summary>
    FCacheRoot: string;
    /// <summary>When the shown project's picture index may be read again after it could not be.</summary>
    FIndexRetry: TVisualFormIndexRetry;
    /// <summary>The form files the project names that are still to be written, so their first save lists the forms
    /// again.</summary>
    FAwaited: TArray<string>;
    /// <summary>Set once a stored picture folder that cannot be used was reported, so it is said once.</summary>
    FFolderReported: Boolean;
    /// <summary>The shortcut's binding in the code editor; nil while it is not bound.</summary>
    FBinding: TIndexedLifetime;
    /// <summary>The object behind <c>FBinding</c>, detached before the registration is released; nil while not bound.
    /// </summary>
    FBindingObject: TObject;
    /// <summary>The key <c>FBinding</c> binds; <c>scNone</c> while not bound.</summary>
    FBoundShortCut: TShortCut;
    /// <summary>Binds the shortcut in the code editor.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure RegisterBinding;
    /// <summary>Takes the code editor's binding out, when there is one.</summary>
    procedure UnregisterBinding;
    /// <summary>The folder all projects' pictures are kept under: the chosen one, or the default when none is chosen or
    /// the stored one cannot be used ( a hand-edited settings file; said once in the Messages view ).</summary>
    /// <returns>The folder, full path.</returns>
    function PictureRoot: string;
    /// <summary>Registers the dockable form, once.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    procedure RegisterDockable;
    /// <summary>Runs <see cref="InstallMenusNow"/> quietly:  a missing menu at start-up does not bring the Messages
    /// view forward.</summary>
    procedure InstallMenus;
    /// <summary>Makes the action and the two menu items.</summary>
    procedure InstallMenusNow;
    /// <summary>Takes the two menu items and the action out.</summary>
    /// <exception cref="MenuGroups.EMenuGroupError">The DDevExtensions submenu no longer holds the Tools item.
    /// </exception>
    procedure RemoveMenus;
    /// <summary>Adds Capture Form to the form designer's right-click menu, in an editor group of its own.</summary>
    procedure RegisterDesignerVerb;
    /// <summary>Takes the designer's Capture Form out again, by freeing its editor group.</summary>
    procedure UnregisterDesignerVerb;
    /// <summary>Opens the window, or brings it forward.</summary>
    /// <param name="Sender">The action.</param>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE did not make the window.</exception>
    procedure ShowExecute( Sender: TObject );
    /// <summary>Gives the window its caption, with the project's name when the setting asks for it.</summary>
    procedure ShowCaption;
    /// <summary>Whether the window can be seen: open, and the chosen tab where it is docked.</summary>
    /// <returns>True when it can.</returns>
    function WindowShowing: Boolean;
    /// <summary>Keeps the list up to date and takes one picture, when the window is showing.</summary>
    /// <param name="Sender">The timer.</param>
    procedure Tick( Sender: TObject );
    /// <summary>Lists the active project's forms.</summary>
    /// <param name="AForce">List them even when nothing seems to have changed.</param>
    procedure ListForms( const AForce: Boolean );
    /// <summary>Changes to another project, or to none.</summary>
    /// <param name="AProjectFile">The project file; empty for none.</param>
    /// <returns>False when its pictures' index could not be read, to be tried again ( <c>FIndexRetry</c> says when ).
    /// </returns>
    function ChangeProject( const AProjectFile: string ): Boolean;
    /// <summary>Whether a form is in the list last made of the active project's forms.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when it is.</returns>
    function IsListed( const AFormFile: string ): Boolean;
    /// <summary>What becomes of the picture of a form with changes not saved, for the note that none was taken.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>One sentence.</returns>
    function AfterSave( const AFormFile: string ): string;
    /// <summary>Saves the settings; a failure is said in the Messages view, without bringing it forward, and the settings
    /// are saved with the next change.</summary>
    procedure SaveSettings;
    /// <summary>Runs <see cref="CaptureOneOpenFormNow"/> quietly:  a picture the feature fails to take by itself
    /// does not bring the Messages view forward.</summary>
    procedure CaptureOneOpenForm;
    /// <summary>Takes the picture of one open, saved form whose picture is missing or out of date.</summary>
    procedure CaptureOneOpenFormNow;
    /// <summary>Whether the IDE loaded a form again since its picture was drawn, as it does when another program changed
    /// the file.</summary>
    /// <param name="AModule">The form's module.</param>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when its picture is of the form as it was before.</returns>
    function LoadedAgain( const AModule: IOTAModule; const AFormFile: string ): Boolean;
    /// <summary>Says that no picture was taken of a form because it has changes that are not saved.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure NoteNotSaved( const AFormFile: string );
    /// <summary>Takes the next picture of a capture of every form, and ends it after the last.</summary>
    procedure CaptureNextPending;
    /// <summary>Takes a form's picture, opening the form for it and closing it again when it was not open.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AShow">Bring the form's designer forward if it has not been made yet.</param>
    /// <returns>True when its picture was taken.</returns>
    /// <remarks>What the IDE raises is raised on, after the form is marked as failed, so it is said once and not every
    /// second.</remarks>
    function Capture( const AFormFile: string; const AShow: Boolean ): Boolean;
    /// <summary>Draws an open form and stores its picture.  It keeps no reference to the form past its end, so the caller
    /// may close it.</summary>
    /// <param name="AModule">The form's module.</param>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AShow">Bring the form's designer forward if it has not been made yet.</param>
    /// <returns>True when the picture was stored.</returns>
    function CaptureModule( const AModule: IOTAModule; const AFormFile: string; const AShow: Boolean ): Boolean;
    /// <summary>Asks the user a question that changes pictures, No being the default, with the timer held off.</summary>
    /// <param name="AQuestion">The question.</param>
    /// <returns>True when the user chose Yes.</returns>
    function Confirmed( const AQuestion: string ): Boolean;
    /// <summary>Whether a form's picture is one the user chose with Replace Picture.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True for a replacement whose picture is there; False with no project or no picture.</returns>
    function IsReplaced( const AFormFile: string ): Boolean;
    /// <summary>Whether a capture is running that goes on at the next tick.</summary>
    /// <returns>True while it is.</returns>
    function IsCapturing: Boolean;
    /// <summary>Whether the feature is working by itself, so a problem it meets does not bring the Messages view
    /// forward.</summary>
    /// <returns>True inside a capture after a save or the start-up checks.</returns>
    function Quiet: Boolean;
    /// <summary>Whether a form's module is open.  Keeps no reference to it, so it can be closed afterwards.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when it is.</returns>
    function IsFormOpen( const AFormFile: string ): Boolean;
    /// <summary>Shows in the window how many forms are left, the one waited for included.</summary>
    procedure ShowLeft;
    /// <summary>Closes a form that was opened for its picture.  Without asking, so only as it was opened: one the IDE changed
    /// while loading it stays open for the user.</summary>
    /// <param name="AModule">Its module.</param>
    /// <param name="AFormFile">Its form file.</param>
    procedure CloseAgain( const AModule: IOTAModule; const AFormFile: string );
    /// <summary>Stops waiting for a data module's designer, and closes the module when it was opened for its picture.
    /// </summary>
    procedure StopWaiting;
    /// <summary>Leaves a form alone until its file changes or the list is refreshed.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure MarkFailed( const AFormFile: string );
    /// <summary>Says in the Messages view why a form has no new picture, and leaves it alone until its file changes.
    /// </summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AWhy">The reason.</param>
    procedure CaptureFailed( const AFormFile, AWhy: string );
    /// <summary>Stores the thumbnails' new size.</summary>
    /// <param name="Sender">The timer.</param>
    procedure SaveSize( Sender: TObject );
    /// <summary>Gives the pictures of renamed forms their new name and drops those of deleted ones; what cannot be done is
    /// noted, and tried again when the list next changes.</summary>
    procedure TidyPictures;
    /// <summary>Ends a capture of every form and shows the module that was in front.</summary>
    procedure EndCapture;
  protected
    /// <summary>Sets the defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>Forgets a menu item the IDE freed.</summary>
    /// <param name="AComponent">The component.</param>
    /// <param name="Operation">Inserted or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
    /// <summary>The Visual Forms options page.</summary>
    /// <returns>The page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Loads the settings and registers the dockable form ( the expert loader ).</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create;
    /// <summary>Stops the timer, takes out whatever the late loader added, then unregisters the dockable form ( the IDE
    /// frees its window and the frame with it ).</summary>
    destructor Destroy; override;
    /// <summary>Adds the menu items ( the late loader ).</summary>
    procedure InstallLate;
    /// <summary>Takes out what <see cref="InstallLate"/> added.</summary>
    procedure UninstallLate;
    /// <summary>Takes the frame the IDE made.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreatedByIDE( AFrame: TCustomFrame );
    { IVisualFormsPresenter }
    /// <summary>Opens a form in the form designer.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure OpenForm( const AFormFile: string );
    /// <summary>Takes a form's picture now, opening the form if need be.  Also with the window closed:  the active
    /// project's forms are listed first.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure CaptureForm( const AFormFile: string );
    /// <summary>Whether a form file is one of the active project's forms.  The project is asked, so it holds with the
    /// window closed too.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when it is.</returns>
    function IsProjectForm( const AFormFile: string ): Boolean;
    /// <summary>Whether a picture is being taken or a question is open, when Capture Form would do nothing.</summary>
    /// <returns>True while busy.</returns>
    function IsBusy: Boolean;
    /// <summary>Starts taking the picture of every form whose picture is missing or out of date.</summary>
    procedure CaptureAll;
    /// <summary>Stops what <see cref="CaptureAll"/> started.</summary>
    procedure StopCapture;
    /// <summary>Lists the project's forms again and tries again those that could not be captured.</summary>
    procedure RefreshForms;
    /// <summary>Whether a form has a picture, which Copy and Print need.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when it has one.</returns>
    function HasPicture( const AFormFile: string ): Boolean;
    /// <summary>Puts a form's picture, at its full size, on the clipboard.  One that cannot be read is said in the
    /// Messages view.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure CopyPicture( const AFormFile: string );
    /// <summary>Asks which printer, then prints a form's picture with its name above it, at its real size or shrunk to
    /// the page.  One that cannot be read or printed is said in the Messages view.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure PrintPicture( const AFormFile: string );
    /// <summary>Makes a new form, frame or data module in the active project that inherits from this one, as the IDE's
    /// File > New > Other > Inheritable Items does, the ancestor's unit added to its interface uses clause.  A refusal is
    /// said in the Messages view.</summary>
    /// <param name="AFormFile">The form file, whose unit the new one must use.</param>
    /// <param name="AFormName">The form's name, such as <c>frmMain</c>.</param>
    procedure InheritForm( const AFormFile, AFormName: string );
    /// <summary>Whether the clipboard holds a picture, in any of the bitmap formats ( Windows makes each from the others ).
    /// </summary>
    /// <returns>True when it does.</returns>
    function HasClipboardPicture: Boolean;
    /// <summary>Shows the clipboard's picture and, when the user agrees, keeps it as the form's picture in place of a
    /// capture:  capturing by itself then passes the form over, and Capture Form asks first.  Refused while Capture All
    /// runs; a picture that cannot be read or kept is said in the Messages view.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure ReplacePicture( const AFormFile: string );
    /// <summary>Asks, then forgets every replacement of the project and deletes its picture, so the forms themselves are
    /// captured again.  A failure is said in the Messages view.</summary>
    procedure ClearReplacements;
    /// <summary>Asks, then deletes every picture of the project and its index ( <see cref="TVisualFormCache.Clear"/> ).
    /// Open forms are captured again by themselves when capturing by itself is on.  A failure is said in the Messages
    /// view.</summary>
    procedure RemovePictures;
    /// <summary>How many of the project's forms have a picture.</summary>
    /// <returns>The count; 0 with no project.</returns>
    function PictureCount: Integer;
    /// <summary>How many of those pictures are replacements.</summary>
    /// <returns>The count; 0 with no project.</returns>
    function ReplacementCount: Integer;
    /// <summary>Reads a form's thumbnail.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ABox">The box it must fit.</param>
    /// <param name="AThumbnail">The thumbnail, which the caller frees; nil when there is none.</param>
    /// <returns>False when the form has no picture.</returns>
    function TryThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
    /// <summary>Says in the Messages view that a picture could not be shown.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AWhy">What Windows said.</param>
    procedure ThumbnailFailed( const AFormFile, AWhy: string );
    /// <summary>Takes the thumbnails' new size, and stores it a moment after the last change:  a wheel turned over them
    /// changes it many times a second.</summary>
    /// <param name="ASize">The size.</param>
    procedure ThumbSizeChanged( const ASize: TSize );
    /// <summary>What is known of a form's picture:  none, current, out of date or a replacement, and when it was
    /// written.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ATaken">When the picture was written; 0 for none.</param>
    /// <returns>The state; <c>vpsNone</c> with no project, no record or no file.</returns>
    function PictureState( const AFormFile: string; out ATaken: TDateTime ): TVisualFormPictureState;
    /// <summary>Keeps whether the toolbar and the status bar show.</summary>
    /// <param name="AToolbar">Whether the toolbar shows.</param>
    /// <param name="AStatusBar">Whether the status bar shows.</param>
    procedure ChromeChanged( const AToolbar, AStatusBar: Boolean );
    /// <summary>Lets go of the frame being freed, when it is the frame held.</summary>
    /// <param name="AFrame">The frame being freed.</param>
    procedure FrameDestroyed( const AFrame: TObject );
    /// <summary>Puts the settings into effect, after the options pages saved them: the shortcut on the action and in the
    /// code editor, and the look of the window.  Only what changed is redone ( the IDE rebuilds its keymap for a
    /// binding ).  A changed picture folder is taken up at the next tick.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no keyboard services.</exception>
    procedure ApplySettings;
    /// <summary>How the window draws the thumbnails, from the settings.</summary>
    /// <returns>The look.</returns>
    function Look: TVisualFormsLook;
    /// <summary>The shortcut as it can be bound: <c>scNone</c> when none is set or the one set cannot be used.
    /// </summary>
    /// <returns>The shortcut.</returns>
    function BindableShortCut: TShortCut;
    /// <summary>Runs the action that opens the window, as its menu item would.</summary>
    /// <returns>False when there is no action, or it is disabled.</returns>
    function ExecuteShow: Boolean;
    /// <summary>The IDE dropped the code editor's binding: the registration is let go of.</summary>
    procedure BindingDestroyed;
  published
    /// <summary>The thumbnails' width.</summary>
    property ThumbWidth: Integer read FThumbWidth write FThumbWidth;
    /// <summary>The thumbnails' height.</summary>
    property ThumbHeight: Integer read FThumbHeight write FThumbHeight;
    /// <summary>One zoom step, in percent ( default 20 ).</summary>
    property ZoomPercent: Integer read FZoomPercent write FZoomPercent;
    /// <summary>How the thumbnails are laid out ( default: as many to a row as fit ).</summary>
    property Layout: TVisualFormLayout read FLayout write FLayout;
    /// <summary>How many go to a row in the fixed layout ( default 4 ).</summary>
    property PerRow: Integer read FPerRow write FPerRow;
    /// <summary>Whether open forms are captured as they are opened and saved, while the window shows ( default True ).
    /// </summary>
    property CaptureOpenForms: Boolean read FCaptureOpenForms write FCaptureOpenForms;
    /// <summary>Whether to ask before taking the picture again of a form that was saved ( default False ).  A form with no
    /// picture yet is taken without asking.</summary>
    property AskAfterSave: Boolean read FAskAfterSave write FAskAfterSave;
    /// <summary>Whether a larger picture of the form under the mouse is shown in the window ( default True ).</summary>
    property ShowPreview: Boolean read FShowPreview write FShowPreview;
    /// <summary>Whether that picture is shown only while Ctrl is held ( default True ).</summary>
    property PreviewNeedsCtrl: Boolean read FPreviewNeedsCtrl write FPreviewNeedsCtrl;
    /// <summary>Whether the window's caption names the project ( default True ).</summary>
    property ProjectInCaption: Boolean read FProjectInCaption write FProjectInCaption;
    /// <summary>What is written to the Visual Forms tab of the Messages view ( default:  what went wrong ).</summary>
    property Messages: TVisualFormMessages read FMessages write FMessages;
    /// <summary>The shortcut that opens the window ( default Ctrl+Shift+F12, as in XE Plus Pack ).  Edited on the Key
    /// Bindings page.</summary>
    property ShortCut: TShortCut read FShortCut write FShortCut;
    /// <summary>The folder the pictures are kept under; empty for <c>%APPDATA%\DDevExtensions\VisualForms</c>.</summary>
    property PictureFolder: string read FPictureFolder write FPictureFolder;
    /// <summary>Whether the window's toolbar shows ( default True ); set from the window's menu.</summary>
    property ShowToolbar: Boolean read FShowToolbar write FShowToolbar;
    /// <summary>Whether the window's status bar shows ( default True ); set from the window's menu.</summary>
    property ShowStatusBar: Boolean read FShowStatusBar write FShowStatusBar;
  end;

var
  /// <summary>The feature while it is started; nil before and after, or when switched off.  The Key Bindings page edits
  /// its shortcut through it.</summary>
  VisualFormsConfig : TVisualFormsConfig;

/// <summary>Starts or stops the feature's first half ( an expert loader ): the settings and the dockable form.</summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
procedure InitPlugin( Unload: Boolean );

/// <summary>Starts or stops the feature's second half ( a late loader ): the menu items.  Does nothing when the first
/// half is not running.</summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
procedure InitLatePlugin( Unload: Boolean );

implementation

uses
  System.Math, Vcl.Controls, Vcl.Clipbrd, Vcl.Dialogs, Vcl.Printers, DesignEditors, DesignMenus, Main, MenuGroups, ToolsAPIHelpers, IDEModules,
  ActivateProjectCore, ShortCutUses, DelphiDesignerParser, UsesClauseManagerCore, UseUnitCore, IdeUnitSource,
  VisualFormsPicture, FrmeOptionPageVisualForms, FaultRules, KeyFaultGuard, InheritedFormCreator;

const
  /// <summary>The IDE's View > Forms item, which the window's item follows.  In <c>bds.exe</c> and
  /// <c>coreide370.bpl</c> of both IDEs, checked 2026-12-21.</summary>
  cViewFormsMenuItemName = 'ViewFormItem';
  /// <summary>The window's identifier in the IDE's desktop files.</summary>
  cDockableIdentifier = 'DDevExtensions.VisualForms';
  /// <summary>How often the open forms are looked at, in milliseconds.</summary>
  cLookIntervalMs   = 1000;
  /// <summary>The pause between the pictures of a capture of every form, in milliseconds: the IDE handles the user's
  /// input in it, Escape included.</summary>
  cCaptureIntervalMs = 50;
  /// <summary>How many of those pauses a designer gets to show itself: the IDE does it after it was asked to.</summary>
  cMaxWaits         = 40;
  /// <summary>How many open forms are looked at in one such look:  each costs a few file-system calls, which are slow
  /// where the project is on a network share.</summary>
  cLooksATick       = 8;
  /// <summary>How long the thumbnails' size must stay as it is before it is stored, in milliseconds.</summary>
  cSaveDelayMs      = 1000;
  /// <summary>How long no key or mouse may have been used before a question comes by itself, in milliseconds.</summary>
  cIdleToAskMs      = 2000;
  /// <summary>The caption of the options page.</summary>
  cPageCaption      = 'Visual Forms';

type
  /// <summary>The shortcut's binding in the code editor, whose own key handling takes some chords before the main menu
  /// sees them ( Activate Project's live test, 4.6.4 ), so the action's shortcut alone may do nothing there.</summary>
  TVisualFormsBinding = class( TNotifierObject, IOTAKeyboardBinding )
  private
    /// <summary>The feature; nil once detached.</summary>
    FOwner: TVisualFormsConfig;
    /// <summary>The key handler: opens the window.</summary>
    /// <param name="Context">The key context.</param>
    /// <param name="KeyCode">The shortcut pressed.</param>
    /// <param name="BindingResult">Handled when the action ran, else unhandled.</param>
    procedure ShowKey( const Context: IOTAKeyContext; KeyCode: TShortCut; var BindingResult: TKeyBindingResult );
  public
    /// <summary>Creates the binding for the feature.</summary>
    /// <param name="AOwner">The feature.</param>
    constructor Create( const AOwner: TVisualFormsConfig );
    /// <summary>Stops calling the feature, before its registration is released.</summary>
    procedure Detach;
    /// <summary>A partial binding: it adds a key to the IDE's keymap.</summary>
    /// <returns><c>btPartial</c>.</returns>
    function GetBindingType: TBindingType;
    /// <summary>The name shown in the IDE's key mapping list.</summary>
    /// <returns>The display name.</returns>
    function GetDisplayName: string;
    /// <summary>The binding's unique name.</summary>
    /// <returns>The name.</returns>
    function GetName: string;
    /// <summary>Binds the shortcut, when it can be bound.</summary>
    /// <param name="BindingServices">The IDE's binding services.</param>
    procedure BindKeyboard( const BindingServices: IOTAKeyBindingServices );
    /// <summary>The IDE dropped the binding: tells the feature, which lets go of the registration.</summary>
    procedure Destroyed;
  end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    VisualFormsConfig := TVisualFormsConfig.Create;
    RegisterShortCutSource( cVisualFormsShortCuts,
      function: TArray<TShortCutUse>
      begin
        Result      := [ TShortCutUse.Make( cVisualFormsShortCuts, 'Visual Forms', VisualFormsConfig.ShortCut ) ];
      end );
  end
  else
  begin
    UnregisterShortCutSource( cVisualFormsShortCuts );
    FreeAndNil( VisualFormsConfig );
  end;
end;

const
  /// <summary>The feature's tab in the Messages view.</summary>
  cMessageGroup = 'Visual Forms';

/// <summary>Writes a note to the feature's tab of the Messages view when the Messages setting asks for its kind; a
/// problem also brings the tab forward, unless the feature is working by itself ( <c>Quiet</c> ).  Before the feature starts and after it stops, the default
/// setting applies.
/// </summary>
/// <param name="ANote">The note's kind.</param>
/// <param name="AText">The note.</param>
procedure Note( const ANote: TVisualFormNote; const AText: string );
begin
  var eSetting      := vfmProblems;
  var bQuiet        := False;
  if VisualFormsConfig <> nil then
  begin
    eSetting        := VisualFormsConfig.Messages;
    bQuiet          := VisualFormsConfig.Quiet;
  end;
  if NoteWanted( eSetting, ANote ) then
    NoteInMessageGroup( cMessageGroup, AText, ( ANote = vfnProblem ) and not bQuiet );
end;

/// <summary>Adds the ancestor's unit to a new inherited module's interface uses clause:  the IDE writes the class as
/// <c>class( TAncestor )</c> but, given no source of ours, names only its standard units, so the unit would not compile.
/// The edit is planned as Use Unit plans its own.  A unit that cannot be read or changed safely is said in the Messages
/// view and left as the IDE made it.</summary>
/// <param name="AModule">The module <c>CreateModule</c> made.</param>
/// <param name="AFormFile">The ancestor's form file.</param>
procedure UseAncestorUnit( const AModule: IOTAModule; const AFormFile: string );
var
  xSource           : IOTASourceEditor;
  aEdits            : TArray<TUsesEdit>;
  sMessage          : string;
begin
  var sPas          := ChangeFileExt( AFormFile, '.pas' );
  // The heading, not the file name, is the unit's name ( a dotted name may be cut short in the file's )
  var sUnit         := ChangeFileExt( ExtractFileName( sPas ), '' );
  if FileExists( sPas ) then
    sUnit           := GetUnitNameFromFile( sPas );
  xSource           := nil;
  for var I := 0 to AModule.ModuleFileCount - 1 do
    if Supports( AModule.ModuleFileEditors[ I ], IOTASourceEditor, xSource ) and
      SameText( ExtractFileExt( xSource.FileName ), '.pas' ) then
      Break
    else
      xSource       := nil;
  if ( xSource = nil ) or ( sUnit = '' ) then
  begin
    Note( vfnProblem, Format( 'Visual Forms: add %s to the new unit''s uses clause:  its source could not be found.',
      [ sUnit ] ) );
    Exit;
  end;
  var oParser       := TDesignerParser.Create( xSource.FileName, GetEditorSource( xSource ) );
  try
    var xProject    := GetActiveProject;
    if xProject <> nil then
    begin
      oParser.Platform := xProject.CurrentPlatform;
      oParser.Defines.AddStrings( ProjectActiveDefines( xProject ).Split( [ ';' ] ) );
      oParser.IncludeDirs.AddStrings( ProjectIncludeDirs( xProject ) );
    end;
    // An include file open in the editor counts as it stands there, saved or not
    oParser.OnReadInclude := ReadUnitSource;
    oParser.ParseUsesOnly;
    if oParser.ParseError then
    begin
      Note( vfnProblem, Format( 'Visual Forms: add %s to %s''s uses clause:  the new unit could not be read.', [ sUnit,
        ExtractFileName( xSource.FileName ) ] ) );
      Exit;
    end;
    var rRequest    := Default( TUseUnitRequest );
    rRequest.UnitNames := [ sUnit ];
    rRequest.RightMargin := 80;
    var xOptions    := ( BorlandIDEServices as IOTAEditorServices ).EditOptions;
    if xOptions <> nil then
      rRequest.RightMargin := xOptions.BufferOptions.RightMargin;
    case PlanUseUnits( oParser, rRequest, aEdits, sMessage ) of
      uoNothingToAdd:
        ; // The IDE named it after all
      uoRefused:
        Note( vfnProblem, Format( 'Visual Forms: add %s to %s''s uses clause:  %s', [ sUnit,
          ExtractFileName( xSource.FileName ), sMessage ] ) );
      uoPlanned:
        ApplyUsesEdits( xSource, aEdits );
    else
      raise EInvalidOperation.Create( 'Visual Forms: an outcome of PlanUseUnits that is not handled' );
    end;
  finally
    oParser.Free;
  end;
end;

{ TVisualFormsBinding }

constructor TVisualFormsBinding.Create( const AOwner: TVisualFormsConfig );
begin
  inherited Create;
  FOwner            := AOwner;
end;

procedure TVisualFormsBinding.Detach;
begin
  FOwner            := nil;
end;

procedure TVisualFormsBinding.BindKeyboard( const BindingServices: IOTAKeyBindingServices );
begin
  if FOwner = nil then
    Exit;
  var iKey          := FOwner.BindableShortCut;
  if iKey <> scNone then
    BindingServices.AddKeyBinding( [ iKey ], ShowKey, nil );
end;

procedure TVisualFormsBinding.ShowKey( const Context: IOTAKeyContext; KeyCode: TShortCut;
  var BindingResult: TKeyBindingResult );
begin
  BindingResult     := krUnhandled;
  if ( FOwner = nil ) or ( FOwner.BindableShortCut = scNone ) or ( FOwner.BindableShortCut <> KeyCode ) then
    Exit;
  if KeyFaults.Run( 'Visual Forms',
    function: Boolean
    begin
      Result        := FOwner.ExecuteShow;
    end ) then
    BindingResult   := krHandled;
end;

procedure TVisualFormsBinding.Destroyed;
begin
  // Last statement: telling the feature can let go of the last reference to this object
  var oOwner        := FOwner;
  FOwner            := nil;
  if oOwner <> nil then
    oOwner.BindingDestroyed;
end;

function TVisualFormsBinding.GetBindingType: TBindingType;
begin
  Result            := btPartial;
end;

function TVisualFormsBinding.GetDisplayName: string;
begin
  Result            := 'DDevExtensions Visual Forms';
end;

function TVisualFormsBinding.GetName: string;
begin
  Result            := 'DDevExtensions.VisualForms';
end;

procedure InitLatePlugin( Unload: Boolean );
begin
  // The first half failed to start ( or is switched off with it ): nothing to add or take out
  if VisualFormsConfig = nil then
    Exit;
  if not Unload then
    VisualFormsConfig.InstallLate
  else
    VisualFormsConfig.UninstallLate;
end;

/// <summary>The unit a form file belongs to.</summary>
/// <param name="AFormFile">The form file.</param>
/// <returns>The <c>.pas</c> file.</returns>
function UnitOf( const AFormFile: string ): string;
begin
  Result            := ChangeFileExt( AFormFile, '.pas' );
end;

/// <summary>Whether the IDE waits for an answer: a modal dialog is up, of its own or of Windows.</summary>
/// <returns>True while it does.</returns>
function IDEIsAsking: Boolean;
begin
  Result            := ( Application.ModalLevel > 0 ) or
    ( ( Application.MainForm <> nil ) and not IsWindowEnabled( Application.MainForm.Handle ) );
end;

/// <summary>Whether Windows can draw the windows on a control: it is showing, and not on a minimised window.</summary>
/// <param name="AControl">The control.</param>
/// <returns>True when it can.</returns>
function IsShowing( const AControl: TWinControl ): Boolean;
begin
  Result            := IsWindowVisible( AControl.Handle ) and not IsIconic( GetAncestor( AControl.Handle, GA_ROOT ) );
end;

/// <summary>Finds a module's form editor.</summary>
/// <param name="AModule">The module.</param>
/// <param name="AEditor">The editor; nil when there is none, as for a form open as text.</param>
/// <returns>True when there is one.</returns>
function TryGetFormEditor( const AModule: IOTAModule; out AEditor: IOTAFormEditor ): Boolean;
begin
  AEditor           := nil;
  for var iEditor := 0 to AModule.ModuleFileCount - 1 do
    if Supports( AModule.ModuleFileEditors[ iEditor ], IOTAFormEditor, AEditor ) then
      Exit( True );
  Result            := False;
end;

/// <summary>Whether the user is at work:  a key or the mouse was used in the last moments, in any program.</summary>
/// <returns>True while they are; False too when Windows does not say.</returns>
function UserIsActive: Boolean;
var
  rInput            : TLastInputInfo;
begin
  rInput            := Default( TLastInputInfo );
  rInput.cbSize     := SizeOf( rInput );
  if not GetLastInputInfo( rInput ) then
    Exit( False );
  // Both count 32 bits and start again at 0 after 49.7 days
  Result            := ( ( Int64( GetTickCount ) - Int64( rInput.dwTime ) ) and $FFFFFFFF ) < cIdleToAskMs;
end;

type
  /// <summary>The form designer's Capture Form:  offered for a form of the active project, whatever is selected on it.
  /// </summary>
  TVisualFormsDesignerVerb = class( TSelectionEditor )
  private
    /// <summary>The form file of the designer's form.</summary>
    /// <returns>The form file; '' when it is not one of the active project's forms, or Visual Forms is not running.
    /// </returns>
    function FormFile: string;
  public
    /// <summary>Takes the picture once the menu has closed, so it is not in the picture.</summary>
    /// <param name="Index">The verb, 0.</param>
    /// <param name="List">The selection; not used.</param>
    procedure ExecuteVerb( Index: Integer; const List: IDesignerSelections ); override;
    /// <summary>The verb's caption.</summary>
    /// <param name="Index">The verb, 0.</param>
    /// <returns>Capture Form.</returns>
    function GetVerb( Index: Integer ): string; override;
    /// <summary>One verb for a form of the active project, none otherwise.</summary>
    /// <returns>The count.</returns>
    function GetVerbCount: Integer; override;
    /// <summary>Greys the verb out while Capture All runs, a picture is being taken or a question is open.</summary>
    /// <param name="Index">The verb, 0.</param>
    /// <param name="AItem">Its menu item.</param>
    procedure PrepareItem( Index: Integer; const AItem: IMenuItem ); override;
  end;

var
  /// <summary>The feature the designer verb works for; nil when the verb is not registered.</summary>
  GVerbOwner: TVisualFormsConfig = nil;

function TVisualFormsDesignerVerb.FormFile: string;
var
  intfEditor        : IOTAFormEditor;
  intfNative        : INTAFormEditor;
begin
  Result            := '';
  if ( GVerbOwner = nil ) or ( Designer = nil ) or ( Designer.Root = nil ) then
    Exit;
  // By the designer's own root, not its name:  two open projects can each have a Form1
  var intfServices  := BorlandIDEServices as IOTAModuleServices;
  for var iModule := 0 to intfServices.ModuleCount - 1 do
  begin
    var intfModule  := intfServices.Modules[ iModule ];
    if not TryGetFormEditor( intfModule, intfEditor ) or not Supports( intfEditor, INTAFormEditor, intfNative ) then
      Continue;
    // A dormant form is not the one clicked, and asking it for its root would wake it
    var intfDesigner := intfNative.FormDesigner;
    if ( intfDesigner <> nil ) and not intfDesigner.IsDormant and ( intfDesigner.Root = Designer.Root ) then
    begin
      if GVerbOwner.IsProjectForm( intfEditor.FileName ) then
        Result      := intfEditor.FileName;
      Exit;
    end;
  end;
end;

procedure TVisualFormsDesignerVerb.ExecuteVerb( Index: Integer; const List: IDesignerSelections );
begin
  var sFile         := FormFile;
  if sFile = '' then
    Exit;
  // The menu is still on the screen while its verb runs
  TThread.ForceQueue( nil,
    procedure
    begin
      if GVerbOwner <> nil then
        GVerbOwner.CaptureForm( sFile );
    end );
end;

function TVisualFormsDesignerVerb.GetVerb( Index: Integer ): string;
begin
  Result            := 'Capture Form';
end;

function TVisualFormsDesignerVerb.GetVerbCount: Integer;
begin
  Result            := Ord( FormFile <> '' );
end;

procedure TVisualFormsDesignerVerb.PrepareItem( Index: Integer; const AItem: IMenuItem );
begin
  inherited PrepareItem( Index, AItem );
  AItem.Enabled     := ( GVerbOwner <> nil ) and not GVerbOwner.IsCapturing and not GVerbOwner.IsBusy;
end;

{ TVisualFormsDockable }

constructor TVisualFormsDockable.Create( const AOwner: TVisualFormsConfig );
begin
  FOwner            := AOwner;
  // Registers itself
  inherited Create;
end;

procedure TVisualFormsDockable.Detach;
begin
  FOwner            := nil;
end;

procedure TVisualFormsDockable.FrameCreated( AFrame: TCustomFrame );
begin
  inherited FrameCreated( AFrame );
  if FOwner <> nil then
    FOwner.FrameCreatedByIDE( AFrame );
end;

function TVisualFormsDockable.GetCaption: string;
begin
  if FOwner = nil then
    Result          := cWindowCaption
  else
    Result          := WindowCaption( FOwner.FProjectFile, FOwner.FProjectInCaption );
end;

function TVisualFormsDockable.GetFrameClass: TCustomFrameClass;
begin
  Result            := TVisualFormsFrame;
end;

function TVisualFormsDockable.GetIdentifier: string;
begin
  Result            := cDockableIdentifier;
end;

{ TVisualFormsConfig }

constructor TVisualFormsConfig.Create;
begin
  inherited Create( AppDataDirectory + '\VisualForms.xml', 'VisualForms' );
  // A raise here runs the destructor, which takes out whatever was made
  FPending          := TQueue<string>.Create;
  FFailed           := TDictionary<string, Int64>.Create;
  FSaveAnswers      := TVisualFormSaveAnswers.Create;
  FDrawnFrom        := TDictionary<string, Pointer>.Create;
  FTimer            := TTimer.Create( nil );
  FTimer.Enabled    := False;
  FTimer.Interval   := cLookIntervalMs;
  FTimer.OnTimer    := Tick;
  FSaveTimer        := TTimer.Create( nil );
  FSaveTimer.Enabled := False;
  FSaveTimer.Interval := cSaveDelayMs;
  FSaveTimer.OnTimer := SaveSize;
  FVerbGroup        := -1;
  // Registered now, inside InitWizard, so a desktop that holds the window can restore it
  RegisterDockable;
end;

destructor TVisualFormsConfig.Destroy;
begin
  FShutDown         := True;
  try
    FreeAndNil( FTimer );
    try
      // The IDE is closing: a size that cannot be stored is only logged
      if ( FSaveTimer <> nil ) and FSaveTimer.Enabled then
        SaveSize( nil );
    finally
      FreeAndNil( FSaveTimer );
      try
        // Normally done by the late loader already; taken out here too if it was not
        UninstallLate;
      finally
        // UnregisterDockableForm frees the form the IDE made for the registration, docked or floating, and with it the
        // frame; the frame is detached first, so it tells nobody
        if FFrame <> nil then
          FFrame.Detach;
        FFrame      := nil;
        var oDockable := FDockable;
        FDockable   := nil;
        try
          if oDockable <> nil then
          begin
            oDockable.Detach;
            oDockable.Unregister;
          end;
        finally
          FDockableIntf := nil;
        end;
      end;
    end;
  finally
    FreeAndNil( FCache );
    FreeAndNil( FDrawnFrom );
    FreeAndNil( FFailed );
    FreeAndNil( FSaveAnswers );
    FreeAndNil( FPending );
    inherited Destroy;
  end;
end;

procedure TVisualFormsConfig.Init;
begin
  inherited Init;
  FThumbWidth       := cDefaultThumbWidth;
  FThumbHeight      := cDefaultThumbHeight;
  FZoomPercent      := 20;
  FLayout           := vflFitWidth;
  FPerRow           := 4;
  FCaptureOpenForms := True;
  FAskAfterSave     := False;
  FShowPreview      := True;
  FPreviewNeedsCtrl := True;
  FProjectInCaption := True;
  FMessages         := vfmProblems;
  FShortCut         := Vcl.Menus.ShortCut( VK_F12, [ ssCtrl, ssShift ] );
  FPictureFolder    := '';
  FShowToolbar      := True;
  FShowStatusBar    := True;
end;

function TVisualFormsConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( cPageCaption, TFrameOptionPageVisualForms, Self );
end;

function TVisualFormsConfig.Look: TVisualFormsLook;
begin
  Result            := TVisualFormsLook.Make( FThumbWidth, FThumbHeight, FZoomPercent, Ord( FLayout ), FPerRow );
end;

function TVisualFormsConfig.PictureRoot: string;
begin
  var sDefault      := AppDataDirectory + '\VisualForms';
  var sProblem      := PictureFolderProblem( FPictureFolder );
  if sProblem = '' then
    Exit( VisualFormsCore.PictureFolder( FPictureFolder, sDefault ) );
  if not FFolderReported then
  begin
    FFolderReported := True;
    Note( vfnProblem, Format( 'Visual Forms: the pictures folder "%s" in the settings cannot be used ( %s ), so the ' +
      'default, %s, is used.', [ FPictureFolder, sProblem, sDefault ] ) );
  end;
  Result            := VisualFormsCore.PictureFolder( '', sDefault );
end;

procedure TVisualFormsConfig.ApplySettings;
begin
  // The action's shortcut is its menu items': the IDE's main menu runs it from any window it sees keys for
  if FShowAction <> nil then
    FShowAction.ShortCut := BindableShortCut;
  // The code editor can take such chords before the menu: the same key is bound there too
  var iWanted       := scNone;
  if FActions <> nil then
    iWanted         := BindableShortCut;
  if ( iWanted <> FBoundShortCut ) or ( ( iWanted <> scNone ) and ( FBinding = nil ) ) then
  begin
    UnregisterBinding;
    if iWanted <> scNone then
      RegisterBinding;
  end;
  if FFrame <> nil then
  begin
    FFrame.ChangeLook( Look );
    FFrame.SetPreview( FShowPreview, FPreviewNeedsCtrl );
  end;
  ShowCaption;
end;

function TVisualFormsConfig.BindableShortCut: TShortCut;
begin
  if ( FShortCut <> scNone ) and IsUsableShortCut( FShortCut ) then
    Result          := FShortCut
  else
    Result          := scNone;
end;

procedure TVisualFormsConfig.RegisterBinding;
var
  intfKeyboard      : IOTAKeyboardServices;
begin
  if not Supports( BorlandIDEServices, IOTAKeyboardServices, intfKeyboard ) then
    raise ENotSupportedException.Create( 'Visual Forms: the IDE has no keyboard services' );
  var oBinding      := TVisualFormsBinding.Create( Self );
  var intfBinding   : IOTAKeyboardBinding := oBinding;
  // The service is looked up again when removing, not held from here
  FBinding          := TIndexedLifetime.Create( intfBinding, intfKeyboard.AddKeyboardBinding( intfBinding ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAKeyboardServices ).RemoveKeyboardBinding( AIndex );
    end );
  FBindingObject    := oBinding;
  FBoundShortCut    := BindableShortCut;
end;

procedure TVisualFormsConfig.UnregisterBinding;
begin
  if FBindingObject <> nil then
    TVisualFormsBinding( FBindingObject ).Detach;
  FBindingObject    := nil;
  FBoundShortCut    := scNone;
  TIndexedLifetime.ReleaseAndNil( FBinding );
end;

procedure TVisualFormsConfig.BindingDestroyed;
begin
  FBindingObject    := nil;
  FBoundShortCut    := scNone;
  if FBinding <> nil then
    FBinding.Abandon;
end;

function TVisualFormsConfig.ExecuteShow: Boolean;
begin
  // TCustomAction.Execute runs OnUpdate first and the handler only when enabled, as the menu does
  Result            := ( FShowAction <> nil ) and FShowAction.Execute;
end;

procedure TVisualFormsConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FViewItem then
      FViewItem     := nil;
    if AComponent = FToolsItem then
      FToolsItem    := nil;
  end;
end;

procedure TVisualFormsConfig.RegisterDockable;
begin
  if FShutDown or ( FDockable <> nil ) then
    Exit;
  var oDockable     := TVisualFormsDockable.Create( Self );
  FDockable         := oDockable;
  FDockableIntf     := oDockable;
end;

procedure TVisualFormsConfig.InstallLate;
begin
  if FShutDown or ( FActions <> nil ) then
    Exit;
  InstallMenus;
  RegisterDesignerVerb;
  ApplySettings;
end;

procedure TVisualFormsConfig.UninstallLate;
begin
  try
    UnregisterDesignerVerb;
  finally
    RemoveMenus;
  end;
end;

procedure TVisualFormsConfig.RegisterDesignerVerb;
begin
  if FVerbGroup >= 0 then
    Exit;
  // There is no unregister for one editor:  the IDE frees a package's editors by their group, so the verb gets one of
  // its own, and the group the IDE had open is put back for whoever registers next
  var iWas          := CurrentGroup;
  FVerbGroup        := NewEditorGroup;
  try
    RegisterSelectionEditor( TComponent, TVisualFormsDesignerVerb );
  finally
    CurrentGroup    := iWas;
  end;
  GVerbOwner        := Self;
end;

procedure TVisualFormsConfig.UnregisterDesignerVerb;
begin
  if GVerbOwner = Self then
    GVerbOwner      := nil;
  if FVerbGroup < 0 then
    Exit;
  var iGroup        := FVerbGroup;
  FVerbGroup        := -1;
  FreeEditorGroup( iGroup );
end;

function TVisualFormsConfig.IsBusy: Boolean;
begin
  Result            := FBusy;
end;

function TVisualFormsConfig.IsProjectForm( const AFormFile: string ): Boolean;
begin
  // This runs as a menu opens:  one question to the project, not a walk through its files
  var intfProject   := ToolsAPIHelpers.GetActiveProject;
  if ( intfProject = nil ) or not SameText( ExtractFileExt( AFormFile ), '.dfm' ) then
    Exit( False );
  var intfInfo      := intfProject.FindModuleInfo( UnitOf( AFormFile ) );
  Result            := ( intfInfo <> nil ) and ( intfInfo.FormName <> '' ) and FileExists( AFormFile );
end;

function TVisualFormsConfig.IsListed( const AFormFile: string ): Boolean;
begin
  for var rForm in FForms do
    if SameText( rForm.FormFile, AFormFile ) then
      Exit( True );
  Result            := False;
end;

procedure TVisualFormsConfig.InstallMenus;
begin
  Inc( FQuiet );
  try
    InstallMenusNow;
  finally
    Dec( FQuiet );
  end;
end;

procedure TVisualFormsConfig.InstallMenusNow;
var
  intfServices      : INTAServices;
begin
  FActions          := TActionList.Create( nil );
  FShowAction       := TAction.Create( FActions );
  FShowAction.Caption := cWindowCaption;
  FShowAction.Hint  := 'Show the project''s forms as pictures';
  FShowAction.Category := 'DDevExtensions';
  FShowAction.OnExecute := ShowExecute;
  FShowAction.ActionList := FActions;

  // Tools > DDevExtensions > Units first: it needs no IDE anchor.  The DDevExtensions menu is made before the late
  // loaders run
  var oGroup        := DDevExtensionsMenuGroup( mgUnits );
  if oGroup = nil then
    Note( vfnProblem, 'Visual Forms: the Tools > DDevExtensions menu was not found, so Tools > DDevExtensions > Units > ' +
      'Visual Forms is left out.  View > Visual Forms opens the window.' )
  else
  begin
    FToolsItem      := TMenuItem.Create( nil );
    FToolsItem.FreeNotification( Self );
    FToolsItem.Action := FShowAction;
    oGroup.Add( FToolsItem );
  end;

  // View > Visual Forms, after Forms...; left out, and said, when that cannot be found
  if not Supports( BorlandIDEServices, INTAServices, intfServices ) or ( FindMenuItem( cViewFormsMenuItemName ) = nil ) then
  begin
    Note( vfnProblem, 'Visual Forms: the IDE''s View > Forms item was not found, so View > Visual Forms is left out.  ' +
      'Tools > DDevExtensions > Units opens the window.' );
    Exit;
  end;
  FViewItem         := TMenuItem.Create( nil );
  FViewItem.FreeNotification( Self );
  FViewItem.Action  := FShowAction;
  intfServices.AddActionMenu( cViewFormsMenuItemName, FShowAction, FViewItem, True, False );
end;

procedure TVisualFormsConfig.RemoveMenus;
begin
  try
    try
      // The binding runs the action: it goes first, and the menus go even when it cannot be taken out
      UnregisterBinding;
    finally
      // Freeing the items takes them out of their menus ( the Units group goes too when this was its last item )
      DDevExtensionsMenuRemove( FToolsItem );
    end;
  finally
    FreeAndNil( FViewItem );
    // The list frees its action
    FShowAction     := nil;
    FreeAndNil( FActions );
  end;
end;

procedure TVisualFormsConfig.ShowExecute( Sender: TObject );
begin
  if FShutDown or ( FDockable = nil ) then
    Exit;
  if FFrame = nil then
    FDockable.OpenWindow;
  if FFrame = nil then
    raise EInvalidOpException.Create( 'The IDE did not make the Visual Forms window' );
  var oForm         := GetParentForm( FFrame, False );
  if oForm <> nil then
    oForm.Show;
  // Again here:  the IDE may hand the frame over before it is placed in its window
  ShowCaption;
  ListForms( False );
  FFrame.FocusForms;
end;

procedure TVisualFormsConfig.FrameCreatedByIDE( AFrame: TCustomFrame );
begin
  if FShutDown then
    Exit;
  // Should the IDE make a second one before it frees the first, only the last may call back
  if ( FFrame <> nil ) and ( FFrame <> AFrame ) then
    FFrame.Detach;
  FFrame            := AFrame as TVisualFormsFrame;
  FFrame.Attach( Self, IDEThemeColor, Look );
  FFrame.ShowChrome( FShowToolbar, FShowStatusBar );
  FFrame.SetPreview( FShowPreview, FPreviewNeedsCtrl );
  FFrame.ShowUnreadable( ( FCache = nil ) and ( FProjectFile <> '' ) );
  FFrame.ShowForms( FForms );
  ShowCaption;
  // Made again during Capture All ( the window undocked, say ):  a new frame knows nothing of it
  if ( FPending.Count > 0 ) or ( FWaitingFile <> '' ) then
    ShowLeft;
  // Not listed here: a desktop restores the window while its project is still opening
  FTimer.Enabled    := True;
end;

procedure TVisualFormsConfig.FrameDestroyed( const AFrame: TObject );
begin
  if AFrame <> FFrame then
    Exit;
  FFrame            := nil;
  // With its window gone a capture of every form ends:  the next window does not go on with it.  The form it opened is
  // closed at the next tick, not here, inside the frame's destructor
  FReturnTo         := '';
  FStopWanted       := IsCapturing;
  if FTimer <> nil then
    FTimer.Enabled  := FStopWanted;
end;

procedure TVisualFormsConfig.ShowCaption;
begin
  if FFrame = nil then
    Exit; // no window:  the next one is given it when it is made
  // The window the frame sits in, not the one that window may be docked in
  var oForm         := GetParentForm( FFrame, False );
  if oForm = nil then
    Exit; // not placed yet:  it is given it when the IDE hands the frame over
  var sCaption      := WindowCaption( FProjectFile, FProjectInCaption );
  if oForm.Caption <> sCaption then
    oForm.Caption   := sCaption;
end;

function TVisualFormsConfig.WindowShowing: Boolean;
begin
  // Asked of Windows: the frame's own Showing stays True when its window closes or another tab is chosen
  Result            := ( FFrame <> nil ) and FFrame.HandleAllocated and IsWindowVisible( FFrame.Handle );
end;

procedure TVisualFormsConfig.Tick( Sender: TObject );
begin
  // Behind a question of the IDE a form may be half loaded, or its modules in the middle of closing
  if IDEIsAsking or not Application.Active then
    FEscapeElsewhere := True;
  if FShutDown or FBusy or IDEIsAsking then
    Exit;
  if FStopWanted then
  begin
    FStopWanted     := False;
    StopCapture;
    FTimer.Enabled  := FFrame <> nil;
    Exit;
  end;
  if IsCapturing then
  begin
    // Asked of the keyboard: the forms brought forward take the focus, so the window does not get the key
    // Its sign bit: down now.  Any other: pressed since it was last asked
    var iEscape     := GetAsyncKeyState( VK_ESCAPE );
    var bStop       := ( iEscape <> 0 ) and not FEscapeElsewhere;
    FEscapeElsewhere := FEscapeElsewhere and ( ( iEscape < 0 ) or not Application.Active );
    if bStop then
    begin
      StopCapture;
      Exit;
    end;
    // Goes on while the window is hidden: the forms it opens can come forward over it
    CaptureNextPending;
    Exit;
  end;
  if not WindowShowing then
    Exit;
  ListForms( False );
  // Only while the IDE is in front: it looks for files changed by other programs when it comes forward, and until then an
  // open form may be older than its file
  if FCaptureOpenForms and Application.Active then
    CaptureOneOpenForm;
end;

function TVisualFormsConfig.ChangeProject( const AProjectFile: string ): Boolean;
begin
  if SameText( AProjectFile, FProjectFile ) and ( ( FCache <> nil ) or ( AProjectFile = '' ) ) then
    Exit( True );
  // Tried again for the same project, there is nothing to clear
  if SameText( AProjectFile, FProjectFile ) and not FIndexRetry.Due( GetTickCount64 ) then
    Exit( False );
  if not SameText( AProjectFile, FProjectFile ) then
    FIndexRetry.Reset;
  StopWaiting;
  // The change ends a Capture All without EndCapture, which would have named these
  if Length( FAllLeftOut ) > 0 then
    Note( vfnProblem, 'Visual Forms: ' + LeftOutText( FAllLeftOut ) );
  // What was left of the last project's capture is no concern of this one, nor is its total
  FPending.Clear;
  FAllCount         := 0;
  FAllTaken         := 0;
  FAllStopped       := False;
  FAllLeftOut       := nil;
  FReplaceAllowed   := '';
  FReturnTo         := '';
  FTimer.Interval   := cLookIntervalMs;
  FFailed.Clear;
  FSaveAnswers.Clear;
  FDrawnFrom.Clear;
  FreeAndNil( FCache );
  FCacheRoot        := '';
  FForms            := nil;
  FAwaited          := nil;
  FListedFrom       := '';
  FProjectFile      := AProjectFile;
  ShowCaption;
  if FFrame <> nil then
  begin
    FFrame.ShowCapturing( 0 );
    FFrame.ForgetPictures;
    FFrame.ShowUnreadable( False );
    FFrame.ShowForms( nil );
  end;
  if AProjectFile = '' then
    Exit( True );
  try
    FCacheRoot      := PictureRoot;
    FCache          := TVisualFormCache.Create( ProjectCacheFolder( FCacheRoot, AProjectFile ) );
    FIndexRetry.Reset;
    Result          := True;
  except
    // Mostly the other IDE writing it, over in a moment; else a disk that cannot be read, or a file refused
    on E: EStreamError do
    begin
      Result        := False;
      if FFrame <> nil then
        FFrame.ShowUnreadable( True );
      if FIndexRetry.Failed( GetTickCount64 ) then
      begin
        Inc( FQuiet );
        try
          Note( vfnProblem, Format( 'Visual Forms: the forms of %s are not shown, because the record of their pictures ' +
            'cannot be read.  It is tried again every half minute, or at once with Refresh.  %s', [ ExtractFileName(
            AProjectFile ), E.Message ] ) );
        finally
          Dec( FQuiet );
        end;
      end;
    end;
  end;
end;

procedure TVisualFormsConfig.ListForms( const AForce: Boolean );
var
  rPicture          : TVisualFormPicture;
begin
  if FBusy then
    Exit; // a capture is using the cache, which another project would replace; the next tick lists them
  // The options page chose another folder for the pictures: the shown project's are read from there from now on, once a
  // capture under way has ended
  if ( FCache <> nil ) and not IsCapturing and not SameText( FCacheRoot, PictureRoot ) then
    ChangeProject( '' );
  var intfProject   := ToolsAPIHelpers.GetActiveProject;
  var sProject      := '';
  if intfProject <> nil then
    sProject        := intfProject.FileName;
  if not ChangeProject( sProject ) or ( FCache = nil ) then
    Exit;

  // Cheap enough for every second: the project's own list is read only when a file was opened, closed, renamed, added or
  // removed
  var oOpen         := TDictionary<string, Boolean>.Create;
  try
    var sListedFrom := intfProject.GetModuleCount.ToString;
    var intfModules := BorlandIDEServices as IOTAModuleServices;
    for var iModule := 0 to intfModules.ModuleCount - 1 do
    begin
      var sFile     := LowerCase( intfModules.Modules[ iModule ].FileName );
      oOpen.AddOrSetValue( sFile, True );
      sListedFrom   := sListedFrom + '|' + sFile;
    end;
    if not AForce and ( sListedFrom = FListedFrom ) and not AnyFormFileMade( FAwaited ) then
      Exit;
    FListedFrom     := sListedFrom;
    FAwaited        := nil;

    var oForms      := TList<TVisualForm>.Create;
    try
      for var iModule := 0 to intfProject.GetModuleCount - 1 do
      begin
        var intfInfo := intfProject.GetModule( iModule );
        if ( intfInfo.FormName = '' ) or ( intfInfo.FileName = '' ) then
          Continue;
        var rForm: TVisualForm;
        rForm.FormFile := ChangeFileExt( intfInfo.FileName, '.dfm' );
        if not FileExists( rForm.FormFile ) then
        begin
          // An FMX form, or a unit not saved yet, which is listed once it is
          if AwaitsFormFile( rForm.FormFile ) then
            FAwaited := FAwaited + [ rForm.FormFile ];
          Continue;
        end;
        rForm.FormName := intfInfo.FormName;
        rForm.Kind  := KindOfDesignClass( intfInfo.DesignClass );
        // What was drawn knows better: a frame made from a frame of the project's own is listed as a form
        if FCache.TryGetPicture( rForm.FormFile, rPicture ) then
          rForm.Kind := rPicture.Kind;
        rForm.IsOpen := oOpen.ContainsKey( LowerCase( intfInfo.FileName ) );
        oForms.Add( rForm );
      end;
      FForms        := oForms.ToArray;
    finally
      oForms.Free;
    end;
  finally
    oOpen.Free;
  end;
  TidyPictures;
  if FFrame <> nil then
    FFrame.ShowForms( FForms );
end;

procedure TVisualFormsConfig.TidyPictures;
begin
  Inc( FQuiet );
  try
    try
      FCache.Tidy( FForms );
    except
      // The folder or a picture:  read-only, or held by another program
      on E: EInOutError do
        Note( vfnProblem, 'Visual Forms: the pictures of renamed or deleted forms were not tidied up.  ' + E.Message );
      on E: EOSError do
        Note( vfnProblem, 'Visual Forms: the pictures of renamed or deleted forms were not tidied up.  ' + E.Message );
      on E: EStreamError do
        Note( vfnProblem, 'Visual Forms: the pictures of renamed or deleted forms were not tidied up.  ' + E.Message );
    end;
  finally
    Dec( FQuiet );
  end;
end;

procedure TVisualFormsConfig.CaptureOneOpenForm;
begin
  Inc( FQuiet );
  try
    CaptureOneOpenFormNow;
  finally
    Dec( FQuiet );
  end;
end;

procedure TVisualFormsConfig.CaptureOneOpenFormNow;
var
  iStamp, iFailed   : Int64;
  rPicture          : TVisualFormPicture;
  bYes              : Boolean;
begin
  if FCache = nil then
    Exit;
  // A few a tick, going on next time where this one stops
  var iLooks        := 0;
  for var iStep := 0 to High( FForms ) do
  begin
    var iForm       := ( FLookFrom + iStep ) mod Length( FForms );
    var rForm       := FForms[ iForm ];
    if not rForm.IsOpen then
      Continue;
    if iLooks = cLooksATick then
    begin
      FLookFrom     := iForm;
      Exit;
    end;
    Inc( iLooks );
    var bCurrent    := FCache.IsCurrent( rForm.FormFile );
    if bCurrent and not FDrawnFrom.ContainsKey( LowerCase( rForm.FormFile ) ) then
      Continue;
    // The user chose that picture:  only Capture Form, which asks, takes the form's own in its place
    if IsReplaced( rForm.FormFile ) then
      Continue;
    if not TryGetFormStamp( rForm.FormFile, iStamp ) then
      Continue;
    if FFailed.TryGetValue( LowerCase( rForm.FormFile ), iFailed ) and ( iFailed = iStamp ) then
      Continue;
    var intfModule  := FindOpenModule( rForm.FormFile );
    // With changes not saved the picture would not be of the file: it is taken once they are
    if ( intfModule = nil ) or IsModuleModified( intfModule ) or
      ( bCurrent and not LoadedAgain( intfModule, rForm.FormFile ) ) then
      Continue;
    intfModule      := nil;
    // Changed since its picture was taken ( saved, mostly ):  asked first when the options say so, once a save
    if FAskAfterSave and not bCurrent and FCache.TryGetPicture( rForm.FormFile, rPicture ) then
    begin
      if not FSaveAnswers.TryGetAnswer( rForm.FormFile, iStamp, bYes ) then
      begin
        // Not while the user types or clicks:  the keys would go to the question, and answer it
        if UserIsActive then
          Continue;
        bYes        := Confirmed( Format( 'The picture of %s is out of date.  Take it again?', [ rForm.FormName ] ) );
        FSaveAnswers.Answered( rForm.FormFile, iStamp, bYes );
        // The IDE ran on behind the box:  the next tick looks at the form again as it is now, and acts on the answer
        Exit;
      end;
      if not bYes then
        Continue;
    end;
    if Capture( rForm.FormFile, False ) then
      Exit; // one a tick, so many open forms do not hold the IDE up
  end;
end;

function TVisualFormsConfig.LoadedAgain( const AModule: IOTAModule; const AFormFile: string ): Boolean;
var
  intfEditor        : IOTAFormEditor;
  intfNative        : INTAFormEditor;
  pDrawn            : Pointer;
begin
  Result            := False;
  if not FDrawnFrom.TryGetValue( LowerCase( AFormFile ), pDrawn ) or not TryGetFormEditor( AModule, intfEditor ) or
    not Supports( intfEditor, INTAFormEditor, intfNative ) then
    Exit;
  var intfDesigner  := intfNative.FormDesigner;
  if ( intfDesigner <> nil ) and not intfDesigner.IsDormant then
    Result          := Pointer( intfDesigner.Root ) <> pDrawn;
end;

function TVisualFormsConfig.Quiet: Boolean;
begin
  Result            := FQuiet > 0;
end;

function TVisualFormsConfig.IsCapturing: Boolean;
begin
  Result            := ( FPending.Count > 0 ) or ( FWaitingFile <> '' );
end;

function TVisualFormsConfig.IsFormOpen( const AFormFile: string ): Boolean;
begin
  Result            := FindOpenModule( AFormFile ) <> nil;
end;

procedure TVisualFormsConfig.ShowLeft;
begin
  if FFrame <> nil then
    FFrame.ShowCapturing( FPending.Count + Ord( FWaitingFile <> '' ) );
end;

procedure TVisualFormsConfig.CloseAgain( const AModule: IOTAModule; const AFormFile: string );
begin
  if IsModuleModified( AModule ) then
    Exit;
  FDrawnFrom.Remove( LowerCase( AFormFile ) );
  AModule.CloseModule( True );
end;

procedure TVisualFormsConfig.MarkFailed( const AFormFile: string );
var
  iStamp            : Int64;
begin
  if not TryGetFormStamp( AFormFile, iStamp ) then
    iStamp          := 0;
  FFailed.AddOrSetValue( LowerCase( AFormFile ), iStamp );
end;

procedure TVisualFormsConfig.CaptureFailed( const AFormFile, AWhy: string );
begin
  MarkFailed( AFormFile );
  Note( vfnProblem, Format( 'Visual Forms: no picture was taken of %s.  %s', [ ExtractFileName( AFormFile ), AWhy ] ) );
end;

function TVisualFormsConfig.Capture( const AFormFile: string; const AShow: Boolean ): Boolean;
begin
  Result            := False;
  if FBusy or ( FCache = nil ) then
    Exit;
  var bOpened       := False;
  if ( FWaitingFile <> '' ) and SameText( FWaitingFile, AFormFile ) then
  begin
    Inc( FWaits );
    bOpened         := FOpenedToShow;
  end
  else
    FWaits          := 0;
  FWaitingFile      := '';
  FBusy             := True;
  try
    try
      var intfModule := FindOpenModule( AFormFile );
      if intfModule = nil then
      begin
        bOpened     := True;
        // May show a dialog, for a component that is not installed
        intfModule  := ( BorlandIDEServices as IOTAModuleServices ).OpenModule( UnitOf( AFormFile ) );
        if intfModule = nil then
        begin
          CaptureFailed( AFormFile, 'The IDE did not open it.' );
          Exit;
        end;
      end;
      try
        Result      := CaptureModule( intfModule, AFormFile, AShow );
      finally
        if FWaitingFile <> '' then
          FOpenedToShow := bOpened
        else if bOpened then
          CloseAgain( intfModule, AFormFile );
      end;
    except
      // Raised on, so it is not hidden; marked first, or the timer would raise it again every second
      MarkFailed( AFormFile );
      raise;
    end;
  finally
    FBusy           := False;
  end;
end;

function TVisualFormsConfig.CaptureModule( const AModule: IOTAModule; const AFormFile: string;
  const AShow: Boolean ): Boolean;
var
  intfEditor        : IOTAFormEditor;
  intfNative        : INTAFormEditor;
  rPicture          : TVisualFormPicture;
begin
  Result            := False;
  if not TryGetFormEditor( AModule, intfEditor ) or not Supports( intfEditor, INTAFormEditor, intfNative ) then
  begin
    if AShow then
      CaptureFailed( AFormFile, 'Delphi has no form designer for it: it could not load the form, or the form is open as text.' );
    Exit;
  end;
  var intfDesigner  := intfNative.FormDesigner;
  if AShow and ( ( intfDesigner = nil ) or intfDesigner.IsDormant ) then
  begin
    intfEditor.Show;
    intfDesigner    := intfNative.FormDesigner;
  end;
  // Not asked for its root while dormant: that would wake it, and wake it again every second
  if ( intfDesigner = nil ) or intfDesigner.IsDormant then
  begin
    if AShow then
      CaptureFailed( AFormFile, 'Its form designer was not made.' );
    Exit;
  end;

  var oRoot         := intfDesigner.Root;
  var oDrawn: TWinControl := nil;
  rPicture          := Default( TVisualFormPicture );
  rPicture.Kind     := vfkForm;
  if oRoot is TDataModule then
  begin
    // A data module has no window: the designer's, with its components on it, is its owner
    rPicture.Kind   := vfkDataModule;
    if oRoot.Owner is TWinControl then
      oDrawn        := TWinControl( oRoot.Owner );
  end
  else if oRoot is TWinControl then
  begin
    if oRoot is TCustomFrame then
      rPicture.Kind := vfkFrame;
    oDrawn          := TWinControl( oRoot );
  end;
  if oDrawn = nil then
  begin
    CaptureFailed( AFormFile, 'It is no form, frame or data module of the VCL.' );
    Exit;
  end;

  // Windows draws a data module's icons only while its designer is showing
  if ( rPicture.Kind = vfkDataModule ) and not IsShowing( oDrawn ) then
  begin
    if not AShow then
      Exit; // taken once the user looks at it
    if FWaits = 0 then
      intfEditor.Show;
    if not IsShowing( oDrawn ) then
    begin
      if FWaits < cMaxWaits then
        FWaitingFile := AFormFile
      else
        CaptureFailed( AFormFile, 'Its form designer could not be shown; Delphi must not be minimised.' );
      Exit;
    end;
  end;

  rPicture.FormFile := AFormFile;
  rPicture.FormName := oRoot.Name;
  if not TryGetFormStamp( AFormFile, rPicture.Stamp ) then
  begin
    CaptureFailed( AFormFile, 'Its file cannot be read.' );
    Exit;
  end;
  var oPicture: TBitmap := nil;
  try
    try
      oPicture      := DrawnPicture( oDrawn, rPicture.Kind = vfkDataModule );
    except
      // Any class: the form's components draw themselves here, and what one of them raises is neither ours nor known.
      // It is reported, and the form left alone until its file changes
      on E: Exception do
      begin
        CaptureFailed( AFormFile, Format( 'Drawing it raised %s: %s', [ E.ClassName, E.Message ] ) );
        Exit;
      end;
    end;
    try
      // Read again first:  another IDE with the project may have replaced this picture since it was last read
      FCache.Refresh;
      if IsReplaced( AFormFile ) and not SameText( FReplaceAllowed, AFormFile ) then
        Exit;
      FCache.StorePicture( rPicture,
        procedure( AFile: string )
        begin
          SavePicture( oPicture, AFile );
        end );
      FReplaceAllowed := '';
      Result        := True;
    except
      // The folder or the index: full, read-only, or held by another program
      on E: EInOutError do
        CaptureFailed( AFormFile, E.Message );
      on E: EFOpenError do
      begin
        // The other IDE holds the index, for a moment.  Not marked as failed, so the next tick tries an open form again;
        // one opened for its picture is not tried again by itself, so that is said
        if AShow then
          Note( vfnProblem, Format( 'Visual Forms: no picture was taken of %s.  %s', [ ExtractFileName( AFormFile ), E.Message ] ) );
        Exit;
      end;
      on E: EStreamError do
        CaptureFailed( AFormFile, E.Message );
    end;
  finally
    oPicture.Free;
  end;
  if not Result then
    Exit;
  if FAllCount > 0 then
    Inc( FAllTaken );
  Note( vfnActivity, Format( 'Visual Forms: a picture was taken of %s.', [ ExtractFileName( AFormFile ) ] ) );
  FFailed.Remove( LowerCase( AFormFile ) );
  FDrawnFrom.AddOrSetValue( LowerCase( AFormFile ), Pointer( oRoot ) );
  for var iForm := 0 to High( FForms ) do
    if SameText( FForms[ iForm ].FormFile, AFormFile ) and
      ( ( FForms[ iForm ].Kind <> rPicture.Kind ) or ( FForms[ iForm ].FormName <> rPicture.FormName ) ) then
    begin
      FForms[ iForm ].Kind := rPicture.Kind;
      FForms[ iForm ].FormName := rPicture.FormName;
      if FFrame <> nil then
        FFrame.ShowForms( FForms );
    end;
  if FFrame <> nil then
    FFrame.PictureChanged( AFormFile );
end;

function TVisualFormsConfig.AfterSave( const AFormFile: string ): string;
begin
  Result            := AfterSaveText( WindowShowing and FCaptureOpenForms, FAskAfterSave, HasPicture( AFormFile ),
    IsReplaced( AFormFile ) );
end;

procedure TVisualFormsConfig.NoteNotSaved( const AFormFile: string );
begin
  Note( vfnProblem, Format( 'Visual Forms: %s has changes that are not saved.  %s', [ ExtractFileName( AFormFile ),
    AfterSave( AFormFile ) ] ) );
end;

procedure TVisualFormsConfig.CaptureForm( const AFormFile: string );
begin
  if FBusy then
    Exit; // a picture is being taken, or a question is open
  if IsCapturing then
  begin
    // The window does not offer it then, but the form designer's menu asks a moment later than it was chosen.  Capture All
    // does not take this form too when its picture is current or a replacement
    Note( vfnProblem, Format( 'Visual Forms: Capture Form did nothing for %s while other pictures are taken.  Stop that, or ' +
      'let it finish, and try again.', [ ExtractFileName( AFormFile ) ] ) );
    Exit;
  end;
  // The timer lists the forms only while the window shows, and the form designer's own menu needs no window
  if FCache = nil then
    FIndexRetry.Reset; // the user asked:  no waiting
  ListForms( False );
  if not IsListed( AFormFile ) then
    ListForms( True );
  if ( FCache = nil ) and ( FProjectFile <> '' ) then
  begin
    Note( vfnProblem, Format( 'Visual Forms: no picture was taken of %s, because the record of the project''s pictures ' +
      'cannot be read now.  Try again.', [ ExtractFileName( AFormFile ) ] ) );
    Exit;
  end;
  if not IsListed( AFormFile ) then
  begin
    // Another project was made active since the form was chosen:  its picture belongs to the other one's
    Note( vfnProblem, Format( 'Visual Forms: no picture was taken of %s:  it is not a form of the active project.', [
      ExtractFileName( AFormFile ) ] ) );
    Exit;
  end;
  if IsOpenWithChanges( AFormFile ) then
  begin
    NoteNotSaved( AFormFile );
    Exit;
  end;
  FReplaceAllowed   := '';
  if IsReplaced( AFormFile ) then
  begin
    if not Confirmed( Format( 'The picture of %s is one you chose with Replace Picture.' + sLineBreak + sLineBreak +
      'Take a picture of the form in its place?', [ ExtractFileName( AFormFile ) ] ) ) then
      Exit;
    FReplaceAllowed := AFormFile;
  end;
  Capture( AFormFile, True );
  if FWaitingFile = '' then
  begin
    FReplaceAllowed := ''; // taken, or failed:  either way the Yes is spent
    Exit;
  end;
  FEscapeElsewhere  := GetAsyncKeyState( VK_ESCAPE ) < 0;
  FTimer.Interval   := cCaptureIntervalMs; // it is taken at a tick, once the designer is there
  FTimer.Enabled    := True; // off while there is no window, and the form designer's own menu needs none
  ShowLeft;
end;

procedure TVisualFormsConfig.CaptureAll;
begin
  if FShutDown or FBusy or IsCapturing then
    Exit;
  RefreshForms;
  if FCache = nil then
  begin
    if FProjectFile <> '' then
      Note( vfnProblem, 'Visual Forms: Capture All took no picture, because the record of the project''s pictures cannot ' +
        'be read now.  Try again.' );
    Exit;
  end;
  for var rForm in FForms do
    if not FCache.IsCurrent( rForm.FormFile ) then
      FPending.Enqueue( rForm.FormFile );
  if FPending.Count = 0 then
  begin
    Note( vfnActivity, 'Visual Forms: Capture All found every picture up to date.' );
    if FFrame <> nil then
      FFrame.ShowAllCurrent;
    Exit;
  end;
  FAllCount         := FPending.Count;
  FAllTaken         := 0;
  FAllStopped       := False;
  FAllLeftOut       := nil;
  var intfFront     := ( BorlandIDEServices as IOTAModuleServices ).CurrentModule;
  if intfFront <> nil then
    FReturnTo       := intfFront.FileName;
  // Read once, so an Escape pressed before this does not stop it
  FEscapeElsewhere  := GetAsyncKeyState( VK_ESCAPE ) < 0;
  FTimer.Interval   := cCaptureIntervalMs;
  if FFrame <> nil then
    FFrame.ShowCapturing( FPending.Count );
end;

procedure TVisualFormsConfig.StopWaiting;
begin
  var sWaiting      := FWaitingFile;
  FWaitingFile      := '';
  if ( sWaiting = '' ) or not FOpenedToShow then
    Exit;
  var intfModule    := FindOpenModule( sWaiting );
  if intfModule = nil then
    Exit; // closed meanwhile, mostly with its project
  FBusy             := True;
  try
    CloseAgain( intfModule, sWaiting );
  finally
    FBusy           := False;
  end;
end;

procedure TVisualFormsConfig.CaptureNextPending;
begin
  var intfProject   := ToolsAPIHelpers.GetActiveProject;
  if ( intfProject = nil ) or not SameText( intfProject.FileName, FProjectFile ) then
  begin
    ListForms( True ); // another project, or none: it drops what was left
    Exit;
  end;
  intfProject       := nil;
  var sFormFile     := FWaitingFile;
  var bGone         := ( sFormFile <> '' ) and not IsFormOpen( sFormFile );
  if sFormFile = '' then
    sFormFile       := FPending.Dequeue;
  try
    // One open with changes is left for its save: its picture would not be of the file
    // One closed while it was waited for is not opened again
    if bGone then
      FWaitingFile  := ''
    else if IsOpenWithChanges( sFormFile ) then
    begin
      FWaitingFile  := '';
      // One form asked for, and changed while its designer was waited for, is no part of Capture All
      if FAllCount > 0 then
        FAllLeftOut := FAllLeftOut + [ sFormFile ]
      else
        NoteNotSaved( sFormFile );
    end
    else
      Capture( sFormFile, True );
  finally
    if not IsCapturing then
      EndCapture
    else
      ShowLeft;
  end;
end;

procedure TVisualFormsConfig.StopCapture;
begin
  if not IsCapturing then
    Exit;
  FAllStopped       := FAllCount > 0;
  FPending.Clear;
  FReplaceAllowed   := '';
  try
    StopWaiting;
  finally
    EndCapture;
  end;
end;

procedure TVisualFormsConfig.EndCapture;
begin
  if FAllCount > 0 then
  begin
    if FAllStopped then
      Note( vfnActivity, Format( 'Visual Forms: Capture All was stopped after taking %d of %d picture(s).', [ FAllTaken,
        FAllCount ] ) )
    else
      Note( vfnActivity, Format( 'Visual Forms: Capture All took %d of %d picture(s).', [ FAllTaken, FAllCount ] ) );
    if Length( FAllLeftOut ) > 0 then
      Note( vfnProblem, 'Visual Forms: ' + LeftOutText( FAllLeftOut ) );
    FAllLeftOut     := nil;
    FAllCount       := 0;
    FAllTaken       := 0;
    FAllStopped     := False;
  end;
  FTimer.Interval   := cLookIntervalMs;
  FTimer.Enabled    := FFrame <> nil;
  if FFrame <> nil then
    FFrame.ShowCapturing( 0 );
  var sReturnTo     := FReturnTo;
  FReturnTo         := '';
  if sReturnTo = '' then
    Exit;
  var intfModule    := FindOpenModule( sReturnTo );
  if intfModule <> nil then
    intfModule.Show;
end;

function TVisualFormsConfig.HasPicture( const AFormFile: string ): Boolean;
var
  rPicture          : TVisualFormPicture;
begin
  Result            := ( FCache <> nil ) and FCache.TryGetPicture( AFormFile, rPicture );
end;

procedure TVisualFormsConfig.CopyPicture( const AFormFile: string );
var
  oPicture          : TBitmap;
begin
  if not HasPicture( AFormFile ) then
    Exit; // the menu offers it only with a picture
  if not TryLoadPicture( FCache.PictureFile( AFormFile ), oPicture ) then
  begin
    Note( vfnProblem, Format( 'Visual Forms: the picture of %s could not be read, so nothing was copied.  Capture the form ' +
      'again.', [ ExtractFileName( AFormFile ) ] ) );
    Exit;
  end;
  try
    try
      // Windows adds the device-independent formats to the bitmap itself
      Clipboard.Assign( oPicture );
    except
      // Another program has the clipboard open
      on E: EClipboardException do
        Note( vfnProblem, Format( 'Visual Forms: the picture of %s was not copied.  %s', [ ExtractFileName( AFormFile ),
          E.Message ] ) );
    end;
  finally
    oPicture.Free;
  end;
end;

procedure TVisualFormsConfig.PrintPicture( const AFormFile: string );
var
  oPicture          : TBitmap;
  rPicture          : TVisualFormPicture;
begin
  if FBusy or ( FCache = nil ) or not FCache.TryGetPicture( AFormFile, rPicture ) then
    Exit; // the menu offers it only with a picture
  if not TryLoadPicture( FCache.PictureFile( AFormFile ), oPicture ) then
  begin
    Note( vfnProblem, Format( 'Visual Forms: the picture of %s could not be read, so nothing was printed.  Capture the ' +
      'form again.', [ ExtractFileName( AFormFile ) ] ) );
    Exit;
  end;
  // The VCL lets messages through while a page spools ( AbortProc ):  no capture, and no second print, meanwhile
  FBusy             := True;
  try
    var sTitle      := Format( '%s ( %s )', [ rPicture.FormName, ExtractFileName( AFormFile ) ] );
    try
      // Inside the handler:  the dialog asks Printer, which raises EPrinter when no printer is installed
      var oDialog   := TPrintDialog.Create( nil );
      try
        if not oDialog.Execute then
          Exit;
      finally
        oDialog.Free;
      end;
      Printer.Title := 'Visual Forms: ' + sTitle;
      Printer.BeginDoc;
      // BeginDoc raises nothing when Windows refuses the job:  it leaves Printing False.  That is also what Cancel in
      // a print-to-file printer's Save As box does, which is no failure.
      if not Printer.Printing then
        Exit;
      try
        var oCanvas := Printer.Canvas;
        var iDpiX   := GetDeviceCaps( oCanvas.Handle, LOGPIXELSX );
        var iDpiY   := GetDeviceCaps( oCanvas.Handle, LOGPIXELSY );
        // Half an inch in from each edge the printer can reach, and the title one line high above the picture
        var rPage   := TRect.Create( iDpiX div 2, iDpiY div 2, Printer.PageWidth - iDpiX div 2,
          Printer.PageHeight - iDpiY div 2 );
        oCanvas.Font.Name := 'Segoe UI';
        oCanvas.Font.Size := 12;
        oCanvas.TextOut( rPage.Left, rPage.Top, sTitle );
        var iTop    := rPage.Top + oCanvas.TextHeight( sTitle ) * 2;
        DrawStretched( oCanvas, PrintPlacement( TSize.Create( oPicture.Width, oPicture.Height ), rPage, iDpiX, iDpiY,
          iTop ), oPicture );
        Printer.EndDoc;
      except
        // Abort raises itself when the job is already gone, which would hide the first error
        if Printer.Printing then
          Printer.Abort;
        raise;
      end;
    except
      // No printer, a driver that refused, or a page too small for the margins
      on E: EPrinter do
        Note( vfnProblem, Format( 'Visual Forms: %s was not printed.  %s', [ sTitle, E.Message ] ) );
      on E: EOSError do
        Note( vfnProblem, Format( 'Visual Forms: %s was not printed.  %s', [ sTitle, E.Message ] ) );
      on E: EArgumentOutOfRangeException do
        Note( vfnProblem, Format( 'Visual Forms: %s was not printed: the page has no room for it.  %s', [ sTitle,
          E.Message ] ) );
    end;
  finally
    FBusy           := False;
    oPicture.Free;
  end;
end;

procedure TVisualFormsConfig.InheritForm( const AFormFile, AFormName: string );
begin
  if FBusy or ( AFormName = '' ) then
    Exit;
  if IsCapturing then
  begin
    // A new designer opening between Capture All's ticks would upset the form it waits for
    Note( vfnProblem, 'Visual Forms: no form was made from ' + AFormName + ' while Capture All runs.  Stop it, or let it ' +
      'finish, and try again.' );
    Exit;
  end;
  // Asked once:  the form goes to the project that is active now, whatever becomes active while the IDE makes it
  var xProject    := ToolsAPIHelpers.GetActiveProject;
  if xProject = nil then
  begin
    Note( vfnProblem, 'Visual Forms: there is no active project to hold the new form.' );
    Exit;
  end;
  FBusy             := True;
  try
    // Held here:  an object made inside a const interface argument has no reference of ours, so the IDE's own
    // AddRef and Release would free it during the call, or nothing would and it would leak
    var iCreator    : IOTAModuleCreator := TInheritedFormCreator.Create( xProject, AFormName );
    try
      var xModule   := ( BorlandIDEServices as IOTAModuleServices ).CreateModule( iCreator );
      if xModule = nil then
        Note( vfnProblem, 'Visual Forms: the IDE made no form from ' + AFormName + '.' )
      else
      try
        UseAncestorUnit( xModule, AFormFile );
      except
        on EAbort do
          raise;
        // The form is made and open:  only its uses clause is left to the user
        on E: Exception do
        begin
          if IsOurFault( E ) then
            raise;
          Note( vfnProblem, Format( 'Visual Forms: a form was made from %s, but its unit could not be added to the new ' +
            'unit''s uses clause:  add it by hand.  %s: %s', [ AFormName, E.ClassName, E.Message ] ) );
        end;
      end;
    except
      on EAbort do
        raise; // cancelled:  nothing to report
      // The IDE's boundary:  it raises its own classes for an ancestor it cannot find or load, and its message says
      // which.  A fault of ours is not one of them, and goes on to the IDE's handler.
      on E: Exception do
      begin
        if IsOurFault( E ) then
          raise;
        Note( vfnProblem, Format( 'Visual Forms: no form was made from %s.  %s: %s', [ AFormName, E.ClassName,
          E.Message ] ) );
      end;
    end;
  finally
    FBusy           := False;
  end;
end;

function TVisualFormsConfig.Confirmed( const AQuestion: string ): Boolean;
begin
  // Held while the box is up:  the timer would otherwise list the forms, and may change the project, behind it
  var bWasBusy      := FBusy;
  FBusy             := True;
  try
    Result          := MessageDlg( AQuestion, mtConfirmation, [ mbYes, mbNo ], 0, mbNo ) = mrYes;
  finally
    FBusy           := bWasBusy;
  end;
end;

function TVisualFormsConfig.IsReplaced( const AFormFile: string ): Boolean;
var
  rPicture          : TVisualFormPicture;
begin
  // A record whose picture is gone protects nothing:  the form is captured again
  Result            := ( FCache <> nil ) and FCache.TryGetPicture( AFormFile, rPicture ) and rPicture.IsReplacement and
    FileExists( FCache.PictureFile( AFormFile ) );
end;

function TVisualFormsConfig.HasClipboardPicture: Boolean;
begin
  Result            := Clipboard.HasFormat( CF_BITMAP );
end;

procedure TVisualFormsConfig.ReplacePicture( const AFormFile: string );
var
  rPicture          : TVisualFormPicture;
begin
  if FBusy or ( FCache = nil ) then
    Exit;
  if IsCapturing then
  begin
    Note( vfnProblem, 'Visual Forms: no picture is replaced while Capture All runs.  Stop it, or let it finish, and try ' +
      'again.' );
    Exit;
  end;
  rPicture          := Default( TVisualFormPicture );
  rPicture.FormFile := AFormFile;
  rPicture.FormName := ChangeFileExt( ExtractFileName( AFormFile ), '' );
  for var rForm in FForms do
    if SameText( rForm.FormFile, AFormFile ) then
    begin
      rPicture.FormName := rForm.FormName;
      rPicture.Kind := rForm.Kind;
    end;
  rPicture.IsReplacement := True;
  if not TryGetFormStamp( AFormFile, rPicture.Stamp ) then
    rPicture.Stamp  := 0; // a replacement is current whatever the form's file is

  var oPicture      := TBitmap.Create;
  FBusy             := True;
  try
    try
      // The clipboard's bitmap comes as pfDevice with its alpha bytes ignored:  kept as plain colour, as a capture is
      oPicture.Assign( Clipboard );
      oPicture.PixelFormat := pf24bit;
    except
      // Another program holds the clipboard, or what it holds is no bitmap the VCL can read
      on E: EClipboardException do
      begin
        Note( vfnProblem, 'Visual Forms: the clipboard''s picture could not be read.  ' + E.Message );
        Exit;
      end;
      on E: EInvalidGraphic do
      begin
        Note( vfnProblem, 'Visual Forms: the clipboard''s picture could not be read.  ' + E.Message );
        Exit;
      end;
      // Windows has no room for a bitmap that large
      on E: EOutOfResources do
      begin
        Note( vfnProblem, 'Visual Forms: the clipboard''s picture is too large to use.  ' + E.Message );
        Exit;
      end;
    end;
    if ( oPicture.Width < 1 ) or ( oPicture.Height < 1 ) then
    begin
      Note( vfnProblem, 'Visual Forms: the clipboard holds an empty picture; nothing was replaced.' );
      Exit;
    end;
    var oPreview    := NewReplacementPreview( nil, rPicture.FormName, oPicture );
    try
      if oPreview.ShowModal <> mrOk then
        Exit;
    finally
      oPreview.Free;
    end;
    try
      try
        FCache.StorePicture( rPicture,
          procedure( AFile: string )
          begin
            SavePicture( oPicture, AFile );
          end );
      except
        // The old picture is there again, but the index was read anew on the way
        if FFrame <> nil then
          FFrame.PictureChanged( AFormFile );
        raise;
      end;
    except
      // The folder or the index: full, read-only, or held by another program
      on E: EInOutError do
      begin
        Note( vfnProblem, Format( 'Visual Forms: the picture of %s was not replaced.  %s', [ rPicture.FormName, E.Message ] ) );
        Exit;
      end;
      on E: EStreamError do
      begin
        Note( vfnProblem, Format( 'Visual Forms: the picture of %s was not replaced.  %s', [ rPicture.FormName, E.Message ] ) );
        Exit;
      end;
      on E: EOutOfResources do
      begin
        Note( vfnProblem, Format( 'Visual Forms: the picture of %s was not replaced:  it is too large.  %s', [
          rPicture.FormName, E.Message ] ) );
        Exit;
      end;
    end;
  finally
    FBusy           := False;
    oPicture.Free;
  end;
  Note( vfnActivity, Format( 'Visual Forms: the picture of %s was replaced with the one on the clipboard.', [
    ExtractFileName( AFormFile ) ] ) );
  // Not the form any more, so a reload of it is no reason to capture it
  FDrawnFrom.Remove( LowerCase( AFormFile ) );
  FFailed.Remove( LowerCase( AFormFile ) );
  if FFrame <> nil then
    FFrame.PictureChanged( AFormFile );
end;

procedure TVisualFormsConfig.ClearReplacements;
begin
  if FBusy or ( FCache = nil ) or IsCapturing then
    Exit;
  var iCount        := FCache.ReplacementCount;
  if iCount = 0 then
    Exit;
  if not Confirmed( Format( 'Forget the %d picture(s) you chose with Replace Picture?' + sLineBreak + sLineBreak +
    'The forms'' own pictures are taken again as they are opened or saved, or with Capture All.', [ iCount ] ) ) or
    ( FCache = nil ) then
    Exit;
  try
    FCache.ClearReplacements;
    Note( vfnActivity, Format( 'Visual Forms: the %d picture(s) chosen with Replace Picture were forgotten.', [ iCount ] ) );
  except
    // A picture held:  the records are gone, and so is every other picture
    on E: EOSError do
      Note( vfnProblem, 'Visual Forms: the replacements are cleared, but not every picture was deleted.  ' + E.Message );
    // The index held, unwritable or the folder full:  nothing was changed
    on E: EInOutError do
      Note( vfnProblem, 'Visual Forms: the replacements were not cleared.  ' + E.Message );
    on E: EStreamError do
      Note( vfnProblem, 'Visual Forms: the replacements were not cleared.  ' + E.Message );
  end;
  if FFrame <> nil then
    FFrame.ForgetPictures;
  ListForms( True );
end;

procedure TVisualFormsConfig.RemovePictures;
begin
  if FBusy or ( FCache = nil ) or IsCapturing then
    Exit;
  var iCount        := FCache.Count;
  if iCount = 0 then
    Exit;
  var sProject      := ChangeFileExt( ExtractFileName( FProjectFile ), '' );
  if not Confirmed( Format( 'Delete the pictures of all %d form(s) of %s, the ones you chose with Replace Picture too?' +
    sLineBreak + sLineBreak + 'Your forms are not changed.  Their pictures are taken again as they are opened or saved, ' +
    'or with Capture All.', [ iCount, sProject ] ) ) or ( FCache = nil ) then
    Exit;
  try
    FCache.Clear;
    Note( vfnActivity, Format( 'Visual Forms: the pictures of %d form(s) of %s were deleted.', [ iCount, sProject ] ) );
  except
    // The index or a picture held by another program, or the folder made read-only
    on E: EOSError do
      Note( vfnProblem, 'Visual Forms: the pictures were not all deleted.  ' + E.Message );
    on E: EStreamError do
      Note( vfnProblem, 'Visual Forms: the pictures were not deleted.  ' + E.Message );
  end;
  FFailed.Clear;
  FDrawnFrom.Clear;
  if FFrame <> nil then
    FFrame.ForgetPictures;
  ListForms( True );
end;

function TVisualFormsConfig.PictureCount: Integer;
begin
  if FCache = nil then
    Exit( 0 );
  Result            := FCache.Count;
end;

function TVisualFormsConfig.ReplacementCount: Integer;
begin
  if FCache = nil then
    Exit( 0 );
  Result            := FCache.ReplacementCount;
end;

procedure TVisualFormsConfig.RefreshForms;
begin
  if FBusy then
    Exit;
  FFailed.Clear;
  if FCache = nil then
    FIndexRetry.Reset // the user asked:  no waiting
  else
  try
    FCache.Refresh;
  except
    on EFOpenError do
      OutputDebugString( 'DDevExtensions: Visual Forms keeps the index as last read: another program holds it' );
    on E: EStreamError do
      Note( vfnProblem, 'Visual Forms: the record of the pictures could not be read again, so they are shown as last ' +
        'read.  ' + E.Message );
  end;
  if FFrame <> nil then
    FFrame.ForgetPictures;
  ListForms( True );
end;

procedure TVisualFormsConfig.OpenForm( const AFormFile: string );
var
  intfEditor        : IOTAFormEditor;
begin
  if FBusy then
    Exit;
  if IsCapturing then
  begin
    // The capture opens and closes forms itself:  it could close the one opened here
    Note( vfnProblem, Format( 'Visual Forms: %s was not opened while Capture All runs.  Stop it, or let it finish, and ' +
      'try again.', [ ExtractFileName( AFormFile ) ] ) );
    Exit;
  end;
  FBusy             := True;
  try
    var intfModule  := ( BorlandIDEServices as IOTAModuleServices ).OpenModule( UnitOf( AFormFile ) );
    if intfModule = nil then
      Exit; // the IDE has said why
    if TryGetFormEditor( intfModule, intfEditor ) then
      intfEditor.Show
    else
      intfModule.Show; // open as text
  finally
    FBusy           := False;
  end;
end;

function TVisualFormsConfig.TryThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
var
  rPicture          : TVisualFormPicture;
begin
  AThumbnail        := nil;
  Result            := ( FCache <> nil ) and FCache.TryGetPicture( AFormFile, rPicture ) and
    TryLoadThumbnail( FCache.PictureFile( AFormFile ), ABox, AThumbnail );
end;

procedure TVisualFormsConfig.ThumbnailFailed( const AFormFile, AWhy: string );
begin
  // While the window draws, so the Messages view is not brought forward
  Inc( FQuiet );
  try
    Note( vfnProblem, Format( 'Visual Forms: the picture of %s could not be shown.  %s', [ ExtractFileName( AFormFile ), AWhy ] ) );
  finally
    Dec( FQuiet );
  end;
end;

procedure TVisualFormsConfig.ThumbSizeChanged( const ASize: TSize );
begin
  FThumbWidth       := ASize.cx;
  FThumbHeight      := ASize.cy;
  // Off and on again:  the wait starts afresh
  FSaveTimer.Enabled := False;
  FSaveTimer.Enabled := True;
end;

procedure TVisualFormsConfig.SaveSettings;
begin
  var sProblem      := '';
  Configuration.BeginUpdate;
  try
    Save;
  finally
    sProblem        := Configuration.EndUpdateReportingFailure;
  end;
  if sProblem = '' then
    Exit;
  OutputDebugString( PChar( 'DDevExtensions Visual Forms: the settings were not saved - ' + sProblem ) );
  if FShutDown then
    Exit; // the IDE is closing:  nobody is there to read it
  Inc( FQuiet );
  try
    Note( vfnProblem, 'Visual Forms: the window''s look was not saved.  It is in use now.  ' + sProblem );
  finally
    Dec( FQuiet );
  end;
end;

procedure TVisualFormsConfig.SaveSize( Sender: TObject );
begin
  FSaveTimer.Enabled := False;
  SaveSettings;
end;

function TVisualFormsConfig.PictureState( const AFormFile: string; out ATaken: TDateTime ): TVisualFormPictureState;
var
  rPicture          : TVisualFormPicture;
begin
  ATaken            := 0;
  Result            := vpsNone;
  if ( FCache = nil ) or not FCache.TryGetPicture( AFormFile, rPicture ) then
    Exit;
  // The record without its file is no picture:  the form is shown blank and is captured again
  if not FileAge( FCache.PictureFile( AFormFile ), ATaken ) then
  begin
    ATaken          := 0;
    Exit;
  end;
  if rPicture.IsReplacement then
    Result          := vpsReplacement
  else if FCache.IsCurrent( AFormFile ) then
    Result          := vpsCurrent
  else
    Result          := vpsOutOfDate;
end;

procedure TVisualFormsConfig.ChromeChanged( const AToolbar, AStatusBar: Boolean );
begin
  FShowToolbar      := AToolbar;
  FShowStatusBar    := AStatusBar;
  SaveSettings;
end;

end.
