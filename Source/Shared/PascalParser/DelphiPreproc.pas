{******************************************************************************}
{*                                                                            *}
{* Delphi Preprocessor                                                        *}
{*                                                                            *}
{* (C) 2005 Andreas Hausladen                                                 *}
{*                                                                            *}
{******************************************************************************}

unit DelphiPreproc;

/// <summary>
/// Preprocessor layered on top of TDelphiLexer. Tracks $DEFINE/$UNDEF state, evaluates $IF/$IFDEF/
/// $IFNDEF/$IFOPT/$ELSE/$ELSEIF/$ENDIF/$IFEND blocks and inlines $INCLUDE files. Subscribers
/// resolve unknown identifiers via OnGetDeclared / OnGetConstValue; a condition over names they do not know keeps every branch.
/// </summary>

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, DelphiParserContainers, DelphiLexer, DelphiExpr, DirectiveRules;

type
  /// <summary>Notification raised when the preprocessor emits a token (such as a comment or directive).</summary>
  TTokenEvent = procedure( Sender: TObject; Token: TToken ) of object;
  /// <summary>Notification raised when an $INCLUDE file is encountered, before its contents are inlined.</summary>
  TIncludeEvent = procedure( Sender: TObject; const Name: string ) of object;
  /// <summary>Notification raised when the preprocessor reports an error.</summary>
  TPreprocessorErrorEvent = procedure( Sender: TObject; const Msg: string; Token: TToken ) of object;
  /// <summary>Subscriber-supplied resolver for compile-time constants in $IF expressions; a Kind left at tkNone says the
  /// constant is not known.</summary>
  TGetConstValueEvent = procedure( Sender: TObject; const Name: string; var Kind: TTokenKind; var Value: string ) of object;
  /// <summary>Subscriber-supplied resolver for the Declared() pseudo-function; Value is jgUnknown on entry.</summary>
  TGetDeclaredEvent = procedure( Sender: TObject; const Name: string; var Value: TJudgement ) of object;

  /// <summary>Answers whether a conditional symbol is defined.</summary>
  /// <param name="AName">The symbol, as written in the condition.</param>
  /// <returns>True when it is defined.</returns>
  TDefinedQuery = reference to function( const AName: string ): Boolean;

  /// <summary>Method used to handle a single compiler directive token (such as $IFDEF or $DEFINE).</summary>
  TTokenParserMethod = procedure( Token: TToken; Lexer: TDelphiLexer ) of object;

  /// <summary>Exception type raised by the preprocessor on unrecoverable errors.</summary>
  EDelphiPreprocessor = class( Exception );

  /// <summary>Raised inside the preprocessor for an $IF condition its parser cannot read; ParseIf and ParseElseif turn it
  /// into "cannot be judged", so it never reaches a caller.</summary>
  EConditionNotJudged = class( Exception );

  /// <summary>Hash-table entry pairing a directive name with its handler method.</summary>
  TTokenParserItem = class( TObject )
  private
    /// <summary>The handler for the directive.</summary>
    FMethod: TTokenParserMethod;
  public
    /// <summary>Creates the entry for a handler.</summary>
    /// <param name="AMethod">The handler for the directive.</param>
    constructor Create( AMethod: TTokenParserMethod );
    /// <summary>The handler for the directive.</summary>
    property Method: TTokenParserMethod read FMethod;
  end;

  /// <summary>Hash-table mapping directive names to TTokenParserMethod handlers.</summary>
  TTokenParserList = class( THashtable )
  private
    /// <summary>Getter for Methods.</summary>
    /// <param name="Name">Directive name ( without the '$' ).</param>
    /// <returns>The handler registered for Name, or nil when there is none.</returns>
    function GetMethod( const Name: string ): TTokenParserMethod;
  public
    /// <summary>Registers a handler for a directive name, wrapping it in an owned TTokenParserItem.</summary>
    /// <param name="Name">Directive name ( without the '$' ).</param>
    /// <param name="Method">The handler.</param>
    procedure Add( const Name: string; Method: TTokenParserMethod );
    /// <summary>Handlers by directive name; nil for a directive with no handler.</summary>
    property Methods[ const Name: string ]: TTokenParserMethod read GetMethod; default;
  end;

  /// <summary>State for a single $IF/$IFDEF block on TIfdefStack.</summary>
  TIfdefStackItem = class( TObject )
  private
    /// <summary>Whether the block's current branch is excluded by its own condition.</summary>
    FSkip: Boolean;
    /// <summary>The stack's skip state when the block opened ( True inside an excluded enclosing branch ).</summary>
    FOuterSkip: Boolean;
    /// <summary>The number of the block's current branch, unique within the stack.</summary>
    FBranch: Integer;
    /// <summary>Setter for Skip; clearing it also marks a branch of the block as taken ( Processed ).</summary>
    /// <param name="Value">True to exclude the current branch.</param>
    procedure SetSkip( const Value: Boolean );
  public
    /// <summary>True for a block opened by $IFDEF, $IFNDEF or $IFOPT; False for $IF, or once an $ELSEIF has been seen.</summary>
    IsIfdef: Boolean;
    /// <summary>True once the block's $ELSE has been seen, so a second $ELSE is an error.</summary>
    ElseProceeded: Boolean;
    /// <summary>True once one of the block's branches has been taken, so every later $ELSEIF and $ELSE branch is excluded.</summary>
    Processed: Boolean;
    /// <summary>
    /// True for a block whose condition cannot be judged ($IFOPT: compiler option states are not
    /// tracked; an $IF over unknown names): every branch, $ELSE included, is kept, so nothing either branch declares is lost.
    /// </summary>
    AllBranches: Boolean;

    /// <summary>Whether the block's current branch is excluded by its own condition.</summary>
    property Skip: Boolean read FSkip write SetSkip;
    /// <summary>The stack's skip state when the block opened.</summary>
    property OuterSkip: Boolean read FOuterSkip write FOuterSkip;
  end;

  /// <summary>Stack of nested $IF/$IFDEF blocks; combines outer-skip flags so nested blocks remain skipped.</summary>
  TIfdefStack = class( TObject )
  private
    /// <summary>The open blocks ( owned TIfdefStackItem objects ), innermost on top.</summary>
    FStack: TStack;
    /// <summary>True while tokens are being excluded: the top block's branch or an enclosing one is skipped.</summary>
    FSkip: Boolean;
    /// <summary>The number given to the branch opened last.</summary>
    FLastBranch: Integer;
    /// <summary>Numbers the branch an item has just entered.</summary>
    /// <param name="AItem">The item on top of the stack.</param>
    procedure EnterBranch( AItem: TIfdefStackItem );
    /// <summary>Getter for Branch.</summary>
    /// <returns>The innermost open branch's number; 0 outside every block.</returns>
    function GetBranch: Integer;
    /// <summary>Getter for Count.</summary>
    /// <returns>The number of open blocks.</returns>
    function GetCount: Integer;
    /// <summary>Getter for InElse.</summary>
    /// <returns>True when the innermost block has reached its $ELSE; False when no block is open.</returns>
    function GetInElse: Boolean;
  public
    /// <summary>Creates an empty stack, not skipping.</summary>
    constructor Create;
    /// <summary>Frees any blocks still open, then the stack.</summary>
    destructor Destroy; override;

    /// <summary>Opens an $IFDEF-style block ( $IFDEF, $IFNDEF, $IFOPT ).</summary>
    /// <param name="ASkip">True when the condition excludes the block's first branch.</param>
    procedure Ifdef( ASkip: Boolean );
    /// <summary>Switches the innermost block to its $ELSE branch, which is excluded when an earlier branch was taken (except in an all-branches
    /// block).</summary>
    procedure _Else;
    /// <summary>Closes the innermost block, whichever directive opened it, and restores the enclosing skip state.</summary>
    /// <returns>True when the closed block was $IFDEF-style.</returns>
    function EndIf: Boolean;
    /// <summary>
    /// Applies an $ELSEIF to the innermost block: excluded when an earlier branch was taken, kept in an
    /// all-branches block, otherwise decided by ASkip; either way the block is switched to $IF mode.
    /// </summary>
    /// <param name="ASkip">True when the $ELSEIF condition is false (ignored when the branch is decided otherwise).</param>
    procedure ElseIf( ASkip: Boolean );
    /// <summary>
    /// True when the innermost block's next $ELSEIF branch depends on its condition: no earlier branch
    /// was taken, the block is not all-branches, and no enclosing branch is excluded.  When False the
    /// condition need not (and, in excluded text, should not) be evaluated.
    /// </summary>
    /// <returns>True when the $ELSEIF condition must be evaluated.</returns>
    function ElseIfNeedsCondition: Boolean;
    /// <summary>
    /// Opens a block whose condition cannot be judged ($IFOPT, or an $IF over unknown names): every branch
    /// is kept (see TIfdefStackItem.AllBranches); it stays excluded inside an excluded enclosing branch.
    /// </summary>
    /// <param name="AIsIfdef">False when an $IF opens the block.</param>
    procedure IfUnknown( AIsIfdef: Boolean );
    /// <summary>Enters an $ELSEIF branch whose condition cannot be judged: it and every later branch are kept.</summary>
    procedure ElseIfUnknown;
    /// <summary>Opens an $IF block.</summary>
    /// <param name="ASkip">True when the condition excludes the block's first branch.</param>
    procedure _If( ASkip: Boolean );
    /// <summary>Closes the innermost block for $IFEND and restores the enclosing skip state.</summary>
    /// <returns>True when the closed block was an $IF block; False when $IFEND closed an $IFDEF-style block.</returns>
    function IfEnd: Boolean;

    /// <summary>True while tokens are being excluded by a conditional block.</summary>
    property Skip: Boolean read FSkip;
    /// <summary>Number of the innermost open branch, 0 outside every block: two places with the same number are always
    /// compiled together.</summary>
    property Branch: Integer read GetBranch;
    /// <summary>The number of open blocks.</summary>
    property Count: Integer read GetCount;
    /// <summary>True when the innermost block has reached its $ELSE.</summary>
    property InElse: Boolean read GetInElse;
  end;

  /// <summary>
  /// Pascal preprocessor. Owns a stack of TDelphiLexer instances (one per active $INCLUDE) and
  /// emits tokens via GetToken with conditional-compilation rules applied.
  /// </summary>
  TDelphiPreprocessor = class( TObject )
  private
    /// <summary>Owned stack of lexers: the main file first, then one per active $INCLUDE; the last is the current one.</summary>
    FLexers: TObjectList;
    /// <summary>The lexer tokens are read from ( the last in FLexers ); nil once every lexer is exhausted.</summary>
    FCurLexer: TDelphiLexer;
    /// <summary>Owns every token GetToken has returned, keeping them valid until the preprocessor is destroyed.</summary>
    FTokens: TObjectList;

    /// <summary>Distinct names of the files passed to AddInclude.</summary>
    FIncludeFiles: TStrings;
    /// <summary>Handler for directives that have no registered handler.</summary>
    FOnDirective: TTokenEvent;
    /// <summary>Handler called for every comment token read.</summary>
    FOnComment: TTokenEvent;
    /// <summary>The defined conditional symbols ( case-insensitive keys, nil values ).</summary>
    FDefines: THashtable;
    /// <summary>Handler called for an $INCLUDE / $I directive in a branch that is not skipped.</summary>
    FOnIncludeFile: TIncludeEvent;
    /// <summary>Error handler; when assigned, Error calls it instead of raising.</summary>
    FOnError: TPreprocessorErrorEvent;
    /// <summary>The directive token being processed, or nil; the location used for errors that have no token of their own.</summary>
    FPreprocToken: TToken;

    /// <summary>Handlers for the directives the preprocessor interprets, by directive name.</summary>
    FCompilerDirectives: TTokenParserList;
    /// <summary>The open conditional blocks and the resulting skip state.</summary>
    FIfdefStack: TIfdefStack;
    /// <summary>Resolver for declared() in $IF expressions.</summary>
    FOnGetDeclared: TGetDeclaredEvent;
    /// <summary>Handler called for every token of an excluded branch.</summary>
    FOnSkippedToken: TTokenEvent;
    /// <summary>Resolver for identifiers used as values in $IF expressions.</summary>
    FOnGetConstValue: TGetConstValueEvent;

    /// <summary>Getter for Branch.</summary>
    /// <returns>The innermost open branch's number; 0 outside every block.</returns>
    function GetBranch: Integer;
    /// <summary>Getter for CurrentToken.</summary>
    /// <returns>The token GetToken returned last, or nil before the first.</returns>
    function GetCurrentToken: TToken;
    /// <summary>Getter for TokenCount.</summary>
    /// <returns>The number of tokens GetToken has returned.</returns>
    function GetTokenCount: Integer;
    /// <summary>Getter for Tokens.</summary>
    /// <param name="Index">Zero-based index, in the order GetToken returned them.</param>
    /// <returns>The token at Index.</returns>
    function GetTokenProp( Index: Integer ): TToken;
    /// <summary>Getter for CurrentFileName.</summary>
    /// <returns>The file name of the current lexer, or '' once every lexer is exhausted.</returns>
    function GetCurrentFileName: string;
  protected
    /// <summary>Registers the handlers for the directives the preprocessor interprets; descendants may add more.</summary>
    procedure InitCompilerDirectives; virtual;
    /// <summary>
    /// Extracts the directive name from a directive token and calls its handler; a directive with no handler goes to
    /// OnDirective unless the current branch is skipped.
    /// </summary>
    /// <param name="Token">The directive token.</param>
    /// <exception cref="EDelphiPreprocessor">The directive is malformed or its handler reports an error, and OnError is not assigned.</exception>
    procedure ProcessDirective( Token: TToken ); virtual;
    /// <summary>Reports an error at a token: calls OnError when assigned, otherwise raises.</summary>
    /// <param name="Fmt">Format string of the message.</param>
    /// <param name="Args">Arguments for Fmt.</param>
    /// <param name="Token">The token the error refers to; must not be nil.</param>
    /// <exception cref="EDelphiPreprocessor">OnError is not assigned; the message is prefixed with the file name and line.</exception>
    procedure Error( const Fmt: string; const Args: array of const; Token: TToken );
    /// <summary>Resolves an identifier used as a value in an $IF expression through OnGetConstValue.</summary>
    /// <param name="Name">The identifier.</param>
    /// <param name="Kind">Receives the token kind of the value; tkNone when it is not known.</param>
    /// <param name="Value">Receives the value as literal text; '' unless the handler changes it.</param>
    procedure GetConstValue( const Name: string; out Kind: TTokenKind; out Value: string ); virtual;
    /// <summary>Evaluates declared() through OnGetDeclared.</summary>
    /// <param name="Name">The identifier passed to declared().</param>
    /// <returns>The value OnGetDeclared supplies; jgUnknown when it is not assigned.</returns>
    function GetDeclared( const Name: string ): TJudgement; virtual;
    /// <summary>Evaluates defined().</summary>
    /// <param name="Name">The conditional symbol.</param>
    /// <returns>True when Name is currently defined.</returns>
    function GetDefined( const Name: string ): Boolean; virtual;

    /// <summary>Handlers for the directives the preprocessor interprets, by directive name.</summary>
    property CompilerDirectives: TTokenParserList read FCompilerDirectives;

    /// <summary>Judges the condition of an $IF or $ELSEIF.</summary>
    /// <param name="L">Lexer positioned after the directive's name.</param>
    /// <returns>The judgement; jgUnknown for a condition over names not known here, or one that cannot be read.</returns>
    function JudgeCondition( L: TDelphiLexer ): TJudgement;
    /// <summary>Handles $DEFINE: defines the symbol unless the current branch is skipped.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name.</param>
    /// <exception cref="EDelphiPreprocessor">No identifier follows, and OnError is not assigned.</exception>
    procedure ParseDefine( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $UNDEF: removes the symbol unless the current branch is skipped.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name.</param>
    /// <exception cref="EDelphiPreprocessor">No identifier follows, and OnError is not assigned.</exception>
    procedure ParseUndef( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $IFDEF: opens a block whose first branch is taken when the symbol is defined.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name.</param>
    /// <exception cref="EDelphiPreprocessor">No identifier follows, and OnError is not assigned.</exception>
    procedure ParseIfdef( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $IFNDEF: opens a block whose first branch is taken when the symbol is not defined.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name.</param>
    /// <exception cref="EDelphiPreprocessor">No identifier follows, and OnError is not assigned.</exception>
    procedure ParseIfndef( Token: TToken; L: TDelphiLexer );
    /// <summary>
    /// Handles $IFOPT: opens a block.  Compiler option states are not tracked, so both the first branch and its
    /// $ELSE are kept (an all-branches block): neither branch's declarations, such as uses entries, are dropped.
    /// </summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name.</param>
    /// <exception cref="EDelphiPreprocessor">No identifier follows, and OnError is not assigned.</exception>
    procedure ParseIfopt( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $ENDIF: closes the innermost block, whether $IF or $IFDEF-style.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name ( not used ).</param>
    /// <exception cref="EDelphiPreprocessor">No block is open, and OnError is not assigned.</exception>
    procedure ParseEndif( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $ELSE: switches the innermost block to its else branch.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name ( not used ).</param>
    /// <exception cref="EDelphiPreprocessor">No block is open or it already had an $ELSE, and OnError is not assigned.</exception>
    procedure ParseElse( Token: TToken; L: TDelphiLexer );
    /// <summary>
    /// Handles $ELSEIF: evaluates its expression when it can decide the branch (no earlier branch taken, the block
    /// not all-branches, no enclosing branch excluded) and applies the result to the innermost block.
    /// </summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned at the start of the expression.</param>
    /// <exception cref="EDelphiPreprocessor">No block is open, or the expression is invalid, and OnError is not assigned.</exception>
    procedure ParseElseif( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $IF: evaluates its expression ( unless skipping ) and opens an $IF block.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned at the start of the expression.</param>
    /// <exception cref="EDelphiPreprocessor">The expression is invalid, and OnError is not assigned.</exception>
    procedure ParseIf( Token: TToken; L: TDelphiLexer );
    /// <summary>Handles $IFEND: closes the innermost block, which must be an $IF block.</summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name ( not used ).</param>
    /// <exception cref="EDelphiPreprocessor">
    /// No block is open, or the closed block was $IFDEF-style ( "$ENDIF expected" ), and OnError is not assigned.
    /// </exception>
    procedure ParseIfEnd( Token: TToken; L: TDelphiLexer );
    /// <summary>
    /// Handles $INCLUDE / $I: unless skipping, extracts the file name ( quoted or bare ) and passes it to OnIncludeFile,
    /// whose handler is expected to load the file and call AddInclude.
    /// </summary>
    /// <param name="Token">The directive token, used for error locations.</param>
    /// <param name="L">Lexer positioned after the directive name.</param>
    /// <exception cref="EDelphiPreprocessor">The file name is missing or unterminated, and OnError is not assigned.</exception>
    procedure ParseInclude( Token: TToken; L: TDelphiLexer );
  public
    /// <summary>Creates a preprocessor for a source text, with CONDITIONALEXPRESSIONS defined.</summary>
    /// <param name="AFilename">File name of the source, used in error messages and token locations.</param>
    /// <param name="Text">The source text.</param>
    constructor Create( const AFilename: string; const Text: UTF8String );
    /// <summary>Frees the lexers, the definitions and every token returned, which become invalid.</summary>
    destructor Destroy; override;

    /// <summary>
    /// Pushes an include file's text as the current lexer, so GetToken reads it before resuming the including file;
    /// refuses a file already open more than 50 times ( include recursion ).
    /// </summary>
    /// <param name="Filename">File name of the include, recorded in IncludeFiles.</param>
    /// <param name="Text">The include file's text.</param>
    /// <exception cref="EDelphiPreprocessor">Include recursion, and OnError is not assigned.</exception>
    procedure AddInclude( const Filename: string; const Text: UTF8String ); overload;
    /// <summary>Defines a conditional symbol; does nothing when it is already defined.</summary>
    /// <param name="Name">The symbol ( case-insensitive ).</param>
    procedure Define( const Name: string );
    /// <summary>Removes a conditional symbol; does nothing when it is not defined.</summary>
    /// <param name="Name">The symbol ( case-insensitive ).</param>
    procedure Undefine( const Name: string );
    /// <summary>
    /// Returns the next token that survives conditional compilation: directives are processed and consumed, tokens in
    /// skipped branches are dropped, and include files are read in place.
    /// </summary>
    /// <param name="AllowComments">True to return comment tokens; otherwise they are only passed to OnComment.</param>
    /// <returns>The next token, owned by the preprocessor; nil at the end of the main file.</returns>
    /// <exception cref="EDelphiPreprocessor">A directive reports an error, and OnError is not assigned.</exception>
    function GetToken( AllowComments: Boolean = False ): TToken;

    /// <summary>Distinct names of the files passed to AddInclude.</summary>
    property IncludeFiles: TStrings read FIncludeFiles;
    /// <summary>The defined conditional symbols ( case-insensitive keys ).</summary>
    property Defines: THashtable read FDefines;

    /// <summary>Called for every comment token read, whether or not comments are returned.</summary>
    property OnComment: TTokenEvent read FOnComment write FOnComment;
    /// <summary>Called for a directive with no registered handler ( such as $R or $WARN ) in a branch that is not skipped.</summary>
    property OnDirective: TTokenEvent read FOnDirective write FOnDirective;
    /// <summary>Called with the file name of an $INCLUDE / $I directive; the handler loads the file and calls AddInclude.</summary>
    property OnIncludeFile: TIncludeEvent read FOnIncludeFile write FOnIncludeFile;
    /// <summary>When assigned, receives errors instead of Error raising EDelphiPreprocessor; processing then continues.</summary>
    property OnError: TPreprocessorErrorEvent read FOnError write FOnError;
    /// <summary>Called for every token ( not a comment or directive ) of an excluded branch, which is then freed.</summary>
    property OnSkippedToken: TTokenEvent read FOnSkippedToken write FOnSkippedToken;
    /// <summary>Resolves identifiers used as values in $IF expressions; unresolved ones are not known.</summary>
    property OnGetConstValue: TGetConstValueEvent read FOnGetConstValue write FOnGetConstValue;
    /// <summary>Evaluates declared() in $IF expressions; unresolved ones are not known.</summary>
    property OnGetDeclared: TGetDeclaredEvent read FOnGetDeclared write FOnGetDeclared;

    /// <summary>Number of the conditional branch holding the token GetToken returned last, 0 outside every block: tokens with
    /// the same number are always compiled together.</summary>
    property Branch: Integer read GetBranch;
    /// <summary>File name of the file being read ( the innermost include ), or '' at the end.</summary>
    property CurrentFileName: string read GetCurrentFileName;
    /// <summary>The token GetToken returned last, or nil before the first.</summary>
    property CurrentToken: TToken read GetCurrentToken;

    /// <summary>The number of tokens GetToken has returned.</summary>
    property TokenCount: Integer read GetTokenCount;
    /// <summary>Every token GetToken has returned, in order; owned by the preprocessor.</summary>
    property Tokens[ Index: Integer ]: TToken read GetTokenProp;
  end;

/// <summary>
/// Case-insensitive file name comparison; when either name contains '~' both are converted to their short ( 8.3 )
/// form first, so a short and a long form of the same existing file match.
/// </summary>
/// <param name="Filename1">First file name.</param>
/// <param name="Filename2">Second file name.</param>
/// <returns>True when the names refer to the same file.</returns>
function CompareFileName( const Filename1, Filename2: string ): Boolean;

/// <summary>
/// The conditional symbols the compiler predefines for a Windows target, so a source scan sees the
/// branches the compiler compiles: MSWINDOWS, UNICODE, CONDITIONALEXPRESSIONS, NATIVECODE, DCC,
/// ASSEMBLER, this compiler's VERnnn, and WIN32 / CPUX86 / CPU386 / CPU32BITS /
/// UNDERSCOREIMPORTNAME or WIN64 / CPUX64 / CPU64BITS.
/// </summary>
/// <param name="Platform">Target platform as the IDE names it: "Win64", or "Win32" (also the fallback for anything else).</param>
/// <returns>The predefined symbol names, upper case.</returns>
function PredefinedSymbols( const Platform: string ): TArray<string>;

/// <summary>The value of <c>CompilerVersion</c> or <c>RTLVersion</c> in a condition: that of the compiler this DLL was built
/// with, which is the IDE's own.</summary>
/// <param name="AName">The constant's name, in any case.</param>
/// <param name="AKind">Receives tkFloat; unchanged for any other name.</param>
/// <param name="AValue">Receives the version as source text; unchanged for any other name.</param>
procedure GetCompilerConstant( const AName: string; var AKind: TTokenKind; var AValue: string );

/// <summary>
/// Judges a <c>{$IF}</c> / <c>{$ELSEIF}</c> condition from the defines alone, by the preprocessor's own rules.  A
/// constant, a comparison and <c>Declared</c> have no known value here, so a condition that depends on one is not judged;
/// one that does not ( <c>Defined(A) or X</c> with A defined ) is.
/// </summary>
/// <param name="ACondition">The condition, without the directive's name.</param>
/// <param name="AIsDefined">Answers each symbol.</param>
/// <param name="AForThisCompiler">True to answer <c>CompilerVersion</c> and <c>RTLVersion</c> too ( <see
/// cref="GetCompilerConstant"/> ); False for what must hold for every compiler the unit is written for.</param>
/// <returns>The judgement; jgUnknown also for a condition that is empty or cannot be read.</returns>
function JudgeDefinedCondition( const ACondition: string; const AIsDefined: TDefinedQuery;
  AForThisCompiler: Boolean = False ): TJudgement;

implementation

uses
  System.Math;

resourcestring
  RsIncludeRecursion = 'Include recursion detected in file %s';
  RsUnknownCompilerDirective = 'Unknown compiler directive "%s"';
  RsIdentifierExpected = 'Identifier expected';
  RsFilenameExpected = 'Filename expected';
  RsStringEndMissing = 'String end is missing';
  RsNoIfdefOpen     = 'No conditional block open';
  RsExpected        = '%s expected';
  RsMultipleElseNotAllowed = '$ELSE already used';

function CompareFileName( const Filename1, Filename2: string ): Boolean;
var
  Fn1, Fn2          : string;
begin
  if ( Pos( '~', Filename1 ) > 0 ) or ( Pos( '~', Filename2 ) > 0 ) then
  begin
    Fn1             := ExtractShortPathName( Filename1 );
    Fn2             := ExtractShortPathName( Filename2 );
    Result          := ( Fn1 <> '' ) and ( Fn2 <> '' ) and ( CompareText( Fn1, Fn2 ) = 0 );
  end
  else
    Result          := CompareText( Filename1, Filename2 ) = 0; // it compared the empty locals, so every pair matched
end;

function PredefinedSymbols( const Platform: string ): TArray<string>;
begin
  Result            := [ 'MSWINDOWS', 'UNICODE', 'CONDITIONALEXPRESSIONS', 'NATIVECODE', 'DCC', 'ASSEMBLER',
    'WEAKREF', 'WEAKINTFREF', 'WEAK_NATIVEINT', 'MANAGED_RECORD',
    'VER' + IntToStr( Trunc( CompilerVersion * 10 ) ) ];

  if SameText( Platform, 'Win64' ) then
    Result          := Result + [ 'WIN64', 'CPUX64', 'CPU64BITS' ]
  else
    Result          := Result + [ 'WIN32', 'CPUX86', 'CPU386', 'CPU32BITS', 'UNDERSCOREIMPORTNAME' ];
end;

type
  /// <summary>A preprocessor over no text, whose symbols are answered by the caller: it only judges conditions.</summary>
  TConditionJudge = class( TDelphiPreprocessor )
  private
    /// <summary>Answers each symbol.</summary>
    FIsDefined: TDefinedQuery;
    /// <summary>Handler for OnGetConstValue.</summary>
    /// <param name="Sender">The preprocessor.</param>
    /// <param name="Name">The constant.</param>
    /// <param name="Kind">Receives the kind of its value; unchanged when it is not known.</param>
    /// <param name="Value">Receives its value.</param>
    procedure AnswerCompilerConstant( Sender: TObject; const Name: string; var Kind: TTokenKind; var Value: string );
  protected
    /// <summary>Asks the caller.</summary>
    /// <param name="Name">The conditional symbol.</param>
    /// <returns>True when the caller has it defined.</returns>
    function GetDefined( const Name: string ): Boolean; override;
  end;

function TConditionJudge.GetDefined( const Name: string ): Boolean;
begin
  Result            := FIsDefined( Name );
end;

procedure TConditionJudge.AnswerCompilerConstant( Sender: TObject; const Name: string; var Kind: TTokenKind; var Value: string );
begin
  GetCompilerConstant( Name, Kind, Value );
end;

procedure GetCompilerConstant( const AName: string; var AKind: TTokenKind; var AValue: string );
begin
  var rVersion      : Extended;
  if SameText( AName, 'CompilerVersion' ) then
    rVersion        := CompilerVersion
  else if SameText( AName, 'RTLVersion' ) then
    rVersion        := RTLVersion
  else
    Exit;
  AKind             := tkFloat;
  AValue            := FloatToStr( rVersion, TFormatSettings.Invariant );
end;

function JudgeDefinedCondition( const ACondition: string; const AIsDefined: TDefinedQuery;
  AForThisCompiler: Boolean ): TJudgement;
begin
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( ACondition ), {OwnsObjects:=}True );
  try
    var oJudge      := TConditionJudge.Create( '', '' );
    try
      oJudge.FIsDefined := AIsDefined;
      if AForThisCompiler then
        oJudge.OnGetConstValue := oJudge.AnswerCompilerConstant;
      Result        := oJudge.JudgeCondition( oLexer );
    finally
      oJudge.Free;
    end;
  finally
    oLexer.Free;
  end;
end;

type
  /// <summary>The type of an operand of a <c>$IF</c> condition.  ckAny: the source's own constant or function, whose type is
  /// not known either.</summary>
  TConditionKind = ( ckAny, ckBoolean, ckInteger, ckFloat, ckString );

  /// <summary>An operand of a <c>$IF</c> condition.</summary>
  TConditionValue = record
    /// <summary>Its type.</summary>
    Kind: TConditionKind;
    /// <summary>False: nothing but the type holds.</summary>
    Known: Boolean;
    /// <summary>An integer, or a Boolean as 0 or -1, so that and, or, xor and not are the same bit operations for both.</summary>
    Int: Int64;
    /// <summary>A float.</summary>
    Float: Double;
    /// <summary>True for a calculated float: the compiler calculates with more digits.</summary>
    Rounded: Boolean;
    /// <summary>A string, without its quotes.</summary>
    Str: string;
    /// <summary>True when a name went into it that may not be declared.  The compiler makes a condition True, whatever else
    /// it says, once it compares such a name.</summary>
    MayBeUndeclared: Boolean;
    /// <summary>An operand of which only the type is known.</summary>
    /// <param name="AKind">The type.</param>
    /// <returns>The operand.</returns>
    class function Unknown( AKind: TConditionKind ): TConditionValue; static;
    /// <summary>A Boolean.</summary>
    /// <param name="AValue">The value.</param>
    /// <returns>The operand.</returns>
    class function OfBoolean( AValue: Boolean ): TConditionValue; static;
    /// <summary>An integer as written.</summary>
    /// <param name="AValue">The value.</param>
    /// <returns>The operand.</returns>
    class function OfInteger( AValue: Int64 ): TConditionValue; static;
    /// <summary>A calculated integer; not known outside 32 bits, where the compiler's own width decides.</summary>
    /// <param name="AValue">The value.</param>
    /// <returns>The operand.</returns>
    class function OfResult( AValue: Int64 ): TConditionValue; static;
    /// <summary>Whether it is a known integer of 32 bits, the only kind calculated with.</summary>
    /// <returns>True when it is.</returns>
    function IsInt32: Boolean;
    /// <summary>The value of a known integer or float.</summary>
    /// <returns>The value.</returns>
    function AsFloat: Double;
  end;

  /// <summary>
  /// Judges a <c>$IF</c> or <c>$ELSEIF</c> condition as the compiler does: not and the sign bind first, then * / div mod and
  /// shl shr, then + - or xor, and the comparisons last, so <c>FLAGS and 4 = 0</c> is <c>( FLAGS and 4 ) = 0</c>.  An operand
  /// whose value is not known leaves the condition open, unless the other operand settles it.  What the compiler does was
  /// measured with dcc64; the answers are the table in TestDelphiPreprocDUnitX.
  /// </summary>
  /// <remarks>Start Parameters conditions are another language, in which a comparison binds before and / or:
  /// <c>TExpressionParser</c>.</remarks>
  TConditionEvaluator = class( TObject )
  private
    /// <summary>Answers for the names ( not owned ).</summary>
    FPreprocessor: TDelphiPreprocessor;
    /// <summary>Supplies the condition's tokens ( not owned ).</summary>
    FLexer: TDelphiLexer;
    /// <summary>The token to be read next; nil at the end.</summary>
    FLook: TToken;
    /// <summary>Gives the condition up.</summary>
    /// <param name="AReason">Why.</param>
    /// <exception cref="EConditionNotJudged">Always raised.</exception>
    procedure NotJudged( const AReason: string );
    /// <summary>Whether the next token is one of these.</summary>
    /// <param name="AKinds">The kinds.</param>
    /// <returns>True when it is; False at the end.</returns>
    function LooksAt( const AKinds: array of TTokenKind ): Boolean;
    /// <summary>Reads a token that must be there.</summary>
    /// <param name="AKind">Its kind.</param>
    /// <exception cref="EConditionNotJudged">Raised when another comes.</exception>
    procedure Expect( AKind: TTokenKind );
    /// <summary>Reads the next token.</summary>
    /// <returns>Its kind.</returns>
    function Take: TTokenKind;
    /// <summary>Reads a name.</summary>
    /// <returns>The name.</returns>
    /// <exception cref="EConditionNotJudged">Raised when something else comes.</exception>
    function TakeName: string;
    /// <summary>Evaluates comparisons, from left to right.</summary>
    /// <returns>The value.</returns>
    function Relation: TConditionValue;
    /// <summary>Evaluates + - or xor, from left to right.</summary>
    /// <returns>The value.</returns>
    function Sum: TConditionValue;
    /// <summary>Evaluates * / div mod and shl shr, from left to right.</summary>
    /// <returns>The value.</returns>
    function Product: TConditionValue;
    /// <summary>Evaluates a sign, not, a parenthesis, a literal or a name.</summary>
    /// <returns>The value.</returns>
    function Factor: TConditionValue;
    /// <summary>Evaluates a name: True, False, a constant or a call.</summary>
    /// <returns>The value.</returns>
    function NameValue: TConditionValue;
    /// <summary>Evaluates the argument list of Defined or Declared.</summary>
    /// <param name="ADefined">True for Defined.</param>
    /// <returns>The value.</returns>
    function SymbolTest( ADefined: Boolean ): TConditionValue;
    /// <summary>The value of a literal.</summary>
    /// <param name="AKind">The token's kind; any but a number or a string gives an operand not known.</param>
    /// <param name="AText">The token's text.</param>
    /// <returns>The value.</returns>
    function Literal( AKind: TTokenKind; const AText: string ): TConditionValue;
    /// <summary>Evaluates an operator.</summary>
    /// <param name="AOperator">The operator.</param>
    /// <param name="ALeft">The left operand.</param>
    /// <param name="ARight">The right operand.</param>
    /// <returns>The value.</returns>
    function Combine( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
    /// <summary>Evaluates and, or, xor.</summary>
    /// <param name="AOperator">The operator.</param>
    /// <param name="ALeft">The left operand.</param>
    /// <param name="ARight">The right operand.</param>
    /// <returns>The value.</returns>
    function BitOperation( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
    /// <summary>Evaluates div, mod, shl, shr.</summary>
    /// <param name="AOperator">The operator.</param>
    /// <param name="ALeft">The left operand.</param>
    /// <param name="ARight">The right operand.</param>
    /// <returns>The value.</returns>
    function IntegerOperation( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
    /// <summary>Evaluates + - * /.</summary>
    /// <param name="AOperator">The operator.</param>
    /// <param name="ALeft">The left operand.</param>
    /// <param name="ARight">The right operand.</param>
    /// <returns>The value.</returns>
    function Arithmetic( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
    /// <summary>Evaluates a comparison.</summary>
    /// <param name="AOperator">The operator.</param>
    /// <param name="ALeft">The left operand.</param>
    /// <param name="ARight">The right operand.</param>
    /// <returns>A Boolean.</returns>
    function Comparison( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
  public
    /// <summary>Creates the evaluator of one condition.</summary>
    /// <param name="APreprocessor">Answers for the names.</param>
    /// <param name="ALexer">Lexer positioned at the start of the condition.</param>
    constructor Create( APreprocessor: TDelphiPreprocessor; ALexer: TDelphiLexer );
    /// <summary>Judges the condition.</summary>
    /// <returns>The judgement; jgUnknown when it depends on an operand that is not known.</returns>
    /// <exception cref="EConditionNotJudged">Raised for text the compiler would refuse, or that is not supported.</exception>
    function Judge: TJudgement;
  end;

{ TConditionValue }

class function TConditionValue.Unknown( AKind: TConditionKind ): TConditionValue;
begin
  Result            := Default( TConditionValue );
  Result.Kind       := AKind;
end;

class function TConditionValue.OfBoolean( AValue: Boolean ): TConditionValue;
begin
  Result            := Unknown( ckBoolean );
  Result.Known      := True;
  Result.Int        := -Ord( AValue );
end;

class function TConditionValue.OfInteger( AValue: Int64 ): TConditionValue;
begin
  Result            := Unknown( ckInteger );
  Result.Known      := True;
  Result.Int        := AValue;
end;

class function TConditionValue.OfResult( AValue: Int64 ): TConditionValue;
begin
  Result            := OfInteger( AValue );
  if not Result.IsInt32 then
    Result          := Unknown( ckInteger );
end;

function TConditionValue.IsInt32: Boolean;
begin
  Result            := Known and ( Kind = ckInteger ) and ( Int >= Low( Integer ) ) and ( Int <= High( Integer ) );
end;

function TConditionValue.AsFloat: Double;
begin
  if Kind = ckInteger then
    Result          := Int
  else
    Result          := Float;
end;

{ TConditionEvaluator }

constructor TConditionEvaluator.Create( APreprocessor: TDelphiPreprocessor; ALexer: TDelphiLexer );
begin
  inherited Create;
  FPreprocessor     := APreprocessor;
  FLexer            := ALexer;
end;

procedure TConditionEvaluator.NotJudged( const AReason: string );
begin
  raise EConditionNotJudged.Create( AReason );
end;

function TConditionEvaluator.LooksAt( const AKinds: array of TTokenKind ): Boolean;
begin
  Result            := False;
  if FLook <> nil then
    for var eKind in AKinds do
      if FLook.Kind = eKind then
        Exit( True );
end;

function TConditionEvaluator.Take: TTokenKind;
begin
  if FLook = nil then
    NotJudged( 'Unexpected end of the condition' );
  Result            := FLook.Kind;
  FLook             := FLexer.GetToken;
end;

procedure TConditionEvaluator.Expect( AKind: TTokenKind );
begin
  if Take <> AKind then
    NotJudged( 'Unexpected token' );
end;

function TConditionEvaluator.TakeName: string;
begin
  // From tkI_if on a word is reserved; the kinds before it are names as well
  if ( FLook = nil ) or ( FLook.Kind < tkIdent ) or ( FLook.Kind >= tkI_if ) then
    NotJudged( 'Identifier expected' );
  Result            := FLook.Value;
  Take;
end;

function TConditionEvaluator.Judge: TJudgement;
begin
  FLook             := FLexer.GetToken;
  var rValue        := Relation;
  if FLook <> nil then
    NotJudged( 'Unexpected token: ' + FLook.Value );
  if rValue.Kind not in [ ckAny, ckBoolean ] then
    NotJudged( 'The condition is not a Boolean' );
  if not rValue.Known or ( rValue.MayBeUndeclared and ( rValue.Int = 0 ) ) then
    Result          := jgUnknown
  else if rValue.Int <> 0 then
    Result          := jgTrue
  else
    Result          := jgFalse;
end;

function TConditionEvaluator.Relation: TConditionValue;
begin
  Result            := Sum;
  while LooksAt( [ tkEqual, tkNotEqual, tkLessThan, tkGreaterThan, tkLessEqualThan, tkGreaterEqualThan ] ) do
  begin
    var eOperator   := Take;
    Result          := Combine( eOperator, Result, Sum );
  end;
end;

function TConditionEvaluator.Sum: TConditionValue;
begin
  Result            := Product;
  while LooksAt( [ tkPlus, tkMinus, tkI_or, tkI_xor ] ) do
  begin
    var eOperator   := Take;
    Result          := Combine( eOperator, Result, Product );
  end;
end;

function TConditionEvaluator.Product: TConditionValue;
begin
  Result            := Factor;
  while LooksAt( [ tkMultiply, tkDivide, tkI_div, tkI_mod, tkI_and, tkI_shl, tkI_shr ] ) do
  begin
    var eOperator   := Take;
    Result          := Combine( eOperator, Result, Factor );
  end;
end;

function TConditionEvaluator.Factor: TConditionValue;
begin
  if FLook = nil then
    NotJudged( 'Unexpected end of the condition' );
  case FLook.Kind of
    tkPlus, tkMinus:
      // 0 - x and 0 + x have the type and the value of the signed operand, but for a string
      begin
        var eSign   := Take;
        Result      := Factor;
        if Result.Kind = ckString then
          NotJudged( 'A string has no sign' );
        Result      := Combine( eSign, TConditionValue.OfInteger( 0 ), Result );
      end;
    tkI_not:
      begin
        Take;
        Result      := Factor;
        if Result.Kind in [ ckFloat, ckString ] then
          NotJudged( 'not needs a Boolean or an integer' );
        if Result.Known and ( Result.Kind = ckInteger ) and not Result.IsInt32 then
          Result    := TConditionValue.Unknown( ckInteger )
        else
          Result.Int := not Result.Int;
      end;
    tkLParan:
      begin
        Take;
        Result      := Relation;
        Expect( tkRParan );
      end;
    tkInt, tkFloat, tkString:
      begin
        Result      := Literal( FLook.Kind, FLook.Value );
        Take;
      end;
  else
    Result          := NameValue;
  end;
end;

function TConditionEvaluator.NameValue: TConditionValue;
begin
  var sName         := TakeName;
  if SameText( sName, 'True' ) or SameText( sName, 'False' ) then
    Result          := TConditionValue.OfBoolean( SameText( sName, 'True' ) )
  else if SameText( sName, 'Defined' ) or SameText( sName, 'Declared' ) then
    Result          := SymbolTest( SameText( sName, 'Defined' ) )
  else if LooksAt( [ tkLParan ] ) then
  begin
    // SizeOf, High, ...: read over.  SizeOf is never undeclared; of the others that is not checked.
    var iDepth      := 0;
    repeat
      case Take of // any other token only stands between them
        tkLParan: Inc( iDepth );
        tkRParan: Dec( iDepth );
      end;
    until iDepth = 0;
    Result          := TConditionValue.Unknown( ckAny );
    Result.MayBeUndeclared := not SameText( sName, 'SizeOf' );
  end
  else
  begin
    var eKind       : TTokenKind;
    var sValue      : string;
    FPreprocessor.GetConstValue( sName, eKind, sValue );
    Result          := Literal( eKind, sValue );
    Result.MayBeUndeclared := not Result.Known and not SameText( sName, 'CompilerVersion' ) and
      not SameText( sName, 'RTLVersion' );
  end;
end;

function TConditionEvaluator.SymbolTest( ADefined: Boolean ): TConditionValue;
begin
  Expect( tkLParan );
  var sSymbol       := TakeName;
  Expect( tkRParan );
  if ADefined then
    Result          := TConditionValue.OfBoolean( FPreprocessor.GetDefined( sSymbol ) )
  else
  begin
    var eDeclared   := FPreprocessor.GetDeclared( sSymbol );
    if eDeclared = jgUnknown then
      Result        := TConditionValue.Unknown( ckBoolean )
    else
      Result        := TConditionValue.OfBoolean( eDeclared = jgTrue );
  end;
end;

function TConditionEvaluator.Literal( AKind: TTokenKind; const AText: string ): TConditionValue;
begin
  Result            := TConditionValue.Unknown( ckAny );
  case AKind of
    tkInt:
      begin
        var iValue  : Int64;
        // "_" is a digit separator.  Above High( Int64 ) the value comes back negative.
        if not TryStrToInt64( AText.Replace( '_', '' ), iValue ) or ( iValue < 0 ) then
          NotJudged( AText + ' is no valid integer value' );
        Result      := TConditionValue.OfInteger( iValue );
      end;
    tkFloat:
      begin
        Result.Kind := ckFloat;
        Result.Known := TryStrToFloat( AText.Replace( '_', '' ), Result.Float, TFormatSettings.Invariant );
        if not Result.Known then
          NotJudged( AText + ' is no valid float value' );
      end;
    tkString:
      begin
        Result.Kind := ckString;
        // '...' on one line; #nn and a string still being typed stay unknown
        Result.Known := ( Length( AText ) >= 2 ) and AText.StartsWith( '''' ) and AText.EndsWith( '''' );
        if Result.Known then
          Result.Str := AText.Substring( 1, Length( AText ) - 2 ).Replace( '''''', '''' );
      end;
  end;
end;

function TConditionEvaluator.Combine( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
begin
  case AOperator of
    tkI_and, tkI_or, tkI_xor: Result := BitOperation( AOperator, ALeft, ARight );
    tkI_div, tkI_mod, tkI_shl, tkI_shr: Result := IntegerOperation( AOperator, ALeft, ARight );
    tkPlus, tkMinus, tkMultiply, tkDivide: Result := Arithmetic( AOperator, ALeft, ARight );
  else
    Result          := Comparison( AOperator, ALeft, ARight );
  end;

  if ( Result.Kind <> ckBoolean ) or ( AOperator not in [ tkI_and, tkI_or, tkI_xor ] ) then
    Result.MayBeUndeclared := ALeft.MayBeUndeclared or ARight.MayBeUndeclared
  else
  begin
    // The compiler does not look at the right side of "False and" and "True or", and it refuses an undeclared name that
    // stands beside a Boolean by itself.
    var bSkipsRight := ALeft.Known and ( ( ( AOperator = tkI_and ) and ( ALeft.Int = 0 ) ) or
      ( ( AOperator = tkI_or ) and ( ALeft.Int <> 0 ) ) );
    Result.MayBeUndeclared := ( ALeft.MayBeUndeclared and ( ALeft.Kind = ckBoolean ) ) or
      ( ARight.MayBeUndeclared and ( ARight.Kind = ckBoolean ) and not bSkipsRight );
  end;
end;

function TConditionEvaluator.BitOperation( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;

  /// <summary>Whether an operand settles the result whatever the other one is: 0 an and, all bits set an or.</summary>
  /// <param name="AOperand">The operand.</param>
  /// <returns>True when it does; the result is then that operand.</returns>
  function Settles( const AOperand: TConditionValue ): Boolean;
  begin
    Result          := AOperand.Known and ( ( ( AOperator = tkI_and ) and ( AOperand.Int = 0 ) ) or
      ( ( AOperator = tkI_or ) and ( AOperand.Int = -1 ) ) );
  end;

begin
  var eKind         := ALeft.Kind;
  if eKind = ckAny then
    eKind           := ARight.Kind;
  if ( eKind in [ ckFloat, ckString ] ) or ( ( ARight.Kind <> ckAny ) and ( ARight.Kind <> eKind ) ) then
    NotJudged( 'and, or and xor need two Booleans or two integers' );
  Result            := TConditionValue.Unknown( eKind );
  if Settles( ALeft ) then
    Result          := ALeft
  else if Settles( ARight ) then
    Result          := ARight
  else if ( eKind = ckBoolean ) and ALeft.Known and ARight.Known or ALeft.IsInt32 and ARight.IsInt32 then
  begin
    Result          := ALeft;
    case AOperator of
      tkI_and: Result.Int := ALeft.Int and ARight.Int;
      tkI_or: Result.Int := ALeft.Int or ARight.Int;
      tkI_xor: Result.Int := ALeft.Int xor ARight.Int;
    else
      raise EArgumentException.Create( 'TConditionEvaluator.BitOperation: operator' );
    end;
  end;
end;

function TConditionEvaluator.IntegerOperation( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
begin
  if ( ALeft.Kind not in [ ckAny, ckInteger ] ) or ( ARight.Kind not in [ ckAny, ckInteger ] ) then
    NotJudged( 'div, mod, shl and shr need two integers' );
  if ( AOperator in [ tkI_div, tkI_mod ] ) and ARight.Known and ( ARight.Int = 0 ) then
    NotJudged( 'Division by zero' );
  Result            := TConditionValue.Unknown( ckInteger );
  if ALeft.IsInt32 and ARight.IsInt32 then
    case AOperator of
      tkI_div: Result := TConditionValue.OfResult( ALeft.Int div ARight.Int );
      tkI_mod: Result := TConditionValue.OfResult( ALeft.Int mod ARight.Int );
      // As the processor does it: in 32 bits, with the lowest five bits of the count
      tkI_shl: Result := TConditionValue.OfResult( Int32( ( ALeft.Int shl ( ARight.Int and 31 ) ) and $FFFFFFFF ) );
      tkI_shr: Result := TConditionValue.OfResult( ( ALeft.Int and $FFFFFFFF ) shr ( ARight.Int and 31 ) );
    else
      raise EArgumentException.Create( 'TConditionEvaluator.IntegerOperation: operator' );
    end;
end;

function TConditionEvaluator.Arithmetic( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
begin
  if ( ALeft.Kind = ckBoolean ) or ( ARight.Kind = ckBoolean ) then
    NotJudged( 'A Boolean is no number' );
  if ( ALeft.Kind = ckString ) or ( ARight.Kind = ckString ) then
  begin
    if ( AOperator <> tkPlus ) or ( ALeft.Kind not in [ ckAny, ckString ] ) or ( ARight.Kind not in [ ckAny, ckString ] ) then
      NotJudged( 'A string is no number' );
    Result          := TConditionValue.Unknown( ckString );
    Result.Known    := ALeft.Known and ARight.Known;
    Result.Str      := ALeft.Str + ARight.Str;
    Exit;
  end;
  if ( AOperator = tkDivide ) and ARight.Known and ( ARight.AsFloat = 0 ) then
    NotJudged( 'Division by zero' );

  if ( AOperator <> tkDivide ) and ( ALeft.Kind = ckInteger ) and ( ARight.Kind = ckInteger ) then
  begin
    Result          := TConditionValue.Unknown( ckInteger );
    if ALeft.IsInt32 and ARight.IsInt32 then
      case AOperator of
        tkPlus: Result := TConditionValue.OfResult( ALeft.Int + ARight.Int );
        tkMinus: Result := TConditionValue.OfResult( ALeft.Int - ARight.Int );
        tkMultiply: Result := TConditionValue.OfResult( ALeft.Int * ARight.Int );
      else
        raise EArgumentException.Create( 'TConditionEvaluator.Arithmetic: operator' );
      end;
    Exit;
  end;

  if ( AOperator <> tkDivide ) and ( ( ALeft.Kind = ckAny ) or ( ARight.Kind = ckAny ) ) then
    Exit( TConditionValue.Unknown( ckAny ) );
  Result            := TConditionValue.Unknown( ckFloat );
  Result.Known      := ALeft.Known and ARight.Known;
  Result.Rounded    := True;
  if Result.Known then
    case AOperator of
      tkPlus: Result.Float := ALeft.AsFloat + ARight.AsFloat;
      tkMinus: Result.Float := ALeft.AsFloat - ARight.AsFloat;
      tkMultiply: Result.Float := ALeft.AsFloat * ARight.AsFloat;
      tkDivide: Result.Float := ALeft.AsFloat / ARight.AsFloat;
    else
      raise EArgumentException.Create( 'TConditionEvaluator.Arithmetic: operator' );
    end;
end;

function TConditionEvaluator.Comparison( AOperator: TTokenKind; const ALeft, ARight: TConditionValue ): TConditionValue;
const
  NUMBERS           = [ ckInteger, ckFloat ];
begin
  if ( ALeft.Kind <> ckAny ) and ( ARight.Kind <> ckAny ) and ( ALeft.Kind <> ARight.Kind ) and
    not ( ( ALeft.Kind in NUMBERS ) and ( ARight.Kind in NUMBERS ) ) then
    NotJudged( 'The two sides of the comparison do not match' );
  Result            := TConditionValue.Unknown( ckBoolean );
  if not ALeft.Known or not ARight.Known then
    Exit;

  var iOrder        : Integer;
  if ALeft.Kind = ckString then
    iOrder          := CompareStr( ALeft.Str, ARight.Str )
  else if ALeft.Kind = ckBoolean then
    iOrder          := CompareValue( ARight.Int, ALeft.Int ) // True is -1 here
  else if ( ALeft.Kind = ckInteger ) and ( ARight.Kind = ckInteger ) then
    iOrder          := CompareValue( ALeft.Int, ARight.Int )
  else
  begin
    var dLeft       := ALeft.AsFloat;
    var dRight      := ARight.AsFloat;
    // So near that the digits lost here may be the whole difference ( 0.1 + 0.2 = 0.3 )
    if ( ALeft.Rounded or ARight.Rounded ) and ( dLeft <> dRight ) and SameValue( dLeft, dRight ) then
      Exit;
    iOrder          := Ord( dLeft > dRight ) - Ord( dLeft < dRight );
  end;

  case AOperator of
    tkEqual: Result := TConditionValue.OfBoolean( iOrder = 0 );
    tkNotEqual: Result := TConditionValue.OfBoolean( iOrder <> 0 );
    tkLessThan: Result := TConditionValue.OfBoolean( iOrder < 0 );
    tkGreaterThan: Result := TConditionValue.OfBoolean( iOrder > 0 );
    tkLessEqualThan: Result := TConditionValue.OfBoolean( iOrder <= 0 );
    tkGreaterEqualThan: Result := TConditionValue.OfBoolean( iOrder >= 0 );
  else
    raise EArgumentException.Create( 'TConditionEvaluator.Comparison: operator' );
  end;
end;

{ TTokenParserList }

procedure TTokenParserList.Add( const Name: string; Method: TTokenParserMethod );
begin
  inherited Add( Name, TTokenParserItem.Create( Method ) );
end;

function TTokenParserList.GetMethod( const Name: string ): TTokenParserMethod;
var
  Item              : TTokenParserItem;
begin
  Item              := TTokenParserItem( Values[ Name ] );
  if Item <> nil then
    Result          := Item.Method
  else
    Result          := nil;
end;

{ TTokenParserItem }

constructor TTokenParserItem.Create( AMethod: TTokenParserMethod );
begin
  inherited Create;
  FMethod           := AMethod;
end;

{ TDelphiPreprocessor }

constructor TDelphiPreprocessor.Create( const AFilename: string; const Text: UTF8String );
begin
  inherited Create;
  FLexers           := TObjectList.Create;
  FLexers.Add( TDelphiLexer.Create( AFilename, Text, {OwnsObjects:=}False ) );
  FCurLexer         := TDelphiLexer( FLexers[ 0 ] );
  FDefines          := THashtable.Create( False );
  FIncludeFiles     := TStringList.Create;
  FTokens           := TObjectList.Create;
  FIfdefStack       := TIfdefStack.Create;

  FCompilerDirectives := TTokenParserList.Create( False );
  InitCompilerDirectives;
  Define( 'CONDITIONALEXPRESSIONS' );
end;

destructor TDelphiPreprocessor.Destroy;
begin
  FIfdefStack.Free;
  FCompilerDirectives.Free;
  FIncludeFiles.Free;
  FDefines.Free;
  FLexers.Free;
  FTokens.Free; // from here on all tokens are invalid
  inherited Destroy;
end;

procedure TDelphiPreprocessor.AddInclude( const Filename: string; const Text: UTF8String );
var
  InclCount, i      : Integer;
begin
  // detect include recursion
  InclCount         := 0;
  for i := 0 to FLexers.Count - 1 do
    if CompareFileName( TDelphiLexer( FLexers[ i ] ).Filename, Filename ) then
      Inc( InclCount );
  if InclCount > 50 then
  begin
    Self.Error( RsIncludeRecursion, [ ExtractFileName( Filename ) ], FPreprocToken );
    Exit;
  end;

  FCurLexer         := TDelphiLexer.Create( Filename, Text, {OwnsObjects:=}False );
  FCurLexer.SupportMacroTokens := TDelphiLexer( FLexers[ 0 ] ).SupportMacroTokens;
  FLexers.Add( FCurLexer );

  if FIncludeFiles.IndexOf( Filename ) < 0 then
    FIncludeFiles.Add( Filename );
end;

function TDelphiPreprocessor.GetCurrentFileName: string;
begin
  if FCurLexer <> nil then
    Result          := FCurLexer.Filename
  else
    Result          := '';
end;

function TDelphiPreprocessor.GetBranch: Integer;
begin
  Result            := FIfdefStack.Branch;
end;

function TDelphiPreprocessor.GetCurrentToken: TToken;
begin
  if FTokens.Count > 0 then
    Result          := TToken( FTokens[ FTokens.Count - 1 ] )
  else
    Result          := nil;
end;

procedure TDelphiPreprocessor.Define( const Name: string );
begin
  if not FDefines.Contains( Name ) then
    FDefines.Add( Name, nil );
end;

procedure TDelphiPreprocessor.Undefine( const Name: string );
begin
  FDefines.Remove( Name );
end;

procedure TDelphiPreprocessor.InitCompilerDirectives;
begin
  CompilerDirectives.Add( 'define', ParseDefine );
  CompilerDirectives.Add( 'undef', ParseUndef );
  CompilerDirectives.Add( 'ifdef', ParseIfdef );
  CompilerDirectives.Add( 'ifopt', ParseIfopt );
  CompilerDirectives.Add( 'ifndef', ParseIfndef );
  CompilerDirectives.Add( 'endif', ParseEndif );
  CompilerDirectives.Add( 'else', ParseElse );
  CompilerDirectives.Add( 'if', ParseIf );
  CompilerDirectives.Add( 'ifend', ParseIfend );
  CompilerDirectives.Add( 'elseif', ParseElseif );

  CompilerDirectives.Add( 'i', ParseInclude );
  CompilerDirectives.Add( 'include', ParseInclude );
end;

function TDelphiPreprocessor.GetToken( AllowComments: Boolean ): TToken;
begin
  if Assigned( FCurLexer ) then
  begin
    Result          := nil;
    // A token is owned by FTokens only once it is returned.  One the lexer handed over, that a directive
    // handler or OnComment then raised on, is freed here: it used to leak with its strings.
    try
      repeat
        FreeAndNil( Result ); // nil, so a raise from the lexer below cannot free it twice
        Result      := FCurLexer.GetToken;
        if Result = nil then
        begin
          // lexer has no further tokens, return to previous lexer
          FLexers.Delete( FLexers.Count - 1 );
          if FLexers.Count > 0 then
          begin
            FCurLexer := TDelphiLexer( FLexers[ FLexers.Count - 1 ] );
            Continue; // next token
          end
          else
          begin
            FCurLexer := nil;
            // there are no more lexers available
            Break; // ignore FIfdefStack.Skip and return
          end;
        end
        else
        begin
          // evaluate preprocessor tokens and remove comments
          if Result.Kind = tkComment then
          begin
            if Assigned( FOnComment ) then
              FOnComment( Self, Result );
            if not AllowComments then
              Continue; // next token
          end
          else if Result.Kind = tkDirective then
          begin
            ProcessDirective( Result );
            Continue; // next token
          end;
        end;

        if not FIfdefStack.Skip then
          Break;
        if Assigned( FOnSkippedToken ) then
          FOnSkippedToken( Self, Result );
      until False; // for "continue"
    except
      Result.Free;
      raise;
    end;

    if Result <> nil then
      FTokens.Add( Result );
  end
  else
    Result          := nil;
end;

procedure TDelphiPreprocessor.ProcessDirective( Token: TToken );
var
  ps                : Integer;
  Opt               : string;
  S                 : string;
  L                 : TDelphiLexer;
  NameToken         : TToken;
  TokenParser       : TTokenParserMethod;
begin
  FPreprocToken     := Token;
  try
    S               := Token.Value;
    ps              := Pos( '$', S );
    // Without its closing } or *): a directive left open at the end of the text keeps its last character.
    var iEnd        := Length( S );
    if ( ps = 2 ) and S.EndsWith( '}' ) then
      Dec( iEnd )
    else if ( ps = 3 ) and S.EndsWith( '*)' ) and ( iEnd >= 5 ) then
      Dec( iEnd, 2 );
    Opt             := Copy( S, ps + 1, iEnd - ps );

    L               := TDelphiLexer.Create( '', UTF8Encode( Opt ), {OwnsObjects:=}True ); // we do not put the tokens into the FTokens list
    try
      NameToken     := L.GetToken;
      if ( NameToken = nil ) or ( NameToken.Kind < tkIdent ) then
      begin
        Self.Error( RsUnknownCompilerDirective, [ ], Token );
        Exit;
      end;

      TokenParser   := CompilerDirectives[ NameToken.Value ];
      if Assigned( TokenParser ) then
        TokenParser( Token, L )
      else if not FIfdefStack.Skip and Assigned( FOnDirective ) then
        FOnDirective( Self, Token );
      { TODO : reactivate when all directives are parsed };
      //Error(RsUnknownCompilerDirective, [NameToken.Value], Token);
    finally
      L.Free;
    end;

  finally
    FPreprocToken   := nil;
  end;
end;

procedure TDelphiPreprocessor.Error( const Fmt: string; const Args: array of const;
  Token: TToken );
begin
  Assert( Token <> nil );
  if Assigned( FOnError ) then
    FOnError( Self, Format( Fmt, Args ), Token )
  else
    raise EDelphiPreprocessor.CreateFmt( '%s(%d): %s',
      [ Token.Filename, ( Token.Line + 1 ), Format( Fmt, Args ) ] );
end;

procedure TDelphiPreprocessor.ParseInclude( Token: TToken; L: TDelphiLexer );
var
  S, Filename       : string;
  i                 : Integer;
  Len               : Integer;
begin
  if FIfdefStack.Skip then
    Exit;

  Filename          := Trim( Copy( UTF8ToString( L.Text ), L.Index, MaxInt ) );
  if Filename = '' then
  begin
    Self.Error( RsFilenameExpected, [ ], Token );
    Exit; // an OnError handler that does not raise must not reach Filename[1]
  end;
  // {$I+} and {$I-} are the I/O-checking switch, not an include, alone or with others ( {$I-,R-} ).
  if not IsIncludeDirectiveText( UTF8ToString( L.Text ) ) then
    Exit;
  Len               := Length( Filename );
  if Filename[ 1 ] = '''' then
  begin
    S               := Filename;
    Filename        := '';
    for i := 2 to Len do
      if S[ i ] = '''' then
      begin
        Filename    := Copy( S, 2, i - 2 );
        Break;
      end;
    if Filename = '' then
    begin
      Self.Error( RsStringEndMissing, [ ], Token );
      Exit;
    end;
  end
  else
  begin
    i               := 2;
    while ( i <= Len ) and ( Filename[ i ] > ' ' ) do
      Inc( i );
    Filename        := Copy( Filename, 1, i - 1 );
  end;

  if Assigned( FOnIncludeFile ) then
    FOnIncludeFile( Self, ExpandIncludeName( Filename, CurrentFileName ) );
end;

procedure TDelphiPreprocessor.ParseIfEnd( Token: TToken; L: TDelphiLexer );
begin
  if FIfdefStack.Count = 0 then
    Self.Error( RsNoIfdefOpen, [ ], Token )
  else if not FIfdefStack.IfEnd then
    Self.Error( RsExpected, [ '$ENDIF' ], Token );
end;

procedure TDelphiPreprocessor.ParseEndif( Token: TToken; L: TDelphiLexer );
begin
  // $ENDIF closes $IFDEF, $IFNDEF, $IFOPT and - since XE4 - $IF as well, so which kind of block it
  // closes is not checked (it used to demand $IFEND for $IF and raise on legal code).
  if FIfdefStack.Count = 0 then
    Self.Error( RsNoIfdefOpen, [ ], Token )
  else
    FIfdefStack.EndIf;
end;

function TDelphiPreprocessor.JudgeCondition( L: TDelphiLexer ): TJudgement;
begin
  var oEvaluator    := TConditionEvaluator.Create( Self, L );
  try
    try
      Result        := oEvaluator.Judge;
    except
      // Text this parser does not know ( an operator, a condition still being typed ) does not stop the parse.
      on E: EConditionNotJudged do
        Result      := jgUnknown;
    end;
  finally
    oEvaluator.Free;
  end;
end;

procedure TDelphiPreprocessor.ParseIf( Token: TToken; L: TDelphiLexer );
begin
  if FIfdefStack.Skip then
    FIfdefStack._If( False )
  else
    case JudgeCondition( L ) of
      jgTrue: FIfdefStack._If( False );
      jgFalse: FIfdefStack._If( True );
      jgUnknown: FIfdefStack.IfUnknown( False );
    end;
end;

procedure TDelphiPreprocessor.ParseIfdef( Token: TToken; L: TDelphiLexer );
var
  t                 : TToken;
begin
  t                 := L.ParseIfdefToken;
  if ( t = nil ) or ( t.Kind < tkIdent ) then
  begin
    Self.Error( RsIdentifierExpected, [ ], Token );
    FIfdefStack.Ifdef( True ); // default to undefined if no exception was raised: $IFDEF skips its branch
    Exit;
  end;
  if FIfdefStack.Skip then
    FIfdefStack.Ifdef( False )
  else
    FIfdefStack.Ifdef( not FDefines.Contains( t.Value ) );
end;

procedure TDelphiPreprocessor.ParseIfndef( Token: TToken; L: TDelphiLexer );
var
  t                 : TToken;
begin
  t                 := L.ParseIfdefToken;
  if ( t = nil ) or ( t.Kind < tkIdent ) then
  begin
    Self.Error( RsIdentifierExpected, [ ], Token );
    FIfdefStack.Ifdef( False ); // default to undefined if no exception was raised: $IFNDEF takes its branch
    Exit;
  end;

  if FIfdefStack.Skip then
    FIfdefStack.Ifdef( False )
  else
    FIfdefStack.Ifdef( FDefines.Contains( t.Value ) );
end;

procedure TDelphiPreprocessor.ParseIfopt( Token: TToken; L: TDelphiLexer );
var
  t                 : TToken;
begin
  t                 := L.ParseIfdefToken;
  if ( t = nil ) or ( t.Kind < tkIdent ) then
  begin
    Self.Error( RsIdentifierExpected, [ ], Token );
    FIfdefStack.Ifdef( False ); // default to undefined if no exception was raised
    Exit;
  end;
  // Compiler option states are not tracked, so neither branch can be ruled out: both are kept, and a
  // caller collecting declarations (the uses lists) sees both.  (It used to pick a branch by whether
  // the option letter happened to name a directive handler.)
  if FIfdefStack.Skip then
    FIfdefStack.Ifdef( False )
  else
    FIfdefStack.IfUnknown( True );
end;

procedure TDelphiPreprocessor.ParseElse( Token: TToken; L: TDelphiLexer );
begin
  if FIfdefStack.Count = 0 then
    Self.Error( RsNoIfdefOpen, [ ], Token )
  else if FIfdefStack.InElse then
    Self.Error( RsMultipleElseNotAllowed, [ ], Token )
  else
    FIfdefStack._Else;
end;

procedure TDelphiPreprocessor.ParseElseif( Token: TToken; L: TDelphiLexer );
begin
  if FIfdefStack.Count = 0 then
    Self.Error( RsNoIfdefOpen, [ ], Token )
  else
  begin
    // An earlier branch was taken, the block keeps every branch, or the whole block is excluded: the
    // condition does not decide anything.  (It used to test the stack's Skip, which is also True when
    // only this block's own false $IF excluded the text - the $ELSEIF was then taken unevaluated.)
    if not FIfdefStack.ElseIfNeedsCondition then
      FIfdefStack.ElseIf( True )
    else
      case JudgeCondition( L ) of
        jgTrue: FIfdefStack.ElseIf( False );
        jgFalse: FIfdefStack.ElseIf( True );
        jgUnknown: FIfdefStack.ElseIfUnknown;
      end;
  end;
end;

procedure TDelphiPreprocessor.ParseDefine( Token: TToken; L: TDelphiLexer );
var
  t                 : TToken;
begin
  if not FIfdefStack.Skip then
  begin
    t               := L.ParseIfdefToken;
    if ( t = nil ) or ( t.Kind < tkIdent ) then
    begin
      Self.Error( RsIdentifierExpected, [ ], Token );
      Exit;
    end;
    Define( t.Value );
  end;
end;

procedure TDelphiPreprocessor.ParseUndef( Token: TToken; L: TDelphiLexer );
var
  t                 : TToken;
begin
  if not FIfdefStack.Skip then
  begin
    t               := L.ParseIfdefToken;
    if ( t = nil ) or ( t.Kind < tkIdent ) then
    begin
      Self.Error( RsIdentifierExpected, [ ], Token );
      Exit;
    end;
    Undefine( t.Value );
  end;
end;

function TDelphiPreprocessor.GetDeclared( const Name: string ): TJudgement;
begin
  Result            := jgUnknown;
  if Assigned( FOnGetDeclared ) then
    FOnGetDeclared( Self, Name, Result );
end;

function TDelphiPreprocessor.GetDefined( const Name: string ): Boolean;
begin
  Result            := Defines.Contains( Name );
end;

function TDelphiPreprocessor.GetTokenCount: Integer;
begin
  Result            := FTokens.Count;
end;

function TDelphiPreprocessor.GetTokenProp( Index: Integer ): TToken;
begin
  Result            := TToken( FTokens[ Index ] );
end;

procedure TDelphiPreprocessor.GetConstValue( const Name: string;
  out Kind: TTokenKind; out Value: string );
begin
  Value             := '';
  Kind              := tkNone;
  if Assigned( FOnGetConstValue ) then
    FOnGetConstValue( Self, Name, Kind, Value );
end;

{ TIfdefStackItem }

procedure TIfdefStackItem.SetSkip( const Value: Boolean );
begin
  FSkip             := Value;
  if not Value then
    Processed       := True;
end;

{ TIfdefStack }

constructor TIfdefStack.Create;
begin
  inherited Create;
  FSkip             := False;
  FStack            := TObjectStack.Create;
end;

destructor TIfdefStack.Destroy;
begin
  while FStack.Count > 0 do // there shouldn't be anything but keep memory leaks low
    TObject( FStack.Pop ).Free;
  FStack.Free;
  inherited Destroy;
end;

function TIfdefStack.GetCount: Integer;
begin
  Result            := FStack.Count;
end;

procedure TIfdefStack._If( ASkip: Boolean );
var
  Item              : TIfdefStackItem;
begin
  Item              := TIfdefStackItem.Create;
  Item.IsIfdef      := False;
  Item.Skip         := ASkip;
  Item.OuterSkip    := FSkip;
  FStack.Push( Item );
  EnterBranch( Item );
  FSkip             := Item.OuterSkip or Item.Skip;
end;

function TIfdefStack.IfEnd: Boolean;
var
  LOuterSkip        : Boolean;
begin
  var LItem         := TIfdefStackItem( FStack.Pop );

  try
    LOuterSkip      := LItem.OuterSkip;
    Result          := not LItem.IsIfdef;
  finally
    LItem.Free;
  end;

  FSkip             := LOuterSkip;
end;

procedure TIfdefStack.ElseIf( ASkip: Boolean );
var
  Item              : TIfdefStackItem;
begin
  Item              := TIfdefStackItem( FStack.Peek );
  //Assert(not Item.ElseProceeded);
  if Item.AllBranches then
    Item.Skip       := False
  else if Item.Processed then
    Item.Skip       := True // an earlier branch was taken: this one is excluded (it used to stay as it was)
  else
    Item.Skip       := ASkip;
  FSkip             := Item.OuterSkip or Item.Skip;
  Item.IsIfdef      := False; // switch to $IF mode
  EnterBranch( Item );
end;

function TIfdefStack.ElseIfNeedsCondition: Boolean;
var
  Item              : TIfdefStackItem;
begin
  Item              := TIfdefStackItem( FStack.Peek );
  Result            := not ( Item.OuterSkip or Item.Processed or Item.AllBranches );
end;

procedure TIfdefStack.ElseIfUnknown;
begin
  TIfdefStackItem( FStack.Peek ).AllBranches := True;
  ElseIf( False );
end;

function TIfdefStack.GetBranch: Integer;
begin
  if FStack.Count > 0 then
    Result          := TIfdefStackItem( FStack.Peek ).FBranch
  else
    Result          := 0;
end;

procedure TIfdefStack.EnterBranch( AItem: TIfdefStackItem );
begin
  Inc( FLastBranch );
  AItem.FBranch     := FLastBranch;
end;

procedure TIfdefStack.IfUnknown( AIsIfdef: Boolean );
var
  Item              : TIfdefStackItem;
begin
  Item              := TIfdefStackItem.Create;
  Item.IsIfdef      := AIsIfdef;
  Item.AllBranches  := True;
  Item.Skip         := False;
  Item.OuterSkip    := FSkip;
  FStack.Push( Item );
  EnterBranch( Item );
  FSkip             := Item.OuterSkip;
end;

procedure TIfdefStack.Ifdef( ASkip: Boolean );
var
  Item              : TIfdefStackItem;
begin
  Item              := TIfdefStackItem.Create;
  Item.IsIfdef      := True;
  Item.Skip         := ASkip;
  Item.OuterSkip    := FSkip;
  FStack.Push( Item );
  EnterBranch( Item );
  FSkip             := Item.OuterSkip or Item.Skip;
end;

procedure TIfdefStack._Else;
var
  Item              : TIfdefStackItem;
begin
  Item              := TIfdefStackItem( FStack.Peek );
  Item.Skip         := Item.Processed and not Item.AllBranches;
  FSkip             := Item.OuterSkip or Item.Skip;
  Item.ElseProceeded := True;
  EnterBranch( Item );
end;

function TIfdefStack.EndIf: Boolean;
var
  LOuterSkip        : Boolean;
begin
  var LItem         := TIfdefStackItem( FStack.Pop );

  try
    LOuterSkip      := LItem.OuterSkip;
    Result          := LItem.IsIfdef;
  finally
    LItem.Free;
  end;

  FSkip             := LOuterSkip;
end;

function TIfdefStack.GetInElse: Boolean;
begin
  if FStack.Count > 0 then
    Result          := TIfdefStackItem( FStack.Peek ).ElseProceeded
  else
    Result          := False;
end;

end.

