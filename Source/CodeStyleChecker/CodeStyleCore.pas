{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Analysis core of the Code Style Checker: lexes one Pascal unit and reports naming-convention
/// violations ( T/I/F/E/P prefixes, parameter and variable prefix rules, missing unit-scope prefixes )
/// and the opt-in anti-patterns ( empty finally, nested with, deep nesting, long methods, long
/// parameter lists ).
/// </summary>
/// <remarks>
/// RTL and <c>DelphiLexer</c> only - no ToolsAPI, no VCL - so it is unit-testable outside the IDE
/// like the other <c>*Core</c> units.  The IDE plug-in ( <c>CodeStyleChecker</c> ) reads the unit,
/// fills a <see cref="TStyleCheckOptions"/> from its persisted settings and calls
/// <see cref="CheckStyleSource"/>.
/// </remarks>
unit CodeStyleCore;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  /// <summary>
  /// Single style or anti-pattern violation discovered while analysing a Pascal source unit.
  /// </summary>
  TStyleViolation = record
    /// <summary>Absolute path of the file containing the violation.</summary>
    FileName: string;
    /// <summary>Bare unit name (without extension) for display.</summary>
    UnitName: string;
    /// <summary>One-based line number of the violation.</summary>
    Line: Integer;
    /// <summary>Column number reported by the lexer.</summary>
    Column: Integer;
    /// <summary>Identifier of the rule that was violated (e.g. <c>TypePrefix</c>).</summary>
    Rule: string;
    /// <summary>Description of what the analyser expected to see.</summary>
    Expected: string;
    /// <summary>The offending value as found in the source.</summary>
    Actual: string;
    /// <summary>Severity classification: <c>Warning</c> or <c>Info</c>.</summary>
    Severity: string;
    /// <summary>Top-level category — <c>NamingConvention</c> or <c>AntiPattern</c>.</summary>
    Category: string;
  end;

  /// <summary>
  /// User-defined mapping that associates a type-name pattern with a required identifier prefix
  /// (for example <c>String</c> -&gt; <c>s</c>, <c>TStringList</c> -&gt; <c>l</c>).
  /// </summary>
  TTypePrefixRule = record
    /// <summary>Type pattern such as <c>String</c>, <c>Integer</c>, or <c>TStringList</c>.</summary>
    TypePattern: string;
    /// <summary>Required identifier prefix (e.g. <c>s</c>, <c>i</c>, <c>l</c>).</summary>
    Prefix: string;
    /// <summary>Whether the rule participates in checking.</summary>
    Enabled: Boolean;
  end;

  /// <summary>Which checks <see cref="CheckStyleSource"/> runs, and their limits.</summary>
  TStyleCheckOptions = record
    /// <summary>Type names must start with T.</summary>
    CheckTypes: Boolean;
    /// <summary>Interface names must start with I.</summary>
    CheckInterfaces: Boolean;
    /// <summary>Private and protected field names must start with F.</summary>
    CheckFields: Boolean;
    /// <summary>Exception type names must start with E.</summary>
    CheckExceptions: Boolean;
    /// <summary>Pointer type names must start with P.</summary>
    CheckPointers: Boolean;
    /// <summary>Parameter names must start with A.</summary>
    CheckParameters: Boolean;
    /// <summary>Variables and fields are checked against <see cref="TypePrefixRules"/>.</summary>
    CheckVariablePrefixes: Boolean;
    /// <summary>Unscoped RTL/VCL unit names in a uses clause are reported.</summary>
    CheckUnitScopeNames: Boolean;
    /// <summary>The names of the project's own units: one called as an RTL unit is ( <c>Types</c> ) needs no scope.</summary>
    ProjectUnits: TArray<string>;
    /// <summary>When False the type prefix rules are not applied at all ( no plug-in settings ).</summary>
    UseTypePrefixRules: Boolean;
    /// <summary>Type-to-prefix rules, in the order they are tried.</summary>
    TypePrefixRules: TArray<TTypePrefixRule>;
    /// <summary>Master switch for the anti-pattern checks below.</summary>
    CheckAntiPatterns: Boolean;
    /// <summary>Report a finally section with no statements.</summary>
    CheckEmptyFinally: Boolean;
    /// <summary>Report a with statement nested in another.</summary>
    CheckNestedWith: Boolean;
    /// <summary>Report control statements nested deeper than <see cref="MaxNestingDepth"/>.</summary>
    CheckDeepNesting: Boolean;
    /// <summary>Report routine bodies longer than <see cref="MaxMethodLines"/>.</summary>
    CheckLongMethods: Boolean;
    /// <summary>Report parameter lists longer than <see cref="MaxParameters"/>.</summary>
    CheckLongParamLists: Boolean;
    /// <summary>Deepest allowed control-statement nesting.</summary>
    MaxNestingDepth: Integer;
    /// <summary>Longest allowed routine body, in lines.</summary>
    MaxMethodLines: Integer;
    /// <summary>Most parameters allowed in one declaration.</summary>
    MaxParameters: Integer;
    /// <summary>Returns the defaults used when no plug-in settings exist ( anti-patterns off ).</summary>
    /// <returns>The default options.</returns>
    class function Defaults: TStyleCheckOptions; static;
  end;

/// <summary>Returns the scoped name of a well-known unscoped RTL/VCL unit name.</summary>
/// <param name="UnitName">Unit name as written, without scope ( for example <c>SysUtils</c> ).</param>
/// <returns>The scoped name ( <c>System.SysUtils</c> ), or an empty string when it is not a known unscoped name.</returns>
function GetQualifiedUnitName( const UnitName: string ): string;

/// <summary>Tells whether a type name matches a type prefix rule's pattern.</summary>
/// <param name="TypeName">Type name as written in the declaration.</param>
/// <param name="Pattern">The rule's type pattern.</param>
/// <returns>True when <paramref name="TypeName"/> matches <paramref name="Pattern"/>.</returns>
function MatchesTypePattern( const TypeName, Pattern: string ): Boolean;

/// <summary>
/// The type-prefix rule patterns that hide a later one: a pattern matches every type name it starts, and the first
/// matching rule wins, so a shorter pattern listed before a longer one it starts ( <c>TList</c> before
/// <c>TListView</c> ) takes the longer one's types.  Listed after it, it does no harm.
/// </summary>
/// <param name="Patterns">The enabled rules' patterns, in rule order.</param>
/// <returns>Each conflict as <c>Shorter -&gt; Longer</c>, in rule order; empty when there is none.</returns>
function TypePatternConflicts( const Patterns: TArray<string> ): TArray<string>;

/// <summary>The text the rules are stored as: <c>TypePattern|Prefix|1</c> ( 0 for a rule switched off ) entries joined with ";".</summary>
/// <param name="Rules">The rules.</param>
/// <returns>The text; <c>none</c> for an empty list, because an empty text means "never stored".</returns>
function TypePrefixRulesToText( const Rules: TArray<TTypePrefixRule> ): string;

/// <summary>Reads the text <see cref="TypePrefixRulesToText"/> returns.</summary>
/// <param name="Text">The stored text, not empty.</param>
/// <returns>The rules; an entry that is not a pattern and a prefix is left out.</returns>
function TypePrefixRulesFromText( const Text: string ): TArray<TTypePrefixRule>;

/// <summary>Reads the rules as the rule editor shows them: one <c>TypePattern=Prefix</c> a line, with a leading "#" when
/// the rule is switched off.  Blank lines are ignored.</summary>
/// <param name="Lines">The editor's lines.</param>
/// <param name="Rules">Receives the rules.</param>
/// <param name="Error">Receives what is wrong with the first bad line; empty on success.</param>
/// <returns>False when a line is not a rule, or holds ";" or "|", which separate the stored entries.</returns>
function ParseTypePrefixRules( const Lines: TArray<string>; out Rules: TArray<TTypePrefixRule>; out Error: string ): Boolean;

/// <summary>
/// Lexes <paramref name="Source"/> and returns every naming and anti-pattern violation the checks
/// switched on in <paramref name="Options"/> find.
/// </summary>
/// <param name="FileName">Path of the unit, stored on each violation.</param>
/// <param name="Source">UTF-8 text of the unit.</param>
/// <param name="Options">Which checks run, and their limits.</param>
/// <returns>The violations in source order of detection; empty when there are none.</returns>
function CheckStyleSource( const FileName: string; const Source: UTF8String;
  const Options: TStyleCheckOptions ): TArray<TStyleViolation>;

const
  /// <summary>The filter entry that lets every category, rule or severity through.</summary>
  cAllViolations    = '(All)';
  /// <summary>How many cells a row has: unit, category, rule, line, expected, actual, severity, and the unit's file, which
  /// has no column in the list and is there for the copy and the export.</summary>
  cViolationColumnCount = 8;

/// <summary>The text of one cell of a row.</summary>
/// <param name="Violation">The violation the row shows.</param>
/// <param name="Column">The cell, from 0, in the order of <see cref="cViolationColumnCount"/>.</param>
/// <returns>The text.</returns>
/// <exception cref="EArgumentOutOfRangeException">No such column.</exception>
function ViolationCell( const Violation: TStyleViolation; Column: Integer ): string;
/// <summary>The violations a filter lets through; case does not matter.</summary>
/// <param name="Violations">All violations found.</param>
/// <param name="Category">A category, or <see cref="cAllViolations"/>.</param>
/// <param name="Rule">A rule, or <see cref="cAllViolations"/>.</param>
/// <param name="Severity">A severity, or <see cref="cAllViolations"/>.</param>
/// <returns>Their indexes, in the order found.</returns>
function FilterViolations( const Violations: TArray<TStyleViolation>; const Category, Rule, Severity: string ): TArray<Integer>;
/// <summary>Sorts rows of the results list by one column; equal rows keep the order they were found in.</summary>
/// <param name="Violations">The violations the rows index.</param>
/// <param name="Rows">The rows.</param>
/// <param name="Column">The column; Line sorts as a number.</param>
/// <param name="Ascending">False turns the order round.</param>
procedure SortViolations( const Violations: TArray<TStyleViolation>; var Rows: TArray<Integer>; Column: Integer; Ascending: Boolean );
/// <summary>Finds the next row whose unit starts with the letters typed.</summary>
/// <param name="Violations">The violations the rows index.</param>
/// <param name="Rows">The rows, in the order shown.</param>
/// <param name="Prefix">The letters.</param>
/// <param name="Start">The row to begin at.</param>
/// <param name="Wrap">True goes on at the first row after the last one.</param>
/// <returns>The row number, or -1.</returns>
function FindViolationRow( const Violations: TArray<TStyleViolation>; const Rows: TArray<Integer>; const Prefix: string;
  Start: Integer; Wrap: Boolean ): Integer;

implementation

uses
  System.StrUtils, DelphiLexer, ConditionalTokens, ResultRows;

const
  /// <summary>The Line column of the results list.</summary>
  cViolationLineColumn = 3;

function ViolationCell( const Violation: TStyleViolation; Column: Integer ): string;
begin
  case Column of
    0: Result       := Violation.UnitName;
    1: Result       := Violation.Category;
    2: Result       := Violation.Rule;
    cViolationLineColumn: Result := IntToStr( Violation.Line );
    4: Result       := Violation.Expected;
    5: Result       := Violation.Actual;
    6: Result       := Violation.Severity;
    7: Result       := Violation.FileName;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'The results list has no column %d', [ Column ] );
  end;
