{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* ExternalModMonitor - Real-time external file modification detection         *}
{* Monitors project directories for file changes and silently refreshes        *}
{* modified modules in the IDE. Inspired by VSoft.ExternalModDetector.         *}
{*                                                                            *}
{******************************************************************************}

unit ExternalModMonitor;

/// <summary>
/// Real-time external file modification detector. Watches the directories of all open
/// projects for changes to source files ( .pas, .inc, .dfm, .dpr, etc. ) and silently
/// refreshes the corresponding modules in the IDE when an external editor saves them,
/// holding changes made during a compile or just after a project is opened until that is over, and
/// saying in Messages which changed files it did not refresh. Inspired by VSoft.ExternalModDetector.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.ExtCtrls, Winapi.ShellAPI, ToolsAPI,
  TreePages, PluginConfig, IDENotifiers, FileWatcher, System.Generics.Collections, System.Generics.Defaults, ModuleData,
  ExternalModMonitorCore, IndexedLifetime;

type
  /// <summary>The folders one watched project contributes to the file watcher.</summary>
  TWatchedProject = class
  public
    /// <summary>Folders this project holds a reference on in the shared folder set.</summary>
    Dirs: TStringList;
    /// <summary>The IDE has said it is closing the project, which the user may still refuse.</summary>
    Closing: Boolean;
    /// <summary>Creates the empty, case-insensitive folder list ( sorted, for a fast IndexOf ).</summary>
    constructor Create;
    /// <summary>Frees the folder list.</summary>
    destructor Destroy; override;
  end;

  /// <summary>Tells whether a build is running.  <c>AfterCompile</c> alone cannot: a compile announced by
  /// <c>BeforeCompile</c> may never start, and then has no end.</summary>
  TBuildWatch = class( TInterfacedObject, IOTACompileNotifier )
  private
    /// <summary>Called when a build starts ( True ) and when it has ended ( False ).</summary>
    FOnBuilding: TProc<Boolean>;
  protected
    { IOTACompileNotifier }
    /// <summary>A project of the build starts compiling; nothing to do.</summary>
    /// <param name="Project">The project.</param>
    /// <param name="Mode">Make, build, check, clean or link.</param>
    procedure ProjectCompileStarted( const Project: IOTAProject; Mode: TOTACompileMode );
    /// <summary>A project of the build is compiled; nothing to do.</summary>
    /// <param name="Project">The project.</param>
    /// <param name="Result">How it ended.</param>
    procedure ProjectCompileFinished( const Project: IOTAProject; Result: TOTACompileResult );
    /// <summary>A build starts, of one project or of a group.</summary>
    /// <param name="Mode">Make, build, check, clean or link.</param>
    procedure ProjectGroupCompileStarted( Mode: TOTACompileMode );
    /// <summary>The build has ended, and every project's <c>AfterCompile</c> has run.</summary>
    /// <param name="Result">How it ended.</param>
    procedure ProjectGroupCompileFinished( Result: TOTACompileResult );
  public
    /// <summary>Creates the notifier; the caller registers it.</summary>
    /// <param name="AOnBuilding">Called when a build starts ( True ) and when it has ended ( False ).</param>
    constructor Create( const AOnBuilding: TProc<Boolean> );
  end;

  /// <summary>
  /// Plug-in configuration object that owns the External Mod Monitor feature, the file
  /// watcher and the IDE notifiers used to detect and apply external changes.
  /// </summary>
  TExternalModMonitorConfig = class( TPluginConfig )
  private
    /// <summary>Backing field for Active.</summary>
    FActive: Boolean;
    /// <summary>Backing field for DebounceMs.</summary>
    FDebounceMs: Integer;
    /// <summary>Backing field for ProjectLoadGraceMs.</summary>
    FProjectLoadGraceMs: Integer;
    /// <summary>Backing field for MonitoredExtensions ( semicolon-separated list ).</summary>
    FMonitoredExtensions: string;
    /// <summary>Backing field for ShowNotifications.</summary>
    FShowNotifications: Boolean;
    /// <summary>IDE notifier delivering file and compile callbacks.</summary>
    FIDENotifier: TIDENotifier;
    /// <summary>The build notifier's registration with the IDE.</summary>
    FBuildWatch: TIndexedLifetime;
    /// <summary>A build is running.</summary>
    FBuilding: Boolean;
    /// <summary>Underlying directory-change watcher.</summary>
    FFileWatcher: TFileWatcher;
    /// <summary>Timer used to debounce a burst of file change notifications.</summary>
    FDebounceTimer: TTimer;
    /// <summary>Timer used to remove the tray notification icon after a delay.</summary>
    FNotifyCleanupTimer: TTimer;
    /// <summary>Native shell notify-icon record reused between notifications.</summary>
    FNotifyIconData: TNotifyIconData;
    /// <summary>
    /// Hidden window that owns the tray icon: an icon is identified by window and id, so one of our own cannot
    /// collide with another plug-in's icon on Application.Handle.
    /// </summary>
    FNotifyWnd: HWND;
    /// <summary>The changed files waiting for the debounce timer, the end of a compile or of a project's opening.</summary>
    FQueue: TExternalChangeQueue;
    /// <summary>Lower-cased extensions parsed from MonitoredExtensions for fast lookup.</summary>
    FExtensionSet: TStringList;
    /// <summary>
    /// Watched projects, keyed by <see cref="ProjectKey"/> ( full project file name, with a
    /// .dpr/.dpk mapped to its .dproj ), each with the folders it contributes.
    /// </summary>
    FWatchedProjects: TObjectDictionary<string, TWatchedProject>;
    /// <summary>
    /// Folder -> number of watched projects using it.  A folder is handed to the file watcher
    /// once, however many projects share it, so each folder costs a single watch handle.
    /// </summary>
    FWatchedDirs: TDictionary<string, Integer>;
    /// <summary>
    /// Periodically re-synchronises the watch set with the open projects: picks up projects
    /// and unit folders added since the last scan; a safety net for any project whose open the IDE file
    /// notifier did not report ( one already open when the plug-in loaded ).
    /// </summary>
    FProjectScanTimer: TTimer;
    /// <summary>Module-save notifier: files the IDE itself just saved are not reported as external changes.</summary>
    FModuleNotifier: TModuleDataNotifier;
    /// <summary>
    /// File name -> the file's last-write time just after the IDE saved it.  A change notification
    /// while the file still has that time ( within ten seconds ) is the IDE's own write; any other
    /// time is an external one.
    /// </summary>
    FRecentSaves: TDictionary<string, TIdeSavedFile>;
    /// <summary>
    /// Slow-drive folder or root -> the tick before which it is not probed again, shared by every project.  A
    /// missing folder on a reachable share is listed itself; when the share root does not answer either, the
    /// root is listed, so a dead share costs two probes per <c>SlowRetryMs</c> however many folders and projects
    /// use it ( review 2026-12-10, paths L3 and its review ).
    /// </summary>
    FSlowRetry: TDictionary<string, UInt64>;
    /// <summary>The missing folders the scan under way has probed: several projects can name one.  Empty between scans, so
    /// a folder made since is found by the next.</summary>
    FMissingInScan: TStringList;
    /// <summary>A scan of the open projects is under way.</summary>
    FScanning: Boolean;

    /// <summary>Re-parses MonitoredExtensions into FExtensionSet.</summary>
    procedure RebuildExtensionSet;
    /// <summary>Stores the extension list and re-parses it, so an options change applies at once.</summary>
    /// <param name="Value">The semicolon-separated extension list.</param>
    procedure SetMonitoredExtensions( const Value: string );
    /// <summary>Tells whether a file is a project or project-group file ( .dproj, .dpr, .dpk, .groupproj ).</summary>
    /// <param name="FileName">The file name to test.</param>
    /// <returns>True for a project or project-group file.</returns>
    class function IsProjectFile( const FileName: string ): Boolean; static;
    /// <summary>
    /// Watches the folder of the supplied project and the folder of every unit in it.  A project
    /// seen for the first time starts the grace period; for a project already watched the
    /// folders not yet watched are added, and those it has no unit in any more are released.
    /// </summary>
    /// <param name="ProjectFileName">Full path to the project file ( .dproj, .dpr, .dpk or .groupproj ).</param>
    procedure StartWatchingProject( const ProjectFileName: string );
    /// <summary>Marks a project as closing.  The user may still refuse, so its folders stay watched until a scan, soon
    /// after, finds it closed.</summary>
    /// <param name="ProjectFileName">Full path to the project file being closed.</param>
    procedure ProjectClosing( const ProjectFileName: string );
    /// <summary>
    /// Brings the watch set in line with the projects open in the IDE: watches every open
    /// project (and group member) and stops watching projects that are no longer open.
    /// </summary>
    procedure ScanAndWatchOpenProjects;
    /// <summary>Project-scan timer callback; re-synchronises the watch set while monitoring is active.</summary>
    /// <param name="Sender">The scan timer.</param>
    procedure HandleProjectScanTimer( Sender: TObject );
    /// <summary>Records the files of a module the IDE has just saved, so the resulting change event is ignored.</summary>
    /// <param name="Data">The saved module.</param>
    procedure HandleModuleAfterSave( Data: TModuleData );
    /// <summary>
    /// Returns the dictionary key for a project file: its full file name, except that a .dpr or
    /// .dpk maps to the .dproj of the same name ( one project ), so Foo.dpr, Foo.dpk and
    /// Foo.groupproj in one folder never share a key by accident.
    /// </summary>
    /// <param name="ProjectFileName">Project file name.</param>
    /// <returns>The key used in FWatchedProjects.</returns>
    function ProjectKey( const ProjectFileName: string ): string;
    /// <summary>Adds a reference on a folder; hands it to the file watcher on the first reference.</summary>
    /// <param name="ADir">Folder to watch.</param>
    procedure AcquireDir( const ADir: string );
    /// <summary>Drops a reference on a folder; removes it from the file watcher on the last one.</summary>
    /// <param name="ADir">Folder no longer needed by a project.</param>
    procedure ReleaseDir( const ADir: string );
    /// <summary>Releases every folder of the project with the given key and forgets the project.</summary>
    /// <param name="AKey">Key in FWatchedProjects.</param>
    procedure ForgetProject( const AKey: string );
    /// <summary>IDE file-notification callback; tracks project open / close to add or remove watches.</summary>
    /// <param name="NotifyCode">Type of file notification.</param>
    /// <param name="FileName">File name the notification refers to.</param>
    /// <param name="Cancel">May be set to True to cancel the action ( unused here ).</param>
    procedure HandleFileNotification( NotifyCode: TOTAFileNotification;
      const FileName: string; var Cancel: Boolean );
    /// <summary>
    /// BeforeCompile callback; changes to source files are held from here until the build ends ( and changes to
    /// project files, which the build itself may write, are only reported ).
    /// </summary>
    /// <param name="Project">The project about to be compiled.</param>
    /// <param name="IsCodeInsight">True when the compile is for Code Insight.</param>
    /// <param name="Cancel">Set True to cancel the compile; left unchanged.</param>
    procedure HandleBeforeCompile( const Project: IOTAProject;
      IsCodeInsight: Boolean; var Cancel: Boolean );
    /// <summary>A build has started or ended; the end releases the held changes, whatever became of the build.</summary>
    /// <param name="ABuilding">True when it started.</param>
    procedure SetBuilding( ABuilding: Boolean );
    /// <summary>A dialog is open, or the IDE's main window is disabled as it is under one.</summary>
    /// <returns>True while modules must not be touched.</returns>
    function DialogOpen: Boolean;
    /// <summary>AfterCompile callback; processes the changes held during the build.</summary>
    /// <param name="Project">The project that was compiled.</param>
    /// <param name="Succeeded">True when the compile succeeded.</param>
    /// <param name="IsCodeInsight">True when the compile was for Code Insight.</param>
    procedure HandleAfterCompile( const Project: IOTAProject;
      Succeeded: Boolean; IsCodeInsight: Boolean );
    /// <summary>File-watcher callback ( on the main thread ); queues the file for refresh and resets the debounce timer.</summary>
    /// <param name="FileName">File reported as changed.</param>
    procedure HandleFileChanged( const FileName: string );
    /// <summary>Queues a changed file, unless it is not monitored or the change is the IDE's own save.</summary>
    /// <param name="FileName">The file.</param>
    /// <param name="Certain">Windows named the file; False when only its folder is known to have changed.</param>
    procedure QueueChange( const FileName: string; Certain: Boolean );
    /// <summary>Sets the debounce timer for the queued files; off when there are none or a compile holds them.</summary>
    procedure ArmDebounceTimer;
    /// <summary>
    /// File-watcher callback ( on the main thread ) for a directory whose changes overflowed the
    /// notification buffer: every open module file in it is treated as changed.  The refresh that
    /// follows is unforced, so the IDE reloads only those whose time really moved.
    /// </summary>
    /// <param name="Directory">The directory, with its trailing separator.</param>
    procedure HandleOverflow( const Directory: string );
    /// <summary>
    /// Debounce-timer callback; refreshes the modules of the queued files.  One that has unsaved changes, or cannot be
    /// refreshed, is left alone and named in Messages.
    /// </summary>
    /// <param name="Sender">The debounce timer.</param>
    procedure HandleDebounceTimer( Sender: TObject );

    /// <summary>Returns True when FileName has an extension on the monitored list.</summary>
    /// <param name="FileName">File name to test; the extension is compared case-insensitively.</param>
    /// <returns>True when the extension is in the monitored set.</returns>
    function IsMonitoredExtension( const FileName: string ): Boolean;
    /// <summary>Why a module must not be refreshed: an editor of it ( source, form designer or project ) has unsaved
    /// changes, or the IDE could not tell.</summary>
    /// <param name="Module">The module about to be refreshed.</param>
    /// <returns>The reason, to follow "was not reloaded, "; empty when it can be refreshed.</returns>
    function ReasonNotToReload( const Module: IOTAModule ): string;
    /// <summary>Names in Messages each file that was deleted on disk, has not come back, and is still open.</summary>
    procedure ReportDeletedFiles;
    /// <summary>The text of the source editor a file is open in.</summary>
    /// <param name="Module">The file's module.</param>
    /// <param name="FileName">The file.</param>
    /// <param name="Text">The text, UTF-8 encoded.</param>
    /// <returns>False when the module has no source editor for it ( a form or project file ).</returns>
    function SourceTextOf( const Module: IOTAModule; const FileName: string; out Text: UTF8String ): Boolean;
    /// <summary>Displays a Windows shell balloon listing the files that were refreshed.</summary>
    /// <param name="RefreshedFiles">List of file names just refreshed.</param>
    procedure ShowBalloonNotification( RefreshedFiles: TStringList );
    /// <summary>Removes the tray notification icon when the cleanup timer fires.</summary>
    /// <param name="Sender">The cleanup timer.</param>
    procedure HandleNotifyCleanup( Sender: TObject );
    /// <summary>Window procedure of <see cref="FNotifyWnd"/>: everything goes to DefWindowProc.</summary>
    /// <param name="Message">The message.</param>
    procedure NotifyWndProc( var Message: TMessage );
    /// <summary>Sets DebounceMs; a value under 50 ( a TTimer with Interval 0 never fires ) becomes the default 200.</summary>
    /// <param name="Value">The requested debounce window in milliseconds.</param>
    procedure SetDebounceMs( const Value: Integer );
    /// <summary>Sets ProjectLoadGraceMs; a negative value becomes 0 ( it would otherwise wrap to a grace without end ).</summary>
    /// <param name="Value">The requested grace period in milliseconds.</param>
    procedure SetProjectLoadGraceMs( const Value: Integer );
  protected
    /// <summary>Sets default values for newly created configurations.</summary>
    procedure Init; override;
    /// <summary>Returns the options-tree page used to edit this plug-in's settings.</summary>
    /// <returns>The options page node for this feature.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Constructs the configuration, the file watcher, the timers and the IDE notifier.</summary>
    constructor Create;
    /// <summary>Stops watching, removes any tray icon, releases timers and notifiers.</summary>
    destructor Destroy; override;
    /// <summary>Syncs the runtime watch set to the current <see cref="Active"/> flag; call after toggling Active at runtime.</summary>
    procedure ApplyActiveState;
  published
    /// <summary>Master switch that enables or disables external file monitoring.</summary>
    property Active: Boolean read FActive write FActive;
    /// <summary>Debounce window in milliseconds; multiple changes within this period trigger a single refresh pass.</summary>
    property DebounceMs: Integer read FDebounceMs write SetDebounceMs;
    /// <summary>Semicolon-separated list of file extensions to monitor ( e.g. ".pas;.inc;.dfm" ).</summary>
    property MonitoredExtensions: string read FMonitoredExtensions write SetMonitoredExtensions;
    /// <summary>When True a tray balloon is shown listing the refreshed files.</summary>
    property ShowNotifications: Boolean read FShowNotifications write FShowNotifications;
    /// <summary>Grace period in milliseconds after a project is loaded during which file changes are held.</summary>
    property ProjectLoadGraceMs: Integer read FProjectLoadGraceMs write SetProjectLoadGraceMs;
  end;

