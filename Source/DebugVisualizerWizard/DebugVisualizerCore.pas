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

/// <summary>
/// The Debug Visualizer Wizard's rules, free of <c>ToolsAPI</c> and tested: what a new visualizer is made from
/// ( <see cref="TDebugVisualizerSpec"/> ), what is missing or wrong in it ( <see cref="DebugVisualizerProblems"/> ),
/// the names derived from it, the Delphi 13 source it generates ( the visualizer unit, the viewer frame and its form,
/// the design-only package ), and writing those files all or none.  The templates are compiled in: nothing is read
/// from disk.
/// </summary>
unit DebugVisualizerCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when the wizard's files cannot be made or written: the message says why, in the feature's
  /// words.</summary>
  EDebugVisualizerError = class( Exception );

  /// <summary>What a visualizer does: replaces the value the debugger shows, shows its own viewer, or both.</summary>
  TVisualizerKind   = ( vkValueReplacer, vkExternalViewer, vkBoth );

  /// <summary>The wizard page a problem belongs to, so the wizard can show it.</summary>
  TVisualizerSection = ( vsDetails, vsClass, vsReplacer, vsViewer, vsOutput );

  /// <summary>One thing that stops the files being made.</summary>
  TVisualizerProblem = record
    /// <summary>The page to fix it on.</summary>
    Section: TVisualizerSection;
    /// <summary>What is wrong, as a sentence without a full stop.</summary>
    Text: string;
  end;

  /// <summary>A file the wizard writes.</summary>
  TVisualizerFile   = record
    /// <summary>The file's name, without a folder.</summary>
    FileName: string;
    /// <summary>Its text, CRLF line breaks.</summary>
    Text: string;
    /// <summary>Whether it is written UTF-8 with a BOM ( Delphi source, which may hold any character ) or without
    /// one ( the form file, which holds only ASCII: its names come from the file name, which
    /// <see cref="DebugVisualizerProblems"/> requires to be ASCII when the frame is made ).</summary>
    WithBom: Boolean;
  end;

  /// <summary>A name the wizard suggests from the visualizer's name.</summary>
  TVisualizerNameField = (
    /// <summary>The identifier.</summary>
    nfIdentifier,
    /// <summary>The class name.</summary>
    nfClass,
    /// <summary>The file ( base ) name.</summary>
    nfBaseName,
    /// <summary>The package name.</summary>
    nfPackageName,
    /// <summary>The package description.</summary>
    nfPackageDescription );

  /// <summary>A set of suggested names; the wizard keeps the ones the user has edited.</summary>
  TVisualizerNameFields = set of TVisualizerNameField;

  /// <summary>Called by <see cref="WriteVisualizerFiles"/> after each step, with the path the step wrote.</summary>
  /// <param name="APath">The temporary written, or the file put in place.</param>
  TVisualizerWriteStep = reference to procedure( const APath: string );

  /// <summary>Everything the wizard asks for.  The generated names ( units, frame, package ) are derived from it by
  /// the functions below.</summary>
  TDebugVisualizerSpec = record
    /// <summary>What the visualizer does.</summary>
    Kind: TVisualizerKind;
    /// <summary>The name the IDE shows in Tools > Options > Debugger > Visualizers.</summary>
    Name: string;
    /// <summary>The description shown there; may run over several lines.</summary>
    Description: string;
    /// <summary>The first part of the identifier the IDE stores the visualizer's settings under ( a company, say );
    /// may be empty.</summary>
    IdentifierPrefix: string;
    /// <summary>The rest of that identifier.</summary>
    Identifier: string;
    /// <summary>The external viewer's menu caption, in the debugger's views; used only by a viewer.</summary>
    MenuText: string;
    /// <summary>The visualizer class's name.</summary>
    VisualizerClassName: string;
    /// <summary>The types it handles, as the debugger names them ( <c>TStrings</c>, <c>TArray&lt;Byte&gt;</c> ).
    /// </summary>
    TypeNames: TArray<string>;
    /// <summary>Whether the types' descendants are handled too.</summary>
    AllDescendants: Boolean;
    /// <summary>The body of <c>GetReplacementValue</c>, as typed; empty for one that returns the value unchanged.
    /// </summary>
    ReplacementCode: string;
    /// <summary>The body of <c>Show</c>, as typed; empty for one that shows the viewer frame.</summary>
    ShowCode: string;
    /// <summary>Whether a viewer frame ( a dockable IDE window showing the value ) is generated.</summary>
    CreateFrame: Boolean;
    /// <summary>Whether the frame gets an <c>Evaluate</c> method, to read more values from the paused process.
    /// </summary>
    FrameEvaluates: Boolean;
    /// <summary>The folder the files are written to; absolute.</summary>
    Folder: string;
    /// <summary>The name the units are named after: <c>&lt;BaseName&gt;Impl</c> and <c>&lt;BaseName&gt;Frame</c>.
    /// </summary>
    BaseName: string;
    /// <summary>Whether the folder is made when it does not exist.</summary>
    CreateFolder: Boolean;
    /// <summary>Whether a design-only package holding the units is generated.</summary>
    CreatePackage: Boolean;
    /// <summary>The package's name.</summary>
    PackageName: string;
    /// <summary>The package's description, one line.</summary>
    PackageDescription: string;
    /// <summary>A visualizer with the wizard's defaults: a value replacer for all descendants, a frame, the folder
    /// made, a package.</summary>
    /// <returns>The spec.</returns>
    class function New: TDebugVisualizerSpec; static;
  end;

const
  /// <summary>The page each section is on, as the wizard titles them.</summary>
  cVisualizerSectionNames: array[ TVisualizerSection ] of string = ( 'Details', 'Class', 'Value Replacer code',
    'External Viewer code', 'Output' );

/// <summary>Whether a kind replaces the debugger's value.</summary>
/// <param name="AKind">The kind.</param>
/// <returns>True for a value replacer, alone or with a viewer.</returns>
function KindReplaces( const AKind: TVisualizerKind ): Boolean;

/// <summary>Whether a kind shows a viewer of its own.</summary>
/// <param name="AKind">The kind.</param>
/// <returns>True for an external viewer, alone or with a value replacer.</returns>
function KindViews( const AKind: TVisualizerKind ): Boolean;

/// <summary>Whether a spec generates the viewer frame: only a viewer does, and only when asked.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>True when the frame's unit and form are written.</returns>
function GeneratesFrame( const ASpec: TDebugVisualizerSpec ): Boolean;

/// <summary>Whether a name is a Delphi identifier that is no reserved word.</summary>
/// <param name="AName">The name.</param>
/// <param name="AAllowDots">Whether a dotted name ( a unit name such as <c>My.Strings</c> ) is allowed; each part is
/// checked.</param>
/// <returns>True when it is.</returns>
function IsPascalIdentifier( const AName: string; const AAllowDots: Boolean = False ): Boolean;

/// <summary>A Delphi string expression holding a text: each line quoted ( quotes doubled ), long lines cut into
/// pieces joined with <c>+</c> ( a literal holds at most 255 characters; a surrogate pair is never cut ), lines joined
/// with <c>sLineBreak</c>.  Any line break ( CRLF, LF or CR ) breaks a line.</summary>
/// <param name="AText">The text; it holds no control character but line breaks.</param>
/// <param name="AIndent">The indent of the source lines a multi-line text continues on.</param>
/// <returns>The expression; <c>''</c> for an empty text.</returns>
function PascalStringExpression( const AText: string; const AIndent: Integer = 4 ): string;

/// <summary>An identifier made from free text: its letters, digits and underscores, each word capitalised; a leading
/// digit gets an underscore.  The wizard suggests names from the visualizer's name with it.</summary>
/// <param name="AText">The text.</param>
/// <returns>The identifier; empty when the text holds no letter or digit.</returns>
function IdentifierFromText( const AText: string ): string;

/// <summary>Fills the names still empty from the visualizer's name: identifier, class, base and package names.
/// Names already typed are kept.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The spec with the suggestions.</returns>
function SuggestNames( const ASpec: TDebugVisualizerSpec ): TDebugVisualizerSpec;

/// <summary>The names the wizard fills in on leaving the details page: each suggested name ( <see cref="SuggestNames"/>,
/// and the package description from the visualizer's name ) only where its field is blank AND the user has not
/// edited it.  A field the user has typed in, or cleared, is never overwritten.</summary>
/// <param name="ASpec">The spec, as the pages show it.</param>
/// <param name="AEdited">The fields the user has edited.</param>
/// <returns>The spec with the suggestions; every other field as given.</returns>
function SuggestUneditedNames( const ASpec: TDebugVisualizerSpec; const AEdited: TVisualizerNameFields ):
  TDebugVisualizerSpec;

/// <summary>The visualizer unit's name.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns><c>&lt;BaseName&gt;Impl</c>.</returns>
function VisualizerUnitName( const ASpec: TDebugVisualizerSpec ): string;

/// <summary>The viewer frame unit's name.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns><c>&lt;BaseName&gt;Frame</c>.</returns>
function FrameUnitName( const ASpec: TDebugVisualizerSpec ): string;

/// <summary>The viewer frame's class name.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns><c>T&lt;BaseName without dots&gt;Frame</c>.</returns>
function FrameClassName( const ASpec: TDebugVisualizerSpec ): string;

/// <summary>The name the IDE knows the viewer's dockable windows by ( <c>INTACustomDockableForm.GetIdentifier</c> ):
/// ours, and a plain identifier, since nothing says the IDE takes any other character in it.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns><c>DDevExtVisualizer_&lt;BaseName without dots&gt;</c>.</returns>
function ViewerWindowIdentifier( const ASpec: TDebugVisualizerSpec ): string;

/// <summary>The identifier the visualizer is registered under: the prefix and the identifier, joined by a dot when
/// there is a prefix.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The identifier.</returns>
function VisualizerIdentifier( const ASpec: TDebugVisualizerSpec ): string;

/// <summary>Everything that stops the files being made, each with its page: every missing or wrong field, a name
/// that clashes with a generated one, a viewer with neither a frame nor Show code.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The problems; empty when the files can be made.</returns>
function DebugVisualizerProblems( const ASpec: TDebugVisualizerSpec ): TArray<TVisualizerProblem>;

/// <summary>The problems to be fixed on one page of the wizard.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="ASection">The page's section.</param>
/// <returns>Those of <see cref="DebugVisualizerProblems"/> that belong to it.</returns>
function DebugVisualizerPageProblems( const ASpec: TDebugVisualizerSpec; const ASection: TVisualizerSection ):
  TArray<TVisualizerProblem>;

/// <summary>Why a package cannot be made in a folder: a <c>.dproj</c> or <c>.dpr</c> of its name is there without its
/// <c>.dpk</c>, so it is another project's, and the IDE would open the package with it.</summary>
/// <param name="AFolder">The output folder.</param>
/// <param name="APackageName">The package's name.</param>
/// <returns>The reason, as a sentence; empty when there is none.</returns>
function PackageProjectProblem( const AFolder, APackageName: string ): string;

/// <summary>The project file a replaced package keeps.</summary>
/// <param name="AFolder">The output folder.</param>
/// <param name="APackageName">The package's name.</param>
/// <returns>The full path of the package's <c>.dproj</c>; empty when there is none, or no <c>.dpk</c> with it.</returns>
function KeptPackageProject( const AFolder, APackageName: string ): string;

/// <summary>The files a spec makes, in the order they are written: the visualizer unit, then the frame's unit and
/// form ( a viewer with a frame ), then the package ( when asked ).</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The files.</returns>
/// <exception cref="EDebugVisualizerError">The spec has problems ( <see cref="DebugVisualizerProblems"/> ); they
/// are listed.</exception>
function GenerateDebugVisualizer( const ASpec: TDebugVisualizerSpec ): TArray<TVisualizerFile>;

/// <summary>The default output folder: the active project's folder, or Delphi 13's projects folder
/// ( <c>Documents\Embarcadero\Studio\Projects</c> ) when there is none.</summary>
/// <param name="AActiveProjectFile">The active project's file; empty for none.</param>
/// <param name="ADocumentsFolder">The user's Documents folder.</param>
/// <returns>The folder.</returns>
function DefaultVisualizerFolder( const AActiveProjectFile, ADocumentsFolder: string ): string;

