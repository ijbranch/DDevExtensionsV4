{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit DiagnosticReport;

/// <summary>
/// The text of the diagnostic report a user adds to a problem report.  Everybody can read that, so paths and the names of
/// the user and the computer are taken out.  RTL only, so it can be tested; <c>DiagnosticCommand</c> collects the facts.
/// </summary>

interface

type
  /// <summary>What the report is made of.</summary>
  TDiagnosticFacts = record
    /// <summary>The plug-in's version, all four numbers.</summary>
    PluginVersion: string;
    /// <summary>True in the 64-bit IDE.</summary>
    Is64Bit: Boolean;
    /// <summary>The file version of the running IDE.</summary>
    IdeVersion: string;
    /// <summary>The file version of the IDE package with ToolsAPI in it: an update can leave it behind the IDE's own.</summary>
    DesignIdeVersion: string;
    /// <summary>The Windows version.</summary>
    WindowsVersion: string;
    /// <summary>The features switched off in <c>DDevExtensions.DisabledFeatures</c>.</summary>
    DisabledFeatures: TArray<string>;
    /// <summary>How many names in that variable are no feature.  Not the names: anything can stand there.</summary>
    UnknownFeatureCount: Integer;
    /// <summary>The other plug-ins registered with this IDE.</summary>
    OtherPlugins: TArray<string>;
    /// <summary>What DDevExtensions has told the user since the IDE started, oldest first.</summary>
    Notices: TArray<string>;
    /// <summary>The text of the shutdown log; empty when there is none.</summary>
    ShutdownLog: string;
    /// <summary>Names to take out: the user's, the computer's, and whatever else is not for the public.</summary>
    PrivateNames: TArray<string>;
  end;

const
  /// <summary>How many of the shutdown log's last lines the report shows.</summary>
  cShutdownLogLines = 10;

/// <summary>Takes out of a text what a public report must not show: paths, e-mail addresses and the given names.  A path,
/// relative ones included, goes up to the next character no path can hold, such as a colon or a quote, or the end of its
/// line: rather too much than a part of it.  A folder with a blank in its name at the very start of a relative path keeps
/// the word before the blank.</summary>
/// <param name="AText">The text.</param>
/// <param name="APrivateNames">Names to take out in any case, unless a letter stands directly before or after; an empty one
/// is passed over.</param>
/// <returns>The text with <c>&lt;path&gt;</c>, <c>&lt;address&gt;</c> and <c>&lt;name&gt;</c> in their place.</returns>
function WithoutPrivateText( const AText: string; const APrivateNames: TArray<string> ): string;

/// <summary>Writes the report.</summary>
/// <param name="AFacts">What is known.</param>
/// <returns>The report, plain text that also reads well as Markdown.</returns>
function DiagnosticReportText( const AFacts: TDiagnosticFacts ): string;

implementation

uses
  System.SysUtils, System.RegularExpressions;

function WithoutPrivateText( const AText: string; const APrivateNames: TArray<string> ): string;
begin
  // A file address, a drive or a server with forward slashes ( not "https://" ), or any word with a backslash in it.  The
  // colon ends a path, so the error after "C:\x.pas: " stays
  Result            := TRegEx.Replace( AText,
    '(?:file:/+(?:[a-z]:)?|(?<![a-z])[a-z]:/|(?<![:\w])//|[^\s"]*\\)[^":<>|*?\r\n]*', '<path>', [ roIgnoreCase ] );
  Result            := TRegEx.Replace( Result, '[\w.+-]+@[\w-]+(?:\.[\w-]+)*', '<address>', [ roIgnoreCase ] );
  for var sName in APrivateNames do
    if sName.Trim <> '' then // \p{L} is a letter of any language; a digit or an underscore beside the name does not keep it
      Result        := TRegEx.Replace( Result, '(?<!\p{L})' + TRegEx.Escape( sName.Trim ) + '(?!\p{L})', '<name>', [ roIgnoreCase ] );
end;

/// <summary>The last lines of a text that are not empty.</summary>
/// <param name="AText">The text.</param>
/// <param name="ACount">The most lines to give.</param>
/// <returns>The lines, in their order.</returns>
function LastLines( const AText: string; ACount: Integer ): TArray<string>;
begin
  Result            := AText.Split( [ #13#10, #10, #13 ], TStringSplitOptions.ExcludeEmpty );
  if Length( Result ) > ACount then
    Result          := Copy( Result, Length( Result ) - ACount, ACount );
end;

/// <summary>Writes a list under its heading, one line for each entry.</summary>
/// <param name="AHeading">The heading.</param>
/// <param name="AEntries">The entries; one of several lines is indented.</param>
/// <returns>The lines, or the heading with <c>none</c>.</returns>
function ListText( const AHeading: string; const AEntries: TArray<string> ): string;
begin
  if Length( AEntries ) = 0 then
    Exit( AHeading + ': none' + sLineBreak );
  Result            := AHeading + ':' + sLineBreak;
  for var sEntry in AEntries do
    Result          := Result + '- ' + string.Join( sLineBreak + '  ', LastLines( sEntry, MaxInt ) ) + sLineBreak;
end;

function DiagnosticReportText( const AFacts: TDiagnosticFacts ): string;
const
  cBits             : array[ Boolean ] of string = ( '32-bit', '64-bit' );
begin
  Result            := 'DDevExtensions ' + AFacts.PluginVersion + ', ' + cBits[ AFacts.Is64Bit ] + ' IDE' + sLineBreak +
    'Delphi: ' + AFacts.IdeVersion + sLineBreak +
    'designide: ' + AFacts.DesignIdeVersion + sLineBreak +
    'Windows: ' + AFacts.WindowsVersion + sLineBreak +
    'Features switched off: ';
  if Length( AFacts.DisabledFeatures ) = 0 then
    Result          := Result + 'none'
  else
    Result          := Result + string.Join( ', ', AFacts.DisabledFeatures );
  if AFacts.UnknownFeatureCount > 0 then
    Result          := Result + Format( ' ( and %d unknown )', [ AFacts.UnknownFeatureCount ] );
  Result            := Result + sLineBreak + ListText( 'Other plug-ins', AFacts.OtherPlugins ) +
    ListText( 'Messages since the start', AFacts.Notices ) +
    ListText( 'Last lines of the shutdown log', LastLines( AFacts.ShutdownLog, cShutdownLogLines ) );
  // Last, over all of it: whatever a part holds, nothing gets past
  Result            := WithoutPrivateText( Result, AFacts.PrivateNames );
end;

end.
