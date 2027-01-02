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

/// <summary>Visual Forms' window: a filter bar and a grid of the project's forms, each with its picture.  Built in code
/// and free of ToolsAPI, so the test suite can drive it through a stand-in presenter.
/// <para>Pictures are read from disk one at a time from a timer, and only for forms in view: reading a hundred at once
/// would stop the IDE for over a second.</para></summary>
unit VisualFormsViews;

interface

uses
  Winapi.Windows, System.Classes, System.Generics.Collections, System.SysUtils, System.Types, Vcl.ComCtrls, Vcl.Controls, Vcl.Forms,
  Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Grids, Vcl.Menus, VisualFormsCore, GuideForms;

type
  /// <summary>What the window asks of the feature.  Every form file is a <c>.dfm</c> with its full path.</summary>
  IVisualFormsPresenter = interface
    [ '{5B0E7F52-6C0B-4A55-9F0C-3D1C1B7E2A94}' ]
    /// <summary>Opens a form in the form designer.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure OpenForm( const AFormFile: string );
    /// <summary>Takes a form's picture now, opening the form if need be.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure CaptureForm( const AFormFile: string );
    /// <summary>Starts taking the picture of every form whose picture is missing or out of date.</summary>
    procedure CaptureAll;
    /// <summary>Stops what <see cref="CaptureAll"/> started.</summary>
    procedure StopCapture;
    /// <summary>Lists the project's forms again.</summary>
    procedure RefreshForms;
    /// <summary>Whether a form has a picture, which Copy and Print need.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>True when it has one.</returns>
    function HasPicture( const AFormFile: string ): Boolean;
    /// <summary>Puts a form's picture, at its full size, on the clipboard.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure CopyPicture( const AFormFile: string );
    /// <summary>Asks which printer, then prints a form's picture with its name above it.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure PrintPicture( const AFormFile: string );
    /// <summary>Makes a new form, frame or data module in the active project that inherits from this one.</summary>
    /// <param name="AFormFile">The form file, whose unit the new one must use.</param>
    /// <param name="AFormName">The form's name, such as <c>frmMain</c>.</param>
    procedure InheritForm( const AFormFile, AFormName: string );
    /// <summary>Whether the clipboard holds a picture, which Replace Picture needs.</summary>
    /// <returns>True when it does.</returns>
    function HasClipboardPicture: Boolean;
    /// <summary>Shows the clipboard's picture and, when the user agrees, keeps it as the form's picture in place of a
    /// capture.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure ReplacePicture( const AFormFile: string );
    /// <summary>Asks, then forgets every picture the user chose, so the forms themselves are captured again.</summary>
    procedure ClearReplacements;
    /// <summary>Asks, then deletes every picture of the project.</summary>
    procedure RemovePictures;
    /// <summary>How many of the project's forms have a picture.</summary>
    /// <returns>The count.</returns>
    function PictureCount: Integer;
    /// <summary>How many of those pictures the user chose in place of a capture.</summary>
    /// <returns>The count.</returns>
    function ReplacementCount: Integer;
    /// <summary>Reads a form's thumbnail.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ABox">The box it must fit.</param>
    /// <param name="AThumbnail">The thumbnail, which the caller frees; nil when there is none.</param>
    /// <returns>False when the form has no picture.</returns>
    function TryThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
    /// <summary>A form's picture is there, but Windows had no room to show it.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AWhy">What Windows said.</param>
    procedure ThumbnailFailed( const AFormFile, AWhy: string );
    /// <summary>The user changed the thumbnails' size.</summary>
    /// <param name="ASize">The new size.</param>
    procedure ThumbSizeChanged( const ASize: TSize );
    /// <summary>What is known of a form's picture, for the status bar.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ATaken">When the picture was written; not set for <c>vpsNone</c>.</param>
    /// <returns>The state.</returns>
    function PictureState( const AFormFile: string; out ATaken: TDateTime ): TVisualFormPictureState;
    /// <summary>The user showed or hid the toolbar or the status bar.</summary>
    /// <param name="AToolbar">Whether the toolbar shows.</param>
    /// <param name="AStatusBar">Whether the status bar shows.</param>
    procedure ChromeChanged( const AToolbar, AStatusBar: Boolean );
    /// <summary>The window is being freed.</summary>
    /// <param name="AFrame">The window's frame.</param>
    procedure FrameDestroyed( const AFrame: TObject );
  end;

  /// <summary>Gives the IDE theme's colour for a system colour.</summary>
  /// <param name="AColor">The system colour, such as <c>clWindow</c>.</param>
  /// <returns>The colour to draw with.</returns>
  TVisualFormsColor = reference to function( const AColor: TColor ): TColor;

  /// <summary>The window's frame, made by the IDE.</summary>
  TVisualFormsFrame = class( TGuideFrame )
  private
    /// <summary>The feature; nil until attached and once detached.</summary>
    FPresenter: IVisualFormsPresenter;
    /// <summary>The theme's colours; nil until attached.</summary>
    FThemeColor: TVisualFormsColor;
    /// <summary>Holds the filter's controls.</summary>
    pnlFilter: TPanel;
    /// <summary>The text a form's name must contain.</summary>
    edtFilter: TEdit;
    /// <summary>The kind shown; the first item is every kind.</summary>
    cboKind: TComboBox;
    /// <summary>Shows only the forms open in the IDE.</summary>
    chkOpenOnly: TCheckBox;
    /// <summary>The forms.</summary>
    grdForms: TDrawGrid;
    /// <summary>How many forms are shown or how far a capture is; the chosen form's picture; the thumbnails' size.
    /// </summary>
    stbStatus: TStatusBar;
    /// <summary>The commands used most, as buttons.</summary>
    tbrMain: TToolBar;
    /// <summary>The buttons that need a chosen form and nothing else ( Open ).</summary>
    FFormButtons: TArray<TToolButton>;
    /// <summary>Capture Form, offered while nothing is being captured either.</summary>
    btnCaptureForm: TToolButton;
    /// <summary>Capture All, offered while nothing is being captured.</summary>
    btnCaptureAll: TToolButton;
    /// <summary>Stop, offered while a capture runs.</summary>
    btnStop: TToolButton;
    /// <summary>Shows or hides the toolbar.</summary>
    FToolbarItem: TMenuItem;
    /// <summary>Shows or hides the status bar.</summary>
    FStatusBarItem: TMenuItem;
    /// <summary>The larger picture shown under the mouse; made the first time it is shown.</summary>
    FPreview: THintWindow;
    /// <summary>The picture it shows; nil while none is shown.</summary>
    FPreviewPicture: TBitmap;
    /// <summary>The place, among those shown, of the form whose picture it shows; -1 for none.</summary>
    FPreviewIndex: Integer;
    /// <summary>Whether the larger picture is shown at all, as the options say.</summary>
    FPreviewOn: Boolean;
    /// <summary>Whether it is shown only while Ctrl is held, as the options say.</summary>
    FPreviewNeedsCtrl: Boolean;
    /// <summary>The place of the form the grid's tip is about; -1 for none, -2 to work it out again.</summary>
    FHintIndex: Integer;
    /// <summary>The place of the form last found to have no picture, so it is not read again at every move; -1 for
    /// none.</summary>
    FNoPreviewIndex: Integer;
    /// <summary>Hides the larger picture once nothing would keep it up:  the key and mouse events cannot see every way
    /// it should go ( Ctrl let go in another window, the IDE left with Alt+Tab ).</summary>
    FPreviewWatch: TTimer;
    /// <summary>The grid's menu.</summary>
    mnuForms: TPopupMenu;
    /// <summary>The menu items that need a chosen form.</summary>
    FFormItems: TArray<TMenuItem>;
    /// <summary>Capture Form, offered for a chosen form while nothing is being captured.</summary>
    FCaptureItem: TMenuItem;
    /// <summary>Capture All, offered while nothing is being captured.</summary>
    FCaptureAllItem: TMenuItem;
    /// <summary>Stops a running capture.</summary>
    FStopItem: TMenuItem;
    /// <summary>The menu items that need the chosen form's picture too.</summary>
    FPictureItems: TArray<TMenuItem>;
    /// <summary>Shows only the open forms, as <c>chkOpenOnly</c> does.</summary>
    FOpenOnlyItem: TMenuItem;
    /// <summary>Replace Picture, offered for a chosen form while the clipboard holds a picture.</summary>
    FReplaceItem: TMenuItem;
    /// <summary>Clear Replacements, offered while there are any and nothing is being captured.</summary>
    FClearItem: TMenuItem;
    /// <summary>Remove Visual Forms, offered while there are pictures and nothing is being captured.</summary>
    FRemoveItem: TMenuItem;
    /// <summary>Reads the pictures wanted, one a tick.</summary>
    FLoader: TTimer;
    /// <summary>The project's forms.</summary>
    FForms: TArray<TVisualForm>;
    /// <summary>The forms the filter leaves, in the order shown.</summary>
    FShown: TArray<TVisualForm>;
    /// <summary>The thumbnails read so far, by form file in lower case; nil for a form found to have none.</summary>
    FThumbs: TObjectDictionary<string, TBitmap>;
    /// <summary>The form files whose picture could not be shown and was said so, in lower case, until it changes:  a
    /// zoom or a refresh reads it again.</summary>
    FUnshown: TList<string>;
    /// <summary>The form files drawn without a thumbnail read yet, the last drawn last.</summary>
    FWanted: TList<string>;
    /// <summary>How the thumbnails are drawn: their size, the zoom step and the layout.</summary>
    FLook: TVisualFormsLook;
    /// <summary>The letters typed to find a form.</summary>
    FTyped: string;
    /// <summary>When the last of them was typed.</summary>
    FTypedAt: UInt64;
    /// <summary>A capture of every form is running.</summary>
    FCapturing: Boolean;
    /// <summary>The record of the project's pictures cannot be read, so its forms are not known.</summary>
    FUnreadable: Boolean;
    /// <summary>The grid's cell is being moved ( <see cref="ChooseIndex"/>, <see cref="ArrangeGrid"/> ):  the cells on its way are not reported.</summary>
    FChoosing: Boolean;
    /// <summary>Makes the controls.</summary>
    procedure BuildControls;
    /// <summary>Makes a menu item.</summary>
    /// <param name="ACaption">The caption; a hyphen makes a line.</param>
    /// <param name="AOnClick">The handler.</param>
    /// <param name="AShortCut">The key it shows, which works while the grid has the focus.</param>
    /// <returns>The item, owned by the menu.</returns>
    function AddItem( const ACaption: string; const AOnClick: TNotifyEvent; const AShortCut: TShortCut = 0 ): TMenuItem;
    /// <summary>The filter as its controls stand.</summary>
    /// <returns>The filter.</returns>
    function CurrentFilter: TVisualFormFilter;
    /// <summary>Filters the forms and lays them out, keeping the chosen form chosen when it is still shown.</summary>
    procedure ApplyFilter;
    /// <summary>Sets the grid's columns and rows for its width, keeping the chosen place.</summary>
    procedure ArrangeGrid;
    /// <summary>Sizes the filter bar for its font: the IDE's is larger than the one the controls are made with.</summary>
    procedure ArrangeFilter;
    /// <summary>Writes the status line.</summary>
    procedure ShowCount;
    /// <summary>Says in the status bar what is known of a form's picture.</summary>
    /// <param name="AIndex">The form's place among those shown; -1 for none.</param>
    procedure ShowChosen( const AIndex: Integer );
    /// <summary>Enables the toolbar's buttons for the chosen form and whether a capture runs.</summary>
    /// <param name="AIndex">The chosen form's place among those shown; -1 for none.</param>
    procedure EnableButtons( const AIndex: Integer );
    /// <summary>Adds a toolbar button.</summary>
    /// <param name="ACaption">Its caption; '-' for a separator.</param>
    /// <param name="AClick">What it does.</param>
    /// <param name="AHint">Its tip.</param>
    /// <returns>The button.</returns>
    function AddButton( const ACaption: string; const AClick: TNotifyEvent; const AHint: string ): TToolButton;
    /// <summary>Sets the thumbnails back to their first size.</summary>
    /// <param name="Sender">The menu item or button.</param>
    procedure DefaultSizeClick( Sender: TObject );
    /// <summary>Shows or hides the toolbar.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure ToolbarClick( Sender: TObject );
    /// <summary>Shows or hides the status bar.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure StatusBarClick( Sender: TObject );
    /// <summary>Shows the larger picture of the form under the mouse, or hides it, as the options and Ctrl say.</summary>
    /// <param name="APoint">The mouse, in the grid's client pixels.</param>
    /// <param name="ACtrl">Whether Ctrl is held.</param>
    procedure ShowPreviewAt( const APoint: TPoint; const ACtrl: Boolean );
    /// <summary>Hides the larger picture and lets its bitmap go.</summary>
    procedure HidePreview;
    /// <summary>The grid's tip for a form:  its name and kind, its file and its picture.</summary>
    /// <param name="AIndex">The form's place among those shown.</param>
    /// <returns>The tip; empty for -1 or a place past the last form.</returns>
    function HintFor( const AIndex: Integer ): string;
    /// <summary>Changes the tip and the larger picture as the mouse moves over the forms.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Shift">The keys and buttons held.</param>
    /// <param name="X">The mouse, in the grid's client pixels.</param>
    /// <param name="Y">The mouse, in the grid's client pixels.</param>
    procedure GridMouseMove( Sender: TObject; Shift: TShiftState; X, Y: Integer );
    /// <summary>Hides the larger picture as the mouse leaves the grid.</summary>
    /// <param name="Sender">The grid.</param>
    procedure GridMouseLeave( Sender: TObject );
    /// <summary>Hides the larger picture as Ctrl is let go, when it needs Ctrl.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Key">The key let go.</param>
    /// <param name="Shift">The keys still held.</param>
    procedure GridKeyUp( Sender: TObject; var Key: Word; Shift: TShiftState );
    /// <summary>Hides the larger picture and the tip's form as the grid scrolls.</summary>
    /// <param name="Sender">The grid.</param>
    procedure GridTopLeftChanged( Sender: TObject );
    /// <summary>Runs <see cref="CheckPreview"/>.</summary>
    /// <param name="Sender">The watch.</param>
    procedure PreviewWatchTimer( Sender: TObject );
    /// <summary>A cell's place in the list.</summary>
    /// <param name="ACol">The column.</param>
    /// <param name="ARow">The row.</param>
    /// <returns>The place, or -1 for a cell after the last form or outside the grid.</returns>
    function CellIndex( const ACol, ARow: Integer ): Integer;
    /// <summary>Chooses a form and brings it into view.</summary>
    /// <param name="AIndex">Its place in the list.</param>
    procedure ChooseIndex( const AIndex: Integer );
    /// <summary>Scrolls back to where the forms were, while they are as many to a row as then.</summary>
    /// <param name="AColumns">How many there were to a row.</param>
    /// <param name="ATopRow">The first row then.</param>
    /// <param name="ALeftCol">The first column then.</param>
    procedure ScrollBack( const AColumns, ATopRow, ALeftCol: Integer );
    /// <summary>Chooses the last form when a move down would end on an empty cell of the last row: the grid would refuse
    /// it, and the last row could not be reached from that column.</summary>
    /// <param name="ARows">How many rows down.</param>
    /// <returns>True when it did; False leaves the move to the grid.</returns>
    function ChoseLastForm( const ARows: Integer ): Boolean;
    /// <summary>The place of the chosen form.</summary>
    /// <returns>The place, or -1 for none.</returns>
    function ChosenIndex: Integer;
    /// <summary>A system colour as the IDE's theme has it.</summary>
    /// <param name="AColor">The system colour.</param>
    /// <returns>The colour.</returns>
    function Themed( const AColor: TColor ): TColor;
    /// <summary>Draws one form's cell.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="ACol">The column.</param>
    /// <param name="ARow">The row.</param>
    /// <param name="Rect">The cell.</param>
    /// <param name="State">Whether it is chosen.</param>
    procedure DrawForm( Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState );
    /// <summary>Keeps the empty cells after the last form from being chosen.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="ACol">The column.</param>
    /// <param name="ARow">The row.</param>
    /// <param name="CanSelect">Set to False for an empty cell.</param>
    procedure SelectForm( Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean );
    /// <summary>Chooses the form under a right click, so the menu acts on it.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Button">The button.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="X">Across.</param>
    /// <param name="Y">Down.</param>
    procedure GridMouseDown( Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer );
    /// <summary>Enlarges the thumbnails with Ctrl and the wheel.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="MousePos">Where, on the screen.</param>
    /// <param name="Handled">Set to True when it zoomed.</param>
    procedure GridMouseWheelUp( Sender: TObject; Shift: TShiftState; MousePos: TPoint; var Handled: Boolean );
    /// <summary>Shrinks the thumbnails with Ctrl and the wheel.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Shift">The keys held.</param>
    /// <param name="MousePos">Where, on the screen.</param>
    /// <param name="Handled">Set to True when it zoomed.</param>
    procedure GridMouseWheelDown( Sender: TObject; Shift: TShiftState; MousePos: TPoint; var Handled: Boolean );
    /// <summary>Opens the form double-clicked.</summary>
    /// <param name="Sender">The grid.</param>
    procedure GridDblClick( Sender: TObject );
    /// <summary>Opens the chosen form with Enter.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Key">The key; cleared when used.</param>
    /// <param name="Shift">The keys held.</param>
    procedure GridKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
    /// <summary>Finds a form by the letters typed; Escape forgets them and stops a capture.</summary>
    /// <param name="Sender">The grid.</param>
    /// <param name="Key">The character; cleared when used.</param>
    procedure GridKeyPress( Sender: TObject; var Key: Char );
    /// <summary>Filters again when a filter control changed.</summary>
    /// <param name="Sender">The control.</param>
    procedure FilterChanged( Sender: TObject );
    /// <summary>Lays the grid out again for its new width.</summary>
    /// <param name="Sender">The frame.</param>
    procedure FrameResized( Sender: TObject );
    /// <summary>Reads one wanted picture; a form no longer in view is passed over.</summary>
    /// <param name="Sender">The timer.</param>
    procedure LoadNext( Sender: TObject );
    /// <summary>Reads a form's thumbnail.  One Windows has no room for counts as none, and the feature is told once:
    /// raised from a timer or a mouse move it would open an error box, and the repaint after the box would read it
    /// again.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ABox">The box it must fit.</param>
    /// <param name="AThumbnail">The thumbnail, which the caller frees; nil when there is none.</param>
    /// <returns>False when there is none to show.</returns>
    function ReadThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
    /// <summary>Tells the feature that a form's picture cannot be shown, once until that picture changes.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AWhy">What Windows said.</param>
    procedure TellUnshown( const AFormFile, AWhy: string );
    /// <summary>Lets go of the thumbnails out of view when the ones kept and a new one would pass
    /// <c>cMaxThumbBytes</c>; drawn again, they are read again.</summary>
    /// <param name="ANew">The new thumbnail; nil for a form without a picture.</param>
    procedure MakeRoomFor( const ANew: TBitmap );
    /// <summary>Enables the menu's items for what is chosen and running.</summary>
    /// <param name="Sender">The menu.</param>
    procedure MenuPopup( Sender: TObject );
    /// <summary>Opens the chosen form.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure OpenClick( Sender: TObject );
    /// <summary>Takes the chosen form's picture.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure CaptureClick( Sender: TObject );
    /// <summary>Takes the pictures that are missing or out of date.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure CaptureAllClick( Sender: TObject );
    /// <summary>Stops a running capture.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure StopClick( Sender: TObject );
    /// <summary>Puts the chosen form's picture on the clipboard.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure CopyClick( Sender: TObject );
    /// <summary>Prints the chosen form's picture.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure PrintClick( Sender: TObject );
    /// <summary>Asks the feature to replace the chosen form's picture with the clipboard's.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure ReplaceClick( Sender: TObject );
    /// <summary>Asks the feature to clear the replacements.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure ClearReplacementsClick( Sender: TObject );
    /// <summary>Asks the feature to delete the project's pictures.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure RemoveClick( Sender: TObject );
    /// <summary>Makes a new form that inherits from the chosen one.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure InheritClick( Sender: TObject );
    /// <summary>Shows only the open forms, or every form again.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure OpenOnlyClick( Sender: TObject );
    /// <summary>Lists the project's forms again.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure RefreshClick( Sender: TObject );
    /// <summary>Enlarges the thumbnails one step.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure LargerClick( Sender: TObject );
    /// <summary>Shrinks the thumbnails one step.</summary>
    /// <param name="Sender">The menu item.</param>
    procedure SmallerClick( Sender: TObject );
  public
    /// <summary>Makes the frame and its controls.</summary>
    /// <param name="AOwner">The owner.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Tells the feature, and frees the thumbnails.</summary>
    destructor Destroy; override;
    /// <summary>Connects the feature.  The frame must be on its form by then.</summary>
    /// <param name="APresenter">The feature.</param>
    /// <param name="AThemeColor">The theme's colours.</param>
    /// <param name="ALook">How the thumbnails are drawn.</param>
    procedure Attach( const APresenter: IVisualFormsPresenter; const AThemeColor: TVisualFormsColor;
      const ALook: TVisualFormsLook );
    /// <summary>Draws the thumbnails another way: the options page changed it.  The same look changes nothing; a new
    /// size reads every thumbnail again.</summary>
    /// <param name="ALook">How they are drawn now.</param>
    procedure ChangeLook( const ALook: TVisualFormsLook );
    /// <summary>Lets go of the feature and stops reading pictures.</summary>
    procedure Detach;
    /// <summary>Shows a project's forms.</summary>
    /// <param name="AForms">The forms.</param>
    procedure ShowForms( const AForms: TArray<TVisualForm> );
    /// <summary>Says in the status bar, in place of "no forms", that the record of the project's pictures cannot be read,
    /// or that it can be again.</summary>
    /// <param name="AUnreadable">True while it cannot.</param>
    procedure ShowUnreadable( const AUnreadable: Boolean );
    /// <summary>Reads a form's picture again when it is next drawn.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure PictureChanged( const AFormFile: string );
    /// <summary>Forgets every thumbnail: another project's forms follow.</summary>
    procedure ForgetPictures;
    /// <summary>Shows how far a capture of every form is.</summary>
    /// <param name="ALeft">How many are left; 0 when it has ended.</param>
    procedure ShowCapturing( const ALeft: Integer );
    /// <summary>Says that a capture of every form found nothing to take.  The count comes back when a form is chosen or
    /// the list changes.</summary>
    procedure ShowAllCurrent;
    /// <summary>Shows or hides the toolbar and the status bar, as the settings say.</summary>
    /// <param name="AToolbar">Whether the toolbar shows.</param>
    /// <param name="AStatusBar">Whether the status bar shows.</param>
    procedure ShowChrome( const AToolbar, AStatusBar: Boolean );
    /// <summary>Says whether the larger picture of the form under the mouse is shown, and whether only with Ctrl.</summary>
    /// <param name="AShow">Whether it is shown at all.</param>
    /// <param name="ANeedsCtrl">Whether only while Ctrl is held.</param>
    procedure SetPreview( const AShow, ANeedsCtrl: Boolean );
    /// <summary>The form file whose larger picture is showing; empty when none is.</summary>
    /// <returns>The form file.</returns>
    function PreviewFormFile: string;
    /// <summary>Whether the larger picture's window has the visible style.</summary>
    /// <returns>False when it was never made or is hidden.</returns>
    function PreviewWindowShown: Boolean;
    /// <summary>Hides the larger picture unless the IDE is in front, the mouse is over the grid and, when the options
    /// ask for it, Ctrl is held.  The watch runs it while the picture is up.</summary>
    procedure CheckPreview;
    /// <summary>Puts the focus on the forms.</summary>
    procedure FocusForms;
    /// <summary>Draws the thumbnails one zoom step larger or smaller.</summary>
    /// <param name="ALarger">True to enlarge.</param>
    procedure Zoom( const ALarger: Boolean );
    /// <summary>The chosen form.</summary>
    /// <param name="AForm">The form, when one is chosen.</param>
    /// <returns>False when none is.</returns>
    function TryChosen( out AForm: TVisualForm ): Boolean;
    /// <summary>The forms shown, in order.</summary>
    property Shown: TArray<TVisualForm> read FShown;
  end;

