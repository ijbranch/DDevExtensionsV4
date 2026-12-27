{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}


/// <summary>DUnitX tests for reading, writing and sorting the library path values ( LibraryPathRegistry ).</summary>
/// <remarks>Everything is written under a key of the test's own below <c>HKCU\Software\GITLAK\DDevExtTests</c>, never
/// under the IDE's.</remarks>
unit TestLibraryPathRegistryDUnitX;

interface

uses
  DUnitX.TestFramework, LibraryPathRegistry;

type
  /// <summary>Tests that no path value is lost, moved to a made-up platform or changed in type.</summary>
  [ TestFixture ]
  TTestLibraryPathRegistry = class
  private
    /// <summary>The base key of the test, below HKCU.</summary>
    FBaseKey: string;
    /// <summary>The reader and writer under test.</summary>
    FPaths: TLibraryPathRegistry;
  public
    /// <summary>Makes a base key with an empty Win32 and Win64 key.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the base key.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves restoring a backup for a platform this IDE lacks is refused and makes no key: the IDE would list
    /// a platform it does not have.</summary>
    [ Test ]
    procedure Write_UnknownPlatformRefused;
    /// <summary>Proves a value keeps its type: one written as REG_SZ over REG_EXPAND_SZ is no longer expanded.  The 32-bit
    /// run proves Windows leaves %ProgramFiles% alone too.</summary>
    [ Test ]
    procedure Write_KeepsTheType;
    /// <summary>Proves a value that is not text is neither overwritten nor shown.</summary>
    [ Test ]
    procedure Write_NotTextRefused;
    /// <summary>Proves a set of values is written whole, and that a refused one puts those before it back.</summary>
    [ Test ]
    procedure WriteAll_AllOrNone;
    /// <summary>Proves a refused set removes a value it had made: it was left behind, empty.</summary>
    [ Test ]
    procedure WriteAll_RemovesWhatWasNotThere;
    /// <summary>Proves the sort ignores case, keeps duplicates and spellings, and gives the same order whatever it
    /// started from.</summary>
    [ Test ]
    procedure Sorted_KeepsEveryEntry;
    /// <summary>Proves the check behind the sort sees a swapped entry, which comparing counts did not.</summary>
    [ Test ]
    procedure SameEntries_CountsEachEntry;
    /// <summary>Proves entries of only spaces go and the others stay as they were.</summary>
    [ Test ]
    procedure RemoveBlankEntries_OnlyBlanks;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Win.Registry, PathCompactorCore, LibraryPathBackups;

const
  /// <summary>The key every test writes under, below HKCU.</summary>
  cTestRoot         = 'Software\GITLAK\DDevExtTests';

/// <summary>Opens a key below HKCU, making it when it is not there.</summary>
/// <param name="AKey">The key.</param>
/// <returns>The open registry object, which the caller frees.</returns>
function OpenTestKey( const AKey: string ): TRegistry;
begin
  Result            := TRegistry.Create( KEY_ALL_ACCESS or KEY_WOW64_64KEY );
  Result.RootKey    := HKEY_CURRENT_USER;
  Assert.IsTrue( Result.OpenKey( AKey, True ), AKey );
end;

procedure TTestLibraryPathRegistry.Setup;
begin
  FBaseKey          := cTestRoot + '\' + TGUID.NewGuid.ToString;
  OpenTestKey( FBaseKey + '\Library\Win32' ).Free;
  OpenTestKey( FBaseKey + '\Library\Win64' ).Free;
  FPaths            := TLibraryPathRegistry.Create( FBaseKey );
end;

procedure TTestLibraryPathRegistry.TearDown;
begin
  FreeAndNil( FPaths );
  var Reg           := OpenTestKey( cTestRoot );
  try
    Reg.DeleteKey( Copy( FBaseKey, Length( cTestRoot ) + 2, MaxInt ) );
    var Info        : TRegKeyInfo;
    var IsEmpty     := Reg.GetKeyInfo( Info ) and ( Info.NumSubKeys = 0 ) and ( Info.NumValues = 0 );
    Reg.CloseKey;
    if IsEmpty then
      Reg.DeleteKey( cTestRoot );
  finally
    Reg.Free;
  end;
  FBaseKey          := '';
end;

procedure TTestLibraryPathRegistry.Write_UnknownPlatformRefused;
begin
  Assert.WillRaise(
    procedure
    begin
      FPaths.WritePaths( lptSearchPath, 'Android64', 'C:\A' );
    end, ELibraryPathError );
  var Platforms     := FPaths.GetAvailablePlatforms;
  try
    Assert.AreEqual( 'Win32,Win64', Platforms.CommaText, 'no key was made' );
  finally
    Platforms.Free;
  end;
end;

procedure TTestLibraryPathRegistry.Write_KeepsTheType;
begin
  var Reg           := OpenTestKey( FBaseKey + '\Library\Win64' );
  try
    var Name        := lptSearchPath.ToRegistryValueName;
    Reg.WriteExpandString( Name, '%ProgramFiles%\Old' );
    Assert.AreEqual( '%ProgramFiles%\Old', FPaths.ReadPaths( lptSearchPath, 'Win64' ), 'read as stored' );
    FPaths.WritePaths( lptSearchPath, 'Win64', '%ProgramFiles%\New' );
    Assert.IsTrue( Reg.GetDataType( Name ) = rdExpandString, 'still expandable' );
    Assert.AreEqual( '%ProgramFiles%\New', FPaths.ReadPaths( lptSearchPath, 'Win64' ) );

    FPaths.WritePaths( lptBrowsingPath, 'Win64', 'C:\A' );
    Assert.IsTrue( Reg.GetDataType( lptBrowsingPath.ToRegistryValueName ) = rdString, 'a new value is plain text' );
  finally
    Reg.Free;
  end;
