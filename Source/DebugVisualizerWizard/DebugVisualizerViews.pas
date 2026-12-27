{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea: XE Plus Pack's Debug Visualizer Wizard ( JED Software, Jeremy        *}
{* North ).  The generated source follows Embarcadero's visualizer samples.   *}
{*                                                                            *}
{******************************************************************************}

unit DebugVisualizerViews;

/// <summary>
/// The Debug Visualizer Wizard's window, free of <c>ToolsAPI</c>: seven pages ( Type, Details, Class, Value Replacer
/// code, External Viewer code, Output, Summary ) built in code.  The feature unit ( <c>DebugVisualizerWizard</c> )
/// hands in the starting values and the host services through <see cref="TDebugVisualizerWizardContext"/>; the rules
/// are in <see cref="DebugVisualizerCore"/>.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Vcl.Forms,
  DebugVisualizerCore, GuideForms, ThemedDialogs;

type
  /// <summary>Themes the wizard and its message boxes.</summary>
  TDebugVisualizerThemer = TFormThemer;

  /// <summary>Which of some files the host has open ( the IDE's editor ), so they are not replaced under it.</summary>
  /// <param name="APaths">The files' full paths.</param>
  /// <returns>Those open, each with a note ( unsaved changes, say ).</returns>
  TDebugVisualizerOpenFiles = reference to function( const APaths: TArray<string> ): TArray<string>;

  /// <summary>What the Debug Visualizer Wizard starts from and the host services it calls.</summary>
  TDebugVisualizerWizardContext = record
    /// <summary>The values the pages start with ( the output folder, say ).</summary>
    Spec: TDebugVisualizerSpec;
    /// <summary>Themes the wizard and its dialogs; nil for none.</summary>
    Themer: TDebugVisualizerThemer;
    /// <summary>Names the files to be replaced that the host has open; nil when it has none open.</summary>
    OpenFiles: TDebugVisualizerOpenFiles;
  end;

  /// <summary>What the wizard wrote, for the host to open.</summary>
  TDebugVisualizerWizardResult = record
    /// <summary>The full paths of the units written ( the visualizer unit first; the frame's unit when there is
    /// one ).</summary>
    Units: TArray<string>;
    /// <summary>The package written; empty when none was asked for.</summary>
    PackageFile: string;
    /// <summary>Whether the user asked for the files to be opened in the IDE.</summary>
    OpenInIDE: Boolean;
  end;

/// <summary>Shows the Debug Visualizer Wizard ( XE Plus Pack's, as plain VCL ): pages Type, Details, Class, Value
/// Replacer code, External Viewer code and Output, with Back and Next ( a page the chosen type does not use is
/// skipped ), then a Summary listing the files, whose Finish writes them.  Every problem is listed before anything is
/// written and its page shown; a file that exists is replaced only when the user says so; a write that fails is
/// reported and the wizard stays open.  Closing with changes not written asks first.</summary>
/// <param name="AContext">What the wizard starts from, and the host services it calls.</param>
/// <param name="AResult">What was written.</param>
/// <returns>True when the files were written.</returns>
function ExecuteDebugVisualizerWizard( const AContext: TDebugVisualizerWizardContext;
  out AResult: TDebugVisualizerWizardResult ): Boolean;

implementation

uses
  Winapi.Windows, Winapi.Messages,
  System.Classes, System.SysUtils, System.IOUtils, System.Math, System.StrUtils, System.Types, System.UITypes,
  Vcl.Controls, Vcl.StdCtrls, Vcl.Buttons, Vcl.ExtCtrls, Vcl.Graphics, Vcl.Dialogs;

const
  /// <summary>The space round the edge of a page.</summary>
  cMargin           = 12;
  /// <summary>The width of the label column.</summary>
  cLabelWidth       = 120;
  /// <summary>The distance from one row's top to the next.</summary>
  cRowHeight        = 30;
  /// <summary>The least height a list or code box is given.</summary>
  cLeastHeight      = 40;
  /// <summary>The fixed-pitch font of the code boxes.</summary>
  cCodeFont         = 'Consolas';
  /// <summary>The wizard's caption, also its message boxes'.</summary>
  cCaption          = 'Debug Visualizer Wizard';
  /// <summary>The page indexes, in order.</summary>
  cPageType         = 0;
  cPageDetails      = 1;
  cPageClass        = 2;
  cPageReplacer     = 3;
  cPageViewer       = 4;
  cPageOutput       = 5;
  cPageSummary      = 6;
  /// <summary>Each page's title.</summary>
  cPageTitles       : array[ cPageType..cPageSummary ] of string = ( 'Visualizer type', 'Visualizer details', 'Class',
    'Value Replacer code', 'External Viewer code', 'Output', 'Finish the visualizer' );
  /// <summary>Each page's instruction, below its title.</summary>
  cPageInstructions : array[ cPageType..cPageSummary ] of string = (
    'Choose what the visualizer does.',
    'Name the visualizer as the IDE lists it (Tools > Options > Debugger > Visualizers).',
    'Name the class and list the types the visualizer handles.',
    'Write the body of GetReplacementValue (optional).',
    'Choose the viewer and write the body of Show (optional).',
    'Choose where the files go and whether a package is made.',
    'Check the files, then Finish writes them.' );
  /// <summary>The page each problem's section is on.</summary>
  cSectionPages     : array[ TVisualizerSection ] of Integer = ( cPageDetails, cPageClass, cPageReplacer, cPageViewer,
    cPageOutput );

type
  /// <summary>The wizard.</summary>
  TDebugVisualizerWizardForm = class( TGuideForm )
  protected
    /// <summary>Centres the wizard on the IDE's main window and keeps it inside that monitor's work area ( as the
    /// Code Template Wizard does: the VCL's own centring can leave the button row off the screen ).</summary>
    procedure DoShow; override;
    /// <summary>Fits the notes again: a new width wraps their text differently.</summary>
    procedure Resize; override;
  private
    FContext: TDebugVisualizerWizardContext;
    FPage: Integer;
    FPages: array[ cPageType..cPageSummary ] of TPanel;
    FTitle: TLabel;
    FInstruction: TLabel;
    FBack: TBitBtn;
    FNext: TBitBtn;
    FChanged: Boolean;
    /// <summary>The suggested names the user has edited: never filled in again.</summary>
    FEdited: TVisualizerNameFields;
    /// <summary>True while the wizard itself sets the fields, so its own changes count as no user's edit.</summary>
    FFilling: Boolean;
    FWritten: Boolean;
    FResult: TDebugVisualizerWizardResult;
    FKind: TRadioGroup;
    FNameEdit: TEdit;
    FDescriptionMemo: TMemo;
    FPrefixEdit: TEdit;
    FIdentifierEdit: TEdit;
    FMenuTextEdit: TEdit;
    FClassEdit: TEdit;
    FTypeEdit: TEdit;
    FAddType: TBitBtn;
    FTypeList: TListBox;
    FAllDescendants: TCheckBox;
    FReplacementMemo: TMemo;
    FCreateFrame: TCheckBox;
    FFrameEvaluates: TCheckBox;
    FShowMemo: TMemo;
    FFolderEdit: TEdit;
    FBaseNameEdit: TEdit;
    FCreateFolder: TCheckBox;
    FCreatePackage: TCheckBox;
    FPackageNameEdit: TEdit;
    FPackageDescriptionEdit: TEdit;
    FOpenInIDE: TCheckBox;
    FSummary: TMemo;
    /// <summary>The Type page's note.</summary>
    FKindNote: TLabel;
    /// <summary>The Details page's note.</summary>
    FDetailsNote: TLabel;
    /// <summary>The Class page's note, at the bottom of the page.</summary>
    FClassNote: TLabel;
    /// <summary>The Value Replacer page's note, above its code.</summary>
    FReplacerNote: TLabel;
    /// <summary>The External Viewer page's note, above its code.</summary>
    FViewerNote: TLabel;
    function AddLabel( const AParent: TWinControl; const ACaption: string; const ATop: Integer ): TLabel;
    /// <summary>Makes a page's wrapped note, as wide as the page.  <c>ArrangeNotes</c> gives it its height.</summary>
    /// <param name="AParent">The page.</param>
    /// <param name="ALeft">Its left edge.</param>
    /// <param name="ATop">Its top.</param>
    /// <param name="ACaption">Its text.</param>
    /// <returns>The note.</returns>
    function AddNote( const AParent: TWinControl; const ALeft, ATop: Integer; const ACaption: string ): TLabel;
    /// <summary>Gives a note the height its text needs in its font at the width it has.</summary>
    /// <param name="ANote">The note.</param>
    procedure FitNote( const ANote: TLabel );
    /// <summary>Fits every page's note to its text, and the control beside it to the room left.</summary>
    procedure ArrangeNotes;
    /// <summary>Fits the notes again when the wizard's font changes ( the IDE's theme can bring its own ).</summary>
    /// <param name="Message">The message.</param>
    procedure CMFontChanged( var Message: TMessage ); message CM_FONTCHANGED;
    function AddEdit( const AParent: TWinControl; const ACaption, AName: string; const ATop: Integer ): TEdit;
    /// <summary>Which suggested name a control holds.</summary>
    /// <param name="AControl">The control.</param>
    /// <param name="AField">The name it holds.</param>
    /// <returns>False when it holds none of them.</returns>
    function NameField( const AControl: TObject; out AField: TVisualizerNameField ): Boolean;
    /// <summary>Fills the suggested names still blank and never edited ( <c>SuggestUneditedNames</c> ), writing only
    /// the fields that rule changed.</summary>
    procedure FillSuggestedNames;
    function AddCheck( const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer ): TCheckBox;
    function AddButton( const AParent: TWinControl; const ACaption: string; const ALeft, ATop: Integer;
      const AClick: TNotifyEvent ): TBitBtn;
    function AddCodeMemo( const AParent: TWinControl; const ATop: Integer ): TMemo;
    procedure BuildTypePage;
    procedure BuildDetailsPage;
    procedure BuildClassPage;
    procedure BuildReplacerPage;
    procedure BuildViewerPage;
    procedure BuildOutputPage;
    procedure BuildSummaryPage;
    procedure LoadSpec( const ASpec: TDebugVisualizerSpec );
    /// <summary>Sets every field from a spec; called by <c>LoadSpec</c> with <c>FFilling</c> set.</summary>
    /// <param name="ASpec">The spec.</param>
    procedure LoadFields( const ASpec: TDebugVisualizerSpec );
    function Gather: TDebugVisualizerSpec;
    function PageUsed( const AIndex: Integer ): Boolean;
    procedure ShowPage( const AIndex: Integer );
    procedure UpdateEnabling;
    procedure FillSummary;
    procedure Finish;
    function Ask( const AText: string ): Boolean;
    procedure Tell( const AText: string; const AType: TMsgDlgType );
    procedure BackClick( Sender: TObject );
    procedure NextClick( Sender: TObject );
    procedure CancelClick( Sender: TObject );
    /// <summary>Esc closes the wizard from any control, as Cancel does.</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="Key">The key; cleared when it is taken.</param>
    /// <param name="Shift">The modifier keys.</param>
    procedure FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
    /// <summary>Says what a page still needs.</summary>
    /// <param name="APage">The page.</param>
    /// <returns>True when nothing is wrong on it; False when the user has been told.</returns>
    function PageComplete( const APage: Integer ): Boolean;
    procedure Changed( Sender: TObject );
    procedure OptionClick( Sender: TObject );
    procedure AddTypeClick( Sender: TObject );
    /// <summary>Adds the type in the box to the list and empties the box.  The box must hold a type that is not listed.
    /// </summary>
    /// <param name="AType">The type, trimmed.</param>
    procedure AddType( const AType: string );
    /// <summary>Makes Add the button Enter presses while a type is being typed, and Next otherwise.</summary>
    /// <param name="AInTypeBox">True while the box has the focus.</param>
    procedure ChooseDefaultButton( const AInTypeBox: Boolean );
    procedure TypeEditEnter( Sender: TObject );
    procedure TypeEditExit( Sender: TObject );
    procedure TypeEditChange( Sender: TObject );
    procedure RemoveTypeClick( Sender: TObject );
    procedure BrowseClick( Sender: TObject );
    procedure FormCloseQuery( Sender: TObject; var ACanClose: Boolean );
  public
    /// <summary>Builds the wizard for a context; nothing is shown.</summary>
    /// <param name="AContext">What it starts from.</param>
    constructor CreateFor( const AContext: TDebugVisualizerWizardContext );
  end;

/// <summary>A list as lines starting with a dash.</summary>
/// <param name="AItems">The items.</param>
/// <returns>The lines, without a final line break.</returns>
function DashList( const AItems: TArray<string> ): string;
begin

  Result            := '- ' + string.Join( sLineBreak + '- ', AItems );

end;

{ TDebugVisualizerWizardForm }

constructor TDebugVisualizerWizardForm.CreateFor( const AContext: TDebugVisualizerWizardContext );
begin

  inherited CreateNew( nil );
  FContext          := AContext;
  Caption           := 'New Debug Visualizer';
  BorderStyle       := bsSizeable;
  BorderIcons       := [ biSystemMenu, biMaximize ];
  // DoShow centres and places it
  Position          := poDesigned;
  ClientWidth       := 680;
  ClientHeight      := 540;
  Constraints.MinWidth := 600;
  Constraints.MinHeight := 500;
  OnCloseQuery      := FormCloseQuery;
  // A memo keeps Esc for itself, so the form takes it first
  KeyPreview        := True;
  OnKeyDown         := FormKeyDown;

  var oHeader       := TPanel.Create( Self );
  oHeader.Parent    := Self;
  oHeader.Align     := alTop;
  oHeader.Height    := 58;
  oHeader.BevelOuter := bvNone;
  FTitle            := TLabel.Create( Self );
  FTitle.Parent     := oHeader;
  FTitle.SetBounds( cMargin, 10, 600, 20 );
  FTitle.Font.Style := [ fsBold ];
  FTitle.Font.Size  := 11;
  FInstruction      := TLabel.Create( Self );
  FInstruction.Parent := oHeader;
  FInstruction.SetBounds( cMargin, 34, 640, 17 );

  var oButtons      := TPanel.Create( Self );
  oButtons.Parent   := Self;
  oButtons.Align    := alBottom;
  oButtons.Height   := 46;
  oButtons.BevelOuter := bvNone;
  var oCancel       := TBitBtn.Create( Self );
  oCancel.Parent    := oButtons;
  oCancel.SetBounds( oButtons.Width - 75 - cMargin, 10, 75, 25 );
  oCancel.Anchors   := [ akTop, akRight ];
  oCancel.Caption   := 'Cancel';
  oCancel.Cancel    := True;
  oCancel.OnClick   := CancelClick;
  FNext             := AddButton( oButtons, '&Next >', oCancel.Left - 75 - 16, 10, NextClick );
  FNext.Anchors     := [ akTop, akRight ];
  FNext.Default     := True;
  FBack             := AddButton( oButtons, '< &Back', FNext.Left - 75 - 4, 10, BackClick );
  FBack.Anchors     := [ akTop, akRight ];

  for var iI := Low( FPages ) to High( FPages ) do
  begin
    FPages[ iI ]    := TPanel.Create( Self );
    FPages[ iI ].Parent := Self;
    FPages[ iI ].Align := alClient;
    FPages[ iI ].BevelOuter := bvNone;
    FPages[ iI ].Visible := False;
  end;
  BuildTypePage;
  BuildDetailsPage;
  BuildClassPage;
  BuildReplacerPage;
  BuildViewerPage;
  BuildOutputPage;
  BuildSummaryPage;
  LoadSpec( FContext.Spec );
  // After loading, so only the user's own changes count for the close prompt
  FChanged          := False;
  ShowPage( cPageType );

end;

function TDebugVisualizerWizardForm.AddLabel( const AParent: TWinControl; const ACaption: string;
  const ATop: Integer ): TLabel;
begin

  Result            := TLabel.Create( Self );
  Result.Parent     := AParent;
  Result.SetBounds( cMargin, ATop + 3, cLabelWidth, 17 );
  Result.Caption    := ACaption;

end;

function TDebugVisualizerWizardForm.AddNote( const AParent: TWinControl; const ALeft, ATop: Integer;
  const ACaption: string ): TLabel;
begin

  Result            := TLabel.Create( Self );
  Result.Parent     := AParent;
  // AutoSize off: it would shrink the note to its longest line, and a later, wider window would not widen it again
  Result.AutoSize   := False;
  Result.SetBounds( ALeft, ATop, AParent.ClientWidth - ALeft - cMargin, Result.Height );
  Result.WordWrap   := True;
  Result.Caption    := ACaption;

end;

procedure TDebugVisualizerWizardForm.FitNote( const ANote: TLabel );
begin

  var rText         := Rect( 0, 0, ANote.Width, 0 );
  var hScreen       := GetDC( 0 );
  try
    var hOldFont    := SelectObject( hScreen, ANote.Font.Handle );
    try
      Winapi.Windows.DrawText( hScreen, PChar( ANote.Caption ), Length( ANote.Caption ), rText,
        DT_CALCRECT or DT_WORDBREAK or DT_NOPREFIX );
    finally
      SelectObject( hScreen, hOldFont );
    end;
  finally
    ReleaseDC( 0, hScreen );
  end;
  ANote.Height      := rText.Height;

end;

procedure TDebugVisualizerWizardForm.ArrangeNotes;

  // The code box takes the page below its note
  procedure PutBelow( const AMemo: TMemo; const ANote: TLabel );
  begin
    var iTop        := ANote.Top + ANote.Height + 6;
    AMemo.SetBounds( AMemo.Left, iTop, AMemo.Width, Max( cLeastHeight, AMemo.Parent.ClientHeight - iTop - cMargin ) );
  end;

begin

  // The font and the size are set before the pages are made; the summary's box is the last control
  if FSummary = nil then Exit;
  FitNote( FKindNote );
  FitNote( FDetailsNote );
  FitNote( FReplacerNote );
  PutBelow( FReplacementMemo, FReplacerNote );
  FitNote( FViewerNote );
  PutBelow( FShowMemo, FViewerNote );
  // From the bottom up: the note, the choice above it, then the list takes the rest
  FitNote( FClassNote );
  FClassNote.Top    := FClassNote.Parent.ClientHeight - cMargin - FClassNote.Height;
  FAllDescendants.Top := FClassNote.Top - FAllDescendants.Height - 4;
  FTypeList.Height  := Max( cLeastHeight, FAllDescendants.Top - cMargin - FTypeList.Top );

end;

procedure TDebugVisualizerWizardForm.CMFontChanged( var Message: TMessage );
begin

  inherited;
  ArrangeNotes;

end;

procedure TDebugVisualizerWizardForm.Resize;
begin

  inherited Resize;
  ArrangeNotes;

end;

function TDebugVisualizerWizardForm.AddEdit( const AParent: TWinControl; const ACaption, AName: string;
  const ATop: Integer ): TEdit;
begin

  var oLabel        := AddLabel( AParent, ACaption, ATop );
  Result            := TEdit.Create( Self );
  // Named, so a live test addresses each field by its name, never by its position among the edits.  Naming an edit
  // whose text equals its old name sets the text to the name: cleared before OnChange is set
  Result.Name       := AName;
  Result.Text       := '';
  Result.Parent     := AParent;
  Result.SetBounds( cMargin + cLabelWidth, ATop, AParent.ClientWidth - cLabelWidth - 2 * cMargin, 23 );
  Result.Anchors    := [ akLeft, akTop, akRight ];
  Result.OnChange   := Changed;
  oLabel.FocusControl := Result;

end;

function TDebugVisualizerWizardForm.AddCheck( const AParent: TWinControl; const ACaption: string; const ALeft,
  ATop: Integer ): TCheckBox;
begin

  Result            := TCheckBox.Create( Self );
  Result.Parent     := AParent;
  Result.SetBounds( ALeft, ATop, AParent.ClientWidth - ALeft - cMargin, 20 );
  Result.Anchors    := [ akLeft, akTop, akRight ];
  Result.Caption    := ACaption;
  Result.OnClick    := OptionClick;

end;

function TDebugVisualizerWizardForm.AddButton( const AParent: TWinControl; const ACaption: string;
  const ALeft, ATop: Integer; const AClick: TNotifyEvent ): TBitBtn;
begin

  Result            := TBitBtn.Create( Self );
  Result.Parent     := AParent;
  Result.SetBounds( ALeft, ATop, 75, 25 );
  Result.Caption    := ACaption;
  Result.OnClick    := AClick;

end;

function TDebugVisualizerWizardForm.AddCodeMemo( const AParent: TWinControl; const ATop: Integer ): TMemo;
begin

  Result            := TMemo.Create( Self );
  Result.Parent     := AParent;
  Result.SetBounds( cMargin, ATop, AParent.ClientWidth - 2 * cMargin, AParent.ClientHeight - ATop - cMargin );
  Result.Anchors    := [ akLeft, akTop, akRight, akBottom ];
  Result.Font.Name  := cCodeFont;
  Result.Font.Size  := 10;
  Result.WordWrap   := False;
  Result.ScrollBars := ssBoth;
  Result.WantTabs   := True;
  Result.OnChange   := Changed;

end;

procedure TDebugVisualizerWizardForm.DoShow;
begin

  inherited;

  CentreOnMainForm( Self );

end;

procedure TDebugVisualizerWizardForm.BuildTypePage;
begin

  var oPage         := FPages[ cPageType ];
  FKind             := TRadioGroup.Create( Self );
  FKind.Parent      := oPage;
  FKind.SetBounds( cMargin, cMargin, oPage.ClientWidth - 2 * cMargin, 100 );
  FKind.Anchors     := [ akLeft, akTop, akRight ];
  FKind.Caption     := ' The visualizer ';
  FKind.Items.Add( '&Value Replacer: shows its own text in place of the value' );
  FKind.Items.Add( '&External Viewer: shows the value in a window of its own' );
  FKind.Items.Add( 'Bot&h: a Value Replacer and an External Viewer' );
  FKind.OnClick     := OptionClick;
  FKindNote         := AddNote( oPage, cMargin, cMargin + 112, 'A Value Replacer changes what the Watches, Local ' +
    'Variables, Evaluate/Modify and the tooltips show for its types.  An External Viewer adds a command to those ' +
    'views that opens its own window.  The wizard writes a Delphi 13 unit, and can write the viewer''s frame and a ' +
    'design-only package to install.' );
  FKindNote.Anchors := [ akLeft, akTop, akRight ];

end;

procedure TDebugVisualizerWizardForm.BuildDetailsPage;
begin

  var oPage         := FPages[ cPageDetails ];
  var iTop          := cMargin;
  FNameEdit         := AddEdit( oPage, 'N&ame:', 'NameEdit', iTop );
  Inc( iTop, cRowHeight );
  var oLabel        := AddLabel( oPage, '&Description:', iTop );
  FDescriptionMemo  := TMemo.Create( Self );
  FDescriptionMemo.Parent := oPage;
  FDescriptionMemo.SetBounds( cMargin + cLabelWidth, iTop, oPage.ClientWidth - cLabelWidth - 2 * cMargin, 80 );
  FDescriptionMemo.Anchors := [ akLeft, akTop, akRight ];
  FDescriptionMemo.ScrollBars := ssVertical;
  FDescriptionMemo.OnChange := Changed;
  oLabel.FocusControl := FDescriptionMemo;
  Inc( iTop, 80 + 8 );
  FPrefixEdit       := AddEdit( oPage, 'Identifier &prefix:', 'PrefixEdit', iTop );
  Inc( iTop, cRowHeight );
  FIdentifierEdit   := AddEdit( oPage, '&Identifier:', 'IdentifierEdit', iTop );
  Inc( iTop, cRowHeight );
  FMenuTextEdit     := AddEdit( oPage, '&Menu text:', 'MenuTextEdit', iTop );
  Inc( iTop, cRowHeight );
  FDetailsNote      := AddNote( oPage, cMargin + cLabelWidth, iTop, 'The prefix and identifier make the key the ' +
    'IDE keeps the visualizer''s settings under: keep them unique (your company, say).  The menu text is the ' +
    'External Viewer''s command.' );
  FDetailsNote.Anchors := [ akLeft, akTop, akRight ];

end;

procedure TDebugVisualizerWizardForm.BuildClassPage;
begin

  var oPage         := FPages[ cPageClass ];
  var iTop          := cMargin;
  FClassEdit        := AddEdit( oPage, '&Class name:', 'ClassEdit', iTop );
  Inc( iTop, cRowHeight + 6 );
  FTypeEdit         := AddEdit( oPage, '&Type to add:', 'TypeEdit', iTop );
  FTypeEdit.Width   := FTypeEdit.Width - 75 - 6;
  FTypeEdit.OnEnter := TypeEditEnter;
  FTypeEdit.OnExit  := TypeEditExit;
  FTypeEdit.OnChange := TypeEditChange;
  FAddType          := AddButton( oPage, '&Add', FTypeEdit.Left + FTypeEdit.Width + 6, iTop - 1, AddTypeClick );
  FAddType.Anchors  := [ akTop, akRight ];
  Inc( iTop, cRowHeight );
  var oLabel        := AddLabel( oPage, '&Supported types:', iTop );
  FTypeList         := TListBox.Create( Self );
  FTypeList.Parent  := oPage;
  FTypeList.SetBounds( cMargin + cLabelWidth, iTop, oPage.ClientWidth - cLabelWidth - 2 * cMargin - 75 - 6,
    oPage.ClientHeight - iTop - 3 * cMargin - 70 );
  FTypeList.Anchors := [ akLeft, akTop, akRight, akBottom ];
  oLabel.FocusControl := FTypeList;
  var oRemove       := AddButton( oPage, '&Remove', FTypeList.Left + FTypeList.Width + 6, iTop, RemoveTypeClick );
  oRemove.Anchors   := [ akTop, akRight ];
  iTop              := oPage.ClientHeight - cMargin - 64;
  FAllDescendants   := AddCheck( oPage, 'Support all &descendants of the supported types', cMargin + cLabelWidth,
    iTop );
  FAllDescendants.Anchors := [ akLeft, akRight, akBottom ];
  FClassNote        := AddNote( oPage, cMargin + cLabelWidth, iTop + 24, 'Name each type as the debugger does ' +
    '(TStrings, TArray<Byte>).  An open generic type (TList<T>, TList<>) is reported to the debugger as one.' );
  FClassNote.Anchors := [ akLeft, akRight, akBottom ];

end;

procedure TDebugVisualizerWizardForm.BuildReplacerPage;
begin

  var oPage         := FPages[ cPageReplacer ];
  FReplacerNote     := AddNote( oPage, cMargin, cMargin, 'function GetReplacementValue(const Expression, ' +
    'TypeName, EvalResult: string): string;' + sLineBreak + 'Set Result to the text to show.  Left empty, it ' +
    'returns EvalResult unchanged.' );
  FReplacerNote.Anchors := [ akLeft, akTop, akRight ];
  FReplacementMemo  := AddCodeMemo( oPage, cMargin + 56 );

end;

procedure TDebugVisualizerWizardForm.BuildViewerPage;
begin

  var oPage         := FPages[ cPageViewer ];
  var iTop          := cMargin;
  FCreateFrame      := AddCheck( oPage, 'Create the viewer &frame (a dockable window showing the value)', cMargin,
    iTop );
  Inc( iTop, 24 );
  FFrameEvaluates   := AddCheck( oPage, 'Give the frame an &Evaluate method, to read more values from the process',
    cMargin + 20, iTop );
  Inc( iTop, 30 );
  FViewerNote       := AddNote( oPage, cMargin, iTop, 'function Show(const Expression, TypeName, EvalResult: ' +
    'string; SuggestedLeft, SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;' + sLineBreak +
    'Left empty, it shows the viewer frame.  Without the frame, write it yourself.' );
  FViewerNote.Anchors := [ akLeft, akTop, akRight ];
  FShowMemo         := AddCodeMemo( oPage, iTop + 56 );

end;

procedure TDebugVisualizerWizardForm.BuildOutputPage;
begin

  var oPage         := FPages[ cPageOutput ];
  var iTop          := cMargin;
  FFolderEdit       := AddEdit( oPage, '&Folder:', 'FolderEdit', iTop );
  FFolderEdit.Width := FFolderEdit.Width - 75 - 6;
  var oBrowse       := AddButton( oPage, 'Br&owse...', FFolderEdit.Left + FFolderEdit.Width + 6, iTop - 1,
    BrowseClick );
  oBrowse.Anchors   := [ akTop, akRight ];
  Inc( iTop, cRowHeight );
  FBaseNameEdit     := AddEdit( oPage, 'Fi&le name:', 'BaseNameEdit', iTop );
  Inc( iTop, cRowHeight );
  var oNote         := TLabel.Create( Self );
  oNote.Parent      := oPage;
  oNote.SetBounds( cMargin + cLabelWidth, iTop, oPage.ClientWidth - cLabelWidth - 2 * cMargin, 17 );
  oNote.Anchors     := [ akLeft, akTop, akRight ];
  oNote.Caption     := 'The units are <file name>Impl.pas and <file name>Frame.pas.';
  Inc( iTop, 24 );
  FCreateFolder     := AddCheck( oPage, '&Make the folder if it does not exist', cMargin + cLabelWidth, iTop );
  Inc( iTop, 30 );
  FCreatePackage    := AddCheck( oPage, 'Create a design-only &package holding the units', cMargin + cLabelWidth,
    iTop );
  Inc( iTop, 28 );
  FPackageNameEdit  := AddEdit( oPage, 'Pac&kage name:', 'PackageNameEdit', iTop );
  Inc( iTop, cRowHeight );
  FPackageDescriptionEdit := AddEdit( oPage, 'Package &description:', 'PackageDescriptionEdit', iTop );
  Inc( iTop, cRowHeight + 6 );
  FOpenInIDE        := AddCheck( oPage, 'Open in the &IDE when finished (the package joins the project group)',
    cMargin + cLabelWidth, iTop );

end;

procedure TDebugVisualizerWizardForm.BuildSummaryPage;
begin

  var oPage         := FPages[ cPageSummary ];
  FSummary          := TMemo.Create( Self );
  FSummary.Parent   := oPage;
  FSummary.SetBounds( cMargin, cMargin, oPage.ClientWidth - 2 * cMargin, oPage.ClientHeight - 2 * cMargin );
  FSummary.Anchors  := [ akLeft, akTop, akRight, akBottom ];
  FSummary.ReadOnly := True;
  // Enter is Finish's here
  FSummary.WantReturns := False;
  FSummary.ScrollBars := ssVertical;

end;

procedure TDebugVisualizerWizardForm.LoadSpec( const ASpec: TDebugVisualizerSpec );
begin

  FFilling          := True;
  try
    LoadFields( ASpec );
  finally
    FFilling        := False;
  end;
  FEdited           := [ ];

end;

procedure TDebugVisualizerWizardForm.LoadFields( const ASpec: TDebugVisualizerSpec );
begin

  FKind.ItemIndex   := Ord( ASpec.Kind );
  FNameEdit.Text    := ASpec.Name;
  FDescriptionMemo.Text := ASpec.Description;
  FPrefixEdit.Text  := ASpec.IdentifierPrefix;
  FIdentifierEdit.Text := ASpec.Identifier;
  FMenuTextEdit.Text := ASpec.MenuText;
  FClassEdit.Text   := ASpec.VisualizerClassName;
  FTypeList.Items.Clear;
  for var sType in ASpec.TypeNames do
    FTypeList.Items.Add( sType );
  FAllDescendants.Checked := ASpec.AllDescendants;
  FReplacementMemo.Text := ASpec.ReplacementCode;
  FCreateFrame.Checked := ASpec.CreateFrame;
  FFrameEvaluates.Checked := ASpec.FrameEvaluates;
  FShowMemo.Text    := ASpec.ShowCode;
  FFolderEdit.Text  := ASpec.Folder;
  FBaseNameEdit.Text := ASpec.BaseName;
  FCreateFolder.Checked := ASpec.CreateFolder;
  FCreatePackage.Checked := ASpec.CreatePackage;
  FPackageNameEdit.Text := ASpec.PackageName;
  FPackageDescriptionEdit.Text := ASpec.PackageDescription;
  FOpenInIDE.Checked := True;
  UpdateEnabling;

end;

function TDebugVisualizerWizardForm.Gather: TDebugVisualizerSpec;
begin

  Result            := TDebugVisualizerSpec.New;
  case FKind.ItemIndex of
    0: Result.Kind  := vkValueReplacer;
    1: Result.Kind  := vkExternalViewer;
    2: Result.Kind  := vkBoth;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'The wizard has no visualizer type %d', [ FKind.ItemIndex ] );
  end;
  Result.Name       := FNameEdit.Text;
  Result.Description := FDescriptionMemo.Text;
  Result.IdentifierPrefix := FPrefixEdit.Text;
  Result.Identifier := FIdentifierEdit.Text;
  Result.MenuText   := FMenuTextEdit.Text;
  Result.VisualizerClassName := FClassEdit.Text;
  Result.TypeNames  := FTypeList.Items.ToStringArray;
  Result.AllDescendants := FAllDescendants.Checked;
  Result.ReplacementCode := FReplacementMemo.Text;
  Result.CreateFrame := FCreateFrame.Checked;
  Result.FrameEvaluates := FFrameEvaluates.Checked;
  Result.ShowCode   := FShowMemo.Text;
  Result.Folder     := FFolderEdit.Text;
  Result.BaseName   := FBaseNameEdit.Text;
  Result.CreateFolder := FCreateFolder.Checked;
  Result.CreatePackage := FCreatePackage.Checked;
  Result.PackageName := FPackageNameEdit.Text;
  Result.PackageDescription := FPackageDescriptionEdit.Text;

