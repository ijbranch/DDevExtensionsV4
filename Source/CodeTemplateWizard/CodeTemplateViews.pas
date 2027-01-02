{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Code Template Wizard, by Jeremy North ( JED    *}
{* Software ).  Written anew for Plus Pack ( PP.CodeTemplateViews ), a later  *}
{* project, and moved here in 4.9.4; no code of XE Plus Pack's is used.       *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Code Template Wizard's windows, free of <c>ToolsAPI</c>: the four-page wizard ( Details, Code, Scripts,
/// Summary ) and its New Point dialog, built in code and laid out from the width and height of their own font, so
/// nothing is clipped in whatever font they are given.  The feature unit ( <c>CodeTemplateWizard</c> ) hands in the
/// template and the host services through <see cref="TCodeTemplateWizardContext"/>.
/// </summary>
unit CodeTemplateViews;

{$I ..\DelphiExtension.inc}

interface

uses
  Vcl.Forms,
  CodeTemplateCore, GuideForms, ThemedDialogs, StartParameterClasses;

type
  /// <summary>Themes the wizard and its dialogs.</summary>
  TCodeTemplateThemer = TFormThemer;

  /// <summary>Whether the host has a file open with changes not saved.</summary>
  /// <param name="AFileName">The file's full path.</param>
  /// <returns>True when it has.</returns>
  TCodeTemplateOpenCheck = reference to function( const AFileName: string ): Boolean;

  /// <summary>Reloads a written template in the host's editor, when it is open there.</summary>
  /// <param name="AFileName">The template's file.</param>
  TCodeTemplateReloader = reference to procedure( const AFileName: string );

  /// <summary>Opens a written template in the host's editor.</summary>
  /// <param name="AFileName">The template's file.</param>
  TCodeTemplateOpener = reference to procedure( const AFileName: string );

  /// <summary>Remembers the author and folder last used, for the next run.</summary>
  /// <param name="ASettings">The details to remember.</param>
  TCodeTemplateRememberer = reference to procedure( const ASettings: TCodeTemplateWizardSettings );

  /// <summary>What the Code Template Wizard starts from and the host services it calls.</summary>
  TCodeTemplateWizardContext = record
    /// <summary>The template the pages start with: a new one, or the one being edited.</summary>
    Template: TCodeTemplate;
    /// <summary>The file name the template is written as, without a folder; empty for a new template, whose file
    /// name follows its name until it is typed over.</summary>
    FileName: string;
    /// <summary>The folder Save to Folder writes to.</summary>
    Folder: string;
    /// <summary>The full path of the template file being edited; empty for a new template.  Writing over it asks
    /// nothing ( unless it would drop something, or the file has changed since ); writing over any other file asks
    /// first.</summary>
    EditedFile: string;
    /// <summary>The edited file's state on disk from just before it was read, to tell whether it has changed since; not
    /// used for a new template.</summary>
    EditedState: TFileSnapshot;
    /// <summary>What the edited file holds that the wizard does not keep; the first write over that file lists it
    /// and asks before going on.</summary>
    Dropped: TArray<string>;
    /// <summary>The user's Documents folder, under which an installed template goes.</summary>
    DocumentsFolder: string;
    /// <summary>The details remembered now; what <see cref="Rememberer"/> is given starts from these.</summary>
    Remembered: TCodeTemplateWizardSettings;
    /// <summary>Themes the wizard and its dialogs; nil for none.</summary>
    Themer: TCodeTemplateThemer;
    /// <summary>Says whether a file about to be written is open with changes not saved, which refuses the write; nil for
    /// a host with no editor.</summary>
    HasUnsavedChanges: TCodeTemplateOpenCheck;
    /// <summary>Reloads the written file where it is open, so the editor does not keep, and later save, what it held
    /// before; nil for a host with no editor.</summary>
    Reloader: TCodeTemplateReloader;
    /// <summary>Opens the written template when the user asks; nil hides the choice.</summary>
    Opener: TCodeTemplateOpener;
    /// <summary>Remembers the author and folder after a NEW template is written ( never after an edit; see
    /// <see cref="CodeTemplateCore.RememberedSettings"/> ).  Nil for none.</summary>
    Rememberer: TCodeTemplateRememberer;
  end;

/// <summary>Shows the Code Template Wizard ( XE Plus Pack's, as plain VCL ): four pages, Details, Code, Scripts and
/// Summary, with Back and Next.  The Summary page shows the XML and finishes in one of two ways: Install and Finish
/// ( written to the IDE's own folder for the template's language ) or Save to Folder and Finish ( written to the
/// chosen folder ).  Every missing required field is listed before anything is written; a file that exists is
/// replaced only when the user says so; a write that fails is reported and the wizard stays open.  Closing with
/// changes not written asks first.</summary>
/// <param name="AContext">What the wizard starts from, and the host services it calls.</param>
/// <returns>True when a template was written.</returns>
function ExecuteCodeTemplateWizard( const AContext: TCodeTemplateWizardContext ): Boolean;

implementation

uses
  System.Classes, System.SysUtils, System.IOUtils, System.Math, System.Types, System.UITypes,
  Winapi.Windows, Vcl.Controls, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Dialogs, Vcl.Menus;

const
  /// <summary>The space round the edge of a page and between controls.</summary>
  cMargin = 12;
  /// <summary>The space between a control and the next one in a row.</summary>
  cGap = 6;
  /// <summary>The fixed-pitch font of the code, script and XML boxes.</summary>
  cCodeFont = 'Consolas';
  /// <summary>Each page's title.</summary>
  cPageTitles: array[ 0..3 ] of string = ( 'Template details', 'Template code and points', 'Template scripts',
    'Finish the template' );
  /// <summary>Each page's instruction, below its title.</summary>
  cPageInstructions: array[ 0..3 ] of string = (
    'Name the template, say who wrote it and what it does, and choose where Save to Folder writes it.',
    'Choose the code''s language, then write the code.  Insert points where the caret is to jump.',
    'Add the scripts the template runs ( optional ).',
    'Check the template, then install it for the IDE or save it to your folder.' );
  /// <summary>The Details page's index.</summary>
  cDetailsPage = 0;
  /// <summary>The Code page's index.</summary>
  cCodePage = 1;
  /// <summary>The Scripts page's index.</summary>
  cScriptsPage = 2;
  /// <summary>The first item of the points list, which opens the New Point dialog.</summary>
  cAddPointItem = 'Add new point...';
  /// <summary>The points list's index of the template's first own point, after Add and the three built-in points.
  /// </summary>
  cFirstUserPoint = 4;
  /// <summary>The context list's item for no context.</summary>
  cNoContext = '(none)';

type
  /// <summary>Measures text in a font, for laying controls out so nothing is clipped.</summary>
  TTextMeasure = class
  private
    /// <summary>The canvas measured on; owned.</summary>
    FBitmap: TBitmap;
  public
    /// <summary>Measures in a font.</summary>
    /// <param name="AFont">The font; copied.</param>
    constructor Create( const AFont: TFont );
    /// <summary>Frees the canvas.</summary>
    destructor Destroy; override;
    /// <summary>A caption's width, its accelerator mark left out.</summary>
    /// <param name="AText">The caption.</param>
    /// <returns>The width, in pixels.</returns>
    function Width( const AText: string ): Integer;
    /// <summary>The height of a line of text.</summary>
    /// <returns>The height, in pixels.</returns>
    function LineHeight: Integer;
  end;

  /// <summary>The sizes every control of a dialog is laid out from, measured in its font.</summary>
  TLayoutMetrics = record
    /// <summary>A line of text's height.</summary>
    LineHeight: Integer;
    /// <summary>A one-line edit's or combo's height.</summary>
    EditHeight: Integer;
    /// <summary>The distance from one row's top to the next.</summary>
    RowHeight: Integer;
    /// <summary>A button's height.</summary>
    ButtonHeight: Integer;
    /// <summary>The width of the label column, wide enough for its longest caption.</summary>
    LabelWidth: Integer;
  end;

  /// <summary>Asks for a new point's details.</summary>
  TNewPointForm = class( TGuideForm )
  private
    /// <summary>The point's name.</summary>
    FName: TEdit;
    /// <summary>The point's starting text.</summary>
    FText: TEdit;
    /// <summary>The point's hint.</summary>
    FHint: TEdit;
    /// <summary>Whether its text can be edited.</summary>
    FEditable: TCheckBox;
    /// <summary>Whether the caret starts at it.</summary>
    FDefault: TCheckBox;
    /// <summary>The template the point is for, to check its name against.</summary>
    FTemplate: TCodeTemplate;
    /// <summary>Themes the refusal box; nil for none.</summary>
    FThemer: TCodeTemplateThemer;
    /// <summary>The sizes the dialog is laid out from.</summary>
    FMetrics: TLayoutMetrics;
    /// <summary>The left edge of the edits and boxes.</summary>
    FEditLeft: Integer;
    /// <summary>The width of the edits and boxes.</summary>
    FEditWidth: Integer;
    /// <summary>Adds a labelled edit on a row and moves down a row.</summary>
    /// <param name="ACaption">The label's caption.</param>
    /// <param name="ATop">The row's top; moved to the next row's.</param>
    /// <returns>The edit.</returns>
    function AddRow( const ACaption: string; var ATop: Integer ): TEdit;
    /// <summary>Accepts the point, or says why its name is refused.</summary>
    /// <param name="Sender">The OK button.</param>
    procedure OkClick( Sender: TObject );
    /// <summary>Esc cancels the dialog wherever the focus is.</summary>
    /// <param name="Sender">The dialog.</param>
    /// <param name="Key">The key; cleared when it is taken.</param>
    /// <param name="Shift">The shift state.</param>
    procedure FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
  public
    /// <summary>Makes the dialog for a template.</summary>
    /// <param name="ATemplate">The template.</param>
    /// <param name="AThemer">Themes the refusal box; nil for none.</param>
    constructor CreateFor( const ATemplate: TCodeTemplate; const AThemer: TCodeTemplateThemer );
    /// <summary>The point as entered, its name trimmed.</summary>
    /// <returns>The point.</returns>
    function Point: TCodeTemplatePoint;
  end;

  /// <summary>The wizard.</summary>
  TCodeTemplateWizardForm = class( TGuideForm )
  protected
    /// <summary>Centres the wizard on the IDE's main window and keeps it all inside that monitor's work area as it is
    /// shown.  The VCL's own centring runs after <c>DoShow</c> and keeps only the top-left edge on screen, so its
    /// button row could fall below the screen ( Plus Pack live test, 2026-12-12 ).</summary>
    procedure DoShow; override;
  private
    FContext: TCodeTemplateWizardContext;
    FMetrics: TLayoutMetrics;
    FMeasure: TTextMeasure;
    FInitial: TCodeTemplate;
    FInitialFileName: string;
    FInitialFolder: string;
    FDropAccepted: Boolean;
    FPoints: TArray<TCodeTemplatePoint>;
    FScripts: TArray<TCodeTemplateScript>;
    FPage: Integer;
    FPages: array[ 0..3 ] of TPanel;
    FNeeded: Integer;
    FTitle: TLabel;
    FInstruction: TLabel;
    FBack: TBitBtn;
    FNext: TBitBtn;
    FNameEdit: TEdit;
    FAuthorEdit: TEdit;
    FDescriptionMemo: TMemo;
    FFileNameEdit: TEdit;
    FFolderEdit: TEdit;
    FSurround: TCheckBox;
    FInplace: TCheckBox;
    FInvoke: TRadioGroup;
    FFileNameTyped: Boolean;
    FSettingFileName: Boolean;
    FLanguageCombo: TComboBox;
    FContextCombo: TComboBox;
    FDelimiterEdit: TEdit;
    FDelimiter: string;
    FPointsCombo: TComboBox;
    FCodeMemo: TMemo;
    FScriptLanguageCombo: TComboBox;
    FFunctionCombo: TComboBox;
    FEventChecks: array[ TScriptEvent ] of TCheckBox;
    FScriptMemo: TMemo;
    FScriptList: TListBox;
    FPreview: TMemo;
    FInstallTarget: TLabel;
    FOpenInEditor: TCheckBox;
    FWritten: string;
    FInstalled: Boolean;
    function ButtonWidth( const ACaption: string ): Integer;
    function AddLabel( const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer ): TLabel;
    function AddEdit( const AParent: TWinControl; const ACaption: string; const ATop: Integer ): TEdit;
    function AddCombo( const AParent: TWinControl; const ALeft, ATop, AWidth: Integer ): TComboBox;
    function AddCheck( const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer ): TCheckBox;
    function AddButton( const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer;
      const AClick: TNotifyEvent ): TBitBtn;
    procedure NeedHeight( const AHeight: Integer );
    procedure BuildDetailsPage;
    procedure BuildCodePage;
    procedure BuildScriptsPage;
    procedure BuildSummaryPage;
    procedure LoadTemplate;
    procedure FillPointsCombo;
    procedure FillScriptList;
    function Gather: TCodeTemplate;
    procedure ShowPage( const AIndex: Integer );
    procedure Finish( const AInstall: Boolean );
    function InstallFolder: string;
    /// <summary>Whether the file being edited has changed on disk since it was read.</summary>
    /// <returns>True when it has, or has gone; False for a new template.</returns>
    function EditedFileChanged: Boolean;
    function Ask( const AText: string; const AType: TMsgDlgType ): Boolean;
    procedure Tell( const AText: string; const AType: TMsgDlgType );
    procedure TellNotWritten( const AError: Exception );
    procedure BackClick( Sender: TObject );
    procedure NextClick( Sender: TObject );
    procedure CancelClick( Sender: TObject );
    procedure FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
    procedure NameChange( Sender: TObject );
    procedure FileNameChange( Sender: TObject );
    procedure BrowseClick( Sender: TObject );
    procedure DelimiterExit( Sender: TObject );
    function ApplyDelimiter: Boolean;
    procedure InsertPointClick( Sender: TObject );
    procedure RemovePointClick( Sender: TObject );
    procedure InsertFunctionClick( Sender: TObject );
    function AddScript: Boolean;
    function SettleScript: Boolean;
    procedure AddScriptClick( Sender: TObject );
    procedure ClearScriptClick( Sender: TObject );
    procedure DeleteScriptClick( Sender: TObject );
    procedure InstallClick( Sender: TObject );
    procedure SaveClick( Sender: TObject );
    procedure FormCloseQuery( Sender: TObject; var ACanClose: Boolean );
  public
    /// <summary>Builds the wizard for a context; nothing is shown.</summary>
    /// <param name="AContext">What it starts from.</param>
    constructor CreateFor( const AContext: TCodeTemplateWizardContext );
    /// <summary>Frees the measuring canvas.</summary>
    destructor Destroy; override;
  end;

const
  /// <summary>The caption of the wizard's message boxes.</summary>
  cBoxCaption       = 'Code Template Wizard';

/// <summary>Measures a dialog's sizes in its font.</summary>
/// <param name="AMeasure">The measure, in the dialog's font.</param>
/// <param name="ALabels">The captions of the label column.</param>
/// <returns>The sizes.</returns>
function MeasureLayout( const AMeasure: TTextMeasure; const ALabels: array of string ): TLayoutMetrics;
begin

  Result.LineHeight := AMeasure.LineHeight;
  Result.EditHeight := Result.LineHeight + 10;
  Result.RowHeight  := Result.EditHeight + 8;
  Result.ButtonHeight := Max( 25, Result.LineHeight + 12 );
  Result.LabelWidth := 0;
  for var sLabel in ALabels do
    Result.LabelWidth := Max( Result.LabelWidth, AMeasure.Width( sLabel ) );
  Inc( Result.LabelWidth, 2 * cGap );

end;

/// <summary>A memo for code: fixed-pitch, no word wrap, both scroll bars.</summary>
/// <param name="AMemo">The memo.</param>
procedure MakeCodeMemo( const AMemo: TMemo );
begin

  AMemo.Font.Name   := cCodeFont;
  AMemo.Font.Size   := 10;
  AMemo.WordWrap    := False;
  AMemo.ScrollBars  := ssBoth;
  AMemo.WantTabs    := True;

end;

{ TTextMeasure }

constructor TTextMeasure.Create( const AFont: TFont );
begin

  inherited Create;
  FBitmap           := TBitmap.Create;
  FBitmap.Canvas.Font.Assign( AFont );

end;

destructor TTextMeasure.Destroy;
begin

  FBitmap.Free;
  inherited Destroy;

end;

function TTextMeasure.Width( const AText: string ): Integer;
begin

  Result            := FBitmap.Canvas.TextWidth( StripHotkey( AText ) );

end;

function TTextMeasure.LineHeight: Integer;
begin

  Result            := FBitmap.Canvas.TextHeight( 'Wg' );

end;

{ TNewPointForm }

constructor TNewPointForm.CreateFor( const ATemplate: TCodeTemplate; const AThemer: TCodeTemplateThemer );
begin

  inherited CreateNew( nil );
  FTemplate         := ATemplate;
  FThemer           := AThemer;
  Caption           := 'New Point';
  BorderStyle       := bsDialog;
  KeyPreview        := True;
  OnKeyDown         := FormKeyDown;
  Position          := poMainFormCenter;

  var oMeasure      := TTextMeasure.Create( Font );
  try
    FMetrics        := MeasureLayout( oMeasure, [ '&Name:', '&Text:', '&Hint:' ] );
    FEditWidth      := Max( 240, oMeasure.Width( '&Default (the caret starts here)' ) + 32 );
    FEditLeft       := cMargin + FMetrics.LabelWidth;
    var iTop        := cMargin;

    FName           := AddRow( '&Name:', iTop );
    FText           := AddRow( '&Text:', iTop );
    FHint           := AddRow( '&Hint:', iTop );

    FEditable       := TCheckBox.Create( Self );
    FEditable.Parent := Self;
    FEditable.Caption := '&Editable';
    FEditable.SetBounds( FEditLeft, iTop, FEditWidth, FMetrics.LineHeight + 6 );
    FEditable.Checked := True;
    Inc( iTop, FMetrics.LineHeight + 10 );
    FDefault        := TCheckBox.Create( Self );
    FDefault.Parent := Self;
    FDefault.Caption := '&Default (the caret starts here)';
    FDefault.SetBounds( FEditLeft, iTop, FEditWidth, FMetrics.LineHeight + 6 );
    Inc( iTop, FMetrics.LineHeight + 10 + cMargin );

    ClientWidth     := FEditLeft + FEditWidth + cMargin;
    var iButtonWidth := Max( 75, oMeasure.Width( 'Cancel' ) + 24 );
    var oCancel     := TBitBtn.Create( Self );
    oCancel.Parent  := Self;
    oCancel.SetBounds( ClientWidth - iButtonWidth - cMargin, iTop, iButtonWidth, FMetrics.ButtonHeight );
    oCancel.Caption := 'Cancel';
    oCancel.Cancel  := True;
    oCancel.ModalResult := mrCancel;
    var oOk         := TBitBtn.Create( Self );
    oOk.Parent      := Self;
    oOk.SetBounds( oCancel.Left - iButtonWidth - cGap, iTop, iButtonWidth, FMetrics.ButtonHeight );
    oOk.Caption     := 'OK';
    oOk.Default     := True;
    oOk.OnClick     := OkClick;
    ClientHeight    := iTop + FMetrics.ButtonHeight + cMargin;
  finally
    oMeasure.Free;
  end;
  ActiveControl     := FName;

end;

function TNewPointForm.AddRow( const ACaption: string; var ATop: Integer ): TEdit;
begin

  var oLabel        := TLabel.Create( Self );
  oLabel.Parent     := Self;
  oLabel.AutoSize   := True;
  oLabel.Caption    := ACaption;
  oLabel.Left       := cMargin;
  oLabel.Top        := ATop + ( FMetrics.EditHeight - FMetrics.LineHeight ) div 2;
  Result            := TEdit.Create( Self );
  Result.Parent     := Self;
  Result.SetBounds( FEditLeft, ATop, FEditWidth, FMetrics.EditHeight );
  oLabel.FocusControl := Result;
  Inc( ATop, FMetrics.RowHeight );

end;

procedure TNewPointForm.OkClick( Sender: TObject );
begin

  var sProblem      := NewPointProblem( FTemplate, FName.Text );
  if sProblem <> '' then
  begin
    ShowThemedBox( cBoxCaption, sProblem, mtWarning, [ mbOK ], mbOK, FThemer );
    ActiveControl   := FName;
    Exit;
  end;

  ModalResult       := mrOk;

end;

function TNewPointForm.Point: TCodeTemplatePoint;
begin

  // The text and hint as typed: their spaces can matter
  Result            := TCodeTemplatePoint.New( Trim( FName.Text ), FText.Text, FHint.Text, FEditable.Checked,
    FDefault.Checked );

end;

{ TCodeTemplateWizardForm }

constructor TCodeTemplateWizardForm.CreateFor( const AContext: TCodeTemplateWizardContext );
begin

  inherited CreateNew( nil );
  FContext          := AContext;
  if FContext.EditedFile <> '' then
    Caption         := 'Edit Code Template - ' + TPath.GetFileName( FContext.EditedFile )
  else
    Caption         := 'New Code Template';
  BorderStyle       := bsSizeable;
  BorderIcons       := [ biSystemMenu, biMaximize ];
  // DoShow centres and places it: the VCL's poMainFormCenter runs after DoShow and can leave the bottom off-screen
  Position          := poDesigned;
  OnCloseQuery      := FormCloseQuery;
  // Esc is taken here, before a memo ( which wants every key, Esc included ) or the IDE's own handling sees it
  KeyPreview        := True;
  OnKeyDown         := FormKeyDown;

  FMeasure          := TTextMeasure.Create( Font );
  FMetrics          := MeasureLayout( FMeasure, [ 'Nam&e:', '&Author:', '&Description:', '&File name:', 'Fo&lder:',
    '&Language:', '&Delimiter:', '&Points:', '&Function:', '&Script:', 'Scrip&ts:' ] );

  // Wide enough for the longest instruction and for a full row of the Code page
  var iWidth        := 680;
  for var sInstruction in cPageInstructions do
    iWidth          := Max( iWidth, FMeasure.Width( sInstruction ) + 2 * cMargin );
  ClientWidth       := iWidth;
  ClientHeight      := 540;

  var oHeader       := TPanel.Create( Self );
  oHeader.Parent    := Self;
  oHeader.Align     := alTop;
  oHeader.BevelOuter := bvNone;
  FTitle            := TLabel.Create( Self );
  FTitle.Parent     := oHeader;
  FTitle.AutoSize   := True;
  FTitle.Font.Style := [ fsBold ];
  FTitle.Font.Height := Font.Height * 11 div 9;
  FTitle.Caption    := cPageTitles[ 0 ];
  FTitle.Left       := cMargin;
  FTitle.Top        := cMargin div 2 + 4;
  FInstruction      := TLabel.Create( Self );
  FInstruction.Parent := oHeader;
  FInstruction.AutoSize := True;
  FInstruction.Caption := cPageInstructions[ 0 ];
  FInstruction.Left := cMargin;
  FInstruction.Top  := FTitle.Top + FTitle.Height + 4;
  oHeader.Height    := FInstruction.Top + FInstruction.Height + cMargin div 2 + 4;

  var oButtons      := TPanel.Create( Self );
  oButtons.Parent   := Self;
  oButtons.Align    := alBottom;
  oButtons.Height   := FMetrics.ButtonHeight + 2 * cMargin;
  oButtons.BevelOuter := bvNone;
  var oCancel       := AddButton( oButtons, 'Cancel', 0, cMargin, CancelClick );
  oCancel.Left      := oButtons.ClientWidth - oCancel.Width - cMargin;
  oCancel.Anchors   := [ akTop, akRight ];
  oCancel.Cancel    := True;
  FNext             := AddButton( oButtons, '&Next >', 0, cMargin, NextClick );
  FNext.Left        := oCancel.Left - FNext.Width - 2 * cGap;
  FNext.Anchors     := [ akTop, akRight ];
  FBack             := AddButton( oButtons, '< &Back', 0, cMargin, BackClick );
  FBack.Left        := FNext.Left - FBack.Width - cGap;
  FBack.Anchors     := [ akTop, akRight ];

  for var iI := Low( FPages ) to High( FPages ) do
  begin
    FPages[ iI ]    := TPanel.Create( Self );
    FPages[ iI ].Parent := Self;
    FPages[ iI ].Align := alClient;
    FPages[ iI ].BevelOuter := bvNone;
    FPages[ iI ].Visible := False;
  end;

  FNeeded           := 0;
  BuildDetailsPage;
  BuildCodePage;
  BuildScriptsPage;
  BuildSummaryPage;
  // Grown, not shrunk: the controls that stretch are anchored to the bottom, so they take the extra height
  ClientHeight      := Max( ClientHeight, oHeader.Height + oButtons.Height + FNeeded );
  Constraints.MinWidth := Width;
  Constraints.MinHeight := Height;

  LoadTemplate;
  // After loading, so the close prompt compares against what the controls hold
  FInitial          := Gather;
  FInitialFileName  := FFileNameEdit.Text;
  FInitialFolder    := FFolderEdit.Text;
  ShowPage( 0 );

end;

destructor TCodeTemplateWizardForm.Destroy;
begin

  FMeasure.Free;
  inherited Destroy;

end;

function TCodeTemplateWizardForm.ButtonWidth( const ACaption: string ): Integer;
begin

  Result            := Max( 75, FMeasure.Width( ACaption ) + 24 );

end;

function TCodeTemplateWizardForm.AddLabel( const AParent: TWinControl; const ACaption: string;
  const ALeft, ATop: Integer ): TLabel;
begin

  Result            := TLabel.Create( Self );
  Result.Parent     := AParent;
  Result.AutoSize   := True;
  Result.Caption    := ACaption;
  // Centred on the row's edit
  Result.Left       := ALeft;
  Result.Top        := ATop + ( FMetrics.EditHeight - FMetrics.LineHeight ) div 2;

end;

function TCodeTemplateWizardForm.AddEdit( const AParent: TWinControl; const ACaption: string;
  const ATop: Integer ): TEdit;
begin

  var oLabel        := AddLabel( AParent, ACaption, cMargin, ATop );
  Result            := TEdit.Create( Self );
  Result.Parent     := AParent;
  Result.SetBounds( cMargin + FMetrics.LabelWidth, ATop, AParent.ClientWidth - FMetrics.LabelWidth - 2 * cMargin,
    FMetrics.EditHeight );
  Result.Anchors    := [ akLeft, akTop, akRight ];
  oLabel.FocusControl := Result;

end;

function TCodeTemplateWizardForm.AddCombo( const AParent: TWinControl; const ALeft, ATop,
  AWidth: Integer ): TComboBox;
begin

  Result            := TComboBox.Create( Self );
  Result.Parent     := AParent;
  Result.Style      := csDropDownList;
  Result.SetBounds( ALeft, ATop, AWidth, FMetrics.EditHeight );

end;

function TCodeTemplateWizardForm.AddCheck( const AParent: TWinControl; const ACaption: string;
  const ALeft, ATop: Integer ): TCheckBox;
begin

  Result            := TCheckBox.Create( Self );
  Result.Parent     := AParent;
  Result.Caption    := ACaption;
  // The box and its gap, then the caption in full
  Result.SetBounds( ALeft, ATop, FMeasure.Width( ACaption ) + 28, FMetrics.LineHeight + 6 );

end;

function TCodeTemplateWizardForm.AddButton( const AParent: TWinControl; const ACaption: string;
  const ALeft, ATop: Integer; const AClick: TNotifyEvent ): TBitBtn;
begin

  Result            := TBitBtn.Create( Self );
  Result.Parent     := AParent;
  Result.SetBounds( ALeft, ATop, ButtonWidth( ACaption ), FMetrics.ButtonHeight );
  Result.Caption    := ACaption;
  Result.OnClick    := AClick;

end;

procedure TCodeTemplateWizardForm.NeedHeight( const AHeight: Integer );
begin

  FNeeded           := Max( FNeeded, AHeight );

end;

procedure TCodeTemplateWizardForm.DoShow;
begin

  inherited;

  CentreOnMainForm( Self );

end;

procedure TCodeTemplateWizardForm.BuildDetailsPage;
begin

  var oPage         := FPages[ 0 ];
  var iLeft         := cMargin + FMetrics.LabelWidth;
  var iTop          := cMargin;
  // No page uses B or N: Back and Next have them on every page
  FNameEdit         := AddEdit( oPage, 'Nam&e:', iTop );
  FNameEdit.OnChange := NameChange;
  Inc( iTop, FMetrics.RowHeight );
  FAuthorEdit       := AddEdit( oPage, '&Author:', iTop );
  Inc( iTop, FMetrics.RowHeight );

  var oLabel        := AddLabel( oPage, '&Description:', cMargin, iTop );
  FDescriptionMemo  := TMemo.Create( Self );
  FDescriptionMemo.Parent := oPage;
  FDescriptionMemo.SetBounds( iLeft, iTop, oPage.ClientWidth - iLeft - cMargin, 3 * FMetrics.LineHeight + 10 );
  FDescriptionMemo.Anchors := [ akLeft, akTop, akRight ];
  FDescriptionMemo.ScrollBars := ssVertical;
  oLabel.FocusControl := FDescriptionMemo;
  Inc( iTop, FDescriptionMemo.Height + 8 );

  FFileNameEdit     := AddEdit( oPage, '&File name:', iTop );
  FFileNameEdit.OnChange := FileNameChange;
  Inc( iTop, FMetrics.RowHeight );
  FFolderEdit       := AddEdit( oPage, 'Fo&lder:', iTop );
  var iBrowseWidth  := ButtonWidth( 'Bro&wse...' );
  FFolderEdit.Width := FFolderEdit.Width - iBrowseWidth - cGap;
  var oBrowse       := AddButton( oPage, 'Bro&wse...', FFolderEdit.Left + FFolderEdit.Width + cGap,
    iTop + ( FMetrics.EditHeight - FMetrics.ButtonHeight ) div 2, BrowseClick );
  oBrowse.Anchors   := [ akTop, akRight ];
  Inc( iTop, FMetrics.RowHeight + cGap );

  FSurround         := AddCheck( oPage, '&Surround: the template surrounds the selected text', iLeft, iTop );
  Inc( iTop, FMetrics.LineHeight + 10 );
  FInplace          := AddCheck( oPage, '&Inplace: points are edited in place', iLeft, iTop );
  Inc( iTop, FMetrics.LineHeight + 16 );

  FInvoke           := TRadioGroup.Create( Self );
  FInvoke.Parent    := oPage;
  FInvoke.Caption   := ' Invoke ';
  FInvoke.Columns   := 3;
  FInvoke.Items.Add( 'A&uto' );
  FInvoke.Items.Add( '&Manual' );
  FInvoke.Items.Add( 'N&one' );
  var iColumn       := Max( FMeasure.Width( '&Manual' ), FMeasure.Width( 'N&one' ) ) + 40;
  FInvoke.SetBounds( iLeft, iTop, Max( 320, 3 * iColumn + 16 ), 2 * FMetrics.LineHeight + 28 );
  NeedHeight( FInvoke.Top + FInvoke.Height + cMargin );

end;

procedure TCodeTemplateWizardForm.BuildCodePage;
begin

  var oPage         := FPages[ 1 ];
  var iLeft         := cMargin + FMetrics.LabelWidth;
  var iTop          := cMargin;
  var oLabel        := AddLabel( oPage, '&Language:', cMargin, iTop );
  var iComboWidth   := 0;
  for var sLanguage in cTemplateLanguages do
    iComboWidth     := Max( iComboWidth, FMeasure.Width( sLanguage ) );
  FLanguageCombo    := AddCombo( oPage, iLeft, iTop, Max( 160, iComboWidth + 40 ) );
  for var sLanguage in cTemplateLanguages do
    FLanguageCombo.Items.Add( sLanguage );
  oLabel.FocusControl := FLanguageCombo;

  var oContextLabel := AddLabel( oPage, '&Context:', FLanguageCombo.Left + FLanguageCombo.Width + 2 * cMargin, iTop );
  iComboWidth       := FMeasure.Width( cNoContext );
  for var sContext in cCodeContexts do
    iComboWidth     := Max( iComboWidth, FMeasure.Width( sContext ) );
  FContextCombo     := AddCombo( oPage, oContextLabel.Left + oContextLabel.Width + cGap, iTop,
    Max( 150, iComboWidth + 40 ) );
  FContextCombo.Items.Add( cNoContext );
  for var sContext in cCodeContexts do
    FContextCombo.Items.Add( sContext );
  oContextLabel.FocusControl := FContextCombo;
  Inc( iTop, FMetrics.RowHeight );

  oLabel            := AddLabel( oPage, '&Delimiter:', cMargin, iTop );
  FDelimiterEdit    := TEdit.Create( Self );
  FDelimiterEdit.Parent := oPage;
  FDelimiterEdit.SetBounds( iLeft, iTop, Max( 40, FMeasure.Width( 'WWW' ) + 12 ), FMetrics.EditHeight );
  oLabel.FocusControl := FDelimiterEdit;
  Inc( iTop, FMetrics.RowHeight );

  oLabel            := AddLabel( oPage, '&Points:', cMargin, iTop );
  FPointsCombo      := AddCombo( oPage, iLeft, iTop, Max( 200, FMeasure.Width( 'selected (the selection)' ) + 40 ) );
  oLabel.FocusControl := FPointsCombo;
  var iButtonTop    := iTop + ( FMetrics.EditHeight - FMetrics.ButtonHeight ) div 2;
  var oInsert       := AddButton( oPage, '&Insert', FPointsCombo.Left + FPointsCombo.Width + cGap, iButtonTop,
    InsertPointClick );
  AddButton( oPage, '&Remove', oInsert.Left + oInsert.Width + cGap, iButtonTop, RemovePointClick );
  Inc( iTop, FMetrics.RowHeight + 4 );

  FCodeMemo         := TMemo.Create( Self );
  FCodeMemo.Parent  := oPage;
  FCodeMemo.SetBounds( cMargin, iTop, oPage.ClientWidth - 2 * cMargin, Max( 80, oPage.ClientHeight - iTop - cMargin ) );
  FCodeMemo.Anchors := [ akLeft, akTop, akRight, akBottom ];
  MakeCodeMemo( FCodeMemo );
  NeedHeight( iTop + 8 * FMetrics.LineHeight + cMargin );

end;

procedure TCodeTemplateWizardForm.BuildScriptsPage;
const
  cEventCaptions: array[ TScriptEvent ] of string = ( 'On &enter', 'On &leave', 'On &validate', 'On e&xit' );
begin

  var oPage         := FPages[ 2 ];
  var iLeft         := cMargin + FMetrics.LabelWidth;
  var iTop          := cMargin;
  var oLabel        := AddLabel( oPage, 'Lan&guage:', cMargin, iTop );
  FScriptLanguageCombo := AddCombo( oPage, iLeft, iTop, Max( 120, FMeasure.Width( cScriptLanguageDelphi ) + 40 ) );
  FScriptLanguageCombo.Items.Add( cScriptLanguageDelphi );
  FScriptLanguageCombo.ItemIndex := 0;
  oLabel.FocusControl := FScriptLanguageCombo;
  Inc( iTop, FMetrics.RowHeight );

  oLabel            := AddLabel( oPage, '&Function:', cMargin, iTop );
  var iComboWidth   := 0;
  for var sFunction in cDelphiScriptFunctions do
    iComboWidth     := Max( iComboWidth, FMeasure.Width( sFunction ) );
  FFunctionCombo    := AddCombo( oPage, iLeft, iTop, Max( 200, iComboWidth + 40 ) );
  for var sFunction in cDelphiScriptFunctions do
    FFunctionCombo.Items.Add( sFunction );
  FFunctionCombo.ItemIndex := 0;
  oLabel.FocusControl := FFunctionCombo;
  AddButton( oPage, '&Insert', FFunctionCombo.Left + FFunctionCombo.Width + cGap,
    iTop + ( FMetrics.EditHeight - FMetrics.ButtonHeight ) div 2, InsertFunctionClick );
  Inc( iTop, FMetrics.RowHeight );

  var iCheckLeft    := iLeft;
  for var eEvent := Low( TScriptEvent ) to High( TScriptEvent ) do
  begin
    FEventChecks[ eEvent ] := AddCheck( oPage, cEventCaptions[ eEvent ], iCheckLeft, iTop );
    Inc( iCheckLeft, FEventChecks[ eEvent ].Width + cGap );
  end;
  Inc( iTop, FMetrics.LineHeight + 12 );

  oLabel            := AddLabel( oPage, '&Script:', cMargin, iTop );
  FScriptMemo       := TMemo.Create( Self );
  FScriptMemo.Parent := oPage;
  FScriptMemo.SetBounds( iLeft, iTop, oPage.ClientWidth - iLeft - cMargin, 5 * FMetrics.LineHeight + 10 );
  FScriptMemo.Anchors := [ akLeft, akTop, akRight ];
  MakeCodeMemo( FScriptMemo );
  oLabel.FocusControl := FScriptMemo;
  Inc( iTop, FScriptMemo.Height + cGap );

  var oAdd          := AddButton( oPage, '&Add Script', iLeft, iTop, AddScriptClick );
  AddButton( oPage, 'Clea&r', oAdd.Left + oAdd.Width + cGap, iTop, ClearScriptClick );
  Inc( iTop, FMetrics.ButtonHeight + cMargin );

  oLabel            := AddLabel( oPage, 'Scrip&ts:', cMargin, iTop );
  FScriptList       := TListBox.Create( Self );
  FScriptList.Parent := oPage;
  oLabel.FocusControl := FScriptList;
  var iListHeight   := Max( 4 * FMetrics.LineHeight, oPage.ClientHeight - iTop - FMetrics.ButtonHeight - 2 * cMargin );
  FScriptList.SetBounds( iLeft, iTop, oPage.ClientWidth - iLeft - cMargin, iListHeight );
  FScriptList.Anchors := [ akLeft, akTop, akRight, akBottom ];
  var oDelete       := AddButton( oPage, '&Delete', iLeft, iTop + iListHeight + cGap, DeleteScriptClick );
  oDelete.Anchors   := [ akLeft, akBottom ];
  NeedHeight( iTop + 4 * FMetrics.LineHeight + cGap + FMetrics.ButtonHeight + cMargin );

end;

procedure TCodeTemplateWizardForm.BuildSummaryPage;
begin

  var oPage         := FPages[ 3 ];
  // From the bottom up: the buttons, the open choice, the install target, then the preview takes the rest
  var iBottom       := oPage.ClientHeight - cMargin;
  var iButtonsTop   := iBottom - FMetrics.ButtonHeight;
  var oInstall      := AddButton( oPage, '&Install and Finish', cMargin, iButtonsTop, InstallClick );
  oInstall.Anchors  := [ akLeft, akBottom ];
  var oSave         := AddButton( oPage, '&Save to Folder and Finish', oInstall.Left + oInstall.Width + cGap,
    iButtonsTop, SaveClick );
  oSave.Anchors     := [ akLeft, akBottom ];

  var iOpenTop      := iButtonsTop - FMetrics.LineHeight - 14;
  FOpenInEditor     := AddCheck( oPage, '&Open the template in the editor', cMargin, iOpenTop );
  FOpenInEditor.Anchors := [ akLeft, akBottom ];
  FOpenInEditor.Visible := Assigned( FContext.Opener );

  var iTargetTop    := iOpenTop - FMetrics.LineHeight - 8;
  FInstallTarget    := TLabel.Create( Self );
  FInstallTarget.Parent := oPage;
  FInstallTarget.AutoSize := True;
  // It shows a folder, whose ampersand is no accelerator mark
  FInstallTarget.ShowAccelChar := False;
  FInstallTarget.Left := cMargin;
  FInstallTarget.Top := iTargetTop;
  FInstallTarget.Anchors := [ akLeft, akBottom ];

  FPreview          := TMemo.Create( Self );
  FPreview.Parent   := oPage;
  FPreview.SetBounds( cMargin, cMargin, oPage.ClientWidth - 2 * cMargin, Max( 80, iTargetTop - 2 * cMargin ) );
  FPreview.Anchors  := [ akLeft, akTop, akRight, akBottom ];
  FPreview.ReadOnly := True;
  MakeCodeMemo( FPreview );
  NeedHeight( cMargin + 8 * FMetrics.LineHeight + ( oPage.ClientHeight - iTargetTop ) + cMargin );

end;

procedure TCodeTemplateWizardForm.LoadTemplate;
begin

  var rTemplate     := FContext.Template;
  FNameEdit.Text    := rTemplate.Name;
  FAuthorEdit.Text  := rTemplate.Author;
  FDescriptionMemo.Text := rTemplate.Description;
  FFolderEdit.Text  := FContext.Folder;
  FSettingFileName  := True;
  try
    FFileNameEdit.Text := FContext.FileName;
  finally
    FSettingFileName := False;
  end;

  // A new template's file name follows its name until it is typed over; an edited one keeps its own
  FFileNameTyped    := FContext.FileName <> '';
  FSurround.Checked := rTemplate.Surround;
  FInplace.Checked  := rTemplate.Inplace;

  // An invoke the file left out, or one the wizard does not know, shows no choice and is written back as it was
  case rTemplate.Invoke of
    ctiAuto..ctiNone:
      FInvoke.ItemIndex := Ord( rTemplate.Invoke );
    ctiAsRead:
      FInvoke.ItemIndex := -1;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown invoke kind %d', [ Ord( rTemplate.Invoke ) ] );
  end;

  // Only the seven languages are offered: one the wizard does not know ( reading drops it ) leaves none chosen, since
  // the language names the install folder.  A context the wizard does not offer is kept
  FLanguageCombo.ItemIndex := FLanguageCombo.Items.IndexOf( KnownTemplateLanguage( rTemplate.Language ) );

  if rTemplate.Context = '' then
    FContextCombo.ItemIndex := 0
  else
  begin
    if FContextCombo.Items.IndexOf( rTemplate.Context ) < 0 then FContextCombo.Items.Add( rTemplate.Context );
    FContextCombo.ItemIndex := FContextCombo.Items.IndexOf( rTemplate.Context );
  end;

  FDelimiterEdit.Text := rTemplate.Delimiter;
  FDelimiter        := rTemplate.Delimiter;
  FDelimiterEdit.OnExit := DelimiterExit;
  FCodeMemo.Text    := rTemplate.Code;
  FPoints           := Copy( rTemplate.Points );
  FScripts          := Copy( rTemplate.Scripts );
  FillPointsCombo;
  FillScriptList;

end;

procedure TCodeTemplateWizardForm.FillPointsCombo;
begin

  FPointsCombo.Items.BeginUpdate;
  try
    FPointsCombo.Items.Clear;
    FPointsCombo.Items.Add( cAddPointItem );
    FPointsCombo.Items.Add( 'end (the caret)' );
    FPointsCombo.Items.Add( '* (an indent)' );
    FPointsCombo.Items.Add( 'selected (the selection)' );
    for var rPoint in FPoints do
      FPointsCombo.Items.Add( rPoint.Name );
  finally
    FPointsCombo.Items.EndUpdate;
  end;
  FPointsCombo.ItemIndex := 0;

end;

procedure TCodeTemplateWizardForm.FillScriptList;
begin

  FScriptList.Items.BeginUpdate;
  try
    FScriptList.Items.Clear;
    for var rScript in FScripts do
      FScriptList.Items.Add( rScript.Summary );
  finally
    FScriptList.Items.EndUpdate;
  end;

end;

function TCodeTemplateWizardForm.Gather: TCodeTemplate;
begin

  Result            := TCodeTemplate.New;
  Result.Name       := Trim( FNameEdit.Text );
  Result.Author     := Trim( FAuthorEdit.Text );
  Result.Description := Trim( FDescriptionMemo.Text );
  Result.Surround   := FSurround.Checked;
  Result.Inplace    := FInplace.Checked;
  if FInvoke.ItemIndex >= 0 then
    Result.Invoke   := TCodeTemplateInvoke( FInvoke.ItemIndex )
  else
  begin
    Result.Invoke   := ctiAsRead;
    Result.InvokeAsRead := FContext.Template.InvokeAsRead;
  end;

  Result.Language   := FLanguageCombo.Text;
  if FContextCombo.ItemIndex > 0 then
    Result.Context  := FContextCombo.Text
  else
    Result.Context  := '';

  // The delimiter the code uses; a new one typed but not yet applied is not
  Result.Delimiter  := FDelimiter;
  Result.Code       := FCodeMemo.Text;
  Result.Points     := Copy( FPoints );
  Result.Scripts    := Copy( FScripts );

end;

function TCodeTemplateWizardForm.InstallFolder: string;
begin

  if KnownTemplateLanguage( FLanguageCombo.Text ) = '' then
    Result          := ''
  else
    Result          := UserCodeTemplatesFolder( FContext.DocumentsFolder, FLanguageCombo.Text );

end;

function TCodeTemplateWizardForm.EditedFileChanged: Boolean;
begin

  Result            := ( FContext.EditedFile <> '' ) and
    not TFileSnapshot.Take( FContext.EditedFile ).SameAs( FContext.EditedState );

end;

function TCodeTemplateWizardForm.Ask( const AText: string; const AType: TMsgDlgType ): Boolean;
begin

  Result            := ShowThemedBox( cBoxCaption, AText, AType, [ mbYes, mbNo ], mbNo, FContext.Themer ) = mrYes;

end;

procedure TCodeTemplateWizardForm.Tell( const AText: string; const AType: TMsgDlgType );
begin

  ShowThemedBox( cBoxCaption, AText, AType, [ mbOK ], mbOK, FContext.Themer );

end;

/// <summary>Says the template was not written, and why; the wizard stays open to try again.</summary>
/// <param name="AError">The refusal or failure.</param>
procedure TCodeTemplateWizardForm.TellNotWritten( const AError: Exception );
begin

  Tell( 'Code Template Wizard could not write the template.' + sLineBreak + sLineBreak + AError.Message, mtError );

end;

procedure TCodeTemplateWizardForm.ShowPage( const AIndex: Integer );
begin

  FPage             := AIndex;
  for var iI := Low( FPages ) to High( FPages ) do
    FPages[ iI ].Visible := iI = AIndex;
  FTitle.Caption    := cPageTitles[ AIndex ];
  FInstruction.Caption := cPageInstructions[ AIndex ];
  FBack.Enabled     := AIndex > Low( FPages );
  FNext.Enabled     := AIndex < High( FPages );

  if AIndex = High( FPages ) then
  begin
    try
      FPreview.Text := CodeTemplateToXml( Gather );
    except
      // A control character typed or pasted in: shown here, refused again by Finish
      on E: ECodeTemplateError do
        FPreview.Text := E.Message;
    end;
    var sFolder     := '';
    try
      sFolder       := InstallFolder;
    except
      // A Documents folder the path routines refuse: said here, and refused again by Install
      on E: ECodeTemplateError do sFolder := '';
      on E: EArgumentException do sFolder := '';
      on E: ENotSupportedException do sFolder := '';
      on E: EPathTooLongException do sFolder := '';
    end;
    if sFolder = '' then
      FInstallTarget.Caption := 'Install writes to the IDE''s folder for the template''s language (choose one first).'
    else
      FInstallTarget.Caption := 'Install writes to ' + sFolder;
  end;

  case AIndex of
    0:
      ActiveControl := FNameEdit;
    1:
      ActiveControl := FCodeMemo;
    2:
      ActiveControl := FScriptMemo;
    3:
      ActiveControl := FPreview;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'The wizard has no page %d', [ AIndex ] );
  end;

end;

procedure TCodeTemplateWizardForm.BackClick( Sender: TObject );
begin

  // An accelerator key moves on without the delimiter edit losing the focus
  if ApplyDelimiter then ShowPage( FPage - 1 );

end;

procedure TCodeTemplateWizardForm.NextClick( Sender: TObject );
begin

  if not ApplyDelimiter then Exit;

  // The only way on from the Scripts page, so a script typed but not added cannot be lost silently
  if ( FPage = cScriptsPage ) and ( not SettleScript ) then Exit;

  ShowPage( FPage + 1 );

end;

procedure TCodeTemplateWizardForm.CancelClick( Sender: TObject );
begin

  Close;

end;

/// <summary>Esc acts as Cancel wherever the focus is: closing asks first when there are changes.  A dropped-down list
/// keeps Esc to close itself.</summary>
/// <param name="Sender">The wizard.</param>
/// <param name="Key">The key; cleared when it is taken.</param>
/// <param name="Shift">The shift state.</param>
procedure TCodeTemplateWizardForm.FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
begin

  if ( Key <> VK_ESCAPE ) or ( Shift <> [ ] ) then Exit;
  if ( ActiveControl is TCustomComboBox ) and TCustomComboBox( ActiveControl ).DroppedDown then Exit;
  Key               := 0;
  Close;

end;

procedure TNewPointForm.FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
begin

  if ( Key <> VK_ESCAPE ) or ( Shift <> [ ] ) then Exit;
  Key               := 0;
  ModalResult       := mrCancel;

end;

procedure TCodeTemplateWizardForm.NameChange( Sender: TObject );
begin

  if FFileNameTyped then Exit;

  FSettingFileName  := True;
  try
    FFileNameEdit.Text := CodeTemplateFileName( FNameEdit.Text );
  finally
    FSettingFileName := False;
  end;

end;

procedure TCodeTemplateWizardForm.FileNameChange( Sender: TObject );
begin

  if not FSettingFileName then FFileNameTyped := Trim( FFileNameEdit.Text ) <> '';

end;

procedure TCodeTemplateWizardForm.BrowseClick( Sender: TObject );
begin

  var oDialog       := TFileOpenDialog.Create( Self );
  try
    oDialog.Title   := 'Folder to save the template to';
    oDialog.Options := [ fdoPickFolders, fdoPathMustExist, fdoForceFileSystem ];
    if TDirectory.Exists( FFolderEdit.Text ) then oDialog.DefaultFolder := FFolderEdit.Text;
    if oDialog.Execute( Handle ) then FFolderEdit.Text := oDialog.FileName;
  finally
    oDialog.Free;
  end;

end;

procedure TCodeTemplateWizardForm.DelimiterExit( Sender: TObject );
begin

  ApplyDelimiter;

end;

function TCodeTemplateWizardForm.ApplyDelimiter: Boolean;
begin

  // XE Plus Pack's: the code's points follow a changed delimiter, but only its point tokens are rewritten, once, when
  // the edit is left ( not on every key, which rewrote half-typed delimiters through the code )
  var sNew          := FDelimiterEdit.Text;
  if sNew = FDelimiter then Exit( True );

  var saNames       : TArray<string>;
  for var rPoint in FPoints do
    saNames         := saNames + [ rPoint.Name ];

  var iScripts      := CountScriptsNamingPoints( Gather );
  var sCode         : string;
  var sProblem      : string;
  Result            := ChangeDelimiter( FCodeMemo.Text, FDelimiter, sNew, saNames, sCode, sProblem );
  if not Result then
  begin
    Tell( sProblem + '.  The delimiter stays ' + FDelimiter + '.', mtWarning );
    FDelimiterEdit.Text := FDelimiter;
    Exit;
  end;

  // Only when the code changes, so the memo keeps its undo and caret otherwise
  if sCode <> FCodeMemo.Text then
  begin
    var iCaret      := FCodeMemo.SelStart;
    FCodeMemo.Text  := sCode;
    FCodeMemo.SelStart := iCaret;
  end;
  var sOld          := FDelimiter;
  FDelimiter        := sNew;
  if iScripts > 0 then
    Tell( Format( 'The code''s points now use %s.  The template''s scripts were not changed: %d of them name points ' +
      'with %s.  Check that they still work, and write them again if they do not.', [ sNew, iScripts, sOld ] ),
      mtInformation );

end;

procedure TCodeTemplateWizardForm.InsertPointClick( Sender: TObject );
begin

  var rTemplate     := Gather;
  if rTemplate.Delimiter = '' then
  begin
    Tell( 'Give the template a delimiter before inserting points.', mtWarning );
    ActiveControl   := FDelimiterEdit;
    Exit;
  end;

  var sName         : string;
  case FPointsCombo.ItemIndex of
    -1:
      Exit;
    0:
      begin
        var oForm   := TNewPointForm.CreateFor( rTemplate, FContext.Themer );
        try
          if Assigned( FContext.Themer ) then FContext.Themer( oForm );
          if oForm.ShowModal <> mrOk then Exit;
          var rPoint := oForm.Point;
          FPoints   := WithPoint( FPoints, rPoint );
          sName     := rPoint.Name;
        finally
          oForm.Free;
        end;
        FillPointsCombo;
      end;
    1..3:
      sName         := cBuiltInPoints[ FPointsCombo.ItemIndex - 1 ];
  else
    sName           := FPoints[ FPointsCombo.ItemIndex - cFirstUserPoint ].Name;
  end;

  FCodeMemo.SelLength := 0;
  FCodeMemo.SelText := rTemplate.PointToken( sName );
  ActiveControl     := FCodeMemo;

end;

procedure TCodeTemplateWizardForm.RemovePointClick( Sender: TObject );
begin

  var iIndex        := FPointsCombo.ItemIndex - cFirstUserPoint;
  if iIndex < 0 then
  begin
    Tell( 'Choose one of the template''s own points to remove.', mtInformation );
    Exit;
  end;

  if not Ask( Format( 'Remove the point %s?  The code keeps any place it is used.', [ FPoints[ iIndex ].Name ] ),
    mtConfirmation ) then
    Exit;
  Delete( FPoints, iIndex, 1 );
  FillPointsCombo;

end;

procedure TCodeTemplateWizardForm.InsertFunctionClick( Sender: TObject );
begin

  if FFunctionCombo.ItemIndex < 0 then Exit;

  FScriptMemo.SelText := FFunctionCombo.Text;
  ActiveControl     := FScriptMemo;

end;

/// <summary>Adds the script typed to the template and clears the boxes, or says what it still needs.</summary>
/// <returns>True when it was added.</returns>
function TCodeTemplateWizardForm.AddScript: Boolean;
begin

  var eEvents       : TScriptEvents := [ ];
  for var eEvent := Low( TScriptEvent ) to High( TScriptEvent ) do
    if FEventChecks[ eEvent ].Checked then Include( eEvents, eEvent );

  if ( Trim( FScriptMemo.Text ) = '' ) or ( eEvents = [ ] ) then
  begin
    Tell( 'A script needs its text and at least one moment it runs at.', mtWarning );
    Exit( False );
  end;

  // As typed: a script's spaces can matter
  FScripts          := FScripts + [ TCodeTemplateScript.New( FScriptLanguageCombo.Text, FScriptMemo.Text, eEvents ) ];
  FillScriptList;
  ClearScriptClick( nil );
  Result            := True;

end;

procedure TCodeTemplateWizardForm.AddScriptClick( Sender: TObject );
begin

  AddScript;

end;

/// <summary>Asks about a script typed but not added, on the way off the Scripts page: only an added one is written.  No
/// goes on without it, leaving it in its box.</summary>
/// <returns>False when the page is to be kept: the user cancelled, or the script could not be added.</returns>
function TCodeTemplateWizardForm.SettleScript: Boolean;
begin

  if Trim( FScriptMemo.Text ) = '' then Exit( True );

  case ShowThemedBox( cBoxCaption, 'The script you typed has not been added to the template.  Add it now?' + sLineBreak + sLineBreak +
    'No goes on without it.', mtConfirmation, [ mbYes, mbNo, mbCancel ], mbYes, FContext.Themer ) of
    mrYes:
      Result        := AddScript;
    mrNo:
      Result        := True;
  else
    // Cancel, or the box closed
    Result          := False;
  end;

end;

procedure TCodeTemplateWizardForm.ClearScriptClick( Sender: TObject );
begin

  for var eEvent := Low( TScriptEvent ) to High( TScriptEvent ) do
    FEventChecks[ eEvent ].Checked := False;
  FScriptMemo.Clear;
  ActiveControl     := FScriptMemo;

end;

procedure TCodeTemplateWizardForm.DeleteScriptClick( Sender: TObject );
begin

  var iIndex        := FScriptList.ItemIndex;
  if iIndex < 0 then Exit;

  if not Ask( 'Remove this script from the template?', mtConfirmation ) then Exit;

  Delete( FScripts, iIndex, 1 );
  FillScriptList;

end;

procedure TCodeTemplateWizardForm.InstallClick( Sender: TObject );
begin

  Finish( True );

end;

procedure TCodeTemplateWizardForm.SaveClick( Sender: TObject );
begin

  Finish( False );

end;

procedure TCodeTemplateWizardForm.Finish( const AInstall: Boolean );
begin

  if not ApplyDelimiter then Exit;

  var rTemplate     := Gather;
  var saProblems    := CodeTemplateProblems( rTemplate, FFileNameEdit.Text, FFolderEdit.Text, not AInstall );
  if Length( saProblems ) > 0 then
  begin
    Tell( 'The template needs more before it can be written:' + sLineBreak + sLineBreak +
      string.Join( sLineBreak, saProblems ), mtWarning );
    // To the page of the first one, where it can be put right
    if Length( CodeTemplateDetailsProblems( rTemplate, FFileNameEdit.Text, FFolderEdit.Text, not AInstall ) ) > 0 then
      ShowPage( cDetailsPage )
    else
      ShowPage( cCodePage );
    Exit;
  end;

  // Each refusal below leaves Finish, so these are set whenever they are read
  var sTarget       : string;
  var sFullTarget   : string;
  var bExists       : Boolean;
  try
    sTarget         := CodeTemplateTarget( AInstall, FContext.DocumentsFolder, rTemplate.Language, FFolderEdit.Text,
      FFileNameEdit.Text );
    sFullTarget     := TPath.GetFullPath( sTarget );
    bExists         := TFile.Exists( sFullTarget );
  except
    // A path Windows cannot take ( the checks above catch the folder and the file name; the rest is the path
    // routines' own refusal ): said, and the wizard stays open
    on E: ECodeTemplateError do begin TellNotWritten( E ); Exit; end;
    on E: EArgumentException do begin TellNotWritten( E ); Exit; end;
    on E: ENotSupportedException do begin TellNotWritten( E ); Exit; end;
    on E: EPathTooLongException do begin TellNotWritten( E ); Exit; end;
  end;

  // Changes in an editor can be neither kept nor merged once the file under them is another one
  if Assigned( FContext.HasUnsavedChanges ) and FContext.HasUnsavedChanges( sFullTarget ) then
  begin
    Tell( Format( '%s is open in the editor with changes not saved, so the template was not written.  Close the ' +
      'wizard and save or close that file, or write the template under another name.', [ sTarget ] ), mtWarning );
    Exit;
  end;

  var eDecision     := CodeTemplateWriteDecision( sFullTarget, FContext.EditedFile, bExists, Length( FContext.Dropped ),
    FDropAccepted, EditedFileChanged );
  if eDecision = twdAskDrop then
  begin
    // What the wizard does not keep is lost wherever the template is written: said once, before the first write
    if not Ask( Format( '%s holds things the Code Template Wizard does not keep.  The template you save will not have:',
      [ TPath.GetFileName( FContext.EditedFile ) ] ) + sLineBreak + sLineBreak + '- ' + string.Join( sLineBreak + '- ',
      FContext.Dropped ) + sLineBreak + sLineBreak + 'Save anyway?', mtWarning ) then
      Exit;
    FDropAccepted   := True;
    eDecision       := CodeTemplateWriteDecision( sFullTarget, FContext.EditedFile, bExists, Length( FContext.Dropped ),
      FDropAccepted, EditedFileChanged );
  end;

  case eDecision of
    twdWrite:
      ;
    twdAskReplace:
      if not Ask( Format( '%s already exists.  Replace it?', [ sTarget ] ), mtConfirmation ) then Exit;
    twdAskChanged:
      if not Ask( Format( '%s has been changed by another program, or the other IDE, since the wizard read it.  ' +
        'Replace it with your template?  That change will be lost.', [ sTarget ] ), mtWarning ) then
        Exit;
  else
    raise EArgumentOutOfRangeException.Create( 'Code Template Wizard: a write decision with no rule here' );
  end;

  try
    SaveCodeTemplate( rTemplate, sTarget );
  except
    // Read-only, locked, a full disk or a control character: said, and the wizard stays open to try again
    on E: ECodeTemplateError do begin TellNotWritten( E ); Exit; end;
    on E: EArgumentException do begin TellNotWritten( E ); Exit; end;
    on E: ENotSupportedException do begin TellNotWritten( E ); Exit; end;
    on E: EPathTooLongException do begin TellNotWritten( E ); Exit; end;
  end;

  // Written: the wizard closes as written whatever follows.  The details are remembered last; the rememberer reports
  // its own failure to save them
  FWritten          := sTarget;
  FInstalled        := AInstall;
  ModalResult       := mrOk;
  if Assigned( FContext.Reloader ) then FContext.Reloader( sFullTarget );
  if Assigned( FContext.Rememberer ) then
  begin
    var bRemember   : Boolean;
    var rSettings   := RememberedSettings( FContext.Remembered, rTemplate.Author, FFolderEdit.Text, AInstall,
      FContext.EditedFile <> '', bRemember );
    if bRemember then FContext.Rememberer( rSettings );
  end;

end;

procedure TCodeTemplateWizardForm.FormCloseQuery( Sender: TObject; var ACanClose: Boolean );
begin

  // Unchanged: the template, the file name, the folder, the delimiter typed and a script typed but not yet added
  if ( FWritten <> '' ) or ( SameCodeTemplate( Gather, FInitial ) and ( FFileNameEdit.Text = FInitialFileName ) and
    ( FFolderEdit.Text = FInitialFolder ) and ( FDelimiterEdit.Text = FDelimiter ) and
    ( Trim( FScriptMemo.Text ) = '' ) ) then
    Exit;

  ACanClose         := Ask( 'Close the Code Template Wizard?  The template has not been written, and your changes ' +
    'will be lost.', mtConfirmation );

end;

function ExecuteCodeTemplateWizard( const AContext: TCodeTemplateWizardContext ): Boolean;
begin

  var oForm         := TCodeTemplateWizardForm.CreateFor( AContext );
  try
    if Assigned( AContext.Themer ) then AContext.Themer( oForm );
    Result          := ( oForm.ShowModal = mrOk ) and ( oForm.FWritten <> '' );
    if not Result then Exit;

    if Assigned( AContext.Opener ) and oForm.FOpenInEditor.Checked then
      AContext.Opener( oForm.FWritten )
    else if oForm.FInstalled then
      ShowThemedBox( cBoxCaption, Format( 'The template is installed as %s.', [ oForm.FWritten ] ), mtInformation, [ mbOK ], mbOK,
        AContext.Themer )
    else
      ShowThemedBox( cBoxCaption, Format( 'The template is saved as %s.', [ oForm.FWritten ] ), mtInformation, [ mbOK ], mbOK,
        AContext.Themer );
  finally
    oForm.Free;
  end;

end;

end.
