unit StartParameterClasses;

/// <summary>
/// Defines the data model for the Start Parameter Manager: an XML-backed list of named parameters,
/// macros and includes resolved on demand for the currently active project. Supports built-in macros,
/// environment-variable fallback, conditional include/macro/param tags and recursive include files.
/// </summary>

{
Project.dproj
  Project.params
  Project.params.local

Predefined Macros:
  $(ParamFileName)      Full Filename of the *.params file
  $(ParamFilePath)      Directory of the *.params file
  $(Year)               Current year
  $(Month)              Current month
  $(Day)                Current day
  $(MonthShortName)     Short name (3 characters) of the current month (local settings)
  $(MonthName)          Full name of the current month (local settings)
  $(LastMonthShortName) Short name (3 characters) of the last month (local settings)
  $(LastMonthName)      Full name of the last month (local settings)
  $(LastYear)           Last year

  $(ParamFileName)      => projectpath\project.param
  $(ParamFilePath)      => projectpath\
  $(Year)               => 2011
  $(Month)              => 12
  $(Day)                => 19
  $(MonthShortName)     => Dec
  $(MonthName)          => December
  $(LastMonthShortName) => Nov
  $(LastMonthName)      => November
  $(LastYear)           => 2010

Project.params/.local:
<?xml version="1.0" encoding="utf-8"?>
<StartParameters>
  <Include File="$(ParamFilePath)\..\..\GlobalParams.params" Force="true"/>
  <Macro Name="DB">MeineDB</Macro>
  <Macro Name="PASSWORD" FromFile="C:\Somewhere\Password.txt" Line="4" RegEx="&quot;[A-Z]*&quot;"/>

  <Param Name="My Param">-x -y -z</Param>
  <Param Name="User@MeineDB">-a $(DB) -u USER -p $(PASSWORD)</Param>

  <Include File="$(ParamFileName).local" />
</StartParameters>

Include, Macro and Param can have a "Condition" attribute:
  <Macro Name="DB" Condition=" exists('$(ParamFileName).local') and true ">value</Macro>
  <Macro Name="DB" Condition=" '$(DB)' == '' ">value</Macro>
Available condition functions:
  Exists('filename')   returns true if the file exists

Include-Tag attributes:
  File:        File that should be included
  [Force]:     true : Shows an error message if the file doesn't exist.
               false: Ignore missing files
  [Condition]: Include the file only if the condition evaluates to true

  <Include File="$(ParamFileName).local" />

Macro-Tag attributes (value):
  Name:        Name of the macro that is used in $(name)
  [Condition]: Set macro only if the condition evaluates to true

  <Macro Name="MacroName" Condition=" '$(MacroName)' == '' ">Default</Macro>

Macro-Tag attributes (load from file):
  Name:        Name of the macro that is used in $(name)
  FromFile:    File that contains or is the macro value
  [Line]:      Line number of the line that should be the macro value (1..LineCount).
               A line number less than 1 means the whole file is the value
  [RegEx]:     Regular expression that is applied to the content of the file or line.
  [Condition]: Set macro only if the condition evaluates to true

  <Macro Name="PASSWORD" FromFile="$(ParamFilePath)\Passwords.txt" Line="4" RegEx="&quot;[A-Z]*&quot;"/>
}

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, Xml.XMLDoc, Xml.XMLIntf;

