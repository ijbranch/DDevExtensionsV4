{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ProjectSources;

/// <summary>
/// What the code-analysis scans ( Dead Code, Unreachable Code, Unused Unit, Empty Event Handler, TODO/FIXME,
/// DFM/PAS ) share on the IDE side: a snapshot of a project's Pascal files, reading one of them without ending the
/// scan when it cannot be read, and the test that tells a scan to stop.
/// </summary>
/// <remarks>
/// Where a unit's text comes from ( its editor buffer or the disk, never by opening the module ) is decided by
/// <c>IdeUnitSource</c>.
/// </remarks>

interface

uses
  System.SysUtils, System.Classes, ToolsAPI, ScannedLines;

type
  /// <summary>Progress callback of a project scan; set Cancel to stop the scan after the current file.</summary>
  /// <param name="Step">Text describing the current step, such as "Scanning: Foo.pas".</param>
  /// <param name="Cancel">Set to True to stop the scan.</param>
  TSourceScanProgressEvent = procedure( const Step: string; var Cancel: Boolean ) of object;

/// <summary>
/// Returns the full paths of the project's modules whose extension is in Extensions, taken once
/// up front so a scan that pumps messages never indexes a module list that has since changed.
/// </summary>
/// <param name="Project">The project; nil gives an empty result.</param>
/// <param name="Extensions">Accepted extensions with the dot, such as [ '.pas' ].</param>
/// <returns>The matching file names in project order; modules with no file name are skipped.</returns>
function GetProjectSourceFiles( const Project: IOTAProject; const Extensions: array of string ): TArray<string>;

/// <summary>The project's own source, beside its project file: the <c>.dpr</c> of a program or library, the <c>.dpk</c> of
/// a package.</summary>
/// <param name="Project">The project.</param>
/// <returns>Its full path, or '' when there is none on disk.</returns>
function ProjectMainSource( const Project: IOTAProject ): string;

/// <summary>The files of a project that hold code: its modules, and the <c>.dpr</c> of a program or library, which is
/// no module.</summary>
/// <param name="Project">The project; nil gives an empty result.</param>
/// <param name="Extensions">Accepted extensions of the modules, as for <see cref="GetProjectSourceFiles"/>.</param>
/// <returns>The file names, the <c>.dpr</c> last and never twice.</returns>
function GetProjectCodeFiles( const Project: IOTAProject; const Extensions: array of string ): TArray<string>;

/// <summary>Reads a source file for a scan ( see <c>ReadUnitSource</c> ): a file that cannot be read is not raised, so that
/// the rest of the project is still scanned.  The caller counts it and tells the user.</summary>
/// <param name="FileName">Full path of the file.</param>
/// <param name="Source">Receives its text as UTF-8 without a BOM; empty when it cannot be read.</param>
/// <returns>False when the file does not exist, is locked or cannot be decoded.</returns>
function TryReadSource( const FileName: string; out Source: UTF8String ): Boolean;

/// <summary>Reads a unit's form for a scan ( see <c>ReadUnitFormText</c> ), without raising when it cannot be read.</summary>
/// <param name="PasFileName">Full path of the unit.</param>
/// <param name="FormText">Receives the form as text; empty when the unit has none.</param>
/// <returns>False when a form exists but cannot be read: what it names is then unknown.</returns>
function TryReadFormText( const PasFileName: string; out FormText: string ): Boolean;

/// <summary>
/// Opens a result of a scan in the editor.  A unit edited since the scan is opened where the line is now; when that
/// cannot be told, at the old line, and the user is told so.
/// </summary>
/// <param name="ALines">The lines the scan read.</param>
/// <param name="AFileName">The result's unit.</param>
/// <param name="ALine">Its one-based line when it was scanned.</param>
/// <param name="AColumn">Its column ( see <c>OpenFileAtLine</c> ).</param>
/// <param name="AColumnIsByteOffset">What the column counts ( see <c>OpenFileAtLine</c> ).</param>
procedure OpenScannedLine( ALines: TScannedLines; const AFileName: string; ALine, AColumn: Integer;
  AColumnIsByteOffset: Boolean = False );

/// <summary>The active project, for a scan the user asked for; tells the user when there is none.</summary>
/// <returns>The project, or nil.</returns>
function ActiveProjectToScan: IOTAProject;

/// <summary>
/// Reports a step of a scan and returns True when the scan should stop: the IDE is shutting down, the progress
/// handler asked to cancel, or the project is no longer the active one.  The handler pumps messages, so the
/// project can be closed under the scan: take everything that needs it before the first call.
/// </summary>
/// <param name="Identity">The scanned project's <c>ProjectIdentity</c>.</param>
/// <param name="OnProgress">The progress handler to consult; may be nil.</param>
/// <param name="Step">Text describing the current step.</param>
/// <returns>True to stop the scan.</returns>
function ScanShouldStop( const Identity: IInterface; OnProgress: TSourceScanProgressEvent; const Step: string ): Boolean;

implementation

uses
  Winapi.Windows, System.StrUtils, Vcl.Forms, Vcl.Dialogs, IdeUnitSource;

function GetProjectSourceFiles( const Project: IOTAProject; const Extensions: array of string ): TArray<string>;
begin
  Result            := nil;
  if Project = nil then
    Exit;

  var oList         := TStringList.Create;
  try
    for var i := 0 to Project.GetModuleCount - 1 do
    begin
      var oModuleInfo := Project.GetModule( i );
      if oModuleInfo = nil then
        Continue;

      var sFileName := oModuleInfo.FileName;
      if sFileName = '' then
        Continue;

      for var sExt in Extensions do
        if SameText( ExtractFileExt( sFileName ), sExt ) then
        begin
          oList.Add( sFileName );
          Break;
        end;
    end;

    Result          := oList.ToStringArray;
  finally
    oList.Free;
  end;
end;

function ProjectMainSource( const Project: IOTAProject ): string;
begin
  for var sExt in [ '.dpr', '.dpk' ] do
  begin
    Result          := ChangeFileExt( Project.FileName, sExt );
    if FileExists( Result ) then
      Exit;
  end;
  Result            := '';
end;

function GetProjectCodeFiles( const Project: IOTAProject; const Extensions: array of string ): TArray<string>;
begin
  Result            := GetProjectSourceFiles( Project, Extensions );
  if Project = nil then
    Exit;
  var sMain         := ProjectMainSource( Project );
  if SameText( ExtractFileExt( sMain ), '.dpr' ) and not MatchText( sMain, Result ) then
    Result          := Result + [ sMain ];
end;

/// <summary>Names a file a scan passes over in the debug output; the scan's summary
/// names only the first three.</summary>
/// <param name="FileName">The file.</param>
/// <param name="Reason">Why it could not be read.</param>
procedure LogUnreadFile( const FileName, Reason: string );
begin
  OutputDebugString( PChar( 'DDevExtensions scan: ' + FileName + ' - ' + Reason ) );
end;

function TryReadSource( const FileName: string; out Source: UTF8String ): Boolean;
begin
  Result            := False;
  try
    Result          := ReadUnitSource( FileName, Source );
    if not Result then
      LogUnreadFile( FileName, 'not found' );
  except
    on E: EStreamError do
      LogUnreadFile( FileName, E.Message );
    on E: EInOutError do // TFile.ReadAllBytes: the path is too long, or the file went meanwhile
      LogUnreadFile( FileName, E.Message );
    on E: EOSError do
      LogUnreadFile( FileName, E.Message );
    on E: EEncodingError do
      LogUnreadFile( FileName, E.Message );
  end;
end;

procedure OpenScannedLine( ALines: TScannedLines; const AFileName: string; ALine, AColumn: Integer; AColumnIsByteOffset: Boolean );
begin
  var iLine         := ALine;
  var sSource: UTF8String;
  if TryReadSource( AFileName, sSource ) then
    iLine           := ALines.CurrentLine( AFileName, sSource, ALine );
  if ( iLine > 0 ) or ( ALine < 1 ) then // a result with no line only opens its unit
    OpenFileAtLine( AFileName, iLine, AColumn, AColumnIsByteOffset )
  else
  begin
    OpenFileAtLine( AFileName, ALine, AColumn, AColumnIsByteOffset );
    ShowMessage( ExtractFileName( AFileName ) + ' has changed since the scan, and the line of this result was not found again.  ' +
      'Scan again to bring the list up to date.' );
  end;
end;

function TryReadFormText( const PasFileName: string; out FormText: string ): Boolean;
begin
  Result            := False;
  try
    Result          := ReadUnitFormText( PasFileName, FormText );
    if not Result then
      LogUnreadFile( PasFileName, 'its form cannot be converted to text' );
  except
    on E: EStreamError do
      LogUnreadFile( PasFileName, E.Message );
    on E: EInOutError do
      LogUnreadFile( PasFileName, E.Message );
    on E: EOSError do
      LogUnreadFile( PasFileName, E.Message );
    on E: EEncodingError do
      LogUnreadFile( PasFileName, E.Message );
  end;
end;

function ActiveProjectToScan: IOTAProject;
begin
  Result            := GetActiveProject;
  if Result = nil then
    ShowMessage( 'No active project.' );
end;

function ScanShouldStop( const Identity: IInterface; OnProgress: TSourceScanProgressEvent; const Step: string ): Boolean;
begin
  Result            := Application.Terminated;
  if Result or not Assigned( OnProgress ) then
    Exit;

  OnProgress( Step, Result );
  Result            := Result or Application.Terminated or not IsActiveProject( Identity );
end;

end.