/// <summary>Makes, without showing it, the box that shows the clipboard's picture before Replace Picture keeps it: the
/// picture at its own size ( shrunk when larger than the box ), what will happen, and OK and Cancel.</summary>
/// <param name="AOwner">The box's owner, which frees it unless the caller does first.</param>
/// <param name="AFormName">The form whose picture would be replaced.</param>
/// <param name="APicture">The picture, copied into the box.</param>
/// <returns>The box; <c>ShowModal</c> gives <c>mrOk</c> when the user agrees.</returns>
function NewReplacementPreview( const AOwner: TComponent; const AFormName: string; const APicture: TBitmap ): TForm;
implementation

uses
  System.Math, System.StrUtils, Vcl.Buttons;

type
  /// <summary>The larger picture shown under the mouse:  a hint window, so it never takes the focus and stays on top.
  /// </summary>
  TVisualFormPreviewWindow = class( THintWindow )
  strict private
    /// <summary>The picture; the frame owns it.</summary>
    FPicture: TBitmap;
  protected
    /// <summary>Draws the picture.</summary>
    procedure Paint; override;
  public
    /// <summary>Shows it, without taking the focus.</summary>
    /// <param name="ABounds">Its rectangle, in screen pixels.</param>
    procedure ShowAt( const ABounds: TRect );
    /// <summary>Hides it.</summary>
    procedure HideIt;
    /// <summary>The picture it shows; the frame owns it.</summary>
    property Picture: TBitmap read FPicture write FPicture;
  end;

