{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>SettingsDocument</c>: the shared settings file on real files in a temporary folder, and the
/// streaming of a feature's published properties, through the XML backend the plug-in uses.
/// </summary>
unit TestSettingsDocumentDUnitX;

interface

uses
  System.SysUtils, System.Classes, DUnitX.TestFramework, SettingsDocument;

type
  /// <summary>A test enumeration property's type.</summary>
  TTestChoice       = ( tcFirst, tcSecond, tcThird );

  /// <summary>Stands for a feature: published properties of the kinds features use.</summary>
  TTestFeature = class( TPersistent )
  private
    /// <summary>Backs Active.</summary>
    FActive: Boolean;
    /// <summary>Backs Choice.</summary>
    FChoice: TTestChoice;
    /// <summary>Backs Count.</summary>
    FCount: Integer;
    /// <summary>Backs Names.</summary>
    FNames: TStringList;
    /// <summary>Backs Title.</summary>
    FTitle: string;
    /// <summary>Getter of Names.</summary>
    /// <returns>The list.</returns>
    function GetNames: TStrings;
    /// <summary>Setter of Names: copies.</summary>
    /// <param name="AValue">The lines to take.</param>
    procedure SetNames( const AValue: TStrings );
  public
    /// <summary>Sets the defaults: inactive, the second choice, 5.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
  published
    /// <summary>The feature's switch, stored as an attribute of its node.</summary>
    property Active: Boolean read FActive write FActive;
    /// <summary>An enumeration.</summary>
    property Choice: TTestChoice read FChoice write FChoice;
    /// <summary>An integer.</summary>
    property Count: Integer read FCount write FCount;
    /// <summary>A list.</summary>
    property Names: TStrings read GetNames write SetNames;
    /// <summary>A text.</summary>
    property Title: string read FTitle write FTitle;
  end;

  /// <summary>A feature with a published property of a kind the settings file cannot hold.</summary>
  TTestUnsupportedFeature = class( TPersistent )
  private
    /// <summary>Backs Big.</summary>
    FBig: Int64;
  published
    /// <summary>An Int64: no feature has one, and nothing writes it.</summary>
    property Big: Int64 read FBig write FBig;
  end;

  /// <summary>The settings file is never lost, never overwritten by accident, and written once per batch.</summary>
  [ TestFixture ]
  TTestSettingsDocument = class
  private
    /// <summary>Folder of this test.</summary>
    FFolder: string;
    /// <summary>The settings file.</summary>
    FFileName: string;
    /// <summary>What the document reported on loading; empty when nothing.</summary>
    FReported: string;
    /// <summary>Makes a document of the settings file, as one IDE holds it.</summary>
    /// <returns>The document; the caller frees it.</returns>
    function OpenDocument: TConfiguration;
    /// <summary>Changes one setting of one feature and marks the feature as changed.</summary>
    /// <param name="ADocument">The document.</param>
    /// <param name="AFeature">The feature's node.</param>
    /// <param name="ASetting">The setting's node.</param>
    /// <param name="AValue">The value.</param>
    procedure Change( ADocument: TConfiguration; const AFeature, ASetting, AValue: string );
    /// <summary>Stores one setting of the feature while the file is read-only, and checks that the save fails.</summary>
    /// <param name="ADocument">The IDE's document.</param>
    /// <param name="ASetting">The setting's node.</param>
    /// <param name="AValue">Its value.</param>
    procedure StoreFails( ADocument: TConfiguration; const ASetting, AValue: string );
    /// <summary>Reads one setting from the file, as a newly started IDE would.</summary>
    /// <param name="AFeature">The feature's node.</param>
    /// <param name="ASetting">The setting's node.</param>
    /// <returns>The value.</returns>
    function Stored( const AFeature, ASetting: string ): string;
    /// <summary>Changes a setting and saves it, then changes it again in a batch whose save fails, which is noted.</summary>
    /// <param name="ADocument">The IDE's document.</param>
    procedure ChangeThatIsNotSaved( ADocument: TConfiguration );
    /// <summary>Gives every note of this process another process, as the IDE that wrote it would leave it behind.</summary>
    /// <param name="AProcessId">The id the notes name.</param>
    /// <param name="AStart">When that process started, 16 hexadecimal digits.</param>
    procedure GiveNotesTo( AProcessId: Cardinal; const AStart: string );
    /// <summary>Leaves the note of a damaged file that an IDE, ended since, found as it closed.</summary>
    /// <returns>The note.</returns>
    function NoteOfTheClose: string;
    /// <summary>Opens a file so that nobody else can read it.</summary>
    /// <param name="AFileName">The file.</param>
    /// <param name="AShare">What others may do with it.</param>
    /// <returns>The handle, closed by the caller.</returns>
    function Hold( const AFileName: string; AShare: Cardinal ): THandle;
  public
    /// <summary>Makes the folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves every kind of property a feature uses comes back as it was saved.</summary>
    [ Test ]
    procedure Properties_RoundTrip;
    /// <summary>Proves a settings file with values of properties a feature no longer has ( the Code Quality page lost two )
    /// loads: the old values are passed over, the others are read, and the feature saves over them.</summary>
    [ Test ]
    procedure DroppedProperties_AreIgnored_RestLoads;
    /// <summary>Proves an <c>Active</c> text that is no Boolean keeps the default, and the other settings still load.  It
    /// raised, and the whole feature went, with the options page to put it right on.</summary>
    [ Test ]
    procedure BadActive_KeepsDefault_RestLoads;
    /// <summary>Proves the same for an enumeration stored in a setting's node, and for a number that is none.</summary>
    [ Test ]
    procedure BadEnumAndInteger_KeepDefaults_RestLoads;
    /// <summary>Proves a published property of a kind the file cannot hold is refused, loudly, and the value stored under
    /// its name stays: it was deleted, and nothing was written in its place.</summary>
    [ Test ]
    procedure UnsupportedKind_Raises_StoredValueStays;
    /// <summary>Proves a change that <c>EndUpdate</c> could not save, and that was never saved later, is told at the next
    /// start, once.  It only went to the debugger output, so the user never learnt of it.</summary>
    [ Test ]
    procedure ChangeNeverSaved_ToldAtTheNextStart_Once;
    /// <summary>Proves the note of the other IDE, which uses the same settings file, is neither shown nor deleted here: it
    /// may be running still, and save its change yet.</summary>
    [ Test ]
    procedure OtherIdesNote_LeftAlone;
    /// <summary>Proves the note of an IDE of the same bitness that still runs is neither told nor deleted: it may save its
    /// change yet, and if it is ended instead, the next start tells of it.  The second IDE told of a loss that had not
    /// happened and deleted the note.</summary>
    [ Test ]
    procedure RunningIdesNote_LeftUntilItHasEnded;
    /// <summary>Proves a note is told when its process id belongs to another process now: Windows gives the ids out
    /// again.</summary>
    [ Test ]
    procedure NoteOfAReusedProcessId_Told;
    /// <summary>Proves a note as versions up to 4.1.5 wrote it, without a process in its name, is told once and deleted.
    /// </summary>
    [ Test ]
    procedure OlderVersionsNote_ToldOnce;
    /// <summary>Proves a damaged file found while the IDE closes is told at the next start, once, with where it went, and
    /// that it is not shown as the IDE closes.  The message was dropped, so nobody learnt of it.</summary>
    [ Test ]
    procedure FileDamagedAtClose_ToldAtTheNextStart;
    /// <summary>Proves a note that can be deleted but not read is still told, once, and says where to look for the damaged
    /// file.  It was deleted without a word.</summary>
    [ Test ]
    procedure UnreadableNoteOfTheClose_ToldOnce;
    /// <summary>Proves a note another program holds, so that it can be neither read nor deleted, is not told at every start
    /// while that lasts, but with its text once it can be read.</summary>
    [ Test ]
    procedure HeldNoteOfTheClose_ToldOnceItCanBeRead;
    /// <summary>Proves nothing is told at the next start when a later save wrote the change after all.</summary>
    [ Test ]
    procedure ChangeSavedLater_NotTold;
    /// <summary>Proves nothing is told when the save failed but no setting differed from the stored one: nothing is lost.
    /// </summary>
    [ Test ]
    procedure FailedSaveOfNothing_NotTold;
    /// <summary>Proves a damaged file is reported, moved aside with its content intact, and replaced by a fresh one at the
    /// next change.</summary>
    [ Test ]
    procedure DamagedFile_ReportedAndMovedAside;
    /// <summary>
    /// A damaged file whose bytes are not valid UTF-8 is moved aside like any other damaged file: the loader's
    /// second read of it as text failed, and that failure took the place of the parse error, so the file was
    /// taken for one that could not be loaded for another reason and left in the way.
    /// </summary>
    [ Test ]
    procedure DamagedFileOfInvalidBytes_MovedAside;
    /// <summary>Proves a file that cannot be opened is reported and left alone: nothing is saved over it for the rest of the
    /// session, even after it can be opened again.</summary>
    [ Test ]
    procedure LockedFile_ReportedAndNeverOverwritten;
    /// <summary>Proves a batch writes nothing until it ends, then every change.</summary>
    [ Test ]
    procedure Batch_WritesOnceAtTheEnd;
    /// <summary>Proves a feature that is marked but not altered writes nothing: every options page marks its feature at
    /// OK.</summary>
    [ Test ]
    procedure MarkedButUnaltered_FileNotWritten;
    /// <summary>Proves a save that fails at the end of a batch is returned in words, not swallowed, and that the next batch
    /// saves the change after all.</summary>
    [ Test ]
    procedure FailedSave_ReturnedAndRetried;
    /// <summary>Proves two IDEs that change different settings of one feature both keep their change.</summary>
    [ Test ]
    procedure TwoIdes_SameFeature_BothChangesKept;
    /// <summary>Proves the same when the file held neither setting as both IDEs started: the one this IDE never changed is
    /// saved as the other IDE set it, not as this IDE's default; with an empty file and with one that knew the feature.
    /// A changed one is saved.</summary>
    /// <param name="AStored">True when the file holds the feature before the IDEs start.</param>
    [ Test ]
    [ NamedTestCase( 'NoFile', 'False' ) ]
    [ NamedTestCase( 'FeatureStored', 'True' ) ]
    procedure TwoIdes_SettingNeverStored_DefaultDoesNotWin( AStored: Boolean );
    /// <summary>Proves settings and attributes this build does not know survive its saves, in the file and when the file
    /// is gone and written anew, and that saving again adds nothing.  A feature's node used to be emptied first, which the
    /// merge then took for settings removed here.</summary>
    [ Test ]
    procedure Store_KeepsWhatThisBuildDoesNotKnow;
    /// <summary>Proves a setting read again from the file and then set back to what this IDE had before is saved.  It equalled
    /// what this IDE last saved, so nothing was written, and no message said so.</summary>
    [ Test ]
    procedure SettingTakenFromTheFile_SetBack_IsSaved;
    /// <summary>Proves the same when another feature saves in between: that save must not bring back the value this IDE had
    /// before as the one to compare with.</summary>
    [ Test ]
    procedure SettingTakenFromTheFile_SetBackAfterAnotherSave_IsSaved;
    /// <summary>Proves a change whose save failed is still saved after the feature has read the setting again: by the next
    /// save of any feature, together with what the other IDE stored.  The file's value replaced it, so it was lost without a
    /// message when the IDE closed.</summary>
    [ Test ]
    procedure ChangeWhoseSaveFailed_SurvivesTakingFromTheFile;
    /// <summary>Proves the same when the change differs from the file only since the other IDE changed the setting: no save
    /// failed since, so nothing else has marked it.</summary>
    [ Test ]
    procedure ChangeNotInTheFile_IsMarkedWhenTaking;
    /// <summary>Proves a change whose save failed is written by the next save of another feature, and leaves the other IDE's
    /// newer setting of the same feature alone.</summary>
    [ Test ]
    procedure ChangeWhoseSaveFailed_SavedWithAnotherFeature;
    /// <summary>Proves taking a setting is no change by itself: a save then writes nothing.</summary>
    [ Test ]
    procedure SettingTakenFromTheFile_Kept_WritesNothing;
    /// <summary>Proves what a feature started with is recorded once: a choice whose save failed is still a change when the
    /// feature starts again in the same session, and wins over what the other IDE has stored since.</summary>
    [ Test ]
    procedure ChoiceWhoseSaveFailed_IsNotTheStartValue;
    /// <summary>Proves a file another program holds for a moment while this IDE saves is read once it is free, so the other
    /// IDE's change stays.  One failed read made the save write this IDE's settings over all of them.</summary>
    [ Test ]
    procedure FileHeldForAMoment_OtherIdesChangeKept;
    /// <summary>Proves a file that stays unreadable is not written over: the save fails with a reason, and the next one
    /// saves the change after all, with the other IDE's.</summary>
    [ Test ]
    procedure FileHeldThroughout_SaveFailsAndIsRetried;
    /// <summary>Proves a file damaged since this IDE loaded it is moved aside with its content intact and reported, and this
    /// IDE's settings written: it was replaced without a word, and with it what another IDE had saved there.</summary>
    /// <param name="AHow">How it is damaged.</param>
    [ Test ]
    [ NamedTestCase( 'CutShort', 'CutShort' ) ]
    [ NamedTestCase( 'NotUtf8', 'NotUtf8' ) ]
    [ NamedTestCase( 'Empty', 'Empty' ) ]
    [ NamedTestCase( 'InsideTheTag', 'InsideTheTag' ) ]
    procedure FileDamagedMeanwhile_MovedAsideAndReported( const AHow: string );
    /// <summary>Proves that when the damaged file was moved aside and the save then failed, the message says there is no
    /// settings file now, and where the old one is, instead of claiming that this IDE's settings took its place; and that
    /// the next save writes them.</summary>
    [ Test ]
    procedure FileDamagedAndSaveFails_SaysThereIsNone;
    /// <summary>Proves a merge that could not be loaded again is not saved: the save fails with a reason and the file stays
    /// as it was.  Here a file changed by hand uses a prefix that only its own root element declares.</summary>
    [ Test ]
    procedure MergeThatWouldNotLoad_NotSaved;
    /// <summary>Proves a file in another encoding it declares is no damage: its text and both IDEs' changes are kept, and it
    /// is saved as UTF-8.  The second IDE's save wrote its settings over all of the first one's.</summary>
    [ Test ]
    procedure FileInAnotherEncoding_BothChangesKept;
    /// <summary>Proves a save does not go ahead while another IDE is saving: it fails with a reason, and the next one saves
    /// the change.  The other IDE runs as administrator here, whose lock this one may wait for but not fully open.</summary>
    [ Test ]
    procedure OtherIdeSaving_SaveFailsAndIsRetried;
    /// <summary>Proves a document written to memory is the same, byte for byte, as the file the XML backend writes, however
    /// it was read: that text is compared and merged, and then saved.</summary>
    /// <param name="AHow">What the document was read from.</param>
    [ Test ]
    [ NamedTestCase( 'New', 'New' ) ]
    [ NamedTestCase( 'Tabs', 'Tabs' ) ]
    [ NamedTestCase( 'Bom', 'Bom' ) ]
    [ NamedTestCase( 'NoDeclaration', 'NoDeclaration' ) ]
    [ NamedTestCase( 'Windows1252', 'Windows1252' ) ]
    procedure DocumentInMemory_SameBytesAsFile( const AHow: string );
    /// <summary>Proves a document without a way to report an unreadable file is refused.</summary>
    [ Test ]
    procedure NoReport_Raises;
  end;

implementation

uses
  System.IOUtils, System.Variants, System.Hash, System.SyncObjs, Winapi.Windows, SimpleXmlIntf, SimpleXmlImport;

const
  /// <summary>A process id Windows never gives out while so few processes run.</summary>
  cNoProcess        = $7FFFFFFC;
  /// <summary>A start time no process of today has.</summary>
  cSomeStart        = '01D0000000000000';

{ TTestFeature }

constructor TTestFeature.Create;
begin
  inherited Create;
  FNames            := TStringList.Create;
  FChoice           := tcSecond;
  FCount            := 5;
end;

destructor TTestFeature.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

function TTestFeature.GetNames: TStrings;
begin
  Result            := FNames;
end;

procedure TTestFeature.SetNames( const AValue: TStrings );
begin
  FNames.Assign( AValue );
end;

{ TTestSettingsDocument }

procedure TTestSettingsDocument.Setup;
begin
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtTest-' + TGUID.NewGuid.ToString );
  ForceDirectories( FFolder );
  FFileName         := TPath.Combine( FFolder, 'DDevExtensions.xml' );
end;

procedure TTestSettingsDocument.TearDown;
begin
  if DirectoryExists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  // the fixture outlives the test: a string kept here counts as memory the test leaked
  FFolder           := '';
  FFileName         := '';
  FReported         := '';
end;

function TTestSettingsDocument.OpenDocument: TConfiguration;
begin
  Result            := TConfiguration.Create(
    procedure( AProblem: string )
    begin
      FReported     := FReported + AProblem;
    end );
  try
    Result.LoadFromFile( FFileName );
  except
    Result.Free;
    raise;
  end;
end;

procedure TTestSettingsDocument.Change( ADocument: TConfiguration; const AFeature, ASetting, AValue: string );
begin
  TConfiguration.GetNode( ADocument.GetNode( AFeature ), ASetting ).Attributes[ 'Value' ] := AValue;
  ADocument.Modified( AFeature );
end;

function TTestSettingsDocument.Stored( const AFeature, ASetting: string ): string;
begin
  var Document      := OpenDocument;
  try
    Result          := VarToStr( TConfiguration.GetNode( Document.GetNode( AFeature ), ASetting ).Attributes[ 'Value' ] );
  finally
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.ChangeThatIsNotSaved( ADocument: TConfiguration );
begin
  Change( ADocument, 'One', 'X', '1' );
  Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ) );
  try
    ADocument.BeginUpdate;
    Change( ADocument, 'One', 'X', '2' );
    ADocument.EndUpdate;
  finally
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL ) );
  end;
