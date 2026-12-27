{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit UserGuide;

/// <summary>
/// Opens the user guide, the help file the installer puts beside the plug-in, in Windows' own help viewer.
/// </summary>

interface

/// <summary>The user guide that belongs to a plug-in file: the help file in the same folder.</summary>
/// <param name="APluginFile">The plug-in DLL, with its path.</param>
/// <returns>The help file with its path; it need not exist.</returns>
function UserGuideOf( const APluginFile: string ): string;

/// <summary>What the help viewer is started with to show one page of a guide.</summary>
/// <param name="AGuide">The help file, with its path.</param>
/// <param name="ATopic">The page in it.</param>
/// <returns>The viewer's parameters.</returns>
function GuideParameters( const AGuide, ATopic: string ): string;

/// <summary>Opens the user guide of the running plug-in.  When it is not there, or Windows cannot open it, a message says
/// so and what to do.</summary>
/// <param name="ATopic">The page to open it at ( <see cref="UserGuideTopics.GuideTopicOf"/> ).</param>
/// <remarks>The viewer is a program of its own, not hosted in the IDE: a fault in it, or a guide left open, cannot hold
/// the IDE up.</remarks>
procedure ShowUserGuide( const ATopic: string );

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, System.SysUtils, Vcl.Dialogs, AppConsts;

function UserGuideOf( const APluginFile: string ): string;
begin
  Result            := ExtractFilePath( APluginFile ) + sUserGuideFile;
end;

function GuideParameters( const AGuide, ATopic: string ): string;
begin
  Result            := '"' + AGuide + '::/' + ATopic + '"';
end;

procedure ShowUserGuide( const ATopic: string );
begin
  var sGuide        := UserGuideOf( GetModuleName( HInstance ) );
  if not FileExists( sGuide ) then
  begin
    ShowMessage( Format( 'The user guide is not installed: %s was not found.' + sLineBreak + sLineBreak +
        'Run DDevExtensionsReg.exe from the extracted DDevExtensions download again to install it.', [ sGuide ] ) );
    Exit;
  end;
  // The documented result: above 32 it was started, else it is the error
  var nResult       := ShellExecute( 0, 'open', PChar( GetEnvironmentVariable( 'WINDIR' ) + '\hh.exe' ),
    PChar( GuideParameters( sGuide, ATopic ) ), nil, SW_SHOWNORMAL );
  if nResult <= 32 then
    ShowMessage( Format( 'Windows could not open the user guide ( error %d ): %s', [ nResult, sGuide ] ) );
end;

end.