procedure TVisualFormPreviewWindow.Paint;
begin
  if FPicture <> nil then
    Canvas.Draw( 0, 0, FPicture );
end;

procedure TVisualFormPreviewWindow.ShowAt( const ABounds: TRect );
begin
  BoundsRect        := ABounds;
  SetWindowPos( Handle, HWND_TOPMOST, ABounds.Left, ABounds.Top, ABounds.Width, ABounds.Height,
    SWP_NOACTIVATE or SWP_SHOWWINDOW );
  Invalidate;
end;

procedure TVisualFormPreviewWindow.HideIt;
begin
  if HandleAllocated then
    ShowWindow( Handle, SW_HIDE );
end;

{$R *.dfm}

type
  /// <summary>The question whether to show another picture for a form.</summary>
  TReplacePictureForm = class( TGuideForm );

function NewReplacementPreview( const AOwner: TComponent; const AFormName: string; const APicture: TBitmap ): TForm;
begin
  Result            := TReplacePictureForm.CreateNew( AOwner );
  try
    Result.Caption  := 'Replace Picture';
    Result.BorderIcons := [ biSystemMenu ];
    Result.Position := poMainFormCenter;
    Result.ClientWidth := EnsureRange( APicture.Width + 24, 420, Screen.WorkAreaWidth * 3 div 4 );
    Result.ClientHeight := EnsureRange( APicture.Height + 120, 300, Screen.WorkAreaHeight * 3 div 4 );

    var lblWhat     := TLabel.Create( Result );
    lblWhat.Parent  := Result;
    lblWhat.Align   := alTop;
    lblWhat.AlignWithMargins := True;
    lblWhat.WordWrap := True;
    lblWhat.ShowAccelChar := False;
    lblWhat.Caption := Format( 'This picture is shown for %s in place of its own, until you capture the form again or ' +
      'clear the replacements.  It is %d x %d.', [ AFormName, APicture.Width, APicture.Height ] );

    var pnlButtons  := TPanel.Create( Result );
    pnlButtons.Parent := Result;
    pnlButtons.Align := alBottom;
    pnlButtons.Height := 40;
    pnlButtons.BevelOuter := bvNone;
    pnlButtons.ShowCaption := False;

    var btnCancel   := TBitBtn.Create( Result );
    btnCancel.Parent := pnlButtons;
    btnCancel.Caption := 'Cancel';
    btnCancel.Cancel := True;
    btnCancel.ModalResult := mrCancel;
    btnCancel.Align := alRight;
    btnCancel.AlignWithMargins := True;

    var btnOk       := TBitBtn.Create( Result );
    btnOk.Parent    := pnlButtons;
    btnOk.Caption   := 'OK';
    btnOk.Default   := True;
    btnOk.ModalResult := mrOk;
    btnOk.Align     := alRight;
    btnOk.AlignWithMargins := True;
    // Nothing is aligned before the window exists, and of two at the same place the later one ends on the right
    btnCancel.Left  := btnOk.BoundsRect.Right;
    btnOk.TabOrder  := 0;

    var imgPicture  := TImage.Create( Result );
    imgPicture.Parent := Result;
    imgPicture.Align := alClient;
    imgPicture.AlignWithMargins := True;
    imgPicture.Center := True;
    imgPicture.Proportional := True; // shrinks a large picture, never enlarges a small one
    imgPicture.Picture.Assign( APicture );
  except
    Result.Free;
    raise;
  end;
