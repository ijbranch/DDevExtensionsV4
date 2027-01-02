{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Code Template Wizard, by Jeremy North ( JED    *}
{* Software ).  Written anew for Plus Pack ( PP.CodeTemplate ), a later       *}
{* project, and moved here in 4.9.4; no code of XE Plus Pack's is used.       *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Code Template Wizard's rules, free of <c>ToolsAPI</c> and tested: the IDE's code template XML written and read
/// back ( with the RTL's <c>Xml.XMLDoc</c> on the Omni XML DOM, which needs no COM ), the checks a template passes
/// before it is written ( required fields, the file name, the points ), the delimiter change, the folder an installed
/// template goes to and the question asked before a file is written over, and the details remembered between runs.
/// </summary>
unit CodeTemplateCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils;

const
  /// <summary>The namespace of the IDE's code template files.</summary>
  cCodeTemplateNamespace = 'http://schemas.borland.com/Delphi/2005/codetemplates';
  /// <summary>The delimiter a new template marks its points with, as the IDE's own templates do.</summary>
  cDefaultDelimiter = '|';
  /// <summary>The template languages the wizard offers ( XE Plus Pack's C#, VB, J#, C, IDL, IDE and
  /// PHP are dropped ).  A template loaded in another language keeps it.</summary>
  cTemplateLanguages: array[ 0..6 ] of string = ( 'Delphi', 'HTML', 'XML', 'SQL', 'JavaScript', 'CSS', 'INI' );
  /// <summary>The code contexts a template may name, as XE Plus Pack offered them.  A template may name none, as
  /// some of the IDE's own do.</summary>
  cCodeContexts: array[ 0..10 ] of string = ( 'any', 'comment', 'decl', 'file', 'memberdecl', 'methodbody',
    'methoddecl', 'none', 'page', 'stringliteral', 'typedecl' );
  /// <summary>The one script language the wizard offers.</summary>
  cScriptLanguageDelphi = 'Delphi';
  /// <summary>The Delphi script functions the Scripts page inserts: XE Plus Pack's five and InvokeCodeCompletion,
  /// which Delphi 13's own templates use most.</summary>
  cDelphiScriptFunctions: array[ 0..5 ] of string = ( 'InvokeClassCompletion;', 'InvokeCodeCompletion;',
    'PopulateCase();', 'DeclareVariable();', 'RemoveTemplate;', 'ValidateForTemplate;' );
  /// <summary>The points every template may use without declaring them: the caret's place, an indent and the
  /// selected text ( surround templates ).</summary>
  cBuiltInPoints: array[ 0..2 ] of string = ( 'end', '*', 'selected' );
  /// <summary>The extension the IDE reads code templates from; it reads no other.</summary>
  cTemplateExtension = '.xml';

type
  /// <summary>Raised when a file is not a code template or cannot be read or written; its message names the file
  /// and says why, in words a user can act on.</summary>
  ECodeTemplateError = class( Exception );

  /// <summary>When the IDE offers a template.</summary>
  TCodeTemplateInvoke = (
    /// <summary><c>auto</c>: as the template's name is typed.</summary>
    ctiAuto,
    /// <summary><c>manual</c>: only when asked for ( Ctrl+J ).</summary>
    ctiManual,
    /// <summary><c>none</c>: never by name ( a surround template, chosen from the menu ).</summary>
    ctiNone,
    /// <summary>As the file had it: no <c>invoke</c> at all, or a value the wizard does not know, kept in
    /// <see cref="TCodeTemplate.InvokeAsRead"/> and written back unchanged.</summary>
    ctiAsRead );

  /// <summary>The moments a script runs.</summary>
  TScriptEvent = (
    /// <summary><c>onenter</c>: on entering the point or template.</summary>
    seEnter,
    /// <summary><c>onleave</c>: on leaving it.</summary>
    seLeave,
    /// <summary><c>onvalidate</c>: when the template is checked before it is inserted.</summary>
    seValidate,
    /// <summary><c>onexit</c>: when the template is left.</summary>
    seExit );

  /// <summary>A set of script moments.</summary>
  TScriptEvents = set of TScriptEvent;

  /// <summary>A script of a template or of one of its points.</summary>
  TCodeTemplateScript = record
    /// <summary>The script's language, such as <c>Delphi</c>.</summary>
    Language: string;
    /// <summary>The moments whose attribute is <c>true</c>.</summary>
    Events: TScriptEvents;
    /// <summary>The moments whose attribute the file states, true or false.  An attribute left out keeps the IDE's
    /// own default, which is not always false, so a script read from a file is written back with the same
    /// attributes it had.</summary>
    Stated: TScriptEvents;
    /// <summary>The script's text.</summary>
    Text: string;
    /// <summary>A script made in the wizard, which states all four moments, as XE Plus Pack did.</summary>
    /// <param name="ALanguage">The script's language.</param>
    /// <param name="AText">The script's text.</param>
    /// <param name="AEvents">The moments it runs at.</param>
    /// <returns>The script.</returns>
    class function New( const ALanguage, AText: string; const AEvents: TScriptEvents ): TCodeTemplateScript; static;
    /// <summary>The script on one line, for a list: its language, its moments and its text.</summary>
    /// <returns>Such as <c>Delphi [leave] - DeclareVariable(|i|);</c>.</returns>
    function Summary: string;
  end;

  /// <summary>A template's point: a place the caret jumps to, with the text first put there.</summary>
  TCodeTemplatePoint = record
    /// <summary>The point's name, as the code refers to it between delimiters.</summary>
    Name: string;
    /// <summary>The text the point starts with.</summary>
    Text: string;
    /// <summary>The hint shown at the point.</summary>
    Hint: string;
    /// <summary>Whether the point's text can be edited ( the IDE's default when the file does not say ).</summary>
    Editable: Boolean;
    /// <summary>Whether the point is the one the caret starts at ( <c>default</c> ).</summary>
    IsDefault: Boolean;
    /// <summary>The point's own scripts.  The wizard does not edit these ( declined, ledger ); it keeps those a file
    /// had.</summary>
    Scripts: TArray<TCodeTemplateScript>;
    /// <summary>A point made in the wizard.</summary>
    /// <param name="AName">The point's name.</param>
    /// <param name="AText">Its starting text.</param>
    /// <param name="AHint">Its hint.</param>
    /// <param name="AEditable">Whether its text can be edited.</param>
    /// <param name="AIsDefault">Whether the caret starts at it.</param>
    /// <returns>The point, with no scripts.</returns>
    class function New( const AName, AText, AHint: string; const AEditable, AIsDefault: Boolean ): TCodeTemplatePoint;
      static;
  end;

  /// <summary>One code template, as the IDE's <c>codetemplate</c> XML holds it.</summary>
  TCodeTemplate = record
    /// <summary>The name the template is invoked by.</summary>
    Name: string;
    /// <summary>The template's author.</summary>
    Author: string;
    /// <summary>What the template does, as the IDE lists it.</summary>
    Description: string;
    /// <summary>Whether the template surrounds the selected text.</summary>
    Surround: Boolean;
    /// <summary>Whether the template's points are edited in place.</summary>
    Inplace: Boolean;
    /// <summary>When the IDE offers the template.</summary>
    Invoke: TCodeTemplateInvoke;
    /// <summary>With <see cref="Invoke"/> <c>ctiAsRead</c>: the file's own <c>invoke</c> value, written back as it
    /// is; empty for none, when no <c>invoke</c> is written.</summary>
    InvokeAsRead: string;
    /// <summary>The language of the template's code, such as <c>Delphi</c>.</summary>
    Language: string;
    /// <summary>Where in the code the template applies, such as <c>methodbody</c>; empty for none stated.</summary>
    Context: string;
    /// <summary>The text that marks a point's name in the code, before and after it.</summary>
    Delimiter: string;
    /// <summary>The template's code, with its points between delimiters.</summary>
    Code: string;
    /// <summary>The template's points, in the file's order.</summary>
    Points: TArray<TCodeTemplatePoint>;
    /// <summary>The template's own scripts, in the file's order.</summary>
    Scripts: TArray<TCodeTemplateScript>;
    /// <summary>An empty template with the wizard's defaults: Delphi, the <c>|</c> delimiter, invoked manually.
    /// </summary>
    /// <returns>The template.</returns>
    class function New: TCodeTemplate; static;
    /// <summary>A point's name as the code holds it.</summary>
    /// <param name="APointName">The point's name.</param>
    /// <returns>The name between two delimiters.</returns>
    function PointToken( const APointName: string ): string;
    /// <summary>Finds a point by name, without regard to case.</summary>
    /// <param name="APointName">The point's name.</param>
    /// <returns>Its index in <see cref="Points"/>, or -1.</returns>
    function IndexOfPoint( const APointName: string ): Integer;
  end;

  /// <summary>The Code Template Wizard's remembered details, stored by the feature's <c>TPluginConfig</c> ( its
  /// published <c>Author</c> and <c>Folder</c> ) in DDevExtensions' settings file.</summary>
  TCodeTemplateWizardSettings = record
  private
    /// <summary>Backing field for <see cref="Author"/>.</summary>
    FAuthor: string;
    /// <summary>Backing field for <see cref="Folder"/>.</summary>
    FFolder: string;
    /// <summary>Setter for <see cref="Author"/>: trimmed.</summary>
    /// <param name="AValue">The author.</param>
    procedure SetAuthor( const AValue: string );
    /// <summary>Setter for <see cref="Folder"/>: trimmed, without a trailing separator ( a root such as <c>C:\</c>
    /// keeps its own ).</summary>
    /// <param name="AValue">The folder.</param>
    procedure SetFolder( const AValue: string );
  public
    /// <summary>The settings a first run starts with: no author and no folder.</summary>
    /// <returns>The settings.</returns>
    class function Defaults: TCodeTemplateWizardSettings; static;
    /// <summary>The author last used; trimmed as it is set.</summary>
    property Author: string read FAuthor write SetAuthor;
    /// <summary>The folder last saved to; trimmed, without a trailing separator, as it is set.</summary>
    property Folder: string read FFolder write SetFolder;
  end;

  /// <summary>What writing a template to its target needs first.</summary>
  TCodeTemplateWriteDecision = (
    /// <summary>Write: nothing is there, or it is the file being edited, and no loss is left to agree to.</summary>
    twdWrite,
    /// <summary>Ask before replacing: another template file is already there.</summary>
    twdAskReplace,
    /// <summary>Ask before writing: the edited file holds things the wizard does not keep.</summary>
    twdAskDrop,
    /// <summary>Ask before writing: the edited file has changed on disk since it was read.</summary>
    twdAskChanged );

/// <summary>Whether two templates hold the same: every field, point and script, in order.</summary>
/// <param name="A">One template.</param>
/// <param name="B">The other.</param>
/// <returns>True when they are the same.</returns>
function SameCodeTemplate( const A, B: TCodeTemplate ): Boolean;

/// <summary>The file name a template is written as: the name given, trimmed, with <c>.xml</c> added unless it
/// already ends so ( any case ): the IDE reads only <c>.xml</c> files, and a name such as <c>TList.Add</c> would
/// otherwise keep <c>.Add</c> as its extension.</summary>
/// <param name="AFileName">The name typed, or the template's name.</param>
/// <returns>The file name; empty for an empty name.</returns>
function CodeTemplateFileName( const AFileName: string ): string;

/// <summary>Why a file name cannot name a template file, checked in this order: empty, a folder in it ( <c>\</c> or
/// <c>/</c> ), a character Windows refuses in a file name ( <c>&lt; &gt; : " | ? *</c> and the control characters ),
/// an ending Windows drops ( a dot or a space ), no name before <c>.xml</c>, a name Windows keeps for a device
/// ( <c>CON</c>, <c>NUL</c>, <c>COM1</c> and the like, any case, with any extension ), or not ending in <c>.xml</c>.
/// </summary>
/// <param name="AFileName">The file name, already passed through <see cref="CodeTemplateFileName"/>.</param>
/// <returns>The reason, naming the file name; empty when it is accepted.</returns>
function CodeTemplateFileNameProblem( const AFileName: string ): string;

/// <summary>Whether a file name is one Windows keeps for a device: <c>CON</c>, <c>PRN</c>, <c>AUX</c>, <c>NUL</c>,
/// <c>COM1</c> to <c>COM9</c> or <c>LPT1</c> to <c>LPT9</c>, in any case, with or without an extension ( the part
/// before the first dot decides ).  The Debug Visualizer Wizard uses it too.</summary>
/// <param name="AFileName">The file name, without a folder.</param>
/// <returns>True when it is.</returns>
function IsDeviceName( const AFileName: string ): Boolean;

/// <summary>Whether a folder is absolute: a drive and a root ( <c>C:\...</c> ) or a share ( <c>\\server\...</c> ).  A
/// relative folder would be resolved against whatever the IDE's current folder happens to be.</summary>
/// <param name="AFolder">The folder.</param>
/// <returns>True when it is absolute.</returns>
function IsAbsoluteFolder( const AFolder: string ): Boolean;

/// <summary>Says why a folder cannot take a template: empty, not absolute ( see <see cref="IsAbsoluteFolder"/> ), a
/// character no folder name may hold ( a control character, <c>&lt; &gt; " | ? *</c>, or a colon anywhere but after
/// the drive letter ), or longer than the 247 characters Windows allows a folder.</summary>
/// <param name="AFolder">The folder, as typed; it is trimmed.</param>
/// <returns>The reason, naming the folder; empty when it is accepted.</returns>
function CodeTemplateFolderProblem( const AFolder: string ): string;

/// <summary>Refuses a folder <see cref="CodeTemplateFolderProblem"/> refuses, before any path routine sees it ( they
/// raise argument, not-supported and path-too-long exceptions of their own ).</summary>
/// <param name="AFolder">The folder, as typed.</param>
/// <exception cref="ECodeTemplateError">The folder is refused; the message says why.</exception>
procedure CheckCodeTemplateFolder( const AFolder: string );

/// <summary>The language a template names, as the wizard spells it, when it is one of
/// <see cref="cTemplateLanguages"/> ( compared without regard to case, trimmed ).  Only such a language names a
/// folder: anything else from a file ( <c>..\..</c>, a full path, a character no folder may hold ) never does.
/// </summary>
/// <param name="ALanguage">The language.</param>
/// <returns>The known language; empty when it is not one.</returns>
function KnownTemplateLanguage( const ALanguage: string ): string;

/// <summary>The problems <see cref="CodeTemplateProblems"/> lists that the wizard's Details page puts right: the name,
/// author, description, file name and folder.  The rest are the Code page's.</summary>
/// <param name="ATemplate">The template.</param>
/// <param name="AFileName">The file name, as typed.</param>
/// <param name="AFolder">The folder it is to be saved to.</param>
/// <param name="AFolderNeeded">Whether a folder is needed.</param>
/// <returns>One line per problem, empty when there is none.</returns>
function CodeTemplateDetailsProblems( const ATemplate: TCodeTemplate; const AFileName, AFolder: string;
  const AFolderNeeded: Boolean ): TArray<string>;

/// <summary>Lists what a template still needs before it can be written: XE Plus Pack's required fields ( name,
/// author, description, file name, folder, language, delimiter ) and its code, a file name
/// <see cref="CodeTemplateFileNameProblem"/> accepts once <c>.xml</c> is added, a folder
/// <see cref="CodeTemplateFolderProblem"/> accepts, a language of <see cref="cTemplateLanguages"/>, and points with
/// names, unique and free of the delimiter.</summary>
/// <param name="ATemplate">The template.</param>
/// <param name="AFileName">The file name it is to be written as, without a folder, as typed.</param>
/// <param name="AFolder">The folder it is to be saved to.</param>
/// <param name="AFolderNeeded">Whether a folder is needed: not when the template is installed, which writes it to
/// the IDE's own folder.</param>
/// <returns>One line per problem, empty when there is none.</returns>
function CodeTemplateProblems( const ATemplate: TCodeTemplate; const AFileName, AFolder: string;
  const AFolderNeeded: Boolean ): TArray<string>;

/// <summary>Changes the delimiter of a template's code, rewriting only point tokens: the old delimiter, the name of
/// a point the template declares or of a point every template has ( <c>end</c>, <c>*</c>, <c>selected</c> ), the old
/// delimiter again.  Any other occurrence of the old delimiter is left alone.  Refused when the new delimiter is
/// empty or already appears in the code outside the point tokens, where the IDE would read it as a point.</summary>
/// <param name="ACode">The code.</param>
/// <param name="AOld">The delimiter the code uses now; empty when it had none, so no token is rewritten.</param>
/// <param name="ANew">The delimiter wanted.</param>
/// <param name="APointNames">The names of the template's own points.</param>
/// <param name="ANewCode">The code with its tokens rewritten; the code unchanged when refused.</param>
/// <param name="AProblem">Why it was refused; empty when it was not.</param>
/// <returns>True when the delimiter can change.</returns>
function ChangeDelimiter( const ACode, AOld, ANew: string; const APointNames: TArray<string>; out ANewCode: string;
  out AProblem: string ): Boolean;

/// <summary>Counts the template's scripts, its points' own included, that name a point between delimiters, such as
/// <c>DeclareVariable(|index|);</c>.  The wizard does not rewrite them when the delimiter changes: the IDE does not
/// document which delimiter its script engine reads, so the user is told to check them.</summary>
/// <param name="ATemplate">The template, with the delimiter the scripts were written for.</param>
/// <returns>The number of scripts.</returns>
function CountScriptsNamingPoints( const ATemplate: TCodeTemplate ): Integer;

/// <summary>The folder Delphi 13 reads a user's code templates in one language from:
/// <c>Documents\Embarcadero\Studio\code_templates\&lt;Language&gt;</c>.</summary>
/// <param name="ADocumentsFolder">The user's Documents folder.</param>
/// <param name="ALanguage">The template's language, which names the folder: one of <see cref="cTemplateLanguages"/>,
/// any case.</param>
/// <returns>The folder; it need not exist yet.</returns>
/// <exception cref="ECodeTemplateError">The language is not one of <see cref="cTemplateLanguages"/> ( empty
/// included ).</exception>
function UserCodeTemplatesFolder( const ADocumentsFolder, ALanguage: string ): string;

/// <summary>The full path a template is written to: in the IDE's folder for its language when installed, else in
/// the folder chosen, as <see cref="CodeTemplateFileName"/> names it.</summary>
/// <param name="AInstall">True to install, False to save to <paramref name="AFolder"/>.</param>
/// <param name="ADocumentsFolder">The user's Documents folder ( installing ).</param>
/// <param name="ALanguage">The template's language ( installing ).</param>
/// <param name="AFolder">The folder chosen ( saving ).</param>
/// <param name="AFileName">The file name as typed.</param>
/// <returns>The full path.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The file name is refused by
/// <see cref="CodeTemplateFileNameProblem"/> ( the wizard checks it first, so this is a defect ).</exception>
/// <exception cref="ECodeTemplateError">Installing with a language that is not one of
/// <see cref="cTemplateLanguages"/>, saving to a folder <see cref="CodeTemplateFolderProblem"/> refuses, or a path
/// longer than the 259 characters Windows allows.</exception>
function CodeTemplateTarget( const AInstall: Boolean; const ADocumentsFolder, ALanguage, AFolder,
  AFileName: string ): string;

/// <summary>What writing to a target needs first: a different file already there is replaced only when the user says
/// so ( installing or saving alike ); the edited file is written over without asking, unless it has changed on disk since
/// it was read.  When the edited file holds things the wizard does not keep, the user agrees to that first, wherever the
/// template is written: ask, then call again.</summary>
/// <param name="ATarget">The full path to be written.</param>
/// <param name="AEditedFile">The full path of the file being edited; empty for a new template.</param>
/// <param name="ATargetExists">Whether a file is at <paramref name="ATarget"/>.</param>
/// <param name="ADroppedCount">How many things the edited file holds that the wizard does not keep.</param>
/// <param name="ADropAccepted">Whether the user has already agreed to drop them.</param>
/// <param name="AEditedChanged">Whether the edited file has changed on disk since it was read.</param>
/// <returns>The decision.</returns>
function CodeTemplateWriteDecision( const ATarget, AEditedFile: string; const ATargetExists: Boolean;
  const ADroppedCount: Integer; const ADropAccepted, AEditedChanged: Boolean ): TCodeTemplateWriteDecision;

/// <summary>The details to remember after a template is written: only for a new template ( an edited one's author
/// and folder, the IDE's own say, are not the user's choices ); the folder only when the template was saved to it,
/// since Install writes to the IDE's folder and keeps the one remembered.</summary>
/// <param name="APrevious">The details remembered now.</param>
/// <param name="AAuthor">The template's author.</param>
/// <param name="AFolder">The folder on the Details page.</param>
/// <param name="AInstalled">Whether the template was installed rather than saved.</param>
/// <param name="AEdited">Whether an existing file was edited.</param>
/// <param name="ARemember">Set True when the result is to be stored.</param>
/// <returns>The details to store; <paramref name="APrevious"/> when nothing is.</returns>
function RememberedSettings( const APrevious: TCodeTemplateWizardSettings; const AAuthor, AFolder: string;
  const AInstalled, AEdited: Boolean; out ARemember: Boolean ): TCodeTemplateWizardSettings;

/// <summary>Adds a point.  A template starts the caret at one point, so a new one marked as the start takes the mark from
/// the others.</summary>
/// <param name="APoints">The points.</param>
/// <param name="APoint">The one to add, last.</param>
/// <returns>The points with it.</returns>
function WithPoint( const APoints: TArray<TCodeTemplatePoint>; const APoint: TCodeTemplatePoint ):
  TArray<TCodeTemplatePoint>;

/// <summary>Why the New Point dialog refuses a point's name, checked in this order: a blank name, a name holding the
/// template's delimiter, one of the points every template has ( <c>end</c>, <c>*</c>, <c>selected</c>, any case ), or
/// a name the template already has ( any case ).</summary>
/// <param name="ATemplate">The template the point is for.</param>
/// <param name="AName">The name as typed; it is trimmed first.</param>
/// <returns>The reason, as the dialog shows it; empty when the name is accepted.</returns>
function NewPointProblem( const ATemplate: TCodeTemplate; const AName: string ): string;

/// <summary>Writes a template as the IDE's code template XML: UTF-8, its code in a CDATA section ( a <c>]]&gt;</c>
/// in it split across two ), its text and attributes escaped.  Only what the template holds is written: a point's
/// <c>editable</c> only when false, <c>default</c>, <c>surround</c> and <c>inplace</c> only when true, a script's
/// moments as it states them, and no <c>context</c> when it has none.</summary>
/// <param name="ATemplate">The template.</param>
/// <returns>The XML.</returns>
/// <exception cref="ECodeTemplateError">A text holds a character XML cannot hold: a control character, a lone
/// surrogate, U+FFFE or U+FFFF.</exception>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">The template's invoke kind is out of range ( a
/// defect ).</exception>
function CodeTemplateToXml( const ATemplate: TCodeTemplate ): string;

/// <summary>Reads a template from code template XML.  The name, description and author are trimmed; a point's text
/// and hint and a script's text are kept as they stand, their spaces included.  Line breaks are made CR LF; the code
/// is the CDATA as it stands.</summary>
/// <param name="AXml">The XML.</param>
/// <param name="ASource">What the XML came from, to name it in an error, such as its file name.</param>
/// <returns>The template.</returns>
/// <exception cref="ECodeTemplateError">The XML cannot be parsed, its root is not <c>codetemplate</c>, or it has
/// no <c>template</c>.</exception>
function ParseCodeTemplate( const AXml, ASource: string ): TCodeTemplate; overload;

/// <summary>Reads a template from code template XML, and lists what the file holds that the wizard does not keep,
/// so that writing over the file can say what it will drop.</summary>
/// <param name="AXml">The XML.</param>
/// <param name="ASource">What the XML came from, to name it in an error.</param>
/// <param name="ADropped">One line per thing not kept: an unknown element or attribute, a comment, a second
/// template.</param>
/// <returns>The template.</returns>
/// <exception cref="ECodeTemplateError">The XML cannot be parsed, its root is not <c>codetemplate</c>, or it has
/// no <c>template</c>.</exception>
function ParseCodeTemplate( const AXml, ASource: string; out ADropped: TArray<string> ): TCodeTemplate; overload;

/// <summary>Reads a template from a file.</summary>
/// <param name="AFileName">The file.</param>
/// <returns>The template.</returns>
/// <exception cref="ECodeTemplateError">The file is missing or cannot be read, or is not a code template.
/// </exception>
function LoadCodeTemplate( const AFileName: string ): TCodeTemplate; overload;

/// <summary>Reads a template from a file, and lists what it holds that the wizard does not keep.</summary>
/// <param name="AFileName">The file.</param>
/// <param name="ADropped">One line per thing not kept.</param>
/// <returns>The template.</returns>
/// <exception cref="ECodeTemplateError">The file is missing or cannot be read, or is not a code template.
/// </exception>
function LoadCodeTemplate( const AFileName: string; out ADropped: TArray<string> ): TCodeTemplate; overload;

/// <summary>Writes a template to a file, making its folder when it is missing: to a file beside it first, then over
/// it, so a failed write never leaves half a template in place of the old one.</summary>
/// <param name="ATemplate">The template.</param>
/// <param name="AFileName">The file.</param>
/// <exception cref="ECodeTemplateError">The folder cannot be made or the file cannot be written ( read-only, locked,
/// a full disk ), or a text holds a control character.</exception>
procedure SaveCodeTemplate( const ATemplate: TCodeTemplate; const AFileName: string );

implementation

uses
  System.Classes, System.IOUtils, System.Variants, System.StrUtils, System.Win.ComObj,
  Winapi.Windows,
  Xml.xmldom, Xml.XMLIntf, Xml.XMLDoc, Xml.omnixmldom, AtomicFileReplace;

const
  /// <summary>The version of the template format, as the IDE's own files have it.</summary>
  cTemplateVersion  = '1.0.0';
  /// <summary>The <c>invoke</c> values the wizard knows, by kind.</summary>
  cInvokeNames: array[ ctiAuto..ctiNone ] of string = ( 'auto', 'manual', 'none' );
  /// <summary>The script attributes, by moment.</summary>
  cEventNames: array[ TScriptEvent ] of string = ( 'onenter', 'onleave', 'onvalidate', 'onexit' );
  /// <summary>The moments as a script's summary names them.</summary>
  cEventCaptions: array[ TScriptEvent ] of string = ( 'enter', 'leave', 'validate', 'exit' );
  /// <summary>The names Windows keeps for devices, refused as a file's base name with any extension.</summary>
  cReservedNames: array[ 0..21 ] of string = ( 'CON', 'PRN', 'AUX', 'NUL', 'COM1', 'COM2', 'COM3', 'COM4', 'COM5',
    'COM6', 'COM7', 'COM8', 'COM9', 'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9' );

{ TCodeTemplateScript }

class function TCodeTemplateScript.New( const ALanguage, AText: string;
  const AEvents: TScriptEvents ): TCodeTemplateScript;
begin

  Result.Language   := ALanguage;
  Result.Text       := AText;
  Result.Events     := AEvents;
  Result.Stated     := [ Low( TScriptEvent )..High( TScriptEvent ) ];

end;

function TCodeTemplateScript.Summary: string;
begin

  var sEvents       := '';
  for var eEvent := Low( TScriptEvent ) to High( TScriptEvent ) do
    if eEvent in Events then
    begin
      if sEvents <> '' then sEvents := sEvents + ', ';
      sEvents       := sEvents + cEventCaptions[ eEvent ];
    end;
  var sText         := Trim( StringReplace( StringReplace( Text, #13#10, '  ', [ rfReplaceAll ] ), #10, '  ',
    [ rfReplaceAll ] ) );
  Result            := Format( '%s [%s] - %s', [ Language, sEvents, sText ] );

end;

{ TCodeTemplatePoint }

class function TCodeTemplatePoint.New( const AName, AText, AHint: string;
  const AEditable, AIsDefault: Boolean ): TCodeTemplatePoint;
begin

  Result.Name       := AName;
  Result.Text       := AText;
  Result.Hint       := AHint;
  Result.Editable   := AEditable;
  Result.IsDefault  := AIsDefault;
  Result.Scripts    := nil;

end;

{ TCodeTemplate }

class function TCodeTemplate.New: TCodeTemplate;
begin

  Result            := Default( TCodeTemplate );
  Result.Invoke     := ctiManual;
  Result.Language   := cScriptLanguageDelphi;
  Result.Delimiter  := cDefaultDelimiter;

end;

function TCodeTemplate.PointToken( const APointName: string ): string;
begin

  Result            := Delimiter + APointName + Delimiter;

end;

function TCodeTemplate.IndexOfPoint( const APointName: string ): Integer;
begin

  for var iI := 0 to High( Points ) do
    if SameText( Points[ iI ].Name, APointName ) then Exit( iI );
  Result            := -1;

end;

{ TCodeTemplateWizardSettings }

class function TCodeTemplateWizardSettings.Defaults: TCodeTemplateWizardSettings;
begin

  Result.FAuthor    := '';
  Result.FFolder    := '';

end;

procedure TCodeTemplateWizardSettings.SetAuthor( const AValue: string );
begin

  FAuthor           := Trim( AValue );

end;

procedure TCodeTemplateWizardSettings.SetFolder( const AValue: string );
begin

  var sFolder       := Trim( AValue );
  // A root keeps its separator: C:\ is not C:, which is that drive's current folder
  while ( Length( sFolder ) > 3 ) and CharInSet( sFolder[ Length( sFolder ) ], [ '\', '/' ] ) do
    SetLength( sFolder, Length( sFolder ) - 1 );
  FFolder           := sFolder;

end;

{ Comparison }

/// <summary>Whether two script lists hold the same, in order.</summary>
/// <param name="A">One list.</param>
/// <param name="B">The other.</param>
/// <returns>True when they are the same.</returns>
function SameScripts( const A, B: TArray<TCodeTemplateScript> ): Boolean;
begin

  Result            := Length( A ) = Length( B );
  if Result then
    for var iI := 0 to High( A ) do
      if ( A[ iI ].Language <> B[ iI ].Language ) or ( A[ iI ].Events <> B[ iI ].Events ) or
        ( A[ iI ].Stated <> B[ iI ].Stated ) or ( A[ iI ].Text <> B[ iI ].Text ) then
        Exit( False );

end;

/// <summary>Whether two point lists hold the same, in order, their scripts included.</summary>
/// <param name="A">One list.</param>
/// <param name="B">The other.</param>
/// <returns>True when they are the same.</returns>
function SamePoints( const A, B: TArray<TCodeTemplatePoint> ): Boolean;
begin

  Result            := Length( A ) = Length( B );
  if Result then
    for var iI := 0 to High( A ) do
      if ( A[ iI ].Name <> B[ iI ].Name ) or ( A[ iI ].Text <> B[ iI ].Text ) or ( A[ iI ].Hint <> B[ iI ].Hint ) or
        ( A[ iI ].Editable <> B[ iI ].Editable ) or ( A[ iI ].IsDefault <> B[ iI ].IsDefault ) or
        ( not SameScripts( A[ iI ].Scripts, B[ iI ].Scripts ) ) then
        Exit( False );

end;

function SameCodeTemplate( const A, B: TCodeTemplate ): Boolean;
begin

  Result            := ( A.Name = B.Name ) and ( A.Author = B.Author ) and ( A.Description = B.Description ) and
    ( A.Surround = B.Surround ) and ( A.Inplace = B.Inplace ) and ( A.Invoke = B.Invoke ) and
    ( A.InvokeAsRead = B.InvokeAsRead ) and ( A.Language = B.Language ) and ( A.Context = B.Context ) and
    ( A.Delimiter = B.Delimiter ) and ( A.Code = B.Code ) and SamePoints( A.Points, B.Points ) and
    SameScripts( A.Scripts, B.Scripts );

end;

{ Validation, folders and the delimiter }

function CodeTemplateFileName( const AFileName: string ): string;
begin

  Result            := Trim( AFileName );
  if ( Result <> '' ) and ( not EndsText( cTemplateExtension, Result ) ) then Result := Result + cTemplateExtension;

end;

function CodeTemplateFileNameProblem( const AFileName: string ): string;
begin

  Result            := '';
  if AFileName = '' then Exit( 'Give the template a file name' );

  if ( AFileName.IndexOf( '\' ) >= 0 ) or ( AFileName.IndexOf( '/' ) >= 0 ) then
    Exit( Format( 'Template file name "%s" holds a folder: give the file name alone, and the folder on its own line',
      [ AFileName ] ) );

  for var cChar in AFileName do
    if ( Ord( cChar ) < 32 ) or CharInSet( cChar, [ '<', '>', ':', '"', '|', '?', '*' ] ) then
      Exit( Format( 'Template file name "%s" holds a character no file name may', [ AFileName ] ) );

  if CharInSet( AFileName[ Length( AFileName ) ], [ '.', ' ' ] ) then
    Exit( Format( 'Template file name "%s" ends in a dot or a space, which Windows drops', [ AFileName ] ) );

  if SameText( AFileName, cTemplateExtension ) then
    Exit( Format( 'Template file name "%s" has no name before %s', [ AFileName, cTemplateExtension ] ) );

  if IsDeviceName( AFileName ) then
    Exit( Format( 'Template file name "%s" is a name Windows keeps for a device', [ AFileName ] ) );

  if not EndsText( cTemplateExtension, AFileName ) then
    Result          := Format( 'Template file name "%s" must end in .xml: the IDE reads no other', [ AFileName ] );

end;

function IsDeviceName( const AFileName: string ): Boolean;
begin

  // CON, CON.xml and con.txt.xml all name the console device
  var sBase         := AFileName;
  var iDot          := sBase.IndexOf( '.' );
  if iDot >= 0 then sBase := sBase.Substring( 0, iDot );
  Result            := MatchText( Trim( sBase ), cReservedNames );

end;

function IsAbsoluteFolder( const AFolder: string ): Boolean;
begin

  var sFolder       := Trim( AFolder );
  // C:\ or C:/ ( not C:folder, which is relative to that drive's current folder ), or \\server\share
  Result            := ( ( Length( sFolder ) >= 3 ) and CharInSet( sFolder[ 1 ], [ 'A'..'Z', 'a'..'z' ] ) and
    ( sFolder[ 2 ] = ':' ) and CharInSet( sFolder[ 3 ], [ '\', '/' ] ) ) or
    ( ( Length( sFolder ) > 2 ) and sFolder.StartsWith( '\\' ) );

end;

const
  /// <summary>The longest folder Windows creates ( <c>MAX_PATH</c> less room for an 8.3 file name ).</summary>
  cMaxFolderLength  = 247;
  /// <summary>The longest full path Windows opens without the long-path prefix ( <c>MAX_PATH</c> less the null ).
  /// </summary>
  cMaxPathLength    = 259;

function CodeTemplateFolderProblem( const AFolder: string ): string;
begin

  var sFolder       := Trim( AFolder );
  if sFolder = '' then Exit( 'Choose a folder for the template' );
  if not IsAbsoluteFolder( sFolder ) then
    Exit( Format( 'Template folder "%s" must be a full path, such as C:\Templates', [ sFolder ] ) );

  for var iI := 1 to Length( sFolder ) do
    if ( sFolder[ iI ] < ' ' ) or CharInSet( sFolder[ iI ], [ '<', '>', '"', '|', '?', '*' ] ) or
      ( ( sFolder[ iI ] = ':' ) and ( iI <> 2 ) ) then
      Exit( Format( 'Template folder "%s" holds a character no folder name may', [ sFolder ] ) );

  if Length( sFolder ) > cMaxFolderLength then
    Exit( Format( 'Template folder "%s" is longer than the %d characters Windows allows a folder',
      [ sFolder, cMaxFolderLength ] ) );

  Result            := '';

end;

procedure CheckCodeTemplateFolder( const AFolder: string );
begin

  var sProblem      := CodeTemplateFolderProblem( AFolder );
  if sProblem <> '' then raise ECodeTemplateError.Create( sProblem );

end;

function KnownTemplateLanguage( const ALanguage: string ): string;
begin

  for var sLanguage in cTemplateLanguages do
    if SameText( sLanguage, Trim( ALanguage ) ) then Exit( sLanguage );
  Result            := '';

end;

function CodeTemplateDetailsProblems( const ATemplate: TCodeTemplate; const AFileName, AFolder: string;
  const AFolderNeeded: Boolean ): TArray<string>;
begin

  Result            := nil;
  if Trim( ATemplate.Name ) = '' then Result := Result + [ 'Give the template a name' ];
  if Trim( ATemplate.Author ) = '' then Result := Result + [ 'Say who wrote the template' ];
  if Trim( ATemplate.Description ) = '' then Result := Result + [ 'Describe what the template is for' ];

  var sFileProblem  := CodeTemplateFileNameProblem( CodeTemplateFileName( AFileName ) );
  if sFileProblem <> '' then Result := Result + [ sFileProblem ];

  if AFolderNeeded then
  begin
    var sFolderProblem := CodeTemplateFolderProblem( AFolder );
    if sFolderProblem <> '' then Result := Result + [ sFolderProblem ];
  end;

end;

function CodeTemplateProblems( const ATemplate: TCodeTemplate; const AFileName, AFolder: string;
  const AFolderNeeded: Boolean ): TArray<string>;
begin

  Result            := CodeTemplateDetailsProblems( ATemplate, AFileName, AFolder, AFolderNeeded );
  if Trim( ATemplate.Language ) = '' then
    Result          := Result + [ 'Choose the language the template is for' ]
  else if KnownTemplateLanguage( ATemplate.Language ) = '' then
    Result          := Result + [ Format( 'Template language "%s" is not one of %s', [ Trim( ATemplate.Language ),
      string.Join( ', ', cTemplateLanguages ) ] ) ];
  if ATemplate.Delimiter = '' then Result := Result + [ 'Give the delimiter that marks a point in the code' ];
  if Trim( ATemplate.Code ) = '' then Result := Result + [ 'The template has no code yet' ];

  for var iI := 0 to High( ATemplate.Points ) do
  begin
    var sName       := ATemplate.Points[ iI ].Name;
    if Trim( sName ) = '' then
      Result        := Result + [ Format( 'Point %d has no name', [ iI + 1 ] ) ]
    else
    begin
      if ( ATemplate.Delimiter <> '' ) and sName.Contains( ATemplate.Delimiter ) then
        Result      := Result + [ Format( 'Point "%s" holds the delimiter %s', [ sName, ATemplate.Delimiter ] ) ];
      if ATemplate.IndexOfPoint( sName ) < iI then
        Result      := Result + [ Format( 'Point "%s" is named twice', [ sName ] ) ];
    end;
  end;

end;

function UserCodeTemplatesFolder( const ADocumentsFolder, ALanguage: string ): string;
begin

  // Only a known language names a folder: one read from a file could be ..\.. or a full path
  var sLanguage     := KnownTemplateLanguage( ALanguage );
  if sLanguage = '' then
    raise ECodeTemplateError.CreateFmt( 'Template language "%s" is not one of %s, so it has no code_templates folder',
      [ Trim( ALanguage ), string.Join( ', ', cTemplateLanguages ) ] );
  Result            := TPath.Combine( TPath.Combine( ADocumentsFolder, 'Embarcadero\Studio\code_templates' ),
    sLanguage );

end;

function CodeTemplateTarget( const AInstall: Boolean; const ADocumentsFolder, ALanguage, AFolder,
  AFileName: string ): string;
begin

  var sFileName     := CodeTemplateFileName( AFileName );
  var sProblem      := CodeTemplateFileNameProblem( sFileName );
  if sProblem <> '' then
    raise EArgumentException.Create( sProblem );

  if AInstall then
    Result          := TPath.Combine( UserCodeTemplatesFolder( ADocumentsFolder, ALanguage ), sFileName )
  else
  begin
    CheckCodeTemplateFolder( AFolder );
    Result          := TPath.Combine( Trim( AFolder ), sFileName );
  end;

  if Length( Result ) > cMaxPathLength then
    raise ECodeTemplateError.CreateFmt( '%s is longer than the %d characters Windows allows a path',
      [ Result, cMaxPathLength ] );

end;

function CodeTemplateWriteDecision( const ATarget, AEditedFile: string; const ATargetExists: Boolean;
  const ADroppedCount: Integer; const ADropAccepted, AEditedChanged: Boolean ): TCodeTemplateWriteDecision;
begin

  if ( ADroppedCount > 0 ) and ( not ADropAccepted ) then Exit( twdAskDrop );

  var bOverEdited   := ( AEditedFile <> '' ) and SameFileName( ATarget, AEditedFile );
  if ATargetExists and ( not bOverEdited ) then Exit( twdAskReplace );
  if ATargetExists and AEditedChanged then Exit( twdAskChanged );

  Result            := twdWrite;

end;

function RememberedSettings( const APrevious: TCodeTemplateWizardSettings; const AAuthor, AFolder: string;
  const AInstalled, AEdited: Boolean; out ARemember: Boolean ): TCodeTemplateWizardSettings;
begin

  Result            := APrevious;
  ARemember         := not AEdited;
  if not ARemember then Exit;

  Result.Author     := AAuthor;
  if not AInstalled then Result.Folder := AFolder;

end;

/// <summary>Whether a name is one of the points every template has.</summary>
/// <param name="AName">The name.</param>
/// <returns>True for <c>end</c>, <c>*</c> or <c>selected</c>, in any case.</returns>
function IsBuiltInPoint( const AName: string ): Boolean;
begin

  Result            := MatchText( AName, cBuiltInPoints );

end;

function NewPointProblem( const ATemplate: TCodeTemplate; const AName: string ): string;
begin

  var sName         := Trim( AName );
  Result            := '';
  if sName = '' then
    Result          := 'A point needs a name.'
  else if ( ATemplate.Delimiter <> '' ) and sName.Contains( ATemplate.Delimiter ) then
    Result          := Format( 'A point''s name cannot hold the delimiter %s.', [ ATemplate.Delimiter ] )
  else if IsBuiltInPoint( sName ) then
    Result          := Format( '%s is one of the points every template has.', [ sName ] )
  else if ATemplate.IndexOfPoint( sName ) >= 0 then
    Result          := Format( 'The template already has a point named %s.', [ sName ] );

end;

function WithPoint( const APoints: TArray<TCodeTemplatePoint>; const APoint: TCodeTemplatePoint ):
  TArray<TCodeTemplatePoint>;
begin

  Result            := APoints + [ APoint ];
  if APoint.IsDefault then
    for var iI := 0 to High( Result ) - 1 do
      Result[ iI ].IsDefault := False;

end;

/// <summary>The length of the point token at a place in the code, if one starts there.</summary>
/// <param name="ACode">The code.</param>
/// <param name="AIndex">The place, 1-based.</param>
/// <param name="ADelimiter">The delimiter.</param>
/// <param name="ANames">The point names a token may hold.</param>
/// <param name="AName">The token's name, when there is one.</param>
/// <returns>The token's length; 0 when none starts there.</returns>
function TokenAt( const ACode: string; const AIndex: Integer; const ADelimiter: string; const ANames: TArray<string>;
  out AName: string ): Integer;
begin

  Result            := 0;
  AName             := '';
  if ( ADelimiter = '' ) or ( not SameStr( Copy( ACode, AIndex, Length( ADelimiter ) ), ADelimiter ) ) then Exit;

  for var sName in ANames do
  begin
    var sToken      := ADelimiter + sName + ADelimiter;
    // At most one name can match: the delimiter closes the token, and no name holds the delimiter
    if ( sName <> '' ) and SameText( Copy( ACode, AIndex, Length( sToken ) ), sToken ) then
    begin
      AName         := Copy( ACode, AIndex + Length( ADelimiter ), Length( sName ) );
      Exit( Length( sToken ) );
    end;
  end;

end;

/// <summary>The names a point token may hold: the template's own points' and the built-in ones'.</summary>
/// <param name="APointNames">The names of the template's own points.</param>
/// <returns>The names.</returns>
function TokenNames( const APointNames: TArray<string> ): TArray<string>;
begin

  Result            := Copy( APointNames );
  for var sBuiltIn in cBuiltInPoints do
    Result          := Result + [ sBuiltIn ];

end;

function CountScriptsNamingPoints( const ATemplate: TCodeTemplate ): Integer;
begin

  var saNames       : TArray<string> := nil;
  var raScripts     := Copy( ATemplate.Scripts );
  for var rPoint in ATemplate.Points do
  begin
    saNames         := saNames + [ rPoint.Name ];
    raScripts       := raScripts + rPoint.Scripts;
  end;
  saNames           := TokenNames( saNames );

  Result            := 0;
  for var rScript in raScripts do
    for var iI := 1 to Length( rScript.Text ) do
    begin
      var sName     : string;
      if TokenAt( rScript.Text, iI, ATemplate.Delimiter, saNames, sName ) > 0 then
      begin
        Inc( Result );
        Break;
      end;
    end;

end;

function ChangeDelimiter( const ACode, AOld, ANew: string; const APointNames: TArray<string>; out ANewCode: string;
  out AProblem: string ): Boolean;
begin

  ANewCode          := ACode;
  AProblem          := '';
  if ANew = '' then
  begin
    AProblem        := 'A template needs a delimiter';
    Exit( False );
  end;

  if ANew = AOld then Exit( True );

  var saNames       := TokenNames( APointNames );

  var oBuilder      := TStringBuilder.Create( Length( ACode ) + 16 );
  var oOutside      := TStringBuilder.Create( Length( ACode ) );
  try
    var iI          := 1;
    while iI <= Length( ACode ) do
    begin
      var sName     : string;
      var iLength   := TokenAt( ACode, iI, AOld, saNames, sName );
      if iLength > 0 then
      begin
        oBuilder.Append( ANew ).Append( sName ).Append( ANew );
        // A break, so text either side of a token never joins up into the new delimiter
        oOutside.Append( #0 );
        Inc( iI, iLength );
      end
      else
      begin
        oBuilder.Append( ACode[ iI ] );
        oOutside.Append( ACode[ iI ] );
        Inc( iI );
      end;
    end;

    if oOutside.ToString.Contains( ANew ) then
    begin
      AProblem      := Format( 'The code already holds %s outside its points, where the IDE would take it for a point',
        [ ANew ] );
      Exit( False );
    end;

    ANewCode        := oBuilder.ToString;
    Result          := True;
  finally
    oOutside.Free;
    oBuilder.Free;
  end;

end;

{ Writing }

/// <summary>Refuses a character XML cannot hold: a control character other than tab, CR and LF, a lone surrogate,
/// U+FFFE or U+FFFF.</summary>
/// <param name="AText">The text.</param>
/// <exception cref="ECodeTemplateError">The text holds such a character.</exception>
procedure CheckXmlChars( const AText: string );
begin

  var iI            := 1;
  while iI <= Length( AText ) do
  begin
    var iCode       := Ord( AText[ iI ] );
    var bBad        := False;
    // Any other character is allowed
    case iCode of
      $09, $0A, $0D:
        ;
      $00..$08, $0B, $0C, $0E..$1F, $FFFE, $FFFF:
        bBad        := True;
      $D800..$DBFF:
        // A high surrogate needs a low one after it
        if ( iI < Length( AText ) ) and ( Ord( AText[ iI + 1 ] ) >= $DC00 ) and ( Ord( AText[ iI + 1 ] ) <= $DFFF ) then
          Inc( iI )
        else
          bBad      := True;
      $DC00..$DFFF:
        bBad        := True;
    end;

    if bBad then
      raise ECodeTemplateError.CreateFmt( 'The template holds a character (U+%.4X) that a code template file cannot ' +
        'hold', [ iCode ] );
    Inc( iI );
  end;

end;

/// <summary>Escapes text for an XML element.</summary>
/// <param name="AText">The text.</param>
/// <returns>The escaped text.</returns>
/// <exception cref="ECodeTemplateError">The text holds a character XML cannot hold.</exception>
function XmlEscape( const AText: string ): string;
begin

  CheckXmlChars( AText );
  Result            := AText.Replace( '&', '&amp;' ).Replace( '<', '&lt;' ).Replace( '>', '&gt;' );

end;

/// <summary>Escapes text for a double-quoted attribute: tab, CR and LF as character references too, which an
/// attribute's normalisation would otherwise turn into spaces.</summary>
/// <param name="AText">The text.</param>
/// <returns>The escaped text.</returns>
/// <exception cref="ECodeTemplateError">The text holds a character XML cannot hold.</exception>
function XmlEscapeAttr( const AText: string ): string;
begin

  Result            := XmlEscape( AText ).Replace( '"', '&quot;' ).Replace( #9, '&#9;' ).Replace( #13, '&#13;' )
    .Replace( #10, '&#10;' );

end;

/// <summary>Puts code in CDATA sections: one, or more when the code holds <c>]]&gt;</c>, which would end one.
/// </summary>
/// <param name="ACode">The code.</param>
/// <returns>The CDATA sections.</returns>
/// <exception cref="ECodeTemplateError">The code holds a character XML cannot hold.</exception>
function CData( const ACode: string ): string;
begin

  CheckXmlChars( ACode );
  Result            := '<![CDATA[' + StringReplace( ACode, ']]>', ']]]]><![CDATA[>', [ rfReplaceAll ] ) + ']]>';

end;

/// <summary>An attribute, with a space before it.</summary>
/// <param name="AName">The attribute's name.</param>
/// <param name="AValue">Its value.</param>
/// <returns>Such as <c> name="for"</c>.</returns>
/// <exception cref="ECodeTemplateError">The value holds a character XML cannot hold.</exception>
function Attr( const AName, AValue: string ): string;
begin

  Result            := Format( ' %s="%s"', [ AName, XmlEscapeAttr( AValue ) ] );

end;

/// <summary>A boolean as the template files write it.</summary>
/// <param name="AValue">The boolean.</param>
/// <returns><c>true</c> or <c>false</c>.</returns>
function BoolText( const AValue: Boolean ): string;
begin

  if AValue then
    Result          := 'true'
  else
    Result          := 'false';

end;

/// <summary>Writes a script element, its text as it stands.</summary>
/// <param name="ABuilder">The XML being written.</param>
/// <param name="AScript">The script.</param>
/// <param name="AIndent">The element's indent.</param>
/// <exception cref="ECodeTemplateError">A text holds a character XML cannot hold.</exception>
procedure WriteScript( const ABuilder: TStringBuilder; const AScript: TCodeTemplateScript; const AIndent: string );
begin

  ABuilder.Append( AIndent ).Append( '<script' ).Append( Attr( 'language', AScript.Language ) );
  for var eEvent := Low( TScriptEvent ) to High( TScriptEvent ) do
    if ( eEvent in AScript.Stated ) or ( eEvent in AScript.Events ) then
      ABuilder.Append( Attr( cEventNames[ eEvent ], BoolText( eEvent in AScript.Events ) ) );
  ABuilder.Append( '>' ).Append( XmlEscape( AScript.Text ) ).Append( '</script>' ).Append( sLineBreak );

end;

/// <summary>Writes a simple text element.</summary>
/// <param name="ABuilder">The XML being written.</param>
/// <param name="AName">The element's name.</param>
/// <param name="AText">Its text, written as it stands.</param>
/// <param name="AIndent">The element's indent.</param>
/// <exception cref="ECodeTemplateError">The text holds a character XML cannot hold.</exception>
procedure WriteText( const ABuilder: TStringBuilder; const AName, AText, AIndent: string );
begin

  ABuilder.Append( AIndent ).Append( '<' ).Append( AName ).Append( '>' ).Append( XmlEscape( AText ) ).Append( '</' )
    .Append( AName ).Append( '>' ).Append( sLineBreak );

end;

function CodeTemplateToXml( const ATemplate: TCodeTemplate ): string;
begin

  var oBuilder      := TStringBuilder.Create;
  try
    oBuilder.Append( '<?xml version="1.0" encoding="utf-8" ?>' ).Append( sLineBreak );
    oBuilder.Append( '<codetemplate' ).Append( Attr( 'xmlns', cCodeTemplateNamespace ) ).Append( Attr( 'version',
      cTemplateVersion ) ).Append( '>' ).Append( sLineBreak );
    oBuilder.Append( '  <template' ).Append( Attr( 'name', Trim( ATemplate.Name ) ) );
    if ATemplate.Surround then oBuilder.Append( Attr( 'surround', 'true' ) );
    if ATemplate.Inplace then oBuilder.Append( Attr( 'inplace', 'true' ) );

    case ATemplate.Invoke of
      ctiAuto..ctiNone:
        oBuilder.Append( Attr( 'invoke', cInvokeNames[ ATemplate.Invoke ] ) );
      ctiAsRead:
        if ATemplate.InvokeAsRead <> '' then oBuilder.Append( Attr( 'invoke', ATemplate.InvokeAsRead ) );
    else
      raise EArgumentOutOfRangeException.CreateFmt( 'Unknown invoke kind %d', [ Ord( ATemplate.Invoke ) ] );
    end;

    oBuilder.Append( '>' ).Append( sLineBreak );
    WriteText( oBuilder, 'description', Trim( ATemplate.Description ), '    ' );
    WriteText( oBuilder, 'author', Trim( ATemplate.Author ), '    ' );
    for var rPoint in ATemplate.Points do
    begin
      oBuilder.Append( '    <point' ).Append( Attr( 'name', Trim( rPoint.Name ) ) );
      if not rPoint.Editable then oBuilder.Append( Attr( 'editable', 'false' ) );
      if rPoint.IsDefault then oBuilder.Append( Attr( 'default', 'true' ) );
      oBuilder.Append( '>' ).Append( sLineBreak );
      for var rScript in rPoint.Scripts do
        WriteScript( oBuilder, rScript, '      ' );
      if rPoint.Text <> '' then WriteText( oBuilder, 'text', rPoint.Text, '      ' );
      if rPoint.Hint <> '' then WriteText( oBuilder, 'hint', rPoint.Hint, '      ' );
      oBuilder.Append( '    </point>' ).Append( sLineBreak );
    end;

    for var rScript in ATemplate.Scripts do
      WriteScript( oBuilder, rScript, '    ' );
    oBuilder.Append( '    <code' ).Append( Attr( 'language', ATemplate.Language ) );
    if ATemplate.Context <> '' then oBuilder.Append( Attr( 'context', ATemplate.Context ) );
    oBuilder.Append( Attr( 'delimiter', ATemplate.Delimiter ) ).Append( '>' ).Append( CData( ATemplate.Code ) )
      .Append( '</code>' ).Append( sLineBreak );
    oBuilder.Append( '  </template>' ).Append( sLineBreak );
    oBuilder.Append( '</codetemplate>' ).Append( sLineBreak );
    Result          := oBuilder.ToString;
  finally
    oBuilder.Free;
  end;

end;

{ Reading }

type
  /// <summary>Reads a parsed document, noting what it does not keep.</summary>
  TTemplateReader = record
    /// <summary>What the document holds that is not kept.</summary>
    Dropped: TArray<string>;
    /// <summary>Notes the attributes of an element other than those kept.</summary>
    /// <param name="ANode">The element.</param>
    /// <param name="AKept">The attributes kept.</param>
    procedure NoteAttributes( const ANode: IXMLNode; const AKept: array of string );
    /// <summary>Notes the children of an element other than whitespace and what is kept of it.</summary>
    /// <param name="ANode">The element.</param>
    /// <param name="AKept">The child elements kept; none for an element whose text is kept.</param>
    procedure NoteChildren( const ANode: IXMLNode; const AKept: array of string );
    /// <summary>A yes/no attribute; a value that is neither true nor false is noted.</summary>
    /// <param name="ANode">The element.</param>
    /// <param name="AName">The attribute.</param>
    /// <param name="ADefault">Its value when it is not there or cannot be read.</param>
    /// <returns>True for <c>true</c>, False for <c>false</c>, any case.</returns>
    function BoolAttr( const ANode: IXMLNode; const AName: string; const ADefault: Boolean ): Boolean;
    /// <summary>Notes what an element that holds only text has besides it: attributes, elements, comments.</summary>
    /// <param name="ANode">The element.</param>
    procedure NoteBesidesText( const ANode: IXMLNode );
    /// <summary>Reads a script element.</summary>
    /// <param name="ANode">The element.</param>
    /// <returns>The script.</returns>
    function ReadScript( const ANode: IXMLNode ): TCodeTemplateScript;
    /// <summary>Reads a point element.</summary>
    /// <param name="ANode">The element.</param>
    /// <returns>The point.</returns>
    function ReadPoint( const ANode: IXMLNode ): TCodeTemplatePoint;
    /// <summary>Reads the code element.</summary>
    /// <param name="ANode">The element.</param>
    /// <param name="ATemplate">The template it belongs to.</param>
    procedure ReadCode( const ANode: IXMLNode; var ATemplate: TCodeTemplate );
    /// <summary>Reads the template element.</summary>
    /// <param name="ANode">The element.</param>
    /// <returns>The template.</returns>
    function ReadTemplate( const ANode: IXMLNode ): TCodeTemplate;
    /// <summary>Reads a document.</summary>
    /// <param name="ADocument">The document.</param>
    /// <param name="ASource">What it came from, for an error.</param>
    /// <returns>The template.</returns>
    /// <exception cref="ECodeTemplateError">The document is empty, its root is not <c>codetemplate</c>, or it has
    /// no <c>template</c>.</exception>
    function ReadDocument( const ADocument: IXMLDocument; const ASource: string ): TCodeTemplate;
  end;

/// <summary>An element's name without its prefix.</summary>
/// <param name="ANode">The element.</param>
/// <returns>Its local name.</returns>
function LocalNameOf( const ANode: IXMLNode ): string;
begin

  Result            := ANode.NodeName;
  var iColon        := Result.IndexOf( ':' );
  if iColon >= 0 then Result := Result.Substring( iColon + 1 );

end;

/// <summary>Line breaks made CR LF.</summary>
/// <param name="AText">The text.</param>
/// <returns>The text with CR LF breaks.</returns>
function CrLf( const AText: string ): string;
begin

  Result            := AdjustLineBreaks( AText, tlbsCRLF );

end;

/// <summary>An element's text: its text and CDATA children together, as they stand.</summary>
/// <param name="ANode">The element.</param>
/// <returns>The text.</returns>
function ElementText( const ANode: IXMLNode ): string;
begin

  Result            := '';
  for var iI := 0 to ANode.ChildNodes.Count - 1 do
  begin
    var intfChild   := ANode.ChildNodes[ iI ];
    if intfChild.NodeType in [ ntText, ntCData ] then Result := Result + VarToStr( intfChild.NodeValue );
  end;
  Result            := CrLf( Result );

end;

/// <summary>An attribute's value.</summary>
/// <param name="ANode">The element.</param>
/// <param name="AName">The attribute.</param>
/// <param name="AValue">Its value, trimmed, when it is there.</param>
/// <returns>True when the element has the attribute.</returns>
function TryAttr( const ANode: IXMLNode; const AName: string; out AValue: string ): Boolean;
begin

  Result            := ANode.HasAttribute( AName );
  if Result then
    AValue          := Trim( VarToStr( ANode.Attributes[ AName ] ) )
  else
    AValue          := '';

end;

function TTemplateReader.BoolAttr( const ANode: IXMLNode; const AName: string; const ADefault: Boolean ): Boolean;
begin

  Result            := ADefault;
  var sValue        : string;
  if not TryAttr( ANode, AName, sValue ) then Exit;

  if SameText( sValue, 'true' ) then Exit( True );
  if SameText( sValue, 'false' ) then Exit( False );
  Dropped           := Dropped + [ Format( 'the value "%s" of the attribute %s of <%s>, neither true nor false ( read as %s )',
    [ sValue, AName, LocalNameOf( ANode ), LowerCase( BoolToStr( ADefault, True ) ) ] ) ];

end;

procedure TTemplateReader.NoteAttributes( const ANode: IXMLNode; const AKept: array of string );
begin

  for var iI := 0 to ANode.AttributeNodes.Count - 1 do
  begin
    var sName       := ANode.AttributeNodes[ iI ].NodeName;
    // Namespace declarations are written again
    if ( sName = 'xmlns' ) or sName.StartsWith( 'xmlns:' ) or MatchStr( sName, AKept ) then Continue;
    Dropped         := Dropped + [ Format( 'the attribute %s of <%s>', [ sName, LocalNameOf( ANode ) ] ) ];
  end;

end;

procedure TTemplateReader.NoteChildren( const ANode: IXMLNode; const AKept: array of string );
begin

  for var iI := 0 to ANode.ChildNodes.Count - 1 do
  begin
    var intfChild   := ANode.ChildNodes[ iI ];
    // Nothing else can stand inside an element
    case intfChild.NodeType of
      ntElement:
        if not MatchStr( LocalNameOf( intfChild ), AKept ) then
          Dropped   := Dropped + [ Format( 'the element <%s> in <%s>', [ LocalNameOf( intfChild ),
            LocalNameOf( ANode ) ] ) ];
      ntComment:
        Dropped     := Dropped + [ Format( 'a comment in <%s>', [ LocalNameOf( ANode ) ] ) ];
      ntProcessingInstr:
        Dropped     := Dropped + [ Format( 'a processing instruction in <%s>', [ LocalNameOf( ANode ) ] ) ];
      ntText, ntCData:
        if ( Length( AKept ) > 0 ) and ( Trim( VarToStr( intfChild.NodeValue ) ) <> '' ) then
          Dropped   := Dropped + [ Format( 'text in <%s>', [ LocalNameOf( ANode ) ] ) ];
    end;
  end;

end;

procedure TTemplateReader.NoteBesidesText( const ANode: IXMLNode );
begin

  NoteAttributes( ANode, [ ] );
  NoteChildren( ANode, [ ] );

end;

function TTemplateReader.ReadScript( const ANode: IXMLNode ): TCodeTemplateScript;
begin

  NoteAttributes( ANode, [ 'language', cEventNames[ seEnter ], cEventNames[ seLeave ], cEventNames[ seValidate ],
    cEventNames[ seExit ] ] );
  NoteChildren( ANode, [ ] );
  Result.Language   := '';
  TryAttr( ANode, 'language', Result.Language );
  Result.Events     := [ ];
  Result.Stated     := [ ];
  for var eEvent := Low( TScriptEvent ) to High( TScriptEvent ) do
    if ANode.HasAttribute( cEventNames[ eEvent ] ) then
    begin
      Include( Result.Stated, eEvent );
      if BoolAttr( ANode, cEventNames[ eEvent ], False ) then Include( Result.Events, eEvent );
    end;
  Result.Text       := ElementText( ANode );

end;

function TTemplateReader.ReadPoint( const ANode: IXMLNode ): TCodeTemplatePoint;
begin

  NoteAttributes( ANode, [ 'name', 'editable', 'default' ] );
  NoteChildren( ANode, [ 'text', 'hint', 'script' ] );
  Result            := TCodeTemplatePoint.New( '', '', '', BoolAttr( ANode, 'editable', True ),
    BoolAttr( ANode, 'default', False ) );
  TryAttr( ANode, 'name', Result.Name );
  var saSeen        : TArray<string> := nil;
  for var iI := 0 to ANode.ChildNodes.Count - 1 do
  begin
    var intfChild   := ANode.ChildNodes[ iI ];
    if intfChild.NodeType <> ntElement then Continue;

    var sName       := LocalNameOf( intfChild );
    // The first text and hint are read; another would be lost on saving, so it is listed
    if MatchStr( sName, [ 'text', 'hint' ] ) then
    begin
      if MatchStr( sName, saSeen ) then
      begin
        Dropped     := Dropped + [ Format( 'a second <%s> in <point>', [ sName ] ) ];
        Continue;
      end;
      saSeen        := saSeen + [ sName ];
    end;

    if sName = 'text' then
    begin
      NoteBesidesText( intfChild );
      Result.Text   := ElementText( intfChild );
    end
    else if sName = 'hint' then
    begin
      NoteBesidesText( intfChild );
      Result.Hint   := ElementText( intfChild );
    end
    else if sName = 'script' then
      Result.Scripts := Result.Scripts + [ ReadScript( intfChild ) ];
  end;

end;

/// <summary>Code without the blank lines and trailing space that only lay out the XML round it.  The first line keeps
/// its indentation: that is part of the code.</summary>
/// <param name="AText">The text, CRLF line breaks.</param>
/// <returns>The code; empty when there is nothing but white space.</returns>
function WithoutOuterBlankLines( const AText: string ): string;
begin

  Result            := TrimRight( AText );
  var iFirst        := Length( Result ) - Length( TrimLeft( Result ) ) + 1;
  while ( iFirst > 1 ) and not CharInSet( Result[ iFirst - 1 ], [ #13, #10 ] ) do
    Dec( iFirst );
  Delete( Result, 1, iFirst - 1 );

end;

procedure TTemplateReader.ReadCode( const ANode: IXMLNode; var ATemplate: TCodeTemplate );
begin

  NoteAttributes( ANode, [ 'language', 'context', 'delimiter' ] );
  NoteChildren( ANode, [ ] );
  TryAttr( ANode, 'language', ATemplate.Language );
  // A language the wizard does not know is never kept: it would name the install folder.  The template opens with
  // none, the user chooses one, and the old one is listed with what saving drops
  if ATemplate.Language <> '' then
  begin
    var sKnown      := KnownTemplateLanguage( ATemplate.Language );
    if sKnown = '' then
      Dropped       := Dropped + [ Format( 'the language "%s", which is not one of %s ( choose one on the Code page )',
        [ ATemplate.Language, string.Join( ', ', cTemplateLanguages ) ] ) ];
    ATemplate.Language := sKnown;
  end;
  TryAttr( ANode, 'context', ATemplate.Context );
  // Not trimmed: a delimiter may be a space or a tab
  if ANode.HasAttribute( 'delimiter' ) then
    ATemplate.Delimiter := VarToStr( ANode.Attributes[ 'delimiter' ] )
  else
    ATemplate.Delimiter := cDefaultDelimiter;

  var sCData        := '';
  var bHasCData     := False;
  var sText         := '';
  for var iI := 0 to ANode.ChildNodes.Count - 1 do
  begin
    var intfChild   := ANode.ChildNodes[ iI ];
    // Anything else is noted as dropped by NoteChildren
    case intfChild.NodeType of
      ntCData:
        begin
          bHasCData := True;
          sCData    := sCData + VarToStr( intfChild.NodeValue );
        end;
      ntText:
        sText       := sText + VarToStr( intfChild.NodeValue );
    end;
  end;

  // With CDATA, the code is the CDATA: text beside it, other than layout, would be lost on saving
  if bHasCData and ( Trim( sText ) <> '' ) then
    Dropped         := Dropped + [ 'text outside the CDATA in <code>' ];
  if bHasCData then
    ATemplate.Code  := CrLf( sCData )
  else
    ATemplate.Code  := WithoutOuterBlankLines( CrLf( sText ) );

end;

function TTemplateReader.ReadTemplate( const ANode: IXMLNode ): TCodeTemplate;
begin

  NoteAttributes( ANode, [ 'name', 'surround', 'inplace', 'invoke' ] );
  NoteChildren( ANode, [ 'description', 'author', 'point', 'script', 'code' ] );
  Result            := TCodeTemplate.New;
  TryAttr( ANode, 'name', Result.Name );
  Result.Surround   := BoolAttr( ANode, 'surround', False );
  Result.Inplace    := BoolAttr( ANode, 'inplace', False );
  // No invoke, or one the wizard does not know, is kept as the file had it
  Result.Invoke     := ctiAsRead;
  TryAttr( ANode, 'invoke', Result.InvokeAsRead );
  for var eKind := Low( cInvokeNames ) to High( cInvokeNames ) do
    if ( Result.InvokeAsRead <> '' ) and SameText( Result.InvokeAsRead, cInvokeNames[ eKind ] ) then
    begin
      Result.Invoke := eKind;
      Result.InvokeAsRead := '';
    end;

  var saSeen        : TArray<string> := nil;
  for var iI := 0 to ANode.ChildNodes.Count - 1 do
  begin
    var intfChild   := ANode.ChildNodes[ iI ];
    if intfChild.NodeType <> ntElement then Continue;

    var sName       := LocalNameOf( intfChild );
    // The first description, author and code are read; another would be lost on saving, so it is listed
    if MatchStr( sName, [ 'description', 'author', 'code' ] ) then
    begin
      if MatchStr( sName, saSeen ) then
      begin
        Dropped     := Dropped + [ Format( 'a second <%s> in <template>', [ sName ] ) ];
        Continue;
      end;
      saSeen        := saSeen + [ sName ];
    end;

    if sName = 'description' then
    begin
      NoteBesidesText( intfChild );
      Result.Description := Trim( ElementText( intfChild ) );
    end
    else if sName = 'author' then
    begin
      NoteBesidesText( intfChild );
      Result.Author := Trim( ElementText( intfChild ) );
    end
    else if sName = 'point' then
      Result.Points := Result.Points + [ ReadPoint( intfChild ) ]
    else if sName = 'script' then
      Result.Scripts := Result.Scripts + [ ReadScript( intfChild ) ]
    else if sName = 'code' then
      ReadCode( intfChild, Result );
  end;

end;

function TTemplateReader.ReadDocument( const ADocument: IXMLDocument; const ASource: string ): TCodeTemplate;
begin

  Dropped           := nil;
  var intfRoot      := ADocument.DocumentElement;
  if intfRoot = nil then
    raise ECodeTemplateError.CreateFmt( '%s is not a code template: it is empty', [ ASource ] );
  if LocalNameOf( intfRoot ) <> 'codetemplate' then
    raise ECodeTemplateError.CreateFmt( '%s is not a code template: its root element is <%s>, not <codetemplate>',
      [ ASource, intfRoot.NodeName ] );

  // Beside the root element
  for var iI := 0 to ADocument.ChildNodes.Count - 1 do
  begin
    var intfChild   := ADocument.ChildNodes[ iI ];
    // The root element itself is read below; the layout between the nodes is not the user's
    case intfChild.NodeType of
      ntComment:
        Dropped     := Dropped + [ 'a comment outside <codetemplate>' ];
      ntDocType:
        Dropped     := Dropped + [ 'the document type' ];
      ntProcessingInstr:
        // The XML declaration can come as one, and is written again
        if not SameText( intfChild.NodeName, 'xml' ) then
          Dropped   := Dropped + [ 'a processing instruction outside <codetemplate>' ];
    end;
  end;
  NoteAttributes( intfRoot, [ 'version' ] );
  var sVersion      : string;
  if TryAttr( intfRoot, 'version', sVersion ) and ( sVersion <> cTemplateVersion ) then
    Dropped         := Dropped + [ Format( 'the version "%s" of <codetemplate> ( %s is written )', [ sVersion, cTemplateVersion ] ) ];

  var intfTemplate  : IXMLNode := nil;
  for var iI := 0 to intfRoot.ChildNodes.Count - 1 do
  begin
    var intfChild   := intfRoot.ChildNodes[ iI ];
    // Nothing else can stand inside an element
    case intfChild.NodeType of
      ntElement:
        if LocalNameOf( intfChild ) <> 'template' then
          Dropped   := Dropped + [ Format( 'the element <%s> in <codetemplate>', [ LocalNameOf( intfChild ) ] ) ]
        else if intfTemplate <> nil then
          Dropped   := Dropped + [ 'a second <template>' ]
        else
          intfTemplate := intfChild;
      ntComment:
        Dropped     := Dropped + [ 'a comment in <codetemplate>' ];
      ntProcessingInstr:
        Dropped     := Dropped + [ 'a processing instruction in <codetemplate>' ];
      ntText, ntCData:
        if Trim( VarToStr( intfChild.NodeValue ) ) <> '' then
          Dropped   := Dropped + [ 'text in <codetemplate>' ];
    end;
  end;

  if intfTemplate = nil then
    raise ECodeTemplateError.CreateFmt( '%s is not a code template: it has no <template> element', [ ASource ] );
  Result            := ReadTemplate( intfTemplate );

end;

/// <summary>A new document parsed by Omni XML, which needs no COM ( a test runner has none ), keeping whitespace
/// text so a CDATA section's leading and trailing spaces and line breaks are not trimmed away ( Omni XML trims every
/// text node without <c>poPreserveWhiteSpace</c> ).  The vendor is set before the document is active.</summary>
/// <returns>The document, reference counted.</returns>
function NewDocument: IXMLDocument;
begin

  var oDocument     := TXMLDocument.Create( nil );
  oDocument.DOMVendor := GetDOMVendor( sOmniXmlVendor );
  oDocument.ParseOptions := [ poPreserveWhiteSpace ];
  Result            := oDocument;

end;

/// <summary>The error for XML the parser gave up on before it could judge it: bytes that are not in the encoding the file
/// declares, or an encoding it does not know.  Omni XML reports these as OLE errors, not as parse errors.</summary>
/// <param name="ASource">What the XML came from.</param>
/// <param name="AError">The parser's error.</param>
/// <returns>The error to raise.</returns>
function UnreadableXml( const ASource: string; const AError: EOleError ): ECodeTemplateError;
begin

  Result            := ECodeTemplateError.CreateFmt( '%s cannot be read as XML (%s)', [ ASource, AError.Message ] );

end;

function ParseCodeTemplate( const AXml, ASource: string; out ADropped: TArray<string> ): TCodeTemplate;
begin

  var intfDocument  := NewDocument;
  try
    intfDocument.LoadFromXML( AXml );
  except
    on E: EDOMParseError do
      raise ECodeTemplateError.CreateFmt( '%s is not a code template: it is not well-formed XML (%s)',
        [ ASource, E.Message ] );
    on E: EOleError do
      raise UnreadableXml( ASource, E );
  end;

  var rReader       : TTemplateReader;
  Result            := rReader.ReadDocument( intfDocument, ASource );
  ADropped          := rReader.Dropped;

end;

function ParseCodeTemplate( const AXml, ASource: string ): TCodeTemplate;
begin

  var saDropped     : TArray<string>;
  Result            := ParseCodeTemplate( AXml, ASource, saDropped );

end;

function LoadCodeTemplate( const AFileName: string; out ADropped: TArray<string> ): TCodeTemplate;
begin

  if not TFile.Exists( AFileName ) then
    raise ECodeTemplateError.CreateFmt( '%s does not exist', [ AFileName ] );

  var naBytes       : TBytes;
  try
    naBytes         := TFile.ReadAllBytes( AFileName );
  except
    // Locked by another program, or no access
    on E: EInOutError do
      raise ECodeTemplateError.CreateFmt( '%s cannot be read: %s', [ AFileName, E.Message ] );
    on E: EStreamError do
      raise ECodeTemplateError.CreateFmt( '%s cannot be read: %s', [ AFileName, E.Message ] );
  end;

  var intfDocument  := NewDocument;
  var oStream       := TBytesStream.Create( naBytes );
  try
    try
      // From the bytes, so the parser decodes them as the file's own declaration ( or BOM ) says
      intfDocument.LoadFromStream( oStream );
    except
      on E: EDOMParseError do
        raise ECodeTemplateError.CreateFmt( '%s is not a code template: it is not well-formed XML (%s)',
          [ TPath.GetFileName( AFileName ), E.Message ] );
      on E: EOleError do
        raise UnreadableXml( TPath.GetFileName( AFileName ), E );
    end;
  finally
    oStream.Free;
  end;

  var rReader       : TTemplateReader;
  Result            := rReader.ReadDocument( intfDocument, TPath.GetFileName( AFileName ) );
  ADropped          := rReader.Dropped;

end;

function LoadCodeTemplate( const AFileName: string ): TCodeTemplate;
begin

  var saDropped     : TArray<string>;
  Result            := LoadCodeTemplate( AFileName, saDropped );

end;

/// <summary>Takes away the temporary file of a failed save, when it is there; a failure to do so is not reported over
/// the failure being reported.</summary>
/// <param name="ATemp">The temporary file.</param>
procedure RemoveTemporary( const ATemp: string );
begin

  if FileExists( ATemp ) then Winapi.Windows.DeleteFile( PChar( ATemp ) );

end;

procedure SaveCodeTemplate( const ATemplate: TCodeTemplate; const AFileName: string );
begin

  // Built first, so a template that cannot be written changes nothing on disk
  var naBytes       := TEncoding.UTF8.GetBytes( CodeTemplateToXml( ATemplate ) );
  var sFolder       := TPath.GetDirectoryName( AFileName );
  if ( sFolder <> '' ) and ( not TDirectory.Exists( sFolder ) ) and ( not ForceDirectories( sFolder ) ) then
    raise ECodeTemplateError.CreateFmt( 'The folder %s could not be made: %s', [ sFolder,
      SysErrorMessage( Winapi.Windows.GetLastError ) ] );

  var sTemp         := TempFileNameFor( AFileName );
  try
    TFile.WriteAllBytes( sTemp, naBytes );
    ReplaceFileAtomically( sTemp, AFileName );
  except
    // The folder or file: read-only, locked, full or gone
    on E: EInOutError do
    begin
      RemoveTemporary( sTemp );
      raise ECodeTemplateError.CreateFmt( '%s could not be saved: %s', [ AFileName, E.Message ] );
    end;
    on E: EStreamError do
    begin
      RemoveTemporary( sTemp );
      raise ECodeTemplateError.CreateFmt( '%s could not be saved: %s', [ AFileName, E.Message ] );
    end;
    on E: EOSError do
    begin
      RemoveTemporary( sTemp );
      raise ECodeTemplateError.CreateFmt( '%s could not be saved: %s', [ AFileName, E.Message ] );
    end;
  end;

end;

end.
