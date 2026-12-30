{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for the plug-in's version: what <c>AppConsts</c> shows, and that the number in <c>version.inc</c> is the one
/// both projects write into their files.
/// </summary>
unit TestPluginVersionDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One version number, the same everywhere it is written or shown.</summary>
  [ TestFixture ]
  TTestPluginVersion = class
  public
    /// <summary>Proves the version shown is all four numbers of the running file and then the stage.  It used to be a
    /// constant, so every build said 4.0.0.0.</summary>
    [ Test ]
    procedure Shown_IsTheRunningFilesOwnVersion;
    /// <summary>Proves every configuration of a project carries the number of <c>version.inc</c>: one left behind would
    /// put the old number into that build.</summary>
    /// <param name="AProject">The project, from the repository's folder.</param>
    [ Test ]
    [ NamedTestCase( 'Plug-in', 'D_D130\DDevExtensions.dproj' ) ]
    [ NamedTestCase( 'Installer', 'Installer\DDevExtensionsReg.dproj' ) ]
    procedure Project_CarriesTheNumberOfVersionInc( const AProject: string );
    /// <summary>Proves a project's Debug build marks its file as one and its Release build does not: both write the same
    /// file, and a marked one must not be published.</summary>
    /// <param name="AProject">The project, below the repository.</param>
    [ Test ]
    [ NamedTestCase( 'Plug-in', 'D_D130\DDevExtensions.dproj' ) ]
    [ NamedTestCase( 'Installer', 'Installer\DDevExtensionsReg.dproj' ) ]
    [ NamedTestCase( 'Interceptor', 'CompileInterceptor\Source\CompileInterceptorW.dproj' ) ]
    procedure Project_MarksOnlyItsDebugBuild( const AProject: string );
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, System.RegularExpressions, AppConsts;

procedure TTestPluginVersion.Shown_IsTheRunningFilesOwnVersion;
begin
  var iHandle: DWORD;
  var iSize         := GetFileVersionInfoSize( PChar( ParamStr( 0 ) ), iHandle );
  Assert.IsTrue( iSize <> 0, 'no version resource' );
  var rData: TBytes;
  SetLength( rData, iSize );
  Assert.IsTrue( GetFileVersionInfo( PChar( ParamStr( 0 ) ), 0, iSize, rData ) );
  var pValue: Pointer;
  var iLength: UINT;
  Assert.IsTrue( VerQueryValue( rData, '\', pValue, iLength ) );
  var pFixed        := PVSFixedFileInfo( pValue );
  Assert.AreEqual( Format( '%d.%d.%d.%d %s', [ pFixed.dwFileVersionMS shr 16, pFixed.dwFileVersionMS and $FFFF,
    pFixed.dwFileVersionLS shr 16, pFixed.dwFileVersionLS and $FFFF, VersionStage ] ).TrimRight, sPluginVersion );
  Assert.AreEqual( 'DDevExtensions ' + sPluginVersion, sPluginName );
end;

procedure TTestPluginVersion.Project_CarriesTheNumberOfVersionInc( const AProject: string );
const
  cFields: array[ 0..2 ] of string = ( 'MajorVer', 'MinorVer', 'Release' );
begin
  var sText         := TFile.ReadAllText( TPath.GetFullPath( TPath.Combine( ExtractFilePath( ParamStr( 0 ) ),
    '..\' + AProject ) ) );
  var rNumber       := string( VersionNumber ).Split( [ '.' ] );
  Assert.AreEqual<Integer>( 3, Length( rNumber ), 'major.feature.fix' );

  var rKeys         := TRegEx.Matches( sText, '(?:FileVersion|ProductVersion)=(\d+\.\d+\.\d+)\.\d+' );
  Assert.IsTrue( rKeys.Count > 0, 'no FileVersion' );
  for var rKey in rKeys do
    Assert.AreEqual( VersionNumber, rKey.Groups[ 1 ].Value, rKey.Value );

  for var i := 0 to 2 do
  begin
    var rValues     := TRegEx.Matches( sText, '<VerInfo_' + cFields[ i ] + '>(\d+)<' );
    Assert.IsTrue( rValues.Count > 0, 'no ' + cFields[ i ] );
    for var rValue in rValues do
      Assert.AreEqual( rNumber[ i ], rValue.Groups[ 1 ].Value, rValue.Value );
  end;
end;

procedure TTestPluginVersion.Project_MarksOnlyItsDebugBuild( const AProject: string );
begin
  var sText         := TFile.ReadAllText( TPath.GetFullPath( TPath.Combine( ExtractFilePath( ParamStr( 0 ) ), '..\' + AProject ) ) );
  Assert.IsTrue( TRegEx.IsMatch( sText, '<BuildConfiguration Include="Debug">\s*<Key>Cfg_2</Key>' ), 'Cfg_2 is not Debug' );
  var rGroup        := TRegEx.Match( sText, '<PropertyGroup Condition="''\$\(Cfg_2\)''!=''''">.*?</PropertyGroup>', [ roSingleLine ] );
  Assert.IsTrue( rGroup.Success, 'no Debug settings' );
  Assert.IsTrue( rGroup.Value.Contains( '<VerInfo_Debug>true</VerInfo_Debug>' ), 'the Debug build is not marked' );
  Assert.AreEqual<Integer>( 1, TRegEx.Matches( sText, '<VerInfo_Debug>' ).Count, 'another configuration sets it too' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestPluginVersion );

end.
