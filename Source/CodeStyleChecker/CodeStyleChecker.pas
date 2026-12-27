{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit CodeStyleChecker;

/// <summary>
/// DDevExtensions plugin that scans Pascal sources in the active project for naming-convention
/// violations (T/I/F/E/P prefixes, parameter and variable prefix rules, missing unit-scope prefixes)
/// and a configurable set of anti-patterns (empty finally, nested with, deep nesting, long methods,
/// long parameter lists). Reports violations through a dockable results form.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Menus, System.Variants, ToolsAPI, TreePages,
  PluginConfig, Main, MenuGroups, CodeStyleCore, ScannedLines;

type
  /// <summary>One style or anti-pattern violation ( declared in <c>CodeStyleCore</c> ).</summary>
  TStyleViolation = CodeStyleCore.TStyleViolation;
  /// <summary>A type-to-prefix rule ( declared in <c>CodeStyleCore</c> ).</summary>
  TTypePrefixRule = CodeStyleCore.TTypePrefixRule;

  /// <summary>
  /// Engine that lexes Pascal source files and accumulates <see cref="TStyleViolation"/> entries
  /// according to the configured naming and anti-pattern rules.
  /// </summary>
  TStyleChecker = class
  private
    /// <summary>Backing field for <see cref="SkippedFiles"/>.</summary>
    FSkippedFiles: TStringList;
    /// <summary>Backing field for <see cref="Lines"/>.</summary>
    FLines: TScannedLines;
    /// <summary>File currently being analysed; surfaced via <see cref="ProgressFileName"/>.</summary>
    FProgressFileName: string;
    /// <summary>Names of the units of the project being checked.</summary>
    FProjectUnits: TArray<string>;
  public
    /// <summary>Creates the checker.</summary>
    constructor Create;
    /// <summary>Releases the list of skipped files.</summary>
    destructor Destroy; override;
    /// <summary>
    /// Analyses a single Pascal unit and returns all violations encountered.  An open unit is read
    /// from its editor buffer, so unsaved changes count and lines match the buffer; any other from disk.
    /// </summary>
    /// <param name="FileName">Absolute path of the source file.</param>
    /// <param name="Violations">Receives the array of detected violations.</param>
    /// <returns><c>True</c> when the file was readable and processed; <c>False</c>, with the file added to
    /// <see cref="SkippedFiles"/>, when it could not be read.</returns>
    function CheckFile( const FileName: string; out Violations: TArray<TStyleViolation> ): Boolean;
    /// <summary>
    /// Checks every <c>.pas</c> module of the supplied IDE project, and its <c>.dpr</c>, and aggregates the violations.
    /// </summary>
    /// <param name="Project">Active OTA project to scan.</param>
    /// <param name="AllViolations">Receives the combined violation list.</param>
    /// <param name="OnProgress">Optional callback invoked between files (use <see cref="ProgressFileName"/>).</param>
    /// <returns><c>True</c> when scanning completed.</returns>
    function CheckProject( const Project: IOTAProject; out AllViolations: TArray<TStyleViolation>;
      OnProgress: TNotifyEvent ): Boolean;
    /// <summary>The files the last <see cref="CheckProject"/> could not read, one "path: reason" line each.</summary>
    property SkippedFiles: TStringList read FSkippedFiles;
    /// <summary>The lines of the files checked since the last <see cref="CheckProject"/> began.</summary>
    property Lines: TScannedLines read FLines;
    /// <summary>Name of the file currently being analysed (for progress reporting).</summary>
    property ProgressFileName: string read FProgressFileName;
  end;

  /// <summary>
  /// Plugin host integrating the Code Style Checker into the DDevExtensions menu and persisting
  /// its configuration via <see cref="TPluginConfig"/>.
  /// </summary>
  TCodeStyleCheckerPlugin = class( TPluginConfig )
  private
    /// <summary>Master enable flag for the entire plugin.</summary>
    FEnabled: Boolean;
    /// <summary>Whether type-name (T) prefix checks are active.</summary>
    FCheckTypes: Boolean;
    /// <summary>Whether interface-name (I) prefix checks are active.</summary>
    FCheckInterfaces: Boolean;
    /// <summary>Whether class field (F) prefix checks are active.</summary>
    FCheckFields: Boolean;
    /// <summary>Whether exception-class (E) prefix checks are active.</summary>
    FCheckExceptions: Boolean;
    /// <summary>Whether pointer-type (P) prefix checks are active.</summary>
    FCheckPointers: Boolean;
    /// <summary>Whether parameter-name (A) prefix checks are active.</summary>
    FCheckParameters: Boolean;
    /// <summary>Whether variable-prefix rules from the type-prefix map are applied.</summary>
    FCheckVariablePrefixes: Boolean;
    /// <summary>Whether identifiers in the uses clause are required to use the unit-scope prefix.</summary>
    FCheckUnitScopeNames: Boolean;
    /// <summary>User-defined type-prefix rules used for variable and field checks.</summary>
    FTypePrefixRules: TArray<TTypePrefixRule>;
    /// <summary>Menu item added to the DDevExtensions submenu.</summary>
    FMenuItem: TMenuItem;
    // Anti-pattern detection options
    /// <summary>Master enable flag for anti-pattern detection.</summary>
    FCheckAntiPatterns: Boolean;
    /// <summary>Detect <c>finally</c> blocks containing no statements.</summary>
    FCheckEmptyFinally: Boolean;
    /// <summary>Detect <c>with</c> statements nested within other <c>with</c> blocks.</summary>
    FCheckNestedWith: Boolean;
    /// <summary>Detect control-flow nesting beyond <see cref="FMaxNestingDepth"/>.</summary>
    FCheckDeepNesting: Boolean;
    /// <summary>Detect methods exceeding <see cref="FMaxMethodLines"/> lines.</summary>
    FCheckLongMethods: Boolean;
    /// <summary>Detect parameter lists longer than <see cref="FMaxParameters"/>.</summary>
    FCheckLongParamLists: Boolean;
    /// <summary>Threshold used by the deep-nesting check.</summary>
    FMaxNestingDepth: Integer;
    /// <summary>Threshold used by the long-method check.</summary>
    FMaxMethodLines: Integer;
    /// <summary>Threshold used by the long-parameter-list check.</summary>
    FMaxParameters: Integer;
    /// <summary>Menu OnClick handler that opens the checker form.</summary>
    /// <param name="Sender">The menu item clicked.</param>
    procedure MenuItemClick( Sender: TObject );
    /// <summary>Serialises the type-prefix rules to a single delimited string for persistence.</summary>
    /// <returns>The text of <c>TypePrefixRulesToText</c>.</returns>
    function GetTypePrefixRulesAsString: string;
    /// <summary>Restores the type-prefix rules from the delimited string written by the getter.</summary>
    /// <param name="Value">The persisted text ( <c>TypePrefixRulesToText</c> ); empty, as in a file that never stored one,
    /// restores the built-in defaults.</param>
    procedure SetTypePrefixRulesFromString( const Value: string );
  protected
    /// <summary>Returns the option page used in the DDevExtensions options dialog.</summary>
    /// <returns>A new page for the options dialog, which owns it.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises configuration to its built-in defaults.</summary>
    procedure Init; override;
  public
    /// <summary>Creates the plugin, loads its configuration, and registers the menu item.</summary>
    constructor Create;
    /// <summary>Removes the menu item and releases the plugin.</summary>
    destructor Destroy; override;
    /// <summary>Opens the Code Style Checker results form.</summary>
    procedure ShowChecker;
    /// <summary>
    /// Resets <see cref="TypePrefixRules"/> to the built-in defaults (s/i/l/r/f/v/c/r and array variants).
    /// </summary>
    procedure InitDefaultTypePrefixRules;
    /// <summary>The built-in type-prefix rules, without changing the plugin's own.</summary>
    /// <returns>The default rules, all enabled.</returns>
    class function DefaultTypePrefixRules: TArray<TTypePrefixRule>;
    /// <summary>User-defined type-prefix rules consulted when checking variables and fields.</summary>
    property TypePrefixRules: TArray<TTypePrefixRule> read FTypePrefixRules write FTypePrefixRules;
  published
    /// <summary>Master enable flag persisted in the configuration file.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>Persisted state of the type-prefix check.</summary>
    property CheckTypes: Boolean read FCheckTypes write FCheckTypes;
    /// <summary>Persisted state of the interface-prefix check.</summary>
    property CheckInterfaces: Boolean read FCheckInterfaces write FCheckInterfaces;
    /// <summary>Persisted state of the field-prefix check.</summary>
    property CheckFields: Boolean read FCheckFields write FCheckFields;
    /// <summary>Persisted state of the exception-prefix check.</summary>
    property CheckExceptions: Boolean read FCheckExceptions write FCheckExceptions;
    /// <summary>Persisted state of the pointer-prefix check.</summary>
    property CheckPointers: Boolean read FCheckPointers write FCheckPointers;
    /// <summary>Persisted state of the parameter-prefix check.</summary>
    property CheckParameters: Boolean read FCheckParameters write FCheckParameters;
    /// <summary>Persisted state of the variable-prefix check.</summary>
    property CheckVariablePrefixes: Boolean read FCheckVariablePrefixes write FCheckVariablePrefixes;
    /// <summary>Persisted state of the unit-scope check.</summary>
    property CheckUnitScopeNames: Boolean read FCheckUnitScopeNames write FCheckUnitScopeNames;
    /// <summary>Serialised representation of <see cref="TypePrefixRules"/> for persistence.</summary>
    property TypePrefixRulesData: string read GetTypePrefixRulesAsString write SetTypePrefixRulesFromString;
    // Anti-pattern detection options
    /// <summary>Persisted master enable for anti-pattern detection.</summary>
    property CheckAntiPatterns: Boolean read FCheckAntiPatterns write FCheckAntiPatterns;
    /// <summary>Persisted state of the empty-finally check.</summary>
    property CheckEmptyFinally: Boolean read FCheckEmptyFinally write FCheckEmptyFinally;
    /// <summary>Persisted state of the nested-with check.</summary>
    property CheckNestedWith: Boolean read FCheckNestedWith write FCheckNestedWith;
    /// <summary>Persisted state of the deep-nesting check.</summary>
    property CheckDeepNesting: Boolean read FCheckDeepNesting write FCheckDeepNesting;
    /// <summary>Persisted state of the long-method check.</summary>
    property CheckLongMethods: Boolean read FCheckLongMethods write FCheckLongMethods;
    /// <summary>Persisted state of the long-parameter-list check.</summary>
    property CheckLongParamLists: Boolean read FCheckLongParamLists write FCheckLongParamLists;
    /// <summary>Persisted maximum control-flow nesting depth.</summary>
    property MaxNestingDepth: Integer read FMaxNestingDepth write FMaxNestingDepth;
    /// <summary>Persisted maximum method length, in lines.</summary>
    property MaxMethodLines: Integer read FMaxMethodLines write FMaxMethodLines;
    /// <summary>Persisted maximum number of parameters per method.</summary>
    property MaxParameters: Integer read FMaxParameters write FMaxParameters;
  end;

/// <summary>
/// Plugin lifecycle entry point — creates or releases <see cref="CodeStyleCheckerPlugin"/>.
/// </summary>
/// <param name="Unload"><c>True</c> to release the plugin, <c>False</c> to create it.</param>
procedure InitPlugin( Unload: Boolean );

var
  /// <summary>Singleton plugin instance accessed from elsewhere in the package.</summary>
  CodeStyleCheckerPlugin: TCodeStyleCheckerPlugin;

implementation

uses
  Vcl.Controls, Vcl.Dialogs, ToolsAPIHelpers, AppConsts, IdeUnitSource, ProjectSources, FrmCodeStyleChecker,
  FrmeOptionPageCodeStyle;

{ TStyleChecker }

constructor TStyleChecker.Create;
begin

  inherited Create;
  FSkippedFiles     := TStringList.Create;
  FLines            := TScannedLines.Create;

end;

destructor TStyleChecker.Destroy;
begin

  FLines.Free;
  FSkippedFiles.Free;
  inherited Destroy;

end;

function TStyleChecker.CheckFile( const FileName: string;
  out Violations: TArray<TStyleViolation> ): Boolean;
var
  Content           : UTF8String;
  Options           : TStyleCheckOptions;

  { Lists the file as skipped; the result is CheckFile's, always False. }
  function Skipped( const AReason: string ): Boolean;
  begin
    FSkippedFiles.Add( FileName + ': ' + AReason );
    Result          := False;
  end;

begin

  SetLength( Violations, 0 );

  Options           := TStyleCheckOptions.Defaults;
  Options.ProjectUnits := FProjectUnits;
  if CodeStyleCheckerPlugin <> nil then
  begin
    Options.CheckTypes := CodeStyleCheckerPlugin.CheckTypes;
    Options.CheckInterfaces := CodeStyleCheckerPlugin.CheckInterfaces;
    Options.CheckFields := CodeStyleCheckerPlugin.CheckFields;
    Options.CheckExceptions := CodeStyleCheckerPlugin.CheckExceptions;
    Options.CheckPointers := CodeStyleCheckerPlugin.CheckPointers;
    Options.CheckParameters := CodeStyleCheckerPlugin.CheckParameters;
    Options.CheckVariablePrefixes := CodeStyleCheckerPlugin.CheckVariablePrefixes;
    Options.CheckUnitScopeNames := CodeStyleCheckerPlugin.CheckUnitScopeNames;
    Options.UseTypePrefixRules := True;
    Options.TypePrefixRules := CodeStyleCheckerPlugin.TypePrefixRules;
    Options.CheckAntiPatterns := CodeStyleCheckerPlugin.CheckAntiPatterns;
    Options.CheckEmptyFinally := CodeStyleCheckerPlugin.CheckEmptyFinally;
    Options.CheckNestedWith := CodeStyleCheckerPlugin.CheckNestedWith;
    Options.CheckDeepNesting := CodeStyleCheckerPlugin.CheckDeepNesting;
    Options.CheckLongMethods := CodeStyleCheckerPlugin.CheckLongMethods;
    Options.CheckLongParamLists := CodeStyleCheckerPlugin.CheckLongParamLists;
    Options.MaxNestingDepth := CodeStyleCheckerPlugin.MaxNestingDepth;
    Options.MaxMethodLines := CodeStyleCheckerPlugin.MaxMethodLines;
    Options.MaxParameters := CodeStyleCheckerPlugin.MaxParameters;
  end;

  try
    if ( not ReadUnitSource( FileName, Content ) ) then
      Exit( Skipped( 'the file does not exist' ) );
  except
    // A unit that cannot be read ( locked, gone, not decodable ) is skipped and listed; the caller scans the rest of
    // the project.  Anything else is a fault in the checker, left for EurekaLog to report.
    on E: EInOutError do
      Exit( Skipped( E.Message ) );
    on E: EStreamError do
      Exit( Skipped( E.Message ) );
    on E: EOSError do
      Exit( Skipped( E.Message ) );
    on E: EEncodingError do
      Exit( Skipped( E.Message ) );
  end;

  FLines.Remember( FileName, Content );
  Violations        := CheckStyleSource( FileName, Content, Options );
  Result            := True;

end;

function TStyleChecker.CheckProject( const Project: IOTAProject;
  out AllViolations: TArray<TStyleViolation>; OnProgress: TNotifyEvent ): Boolean;
var
  FileName          : string;
  Violations        : TArray<TStyleViolation>;
  AllViolationList  : TList<TStyleViolation>;
  Violation         : TStyleViolation;
begin

  Result            := False;
  SetLength( AllViolations, 0 );

  if Project = nil then
    Exit;

  FSkippedFiles.Clear;
  FLines.Clear;
  AllViolationList  := TList<TStyleViolation>.Create;

  try
    { The file list is taken once: the progress callback pumps messages, and the project can change
      or close meanwhile - after each pump the scan stops if it is no longer the active project. }
    var Identity    := ProjectIdentity( Project );
    var Files       := GetProjectCodeFiles( Project, [ '.pas' ] );
    SetLength( FProjectUnits, Length( Files ) );
    for var I := 0 to High( Files ) do
      FProjectUnits[ I ] := ChangeFileExt( ExtractFileName( Files[ I ] ), '' );

    for FileName in Files do
    begin
      if Assigned( OnProgress ) then
      begin
        FProgressFileName := ExtractFileName( FileName );
        OnProgress( Self );
        CheckProjectUnchanged( Identity );
      end;

      if CheckFile( FileName, Violations ) then
        for Violation in Violations do
          AllViolationList.Add( Violation );
    end;

    AllViolations   := AllViolationList.ToArray;
    Result          := True;
  finally
    AllViolationList.Free;
  end;

end;

{ TCodeStyleCheckerPlugin }

constructor TCodeStyleCheckerPlugin.Create;
begin

  inherited Create( AppDataDirectory + '\CodeStyleChecker.xml', 'CodeStyleChecker' );

  // Tools > DDevExtensions > Code Analysis
  var Group         := DDevExtensionsMenuGroup( mgCodeAnalysis );
  if Group <> nil then
  begin
    FMenuItem       := TMenuItem.Create( Group );
    FMenuItem.Caption := 'Code &Style Checker...';
    FMenuItem.OnClick := MenuItemClick;
    Group.Add( FMenuItem );
  end;

end;

destructor TCodeStyleCheckerPlugin.Destroy;
begin

  DDevExtensionsMenuRemove( FMenuItem );
  inherited Destroy;

end;

procedure TCodeStyleCheckerPlugin.Init;
begin

  FEnabled          := True;
  FCheckTypes       := True;
  FCheckInterfaces  := True;
  FCheckFields      := True;
  FCheckExceptions  := True;
  FCheckPointers    := True;
  FCheckParameters  := False;
  FCheckVariablePrefixes := False; // Off by default - user must enable
  FCheckUnitScopeNames := False; // Off by default - user must enable
  InitDefaultTypePrefixRules;

  // Anti-pattern detection defaults
  FCheckAntiPatterns := False; // Off by default - user must enable
  FCheckEmptyFinally := True;
  FCheckNestedWith  := True;
  FCheckDeepNesting := True;
  FCheckLongMethods := True;
  FCheckLongParamLists := True;
  FMaxNestingDepth  := 4;
  FMaxMethodLines   := 100;
  FMaxParameters    := 6;

end;

function TCodeStyleCheckerPlugin.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'Code Style Checker', TFrameOptionPageCodeStyle, Self );

end;

procedure TCodeStyleCheckerPlugin.MenuItemClick( Sender: TObject );
begin

  if not FEnabled then
  begin
    ShowMessage( 'The Code Style Checker is disabled. Enable it in the DDevExtensions options.' );
    Exit;
  end;
  ShowChecker;

end;

procedure TCodeStyleCheckerPlugin.ShowChecker;
begin

  TFormCodeStyleChecker.Execute;

end;

function TCodeStyleCheckerPlugin.GetTypePrefixRulesAsString: string;
begin

  Result            := TypePrefixRulesToText( FTypePrefixRules );

end;

procedure TCodeStyleCheckerPlugin.SetTypePrefixRulesFromString( const Value: string );
begin

  if Value = '' then
    InitDefaultTypePrefixRules
  else
    FTypePrefixRules := TypePrefixRulesFromText( Value );

end;

class function TCodeStyleCheckerPlugin.DefaultTypePrefixRules: TArray<TTypePrefixRule>;
begin

  SetLength( Result, 13 );

  // Simple types
  Result[ 0 ].TypePattern := 'String';
  Result[ 0 ].Prefix := 's';
  Result[ 0 ].Enabled := True;

  Result[ 1 ].TypePattern := 'Integer';
  Result[ 1 ].Prefix := 'i';
  Result[ 1 ].Enabled := True;

  Result[ 2 ].TypePattern := 'Boolean';
  Result[ 2 ].Prefix := 'l';
  Result[ 2 ].Enabled := True;

  Result[ 3 ].TypePattern := 'Real';
  Result[ 3 ].Prefix := 'r';
  Result[ 3 ].Enabled := True;

  Result[ 4 ].TypePattern := 'Double';
  Result[ 4 ].Prefix := 'f';
  Result[ 4 ].Enabled := True;

  Result[ 5 ].TypePattern := 'Single';
  Result[ 5 ].Prefix := 'f';
  Result[ 5 ].Enabled := True;

  Result[ 6 ].TypePattern := 'Variant';
  Result[ 6 ].Prefix := 'v';
  Result[ 6 ].Enabled := True;

  Result[ 7 ].TypePattern := 'Char';
  Result[ 7 ].Prefix := 'c';
  Result[ 7 ].Enabled := True;

  Result[ 8 ].TypePattern := 'Currency';
  Result[ 8 ].Prefix := 'r';
  Result[ 8 ].Enabled := True;

  // Array types
  Result[ 9 ].TypePattern := 'array of String';
  Result[ 9 ].Prefix := 'sa';
  Result[ 9 ].Enabled := True;

  Result[ 10 ].TypePattern := 'array of Integer';
  Result[ 10 ].Prefix := 'na';
  Result[ 10 ].Enabled := True;

  Result[ 11 ].TypePattern := 'array of Double';
  Result[ 11 ].Prefix := 'na';
  Result[ 11 ].Enabled := True;

  Result[ 12 ].TypePattern := 'array of Byte';
  Result[ 12 ].Prefix := 'na';
  Result[ 12 ].Enabled := True;

end;

procedure TCodeStyleCheckerPlugin.InitDefaultTypePrefixRules;
begin

  FTypePrefixRules  := DefaultTypePrefixRules;

end;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    CodeStyleCheckerPlugin := TCodeStyleCheckerPlugin.Create
  else
  begin
    { Close the form first: it is modeless and owned by the IDE's Application, so it would
      otherwise outlive the code that implements it. }
    TFormCodeStyleChecker.CloseInstance;
    FreeAndNil( CodeStyleCheckerPlugin );
  end;

end;

end.