end;

function FilterViolations( const Violations: TArray<TStyleViolation>; const Category, Rule, Severity: string ): TArray<Integer>;

  function Passes( const Filter, Value: string ): Boolean;
  begin
    Result          := ( Filter = cAllViolations ) or SameText( Filter, Value );
  end;

begin
  SetLength( Result, Length( Violations ) );
  var iCount        := 0;
  for var I := 0 to High( Violations ) do
    if Passes( Category, Violations[ I ].Category ) and Passes( Rule, Violations[ I ].Rule ) and
      Passes( Severity, Violations[ I ].Severity ) then
    begin
      Result[ iCount ] := I;
      Inc( iCount );
    end;
  SetLength( Result, iCount );
end;

procedure SortViolations( const Violations: TArray<TStyleViolation>; var Rows: TArray<Integer>; Column: Integer; Ascending: Boolean );
begin
  SortResultRows( Rows, Ascending,
    function( Left, Right: Integer ): Integer
    begin
      if Column = cViolationLineColumn then
        Result      := Violations[ Left ].Line - Violations[ Right ].Line
      else
        Result      := CompareText( ViolationCell( Violations[ Left ], Column ), ViolationCell( Violations[ Right ], Column ) );
    end );
end;

function FindViolationRow( const Violations: TArray<TStyleViolation>; const Rows: TArray<Integer>; const Prefix: string;
  Start: Integer; Wrap: Boolean ): Integer;
begin
  Result            := FindResultRow( Rows, Prefix, Start, Wrap,
    function( Index: Integer ): string
    begin
      Result        := Violations[ Index ].UnitName;
    end );
end;

{ TStyleCheckOptions }

class function TStyleCheckOptions.Defaults: TStyleCheckOptions;
begin
  Result            := Default( TStyleCheckOptions );
  Result.CheckTypes := True;
  Result.CheckInterfaces := True;
  Result.CheckFields := True;
  Result.CheckExceptions := True;
  Result.CheckPointers := True;
  Result.CheckEmptyFinally := True;
  Result.CheckNestedWith := True;
  Result.CheckDeepNesting := True;
  Result.CheckLongMethods := True;
  Result.CheckLongParamLists := True;
  Result.MaxNestingDepth := 4;
  Result.MaxMethodLines := 100;
  Result.MaxParameters := 6;
end;

type
  TUnitScopeMapping = record
    UnitName: string;
    QualifiedName: string;
  end;

const
  // Common unit scope name mappings (XE2+)
  // This covers the most commonly used units that should use unit scope prefixes
  UnitScopeMappings : array[ 0..92 ] of TUnitScopeMapping = (
    // System units
    ( UnitName: 'SysUtils'; QualifiedName: 'System.SysUtils' ),
    ( UnitName: 'Classes'; QualifiedName: 'System.Classes' ),
    ( UnitName: 'Types'; QualifiedName: 'System.Types' ),
    ( UnitName: 'TypInfo'; QualifiedName: 'System.TypInfo' ),
    ( UnitName: 'Variants'; QualifiedName: 'System.Variants' ),
    ( UnitName: 'VarUtils'; QualifiedName: 'System.VarUtils' ),
    ( UnitName: 'StrUtils'; QualifiedName: 'System.StrUtils' ),
    ( UnitName: 'DateUtils'; QualifiedName: 'System.DateUtils' ),
    ( UnitName: 'Math'; QualifiedName: 'System.Math' ),
    ( UnitName: 'IOUtils'; QualifiedName: 'System.IOUtils' ),
    ( UnitName: 'IniFiles'; QualifiedName: 'System.IniFiles' ),
    ( UnitName: 'Registry'; QualifiedName: 'System.Win.Registry' ),
    ( UnitName: 'RegularExpressions'; QualifiedName: 'System.RegularExpressions' ),
    ( UnitName: 'SyncObjs'; QualifiedName: 'System.SyncObjs' ),
    ( UnitName: 'Contnrs'; QualifiedName: 'System.Contnrs' ),
    ( UnitName: 'Actions'; QualifiedName: 'System.Actions' ),
    ( UnitName: 'ImageList'; QualifiedName: 'System.ImageList' ),
    ( UnitName: 'UITypes'; QualifiedName: 'System.UITypes' ),
    ( UnitName: 'Rtti'; QualifiedName: 'System.Rtti' ),
    ( UnitName: 'Masks'; QualifiedName: 'System.Masks' ),
    ( UnitName: 'AnsiStrings'; QualifiedName: 'System.AnsiStrings' ),
    ( UnitName: 'Character'; QualifiedName: 'System.Character' ),
    ( UnitName: 'NetEncoding'; QualifiedName: 'System.NetEncoding' ),
    ( UnitName: 'Hash'; QualifiedName: 'System.Hash' ),
    ( UnitName: 'JSON'; QualifiedName: 'System.JSON' ),
    ( UnitName: 'Zip'; QualifiedName: 'System.Zip' ),
    ( UnitName: 'Zlib'; QualifiedName: 'System.Zlib' ),
    ( UnitName: 'ZLibConst'; QualifiedName: 'System.ZLibConst' ),
    ( UnitName: 'TimeSpan'; QualifiedName: 'System.TimeSpan' ),
    ( UnitName: 'Generics.Collections'; QualifiedName: 'System.Generics.Collections' ),
    ( UnitName: 'Generics.Defaults'; QualifiedName: 'System.Generics.Defaults' ),
    // Vcl units
    ( UnitName: 'Forms'; QualifiedName: 'Vcl.Forms' ),
    ( UnitName: 'Controls'; QualifiedName: 'Vcl.Controls' ),
    ( UnitName: 'StdCtrls'; QualifiedName: 'Vcl.StdCtrls' ),
    ( UnitName: 'ExtCtrls'; QualifiedName: 'Vcl.ExtCtrls' ),
    ( UnitName: 'Dialogs'; QualifiedName: 'Vcl.Dialogs' ),
    ( UnitName: 'Graphics'; QualifiedName: 'Vcl.Graphics' ),
    ( UnitName: 'Menus'; QualifiedName: 'Vcl.Menus' ),
    ( UnitName: 'ComCtrls'; QualifiedName: 'Vcl.ComCtrls' ),
    ( UnitName: 'Buttons'; QualifiedName: 'Vcl.Buttons' ),
    ( UnitName: 'ActnList'; QualifiedName: 'Vcl.ActnList' ),
    ( UnitName: 'ImgList'; QualifiedName: 'Vcl.ImgList' ),
    ( UnitName: 'Grids'; QualifiedName: 'Vcl.Grids' ),
    ( UnitName: 'ValEdit'; QualifiedName: 'Vcl.ValEdit' ),
    ( UnitName: 'DBGrids'; QualifiedName: 'Vcl.DBGrids' ),
    ( UnitName: 'DBCtrls'; QualifiedName: 'Vcl.DBCtrls' ),
    ( UnitName: 'Clipbrd'; QualifiedName: 'Vcl.Clipbrd' ),
    ( UnitName: 'Printers'; QualifiedName: 'Vcl.Printers' ),
    ( UnitName: 'Themes'; QualifiedName: 'Vcl.Themes' ),
    ( UnitName: 'Styles'; QualifiedName: 'Vcl.Styles' ),
    ( UnitName: 'Mask'; QualifiedName: 'Vcl.Mask' ),
    ( UnitName: 'CheckLst'; QualifiedName: 'Vcl.CheckLst' ),
    ( UnitName: 'FileCtrl'; QualifiedName: 'Vcl.FileCtrl' ),
    ( UnitName: 'CategoryButtons'; QualifiedName: 'Vcl.CategoryButtons' ),
    ( UnitName: 'ButtonGroup'; QualifiedName: 'Vcl.ButtonGroup' ),
    ( UnitName: 'ExtDlgs'; QualifiedName: 'Vcl.ExtDlgs' ),
    ( UnitName: 'ToolWin'; QualifiedName: 'Vcl.ToolWin' ),
    ( UnitName: 'AppEvnts'; QualifiedName: 'Vcl.AppEvnts' ),
    ( UnitName: 'OleCtrls'; QualifiedName: 'Vcl.OleCtrls' ),
    ( UnitName: 'StdActns'; QualifiedName: 'Vcl.StdActns' ),
    // Winapi units
    ( UnitName: 'Windows'; QualifiedName: 'Winapi.Windows' ),
    ( UnitName: 'Messages'; QualifiedName: 'Winapi.Messages' ),
    ( UnitName: 'ShellAPI'; QualifiedName: 'Winapi.ShellAPI' ),
    ( UnitName: 'ShlObj'; QualifiedName: 'Winapi.ShlObj' ),
    ( UnitName: 'CommCtrl'; QualifiedName: 'Winapi.CommCtrl' ),
    ( UnitName: 'CommDlg'; QualifiedName: 'Winapi.CommDlg' ),
    ( UnitName: 'ActiveX'; QualifiedName: 'Winapi.ActiveX' ),
    ( UnitName: 'WinSock'; QualifiedName: 'Winapi.WinSock' ),
    ( UnitName: 'WinSock2'; QualifiedName: 'Winapi.WinSock2' ),
    ( UnitName: 'WinInet'; QualifiedName: 'Winapi.WinInet' ),
    ( UnitName: 'TlHelp32'; QualifiedName: 'Winapi.TlHelp32' ),
    ( UnitName: 'PsAPI'; QualifiedName: 'Winapi.PsAPI' ),
    ( UnitName: 'MMSystem'; QualifiedName: 'Winapi.MMSystem' ),
    ( UnitName: 'RichEdit'; QualifiedName: 'Winapi.RichEdit' ),
    ( UnitName: 'UxTheme'; QualifiedName: 'Winapi.UxTheme' ),
    ( UnitName: 'DwmApi'; QualifiedName: 'Winapi.DwmApi' ),
    ( UnitName: 'GDIPAPI'; QualifiedName: 'Winapi.GDIPAPI' ),
    ( UnitName: 'GDIPOBJ'; QualifiedName: 'Winapi.GDIPOBJ' ),
    ( UnitName: 'Winsvc'; QualifiedName: 'Winapi.Winsvc' ),
    ( UnitName: 'ImageHlp'; QualifiedName: 'Winapi.ImageHlp' ),
    // Data units
    ( UnitName: 'DB'; QualifiedName: 'Data.DB' ),
    ( UnitName: 'DBCommon'; QualifiedName: 'Data.DBCommon' ),
    ( UnitName: 'FMTBcd'; QualifiedName: 'Data.FMTBcd' ),
    ( UnitName: 'SqlExpr'; QualifiedName: 'Data.SqlExpr' ),
    ( UnitName: 'SqlTimSt'; QualifiedName: 'Data.SqlTimSt' ),
    // Datasnap units
    ( UnitName: 'DBClient'; QualifiedName: 'Datasnap.DBClient' ),
    ( UnitName: 'Provider'; QualifiedName: 'Datasnap.Provider' ),
    // XML units
    ( UnitName: 'XMLIntf'; QualifiedName: 'Xml.XMLIntf' ),
    ( UnitName: 'XMLDoc'; QualifiedName: 'Xml.XMLDoc' ),
    ( UnitName: 'XMLDom'; QualifiedName: 'Xml.XMLDom' ),
    // Internet units
    ( UnitName: 'HTTPApp'; QualifiedName: 'Web.HTTPApp' ),
    // Soap units
    ( UnitName: 'InvokeRegistry'; QualifiedName: 'Soap.InvokeRegistry' ),
    ( UnitName: 'XSBuiltIns'; QualifiedName: 'Soap.XSBuiltIns' )
    );