end;

const
  /// <summary>The space round a thumbnail, in pixels.</summary>
  cMargin           = 8;
  /// <summary>How long a pause starts a new search, in milliseconds.</summary>
  cTypingPauseMs    = 1000;
  /// <summary>How often a picture is read while any is wanted, in milliseconds.</summary>
  cLoadIntervalMs   = 15;
  /// <summary>The most the thumbnails kept may take, in bytes, unless those in view alone need more:  the 32-bit IDE has
  /// little address space to spare.</summary>
  cMaxThumbBytes    = 64 * 1024 * 1024;

{ TVisualFormsFrame }

constructor TVisualFormsFrame.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  FThumbs           := TObjectDictionary<string, TBitmap>.Create( [ doOwnsValues ] );
  FWanted           := TList<string>.Create;
  FUnshown          := TList<string>.Create;
  FLook             := TVisualFormsLook.Make( 160, 100, 20, Ord( vflFitWidth ), 4 );
  BuildControls;
end;

destructor TVisualFormsFrame.Destroy;
begin
  if FPresenter <> nil then
    FPresenter.FrameDestroyed( Self );
  Detach;
  inherited Destroy;
  // After the controls: one could still be drawn while it is taken down
  FreeAndNil( FWanted );
  FreeAndNil( FUnshown );
  FreeAndNil( FThumbs );
  FreeAndNil( FPreviewPicture );
end;

procedure TVisualFormsFrame.BuildControls;
begin
  tbrMain           := TToolBar.Create( Self );
  tbrMain.Parent    := Self;
  tbrMain.Align     := alTop;
  tbrMain.ShowCaptions := True;
  tbrMain.AutoSize  := True;
  tbrMain.Flat      := True;
  tbrMain.ShowHint  := True;

  pnlFilter         := TPanel.Create( Self );
  pnlFilter.Parent  := Self;
  pnlFilter.Align   := alTop;
  pnlFilter.BevelOuter := bvNone;
  pnlFilter.ShowCaption := False;
  pnlFilter.Padding.SetBounds( 4, 4, 4, 4 );

  chkOpenOnly       := TCheckBox.Create( Self );
  chkOpenOnly.Parent := pnlFilter;
  chkOpenOnly.Align := alRight;
  chkOpenOnly.AlignWithMargins := True;
  chkOpenOnly.Caption := 'Open only';
  chkOpenOnly.Width := 96;
  chkOpenOnly.Hint  := 'Show only the forms that are open in the IDE';
  chkOpenOnly.ShowHint := True;
  chkOpenOnly.OnClick := FilterChanged;

  cboKind           := TComboBox.Create( Self );
  cboKind.Parent    := pnlFilter;
  cboKind.Align     := alRight;
  cboKind.AlignWithMargins := True;
  cboKind.Width     := 130;
  cboKind.Style     := csDropDownList;
  cboKind.OnChange  := FilterChanged;

  edtFilter         := TEdit.Create( Self );
  edtFilter.Parent  := pnlFilter;
  edtFilter.Align   := alClient;
  edtFilter.AlignWithMargins := True;
  edtFilter.TextHint := 'Filter by name';
  edtFilter.OnChange := FilterChanged;

  stbStatus         := TStatusBar.Create( Self );
  stbStatus.Parent  := Self;
  stbStatus.Align   := alBottom;
  stbStatus.SimplePanel := False;
  stbStatus.Panels.Add.Width := 220;
  stbStatus.Panels.Add.Width := 300;
  stbStatus.Panels.Add.Width := 100;

  mnuForms          := TPopupMenu.Create( Self );
  mnuForms.OnPopup  := MenuPopup;
  FFormItems        := [ AddItem( 'Open', OpenClick, VK_RETURN ) ];
  FCaptureItem      := AddItem( 'Capture Form', CaptureClick );
  FFormItems[ 0 ].Default := True;
  AddItem( '-', nil );
  FPictureItems     := [ AddItem( 'Copy Form', CopyClick, ShortCut( Ord( 'C' ), [ ssCtrl ] ) ),
    AddItem( 'Print Form...', PrintClick ) ];
  FFormItems        := FFormItems + [ AddItem( 'Inherit from this Form...', InheritClick ) ];
  FReplaceItem      := AddItem( 'Replace Picture...', ReplaceClick );
  AddItem( '-', nil );
  FCaptureAllItem   := AddItem( 'Capture All Missing or Out of Date', CaptureAllClick );
  FStopItem         := AddItem( 'Stop Capturing', StopClick, VK_ESCAPE );
  FClearItem        := AddItem( 'Clear Replacements...', ClearReplacementsClick );
  FRemoveItem       := AddItem( 'Remove Visual Forms...', RemoveClick );
  AddItem( '-', nil );
  FOpenOnlyItem     := AddItem( 'Show Open Forms', OpenOnlyClick );
  AddItem( 'Larger', LargerClick );
  AddItem( 'Smaller', SmallerClick );
  AddItem( 'Default Size', DefaultSizeClick );
  AddItem( '-', nil );
  FToolbarItem      := AddItem( 'Toolbar', ToolbarClick );
  FStatusBarItem    := AddItem( 'Status Bar', StatusBarClick );
  AddItem( '-', nil );
  AddItem( 'Refresh', RefreshClick, VK_F5 );

  grdForms          := TDrawGrid.Create( Self );
  grdForms.Parent   := Self;
  grdForms.Align    := alClient;
  grdForms.FixedCols := 0;
  grdForms.FixedRows := 0;
  grdForms.DefaultDrawing := False;
  grdForms.DoubleBuffered := True;
  grdForms.Options  := [ goThumbTracking ];
  grdForms.ScrollBars := ssVertical;
  grdForms.PopupMenu := mnuForms;
  grdForms.OnDrawCell := DrawForm;
  grdForms.OnSelectCell := SelectForm;
  grdForms.OnMouseDown := GridMouseDown;
  grdForms.OnMouseWheelUp := GridMouseWheelUp;
  grdForms.OnMouseWheelDown := GridMouseWheelDown;
  grdForms.OnDblClick := GridDblClick;
  grdForms.OnKeyDown := GridKeyDown;
  grdForms.OnKeyPress := GridKeyPress;
  grdForms.OnKeyUp  := GridKeyUp;
  grdForms.OnMouseMove := GridMouseMove;
  grdForms.OnMouseLeave := GridMouseLeave;
  grdForms.OnTopLeftChanged := GridTopLeftChanged;
  FNoPreviewIndex   := -1;
  grdForms.ShowHint := True;
  FPreviewIndex     := -1;
  FHintIndex        := -2;
  FPreviewOn        := True;
  FPreviewNeedsCtrl := True;

  FLoader           := TTimer.Create( Self );
  FLoader.Enabled   := False;
  FLoader.Interval  := cLoadIntervalMs;
  FLoader.OnTimer   := LoadNext;
  OnResize          := FrameResized;
  ArrangeGrid;
end;

function TVisualFormsFrame.AddItem( const ACaption: string; const AOnClick: TNotifyEvent;
  const AShortCut: TShortCut ): TMenuItem;
