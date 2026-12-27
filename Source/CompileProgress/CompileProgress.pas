{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* Modified: 2026-01-10 - Added style violation tracking                      *}
{*                                                                            *}
{******************************************************************************}

unit CompileProgress;

/// <summary>
/// Core unit of the CompileProgress plug-in. Hooks into the Delphi IDE compile pipeline to
/// display a native progress bar with file count and taskbar progress, optionally release
/// the compiler unit cache of inactive projects, prompt the user when compiling a file
/// from a non-active project, write a "Last Compile" version-info entry, gather per-unit
/// build statistics and run an optional code-style check after the build.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.SyncObjs, Vcl.Menus, Hooking, IDEHooks, ToolsAPI, Vcl.Controls, Vcl.Forms,
  System.Win.Registry, TreePages, IDENotifiers, InterceptIntf, InterceptLoader, BuildStatisticsCore,
  System.Rtti,
  PluginConfig, MenuGroups, Vcl.Dialogs;

type
  TCompileProgress = class;

  /// <summary>
  /// Tells TCompileProgress where a build and each of its projects start and end.  <c>BeforeCompile</c> and
  /// <c>AfterCompile</c> cannot: for a group build the IDE sends every project's BeforeCompile before the first one
  /// compiles, and every AfterCompile after the last.  Sent for background compiles too, not for Code Insight.
  /// </summary>
  TBuildNotifier = class( TInterfacedObject, IOTACompileNotifier )
  private
    /// <summary>The feature to tell.</summary>
    FCompileProgress: TCompileProgress;
  protected
    { IOTACompileNotifier }
    /// <summary>A project of the build starts compiling.</summary>
    /// <param name="Project">The project.</param>
    /// <param name="Mode">Make, build, check, clean or link.</param>
    procedure ProjectCompileStarted( const Project: IOTAProject; Mode: TOTACompileMode );
    /// <summary>A project of the build is compiled.</summary>
    /// <param name="Project">The project.</param>
    /// <param name="Result">How it ended.</param>
    procedure ProjectCompileFinished( const Project: IOTAProject; Result: TOTACompileResult );
    /// <summary>A build starts, of one project or of a group.</summary>
    /// <param name="Mode">Make, build, check, clean or link.</param>
    procedure ProjectGroupCompileStarted( Mode: TOTACompileMode );
    /// <summary>The build has ended, and every project's AfterCompile has run.</summary>
    /// <param name="Result">How it ended.</param>
    procedure ProjectGroupCompileFinished( Result: TOTACompileResult );
  public
    /// <summary>Creates the notifier; the caller registers it.</summary>
    /// <param name="ACompileProgress">The feature to tell; it must remove the notifier before it goes.</param>
    constructor Create( ACompileProgress: TCompileProgress );
  end;

  /// <summary>
  /// Plug-in configuration object that owns the CompileProgress feature. Implements
  /// ICompileInterceptor to receive compile-time file events and exposes the user
  /// settings that drive the various sub-features.
  /// </summary>
  TCompileProgress = class( TPluginConfig, ICompileInterceptor )
  private
    /// <summary>Identifier returned by the compile-interceptor service registration; 0 or less when not registered.</summary>
    FCompileInterceptorId: Integer;
    /// <summary>Index of the build notifier in the IDE's compile services.</summary>
    FBuildNotifierIndex: Integer;
    /// <summary>IDE notifier that delivers Before/AfterCompile callbacks.</summary>
    FIDENotifier: TIDENotifier;
    /// <summary>List of .pas/.dcu file names expected during the current build, used to update the progress bar.</summary>
    FPasFiles: TStrings;
    /// <summary>Backing field for ReleaseCompilerUnitCache.</summary>
    FReleaseCompilerUnitCache: Boolean;
    /// <summary>Backing field for ReleaseCompilerUnitCacheHigh.</summary>
    FReleaseCompilerUnitCacheHigh: Boolean;
    /// <summary>Backing field for AutoSaveAfterSuccessfulCompile.</summary>
    FAutoSaveAfterSuccessfulCompile: Boolean;
    /// <summary>What the build running, or just ended, does.</summary>
    FBuildMode: TOTACompileMode;
    /// <summary>A project of the build running, or just ended, compiled.</summary>
    FProjectSucceeded: Boolean;
    /// <summary>A project of the build running, or just ended, did not compile.</summary>
    FProjectFailed: Boolean;
    /// <summary>Backing field for AskCompileFromDiffProject.</summary>
    FAskCompileFromDiffProject: Boolean;
    /// <summary>Backing field for AskCompileFromDiffProjectTemporary.</summary>
    FAskCompileFromDiffProjectTemporary: Boolean;
    /// <summary>Backing field for EnableBuildStatistics.</summary>
    FEnableBuildStatistics: Boolean;
    /// <summary>Backing field for ShowBuildStatisticsAfterCompile.</summary>
    FShowBuildStatisticsAfterCompile: Boolean;
    /// <summary>Backing field for RunStyleCheckAfterCompile.</summary>
    FRunStyleCheckAfterCompile: Boolean;
    /// <summary>Build statistics container populated during compiles.</summary>
    FBuildStatistics: TBuildStatistics;
    /// <summary>Tools menu item that opens the Build Statistics dialog on demand.</summary>
    FBuildStatsMenuItem: TInjectedMenuItem;
    /// <summary>Setter for AskCompileFromDiffProject.</summary>
    /// <param name="Value">True to ask before compiling a file from a non-active project.</param>
    procedure SetAskCompileFromDiffProject( const Value: Boolean );
    /// <summary>Setter for ReleaseCompilerUnitCache; updates the active hook.</summary>
    /// <param name="Value">True to release the unit cache of inactive projects after every compile.</param>
    procedure SetReleaseCompilerUnitCache( const Value: Boolean );
    /// <summary>Setter for ReleaseCompilerUnitCacheHigh; updates the active hook.</summary>
    /// <param name="Value">True to restrict the unit-cache release to high memory pressure.</param>
    procedure SetReleaseCompilerUnitCacheHigh( const Value: Boolean );
    /// <summary>Setter for EnableBuildStatistics; toggles the menu item visibility.</summary>
    /// <param name="Value">True to collect build statistics and show the menu item.</param>
    procedure SetEnableBuildStatistics( const Value: Boolean );
    /// <summary>Shows the singleton Build Statistics dialog.</summary>
    procedure ShowBuildStatisticsDialog;
    /// <summary>Click handler for the Build Statistics menu item.</summary>
    /// <param name="Sender">The Build Statistics menu item.</param>
    procedure BuildStatsMenuItemClick( Sender: TObject );
    /// <summary>Saves the settings; a file that cannot be written is named in the Messages view, never raised: the
    /// compile this is called from must go on.</summary>
    procedure SaveWithoutRaising;
    /// <summary>Runs the style check over a compiled project and adds its findings to the build's.</summary>
    /// <param name="Project">Project that was compiled.</param>
    procedure CheckStyle( const Project: IOTAProject );
  protected
    /// <summary>IDE callback invoked for each project once the whole build is done; keeps its result, then runs the
    /// style check, except after a clean.</summary>
    /// <param name="Project">Project that was compiled.</param>
    /// <param name="Succeeded">True if the compile succeeded.</param>
    /// <param name="IsCodeInsight">True if this is a Code Insight background compile.</param>
    procedure AfterCompile( const Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean );
    /// <summary>A build starts: forgets the file list and the statistics of the one before.</summary>
    /// <param name="Mode">A clean compiles nothing, so it leaves the statistics as they are.</param>
    procedure BuildStarted( Mode: TOTACompileMode );
    /// <summary>The build has ended: closes its statistics, shows the dialog when asked to, and saves all files when
    /// asked to and every project compiled; a clean or a syntax check compiles nothing.</summary>
    /// <param name="AResult">The IDE's own result: a build cancelled part-way failed, whatever its first projects did.</param>
    procedure BuildFinished( AResult: TOTACompileResult );
    /// <summary>IDE callback invoked for each project before the first one compiles; primes the progress bar and the
    /// project-file list.</summary>
    /// <param name="Project">Project about to be compiled.</param>
    /// <param name="IsCodeInsight">True if this is a Code Insight background compile.</param>
    /// <param name="Cancel">Set to True to cancel the compile.</param>
    procedure BeforeCompile( const Project: IOTAProject; IsCodeInsight: Boolean; var Cancel: Boolean );
  protected
    /// <summary>Returns the options-tree page used to edit this plug-in's settings.</summary>
    /// <returns>The options page node for this feature.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises default values when the configuration object is first created.</summary>
    procedure Init; override;

    { ICompileInterceptor }
    /// <summary>Returns the set of compile-interceptor features required by this plug-in.</summary>
    /// <returns>CIO_INSPECTFILENAMES and CIO_INSPECTCLOSES: which files are opened, and when they are closed.</returns>
    function GetOptions: TCompileInterceptOptions; stdcall;
    /// <summary>ICompileInterceptor: would return a virtual replacement for Filename; this plug-in supplies none.</summary>
    /// <param name="Filename">File the compiler is about to open.</param>
    /// <returns>Always nil.</returns>
    function GetVirtualFile( Filename: PWideChar ): IVirtualStream; stdcall;
    /// <summary>ICompileInterceptor: optionally returns altered file content; this plug-in returns nil.</summary>
    /// <param name="Filename">File the compiler has read.</param>
    /// <param name="Content">The file's content.</param>
    /// <param name="FileDate">The file's date stamp.</param>
    /// <param name="FileSize">Size of Content in bytes.</param>
    /// <returns>Always nil.</returns>
    function AlterFile( Filename: PWideChar; Content: PByte; FileDate, FileSize: Integer ): IVirtualStream; stdcall;
    /// <summary>ICompileInterceptor: receives notifications when the compiler opens, creates or closes a file.</summary>
    /// <param name="Filename">File being inspected.</param>
    /// <param name="FileMode">What happens to the file.</param>
    procedure InspectFilename( Filename: PWideChar; FileMode: TInspectFileMode ); stdcall;
    /// <summary>ICompileInterceptor: optionally rewrites compiler messages; this plug-in does not.</summary>
    /// <param name="IsCompilerMessage">True when the message comes from the compiler.</param>
    /// <param name="MsgKind">Kind of message; left unchanged.</param>
    /// <param name="Code">Message code; left unchanged.</param>
    /// <param name="Filename">File the message refers to.</param>
    /// <param name="Line">Line number; left unchanged.</param>
    /// <param name="Column">Column number; left unchanged.</param>
    /// <param name="Msg">Message text.</param>
    /// <returns>Always False: the message is not altered.</returns>
    function AlterMessage( IsCompilerMessage: Boolean; var MsgKind: TMsgKind;
      var Code: Integer; const Filename: IWideString; var Line, Column: Integer;
      const Msg: IWideString ): Boolean; stdcall;
    /// <summary>ICompileInterceptor: obsolete, never called.</summary>
    /// <param name="ProjectFilename">Project being compiled.</param>
    /// <param name="UnitPaths">Unit search path.</param>
    /// <param name="SourcePaths">Source search path.</param>
    /// <param name="DcuOutputDir">DCU output directory.</param>
    /// <param name="IsCodeInsight">True when the compile is for Code Insight.</param>
    /// <param name="Cancel">Set True to cancel the compile; left unchanged.</param>
    procedure CompileProject( ProjectFilename: PWideChar; UnitPaths: PWideChar;
      SourcePaths: PWideChar; DcuOutputDir: PWideChar; IsCodeInsight: Boolean;
      var Cancel: Boolean ); stdcall;
  public
    /// <summary>Constructs the plug-in, registers IDE notifiers, the compile interceptor and the menu item.</summary>
    constructor Create;
    /// <summary>Releases all resources, unregisters notifiers and removes the menu item.</summary>
    destructor Destroy; override;
    /// <summary>Build statistics container populated during compiles.</summary>
    property BuildStatistics: TBuildStatistics read FBuildStatistics;
  published
    /// <summary>When True the cache of inactive projects is released after every compile to recover memory.</summary>
    property ReleaseCompilerUnitCache: Boolean read FReleaseCompilerUnitCache write SetReleaseCompilerUnitCache;
    /// <summary>When True ReleaseCompilerUnitCache is restricted to high memory-pressure situations.</summary>
    property ReleaseCompilerUnitCacheHigh: Boolean read FReleaseCompilerUnitCacheHigh write SetReleaseCompilerUnitCacheHigh;
    /// <summary>When True all modified files are saved automatically after a successful compile.</summary>
    property AutoSaveAfterSuccessfulCompile: Boolean read FAutoSaveAfterSuccessfulCompile write FAutoSaveAfterSuccessfulCompile;
    /// <summary>When True the user is asked before compiling a file from a non-active project.</summary>
    property AskCompileFromDiffProject: Boolean read FAskCompileFromDiffProject write SetAskCompileFromDiffProject;
    /// <summary>Initial value for the "temporary switch" check box of the switch-project dialog.</summary>
    property AskCompileFromDiffProjectTemporary: Boolean read FAskCompileFromDiffProjectTemporary write FAskCompileFromDiffProjectTemporary;
    /// <summary>When True per-unit build statistics are collected during every compile.</summary>
    property EnableBuildStatistics: Boolean read FEnableBuildStatistics write SetEnableBuildStatistics;
    /// <summary>When True the Build Statistics dialog is shown automatically after each compile.</summary>
    property ShowBuildStatisticsAfterCompile: Boolean read FShowBuildStatisticsAfterCompile write FShowBuildStatisticsAfterCompile;
    /// <summary>When True the code-style checker is run after each successful compile.</summary>
    property RunStyleCheckAfterCompile: Boolean read FRunStyleCheckAfterCompile write FRunStyleCheckAfterCompile;
  end;

