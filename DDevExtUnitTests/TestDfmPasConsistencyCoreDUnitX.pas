{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>DfmPasConsistencyCore</c> - the comparison of a form resource's
/// components with its unit's fields.
/// </summary>
/// <remarks>
/// Every test builds the two halves in memory.  The cases are the ones a real project throws at the
/// check: inherited forms ( the ancestor declares the overridden components ), frames ( the frame
/// declares its own components ), class methods in the middle of a private section, and binary
/// form resources, plus a genuine difference that must still be reported.
/// </remarks>
unit TestDfmPasConsistencyCoreDUnitX;

interface

uses
  DUnitX.TestFramework, System.SysUtils, DfmPasConsistencyCore;

type
  /// <summary>DUnitX test fixture exercising the DFM/PAS comparison.</summary>
  [ TestFixture ]
  TTestDfmPasConsistencyCore = class
  public
    /// <summary>Proves an `inherited` component of a descendant form, declared by the ancestor class,
    /// is not reported as missing from the descendant's unit.</summary>
    [ Test ]
    procedure TestInheritedComponentIsNotMissing;
    /// <summary>Proves the components inside an `inline` frame belong to the frame, not to the form,
    /// and are not reported as missing from the form's unit.</summary>
    [ Test ]
    procedure TestFrameChildrenAreNotMissing;
    /// <summary>Proves a class method inside a private section does not turn the private fields after
    /// it into published components.</summary>
    [ Test ]
    procedure TestClassMethodKeepsVisibility;
    /// <summary>Proves a binary ( TPF0 ) form resource is read: a consistent form reports nothing.</summary>
    [ Test ]
    procedure TestBinaryDfmIsRead;
    /// <summary>Proves a form resource in resource-stream format ( as the designer hands it out ) is read.</summary>
    [ Test ]
    procedure TestResourceStreamDfmIsRead;
    /// <summary>Proves a real difference is still reported: a published field with no component.</summary>
    [ Test ]
    procedure TestGenuineMissingComponentIsReported;
    /// <summary>Proves a UTF-16 text DFM ( FF FE BOM ) is read as text, not as a resource stream.</summary>
    [ Test ]
    procedure TestUtf16TextDfmIsRead;
    /// <summary>Proves only the class the DFM's root names is compared: a forward declaration, a
    /// class reference and another class's fields are not the form's.</summary>
    [ Test ]
    procedure TestOnlyTheFormClassIsCompared;
    /// <summary>Proves every name of "Button1, Edit1: ..." is a field, not only the last.</summary>
    [ Test ]
    procedure TestCommaListDeclaresEveryName;
    /// <summary>Proves a deleted TListBox, TListView or TStackPanel is reported missing: the non-component
    /// filter matched them by substring ( TLIST, TSTACK ), as a suffix rule would TIdIOHandlerStream.  TList and
    /// TMemoryStream fields are still no components.</summary>
    [ Test ]
    procedure TestListControlsAreComponents;
    /// <summary>Proves a unit-qualified field type ( Vcl.StdCtrls.TButton ) is read as TButton, not Vcl,
    /// so it is no false type mismatch.</summary>
    [ Test ]
    procedure TestQualifiedFieldTypeIsItsClass;
    /// <summary>Proves a string value holding "= &lt;" does not open a collection: the objects after it
    /// were skipped and reported missing.</summary>
    [ Test ]
    procedure TestStringWithAngleBracketIsNoCollection;
    /// <summary>
    /// Proves an empty collection inside a collection item ( a grid column with no footers ) does not end the outer
    /// collection: the components after it are still read, and none is reported as missing from the form.
    /// </summary>
    [ Test ]
    procedure TestNestedEmptyCollectionKeepsTheRestOfTheForm;
    /// <summary>Proves a form class with one heading per <c>{$IFDEF}</c> branch keeps its fields: the second heading was taken for a nested class.</summary>
    [ Test ]
    procedure TestTwoHeadingsForOneFormClass;
    /// <summary>Proves a form class written in full in each <c>{$IFDEF}</c> branch is read in both.</summary>
    [ Test ]
    procedure TestFormClassWrittenOncePerBranch;
    /// <summary>Proves a directive between the form's name and <c>class</c> does not hide the class.</summary>
    [ Test ]
    procedure TestDirectiveBetweenTheNameAndTheClass;
    /// <summary>Proves a visibility section of a nested class or record ends with it: the form's own fields after a nested
    /// class with a <c>private</c> part were read as private, so every one was reported missing.</summary>
    [ Test ]
    procedure TestVisibilityOfANestedClassEndsWithIt;
    /// <summary>Proves the <c>;</c> inside an array property's brackets does not end its declaration: what followed was
    /// read as a field.</summary>
    [ Test ]
    procedure TestSemicolonInAnArrayPropertysBrackets;
    /// <summary>Proves an escaped name ( <c>&amp;Type: TEdit</c> ) is compared without its ampersand, which the DFM does not
    /// have.</summary>
    [ Test ]
    procedure TestEscapedNamesMatchTheForm;
    /// <summary>Proves the results of a unit come in source order: those of the form by its lines, then those only in the
    /// unit by theirs.  They came in the order of a hash table, another one on each scan of a changed form.</summary>
    [ Test ]
    procedure TestResultsAreInSourceOrder;
    /// <summary>
    /// Proves a type without a body in the form's class ( a forward class, a class reference, a class that ends at its
    /// ancestor, a <c>record</c> constraint ) hides none of the fields after it: each was taken to be closed by an <c>end</c>,
    /// so every component was reported.  And a component that is really missing still is.
    /// </summary>
    [ Test ]
    procedure TestNestedTypeWithoutABody;
    /// <summary>Proves the declarations after a form's class that has no body are not taken for its fields.</summary>
    [ Test ]
    procedure TestFormClassWithoutABody;
    /// <summary>Proves a heading whose parentheses are split across <c>{$IFDEF}</c> branches ends at its own <c>;</c>: they were
    /// added up over both branches, so it seemed never to close and every field after it was reported missing.</summary>
    [ Test ]
    procedure TestHeadingSplitAcrossBranches;
    /// <summary>Proves a unit that ends inside a heading, as one being typed does, is compared as far as it goes: it raised an
    /// access violation.</summary>
    [ Test ]
    procedure TestUnitEndingInsideAHeading;
    /// <summary>Proves class variables and constants of the form's class are not taken for components, and that a component
    /// after a <c>var</c> behind them is.</summary>
    [ Test ]
    procedure TestClassVariablesAndConstantsAreNoComponents;
    /// <summary>Proves the VCL's input controls and buttons are input controls, whatever the case of the name; each was so
    /// before other makers' names were recognised.</summary>
    [ Test ]
    procedure TestInputControl_Vcl;
    /// <summary>Proves a class named after a VCL input control or button with letters added, as own descendants are, stays an
    /// input control.</summary>
    [ Test ]
    procedure TestInputControl_Descendants;
    /// <summary>Proves each ending that marks an input control is recognised behind a maker's prefix, where the VCL's own
    /// name does not occur in the class name.</summary>
    [ Test ]
    procedure TestInputControl_OtherMakers;
    /// <summary>Proves classes that only have an input control's letters in their names ( a database label, a navigator, a
    /// dataset field, a dialog, a form ) are passive, and so are labels, panels and an empty name.</summary>
    [ Test ]
    procedure TestInputControl_Passive;
    /// <summary>Proves a persistent dataset field whose class differs between form and unit is a type mismatch, and that one
    /// the unit does not declare is still not reported.</summary>
    [ Test ]
    procedure TestDatasetFieldOfAnotherTypeIsReported;
    /// <summary>Proves a dataset field the class declares and the form no longer has is reported as missing in the form, also
    /// when the unit only uses it, while one the unit assigns itself ( created or looked up in code ) is not.</summary>
    [ Test ]
    procedure TestLeftoverDatasetFieldIsReported;
    /// <summary>Proves a dataset field the unit hands to a routine, which can set it, is no leftover, while every name of a
    /// comma list that is only declared, or only used in an expression, is one.</summary>
    [ Test ]
    procedure TestDatasetFieldHandedToARoutineIsNoLeftover;
    /// <summary>Proves a class of another kind whose name ends in Field is not reported as a leftover dataset field, and that
    /// another maker's dataset field is.</summary>
    [ Test ]
    procedure TestOnlyDatasetFieldClassesAreLeftovers;
  end;

implementation

uses
  System.Classes;

const
  /// <summary>A form unit declaring Button1 and Edit1.</summary>
  PAS_FORM1         =
    'unit Unit1;'#13#10 +
    'interface'#13#10 +
    'uses Vcl.Forms, Vcl.StdCtrls;'#13#10 +
    'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    Button1: TButton;'#13#10 +
    '    Edit1: TEdit;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';

  /// <summary>The text form resource matching <see cref="PAS_FORM1"/>.</summary>
  DFM_FORM1         =
    'object Form1: TForm1'#13#10 +
    '  Left = 0'#13#10 +
    '  Top = 0'#13#10 +
    '  object Button1: TButton'#13#10 +
    '    Left = 8'#13#10 +
    '  end'#13#10 +
    '  object Edit1: TEdit'#13#10 +
    '    Left = 8'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

/// <summary>The bytes of a string as UTF-8.</summary>
/// <param name="AText">The text.</param>
/// <returns>Its UTF-8 bytes.</returns>
function Utf8Bytes( const AText: string ): TBytes;
begin
  Result            := TEncoding.UTF8.GetBytes( AText );
end;

/// <summary>A text form resource converted to binary ( TPF0 ) or resource-stream form.</summary>
/// <param name="AText">The text form resource.</param>
/// <param name="AResource">True for a resource stream, False for plain TPF0.</param>
/// <returns>The converted bytes.</returns>
function ConvertedDfm( const AText: string; AResource: Boolean ): TBytes;
var
  Input, Output     : TMemoryStream;
begin
  Input             := TMemoryStream.Create;
  Output            := TMemoryStream.Create;
  try
    var Bytes       := Utf8Bytes( AText );
    Input.WriteBuffer( Bytes[ 0 ], Length( Bytes ) );
    Input.Position  := 0;
    if AResource then
      ObjectTextToResource( Input, Output )
    else
      ObjectTextToBinary( Input, Output );
    SetLength( Result, Output.Size );
    Move( Output.Memory^, Result[ 0 ], Output.Size );
  finally
    Output.Free;
    Input.Free;
  end;
end;

procedure TTestDfmPasConsistencyCore.TestInheritedComponentIsNotMissing;
const
  PAS               =
    'unit Unit2;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm2 = class(TForm1)'#13#10 +
    '    Memo1: TMemo;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  DFM               =
    'inherited Form2: TForm2'#13#10 +
    '  Caption = ''Two'''#13#10 +
    '  inherited Button1: TButton'#13#10 +
    '    Caption = ''Changed'''#13#10 +
    '  end'#13#10 +
    '  object Memo1: TMemo'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM ), 'C:\x\Unit2.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Button1 is declared by TForm1, not TForm2' );
