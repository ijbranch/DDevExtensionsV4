{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Orchestration unit of the DDevExtensions expert DLL. Owns the IDE menu, plug-in load lifecycle (expert-loader and
/// late-loader queues), the AppData configuration directory and the global
/// API hook list.
/// </summary>
/// <remarks>
/// <para><b>Lifecycle:</b> <see cref="InstallHooks"/> is called from the
/// DLL's <c>InitWizard</c> entry point. It initialises <see cref="AppDataDirectory"/>,
/// then runs the expert-loader queue. After the IDE main form becomes visible
/// the <c>Splash</c> unit calls <see cref="IDELoaded"/>, which builds the
/// "DDevExtensions" tool-menu sub-menu and runs the late-loader queue.</para>
/// <para><b>Late vs Expert loaders:</b> Expert loaders run before the main
/// IDE form exists; late loaders run after the IDE has fully initialised.</para>
/// </remarks>
unit Main;

{$I DelphiExtension.inc}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Hooking, IDEUtils, Splash, System.Win.Registry, Vcl.Forms, Vcl.Menus,
  Vcl.Graphics, Vcl.Controls, AppConsts, Vcl.StdCtrls, Vcl.Buttons, MenuGroups, FeatureLoaders;

/// <summary>
/// Installs all DDevExtensions IDE hooks and runs the expert-loader queue.
/// Called from the DLL's <c>InitWizard</c> entry point.
/// </summary>
procedure InstallHooks;
/// <summary>
/// Shuts the expert down while the IDE's services still exist ( called from the wizard's terminate procedure ): the
/// event sources go first ( the IDE notifier list is taken out of the IDE, the splash poll timer is stopped ), then
/// every late loader and every expert loader runs with <c>Unload=True</c> ( each queue newest first ), then the
/// shared module registry takes its notifiers out of the IDE, then the submenu and the images go.  Every step runs
/// even if one raises; the first failure is re-raised after the last step with the step's name added to its
/// message, and each later one is written to the debugger output ( on Win64 to the shutdown log ) under its step's
/// name.
/// </summary>
/// <exception cref="Exception">The first exception a teardown step raised, re-raised after every step has run.
/// </exception>
procedure UninstallHooks;

/// <summary>Runs the expert-loader queue (each registered loader with <c>Unload=False</c>).</summary>
procedure ExpertLoaded;
/// <summary>
/// Builds the "DDevExtensions" Tool-menu sub-menu and runs the late-loader
/// queue. Invoked by <c>Splash</c> once the IDE main form is visible.
/// </summary>
procedure IDELoaded; // called by Splash

/// <summary>Adds a callback to the expert-loader queue (runs before the IDE main form is shown).</summary>
/// <param name="AName">The feature's name, for a message about it.</param>
/// <param name="Proc">The loader to run before the IDE main form is shown, and again at shutdown.</param>
procedure RegisterExpertLoader( const AName: string; Proc: TFeatureLoaderProc );
/// <summary>Adds a callback to the late-loader queue (runs after the IDE main form is visible).</summary>
/// <param name="AName">The feature's name, for a message about it.</param>
/// <param name="Proc">The loader to run after the IDE main form is shown, and again at shutdown.</param>
procedure RegisterLateLoader( const AName: string; Proc: TFeatureLoaderProc );
/// <summary>
/// Resolves and creates the per-user DDevExtensions AppData directory
/// (e.g. <c>%APPDATA%\DDevExtensions</c>) and stores it in
/// <see cref="AppDataDirectory"/>. Safe to call multiple times.  When that folder cannot be used, another one is taken
/// and the user is told, once.
/// </summary>
procedure InitAppDataDirectory; // called by InstallHooks

{$IFDEF CPUX64}
/// <summary>
/// Win64 shutdown diagnostic — appends a line to <c>%APPDATA%\DDevExtensions\Win64Shutdown.log</c> naming the
/// teardown step that raised (e.g. <c>'LateLoader[Keybindings]'</c> or <c>'TCompileProgress.FBuildStatsMenuItem.Free'</c>).
/// Public so feature destructors that wrap their own steps in try/except can attribute precisely.
/// </summary>
/// <param name="E">The exception the step raised and the caller swallowed.</param>
/// <param name="StepName">The teardown step that failed, as a readable label.</param>
procedure LogWin64UnloadStep( const StepName: string; E: Exception );
{$ENDIF}

/// <summary>
/// Finds a group of the Tools > DDevExtensions submenu, making it when it is not there yet: the groups sit above the
/// separator over Options, User Guide, Copy Diagnostic Report and About, always in <see cref="TMenuGroup"/>'s order whatever order the features load in.
/// A feature adds its item to the group with <c>Add</c>, owned by the group, and takes it away with
/// <see cref="DDevExtensionsMenuRemove"/>.
/// </summary>
/// <param name="AGroup">The group.</param>
/// <returns>The group's item; nil when there is no submenu ( not built yet, or freed: shutdown ).</returns>
/// <exception cref="EMenuGroupError">The submenu's separator has gone, or is no longer in the submenu.</exception>
function DDevExtensionsMenuGroup( AGroup: TMenuGroup ): TMenuItem;
/// <summary>
/// Takes an item that a <see cref="DDevExtensionsMenuGroup"/> group holds out of the submenu, frees it and sets the
/// variable to nil; the group goes too when that was its last item, so an empty group never shows.  An item already
/// freed with the submenu ( the IDE freed it first, or the teardown has passed that step ) is only forgotten.
/// </summary>
/// <param name="AItem">The item; nil does nothing.</param>
/// <exception cref="EMenuGroupError">The submenu is still there but the item is in none of its groups.</exception>
procedure DDevExtensionsMenuRemove( var AItem: TMenuItem );

var
  /// <summary>Per-user directory used to persist DDevExtensions configuration files.</summary>
  AppDataDirectory  : string;
  /// <summary>Sub-menu inserted into the IDE Tools menu; hosts every DDevExtensions menu item.</summary>
  DDevExtensionsMenu: TMenuItem; // Submenu for DDevExtensions tools

implementation

uses
  System.Math, DiagnosticCommand, UserGuide, UserGuideTopics, GuideForms, DtmImages, DDevExtOptionsPages, RegisterPlugins,
  ToolsAPIHelpers, MenuIcons, PluginConfig, IDENotifiers, ModuleData, TeardownSteps, StartupNotices;

var
  LateLoaderList    : TArray<TFeatureLoader>;
  ExpertLoaderList  : TArray<TFeatureLoader>;
  MenuItemOptions   : TMenuItem;
  MenuItemUserGuide : TMenuItem;
  MenuItemReport    : TMenuItem;
  MenuItemAbout     : TMenuItem;

type
  /// <summary>
  /// Clears <see cref="DDevExtensionsMenu"/> when the submenu is destroyed by anyone but <c>UninstallHooks</c>.  It sits
  /// in the IDE's Tools menu, and a 32-bit IDE close showed it already freed when <c>UninstallHooks</c> freed it again
  /// ( "Invalid pointer operation"; the dump put the fault in the submenu's own <c>FreeInstance</c> ).
  /// </summary>
  TMenuFreeWatcher = class( TComponent )
  protected
    /// <summary>Clears the global when the submenu goes.</summary>
    /// <param name="AComponent">The component being removed or inserted.</param>
    /// <param name="Operation">Whether it is being removed or inserted.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  end;

var
  MenuFreeWatcher   : TMenuFreeWatcher;
  /// <summary>The submenu's groups; made with the submenu, freed after it.</summary>
  MenuGroupList     : TMenuGroups;
  /// <summary>Set once the user has been told that another folder than AppData is used.</summary>
  FallbackTold      : Boolean;
  /// <summary>Set once <c>IDELoaded</c> has run: the submenu global cannot say so, the watcher clears it.</summary>
  IDELoadedDone     : Boolean;

procedure TMenuFreeWatcher.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if ( Operation = opRemove ) and ( AComponent = DDevExtensionsMenu ) then
    DDevExtensionsMenu := nil;
end;

function DDevExtensionsMenuGroup( AGroup: TMenuGroup ): TMenuItem;
begin
  if ( DDevExtensionsMenu = nil ) or ( MenuGroupList = nil ) then
    Exit( nil ); // not built yet, or freed: shutdown
  Result            := MenuGroupList.Group( AGroup );
end;

procedure DDevExtensionsMenuRemove( var AItem: TMenuItem );
begin
  if AItem = nil then
    Exit;
  if MenuGroupList = nil then
  begin
    // The list goes with the submenu, which freed every group and item: nothing is left to free
    AItem           := nil;
    Exit;
  end;
  MenuGroupList.RemoveItem( AItem );
end;

procedure RegisterExpertLoader( const AName: string; Proc: TFeatureLoaderProc );
begin
  ExpertLoaderList  := ExpertLoaderList + [ TFeatureLoader.Make( AName, Proc ) ];
end;

procedure RegisterLateLoader( const AName: string; Proc: TFeatureLoaderProc );
begin
  LateLoaderList    := LateLoaderList + [ TFeatureLoader.Make( AName, Proc ) ];
end;

procedure ShowOptionsDialog( Data: TObject; Sender: TObject );
begin
  ShowOptionPages;
end;

procedure UserGuideClick( Data: TObject; Sender: TObject );
begin
  ShowUserGuide( cGuideStart );
end;

procedure DiagnosticReportClick( Data: TObject; Sender: TObject );
begin
  CopyDiagnosticReport( AppDataDirectory );
end;

type
  /// <summary>The About dialog; F1 in it opens the guide's first page.</summary>
  TAboutForm = class( TGuideForm );

procedure ShowAboutDialog( Data: TObject; Sender: TObject );
var
  Frm               : TForm;
  Lbl               : TLabel;
  Btn               : TBitBtn;
  iY                : Integer;
begin

  Frm               := TAboutForm.CreateNew( Application );
  try
    Frm.Caption     := 'About DDevExtensions';
    Frm.BorderStyle := bsDialog;
    Frm.Position    := poScreenCenter;
    Frm.ClientWidth := 380;
    Frm.ClientHeight := 200;

    iY              := 20;

    Lbl             := TLabel.Create( Frm );
    Lbl.Parent      := Frm;
    Lbl.Left        := 20;
    Lbl.Top         := iY;
    Lbl.Font.Size   := 14;
    Lbl.Font.Style  := [ fsBold ];
    Lbl.Caption     := 'DDevExtensions';
    Inc( iY, 30 );

    Lbl             := TLabel.Create( Frm );
    Lbl.Parent      := Frm;
    Lbl.Left        := 20;
    Lbl.Top         := iY;
    Lbl.Caption     := 'Version ' + sPluginVersion;
    Inc( iY, 24 );

    Lbl             := TLabel.Create( Frm );
    Lbl.Parent      := Frm;
    Lbl.Left        := 20;
    Lbl.Top         := iY;
    Lbl.Caption     := sPluginAboutText;
    // Sized to the text, however many lines there are and whatever the font
    Frm.ClientWidth := Max( Frm.ClientWidth, Lbl.Width + 2 * Lbl.Left );
    iY              := Lbl.Top + Lbl.Height + 16;

    Btn             := TBitBtn.Create( Frm );
    Btn.Parent      := Frm;
    Btn.Caption     := 'OK';
    Btn.ModalResult := mrOk;
    Btn.Default     := True;
    Btn.Cancel      := True;
    Btn.Width       := 75;
    Btn.Left        := ( Frm.ClientWidth - Btn.Width ) div 2;
    Btn.Top         := iY;
    Frm.ClientHeight := Btn.Top + Btn.Height + 12;

    Frm.ShowModal;
  finally
    Frm.Free;
  end;

end;

procedure InitAppDataDirectory;
const
  cFolderName       = '\DDevExtensions';
begin
  var Wanted        := ExcludeTrailingPathDelimiter( GetHomePath ); // the roaming AppData folder; empty when Windows does not say
  if Wanted = '' then
    Wanted          := '%APPDATA%' + cFolderName // for the message only: Windows did not say where it is
  else
  begin
    AppDataDirectory := Wanted + cFolderName;
    Wanted          := AppDataDirectory;
  end;
  // If the AppData directory is not known or cannot be created (locked-down / redirected APPDATA), fall back to a
  // folder a standard user can write: %LOCALAPPDATA%, then the temp folder.  (The IDE's own bin folder, the old
  // fallback, is under Program Files and not writable either.)
  if ( AppDataDirectory = '' ) or not ForceDirectories( AppDataDirectory ) then
  begin
    var bUsable     := True;
    AppDataDirectory := IncludeTrailingPathDelimiter( GetEnvironmentVariable( 'LOCALAPPDATA' ) ) + 'DDevExtensions';
    if ( GetEnvironmentVariable( 'LOCALAPPDATA' ) = '' ) or not ForceDirectories( AppDataDirectory ) then
    begin
      AppDataDirectory := IncludeTrailingPathDelimiter( GetEnvironmentVariable( 'TEMP' ) ) + 'DDevExtensions';
      bUsable       := ( GetEnvironmentVariable( 'TEMP' ) <> '' ) and ForceDirectories( AppDataDirectory );
    end;
    // Without this the user finds every setting back at its default, and does not learn why
    if not FallbackTold and not bUsable then
      UserNotices.Add( Format( 'DDevExtensions could not use its settings folder:' + sLineBreak + '%s' + sLineBreak + sLineBreak +
        'No other folder could be used in its place, so every setting has its default value and no change can be saved.  Settings ' +
        'you made before are used again once the folder can be opened and Delphi is restarted.', [ Wanted ] ), nkError )
    else if not FallbackTold then
      UserNotices.Add( Format( 'DDevExtensions could not use its settings folder:' + sLineBreak + '%s' + sLineBreak + sLineBreak +
        'Its settings are read from and saved in this folder instead:' + sLineBreak + '%s' + sLineBreak + sLineBreak +
        'Settings you made before are in the first folder, and are used again once it can be opened and Delphi is restarted.',
        [ Wanted, AppDataDirectory ] ), nkWarning );
    FallbackTold    := True;
  end;
end;

procedure InstallHooks;
begin
  InitAppDataDirectory;
  DataModuleImages  := TDataModuleImages.Create( nil );
  // Before any feature starts: a feature's TIDENotifier needs the list, which is never made on first use
  StartIDENotifiers;

  Configuration.BeginUpdate;
  try
    RegisterIDEPlugins;
    ExpertLoaded;
  finally
    Configuration.EndUpdate;
  end;
end;

/// <summary>Starts the features of one queue and keeps a notice about those that failed, shown once the IDE is up and
/// every feature has had its turn ( <c>Splash</c> ): a box shown here would hold up the rest.</summary>
/// <param name="ALoaders">The queue.</param>
procedure StartQueue( const ALoaders: TArray<TFeatureLoader> );
begin
  Configuration.BeginUpdate;
  try
    var sFailed     := StartFeatures( ALoaders );
    if sFailed <> '' then
      UserNotices.Add( sFailed, nkError );
  finally
    Configuration.EndUpdate;
  end;
end;

procedure ExpertLoaded;
begin
  StartQueue( ExpertLoaderList );
end;

procedure IDELoaded;
var
  Index             : Integer;
  Item, SeparatorItem, AnchorItem: TMenuItem;
begin
  // IDELoaded is reached from the splash poll timer; run it exactly once.  Otherwise
  // the submenu and every late loader (notifiers, hooks) would be created twice and
  // the previous DDevExtensionsMenu would leak.  A flag, not the submenu: MenuFreeWatcher clears that when the
  // submenu is freed by anyone else.
  if IDELoadedDone then
    Exit;
  IDELoadedDone     := True;

  // Create main DDevExtensions submenu
  DDevExtensionsMenu := TMenuItem.Create( nil );
  DDevExtensionsMenu.Caption := 'DDevExtensions';
  SetMenuIcon( DDevExtensionsMenu, miDDevExtensions );
  if MenuFreeWatcher = nil then
    MenuFreeWatcher := TMenuFreeWatcher.Create( nil );
  DDevExtensionsMenu.FreeNotification( MenuFreeWatcher );

  // The groups go above this separator as their first items arrive ( MenuGroupList ); Options, User Guide, the report and About stay last
  SeparatorItem     := TMenuItem.Create( DDevExtensionsMenu );
  SeparatorItem.Caption := '-';
  DDevExtensionsMenu.Add( SeparatorItem );

  MenuItemOptions   := TMenuItem.Create( DDevExtensionsMenu );
  MenuItemOptions.OnClick := MakeNotifyEvent( nil, @ShowOptionsDialog );
  MenuItemOptions.Caption := '&Options...';
  DDevExtensionsMenu.Add( MenuItemOptions );

  // G: the Units group has the U
  MenuItemUserGuide := TMenuItem.Create( DDevExtensionsMenu );
  MenuItemUserGuide.OnClick := MakeNotifyEvent( nil, @UserGuideClick );
  MenuItemUserGuide.Caption := 'User &Guide';
  DDevExtensionsMenu.Add( MenuItemUserGuide );

  // R: Code Analysis has the C and Debugger the D
  MenuItemReport    := TMenuItem.Create( DDevExtensionsMenu );
  MenuItemReport.OnClick := MakeNotifyEvent( nil, @DiagnosticReportClick );
  MenuItemReport.Caption := 'Copy Diagnostic &Report';
  DDevExtensionsMenu.Add( MenuItemReport );

  MenuItemAbout     := TMenuItem.Create( DDevExtensionsMenu );
  MenuItemAbout.OnClick := MakeNotifyEvent( nil, @ShowAboutDialog );
  MenuItemAbout.Caption := '&About...';
  DDevExtensionsMenu.Add( MenuItemAbout );

  MenuGroupList     := TMenuGroups.Create( DDevExtensionsMenu, SeparatorItem );

  // Add DDevExtensions submenu to Tools menu.  This runs inside a Windows timer callback, where an escaping
  // exception is swallowed by user32 (x64) and, with the run-once guard above, would silently leave every
  // late loader unrun.  A failure to place the submenu is reported and the features still start.
  try
    Item            := FindMenuItem( 'ToolsMenu' );
    if Item <> nil then
    begin
      // Resolve a known anchor and compute the insert position from it. Resolving
      // the anchor first avoids the -2 magic intermediate (IndexOf(nil) - 1) when
      // neither anchor exists on this personality, in which case we insert near top.
      Index         := -1;
      AnchorItem    := FindMenuItem( 'ToolsDebuggerOptionsItem' );
      if AnchorItem <> nil then
        Index       := Item.IndexOf( AnchorItem ) + 1 // insert after the Debugger Options item
      else
      begin
        AnchorItem  := FindMenuItem( 'ToolsToolsItem' );
        if AnchorItem <> nil then
          Index     := Item.IndexOf( AnchorItem ); // insert before the Tools item
      end;
      if Index >= 1 then
        Item.Insert( Index, DDevExtensionsMenu )
      else
        Item.Insert( 1, DDevExtensionsMenu );
    end
    else
      NoteInMessages( 'DDevExtensions: the IDE''s Tools menu was not found, so Tools > DDevExtensions is not shown.  Its ' +
        'options are in Tools > Options > Third Party > DDevExtensions.' );
  except
    on E: Exception do
      UserNotices.Add( 'The Tools > DDevExtensions menu could not be added: ' + E.Message + ' ( ' + E.ClassName + ' )', nkError );
  end;

  StartQueue( LateLoaderList );
end;

{$IFDEF CPUX64}
/// <summary>
/// Writes a single line to <c>%APPDATA%\DDevExtensions\Win64Shutdown.log</c> and
/// also emits it via <c>OutputDebugString</c>.  A log that has grown large becomes <c>Win64Shutdown.old.log</c>, in
/// place of the one before, and a new one is begun, so the two never take much room. Every operation is wrapped in
/// <c>try/except</c> because we are already on the exception path during process
/// teardown.
/// </summary>
/// <param name="Line">The line, with its line end.</param>
procedure WriteWin64ShutdownLine( const Line: string );
const
  cMaxLogBytes      = 256 * 1024; // a line is about 150 bytes
var
  LogPath           : string;
  Stream            : TFileStream;
  Bytes             : TBytes;
begin
  if Line = '' then Exit;
  OutputDebugString( PChar( Line ) );
  try
    LogPath         := AppDataDirectory + '\Win64Shutdown.log';
    if FileExists( LogPath ) then
      Stream        := TFileStream.Create( LogPath, fmOpenWrite or fmShareDenyWrite )
    else
      Stream        := TFileStream.Create( LogPath, fmCreate or fmShareDenyWrite );
    if Stream.Size >= cMaxLogBytes then
    begin
      FreeAndNil( Stream );
      // Should it not go, another program has it open: the next line tries again
      if MoveFileEx( PChar( LogPath ), PChar( AppDataDirectory + '\Win64Shutdown.old.log' ), MOVEFILE_REPLACE_EXISTING ) then
        Stream      := TFileStream.Create( LogPath, fmCreate or fmShareDenyWrite )
      else
        Stream      := TFileStream.Create( LogPath, fmOpenWrite or fmShareDenyWrite );
    end;
    try
      Stream.Seek( 0, soEnd );
      Bytes         := TEncoding.UTF8.GetBytes( Line );
      if Length( Bytes ) > 0 then
        Stream.WriteBuffer( Bytes[ 0 ], Length( Bytes ) );
    finally
      Stream.Free;
    end;
  except
    // If we can't write the log we still got the dialog suppressed; don't
    // re-raise during teardown.
    on Exception do
      OutputDebugString( 'DDevExtensions: Win64Shutdown.log could not be written.' );
  end;
end;

/// <summary>
/// Win64-only diagnostic helper for fine-grained step labels — used by feature
/// destructors that wrap individual cleanup operations in their own try/except.
/// </summary>
procedure LogWin64UnloadStep( const StepName: string; E: Exception );
var
  Line              : string;
begin
  try
    Line            := Format( '%s  DDevExtensions[Win64]: step %s threw %s: %s'#13#10,
      [ FormatDateTime( 'yyyy-mm-dd hh:nn:ss.zzz', Now ), StepName,
        string( E.ClassName ), E.Message ] );
  except
    // The exception came from a package that has gone since: its name or message cannot be read
    on Exception do
      Line          := Format( 'DDevExtensions[Win64]: step %s threw an exception that cannot be read'#13#10, [ StepName ] );
  end;
  WriteWin64ShutdownLine( Line );
end;
{$ENDIF}

/// <summary>Makes the teardown step that unloads one loader.  A routine of its own, so each step's closure holds its
/// own loader: closures made inside one loop would share the loop variable.</summary>
/// <param name="AKind">The loader queue, for the step's name.</param>
/// <param name="ALoader">The loader, called with <c>Unload=True</c>.</param>
/// <returns>The step.</returns>
function LoaderStep( const AKind: string; const ALoader: TFeatureLoader ): TTeardownStep;
begin
  Result            := TeardownStep( Format( '%s[%s]', [ AKind, ALoader.Name ] ),
    procedure
    begin
      ALoader.Proc( True );
    end );
end;

/// <summary>Records a teardown step that raised.  The first failure gets the step's name added to its message and is
/// left to the wizard's terminate procedure, which shows it ( Win32 ) or logs it ( Win64 ), so it names the feature
/// and is recorded once.  A later one is written where it can be found afterwards: on Win64 the shutdown log ( the
/// 64-bit IDE showed one dialog per failure, 16 and more at a close ), on Win32 the debugger output.</summary>
/// <param name="AStep">The step's name.</param>
/// <param name="E">The exception it raised.</param>
/// <param name="AKept">True for the first failure, re-raised after the last step.</param>
procedure ReportTeardownFailure( const AStep: string; E: Exception; AKept: Boolean );
begin
  if AKept then
  begin
    E.Message       := E.Message + ' ( DDevExtensions teardown step ' + AStep + ' )';
    Exit; // reported by DoneWizard, once
  end;
{$IFDEF CPUX64}
  LogWin64UnloadStep( AStep + ' ( dropped: an earlier step''s exception is the one raised )', E );
{$ELSE}
  OutputDebugString( PChar( Format( 'DDevExtensions: teardown step %s raised %s: %s ( dropped: an earlier ' +
    'step''s exception is the one raised )', [ AStep, E.ClassName, E.Message ] ) ) );
{$ENDIF}
end;

procedure UninstallHooks;
begin
  var bUpdating     := False;
  // Plus Pack's order: the event sources first, so no IDE notification reaches a feature after its unload, and the
  // splash poll timer cannot run IDELoaded ( which starts every late loader ) once the teardown has begun
  var aSteps: TArray<TTeardownStep> := [ TeardownStep( 'IDENotifiers', StopIDENotifiers ),
    TeardownStep( 'DoneSplash', DoneSplash ),
    TeardownStep( 'Configuration.BeginUpdate',
      procedure
      begin
        // Only when a loader is there to unload: with none, the start-up failed early and Configuration would be
        // created and read from disk just to be torn down
        if ( LateLoaderList <> nil ) or ( ExpertLoaderList <> nil ) then
        begin
          Configuration.BeginUpdate;
          bUpdating := True;
          // DoneSplash has dropped the notices: a box would hold up the IDE's close
          Configuration.KeepProblemsForNextStart;
        end;
      end ) ];
  // Each queue newest first, the late loaders before the expert loaders that started before them
  for var iIndex := High( LateLoaderList ) downto 0 do
    aSteps          := aSteps + [ LoaderStep( 'LateLoader', LateLoaderList[ iIndex ] ) ];
  for var iIndex := High( ExpertLoaderList ) downto 0 do
    aSteps          := aSteps + [ LoaderStep( 'ExpertLoader', ExpertLoaderList[ iIndex ] ) ];
  aSteps            := aSteps + [
    TeardownStep( 'LoaderLists',
      procedure
      begin
        LateLoaderList := nil;
        ExpertLoaderList := nil;
      end ),
    // After the features, whose module subscribers have gone with them: the module notifiers come out of the IDE
    // here, while its services exist, not at DLL unload
    TeardownStep( 'ModuleData', ShutdownModuleData ),
    // After the features, which take their own pages out as their settings objects go: any page left would keep a
    // frame class of this DLL in the IDE's Options dialog
    TeardownStep( 'OptionsPages', UnregisterAllOptionPages ),
    TeardownStep( 'Configuration.EndUpdate',
      procedure
      begin
        if bUpdating then
          Configuration.EndUpdate; // only when BeginUpdate ran, so the count stays balanced
      end ),
    TeardownStep( 'DDevExtensionsMenu',
      procedure
      begin
        // Nil already when the IDE freed the submenu first ( MenuFreeWatcher ).  A group a feature left goes with
        // the submenu, and MenuGroupList forgets it ( free notification ), so it is never freed twice
        FreeAndNil( DDevExtensionsMenu );
        FreeAndNil( MenuGroupList );
        FreeAndNil( MenuFreeWatcher );
      end ),
    TeardownStep( 'DataModuleImages',
      procedure
      begin
        FreeAndNil( DataModuleImages );
      end ) ];
  RunTeardown( aSteps, ReportTeardownFailure );
end;

end.
