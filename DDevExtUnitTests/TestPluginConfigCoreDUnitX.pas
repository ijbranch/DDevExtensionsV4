{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>PluginConfigCore</c>: how DDevExtensions keeps its one settings file (every feature's
/// options) from being truncated by a crash or overwritten after a failed read.
/// </summary>
unit TestPluginConfigCoreDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Fixture for the settings-file safety helpers.</summary>
  [ TestFixture ]
  TTestPluginConfigCore = class
  private
    /// <summary>A fresh folder for one test, under the temp folder.</summary>
    FFolder: string;
    /// <summary>Writes <paramref name="Text"/> to <paramref name="FileName"/> as UTF-8.</summary>
    /// <param name="FileName">Target file.</param>
    /// <param name="Text">Content.</param>
    procedure WriteText( const FileName, Text: string );
    /// <summary>Reads a UTF-8 file written by <see cref="WriteText"/>.</summary>
    /// <param name="FileName">Source file.</param>
    /// <returns>Its content.</returns>
    function ReadText( const FileName: string ): string;
  public
    /// <summary>Creates the per-test folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the per-test folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>
    /// A missing attribute (the XML wrapper returns '' for it), Null and Unassigned carry no value; real values
    /// do.  The old test <c>Value &lt;&gt; Null</c> took '' for a value, and SetOrdProp('') raised.
    /// </summary>
    [ Test ]
    procedure TestXmlValuePresent;
    /// <summary>The quarantine name keeps the original name and appends the date and time.</summary>
    [ Test ]
    procedure TestQuarantineFileName;
    /// <summary>An unreadable settings file is moved aside with its bytes intact, so a later save cannot overwrite it.</summary>
    [ Test ]
    procedure TestQuarantineMovesFileIntact;
    /// <summary>A second quarantine in the same second does not overwrite the first one.</summary>
    [ Test ]
    procedure TestQuarantineNeverOverwritesEarlierQuarantine;
    /// <summary>The atomic replace swaps in the new content and leaves no temporary file behind.</summary>
    [ Test ]
    procedure TestReplaceFileAtomicallySwapsContent;
    /// <summary>A failed replace raises EInOutError, keeps the original content and removes the temporary file.</summary>
    [ Test ]
    procedure TestReplaceFileAtomicallyFailureKeepsOriginal;
    /// <summary>
    /// Every save gets its own temporary file beside the settings file: the 32-bit and 64-bit IDE share the settings
    /// file, and a fixed temporary name let one IDE's save replace the other's half-written one.
    /// </summary>
    [ Test ]
    procedure TestTempFileNamesAreUniqueAndBesideTheFile;
    /// <summary>Proves a file with the longest path Windows opens can still be saved: its temporary name used to be
    /// 41 characters longer, so every save of a path from 219 characters on failed.</summary>
    [ Test ]
    procedure TestLongestPathCanBeSaved;
    /// <summary>
    /// A file that cannot be opened ( held exclusively by another process ) is reported as locked, not damaged, and
    /// the parser is never run, so the file is left alone instead of being moved aside.
    /// </summary>
    [ Test ]
    procedure TestLockedFileIsReportedLockedNotUnreadable;
    /// <summary>Content that never parses is reported unreadable after every attempt has been made.</summary>
    /// <exception cref="EInOutError">Raised by the test's loader on purpose to simulate damaged content; the routine
    /// under test absorbs it.</exception>
    [ Test ]
    procedure TestBadContentIsUnreadableAfterAllAttempts;
    /// <summary>A file caught mid-write on the first attempt loads on a retry.</summary>
    /// <exception cref="EInOutError">Raised by the test's loader on purpose to simulate a transient parse failure;
    /// the routine under test absorbs it.</exception>
    [ Test ]
    procedure TestRetryLoadsAfterTransientFailure;
    /// <summary>An empty file is unreadable, and the parser is not run on it.</summary>
    [ Test ]
    procedure TestEmptyFileIsUnreadable;
    /// <summary>
    /// A parser failure that is not about the content ( here a list index error, standing for any fault of ours ) is
    /// reported as failed, not as damaged content, and is not retried: reported as unreadable, the caller moved the
    /// user's good settings file aside.
    /// </summary>
    /// <exception cref="EListError">Raised by the test's loader on purpose; the routine under test absorbs it.</exception>
    [ Test ]
    procedure TestParserFaultIsFailedNotUnreadable;
    /// <summary>
    /// With both IDEs open, the node this IDE changed is written from its document and every other node from the
    /// disk copy, so the other IDE's change to another feature survives this save ( it was reverted: the whole
    /// in-memory document was written ).  The changed name matches without regard to case.
    /// </summary>
    [ Test ]
    procedure TestMergeKeepsOtherIdesChangeToAnotherNode;
    /// <summary>A node only the disk copy has ( a feature first saved by the other IDE ) is kept, after ours.</summary>
    [ Test ]
    procedure TestMergeKeepsNodeOnlyOnDisk;
    /// <summary>A node only this IDE has is written even though it is not marked changed: nothing on disk replaces it.</summary>
    [ Test ]
    procedure TestMergeKeepsOurNodeAbsentFromDisk;
    /// <summary>
    /// The scanner finds a node's end past a quoted <c>&gt;</c>, a comment and a CDATA section that hold the node's own
    /// closing tag, and past nested and self-closing children, so the disk node is copied whole.
    /// </summary>
    [ Test ]
    procedure TestMergeCopiesDiskNodeWithNestedMarkupWhole;
    /// <summary>A file that another program takes between being opened and being read is tried again, and when it stays
    /// taken it counts as locked: called damaged, it would be moved aside.</summary>
    /// <exception cref="EReadError">Raised and expected here: the read that fails.</exception>
    [ Test ]
    procedure TestLoadReadFailureIsRetriedAsLocked;
    /// <summary>An empty, truncated or rootless disk copy leaves our document exactly as it is, so no setting is lost, and
    /// is told from a good one beforehand: a save must not write ours over a file it could not merge.</summary>
    [ Test ]
    procedure TestMergeWithUnreadableDiskKeepsOurs;
    /// <summary>
    /// Two documents written by the real XML backend ( indented, as the settings file is ) merge, and the result
    /// loads back with our changed node's value and the disk copy's value for the other node: the scanner reads
    /// what <c>SaveToFile</c> writes, and the merged text is a document the loader accepts.
    /// </summary>
    [ Test ]
    procedure TestMergeRoundTripsThroughXmlBackend;
    /// <summary>
    /// A root child whose name begins another's ( <c>Key</c> and <c>KeyBindings</c> ) is matched by its whole name: the
    /// changed <c>Key</c> comes from ours and the unchanged <c>KeyBindings</c> from the disk copy, each once.
    /// </summary>
    [ Test ]
    procedure TestMergeMatchesWholeNamesNotPrefixes;
    /// <summary>
    /// A disk node whose name differs only in case is the same node ( the loader's <c>FindNode</c> ignores case ), so
    /// it replaces ours once and is not appended as a second copy.
    /// </summary>
    [ Test ]
    procedure TestMergeMatchesDiskNodeIgnoringCase;
    /// <summary>
    /// A node an options page's OK marked changed but whose text is what this IDE last loaded or saved is dropped,
    /// so that OK no longer replaces the other IDE's newer copy; the node really changed is kept.
    /// </summary>
    [ Test ]
    procedure TestChangedNodesDropsANodeEqualToTheBaseline;
    /// <summary>A marked node the baseline lacks is new in this IDE, so it counts as changed.</summary>
    [ Test ]
    procedure TestChangedNodesKeepsANodeTheBaselineLacks;
    /// <summary>A second copy of a node, added since the baseline, is a change even though the first copy is equal.</summary>
    [ Test ]
    procedure TestChangedNodesCountsRepeatedNodes;
    /// <summary>
    /// With no usable baseline ( empty, or cut short ) every marked node counts as changed, which is the old
    /// behaviour of writing ours, so an unknown baseline never loses this IDE's change.
    /// </summary>
    [ Test ]
    procedure TestChangedNodesWithUnknownBaselineKeepsAll;
    /// <summary>
    /// A node an options page rebuilt and the XML backend re-indented ( spaces where the loaded file had tabs ) is not a
    /// change: only whitespace between tags differs.  Found live on 2026-12-10, when viewing a page reverted the
    /// other IDE's change to it.  A changed value inside the same re-indented node is still a change.
    /// </summary>
    [ Test ]
    procedure TestChangedNodesIgnoresIndentation;
    /// <summary>Proves a setting the other IDE changed survives this IDE's change to another setting of the same
    /// feature.  The whole feature used to be written from this IDE, so the two IDEs kept reverting each other.</summary>
    [ Test ]
    procedure TestMergeKeepsOtherIdesChangeInsideTheSameNode;
    /// <summary>Proves this IDE wins the one setting both changed, and that a setting this IDE removed stays out although
    /// the disk still has it.</summary>
    [ Test ]
    procedure TestMergeSameSettingOursWinsAndRemovedStaysOut;
    /// <summary>Proves a setting only the disk has, which this IDE never knew ( a newer DDevExtensions wrote it ), is
    /// kept.</summary>
    [ Test ]
    procedure TestMergeKeepsSettingOnlyOnDiskInsideTheNode;
    /// <summary>Proves a feature whose settings repeat a name is written whole from this IDE: which of the repeated ones
    /// changed cannot be told, and a guess would mix two lists.</summary>
    [ Test ]
    procedure TestMergeRepeatedNamesFallBackToOurWholeNode;
    /// <summary>Proves the feature's own switch, an attribute of its node, follows the IDE that changed it.</summary>
    [ Test ]
    procedure TestMergeActiveAttributeFollowsTheIdeThatChangedIt;
    /// <summary>Proves the replaced file keeps its hidden attribute.  The move used to leave a plain file.</summary>
    [ Test ]
    procedure TestReplaceKeepsAttributes;
    /// <summary>Proves a file another program holds for a moment is replaced once it lets go.  The save used to fail at
    /// once.</summary>
    [ Test ]
    procedure TestReplaceWaitsForABriefLock;
    /// <summary>Proves a read-only file is refused with its content intact and no temporary file left.</summary>
    [ Test ]
    procedure TestReplaceReadOnlyRefusedIntact;
    /// <summary>Proves new content whose temporary file is read-only, as a copy of a read-only file is, still replaces
    /// the file, which stays writable for the next save; and that it is cleaned up when the replacement is refused.
    /// </summary>
    [ Test ]
    procedure TestReplaceWithAReadOnlyTempFile;
    /// <summary>Proves WriteFileAtomically writes the file, and that a writer that fails part-way leaves the old file and
    /// no temporary file, and gets its own exception back.</summary>
    [ Test ]
    procedure TestWriteFileAtomicallyCleansUpAfterAFailedWriter;
    /// <summary>Proves a setting the file never held, so the baseline has none, and that this IDE still holds at its
    /// default, does not replace what the other IDE saved for it, as a child and as an attribute, in a feature the file
    /// knew.  Saving any other setting of that feature used to write the default over it.</summary>
    [ Test ]
    procedure TestMergeUnstoredDefaultLeavesTheOtherIdesValue;
    /// <summary>Proves the same for a feature the file did not hold at all, also when the file was empty.</summary>
    [ Test ]
    procedure TestMergeUnstoredFeatureLeavesTheOtherIdesValues;
    /// <summary>Proves a setting the baseline has none of but the user changed here is written, as a child and as an
    /// attribute, over the other IDE's.</summary>
    [ Test ]
    procedure TestMergeUnstoredSettingChangedHereWins;
    /// <summary>Proves a setting, an attribute or a whole feature that no file holds yet is written with its default.
    /// </summary>
    [ Test ]
    procedure TestMergeSettingAbsentFromTheFileIsWritten;
    /// <summary>Proves a setting removed here stays out, child or attribute, also when the defaults name it, while one only
    /// the disk has, unknown here, is kept.</summary>
    [ Test ]
    procedure TestMergeRemovedSettingStaysOutWithDefaults;
    /// <summary>Proves each attribute of a feature follows the IDE that changed it, also in a feature with no children.
    /// The start tag used to be taken whole, and such a feature was written whole.</summary>
    [ Test ]
    procedure TestMergeAttributesOneByOne;
    /// <summary>Proves the baseline wins over the defaults where it has the setting: a value stored before and changed back
    /// to the default here is a change.</summary>
    [ Test ]
    procedure TestMergeChangedBackToDefaultIsAChange;
    /// <summary>Proves an attribute without quotes in a hand-damaged file gives this IDE's whole node, and neither hangs nor
    /// raises.</summary>
    [ Test ]
    procedure TestMergeDamagedAttributeOnDiskKeepsOurs;
    /// <summary>Proves damaged tags on the disk end the merge within a time limit, and that this IDE's change is in the
    /// result.  One with an apostrophe before the equals sign made it loop for ever, holding the settings lock, so the IDE
    /// hung and the other one waited.</summary>
    [ Test ]
    procedure TestMergeDamagedTagsOnDiskEnd;
    /// <summary>Proves the same for every single-character damage to a feature's node: each character left out, and each
    /// of the characters with a meaning put in at each place, on the disk, and in the document this IDE compares with.
    /// </summary>
    [ Test ]
    procedure TestMergeAnySingleDamageEnds;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Variants, System.DateUtils, SimpleXmlIntf, SimpleXmlDoc, PluginConfigCore,
  AtomicFileReplace;

procedure TTestPluginConfigCore.Setup;
begin
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtTest-' + TGUID.NewGuid.ToString );
  ForceDirectories( FFolder );
end;

procedure TTestPluginConfigCore.TearDown;
begin
  if DirectoryExists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  // the fixture outlives the test: a string kept here counts as memory the test leaked
  FFolder           := '';
end;

procedure TTestPluginConfigCore.WriteText( const FileName, Text: string );
begin
  TFile.WriteAllText( FileName, Text, TEncoding.UTF8 );
end;

function TTestPluginConfigCore.ReadText( const FileName: string ): string;
begin
  Result            := TFile.ReadAllText( FileName, TEncoding.UTF8 );
end;

procedure TTestPluginConfigCore.TestXmlValuePresent;
begin
  Assert.IsFalse( XmlValuePresent( '' ), 'a missing attribute reads as an empty string' );
  Assert.IsFalse( XmlValuePresent( Null ) );
  Assert.IsFalse( XmlValuePresent( Unassigned ) );
  Assert.IsTrue( XmlValuePresent( '0' ) );
  Assert.IsTrue( XmlValuePresent( 5 ) );
  Assert.IsTrue( XmlValuePresent( 'True' ) );
end;

procedure TTestPluginConfigCore.TestQuarantineFileName;
begin
  var Stamp         := EncodeDateTime( 2026, 11, 9, 7, 5, 3, 0 );
  Assert.AreEqual( 'C:\Cfg\DDevExtensionsD130.xml.corrupt-20261109-070503',
    QuarantineFileName( 'C:\Cfg\DDevExtensionsD130.xml', Stamp ) );
end;

procedure TTestPluginConfigCore.TestQuarantineMovesFileIntact;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, '<DDevExtensions><Trunc' );
  var NewName: string;
  Assert.IsTrue( QuarantineFile( FileName, Now, NewName ) );
  Assert.IsFalse( FileExists( FileName ), 'the original name is free for a fresh file' );
  Assert.IsTrue( FileExists( NewName ) );
  Assert.AreEqual( '<DDevExtensions><Trunc', ReadText( NewName ) );
end;

procedure TTestPluginConfigCore.TestQuarantineNeverOverwritesEarlierQuarantine;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  var Stamp         := EncodeDateTime( 2026, 11, 9, 7, 5, 3, 0 );
  WriteText( FileName, 'first' );
  var First: string;
  Assert.IsTrue( QuarantineFile( FileName, Stamp, First ) );
  WriteText( FileName, 'second' );
  var Second: string;
  Assert.IsTrue( QuarantineFile( FileName, Stamp, Second ) );
  Assert.AreNotEqual( First, Second );
  Assert.AreEqual( 'first', ReadText( First ) );
  Assert.AreEqual( 'second', ReadText( Second ) );
end;

procedure TTestPluginConfigCore.TestReplaceFileAtomicallySwapsContent;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, 'old settings' );
  var TempName      := TempFileNameFor( FileName );
  WriteText( TempName, 'new settings' );
  ReplaceFileAtomically( TempName, FileName );
  Assert.AreEqual( 'new settings', ReadText( FileName ) );
  Assert.IsFalse( FileExists( TempName ), 'no temporary file is left behind' );