end;

procedure TTestDfmPasConsistencyCore.TestFrameChildrenAreNotMissing;
const
  PAS               =
    'unit Unit3;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm3 = class(TForm)'#13#10 +
    '    Frame11: TFrame1;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  DFM               =
    'object Form3: TForm3'#13#10 +
    '  inline Frame11: TFrame1'#13#10 +
    '    Left = 8'#13#10 +
    '    inherited Label1: TLabel'#13#10 +
    '    end'#13#10 +
    '    inherited Panel1: TPanel'#13#10 +
    '      object Button9: TButton'#13#10 +
    '      end'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM ), 'C:\x\Unit3.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Label1, Panel1 and Button9 belong to the frame' );
end;

procedure TTestDfmPasConsistencyCore.TestClassMethodKeepsVisibility;
const
  PAS               =
    'unit Unit1;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    Button1: TButton;'#13#10 +
    '    Edit1: TEdit;'#13#10 +
    '  private'#13#10 +
    '    class function Instance: TForm1;'#13#10 +
    '    FTimer: TTimer;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'FTimer is a private field, not a component' );
end;

procedure TTestDfmPasConsistencyCore.TestBinaryDfmIsRead;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1 ), ConvertedDfm( DFM_FORM1, False ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'a consistent binary form reports nothing' );
end;

