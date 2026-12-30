{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>DelphiDesignerParser</c>'s <c>ParseUsesOnly</c>, which the File Selector's
/// "Use Unit" relies on before it inserts a uses entry into the editor buffer.  A parse that stops
/// early leaves the uses lists partial; Use Unit then cannot tell a unit is already used.
/// </summary>
unit TestDelphiDesignerParserDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture for the designer parser's uses-clause parse.</summary>
  [ TestFixture ]
  TTestDelphiDesignerParser = class
  public
    /// <summary>
    /// Proves a unit using <c>{$IF ...}</c> closed by <c>{$ENDIF}</c> - inside the interface uses
    /// clause and again before <c>implementation</c> - parses both uses clauses completely and
    /// reports no parse error.  The preprocessor used to raise "$IFEND expected", which the parser
    /// swallowed, leaving the lists partial.
    /// </summary>
    [ Test ]
    procedure TestIfEndifDoesNotTruncateUses;
    /// <summary>
    /// Proves a genuine preprocessor error (an <c>{$ENDIF}</c> with no open block) is reported
    /// through <c>ParseError</c> instead of passing silently as a short parse.  Under the leak-checked runner it also
    /// proves the directive token the preprocessor raised on is freed: it used to leak with its strings ( 186 bytes ).
    /// </summary>
    [ Test ]
    procedure TestPreprocessorErrorSetsParseError;
    /// <summary>
    /// Proves an include file that exists but cannot be opened (held exclusively by another handle)
    /// is reported through <c>ParseError</c> instead of raising out of <c>ParseUsesOnly</c>.
    /// </summary>
    [ Test ]
    procedure TestLockedIncludeSetsParseError;
    /// <summary>
    /// Proves a package with no <c>requires</c> clause, and one with <c>requires</c> but no <c>contains</c>,
    /// parse to the end instead of hanging: the searches for those clauses looped for ever at end of input,
    /// which hung the IDE when the File Selector parsed such a buffer.
    /// </summary>
    [ Test ]
    procedure TestPackageWithoutRequiresOrContainsDoesNotHang;
    /// <summary>
    /// Proves a package with a <c>contains</c> clause and no <c>requires</c> clause still has its contained units
    /// read: the search for <c>requires</c> must not run past <c>contains</c> to the end of the input.
    /// </summary>
    [ Test ]
    procedure TestPackageWithoutRequiresKeepsContains;
    /// <summary>
    /// Proves an include named by an absolute path is loaded ( its uses clause is parsed ) and that <c>{$I+}</c> /
    /// <c>{$I-}</c>, the I/O-checking switch, is not recorded as an include file ( review 2026-12-10, parser Low #5 ).
    /// </summary>
    [ Test ]
    procedure TestAbsoluteIncludeLoadsAndSwitchIsNoInclude;
    /// <summary>Proves a unit heading with a hint directive does not hide the interface uses clause: the File Selector then
    /// added units that were already used.</summary>
    [ Test ]
    procedure TestUnitHeadingWithHintKeepsInterfaceUses;
    /// <summary>Proves {$IF RTLVersion} selects the branch Delphi 13 compiles: it was judged False, so the old unit names
    /// were taken for the units in use.</summary>
    [ Test ]
    procedure TestRTLVersionIsKnown;
    /// <summary>The "." that ends an excluded prefix belongs to the name written after it, not to the next excluded unit, which
    /// was recorded as <c>LCL.LazUtils</c> and could be added a second time.</summary>
    [ Test ]
    procedure TestExcludedPrefixDoesNotReachTheNextUnit;
    /// <summary>Proves an include file is read through <c>OnReadInclude</c> when one is set: a <c>.inc</c> changed in the editor
    /// and not saved yet decides the uses clause as the user sees it.  The reader is asked for full paths, in search order,
    /// and its "no such file" is a missing include.</summary>
    [ Test ]
    procedure TestIncludeComesFromTheReader;
    /// <summary>Proves a reader that cannot open the file ( <c>EInOutError</c> ) or decode it sets <c>ParseError</c>, as a
    /// locked file on disk does, and does not raise into the File Selector.</summary>
    [ Test ]
    procedure TestFailingIncludeReaderSetsParseError;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, DelphiDesignerParser;

const
  CRLF              = #13#10;

  { TTestDelphiDesignerParser }

procedure TTestDelphiDesignerParser.TestIfEndifDoesNotTruncateUses;
begin
  var sSource       :=
    'unit Sample;' + CRLF +
    'interface' + CRLF +
    'uses' + CRLF +
    '  System.SysUtils,' + CRLF +
    '  {$IF CompilerVersion >= 20}' + CRLF +
    '  System.Classes,' + CRLF +
    '  {$ENDIF}' + CRLF +
    '  System.Types;' + CRLF +
    '{$IF Defined( MSWINDOWS )}' + CRLF +
    'const X = 1;' + CRLF +
    '{$ENDIF}' + CRLF +
    'implementation' + CRLF +
    'uses System.Math;' + CRLF +
    'end.';

  var oParser       := TDesignerParser.Create( 'C:\p\Sample.pas', UTF8String( sSource ) );
  try
    oParser.ParseUsesOnly;
    Assert.IsFalse( oParser.ParseError, 'no parse error' );
    Assert.AreEqual<Integer>( 3, oParser.InterfaceUses.Count, 'all three interface uses entries' );
    Assert.AreEqual<Integer>( 1, oParser.ImplUses.Count, 'the implementation uses entry' );
    Assert.IsNotNull( oParser.ImplUses.FindUses( 'System.Math' ), 'System.Math is in the implementation uses' );
  finally
    oParser.Free;
  end;
end;

procedure TTestDelphiDesignerParser.TestPreprocessorErrorSetsParseError;
begin
  var sSource       :=
    'unit Broken;' + CRLF +
    'interface' + CRLF +
    'uses System.SysUtils;' + CRLF +
    '{$ENDIF}' + CRLF +
    'implementation' + CRLF +
    'end.';

  var oParser       := TDesignerParser.Create( 'C:\p\Broken.pas', UTF8String( sSource ) );
  try
    oParser.ParseUsesOnly;
    Assert.IsTrue( oParser.ParseError, 'the stray $ENDIF is reported as a parse error' );
  finally
    oParser.Free;
  end;
end;

procedure TTestDelphiDesignerParser.TestLockedIncludeSetsParseError;
begin
  var sDir          := IncludeTrailingPathDelimiter( TPath.GetTempPath ) + 'DDevExtParserTest' + IntToStr( GetCurrentProcessId );
  ForceDirectories( sDir );
  try
    TFile.WriteAllText( sDir + '\Locked.inc', '{ nothing }' );

    var sSource     :=
      'unit Sample;' + CRLF +
      'interface' + CRLF +
      '{$I Locked.inc}' + CRLF +
      'uses System.SysUtils;' + CRLF +
      'implementation' + CRLF +
      'end.';

    var oLock       := TFileStream.Create( sDir + '\Locked.inc', fmOpenRead or fmShareExclusive );
    try
      var oParser   := TDesignerParser.Create( sDir + '\Sample.pas', UTF8String( sSource ) );
      try
        oParser.ParseUsesOnly; // an EFOpenError escaping here errors the test
        Assert.IsTrue( oParser.ParseError, 'the unreadable include is reported as a parse error' );
      finally
        oParser.Free;
      end;
    finally
      oLock.Free;
    end;
  finally
    TDirectory.Delete( sDir, True );
  end;
end;

/// <summary>Parses the source's uses clauses on a worker thread and reports whether the parse ended within five seconds.</summary>
/// <param name="ASource">The package source to parse.</param>
/// <returns>True when the parse finished; False when it was still running ( the thread and parser are then left alive ).</returns>
function ParsesWithinTimeLimit( const ASource: string ): Boolean;
begin
  var oParser       := TDesignerParser.Create( 'C:\p\P.pas', UTF8String( ASource ) );
  var oThread       := TThread.CreateAnonymousThread(
    procedure
    begin
      oParser.ParseUsesOnly;
    end );
  oThread.FreeOnTerminate := False;
  oThread.Start;
  Result            := WaitForSingleObject( oThread.Handle, 5000 ) = WAIT_OBJECT_0;
  if Result then
  begin
    oThread.Free;
    oParser.Free;
  end;
end;

procedure TTestDelphiDesignerParser.TestPackageWithoutRequiresOrContainsDoesNotHang;
begin
  Assert.IsTrue( ParsesWithinTimeLimit( 'package P;' + CRLF + 'end.' ), 'a package with no requires clause' );
  Assert.IsTrue( ParsesWithinTimeLimit( 'package P;' + CRLF + 'requires rtl;' + CRLF + 'end.' ),
    'a package with requires but no contains clause' );
end;

procedure TTestDelphiDesignerParser.TestPackageWithoutRequiresKeepsContains;
begin
  var oParser       := TDesignerParser.Create( 'C:\p\P.pas',
    UTF8String( 'package P;' + CRLF + 'contains' + CRLF + '  UnitA in ''UnitA.pas'';' + CRLF + 'end.' ) );
  try
    oParser.ParseUsesOnly;
    Assert.AreEqual<Integer>( 1, oParser.Contains.Count, 'the one contained unit is read' );
    Assert.AreEqual<Integer>( 0, oParser.Requires.Count, 'there is no requires clause' );
  finally
    oParser.Free;
  end;
end;

procedure TTestDelphiDesignerParser.TestAbsoluteIncludeLoadsAndSwitchIsNoInclude;
begin
  var sDir          := IncludeTrailingPathDelimiter( TPath.GetTempPath ) + 'DDevExtAbsInclude' + IntToStr( GetCurrentProcessId );
  ForceDirectories( sDir + '\unit' );
  try
    TFile.WriteAllText( sDir + '\Uses.inc', 'uses System.Classes;' );
    var sSource     :=
      'unit Sample;' + CRLF +
      'interface' + CRLF +
      '{$I+}' + CRLF +
      '{$I ''' + sDir + '\Uses.inc''}' + CRLF + // quoted: a temp path may hold a space
      '{$I-}' + CRLF +
      '{$I-,R-}' + CRLF +
      'implementation' + CRLF +
      'end.';
    var oParser     := TDesignerParser.Create( sDir + '\unit\Sample.pas', UTF8String( sSource ) );
    try
      oParser.ParseUsesOnly;
      Assert.AreEqual( 1, oParser.IncludeFileCount, 'only the real include is recorded' );
      Assert.AreEqual( 1, oParser.InterfaceUses.Count, 'the absolute include''s uses clause was parsed' );
    finally
      oParser.Free;
    end;

    oParser         := TDesignerParser.Create( sDir + '\Uses.pas',
      UTF8String( 'unit Uses;' + CRLF + 'interface' + CRLF + '{$I *.inc}' + CRLF + 'implementation' + CRLF + 'end.' ) );
    try
      oParser.ParseUsesOnly;
      Assert.AreEqual( 1, oParser.InterfaceUses.Count, '{$I *.inc} is the file named after the unit' );
    finally
      oParser.Free;
    end;
  finally
    TDirectory.Delete( sDir, True );
  end;
end;

procedure TTestDelphiDesignerParser.TestUnitHeadingWithHintKeepsInterfaceUses;
begin
  for var sHint in TArray<string>.Create( 'platform', 'deprecated ''use Bar''', 'library' ) do
  begin
    var oParser     := TDesignerParser.Create( 'C:\p\Sample.pas',
      UTF8String( 'unit Sample ' + sHint + ';' + CRLF + 'interface' + CRLF + 'uses Foo;' + CRLF + 'implementation' + CRLF + 'end.' ) );
    try
      oParser.ParseUsesOnly;
      Assert.AreEqual( 'Sample', oParser.ModuleName, sHint );
      Assert.AreEqual( 1, oParser.InterfaceUses.Count, sHint );
    finally
      oParser.Free;
    end;
  end;
end;

procedure TTestDelphiDesignerParser.TestRTLVersionIsKnown;
begin
  var oParser       := TDesignerParser.Create( 'C:\p\Sample.pas', UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF +
    'uses {$IF RTLVersion >= 23} System.SysUtils, System.Classes {$ELSE} SysUtils, Classes {$IFEND};' + CRLF + 'implementation' + CRLF + 'end.' ) );
  try
    oParser.ParseUsesOnly;
    Assert.AreEqual( 2, oParser.InterfaceUses.Count );
    Assert.IsNotNull( oParser.InterfaceUses.FindUses( 'System.Classes' ) );
  finally
    oParser.Free;
  end;
