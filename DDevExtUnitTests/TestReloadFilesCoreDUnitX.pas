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

  /// <summary>DUnitX test fixture exercising <c>ChooseReload</c>.</summary>
  [ TestFixture ]
  TTestChooseReload = class
  public
    /// <summary>Proves a file the IDE never reloads, a project group, is left alone whatever else holds, so the window does
    /// not come back at every switch to the IDE; and that one held up only by dependents is still listed.</summary>
    [ Test ]
    procedure TestNeverReloadableIsIgnored;
    /// <summary>Proves a file without unsaved changes is asked about only when the IDE's option says so and the IDE
    /// allows a question.</summary>
    [ Test ]
    procedure TestUnmodifiedFollowsTheOption;
    /// <summary>Proves unsaved changes are always asked about, also with the option off and with no question
    /// wanted.</summary>
    [ Test ]
    procedure TestUnsavedChangesAreAlwaysAskedAbout;
  end;

implementation

uses
  ReloadFilesCore;

const
  /// <summary>Text with an accented letter every Western ANSI code page has too.</summary>
  cText             = 'caf'#$00E9#13#10;

{ TTestChooseReload }

procedure TTestChooseReload.TestNeverReloadableIsIgnored;
begin
  for var bModified in [ False, True ] do
    for var bNoPrompt in [ False, True ] do
      for var bAsk in [ False, True ] do
        Assert.AreEqual( rcIgnore, ChooseReload( False, False, bModified, bNoPrompt, bAsk ) );
  Assert.AreEqual( rcAsk, ChooseReload( False, True, False, False, True ), 'held up by dependents' );
end;

procedure TTestChooseReload.TestUnmodifiedFollowsTheOption;
begin
  Assert.AreEqual( rcAsk, ChooseReload( True, False, False, False, True ), 'option on' );
  Assert.AreEqual( rcReload, ChooseReload( True, False, False, False, False ), 'option off' );
  Assert.AreEqual( rcReload, ChooseReload( True, False, False, True, True ), 'no question wanted' );
end;

procedure TTestChooseReload.TestUnsavedChangesAreAlwaysAskedAbout;
begin
  Assert.AreEqual( rcAsk, ChooseReload( True, False, True, False, False ), 'option off' );
  Assert.AreEqual( rcAsk, ChooseReload( True, False, True, True, False ), 'no question wanted' );
end;

{ TTestEncodeLikeDisk }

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
  TDUnitX.RegisterTestFixture( TTestChooseReload );

end.