end;

function TDebugVisualizerWizardForm.PageUsed( const AIndex: Integer ): Boolean;
begin

  case AIndex of
    cPageReplacer: Result := FKind.ItemIndex in [ 0, 2 ];
    cPageViewer: Result := FKind.ItemIndex in [ 1, 2 ];
  else
    Result          := True;
  end;

end;

procedure TDebugVisualizerWizardForm.UpdateEnabling;
begin

  FMenuTextEdit.Enabled := FKind.ItemIndex in [ 1, 2 ];
  FFrameEvaluates.Enabled := FCreateFrame.Checked;
  FPackageNameEdit.Enabled := FCreatePackage.Checked;
  FPackageDescriptionEdit.Enabled := FCreatePackage.Checked;

end;

procedure TDebugVisualizerWizardForm.ShowPage( const AIndex: Integer );
begin

  FPage             := AIndex;
  for var iI := Low( FPages ) to High( FPages ) do
    FPages[ iI ].Visible := iI = AIndex;
  FTitle.Caption    := cPageTitles[ AIndex ];
  FInstruction.Caption := cPageInstructions[ AIndex ];
  FBack.Enabled     := AIndex > cPageType;
  if AIndex = cPageSummary then
  begin
    FNext.Caption   := '&Finish';
    FillSummary;
  end
  else
    FNext.Caption   := '&Next >';

  case AIndex of
    cPageType: ActiveControl := FKind;
    cPageDetails: ActiveControl := FNameEdit;
    cPageClass: ActiveControl := FClassEdit;
    cPageReplacer: ActiveControl := FReplacementMemo;
    cPageViewer: ActiveControl := FShowMemo;
    cPageOutput: ActiveControl := FFolderEdit;
    cPageSummary: ActiveControl := FSummary;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'The wizard has no page %d', [ AIndex ] );
  end;
  // A page takes the window's size only while it is shown
  ArrangeNotes;