/// <summary>
/// Initialises or shuts down the External Mod Monitor plug-in by creating or freeing
/// the global TExternalModMonitorConfig instance.
/// </summary>
/// <param name="Unload">False to load the plug-in, True to unload it.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Vcl.Forms, Main, ToolsAPIHelpers, IDEModules, FrmeOptionPageExternalModMonitor;

const
  /// <summary>How often the open projects are looked at, in milliseconds.</summary>
  cScanMs           = 5000;
  /// <summary>How long a deleted file is given to be written again, in milliseconds.</summary>
  cDeletedSettleMs  = 3000;
  /// <summary>How soon after a project is said to be closing it is looked whether it has, in milliseconds.</summary>
  cClosingScanMs    = 100;

var
  ExternalModMonitorConfig: TExternalModMonitorConfig;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    ExternalModMonitorConfig := TExternalModMonitorConfig.Create
  else
    FreeAndNil( ExternalModMonitorConfig );

end;

/// <summary>Creates a list of folders or files, each held once, case ignored; sorted, for a fast IndexOf.</summary>
/// <returns>The empty list, owned by the caller.</returns>
function CreateNameList: TStringList;
begin

  Result            := TStringList.Create( dupIgnore, True, False );

end;

{ TWatchedProject }

constructor TWatchedProject.Create;
begin

  inherited Create;
  Dirs              := CreateNameList;

