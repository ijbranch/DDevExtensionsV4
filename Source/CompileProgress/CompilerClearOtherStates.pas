/// <summary>
/// Hooks the Delphi IDE compiler so that the cached compilation state ( CompState ) of
/// projects other than the one being compiled, and of its own other platforms, is released. This frees memory held by the
/// compiler DLLs ( dcc32, dcc64, etc. ) for each supported platform and helps avoid
/// out-of-memory situations when a project group contains many projects.
/// </summary>
unit CompilerClearOtherStates;

{
   Clears the CompStates of the other Delphi projects when a project is compiled
}

interface

/// <summary>
/// Enables or disables the hook that clears the compiler unit cache of other projects.
/// </summary>
/// <param name="Enabled">When True, install the hook; when False, restore the original compiler call.</param>
/// <param name="OnlyHighUsge">When True the cache is only released if the IDE process is using a large amount of memory;
/// when False it is always released.</param>
procedure SetClearCompilerUnitCacheOtherStates( Enabled, OnlyHighUsge: Boolean );

implementation

{$IFDEF CPUX64}

procedure SetClearCompilerUnitCacheOtherStates( Enabled, OnlyHighUsge: Boolean );
begin
  // Nothing: the 64-bit IDE exports neither function this needs under these names, a code redirect is 32-bit only, and the
  // options page greys the option out
end;

{$ELSE}

uses
  Winapi.Windows, Winapi.PsAPI, System.SysUtils, Hooking, IDEHooks, IDEUtils,
  PlatformAPI,
  ToolsAPI, ToolsAPIHelpers;

var
  ClearOtherStatesEnabled: Boolean = False;
  ClearOtherStatesEnabledHigh: Boolean = True;

type
  ICustomProject = interface
  end;

  TCompState = Integer;
  TCompileMode = ( cmMake, cmBuild, cmCheck, cmKibitz, cmClean, cmLink );
  TCompileResult = ( crFailed, crSucceeded, crBackground );
  TCompileFinishedProc = procedure( CompileMode: TCompileMode; const Project: ICustomProject; Succeeded: Boolean ) of object;

  TClearCompStateProc = procedure( CompState: TCompState ); stdcall;

  TCompStateRec = record
    PlatformName: string;
    Dll: string;
    ClearCompState: TClearCompStateProc;
  end;

var
  cClearCompStatePlatforms: array[ 0..1 ] of TCompStateRec = (
    ( PlatformName: cWin32Platform; Dll: dcc32_dll )
    , ( PlatformName: cWin64Platform; Dll: dcc64_dll )
    );

type
  IProjectBuilder = interface
  end;

  TProjectBuildInfo = record
    Project: ICustomProject;
    Builder: IProjectBuilder;
    Configuration: string;
    Platform: string;
    Success: Boolean;
  end;

  TBuildControl = record
    FAllowBackground: Boolean;
    FBackground: Boolean;
    FChangeActiveOnError: Boolean;
    FCheckActive: Boolean;
    FClearMessages: Boolean;
    FMode: TCompileMode;
    FSilent: Boolean;
    FWait: Boolean;
  end;

procedure TCompiler_Compile( Compiler: TObject; var BuildInfo: TProjectBuildInfo; const BuildControl: TBuildControl; const FileName: string );
  external delphicoreide_bpl name
    '@Basepascomintf@TCompiler@Compile$qqrr26Compintf@TProjectBuildInforx22Compintf@TBuildControlx20System@UnicodeString';
var
  Org_TCompiler_Compile: procedure( Compiler: TObject; var BuildInfo: TProjectBuildInfo; const BuildControl: TBuildControl; const FileName: string );

function TCustomCodeIProject_GetCompState( Project: TObject; const PlatformName: string ): Integer;
  external coreide_bpl name '@Projectmodule@TCustomCodeIProject@GetCompState$qqrx20System@UnicodeString';

procedure ClearCompStatePlatform( CompState: Integer; const PlatformName: string );
var
  I                 : Integer;
  Lib               : THandle;