/// <summary>Whether a supported type names an open generic type, reported to the debugger as generic: empty
/// parameters ( <c>TList&lt;&gt;</c>, <c>TDictionary&lt;,&gt;</c> ), single-letter ones ( <c>TList&lt;T&gt;</c>,
/// <c>TDictionary&lt;K, V&gt;</c> ), or the names Delphi's own units give parameters
/// ( <c>TDictionary&lt;TKey, TValue&gt;</c>, <c>TFunc&lt;T1, TResult&gt;</c> ).  A type with real arguments
/// ( <c>TArray&lt;Byte&gt;</c>, <c>TList&lt;TStrings&gt;</c> ) is a concrete type.</summary>
/// <remarks>Any other name starting with T is taken for a type: nothing in the text tells <c>TItem</c> the parameter
/// from <c>TStrings</c> the class.  <c>TValue</c> alone is <c>System.Rtti</c>'s type.</remarks>
/// <param name="ATypeName">The type, as typed.</param>
/// <returns>True for an open generic type.</returns>
function IsOpenGenericType( const ATypeName: string ): Boolean;

/// <summary>The package description suggested from the visualizer's name: the name, without the characters a
/// <c>{$DESCRIPTION}</c> directive cannot hold ( a closing brace ends it ).</summary>
/// <param name="AName">The visualizer's name.</param>
/// <returns>The description.</returns>
function PackageDescriptionFromName( const AName: string ): string;

/// <summary>The files that already exist in a folder.</summary>
/// <param name="AFolder">The folder.</param>
/// <param name="AFiles">The files to be written.</param>
/// <returns>Their full paths.</returns>
function ExistingVisualizerFiles( const AFolder: string; const AFiles: TArray<TVisualizerFile> ): TArray<string>;

/// <summary>The file names the IDE may have a file open under: a form file is open as its unit, and a package source may
/// be open as its project ( the <c>.dproj</c> of the same name ).</summary>
/// <param name="APath">The file's full path.</param>
/// <returns>The names to look for, one or more.</returns>
function OpenModuleNames( const APath: string ): TArray<string>;

/// <summary>Writes the files to a folder, making it when asked, all or none.  Every path is checked first ( each
/// full path, with its temporary copy's name, within <c>MAX_PATH</c>; no read-only target ), before anything is made
/// or written.  Then every file is written to a temporary file; then each is put in place, a file it replaces kept
/// as a backup until all are in place.  On ANY failure part-way, of whatever class, the files already put in place
/// are taken out, the backups put back, the temporaries deleted and the folders made for the files taken out again when
/// nothing else is in them.</summary>
/// <param name="AFolder">The folder.</param>
/// <param name="AFiles">The files.</param>
/// <param name="ACreateFolder">Whether a missing folder is made.</param>
/// <param name="AOnStep">Called after each temporary is written and after each file is put in place, with its path;
/// nil for none.  A test seam: a raise from it is a failure part-way.</param>
/// <returns>The backups that could not be deleted once all were in place ( normally none ); the files are written.
/// </returns>
/// <exception cref="EDebugVisualizerError">A path is too long; the folder is missing and not to be made, or cannot be
/// made; a file to be replaced is read-only; or a file cannot be written or put in place ( locked, a full disk ).  The
/// message names the file, and says that nothing was changed, or names what could not be put back and the copy each of
/// the user's files is kept in.</exception>
/// <exception cref="System.SysUtils.Exception">Any other failure part-way ( a path routine's, or <c>AOnStep</c>'s ),
/// raised as it was, after the folder is put back as it was; as <c>EDebugVisualizerError</c> when that could not all be
/// done.</exception>
function WriteVisualizerFiles( const AFolder: string; const AFiles: TArray<TVisualizerFile>;
  const ACreateFolder: Boolean; const AOnStep: TVisualizerWriteStep = nil ): TArray<string>;

implementation

uses
  Winapi.Windows,
  System.Classes, System.Character, System.IOUtils, System.Math, System.Generics.Collections, System.StrUtils,
  System.RegularExpressions,
  CodeTemplateCore;

