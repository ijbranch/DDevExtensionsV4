{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestVisualFormsCoreDUnitX;

/// <summary>Tests for <c>VisualFormsCore</c>: the picture cache on real files in a temporary folder, and the window's
/// list, search and layout rules.</summary>

interface

uses
  DUnitX.TestFramework, VisualFormsCore;

type
  /// <summary>The picture cache.</summary>
  [ TestFixture ]
  TTestVisualFormCache = class
  private
    /// <summary>This test's own temporary folder.</summary>
    FRoot: string;
    /// <summary>The cache under test, in a folder below <see cref="FRoot"/>.</summary>
    FCache: TVisualFormCache;
    /// <summary>Writes a form file and a stand-in for its picture, and records the picture.</summary>
    /// <param name="AName">The form file's name below the test's folder, without extension.</param>
    /// <param name="AReplacement">Record it as a picture the user chose.</param>
    /// <returns>The form file.</returns>
    function AddForm( const AName: string; const AReplacement: Boolean = False ): string;
  public
    /// <summary>Makes the folder and an empty cache.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the cache and deletes the folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves two units of one name in different folders get a picture each ( XE Plus Pack shared one ), and
    /// that one file written in another case or through <c>..</c> keeps one picture.</summary>
    [ Test ]
    procedure PictureFile_SameNameOtherFolder_Differs;
    /// <summary>Proves every recorded field, a name outside ANSI included, reads back in a second cache object, as after
    /// an IDE restart, and that storing a form again replaces its record.</summary>
    [ Test ]
    procedure Store_ReadBackByAnotherInstance;
    /// <summary>Proves a change reads the index first, so a form the other IDE stored meanwhile is not lost.</summary>
    [ Test ]
    procedure Store_KeepsWhatAnotherInstanceStored;
    /// <summary>Proves a picture is current only while it is recorded, its file exists and the form file has the date it
    /// was taken from, and that a deleted form file makes it out of date.</summary>
    [ Test ]
    procedure IsCurrent_FollowsTheFormFile;
    /// <summary>Proves a picture the user chose stays current when the form changes.</summary>
    [ Test ]
    procedure IsCurrent_ReplacementOutlivesChanges;
    /// <summary>Proves a removed form loses its record and its picture and no other form does, and that an unknown form
    /// is passed over.</summary>
    [ Test ]
    procedure Remove_TakesRecordAndPicture;
    /// <summary>Proves a rename moves the record and the picture, replaces what was recorded under the new name without
    /// touching a third form, and that a change of case alone keeps the picture.</summary>
    [ Test ]
    procedure Rename_MovesRecordAndPicture;
    /// <summary>Proves a rename Windows refuses raises and leaves the old picture and its record as they were.</summary>
    [ Test ]
    procedure Rename_Refused_KeepsThePicture;
    /// <summary>Proves a rename whose index cannot be written raises, gives the old form its picture back, and leaves the
    /// form recorded under the new name without one: never with the wrong one.</summary>
    [ Test ]
    procedure Rename_IndexRefused_NoFormGetsAnothersPicture;
    /// <summary>Proves a form renamed while it has no picture does not take over one left at its new name.</summary>
    [ Test ]
    procedure Rename_WithoutPicture_AdoptsNone;
    /// <summary>Proves a renamed unit's form takes its picture with it, the one the user chose too:  before, nothing
    /// called for it, and the picture stayed behind under the old name.</summary>
    [ Test ]
    procedure Tidy_RenamedUnitKeepsItsPicture;
    /// <summary>Proves two forms of the old one's name are not guessed between:  neither gets the picture.</summary>
    [ Test ]
    procedure Tidy_TwoOfTheNameGetNone;
    /// <summary>Proves only what can be taken again is deleted:  the own picture of a form file that is gone goes, while a
    /// chosen one, that of a form only taken out of the project, and that of a folder that is away all stay.</summary>
    [ Test ]
    procedure Tidy_DropsOnlyWhatCanBeTakenAgain;
    /// <summary>Proves many pictures are stored together, and that one without a name or with an impossible path
    /// refuses them all.</summary>
    [ Test ]
    procedure Store_ManyTogether;
    /// <summary>Proves a record that could not be written is not kept in memory either:  the window would show it as
    /// stored, and a form with a picture of its own would count as one the user chose.</summary>
    [ Test ]
    procedure Store_IndexHeld_KeepsTheRecord;
    /// <summary>Proves a new picture takes the old one's place, and that nothing else is left in the folder.</summary>
    [ Test ]
    procedure StorePicture_ReplacesTheOldOne;
    /// <summary>Proves the picture that was there comes back when the new one cannot be recorded:  one the user chose
    /// cannot be taken again.  A form that had none gets none, and nothing else is left in the folder.</summary>
    [ Test ]
    procedure StorePicture_IndexHeld_PutsTheOldOneBack;
    /// <summary>Proves the old picture still comes back when another program holds the new one for a moment, as a virus
    /// scanner does with a file just written.</summary>
    [ Test ]
    procedure StorePicture_PictureHeldForAMoment_PutsTheOldOneBack;
    /// <summary>Proves that when the new picture stays held, the old one is kept beside it and the message says where: it
    /// is the only copy.</summary>
    [ Test ]
    procedure StorePicture_PictureStaysHeld_SaysWhereTheOldOneIs;
    /// <summary>Proves the old picture and its record stay when the new one cannot be written.</summary>
    [ Test ]
    procedure StorePicture_NotWritten_KeepsTheOldOne;
    /// <summary>Proves an index another program holds raises and leaves what was read before.</summary>
    [ Test ]
    procedure Refresh_IndexHeld_KeepsWhatWasRead;
    /// <summary>Proves a folder that cannot be made is refused with the documented exception.</summary>
    [ Test ]
    procedure PrepareFolder_Impossible_Raises;
    /// <summary>Proves only the chosen pictures are cleared, files included, and that they are counted.</summary>
    [ Test ]
    procedure ClearReplacements_LeavesCaptures;
    /// <summary>Proves Remove Visual Forms' clear deletes every recorded picture and the index, counts them, leaves a file
    /// it did not write ( and so the folder ), and removes the folder once nothing else is in it.</summary>
    [ Test ]
    procedure Clear_TakesItsOwnFilesOnly;
    /// <summary>Proves the index goes first:  when it is held nothing is deleted, and when a picture is held the index
    /// and every other picture are still deleted, and the error counts what was left.</summary>
    [ Test ]
    procedure Clear_PictureHeld_DeletesTheRest;
    /// <summary>Proves the counts the window's menu is enabled by follow what is stored and cleared.</summary>
    [ Test ]
    procedure Counts_FollowTheIndex;
    /// <summary>Proves clearing the replacements writes the index first:  when it cannot be written nothing changes, and a
    /// chosen picture that is held leaves no record naming it.</summary>
    [ Test ]
    procedure ClearReplacements_IndexFirst;
    /// <summary>Proves an index that is not UTF-8 opens as an empty cache that can be stored to, and that an entry of an
    /// unknown kind or with a path no file can have is passed over on its own.</summary>
    [ Test ]
    procedure Refresh_DamagedIndex_IsEmpty;
    /// <summary>Proves a folder without a full path is refused: it would follow the IDE's current folder.</summary>
    [ Test ]
    procedure Create_WithoutFullPath_Raises;
    /// <summary>Proves two projects of one name in different folders get a folder each, and that an empty root or project
    /// is refused.</summary>
    [ Test ]
    procedure ProjectCacheFolder_OnePerProject;
  end;

  /// <summary>Which forms are shown, what typing finds, and the sizes.</summary>
  [ TestFixture ]
  TTestVisualFormRules = class
  public
    /// <summary>Proves the text ( in the form's or the unit's name, case ignored ), the kind and the open-only condition
    /// each hide a form on their own.</summary>
    [ Test ]
    procedure Filter_EachConditionAlone;
    /// <summary>Proves the forms come by name, case ignored, and two of one name by file, whatever the project's order.
    /// </summary>
    [ Test ]
    procedure FormsToShow_ByNameThenFile;
    /// <summary>Proves typing finds the first name that starts with the text, not one that only contains it, also beyond
    /// 50 characters ( XE Plus Pack cut names there ), and finds nothing for no text or no match.</summary>
    [ Test ]
    procedure TryFindTyped_FirstStartingWith;
    /// <summary>Proves the number to a row for each layout, at least one in a window narrower than a thumbnail or without
    /// forms, and that a row or cell of nothing is refused.</summary>
    [ Test ]
    procedure ThumbColumns_EachLayout;
    /// <summary>Proves the stored settings are brought into range one by one ( a hand-edited settings file cannot give
    /// the window a size, step or row it cannot use ), that a zoomed-out height below the page's lowest is kept, and
    /// that a layout out of the type's range falls back to fitting the width.</summary>
    [ Test ]
    procedure Look_Make_BringsEachIntoRange;
    /// <summary>Proves an empty folder ( the default ), a drive path and a share path are taken, and that a relative
    /// path, a drive without its backslash, a bare share name, a stray colon, a wildcard, a device and the long-path form
    /// are refused with a reason, the last two by name ( the long form would otherwise be called a bad character ).
    /// </summary>
    [ Test ]
    procedure PictureFolderProblem_TakesOnlyWholePaths;
    /// <summary>Proves the default is used for an empty setting, a chosen folder loses its spaces and trailing
    /// backslash ( a drive root keeps it ), and that a setting that cannot be used, or no default, raises rather than keeping pictures somewhere
    /// unexpected.</summary>
    [ Test ]
    procedure PictureFolder_DefaultOrChosen;
    /// <summary>Proves a printed picture comes out at its real size ( 96 of its pixels to an inch, each way at its own
    /// resolution ) and centred, is shrunk with its proportions kept when that is too wide or too tall for the room below
    /// the title, is never enlarged, and that no room ( a title as tall as the page, on a page that does not start at the
    /// top ), no printer resolution either way or an empty picture raises rather than print nothing.</summary>
    [ Test ]
    procedure PrintPlacement_RealSizeOrShrunk;
    /// <summary>Proves one step in and one out returns to the same size, proportions are kept, the size stops at both
    /// limits, and a step of nothing is refused.</summary>
    [ Test ]
    procedure ZoomedThumb_InThenOut_AndLimits;
    /// <summary>Proves the status bar's words for each picture state, the time in the user's own format, and that a
    /// state outside the four is refused rather than shown as something.</summary>
    [ Test ]
    procedure PictureStateText_EachState;
    /// <summary>Proves an answer to the question after a save holds for that save only, whatever the file name's case:  a
    /// later save or another form is asked about, a Yes is kept as well as a No ( so a capture that fails is not asked
    /// about again every second ), only the last answer is kept, and Clear forgets every one.</summary>
    [ Test ]
    procedure SaveAnswers_OnceASave;
    /// <summary>Proves an index that cannot be read is tried again at once twice, since another IDE holds it only for a
    /// moment, that the user is told at the third failure in a row and not again, and that from then on it is left alone
    /// for half a minute at a time; and that Reset starts all of that afresh.</summary>
    [ Test ]
    procedure IndexRetry_ToldOnceThenSlow;
    /// <summary>Proves a form named by its project waits for its file only while neither a .dfm nor an .fmx is there, and
    /// that the first save of one of several is noticed, so it is listed without the user asking.</summary>
    [ Test ]
    procedure FormFile_FirstSaveIsNoticed;
    /// <summary>Proves the note for a form with changes not saved promises a picture by itself only where one follows:
    /// not with the window hidden or the option off, not for a picture the user chose, and with a question when the
    /// options ask first and there is a picture already.</summary>
    [ Test ]
    procedure AfterSaveText_SaysWhatFollows;
    /// <summary>Proves the note of Capture All names every form it left out, in the order met and without folders, in one
    /// text with what to do; and that it is refused when there is none to name.</summary>
    [ Test ]
    procedure LeftOutText_NamesEveryForm;
    /// <summary>Proves each form kind's words for the tips, and that a kind outside the three is refused.</summary>
    [ Test ]
    procedure KindText_EachKind;
    /// <summary>Proves the caption puts the project's name, without folder or extension, in front of the window's name
    /// when it is wanted, and is the window's name alone when it is not or there is no project.</summary>
    [ Test ]
    procedure WindowCaption_NamesTheProject;
    /// <summary>Proves each Messages setting lets through exactly the notes it names:  none, problems only, or problems
    /// and activity; and that a value outside them is refused, not taken as one of them.</summary>
    [ Test ]
    procedure NoteWanted_EachSetting;
    /// <summary>Proves the larger picture goes below and right of the cursor, flips to the other side at the right and
    /// bottom edges, stays inside a work area that does not start at 0, and shows its top left corner when larger than
    /// the work area; and that an empty size is refused.</summary>
    [ Test ]
    procedure PreviewPlacement_StaysOnScreen;
    /// <summary>Proves a picture is shrunk by its tighter side, a small one is left alone, a sliver keeps one pixel, and
    /// a size without area is refused.</summary>
    [ Test ]
    procedure FittedSize_ShrinksNeverEnlarges;
    /// <summary>Proves a project's design class gives the kind, whatever its case, and that none is a form.</summary>
    [ Test ]
    procedure KindOfDesignClass_KnowsFramesAndDataModules;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.SysUtils, System.Types;

/// <summary>A form for the list tests.</summary>
/// <param name="AFile">The form file.</param>
/// <param name="AName">The form's name.</param>
/// <param name="AKind">Its kind.</param>
/// <param name="AOpen">Whether it is open.</param>
/// <returns>The form.</returns>
function MakeForm( const AFile, AName: string; const AKind: TVisualFormKind = vfkForm; const AOpen: Boolean = False ): TVisualForm;
begin
  Result.FormFile   := AFile;
  Result.FormName   := AName;
  Result.Kind       := AKind;
  Result.IsOpen     := AOpen;
end;

{ TTestVisualFormCache }

procedure TTestVisualFormCache.Setup;
begin
  FRoot             := TPath.Combine( TPath.GetTempPath, 'VisualForms-' + TGUID.NewGuid.ToString );
  ForceDirectories( FRoot );
  FCache            := TVisualFormCache.Create( TPath.Combine( FRoot, 'cache' ) );
end;

procedure TTestVisualFormCache.TearDown;
begin
  FreeAndNil( FCache );
  TDirectory.Delete( FRoot, True );
  FRoot             := ''; // else the leak check charges it to the first test
end;

function TTestVisualFormCache.AddForm( const AName: string; const AReplacement: Boolean ): string;
var
  rPicture: TVisualFormPicture;
begin
  Result            := TPath.Combine( FRoot, AName + '.dfm' );
  TFile.WriteAllText( Result, 'object ' + AName );
  rPicture.FormFile := Result;
  rPicture.FormName := AName + 'Form';
  rPicture.Kind     := vfkForm;
  Assert.IsTrue( TryGetFormStamp( Result, rPicture.Stamp ), 'The form file has a date' );
  rPicture.IsReplacement := AReplacement;
  FCache.PrepareFolder;
  TFile.WriteAllText( FCache.PictureFile( Result ), 'picture of ' + AName );
  FCache.Store( [ rPicture ] );
end;

procedure TTestVisualFormCache.PictureFile_SameNameOtherFolder_Differs;
begin
  var sFile         := FCache.PictureFile( 'C:\A\Main.dfm' );
  Assert.AreNotEqual( sFile, FCache.PictureFile( 'C:\B\Main.dfm' ), 'Another folder' );
  Assert.IsTrue( SameText( sFile, FCache.PictureFile( 'c:\a\MAIN.DFM' ) ), 'Another case' );
  Assert.AreEqual( sFile, FCache.PictureFile( 'C:\B\..\A\Main.dfm' ), 'Through ..' );
  Assert.AreEqual( FCache.Folder, ExtractFileDir( sFile ), 'In the cache folder' );
end;

procedure TTestVisualFormCache.Store_ReadBackByAnotherInstance;
var
  rPicture, rRead: TVisualFormPicture;
begin
  rPicture.FormFile := TPath.Combine( FRoot, 'Pr'#$00FC'fung'#$4E2D'.dfm' );
  rPicture.FormName := 'Pr'#$00FC'fung'#$4E2D;
  rPicture.Kind     := vfkDataModule;
  rPicture.Stamp    := 133444736000000001;
  rPicture.IsReplacement := True;
  FCache.Store( [ rPicture ] );
  var Other         := TVisualFormCache.Create( FCache.Folder );
  try
    Assert.IsTrue( Other.TryGetPicture( rPicture.FormFile, rRead ), 'Found' );
    Assert.AreEqual( rPicture.FormFile, rRead.FormFile );
    Assert.AreEqual( rPicture.FormName, rRead.FormName );
    Assert.AreEqual( vfkDataModule, rRead.Kind );
    Assert.AreEqual( rPicture.Stamp, rRead.Stamp );
    Assert.IsTrue( rRead.IsReplacement, 'Replacement' );
    rPicture.Kind   := vfkFrame;
    rPicture.IsReplacement := False;
    FCache.Store( [ rPicture ] );
    Other.Refresh;
    Assert.IsTrue( Other.TryGetPicture( rPicture.FormFile, rRead ), 'Found again' );
    Assert.AreEqual( vfkFrame, rRead.Kind );
    Assert.IsFalse( rRead.IsReplacement, 'No longer a replacement' );
  finally
    Other.Free;
  end;
end;

procedure TTestVisualFormCache.Store_KeepsWhatAnotherInstanceStored;
var
  rPicture: TVisualFormPicture;
begin
  var Other         := TVisualFormCache.Create( FCache.Folder );
  try
    var sFirst      := AddForm( 'First' );
    rPicture        := Default( TVisualFormPicture );
    rPicture.FormFile := TPath.Combine( FRoot, 'Second.dfm' );
    rPicture.FormName := 'Second';
    Other.Store( [ rPicture ] );
    FCache.Refresh;
    Assert.IsTrue( FCache.TryGetPicture( sFirst, rPicture ), 'The first is kept' );
    Assert.IsTrue( FCache.TryGetPicture( TPath.Combine( FRoot, 'Second.dfm' ), rPicture ), 'The second is there' );
  finally
    Other.Free;
  end;
end;

procedure TTestVisualFormCache.IsCurrent_FollowsTheFormFile;
begin
  var sForm         := AddForm( 'Main' );
  Assert.IsTrue( FCache.IsCurrent( sForm ), 'Just taken' );
  Assert.IsFalse( FCache.IsCurrent( TPath.Combine( FRoot, 'Other.dfm' ) ), 'Never taken' );
  var dTaken        := TFile.GetLastWriteTimeUtc( sForm );
  TFile.SetLastWriteTimeUtc( sForm, dTaken + 1 );
  Assert.IsFalse( FCache.IsCurrent( sForm ), 'The form is newer' );
  TFile.SetLastWriteTimeUtc( sForm, dTaken - 1 );
  Assert.IsFalse( FCache.IsCurrent( sForm ), 'An older form was put back' );
  sForm             := AddForm( 'Main' );
  TFile.Delete( FCache.PictureFile( sForm ) );
  Assert.IsFalse( FCache.IsCurrent( sForm ), 'The picture is gone' );
  sForm             := AddForm( 'Main' );
  TFile.Delete( sForm );
  Assert.IsFalse( FCache.IsCurrent( sForm ), 'The form is gone' );
end;

procedure TTestVisualFormCache.IsCurrent_ReplacementOutlivesChanges;
begin
  var sForm         := AddForm( 'Main', True );
  TFile.SetLastWriteTimeUtc( sForm, TFile.GetLastWriteTimeUtc( sForm ) + 1 );
  Assert.IsTrue( FCache.IsCurrent( sForm ) );
end;

procedure TTestVisualFormCache.Remove_TakesRecordAndPicture;
var
  rPicture: TVisualFormPicture;
begin
  var sGone         := AddForm( 'Gone' );
  var sKept         := AddForm( 'Kept' );
  FCache.Remove( sGone );
  FCache.Remove( TPath.Combine( FRoot, 'Unknown.dfm' ) );
  Assert.IsFalse( FCache.TryGetPicture( sGone, rPicture ), 'Record' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sGone ) ), 'Picture' );
  Assert.IsTrue( FCache.IsCurrent( sKept ), 'The other form' );