begin
  Result            := TMenuItem.Create( mnuForms );
  Result.Caption    := ACaption;
  Result.OnClick    := AOnClick;
  // Shown only: a shortcut set here would also act while the filter box has the focus.  GridKeyDown does the work
  if AShortCut <> 0 then
    Result.Caption  := ACaption + #9 + ShortCutToText( AShortCut );
  mnuForms.Items.Add( Result );
end;

procedure TVisualFormsFrame.Attach( const APresenter: IVisualFormsPresenter; const AThemeColor: TVisualFormsColor;
  const ALook: TVisualFormsLook );
begin
  FPresenter        := APresenter;
  FThemeColor       := AThemeColor;
  FLook             := ALook;
  grdForms.Color    := Themed( clWindow );
  ForgetPictures;
  if cboKind.Items.Count = 0 then
  begin
    // Not in the constructor: a combo box holds its items in its window, and the IDE makes the frame without a parent.
    // After the first, in the order of TVisualFormKind
    cboKind.Items.AddStrings( [ 'All', 'Forms', 'Frames', 'Data modules' ] );
    cboKind.ItemIndex := 0;
  end;
  // Not in the constructor either:  a toolbar button needs its toolbar's window
  if tbrMain.ButtonCount = 0 then
  begin
    // Added right to left:  a new button goes at the left of those already there
    AddButton( 'Refresh', RefreshClick, 'List the forms again and read their pictures again ( F5 )' );
    AddButton( '-', nil, '' );
    AddButton( 'Default Size', DefaultSizeClick, 'Thumbnails at their first size' );
    AddButton( 'Larger', LargerClick, 'Larger thumbnails' );
    AddButton( 'Smaller', SmallerClick, 'Smaller thumbnails' );
    AddButton( '-', nil, '' );
    btnStop         := AddButton( 'Stop', StopClick, 'Stop capturing ( Escape )' );
    btnCaptureAll   := AddButton( 'Capture All', CaptureAllClick, 'Take the pictures that are missing or out of date' );
    btnCaptureForm  := AddButton( 'Capture Form', CaptureClick, 'Take the chosen form''s picture now' );
    FFormButtons    := [ AddButton( 'Open', OpenClick, 'Open the chosen form ( Enter )' ) ];
  end;
  ArrangeFilter;
  ArrangeGrid;
end;

procedure TVisualFormsFrame.Detach;
begin
  FPresenter        := nil;
  FThemeColor       := nil;
  if FLoader <> nil then
    FLoader.Enabled := False;
end;

function TVisualFormsFrame.Themed( const AColor: TColor ): TColor;
begin
  if Assigned( FThemeColor ) then
    Result          := FThemeColor( AColor )
  else
    Result          := AColor;
end;

procedure TVisualFormsFrame.ShowForms( const AForms: TArray<TVisualForm> );
begin
  var iColumns      := grdForms.ColCount;
  var iTopRow       := grdForms.TopRow;
  var iLeftCol      := grdForms.LeftCol;
  FForms            := Copy( AForms );
  ApplyFilter;
  // The list changes whenever any file is opened or closed
  ScrollBack( iColumns, iTopRow, iLeftCol );
end;

procedure TVisualFormsFrame.ShowUnreadable( const AUnreadable: Boolean );
begin
  if AUnreadable = FUnreadable then
    Exit;
  FUnreadable       := AUnreadable;
  ShowCount;
end;

function TVisualFormsFrame.CurrentFilter: TVisualFormFilter;
begin
  Result            := TVisualFormFilter.All;
  Result.Text       := Trim( edtFilter.Text );
  Result.OpenOnly   := chkOpenOnly.Checked;
  if cboKind.ItemIndex > 0 then
    Result.Kinds    := [ TVisualFormKind( cboKind.ItemIndex - 1 ) ];
end;

procedure TVisualFormsFrame.ApplyFilter;
var
  rChosen           : TVisualForm;
begin
  var bChosen       := TryChosen( rChosen );
  HidePreview;
  FHintIndex        := -2;
  FNoPreviewIndex   := -1;
  FShown            := FormsToShow( FForms, CurrentFilter );
  ArrangeGrid;
  var iChoose       := 0;
  if bChosen then
    for var iForm := 0 to High( FShown ) do
      if SameText( FShown[ iForm ].FormFile, rChosen.FormFile ) then
        iChoose     := iForm;
  grdForms.Invalidate;
  ShowCount;
  if Length( FShown ) > 0 then
    ChooseIndex( iChoose )
  else
  begin
    ShowChosen( -1 );
    EnableButtons( -1 );
  end;
end;

procedure TVisualFormsFrame.ArrangeGrid;
begin
  // The cells move:  the form under the mouse is another one
  HidePreview;
  FHintIndex        := -2;
  FNoPreviewIndex   := -1;
  var iChosen       := Max( ChosenIndex, 0 );
  // The other layouts do not follow the window's width, so a row can be wider than it
  if FLook.Layout = vflFitWidth then
    grdForms.ScrollBars := ssVertical
  else
    grdForms.ScrollBars := ssBoth;
  grdForms.DefaultColWidth := FLook.ThumbSize.cx + 2 * cMargin;
  grdForms.Canvas.Font := grdForms.Font;
  grdForms.DefaultRowHeight := FLook.ThumbSize.cy + 3 * cMargin + Abs( grdForms.Font.Height ) * 4 div 3;
  // The scroll bar's width is always left free: with the width it leaves when shown, showing it could change the number
  // of columns, and that could hide it again
  var iWidth        := grdForms.Width - GetSystemMetrics( SM_CXVSCROLL ) - 4;
  var iColumns      := ThumbColumns( FLook.Layout, FLook.PerRow, iWidth, grdForms.DefaultColWidth, Length( FShown ) );
  // Back to the first cell before the grid shrinks: it would otherwise move its chosen cell to one that may be empty
  grdForms.OnSelectCell := nil;
  try
    grdForms.Col    := 0;
    grdForms.Row    := 0;
    grdForms.ColCount := iColumns;
    grdForms.RowCount := Max( 1, ( Length( FShown ) + iColumns - 1 ) div iColumns );
  finally
    grdForms.OnSelectCell := SelectForm;
  end;
  // Not reported here:  the callers report the choice once, when they are done
  if iChosen < Length( FShown ) then
  begin
    FChoosing       := True;
    try
      ChooseIndex( iChosen );
    finally
      FChoosing     := False;
    end;
  end;
end;

procedure TVisualFormsFrame.ArrangeFilter;
begin
  if not HandleAllocated then
    Exit; // text cannot be measured yet; the first resize follows
  grdForms.Canvas.Font := grdForms.Font;
  cboKind.Width     := grdForms.Canvas.TextWidth( 'Data modules' ) + 2 * GetSystemMetrics( SM_CXVSCROLL );
  chkOpenOnly.Width := grdForms.Canvas.TextWidth( chkOpenOnly.Caption ) + 2 * GetSystemMetrics( SM_CXMENUCHECK );
  pnlFilter.Height  := cboKind.Height + 2 * cboKind.Margins.Top + 2 * pnlFilter.Padding.Top;
  // Measured in the status bar's own font ( the system's, not the IDE's ), with the longest text each panel holds
  var oGridFont     := TFont.Create;
  try
    oGridFont.Assign( grdForms.Canvas.Font );
    grdForms.Canvas.Font := stbStatus.Font;
    stbStatus.Panels[ 0 ].Width := grdForms.Canvas.TextWidth( 'Capturing, 999 left ( Escape stops )' ) + 16;
    stbStatus.Panels[ 1 ].Width := grdForms.Canvas.TextWidth( PictureStateText( vpsOutOfDate,
      EncodeDate( 2026, 12, 28 ) + EncodeTime( 23, 58, 58, 0 ) ) ) + 16;
  finally
    grdForms.Canvas.Font := oGridFont;
    oGridFont.Free;
  end;
end;

procedure TVisualFormsFrame.ShowCount;
begin
  if FCapturing then
    Exit; // the capture has the line
  if ( Length( FForms ) = 0 ) and FUnreadable then
    stbStatus.Panels[ 0 ].Text := 'The picture record cannot be read'
  else if Length( FForms ) = 0 then
    stbStatus.Panels[ 0 ].Text := 'The active project has no forms'
  else if Length( FShown ) = Length( FForms ) then
    stbStatus.Panels[ 0 ].Text := Format( '%d forms', [ Length( FForms ) ] )
  else
    stbStatus.Panels[ 0 ].Text := Format( '%d of %d forms', [ Length( FShown ), Length( FForms ) ] );
end;

procedure TVisualFormsFrame.ShowCapturing( const ALeft: Integer );
begin
  FCapturing        := ALeft > 0;
  if FCapturing then
    stbStatus.Panels[ 0 ].Text := Format( 'Capturing, %d left ( Escape stops )', [ ALeft ] )
  else
    ShowCount;
  EnableButtons( ChosenIndex );
end;

procedure TVisualFormsFrame.ShowAllCurrent;
begin
  if not FCapturing and ( Length( FForms ) > 0 ) then
    stbStatus.Panels[ 0 ].Text := 'Every picture is up to date';
end;

procedure TVisualFormsFrame.ShowChrome( const AToolbar, AStatusBar: Boolean );
begin
  tbrMain.Visible   := AToolbar;
  stbStatus.Visible := AStatusBar;
  // Hidden, it is not kept up to date
  ShowChosen( ChosenIndex );