end;

procedure TDebugVisualizerWizardForm.FillSummary;
begin

  var rSpec         := Gather;
  var oLines        := TStringList.Create;
  try
    var raProblems  := DebugVisualizerProblems( rSpec );
    if Length( raProblems ) > 0 then
    begin
      oLines.Add( 'Finish cannot write the visualizer yet:' );
      oLines.Add( '' );
      for var rProblem in raProblems do
        oLines.Add( Format( '- %s (%s page)', [ rProblem.Text, cVisualizerSectionNames[ rProblem.Section ] ] ) );
    end
    else
    begin
      var sFolder   := Trim( rSpec.Folder );
      var raFiles   := GenerateDebugVisualizer( rSpec );
      var saExisting := ExistingVisualizerFiles( sFolder, raFiles );
      oLines.Add( 'Finish writes to ' + sFolder + ':' );
      if not TDirectory.Exists( sFolder ) then oLines.Add( '(the folder does not exist yet)' );
      oLines.Add( '' );
      for var rFile in raFiles do
        if IndexText( TPath.Combine( sFolder, rFile.FileName ), saExisting ) >= 0 then
          oLines.Add( '- ' + rFile.FileName + '  (replaces the file there)' )
        else
          oLines.Add( '- ' + rFile.FileName );
      oLines.Add( '' );
      oLines.Add( 'Visualizer: ' + Trim( rSpec.Name ) + ' (' + VisualizerIdentifier( rSpec ) + ')' );
      oLines.Add( 'Class: ' + Trim( rSpec.VisualizerClassName ) + ', for:' );
      for var sType in rSpec.TypeNames do
        if IsOpenGenericType( sType ) then
          oLines.Add( '- ' + sType + '  (generic: every type made from it)' )
        else
          oLines.Add( '- ' + sType );
      if not rSpec.CreatePackage then
        oLines.Add( 'No package: add the units to a design-only package of your own to install them.' );
    end;
    FSummary.Lines.Assign( oLines );
  finally
    oLines.Free;
  end;