end;

procedure TTestSettingsDocument.GiveNotesTo( AProcessId: Cardinal; const AStart: string );
begin
  var aNotes        := TDirectory.GetFiles( FFolder, Format( '*-%d-*.txt', [ GetCurrentProcessId ] ) );
  Assert.AreNotEqual<Integer>( 0, Length( aNotes ), 'control: a note names this process' );
  for var sNote in aNotes do
  begin
    var iProcess    := sNote.LastIndexOf( Format( '-%d-', [ GetCurrentProcessId ] ) );
    Assert.IsTrue( RenameFile( sNote, sNote.Substring( 0, iProcess ) + Format( '-%d-%s.txt', [ AProcessId, AStart ] ) ) );
  end;
end;

procedure TTestSettingsDocument.Properties_RoundTrip;
begin
  var Document      := OpenDocument;
  var Saved         := TTestFeature.Create;
  var Loaded        := TTestFeature.Create;
  try
    Saved.Active    := True;
    Saved.Choice    := tcThird;
    Saved.Count     := -42;
    Saved.Title     := 'A & B <c>';
    Saved.Names.Add( 'with space' );
    Saved.Names.Add( 'plain' );
    SavePropertiesToXml( Saved, Document.GetNode( 'Feature' ) );
    LoadPropertiesFromXml( Loaded, Document.GetNode( 'Feature' ) );
    Assert.IsTrue( Loaded.Active, 'Active' );
    Assert.AreEqual( Ord( tcThird ), Ord( Loaded.Choice ), 'Choice' );
    Assert.AreEqual( -42, Loaded.Count, 'Count' );
    Assert.AreEqual( 'A & B <c>', Loaded.Title, 'Title' );
    Assert.AreEqual( '"with space",plain', Loaded.Names.CommaText, 'Names' );
  finally
    Loaded.Free;
    Saved.Free;
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.DroppedProperties_AreIgnored_RestLoads;
begin
  var Document      := OpenDocument;
  var Feature       := TTestFeature.Create;
  try
    var Node        := Document.GetNode( 'Feature' );
    TConfiguration.GetNode( Node, 'CheckMemoryLeaks' ).Attributes[ 'Value' ] := 'False';
    TConfiguration.GetNode( Node, 'MemoryLeakIgnorePatterns' ).NodeValue := 'TFoo*';
    TConfiguration.GetNode( Node, 'Count' ).Attributes[ 'Value' ] := 9;
    TConfiguration.GetNode( Node, 'Title' ).NodeValue := 'kept';
    LoadPropertiesFromXml( Feature, Node );
    Assert.AreEqual( 9, Feature.Count, 'Count' );
    Assert.AreEqual( 'kept', Feature.Title, 'Title' );

    Feature.Count   := 10;
    SavePropertiesToXml( Feature, Node );
    LoadPropertiesFromXml( Feature, Node );
    Assert.AreEqual( 10, Feature.Count, 'saved over the old node' );
  finally
    Feature.Free;
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.BadActive_KeepsDefault_RestLoads;
begin
  var Document      := OpenDocument;
  var Feature       := TTestFeature.Create;
  try
    Feature.Active  := True;
    var Node        := Document.GetNode( 'Feature' );
    Node.Attributes[ 'Active' ] := 'Yes';
    TConfiguration.GetNode( Node, 'Count' ).Attributes[ 'Value' ] := 9;
    LoadPropertiesFromXml( Feature, Node );
    Assert.IsTrue( Feature.Active, 'the default stays' );
    Assert.AreEqual( 9, Feature.Count, 'the rest loads' );
  finally
    Feature.Free;
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.BadEnumAndInteger_KeepDefaults_RestLoads;
begin
  var Document      := OpenDocument;
  var Feature       := TTestFeature.Create;
  try
    var Node        := Document.GetNode( 'Feature' );
    Node.Attributes[ 'Active' ] := 'True';
    TConfiguration.GetNode( Node, 'Choice' ).Attributes[ 'Value' ] := 'tcGone';
    TConfiguration.GetNode( Node, 'Count' ).Attributes[ 'Value' ] := 'many';
    TConfiguration.GetNode( Node, 'Title' ).NodeValue := 'kept';
    LoadPropertiesFromXml( Feature, Node );
    Assert.AreEqual( Ord( tcSecond ), Ord( Feature.Choice ), 'Choice' );
    Assert.AreEqual( 5, Feature.Count, 'Count' );
    Assert.AreEqual( 'kept', Feature.Title, 'Title' );
    Assert.IsTrue( Feature.Active, 'Active' );
  finally
    Feature.Free;
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.UnsupportedKind_Raises_StoredValueStays;
begin
  var Document      := OpenDocument;
  var Feature       := TTestUnsupportedFeature.Create;
  try
    var Node        := Document.GetNode( 'Feature' );
    TConfiguration.GetNode( Node, 'Big' ).Attributes[ 'Value' ] := '7';
    Assert.WillRaise(
      procedure
      begin
        SavePropertiesToXml( Feature, Node );
      end, EInvalidOpException, 'saving' );
    Assert.AreEqual( '7', VarToStr( TConfiguration.GetNode( Node, 'Big' ).Attributes[ 'Value' ] ), 'the stored value' );
    Assert.WillRaise(
      procedure
      begin
        LoadPropertiesFromXml( Feature, Node );
      end, EInvalidOpException, 'loading' );
  finally
    Feature.Free;
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.ChangeNeverSaved_ToldAtTheNextStart_Once;
begin
  var Document      := OpenDocument;
  try
    ChangeThatIsNotSaved( Document );
    Assert.AreEqual( '', FReported, 'nothing is shown while a batch ends' );
  finally
    Document.Free;
  end;
  GiveNotesTo( cNoProcess, cSomeStart );
  Assert.AreEqual( '1', Stored( 'One', 'X' ), 'control: the change is lost' );
  Assert.Contains( FReported, FFileName, 'told at the next start' );
  Assert.Contains( FReported, 'could not save' );
  FReported         := '';
  Assert.AreEqual( '1', Stored( 'One', 'X' ) );
  Assert.AreEqual( '', FReported, 'told once' );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'nothing is left beside the settings file' );
