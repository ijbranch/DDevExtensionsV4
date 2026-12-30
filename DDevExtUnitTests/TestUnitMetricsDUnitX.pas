{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>UnitMetrics.CalculateUnitMetrics</c> - the lines-of-code
/// and approximate cyclomatic-complexity figures shown by Build Statistics.  Drives the
/// calculator with small known sources and asserts the counts, including comment-line
/// exclusion and the branch-token / case-label complexity heuristic.
/// </summary>
/// <remarks>
/// Converted from the retired console harness <c>TestUnitMetrics.pas</c>.  The public
/// API takes a file name, so each source is written to a temporary <c>.pas</c> file
/// that is deleted again before the assertion runs.
/// </remarks>
unit TestUnitMetricsDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising the unit metrics calculator.</summary>
  [ TestFixture ]
  TTestUnitMetrics = class
  public
    /// <summary>
    /// Proves branch-free code scores the base complexity of 1, so the heuristic counts
    /// nothing that is not a branch (begin, end, assignment).
    /// </summary>
    [ Test ]
    procedure TestBaseComplexity;
    /// <summary>Proves if, while and for each add exactly one to the base complexity (1 + 3 = 4).</summary>
    [ Test ]
    procedure TestBranchComplexity;
    /// <summary>
    /// Proves each case label and each boolean <c>and</c> adds one, while the
    /// <c>case</c> keyword and the case's closing <c>end</c> add nothing (1 + if + and +
    /// two labels = 5).
    /// </summary>
    [ Test ]
    procedure TestCaseLabelComplexity;
    /// <summary>
    /// Proves the labels after a nested <c>case</c> still count: the inner <c>end</c> closes the inner statement only
    /// (1 + three outer labels + two inner ones = 6).
    /// </summary>
    [ Test ]
    procedure TestLabelsAfterANestedCase;
    /// <summary>Proves lines of code count only lines holding code tokens: a comment-only line is excluded.</summary>
    [ Test ]
    procedure TestLinesOfCodeExcludesComments;
    /// <summary>Proves repeat, except and or each add one ( 1 + 3 = 4 ).</summary>
    [ Test ]
    procedure TestRepeatExceptAndOr;
    /// <summary>Proves the lines of a block comment, in either form, blank lines and directives hold no code, while a line
    /// with code beside a comment does.</summary>
    [ Test ]
    procedure TestBlockCommentsAndBlankLinesAreNoCode;
    /// <summary>Proves a member called <c>End</c> inside a case statement does not close it: the labels after it still
    /// count ( 1 + two labels = 3 ).</summary>
    [ Test ]
    procedure TestMemberCalledEndInACase;
    /// <summary>Proves a file that is not there or is locked gives no lines and the base complexity, and raises nothing:
    /// it is measured while the IDE compiles.</summary>
    [ Test ]
    procedure TestFileThatCannotBeRead;
    /// <summary>Proves the cache answers for an unchanged file without reading it, reads it again once its date differs, and
    /// keeps nothing of a file it could not read, which would show as empty until it next changed.</summary>
    [ Test ]
    procedure TestCacheGoesByTheFileDate;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, UnitMetrics;

/// <summary>Writes ASource to a temporary .pas file, measures it and deletes the file.</summary>
/// <param name="ASource">Object Pascal source text to measure.</param>
/// <returns>The metrics CalculateUnitMetrics reports for ASource.</returns>
function MetricsOf( const ASource: string ): TUnitMetrics;
begin
  // A name of its own: two runs of the suite at once shared one file
  var sFileName     := TPath.Combine( TPath.GetTempPath, 'DDevExtMetrics' + TGUID.NewGuid.ToString + '.pas' );
  TFile.WriteAllText( sFileName, ASource, TEncoding.UTF8 );
  try
    Result          := CalculateUnitMetrics( sFileName );
  finally
    if TFile.Exists( sFileName ) then TFile.Delete( sFileName );
  end;
end;

{ TTestUnitMetrics }

procedure TTestUnitMetrics.TestBaseComplexity;
begin
  var rMetrics      := MetricsOf(
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  X := 1;'#13#10 +
    'end;'#13#10 );
  Assert.AreEqual<Integer>( 1, rMetrics.CyclomaticComplexity, 'no branches gives complexity 1' );
end;

procedure TTestUnitMetrics.TestBranchComplexity;
begin
  var rMetrics      := MetricsOf(
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  if A then B;'#13#10 +
    '  while C do D;'#13#10 +
    '  for I := 1 to 2 do E;'#13#10 +
    'end;'#13#10 );
  Assert.AreEqual<Integer>( 4, rMetrics.CyclomaticComplexity, 'if + while + for gives complexity 4' );
end;

procedure TTestUnitMetrics.TestCaseLabelComplexity;
begin
  var rMetrics      := MetricsOf(
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  if A and B then'#13#10 + // if +1, and +1
    '    case X of'#13#10 + // the case statement itself adds nothing
    '      1: Y;'#13#10 + // case label +1
    '      2: Z;'#13#10 + // case label +1
    '    end;'#13#10 +
    'end;'#13#10 );
  Assert.AreEqual<Integer>( 5, rMetrics.CyclomaticComplexity, 'if + and + two case labels gives complexity 5' );
end;

procedure TTestUnitMetrics.TestLabelsAfterANestedCase;
begin
  var rMetrics      := MetricsOf(
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  case A of'#13#10 +
    '    1: case B of'#13#10 +
    '         1: begin X; end;'#13#10 +
    '         2: Y;'#13#10 +
    '       end;'#13#10 +
    '    2: Z;'#13#10 +
    '    3: Q;'#13#10 +
    '  end;'#13#10 +
    'end;'#13#10 );
  Assert.AreEqual<Integer>( 6, rMetrics.CyclomaticComplexity, 'three outer and two inner labels give complexity 6' );
end;

procedure TTestUnitMetrics.TestLinesOfCodeExcludesComments;
begin
  var rMetrics      := MetricsOf(
    '// a comment line'#13#10 +
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  X := 1;'#13#10 +
    'end;'#13#10 );
  Assert.AreEqual<Integer>( 4, rMetrics.LinesOfCode, 'four code lines, the comment line excluded' );
end;

procedure TTestUnitMetrics.TestRepeatExceptAndOr;
begin
  var rMetrics      := MetricsOf(
    'procedure P;'#13#10 +
    'begin'#13#10 +
    '  try'#13#10 +
    '    repeat X; until A or B;'#13#10 +
    '  except'#13#10 +
    '  end;'#13#10 +
    'end;'#13#10 );
  Assert.AreEqual<Integer>( 4, rMetrics.CyclomaticComplexity, 'repeat, or and except' );
end;

procedure TTestUnitMetrics.TestBlockCommentsAndBlankLinesAreNoCode;
begin
  var rMetrics      := MetricsOf(
    '{ one'#13#10'  two }'#13#10 +
    ''#13#10 +
    '(* three'#13#10'   four *)'#13#10 +
    '{$R+}'#13#10 +
    'procedure P; { beside }'#13#10 +
    ''#13#10 +
    'begin end; // beside'#13#10 );
  Assert.AreEqual<Integer>( 2, rMetrics.LinesOfCode );
end;

procedure TTestUnitMetrics.TestMemberCalledEndInACase;
begin
  var rMetrics      := MetricsOf(
    'begin'#13#10 +
    '  case X of'#13#10 +
    '    1: R.End := 5;'#13#10 +
    '    2: Y;'#13#10 +
    '  end;'#13#10 +
    'end.'#13#10 );
  Assert.AreEqual<Integer>( 3, rMetrics.CyclomaticComplexity );
end;

procedure TTestUnitMetrics.TestFileThatCannotBeRead;
begin
  var sFileName     := TPath.Combine( TPath.GetTempPath, 'DDevExtMetrics' + TGUID.NewGuid.ToString + '.pas' );
  Assert.AreEqual<Integer>( 0, CalculateUnitMetrics( sFileName ).LinesOfCode, 'not there' );
  var oLock         := TFileStream.Create( sFileName, fmCreate or fmShareExclusive );
  try
    oLock.WriteBuffer( PAnsiChar( 'begin if A then B; end.' )^, 23 );
    var rMetrics    := CalculateUnitMetrics( sFileName );
    Assert.AreEqual<Integer>( 0, rMetrics.LinesOfCode, 'locked' );
    Assert.AreEqual<Integer>( 1, rMetrics.CyclomaticComplexity, 'locked' );
  finally
    oLock.Free;
    TFile.Delete( sFileName );
  end;
end;

procedure TTestUnitMetrics.TestCacheGoesByTheFileDate;
begin
  var sFileName     := TPath.Combine( TPath.GetTempPath, 'DDevExtMetrics' + TGUID.NewGuid.ToString + '.pas' );
  var dtFirst       := EncodeDate( 2026, 1, 2 );
  var oCache        := TUnitMetricsCache.Create;
  try
    TFile.WriteAllText( sFileName, 'begin end.' );
    TFile.SetLastWriteTime( sFileName, dtFirst );
    var oLock       := TFileStream.Create( sFileName, fmOpenRead or fmShareExclusive );
    try
      Assert.AreEqual<Integer>( 0, oCache.MetricsOf( sFileName ).LinesOfCode, 'locked' );
    finally
      oLock.Free;
    end;
    Assert.AreEqual<Integer>( 1, oCache.MetricsOf( sFileName ).LinesOfCode, 'the empty answer was kept' );

    TFile.WriteAllText( sFileName, 'begin'#13#10'end.' );
    TFile.SetLastWriteTime( sFileName, dtFirst );
    Assert.AreEqual<Integer>( 1, oCache.MetricsOf( AnsiUpperCase( sFileName ) ).LinesOfCode, 'read again at the same date' );
    TFile.SetLastWriteTime( sFileName, dtFirst + 1 );
    Assert.AreEqual<Integer>( 2, oCache.MetricsOf( sFileName ).LinesOfCode, 'a changed file' );
  finally
    oCache.Free;
    TFile.Delete( sFileName );
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestUnitMetrics );

end.

