{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>EmptyEventHandlerCore</c>, the analyser behind the Empty Event Handler
/// Detector.  The report invites the user to delete what it lists, so a handler kept on purpose
/// must not be listed: an empty <c>OnExecute</c> keeps its action and every control using it
/// enabled, and a comment or directive in the body says the handler is meant to be there.
/// </summary>
unit TestEmptyEventHandlerCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture for the Empty Event Handler Detector's analyser.</summary>
  [ TestFixture ]
  TTestEmptyEventHandlerCore = class
  public
    /// <summary>
    /// Proves an empty <c>Click</c> handler is reported, with its class and the line of its
    /// <c>procedure</c> keyword: without it every "not reported" case below could pass on an
    /// analyser that reports nothing.
    /// </summary>
    [ Test ]
    procedure TestEmptyClickHandlerIsReported;
    /// <summary>
    /// Proves an empty <c>Execute</c> handler is not reported: deleting it disables its action
    /// ( <c>DisableIfNoHandler</c> ) and so every menu item and button using it.
    /// </summary>
    [ Test ]
    procedure TestEmptyExecuteHandlerIsNotReported;
    /// <summary>Proves a handler whose body holds only a comment is not reported: it was left on purpose.</summary>
    [ Test ]
    procedure TestHandlerWithOnlyCommentIsNotReported;
    /// <summary>Proves a handler whose body holds only a directive ( an include ) is not reported: the code is in the include.</summary>
    [ Test ]
    procedure TestHandlerWithOnlyDirectiveIsNotReported;
    /// <summary>
    /// Proves an empty virtual, dynamic, override or message method is not reported: it is there for a descendant to
    /// fill, or to stop what its ancestor does.  The same method without the directive is.
    /// </summary>
    [ Test ]
    procedure TestVirtualMethodIsNotReported;
    /// <summary>Proves a class that names an interface in its ancestor list is left alone: the interface asks for the
    /// method, so it cannot be deleted.</summary>
    [ Test ]
    procedure TestInterfaceImplementationIsNotReported;
    /// <summary>Proves handlers of events the first list left out ( close query, mouse enter and leave, popup, drop
    /// down ) are reported, and those of a nested and of a generic class, under the class's full name.</summary>
    [ Test ]
    procedure TestMoreHandlersAreReported;
    /// <summary>Proves an empty <c>OnUpdate</c> handler is not reported: it keeps a standard action enabled.</summary>
    [ Test ]
    procedure TestEmptyUpdateHandlerIsNotReported;
    /// <summary>Proves the handler after a forward declaration, and one after a method whose <c>begin</c> stands in both
    /// branches of an <c>$IFDEF</c>, are both found: each used to be passed over.</summary>
    [ Test ]
    procedure TestHandlerAfterAnUnfinishedOneIsReported;
    /// <summary>
    /// Proves a method the form assigns to an event is judged by the event: one with a name of its own is reported, also
    /// for a data set's event with no <c>Sender</c>; one also assigned to <c>OnExecute</c>, or to an event where an
    /// empty handler changes something, is not, whatever its name.  A handler's name in another class is not the form's.
    /// </summary>
    [ Test ]
    procedure TestFormAssignmentsDecide;
    /// <summary>Proves the declarations are read past type parameters with constraints, a nested class, a metaclass and a
    /// record: the virtual method after them still belongs to its class.</summary>
    [ Test ]
    procedure TestVirtualMethodInAnInvolvedClass;
    /// <summary>Proves an empty handler that stands in for something is not reported: the OnClick of a button with an action
    /// ( the action would run ), one in an inherited component or a frame ( the ancestor's would run ), and in a form that
    /// descends from another any whose event its own file does not name.</summary>
    [ Test ]
    procedure TestHandlerThatReplacesSomethingIsNotReported;
    /// <summary>Proves a class whose heading stands in both branches of an $IFDEF keeps its virtual methods and its
    /// interfaces, and that a handler with a body in each branch is not taken for its first body.</summary>
    [ Test ]
    procedure TestConditionalCodeIsNotReported;
    /// <summary>Proves the handlers named by a form that descends from another one, or holds a frame, are given out: one may be
    /// a method of the other unit, where nothing shows that it is used.</summary>
    [ Test ]
    procedure TestHandlersAFormBorrows;
    /// <summary>Proves an empty handler named after each event of the list is reported, and none that is named after an event
    /// left out on purpose, where an empty handler changes something.</summary>
    /// <param name="AEvent">The event's name without its On.</param>
    /// <param name="AReported">Whether its empty handler is to be reported.</param>
    [ Test ]
    [ NamedTestCase( 'Click', 'Click,True' ) ]
    [ NamedTestCase( 'Change', 'Change,True' ) ]
    [ NamedTestCase( 'Create', 'Create,True' ) ]
    [ NamedTestCase( 'Destroy', 'Destroy,True' ) ]
    [ NamedTestCase( 'Show', 'Show,True' ) ]
    [ NamedTestCase( 'Hide', 'Hide,True' ) ]
    [ NamedTestCase( 'Close', 'Close,True' ) ]
    [ NamedTestCase( 'CloseQuery', 'CloseQuery,True' ) ]
    [ NamedTestCase( 'Activate', 'Activate,True' ) ]
    [ NamedTestCase( 'Enter', 'Enter,True' ) ]
    [ NamedTestCase( 'Exit', 'Exit,True' ) ]
    [ NamedTestCase( 'KeyDown', 'KeyDown,True' ) ]
    [ NamedTestCase( 'KeyUp', 'KeyUp,True' ) ]
    [ NamedTestCase( 'KeyPress', 'KeyPress,True' ) ]
    [ NamedTestCase( 'MouseDown', 'MouseDown,True' ) ]
    [ NamedTestCase( 'MouseUp', 'MouseUp,True' ) ]
    [ NamedTestCase( 'MouseMove', 'MouseMove,True' ) ]
    [ NamedTestCase( 'MouseLeave', 'MouseLeave,True' ) ]
    [ NamedTestCase( 'Timer', 'Timer,True' ) ]
    [ NamedTestCase( 'Paint', 'Paint,True' ) ]
    [ NamedTestCase( 'Resize', 'Resize,True' ) ]
    [ NamedTestCase( 'Scroll', 'Scroll,True' ) ]
    [ NamedTestCase( 'Validate', 'Validate,True' ) ]
    [ NamedTestCase( 'Notify', 'Notify,True' ) ]
    [ NamedTestCase( 'Popup', 'Popup,True' ) ]
    [ NamedTestCase( 'DropDown', 'DropDown,True' ) ]
    [ NamedTestCase( 'CloseUp', 'CloseUp,True' ) ]
    [ NamedTestCase( 'Execute', 'Execute,False' ) ]
    [ NamedTestCase( 'Update', 'Update,False' ) ]
    [ NamedTestCase( 'Select', 'Select,False' ) ]
    [ NamedTestCase( 'DragOver', 'DragOver,False' ) ]
    [ NamedTestCase( 'GetText', 'GetText,False' ) ]
    [ NamedTestCase( 'Exception', 'Exception,False' ) ]
    [ NamedTestCase( 'DataStateChange', 'DataStateChange,False' ) ]
    procedure TestEachEventName( const AEvent: string; AReported: Boolean );
    /// <summary>Proves a handler that does something is never reported, whatever its one statement is: the user is invited to
    /// delete what is.</summary>
    /// <param name="ABody">The statement between begin and end.</param>
    [ Test ]
    [ NamedTestCase( 'call', 'DoIt;' ) ]
    [ NamedTestCase( 'inherited', 'inherited;' ) ]
    [ NamedTestCase( 'assignment', 'Tag := 1' ) ]
    [ NamedTestCase( 'block', 'begin DoIt; end;' ) ]
    [ NamedTestCase( 'case', 'case Tag of 1: ; end;' ) ]
    [ NamedTestCase( 'try', 'try finally end;' ) ]
    [ NamedTestCase( 'asm', 'asm nop end;' ) ]
    procedure TestHandlerWithAStatementIsNotReported( const ABody: string );
    /// <summary>
    /// Proves an empty handler that changes what the component does only by being there is not reported: a grid with an
    /// <c>OnEditButtonClick</c> does not open its own editor, and a file dialog with an <c>OnShow</c> or an
    /// <c>OnClose</c> is the old Windows one.  The same event of a form, and the click of a button named EditButton, are.
    /// </summary>
    [ Test ]
    procedure TestHandlerThatCountsByBeingThereIsNotReported;
    /// <summary>Proves the interface list of a generic class is seen when its heading has no blank before the equals sign:
    /// its methods were reported, and deleting them breaks the interface.</summary>
    [ Test ]
    procedure TestGenericImplementerWithoutBlanks;
  end;

implementation

uses
  System.SysUtils, EmptyEventHandlerCore;

/// <summary>Wraps one method implementation in a minimal unit for the analyser.</summary>
/// <param name="AMethod">The method's full implementation text.</param>
/// <returns>The unit source as UTF-8.</returns>
function UnitWith( const AMethod: string ): UTF8String;
begin
  Result            := UTF8String( 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak +
    AMethod + sLineBreak + 'end.' );
end;

procedure TTestEmptyEventHandlerCore.TestEmptyClickHandlerIsReported;
begin
  var aFound        := TEmptyHandlerAnalyzer.AnalyzeUnit(
    UnitWith( 'procedure TForm1.Button1Click( Sender: TObject );' + sLineBreak + 'begin' + sLineBreak + 'end;' ),
    'C:\U.pas' );
  Assert.AreEqual( 1, Length( aFound ), 'the empty Click handler is reported' );
  Assert.AreEqual( 'Button1Click', aFound[ 0 ].MethodName );
  Assert.AreEqual( 'TForm1', aFound[ 0 ].ClassName );
  Assert.AreEqual( 4, aFound[ 0 ].LineNumber, 'the line of the procedure keyword' );
end;

procedure TTestEmptyEventHandlerCore.TestEmptyExecuteHandlerIsNotReported;
begin
  var aFound        := TEmptyHandlerAnalyzer.AnalyzeUnit(
    UnitWith( 'procedure TForm1.actFileExecute( Sender: TObject );' + sLineBreak + 'begin' + sLineBreak + 'end;' ),
    'C:\U.pas' );
  Assert.AreEqual( 0, Length( aFound ), 'an empty OnExecute keeps its action enabled, so it is not reported' );
end;

procedure TTestEmptyEventHandlerCore.TestHandlerWithOnlyCommentIsNotReported;
begin
  var aFound        := TEmptyHandlerAnalyzer.AnalyzeUnit(
    UnitWith( 'procedure TForm1.Edit1Change( Sender: TObject );' + sLineBreak + 'begin' + sLineBreak +
      '  // Nothing to do: assigned so the designer keeps the link.' + sLineBreak + 'end;' ),
    'C:\U.pas' );
  Assert.AreEqual( 0, Length( aFound ), 'a handler holding a comment was left on purpose' );
end;

procedure TTestEmptyEventHandlerCore.TestHandlerWithOnlyDirectiveIsNotReported;
begin
  var aFound        := TEmptyHandlerAnalyzer.AnalyzeUnit(
    UnitWith( 'procedure TForm1.Edit1Change( Sender: TObject );' + sLineBreak + 'begin' + sLineBreak +
      '  {$I Edit1Change.inc}' + sLineBreak + 'end;' ),
    'C:\U.pas' );
  Assert.AreEqual( 0, Length( aFound ), 'a handler holding an include has its code in the include' );
end;

/// <summary>The handlers reported for a unit, as "Class.Method" separated by commas.</summary>
/// <param name="AInterface">The unit's interface section.</param>
/// <param name="AImplementation">Its implementation section.</param>
/// <returns>The names in the order found.</returns>
function Reported( const AInterface, AImplementation: string ): string;
begin
  Result            := '';
  for var rInfo in TEmptyHandlerAnalyzer.AnalyzeUnit( UTF8String( 'unit U;' + sLineBreak + 'interface' + sLineBreak + AInterface +
    sLineBreak + 'implementation' + sLineBreak + AImplementation + sLineBreak + 'end.' ), 'C:\U.pas' ) do
    Result          := Result + ',' + rInfo.ClassName + '.' + rInfo.MethodName;
  Result            := Copy( Result, 2, MaxInt );
end;

procedure TTestEmptyEventHandlerCore.TestVirtualMethodIsNotReported;
begin
  for var sDirective in [ 'virtual', 'dynamic', 'override', 'message 42' ] do
    Assert.AreEqual( 'TBase.OtherChange', Reported(
      'type TBase = class( TObject )' + sLineBreak + 'protected' + sLineBreak +
      'procedure DoChange( Sender: TObject ); ' + sDirective + ';' + sLineBreak +
      'procedure OtherChange( Sender: TObject );' + sLineBreak + 'end;',
      'procedure TBase.DoChange( Sender: TObject ); begin end;' + sLineBreak +
      'procedure TBase.OtherChange( Sender: TObject ); begin end;' ), sDirective );
end;

procedure TTestEmptyEventHandlerCore.TestInterfaceImplementationIsNotReported;
begin
  Assert.AreEqual( 'TPlain.BarChange', Reported(
    'type TNull = class( TInterfacedObject, IObserver ) procedure BarChange( Sender: TObject ); end;' + sLineBreak +
    'TPlain = class( TList<Integer> ) procedure BarChange( Sender: TObject ); end;',
    'procedure TNull.BarChange( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TPlain.BarChange( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestMoreHandlersAreReported;
begin
  Assert.AreEqual( 'TForm1.FormCloseQuery,TForm1.PanelMouseEnter,TForm1.PanelMouseLeave,TForm1.MenuPopup,TForm1.ComboDropDown,' +
    'TOuter.TInner.BarClick,TGen.BarClick', Reported( '',
    'procedure TForm1.FormCloseQuery( Sender: TObject; var CanClose: Boolean ); begin end;' + sLineBreak +
    'procedure TForm1.PanelMouseEnter( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.PanelMouseLeave( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.MenuPopup( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.ComboDropDown( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TOuter.TInner.BarClick( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TGen<T, U>.BarClick( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestEmptyUpdateHandlerIsNotReported;
begin
  Assert.AreEqual( '', Reported( '', 'procedure TForm1.actCutUpdate( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestHandlerAfterAnUnfinishedOneIsReported;
begin
  Assert.AreEqual( 'TForm1.Button1Click', Reported( '',
    'procedure SetUpChange( Sender: TObject ); forward;' + sLineBreak +
    'procedure TForm1.Button1Click( Sender: TObject ); begin end;' ), 'after a forward declaration' );
  Assert.AreEqual( 'TForm1.Button1Click', Reported( '',
    'procedure TForm1.FormCreate( Sender: TObject ); begin' + sLineBreak +
    '{$IFDEF A} if X then begin {$ELSE} if Y then begin {$ENDIF} Foo; end; end;' + sLineBreak +
    'procedure TForm1.Button1Click( Sender: TObject ); begin end;' ), 'after a doubled begin' );
end;

procedure TTestEmptyEventHandlerCore.TestFormAssignmentsDecide;
const
  cForm             = 'object Form1: TForm1'#13#10'  OnClick = SaveNow'#13#10'  object Q: TQuery'#13#10 +
    '    AfterScroll = QMoved'#13#10'  end'#13#10'  object A: TAction'#13#10'    OnExecute = RunClick'#13#10'  end'#13#10 +
    '  object B: TButton'#13#10'    OnClick = RunClick'#13#10'    OnDragOver = BoxClick'#13#10'  end'#13#10'end'#13#10;
begin
  var sSource       := 'unit U; interface implementation' + sLineBreak +
    'procedure TForm1.SaveNow( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.QMoved( DataSet: TDataSet ); begin end;' + sLineBreak +
    'procedure TForm1.RunClick( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.BoxClick( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.Other( Sender: TObject ); begin end;' + sLineBreak +
    'procedure THelper.SaveNow( Sender: TObject ); begin end;' + sLineBreak + 'end.';
  var sFound        := '';
  for var rInfo in TEmptyHandlerAnalyzer.AnalyzeUnit( UTF8String( sSource ), 'C:\U.pas', cForm ) do
    sFound          := sFound + rInfo.ClassName + '.' + rInfo.MethodName + '|';
  Assert.AreEqual( 'TForm1.SaveNow|TForm1.QMoved|', sFound );
end;

procedure TTestEmptyEventHandlerCore.TestHandlerThatReplacesSomethingIsNotReported;
const
  cBodies           = 'unit U; interface implementation' + sLineBreak + 'procedure TForm1.AClick( Sender: TObject ); begin end;' +
    sLineBreak + 'procedure TForm1.FormCreate( Sender: TObject ); begin end;' + sLineBreak + 'end.';
begin
  Assert.AreEqual<Integer>( 2, Length( TEmptyHandlerAnalyzer.AnalyzeUnit( cBodies, 'C:\U.pas',
    'object F: '#10'OnClick = AClick'#10'end' ) ), 'a damaged form names no class: both by their names' );
  Assert.AreEqual<Integer>( 1, Length( TEmptyHandlerAnalyzer.AnalyzeUnit( cBodies, 'C:\U.pas',
    'object F: TForm1'#10'object A: TButton'#10'Action = actSave'#10'OnClick = AClick'#10'end'#10'end' ) ), 'an action; FormCreate stays' );
  Assert.AreEqual<Integer>( 0, Length( TEmptyHandlerAnalyzer.AnalyzeUnit( cBodies, 'C:\U.pas',
    'inherited F: TForm1'#10'inherited A: TButton'#10'OnClick = AClick'#10'end'#10'end' ) ), 'a descendant' );
  Assert.AreEqual<Integer>( 1, Length( TEmptyHandlerAnalyzer.AnalyzeUnit( cBodies, 'C:\U.pas',
    'inherited F: TForm1'#10'object A: TButton'#10'OnClick = AClick'#10'end'#10'end' ) ), 'a button of its own' );
end;

procedure TTestEmptyEventHandlerCore.TestConditionalCodeIsNotReported;
begin
  Assert.AreEqual( 'TPlain.BarChange', Reported(
    'type {$IFDEF A} TBtn = class( TButton ) {$ELSE} TBtn = class( TCustomButton ) {$ENDIF}' + sLineBreak +
    'procedure DoChange( Sender: TObject ); override; end;' + sLineBreak +
    'TNull = class( TInterfacedObject, IBar ) procedure BarClick( Sender: TObject ); end;' + sLineBreak +
    'TPlain = class procedure BarChange( Sender: TObject ); procedure TwoClick( Sender: TObject ); end;',
    'procedure TBtn.DoChange( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TNull.BarClick( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TPlain.TwoClick( Sender: TObject ); {$IFDEF A} begin end; {$ELSE} begin Save; end; {$ENDIF}' + sLineBreak +
    '{$IFDEF A} procedure TPlain.NoClick( Sender: TObject ); begin end;' + sLineBreak +
    '{$ELSE} procedure TPlain.NoClick( Sender: TObject ); begin Save; end; {$ENDIF}' + sLineBreak +
    'procedure TPlain.BarChange( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestHandlersAFormBorrows;
const
  cButton           = #10'object A: TButton'#10'OnClick = AClick'#10'end'#10'end';
begin
  Assert.AreEqual( 'ACLICK', string.Join( ',', TEmptyHandlerAnalyzer.BorrowedHandlers( 'inherited F: TForm2' + cButton ) ), 'a descendant' );
  Assert.AreEqual( 'ACLICK', string.Join( ',', TEmptyHandlerAnalyzer.BorrowedHandlers(
    'object F: TForm2'#10'inline R: TFrame1'#10'end' + cButton ) ), 'with a frame' );
  Assert.AreEqual( '', string.Join( ',', TEmptyHandlerAnalyzer.BorrowedHandlers( 'object F: TForm2' + cButton ) ), 'on its own' );
end;

procedure TTestEmptyEventHandlerCore.TestVirtualMethodInAnInvolvedClass;
begin
  Assert.AreEqual( 'TGen.PlainChange', Reported(
    'type' + sLineBreak + 'TMeta = class of TObject;' + sLineBreak + 'TFwd = class;' + sLineBreak +
    'TGen<K: class; V: record> = class( TBase<K, V> )' + sLineBreak +
    'type TInner = class procedure InnerChange( Sender: TObject ); virtual; end;' + sLineBreak +
    'TRec = record A: Integer; end;' + sLineBreak +
    'public procedure Put<T: class>( A: T ); procedure PlainChange( Sender: TObject );' + sLineBreak +
    'procedure DoChange( Sender: TObject ); reintroduce; virtual;' + sLineBreak + 'end;',
    'procedure TGen<K, V>.TInner.InnerChange( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TGen<K, V>.PlainChange( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TGen<K, V>.DoChange( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestEachEventName( const AEvent: string; AReported: Boolean );
begin
  var sExpected     := '';
  if AReported then
    sExpected       := 'TForm1.Thing1' + AEvent;
  Assert.AreEqual( sExpected, Reported( '', 'procedure TForm1.Thing1' + AEvent + '( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestHandlerWithAStatementIsNotReported( const ABody: string );
begin
  Assert.AreEqual( 'TForm1.Button2Click', Reported( '',
    'procedure TForm1.Button1Click( Sender: TObject ); begin ' + ABody + ' end;' + sLineBreak +
    'procedure TForm1.Button2Click( Sender: TObject ); begin end;' ) );
end;

procedure TTestEmptyEventHandlerCore.TestHandlerThatCountsByBeingThereIsNotReported;
const
  FORM_TEXT         = 'object AboutDialog: TAboutDialog'#13#10'  OnShow = AShow'#13#10'  object Grid1: TDBGrid'#13#10 +
    '    OnEditButtonClick = BClick'#13#10'  end'#13#10'  object EditButton: TButton'#13#10'    OnClick = EditButtonClick'#13#10'  end'#13#10 +
    '  object dlgOpen: TOpenDialog'#13#10'    OnClose = CClose'#13#10'    OnShow = CShow'#13#10'    OnCanClose = CClick'#13#10'  end'#13#10 +
    '  object Panel1: TPanel'#13#10'    OnClick = DClick'#13#10'  end'#13#10'end';
begin
  var sSource       := 'unit U; interface implementation ';
  for var sName in TArray<string>.Create( 'AShow', 'BClick', 'EditButtonClick', 'CClose', 'CShow', 'DClick' ) do
    sSource         := sSource + 'procedure TAboutDialog.' + sName + '( Sender: TObject ); begin end; ';
  var sFound        := '';
  for var rInfo in TEmptyHandlerAnalyzer.AnalyzeUnit( UTF8String( sSource + 'end.' ), 'C:\U.pas', FORM_TEXT ) do
    sFound          := sFound + ' ' + rInfo.MethodName;
  Assert.AreEqual( ' AShow EditButtonClick DClick', sFound );

  Assert.AreEqual( 'TForm1.DialogFormShow,TForm1.OpenDialog1Click', Reported( '',
    'procedure TForm1.Grid1EditButtonClick( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.OpenDialog1Show( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.OpenDialogClose( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.DialogFormShow( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TForm1.OpenDialog1Click( Sender: TObject ); begin end;' ), 'assigned in code' );
end;

procedure TTestEmptyEventHandlerCore.TestGenericImplementerWithoutBlanks;
begin
  Assert.AreEqual( 'TPlain<T>.BarChange'.Replace( '<T>', '' ), Reported(
    'type TNull<T>=class( TInterfacedObject, IObserver ) procedure BarChange( Sender: TObject ); end;' + sLineBreak +
    'TPlain<T>=class( TObject ) procedure BarChange( Sender: TObject ); end;',
    'procedure TNull<T>.BarChange( Sender: TObject ); begin end;' + sLineBreak +
    'procedure TPlain<T>.BarChange( Sender: TObject ); begin end;' ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestEmptyEventHandlerCore );

end.
