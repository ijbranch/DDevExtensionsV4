{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}


/// <summary>DUnitX tests for the folder probe the path tools share ( FolderProbe ).</summary>
unit TestFolderProbeDUnitX;

interface

uses
  System.Classes, DUnitX.TestFramework, FolderProbe;

type
  /// <summary>A probe that answers from a table and records what it was asked, so no test touches the network.</summary>
  TScriptedProbe = class( TFolderProbe )
  protected
    /// <summary>Records the question and answers it from Answers.</summary>
    /// <param name="AFolder">The folder.</param>
    /// <returns>The error given for the folder itself, else for its drive or share; 0 when none was given.</returns>
    function Ask( const AFolder: string ): Cardinal; override;
  public
    /// <summary>The folders asked for, in order.</summary>
    Asked: TStringList;
    /// <summary>Windows errors by folder, drive or share, as <c>share=error</c>.</summary>
    Answers: TStringList;
    /// <summary>Creates a probe whose every folder exists.</summary>
    constructor Create;
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Tests what the path tools take a folder for, and how often they ask.</summary>
  [ TestFixture ]
  TTestFolderProbe = class
  public
    /// <summary>Proves the real probe tells a folder from a missing one and from a file.</summary>
    [ Test ]
    procedure State_OfRealFolders;
    /// <summary>Proves a refusal is not taken for a missing folder: the entry would be offered for removal.</summary>
    [ Test ]
    procedure State_RefusedIsNotMissing;
    /// <summary>Proves a computer that does not answer is asked once, whatever share or folder is wanted: each try costs
    /// seconds, and the Compactor froze for minutes on a list with many.</summary>
    [ Test ]
    procedure State_DeadComputerAskedOnce;
    /// <summary>Proves a share that is gone does not stop its computer's other shares being asked.</summary>
    [ Test ]
    procedure State_DeadShareLeavesTheOthers;
    /// <summary>Proves a folder on a drive that is not there ( unplugged, or a share not mapped ) is unreachable, not missing:
    /// Windows gives the same "path not found" for both, and the Compactor offered every entry on the drive for removal.</summary>
    /// <param name="AError">What Windows answers for such a drive.</param>
    [ Test ]
    [ NamedTestCase( 'path not found', '3' ) ]
    [ NamedTestCase( 'invalid drive', '15' ) ]
    procedure State_AbsentDriveIsNotMissing( AError: Cardinal );
    /// <summary>Proves a folder that is not on a drive that is there is still missing, and the drive is asked for once.</summary>
    [ Test ]
    procedure State_MissingOnAPresentDrive;
    /// <summary>Proves an answer is kept, whatever the case, until Clear.</summary>
    [ Test ]
    procedure State_KeptUntilClear;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils;

{ TScriptedProbe }

constructor TScriptedProbe.Create;
begin
  inherited Create;
  Asked             := TStringList.Create;
  Answers           := TStringList.Create;
end;

destructor TScriptedProbe.Destroy;
begin
  Answers.Free;
  Asked.Free;
  inherited Destroy;
end;

function TScriptedProbe.Ask( const AFolder: string ): Cardinal;
begin
  Asked.Add( AFolder );
  Result            := StrToIntDef( Answers.Values[ AFolder ],
    StrToIntDef( Answers.Values[ ExtractFileDrive( AFolder ) ], ERROR_SUCCESS ) );
end;

{ TTestFolderProbe }