/// <summary>
/// Initialises or shuts down the CompileProgress plug-in. Hooks the IDE compile entry
/// points and creates the global TCompileProgress instance when Unload is False; restores
/// the original code and frees the instance when Unload is True.
/// </summary>
/// <param name="Unload">False to load the plug-in, True to unload it.</param>
procedure InitPlugin( Unload: Boolean );

/// <summary>The Compile Progress feature's settings, for the Projects options page, which edits its
/// <c>AskCompileFromDiffProject</c> ( moved there in 4.6.4, still stored in the <c>CompileProgress</c> node ).
/// </summary>
/// <returns>The feature's instance; nil when it is not started ( switched off by <c>DisabledFeatures</c>, or before
/// load and after shutdown ).</returns>
function CompileProgressConfig: TCompileProgress;

implementation

uses
  Main, NativeProgressForm, AppConsts, IDEUtils,
  FrmeOptionPageCompilerProgress, ProjectResource, UnitVersionInfo, ToolsAPIHelpers, MenuIcons,
  FrmSwitchToModuleProject, CompilerClearOtherStates, FrmBuildStatistics,
  CodeStyleChecker, ProjectActivation;

function TimeStr( dt: TDateTime; Exact: Boolean = False ): string;
var
  ms                : Cardinal;
  h, m, s           : Integer;
  nms               : Int64;