end;

function TDebugVisualizerWizardForm.Ask( const AText: string ): Boolean;
begin

  Result            := ShowThemedBox( cCaption, AText, mtConfirmation, [ mbYes, mbNo ], mbNo, FContext.Themer ) = mrYes;

end;

procedure TDebugVisualizerWizardForm.Tell( const AText: string; const AType: TMsgDlgType );
begin

  ShowThemedBox( cCaption, AText, AType, [ mbOK ], mbOK, FContext.Themer );

end;

procedure TDebugVisualizerWizardForm.BackClick( Sender: TObject );
begin

  var iPage         := FPage - 1;
  while ( iPage > cPageType ) and not PageUsed( iPage ) do
    Dec( iPage );
  ShowPage( iPage );

end;

procedure TDebugVisualizerWizardForm.NextClick( Sender: TObject );
begin

  if FPage = cPageSummary then
  begin
    Finish;
    Exit;
  end;

  // Leaving the details: the names still blank and never edited are suggested from the visualizer's name
  if FPage = cPageDetails then FillSuggestedNames;
  // Leaving the types: one typed and not yet added belongs to the list ( one listed already is only taken out of the box )
  if FPage = cPageClass then
  begin
    var sType       := Trim( FTypeEdit.Text );
    if ( sType <> '' ) and ( FTypeList.Items.IndexOf( sType ) < 0 ) then
      AddType( sType )
    else
      FTypeEdit.Clear;
  end;
  if not PageComplete( FPage ) then Exit;

  var iPage         := FPage + 1;
  while ( iPage < cPageSummary ) and not PageUsed( iPage ) do
    Inc( iPage );
  ShowPage( iPage );