procedure TTestDfmPasConsistencyCore.TestResourceStreamDfmIsRead;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1 ), ConvertedDfm( DFM_FORM1, True ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'a consistent resource-stream form reports nothing' );
end;

procedure TTestDfmPasConsistencyCore.TestGenuineMissingComponentIsReported;
const
  DFM               =
    'object Form1: TForm1'#13#10 +
    '  object Button1: TButton'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1 ), Utf8Bytes( DFM ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 1, Length( Results ) );
  Assert.AreEqual( 'Edit1', Results[ 0 ].ComponentName );
  Assert.IsTrue( Results[ 0 ].InconsistencyType = itMissingInDfm, 'Edit1 has no component' );
end;

procedure TTestDfmPasConsistencyCore.TestUtf16TextDfmIsRead;
begin
  var Bytes         := TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes( DFM_FORM1 );
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1 ), Bytes, 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'a consistent UTF-16 form reports nothing' );
end;

procedure TTestDfmPasConsistencyCore.TestOnlyTheFormClassIsCompared;
const
  PAS               =
    'unit Unit1;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm1 = class;'#13#10 +
    '  TForm1Class = class of TForm1;'#13#10 +
    '  THelper = class(TObject)'#13#10 +
    '    Timer: TTimer;'#13#10 +
    '  end;'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    Button1: TButton;'#13#10 +
    '    Edit1: TEdit;'#13#10 +
    '  end;'#13#10 +
    '  TOther = class(TForm)'#13#10 +
    '    Memo9: TMemo;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Timer and Memo9 belong to other classes' );