end;

destructor TWatchedProject.Destroy;
begin

  Dirs.Free;
  inherited Destroy;

end;

{ TBuildWatch }

constructor TBuildWatch.Create( const AOnBuilding: TProc<Boolean> );
begin

  inherited Create;
  FOnBuilding       := AOnBuilding;

end;

procedure TBuildWatch.ProjectCompileStarted( const Project: IOTAProject; Mode: TOTACompileMode );
begin
end;

procedure TBuildWatch.ProjectCompileFinished( const Project: IOTAProject; Result: TOTACompileResult );
begin
end;

procedure TBuildWatch.ProjectGroupCompileStarted( Mode: TOTACompileMode );
begin

  FOnBuilding( True );

end;

procedure TBuildWatch.ProjectGroupCompileFinished( Result: TOTACompileResult );
begin

  FOnBuilding( False );

end;

{ TExternalModMonitorConfig }

constructor TExternalModMonitorConfig.Create;
begin

  FQueue            := TExternalChangeQueue.Create;

  FExtensionSet     := TStringList.Create;
  FExtensionSet.Sorted := True;
  FExtensionSet.Duplicates := dupIgnore;
  FExtensionSet.CaseSensitive := False;

  FWatchedProjects  := TObjectDictionary<string, TWatchedProject>.Create( [ doOwnsValues ],
    TIStringComparer.Ordinal );
  FWatchedDirs      := TDictionary<string, Integer>.Create( TIStringComparer.Ordinal );
  FRecentSaves      := TDictionary<string, TIdeSavedFile>.Create( TIStringComparer.Ordinal );
  FSlowRetry        := TDictionary<string, UInt64>.Create( TIStringComparer.Ordinal );
  FMissingInScan    := CreateNameList;

  FFileWatcher      := TFileWatcher.Create;
  FFileWatcher.OnFileChanged := HandleFileChanged;
  FFileWatcher.OnOverflow := HandleOverflow;

  FModuleNotifier   := TModuleDataNotifier.Create;
  FModuleNotifier.AfterSave := HandleModuleAfterSave;

  FProjectScanTimer := TTimer.Create( nil );
  FProjectScanTimer.Enabled := False;
  FProjectScanTimer.Interval := cScanMs;
  FProjectScanTimer.OnTimer := HandleProjectScanTimer;

  FDebounceTimer    := TTimer.Create( nil );
  FDebounceTimer.Enabled := False;
  FDebounceTimer.OnTimer := HandleDebounceTimer;

  FNotifyCleanupTimer := TTimer.Create( nil );
  FNotifyCleanupTimer.Enabled := False;
  FNotifyCleanupTimer.Interval := 8000;
  FNotifyCleanupTimer.OnTimer := HandleNotifyCleanup;

  FNotifyWnd        := AllocateHWnd( NotifyWndProc );

  FIDENotifier      := TIDENotifier.Create;
  FIDENotifier.OnFileNotification := HandleFileNotification;
  FIDENotifier.OnBeforeCompile := HandleBeforeCompile;
  FIDENotifier.OnAfterCompile := HandleAfterCompile;

  // Held by a variable over the call, so the notifier cannot be freed before the IDE has its reference
  var BuildWatch    : IOTACompileNotifier := TBuildWatch.Create( SetBuilding );
  FBuildWatch       := TIndexedLifetime.Create( BuildWatch, ( BorlandIDEServices as IOTACompileServices ).AddNotifier( BuildWatch ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTACompileServices ).RemoveNotifier( AIndex );
    end );

  inherited Create( AppDataDirectory + '\ExternalModMonitor.xml', 'ExternalModMonitor' );

  FDebounceTimer.Interval := FDebounceMs;
  RebuildExtensionSet;

  { Watch any projects already open when plugin loads }
  if FActive then
    ScanAndWatchOpenProjects;
  FProjectScanTimer.Enabled := FActive;

