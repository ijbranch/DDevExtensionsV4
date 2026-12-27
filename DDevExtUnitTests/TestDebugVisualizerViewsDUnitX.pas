{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestDebugVisualizerViewsDUnitX;

/// <summary>The Debug Visualizer Wizard's window, worked through the themer it hands itself to before it is shown:
/// nothing appears on the screen.</summary>

interface

uses
  System.SysUtils, System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.Buttons,
  DUnitX.TestFramework;

type
  /// <summary>Ends the wizard before it is shown, once a test has done its work on the window.</summary>
  EWizardTestDone   = class( Exception );

  /// <summary>Tests of the wizard's window.</summary>
  [TestFixture]
  TTestDebugVisualizerViews = class
  private
    /// <summary>Makes the wizard for an external viewer and a value replacer, so every page is used, and hands its
    /// window over.</summary>
    /// <param name="AWork">What to do with the window.</param>
    /// <exception cref="EWizardTestDone">Raised and handled here: it ends the wizard before it is shown.</exception>
    procedure WithWizard( const AWork: TProc<TCustomForm> );
    /// <summary>The wizard's button whose caption, without its accelerator mark, starts with a text.</summary>
    /// <param name="AForm">The wizard.</param>
    /// <param name="ACaption">The text.</param>
    /// <returns>The button; the test fails when there is none.</returns>
    function ButtonOf( const AForm: TCustomForm; const ACaption: string ): TBitBtn;
    /// <summary>The wizard's list of types.</summary>
    /// <param name="AForm">The wizard.</param>
    /// <returns>The list; the test fails when there is none.</returns>
    function TypeListOf( const AForm: TCustomForm ): TListBox;
    /// <summary>Collects the accelerators of the visible controls on a parent, and on anything on it.  The test fails on
    /// one seen before.</summary>
    /// <param name="AParent">The parent.</param>
    /// <param name="ASeen">The accelerators seen, each with its caption.</param>
    /// <param name="APage">The page, for the message.</param>
    procedure CollectAccelerators( const AParent: TWinControl; const ASeen: TDictionary<string, string>;
      const APage: Integer );
  public
    /// <summary>Proves no two controls that can be reached on a page share an accelerator, on every page: Alt+B on the
    /// first page went back instead of choosing Both, and Alt+N went on instead of reaching the name.</summary>
    [Test]
    procedure Accelerators_UniqueOnEveryPage;
    /// <summary>Proves Enter adds a type while one is being typed and goes on otherwise: Add is the default button only
    /// then.  Enter used to leave the page with the type dropped.</summary>
    [Test]
    procedure TypeBox_EnterAdds;
    /// <summary>Proves Next puts a type still in the box on the list, once, and takes one listed already out of the box:
    /// what was typed is never dropped without a word.</summary>
    [Test]
    procedure Next_AddsTheTypeStillInTheBox;
    /// <summary>Proves Next stays on a page that lacks something, says so, and goes on once it is given: the guide said so
    /// and the wizard went on.</summary>
    [Test]
    procedure Next_StaysOnAnIncompletePage;
    /// <summary>Proves the form takes Esc itself, and that Enter in the summary reaches Finish: a text box kept both, so
    /// neither did anything on the pages that open with one.</summary>
    [Test]
    procedure Keys_NotKeptByTheTextBoxes;
    /// <summary>Proves every page's note has the height its text needs in a font larger than the design one, lies inside
    /// its page and covers nothing: the notes had fixed heights, so a larger font lost their last line.</summary>
    [Test]
    procedure Notes_FitALargerFont;
  end;

implementation

uses
  System.Types, Vcl.Graphics, Vcl.Menus,
  DebugVisualizerCore, DebugVisualizerViews;

procedure TTestDebugVisualizerViews.WithWizard( const AWork: TProc<TCustomForm> );
begin

  var rContext      := Default( TDebugVisualizerWizardContext );
  rContext.Spec     := TDebugVisualizerSpec.New;
  rContext.Spec.Kind := vkBoth;
  rContext.Spec.Name := 'Strings';
  // What each page needs before Next; the types are for each test to give
  rContext.Spec.MenuText := 'Show Strings';
  rContext.Spec.Folder := 'C:\Visualizers';
  rContext.Themer   :=
      procedure( const AForm: TCustomForm )
    begin
      AWork( AForm );
      raise EWizardTestDone.Create( 'Done' );
    end;
  try
    Assert.WillRaise(
        procedure
      begin
        var rResult : TDebugVisualizerWizardResult;
        ExecuteDebugVisualizerWizard( rContext, rResult );
      end, EWizardTestDone );
  finally
    // The context is captured by its own themer: let go, or neither is ever freed
    rContext.Themer := nil;
  end;

end;

function TTestDebugVisualizerViews.ButtonOf( const AForm: TCustomForm; const ACaption: string ): TBitBtn;
begin

  Result            := nil;
  for var iI := 0 to AForm.ComponentCount - 1 do
    if ( AForm.Components[ iI ] is TBitBtn ) and
      StripHotkey( TBitBtn( AForm.Components[ iI ] ).Caption ).StartsWith( ACaption ) then
      Result        := TBitBtn( AForm.Components[ iI ] );
  Assert.IsNotNull( Result, 'no button ' + ACaption );

end;

function TTestDebugVisualizerViews.TypeListOf( const AForm: TCustomForm ): TListBox;
begin

  Result            := nil;
  for var iI := 0 to AForm.ComponentCount - 1 do
    if AForm.Components[ iI ] is TListBox then Result := TListBox( AForm.Components[ iI ] );
  Assert.IsNotNull( Result, 'no list' );

end;

procedure TTestDebugVisualizerViews.CollectAccelerators( const AParent: TWinControl;
  const ASeen: TDictionary<string, string>; const APage: Integer );
begin

  for var iI := 0 to AParent.ControlCount - 1 do
  begin
    var oControl    := AParent.Controls[ iI ];
    if not oControl.Visible then Continue;

    var sCaption    := '';
    if oControl is TLabel then sCaption := TLabel( oControl ).Caption
    else if oControl is TBitBtn then sCaption := TBitBtn( oControl ).Caption
    else if oControl is TCheckBox then sCaption := TCheckBox( oControl ).Caption
    else if oControl is TRadioButton then sCaption := TRadioButton( oControl ).Caption;
    var sKey        := GetHotkey( sCaption ).ToUpper;
    if sKey <> '' then
    begin
      Assert.IsFalse( ASeen.ContainsKey( sKey ), Format( 'page %d: "%s" shares Alt+%s', [ APage, sCaption, sKey ] ) );
      ASeen.Add( sKey, sCaption );
    end;
    if oControl is TWinControl then CollectAccelerators( TWinControl( oControl ), ASeen, APage );
  end;

end;

procedure TTestDebugVisualizerViews.Accelerators_UniqueOnEveryPage;
const
  /// <summary>The wizard's pages.</summary>
  cPages            = 7;
  /// <summary>Fewer accelerators than this in all means the test no longer looks at the controls.</summary>
  cFewestInAll      = 30;
begin

  WithWizard(
      procedure( AForm: TCustomForm )
    begin
      var iInAll    := 0;
      for var iPage := 1 to cPages do
      begin
        var oSeen   := TDictionary<string, string>.Create;
        try
          CollectAccelerators( AForm, oSeen, iPage );
          Inc( iInAll, oSeen.Count );
        finally
          oSeen.Free;
        end;
        // The Class page wants a type
        ( AForm.FindComponent( 'TypeEdit' ) as TEdit ).Text := 'TStrings';
        if iPage < cPages then ButtonOf( AForm, 'Next' ).Click;
      end;
      ButtonOf( AForm, 'Finish' );
      Assert.IsTrue( iInAll >= cFewestInAll, Format( 'only %d accelerators seen', [ iInAll ] ) );
    end );

end;

procedure TTestDebugVisualizerViews.TypeBox_EnterAdds;
begin

  WithWizard(
      procedure( AForm: TCustomForm )
    begin
      ButtonOf( AForm, 'Next' ).Click;
      ButtonOf( AForm, 'Next' ).Click;
      var oEdit     := AForm.FindComponent( 'TypeEdit' ) as TEdit;
      AForm.ActiveControl := oEdit;
      oEdit.OnEnter( oEdit );
      Assert.IsTrue( ButtonOf( AForm, 'Next' ).Default, 'an empty box: Enter goes on' );
      oEdit.Text    := ' TStrings ';
      Assert.IsTrue( ButtonOf( AForm, 'Add' ).Default, 'Enter adds' );
      Assert.IsFalse( ButtonOf( AForm, 'Next' ).Default, 'and does not go on' );
      ButtonOf( AForm, 'Add' ).Click;
      Assert.AreEqual( 'TStrings', TypeListOf( AForm ).Items.CommaText );
      Assert.AreEqual( '', oEdit.Text );
      Assert.IsTrue( ButtonOf( AForm, 'Next' ).Default, 'the box is empty again' );
      oEdit.Text    := 'TList';
      oEdit.OnExit( oEdit );
      Assert.IsTrue( ButtonOf( AForm, 'Next' ).Default, 'the focus is elsewhere' );
      Assert.IsFalse( ButtonOf( AForm, 'Add' ).Default );
    end );

end;

procedure TTestDebugVisualizerViews.Next_AddsTheTypeStillInTheBox;
begin

  WithWizard(
      procedure( AForm: TCustomForm )
    begin
      ButtonOf( AForm, 'Next' ).Click;
      ButtonOf( AForm, 'Next' ).Click;
      var oEdit     := AForm.FindComponent( 'TypeEdit' ) as TEdit;
      for var sTyped in [ 'TStrings', 'tstrings' ] do
      begin
        oEdit.Text  := sTyped;
        ButtonOf( AForm, 'Next' ).Click;
        Assert.AreEqual( 'TStrings', TypeListOf( AForm ).Items.CommaText, sTyped );
        Assert.AreEqual( '', oEdit.Text, sTyped );
        Assert.IsFalse( oEdit.Parent.Visible, 'the wizard went on' );
        ButtonOf( AForm, '< Back' ).Click;
        ButtonOf( AForm, '< Back' ).Click;
        ButtonOf( AForm, 'Next' ).Click;
      end;
    end );

end;

procedure TTestDebugVisualizerViews.Next_StaysOnAnIncompletePage;
begin

  WithWizard(
      procedure( AForm: TCustomForm )
    begin
      // The message box is themed too, which ends it here before it is shown
      var oName     := AForm.FindComponent( 'NameEdit' ) as TEdit;
      if oName = nil then Exit;

      ButtonOf( AForm, 'Next' ).Click;
      oName.Text    := ' ';
      Assert.WillRaise(
          procedure
        begin
          ButtonOf( AForm, 'Next' ).Click;
        end, EWizardTestDone, 'said' );
      Assert.IsTrue( oName.Parent.Visible, 'still on the page' );
      oName.Text    := 'Strings';
      ButtonOf( AForm, 'Next' ).Click;
      Assert.IsFalse( oName.Parent.Visible, 'gone on' );
    end );

end;

procedure TTestDebugVisualizerViews.Keys_NotKeptByTheTextBoxes;
begin

  WithWizard(
      procedure( AForm: TCustomForm )
    begin
      Assert.IsTrue( TForm( AForm ).KeyPreview );
      Assert.IsTrue( Assigned( TForm( AForm ).OnKeyDown ) );
      var iReturns  := 0;
      for var iI := 0 to AForm.ComponentCount - 1 do
        if ( AForm.Components[ iI ] is TMemo ) and TMemo( AForm.Components[ iI ] ).ReadOnly and
          not TMemo( AForm.Components[ iI ] ).WantReturns then
          Inc( iReturns );
      Assert.AreEqual( 1, iReturns, 'the summary' );
    end );

end;

procedure TTestDebugVisualizerViews.Notes_FitALargerFont;
const
  /// <summary>The wizard's pages.</summary>
  cPages            = 7;
  /// <summary>The pages with a note.</summary>
  cNotes            = 5;
begin

  WithWizard(
      procedure( AForm: TCustomForm )
    begin
      TForm( AForm ).Font.Size := 12;
      var iNotes    := 0;
      for var iPage := 1 to cPages do
      begin
        for var iI := 0 to AForm.ComponentCount - 1 do
        begin
          if not ( ( AForm.Components[ iI ] is TLabel ) and TLabel( AForm.Components[ iI ] ).WordWrap and
            TLabel( AForm.Components[ iI ] ).Parent.Visible ) then Continue;
          Inc( iNotes );
          var oNote := TLabel( AForm.Components[ iI ] );
          var rText := Rect( 0, 0, oNote.Width, 0 );
          var sText: string := oNote.Caption;
          var oBitmap := TBitmap.Create;
          try
            oBitmap.Canvas.Font := oNote.Font;
            oBitmap.Canvas.TextRect( rText, sText, [ tfCalcRect, tfWordBreak, tfNoPrefix ] );
          finally
            oBitmap.Free;
          end;
          Assert.IsTrue( oNote.Height >= rText.Height, Format( 'page %d: %d high, needs %d', [ iPage, oNote.Height,
            rText.Height ] ) );
          Assert.IsTrue( oNote.BoundsRect.Bottom <= oNote.Parent.ClientHeight, Format( 'page %d: outside', [ iPage ] ) );
          for var iOther := 0 to oNote.Parent.ControlCount - 1 do
            if oNote.Parent.Controls[ iOther ] <> oNote then
              Assert.IsFalse( oNote.BoundsRect.IntersectsWith( oNote.Parent.Controls[ iOther ].BoundsRect ),
                Format( 'page %d: over %s', [ iPage, oNote.Parent.Controls[ iOther ].ClassName ] ) );
        end;
        ( AForm.FindComponent( 'TypeEdit' ) as TEdit ).Text := 'TStrings';
        if iPage < cPages then ButtonOf( AForm, 'Next' ).Click;
      end;
      Assert.AreEqual( cNotes, iNotes );
    end );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestDebugVisualizerViews );

end.