end;

procedure TTestPluginConfigCore.TestReplaceFileAtomicallyFailureKeepsOriginal;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, 'old settings' );
  var TempName      := TempFileNameFor( FileName );
  WriteText( TempName, 'new settings' );
  // An open handle that denies delete makes the replace fail, as an antivirus scanner or backup tool can
  var Lock          := TFileStream.Create( FileName, fmOpenRead or fmShareDenyNone );
  try
    Assert.WillRaise(
      procedure
      begin
        ReplaceFileAtomically( TempName, FileName );
      end, EInOutError );
  finally
    Lock.Free;
  end;
  Assert.AreEqual( 'old settings', ReadText( FileName ) );
  Assert.IsFalse( FileExists( TempName ), 'the temporary file is cleaned up' );
end;

procedure TTestPluginConfigCore.TestTempFileNamesAreUniqueAndBesideTheFile;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  var First         := TempFileNameFor( FileName );
  var Second        := TempFileNameFor( FileName );
  Assert.AreNotEqual( First, Second );
  Assert.AreEqual( FFolder, ExtractFileDir( First ), 'beside the settings file, so the replace stays on one volume' );
  Assert.IsTrue( First.EndsWith( '.tmp' ) );
end;

procedure TTestPluginConfigCore.TestLongestPathCanBeSaved;
const
  cLongestPath      = 259;