const
  /// <summary>What opens a token in a template: <c>{{UnitName}}</c>.  A single brace is Pascal's own.</summary>
  cTokenOpen        = '{{';
  /// <summary>What closes a token.</summary>
  cTokenClose       = '}}';
  /// <summary>What the viewer's window identifier starts with ( <see cref="ViewerWindowIdentifier"/> ).</summary>
  cWindowIdentifierPrefix = 'DDevExtVisualizer_';
  /// <summary>The longest piece of a generated string literal ( Delphi allows 255 ).</summary>
  cLiteralPiece     = 120;
  /// <summary>The longest visualizer name and class name.  Each goes whole on a source line, and the name is escaped in a
  /// comment, where a character can take five; the compiler refuses a line past 1023 characters ( F2069 ).</summary>
  cMaxNameLength    = 150;
  /// <summary>How many elements of the generic types' array go on one source line.</summary>
  cGenericsPerLine  = 10;
  /// <summary>The longest package description: one <c>{$DESCRIPTION}</c> literal.</summary>
  cMaxPackageDescription = 255;
  /// <summary>The longest full path Windows opens without the long-path prefix ( <c>MAX_PATH</c> less the null ).
  /// </summary>
  cMaxPathLength    = 259;
  /// <summary>What a temporary or backup copy's name adds to its file's path ( <c>.new-12345678.dvtmp</c>; see
  /// <c>SpareName</c> ).</summary>
  cSpareSuffixLength = 19;

  /// <summary>Delphi's reserved words, which no generated name may be.</summary>
  cReservedWords    : array[ 0..64 ] of string = ( 'and', 'array', 'as', 'asm', 'begin', 'case', 'class', 'const',
    'constructor', 'destructor', 'dispinterface', 'div', 'do', 'downto', 'else', 'end', 'except', 'exports', 'file',
    'finalization', 'finally', 'for', 'function', 'goto', 'if', 'implementation', 'in', 'inherited', 'initialization',
    'inline', 'interface', 'is', 'label', 'library', 'mod', 'nil', 'not', 'object', 'of', 'or', 'out', 'packed',
    'procedure', 'program', 'property', 'raise', 'record', 'repeat', 'resourcestring', 'set', 'shl', 'shr', 'string',
    'then', 'threadvar', 'to', 'try', 'type', 'unit', 'until', 'uses', 'var', 'while', 'with', 'xor' );

  /// <summary>The packages a generated package can require ( <c>vcl</c> only with the frame ); the package may not
  /// take one's name.</summary>
  cRequiredPackages : array[ 0..2 ] of string = ( 'rtl', 'vcl', 'designide' );

  /// <summary>The names the visualizer unit declares itself; the class may not take one.</summary>
  cUnitOwnNames     : array[ 0..3 ] of string = ( 'GVisualizer', 'Register', 'UnregisterVisualizer',
    'cSupportedTypes' );

  {$REGION 'Templates'}
  // The visualizer unit, after Embarcadero's samples ( source\Visualizers ).  A {{Token}} is replaced once, in one
  // pass: text put in is never scanned again
  cVisualizerUnit = '''
    unit {{UnitName}};

    // {{NameComment}}: a debugger visualizer for Delphi 13, made by DDevExtensions' Debug Visualizer Wizard.  Install
    // the design-only package that holds this unit; the visualizer is registered by Register and unregistered when
    // the package unloads.

    interface

    /// <summary>Registers the visualizer with the IDE's debugger; called by the IDE when the package loads.</summary>
    procedure Register;

    implementation

    uses
      System.SysUtils,
      ToolsAPI{{ViewerUses}};

    const
      /// <summary>The name the IDE keeps the visualizer's settings under; never translated.</summary>
      cIdentifier = {{Identifier}};
      /// <summary>The name shown in Tools > Options > Debugger > Visualizers.</summary>
      cDisplayName = {{DisplayName}};
      /// <summary>The description shown there.</summary>
      cDescription = {{Description}};
    {{KindConstants}}  /// <summary>Whether the descendants of the supported types are handled too.</summary>
      cIncludeDescendants = {{IncludeDescendants}};
      /// <summary>The types the visualizer handles, as the debugger names them.</summary>
      cSupportedTypes: array [0 .. {{LastType}}] of string = ({{Types}});
      /// <summary>Which of them are open generic types (TList<T>, TList<>), reported as generic.</summary>
      cGenericTypes: array [0 .. {{LastType}}] of Boolean = ({{Generics}});

    type
      /// <summary>{{NameComment}}.</summary>
      {{VisualizerClass}} = class(TInterfacedObject, IOTADebuggerVisualizer, IOTADebuggerVisualizer250{{KindInterfaces}})
      public
        { IOTADebuggerVisualizer }
        function GetSupportedTypeCount: Integer;
        procedure GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean); overload;
        function GetVisualizerIdentifier: string;
        function GetVisualizerName: string;
        function GetVisualizerDescription: string;
        { IOTADebuggerVisualizer250 }
        procedure GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean;
          var IsGeneric: Boolean); overload;
    {{KindDeclarations}}  end;

    var
      /// <summary>The registered visualizer; nil when none is.</summary>
      GVisualizer: IOTADebuggerVisualizer;

    { {{VisualizerClass}} }

    function {{VisualizerClass}}.GetSupportedTypeCount: Integer;
    begin
      Result := Length(cSupportedTypes);
    end;

    procedure {{VisualizerClass}}.GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean);
    begin
      TypeName := cSupportedTypes[Index];
      AllDescendants := cIncludeDescendants;
    end;

    procedure {{VisualizerClass}}.GetSupportedType(Index: Integer; var TypeName: string; var AllDescendants: Boolean;
      var IsGeneric: Boolean);
    begin
      GetSupportedType(Index, TypeName, AllDescendants);
      IsGeneric := cGenericTypes[Index];
    end;

    function {{VisualizerClass}}.GetVisualizerIdentifier: string;
    begin
      Result := cIdentifier;
    end;

    function {{VisualizerClass}}.GetVisualizerName: string;
    begin
      Result := cDisplayName;
    end;

    function {{VisualizerClass}}.GetVisualizerDescription: string;
    begin
      Result := cDescription;
    end;
    {{KindBodies}}
    procedure Register;
    var
      LDebugger: IOTADebuggerServices;
    begin
      if (GVisualizer = nil) and Supports(BorlandIDEServices, IOTADebuggerServices, LDebugger) then
      begin
        var LVisualizer: IOTADebuggerVisualizer := {{VisualizerClass}}.Create;
        LDebugger.RegisterDebugVisualizer(LVisualizer);
        // Kept only once the debugger has it, so finalization unregisters only what was registered
        GVisualizer := LVisualizer;
      end;
    end;

    {{Unregister}}

    initialization

    finalization
      UnregisterVisualizer;

    end.
    ''';

  cUnregisterPlain = '''
    /// <summary>Unregisters the visualizer, when one is registered.</summary>
    procedure UnregisterVisualizer;
    var
      LDebugger: IOTADebuggerServices;
    begin
      if GVisualizer = nil then
        Exit;
      try
        if Supports(BorlandIDEServices, IOTADebuggerServices, LDebugger) then
          LDebugger.UnregisterDebugVisualizer(GVisualizer);
      finally
        GVisualizer := nil;
      end;
    end;
    ''';

  // With a viewer frame: its windows run this package's code, so none may outlive it
  cUnregisterWithViewers = '''
    /// <summary>Closes the viewer windows still open, then unregisters the visualizer, when one is registered.
    /// </summary>
    procedure UnregisterVisualizer;
    var
      LDebugger: IOTADebuggerServices;
    begin
      if GVisualizer = nil then
        Exit;
      try
        try
          // No window may be left running this package's code once it unloads
          CloseAllViewers;
        finally
          if Supports(BorlandIDEServices, IOTADebuggerServices, LDebugger) then
            LDebugger.UnregisterDebugVisualizer(GVisualizer);
        end;
      finally
        GVisualizer := nil;
      end;
    end;
    ''';

  cViewerConstants = '''
      /// <summary>The viewer's caption in the debugger's menus.</summary>
      cMenuCaption = {{MenuCaption}};
    ''';

  cReplacerDeclaration = '''
        { IOTADebuggerVisualizerValueReplacer }
        function GetReplacementValue(const Expression, TypeName, EvalResult: string): string;
    ''';

  cViewerDeclaration = '''
        { IOTADebuggerVisualizerExternalViewer }
        function GetMenuText: string;
        function Show(const Expression, TypeName, EvalResult: string; SuggestedLeft,
          SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
    ''';

  cReplacerBody = '''
    function {{VisualizerClass}}.GetReplacementValue(const Expression, TypeName, EvalResult: string): string;
    begin
    {{ReplacerBody}}
    end;
    ''';

  cViewerBody = '''
    function {{VisualizerClass}}.GetMenuText: string;
    begin
      Result := cMenuCaption;
    end;

    function {{VisualizerClass}}.Show(const Expression, TypeName, EvalResult: string; SuggestedLeft,
      SuggestedTop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
    begin
    {{ShowBody}}
    end;
    ''';

  cDefaultReplacementCode = '''
    // The text the debugger shows in place of EvalResult
    Result := EvalResult;
    ''';

  cDefaultShowCode = '''
    // A new viewer window on the value, placed where the debugger suggests
    Result := OpenViewer(TWatchedValue.Create(Expression, TypeName, EvalResult), SuggestedLeft, SuggestedTop);
    ''';

  // The viewer's unit: a frame hosted in one of the IDE's dockable windows through INTACustomDockableForm, as
  // Embarcadero's StringListVisualizer sample hosts its own
  cFrameUnit = '''
    unit {{ViewerUnit}};

    // The viewer of {{NameComment}}: a frame the IDE shows in a dockable window, made by DDevExtensions' Debug
    // Visualizer Wizard.  It shows the value in a memo; design it as you need.{{EvaluateComment}}

    interface

    uses
      System.Classes,
      Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
      ToolsAPI;

    type
      /// <summary>What the debugger hands a viewer: an expression, its type and its value as text.</summary>
      TWatchedValue = record
        /// <summary>The expression, as it stands in the debugger.</summary>
        Expression: string;
        /// <summary>Its type, as the debugger names it.</summary>
        TypeName: string;
        /// <summary>Its value, as the debugger gave it.</summary>
        Value: string;
        /// <summary>Fills the record.</summary>
        constructor Create(const AExpression, ATypeName, AValue: string);
      end;

      /// <summary>The viewer: one of the IDE's dockable windows holds it, and the debugger refreshes it through
      /// IOTADebuggerVisualizerExternalViewerUpdater.</summary>
      {{ViewerClass}} = class(TFrame, IOTADebuggerVisualizerExternalViewerUpdater)
        ValueMemo: TMemo;
      private
        FWindow: TCustomForm;
        FShown: TWatchedValue;
        FOnClosed: TOTAVisualizerClosedProcedure;
      protected
        procedure SetParent(AParent: TWinControl); override;
      public
        /// <summary>Makes the frame and adds it to the open viewers.</summary>
        constructor Create(AOwner: TComponent); override;
        /// <summary>Takes the frame off the open viewers.</summary>
        destructor Destroy; override;
        /// <summary>Shows a value.</summary>
        procedure Display(const AValue: TWatchedValue);
        /// <summary>Tells the frame which window holds it, so CloseVisualizer can close it.</summary>
        procedure HostedBy(const AWindow: TCustomForm);
    {{EvaluateDeclaration}}    { IOTADebuggerVisualizerExternalViewerUpdater }
        procedure CloseVisualizer;
        procedure MarkUnavailable(Reason: TOTAVisualizerUnavailableReason);
        procedure RefreshVisualizer(const Expression, TypeName, EvalResult: string);
        procedure SetClosedCallback(ClosedProc: TOTAVisualizerClosedProcedure);
        /// <summary>The value shown.</summary>
        property Shown: TWatchedValue read FShown;
      end;

    /// <summary>Opens a viewer on a value: asks the IDE for a dockable window with the frame on it, places and themes
    /// it.</summary>
    /// <returns>The frame, through which the debugger refreshes and closes the viewer.</returns>
    function OpenViewer(const AValue: TWatchedValue; ALeft, ATop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;

    /// <summary>Closes and frees every viewer window still open.  The windows run this package's code, so none may
    /// outlive it: the visualizer unit calls this before it unregisters the visualizer.  When a window cannot be closed,
    /// the package stays in memory until the IDE closes, so the window still has its code, and the Messages view says
    /// so.</summary>
    procedure CloseAllViewers;

    implementation

    uses
      Winapi.Windows,
      System.SysUtils, System.IniFiles, System.Generics.Collections,{{EvaluateUses}}
      Vcl.ActnList, Vcl.ImgList, Vcl.Menus, Vcl.ComCtrls,
      DesignIntf;

    {$R *.dfm}

    type
      /// <summary>What the IDE asks about the dockable window it makes for a viewer: its caption, the frame to put on
      /// it, and that it has no menu, toolbar or saved state.</summary>
      {{WindowClass}} = class(TInterfacedObject, INTACustomDockableForm)
      private
        FValue: TWatchedValue;
        FViewer: {{ViewerClass}};
      public
        /// <summary>A window description for a viewer that will show a value.</summary>
        constructor Create(const AValue: TWatchedValue);
        /// <summary>The frame, once the IDE has made it.</summary>
        property Viewer: {{ViewerClass}} read FViewer;
        { INTACustomDockableForm }
        function GetCaption: string;
        function GetIdentifier: string;
        function GetFrameClass: TCustomFrameClass;
        procedure FrameCreated(AFrame: TCustomFrame);
        function GetMenuActionList: TCustomActionList;
        function GetMenuImageList: TCustomImageList;
        procedure CustomizePopupMenu(PopupMenu: TPopupMenu);
        function GetToolBarActionList: TCustomActionList;
        function GetToolBarImageList: TCustomImageList;
        procedure CustomizeToolBar(ToolBar: TToolBar);
        procedure SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
        procedure LoadWindowState(Desktop: TCustomIniFile; const Section: string);
        function GetEditState: TEditState;
        function EditAction(Action: TEditAction): Boolean;
      end;
    {{EvaluateTypes}}
    const
      /// <summary>The name the IDE knows the viewer's windows by; never translated.</summary>
      cWindowIdentifier = {{WindowIdentifier}};

    resourcestring
      sProcessRunning = 'The process is running.';
      sOutOfScope = 'The value is out of scope.';
      sViewerStillOpen = 'the window is still there';
      sPackageKept = 'a viewer window could not be closed, so its package stays in memory.  Restart the IDE before ' +
        'you build or install the package again.  Reason: ';

    var
      /// <summary>The viewers open; made with the unit, and freed with it unless one could not be closed.</summary>
      GViewers: TList<{{ViewerClass}}>;
      /// <summary>True once the package is kept in memory.</summary>
      GPackageKept: Boolean;

    /// <summary>Keeps this package's code in memory until the IDE closes, so a window left open cannot run code that
    /// has gone, and says so in the Messages view (no message box: the IDE is unloading the package).</summary>
    procedure KeepPackageLoaded(const AReason: string);
    var
      LMessages: IOTAMessageServices;
    begin
      if GPackageKept then
        Exit;
      // A second load of this package's own file: the IDE's unload then no longer takes it out of memory
      if LoadLibrary(PChar(GetModuleName(HInstance))) = 0 then
        RaiseLastOSError;
      GPackageKept := True;
      if Supports(BorlandIDEServices, IOTAMessageServices, LMessages) then
        LMessages.AddTitleMessage({{DisplayName}} + ': ' + sPackageKept + AReason);
    end;

    /// <summary>Whether a window of this unit's is on a parent, or on anything on it.</summary>
    function HoldsViewer(const AParent: TWinControl): Boolean;
    begin
      Result := AParent is {{ViewerClass}};
      for var I := 0 to AParent.ControlCount - 1 do
      begin
        if Result then
          Break;
        if AParent.Controls[I] is TWinControl then
          Result := HoldsViewer(TWinControl(AParent.Controls[I]));
      end;
    end;

    /// <summary>Whether any window of the IDE still holds a viewer, listed in GViewers or not.</summary>
    function ViewerOnScreen: Boolean;
    begin
      Result := False;
      for var I := 0 to Screen.CustomFormCount - 1 do
        if HoldsViewer(Screen.CustomForms[I]) then
          Exit(True);
    end;

    function OpenViewer(const AValue: TWatchedValue; ALeft, ATop: Integer): IOTADebuggerVisualizerExternalViewerUpdater;
    var
      LServices: INTAServices;
      LTheming: IOTAIDEThemingServices;
    begin
      if not Supports(BorlandIDEServices, INTAServices, LServices) then
        raise EInvalidOpException.Create('The IDE offers no INTAServices');
      var LWindow := {{WindowClass}}.Create(AValue);
      var LDockable: INTACustomDockableForm := LWindow;
      // The IDE makes the window and the frame on it (FrameCreated) before this returns
      var LForm := LServices.CreateDockableForm(LDockable);
      if LWindow.Viewer = nil then
        raise EInvalidOpException.Create('The IDE made no viewer frame');
      LForm.SetBounds(ALeft, ATop, LForm.Width, LForm.Height);
      if Supports(BorlandIDEServices, IOTAIDEThemingServices, LTheming) and LTheming.IDEThemingEnabled then
        LTheming.ApplyTheme(LForm);
      LWindow.Viewer.HostedBy(LForm);
      Result := LWindow.Viewer;
    end;

    procedure CloseAllViewers;
    begin
      var LReason := '';
      for var LViewer in GViewers.ToArray do
        // Closing one window may have closed another
        if GViewers.Contains(LViewer) then
          try
            // Freeing the window frees the frame on it when the window owns it, and the frame then leaves the list
            var LForm := GetParentForm(LViewer, False);
            LForm.Free;
            if GViewers.Contains(LViewer) then
              LViewer.Free;
          except
            // The other windows must still be closed, and the package kept for this one: KeepPackageLoaded says why
            on E: Exception do
              LReason := E.ClassName + ': ' + E.Message;
          end;
      if (LReason = '') and ((GViewers.Count > 0) or ViewerOnScreen) then
        LReason := sViewerStillOpen;
      if LReason <> '' then
        KeepPackageLoaded(LReason);
    end;

    { TWatchedValue }

    constructor TWatchedValue.Create(const AExpression, ATypeName, AValue: string);
    begin
      Expression := AExpression;
      TypeName := ATypeName;
      Value := AValue;
    end;

    { {{ViewerClass}} }

    constructor {{ViewerClass}}.Create(AOwner: TComponent);
    begin
      inherited;
      GViewers.Add(Self);
    end;

    destructor {{ViewerClass}}.Destroy;
    begin
      GViewers.Remove(Self);
      inherited;
    end;

    procedure {{ViewerClass}}.Display(const AValue: TWatchedValue);
    begin
      FShown := AValue;
      ValueMemo.Text := AValue.Value;
    end;

    procedure {{ViewerClass}}.HostedBy(const AWindow: TCustomForm);
    begin
      FWindow := AWindow;
    end;

    procedure {{ViewerClass}}.SetParent(AParent: TWinControl);
    begin
      // Taken off its window: the window is closing, so the debugger stops refreshing this viewer
      if (AParent = nil) and Assigned(FOnClosed) then
      begin
        var LClosed := FOnClosed;
        FOnClosed := nil;
        LClosed();
      end;
      inherited;
    end;

    procedure {{ViewerClass}}.CloseVisualizer;
    begin
      if FWindow <> nil then
        FWindow.Close;
    end;

    procedure {{ViewerClass}}.MarkUnavailable(Reason: TOTAVisualizerUnavailableReason);
    begin
      case Reason of
        ovurProcessRunning:
          ValueMemo.Text := sProcessRunning;
        ovurOutOfScope:
          ValueMemo.Text := sOutOfScope;
      else
        raise EArgumentOutOfRangeException.Create('Unknown unavailable reason ' + IntToStr(Ord(Reason)));
      end;
    end;

    procedure {{ViewerClass}}.RefreshVisualizer(const Expression, TypeName, EvalResult: string);
    begin
      Display(TWatchedValue.Create(Expression, TypeName, EvalResult));
    end;

    procedure {{ViewerClass}}.SetClosedCallback(ClosedProc: TOTAVisualizerClosedProcedure);
    begin
      FOnClosed := ClosedProc;
    end;
    {{EvaluateBody}}
    { {{WindowClass}} }

    constructor {{WindowClass}}.Create(const AValue: TWatchedValue);
    begin
      inherited Create;
      FValue := AValue;
    end;

    function {{WindowClass}}.GetCaption: string;
    begin
      Result := {{DisplayName}} + ' - ' + FValue.Expression;
    end;

    function {{WindowClass}}.GetIdentifier: string;
    begin
      Result := cWindowIdentifier;
    end;

    function {{WindowClass}}.GetFrameClass: TCustomFrameClass;
    begin
      Result := {{ViewerClass}};
    end;

    procedure {{WindowClass}}.FrameCreated(AFrame: TCustomFrame);
    begin
      FViewer := AFrame as {{ViewerClass}};
      FViewer.Display(FValue);
    end;

    function {{WindowClass}}.GetMenuActionList: TCustomActionList;
    begin
      Result := nil;
    end;

    function {{WindowClass}}.GetMenuImageList: TCustomImageList;
    begin
      Result := nil;
    end;

    procedure {{WindowClass}}.CustomizePopupMenu(PopupMenu: TPopupMenu);
    begin
      // No items of its own
    end;

    function {{WindowClass}}.GetToolBarActionList: TCustomActionList;
    begin
      Result := nil;
    end;

    function {{WindowClass}}.GetToolBarImageList: TCustomImageList;
    begin
      Result := nil;
    end;

    procedure {{WindowClass}}.CustomizeToolBar(ToolBar: TToolBar);
    begin
      // No toolbar
    end;

    procedure {{WindowClass}}.SaveWindowState(Desktop: TCustomIniFile; const Section: string; IsProject: Boolean);
    begin
      // Not kept in the desktop: a viewer lasts only as long as its value
    end;

    procedure {{WindowClass}}.LoadWindowState(Desktop: TCustomIniFile; const Section: string);
    begin
      // Not kept in the desktop
    end;

    function {{WindowClass}}.GetEditState: TEditState;
    begin
      Result := [];
    end;

    function {{WindowClass}}.EditAction(Action: TEditAction): Boolean;
    begin
      Result := False;
    end;

    initialization
      GViewers := TList<{{ViewerClass}}>.Create;

    finalization
      // The visualizer unit has closed them already; this catches any left when it was never registered
      CloseAllViewers;
      // A viewer that could not be closed still takes itself off the list when it goes
      if GViewers.Count = 0 then
        FreeAndNil(GViewers);

    end.
    ''';

  cEvaluateComment = '''
    // Evaluate reads another expression's value from the paused process; it keeps no debugger object past the call.
    ''';

  cEvaluateDeclaration = '''
        /// <summary>Evaluates an expression on the paused process's current thread, waiting for a deferred result.
        /// </summary>
        /// <returns>True with the value, which ends in sValueCut when the debugger cut it; False with the debugger's
        /// reason, or why it could not evaluate (no result within cEvaluateTimeout included).</returns>
        function Evaluate(const AExpression: string; out AValue: string): Boolean;
    ''';

  cEvaluateTypes = '''
      /// <summary>Waits for one deferred evaluation's result.  The debugger tells every notifier of a thread about every
      /// evaluation on it.  It runs one at a time, so another expression's result means ours will not come: the wait
      /// ends, and that result is not taken for ours.</summary>
      {{NotifierClass}} = class(TNotifierObject, IOTAThreadNotifier, IOTAThreadNotifier160)
      private
        FAwaited: string;
        FDone: Boolean;
        FFailed: Boolean;
        FResult: string;
      public
        /// <summary>Makes a notifier that waits for one expression's result.</summary>
        constructor Create(const AExpression: string);
        { IOTAThreadNotifier }
        procedure ThreadNotify(Reason: TOTANotifyReason);
        procedure EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean; ResultAddress,
          ResultSize: LongWord; ReturnCode: Integer); overload;
        procedure ModifyComplete(const ExprStr, ResultStr: string; ReturnCode: Integer);
        { IOTAThreadNotifier160 }
        procedure EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean;
          ResultAddress: TOTAAddress; ResultSize: LongWord; ReturnCode: Integer); overload;
        /// <summary>Whether the result has come.</summary>
        property Done: Boolean read FDone;
        /// <summary>Whether the debugger reported an error.</summary>
        property Failed: Boolean read FFailed;
        /// <summary>The value, or the debugger's reason.</summary>
        property ResultText: string read FResult;
      end;

    const
      /// <summary>How long Evaluate waits for a deferred result, in milliseconds.</summary>
      cEvaluateTimeout = 10000;
      /// <summary>The size of the buffer the debugger writes a value to, in characters.</summary>
      cEvaluateBufferChars = 65536;

    resourcestring
      sNoProcess = 'No process is paused in the debugger.';
      sProcessEnded = 'The process ended during the evaluation.';
      sBusy = 'The debugger is busy with another evaluation.';
      sTimedOut = 'The evaluation gave no result within the time allowed.';
      sOtherResult = 'The debugger gave the result of another expression instead: ';
      sValueCut = ' '#$2026'(cut)';

    /// <summary>Whether the debugger still has a thread, found by its process's id and its own.  The objects looked up
    /// are released inside, while they are valid.</summary>
    function DebugThreadAlive(const AProcessId, AThreadId: Cardinal): Boolean;
    var
      LDebugger: IOTADebuggerServices;
    begin
      Result := False;
      if not Supports(BorlandIDEServices, IOTADebuggerServices, LDebugger) then
        Exit;
      for var P := 0 to LDebugger.ProcessCount - 1 do
      begin
        var LProcess := LDebugger.Processes[P];
        if LProcess.ProcessId = AProcessId then
          for var T := 0 to LProcess.ThreadCount - 1 do
          begin
            var LThread := LProcess.Threads[T];
            if LThread.OSThreadID = AThreadId then
              Exit(True);
          end;
      end;
    end;
    ''';

  cEvaluateBody = '''
    function {{ViewerClass}}.Evaluate(const AExpression: string; out AValue: string): Boolean;
    var
      LDebugger: IOTADebuggerServices;
      LProcess: IOTAProcess;
      LThread: IOTAThread;
      LBuffer: TArray<Char>;
      LCanModify: Boolean;
      LAddress: TOTAAddress;
      LSize, LValue: LongWord;
    begin
      // Each debugger object in a local of its own (a chained call keeps a hidden reference to the routine's end), and
      // none kept past the call: the IDE frees them when the debug session ends, whatever references are left
      Result := False;
      AValue := sNoProcess;
      if not Supports(BorlandIDEServices, IOTADebuggerServices, LDebugger) then
        Exit;
      LProcess := LDebugger.CurrentProcess;
      if LProcess = nil then
        Exit;
      LThread := LProcess.CurrentThread;
      if LThread = nil then
        Exit;
      var LProcessId := LProcess.ProcessId;
      var LThreadId := LThread.OSThreadID;
      SetLength(LBuffer, cEvaluateBufferChars);
      // The debugger pumps messages inside Evaluate, so the session can end during it
      var LOutcome := LThread.Evaluate(AExpression, PChar(LBuffer), cEvaluateBufferChars, LCanModify, True, nil, LAddress,
        LSize, LValue);
      if not DebugThreadAlive(LProcessId, LThreadId) then
      begin
        // The IDE has freed them: let go without releasing
        Pointer(LThread) := nil;
        Pointer(LProcess) := nil;
        AValue := sProcessEnded;
        Exit;
      end;
      LBuffer[High(LBuffer)] := #0;
      case LOutcome of
        erOK:
          begin
            AValue := PChar(LBuffer);
            // A value that fills the buffer was cut by the debugger: marked, so it is never taken for the whole value
            if Length(AValue) >= High(LBuffer) then
              AValue := AValue + sValueCut;
            Result := True;
          end;
        erError:
          AValue := PChar(LBuffer);
        erBusy:
          AValue := sBusy;
        erDeferred:
          begin
            var LNotifier := {{NotifierClass}}.Create(AExpression);
            var LNotifierIntf: IOTAThreadNotifier := LNotifier;
            var LIndex := LThread.AddNotifier(LNotifierIntf);
            var LAlive := True;
            var LClock := TStopwatch.StartNew;
            try
              while LAlive and not LNotifier.Done and (LClock.ElapsedMilliseconds < cEvaluateTimeout) do
              begin
                LDebugger.ProcessDebugEvents;
                LAlive := DebugThreadAlive(LProcessId, LThreadId);
                // Leaves the processor to the program being evaluated
                if LAlive and not LNotifier.Done then
                  Sleep(1);
              end;
            finally
              // Also when a debugger event raised: a notifier left behind would be called after this package is unloaded
              LAlive := DebugThreadAlive(LProcessId, LThreadId);
              if LAlive then
                LThread.RemoveNotifier(LIndex)
              else
              begin
                Pointer(LThread) := nil;
                Pointer(LProcess) := nil;
              end;
            end;
            if not LAlive then
            begin
              AValue := sProcessEnded;
              Exit;
            end;
            if not LNotifier.Done then
            begin
              // The thread is still there but no result came: give up rather than hang the IDE
              AValue := sTimedOut;
              Exit;
            end;
            AValue := LNotifier.ResultText;
            Result := not LNotifier.Failed;
          end;
      else
        raise EArgumentOutOfRangeException.Create('Unknown evaluate result ' + IntToStr(Ord(LOutcome)));
      end;
    end;

    { {{NotifierClass}} }

    /// <summary>An expression without its spaces, which the debugger may set in its own way.</summary>
    function WithoutSpaces(const AExpression: string): string;
    begin
      Result := StringReplace(AExpression, ' ', '', [rfReplaceAll]);
    end;

    constructor {{NotifierClass}}.Create(const AExpression: string);
    begin
      inherited Create;
      FAwaited := WithoutSpaces(AExpression);
    end;

    procedure {{NotifierClass}}.ThreadNotify(Reason: TOTANotifyReason);
    begin
      // Not followed
    end;

    procedure {{NotifierClass}}.EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean; ResultAddress,
      ResultSize: LongWord; ReturnCode: Integer);
    begin
      EvaluateComplete(ExprStr, ResultStr, CanModify, TOTAAddress(ResultAddress), ResultSize, ReturnCode);
    end;

    procedure {{NotifierClass}}.EvaluateComplete(const ExprStr, ResultStr: string; CanModify: Boolean;
      ResultAddress: TOTAAddress; ResultSize: LongWord; ReturnCode: Integer);
    begin
      if FDone then
        Exit;
      FDone := True;
      // One that comes without its expression is taken as ours
      var LExpression := WithoutSpaces(ExprStr);
      if (LExpression = '') or SameText(LExpression, FAwaited) then
      begin
        FResult := ResultStr;
        FFailed := ReturnCode <> 0;
      end
      else
      begin
        FResult := sOtherResult + ExprStr;
        FFailed := True;
      end;
    end;

    procedure {{NotifierClass}}.ModifyComplete(const ExprStr, ResultStr: string; ReturnCode: Integer);
    begin
      // Never modifies
    end;
    ''';

  // The viewer frame's form
  cFrameForm = '''
    object {{ViewerObject}}: {{ViewerClass}}
      Left = 0
      Top = 0
      Width = 480
      Height = 320
      TabOrder = 0
      object ValueMemo: TMemo
        Left = 0
        Top = 0
        Width = 480
        Height = 320
        Align = alClient
        ReadOnly = True
        ScrollBars = ssBoth
        TabOrder = 0
        WordWrap = False
      end
    end
    ''';

  // The package: what the IDE needs of a design-time package, and no more
  cPackage = '''
    package {{PackageName}};

    // A debugger visualizer, made by DDevExtensions' Debug Visualizer Wizard.  Install it in the IDE (Project Manager,
    // Install).  Build it for the IDE that installs it: Win64 for the 64-bit IDE, Win32 for the 32-bit one.
    //
    // DESIGNONLY: the IDE loads the package, and no program may link it.  LIBSUFFIX AUTO: the built file carries the
    // IDE's version, so one built for another version is never loaded by mistake.  DESCRIPTION: what Component >
    // Install Packages shows.  It requires the IDE's own package for ToolsAPI and the libraries its units use.

    {$DESIGNONLY}
    {$LIBSUFFIX AUTO}
    {$DESCRIPTION {{PackageDescription}}}

    requires
      {{Requires}};

    contains
      {{Contains}};

    end.
    ''';
  {$ENDREGION}

