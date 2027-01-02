{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>Tests for <c>VisualFormsViews</c>: the window's frame on a form of its own, with a stand-in for the feature.
/// </summary>
unit TestVisualFormsViewsDUnitX;

interface

uses
  DUnitX.TestFramework, Winapi.Windows, System.Classes, System.Generics.Collections, System.SysUtils, System.Types, Vcl.Forms, Vcl.Graphics,
  Vcl.Menus, VisualFormsCore, VisualFormsViews;

type
  /// <summary>Writes down what the window asks for, and gives every form a red thumbnail but those named None.</summary>
  TFakePresenter = class( TInterfacedObject, IVisualFormsPresenter )
  private
    /// <summary>What was asked, one line each.</summary>
    FAsked: TStringList;
  public
    /// <summary>What <see cref="HasClipboardPicture"/> answers.</summary>
    ClipboardPicture: Boolean;
    /// <summary>What <see cref="PictureCount"/> answers.</summary>
    Pictures: Integer;
    /// <summary>What <see cref="ReplacementCount"/> answers.</summary>
    Replacements: Integer;
    /// <summary>What <see cref="PictureState"/> answers for Alpha; every other form has none.</summary>
    AlphaState: TVisualFormPictureState;
    /// <summary>When Alpha's picture was taken, as <see cref="PictureState"/> answers.</summary>
    AlphaTaken: TDateTime;
    /// <summary>The class <see cref="TryThumbnail"/> raises for Alpha; nil for none.</summary>
    AlphaRaises: ExceptClass;
    /// <summary>How many times <see cref="PictureState"/> was asked.</summary>
    Lookups: Integer;
    /// <summary>Starts with nothing asked.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>Writes down <c>open</c>.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure OpenForm( const AFormFile: string );
    /// <summary>Writes down <c>capture</c>.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure CaptureForm( const AFormFile: string );
    /// <summary>Writes down <c>all</c>.</summary>
    procedure CaptureAll;
    /// <summary>Writes down <c>stop</c>.</summary>
    procedure StopCapture;
    /// <summary>Writes down <c>refresh</c>.</summary>
    procedure RefreshForms;
    /// <summary>Writes nothing down:  a question, asked as the menu opens.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <returns>False for a form named None, as <see cref="TryThumbnail"/>.</returns>
    function HasPicture( const AFormFile: string ): Boolean;
    /// <summary>Writes down <c>copy</c>.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure CopyPicture( const AFormFile: string );
    /// <summary>Writes down <c>print</c>.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure PrintPicture( const AFormFile: string );
    /// <summary>Writes down <c>inherit</c> and the form's name.</summary>
    /// <param name="AFormFile">The form file:  its name must match the form's, or the view passed the wrong one.</param>
    /// <param name="AFormName">The form's name.</param>
    procedure InheritForm( const AFormFile, AFormName: string );
    /// <summary>Writes nothing down.</summary>
    /// <returns><see cref="ClipboardPicture"/>.</returns>
    function HasClipboardPicture: Boolean;
    /// <summary>Writes down <c>replace</c>.</summary>
    /// <param name="AFormFile">The form file.</param>
    procedure ReplacePicture( const AFormFile: string );
    /// <summary>Writes down <c>clear</c>.</summary>
    procedure ClearReplacements;
    /// <summary>Writes down <c>remove</c>.</summary>
    procedure RemovePictures;
    /// <summary>Writes nothing down.</summary>
    /// <returns><see cref="Pictures"/>.</returns>
    function PictureCount: Integer;
    /// <summary>Writes nothing down.</summary>
    /// <returns><see cref="Replacements"/>.</returns>
    function ReplacementCount: Integer;
    /// <summary>Writes nothing down.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ATaken"><see cref="AlphaTaken"/> for Alpha, else 0.</param>
    /// <returns><see cref="AlphaState"/> for Alpha, else <c>vpsNone</c>.</returns>
    function PictureState( const AFormFile: string; out ATaken: TDateTime ): TVisualFormPictureState;
    /// <summary>Writes down <c>chrome</c> and the two values.</summary>
    /// <param name="AToolbar">Whether the toolbar shows.</param>
    /// <param name="AStatusBar">Whether the status bar shows.</param>
    procedure ChromeChanged( const AToolbar, AStatusBar: Boolean );
    /// <summary>Writes down <c>thumb</c> and makes the thumbnail.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="ABox">The box.</param>
    /// <param name="AThumbnail">A red bitmap as large as the box.</param>
    /// <returns>False for a form named None.</returns>
    /// <exception cref="AlphaRaises">For Alpha, when a class is set.</exception>
    function TryThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
    /// <summary>Writes down <c>failed</c> and the reason.</summary>
    /// <param name="AFormFile">The form file.</param>
    /// <param name="AWhy">The reason.</param>
    procedure ThumbnailFailed( const AFormFile, AWhy: string );
    /// <summary>Writes down <c>size</c> and the width.</summary>
    /// <param name="ASize">The size.</param>
    procedure ThumbSizeChanged( const ASize: TSize );
    /// <summary>Writes down <c>gone</c>.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameDestroyed( const AFrame: TObject );
    /// <summary>What was asked since the last call, separated by commas.</summary>
    /// <returns>The requests.</returns>
    function TakeAsked: string;
  end;

  /// <summary>The window's frame.</summary>
  [ TestFixture ]
  TTestVisualFormsFrame = class
  private
    /// <summary>Holds the frame; never shown.</summary>
    FHost: TForm;
    /// <summary>The frame under test, 400 pixels wide: two thumbnails of 160 to a row.</summary>
    FFrame: TVisualFormsFrame;
    /// <summary>The stand-in feature, as an object.</summary>
    FFake: TFakePresenter;
    /// <summary>The same, held as the interface that keeps it alive.</summary>
    FPresenter: IVisualFormsPresenter;
    /// <summary>The name of the chosen form.</summary>
    /// <returns>The name; empty when none is chosen.</returns>
    function Chosen: string;
    /// <summary>Finds a control or component of the frame.</summary>
    /// <typeparam name="T">Its class.</typeparam>
    /// <returns>The first of that class.</returns>
    /// <exception cref="System.SysUtils.EAssertionFailed">The frame has none.</exception>
    function Part<T: TComponent>: T;
    /// <summary>Types into the grid as the keyboard would.</summary>
    /// <param name="AText">The characters.</param>
    procedure TypeText( const AText: string );
    /// <summary>Clicks a menu item.</summary>
    /// <param name="ACaption">How its caption starts.</param>
    procedure ClickItem( const ACaption: string );
    /// <summary>A menu item.</summary>
    /// <param name="ACaption">How its caption starts.</param>
    /// <returns>The item.</returns>
    /// <exception cref="DUnitX.TestFramework.EAssertionFailed">No item has such a caption.</exception>
    function Item( const ACaption: string ): TMenuItem;
  public
    /// <summary>Makes the frame with five forms: Alpha, Beta ( a frame, open ), Delta ( a data module ), Dora, None.
    /// </summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the frame and its host.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the filter box, the kind list and the open box each leave the right forms, and that the chosen
    /// form stays chosen while it is shown.</summary>
    [ Test ]
    procedure Filter_LeavesTheRightForms;
    /// <summary>Proves typed letters choose the form they begin, that a letter added narrows it, and that Escape starts
    /// over.</summary>
    [ Test ]
    procedure Typing_FindsAForm;
    /// <summary>Proves the cells after the last form cannot be chosen, and that narrowing the window to fewer columns
    /// keeps the same form chosen.</summary>
    [ Test ]
    procedure Grid_KeepsToTheForms;
    /// <summary>Proves the menu's items and Enter ask the feature for the chosen form, and nothing when no form is shown.
    /// </summary>
    [ Test ]
    procedure Commands_ActOnTheChosenForm;
    /// <summary>Proves Copy Form and Print Form are offered only for a form with a picture, and Inherit for any chosen
    /// form; that each, and Ctrl+C in the grid, asks the feature for the chosen form; and that Ctrl+C on a form with no
    /// picture asks nothing ( the feature would have nothing to copy ).</summary>
    [ Test ]
    procedure PictureCommands_NeedAPicture;
    /// <summary>Proves the menu's Show Open Forms works the Open only box:  ticked as the box is, and clicking it filters
    /// the list to the open forms and back.</summary>
    [ Test ]
    procedure ShowOpenForms_WorksTheBox;
    /// <summary>Proves the toolbar's buttons and their order, that Open and Capture Form need a chosen form and ask for
    /// it, and that Capture All and Stop follow whether a capture runs.</summary>
    [ Test ]
    procedure Toolbar_FollowsTheChoiceAndTheCapture;
    /// <summary>Proves the status bar says the chosen form's picture state and the thumbnails' size, and follows a new
    /// picture, a zoom, Default Size ( which also keeps the size ) and a size set on the options page; and that the
    /// picture is read once for a choice, never for the cells the grid passes on its way.</summary>
    [ Test ]
    procedure StatusBar_SaysThePictureAndTheSize;
    /// <summary>Proves <c>ShowChrome</c> ( which the feature calls with the settings on attaching ) and the menu's
    /// Toolbar and Status Bar show and hide each, ticked as they show, that each change is kept, and that the status bar
    /// comes back below the grid, up to date.</summary>
    [ Test ]
    procedure Chrome_ShownHiddenAndKept;
    /// <summary>Proves the larger picture:  shown only with Ctrl over a form with a picture, read once while the mouse
    /// stays on that form, hidden as Ctrl is let go, the mouse leaves or a button is pressed, shown without Ctrl when
    /// the options say so and never when they turn it off.</summary>
    [ Test ]
    procedure Preview_WithCtrlOverAPicture;
    /// <summary>Proves the grid's tip names the form under the mouse, its kind, its file and its picture, and changes
    /// as the mouse moves to another form.</summary>
    [ Test ]
    procedure Tip_SaysTheFormUnderTheMouse;
    /// <summary>Proves Replace Picture is offered only for a chosen form while the clipboard holds a picture, Clear
    /// Replacements only while there are any, Remove Visual Forms only while there are pictures, neither of the last two
    /// during Capture All, and that each asks the feature.</summary>
    [ Test ]
    procedure ReplaceClearRemove_OfferedWhenTheyCanAct;
    /// <summary>Proves the Replace Picture box shows the picture itself, never enlarged, with its size and the form's name,
    /// and that OK agrees and Cancel or Escape refuses.</summary>
    [ Test ]
    procedure ReplacementPreview_ShowsThePicture;
    /// <summary>Proves the last row can be reached from a column it does not fill, by key and by wheel: the grid alone
    /// refuses the empty cell and stays where it is.</summary>
    [ Test ]
    procedure LastRow_ReachedFromEveryColumn;
    /// <summary>Proves the window stays scrolled where it was when the list is made again, which happens whenever any file
    /// is opened or closed, though the chosen form is out of view.</summary>
    [ Test ]
    procedure Scrolled_StaysSoWhenListedAgain;
    /// <summary>Proves pictures are read once each, a missing one included, and again only after a change.</summary>
    [ Test ]
    procedure Pictures_ReadOnceEach;
    /// <summary>Proves a picture Windows has no room for is said once and drawn as none, by the loader and under the
    /// mouse:  raised from the timer, it opened an error box, and the repaint after the box read the picture again.  It
    /// is read again when the picture changes, and any other error is not hidden.</summary>
    /// <param name="AKind">0 out of resources, 1 a Windows error, 2 a canvas that cannot be used.</param>
    [ Test ]
    [ NamedTestCase( 'Resources', '0' ) ]
    [ NamedTestCase( 'Windows', '1' ) ]
    [ NamedTestCase( 'Canvas', '2' ) ]
    procedure Pictures_NoRoom_SaidOnce( const AKind: Integer );
    /// <summary>Proves the thumbnails kept have a limit:  after a scroll through many large ones the first is read again,
    /// while the one in view is not.  Before, every one was kept, several hundred MB in a large project.</summary>
    [ Test ]
    procedure Pictures_KeptUpToALimit;
    /// <summary>Proves one tick reads one picture, so a hundred do not hold the IDE up, and that a form scrolled out of
    /// view is not read.</summary>
    [ Test ]
    procedure Pictures_OneATickAndOnlyInView;
    /// <summary>Proves zooming reports the new size, reads the pictures again, and stops at its limit.</summary>
    [ Test ]
    procedure Zoom_ReportsAndReadsAgain;
    /// <summary>Proves a look set from the options page takes effect at once: one row holds every form, the fixed layout
    /// its number whatever the width, a layout alone keeps the thumbnails read, a new size reaches the cells and reads
    /// every thumbnail again ( else old, larger ones would spill into the next cells ), and the next zoom uses the new
    /// step.</summary>
    [ Test ]
    procedure ChangeLook_LayoutSizeAndStep;
    /// <summary>Proves a running capture has the status line and Escape stops it, and that the count comes back when it
    /// ends.</summary>
    [ Test ]
    procedure Capturing_ShownAndStopped;
    /// <summary>Proves the status bar says so when Capture All had nothing to take, that choosing a form brings the count
    /// back, and that nothing is claimed for a project without forms or while a capture runs.</summary>
    [ Test ]
    procedure AllCurrent_SaidUntilAFormIsChosen;
    /// <summary>Proves the status bar says that the record of the pictures cannot be read, until it can: it said that the
    /// project has no forms.</summary>
    [ Test ]
    procedure UnreadableRecord_NotCalledNoForms;
    /// <summary>Proves the feature is told when the window is freed, and not once detached.</summary>
    [ Test ]
    procedure Freed_TellsTheFeature;
    /// <summary>Proves the layouts that can be wider than the window have a sideways scroll bar, the one that fits has none, and
    /// that listing the forms again or resizing leaves the grid scrolled where it was.</summary>
    [ Test ]
    procedure ChangeLook_WideLayoutsScrollSideways;
    /// <summary>Proves choosing a form in view leaves the list where it is, and choosing one out of view brings it in.</summary>
    [ Test ]
    procedure Choose_KeepsTheSidewaysPosition;
  end;

implementation

uses
  Vcl.Buttons, Vcl.ComCtrls, Vcl.Controls, Vcl.ExtCtrls, Vcl.Grids, Vcl.StdCtrls, VisualFormsPicture;

type
  /// <summary>Reaches the key methods.</summary>
  TGridAccess = class( TDrawGrid );

  /// <summary><c>EOutOfResources</c>, freed when it was handled:  the RTL never frees one of its memory exceptions, and
  /// the leak check would charge it to the test.</summary>
  ENoResources = class( EOutOfResources )
  public
    /// <summary>Frees it as <c>TObject</c> does.</summary>
    procedure FreeInstance; override;
  end;

procedure ENoResources.FreeInstance;
begin
  CleanupInstance;
  FreeMem( Pointer( Self ) );
end;

{ TFakePresenter }

constructor TFakePresenter.Create;
begin
  inherited Create;
  FAsked            := TStringList.Create;
end;

destructor TFakePresenter.Destroy;
begin
  FAsked.Free;
  inherited Destroy;
end;

procedure TFakePresenter.OpenForm( const AFormFile: string );
begin
  FAsked.Add( 'open ' + ChangeFileExt( ExtractFileName( AFormFile ), '' ) );
end;

procedure TFakePresenter.CaptureForm( const AFormFile: string );
begin
  FAsked.Add( 'capture ' + ChangeFileExt( ExtractFileName( AFormFile ), '' ) );
end;

procedure TFakePresenter.CaptureAll;
begin
  FAsked.Add( 'all' );
end;

procedure TFakePresenter.StopCapture;
begin
  FAsked.Add( 'stop' );
end;

procedure TFakePresenter.RefreshForms;
begin
  FAsked.Add( 'refresh' );
end;

function TFakePresenter.HasPicture( const AFormFile: string ): Boolean;
begin
  Result            := ChangeFileExt( ExtractFileName( AFormFile ), '' ) <> 'None';
end;

procedure TFakePresenter.CopyPicture( const AFormFile: string );
begin
  FAsked.Add( 'copy ' + ChangeFileExt( ExtractFileName( AFormFile ), '' ) );
end;

procedure TFakePresenter.PrintPicture( const AFormFile: string );
begin
  FAsked.Add( 'print ' + ChangeFileExt( ExtractFileName( AFormFile ), '' ) );
end;

function TFakePresenter.HasClipboardPicture: Boolean;
begin
  Result            := ClipboardPicture;
end;

procedure TFakePresenter.ReplacePicture( const AFormFile: string );
begin
  FAsked.Add( 'replace ' + ChangeFileExt( ExtractFileName( AFormFile ), '' ) );
end;

procedure TFakePresenter.ClearReplacements;
begin
  FAsked.Add( 'clear' );
end;

procedure TFakePresenter.RemovePictures;
begin
  FAsked.Add( 'remove' );
end;

function TFakePresenter.PictureCount: Integer;
begin
  Result            := Pictures;
end;

function TFakePresenter.ReplacementCount: Integer;
begin
  Result            := Replacements;
end;

function TFakePresenter.PictureState( const AFormFile: string; out ATaken: TDateTime ): TVisualFormPictureState;
begin
  Inc( Lookups );
  ATaken            := 0;
  Result            := vpsNone;
  if SameText( ChangeFileExt( ExtractFileName( AFormFile ), '' ), 'Alpha' ) then
  begin
    ATaken          := AlphaTaken;
    Result          := AlphaState;
  end;
end;

procedure TFakePresenter.ChromeChanged( const AToolbar, AStatusBar: Boolean );
begin
  FAsked.Add( Format( 'chrome %s %s', [ BoolToStr( AToolbar, True ), BoolToStr( AStatusBar, True ) ] ) );
end;

procedure TFakePresenter.InheritForm( const AFormFile, AFormName: string );
begin
  if ChangeFileExt( ExtractFileName( AFormFile ), '' ) <> AFormName then
    FAsked.Add( 'inherit with the wrong file ' + AFormFile )
  else
    FAsked.Add( 'inherit ' + AFormName );
end;

function TFakePresenter.TryThumbnail( const AFormFile: string; const ABox: TSize; out AThumbnail: TBitmap ): Boolean;
begin
  AThumbnail        := nil;
  var sName         := ChangeFileExt( ExtractFileName( AFormFile ), '' );
  FAsked.Add( 'thumb ' + sName );
  if ( AlphaRaises <> nil ) and ( sName = 'Alpha' ) then
    raise AlphaRaises.Create( 'no room' );
  Result            := sName <> 'None';
  if not Result then
    Exit;
  AThumbnail        := TBitmap.Create;
  AThumbnail.SetSize( ABox.cx, ABox.cy );
  AThumbnail.Canvas.Brush.Color := clRed;
  AThumbnail.Canvas.FillRect( TRect.Create( 0, 0, ABox.cx, ABox.cy ) );
end;

procedure TFakePresenter.ThumbnailFailed( const AFormFile, AWhy: string );
begin
  FAsked.Add( 'failed ' + ChangeFileExt( ExtractFileName( AFormFile ), '' ) + ' ' + AWhy );
end;

procedure TFakePresenter.ThumbSizeChanged( const ASize: TSize );
begin
  FAsked.Add( 'size ' + ASize.cx.ToString );
end;

procedure TFakePresenter.FrameDestroyed( const AFrame: TObject );
begin
  FAsked.Add( 'gone' );
end;

function TFakePresenter.TakeAsked: string;
begin
  Result            := string.Join( ',', FAsked.ToStringArray );
  FAsked.Clear;
end;

/// <summary>A form of the project.</summary>
/// <param name="AName">Its name.</param>
/// <param name="AKind">What it is.</param>
/// <param name="AOpen">It is open in the IDE.</param>
/// <returns>The form.</returns>
function FormNamed( const AName: string; const AKind: TVisualFormKind = vfkForm; const AOpen: Boolean = False ): TVisualForm;
begin
  Result.FormFile   := 'C:\Project\' + AName + '.dfm';
  Result.FormName   := AName;
  Result.Kind       := AKind;
  Result.IsOpen     := AOpen;
end;

{ TTestVisualFormsFrame }

procedure TTestVisualFormsFrame.Setup;
begin
  FFake             := TFakePresenter.Create;
  FPresenter        := FFake;
  FHost             := TForm.CreateNew( nil );
  FHost.ClientWidth := 400;
  FHost.ClientHeight := 300;
  FFrame            := TVisualFormsFrame.Create( FHost );
  FFrame.Parent     := FHost;
  FFrame.Align      := alClient;
  FHost.HandleNeeded;
  FFrame.HandleNeeded;
  FFrame.Attach( FPresenter, nil, TVisualFormsLook.Make( 160, 100, 20, Ord( vflFitWidth ), 4 ) );
  FFrame.ShowForms( [ FormNamed( 'None' ), FormNamed( 'Delta', vfkDataModule ), FormNamed( 'Alpha' ),
    FormNamed( 'Beta', vfkFrame, True ), FormNamed( 'Dora' ) ] );
end;

procedure TTestVisualFormsFrame.TearDown;
begin
  FreeAndNil( FHost );
  FFrame            := nil;
  FPresenter        := nil;
  FFake             := nil;
end;

function TTestVisualFormsFrame.Chosen: string;
var
  rForm             : TVisualForm;
begin
  if FFrame.TryChosen( rForm ) then
    Result          := rForm.FormName
  else
    Result          := '';
end;

function TTestVisualFormsFrame.Part<T>: T;
begin
  for var iPart := 0 to FFrame.ComponentCount - 1 do
    if FFrame.Components[ iPart ] is T then
      Exit( T( FFrame.Components[ iPart ] ) );
  raise EAssertionFailed.Create( 'The frame has no ' + T.ClassName );
end;

procedure TTestVisualFormsFrame.TypeText( const AText: string );
begin
  for var cKey in AText do
  begin
    var cPressed    := cKey;
    TGridAccess( Part<TDrawGrid> ).KeyPress( cPressed );
  end;
end;

function TTestVisualFormsFrame.Item( const ACaption: string ): TMenuItem;
begin
  for var oItem in Part<TPopupMenu>.Items do
    if oItem.Caption.StartsWith( ACaption ) then
      Exit( oItem );
  raise EAssertionFailed.Create( 'No menu item ' + ACaption );
end;

procedure TTestVisualFormsFrame.PictureCommands_NeedAPicture;
begin
  var oMenu         := Part<TPopupMenu>;
  // First with nothing chosen, so that each item is seen to be turned off and then on again by the menu
  Part<TEdit>.Text  := 'nothing has this name';
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Copy Form' ).Enabled, 'Copy, no form' );
  Assert.IsFalse( Item( 'Print Form' ).Enabled, 'Print, no form' );
  Assert.IsFalse( Item( 'Inherit from this Form' ).Enabled, 'Inherit, no form' );
  Part<TEdit>.Text  := '';
  TypeText( 'be' );
  FFake.TakeAsked;
  oMenu.OnPopup( oMenu );
  Assert.IsTrue( Item( 'Copy Form' ).Enabled, 'Copy, with a picture' );
  Assert.IsTrue( Item( 'Print Form' ).Enabled, 'Print, with a picture' );
  Assert.IsTrue( Item( 'Inherit from this Form' ).Enabled, 'Inherit' );
  ClickItem( 'Copy Form' );
  ClickItem( 'Print Form' );
  ClickItem( 'Inherit from this Form' );
  Assert.AreEqual( 'copy Beta,print Beta,inherit Beta', FFake.TakeAsked );
  var iKey: Word    := Ord( 'C' );
  TGridAccess( Part<TDrawGrid> ).KeyDown( iKey, [ ssCtrl ] );
  Assert.AreEqual( 'copy Beta', FFake.TakeAsked, 'Ctrl+C' );
  Assert.AreEqual<Word>( 0, iKey, 'Used' );

  Part<TEdit>.Text  := 'none';
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Copy Form' ).Enabled, 'Copy, without a picture' );
  Assert.IsFalse( Item( 'Print Form' ).Enabled, 'Print, without a picture' );
  Assert.IsTrue( Item( 'Inherit from this Form' ).Enabled, 'Inherit needs no picture' );
  iKey              := Ord( 'C' );
  TGridAccess( Part<TDrawGrid> ).KeyDown( iKey, [ ssCtrl ] );
  Assert.AreEqual( '', FFake.TakeAsked, 'Ctrl+C without a picture asks nothing' );
end;

procedure TTestVisualFormsFrame.ReplaceClearRemove_OfferedWhenTheyCanAct;
begin
  var oMenu         := Part<TPopupMenu>;
  TypeText( 'be' );
  FFake.TakeAsked;
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Replace Picture' ).Enabled, 'Replace, nothing on the clipboard' );
  Assert.IsFalse( Item( 'Clear Replacements' ).Enabled, 'Clear, none' );
  Assert.IsFalse( Item( 'Remove Visual Forms' ).Enabled, 'Remove, no pictures' );

  FFake.ClipboardPicture := True;
  FFake.Pictures    := 4;
  FFake.Replacements := 1;
  oMenu.OnPopup( oMenu );
  Assert.IsTrue( Item( 'Replace Picture' ).Enabled, 'Replace' );
  Assert.IsTrue( Item( 'Clear Replacements' ).Enabled, 'Clear' );
  Assert.IsTrue( Item( 'Remove Visual Forms' ).Enabled, 'Remove' );
  ClickItem( 'Replace Picture' );
  ClickItem( 'Clear Replacements' );
  ClickItem( 'Remove Visual Forms' );
  Assert.AreEqual( 'replace Beta,clear,remove', FFake.TakeAsked );

  // Each by its own count
  FFake.Replacements := 0;
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Clear Replacements' ).Enabled, 'Clear, pictures but no replacement' );
  Assert.IsTrue( Item( 'Remove Visual Forms' ).Enabled, 'Remove, pictures' );
  FFake.Replacements := 1;

  FFrame.ShowCapturing( 3 );
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Clear Replacements' ).Enabled, 'Clear, during Capture All' );
  Assert.IsFalse( Item( 'Remove Visual Forms' ).Enabled, 'Remove, during Capture All' );
  Assert.IsFalse( Item( 'Capture Form' ).Enabled, 'Capture Form, during Capture All' );
  Assert.IsFalse( Item( 'Capture All' ).Enabled, 'Capture All, during Capture All' );
  FFrame.ShowCapturing( 0 );
  oMenu.OnPopup( oMenu );
  Assert.IsTrue( Item( 'Capture Form' ).Enabled, 'Capture Form' );
  Assert.IsTrue( Item( 'Capture All' ).Enabled, 'Capture All' );

  Part<TEdit>.Text  := 'nothing has this name';
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Replace Picture' ).Enabled, 'Replace, no form chosen' );
  Assert.IsTrue( Item( 'Remove Visual Forms' ).Enabled, 'Remove needs no chosen form' );
end;

procedure TTestVisualFormsFrame.ReplacementPreview_ShowsThePicture;
begin
  var oPicture      := TBitmap.Create;
  try
    oPicture.SetSize( 30, 20 );
    var oBox        := NewReplacementPreview( nil, 'frmMain', oPicture );
    try
      var oImage    : TImage := nil;
      var oOk       : TBitBtn := nil;
      var oCancel   : TBitBtn := nil;
      var oWhat     : TLabel := nil;
      for var iPart := 0 to oBox.ComponentCount - 1 do
        if oBox.Components[ iPart ] is TImage then
          oImage    := TImage( oBox.Components[ iPart ] )
        else if oBox.Components[ iPart ] is TLabel then
          oWhat     := TLabel( oBox.Components[ iPart ] )
        else if ( oBox.Components[ iPart ] is TBitBtn ) and ( TBitBtn( oBox.Components[ iPart ] ).Caption = 'OK' ) then
          oOk       := TBitBtn( oBox.Components[ iPart ] )
        else if oBox.Components[ iPart ] is TBitBtn then
          oCancel   := TBitBtn( oBox.Components[ iPart ] );
      Assert.IsNotNull( oImage, 'A picture' );
      Assert.AreEqual( 30, oImage.Picture.Width, 'The picture itself' );
      Assert.AreEqual( 20, oImage.Picture.Height );
      Assert.IsFalse( oImage.Stretch, 'Never enlarged' );
      Assert.IsTrue( oImage.Proportional, 'Shrunk, keeping its shape, when larger than the box' );
      Assert.IsNotNull( oWhat, 'What happens' );
      Assert.Contains( oWhat.Caption, 'frmMain', 'The form' );
      Assert.Contains( oWhat.Caption, '30 x 20', 'The size' );
      Assert.IsNotNull( oOk, 'OK' );
      Assert.IsNotNull( oCancel, 'Cancel' );
      // The buttons are aligned only once their panel has a window
      oOk.Parent.HandleNeeded;
      oOk.Parent.Realign;
      Assert.IsTrue( oOk.Left < oCancel.Left, 'OK stands before Cancel' );
      Assert.IsTrue( oOk.TabOrder < oCancel.TabOrder, 'OK has the focus first' );
      Assert.AreEqual<Integer>( mrOk, oOk.ModalResult );
      Assert.IsTrue( oOk.Default, 'Enter agrees' );
      Assert.AreEqual<Integer>( mrCancel, oCancel.ModalResult );
      Assert.IsTrue( oCancel.Cancel, 'Escape refuses' );
    finally
      oBox.Free;
    end;
  finally
    oPicture.Free;
  end;
end;

procedure TTestVisualFormsFrame.Toolbar_FollowsTheChoiceAndTheCapture;
begin
  var oBar          := Part<TToolBar>;
  var aCaptions     := TArray<string>( nil );
  var oButtons      := TDictionary<string, TToolButton>.Create;
  try
    for var iButton := 0 to oBar.ButtonCount - 1 do
      if oBar.Buttons[ iButton ].Style <> tbsSeparator then
      begin
        aCaptions   := aCaptions + [ oBar.Buttons[ iButton ].Caption ];
        oButtons.Add( oBar.Buttons[ iButton ].Caption, oBar.Buttons[ iButton ] );
      end;
    Assert.AreEqual( 'Open,Capture Form,Capture All,Stop,Smaller,Larger,Default Size,Refresh',
      string.Join( ',', aCaptions ), 'The buttons, left to right' );

    Part<TEdit>.Text := 'nothing has this name';
    Assert.IsFalse( oButtons[ 'Open' ].Enabled, 'Open, no form chosen' );
    Assert.IsFalse( oButtons[ 'Capture Form' ].Enabled, 'Capture Form, no form chosen' );
    Part<TEdit>.Text := '';
    TypeText( 'al' );
    FFake.TakeAsked;
    Assert.IsTrue( oButtons[ 'Open' ].Enabled, 'Open' );
    Assert.IsTrue( oButtons[ 'Capture Form' ].Enabled, 'Capture Form' );
    oButtons[ 'Open' ].Click;
    oButtons[ 'Capture Form' ].Click;
    Assert.AreEqual( 'open Alpha,capture Alpha', FFake.TakeAsked );

    Assert.IsTrue( oButtons[ 'Capture All' ].Enabled, 'Capture All, nothing running' );
    Assert.IsFalse( oButtons[ 'Stop' ].Enabled, 'Stop, nothing running' );
    FFrame.ShowCapturing( 3 );
    Assert.IsFalse( oButtons[ 'Capture All' ].Enabled, 'Capture All, running' );
    Assert.IsFalse( oButtons[ 'Capture Form' ].Enabled, 'Capture Form, running' );
    Assert.IsTrue( oButtons[ 'Open' ].Enabled, 'Open, running: the feature says why it does not' );
    Assert.IsTrue( oButtons[ 'Stop' ].Enabled, 'Stop, running' );
    oButtons[ 'Stop' ].Click;
    FFrame.ShowCapturing( 0 );
    Assert.IsTrue( oButtons[ 'Capture All' ].Enabled, 'Capture All, done' );
    Assert.IsFalse( oButtons[ 'Stop' ].Enabled, 'Stop, done' );
    Assert.IsTrue( oButtons[ 'Capture Form' ].Enabled, 'Capture Form, done' );
    oButtons[ 'Capture All' ].Click;
    oButtons[ 'Refresh' ].Click;
    Assert.AreEqual( 'stop,all,refresh', FFake.TakeAsked );
  finally
    oButtons.Free;
  end;
end;

procedure TTestVisualFormsFrame.StatusBar_SaysThePictureAndTheSize;
begin
  var oStatus       := Part<TStatusBar>;
  FFake.AlphaState  := vpsCurrent;
  FFake.AlphaTaken  := EncodeDate( 2026, 12, 21 ) + EncodeTime( 15, 36, 0, 0 );
  TypeText( 'be' );
  Assert.AreEqual( 'No picture yet', oStatus.Panels[ 1 ].Text, 'Beta has none' );
  var iHome         : Word := VK_HOME;
  TGridAccess( Part<TDrawGrid> ).KeyDown( iHome, [] );
  Assert.AreEqual( 'Alpha', Chosen, 'Home' );
  Assert.AreEqual( PictureStateText( vpsCurrent, FFake.AlphaTaken ), oStatus.Panels[ 1 ].Text, 'Alpha''s picture' );
  Assert.AreEqual( '160 x 100', oStatus.Panels[ 2 ].Text, 'The size' );

  FFake.AlphaState  := vpsReplacement;
  var rAlpha        : TVisualForm;
  Assert.IsTrue( FFrame.TryChosen( rAlpha ), 'Alpha chosen' );
  FFrame.PictureChanged( rAlpha.FormFile );
  Assert.AreEqual( PictureStateText( vpsReplacement, FFake.AlphaTaken ), oStatus.Panels[ 1 ].Text, 'A new picture' );

  FFake.TakeAsked;
  ClickItem( 'Larger' );
  Assert.AreEqual( '192 x 120', oStatus.Panels[ 2 ].Text, 'Larger' );
  ClickItem( 'Default Size' );
  Assert.AreEqual( '160 x 100', oStatus.Panels[ 2 ].Text, 'Default Size' );
  Assert.AreEqual( 'size 192,size 160', FFake.TakeAsked, 'Each size kept' );
  ClickItem( 'Default Size' );
  Assert.AreEqual( '', FFake.TakeAsked, 'Already the default:  nothing to keep' );

  FFrame.ChangeLook( TVisualFormsLook.Make( 200, 120, 20, Ord( vflFitWidth ), 4 ) );
  Assert.AreEqual( '200 x 120', oStatus.Panels[ 2 ].Text, 'A size from the options page' );

  FFake.Lookups     := 0;
  FFrame.ShowForms( [ FormNamed( 'Alpha' ), FormNamed( 'Beta' ), FormNamed( 'Gamma' ), FormNamed( 'Delta' ),
    FormNamed( 'Eta' ), FormNamed( 'Zeta' ) ] );
  Assert.AreEqual( 1, FFake.Lookups, 'Listed again:  one look, at the form chosen' );

  Part<TEdit>.Text  := 'nothing has this name';
  Assert.AreEqual( '', oStatus.Panels[ 1 ].Text, 'No form chosen' );
end;

function CellCentre( const AGrid: TDrawGrid; const AIndex: Integer ): TPoint;
begin
  Result            := AGrid.CellRect( AIndex mod AGrid.ColCount, AIndex div AGrid.ColCount ).CenterPoint;
end;

procedure TTestVisualFormsFrame.Preview_WithCtrlOverAPicture;
begin
  // Both in view:  CellRect is empty for a cell scrolled out of it
  FFrame.ShowForms( [ FormNamed( 'Alpha' ), FormNamed( 'None' ) ] );
  var oGrid         := Part<TDrawGrid>;
  var rAlpha        := CellCentre( oGrid, 0 );
  FFake.TakeAsked;
  TGridAccess( oGrid ).MouseMove( [ ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'Without Ctrl' );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( 'C:\Project\Alpha.dfm', FFrame.PreviewFormFile, 'With Ctrl' );
  Assert.IsTrue( FFrame.PreviewWindowShown, 'Its window shown' );
  Assert.AreEqual( '', oGrid.Hint, 'No tip over it' );
  Assert.AreEqual( 'thumb Alpha', FFake.TakeAsked, 'The picture read' );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X + 1, rAlpha.Y );
  Assert.AreEqual( '', FFake.TakeAsked, 'Still on that form:  not read again' );

  var iKey          : Word := VK_CONTROL;
  TGridAccess( oGrid ).KeyUp( iKey, [ ] );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'Ctrl let go' );
  Assert.IsFalse( FFrame.PreviewWindowShown, 'Its window hidden' );

  // None has no picture:  the fake gives none
  var rNone         := CellCentre( oGrid, 1 );
  Assert.IsFalse( oGrid.CellRect( 1 mod oGrid.ColCount, 1 div oGrid.ColCount ).IsEmpty, 'None in view' );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rNone.X, rNone.Y );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'No picture' );
  FFake.TakeAsked;
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rNone.X + 1, rNone.Y );
  Assert.AreEqual( '', FFake.TakeAsked, 'No picture:  not read again at every move' );

  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X, rAlpha.Y );
  oGrid.OnMouseLeave( oGrid );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'The mouse left' );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X, rAlpha.Y );
  oGrid.OnMouseDown( oGrid, mbLeft, [ ssCtrl ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'A button pressed' );

  FFrame.SetPreview( True, False );
  TGridAccess( oGrid ).MouseMove( [ ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( 'C:\Project\Alpha.dfm', FFrame.PreviewFormFile, 'Without Ctrl, as the options say' );
  // The test's process is not the one in front, nor is the mouse over the grid:  the watch takes it down
  FFrame.CheckPreview;
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'Nothing keeps it up:  hidden' );
  Assert.IsFalse( FFrame.PreviewWindowShown, 'Its window hidden by the watch' );
  TGridAccess( oGrid ).MouseMove( [ ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( 'C:\Project\Alpha.dfm', FFrame.PreviewFormFile, 'Shown again' );
  FFrame.ChangeLook( TVisualFormsLook.Make( 200, 120, 20, Ord( vflFitWidth ), 4 ) );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'The cells moved:  hidden' );
  TGridAccess( oGrid ).MouseMove( [ ], rAlpha.X, rAlpha.Y );
  FFrame.SetPreview( False, True );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'Turned off:  hidden at once' );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'Turned off:  never shown' );
end;

procedure TTestVisualFormsFrame.Tip_SaysTheFormUnderTheMouse;
begin
  var oGrid         := Part<TDrawGrid>;
  var rAlpha        := CellCentre( oGrid, 0 );
  TGridAccess( oGrid ).MouseMove( [ ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( 'Alpha, Form' + sLineBreak + 'C:\Project\Alpha.dfm' + sLineBreak + 'No picture yet', oGrid.Hint );
  Assert.IsTrue( oGrid.ShowHint, 'Tips shown' );
  // Delta is the third, a data module
  var rDelta        := CellCentre( oGrid, 2 );
  TGridAccess( oGrid ).MouseMove( [ ], rDelta.X, rDelta.Y );
  Assert.StartsWith( 'Delta, Data module', oGrid.Hint );
end;

procedure TTestVisualFormsFrame.Chrome_ShownHiddenAndKept;
begin
  var oBar          := Part<TToolBar>;
  var oStatus       := Part<TStatusBar>;
  var oMenu         := Part<TPopupMenu>;
  FFrame.ShowChrome( False, True );
  Assert.IsFalse( oBar.Visible, 'The setting hides the toolbar' );
  Assert.IsTrue( oStatus.Visible, 'and shows the status bar' );
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Toolbar' ).Checked, 'Toolbar, hidden' );
  Assert.IsTrue( Item( 'Status Bar' ).Checked, 'Status Bar, shown' );

  FFake.TakeAsked;
  ClickItem( 'Toolbar' );
  Assert.IsTrue( oBar.Visible, 'Shown again' );
  ClickItem( 'Status Bar' );
  Assert.IsFalse( oStatus.Visible, 'Hidden' );
  Assert.AreEqual( 'chrome True True,chrome True False', FFake.TakeAsked, 'Each change kept' );
  oMenu.OnPopup( oMenu );
  Assert.IsTrue( Item( 'Toolbar' ).Checked, 'Toolbar, shown' );
  Assert.IsFalse( Item( 'Status Bar' ).Checked, 'Status Bar, hidden' );

  FFake.AlphaState  := vpsOutOfDate;
  ClickItem( 'Status Bar' );
  var oGrid         := Part<TDrawGrid>;
  Assert.IsTrue( oStatus.Top >= oGrid.Top + oGrid.Height, 'Shown again below the grid' );
  Assert.Contains( oStatus.Panels[ 1 ].Text, 'out of date', 'Up to date when shown again' );
end;

procedure TTestVisualFormsFrame.ShowOpenForms_WorksTheBox;
begin
  var oMenu         := Part<TPopupMenu>;
  var oBox          := Part<TCheckBox>;
  // The box ticked by hand first, so the item's tick is seen to follow it both ways
  oBox.Checked      := True;
  oMenu.OnPopup( oMenu );
  Assert.IsTrue( Item( 'Show Open Forms' ).Checked, 'As the box, ticked' );
  Assert.AreEqual( 1, Length( FFrame.Shown ), 'Only the open form' );
  Assert.AreEqual( 'Beta', FFrame.Shown[ 0 ].FormName );
  ClickItem( 'Show Open Forms' );
  Assert.IsFalse( oBox.Checked, 'The item unticks the box' );
  Assert.AreEqual( 5, Length( FFrame.Shown ), 'Every form again' );
  oMenu.OnPopup( oMenu );
  Assert.IsFalse( Item( 'Show Open Forms' ).Checked, 'As the box, unticked' );
  ClickItem( 'Show Open Forms' );
  Assert.IsTrue( oBox.Checked, 'The item ticks the box' );
  Assert.AreEqual( 1, Length( FFrame.Shown ), 'Only the open form again' );
end;

procedure TTestVisualFormsFrame.ClickItem( const ACaption: string );
begin
  for var oItem in Part<TPopupMenu>.Items do
    if oItem.Caption.StartsWith( ACaption ) then
    begin
      oItem.Click;
      Exit;
    end;
  Assert.Fail( 'No menu item ' + ACaption );
end;

procedure TTestVisualFormsFrame.Filter_LeavesTheRightForms;

  function Names: string;
  begin
    Result          := '';
    for var rForm in FFrame.Shown do
      Result        := Result + rForm.FormName + ' ';
    Result          := Result.Trim;
  end;

begin
  Assert.AreEqual( 'Alpha Beta Delta Dora None', Names );
  Assert.AreEqual( 'Alpha', Chosen, 'The first to begin with' );
  TypeText( 'do' );
  var oEdit         := Part<TEdit>;
  oEdit.Text        := ' D ';
  Assert.AreEqual( 'Delta Dora', Names );
  Assert.AreEqual( 'Dora', Chosen, 'Still shown, still chosen' );
  oEdit.Text        := 'alp';
  Assert.AreEqual( 'Alpha', Chosen, 'The chosen one is gone: the first' );
  oEdit.Text        := '';
  var oKind         := Part<TComboBox>;
  for var rCase in [ 'Forms=Alpha Dora None', 'Frames=Beta', 'Data modules=Delta' ] do
  begin
    var aPair       := rCase.Split( [ '=' ] );
    oKind.ItemIndex := oKind.Items.IndexOf( aPair[ 0 ] );
    oKind.OnChange( oKind );
    Assert.AreEqual( aPair[ 1 ], Names, aPair[ 0 ] );
  end;
  oKind.ItemIndex   := 0;
  oKind.OnChange( oKind );
  Part<TCheckBox>.Checked := True;
  Assert.AreEqual( 'Beta', Names, 'Open only' );
  Assert.AreEqual( '1 of 5 forms', Part<TStatusBar>.Panels[ 0 ].Text );
  oEdit.Text        := 'nothing has this name';
  Assert.AreEqual( '', Chosen, 'None shown, none chosen' );
end;

procedure TTestVisualFormsFrame.Typing_FindsAForm;
begin
  TypeText( 'd' );
  Assert.AreEqual( 'Delta', Chosen );
  TypeText( 'O' );
  Assert.AreEqual( 'Dora', Chosen );
  TypeText( #27 + 'b' );
  Assert.AreEqual( 'Beta', Chosen, 'Escape started over' );
  TypeText( 'x' );
  Assert.AreEqual( 'Beta', Chosen, 'Nothing starts so: the choice stays' );
end;

procedure TTestVisualFormsFrame.Grid_KeepsToTheForms;
begin
  var oGrid         := Part<TDrawGrid>;
  Assert.AreEqual( 2, oGrid.ColCount );
  Assert.AreEqual( 3, oGrid.RowCount );
  TypeText( 'n' );
  Assert.AreEqual( 'None', Chosen );
  oGrid.Col         := 1;
  Assert.AreEqual( 'None', Chosen, 'The cell after the last form is refused' );
  TypeText( #27 + 'do' );
  FHost.ClientWidth := 250;
  Assert.AreEqual( 1, oGrid.ColCount, 'Narrower' );
  Assert.AreEqual( 5, oGrid.RowCount );
  Assert.AreEqual( 'Dora', Chosen, 'The same form' );
  FHost.ClientWidth := 900;
  Assert.AreEqual( 4, oGrid.ColCount, 'Wider' );
  Assert.AreEqual( 'Dora', Chosen, 'Still the same' );
end;

procedure TTestVisualFormsFrame.Commands_ActOnTheChosenForm;
begin
  TypeText( 'be' );
  FFake.TakeAsked;
  var iKey: Word    := VK_RETURN;
  TGridAccess( Part<TDrawGrid> ).KeyDown( iKey, [ ] );
  Assert.AreEqual( 'open Beta', FFake.TakeAsked );
  Assert.AreEqual<Word>( 0, iKey, 'Used' );
  ClickItem( 'Open' );
  ClickItem( 'Capture Form' );
  ClickItem( 'Capture All' );
  ClickItem( 'Refresh' );
  Assert.AreEqual( 'open Beta,capture Beta,all,refresh', FFake.TakeAsked );
  Part<TEdit>.Text  := 'nothing has this name';
  ClickItem( 'Open' );
  ClickItem( 'Capture Form' );
  Assert.AreEqual( '', FFake.TakeAsked, 'No form, no request' );
end;

procedure TTestVisualFormsFrame.LastRow_ReachedFromEveryColumn;
begin
  var oGrid         := Part<TDrawGrid>;
  TypeText( 'do' );
  Assert.AreEqual( 1, oGrid.Col, 'Dora is in the second column, above an empty cell' );
  var iKey: Word    := VK_DOWN;
  TGridAccess( oGrid ).KeyDown( iKey, [ ] );
  Assert.AreEqual( 'None', Chosen, 'Down' );
  TypeText( #27 + 'be' );
  iKey              := VK_NEXT;
  FHost.ClientHeight := 700;
  TGridAccess( oGrid ).KeyDown( iKey, [ ] );
  Assert.AreEqual( 'None', Chosen, 'Page Down' );
  TypeText( #27 + 'do' );
  var bHandled      := False;
  oGrid.OnMouseWheelDown( oGrid, [ ], TPoint.Zero, bHandled );
  Assert.IsTrue( bHandled );
  Assert.AreEqual( 'None', Chosen, 'Wheel' );
  TypeText( #27 + 'be' );
  bHandled          := False;
  oGrid.OnMouseWheelDown( oGrid, [ ], TPoint.Zero, bHandled );
  Assert.IsFalse( bHandled, 'With a form below, the grid''s own move' );
  iKey              := VK_END;
  TGridAccess( oGrid ).KeyDown( iKey, [ ssCtrl ] );
  Assert.AreEqual( 'None', Chosen, 'Ctrl+End' );
end;

procedure TTestVisualFormsFrame.Scrolled_StaysSoWhenListedAgain;
var
  aForms            : TArray<TVisualForm>;
begin
  for var iForm := 10 to 49 do
    aForms          := aForms + [ FormNamed( 'Form' + iForm.ToString ) ];
  FFrame.ShowForms( aForms );
  var oGrid         := Part<TDrawGrid>;
  Assert.AreEqual( 'Form10', Chosen );
  oGrid.TopRow      := 9;
  Assert.AreEqual( 9, oGrid.TopRow, 'Scrolled, the chosen form out of view' );
  aForms[ 0 ].IsOpen := True;
  FFrame.ShowForms( aForms );
  Assert.AreEqual( 9, oGrid.TopRow );
  Assert.AreEqual( 'Form10', Chosen );
  FHost.ClientWidth := 250;
  Assert.AreEqual( 1, oGrid.ColCount );
  Assert.AreEqual( 0, oGrid.TopRow, 'With other forms to a row, to the chosen one' );
  oGrid.TopRow      := 20;
  FFrame.ShowForms( Copy( aForms, 0, 4 ) );
  Assert.IsTrue( oGrid.TopRow < oGrid.RowCount, 'Fewer rows than were scrolled past' );
end;

procedure TTestVisualFormsFrame.Pictures_OneATickAndOnlyInView;
var
  aForms            : TArray<TVisualForm>;
begin
  for var iForm := 10 to 49 do
    aForms          := aForms + [ FormNamed( 'Form' + iForm.ToString ) ];
  FFrame.ShowForms( aForms );
  var oGrid         := Part<TDrawGrid>;
  var oTimer        := Part<TTimer>;
  for var iCol := 0 to 1 do
    oGrid.OnDrawCell( oGrid, iCol, 0, TRect.Create( 0, 0, 176, 140 ), [ ] );
  FFake.TakeAsked;
  oTimer.OnTimer( oTimer );
  Assert.AreEqual( 'thumb Form11', FFake.TakeAsked, 'One, the last drawn' );
  oGrid.TopRow      := 9;
  oTimer.OnTimer( oTimer );
  Assert.AreEqual( '', FFake.TakeAsked, 'Scrolled away' );
  Assert.IsFalse( oTimer.Enabled, 'Nothing left to read' );
end;

procedure TTestVisualFormsFrame.Pictures_ReadOnceEach;

  // Draws every form's cell as a repaint would, then lets the timer run until it stops
  function DrawAndLoad: string;
  begin
    var oGrid       := Part<TDrawGrid>;
    for var iForm := 0 to High( FFrame.Shown ) do
      oGrid.OnDrawCell( oGrid, iForm mod oGrid.ColCount, iForm div oGrid.ColCount, TRect.Create( 0, 0, 176, 140 ), [ ] );
    var oTimer      := Part<TTimer>;
    while oTimer.Enabled do
      oTimer.OnTimer( oTimer );
    var aAsked      := FFake.TakeAsked.Split( [ ',' ], TStringSplitOptions.ExcludeEmpty );
    TArray.Sort<string>( aAsked );
    Result          := string.Join( ',', aAsked );
  end;

begin
  FHost.ClientHeight := 600;
  FFake.TakeAsked;
  Assert.AreEqual( 'thumb Alpha,thumb Beta,thumb Delta,thumb Dora,thumb None', DrawAndLoad );
  Assert.AreEqual( '', DrawAndLoad, 'Kept, the missing one too' );
  FFrame.PictureChanged( 'c:\project\BETA.dfm' );
  Assert.AreEqual( 'thumb Beta', DrawAndLoad, 'Only the one that changed' );
  var oWindow       := DrawnPicture( FFrame );
  try
    var oGrid       := Part<TDrawGrid>;
    Assert.AreEqual<TColor>( clRed, oWindow.Canvas.Pixels[ oGrid.Left + 88, oGrid.Top + 58 ], 'The thumbnail is drawn' );
  finally
    oWindow.Free;
  end;
end;

procedure TTestVisualFormsFrame.Pictures_NoRoom_SaidOnce( const AKind: Integer );
const
  cKinds            : array[ 0..2 ] of ExceptClass = ( ENoResources, EOSError, EInvalidGraphicOperation );

  // Draws Alpha's cell as a repaint would, then lets the timer run until it stops
  function DrawAndLoad: string;
  begin
    var oGrid       := Part<TDrawGrid>;
    oGrid.OnDrawCell( oGrid, 0, 0, TRect.Create( 0, 0, 176, 140 ), [ ] );
    var oTimer      := Part<TTimer>;
    while oTimer.Enabled do
      oTimer.OnTimer( oTimer );
    Result          := FFake.TakeAsked;
  end;

begin
  FFrame.ShowForms( [ FormNamed( 'Alpha' ), FormNamed( 'Beta' ) ] );
  FFake.TakeAsked;
  FFake.AlphaRaises := cKinds[ AKind ];
  Assert.AreEqual( 'thumb Alpha,failed Alpha no room', DrawAndLoad, 'Said' );
  Assert.AreEqual( '', DrawAndLoad, 'Not read again at the next repaint' );
  FFrame.Zoom( True );
  FFake.TakeAsked;
  Assert.AreEqual( 'thumb Alpha', DrawAndLoad, 'Read at the new size, and not said again' );

  var oGrid         := Part<TDrawGrid>;
  var rAlpha        := CellCentre( oGrid, 0 );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X, rAlpha.Y );
  Assert.AreEqual( 'thumb Alpha', FFake.TakeAsked, 'Tried once under the mouse' );
  Assert.AreEqual( '', FFrame.PreviewFormFile, 'Nothing larger shown' );
  TGridAccess( oGrid ).MouseMove( [ ssCtrl ], rAlpha.X + 1, rAlpha.Y );
  Assert.AreEqual( '', FFake.TakeAsked, 'Not at every move' );

  FFrame.PictureChanged( 'C:\Project\ALPHA.dfm' );
  FFake.TakeAsked;
  Assert.AreEqual( 'thumb Alpha,failed Alpha no room', DrawAndLoad, 'Another picture:  said again' );
  FFrame.PictureChanged( 'C:\Project\Alpha.dfm' );
  FFake.AlphaRaises := EProgrammerNotFound;
  Assert.WillRaise(
    procedure
    begin
      oGrid.OnDrawCell( oGrid, 0, 0, TRect.Create( 0, 0, 176, 140 ), [ ] );
      Part<TTimer>.OnTimer( nil );
    end, EProgrammerNotFound, 'A fault of ours is not hidden' );
end;

procedure TTestVisualFormsFrame.Pictures_KeptUpToALimit;
var
  aForms            : TArray<TVisualForm>;

  // Scrolls to a form, draws it and lets the timer run until it stops
  function LookAt( const AIndex: Integer ): string;
  begin
    var oGrid       := Part<TDrawGrid>;
    oGrid.TopRow    := AIndex div oGrid.ColCount;
    oGrid.OnDrawCell( oGrid, AIndex mod oGrid.ColCount, AIndex div oGrid.ColCount, TRect.Create( 0, 0, 816, 840 ), [ ] );
    var oTimer      := Part<TTimer>;
    while oTimer.Enabled do
      oTimer.OnTimer( oTimer );
    Result          := FFake.TakeAsked;
  end;

begin
  for var iForm := 100 to 159 do
    aForms          := aForms + [ FormNamed( 'Form' + iForm.ToString ) ];
  FFrame.ChangeLook( TVisualFormsLook.Make( cMaxThumbWidth, cMaxThumbHeight, 20, Ord( vflFitWidth ), 4 ) );
  FFrame.ShowForms( aForms );
  FFake.TakeAsked;
  Assert.AreEqual( 'thumb Form100', LookAt( 0 ) );
  Assert.AreEqual( 'thumb Form101', LookAt( 1 ) );
  Assert.AreEqual( '', LookAt( 0 ), 'A few are kept' );
  for var iForm := 2 to 49 do
    LookAt( iForm );
  Assert.AreEqual( '', LookAt( 49 ), 'The one in view is kept' );
  Assert.AreEqual( 'thumb Form100', LookAt( 0 ), 'One long out of view is read again' );
end;

procedure TTestVisualFormsFrame.Zoom_ReportsAndReadsAgain;
begin
  var oGrid         := Part<TDrawGrid>;
  FFrame.Zoom( True );
  Assert.AreEqual( 'size 192', FFake.TakeAsked );
  Assert.AreEqual( 208, oGrid.DefaultColWidth );
  for var iStep := 1 to 50 do
    FFrame.Zoom( True );
  Assert.IsTrue( FFake.TakeAsked.EndsWith( 'size ' + cMaxThumbWidth.ToString ), 'Up to the limit' );
  FFrame.Zoom( True );
  Assert.AreEqual( '', FFake.TakeAsked, 'No further' );
end;

procedure TTestVisualFormsFrame.ChangeLook_LayoutSizeAndStep;

  // Draws every form's cell as a repaint would, then lets the timer read what is wanted; the forms read, by name
  function DrawAndLoad: string;
  begin
    var oDrawn      := Part<TDrawGrid>;
    for var iForm := 0 to High( FFrame.Shown ) do
      oDrawn.OnDrawCell( oDrawn, iForm mod oDrawn.ColCount, iForm div oDrawn.ColCount, TRect.Create( 0, 0, 176, 140 ),
        [ ] );
    var oTimer      := Part<TTimer>;
    while oTimer.Enabled do
      oTimer.OnTimer( oTimer );
    var aAsked      := FFake.TakeAsked.Split( [ ',' ], TStringSplitOptions.ExcludeEmpty );
    TArray.Sort<string>( aAsked );
    Result          := string.Join( ',', aAsked );
  end;

begin
  var oGrid         := Part<TDrawGrid>;
  FHost.ClientHeight := 600;
  FFake.TakeAsked;
  Assert.AreEqual( 'thumb Alpha,thumb Beta,thumb Delta,thumb Dora,thumb None', DrawAndLoad, 'Read first' );
  Assert.AreEqual( 2, oGrid.ColCount, 'Fit to the width first' );
  FFrame.ChangeLook( TVisualFormsLook.Make( 160, 100, 20, Ord( vflOneRow ), 4 ) );
  Assert.AreEqual( 5, oGrid.ColCount, 'One row: every form' );
  Assert.AreEqual( 1, oGrid.RowCount, 'One row' );
  FFrame.ChangeLook( TVisualFormsLook.Make( 160, 100, 20, Ord( vflPerRow ), 3 ) );
  Assert.AreEqual( 3, oGrid.ColCount, 'Three to a row' );
  Assert.AreEqual( 2, oGrid.RowCount, 'Five forms in two rows' );
  FHost.ClientWidth := 250;
  Assert.AreEqual( 3, oGrid.ColCount, 'Still three, however narrow' );
  Assert.AreEqual( '', DrawAndLoad, 'A layout alone keeps the thumbnails' );
  FFrame.ChangeLook( TVisualFormsLook.Make( 100, 60, 50, Ord( vflFitWidth ), 4 ) );
  Assert.AreEqual( 116, oGrid.DefaultColWidth, 'The new width' );
  Assert.AreEqual( 'thumb Alpha,thumb Beta,thumb Delta,thumb Dora,thumb None', DrawAndLoad,
    'A new size reads every thumbnail again' );
  FFrame.Zoom( True );
  Assert.AreEqual( 'size 150', FFake.TakeAsked, 'The new step' );
end;

procedure TTestVisualFormsFrame.Capturing_ShownAndStopped;
begin
  TypeText( #27 );
  Assert.AreEqual( '', FFake.TakeAsked, 'Nothing runs: nothing to stop' );
  FFrame.ShowCapturing( 3 );
  Assert.Contains( Part<TStatusBar>.Panels[ 0 ].Text, '3 left' );
  Part<TEdit>.Text  := 'a';
  Assert.Contains( Part<TStatusBar>.Panels[ 0 ].Text, '3 left', 'Filtering leaves it' );
  Part<TEdit>.Text  := '';
  TypeText( #27 );
  Assert.AreEqual( 'stop', FFake.TakeAsked );
  FFrame.ShowCapturing( 0 );
  Assert.AreEqual( '5 forms', Part<TStatusBar>.Panels[ 0 ].Text );
end;

procedure TTestVisualFormsFrame.AllCurrent_SaidUntilAFormIsChosen;
begin
  FFrame.ShowAllCurrent;
  Assert.AreEqual( 'Every picture is up to date', Part<TStatusBar>.Panels[ 0 ].Text );
  var iEnd          : Word := VK_END;
  TGridAccess( Part<TDrawGrid> ).KeyDown( iEnd, [] );
  Assert.AreEqual( '5 forms', Part<TStatusBar>.Panels[ 0 ].Text, 'Another form chosen' );

  FFrame.ShowCapturing( 3 );
  FFrame.ShowAllCurrent;
  Assert.Contains( Part<TStatusBar>.Panels[ 0 ].Text, '3 left', 'A capture runs' );
  FFrame.ShowCapturing( 0 );

  FFrame.ShowForms( nil );
  FFrame.ShowAllCurrent;
  Assert.AreEqual( 'The active project has no forms', Part<TStatusBar>.Panels[ 0 ].Text, 'No forms' );
end;

procedure TTestVisualFormsFrame.UnreadableRecord_NotCalledNoForms;
begin
  FFrame.ShowForms( nil );
  FFrame.ShowUnreadable( True );
  Assert.AreEqual( 'The picture record cannot be read', Part<TStatusBar>.Panels[ 0 ].Text );
  FFrame.ShowCapturing( 0 );
  FFrame.ShowForms( nil );
  Assert.AreEqual( 'The picture record cannot be read', Part<TStatusBar>.Panels[ 0 ].Text, 'it stays' );
  FFrame.ShowUnreadable( False );
  Assert.AreEqual( 'The active project has no forms', Part<TStatusBar>.Panels[ 0 ].Text, 'readable again' );
  FFrame.ShowUnreadable( True );
  FFrame.ShowForms( [ FormNamed( 'Alpha' ) ] );
  Assert.AreEqual( '1 forms', Part<TStatusBar>.Panels[ 0 ].Text, 'forms that are there are counted' );
end;

procedure TTestVisualFormsFrame.Freed_TellsTheFeature;
begin
  FFake.TakeAsked;
  FreeAndNil( FFrame );
  Assert.AreEqual( 'gone', FFake.TakeAsked );
  FFrame            := TVisualFormsFrame.Create( FHost );
  FFrame.Parent     := FHost;
  FFrame.Attach( FPresenter, nil, TVisualFormsLook.Make( 160, 100, 20, Ord( vflFitWidth ), 4 ) );
  FFrame.Detach;
  FreeAndNil( FFrame );
  Assert.AreEqual( '', FFake.TakeAsked, 'Detached' );
end;

procedure TTestVisualFormsFrame.ChangeLook_WideLayoutsScrollSideways;
begin
  var oGrid         := Part<TDrawGrid>;
  Assert.AreEqual( Ord( ssVertical ), Ord( oGrid.ScrollBars ), 'Fits the width' );
  for var eLayout in [ vflOneRow, vflPerRow ] do
  begin
    FFrame.ChangeLook( TVisualFormsLook.Make( 160, 100, 20, Ord( eLayout ), 5 ) );
    Assert.AreEqual( Ord( ssBoth ), Ord( oGrid.ScrollBars ), 'Can be too wide' );
  end;
  FHost.ClientWidth := 400;
  oGrid.LeftCol     := 2;
  FHost.ClientHeight := FHost.ClientHeight + 20;
  Assert.AreEqual( 2, oGrid.LeftCol, 'Still scrolled after a resize' );
  FFrame.ChangeLook( TVisualFormsLook.Make( 160, 100, 20, Ord( vflFitWidth ), 5 ) );
  Assert.AreEqual( Ord( ssVertical ), Ord( oGrid.ScrollBars ), 'Fits again' );
end;

procedure TTestVisualFormsFrame.Choose_KeepsTheSidewaysPosition;
begin
  var oGrid         := Part<TDrawGrid>;
  FFrame.ChangeLook( TVisualFormsLook.Make( 160, 100, 20, Ord( vflOneRow ), 5 ) );
  FHost.ClientWidth := 400;
  oGrid.LeftCol     := 2;
  var rThird        := CellCentre( oGrid, 2 );
  oGrid.OnMouseDown( oGrid, mbRight, [], rThird.X, rThird.Y );
  Assert.AreEqual( 2, oGrid.LeftCol, 'In view: nothing moves' );
  Assert.AreEqual( 2, oGrid.Col );
  TypeText( 'a' );
  Assert.AreEqual( 0, oGrid.LeftCol, 'Out of view on the left' );
  oGrid.LeftCol     := 2;
  TypeText( #27'a' );
  Assert.AreEqual( 0, oGrid.LeftCol, 'Chosen already, but scrolled out of view' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestVisualFormsFrame );

end.