function GetQualifiedUnitName( const UnitName: string ): string;
var
  I                 : Integer;
begin

  Result            := '';

  for I := Low( UnitScopeMappings ) to High( UnitScopeMappings ) do
  begin
    if SameText( UnitScopeMappings[ I ].UnitName, UnitName ) then
    begin
      Result        := UnitScopeMappings[ I ].QualifiedName;
      Exit;
    end;
  end;

end;

function CheckName( const Name, RuleName, Prefix: string;
  Line, Column: Integer; const FileName, UnitName, Severity: string;
  var Violation: TStyleViolation ): Boolean;
var
  bHasPrefix        : Boolean;
begin

  Result            := False;

  // A lowercase prefix is Hungarian notation and is matched exactly ( Index does not start with
  // the i of iIndex ); an uppercase one ( T, F, I ) still accepts either case, as it always has.
  if Prefix = UpperCase( Prefix ) then
    bHasPrefix      := SameText( Copy( Name, 1, Length( Prefix ) ), Prefix )
  else
    bHasPrefix      := Copy( Name, 1, Length( Prefix ) ) = Prefix;

  if ( Length( Name ) > 0 ) and not bHasPrefix then
  begin
    Violation.FileName := FileName;
    Violation.UnitName := UnitName;
    Violation.Line  := Line + 1; // Convert from 0-based (lexer) to 1-based (IDE)
    Violation.Column := Column;
    Violation.Rule  := RuleName;
    Violation.Expected := Prefix + '...';
    Violation.Actual := Name;
    Violation.Severity := Severity;
    Violation.Category := 'NamingConvention';
    Result          := True;
  end;

end;

function IsBuiltInType( const Name: string ): Boolean;
var
  UpperName         : string;
begin

  UpperName         := UpperCase( Name );
  Result            := ( UpperName = 'BOOLEAN' ) or
    ( UpperName = 'INTEGER' ) or
    ( UpperName = 'CARDINAL' ) or
    ( UpperName = 'INT64' ) or
    ( UpperName = 'UINT64' ) or
    ( UpperName = 'BYTE' ) or
    ( UpperName = 'WORD' ) or
    ( UpperName = 'LONGWORD' ) or
    ( UpperName = 'SHORTINT' ) or
    ( UpperName = 'SMALLINT' ) or
    ( UpperName = 'LONGINT' ) or
    ( UpperName = 'NATIVEINT' ) or
    ( UpperName = 'NATIVEUINT' ) or
    ( UpperName = 'SINGLE' ) or
    ( UpperName = 'DOUBLE' ) or
    ( UpperName = 'EXTENDED' ) or
    ( UpperName = 'REAL' ) or
    ( UpperName = 'CURRENCY' ) or
    ( UpperName = 'COMP' ) or
    ( UpperName = 'STRING' ) or
    ( UpperName = 'ANSISTRING' ) or
    ( UpperName = 'WIDESTRING' ) or
    ( UpperName = 'UNICODESTRING' ) or
    ( UpperName = 'SHORTSTRING' ) or
    ( UpperName = 'CHAR' ) or
    ( UpperName = 'ANSICHAR' ) or
    ( UpperName = 'WIDECHAR' ) or
    ( UpperName = 'PCHAR' ) or
    ( UpperName = 'PANSICHAR' ) or
    ( UpperName = 'PWIDECHAR' ) or
    ( UpperName = 'POINTER' ) or
    ( UpperName = 'VARIANT' ) or
    ( UpperName = 'OLEVARIANT' ) or
    ( UpperName = 'TDATETIME' ) or
    ( UpperName = 'TDATE' ) or
    ( UpperName = 'TTIME' );

end;

function MatchesTypePattern( const TypeName, Pattern: string ): Boolean;
begin

  // Case-insensitive match - pattern matches if type name starts with pattern
  Result            := SameText( TypeName, Pattern ) or
    ( Pos( UpperCase( Pattern ), UpperCase( TypeName ) ) = 1 );

end;

function TypePatternConflicts( const Patterns: TArray<string> ): TArray<string>;
begin
  Result            := nil;
  for var I := 0 to High( Patterns ) do
    for var J := I + 1 to High( Patterns ) do
      if ( Length( Patterns[ I ] ) < Length( Patterns[ J ] ) ) and MatchesTypePattern( Patterns[ J ], Patterns[ I ] ) then
        Result      := Result + [ Patterns[ I ] + ' -> ' + Patterns[ J ] ];
end;

const
  /// <summary>The stored text of an empty rule list.</summary>
  NO_TYPE_PREFIX_RULES = 'none';

function TypePrefixRulesToText( const Rules: TArray<TTypePrefixRule> ): string;
const
  EnabledText       : array[ Boolean ] of string = ( '0', '1' );
begin
  if Length( Rules ) = 0 then
    Exit( NO_TYPE_PREFIX_RULES );
  var Entries: TArray<string>;
  SetLength( Entries, Length( Rules ) );
  for var I := 0 to High( Rules ) do
    Entries[ I ]    := Rules[ I ].TypePattern + '|' + Rules[ I ].Prefix + '|' + EnabledText[ Rules[ I ].Enabled ];
  Result            := string.Join( ';', Entries );
end;

function TypePrefixRulesFromText( const Text: string ): TArray<TTypePrefixRule>;
begin
  Result            := nil;
  for var sEntry in Text.Split( [ ';' ] ) do
  begin
    var Parts       := sEntry.Split( [ '|' ] );
    if Length( Parts ) < 2 then
      Continue; // also the text of an empty list
    var Rule: TTypePrefixRule;
    Rule.TypePattern := Parts[ 0 ];
    Rule.Prefix     := Parts[ 1 ];
    Rule.Enabled    := ( Length( Parts ) < 3 ) or ( Parts[ 2 ] = '1' );
    Result          := Result + [ Rule ];
  end;
end;

function ParseTypePrefixRules( const Lines: TArray<string>; out Rules: TArray<TTypePrefixRule>; out Error: string ): Boolean;
begin
  Rules             := nil;
  Error             := '';
  for var I := 0 to High( Lines ) do
  begin
    var sLine       := Trim( Lines[ I ] );
    if sLine = '' then
      Continue;
    var Rule: TTypePrefixRule;
    Rule.Enabled    := not sLine.StartsWith( '#' );
    if not Rule.Enabled then
      sLine         := Copy( sLine, 2, MaxInt );
    var iEqual      := Pos( '=', sLine );
    Rule.TypePattern := Trim( Copy( sLine, 1, iEqual - 1 ) );
    Rule.Prefix     := Trim( Copy( sLine, iEqual + 1, MaxInt ) );
    if ( iEqual = 0 ) or ( Rule.TypePattern = '' ) or ( Rule.Prefix = '' ) then
      Error         := Format( 'Line %d, "%s", is not a rule.  Write Type=Prefix, for example String=s.', [ I + 1, Trim( Lines[ I ] ) ] )
    else if sLine.IndexOfAny( [ ';', '|' ] ) >= 0 then
      Error         := Format( 'Line %d, "%s", contains ";" or "|", which a rule cannot hold.', [ I + 1, Trim( Lines[ I ] ) ] );
    if Error <> '' then
    begin
      Rules         := nil;
      Exit( False );
    end;
    Rules           := Rules + [ Rule ];
  end;
  Result            := True;
end;

function FindMoreSpecificRule( const TypeName: string; const Rules: TArray<TTypePrefixRule>;
  MatchedIndex: Integer ): string;
var
  J                 : Integer;
  MatchedPattern    : string;
