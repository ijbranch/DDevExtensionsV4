{******************************************************************************}
{*                                                                            *}
{* DDevExtensions Installer                                                   *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit Main;

/// <summary>
/// Installer / uninstaller main form. Detects which Delphi or RAD Studio editions
/// (and which IDE-host bitness) are installed on the user's machine, lets the user
/// tick which IDEs to install <c>DDevExtensions</c> into, then copies the
/// appropriate <c>DDevExtensionsNNN.dll</c> + <c>CompileInterceptorW(x64).dll</c>
/// into <c>%APPDATA%\DDevExtensions</c> and registers the wizard under the IDE's per-bitness
/// <c>Experts</c> / <c>Experts x64</c> registry key.
/// </summary>

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.Dialogs, Vcl.StdCtrls, Vcl.CheckLst,
  System.Win.Registry, AppConsts, Vcl.ComCtrls, Vcl.Buttons;

type
  /// <summary>
  /// Identifies a supported Delphi / RAD Studio installation that the installer
  /// can target. One enum value per (product version, IDE-host bitness) pair —
  /// e.g. <c>ekDelphi130</c> for the 32-bit Delphi 13 IDE host and
  /// <c>ekDelphi130x64</c> for its 64-bit sibling.  V4 supports Delphi 13 and
  /// later only.
  /// </summary>
  TEnvKind = ( ekDelphi130, ekDelphi130x64 );

  /// <summary>
  /// Static metadata describing one installer target. Populated once via the
  /// <see cref="EnvDatas"/> constant and consumed by detection, install and
  /// uninstall logic to locate the IDE root and write the right registry key.
  /// </summary>
  TEnvData = record
    /// <summary>File-name suffix used to pick the correct plug-in DLL (e.g. <c>'D130'</c> for 32-bit Delphi 13, <c>'D130x64'</c> for 64-bit).</summary>
    Version: string;
    /// <summary>Human-readable IDE name shown in the installer's check-list box.</summary>
    IDEName: string;
    /// <summary>Registry product key under <c>HKLM\Software\</c> / <c>HKCU\Software\</c> identifying the IDE installation.</summary>
    Key: string;
    /// <summary>Per-bitness Experts subkey under <see cref="Key"/>: <c>'Experts'</c> for the 32-bit IDE host, <c>'Experts x64'</c> for the 64-bit
    /// host.</summary>
    ExpertsSubKey: string;
    /// <summary>Path to the IDE host executable relative to <see cref="GetRootDir"/>, e.g. <c>'bin\bds.exe'</c> or <c>'bin64\bds.exe'</c>.</summary>
    HostExeRelPath: string;
    /// <summary>File name of the <c>CompileInterceptor</c> helper DLL deployed alongside the plug-in
    /// (per-bitness: <c>CompileInterceptorW.dll</c> or <c>CompileInterceptorWx64.dll</c>).</summary>
    CompInterceptorDll: string;
  end;

const
  /// <summary>
  /// One <see cref="TEnvData"/> per <see cref="TEnvKind"/>. Indexed by enum
  /// value to look up the registry key, target DLL suffix, host executable and
  /// per-bitness Experts subkey for a given IDE.
  /// </summary>
  EnvDatas          : array[ TEnvKind ] of TEnvData = (
    ( Version: 'D130'; IDEName: 'RAD Studio 13.0 (32-bit IDE)'; Key: 'Embarcadero\BDS\37.0'; ExpertsSubKey: 'Experts'; HostExeRelPath: 'bin\bds.exe';
      CompInterceptorDll: 'CompileInterceptorW.dll' ),
    ( Version: 'D130x64'; IDEName: 'RAD Studio 13.0 (64-bit IDE)'; Key: 'Embarcadero\BDS\37.0'; ExpertsSubKey: 'Experts x64'; HostExeRelPath: 'bin64\bds.exe';
      CompInterceptorDll: 'CompileInterceptorWx64.dll' )
    );

  /// <summary>
  /// The IDEs V4 no longer supports but V3 ( 3.28.47 and older ) could be installed in.  Never offered for install:
  /// they are read only by <see cref="TFormMain.InterceptorStillNeeded"/>, because every IDE shares one install
  /// folder, so uninstalling V4 must not delete a <c>CompileInterceptor</c> DLL that a V3 install there still loads.
  /// </summary>
  OlderEnvDatas     : array[ 0..4 ] of TEnvData = (
    ( Version: 'D103'; IDEName: 'RAD Studio 10.3'; Key: 'Embarcadero\BDS\20.0'; ExpertsSubKey: 'Experts'; HostExeRelPath: 'bin\bds.exe';
      CompInterceptorDll: 'CompileInterceptorW.dll' ),
    ( Version: 'D104'; IDEName: 'RAD Studio 10.4'; Key: 'Embarcadero\BDS\21.0'; ExpertsSubKey: 'Experts'; HostExeRelPath: 'bin\bds.exe';
      CompInterceptorDll: 'CompileInterceptorW.dll' ),
    ( Version: 'D110'; IDEName: 'RAD Studio 11.0'; Key: 'Embarcadero\BDS\22.0'; ExpertsSubKey: 'Experts'; HostExeRelPath: 'bin\bds.exe';
      CompInterceptorDll: 'CompileInterceptorW.dll' ),
    ( Version: 'D120'; IDEName: 'RAD Studio 12.0 (32-bit IDE)'; Key: 'Embarcadero\BDS\23.0'; ExpertsSubKey: 'Experts'; HostExeRelPath: 'bin\bds.exe';
      CompInterceptorDll: 'CompileInterceptorW.dll' ),
    ( Version: 'D120x64'; IDEName: 'RAD Studio 12.2+ (64-bit IDE)'; Key: 'Embarcadero\BDS\23.0'; ExpertsSubKey: 'Experts x64'; HostExeRelPath: 'bin64\bds.exe';
      CompInterceptorDll: 'CompileInterceptorWx64.dll' )
    );

type
  /// <summary>
  /// Main form of the installer. Owns a check-list of detected IDE installations
  /// and the Install / Uninstall / Quit buttons. Build-time DFM-bound members are
  /// the controls; private and public methods implement file-copy, expert
  /// registration and detection.
  /// </summary>
  TFormMain = class( TForm )
    /// <summary>Install-selected-IDEs button.</summary>
    btnInstall: TBitBtn;
    /// <summary>Close-the-installer button.</summary>
    btnQuit: TBitBtn;
    /// <summary>Uninstall-selected-IDEs button.</summary>
    btnUninstall: TBitBtn;
    /// <summary>Static label introducing the IDE check-list.</summary>
    Label1: TLabel;
    /// <summary>Check-list of detected IDE installations the user can tick to (un)install.</summary>
    cbxEnvs: TCheckListBox;
    /// <summary>Progress bar advanced as each ticked IDE is processed.</summary>
    pbProgress: TProgressBar;
    /// <summary>Says which IDEs are not listed or only for uninstalling, and why; hidden when all can be installed in.
    /// </summary>
    lblNotListed: TLabel;
    /// <summary>Handler for the Quit button — closes the form.</summary>
    /// <param name="Sender">The Quit button.</param>
    procedure btnQuitClick( Sender: TObject );
    /// <summary>Handler for the Install button — iterates ticked IDEs and calls <see cref="DoInstall"/>.</summary>
    /// <param name="Sender">The Install button.</param>
    procedure btnInstallClick( Sender: TObject );
    /// <summary>Handler for the Uninstall button — iterates ticked IDEs and calls <see cref="DoUninstall"/>.</summary>
    /// <param name="Sender">The Uninstall button.</param>
    procedure btnUninstallClick( Sender: TObject );
    /// <summary>Form constructor: detects installed IDEs and populates the check-list, pre-ticking those already registered.</summary>
    /// <param name="Sender">The form.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Suppresses resizing while the form is visible (cancels every resize attempt).</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="NewWidth">Proposed width (not changed).</param>
    /// <param name="NewHeight">Proposed height (not changed).</param>
    /// <param name="Resize">Set to False while the form is visible.</param>
    procedure FormCanResize( Sender: TObject; var NewWidth, NewHeight: Integer; var Resize: Boolean );
  private
    /// <summary>Cached path to the per-user <c>AppData</c> roaming directory, populated in <see cref="FormCreate"/>.</summary>
    FAppDataDirectory: string;
    /// <summary>The IDEs in the list that DDevExtensions is registered in, or has files left for, but cannot be installed in from here: they are
    /// offered for uninstalling only.</summary>
    FUninstallOnly: set of TEnvKind;
    /// <summary>Lists the IDEs as they are now, none ticked, with the reasons for those that cannot be installed in.</summary>
    /// <returns>Those reasons; empty when there are none.</returns>
    function FillList: string;
    /// <summary>Lists the IDEs again after an install or uninstall, keeping the ticks of those still listed.</summary>
    procedure RefreshList;
    /// <summary>Pumps the message queue while keeping the form disabled, used to refresh the progress bar during long operations.</summary>
    procedure SafeProcessMessages;

    /// <summary>
    /// Copies a single file from the installer's directory (or absolute path) into
    /// <paramref name="InstallDir"/>, creating the directory if missing.
    /// </summary>
    /// <param name="InstallDir">Destination directory.</param>
    /// <param name="FileName">Source file name (relative to installer) or absolute path.</param>
    /// <exception cref="EFileInUse">Another process, such as a running IDE, has the target loaded.</exception>
    /// <exception cref="EInstallError">The installation directory is empty or a root, cannot be created, or the copy fails.</exception>
    procedure InstallFile( const InstallDir, FileName: string );
    /// <summary>Writes the wizard registration value under <c>HKCU\Software\&lt;Key&gt;\&lt;ExpertsSubKey&gt;</c>.</summary>
    /// <param name="EnvData">Target IDE metadata.</param>
    /// <param name="Name">Wizard name (the registry value name, conventionally <c>'DDevExtensions'</c>).</param>
    /// <param name="Filename">Absolute path to the registered DLL.</param>
    /// <exception cref="EInstallError">The expert registry key cannot be opened or created.</exception>
    procedure RegisterExpert( const EnvData: TEnvData; const Name, Filename: string );
    /// <summary>Deletes a single file from <paramref name="InstallDir"/> if it exists.</summary>
    /// <param name="InstallDir">Directory that the file resides in.</param>
    /// <param name="FileName">File name (or path; only the file name component is used).</param>
    /// <exception cref="EFileInUse">Another process, such as a running IDE, has the file loaded.</exception>
    /// <exception cref="EInstallError">The file exists but cannot be deleted.</exception>
    procedure UninstallFile( const InstallDir, FileName: string );
    /// <summary>
    /// Copies the user guide when it is beside the installer, and takes Windows' "came from the Internet" mark off the
    /// copy: the help viewer shows a marked help file with empty pages.
    /// </summary>
    /// <param name="InstallDir">Destination directory.</param>
    /// <exception cref="EFileInUse">The guide is open in the help viewer.</exception>
    /// <exception cref="EInstallError">The copy fails, or the mark cannot be taken off.</exception>
    procedure InstallUserGuide( const InstallDir: string );
    /// <summary>Removes the wizard registration value under <c>HKCU\Software\&lt;Key&gt;\&lt;ExpertsSubKey&gt;</c>.</summary>
    /// <param name="EnvData">Target IDE metadata.</param>
    /// <param name="Name">Wizard name (the registry value to delete).</param>
    procedure UnregisterExpert( const EnvData: TEnvData; const Name: string );
    /// <summary>Returns <c>True</c> when the named expert is already registered for the given IDE.</summary>
    /// <param name="EnvData">Target IDE metadata.</param>
    /// <param name="Name">Wizard name to check (case-insensitive registry value).</param>
    /// <returns><c>True</c> when registered, <c>False</c> otherwise (including when the key is missing).</returns>
    function HasExpert( const EnvData: TEnvData; const Name: string ): Boolean;
    /// <summary>Whether the install folder holds the IDE's files: of an uninstall that took the registration away and then
    /// met a DLL a running IDE had loaded.  The IDE is then still listed, so the uninstall can be finished.</summary>
    /// <param name="EnvData">Target IDE metadata.</param>
    /// <returns>True for the plug-in or its map, and for the interceptor when no other IDE needs it.</returns>
    function HasFilesLeft( const EnvData: TEnvData ): Boolean;

    /// <summary>
    /// Performs the full installation for a single IDE target — creates the install directory,
    /// copies <see cref="TEnvData.CompInterceptorDll"/>, the appropriate <c>DDevExtensions&lt;Version&gt;.dll</c> and the
    /// matching <c>.map</c> (when the download has none of the same build, an installed one is removed), registers the wizard, then copies
    /// the user guide.
    /// </summary>
    /// <exception cref="EInstallError">Raised when the install folder cannot be determined or created, a file cannot be copied,
    /// or the expert cannot be registered.</exception>
    /// <param name="EnvData">The IDE target to install into.</param>
    procedure DoInstall( const EnvData: TEnvData );
    /// <summary>
    /// Reverses <see cref="DoInstall"/> for a single IDE target — deletes the files copied at
    /// install time, removes the registry entry and tries to remove the now-empty install dir.
    /// </summary>
    /// <param name="EnvData">The IDE target to uninstall from.</param>
    procedure DoUninstall( const EnvData: TEnvData );
    /// <summary>
    /// True when another IDE row that shares the CompileInterceptor DLL of <paramref name="EnvData"/> (same
    /// bitness, same install folder) still has DDevExtensions registered, so the DLL must stay.  The older IDEs in
    /// <see cref="OlderEnvDatas"/> count too: a V3 install there loads the same DLL.
    /// </summary>
    /// <param name="EnvData">The row being uninstalled (already unregistered).</param>
    /// <returns>True when the shared interceptor DLL is still needed.</returns>
    function InterceptorStillNeeded( const EnvData: TEnvData ): Boolean;
    /// <summary>Runs <paramref name="Action"/> for every ticked row, carrying on past a failing row, and reports the outcome.</summary>
    /// <param name="Action">DoInstall or DoUninstall.</param>
    /// <param name="Verb">Installation or Uninstallation, for the report of a failure.</param>
    /// <param name="ASuccess">What to say when no row failed.</param>
    procedure ProcessTickedRows( const Action: TProc<TEnvData>; const Verb, ASuccess: string );
  protected
    /// <summary>
    /// Per-frame action-state update: enables the Install / Uninstall buttons only when at
    /// least one IDE in the check-list is ticked, and Install only when every ticked one can be installed in.
    /// </summary>
    procedure UpdateActions; override;
  public
    /// <summary>
    /// Returns the IDE's root directory by reading the <c>RootDir</c> value first from
    /// <c>HKLM\Software\&lt;Key&gt;</c>, falling back to <c>HKCU\Software\&lt;Key&gt;</c>.
    /// </summary>
    /// <param name="EnvData">Target IDE metadata.</param>
    /// <returns>Trailing-slash-trimmed root directory, or empty string if not installed.</returns>
    function GetRootDir( const EnvData: TEnvData ): string;
    /// <summary>
    /// Returns the directory the plug-in should be copied into: the per-user
    /// <c>%AppData%\DDevExtensions</c>, so a standard user account can install without admin rights.
    /// </summary>
    /// <returns>Absolute install directory (created by <see cref="DoInstall"/> if missing).</returns>
    /// <exception cref="EInstallError">The per-user AppData folder could not be determined.</exception>
    function GetInstallDir: string;
  end;

var
  /// <summary>Auto-created singleton main form, owned by <c>Application</c>.</summary>
  FormMain          : TFormMain;

implementation

{$R *.dfm}

uses
  System.UITypes, // inline
  InstallSteps;

function TFormMain.GetRootDir( const EnvData: TEnvData ): string;
var
  Reg               : TRegistry;
begin
  Result            := '';
  Reg               := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_LOCAL_MACHINE;
    if Reg.OpenKeyReadOnly( '\Software\' + EnvData.Key ) and Reg.ValueExists( 'RootDir' ) then
      Result        := ExcludeTrailingPathDelimiter( Reg.ReadString( 'RootDir' ) )
    else
    begin
      Reg.Free;
      { Work around a bug in TRegistry }
      Reg           := TRegistry.Create;
      Reg.RootKey   := HKEY_CURRENT_USER;
      if Reg.OpenKeyReadOnly( '\Software\' + EnvData.Key ) and Reg.ValueExists( 'RootDir' ) then
        Result      := ExcludeTrailingPathDelimiter( Reg.ReadString( 'RootDir' ) );
    end;
  finally
    Reg.Free;
  end;
end;

function TFormMain.GetInstallDir: string;
begin
  // An empty AppData path would make this '\DDevExtensions': the root of the current drive
  if FAppDataDirectory = '' then
    raise EInstallError.Create( 'The per-user AppData folder could not be determined, so there is nowhere to install to.' );
  Result            := FAppDataDirectory + '\DDevExtensions';
end;

procedure TFormMain.btnQuitClick( Sender: TObject );
begin
  Close;
end;

procedure TFormMain.ProcessTickedRows( const Action: TProc<TEnvData>; const Verb, ASuccess: string );
begin
  var InUse         := False;
  var Failures      := TStringList.Create;
  try
    pbProgress.Position := 0;
    pbProgress.Visible := True;
    try
      // One row failing ( a DLL locked by a running IDE, say ) must not abandon the rows after it, and the
      // user must be told exactly which rows did not complete
      for var i := 0 to cbxEnvs.Items.Count - 1 do
      begin
        if cbxEnvs.Checked[ i ] then
          try
            Action( EnvDatas[ TEnvKind( cbxEnvs.Items.Objects[ i ] ) ] );
          except
            // What a file, folder or registry key can refuse.  Anything else is a fault of ours and goes on.
            on E: EInstallError do
            begin
              Failures.Add( cbxEnvs.Items[ i ] + ': ' + E.Message );
              InUse := InUse or ( E is EFileInUse );
            end;
            on E: EOSError do
              Failures.Add( cbxEnvs.Items[ i ] + ': ' + E.Message );
            on E: EInOutError do
              Failures.Add( cbxEnvs.Items[ i ] + ': ' + E.Message );
            on E: EStreamError do
              Failures.Add( cbxEnvs.Items[ i ] + ': ' + E.Message );
            on E: ERegistryException do
              Failures.Add( cbxEnvs.Items[ i ] + ': ' + E.Message );
          end;
        pbProgress.Position := i + 1;
        SafeProcessMessages;
      end;
    finally
      pbProgress.Visible := False;
    end;
    RefreshList; // an IDE that was only listed for uninstalling may have gone from it
    if Failures.Count = 0 then
      MessageDlg( ASuccess, mtInformation, [ mbOk ], 0 )
    else
    begin
      var Advice    := '';
      if InUse then
        Advice      := sLineBreak + FileInUseAdvice;
      MessageDlg( Verb + ' did not complete for:' + sLineBreak + sLineBreak + Failures.Text + Advice, mtError, [ mbOk ], 0 );
    end;
  finally
    Failures.Free;
  end;
end;

procedure TFormMain.btnInstallClick( Sender: TObject );
begin
  ProcessTickedRows(
    procedure( Env: TEnvData )
    begin
      DoInstall( Env );
    end, 'Installation', InstalledText );
end;

procedure TFormMain.btnUninstallClick( Sender: TObject );
begin
  ProcessTickedRows(
    procedure( Env: TEnvData )
    begin
      DoUninstall( Env );
    end, 'Uninstallation', 'Uninstallation was successful.' );
end;

procedure TFormMain.UpdateActions;
begin
  inherited UpdateActions;
  var bTicked       := False;
  var bInstallable  := True;
  for var i := 0 to cbxEnvs.Items.Count - 1 do
    if cbxEnvs.Checked[ i ] then
    begin
      bTicked       := True;
      bInstallable  := bInstallable and ( TEnvKind( cbxEnvs.Items.Objects[ i ] ) not in FUninstallOnly );
    end;
  btnInstall.Enabled := bTicked and bInstallable;
  btnUninstall.Enabled := bTicked;
end;

procedure TFormMain.SafeProcessMessages;
begin
  Enabled           := False;
  try
    Application.ProcessMessages;
  finally
    Enabled         := True;
  end;
end;

function TFormMain.FillList: string;
begin
  var NotInstallable: TArray<TNotInstallable>;
  cbxEnvs.Items.BeginUpdate;
  try
    cbxEnvs.Items.Clear;
    FUninstallOnly  := [];
    for var ek := Low( TEnvKind ) to High( TEnvKind ) do
    begin
      var IDE: TNotInstallable;
      IDE.IDEName   := EnvDatas[ ek ].IDEName;
      IDE.Reason    := WhyNotInstallable( GetRootDir( EnvDatas[ ek ] ), EnvDatas[ ek ].HostExeRelPath,
        Format( '%s\DDevExtensions%s.dll', [ ExtractFileDir( ParamStr( 0 ) ), EnvDatas[ ek ].Version ] ), IDE.PluginMissing );
      if IDE.Reason = '' then
      begin
        cbxEnvs.AddItem( IDE.IDEName, Pointer( ek ) );
        Continue;
      end;

      IDE.CanUninstall := HasExpert( EnvDatas[ ek ], 'DDevExtensions' ) or HasFilesLeft( EnvDatas[ ek ] );
      if IDE.CanUninstall then
      begin
        Include( FUninstallOnly, ek );
        cbxEnvs.AddItem( IDE.IDEName + ' - uninstall only', Pointer( ek ) );
      end;
      NotInstallable := NotInstallable + [ IDE ];
    end;
  finally
    cbxEnvs.Items.EndUpdate;
  end;
  Result            := NotInstallableText( NotInstallable );
  lblNotListed.Caption := Result;
  lblNotListed.Visible := Result <> '';
  var iBottom       := pbProgress.Top;
  if lblNotListed.Visible then
    iBottom         := lblNotListed.Top;
  cbxEnvs.Height    := iBottom - 6 - cbxEnvs.Top;
  pbProgress.Max    := cbxEnvs.Items.Count;
end;

procedure TFormMain.RefreshList;
begin
  var Ticked: set of TEnvKind := [];
  for var i := 0 to cbxEnvs.Items.Count - 1 do
    if cbxEnvs.Checked[ i ] then
      Include( Ticked, TEnvKind( cbxEnvs.Items.Objects[ i ] ) );
  FillList;
  for var i := 0 to cbxEnvs.Items.Count - 1 do
    cbxEnvs.Checked[ i ] := TEnvKind( cbxEnvs.Items.Objects[ i ] ) in Ticked;
end;

procedure TFormMain.FormCreate( Sender: TObject );
begin
  Caption           := Caption + ' ' + sPluginName;
  FAppDataDirectory := ExcludeTrailingPathDelimiter( GetHomePath ); // the roaming AppData folder; empty when Windows does not say
  var sNotListed    := FillList;
  if cbxEnvs.Items.Count = 0 then
    MessageDlg( 'There is nothing to install DDevExtensions into:' + sLineBreak + sLineBreak + sNotListed, mtInformation, [ mbOk ], 0 );
  // An IDE that can only be uninstalled from is not ticked: it would keep Install disabled
  var bFound        := False;
  for var i := 0 to cbxEnvs.Items.Count - 1 do
  begin
    var ek          := TEnvKind( cbxEnvs.Items.Objects[ i ] );
    if ( ek not in FUninstallOnly ) and HasExpert( EnvDatas[ ek ], 'DDevExtensions' ) then
    begin
      cbxEnvs.Checked[ i ] := True;
      bFound        := True;
    end;
  end;
  if not bFound then
    for var i := 0 to cbxEnvs.Items.Count - 1 do
      cbxEnvs.Checked[ i ] := TEnvKind( cbxEnvs.Items.Objects[ i ] ) not in FUninstallOnly;
end;

procedure TFormMain.InstallFile( const InstallDir, FileName: string );
var
  Source, Dest      : string;
begin
  if ExtractFileDir( FileName ) = '' then
    Source          := ExtractFilePath( ParamStr( 0 ) ) + FileName
  else
    Source          := FileName;
  if ( InstallDir = '' ) or ( InstallDir = '\' ) then
    raise EInstallError.CreateFmt( 'Invalid installation directory: "%s"', [ InstallDir ] );
  if not ForceDirectories( InstallDir ) then
    raise EInstallError.CreateFmt( 'Cannot create installation directory "%s"', [ InstallDir ] );
  Dest              := InstallDir + PathDelim + ExtractFileName( FileName );

  CopyIntoPlace( Source, Dest );
end;

procedure TFormMain.RegisterExpert( const EnvData: TEnvData; const Name, Filename: string );
var
  Reg               : TRegistry;
begin
  Reg               := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if Reg.OpenKey( '\Software\' + EnvData.Key + '\' + EnvData.ExpertsSubKey, True ) then
      Reg.WriteString( Name, Filename )
    else
      raise EInstallError.CreateFmt( 'Cannot register expert "%s"', [ Name ] );
  finally
    Reg.Free;
  end;
end;

procedure TFormMain.UninstallFile( const InstallDir, FileName: string );
var
  Dest              : string;
begin
  Dest              := InstallDir + PathDelim + ExtractFileName( FileName );
  if FileExists( Dest ) then
  begin
    SetFileAttributes( PChar( Dest ), 0 );
    if not DeleteFile( Dest ) then
      RaiseFileError( Format( 'Cannot delete file "%s"', [ Dest ] ), GetLastError, Dest );
  end;
end;

procedure TFormMain.InstallUserGuide( const InstallDir: string );
begin
  if not FileExists( ExtractFilePath( ParamStr( 0 ) ) + sUserGuideFile ) then
    Exit; // a download without the guide
  InstallFile( InstallDir, sUserGuideFile );
  // The mark is an alternate stream of the file, and the copy has it
  var Dest          := InstallDir + PathDelim + sUserGuideFile;
  if not Winapi.Windows.DeleteFile( PChar( Dest + ':Zone.Identifier' ) ) then
  begin
    var LastError   := Winapi.Windows.GetLastError;
    // No mark; or a drive that cannot hold one ( FAT, some network folders ), where the name itself is refused
    if ( LastError <> ERROR_FILE_NOT_FOUND ) and ( LastError <> ERROR_INVALID_NAME ) then
      RaiseFileError( Format( 'Cannot unblock the user guide "%s"', [ Dest ] ), LastError, Dest );
  end;
end;

procedure TFormMain.UnregisterExpert( const EnvData: TEnvData; const Name: string );
begin
  RemoveRegistryValue( '\Software\' + EnvData.Key + '\' + EnvData.ExpertsSubKey, Name );
end;

function TFormMain.HasExpert( const EnvData: TEnvData;
  const Name: string ): Boolean;
var
  Reg               : TRegistry;
begin
  Reg               := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly( '\Software\' + EnvData.Key + '\' + EnvData.ExpertsSubKey ) then
      Result        := Reg.ValueExists( Name )
    else
      Result        := False;
  finally
    Reg.Free;
  end;
end;

function TFormMain.HasFilesLeft( const EnvData: TEnvData ): Boolean;
begin
  if FAppDataDirectory = '' then
    Exit( False ); // Install and Uninstall say so, see GetInstallDir
  var InstallDir    := GetInstallDir;
  Result            := AnyFileThere( InstallDir,
    [ Format( 'DDevExtensions%s.dll', [ EnvData.Version ] ), Format( 'DDevExtensions%s.map', [ EnvData.Version ] ) ] ) or
    ( AnyFileThere( InstallDir, [ EnvData.CompInterceptorDll ] ) and not InterceptorStillNeeded( EnvData ) );
end;

{------------------------------------------------------------------------------}

procedure TFormMain.DoInstall( const EnvData: TEnvData );
var
  InstallDir        : string;
begin
  InstallDir        := GetInstallDir;
  if not ForceDirectories( InstallDir ) then
    raise EInstallError.Create( 'Cannot create installation directory "' + InstallDir + '"' );

  // Compile Progress loads the interceptor in both IDEs and fails at every IDE start without it.  First: when it cannot
  // be copied, the plug-in that was there still has the one it came with
  InstallFile( InstallDir, EnvData.CompInterceptorDll );
  InstallFile( InstallDir, Format( 'DDevExtensions%s.dll', [ EnvData.Version ] ) );
  RegisterExpert( EnvData, 'DDevExtensions', InstallDir + PathDelim + Format( 'DDevExtensions%s.dll', [ EnvData.Version ] ) );
  var sMap          := Format( 'DDevExtensions%s.map', [ EnvData.Version ] );
  try
    if MapBelongsToPlugin( ExtractFilePath( ParamStr( 0 ) ) + sMap,
      ExtractFilePath( ParamStr( 0 ) ) + Format( 'DDevExtensions%s.dll', [ EnvData.Version ] ) ) then
      InstallFile( InstallDir, sMap )
    else
      UninstallFile( InstallDir, sMap );
  except
    on E: EInstallError do
    begin
      E.Message     := 'The plug-in is installed, but an old map file is still there and the user guide was not copied.' + sLineBreak +
        E.Message;
      raise;
    end;
  end;
  // Last: a guide that is open cannot be replaced, and must not keep the plug-in from being installed
  try
    InstallUserGuide( InstallDir );
  except
    on E: EInstallError do
    begin
      E.Message     := 'The plug-in is installed, but its user guide is not.' + sLineBreak + E.Message;
      raise;
    end;
  end;
end;

procedure TFormMain.DoUninstall( const EnvData: TEnvData );
var
  InstallDir        : string;
begin
  // Unregister first and always: the registry entry is what makes the IDE load the DLL, so it must go even
  // when the folder has already gone, and a file that cannot be deleted afterwards ( locked by a running IDE )
  // then leaves a harmless stray file, not an entry pointing at a missing DLL
  UnregisterExpert( EnvData, 'DDevExtensions' );
  InstallDir        := GetInstallDir;
  if DirectoryExists( InstallDir ) then
  begin
    UninstallFile( InstallDir, Format( 'DDevExtensions%s.dll', [ EnvData.Version ] ) );
    UninstallFile( InstallDir, Format( 'DDevExtensions%s.map', [ EnvData.Version ] ) );
    // Every IDE of one bitness shares this DLL in the one folder: keep it while another IDE still uses it,
    // a V3 install in an IDE older than Delphi 13 included
    if not InterceptorStillNeeded( EnvData ) then
      UninstallFile( InstallDir, EnvData.CompInterceptorDll );
    // Both IDEs open the one guide
    var GuideNeeded := False;
    for var ek := Low( TEnvKind ) to High( TEnvKind ) do
      GuideNeeded := GuideNeeded or HasExpert( EnvDatas[ ek ], 'DDevExtensions' );
    if not GuideNeeded then
      try
        UninstallFile( InstallDir, sUserGuideFile );
      except
        on E: EInstallError do
        begin
          E.Message := 'The plug-in is removed, but its user guide is not.' + sLineBreak + E.Message;
          raise;
        end;
      end;

    RemoveDir( InstallDir ); // try to delete the directory
  end;
end;

function TFormMain.InterceptorStillNeeded( const EnvData: TEnvData ): Boolean;
begin
  Result            := False;
  for var ek := Low( TEnvKind ) to High( TEnvKind ) do
    if SameText( EnvDatas[ ek ].CompInterceptorDll, EnvData.CompInterceptorDll ) and
      not ( SameText( EnvDatas[ ek ].Key, EnvData.Key ) and SameText( EnvDatas[ ek ].ExpertsSubKey, EnvData.ExpertsSubKey ) ) and
      HasExpert( EnvDatas[ ek ], 'DDevExtensions' ) then
      Exit( True );
  for var Older in OlderEnvDatas do
    if SameText( Older.CompInterceptorDll, EnvData.CompInterceptorDll ) and HasExpert( Older, 'DDevExtensions' ) then
      Exit( True );
end;

procedure TFormMain.FormCanResize( Sender: TObject; var NewWidth, NewHeight: Integer;
  var Resize: Boolean );
begin
  if Showing then
    Resize          := False;
end;

end.

