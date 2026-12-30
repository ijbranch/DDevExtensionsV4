{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX fixture for <c>CompileBackupStore</c>: a backup copy this IDE session did not write is never replaced or
/// deleted.  Each test works on real files in a folder of its own.
/// </summary>
unit TestCompileBackupStoreDUnitX;

interface

uses
  DUnitX.TestFramework, CompileBackupStore;

type
  /// <summary>Fixture for the backup copies.</summary>
  [ TestFixture ]
  TTestCompileBackupStore = class
  private
    /// <summary>The test's folder, with a trailing delimiter.</summary>
    FDir: string;
    /// <summary>The source file backed up.</summary>
    FSource: string;
    /// <summary>The store of the session under test.</summary>
    FStore: TCompileBackupStore;
    /// <summary>Backs the source file up.</summary>
    /// <param name="AText">The unsaved text.</param>
    /// <returns>The name an earlier copy was kept under, without the folder.</returns>
    function Backup( const AText: string ): string;
    /// <summary>Reads a file of the test's folder.</summary>
    /// <param name="AName">Its name.</param>
    /// <returns>The text, or "none" when there is no such file.</returns>
    function Text( const AName: string ): string;
  public
    /// <summary>Creates the folder, the source file and the store.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the store and removes the folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>
    /// Proves the copy a crash left survives the next session's first backup and its delete: the old code replaced it,
    /// then deleted the replacement, so the only copy of the lost work was gone.
    /// </summary>
    [ Test ]
    procedure TestCopyLeftByACrashIsKept;
    /// <summary>Proves a second crash copy takes the next free name instead of the first one's.</summary>
    [ Test ]
    procedure TestSecondCrashCopyTakesTheNextName;
    /// <summary>Proves the session's own copy is replaced, also after a delete, with no kept copies piling up.</summary>
    [ Test ]
    procedure TestOwnCopyIsReplaced;
    /// <summary>Proves a copy another IDE wrote over ours is kept by a backup and left alone by a delete.</summary>
    [ Test ]
    procedure TestCopyOfAnotherIdeIsKept;
    /// <summary>
    /// Proves two IDEs backing one file up in turn leave one copy each, beside a crash copy that stays, and that each
    /// deletes its own in the end: every compile once added a numbered copy of the other IDE's that nothing deleted.
    /// </summary>
    [ Test ]
    procedure TestTwoIdesInTurnLeaveOneCopyEach;
    /// <summary>
    /// Proves a copy left when its file was closed unsaved is kept by the next backup of the same session: it holds the
    /// text that was not saved, and the reopened file's backup replaced it.
    /// </summary>
    [ Test ]
    procedure TestReleasedCopyIsKept;
    /// <summary>Proves a left copy that holds nothing new ( equal to the new backup, or to the saved file ) is not kept.</summary>
    /// <param name="ALeftText">What the left copy holds.</param>
    [ Test ]
    [ NamedTestCase( 'equal to the new backup', 'new' ) ]
    [ NamedTestCase( 'equal to the saved file', 'saved' ) ]
    procedure TestCopyWithNothingNewIsNotKept( const ALeftText: string );
    /// <summary>
    /// Proves a copy that could not be deleted, because a program held it, is still this session's: the next backup
    /// replaces it.  It was taken for another's and kept as a numbered copy that nothing removed.
    /// </summary>
    [ Test ]
    procedure TestCopyThatCouldNotBeDeletedIsStillOurs;
    /// <summary>Proves the same for a copy another IDE had moved aside: it goes with the next delete.</summary>
    [ Test ]
    procedure TestMovedCopyThatCouldNotBeDeletedIsStillOurs;
    /// <summary>Proves a backup that cannot be written raises, leaves the good copy and leaves no temporary file.</summary>
    /// <exception cref="EInOutError">Raised and expected here: the write that fails.</exception>
    [ Test ]
    procedure TestFailedWriteLeavesTheGoodCopy;
    /// <summary>Proves an old half-written copy is removed, and one that may be in use by another IDE is not.</summary>
    [ Test ]
    procedure TestStaleTempFilesAreRemoved;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.DateUtils;

procedure TTestCompileBackupStore.Setup;
begin
  FDir              := IncludeTrailingPathDelimiter( TPath.Combine( TPath.GetTempPath, TPath.GetGUIDFileName ) );
  TDirectory.CreateDirectory( FDir );
  FSource           := FDir + 'U.pas';
  TFile.WriteAllText( FSource, 'saved' );
  FStore            := TCompileBackupStore.Create;
end;

procedure TTestCompileBackupStore.TearDown;
begin
  FreeAndNil( FStore );
  TDirectory.Delete( FDir, True );
  FSource           := '';
  FDir              := '';
end;

function TTestCompileBackupStore.Backup( const AText: string ): string;
begin
  Result            := ExtractFileName( FStore.Write( FSource,
    procedure( ATempFileName: string )
    begin
      TFile.WriteAllText( ATempFileName, AText );
    end ) );
end;

function TTestCompileBackupStore.Text( const AName: string ): string;
begin
  if FileExists( FDir + AName ) then
    Result          := TFile.ReadAllText( FDir + AName )
  else
    Result          := 'none';
end;

procedure TTestCompileBackupStore.TestCopyLeftByACrashIsKept;
begin
  TFile.WriteAllText( FDir + 'U.pas.cbk', 'an hour of work' );

  Assert.AreEqual( 'U.pas.cbk.1', Backup( 'one line' ) );
  Assert.AreEqual( 'an hour of work', Text( 'U.pas.cbk.1' ) );
  Assert.AreEqual( 'one line', Text( 'U.pas.cbk' ) );

  FStore.Delete( FSource + '.cbk' );
  Assert.AreEqual( 'none', Text( 'U.pas.cbk' ) );
  Assert.AreEqual( 'an hour of work', Text( 'U.pas.cbk.1' ) );
end;

procedure TTestCompileBackupStore.TestSecondCrashCopyTakesTheNextName;
begin
  TFile.WriteAllText( FDir + 'U.pas.cbk.1', 'first crash' );
  TFile.WriteAllText( FDir + 'U.pas.cbk', 'second crash' );

  Assert.AreEqual( 'U.pas.cbk.2', Backup( 'x' ) );
  Assert.AreEqual( 'first crash', Text( 'U.pas.cbk.1' ) );
  Assert.AreEqual( 'second crash', Text( 'U.pas.cbk.2' ) );
end;

procedure TTestCompileBackupStore.TestOwnCopyIsReplaced;
begin
  Assert.AreEqual( '', Backup( 'a' ) );
  Assert.AreEqual( '', Backup( 'bb' ) );
  Assert.AreEqual( 'bb', Text( 'U.pas.cbk' ) );
  FStore.Delete( FSource + '.cbk' );
  Assert.AreEqual( '', Backup( 'ccc' ) );
  Assert.AreEqual( 'ccc', Text( 'U.pas.cbk' ) );
  Assert.AreEqual( 'none', Text( 'U.pas.cbk.1' ) );
end;

procedure TTestCompileBackupStore.TestCopyOfAnotherIdeIsKept;
begin
  Backup( 'ours' );
  TFile.WriteAllText( FDir + 'U.pas.cbk', 'the other IDE' );
  Assert.AreEqual( 'U.pas.cbk.1', Backup( 'ours again' ) );
  Assert.AreEqual( 'the other IDE', Text( 'U.pas.cbk.1' ) );

  TFile.WriteAllText( FDir + 'U.pas.cbk', 'the other IDE, later' );
  FStore.Delete( FSource + '.cbk' );
  Assert.AreEqual( 'the other IDE, later', Text( 'U.pas.cbk' ) );
end;

procedure TTestCompileBackupStore.TestTwoIdesInTurnLeaveOneCopyEach;
begin
  TFile.WriteAllText( FDir + 'U.pas.cbk', 'an hour of work' );
  var Ours          := FStore;
  var Other         := TCompileBackupStore.Create;
  try
    for var Round := 1 to 4 do
    begin
      Backup( 'ours ' + Round.ToString );
      FStore        := Other;
      try
        Backup( 'the other IDE ' + Round.ToString );
      finally
        FStore      := Ours;
      end;
    end;

    var Copies      := '';
    var Names       := TDirectory.GetFiles( FDir, 'U.pas.cbk*' );
    for var Name in Names do
      Copies        := Copies + TFile.ReadAllText( Name ) + ';';
    Assert.AreEqual<Integer>( 3, Length( Names ), Copies );
    Assert.Contains( Copies, 'an hour of work;' );
    Assert.Contains( Copies, 'ours 4;' );
    Assert.Contains( Copies, 'the other IDE 4;' );

    Ours.Delete( FSource + '.cbk' ); // the one the other IDE moved aside
    Assert.AreEqual( 'the other IDE 4', Text( 'U.pas.cbk' ) );
    Other.Delete( FSource + '.cbk' );
    Names           := TDirectory.GetFiles( FDir, 'U.pas.cbk*' );
    Assert.AreEqual<Integer>( 1, Length( Names ) );
    Assert.AreEqual( 'an hour of work', TFile.ReadAllText( Names[ 0 ] ) );
  finally
    Other.Free;
  end;
end;

procedure TTestCompileBackupStore.TestReleasedCopyIsKept;
begin
  Backup( 'closed unsaved' );
  FStore.Release( FSource + '.cbk' );
  Assert.AreEqual( 'closed unsaved', Text( 'U.pas.cbk' ) );

  Assert.AreEqual( 'U.pas.cbk.1', Backup( 'after the reopen' ) );
  Assert.AreEqual( 'closed unsaved', Text( 'U.pas.cbk.1' ) );
  Assert.AreEqual( 'after the reopen', Text( 'U.pas.cbk' ) );
end;

procedure TTestCompileBackupStore.TestCopyWithNothingNewIsNotKept( const ALeftText: string );
begin
  TFile.WriteAllText( FDir + 'U.pas.cbk', ALeftText );
  Assert.AreEqual( '', Backup( 'new' ) );
  Assert.AreEqual( 'new', Text( 'U.pas.cbk' ) );
  Assert.AreEqual( 'none', Text( 'U.pas.cbk.1' ) );
end;

procedure TTestCompileBackupStore.TestCopyThatCouldNotBeDeletedIsStillOurs;
begin
  Backup( 'ours' );
  var Holder        := TFileStream.Create( FSource + '.cbk', fmOpenRead or fmShareDenyWrite );
  try
    FStore.Delete( FSource + '.cbk' );
    Assert.IsTrue( FileExists( FSource + '.cbk' ), 'held, so not deleted' );
  finally
    Holder.Free;
  end;

  Assert.AreEqual( '', Backup( 'newer' ), 'nothing to keep' );
  Assert.AreEqual( 'newer', Text( 'U.pas.cbk' ) );
  Assert.AreEqual( 'none', Text( 'U.pas.cbk.1' ) );
end;

procedure TTestCompileBackupStore.TestMovedCopyThatCouldNotBeDeletedIsStillOurs;
begin
  Backup( 'ours' );
  Assert.IsTrue( RenameFile( FSource + '.cbk', FSource + '.cbk.1' ), 'moved aside' );
  TFile.WriteAllText( FSource + '.cbk', 'the other IDE' );
  var Holder        := TFileStream.Create( FSource + '.cbk.1', fmOpenRead or fmShareDenyWrite );
  try
    FStore.Delete( FSource + '.cbk' );
  finally
    Holder.Free;
  end;

  FStore.Delete( FSource + '.cbk' );
  Assert.AreEqual( 'none', Text( 'U.pas.cbk.1' ) );
  Assert.AreEqual( 'the other IDE', Text( 'U.pas.cbk' ) );
end;

procedure TTestCompileBackupStore.TestFailedWriteLeavesTheGoodCopy;
begin
  Backup( 'good' );
  Assert.WillRaise(
    procedure
    begin
      FStore.Write( FSource,
        procedure( ATempFileName: string )
        begin
          TFile.WriteAllText( ATempFileName, 'half' );
          raise EInOutError.Create( 'disk full' );
        end );
    end, EInOutError );
  Assert.AreEqual( 'good', Text( 'U.pas.cbk' ) );
  Assert.AreEqual<Integer>( 0, Length( TDirectory.GetFiles( FDir, '*.tmp' ) ) );
end;

procedure TTestCompileBackupStore.TestStaleTempFilesAreRemoved;
begin
  TFile.WriteAllText( FDir + 'U.pas.cbk.OLD.tmp', 'half' );
  TFile.SetLastWriteTime( FDir + 'U.pas.cbk.OLD.tmp', IncHour( Now, -3 ) );
  TFile.WriteAllText( FDir + 'U.pas.cbk.YOUNG.tmp', 'half' );

  Backup( 'x' );

  Assert.AreEqual( 'none', Text( 'U.pas.cbk.OLD.tmp' ) );
  Assert.AreEqual( 'half', Text( 'U.pas.cbk.YOUNG.tmp' ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestCompileBackupStore );

end.