end;

destructor TExternalModMonitorConfig.Destroy;
begin

  // The constructor may have failed before it made these two: nil and 0 then
  FProjectScanTimer.Free;
  if FFileWatcher <> nil then
    FFileWatcher.ClearWatches;
  TIndexedLifetime.ReleaseAndNil( FBuildWatch );
  // Remove any lingering tray icon
  Shell_NotifyIcon( NIM_DELETE, @FNotifyIconData );
  FIDENotifier.Free;
  FModuleNotifier.Free;
  FNotifyCleanupTimer.Free;
  if FNotifyWnd <> 0 then
    DeallocateHWnd( FNotifyWnd );
  FDebounceTimer.Free;
  FFileWatcher.Free;
  FQueue.Free;
  FExtensionSet.Free;
  FWatchedProjects.Free;
  FWatchedDirs.Free;
  FRecentSaves.Free;
  FMissingInScan.Free;
  FSlowRetry.Free;

  inherited Destroy;

end;

procedure TExternalModMonitorConfig.Init;
begin

  inherited Init;
  FActive           := True;
  FDebounceMs       := 200;
  FMonitoredExtensions := '.pas;.inc;.dfm;.dpr;.dproj;.dpk';
  FShowNotifications := True;
  FProjectLoadGraceMs := 3000;

end;

function TExternalModMonitorConfig.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( 'External Mod Monitor',
    TFrameOptionPageExternalModMonitor, Self );

end;

procedure TExternalModMonitorConfig.RebuildExtensionSet;
begin

  FExtensionSet.Clear;
  FExtensionSet.AddStrings( ParseExtensionList( FMonitoredExtensions ) );

end;

class function TExternalModMonitorConfig.IsProjectFile( const FileName: string ): Boolean;
begin

  var Ext           := ExtractFileExt( FileName );
  Result            := SameText( Ext, '.dproj' ) or SameText( Ext, '.dpk' ) or SameText( Ext, '.dpr' ) or
    SameText( Ext, '.groupproj' );

end;

procedure TExternalModMonitorConfig.SetMonitoredExtensions( const Value: string );
begin

  // The options page sets this and saves; the set was rebuilt only in the constructor,
  // so a changed list took effect only after an IDE restart ( review 2026-12-10, paths M1 ).
  FMonitoredExtensions := Value;
  RebuildExtensionSet;

end;

function TExternalModMonitorConfig.IsMonitoredExtension( const FileName: string ): Boolean;
begin

  Result            := FExtensionSet.IndexOf( LowerCase( ExtractFileExt( FileName ) ) ) >= 0;

end;

function TExternalModMonitorConfig.ProjectKey( const ProjectFileName: string ): string;
begin

  Result            := ExpandFileName( ProjectFileName );
  // .dpr/.dpk and .dproj are two files of one project: one key.
  if SameText( ExtractFileExt( Result ), '.dpr' ) or SameText( ExtractFileExt( Result ), '.dpk' ) then
    Result          := ChangeFileExt( Result, '.dproj' );

end;

procedure TExternalModMonitorConfig.AcquireDir( const ADir: string );
var
  RefCount          : Integer;
begin

  if ( FWatchedDirs.TryGetValue( ADir, RefCount ) ) then
    FWatchedDirs[ ADir ] := RefCount + 1
  else
  begin
    FWatchedDirs.Add( ADir, 1 );
    FFileWatcher.AddWatch( ADir );
  end;

end;

procedure TExternalModMonitorConfig.ReleaseDir( const ADir: string );
var
  RefCount          : Integer;
