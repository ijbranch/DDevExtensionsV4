{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Pure analysis core of the Dead Code Detector: collects the procedures, functions and class
/// fields declared in a set of units, then scans the same units for references and reports the
/// symbols nothing refers to.
/// </summary>
/// <remarks>
/// RTL and <c>DelphiLexer</c> only - no ToolsAPI, no VCL - so it is unit-testable outside the IDE
/// like the other <c>*Core</c> units.  Detection is heuristic and deliberately errs on the side of
/// "referenced": published, virtual / override / abstract members, constructors, destructors and
/// event-handler-shaped methods are never reported, nor are message handlers and declarations
/// carrying an attribute (used through RTTI, not by name).  A name in a unit's form file is a
/// reference.  The default section of a class that may stream ( its ancestry leaves the scanned
/// units, or the unit switches type information on ) counts as published, and the methods of a class
/// that lists an interface the scanned units do not declare are not judged: any of them may implement it.
/// </remarks>
unit DeadCodeCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  /// <summary>Reads a source file for the reference scan.</summary>
  /// <param name="FileName">Full path of the file.</param>
  /// <param name="Source">Receives its text as UTF-8 without a BOM.</param>
  /// <returns>False when the file cannot be read.</returns>
  TReadSourceFunc = reference to function( const FileName: string; out Source: UTF8String ): Boolean;

  /// <summary>A class or interface the scanned units declare, with what its header lists.</summary>
  TDeclaredType = class
  public
    /// <summary>Upper-case name, without generic parameters.</summary>
    Name: string;
    /// <summary>The upper-case path of the unit outside the project that declares it; empty for a type of the project.</summary>
    OutsideUnit: string;
    /// <summary>True for an interface, False for a class.</summary>
    IsInterface: Boolean;
    /// <summary>True when the unit switches type information on ( <c>{$M+}</c>, <c>{$TYPEINFO ON}</c> ).</summary>
    HasTypeInfo: Boolean;
    /// <summary>True when the unit switches method information on ( <c>{$METHODINFO ON}</c> ).</summary>
    HasMethodInfo: Boolean;
    /// <summary>Upper-case name of the ancestor class; empty when the header names none, and for an interface.</summary>
    ParentClass: string;
    /// <summary>Upper-case names of the interfaces the header lists ( for an interface, its ancestor ).</summary>
    Interfaces: TArray<string>;
    /// <summary>Upper-case type names of the properties that implement an interface for the class ( <c>implements</c> ).</summary>
    Delegates: TArray<string>;
    /// <summary>Upper-case method names: for an interface those it declares, for a class those that implement one the
    /// scanned units declare.</summary>
    Methods: TArray<string>;
    /// <summary>For a class: a method may implement an interface the scanned units do not declare, so none is judged.  For an
    /// interface: its body includes a file, so it may have methods that are not in <c>Methods</c>.</summary>
    MethodsUnknown: Boolean;
  end;

  /// <summary>One reported dead-code finding.</summary>
  TDeadCodeItem = record
    /// <summary>Full path of the file containing the symbol.</summary>
    FileName: string;
    /// <summary>Unit name (without extension).</summary>
    UnitName: string;
    /// <summary>1-based source line of the declaration.</summary>
    Line: Integer;
    /// <summary>Kind of symbol: "Procedure", "Function", "Constructor", "Destructor" or "Field".</summary>
    ElementType: string;
    /// <summary>Name of the symbol (qualified with the class name when applicable).</summary>
    ElementName: string;
    /// <summary>Visibility / placement: "private", "protected", "public", "published", "unit" or "interface".</summary>
    Scope: string;
    /// <summary>Reason for reporting: "Never referenced", with "(check layout)" for a field that has a used field after it.</summary>
    Reason: string;
  end;

  /// <summary>
  /// Mutable record describing a single declared symbol gathered during the collection pass
  /// and updated during the reference-scanning pass.
  /// </summary>
  TSymbolInfo = class
  public
    /// <summary>Identifier name as declared in the source.</summary>
    Name: string;
    /// <summary>Full path of the declaring file.</summary>
    FileName: string;
    /// <summary>Unit name (without extension).</summary>
    UnitName: string;
    /// <summary>1-based source line of the declaration.</summary>
    Line: Integer;
    /// <summary>Byte index (1-based, in the UTF-8 text) of the declaring token, which is not counted as a reference.</summary>
    DeclIndex: Integer;
    /// <summary>Kind of symbol (see <see cref="TDeadCodeItem.ElementType"/>).</summary>
    ElementType: string;
    /// <summary>Visibility / placement (see <see cref="TDeadCodeItem.Scope"/>).</summary>
    Scope: string;
    /// <summary>Set during the reference-scanning pass when at least one reference is found.</summary>
    IsReferenced: Boolean;
    /// <summary>True when the method has the virtual directive.</summary>
    IsVirtual: Boolean;
    /// <summary>True when the method has the override directive.</summary>
    IsOverride: Boolean;
    /// <summary>True when the method has the abstract directive.</summary>
    IsAbstract: Boolean;
    /// <summary>True when the symbol is in a published section (used by RTTI/DFM streaming).</summary>
    IsPublished: Boolean;
    /// <summary>True when the symbol is a constructor.</summary>
    IsConstructor: Boolean;
    /// <summary>True when the symbol is a destructor.</summary>
    IsDestructor: Boolean;
    /// <summary>True when the parameter list resembles a VCL event handler (has Sender: TObject).</summary>
    IsEventHandler: Boolean;
    /// <summary>True for a message handler ("message WM_X") or a dispatch method ("dispid N"): called by number, never by name.</summary>
    IsMessageHandler: Boolean;
    /// <summary>True when the declaration carries an attribute ([Weak], [JSONName(...)], ...): it is used through RTTI.</summary>
    IsAttributed: Boolean;
    /// <summary>True for <c>procedure Register;</c> in a unit's interface, which the IDE calls when it loads a design-time
    /// package.</summary>
    IsPackageRegister: Boolean;
    /// <summary>For methods and fields, the name of the owning class; for a method also that of a record or old-style object.</summary>
    ClassName: string;
    /// <summary>For a method, the class that declares it ( owned by the analyser ); nil for a routine and a record's method.</summary>
    OwnerType: TDeclaredType;
    /// <summary>True for a method before any visibility word: published when its class streams, else public.</summary>
    InDefaultSection: Boolean;
    /// <summary>For a field, the class that declares it ( owned by the analyser ); nil for the others.</summary>
    FieldOwner: TDeclaredType;
    /// <summary>For a field, True when a later field of its class is used, or can be seen by any unit: deleting this one moves
    /// that one, which matters in a class that copies the layout of another.</summary>
    UsedFieldFollows: Boolean;
  end;

  /// <summary>What an include file says, kept because many units include the same one.</summary>
  TIncludeFile = class
  public
    /// <summary>The file could be read.</summary>
    IsRead: Boolean;
    /// <summary>The names it refers to, each once.</summary>
    Names: TArray<string>;
    /// <summary>The files it includes in turn, as written.</summary>
    Includes: TArray<string>;
    /// <summary>It links an object file.</summary>
    LinksObject: Boolean;
  end;

  /// <summary>
  /// Two-pass analyser: <see cref="CollectSymbols"/> over every unit, then
  /// <see cref="ScanForReferences"/>, <see cref="ScanIncludes"/> and <see cref="ScanFormText"/> over
  /// every unit, then <see cref="GetDeadCode"/>.
  /// </summary>
  TDeadCodeAnalyzer = class
  private
    /// <summary>All symbols collected so far (owned).</summary>
    FSymbols: TObjectList<TSymbolInfo>;
    /// <summary>Symbols indexed by upper-cased name, for the reference scan (lists owned, symbols not).</summary>
    FSymbolsByName: TObjectDictionary<string, TList<TSymbolInfo>>;
    /// <summary>User-supplied wildcard ignore patterns, in upper case.</summary>
    FIgnorePatterns: TStringList;
    /// <summary>Backing field for <see cref="CheckProcedures"/>.</summary>
    FCheckProcedures: Boolean;
    /// <summary>Backing field for <see cref="CheckFields"/>.</summary>
    FCheckFields: Boolean;
    /// <summary>
    /// Tokens of declarations that only look like a reference, per upper-case file name the byte indexes: the name of
    /// each symbol collected, the name in an implementation header ("procedure TThing.Bar;") and the directives after a
    /// header or property ("export;", "default;").
    /// </summary>
    FHeaderTokens: TObjectDictionary<string, TDictionary<Integer, Boolean>>;
    /// <summary>The include files read, by upper-case file name: many units include the same one.</summary>
    FIncludeFiles: TObjectDictionary<string, TIncludeFile>;
    /// <summary>The units, by upper-case file name, of whose text a part could not be read ( <see cref="MarkIncomplete"/> ).</summary>
    FIncompleteUnits: TDictionary<string, Boolean>;
    /// <summary>The units, by upper-case file name, that link an object file, themselves or in a file they include: the
    /// object may call any of their routines.</summary>
    FObjectUnits: TDictionary<string, Boolean>;
    /// <summary>The classes and interfaces declared, by upper-case name; a name can be declared more than once.</summary>
    FTypes: TObjectDictionary<string, TObjectList<TDeclaredType>>;
    /// <summary>The tokens of a unit that are no reference ( <see cref="FHeaderTokens"/> ).</summary>
    /// <param name="FileName">The unit.</param>
    /// <returns>Their byte indexes, to read or add to; owned by the analyser.</returns>
    function HeaderTokensOf( const FileName: string ): TDictionary<Integer, Boolean>;
    /// <summary>Adds Symbol to the symbol list and the name index, and its declaring token to the unit's header tokens.</summary>
    /// <param name="Symbol">The symbol to add; ownership passes to the analyser.</param>
    procedure AddSymbol( Symbol: TSymbolInfo );
    /// <summary>Adds a declared class or interface to the type index.</summary>
    /// <param name="DeclaredType">The type; ownership passes to the analyser.</param>
    procedure AddType( DeclaredType: TDeclaredType );
    /// <summary>Marks every symbol a name may refer to as referenced, as far as it is visible from a file.</summary>
    /// <param name="Name">The name as written.</param>
    /// <param name="ScopeFile">The unit the reference belongs to.</param>
    procedure MarkReferenced( const Name, ScopeFile: string );
    // Types are found by the last part of their name, so an interposer ( TForm = class( Vcl.Forms.TForm ) ) is its own
    // ancestor, and a name declared in several units branches.  Every walk over FTypes therefore visits a name once.
    // A type of a unit outside the project proves only that a method may be needed.  It never makes a name of the project's
    // known: the project may mean another library's type of that name.

    /// <summary>Whether a class may stream, which makes its default section published.</summary>
    /// <param name="Name">Upper-case class name; one that is its own ancestor may stream.</param>
    /// <returns>False only when the project declares the whole ancestry and it has no type information.</returns>
    function MayStream( const Name: string ): Boolean;
    /// <summary>Whether the public methods of a class are in its method information, by which a script or a remote caller finds
    /// them: its unit, or that of an ancestor, switches that on.</summary>
    /// <param name="Name">Upper-case class name.</param>
    /// <returns>True when any declaration of the class or of a known ancestor has it, or an ancestor is one of the RTL's that
    /// have it ( <c>MethodInfoAncestors</c> ).  False for a class that gets it from any other library's.</returns>
    function HasMethodInfo( const Name: string ): Boolean;
    /// <summary>Whether every method of an interface a class lists is declared in the units it can mean.</summary>
    /// <param name="Name">Upper-case interface name; one that is its own ancestor is not known.</param>
    /// <param name="OutsideUnit">The unit of the class, as <c>TDeclaredType.OutsideUnit</c>: its own interfaces count beside the
    /// project's, those of another outside unit do not.</param>
    /// <returns>True when the interface and all its ancestors are declared there ( or are IInterface ), none with an include file
    /// in its body.</returns>
    function IsKnownInterface( const Name, OutsideUnit: string ): Boolean;
    /// <summary>The methods of an interface the scanned units declare, with those of its ancestors.</summary>
    /// <param name="Name">Upper-case interface name.</param>
    /// <returns>Their upper-case names.</returns>
    function InterfaceMethods( const Name: string ): TArray<string>;
    /// <summary>Tells a class, its ancestors and its interface delegates that their methods of these names implement an
    /// interface: any of them may hold the implementation.</summary>
    /// <param name="Name">Upper-case class name.</param>
    /// <param name="Methods">Upper-case names of the interface's methods.</param>
    procedure MarkImplementing( const Name: string; const Methods: TArray<string> );
    /// <summary>Marks a class, its ancestors and its interface delegates as not judged: an interface method may be
    /// implemented by any of them.</summary>
    /// <param name="Name">Upper-case class name.</param>
    procedure MarkMethodsUnknown( const Name: string );
    /// <summary>Returns True when the symbol should be excluded from the report (published, polymorphic, ignored pattern, ...).</summary>
    /// <param name="Symbol">The unreferenced symbol being considered.</param>
    /// <returns>True to leave the symbol out of the report.</returns>
    function ShouldIgnore( const Symbol: TSymbolInfo ): Boolean;
    /// <summary>Returns True when the parameter text contains "Sender" and "TObject" - a heuristic for VCL event handlers.</summary>
    /// <param name="Params">The parameter-list text of the routine.</param>
    /// <returns>True when the routine looks like an event handler.</returns>
    function IsEventHandlerSignature( const Params: string ): Boolean;
  public
    /// <summary>Creates a new analyser with empty state; both checks are on.</summary>
    constructor Create;
    /// <summary>Releases all owned resources.</summary>
    destructor Destroy; override;
    /// <summary>Discards all collected symbols.</summary>
    procedure ClearSymbols;
    /// <summary>Discards all ignore patterns.</summary>
    procedure ClearIgnorePatterns;
    /// <summary>Adds an ignore pattern, whatever its case: a name, in which each <c>*</c> stands for any run of characters.</summary>
    /// <param name="Pattern">The pattern; blank patterns are ignored.</param>
    procedure AddIgnorePattern( const Pattern: string );
    /// <summary>Lexes one unit and adds every declared procedure, function and qualifying field to the symbol list.</summary>
    /// <param name="FileName">Full path of the unit (used for reporting and same-unit scoping).</param>
    /// <param name="Content">The unit's text as UTF-8 without a BOM.</param>
    procedure CollectSymbols( const FileName: string; const Content: UTF8String );
    /// <summary>Lexes one unit (or a file it includes) and marks every collected symbol it refers to as referenced.</summary>
    /// <param name="FileName">Full path of the unit, as passed to <see cref="CollectSymbols"/>, or of the include file.</param>
    /// <param name="Content">The text as UTF-8 without a BOM.</param>
    /// <param name="IncludedFrom">For an include file, the unit that includes it (its references count as that unit's); empty for a unit.</param>
    procedure ScanForReferences( const FileName: string; const Content: UTF8String; const IncludedFrom: string = '' );
    /// <summary>Scans the files a unit includes, and the files they include in turn, for references.</summary>
    /// <param name="UnitFile">Full path of the unit; the references count as its own.</param>
    /// <param name="Content">The unit's text as UTF-8 without a BOM.</param>
    /// <param name="SearchDirs">Folders to look in after the including file's and the unit's own.</param>
    /// <param name="ReadSource">Reads an include file.</param>
    /// <returns>Each include file not readable, or, as the directive names it, not found, once: what they refer to is
    /// unknown.  One that exists but cannot be read makes the unit incomplete ( <see cref="MarkIncomplete"/> ); one found
    /// nowhere does not, because the unit compiles only when that directive is in a branch the compiler skips.</returns>
    function ScanIncludes( const UnitFile: string; const Content: UTF8String; const SearchDirs: TArray<string>;
      const ReadSource: TReadSourceFunc ): TArray<string>;
    /// <summary>Marks every collected symbol a unit's form names ( an event handler, a component ) as referenced.</summary>
    /// <param name="UnitFile">Full path of the unit the form belongs to.</param>
    /// <param name="FormText">The form as text; empty when the unit has none.</param>
    procedure ScanFormText( const UnitFile, FormText: string );
    /// <summary>Marks every collected symbol a unit outside the project refers to as referenced.  The unit's own symbols are
    /// not collected, and the names it declares are not taken for references.  Its classes and interfaces are: one that
    /// descends from a class of the project may implement an interface with the methods it inherits.</summary>
    /// <param name="FileName">Full path of the unit.</param>
    /// <param name="Content">Its text as UTF-8 without a BOM.</param>
    procedure ScanOutsideUnit( const FileName: string; const Content: UTF8String );
    /// <summary>Says that a part of a unit ( its form, a file it includes ) could not be read: anything the unit declares may be
    /// used there, so <see cref="GetDeadCode"/> reports nothing of it.  <see cref="ScanIncludes"/> calls it itself.</summary>
    /// <param name="UnitFile">Full path of the unit.</param>
    procedure MarkIncomplete( const UnitFile: string );
    /// <summary>Returns the unreferenced, non-ignored symbols collected so far.</summary>
    /// <param name="LocalOnly">
    /// True when some unit could not be read: a symbol other units can see might be used there, so
    /// only private and unit-local symbols (judged by their own unit alone) are returned.
    /// </param>
    /// <remarks>An incomplete unit's symbols are never returned ( <see cref="MarkIncomplete"/> ).</remarks>
    /// <returns>One item per dead symbol, in collection order.</returns>
    function GetDeadCode( LocalOnly: Boolean = False ): TArray<TDeadCodeItem>;
    /// <summary>Whether procedures, functions and methods are reported.</summary>
    property CheckProcedures: Boolean read FCheckProcedures write FCheckProcedures;
    /// <summary>Whether private and protected class fields are reported.</summary>
    property CheckFields: Boolean read FCheckFields write FCheckFields;
  end;

/// <summary>Returns the file names a unit includes with {$I file} / {$INCLUDE file} (not the {$I+} / {$I-} switches).</summary>
/// <param name="Content">The unit's text as UTF-8 without a BOM.</param>
/// <returns>The names as written, without quotes, in source order.</returns>
function ExtractIncludeFileNames( const Content: UTF8String ): TArray<string>;

/// <summary>
/// Finds the file an <c>{$I name}</c> refers to, in the order the compiler looks: the name itself
/// when it is absolute, then beside the including file, then each search directory in turn.  A
/// leading <c>*</c> stands for the including file's own name, as the compiler reads it
/// ( <c>{$I *.inc}</c> in <c>Foo.pas</c> is <c>Foo.inc</c> ), and a name with no extension is a
/// <c>.pas</c> file.  A <c>*</c> after a folder ( <c>sub\*.inc</c> ) is not expanded: the compiler
/// does not find such a file either.
/// </summary>
/// <param name="IncludeName">The name as written in the directive, without quotes.</param>
/// <param name="IncludingFile">Absolute path of the unit ( or include file ) that includes it.</param>
/// <param name="SearchDirs">Absolute directories to try after the including file's own folder: the
/// project's folder, its search path and the IDE library path.</param>
/// <returns>The absolute path of the first existing file, or an empty string when none exists.</returns>
function ResolveIncludeFile( const IncludeName, IncludingFile: string; const SearchDirs: TArray<string> ): string;

/// <summary>
/// Finds the units the project uses but does not list, in the folders of its search path, that can see one of its units: they
/// name it in a uses clause, or use another such unit that does.  Only these can refer to anything the project declares, so a
/// library's other units need not be read for references.  A name in both branches of a conditional counts.
/// </summary>
/// <param name="Sources">The project's units and its main source, by full path, as UTF-8 without a BOM.</param>
/// <param name="SearchDirs">The folders, in search order; one that does not exist is passed over.</param>
/// <param name="ScopeNames">The project's unit scope names, tried in order for a name no unit has as written.</param>
/// <param name="ReadSource">Reads a unit.</param>
/// <param name="ShouldStop">Asked before each unit is read, with its path; True stops the search.  May be nil.</param>
/// <param name="Unread">Receives each unit that could not be read: whether it sees the project is unknown.</param>
/// <param name="Users">Receives the full paths of the units found, each once; none when the search was stopped.</param>
/// <returns>False when the search was stopped.</returns>
function FindSearchPathUsers( Sources: TDictionary<string, UTF8String>; const SearchDirs, ScopeNames: TArray<string>;
  const ReadSource: TReadSourceFunc; const ShouldStop: TFunc<string, Boolean>; Unread: TStrings;
  out Users: TArray<string> ): Boolean;

/// <summary>Finds the units outside the project that its units name in a uses clause themselves: nearly every library type
/// the project can write by name is declared in one of them.  A name in both branches of a conditional counts.</summary>
/// <param name="Sources">The project's units and its main source, by full path, as UTF-8 without a BOM.</param>
/// <param name="SearchDirs">The folders, in search order; one that does not exist is passed over.</param>
/// <param name="ScopeNames">The project's unit scope names, tried in order for a name no unit has as written.</param>
/// <returns>The full paths of the units found, each once; one with no source in the folders is left out.</returns>
function FindUsedSearchPathUnits( Sources: TDictionary<string, UTF8String>; const SearchDirs, ScopeNames: TArray<string> ):
  TArray<string>;

implementation

uses
  System.Math, System.StrUtils, DelphiLexer, UnusedUnitCore, UseUnitCore;

const
  /// <summary>Methods the compiler calls without naming them: for..in, and every use of an interface reference.</summary>
  CompilerCalledMethods: array[ 0..4 ] of string = ( 'GetEnumerator', 'MoveNext', 'QueryInterface', '_AddRef', '_Release' );
  /// <summary>The RTL's classes that applications derive from and that are declared under <c>{$METHODINFO ON}</c>, or descend
  /// from one that is, in upper case.  The RTL is not scanned, so its switch is not seen.</summary>
  MethodInfoAncestors: array[ 0..1 ] of string = ( 'TREMOTEDATAMODULE', 'TMTSDATAMODULE' );

{ TDeadCodeAnalyzer }

constructor TDeadCodeAnalyzer.Create;
begin
  inherited Create;
  FSymbols          := TObjectList<TSymbolInfo>.Create( True );
  FSymbolsByName    := TObjectDictionary<string, TList<TSymbolInfo>>.Create( [ doOwnsValues ] );
  FIgnorePatterns   := TStringList.Create;
  FIgnorePatterns.CaseSensitive := False;
  FCheckProcedures  := True;
  FCheckFields      := True;
  FHeaderTokens     := TObjectDictionary<string, TDictionary<Integer, Boolean>>.Create( [ doOwnsValues ] );
  FIncludeFiles     := TObjectDictionary<string, TIncludeFile>.Create( [ doOwnsValues ] );
  FIncompleteUnits  := TDictionary<string, Boolean>.Create;
  FObjectUnits      := TDictionary<string, Boolean>.Create;
  FTypes            := TObjectDictionary<string, TObjectList<TDeclaredType>>.Create( [ doOwnsValues ] );
end;

destructor TDeadCodeAnalyzer.Destroy;
begin
  FIgnorePatterns.Free;
  FHeaderTokens.Free;
  FIncludeFiles.Free;
  FSymbolsByName.Free;
  FSymbols.Free;
  FTypes.Free;
  FIncompleteUnits.Free;
  FObjectUnits.Free;
  inherited Destroy;
end;

procedure TDeadCodeAnalyzer.ClearSymbols;
begin
  FHeaderTokens.Clear;
  FIncludeFiles.Clear;
  FSymbolsByName.Clear;
  FSymbols.Clear;
  FTypes.Clear;
  FIncompleteUnits.Clear;
  FObjectUnits.Clear;
end;

procedure TDeadCodeAnalyzer.ClearIgnorePatterns;
begin
  FIgnorePatterns.Clear;
end;

procedure TDeadCodeAnalyzer.AddIgnorePattern( const Pattern: string );
begin
  if Trim( Pattern ) <> '' then
    FIgnorePatterns.Add( UpperCase( Trim( Pattern ) ) );
end;

function TDeadCodeAnalyzer.HeaderTokensOf( const FileName: string ): TDictionary<Integer, Boolean>;
begin
  if not FHeaderTokens.TryGetValue( UpperCase( FileName ), Result ) then
  begin
    Result          := TDictionary<Integer, Boolean>.Create;
    FHeaderTokens.Add( UpperCase( FileName ), Result );
  end;
end;

/// <summary>The name an identifier stands for: an &amp;-escaped identifier (&amp;Type) names Type.</summary>
/// <param name="Name">The identifier as written.</param>
/// <returns>The name without a leading &amp;.</returns>
function NameKey( const Name: string ): string;
begin
  if ( Name <> '' ) and ( Name[ 1 ] = '&' ) then
    Result          := Copy( Name, 2, MaxInt )
  else
    Result          := Name;
end;

/// <summary>The text of a directive token without its <c>{$</c> / <c>(*$</c> and closing <c>}</c> / <c>*)</c>.</summary>
/// <param name="Token">A tkDirective token.</param>
/// <returns>The trimmed body, such as <c>I foo.inc</c> or <c>M+</c>.</returns>
function DirectiveBody( Token: TToken ): string;
begin
  var s             := Token.Value;
  var iStart        := Pos( '$', s ) + 1;
  var iEnd          := Length( s ) - 1;
  if ( iEnd >= 1 ) and ( s[ iEnd ] = '*' ) then
    Dec( iEnd );
  Result            := Trim( Copy( s, iStart, iEnd - iStart + 1 ) );
end;

/// <summary>What the directives of a unit say anywhere, in whichever conditional branch, about uses no code names: of its
/// classes through RTTI, and of its routines by an object file.</summary>
/// <param name="Content">The text of a unit or an include file, as UTF-8 without a BOM.</param>
/// <param name="TypeInfo">Receives True for type information ( <c>{$M+}</c>, <c>{$A+,M+}</c>, <c>{$TYPEINFO ON}</c> ): the default
/// section of any of its classes may be published.</param>
/// <param name="MethodInfo">Receives True for <c>{$METHODINFO ON}</c>: a public method of any of its classes may be called by
/// name.</param>
/// <param name="LinksObject">Receives True for <c>{$L foo.obj}</c> / <c>{$LINK foo.obj}</c> ( not the <c>{$L+}</c> switch ).</param>
procedure ReadUseDirectives( const Content: UTF8String; out TypeInfo, MethodInfo, LinksObject: Boolean );
begin
  LinksObject       := False;
  TypeInfo          := False;
  MethodInfo        := False;
  var oLexer        := TDelphiLexer.Create( '', Content );
  try
    var oToken: TToken;
    while oLexer.NextToken( oToken ) do
      if oToken.Kind = tkDirective then
      begin
        var sBody   := UpperCase( DirectiveBody( oToken ) );
        // At the start only: a message or a region's name may say "link"
        var aWords  := sBody.Split( [ ' ', #9, #13, #10 ] ); // none in "{$}"
        if ( Length( aWords ) > 0 ) and MatchStr( aWords[ 0 ], [ 'L', 'LINK' ] ) then
          LinksObject := True;
        for var sSwitch in sBody.Split( [ ',' ] ) do
        begin
          var sWords := string.Join( ' ', sSwitch.Split( [ ' ', #9 ], TStringSplitOptions.ExcludeEmpty ) );
          if ( sWords = 'M+' ) or ( sWords = 'TYPEINFO ON' ) then
            TypeInfo := True
          else if sWords = 'METHODINFO ON' then
            MethodInfo := True;
        end;
      end;
  finally
    oLexer.Free;
  end;
end;

function ExtractIncludeFileNames( const Content: UTF8String ): TArray<string>;
begin
  Result            := nil;
  var oLexer        := TDelphiLexer.Create( '', Content );
  try
    var oToken: TToken;
    while oLexer.NextToken( oToken ) do
    begin
      if oToken.Kind <> tkDirective then
        Continue;

      var sBody     := DirectiveBody( oToken );

      var sArg      := '';
      if SameText( Copy( sBody, 1, 8 ), 'INCLUDE ' ) then
        sArg        := Trim( Copy( sBody, 9, MaxInt ) )
      else if ( Length( sBody ) > 2 ) and CharInSet( sBody[ 1 ], [ 'I', 'i' ] ) and CharInSet( sBody[ 2 ], [ ' ', #9 ] ) then
        sArg        := Trim( Copy( sBody, 3, MaxInt ) ); // {$I file}; {$I+} / {$I-} have no blank after the I

      if ( sArg = '' ) or CharInSet( sArg[ 1 ], [ '+', '-' ] ) then
        Continue;
      if sArg[ 1 ] = #39 then
        sArg        := AnsiDequotedStr( sArg, #39 ); // a quoted name
      Result        := Result + [ sArg ];
    end;
  finally
    oLexer.Free;
  end;
end;

function ResolveIncludeFile( const IncludeName, IncludingFile: string; const SearchDirs: TArray<string> ): string;
begin
  Result            := '';
  if IncludeName = '' then
    Exit;

  if IncludeName.StartsWith( '*' ) then
    Exit( ResolveIncludeFile( ChangeFileExt( ExtractFileName( IncludingFile ), '' ) + IncludeName.Substring( 1 ),
      IncludingFile, SearchDirs ) );

  // No extension: the compiler reads a .pas file ( {$I foo} with only foo on disk is F1026 'foo.pas' ).
  if ExtractFileExt( IncludeName ) = '' then
    Exit( ResolveIncludeFile( IncludeName + '.pas', IncludingFile, SearchDirs ) );

  if ExtractFileDrive( IncludeName ) <> '' then
  begin
    if FileExists( IncludeName ) then
      Result        := IncludeName;
    Exit;
  end;

  var sCandidate    := ExpandFileName( IncludeTrailingPathDelimiter( ExtractFilePath( IncludingFile ) ) + IncludeName );
  if FileExists( sCandidate ) then
    Exit( sCandidate );

  for var sDir in SearchDirs do
  begin
    if Trim( sDir ) = '' then
      Continue;
    sCandidate      := ExpandFileName( IncludeTrailingPathDelimiter( Trim( sDir ) ) + IncludeName );
    if FileExists( sCandidate ) then
      Exit( sCandidate );
  end;
end;

procedure TDeadCodeAnalyzer.AddSymbol( Symbol: TSymbolInfo );
begin
  FSymbols.Add( Symbol );

  var oList: TList<TSymbolInfo>;
  if not FSymbolsByName.TryGetValue( UpperCase( NameKey( Symbol.Name ) ), oList ) then
  begin
    oList           := TList<TSymbolInfo>.Create;
    FSymbolsByName.Add( UpperCase( NameKey( Symbol.Name ) ), oList );
  end;
  oList.Add( Symbol );
  HeaderTokensOf( Symbol.FileName ).AddOrSetValue( Symbol.DeclIndex, True );
end;

procedure TDeadCodeAnalyzer.AddType( DeclaredType: TDeclaredType );
begin
  var oList: TObjectList<TDeclaredType>;
  if not FTypes.TryGetValue( DeclaredType.Name, oList ) then
  begin
    oList           := TObjectList<TDeclaredType>.Create( True );
    FTypes.Add( DeclaredType.Name, oList );
  end;
  oList.Add( DeclaredType );
end;

function TDeadCodeAnalyzer.MayStream( const Name: string ): Boolean;

  function Streams( const AName: string; Answers: TDictionary<string, Boolean> ): Boolean;
  begin
    if ( AName = '' ) or ( AName = 'TOBJECT' ) or ( AName = 'TINTERFACEDOBJECT' ) then
      Exit( False );
    if Answers.TryGetValue( AName, Result ) then
      Exit;
    var oList: TObjectList<TDeclaredType>;
    if not FTypes.TryGetValue( AName, oList ) then
      Exit( True );
    Answers.Add( AName, True ); // the answer while its own ancestors are walked: a cycle
    var bDeclared   := False;
    for var oType in oList do
      if oType.OutsideUnit = '' then
      begin
        if oType.HasTypeInfo or Streams( oType.ParentClass, Answers ) then
          Exit( True );
        bDeclared   := True;
      end;
    Result          := not bDeclared;
    Answers[ AName ] := Result;
  end;

begin
  var oAnswers      := TDictionary<string, Boolean>.Create;
  try
    Result          := Streams( Name, oAnswers );
  finally
    oAnswers.Free;
  end;
end;

function TDeadCodeAnalyzer.HasMethodInfo( const Name: string ): Boolean;

  function Find( const AName: string; Seen: TDictionary<string, Boolean> ): Boolean;
  begin
    Result          := MatchStr( AName, MethodInfoAncestors );
    var oList: TObjectList<TDeclaredType>;
    if Result or not FTypes.TryGetValue( AName, oList ) or not Seen.TryAdd( AName, True ) then
      Exit;
    for var oType in oList do
      if oType.HasMethodInfo or Find( oType.ParentClass, Seen ) then
        Exit( True );
  end;

begin
  var oSeen         := TDictionary<string, Boolean>.Create;
  try
    Result          := Find( Name, oSeen );
  finally
    oSeen.Free;
  end;
end;

function TDeadCodeAnalyzer.IsKnownInterface( const Name, OutsideUnit: string ): Boolean;

  { AUnit: the outside unit the name is written in, whose own types count beside the project's; '' for the project. }
  function Known( const AName, AUnit: string; Answers: TDictionary<string, Boolean> ): Boolean;
  begin
    // Their three methods are never reported.
    if ( AName = 'IINTERFACE' ) or ( AName = 'IUNKNOWN' ) then
      Exit( True );
    var sKey        := AName + '|' + AUnit; // the same name can mean another type there
    if Answers.TryGetValue( sKey, Result ) then
      Exit;
    var oList: TObjectList<TDeclaredType>;
    if not FTypes.TryGetValue( AName, oList ) then
      Exit( False );
    Answers.Add( sKey, False ); // the answer while its own ancestors are walked: a cycle
    Result          := False;
    for var oType in oList do
    begin
      if ( oType.OutsideUnit <> '' ) and ( oType.OutsideUnit <> AUnit ) then
        Continue;
      if not oType.IsInterface or oType.MethodsUnknown then
        Exit( False );
      for var sParent in oType.Interfaces do
        if not Known( sParent, oType.OutsideUnit, Answers ) then
          Exit( False );
      Result        := True;
    end;
    Answers[ sKey ] := Result;
  end;

begin
  var oAnswers      := TDictionary<string, Boolean>.Create;
  try
    Result          := Known( Name, OutsideUnit, oAnswers );
  finally
    oAnswers.Free;
  end;
end;

function TDeadCodeAnalyzer.InterfaceMethods( const Name: string ): TArray<string>;

  function Collect( const AName: string; Seen: TDictionary<string, Boolean> ): TArray<string>;
  begin
    Result          := nil;
    var oList: TObjectList<TDeclaredType>;
    if not FTypes.TryGetValue( AName, oList ) or not Seen.TryAdd( AName, True ) then
      Exit; // IInterface, or walked already
    for var oType in oList do
    begin
      Result        := Result + oType.Methods;
      for var sParent in oType.Interfaces do
        Result      := Result + Collect( sParent, Seen );
    end;
  end;

begin
  var oSeen         := TDictionary<string, Boolean>.Create;
  try
    Result          := Collect( Name, oSeen );
  finally
    oSeen.Free;
  end;
end;

procedure TDeadCodeAnalyzer.MarkImplementing( const Name: string; const Methods: TArray<string> );

  procedure Mark( const AName: string; Seen: TDictionary<string, Boolean> );
  begin
    var oList: TObjectList<TDeclaredType>;
    if not FTypes.TryGetValue( AName, oList ) or not Seen.TryAdd( AName, True ) then
      Exit;
    for var oType in oList do
      if not oType.IsInterface then
      begin
        oType.Methods := oType.Methods + Methods;
        Mark( oType.ParentClass, Seen );
        for var sDelegate in oType.Delegates do
          Mark( sDelegate, Seen );
      end;
  end;

begin
  var oSeen         := TDictionary<string, Boolean>.Create;
  try
    Mark( Name, oSeen );
  finally
    oSeen.Free;
  end;
end;

procedure TDeadCodeAnalyzer.MarkMethodsUnknown( const Name: string );
begin
  var oList: TObjectList<TDeclaredType>;
  if not FTypes.TryGetValue( Name, oList ) then
    Exit;
  for var oType in oList do
    if not oType.MethodsUnknown then
    begin
      oType.MethodsUnknown := True;
      MarkMethodsUnknown( oType.ParentClass );
      for var sDelegate in oType.Delegates do
        MarkMethodsUnknown( sDelegate );
    end;
end;

function TDeadCodeAnalyzer.IsEventHandlerSignature( const Params: string ): Boolean;
begin
  Result            := ( Pos( 'SENDER', UpperCase( Params ) ) > 0 ) and
    ( Pos( 'TOBJECT', UpperCase( Params ) ) > 0 );
end;

function TDeadCodeAnalyzer.ShouldIgnore( const Symbol: TSymbolInfo ): Boolean;
begin
  // Published members are used by RTTI
  if Symbol.IsPublished then
    Exit( True );

  // Virtual/override/abstract methods may be called polymorphically
  if Symbol.IsVirtual or Symbol.IsOverride or Symbol.IsAbstract then
    Exit( True );

  // Constructors and destructors are special
  if Symbol.IsConstructor or Symbol.IsDestructor then
    Exit( True );

  // Event handlers are typically assigned at design time
  if Symbol.IsEventHandler then
    Exit( True );

  // Called by message number / dispatch id, or used through RTTI: never named in code
  if Symbol.IsMessageHandler or Symbol.IsAttributed then
    Exit( True );

  // Called by the IDE, which finds it by its name in the package
  if Symbol.IsPackageRegister then
    Exit( True );

  // An object file the unit links may call it
  if ( Symbol.ElementType <> 'Field' ) and ( Symbol.ClassName = '' ) and FObjectUnits.ContainsKey( UpperCase( Symbol.FileName ) ) then
    Exit( True );

  if Symbol.OwnerType <> nil then
  begin
    // A streamed class publishes its default section: the form or another program's RTTI may name it
    if Symbol.InDefaultSection and MayStream( Symbol.OwnerType.Name ) then
      Exit( True );
    // Called by name through the method information
    if ( Symbol.Scope = 'public' ) and HasMethodInfo( Symbol.OwnerType.Name ) then
      Exit( True );
    // It may implement an interface whose methods are not known here
    if Symbol.OwnerType.MethodsUnknown then
      Exit( True );
    // It implements one whose methods are: another unit calls it through the interface
    var sKey        := UpperCase( NameKey( Symbol.Name ) );
    for var sMethod in Symbol.OwnerType.Methods do
      if sMethod = sKey then
        Exit( True );
  end;

  if Symbol.ElementType <> 'Field' then
    for var sMethod in CompilerCalledMethods do
      if SameText( Symbol.Name, sMethod ) then
        Exit( True );

  var sUpperName    := UpperCase( Symbol.Name );
  for var sPattern in FIgnorePatterns do
    if MatchesWildcard( sUpperName, sPattern ) then
      Exit( True );

  Result            := False;
end;

/// <summary>
/// Whether a token can be a declared name: an identifier, or a directive word that is not reserved ( <c>Add</c>,
/// <c>Read</c>, <c>Index</c>, <c>Helper</c> ).  Visibility words are not names.
/// </summary>
/// <param name="Token">The token; nil gives False.</param>
/// <returns>True when the token can name a field or routine.</returns>
function IsNameToken( Token: TToken ): Boolean;
begin
  Result            := ( Token <> nil ) and Token.IsFreeUsableIdent and
    ( Token.Kind not in [ tkI_strict, tkI_private, tkI_protected, tkI_public, tkI_published, tkI_automated ] );
end;

/// <summary>
/// Whether a directive word that is not reserved ( <c>Read</c>, <c>Index</c>, <c>Default</c> ) stands where it is a
/// name in use, not the directive: after a qualifier, an opening bracket, a comma, an assignment, an operator or a
/// statement keyword, after <c>read</c> / <c>write</c> ( a property accessor ), or as a statement after <c>;</c> or a
/// label.  The directives that follow a routine header or a property are known from the collecting pass
/// ( <c>FHeaderTokens</c> ) and never reach this test as references.
/// </summary>
/// <param name="Kind">The word's kind.</param>
/// <param name="Before">The previous code token's kind.</param>
/// <returns>True when it counts as a reference.</returns>
function IsDirectiveWordReference( Kind, Before: TTokenKind ): Boolean;
begin
  // "out" and "on" are a parameter modifier and an exception clause anywhere but after a qualifier.
  if Kind in [ tkI_out, tkI_on ] then
    Exit( Before = tkQualifier );
  // "= reference to procedure" is a type.
  if ( Kind = tkI_reference ) and ( Before = tkEqual ) then
    Exit( False );
  Result            := Before in [ tkSemicolon, tkColon, tkQualifier, tkLParan, tkLBracket, tkComma, tkAssign, tkAddr, tkPointer, tkEqual,
    tkGreaterThan, tkLessThan, tkMinus, tkPlus, tkMultiply, tkDivide, tkNotEqual, tkGreaterEqualThan, tkLessEqualThan,
    tkI_read, tkI_write, tkI_begin, tkI_then, tkI_else, tkI_do, tkI_try, tkI_finally, tkI_except, tkI_repeat, tkI_until,
    tkI_not, tkI_and, tkI_or, tkI_xor, tkI_div, tkI_mod, tkI_shl, tkI_shr, tkI_in, tkI_raise, tkI_with, tkI_case,
    tkI_if, tkI_while, tkI_to, tkI_downto, tkI_inherited, tkI_of, tkI_is, tkI_as, tkRange, tkI_at, tkI_initialization,
    tkI_finalization, tkI_exports ];
end;

/// <summary>Reads the next token that is not a comment or a compiler directive.</summary>
/// <param name="Lexer">The lexer to read from.</param>
/// <param name="Token">Receives the token; nil at the end of the text.</param>
/// <returns>True when a token was read.</returns>
function NextCodeToken( Lexer: TDelphiLexer; out Token: TToken ): Boolean;
begin
  repeat
    Result          := Lexer.NextToken( Token );
  until not Result or ( Token.Kind not in [ tkComment, tkDirective ] );
end;

/// <summary>
/// The next token that is not a comment or a compiler directive, without reading it.  The directives before it are
/// read: the look-ahead stops at one.
/// </summary>
/// <param name="Lexer">The lexer.</param>
/// <returns>The kind of the token <c>NextCodeToken</c> gives next; tkNone at the end of the text.</returns>
function PeekCodeKind( Lexer: TDelphiLexer ): TTokenKind;
begin
  var oNext         := Lexer.LookAheadNoComment;
  while ( oNext <> nil ) and ( oNext.Kind = tkDirective ) do
  begin
    var oDirective: TToken;
    repeat
      Lexer.NextToken( oDirective );
    until oDirective.Kind = tkDirective;
    oNext           := Lexer.LookAheadNoComment;
  end;
  if oNext = nil then
    Result          := tkNone
  else
    Result          := oNext.Kind;
end;

/// <summary>Reads past generic parameters or arguments: from the <c>&lt;</c> just read to its <c>&gt;</c>.</summary>
/// <param name="Lexer">The lexer, with the opening angle bracket as its last token.</param>
/// <param name="Token">Receives the last token read; nil at the end of the text.</param>
procedure SkipAngleBrackets( Lexer: TDelphiLexer; out Token: TToken );
begin
  var iAngle        := 1;
  while ( iAngle > 0 ) and NextCodeToken( Lexer, Token ) do
    if Token.Kind = tkLessThan then
      Inc( iAngle )
    else if Token.Kind = tkGreaterThan then
      Dec( iAngle );
end;

/// <summary>
/// Reads the ancestor list of a class or interface header.  Two lists in a row are the two branches of a conditional
/// header, and both are taken.  In a class, every name after the first is an interface, and so is a first name
/// spelled like one ( <c>IFoo</c> ).
/// </summary>
/// <param name="Lexer">The lexer, just after <c>class</c> or <c>interface</c>.</param>
/// <param name="DeclaredType">Receives the names.</param>
procedure ReadAncestors( Lexer: TDelphiLexer; DeclaredType: TDeclaredType );
var
  Token             : TToken;
  sName             : string;
  iEntry            : Integer;

  procedure AddEntry;
  begin
    if sName = '' then
      Exit;
    var bInterface  := DeclaredType.IsInterface or ( iEntry > 0 ) or
      ( ( Length( sName ) > 1 ) and ( sName[ 1 ] = 'I' ) and CharInSet( sName[ 2 ], [ 'A'..'Z' ] ) );
    if bInterface then
      DeclaredType.Interfaces := DeclaredType.Interfaces + [ UpperCase( sName ) ]
    else
      DeclaredType.ParentClass := UpperCase( sName );
    sName           := '';
    Inc( iEntry );
  end;

begin
  while PeekCodeKind( Lexer ) in [ tkI_abstract, tkI_sealed ] do
    NextCodeToken( Lexer, Token );

  while PeekCodeKind( Lexer ) = tkLParan do
  begin
    NextCodeToken( Lexer, Token );
    sName           := '';
    iEntry          := 0;
    while NextCodeToken( Lexer, Token ) and ( Token.Kind <> tkRParan ) do
      case Token.Kind of
        tkLessThan: SkipAngleBrackets( Lexer, Token );
        tkComma: AddEntry;
      else
        if IsNameToken( Token ) then
          sName     := NameKey( Token.Value ); // the last part of Unit.TName
      end;
    AddEntry;
  end;
end;

/// <summary>Returns True when Token is a routine directive that may follow a routine header's semicolon.</summary>
/// <param name="Token">The token after the header.</param>
/// <returns>True for virtual, override, overload, stdcall, inline, deprecated, external, ...</returns>
function IsRoutineDirective( Token: TToken ): Boolean;
const
  DirectiveKinds    = [ tkI_virtual, tkI_override, tkI_abstract, tkI_overload, tkI_reintroduce, tkI_dynamic, tkI_static,
    tkI_inline, tkI_assembler, tkI_register, tkI_stdcall, tkI_cdecl, tkI_safecall, tkI_pascal,
    tkI_external, tkI_forward, tkI_message, tkI_final, tkI_platform, tkI_deprecated, tkI_experimental,
    tkI_varargs, tkI_dispid, tkI_export, tkI_local, tkI_far, tkI_near, tkI_unsafe ];
begin
  Result            := ( Token <> nil ) and
    ( ( Token.Kind in DirectiveKinds ) or
    ( ( Token.Kind = tkIdent ) and ( SameText( Token.Value, 'winapi' ) or SameText( Token.Value, 'delayed' ) ) ) );
end;

procedure TDeadCodeAnalyzer.CollectSymbols( const FileName: string; const Content: UTF8String );
type
  TBodyKind = ( bkNone, bkClass, bkRecord, bkInterface );
  TVisibility = ( visDefault, visPrivate, visProtected, visPublic, visPublished );
  /// The type body being read: a class, a record or old-style object, or an interface.
  TTypeBody = record
    Kind: TBodyKind;
    Owner: TDeclaredType; // the class or interface; nil for the others
    ClassName: string;
    Visibility: TVisibility;
    HasTypeSection: Boolean; // a nested "type" was read: only then can a type be declared inside
    InConsts: Boolean; // its constants are being read: a typed one looks like a field
    HeaderIndex: Integer; // where the header of an interface stands in the text
    FirstSymbol: Integer; // the number of symbols when the body opened: its fields come after them
  end;
var
  Token             : TToken;
  PrevTokenKind     : TTokenKind;
  InImplementation  : Boolean;
  InType            : Boolean;
  Body              : TTypeBody;
  Outer             : TStack<TTypeBody>; // the bodies around it
  oLexer            : TDelphiLexer;
  bTypeInfo, bMethodInfo: Boolean;
  sTypeName         : string; // the last name that stood where a type is declared

  { The body of an interface ends, or goes on under a second header, at the current token.  The methods a file included in it
    declares are not seen here. }
  procedure NoteIncludesInBody;
  begin
    if ( Body.HeaderIndex > 0 ) and
      ( ExtractIncludeFileNames( Copy( Content, Body.HeaderIndex, Token.Index - Body.HeaderIndex ) ) <> nil ) then
      Body.Owner.MethodsUnknown := True;
  end;

  { A field that any unit can see was read: it is not judged, so the class's fields before it take it for used. }
  procedure NoteVisibleField;
  begin
    for var i := FSymbols.Count - 1 downto Body.FirstSymbol do
      if FSymbols[ i ].FieldOwner = Body.Owner then
      begin
        if FSymbols[ i ].UsedFieldFollows then
          Break; // and so have those before it
        FSymbols[ i ].UsedFieldFollows := True;
      end;
  end;

  procedure OpenBody( AKind: TBodyKind; AOwner: TDeclaredType; const AName: string );
  begin
    // "TFoo = class( TA ) {$ELSE} TFoo = class( TB ) {$ENDIF}": two headers, one body and one "end".
    if ( Body.Kind = bkNone ) or ( PrevTokenKind <> tkEqual ) or Body.HasTypeSection then
      Outer.Push( Body )
    else
      NoteIncludesInBody;
    Body            := Default( TTypeBody );
    Body.Kind       := AKind;
    Body.Owner      := AOwner;
    Body.ClassName  := AName;
    Body.FirstSymbol := FSymbols.Count;
  end;

  { "= record" or "= object" was read, or a record without a name of its own ( "R: record" ). }
  procedure OpenRecord;
  begin
    if PrevTokenKind = tkEqual then
      OpenBody( bkRecord, nil, sTypeName )
    else
      OpenBody( bkRecord, nil, '' );
  end;

  { "TName = class" or "IName = interface" was read: registers the type and opens its body, if it has one. }
  procedure ReadTypeHeader( const AName: string; AInterface: Boolean );
  begin
    var iHeader     := Token.Index;
    var oType       := TDeclaredType.Create;
    oType.Name      := UpperCase( NameKey( AName ) );
    oType.IsInterface := AInterface;
    oType.HasTypeInfo := bTypeInfo;
    oType.HasMethodInfo := bMethodInfo;
    ReadAncestors( oLexer, oType );

    // No body: "= class;", "= class of TFoo;", "= class( Exception );".  Only the last declares a type.
    var eNext       := PeekCodeKind( oLexer );
    var bNoBody     := eNext in [ tkSemicolon, tkI_of ];
    if bNoBody and ( oType.ParentClass = '' ) and ( Length( oType.Interfaces ) = 0 ) then
    begin
      oType.Free;
      Exit;
    end;

    AddType( oType );
    if bNoBody then
      Exit;
    if AInterface then
    begin
      OpenBody( bkInterface, oType, '' );
      Body.HeaderIndex := iHeader;
    end
    else
      OpenBody( bkClass, oType, AName );
  end;

begin
  var sUnitName     := ChangeFileExt( ExtractFileName( FileName ), '' );
  InImplementation  := False;
  InType            := False;
  Body              := Default( TTypeBody );
  var bLinksObject: Boolean;
  ReadUseDirectives( Content, bTypeInfo, bMethodInfo, bLinksObject );
  if bLinksObject then
    FObjectUnits.AddOrSetValue( UpperCase( FileName ), True );
  var oHeaderTokens := HeaderTokensOf( FileName );
  sTypeName         := '';

  // Routines declared in this unit's interface: their implementation headers are the bodies, not
  // further symbols (a second, unit-scoped copy could only be "used" from this file).
  var bAttributed   := False; // an attribute ([Weak], [JSONName(...)]) precedes the next declaration
  var oInterfaceRoutines := TStringList.Create;
  // Routines declared forward, as NAME#1PARAMETERS: the next implementation header that matches one is its body.
  var oForwards     := TStringList.Create;
  Outer             := TStack<TTypeBody>.Create;
  oLexer            := TDelphiLexer.Create( FileName, Content );
  try
    oInterfaceRoutines.CaseSensitive := False;
    oInterfaceRoutines.Sorted := True;
    oInterfaceRoutines.Duplicates := dupIgnore;

    PrevTokenKind   := tkNone;

    while NextCodeToken( oLexer, Token ) do
    begin
      // "packed" changes nothing here: "= packed record" opens a body as "= record" does
      if Token.Kind = tkI_packed then
        Continue;

      // Track section
      if Token.Kind = tkI_implementation then
      begin
        InImplementation := True;
        InType      := False;
        Outer.Clear;
        Body        := Default( TTypeBody );
      end;

      // Track type section
      if Token.Kind = tkI_type then
      begin
        InType      := True;
        Body.HasTypeSection := True;
      end
      else if ( Token.Kind in [ tkI_var, tkI_const, tkI_begin ] ) and ( Body.Kind = bkNone ) then
        InType      := False;

      // Track type bodies
      if InType then
        case Token.Kind of
          tkI_class, tkI_interface, tkI_dispinterface:
            if PrevTokenKind = tkEqual then
            begin
              ReadTypeHeader( sTypeName, Token.Kind <> tkI_class );
              PrevTokenKind := tkI_class;
              Continue;
            end;
          tkI_object:
            if PrevTokenKind = tkEqual then // not "procedure of object"
              OpenRecord;
          tkI_record:
            if PeekCodeKind( oLexer ) not in [ tkGreaterThan, tkComma, tkSemicolon ] then // not the constraint "<T: record>"
              OpenRecord;
          tkI_end:
            if Body.Kind <> bkNone then
            begin
              NoteIncludesInBody;
              Body  := Outer.Pop;
            end;
        end;

      // Track the name of the type being declared
      if InType and ( Token.Kind = tkIdent ) and ( PrevTokenKind in [ tkNone, tkSemicolon, tkRBracket, tkI_type ] ) and
        ( ( Body.Kind = bkNone ) or Body.HasTypeSection ) then
      begin
        sTypeName   := Token.Value;
        if PeekCodeKind( oLexer ) = tkLessThan then
        begin
          NextCodeToken( oLexer, Token );
          SkipAngleBrackets( oLexer, Token );
          PrevTokenKind := tkGreaterThan;
          Continue;
        end;
      end;

      // Track visibility
      if Body.Kind in [ bkClass, bkRecord ] then
        case Token.Kind of
          tkI_private: Body.Visibility := visPrivate;
          tkI_protected: Body.Visibility := visProtected;
          tkI_public: Body.Visibility := visPublic;
          tkI_published: Body.Visibility := visPublished;
        end;

      // The constants end at the next section or member; "cRun: procedure = nil" and "cRuns: array[ 0..1 ] of procedure = ..."
      // are some of them
      if Token.Kind = tkI_const then
        Body.InConsts := True
      else if ( Token.Kind in [ tkI_var, tkI_type, tkI_class, tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_property,
        tkI_strict, tkI_private, tkI_protected, tkI_public, tkI_published ] ) and ( PrevTokenKind not in [ tkColon, tkI_of ] ) then
        Body.InConsts := False;

      // A property is not a field: skip the whole declaration (an indexed property's parameter
      // list may hold semicolons inside its brackets).
      if ( Body.Kind <> bkNone ) and ( Token.Kind = tkI_property ) then
      begin
        var iDepth  := 0;
        var sPropertyType := '';
        var bInTypeName := False;
        while NextCodeToken( oLexer, Token ) do
        begin
          if Token.Kind in [ tkLBracket, tkLParan ] then
            Inc( iDepth )
          else if Token.Kind in [ tkRBracket, tkRParan ] then
            Dec( iDepth )
          else if ( Token.Kind = tkSemicolon ) and ( iDepth <= 0 ) then
            Break
          else if ( Token.Kind = tkI_implements ) and ( Body.Owner <> nil ) then
            Body.Owner.Delegates := Body.Owner.Delegates + [ sPropertyType ];

          if bInTypeName and ( Token.Kind = tkIdent ) then
            sPropertyType := UpperCase( NameKey( Token.Value ) ); // the last part of Unit.TName
          bInTypeName := ( ( Token.Kind = tkColon ) and ( iDepth <= 0 ) ) or
            ( bInTypeName and ( Token.Kind in [ tkIdent, tkQualifier ] ) );
        end;
        // "property Items[ I: Integer ]: T ...; default;": the directive names nothing
        if PeekCodeKind( oLexer ) = tkI_default then
        begin
          NextCodeToken( oLexer, Token );
          oHeaderTokens.AddOrSetValue( Token.Index, True );
        end;
        PrevTokenKind := tkSemicolon;
        Continue;
      end;

      // An attribute in a class body: it marks the declaration that follows as used through RTTI.
      // ("[" starts one only where a declaration may start - not "array[0..3]" in a field's type.)
      if ( Body.Kind = bkClass ) and ( Token.Kind = tkLBracket ) and
        ( PrevTokenKind in [ tkSemicolon, tkRBracket, tkRParan, tkI_class, tkI_private, tkI_protected, tkI_public,
          tkI_published, tkI_strict ] ) then
      begin
        var iBrackets := 1;
        while ( iBrackets > 0 ) and NextCodeToken( oLexer, Token ) do
          if Token.Kind = tkLBracket then
            Inc( iBrackets )
          else if Token.Kind = tkRBracket then
            Dec( iBrackets );
        bAttributed := True;
        PrevTokenKind := tkRBracket;
        Continue;
      end;

      if FCheckFields and ( Body.Kind = bkClass ) and not Body.InConsts and
        ( Body.Visibility not in [ visPrivate, visProtected ] ) and IsNameToken( Token ) and
        ( PrevTokenKind in [ tkSemicolon, tkRBracket, tkI_class, tkI_var, tkI_public, tkI_published ] ) and
        ( PeekCodeKind( oLexer ) in [ tkColon, tkComma ] ) then
        NoteVisibleField;

      // Collect private/protected fields in classes
      if FCheckFields and ( Body.Kind = bkClass ) and ( Body.Visibility in [ visPrivate, visProtected ] ) and
        IsNameToken( Token ) then
      begin
        // "FA, FB: Integer" declares every name of the list.
        var aNames  : TArray<TToken> := [ Token ];
        var bFieldAttributed := bAttributed;
        bAttributed := False;

        while NextCodeToken( oLexer, Token ) and ( Token.Kind = tkComma ) do
          if NextCodeToken( oLexer, Token ) and IsNameToken( Token ) then
            aNames  := aNames + [ Token ]
          else
            Break;

        if ( Token <> nil ) and ( Token.Kind = tkColon ) then
        begin
          if Body.InConsts then
            aNames  := nil; // not collected, but read to its end like a field
          for var oNameToken in aNames do
          begin
            var oSymbol := TSymbolInfo.Create;
            oSymbol.Name := oNameToken.Value;
            oSymbol.FileName := FileName;
            oSymbol.UnitName := sUnitName;
            oSymbol.Line := oNameToken.Line + 1;
            oSymbol.DeclIndex := oNameToken.Index;
            oSymbol.ElementType := 'Field';
            oSymbol.ClassName := Body.ClassName;
            oSymbol.FieldOwner := Body.Owner;
            oSymbol.IsAttributed := bFieldAttributed;

            if Body.Visibility = visPrivate then
              oSymbol.Scope := 'private'
            else
              oSymbol.Scope := 'protected';

            AddSymbol( oSymbol );
          end;

          // Skip the type to its semicolon ( or the class's "end" ), so a method-pointer type's parameters
          // ( "FOnX: procedure( Sender: TObject ) of object;" ) are not read as fields.  An inline record is skipped
          // to its own "end", so its fields stay out and its "end" does not close the class.
          var iDepth := 0;
          var oNext := oLexer.LookAheadNoComment;
          while ( oNext <> nil ) and not ( ( iDepth <= 0 ) and ( oNext.Kind in [ tkSemicolon, tkI_end ] ) ) do
          begin
            // An include directive is a look-ahead token that NextCodeToken would skip, taking the next one with it.
            if oNext.Kind = tkDirective then
            begin
              oLexer.NextToken( Token );
              oNext := oLexer.LookAheadNoComment;
              Continue;
            end;
            if not NextCodeToken( oLexer, Token ) then
              Break;
            if Token.Kind = tkI_record then
            begin
              var iRecords := 1;
              while ( iRecords > 0 ) and NextCodeToken( oLexer, Token ) do
                if Token.Kind = tkI_record then
                  Inc( iRecords )
                else if Token.Kind = tkI_end then
                  Dec( iRecords );
            end
            else if Token.Kind in [ tkLParan, tkLBracket ] then
              Inc( iDepth )
            else if Token.Kind in [ tkRParan, tkRBracket ] then
              Dec( iDepth );
            oNext   := oLexer.LookAheadNoComment;
          end;
        end;

        if Token <> nil then
          PrevTokenKind := Token.Kind;
        Continue;
      end;

      // Routine headers.  Always parsed to their end, even when procedures are not checked, so the
      // parameter list is never mistaken for fields.
      if Token.Kind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor ] then
      begin
        var eRoutineKind := Token.Kind;

        if not NextCodeToken( oLexer, Token ) or not IsNameToken( Token ) then
        begin
          // "procedure of object" / a routine type: no name, nothing to collect.  Its header is read to the
          // semicolon ( or the "end" of the type it is in ), or its parameters would be taken for fields.
          var iTypeDepth := 0;
          while Token <> nil do
          begin
            if Token.Kind = tkLParan then
              Inc( iTypeDepth )
            else if Token.Kind = tkRParan then
              Dec( iTypeDepth );
            if ( iTypeDepth <= 0 ) and ( ( Token.Kind = tkSemicolon ) or ( PeekCodeKind( oLexer ) = tkI_end ) ) then
              Break;
            NextCodeToken( oLexer, Token );
          end;
          if Token <> nil then
            PrevTokenKind := Token.Kind;
          Continue;
        end;

        var oNameToken := Token;
        var bIsMethodBody := False;
        var bRoutineAttributed := bAttributed;
        bAttributed := False;

        // In the implementation every name part of the header is a declaration, not a reference.
        if InImplementation then
          oHeaderTokens.AddOrSetValue( Token.Index, True );

        // ClassName.MethodName (or TList<T>.Add): the implementation of a method
        NextCodeToken( oLexer, Token );
        repeat
          if ( Token <> nil ) and ( Token.Kind = tkLessThan ) then
          begin
            SkipAngleBrackets( oLexer, Token ); // generic parameters
            NextCodeToken( oLexer, Token );
          end;

          if ( Token = nil ) or ( Token.Kind <> tkQualifier ) then
            Break;

          bIsMethodBody := True;
          NextCodeToken( oLexer, Token ); // the next name part
          if ( Token <> nil ) and InImplementation then
            oHeaderTokens.AddOrSetValue( Token.Index, True );
          NextCodeToken( oLexer, Token ); // and what follows it
        until False;

        // Skip the rest of the header: parameters and result type, to the semicolon at depth 0.
        var sParamText := '';
        var iDepth  := 0;
        while Token <> nil do
        begin
          if Token.Kind = tkLParan then
            Inc( iDepth )
          else if Token.Kind = tkRParan then
            Dec( iDepth )
          else if ( Token.Kind = tkSemicolon ) and ( iDepth <= 0 ) then
            Break;

          sParamText := sParamText + Token.Value + ' ';
          NextCodeToken( oLexer, Token );
        end;

        // Directives follow the header's semicolon: "procedure Foo; virtual; abstract;".
        var bVirtual := False;
        var bOverride := False;
        var bAbstract := False;
        var bMessage := False;
        var bForward := False;
        while IsRoutineDirective( oLexer.LookAheadNoComment ) do
        begin
          NextCodeToken( oLexer, Token );
          oHeaderTokens.AddOrSetValue( Token.Index, True ); // a directive, not a call
          case Token.Kind of
            tkI_virtual, tkI_dynamic: bVirtual := True;
            tkI_override: bOverride := True;
            tkI_abstract: bAbstract := True;
            tkI_message, tkI_dispid: bMessage := True;
            tkI_forward: bForward := True;
          end;
          // the directive's own arguments ("message WM_X", "external 'a.dll' name 'b'") up to its semicolon
          while ( Token <> nil ) and ( Token.Kind <> tkSemicolon ) do
            NextCodeToken( oLexer, Token );
        end;

        if Token <> nil then
          PrevTokenKind := Token.Kind;

        if Body.Kind = bkInterface then
        begin
          // An interface's method is never judged: its place in the method table is part of the interface, so one
          // that nobody calls cannot be deleted ( an imported COM interface has no class here that implements it )
          Body.Owner.Methods := Body.Owner.Methods + [ UpperCase( NameKey( oNameToken.Value ) ) ];
          Continue;
        end;

        if bIsMethodBody or not FCheckProcedures then
          Continue;

        // The implementation header of a routine this unit's interface declares is its body.
        if InImplementation and ( oInterfaceRoutines.IndexOf( oNameToken.Value ) >= 0 ) then
          Continue;

        // So is the first later header that matches a forward declaration: same name, and the same parameters or
        // none repeated.  Matched once, so an overload or a nested routine of that name is still collected.
        var sParams := UpperCase( StringReplace( sParamText, ' ', '', [ rfReplaceAll ] ) );
        if InImplementation and not bForward then
        begin
          var iForward := -1;
          for var iEntry := 0 to oForwards.Count - 1 do
          begin
            var aParts := oForwards[ iEntry ].Split( [ #1 ] );
            if SameText( aParts[ 0 ], oNameToken.Value ) and ( ( Pos( '(', sParams ) = 0 ) or ( aParts[ 1 ] = sParams ) ) then
            begin
              iForward := iEntry;
              Break;
            end;
          end;
          if iForward >= 0 then
          begin
            oForwards.Delete( iForward );
            Continue;
          end;
        end;
        if bForward then
          oForwards.Add( oNameToken.Value + #1 + sParams );

        var oSymbol := TSymbolInfo.Create;
        oSymbol.Name := oNameToken.Value;
        oSymbol.FileName := FileName;
        oSymbol.UnitName := sUnitName;
        oSymbol.Line := oNameToken.Line + 1;
        oSymbol.DeclIndex := oNameToken.Index;
        if Body.Kind = bkClass then
        begin
          oSymbol.OwnerType := Body.Owner;
          oSymbol.IsPublished := Body.Visibility = visPublished;
          oSymbol.InDefaultSection := Body.Visibility = visDefault;
        end;
        oSymbol.IsConstructor := eRoutineKind = tkI_constructor;
        oSymbol.IsDestructor := eRoutineKind = tkI_destructor;
        oSymbol.IsVirtual := bVirtual;
        oSymbol.IsOverride := bOverride;
        oSymbol.IsAbstract := bAbstract;
        oSymbol.IsEventHandler := IsEventHandlerSignature( sParamText );
        oSymbol.IsMessageHandler := bMessage;
        oSymbol.IsAttributed := bRoutineAttributed;

        if eRoutineKind = tkI_function then
          oSymbol.ElementType := 'Function'
        else if oSymbol.IsConstructor then
          oSymbol.ElementType := 'Constructor'
        else if oSymbol.IsDestructor then
          oSymbol.ElementType := 'Destructor'
        else
          oSymbol.ElementType := 'Procedure';

        if InImplementation then
          oSymbol.Scope := 'unit'
        else if Body.Kind in [ bkClass, bkRecord ] then
        begin
          case Body.Visibility of
            visPrivate: oSymbol.Scope := 'private';
            visProtected: oSymbol.Scope := 'protected';
            visPublished: oSymbol.Scope := 'published';
          else
            oSymbol.Scope := 'public'; // the default section is public unless the class streams ( see ShouldIgnore )
          end;

          oSymbol.ClassName := Body.ClassName;
        end
        else
        begin
          oSymbol.Scope := 'interface';
          oSymbol.IsPackageRegister := ( eRoutineKind = tkI_procedure ) and MatchStr( sParams, [ '', '()' ] ) and
            SameText( oSymbol.Name, 'Register' );
          oInterfaceRoutines.Add( oSymbol.Name );
        end;

        AddSymbol( oSymbol );
        Continue;
      end;

      if Token.Kind = tkSemicolon then
        bAttributed := False;
      PrevTokenKind := Token.Kind;
    end;
  finally
    oLexer.Free;
    Outer.Free;
    oForwards.Free;
    oInterfaceRoutines.Free;
  end;
end;

/// <summary>The names a text uses.</summary>
/// <param name="Content">The text as UTF-8 without a BOM.</param>
/// <param name="HeaderTokens">Byte indexes of the tokens that are no reference; nil for none.</param>
/// <returns>Each name once, in upper case.</returns>
function ReferencedNames( const Content: UTF8String; HeaderTokens: TDictionary<Integer, Boolean> ): TArray<string>;
begin
  // The whole unit is scanned: a field read only by a property in an interface-section class is
  // used, and so is a routine referenced only from an initialization section.
  var oNames        := TDictionary<string, Boolean>.Create;
  var oLexer        := TDelphiLexer.Create( '', Content );
  try
    var Token: TToken;
    var ePrev       := tkNone; // the previous code token's kind
    while oLexer.NextToken( Token ) do
    begin
      if Token.Kind in [ tkComment, tkDirective ] then
        Continue;
      var eBefore   := ePrev;
      ePrev         := Token.Kind;
      if not Token.IsFreeUsableIdent then
        Continue;
      if ( Token.Kind <> tkIdent ) and not IsDirectiveWordReference( Token.Kind, eBefore ) then
        Continue;

      // A declared name, "procedure TThing.Bar;" which names the routine it implements, "; export;": no reference
      if ( HeaderTokens <> nil ) and HeaderTokens.ContainsKey( Token.Index ) then
        Continue;
      oNames.AddOrSetValue( UpperCase( NameKey( Token.Value ) ), True );
    end;
    Result          := oNames.Keys.ToArray;
  finally
    oLexer.Free;
    oNames.Free;
  end;
end;

procedure TDeadCodeAnalyzer.ScanForReferences( const FileName: string; const Content: UTF8String;
  const IncludedFrom: string );
begin
  // An include file's references count as its unit's; it holds no declaration or header token of
  // that unit, so none of its tokens is skipped.
  if IncludedFrom <> '' then
    for var sName in ReferencedNames( Content, nil ) do
      MarkReferenced( sName, IncludedFrom )
  else
    for var sName in ReferencedNames( Content, HeaderTokensOf( FileName ) ) do
      MarkReferenced( sName, FileName );
end;

procedure TDeadCodeAnalyzer.MarkReferenced( const Name, ScopeFile: string );
begin
  var oList: TList<TSymbolInfo>;
  if not FSymbolsByName.TryGetValue( UpperCase( NameKey( Name ) ), oList ) then
    Exit;

  for var oSymbol in oList do
  begin
    if oSymbol.IsReferenced then
      Continue;

    // Unit-scoped routines and private members are visible only in their own unit; protected
    // members are visible to descendants in any unit, so they count anywhere like public ones.
    if SameText( oSymbol.FileName, ScopeFile ) or ( ( oSymbol.Scope <> 'unit' ) and ( oSymbol.Scope <> 'private' ) ) then
      oSymbol.IsReferenced := True;
  end;
end;

function TDeadCodeAnalyzer.ScanIncludes( const UnitFile: string; const Content: UTF8String;
  const SearchDirs: TArray<string>; const ReadSource: TReadSourceFunc ): TArray<string>;
var
  oSeen             : TStringList; // an include file is scanned once per unit, which also ends a cycle
  aDirs             : TArray<string>;
  aUnread           : TArray<string>;

  { The include file, from the first unit that included it. }
  function IncludeFile( const AFile: string ): TIncludeFile;
  begin
    if FIncludeFiles.TryGetValue( UpperCase( AFile ), Result ) then
      Exit;
    Result          := TIncludeFile.Create;
    FIncludeFiles.Add( UpperCase( AFile ), Result );
    var sSource: UTF8String;
    Result.IsRead   := ReadSource( AFile, sSource );
    if Result.IsRead then
    begin
      Result.Names  := ReferencedNames( sSource, nil );
      Result.Includes := ExtractIncludeFileNames( sSource );
      var bTypeInfo, bMethodInfo: Boolean; // only a unit's own count
      ReadUseDirectives( sSource, bTypeInfo, bMethodInfo, Result.LinksObject );
    end;
  end;

  procedure ScanIncludesOf( const AFile: string; const AIncludes: TArray<string> );
  begin
    for var sInclude in AIncludes do
    begin
      var sIncludeFile := ResolveIncludeFile( sInclude, AFile, aDirs );
      if sIncludeFile = '' then
      begin
        if not MatchText( sInclude, aUnread ) then
          aUnread   := aUnread + [ sInclude ]; // found nowhere: its references are unknown
      end
      else if oSeen.IndexOf( sIncludeFile ) < 0 then
      begin
        oSeen.Add( sIncludeFile );
        var oInclude := IncludeFile( sIncludeFile );
        if oInclude.IsRead then
        begin
          for var sName in oInclude.Names do
            MarkReferenced( sName, UnitFile );
          if oInclude.LinksObject then
            FObjectUnits.AddOrSetValue( UpperCase( UnitFile ), True );
          ScanIncludesOf( sIncludeFile, oInclude.Includes );
        end
        else
        begin
          aUnread   := aUnread + [ sIncludeFile ];
          MarkIncomplete( UnitFile );
        end;
      end;
    end;
  end;

begin
  aUnread           := nil;
  aDirs             := [ ExtractFileDir( UnitFile ) ] + SearchDirs;
  oSeen             := TStringList.Create;
  try
    ScanIncludesOf( UnitFile, ExtractIncludeFileNames( Content ) );
    Result          := aUnread;
  finally
    oSeen.Free;
  end;
end;

procedure TDeadCodeAnalyzer.ScanFormText( const UnitFile, FormText: string );
begin
  var oWords        := TStringList.Create;
  try
    CollectFormWords( FormText, oWords );
    for var sWord in oWords do
      MarkReferenced( sWord, UnitFile );
  finally
    oWords.Free;
  end;
end;

procedure TDeadCodeAnalyzer.ScanOutsideUnit( const FileName: string; const Content: UTF8String );
begin
  // An analyser of its own finds the unit's declarations: they are neither reported nor uses of the project's names
  var oDeclared     := TDeadCodeAnalyzer.Create;
  try
    oDeclared.CollectSymbols( FileName, Content );
    for var sName in ReferencedNames( Content, oDeclared.HeaderTokensOf( FileName ) ) do
      MarkReferenced( sName, FileName );
    // Its types join the project's, beside one of the same name: a method they inherit from the project may implement an interface
    for var oTypes in oDeclared.FTypes.Values do
      while oTypes.Count > 0 do
      begin
        var oType   := oTypes.ExtractAt( oTypes.Count - 1 );
        oType.OutsideUnit := UpperCase( FileName );
        AddType( oType );
      end;
  finally
    oDeclared.Free;
  end;
end;

procedure TDeadCodeAnalyzer.MarkIncomplete( const UnitFile: string );
begin
  FIncompleteUnits.AddOrSetValue( UpperCase( UnitFile ), True );
end;

/// <summary>The names in the uses clauses of a unit or program, those of every conditional branch.</summary>
/// <param name="Content">Its text as UTF-8 without a BOM.</param>
/// <returns>The names as written, in source order; one can come twice.</returns>
function UsedUnitNames( const Content: UTF8String ): TArray<string>;
var
  aNames            : TArray<string>;
  sName             : string;

  procedure AddName;
  begin
    if sName <> '' then
      aNames        := aNames + [ sName ];
    sName           := '';
  end;

begin
  aNames            := nil;
  sName             := '';
  var oLexer        := TDelphiLexer.Create( '', Content );
  try
    var oToken: TToken;
    var bInUses     := False;
    var bInImplementation := False;
    var ePrev       := tkNone;
    while NextCodeToken( oLexer, oToken ) do
    begin
      if oToken.Kind = tkI_uses then
        bInUses     := True
      else if bInUses then
      begin
        if oToken.Kind in [ tkComma, tkSemicolon ] then
        begin
          AddName;
          // "uses A {$IFDEF X}; {$ELSE}, B; {$ENDIF}": the clause goes on
          bInUses   := ( oToken.Kind = tkComma ) or ( PeekCodeKind( oLexer ) = tkComma );
        end
        else if oToken.Kind = tkQualifier then
          sName     := sName + '.'
        else if oToken.IsFreeUsableIdent then
        begin
          // "{$IFDEF X} A {$ELSE} B {$ENDIF}": two names, not one
          if ePrev <> tkQualifier then
            AddName;
          sName     := sName + NameKey( oToken.Value );
        end;
      end
      else if bInImplementation then
        Break // its uses clause stands first
      else if oToken.Kind = tkI_implementation then
        bInImplementation := True;
      ePrev         := oToken.Kind;
    end;
    AddName;
    Result          := aNames;
  finally
    oLexer.Free;
  end;
end;

/// <summary>Where the units of some folders are, by upper-case unit name; the first folder that holds one counts.</summary>
/// <param name="Dirs">The folders, in search order.</param>
/// <param name="Units">Receives the full paths.</param>
procedure IndexUnits( const Dirs: TArray<string>; Units: TDictionary<string, string> );
begin
  for var sDir in Dirs do
  begin
    if Trim( sDir ) = '' then
      Continue;
    var sPath       := IncludeTrailingPathDelimiter( Trim( sDir ) );
    var rSearch: TSearchRec;
    if FindFirst( sPath + '*.pas', faAnyFile and not faDirectory, rSearch ) <> 0 then
      Continue;
    try
      repeat
        // Windows matches the short name too, which finds "Foo.pas_old"
        if SameText( ExtractFileExt( rSearch.Name ), '.pas' ) then
          Units.TryAdd( UpperCase( ChangeFileExt( rSearch.Name, '' ) ), sPath + rSearch.Name );
      until FindNext( rSearch ) <> 0;
    finally
      FindClose( rSearch );
    end;
  end;
end;

/// <summary>Notes the names of the project's units, in upper case.</summary>
/// <param name="Sources">The project's sources, by full path.</param>
/// <param name="Units">Receives the names.</param>
procedure IndexProjectUnits( Sources: TDictionary<string, UTF8String>; Units: TDictionary<string, Boolean> );
begin
  for var sSource in Sources.Keys do
    if SameText( ExtractFileExt( sSource ), '.pas' ) then
      Units.AddOrSetValue( UpperCase( ChangeFileExt( ExtractFileName( sSource ), '' ) ), True );
end;

/// <summary>What a uses entry means: a project unit, a file of the search path, or neither.</summary>
/// <param name="Name">The entry, as written.</param>
/// <param name="ScopeNames">The unit scope names, tried in order after the name as written.</param>
/// <param name="ProjectUnits">The project's units, by upper-case name.</param>
/// <param name="Files">The units of the search path, by upper-case name.</param>
/// <param name="FileName">Receives the file of a unit on the search path, else ''.</param>
/// <returns>True for a project unit.</returns>
function IsProjectUnit( const Name: string; const ScopeNames: TArray<string>; ProjectUnits: TDictionary<string, Boolean>;
  Files: TDictionary<string, string>; out FileName: string ): Boolean;
begin
  FileName          := '';
  Result            := ProjectUnits.ContainsKey( UpperCase( Name ) );
  if Result or Files.TryGetValue( UpperCase( Name ), FileName ) then
    Exit;
  for var sScope in ScopeNames do
  begin
    var sFull       := UpperCase( sScope + '.' + Name );
    Result          := ProjectUnits.ContainsKey( sFull );
    if Result or Files.TryGetValue( sFull, FileName ) then
      Exit;
  end;
end;

function FindUsedSearchPathUnits( Sources: TDictionary<string, UTF8String>; const SearchDirs, ScopeNames: TArray<string> ):
  TArray<string>;
var
  oFound, oNames    : TStringList;
begin
  var oProjectUnits := TDictionary<string, Boolean>.Create;
  var oFiles        := TDictionary<string, string>.Create;
  oFound            := nil;
  oNames            := nil;
  try
    oFound          := TStringList.Create( dupIgnore, True, False );
    oNames          := TStringList.Create( dupIgnore, True, False );
    IndexProjectUnits( Sources, oProjectUnits );
    IndexUnits( SearchDirs, oFiles );
    for var sContent in Sources.Values do
      oNames.AddStrings( UsedUnitNames( sContent ) );
    for var sName in oNames do
    begin
      var sFile: string;
      if not IsProjectUnit( sName, ScopeNames, oProjectUnits, oFiles, sFile ) and ( sFile <> '' ) then
        oFound.Add( sFile );
    end;
    Result          := oFound.ToStringArray;
  finally
    oNames.Free;
    oFound.Free;
    oFiles.Free;
    oProjectUnits.Free;
  end;
end;

function FindSearchPathUsers( Sources: TDictionary<string, UTF8String>; const SearchDirs, ScopeNames: TArray<string>;
  const ReadSource: TReadSourceFunc; const ShouldStop: TFunc<string, Boolean>; Unread: TStrings;
  out Users: TArray<string> ): Boolean;
var
  oProjectUnits     : TDictionary<string, Boolean>;
  oFiles            : TDictionary<string, string>;
  oUsedBy           : TObjectDictionary<string, TList<string>>; // per unit found, the units found that use it
  oToRead           : TQueue<string>;
  oSeeing           : TList<string>; // the units that see the project; each goes on to the units that use it

  { Follows the uses clauses of a source; AUnit is its path when it was found on the search path, else ''. }
  procedure Follow( const AUnit: string; const AContent: UTF8String );
  begin
    for var sName in UsedUnitNames( AContent ) do
    begin
      var sFile: string;
      if IsProjectUnit( sName, ScopeNames, oProjectUnits, oFiles, sFile ) then
      begin
        if ( AUnit <> '' ) and not oSeeing.Contains( AUnit ) then
          oSeeing.Add( AUnit );
      end
      else if sFile <> '' then
      begin
        var oUsers: TList<string>;
        if not oUsedBy.TryGetValue( sFile, oUsers ) then
        begin
          oUsers    := TList<string>.Create;
          oUsedBy.Add( sFile, oUsers );
          oToRead.Enqueue( sFile );
        end;
        if AUnit <> '' then
          oUsers.Add( AUnit );
      end;
    end;
  end;

begin
  Users             := nil;
  oProjectUnits     := TDictionary<string, Boolean>.Create;
  oFiles            := TDictionary<string, string>.Create;
  oUsedBy           := TObjectDictionary<string, TList<string>>.Create( [ doOwnsValues ] );
  oToRead           := TQueue<string>.Create;
  oSeeing           := TList<string>.Create;
  try
    IndexProjectUnits( Sources, oProjectUnits );
    IndexUnits( SearchDirs, oFiles );

    for var oPair in Sources do
      Follow( '', oPair.Value );
    while oToRead.Count > 0 do
    begin
      var sFile     := oToRead.Dequeue;
      if Assigned( ShouldStop ) and ShouldStop( sFile ) then
        Exit( False );
      var sContent: UTF8String;
      if ReadSource( sFile, sContent ) then
        Follow( sFile, sContent )
      else
        Unread.Add( sFile );
    end;

    // The list grows as it is walked
    var iSeeing     := 0;
    while iSeeing < oSeeing.Count do
    begin
      for var sUser in oUsedBy[ oSeeing[ iSeeing ] ] do
        if not oSeeing.Contains( sUser ) then
          oSeeing.Add( sUser );
      Inc( iSeeing );
    end;
    Users           := oSeeing.ToArray;
    Result          := True;
  finally
    oSeeing.Free;
    oToRead.Free;
    oUsedBy.Free;
    oFiles.Free;
    oProjectUnits.Free;
  end;
end;

function TDeadCodeAnalyzer.GetDeadCode( LocalOnly: Boolean ): TArray<TDeadCodeItem>;
begin
  for var oTypes in FTypes.Values do
    for var oType in oTypes do
      if not oType.IsInterface then
        for var sInterface in oType.Interfaces do
          if IsKnownInterface( sInterface, oType.OutsideUnit ) then
            MarkImplementing( oType.Name, InterfaceMethods( sInterface ) )
          else
          begin
            MarkMethodsUnknown( oType.Name );
            Break;
          end;

  // Backwards, so that each field knows of the used ones after it
  var oUsedOwners   := TDictionary<TDeclaredType, Boolean>.Create;
  try
    for var i := FSymbols.Count - 1 downto 0 do
      if FSymbols[ i ].FieldOwner <> nil then
      begin
        if oUsedOwners.ContainsKey( FSymbols[ i ].FieldOwner ) then
          FSymbols[ i ].UsedFieldFollows := True;
        if FSymbols[ i ].IsReferenced then
          oUsedOwners.AddOrSetValue( FSymbols[ i ].FieldOwner, True );
      end;
  finally
    oUsedOwners.Free;
  end;

  var oList         := TList<TDeadCodeItem>.Create;
  try
    for var oSymbol in FSymbols do
    begin
      if oSymbol.IsReferenced or FIncompleteUnits.ContainsKey( UpperCase( oSymbol.FileName ) ) or ShouldIgnore( oSymbol ) then
        Continue;

      // Only symbols no other unit can see are judged when a unit could not be read.
      if LocalOnly and ( oSymbol.Scope <> 'private' ) and ( oSymbol.Scope <> 'unit' ) then
        Continue;

      var rItem: TDeadCodeItem;
      rItem.FileName := oSymbol.FileName;
      rItem.UnitName := oSymbol.UnitName;
      rItem.Line    := oSymbol.Line;
      rItem.ElementType := oSymbol.ElementType;
      rItem.ElementName := oSymbol.Name;
      rItem.Scope   := oSymbol.Scope;
      rItem.Reason  := 'Never referenced';
      if oSymbol.UsedFieldFollows then
        rItem.Reason := rItem.Reason + ' (check layout)';

      if oSymbol.ClassName <> '' then
        rItem.ElementName := oSymbol.ClassName + '.' + oSymbol.Name;

      oList.Add( rItem );
    end;

    Result          := oList.ToArray;
  finally
    oList.Free;
  end;
end;

end.

