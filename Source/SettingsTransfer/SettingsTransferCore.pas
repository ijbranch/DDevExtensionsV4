{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Export Options, by Jeremy North ( JED          *}
{* Software ).  Re-scoped to DDevExtensions' own options;                     *}
{* no code of it is used.                                                     *}
{*                                                                            *}
{******************************************************************************}

unit SettingsTransferCore;

/// <summary>The rules of Export Options, free of the IDE so the test suite can link them: what a settings export
/// holds, how it is written and checked, and the per-machine values that never travel in one.</summary>
/// <remarks>An export is a zip file holding <c>Manifest.json</c> and up to three files: the settings document, the
/// Dependency Viewer's layer configuration and the Library Path Sorter's backup history.  Entries are read by their
/// fixed names and written to paths the caller gives, so no name in an archive is ever used as a path.</remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>A file a settings export can hold.</summary>
  TSettingsFile = (
    /// <summary>The settings document ( <c>DDevExtensions37.xml</c> ): every feature's options.</summary>
    sfSettings,
    /// <summary>The Dependency Viewer's layer configuration ( <c>LayerConfig.txt</c> ).</summary>
    sfLayerConfig,
    /// <summary>The Library Path Sorter's backup history ( <c>LibraryPathBackups37.v2.xml</c> ).</summary>
    sfLibraryPathBackups );

  /// <summary>A set of the files a settings export can hold.</summary>
  TSettingsFiles = set of TSettingsFile;

  /// <summary>A path on disk for each file a settings export can hold; an empty path leaves that file out.</summary>
  TSettingsFilePaths = array[ TSettingsFile ] of string;

  /// <summary>What a settings export's manifest says.</summary>
  TSettingsArchiveInfo = record
    /// <summary>The archive format; <see cref="cSettingsArchiveFormat"/> is the only one known.</summary>
    Format: Integer;
    /// <summary>The DDevExtensions version that wrote it ( <c>4.15.6.0</c> ).</summary>
    Version: string;
    /// <summary>The Delphi version whose settings it holds ( <c>37</c> ).</summary>
    DelphiVersion: string;
    /// <summary>When it was written, in UTC.</summary>
    Created: TDateTime;
    /// <summary>The files it holds; always includes <c>sfSettings</c>.</summary>
    Files: TSettingsFiles;
  end;

  /// <summary>Raised when a file is not a settings export this version can read, or a settings document is not
  /// DDevExtensions'.</summary>
  ESettingsArchive = class( Exception );

const
  /// <summary>The archive format this version writes and reads.</summary>
  cSettingsArchiveFormat = 1;
  /// <summary>The largest entry an export may hold, in bytes: far above any real settings file, and small
  /// enough for the 32-bit IDE to read whole.</summary>
  cMaxSettingsEntrySize = 64 * 1024 * 1024;
  /// <summary>The name of the manifest inside an archive.</summary>
  cManifestEntry    = 'Manifest.json';
  /// <summary>The root element of DDevExtensions' settings document.</summary>
  cSettingsRoot     = 'DDevExtensions';

/// <summary>The name a file is stored under inside an archive ( the same for every Delphi version ).</summary>
/// <param name="AFile">The file.</param>
/// <returns><c>Settings.xml</c>, <c>LayerConfig.txt</c> or <c>LibraryPathBackups.xml</c>.</returns>
/// <exception cref="EArgumentOutOfRangeException"><paramref name="AFile"/> is not a member of the enumeration.
/// </exception>
function SettingsEntryName( const AFile: TSettingsFile ): string;

/// <summary>Writes a settings export.</summary>
/// <param name="AArchive">The zip file to write; replaced when it exists.</param>
/// <param name="ASources">The file on disk for each part; empty or missing leaves that part out, apart from the
/// settings document, which must exist.</param>
/// <param name="AVersion">The DDevExtensions version writing it.</param>
/// <param name="ADelphiVersion">The Delphi version whose settings these are.</param>
/// <param name="ACreated">When it is written, in UTC.</param>
/// <remarks>The settings document goes in through <see cref="PrepareSettingsForExport"/>, so its per-machine values
/// stay behind.  The archive is written to a temporary name beside it and moved into place in one step
/// ( <c>PluginConfigCore.ReplaceFileAtomically</c> ), so a failed export never leaves half a file under the chosen
/// name.</remarks>
/// <exception cref="ESettingsArchive">The settings document is missing or not DDevExtensions'.</exception>
/// <exception cref="System.SysUtils.EInOutError">The finished archive could not be moved into place.</exception>
procedure WriteSettingsArchive( const AArchive: string; const ASources: TSettingsFilePaths;
  const AVersion, ADelphiVersion: string; const ACreated: TDateTime );

/// <summary>Reads and checks a settings export's manifest.</summary>
/// <param name="AArchive">The zip file.</param>
/// <returns>What the manifest says, checked against the entries the archive holds, each of which has been read
/// whole ( so a damaged entry is found here, not part way through an import ).</returns>
/// <exception cref="ESettingsArchive">It is not a zip file, has no manifest, a manifest this version cannot read
/// ( not UTF-8 or JSON, a value missing or of the wrong type, a time that is not ISO 8601 ), an unknown format or
/// file, lacks a file its manifest names ( the settings document always ), or an entry cannot be read.</exception>
function ReadSettingsArchive( const AArchive: string ): TSettingsArchiveInfo;

/// <summary>Writes one file of a checked settings export to disk.</summary>
/// <param name="AArchive">The zip file, already checked by <see cref="ReadSettingsArchive"/>.</param>
/// <param name="AFile">The file to take out.</param>
/// <param name="ATarget">Where to write it; replaced when it exists.</param>
/// <exception cref="ESettingsArchive">The archive does not hold that file.</exception>
procedure ExtractSettingsFile( const AArchive: string; const AFile: TSettingsFile; const ATarget: string );

/// <summary>Copies a settings document without its per-machine values: the variables the Path Compactor created in
/// this machine's IDE ( <see cref="cMachineStateNodes"/> ).</summary>
/// <param name="ASource">The settings document.</param>
/// <param name="ATarget">Where to write the copy.</param>
/// <exception cref="ESettingsArchive">The document's root is not <c>DDevExtensions</c>.</exception>
procedure PrepareSettingsForExport( const ASource, ATarget: string );

/// <summary>Makes the document an import installs: the imported settings, with this machine's own per-machine
/// values in place of any the imported document carries.</summary>
/// <param name="AImported">The settings document taken from the export.</param>
/// <param name="ACurrent">This machine's settings document now; when it does not exist, is damaged or is not
/// DDevExtensions', there is nothing to keep.</param>
/// <param name="ATarget">Where to write the result.</param>
/// <exception cref="ESettingsArchive">The imported document's root is not <c>DDevExtensions</c>.</exception>
procedure PrepareSettingsForImport( const AImported, ACurrent, ATarget: string );

/// <summary>Tells whether importing an export removes this machine's layer configuration: an export holds one
/// whenever the settings it was made from had one, so none in it means none.</summary>
/// <param name="AFiles">The files the export holds.</param>
/// <param name="ALayerConfig">This machine's layer configuration file.</param>
/// <returns>True when the export has none and the file exists.</returns>
function ImportRemovesLayerConfig( const AFiles: TSettingsFiles; const ALayerConfig: string ): Boolean;

/// <summary>Where the settings an import replaced were kept, in words.</summary>
/// <param name="ABackup">The import's backup: an export, a folder of files, or empty.</param>
/// <param name="ASettingsFile">The name of the settings document, without a folder.  A folder that lacks it was made because
/// there was no such document, not because it could not be read.</param>
/// <returns>The sentence for the message.</returns>
function KeptSettingsText( const ABackup, ASettingsFile: string ): string;

/// <summary>Removes the temporary folder of an export or import, as far as Windows allows.</summary>
/// <remarks>A virus scanner can hold a file in it.  The work is done by then, or another error is on its way, so a folder
/// left behind is only noted in the debug output.</remarks>
/// <param name="AFolder">The folder.</param>
/// <returns>True when it is gone.</returns>
function RemoveWorkFolder( const AFolder: string ): Boolean;

const
  /// <summary>The feature whose settings hold per-machine values.</summary>
  cMachineStateFeature = 'PathCompactor';
  /// <summary>Its per-machine values: the lists of the variables it created in this machine's IDE, which builds up to 4.18.10
  /// kept here and later ones take over into the registry ( <c>CreatedVariables</c> ).  Carried to another machine they would
  /// claim variables that machine's IDE does not owe to it.</summary>
  cMachineStateNodes: array[ 0..2 ] of string = ( 'CreatedVariables', 'CreatedEnvironmentVariables',
    'CreatedVariableLocations' );

implementation

uses
  Winapi.Windows, System.IOUtils, System.JSON, System.Zip, System.DateUtils, System.Variants, Xml.xmldom,
  SimpleXmlIntf, SimpleXmlImport, PluginConfigCore, AtomicFileReplace;

const
  /// <summary>The manifest's key for each file a settings export can hold.</summary>
  cFileKeys: array[ TSettingsFile ] of string = ( 'Settings', 'LayerConfig', 'LibraryPathBackups' );

function SettingsEntryName( const AFile: TSettingsFile ): string;
begin

  case AFile of
    sfSettings: Result := 'Settings.xml';
    sfLayerConfig: Result := 'LayerConfig.txt';
    sfLibraryPathBackups: Result := 'LibraryPathBackups.xml';
  else
    raise EArgumentOutOfRangeException.Create( 'SettingsEntryName: unknown file' );
  end;

end;

function ImportRemovesLayerConfig( const AFiles: TSettingsFiles; const ALayerConfig: string ): Boolean;
begin

  Result            := ( sfLayerConfig not in AFiles ) and FileExists( ALayerConfig );

end;

function KeptSettingsText( const ABackup, ASettingsFile: string ): string;
begin

  if ABackup = '' then
    Result          := 'There were no settings to keep.'
  else if SameText( ExtractFileExt( ABackup ), '.zip' ) then
    Result          := 'The settings replaced are in ' + ABackup + '.  Importing that file, with the backup '
      + 'history tick box set, puts them back.'
  else if not FileExists( TPath.Combine( ABackup, ASettingsFile ) ) then
    Result          := 'There was no settings file to keep.  The other DDevExtensions files were copied to ' + ABackup
      + '.  Copy them back with Delphi closed to put them back.'
  else
    Result          := 'The settings in use could not be read, so their files were copied as they were to '
      + ABackup + '.  Copy them back with Delphi closed to put them back.';

end;

function RemoveWorkFolder( const AFolder: string ): Boolean;
begin

  // Delphi 13 passes over what it cannot delete, but raises this when the folder has gone or cannot be listed
  try
    TDirectory.Delete( AFolder, True );
  except
    on E: EInOutError do
      OutputDebugString( PChar( 'DDevExtensions: removing ' + AFolder + ': ' + E.Message ) );
  end;
  Result            := not DirectoryExists( AFolder );
  if not Result then OutputDebugString( PChar( 'DDevExtensions: ' + AFolder + ' was left behind' ) );

end;

/// <summary>Loads a settings document and checks it is DDevExtensions'.</summary>
/// <param name="AFileName">The document.</param>
/// <returns>The loaded document.</returns>
/// <exception cref="ESettingsArchive">It has no root element, or another one.</exception>
function LoadSettingsDocument( const AFileName: string ): IXmlDocument;
begin

  Result            := LoadXmlDocument( AFileName );
  if ( Result.DocumentElement = nil ) or not SameText( Result.DocumentElement.NodeName, cSettingsRoot ) then
    raise ESettingsArchive.CreateFmt( '%s is not a DDevExtensions settings document.', [ AFileName ] );

end;

/// <summary>Takes every per-machine value out of a document's machine-state feature node.</summary>
/// <param name="ARoot">The document's root element.</param>
procedure RemoveMachineState( const ARoot: IXmlNode );
begin

  var oFeature      := ARoot.ChildNodes.FindNode( cMachineStateFeature );
  if oFeature = nil then
    Exit;
  for var sName in cMachineStateNodes do
    oFeature.ChildNodes.DeleteNodes( sName );

end;

procedure PrepareSettingsForExport( const ASource, ATarget: string );
begin

  var oDocument     := LoadSettingsDocument( ASource );
  RemoveMachineState( oDocument.DocumentElement );
  oDocument.SaveToFile( ATarget );

end;

procedure PrepareSettingsForImport( const AImported, ACurrent, ATarget: string );
begin

  var oDocument     := LoadSettingsDocument( AImported );
  RemoveMachineState( oDocument.DocumentElement );
  if FileExists( ACurrent ) then
  begin
    var oCurrent    : IXmlNode := nil;
    try
      oCurrent      := LoadSettingsDocument( ACurrent ).DocumentElement.ChildNodes.FindNode( cMachineStateFeature );
    except
      // A damaged or foreign current file holds nothing to keep: the import is what repairs it
      on EDOMParseError do
        oCurrent    := nil;
      on ESettingsArchive do
        oCurrent    := nil;
    end;
    if oCurrent <> nil then
    begin
      var oFeature  := oDocument.DocumentElement.ChildNodes.FindNode( cMachineStateFeature );
      if oFeature = nil then
        oFeature    := oDocument.DocumentElement.AddChild( cMachineStateFeature );
      for var sName in cMachineStateNodes do
      begin
        var oKept   := oCurrent.ChildNodes.FindNode( sName );
        if oKept = nil then
          Continue;
        var oCopy   := oFeature.AddChild( sName );
        oCopy.Text  := oKept.Text;
        // The XML wrapper returns '' for a missing attribute: copying that would add an empty one
        var vValue  := oKept.Attributes[ 'Value' ];
        if XmlValuePresent( vValue ) then
          oCopy.Attributes[ 'Value' ] := vValue;
      end;
    end;
  end;
  oDocument.SaveToFile( ATarget );

end;

/// <summary>The manifest's text for an archive.</summary>
/// <param name="AVersion">The DDevExtensions version.</param>
/// <param name="ADelphiVersion">The Delphi version.</param>
/// <param name="ACreated">When, in UTC.</param>
/// <param name="AFiles">The files the archive holds.</param>
/// <returns>The JSON text.</returns>
function ManifestText( const AVersion, ADelphiVersion: string; const ACreated: TDateTime;
  const AFiles: TSettingsFiles ): string;
begin

  var oManifest     := TJSONObject.Create;
  try
    oManifest.AddPair( 'Product', cSettingsRoot );
    oManifest.AddPair( 'Format', TJSONNumber.Create( cSettingsArchiveFormat ) );
    oManifest.AddPair( 'Version', AVersion );
    oManifest.AddPair( 'DelphiVersion', ADelphiVersion );
    oManifest.AddPair( 'Created', DateToISO8601( ACreated, True ) );
    var oFiles      := TJSONArray.Create;
    oManifest.AddPair( 'Files', oFiles );
    for var eFile := Low( TSettingsFile ) to High( TSettingsFile ) do
      if eFile in AFiles then
        oFiles.Add( cFileKeys[ eFile ] );
    Result          := oManifest.Format( 2 );
  finally
    oManifest.Free;
  end;

end;

procedure WriteSettingsArchive( const AArchive: string; const ASources: TSettingsFilePaths;
  const AVersion, ADelphiVersion: string; const ACreated: TDateTime );
begin

  if ( ASources[ sfSettings ] = '' ) or not FileExists( ASources[ sfSettings ] ) then
    raise ESettingsArchive.Create( 'There is no settings document to export.' );

  var sWork         := TPath.Combine( TPath.GetTempPath, 'DDevExtExport-' + TGUID.NewGuid.ToString );
  ForceDirectories( sWork );
  try
    var eFiles      : TSettingsFiles := [ sfSettings ];
    var sSettings   := TPath.Combine( sWork, SettingsEntryName( sfSettings ) );
    PrepareSettingsForExport( ASources[ sfSettings ], sSettings );

    var sTemp       := TempFileNameFor( AArchive );
    try
      var oZip      := TZipFile.Create;
      try
        oZip.Open( sTemp, zmWrite );
        oZip.Add( sSettings, SettingsEntryName( sfSettings ) );
        for var eFile := Succ( sfSettings ) to High( TSettingsFile ) do
          if ( ASources[ eFile ] <> '' ) and FileExists( ASources[ eFile ] ) then
          begin
            oZip.Add( ASources[ eFile ], SettingsEntryName( eFile ) );
            Include( eFiles, eFile );
          end;
        oZip.Add( TEncoding.UTF8.GetBytes( ManifestText( AVersion, ADelphiVersion, ACreated, eFiles ) ),
          cManifestEntry );
        oZip.Close;
      finally
        oZip.Free;
      end;
      ReplaceFileAtomically( sTemp, AArchive );
    finally
      if FileExists( sTemp ) then
        TFile.Delete( sTemp );
    end;
  finally
    RemoveWorkFolder( sWork );
  end;

end;

/// <summary>Reads one entry of an archive as bytes.</summary>
/// <param name="AZip">The open archive.</param>
/// <param name="AName">The entry's name.</param>
/// <param name="ABytes">The entry's bytes.</param>
/// <returns>False when the archive has no such entry.</returns>
function ReadEntry( const AZip: TZipFile; const AName: string; out ABytes: TBytes ): Boolean;
begin

  var iIndex        := AZip.IndexOf( AName );
  Result            := iIndex >= 0;
  if not Result then
    Exit;
  // The size comes from the archive's own header: a forged one would allocate it before the CRC check
  if AZip.FileInfo[ iIndex ].UncompressedSize > cMaxSettingsEntrySize then
    raise ESettingsArchive.CreateFmt( '%s in the export is larger than a settings file can be ( %d MB ).',
      [ AName, cMaxSettingsEntrySize div ( 1024 * 1024 ) ] );
  AZip.Read( iIndex, ABytes );

end;

/// <summary>The manifest's value under a key, of a given JSON type.</summary>
/// <param name="AManifest">The manifest.</param>
/// <param name="AKey">The key.</param>
/// <param name="AType">The JSON class the value must be.</param>
/// <param name="AArchive">The archive, for the message.</param>
/// <returns>The value.</returns>
/// <exception cref="ESettingsArchive">The key is missing, or its value is of another type.</exception>
function ManifestValue( const AManifest: TJSONObject; const AKey: string; const AType: TClass;
  const AArchive: string ): TJSONValue;
begin

  // Presence and type are checked first: GetValue<T> would raise EJSONException, TryGetValue leave a default
  Result            := AManifest.FindValue( AKey );
  if Result = nil then
    raise ESettingsArchive.CreateFmt( 'The manifest of %s has no %s.', [ AArchive, AKey ] );
  if not Result.InheritsFrom( AType ) then
    raise ESettingsArchive.CreateFmt( 'The manifest of %s has a %s of the wrong kind.', [ AArchive, AKey ] );

end;

/// <summary>Reads what a manifest says.</summary>
/// <param name="AText">The manifest's bytes.</param>
/// <param name="AArchive">The archive, for the messages.</param>
/// <returns>What it says; the files not yet checked against the archive.</returns>
/// <exception cref="ESettingsArchive">It cannot be read, or says something this version does not accept.</exception>
function ParseManifest( const AText: TBytes; const AArchive: string ): TSettingsArchiveInfo;
begin

  Result            := Default( TSettingsArchiveInfo );
  var sText         := '';
  try
    sText           := TEncoding.UTF8.GetString( AText );
  except
    on EEncodingError do
      raise ESettingsArchive.CreateFmt( 'The manifest of %s is not UTF-8 text.', [ AArchive ] );
  end;
  var oValue        := TJSONObject.ParseJSONValue( sText );
  try
    if oValue is not TJSONObject then
      raise ESettingsArchive.CreateFmt( 'The manifest of %s cannot be read.', [ AArchive ] );
    var oManifest   := TJSONObject( oValue );
    if TJSONString( ManifestValue( oManifest, 'Product', TJSONString, AArchive ) ).Value <> cSettingsRoot then
      raise ESettingsArchive.CreateFmt( '%s is not a DDevExtensions settings export.', [ AArchive ] );
    var oFormat     := TJSONNumber( ManifestValue( oManifest, 'Format', TJSONNumber, AArchive ) );
    if oFormat.AsDouble <> cSettingsArchiveFormat then
      raise ESettingsArchive.CreateFmt( '%s was written in format %s; this version reads format %d only.',
        [ AArchive, oFormat.Value, cSettingsArchiveFormat ] );
    Result.Format   := cSettingsArchiveFormat;
    Result.Version  := TJSONString( ManifestValue( oManifest, 'Version', TJSONString, AArchive ) ).Value;
    Result.DelphiVersion := TJSONString( ManifestValue( oManifest, 'DelphiVersion', TJSONString, AArchive ) ).Value;
    var sCreated    := TJSONString( ManifestValue( oManifest, 'Created', TJSONString, AArchive ) ).Value;
    if not TryISO8601ToDate( sCreated, Result.Created, True ) then
      raise ESettingsArchive.CreateFmt( 'The manifest of %s has a time that cannot be read: %s.', [ AArchive, sCreated ] );
    for var oFile in TJSONArray( ManifestValue( oManifest, 'Files', TJSONArray, AArchive ) ) do
    begin
      var bKnown    := False;
      if oFile is TJSONString then
        for var eFile := Low( TSettingsFile ) to High( TSettingsFile ) do
          if TJSONString( oFile ).Value = cFileKeys[ eFile ] then
          begin
            Include( Result.Files, eFile );
            bKnown  := True;
          end;
      if not bKnown then
        raise ESettingsArchive.CreateFmt( 'The manifest of %s names a file this version does not know: %s.',
          [ AArchive, oFile.ToJSON ] );
    end;
  finally
    oValue.Free;
  end;

end;

function ReadSettingsArchive( const AArchive: string ): TSettingsArchiveInfo;
begin

  var oZip          := TZipFile.Create;
  try
    try
      // Inside: it raises EZipException for a comment that runs past the end of the file
      if not TZipFile.IsValid( AArchive ) then
        raise ESettingsArchive.CreateFmt( '%s is not a zip file.', [ AArchive ] );
      oZip.Open( AArchive, zmRead );
      var aBytes    : TBytes;
      if not ReadEntry( oZip, cManifestEntry, aBytes ) then
        raise ESettingsArchive.CreateFmt( '%s is not a DDevExtensions settings export: it has no %s.',
          [ AArchive, cManifestEntry ] );
      Result        := ParseManifest( aBytes, AArchive );
      if sfSettings not in Result.Files then
        raise ESettingsArchive.CreateFmt( '%s holds no settings document.', [ AArchive ] );
      for var eFile := Low( TSettingsFile ) to High( TSettingsFile ) do
        if eFile in Result.Files then
        begin
          // Read whole, so a damaged entry is found now and not part way through an import
          if not ReadEntry( oZip, SettingsEntryName( eFile ), aBytes ) then
            raise ESettingsArchive.CreateFmt( '%s lacks %s, which its manifest names.',
              [ AArchive, SettingsEntryName( eFile ) ] );
        end;
    except
      // Damaged compressed data comes as this class too: TZipFile.Read wraps what the decompressor raised
      on E: EZipException do
        raise ESettingsArchive.CreateFmt( '%s cannot be read: %s', [ AArchive, E.Message ] );
      // An entry's name that is no longer valid UTF-8
      on E: EEncodingError do
        raise ESettingsArchive.CreateFmt( '%s cannot be read: %s', [ AArchive, E.Message ] );
    end;
  finally
    oZip.Free;
  end;

end;

procedure ExtractSettingsFile( const AArchive: string; const AFile: TSettingsFile; const ATarget: string );
begin

  var oZip          := TZipFile.Create;
  try
    oZip.Open( AArchive, zmRead );
    var aBytes      : TBytes;
    if not ReadEntry( oZip, SettingsEntryName( AFile ), aBytes ) then
      raise ESettingsArchive.CreateFmt( '%s holds no %s.', [ AArchive, SettingsEntryName( AFile ) ] );
    TFile.WriteAllBytes( ATarget, aBytes );
  finally
    oZip.Free;
  end;

end;

end.