begin

  if ( FWatchedDirs.TryGetValue( ADir, RefCount ) ) then
  begin
    if ( RefCount > 1 ) then
      FWatchedDirs[ ADir ] := RefCount - 1
    else
    begin
      FWatchedDirs.Remove( ADir );
      FFileWatcher.RemoveWatch( ADir );
    end;
  end;

end;

procedure TExternalModMonitorConfig.ForgetProject( const AKey: string );
var
  Watched           : TWatchedProject;
begin

  if ( FWatchedProjects.TryGetValue( AKey, Watched ) ) then
  begin
    for var Dir in Watched.Dirs do
      ReleaseDir( Dir );
    FWatchedProjects.Remove( AKey );
  end;

end;

const
  /// <summary>Milliseconds before a missing folder on a slow drive ( or its dead root ) is probed again.</summary>
  SlowRetryMs       = 5 * 60 * 1000;

/// <summary>
/// True for a folder where a probe can block for seconds: a UNC path, a mapped network drive, a removable or
/// optical drive ( no media ), or a drive that does not exist.  A local junction to a share is not recognised.
/// </summary>
/// <param name="ADir">An absolute folder name.</param>
/// <returns>True when the folder is not on a fixed or RAM drive.</returns>
function IsSlowDir( const ADir: string ): Boolean;
begin
  if ADir.StartsWith( '\\' ) then
    Exit( True );
  var Drive         := ExtractFileDrive( ADir );
  if Drive = '' then
    Exit( False );
  Result            := GetDriveType( PChar( IncludeTrailingPathDelimiter( Drive ) ) ) not in [ DRIVE_FIXED, DRIVE_RAMDISK ];
end;

/// <summary>True while ADir is held back from probing by an unexpired entry in ARetry.</summary>
/// <param name="ARetry">Folder or root -> the tick before which it is not probed.</param>
/// <param name="ADir">The folder or root.</param>
/// <returns>True when ADir is listed and its tick has not come.</returns>
function RetryPending( ARetry: TDictionary<string, UInt64>; const ADir: string ): Boolean;
begin
  var RetryTick     : UInt64;
  Result            := ARetry.TryGetValue( ADir, RetryTick ) and ( GetTickCount64 < RetryTick );
end;

procedure TExternalModMonitorConfig.StartWatchingProject( const ProjectFileName: string );
var
  Watched           : TWatchedProject;
  Project           : IOTAProject;

  procedure AddDir( const ADir: string );
  begin
    // A folder already used is not touched again.  A missing local folder is probed once every scan ( about ten
    // microseconds ), so one created after the project opened is picked up.  On a slow drive a missing folder,
    // or its whole root when that does not answer either, waits SlowRetryMs ( FSlowRetry ).
    if ( ADir = '' ) or ( Watched.Dirs.IndexOf( ADir ) >= 0 ) or ( FMissingInScan.IndexOf( ADir ) >= 0 ) then
      Exit;
    var Watch       := FWatchedDirs.ContainsKey( ADir );
    if not Watch then
    begin
      var Slow      := IsSlowDir( ADir );
      var Root      := ExtractFileDrive( ADir );
      if Slow and ( RetryPending( FSlowRetry, Root ) or RetryPending( FSlowRetry, ADir ) ) then
        Exit;
      Watch         := DirectoryExists( ADir );
      if Watch then
        FSlowRetry.Remove( ADir )
      else if Slow then
        if DirectoryExists( IncludeTrailingPathDelimiter( Root ) ) then
          FSlowRetry.AddOrSetValue( ADir, GetTickCount64 + SlowRetryMs )
        else
          FSlowRetry.AddOrSetValue( Root, GetTickCount64 + SlowRetryMs );
    end;
    if Watch then
    begin
      Watched.Dirs.Add( ADir );
      AcquireDir( ADir );
    end
    else if FScanning then
      FMissingInScan.Add( ADir );
  end;

begin

  if ( ExtractFileDir( ProjectFileName ) = '' ) then
    Exit;

  var Key           := ProjectKey( ProjectFileName );
  if ( not FWatchedProjects.TryGetValue( Key, Watched ) ) then
  begin
    Watched         := TWatchedProject.Create;
    FWatchedProjects.Add( Key, Watched );
    FQueue.ProjectOpened( GetTickCount64, UInt64( FProjectLoadGraceMs ) );
  end;

  var Used          := CreateNameList;
  try
    Used.Add( ExcludeTrailingPathDelimiter( ExtractFileDir( Key ) ) );

    // Units commonly live outside the project folder ( ..\Source, sub-folders ); watch the
    // folder of every unit so their external changes are seen too.  A folder shared by
    // several projects is handed to the file watcher once ( see AcquireDir ).
    // Every unit is asked for at every scan: one taken out and one added leave the count as it was.
    var UnitsKnown  := Supports( FindOpenModule( ProjectFileName ), IOTAProject, Project );
    if UnitsKnown then
      for var I := 0 to Project.GetModuleCount - 1 do
        Used.Add( ExcludeTrailingPathDelimiter( ExtractFileDir( Project.GetModule( I ).FileName ) ) );
    for var Folder in Used do
      AddDir( Folder );

    // A project that could not be asked for its units keeps its folders.  One that is only out of reach is still used
    if UnitsKnown then
      for var Folder in FoldersNoLongerUsed( Watched.Dirs, Used ) do
      begin
        Watched.Dirs.Delete( Watched.Dirs.IndexOf( Folder ) );
        ReleaseDir( Folder );
      end;
  finally
    Used.Free;
  end;

end;

procedure TExternalModMonitorConfig.ProjectClosing( const ProjectFileName: string );
var
  Watched           : TWatchedProject;
begin

  if not FWatchedProjects.TryGetValue( ProjectKey( ProjectFileName ), Watched ) then
    Exit;
  Watched.Closing   := True;
  FProjectScanTimer.Interval := cClosingScanMs;

end;

procedure TExternalModMonitorConfig.ApplyActiveState;
begin

  // Keep the live watch set in step with the persisted Active flag: on enable,
  // pick up projects already open; on disable, drop all watches and the tray icon
  // (otherwise the background thread and directory handles linger until restart).
  FProjectScanTimer.Enabled := FActive;
  if FActive then
    ScanAndWatchOpenProjects
  else
  begin
    FFileWatcher.ClearWatches;
    FWatchedProjects.Clear;
    FWatchedDirs.Clear;
    // Changes held for a refresh ( a debounce, or a compile in progress ) are dropped:
    // switched off means no refresh at all.
    FDebounceTimer.Enabled := False;
    FQueue.Clear;
    // Switched off, no save is tracked ( HandleModuleAfterSave ) and the pruning scan timer stops.
    FRecentSaves.Clear;
    FSlowRetry.Clear;
    Shell_NotifyIcon( NIM_DELETE, @FNotifyIconData );
  end;