end;

procedure TTestVisualFormCache.Rename_MovesRecordAndPicture;
var
  rPicture: TVisualFormPicture;
begin
  var sTarget       := AddForm( 'Target' );
  var sOld          := AddForm( 'Old' );
  var sThird        := AddForm( 'Third' );
  FCache.Rename( sOld, sTarget );
  Assert.IsFalse( FCache.TryGetPicture( sOld, rPicture ), 'The old record' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sOld ) ), 'The old picture' );
  Assert.IsTrue( FCache.TryGetPicture( sTarget, rPicture ), 'The new record' );
  Assert.AreEqual( 'OldForm', rPicture.FormName );
  Assert.AreEqual( 'picture of Old', TFile.ReadAllText( FCache.PictureFile( sTarget ) ) );
  Assert.IsTrue( FCache.TryGetPicture( sThird, rPicture ), 'The third record' );
  Assert.AreEqual( 'ThirdForm', rPicture.FormName );
  FCache.Rename( sTarget, TPath.Combine( FRoot, 'TARGET.dfm' ) );
  Assert.IsTrue( FCache.TryGetPicture( sTarget, rPicture ), 'Case alone: record' );
  Assert.AreEqual( 'TARGET.dfm', ExtractFileName( rPicture.FormFile ), False );
  Assert.AreEqual( 'picture of Old', TFile.ReadAllText( FCache.PictureFile( sTarget ) ), 'Case alone: picture' );