begin
  Result            := '';
  if Int( dt ) > 0 then
    Result          := IntToStr( Trunc( dt ) ) + ' d ';
  nms               := Round( Frac( dt ) * MSecsPerDay );

  ms                := nms div 1000;
  h                 := ms div 3600;
  ms                := ms mod 3600;
  m                 := ms div 60;
  s                 := ms mod 60;

  // Result keeps the days prefix set above ( it was cleared here, so a build over a day lost its days )
  if h > 0 then
    Result          := Result + IntToStr( h ) + 'h ';
  if ( m > 0 ) or ( h > 0 ) then
  begin
    {if (h > 0) and (m < 10) then
      Result := Result + '0';}
    Result          := Result + IntToStr( m ) + 'm ';
  end;
  {if (m > 0) or (h > 0) and (s < 10) then
    Result := Result + '0';}
  if Exact and ( h = 0 ) and ( m = 0 ) then
    Result          := Result + Format( '%1.2f', [ s + ( nms mod 1000 ) / 1000 ] ) + 's'
  else
    Result          := Result + IntToStr( s ) + 's';
end;

const
  /// <summary>
  /// True where the progress bar in the IDE's compile window can be driven.  Not on the 64-bit IDE: the hook on
  /// the progress form's StartCompile is a code redirect, which installs nothing there, so the bar would never
  /// be put in the form or reset.  Build Statistics does not need it and runs on both IDEs.
  /// </summary>
  ProgressBarAvailable = {$IFDEF CPUX64}False{$ELSE}True{$ENDIF};

var
  OrgStartCompile, OrgCallStartCompile: procedure( Inst: TObject ); register;
  GlobalCompileProgress: TCompileProgress;

function CompileProgressConfig: TCompileProgress;
begin
  Result            := GlobalCompileProgress;
end;

procedure HookedStartCompile( Inst: TForm );
var
  t                 : TDateTime;
begin
  // Delphi 2010+ call StartCompile once, which then calls BeforeCompile for each project.
  // Older Delphi versions call BeforeCompile, then StartCompile for the first project.
  // BeforeCompile, then StartCompile for the second project, ...
  if GlobalCompileProgress <> nil then
  begin
    TStringList( GlobalCompileProgress.FPasFiles ).Sorted := False;
    GlobalCompileProgress.FPasFiles.Clear;
  end;

  if FormNativeProgress <> nil then
    FormNativeProgress.ShowProgressBar( True );
  t                 := Now;
  try
    OrgCallStartCompile( Inst );
  finally
    t               := Now - t;
    if GlobalCompileProgress <> nil then
      GlobalCompileProgress.FPasFiles.Clear;
    // In the finally: a compile that raised left the progress bar showing
    if FormNativeProgress <> nil then
    begin
      FormNativeProgress.ProjectFilesCompiled := FormNativeProgress.MaxFiles;
      FormNativeProgress.ShowProgressBar( False );
      FormNativeProgress.CurrFile := FormNativeProgress.CurrFile + '     Time: ' + TimeStr( t );
    end;
  end;