begin
  for I := 0 to High( cClearCompStatePlatforms ) do
  begin
    if cClearCompStatePlatforms[ I ].PlatformName = PlatformName then
    begin
      if not Assigned( cClearCompStatePlatforms[ I ].ClearCompState ) then
      begin
        Lib         := GetModuleHandle( PChar( cClearCompStatePlatforms[ I ].Dll ) );
        if Lib <> 0 then
          @cClearCompStatePlatforms[ I ].ClearCompState := GetProcAddress( Lib, 'ClearCompState' );
      end;
      // When the platform's compiler DLL is not loaded yet, skip this time and look it up
      // again at the next compile instead of disabling the platform for the session.
      if Assigned( cClearCompStatePlatforms[ I ].ClearCompState ) then
        cClearCompStatePlatforms[ I ].ClearCompState( CompState );
      Break;
    end;
  end;
end;

procedure TCompiler_CompileHook( Compiler: TObject; var BuildInfo: TProjectBuildInfo; const BuildControl: TBuildControl; const FileName: string );

const
  MemThreshold      = LongWord( $50000000 );
var
  OtherProject, CompileProject: TObject;
  Group             : IOTAProjectGroup;
  PlatformName      : string;
  MemCounters       : TProcessMemoryCounters;
  NeedReleaseMem    : Boolean;
begin
  if ClearOtherStatesEnabled then
  begin
    NeedReleaseMem  := True;
    if ClearOtherStatesEnabledHigh then
    begin
      MemCounters.cb := SizeOf( MemCounters );
      if GetProcessMemoryInfo( GetCurrentProcess, @MemCounters, SizeOf( MemCounters ) ) then
      begin
        if ( MemCounters.WorkingSetSize < MemThreshold ) and ( MemCounters.PagefileUsage < MemThreshold ) then
          NeedReleaseMem := False;
      end;
    end;

    if NeedReleaseMem then
    begin
      try
        Group       := ( BorlandIDEServices as IOTAModuleServices ).MainProjectGroup;
        if Group <> nil then
        begin
          CompileProject := DelphiInterfaceToObject( BuildInfo.Project );
          for var GroupProject in GroupProjects( Group ) do
          begin
            // Packages (bpl) are referenced inside projects, so do not release their memory as it
            // will cause crashes.
            if GroupProject.ProjectType <> sPackage then
            begin
              OtherProject := DelphiInterfaceToObject( GroupProject );
              // Of the project being compiled only the platforms it is not compiled for now ( upstream PR 31 ): one built for
              // Win32 and then for Win64 kept both in memory.  With no platform given, all of it stays.
              if ( ( OtherProject <> CompileProject ) or ( BuildInfo.Platform <> '' ) ) and
                InheritsFromClassName( OtherProject, 'TCustomCodeIProject' ) then
              begin
                for PlatformName in GroupProject.SupportedPlatforms do
                  if ( OtherProject <> CompileProject ) or not SameText( PlatformName, BuildInfo.Platform ) then
                    ClearCompStatePlatform( TCustomCodeIProject_GetCompState( OtherProject, PlatformName ), PlatformName );
              end;
            end;
          end;
        end;
      except
        on E: Exception do
          // Releasing other projects' unit caches is a best-effort memory optimisation and
          // must never stop the compile; log so a layout change in the IDE is diagnosable.
          OutputDebugString( PChar( 'DDevExtensions ClearOtherStates: ' + E.ClassName + ': ' + E.Message ) );
      end;
    end;
  end;
  Org_TCompiler_Compile( Compiler, BuildInfo, BuildControl, FileName );
end;

procedure SetClearCompilerUnitCacheOtherStates( Enabled, OnlyHighUsge: Boolean );
begin
  ClearOtherStatesEnabledHigh := OnlyHighUsge;
  if not Enabled then
    // Also when it is off already: while another expert's patch sat on the hook, it could not be removed
    RestoreOrgCall( @TCompiler_Compile, @Org_TCompiler_Compile )
  else if not ClearOtherStatesEnabled then
    @Org_TCompiler_Compile := RedirectOrgCall( @TCompiler_Compile, @TCompiler_CompileHook );
  ClearOtherStatesEnabled := Enabled;
end;

{$ENDIF CPUX64}

end.