end;

procedure TVisualFormsFrame.ShowChosen( const AIndex: Integer );
var
  dTaken            : TDateTime;
begin
  // Hidden, nothing is read:  the picture's state costs a few file-system calls on each move
  if not stbStatus.Visible then
    Exit;
  ShowCount; // what ShowAllCurrent said was true then, and may not be any more
  stbStatus.Panels[ 2 ].Text := Format( '%d x %d', [ FLook.ThumbSize.cx, FLook.ThumbSize.cy ] );
  if ( AIndex < 0 ) or ( AIndex > High( FShown ) ) or ( FPresenter = nil ) then
    stbStatus.Panels[ 1 ].Text := ''
  else
  begin
    // Two statements:  in one call, Win32 passes dTaken by value before PictureState has set it
    var eState      := FPresenter.PictureState( FShown[ AIndex ].FormFile, dTaken );
    stbStatus.Panels[ 1 ].Text := PictureStateText( eState, dTaken );
  end;
end;

procedure TVisualFormsFrame.EnableButtons( const AIndex: Integer );
begin
  if btnStop = nil then
    Exit; // not attached yet:  the buttons are made then
  for var oButton in FFormButtons do
    oButton.Enabled := AIndex >= 0;
  btnCaptureForm.Enabled := ( AIndex >= 0 ) and not FCapturing;
  btnCaptureAll.Enabled := not FCapturing;
  btnStop.Enabled   := FCapturing;
end;

function TVisualFormsFrame.AddButton( const ACaption: string; const AClick: TNotifyEvent; const AHint: string ): TToolButton;
begin
  Result            := TToolButton.Create( Self );
  Result.Parent     := tbrMain;
  if ACaption = '-' then
  begin
    Result.Style    := tbsSeparator;
    Result.Width    := 8;
    Exit;
  end;
  Result.Caption    := ACaption;
  Result.Hint       := AHint;
  Result.OnClick    := AClick;
end;

procedure TVisualFormsFrame.DefaultSizeClick( Sender: TObject );
begin
  var rSize         := TSize.Create( cDefaultThumbWidth, cDefaultThumbHeight );
  if rSize = FLook.ThumbSize then
    Exit;
  FLook.ThumbSize   := rSize;
  ForgetPictures;
  ArrangeGrid;
  ShowChosen( ChosenIndex );
  if FPresenter <> nil then
    FPresenter.ThumbSizeChanged( FLook.ThumbSize );
end;

procedure TVisualFormsFrame.ToolbarClick( Sender: TObject );
begin
  ShowChrome( not tbrMain.Visible, stbStatus.Visible );
  if FPresenter <> nil then
    FPresenter.ChromeChanged( tbrMain.Visible, stbStatus.Visible );
end;

procedure TVisualFormsFrame.StatusBarClick( Sender: TObject );
begin
  ShowChrome( tbrMain.Visible, not stbStatus.Visible );
  if FPresenter <> nil then
    FPresenter.ChromeChanged( tbrMain.Visible, stbStatus.Visible );
end;

procedure TVisualFormsFrame.SetPreview( const AShow, ANeedsCtrl: Boolean );
begin
  FPreviewOn        := AShow;
  FPreviewNeedsCtrl := ANeedsCtrl;
  if not AShow then
    HidePreview;
end;

function TVisualFormsFrame.PreviewFormFile: string;
begin
  if ( FPreviewIndex >= 0 ) and ( FPreviewIndex <= High( FShown ) ) then
    Result          := FShown[ FPreviewIndex ].FormFile
  else
    Result          := '';
end;

procedure TVisualFormsFrame.ShowPreviewAt( const APoint: TPoint; const ACtrl: Boolean );
var
  iCol, iRow        : Integer;
  oPicture          : TBitmap;
begin
  var iIndex        := -1;
  if grdForms.ClientRect.Contains( APoint ) then
  begin
    grdForms.MouseToCell( APoint.X, APoint.Y, iCol, iRow );
    iIndex          := CellIndex( iCol, iRow );
  end;
  if ( iIndex < 0 ) or not FPreviewOn or ( FPreviewNeedsCtrl and not ACtrl ) or ( FPresenter = nil ) then
  begin
    HidePreview;
    Exit;
  end;
  if ( iIndex = FPreviewIndex ) or ( iIndex = FNoPreviewIndex ) then
    Exit;
  // A form with no picture has nothing larger to show; it is not read again until the list or a picture changes
  if not ReadThumbnail( FShown[ iIndex ].FormFile, TSize.Create( cPreviewWidth, cPreviewHeight ), oPicture ) then
  begin
    HidePreview;
    FNoPreviewIndex := iIndex;
    Exit;
  end;
  FreeAndNil( FPreviewPicture );
  FPreviewPicture   := oPicture;
  FPreviewIndex     := iIndex;
  if FPreview = nil then
  begin
    FPreview        := TVisualFormPreviewWindow.Create( Self );
    // Owned by the application's window, as THintWindow.ActivateHint does:  it goes with the IDE when that is minimised
    FPreview.ParentWindow := Application.Handle;
    // Made here, not with the other controls:  the loader stays the frame's first timer
    FPreviewWatch   := TTimer.Create( Self );
    FPreviewWatch.Enabled := False;
    FPreviewWatch.Interval := 100;
    FPreviewWatch.OnTimer := PreviewWatchTimer;
  end;
  TVisualFormPreviewWindow( FPreview ).Picture := FPreviewPicture;
  var rCursor       := grdForms.ClientToScreen( APoint );
  // The window's border is one pixel on each side
  var rSize         := TSize.Create( FPreviewPicture.Width + 2, FPreviewPicture.Height + 2 );
  var rBounds       := PreviewPlacement( rCursor, rSize, Screen.MonitorFromPoint( rCursor ).WorkareaRect );
  // The tip would sit on top of the picture:  none while it shows
  grdForms.Hint     := '';
  Application.CancelHint;
  TVisualFormPreviewWindow( FPreview ).ShowAt( rBounds );
  FPreviewWatch.Enabled := True;
end;

procedure TVisualFormsFrame.HidePreview;
begin
  if FPreviewWatch <> nil then
    FPreviewWatch.Enabled := False;
  if FPreview <> nil then
  begin
    TVisualFormPreviewWindow( FPreview ).HideIt;
    TVisualFormPreviewWindow( FPreview ).Picture := nil;
  end;
  // The tip was cleared while it showed:  the next move works it out again
  if FPreviewIndex >= 0 then
    FHintIndex      := -2;
  FPreviewIndex     := -1;
  FreeAndNil( FPreviewPicture );
end;

function TVisualFormsFrame.PreviewWindowShown: Boolean;
begin
  Result            := ( FPreview <> nil ) and FPreview.HandleAllocated and
    ( GetWindowLong( FPreview.Handle, GWL_STYLE ) and WS_VISIBLE <> 0 );
end;

procedure TVisualFormsFrame.CheckPreview;
begin
  if FPreviewIndex < 0 then
    Exit;
  var bKeep         := Application.Active and grdForms.HandleAllocated and
    ( WindowFromPoint( Mouse.CursorPos ) = grdForms.Handle );
  if bKeep and FPreviewNeedsCtrl then
    bKeep           := GetKeyState( VK_CONTROL ) < 0;
  if not bKeep then
    HidePreview;
end;

procedure TVisualFormsFrame.PreviewWatchTimer( Sender: TObject );
begin
  CheckPreview;
end;

procedure TVisualFormsFrame.GridTopLeftChanged( Sender: TObject );
begin
  HidePreview;
  FHintIndex        := -2;
  FNoPreviewIndex   := -1;
end;

function TVisualFormsFrame.HintFor( const AIndex: Integer ): string;
var
  dTaken            : TDateTime;
begin
  if ( AIndex < 0 ) or ( AIndex > High( FShown ) ) then
    Exit( '' );
  var rForm         := FShown[ AIndex ];
  Result            := rForm.FormName + ', ' + KindText( rForm.Kind ) + sLineBreak + rForm.FormFile;
  if FPresenter <> nil then
  begin
    // Two statements:  in one call, Win32 passes dTaken by value before PictureState has set it
    var eState      := FPresenter.PictureState( rForm.FormFile, dTaken );
    Result          := Result + sLineBreak + PictureStateText( eState, dTaken );
  end;
end;

procedure TVisualFormsFrame.GridMouseMove( Sender: TObject; Shift: TShiftState; X, Y: Integer );
var
  iCol, iRow        : Integer;
begin
  grdForms.MouseToCell( X, Y, iCol, iRow );
  var iIndex        := CellIndex( iCol, iRow );
  if iIndex <> FHintIndex then
  begin
    FHintIndex      := iIndex;
    grdForms.Hint   := HintFor( iIndex );
    // Shown again for the new form, not left up with the last one's words
    Application.CancelHint;
  end;
  ShowPreviewAt( TPoint.Create( X, Y ), ssCtrl in Shift );
end;

procedure TVisualFormsFrame.GridMouseLeave( Sender: TObject );
begin
  HidePreview;
  FHintIndex        := -2;
end;