begin
  // The folder's own limit is 247, so the length is shared between a folder and the file's name
  var Folder        := TPath.Combine( FFolder, StringOfChar( 'd', 200 - Length( FFolder ) ) );
  TDirectory.CreateDirectory( Folder );
  var FileName      := IncludeTrailingPathDelimiter( Folder );
  FileName          := FileName + StringOfChar( 'f', cLongestPath - Length( FileName ) - 4 ) + '.xml';
  Assert.AreEqual<Integer>( cLongestPath, Length( FileName ) );
  WriteText( FileName, 'old settings' );

  WriteFileAtomically( FileName,
    procedure( TempName: string )
    begin
      Assert.AreEqual( Folder, ExtractFileDir( TempName ), 'beside the file' );
      WriteText( TempName, 'new settings' );
    end );

  Assert.AreEqual( 'new settings', ReadText( FileName ) );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( Folder ) ), 'no temporary file is left behind' );
  Assert.AreNotEqual( TempFileNameFor( FileName ), TempFileNameFor( FileName ), 'unique, however long the path' );
end;

procedure TTestPluginConfigCore.TestLockedFileIsReportedLockedNotUnreadable;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, '<DDevExtensions/>' );
  var Parsed        := 0;
  var Lock          := TFileStream.Create( FileName, fmOpenReadWrite or fmShareExclusive );
  try
    var Reason: string;
    var Outcome     := LoadSettingsWithRetry( FileName,
      procedure( Name: string )
      begin
        Inc( Parsed );
      end, 3, 1, Reason );
    Assert.AreEqual( Ord( sloLocked ), Ord( Outcome ) );
    Assert.AreEqual( 0, Parsed, 'nothing is parsed from a file that could not be opened' );
    Assert.IsNotEmpty( Reason );
  finally
    Lock.Free;
  end;