end;

procedure TExternalModMonitorConfig.ScanAndWatchOpenProjects;
var
  ProjectGroup      : IOTAProjectGroup;
  ModuleServices    : IOTAModuleServices;
  I                 : Integer;
  OpenKeys          : TStringList;
  Module            : IOTAModule;

  procedure Watch( const AFileName: string );
  begin
    if ( ExtractFileDir( AFileName ) = '' ) then
      Exit;
    var Key         := ProjectKey( AFileName );
    OpenKeys.Add( Key );
    StartWatchingProject( AFileName );
    // Still open, and nothing is being asked: the close was refused
    var Watched     : TWatchedProject;
    if FWatchedProjects.TryGetValue( Key, Watched ) and Watched.Closing and not DialogOpen then
      Watched.Closing := False;
  end;

begin

  if not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) then
    Exit;

  OpenKeys          := CreateNameList;
  FScanning         := True;
  try
    for I := 0 to ModuleServices.ModuleCount - 1 do
    begin
      Module        := ModuleServices.Modules[ I ];
      if Supports( Module, IOTAProjectGroup, ProjectGroup ) then
      begin
        // Watch every project in the group explicitly. Relying on each project's
        // ofnProjectDesktopLoad is not enough: that notifier may not fire for
        // projects already open at plugin load.
        Watch( Module.FileName );
        for var GroupProject in GroupProjects( ProjectGroup ) do
          Watch( GroupProject.FileName );
      end
      else if Supports( Module, IOTAProject ) then
        Watch( Module.FileName );
    end;

    // Drop projects that are no longer open (closed without a notification).
    for var Key in FWatchedProjects.Keys.ToArray do
      if ( OpenKeys.IndexOf( Key ) < 0 ) then
        ForgetProject( Key );
  finally
    FScanning       := False;
    FMissingInScan.Clear;
    OpenKeys.Free;
  end;

end;

procedure TExternalModMonitorConfig.HandleProjectScanTimer( Sender: TObject );
begin

  // Shorter after a project was said to be closing ( ProjectClosing )
  var bClosing      := FProjectScanTimer.Interval <> cScanMs;
  if bClosing then
    FProjectScanTimer.Interval := cScanMs
  else if FQueue.GiveUpCompile( FBuilding or DialogOpen or
    ( BorlandIDEServices as IOTACompileServices ).IsBackgroundCompileActive ) then
    ArmDebounceTimer;

  // A save stamp is matched only within its life; one whose change notification never came is dropped here,
  // or the list would grow for the whole IDE session.
  var NowTick       := GetTickCount64;
  var Expired       : TArray<string> := [ ];
  for var Pair in FRecentSaves do
    if NowTick >= Pair.Value.UntilTick then
      Expired       := Expired + [ Pair.Key ];
  for var Key in Expired do
    FRecentSaves.Remove( Key );

  if FActive and not DialogOpen then
    ReportDeletedFiles;

  // While the question about saving is up nothing has closed yet
  if FActive and not ( bClosing and DialogOpen ) then
    ScanAndWatchOpenProjects;

  // Still being closed ( a question is up ): look again soon, or its folders stay held after it has gone
  for var Watched in FWatchedProjects.Values do
    if Watched.Closing then
      FProjectScanTimer.Interval := cClosingScanMs;

end;

procedure TExternalModMonitorConfig.HandleModuleAfterSave( Data: TModuleData );

  procedure Stamp( const ASavedName: string );
  begin
    var Saved       : TIdeSavedFile;
    if FileAge( ASavedName, Saved.WriteTime ) then
    begin
      Saved.UntilTick := GetTickCount64 + 10000;
      FRecentSaves.AddOrSetValue( ASavedName, Saved );
    end
    else
      FRecentSaves.Remove( ASavedName );
  end;

begin

  if ( not FActive ) or ( not Assigned( Data ) ) or ( not Assigned( Data.Module ) ) then
    Exit;

  // Remember each file's write time as the IDE left it.  The change notification for this
  // write arrives later ( queued to the main thread ) and is recognised by that time; a write
  // by anything else changes the time and counts as external, however soon it comes.  A blind
  // two-second window dropped such writes for good ( review 2026-12-10, paths M3 ).  The stamp
  // is trusted for ten seconds only: a network share can report a cached write time for about
  // that long, and a later notification with the same time is then refreshed ( harmless: the
  // buffer is unmodified and the disk text is the same ).
  // The module's own file too: a project's .dproj may have no editor of its own, and its save would then be taken for
  // a change from outside.
  Stamp( Data.Module.FileName );
  for var I := 0 to Data.Module.ModuleFileCount - 1 do
  begin
    var Editor      := Data.Module.ModuleFileEditors[ I ];
    if Editor <> nil then
      Stamp( Editor.FileName );
  end;

end;

procedure TExternalModMonitorConfig.HandleFileNotification(
  NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean );
begin

  if not FActive then
    Exit;

  // Every other notification says nothing about which projects are open
  case NotifyCode of
    ofnFileOpened,
      ofnProjectDesktopLoad:
      begin
        if IsProjectFile( FileName ) then
        begin
          // Closed and opened again before a scan noticed: a new project, with the grace period of one
          var Watched : TWatchedProject;
          var Key   := ProjectKey( FileName );
          if FWatchedProjects.TryGetValue( Key, Watched ) and Watched.Closing then
            ForgetProject( Key );
          StartWatchingProject( FileName );
        end;
      end;

    ofnFileClosing:
      begin
        if IsProjectFile( FileName ) then
          ProjectClosing( FileName );
      end;
  end;

end;

procedure TExternalModMonitorConfig.HandleBeforeCompile(
  const Project: IOTAProject; IsCodeInsight: Boolean; var Cancel: Boolean );
begin

  // One another plug-in has already cancelled is no compile, and may never be reported as ended
  if ( not IsCodeInsight ) and ( not Cancel ) then
    FQueue.Compiling := True;

end;

procedure TExternalModMonitorConfig.HandleAfterCompile(
  const Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean );
begin

  if not IsCodeInsight then
  begin
    FQueue.Compiling := False;
    // Changes held during the build are processed now
    ArmDebounceTimer;
  end;

end;