procedure TVisualFormsFrame.GridKeyUp( Sender: TObject; var Key: Word; Shift: TShiftState );
begin
  if ( Key = VK_CONTROL ) and FPreviewNeedsCtrl then
    HidePreview;
end;

function TVisualFormsFrame.CellIndex( const ACol, ARow: Integer ): Integer;
begin
  Result            := -1;
  if ( ACol < 0 ) or ( ARow < 0 ) then
    Exit;
  var iIndex        := ARow * grdForms.ColCount + ACol;
  if iIndex < Length( FShown ) then
    Result          := iIndex;
end;

function TVisualFormsFrame.ChosenIndex: Integer;
begin
  Result            := CellIndex( grdForms.Col, grdForms.Row );
end;

procedure TVisualFormsFrame.ChooseIndex( const AIndex: Integer );
begin
  // The row first, in the first column, which is never empty: the cell on the way may otherwise be refused
  var iLeft         := grdForms.LeftCol;
  var bOuter        := FChoosing;
  FChoosing         := True;
  try
    grdForms.Col    := 0;
    grdForms.Row    := AIndex div grdForms.ColCount;
    grdForms.Col    := AIndex mod grdForms.ColCount;
  finally
    FChoosing       := bOuter;
  end;
  if not bOuter then
  begin
    ShowChosen( AIndex );
    EnableButtons( AIndex );
  end;
  // The grid scrolls to a cell only as it is chosen: one chosen before may be out of view
  if ( grdForms.Row < grdForms.TopRow ) or ( grdForms.Row >= grdForms.TopRow + grdForms.VisibleRowCount ) then
    grdForms.TopRow := Min( grdForms.Row, Max( 0, grdForms.RowCount - grdForms.VisibleRowCount ) );
  // Sideways, passing the first column scrolled the grid: back to where it was, or as far as the cell needs
  iLeft             := EnsureRange( iLeft, Max( 0, grdForms.Col - Max( 1, grdForms.VisibleColCount ) + 1 ), grdForms.Col );
  if grdForms.LeftCol <> iLeft then
    grdForms.LeftCol := iLeft;
end;

procedure TVisualFormsFrame.ScrollBack( const AColumns, ATopRow, ALeftCol: Integer );
begin
  if grdForms.ColCount <> AColumns then
    Exit;
  grdForms.TopRow   := EnsureRange( ATopRow, 0, Max( 0, grdForms.RowCount - grdForms.VisibleRowCount ) );
  grdForms.LeftCol  := EnsureRange( ALeftCol, 0, Max( 0, grdForms.ColCount - grdForms.VisibleColCount ) );
end;

function TVisualFormsFrame.ChoseLastForm( const ARows: Integer ): Boolean;
begin
  var iRow          := Min( grdForms.Row + ARows, grdForms.RowCount - 1 );
  Result            := ( iRow > grdForms.Row ) and ( CellIndex( grdForms.Col, iRow ) < 0 );
  if Result then
    ChooseIndex( High( FShown ) );
end;

function TVisualFormsFrame.TryChosen( out AForm: TVisualForm ): Boolean;
begin
  var iIndex        := ChosenIndex;
  Result            := iIndex >= 0;
  if Result then
    AForm           := FShown[ iIndex ]
  else
    AForm           := Default( TVisualForm );
end;

procedure TVisualFormsFrame.SelectForm( Sender: TObject; ACol, ARow: Integer; var CanSelect: Boolean );
begin
  var iIndex        := CellIndex( ACol, ARow );
  CanSelect         := iIndex >= 0;
  if CanSelect and not FChoosing then
  begin
    ShowChosen( iIndex );
    EnableButtons( iIndex );
  end;
end;

procedure TVisualFormsFrame.DrawForm( Sender: TObject; ACol, ARow: Integer; Rect: TRect; State: TGridDrawState );
var
  oThumb            : TBitmap;
begin
  var oCanvas       := grdForms.Canvas;
  var iIndex        := CellIndex( ACol, ARow );
  var bChosen       := ( iIndex >= 0 ) and ( gdSelected in State );
  oCanvas.Font      := grdForms.Font;
  if bChosen then
  begin
    oCanvas.Brush.Color := Themed( clHighlight );
    oCanvas.Font.Color := Themed( clHighlightText );
  end
  else
  begin
    oCanvas.Brush.Color := Themed( clWindow );
    oCanvas.Font.Color := Themed( clWindowText );
  end;
  oCanvas.FillRect( Rect );
  if iIndex < 0 then
    Exit;

  var rForm         := FShown[ iIndex ];
  var sKey          := LowerCase( rForm.FormFile );
  var rBox          := TRect.Create( TPoint.Create( Rect.Left + cMargin, Rect.Top + cMargin ), FLook.ThumbSize.cx,
    FLook.ThumbSize.cy );
  var bRead         := FThumbs.TryGetValue( sKey, oThumb );
  if bRead and ( oThumb <> nil ) then
    oCanvas.Draw( rBox.Left + ( rBox.Width - oThumb.Width ) div 2, rBox.Top + ( rBox.Height - oThumb.Height ) div 2, oThumb )
  else
  begin
    oCanvas.Pen.Color := Themed( clGrayText );
    oCanvas.Rectangle( rBox );
    if bRead then
    begin
      var rText     := rBox;
      var sNone     := 'No picture yet';
      oCanvas.TextRect( rText, sNone, [ tfCenter, tfVerticalCenter, tfSingleLine, tfEndEllipsis ] );
    end
    else
    begin
      FWanted.Remove( sKey );
      FWanted.Add( sKey );
      FLoader.Enabled := FPresenter <> nil;
    end;
  end;

  if rForm.IsOpen then
    oCanvas.Font.Style := [ fsBold ];
  var rName         := TRect.Create( Rect.Left + 2, rBox.Bottom + 2, Rect.Right - 2, Rect.Bottom - 2 );
  var sName         := rForm.FormName;
  oCanvas.TextRect( rName, sName, [ tfCenter, tfVerticalCenter, tfSingleLine, tfEndEllipsis, tfNoPrefix ] );
end;

procedure TVisualFormsFrame.LoadNext( Sender: TObject );
var
  oThumb            : TBitmap;
begin
  while ( FWanted.Count > 0 ) and ( FPresenter <> nil ) do
  begin
    // The last drawn first: it is the likeliest to be in view still
    var sKey        := FWanted.Last;
    FWanted.Delete( FWanted.Count - 1 );
    for var iForm := 0 to High( FShown ) do
      if LowerCase( FShown[ iForm ].FormFile ) = sKey then
      begin
        var iCol    := iForm mod grdForms.ColCount;
        var iRow    := iForm div grdForms.ColCount;
        if grdForms.CellRect( iCol, iRow ).IsEmpty then
          Break; // scrolled away: drawing it again asks again
        ReadThumbnail( FShown[ iForm ].FormFile, FLook.ThumbSize, oThumb );
        MakeRoomFor( oThumb );
        FThumbs.AddOrSetValue( sKey, oThumb );
        grdForms.Invalidate;
        Exit; // one a tick
      end;
  end;
  FLoader.Enabled   := False;
end;

function TVisualFormsFrame.ReadThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
begin
  Result            := False;
  AThumbnail        := nil;
  try
    Result          := FPresenter.TryThumbnail( AFormFile, ABox, AThumbnail );
  except
    // Too large a picture for what memory or address space is left, mostly in the 32-bit IDE; EOutOfResources is one too
    on E: EOutOfMemory do
      TellUnshown( AFormFile, E.Message );
    on E: EOSError do
      TellUnshown( AFormFile, E.Message );
    on E: EInvalidGraphicOperation do
      TellUnshown( AFormFile, E.Message );
  end;
end;

procedure TVisualFormsFrame.TellUnshown( const AFormFile, AWhy: string );
begin
  var sKey          := LowerCase( AFormFile );
  if FUnshown.Contains( sKey ) then
    Exit;
  FUnshown.Add( sKey );
  FPresenter.ThumbnailFailed( AFormFile, AWhy );
end;

procedure TVisualFormsFrame.MakeRoomFor( const ANew: TBitmap );

  // At four bytes a pixel, the most any of them takes
  function BytesOf( const AThumb: TBitmap ): Int64;
  begin
    Result          := 0;
    if AThumb <> nil then
      Result        := Int64( AThumb.Width ) * AThumb.Height * 4;
  end;

begin
  var iBytes        := BytesOf( ANew );
  for var oThumb in FThumbs.Values do
    iBytes          := iBytes + BytesOf( oThumb );
  if iBytes <= cMaxThumbBytes then
    Exit;
  var aInView       := TArray<string>( nil );
  for var iForm := 0 to High( FShown ) do
    if not grdForms.CellRect( iForm mod grdForms.ColCount, iForm div grdForms.ColCount ).IsEmpty then
      aInView       := aInView + [ LowerCase( FShown[ iForm ].FormFile ) ];
  for var rThumb in FThumbs.ToArray do
    if ( rThumb.Value <> nil ) and not MatchStr( rThumb.Key, aInView ) then
      FThumbs.Remove( rThumb.Key );
end;