begin

  // Check if there's a more specific rule (longer pattern) that also matches
  // Returns the pattern name if found, empty string if not
  Result            := '';

  MatchedPattern    := Rules[ MatchedIndex ].TypePattern;

  for J := 0 to High( Rules ) do
  begin
    if J = MatchedIndex then
      Continue;

    if not Rules[ J ].Enabled then
      Continue;

    // Check if this rule's pattern is more specific (longer) and also matches
    if ( Length( Rules[ J ].TypePattern ) >
      Length( MatchedPattern ) ) and
      MatchesTypePattern( TypeName, Rules[ J ].TypePattern ) then
    begin
      Result        := Rules[ J ].TypePattern;
      Exit; // Return first more specific match found
    end;
  end;

end;

/// <summary>
/// Tells whether a token can be the name in a field or variable declaration: a plain identifier
/// or a word the lexer reads as a directive ( Name, Index, Default, Read, ... ), but not a
/// visibility word.
/// </summary>
function IsDeclaredName( Token: TToken ): Boolean;
begin
  Result            := Token.IsFreeUsableIdent and
    ( Token.Kind not in [ tkI_strict, tkI_private, tkI_protected, tkI_public, tkI_published, tkI_automated ] );
end;

/// <summary>Tells whether a type's name follows a one-letter convention: the letter and then a capital ( IFoo ).</summary>
/// <param name="Name">The name.</param>
/// <param name="Letter">The letter, a capital.</param>
/// <returns>False for a name that only begins with the letter ( Item ).</returns>
function HasTypeLetter( const Name: string; Letter: Char ): Boolean;
begin
  Result            := ( Length( Name ) >= 2 ) and ( Name[ 1 ] = Letter ) and CharInSet( Name[ 2 ], [ 'A'..'Z' ] );
end;

/// <summary>Tells whether a class name follows the exception convention: E and then a capital ( EFooError ).</summary>
function IsExceptionClassName( const Name: string ): Boolean;
begin
  Result            := HasTypeLetter( Name, 'E' );
end;

/// <summary>Tells whether an alias has the I, P or E of the type it stands for, and so is named as it should be.</summary>
/// <param name="Name">The alias.</param>
/// <param name="Target">The type's name, without its unit; <c>Pointer</c> counts as one with a P.</param>
/// <returns>True for IFoo = IBar, PFoo = Pointer and EFoo = EBar.</returns>
function KeepsTargetPrefix( const Name, Target: string ): Boolean;
begin
  Result            := ( HasTypeLetter( Name, 'P' ) and SameText( Target, 'Pointer' ) );
  for var Letter in [ 'I', 'P', 'E' ] do
    Result          := Result or ( HasTypeLetter( Name, Letter ) and HasTypeLetter( Target, Letter ) );
end;

type
  /// <summary>An open construct on the statement stack of <see cref="CheckStatementAntiPatterns"/>.</summary>
  TStatementKind = (
    /// <summary>begin ... end.</summary>
    skBegin,
    /// <summary>asm ... end.</summary>
    skAsm,
    /// <summary>try ... end.</summary>
    skTry,
    /// <summary>case ... end ( in code ).</summary>
    skCase,
    /// <summary>repeat ... until.</summary>
    skRepeat,
    /// <summary>A record, class, object or interface body, closed by end.</summary>
    skTypeBody,
    /// <summary>if statement, open until its statement ends.</summary>
    skIf,
    /// <summary>for statement, open until its statement ends.</summary>
    skFor,
    /// <summary>while statement, open until its statement ends.</summary>
    skWhile,
    /// <summary>with statement, open until its statement ends.</summary>
    skWith
    );

  /// <summary>A set of <see cref="TStatementKind"/> values.</summary>
  TStatementKindSet = set of TStatementKind;

/// <summary>
/// The nesting anti-patterns ( NestedWith, DeepNesting, LongMethod ), on a stack of the open
/// blocks and statements.  A block ( begin, try, case, asm, repeat, a type body ) is closed by its
/// own end or until; a control statement ( if, for, while, with ) by the ';', end, until, except
/// or finally that ends its statement, so statements in sequence never add up to nesting.
/// </summary>
/// <param name="FileName">Path of the unit, stored on each violation.</param>
/// <param name="UnitName">Unit name, stored on each violation.</param>
/// <param name="Source">UTF-8 text of the unit.</param>
/// <param name="Options">Which of the three checks run, and their limits.</param>
/// <param name="Violations">Receives the violations found.</param>
procedure CheckStatementAntiPatterns( const FileName, UnitName: string; const Source: UTF8String;
  const Options: TStyleCheckOptions; Violations: TList<TStyleViolation> );
const
  BlockKinds        = [ skBegin, skAsm, skTry, skCase, skRepeat, skTypeBody ];
  CodeBlockKinds    = [ skBegin, skAsm, skTry, skCase, skRepeat ];
  NestKinds         = [ skCase, skRepeat, skIf, skFor, skWhile ];
var
  Stack             : TList<TStatementKind>;
  Lexer             : TDelphiLexer;
  Token, PrevToken  : TToken;
  CodeDepth         : Integer; // open code blocks ( begin, asm, try, case, repeat )
  BodyIndex         : Integer; // stack index of the open routine body's begin, or -1
  BodyStartLine     : Integer;
  BodyName          : string; // name of the routine whose body is open
  Headings          : TList<string>; // routine headings seen whose body has not opened yet, newest last
  CapturingName     : Boolean;
  NamedHeadingCheck : Boolean; // a routine keyword was seen: is the next token its name?
  IsProgram         : Boolean; // the source is a program or library ( it has a main block )
  PendingBody       : ( pbNone, pbNext, pbInParen ); // a pushed type body awaiting proof it has one
  PendingParen      : Integer;
  ParenDepth        : Integer;

  procedure Report( const Rule, Expected, Actual: string; Line, Column: Integer );
  var
    Violation       : TStyleViolation;
  begin
    Violation.FileName := FileName;
    Violation.UnitName := UnitName;
    Violation.Line  := Line;
    Violation.Column := Column;
    Violation.Rule  := Rule;
    Violation.Expected := Expected;
    Violation.Actual := Actual;
    Violation.Severity := 'Warning';
    Violation.Category := 'AntiPattern';
    Violations.Add( Violation );
  end;

  function CountOf( Kinds: TStatementKindSet ): Integer;
  begin
    Result          := 0;
    for var Kind in Stack do
      if Kind in Kinds then
        Inc( Result );
  end;

  procedure Push( Kind: TStatementKind );
  begin
    if Kind in CodeBlockKinds then
      Inc( CodeDepth );
    Stack.Add( Kind );

    if ( Kind = skWith ) and Options.CheckNestedWith and ( CountOf( [ skWith ] ) > 1 ) then
      Report( 'NestedWith', 'Avoid nested "with" statements', 'Nested "with" at depth ' + IntToStr( CountOf( [ skWith ] ) ),
        Token.Line + 1, Token.Column );
    if ( Kind in NestKinds ) and Options.CheckDeepNesting and ( CountOf( NestKinds ) > Options.MaxNestingDepth ) then
      Report( 'DeepNesting', 'Nesting depth should be <= ' + IntToStr( Options.MaxNestingDepth ),
        'Nesting depth is ' + IntToStr( CountOf( NestKinds ) ), Token.Line + 1, Token.Column );
  end;

  procedure Pop;
  begin
    var Kind        := Stack.Last;
    Stack.Delete( Stack.Count - 1 );
    if Kind in CodeBlockKinds then
      Dec( CodeDepth );

    // The routine body's own end: measure it.
    if ( Stack.Count = BodyIndex ) and ( Kind in [ skBegin, skAsm ] ) then
    begin
      if Options.CheckLongMethods and ( Token.Line - BodyStartLine + 1 > Options.MaxMethodLines ) then
        Report( 'LongMethod', 'Method should have at most ' + IntToStr( Options.MaxMethodLines ) + ' lines',
          BodyName + ' is ' + IntToStr( Token.Line - BodyStartLine + 1 ) + ' lines', BodyStartLine + 1, 0 );
      BodyIndex     := -1;
      BodyName      := '';
    end;
  end;

  procedure PopStatements;
  begin
    while ( Stack.Count > 0 ) and ( Stack.Last not in BlockKinds ) do
      Pop;
  end;

  procedure PushBlock( Kind: TStatementKind );
  begin
    // The first begin ( or asm ) outside any code block opens a routine body ( or the program's ).
    if ( Kind in [ skBegin, skAsm ] ) and ( CodeDepth = 0 ) then
    begin
      BodyIndex     := Stack.Count;
      BodyStartLine := Token.Line;
      // The newest heading without a body is this body's routine ( a nested routine's body
      // closes before its outer routine's opens ).  A body with none is a program's main block, or
      // in a unit the second body of a routine whose $IFDEF gives it two ( both are lexed ).
      if Headings.Count > 0 then
      begin
        BodyName    := Headings.Last;
        Headings.Delete( Headings.Count - 1 );
      end
      else if IsProgram then
        BodyName    := 'main block'
      else
        BodyName    := 'unnamed body';
    end;
    Push( Kind );
  end;

  procedure ResetCode;
  // Forget every open code block and statement ( kept: type bodies ).  Used where no code can be
  // open, so whatever is left over came from lexing both branches of an $IFDEF.
  begin
    for var i := Stack.Count - 1 downto 0 do
      if Stack[ i ] <> skTypeBody then
        Stack.Delete( i );
    CodeDepth       := 0;
    BodyIndex       := -1;
    BodyName        := '';
  end;