function KindReplaces( const AKind: TVisualizerKind ): Boolean;
begin

  Result            := AKind in [ vkValueReplacer, vkBoth ];

end;

function KindViews( const AKind: TVisualizerKind ): Boolean;
begin

  Result            := AKind in [ vkExternalViewer, vkBoth ];

end;

function GeneratesFrame( const ASpec: TDebugVisualizerSpec ): Boolean;
begin

  Result            := KindViews( ASpec.Kind ) and ASpec.CreateFrame;

end;

{ TDebugVisualizerSpec }

class function TDebugVisualizerSpec.New: TDebugVisualizerSpec;
begin

  Result            := Default( TDebugVisualizerSpec );
  Result.Kind       := vkValueReplacer;
  Result.AllDescendants := True;
  Result.CreateFrame := True;
  Result.CreateFolder := True;
  Result.CreatePackage := True;

end;

/// <summary>Whether a name is one of Delphi's reserved words, in any case.</summary>
/// <param name="AName">The name.</param>
/// <returns>True when it is.</returns>
function IsReservedWord( const AName: string ): Boolean;
begin

  Result            := MatchText( AName, cReservedWords );

end;

/// <summary>Every identifier the templates write themselves, found by reading the templates: their tokens
/// ( <c>{{DisplayName}}</c> ), string literals and comments taken out first, so only code is read.  A name the user gives
/// that equals one of them would shadow it, and the generated unit would not compile.</summary>
/// <returns>The identifiers, each once.</returns>
function ReadTemplateIdentifiers: TArray<string>;
begin

  var sAll          := string.Join( sLineBreak, [ cVisualizerUnit, cUnregisterPlain, cUnregisterWithViewers,
    cViewerConstants, cReplacerDeclaration, cViewerDeclaration, cReplacerBody, cViewerBody, cDefaultReplacementCode,
    cDefaultShowCode, cFrameUnit, cEvaluateComment, cEvaluateDeclaration, cEvaluateTypes, cEvaluateBody, cFrameForm, cPackage ] );
  sAll              := TRegEx.Replace( sAll, '\{\{[A-Za-z]+\}\}', ' ' );
  sAll              := TRegEx.Replace( sAll, '''[^''\r\n]*''', ' ' );
  sAll              := TRegEx.Replace( sAll, '//[^\r\n]*', ' ' );
  sAll              := TRegEx.Replace( sAll, '\{[^}]*\}', ' ' );

  var oSeen         := TDictionary<string, Boolean>.Create;
  try
    Result          := [ ];
    for var oMatch in TRegEx.Matches( sAll, '[A-Za-z_][A-Za-z0-9_]*' ) do
    begin
      var sKey      := LowerCase( oMatch.Value );
      if oSeen.ContainsKey( sKey ) or IsReservedWord( sKey ) then Continue;
      oSeen.Add( sKey, True );
      Result        := Result + [ oMatch.Value ];
    end;
  finally
    oSeen.Free;
  end;

