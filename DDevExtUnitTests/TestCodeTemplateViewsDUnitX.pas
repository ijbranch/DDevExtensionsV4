{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestCodeTemplateViewsDUnitX;

/// <summary>
/// Tests of the Code Template Wizard's window ( <c>CodeTemplateViews</c> ), driven without showing it: the wizard hands
/// each window to its themer just before it is shown, so the tests work on the wizard there and stop it with an
/// exception.  A question the wizard asks is stopped the same way, its text kept.
/// </summary>

interface

uses
  System.SysUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Buttons,
  DUnitX.TestFramework,
  CodeTemplateCore;

type
  /// <summary>Tests of the Code Template Wizard's window.</summary>
  [ TestFixture ]
  TTestCodeTemplateViews = class
  private
    /// <summary>The scripts the wizard's template starts with; none unless a test sets them.</summary>
    FScripts: TArray<TCodeTemplateScript>;
    /// <summary>Builds the wizard for a new template, runs a step on it unshown and frees it.</summary>
    /// <param name="AStep">What to do with the wizard.</param>
    /// <exception cref="EWizardStopped">Raised and handled here: it ends the wizard before it is shown.</exception>
    /// <exception cref="EQuestionAsked">The wizard asked something.</exception>
    procedure WithWizard( const AStep: TProc<TCustomForm> );
    /// <summary>The wizard's button with a caption.</summary>
    /// <param name="AForm">The wizard.</param>
    /// <param name="ACaption">The caption, its accelerator mark left out.</param>
    /// <returns>The button; the test fails when there is none.</returns>
    function ButtonOf( const AForm: TCustomForm; const ACaption: string ): TBitBtn;
    /// <summary>Clicks a button and returns the question or message it brought up.</summary>
    /// <param name="AButton">The button.</param>
    /// <returns>The text; empty when none came up.</returns>
    function ClickAndRead( const AButton: TBitBtn ): string;
    /// <summary>The script box: the memo that can be edited on the page now visible.</summary>
    /// <param name="AForm">The wizard, on its Scripts page.</param>
    /// <returns>The box.</returns>
    function VisibleMemo( const AForm: TCustomForm ): TMemo;
  public
    /// <summary>Proves no accelerator key is used twice on any page, the Back and Next buttons every page shows
    /// included: Alt+N on the Name box went to the next page instead, because Next had the same letter.</summary>
    [ Test ]
    procedure Accelerators_UniqueOnEveryPage;
    /// <summary>Proves Next on the Scripts page asks about a script typed but not added, and stays there until it is
    /// answered, where it used to go on and write the template without it; and asks nothing with the box empty.
    /// </summary>
    [ Test ]
    procedure Next_AsksAboutAScriptNotAdded;
    /// <summary>Proves Add Script with no moment ticked says what is missing and keeps the script typed.</summary>
    [ Test ]
    procedure AddScript_NeedsAMoment;
    /// <summary>Proves a changed delimiter says when the template's scripts name points with the old one, which the
    /// wizard leaves as they are, and that the code's own points are rewritten all the same.</summary>
    [ Test ]
    procedure Delimiter_SaysScriptsKeepTheOldOne;
    /// <summary>Proves the install folder's ampersands are shown: a Documents path can hold one, and it is no
    /// accelerator mark.</summary>
    [ Test ]
    procedure InstallTarget_ShowsAnAmpersand;
  end;

implementation

uses
  System.Classes, Vcl.ExtCtrls, Vcl.Menus,
  CodeTemplateViews;

type
  /// <summary>Stops the wizard before it is shown.</summary>
  EWizardStopped = class( Exception );
  /// <summary>Stops a question before it is shown; its message is the question's text.</summary>
  EQuestionAsked = class( Exception );

/// <summary>Lists the accelerators of a control's children, with each repeat noted.</summary>
/// <param name="AParent">The control.</param>
/// <param name="AKeys">The accelerators so far.</param>
/// <param name="ARepeats">The captions whose accelerator was there already.</param>
procedure Collect( const AParent: TWinControl; var AKeys, ARepeats: string );
begin
  for var I := 0 to AParent.ControlCount - 1 do
  begin
    var Control   := AParent.Controls[ I ];
    var Caption   := '';
    if Control is TLabel then
      Caption     := TLabel( Control ).Caption
    else if Control is TBitBtn then
      Caption     := TBitBtn( Control ).Caption
    else if Control is TCheckBox then
      Caption     := TCheckBox( Control ).Caption
    else if Control is TRadioButton then
      Caption     := TRadioButton( Control ).Caption;
    var Key       := UpperCase( GetHotkey( Caption ) );
    if Key <> '' then
    begin
      if AKeys.Contains( Key ) then
        ARepeats  := ARepeats + Caption + '; ';
      AKeys       := AKeys + Key;
    end;
    if Control is TWinControl then
      Collect( TWinControl( Control ), AKeys, ARepeats );
  end;
end;

procedure TTestCodeTemplateViews.WithWizard( const AStep: TProc<TCustomForm> );
begin
  var Context       := Default( TCodeTemplateWizardContext );
  Context.Template  := TCodeTemplate.New;
  Context.Template.Code := '|end|';
  Context.Template.Scripts := FScripts;
  var Wizard        : TCustomForm := nil;
  Context.Themer    :=
    procedure( const AForm: TCustomForm )
    begin
      if Wizard <> nil then
        raise EQuestionAsked.Create( ( AForm.FindComponent( 'Message' ) as TLabel ).Caption );
      Wizard        := AForm;
      AStep( AForm );
      raise EWizardStopped.Create( 'done' );
    end;
  try
    Assert.WillRaise(
      procedure
      begin
        ExecuteCodeTemplateWizard( Context );
      end, EWizardStopped );
  finally
    // The context and its themer hold each other
    Context.Themer  := nil;
    FScripts        := nil;
  end;
end;

function TTestCodeTemplateViews.ButtonOf( const AForm: TCustomForm; const ACaption: string ): TBitBtn;
begin
  Result            := nil;
  for var I := 0 to AForm.ComponentCount - 1 do
    if ( AForm.Components[ I ] is TBitBtn ) and ( StripHotkey( TBitBtn( AForm.Components[ I ] ).Caption ) = ACaption )
    then
      Result        := TBitBtn( AForm.Components[ I ] );
  Assert.IsNotNull( Result, ACaption );
end;

function TTestCodeTemplateViews.ClickAndRead( const AButton: TBitBtn ): string;
begin
  Result            := '';
  try
    AButton.Click;
  except
    on E: EQuestionAsked do
      Result        := E.Message;
  end;
end;

function TTestCodeTemplateViews.VisibleMemo( const AForm: TCustomForm ): TMemo;
begin
  Result            := nil;
  for var I := 0 to AForm.ComponentCount - 1 do
    if ( AForm.Components[ I ] is TMemo ) and TMemo( AForm.Components[ I ] ).Parent.Visible then
      Result        := TMemo( AForm.Components[ I ] );
  Assert.IsNotNull( Result );
end;

procedure TTestCodeTemplateViews.Accelerators_UniqueOnEveryPage;
begin
  WithWizard(
    procedure( AForm: TCustomForm )
    begin
      var Pages     := 0;
      for var I := 0 to AForm.ControlCount - 1 do
        if ( AForm.Controls[ I ] is TPanel ) and ( AForm.Controls[ I ].Align = alClient ) then
        begin
          Inc( Pages );
          var Keys  := '';
          var Repeats := '';
          Collect( ButtonOf( AForm, 'Next >' ).Parent, Keys, Repeats );
          Assert.AreEqual( 2, Length( Keys ), 'Back and Next' );
          Collect( TPanel( AForm.Controls[ I ] ), Keys, Repeats );
          Assert.IsTrue( Length( Keys ) > 2, 'the page has accelerators' );
          Assert.AreEqual( '', Repeats, 'used twice on page ' + Pages.ToString + ' ( ' + Keys + ' )' );
        end;
      Assert.AreEqual( 4, Pages );
    end );
end;

procedure TTestCodeTemplateViews.Next_AsksAboutAScriptNotAdded;
begin
  WithWizard(
    procedure( AForm: TCustomForm )
    begin
      var Next      := ButtonOf( AForm, 'Next >' );
      var Scripts   := ButtonOf( AForm, 'Add Script' ).Parent;
      var Summary   := ButtonOf( AForm, 'Install and Finish' ).Parent;
      Next.Click;
      Next.Click;
      Assert.IsTrue( Scripts.Visible, 'on the Scripts page' );
      VisibleMemo( AForm ).Text := 'InvokeCodeCompletion;';
      Assert.Contains( ClickAndRead( Next ), 'has not been added' );
      Assert.IsTrue( Scripts.Visible, 'still on the Scripts page' );
      VisibleMemo( AForm ).Text := ' ';
      Assert.AreEqual( '', ClickAndRead( Next ), 'nothing to ask about' );
      Assert.IsTrue( Summary.Visible, 'went on' );
    end );
end;

procedure TTestCodeTemplateViews.AddScript_NeedsAMoment;
begin
  WithWizard(
    procedure( AForm: TCustomForm )
    begin
      ButtonOf( AForm, 'Next >' ).Click;
      ButtonOf( AForm, 'Next >' ).Click;
      VisibleMemo( AForm ).Text := 'InvokeCodeCompletion;';
      Assert.Contains( ClickAndRead( ButtonOf( AForm, 'Add Script' ) ), 'at least one moment' );
      Assert.AreEqual( 'InvokeCodeCompletion;', VisibleMemo( AForm ).Text, 'the script is still there' );
    end );
end;

procedure TTestCodeTemplateViews.Delimiter_SaysScriptsKeepTheOldOne;
begin
  FScripts          := [ TCodeTemplateScript.New( 'Delphi', 'DeclareVariable(|end|);', [ seLeave ] ) ];
  WithWizard(
    procedure( AForm: TCustomForm )
    begin
      ButtonOf( AForm, 'Next >' ).Click;
      var Delimiter : TEdit := nil;
      for var I := 0 to AForm.ComponentCount - 1 do
        if ( AForm.Components[ I ] is TEdit ) and TEdit( AForm.Components[ I ] ).Parent.Visible then
          Delimiter := TEdit( AForm.Components[ I ] );
      Assert.IsNotNull( Delimiter );
      Delimiter.Text := '$';
      Assert.Contains( ClickAndRead( ButtonOf( AForm, 'Next >' ) ), '1 of them name points with |' );
      Assert.AreEqual( '$end$', VisibleMemo( AForm ).Text, 'the code follows' );
      Assert.AreEqual( '', ClickAndRead( ButtonOf( AForm, 'Next >' ) ), 'said once' );
    end );
end;

procedure TTestCodeTemplateViews.InstallTarget_ShowsAnAmpersand;
begin
  WithWizard(
    procedure( AForm: TCustomForm )
    begin
      for var I := 1 to 3 do
        ButtonOf( AForm, 'Next >' ).Click;
      var Target    : TLabel := nil;
      for var I := 0 to AForm.ComponentCount - 1 do
        if ( AForm.Components[ I ] is TLabel ) and ( Pos( 'Install writes', TLabel( AForm.Components[ I ] ).Caption ) = 1 ) then
          Target    := TLabel( AForm.Components[ I ] );
      Assert.IsNotNull( Target );
      Assert.IsFalse( Target.ShowAccelChar );
    end );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestCodeTemplateViews );

end.