end;

procedure TTestDelphiDesignerParser.TestExcludedPrefixDoesNotReachTheNextUnit;
begin
  for var sUses in [ '{$IFDEF FPC}LCL.{$ENDIF}Forms, {$IFDEF FPC}LazUtils,{$ENDIF} A', '{$IFDEF FPC}Foo,{$ENDIF} A{$IFDEF FPC}.LazUtils{$ENDIF}' ] do
  begin
    var oParser     := TDesignerParser.Create( 'C:\p\Sample.pas',
      UTF8String( 'unit Sample;' + CRLF + 'interface' + CRLF + 'uses {$IFDEF FPC}Old.Utils,{$ENDIF} ' + sUses + ';' + CRLF +
        'implementation' + CRLF + 'end.' ) );
    try
      oParser.ParseUsesOnly;
      Assert.IsTrue( oParser.InterfaceUses.IsInactive( 'LazUtils' ), sUses );
      Assert.IsTrue( oParser.InterfaceUses.IsInactive( 'Old.Utils' ), 'a whole dotted name is still one: ' + sUses );
    finally
      oParser.Free;
    end;
  end;
end;

procedure TTestDelphiDesignerParser.TestIncludeComesFromTheReader;
begin
  var sAsked        := '';
  var oParser       := TDesignerParser.Create( 'C:\p\Sample.pas', UTF8String( 'unit Sample;' + CRLF + '{$I defs.inc}' + CRLF +
    'interface' + CRLF + 'uses A{$IFDEF UNSAVED}, B{$ENDIF}{$I gone.inc};' + CRLF + 'implementation' + CRLF + 'end.' ) );
  try
    oParser.IncludeDirs.Add( 'C:\inc' );
    oParser.OnReadInclude :=
      function( const AFileName: string; out ASource: UTF8String ): Boolean
      begin
        sAsked      := sAsked + AFileName + ';';
        Result      := SameText( AFileName, 'C:\inc\defs.inc' );
        if Result then
          ASource   := '{$DEFINE UNSAVED}';
      end;
    oParser.ParseUsesOnly;
    Assert.AreEqual( 2, oParser.InterfaceUses.Count, 'units in the clause' );
    Assert.AreEqual( 'gone.inc', oParser.InterfaceUses.MissingInclude, 'missing' );
    Assert.AreEqual( 'C:\p\defs.inc;C:\inc\defs.inc;C:\p\gone.inc;C:\inc\gone.inc;', sAsked, 'asked for' );
  finally
    oParser.Free;
  end;
end;

procedure TTestDelphiDesignerParser.TestFailingIncludeReaderSetsParseError;
begin
  for var oError in TArray<ExceptClass>.Create( EInOutError, EEncodingError ) do
  begin
    var oParser     := TDesignerParser.Create( 'C:\p\Sample.pas', UTF8String( 'unit Sample;' + CRLF + '{$I defs.inc}' + CRLF +
      'interface' + CRLF + 'implementation' + CRLF + 'end.' ) );
    try
      oParser.OnReadInclude :=
        function( const AFileName: string; out ASource: UTF8String ): Boolean
        begin
          raise oError.Create( 'no access' );
        end;
      oParser.ParseUsesOnly;
      Assert.IsTrue( oParser.ParseError, oError.ClassName );
    finally
      oParser.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestDelphiDesignerParser );

end.