end;

procedure TDebugVisualizerWizardForm.CancelClick( Sender: TObject );
begin

  Close;

end;

procedure TDebugVisualizerWizardForm.FormKeyDown( Sender: TObject; var Key: Word; Shift: TShiftState );
begin

  if ( Key <> VK_ESCAPE ) or ( Shift <> [ ] ) then Exit;
  Key               := 0;
  Close;

end;

function TDebugVisualizerWizardForm.PageComplete( const APage: Integer ): Boolean;
begin

  for var eSection := Low( cSectionPages ) to High( cSectionPages ) do
    if cSectionPages[ eSection ] = APage then
    begin
      var saTexts   : TArray<string> := [ ];
      for var rProblem in DebugVisualizerPageProblems( Gather, eSection ) do
        saTexts     := saTexts + [ rProblem.Text ];
      if Length( saTexts ) = 0 then Continue;
      Tell( 'This page needs more before you go on:' + sLineBreak + sLineBreak + DashList( saTexts ), mtWarning );
      Exit( False );
    end;
  Result            := True;

end;

procedure TDebugVisualizerWizardForm.Changed( Sender: TObject );
begin

  FChanged          := True;
  // A suggested name the user has typed in, or cleared, is the user's: never filled in again
  var eField        : TVisualizerNameField;
  if ( not FFilling ) and NameField( Sender, eField ) then Include( FEdited, eField );

