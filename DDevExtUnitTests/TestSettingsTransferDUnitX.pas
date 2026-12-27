{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestSettingsTransferDUnitX;

/// <summary>
/// Tests for Export Options' IDE-free unit <c>SettingsTransferCore</c>: what a settings export holds, that it reads
/// back as written, that files which are not one are refused, and that per-machine values never travel.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Writing, checking and reading settings exports, and the per-machine values.</summary>
  [ TestFixture ]
  TTestSettingsTransfer = class
  private
    /// <summary>A folder of this test's own, removed afterwards.</summary>
    FFolder: string;
    /// <summary>A path in <see cref="FFolder"/>.</summary>
    /// <param name="AName">The file name.</param>
    /// <returns>The full path.</returns>
    function PathOf( const AName: string ): string;
    /// <summary>Writes a text file in <see cref="FFolder"/>.</summary>
    /// <param name="AName">The file name.</param>
    /// <param name="AText">Its text.</param>
    /// <returns>The full path.</returns>
    function WriteText( const AName, AText: string ): string;
  public
    /// <summary>Makes the test's folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Removes the test's folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves an export reads back as written: the manifest's version, Delphi version, time and files, and
    /// each file's content ( the layer configuration byte for byte ); a part whose source is missing is left out and
    /// not named.</summary>
    [ Test ]
    procedure Export_ReadsBackAsWritten;
    /// <summary>Proves an export leaves the Path Compactor's per-machine values behind while keeping its options, so
    /// another machine never takes over variables it did not create.</summary>
    [ Test ]
    procedure Export_LeavesMachineStateBehind;
    /// <summary>Proves an import keeps this machine's per-machine values and drops any the imported document
    /// carries, also when the imported document has no Path Compactor node, and works with no current document.
    /// </summary>
    [ Test ]
    procedure Import_KeepsThisMachinesState;
    /// <summary>Proves files that are not a settings export are refused before anything is taken from them: not a
    /// zip, a zip with no manifest, another product, an unknown format, a manifest naming a file that is missing,
    /// and one naming a file this version does not know.</summary>
    [ Test ]
    procedure Read_RefusesWhatIsNotAnExport;
    /// <summary>Proves that whichever single byte of an export is damaged, reading it either succeeds or raises the one
    /// exception its callers are told of: damaged compressed data raised another class, which is not for the user.</summary>
    [ Test ]
    procedure Read_AnyDamagedByteRaisesOnlyItsOwnException;
    /// <summary>Proves the message after an import says "could not be read" only of a settings file that was there: with
    /// none, only the other files are copied.</summary>
    [ Test ]
    procedure KeptSettingsText_SaysWhatWasKept;
    /// <summary>Proves a settings document whose root is not DDevExtensions' is refused on export and on import,
    /// and that a failed export leaves no file under the chosen name.</summary>
    [ Test ]
    procedure ForeignDocument_Refused;
    /// <summary>Proves a manifest that is damaged is refused with the archive's own exception, not a JSON, date or
    /// encoding one the options page would not catch: a value of the wrong type, a time that is not ISO 8601, a
    /// files list that is not a list, text that is not JSON, and bytes that are not UTF-8.</summary>
    [ Test ]
    procedure Read_RefusesDamagedManifest;
    /// <summary>Proves an import is not stopped by a damaged or foreign current settings document, which is when an
    /// import is most needed: there is nothing of this machine's to keep, so the imported values are dropped.
    /// </summary>
    [ Test ]
    procedure Import_DamagedCurrentKeepsNothing;
    /// <summary>Proves an export over an existing file replaces it whole, and leaves no temporary file beside it.
    /// </summary>
    [ Test ]
    procedure Export_ReplacesExistingFile;
    /// <summary>Proves the rule the import and its prompt share: the local layer configuration goes only when there
    /// is one and the export has none.  The prompt did not mention it.</summary>
    [ Test ]
    procedure Import_RemovesLayerConfigOnlyWhenExportHasNone;
    /// <summary>Proves a work folder that is held open, or gone already, raises nothing: an error there turned a finished
    /// import or export into a failure, and replaced the real error of a failed one.</summary>
    [ Test ]
    procedure RemoveWorkFolder_NeverRaises;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.Zip, System.DateUtils, SimpleXmlIntf, SimpleXmlImport,
  SettingsTransferCore;

const
  /// <summary>A settings document with a Path Compactor node holding per-machine values.</summary>
  cSettings         = '<?xml version="1.0" encoding="UTF-8"?>' + sLineBreak
    + '<DDevExtensions>' + sLineBreak
    + '  <Console><Shell Value="pwsh"/></Console>' + sLineBreak
    + '  <PathCompactor>' + sLineBreak
    + '    <Enabled Value="True"/>' + sLineBreak
    + '    <CreatedVariables>THERE_A;THERE_B</CreatedVariables>' + sLineBreak
    + '    <CreatedEnvironmentVariables>THERE_ENV</CreatedEnvironmentVariables>' + sLineBreak
    + '    <CreatedVariableLocations>THERE_LOC</CreatedVariableLocations>' + sLineBreak
    + '  </PathCompactor>' + sLineBreak
    + '</DDevExtensions>';

/// <summary>Writes a zip with the given entries, for the refusal tests.</summary>
/// <param name="AArchive">The zip file.</param>
/// <param name="ANames">Entry names.</param>
/// <param name="ATexts">Each entry's text.</param>
procedure WriteZip( const AArchive: string; const ANames, ATexts: array of string );
begin

  var oZip          := TZipFile.Create;
  try
    oZip.Open( AArchive, zmWrite );
    for var iIndex := 0 to High( ANames ) do
      oZip.Add( TEncoding.UTF8.GetBytes( ATexts[ iIndex ] ), ANames[ iIndex ] );
    oZip.Close;
  finally
    oZip.Free;
  end;

end;

/// <summary>Writes a zip whose manifest is the given bytes, with a good settings document.</summary>
/// <param name="AArchive">The zip file.</param>
/// <param name="AManifest">The manifest's bytes.</param>
procedure WriteZipWithManifest( const AArchive: string; const AManifest: TBytes );
begin

  var oZip          := TZipFile.Create;
  try
    oZip.Open( AArchive, zmWrite );
    oZip.Add( AManifest, cManifestEntry );
    oZip.Add( TEncoding.UTF8.GetBytes( cSettings ), 'Settings.xml' );
    oZip.Close;
  finally
    oZip.Free;
  end;

end;

/// <summary>How many temporary files a folder holds.</summary>
/// <param name="AFolder">The folder.</param>
/// <returns>The count of <c>*.tmp</c> files.</returns>
function TempFileCount( const AFolder: string ): Integer;
begin

  Result            := Length( TDirectory.GetFiles( AFolder, '*.tmp' ) );

end;

/// <summary>A manifest's text.</summary>
/// <param name="AProduct">The product.</param>
/// <param name="AFormat">The format.</param>
/// <param name="AFiles">The files array's JSON.</param>
/// <returns>The JSON text.</returns>
function Manifest( const AProduct: string; const AFormat: Integer; const AFiles: string ): string;
begin

  Result            := Format( '{"Product":"%s","Format":%d,"Version":"4.15.6.0","DelphiVersion":"37",'
    + '"Created":"2026-12-15T01:02:03.000Z","Files":%s}', [ AProduct, AFormat, AFiles ] );

end;

/// <summary>The text of a named child of a document's Path Compactor node.</summary>
/// <param name="AFileName">The settings document.</param>
/// <param name="AName">The child's name.</param>
/// <returns>Its text, or <c>(none)</c> when there is no such child or no Path Compactor node.</returns>
function MachineValue( const AFileName, AName: string ): string;
begin

  Result            := '(none)';
  var oFeature      := LoadXmlDocument( AFileName ).DocumentElement.ChildNodes.FindNode( 'PathCompactor' );
  if oFeature = nil then
    Exit;
  var oNode         := oFeature.ChildNodes.FindNode( AName );
  if oNode <> nil then
    Result          := oNode.Text;

end;

{ TTestSettingsTransfer }

procedure TTestSettingsTransfer.Setup;
begin

  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtSettingsTest-' + TGUID.NewGuid.ToString );
  ForceDirectories( FFolder );

end;

procedure TTestSettingsTransfer.TearDown;
begin

  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  // A string the fixture still holds after a test is charged to that test as a leak
  FFolder           := '';

end;

function TTestSettingsTransfer.PathOf( const AName: string ): string;
begin

  Result            := TPath.Combine( FFolder, AName );

end;

function TTestSettingsTransfer.WriteText( const AName, AText: string ): string;
begin

  Result            := PathOf( AName );
  TFile.WriteAllText( Result, AText, TEncoding.UTF8 );

end;

procedure TTestSettingsTransfer.Export_ReadsBackAsWritten;
begin

  var rSources      : TSettingsFilePaths;
  rSources[ sfSettings ] := WriteText( 'DDevExtensions37.xml', cSettings );
  rSources[ sfLayerConfig ] := WriteText( 'LayerConfig.txt', 'UI=Forms*' + sLineBreak + 'Core=*Core' );
  rSources[ sfLibraryPathBackups ] := PathOf( 'NotThere.xml' );
  var dCreated      := EncodeDateTime( 2026, 12, 15, 1, 2, 3, 0 );
  var sArchive      := PathOf( 'Export.zip' );
  WriteSettingsArchive( sArchive, rSources, '4.15.6.0', '37', dCreated );

  var rInfo         := ReadSettingsArchive( sArchive );
  Assert.AreEqual( cSettingsArchiveFormat, rInfo.Format );
  Assert.AreEqual( '4.15.6.0', rInfo.Version );
  Assert.AreEqual( '37', rInfo.DelphiVersion );
  Assert.AreEqual( dCreated, rInfo.Created, 1 / SecsPerDay, 'The time, to the second' );
  Assert.IsTrue( rInfo.Files = [ sfSettings, sfLayerConfig ], 'The missing backup history is left out' );
  Assert.AreEqual( 0, TempFileCount( FFolder ), 'No temporary file left' );

  var sLayer        := PathOf( 'LayerBack.txt' );
  ExtractSettingsFile( sArchive, sfLayerConfig, sLayer );
  Assert.AreEqual( TFile.ReadAllText( rSources[ sfLayerConfig ] ), TFile.ReadAllText( sLayer ) );
  var sBack         := PathOf( 'SettingsBack.xml' );
  ExtractSettingsFile( sArchive, sfSettings, sBack );
  Assert.AreEqual( 'pwsh', string( LoadXmlDocument( sBack ).DocumentElement.ChildNodes.FindNode( 'Console' )
    .ChildNodes.FindNode( 'Shell' ).Attributes[ 'Value' ] ) );
  Assert.WillRaise(
    procedure
    begin
      ExtractSettingsFile( sArchive, sfLibraryPathBackups, PathOf( 'None.xml' ) );
    end, ESettingsArchive );

end;

procedure TTestSettingsTransfer.Export_LeavesMachineStateBehind;
begin

  var sExported     := PathOf( 'Exported.xml' );
  PrepareSettingsForExport( WriteText( 'DDevExtensions37.xml', cSettings ), sExported );
  Assert.IsFalse( TFile.ReadAllText( sExported ).Contains( 'THERE_' ), 'No record of the variables goes out' );
  for var sName in cMachineStateNodes do
    Assert.AreEqual( '(none)', MachineValue( sExported, sName ), sName );
  var oFeature      := LoadXmlDocument( sExported ).DocumentElement.ChildNodes.FindNode( 'PathCompactor' );
  Assert.IsNotNull( oFeature, 'The feature''s options stay' );
  Assert.AreEqual( 'True', string( oFeature.ChildNodes.FindNode( 'Enabled' ).Attributes[ 'Value' ] ) );

end;

procedure TTestSettingsTransfer.Import_KeepsThisMachinesState;
begin

  var sCurrent      := WriteText( 'Current.xml', StringReplace( StringReplace( StringReplace( cSettings,
    'THERE_A;THERE_B', 'HERE_A', [] ), 'THERE_ENV', 'HERE_ENV', [] ), 'THERE_LOC', 'HERE_LOC', [] ) );
  var sImported     := WriteText( 'Imported.xml', cSettings );
  var sResult       := PathOf( 'Result.xml' );
  PrepareSettingsForImport( sImported, sCurrent, sResult );
  Assert.AreEqual( 'HERE_A', MachineValue( sResult, 'CreatedVariables' ) );
  Assert.AreEqual( 'HERE_ENV', MachineValue( sResult, 'CreatedEnvironmentVariables' ) );
  Assert.AreEqual( 'HERE_LOC', MachineValue( sResult, 'CreatedVariableLocations' ) );
  Assert.IsFalse( TFile.ReadAllText( sResult ).Contains( 'THERE_' ), 'None of the other machine''s variables' );
  Assert.IsFalse( TFile.ReadAllText( sResult ).Contains( 'Value=""' ), 'A kept value gains no empty attribute' );
  Assert.AreEqual( 'pwsh', string( LoadXmlDocument( sResult ).DocumentElement.ChildNodes.FindNode( 'Console' )
    .ChildNodes.FindNode( 'Shell' ).Attributes[ 'Value' ] ), 'The imported options' );

  // An imported document without the feature still gets this machine's values
  var sBare         := WriteText( 'Bare.xml', '<DDevExtensions><Console/></DDevExtensions>' );
  PrepareSettingsForImport( sBare, sCurrent, sResult );
  Assert.AreEqual( 'HERE_A', MachineValue( sResult, 'CreatedVariables' ) );

  // No current document: the imported values are dropped, nothing is kept
  PrepareSettingsForImport( sImported, PathOf( 'NoCurrent.xml' ), sResult );
  Assert.AreEqual( '(none)', MachineValue( sResult, 'CreatedVariables' ) );

end;

procedure TTestSettingsTransfer.Read_RefusesWhatIsNotAnExport;
begin

  var sNotZip       := WriteText( 'NotZip.zip', 'plain text' );
  var sNoManifest   := PathOf( 'NoManifest.zip' );
  WriteZip( sNoManifest, [ 'Settings.xml' ], [ cSettings ] );
  var sOtherProduct := PathOf( 'Other.zip' );
  WriteZip( sOtherProduct, [ cManifestEntry, 'Settings.xml' ], [ Manifest( 'Other', 1, '["Settings"]' ), cSettings ] );
  var sNewFormat    := PathOf( 'Format2.zip' );
  WriteZip( sNewFormat, [ cManifestEntry, 'Settings.xml' ], [ Manifest( 'DDevExtensions', 2, '["Settings"]' ),
    cSettings ] );
  var sMissing      := PathOf( 'Missing.zip' );
  WriteZip( sMissing, [ cManifestEntry, 'Settings.xml' ], [ Manifest( 'DDevExtensions', 1,
    '["Settings","LayerConfig"]' ), cSettings ] );
  var sUnknown      := PathOf( 'Unknown.zip' );
  WriteZip( sUnknown, [ cManifestEntry, 'Settings.xml' ], [ Manifest( 'DDevExtensions', 1,
    '["Settings","Passwords"]' ), cSettings ] );
  var sNoSettings   := PathOf( 'NoSettings.zip' );
  WriteZip( sNoSettings, [ cManifestEntry ], [ Manifest( 'DDevExtensions', 1, '[]' ) ] );

  for var sArchive in [ sNotZip, sNoManifest, sOtherProduct, sNewFormat, sMissing, sUnknown, sNoSettings ] do
    Assert.WillRaise(
      procedure
      begin
        ReadSettingsArchive( sArchive );
      end, ESettingsArchive, ExtractFileName( sArchive ) );

  // The control: the same shape with every part right reads
  var sGood         := PathOf( 'Good.zip' );
  WriteZip( sGood, [ cManifestEntry, 'Settings.xml' ], [ Manifest( 'DDevExtensions', 1, '["Settings"]' ), cSettings ] );
  Assert.IsTrue( ReadSettingsArchive( sGood ).Files = [ sfSettings ] );

end;

procedure TTestSettingsTransfer.Read_AnyDamagedByteRaisesOnlyItsOwnException;
const
  /// <summary>Every bit of the byte turned over.</summary>
  cMask             = $FF;
begin

  var rSources      : TSettingsFilePaths;
  rSources[ sfSettings ] := WriteText( 'DDevExtensions37.xml', cSettings );
  var sGood         := PathOf( 'Good.zip' );
  WriteSettingsArchive( sGood, rSources, '4.15.6.0', '37', EncodeDateTime( 2026, 12, 15, 1, 2, 3, 0 ) );
  var aBytes        := TFile.ReadAllBytes( sGood );
  var sDamaged      := PathOf( 'Damaged.zip' );
  var iRefused      := 0;
  for var iIndex := 0 to High( aBytes ) do
  begin
    aBytes[ iIndex ] := aBytes[ iIndex ] xor cMask;
    TFile.WriteAllBytes( sDamaged, aBytes );
    aBytes[ iIndex ] := aBytes[ iIndex ] xor cMask;
    try
      ReadSettingsArchive( sDamaged );
    except
      on ESettingsArchive do
        Inc( iRefused );
      on E: Exception do
        Assert.Fail( Format( 'Byte %d of %d, mask %x: %s: %s', [ iIndex, Length( aBytes ), cMask, E.ClassName, E.Message ] ) );
    end;
  end;
  // The rest are fields of the zip headers that the reader does not use, such as an entry's date
  Assert.IsTrue( iRefused > Length( aBytes ) div 2, Format( 'Only %d damaged bytes were noticed', [ iRefused ] ) );

end;

procedure TTestSettingsTransfer.KeptSettingsText_SaysWhatWasKept;
begin

  Assert.AreEqual( 'There were no settings to keep.', KeptSettingsText( '', 'DDevExtensions37.xml' ) );
  Assert.Contains( KeptSettingsText( PathOf( 'Before import.zip' ), 'DDevExtensions37.xml' ), 'Importing that file' );

  WriteText( 'LayerConfig.txt', 'UI=Forms*' );
  var sText         := KeptSettingsText( FFolder, 'DDevExtensions37.xml' );
  Assert.DoesNotContain( sText, 'could not be read' );
  Assert.Contains( sText, 'There was no settings file' );
  Assert.Contains( sText, FFolder );

  WriteText( 'DDevExtensions37.xml', '<damaged' );
  sText             := KeptSettingsText( FFolder, 'DDevExtensions37.xml' );
  Assert.Contains( sText, 'could not be read' );
  Assert.Contains( sText, FFolder );

end;

procedure TTestSettingsTransfer.ForeignDocument_Refused;
begin

  var sForeign      := WriteText( 'Foreign.xml', '<Other><Console/></Other>' );
  var sTarget       := PathOf( 'Out.xml' );
  Assert.WillRaise(
    procedure
    begin
      PrepareSettingsForExport( sForeign, sTarget );
    end, ESettingsArchive );
  Assert.WillRaise(
    procedure
    begin
      PrepareSettingsForImport( sForeign, '', sTarget );
    end, ESettingsArchive );

  var rSources      : TSettingsFilePaths;
  rSources[ sfSettings ] := sForeign;
  var sArchive      := PathOf( 'Foreign.zip' );
  Assert.WillRaise(
    procedure
    begin
      WriteSettingsArchive( sArchive, rSources, '4.15.6.0', '37', Now );
    end, ESettingsArchive );
  Assert.IsFalse( FileExists( sArchive ), 'No file under the chosen name' );
  Assert.AreEqual( 0, TempFileCount( FFolder ), 'No temporary file left' );

  rSources[ sfSettings ] := PathOf( 'Absent.xml' );
  Assert.WillRaise(
    procedure
    begin
      WriteSettingsArchive( sArchive, rSources, '4.15.6.0', '37', Now );
    end, ESettingsArchive, 'No settings document' );

end;

procedure TTestSettingsTransfer.Read_RefusesDamagedManifest;
begin

  var sGoodTail     := '"Version":"4.15.6.0","DelphiVersion":"37","Created":"2026-12-15T01:02:03.000Z","Files":["Settings"]}';
  var aCases        : TArray<TBytes> := [
    TEncoding.UTF8.GetBytes( '{"Product":"DDevExtensions","Format":"1",' + sGoodTail ),
    TEncoding.UTF8.GetBytes( '{"Product":"DDevExtensions","Format":1,"Version":"4.15.6.0","DelphiVersion":"37",'
      + '"Created":"yesterday","Files":["Settings"]}' ),
    TEncoding.UTF8.GetBytes( '{"Product":"DDevExtensions","Format":1,"Version":"4.15.6.0","DelphiVersion":"37",'
      + '"Created":"2026-12-15T01:02:03.000Z","Files":"Settings"}' ),
    TEncoding.UTF8.GetBytes( 'not JSON at all' ),
    TBytes.Create( $7B, $22, $FF, $FE, $C0, $22, $7D ) ];
  for var iIndex := 0 to High( aCases ) do
  begin
    var sArchive    := PathOf( Format( 'Damaged%d.zip', [ iIndex ] ) );
    WriteZipWithManifest( sArchive, aCases[ iIndex ] );
    Assert.WillRaise(
      procedure
      begin
        ReadSettingsArchive( sArchive );
      end, ESettingsArchive, ExtractFileName( sArchive ) );
  end;

  // The control: the same bytes with every value right read
  var sGood         := PathOf( 'Good.zip' );
  WriteZipWithManifest( sGood, TEncoding.UTF8.GetBytes( '{"Product":"DDevExtensions","Format":1,' + sGoodTail ) );
  Assert.IsTrue( ReadSettingsArchive( sGood ).Files = [ sfSettings ] );

end;

procedure TTestSettingsTransfer.Import_DamagedCurrentKeepsNothing;
begin

  var sImported     := WriteText( 'Imported.xml', cSettings );
  var sResult       := PathOf( 'Result.xml' );
  for var sCurrent in [ WriteText( 'Damaged.xml', '<DDevExtensions><Console>' ),
    WriteText( 'Foreign.xml', '<Other><PathCompactor><CreatedVariables>X</CreatedVariables></PathCompactor></Other>' ) ] do
  begin
    PrepareSettingsForImport( sImported, sCurrent, sResult );
    Assert.AreEqual( '(none)', MachineValue( sResult, 'CreatedVariables' ), ExtractFileName( sCurrent ) );
    Assert.AreEqual( 'pwsh', string( LoadXmlDocument( sResult ).DocumentElement.ChildNodes.FindNode( 'Console' )
      .ChildNodes.FindNode( 'Shell' ).Attributes[ 'Value' ] ), 'The imported options, ' + ExtractFileName( sCurrent ) );
  end;

end;

procedure TTestSettingsTransfer.Export_ReplacesExistingFile;
begin

  var rSources      : TSettingsFilePaths;
  rSources[ sfSettings ] := WriteText( 'DDevExtensions37.xml', cSettings );
  var sArchive      := WriteText( 'Export.zip', 'an older file under the same name' );
  WriteSettingsArchive( sArchive, rSources, '4.15.6.0', '37', Now );
  Assert.IsTrue( ReadSettingsArchive( sArchive ).Files = [ sfSettings ], 'The new export replaced the old file' );
  Assert.AreEqual( 0, TempFileCount( FFolder ), 'No temporary file left' );

end;

procedure TTestSettingsTransfer.Import_RemovesLayerConfigOnlyWhenExportHasNone;
begin

  var sLayer        := PathOf( 'LayerConfig.txt' );
  Assert.IsFalse( ImportRemovesLayerConfig( [ sfSettings ], sLayer ), 'There is none to remove' );
  WriteText( 'LayerConfig.txt', 'UI=Forms*' );
  Assert.IsTrue( ImportRemovesLayerConfig( [ sfSettings, sfLibraryPathBackups ], sLayer ) );
  Assert.IsFalse( ImportRemovesLayerConfig( [ sfSettings, sfLayerConfig ], sLayer ), 'It is replaced, not removed' );

end;

procedure TTestSettingsTransfer.RemoveWorkFolder_NeverRaises;
begin

  var sWork         := PathOf( 'Work' );
  ForceDirectories( sWork );
  var oHeld         := TFileStream.Create( TPath.Combine( sWork, 'Scanned.xml' ), fmCreate or fmShareExclusive );
  try
    Assert.IsFalse( RemoveWorkFolder( sWork ), 'held' );
    Assert.IsTrue( DirectoryExists( sWork ) );
  finally
    oHeld.Free;
  end;
  Assert.IsTrue( RemoveWorkFolder( sWork ), 'let go' );
  Assert.IsFalse( DirectoryExists( sWork ) );
  Assert.IsTrue( RemoveWorkFolder( sWork ), 'gone already' );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestSettingsTransfer );
end.
