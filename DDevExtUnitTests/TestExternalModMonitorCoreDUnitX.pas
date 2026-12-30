{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX test fixture for <c>ExternalModMonitorCore</c>: which changed files External Mod Monitor reloads, and when.
/// </summary>
unit TestExternalModMonitorCoreDUnitX;

interface

uses
  DUnitX.TestFramework, ExternalModMonitorCore;

type
  /// <summary>DUnitX test fixture exercising <c>TExternalChangeQueue</c>.</summary>
  [ TestFixture ]
  TTestExternalChangeQueue = class
  private
    /// <summary>The queue under test.</summary>
    FQueue: TExternalChangeQueue;
  public
    /// <summary>Creates an empty queue.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the queue.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a source file changed while a project is being opened is held until the grace period ends and
    /// then handed out for reload; it used to be dropped, which left a stale buffer.</summary>
    [ Test ]
    procedure TestSourceChangeInGraceIsHeld;
    /// <summary>Proves a change already waiting survives a project being opened; the queue used to be emptied.</summary>
    [ Test ]
    procedure TestWaitingChangeSurvivesNewGrace;
    /// <summary>Proves a source file changed during a compile is held until the compile ends, and that no timer is
    /// asked for meanwhile.</summary>
    [ Test ]
    procedure TestSourceChangeDuringCompileIsHeld;
    /// <summary>Proves a compile that was announced and never came ( another plug-in cancelled it ) is given up at the
    /// second scan in a row that finds none running, and that one still running never is: the changes waited for the
    /// end of a compile until the next one.</summary>
    [ Test ]
    procedure TestCompileThatNeverCameIsGivenUp;
    /// <summary>Proves a project file written while projects are opened or compiled is handed out to be reported, not
    /// reloaded, and not dropped; outside those times it is reloaded.</summary>
    [ Test ]
    procedure TestProjectFileIsReportedNotReloaded;
    /// <summary>Proves two reports of one file, in any letter case, make one change that keeps the stronger of each
    /// mark: forced, named by Windows, to be reloaded.</summary>
    [ Test ]
    procedure TestSameFileIsMerged;
    /// <summary>Proves a project file whose folder alone is known to have changed, during a compile, is reported as one
    /// that may have changed; Messages used to state that it was written.</summary>
    [ Test ]
    procedure TestUncertainChangeIsDescribedAsUncertain;
    /// <summary>Proves nothing is handed out, and no wait asked for, once the queue is cleared.</summary>
    [ Test ]
    procedure TestClear;
    /// <summary>Proves an extension is understood with a dot, without one and as a file mask: without its dot it
    /// matched no file, so the monitor did nothing and did not say so.  And that a list with no usable part is empty,
    /// which the options page refuses.</summary>
    [ Test ]
    procedure TestExtensionListForms;
    /// <summary>Proves each part of the list that no file's extension can equal is handed back as typed, so the options
    /// page can name it: one such part beside a good one was left out and nothing said so.</summary>
    [ Test ]
    procedure TestExtensionListNamesWhatItCannotUse;
    /// <summary>Proves a file seen missing is handed out only after the settling time, once, and counted from the last time it
    /// was seen missing: a branch switch deletes files and writes them again.</summary>
    [ Test ]
    procedure TestMissingFileIsHandedOutOnceItSettled;
    /// <summary>Proves what a change soon after the IDE's own save is taken for: the save itself while the file has the time
    /// it left, a write from outside when it has another, and undecided once the record is too old.  And that a file which is
    /// not there is told apart, so that it does not use the record up: the file's next version was then not loaded.</summary>
    [ Test ]
    procedure TestChangeAfterOwnSave;
    /// <summary>Proves a reload that had to be forced still is when the file was missing at that moment and comes back,
    /// once; the mark went with the deleted file.</summary>
    [ Test ]
    procedure TestForcedSurvivesAMissingFile;
    /// <summary>Proves the folder of a unit taken out of a project is given up, and one still used is not, whatever its case.
    /// </summary>
    [ Test ]
    procedure TestFoldersNoLongerUsed;
  end;

implementation

uses
  System.SysUtils, System.Classes;

procedure TTestExternalChangeQueue.TestExtensionListForms;
begin
  Assert.AreEqual( '.pas|.dfm|.inc|.dpr', string.Join( '|', ParseExtensionList( ' pas ; .DFM;*.inc;;.dpr;' ) ) );
  Assert.AreEqual<Integer>( 0, Length( ParseExtensionList( ' ; *.*;.;*;.local.pas' ) ), 'nothing usable' );
  Assert.AreEqual( '.pas|.dfm', string.Join( '|', ParseExtensionList( '.pas, .dfm' ) ), 'commas' );
end;

procedure TTestExternalChangeQueue.TestExtensionListNamesWhatItCannotUse;
begin
  var Unusable      : TArray<string>;
  Assert.AreEqual( '.pas|.inc', string.Join( '|', ParseExtensionList( '.pas; ;a.b;*.*;C:\x,.inc', Unusable ) ) );
  Assert.AreEqual( 'a.b|*.*|C:\x', string.Join( '|', Unusable ) );
  ParseExtensionList( '.pas;', Unusable );
  Assert.AreEqual<Integer>( 0, Length( Unusable ), 'an empty part is no mistake' );
end;

procedure TTestExternalChangeQueue.TestMissingFileIsHandedOutOnceItSettled;
begin
  FQueue.NoteMissing( 'C:\A\Unit2.pas', False, 1000 );
  FQueue.NoteMissing( 'C:\A\Unit1.pas', False, 1000 );
  FQueue.NoteMissing( 'C:\A\UNIT2.pas', False, 2000 );
  Assert.AreEqual<Integer>( 0, Length( FQueue.TakeMissing( 3999, 3000 ) ), 'not yet' );
  Assert.AreEqual( 'C:\A\Unit1.pas', string.Join( '|', FQueue.TakeMissing( 4000, 3000 ) ), 'the other was seen again later' );
  Assert.AreEqual<Integer>( 1, Length( FQueue.TakeMissing( 5000, 3000 ) ), 'then that one' );
  Assert.AreEqual<Integer>( 0, Length( FQueue.TakeMissing( 9000, 3000 ) ), 'once' );
  FQueue.NoteMissing( 'C:\A\Unit1.pas', False, 1000 );
  FQueue.Clear;
  Assert.AreEqual<Integer>( 0, Length( FQueue.TakeMissing( 9000, 3000 ) ), 'forgotten when switched off' );
end;

procedure TTestExternalChangeQueue.TestChangeAfterOwnSave;
begin
  var Saved: TIdeSavedFile;
  Saved.WriteTime   := EncodeDate( 2026, 1, 2 );
  Saved.UntilTick   := 11000;
  Assert.AreEqual( TSavedFileChange.sfcOwnSave, Saved.Judge( 10999, True, Saved.WriteTime ) );
  Assert.AreEqual( TSavedFileChange.sfcOutside, Saved.Judge( 10999, True, Saved.WriteTime + 1 ) );
  Assert.AreEqual( TSavedFileChange.sfcTooOld, Saved.Judge( 11000, True, Saved.WriteTime ) );
  Assert.AreEqual( TSavedFileChange.sfcTooOld, Saved.Judge( 11000, False, 0 ), 'too old, deleted' );
  Assert.AreEqual( TSavedFileChange.sfcDeleted, Saved.Judge( 10999, False, 0 ), 'deleted' );
end;

procedure TTestExternalChangeQueue.TestForcedSurvivesAMissingFile;
begin
  FQueue.NoteMissing( 'C:\A\Unit1.pas', True, 1000 );
  FQueue.Add( 'c:\a\unit1.pas', False, False, True, 1100 );
  Assert.IsTrue( FQueue.Take( 1200 )[ 0 ].Forced, 'back' );
  FQueue.Add( 'C:\A\Unit1.pas', False, False, True, 1300 );
  Assert.IsFalse( FQueue.Take( 1400 )[ 0 ].Forced, 'only the first change' );
  FQueue.NoteMissing( 'C:\A\Unit2.pas', False, 1000 );
  FQueue.Add( 'C:\A\Unit2.pas', False, False, True, 1100 );
  Assert.IsFalse( FQueue.Take( 1200 )[ 0 ].Forced, 'it had no mark' );
end;

procedure TTestExternalChangeQueue.Setup;
begin
  FQueue            := TExternalChangeQueue.Create;
end;

procedure TTestExternalChangeQueue.TearDown;
begin
  FQueue.Free;
  FQueue            := nil;
end;

procedure TTestExternalChangeQueue.TestSourceChangeInGraceIsHeld;
begin
  FQueue.ProjectOpened( 10000, 3000 );
  FQueue.Add( 'C:\A\Unit1.pas', False, False, True, 11000 );
  Assert.AreEqual( Cardinal( 2000 ), FQueue.DelayMs( 11000, 200 ), 'wait for the grace period' );
  Assert.AreEqual( 0, Length( FQueue.Take( 12999 ) ), 'not before it ends' );
  Assert.AreEqual( Cardinal( 200 ), FQueue.DelayMs( 12999, 200 ), 'never less than the debounce' );
  var Changes       := FQueue.Take( 13000 );
  Assert.AreEqual( 1, Length( Changes ), 'handed out once it ends' );
  Assert.AreEqual( 'C:\A\Unit1.pas', Changes[ 0 ].FileName );
  Assert.IsFalse( Changes[ 0 ].ReportOnly, 'a source file is reloaded' );
  Assert.AreEqual( 0, Length( FQueue.Take( 13001 ) ), 'handed out once' );
end;

procedure TTestExternalChangeQueue.TestWaitingChangeSurvivesNewGrace;
begin
  FQueue.Add( 'C:\A\Unit1.pas', False, True, True, 1000 );
  FQueue.ProjectOpened( 1100, 3000 );
  Assert.AreEqual( 0, Length( FQueue.Take( 1200 ) ), 'held' );
  var Changes       := FQueue.Take( 4100 );
  Assert.AreEqual( 1, Length( Changes ), 'kept' );
  Assert.IsTrue( Changes[ 0 ].Forced, 'with its mark' );
end;

procedure TTestExternalChangeQueue.TestSourceChangeDuringCompileIsHeld;
begin
  FQueue.Compiling  := True;
  FQueue.Add( 'C:\A\Unit1.pas', False, False, True, 1000 );
  Assert.AreEqual( Cardinal( 0 ), FQueue.DelayMs( 1000, 200 ), 'no timer while compiling' );
  Assert.AreEqual( 0, Length( FQueue.Take( 99999 ) ), 'held while compiling' );
  FQueue.Compiling  := False;
  Assert.AreEqual( Cardinal( 200 ), FQueue.DelayMs( 99999, 200 ) );
  var Changes       := FQueue.Take( 99999 );
  Assert.AreEqual( 1, Length( Changes ), 'handed out after it' );
  Assert.IsFalse( Changes[ 0 ].ReportOnly );
end;

procedure TTestExternalChangeQueue.TestCompileThatNeverCameIsGivenUp;
begin
  Assert.IsFalse( FQueue.GiveUpCompile( False ), 'none announced' );
  FQueue.Compiling  := True;
  FQueue.Add( 'C:\P\Unit1.pas', False, False, True, 0 );
  Assert.IsFalse( FQueue.GiveUpCompile( False ), 'about to start, perhaps' );
  Assert.IsFalse( FQueue.GiveUpCompile( True ), 'running' );
  Assert.IsFalse( FQueue.GiveUpCompile( False ), 'the count starts again' );
  FQueue.Compiling  := True;
  Assert.IsFalse( FQueue.GiveUpCompile( False ), 'a new one was announced' );
  Assert.IsTrue( FQueue.GiveUpCompile( False ), 'none came' );
  Assert.IsFalse( FQueue.Compiling );
  Assert.AreEqual( 1, Integer( Length( FQueue.Take( 10000 ) ) ) );
end;

procedure TTestExternalChangeQueue.TestProjectFileIsReportedNotReloaded;
begin
  FQueue.ProjectOpened( 1000, 500 );
  FQueue.Add( 'C:\A\Opened.dproj', True, False, True, 1100 );
  FQueue.Compiling  := True;
  FQueue.Add( 'C:\A\Built.dproj', True, False, True, 5000 );
  FQueue.Compiling  := False;
  FQueue.Add( 'C:\A\Outside.dproj', True, False, True, 6000 );
  var Changes       := FQueue.Take( 7000 );
  Assert.AreEqual( 3, Length( Changes ) );
  Assert.AreEqual( 'C:\A\Built.dproj', Changes[ 0 ].FileName, 'in name order' );
  Assert.IsTrue( Changes[ 0 ].ReportOnly, 'written during a compile' );
  Assert.IsTrue( Changes[ 1 ].ReportOnly, 'written while opening' );
  Assert.IsFalse( Changes[ 2 ].ReportOnly, 'written at another time' );
end;

procedure TTestExternalChangeQueue.TestSameFileIsMerged;
begin
  FQueue.Add( 'C:\A\P.dproj', True, True, False, 1000 );
  FQueue.Compiling  := True;
  FQueue.Add( 'c:\a\p.DPROJ', True, False, True, 1001 );
  FQueue.Compiling  := False;
  var Changes       := FQueue.Take( 2000 );
  Assert.AreEqual( 1, Length( Changes ), 'one file' );
  Assert.IsTrue( Changes[ 0 ].Forced, 'forced by the first' );
  Assert.IsTrue( Changes[ 0 ].Certain, 'named by the second' );
  Assert.IsFalse( Changes[ 0 ].ReportOnly, 'the first is to be reloaded' );
end;

procedure TTestExternalChangeQueue.TestUncertainChangeIsDescribedAsUncertain;
begin
  FQueue.Compiling  := True;
  FQueue.Add( 'C:\A\A.dproj', True, False, False, 1000 );
  FQueue.Add( 'C:\A\B.dproj', True, False, True, 1000 );
  FQueue.Compiling  := False;
  var Changes       := FQueue.Take( 1000 );
  Assert.AreEqual( 2, Length( Changes ) );
  Assert.IsTrue( Changes[ 0 ].ReportOnly, 'reported, not reloaded' );
  Assert.AreEqual( 'C:\A\A.dproj may have changed on disk', Changes[ 0 ].Described );
  Assert.AreEqual( 'C:\A\B.dproj changed on disk', Changes[ 1 ].Described, 'Windows named it' );
end;

procedure TTestExternalChangeQueue.TestClear;
begin
  FQueue.Add( 'C:\A\Unit1.pas', False, False, True, 1000 );
  FQueue.Clear;
  Assert.AreEqual( Cardinal( 0 ), FQueue.DelayMs( 1000, 200 ) );
  Assert.AreEqual( 0, Length( FQueue.Take( 2000 ) ) );
end;

procedure TTestExternalChangeQueue.TestFoldersNoLongerUsed;
begin
  var Watched       := TStringList.Create( dupIgnore, True, False );
  var Used          := TStringList.Create( dupIgnore, True, False );
  try
    Watched.AddStrings( [ 'C:\P', 'C:\Old', 'D:\Shared' ] );
    Used.AddStrings( [ 'c:\p', 'd:\SHARED', 'E:\New' ] );
    Assert.AreEqual( 'C:\Old', string.Join( ';', FoldersNoLongerUsed( Watched, Used ) ) );
    Used.Add( 'C:\Old' );
    Assert.AreEqual( 0, Integer( Length( FoldersNoLongerUsed( Watched, Used ) ) ) );
  finally
    Used.Free;
    Watched.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestExternalChangeQueue );

end.
