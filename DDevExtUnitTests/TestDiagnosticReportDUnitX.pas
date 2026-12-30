{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>DiagnosticReport</c>: the report holds the facts, and no path or name that a public page must not show.
/// </summary>
unit TestDiagnosticReportDUnitX;

interface

uses
  DUnitX.TestFramework, DiagnosticReport;

type
  /// <summary>The report is pasted into a public page, so what it leaves out matters as much as what it says.</summary>
  [ TestFixture ]
  TTestDiagnosticReport = class
  private
    /// <summary>Facts with nothing special in them.</summary>
    /// <returns>The facts.</returns>
    function PlainFacts: TDiagnosticFacts;
  public
    /// <summary>Proves the versions and the kind of IDE are in the report: the problem form asks for each of them.</summary>
    [ Test ]
    procedure Report_HoldsTheVersions;
    /// <summary>Proves the 32-bit and the 64-bit IDE are told apart.</summary>
    /// <param name="AIs64Bit">Whether it is the 64-bit IDE.</param>
    /// <param name="AExpected">What the report calls it.</param>
    [ Test ]
    [ NamedTestCase( 'Win32', 'False,32-bit IDE' ) ]
    [ NamedTestCase( 'Win64', 'True,64-bit IDE' ) ]
    procedure Report_NamesTheIde( AIs64Bit: Boolean; const AExpected: string );
    /// <summary>Proves an empty list says so, so a reader knows that it was looked at.</summary>
    [ Test ]
    procedure EmptyLists_SayNone;
    /// <summary>Proves switched-off features are named and unknown names only counted: anything can stand in the
    /// variable.</summary>
    [ Test ]
    procedure DisabledFeatures_NamedAndCounted;
    /// <summary>Proves each message is there, and one of several lines stays together under its dash.</summary>
    [ Test ]
    procedure Notices_AllThere_LinesKeptTogether;
    /// <summary>Proves only the last lines of a long shutdown log are taken, in order: the newest close is the one asked
    /// about.</summary>
    [ Test ]
    procedure ShutdownLog_OnlyTheLastLines;
    /// <summary>Proves an unknown feature name goes when it is given as a private name: the start-up notice about unknown
    /// names names them, and its text is in the report.</summary>
    [ Test ]
    procedure UnknownFeatureName_GoneFromTheNotice;
    /// <summary>Proves a path is gone wherever it comes from: a message, the log or a plug-in's name.</summary>
    [ Test ]
    procedure Report_NoPathFromAnyPart;
    /// <summary>Proves each form of path is taken out whole, blanks and apostrophes in it included, and that a web address
    /// is left alone.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AExpected">What is left of it.</param>
    [ Test ]
    [ NamedTestCase( 'Drive', 'Cannot open C:\Work\Secret Client\Main.pas|Cannot open <path>', '|' ) ]
    [ NamedTestCase( 'ForwardSlashes', 'Cannot open d:/work/x.pas|Cannot open <path>', '|' ) ]
    [ NamedTestCase( 'Server', 'Cannot open \\server\share\x.pas|Cannot open <path>', '|' ) ]
    [ NamedTestCase( 'Apostrophe', 'In C:\Pat''s Files\x.pas|In <path>', '|' ) ]
    [ NamedTestCase( 'Quoted', 'File "C:\a b\x.pas" is read-only|File "<path>" is read-only', '|' ) ]
    [ NamedTestCase( 'ErrorAfterThePath', 'C:\W x\a.pas: Access violation ( EAccessViolation )|<path>: Access violation ( EAccessViolation )', '|' ) ]
    [ NamedTestCase( 'Relative', 'In ..\Secret Client\a.pas|In <path>', '|' ) ]
    [ NamedTestCase( 'RelativeNoDots', 'In Projects\Secret\a.pas|In <path>', '|' ) ]
    [ NamedTestCase( 'Variable', 'In %APPDATA%\Secret\a.xml|In <path>', '|' ) ]
    [ NamedTestCase( 'Device', 'In \Device\HarddiskVolume3\Secret|In <path>', '|' ) ]
    [ NamedTestCase( 'FileAddress', 'In file:///C:/Secret/a.pas|In <path>', '|' ) ]
    [ NamedTestCase( 'FileAddressServer', 'In file://srv01/Secret/a.pas|In <path>', '|' ) ]
    [ NamedTestCase( 'ServerForwardSlashes', 'In //srv01/Secret/a.pas|In <path>', '|' ) ]
    [ NamedTestCase( 'LetterBeforeTheDrive', 'PathC:\Secret\a.pas|<path>', '|' ) ]
    [ NamedTestCase( 'TwoPaths', 'C:\Secret\a;D:\Secret\b|<path>', '|' ) ]
    [ NamedTestCase( 'MailAddress', 'Sent to a.b@secret.example.com today|Sent to <address> today', '|' ) ]
    [ NamedTestCase( 'WebAddress', 'See https://github.com/x/y now|See https://github.com/x/y now', '|' ) ]
    procedure Paths_TakenOut( const AText, AExpected: string );
    /// <summary>Proves a path ends with its line, so the lines after it stay.</summary>
    [ Test ]
    procedure Path_EndsWithItsLine;
    /// <summary>Proves the user's name goes in any case, but not as a part of a longer word, with letters beyond ASCII too, and that an
    /// empty name takes nothing out.</summary>
    /// <param name="AName">The name.</param>
    /// <param name="AText">The text.</param>
    /// <param name="AExpected">What is left of it.</param>
    [ Test ]
    [ NamedTestCase( 'AnyCase', 'Pat|Locked by PAT now|Locked by <name> now', '|' ) ]
    [ NamedTestCase( 'OnlyAWord', 'Pat|Path of Patricia|Path of Patricia', '|' ) ]
    [ NamedTestCase( 'SpecialCharacters', 'p.x+1|by p.x+1, not pax+1|by <name>, not pax+1', '|' ) ]
    [ NamedTestCase( 'Umlaut', 'Jörg|by JÖRG at Jörgs|by <name> at Jörgs', '|' ) ]
    [ NamedTestCase( 'UnderscoreAndDigit', 'Pat|Pat_PC and Pat2|<name>_PC and <name>2', '|' ) ]
    [ NamedTestCase( 'NextLetterBeyondAscii', 'Jon|Jon at Jonö|<name> at Jonö', '|' ) ]
    [ NamedTestCase( 'Empty', '|nothing goes|nothing goes', '|' ) ]
    procedure Names_TakenOut( const AName, AText, AExpected: string );
  end;

implementation

uses
  System.SysUtils, FeatureSwitches;

function TTestDiagnosticReport.PlainFacts: TDiagnosticFacts;
begin
  Result            := Default( TDiagnosticFacts );
  Result.PluginVersion := '4.1.1.7';
  Result.IdeVersion := '37.0.60542.8024';
  Result.DesignIdeVersion := '37.0.60000.1';
  Result.WindowsVersion := 'Windows 11';
end;

procedure TTestDiagnosticReport.Report_HoldsTheVersions;
begin
  var sReport       := DiagnosticReportText( PlainFacts );
  Assert.Contains( sReport, 'DDevExtensions 4.1.1.7,' );
  Assert.Contains( sReport, 'Delphi: 37.0.60542.8024' + sLineBreak );
  Assert.Contains( sReport, 'designide: 37.0.60000.1' + sLineBreak );
  Assert.Contains( sReport, 'Windows: Windows 11' + sLineBreak );
end;

procedure TTestDiagnosticReport.Report_NamesTheIde( AIs64Bit: Boolean; const AExpected: string );
begin
  var rFacts        := PlainFacts;
  rFacts.Is64Bit    := AIs64Bit;
  Assert.Contains( DiagnosticReportText( rFacts ), AExpected );
end;

procedure TTestDiagnosticReport.EmptyLists_SayNone;
begin
  var sReport       := DiagnosticReportText( PlainFacts );
  Assert.Contains( sReport, 'Features switched off: none' + sLineBreak );
  Assert.Contains( sReport, 'Other plug-ins: none' + sLineBreak );
  Assert.Contains( sReport, 'Messages since the start: none' + sLineBreak );
  Assert.Contains( sReport, 'Last lines of the shutdown log: none' + sLineBreak );
end;

procedure TTestDiagnosticReport.DisabledFeatures_NamedAndCounted;
begin
  var rFacts        := PlainFacts;
  rFacts.DisabledFeatures := [ 'Console', 'Keybindings' ];
  rFacts.UnknownFeatureCount := 2;
  Assert.Contains( DiagnosticReportText( rFacts ), 'Features switched off: Console, Keybindings ( and 2 unknown )' + sLineBreak );
end;

procedure TTestDiagnosticReport.Notices_AllThere_LinesKeptTogether;
begin
  var rFacts        := PlainFacts;
  rFacts.Notices    := [ 'one' + sLineBreak + sLineBreak + 'more', 'two' ];
  Assert.Contains( DiagnosticReportText( rFacts ),
    'Messages since the start:' + sLineBreak + '- one' + sLineBreak + '  more' + sLineBreak + '- two' + sLineBreak );
end;

procedure TTestDiagnosticReport.ShutdownLog_OnlyTheLastLines;
begin
  var rFacts        := PlainFacts;
  for var iLine := 1 to cShutdownLogLines + 1 do
    rFacts.ShutdownLog := rFacts.ShutdownLog + Format( 'line%.2d', [ iLine ] ) + #13#10;
  var sReport       := DiagnosticReportText( rFacts );
  Assert.DoesNotContain( sReport, 'line01' );
  Assert.Contains( sReport, 'shutdown log:' + sLineBreak + '- line02' + sLineBreak + '- line03' );
  Assert.Contains( sReport, Format( '- line%.2d', [ cShutdownLogLines + 1 ] ) + sLineBreak );
end;

procedure TTestDiagnosticReport.UnknownFeatureName_GoneFromTheNotice;
begin
  var rFacts        := PlainFacts;
  rFacts.UnknownFeatureCount := 1;
  rFacts.PrivateNames := [ 'AcmeSecret' ];
  rFacts.Notices    := [ UnknownNamesText( rFacts.PrivateNames ) ];
  var sReport       := DiagnosticReportText( rFacts );
  Assert.DoesNotContain( sReport, 'AcmeSecret' );
  Assert.Contains( sReport, '<name>' );
end;

procedure TTestDiagnosticReport.Report_NoPathFromAnyPart;
begin
  var rFacts        := PlainFacts;
  rFacts.Notices    := [ 'Cannot save C:\Secret\a.xml' ];
  rFacts.ShutdownLog := 'step x threw y: D:\Secret\b.pas';
  rFacts.OtherPlugins := [ 'E:\Secret\c.dll' ];
  rFacts.PrivateNames := [ 'Pat' ];
  var sReport       := DiagnosticReportText( rFacts );
  Assert.DoesNotContain( sReport, 'Secret' );
  Assert.Contains( sReport, '- Cannot save <path>' + sLineBreak );
  Assert.Contains( sReport, '- step x threw y: <path>' + sLineBreak );
  Assert.Contains( sReport, '- <path>' + sLineBreak );
end;

procedure TTestDiagnosticReport.Paths_TakenOut( const AText, AExpected: string );
begin
  Assert.AreEqual( AExpected, WithoutPrivateText( AText, nil ), False );
end;

procedure TTestDiagnosticReport.Path_EndsWithItsLine;
begin
  Assert.AreEqual( 'at <path>' + sLineBreak + 'next', WithoutPrivateText( 'at C:\x\y.pas' + sLineBreak + 'next', nil ), False );
end;

procedure TTestDiagnosticReport.Names_TakenOut( const AName, AText, AExpected: string );
begin
  Assert.AreEqual( AExpected, WithoutPrivateText( AText, [ AName ] ), False );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDiagnosticReport );

end.