end;

procedure TTestVisualFormCache.Rename_Refused_KeepsThePicture;
var
  rPicture: TVisualFormPicture;
begin
  var sOld          := AddForm( 'Old' );
  var sNew          := TPath.Combine( FRoot, 'New.dfm' );
  ForceDirectories( FCache.PictureFile( sNew ) ); // a folder there cannot be replaced
  Assert.WillRaise(
    procedure
    begin
      FCache.Rename( sOld, sNew );
    end, EOSError );
  FCache.Refresh;
  Assert.IsTrue( FCache.TryGetPicture( sOld, rPicture ), 'Record' );
  Assert.AreEqual( 'picture of Old', TFile.ReadAllText( FCache.PictureFile( sOld ) ) );
end;

procedure TTestVisualFormCache.Rename_IndexRefused_NoFormGetsAnothersPicture;
begin
  var sNew          := AddForm( 'New' );
  var sOld          := AddForm( 'Old', True );
  var sIndex        := TPath.Combine( FCache.Folder, 'index.ini' );
  FileSetReadOnly( sIndex, True );
  try
    Assert.WillRaise(
      procedure
      begin
        FCache.Rename( sOld, sNew );
      end, EInOutError, 'A recorded new name' );
    Assert.WillRaise(
      procedure
      begin
        FCache.Rename( sOld, TPath.Combine( FRoot, 'Fresh.dfm' ) );
      end, EInOutError, 'A new name not recorded' );
  finally
    FileSetReadOnly( sIndex, False );
  end;
  FCache.Refresh;
  Assert.IsTrue( FCache.IsCurrent( sOld ), 'The old form is as it was' );
  Assert.AreEqual( 'picture of Old', TFile.ReadAllText( FCache.PictureFile( sOld ) ) );
  Assert.IsTrue( not FCache.IsCurrent( sNew ) or ( TFile.ReadAllText( FCache.PictureFile( sNew ) ) = 'picture of New' ),
    'The other form has its own picture or none' );
end;

procedure TTestVisualFormCache.Rename_WithoutPicture_AdoptsNone;
begin
  var sOld          := AddForm( 'Old' );
  TFile.Delete( FCache.PictureFile( sOld ) );
  var sNew          := TPath.Combine( FRoot, 'New.dfm' );
  TFile.WriteAllText( FCache.PictureFile( sNew ), 'picture of another' );
  TFile.Move( sOld, sNew );
  FCache.Rename( sOld, sNew );
  Assert.IsFalse( FCache.IsCurrent( sNew ) );
end;

/// <summary>A form as the project lists it.</summary>
/// <param name="AFormFile">Its file.</param>
/// <param name="AFormName">Its name.</param>
/// <returns>The form.</returns>
function Listed( const AFormFile, AFormName: string ): TVisualForm;
begin
  Result            := Default( TVisualForm );
  Result.FormFile   := AFormFile;
  Result.FormName   := AFormName;
end;

procedure TTestVisualFormCache.Tidy_RenamedUnitKeepsItsPicture;
var
  rPicture: TVisualFormPicture;
begin
  var sOld          := AddForm( 'Old', True );
  var sOther        := AddForm( 'Other' );
  var sNew          := TPath.Combine( FRoot, 'New.dfm' );
  TFile.Move( sOld, sNew );
  FCache.Tidy( [ Listed( sOther, 'OtherForm' ), Listed( sNew, 'OldForm' ) ] );
  Assert.IsFalse( FCache.TryGetPicture( sOld, rPicture ), 'Nothing is left under the old name' );
  Assert.IsTrue( FCache.TryGetPicture( sNew, rPicture ), 'The new name has the record' );
  Assert.IsTrue( rPicture.IsReplacement, 'Still the one the user chose' );
  Assert.AreEqual( 'picture of Old', TFile.ReadAllText( FCache.PictureFile( sNew ) ) );
  Assert.IsTrue( FCache.IsCurrent( sOther ), 'The other form' );
end;

procedure TTestVisualFormCache.Tidy_TwoOfTheNameGetNone;
var
  rPicture: TVisualFormPicture;
begin
  var sOld          := AddForm( 'Old', True );
  TFile.Delete( sOld );
  var sOne          := TPath.Combine( FRoot, 'One.dfm' );
  var sTwo          := TPath.Combine( FRoot, 'Two.dfm' );
  FCache.Tidy( [ Listed( sOne, 'OldForm' ), Listed( sTwo, 'OldForm' ) ] );
  Assert.IsFalse( FCache.TryGetPicture( sOne, rPicture ), 'One' );
  Assert.IsFalse( FCache.TryGetPicture( sTwo, rPicture ), 'Two' );
  Assert.IsTrue( FCache.TryGetPicture( sOld, rPicture ), 'A chosen picture is not lost' );
  // One form of the name, but in another folder: a chosen picture would stay on the wrong form for good
  var sElsewhere    := TPath.Combine( FRoot, 'Sub\One.dfm' );
  FCache.Tidy( [ Listed( sElsewhere, 'OldForm' ) ] );
  Assert.IsFalse( FCache.TryGetPicture( sElsewhere, rPicture ), 'Another folder' );
  Assert.IsTrue( FCache.TryGetPicture( sOld, rPicture ), 'Still kept' );
end;

procedure TTestVisualFormCache.Tidy_DropsOnlyWhatCanBeTakenAgain;
var
  rPicture: TVisualFormPicture;
