{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit UnitMetrics;

/// <summary>
/// Calculates basic source-code metrics for a single Delphi unit. The metrics are used by
/// the Build Statistics dialog to summarise lines of code and cyclomatic complexity per
/// unit after a successful compile.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Generics.Collections;

type
  /// <summary>
  /// Aggregated metrics for a single Delphi unit.
  /// </summary>
  TUnitMetrics = record
    /// <summary>Number of source lines that contain non-comment, non-directive tokens.</summary>
    LinesOfCode: Integer;
    /// <summary>Cyclomatic complexity ( base 1 plus one per control-flow branch ).</summary>
    CyclomaticComplexity: Integer;
  end;

  /// <summary>The metrics of the units measured so far, each good until its file's date changes: reading a few hundred
  /// units takes a quarter of a second and more.  For one thread only.</summary>
  TUnitMetricsCache = class( TObject )
  private
    /// <summary>The metrics and the file date they were taken at, by lower-case full path.</summary>
    FEntries: TDictionary<string, TPair<TDateTime, TUnitMetrics>>;
  public
    /// <summary>Creates an empty cache.</summary>
    constructor Create;
    /// <summary>Frees the cache.</summary>
    destructor Destroy; override;
    /// <summary>The metrics of a unit, measured only when its file is new here or has another date.</summary>
    /// <param name="AFileName">Full path of the unit.</param>
    /// <returns>The metrics, as <see cref="CalculateUnitMetrics"/> gives them.</returns>
    function MetricsOf( const AFileName: string ): TUnitMetrics;
  end;

/// <summary>
/// Computes lines of code and cyclomatic complexity for the supplied Delphi unit by
/// running the file through TDelphiLexer and counting branching tokens.
/// </summary>
/// <param name="FileName">Absolute path to the .pas file to analyse.</param>
/// <returns>Populated TUnitMetrics; returns zero values when the file cannot be loaded.</returns>
function CalculateUnitMetrics( const FileName: string ): TUnitMetrics;

implementation

uses
  System.SysUtils, System.Classes, DelphiLexer;

{ TUnitMetricsCache }

constructor TUnitMetricsCache.Create;
begin
  inherited Create;
  FEntries          := TDictionary<string, TPair<TDateTime, TUnitMetrics>>.Create;
end;

destructor TUnitMetricsCache.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

function TUnitMetricsCache.MetricsOf( const AFileName: string ): TUnitMetrics;
begin
  var dtWritten     : TDateTime;
  if not FileAge( AFileName, dtWritten ) then
    dtWritten       := 0;
  var rEntry        : TPair<TDateTime, TUnitMetrics>;
  var sKey          := AnsiLowerCase( AFileName );
  if FEntries.TryGetValue( sKey, rEntry ) and ( rEntry.Key = dtWritten ) and ( dtWritten <> 0 ) then
    Exit( rEntry.Value );
  Result            := CalculateUnitMetrics( AFileName );
  // Not kept when nothing was read: a file locked for the moment measures as empty, and would show as empty until
  // it next changed
  if Result.LinesOfCode > 0 then
    FEntries.AddOrSetValue( sKey, TPair<TDateTime, TUnitMetrics>.Create( dtWritten, Result ) );
end;

// NOTE: this is an APPROXIMATE metric, not an exact cyclomatic-complexity figure.
// Complexity is incremented on every 'and'/'or' token (which includes boolean
// operators in declarations and set/bitwise expressions, not only decision
// points), and the case-label heuristic does not distinguish a 'case' statement
// from a 'case'-variant record type declaration. Treat the numbers as a relative
// indicator for ranking units, not an authoritative measurement.
function CalculateUnitMetrics( const FileName: string ): TUnitMetrics;
var
  Lexer             : TDelphiLexer;
  Token             : TToken;
  Content           : UTF8String;
  CodeLines         : array of Boolean;
  I                 : Integer;
  CaseDepths        : TArray<Integer>; // open blocks in each case statement around the token, the innermost last
begin
  Result.LinesOfCode := 0;
  Result.CyclomaticComplexity := 1; // Base complexity

  if not FileExists( FileName ) then
    Exit;

  try
    Content         := LoadTextFileToUtf8String( FileName );
  except
    // Missing, locked or not decodable: counted as an empty unit
    on EStreamError do Exit;
    on EInOutError do Exit;
    on EOSError do Exit;
    on EEncodingError do Exit;
  end;

  if Content = '' then
    Exit;

  Lexer             := TDelphiLexer.Create( FileName, Content );
  try
    // Which lines hold code, and the complexity
    while Lexer.NextToken( Token ) do
    begin
      // Skip comments and directives for LOC
      if Token.Kind not in [ tkComment, tkDirective ] then
      begin
        // Ensure array is large enough
        if Token.Line >= Length( CodeLines ) then
          SetLength( CodeLines, Token.Line + 100 );

        CodeLines[ Token.Line ] := True;
      end;

      // Calculate cyclomatic complexity
      case Token.Kind of
        tkI_if:
          Inc( Result.CyclomaticComplexity );

        tkI_while:
          Inc( Result.CyclomaticComplexity );

        tkI_for:
          Inc( Result.CyclomaticComplexity );

        tkI_repeat:
          Inc( Result.CyclomaticComplexity );

        tkI_except:
          Inc( Result.CyclomaticComplexity );

        tkI_and:
          Inc( Result.CyclomaticComplexity );

        tkI_or:
          Inc( Result.CyclomaticComplexity );

        tkI_case:
          CaseDepths := CaseDepths + [ 1 ];

        tkI_end:
          if CaseDepths <> nil then
          begin
            Dec( CaseDepths[ High( CaseDepths ) ] );
            if CaseDepths[ High( CaseDepths ) ] = 0 then
              SetLength( CaseDepths, High( CaseDepths ) );
          end;

        tkI_begin, tkI_try:
          if CaseDepths <> nil then
            Inc( CaseDepths[ High( CaseDepths ) ] );

        tkColon:
          // Count case labels (colon after case value, not in declarations)
          if ( CaseDepths <> nil ) and ( CaseDepths[ High( CaseDepths ) ] = 1 ) then
            Inc( Result.CyclomaticComplexity );
      // No other token adds a branch
      end;
    end;

    // Count lines with code
    for I := 0 to Length( CodeLines ) - 1 do
    begin
      if CodeLines[ I ] then
        Inc( Result.LinesOfCode );
    end;

  finally
    Lexer.Free;
  end;
end;

end.