begin
  Stack             := TList<TStatementKind>.Create;
  Headings          := TList<string>.Create;
  Lexer             := TDelphiLexer.Create( FileName, Source );
  try
    PrevToken       := nil;
    CodeDepth       := 0;
    BodyIndex       := -1;
    BodyStartLine   := 0;
    BodyName        := '';
    CapturingName   := False;
    NamedHeadingCheck := False;
    IsProgram       := False;
    PendingBody     := pbNone;
    PendingParen    := 0;
    ParenDepth      := 0;

    while Lexer.NextToken( Token ) do
    begin
      if Token.Kind in [ tkComment, tkDirective ] then
        Continue;

      if Token.Kind = tkLParan then
        Inc( ParenDepth )
      else if ( Token.Kind = tkRParan ) and ( ParenDepth > 0 ) then
        Dec( ParenDepth );

      // A type body pushed on the previous token: "class of X", "class;", "class( TBase );" and a
      // generic constraint ( <T: record> ) open no body, so their push is undone.
      if PendingBody = pbNext then
      begin
        if Token.Kind in [ tkI_of, tkSemicolon, tkGreaterThan, tkComma ] then
        begin
          if ( Stack.Count > 0 ) and ( Stack.Last = skTypeBody ) then
            Pop;
          PendingBody := pbNone;
        end
        else if Token.Kind = tkLParan then
        begin
          PendingBody := pbInParen;
          PendingParen := ParenDepth - 1;
        end
        else
          PendingBody := pbNone;
      end
      else if ( PendingBody = pbInParen ) and ( Token.Kind = tkRParan ) and ( ParenDepth = PendingParen ) then
      begin
        PendingBody := pbNext;
        PrevToken   := Token;
        Continue;
      end;

      // A routine keyword followed by a name is a heading, never an anonymous method, so no code
      // can be open there: anything still open is left over from both branches of an $IFDEF.
      if NamedHeadingCheck then
      begin
        NamedHeadingCheck := False;
        if IsDeclaredName( Token ) and ( CodeDepth > 0 ) then
        begin
          ResetCode;
          Headings.Add( '' );
          CapturingName := True;
        end;
      end;

      // The routine name after procedure / function ...: identifiers and dots.
      if CapturingName then
      begin
        // A reserved word ends the name ( "procedure of object", a section keyword ).
        if ( IsDeclaredName( Token ) or ( Token.Kind = tkQualifier ) ) and ( Headings.Count > 0 ) then
          Headings[ Headings.Count - 1 ] := Headings.Last + Token.Value
        else
          CapturingName := False;
      end;

      case Token.Kind of
        tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_operator:
          // A routine header outside any code ( not an anonymous method ): nothing left open in
          // the previous routine may count against this one.
          if CodeDepth = 0 then
          begin
            PopStatements;
            // A method declared in a type body and a procedural type ( after '=', ':' or 'to' )
            // have no body here, so they name none.
            if not ( ( Stack.Count > 0 ) and ( Stack.Last = skTypeBody ) ) and
              not ( ( PrevToken <> nil ) and ( PrevToken.Kind in [ tkEqual, tkColon, tkI_to ] ) ) then
            begin
              Headings.Add( '' );
              CapturingName := True;
            end;
          end
          else
            NamedHeadingCheck := True;
        tkI_external, tkI_forward:
          // An external or forward declaration has no body here: its heading names none.
          if ( CodeDepth = 0 ) and ( Headings.Count > 0 ) and ( PrevToken <> nil ) and ( PrevToken.Kind = tkSemicolon ) and
            not ( ( Stack.Count > 0 ) and ( Stack.Last = skTypeBody ) ) then
            Headings.Delete( Headings.Count - 1 );
        tkI_program, tkI_library:
          // Only as the first word: library is also a hint directive ( procedure X; library; ).
          if PrevToken = nil then
            IsProgram := True;
        tkI_implementation, tkI_initialization, tkI_finalization:
          begin
            ResetCode;
            Headings.Clear;
          end;
        tkI_begin:
          PushBlock( skBegin );
        tkI_asm:
          PushBlock( skAsm );
        tkI_try:
          PushBlock( skTry );
        tkI_repeat:
          PushBlock( skRepeat );
        tkI_case:
          // A variant part of a record has no end of its own: the record's end closes it.
          if not ( ( Stack.Count > 0 ) and ( Stack.Last = skTypeBody ) ) then
            PushBlock( skCase );
        tkI_record, tkI_class, tkI_object, tkI_interface, tkI_dispinterface:
          if ( PrevToken <> nil ) and ( PrevToken.Kind in [ tkEqual, tkI_packed, tkColon ] ) then
          begin
            Push( skTypeBody );
            PendingBody := pbNext;
          end;
        tkI_if:
          begin
            // else if: the if after else replaces the one the else belongs to, so a chain is one level.
            if ( PrevToken <> nil ) and ( PrevToken.Kind = tkI_else ) and ( Stack.Count > 0 ) and ( Stack.Last = skIf ) then
              Pop;
            Push( skIf );
          end;
        tkI_for:
          Push( skFor );
        tkI_while:
          Push( skWhile );
        tkI_with:
          Push( skWith );
        tkSemicolon, tkI_except, tkI_finally:
          PopStatements;
        tkI_else:
          // else belongs to the innermost open if, which stays open until its statement ends.
          while ( Stack.Count > 0 ) and ( Stack.Last not in BlockKinds ) and ( Stack.Last <> skIf ) do
            Pop;
        tkI_end:
          begin
            PopStatements;
            if Stack.Count > 0 then
              Pop;
          end;
        tkI_until:
          begin
            PopStatements;
            if ( Stack.Count > 0 ) and ( Stack.Last = skRepeat ) then
              Pop;
          end;
      end;

      PrevToken     := Token;
    end;
  finally
    Lexer.Free;
    Headings.Free;
    Stack.Free;
  end;
end;

/// <summary>
/// Checks the parameter list of each routine heading, in a pass of its own over the unit: each name must
/// start with A ( <c>CheckParameters</c> ), and there may be no more than <c>MaxParameters</c> of them
/// ( <c>CheckLongParamLists</c> ).  A parameter is a name ( <c>A, B: Integer</c> is two ).
/// A heading with a qualified name ( a method body, <c>TFoo.Bar</c> ) is not checked, because the class
/// declares it; an implementation heading that repeats an interface declaration ( same name and count )
/// is not reported again; a heading with no name ( a procedural type, an anonymous method ) is skipped.
/// </summary>
/// <param name="FileName">Path of the unit, stored on each violation.</param>
/// <param name="UnitName">Unit name, stored on each violation.</param>
/// <param name="Source">UTF-8 text of the unit.</param>
/// <param name="Options">Says which of the two checks run, and supplies <c>MaxParameters</c>.</param>
/// <param name="Violations">Receives the violations found.</param>
procedure CheckParameterLists( const FileName, UnitName: string; const Source: UTF8String;
  const Options: TStyleCheckOptions; Violations: TList<TStyleViolation> );
type
  TState            = ( lsIdle, lsName, lsList );
var
  Lexer             : TDelphiLexer;
  Token             : TToken;
  State             : TState;
  RoutineName       : string;
  Qualified         : Boolean;
  InImplementation  : Boolean;
  ParenDepth        : Integer;
  BracketDepth      : Integer;
  AngleDepth        : Integer; // inside a generic name's < >, whose constraints hold ':' and ','
  Names             : TList<TToken>; // the current list's parameter names
  InNames           : Boolean;
  InterfaceKeys     : TStringList;
  Violation         : TStyleViolation;
begin
  InterfaceKeys     := TStringList.Create;
  Names             := TList<TToken>.Create;
  Lexer             := TDelphiLexer.Create( FileName, Source );
  try
    InterfaceKeys.CaseSensitive := False;
    InterfaceKeys.Sorted := True;
    InterfaceKeys.Duplicates := dupIgnore;
    State           := lsIdle;
    RoutineName     := '';
    Qualified       := False;
    InImplementation := False;
    ParenDepth      := 0;
    BracketDepth    := 0;
    AngleDepth      := 0;
    InNames         := False;

    while Lexer.NextToken( Token ) do
    begin
      if Token.Kind in [ tkComment, tkDirective ] then
        Continue;

      case State of
        lsIdle:
          if Token.Kind = tkI_implementation then
            InImplementation := True
          else if Token.Kind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_operator ] then
          begin
            State   := lsName;
            RoutineName := '';
            Qualified := False;
            AngleDepth := 0;
          end;

        lsName:
          if Token.Kind = tkLessThan then
            Inc( AngleDepth )
          else if Token.Kind = tkGreaterThan then
            Dec( AngleDepth )
          else if AngleDepth > 0 then
            // a generic parameter or its constraint ( <T: class, constructor> ): part of the name
          else if Token.Kind = tkLParan then
          begin
            if RoutineName = '' then
              State := lsIdle // procedural type or anonymous method: no name
            else
            begin
              State := lsList;
              ParenDepth := 1;
              BracketDepth := 0;
              Names.Clear;
              InNames := True;
            end;
          end
          else if Token.Kind = tkDot then
            Qualified := True
          else if Token.Kind in [ tkSemicolon, tkColon, tkEqual ] then
            State   := lsIdle // no parameter list
          else if not IsDeclaredName( Token ) then
            State   := lsIdle // a reserved word ( begin, of ... ): an anonymous method or a type, not a heading
          else if RoutineName = '' then
            RoutineName := Token.Value;

        lsList:
          if Token.Kind = tkLParan then
            Inc( ParenDepth )
          else if Token.Kind = tkRParan then
          begin
            Dec( ParenDepth );
            if ParenDepth = 0 then
            begin
              State := lsIdle;
              var sKey := RoutineName + '/' + IntToStr( Names.Count );
              var bRepeat := InImplementation and ( InterfaceKeys.IndexOf( sKey ) >= 0 );
              if not InImplementation then
                InterfaceKeys.Add( sKey );
              if Qualified or bRepeat then
                Continue;
              if Options.CheckParameters then
                for var Name in Names do
                  if CheckName( Name.Value, 'ParameterPrefix', 'A', Name.Line, Name.Column, FileName, UnitName, 'Info', Violation ) then
                    Violations.Add( Violation );
              if Options.CheckAntiPatterns and Options.CheckLongParamLists and ( Names.Count > Options.MaxParameters ) then
              begin
                Violation.FileName := FileName;
                Violation.UnitName := UnitName;
                Violation.Line := Token.Line + 1;
                Violation.Column := Token.Column;
                Violation.Rule := 'LongParamList';
                Violation.Expected := 'Parameter count should be <= ' + IntToStr( Options.MaxParameters );
                Violation.Actual := IntToStr( Names.Count ) + ' parameters';
                Violation.Severity := 'Info';
                Violation.Category := 'AntiPattern';
                Violations.Add( Violation );
              end;
            end;
          end
          else if ParenDepth = 1 then
          begin
            if Token.Kind = tkLBracket then
              Inc( BracketDepth )
            else if Token.Kind = tkRBracket then
              Dec( BracketDepth )
            else if BracketDepth = 0 then
            begin
              if Token.Kind = tkSemicolon then
                InNames := True
              else if Token.Kind = tkColon then
                InNames := False
              else if InNames and IsDeclaredName( Token ) and ( Token.Kind <> tkI_out ) and
                not SameText( Token.Value, 'constref' ) then
                Names.Add( Token );
            end;
          end;
      end;
    end;
  finally
    Lexer.Free;
    Names.Free;
    InterfaceKeys.Free;
  end;