procedure TTestFolderProbe.State_OfRealFolders;
begin
  var Folder        := TPath.Combine( TPath.GetTempPath, 'DDevExtProbe-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( Folder );
  var Probe         := TFolderProbe.Create;
  try
    var AFile       := TPath.Combine( Folder, 'File.txt' );
    TFile.WriteAllText( AFile, 'x' );
    Assert.IsTrue( Probe.State( Folder ) = fsExists, 'the folder' );
    Assert.IsTrue( Probe.State( Folder + '\NotThere' ) = fsMissing, 'no such folder' );
    Assert.IsTrue( Probe.State( Folder + '\No\Such' ) = fsMissing, 'no such parent' );
    Assert.IsTrue( Probe.State( AFile ) = fsMissing, 'a file is not a folder' );
  finally
    Probe.Free;
    TDirectory.Delete( Folder, True );
  end;
end;

procedure TTestFolderProbe.State_RefusedIsNotMissing;
begin
  var Probe         := TScriptedProbe.Create;
  try
    Probe.Answers.Values[ 'Q:' ] := IntToStr( ERROR_ACCESS_DENIED );
    Probe.Answers.Values[ 'R:' ] := IntToStr( ERROR_NOT_READY );
    Probe.Answers.Values[ 'S:\A' ] := IntToStr( ERROR_PATH_NOT_FOUND );
    Assert.IsTrue( Probe.State( 'Q:\A' ) = fsUnreachable, 'access refused' );
    Assert.IsTrue( Probe.State( 'R:\A' ) = fsUnreachable, 'no disc in the drive' );
    Assert.IsTrue( Probe.State( 'S:\A' ) = fsMissing, 'not found' );
  finally
    Probe.Free;
  end;
end;

procedure TTestFolderProbe.State_DeadComputerAskedOnce;
begin
  var Probe         := TScriptedProbe.Create;
  try
    Probe.Answers.Values[ '\\dead\one' ] := IntToStr( ERROR_BAD_NETPATH );
    Assert.IsTrue( Probe.State( '\\dead\one\A' ) = fsUnreachable );
    Assert.IsTrue( Probe.State( '\\dead\one\B' ) = fsUnreachable, 'the same share' );
    Assert.IsTrue( Probe.State( '\\DEAD\two\C' ) = fsUnreachable, 'another share of it' );
    Assert.IsTrue( Probe.State( '\\alive\one\A' ) = fsExists, 'another computer' );
    Assert.AreEqual( '\\dead\one\A,\\alive\one\A', Probe.Asked.CommaText );
  finally
    Probe.Free;
  end;
end;

procedure TTestFolderProbe.State_DeadShareLeavesTheOthers;
begin
  var Probe         := TScriptedProbe.Create;
  try
    Probe.Answers.Values[ '\\pc\gone' ] := IntToStr( ERROR_BAD_NET_NAME );
    Assert.IsTrue( Probe.State( '\\pc\gone\A' ) = fsUnreachable );
    Assert.IsTrue( Probe.State( '\\pc\gone\B' ) = fsUnreachable );
    Assert.IsTrue( Probe.State( '\\pc\here\A' ) = fsExists );
    Assert.AreEqual( '\\pc\gone\A,\\pc\here\A', Probe.Asked.CommaText );
  finally
    Probe.Free;
  end;
end;

procedure TTestFolderProbe.State_AbsentDriveIsNotMissing( AError: Cardinal );
begin
  var Probe         := TScriptedProbe.Create;
  try
    Probe.Answers.Values[ 'Q:' ] := IntToStr( AError );
    Assert.IsTrue( Probe.State( 'Q:\Lib\A' ) = fsUnreachable, 'no such drive' );
    var AskedFor    := Probe.Asked.Count;
    Assert.IsTrue( Probe.State( 'q:\Lib\B' ) = fsUnreachable, 'another folder of it' );
    Assert.IsTrue( Probe.State( 'Q:\' ) = fsUnreachable, 'the drive itself' );
    Assert.AreEqual( AskedFor, Probe.Asked.Count, 'an absent drive is asked for once' );
    Assert.IsTrue( Probe.State( 'R:\Lib' ) = fsExists, 'another drive' );
  finally
    Probe.Free;
  end;
end;

procedure TTestFolderProbe.State_MissingOnAPresentDrive;
begin
  var Probe         := TScriptedProbe.Create;
  try
    Probe.Answers.Values[ 'C:\No' ] := IntToStr( ERROR_FILE_NOT_FOUND );
    Probe.Answers.Values[ 'C:\No\Such' ] := IntToStr( ERROR_PATH_NOT_FOUND );
    Probe.Answers.Values[ 'C:\Nor\This' ] := IntToStr( ERROR_PATH_NOT_FOUND );
    Assert.IsTrue( Probe.State( 'C:\No' ) = fsMissing );
    Assert.IsTrue( Probe.State( 'C:\No\Such' ) = fsMissing );
    Assert.IsTrue( Probe.State( 'C:\Nor\This' ) = fsMissing );
    Assert.IsTrue( Probe.State( 'C:\Yes' ) = fsExists );
    var Roots       := 0;
    for var Folder in Probe.Asked do
      if SameText( Folder, 'C:\' ) then
        Inc( Roots );
    Assert.IsTrue( Roots <= 1, 'the drive is asked for once' );
  finally
    Probe.Free;
  end;
end;

procedure TTestFolderProbe.State_KeptUntilClear;
begin
  var Probe         := TScriptedProbe.Create;
  try
    Assert.IsTrue( Probe.State( 'Q:\A' ) = fsExists );
    Probe.Answers.Values[ 'Q:\A' ] := IntToStr( ERROR_PATH_NOT_FOUND );
    Assert.IsTrue( Probe.State( 'q:\a' ) = fsExists, 'kept' );
    Probe.Clear;
    Assert.IsTrue( Probe.State( 'Q:\A' ) = fsMissing, 'asked again' );
  finally
    Probe.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFolderProbe );

end.
