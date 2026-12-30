{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Options page for Export Options                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Options page frame for Export Options: export every DDevExtensions option to one file, or import one, shown under
/// Tools > Options > Third Party > DDevExtensions.
/// </summary>
unit FrmeOptionPageSettingsTransfer;

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Buttons,
  TreePages, FrmeBase;

type
  /// <summary>Frame implementing ITreePageComponent for the Export Options page.</summary>
  TFrameOptionPageSettingsTransfer = class( TFrameBase, ITreePageComponent )
    /// <summary>Writes every DDevExtensions option to a file.</summary>
    btnExport: TBitBtn;
    /// <summary>Installs the options from a file, for use after Delphi restarts.</summary>
    btnImport: TBitBtn;
    /// <summary>An export holds, and an import installs, the Library Path Sorter's backup history.</summary>
    cbxLibraryPathBackups: TCheckBox;
    /// <summary>Says what happened last, and when Delphi must restart.</summary>
    lblState: TLabel;
    /// <summary>Asks for a file name and writes the export.</summary>
    /// <param name="Sender">The Export button.</param>
    procedure btnExportClick( Sender: TObject );
    /// <summary>Asks for an export, shows what it holds, and installs it once confirmed.</summary>
    /// <param name="Sender">The Import button.</param>
    procedure btnImportClick( Sender: TObject );
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).
    /// </summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TSettingsTransferConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TSettingsTransferConfig.</exception>
    function Config: TObject;
    /// <summary>Stores the tick box in the configuration, so an export and an import use it at once.</summary>
    /// <returns>Why it could not be saved for the next session; empty when it was, or has not changed.  It is used now either
    /// way.</returns>
    function TakeTickBox: string;
    /// <summary>Says under the buttons that this page's own choices could not be saved.</summary>
    /// <param name="ABefore">What to say first; '' for nothing.</param>
    /// <param name="AProblem">Why they were not saved; '' leaves only ABefore, and with that empty too the text as it is.</param>
    procedure ShowNotKept( const ABefore, AProblem: string );
    /// <summary>Shows a failure the user can act on.</summary>
    /// <param name="AWhat">What failed: Export or Import.</param>
    /// <param name="AMessage">Why.</param>
    procedure ShowFailure( const AWhat, AMessage: string );
    /// <summary>Disables Import, and says Delphi must restart, once an import has run.</summary>
    procedure ShowState;
  public
    /// <summary>Receives the TSettingsTransferConfig instance to edit.</summary>
    /// <param name="UserData">A TSettingsTransferConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the tick box.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TSettingsTransferConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the tick box into the configuration.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TSettingsTransferConfig.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.UITypes, System.Zip, System.DateUtils, Xml.xmldom, System.Win.ComObj, Vcl.Dialogs, IDEHooks, PluginConfig,
  SettingsTransferCore, SettingsTransfer;

{$R *.dfm}

/// <summary>The folder a file dialog starts in: the last one used while it still exists, else Documents.</summary>
/// <param name="ALastFolder">The folder last used; empty the first time.</param>
/// <returns>The folder.</returns>
function FirstFolder( const ALastFolder: string ): string;
begin

  // Without a folder the dialog opens in the IDE's current folder ( the Bpl output folder )
  Result            := ALastFolder;
  if ( Result = '' ) or not DirectoryExists( Result ) then
    Result          := TPath.GetDocumentsPath;

end;

/// <summary>Where the settings an import replaced were kept, in words.</summary>
/// <param name="ABackup">The import's backup: an export, a folder, or empty.</param>
/// <returns>The sentence for the message.</returns>
function KeptText( const ABackup: string ): string;
begin

  Result            := KeptSettingsText( ABackup, ExtractFileName( Configuration.Filename ) );

end;

const
  /// <summary>The file filter of both file dialogs.</summary>
  cFilter           = 'DDevExtensions settings export (*.zip)|*.zip|All files (*.*)|*.*';
  /// <summary>The names of the parts of an export, as the import confirmation lists them.</summary>
  cFileNames: array[ TSettingsFile ] of string = ( 'every DDevExtensions option',
    'the Dependency Viewer''s layer configuration', 'the IDE Path Sorter''s backup history' );

{ TFrameOptionPageSettingsTransfer }

function TFrameOptionPageSettingsTransfer.Config: TObject;
begin

  if FConfig is not TSettingsTransferConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageSettingsTransfer: no TSettingsTransferConfig to edit' );
  Result            := FConfig;

end;

procedure TFrameOptionPageSettingsTransfer.SetUserData( UserData: TObject );
begin

  FConfig           := UserData;

end;