end;

procedure TTestDfmPasConsistencyCore.TestCommaListDeclaresEveryName;
const
  PAS               =
    'unit Unit1;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    Button1, Edit1: TButton;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  // Button1 matches; Edit1 is declared, but as TButton - a type mismatch, not "missing".
  Assert.AreEqual( 1, Length( Results ) );
  Assert.AreEqual( 'Edit1', Results[ 0 ].ComponentName );
  Assert.IsTrue( Results[ 0 ].InconsistencyType = itTypeMismatch, 'Edit1 was recorded from the list' );
end;

procedure TTestDfmPasConsistencyCore.TestListControlsAreComponents;
const
  PAS               =
    'unit Unit1;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    ListBox1: TListBox;'#13#10 +
    '    ListView1: TListView;'#13#10 +
    '    StackPanel1: TStackPanel;'#13#10 +
    '    IOHandler1: TIdIOHandlerStream;'#13#10 +
    '    Data: TMemoryStream;'#13#10 +
    '    Items: TList<TButton>;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
  DFM               =
    'object Form1: TForm1'#13#10 +
    'end'#13#10;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM ), 'C:\x\Unit1.pas' );
  var sNames        := '';
  for var rInfo in Results do
    if rInfo.InconsistencyType = itMissingInDfm then
      sNames        := sNames + rInfo.ComponentName + ' ';
  Assert.AreEqual( 4, Length( Results ), sNames );
  Assert.IsTrue( Pos( 'Items', sNames ) = 0, 'a TList field is no component' );
  Assert.IsTrue( Pos( 'Data', sNames ) = 0, 'a TMemoryStream field is no component' );
end;

procedure TTestDfmPasConsistencyCore.TestQualifiedFieldTypeIsItsClass;
const
  PAS               =
    'unit Unit1;'#13#10 +
    'interface'#13#10 +
    'type'#13#10 +
    '  TForm1 = class(TForm)'#13#10 +
    '    Button1: Vcl.StdCtrls.TButton;'#13#10 +
    '    Edit1: TEdit;'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Vcl.StdCtrls.TButton is TButton' );
end;

procedure TTestDfmPasConsistencyCore.TestStringWithAngleBracketIsNoCollection;
const
  DFM               =
    'object Form1: TForm1'#13#10 +
    '  object Button1: TButton'#13#10 +
    '    Hint = ''where a = <b'''#13#10 +
    '  end'#13#10 +
    '  object Edit1: TEdit'#13#10 +
    '    Text = ''x >'''#13#10 +
    '  end'#13#10 +
    'end'#13#10;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1 ), Utf8Bytes( DFM ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Edit1 is read after a string holding "= <"' );
end;

