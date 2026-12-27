{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IDENotifiers;

/// <summary>
/// Helper layer over IOTAIDENotifier that lets multiple subscribers receive BeforeCompile,
/// AfterCompile and FileNotification callbacks via Delphi-style event handlers without each
/// extension having to implement a separate ToolsAPI notifier.
/// </summary>

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, ToolsAPI, IndexedLifetime;

type
  /// <summary>Event raised before the IDE starts compiling Project. Set Cancel to True to abort.</summary>
  TBeforeCompileEvent = procedure( const Project: IOTAProject; IsCodeInsight: Boolean;
    var Cancel: Boolean ) of object;
  /// <summary>Event raised after the IDE has finished compiling Project; Succeeded reports the outcome.</summary>
  TAfterCompileEvent = procedure( const Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean ) of object;
  /// <summary>Event raised when the IDE notifies of a file-level event (open/close/save/...). Set Cancel to True to suppress the operation.</summary>
  TFileNotificationEvent = procedure( NotifyCode: TOTAFileNotification; const FileName: string;
    var Cancel: Boolean ) of object;

  /// <summary>
  /// Subscriber object that registers itself with the global IDE notifier list on construction and
  /// re-publishes ToolsAPI notifications via Delphi event properties.
  /// </summary>
  TIDENotifier = class( TObject )
  private
    /// <summary>Handler invoked before each compile.</summary>
    FOnBeforeCompile: TBeforeCompileEvent;
    /// <summary>Handler invoked when the IDE raises a file notification.</summary>
    FOnFileNotification: TFileNotificationEvent;
    /// <summary>Handler invoked after each compile.</summary>
    FOnAfterCompile: TAfterCompileEvent;
  protected
    /// <summary>Calls FOnBeforeCompile if assigned. Override to extend behaviour.</summary>
    /// <param name="Project">Project about to be compiled.</param>
    /// <param name="IsCodeInsight">True for a Code Insight background compile.</param>
    /// <param name="Cancel">Set to True to cancel the compile.</param>
    procedure BeforeCompile( const Project: IOTAProject; IsCodeInsight: Boolean; var Cancel: Boolean ); virtual;
    /// <summary>Calls FOnAfterCompile if assigned. Override to extend behaviour.</summary>
    /// <param name="Project">Project that was compiled.</param>
    /// <param name="Succeeded">True when the compile succeeded.</param>
    /// <param name="IsCodeInsight">True for a Code Insight background compile.</param>
    procedure AfterCompile( Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean ); virtual;
    /// <summary>Calls FOnFileNotification if assigned. Override to extend behaviour.</summary>
    /// <param name="NotifyCode">The kind of file event.</param>
    /// <param name="FileName">File the event concerns.</param>
    /// <param name="Cancel">Set to True to cancel the operation, where the IDE allows it.</param>
    procedure FileNotification( NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean ); virtual;
  public
    /// <summary>
    /// Registers this notifier with the IDE notifier list.
    /// </summary>
    /// <remarks>
    /// On both the 32-bit and the 64-bit IDE since 2026-12-13 ( from May 2026 the 64-bit IDE was skipped, after an
    /// AV in rtl370.bpl that a live test on 2026-12-13 no longer reproduced ).
    /// </remarks>
    /// <exception cref="EInvalidOperation">The shared list does not exist: created before StartIDENotifiers or after
    /// the list was freed at finalization.</exception>
    constructor Create;
    /// <summary>Unregisters this notifier from the IDE notifier list.</summary>
    destructor Destroy; override;

    /// <summary>Event raised before each project compile.</summary>
    property OnBeforeCompile: TBeforeCompileEvent read FOnBeforeCompile write FOnBeforeCompile;
    /// <summary>Event raised after each project compile.</summary>
    property OnAfterCompile: TAfterCompileEvent read FOnAfterCompile write FOnAfterCompile;
    /// <summary>Event raised on each ToolsAPI file notification.</summary>
    property OnFileNotification: TFileNotificationEvent read FOnFileNotification write FOnFileNotification;
  end;

/// <summary>
/// Collects subscriber exceptions during a broadcast so every subscriber is still called: the
/// first exception is kept ( taken over with AcquireExceptionObject ) for the caller to re-raise
/// after the loop, so EurekaLog and the IDE still see it; later ones are written to the debugger
/// output.  Call it only from inside an exception handler, passing the handled exception.
/// </summary>
/// <param name="AFirst">Holds the first exception; nil until one is kept.  The caller raises it after the loop.</param>
/// <param name="AEvent">Name of the notification being broadcast, for the log.</param>
/// <param name="E">The exception being handled.</param>
procedure KeepFirstSubscriberError( var AFirst: Exception; const AEvent: string; E: Exception );

/// <summary>
/// Creates the shared IDE notifier list and registers it with the IDE.  Called once by <c>Main.InstallHooks</c>,
/// before any feature starts, so the list exists at a known point instead of on first use.
/// </summary>
/// <exception cref="EInvalidOperation">The list has already been started.</exception>
procedure StartIDENotifiers;

/// <summary>
/// Takes the shared list out of the IDE, so no notification reaches a feature after this point.  Called first by
/// <c>Main.UninstallHooks</c>, while the IDE's services still exist ( Plus Pack's order: the event sources before
/// the features ).  The list itself stays until this unit's finalization, so subscribers freed later can still
/// unsubscribe.  Does nothing when the list was never started ( a start-up that failed before it ).
/// </summary>
procedure StopIDENotifiers;

implementation

uses
  Winapi.Windows;

procedure KeepFirstSubscriberError( var AFirst: Exception; const AEvent: string; E: Exception );
begin
  if ( AFirst = nil ) then
    AFirst          := Exception( AcquireExceptionObject )
  else
    OutputDebugString( PChar( Format( 'DDevExtensions: %s subscriber raised %s: %s', [ AEvent, E.ClassName, E.Message ] ) ) );
end;

type
  TIDENotifierList = class( TComponent, IOTANotifier, IOTAIDENotifier80, IOTAIDENotifier, IOTAIDENotifier50 )
  private
    /// <summary>The list's registration with the IDE: nil until <c>AddNotifier</c> has returned, so a constructor
    /// that raises leaves nothing to remove ( a bare index of 0 would have removed another expert's notifier ).
    /// </summary>
    FRegistration: TIndexedLifetime;
    FNotifiers: TList;
    function GetNotifier( Index: Integer ): TIDENotifier;
    function GetNotifierCount: Integer;
    function Snapshot: TArray<TIDENotifier>;
    function IsLive( ANotifier: TIDENotifier ): Boolean;
  protected
    property NotifierCount: Integer read GetNotifierCount;
    property Notifiers[ Index: Integer ]: TIDENotifier read GetNotifier;

    procedure AddNotifier( ANotifier: TIDENotifier );
    procedure RemoveNotifier( ANotifier: TIDENotifier );
    /// <summary>Removes the list's registration from the IDE; it keeps its subscribers.</summary>
    procedure Detach;
  protected
    { IOTAIDENotifier }
    procedure AfterCompile( Succeeded: Boolean ); overload;
    procedure AfterSave;
    procedure BeforeCompile( const Project: IOTAProject; var Cancel: Boolean ); overload;
    procedure BeforeSave;
    procedure Destroyed;
    procedure FileNotification( NotifyCode: TOTAFileNotification; const FileName: string;
      var Cancel: Boolean );
    procedure Modified;

    { IOTAIDENotifier50 }
    procedure BeforeCompile( const Project: IOTAProject; IsCodeInsight: Boolean;
      var Cancel: Boolean ); overload;
    procedure AfterCompile( Succeeded: Boolean; IsCodeInsight: Boolean ); overload;

    { IOTAIDENotifier80 }
    procedure AfterCompile( const Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean ); overload;
  public
    constructor Create; reintroduce;
    destructor Destroy; override;
  end;

var
  /// <summary>The shared list: created by StartIDENotifiers, freed in finalization.  Never created on first use: a
  /// subscriber freed after finalization used to create, and register with the IDE, a new list nothing removed.
  /// </summary>
  GlobalIDENotifierList: TIDENotifierList;

procedure StartIDENotifiers;
begin
  if ( GlobalIDENotifierList <> nil ) then
    raise EInvalidOperation.Create( 'IDENotifiers: StartIDENotifiers called twice' );
  GlobalIDENotifierList := TIDENotifierList.Create;
end;

procedure StopIDENotifiers;
begin
  if ( GlobalIDENotifierList = nil ) then
    Exit; // never started: the start-up failed before InstallHooks reached it, and DoneWizard still runs
  GlobalIDENotifierList.Detach;
end;

/// <summary>Frees the shared list at unit finalization, after the wizard has stopped it.  A subscriber still in it
/// outlived its feature's unload: it is written to the debugger output, and its later Destroy finds no list.</summary>
procedure FreeIDENotifierList;
begin
  if ( GlobalIDENotifierList = nil ) then
    Exit; // never started
  if ( GlobalIDENotifierList.NotifierCount > 0 ) then
    OutputDebugString( PChar( Format( 'DDevExtensions: IDENotifiers freed with %d subscriber(s) still in it',
      [ GlobalIDENotifierList.NotifierCount ] ) ) );
  FreeAndNil( GlobalIDENotifierList );
end;

{ TIDENotifierList }

constructor TIDENotifierList.Create;
begin
  inherited Create( nil );
  FNotifiers        := TList.Create;
  // The services are looked up again when removing, not held from here: holding them to DLL unload would be a new
  // reference at the moment the 64-bit IDE is most fragile
  FRegistration     := TIndexedLifetime.Create( nil, ( BorlandIDEServices as IOTAServices ).AddNotifier( Self ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAServices ).RemoveNotifier( AIndex );
    end );
end;

destructor TIDENotifierList.Destroy;
begin
  try
    TIndexedLifetime.ReleaseAndNil( FRegistration );
  finally
    FNotifiers.Free;
    inherited Destroy;
  end;
end;

procedure TIDENotifierList.AddNotifier( ANotifier: TIDENotifier );
begin
  FNotifiers.Add( ANotifier );
end;

procedure TIDENotifierList.RemoveNotifier( ANotifier: TIDENotifier );
begin
  FNotifiers.Extract( ANotifier );
end;

procedure TIDENotifierList.Detach;
begin
  // Through the field, so the IDE's Destroyed, called from inside RemoveNotifier, finds it nil and does not abandon
  // it; a second Detach finds nothing to remove
  TIndexedLifetime.ReleaseAndNil( FRegistration );
end;

function TIDENotifierList.GetNotifier( Index: Integer ): TIDENotifier;
begin
  Result            := TIDENotifier( FNotifiers[ Index ] );
end;

function TIDENotifierList.GetNotifierCount: Integer;
begin
  Result            := FNotifiers.Count;
end;

function TIDENotifierList.Snapshot: TArray<TIDENotifier>;
begin
  // A subscriber may free itself, or another, from inside its handler and shrink FNotifiers;
  // broadcasting over a copy keeps the loop's indexes valid.
  SetLength( Result, FNotifiers.Count );
  for var iIndex: Integer := 0 to FNotifiers.Count - 1 do
    Result[ iIndex ] := TIDENotifier( FNotifiers[ iIndex ] );
end;

function TIDENotifierList.IsLive( ANotifier: TIDENotifier ): Boolean;
begin
  // Skip a subscriber that an earlier handler of the same broadcast has freed.
  Result            := FNotifiers.IndexOf( ANotifier ) >= 0;
end;

procedure TIDENotifierList.FileNotification( NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean );
begin
  var oFirstError: Exception := nil;
  for var oNotifier in Snapshot do
  begin
    if not IsLive( oNotifier ) then
      Continue;
    try
      oNotifier.FileNotification( NotifyCode, FileName, Cancel );
    except
      on E: Exception do
        KeepFirstSubscriberError( oFirstError, 'FileNotification', E );
    end;
    if Cancel then
      Break;
  end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TIDENotifierList.AfterCompile( Succeeded: Boolean );
begin
end;

procedure TIDENotifierList.AfterSave;
begin
end;

procedure TIDENotifierList.BeforeCompile( const Project: IOTAProject; var Cancel: Boolean );
begin
end;

procedure TIDENotifierList.BeforeSave;
begin
end;

procedure TIDENotifierList.Destroyed;
begin
  // Nil while our own RemoveNotifier runs ( ReleaseAndNil clears the field first, and the IDE calls Destroyed from
  // inside RemoveNotifier ).  Otherwise the IDE has removed the notifier itself, and its index may already be
  // another expert's, so it must not be removed again.
  if FRegistration <> nil then
    FRegistration.Abandon;
end;

procedure TIDENotifierList.Modified;
begin
end;

procedure TIDENotifierList.AfterCompile( Succeeded, IsCodeInsight: Boolean );
begin
end;

procedure TIDENotifierList.BeforeCompile( const Project: IOTAProject;
  IsCodeInsight: Boolean; var Cancel: Boolean );
begin
  var oFirstError: Exception := nil;
  for var oNotifier in Snapshot do
  begin
    if not IsLive( oNotifier ) then
      Continue;
    try
      oNotifier.BeforeCompile( Project, IsCodeInsight, Cancel );
    except
      on E: Exception do
        KeepFirstSubscriberError( oFirstError, 'BeforeCompile', E );
    end;
    if Cancel then
      Break;
  end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TIDENotifierList.AfterCompile( const Project: IOTAProject; Succeeded: Boolean; IsCodeInsight: Boolean );
begin
  var oFirstError: Exception := nil;
  for var oNotifier in Snapshot do
  begin
    if not IsLive( oNotifier ) then
      Continue;
    try
      oNotifier.AfterCompile( Project, Succeeded, IsCodeInsight );
    except
      on E: Exception do
        KeepFirstSubscriberError( oFirstError, 'AfterCompile', E );
    end;
  end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

{ TIDENotifier }

constructor TIDENotifier.Create;
begin
  inherited Create;
  // Registered on the 64-bit IDE too since 2026-12-13.  From May to December 2026 it was not: registering it then
  // made the 64-bit IDE AV in rtl370.bpl during "Checking project dependencies..." of any Win64 build.  A live test
  // on 2026-12-13 ( Win64 builds, compile and file callbacks delivered, clean close ) no longer reproduced it.
  if ( GlobalIDENotifierList = nil ) then
    raise EInvalidOperation.Create( 'IDENotifiers: a subscriber was created before StartIDENotifiers or after the ' +
      'list was freed' );
  GlobalIDENotifierList.AddNotifier( Self );
end;

destructor TIDENotifier.Destroy;
begin
  // Nil only after this unit's finalization, which reported this subscriber as left over: nothing is left to remove
  // it from, and the list is never made again here
  if ( GlobalIDENotifierList <> nil ) then
    GlobalIDENotifierList.RemoveNotifier( Self );
  inherited Destroy;
end;

procedure TIDENotifier.AfterCompile( Project: IOTAProject; Succeeded, IsCodeInsight: Boolean );
begin
  if Assigned( FOnAfterCompile ) then
    FOnAfterCompile( project, Succeeded, IsCodeInsight );
end;

procedure TIDENotifier.BeforeCompile( const Project: IOTAProject;
  IsCodeInsight: Boolean; var Cancel: Boolean );
begin
  if Assigned( FOnBeforeCompile ) then
    FOnBeforeCompile( Project, IsCodeInsight, Cancel );
end;

procedure TIDENotifier.FileNotification( NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean );
begin
  if Assigned( FOnFileNotification ) then
    FOnFileNotification( NotifyCode, FileName, Cancel );
end;

initialization

finalization
  FreeIDENotifierList;

end.

