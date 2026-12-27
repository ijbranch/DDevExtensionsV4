{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestReloadFilesCoreDUnitX;

/// <summary>
/// DUnitX test fixture for <c>ReloadFilesCore</c>: the copy of an editor's text that Reload Changed Files gives a diff
/// tool.
/// </summary>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>DUnitX test fixture exercising <c>EncodeLikeDisk</c>.</summary>
  [ TestFixture ]
  TTestEncodeLikeDisk = class
  private
    /// <summary>Asserts that text unchanged since it was loaded gives the file's own bytes.</summary>
    /// <param name="ADisk">The file's bytes.</param>
    /// <param name="AMessage">What is being shown.</param>
    procedure CheckSame( const ADisk: TBytes; const AMessage: string );
  public
    /// <summary>Proves unchanged text with an accented letter comes out byte for byte as the file on disk: UTF-8
    /// without a byte-order mark ( which was written as ANSI, so every accented line showed as changed ), UTF-8 with
    /// one, UTF-16 and ANSI.</summary>
    [ Test ]
    procedure TestUnchangedTextMatchesFile;
    /// <summary>Proves an empty file and an empty editor are handled: plain UTF-8, and no bytes.</summary>
    [ Test ]
    procedure TestEmpty;
  end;

implementation

uses
  ReloadFilesCore;

const
  /// <summary>Text with an accented letter every Western ANSI code page has too.</summary>
  cText             = 'caf'#$00E9#13#10;

procedure TTestEncodeLikeDisk.CheckSame( const ADisk: TBytes; const AMessage: string );
begin
  var naCopy        := EncodeLikeDisk( UTF8Encode( cText ), ADisk );
  Assert.AreEqual( Length( ADisk ), Length( naCopy ), AMessage + ': length' );
  Assert.IsTrue( CompareMem( @ADisk[ 0 ], @naCopy[ 0 ], Length( ADisk ) ), AMessage + ': bytes' );
end;

procedure TTestEncodeLikeDisk.TestUnchangedTextMatchesFile;
begin
  CheckSame( TEncoding.UTF8.GetBytes( cText ), 'UTF-8 without a mark' );
  CheckSame( TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes( cText ), 'UTF-8 with a mark' );
  CheckSame( TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes( cText ), 'UTF-16' );
  CheckSame( TEncoding.ANSI.GetBytes( cText ), 'ANSI' );
end;

procedure TTestEncodeLikeDisk.TestEmpty;
begin
  Assert.AreEqual( 6, Length( EncodeLikeDisk( UTF8Encode( 'caf'#$00E9 + 'x' ), nil ) ), 'an empty file' );
  Assert.AreEqual( 0, Length( EncodeLikeDisk( '', TEncoding.ANSI.GetBytes( 'x' ) ) ), 'an empty editor' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestEncodeLikeDisk );

end.