end;

procedure TTestLibraryPathRegistry.Write_NotTextRefused;
begin
  var Reg           := OpenTestKey( FBaseKey + '\Library\Win64' );
  try
    var Name        := lptSearchPath.ToRegistryValueName;
    Reg.WriteInteger( Name, 42 );
    Assert.AreEqual( '', FPaths.ReadPaths( lptSearchPath, 'Win64' ) );
    Assert.WillRaise(
      procedure
      begin
        FPaths.WritePaths( lptSearchPath, 'Win64', 'C:\A' );
      end, ELibraryPathError );
    Assert.AreEqual( 42, Reg.ReadInteger( Name ) );
  finally
    Reg.Free;
  end;
end;

procedure TTestLibraryPathRegistry.WriteAll_AllOrNone;
begin
  FPaths.WritePaths( lptSearchPath, 'Win32', 'C:\Old32' );
  FPaths.WritePaths( lptSearchPath, 'Win64', 'C:\Old64' );
  Assert.WillRaise(
    procedure
    begin
      FPaths.WriteAll( [ TPathBackup.Snapshot( lptSearchPath, 'Win32', 'C:\New32' ),
          TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\New64' ),
          TPathBackup.Snapshot( lptSearchPath, 'Linux64', 'C:\New' ) ] );
    end, ELibraryPathError );
  Assert.AreEqual( 'C:\Old32', FPaths.ReadPaths( lptSearchPath, 'Win32' ), 'put back' );
  Assert.AreEqual( 'C:\Old64', FPaths.ReadPaths( lptSearchPath, 'Win64' ), 'put back' );

  FPaths.WriteAll( [ TPathBackup.Snapshot( lptSearchPath, 'Win32', 'C:\New32' ),
      TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\New64' ) ] );
  Assert.AreEqual( 'C:\New32', FPaths.ReadPaths( lptSearchPath, 'Win32' ) );
  Assert.AreEqual( 'C:\New64', FPaths.ReadPaths( lptSearchPath, 'Win64' ) );
end;

procedure TTestLibraryPathRegistry.WriteAll_RemovesWhatWasNotThere;
begin
  FPaths.WritePaths( lptBrowsingPath, 'Win64', '' );
  Assert.WillRaise(
    procedure
    begin
      FPaths.WriteAll( [ TPathBackup.Snapshot( lptSearchPath, 'Win64', 'C:\New64' ),
          TPathBackup.Snapshot( lptBrowsingPath, 'Win64', 'C:\Browse' ),
          TPathBackup.Snapshot( lptSearchPath, 'Linux64', 'C:\New' ) ] );
    end, ELibraryPathError );
  var Reg           := OpenTestKey( FBaseKey + '\Library\Win64' );
  try
    Assert.IsFalse( Reg.ValueExists( lptSearchPath.ToRegistryValueName ), 'was not there before' );
    Assert.IsTrue( Reg.ValueExists( lptBrowsingPath.ToRegistryValueName ), 'was there, empty' );
    Assert.AreEqual( '', Reg.ReadString( lptBrowsingPath.ToRegistryValueName ) );
  finally
    Reg.Free;
  end;
end;

procedure TTestLibraryPathRegistry.Sorted_KeepsEveryEntry;
begin
  Assert.AreEqual( 'C:\A|C:\a|C:\b|C:\b|c:\B|D:\', string.Join( '|',
      SortedPaths( [ 'D:\', 'C:\b', 'C:\a', 'c:\B', 'C:\b', 'C:\A' ] ) ) );
  Assert.AreEqual( string.Join( '|', SortedPaths( [ 'C:\a', 'C:\A', 'B' ] ) ),
    string.Join( '|', SortedPaths( [ 'B', 'C:\A', 'C:\a' ] ) ), 'the same whatever the order before' );
  Assert.AreEqual( 0, Integer( Length( SortedPaths( nil ) ) ) );
end;

procedure TTestLibraryPathRegistry.SameEntries_CountsEachEntry;
begin
  Assert.IsTrue( SameEntries( [ 'A', 'B', 'A' ], [ 'B', 'A', 'A' ] ) );
  Assert.IsFalse( SameEntries( [ 'A', 'B', 'A' ], [ 'B', 'B', 'A' ] ), 'as many, but not the same' );
  Assert.IsFalse( SameEntries( [ 'A', 'B' ], [ 'A', 'C' ] ) );
  Assert.IsFalse( SameEntries( [ 'A' ], [ 'A', 'A' ] ) );
end;

procedure TTestLibraryPathRegistry.RemoveBlankEntries_OnlyBlanks;
begin
  var List          := TStringList.Create;
  try
    List.AddStrings( [ ' ', 'C:\A', '', '  C:\B ', #9 ] );
    RemoveBlankEntries( List );
    Assert.AreEqual( 'C:\A|  C:\B ', string.Join( '|', List.ToStringArray ) );
  finally
    List.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestLibraryPathRegistry );

end.