end;

procedure TTestPluginConfigCore.TestBadContentIsUnreadableAfterAllAttempts;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, '<DDevExtensions><Trunc' );
  var Parsed        := 0;
  var Reason: string;
  var Outcome       := LoadSettingsWithRetry( FileName,
    procedure( Name: string )
    begin
      Inc( Parsed );
      raise EInOutError.Create( 'unexpected end of file' );
    end, 3, 1, Reason );
  Assert.AreEqual( Ord( sloUnreadable ), Ord( Outcome ) );
  Assert.AreEqual( 3, Parsed );
  Assert.Contains( Reason, 'unexpected end of file' );
end;

procedure TTestPluginConfigCore.TestRetryLoadsAfterTransientFailure;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, '<DDevExtensions/>' );
  var Parsed        := 0;
  var Reason: string;
  var Outcome       := LoadSettingsWithRetry( FileName,
    procedure( Name: string )
    begin
      Inc( Parsed );
      if Parsed = 1 then
        raise EInOutError.Create( 'caught mid-write' );
    end, 4, 1, Reason );
  Assert.AreEqual( Ord( sloLoaded ), Ord( Outcome ) );
  Assert.AreEqual( 2, Parsed );
  Assert.IsEmpty( Reason );
end;

procedure TTestPluginConfigCore.TestParserFaultIsFailedNotUnreadable;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, '<DDevExtensions/>' );
  var Parsed        := 0;
  var Reason: string;
  var Outcome       := LoadSettingsWithRetry( FileName,
    procedure( Name: string )
    begin
      Inc( Parsed );
      raise EListError.Create( 'List index out of bounds (3)' );
    end, 3, 1, Reason );
  Assert.AreEqual( Ord( sloFailed ), Ord( Outcome ), 'a fault of ours was reported as damaged content' );
  Assert.AreEqual( 1, Parsed, 'a fault that is not about the content was retried' );
  Assert.Contains( Reason, 'EListError' );
end;

procedure TTestPluginConfigCore.TestEmptyFileIsUnreadable;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  TFile.WriteAllBytes( FileName, [ ] );
  var Parsed        := 0;
  var Reason: string;
  var Outcome       := LoadSettingsWithRetry( FileName,
    procedure( Name: string )
    begin
      Inc( Parsed );
    end, 2, 1, Reason );
  Assert.AreEqual( Ord( sloUnreadable ), Ord( Outcome ) );
  Assert.AreEqual( 0, Parsed );
end;

/// <summary>A settings document as the XML wrapper writes it: prolog, root, one tab-indented line per child.</summary>
/// <param name="Children">Outer XML of each child of the root.</param>
/// <returns>The document text.</returns>
function SettingsDoc( const Children: array of string ): string;
begin
  Result            := '<?xml version="1.0" encoding="UTF-8"?>'#13#10'<DDevExtensions>';
  for var Child in Children do
    Result          := Result + #13#10#9 + Child;
  Result            := Result + #13#10'</DDevExtensions>'#13#10;
end;

