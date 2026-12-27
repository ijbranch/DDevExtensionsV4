{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ModuleData;

/// <summary>
/// Per-module bookkeeping layer that tracks every IOTAModule open in the IDE, hangs an
/// arbitrary key/value bucket off each one and broadcasts module lifecycle events (destroyed,
/// before/after save, modified, renamed) to subscribed TModuleDataNotifier objects.
/// Use ModuleDataList to access the singleton instance.
/// </summary>

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, System.Generics.Collections, ToolsAPI, Vcl.Forms,
  IDENotifiers, IndexedLifetime, IntervalTimer, StartupNotices;

type
  /// <summary>Forward declaration of the module-data registry.</summary>
  TModuleDataList = class;

  /// <summary>Per-module record installed as an IOTAModuleNotifier; holds an arbitrary bucket dictionary keyed by TObject.</summary>
  TModuleData = class( TInterfacedObject, IOTANotifier, IOTAModuleNotifier )
  private
    /// <summary>Owning registry.</summary>
    FOwner: TModuleDataList;
    /// <summary>The module notifier's registration: nil until <c>AddNotifier</c> has returned ( so a constructor that
    /// raises leaves nothing to remove ), and nil again once <c>Detach</c> has run.</summary>
    FRegistration: TIndexedLifetime;
    /// <summary>The wrapped IOTAModule.</summary>
    FModule: IOTAModule;
    /// <summary>Lazily-created bucket dictionary (key TObject -> value TObject).</summary>
    FBucket: TBucketList;
    /// <summary>Cached filename used to detect renames.</summary>
    FFilename: string;
    /// <summary>Indexed-property getter for the bucket dictionary.</summary>
    /// <param name="Index">Key object, usually the subscriber that stored the value.</param>
    /// <returns>The stored object, or nil when none is stored.</returns>
    function GetBucket( Index: TObject ): TObject;
    /// <summary>Indexed-property setter; assigning nil removes the entry.</summary>
    /// <param name="Index">Key object.</param>
    /// <param name="Value">Object to store; nil removes the entry.  Not owned.</param>
    procedure SetBucket( Index: TObject; const Value: TObject );
  protected
    { IOTAModuleNotifier }
    /// <summary>IOTAModuleNotifier: forwards the event to the owning registry.</summary>
    procedure AfterSave;
    /// <summary>IOTAModuleNotifier: forwards the event to the owning registry.</summary>
    procedure BeforeSave;
    /// <summary>IOTAModuleNotifier: always returns True (overwrite allowed).</summary>
    /// <returns>Always True: the module may be overwritten.</returns>
    function CheckOverwrite: Boolean;
    /// <summary>IOTANotifier: handles the module-destroyed event and detaches.</summary>
    procedure Destroyed;
    /// <summary>IOTAModuleNotifier: forwards the event to the owning registry.</summary>
    procedure Modified;
    /// <summary>IOTAModuleNotifier: forwards the rename event and updates FFilename.</summary>
    /// <param name="NewName">New file name of the module.</param>
    procedure ModuleRenamed( const NewName: string );
  public
    /// <summary>Registers this object as a notifier on AModule and adds it to AOwner.</summary>
    /// <param name="AOwner">Registry that lists this entry.</param>
    /// <param name="AModule">Module to watch.</param>
    constructor Create( AOwner: TModuleDataList; AModule: IOTAModule );
    /// <summary>Removes the notifier and frees the bucket dictionary.</summary>
    destructor Destroy; override;
    /// <summary>
    /// Raises the Destroying event once and unregisters from the IDE.  The IDE then drops its
    /// reference, which normally frees this object, so the caller must hold its own interface
    /// reference across the call and must not touch the object afterwards without one.
    /// </summary>
    procedure Detach;

    /// <summary>Indexed access to the bucket dictionary; assigning nil removes the entry.</summary>
    property Bucket[ Index: TObject ]: TObject read GetBucket write SetBucket;

    /// <summary>The wrapped IOTAModule.</summary>
    property Module: IOTAModule read FModule;
    /// <summary>Last-known filename of the module.</summary>
    property Filename: string read FFilename;
  end;

  /// <summary>Event signature for module lifecycle notifications (modified, save, destroying).</summary>
  TModuleDataEvent = procedure( Data: TModuleData ) of object;
  /// <summary>Event signature raised when a module is renamed; NewName is the new filename.</summary>
  TModuleDataRenamedEvent = procedure( Data: TModuleData; const NewName: string ) of object;

  /// <summary>Subscriber object that registers itself with the module registry on construction.</summary>
  TModuleDataNotifier = class( TObject )
  public
    /// <summary>Raised when a module is being destroyed.</summary>
    Destroying: TModuleDataEvent;
    /// <summary>Raised before a module is saved.</summary>
    BeforeSave: TModuleDataEvent;
    /// <summary>Raised after a module has been saved.</summary>
    AfterSave: TModuleDataEvent;
    /// <summary>Raised whenever the IDE marks the module as modified.</summary>
    Modified: TModuleDataEvent;
    /// <summary>Raised when a module is renamed.</summary>
    Renamed: TModuleDataRenamedEvent;

    /// <summary>Registers this notifier with the module registry singleton.</summary>
    constructor Create;
    /// <summary>Unregisters this notifier from the module registry.</summary>
    destructor Destroy; override;
  end;

  /// <summary>
  /// Registry of TModuleData entries plus a subscriber list of TModuleDataNotifier objects.
  /// On construction it scans every currently open module, and it scans again when the IDE reports a
  /// file opened and every three seconds: not every new module is announced ( File > New > Unit ), and
  /// a feature that only subscribes would otherwise miss that module's saves.
  /// </summary>
  TModuleDataList = class( TObject )
  private
    /// <summary>
    /// Non-owning list of the live TModuleData instances.  They are reference-counted (the IDE
    /// holds each one through AddNotifier) and remove themselves when freed, so the list must never
    /// free them: freeing one the IDE still references raised EInvalidPointer.
    /// </summary>
    FList: TObjectList;
    /// <summary>Subscriber list of TModuleDataNotifier objects.</summary>
    FNotifiers: TList;
    /// <summary>IDE notifier that triggers UpdateModules whenever a file is opened.</summary>
    FIDENotifier: TIDENotifier;
    /// <summary>Repeats the scan.</summary>
    FScanTimer: IIntervalTimer;
    /// <summary>The last scan failure written to the debug log, so one that repeats at every scan is written once.</summary>
    FLoggedScanFailure: string;
    /// <summary>The exception classes of the scan failures the user has been told of, or is about to be.  By class: a
    /// message can hold an address or a file name, and one fault would then open a box every three seconds.</summary>
    FToldScanFailures: TArray<string>;
    /// <summary>Scan failures the user has not been told of yet; the next tick of the timer does.</summary>
    FWaitingNotices: TArray<TPair<string, TNoticeKind>>;
    /// <summary>Notes that a module could not be given its entry: logged when it changes, and kept for the user the first time
    /// its exception class comes.</summary>
    /// <param name="AFileName">The module's file, or empty when it could not be asked.</param>
    /// <param name="E">What was raised.</param>
    procedure NoteScanFailure( const AFileName: string; const E: Exception );
    /// <summary>The timer's tick: scans, then tells the user what is new.  Told here only, as a box pumps messages: one opened
    /// within the scan, inside an IDE notification or while the registry is being made could change either under it.</summary>
    procedure ScanAndTell;
    /// <summary>Indexed accessor by module; lazily creates a TModuleData for unseen modules.</summary>
    /// <param name="Module">Module to look up.</param>
    /// <returns>The module's entry; created and registered as a notifier on first use.</returns>
    function GetModuleData( const Module: IOTAModule ): TModuleData;
    /// <summary>Subscriber accessor.</summary>
    /// <param name="Index">Zero-based subscriber index.</param>
    /// <returns>The subscriber at Index.</returns>
    function GetNotifier( Index: Integer ): TModuleDataNotifier;
    /// <summary>Number of registered subscribers.</summary>
    /// <returns>Number of registered subscribers.</returns>
    function GetNotifierCount: Integer;
  protected
    /// <summary>Walks IOTAModuleServices.Modules and ensures a TModuleData exists for each entry.</summary>
    procedure UpdateModules;

    /// <summary>Broadcasts the Destroying event to every subscriber.</summary>
    /// <param name="Data">The module the event concerns.</param>
    procedure ModuleDestroying( Data: TModuleData ); virtual;
    /// <summary>Broadcasts the BeforeSave event to every subscriber.</summary>
    /// <param name="Data">The module the event concerns.</param>
    procedure ModuleBeforeSave( Data: TModuleData ); virtual;
    /// <summary>Broadcasts the AfterSave event to every subscriber.</summary>
    /// <param name="Data">The module the event concerns.</param>
    procedure ModuleAfterSave( Data: TModuleData ); virtual;
    /// <summary>Broadcasts the Modified event to every subscriber.</summary>
    /// <param name="Data">The module the event concerns.</param>
    procedure ModuleModified( Data: TModuleData ); virtual;
    /// <summary>Broadcasts the Renamed event to every subscriber.</summary>
    /// <param name="Data">The module being renamed.</param>
    /// <param name="NewName">New file name.</param>
    procedure ModuleRenamed( Data: TModuleData; const NewName: string ); virtual;

    /// <summary>
    /// Copy of the subscriber list for a broadcast: a handler may free a subscriber (its own or
    /// another) and shrink FNotifiers, so broadcasts iterate the copy and skip any subscriber that
    /// is no longer registered.
    /// </summary>
    /// <returns>The subscribers registered when the broadcast started.</returns>
    function NotifierSnapshot: TArray<TModuleDataNotifier>;

    /// <summary>Number of registered subscribers.</summary>
    property NotifierCount: Integer read GetNotifierCount;
    /// <summary>Indexed accessor for subscribers.</summary>
    property Notifiers[ Index: Integer ]: TModuleDataNotifier read GetNotifier;

    /// <summary>Adds a subscriber; usually called by TModuleDataNotifier.Create.</summary>
    /// <param name="ANotifier">Subscriber to add.</param>
    procedure AddNotifier( ANotifier: TModuleDataNotifier );
    /// <summary>Removes a subscriber; usually called by TModuleDataNotifier.Destroy.</summary>
    /// <param name="ANotifier">Subscriber to remove; not freed.</param>
    procedure RemoveNotifier( ANotifier: TModuleDataNotifier );
  protected
    /// <summary>IDE file-notification handler; calls UpdateModules whenever a file is opened.</summary>
    /// <param name="NotifyCode">The kind of file event.</param>
    /// <param name="FileName">File the event concerns.</param>
    /// <param name="Cancel">Not changed.</param>
    procedure FileNotification( NotifyCode: TOTAFileNotification; const FileName: string;
      var Cancel: Boolean );
  public
    /// <summary>Initialises the registry, populates it from currently open modules and installs the IDE notifier.</summary>
    constructor Create;
    /// <summary>Releases the registry, the IDE notifier and the subscriber list.</summary>
    destructor Destroy; override;

    /// <summary>Default indexed accessor mapping IOTAModule to the matching TModuleData (created on demand).</summary>
    property ModuleData[ const Module: IOTAModule ]: TModuleData read GetModuleData; default;
  end;

/// <summary>Returns the lazily-instantiated module-registry singleton.</summary>
/// <returns>The registry, created on first use.</returns>
/// <exception cref="EInvalidOperation">Called after <see cref="ShutdownModuleData"/>: the registry is never made
/// again during shutdown, where nothing would take its module notifiers out of the IDE.</exception>
function ModuleDataList: TModuleDataList;

/// <summary>
/// Frees the registry, which takes every module notifier out of the IDE.  Called by <c>Main.UninstallHooks</c> after
/// the features have unloaded, while the IDE's services still exist ( it used to wait for unit finalization, at DLL
/// unload ).  Afterwards <see cref="ModuleDataList"/> refuses to make a new one.  Does nothing when no registry was
/// made.
/// </summary>
procedure ShutdownModuleData;

implementation

uses
  Winapi.Windows, System.StrUtils, FaultRules;

const
  /// <summary>Milliseconds between two scans of the open modules.</summary>
  cScanInterval     = 3000;

var
  /// <summary>The registry: made on first use, freed by ShutdownModuleData ( or finalization, after a start-up that
  /// never reached the teardown ).</summary>
  GlobalModuleDataList: TModuleDataList;
  /// <summary>Set by ShutdownModuleData: from then on the registry is never made again.</summary>
  ModuleDataShutDown: Boolean;

function ModuleDataList: TModuleDataList;
begin
  if not Assigned( GlobalModuleDataList ) then
  begin
    if ModuleDataShutDown then
      raise EInvalidOperation.Create( 'ModuleData: the registry was asked for after ShutdownModuleData' );
    GlobalModuleDataList := TModuleDataList.Create;
  end;
  Result            := GlobalModuleDataList;
end;

procedure ShutdownModuleData;
begin
  ModuleDataShutDown := True;
  // The global is cleared only after the destructor: a subscriber freed while it runs ( from a Destroying handler )
  // must still find the list to remove itself from, or a later broadcast would call it after it was freed
  try
    GlobalModuleDataList.Free;
  finally
    GlobalModuleDataList := nil;
  end;
end;

{ TModuleDataList }

constructor TModuleDataList.Create;
begin
  inherited Create;
  FList             := TObjectList.Create( False );
  FNotifiers        := TList.Create;
  UpdateModules;
  FIDENotifier      := TIDENotifier.Create;
  FIDENotifier.OnFileNotification := FileNotification;
  FScanTimer        := TIntervalTimer.Create( cScanInterval, ScanAndTell );
  FScanTimer.Restart;
end;

destructor TModuleDataList.Destroy;
begin
  FScanTimer        := nil;
  FIDENotifier.Free;

  // Unregister every entry the IDE still holds; dropping the IDE's reference frees it, and it
  // extracts itself from FList.
  // Downwards, because each entry extracts itself from FList when it is freed.
  for var iIndex: Integer := FList.Count - 1 downto 0 do
  begin
    if ( iIndex >= FList.Count ) then
      Continue;
    var oData       := TModuleData( FList[ iIndex ] );
    var oKeepAlive: IInterface := oData;
    oData.Detach;
    oKeepAlive      := nil; // may free oData now, while FList still exists
  end;

  FNotifiers.Free;
  // Anything left is still referenced by the IDE and must not be freed here; cut its link to this
  // list, so its later Destroy ( or a late notification ) does not reach freed memory.
  for var iIndex: Integer := 0 to FList.Count - 1 do
    TModuleData( FList[ iIndex ] ).FOwner := nil;
  FList.Free;
  inherited Destroy;
end;

function TModuleDataList.GetModuleData( const Module: IOTAModule ): TModuleData;
var
  i                 : Integer;
begin
  for i := 0 to FList.Count - 1 do
  begin
    Result          := TModuleData( FList[ i ] );
    if Result.Module = Module then
      Exit;
  end;
  Result            := TModuleData.Create( Self, Module );
end;

procedure TModuleDataList.ModuleDestroying( Data: TModuleData );
begin
  // Every subscriber is called; the first exception is re-raised afterwards.
  var oFirstError: Exception := nil;
  for var oNotifier in NotifierSnapshot do
    if ( FNotifiers.IndexOf( oNotifier ) >= 0 ) and Assigned( oNotifier.Destroying ) then
      try
        oNotifier.Destroying( Data );
      except
        on E: Exception do
          KeepFirstSubscriberError( oFirstError, 'Destroying', E );
      end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TModuleDataList.ModuleBeforeSave( Data: TModuleData );
begin
  // Every subscriber is called; the first exception is re-raised afterwards.
  var oFirstError: Exception := nil;
  for var oNotifier in NotifierSnapshot do
    if ( FNotifiers.IndexOf( oNotifier ) >= 0 ) and Assigned( oNotifier.BeforeSave ) then
      try
        oNotifier.BeforeSave( Data );
      except
        on E: Exception do
          KeepFirstSubscriberError( oFirstError, 'BeforeSave', E );
      end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TModuleDataList.ModuleAfterSave( Data: TModuleData );
begin
  // Every subscriber is called; the first exception is re-raised afterwards.
  var oFirstError: Exception := nil;
  for var oNotifier in NotifierSnapshot do
    if ( FNotifiers.IndexOf( oNotifier ) >= 0 ) and Assigned( oNotifier.AfterSave ) then
      try
        oNotifier.AfterSave( Data );
      except
        on E: Exception do
          KeepFirstSubscriberError( oFirstError, 'AfterSave', E );
      end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TModuleDataList.ModuleModified( Data: TModuleData );
begin
  // Every subscriber is called; the first exception is re-raised afterwards.
  var oFirstError: Exception := nil;
  for var oNotifier in NotifierSnapshot do
    if ( FNotifiers.IndexOf( oNotifier ) >= 0 ) and Assigned( oNotifier.Modified ) then
      try
        oNotifier.Modified( Data );
      except
        on E: Exception do
          KeepFirstSubscriberError( oFirstError, 'Modified', E );
      end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TModuleDataList.ModuleRenamed( Data: TModuleData; const NewName: string );
begin
  // Every subscriber is called; the first exception is re-raised afterwards.
  var oFirstError: Exception := nil;
  for var oNotifier in NotifierSnapshot do
    if ( FNotifiers.IndexOf( oNotifier ) >= 0 ) and Assigned( oNotifier.Renamed ) then
      try
        oNotifier.Renamed( Data, NewName );
      except
        on E: Exception do
          KeepFirstSubscriberError( oFirstError, 'Renamed', E );
      end;
  if ( oFirstError <> nil ) then
    raise oFirstError;
end;

procedure TModuleDataList.AddNotifier( ANotifier: TModuleDataNotifier );
begin
  FNotifiers.Add( ANotifier );
end;

procedure TModuleDataList.RemoveNotifier( ANotifier: TModuleDataNotifier );
begin
  FNotifiers.Extract( ANotifier );
end;

function TModuleDataList.GetNotifier( Index: Integer ): TModuleDataNotifier;
begin
  Result            := TModuleDataNotifier( FNotifiers[ Index ] );
end;

function TModuleDataList.NotifierSnapshot: TArray<TModuleDataNotifier>;
begin
  SetLength( Result, FNotifiers.Count );
  for var iIndex: Integer := 0 to FNotifiers.Count - 1 do
    Result[ iIndex ] := TModuleDataNotifier( FNotifiers[ iIndex ] );
end;

function TModuleDataList.GetNotifierCount: Integer;
begin
  Result            := FNotifiers.Count;
end;

procedure TModuleDataList.NoteScanFailure( const AFileName: string; const E: Exception );
begin
  var sFailure      := Format( '%s ( %s )', [ E.Message, E.ClassName ] );
  if AFileName <> '' then
    sFailure        := AFileName + ': ' + sFailure;
  if sFailure <> FLoggedScanFailure then
    OutputDebugString( PChar( 'DDevExtensions: an open module cannot be watched: ' + sFailure ) );
  FLoggedScanFailure := sFailure;

  if MatchText( E.ClassName, FToldScanFailures ) then
    Exit;
  FToldScanFailures := FToldScanFailures + [ E.ClassName ];
  var eKind         := nkWarning;
  if IsOurFault( E ) then
    eKind           := nkError;
  FWaitingNotices   := FWaitingNotices + [ TPair<string, TNoticeKind>.Create( 'DDevExtensions could not start watching an open file:' +
    sLineBreak + sLineBreak + sFailure + sLineBreak + sLineBreak + 'What it does when a file is saved or closed, such as Compile ' +
    'Backup and the DFM Link Guard, may not work for that file.  This is shown once for each kind of error until the IDE is ' +
    'restarted.', eKind ) ];
end;

procedure TModuleDataList.ScanAndTell;
begin
  UpdateModules;
  // Taken out of the field first, and nothing of this object is used once a box has been up: it may be gone by then
  var aNotices      := FWaitingNotices;
  FWaitingNotices   := nil;
  for var rNotice in aNotices do
    UserNotices.Add( rNotice.Key, rNotice.Value );
end;

procedure TModuleDataList.UpdateModules;
var
  Modules           : IOTAModuleServices;
  i                 : Integer;
begin
  { Create TModuleData objects for all opened modules }
  if Supports( BorlandIDEServices, IOTAModuleServices, Modules ) then
  begin
    for i := 0 to Modules.ModuleCount - 1 do
    begin
      // One module the IDE will not take a notifier for must not cost the others theirs.  Not raised: this runs from
      // a timer and inside an IDE notification, and would put up the same error box again and again.
      var sFileName := '';
      try
        var oModule := Modules.Modules[ i ];
        sFileName   := oModule.FileName;
        ModuleData[ oModule ];
      except
        on E: Exception do
          NoteScanFailure( sFileName, E );
      end;
    end;
  end;
end;

procedure TModuleDataList.FileNotification(
  NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean );
begin
  case NotifyCode of
    ofnFileOpened:
      UpdateModules;
  end; // every other event brings no new module
end;

{ TModuleData }

constructor TModuleData.Create( AOwner: TModuleDataList; AModule: IOTAModule );
begin
  inherited Create;
  FOwner            := AOwner;
  FOwner.FList.Add( Self );
  FModule           := AModule;
  FFilename         := Module.FileName;
  // The remover keeps its own reference to the module, so it can still remove the notifier after Destroyed has
  // cleared FModule; Unregister and Abandon let go of it
  FRegistration     := TIndexedLifetime.Create( nil, AModule.AddNotifier( Self ),
    procedure( const AIndex: Integer )
    begin
      AModule.RemoveNotifier( AIndex );
    end );
end;

destructor TModuleData.Destroy;
begin
  // Normally Detach has run ( Destroyed, or the registry's destructor ) and FRegistration is nil
  if ( FRegistration <> nil ) then
  begin
    try
      if ( FOwner <> nil ) then
        FOwner.ModuleDestroying( Self );
    except
      Application.HandleException( Self );
    end;
  end;
  try
    if ( FOwner <> nil ) then
      FOwner.FList.Extract( Self );
    FBucket.Free;
    TIndexedLifetime.ReleaseAndNil( FRegistration );
  finally
    inherited Destroy;
  end;
end;

procedure TModuleData.Detach;
begin
  if ( FRegistration = nil ) then
    Exit; // never registered, or detached already

  // Take the registration out of the field first: if the event or RemoveNotifier comes back here ( the module's
  // Destroyed, or the IDE dropping its last reference so Destroy runs ), it finds nothing left to do
  var oRegistration := FRegistration;
  FRegistration     := nil;
  try
    try
      if ( FOwner <> nil ) then
        FOwner.ModuleDestroying( Self );
    except
      Application.HandleException( Self );
    end;
  finally
    TIndexedLifetime.ReleaseAndNil( oRegistration );
  end;
end;

procedure TModuleData.Destroyed;
begin
  // Hold a reference until this method returns: RemoveNotifier may drop the IDE's last one,
  // and the fields below must not be written after the object has been freed.
  var oKeepAlive: IInterface := Self;
  Detach;
  FModule           := nil;
end;

function TModuleData.CheckOverwrite: Boolean;
begin
  Result            := True;
end;

procedure TModuleData.BeforeSave;
begin
  if ( FOwner <> nil ) then
    FOwner.ModuleBeforeSave( Self );
end;

procedure TModuleData.AfterSave;
begin
  if ( FOwner <> nil ) then
    FOwner.ModuleAfterSave( Self );
end;

procedure TModuleData.Modified;
begin
  if ( FOwner <> nil ) then
    FOwner.ModuleModified( Self );
end;

procedure TModuleData.ModuleRenamed( const NewName: string );
begin
  if ( FOwner <> nil ) then
    FOwner.ModuleRenamed( Self, NewName );
  FFilename         := NewName;
end;

function TModuleData.GetBucket( Index: TObject ): TObject;
begin
  if not Assigned( FBucket ) or not FBucket.Find( Index, Pointer( Result ) ) then
    Result          := nil;
end;

procedure TModuleData.SetBucket( Index: TObject; const Value: TObject );
begin
  if not Assigned( FBucket ) then
  begin
    if Value = nil then
      Exit;
    FBucket         := TBucketList.Create( bl128 );
  end;
  if FBucket.Exists( Index ) then
  begin
    if Value = nil then
      FBucket.Remove( Index )
    else
      FBucket.Data[ Index ] := Value;
  end
  else if Value <> nil then
    FBucket.Add( Index, Value );
end;

{ TModuleDataNotifier }

constructor TModuleDataNotifier.Create;
begin
  inherited Create;
  ModuleDataList.AddNotifier( Self );
end;

destructor TModuleDataNotifier.Destroy;
begin
  // Nil only once the registry is gone ( ShutdownModuleData, after every feature has unloaded ): there is nothing
  // to remove this subscriber from, and asking for the registry would try to make a new one
  if ( GlobalModuleDataList <> nil ) then
    GlobalModuleDataList.RemoveNotifier( Self );
  inherited Destroy;
end;

initialization

finalization
  FreeAndNil( GlobalModuleDataList );

end.