end;

type
  TCompileMode = ( cmMake, cmBuild, cmCheck, cmKibitz, cmClean, cmLink ); // I really start to love the new RTTI :-)

var
  OrgProjectGroupCompileActive, OrgCallProjectGroupCompileActive: function( Instance: TObject; CompileMode: TCompileMode; Wait: Boolean ): Boolean;
  OrgAppBuilderCompile: Pointer;

{$IFDEF CPUX86}
procedure HookedProjectGroupCompileActive;
  forward;
{$ENDIF}

function CallOrgProjectGroupCompileActive( Instance: TObject; CompileMode: TCompileMode; Wait: Boolean ): Boolean;
begin
  { Compile/Build/Check/... }
  Result            := OrgCallProjectGroupCompileActive( Instance, CompileMode, Wait );
end;

function CompileActiveProject( Instance: TObject; CompileMode: TCompileMode; Wait: Boolean ): Boolean;

  procedure CollectDependencies( const Dependencies: IOTAProjectGroupProjectDependencies;
    const DependentProjects: TInterfaceList; const Project: IOTAProject );
  var
    List            : IOTAProjectDependenciesList;
    Prj             : IOTAProject;
    I               : Integer;
  begin
    DependentProjects.Add( Project );
    List            := Dependencies.GetProjectDependencies( Project );
    for I := 0 to List.ProjectCount - 1 do
    begin
      Prj           := List.Projects[ I ];
      if DependentProjects.IndexOf( Prj ) = -1 then
        CollectDependencies( Dependencies, DependentProjects, Prj );
    end;
  end;

const
  sOptAutoCloseProgressDlg = 'AutoCloseProgressDlg';
var
  Module            : IOTAModule;
  Project, ActiveProject: IOTAProject;
  I                 : Integer;
  Found             : Boolean;
  Dependencies      : IOTAProjectGroupProjectDependencies;
  ModuleServices    : IOTAModuleServices;
  Services          : IOTAServices;
  DependentProjects : TInterfaceList;
  DontShowAgain     : Boolean;
  AutoClose, ConfigModified: Boolean;
  ActiveProjectFile, ChosenFile: string;
  OwnerFiles        : TArray<string>;

  /// <summary>Makes a project of the group active by its file name, through the one way DDevExtensions does it.
  /// </summary>
  /// <param name="AFileName">The project's file.</param>
  /// <exception cref="System.SysUtils.EInvalidOpException">The project is no longer in the group.</exception>
  procedure Activate( const AFileName: string );
  begin
    if not ProjectActivation.ActivateProjectFile( AFileName ) then
      raise EInvalidOpException.CreateFmt( 'Switch Project for File: %s is no longer in the project group',
        [ AFileName ] );
  end;

