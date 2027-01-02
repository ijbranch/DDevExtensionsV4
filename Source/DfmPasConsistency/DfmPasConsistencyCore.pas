{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Pure core of the DFM/PAS Consistency check: compares the components a form resource declares
/// with the fields its unit declares.  No ToolsAPI and no VCL, so it is unit-testable outside the
/// IDE; the plugin decides where the two halves come from.
/// </summary>
unit DfmPasConsistencyCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  /// <summary>Classification of a DFM/PAS inconsistency.</summary>
  TInconsistencyType = (
    /// <summary>Component appears in the DFM but is not declared in the PAS.</summary>
    itMissingInPas,
    /// <summary>Field is declared in the PAS but no component exists in the DFM.</summary>
    itMissingInDfm,
    /// <summary>Component exists in both files but the declared types differ.</summary>
    itTypeMismatch
    );

  /// <summary>Detailed description of one inconsistency between a DFM and its PAS unit.</summary>
  TInconsistencyInfo = record
    /// <summary>Bare unit name for display.</summary>
    UnitName: string;
    /// <summary>Component identifier as it appears in the source.</summary>
    ComponentName: string;
    /// <summary>Component type as declared in the DFM (or empty when missing).</summary>
    DfmType: string;
    /// <summary>Field type as declared in the PAS (or empty when missing).</summary>
    PasType: string;
    /// <summary>Classification of the inconsistency.</summary>
    InconsistencyType: TInconsistencyType;
    /// <summary>Absolute path of the DFM file.</summary>
    DfmFileName: string;
    /// <summary>Absolute path of the PAS file.</summary>
    PasFileName: string;
    /// <summary>Line number in the DFM file (0 when not applicable).</summary>
    DfmLineNumber: Integer;
    /// <summary>Line number in the PAS file (0 when not applicable).</summary>
    PasLineNumber: Integer;
  end;

/// <summary>
/// Analyses one form unit by comparing the components declared in its form resource with the
/// field declarations of its unit.
/// </summary>
/// <param name="PasSource">UTF-8 text of the Pascal unit, without a BOM.</param>
/// <param name="DfmBytes">The form resource as stored: text, binary ( TPF0 ) or a resource stream.</param>
/// <param name="FileName">Absolute path of the PAS file ( used for report metadata ).</param>
/// <returns>The differences found: those in the form by its lines, then those only in the unit by its lines.</returns>
function AnalyseFormUnit( const PasSource: UTF8String; const DfmBytes: TBytes;
  const FileName: string ): TArray<TInconsistencyInfo>;

/// <summary>A form resource as text, whatever form it is stored in.</summary>
/// <param name="DfmBytes">Text ( UTF-8 or ANSI ), binary ( TPF0 ) or a resource stream ( $FF header ).</param>
/// <returns>The text form of the resource; empty for no bytes.</returns>
/// <exception cref="EParserError">Raised when a binary resource is malformed.</exception>
function DfmBytesToText( const DfmBytes: TBytes ): string;

/// <summary>Tells whether a class is, by its name, a control the user enters or chooses something with, or a button:
/// those the code usually reads or writes, so that a missing field is worth a look.</summary>
/// <param name="TypeName">The class name, as the form or the unit gives it.</param>
/// <returns>True for an input control or a button; False for anything else, a dataset field, a dialog and a form
/// among them.</returns>
function IsInputControl( const TypeName: string ): Boolean;

implementation

uses
  System.Math, System.Generics.Defaults, DelphiLexer, ConditionalTokens, gllDfmCompare, DecirculariserCore;

type
  /// <summary>One component or field: its name, type and 1-based line.</summary>
  TComponentInfo = record
    /// <summary>Component or field name.</summary>
    Name: string;
    /// <summary>Declared type.</summary>
    TypeName: string;
    /// <summary>1-based line of the declaration.</summary>
    LineNumber: Integer;
  end;

/// <summary>Tells whether a class is a dataset field, which needs no declaration in the unit.</summary>
/// <param name="TypeName">The class name.</param>
/// <returns>True for a name like <c>TStringField</c>.</returns>
function IsDatasetFieldType( const TypeName: string ): Boolean;
var
  UpperType         : string;
begin
  // Dataset field types (TField descendants) don't need explicit PAS declarations
  // They are auto-generated persistent fields accessed via FieldByName or dataset
  UpperType         := UpperCase( TypeName );
  Result            := ( Length( UpperType ) > 5 ) and
    ( UpperType[ 1 ] = 'T' ) and
    ( Copy( UpperType, Length( UpperType ) - 4, 5 ) = 'FIELD' );
end;

const
  /// <summary>What the dataset field classes are called between the <c>T</c> ( and a maker's prefix ) and <c>Field</c>, in upper
  /// case: those of <c>Data.DB</c> a form can hold.</summary>
  CDatasetFieldKinds: array[ 0..39 ] of string = ( 'STRING', 'WIDESTRING', 'INTEGER', 'SMALLINT', 'SHORTINT', 'BYTE', 'WORD',
    'LONGWORD', 'LARGEINT', 'LARGEUINT', 'AUTOINC', 'UNSIGNEDAUTOINC', 'FLOAT', 'SINGLE', 'EXTENDED', 'CURRENCY', 'BCD', 'FMTBCD',
    'BOOLEAN', 'DATE', 'TIME', 'DATETIME', 'SQLTIMESTAMP', 'SQLTIMESTAMPOFFSET', 'BINARY', 'BYTES', 'VARBYTES', 'BLOB', 'MEMO',
    'WIDEMEMO', 'GRAPHIC', 'ADT', 'ARRAY', 'DATASET', 'REFERENCE', 'VARIANT', 'GUID', 'AGGREGATE',
    'INTERFACE', 'IDISPATCH' );

/// <summary>Tells whether a class is, by its name, a dataset field of a known kind, its maker's prefix aside: other classes end
/// in <c>Field</c> too ( <c>TMapField</c> ).</summary>
/// <param name="TypeName">The class name.</param>
/// <returns>True for a name like <c>TStringField</c> or <c>TFDAutoIncField</c>.</returns>
function IsKnownDatasetField( const TypeName: string ): Boolean;
begin
  if IsDatasetFieldType( TypeName ) then
  begin
    var sKind       := UpperCase( Copy( TypeName, 1, Length( TypeName ) - Length( 'Field' ) ) );
    for var sKnown in CDatasetFieldKinds do
      if sKind.EndsWith( sKnown ) then
        Exit( True );
  end;
  Result            := False;
end;

const
  /// <summary>Upper-case endings of classes that are no input control, though their names hold one's letters or start as a
  /// data-aware control's do: dialogs, forms, frames, data sources, labels and navigators.</summary>
  CPassiveEndings   : array[ 0..7 ] of string = ( 'DIALOG', 'DLG', 'FORM', 'FRAME', 'SOURCE', 'LABEL', 'DBTEXT', 'NAVIGATOR' );
  /// <summary>Upper-case endings of input controls, whatever prefix their maker gives them.</summary>
  CInputEndings     : array[ 0..20 ] of string = ( 'EDIT', 'MEMO', 'COMBO', 'COMBOBOX', 'LISTBOX', 'CHECKBOX', 'CHECKGROUP',
    'RADIOBUTTON', 'RADIOGROUP', 'PICKER', 'CALENDAR', 'CALENDARVIEW', 'UPDOWN', 'TRACKBAR', 'SCROLLBAR', 'LISTVIEW',
    'TREEVIEW', 'GRID', 'NUMBERBOX', 'COLORBOX', 'SEARCHBOX' );
  /// <summary>Upper-case parts of a name that mark an input control or a button wherever they stand.</summary>
  CInputParts       : array[ 0..25 ] of string = ( 'TEDIT', 'TMEMO', 'TRICHEDIT', 'TMASKEDIT', 'TCOMBOBOX', 'TLISTBOX',
    'TCHECKBOX', 'TRADIOBUTTON', 'TRADIOGROUP', 'TCHECKLISTBOX', 'TDATETIMEPICKER', 'TMONTHCALENDAR', 'TSPINEDIT', 'TUPDOWN',
    'TTRACKBAR', 'TSCROLLBAR', 'TLISTVIEW', 'TTREEVIEW', 'TSTRINGGRID', 'TDRAWGRID', 'TVALUELIST', 'TOGGLESWITCH', 'TBUTTON',
    'TBITBTN', 'TSPEEDBUTTON', 'LABELED' );

function IsInputControl( const TypeName: string ): Boolean;
begin
  var sUpper        := UpperCase( TypeName );
  if IsDatasetFieldType( sUpper ) then
    Exit( False );
  for var sEnding in CPassiveEndings do
    if sUpper.EndsWith( sEnding ) then
      Exit( False );
  for var sEnding in CInputEndings do
    if sUpper.EndsWith( sEnding ) then
      Exit( True );
  for var sPart in CInputParts do
    if sUpper.Contains( sPart ) then
      Exit( True );
  // The VCL's hot key box by its whole name: a component of that ending may be a global shortcut, which shows nothing.
  // TDB: the data-aware controls; TCX: the DevExpress editors
  Result            := ( sUpper = 'THOTKEY' ) or sUpper.StartsWith( 'TDB' ) or sUpper.StartsWith( 'TCX' );
end;

/// <summary>Tells whether a field's class is one no form holds as a component ( a list, a stream, a record ).</summary>
/// <param name="TypeName">The class name, without type arguments.</param>
/// <returns>True when a field of it is not expected in the form.</returns>
function IsNonComponentType( const TypeName: string ): Boolean;
var
  UpperType         : string;
begin
  if TypeName = '' then
    Exit( False );

  // Filter out common non-component types that are often declared as form fields
  // but are not visual/non-visual components placed on forms
  UpperType         := UpperCase( TypeName );
  { Whole names, or a prefix or suffix no component class has: a substring test also matched
    TListBox, TListView and TStackPanel, so a deleted control of those classes went unreported.  A
    generic field ( TList<TFoo> ) is read as its base name, TList. }
  Result          :=
    // Collection types
    ( UpperType = 'TLIST' ) or
    ( UpperType = 'TOBJECTLIST' ) or
    ( UpperType = 'TINTERFACELIST' ) or
    ( UpperType = 'TCOMPONENTLIST' ) or
    ( UpperType = 'TTHREADLIST' ) or
    UpperType.EndsWith( 'DICTIONARY' ) or
    ( UpperType = 'TSTACK' ) or
    ( UpperType = 'TOBJECTSTACK' ) or
    ( UpperType = 'TQUEUE' ) or
    ( UpperType = 'TOBJECTQUEUE' ) or
    ( UpperType = 'TTHREADEDQUEUE' ) or
    UpperType.StartsWith( 'THASH' ) or
    ( UpperType = 'TSTRINGLIST' ) or
    ( UpperType = 'TSTRINGS' ) or
    // Thread types
    ( UpperType = 'TTHREAD' ) or
    // Stream types
    ( UpperType = 'TFILESTREAM' ) or
    ( UpperType = 'TMEMORYSTREAM' ) or
    ( UpperType = 'TSTRINGSTREAM' ) or
    ( UpperType = 'TBYTESSTREAM' ) or
    ( UpperType = 'THANDLESTREAM' ) or
    ( UpperType = 'TRESOURCESTREAM' ) or
    ( UpperType = 'TBUFFEREDFILESTREAM' ) or
    UpperType.StartsWith( 'TSTREAM' ) or // TStream, TStreamReader, TStreamWriter, TStreamAdapter
    // Graphics objects (not components, usually owned by other components)
    ( UpperType = 'TBITMAP' ) or
    ( UpperType = 'TICON' ) or
    ( UpperType = 'TPICTURE' ) or
    ( UpperType = 'TBRUSH' ) or
    ( UpperType = 'TPEN' ) or
    ( UpperType = 'TFONT' ) or
    ( UpperType = 'TCANVAS' ) or
    // Other common non-component types
    ( UpperType = 'TINIFILE' ) or
    ( UpperType = 'TREGISTRY' ) or
    ( UpperType = 'TXMLNODE' ) or
    ( UpperType = 'TJSONVALUE' ) or
    ( UpperType = 'TJSONOBJECT' ) or
    ( UpperType = 'TJSONARRAY' ) or
    // Value types and records
    ( UpperType = 'TPOINT' ) or
    ( UpperType = 'TRECT' ) or
    ( UpperType = 'TSIZE' ) or
    ( UpperType = 'TSHIFTSTATE' ) or
    ( UpperType = 'TGUID' ) or
    // Action/event types (often from method parameters)
    ( UpperType = 'TCLOSEACTION' ) or
    ( UpperType = 'TDATAACTION' ) or
    ( UpperType = 'TCUSTOMFORM' ) or
    // State types (used in event handlers)
    UpperType.EndsWith( 'STATE' ) or // TGridDrawState, TOwnerDrawState, etc.
    UpperType.EndsWith( 'ACTIVITY' ) or // TMouseActivity, etc.
    // Abstract base classes often used as variable types, not placed components
    ( UpperType = 'TDATASET' ) or
    ( UpperType = 'TFIELD' ) or
    ( UpperType = 'TCOMPONENT' ) or
    ( UpperType = 'TCONTROL' ) or
    ( UpperType = 'TWINCONTROL' ) or
    // Interface types (start with I, not T, but check anyway)
    ( TypeName[ 1 ] = 'I' );
end;

/// <summary>Collects the components a form declares itself: not its inherited ones, nor those inside a frame.</summary>
/// <param name="DfmSource">Text form of the form resource.</param>
/// <param name="DfmComponents">Receives them by upper-case name.</param>
/// <param name="RootType">Receives the class the root object names ( "object Form1: TForm1" ); empty without one.</param>
procedure ParseDfmComponents( const DfmSource: string; DfmComponents: TDictionary<string, TComponentInfo>; out RootType: string );
var
  Lines             : TStringList;
  I                 : Integer;
  TrimmedLine, LowerLine, Keyword: string;
  CompInfo          : TComponentInfo;
  ColonPos          : Integer;
  CollectionDepth   : Integer; // Track < > collection blocks
  { One entry per open object: True when it lies inside an "inline" frame. }
  InFrame           : TStack<Boolean>;
begin
  RootType          := '';
  Lines             := TStringList.Create;
  InFrame           := TStack<Boolean>.Create;
  try
    Lines.Text      := DfmSource;
    CollectionDepth := 0;

    for I := 0 to Lines.Count - 1 do
    begin
      TrimmedLine   := Trim( Lines[ I ] );

      // Track collection blocks (< >) - these contain item/end pairs we must ignore
      // Collection properties look like: Items = < ... > (potentially multi-line)
      { Only a line ENDING in "= <" opens one ( an empty "= <>" opens none ): a string value holding
        "= <" ( SQL, a caption ) is quoted, so it ends in a quote or a "+", and must not hide the
        objects after it. }
      if TrimmedLine.EndsWith( '= <' ) then
        Inc( CollectionDepth )
      else if ( CollectionDepth > 0 ) and TrimmedLine.EndsWith( '>' ) and ( not TrimmedLine.EndsWith( '= <>' ) ) then
        Dec( CollectionDepth );

      // Skip processing if we're inside a collection block
      if CollectionDepth > 0 then
        Continue;

      LowerLine     := LowerCase( TrimmedLine );
      if LowerLine.StartsWith( 'object ' ) then
        Keyword     := 'object'
      else if LowerLine.StartsWith( 'inherited ' ) then
        Keyword     := 'inherited'
      else if LowerLine.StartsWith( 'inline ' ) then
        Keyword     := 'inline'
      else
        Keyword     := '';

      if ( Keyword <> '' ) then
      begin
        var bParentInFrame := ( InFrame.Count > 0 ) and InFrame.Peek;
        var bIsRoot := ( InFrame.Count = 0 );
        InFrame.Push( bParentInFrame or ( Keyword = 'inline' ) );

        if bIsRoot and ( RootType = '' ) and ( Pos( ':', TrimmedLine ) > 0 ) then
        begin
          RootType := Trim( Copy( TrimmedLine, Pos( ':', TrimmedLine ) + 1, MaxInt ) );
          if ( Pos( ' ', RootType ) > 0 ) then
            RootType := Copy( RootType, 1, Pos( ' ', RootType ) - 1 );
        end;

        { The form itself is not a field.  Neither is anything inside an inline frame ( the frame
          declares it ), nor an "inherited" component ( its ancestor class declares it ). }
        if bIsRoot or bParentInFrame or ( Keyword = 'inherited' ) then
          Continue;

        TrimmedLine := Trim( Copy( TrimmedLine, Length( Keyword ) + 2, MaxInt ) );
        ColonPos    := Pos( ':', TrimmedLine );
        if ColonPos > 0 then
        begin
          CompInfo.Name := Trim( Copy( TrimmedLine, 1, ColonPos - 1 ) );
          CompInfo.TypeName := Trim( Copy( TrimmedLine, ColonPos + 1, MaxInt ) );
          // An "[n]" child-order suffix ( "object X: TButton [0]" ) is not part of the type.
          if ( Pos( ' ', CompInfo.TypeName ) > 0 ) then
            CompInfo.TypeName := Copy( CompInfo.TypeName, 1, Pos( ' ', CompInfo.TypeName ) - 1 );
          CompInfo.LineNumber := I + 1;

          DfmComponents.AddOrSetValue( UpperCase( CompInfo.Name ), CompInfo );
        end;
      end
      else if SameText( TrimmedLine, 'end' ) then
      begin
        if ( InFrame.Count > 0 ) then
          InFrame.Pop;
      end;
    end;
  finally
    InFrame.Free;
    Lines.Free;
  end;
end;

/// <summary>A name as the form writes it: without the <c>&amp;</c> that escapes one spelled like a keyword.</summary>
/// <param name="Token">The name's token.</param>
/// <returns>The name.</returns>
function NameOf( Token: TToken ): string;
begin
  Result            := Token.Value;
  if Result.StartsWith( '&' ) then
    Result          := Result.Substring( 1 );
end;

/// <summary>Collects the published fields of the form's class.</summary>
/// <param name="PasSource">UTF-8 text of the unit.</param>
/// <param name="RootType">The form's class: the only one read; empty for any class.</param>
/// <param name="PasComponents">Receives the fields by upper-case name.</param>
procedure ParsePasComponents( const PasSource: UTF8String; const RootType: string;
  PasComponents: TDictionary<string, TComponentInfo> );
var
  Lexer             : TDelphiLexer;
  Token             : TToken;
  PasInfo           : TComponentInfo;
  InType            : Boolean;
  InFormClass       : Boolean;
  CurrentFieldType  : string;
  { True straight after a field's type was read: a "." then continues a unit-qualified type. }
  TypeRead          : Boolean;
  InPublished       : Boolean;
  ExpectingType     : Boolean;
  Done              : Boolean;
  ParenDepth        : Integer;
  PrevKind          : TTokenKind;
  { Name before the last "=", and whether it opened the form's class: the next token is the first in it. }
  LastIdent         : string;
  bPending          : Boolean;
  { True after "class var", "class threadvar" or "const" in the form's class, until its next section: no components there. }
  InStaticSection   : Boolean;
  { Nesting inside the form class: 1 in its body, more inside a nested record or class. }
  ClassDepth        : Integer;
  { The names of the field declaration being read ( "Button1, Button2: TButton;" ). }
  FieldNames        : TList<TPair<string, Integer>>;

  { True when the class or record at the current token has a body, which its own "end" closes: not "TX = class;", "class of TX",
    "class( TX );" or the constraint "<T: record>". }
  function HasBody: Boolean;
  var
    Next            : TToken;
    Index           : Integer;

    { Goes to the next token of code, nil at the end; the read position stays. }
    procedure Advance;
    begin
      repeat
        Inc( Index );
        while ( Lexer.Count <= Index ) and ( Lexer.GetToken <> nil ) do
          ;
        if Lexer.Count <= Index then
          Next      := nil
        else
          Next      := Lexer.Tokens[ Index ];
      until ( Next = nil ) or ( Next.Kind not in [ tkComment, tkDirective ] );
    end;

  begin
    Index           := Token.TokenIndex;
    Advance;
    while ( Next <> nil ) and ( Next.Kind in [ tkI_sealed, tkI_abstract ] ) do
      Advance;
    if ( Next <> nil ) and ( Next.Kind = tkLParan ) then
    begin
      while ( Next <> nil ) and ( Next.Kind <> tkRParan ) do
        Advance;
      if Next <> nil then
        Advance;
    end;
    Result          := ( Next <> nil ) and ( Next.Kind not in [ tkSemicolon, tkI_of, tkComma, tkGreaterThan ] );
  end;

  procedure OpenFormClass;
  begin
    InFormClass     := True;
    ClassDepth      := 1;
    InPublished     := True; // Fields before any visibility are published by default
    InStaticSection := False;
    ExpectingType   := False;
    FieldNames.Clear;
  end;

  procedure SkipDeclaration;
  begin
    // Skip to end of declaration - must handle parentheses for parameters and an array property's brackets
    // e.g., procedure Foo(Sender: TObject; var Action: TCloseAction);
    // The semicolon inside () or [] separates parameters, not the end of declaration
    // Each branch of a conditional starts at the depth its block started at, or at 0 when that was before the declaration:
    // both branches are read, and may each hold the "(" or ")" of the same list.
    ParenDepth      := 0;
    var BlockDepths : TArray<Integer> := nil;
    while Lexer.NextToken( Token ) do
    begin
      if Token.Kind = tkDirective then
      begin
        var bIsElse : Boolean;
        var iNesting := DirectiveNesting( Token.Value, bIsElse );
        if iNesting > 0 then
          BlockDepths := BlockDepths + [ ParenDepth ]
        else if bIsElse then
        begin
          if BlockDepths = nil then
            ParenDepth := 0
          else
            ParenDepth := BlockDepths[ High( BlockDepths ) ];
        end
        else if ( iNesting < 0 ) and ( BlockDepths <> nil ) then
          SetLength( BlockDepths, High( BlockDepths ) );
      end
      else if Token.Kind in [ tkLParan, tkLBracket ] then
        Inc( ParenDepth )
      else if Token.Kind in [ tkRParan, tkRBracket ] then
        Dec( ParenDepth )
      else if ( Token.Kind = tkSemicolon ) and ( ParenDepth = 0 ) then
        Break;
    end;
  end;

begin
  FieldNames        := TList<TPair<string, Integer>>.Create;
  Lexer             := TDelphiLexer.Create( '', PasSource );
  try
    InType          := False;
    InFormClass     := False;
    InPublished     := False;
    InStaticSection := False;
    ExpectingType   := False;
    TypeRead        := False;
    Done            := False;
    PrevKind        := tkComment;
    LastIdent       := '';

    bPending        := False;
    ClassDepth      := 0;

    while ( not Done ) and Lexer.NextToken( Token ) do
    begin
      if ( Token.Kind in [ tkComment, tkDirective ] ) then
        Continue;
      var bAfterType := TypeRead;
      TypeRead      := False;

      if bPending then
      begin
        bPending    := False;
        OpenFormClass;
        if ( Token.Kind = tkLParan ) then
        begin
          // The heritage list "( TForm, IFoo )" holds no fields.
          ParenDepth := 1;
          while ( ParenDepth > 0 ) and Lexer.NextToken( Token ) do
            if Token.Kind = tkLParan then
              Inc( ParenDepth )
            else if Token.Kind = tkRParan then
              Dec( ParenDepth );
          PrevKind  := tkRParan;
          Continue;
        end;
      end;

      case Token.Kind of
        tkI_type:
          InType    := True;

        tkI_implementation:
          Done      := True; // Stop at implementation - Break only exits case, not while

        tkI_class, tkI_record:
          if InFormClass and ( ClassDepth = 1 ) and ( Token.Kind = tkI_class ) and ( PrevKind = tkEqual ) and ( RootType <> '' ) and
            ( FieldNames.Count > 0 ) and SameText( FieldNames[ FieldNames.Count - 1 ].Key, RootType ) then
            // The same class again, before its "end": the heading of the other {$IFDEF} branch.
            bPending := HasBody
          else if InFormClass then
          begin
            // A nested type with a body has its own "end"; "class function" / "class var" is a modifier.
            if ( ( PrevKind in [ tkEqual, tkI_packed ] ) or ( Token.Kind = tkI_record ) ) and HasBody then
              Inc( ClassDepth );
            // The type's name, or the "T" of "TBag<T: record>", is no field
            FieldNames.Clear;
            ExpectingType := False;
          end
            // Only "TName = class" can open the form's class, and only the class the DFM's root
            // object names: other classes in the unit are not the form ( no root known: any class ).
          else if InType and ( PrevKind = tkEqual ) and ( ( RootType = '' ) or SameText( LastIdent, RootType ) ) then
            bPending := HasBody;

        // Not the "object" of "procedure of object"
        tkI_interface, tkI_dispinterface, tkI_object:
          if InFormClass and ( PrevKind in [ tkEqual, tkI_packed ] ) then
          begin
            if HasBody then
              Inc( ClassDepth );
            FieldNames.Clear;
            ExpectingType := False;
          end;

        // A nested class has sections of its own, which end with it
        tkI_private, tkI_protected, tkI_public:
          if ClassDepth = 1 then
          begin
            InPublished := False;
            InStaticSection := False;
          end;

        tkI_published:
          if ClassDepth = 1 then
          begin
            InPublished := True;
            InStaticSection := False;
          end;

        // "class var" and "class threadvar" come here after their "class"; a "var" alone starts fields of the form again
        tkI_var, tkI_threadvar, tkI_const:
          if InFormClass and ( ClassDepth = 1 ) then
          begin
            InStaticSection := ( Token.Kind <> tkI_var ) or ( PrevKind = tkI_class );
            FieldNames.Clear;
            ExpectingType := False;
          end;

        tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_property:
          begin
            SkipDeclaration;
            FieldNames.Clear;
            ExpectingType := False;
          end;

        tkI_end:
          if InFormClass then
          begin
            Dec( ClassDepth );
            // Reading goes on: the other {$IFDEF} branch may hold the form's class again.
            if ( ClassDepth <= 0 ) then
              InFormClass := False;
          end;
      else
        if Token.Kind >= tkIdent then
        begin
          if ( not InFormClass ) then
            LastIdent := NameOf( Token )
          else if ( ClassDepth = 1 ) and InPublished and not InStaticSection then
          begin
            if ExpectingType then
            begin
              // This is the type: every name of the list gets it.
              // In "Vcl.StdCtrls.TButton" each part replaces the last: the DFM names the class alone,
              // so the names stay listed until the declaration ends.
              CurrentFieldType := NameOf( Token );
              for var Field in FieldNames do
              begin
                PasInfo.Name := Field.Key;
                PasInfo.TypeName := CurrentFieldType;
                PasInfo.LineNumber := Field.Value; // Use line from field name, not type
                PasComponents.AddOrSetValue( UpperCase( Field.Key ), PasInfo );
              end;
              ExpectingType := False;
              TypeRead := True;
            end
            else
            begin
              // A field name; after a comma it joins the list ( "Button1, Button2: TButton" ).
              // Token.Line is 0-based, convert to 1-based for display
              if ( PrevKind <> tkComma ) then
                FieldNames.Clear;
              FieldNames.Add( TPair<string, Integer>.Create( NameOf( Token ), Token.Line + 1 ) );
            end;
          end;
        end
        else if Token.Kind = tkColon then
        begin
          if InFormClass and ( FieldNames.Count > 0 ) then
            ExpectingType := True;
        end
        else if Token.Kind = tkQualifier then
        begin
          if bAfterType and ( FieldNames.Count > 0 ) then
            ExpectingType := True;
        end
        else if Token.Kind = tkSemicolon then
        begin
          ExpectingType := False;
          FieldNames.Clear;
        end;
      end;
      if Token = nil then // the text ends inside a declaration
        Break;
      PrevKind      := Token.Kind;
    end;
  finally
    Lexer.Free;
    FieldNames.Free;
  end;
end;

/// <summary>Collects the names a unit assigns to ( <c>Name := ...</c> ) or hands to a routine as an argument of their own, which
/// may be a <c>var</c> or <c>out</c> one, whatever they belong to.</summary>
/// <param name="PasSource">UTF-8 text of the unit.</param>
/// <param name="Names">Receives them in upper case.</param>
procedure CollectSetNames( const PasSource: UTF8String; Names: TDictionary<string, Boolean> );
var
  Lexer             : TDelphiLexer;
  Token             : TToken;
begin
  Lexer             := TDelphiLexer.Create( '', PasSource );
  try
    var LastName    := '';
    var bIsArgument := False; // the name stands alone after the "(" or "," of a list
    var PrevKind    := tkComment;
    var iDepth      := 0;
    while Lexer.NextToken( Token ) do
    begin
      if Token.Kind in [ tkComment, tkDirective ] then
        Continue;
      if ( LastName <> '' ) and ( ( Token.Kind = tkAssign ) or ( bIsArgument and ( Token.Kind in [ tkComma, tkRParan ] ) ) ) then
        Names.AddOrSetValue( LastName, True );
      case Token.Kind of
        tkLParan: Inc( iDepth );
        tkRParan: iDepth := Max( 0, iDepth - 1 );
        tkSemicolon: iDepth := 0; // parentheses split over {$IFDEF} branches must not count on into the next statement
      end;
      if Token.Kind >= tkIdent then
      begin
        LastName    := UpperCase( NameOf( Token ) );
        // "Self.Name" stays what its first part was
        if PrevKind <> tkQualifier then
          bIsArgument := ( iDepth > 0 ) and ( PrevKind in [ tkLParan, tkComma ] );
      end
      else
      begin
        LastName    := '';
        if Token.Kind <> tkQualifier then
          bIsArgument := False;
      end;
      PrevKind      := Token.Kind;
    end;
  finally
    Lexer.Free;
  end;
end;

/// <summary>The order of two results: those in the form first, by its lines, then those only in the unit, by theirs.</summary>
/// <param name="Left">One result.</param>
/// <param name="Right">The other.</param>
/// <returns>Negative when Left comes first, positive when Right does.</returns>
function CompareResults( const Left, Right: TInconsistencyInfo ): Integer;
begin
  Result            := Ord( Left.DfmLineNumber = 0 ) - Ord( Right.DfmLineNumber = 0 );
  if Result = 0 then
    Result          := Left.DfmLineNumber - Right.DfmLineNumber;
  if Result = 0 then
    Result          := Left.PasLineNumber - Right.PasLineNumber;
  if Result = 0 then
    Result          := CompareText( Left.ComponentName, Right.ComponentName ); // two on one line
end;

/// <summary>Compares a form's text resource with its unit.</summary>
/// <param name="PasSource">UTF-8 text of the unit.</param>
/// <param name="DfmSource">Text form of the form resource.</param>
/// <param name="FileName">Absolute path of the PAS file.</param>
/// <returns>The differences found.</returns>
function AnalyseFormUnitText( const PasSource: UTF8String; const DfmSource: string;
  const FileName: string ): TArray<TInconsistencyInfo>;
var
  DfmComponents     : TDictionary<string, TComponentInfo>;
  PasComponents     : TDictionary<string, TComponentInfo>;
  Results           : TList<TInconsistencyInfo>;
  Info              : TInconsistencyInfo;
  { The class the DFM's root object names ( "object Form1: TForm1" ): the only class compared. }
  RootType          : string;
  Key               : string;
  DfmInfo, PasInfo  : TComponentInfo;
  { The names the unit sets; nil until a dataset field is missing in the form. }
  SetNames          : TDictionary<string, Boolean>;

  { True when a dataset field that the form does not have was one of its own: of a known kind, and not made or looked up by the
    unit itself. }
  function IsLeftoverDatasetField( const TypeName, UpperName: string ): Boolean;
  begin
    if not IsKnownDatasetField( TypeName ) then
      Exit( False );
    if SetNames = nil then
    begin
      SetNames      := TDictionary<string, Boolean>.Create;
      CollectSetNames( PasSource, SetNames );
    end;
    Result          := not SetNames.ContainsKey( UpperName );
  end;

begin
  SetNames          := nil;
  DfmComponents     := TDictionary<string, TComponentInfo>.Create;
  PasComponents     := TDictionary<string, TComponentInfo>.Create;
  Results           := TList<TInconsistencyInfo>.Create;
  try
    // Parse DFM for component definitions
    ParseDfmComponents( DfmSource, DfmComponents, RootType );

    // Parse PAS for field declarations
    ParsePasComponents( PasSource, RootType, PasComponents );

    // Compare: Find components in DFM but not in PAS
    for Key in DfmComponents.Keys do
    begin
      DfmInfo := DfmComponents[ Key ];
      if not PasComponents.TryGetValue( Key, PasInfo ) then
      begin
        // A dataset field works without a declaration: the code can use FieldByName
        if IsDatasetFieldType( DfmInfo.TypeName ) then
          Continue;
        Info.UnitName := ChangeFileExt( ExtractFileName( FileName ), '' );
        Info.ComponentName := DfmInfo.Name;
        Info.DfmType := DfmInfo.TypeName;
        Info.PasType := '';
        Info.InconsistencyType := itMissingInPas;
        Info.DfmFileName := ChangeFileExt( FileName, '.dfm' );
        Info.PasFileName := FileName;
        Info.DfmLineNumber := DfmInfo.LineNumber;
        Info.PasLineNumber := 0; // Not in PAS
        Results.Add( Info );
      end
      else
      begin
        // Check type mismatch
        if not SameText( DfmInfo.TypeName, PasInfo.TypeName ) then
        begin
          Info.UnitName := ChangeFileExt( ExtractFileName( FileName ), '' );
          Info.ComponentName := DfmInfo.Name;
          Info.DfmType := DfmInfo.TypeName;
          Info.PasType := PasInfo.TypeName;
          Info.InconsistencyType := itTypeMismatch;
          Info.DfmFileName := ChangeFileExt( FileName, '.dfm' );
          Info.PasFileName := FileName;
          Info.DfmLineNumber := DfmInfo.LineNumber;
          Info.PasLineNumber := PasInfo.LineNumber;
          Results.Add( Info );
        end;
      end;
    end;

    // Compare: Find fields in PAS but not in DFM (only likely component types)
    for Key in PasComponents.Keys do
    begin
      PasInfo := PasComponents[ Key ];
      // Only check if it looks like a component type (starts with T)
      // and is not a common non-component type, nor a dataset field the code makes or looks up itself
      if ( Length( PasInfo.TypeName ) > 1 ) and ( PasInfo.TypeName[ 1 ] = 'T' ) and
        not DfmComponents.ContainsKey( Key ) and
        not IsNonComponentType( PasInfo.TypeName ) and
        ( not IsDatasetFieldType( PasInfo.TypeName ) or IsLeftoverDatasetField( PasInfo.TypeName, Key ) ) then
      begin
        Info.UnitName := ChangeFileExt( ExtractFileName( FileName ), '' );
        Info.ComponentName := PasInfo.Name;
        Info.DfmType := '';
        Info.PasType := PasInfo.TypeName;
        Info.InconsistencyType := itMissingInDfm;
        Info.DfmFileName := ChangeFileExt( FileName, '.dfm' );
        Info.PasFileName := FileName;
        Info.DfmLineNumber := 0; // Not in DFM
        Info.PasLineNumber := PasInfo.LineNumber;
        Results.Add( Info );
      end;
    end;

    // The dictionaries hold them in no order
    Results.Sort( TComparer<TInconsistencyInfo>.Construct( CompareResults ) );
    Result          := Results.ToArray;
  finally
    SetNames.Free;
    DfmComponents.Free;
    PasComponents.Free;
    Results.Free;
  end;
end;

function DfmBytesToText( const DfmBytes: TBytes ): string;
var
  Input, Output     : TMemoryStream;
begin
  if ( Length( DfmBytes ) = 0 ) then
    Exit( '' );

  { Binary ( TPF0 ) and resource-stream ( $FF header, as the designer hands a form out ) resources
    are converted by the RTL; anything else is already text. }
  var bBinary       := ( DfmBytes[ 0 ] <> $FF ) and IsBinaryDfm( DfmBytes );
  { FF FE / FE FF is a UTF-16 text DFM, not a resource stream: DecodeSourceBytes reads it. }
  var bUtf16        := ( Length( DfmBytes ) >= 2 ) and ( ( ( DfmBytes[ 0 ] = $FF ) and ( DfmBytes[ 1 ] = $FE ) ) or
    ( ( DfmBytes[ 0 ] = $FE ) and ( DfmBytes[ 1 ] = $FF ) ) );
  var bResource     := ( not bUtf16 ) and ( DfmBytes[ 0 ] = $FF );
  if ( not ( bBinary or bResource ) ) then
    Exit( string( DecodeSourceBytes( DfmBytes ) ) );

  Input             := TMemoryStream.Create;
  Output            := TMemoryStream.Create;
  try
    Input.WriteBuffer( DfmBytes[ 0 ], Length( DfmBytes ) );
    Input.Position  := 0;
    if bBinary then
      ObjectBinaryToText( Input, Output )
    else
      ObjectResourceToText( Input, Output );
    var Text: TBytes;
    SetLength( Text, Output.Size );
    if ( Output.Size > 0 ) then
      Move( Output.Memory^, Text[ 0 ], Output.Size );
    Result          := string( DecodeSourceBytes( Text ) );
  finally
    Output.Free;
    Input.Free;
  end;
end;

function AnalyseFormUnit( const PasSource: UTF8String; const DfmBytes: TBytes;
  const FileName: string ): TArray<TInconsistencyInfo>;
begin
  Result            := AnalyseFormUnitText( PasSource, DfmBytesToText( DfmBytes ), FileName );
end;

end.