procedure TTestDfmPasConsistencyCore.TestNestedEmptyCollectionKeepsTheRestOfTheForm;
const
  DFM               =
    'object Form1: TForm1'#13#10 +
    '  object Button1: TButton'#13#10 +
    '    Columns = <'#13#10 +
    '      item'#13#10 +
    '        Footers = <>'#13#10 +
    '      end'#13#10 +
    '      item'#13#10 +
    '        Footers = <>'#13#10 +
    '      end>'#13#10 +
    '  end'#13#10 +
    '  object Edit1: TEdit'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1 ), Utf8Bytes( DFM ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Edit1 follows the collection' );
end;

procedure TTestDfmPasConsistencyCore.TestTwoHeadingsForOneFormClass;
const
  PAS               =
    'unit Unit1;'#13#10'interface'#13#10'type'#13#10 +
    '  {$IFDEF THEMED}'#13#10'  TForm1 = class( TThemedForm )'#13#10'  {$ELSE}'#13#10'  TForm1 = class( TForm )'#13#10'  {$ENDIF}'#13#10 +
    '    Button1: TButton;'#13#10'    Edit1: TEdit;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'both components are declared' );
end;

procedure TTestDfmPasConsistencyCore.TestFormClassWrittenOncePerBranch;
const
  PAS               =
    'unit Unit1;'#13#10'interface'#13#10'type'#13#10 +
    '  {$IFDEF SMALL}'#13#10'  TForm1 = class( TForm )'#13#10'    Button1: TButton;'#13#10'  end;'#13#10'  {$ELSE}'#13#10 +
    '  TForm1 = class( TForm )'#13#10'    Button1: TButton;'#13#10'    Edit1: TEdit;'#13#10'  end;'#13#10'  {$ENDIF}'#13#10 +
    'implementation'#13#10'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'both components are declared' );
end;

procedure TTestDfmPasConsistencyCore.TestDirectiveBetweenTheNameAndTheClass;
const
  PAS               =
    'unit Unit1;'#13#10'interface'#13#10'type'#13#10 +
    '  TForm1 = {$IFDEF THEMED} class( TThemedForm ) {$ELSE} class( TForm ) {$ENDIF}'#13#10 +
    '    Button1: TButton;'#13#10'    Edit1: TEdit;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'both components are declared' );
end;

procedure TTestDfmPasConsistencyCore.TestHeadingSplitAcrossBranches;
begin
  for var sHeading in TArray<string>.Create(
    'procedure Foo{$IFDEF X}( A: Integer{$ELSE}( B: Integer{$ENDIF} );',
    'procedure Foo( {$IFDEF X}A: Integer ){$ELSE}B: Integer ){$ENDIF};',
    '{$IFDEF X}procedure Foo( A: Integer{$ELSE}procedure Foo( B: Integer{$ENDIF} );',
    'procedure Foo( {$IFDEF X}{$IFDEF Y}A: Integer ){$ELSE}C: Integer ){$ENDIF}{$ELSEIF Defined( Z )}B: Integer ){$ELSE}D: Integer ){$ENDIF};' ) do
  begin
    var sPas        := 'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10'    ' + sHeading + #13#10 +
      '  published'#13#10'    Button1: TButton;'#13#10'    Edit1: TEdit;'#13#10'  end;'#13#10'implementation'#13#10'end.';
    Assert.AreEqual( 0, Length( AnalyseFormUnit( UTF8String( sPas ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' ) ), sHeading );
  end;
end;

procedure TTestDfmPasConsistencyCore.TestUnitEndingInsideAHeading;
begin
  for var sHeading in TArray<string>.Create( 'procedure Foo( A: Integer;', 'procedure', 'property Bar[ I: Integer' ) do
  begin
    var sPas        := 'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10 +
      '    Button1: TButton;'#13#10'    Edit1: TEdit;'#13#10'    ' + sHeading;
    Assert.AreEqual( 0, Length( AnalyseFormUnit( UTF8String( sPas ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' ) ), sHeading );
  end;
end;

procedure TTestDfmPasConsistencyCore.TestClassVariablesAndConstantsAreNoComponents;
const
  PAS               =
    'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10 +
    '    Button1: TButton;'#13#10 +
    '  class var'#13#10'    FFirst, FSecond: TForm1;'#13#10'    FThird: TEdit;'#13#10 +
    '  class threadvar'#13#10'    FFourth: TEdit;'#13#10 +
    '  const'#13#10'    CDefault: TFormMode = fmOne;'#13#10 +
    '  var'#13#10'    Edit1: TEdit;'#13#10'    Extra: TLabel;'#13#10 +
    '  class var'#13#10'    FFifth: TEdit;'#13#10 +
    '  published'#13#10'    Other: TLabel;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
begin
  var sFound        := '';
  for var rResult in AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' ) do
    sFound          := sFound + rResult.ComponentName + ';';
  Assert.AreEqual( 'Extra;Other;', sFound );
end;

procedure TTestDfmPasConsistencyCore.TestVisibilityOfANestedClassEndsWithIt;
const
  PAS               =
    'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10 +
    '  type'#13#10'    TNode = class'#13#10'    private'#13#10'      FNext: TNode;'#13#10'    end;'#13#10 +
    '  published'#13#10'    Button1: TButton;'#13#10 +
    '  type'#13#10'    TOther = class'#13#10'    private'#13#10'      FNext: TNode;'#13#10'    end;'#13#10 +
    '  var'#13#10'    Edit1: TEdit;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'both components are declared' );
end;

procedure TTestDfmPasConsistencyCore.TestSemicolonInAnArrayPropertysBrackets;
const
  PAS               =
    'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10 +
    '    Button1: TButton;'#13#10'    Edit1: TEdit;'#13#10 +
    '    property Cells[ ACol: Integer; ARow: Integer ]: TPanel read GetCell;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS ), Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'ARow is no field' );
end;

procedure TTestDfmPasConsistencyCore.TestEscapedNamesMatchTheForm;
begin
  var Results       := AnalyseFormUnit( UTF8String( PAS_FORM1.Replace( 'Edit1: TEdit', '&Type: &TEdit' ).Replace( 'TForm1 =', '&TForm1 =' ) ),
    Utf8Bytes( DFM_FORM1.Replace( 'Edit1: TEdit', 'Type: TEdit' ) ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'Type is declared' );
end;

procedure TTestDfmPasConsistencyCore.TestResultsAreInSourceOrder;
begin
  var sDfm          := 'object Form1: TForm1'#13#10;
  var sPas          := 'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10;
  var sExpected     := '';
  for var i := 20 downto 1 do
  begin
    sDfm            := sDfm + '  object Button' + i.ToString + ': TButton'#13#10'  end'#13#10;
    sExpected       := sExpected + ' Button' + i.ToString;
  end;
  for var i := 20 downto 1 do
  begin
    sPas            := sPas + '    Edit' + i.ToString + ': TEdit;'#13#10;
    sExpected       := sExpected + ' Edit' + i.ToString;
  end;
  var sFound        := '';
  for var rInfo in AnalyseFormUnit( UTF8String( sPas + '  end;'#13#10'implementation'#13#10'end.' ), Utf8Bytes( sDfm + 'end'#13#10 ),
    'C:\x\Unit1.pas' ) do
    sFound          := sFound + ' ' + rInfo.ComponentName;
  Assert.AreEqual( sExpected, sFound );
end;

procedure TTestDfmPasConsistencyCore.TestNestedTypeWithoutABody;

  { The components reported when the form's class starts with a type section. }
  function Reported( const ATypes, AFields: string ): string;
  begin
    Result          := '';
    for var rInfo in AnalyseFormUnit( UTF8String( 'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm )'#13#10'  type'#13#10 +
        ATypes + #13#10'  published'#13#10 + AFields + #13#10'  end;'#13#10'var'#13#10'  Form1: TForm1;'#13#10'implementation'#13#10'end.' ),
      Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' ) do
      Result        := Result + rInfo.ComponentName + ' ';
  end;

const
  FIELDS            = 'Button1: TButton; Edit1: TEdit;';
begin
  for var sType in TArray<string>.Create( 'TX = class;', 'TX = class of TObject;', 'EMy = class( Exception );', 'EMy = class( { base } Exception );',
      'EMy = class sealed( Exception );', 'TX = class( TBag<TFoo>, IFoo );', 'TX = class; TX = class FNext: TX; end;', 'TBag<T: record> = class FItem: T; end;',
      'TBag<T: record> = class( TPanel );', 'TX = class abstract FNext: TX; end;', 'TX = class( TObject ) private FNext: TX; end;',
      'TX = record A: record B: Byte; end; end;', 'THelp = class helper for TFoo procedure Go; end;',
      'IFoo = interface;', 'IFoo = interface procedure Go; end;', 'IFoo = interface( IBar ) [''{00000000-0000-0000-0000-000000000001}''] procedure Go; end;',
      'IFoo = dispinterface procedure Go; dispid 1; end;', 'TO = object A: Byte; end;', 'TX = packed class A: Byte; end;',
      'TEvent = procedure( Sender: TObject ) of object;' ) do
  begin
    Assert.AreEqual( '', Reported( sType, FIELDS ), False, sType );
    Assert.AreEqual( 'Edit1 ', Reported( sType, 'Button1: TButton;' ), False, 'missing, after ' + sType );
  end;
end;

procedure TTestDfmPasConsistencyCore.TestFormClassWithoutABody;
begin
  var sFound        := '';
  for var rInfo in AnalyseFormUnit( 'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TForm1 = class( TForm );'#13#10'var'#13#10 +
    '  Form1: TForm1;'#13#10'implementation'#13#10'end.', Utf8Bytes( DFM_FORM1 ), 'C:\x\Unit1.pas' ) do
    sFound          := sFound + rInfo.ComponentName + ' ';
  Assert.AreEqual( 'Button1 Edit1 ', sFound, False );
end;

/// <summary>A data module's unit declaring the given fields.</summary>
/// <param name="AFields">The field declarations.</param>
/// <param name="ABody">The statements of its OnCreate handler.</param>
/// <returns>The unit's text.</returns>
function DataModuleUnit( const AFields: string; const ABody: string = '' ): UTF8String;
begin
  Result            := UTF8String( 'unit Unit1;'#13#10'interface'#13#10'type'#13#10'  TDm = class(TDataModule)'#13#10'    Query1: TQuery;'#13#10 +
    AFields + #13#10'    procedure DmCreate(Sender: TObject);'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TDm.DmCreate(Sender: TObject);'#13#10'begin'#13#10 + ABody + #13#10'end;'#13#10'end.' );
end;

const
  /// <summary>A data module with a query and its two persistent fields.</summary>
  DFM_FIELDS        =
    'object Dm: TDm'#13#10 +
    '  object Query1: TQuery'#13#10 +
    '    object Query1Name: TStringField'#13#10 +
    '    end'#13#10 +
    '    object Query1Id: TIntegerField'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

procedure TTestDfmPasConsistencyCore.TestDatasetFieldOfAnotherTypeIsReported;
begin
  var Results       := AnalyseFormUnit( DataModuleUnit( '    Query1Name: TWideStringField;' ), Utf8Bytes( DFM_FIELDS ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 1, Length( Results ), 'the mismatch, and not the undeclared Query1Id' );
  Assert.AreEqual( 'Query1Name', Results[ 0 ].ComponentName );
  Assert.IsTrue( Results[ 0 ].InconsistencyType = itTypeMismatch, 'type mismatch' );
  Assert.AreEqual( 'TStringField', Results[ 0 ].DfmType );
  Assert.AreEqual( 'TWideStringField', Results[ 0 ].PasType );

  Results           := AnalyseFormUnit( DataModuleUnit( '    Query1Name: TStringField;' ), Utf8Bytes( DFM_FIELDS ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 0, Length( Results ), 'the same class' );
end;

procedure TTestDfmPasConsistencyCore.TestLeftoverDatasetFieldIsReported;
const
  FIELDS            = '    Query1Old: TStringField;'#13#10'    Query1Calc: TCurrencyField;'#13#10'    Query1Any: TField;';
begin
  var Results       := AnalyseFormUnit( DataModuleUnit( FIELDS, '  Query1Old.Value := ''x'';'#13#10 +
    '  Self.QUERY1CALC {as made here} := TCurrencyField.Create( Self );' ), Utf8Bytes( DFM_FIELDS ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 1, Length( Results ), 'only the leftover one' );
  Assert.AreEqual( 'Query1Old', Results[ 0 ].ComponentName );
  Assert.IsTrue( Results[ 0 ].InconsistencyType = itMissingInDfm, 'missing in the form' );
end;

procedure TTestDfmPasConsistencyCore.TestDatasetFieldHandedToARoutineIsNoLeftover;
begin
  var Results       := AnalyseFormUnit( DataModuleUnit( '    FldA, FldB, FldC: TStringField;'#13#10'    FldD: TStringField;',
    '  GetFields( ''a'', FldA, Self.FldD );'#13#10'  Show( FldC.AsString + ''x'' );' ), Utf8Bytes( DFM_FIELDS ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 2, Length( Results ), 'FldA and FldD are handed over' );
  Assert.AreEqual( 'FldB', Results[ 0 ].ComponentName );
  Assert.AreEqual( 'FldC', Results[ 1 ].ComponentName );
end;

procedure TTestDfmPasConsistencyCore.TestOnlyDatasetFieldClassesAreLeftovers;
begin
  var Results       := AnalyseFormUnit( DataModuleUnit( '    Map1: TMapField;'#13#10'    Fld1: TFDAutoIncField;' ),
    Utf8Bytes( DFM_FIELDS ), 'C:\x\Unit1.pas' );
  Assert.AreEqual( 1, Length( Results ) );
  Assert.AreEqual( 'Fld1', Results[ 0 ].ComponentName );
  for var sClass in TArray<string>.Create( 'TAggregateField', 'TInterfaceField', 'TIDispatchField' ) do
    Assert.AreEqual( 1, Length( AnalyseFormUnit( DataModuleUnit( '    Fld2: ' + sClass + ';' ), Utf8Bytes( DFM_FIELDS ),
      'C:\x\Unit1.pas' ) ), sClass );
end;

procedure TTestDfmPasConsistencyCore.TestInputControl_Vcl;
begin
  for var sClass in TArray<string>.Create( 'TEdit', 'TMemo', 'TRichEdit', 'TMaskEdit', 'TComboBox', 'TComboBoxEx', 'TListBox',
    'TCheckBox', 'TRadioButton', 'TRadioGroup', 'TCheckListBox', 'TDateTimePicker', 'TMonthCalendar', 'TSpinEdit', 'TUpDown',
    'TTrackBar', 'TScrollBar', 'TListView', 'TTreeView', 'TStringGrid', 'TDrawGrid', 'TValueListEditor', 'TButton', 'TBitBtn',
    'TSpeedButton', 'TButtonGroup', 'TLabeledEdit', 'TButtonedEdit', 'TLMDLabeledCalendarEdit', 'TcxTextEdit',
    'TcxButtons', 'TcxGrid', 'TDBEdit', 'TDBMemo', 'TDBGrid', 'TDBCtrlGrid', 'TDBImage', 'TDBLookupListBox', 'TDBRadioGroup', 'tedit' ) do
    Assert.IsTrue( IsInputControl( sClass ), sClass );
end;

procedure TTestDfmPasConsistencyCore.TestInputControl_Descendants;
begin
  for var sClass in TArray<string>.Create( 'TEditEx', 'TMemoEx', 'TRichEditEx', 'TMaskEditEx', 'TComboBoxEx', 'TListBoxEx', 'TCheckBoxEx',
    'TRadioButtonEx', 'TRadioGroupEx', 'TCheckListBoxEx', 'TDateTimePickerEx', 'TMonthCalendarEx', 'TSpinEditEx', 'TUpDownEx',
    'TTrackBarEx', 'TScrollBarEx', 'TListViewEx', 'TTreeViewEx', 'TStringGridEx', 'TDrawGridEx', 'TValueListEditorEx',
    'TToggleSwitchEx', 'TButtonEx', 'TBitBtnEx', 'TSpeedButtonEx', 'TLabeledEditEx' ) do
    Assert.IsTrue( IsInputControl( sClass ), sClass );
end;

procedure TTestDfmPasConsistencyCore.TestInputControl_OtherMakers;
begin
  for var sClass in TArray<string>.Create( 'TwwDBEdit', 'TRzMemo', 'TwwDBLookupCombo', 'TLMDComboBox', 'TLMDListBox', 'TRzDBCheckBox',
    'TLMDCheckGroup', 'TRzRadioButton', 'TLMDRadioGroup', 'TwwDBDateTimePicker', 'TwwDBGrid', 'TGDBListView', 'TGDBTreeView',
    'TRzTrackBar', 'TLMDScrollBar', 'TRzUpDown', 'TNumberBox', 'TColorBox', 'TSearchBox', 'TToggleSwitch', 'TCalendarView',
    'TPlannerCalendar', 'THotKey', 'TSynEdit' ) do
    Assert.IsTrue( IsInputControl( sClass ), sClass );
end;

procedure TTestDfmPasConsistencyCore.TestInputControl_Passive;
begin
  for var sClass in TArray<string>.Create( 'TDBText', 'TwwDBText', 'TDBNavigator', 'TcxDBNavigator', 'TcxLabel', 'TMemoField',
    'TLMDTextEditDlg', 'TMemoDialog', 'TEditCustomerForm', 'TDBSettingsFrame', 'TDBDaySource', 'TLabel', 'TStaticText', 'TPanel',
    'TGridPanel', 'TGroupBox', 'TScrollBox', 'TImage', 'TToolBar', 'TLMDGlobalHotKey', 'TwwMemoDialog', '' ) do
    Assert.IsFalse( IsInputControl( sClass ), sClass );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDfmPasConsistencyCore );

end.