begin
  var sGone         := AddForm( 'Gone' );
  var sChosen       := AddForm( 'Chosen', True );
  var sOutside      := AddForm( 'Outside' );
  var sAway         := AddForm( 'Away' );
  TFile.Delete( sGone );
  TFile.Delete( sChosen );
  FCache.Rename( sAway, TPath.Combine( FRoot, 'NoFolder\Away.dfm' ) );
  sAway             := TPath.Combine( FRoot, 'NoFolder\Away.dfm' );
  FCache.Tidy( nil );
  Assert.IsFalse( FCache.TryGetPicture( sGone, rPicture ), 'The deleted form''s record' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sGone ) ), 'The deleted form''s picture' );
  Assert.IsTrue( FCache.TryGetPicture( sChosen, rPicture ), 'The chosen picture' );
  Assert.IsTrue( FCache.TryGetPicture( sOutside, rPicture ), 'The form not in the project' );
  Assert.IsTrue( FCache.TryGetPicture( sAway, rPicture ), 'The folder that is away' );
end;

procedure TTestVisualFormCache.Store_ManyTogether;
var
  aPictures: TArray<TVisualFormPicture>;
  rPicture: TVisualFormPicture;
begin
  SetLength( aPictures, 3 );
  for var iPicture := 0 to High( aPictures ) do
  begin
    aPictures[ iPicture ] := Default( TVisualFormPicture );
    aPictures[ iPicture ].FormFile := TPath.Combine( FRoot, 'F' + IntToStr( iPicture ) + '.dfm' );
    aPictures[ iPicture ].FormName := 'F' + IntToStr( iPicture );
  end;
  aPictures[ 2 ].FormName := '';
  Assert.WillRaise(
    procedure
    begin
      FCache.Store( aPictures );
    end, EArgumentException );
  Assert.IsFalse( FCache.TryGetPicture( aPictures[ 0 ].FormFile, rPicture ), 'None of them' );
  aPictures[ 2 ].FormName := 'F2';
  aPictures[ 2 ].FormFile := 'C:\a|b.dfm';
  Assert.WillRaiseDescendant(
    procedure
    begin
      FCache.Store( aPictures );
    end, EArgumentException, 'A path no file can have' );
  Assert.IsFalse( FCache.TryGetPicture( aPictures[ 0 ].FormFile, rPicture ), 'Still none of them' );
  aPictures[ 2 ].FormFile := TPath.Combine( FRoot, 'F2.dfm' );
  FCache.Store( aPictures );
  FCache.Refresh;
  for var rStored in aPictures do
  begin
    Assert.IsTrue( FCache.TryGetPicture( rStored.FormFile, rPicture ), rStored.FormName );
    Assert.AreEqual( rStored.FormName, rPicture.FormName );
  end;
end;

procedure TTestVisualFormCache.Store_IndexHeld_KeepsTheRecord;
var
  rPicture: TVisualFormPicture;
begin
  var sForm         := AddForm( 'Main' );
  var rNew          := Default( TVisualFormPicture );
  rNew.FormFile     := sForm;
  rNew.FormName     := 'Other';
  rNew.IsReplacement := True;
  var oIndex        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareDenyWrite );
  try
    Assert.WillRaise(
      procedure
      begin
        FCache.Store( [ rNew ] );
      end, EInOutError, 'The index cannot be written' );
  finally
    oIndex.Free;
  end;
  Assert.IsTrue( FCache.TryGetPicture( sForm, rPicture ), 'Still recorded' );
  Assert.AreEqual( 'MainForm', rPicture.FormName, 'As it was' );
  Assert.IsFalse( rPicture.IsReplacement, 'Not as one the user chose' );
end;

procedure TTestVisualFormCache.StorePicture_ReplacesTheOldOne;
var
  rPicture: TVisualFormPicture;
begin
  var sForm         := AddForm( 'Main', True );
  Assert.IsTrue( FCache.TryGetPicture( sForm, rPicture ) );
  rPicture.IsReplacement := False;
  FCache.StorePicture( rPicture,
    procedure( AFile: string )
    begin
      TFile.WriteAllText( AFile, 'the new one' );
    end );
  Assert.AreEqual( 'the new one', TFile.ReadAllText( FCache.PictureFile( sForm ) ) );
  FCache.Refresh;
  Assert.IsTrue( FCache.TryGetPicture( sForm, rPicture ), 'Recorded' );
  Assert.IsFalse( rPicture.IsReplacement, 'As the new one' );
  Assert.AreEqual<NativeInt>( 2, Length( TDirectory.GetFiles( FCache.Folder ) ), 'The index and one picture' );
end;

procedure TTestVisualFormCache.StorePicture_IndexHeld_PutsTheOldOneBack;
var
  rPicture: TVisualFormPicture;
begin
  var sForm         := AddForm( 'Main', True );
  var aForms        : TArray<string> := [ sForm, TPath.Combine( FRoot, 'Never.dfm' ) ];
  var oIndex        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareDenyWrite );
  try
    for var sFile in aForms do
    begin
      var rNew      := Default( TVisualFormPicture );
      rNew.FormFile := sFile;
      rNew.FormName := 'New';
      Assert.WillRaise(
        procedure
        begin
          FCache.StorePicture( rNew,
            procedure( AFile: string )
            begin
              TFile.WriteAllText( AFile, 'the new one' );
            end );
        end, EInOutError, 'The index cannot be written' );
    end;
  finally
    oIndex.Free;
  end;
  Assert.IsTrue( FileExists( FCache.PictureFile( sForm ) ), 'The chosen picture is there' );
  Assert.AreEqual( 'picture of Main', TFile.ReadAllText( FCache.PictureFile( sForm ) ), 'And is the old one' );
  Assert.IsTrue( FCache.TryGetPicture( sForm, rPicture ) and rPicture.IsReplacement, 'Recorded as chosen' );
  Assert.IsFalse( FileExists( FCache.PictureFile( aForms[ 1 ] ) ), 'No picture without a record' );
  Assert.AreEqual<NativeInt>( 2, Length( TDirectory.GetFiles( FCache.Folder ) ), 'The index and one picture' );
end;

procedure TTestVisualFormCache.StorePicture_PictureHeldForAMoment_PutsTheOldOneBack;
begin
  var sForm         := AddForm( 'Main', True );
  var rNew          := Default( TVisualFormPicture );
  rNew.FormFile     := sForm;
  rNew.FormName     := 'New';
  var oHeld         : TFileStream := nil;
  var oRelease      : TThread := nil;
  var oIndex        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareDenyWrite );
  try
    Assert.WillRaise(
      procedure
      begin
        FCache.StorePicture( rNew,
          procedure( AFile: string )
          begin
            TFile.WriteAllText( AFile, 'the new one' );
            oHeld   := TFileStream.Create( AFile, fmOpenRead or fmShareDenyWrite );
            // Longer than the index is tried for, so the picture is still held when the old one is to go back
            oRelease := TThread.CreateAnonymousThread(
              procedure
              begin
                Sleep( 330 );
                oHeld.Free;
              end );
            oRelease.FreeOnTerminate := False;
            oRelease.Start;
          end );
      end, EInOutError );
  finally
    oRelease.WaitFor;
    oRelease.Free;
    oIndex.Free;
  end;
  Assert.AreEqual( 'picture of Main', TFile.ReadAllText( FCache.PictureFile( sForm ) ), 'The old picture' );
  Assert.AreEqual<NativeInt>( 2, Length( TDirectory.GetFiles( FCache.Folder ) ), 'The index and one picture' );
end;

procedure TTestVisualFormCache.StorePicture_PictureStaysHeld_SaysWhereTheOldOneIs;
begin
  var sForm         := AddForm( 'Main', True );
  var rNew          := Default( TVisualFormPicture );
  rNew.FormFile     := sForm;
  rNew.FormName     := 'New';
  var sMessage      := '';
  var oHeld         : TFileStream := nil;
  var oIndex        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareDenyWrite );
  try
    try
      FCache.StorePicture( rNew,
        procedure( AFile: string )
        begin
          TFile.WriteAllText( AFile, 'the new one' );
          oHeld     := TFileStream.Create( AFile, fmOpenRead or fmShareDenyWrite );
        end );
    except
      on E: EInOutError do
        sMessage    := E.Message;
    end;
  finally
    oHeld.Free;
    oIndex.Free;
  end;
  var aKept         := TDirectory.GetFiles( FCache.Folder, '*.tmp' );
  Assert.AreEqual<NativeInt>( 1, Length( aKept ), 'The old picture is kept' );
  Assert.AreEqual( 'picture of Main', TFile.ReadAllText( aKept[ 0 ] ) );
  Assert.Contains( sMessage, aKept[ 0 ], 'And named' );
end;

procedure TTestVisualFormCache.StorePicture_NotWritten_KeepsTheOldOne;
var
  rPicture: TVisualFormPicture;
begin
  var sForm         := AddForm( 'Main', True );
  var rNew          := Default( TVisualFormPicture );
  rNew.FormFile     := sForm;
  rNew.FormName     := 'New';
  Assert.WillRaise(
    procedure
    begin
      FCache.StorePicture( rNew,
        procedure( AFile: string )
        begin
          TFile.WriteAllText( TPath.Combine( FRoot, 'no such folder\\new.png' ), 'the new one' );
        end );
    end, EDirectoryNotFoundException );
  Assert.AreEqual( 'picture of Main', TFile.ReadAllText( FCache.PictureFile( sForm ) ), 'The old picture' );
  Assert.IsTrue( FCache.TryGetPicture( sForm, rPicture ) and rPicture.IsReplacement, 'And its record' );
  Assert.AreEqual<NativeInt>( 2, Length( TDirectory.GetFiles( FCache.Folder ) ), 'Nothing else left there' );
