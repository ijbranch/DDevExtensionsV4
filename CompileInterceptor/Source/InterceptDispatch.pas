{******************************************************************************}
{*                                                                            *}
{* CompileInterceptor IDE Plugin                                              *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit InterceptDispatch;

/// <summary>
/// The interceptor registry and event dispatch behind <c>TCompileInterceptorServices</c>, free of any IDE
/// dependency so it can be unit-tested.
/// </summary>
/// <remarks>
/// <para>Each registration is one record (interface, id, options), so a removal can never leave the three
/// out of step.  An interceptor that raises is removed by its id, logged, and the event carries on.</para>
/// <para>Thread safety: the compiler calls the dispatchers on its own thread (background compilation) while
/// plug-ins register and unregister on the main thread.  Every dispatcher works on a snapshot taken under a
/// read lock and calls the interceptors with no lock held, so an interceptor may synchronise with the main
/// thread without deadlocking it.</para>
/// </remarks>

interface

uses
  System.SysUtils, System.SyncObjs, System.Contnrs, System.Generics.Collections, InterceptIntf;

type
  /// <summary>One registered interceptor.</summary>
  TInterceptorEntry = record
    /// <summary>Registration id handed back to the plug-in.</summary>
    Id: Integer;
    /// <summary>The plug-in's interceptor.</summary>
    Interceptor: ICompileInterceptor;
    /// <summary>The <c>CIO_*</c> options the interceptor reported at registration.</summary>
    Options: TCompileInterceptOptions;
  end;

  /// <summary>
  /// The dispatches in progress, on any thread.  An interceptor's owner frees it once it is unregistered, reference
  /// counted or not, so the registry must first see every dispatch end that may still hold it.
  /// </summary>
  TRunningCalls = class( TObject )
  private type
    /// <summary>One dispatch in progress.</summary>
    TRunningCall = record
      /// <summary>The thread it runs on.</summary>
      ThreadId: TThreadID;
      /// <summary>Its place in the order of all dispatches.</summary>
      Serial: UInt64;
    end;
  private
    /// <summary>The dispatches in progress, oldest first; guarded by this object's monitor.</summary>
    FCalls: TList<TRunningCall>;
    /// <summary>Serial of the last dispatch that began.</summary>
    FLastSerial: UInt64;
    /// <summary>Whether another thread is still in a dispatch.  Call it holding the monitor.</summary>
    /// <param name="ALastSerial">The last dispatch that counts.</param>
    /// <returns>True when one is.</returns>
    function OthersRunning( ALastSerial: UInt64 ): Boolean;
  public
    /// <summary>Creates it with no dispatch in progress.</summary>
    constructor Create;
    /// <summary>Frees the list.</summary>
    destructor Destroy; override;
    /// <summary>The calling thread begins a dispatch; a dispatch may begin inside another.</summary>
    procedure Enter;
    /// <summary>The calling thread ends its innermost dispatch.</summary>
    procedure Leave;
    /// <summary>
    /// Waits until the dispatches that run on other threads now have ended.  The calling thread's own do not count: it
    /// would wait for itself.
    /// </summary>
    /// <param name="ATimeoutMs">The longest wait, in milliseconds.</param>
    /// <returns>False when one was still running at the end of that time.</returns>
    function WaitForOthers( ATimeoutMs: Cardinal ): Boolean;
  end;

  /// <summary>Registry of compile interceptors and the dispatch of compiler events to them.</summary>
  TInterceptorRegistry = class( TObject )
  private
    /// <summary>Guards <see cref="FEntries"/> and <see cref="FLastId"/>.</summary>
    FLock: TLightweightMREW;
    /// <summary>Registered interceptors in registration order; the last one is asked first.</summary>
    FEntries: TArray<TInterceptorEntry>;
    /// <summary>Last id handed out.</summary>
    FLastId: Integer;
    /// <summary>OR of every registered interceptor's options; read without the lock (an aligned 32-bit value).</summary>
    FOptionsUnion: TCompileInterceptOptions;
    /// <summary>The dispatches in progress.</summary>
    FCalls: TRunningCalls;
    /// <summary>Recomputes <see cref="FOptionsUnion"/>; the caller holds the write lock.</summary>
    procedure RecomputeOptions;
    /// <summary>Returns a copy of the registrations, taken under the read lock.</summary>
    /// <returns>The registrations at the time of the call.</returns>
    function Snapshot: TArray<TInterceptorEntry>;
    /// <summary>Takes a registration out; a dispatch in progress may go on calling it.</summary>
    /// <param name="Id">Registration id.</param>
    /// <returns>True when it was registered.</returns>
    function Remove( Id: Integer ): Boolean;
    /// <summary>Removes an interceptor that raised during dispatch, and logs why.</summary>
    /// <param name="Id">Registration id of the interceptor.</param>
    /// <param name="ExceptObj">
    /// The raised object (<c>ExceptObject</c>).  An interceptor living in another module with its own RTL (DDevExtensions
    /// uses rtl370.bpl, this DLL links its own) raises an object of that module's <c>Exception</c> class, which is not
    /// this module's <c>Exception</c>; it is logged by class name only.
    /// </param>
    /// <param name="EventName">Name of the event being dispatched, for the log line.</param>
    procedure RemoveBroken( Id: Integer; ExceptObj: TObject; const EventName: string );
  public
    /// <summary>Creates an empty registry.</summary>
    constructor Create;
    /// <summary>Frees the registry and releases the interceptors still registered.</summary>
    destructor Destroy; override;
    /// <summary>Registers an interceptor.</summary>
    /// <param name="Interceptor">The interceptor; nil is refused.</param>
    /// <returns>The registration id (1 or more), or -1 when nothing was registered.</returns>
    function Register( const Interceptor: ICompileInterceptor ): Integer;
    /// <summary>
    /// Removes the registration with the given id, then waits until no other thread is in a call to it, so the caller
    /// can free the interceptor.  It waits 5 seconds at most: a thread that was killed, or that waits for this one,
    /// never ends its call, and the IDE must still close.  Called from inside the interceptor's own call, it does not
    /// wait for that call.
    /// </summary>
    /// <param name="Id">Registration id from <see cref="Register"/>.</param>
    /// <returns>True when a registration was removed; False for an unknown or already removed id.</returns>
    function Unregister( Id: Integer ): Boolean;
    /// <summary>Number of registered interceptors.</summary>
    /// <returns>The count.</returns>
    function Count: Integer;
    /// <summary>True when at least one registered interceptor reports any of the given options.</summary>
    /// <param name="Mask">One or more <c>CIO_*</c> flags.</param>
    /// <returns>True when any registered interceptor has one of the flags.</returns>
    function HasOption( Mask: TCompileInterceptOptions ): Boolean;

    /// <summary>Asks the interceptors (newest first) to supply a virtual file for <paramref name="Filename"/>.</summary>
    /// <param name="Filename">The file the compiler is opening.</param>
    /// <param name="Stream">The virtual content, or nil.</param>
    /// <returns>True when an interceptor answered; with a nil <paramref name="Stream"/> the file is hidden.</returns>
    function OpenVirtualFile( const Filename: string; out Stream: IVirtualStream ): Boolean;
    /// <summary>Asks the interceptors (newest first) to supply a virtual output stream for <paramref name="Filename"/>.</summary>
    /// <param name="Filename">The file the compiler is creating.</param>
    /// <param name="Stream">The virtual output, or nil.</param>
    /// <returns>True when an interceptor answered.</returns>
    function CreateVirtualFile( const Filename: string; out Stream: IVirtualOutStream ): Boolean;
    /// <summary>Lets each interceptor (newest first) alter the content; each one sees the previous one's result.</summary>
    /// <param name="Filename">The file the compiler opened.</param>
    /// <param name="Content">The original content.</param>
    /// <param name="FileDate">The file's date stamp.</param>
    /// <param name="FileSize">Size of <paramref name="Content"/> in bytes.</param>
    /// <returns>The last altered content, or nil when no interceptor altered it.</returns>
    function AlterFile( const Filename: string; Content: PByte; FileDate, FileSize: Integer ): IVirtualStream;
    /// <summary>Tells every interested interceptor that the compiler opens, creates or closed a file.</summary>
    /// <param name="Filename">The file.</param>
    /// <param name="FileMode">What happens to it; <c>ifmClose</c> and <c>ifmNotFound</c> go only to <c>CIO_INSPECTCLOSES</c> interceptors.</param>
    procedure InspectFilename( const Filename: string; FileMode: TInspectFileMode );
    /// <summary>Lets each interested interceptor alter a compiler or linker message.</summary>
    /// <param name="IsCompilerMessage">True for a multi-line compiler message.</param>
    /// <param name="MsgKind">Message kind; may be changed.</param>
    /// <param name="Code">Message code; may be changed.</param>
    /// <param name="Filename">File name, UTF-8; replaced when an interceptor altered the message.</param>
    /// <param name="Line">Line; may be changed.</param>
    /// <param name="Column">Column; may be changed.</param>
    /// <param name="Msg">Message text, UTF-8; replaced when an interceptor altered the message.</param>
    /// <returns>True when any interceptor reported a change.</returns>
    function AlterMessage( IsCompilerMessage: Boolean; var MsgKind: TMsgKind; var Code: Integer;
      var Filename: UTF8String; var Line, Column: Integer; var Msg: UTF8String ): Boolean;
    /// <summary>Asks the interceptors (newest first) for the date stamp of <paramref name="Filename"/>.</summary>
    /// <param name="Filename">The file.</param>
    /// <param name="FileDate">The date stamp (-1 is reported as 0).</param>
    /// <returns>True when an interceptor answered.</returns>
    function FileNameDate( const Filename: string; out FileDate: Integer ): Boolean;
  end;

  /// <summary>
  /// The handles this DLL gives the compiler in place of the compiler's own: each is a number that stands for one
  /// object, because the compiler keeps a handle in 32 bits and an object's address does not fit there in the
  /// 64-bit IDE.  The numbers start at <see cref="cFirstToken"/>, above every handle Windows can give a process, so
  /// one of ours is never taken for one of the compiler's.  Locked: a background compile opens and closes files on
  /// its own thread while the main thread ( Code Insight, a second compile ) does the same.
  /// </summary>
  TOpenHandles = class( TObject )
  public const
    /// <summary>The first handle given out.  Windows' own handles stay below $04000000.</summary>
    cFirstToken     = $40000000;
    /// <summary>The low bits of a handle that name its slot, so at most 65,536 files are open at once.</summary>
    cSlotBits       = 16;
    /// <summary>Takes the slot out of a handle.</summary>
    cSlotMask       = ( 1 shl cSlotBits ) - 1;
    /// <summary>The 14 bits above the slot count the slot's closes, and wrap.</summary>
    cGenerationMask = $3FFF;
  private
    /// <summary>Guards the fields below; almost every call is a read, so readers do not wait for each other.</summary>
    FLock: TLightweightMREW;
    /// <summary>The objects by slot ( the handle's low <see cref="cSlotBits"/> bits ); nil marks a free slot.</summary>
    FItems: TArray<TObject>;
    /// <summary>How often each slot has been closed; part of the number given out, so a number used after its close matches nothing.</summary>
    FGenerations: TArray<Word>;
    /// <summary>The free slots below <see cref="FUsed"/>, last freed first.</summary>
    FFree: TArray<Integer>;
    /// <summary>How many entries of <see cref="FFree"/> are in use.</summary>
    FFreeCount: Integer;
    /// <summary>How many slots of <see cref="FItems"/> have ever been given out.</summary>
    FUsed: Integer;
    /// <summary>The close count a handle carries.</summary>
    /// <param name="AHandle">A handle at or above <see cref="cFirstToken"/>.</param>
    /// <returns>Its generation bits.</returns>
    class function GenerationOf( AHandle: Integer ): Word; static;
  public
    /// <summary>Gives an object a handle.</summary>
    /// <param name="AItem">The object; not nil.  It stays the caller's.</param>
    /// <returns>The handle that stands for it until <see cref="Remove"/>; never one given out before for another object.</returns>
    /// <exception cref="EInvalidOpException">More than 65,536 objects hold a handle at once.</exception>
    function Add( AItem: TObject ): Integer;
    /// <summary>Takes a handle out, so only one caller can free what it stands for.</summary>
    /// <param name="AHandle">A handle from the compiler, ours or not.</param>
    /// <returns>The object it stood for, or nil when it is not one of ours ( or was removed already ).</returns>
    function Remove( AHandle: Integer ): TObject;
    /// <summary>The object a handle stands for.</summary>
    /// <param name="AHandle">A handle from the compiler, ours or not.</param>
    /// <returns>The object, or nil when the handle is not one of ours.</returns>
    function Find( AHandle: Integer ): TObject;
  end;

/// <summary>
/// Describes a raised object for a log line.  Handlers in this DLL catch everything (a bare <c>except</c>) because
/// an object raised by another module's RTL is not this module's <c>Exception</c> and slips past
/// <c>on E: Exception</c>; this names such an object by class only.
/// </summary>
/// <param name="ExceptObj">The raised object (<c>ExceptObject</c>); may be nil.</param>
/// <returns>"Class: message" for a native exception, the class and "non-native exception" otherwise.</returns>
function ExceptObjectText( ExceptObj: TObject ): string;

implementation

uses
  Winapi.Windows;

const
  /// <summary><c>IVirtualStream.Seek</c> origin: from the start of the stream.</summary>
  SeekFromBeginning = 0;

function ExceptObjectText( ExceptObj: TObject ): string;
begin
  if ExceptObj is Exception then
    Result          := ExceptObj.ClassName + ': ' + Exception( ExceptObj ).Message
  else if ExceptObj <> nil then
    Result          := ExceptObj.ClassName + ' (non-native exception: raised by another module''s RTL)'
  else
    Result          := 'unknown exception';
end;

{ TRunningCalls }

constructor TRunningCalls.Create;
begin
  inherited Create;
  FCalls            := TList<TRunningCall>.Create;
end;

destructor TRunningCalls.Destroy;
begin
  FCalls.Free;
  inherited Destroy;
end;

procedure TRunningCalls.Enter;
begin
  var Call: TRunningCall;
  Call.ThreadId     := GetCurrentThreadId;
  TMonitor.Enter( Self );
  try
    Inc( FLastSerial );
    Call.Serial     := FLastSerial;
    FCalls.Add( Call );
  finally
    TMonitor.Exit( Self );
  end;
end;

procedure TRunningCalls.Leave;
begin
  TMonitor.Enter( Self );
  try
    for var I := FCalls.Count - 1 downto 0 do
      if FCalls[ I ].ThreadId = GetCurrentThreadId then
      begin
        FCalls.Delete( I );
        Break;
      end;
    TMonitor.PulseAll( Self );
  finally
    TMonitor.Exit( Self );
  end;
end;

function TRunningCalls.OthersRunning( ALastSerial: UInt64 ): Boolean;
begin
  Result            := False;
  for var Call in FCalls do
    if ( Call.Serial <= ALastSerial ) and ( Call.ThreadId <> GetCurrentThreadId ) then
      Exit( True );
end;

function TRunningCalls.WaitForOthers( ATimeoutMs: Cardinal ): Boolean;
begin
  var Start         := GetTickCount64;
  TMonitor.Enter( Self );
  try
    var LastSerial  := FLastSerial;
    Result          := not OthersRunning( LastSerial );
    while not Result do
    begin
      var Waited    := GetTickCount64 - Start;
      if Waited >= ATimeoutMs then
        Break;
      TMonitor.Wait( Self, ATimeoutMs - Cardinal( Waited ) );
      Result        := not OthersRunning( LastSerial );
    end;
  finally
    TMonitor.Exit( Self );
  end;
end;

{ TOpenHandles }

class function TOpenHandles.GenerationOf( AHandle: Integer ): Word;
begin
  Result            := ( AHandle shr cSlotBits ) and cGenerationMask;
end;

function TOpenHandles.Add( AItem: TObject ): Integer;
begin
  Assert( AItem <> nil, 'TOpenHandles.Add: nil' );
  FLock.BeginWrite;
  try
    var iSlot: Integer;
    if FFreeCount > 0 then
    begin
      Dec( FFreeCount );
      iSlot         := FFree[ FFreeCount ];
    end
    else
    begin
      // More files open at once than a number can name: a defect, never a state to limp on from
      if FUsed > cSlotMask then
        raise EInvalidOpException.Create( 'TOpenHandles.Add: too many open files' );
      if FUsed = Length( FItems ) then
      begin
        SetLength( FItems, FUsed * 2 + 64 );
        SetLength( FGenerations, Length( FItems ) );
      end;
      iSlot         := FUsed;
      Inc( FUsed );
    end;
    FItems[ iSlot ] := AItem;
    Result          := cFirstToken or ( Integer( FGenerations[ iSlot ] ) shl cSlotBits ) or iSlot;
  finally
    FLock.EndWrite;
  end;
end;

function TOpenHandles.Remove( AHandle: Integer ): TObject;
begin
  Result            := nil;
  if AHandle < cFirstToken then Exit;
  FLock.BeginWrite;
  try
    var iSlot       := AHandle and cSlotMask;
    if ( iSlot >= FUsed ) or ( FGenerations[ iSlot ] <> GenerationOf( AHandle ) ) then Exit;
    Result          := FItems[ iSlot ];
    if Result = nil then Exit;
    FItems[ iSlot ] := nil;
    FGenerations[ iSlot ] := ( FGenerations[ iSlot ] + 1 ) and cGenerationMask;
    if FFreeCount = Length( FFree ) then SetLength( FFree, FFreeCount * 2 + 64 );
    FFree[ FFreeCount ] := iSlot;
    Inc( FFreeCount );
  finally
    FLock.EndWrite;
  end;
end;

function TOpenHandles.Find( AHandle: Integer ): TObject;
begin
  Result            := nil;
  if AHandle < cFirstToken then Exit;
  FLock.BeginRead;
  try
    var iSlot       := AHandle and cSlotMask;
    if ( iSlot < FUsed ) and ( FGenerations[ iSlot ] = GenerationOf( AHandle ) ) then Result := FItems[ iSlot ];
  finally
    FLock.EndRead;
  end;
end;

{ TInterceptorRegistry }

constructor TInterceptorRegistry.Create;
begin
  inherited Create;
  FCalls            := TRunningCalls.Create;
end;

destructor TInterceptorRegistry.Destroy;
begin
  FCalls.Free;
  inherited Destroy;
end;

procedure TInterceptorRegistry.RecomputeOptions;
begin
  var Union: TCompileInterceptOptions := 0;
  for var Entry in FEntries do
    Union := Union or Entry.Options;
  FOptionsUnion     := Union;
end;

function TInterceptorRegistry.Snapshot: TArray<TInterceptorEntry>;
begin
  FLock.BeginRead;
  try
    Result          := Copy( FEntries );
  finally
    FLock.EndRead;
  end;
end;

procedure TInterceptorRegistry.RemoveBroken( Id: Integer; ExceptObj: TObject; const EventName: string );
begin
  // Not Unregister: nobody frees the interceptor now, and two threads it raised on would wait for each other
  Remove( Id );
  OutputDebugString( PChar( Format( 'CompileInterceptor: interceptor %d raised %s in %s and was removed',
        [ Id, ExceptObjectText( ExceptObj ), EventName ] ) ) );
end;

function TInterceptorRegistry.Register( const Interceptor: ICompileInterceptor ): Integer;
begin
  Result            := -1;
  if Interceptor = nil then
    Exit;
  var Entry: TInterceptorEntry;
  Entry.Interceptor := Interceptor;
  try
    Entry.Options   := Interceptor.GetOptions;
  except
    // Catch everything: an interceptor from another module raises that module's Exception class, which an
    // "on E: Exception" handler here does not match
    OutputDebugString( PChar( 'CompileInterceptor: GetOptions raised ' + ExceptObjectText( ExceptObject ) +
        '; the interceptor was not registered' ) );
    Exit;
  end;
  FLock.BeginWrite;
  try
    Inc( FLastId );
    Entry.Id        := FLastId;
    FEntries        := FEntries + [ Entry ];
    RecomputeOptions;
    Result          := Entry.Id;
  finally
    FLock.EndWrite;
  end;
end;

function TInterceptorRegistry.Unregister( Id: Integer ): Boolean;
const
  LongestWaitMs     = 5000;
begin
  Result            := Remove( Id );
  // Also when it was removed before, after it raised: another thread may be in a call to it all the same
  if not FCalls.WaitForOthers( LongestWaitMs ) then
    OutputDebugString( PChar( Format( 'CompileInterceptor: interceptor %d was unregistered while a call was still ' +
          'running after %d ms', [ Id, LongestWaitMs ] ) ) );
end;

function TInterceptorRegistry.Remove( Id: Integer ): Boolean;
begin
  Result            := False;
  FLock.BeginWrite;
  try
    for var I := High( FEntries ) downto 0 do
      if FEntries[ I ].Id = Id then
      begin
        Delete( FEntries, I, 1 );
        RecomputeOptions;
        Result      := True;
        Break;
      end;
  finally
    FLock.EndWrite;
  end;
end;

function TInterceptorRegistry.Count: Integer;
begin
  FLock.BeginRead;
  try
    Result          := Length( FEntries );
  finally
    FLock.EndRead;
  end;
end;

function TInterceptorRegistry.HasOption( Mask: TCompileInterceptOptions ): Boolean;
begin
  Result            := ( FOptionsUnion and Mask ) <> 0;
end;

function TInterceptorRegistry.OpenVirtualFile( const Filename: string; out Stream: IVirtualStream ): Boolean;

  // A local procedure, so that its references to the interceptors are released before FCalls.Leave
  procedure Dispatch;
  begin
    Stream            := nil;
    Result            := False;
    var Entries       := Snapshot;
    for var I := High( Entries ) downto 0 do // the newest registration is asked first
    begin
      if Entries[ I ].Options and CIO_VIRTUALFILES = 0 then
        Continue;
      try
        var Intf20: ICompileInterceptor20;
        if Supports( Entries[ I ].Interceptor, ICompileInterceptor20, Intf20 ) then
          Result      := Intf20.OpenVirtualFile( PWideChar( Filename ), Stream )
        else
        begin
          Stream      := Entries[ I ].Interceptor.GetVirtualFile( PWideChar( Filename ) );
          Result      := Stream <> nil;
        end;
      except
        // Bare except on purpose: a foreign module's exception class misses "on E: Exception"
        Stream        := nil;
        Result        := False;
        RemoveBroken( Entries[ I ].Id, ExceptObject, 'OpenVirtualFile' );
      end;
      if Result then
        Exit;
    end;
  end;

begin
  FCalls.Enter;
  try
    Dispatch;
  finally
    FCalls.Leave;
  end;
end;

function TInterceptorRegistry.CreateVirtualFile( const Filename: string; out Stream: IVirtualOutStream ): Boolean;

  // A local procedure, so that its references to the interceptors are released before FCalls.Leave
  procedure Dispatch;
  begin
    Stream            := nil;
    Result            := False;
    var Entries       := Snapshot;
    for var I := High( Entries ) downto 0 do
    begin
      var Intf20: ICompileInterceptor20;
      if ( Entries[ I ].Options and CIO_VIRTUALOUTFILES = 0 ) or
        not Supports( Entries[ I ].Interceptor, ICompileInterceptor20, Intf20 ) then
        Continue;
      try
        Result        := Intf20.CreateVirtualFile( PWideChar( Filename ), Stream );
      except
        // Bare except on purpose: a foreign module's exception class misses "on E: Exception"
        Stream        := nil;
        Result        := False;
        RemoveBroken( Entries[ I ].Id, ExceptObject, 'CreateVirtualFile' );
      end;
      if Result then
        Exit;
    end;
  end;

begin
  FCalls.Enter;
  try
    Dispatch;
  finally
    FCalls.Leave;
  end;
end;

function TInterceptorRegistry.AlterFile( const Filename: string; Content: PByte; FileDate,
  FileSize: Integer ): IVirtualStream;

  // A local procedure, so that its references to the interceptors are released before FCalls.Leave
  procedure Dispatch;
  begin
    Result            := nil;
    var Buf: TBytes   := nil;
    var Entries       := Snapshot;
    for var I := High( Entries ) downto 0 do
    begin
      if Entries[ I ].Options and CIO_ALTERFILES = 0 then
        Continue;
      if Result <> nil then
      begin
        // The content is already altered: the next interceptor works on the altered bytes, so the buffer is
        // sized to the altered stream, not to the original file
        var StreamDate, StreamSize: Integer;
        Result.FileStatus( StreamDate, StreamSize );
        Result.Seek( 0, SeekFromBeginning );
        Content       := nil;
        FileSize      := 0;
        if StreamSize > 0 then
        begin
          SetLength( Buf, StreamSize );
          FileSize    := Result.Read( Buf[ 0 ], StreamSize );
          Result.Seek( 0, SeekFromBeginning );
          if FileSize > 0 then
            Content   := @Buf[ 0 ];
        end;
      end;
      try
        var Altered   := Entries[ I ].Interceptor.AlterFile( PWideChar( Filename ), Content, FileDate, FileSize );
        if Altered <> nil then
          Result      := Altered;
      except
        // Bare except on purpose: a foreign module's exception class misses "on E: Exception"
        RemoveBroken( Entries[ I ].Id, ExceptObject, 'AlterFile' );
      end;
    end;
  end;

begin
  FCalls.Enter;
  try
    Dispatch;
  finally
    FCalls.Leave;
  end;
end;

procedure TInterceptorRegistry.InspectFilename( const Filename: string; FileMode: TInspectFileMode );

  // A local procedure, so that its references to the interceptors are released before FCalls.Leave
  procedure Dispatch;
  begin
    var Option: TCompileInterceptOptions := CIO_INSPECTFILENAMES;
    if FileMode in [ ifmClose, ifmNotFound ] then
      Option          := CIO_INSPECTCLOSES;
    var Entries       := Snapshot;
    for var I := High( Entries ) downto 0 do
    begin
      if Entries[ I ].Options and Option = 0 then
        Continue;
      try
        Entries[ I ].Interceptor.InspectFilename( PWideChar( Filename ), FileMode );
      except
        // Bare except on purpose: a foreign module's exception class misses "on E: Exception"
        RemoveBroken( Entries[ I ].Id, ExceptObject, 'InspectFilename' );
      end;
    end;
  end;

begin
  FCalls.Enter;
  try
    Dispatch;
  finally
    FCalls.Leave;
  end;
end;

function TInterceptorRegistry.AlterMessage( IsCompilerMessage: Boolean; var MsgKind: TMsgKind;
  var Code: Integer; var Filename: UTF8String; var Line, Column: Integer; var Msg: UTF8String ): Boolean;

  // A local procedure, so that its references to the interceptors are released before FCalls.Leave
  procedure Dispatch;
  begin
    Result            := False;
    var Entries       := Snapshot;
    if Entries = nil then
      Exit;
    var FilenameStr: IUnicodeString := TUnicodeStringAdapter.Create( UTF8ToString( Filename ) );
    var MsgStr: IUnicodeString := TUnicodeStringAdapter.Create( UTF8ToString( Msg ) );
    for var I := High( Entries ) downto 0 do
    begin
      if Entries[ I ].Options and CIO_ALTERMESSAGES = 0 then
        Continue;
      try
        if Entries[ I ].Interceptor.AlterMessage( IsCompilerMessage, MsgKind, Code, FilenameStr, Line, Column,
          MsgStr ) then
          Result      := True;
      except
        // Bare except on purpose: a foreign module's exception class misses "on E: Exception"
        RemoveBroken( Entries[ I ].Id, ExceptObject, 'AlterMessage' );
      end;
    end;
    if Result then
    begin
      Filename        := UTF8String( string( FilenameStr.Value ) );
      Msg             := UTF8String( string( MsgStr.Value ) );
    end;
  end;

begin
  FCalls.Enter;
  try
    Dispatch;
  finally
    FCalls.Leave;
  end;
end;

function TInterceptorRegistry.FileNameDate( const Filename: string; out FileDate: Integer ): Boolean;

  // A local procedure, so that its references to the interceptors are released before FCalls.Leave
  procedure Dispatch;
  begin
    FileDate          := 0;
    Result            := False;
    var Entries       := Snapshot;
    for var I := High( Entries ) downto 0 do
    begin
      var Intf20: ICompileInterceptor20;
      if ( Entries[ I ].Options and CIO_FILENAMEDATES = 0 ) or
        not Supports( Entries[ I ].Interceptor, ICompileInterceptor20, Intf20 ) then
        Continue;
      try
        Result        := Intf20.FileNameDate( PWideChar( Filename ), FileDate );
      except
        // Bare except on purpose: a foreign module's exception class misses "on E: Exception"
        Result        := False;
        RemoveBroken( Entries[ I ].Id, ExceptObject, 'FileNameDate' );
      end;
      if Result then
      begin
        if FileDate = -1 then
          FileDate    := 0;
        Exit;
      end;
    end;
  end;

begin
  FCalls.Enter;
  try
    Dispatch;
  finally
    FCalls.Leave;
  end;
end;

end.