end;

procedure TTestSettingsDocument.OtherIdesNote_LeftAlone;
const
  cOther            = {$IFDEF CPUX64} '32' {$ELSE} '64' {$ENDIF};
begin
  var sNote         := FFileName + '.not-saved-' + cOther + '.txt';
  TFile.WriteAllText( sNote, 'disk full' );
  var Document      := OpenDocument;
  try
    Assert.AreEqual( '', FReported );
    Change( Document, 'One', 'X', '1' );
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ) );
    try
      Document.BeginUpdate;
      Change( Document, 'One', 'X', '2' );
      Document.EndUpdate;
    finally
      Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL ) );
    end;
    Assert.AreEqual<Integer>( 3, Length( TDirectory.GetFiles( FFolder ) ), 'each has its own' );
    Document.BeginUpdate;
    Document.EndUpdate;
  finally
    Document.Free;
  end;
  Assert.AreEqual( 'disk full', TFile.ReadAllText( sNote ), 'the other one is still there' );
end;

procedure TTestSettingsDocument.RunningIdesNote_LeftUntilItHasEnded;
begin
  var Running       := OpenDocument;
  try
    ChangeThatIsNotSaved( Running );
    var Second      := OpenDocument; // this process stands for the one that runs
    try
      Assert.AreEqual( '', FReported, 'not told' );
      Assert.AreEqual<Integer>( 2, Length( TDirectory.GetFiles( FFolder ) ), 'the note is there still' );
      Change( Second, 'Two', 'X', '1' );
      Assert.AreEqual<Integer>( 2, Length( TDirectory.GetFiles( FFolder ) ), 'a save of the second one leaves it too' );
    finally
      Second.Free;
    end;
  finally
    Running.Free;
  end;
  GiveNotesTo( cNoProcess, cSomeStart );
  OpenDocument.Free;
  Assert.Contains( FReported, 'could not save', 'told once it has ended' );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'and deleted' );