end;

var
  /// <summary>The identifiers the templates write, read when first asked for ( <c>ReadTemplateIdentifiers</c> ):
  /// most sessions never open the wizard.  Used on the main thread only.</summary>
  GTemplateIdentifiers: TArray<string>;

/// <summary>Whether a name is one the generated code writes itself ( a ToolsAPI interface, <c>BorlandIDEServices</c>,
/// <c>Supports</c>, a local of the templates ), in any case.</summary>
/// <param name="AName">The name.</param>
/// <returns>True when it is.</returns>
function IsTemplateName( const AName: string ): Boolean;
begin

  if GTemplateIdentifiers = nil then GTemplateIdentifiers := ReadTemplateIdentifiers;
  Result            := MatchText( AName, GTemplateIdentifiers );

end;

/// <summary>The output folder's problem, by the Code Template Wizard's rule ( <c>CodeTemplateFolderProblem</c>:
/// a character no folder may hold, a colon past the drive, the length ), worded for this wizard.</summary>
/// <param name="AFolder">The folder; absolute.</param>
/// <returns>The problem; empty when there is none.</returns>
function OutputFolderProblem( const AFolder: string ): string;
begin

  Result            := CodeTemplateFolderProblem( AFolder );
  if StartsText( 'Template folder', Result ) then
    Result          := 'The output folder' + Copy( Result, Length( 'Template folder' ) + 1, MaxInt );

end;

function IsPascalIdentifier( const AName: string; const AAllowDots: Boolean ): Boolean;
begin

  if not IsValidIdent( AName, AAllowDots ) then Exit( False );

  // Each part on its own: IsValidIdent takes an empty part ( My..Unit ) when dots are allowed
  for var sPart in AName.Split( [ '.' ] ) do
    if ( not IsValidIdent( sPart ) ) or IsReservedWord( sPart ) then Exit( False );
  Result            := True;

end;