end;

function TDebugVisualizerWizardForm.NameField( const AControl: TObject; out AField: TVisualizerNameField ): Boolean;
begin

  Result            := True;
  if AControl = FIdentifierEdit then AField := nfIdentifier
  else if AControl = FClassEdit then AField := nfClass
  else if AControl = FBaseNameEdit then AField := nfBaseName
  else if AControl = FPackageNameEdit then AField := nfPackageName
  else if AControl = FPackageDescriptionEdit then AField := nfPackageDescription
  else Result := False;

end;

procedure TDebugVisualizerWizardForm.FillSuggestedNames;
begin

  // From the fields as shown, and back only into the fields the rule filled: every other field keeps its text
  var rShown        := Gather;
  var rFilled       := SuggestUneditedNames( rShown, FEdited );
  FFilling          := True;
  try
    if rFilled.Identifier <> rShown.Identifier then FIdentifierEdit.Text := rFilled.Identifier;
    if rFilled.VisualizerClassName <> rShown.VisualizerClassName then FClassEdit.Text := rFilled.VisualizerClassName;
    if rFilled.BaseName <> rShown.BaseName then FBaseNameEdit.Text := rFilled.BaseName;
    if rFilled.PackageName <> rShown.PackageName then FPackageNameEdit.Text := rFilled.PackageName;
    if rFilled.PackageDescription <> rShown.PackageDescription then
      FPackageDescriptionEdit.Text := rFilled.PackageDescription;
  finally
    FFilling        := False;
  end;