end;

procedure TTestSettingsDocument.NoteOfAReusedProcessId_Told;
begin
  var Document      := OpenDocument;
  try
    ChangeThatIsNotSaved( Document );
  finally
    Document.Free;
  end;
  GiveNotesTo( GetCurrentProcessId, cSomeStart );
  OpenDocument.Free;
  Assert.Contains( FReported, 'could not save' );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'deleted' );
end;

procedure TTestSettingsDocument.OlderVersionsNote_ToldOnce;
const
  cThis             = {$IFDEF CPUX64} '64' {$ELSE} '32' {$ENDIF};
begin
  TFile.WriteAllText( FFileName + '.not-saved-' + cThis + '.txt', 'disk full', TEncoding.UTF8 );
  OpenDocument.Free;
  Assert.Contains( FReported, 'could not save' );
  Assert.Contains( FReported, 'disk full', 'the reason' );
  Assert.AreEqual<Integer>( 0, Length( TDirectory.GetFiles( FFolder ) ), 'deleted' );
end;

function TTestSettingsDocument.NoteOfTheClose: string;
begin
  var Document      := OpenDocument;
  try
    Change( Document, 'Ours', 'X', '1' );
    TFile.WriteAllText( FFileName, '<DDevExtensions><Trunc' );
    Document.KeepProblemsForNextStart;
    Change( Document, 'Ours', 'X', '2' );
  finally
    Document.Free;
  end;
  GiveNotesTo( cNoProcess, cSomeStart );
  var aNotes        := TDirectory.GetFiles( FFolder, '*.found-at-close-*' );
  Assert.AreEqual<Integer>( 1, Length( aNotes ), 'control: there is a note' );
  Result            := aNotes[ 0 ];
end;

function TTestSettingsDocument.Hold( const AFileName: string; AShare: Cardinal ): THandle;
begin
  Result            := CreateFile( PChar( AFileName ), GENERIC_READ, AShare, nil, OPEN_EXISTING, 0, 0 );
  Assert.AreNotEqual<THandle>( INVALID_HANDLE_VALUE, Result, 'control: held' );
end;

procedure TTestSettingsDocument.UnreadableNoteOfTheClose_ToldOnce;
begin
  var hNote         := Hold( NoteOfTheClose, FILE_SHARE_DELETE );
  try
    OpenDocument.Free;
  finally
    CloseHandle( hNote );
  end;
  Assert.Contains( FReported, 'When Delphi last closed' );
  Assert.Contains( FReported, FFileName );
  Assert.Contains( FReported, '.corrupt-', 'where to look' );
  FReported         := '';
  OpenDocument.Free;
  Assert.AreEqual( '', FReported, 'told once' );
end;

procedure TTestSettingsDocument.HeldNoteOfTheClose_ToldOnceItCanBeRead;
begin
  var hNote         := Hold( NoteOfTheClose, 0 );
  try
    OpenDocument.Free;
    Assert.AreEqual( '', FReported, 'not while it is held' );
  finally
    CloseHandle( hNote );
  end;
  OpenDocument.Free;
  Assert.Contains( FReported, FFileName + '.corrupt-', 'its text' );
  FReported         := '';
  OpenDocument.Free;
  Assert.AreEqual( '', FReported, 'told once' );
end;

procedure TTestSettingsDocument.FileDamagedAtClose_ToldAtTheNextStart;
begin
  var Document      := OpenDocument;
  try
    Change( Document, 'Ours', 'X', '1' );
    TFile.WriteAllText( FFileName, '<DDevExtensions><Trunc' );
    Document.BeginUpdate;
    Document.KeepProblemsForNextStart;
    Change( Document, 'Ours', 'X', '2' );
    Document.EndUpdate;
  finally
    Document.Free;
  end;
  Assert.AreEqual( '', FReported, 'nothing is shown at the close' );
  GiveNotesTo( cNoProcess, cSomeStart );
  Assert.AreEqual( '2', Stored( 'Ours', 'X' ), 'control: the settings took its place' );
  Assert.Contains( FReported, 'When Delphi last closed' );
  Assert.Contains( FReported, FFileName + '.corrupt-', 'where it went' );
  FReported         := '';
  OpenDocument.Free;
  Assert.AreEqual( '', FReported, 'told once' );
