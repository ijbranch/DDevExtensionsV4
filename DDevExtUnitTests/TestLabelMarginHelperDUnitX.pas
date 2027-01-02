{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>LabelMarginHelper</c>: the bottom margin of a label dropped in the form designer, and
/// that a form saved with the option on holds what the designer showed.
/// </summary>
unit TestLabelMarginHelperDUnitX;

interface

uses
  System.Classes, Vcl.StdCtrls, Vcl.ExtCtrls, DUnitX.TestFramework;

type
  /// <summary>A component being designed, as the IDE's form designer holds one.</summary>
  TDesignedOwner = class( TComponent )
  public
    /// <summary>Creates the owner in design mode.</summary>
    /// <param name="AOwner">Its owner.</param>
    constructor Create( AOwner: TComponent ); override;
  end;

  /// <summary>A composite control, as a component package has them: it makes a plain label of its own.</summary>
  TCompositePanel = class( TPanel )
  private
    /// <summary>Its label.</summary>
    FOwnLabel: TLabel;
  public
    /// <summary>Creates the control with its label.</summary>
    /// <param name="AOwner">Its owner.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Makes the control the root of a designer, as one being designed itself is.</summary>
    procedure DesignItself;
    /// <summary>The label it made.</summary>
    property OwnLabel: TLabel read FOwnLabel;
  end;

  /// <summary>DUnitX test fixture exercising <c>SetLabelMarginActive</c>.</summary>
  [ TestFixture ]
  TTestLabelMarginHelper = class
  private
    /// <summary>The designed owner the labels are created in.</summary>
    FOwner: TDesignedOwner;
    /// <summary>The text form of a label, as a DFM holds it.</summary>
    /// <param name="ALabel">The label.</param>
    /// <returns>The DFM text.</returns>
    function DfmText( const ALabel: TLabel ): string;
    /// <summary>Reads a label from DFM text into the designed owner, as opening a form or pasting does.</summary>
    /// <param name="AText">The DFM text.</param>
    /// <param name="AOnto">An existing label to read the text onto, or nil to create one.</param>
    /// <returns>The label.</returns>
    function ReadLabel( const AText: string; const AOnto: TLabel = nil ): TLabel;
  public
    /// <summary>Switches the option on.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Switches the option off.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a label dropped on a form gets a bottom margin of 0, and that the 0 is written to the form
    /// file: the running program's default is 3, so leaving it out made the program show 3.</summary>
    [ Test ]
    procedure TestNewLabelZeroIsStored;
    /// <summary>Proves a label read from a form that stores no bottom margin keeps the program's 3; it was changed to
    /// 0, which moved labels on forms that were only opened.</summary>
    [ Test ]
    procedure TestLoadedLabelKeepsRuntimeDefault;
    /// <summary>Proves a label read from a form that stores 0 keeps the 0 and stores it again; saving dropped it.</summary>
    [ Test ]
    procedure TestLoadedZeroSurvivesSave;
    /// <summary>Proves a second read onto a label that exists ( an inherited form's own values over its ancestor's )
    /// does not put back the default over the ancestor's margin.</summary>
    [ Test ]
    procedure TestSecondReadKeepsAncestorMargin;
    /// <summary>Proves a label created outside the designer keeps the VCL's margin.</summary>
    [ Test ]
    procedure TestRunTimeLabelUntouched;
    /// <summary>Proves a label a composite control makes for itself keeps the VCL's margin in the designer: the form file
    /// does not hold that label, so the running program showed 3 where the designer showed 0.  A label dropped on a
    /// form, or on a control that is being designed itself, still gets the 0.</summary>
    [ Test ]
    procedure TestLabelOfCompositeControlUntouched;
    /// <summary>Proves the option leaves new labels alone once it is off.</summary>
    [ Test ]
    procedure TestOffRestoresDefault;
    /// <summary>
    /// Proves the option takes its other patch back when one of the two cannot be: another expert has replaced the label's
    /// AfterConstruction since.  ReadState then kept pointing into the DLL, which is a call into freed memory once it is
    /// unloaded.  Switched on again, it works as soon as the other expert is gone.
    /// </summary>
    [ Test ]
    procedure TestOnePatchLostTheOtherIsTakenBack;
    /// <summary>
    /// Proves the DLL is kept in memory only while a label can still call into it: not when both patches were taken out, nor
    /// when the VCL's method was back already, but when another expert's patch, which may pass on to ours, is on top.  The
    /// next label made after the DLL was unloaded then faulted.
    /// </summary>
    [ Test ]
    procedure TestOnlyPatchLeftBehindKeepsModuleLoaded;
  end;

implementation

uses
  System.SysUtils, Vcl.Forms, Hooking, ModulePin, LabelMarginHelper;

constructor TDesignedOwner.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  SetDesigning( True );
end;

constructor TCompositePanel.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  FOwnLabel         := TLabel.Create( Self );
end;

procedure TCompositePanel.DesignItself;
begin
  SetDesigning( True );
  SetDesignInstance( True );
end;

type
  /// <summary>Gives access to a form's protected SetDesigning.</summary>
  TOpenForm = class( TForm );

procedure TTestLabelMarginHelper.Setup;
begin
  FOwner            := TDesignedOwner.Create( nil );
  SetLabelMarginActive( True );
end;

procedure TTestLabelMarginHelper.TearDown;
begin
  SetLabelMarginActive( False );
  FreeAndNil( FOwner );
end;

function TTestLabelMarginHelper.DfmText( const ALabel: TLabel ): string;
begin
  var oBinary       := TMemoryStream.Create;
  try
    oBinary.WriteComponent( ALabel );
    oBinary.Position := 0;
    var oText       := TStringStream.Create;
    try
      ObjectBinaryToText( oBinary, oText );
      Result        := oText.DataString;
    finally
      oText.Free;
    end;
  finally
    oBinary.Free;
  end;
end;

function TTestLabelMarginHelper.ReadLabel( const AText: string; const AOnto: TLabel ): TLabel;
begin
  var oText         := TStringStream.Create( AText );
  try
    var oBinary     := TMemoryStream.Create;
    try
      ObjectTextToBinary( oText, oBinary );
      oBinary.Position := 0;
      var oReader   := TReader.Create( oBinary, 4096 );
      try
        oReader.ReadSignature;
        oReader.Owner := FOwner;
        oReader.Root := FOwner;
        oReader.Parent := nil;
        oReader.BeginReferences;
        try
          Result    := oReader.ReadComponent( AOnto ) as TLabel;
        finally
          oReader.EndReferences;
        end;
      finally
        oReader.Free;
      end;
    finally
      oBinary.Free;
    end;
  finally
    oText.Free;
  end;
end;

procedure TTestLabelMarginHelper.TestNewLabelZeroIsStored;
begin
  var oLabel        := TLabel.Create( FOwner );
  Assert.AreEqual( 0, Integer( oLabel.Margins.Bottom ), 'the dropped label' );
  Assert.Contains( DfmText( oLabel ), 'Margins.Bottom = 0' );
end;

procedure TTestLabelMarginHelper.TestLoadedLabelKeepsRuntimeDefault;
begin
  var oLabel        := ReadLabel( 'object L: TLabel'#13#10'  AlignWithMargins = True'#13#10'end'#13#10 );
  Assert.AreEqual( 3, Integer( oLabel.Margins.Bottom ) );
end;

procedure TTestLabelMarginHelper.TestLoadedZeroSurvivesSave;
begin
  var oLabel        := ReadLabel( 'object L: TLabel'#13#10'  Margins.Bottom = 0'#13#10'end'#13#10 );
  Assert.AreEqual( 0, Integer( oLabel.Margins.Bottom ), 'read' );
  Assert.Contains( DfmText( oLabel ), 'Margins.Bottom = 0' );
end;

procedure TTestLabelMarginHelper.TestSecondReadKeepsAncestorMargin;
begin
  var oLabel        := ReadLabel( 'object L: TLabel'#13#10'  Margins.Bottom = 7'#13#10'end'#13#10 );
  ReadLabel( 'object L: TLabel'#13#10'  Caption = ''x'''#13#10'end'#13#10, oLabel );
  Assert.AreEqual( 'x', oLabel.Caption, 'the second read' );
  Assert.AreEqual( 7, Integer( oLabel.Margins.Bottom ) );
end;

procedure TTestLabelMarginHelper.TestRunTimeLabelUntouched;
begin
  var oLabel        := TLabel.Create( nil );
  try
    Assert.AreEqual( 3, Integer( oLabel.Margins.Bottom ) );
  finally
    oLabel.Free;
  end;
end;

procedure TTestLabelMarginHelper.TestLabelOfCompositeControlUntouched;
begin
  var oForm         := TOpenForm.CreateNew( nil );
  try
    oForm.SetDesigning( True );
    Assert.AreEqual( 0, Integer( TLabel.Create( oForm ).Margins.Bottom ), 'dropped on a form' );

    var oComposite  := TCompositePanel.Create( oForm );
    Assert.IsTrue( csDesigning in oComposite.OwnLabel.ComponentState, 'control: it is in the designer' );
    Assert.AreEqual( 3, Integer( oComposite.OwnLabel.Margins.Bottom ), 'its own label' );

    oComposite.DesignItself;
    Assert.AreEqual( 0, Integer( TLabel.Create( oComposite ).Margins.Bottom ), 'dropped on the control being designed' );
  finally
    oForm.Free;
  end;
end;

procedure TTestLabelMarginHelper.TestOffRestoresDefault;
begin
  SetLabelMarginActive( False );
  var oLabel        := TLabel.Create( FOwner );
  Assert.AreEqual( 3, Integer( oLabel.Margins.Bottom ) );
end;

type
  /// <summary>Gives access to TLabel's protected ReadState.</summary>
  TOpenLabel = class( TLabel );

/// <summary>What another expert put in the label's AfterConstruction slot.</summary>
/// <param name="Self">The label.</param>
procedure ForeignAfterConstruction( Self: TLabel );
begin
end;

/// <summary>The address in a slot of TLabel's method table.</summary>
/// <param name="AMethod">What the slot holds in the VCL.</param>
/// <param name="ASlot">The slot, or nil to find it by AMethod; receives it.</param>
/// <returns>The slot's content.</returns>
function LabelSlot( AMethod: Pointer; var ASlot: PPointer ): Pointer;
begin
  if ASlot = nil then
  begin
    ASlot           := PPointer( PByte( TLabel ) + vmtSelfPtr ); // AfterConstruction is before the class's own methods
    while ASlot^ <> AMethod do
      Inc( ASlot );
  end;
  Result            := ASlot^;
end;

procedure TTestLabelMarginHelper.TestOnePatchLostTheOtherIsTakenBack;
begin
  SetLabelMarginActive( False );
  var pReadSlot: PPointer := nil;
  var pReadState    := LabelSlot( @TOpenLabel.ReadState, pReadSlot );
  var pMakeSlot: PPointer := nil;
  var pConstruction := LabelSlot( @TOpenLabel.AfterConstruction, pMakeSlot );

  SetLabelMarginActive( True );
  var pOurs         := LabelSlot( nil, pMakeSlot );
  Assert.IsTrue( pOurs <> pConstruction, 'control: patched' );
  Assert.IsTrue( ReplaceVmtField( TLabel, pOurs, @ForeignAfterConstruction ), 'the other expert' );
  try
    SetLabelMarginActive( False );
    Assert.IsTrue( LabelSlot( nil, pReadSlot ) = pReadState, 'ReadState' );
    Assert.IsTrue( LabelSlot( nil, pMakeSlot ) = @ForeignAfterConstruction, 'its patch is left alone' );
  finally
    ReplaceVmtField( TLabel, @ForeignAfterConstruction, pOurs ); // the other expert goes, and puts back what it found
  end;

  SetLabelMarginActive( False );
  Assert.IsTrue( LabelSlot( nil, pMakeSlot ) = pConstruction, 'the second try' );
  SetLabelMarginActive( True );
  Assert.AreEqual( 0, Integer( TLabel.Create( FOwner ).Margins.Bottom ), 'on again' );
end;

procedure TTestLabelMarginHelper.TestOnlyPatchLeftBehindKeepsModuleLoaded;
begin
  var iBefore       := KeepLoadedRequests;
  SetLabelMarginActive( False );
  Assert.AreEqual( iBefore, KeepLoadedRequests, 'taken out' );

  var pMakeSlot: PPointer := nil;
  var pConstruction := LabelSlot( @TOpenLabel.AfterConstruction, pMakeSlot );
  SetLabelMarginActive( True );
  var pOurs         := LabelSlot( nil, pMakeSlot );
  Assert.IsTrue( ReplaceVmtField( TLabel, pOurs, pConstruction ), 'the VCL''s method is put back' );
  var bAllOut       := SetLabelMarginActive( False );
  Assert.AreEqual( iBefore, KeepLoadedRequests, 'the original was back already' );
  Assert.IsTrue( bAllOut, 'nothing is left in' );

  Assert.IsTrue( SetLabelMarginActive( True ), 'on again' );
  Assert.IsTrue( LabelSlot( nil, pMakeSlot ) = pOurs, 'patched again' );
  Assert.IsTrue( ReplaceVmtField( TLabel, pOurs, @ForeignAfterConstruction ), 'the other expert' );
  try
    Assert.IsFalse( SetLabelMarginActive( False ) );
  finally
    ReplaceVmtField( TLabel, @ForeignAfterConstruction, pOurs );
  end;
  Assert.AreEqual( iBefore + 1, KeepLoadedRequests, 'left behind' );
  Assert.IsTrue( SetLabelMarginActive( False ), 'removed in the end' );
  Assert.AreEqual( iBefore + 1, KeepLoadedRequests, 'taken out in the end' );
end;

initialization
  RegisterClass( TLabel ); // so that a TReader finds it
  TDUnitX.RegisterTestFixture( TTestLabelMarginHelper );

end.
