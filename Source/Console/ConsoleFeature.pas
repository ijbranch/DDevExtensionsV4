{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's ConsoleIDE, by Jeremy North ( JED Software ).  *}
{* Written anew for Plus Pack ( PP.AddIn.Console, 1.10.8 ), a later project,  *}
{* and moved here in 4.12.5; no code of XE Plus Pack's is used.               *}
{*                                                                            *}
{******************************************************************************}

unit ConsoleFeature;

/// <summary>
/// The Console: a dockable window running cmd, Windows PowerShell or pwsh hidden behind pipes ( <c>ConsoleCore</c> ),
/// and Run > Run in Console, which makes the active project and runs it there with its Run Parameters.  View > Tool
/// Windows > Console, Tools > DDevExtensions > Shell > Console and Run in Console open it.  XE Plus Pack shipped it as
/// a separate expert DLL on the IDE's private DockForm classes; here it is a DDevExtensions feature on the documented
/// dockable form.  Its settings ( the shell, the font, the colours ) are kept in DDevExtensions' settings file, node
/// <c>Console</c>, and edited on the Console page under Tools > Options > Third Party > DDevExtensions.
/// <para>Two loaders.  The expert loader ( inside <c>InitWizard</c> ) reads the settings and registers the dockable
/// form, so a desktop that holds the window can restore it; the late loader ( once the main form is up ) adds the
/// actions and their menu items.  At wizard shutdown the late loader takes out what it added; the expert loader then
/// ends the shell and everything it started, and unregisters the form.</para>
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.SysUtils, System.UITypes, Vcl.Menus, Vcl.ActnList, Vcl.Forms,
  ToolsAPI, DesignIntf,
  TreePages, PluginConfig, IdeDockableWindow, ConsoleCore, ConsoleViews;

type
  TConsoleConfig    = class;

  /// <summary>The window's registration with the IDE's dockable forms.</summary>
  TConsoleDockable  = class( TIdeDockableWindow )
  private
    /// <summary>The feature, told of each frame the IDE makes; nil once detached.</summary>
    FOwner: TConsoleConfig;
  public
    /// <summary>Makes the registration, which registers itself.</summary>
    /// <param name="AOwner">The feature.</param>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create( const AOwner: TConsoleConfig );
    /// <summary>Stops calling the feature.</summary>
    procedure Detach;
    /// <summary>Themes the frame and hands it to the feature.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreated( AFrame: TCustomFrame ); override;
    /// <summary>The window's caption.</summary>
    /// <returns><c>Console</c>.</returns>
    function GetCaption: string; override;
    /// <summary>The frame class.</summary>
    /// <returns><c>TConsoleFrame</c>.</returns>
    function GetFrameClass: TCustomFrameClass; override;
    /// <summary>The desktop identifier.</summary>
    /// <returns><c>DDevExtensions.Console</c>.</returns>
    function GetIdentifier: string; override;
  end;

  /// <summary>The Console feature: its settings, the shell session, the output and history, the window registration,
  /// the actions and their menu items; it answers the window.</summary>
  TConsoleConfig    = class( TPluginConfig, IConsolePresenter )
  private
    /// <summary>Backing field for <see cref="Shell"/>.</summary>
    FShellName: string;
    /// <summary>Backing field for <see cref="FontName"/>.</summary>
    FFontName: string;
    /// <summary>Backing field for <see cref="FontSize"/>.</summary>
    FFontSize: Integer;
    /// <summary>Backing field for <see cref="TextColor"/>.</summary>
    FTextColor: Integer;
    /// <summary>Backing field for <see cref="BackColor"/>.</summary>
    FBackColor: Integer;
    /// <summary>Set when shutdown starts, so nothing is registered or run after it.</summary>
    FShutDown: Boolean;
    /// <summary>Stop was pressed for the running shell, so its end is reported as stopped, not by its exit code.</summary>
    FStopRequested: Boolean;
    /// <summary>The shell running, or the one that ran last; nil before the first start.</summary>
    FSession: TConsoleSession;
    /// <summary>The output, kept for a window made again.</summary>
    FOutput: TConsoleOutputBuffer;
    /// <summary>The commands typed.</summary>
    FHistory: TConsoleHistory;
    /// <summary>The status line.</summary>
    FStatus: string;
    /// <summary>The dockable form registration; nil when not registered.</summary>
    FDockable: TConsoleDockable;
    /// <summary>The same, held as the interface that keeps it alive.</summary>
    FDockableIntf: INTACustomDockableForm;
    /// <summary>The frame the IDE made last; nil while there is none.</summary>
    FFrame: TConsoleFrame;
    /// <summary>Holds the actions; frees them.</summary>
    FActions: TActionList;
    /// <summary>The action that opens the window; owned by <c>FActions</c>.</summary>
    FShowAction: TAction;
    /// <summary>The action that runs the active project in the console; owned by <c>FActions</c>.</summary>
    FRunAction: TAction;
    /// <summary>View > Tool Windows > Console; nil when not made, or freed by the IDE.</summary>
    FViewItem: TMenuItem;
    /// <summary>Run > Run in Console; nil when not made, or freed by the IDE.</summary>
    FRunItem: TMenuItem;
    /// <summary>Tools > DDevExtensions > Shell > Console; nil when not made, or freed with the DDevExtensions menu.
    /// </summary>
    FToolsShowItem: TMenuItem;
    /// <summary>Tools > DDevExtensions > Shell > Run in Console; nil when not made, or freed with the DDevExtensions
    /// menu.</summary>
    FToolsRunItem: TMenuItem;
    /// <summary>Getter for <see cref="Settings"/>.</summary>
    /// <returns>The stored settings, each one that cannot be used replaced by its default.</returns>
    function GetSettings: TConsoleSettings;
    /// <summary>Setter for <see cref="Settings"/>.</summary>
    /// <param name="AValue">The settings.</param>
    procedure SetSettings( const AValue: TConsoleSettings );
    /// <summary>Registers the dockable form, once.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    procedure RegisterDockable;
    /// <summary>Makes the actions and their menu items; an item whose IDE anchor is not found is left out, and said
    /// in the Messages view.</summary>
    procedure InstallMenus;
    /// <summary>Takes the menu items and the actions out.</summary>
    /// <exception cref="MenuGroups.EMenuGroupError">The DDevExtensions submenu no longer holds a Tools item.
    /// </exception>
    procedure RemoveMenus;
    /// <summary>Adds an item for an action to Tools > DDevExtensions > Shell.</summary>
    /// <param name="AAction">The action.</param>
    /// <returns>The item, or nil when the DDevExtensions menu was not found.</returns>
    function AddToolsItem( const AAction: TAction ): TMenuItem;
    /// <summary>Shows the window, making it when needed.</summary>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE did not make the window.</exception>
    procedure ShowWindow;
    /// <summary>Opens the window from a menu item.</summary>
    /// <param name="Sender">The action.</param>
    procedure ShowExecute( Sender: TObject );
    /// <summary>Makes the active project and runs it in the console with its Run Parameters.</summary>
    /// <param name="Sender">The action.</param>
    /// <exception cref="ConsoleCore.EConsoleError">No project is open, the shell cannot be started, or it cannot run a
    /// program with these paths ( found before the make ).</exception>
    procedure RunExecute( Sender: TObject );
    /// <summary>Takes output from the shell.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AClear">Clear first.</param>
    procedure SessionOutput( const AText: string; const AClear: Boolean );
    /// <summary>Takes the end of the shell.</summary>
    /// <param name="AExitCode">Its exit code.</param>
    /// <param name="AProblem">Why reading stopped early, or empty.</param>
    procedure SessionEnded( const AExitCode: Cardinal; const AProblem: string );
    /// <summary>Sets the status line and shows it with the running state.</summary>
    /// <param name="AStatus">The status.</param>
    procedure SetStatus( const AStatus: string );
    /// <summary>Adds a note of the Console's own to the output ( not from the shell ).</summary>
    /// <param name="AText">The note, one line.</param>
    procedure Note( const AText: string );
    /// <summary>The folder a new shell starts in: the active project's, else the user's profile.</summary>
    /// <returns>The folder.</returns>
    function StartFolder: string;
    /// <summary>The shell runs.</summary>
    /// <returns>True while a session runs.</returns>
    function Running: Boolean;
  protected
    /// <summary>Sets the defaults, before the stored values are loaded.</summary>
    procedure Init; override;
    /// <summary>Returns the options page used to edit this feature's settings.</summary>
    /// <returns>The Console options page.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Forgets a menu item the IDE freed.</summary>
    /// <param name="AComponent">The component.</param>
    /// <param name="Operation">Inserted or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Loads the settings, makes the output and history and registers the dockable form ( the expert
    /// loader ).</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create;
    /// <summary>Takes out whatever the late loader added, ends the shell and everything it started ( waiting for both
    /// of its threads ), then unregisters the dockable form ( the IDE frees its window and the frame with it ).
    /// </summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration; the rest is taken
    /// out and the feature freed all the same.</exception>
    destructor Destroy; override;
    /// <summary>Adds the actions and their menu items ( the late loader ).</summary>
    procedure InstallLate;
    /// <summary>Takes out what <see cref="InstallLate"/> added.</summary>
    /// <exception cref="MenuGroups.EMenuGroupError">The DDevExtensions submenu no longer holds a Tools item.
    /// </exception>
    procedure UninstallLate;
    /// <summary>Applies the settings to the window at once; the shell takes a change the next time it starts.
    /// </summary>
    procedure ApplySettings;
    /// <summary>Takes the frame the IDE made.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreatedByIDE( AFrame: TCustomFrame );
    { IConsolePresenter }
    /// <summary>Starts the shell chosen in the options, in the active project's folder.</summary>
    /// <exception cref="ConsoleCore.EConsoleError">The shell is not installed, or cannot be started.</exception>
    procedure StartConsole;
    /// <summary>Stops the shell and everything it runs.</summary>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to end the shell's job.</exception>
    procedure StopConsole;
    /// <summary>Runs a typed command, starting the shell first when it is not running; a clearing command clears the
    /// window instead, unless a program is running, whose input it then is.</summary>
    /// <param name="ALine">The command.</param>
    /// <exception cref="ConsoleCore.EConsoleError">The shell cannot be started, or refuses the command.</exception>
    procedure RunCommand( const ALine: string );
    /// <summary>Clears the output.</summary>
    procedure ClearConsole;
    /// <summary>Opens Explorer at the shell's folder.</summary>
    /// <exception cref="ConsoleCore.EConsoleError">Explorer could not open it.</exception>
    procedure OpenFolder;
    /// <summary>Opens Tools > Options at the Console page.</summary>
    procedure ShowOptions;
    /// <summary>Lets go of the frame being freed, when it is the frame held.</summary>
    /// <param name="AFrame">The frame being freed.</param>
    procedure FrameDestroyed( const AFrame: TObject );
    /// <summary>The settings, as the options page edits them.</summary>
    property Settings: TConsoleSettings read GetSettings write SetSettings;
  published
    /// <summary>The shell, by <see cref="ConsoleCore.ShellKey"/>: <c>cmd</c> ( the default ), <c>powershell</c> or
    /// <c>pwsh</c>.</summary>
    property Shell: string read FShellName write FShellName;
    /// <summary>The font of the output and the command box.</summary>
    property FontName: string read FFontName write FFontName;
    /// <summary>The font's size in points.</summary>
    property FontSize: Integer read FFontSize write FFontSize;
    /// <summary>The colour of the text, as a <c>TColor</c>.</summary>
    property TextColor: Integer read FTextColor write FTextColor;
    /// <summary>The colour behind it, as a <c>TColor</c>.</summary>
    property BackColor: Integer read FBackColor write FBackColor;
  end;

/// <summary>Starts or stops the feature's first half ( an expert loader ): the settings and the dockable form.
/// </summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
/// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing a registration at shutdown.
/// </exception>
procedure InitPlugin( Unload: Boolean );

/// <summary>Starts or stops the feature's second half ( a late loader ): the actions and their menu items.  Does
/// nothing when the first half is not running.</summary>
/// <param name="Unload">False to start, True to stop ( at wizard shutdown ).</param>
/// <exception cref="MenuGroups.EMenuGroupError">The DDevExtensions submenu no longer holds a Tools item.</exception>
procedure InitLatePlugin( Unload: Boolean );

var
  /// <summary>The feature while it is started; nil when it is not ( switched off by <c>DisabledFeatures</c>, or before
  /// load and after shutdown ).</summary>
  ConsoleConfig     : TConsoleConfig;

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, System.IOUtils, Vcl.Controls,
  Main, MenuGroups, ToolsAPIHelpers, DDevExtOptionsPages, FrmeOptionPageConsole, StartParameterCtrl;

const
  /// <summary>View > Tool Windows, which the window's item goes into ( the name is in Delphi 13's
  /// <c>coreide370.bpl</c>, as Plus Pack 1.10.8 found ).</summary>
  cToolWindowsMenuItemName = 'ViewToolWindowsItem';
  /// <summary>Run > Run Without Debugging, which Run in Console follows ( the name is in Delphi 13's <c>bds.exe</c>;
  /// Plus Pack's live test of 2026-12-13 proved <c>RunNoDebugItem</c> wrong ).</summary>
  cRunNoDebugMenuItemName = 'RunRunNoDebugItem';
  /// <summary>The window's identifier in the IDE's desktop files.</summary>
  cDockableIdentifier = 'DDevExtensions.Console';
  /// <summary>The window's caption, its menu items' caption and its options page's caption.</summary>
  cWindowCaption    = 'Console';
  /// <summary>The project option that holds Run > Parameters' parameters.</summary>
  cRunParamsOption  = 'Debugger_RunParams';
  /// <summary>The project option that holds Run > Parameters' host application.</summary>
  cHostApplicationOption = 'Debugger_HostApplication';
  /// <summary>The project option that holds Run > Parameters' working folder.</summary>
  cWorkingFolderOption = 'Debugger_CWD';
  /// <summary>The project option that holds Run > Parameters' environment variables ( the name is in Delphi 13's
  /// <c>coreide370.bpl</c> ).</summary>
  cEnvironmentOption = 'Debugger_EnvVars';

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    ConsoleConfig   := TConsoleConfig.Create
  else
    FreeAndNil( ConsoleConfig );

end;

procedure InitLatePlugin( Unload: Boolean );
begin

  // The first half failed to start ( or is switched off with it ): nothing to add or take out
  if ConsoleConfig = nil then Exit;
  if not Unload then
    ConsoleConfig.InstallLate
  else
    ConsoleConfig.UninstallLate;

end;

/// <summary>A value of the active configuration and platform of a project, inherited values included.</summary>
/// <param name="AProject">The project.</param>
/// <param name="AName">The option's name.</param>
/// <returns>The value; empty when the project has no configurations ( a project kind without build configurations
/// has no Run Parameters to read ).</returns>
function ProjectRunValue( const AProject: IOTAProject; const AName: string ): string;
var
  intfConfigurations: IOTAProjectOptionsConfigurations;
begin

  Result            := '';
  if not Supports( AProject.ProjectOptions, IOTAProjectOptionsConfigurations, intfConfigurations ) then Exit;
  var intfConfiguration := intfConfigurations.ActiveConfiguration;
  if intfConfiguration = nil then Exit;
  var intfPlatform  := intfConfiguration.PlatformConfiguration[ AProject.CurrentPlatform ];
  if intfPlatform <> nil then
    Result          := intfPlatform.GetValue( AName, True )
  else
    Result          := intfConfiguration.GetValue( AName, True );

end;

/// <summary>A path among the project's run options, as the IDE's own Run reads it: <c>$(BDS)</c> and the like
/// expanded, then environment variables, then a relative path taken from the project's folder.</summary>
/// <param name="AProject">The project.</param>
/// <param name="AName">The option's name.</param>
/// <returns>The full path, or empty.</returns>
function ProjectRunPath( const AProject: IOTAProject; const AName: string ): string;
begin

  Result            := ProjectRunValue( AProject, AName ).Trim;
  if Result = '' then Exit;
  Result            := ( BorlandIDEServices as IOTAServices ).ExpandRootMacro( Result );
  var iLength       := ExpandEnvironmentStrings( PChar( Result ), nil, 0 );
  if iLength > 0 then
  begin
    var sExpanded   : string;
    SetLength( sExpanded, iLength );
    iLength         := ExpandEnvironmentStrings( PChar( Result ), PChar( sExpanded ), iLength );
    if ( iLength > 0 ) and ( iLength <= Cardinal( Length( sExpanded ) ) ) then Result := PChar( sExpanded );
  end;
  if not TPath.IsPathRooted( Result ) then
    Result          := TPath.GetFullPath( TPath.Combine( ExtractFilePath( AProject.FileName ), Result ) );

end;

{ TConsoleDockable }

constructor TConsoleDockable.Create( const AOwner: TConsoleConfig );
begin

  FOwner            := AOwner;
  // Registers itself
  inherited Create;

end;

procedure TConsoleDockable.Detach;
begin

  FOwner            := nil;

end;

procedure TConsoleDockable.FrameCreated( AFrame: TCustomFrame );
begin

  inherited FrameCreated( AFrame );
  if FOwner <> nil then FOwner.FrameCreatedByIDE( AFrame );

end;

function TConsoleDockable.GetCaption: string;
begin

  Result            := cWindowCaption;

end;

function TConsoleDockable.GetFrameClass: TCustomFrameClass;
begin

  Result            := TConsoleFrame;

end;

function TConsoleDockable.GetIdentifier: string;
begin

  Result            := cDockableIdentifier;

end;

{ TConsoleConfig }

constructor TConsoleConfig.Create;
begin

  inherited Create( AppDataDirectory + '\Console.xml', 'Console' );
  // A raise here runs the destructor, which takes out whatever was made
  FOutput           := TConsoleOutputBuffer.Create;
  FHistory          := TConsoleHistory.Create;
  FStatus           := 'Not started';
  // Registered now, inside InitWizard, so a desktop that holds the window can restore it
  RegisterDockable;

end;

destructor TConsoleConfig.Destroy;
begin

  FShutDown         := True;
  try
    try
      // Normally done by the late loader already; taken out here too if it was not
      UninstallLate;
    finally
      // Ends the shell and everything it started, and waits for both threads, whatever happened above
      FreeAndNil( FSession );
    end;
  finally
    try
      // UnregisterDockableForm frees the form the IDE made for the registration, docked or floating, and with it the
      // frame; the frame is detached first, so it tells nobody
      if FFrame <> nil then FFrame.Detach;
      FFrame        := nil;
      var oDockable := FDockable;
      FDockable     := nil;
      try
        if oDockable <> nil then
        begin
          oDockable.Detach;
          oDockable.Unregister;
        end;
      finally
        FDockableIntf := nil;
      end;
    finally
      FreeAndNil( FHistory );
      FreeAndNil( FOutput );
      inherited Destroy;
    end;
  end;

end;

procedure TConsoleConfig.Init;
begin

  inherited Init;
  var rDefaults     := TConsoleSettings.Defaults;
  FShellName        := ShellKey( rDefaults.Shell );
  FFontName         := rDefaults.FontName;
  FFontSize         := rDefaults.FontSize;
  FTextColor        := Integer( rDefaults.TextColor );
  FBackColor        := Integer( rDefaults.BackColor );

end;

function TConsoleConfig.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( cWindowCaption, TFrameOptionPageConsole, Self );

end;

procedure TConsoleConfig.Notification( AComponent: TComponent; Operation: TOperation );
begin

  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FViewItem then FViewItem := nil;
    if AComponent = FRunItem then FRunItem := nil;
    if AComponent = FToolsShowItem then FToolsShowItem := nil;
    if AComponent = FToolsRunItem then FToolsRunItem := nil;
  end;

end;

function TConsoleConfig.GetSettings: TConsoleSettings;
begin

  Result            := TConsoleSettings.FromStored( FShellName, FFontName, FFontSize, TColor( FTextColor ),
    TColor( FBackColor ) );

end;

procedure TConsoleConfig.SetSettings( const AValue: TConsoleSettings );
begin

  FShellName        := ShellKey( AValue.Shell );
  FFontName         := AValue.FontName;
  FFontSize         := AValue.FontSize;
  FTextColor        := Integer( AValue.TextColor );
  FBackColor        := Integer( AValue.BackColor );

end;

procedure TConsoleConfig.ApplySettings;
begin

  if FFrame <> nil then FFrame.ApplySettings( Settings );

end;

procedure TConsoleConfig.RegisterDockable;
begin

  if FShutDown or ( FDockable <> nil ) then Exit;
  var oDockable     := TConsoleDockable.Create( Self );
  FDockable         := oDockable;
  FDockableIntf     := oDockable;

end;

procedure TConsoleConfig.InstallLate;
begin

  if FShutDown or ( FActions <> nil ) then Exit;
  InstallMenus;

end;

procedure TConsoleConfig.UninstallLate;
begin

  RemoveMenus;

end;

function TConsoleConfig.AddToolsItem( const AAction: TAction ): TMenuItem;
begin

  // The DDevExtensions menu is made before the late loaders run
  var oGroup        := DDevExtensionsMenuGroup( mgShell );
  if oGroup = nil then Exit( nil );
  Result            := TMenuItem.Create( nil );
  Result.FreeNotification( Self );
  Result.Action     := AAction;
  oGroup.Add( Result );

end;

procedure TConsoleConfig.InstallMenus;
var
  intfServices      : INTAServices;
begin

  FActions          := TActionList.Create( nil );
  FShowAction       := TAction.Create( FActions );
  FShowAction.Caption := cWindowCaption;
  FShowAction.Hint  := 'Show the Console: a command prompt or PowerShell inside the IDE';
  FShowAction.Category := 'DDevExtensions';
  FShowAction.OnExecute := ShowExecute;
  FShowAction.ActionList := FActions;
  FRunAction        := TAction.Create( FActions );
  FRunAction.Caption := 'Run in Console';
  FRunAction.Hint   := 'Make the active project and run it in the Console, with its Run Parameters';
  FRunAction.Category := 'DDevExtensions';
  FRunAction.OnExecute := RunExecute;
  FRunAction.ActionList := FActions;

  // Tools > DDevExtensions > Shell first: it needs no IDE anchor
  FToolsShowItem    := AddToolsItem( FShowAction );
  if FToolsShowItem = nil then
    NoteInMessages( 'Console: the Tools > DDevExtensions menu was not found, so Tools > DDevExtensions > Shell is ' +
      'left out.  View > Tool Windows > Console opens the window.' )
  else
    FToolsRunItem   := AddToolsItem( FRunAction );

  if not Supports( BorlandIDEServices, INTAServices, intfServices ) then
  begin
    NoteInMessages( 'Console: the IDE offers no menu services, so View > Tool Windows > Console and Run > Run in ' +
      'Console are left out.' );
    Exit;
  end;

  // View > Tool Windows > Console, inside that submenu; left out, and said, when it cannot be found
  if FindMenuItem( cToolWindowsMenuItemName ) = nil then
    NoteInMessages( 'Console: the IDE''s View > Tool Windows submenu was not found, so View > Tool Windows > ' +
      'Console is left out.  Tools > DDevExtensions > Shell opens the window.' )
  else
  begin
    FViewItem       := TMenuItem.Create( nil );
    FViewItem.FreeNotification( Self );
    FViewItem.Action := FShowAction;
    intfServices.AddActionMenu( cToolWindowsMenuItemName, FShowAction, FViewItem, True, True );
  end;

  // Run > Run in Console, after Run Without Debugging
  if FindMenuItem( cRunNoDebugMenuItemName ) = nil then
    NoteInMessages( 'Console: the IDE''s Run > Run Without Debugging item was not found, so Run > Run in Console ' +
      'is left out.  Tools > DDevExtensions > Shell > Run in Console runs the project.' )
  else
  begin
    FRunItem        := TMenuItem.Create( nil );
    FRunItem.FreeNotification( Self );
    FRunItem.Action := FRunAction;
    intfServices.AddActionMenu( cRunNoDebugMenuItemName, FRunAction, FRunItem, True, False );
  end;

end;

procedure TConsoleConfig.RemoveMenus;
begin

  try
    try
      // Freeing the items takes them out of their menus ( the Shell group goes with its last item )
      DDevExtensionsMenuRemove( FToolsRunItem );
    finally
      DDevExtensionsMenuRemove( FToolsShowItem );
    end;
  finally
    FreeAndNil( FRunItem );
    FreeAndNil( FViewItem );
    // The list frees its actions
    FShowAction     := nil;
    FRunAction      := nil;
    FreeAndNil( FActions );
  end;

end;

procedure TConsoleConfig.ShowExecute( Sender: TObject );
begin

  ShowWindow;

end;

procedure TConsoleConfig.ShowWindow;
begin

  if FShutDown or ( FDockable = nil ) then Exit;
  if FFrame = nil then FDockable.OpenWindow;
  if FFrame = nil then raise EInvalidOpException.Create( 'The IDE did not make the Console window' );
  var oForm         := GetParentForm( FFrame, False );
  if oForm <> nil then oForm.Show;
  FFrame.FocusCommand;

end;

procedure TConsoleConfig.FrameCreatedByIDE( AFrame: TCustomFrame );
begin

  if FShutDown then Exit;
  FFrame            := AFrame as TConsoleFrame;
  FFrame.Attach( Self );
  FFrame.ApplySettings( Settings );
  FFrame.SetOutput( FOutput.Text );
  FFrame.ShowHistory( FHistory.Items );
  FFrame.ShowState( Running, FStatus );

end;

procedure TConsoleConfig.FrameDestroyed( const AFrame: TObject );
begin

  if AFrame = FFrame then FFrame := nil;

end;

function TConsoleConfig.Running: Boolean;
begin

  Result            := ( FSession <> nil ) and FSession.Running;

end;

procedure TConsoleConfig.SetStatus( const AStatus: string );
begin

  FStatus           := AStatus;
  if FFrame <> nil then FFrame.ShowState( Running, FStatus );

end;

procedure TConsoleConfig.SessionOutput( const AText: string; const AClear: Boolean );
begin

  if FShutDown then Exit;
  if AClear then FOutput.Clear;
  var iDropped      := FOutput.Append( AText );
  if FFrame = nil then Exit;
  if AClear then
    FFrame.SetOutput( FOutput.Text )
  else
    FFrame.AppendOutput( AText, iDropped );

end;

procedure TConsoleConfig.SessionEnded( const AExitCode: Cardinal; const AProblem: string );
begin

  if FShutDown then Exit;
  // Unsigned: an NTSTATUS such as $C000013A is shown as Windows reports it, not as a negative number
  var sStatus       : string;
  if FStopRequested then
    sStatus         := 'Stopped'
  else
    sStatus         := Format( 'Ended (exit code %u)', [ AExitCode ] );
  // Stop, and an end with a problem, end what the shell started too
  var bMayLeave     := not FStopRequested and ( AProblem = '' );
  FStopRequested    := False;
  if AProblem <> '' then sStatus := sStatus + ': ' + AProblem;
  Note( sStatus );
  SetStatus( sStatus );
  if bMayLeave and FSession.ProgramsLeft then
    Note( 'Programs it started are still running: they end when the console starts again or the IDE closes' );

end;

procedure TConsoleConfig.Note( const AText: string );
begin

  SessionOutput( ConsoleNoteText( FOutput.Text, AText ), False );

end;

function TConsoleConfig.StartFolder: string;
begin

  Result            := '';
  var intfProject   := GetActiveProject;
  if intfProject <> nil then Result := ExtractFileDir( intfProject.FileName );
  if ( Result = '' ) or not TDirectory.Exists( Result ) then Result := GetEnvironmentVariable( 'USERPROFILE' );

end;

procedure TConsoleConfig.StartConsole;
begin

  if FShutDown or Running then Exit;
  var rSettings     := Settings;
  var sPath         : string;
  if not FindShell( rSettings.Shell, sPath ) then
    raise EConsoleError.CreateFmt( '%s is not installed.  Choose another shell on the Console options page.',
      [ ShellDisplayName( rSettings.Shell ) ] );
  FreeAndNil( FSession );
  FStopRequested    := False;
  FSession          := TConsoleSession.Create( rSettings.Shell,
    procedure( AText: string; AClear: Boolean )
    begin
      SessionOutput( AText, AClear );
    end,
    procedure( AExitCode: Cardinal; AProblem: string )
    begin
      SessionEnded( AExitCode, AProblem );
    end );
  try
    FSession.Start( sPath, StartFolder );
  except
    FreeAndNil( FSession );
    raise;
  end;
  SetStatus( ShellDisplayName( rSettings.Shell ) + ' running' );

end;

procedure TConsoleConfig.StopConsole;
begin

  if not Running then Exit;
  FStopRequested    := True;
  try
    FSession.Stop;
  except
    // The shell runs on, so its end, when it comes, is not one that was asked for
    FStopRequested  := False;
    raise;
  end;

end;

procedure TConsoleConfig.RunCommand( const ALine: string );
begin

  if FShutDown then Exit;
  if not Running then StartConsole;
  if FSession.ClearsWindow( ALine ) then
  begin
    // The shell never sees cls, so it is sent an empty line to print a fresh prompt
    ClearConsole;
    FSession.SendLine( '' );
  end
  else
    FSession.SendLine( ALine );
  // Kept only once sent, so a refused command does not crowd the history
  FHistory.Add( ALine );
  if FFrame <> nil then FFrame.ShowHistory( FHistory.Items );

end;

procedure TConsoleConfig.ClearConsole;
begin

  FOutput.Clear;
  if FFrame <> nil then FFrame.SetOutput( '' );

end;

procedure TConsoleConfig.OpenFolder;
begin

  var sFolder       := StartFolder;
  if FSession <> nil then sFolder := FSession.Folder;
  if ShellExecute( 0, 'open', PChar( sFolder ), nil, nil, SW_SHOWNORMAL ) <= 32 then
    raise EConsoleError.CreateFmt( 'Explorer could not open %s', [ sFolder ] );

end;

procedure TConsoleConfig.ShowOptions;
begin

  // Saving the page applies it to the window ( FrmeOptionPageConsole.SaveData )
  ShowOptionPage( cWindowCaption );

end;

procedure TConsoleConfig.RunExecute( Sender: TObject );
begin

  if FShutDown then Exit;
  var intfProject   := GetActiveProject;
  if intfProject = nil then raise EConsoleError.Create( 'Run in Console needs an open project' );
  ShowWindow;
  // A program still running would take the command as its own input
  if Running and not FSession.AtPrompt then
  begin
    Note( 'The console is busy: wait for its prompt, or Stop it, then Run in Console again' );
    Exit;
  end;
  var sProgram      := ProjectRunPath( intfProject, cHostApplicationOption );
  if sProgram = '' then sProgram := intfProject.ProjectOptions.TargetName;
  var sFolder       := ProjectRunPath( intfProject, cWorkingFolderOption );
  var bOwnFolder    := sFolder = '';
  if bOwnFolder then sFolder := ExtractFileDir( sProgram );
  // These before the make, which can take minutes.  First what no shell could run
  if not SameText( ExtractFileExt( sProgram ), '.exe' ) then
  begin
    Note( Format( '%s builds %s, which cannot be run on its own: name a host application in Run > Parameters',
      [ ExtractFileName( intfProject.FileName ), ExtractFileName( sProgram ) ] ) );
    Exit;
  end;
  // RunProgramCommand checks the paths again for the shell then running
  var eShell        := Settings.Shell;
  if Running then eShell := FSession.Shell;
  CheckRunProgramPaths( eShell, sProgram, sFolder );
  // Wait False: the progress dialog closes by itself on success instead of waiting for OK
  if not intfProject.ProjectBuilder.BuildProject( cmOTAMake, False, True ) then
  begin
    Note( 'Make failed: ' + ExtractFileName( intfProject.FileName ) + ' was not run' );
    Exit;
  end;
  // Checked again: the make pumps messages, so a command typed meanwhile may be running now
  if FShutDown then Exit;
  if Running and not FSession.AtPrompt then
  begin
    Note( 'The console became busy during the make: wait for its prompt, or Stop it, then Run in Console again' );
    Exit;
  end;
  if not TFile.Exists( sProgram ) then
  begin
    Note( sProgram + ' does not exist' );
    Exit;
  end;
  if not bOwnFolder and not TDirectory.Exists( sFolder ) then
  begin
    Note( Format( 'The working directory in Run > Parameters does not exist: %s', [ sFolder ] ) );
    Exit;
  end;
  // As the IDE's Run does: the choice in the Start Parameters toolbar, else the project's own
  var sParameters   := '';
  if not TStartParameterControl.GetActiveParams( sParameters, True ) then
    sParameters     := ProjectRunValue( intfProject, cRunParamsOption );
  if not Running then StartConsole;
  // They would have to be set in the shell, where they would stay for whatever is run there next
  if Trim( ProjectRunValue( intfProject, cEnvironmentOption ) ) <> '' then
    Note( 'Run in Console does not use the environment variables set in Run > Parameters' );
  FSession.SendLine( RunProgramCommand( FSession.Shell, sProgram, sParameters, sFolder ) );

end;

end.