end;

procedure TTestSettingsDocument.ChangeSavedLater_NotTold;
begin
  var Document      := OpenDocument;
  try
    Change( Document, 'One', 'X', '1' );
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ) );
    try
      Document.BeginUpdate;
      Change( Document, 'One', 'X', '2' );
      Document.EndUpdate;
    finally
      Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL ) );
    end;
    Assert.AreEqual<Integer>( 2, Length( TDirectory.GetFiles( FFolder ) ), 'control: the failure is noted' );
    Document.BeginUpdate;
    Document.EndUpdate;
  finally
    Document.Free;
  end;
  Assert.AreEqual( '2', Stored( 'One', 'X' ), 'control: saved after all' );
  Assert.AreEqual( '', FReported );
end;

procedure TTestSettingsDocument.FailedSaveOfNothing_NotTold;
begin
  var Document      := OpenDocument;
  try
    // A folder in the file's place: there is no file, so a save writes one, and cannot
    ForceDirectories( FFileName );
    Document.BeginUpdate;
    Document.Modified( 'One' );
    Assert.AreNotEqual( '', Document.EndUpdateReportingFailure, 'control: the save fails' );
    Document.BeginUpdate;
    Document.EndUpdate;
  finally
    Document.Free;
  end;
  Assert.IsTrue( RemoveDir( FFileName ) );
  OpenDocument.Free;
  Assert.AreEqual( '', FReported );
end;

procedure TTestSettingsDocument.DamagedFile_ReportedAndMovedAside;
begin
  TFile.WriteAllText( FFileName, '<DDevExtensions><Trunc' );
  var Document      := OpenDocument;
  try
    Assert.Contains( FReported, FFileName, 'the file is named' );
    Assert.IsFalse( FileExists( FFileName ), 'moved aside' );
    var Files       := TDirectory.GetFiles( FFolder );
    Assert.AreEqual<Integer>( 1, Length( Files ) );
    Assert.AreEqual( '<DDevExtensions><Trunc', TFile.ReadAllText( Files[ 0 ] ), 'the only copy is intact' );
    Change( Document, 'Feature', 'Count', '3' );
  finally
    Document.Free;
  end;
  Assert.AreEqual( '3', Stored( 'Feature', 'Count' ), 'a fresh file is written' );
end;

procedure TTestSettingsDocument.DamagedFileOfInvalidBytes_MovedAside;
begin
  // An XML declaration, so the loader tries its repair; then bytes that are no UTF-8 sequence
  TFile.WriteAllBytes( FFileName, TEncoding.ASCII.GetBytes( '<?xml version="1.0"?><DDevExtensions><A>' ) +
    [ $FF, $FE, $C3, $28 ] );
  var Document      := OpenDocument;
  try
    Assert.Contains( FReported, FFileName, 'the file is named' );
    Assert.IsFalse( FileExists( FFileName ), 'a damaged file was left in the way' );
    Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'the only copy is kept aside' );
  finally
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.LockedFile_ReportedAndNeverOverwritten;
begin
  var Other         := OpenDocument;
  try
    Change( Other, 'Feature', 'Count', '1' );
  finally
    Other.Free;
  end;

  var Document: TConfiguration;
  var Lock          := TFileStream.Create( FFileName, fmOpenRead or fmShareExclusive );
  try
    Document        := OpenDocument;
  finally
    Lock.Free;
  end;
  try
    Assert.Contains( FReported, 'will not be saved this session' );
    Assert.IsTrue( Document.SavesBlocked );
    Document.BeginUpdate;
    Assert.AreEqual( '', Document.EndUpdateReportingFailure, 'nothing changed, so nothing is lost' );
    Document.BeginUpdate;
    Change( Document, 'Feature', 'Count', '2' );
    Assert.Contains( Document.EndUpdateReportingFailure, 'until the IDE is restarted' );
    // OK in the Options dialog marks every page it showed, altered or not
    Document.BeginUpdate;
    Document.Modified( 'Feature' );
    Assert.AreEqual( '', Document.EndUpdateReportingFailure, 'marked only: nothing more is lost' );
  finally
    Document.Free;
  end;
  Assert.AreEqual( '1', Stored( 'Feature', 'Count' ) );
end;

procedure TTestSettingsDocument.Batch_WritesOnceAtTheEnd;
begin
  var Document      := OpenDocument;
  try
    Document.BeginUpdate;
    Change( Document, 'One', 'X', '1' );
    Document.BeginUpdate;
    Change( Document, 'Two', 'Y', '2' );
    Document.EndUpdate;
    Assert.IsFalse( FileExists( FFileName ), 'nothing before the outer end' );
    Assert.AreEqual( '', Document.EndUpdateReportingFailure );
  finally
    Document.Free;
  end;
  Assert.AreEqual( '1', Stored( 'One', 'X' ) );
  Assert.AreEqual( '2', Stored( 'Two', 'Y' ) );
end;

procedure TTestSettingsDocument.MarkedButUnaltered_FileNotWritten;
begin
  var Document      := OpenDocument;
  try
    Change( Document, 'One', 'X', '1' );
    var OldTime     := EncodeDate( 2020, 1, 1 );
    TFile.SetLastWriteTime( FFileName, OldTime );
    Document.Modified( 'One' );
    Assert.IsTrue( OldTime = TFile.GetLastWriteTime( FFileName ), 'marked only: not written' );
    Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'no temporary file is left' );
    Change( Document, 'One', 'X', '2' );
    Assert.IsFalse( OldTime = TFile.GetLastWriteTime( FFileName ), 'altered: written' );
  finally
    Document.Free;
  end;
end;

procedure TTestSettingsDocument.FailedSave_ReturnedAndRetried;
begin
  var Document      := OpenDocument;
  try
    Change( Document, 'One', 'X', '1' );
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ) );
    Document.BeginUpdate;
    Change( Document, 'One', 'X', '2' );
    Assert.Contains( Document.EndUpdateReportingFailure, FFileName );
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL ) );
    Assert.AreEqual( '1', Stored( 'One', 'X' ), 'the old file is intact' );

    Document.BeginUpdate;
    Assert.AreEqual( '', Document.EndUpdateReportingFailure );
  finally
    Document.Free;
  end;
  Assert.AreEqual( '2', Stored( 'One', 'X' ), 'saved by the next batch' );
end;