/// <summary>Splits a text into lines at any line break ( CRLF, LF or CR ).</summary>
/// <param name="AText">The text.</param>
/// <returns>The lines; one empty line for an empty text.</returns>
function SplitLines( const AText: string ): TArray<string>;
begin

  Result            := AdjustLineBreaks( AText, tlbsLF ).Split( [ #10 ] );
  if Length( Result ) = 0 then Result := [ '' ];

end;

/// <summary>One line as quoted literals, cut into pieces no longer than a literal may hold.</summary>
/// <param name="ALine">The line.</param>
/// <returns>The pieces, each quoted.</returns>
function QuotedPieces( const ALine: string ): TArray<string>;
begin

  Result            := [ ];
  var iStart        := 1;
  while iStart <= Length( ALine ) do
  begin
    var iCount      := Min( cLiteralPiece, Length( ALine ) - iStart + 1 );
    // Never between the two halves of a surrogate pair
    if ( iStart + iCount <= Length( ALine ) ) and ALine[ iStart + iCount - 1 ].IsHighSurrogate then Dec( iCount );
    Result          := Result + [ QuotedStr( Copy( ALine, iStart, iCount ) ) ];
    Inc( iStart, iCount );
  end;
  if Length( Result ) = 0 then Result := [ '''''' ];

end;

function PascalStringExpression( const AText: string; const AIndent: Integer ): string;
begin

  // Each piece on a source line of its own: the compiler refuses a long one
  var sNewLine      := sLineBreak + StringOfChar( ' ', AIndent );
  var saLines       := SplitLines( AText );
  var saParts       : TArray<string> := [ ];
  for var iI := 0 to High( saLines ) do
  begin
    var sPart       := string.Join( ' +' + sNewLine, QuotedPieces( saLines[ iI ] ) );
    if iI < High( saLines ) then sPart := sPart + ' + sLineBreak +';
    saParts         := saParts + [ sPart ];
  end;
  Result            := string.Join( sNewLine, saParts );

end;

function IdentifierFromText( const AText: string ): string;
begin

  Result            := '';
  var bNewWord      := True;
  for var cChar in AText do
    if CharInSet( cChar, [ 'A'..'Z', 'a'..'z', '0'..'9', '_' ] ) then
    begin
      if bNewWord then
        Result      := Result + UpCase( cChar )
      else
        Result      := Result + cChar;
      bNewWord      := False;
    end
    else
      bNewWord      := True;
  if ( Result <> '' ) and CharInSet( Result[ 1 ], [ '0'..'9' ] ) then Result := '_' + Result;

end;

function SuggestNames( const ASpec: TDebugVisualizerSpec ): TDebugVisualizerSpec;
begin

  Result            := ASpec;
  var sCore         := IdentifierFromText( ASpec.Name );
  if sCore = '' then Exit;

  if not sCore.EndsWith( 'Visualizer', True ) then sCore := sCore + 'Visualizer';
  if Trim( Result.Identifier ) = '' then Result.Identifier := sCore;
  if Trim( Result.VisualizerClassName ) = '' then Result.VisualizerClassName := 'T' + sCore;
  if Trim( Result.BaseName ) = '' then Result.BaseName := sCore;
  if Trim( Result.PackageName ) = '' then Result.PackageName := sCore + 'Package';

end;

function SuggestUneditedNames( const ASpec: TDebugVisualizerSpec; const AEdited: TVisualizerNameFields ):
  TDebugVisualizerSpec;
begin

  Result            := ASpec;
  var rSuggested    := SuggestNames( ASpec );
  if ( nfIdentifier not in AEdited ) and ( Trim( Result.Identifier ) = '' ) then
    Result.Identifier := rSuggested.Identifier;
  if ( nfClass not in AEdited ) and ( Trim( Result.VisualizerClassName ) = '' ) then
    Result.VisualizerClassName := rSuggested.VisualizerClassName;
  if ( nfBaseName not in AEdited ) and ( Trim( Result.BaseName ) = '' ) then
    Result.BaseName := rSuggested.BaseName;
  if ( nfPackageName not in AEdited ) and ( Trim( Result.PackageName ) = '' ) then
    Result.PackageName := rSuggested.PackageName;
  if ( nfPackageDescription not in AEdited ) and ( Trim( Result.PackageDescription ) = '' ) and
    ( Trim( ASpec.Name ) <> '' ) then
    Result.PackageDescription := PackageDescriptionFromName( ASpec.Name );

end;

/// <summary>The base name with its dots taken out, for the class names made from it.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The name.</returns>
function CoreName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := StringReplace( Trim( ASpec.BaseName ), '.', '', [ rfReplaceAll ] );

end;

function VisualizerUnitName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := Trim( ASpec.BaseName ) + 'Impl';

end;

function FrameUnitName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := Trim( ASpec.BaseName ) + 'Frame';

end;

function FrameClassName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := 'T' + CoreName( ASpec ) + 'Frame';

end;

/// <summary>The frame's component name in its form.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns><c>fm&lt;core name&gt;</c>.</returns>
function FrameObjectName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := 'fm' + CoreName( ASpec );

end;

/// <summary>The class that answers the IDE's questions about the viewer's dockable window.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns><c>T&lt;core name&gt;ViewerWindow</c>.</returns>
function ViewerWindowClassName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := 'T' + CoreName( ASpec ) + 'ViewerWindow';

end;

function ViewerWindowIdentifier( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := cWindowIdentifierPrefix + CoreName( ASpec );

end;

/// <summary>The class that awaits a deferred evaluation.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The class name.</returns>
function NotifierClassName( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := 'T' + CoreName( ASpec ) + 'EvaluateNotifier';

end;

function VisualizerIdentifier( const ASpec: TDebugVisualizerSpec ): string;
begin

  if Trim( ASpec.IdentifierPrefix ) = '' then
    Result          := Trim( ASpec.Identifier )
  else
    Result          := Trim( ASpec.IdentifierPrefix ) + '.' + Trim( ASpec.Identifier );

end;

/// <summary>Whether a text holds a control character; line breaks count only when they are not allowed.</summary>
/// <param name="AText">The text.</param>
/// <param name="AAllowLineBreaks">Whether CR and LF are allowed.</param>
/// <returns>True when it holds one.</returns>
function HasControlChar( const AText: string; const AAllowLineBreaks: Boolean ): Boolean;
begin

  for var cChar in AText do
    if ( cChar < ' ' ) and not ( AAllowLineBreaks and CharInSet( cChar, [ #10, #13 ] ) ) then Exit( True );
  Result            := False;

end;

/// <summary>Whether a text is all ASCII.</summary>
/// <param name="AText">The text.</param>
/// <returns>True when every character is below 128.</returns>
function IsAscii( const AText: string ): Boolean;
begin

  for var cChar in AText do
    if Ord( cChar ) > 127 then Exit( False );
  Result            := True;

end;

function IsOpenGenericType( const ATypeName: string ): Boolean;
const
  /// <summary>Parameter names in Delphi's own units that no type of theirs has.  <c>TValue</c> is judged apart.</summary>
  cParameterNames   : array[ 0..6 ] of string = ( 'TKey', 'TResult', 'T1', 'T2', 'T3', 'T4', 'T5' );
begin

  var sType         := Trim( ATypeName );
  var iOpen         := sType.IndexOf( '<' );
  if ( iOpen < 1 ) or not sType.EndsWith( '>' ) then Exit( False );

  var bValue        := False;
  var bOther        := False;
  var sParameters   := sType.Substring( iOpen + 1, sType.Length - iOpen - 2 );
  for var sParameter in sParameters.Split( [ ',' ] ) do
  begin
    var sName       := Trim( sParameter );
    if SameText( sName, 'TValue' ) then
      bValue        := True
    else if ( sName = '' ) or ( ( sName.Length = 1 ) and sName[ 1 ].IsLetter ) or MatchText( sName, cParameterNames ) then
      bOther        := True
    else
      Exit( False );
  end;
  Result            := bOther or not bValue;

end;

function PackageDescriptionFromName( const AName: string ): string;
begin

  Result            := Trim( Trim( AName ).Replace( '}', '' ) );

end;

type
  /// <summary>The problems found so far.</summary>
  TProblemList      = record
    /// <summary>The problems.</summary>
    Items: TArray<TVisualizerProblem>;
    /// <summary>Adds a problem.</summary>
    /// <param name="ASection">The page to fix it on.</param>
    /// <param name="AText">What is wrong.</param>
    procedure Add( const ASection: TVisualizerSection; const AText: string );
    /// <summary>Adds the problem of a one-line text: missing, or holding a control character.</summary>
    /// <param name="ASection">The page to fix it on.</param>
    /// <param name="ACaption">What the text is.</param>
    /// <param name="AText">The text.</param>
    /// <param name="ARequired">Whether it must be given.</param>
    procedure CheckText( const ASection: TVisualizerSection; const ACaption, AText: string; const ARequired: Boolean );
  end;

procedure TProblemList.Add( const ASection: TVisualizerSection; const AText: string );
begin

  var rProblem      : TVisualizerProblem;
  rProblem.Section  := ASection;
  rProblem.Text     := AText;
  Items             := Items + [ rProblem ];

end;

procedure TProblemList.CheckText( const ASection: TVisualizerSection; const ACaption, AText: string;
  const ARequired: Boolean );
begin

  if ARequired and ( Trim( AText ) = '' ) then
    Add( ASection, Format( 'Give the %s', [ ACaption ] ) )
  else if HasControlChar( AText, False ) then
    Add( ASection, Format( 'The %s holds a line break or control character', [ ACaption ] ) );

end;

/// <summary>Adds the problems of the Details page.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AProblems">The list.</param>
procedure AddDetailsProblems( const ASpec: TDebugVisualizerSpec; var AProblems: TProblemList );
begin

  AProblems.CheckText( vsDetails, 'visualizer''s name', ASpec.Name, True );
  if Length( Trim( ASpec.Name ) ) > cMaxNameLength then
    AProblems.Add( vsDetails, Format( 'The visualizer''s name is longer than %d characters', [ cMaxNameLength ] ) );
  if HasControlChar( ASpec.Description, True ) then AProblems.Add( vsDetails, 'The description holds a control character' );
  AProblems.CheckText( vsDetails, 'identifier prefix', ASpec.IdentifierPrefix, False );
  AProblems.CheckText( vsDetails, 'identifier', ASpec.Identifier, True );
  if VisualizerIdentifier( ASpec ).Contains( '\' ) then
    AProblems.Add( vsDetails, 'The identifier holds a backslash, which the IDE''s registry key cannot' );
  if KindViews( ASpec.Kind ) then AProblems.CheckText( vsDetails, 'menu text', ASpec.MenuText, True );

end;

/// <summary>Adds the problems of the Class page.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AProblems">The list.</param>
procedure AddClassProblems( const ASpec: TDebugVisualizerSpec; var AProblems: TProblemList );
begin

  var sClass        := Trim( ASpec.VisualizerClassName );
  if sClass = '' then
    AProblems.Add( vsClass, 'Give the class name' )
  else if Length( sClass ) > cMaxNameLength then
    AProblems.Add( vsClass, Format( 'The class name is longer than %d characters', [ cMaxNameLength ] ) )
  else if not IsPascalIdentifier( sClass ) then
    AProblems.Add( vsClass, Format( 'The class name %s is not a Delphi identifier', [ sClass ] ) )
  else
  begin
    var saTaken     : TArray<string> := [ ];
    if Trim( ASpec.BaseName ) <> '' then
    begin
      saTaken       := saTaken + [ VisualizerUnitName( ASpec ) ];
      if GeneratesFrame( ASpec ) then
        saTaken     := saTaken + [ FrameUnitName( ASpec ), FrameClassName( ASpec ), FrameObjectName( ASpec ),
          ViewerWindowClassName( ASpec ), NotifierClassName( ASpec ) ];
    end;
    // The template's own names ( ToolsAPI interfaces, BorlandIDEServices, Supports ... ) would be shadowed
    if MatchText( sClass, cUnitOwnNames ) or MatchText( sClass, saTaken ) or IsTemplateName( sClass ) then
      AProblems.Add( vsClass, Format( 'The class name %s is a name the generated code uses itself', [ sClass ] ) );
  end;
  if Length( ASpec.TypeNames ) = 0 then AProblems.Add( vsClass, 'Add at least one supported type' );
  for var iI := 0 to High( ASpec.TypeNames ) do
  begin
    var sType       := Trim( ASpec.TypeNames[ iI ] );
    if sType = '' then
      AProblems.Add( vsClass, 'A supported type is empty' )
    else if HasControlChar( sType, False ) then
      AProblems.Add( vsClass, 'A supported type holds a control character' )
    else
      for var iJ := 0 to iI - 1 do
        if SameText( sType, Trim( ASpec.TypeNames[ iJ ] ) ) then
        begin
          AProblems.Add( vsClass, Format( 'The supported type %s is listed twice', [ sType ] ) );
          Break;
        end;
  end;

end;

/// <summary>Adds the problems of the External Viewer code page.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AProblems">The list.</param>
procedure AddViewerProblems( const ASpec: TDebugVisualizerSpec; var AProblems: TProblemList );
begin

  if KindViews( ASpec.Kind ) and ( not ASpec.CreateFrame ) and ( Trim( ASpec.ShowCode ) = '' ) then
    AProblems.Add( vsViewer, 'An external viewer needs the viewer frame or its own Show code' );

end;

/// <summary>Adds the problems of the Output page's folder and file name.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AProblems">The list.</param>
procedure AddOutputProblems( const ASpec: TDebugVisualizerSpec; var AProblems: TProblemList );
begin

  if Trim( ASpec.Folder ) = '' then
    AProblems.Add( vsOutput, 'Give the output folder' )
  else if not IsAbsoluteFolder( ASpec.Folder ) then
    AProblems.Add( vsOutput, Format( 'The output folder %s is not a full path (a drive or a share)', [ Trim( ASpec.Folder ) ] ) )
  else
  begin
    // A character no folder may hold would otherwise raise in the path routines, past every check
    var sFolderProblem := OutputFolderProblem( ASpec.Folder );
    if sFolderProblem <> '' then AProblems.Add( vsOutput, sFolderProblem );
  end;
  var sBase         := Trim( ASpec.BaseName );
  if sBase = '' then
    AProblems.Add( vsOutput, 'Give the file name' )
  else if not IsPascalIdentifier( sBase, True ) then
    AProblems.Add( vsOutput, Format( 'The file name %s does not make a Delphi unit name', [ sBase ] ) )
  else if GeneratesFrame( ASpec ) and not IsAscii( sBase ) then
    // The form file is written without a BOM, so the names in it, made from the file name, must be ASCII
    AProblems.Add( vsOutput, Format( 'The file name %s holds a letter outside ASCII, which the frame''s form file cannot',
      [ sBase ] ) )
  else if IsDeviceName( VisualizerUnitName( ASpec ) ) then
    AProblems.Add( vsOutput, Format( 'The file name %s starts with a name Windows keeps for a device', [ sBase ] ) )
  else
  begin
    // The names made from the file name must not shadow the template's own either
    var saMade      : TArray<string> := [ VisualizerUnitName( ASpec ) ];
    if GeneratesFrame( ASpec ) then
      saMade        := saMade + [ FrameUnitName( ASpec ), FrameClassName( ASpec ), FrameObjectName( ASpec ),
        ViewerWindowClassName( ASpec ), NotifierClassName( ASpec ) ];
    for var sMade in saMade do
      if IsTemplateName( sMade ) then
      begin
        AProblems.Add( vsOutput, Format( 'The file name %s makes the name %s, which the generated code uses itself',
          [ sBase, sMade ] ) );
        Break;
      end;
  end;

end;

/// <summary>Adds the problems of the package asked for on the Output page.</summary>
/// <param name="ASpec">The spec, which asks for a package.</param>
/// <param name="AProblems">The list.</param>
procedure AddPackageProblems( const ASpec: TDebugVisualizerSpec; var AProblems: TProblemList );
begin

  var sPackage      := Trim( ASpec.PackageName );
  if sPackage = '' then
    AProblems.Add( vsOutput, 'Give the package name' )
  else if not IsPascalIdentifier( sPackage, True ) then
    AProblems.Add( vsOutput, Format( 'The package name %s is not a Delphi identifier', [ sPackage ] ) )
  else if IsDeviceName( sPackage ) then
    AProblems.Add( vsOutput, Format( 'The package name %s is a name Windows keeps for a device', [ sPackage ] ) )
  else if MatchText( sPackage, cRequiredPackages ) or IsTemplateName( sPackage ) then
    AProblems.Add( vsOutput, Format( 'The package name %s is a package or unit the generated package uses', [ sPackage ] ) )
  else if ( Trim( ASpec.BaseName ) <> '' ) and ( SameText( sPackage, VisualizerUnitName( ASpec ) ) or
    ( GeneratesFrame( ASpec ) and SameText( sPackage, FrameUnitName( ASpec ) ) ) ) then
    AProblems.Add( vsOutput, Format( 'The package name %s is also a unit''s name', [ sPackage ] ) );
  AProblems.CheckText( vsOutput, 'package description', ASpec.PackageDescription, False );
  if ASpec.PackageDescription.Contains( '}' ) then
    AProblems.Add( vsOutput, 'The package description holds a }, which would end its {$DESCRIPTION} directive' );
  if Length( ASpec.PackageDescription ) > cMaxPackageDescription then
    AProblems.Add( vsOutput, Format( 'The package description is longer than %d characters', [ cMaxPackageDescription ] ) );

end;

function DebugVisualizerProblems( const ASpec: TDebugVisualizerSpec ): TArray<TVisualizerProblem>;
begin

  var rProblems     := Default( TProblemList );
  AddDetailsProblems( ASpec, rProblems );
  AddClassProblems( ASpec, rProblems );
  AddViewerProblems( ASpec, rProblems );
  AddOutputProblems( ASpec, rProblems );
  if ASpec.CreatePackage then AddPackageProblems( ASpec, rProblems );
  Result            := rProblems.Items;

end;

function DebugVisualizerPageProblems( const ASpec: TDebugVisualizerSpec; const ASection: TVisualizerSection ):
  TArray<TVisualizerProblem>;
begin

  Result            := [ ];
  for var rProblem in DebugVisualizerProblems( ASpec ) do
    if rProblem.Section = ASection then Result := Result + [ rProblem ];

end;

function PackageProjectProblem( const AFolder, APackageName: string ): string;
begin

  Result            := '';
  var sPackage      := TPath.Combine( Trim( AFolder ), Trim( APackageName ) );
  if TFile.Exists( sPackage + '.dpk' ) then Exit;
  for var sExt in [ '.dproj', '.dpr' ] do
    if TFile.Exists( sPackage + sExt ) then
      Exit( Format( '%s%s is there already, without a package source, so it belongs to another project.  Give the ' +
        'package another name, or choose another folder.', [ sPackage, sExt ] ) );

end;

function KeptPackageProject( const AFolder, APackageName: string ): string;
begin

  var sPackage      := TPath.Combine( Trim( AFolder ), Trim( APackageName ) );
  Result            := sPackage + '.dproj';
  if not ( TFile.Exists( sPackage + '.dpk' ) and TFile.Exists( Result ) ) then Result := '';

end;

/// <summary>Replaces each <c>{{Token}}</c> in a template, in one pass from left to right: a value put in is never
/// scanned again, so a text the user typed that holds <c>{{UnitName}}</c> stays as typed.</summary>
/// <param name="ATemplate">The template.</param>
/// <param name="AValues">The tokens' values, keyed by name without the braces; the case counts.</param>
/// <returns>The text, CRLF line breaks.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The template holds a token with no value, or opens one it
/// never closes: a defect in the templates.</exception>
function ExpandTemplate( const ATemplate: string; const AValues: TDictionary<string, string> ): string;
begin

  var oBuilder      := TStringBuilder.Create;
  try
    var iFrom       := 1;
    while iFrom <= Length( ATemplate ) do
    begin
      var iOpen     := PosEx( cTokenOpen, ATemplate, iFrom );
      if iOpen = 0 then
      begin
        oBuilder.Append( Copy( ATemplate, iFrom, MaxInt ) );
        Break;
      end;
      oBuilder.Append( Copy( ATemplate, iFrom, iOpen - iFrom ) );
      var iName     := iOpen + Length( cTokenOpen );
      var iClose    := PosEx( cTokenClose, ATemplate, iName );
      if iClose = 0 then raise EArgumentException.Create( 'A template opens a token it never closes' );
      var sToken    := Copy( ATemplate, iName, iClose - iName );
      var sValue    : string;
      if not AValues.TryGetValue( sToken, sValue ) then
        raise EArgumentException.CreateFmt( 'A template holds the token %s, which has no value', [ sToken ] );
      oBuilder.Append( sValue );
      iFrom         := iClose + Length( cTokenClose );
    end;
    Result          := AdjustLineBreaks( oBuilder.ToString, tlbsCRLF );
  finally
    oBuilder.Free;
  end;

end;

/// <summary>Code typed in the wizard, indented two spaces as a routine's body; trailing blank lines dropped.
/// </summary>
/// <param name="ACode">The code.</param>
/// <param name="ADefault">The body used when the code is blank.</param>
/// <returns>The body, without a final line break.</returns>
function RoutineBody( const ACode, ADefault: string ): string;
begin

  var sCode         := ACode;
  if Trim( sCode ) = '' then sCode := ADefault;
  var saLines       := SplitLines( TrimRight( sCode ) );
  for var iI := 0 to High( saLines ) do
    if Trim( saLines[ iI ] ) = '' then
      saLines[ iI ] := ''
    else
      saLines[ iI ] := '  ' + saLines[ iI ];
  Result            := string.Join( sLineBreak, saLines );

end;

/// <summary>The supported types as the constant array's elements.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The elements, comma-separated, one per line after the first.</returns>
function TypeElements( const ASpec: TDebugVisualizerSpec ): string;
begin

  var saElements    : TArray<string> := [ ];
  for var sType in ASpec.TypeNames do
    saElements      := saElements + [ PascalStringExpression( Trim( sType ) ) ];
  Result            := string.Join( ',' + sLineBreak + '    ', saElements );

end;

/// <summary>Whether each supported type is an open generic type, as the constant array's elements.</summary>
/// <param name="ASpec">The spec.</param>
/// <returns>The elements, comma-separated, a few per line.</returns>
function GenericElements( const ASpec: TDebugVisualizerSpec ): string;
begin

  Result            := '';
  for var iI := 0 to High( ASpec.TypeNames ) do
  begin
    if iI > 0 then
      if iI mod cGenericsPerLine = 0 then
        Result      := Result + ',' + sLineBreak + '    '
      else
        Result      := Result + ', ';
    Result          := Result + BoolToStr( IsOpenGenericType( ASpec.TypeNames[ iI ] ), True );
  end;

end;

/// <summary>The visualizer's name as put in a template's comments: one line ( <see cref="DebugVisualizerProblems"/>
/// refuses a line break in it ), trimmed, with the characters XML documentation keeps for itself escaped.</summary>
/// <param name="AText">The text.</param>
/// <returns>The text.</returns>
function CommentText( const AText: string ): string;
begin

  Result            := Trim( AText ).Replace( '&', '&amp;' ).Replace( '<', '&lt;' ).Replace( '>', '&gt;' );

end;

/// <summary>Fills the visualizer unit.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AValues">The shared values; the unit's own are added.</param>
/// <returns>The unit's text.</returns>
function VisualizerUnitText( const ASpec: TDebugVisualizerSpec; const AValues: TDictionary<string, string> ): string;
begin

  var saInterfaces  : TArray<string> := [ ];
  var sConstants    := '';
  var sDeclarations := '';
  var sBodies       := '';
  if KindReplaces( ASpec.Kind ) then
  begin
    saInterfaces    := saInterfaces + [ 'IOTADebuggerVisualizerValueReplacer' ];
    sDeclarations   := sDeclarations + cReplacerDeclaration + sLineBreak;
    sBodies         := sBodies + sLineBreak + ExpandTemplate( cReplacerBody, AValues ) + sLineBreak;
  end;
  if KindViews( ASpec.Kind ) then
  begin
    saInterfaces    := saInterfaces + [ 'IOTADebuggerVisualizerExternalViewer' ];
    sConstants      := ExpandTemplate( cViewerConstants, AValues ) + sLineBreak;
    sDeclarations   := sDeclarations + cViewerDeclaration + sLineBreak;
    sBodies         := sBodies + sLineBreak + ExpandTemplate( cViewerBody, AValues ) + sLineBreak;
  end;

  // On a line of their own, so the class line stays short
  AValues.AddOrSetValue( 'KindInterfaces', ',' + sLineBreak + '    ' + string.Join( ', ', saInterfaces ) );
  AValues.AddOrSetValue( 'KindConstants', sConstants );
  AValues.AddOrSetValue( 'KindDeclarations', sDeclarations );
  AValues.AddOrSetValue( 'KindBodies', sBodies );
  if GeneratesFrame( ASpec ) then
  begin
    AValues.AddOrSetValue( 'ViewerUses', ',' + sLineBreak + '  ' + FrameUnitName( ASpec ) );
    AValues.AddOrSetValue( 'Unregister', cUnregisterWithViewers );
  end
  else
  begin
    AValues.AddOrSetValue( 'ViewerUses', '' );
    AValues.AddOrSetValue( 'Unregister', cUnregisterPlain );
  end;
  Result            := ExpandTemplate( cVisualizerUnit, AValues ) + sLineBreak;

end;

/// <summary>Fills the viewer frame's unit.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AValues">The shared values; the frame's own are added.</param>
/// <returns>The unit's text.</returns>
function FrameUnitText( const ASpec: TDebugVisualizerSpec; const AValues: TDictionary<string, string> ): string;
begin

  if ASpec.FrameEvaluates then
  begin
    AValues.AddOrSetValue( 'EvaluateComment', sLineBreak + cEvaluateComment );
    AValues.AddOrSetValue( 'EvaluateUses', ' System.Diagnostics,' );
    AValues.AddOrSetValue( 'EvaluateDeclaration', cEvaluateDeclaration + sLineBreak );
    AValues.AddOrSetValue( 'EvaluateTypes', sLineBreak + ExpandTemplate( cEvaluateTypes, AValues ) + sLineBreak );
    AValues.AddOrSetValue( 'EvaluateBody', sLineBreak + ExpandTemplate( cEvaluateBody, AValues ) + sLineBreak );
  end
  else
  begin
    AValues.AddOrSetValue( 'EvaluateComment', '' );
    AValues.AddOrSetValue( 'EvaluateUses', '' );
    AValues.AddOrSetValue( 'EvaluateDeclaration', '' );
    AValues.AddOrSetValue( 'EvaluateTypes', '' );
    AValues.AddOrSetValue( 'EvaluateBody', '' );
  end;
  Result            := ExpandTemplate( cFrameUnit, AValues ) + sLineBreak;

end;

/// <summary>Fills the package.</summary>
/// <param name="ASpec">The spec.</param>
/// <param name="AValues">The shared values; the package's own are added.</param>
/// <returns>The package's text.</returns>
function PackageText( const ASpec: TDebugVisualizerSpec; const AValues: TDictionary<string, string> ): string;
begin

  // The IDE's package first ( ToolsAPI ), then the libraries the units use: vcl only for the frame
  var saRequires    : TArray<string> := [ 'designide' ];
  var sContains     := Format( '%0:s in ''%0:s.pas''', [ VisualizerUnitName( ASpec ) ] );
  if GeneratesFrame( ASpec ) then
  begin
    saRequires      := saRequires + [ 'vcl' ];
    sContains       := sContains + Format( ',' + sLineBreak + '  %0:s in ''%0:s.pas'' {%1:s: TFrame}',
      [ FrameUnitName( ASpec ), FrameObjectName( ASpec ) ] );
  end;
  saRequires        := saRequires + [ 'rtl' ];
  AValues.AddOrSetValue( 'Requires', string.Join( ',' + sLineBreak + '  ', saRequires ) );
  AValues.AddOrSetValue( 'Contains', sContains );
  AValues.AddOrSetValue( 'PackageName', Trim( ASpec.PackageName ) );
  AValues.AddOrSetValue( 'PackageDescription', QuotedStr( Trim( ASpec.PackageDescription ) ) );
  Result            := ExpandTemplate( cPackage, AValues ) + sLineBreak;

end;

/// <summary>One generated file.</summary>
/// <param name="AFileName">Its name.</param>
/// <param name="AText">Its text.</param>
/// <param name="AWithBom">Whether it is written with a BOM.</param>
/// <returns>The file.</returns>
function MakeVisualizerFile( const AFileName, AText: string; const AWithBom: Boolean ): TVisualizerFile;
begin

  Result.FileName   := AFileName;
  Result.Text       := AText;
  Result.WithBom    := AWithBom;

end;

function GenerateDebugVisualizer( const ASpec: TDebugVisualizerSpec ): TArray<TVisualizerFile>;
begin

  var raProblems    := DebugVisualizerProblems( ASpec );
  if Length( raProblems ) > 0 then
  begin
    var saTexts     : TArray<string> := [ ];
    for var rProblem in raProblems do
      saTexts       := saTexts + [ rProblem.Text ];
    raise EDebugVisualizerError.Create( 'The visualizer cannot be made: ' + string.Join( '; ', saTexts ) );
  end;

  var oValues       := TDictionary<string, string>.Create;
  try
    oValues.Add( 'UnitName', VisualizerUnitName( ASpec ) );
    oValues.Add( 'ViewerUnit', FrameUnitName( ASpec ) );
    oValues.Add( 'VisualizerClass', Trim( ASpec.VisualizerClassName ) );
    oValues.Add( 'ViewerClass', FrameClassName( ASpec ) );
    oValues.Add( 'ViewerObject', FrameObjectName( ASpec ) );
    oValues.Add( 'WindowClass', ViewerWindowClassName( ASpec ) );
    oValues.Add( 'WindowIdentifier', PascalStringExpression( ViewerWindowIdentifier( ASpec ) ) );
    oValues.Add( 'NotifierClass', NotifierClassName( ASpec ) );
    oValues.Add( 'NameComment', CommentText( ASpec.Name ) );
    oValues.Add( 'DisplayName', PascalStringExpression( Trim( ASpec.Name ) ) );
    oValues.Add( 'Description', PascalStringExpression( TrimRight( ASpec.Description ) ) );
    oValues.Add( 'Identifier', PascalStringExpression( VisualizerIdentifier( ASpec ) ) );
    oValues.Add( 'MenuCaption', PascalStringExpression( Trim( ASpec.MenuText ) ) );
    oValues.Add( 'LastType', IntToStr( High( ASpec.TypeNames ) ) );
    oValues.Add( 'Types', TypeElements( ASpec ) );
    oValues.Add( 'Generics', GenericElements( ASpec ) );
    oValues.Add( 'IncludeDescendants', BoolToStr( ASpec.AllDescendants, True ) );
    oValues.Add( 'ReplacerBody', RoutineBody( ASpec.ReplacementCode, cDefaultReplacementCode ) );
    // A viewer without a frame has its own Show code ( DebugVisualizerProblems saw to it )
    oValues.Add( 'ShowBody', RoutineBody( ASpec.ShowCode, cDefaultShowCode ) );

    Result          := [ MakeVisualizerFile( VisualizerUnitName( ASpec ) + '.pas', VisualizerUnitText( ASpec, oValues ),
      True ) ];
    if GeneratesFrame( ASpec ) then
    begin
      Result        := Result + [ MakeVisualizerFile( FrameUnitName( ASpec ) + '.pas', FrameUnitText( ASpec, oValues ),
        True ) ];
      Result        := Result + [ MakeVisualizerFile( FrameUnitName( ASpec ) + '.dfm',
        ExpandTemplate( cFrameForm, oValues ) + sLineBreak, False ) ];
    end;
    if ASpec.CreatePackage then
      Result        := Result + [ MakeVisualizerFile( Trim( ASpec.PackageName ) + '.dpk', PackageText( ASpec, oValues ),
        True ) ];
  finally
    oValues.Free;
  end;

end;

function DefaultVisualizerFolder( const AActiveProjectFile, ADocumentsFolder: string ): string;
begin

  if Trim( AActiveProjectFile ) <> '' then
    Result          := TPath.GetDirectoryName( AActiveProjectFile )
  else
    Result          := TPath.Combine( ADocumentsFolder, 'Embarcadero\Studio\Projects' );

end;

function ExistingVisualizerFiles( const AFolder: string; const AFiles: TArray<TVisualizerFile> ): TArray<string>;
begin

  Result            := [ ];
  for var rFile in AFiles do
  begin
    var sPath       := TPath.Combine( Trim( AFolder ), rFile.FileName );
    if TFile.Exists( sPath ) then Result := Result + [ sPath ];
  end;

end;

/// <summary>A name beside a file for a temporary or backup copy, that no file has.  Its extension is the wizard's
/// own ( <c>.dvtmp</c> ), never a user's <c>.tmp</c>.</summary>
/// <param name="APath">The file.</param>
/// <param name="AKind">What the copy is, put in the name ( <c>new</c>, <c>bak</c> ).</param>
/// <returns>The copy's path.</returns>
function SpareName( const APath, AKind: string ): string;
begin

  repeat
    Result          := Format( '%s.%s-%s.dvtmp', [ APath, AKind, Copy( TGUID.NewGuid.ToString, 2, 8 ) ] );
  until not TFile.Exists( Result );

end;

/// <summary>Renames a file, replacing nothing.</summary>
/// <param name="AFrom">The file.</param>
/// <param name="ATo">Its new name.</param>
/// <exception cref="System.SysUtils.EOSError">Windows refused.</exception>
procedure RenameFileOrRaise( const AFrom, ATo: string );
begin

  if not MoveFileEx( PChar( AFrom ), PChar( ATo ), MOVEFILE_WRITE_THROUGH ) then RaiseLastOSError;

end;

/// <summary>Runs a file operation of a roll-back, again for up to a quarter of a second while another program ( a virus
/// scanner looking at a file just written ) holds the file.</summary>
/// <param name="AOperation">The operation; returns whether Windows did it.</param>
/// <returns>0, or the Windows error of the last try.</returns>
/// <remarks>Not <c>ReplaceFileAtomically</c>: that deletes the file it was to move when it fails, and here that file is
/// the user's own.</remarks>
function ErrorAfterRetries( const AOperation: TFunc<Boolean> ): Cardinal;
const
  cTries            = 10;
  cPauseMs          = 25;
begin

  for var iTry := 1 to cTries do
  begin
    if iTry > 1 then Sleep( cPauseMs );
    if AOperation( ) then Exit( ERROR_SUCCESS );
    Result          := Winapi.Windows.GetLastError;
    if ( Result <> ERROR_SHARING_VIOLATION ) and ( Result <> ERROR_ACCESS_DENIED ) then Exit;
  end;

end;

function OpenModuleNames( const APath: string ): TArray<string>;
begin

  var sExt          := TPath.GetExtension( APath );
  if SameText( sExt, '.dfm' ) then
    Result          := [ TPath.ChangeExtension( APath, '.pas' ) ]
  else if SameText( sExt, '.dpk' ) then
    Result          := [ APath, TPath.ChangeExtension( APath, '.dproj' ) ]
  else
    Result          := [ APath ];

end;

function WriteVisualizerFiles( const AFolder: string; const AFiles: TArray<TVisualizerFile>;
  const ACreateFolder: Boolean; const AOnStep: TVisualizerWriteStep ): TArray<string>;
type
  /// <summary>One file's way into place.</summary>
  TPlace            = record
    /// <summary>Where it goes.</summary>
    Path: string;
    /// <summary>The temporary it is written to first; empty until it is.</summary>
    Temporary: string;
    /// <summary>The file it replaces, kept until all are in place; empty when it replaces none.</summary>
    Backup: string;
    /// <summary>Whether it is in place.</summary>
    Placed: Boolean;
  end;
var
  raPlaces          : TArray<TPlace>;
  saMadeFolders     : TArray<string>; // the ones this call made, the deepest first
  bRestored         : Boolean;

  // Puts a backup back over what was put in its place, or takes out a new file; returns what could not be done, naming
  // a backup that is kept
  function RestoreOne( const APlace: TPlace ): string;
  begin

    Result          := '';
    var sPath       := APlace.Path;
    var sBackup     := APlace.Backup;
    if ( sBackup <> '' ) and TFile.Exists( sBackup ) then
    begin
      var iError    := ErrorAfterRetries(
        function: Boolean
        begin
          Result    := MoveFileEx( PChar( sBackup ), PChar( sPath ), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH );
        end );
      if iError <> ERROR_SUCCESS then
        Result      := Format( '%s (your file is kept as %s: %s)', [ sPath, sBackup, SysErrorMessage( iError ) ] );
    end
    else if APlace.Placed then
    begin
      var iError    := ErrorAfterRetries(
        function: Boolean
        begin
          Result    := Winapi.Windows.DeleteFile( PChar( sPath ) );
        end );
      if iError <> ERROR_SUCCESS then
        Result      := Format( '%s (the new file is still there: %s)', [ sPath, SysErrorMessage( iError ) ] );
    end;

  end;

  // Takes out the folders this call made, each only when it is empty; returns the one that could not be, or nothing
  function TakeOutFolders: string;
  begin

    Result          := '';
    for var sMade in saMadeFolders do
    begin
      var sFolder   := sMade;
      var iError    := ErrorAfterRetries(
        function: Boolean
        begin
          Result    := RemoveDirectory( PChar( sFolder ) );
        end );
      // One above it holds it.  One that is gone already needs nothing
      if ( iError <> ERROR_SUCCESS ) and ( iError <> ERROR_FILE_NOT_FOUND ) and ( iError <> ERROR_PATH_NOT_FOUND ) then
        Exit( Format( '%s (the new folder is still there: %s)', [ sFolder, SysErrorMessage( iError ) ] ) );
    end;

  end;

  // Makes the folder with every missing one above it, noting each that it made
  procedure MakeFolder( const APath: string );
  begin

    var saMissing   : TArray<string> := [ ];
    var sMissing    := ExcludeTrailingPathDelimiter( TPath.GetFullPath( APath ) );
    while not TDirectory.Exists( sMissing ) do
    begin
      saMissing     := saMissing + [ sMissing ];
      var sAbove    := ExtractFileDir( sMissing );
      if ( sAbove = '' ) or ( sAbove = sMissing ) then Break;
      sMissing      := sAbove;
    end;
    for var iI := High( saMissing ) downto 0 do
      if CreateDirectory( PChar( saMissing[ iI ] ), nil ) then
        saMadeFolders := [ saMissing[ iI ] ] + saMadeFolders
      else
      begin
        var iError  := Winapi.Windows.GetLastError;
        // Made by another program meanwhile: not this call's to take out.  A file of that name is no folder
        if ( iError = ERROR_ALREADY_EXISTS ) and TDirectory.Exists( saMissing[ iI ] ) then Continue;
        var sReason := Format( 'The folder %s could not be made: %s', [ APath, SysErrorMessage( iError ) ] );
        var sLeft   := TakeOutFolders;
        if sLeft <> '' then sReason := Format( '%s  This could not be put back: %s.', [ sReason, sLeft ] );
        raise EDebugVisualizerError.Create( sReason );
      end;

  end;

  // Takes out what was put in place and puts the backups back; returns what could not be put back
  function Restore: TArray<string>;
  begin

    bRestored       := True;
    Result          := [ ];
    for var iI := High( raPlaces ) downto 0 do
    begin
      var sLost     := RestoreOne( raPlaces[ iI ] );
      if sLost <> '' then Result := Result + [ sLost ];
    end;
    // A temporary left behind is only clutter, beside a set that is already restored
    for var rPlace in raPlaces do
      if ( rPlace.Temporary <> '' ) and TFile.Exists( rPlace.Temporary ) then
        Winapi.Windows.DeleteFile( PChar( rPlace.Temporary ) );
    // A file named above keeps its folder, so the folder is not named as well
    var sLeft       := TakeOutFolders;
    if ( sLeft <> '' ) and ( Length( Result ) = 0 ) then Result := [ sLeft ];

  end;

  // What went wrong, then what could not be put back
  function WithLost( const AReason: string; const ALost: TArray<string> ): string;
  begin

    Result          := Format( '%s.  These could not be put back: %s.', [ TrimRight( AReason ).TrimRight( [ '.' ] ),
      string.Join( ', ', ALost ) ] );

  end;

  procedure Fail( const APath, AReason: string );
  begin

    var saLost      := Restore;
    var sMessage    := Format( '%s could not be written: %s', [ APath, TrimRight( AReason ).TrimRight( [ '.' ] ) ] );
    if Length( saLost ) = 0 then
      sMessage      := sMessage + '.  Nothing was changed.'
    else
      sMessage      := WithLost( sMessage, saLost );
    raise EDebugVisualizerError.Create( sMessage );

  end;

  // Checks every path before anything is made or written
  procedure PlanPlaces( const AInFolder: string );
  begin

    raPlaces        := [ ];
    for var rFile in AFiles do
    begin
      var rPlace    : TPlace;
      rPlace.Path   := TPath.Combine( AInFolder, rFile.FileName );
      rPlace.Temporary := '';
      rPlace.Backup := '';
      rPlace.Placed := False;
      // The temporary and backup copies' names are the longest: each must open without the long-path prefix
      if Length( rPlace.Path ) + cSpareSuffixLength > cMaxPathLength then
        raise EDebugVisualizerError.CreateFmt( '%s is too long: with its temporary copy''s name it passes the %d ' +
          'characters Windows allows a path.  Choose a shorter folder.  Nothing was changed.',
          [ rPlace.Path, cMaxPathLength ] );
      // Replacing a read-only file would go round its protection
      var iAttributes := GetFileAttributes( PChar( rPlace.Path ) );
      if ( iAttributes <> INVALID_FILE_ATTRIBUTES ) and ( iAttributes and FILE_ATTRIBUTE_READONLY <> 0 ) then
        raise EDebugVisualizerError.CreateFmt( '%s is read-only.  Nothing was changed.', [ rPlace.Path ] );
      raPlaces      := raPlaces + [ rPlace ];
    end;

  end;

  // Writes every file to a temporary: a full disk or a refused folder changes nothing
  procedure WriteTemporaries;
  begin

    for var iI := 0 to High( AFiles ) do
    begin
      var naBytes   := TEncoding.UTF8.GetBytes( AFiles[ iI ].Text );
      if AFiles[ iI ].WithBom then naBytes := TEncoding.UTF8.GetPreamble + naBytes;
      raPlaces[ iI ].Temporary := SpareName( raPlaces[ iI ].Path, 'new' );
      try
        TFile.WriteAllBytes( raPlaces[ iI ].Temporary, naBytes );
      except
        // The folder or disk: refused, full or gone
        on E: EInOutError do Fail( raPlaces[ iI ].Path, E.Message );
        on E: EStreamError do Fail( raPlaces[ iI ].Path, E.Message );
        on E: EOSError do Fail( raPlaces[ iI ].Path, E.Message );
      end;
      if Assigned( AOnStep ) then AOnStep( raPlaces[ iI ].Temporary );
    end;

  end;

  // Puts each file in place, a replaced one kept as a backup until all are
  procedure PutInPlace;
  begin

    for var iI := 0 to High( raPlaces ) do
    begin
      try
        if TFile.Exists( raPlaces[ iI ].Path ) then
        begin
          raPlaces[ iI ].Backup := SpareName( raPlaces[ iI ].Path, 'bak' );
          RenameFileOrRaise( raPlaces[ iI ].Path, raPlaces[ iI ].Backup );
        end;
        RenameFileOrRaise( raPlaces[ iI ].Temporary, raPlaces[ iI ].Path );
        raPlaces[ iI ].Placed := True;
      except
        // Locked by another program, or the folder refused
        on E: EOSError do Fail( raPlaces[ iI ].Path, E.Message );
      end;
      if Assigned( AOnStep ) then AOnStep( raPlaces[ iI ].Path );
    end;

  end;

begin

  var sFolder       := Trim( AFolder );
  PlanPlaces( sFolder );

  saMadeFolders     := [ ];
  if not TDirectory.Exists( sFolder ) then
  begin
    if not ACreateFolder then
      raise EDebugVisualizerError.CreateFmt( 'The folder %s does not exist', [ sFolder ] );
    MakeFolder( sFolder );
  end;

  bRestored         := False;
  try
    WriteTemporaries;
    PutInPlace;
  except
    // Any other failure ( a path routine's, say ) is put right too, and goes on as it was raised, unless the user has to
    // be told where a file of theirs is
    on E: Exception do
    begin
      if not bRestored then
      begin
        var saLost  := Restore;
        if Length( saLost ) > 0 then raise EDebugVisualizerError.Create( WithLost( E.Message, saLost ) );
      end;
      raise;
    end;
  end;

  Result            := [ ];
  for var rPlace in raPlaces do
    if ( rPlace.Backup <> '' ) and not Winapi.Windows.DeleteFile( PChar( rPlace.Backup ) ) then
      Result        := Result + [ rPlace.Backup ];

end;

end.
