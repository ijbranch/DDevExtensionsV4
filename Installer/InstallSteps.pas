{******************************************************************************}
{*                                                                            *}
{* DDevExtensions Installer                                                   *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit InstallSteps;

/// <summary>The installer's steps on files and the registry, free of its form so the test suite can link them.</summary>

interface

uses
  System.SysUtils;

type
  /// <summary>An installation or removal step that did not complete, for a reason outside this program.</summary>
  EInstallError = class( Exception );

  /// <summary>A file in the install folder is held by another process: a running IDE that has loaded it.</summary>
  EFileInUse = class( EInstallError );

  /// <summary>An IDE the installer cannot install in from where it runs.</summary>
  TNotInstallable = record
    /// <summary>The IDE's name in the list.</summary>
    IDEName: string;
    /// <summary>Why, as <see cref="WhyNotInstallable"/> says it.</summary>
    Reason: string;
    /// <summary>The IDE is there, but the plug-in is not beside the installer.</summary>
    PluginMissing: Boolean;
    /// <summary>It is listed for uninstalling: DDevExtensions, or a part of it, is installed.</summary>
    CanUninstall: Boolean;
  end;

/// <summary>Raises for a file that could not be replaced or deleted.</summary>
/// <param name="AWhat">What failed.</param>
/// <param name="AErrorCode">The Windows error.</param>
/// <param name="ATarget">The file in the install folder.</param>
/// <exception cref="EFileInUse">Raised when another process holds the file.  Windows reports a DLL that is loaded as
/// "access denied", so that counts too when the file is there, though a file this user may not change gives the same
/// error ( <see cref="FileInUseAdvice"/> names both ); a read-only attribute has been cleared before.</exception>
/// <exception cref="EInstallError">Raised for every other error.</exception>
procedure RaiseFileError( const AWhat: string; AErrorCode: Cardinal; const ATarget: string );

/// <summary>Copies a file over another one, or to a new name.  The copy is made beside the target and put in place in one
/// step, so a copy that fails part way ( a full disk, say ) leaves the file that was there.</summary>
/// <param name="ASource">The file to copy.</param>
/// <param name="ADest">The file to replace; its attributes are cleared.</param>
/// <exception cref="EFileInUse">Another process, such as a running IDE, has one of the files open.</exception>
/// <exception cref="EInstallError">The copy fails for another reason.</exception>
procedure CopyIntoPlace( const ASource, ADest: string );

/// <summary>Removes a value from a key of the current user's registry.  A key or value that is not there is no error.</summary>
/// <param name="AKey">The key, with its leading backslash.</param>
/// <param name="AName">The value's name.</param>
/// <exception cref="EInstallError">Windows refused to open the key or to delete the value.</exception>
procedure RemoveRegistryValue( const AKey, AName: string );

/// <summary>Whether a removal that broke off left files behind.</summary>
/// <param name="AFolder">The install folder.</param>
/// <param name="ANames">The names of the files that should have gone.</param>
/// <returns>True when one of them is there.</returns>
function AnyFileThere( const AFolder: string; const ANames: array of string ): Boolean;

/// <summary>Whether a map file comes from the same build as its plug-in; the map of another build names the wrong
/// routines.  Neither file names the build, so the times tell: one link writes both, seconds apart.</summary>
/// <param name="AMap">The map file.</param>
/// <param name="APlugin">The plug-in DLL.</param>
/// <returns>False too when one of them is not there.</returns>
function MapBelongsToPlugin( const AMap, APlugin: string ): Boolean;

/// <summary>Why DDevExtensions cannot be installed in an IDE from here.</summary>
/// <param name="ARootDir">The IDE's folder without a trailing backslash; empty when it is not registered.</param>
/// <param name="AHostExe">The IDE's program, relative to that folder.</param>
/// <param name="APlugin">The plug-in beside the installer, with its path.</param>
/// <param name="APluginMissing">True when only the plug-in is missing.</param>
/// <returns>The reason, or empty when it can be installed.</returns>
function WhyNotInstallable( const ARootDir, AHostExe, APlugin: string; out APluginMissing: Boolean ): string;

/// <summary>What the installer shows about the IDEs it cannot install in.</summary>
/// <param name="AIDEs">Those IDEs.</param>
/// <returns>A line for each, after what to do when a plug-in is missing: Windows starts the installer from inside a zip
/// without the other files.  Empty when there are none.</returns>
function NotInstallableText( const AIDEs: TArray<TNotInstallable> ): string;

/// <summary>What the installer says when everything ticked was installed.</summary>
/// <returns>The text, with what to do next.</returns>
function InstalledText: string;

/// <summary>What the installer advises when a file could not be replaced or deleted ( <see cref="EFileInUse"/> ).</summary>
/// <returns>The advice.  It names both causes: Windows gives the same error for a loaded DLL and for a file this user may
/// not change.</returns>
function FileInUseAdvice: string;

implementation

uses
  Winapi.Windows, System.DateUtils, System.IOUtils, System.Win.Registry, AtomicFileReplace;

const
  /// <summary>The most minutes between a plug-in and its map: a tool may still work on the DLL after the link.</summary>
  cMapMinutes       = 5;

function WhyNotInstallable( const ARootDir, AHostExe, APlugin: string; out APluginMissing: Boolean ): string;
begin
  APluginMissing    := False;
  Result            := '';
  if ARootDir = '' then
    Result          := 'not installed for this user or this PC'
  else if not FileExists( ARootDir + '\' + AHostExe ) then
    Result          := 'no ' + ARootDir + '\' + AHostExe
  else if not FileExists( APlugin ) then
  begin
    APluginMissing  := True;
    Result          := Format( 'no %s beside the installer', [ ExtractFileName( APlugin ) ] );
  end;
end;

function NotInstallableText( const AIDEs: TArray<TNotInstallable> ): string;
begin
  var sAdvice       := '';
  var sLines        := '';
  for var IDE in AIDEs do
  begin
    if IDE.PluginMissing then
      sAdvice       := 'Extract the whole zip into a folder, then run the installer from there: not every file is beside it.' + sLineBreak;
    if sLines <> '' then
      sLines        := sLines + sLineBreak;
    if IDE.CanUninstall then
      sLines        := sLines + IDE.IDEName + ' - uninstall only: ' + IDE.Reason
    else
      sLines        := sLines + IDE.IDEName + ' - not listed: ' + IDE.Reason;
  end;
  Result            := sAdvice + sLines;
end;

function InstalledText: string;
begin
  Result            := 'Installation was successful.' + sLineBreak + sLineBreak +
    'Start Delphi, or close and reopen it if it is running.  The tools are in the menu Tools > DDevExtensions, their options in ' +
    'Tools > Options > Third Party > DDevExtensions.';
end;

function FileInUseAdvice: string;
begin
  Result            := 'Close every running Delphi IDE, and the user guide if it is open, and try again.  If none is open, Windows ' +
    'does not allow the file to be changed: check its permissions, and whether a security program protects it.';
end;

procedure RaiseFileError( const AWhat: string; AErrorCode: Cardinal; const ATarget: string );
begin
  var Text          := AWhat + sLineBreak + SysErrorMessage( AErrorCode );
  if ( AErrorCode = ERROR_SHARING_VIOLATION ) or ( ( AErrorCode = ERROR_ACCESS_DENIED ) and FileExists( ATarget ) ) then
    raise EFileInUse.Create( Text );
  raise EInstallError.Create( Text );
end;

procedure CopyIntoPlace( const ASource, ADest: string );
begin
  var sWhat         := Format( 'Cannot copy file "%s" to "%s"', [ ASource, ADest ] );
  var sTemp         := TempFileNameFor( ADest );
  if not CopyFile( PChar( ASource ), PChar( sTemp ), True ) then
  begin
    var iError      := Winapi.Windows.GetLastError;
    System.SysUtils.DeleteFile( sTemp );
    RaiseFileError( sWhat, iError, sTemp );
  end;
  SetFileAttributes( PChar( ADest ), 0 ); // a read-only file cannot be replaced
  try
    ReplaceFileAtomically( sTemp, ADest );
  except
    on E: EInOutError do
      RaiseFileError( sWhat, Cardinal( E.ErrorCode ), ADest );
  end;
end;

procedure RemoveRegistryValue( const AKey, AName: string );

  /// <summary>Raises for what Windows refused.</summary>
  /// <param name="AErrorCode">The Windows error.</param>
  /// <exception cref="EInstallError">Always.</exception>
  procedure Refused( AErrorCode: Integer );
  begin
    raise EInstallError.CreateFmt( 'Cannot remove "%s" from the registry key HKEY_CURRENT_USER%s' + sLineBreak + '%s',
      [ AName, AKey, SysErrorMessage( Cardinal( AErrorCode ) ) ] );
  end;

begin
  var Reg           := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if not Reg.OpenKey( AKey, False ) then
    begin
      if Reg.LastError <> ERROR_FILE_NOT_FOUND then
        Refused( Reg.LastError );
    end
    else if Reg.ValueExists( AName ) and not Reg.DeleteValue( AName ) then
      Refused( Reg.LastError );
  finally
    Reg.Free;
  end;
end;

function AnyFileThere( const AFolder: string; const ANames: array of string ): Boolean;
begin
  for var sName in ANames do
    if FileExists( TPath.Combine( AFolder, sName ) ) then
      Exit( True );
  Result            := False;
end;

function MapBelongsToPlugin( const AMap, APlugin: string ): Boolean;
begin
  var dtMap, dtPlugin: TDateTime;
  Result            := FileAge( AMap, dtMap ) and FileAge( APlugin, dtPlugin ) and
    ( SecondsBetween( dtMap, dtPlugin ) <= cMapMinutes * SecsPerMin );
end;

end.
