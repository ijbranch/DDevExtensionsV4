{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestCsvFormatDUnitX;

/// <summary>
/// DUnitX coverage of <c>CsvFormat</c>, the rules every exported or copied list follows.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests of the CSV and tab-separated row rules and of the saved file.</summary>
  [ TestFixture ]
  TTestCsvFormat = class
  public
    /// <summary>
    /// Proves a comma, a double quote or a line break in a value cannot end its CSV field early: the field is quoted
    /// and a quote inside it is doubled ( RFC 4180 ).
    /// </summary>
    [ Test ]
    procedure TestCsvRowQuotesEveryField;
    /// <summary>
    /// Proves a value a spreadsheet would run as a formula ( a layer named +Core, a bullet, an expression ) is made
    /// text with an apostrophe, inside the quotes: without it the cell shows an error, or runs what the text says.
    /// </summary>
    [ Test ]
    procedure TestFormulaBecomesText;
    /// <summary>
    /// Proves the formula rule leaves ordinary values alone: a negative or otherwise signed number, the lone dash the
    /// lists show for "no line", and a sign that is not the first character.
    /// </summary>
    [ Test ]
    procedure TestNumbersAndPlainTextStayAsTheyAre;
    /// <summary>
    /// Proves a row for the clipboard stays one row with its number of columns when a value holds a tab or any kind of
    /// line break, such as the text of a block comment.
    /// </summary>
    [ Test ]
    procedure TestTsvRowStaysOneRow;
    /// <summary>
    /// Proves the file is UTF-8 with a BOM, so a name outside the ANSI code page is neither lost nor misread by Excel.
    /// </summary>
    [ Test ]
    procedure TestSavedFileIsUtf8WithBom;
    /// <summary>
    /// Proves a file that cannot be written raises EFCreateError, the class the export catches to tell the user.
    /// </summary>
    [ Test ]
    procedure TestUnwritableFileRaises;
    /// <summary>
    /// Proves an export that cannot be finished leaves the file that was there, and no temporary file: it was written over
    /// in place, so a full disk left half an export where a whole one had been.
    /// </summary>
    [ Test ]
    procedure TestFailedExportKeepsTheOldFile;
    /// <summary>
    /// Proves a file another program has open raises EFCreateError too, the class every export catches.
    /// </summary>
    [ Test ]
    procedure TestLockedFileRaisesTheSameClass;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, CsvFormat;

/// <summary>The bytes as hexadecimal digits.</summary>
/// <param name="Bytes">The bytes.</param>
/// <returns>Two digits per byte.</returns>
function HexOf( const Bytes: TBytes ): string;
begin
  Result            := '';
  for var iByte in Bytes do
    Result          := Result + IntToHex( iByte, 2 );
end;

procedure TTestCsvFormat.TestCsvRowQuotesEveryField;
begin
  Assert.AreEqual( '"a","b ""c"", d","","e'#13#10'f"', CsvRow( [ 'a', 'b "c", d', '', 'e'#13#10'f' ] ) );
end;

procedure TTestCsvFormat.TestFormulaBecomesText;
begin
  for var sValue in TArray<string>.Create( '+Core', '=1+1', '@Addr', '-Foo', '- item', '-1+A1', '-E5', '-1-1', '=' ) do
    Assert.AreEqual( '"' + #39 + sValue + '"', CsvField( sValue ) );
  Assert.AreEqual( '"' + #39 + '=""a"""', CsvField( '="a"' ), 'quotes still doubled' );
end;

procedure TTestCsvFormat.TestNumbersAndPlainTextStayAsTheyAre;
begin
  for var sValue in TArray<string>.Create( '-5', '+5', '-1.25', '-1,250.5', '-1.5E-3', '-', '+', '', '12', 'a=b', 'C:\x-y.pas', ' +a' ) do
    Assert.AreEqual( '"' + sValue + '"', CsvField( sValue ) );
end;

procedure TTestCsvFormat.TestTsvRowStaysOneRow;
begin
  Assert.AreEqual( 'a b c d e'#9#9'f', TsvRow( [ 'a'#9'b'#13#10'c'#13'd'#10'e', '', 'f' ] ) );
end;

procedure TTestCsvFormat.TestSavedFileIsUtf8WithBom;
begin
  var sFile         := TPath.GetTempFileName;
  try
    var oRows       := TStringList.Create;
    try
      oRows.Add( #$0416 );
      SaveCsvFile( sFile, oRows );
    finally
      oRows.Free;
    end;
    Assert.AreEqual( 'EFBBBFD0960D0A', HexOf( TFile.ReadAllBytes( sFile ) ) );
  finally
    TFile.Delete( sFile );
  end;
end;

procedure TTestCsvFormat.TestUnwritableFileRaises;
begin
  var oRows         := TStringList.Create;
  try
    Assert.WillRaise(
      procedure
      begin
        SaveCsvFile( TPath.GetTempPath + 'no such folder\x.csv', oRows );
      end, EFCreateError );
  finally
    oRows.Free;
  end;
end;

type
  /// <summary>Rows on a disk that fills up: the first bytes are written, and then it fails.</summary>
  TRowsOnAFullDisk = class( TStringList )
  public
    /// <summary>Writes one byte and raises.</summary>
    /// <param name="Stream">The file.</param>
    /// <param name="Encoding">Not used.</param>
    procedure SaveToStream( Stream: TStream; Encoding: TEncoding ); override;
  end;

procedure TRowsOnAFullDisk.SaveToStream( Stream: TStream; Encoding: TEncoding );
begin
  var iByte         : Byte := 1;
  Stream.WriteBuffer( iByte, 1 );
  raise EWriteError.Create( 'The disk is full' );
end;

procedure TTestCsvFormat.TestFailedExportKeepsTheOldFile;
begin
  var sFolder       := TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName );
  TDirectory.CreateDirectory( sFolder );
  try
    var sFile       := TPath.Combine( sFolder, 'x.csv' );
    TFile.WriteAllText( sFile, 'the old export' );
    var oRows       := TRowsOnAFullDisk.Create;
    try
      Assert.WillRaise(
        procedure
        begin
          SaveCsvFile( sFile, oRows );
        end, EWriteError );
    finally
      oRows.Free;
    end;
    Assert.AreEqual( 'the old export', TFile.ReadAllText( sFile ) );
    Assert.AreEqual( 1, Integer( Length( TDirectory.GetFiles( sFolder ) ) ), 'no temporary file stays' );
  finally
    TDirectory.Delete( sFolder, True );
  end;
end;

procedure TTestCsvFormat.TestLockedFileRaisesTheSameClass;
begin
  var sFile         := TPath.GetTempFileName;
  try
    var oLock       := TFileStream.Create( sFile, fmOpenRead or fmShareDenyWrite );
    try
      var oRows     := TStringList.Create;
      try
        Assert.WillRaise(
          procedure
          begin
            SaveCsvFile( sFile, oRows );
          end, EFCreateError );
      finally
        oRows.Free;
      end;
    finally
      oLock.Free;
    end;
  finally
    TFile.Delete( sFile );
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestCsvFormat );

end.