begin
  if ( GlobalCompileProgress <> nil ) and GlobalCompileProgress.AskCompileFromDiffProject then
  begin
    ModuleServices  := BorlandIDEServices as IOTAModuleServices;
    Services        := BorlandIDEServices as IOTAServices;
    Module          := ModuleServices.CurrentModule;
    if ( Module <> nil ) and ( Module.OwnerCount > 0 ) then
    begin
      ActiveProject := GetActiveProject;
      Project       := ActiveProject;
      if Project <> nil then
      begin
        Found       := False;
        { Check if one of the module's projects is the active project }
        for I := 0 to Module.OwnerCount - 1 do
        begin
          if Module.Owners[ I ] = Project then
          begin
            Found   := True;
            Break;
          end;
        end;

        { Check if one of the module's projects is in the active project's dependency tree }
        if not Found then
        begin
          if Supports( ModuleServices.GetMainProjectGroup, IOTAProjectGroupProjectDependencies, Dependencies ) then
          begin
            DependentProjects := TInterfaceList.Create;
            try
              { Obtain all projects on which the active project depend }
              CollectDependencies( Dependencies, DependentProjects, Project );
              Found := False;
              for I := 0 to Module.OwnerCount - 1 do
              begin
                { Either the module's project is the active project or it is }
                if DependentProjects.IndexOf( Module.Owners[ I ] ) <> -1 then
                begin
                  Found := True;
                  Break;
                end;
              end;
            finally
              DependentProjects.Free;
            end;
          end;
        end;

        { Ask the user to switch the project }
        if not Found then
        begin
          // Only file names cross the modal dialog's message loop: the IDE may free a project while it is open, so the
          // chosen and the active project are found again by their file names ( ProjectActivation )
          SetLength( OwnerFiles, Module.OwnerCount );
          for I := 0 to Module.OwnerCount - 1 do
            OwnerFiles[ I ] := Module.Owners[ I ].FileName;
          var ModuleFile := Module.FileName;
          ActiveProjectFile := ActiveProject.FileName;
          Module    := nil;
          Project   := nil;
          ActiveProject := nil;
          ConfigModified := False;
          try
            var Choice := TFormSwitchToModuleProject.ShowDialog( ModuleFile, OwnerFiles, ActiveProjectFile, ChosenFile,
              DontShowAgain, GlobalCompileProgress.AskCompileFromDiffProjectTemporary );
            // Before the compile: the answer counts however that one ends
            if DontShowAgain and ( Choice <> mrCancel ) then
            begin
              GlobalCompileProgress.AskCompileFromDiffProject := False;
              ConfigModified := True;
            end;
            case Choice of
              mrYes:
                begin
                  Activate( ChosenFile );
                  if GlobalCompileProgress.AskCompileFromDiffProjectTemporary then
                  begin
                    GlobalCompileProgress.AskCompileFromDiffProjectTemporary := False;
                    ConfigModified := True;
                  end;
                end;
              mrRetry:
                begin
                  Activate( ChosenFile );

                  // Variant -> Boolean via a value comparison; a hard Boolean()
                  // cast can read the wrong value depending on the variant type.
                  AutoClose := Services.GetEnvironmentOptions.Values[ sOptAutoCloseProgressDlg ] = True;
                  { Compile/Build/Check/... the module's project. The active-project
                    restore is in an outer finally so a compile that raises cannot
                    leave the IDE pointing at the wrong active project. }
                  try
                    try
                      if not AutoClose then
                        Services.GetEnvironmentOptions.Values[ sOptAutoCloseProgressDlg ] := True;
                      Result := OrgCallProjectGroupCompileActive( Instance, CompileMode, Wait );
                    finally
                      if not AutoClose then
                        Services.GetEnvironmentOptions.Values[ sOptAutoCloseProgressDlg ] := False;
                    end;
                  finally
                    { Restore the last active project so it is also compiled.  Best effort: a raise here would
                      replace the compile's own exception and result, so a project that left the group during
                      the compile is reported once the message loop runs }
                    if not ProjectActivation.ActivateProjectFile( ActiveProjectFile ) then
                    begin
                      var Lost := ActiveProjectFile;
                      TThread.ForceQueue( nil,
                        procedure
                        begin
                          MessageDlg( Format( 'Switch Project for File could not make %s active again: it is no '
                            + 'longer in the project group.', [ Lost ] ), mtWarning, [ mbOK ], 0 );
                        end );
                    end;
                  end;

                  if not GlobalCompileProgress.AskCompileFromDiffProjectTemporary then
                  begin
                    GlobalCompileProgress.AskCompileFromDiffProjectTemporary := True;
                    ConfigModified := True;
                  end;

                  if not Result then
                    Exit;
                end;
              mrCancel:
                Exit( False );
            // No: the active project is compiled, below
            end;
          finally
            if ConfigModified then
              GlobalCompileProgress.SaveWithoutRaising;
          end;
        end;
      end;
    end;
  end;
  Result            := CallOrgProjectGroupCompileActive( Instance, CompileMode, Wait );
end;

{$IFDEF CPUX86}
procedure HookedProjectGroupCompileActive;
asm
  // Only show the dialog if we are called by TAppBuilder.Compile()
  push eax
  mov eax, [esp+8] // ret-addr
  // Read through the CopyProtection Obfuscation (XE6 Update 1)
  cmp BYTE PTR [eax], $E9  // jmp DwordOffset
  jne @@Simple
  cmp BYTE PTR [eax - 3], $FF // call [ebx+ByteOffset]
  jne @@Simple
  add eax, DWORD PTR [eax + 1]
@@Simple:
  sub eax, 5 // call instruction size
  sub eax, OrgAppBuilderCompile // eax = difference between TAppBuilder.Compile and the return address
  jns @@Compare                 // eax was smaller than TAppBuilder.Compile => use abs()
  neg eax
@@Compare:
  cmp eax, 30                   // We can be called from TAppBuilder.Compile() within 30 bytes
  pop eax

  jb CompileActiveProject
  jmp CallOrgProjectGroupCompileActive
end;
{$ENDIF}

procedure InitPlugin( Unload: Boolean );
// We can't hook into bds.exe because the copy protection will catch us. So we need to go a different
// way than what we used to do in Delphi 2009.
const
  StartCompileSymbol = '@Comprgrs@TProgressForm@StartCompile$qqrv';
  ProjectGroupCompileActiveSymbol = '@Projectgroup@TProjectGroup@CompileActive$qqr21Compintf@TCompileModeo';
var
  Ctx               : TRttiContext;
  MainType          : TRttiType;
  CompileMethod     : TRttiMethod;
  coreideLib        : THandle;
begin
  if not Unload then
  begin
    GlobalCompileProgress := TCompileProgress.Create;
    coreideLib      := GetModuleHandle( coreide_bpl );

    @OrgStartCompile := DbgStrictGetProcAddress( coreideLib, StartCompileSymbol );
    if Assigned( OrgStartCompile ) then
      @OrgCallStartCompile := RedirectOrgCall( @OrgStartCompile, @HookedStartCompile );

{$IFDEF CPUX86}
    // Said on the 32-bit IDE only: the 64-bit one never has the progress bar
    if not Assigned( OrgStartCompile ) then
      NoteInMessages( 'Compile Progress: this IDE does not have the function that starts its compile window, so the window ' +
        'has no progress bar.' );

    // 32-bit only: RedirectOrgCall installs nothing on x64, so the Win64 version of this hook was never reached
    @OrgProjectGroupCompileActive := DbgStrictGetProcAddress( coreideLib, ProjectGroupCompileActiveSymbol );
    if Assigned( OrgProjectGroupCompileActive ) then
      @OrgCallProjectGroupCompileActive := RedirectOrgCall( @OrgProjectGroupCompileActive, @HookedProjectGroupCompileActive );
{$ENDIF CPUX86}

    { Get "TAppBuilder.Compile" method address }
    Ctx             := TRttiContext.Create;
    try
      MainType      := Ctx.GetType( Application.MainForm.ClassInfo );
      if MainType <> nil then
      begin
        CompileMethod := MainType.GetMethod( 'Compile' );
        if CompileMethod <> nil then
          OrgAppBuilderCompile := CompileMethod.CodeAddress;
      end;
    finally
      Ctx.Free;
    end;

{$IFDEF CPUX86}
    // Without either one the question is never asked
    if GlobalCompileProgress.AskCompileFromDiffProject and
      ( not Assigned( OrgProjectGroupCompileActive ) or ( OrgAppBuilderCompile = nil ) ) then
      NoteInMessages( 'Switch Project for File: this IDE does not have the function that compiles the active project where ' +
        'it was expected, so you are not asked to switch.' );
{$ENDIF CPUX86}
  end
  else
  begin
    RestoreOrgCall( @OrgStartCompile, @OrgCallStartCompile );
    RestoreOrgCall( @OrgProjectGroupCompileActive, @OrgCallProjectGroupCompileActive );
    // The setting keeps this hook in place; unloading must not
    SetClearCompilerUnitCacheOtherStates( False, False );
    FreeAndNil( GlobalCompileProgress );
  end;
end;

{ TBuildNotifier }

constructor TBuildNotifier.Create( ACompileProgress: TCompileProgress );
begin
  inherited Create;
  FCompileProgress  := ACompileProgress;
end;

procedure TBuildNotifier.ProjectCompileStarted( const Project: IOTAProject; Mode: TOTACompileMode );
begin
  if Project <> nil then
    FCompileProgress.BuildStatistics.BeginProject( Project.FileName );
end;

procedure TBuildNotifier.ProjectCompileFinished( const Project: IOTAProject; Result: TOTACompileResult );
begin
  FCompileProgress.BuildStatistics.EndProject;
end;

procedure TBuildNotifier.ProjectGroupCompileStarted( Mode: TOTACompileMode );
begin
  FCompileProgress.BuildStarted( Mode );
end;

procedure TBuildNotifier.ProjectGroupCompileFinished( Result: TOTACompileResult );
begin
  FCompileProgress.BuildFinished( Result );
end;

{ TCompileProgress }

constructor TCompileProgress.Create;
var
  MenuItem          : TMenuItem;
begin
  inherited Create( AppDataDirectory + '\CompileProgress.xml', 'CompileProgress' );
  FBuildNotifierIndex := -1; // 0 is another expert's notifier: the destructor must not remove it when Create fails early
  FPasFiles         := TStringList.Create;
  FBuildStatistics  := TBuildStatistics.Create;
  FormNativeProgress := TNativeProgressForm.Create;

  FIDENotifier      := TIDENotifier.Create;
  FIDENotifier.OnAfterCompile := AfterCompile;
  // On the 64-bit IDE HookedStartCompile is not installed; the build notifier's BuildStarted resets FPasFiles and
  // the statistics there, as it does for a background build on the 32-bit IDE.
  FIDENotifier.OnBeforeCompile := BeforeCompile;

  try
    FCompileInterceptorId := GetCompileInterceptorServices.RegisterInterceptor( Self );
    // The DLL catches its own failure and answers with an id that is none; its reason goes to the debug output
    if FCompileInterceptorId <= 0 then
      NoteInMessages( 'DDevExtensions: the compile interceptor refused the registration.  Compile progress and Build ' +
        'Statistics stay empty.' );
  except
    // Only the file progress and the statistics need the DLL; everything else here works without it
    on E: EInterceptorNotFound do
      NoteInMessages( 'DDevExtensions: ' + E.Message + '.  Compile progress and Build Statistics stay empty.' );
  end;
  // Held by a variable over the call, so the notifier cannot be freed before the IDE has its reference
  var BuildNotifier: IOTACompileNotifier := TBuildNotifier.Create( Self );
  FBuildNotifierIndex := ( BorlandIDEServices as IOTACompileServices ).AddNotifier( BuildNotifier );

  // Add Build Statistics menu item under Tools menu
  MenuItem          := FindMenuItem( 'ToolsMenu' );

  if MenuItem <> nil then
  begin
    var StatsItem   := TMenuItem.Create( MenuItem );
    FBuildStatsMenuItem := TInjectedMenuItem.Create( StatsItem );
    StatsItem.Caption := 'Build &Statistics...';
    SetMenuIcon( StatsItem, miBuildStatistics );
    StatsItem.OnClick := BuildStatsMenuItemClick;
    StatsItem.Visible := FEnableBuildStatistics;
    MenuItem.Add( StatsItem );
  end;

end;

destructor TCompileProgress.Destroy;
begin
{$IFDEF CPUX64}
  // Win64 shutdown: each step is independently swallowed + logged so that one
  // failure (typically a partially-torn-down ToolsAPI dispatch into rtl370.bpl)
  // doesn't abort the rest of the destructor.
  try
    FreeAndNil( FBuildStatsMenuItem );
  except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.FBuildStatsMenuItem.Free', E );
  end;
  try
    if FBuildNotifierIndex >= 0 then
      ( BorlandIDEServices as IOTACompileServices ).RemoveNotifier( FBuildNotifierIndex );
  except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.RemoveBuildNotifier', E );
  end;
  try
    TThread.RemoveQueuedEvents( ShowBuildStatisticsDialog );
  except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.RemoveQueuedEvents', E );
  end;
  try
    if FCompileInterceptorId > 0 then
      GetCompileInterceptorServices.UnregisterInterceptor( FCompileInterceptorId );
  except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.UnregisterInterceptor', E );
  end;
  try
  FIDENotifier.Free; except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.FIDENotifier.Free', E );
  end;
  try
  FormNativeProgress.Free; except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.FormNativeProgress.Free', E );
  end;
  // The Build Statistics dialog shows FBuildStatistics and is owned by the IDE's
  // Application: close it before its data goes and before the DLL unloads.
  try
  TFormBuildStatistics.CloseInstance; except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.CloseBuildStatistics', E );
  end;
  try
  FBuildStatistics.Free; except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.FBuildStatistics.Free', E );
  end;
  try
  FPasFiles.Free; except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.FPasFiles.Free', E );
  end;
  try
  inherited Destroy; except on E: Exception do LogWin64UnloadStep( 'TCompileProgress.inherited Destroy', E );
  end;
{$ELSE}
  FreeAndNil( FBuildStatsMenuItem );
  if FBuildNotifierIndex >= 0 then
    ( BorlandIDEServices as IOTACompileServices ).RemoveNotifier( FBuildNotifierIndex );
  TThread.RemoveQueuedEvents( ShowBuildStatisticsDialog );
  if FCompileInterceptorId > 0 then
    GetCompileInterceptorServices.UnregisterInterceptor( FCompileInterceptorId );
  FIDENotifier.Free;
  FormNativeProgress.Free;
  // The Build Statistics dialog shows FBuildStatistics and is owned by the IDE's
  // Application: close it before its data goes and before the DLL unloads.
  TFormBuildStatistics.CloseInstance;
  FBuildStatistics.Free;
  FPasFiles.Free;
  inherited Destroy;
{$ENDIF}
end;

procedure TCompileProgress.Init;
begin
  ReleaseCompilerUnitCache := False;
  ReleaseCompilerUnitCacheHigh := True;
  AutoSaveAfterSuccessfulCompile := False;
  AskCompileFromDiffProject := True;
  AskCompileFromDiffProjectTemporary := True;
  EnableBuildStatistics := True;
  ShowBuildStatisticsAfterCompile := False;
  RunStyleCheckAfterCompile := False; // Off by default

  SetClearCompilerUnitCacheOtherStates( FReleaseCompilerUnitCache, FReleaseCompilerUnitCacheHigh );
end;

procedure TCompileProgress.AfterCompile( const Project: IOTAProject; Succeeded, IsCodeInsight: Boolean );
begin
  if IsCodeInsight then
    Exit;

  if Project <> nil then
    if Succeeded then
      FProjectSucceeded := True
    else
      FProjectFailed := True;

  // A clean leaves the last build's statistics as they are: its findings would be added to them a second time
  if FEnableBuildStatistics and FRunStyleCheckAfterCompile and Succeeded and ( Project <> nil ) and
    ( FBuildMode <> cmOTAClean ) then
  begin
    var OldCursor   := Screen.Cursor;
    Screen.Cursor   := crHourGlass;
    try
      CheckStyle( Project );
    finally
      Screen.Cursor := OldCursor;
    end;
  end;
end;

procedure TCompileProgress.BuildStarted( Mode: TOTACompileMode );
begin
  // A background build does not pass through HookedStartCompile, which clears the list for the others
  TStringList( FPasFiles ).Sorted := False;
  FPasFiles.Clear;
  FBuildMode        := Mode;
  FProjectSucceeded := False;
  FProjectFailed    := False;
  if FEnableBuildStatistics and ( Mode <> cmOTAClean ) then
    FBuildStatistics.BeginBuild;
end;

procedure TCompileProgress.BuildFinished( AResult: TOTACompileResult );
begin
  // Queued: the progress dialog of a foreground build is still up here
  if FBuildStatistics.EndBuild and FShowBuildStatisticsAfterCompile and ( FBuildStatistics.UnitCount > 0 ) then
    TThread.ForceQueue( nil, ShowBuildStatisticsDialog );
  // Once for the build, not once for each project that compiled: a group build saved everything again and again, also
  // when another of its projects had failed
  if AutoSaveAfterSuccessfulCompile and ( FBuildMode not in [ cmOTAClean, cmOTACheck ] ) and ( AResult <> crOTAFailed ) and
    FProjectSucceeded and not FProjectFailed then
    ( BorlandIDEServices as IOTAModuleServices ).SaveAll;
end;

procedure TCompileProgress.SaveWithoutRaising;
begin
  var Problem       := '';
  Configuration.BeginUpdate;
  try
    Save;
  finally
    Problem         := Configuration.EndUpdateReportingFailure;
  end;
  if Problem <> '' then
    NoteInMessages( 'DDevExtensions could not save its settings: ' + Problem + '  Your answer counts until the IDE closes.' );
end;

procedure TCompileProgress.CheckStyle( const Project: IOTAProject );
var
  StyleChecker      : TStyleChecker;
  CheckerViolations : TArray<CodeStyleChecker.TStyleViolation>;
  LocalViolations   : TArray<BuildStatisticsCore.TStyleViolation>;
  I                 : Integer;
begin
  // AfterCompile is an IOTAIDENotifier callback, so a checker/parse failure must never escape
  // into the IDE's post-compile pipeline: the statistics dialog and the Messages view tell it instead.
  // No progress callback: the checker stops a scan that has one once its project is not the active one, which is most
  // projects of a group build.  It takes about two milliseconds a unit.
  try
    StyleChecker    := TStyleChecker.Create;
    try
      if StyleChecker.CheckProject( Project, CheckerViolations, nil ) then
      begin
        // Convert from CodeStyleChecker.TStyleViolation to the statistics' own record
        SetLength( LocalViolations, Length( CheckerViolations ) );
        for I := 0 to High( CheckerViolations ) do
        begin
          LocalViolations[ I ].FileName := CheckerViolations[ I ].FileName;
          LocalViolations[ I ].UnitName := CheckerViolations[ I ].UnitName;
          LocalViolations[ I ].Line := CheckerViolations[ I ].Line;
          LocalViolations[ I ].Column := CheckerViolations[ I ].Column;
          LocalViolations[ I ].Rule := CheckerViolations[ I ].Rule;
          LocalViolations[ I ].Expected := CheckerViolations[ I ].Expected;
          LocalViolations[ I ].Actual := CheckerViolations[ I ].Actual;
          LocalViolations[ I ].Severity := CheckerViolations[ I ].Severity;
          LocalViolations[ I ].Category := CheckerViolations[ I ].Category;
        end;
        FBuildStatistics.AddStyleViolations( LocalViolations );

        // A unit that could not be read is not a unit without issues
        for var Skipped in StyleChecker.SkippedFiles do
        begin
          FBuildStatistics.AddStyleFault( Skipped );
          NoteInMessages( 'Style check after compile left out ' + Skipped );
        end;
      end;
    finally
      StyleChecker.Free;
    end;
  except
    on E: Exception do
    begin
      var Fault     := Format( '%s: %s ( %s )', [ ExtractFileName( Project.FileName ), E.Message, E.ClassName ] );
      FBuildStatistics.AddStyleFault( Fault );
      NoteInMessages( 'Style check after compile failed for ' + Fault );
    end;
  end;
end;

procedure TCompileProgress.BeforeCompile( const Project: IOTAProject;
  IsCodeInsight: Boolean; var Cancel: Boolean );
var
  i                 : Integer;
  Ext               : string;
  FileName          : string;
begin
  // Everything below needs the project (file name, module list); without one there is
  // nothing to track, and an AV here would escape into the IDE's notifier dispatch.
  if ( Project = nil ) then
    Exit;

  if not IsCodeInsight then
  begin

    // BeforeCompile is called multiple times for multiple projects (Delphi 2010+)
    if ProgressBarAvailable and ( FPasFiles.Count = 0 ) then
      FormNativeProgress.ProjectFilesCompiled := 0;

    FPasFiles.Add( ExtractFileName( Project.FileName ) );
    for i := 0 to Project.GetModuleCount - 1 do
    begin
      FileName      := Project.GetModule( i ).FileName;
      Ext           := AnsiLowerCase( ExtractFileExt( FileName ) );
      if Ext = '.pas' then
      begin
        FPasFiles.Add( ExtractFileName( FileName ) );
        FPasFiles.Add( ChangeFileExt( ExtractFileName( FileName ), '.dcu' ) );
        // Add to build statistics for filtering
        if FEnableBuildStatistics then
          FBuildStatistics.AddProjectFile( FileName );
      end;
    end;
    TStringList( FPasFiles ).Sorted := True;
    if ProgressBarAvailable then
      FormNativeProgress.MaxFiles := FPasFiles.Count div 2;
  end;
end;

procedure TCompileProgress.SetAskCompileFromDiffProject( const Value: Boolean );
begin
  if Value <> FAskCompileFromDiffProject then
  begin
    FAskCompileFromDiffProject := Value;
  end;
end;

procedure TCompileProgress.SetReleaseCompilerUnitCache( const Value: Boolean );
begin
  FReleaseCompilerUnitCache := Value;
  SetClearCompilerUnitCacheOtherStates( FReleaseCompilerUnitCache, FReleaseCompilerUnitCacheHigh );
end;

procedure TCompileProgress.SetReleaseCompilerUnitCacheHigh( const Value: Boolean );
begin
  FReleaseCompilerUnitCacheHigh := Value;
  SetClearCompilerUnitCacheOtherStates( FReleaseCompilerUnitCache, FReleaseCompilerUnitCacheHigh );
end;

procedure TCompileProgress.SetEnableBuildStatistics( const Value: Boolean );
begin

  FEnableBuildStatistics := Value;

  if ( FBuildStatsMenuItem <> nil ) and ( FBuildStatsMenuItem.Item <> nil ) then
    FBuildStatsMenuItem.Item.Visible := Value;

end;

procedure TCompileProgress.ShowBuildStatisticsDialog;
begin

  TFormBuildStatistics.Execute( FBuildStatistics );

end;

procedure TCompileProgress.BuildStatsMenuItemClick( Sender: TObject );
begin

  ShowBuildStatisticsDialog;

end;

function TCompileProgress.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Compilation', TFrameOptionPageCompilerProgress, Self );
end;

function TCompileProgress.GetOptions: TCompileInterceptOptions;
begin
  Result            := CIO_INSPECTFILENAMES or CIO_INSPECTCLOSES;
end;

procedure TCompileProgress.CompileProject( ProjectFilename, UnitPaths, SourcePaths, DcuOutputDir: PWideChar;
  IsCodeInsight: Boolean; var Cancel: Boolean );
begin
end;

function TCompileProgress.AlterFile( Filename: PWideChar; Content: PByte; FileDate, FileSize: Integer ): IVirtualStream;
begin
  Result            := nil;
end;

function TCompileProgress.AlterMessage( IsCompilerMessage: Boolean;
  var MsgKind: TMsgKind; var Code: Integer; const Filename: IWideString;
  var Line, Column: Integer; const Msg: IWideString ): Boolean;
begin
  Result            := False;
end;

function TCompileProgress.GetVirtualFile( Filename: PWideChar ): IVirtualStream;
begin
  Result            := nil;
end;

procedure TCompileProgress.InspectFilename( Filename: PWideChar; FileMode: TInspectFileMode );
var
  Index             : Integer;
  SFilename         : string;
  SFullFilename     : string;
  Ext               : string;
begin
  SFullFilename     := Filename;
  SFilename         := ExtractFileName( SFullFilename );
  Ext               := AnsiLowerCase( ExtractFileExt( SFilename ) );

  // Track build statistics for .pas files.  TBuildStatistics is lock-protected, so this
  // also runs when the IDE compiles in the background on its compiler thread.
  if Ext = '.pas' then
    case FileMode of
      ifmOpen:
        FBuildStatistics.FileOpened( SFullFilename );
      ifmClose:
        FBuildStatistics.FileClosed( SFullFilename );
      ifmNotFound:
        FBuildStatistics.FileNotFound( SFullFilename );
    // A file the compiler writes is no unit it compiles
    end;

  if not ProgressBarAvailable or ( FileMode <> ifmOpen ) then
    Exit;

  // FPasFiles and the IDE progress form are main-thread only; a background compile
  // shows no modal progress form, so there is no progress bar to advance.
  if ( GetCurrentThreadId = MainThreadId ) then
  begin
    Index           := FPasFiles.IndexOf( SFilename );
    if Index <> -1 then
    begin
      // The unit's .dcu entry goes with its first opening: the compiler can open a file again, and counting each opening put
      // the bar ahead of the build
      Index         := FPasFiles.IndexOf( ChangeFileExt( SFilename, '.dcu' ) );
      if Index <> -1 then
      begin
        FPasFiles.Delete( Index );
        if FormNativeProgress.Form <> nil then
          FormNativeProgress.ProjectFilesCompiled := FormNativeProgress.ProjectFilesCompiled + 1;
      end;
    end;
  end;
  //OutputDebugString(Filename);
end;

end.

