{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IdeFolders;

/// <summary>
/// The folders the IDE keeps for this user and this machine ( <c>$(BDSPROJECTSDIR)</c>, <c>$(BDSUSERDIR)</c>,
/// <c>$(BDSCOMMONDIR)</c>, ... ) as the IDE itself has them.  They are never worked out from the installation or the
/// Documents folder: the user can move either, and a wrong folder makes a live library path look missing.
/// </summary>

interface

/// <summary>The file in which the IDE publishes its variables to MSBuild.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key ( <c>Software\Embarcadero\BDS\37.0</c> ); the folder under
/// <c>%APPDATA%</c> has the same name without <c>Software</c>.</param>
/// <returns>The full path of <c>environment.proj</c>; the file need not exist.</returns>
function EnvironmentProjectFile( const ABaseRegistryKey: string ): string;

/// <summary>Gives the folder an IDE variable stands for: the IDE's own process environment first, then
/// <c>environment.proj</c>.</summary>
/// <param name="AEnvironmentProject">The file <see cref="EnvironmentProjectFile"/> names.</param>
/// <param name="AName">The variable's name, case ignored.</param>
/// <param name="AFolder">Receives the folder; empty when it is not known.</param>
/// <returns>False when neither has a value, or the file cannot be read: leave <c>$(NAME)</c> as it is.</returns>
function TryGetIdeFolder( const AEnvironmentProject, AName: string; out AFolder: string ): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.NetEncoding, System.RegularExpressions;

function EnvironmentProjectFile( const ABaseRegistryKey: string ): string;
const
  cSoftware         = 'Software\';
begin
  var sKey          := ABaseRegistryKey.TrimLeft( [ '\' ] );
  if sKey.StartsWith( cSoftware, True ) then
    sKey            := sKey.Substring( Length( cSoftware ) );
  Result            := GetEnvironmentVariable( 'APPDATA' ) + '\' + sKey + '\environment.proj';
end;

function TryGetIdeFolder( const AEnvironmentProject, AName: string; out AFolder: string ): Boolean;
begin
  AFolder           := GetEnvironmentVariable( AName );
  if AFolder <> '' then
    Exit( True );
  if not FileExists( AEnvironmentProject ) then
    Exit( False );

  var sText         : string;
  try
    sText           := TFile.ReadAllText( AEnvironmentProject, TEncoding.UTF8 );
  except
    // The IDE writes this file: one that cannot be read now leaves the folder unknown
    on EInOutError do
      Exit( False );
    on EStreamError do
      Exit( False );
    on EEncodingError do
      Exit( False );
  end;
  // Read as text, not through the XML document classes: those need COM, which a calling thread may not have
  var oMatch        := TRegEx.Match( sText, '<' + TRegEx.Escape( AName ) + '(?:\s[^>]*)?>([^<]+)</', [ roIgnoreCase ] );
  if oMatch.Success then
    AFolder         := Trim( TNetEncoding.HTML.Decode( oMatch.Groups[ 1 ].Value ) );
  Result            := AFolder <> '';
end;

end.