procedure TFrameOptionPageSettingsTransfer.ShowState;
begin

  var bImported     := TSettingsTransferConfig( Config ).Imported;
  btnImport.Enabled := not bImported;
  if bImported then
    lblState.Caption := 'Settings were imported.  Restart Delphi to use them: until then DDevExtensions saves no '
      + 'settings, so nothing changed here is kept.'
  else
    lblState.Caption := 'An export holds the options as last saved: changes on other pages count once you press Save.  '
      + 'An import takes effect when Delphi restarts.  Close any other Delphi IDE first.';

end;

procedure TFrameOptionPageSettingsTransfer.LoadData;
begin

  cbxLibraryPathBackups.Checked := TSettingsTransferConfig( Config ).IncludeLibraryPathBackups;
  ShowState;

end;

function TFrameOptionPageSettingsTransfer.TakeTickBox: string;
begin

  Result            := '';
  var oSettings     := TSettingsTransferConfig( Config );
  if oSettings.IncludeLibraryPathBackups = cbxLibraryPathBackups.Checked then
    Exit;
  oSettings.IncludeLibraryPathBackups := cbxLibraryPathBackups.Checked;
  Result            := oSettings.SaveReportingFailure;

end;

procedure TFrameOptionPageSettingsTransfer.ShowNotKept( const ABefore, AProblem: string );
begin

  var sText         := ABefore;
  if AProblem <> '' then
  begin
    if sText <> '' then
      sText         := sText + '  ';
    sText           := sText + 'The choices on this page could not be saved: ' + AProblem;
  end;
  if sText <> '' then
    lblState.Caption := sText;

end;

procedure TFrameOptionPageSettingsTransfer.SaveData;
begin

  // The Options dialog holds the file back until every page is saved, and reports that save itself
  ShowNotKept( '', TakeTickBox );

end;

procedure TFrameOptionPageSettingsTransfer.ShowFailure( const AWhat, AMessage: string );
begin

  MessageDlg( AWhat + ' failed: ' + AMessage, mtError, [ mbOK ], 0 );

end;

procedure TFrameOptionPageSettingsTransfer.btnExportClick( Sender: TObject );
begin

  var sNotKept      := TakeTickBox;
  ShowNotKept( '', sNotKept );
  var oSettings     := TSettingsTransferConfig( Config );
  var oDialog       := TSaveDialog.Create( nil );
  try
    oDialog.Title   := 'Export DDevExtensions options';
    oDialog.Filter  := cFilter;
    oDialog.DefaultExt := 'zip';
    oDialog.Options := oDialog.Options + [ ofOverwritePrompt, ofPathMustExist ];
    oDialog.InitialDir := FirstFolder( oSettings.LastFolder );
    oDialog.FileName := 'DDevExtensions settings ' + FormatDateTime( 'yyyy-mm-dd', Now ) + '.zip';
    if not oDialog.Execute( Handle ) then
      Exit;
    var sFailure    := '';
    try
      oSettings.ExportTo( oDialog.FileName );
    except
      // What the user can act on: a damaged settings document, or a file the disk refused
      on E: ESettingsArchive do
        sFailure    := E.Message;
      on E: EDOMParseError do
        sFailure    := 'the settings document is damaged: ' + E.Message;
      on E: EInOutError do
        sFailure    := E.Message;
      on E: EStreamError do
        sFailure    := E.Message;
      on E: EOSError do
        sFailure    := E.Message;
      on E: EOleError do
        sFailure    := E.Message;
    end;
    if sFailure <> '' then
    begin
      ShowFailure( 'Export', sFailure );
      Exit;
    end;
    oSettings.LastFolder := ExtractFileDir( oDialog.FileName );
    // This writes the tick box too, if it could not be saved above
    if not Configuration.SavesBlocked then
      sNotKept      := oSettings.SaveReportingFailure;
    ShowNotKept( 'Exported to ' + oDialog.FileName + '.', sNotKept );
  finally
    oDialog.Free;
  end;

end;