end;

type
  /// <summary>Where <see cref="CheckStyleSource"/> stood when a type's body opened.</summary>
  TBodyState = record
    /// <summary>The name of the type whose body opened; empty when it has none.</summary>
    Name: string;
    /// <summary>Whether the declarations were constants.</summary>
    InBodyConst: Boolean;
    /// <summary>Whether the declarations belonged to a class.</summary>
    InClass: Boolean;
    /// <summary>Whether they were private.</summary>
    InPrivate: Boolean;
    /// <summary>Whether they were protected.</summary>
    InProtected: Boolean;
  end;

/// <summary>Merges the findings of the passes, each of which appends its own in file order.</summary>
/// <param name="AViolations">The findings, pass by pass.</param>
/// <returns>They in file order; findings at one position keep their pass order.</returns>
function InFileOrder( const AViolations: TArray<TStyleViolation> ): TArray<TStyleViolation>;
begin
  var Rows: TArray<Integer>;
  SetLength( Rows, Length( AViolations ) );
  for var i := 0 to High( Rows ) do
    Rows[ i ]       := i;
  SortResultRows( Rows, True,
    function( Left, Right: Integer ): Integer
    begin
      Result        := AViolations[ Left ].Line - AViolations[ Right ].Line;
      if Result = 0 then
        Result      := AViolations[ Left ].Column - AViolations[ Right ].Column;
    end );
  SetLength( Result, Length( Rows ) );
  for var i := 0 to High( Rows ) do
    Result[ i ]     := AViolations[ Rows[ i ] ];
end;

function CheckStyleSource( const FileName: string; const Source: UTF8String;
  const Options: TStyleCheckOptions ): TArray<TStyleViolation>;
var
  Lexer             : TDelphiLexer;
  Token, IdentToken, TypeToken: TToken;
  ViolationList     : TList<TStyleViolation>;
  Violation         : TStyleViolation;
  UnitName, TypeName, QualifiedName: string;
  InType, InClass   : Boolean;
  InBodyConst       : Boolean; // in a const section inside a type's body
  InPrivate, InProtected: Boolean;
  InMethodDeclaration: Boolean;
  InVarSection, InUsesClause: Boolean;
  ParenDepth        : Integer;
  CheckTypes, CheckInterfaces, CheckFields: Boolean;
  CheckExceptions, CheckPointers, CheckParameters: Boolean;
  CheckVariablePrefixes, CheckUnitScopeNames: Boolean;
  // Anti-pattern detection variables
  CheckAntiPatterns, CheckEmptyFinally: Boolean;
  InFinally         : Boolean;
  FinallyLine       : Integer;
  FinallyHasContent : Boolean;
  InPropertyDecl    : Boolean;
  PropertyNesting   : Integer; // ( and [ open inside the current property declaration
  UsesName          : string;
  UsesToken         : TToken;
  UsesAfterDot      : Boolean;
  Rules             : TArray<TTypePrefixRule>;
  // The types whose body is open, outermost first, each with the state to go back to at its "end"
  Bodies            : TArray<TBodyState>;
  // The names before the current one in a declaration's list ( A, B: string )
  ListedNames       : TArray<TToken>;

  // The code token after AToken, without moving the lexer's read position; nil at the end.
  function NextCodeToken( AToken: TToken ): TToken;
  begin
    repeat
      while ( Lexer.Count <= AToken.TokenIndex + 1 ) and ( Lexer.GetToken <> nil ) do ;
      if Lexer.Count <= AToken.TokenIndex + 1 then
        Exit( nil );
      AToken        := Lexer.Tokens[ AToken.TokenIndex + 1 ];
    until AToken.Kind not in [ tkComment, tkDirective ];
    Result          := AToken;
  end;

  // Moves the lexer and AToken from a name to the ",", ":", "=" or "<" of its declaration, past comments and
  // directives.  False, with nothing taken, when anything else follows: the main loop has to see that.
  function MoveToDeclaration( var AToken: TToken ): Boolean;
  begin
    var Next        := NextCodeToken( AToken );
    Result          := ( Next <> nil ) and ( Next.Kind in [ tkComma, tkColon, tkEqual, tkLessThan ] );
    if Result then
      while ( AToken <> Next ) and Lexer.NextToken( AToken ) do ;
  end;

  // True when AType ( class, record or interface ) opens a body that its own "end" closes, rather than being
  // a forward declaration, a class reference, "class( TBase );" or a generic constraint.
  function HasBody( AType: TToken ): Boolean;
  begin
    var Next        := NextCodeToken( AType );
    while ( Next <> nil ) and ( Next.Kind in [ tkI_sealed, tkI_abstract ] ) do
      Next          := NextCodeToken( Next );
    if ( Next <> nil ) and ( Next.Kind = tkLParan ) then
    begin
      while ( Next <> nil ) and ( Next.Kind <> tkRParan ) do
        Next        := NextCodeToken( Next );
      if Next <> nil then
        Next        := NextCodeToken( Next );
    end;
    Result          := ( Next <> nil ) and ( Next.Kind not in [ tkSemicolon, tkI_of, tkComma, tkGreaterThan ] );
  end;

  // True when the code token before AToken is an AKind.
  function Follows( AToken: TToken; AKind: TTokenKind ): Boolean;
  begin
    var Index       := AToken.TokenIndex - 1;
    while ( Index >= 0 ) and ( Lexer.Tokens[ Index ].Kind in [ tkComment, tkDirective ] ) do
      Dec( Index );
    Result          := ( Index >= 0 ) and ( Lexer.Tokens[ Index ].Kind = AKind );
  end;

  // Enters the body AType opens, if it has one.  AName is the type's name, '' for a record without one.
  procedure OpenBody( AType: TToken; const AName: string = '' );
  begin
    if not HasBody( AType ) then
      Exit;
    // The same type again is its heading in the other {$IFDEF} branch: both share one "end"
    if ( Bodies <> nil ) and ( ( ( AName <> '' ) and SameText( Bodies[ High( Bodies ) ].Name, AName ) ) or
      Follows( AType, tkI_class ) or Follows( AType, tkI_record ) or Follows( AType, tkI_interface ) ) then
    begin
      InClass       := InClass or ( AType.Kind = tkI_class );
      Exit;
    end;
    var State: TBodyState;
    State.Name      := AName;
    State.InBodyConst := InBodyConst;
    State.InClass   := InClass;
    State.InPrivate := InPrivate;
    State.InProtected := InProtected;
    Bodies          := Bodies + [ State ];
    // The section before the first visibility keyword is "published" for forms, so nothing is private yet
    InClass         := AType.Kind = tkI_class;
    InBodyConst     := False;
    InPrivate       := False;
    InProtected     := False;
  end;

  // Leaves the innermost body; the "end" of a statement block has none.
  procedure CloseBody;
  begin
    if Bodies = nil then
      Exit;
    var State       := Bodies[ High( Bodies ) ];
    SetLength( Bodies, High( Bodies ) );
    InClass         := State.InClass;
    InBodyConst     := State.InBodyConst;
    InPrivate       := State.InPrivate;
    InProtected     := State.InProtected;
  end;

  // The "=" after a generic type's parameters, with ALess on their "<"; nil when this is no type declaration.
  function EqualAfterTypeParameters( ALess: TToken ): TToken;
  begin
    var Depth       := 1;
    Result          := ALess;
    while Depth > 0 do
    begin
      Result        := NextCodeToken( Result );
      if ( Result = nil ) or ( Result.Kind in [ tkLParan, tkEqual ] ) then
        Exit( nil );
      if Result.Kind = tkLessThan then
        Inc( Depth )
      else if Result.Kind = tkGreaterThan then
        Dec( Depth );
    end;
    Result          := NextCodeToken( Result );
    if ( Result <> nil ) and ( Result.Kind <> tkEqual ) then
      Result        := nil;
  end;

  // True when the class declared by AClass ( the "class" keyword ) descends from Exception or from a class named as an
  // exception is ( EDatabaseError ).
  function DescendsFromException( AClass: TToken ): Boolean;
  begin
    Result          := False;
    var Next        := NextCodeToken( AClass );
    while ( Next <> nil ) and ( Next.Kind in [ tkI_sealed, tkI_abstract ] ) do
      Next          := NextCodeToken( Next );
    if ( Next = nil ) or ( Next.Kind <> tkLParan ) then
      Exit;
    var sAncestor   := '';
    Next            := NextCodeToken( Next );
    while ( Next <> nil ) and ( Next.IsFreeUsableIdent or ( Next.Kind = tkDot ) ) do
    begin
      sAncestor     := Next.Value; // of System.SysUtils.Exception, the last part
      Next          := NextCodeToken( Next );
    end;
    Result          := SameText( sAncestor, 'Exception' ) or IsExceptionClassName( sAncestor );
  end;

  // The type an alias stands for, AFirst the token after its "=": of "type Other.TBag<T>.IFoo" the last name, IFoo.
  function AliasTarget( AFirst: TToken ): string;
  begin
    Result          := '';
    var Next        := AFirst;
    if Next.Kind = tkI_type then
      Next          := NextCodeToken( Next );
    while ( Next <> nil ) and Next.IsFreeUsableIdent do
    begin
      Result        := Next.Value;
      Next          := NextCodeToken( Next );
      if ( Next <> nil ) and ( Next.Kind = tkLessThan ) then
      begin
        var Depth   := 0;
        repeat
          if Next.Kind = tkLessThan then
            Inc( Depth )
          else if Next.Kind = tkGreaterThan then
            Dec( Depth );
          Next      := NextCodeToken( Next );
        until ( Next = nil ) or ( Depth = 0 ) or ( Next.Kind = tkSemicolon );
      end;
      if ( Next = nil ) or ( Next.Kind <> tkDot ) then
        Exit;
      Next          := NextCodeToken( Next );
    end;
  end;

  // True when AParen opens an enumeration: in a class body, "Mask = ( 1 shl cBits )" is a constant.
  function IsEnumeration( AParen: TToken ): Boolean;
  begin
    var Name        := NextCodeToken( AParen );
    Result          := ( Name <> nil ) and Name.IsFreeUsableIdent;
  end;

  // Reports a declared name that lacks the prefix.
  procedure CheckPrefix( AName: TToken; const ARule, APrefix, ASeverity: string );
  begin
    if CheckName( AName.Value, ARule, APrefix, AName.Line, AName.Column, FileName, UnitName, ASeverity, Violation ) then
      ViolationList.Add( Violation );
  end;

  // Checks a name against the first type-prefix rule its type matches.  Returns False when no rule matches.
  function CheckTypeRule( AName: TToken; const ATypeName, ARule: string ): Boolean;
  begin
    Result          := False;
    if not ( CheckVariablePrefixes and Options.UseTypePrefixRules ) or ( ATypeName = '' ) then
      Exit;
    for var I := 0 to High( Rules ) do
      if Rules[ I ].Enabled and MatchesTypePattern( ATypeName, Rules[ I ].TypePattern ) then
      begin
        if CheckName( AName.Value, ARule, Rules[ I ].Prefix, AName.Line, AName.Column, FileName, UnitName, 'Warning', Violation ) then
        begin
          Violation.Expected := Rules[ I ].Prefix + '... (for ' + Rules[ I ].TypePattern + ')';
          // Check for more specific rule that also matches
          var sSpecific := FindMoreSpecificRule( ATypeName, Rules, I );
          if sSpecific <> '' then
            Violation.Expected := Violation.Expected + ' [Note: also matches ' + sSpecific + ' rule]';
          ViolationList.Add( Violation );
        end;
        Exit( True ); // First matching rule wins
      end;
  end;

  // Counts a parenthesis.  Every token a look-ahead takes is counted too, or the depth would never come back to 0.
  procedure CountParen( AToken: TToken );
  begin
    if AToken.Kind = tkLParan then
      Inc( ParenDepth )
    else if ( AToken.Kind = tkRParan ) and ( ParenDepth > 0 ) then
      Dec( ParenDepth );
  end;

  // Keeps a name followed by a comma until the ":" of its list; anything else after it ends the list.
  procedure NoteListedName( AName, ANext: TToken );
  begin
    if ANext.Kind = tkComma then
      ListedNames   := ListedNames + [ AName ]
    else
      ListedNames   := nil;
  end;

  // The name a type rule has for a dynamic array ( "array of String" ), the lexer on its "array"; '' for one of a type
  // without a name, and for one with bounds.
  function ArrayTypeName( AArray: TToken ): string;
  begin
    Result          := '';
    var Next        := NextCodeToken( AArray );
    if ( Next = nil ) or ( Next.Kind <> tkI_of ) then
      Exit;
    Next            := NextCodeToken( Next );
    if ( Next <> nil ) and ( Next.Kind in [ tkIdent, tkI_string ] ) then
      Result        := 'array of ' + Next.Value;
  end;

  // Checks a private or protected field and the names listed before it, the lexer on the ":" after its name: a
  // type-prefix rule for its type replaces the F rule.
  procedure CheckField( AName: TToken );
  begin
    var sTypeName   := '';
    repeat
      if not Lexer.NextToken( TypeToken ) then
        Exit; // the source ends inside the declaration
    until TypeToken.Kind not in [ tkComment, tkDirective ];
    CountParen( TypeToken );
    if TypeToken.Kind in [ tkIdent, tkI_string ] then
      sTypeName     := TypeToken.Value
    else if TypeToken.Kind = tkI_record then
      OpenBody( TypeToken )
    else if TypeToken.Kind = tkI_array then
      sTypeName     := ArrayTypeName( TypeToken );
    // A type with no name ( a set, a pointer, a method type ) has no rule of its own
    for var Name in ListedNames + [ AName ] do
      if not CheckTypeRule( Name, sTypeName, 'FieldTypePrefix' ) and CheckFields then
        CheckPrefix( Name, 'FieldPrefix', 'F', 'Warning' );
  end;