end;

procedure TDebugVisualizerWizardForm.OptionClick( Sender: TObject );
begin

  FChanged          := True;
  UpdateEnabling;

end;

procedure TDebugVisualizerWizardForm.AddTypeClick( Sender: TObject );
begin

  var sType         := Trim( FTypeEdit.Text );
  if sType = '' then Exit;

  if FTypeList.Items.IndexOf( sType ) >= 0 then
  begin
    Tell( Format( '%s is listed already.', [ sType ] ), mtInformation );
    Exit;
  end;
  AddType( sType );
  ActiveControl     := FTypeEdit;

end;

procedure TDebugVisualizerWizardForm.AddType( const AType: string );
begin

  FTypeList.Items.Add( AType );
  FTypeEdit.Clear;
  FChanged          := True;

end;

procedure TDebugVisualizerWizardForm.ChooseDefaultButton( const AInTypeBox: Boolean );
begin

  var bAdd          := AInTypeBox and ( Trim( FTypeEdit.Text ) <> '' );
  FAddType.Default  := bAdd;
  FNext.Default     := not bAdd;

end;

procedure TDebugVisualizerWizardForm.TypeEditEnter( Sender: TObject );
begin

  ChooseDefaultButton( True );

end;

procedure TDebugVisualizerWizardForm.TypeEditExit( Sender: TObject );
begin

  ChooseDefaultButton( False );