procedure TTestSettingsDocument.TwoIdes_SameFeature_BothChangesKept;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.BeginUpdate;
    Change( First, 'Feature', 'X', '1' );
    Change( First, 'Feature', 'Y', '1' );
    First.EndUpdate;
    Second          := OpenDocument;
    Change( First, 'Feature', 'X', '2' );
    Change( Second, 'Feature', 'Y', '7' );
    Assert.AreEqual( '2', Stored( 'Feature', 'X' ), 'the second IDE must not revert X' );
    Assert.AreEqual( '7', Stored( 'Feature', 'Y' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.TwoIdes_SettingNeverStored_DefaultDoesNotWin( AStored: Boolean );
begin
  if AStored then
  begin
    var Older       := OpenDocument;
    try
      Change( Older, 'Feature', 'Title', 'old' );
    finally
      Older.Free;
    end;
  end;
  var Feature       := TTestFeature.Create;
  var WriteFeature: TProc<IXmlNode> :=
    procedure( Node: IXmlNode )
    begin
      SavePropertiesToXml( Feature, Node );
    end;
  var First         := OpenDocument;
  var Second        := OpenDocument;
  try
    First.RecordStart( 'Feature', WriteFeature );
    Second.RecordStart( 'Feature', WriteFeature );
    Feature.Active  := True;
    Feature.Count   := 7;
    SavePropertiesToXml( Feature, Second.GetNode( 'Feature' ) );
    Second.Modified( 'Feature' );

    Feature.Active  := False;
    Feature.Count   := 5;
    Feature.Choice  := tcThird;
    SavePropertiesToXml( Feature, First.GetNode( 'Feature' ) );
    First.Modified( 'Feature' );
    // The other IDE's value must also outlive a second save
    Feature.Choice  := tcFirst;
    SavePropertiesToXml( Feature, First.GetNode( 'Feature' ) );
    First.Modified( 'Feature' );
  finally
    Second.Free;
    First.Free;
    Feature.Free;
  end;

  var Reread        := OpenDocument;
  var Loaded        := TTestFeature.Create;
  try
    LoadPropertiesFromXml( Loaded, Reread.GetNode( 'Feature' ) );
    Assert.AreEqual( 7, Loaded.Count, 'a child the other IDE set' );
    Assert.IsTrue( Loaded.Active, 'an attribute the other IDE set' );
    Assert.AreEqual( Ord( tcFirst ), Ord( Loaded.Choice ), 'changed here' );
  finally
    Loaded.Free;
    Reread.Free;
  end;
end;

/// <summary>Writes one setting, as a feature with a single one does.</summary>
/// <param name="ASetting">The setting's node.</param>
/// <param name="AValue">Its value.</param>
/// <returns>The writer.</returns>
function Writing( const ASetting, AValue: string ): TProc<IXmlNode>;
begin
  Result            :=
    procedure( Node: IXmlNode )
    begin
      TConfiguration.GetNode( Node, ASetting ).Attributes[ 'Value' ] := AValue;
    end;
end;

procedure TTestSettingsDocument.Store_KeepsWhatThisBuildDoesNotKnow;
begin
  TFile.WriteAllText( FFileName, '<DDevExtensions><Feature Active="True" NewAttr="a"><New Value="5"><Deep>x</Deep></New>' +
    '<Count Value="1"/></Feature></DDevExtensions>' );
  var Feature       := TTestFeature.Create;
  var Document      := OpenDocument;
  try
    var WriteFeature: TProc<IXmlNode> :=
      procedure( Node: IXmlNode )
      begin
        SavePropertiesToXml( Feature, Node );
      end;
    LoadPropertiesFromXml( Feature, Document.GetNode( 'Feature' ) );
    Document.RecordStart( 'Feature', WriteFeature );
    for var NewCount in [ 2, 3 ] do
    begin
      Feature.Count := NewCount;
      Document.Store( 'Feature', WriteFeature );
      Assert.AreEqual( '5', Stored( 'Feature', 'New' ), 'the unknown setting' );
    end;
    Assert.IsTrue( System.SysUtils.DeleteFile( FFileName ) );
    Feature.Count   := 4;
    Document.Store( 'Feature', WriteFeature );
  finally
    Document.Free;
    Feature.Free;
  end;

  var Reread        := OpenDocument;
  try
    var Node        := Reread.GetNode( 'Feature' );
    Assert.AreEqual( 'a', VarToStr( Node.Attributes[ 'NewAttr' ] ), 'the unknown attribute' );
    Assert.AreEqual( 'x', VarToStr( Node.ChildNodes.FindNode( 'New' ).ChildNodes.FindNode( 'Deep' ).NodeValue ) );
    Assert.AreEqual( '4', Stored( 'Feature', 'Count' ) );
    Assert.AreEqual( 5, Node.ChildNodes.Count, 'New, Choice, Count, Names and Title, each once' );
  finally
    Reread.Free;
  end;
end;

procedure TTestSettingsDocument.SettingTakenFromTheFile_SetBack_IsSaved;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.Store( 'Feature', Writing( 'Groups', 'X,Y' ) );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Groups', 'X' ) );
    First.RecordTaken( 'Feature', Writing( 'Groups', 'X' ), Writing( 'Groups', 'X' ) );
    First.Store( 'Feature', Writing( 'Groups', 'X,Y' ) );
    Assert.AreEqual( 'X,Y', Stored( 'Feature', 'Groups' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.SettingTakenFromTheFile_SetBackAfterAnotherSave_IsSaved;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.Store( 'Feature', Writing( 'Groups', 'X,Y' ) );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Groups', 'X' ) );
    First.RecordTaken( 'Feature', Writing( 'Groups', 'X' ), Writing( 'Groups', 'X' ) );
    First.Store( 'Another', Writing( 'Size', '1' ) );
    Assert.AreEqual( 'X', Stored( 'Feature', 'Groups' ), 'the other save leaves it alone' );
    First.Store( 'Feature', Writing( 'Groups', 'X,Y' ) );
    Assert.AreEqual( 'X,Y', Stored( 'Feature', 'Groups' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.SettingTakenFromTheFile_Kept_WritesNothing;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.Store( 'Feature', Writing( 'Size', '1' ) );
    First.Store( 'Feature', Writing( 'Groups', 'X,Y' ) );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Groups', 'X' ) );
    var OldTime     := EncodeDate( 2020, 1, 1 );
    TFile.SetLastWriteTime( FFileName, OldTime );
    First.RecordTaken( 'Feature', Writing( 'Groups', 'X' ), Writing( 'Groups', 'X' ) );
    First.Store( 'Feature', Writing( 'Groups', 'X' ) );
    Assert.IsTrue( OldTime = TFile.GetLastWriteTime( FFileName ), 'not written' );
    First.Store( 'Feature', Writing( 'Size', '2' ) );
    Assert.AreEqual( 'X', Stored( 'Feature', 'Groups' ) );
    Assert.AreEqual( '2', Stored( 'Feature', 'Size' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.StoreFails( ADocument: TConfiguration; const ASetting, AValue: string );
begin
  Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_READONLY ) );
  try
    Assert.WillRaise(
      procedure
      begin
        ADocument.Store( 'Feature', Writing( ASetting, AValue ) );
      end, EInOutError );
  finally
    Assert.IsTrue( SetFileAttributes( PChar( FFileName ), FILE_ATTRIBUTE_NORMAL ) );
  end;
end;

procedure TTestSettingsDocument.ChangeWhoseSaveFailed_SurvivesTakingFromTheFile;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.Store( 'Feature', Writing( 'Groups', 'X' ) );
    StoreFails( First, 'Groups', 'X,Y' );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Groups', 'X,Z' ) );
    First.RecordTaken( 'Feature', Writing( 'Groups', 'X,Z' ), Writing( 'Groups', 'X,Z,Y' ) );
    Assert.AreEqual( 'X,Z', Stored( 'Feature', 'Groups' ), 'taking writes nothing' );
    First.Store( 'Another', Writing( 'Size', '1' ) );
    Assert.AreEqual( 'X,Z,Y', Stored( 'Feature', 'Groups' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.ChangeNotInTheFile_IsMarkedWhenTaking;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.Store( 'Feature', Writing( 'Groups', 'X,Y' ) );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Groups', 'X,Z' ) );
    First.RecordTaken( 'Feature', Writing( 'Groups', 'X,Z' ), Writing( 'Groups', 'X,Z,Y' ) );
    First.BeginUpdate;
    First.EndUpdate;
    Assert.AreEqual( 'X,Z,Y', Stored( 'Feature', 'Groups' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.ChangeWhoseSaveFailed_SavedWithAnotherFeature;
begin
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.Store( 'Feature', Writing( 'Groups', 'X' ) );
    First.Store( 'Feature', Writing( 'Width', '1' ) );
    StoreFails( First, 'Groups', 'X,Y' );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Width', '2' ) );
    First.Store( 'Another', Writing( 'Size', '1' ) );
    Assert.AreEqual( 'X,Y', Stored( 'Feature', 'Groups' ) );
    Assert.AreEqual( '2', Stored( 'Feature', 'Width' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.ChoiceWhoseSaveFailed_IsNotTheStartValue;
begin
  var Other         := OpenDocument;
  try
    Other.Store( 'Another', Writing( 'X', '1' ) );
  finally
    Other.Free;
  end;
  var First         := OpenDocument;
  var Second: TConfiguration := nil;
  try
    First.RecordStart( 'Feature', Writing( 'Ticked', 'False' ) );
    StoreFails( First, 'Ticked', 'True' );
    Second          := OpenDocument;
    Second.Store( 'Feature', Writing( 'Ticked', 'False' ) );

    First.RecordStart( 'Feature', Writing( 'Ticked', 'True' ) ); // opened again, showing the unsaved choice
    First.Store( 'Feature', Writing( 'Ticked', 'True' ) );
    Assert.AreEqual( 'True', Stored( 'Feature', 'Ticked' ) );
  finally
    Second.Free;
    First.Free;
  end;
end;

procedure TTestSettingsDocument.FileHeldForAMoment_OtherIdesChangeKept;
begin
  var Here          := OpenDocument;
  var Other         := OpenDocument;
  try
    Change( Other, 'Theirs', 'X', 'other' );
    var Lock        := TFileStream.Create( FFileName, fmOpenRead or fmShareExclusive );
    var Holder      := TThread.CreateAnonymousThread(
      procedure
      begin
        Sleep( 120 );
        Lock.Free;
      end );
    Holder.FreeOnTerminate := False;
    Holder.Start;
    try
      Change( Here, 'Ours', 'X', 'here' );
    finally
      Holder.WaitFor;
      Holder.Free;
    end;
  finally
    Other.Free;
    Here.Free;
  end;
  Assert.AreEqual( 'here', Stored( 'Ours', 'X' ) );
  Assert.AreEqual( 'other', Stored( 'Theirs', 'X' ), 'the other IDE''s change was written over' );
end;

procedure TTestSettingsDocument.FileHeldThroughout_SaveFailsAndIsRetried;
begin
  var Here          := OpenDocument;
  var Other         := OpenDocument;
  try
    Change( Other, 'Theirs', 'X', 'other' );
    var Lock        := TFileStream.Create( FFileName, fmOpenRead or fmShareExclusive );
    try
      Here.BeginUpdate;
      Change( Here, 'Ours', 'X', 'here' );
      Assert.Contains( Here.EndUpdateReportingFailure, FFileName, 'the reason names the file' );
    finally
      Lock.Free;
    end;
    Here.BeginUpdate;
    Assert.AreEqual( '', Here.EndUpdateReportingFailure );
  finally
    Other.Free;
    Here.Free;
  end;
  Assert.AreEqual( '', FReported, 'a file in use is not damaged' );
  Assert.AreEqual( 'here', Stored( 'Ours', 'X' ) );
  Assert.AreEqual( 'other', Stored( 'Theirs', 'X' ) );
end;

procedure TTestSettingsDocument.FileDamagedMeanwhile_MovedAsideAndReported( const AHow: string );
begin
  var aDamaged: TBytes;
  if AHow = 'CutShort' then
    aDamaged        := TEncoding.ASCII.GetBytes( '<DDevExtensions><Theirs X="1"/><Trunc' )
  else if AHow = 'NotUtf8' then
    aDamaged        := TEncoding.ASCII.GetBytes( '<DDevExtensions><Theirs X="' ) + [ $E9 ] +
      TEncoding.ASCII.GetBytes( '"/></DDevExtensions>' )
  else if AHow = 'InsideTheTag' then
    aDamaged        := TEncoding.ASCII.GetBytes( '<DDevExtensions><Theirs X=1/></DDevExtensions>' );
  var Here          := OpenDocument;
  try
    Change( Here, 'Ours', 'X', '1' );
    TFile.WriteAllBytes( FFileName, aDamaged );
    Change( Here, 'Ours', 'X', '2' );
  finally
    Here.Free;
  end;
  Assert.Contains( FReported, FFileName + '.corrupt-', 'where it went' );
  Assert.Contains( FReported, 'take its place' );
  Assert.AreEqual( '2', Stored( 'Ours', 'X' ) );
  var aAside        := TDirectory.GetFiles( FFolder, '*.corrupt-*' );
  Assert.AreEqual<Integer>( 1, Length( aAside ), 'files set aside' );
  Assert.AreEqual( TEncoding.ANSI.GetString( aDamaged ), TEncoding.ANSI.GetString( TFile.ReadAllBytes( aAside[ 0 ] ) ), False,
    'the only copy is intact' );
end;

procedure TTestSettingsDocument.MergeThatWouldNotLoad_NotSaved;
const
  cByHand           = '<DDevExtensions xmlns:p="urn:p"><Theirs p:X="1"/></DDevExtensions>';
begin
  var Here          := OpenDocument;
  try
    Change( Here, 'Ours', 'X', '1' );
    TFile.WriteAllText( FFileName, cByHand );
    Here.BeginUpdate;
    Change( Here, 'Ours', 'X', '2' );
    Assert.Contains( Here.EndUpdateReportingFailure, 'could not be merged' );
  finally
    Here.Free;
  end;
  Assert.AreEqual( cByHand, TFile.ReadAllText( FFileName ), False );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'nothing is left beside it' );
end;

procedure TTestSettingsDocument.FileInAnotherEncoding_BothChangesKept;
begin
  TFile.WriteAllBytes( FFileName, TEncoding.ASCII.GetBytes( '<?xml version="1.0" encoding="windows-1252"?><DDevExtensions><Name X="' ) +
    [ $E9 ] + TEncoding.ASCII.GetBytes( '"/></DDevExtensions>' ) );
  var Here          := OpenDocument;
  var Other         := OpenDocument;
  var Third         := OpenDocument;
  try
    Change( Other, 'Theirs', 'X', 'other' );
    Change( Here, 'Ours', 'X', 'here' );
    // Back in the old encoding, by hand: read as such, not taken for damage
    TFile.WriteAllBytes( FFileName, TEncoding.ASCII.GetBytes( '<?xml version="1.0" encoding="windows-1252"?><DDevExtensions><Name X="' ) +
      [ $E8 ] + TEncoding.ASCII.GetBytes( '"/></DDevExtensions>' ) );
    Assert.AreEqual( #$E8, VarToStr( LoadXmlDocument( FFileName ).DocumentElement.ChildNodes.FindNode( 'Name' ).Attributes[ 'X' ] ),
      False, 'the probe: the backend reads it' );
    Change( Third, 'Third', 'X', 'third' );
  finally
    Third.Free;
    Other.Free;
    Here.Free;
  end;
  Assert.AreEqual( '', FReported, 'not damaged' );
  var Document      := OpenDocument;
  try
    Assert.AreEqual( #$E8, VarToStr( Document.GetNode( 'Name' ).Attributes[ 'X' ] ), False );
  finally
    Document.Free;
  end;
  Assert.AreEqual( 'third', Stored( 'Third', 'X' ) );
  Assert.Contains( TFile.ReadAllText( FFileName, TEncoding.UTF8 ), 'encoding="UTF-8"' );
end;

/// <summary>Makes a security descriptor from its text ( not declared by Winapi.Windows ).</summary>
/// <param name="StringSecurityDescriptor">The text.</param>
/// <param name="StringSDRevision">1.</param>
/// <param name="SecurityDescriptor">The descriptor; freed with <c>LocalFree</c>.</param>
/// <param name="SecurityDescriptorSize">nil, or receives its size.</param>
/// <returns>False on failure.</returns>
function ConvertStringSecurityDescriptorToSecurityDescriptor( StringSecurityDescriptor: PChar; StringSDRevision: DWORD;
  out SecurityDescriptor: Pointer; SecurityDescriptorSize: PCardinal ): BOOL; stdcall;
  external advapi32 name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';

/// <summary>Sets the access list of a folder, and leaves the files in it as they are.</summary>
/// <param name="AFolder">The folder.</param>
/// <param name="AList">The list, as security descriptor text.</param>
procedure SetFolderAccess( const AFolder, AList: string );
begin
  var pSecurity: Pointer;
  Assert.IsTrue( ConvertStringSecurityDescriptorToSecurityDescriptor( PChar( AList ), 1, pSecurity, nil ), 'the access list' );
  try
    Assert.IsTrue( SetFileSecurity( PChar( AFolder ), DACL_SECURITY_INFORMATION, pSecurity ), 'SetFileSecurity' );
  finally
    LocalFree( HLOCAL( pSecurity ) );
  end;
end;

procedure TTestSettingsDocument.FileDamagedAndSaveFails_SaysThereIsNone;
const
  // A new file can be made and moved, but not opened for writing again, so putting the finished one in place fails
  cNewFilesReadOnly = 'D:P(D;OIIO;0x2;;;WD)(A;OICI;FA;;;WD)';
  cAllAllowed       = 'D:P(A;OICI;FA;;;WD)';
begin
  var Here          := OpenDocument;
  try
    Change( Here, 'Ours', 'X', '1' );
    TFile.WriteAllText( FFileName, '<DDevExtensions><Trunc' );
    SetFolderAccess( FFolder, cNewFilesReadOnly );
    try
      Here.BeginUpdate;
      Change( Here, 'Ours', 'X', '2' );
      Assert.AreNotEqual( '', Here.EndUpdateReportingFailure, 'control: the save fails' );
    finally
      SetFolderAccess( FFolder, cAllAllowed );
    end;
    Assert.IsFalse( FileExists( FFileName ), 'control: moved aside, and none in its place' );
    Assert.Contains( FReported, FFileName + '.corrupt-', 'where it went' );
    Assert.DoesNotContain( FReported, 'take its place' );
    Assert.Contains( FReported, 'there is no settings file now' );
    Here.BeginUpdate;
    Assert.AreEqual( '', Here.EndUpdateReportingFailure );
  finally
    Here.Free;
  end;
  Assert.AreEqual( '2', Stored( 'Ours', 'X' ), 'the next save writes it' );
end;

procedure TTestSettingsDocument.OtherIdeSaving_SaveFailsAndIsRetried;
const
  cMayOnlyWait      = 'D:(A;;0x00100000;;;WD)';
begin
  var Here          := OpenDocument;
  try
    Change( Here, 'Ours', 'X', 'before' );
    var rSecurity   := Default( TSecurityAttributes );
    rSecurity.nLength := SizeOf( rSecurity );
    Assert.IsTrue( ConvertStringSecurityDescriptorToSecurityDescriptor( cMayOnlyWait, 1, rSecurity.lpSecurityDescriptor, nil ) );
    var hLock       := CreateMutex( @rSecurity, False, PChar( 'Local\DDevExtensions.Settings.' +
      THashSHA2.GetHashString( AnsiLowerCase( FFileName ) ) ) );
    LocalFree( HLOCAL( rSecurity.lpSecurityDescriptor ) );
    Assert.AreNotEqual( THandle( 0 ), hLock, 'CreateMutex' );
    var Taken       := TEvent.Create;
    var Done        := TEvent.Create;
    var OtherIde    := TThread.CreateAnonymousThread(
      procedure
      begin
        WaitForSingleObject( hLock, INFINITE );
        Taken.SetEvent;
        Done.WaitFor( 20000 );
        ReleaseMutex( hLock );
      end );
    OtherIde.FreeOnTerminate := False;
    OtherIde.Start;
    try
      Taken.WaitFor( 20000 );
      Here.BeginUpdate;
      Change( Here, 'Ours', 'X', 'after' );
      Assert.AreNotEqual( '', Here.EndUpdateReportingFailure, 'saved while the other IDE was saving' );
      Assert.AreEqual( 'before', Stored( 'Ours', 'X' ) );
      Done.SetEvent;
      OtherIde.WaitFor;
      Here.BeginUpdate;
      Assert.AreEqual( '', Here.EndUpdateReportingFailure, 'the lock is free' );
    finally
      Done.SetEvent;
      OtherIde.WaitFor;
      OtherIde.Free;
      Taken.Free;
      Done.Free;
      CloseHandle( hLock );
    end;
  finally
    Here.Free;
  end;
  Assert.AreEqual( 'after', Stored( 'Ours', 'X' ) );
end;

procedure TTestSettingsDocument.DocumentInMemory_SameBytesAsFile( const AHow: string );
const
  cDeclaration      = '<?xml version="1.0" encoding="UTF-8"?>';
  cBody             = '<DDevExtensions>'#13#10#9'<A Active="True"><T>caf'#$E9' &amp; x</T>'#13#10#9#9'<E/></A>'#13#10'</DDevExtensions>'#13#10;
begin
  if AHow = 'Tabs' then
    TFile.WriteAllBytes( FFileName, TEncoding.UTF8.GetBytes( cDeclaration + #13#10 + cBody ) )
  else if AHow = 'Bom' then
    TFile.WriteAllText( FFileName, cDeclaration + cBody, TEncoding.UTF8 )
  else if AHow = 'NoDeclaration' then
    TFile.WriteAllBytes( FFileName, TEncoding.UTF8.GetBytes( cBody ) )
  else if AHow = 'Windows1252' then
  begin
    var Ansi        := TEncoding.GetEncoding( 1252 );
    try
      TFile.WriteAllBytes( FFileName, Ansi.GetBytes( '<?xml version="1.0" encoding="windows-1252"?>' + cBody ) );
    finally
      Ansi.Free;
    end;
  end;
  var Document: IXmlDocument;
  if AHow = 'New' then
  begin
    Document        := NewXmlDocument;
    Document.DocumentElement := Document.CreateElement( 'DDevExtensions', '' );
  end
  else
    Document        := LoadXmlDocument( FFileName );
  Document.Options  := Document.Options + [ doNodeAutoIndent ];
  Document.DocumentElement.AddChild( 'New' ).Attributes[ 'Value' ] := 'na'#$EF've'#$20AC;
  var Memory        := TBytesStream.Create;
  try
    Document.SaveToStream( Memory );
    Document.SaveToFile( FFileName + '.saved' );
    var aFile       := TFile.ReadAllBytes( FFileName + '.saved' );
    Assert.IsTrue( Length( aFile ) > 50, 'the probe: something was saved' );
    Assert.AreEqual( TEncoding.ANSI.GetString( aFile ), TEncoding.ANSI.GetString( Memory.Bytes, 0, Memory.Size ), False );
  finally
    Memory.Free;
  end;
end;

procedure TTestSettingsDocument.NoReport_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TConfiguration.Create( nil ).Free;
    end, EArgumentNilException );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestSettingsDocument );

end.