end;

procedure TTestVisualFormCache.Refresh_IndexHeld_KeepsWhatWasRead;
begin
  var sForm         := AddForm( 'Main' );
  var Holder        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareExclusive );
  try
    Assert.WillRaise(
      procedure
      begin
        FCache.Refresh;
      end, EFOpenError );
  finally
    Holder.Free;
  end;
  Assert.IsTrue( FCache.IsCurrent( sForm ) );
end;

procedure TTestVisualFormCache.PrepareFolder_Impossible_Raises;
begin
  var sFile         := TPath.Combine( FRoot, 'file' );
  TFile.WriteAllText( sFile, 'not a folder' );
  var Cache         := TVisualFormCache.Create( TPath.Combine( sFile, 'cache' ) );
  try
    Assert.WillRaise(
      procedure
      begin
        Cache.PrepareFolder;
      end, EInOutError );
  finally
    Cache.Free;
  end;
end;

procedure TTestVisualFormCache.Clear_TakesItsOwnFilesOnly;
var
  rPicture: TVisualFormPicture;
begin
  var sFirst        := AddForm( 'First' );
  var sChosen       := AddForm( 'Chosen', True );
  var sStranger     := TPath.Combine( FCache.Folder, 'notes.txt' );
  TFile.WriteAllText( sStranger, 'not the cache''s' );
  Assert.AreEqual( 2, FCache.Clear, 'Both counted' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sFirst ) ), 'The capture' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sChosen ) ), 'The replacement' );
  Assert.IsFalse( FileExists( TPath.Combine( FCache.Folder, 'index.ini' ) ), 'The index' );
  Assert.IsTrue( FileExists( sStranger ), 'A file it did not write stays' );
  Assert.IsTrue( DirectoryExists( FCache.Folder ), 'So does its folder' );
  FCache.Refresh;
  Assert.IsFalse( FCache.TryGetPicture( sFirst, rPicture ), 'Forgotten, read again' );
  Assert.AreEqual( 0, FCache.Count );

  TFile.Delete( sStranger );
  AddForm( 'Again' );
  Assert.AreEqual( 1, FCache.Clear );
  Assert.IsFalse( DirectoryExists( FCache.Folder ), 'An empty folder goes too' );
  Assert.AreEqual( 0, FCache.Clear, 'Nothing left, and no folder:  no error' );
end;

procedure TTestVisualFormCache.Clear_PictureHeld_DeletesTheRest;
begin
  var sFirst        := AddForm( 'First' );
  var sHeld         := AddForm( 'Held' );
  var sLast         := AddForm( 'Last' );
  // Refresh must still read it, so it is held against deleting only
  var oIndex        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareDenyWrite );
  try
    Assert.WillRaise(
      procedure
      begin
        FCache.Clear;
      end, EOSError, 'The index held' );
  finally
    oIndex.Free;
  end;
  Assert.IsTrue( FileExists( FCache.PictureFile( sFirst ) ), 'Nothing deleted while the index could not be' );
  Assert.IsTrue( FileExists( FCache.PictureFile( sLast ) ), 'Nor the last' );
  Assert.AreEqual( 3, FCache.Count, 'Still recorded' );

  var oHold         := TFileStream.Create( FCache.PictureFile( sHeld ), fmOpenRead or fmShareExclusive );
  try
    Assert.WillRaiseWithMessageRegex(
      procedure
      begin
        FCache.Clear;
      end, EOSError, '^1 of 3 pictures could not be deleted from ', 'Counts what was left' );
  finally
    oHold.Free;
  end;
  Assert.IsFalse( FileExists( FCache.PictureFile( sFirst ) ), 'The first' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sLast ) ), 'The last' );
  Assert.IsTrue( FileExists( FCache.PictureFile( sHeld ) ), 'The held one is only a stray file now' );
  Assert.IsFalse( FileExists( TPath.Combine( FCache.Folder, 'index.ini' ) ), 'The index went first' );
  FCache.Refresh;
  Assert.AreEqual( 0, FCache.Count, 'No form keeps a record' );
end;

procedure TTestVisualFormCache.ClearReplacements_IndexFirst;
var
  rPicture: TVisualFormPicture;
begin
  var sFirst        := AddForm( 'First', True );
  var sHeld         := AddForm( 'Held', True );
  var oHold         := TFileStream.Create( FCache.PictureFile( sHeld ), fmOpenRead or fmShareExclusive );
  try
    Assert.WillRaiseWithMessageRegex(
      procedure
      begin
        FCache.ClearReplacements;
      end, EOSError, '^1 of 2 chosen pictures could not be deleted from ', 'Counts what was left' );
  finally
    oHold.Free;
  end;
  Assert.IsFalse( FileExists( FCache.PictureFile( sFirst ) ), 'The other one is deleted' );
  FCache.Refresh;
  Assert.IsFalse( FCache.TryGetPicture( sHeld, rPicture ), 'No record names the held picture' );
  Assert.AreEqual( 0, FCache.ReplacementCount );

  var sThird        := AddForm( 'Third', True );
  var oIndex        := TFileStream.Create( TPath.Combine( FCache.Folder, 'index.ini' ), fmOpenRead or fmShareDenyWrite );
  try
    Assert.WillRaise(
      procedure
      begin
        FCache.ClearReplacements;
      end, EInOutError, 'The index cannot be written' );
  finally
    oIndex.Free;
  end;
  Assert.IsTrue( FileExists( FCache.PictureFile( sThird ) ), 'Its picture is kept' );
  Assert.AreEqual( 1, FCache.ReplacementCount, 'And its record' );
end;

procedure TTestVisualFormCache.Counts_FollowTheIndex;
begin
  Assert.AreEqual( 0, FCache.Count, 'Empty' );
  AddForm( 'One' );
  AddForm( 'Two', True );
  AddForm( 'Three', True );
  Assert.AreEqual( 3, FCache.Count );
  Assert.AreEqual( 2, FCache.ReplacementCount );
  FCache.ClearReplacements;
  Assert.AreEqual( 1, FCache.Count, 'After clearing the replacements' );
  Assert.AreEqual( 0, FCache.ReplacementCount );
end;

procedure TTestVisualFormCache.ClearReplacements_LeavesCaptures;
var
  rPicture: TVisualFormPicture;
begin
  var sFirst        := AddForm( 'First', True );
  var sCapture      := AddForm( 'Capture' );
  var sLast         := AddForm( 'Last', True );
  Assert.AreEqual( 2, FCache.ClearReplacements );
  FCache.Refresh;
  Assert.IsFalse( FCache.TryGetPicture( sFirst, rPicture ), 'The first record' );
  Assert.IsFalse( FCache.TryGetPicture( sLast, rPicture ), 'The last record' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sFirst ) ), 'The first picture' );
  Assert.IsFalse( FileExists( FCache.PictureFile( sLast ) ), 'The last picture' );
  Assert.IsTrue( FCache.IsCurrent( sCapture ), 'The capture' );
  Assert.AreEqual( 0, FCache.ClearReplacements, 'None left' );
end;

procedure TTestVisualFormCache.Refresh_DamagedIndex_IsEmpty;
var
  rPicture: TVisualFormPicture;