end;

procedure TDebugVisualizerWizardForm.TypeEditChange( Sender: TObject );
begin

  Changed( Sender );
  ChooseDefaultButton( ActiveControl = FTypeEdit );

end;

procedure TDebugVisualizerWizardForm.RemoveTypeClick( Sender: TObject );
begin

  var iIndex        := FTypeList.ItemIndex;
  if iIndex < 0 then Exit;

  FTypeList.Items.Delete( iIndex );
  FChanged          := True;

end;

procedure TDebugVisualizerWizardForm.BrowseClick( Sender: TObject );
begin

  var oDialog       := TFileOpenDialog.Create( Self );
  try
    oDialog.Title   := 'Folder for the visualizer''s files';
    oDialog.Options := [ fdoPickFolders, fdoPathMustExist, fdoForceFileSystem ];
    if TDirectory.Exists( FFolderEdit.Text ) then oDialog.DefaultFolder := FFolderEdit.Text;
    if oDialog.Execute( Handle ) then FFolderEdit.Text := oDialog.FileName;
  finally
    oDialog.Free;
  end;

end;

procedure TDebugVisualizerWizardForm.Finish;
begin

  var rSpec         := Gather;
  var raProblems    := DebugVisualizerProblems( rSpec );
  if Length( raProblems ) > 0 then
  begin
    var saTexts     : TArray<string> := [ ];
    for var rProblem in raProblems do
      saTexts       := saTexts + [ Format( '%s (%s page)', [ rProblem.Text,
        cVisualizerSectionNames[ rProblem.Section ] ] ) ];
    Tell( 'The visualizer needs more before it can be written:' + sLineBreak + sLineBreak + DashList( saTexts ),
      mtWarning );
    ShowPage( cSectionPages[ raProblems[ 0 ].Section ] );
    Exit;
  end;

  var sFolder       := Trim( rSpec.Folder );
  // XE Plus Pack went on to write into a folder it had just said was missing: here it stops
  if ( not TDirectory.Exists( sFolder ) ) and not rSpec.CreateFolder then
  begin
    Tell( Format( 'The folder %s does not exist.  Make it, or tick "Make the folder if it does not exist".',
      [ sFolder ] ), mtWarning );
    ShowPage( cPageOutput );
    Exit;
  end;

  var sKept         := '';
  if rSpec.CreatePackage then
  begin
    var sProblem    := PackageProjectProblem( sFolder, rSpec.PackageName );
    if sProblem <> '' then
    begin
      Tell( sProblem, mtWarning );
      ShowPage( cPageOutput );
      Exit;
    end;
    sKept           := KeptPackageProject( sFolder, rSpec.PackageName );
    if sKept <> '' then
      sKept         := sLineBreak + sLineBreak + sKept + ' is not replaced: it may still list the units the package ' +
        'held before.';
  end;

  var raFiles       := GenerateDebugVisualizer( rSpec );
  var saExisting    := ExistingVisualizerFiles( sFolder, raFiles );
  if ( Length( saExisting ) > 0 ) and not Ask( 'These files exist already:' + sLineBreak + sLineBreak +
    DashList( saExisting ) + sKept + sLineBreak + sLineBreak + 'Replace them?' ) then
    Exit;

  // Replaced under an open editor, the file would be saved back over ( or the edits lost ): close it first
  if ( Length( saExisting ) > 0 ) and Assigned( FContext.OpenFiles ) then
  begin
    var saOpen      := FContext.OpenFiles( saExisting );
    if Length( saOpen ) > 0 then
    begin
      Tell( 'These files are open in the IDE.  Close them (saving or discarding your changes) and click Finish ' +
        'again:' + sLineBreak + sLineBreak + DashList( saOpen ), mtWarning );
      Exit;
    end;
  end;

  var saLeftOver    : TArray<string>;
  try
    saLeftOver      := WriteVisualizerFiles( sFolder, raFiles, rSpec.CreateFolder );
  except
    // Read-only, locked, a full disk, a folder that cannot be made: said, and the wizard stays open to try again
    on E: EDebugVisualizerError do
    begin
      Tell( 'The Debug Visualizer Wizard could not write the files.' + sLineBreak + sLineBreak + E.Message, mtError );
      Exit;
    end;
  end;
  if Length( saLeftOver ) > 0 then
    Tell( 'The files are written, but these copies of the files they replaced could not be deleted; delete them ' +
      'yourself:' + sLineBreak + sLineBreak + DashList( saLeftOver ), mtWarning );

  FResult           := Default( TDebugVisualizerWizardResult );
  FResult.Units     := [ TPath.Combine( sFolder, VisualizerUnitName( rSpec ) + '.pas' ) ];
  if GeneratesFrame( rSpec ) then
    FResult.Units   := FResult.Units + [ TPath.Combine( sFolder, FrameUnitName( rSpec ) + '.pas' ) ];
  if rSpec.CreatePackage then FResult.PackageFile := TPath.Combine( sFolder, Trim( rSpec.PackageName ) + '.dpk' );
  FResult.OpenInIDE := FOpenInIDE.Checked;
  FWritten          := True;
  ModalResult       := mrOk;

end;

procedure TDebugVisualizerWizardForm.FormCloseQuery( Sender: TObject; var ACanClose: Boolean );
begin

  if FWritten or not FChanged then Exit;

  ACanClose         := Ask( 'Close the Debug Visualizer Wizard?  Nothing has been written, and your changes will be ' +
    'lost.' );

end;

function ExecuteDebugVisualizerWizard( const AContext: TDebugVisualizerWizardContext;
  out AResult: TDebugVisualizerWizardResult ): Boolean;
begin

  AResult           := Default( TDebugVisualizerWizardResult );
  var oForm         := TDebugVisualizerWizardForm.CreateFor( AContext );
  try
    if Assigned( AContext.Themer ) then AContext.Themer( oForm );
    Result          := ( oForm.ShowModal = mrOk ) and oForm.FWritten;
    if Result then AResult := oForm.FResult;
  finally
    oForm.Free;
  end;

end;

end.