procedure TExternalModMonitorConfig.SetBuilding( ABuilding: Boolean );
begin

  FBuilding         := ABuilding;
  if ( not ABuilding ) and FQueue.Compiling then
  begin
    FQueue.Compiling := False;
    ArmDebounceTimer;
  end;

end;

function TExternalModMonitorConfig.DialogOpen: Boolean;
begin

  Result            := ( Application.ModalLevel > 0 ) or
    ( ( Application.MainForm <> nil ) and not IsWindowEnabled( Application.MainForm.Handle ) );

end;

procedure TExternalModMonitorConfig.HandleFileChanged( const FileName: string );
begin

  { This is called on the main thread via TThread.Queue }
  QueueChange( FileName, True );

end;

procedure TExternalModMonitorConfig.QueueChange( const FileName: string; Certain: Boolean );
begin

  if not FActive then
    Exit;

  if not IsMonitoredExtension( FileName ) then
    Exit;

  // A change caused by the IDE's own save is not an external modification: the file still
  // has the write time it had when the save finished.
  var Forced        := False;
  var Saved: TIdeSavedFile;
  if FRecentSaves.TryGetValue( FileName, Saved ) then
  begin
    var NowTime     : TDateTime;
    var Dated       := FileAge( FileName, NowTime );
    if not Dated then
      NowTime       := 0;
    var Judged      := Saved.Judge( GetTickCount64, Dated or FileExists( FileName ), NowTime );
    if Judged = sfcOwnSave then
      Exit;
    // Written from outside since the IDE saved it ( the time moved within the stamp's life ): force the reload.
    // The IDE's own record of the file time already covers that write and an unforced refresh skips it.  Every
    // other change is refreshed unforced, so a notification for a file that did not change ( a touch, an
    // antivirus scan ) reloads nothing and keeps the editor's undo history.
    Forced          := Judged = sfcOutside;
    // Deleted, it may be on its way back in another version, which the stamp then has to tell from the IDE's own
    if Judged <> sfcDeleted then
      FRecentSaves.Remove( FileName );
  end;

  FQueue.Add( FileName, IsProjectFile( FileName ), Forced, Certain, GetTickCount64 );
  ArmDebounceTimer;

end;

procedure TExternalModMonitorConfig.ArmDebounceTimer;
begin

  FDebounceTimer.Enabled := False;
  var Delay         := FQueue.DelayMs( GetTickCount64, Cardinal( FDebounceMs ) );
  if Delay = 0 then
    Exit;
  FDebounceTimer.Interval := Delay;
  FDebounceTimer.Enabled := True;

end;

procedure TExternalModMonitorConfig.HandleOverflow( const Directory: string );
var
  ModuleServices    : IOTAModuleServices;

  procedure NoteUnchecked( const AFault: Exception );
  begin
    NoteInMessages( 'External Mod Monitor: files changed in ' + Directory + ', and one that is open there could not be ' +
      'checked ( ' + AFault.ClassName + ': ' + AFault.Message + ' ).' );
  end;

begin

  if not FActive then
    Exit;
  if not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) then
    Exit;

  for var iModule := 0 to ModuleServices.ModuleCount - 1 do
  begin
    var Module: IOTAModule := nil;
    var FileCount   := 0;
    try
      Module        := ModuleServices.Modules[ iModule ];
      FileCount     := Module.ModuleFileCount;
    except
      on E: Exception do
        NoteUnchecked( E );
    end;
    for var iFile := 0 to FileCount - 1 do
    begin
      var FileName  := '';
      try
        var Editor  := Module.ModuleFileEditors[ iFile ];
        if Editor <> nil then
          FileName  := Editor.FileName;
      except
        // A transient ToolsAPI fault on one editor ( as in ReasonNotToReload ): skip that file.
        on E: Exception do
          NoteUnchecked( E );
      end;
      if ( FileName <> '' ) and SameText( ExtractFilePath( FileName ), Directory ) then
        QueueChange( FileName, False );
    end;
  end;

end;

procedure TExternalModMonitorConfig.HandleDebounceTimer( Sender: TObject );
var
  Module            : IOTAModule;
  RefreshedFiles    : TStringList;
begin

  FDebounceTimer.Enabled := False;

  // An open dialog may be working on the very module a reload would replace: wait until it closes
  if DialogOpen then
  begin
    ArmDebounceTimer;
    Exit;
  end;

  var Changes       := FQueue.Take( GetTickCount64 );
  if Changes = nil then
  begin
    // Still held: a project opened after the timer was set.  A compile's end sets the timer itself.
    ArmDebounceTimer;
    Exit;
  end;

  RefreshedFiles    := TStringList.Create;
  try
    for var Change in Changes do
    begin
      var FileName  := Change.FileName;
      Module        := nil;
      try
        // A form file belongs to the module of its unit
        Module      := FindOpenModule( FileName );
      except
        // One failing module must not lose the other files, which are out of the queue already
        on E: Exception do
          NoteInMessages( 'External Mod Monitor: ' + Change.Described + ', and Delphi could not say whether it is open ( ' +
            E.ClassName + ': ' + E.Message + ' ).' );
      end;

      if Module = nil then
        Continue;

      // Nothing to reload from.  A branch switch deletes a file before it writes the new one, which is reported again.
      if not FileExists( FileName ) then
      begin
        FQueue.NoteMissing( FileName, Change.Forced, GetTickCount64 );
        Continue;
      end;

      if Change.ReportOnly then
      begin
        NoteInMessages( 'External Mod Monitor: ' + Change.Described + ' while projects were being opened or compiled, ' +
          'so it was not reloaded.  If another program changed it, close and reopen the project.' );
        Continue;
      end;

      { Not when the user has unsaved changes in the editor ( or project options ).  Say so: the buffer is now
        older than the file, and saving it would overwrite the change on disk. }
      var Reason    := ReasonNotToReload( Module );
      if Reason <> '' then
      begin
        NoteInMessages( 'External Mod Monitor: ' + Change.Described + ' and was not reloaded, ' + Reason +
          '  Saving it overwrites any change on disk.' );
        Continue;
      end;

      try
        var OldText : UTF8String;
        var NewText : UTF8String;
        var HasText := SourceTextOf( Module, FileName, OldText );
        // Forced only for a write that followed an IDE save: unforced, the IDE judges "changed" by its own
        // record of the file's time, which the save had already moved past that write, so it was not loaded
        // until a later one ( live test 2026-12-11, a write 70 ms after a save ).  Anything else stays
        // unforced, so a notification for an unchanged file reloads nothing.  The module has no unsaved
        // changes ( checked above ) either way.
        Module.Refresh( Change.Forced );
        // Named in the balloon only when it was reloaded: a source file when its text is another one now, a form or
        // project file when Windows named it ( there is no text to compare ).
        if HasText then
        begin
          if SourceTextOf( Module, FileName, NewText ) and ( NewText <> OldText ) then
            RefreshedFiles.Add( FileName );
        end
        else if Change.Certain then
          RefreshedFiles.Add( FileName );
      except
        on E: Exception do
          // Don't trust a stale buffer silently: report the failed refresh.
          NoteInMessages( 'External Mod Monitor: ' + Change.Described + ' and could not be reloaded ( ' +
            E.ClassName + ': ' + E.Message + ' ).' );
      end;
    end;

    if FShowNotifications and ( RefreshedFiles.Count > 0 ) then
      ShowBalloonNotification( RefreshedFiles );
  finally
    RefreshedFiles.Free;
  end;