type
  /// <summary>Exception class raised by the Start Parameter loader/parser.</summary>
  EStartParameterError = class( Exception );
  /// <summary>The choice was saved in the .params.local file, but the .params file could not be given its Include.</summary>
  EStartParameterIncludeError = class( EStartParameterError );

  /// <summary>Includes nest too deeply.  It ends the whole load, unlike any other problem of an included file: two Includes
  /// in each of thirty files would otherwise be a thousand million loads.</summary>
  EStartParameterDepthError = class( EStartParameterError );

  TStartParamList = class;

  /// <summary>What the disk says about a file.</summary>
  TFileSnapshotState = (
    /// <summary>There is no such file.</summary>
    fssMissing,
    /// <summary>The file is there; its time and size are known.</summary>
    fssPresent,
    /// <summary>The disk could not say ( no access, or a network share that does not answer ).</summary>
    fssUnreachable );

  /// <summary>A file's state on disk at one moment, to tell whether it has changed since.</summary>
  TFileSnapshot = record
    /// <summary>Whether the file was there.</summary>
    State: TFileSnapshotState;
    /// <summary>Its last write time, as Windows stores it ( UTC ); 0 unless present.</summary>
    Time: Int64;
    /// <summary>Its size in bytes; 0 unless present.</summary>
    Size: Int64;
    /// <summary>Asks the disk about a file.</summary>
    /// <param name="AFileName">The file.</param>
    /// <returns>Its state now.</returns>
    class function Take( const AFileName: string ): TFileSnapshot; static;
    /// <summary>Compares two snapshots of the same file.</summary>
    /// <param name="AOther">The other snapshot.</param>
    /// <returns>True when state, time and size are equal.</returns>
    function SameAs( const AOther: TFileSnapshot ): Boolean;
  end;

  /// <summary>Abstract base class for Include, Macro and Param items in a TStartParamList.</summary>
  TStartParamBase = class( TObject )
  private
    /// <summary>Owning parameter list (also gives access to FileName/macros).</summary>
    FOwner: TStartParamList;
    /// <summary>Backing XML node (when loaded from / saved to disk).</summary>
    FNode: IXMLNode;
    /// <summary>Optional condition expression that must evaluate to True for the item to apply.</summary>
    FCondition: string;
    /// <summary>Condition result since the last <c>Reload</c> (-1 means not yet evaluated).  Kept between reloads
    /// because macros whose conditions use each other would otherwise be evaluated over and over.</summary>
    FConditionEvalValue: Integer;
    /// <summary>Why the last evaluation of Condition failed; empty when it did not.</summary>
    FConditionProblem: string;
    /// <summary>True for an entry whose element holds more than was read of it: it has no name, or attributes or text its
    /// kind has no place for.  A save leaves the element as it was found, until a property is changed.</summary>
    FKeepAsFound: Boolean;
    /// <summary>Setter for Condition; resets the cached result and marks the list modified.</summary>
    /// <param name="AValue">The new condition expression.</param>
    procedure SetCondition( const AValue: string );
  protected
    /// <summary>Marks the owning list as modified (and invalidates condition caches).</summary>
    procedure MarkModified;
    /// <summary>What the entry is, for a message about it.</summary>
    /// <returns>Its kind and its name or file, such as <c>Param "Debug"</c>.</returns>
    function Description: string; virtual; abstract;
  public
    /// <summary>Creates an item belonging to AOwner.</summary>
    /// <param name="AOwner">The list the item belongs to.</param>
    constructor Create( AOwner: TStartParamList );
    /// <summary>Removes the item from its owner and deletes its XML node.</summary>
    destructor Destroy; override;

    /// <summary>Synonym for Free, used to remove the item.</summary>
    procedure Delete;
    /// <summary>Restores common state (FNode, Condition) from an XML node; subclasses extend.</summary>
    /// <param name="ANode">The XML element to read; kept as the item's backing node.</param>
    /// <param name="AErrors">Receives a message for each invalid or missing attribute.</param>
    procedure LoadFromXml( ANode: IXMLNode; AErrors: TStrings ); virtual;
    /// <summary>Persists common state (Condition) into an XML node; subclasses extend.</summary>
    /// <param name="ANode">The XML element to write; kept as the item's backing node.</param>
    procedure SaveToXml( ANode: IXmlNode ); virtual;

    /// <summary>Evaluates Condition (resolving macros first); empty Condition is treated as True.</summary>
    /// <returns>True when the condition holds or is empty; the result is kept until the next <c>Reload</c>.  False also when
    /// it cannot be evaluated: <c>ConditionProblem</c> then says why, and only this entry is lost.</returns>
    function EvalCondition: Boolean;

    /// <summary>Optional condition expression that must evaluate to True for the item to apply.</summary>
    property Condition: string read FCondition write SetCondition;
    /// <summary>Why <c>EvalCondition</c> could not evaluate Condition; empty when it could, or was not called yet.</summary>
    property ConditionProblem: string read FConditionProblem;

    /// <summary>Owning parameter list.</summary>
    property Owner: TStartParamList read FOwner;
  end;

  /// <summary>"Include" item that links to another .params file whose contents are merged in.</summary>
  TStartParamInclude = class( TStartParamBase )
  private
    /// <summary>Raw (possibly macro-bearing) include file name.</summary>
    FFileName: string;
    /// <summary>Owned parameter list loaded from the include file.</summary>
    FStartParamList: TStartParamList;
    /// <summary>If True, missing include files raise an error; otherwise they are silently skipped.</summary>
    FForce: Boolean;
    /// <summary>True when the file had a problem at load ( a forced one was missing, or it could not be read ) but the
    /// Condition did not hold, so nothing was reported: it is reported once the Condition holds.</summary>
    FProblemUnreported: Boolean;
    /// <summary>Returns the include file name with macros and relative paths resolved.</summary>
    /// <returns>The include file name, macros expanded and made absolute relative to the owning .params file.</returns>
    function GetResolvedFileName: string;
    /// <summary>Setter for FileName; marks the list modified on change.</summary>
    /// <param name="AValue">The new include file name.</param>
    procedure SetFileName( const AValue: string );
    /// <summary>Setter for Force; marks the list modified on change.</summary>
    /// <param name="AValue">The new Force flag.</param>
    procedure SetForce( const AValue: Boolean );
  protected
    /// <summary>What the entry is, for a message about it.</summary>
    /// <returns><c>Include</c> and the file as it is written.</returns>
    function Description: string; override;
  public
    /// <summary>Creates an Include item and its owned child TStartParamList.</summary>
    /// <param name="AOwner">The list the item belongs to.</param>
    constructor Create( AOwner: TStartParamList );
    /// <summary>Frees the owned child TStartParamList.</summary>
    destructor Destroy; override;
    /// <summary>Restores File, Force and Condition attributes from XML.</summary>
    /// <param name="ANode">The &lt;Include&gt; XML element to read.</param>
    /// <param name="AErrors">Receives a message when the File attribute is missing or unexpected attributes are present.</param>
    procedure LoadFromXml( ANode: IXMLNode; AErrors: TStrings ); override;
    /// <summary>Persists File, Force and Condition attributes to XML.</summary>
    /// <param name="ANode">The &lt;Include&gt; XML element to write.</param>
    procedure SaveToXml( ANode: IxmlNode ); override;

    /// <summary>If True, missing include files raise an error.</summary>
    property Force: Boolean read FForce write SetForce;
    /// <summary>Raw (possibly macro-bearing) include file name.</summary>
    property FileName: string read FFileName write SetFileName;
    /// <summary>Include file name with macros and relative paths resolved.</summary>
    property ResolvedFileName: string read GetResolvedFileName;

    /// <summary>Owned parameter list loaded from the include file.</summary>
    property StartParamList: TStartParamList read FStartParamList;
  end;

  /// <summary>Distinguishes value-defined macros from file-defined macros.</summary>
  TStartParamMacroKind = ( mkValue, mkFile );

  /// <summary>"Macro" item providing a name/value pair (or a name backed by a file's contents).</summary>
  TStartParamMacro = class( TStartParamBase )
  private
    /// <summary>Source file name (mkFile) or empty (mkValue).</summary>
    FFileName: string;
    /// <summary>Macro name (used as $(Name) elsewhere).</summary>
    FName: string;
    /// <summary>Optional regular expression filter applied to file contents (mkFile).</summary>
    FRegEx: string;
    /// <summary>Macro kind: value or file-backed.</summary>
    FKind: TStartParamMacroKind;
    /// <summary>Literal value (mkValue).</summary>
    FValue: string;
    /// <summary>1-based line index inside the source file (mkFile); 0 means whole file.</summary>
    FLine: string;
    /// <summary>Computes the macro's resolved value (recursively resolving nested macros).</summary>
    /// <returns>
    /// The literal value with macros expanded (mkValue), or the file contents, line or regular-expression match (mkFile); empty when the file is missing,
    /// the line is beyond the end or the expression does not match.
    /// </returns>
    function GetResolvedValue: string;
    /// <summary>Setter for FileName; marks the list modified on change.</summary>
    /// <param name="AValue">The new source file name.</param>
    procedure SetFileName( const AValue: string );
    /// <summary>Setter for Kind; marks the list modified on change.</summary>
    /// <param name="AValue">The new macro kind.</param>
    procedure SetKind( const AValue: TStartParamMacroKind );
    /// <summary>Setter for Line; marks the list modified on change.</summary>
    /// <param name="AValue">The new line number text (may contain macros).</param>
    procedure SetLine( const AValue: string );
    /// <summary>Setter for RegEx; marks the list modified on change.</summary>
    /// <param name="AValue">The new regular expression (may contain macros).</param>
    procedure SetRegEx( const AValue: string );
    /// <summary>Setter for Value; marks the list modified on change.</summary>
    /// <param name="AValue">The new literal value.</param>
    procedure SetValue( const AValue: string );
    /// <summary>Setter for Name; marks the list modified on change.</summary>
    /// <param name="AValue">The new macro name.</param>
    procedure SetName( const AValue: string );
    /// <summary>Returns the macro's source file name with macros and relative paths resolved.</summary>
    /// <returns>The source file name, macros expanded and made absolute relative to the owning .params file.</returns>
    function GetResolvedFileName: string;
  protected
    /// <summary>What the entry is, for a message about it.</summary>
    /// <returns><c>Macro</c> and its name.</returns>
    function Description: string; override;
  public
    /// <summary>Restores Name, Value, FromFile, Line, RegEx and Condition attributes from XML.</summary>
    /// <param name="ANode">The &lt;Macro&gt; XML element to read.</param>
    /// <param name="AErrors">Receives a message when the name is missing or the attributes are invalid.</param>
    procedure LoadFromXml( ANode: IXMLNode; AErrors: TStrings ); override;
    /// <summary>Persists Name, Value, FromFile, Line, RegEx and Condition attributes to XML.</summary>
    /// <param name="ANode">The &lt;Macro&gt; XML element to write.</param>
    procedure SaveToXml( ANode: IxmlNode ); override;

    /// <summary>Macro kind: value or file-backed.</summary>
    property Kind: TStartParamMacroKind read FKind write SetKind;
    /// <summary>Macro name (used as $(Name) elsewhere).</summary>
    property Name: string read FName write SetName;

    // mkValue
    /// <summary>Literal macro value (mkValue).</summary>
    property Value: string read FValue write SetValue;

    // mkFile
    /// <summary>Source file name (mkFile).</summary>
    property FileName: string read FFileName write SetFileName;
    /// <summary>Optional regex applied to the file contents (mkFile).</summary>
    property RegEx: string read FRegEx write SetRegEx;
    /// <summary>1-based line index (mkFile); 0/empty means whole file.</summary>
    property Line: string read FLine write SetLine;

    /// <summary>Source file name with macros and relative paths resolved.</summary>
    property ResolvedFileName: string read GetResolvedFileName;
    /// <summary>Computed macro value (with nested macros resolved).</summary>
    property ResolvedValue: string read GetResolvedValue;
  end;

  /// <summary>"Param" item that contributes a named command-line parameter set.</summary>
  TStartParam = class( TStartParamBase )
  private
    /// <summary>Display name of the parameter (shown in the toolbar dropdown).</summary>
    FName: string;
    /// <summary>Raw parameter value (may contain macros).</summary>
    FValue: string;

    /// <summary>Computes the parameter value with macros resolved, afresh on every call ( nothing is cached ).</summary>
    /// <returns>The parameter value with every macro expanded as things stand now, on one line: a line break, with the
    /// indentation after it, becomes one space, and those at either end go.</returns>
    function GetResolvedValue: string;
    /// <summary>Setter for Value; marks the list modified on change.</summary>
    /// <param name="AValue">The new raw parameter value.</param>
    procedure SetValue( const AValue: string );
    /// <summary>Setter for Name; marks the list modified on change.</summary>
    /// <param name="Value">The new display name.</param>
    procedure SetName( const Value: string );
  protected
    /// <summary>What the entry is, for a message about it.</summary>
    /// <returns><c>Param</c> and its name.</returns>
    function Description: string; override;
  public
    /// <summary>Restores Name, Value and Condition attributes from XML.</summary>
    /// <param name="ANode">The &lt;Param&gt; XML element to read.</param>
    /// <param name="AErrors">Receives a message when the name is missing or the attributes are invalid.</param>
    procedure LoadFromXml( ANode: IXMLNode; AErrors: TStrings ); override;
    /// <summary>Persists Name, Value and Condition attributes to XML.</summary>
    /// <param name="ANode">The &lt;Param&gt; XML element to write.</param>
    procedure SaveToXml( ANode: IxmlNode ); override;

    /// <summary>Display name of the parameter.</summary>
    property Name: string read FName write SetName;
    /// <summary>Raw parameter value (may contain macros).</summary>
    property Value: string read FValue write SetValue;
    /// <summary>Parameter value with macros resolved at the time it is read.</summary>
    property ResolvedValue: string read GetResolvedValue;
  end;

  /// <summary>Top-level container for the items (Include, Macro, Param) of a .params file.</summary>
  TStartParamList = class( TObject )
  private
    /// <summary>Parent Include item (nil for the root list).</summary>
    FParent: TStartParamInclude;
    /// <summary>Backing XML document.</summary>
    FXmlDoc: IXMLDocument;
    /// <summary>Owned items (TStartParamInclude, TStartParamMacro, TStartParam).</summary>
    FItems: TObjectList;
    /// <summary>True after a structural or value change requires a save.</summary>
    FModified: Boolean;
    /// <summary>Persisted name of the active parameter (root list only).</summary>
    FActiveParamName: string;
    /// <summary>The .params file this list stands for, whether or not it exists or could be read.</summary>
    FFileName: string;
    /// <summary>The file on disk as it was when this list read ( or wrote ) it, taken before the read.</summary>
    FSeen: TFileSnapshot;
    /// <summary>True when the list holds all the file had to say at <c>FSeen</c>; a missing file has nothing to say.
    /// False before a load and after one that failed; a file it includes that failed leaves only that one's list False.</summary>
    FLoaded: Boolean;
    /// <summary>Returns the number of items in the list.</summary>
    /// <returns>The number of items (includes, macros and params) directly in this list.</returns>
    function GetCount: Integer;
    /// <summary>Returns the item at the given index.</summary>
    /// <param name="Index">Zero-based item index.</param>
    /// <returns>The item at Index.</returns>
    function GetItem( Index: Integer ): TStartParamBase;
    /// <summary>Loads an &lt;Include&gt; XML node into the list (recursively loading the included file).  A file that
    /// cannot be read costs only its own entries.</summary>
    /// <param name="ANode">The &lt;Include&gt; XML element.</param>
    /// <param name="AErrors">Receives the included file's problems, each with the file's name, including a missing file
    /// when the include is forced; none while the include's Condition does not hold.</param>
    /// <param name="ARecursionCount">Current include depth; the included file is loaded at one level deeper.</param>
    /// <exception cref="EStartParameterDepthError">The include depth exceeds 30.</exception>
    procedure LoadIncludeNode( ANode: IXMLNode; AErrors: TStrings; ARecursionCount: Integer );
    /// <summary>The active parameter as things stand now.  A name that is not offered is kept: its Condition may hold
    /// again.</summary>
    /// <returns>The name; empty when none is set, or it is not declared or its Condition does not hold now.</returns>
    function GetActiveParamName: string;
    /// <summary>Recursively adds every available TStartParam (respecting Condition) to AParams.  One whose name is
    /// there already takes that one's place, because the last declaration of a name is the one that counts.</summary>
    /// <param name="AParams">Receives the TStartParam objects found.</param>
    procedure CollectParams( var AParams: TArray<TStartParam> );
    /// <summary>Setter for ActiveParamName; marks the list modified on change.</summary>
    /// <param name="AValue">The name of the parameter to make active.</param>
    procedure SetActiveParamName( const AValue: string );
    /// <summary>Internal recursive loader that enforces the include depth limit.</summary>
    /// <param name="AFileName">The .params file to load.</param>
    /// <param name="AErrors">Receives a message for each item of this file, and of those it includes, that is not valid;
    /// the load goes on.</param>
    /// <param name="ARecursionCount">Current include depth; loading fails beyond 30.</param>
    /// <exception cref="EStartParameterDepthError">The include depth exceeds 30.</exception>
    /// <exception cref="EStartParameterError">The file is being included by itself, or its root element is not
    /// StartParameters.</exception>
    procedure InternLoadFromFile( const AFileName: string; AErrors: TStrings; ARecursionCount: Integer );
    /// <summary>Empties the list and forgets what it had read.</summary>
    procedure Unload;
    /// <summary>Makes the list stand for a file that does not exist: empty, but named, so macros and a later save know
    /// the file.</summary>
    /// <param name="AFileName">The missing file.</param>
    procedure AttachMissingFile( const AFileName: string );
    /// <summary>Whether this list and those it includes still hold what their files say.</summary>
    /// <returns>False when a load failed, or a file appeared, changed or went away, or an include now names another file.
    /// A file that cannot be reached counts as unchanged.</returns>
    function IsCurrent: Boolean;
    /// <summary>Makes every item, also of the included lists, evaluate its Condition again.</summary>
    procedure ForgetConditions;
    /// <summary>Refuses to touch a file holding anything this list did not read.</summary>
    /// <param name="AFileName">The full name of the file about to be replaced or deleted.</param>
    /// <exception cref="EStartParameterError">The file exists and was not read by this list, or has changed since, or
    /// cannot be checked.</exception>
    procedure RequireFileAsRead( const AFileName: string );
    /// <summary>Whether the file holds anything that is no entry of the list and not the choice: a comment, an element or
    /// an attribute this version does not know.</summary>
    /// <returns>True when deleting the file would lose something the user wrote.</returns>
    function HasForeignContent: Boolean;
    /// <summary>Removes the supplied XML node and surrounding indentation whitespace.</summary>
    /// <param name="Node">The XML node to remove.</param>
    procedure DeleteNode( Node: IXMLNode );
    /// <summary>Lazily creates the backing IXmlDocument with auto-indent enabled.</summary>
    procedure RequireXmlDoc;
  protected
    /// <summary>Marks this list modified and invalidates every item's cached condition result.</summary>
    procedure MarkModified;
    /// <summary>Recursively expands $(Macro) and built-in tokens inside AValue, stopping before AStopItem.</summary>
    /// <param name="AStopItem">The item being resolved; macros declared at or after it are not used, which prevents self-reference.</param>
    /// <param name="AValue">The text to expand.</param>
    /// <param name="AIsCondition">True when AValue is a Condition: an apostrophe in what replaces a macro inside a quoted
    /// string is doubled, so it stays text and does not end the string.  A macro outside quotes is put in as it is.</param>
    /// <returns>AValue with built-in tokens, declared macros and, failing those, environment variables substituted.</returns>
    function ResolveValue( AStopItem: TStartParamBase; const AValue: string; const AIsCondition: Boolean = False ): string;
    /// <summary>Locates the last matching macro by name, recursing into includes and the parent list.</summary>
    /// <param name="AStopItem">The item at which the search of this list stops; nil searches every item.</param>
    /// <param name="AMacroName">The macro name (case-insensitive).</param>
    /// <returns>The last matching macro whose Condition holds, searching the parent list when none is found here; nil when none exists.</returns>
    function FindMacro( AStopItem: TStartParamBase; const AMacroName: string ): TStartParamMacro;
    /// <summary>The part of <c>FindMacro</c> that looks down only: this list and those it includes.  An included list must
    /// not look up again, or the time doubles with each include.</summary>
    /// <param name="AStopItem">The item at which the search of this list stops; nil searches every item.</param>
    /// <param name="AMacroName">The macro name (case-insensitive).</param>
    /// <returns>The last matching macro whose Condition holds; nil when none exists.</returns>
    function FindDeclaredMacro( AStopItem: TStartParamBase; const AMacroName: string ): TStartParamMacro;
  public
    /// <summary>Creates the list (with optional parent Include item).</summary>
    /// <param name="AParent">The Include item that owns this list, or nil for the root list.</param>
    constructor Create( AParent: TStartParamInclude );
    /// <summary>Frees the owned items.</summary>
    destructor Destroy; override;
    /// <summary>Loads the list from the supplied .params file, or empties it when there is no such file.</summary>
    /// <param name="AFileName">The .params file to read; it becomes <c>FileName</c> either way.</param>
    /// <exception cref="EStartParameterError">As <c>LoadFromFile</c>.</exception>
    procedure Open( const AFileName: string );
    /// <summary>Loads the list from the supplied .params file.</summary>
    /// <param name="AFileName">The .params file to load.</param>
    /// <exception cref="EStartParameterError">The file is not a valid .params file, includes nest too deeply, or an item failed to load.</exception>
    procedure LoadFromFile( const AFileName: string );
    /// <summary>Saves the list to the supplied .params file in one step: after a failure the file is as it was.</summary>
    /// <param name="AFileName">The .params file to write; it becomes <c>FileName</c>.</param>
    /// <exception cref="EStartParameterError">The file holds something this list did not read: it was never read, its
    /// load failed, or it has changed since.  Nothing is written.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The file could not be replaced ( it is read-only, say ).</exception>
    procedure SaveToFile( const AFileName: string );
    /// <summary>Saves the list to its currently associated file (or the parent's resolved file).</summary>
    /// <exception cref="EStartParameterError">The list has no file name and no parent Include to take one from.</exception>
    procedure Save;
    /// <summary>Deletes the list's file, if there is one, and empties the list.</summary>
    /// <exception cref="EStartParameterError">The file holds something this list did not read.  Nothing is deleted.
    /// </exception>
    /// <exception cref="System.SysUtils.EOSError">Windows refused to delete the file.</exception>
    procedure DeleteSavedFile;
    /// <summary>Makes the root list match the disk: reads everything again when a file of it appeared, changed or went
    /// away, or when the last load failed.  Conditions are evaluated afresh either way.</summary>
    /// <returns>True if the list was read again, which frees every item it held.</returns>
    /// <exception cref="EStartParameterError">As <c>LoadFromFile</c>.</exception>
    function Reload: Boolean;
    /// <summary>The files read and their state on disk at the time, as one text: it changes whenever one of them
    /// does.</summary>
    /// <returns>The text; only for comparing.</returns>
    function DiskSignature: string;
    /// <summary>Returns the last param matching AParamName whose Condition holds (recursing into includes).</summary>
    /// <param name="AParamName">The parameter name (case-insensitive).</param>
    /// <returns>The matching parameter, or nil when none matches.</returns>
    function FindParam( const AParamName: string ): TStartParam;
    /// <summary>Returns the child include list whose unresolved file name matches AIncludeFileName, or nil.</summary>
    /// <param name="AIncludeFileName">The include file name as written in the file (case-insensitive).</param>
    /// <returns>The include's parameter list, or nil when this list has no such include.</returns>
    function FindIncludeParamList( const AIncludeFileName: string ): TStartParamList;
    /// <summary>The parameters whose Condition holds, each name once, as the declaration <c>FindParam</c> returns.
    /// </summary>
    /// <returns>The parameters, in the order their names are first declared; the list owns them.</returns>
    function AvailableParams: TArray<TStartParam>;
    /// <summary>The entries whose Condition cannot be evaluated.  Each counts as one whose Condition does not hold, so it
    /// is not used; the others are.</summary>
    /// <returns>One line for each: its file, what it is, its Condition and the reason; nil when there is none.  An Include
    /// that is not in use is not looked into.</returns>
    function ConditionProblems: TArray<string>;

    /// <summary>Adds AItem to the list and returns it.</summary>
    /// <param name="AItem">The item to add; the list takes ownership.</param>
    /// <returns>AItem.</returns>
    function Add( AItem: TStartParamBase ): TStartParamBase;
    /// <summary>Returns an existing matching include or creates a new one for AIncludeFileName.</summary>
    /// <param name="AIncludeFileName">The include file name as it is to be written.</param>
    /// <param name="AForceInclude">The Force flag to set on the include.</param>
    /// <returns>The existing or newly created include item.</returns>
    function AddInclude( const AIncludeFileName: string; AForceInclude: Boolean ): TStartParamInclude;

    /// <summary>Number of items in the list.</summary>
    property Count: Integer read GetCount;
    /// <summary>Default indexer over the items.</summary>
    property Items[ Index: Integer ]: TStartParamBase read GetItem; default;
    /// <summary>Currently active parameter (persisted on the root list only).</summary>
    property ActiveParamName: string read GetActiveParamName write SetActiveParamName;

    /// <summary>The .params file this list stands for; it need not exist.</summary>
    property FileName: string read FFileName;
    /// <summary>True after a structural or value change requires a save.</summary>
    property Modified: Boolean read FModified;
    /// <summary>Parent Include item (nil for the root list).</summary>
    property Parent: TStartParamInclude read FParent;
  end;

  /// <summary>The start parameters of one project: its .params file and the personal .params.local beside it, which
  /// holds the user's choice.  Free of the IDE, so the rules that protect the user's files can be tested.</summary>
  TProjectStartParams = class( TObject )
  private
    /// <summary>The .params file's list; the .params.local list is one of its includes.</summary>
    FParameters: TStartParamList;
    /// <summary>The last problem reported; empty when none is.</summary>
    FReportedProblem: string;
    /// <summary>The state of the files <c>FReportedProblem</c> was reported for.</summary>
    FReportedFiles: string;
    /// <summary>The .params file whose missing Include was reported as not written; empty when none is.</summary>
    FReportedInclude: string;
    /// <summary>Backing field for HasUnsavedEdits.</summary>
    FHasUnsavedEdits: TPredicate<string>;
    /// <summary>Backing field for WrittenFiles.</summary>
    FWrittenFiles: TArray<string>;
    /// <summary>Whether a file is open somewhere with changes not saved.</summary>
    /// <param name="AFileName">The file's full name.</param>
    /// <returns>True when <c>HasUnsavedEdits</c> says so; False when nobody was given to ask.</returns>
    function IsBeingEdited( const AFileName: string ): Boolean;
    /// <summary>Whether a choice can be saved although the last refresh failed: the project's own two files were read, and
    /// the failure was that of another included file.  Such a file is read, and its problem reported, again at each
    /// refresh, so nothing is hidden by going on.</summary>
    /// <returns>True when it can.</returns>
    function OnlyAnotherIncludeFailed: Boolean;
    /// <summary>Finds the include that is the .params.local file, however the .params file words its name.</summary>
    /// <returns>Its list, or nil when there is no such include.</returns>
    function FindLocal: TStartParamList;
    /// <summary>The name of the chosen parameter.</summary>
    /// <returns>The name; empty when none is chosen, it no longer exists, or the .params.local file was not read.
    /// </returns>
    function GetSelectedName: string;
    /// <summary>The name the .params.local file holds.</summary>
    /// <returns>The name, whether or not it can be used now; empty when there is none, or the file was not read.</returns>
    function GetStoredName: string;
    /// <summary>Writes the changed files; a .params.local file left with nothing in it, comments included, is
    /// deleted.</summary>
    /// <exception cref="EStartParameterIncludeError">The .params file cannot be written ( raised once for a file ).  The
    /// choice itself is saved.</exception>
    procedure Save;
  public
    /// <summary>Creates an empty set; <c>Refresh</c> fills it.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Makes the lists match the disk.  When something is read again every TStartParam held before is freed.
    /// </summary>
    /// <param name="AParamFileName">The project's .params file; neither it nor the .local file need exist.</param>
    /// <exception cref="EStartParameterError">A file is not valid; what could be read is there.</exception>
    procedure Refresh( const AParamFileName: string );
    /// <summary>Makes a parameter the chosen one and saves that, reading changed files first so no edit is lost.  A name
    /// the files no longer declare is ignored: the list it was picked from was out of date.</summary>
    /// <param name="AParamFileName">The project's .params file.</param>
    /// <param name="AName">The parameter's name; empty for none.</param>
    /// <exception cref="EStartParameterError">A file could not be read or is not as it was read, or the .params.local file
    /// has edits not saved: nothing was written to it.</exception>
    /// <exception cref="EStartParameterIncludeError">The choice was saved, but the .params file, which lacks the Include
    /// of the .params.local file, cannot be written; raised once for a file.</exception>
    /// <exception cref="System.SysUtils.EInOutError">A file could not be written.</exception>
    procedure Select( const AParamFileName, AName: string );
    /// <summary>Refuses entries whose Condition cannot be evaluated.  They are only left out: call it once the rest is in
    /// use.</summary>
    /// <exception cref="EStartParameterError">There are such entries; the message names each, with its reason.</exception>
    procedure RequireConditions;
    /// <summary>Whether the stored choice cannot be used, or cannot be told.  While there is a problem too, a run gets
    /// other parameters than the ones chosen.</summary>
    /// <returns>True when the .params.local file could not be read, or the choice in it is not offered.</returns>
    function ChoiceUnavailable: Boolean;
    /// <summary>Whether a problem with the files has still to be shown: a file that stays broken gives the same one at
    /// every refresh, and the box showing it brings about a refresh as it closes.</summary>
    /// <param name="AMessage">The problem.</param>
    /// <returns>True the first time for this message and these files as they are; False after that.</returns>
    function IsNewProblem( const AMessage: string ): Boolean;
    /// <summary>Call once the files gave no problem: the next one is new, whatever it is.</summary>
    procedure NoProblem;
    /// <summary>The .params file's list, with everything it includes.</summary>
    property Parameters: TStartParamList read FParameters;
    /// <summary>The name of the chosen parameter; empty when none is.</summary>
    property SelectedName: string read GetSelectedName;
    /// <summary>The name saved as the choice, also while it is not offered: a pick is a change when it differs from
    /// this.</summary>
    property StoredName: string read GetStoredName;
    /// <summary>Tells whether a file is open in an editor with changes not saved, which writing the file would strand.  Nil
    /// for nobody to ask.</summary>
    property HasUnsavedEdits: TPredicate<string> read FHasUnsavedEdits write FHasUnsavedEdits;
    /// <summary>The files the last <c>Select</c> wrote, also when it raised after that: an editor showing one has to read it
    /// again.  A file it deleted is not among them.</summary>
    property WrittenFiles: TArray<string> read FWrittenFiles;
  end;