procedure TTestPluginConfigCore.TestMergeKeepsOtherIdesChangeToAnotherNode;
begin
  var Ours          := SettingsDoc( [ '<Keybindings Active="True">'#13#10#9#9'<X Value="3"/>'#13#10#9'</Keybindings>',
    '<FormDesigner>'#13#10#9#9'<Y Value="1"/>'#13#10#9'</FormDesigner>' ] );
  var Disk          := SettingsDoc( [ '<Keybindings Active="True">'#13#10#9#9'<X Value="1"/>'#13#10#9'</Keybindings>',
    '<FormDesigner>'#13#10#9#9'<Y Value="2"/>'#13#10#9'</FormDesigner>' ] );
  var Expected      := SettingsDoc( [ '<Keybindings Active="True">'#13#10#9#9'<X Value="3"/>'#13#10#9'</Keybindings>',
    '<FormDesigner>'#13#10#9#9'<Y Value="2"/>'#13#10#9'</FormDesigner>' ] );
  Assert.AreEqual( Expected, MergeSettingsXml( Ours, Disk, [ 'KEYBINDINGS' ] ), False );
end;

procedure TTestPluginConfigCore.TestMergeKeepsNodeOnlyOnDisk;
begin
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A><X Value="1"/></A>', '<C Active="False"/>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A><X Value="2"/></A>', '<C Active="False"/>' ] ), MergeSettingsXml( Ours, Disk, [ 'A' ] ),
    False );
end;

procedure TTestPluginConfigCore.TestMergeKeepsOurNodeAbsentFromDisk;
begin
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>', '<E><Z Value="5"/></E>' ] );
  var Disk          := SettingsDoc( [ '<A><X Value="1"/></A>' ] );
  // Nothing marked changed: A comes from disk, and E, which the disk lacks, still from ours
  Assert.AreEqual( SettingsDoc( [ '<A><X Value="1"/></A>', '<E><Z Value="5"/></E>' ] ), MergeSettingsXml( Ours, Disk, [ ] ),
    False );
end;

procedure TTestPluginConfigCore.TestMergeCopiesDiskNodeWithNestedMarkupWhole;
begin
  var DiskB         := '<B Note="a > b" Other=''</B>''><!-- </B> --><Y/><Z>t &amp; </Z><![CDATA[</B>]]><B><W/></B></B>';
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>', '<B/>', '<C/>' ] );
  var Disk          := SettingsDoc( [ '<A><X Value="1"/></A>', DiskB, '<C Value="9"/>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A><X Value="2"/></A>', DiskB, '<C Value="9"/>' ] ), MergeSettingsXml( Ours, Disk, [ 'A' ] ),
    False );
end;

procedure TTestPluginConfigCore.TestLoadReadFailureIsRetriedAsLocked;
begin
  var iCalls        := 0;
  var sReason: string;
  var Outcome       := LoadSettingsWithRetry( ParamStr( 0 ),
    procedure( Name: string )
    begin
      Inc( iCalls );
      raise EReadError.Create( 'taken' );
    end, 3, 1, sReason );
  Assert.AreEqual( Ord( sloLocked ), Ord( Outcome ) );
  Assert.AreEqual( 3, iCalls, 'attempts' );
  Assert.Contains( sReason, 'taken' );
end;

procedure TTestPluginConfigCore.TestMergeWithUnreadableDiskKeepsOurs;
begin
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>', '<B/>' ] );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, '', [ 'A' ] ), False, 'empty' );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, '<?xml version="1.0"?>'#13#10'<DDevExtensions>'#13#10#9'<B><Y', [ 'A' ] ),
    False, 'truncated' );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, '<?xml version="1.0"?>', [ 'A' ] ), False, 'no root element' );
  Assert.IsFalse( SettingsXmlCanBeSplit( '' ), 'empty' );
  Assert.IsFalse( SettingsXmlCanBeSplit( '<?xml version="1.0"?>'#13#10'<DDevExtensions>'#13#10#9'<B><Y' ), 'truncated' );
  Assert.IsFalse( SettingsXmlCanBeSplit( '<?xml version="1.0"?>' ), 'no root element' );
  Assert.IsTrue( SettingsXmlCanBeSplit( Ours ), 'good' );
  Assert.IsTrue( SettingsXmlCanBeSplit( '<DDevExtensions/>' ), 'no settings yet' );
end;

procedure TTestPluginConfigCore.TestMergeRoundTripsThroughXmlBackend;

  function WriteSettings( const Name, KeyValue, FormValue: string ): string;
  begin
    var Doc         := NewXmlDocument;
    Doc.DocumentElement := Doc.CreateElement( 'DDevExtensions', '' );
    Doc.Options     := Doc.Options + [ doNodeAutoIndent ];
    Doc.DocumentElement.AddChild( 'Keybindings' ).AddChild( 'X' ).Attributes[ 'Value' ] := KeyValue;
    Doc.DocumentElement.AddChild( 'FormDesigner' ).AddChild( 'Y' ).Attributes[ 'Value' ] := FormValue;
    Result          := TPath.Combine( FFolder, Name );
    Doc.SaveToFile( Result );
  end;

begin
  var Ours          := ReadText( WriteSettings( 'Ours.xml', 'Ours', 'Stale' ) );
  var Disk          := ReadText( WriteSettings( 'Disk.xml', 'Old', 'Other' ) );
  var MergedName    := TPath.Combine( FFolder, 'Merged.xml' );
  WriteText( MergedName, MergeSettingsXml( Ours, Disk, [ 'Keybindings' ] ) );
  var Merged        := LoadXmlDocument( MergedName );
  Assert.AreEqual( 'Ours', VarToStr( Merged.DocumentElement.ChildNodes.FindNode( 'Keybindings' ).ChildNodes.FindNode( 'X' ).Attributes[ 'Value' ] ),
    False );
  Assert.AreEqual( 'Other', VarToStr( Merged.DocumentElement.ChildNodes.FindNode( 'FormDesigner' ).ChildNodes.FindNode( 'Y' ).Attributes[ 'Value' ] ),
    False );
end;

procedure TTestPluginConfigCore.TestMergeMatchesWholeNamesNotPrefixes;
begin
  var Ours          := SettingsDoc( [ '<Key Value="ours"/>', '<KeyBindings Value="stale"/>' ] );
  var Disk          := SettingsDoc( [ '<KeyBindings Value="other"/>', '<Key Value="old"/>' ] );
  Assert.AreEqual( SettingsDoc( [ '<Key Value="ours"/>', '<KeyBindings Value="other"/>' ] ), MergeSettingsXml( Ours, Disk, [ 'Key' ] ),
    False );
end;

procedure TTestPluginConfigCore.TestMergeMatchesDiskNodeIgnoringCase;
begin
  var Ours          := SettingsDoc( [ '<Keybindings Value="stale"/>' ] );
  var Disk          := SettingsDoc( [ '<keybindings Value="other"/>' ] );
  Assert.AreEqual( SettingsDoc( [ '<keybindings Value="other"/>' ] ), MergeSettingsXml( Ours, Disk, [ ] ), False );
end;

/// <summary>Joins names with commas, for comparing a name list in one assertion.</summary>
/// <param name="Names">The names.</param>
/// <returns>The names, comma-separated, in their order.</returns>
function JoinNames( const Names: TArray<string> ): string;
begin
  Result            := string.Join( ',', Names );
end;

procedure TTestPluginConfigCore.TestChangedNodesDropsANodeEqualToTheBaseline;
begin
  var Baseline      := SettingsDoc( [ '<A><X Value="1"/></A>', '<B><Y Value="1"/></B>' ] );
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>', '<B><Y Value="1"/></B>' ] );
  Assert.AreEqual( 'A', JoinNames( ChangedSettingsNodes( Ours, Baseline, [ 'A', 'B' ] ) ) );
end;

procedure TTestPluginConfigCore.TestChangedNodesKeepsANodeTheBaselineLacks;
begin
  var Baseline      := SettingsDoc( [ '<A><X Value="1"/></A>' ] );
  var Ours          := SettingsDoc( [ '<A><X Value="1"/></A>', '<C Value="new"/>' ] );
  Assert.AreEqual( 'C', JoinNames( ChangedSettingsNodes( Ours, Baseline, [ 'A', 'C' ] ) ) );
end;

procedure TTestPluginConfigCore.TestChangedNodesCountsRepeatedNodes;
begin
  var Baseline      := SettingsDoc( [ '<A Value="1"/>', '<B Value="1"/>' ] );
  var Ours          := SettingsDoc( [ '<A Value="1"/>', '<A Value="1"/>', '<B Value="1"/>' ] );
  Assert.AreEqual( 'A', JoinNames( ChangedSettingsNodes( Ours, Baseline, [ 'A', 'B' ] ) ) );
end;

procedure TTestPluginConfigCore.TestChangedNodesWithUnknownBaselineKeepsAll;
begin
  var Ours          := SettingsDoc( [ '<A Value="1"/>', '<B Value="1"/>' ] );
  Assert.AreEqual( 'A,B', JoinNames( ChangedSettingsNodes( Ours, '', [ 'A', 'B' ] ) ), 'empty' );
  Assert.AreEqual( 'A,B', JoinNames( ChangedSettingsNodes( Ours, '<?xml version="1.0"?>'#13#10'<DDevExtensions>'#13#10#9'<A', [ 'A', 'B' ] ) ),
    'cut short' );
end;

procedure TTestPluginConfigCore.TestChangedNodesIgnoresIndentation;
begin
  var Baseline      := SettingsDoc( [ '<A>'#13#10#9#9'<X Value="1"/>'#13#10#9#9'<Y Value="a b"/>'#13#10#9'</A>' ] );
  var Ours          := SettingsDoc( [ '<A>'#13#10'    <X Value="1"/>'#13#10'    <Y Value="a b"/>'#13#10'  </A>' ] );
  Assert.AreEqual( '', JoinNames( ChangedSettingsNodes( Ours, Baseline, [ 'A' ] ) ), 'indentation only' );
  var Changed       := SettingsDoc( [ '<A>'#13#10'    <X Value="2"/>'#13#10'    <Y Value="a b"/>'#13#10'  </A>' ] );
  Assert.AreEqual( 'A', JoinNames( ChangedSettingsNodes( Changed, Baseline, [ 'A' ] ) ), 'value changed' );
  var Spaced        := SettingsDoc( [ '<A>'#13#10'    <X Value="1"/>'#13#10'    <Y Value="a  b"/>'#13#10'  </A>' ] );
  Assert.AreEqual( 'A', JoinNames( ChangedSettingsNodes( Spaced, Baseline, [ 'A' ] ) ), 'space inside a value' );
end;

procedure TTestPluginConfigCore.TestMergeKeepsOtherIdesChangeInsideTheSameNode;
begin
  var Base          := SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="1"/></A>' ] );
  var Ours          := SettingsDoc( [ '<A Active="True"><X Value="2"/><Y Value="1"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="7"/></A>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A Active="True"><X Value="2"/><Y Value="7"/></A>' ] ),
    MergeSettingsXml( Ours, Disk, [ 'A' ], Base ), False );
end;

procedure TTestPluginConfigCore.TestMergeSameSettingOursWinsAndRemovedStaysOut;
begin
  var Base          := SettingsDoc( [ '<A><X Value="1"/><Y Value="1"/></A>' ] );
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A><X Value="3"/><Y Value="1"/></A>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A><X Value="2"/></A>' ] ), MergeSettingsXml( Ours, Disk, [ 'A' ], Base ), False );
end;

procedure TTestPluginConfigCore.TestMergeKeepsSettingOnlyOnDiskInsideTheNode;
begin
  var Base          := SettingsDoc( [ '<A><X Value="1"/></A>' ] );
  var Ours          := SettingsDoc( [ '<A><X Value="2"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A><X Value="1"/><New Value="5"/></A>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A><X Value="2"/><New Value="5"/></A>' ] ), MergeSettingsXml( Ours, Disk, [ 'A' ], Base ),
    False );
end;

procedure TTestPluginConfigCore.TestMergeRepeatedNamesFallBackToOurWholeNode;
begin
  var Base          := SettingsDoc( [ '<A><X Value="1"/><X Value="2"/><Y Value="1"/></A>' ] );
  var Ours          := SettingsDoc( [ '<A><X Value="1"/><X Value="3"/><Y Value="1"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A><X Value="9"/><X Value="2"/><Y Value="8"/></A>' ] );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, Disk, [ 'A' ], Base ), False );
end;

procedure TTestPluginConfigCore.TestMergeActiveAttributeFollowsTheIdeThatChangedIt;
begin
  var Base          := SettingsDoc( [ '<A Active="True"><X Value="1"/></A>' ] );
  var Ours          := SettingsDoc( [ '<A Active="True"><X Value="2"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A Active="False"><X Value="1"/></A>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A Active="False"><X Value="2"/></A>' ] ), MergeSettingsXml( Ours, Disk, [ 'A' ], Base ), False,
    'the other IDE switched it off' );
  Ours              := SettingsDoc( [ '<A Active="False"><X Value="1"/></A>' ] );
  Disk              := SettingsDoc( [ '<A Active="True"><X Value="4"/></A>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A Active="False"><X Value="4"/></A>' ] ), MergeSettingsXml( Ours, Disk, [ 'A' ], Base ), False,
    'this IDE switched it off' );
end;

procedure TTestPluginConfigCore.TestReplaceKeepsAttributes;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, 'old settings' );
  Assert.IsTrue( SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_HIDDEN ) );
  var TempName      := TempFileNameFor( FileName );
  WriteText( TempName, 'new settings' );
  ReplaceFileAtomically( TempName, FileName );
  Assert.AreEqual( 'new settings', ReadText( FileName ) );
  Assert.IsTrue( ( GetFileAttributes( PChar( FileName ) ) and FILE_ATTRIBUTE_HIDDEN ) <> 0, 'still hidden' );
end;

procedure TTestPluginConfigCore.TestReplaceWaitsForABriefLock;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, 'old settings' );
  var TempName      := TempFileNameFor( FileName );
  WriteText( TempName, 'new settings' );
  var Lock          := TFileStream.Create( FileName, fmOpenRead or fmShareDenyNone );
  var Holder        := TThread.CreateAnonymousThread(
    procedure
    begin
      Sleep( 40 );
      Lock.Free;
    end );
  Holder.FreeOnTerminate := False;
  try
    Holder.Start;
    ReplaceFileAtomically( TempName, FileName );
  finally
    Holder.WaitFor;
    Holder.Free;
  end;
  Assert.AreEqual( 'new settings', ReadText( FileName ) );
end;

procedure TTestPluginConfigCore.TestReplaceReadOnlyRefusedIntact;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  WriteText( FileName, 'old settings' );
  Assert.IsTrue( SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_READONLY ) );
  var TempName      := TempFileNameFor( FileName );
  WriteText( TempName, 'new settings' );
  try
    Assert.WillRaise(
      procedure
      begin
        ReplaceFileAtomically( TempName, FileName );
      end, EInOutError );
  finally
    SetFileAttributes( PChar( FileName ), FILE_ATTRIBUTE_NORMAL );
  end;
  Assert.AreEqual( 'old settings', ReadText( FileName ) );
  Assert.IsFalse( FileExists( TempName ), 'the temporary file is cleaned up' );
end;

procedure TTestPluginConfigCore.TestReplaceWithAReadOnlyTempFile;
begin
  var FileName      := TPath.Combine( FFolder, 'Settings.xml' );
  for var OldText in [ 'old settings', '' ] do
  begin
    if OldText <> '' then
      WriteText( FileName, OldText );
    var TempName    := TempFileNameFor( FileName );
    WriteText( TempName, 'new settings' );
    Assert.IsTrue( SetFileAttributes( PChar( TempName ), FILE_ATTRIBUTE_READONLY ) );
    ReplaceFileAtomically( TempName, FileName );
    Assert.AreEqual( 'new settings', ReadText( FileName ) );
    Assert.AreEqual( Cardinal( 0 ), GetFileAttributes( PChar( FileName ) ) and FILE_ATTRIBUTE_READONLY, 'writable' );
    // The second time round there is no file to replace
    Assert.IsTrue( System.SysUtils.DeleteFile( FileName ) );
  end;

  TDirectory.CreateDirectory( FileName );
  var Refused       := TempFileNameFor( FileName );
  WriteText( Refused, 'new settings' );
  Assert.IsTrue( SetFileAttributes( PChar( Refused ), FILE_ATTRIBUTE_READONLY ) );
  Assert.WillRaise(
    procedure
    begin
      ReplaceFileAtomically( Refused, FileName );
    end, EInOutError );
  Assert.IsFalse( FileExists( Refused ), 'the temporary file is cleaned up' );
end;

procedure TTestPluginConfigCore.TestWriteFileAtomicallyCleansUpAfterAFailedWriter;
begin
  var FileName      := TPath.Combine( FFolder, 'List.txt' );
  WriteFileAtomically( FileName,
    procedure( Name: string )
    begin
      TFile.WriteAllText( Name, 'first' );
    end );
  Assert.AreEqual( 'first', ReadText( FileName ) );

  Assert.WillRaise(
    procedure
    begin
      WriteFileAtomically( FileName,
        procedure( Name: string )
        begin
          TFile.WriteAllText( Name, 'half a li' );
          RaiseLastOSError( ERROR_DISK_FULL );
        end );
    end, EOSError );
  Assert.AreEqual( 'first', ReadText( FileName ), 'the old file is untouched' );
  Assert.AreEqual<Integer>( 1, Length( TDirectory.GetFiles( FFolder ) ), 'no temporary file is left' );

  Assert.WillRaise(
    procedure
    begin
      WriteFileAtomically( FileName, nil );
    end, EArgumentNilException );
end;

procedure TTestPluginConfigCore.TestMergeUnstoredDefaultLeavesTheOtherIdesValue;
begin
  Assert.AreEqual( SettingsDoc( [ '<A Active="False"><X Value="2"/><Y Value="7"/></A>' ] ),
    MergeSettingsXml( SettingsDoc( [ '<A Active="True"><X Value="2"/><Y Value="5"/></A>' ] ),
    SettingsDoc( [ '<A Active="False"><X Value="1"/><Y Value="7"/></A>' ] ), [ 'A' ],
    SettingsDoc( [ '<A><X Value="1"/></A>' ] ),
    SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="5"/></A>' ] ) ), False );
end;

procedure TTestPluginConfigCore.TestMergeUnstoredFeatureLeavesTheOtherIdesValues;
begin
  var Ours          := SettingsDoc( [ '<A Active="True"><X Value="2"/><Y Value="5"/></A>' ] );
  var Disk          := SettingsDoc( [ '<A Active="False"><X Value="1"/><Y Value="7"/></A>' ] );
  var Defaults      := SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="5"/></A>' ] );
  var Expected      := SettingsDoc( [ '<A Active="False"><X Value="2"/><Y Value="7"/></A>' ] );
  Assert.AreEqual( Expected, MergeSettingsXml( Ours, Disk, [ 'A' ], SettingsDoc( [ '<B/>' ] ), Defaults ), False );
  Assert.AreEqual( Expected, MergeSettingsXml( Ours, Disk, [ 'A' ], '<DDevExtensions/>', Defaults ), False, 'empty file' );
end;

procedure TTestPluginConfigCore.TestMergeUnstoredSettingChangedHereWins;
begin
  Assert.AreEqual( SettingsDoc( [ '<A Active="False"><X Value="1"/><Y Value="6"/></A>' ] ),
    MergeSettingsXml( SettingsDoc( [ '<A Active="False"><X Value="1"/><Y Value="6"/></A>' ] ),
    SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="7"/></A>' ] ), [ 'A' ],
    SettingsDoc( [ '<A><X Value="1"/></A>' ] ),
    SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="5"/></A>' ] ) ), False );
end;

procedure TTestPluginConfigCore.TestMergeSettingAbsentFromTheFileIsWritten;
begin
  var Ours          := SettingsDoc( [ '<A Active="True"><X Value="2"/><Y Value="5"/></A>', '<B Active="True"/>' ] );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, SettingsDoc( [ '<A><X Value="1"/></A>' ] ), [ 'A', 'B' ],
    SettingsDoc( [ '<A><X Value="1"/></A>' ] ),
    SettingsDoc( [ '<A Active="True"><X Value="1"/><Y Value="5"/></A>', '<B Active="True"/>' ] ) ), False );
end;

procedure TTestPluginConfigCore.TestMergeRemovedSettingStaysOutWithDefaults;
begin
  Assert.AreEqual( SettingsDoc( [ '<A P="2" New="9"><X Value="2"/><New Value="9"/></A>' ] ),
    MergeSettingsXml( SettingsDoc( [ '<A P="2"><X Value="2"/></A>' ] ),
    SettingsDoc( [ '<A P="1" Q="1" New="9"><X Value="1"/><Y Value="7"/><New Value="9"/></A>' ] ), [ 'A' ],
    SettingsDoc( [ '<A P="1" Q="1"><X Value="1"/><Y Value="7"/></A>' ] ),
    SettingsDoc( [ '<A P="1" Q="1"><X Value="1"/><Y Value="5"/></A>' ] ) ), False );
end;

procedure TTestPluginConfigCore.TestMergeAttributesOneByOne;
begin
  var Base          := SettingsDoc( [ '<A P="a &gt; b" Q="1"/>' ] );
  Assert.AreEqual( SettingsDoc( [ '<A P="2" Q="7"/>' ] ), MergeSettingsXml( SettingsDoc( [ '<A P="2" Q="1"/>' ] ),
    SettingsDoc( [ '<A P="a &gt; b" Q="7"/>' ] ), [ 'A' ], Base ), False, 'no children' );
  Assert.AreEqual( SettingsDoc( [ '<A P="2" Q="7"><X Value="3"/></A>' ] ),
    MergeSettingsXml( SettingsDoc( [ '<A P="2" Q="1"></A>' ] ),
    SettingsDoc( [ '<A P=''a > b'' Q="7"><X Value="3"/></A>' ] ), [ 'A' ], Base ), False, 'children on the disk only' );
end;

procedure TTestPluginConfigCore.TestMergeChangedBackToDefaultIsAChange;
begin
  Assert.AreEqual( SettingsDoc( [ '<A><X Value="5"/></A>' ] ), MergeSettingsXml( SettingsDoc( [ '<A><X Value="5"/></A>' ] ),
    SettingsDoc( [ '<A><X Value="8"/></A>' ] ), [ 'A' ], SettingsDoc( [ '<A><X Value="8"/></A>' ] ),
    SettingsDoc( [ '<A><X Value="5"/></A>' ] ) ), False );
end;

procedure TTestPluginConfigCore.TestMergeDamagedAttributeOnDiskKeepsOurs;
begin
  var Ours          := SettingsDoc( [ '<A P="2" Q="1"/>' ] );
  var Base          := SettingsDoc( [ '<A P="1" Q="1"/>' ] );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, SettingsDoc( [ '<A P=1 Q="7"/>' ] ), [ 'A' ], Base ), False );
  Assert.AreEqual( Ours, MergeSettingsXml( Ours, SettingsDoc( [ '<A P="1" Q= />' ] ), [ 'A' ], Base ), False );
end;

/// <summary>Runs a procedure on a thread and fails the test when it does not end in time.</summary>
/// <param name="AWhat">What was run, for the message.</param>
/// <param name="AProc">The procedure.</param>
procedure EndsInTime( const AWhat: string; const AProc: TProc );
const
  cLimitMs          = 20000;
begin
  var Failure: string := '';
  var Worker        := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        AProc( );
      except
        on E: Exception do
          Failure   := E.ClassName + ': ' + E.Message;
      end;
    end );
  Worker.FreeOnTerminate := False;
  try
    Worker.Start;
    if WaitForSingleObject( Worker.Handle, cLimitMs ) <> WAIT_OBJECT_0 then
    begin
      // It would never end, and take all memory: stopped hard, as the test has failed anyway
      TerminateThread( Worker.Handle, 1 );
      Assert.Fail( AWhat + ' did not end' );
    end;
  finally
    Worker.Free;
  end;
  Assert.AreEqual( '', Failure, AWhat );
end;

procedure TTestPluginConfigCore.TestMergeDamagedTagsOnDiskEnd;
begin
  var Ours          := SettingsDoc( [ '<A P="2" Q="1"><X Value="2"/></A>' ] );
  var Base          := SettingsDoc( [ '<A P="1" Q="1"><X Value="1"/></A>' ] );
  for var Damaged in [ '<A x''="''></A>', '<A P=''"'' x''="''/>', '<A P="1"Q="1"/>', '<A ="1"/>', '<A P Q="1"/>', '<A P="1" "Q"="1"/>',
    '<A P="1" Q=''1"/>', '<A P="1" Q="1" junk/>', '<A P=="1"/>' ] do
  begin
    var Merged      := '';
    EndsInTime( Damaged,
      procedure
      begin
        Merged      := MergeSettingsXml( Ours, SettingsDoc( [ Damaged ] ), [ 'A' ], Base );
      end );
    Assert.AreEqual( Ours, Merged, False, Damaged );
  end;
end;

procedure TTestPluginConfigCore.TestMergeAnySingleDamageEnds;
const
  cNode             = '<A P="1" Q=''a"b''><!--c--><X Value="1"/><Y>t</Y></A>';
  cMarks            = '<>"''=/!- ?&';
begin
  var Ours          := SettingsDoc( [ '<A P="2" Q="3"><X Value="2"/><Y>t</Y></A>' ] );
  var Whole         := SettingsDoc( [ cNode ] );
  var Lost          := ''; // the first damage that cost this IDE its change
  EndsInTime( 'A merge with one damaged character',
    procedure
    begin
      for var I := 1 to Length( cNode ) do
        for var M := 0 to Length( cMarks ) do
        begin
          var Damaged := cNode;
          if M = 0 then
            Delete( Damaged, I, 1 )
          else
            Insert( cMarks[ M ], Damaged, I );
          Damaged   := SettingsDoc( [ Damaged ] );
          if ( Lost = '' ) and ( ( Pos( 'Value="2"', MergeSettingsXml( Ours, Damaged, [ 'A' ], Whole ) ) = 0 ) or
            ( Pos( 'Value="2"', MergeSettingsXml( Ours, Whole, [ 'A' ], Damaged ) ) = 0 ) ) then
            Lost    := Damaged;
        end;
    end );
  Assert.AreEqual( '', Lost, 'the change made here is lost' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestPluginConfigCore );

end.

