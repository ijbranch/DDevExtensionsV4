{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>DUnitX tests for the installer's <c>InstallSteps</c>: a step that fails is reported and does no harm.</summary>
unit TestInstallStepsDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Copies files in a folder of its own, and removes values from a registry key of its own.</summary>
  [ TestFixture ]
  TTestInstallSteps = class
  private
    /// <summary>The folder.</summary>
    FFolder: string;
    /// <summary>The file to install.</summary>
    FSource: string;
    /// <summary>The installed file.</summary>
    FDest: string;
    /// <summary>The registry key, without its leading backslash.</summary>
    FKey: string;
    /// <summary>Lets everybody do everything with the key, or everything but write.</summary>
    /// <param name="AWritable">False to refuse writing.</param>
    procedure ProtectKey( AWritable: Boolean );
  public
    /// <summary>Makes the folder with both files, and the key with one value.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Removes the folder and the key.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the new file replaces the old one, a read-only one too, and nothing else is left in the folder.</summary>
    [ Test ]
    procedure Copy_ReplacesTheFile;
    /// <summary>Proves a file is copied where there was none.</summary>
    [ Test ]
    procedure Copy_MakesANewFile;
    /// <summary>Proves a copy that fails part way leaves the plug-in that was there: overwriting it in place left a broken
    /// DLL registered.</summary>
    [ Test ]
    procedure Copy_FailingPartWay_KeepsTheOldFile;
    /// <summary>Proves "access denied" gets advice that names both of its causes: a running IDE, and a file this user may
    /// not change.  It named only the first, which cannot help with the second.</summary>
    [ Test ]
    procedure AccessDenied_AdviceNamesBothCauses;
    /// <summary>Proves a target another program has open is reported as in use, which is what makes the installer advise
    /// closing the IDE.</summary>
    [ Test ]
    procedure Copy_TargetInUse_SaysSo;
    /// <summary>Proves the value goes, and that a missing value or key is no error.</summary>
    [ Test ]
    procedure Remove_TakesTheValueAway;
    /// <summary>Proves a refusal is raised: the uninstaller said "successful" and deleted the DLL while the IDE's entry for
    /// it stayed.</summary>
    [ Test ]
    procedure Remove_Refused_Raises;
    /// <summary>Proves one file left of several is seen: an uninstall that a running IDE broke off was no longer offered
    /// after a restart of the installer.</summary>
    [ Test ]
    procedure FilesLeft_OneOfThem_IsSeen;
    /// <summary>Proves other files in the folder, and a folder that is not there, count for nothing.</summary>
    [ Test ]
    procedure FilesLeft_NoneOfThem;
    /// <summary>Proves the map of a build is taken when a tool changed the DLL some seconds after the link.</summary>
    [ Test ]
    procedure Map_OfTheSameBuild_Belongs;
    /// <summary>Proves the map of an earlier or a later build is not taken: it names the wrong routines.</summary>
    [ Test ]
    procedure Map_OfAnotherBuild_DoesNot;
    /// <summary>Proves a missing map, and a map without its DLL, do not belong.</summary>
    [ Test ]
    procedure Map_OneFileMissing_DoesNot;
    /// <summary>Proves each reason is found, and that only a plug-in missing beside the installer counts as that.</summary>
    [ Test ]
    procedure WhyNot_NamesWhatIsMissing;
    /// <summary>Proves an IDE offered for uninstalling only shows its reason too, with the advice to extract the zip: with
    /// an older version installed, an installer started from inside the zip showed neither, and Install was greyed out
    /// without a word.</summary>
    [ Test ]
    procedure Text_UninstallOnlyFromInsideAZip_SaysWhatToDo;
    /// <summary>Proves the advice about the zip comes once for two IDEs, and not when no plug-in is missing.</summary>
    [ Test ]
    procedure Text_AdviceOnlyForAMissingPlugin_AndOnce;
    /// <summary>Proves that the message after an installation says to start Delphi and where the tools are.</summary>
    [ Test ]
    procedure Installed_SaysWhereTheToolsAre;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.DateUtils, System.Win.Registry,
  InstallSteps;

const
  VALUE_NAME        = 'DDevExtensions';

/// <summary>Makes a security descriptor from its text form.</summary>
/// <param name="AText">The text.</param>
/// <param name="ARevision">1.</param>
/// <param name="ADescriptor">Receives it; freed with <c>LocalFree</c>.</param>
/// <param name="ASize">Its size, or nil.</param>
/// <returns>False when the text is wrong.</returns>
function ConvertStringSecurityDescriptorToSecurityDescriptor( AText: PChar; ARevision: DWORD;
  out ADescriptor: PSecurityDescriptor; ASize: PDWORD ): BOOL; stdcall; external 'advapi32.dll' name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';

procedure TTestInstallSteps.ProtectKey( AWritable: Boolean );
begin
  var sRule         := 'D:(D;;KW;;;WD)(A;;KA;;;WD)';
  if AWritable then
    sRule           := 'D:(A;;KA;;;WD)';
  var pDescriptor   : PSecurityDescriptor;
  Assert.IsTrue( ConvertStringSecurityDescriptorToSecurityDescriptor( PChar( sRule ), 1, pDescriptor, nil ) );
  try
    var hOpened     : HKEY;
    Assert.AreEqual( ERROR_SUCCESS, RegOpenKeyEx( HKEY_CURRENT_USER, PChar( FKey ), 0, WRITE_DAC, hOpened ) );
    try
      Assert.AreEqual( ERROR_SUCCESS, RegSetKeySecurity( hOpened, DACL_SECURITY_INFORMATION, pDescriptor ) );
    finally
      RegCloseKey( hOpened );
    end;
  finally
    LocalFree( HLOCAL( pDescriptor ) );
  end;
end;

procedure TTestInstallSteps.Setup;
begin
  var sName         := 'DDevExtInstallSteps-' + TGUID.NewGuid.ToString.Trim( [ '{', '}' ] );
  FFolder           := TPath.Combine( TPath.GetTempPath, sName );
  TDirectory.CreateDirectory( FFolder );
  FSource           := TPath.Combine( FFolder, 'New.dll' );
  FDest             := TPath.Combine( FFolder, 'Installed.dll' );
  TFile.WriteAllText( FSource, 'new' );
  TFile.WriteAllText( FDest, 'old' );
  FKey              := 'Software\' + sName;
  var oRegistry     := TRegistry.Create;
  try
    Assert.IsTrue( oRegistry.OpenKey( '\' + FKey, True ) );
    oRegistry.WriteString( VALUE_NAME, FDest );
  finally
    oRegistry.Free;
  end;
end;

procedure TTestInstallSteps.TearDown;
begin
  var oRegistry     := TRegistry.Create;
  try
    oRegistry.DeleteKey( '\' + FKey );
  finally
    oRegistry.Free;
  end;
  TDirectory.Delete( FFolder, True );
  FFolder           := '';
  FSource           := '';
  FDest             := '';
  FKey              := '';
end;

procedure TTestInstallSteps.Copy_ReplacesTheFile;
begin
  Assert.IsTrue( SetFileAttributes( PChar( FDest ), FILE_ATTRIBUTE_READONLY ) );
  CopyIntoPlace( FSource, FDest );
  Assert.AreEqual( 'new', TFile.ReadAllText( FDest ) );
  Assert.AreEqual( 2, Integer( Length( TDirectory.GetFiles( FFolder ) ) ), 'no temporary file stays' );
end;

procedure TTestInstallSteps.Copy_MakesANewFile;
begin
  TFile.Delete( FDest );
  CopyIntoPlace( FSource, FDest );
  Assert.AreEqual( 'new', TFile.ReadAllText( FDest ) );
end;

procedure TTestInstallSteps.Copy_FailingPartWay_KeepsTheOldFile;
const
  SIZE              = 8 * 1024 * 1024;
begin
  var aBytes        : TBytes;
  SetLength( aBytes, SIZE );
  TFile.WriteAllBytes( FSource, aBytes );
  // A locked range near the end: the copy starts, and fails there
  var oLock         := TFileStream.Create( FSource, fmOpenReadWrite or fmShareDenyNone );
  try
    Assert.IsTrue( LockFile( oLock.Handle, SIZE - 4096, 0, 4096, 0 ) );
    try
      Assert.WillRaiseDescendant(
        procedure
        begin
          CopyIntoPlace( FSource, FDest );
        end, EInstallError );
    finally
      UnlockFile( oLock.Handle, SIZE - 4096, 0, 4096, 0 );
    end;
  finally
    oLock.Free;
  end;
  Assert.IsTrue( FileExists( FDest ), 'the old file is still there' );
  Assert.AreEqual( 'old', TFile.ReadAllText( FDest ) );
  Assert.AreEqual( 2, Integer( Length( TDirectory.GetFiles( FFolder ) ) ), 'no temporary file stays' );
end;

procedure TTestInstallSteps.AccessDenied_AdviceNamesBothCauses;
begin
  Assert.WillRaise(
    procedure
    begin
      RaiseFileError( 'Cannot delete it', ERROR_ACCESS_DENIED, FDest );
    end, EFileInUse );
  Assert.Contains( FileInUseAdvice, 'Close every running Delphi IDE' );
  Assert.Contains( FileInUseAdvice, 'Windows does not allow the file to be changed' );
end;

procedure TTestInstallSteps.Copy_TargetInUse_SaysSo;
begin
  // Open for reading only, as a loaded DLL is: it can be read, not replaced
  var oOpen         := TFileStream.Create( FDest, fmOpenRead or fmShareDenyWrite );
  try
    Assert.WillRaise(
      procedure
      begin
        CopyIntoPlace( FSource, FDest );
      end, EFileInUse );
  finally
    oOpen.Free;
  end;
  Assert.AreEqual( 'old', TFile.ReadAllText( FDest ) );
end;

procedure TTestInstallSteps.Remove_TakesTheValueAway;
begin
  RemoveRegistryValue( '\' + FKey, VALUE_NAME );
  var oRegistry     := TRegistry.Create;
  try
    Assert.IsTrue( oRegistry.OpenKeyReadOnly( '\' + FKey ) );
    Assert.IsFalse( oRegistry.ValueExists( VALUE_NAME ) );
  finally
    oRegistry.Free;
  end;
  RemoveRegistryValue( '\' + FKey, VALUE_NAME );
  RemoveRegistryValue( '\' + FKey + '\None', VALUE_NAME );
end;

procedure TTestInstallSteps.Remove_Refused_Raises;
begin
  ProtectKey( False );
  try
    Assert.WillRaise(
      procedure
      begin
        RemoveRegistryValue( '\' + FKey, VALUE_NAME );
      end, EInstallError );
  finally
    ProtectKey( True );
  end;
end;

procedure TTestInstallSteps.FilesLeft_OneOfThem_IsSeen;
begin
  Assert.IsTrue( AnyFileThere( FFolder, [ 'None.dll', 'Installed.dll' ] ) );
end;

procedure TTestInstallSteps.FilesLeft_NoneOfThem;
begin
  Assert.IsFalse( AnyFileThere( FFolder, [ 'None.dll', 'None.map' ] ) );
  Assert.IsFalse( AnyFileThere( TPath.Combine( FFolder, 'None' ), [ 'Installed.dll' ] ) );
end;

procedure TTestInstallSteps.Map_OfTheSameBuild_Belongs;
begin
  var dtBuilt       := EncodeDateTime( 2026, 12, 24, 19, 16, 9, 0 );
  TFile.SetLastWriteTime( FSource, dtBuilt );
  TFile.SetLastWriteTime( FDest, IncSecond( dtBuilt, 6 ) );
  Assert.IsTrue( MapBelongsToPlugin( FSource, FDest ) );
end;

procedure TTestInstallSteps.Map_OfAnotherBuild_DoesNot;
begin
  var dtBuilt       := EncodeDateTime( 2026, 12, 24, 19, 16, 9, 0 );
  TFile.SetLastWriteTime( FDest, dtBuilt );
  TFile.SetLastWriteTime( FSource, IncDay( dtBuilt, -9 ) );
  Assert.IsFalse( MapBelongsToPlugin( FSource, FDest ), 'an older one' );
  TFile.SetLastWriteTime( FSource, IncHour( dtBuilt, 1 ) );
  Assert.IsFalse( MapBelongsToPlugin( FSource, FDest ), 'a newer one' );
end;

procedure TTestInstallSteps.Map_OneFileMissing_DoesNot;
begin
  Assert.IsFalse( MapBelongsToPlugin( TPath.Combine( FFolder, 'None.map' ), FDest ), 'no map' );
  Assert.IsFalse( MapBelongsToPlugin( FSource, TPath.Combine( FFolder, 'None.dll' ) ), 'no DLL' );
end;

procedure TTestInstallSteps.WhyNot_NamesWhatIsMissing;
begin
  var bMissing      := True;
  Assert.AreEqual( 'not installed for this user or this PC', WhyNotInstallable( '', 'Installed.dll', FSource, bMissing ) );
  Assert.IsFalse( bMissing, 'no IDE' );
  bMissing          := True;
  Assert.AreEqual( 'no ' + FFolder + '\None.exe', WhyNotInstallable( FFolder, 'None.exe', FSource, bMissing ) );
  Assert.IsFalse( bMissing, 'no IDE program' );
  Assert.AreEqual( 'no None.dll beside the installer',
    WhyNotInstallable( FFolder, 'Installed.dll', TPath.Combine( FFolder, 'None.dll' ), bMissing ) );
  Assert.IsTrue( bMissing, 'no plug-in' );
  Assert.AreEqual( '', WhyNotInstallable( FFolder, 'Installed.dll', FSource, bMissing ) );
  Assert.IsFalse( bMissing, 'nothing missing' );
end;

procedure TTestInstallSteps.Text_UninstallOnlyFromInsideAZip_SaysWhatToDo;
begin
  var IDE           : TNotInstallable;
  IDE.IDEName       := 'Delphi';
  IDE.Reason        := 'no X.dll beside the installer';
  IDE.PluginMissing := True;
  IDE.CanUninstall  := True;
  var sText         := NotInstallableText( [ IDE ] );
  Assert.Contains( sText, 'Delphi - uninstall only: no X.dll beside the installer' );
  Assert.Contains( sText, 'Extract the whole zip into a folder, then run the installer from there' );
end;

procedure TTestInstallSteps.Text_AdviceOnlyForAMissingPlugin_AndOnce;
begin
  var IDE           : TNotInstallable;
  IDE.IDEName       := 'Delphi';
  IDE.Reason        := 'gone';
  IDE.PluginMissing := False;
  IDE.CanUninstall  := False;
  Assert.AreEqual( '', NotInstallableText( nil ) );
  Assert.AreEqual( 'Delphi - not listed: gone', NotInstallableText( [ IDE ] ) );
  IDE.PluginMissing := True;
  Assert.AreEqual( 4, Integer( Length( NotInstallableText( [ IDE, IDE ] ).Split( [ 'Delphi', 'Extract' ] ) ) ),
    'two lines and one advice' );
end;

procedure TTestInstallSteps.Installed_SaysWhereTheToolsAre;
begin
  Assert.Contains( InstalledText, 'Start Delphi' );
  Assert.Contains( InstalledText, 'Tools > DDevExtensions' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestInstallSteps );

end.