begin
  var sForm         := AddForm( 'Main' );
  var sIndex        := TPath.Combine( FCache.Folder, 'index.ini' );
  var sText         := TFile.ReadAllText( sIndex );
  Assert.Contains( sText, 'Kind=Form' );
  TFile.WriteAllText( sIndex, '[x]'#13#10'FormFile=C:\X.dfm'#13#10'FormName=X'#13#10'Kind=Widget'#13#10 +
    '[y]'#13#10'FormFile=C:\a|b.dfm'#13#10'FormName=Y'#13#10'Kind=Form'#13#10 + sText );
  FCache.Refresh;
  Assert.IsFalse( FCache.TryGetPicture( 'C:\X.dfm', rPicture ), 'An unknown kind' );
  Assert.IsTrue( FCache.TryGetPicture( sForm, rPicture ), 'The good entry beside it' );
  TFile.WriteAllBytes( sIndex, [ $5B, $E9, $80, $5D ] );
  FCache.Refresh;
  Assert.IsFalse( FCache.TryGetPicture( sForm, rPicture ), 'Damaged: empty' );
  AddForm( 'Main' );
  Assert.IsTrue( FCache.IsCurrent( sForm ), 'Stored again' );
end;

procedure TTestVisualFormCache.Create_WithoutFullPath_Raises;
begin
  for var sFolder in TArray<string>.Create( '', 'cache', 'C:cache', '\cache' ) do
    Assert.WillRaise(
      procedure
      begin
        TVisualFormCache.Create( sFolder ).Free;
      end, EArgumentException, sFolder );
end;

procedure TTestVisualFormCache.ProjectCacheFolder_OnePerProject;
begin
  var sFolder       := ProjectCacheFolder( FRoot, 'C:\A\App.dproj' );
  Assert.AreEqual( FRoot, ExtractFileDir( sFolder ) );
  Assert.AreNotEqual( sFolder, ProjectCacheFolder( FRoot, 'C:\B\App.dproj' ) );
  Assert.WillRaise(
    procedure
    begin
      ProjectCacheFolder( '', 'C:\A\App.dproj' );
    end, EArgumentException );
  Assert.WillRaise(
    procedure
    begin
      ProjectCacheFolder( FRoot, '' );
    end, EArgumentException );
end;

{ TTestVisualFormRules }

procedure TTestVisualFormRules.Filter_EachConditionAlone;
begin
  var rForm         := MakeForm( 'C:\P\uCustomers.dfm', 'MainForm', vfkFrame );
  var rFilter       := TVisualFormFilter.All;
  Assert.IsTrue( rFilter.Shows( rForm ), 'All' );
  rFilter.Text      := 'INF';
  Assert.IsTrue( rFilter.Shows( rForm ), 'In the form name' );
  rFilter.Text      := 'custom';
  Assert.IsTrue( rFilter.Shows( rForm ), 'In the unit name' );
  rFilter.Text      := 'dfm';
  Assert.IsFalse( rFilter.Shows( rForm ), 'Not in the extension' );
  rFilter           := TVisualFormFilter.All;
  rFilter.Kinds     := [ vfkForm, vfkDataModule ];
  Assert.IsFalse( rFilter.Shows( rForm ), 'Another kind' );
  rFilter           := TVisualFormFilter.All;
  rFilter.OpenOnly  := True;
  Assert.IsFalse( rFilter.Shows( rForm ), 'Closed' );
  rForm.IsOpen      := True;
  Assert.IsTrue( rFilter.Shows( rForm ), 'Open' );
end;

procedure TTestVisualFormRules.FormsToShow_ByNameThenFile;
begin
  var aForms        := FormsToShow( [ MakeForm( 'C:\2.dfm', 'beta' ), MakeForm( 'C:\3.dfm', 'Gamma', vfkDataModule ),
    MakeForm( 'C:\1.dfm', 'Beta' ), MakeForm( 'C:\9.dfm', 'alpha' ) ], TVisualFormFilter.All );
  var sOrder        := '';
  for var rForm in aForms do
    sOrder          := sOrder + rForm.FormFile + ' ';
  Assert.AreEqual( 'C:\9.dfm C:\1.dfm C:\2.dfm C:\3.dfm ', sOrder );
  var rFilter       := TVisualFormFilter.All;
  rFilter.Kinds     := [ vfkDataModule ];
  Assert.AreEqual( 1, Integer( Length( FormsToShow( aForms, rFilter ) ) ), 'Filtered' );
end;

procedure TTestVisualFormRules.TryFindTyped_FirstStartingWith;
var
  iFound: Integer;
begin
  var sLong         := StringOfChar( 'x', 60 );
  var aForms        := TArray<TVisualForm>.Create( MakeForm( '', 'AMain' ), MakeForm( '', 'MainA' ), MakeForm( '', 'MainB' ),
    MakeForm( '', sLong + '1' ), MakeForm( '', sLong + '2' ) );
  Assert.IsTrue( TryFindTyped( aForms, 'main', iFound ), 'Starts with' );
  Assert.AreEqual( 1, iFound );
  Assert.IsTrue( TryFindTyped( aForms, sLong + '2', iFound ), 'A long name' );
  Assert.AreEqual( 4, iFound );
  Assert.IsFalse( TryFindTyped( aForms, '', iFound ), 'Nothing typed' );
  Assert.IsFalse( TryFindTyped( aForms, 'ain', iFound ), 'Only inside a name' );
end;

procedure TTestVisualFormRules.Look_Make_BringsEachIntoRange;
begin
  var rLook         := TVisualFormsLook.Make( 160, 100, 20, Ord( vflPerRow ), 4 );
  Assert.AreEqual( 160, rLook.ThumbSize.cx, 'Width as stored' );
  Assert.AreEqual( 100, rLook.ThumbSize.cy, 'Height as stored' );
  Assert.AreEqual( 20, rLook.ZoomPercent, 'Step as stored' );
  Assert.AreEqual( Ord( vflPerRow ), Ord( rLook.Layout ), 'Layout as stored' );
  Assert.AreEqual( 4, rLook.PerRow, 'Row as stored' );
  rLook             := TVisualFormsLook.Make( 1, 0, 0, 99, 0 );
  Assert.AreEqual( cMinThumbWidth, rLook.ThumbSize.cx, 'Width up to the least' );
  Assert.AreEqual( 1, rLook.ThumbSize.cy, 'Height up to 1' );
  Assert.AreEqual( cMinZoomPercent, rLook.ZoomPercent, 'Step up to the least' );
  Assert.AreEqual( Ord( vflFitWidth ), Ord( rLook.Layout ), 'Unknown layout' );
  Assert.AreEqual( 1, rLook.PerRow, 'Row up to 1' );
  rLook             := TVisualFormsLook.Make( 5000, 5000, 500, -1, 500 );
  Assert.AreEqual( cMaxThumbWidth, rLook.ThumbSize.cx, 'Width down to the most' );
  Assert.AreEqual( cMaxThumbHeight, rLook.ThumbSize.cy, 'Height down to the most' );
  Assert.AreEqual( cMaxZoomPercent, rLook.ZoomPercent, 'Step down to the most' );
  Assert.AreEqual( Ord( vflFitWidth ), Ord( rLook.Layout ), 'Negative layout' );
  Assert.AreEqual( cMaxPerRow, rLook.PerRow, 'Row down to the most' );
  Assert.AreEqual( 12, TVisualFormsLook.Make( 40, 12, 20, 0, 1 ).ThumbSize.cy, 'A zoomed-out height is kept' );
end;

procedure TTestVisualFormRules.PictureFolderProblem_TakesOnlyWholePaths;
begin
  Assert.AreEqual( '', PictureFolderProblem( '' ), 'Empty: the default' );
  Assert.AreEqual( '', PictureFolderProblem( '   ' ), 'Spaces only: the default' );
  Assert.AreEqual( '', PictureFolderProblem( 'C:\Pictures\VF' ), 'A drive path' );
  Assert.AreEqual( '', PictureFolderProblem( ' D:/Pictures ' ), 'A drive path, forward slash, spaces round it' );
  Assert.AreEqual( '', PictureFolderProblem( 'C:\' ), 'A drive''s root' );
  Assert.AreEqual( '', PictureFolderProblem( '\\server\share\VF' ), 'A share path' );
  Assert.AreEqual( 'Write it without \\.\ or \\?\ in front.', PictureFolderProblem( '\\.\PIPE\x' ),
    'A device, by name' );
  Assert.AreEqual( 'Write it without \\.\ or \\?\ in front.', PictureFolderProblem( '\\?\C:\VF' ),
    'The long form, by name' );
  for var sBad in [ 'Pictures', '\Pictures', 'C:Pictures', 'C:', '\\server', '\\server\', 'C:\a:b',
    'C:\a*b', 'C:\a?b', 'C:\a|b', 'C:\a<b' ] do
    Assert.AreNotEqual( '', PictureFolderProblem( sBad ), 'Refused: ' + sBad );
end;

procedure TTestVisualFormRules.PrintPlacement_RealSizeOrShrunk;
begin
  var rPage         := TRect.Create( 300, 300, 4800, 6300 );
  var rAt           := PrintPlacement( TSize.Create( 96, 48 ), rPage, 600, 600, 400 );
  Assert.AreEqual( 600, rAt.Width, 'An inch wide at 600 to an inch' );
  Assert.AreEqual( 300, rAt.Height, 'Half an inch high' );
  Assert.AreEqual( 300 + ( 4500 - 600 ) div 2, rAt.Left, 'Centred across the page' );
  Assert.AreEqual( 400, rAt.Top, 'Below the title' );

  rAt               := PrintPlacement( TSize.Create( 960, 480 ), rPage, 600, 600, 400 );
  Assert.AreEqual( 4500, rAt.Width, 'Too wide: as wide as the page' );
  Assert.AreEqual( 2250, rAt.Height, 'Proportions kept' );
  Assert.AreEqual( 300, rAt.Left );

  rAt               := PrintPlacement( TSize.Create( 96, 960 ), TRect.Create( 0, 0, 1000, 1000 ), 300, 300, 100 );
  Assert.AreEqual( 900, rAt.Height, 'Too tall: as tall as the room below the title' );
  Assert.AreEqual( 90, rAt.Width, 'Proportions kept' );
  Assert.AreEqual( ( 1000 - 90 ) div 2, rAt.Left, 'Centred' );

  rAt               := PrintPlacement( TSize.Create( 10, 10 ), TRect.Create( 0, 0, 1000, 1000 ), 96, 96, 0 );
  Assert.AreEqual( 10, rAt.Width, 'Not enlarged at 96 to an inch' );

  rAt               := PrintPlacement( TSize.Create( 96, 96 ), TRect.Create( 0, 0, 5000, 5000 ), 1200, 600, 0 );
  Assert.AreEqual( 1200, rAt.Width, 'An inch across at 1200 to an inch' );
  Assert.AreEqual( 600, rAt.Height, 'An inch down at 600 to an inch' );

  var rLower        := TRect.Create( 0, 2000, 1000, 2500 );
  Assert.WillRaise(
    procedure
    begin
      PrintPlacement( TSize.Create( 96, 48 ), rLower, 600, 600, 2600 );
    end, EArgumentOutOfRangeException, 'A title taller than a page that starts lower down' );

  Assert.WillRaise(
    procedure
    begin
      PrintPlacement( TSize.Create( 96, 48 ), rPage, 0, 600, 400 );
    end, EArgumentOutOfRangeException, 'No resolution across' );
  Assert.WillRaise(
    procedure
    begin
      PrintPlacement( TSize.Create( 96, 48 ), rPage, 600, 0, 400 );
    end, EArgumentOutOfRangeException, 'No resolution down' );
  Assert.WillRaise(
    procedure
    begin
      PrintPlacement( TSize.Create( 96, 48 ), rPage, 600, 600, rPage.Bottom );
    end, EArgumentOutOfRangeException, 'No room below the title' );
  Assert.WillRaise(
    procedure
    begin
      PrintPlacement( TSize.Create( 0, 48 ), rPage, 600, 600, 400 );
    end, EArgumentOutOfRangeException, 'An empty picture' );
end;

procedure TTestVisualFormRules.PictureFolder_DefaultOrChosen;
begin
  Assert.AreEqual( 'C:\Data\VisualForms', PictureFolder( '', 'C:\Data\VisualForms\' ), 'The default' );
  Assert.AreEqual( 'D:\Pictures', PictureFolder( '  D:\Pictures\  ', 'C:\Data' ), 'Chosen, tidied' );
  Assert.AreEqual( '\\server\share\VF', PictureFolder( '\\server\share\VF', 'C:\Data' ), 'A share' );
  Assert.AreEqual( 'C:\', PictureFolder( 'C:\', 'D:\Data' ), 'A drive root keeps its backslash' );
  Assert.WillRaise(
    procedure
    begin
      PictureFolder( 'Pictures', 'C:\Data' );
    end, EArgumentException, 'Relative' );
  Assert.WillRaise(
    procedure
    begin
      PictureFolder( '', '' );
    end, EArgumentException, 'No default' );
end;

procedure TTestVisualFormRules.ThumbColumns_EachLayout;
begin
  Assert.AreEqual( 3, ThumbColumns( vflFitWidth, 0, 399, 100, 9 ), 'Fit' );
  Assert.AreEqual( 4, ThumbColumns( vflFitWidth, 0, 400, 100, 9 ), 'Fit exactly' );
  Assert.AreEqual( 1, ThumbColumns( vflFitWidth, 0, 50, 100, 9 ), 'Too narrow' );
  Assert.AreEqual( 9, ThumbColumns( vflOneRow, 0, 50, 100, 9 ), 'One row' );
  Assert.AreEqual( 1, ThumbColumns( vflOneRow, 0, 50, 100, 0 ), 'One row, no forms' );
  Assert.AreEqual( 5, ThumbColumns( vflPerRow, 5, 50, 100, 9 ), 'Per row' );
  Assert.WillRaise(
    procedure
    begin
      ThumbColumns( vflPerRow, 0, 50, 100, 9 );
    end, EArgumentOutOfRangeException, 'None to a row' );
  Assert.WillRaise(
    procedure
    begin
      ThumbColumns( vflFitWidth, 5, 50, 0, 9 );
    end, EArgumentOutOfRangeException, 'No cell' );
end;

procedure TTestVisualFormRules.PictureStateText_EachState;
begin
  var dTaken        := EncodeDate( 2026, 12, 21 ) + EncodeTime( 15, 36, 21, 0 );
  var sTaken        := FormatDateTime( 'ddddd t', dTaken );
  Assert.AreEqual( 'No picture yet', PictureStateText( vpsNone, dTaken ) );
  Assert.AreEqual( 'Picture of ' + sTaken, PictureStateText( vpsCurrent, dTaken ) );
  Assert.AreEqual( 'Picture of ' + sTaken + ', out of date', PictureStateText( vpsOutOfDate, dTaken ) );
  Assert.AreEqual( 'Your picture, of ' + sTaken, PictureStateText( vpsReplacement, dTaken ) );
  Assert.WillRaise(
    procedure
    begin
      PictureStateText( TVisualFormPictureState( 4 ), dTaken );
    end, EArgumentOutOfRangeException );
end;

procedure TTestVisualFormRules.SaveAnswers_OnceASave;
var
  bYes              : Boolean;
begin
  var oAnswers      := TVisualFormSaveAnswers.Create;
  try
    Assert.IsFalse( oAnswers.TryGetAnswer( 'C:\P\Main.dfm', 10, bYes ), 'Nothing answered yet' );
    Assert.IsFalse( bYes, 'No answer is not a Yes' );
    oAnswers.Answered( 'C:\P\Main.dfm', 10, False );
    Assert.IsTrue( oAnswers.TryGetAnswer( 'c:\p\MAIN.dfm', 10, bYes ), 'That save, any case' );
    Assert.IsFalse( bYes, 'The No' );
    Assert.IsFalse( oAnswers.TryGetAnswer( 'C:\P\Main.dfm', 11, bYes ), 'Saved again:  asked again' );
    Assert.IsFalse( oAnswers.TryGetAnswer( 'C:\P\Other.dfm', 10, bYes ), 'Another form' );
    oAnswers.Answered( 'C:\P\Main.dfm', 11, True );
    Assert.IsTrue( oAnswers.TryGetAnswer( 'C:\P\Main.dfm', 11, bYes ), 'The Yes is kept too' );
    Assert.IsTrue( bYes, 'so a capture that fails is not asked about every second' );
    Assert.IsFalse( oAnswers.TryGetAnswer( 'C:\P\Main.dfm', 10, bYes ), 'Only the last answer is kept' );
    oAnswers.Clear;
    Assert.IsFalse( oAnswers.TryGetAnswer( 'C:\P\Main.dfm', 11, bYes ), 'Cleared' );
  finally
    oAnswers.Free;
  end;
end;

procedure TTestVisualFormRules.IndexRetry_ToldOnceThenSlow;
begin
  var rRetry        := Default( TVisualFormIndexRetry );
  Assert.IsTrue( rRetry.Due( 1000 ), 'Never failed' );
  Assert.IsFalse( rRetry.Failed( 1000 ), 'First failure:  not told' );
  Assert.IsTrue( rRetry.Due( 1001 ), 'After the first' );
  Assert.IsFalse( rRetry.Failed( 2000 ), 'Second failure:  not told' );
  Assert.IsTrue( rRetry.Due( 2001 ), 'After the second' );
  Assert.IsTrue( rRetry.Failed( 3000 ), 'Third failure:  told' );
  Assert.IsFalse( rRetry.Due( 32999 ), 'Left alone' );
  Assert.IsTrue( rRetry.Due( 33000 ), 'Half a minute later' );
  Assert.IsFalse( rRetry.Failed( 33000 ), 'Fourth failure:  told already' );
  Assert.IsFalse( rRetry.Due( 62999 ), 'Left alone again' );
  Assert.IsTrue( rRetry.Due( 63000 ), 'And half a minute later' );
  rRetry.Failed( 63000 );
  rRetry.Reset;
  Assert.IsTrue( rRetry.Due( 63001 ), 'Reset:  at once' );
  rRetry.Failed( 63001 );
  rRetry.Failed( 63002 );
  Assert.IsTrue( rRetry.Failed( 63003 ), 'Reset:  the third is told again' );
end;

procedure TTestVisualFormRules.FormFile_FirstSaveIsNoticed;
begin
  var sFolder       := TPath.Combine( TPath.GetTempPath, 'VisualForms-' + TGUID.NewGuid.ToString );
  var sFirst        := TPath.Combine( sFolder, 'First.dfm' );
  var sSecond       := TPath.Combine( sFolder, 'Second.dfm' );
  var sOther        := TPath.Combine( sFolder, 'Other.dfm' );
  ForceDirectories( sFolder );
  try
    TFile.WriteAllText( ChangeFileExt( sOther, '.fmx' ), 'object Other' );
    Assert.IsTrue( AwaitsFormFile( sSecond ), 'Not saved yet' );
    Assert.IsFalse( AwaitsFormFile( sOther ), 'A form of another framework never gets a .dfm' );
    Assert.IsFalse( AnyFormFileMade( nil ), 'Nothing waited for' );
    Assert.IsFalse( AnyFormFileMade( [ sFirst, sSecond ] ), 'Neither saved' );
    TFile.WriteAllText( sSecond, 'object Second' );
    Assert.IsFalse( AwaitsFormFile( sSecond ), 'Saved' );
    Assert.IsTrue( AnyFormFileMade( [ sFirst, sSecond ] ), 'The second was saved' );
  finally
    System.SysUtils.DeleteFile( sSecond );
    System.SysUtils.DeleteFile( ChangeFileExt( sOther, '.fmx' ) );
    RemoveDir( sFolder );
  end;
end;

procedure TTestVisualFormRules.AfterSaveText_SaysWhatFollows;
const
  cByItself         = 'Its picture is taken when you save it.';
  cByHand           = 'Save it, then use Capture Form.';
  cAsked            = 'You are asked about its picture after you save it.';
begin
  Assert.AreEqual( cByItself, AfterSaveText( True, False, False, False ), 'Watched' );
  Assert.AreEqual( cByItself, AfterSaveText( True, False, True, False ), 'Watched, with a picture' );
  Assert.AreEqual( cByItself, AfterSaveText( True, True, False, False ), 'Asked first, but it has no picture' );
  Assert.AreEqual( cAsked, AfterSaveText( True, True, True, False ), 'Asked first' );
  Assert.AreEqual( cByHand, AfterSaveText( False, False, False, False ), 'Not watched' );
  Assert.AreEqual( cByHand, AfterSaveText( False, True, True, False ), 'Not watched:  no question either' );
  Assert.AreEqual( cByHand, AfterSaveText( True, False, True, True ), 'A picture the user chose' );
  Assert.AreEqual( cByHand, AfterSaveText( True, True, True, True ), 'A picture the user chose, asked first' );
end;

procedure TTestVisualFormRules.LeftOutText_NamesEveryForm;
begin
  Assert.AreEqual( 'Capture All left out Main.dfm:  it had changes that were not saved.  Once it is saved, use Capture All again.',
    LeftOutText( [ 'C:\App\Main.dfm' ] ), False, 'One' );
  Assert.AreEqual( 'Capture All left out 3 forms with changes that were not saved:  Main.dfm, About.dfm, Data.dfm.  ' +
    'Once they are saved, use Capture All again.', LeftOutText( [ 'C:\App\Main.dfm', 'C:\App\Sub\About.dfm', 'D:\Data.dfm' ] ), False,
    'Three' );
  Assert.WillRaise(
    procedure
    begin
      LeftOutText( nil );
    end, EArgumentException, 'None' );
end;

procedure TTestVisualFormRules.NoteWanted_EachSetting;
begin
  Assert.IsFalse( NoteWanted( vfmNone, vfnProblem ), 'None:  no problem' );
  Assert.IsFalse( NoteWanted( vfmNone, vfnActivity ), 'None:  no activity' );
  Assert.IsTrue( NoteWanted( vfmProblems, vfnProblem ), 'Problems:  a problem' );
  Assert.IsFalse( NoteWanted( vfmProblems, vfnActivity ), 'Problems:  no activity' );
  Assert.IsTrue( NoteWanted( vfmActivity, vfnProblem ), 'Activity:  a problem too' );
  Assert.IsTrue( NoteWanted( vfmActivity, vfnActivity ), 'Activity:  activity' );
  Assert.WillRaise(
    procedure
    begin
      NoteWanted( TVisualFormMessages( 3 ), vfnProblem );
    end, EArgumentOutOfRangeException );
  Assert.WillRaise(
    procedure
    begin
      NoteWanted( vfmActivity, TVisualFormNote( 2 ) );
    end, EArgumentOutOfRangeException );
end;

procedure TTestVisualFormRules.KindText_EachKind;
begin
  Assert.AreEqual( 'Form', KindText( vfkForm ) );
  Assert.AreEqual( 'Frame', KindText( vfkFrame ) );
  Assert.AreEqual( 'Data module', KindText( vfkDataModule ) );
  Assert.WillRaise(
    procedure
    begin
      KindText( TVisualFormKind( 3 ) );
    end, EArgumentOutOfRangeException );
end;

procedure TTestVisualFormRules.WindowCaption_NamesTheProject;
begin
  Assert.AreEqual( 'MyApp - Visual Forms', WindowCaption( 'C:\Work\My.Dir\MyApp.dproj', True ) );
  Assert.AreEqual( 'Visual Forms', WindowCaption( 'C:\Work\My.Dir\MyApp.dproj', False ), 'Not wanted' );
  Assert.AreEqual( 'Visual Forms', WindowCaption( '', True ), 'No project' );
  Assert.AreEqual( 'Visual Forms', WindowCaption( '', False ), 'Neither' );
end;

procedure TTestVisualFormRules.PreviewPlacement_StaysOnScreen;
begin
  var rWork         := TRect.Create( 0, 0, 1000, 800 );
  var rSize         := TSize.Create( 300, 200 );
  Assert.AreEqual( TRect.Create( 116, 116, 416, 316 ), PreviewPlacement( TPoint.Create( 100, 100 ), rSize, rWork ),
    'Below and right' );
  Assert.AreEqual( TRect.Create( 584, 116, 884, 316 ), PreviewPlacement( TPoint.Create( 900, 100 ), rSize, rWork ),
    'Left of the cursor at the right edge' );
  Assert.AreEqual( TRect.Create( 116, 484, 416, 684 ), PreviewPlacement( TPoint.Create( 100, 700 ), rSize, rWork ),
    'Above the cursor at the bottom' );
  // A second monitor to the left of the first:  negative coordinates
  var rLeft         := TRect.Create( -1200, 0, 0, 800 );
  Assert.AreEqual( TRect.Create( -366, 116, -66, 316 ), PreviewPlacement( TPoint.Create( -50, 100 ), rSize, rLeft ),
    'At the right edge of a monitor left of the first:  left of the cursor' );
  Assert.AreEqual( TRect.Create( 0, 116, 300, 316 ), PreviewPlacement( TPoint.Create( 160, 100 ), rSize,
    TRect.Create( 0, 0, 320, 800 ) ), 'Neither side fits:  kept inside the work area' );
  Assert.AreEqual( TRect.Create( 0, 0, 1200, 900 ), PreviewPlacement( TPoint.Create( 500, 400 ), TSize.Create( 1200, 900 ),
    rWork ), 'Larger than the work area:  its top left corner shows' );
  Assert.WillRaise(
    procedure
    begin
      PreviewPlacement( TPoint.Create( 0, 0 ), TSize.Create( 0, 10 ), rWork );
    end, EArgumentOutOfRangeException );
end;

procedure TTestVisualFormRules.ZoomedThumb_InThenOut_AndLimits;
begin
  var rLarger       := ZoomedThumb( TSize.Create( 160, 100 ), 20, True );
  Assert.AreEqual( 192, rLarger.cx );
  Assert.AreEqual( 120, rLarger.cy );
  var rBack         := ZoomedThumb( rLarger, 20, False );
  Assert.AreEqual( 160, rBack.cx );
  Assert.AreEqual( 100, rBack.cy );
  var rMost         := ZoomedThumb( TSize.Create( 790, 395 ), 20, True );
  Assert.AreEqual( cMaxThumbWidth, rMost.cx );
  Assert.AreEqual( 400, rMost.cy, 'Proportions at the limit' );
  var rHigh         := ZoomedThumb( TSize.Create( 100, 790 ), 20, True );
  Assert.AreEqual( cMaxThumbHeight, rHigh.cy, 'The height has a limit too' );
  Assert.AreEqual( 101, rHigh.cx, 'Proportions at that limit' );
  var rAtLimit      := ZoomedThumb( TSize.Create( 100, 800 ), 20, True );
  Assert.IsTrue( rAtLimit = TSize.Create( 100, 800 ), 'No further' );
  Assert.AreEqual( cMinThumbWidth, ZoomedThumb( TSize.Create( 41, 30 ), 20, False ).cx );
  Assert.WillRaise(
    procedure
    begin
      ZoomedThumb( TSize.Create( 160, 100 ), 0, True );
    end, EArgumentOutOfRangeException );
end;

procedure TTestVisualFormRules.FittedSize_ShrinksNeverEnlarges;
begin
  var rWide         := FittedSize( TSize.Create( 1600, 400 ), TSize.Create( 160, 100 ) );
  Assert.AreEqual( 160, rWide.cx );
  Assert.AreEqual( 40, rWide.cy );
  var rTall         := FittedSize( TSize.Create( 400, 1000 ), TSize.Create( 160, 100 ) );
  Assert.AreEqual( 40, rTall.cx );
  Assert.AreEqual( 100, rTall.cy );
  var rSmall        := FittedSize( TSize.Create( 32, 20 ), TSize.Create( 160, 100 ) );
  Assert.AreEqual( 32, rSmall.cx );
  Assert.AreEqual( 20, rSmall.cy );
  Assert.AreEqual( 1, FittedSize( TSize.Create( 5000, 2 ), TSize.Create( 160, 100 ) ).cy, 'A sliver' );
  Assert.WillRaise(
    procedure
    begin
      FittedSize( TSize.Create( 0, 20 ), TSize.Create( 160, 100 ) );
    end, EArgumentOutOfRangeException );
end;

procedure TTestVisualFormRules.KindOfDesignClass_KnowsFramesAndDataModules;
begin
  Assert.AreEqual( vfkForm, KindOfDesignClass( '' ) );
  Assert.AreEqual( vfkFrame, KindOfDesignClass( 'tframe' ) );
  Assert.AreEqual( vfkDataModule, KindOfDesignClass( 'TDataModule' ) );
  Assert.AreEqual( vfkForm, KindOfDesignClass( 'TBaseForm' ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestVisualFormCache );
  TDUnitX.RegisterTestFixture( TTestVisualFormRules );

end.