procedure TFrameOptionPageSettingsTransfer.btnImportClick( Sender: TObject );
begin

  ShowNotKept( '', TakeTickBox );
  var oSettings     := TSettingsTransferConfig( Config );
  // Only the listing's own failure is caught here: the message box raises nothing of that class
  try
    if oSettings.OtherIdeRunning then
    begin
      MessageDlg( 'Another Delphi IDE of this version is running.  Close it, then import: it would write its own '
        + 'settings back over the imported ones.', mtWarning, [ mbOK ], 0 );
      Exit;
    end;
  except
    on E: EOSError do
    begin
      ShowFailure( 'Import', 'the running programs could not be listed to check for another Delphi IDE: ' + E.Message );
      Exit;
    end;
  end;

  var oDialog       := TOpenDialog.Create( nil );
  try
    oDialog.Title   := 'Import DDevExtensions options';
    oDialog.Filter  := cFilter;
    oDialog.Options := oDialog.Options + [ ofFileMustExist ];
    oDialog.InitialDir := FirstFolder( oSettings.LastFolder );
    if not oDialog.Execute( Handle ) then
      Exit;

    var rInfo       : TSettingsArchiveInfo;
    var sFailure    := '';
    try
      rInfo         := ReadSettingsArchive( oDialog.FileName );
    except
      on E: ESettingsArchive do
        sFailure    := E.Message;
      on E: EZipException do
        sFailure    := 'the file is not a readable zip file: ' + E.Message;
      on E: EConvertError do
        sFailure    := 'its manifest cannot be read: ' + E.Message;
      on E: EStreamError do
        sFailure    := E.Message;
    end;
    if sFailure <> '' then
    begin
      ShowFailure( 'Import', sFailure );
      Exit;
    end;
    // Stored with the page.  An import that goes ahead takes the folder of the settings it brings
    oSettings.LastFolder := ExtractFileDir( oDialog.FileName );

    var sParts      := '';
    for var eFile := Low( TSettingsFile ) to High( TSettingsFile ) do
      if eFile in rInfo.Files then
      begin
        var sPart   := cFileNames[ eFile ];
        if ( eFile = sfLibraryPathBackups ) and not oSettings.IncludeLibraryPathBackups then
          sPart     := sPart + ' ( left out: the tick box is clear )'
        else if eFile = sfLibraryPathBackups then
          sPart     := sPart + ' ( takes the place of the backups made on this machine )';
        sParts      := sParts + sLineBreak + '  - ' + sPart;
      end;
    if ImportRemovesLayerConfig( rInfo.Files, oSettings.CurrentFiles( False )[ sfLayerConfig ] ) then
      sParts        := sParts + sLineBreak + sLineBreak + 'It holds no layer configuration, so this machine''s own '
        + '( the Dependency Viewer''s layers ) is removed.';
    var sPrompt     := Format( 'Import the options exported by DDevExtensions %s on %s?%s%s%s%s'
      + 'The settings now in use are kept first, in the Backups folder beside them.  The imported settings take '
      + 'effect when Delphi restarts; until then DDevExtensions saves no settings.',
      [ rInfo.Version, FormatDateTime( 'yyyy-mm-dd hh:nn', TTimeZone.Local.ToLocalTime( rInfo.Created ) ),
        sLineBreak, sParts, sLineBreak, sLineBreak ] );
    if rInfo.DelphiVersion <> DelphiVersion then
      sPrompt       := sPrompt + sLineBreak + sLineBreak + Format( 'They were written in another Delphi version '
        + '( BDS %s ): an option this version does not have is ignored.', [ rInfo.DelphiVersion ] );
    if MessageDlg( sPrompt, mtConfirmation, [ mbYes, mbNo ], 0, mbNo ) <> mrYes then
      Exit;

    var sBackup     := '';
    try
      sBackup       := oSettings.ImportFrom( oDialog.FileName );
    except
      on E: ESettingsArchive do
        sFailure    := E.Message;
      on E: EInvalidOpException do
        sFailure    := E.Message;
      on E: EDOMParseError do
        sFailure    := 'a settings document is damaged: ' + E.Message;
      on E: EInOutError do
        sFailure    := E.Message;
      on E: EStreamError do
        sFailure    := E.Message;
      on E: EOSError do
        sFailure    := E.Message;
      on E: EOleError do
        sFailure    := E.Message;
      on E: EZipException do
        sFailure    := E.Message;
    end;
    // Saving may be blocked even when the import failed part way: the page says so either way
    ShowState;
    if sFailure <> '' then
    begin
      if oSettings.Imported then
        sFailure    := sFailure + sLineBreak + sLineBreak + 'Some files may already be replaced.  '
          + KeptText( oSettings.LastBackup )
      else
        sFailure    := sFailure + sLineBreak + sLineBreak + 'Your settings were not changed.';
      ShowFailure( 'Import', sFailure );
      Exit;
    end;
    MessageDlg( 'Imported.  Restart Delphi to use the imported settings.' + sLineBreak + sLineBreak
      + KeptText( sBackup ), mtInformation, [ mbOK ], 0 );
  finally
    oDialog.Free;
  end;

end;

procedure TFrameOptionPageSettingsTransfer.Selected;
begin
end;

procedure TFrameOptionPageSettingsTransfer.Unselected;
begin
end;

end.