begin

  Result            := nil;
  CheckTypes        := Options.CheckTypes;
  CheckInterfaces   := Options.CheckInterfaces;
  CheckFields       := Options.CheckFields;
  CheckExceptions   := Options.CheckExceptions;
  CheckPointers     := Options.CheckPointers;
  CheckParameters   := Options.CheckParameters;
  CheckVariablePrefixes := Options.CheckVariablePrefixes;
  CheckUnitScopeNames := Options.CheckUnitScopeNames;
  CheckAntiPatterns := Options.CheckAntiPatterns;
  CheckEmptyFinally := Options.CheckEmptyFinally;
  Rules             := Options.TypePrefixRules;

  UnitName          := ChangeFileExt( ExtractFileName( FileName ), '' );
  ViolationList     := TList<TStyleViolation>.Create;
  InType            := False;
  InBodyConst       := False;
  InClass           := False;
  InPrivate         := False;
  InProtected       := False;
  InMethodDeclaration := False;
  InVarSection      := False;
  InUsesClause      := False;
  ParenDepth        := 0;
  // Anti-pattern state initialization
  InFinally         := False;
  FinallyLine       := 0;
  FinallyHasContent := False;
  InPropertyDecl    := False;
  PropertyNesting   := 0;
  UsesName          := '';
  UsesToken         := nil;
  UsesAfterDot      := False;

  try
    Lexer           := TDelphiLexer.Create( FileName, Source );

    try
      while Lexer.NextToken( Token ) do
      begin
        // Track the uses clause and collect each unit name whole, its dotted parts included, so a
        // name already written with its scope ( System.SysUtils ) is not looked up again by its last
        // part.  A name is checked when the comma, the semicolon or "in" after it arrives.
        if Token.Kind = tkI_uses then
        begin
          InUsesClause := True;
          UsesName := '';
          UsesAfterDot := False;
        end
        else if InUsesClause then
        begin
          if Token.IsIdent and ( Token.Kind <> tkI_in ) then
          begin
            if UsesAfterDot and ( UsesName <> '' ) then
              UsesName := UsesName + '.' + Token.Value
            else
            begin
              UsesName := Token.Value;
              UsesToken := Token;
            end;
            UsesAfterDot := False;
          end
          else if Token.Kind = tkQualifier then
            UsesAfterDot := True
          else if Token.Kind in [ tkComma, tkSemicolon, tkI_in ] then
          begin
            if CheckUnitScopeNames and ( UsesName <> '' ) then
            begin
              QualifiedName := GetQualifiedUnitName( UsesName );
              if ( QualifiedName <> '' ) and not MatchText( UsesName, Options.ProjectUnits ) then
              begin
                Violation.FileName := FileName;
                Violation.UnitName := UnitName;
                Violation.Line := UsesToken.Line + 1;
                Violation.Column := UsesToken.Column;
                Violation.Rule := 'UnitScopePrefix';
                Violation.Expected := QualifiedName;
                Violation.Actual := UsesName;
                Violation.Severity := 'Warning';
                Violation.Category := 'NamingConvention';
                ViolationList.Add( Violation );
              end;
            end;
            UsesName := '';
            UsesAfterDot := False;
            if Token.Kind = tkSemicolon then
              InUsesClause := False;
          end;
        end;

        // A list of names holds only names and commas
        if ( Token.Kind not in [ tkComma, tkComment, tkDirective ] ) and not IsDeclaredName( Token ) then
          ListedNames := nil;

        // Track type section
        if Token.Kind = tkI_type then
        begin
          InType    := True;
          InVarSection := False;
        end
        else if Token.Kind = tkI_var then
        begin
          // Enter var section (but not inside a type's body - those are fields - nor in a parameter list)
          if ( Bodies = nil ) and ( ParenDepth = 0 ) then
          begin
            InType  := False;
            InVarSection := True;
          end;
        end
        else if ( Token.Kind in [ tkI_const, tkI_implementation, tkI_initialization, tkI_finalization,
          tkI_procedure, tkI_function, tkI_constructor,
          tkI_destructor, tkI_begin ] ) and not Follows( Token, tkI_to ) and
          ( ( Token.Kind <> tkI_const ) or ( ParenDepth = 0 ) ) then // "reference to function( const A: T )" is a type
        begin
          // End var section on other keywords
          InVarSection := False;

          // A body still open here had two headings, one per {$IFDEF} branch, and one "end"
          if Token.Kind in [ tkI_implementation, tkI_initialization, tkI_finalization, tkI_begin ] then
            while Bodies <> nil do
              CloseBody;

          // Methods and constants inside a type's body do not end the type section
          if Bodies = nil then
            InType  := False
          else
          begin
            // Inside a type - this is a method declaration
            if Token.Kind in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor ] then
              InMethodDeclaration := True;
          end;
        end;

        // Statements after an inline variable: the labels of a "case" are no variables
        if ( Bodies = nil ) and ( Token.Kind in [ tkI_case, tkI_if, tkI_for, tkI_while, tkI_repeat, tkI_with, tkI_try ] ) then
          InVarSection := False;

        // End method declaration on semicolon (when not in nested parentheses)
        if ( Token.Kind = tkSemicolon ) and ( ParenDepth = 0 ) then
          InMethodDeclaration := False;

        // Track the body of a type.  The look-aheads below open most of them; what gets here is a record that is
        // no named type, and a type with a comment before its keyword.  "class" is a modifier anywhere else.
        if ( Token.Kind = tkI_record ) or
          ( ( Token.Kind in [ tkI_class, tkI_interface, tkI_dispinterface ] ) and Follows( Token, tkEqual ) ) then
          OpenBody( Token )
        else if Token.Kind = tkI_end then
          CloseBody;

        // Constants in a type's body are neither types nor fields
        if ( Token.Kind = tkI_const ) and ( Bodies <> nil ) and ( ParenDepth = 0 ) and not InPropertyDecl then
          InBodyConst := True
        else if ( Token.Kind in [ tkI_var, tkI_type, tkI_class, tkI_procedure, tkI_function, tkI_constructor, tkI_destructor, tkI_property,
          tkI_private, tkI_protected, tkI_public, tkI_published ] ) and not Follows( Token, tkColon ) then // cRun: procedure = nil;
          InBodyConst := False;

        // Track visibility
        if InClass then
        begin
          if Token.Kind = tkI_private then
          begin
            InPrivate := True;
            InProtected := False;
          end
          else if Token.Kind = tkI_protected then
          begin
            InPrivate := False;
            InProtected := True;
          end
          else if Token.Kind in [ tkI_public, tkI_published ] then
          begin
            InPrivate := False;
            InProtected := False;
          end;
        end;

        // A property declaration names no field: skip it up to its own ';' ( an index list in [ ]
        // may hold ';' of its own ).  Its brackets are counted only inside it: no look-ahead runs
        // there, while elsewhere one can swallow a ']' ( [Volatile] FRefCount ).
        if InClass and ( Token.Kind = tkI_property ) then
        begin
          InPropertyDecl := True;
          PropertyNesting := 0;
        end
        else if InPropertyDecl then
        begin
          if Token.Kind in [ tkLBracket, tkLParan ] then
            Inc( PropertyNesting )
          else if ( Token.Kind in [ tkRBracket, tkRParan ] ) and ( PropertyNesting > 0 ) then
            Dec( PropertyNesting )
          else if ( Token.Kind = tkSemicolon ) and ( PropertyNesting = 0 ) then
            InPropertyDecl := False;
        end;

        // Track parameter lists
        CountParen( Token );

        // Check type definitions and field declarations
        // Note: Both checks are combined because look-ahead consumes the next token
        // Skip when inside parentheses (e.g., default parameter values like "Boolean = True")
        if InType and IsDeclaredName( Token ) and ( ParenDepth = 0 ) and not InPropertyDecl and not InBodyConst then
        begin
          IdentToken := Token;

          // Look ahead to determine if this is a type definition (=) or field (:)
          if MoveToDeclaration( Token ) then
          begin
            // Update ParenDepth for tokens consumed via look-ahead
            CountParen( Token );

            // The "=" of a generic type ( TBag<T: class> = class ) comes after its type parameters.
            if Token.Kind = tkLessThan then
            begin
              var Equal := EqualAfterTypeParameters( Token );
              if Equal <> nil then
                while ( Token <> Equal ) and Lexer.NextToken( Token ) do ;
            end;

            if ( Token.Kind = tkEqual ) and not InMethodDeclaration then // function IFoo.Bar = Baz; is no type
            begin
              // It's a type definition - look for the type being defined
              if Lexer.NextToken( Token ) then
              begin
                // An enumeration's '(' is consumed here, so count it: its values are not fields.
                if Token.Kind = tkLParan then
                  Inc( ParenDepth );

                // Skip "packed" if present
                if ( Token.Kind = tkI_packed ) and not Lexer.NextToken( Token ) then
                  Break;

                // Check what kind of type it is
                if Token.Kind = tkI_class then
                begin
                  // We consumed the 'class' keyword via look-ahead, so its body opens here
                  OpenBody( Token, IdentToken.Value );

                  // An exception class ( EFoo = class( Exception ) ) carries E, any other T
                  if DescendsFromException( Token ) then
                  begin
                    if CheckExceptions then
                      CheckPrefix( IdentToken, 'ExceptionPrefix', 'E', 'Warning' );
                  end
                  else if CheckTypes and not IsExceptionClassName( IdentToken.Value ) then
                    CheckPrefix( IdentToken, 'TypePrefix', 'T', 'Warning' );
                end
                else if ( Token.Kind = tkI_set ) or ( ( Token.Kind = tkLParan ) and IsEnumeration( Token ) ) then
                begin
                  if CheckTypes then
                    CheckPrefix( IdentToken, 'TypePrefix', 'T', 'Warning' );
                end
                else if Token.Kind in [ tkI_interface, tkI_dispinterface ] then
                begin
                  OpenBody( Token, IdentToken.Value );
                  // Check for I prefix
                  if CheckInterfaces then
                  begin
                    if CheckName( IdentToken.Value, 'InterfacePrefix', 'I', IdentToken.Line,
                      IdentToken.Column, FileName, UnitName, 'Warning', Violation ) then
                      ViolationList.Add( Violation );
                  end;
                end
                else if Token.Kind = tkI_record then
                begin
                  OpenBody( Token, IdentToken.Value );
                  // Check for T prefix
                  if CheckTypes then
                  begin
                    if CheckName( IdentToken.Value, 'TypePrefix', 'T', IdentToken.Line,
                      IdentToken.Column, FileName, UnitName, 'Warning', Violation ) then
                      ViolationList.Add( Violation );
                  end;
                end
                else if Token.Kind = tkPointer then
                begin
                  // Pointer type (^Something)
                  if CheckPointers then
                  begin
                    if CheckName( IdentToken.Value, 'PointerPrefix', 'P', IdentToken.Line,
                      IdentToken.Column, FileName, UnitName, 'Info', Violation ) then
                      ViolationList.Add( Violation );
                  end;
                end
                else if ( Token.Kind = tkI_type ) or ( Token.Kind = tkIdent ) then
                begin
                  // Type alias - one named as its target is needs no other prefix; else check if that is an exception
                  var sTarget := AliasTarget( Token );
                  if KeepsTargetPrefix( IdentToken.Value, sTarget ) then
                    // IFoo = Other.IFoo
                  else if SameText( sTarget, 'Exception' ) or IsExceptionClassName( sTarget ) then
                  begin
                    if CheckExceptions then
                    begin
                      if CheckName( IdentToken.Value, 'ExceptionPrefix', 'E', IdentToken.Line,
                        IdentToken.Column, FileName, UnitName, 'Warning', Violation ) then
                        ViolationList.Add( Violation );
                    end;
                  end
                  else
                  begin
                    // Generic type alias - check for T prefix
                    // Skip built-in types (Boolean, Integer, etc.) - these are valid type aliases
                    // and also appear in default parameter values like "Boolean = True"
                    if CheckTypes and not IsBuiltInType( IdentToken.Value ) then
                    begin
                      if CheckName( IdentToken.Value, 'TypePrefix', 'T', IdentToken.Line,
                        IdentToken.Column, FileName, UnitName, 'Info', Violation ) then
                        ViolationList.Add( Violation );
                    end;
                  end;
                end;
              end;
            end
            else if ( Token.Kind = tkColon ) and InClass and ( InPrivate or InProtected )
              and not InMethodDeclaration then
            begin
              // It's a field declaration inside a class
              CheckField( IdentToken );
            end;
            if Token = nil then
              Break; // the source ends inside the declaration
            NoteListedName( IdentToken, Token );
          end
          else
            ListedNames := nil;
        end;

        // Check variable declarations in var section
        if InVarSection and IsDeclaredName( Token ) and CheckVariablePrefixes and
          Options.UseTypePrefixRules and ( Bodies = nil ) and ( ParenDepth = 0 ) then
        begin
          IdentToken := Token;

          // Look ahead for : to confirm it's a variable declaration
          if MoveToDeclaration( Token ) then
          begin
            CountParen( Token );
            var bListed := Token.Kind = tkComma;
            if bListed then
              ListedNames := ListedNames + [ IdentToken ]
            else if Token.Kind = tkColon then
            begin
              // Get the type name
              if Lexer.NextToken( TypeToken ) then
              begin
                CountParen( TypeToken );
                TypeName := '';

                // Handle identifier types (String, Integer, TMyClass, etc.)
                if TypeToken.Kind in [ tkIdent, tkI_string ] then
                  TypeName := TypeToken.Value
                    // Handle array of X types
                else if TypeToken.Kind = tkI_array then
                begin
                  // Look for 'of' keyword
                  if Lexer.NextToken( Token ) and ( Token.Kind = tkI_of ) then
                  begin
                    // Get the element type
                    if Lexer.NextToken( Token ) then
                      if Token.Kind in [ tkIdent, tkI_string ] then
                        TypeName := 'array of ' + Token.Value
                      else if Token.Kind = tkI_record then
                        OpenBody( Token );
                  end;
                end
                else if TypeToken.Kind = tkI_record then
                  OpenBody( TypeToken );

                for var Name in ListedNames + [ IdentToken ] do
                  CheckTypeRule( Name, TypeName, 'VariablePrefix' );
              end;
            end;
            if not bListed then
              ListedNames := nil;
            if Token = nil then
              Break; // the source ends inside the declaration
          end
          else
            ListedNames := nil;
        end;

        // =================================================================
        // Anti-pattern detection
        // =================================================================
        if CheckAntiPatterns then
        begin
          // Track try/finally/except for empty finally detection
          if Token.Kind = tkI_finally then
          begin
            InFinally := True;
            FinallyLine := Token.Line;
            FinallyHasContent := False;
          end
          else if Token.Kind = tkI_except then
          begin
            InFinally := False; // except ends finally
          end
          else if InFinally then
          begin
            // Check if finally block has content (any token except 'end'); an include file can hold code
            if Token.Kind = tkI_end then
            begin
              // Check if finally was empty
              if CheckEmptyFinally and not FinallyHasContent then
              begin
                Violation.FileName := FileName;
                Violation.UnitName := UnitName;
                Violation.Line := FinallyLine + 1;
                Violation.Column := 0;
                Violation.Rule := 'EmptyFinally';
                Violation.Expected := 'Finally block should contain cleanup code';
                Violation.Actual := 'Empty finally block';
                Violation.Severity := 'Warning';
                Violation.Category := 'AntiPattern';
                ViolationList.Add( Violation );
              end;
              InFinally := False;
            end
            else if ( Token.Kind not in [ tkComment, tkDirective ] ) or
              ( ( Token.Kind = tkDirective ) and IsIncludeDirective( Token.Value ) ) then
              FinallyHasContent := True;
          end;

        end;
        // End anti-pattern detection
      end;

      if CheckAntiPatterns then
        CheckStatementAntiPatterns( FileName, UnitName, Source, Options, ViolationList );
      if CheckParameters or ( CheckAntiPatterns and Options.CheckLongParamLists ) then
        CheckParameterLists( FileName, UnitName, Source, Options, ViolationList );

      Result        := InFileOrder( ViolationList.ToArray );
    finally
      Lexer.Free;
    end;
  finally
    ViolationList.Free;
  end;

end;

end.