end;

function TExternalModMonitorConfig.SourceTextOf( const Module: IOTAModule; const FileName: string;
  out Text: UTF8String ): Boolean;
var
  SourceEditor      : IOTASourceEditor;
begin

  Text              := '';
  for var I := 0 to Module.ModuleFileCount - 1 do
    if Supports( Module.ModuleFileEditors[ I ], IOTASourceEditor, SourceEditor ) and
      SameText( SourceEditor.FileName, FileName ) then
    begin
      Text          := GetEditorSource( SourceEditor );
      Exit( True );
    end;
  Result            := False;

end;

function TExternalModMonitorConfig.ReasonNotToReload( const Module: IOTAModule ): string;
begin

  Result            := '';
  try
    if IsModuleModified( Module ) then
      Result        := 'because it has unsaved changes in Delphi.';
  except
    // A transient ToolsAPI fault: when the IDE cannot tell us, never risk unsaved work
    on E: Exception do
      Result        := 'because Delphi could not say whether it has unsaved changes ( ' + E.ClassName + ': ' + E.Message + ' ).';
  end;

end;

procedure TExternalModMonitorConfig.ReportDeletedFiles;

  // A form file is found through its unit, which may have no form in the IDE any more
  function Holds( const AModule: IOTAModule; const AFileName: string ): Boolean;
  begin
    Result          := SameFileName( AModule.FileName, AFileName );
    for var I := 0 to AModule.ModuleFileCount - 1 do
    begin
      var Editor    := AModule.ModuleFileEditors[ I ];
      if ( Editor <> nil ) and SameFileName( Editor.FileName, AFileName ) then
        Result      := True;
    end;
  end;

begin

  for var FileName in FQueue.TakeMissing( GetTickCount64, cDeletedSettleMs ) do
  begin
    // Back by now: its own notification brings the reload
    if FileExists( FileName ) then
      Continue;
    var StillOpen   := False;
    try
      var Module    := FindOpenModule( FileName );
      StillOpen     := ( Module <> nil ) and Holds( Module, FileName );
    except
      // One failing module must not keep the other files from being named: they are out of the list already
      on E: Exception do
        NoteInMessages( 'External Mod Monitor: ' + FileName + ' was deleted or renamed on disk, and Delphi could not say ' +
          'whether it is still open ( ' + E.ClassName + ': ' + E.Message + ' ).' );
    end;
    if StillOpen then
      NoteInMessages( 'External Mod Monitor: ' + FileName + ' was deleted or renamed on disk and is still open in Delphi.  ' +
        'Saving it writes the file again.' );
  end;

end;

procedure TExternalModMonitorConfig.ShowBalloonNotification( RefreshedFiles: TStringList );
var
  Msg               : string;
  Title             : string;
  I                 : Integer;
begin

  if RefreshedFiles.Count = 0 then
    Exit;

  // Build message with filenames only (max 5, then summary)
  Msg               := '';
  for I := 0 to RefreshedFiles.Count - 1 do
  begin
    if I >= 5 then
    begin
      Msg           := Msg + #13#10 + Format( '... and %d more', [ RefreshedFiles.Count - 5 ] );
      Break;
    end;
    if I > 0 then
      Msg           := Msg + #13#10;
    Msg             := Msg + ExtractFileName( RefreshedFiles[ I ] );
  end;

  if RefreshedFiles.Count = 1 then
    Title           := 'File Refreshed'
  else
    Title           := Format( '%d Files Refreshed', [ RefreshedFiles.Count ] );

  // Remove any previous icon
  Shell_NotifyIcon( NIM_DELETE, @FNotifyIconData );

  ZeroMemory( @FNotifyIconData, SizeOf( FNotifyIconData ) );
  FNotifyIconData.cbSize := SizeOf( TNotifyIconData );
  FNotifyIconData.Wnd := FNotifyWnd;
  FNotifyIconData.uID := 1;
  FNotifyIconData.uFlags := NIF_ICON or NIF_INFO;
  FNotifyIconData.hIcon := LoadIcon( 0, IDI_APPLICATION );
  FNotifyIconData.dwInfoFlags := NIIF_INFO;
  StrPLCopy( FNotifyIconData.szInfoTitle, Title, Length( FNotifyIconData.szInfoTitle ) - 1 );
  StrPLCopy( FNotifyIconData.szInfo, Msg, Length( FNotifyIconData.szInfo ) - 1 );

  Shell_NotifyIcon( NIM_ADD, @FNotifyIconData );

  // Schedule cleanup to remove the tray icon
  FNotifyCleanupTimer.Enabled := False;
  FNotifyCleanupTimer.Enabled := True;

end;

procedure TExternalModMonitorConfig.NotifyWndProc( var Message: TMessage );
begin

  Message.Result    := DefWindowProc( FNotifyWnd, Message.Msg, Message.WParam, Message.LParam );

end;

procedure TExternalModMonitorConfig.SetDebounceMs( const Value: Integer );
begin

  // A value read from the XML file bypasses the options page's check.
  if Value < 50 then
    FDebounceMs     := 200
  else
    FDebounceMs     := Value;

end;

procedure TExternalModMonitorConfig.SetProjectLoadGraceMs( const Value: Integer );
begin

  if Value < 0 then
    FProjectLoadGraceMs := 0
  else
    FProjectLoadGraceMs := Value;

end;

procedure TExternalModMonitorConfig.HandleNotifyCleanup( Sender: TObject );
begin

  FNotifyCleanupTimer.Enabled := False;
  Shell_NotifyIcon( NIM_DELETE, @FNotifyIconData );

end;

end.