procedure TVisualFormsFrame.PictureChanged( const AFormFile: string );
begin
  FThumbs.Remove( LowerCase( AFormFile ) );
  FUnshown.Remove( LowerCase( AFormFile ) );
  grdForms.Invalidate;
  FNoPreviewIndex   := -1;
  ShowChosen( ChosenIndex );
end;

procedure TVisualFormsFrame.ForgetPictures;
begin
  FThumbs.Clear;
  FWanted.Clear;
  grdForms.Invalidate;
end;

procedure TVisualFormsFrame.Zoom( const ALarger: Boolean );
begin
  var rSize         := ZoomedThumb( FLook.ThumbSize, FLook.ZoomPercent, ALarger );
  if rSize = FLook.ThumbSize then
    Exit; // at its limit
  FLook.ThumbSize   := rSize;
  ForgetPictures;
  ArrangeGrid;
  ShowChosen( ChosenIndex );
  if FPresenter <> nil then
    FPresenter.ThumbSizeChanged( FLook.ThumbSize );
end;

procedure TVisualFormsFrame.ChangeLook( const ALook: TVisualFormsLook );
begin
  if ( ALook.ThumbSize = FLook.ThumbSize ) and ( ALook.ZoomPercent = FLook.ZoomPercent ) and
    ( ALook.Layout = FLook.Layout ) and ( ALook.PerRow = FLook.PerRow ) then
    Exit;
  // The thumbnails read so far are of the old size; a layout alone keeps them
  if ALook.ThumbSize <> FLook.ThumbSize then
    ForgetPictures;
  FLook             := ALook;
  ArrangeGrid;
  ShowChosen( ChosenIndex );
end;

procedure TVisualFormsFrame.FocusForms;
begin
  if grdForms.CanFocus then
    grdForms.SetFocus;
end;

procedure TVisualFormsFrame.GridMouseDown( Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer );
var
  iCol, iRow        : Integer;
begin
  HidePreview;
  if Button <> mbRight then
    Exit;
  grdForms.MouseToCell( X, Y, iCol, iRow );
  var iIndex        := CellIndex( iCol, iRow );
  if iIndex >= 0 then
    ChooseIndex( iIndex );
end;

procedure TVisualFormsFrame.GridMouseWheelUp( Sender: TObject; Shift: TShiftState; MousePos: TPoint;
  var Handled: Boolean );
begin
  Handled           := ssCtrl in Shift;
  if Handled then
    Zoom( True );
end;

procedure TVisualFormsFrame.GridMouseWheelDown( Sender: TObject; Shift: TShiftState; MousePos: TPoint;
  var Handled: Boolean );
begin
  Handled           := ssCtrl in Shift;
  if Handled then
    Zoom( False )
  else
    Handled         := ChoseLastForm( 1 );
end;

procedure TVisualFormsFrame.GridDblClick( Sender: TObject );
var
  iCol, iRow        : Integer;
begin
  var rAt           := grdForms.ScreenToClient( Mouse.CursorPos );
  grdForms.MouseToCell( rAt.X, rAt.Y, iCol, iRow );
  // Beside the forms a double click opens nothing, whichever form is chosen
  if CellIndex( iCol, iRow ) >= 0 then
    OpenClick( Sender );
end;

procedure TVisualFormsFrame.GridKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
begin
  // Ctrl pressed with the mouse still over a form
  if Key = VK_CONTROL then
    ShowPreviewAt( grdForms.ScreenToClient( Mouse.CursorPos ), True );
  if ( Shift = [ ssCtrl ] ) and ( Key = VK_END ) and ( Length( FShown ) > 0 ) then
  begin
    // The grid would choose the last cell, which may be empty
    ChooseIndex( High( FShown ) );
    Key             := 0;
  end;
  if ( Shift = [ ssCtrl ] ) and ( Key = Ord( 'C' ) ) then
  begin
    // As the menu's Copy Form, which is offered only when the chosen form has a picture
    var rForm       : TVisualForm;
    if ( FPresenter <> nil ) and TryChosen( rForm ) and FPresenter.HasPicture( rForm.FormFile ) then
      FPresenter.CopyPicture( rForm.FormFile );
    Key             := 0;
  end;
  if Shift <> [ ] then
    Exit;
  case Key of
    VK_RETURN:
      OpenClick( Sender );
    VK_F5:
      RefreshClick( Sender );
    VK_DOWN:
      if not ChoseLastForm( 1 ) then
        Exit;
    VK_NEXT:
      if not ChoseLastForm( grdForms.VisibleRowCount ) then
        Exit;
  else
    Exit; // the grid's own
  end;
  Key               := 0;
end;

procedure TVisualFormsFrame.GridKeyPress( Sender: TObject; var Key: Char );
var
  iFound            : Integer;
begin
  if Key = #27 then
  begin
    FTyped          := '';
    if FCapturing then
      StopClick( Sender );
    Key             := #0;
    Exit;
  end;
  if Key < ' ' then
    Exit;
  var iNow          := GetTickCount64;
  if iNow - FTypedAt > cTypingPauseMs then
    FTyped          := '';
  FTypedAt          := iNow;
  FTyped            := FTyped + Key;
  if TryFindTyped( FShown, FTyped, iFound ) then
    ChooseIndex( iFound );
  Key               := #0;
end;

procedure TVisualFormsFrame.FilterChanged( Sender: TObject );
begin
  ApplyFilter;
end;

procedure TVisualFormsFrame.FrameResized( Sender: TObject );
begin
  var iColumns      := grdForms.ColCount;
  var iTopRow       := grdForms.TopRow;
  var iLeftCol      := grdForms.LeftCol;
  ArrangeFilter;
  ArrangeGrid;
  ScrollBack( iColumns, iTopRow, iLeftCol );
end;

procedure TVisualFormsFrame.MenuPopup( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  var bChosen       := TryChosen( rForm );
  for var oItem in FFormItems do
    oItem.Enabled   := bChosen;
  var bPicture      := bChosen and ( FPresenter <> nil ) and FPresenter.HasPicture( rForm.FormFile );
  for var oItem in FPictureItems do
    oItem.Enabled   := bPicture;
  FCaptureItem.Enabled := bChosen and not FCapturing;
  FCaptureAllItem.Enabled := not FCapturing;
  FStopItem.Enabled := FCapturing;
  FOpenOnlyItem.Checked := chkOpenOnly.Checked;
  FToolbarItem.Checked := tbrMain.Visible;
  FStatusBarItem.Checked := stbStatus.Visible;
  FReplaceItem.Enabled := bChosen and ( FPresenter <> nil ) and FPresenter.HasClipboardPicture;
  FClearItem.Enabled := ( FPresenter <> nil ) and not FCapturing and ( FPresenter.ReplacementCount > 0 );
  FRemoveItem.Enabled := ( FPresenter <> nil ) and not FCapturing and ( FPresenter.PictureCount > 0 );
end;

procedure TVisualFormsFrame.CopyClick( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  if ( FPresenter <> nil ) and TryChosen( rForm ) then
    FPresenter.CopyPicture( rForm.FormFile );
end;

procedure TVisualFormsFrame.PrintClick( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  if ( FPresenter <> nil ) and TryChosen( rForm ) then
    FPresenter.PrintPicture( rForm.FormFile );
end;

procedure TVisualFormsFrame.InheritClick( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  if ( FPresenter <> nil ) and TryChosen( rForm ) then
    FPresenter.InheritForm( rForm.FormFile, rForm.FormName );
end;

procedure TVisualFormsFrame.ReplaceClick( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  if ( FPresenter <> nil ) and TryChosen( rForm ) then
    FPresenter.ReplacePicture( rForm.FormFile );
end;

procedure TVisualFormsFrame.ClearReplacementsClick( Sender: TObject );
begin
  if FPresenter <> nil then
    FPresenter.ClearReplacements;
end;

procedure TVisualFormsFrame.RemoveClick( Sender: TObject );
begin
  if FPresenter <> nil then
    FPresenter.RemovePictures;
end;

procedure TVisualFormsFrame.OpenOnlyClick( Sender: TObject );
begin
  // The box's OnClick filters the list
  chkOpenOnly.Checked := not chkOpenOnly.Checked;
end;

procedure TVisualFormsFrame.OpenClick( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  if ( FPresenter <> nil ) and TryChosen( rForm ) then
    FPresenter.OpenForm( rForm.FormFile );
end;

procedure TVisualFormsFrame.CaptureClick( Sender: TObject );
var
  rForm             : TVisualForm;
begin
  if ( FPresenter <> nil ) and TryChosen( rForm ) then
    FPresenter.CaptureForm( rForm.FormFile );
end;

procedure TVisualFormsFrame.CaptureAllClick( Sender: TObject );
begin
  if FPresenter <> nil then
    FPresenter.CaptureAll;
end;

procedure TVisualFormsFrame.StopClick( Sender: TObject );
begin
  if FPresenter <> nil then
    FPresenter.StopCapture;
end;

procedure TVisualFormsFrame.RefreshClick( Sender: TObject );
begin
  if FPresenter <> nil then
    FPresenter.RefreshForms;
end;

procedure TVisualFormsFrame.LargerClick( Sender: TObject );
begin
  Zoom( True );
end;

procedure TVisualFormsFrame.SmallerClick( Sender: TObject );
begin
  Zoom( False );
end;

end.