/// <summary>What the Create commands write into a new file: an example to change, and in a .params file also the list of
/// what can be used in it.</summary>
/// <param name="ALocalFile">True for a .params.local file.</param>
/// <returns>The text, a valid file as it stands.</returns>
function NewParamFileText( const ALocalFile: Boolean ): string;

implementation

uses
  Winapi.Windows, AtomicFileReplace, TextDecoding, System.Types, System.StrUtils, System.IOUtils, System.RegularExpressions,
  System.Variants, System.DateUtils, DelphiLexer, DelphiExpr, FaultRules;

const
  /// <summary>The misspelling of "FromFile" that builds before 3.26.22 wrote; read, never written.</summary>
  sOldFromFileAttribute = 'FormFile';
  /// <summary>What turns a .params file's name into that of the personal file beside it.</summary>
  sLocalFileExt     = '.local';
  /// <summary>The personal file, as an Include names it.</summary>
  sLocalIncludeFileName = '$(ParamFileName)' + sLocalFileExt;

resourcestring
  RsIncludeNotSaved = 'The choice was saved in %s and is used here.'#13#10#13#10'%s could not be given the Include line that names ' +
    'that file, which other tools need:'#13#10'%s';
  RsConditionProblem = '%s: %s: the Condition "%s" cannot be evaluated: %s';
  RsConditionProblems = 'Start Parameters: an entry whose Condition cannot be evaluated is not used:'#13#10#13#10'%s';
  RsNotAValidParamFile = 'Not a valid Start Parameters file: %s';
  RsLoadError       = 'Error loading Start Parameters from %s'#10#10'%s';
  RsMissingFileAttribute = 'Start Parameter: Include-Tag is missing the "File" attribute';
  RsFileNotFound    = 'Start Parameter: File not found: %s';
  RsInvalidIncludeAttributes = 'Start Parameter: Invalid Include-Tag attributes';
  RsInvalidMacroAttributes = 'Start Parameter: Invalid Macro-Tag attributes';
  RsInvalidParamAttributes = 'Start Parameter: Invalid Param-Tag attributes';
  RsMissingMacroName = 'Start Parameter: Macro-Tag is missing the "Name" attribute';
  RsMissingParamName = 'Start Parameter: Param-Tag is missing the "Name" attribute';
  RsNoFileNameSet   = 'No file name set for the Start Parameter List';
  RsFileNotAsRead   = 'Start Parameters: %s has changed since it was read, or could not be read.  It was left as it is.';
  RsFileNotReachable = 'Start Parameters: %s cannot be reached.  It was left as it is.';
  RsMaxIncludeRecursionReached = 'Start Parameters: Maximum include file recursion reached.';
  RsIncludesItself  = 'Start Parameters: the file includes itself: %s';
  RsElementInText   = 'Start Parameter: a %s-Tag can hold only text; the tags inside it are ignored';
  RsFileBeingEdited = 'Start Parameters: %s is open in the editor with changes that are not saved.  Save it or close it, ' +
    'then choose again.';
  RsParamsFileBeingEdited = 'It is open in the editor with changes that are not saved.';

  /// <summary>The text of an element.  <c>IXMLNode.Text</c> raises when there is a comment beside it.</summary>
  /// <param name="ANode">The element.</param>
  /// <param name="AErrors">Receives a message when the element holds other elements.</param>
  /// <param name="AMoreThanText">True when the element is more than one piece of text: writing its text back would not give
  /// the element as it was.</param>
  /// <returns>Its text and CDATA parts, joined.</returns>
  function ReadElementText( const ANode: IXMLNode; const AErrors: TStrings; out AMoreThanText: Boolean ): string;
  begin
    Result          := '';
    var bElement    := False;
    var bOther      := False;
    for var I := 0 to ANode.ChildNodes.Count - 1 do
    begin
      var LChild    := ANode.ChildNodes[ I ];
      case LChild.NodeType of
        ntText, ntCData:
          Result    := Result + LChild.Text;
        ntElement:
          bElement  := True;
      else
        bOther      := True;
      end;
    end;
    AMoreThanText   := bElement or bOther or ( ANode.ChildNodes.Count > 1 );
    if bElement then
      AErrors.Add( Format( RsElementInText, [ ANode.NodeName ] ) );
  end;

  /// <summary>Replaces the text of an element and keeps the comments in it.</summary>
  /// <param name="ANode">The element.</param>
  /// <param name="AText">The new text.</param>
  procedure WriteElementText( const ANode: IXMLNode; const AText: string );
  begin
    if ANode.ChildNodes.Count = 0 then
    begin
      ANode.Text    := AText;
      Exit;
    end;
    // The first part takes the whole text; the others go
    var LText       : IXMLNode := nil;
    for var I := ANode.ChildNodes.Count - 1 downto 0 do
      if ANode.ChildNodes[ I ].NodeType in [ ntText, ntCData ] then
      begin
        if LText <> nil then
          ANode.ChildNodes.Remove( LText );
        LText       := ANode.ChildNodes[ I ];
      end;
    if LText <> nil then
      LText.Text    := AText
    else if AText <> '' then
      ANode.ChildNodes.Add( ANode.OwnerDocument.CreateNode( AText, ntText ) );
  end;

  /// <summary>Puts a value that is written over several lines on one, as a command line needs it.</summary>
  /// <param name="AValue">The value.</param>
  /// <returns>The value with each run of line breaks, and the white space after it, as one space; none at either end.
  /// </returns>
  function OnOneLine( const AValue: string ): string;
  begin
    if AValue.IndexOfAny( [ #13, #10 ] ) < 0 then
      Exit( AValue );
    Result          := TRegEx.Replace( AValue, '\A\s*[\r\n]\s*|\s*[\r\n]\s*\z', '' );
    Result          := TRegEx.Replace( Result, '[\r\n]\s*', ' ' );
  end;

  function ResolveRelativePath( const BaseDir, RelFileName: string ): string;
  begin
    // base dir
    if RelFileName = '' then
    begin
      Result        := BaseDir;
      Exit;
    end;

    // absolute path
    if StartsStr( '\\', RelFileName ) or ( ( Length( RelFileName ) > 1 ) and ( RelFileName[ 2 ] = ':' ) ) then
    begin
      Result        := RelFileName;
      Exit;
    end;

    // drive relative path
    if ( RelFileName[ 1 ] = '\' ) or ( RelFileName[ 1 ] = '/' ) then
    begin
      Result        := ExtractFileDrive( BaseDir ) + RelFileName;
      Exit;
    end;

    Result          := IncludeTrailingPathDelimiter( BaseDir ) + RelFileName;
  end;

type
  TConditionParser = class( TExpressionParser )
  protected
    function IsBoolFunction( const Name: string ): Boolean; override;
    function EvalBoolFunction( IdentToken: TToken; const Args: TDynTokenArray ): Boolean; override;
    class function FixCRelations( const S: string ): string; static;
  public
    class function EvalBoolExpression( const Expression: string ): Boolean; static;
  end;

  { TConditionParser }

  function TConditionParser.EvalBoolFunction( IdentToken: TToken; const Args: TDynTokenArray ): Boolean;
  begin
    if SameText( IdentToken.Value, 'exists' ) then
    begin
      if Length( Args ) <> 1 then
        Error( 'Invalid exists() syntax. Usage: exists(''filename'')' )
      else if Args[ 0 ].Kind <> tkString then
        Error( Format( 'exists(): string expected but "%s" found', [ Args[ 0 ].Value ] ) );
      Result        := FileExists( AnsiDequotedStr( Args[ 0 ].Value, '''' ) );
    end
    else
      Result        := inherited EvalBoolFunction( IdentToken, Args );
  end;

  class function TConditionParser.FixCRelations( const S: string ): string;
  var
    P               : PChar;
    InStr           : Boolean;
  begin
    // convert " == " => " =  " and " != " => " <> "
    Result          := S;
    UniqueString( Result );
    P               := PChar( Result );
    InStr           := False;
    while P[ 0 ] <> #0 do
    begin
      case P[ 0 ] of
        '''': InStr := not InStr;
        '=':
          if not InStr then
            if P[ 1 ] = '=' then P[ 1 ] := ' ';
        '!':
          if not InStr then
            if P[ 1 ] = '=' then
            begin
              P[ 0 ] := '<';
              P[ 1 ] := '>';
            end;
      end;
      Inc( P );
    end;
  end;

  function TConditionParser.IsBoolFunction( const Name: string ): Boolean;
  begin
    Result          := SameText( Name, 'exists' );
  end;

  class function TConditionParser.EvalBoolExpression( const Expression: string ): Boolean;
  var
    Lexer           : TDelphiLexer;
    Parser          : TConditionParser;
  begin
    if Expression = '' then
      Result        := True
    else
    begin
      // all macros are already resolved
      Lexer         := TDelphiLexer.Create( '', UTF8Encode( TConditionParser.FixCRelations( Expression ) ) );
      try
        Parser      := TConditionParser.Create( Lexer );
        try
          Result    := Parser.Parse;
        finally
          Parser.Free;
        end;
      finally
        Lexer.Free;
      end;
    end;
  end;

  { TFileSnapshot }

  class function TFileSnapshot.Take( const AFileName: string ): TFileSnapshot;
  var
    Data            : TWin32FileAttributeData;
  begin
    Result          := Default( TFileSnapshot );
    if GetFileAttributesEx( PChar( AFileName ), GetFileExInfoStandard, @Data ) then
    begin
      // A folder of that name is not the file
      if ( Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY ) = 0 then
      begin
        Result.State := fssPresent;
        Result.Time := Int64( Data.ftLastWriteTime );
        Result.Size := ( Int64( Data.nFileSizeHigh ) shl 32 ) or Data.nFileSizeLow;
      end;
    end
    else
      case Winapi.Windows.GetLastError of
        ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_NAME, ERROR_BAD_PATHNAME:
          Result.State := fssMissing;
      else
        Result.State := fssUnreachable;
      end;
  end;

  function TFileSnapshot.SameAs( const AOther: TFileSnapshot ): Boolean;
  begin
    Result          := ( State = AOther.State ) and ( Time = AOther.Time ) and ( Size = AOther.Size );
  end;

  { TStartParamBase }

  constructor TStartParamBase.Create( AOwner: TStartParamList );
  begin
    inherited Create;
    FOwner          := AOwner;
    FConditionEvalValue := -1;
  end;

  destructor TStartParamBase.Destroy;
  begin
    FOwner.FItems.Extract( Self );
    if FNode <> nil then
      FOwner.DeleteNode( FNode );
    inherited Destroy;
  end;

  function TStartParamBase.EvalCondition: Boolean;
  begin
    if FConditionEvalValue = -1 then
    begin
      FConditionProblem := '';
      try
        FConditionEvalValue := Ord( TConditionParser.EvalBoolExpression( FOwner.ResolveValue( Self, Condition, True ) ) );
      except
        // Written by hand, with macros that read files and use regular expressions, so it can fail in more ways than a list
        // of classes would name.  Raised, it took every other entry with it.
        on E: Exception do
        begin
          if ( E is EAbort ) or IsOurFault( E ) then
            raise;
          FConditionProblem := E.Message;
          FConditionEvalValue := Ord( False );
        end;
      end;
    end;
    Result          := Boolean( FConditionEvalValue );
  end;

  procedure TStartParamBase.Delete;
  begin
    Free;
  end;

  procedure TStartParamBase.LoadFromXml( ANode: IXMLNode; AErrors: TStrings );
  begin
    FNode           := ANode;
    if ANode.HasAttribute( 'Condition' ) then
      FCondition    := ANode.Attributes[ 'Condition' ]
    else
      FCondition    := '';
  end;

  procedure TStartParamBase.SaveToXml( ANode: IXmlNode );
  begin
    FNode           := ANode;
    if FCondition <> '' then
      ANode.Attributes[ 'Condition' ] := FCondition
    else
      ANode.Attributes[ 'Condition' ] := Null;
  end;

  procedure TStartParamBase.SetCondition( const AValue: string );
  begin
    if AValue <> FCondition then
    begin
      FCondition    := AValue;
      FConditionEvalValue := -1;
      MarkModified;
    end;
  end;

  procedure TStartParamBase.MarkModified;
  begin
    FKeepAsFound    := False;
    if FOwner <> nil then
      FOwner.MarkModified;
  end;

  { TStartParamInclude }

  constructor TStartParamInclude.Create( AOwner: TStartParamList );
  begin
    inherited Create( AOwner );
    FStartParamList := TStartParamList.Create( Self );
  end;

  destructor TStartParamInclude.Destroy;
  begin
    FStartParamList.Free;
    inherited Destroy;
  end;

  function TStartParamInclude.Description: string;
  begin
    Result          := Format( 'Include "%s"', [ FileName ] );
  end;

  function TStartParamInclude.GetResolvedFileName: string;
  begin
    Result          := ResolveRelativePath( ExtractFileDir( FOwner.FileName ), FOwner.ResolveValue( Self, FileName ) );
  end;

  procedure TStartParamInclude.LoadFromXml( ANode: IXMLNode; AErrors: TStrings );
  var
    NodeCount       : Integer;
  begin
    inherited LoadFromXml( ANode, AErrors );

    FKeepAsFound    := not ANode.HasAttribute( 'File' );
    if FKeepAsFound then
      AErrors.Add( RsMissingFileAttribute )
    else
    begin
      NodeCount     := ANode.AttributeNodes.Count;
      if NodeCount > 2 then
      begin
        if ANode.HasAttribute( 'Condition' ) then
        begin
          if NodeCount > 3 then
            AErrors.Add( RsInvalidIncludeAttributes );
        end
        else
          AErrors.Add( RsInvalidIncludeAttributes );
      end;

      FForce        := ANode.HasAttribute( 'Force' ) and SameText( ANode.Attributes[ 'Force' ], 'true' );
      FFileName     := ANode.Attributes[ 'File' ];
    end;
  end;

  procedure TStartParamInclude.SaveToXml( ANode: IXmlNode );
  begin
    inherited SaveToXml( ANode );

    ANode.Attributes[ 'File' ] := FileName;
    if ANode.HasAttribute( 'Force' ) and not Force then
      ANode.Attributes[ 'Force' ] := Null;
    if Force then
      ANode.Attributes[ 'Force' ] := 'true';
  end;

  procedure TStartParamInclude.SetFileName( const AValue: string );
  begin
    if AValue <> FFileName then
    begin
      FFileName     := AValue;
      MarkModified;
    end;
  end;

  procedure TStartParamInclude.SetForce( const AValue: Boolean );
  begin
    if AValue <> FForce then
    begin
      FForce        := AValue;
      MarkModified;
    end;
  end;

  { TStartParamMacro }

  function TStartParamMacro.Description: string;
  begin
    Result          := Format( 'Macro "%s"', [ Name ] );
  end;

  function TStartParamMacro.GetResolvedFileName: string;
  begin
    Result          := ResolveRelativePath( ExtractFileDir( FOwner.FileName ), FOwner.ResolveValue( Self, FileName ) );
  end;

  function TStartParamMacro.GetResolvedValue: string;
  var
    LFileName       : string;
    Lines           : TStrings;
    Match           : TMatch;
    LLine           : Integer;
  begin
    case Kind of
      mkValue:
        Result      := FOwner.ResolveValue( Self, Value );
      mkFile:
        begin
          LFileName := ResolvedFileName;
          if not FileExists( LFileName ) then
            Result  := ''
          else
          begin
            Lines   := TStringList.Create;
            try
              Lines.Text := DecodeSourceText( TFile.ReadAllBytes( LFileName ) );
              LLine := 0;
              if Line <> '' then
                LLine := StrToIntDef( FOwner.ResolveValue( Self, Line ), -1 );
              if LLine > 0 then
              begin
                if LLine - 1 < Lines.Count then
                  Result := Lines[ LLine - 1 ]
                else
                  Result := '';
              end
              else
                // Without the file's last line break, which would split the command line the macro is used in
                Result := Lines.Text.TrimRight( [ #13, #10 ] );
            finally
              Lines.Free;
            end;

            if RegEx <> '' then
            begin
              Match := TRegEx.Match( Result, FOwner.ResolveValue( Self, RegEx ) );
              if Match.Success then
                Result := Match.Value
              else
                Result := '';
            end;
          end;
        end;
    else
      raise EProgrammerNotFound.CreateFmt( 'TStartParamMacro: unknown kind %d', [ Ord( Kind ) ] );
    end;
  end;

  procedure TStartParamMacro.LoadFromXml( ANode: IXMLNode; AErrors: TStrings );
  begin
    inherited LoadFromXml( ANode, AErrors );

    FKeepAsFound    := not ANode.HasAttribute( 'Name' );
    if FKeepAsFound then
    begin
      AErrors.Add( RsMissingMacroName );
      Exit;
    end;

    FName           := ANode.Attributes[ 'Name' ];
    var bMoreThanText: Boolean;
    FValue          := ReadElementText( ANode, AErrors, bMoreThanText );

    // Builds before 3.26.22 wrote a file name to a misspelt "FormFile" attribute, and left any "FromFile" beside it.
    // This build removes "FormFile" when it saves, so a node with both was last saved by an older build: its
    // "FormFile" is the newer value.  An older build always saved a file macro with no text, and left a stale
    // "FormFile" beside the text of a macro it turned into a value: a "FormFile" beside text is ignored.
    var UseOldFromFile := ANode.HasAttribute( sOldFromFileAttribute ) and ( Trim( FValue ) = '' );
    if ANode.HasAttribute( 'FromFile' ) or UseOldFromFile then
    begin
      if UseOldFromFile then
        FFileName   := ANode.Attributes[ sOldFromFileAttribute ]
      else
        FFileName   := ANode.Attributes[ 'FromFile' ];
      FKind         := mkFile;
      // A file macro is saved without text, and one with no file name as a value; an old build's, whose attribute must be
      // put right, has a name and no text
      FKeepAsFound  := ( Trim( FValue ) <> '' ) or ( FFileName = '' );
      if ANode.HasAttribute( 'Line' ) then
        FLine       := Trim( ANode.Attributes[ 'Line' ] );
      if ANode.HasAttribute( 'RegEx' ) then
        FRegEx      := ANode.Attributes[ 'RegEx' ];
    end
    else
    begin
      FKind         := mkValue;
      // A stale "FormFile" ( see above ) is not counted: it is dropped at the next save.
      var AttributeCount := ANode.AttributeNodes.Count;
      if ANode.HasAttribute( sOldFromFileAttribute ) then
        Dec( AttributeCount );
      // Name, and with it at most Condition
      FKeepAsFound  := ( AttributeCount > 2 ) or ( ( AttributeCount = 2 ) and ( not ANode.HasAttribute( 'Condition' ) ) );
      if FKeepAsFound then
        AErrors.Add( RsInvalidMacroAttributes );
    end;
    FKeepAsFound    := FKeepAsFound or bMoreThanText;
  end;

  procedure TStartParamMacro.SaveToXml( ANode: IXmlNode );
  begin
    inherited SaveToXml( ANode );
    ANode.Attributes[ 'Name' ] := Name;
    // Drop the misspelt attribute older builds wrote ( see LoadFromXml ).
    if ANode.HasAttribute( sOldFromFileAttribute ) then
      ANode.Attributes[ sOldFromFileAttribute ] := Null;
    if FileName <> '' then
    begin
      WriteElementText( ANode, '' );
      ANode.Attributes[ 'FromFile' ] := FileName;

      if FLine <> '' then
        ANode.Attributes[ 'Line' ] := Line
      else
        ANode.Attributes[ 'Line' ] := Null;

      if RegEx <> '' then
        ANode.Attributes[ 'RegEx' ] := RegEx
      else
        ANode.Attributes[ 'RegEx' ] := Null;
    end
    else
    begin
      ANode.Attributes[ 'FromFile' ] := Null;
      ANode.Attributes[ 'Line' ] := Null;
      ANode.Attributes[ 'RegEx' ] := Null;
      WriteElementText( ANode, Value );
    end;
  end;

  procedure TStartParamMacro.SetFileName( const AValue: string );
  begin
    if AValue <> FFileName then
    begin
      FFileName     := AValue;
      MarkModified;
    end;
  end;

  procedure TStartParamMacro.SetKind( const AValue: TStartParamMacroKind );
  begin
    if AValue <> FKind then
    begin
      FKind         := AValue;
      MarkModified;
    end;
  end;

  procedure TStartParamMacro.SetLine( const AValue: string );
  begin
    if AValue <> FLine then
    begin
      FLine         := AValue;
      MarkModified;
    end;
  end;

  procedure TStartParamMacro.SetName( const AValue: string );
  begin
    // The new name, not the macro's value: comparing Value skipped a rename to a name equal to the value and
    // marked an unchanged name modified
    if AValue <> FName then
    begin
      FName         := AValue;
      MarkModified;
    end;
  end;

  procedure TStartParamMacro.SetRegEx( const AValue: string );
  begin
    if AValue <> FRegEx then
    begin
      FRegEx        := AValue;
      MarkModified;
    end;
  end;

  procedure TStartParamMacro.SetValue( const AValue: string );
  begin
    if AValue <> FValue then
    begin
      FValue        := AValue;
      MarkModified;
    end;
  end;

  { TStartParam }

  function TStartParam.Description: string;
  begin
    Result          := Format( 'Param "%s"', [ Name ] );
  end;

  function TStartParam.GetResolvedValue: string;
  begin
    // Not cached: $(Day), environment variables, a macro's file and Value itself can all change after the
    // first use, and a cached value outlived every one of those changes.
    Result          := OnOneLine( FOwner.ResolveValue( Self, Value ) );
  end;

  procedure TStartParam.LoadFromXml( ANode: IXMLNode; AErrors: TStrings );
  begin
    inherited LoadFromXml( ANode, AErrors );

    FKeepAsFound    := not ANode.HasAttribute( 'Name' );
    if FKeepAsFound then
    begin
      AErrors.Add( RsMissingParamName );
      Exit;
    end;
    if ANode.AttributeNodes.Count > 1 then
    begin
      if ANode.AttributeNodes.Count = 2 then
      begin
        if not ANode.HasAttribute( 'Condition' ) then
          AErrors.Add( RsInvalidParamAttributes );
      end
      else
        AErrors.Add( RsInvalidParamAttributes );
    end;

    FName           := ANode.Attributes[ 'Name' ];
    FValue          := ReadElementText( ANode, AErrors, FKeepAsFound );
  end;

  procedure TStartParam.SaveToXml( ANode: IXmlNode );
  begin
    inherited SaveToXml( ANode );

    ANode.Attributes[ 'Name' ] := Name;
    WriteElementText( ANode, Value );
  end;

  procedure TStartParam.SetName( const Value: string );
  begin
    if Value <> FName then
    begin
      FName         := Value;
      MarkModified;
    end;
  end;

  procedure TStartParam.SetValue( const AValue: string );
  begin
    if AValue <> FValue then
    begin
      FValue        := AValue;
      MarkModified;
    end;
  end;

  { TStartParamList }

  constructor TStartParamList.Create( AParent: TStartParamInclude );
  begin
    inherited Create;
    FParent         := AParent;
    FItems          := TObjectList.Create;
  end;

  destructor TStartParamList.Destroy;
  begin
    FItems.Free;
    inherited Destroy;
  end;

  procedure TStartParamList.Unload;
  begin
    // The items first: each takes its node out of the document
    FItems.Clear;
    FXmlDoc         := nil;
    FActiveParamName := '';
    FLoaded         := False;
    FModified       := False;
  end;

  procedure TStartParamList.AttachMissingFile( const AFileName: string );
  begin
    Unload;
    FFileName       := ExpandFileName( AFileName );
    FSeen           := TFileSnapshot.Take( FFileName );
    FLoaded         := True;
  end;

  procedure TStartParamList.RequireXmlDoc;
  begin
    FXmlDoc         := NewXMLDocument;
    FXmlDoc.Options := FXmlDoc.Options + [ doNodeAutoIndent ];
    FXmlDoc.DocumentElement := FXmlDoc.CreateNode( 'StartParameters' );
  end;

  function TStartParamList.GetActiveParamName: string;
  var
    P               : TStartParamInclude;
    List            : TStartParamList;
  begin
    if FActiveParamName <> '' then
    begin
      // Find the parameter in all available lists (the local param list saves the ActiveParamName)
      List          := Self;
      P             := Parent;
      if P <> nil then
      begin
        while P.Owner.Parent <> nil do
          P         := P.Owner.Parent;
        List        := P.Owner;
      end;
      if List.FindParam( FActiveParamName ) = nil then
        Exit( '' );
    end;
    Result          := FActiveParamName;
  end;

  function TStartParamList.GetCount: Integer;
  begin
    Result          := FItems.Count;
  end;

  function TStartParamList.GetItem( Index: Integer ): TStartParamBase;
  begin
    Result          := TStartParamBase( FItems[ Index ] );
  end;

  procedure TStartParamList.MarkModified;
  var
    I               : Integer;
  begin
    FModified       := True;
    for I := 0 to Count - 1 do
      Items[ I ].FConditionEvalValue := -1;
  end;

  procedure TStartParamList.ForgetConditions;
  begin
    for var I := 0 to Count - 1 do
    begin
      Items[ I ].FConditionEvalValue := -1;
      if Items[ I ] is TStartParamInclude then
        TStartParamInclude( Items[ I ] ).StartParamList.ForgetConditions;
    end;
  end;

  procedure TStartParamList.CollectParams( var AParams: TArray<TStartParam> );
  begin
    for var I := 0 to Count - 1 do
    begin
      if Items[ I ] is TStartParam then
      begin
        var LParam  := TStartParam( Items[ I ] );
        if ( LParam.Name <> '' ) and LParam.EvalCondition then
        begin
          var LPlace := 0;
          while ( LPlace < Length( AParams ) ) and ( not AnsiSameText( AParams[ LPlace ].Name, LParam.Name ) ) do
            Inc( LPlace );
          if LPlace = Length( AParams ) then
            SetLength( AParams, LPlace + 1 );
          AParams[ LPlace ] := LParam;
        end;
      end
      else if ( Items[ I ] is TStartParamInclude ) and Items[ I ].EvalCondition then
        TStartParamInclude( Items[ I ] ).StartParamList.CollectParams( AParams );
    end;
  end;

  function TStartParamList.AvailableParams: TArray<TStartParam>;
  begin
    Result          := nil;
    CollectParams( Result );
  end;

  function TStartParamList.ConditionProblems: TArray<string>;
  begin
    Result          := nil;
    for var I := 0 to Count - 1 do
    begin
      var LItem     := Items[ I ];
      var LInUse    := LItem.EvalCondition;
      if LItem.ConditionProblem <> '' then
        Result      := Result + [ Format( RsConditionProblem, [ ExtractFileName( FileName ), LItem.Description,
          Trim( LItem.Condition ), LItem.ConditionProblem ] ) ];
      if LInUse and ( LItem is TStartParamInclude ) then
        Result      := Result + TStartParamInclude( LItem ).StartParamList.ConditionProblems;
    end;
  end;

  function TStartParamList.FindParam( const AParamName: string ): TStartParam;
  var
    I               : Integer;
  begin
    for I := Count - 1 downto 0 do // last declaration succeeds
    begin
      if Items[ I ] is TStartParam then
      begin
        if AnsiSameText( TStartParam( Items[ I ] ).Name, AParamName ) then
        begin
          if Items[ I ].EvalCondition then
          begin
            Result  := TStartParam( Items[ I ] );
            Exit;
          end;
        end;
      end
      else if Items[ I ] is TStartParamInclude then
      begin
        if Items[ I ].EvalCondition then
        begin
          Result    := TStartParamInclude( Items[ I ] ).StartParamList.FindParam( AParamName );
          if Result <> nil then
            Exit;
        end;
      end;
    end;
    Result          := nil;
  end;

  function TStartParamList.FindIncludeParamList( const AIncludeFileName: string ): TStartParamList;
  var
    I               : Integer;
    Item            : TStartParamInclude;
  begin
    for I := 0 to Count - 1 do
    begin
      if Items[ I ] is TStartParamInclude then
      begin
        Item        := TStartParamInclude( Items[ I ] );
        if AnsiSameText( Item.FileName, AIncludeFileName ) then
        begin
          Result    := Item.StartParamList;
          Exit;
        end;
      end;
    end;
    Result          := nil;
  end;

  function TStartParamList.FindDeclaredMacro( AStopItem: TStartParamBase; const AMacroName: string ): TStartParamMacro;
  var
    I               : Integer;
    Item            : TStartParamBase;
  begin
    Result          := nil;
    // Find the last matching macro
    for I := 0 to Count - 1 do
    begin
      Item          := Items[ I ];
      if Item = AStopItem then // don't allow self-referencing
        Break;

      if Item is TStartParamMacro then
      begin
        if AnsiSameText( TStartParamMacro( Item ).Name, AMacroName ) then
          if Item.EvalCondition then
            Result  := TStartParamMacro( Item );
      end
      else if ( Item is TStartParamInclude ) and Item.EvalCondition then
      begin
        Item        := TStartParamInclude( Item ).StartParamList.FindDeclaredMacro( nil, AMacroName );
        if Item <> nil then
          Result    := TStartParamMacro( Item );
      end;
    end;
  end;

  function TStartParamList.FindMacro( AStopItem: TStartParamBase; const AMacroName: string ): TStartParamMacro;
  begin
    Result          := FindDeclaredMacro( AStopItem, AMacroName );
    // We want the last matching macro, so it is safe to search in the parent only if nothing was
    // found in this object.
    if ( Result = nil ) and ( Parent <> nil ) then
      Result        := Parent.Owner.FindMacro( Parent, AMacroName );
  end;

  function TStartParamList.IsCurrent: Boolean;
  begin
    if ( not FLoaded ) then
      Exit( False );
    var LOnDisk     := TFileSnapshot.Take( FFileName );
    // A share that does not answer for a while must not empty the list
    if ( LOnDisk.State <> fssUnreachable ) and ( not LOnDisk.SameAs( FSeen ) ) then
      Exit( False );
    for var I := 0 to Count - 1 do
      if Items[ I ] is TStartParamInclude then
      begin
        var LInclude := TStartParamInclude( Items[ I ] );
        // An Include without a File attribute was reported at load and has no file
        if LInclude.FileName <> '' then
        begin
          if ( not SameFileName( ExpandFileName( LInclude.ResolvedFileName ), LInclude.StartParamList.FileName ) ) then
            Exit( False );
          if ( not LInclude.StartParamList.IsCurrent ) then
            Exit( False );
          if LInclude.FProblemUnreported and LInclude.EvalCondition then
            Exit( False );
        end;
      end;
    Result          := True;
  end;

  function TStartParamList.Reload: Boolean;
  begin
    if FFileName = '' then
      Exit( False );
    ForgetConditions;
    Result          := not IsCurrent;
    if Result then
      Open( FFileName );
  end;

  function TStartParamList.DiskSignature: string;
  begin
    Result          := Format( '%s|%d|%d|%d', [ FFileName, Ord( FSeen.State ), FSeen.Time, FSeen.Size ] );
    for var I := 0 to Count - 1 do
      if Items[ I ] is TStartParamInclude then
        Result      := Result + sLineBreak + TStartParamInclude( Items[ I ] ).StartParamList.DiskSignature;
  end;

  function TStartParamList.ResolveValue( AStopItem: TStartParamBase; const AValue: string; const AIsCondition: Boolean ): string;
    // Resolved macros, including built-in and environment variables
  var
    I               : Integer;
    Start, Len      : Integer;
    NewS, S         : string;
    Macro           : TStartParamMacro;
  begin
    Result          := AValue;
    Len             := Length( Result );
    var LInQuotes   := False;
    I               := Pos( '$', Result );
    if I > 0 then
    begin
      if AIsCondition then
        I           := 1; // the quotes before the first macro count
      while I <= Len do
      begin
        if AIsCondition and ( Result[ I ] = '''' ) then
          LInQuotes := not LInQuotes // an apostrophe written as two turns it twice
        else if ( Result[ I ] = '$' ) and ( I < Len - 1 ) and ( Result[ I + 1 ] = '(' ) then
        begin
          Start     := I;
          while ( I <= Len ) and ( Result[ I ] <> ')' ) do
            Inc( I );
          if I <= Len then
          begin
            S       := AnsiUpperCase( Copy( Result, Start + 2, I - Start - 2 ) );
            if SameText( S, 'ParamFileName' ) then
              NewS  := FileName
            else if SameText( S, 'ParamFilePath' ) then
              NewS  := ExtractFilePath( FileName )
            else if SameText( S, 'Year' ) then
              NewS  := IntToStr( YearOf( Date ) )
            else if SameText( S, 'Month' ) then
              NewS  := IntToStr( MonthOf( Date ) )
            else if SameText( S, 'Day' ) then
              NewS  := IntToStr( DayOf( Date ) )
            else if SameText( S, 'MonthShortName' ) then
              NewS  := FormatDateTime( 'mmm', Date )
            else if SameText( S, 'MonthName' ) then
              NewS  := FormatDateTime( 'mmmm', Date )
            else if SameText( S, 'LastMonthShortName' ) then
              NewS  := FormatDateTime( 'mmm', IncMonth( Date, -1 ) )
            else if SameText( S, 'LastMonthName' ) then
              NewS  := FormatDateTime( 'mmmm', IncMonth( Date, -1 ) )
            else if SameText( S, 'LastYear' ) then
              NewS  := IntToStr( YearOf( Date ) - 1 )
            else
            begin
              Macro := FindMacro( AStopItem, S );
              if Macro <> nil then
                NewS := Macro.ResolvedValue
              else
                NewS := GetEnvironmentVariable( S );
            end;
            if LInQuotes then
              NewS  := NewS.Replace( '''', '''''' );
            Delete( Result, Start, I - Start + 1 );
            Insert( NewS, Result, Start );
            Dec( I, Length( S ) + 3 );
            Inc( I, Length( NewS ) );
            Len     := Length( Result );
          end;
        end;
        Inc( I );
      end;
    end;
  end;

  procedure TStartParamList.LoadIncludeNode( ANode: IXMLNode; AErrors: TStrings; ARecursionCount: Integer );
  var
    LFileName       : string;
    IncludeParam    : TStartParamInclude;
  begin
    IncludeParam    := Add( TStartParamInclude.Create( Self ) ) as TStartParamInclude;
    IncludeParam.LoadFromXml( ANode, AErrors );
    if IncludeParam.FileName <> '' then
    begin
      LFileName     := IncludeParam.ResolvedFileName;
      var LFirst    := AErrors.Count;
      if not FileExists( LFileName ) then
      begin
        IncludeParam.StartParamList.AttachMissingFile( LFileName );
        if IncludeParam.Force then
          AErrors.Add( Format( RsFileNotFound, [ LFileName ] ) );
      end
      else
      begin
        try
          IncludeParam.StartParamList.InternLoadFromFile( LFileName, AErrors, ARecursionCount + 1 );
        except
          // The file is written by hand and read by MSXML, so it can fail in more ways than a list of classes would name.
          // Its list stays "not loaded": it is read again at the next Reload, and never saved over.
          on E: Exception do
          begin
            if ( E is EStartParameterDepthError ) or ( E is EAbort ) or IsOurFault( E ) then
              raise;
            AErrors.Add( E.Message );
          end;
        end;
        for var I := LFirst to AErrors.Count - 1 do
          AErrors[ I ] := ExtractFileName( LFileName ) + ': ' + AErrors[ I ];
      end;
      // A file not in use now is no problem now
      if ( AErrors.Count > LFirst ) and ( not IncludeParam.EvalCondition ) then
      begin
        while AErrors.Count > LFirst do
          AErrors.Delete( AErrors.Count - 1 );
        IncludeParam.FProblemUnreported := True;
      end;
    end;
  end;

  procedure TStartParamList.Open( const AFileName: string );
  begin
    if FileExists( AFileName ) then
      LoadFromFile( AFileName )
    else
      AttachMissingFile( AFileName );
  end;

  procedure TStartParamList.LoadFromFile( const AFileName: string );
  begin
    var Errors      := TStringList.Create;
    try
      InternLoadFromFile( AFileName, Errors, 0 );
      if Errors.Count > 0 then
        raise EStartParameterError.CreateResFmt( @RsLoadError, [ FileName, Trim( Errors.Text ) ] );
    finally
      Errors.Free;
    end;
  end;

  procedure TStartParamList.InternLoadFromFile( const AFileName: string; AErrors: TStrings; ARecursionCount: Integer );
  var
    RootNode, Node  : IXMLNode;
    I               : Integer;
    NodeName        : string;
  begin
    if ARecursionCount > 30 then
      raise EStartParameterDepthError.CreateRes( @RsMaxIncludeRecursionReached );

    Unload;
    FFileName       := ExpandFileName( AFileName );
    // Before the read: a write in between then shows as a change, and is read at the next Reload
    FSeen           := TFileSnapshot.Take( FFileName );
    var LIncludedBy := Parent;
    while LIncludedBy <> nil do
    begin
      if SameFileName( LIncludedBy.Owner.FileName, FFileName ) then
        raise EStartParameterError.CreateResFmt( @RsIncludesItself, [ FFileName ] );
      LIncludedBy   := LIncludedBy.Owner.Parent;
    end;
    RequireXmlDoc;
    FXmlDoc.Active  := False;
    FXmlDoc.LoadFromFile( FFileName );

    RootNode        := FXmlDoc.DocumentElement;
    if not SameText( RootNode.NodeName, 'StartParameters' ) then
      raise EStartParameterError.CreateResFmt( @RsNotAValidParamFile, [ AFileName ] );

    if RootNode.HasAttribute( 'ActiveParam' ) then
      FActiveParamName := RootNode.Attributes[ 'ActiveParam' ];

    for I := 0 to RootNode.ChildNodes.Count - 1 do
    begin
      Node          := RootNode.ChildNodes[ I ];
      if Node.NodeType = ntElement then
      begin
        NodeName    := Node.NodeName;
        if SameText( NodeName, 'Include' ) then
          LoadIncludeNode( Node, AErrors, ARecursionCount )
        else if SameText( NodeName, 'Macro' ) then
          Add( TStartParamMacro.Create( Self ) ).LoadFromXml( Node, AErrors )
        else if SameText( NodeName, 'Param' ) then
          Add( TStartParam.Create( Self ) ).LoadFromXml( Node, AErrors );
      end;
    end;

    FLoaded         := True;
    FModified       := False;
  end;

  procedure TStartParamList.RequireFileAsRead( const AFileName: string );
  begin
    var LOnDisk     := TFileSnapshot.Take( AFileName );
    case LOnDisk.State of
      fssMissing: ;
      fssPresent:
        if not ( FLoaded and SameFileName( AFileName, FFileName ) and LOnDisk.SameAs( FSeen ) ) then
          raise EStartParameterError.CreateResFmt( @RsFileNotAsRead, [ AFileName ] );
    else
      raise EStartParameterError.CreateResFmt( @RsFileNotReachable, [ AFileName ] );
    end;
  end;

  function TStartParamList.HasForeignContent: Boolean;

    // Anything but the entries, which the caller counts, and the white space between them
    function IsForeign( const ANode: IXMLNode ): Boolean;
    begin
      case ANode.NodeType of
        ntText:
          Result    := Trim( ANode.Text ) <> '';
        ntElement:
          Result    := not MatchText( ANode.NodeName, [ 'Include', 'Macro', 'Param' ] );
      else
        Result      := True;
      end;
    end;

  begin
    if FXmlDoc = nil then
      Exit( False );
    var LRoot       := FXmlDoc.DocumentElement;
    // Beside the root: a comment, say.  The XML declaration is a processing instruction named "xml".
    for var I := 0 to FXmlDoc.ChildNodes.Count - 1 do
    begin
      var LNode     := FXmlDoc.ChildNodes[ I ];
      if ( LNode.NodeType <> ntElement ) and ( not SameText( LNode.NodeName, 'xml' ) ) and IsForeign( LNode ) then
        Exit( True );
    end;
    for var I := 0 to LRoot.AttributeNodes.Count - 1 do
      if not SameText( LRoot.AttributeNodes[ I ].NodeName, 'ActiveParam' ) then
        Exit( True );
    for var I := 0 to LRoot.ChildNodes.Count - 1 do
      if IsForeign( LRoot.ChildNodes[ I ] ) then
        Exit( True );
    Result          := False;
  end;

  procedure TStartParamList.DeleteSavedFile;
  begin
    RequireFileAsRead( FFileName );
    if FileExists( FFileName ) and ( not System.SysUtils.DeleteFile( FFileName ) ) then
      RaiseLastOSError;
    AttachMissingFile( FFileName );
  end;

  procedure TStartParamList.Save;
  begin
    if FFileName = '' then
    begin
      if Parent <> nil then
        SaveToFile( Parent.ResolvedFileName )
      else
        raise EStartParameterError.CreateRes( @RsNoFileNameSet );
    end
    else
      SaveToFile( FFileName );
  end;

  procedure TStartParamList.SaveToFile( const AFileName: string );
  var
    NodeIndex       : Integer;

    function GetItemNode( RootNode: IXMLNode; Item: TStartParamBase; const NodeName: string ): IXMLNode;
    begin
      Result        := Item.FNode;
      if Result = nil then
      begin
        Result      := FXmlDoc.CreateNode( NodeName );
        RootNode.ChildNodes.Insert( NodeIndex, Result );
        Inc( NodeIndex );
      end
      else
        NodeIndex   := RootNode.ChildNodes.IndexOf( Result ) + 1;
    end;

  var
    I               : Integer;
    Item            : TStartParamBase;
    RootNode        : IXMLNode;
  begin
    var LFileName   := ExpandFileName( AFileName );
    RequireFileAsRead( LFileName );

    if FXmlDoc = nil then
      RequireXmlDoc;
    RootNode        := FXmlDoc.DocumentElement;

    if FActiveParamName <> '' then
      RootNode.Attributes[ 'ActiveParam' ] := FActiveParamName
    else
      RootNode.Attributes[ 'ActiveParam' ] := Null;

    NodeIndex       := 0;
    for I := 0 to Count - 1 do
    begin
      Item          := Items[ I ];
      if Item.FKeepAsFound then
        Continue; // it has its element, which holds more than the entry does
      if Item is TStartParamInclude then
        Item.SaveToXml( GetItemNode( RootNode, Item, 'Include' ) )
      else if Item is TStartParamMacro then
        Item.SaveToXml( GetItemNode( RootNode, Item, 'Macro' ) )
      else if Item is TStartParam then
        Item.SaveToXml( GetItemNode( RootNode, Item, 'Param' ) );
    end;

    var LTempName   := TempFileNameFor( LFileName );
    try
      FXmlDoc.SaveToFile( LTempName );
    except
      System.SysUtils.DeleteFile( LTempName );
      raise;
    end;
    // Of the temporary file, whose time and size the move keeps: certain to describe what was written here
    var LWritten    := TFileSnapshot.Take( LTempName );
    ReplaceFileAtomically( LTempName, LFileName );
    FFileName       := LFileName;
    FSeen           := LWritten;
    FLoaded         := True;
    FModified       := False;
  end;

  procedure TStartParamList.DeleteNode( Node: IXMLNode );

    function IsBlankString( const S: string ): Boolean;
    var
      I             : Integer;
    begin
      Result        := False;
      for I := 1 to Length( S ) do
        if S[ I ] > #32 then
          Exit;
      Result        := True;
    end;

  var
    ParentNode      : IXMLNode;
    Index           : Integer;
  begin
    ParentNode      := Node.ParentNode;
    Index           := ParentNode.ChildNodes.IndexOf( Node );
    if Index <> -1 then
    begin
      ParentNode.ChildNodes.Delete( Index );

      // delete the indention
      if Index - 1 >= 0 then
        if ( ParentNode.ChildNodes.Get( Index - 1 ).NodeType = ntText ) and
          IsBlankString( ParentNode.ChildNodes.Get( Index - 1 ).Text ) then
          ParentNode.ChildNodes.Delete( Index - 1 );

      // delete the line break and parent indention
      if Index - 2 >= 0 then
        if ( ParentNode.ChildNodes.Get( Index - 2 ).NodeType = ntText ) and
          IsBlankString( ParentNode.ChildNodes.Get( Index - 2 ).Text ) then
          ParentNode.ChildNodes.Delete( Index - 2 );
      // if the section is empty we still have a linebreak + parent indention
      if ( ParentNode.ChildNodes.Count = 1 ) and ( ParentNode.ChildNodes.Get( 0 ).NodeType = ntText ) and
        IsBlankString( ParentNode.ChildNodes.Get( 0 ).Text ) then
        ParentNode.ChildNodes.Clear;
    end;
  end;

  procedure TStartParamList.SetActiveParamName( const AValue: string );
  begin
    if AValue <> FActiveParamName then
    begin
      FActiveParamName := AValue;
      MarkModified;
    end;
  end;

  function TStartParamList.Add( AItem: TStartParamBase ): TStartParamBase;
  begin
    Result          := AItem;
    FItems.Add( Result );
  end;

  function TStartParamList.AddInclude( const AIncludeFileName: string;
    AForceInclude: Boolean ): TStartParamInclude;
  var
    ParamList       : TStartParamList;
  begin
    ParamList       := FindIncludeParamList( AIncludeFileName );
    Result          := nil;
    if ParamList <> nil then
      Result        := ParamList.Parent;
    if Result = nil then
      Result        := Add( TStartParamInclude.Create( Self ) ) as TStartParamInclude;
    Result.FileName := AIncludeFileName;
    Result.Force    := AForceInclude;
  end;

  function NewParamFileText( const ALocalFile: Boolean ): string;
  const
    // The first lines of either file.
    cStart          = '<?xml version="1.0" encoding="utf-8"?>' + sLineBreak +
      '<StartParameters>' + sLineBreak;
    // What a .params file explains, as a comment.
    cHelp           = '<!--' + sLineBreak +
      '' + sLineBreak +
      'Predefined Macros:' + sLineBreak +
      '  $(ParamFileName)      Full Filename of the *.params file' + sLineBreak +
      '  $(ParamFilePath)      Directory of the *.params file' + sLineBreak +
      '  $(Year)               Current year' + sLineBreak +
      '  $(Month)              Current month' + sLineBreak +
      '  $(Day)                Current day' + sLineBreak +
      '  $(MonthShortName)     Short name (3 characters) of the current month (local settings)' + sLineBreak +
      '  $(MonthName)          Full name of the current month (local settings)' + sLineBreak +
      '  $(LastMonthShortName) Short name (3 characters) of the last month (local settings)' + sLineBreak +
      '  $(LastMonthName)      Full name of the last month (local settings)' + sLineBreak +
      '  $(LastYear)           Last year' + sLineBreak +
      '' + sLineBreak +
      '  $(ParamFileName)      => projectpath\project.param' + sLineBreak +
      '  $(ParamFilePath)      => projectpath\' + sLineBreak +
      '  $(Year)               => 2011' + sLineBreak +
      '  $(Month)              => 12' + sLineBreak +
      '  $(Day)                => 19' + sLineBreak +
      '  $(MonthShortName)     => Dec' + sLineBreak +
      '  $(MonthName)          => December' + sLineBreak +
      '  $(LastMonthShortName) => Nov' + sLineBreak +
      '  $(LastMonthName)      => November' + sLineBreak +
      '  $(LastYear)           => 2010' + sLineBreak +
      '' + sLineBreak +
      '' + sLineBreak +
      'Include, Macro and Param can have a "Condition" attribute:' + sLineBreak +
      '  <Macro Name="DB" Condition=" exists(''$(ParamFileName).local'') and true ">value</Macro>' + sLineBreak +
      '  <Macro Name="DB" Condition=" ''$(DB)'' == '''' ">value</Macro>' + sLineBreak +
      'Available condition functions:' + sLineBreak +
      '  Exists(''filename'')   returns true if the file exists' + sLineBreak +
      '' + sLineBreak +
      'Include-Tag attributes:' + sLineBreak +
      '  File:        File that should be included' + sLineBreak +
      '  [Force]:     true : Shows an error message if the file doesn''t exist.' + sLineBreak +
      '               false: Ignore missing files' + sLineBreak +
      '  [Condition]: Include the file only if the condition evaluates to true' + sLineBreak +
      '' + sLineBreak +
      '  <Include File="$(ParamFileName).local" />' + sLineBreak +
      '' + sLineBreak +
      'Macro-Tag attributes (value):' + sLineBreak +
      '  Name:        Name of the macro that is used in $(name)' + sLineBreak +
      '  [Condition]: Set macro only if the condition evaluates to true' + sLineBreak +
      '' + sLineBreak +
      '  <Macro Name="MacroName" Condition=" ''$(MacroName)'' == '''' ">Default</Macro>' + sLineBreak +
      '' + sLineBreak +
      'Macro-Tag attributes (load from file):' + sLineBreak +
      '  Name:        Name of the macro that is used in $(name)' + sLineBreak +
      '  FromFile:    File that contains the macro value' + sLineBreak +
      '  [Line]:      Line number of the line that should be the macro value (1..LineCount).' + sLineBreak +
      '               A line number less than 1 means the whole file is the value' + sLineBreak +
      '  [RegEx]:     Regular expression that is applied to the content of the file or line.' + sLineBreak +
      '  [Condition]: Set macro only if the condition evaluates to true' + sLineBreak +
      '' + sLineBreak +
      '  <Macro Name="PASSWORD" FromFile="$(ParamFilePath)\Passwords.txt" Line="4" RegEx="&quot;[A-Z]*&quot;"/>' + sLineBreak +
      '' + sLineBreak +
      '-->' + sLineBreak +
      '' + sLineBreak +
      '' + sLineBreak;
    // What either file shows as an example.
    cSample         = '  <Macro Name="DB">MyDB</Macro>' + sLineBreak +
      '  <Macro Name="PASSWORD" FromFile="C:\Somewhere\Password.txt" Line="4" RegEx="&quot;[A-Z]*&quot;"/>' + sLineBreak +
      '' + sLineBreak +
      '  <!--<Param Name="User@MyDB">-d $(DB) -u admin -p $(PASSWORD)</Param>-->' + sLineBreak;
    // The line that names the personal file.
    cInclude        = '' + sLineBreak +
      '  <Include File="$(ParamFileName).local" />' + sLineBreak;
    // The last line.
    cEnd            = '</StartParameters>' + sLineBreak;
  begin
    if ALocalFile then
      Result        := cStart + cSample + cEnd
    else
      Result        := cStart + cHelp + cSample + cInclude + cEnd;
  end;

  { TProjectStartParams }

  constructor TProjectStartParams.Create;
  begin
    inherited Create;
    FParameters     := TStartParamList.Create( nil );
  end;

  destructor TProjectStartParams.Destroy;
  begin
    FParameters.Free;
    inherited Destroy;
  end;

  function TProjectStartParams.FindLocal: TStartParamList;
  begin
    for var I := 0 to FParameters.Count - 1 do
      if FParameters[ I ] is TStartParamInclude then
      begin
        Result      := TStartParamInclude( FParameters[ I ] ).StartParamList;
        if SameFileName( Result.FileName, FParameters.FileName + sLocalFileExt ) then
          Exit;
      end;
    Result          := nil;
  end;

  function TProjectStartParams.GetSelectedName: string;
  begin
    var LLocal      := FindLocal;
    if LLocal = nil then
      Result        := ''
    else
      Result        := LLocal.ActiveParamName;
  end;

  function TProjectStartParams.GetStoredName: string;
  begin
    var LLocal      := FindLocal;
    if LLocal = nil then
      Result        := ''
    else
      Result        := LLocal.FActiveParamName;
  end;

  procedure TProjectStartParams.Refresh( const AParamFileName: string );
  begin
    try
      if SameFileName( ExpandFileName( AParamFileName ), FParameters.FileName ) then
        FParameters.Reload
      else
        FParameters.Open( AParamFileName );
    finally
      // The .params file may lack the Include of the .local file ( or not exist ): it is added here, read like any
      // other, and written to the .params file with the first choice.  Also when another file it includes failed.
      if FParameters.FLoaded and ( FindLocal = nil ) then
      begin
        var LInclude := FParameters.AddInclude( sLocalIncludeFileName, False );
        LInclude.StartParamList.Open( LInclude.ResolvedFileName );
      end;
    end;
  end;

  function TProjectStartParams.IsBeingEdited( const AFileName: string ): Boolean;
  begin
    Result          := Assigned( FHasUnsavedEdits ) and FHasUnsavedEdits( AFileName );
  end;

  function TProjectStartParams.OnlyAnotherIncludeFailed: Boolean;
  begin
    var LLocal      := FindLocal;
    Result          := FParameters.FLoaded and ( LLocal <> nil ) and LLocal.FLoaded and ( not FParameters.IsCurrent );
  end;

  procedure TProjectStartParams.Select( const AParamFileName, AName: string );
  begin
    FWrittenFiles   := nil;
    try
      Refresh( AParamFileName );
    except
      on EStartParameterError do
        if not OnlyAnotherIncludeFailed then
          raise;
    end;
    if ( AName <> '' ) and ( FParameters.FindParam( AName ) = nil ) then
      Exit;
    var LLocal      := FindLocal;
    // Before the choice changes: the saved edits would undo it later, or it would undo them
    if IsBeingEdited( LLocal.FileName ) then
      raise EStartParameterError.CreateResFmt( @RsFileBeingEdited, [ LLocal.FileName ] );
    LLocal.ActiveParamName := AName;
    // What this writes does not make a problem that was already reported for these files a new one
    var LReported   := ( FReportedProblem <> '' ) and ( FReportedFiles = FParameters.DiskSignature );
    try
      Save;
    finally
      if LReported then
        FReportedFiles := FParameters.DiskSignature;
    end;
  end;

  procedure TProjectStartParams.Save;
  begin
    var LLocal      := FindLocal;
    if LLocal.Modified then
    begin
      if ( LLocal.Count > 0 ) or ( LLocal.FActiveParamName <> '' ) or LLocal.HasForeignContent then
      begin
        LLocal.Save;
        FWrittenFiles := [ LLocal.FileName ];
      end
      else
        LLocal.DeleteSavedFile;
    end;
    if not FParameters.Modified then
      Exit;
    // After the .local file: its Include was added by Refresh.  Only that is lost when the .params file is read-only
    // ( version control, say ), and Refresh adds it again each time, so the choice is kept: say so, once.
    var LProblem    := '';
    if IsBeingEdited( FParameters.FileName ) then
      LProblem      := RsParamsFileBeingEdited
    else
      try
        FParameters.Save;
        FWrittenFiles := FWrittenFiles + [ FParameters.FileName ];
        FReportedInclude := '';
      except
        on E: EInOutError do
          LProblem  := E.Message;
        on E: EOSError do
          LProblem  := E.Message;
      end;
    if ( LProblem <> '' ) and ( not SameFileName( FReportedInclude, FParameters.FileName ) ) then
    begin
      FReportedInclude := FParameters.FileName;
      raise EStartParameterIncludeError.CreateResFmt( @RsIncludeNotSaved, [ LLocal.FileName, FParameters.FileName, LProblem ] );
    end;
  end;

  procedure TProjectStartParams.RequireConditions;
  begin
    var LProblems   := FParameters.ConditionProblems;
    if LProblems <> nil then
      raise EStartParameterError.CreateResFmt( @RsConditionProblems, [ string.Join( sLineBreak, LProblems ) ] );
  end;

  function TProjectStartParams.ChoiceUnavailable: Boolean;
  begin
    var LLocal      := FindLocal;
    Result          := ( LLocal = nil ) or ( not LLocal.FLoaded ) or ( ( StoredName <> '' ) and ( SelectedName = '' ) );
  end;

  function TProjectStartParams.IsNewProblem( const AMessage: string ): Boolean;
  begin
    var LFiles      := FParameters.DiskSignature;
    Result          := ( AMessage <> FReportedProblem ) or ( LFiles <> FReportedFiles );
    FReportedProblem := AMessage;
    FReportedFiles  := LFiles;
  end;

  procedure TProjectStartParams.NoProblem;
  begin
    FReportedProblem := '';
  end;

end.
