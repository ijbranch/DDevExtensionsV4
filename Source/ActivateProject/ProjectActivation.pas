{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ProjectActivation;

/// <summary>
/// The one way DDevExtensions lists the projects of the open group and makes one of them active, shared by Activate
/// Project ( its list and its Switch Project popup ) and Switch Project for File.  A list holds the projects' file
/// names ( <see cref="ActivateProjectCore.TProjectEntry"/> ), never the IDE's project objects; the chosen project is
/// found again by its file name among the group's own projects as it is made active ( plan item 9: Plus Pack's way,
/// which won the overlap ).
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  ToolsAPI,
  ActivateProjectCore;

/// <summary>The project group the IDE has open.</summary>
/// <returns>The main project group; nil when none is open or the IDE has no module services.</returns>
function MainProjectGroup: IOTAProjectGroup;

/// <summary>The file name of the project group the IDE has open, so a caller need not hold the group.</summary>
/// <returns>The group's file name; empty when none is open.</returns>
function MainProjectGroupFile: string;

/// <summary>The file name of the open group's active project, so a caller need not hold the project.</summary>
/// <returns>The project's file name; empty when no group is open or none of its projects is active.</returns>
function ActiveProjectFile: string;

/// <summary>A project as the project lists show it: its file name, personality and picture ( a
/// <c>SwitchProject</c> picture beside it, else the executable it builds for its active platform and configuration ).
/// </summary>
/// <param name="AProject">The project; read here and not kept.</param>
/// <returns>The entry.</returns>
/// <exception cref="System.SysUtils.EArgumentNilException">AProject is nil.</exception>
function ProjectEntryOf( const AProject: IOTAProject ): TProjectEntry;

/// <summary>The open group's projects, in the group's order, and which of them is active.</summary>
/// <param name="AEntries">The projects; empty when no group is open.</param>
/// <returns>The active project's index, or -1 when none is active or no group is open.</returns>
function GroupProjectEntries( out AEntries: TArray<TProjectEntry> ): Integer;

/// <summary>Makes a project of the open group active, found by its file name among the group's own projects.</summary>
/// <param name="AFileName">The project's file name, as a list holds it.</param>
/// <returns>False when no group is open or the project is no longer in it; nothing is changed then.</returns>
function ActivateProjectFile( const AFileName: string ): Boolean;

implementation

uses
  System.SysUtils, System.Variants, ToolsAPIHelpers;

function MainProjectGroup: IOTAProjectGroup;
var
  ModuleServices    : IOTAModuleServices;
begin
  Result            := nil;
  if Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) then
    Result          := ModuleServices.MainProjectGroup;
end;

function MainProjectGroupFile: string;
begin
  Result            := '';
  var Group         := MainProjectGroup;
  if Group <> nil then
    Result          := Group.FileName;
end;

function ActiveProjectFile: string;
begin
  Result            := '';
  var Group         := MainProjectGroup;
  if ( Group <> nil ) and ( Group.ActiveProject <> nil ) then
    Result          := Group.ActiveProject.FileName;
end;

function ProjectEntryOf( const AProject: IOTAProject ): TProjectEntry;
begin
  if AProject = nil then
    raise EArgumentNilException.Create( 'ProjectEntryOf: no project' );
  Result.FileName   := AProject.FileName;
  Result.Personality := AProject.Personality;
  // The IDE's own target name ( the active platform and configuration ), else worked out from the output folder
  var ExePath       := '';
  var Options       := AProject.ProjectOptions;
  if Options <> nil then
  begin
    ExePath         := Options.TargetName;
    if ExePath = '' then
    begin
      var OutputDir := VarToStrDef( Options.Values[ 'OutputDir' ], '' );
      if not TryResolveExePath( AProject.FileName, OutputDir, AProject.CurrentPlatform, AProject.CurrentConfiguration,
        EnvironmentMacro, ExePath ) then
        ExePath     := '';
    end;
  end;
  Result.Picture    := FindProjectPicture( AProject.FileName, ExePath );
end;

function GroupProjectEntries( out AEntries: TArray<TProjectEntry> ): Integer;
begin
  Result            := -1;
  AEntries          := nil;
  var Group         := MainProjectGroup;
  if Group = nil then
    Exit;
  var Projects      := GroupProjects( Group );
  SetLength( AEntries, Length( Projects ) );
  var Active        := Group.ActiveProject;
  for var I := 0 to High( Projects ) do
  begin
    AEntries[ I ]   := ProjectEntryOf( Projects[ I ] );
    if Projects[ I ] = Active then
      Result        := I;
  end;
end;

function ActivateProjectFile( const AFileName: string ): Boolean;
begin
  var Group         := MainProjectGroup;
  if Group = nil then
    Exit( False );
  var Projects      := GroupProjects( Group );
  var FileNames     : TArray<string>;
  SetLength( FileNames, Length( Projects ) );
  for var I := 0 to High( Projects ) do
    FileNames[ I ]  := Projects[ I ].FileName;
  var Index         := IndexOfProjectFile( FileNames, AFileName );
  Result            := Index >= 0;
  if Result then
    Group.ActiveProject := Projects[ Index ];
end;

end.
