{******************************************************************************}
{*                                                                            *}
{* CompileInterceptor IDE Plugin                                              *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit CompilerHooks;

/// <summary>
/// Hooks the running Delphi IDE's Pascal compiler I/O callbacks so registered
/// CompileInterceptor plug-ins can intercept file open/create/read/write/seek operations
/// and compiler messages. <see cref="InitCompileInterceptor"/> patches the IDE's
/// compiler callback table at startup; <see cref="FiniCompileInterceptor"/> tears it
/// down at shutdown.
/// </summary>

{$I CompileInterceptor.inc}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, FileStreams;

type
  /// <summary>Pointer to a UTF-8 encoded null-terminated character buffer.</summary>
  PUtf8Char = PAnsiChar;

/// <summary>
/// Resolves and patches the IDE's Pascal compiler callback table so subsequent file I/O
/// and message calls flow through the interceptor. Idempotent.
/// </summary>
procedure InitCompileInterceptor;
/// <summary>Puts the compiler's own callbacks back and withdraws the interceptor services.</summary>
procedure FiniCompileInterceptor;

{function StrIsAscii(P: PAnsiChar): Boolean;
function StrAnsiToUtf8(P: PAnsiChar): PUtf8Char;
function StrUtf8ToAnsi(P: PUtf8Char): PAnsiChar;}
/// <summary>
/// Converts a null-terminated wide string to UTF-8 as a <c>RawByteString</c>.
/// </summary>
/// <param name="US">Source null-terminated UTF-16 string.</param>
/// <returns>The UTF-8 encoded bytes as a <c>RawByteString</c> (empty when the input is empty).</returns>
function UTF8Encode( US: PWideChar ): RawByteString; overload;

/// <summary>
/// Reads <paramref name="Filename"/> through the IDE's original Pascal compiler open/read/close
/// callbacks and returns its content as an in-memory stream.
/// </summary>
/// <param name="Filename">Path of the file to read.</param>
/// <returns>A new <see cref="TMemoryStream"/>, or <c>nil</c> if the file could not be opened.</returns>
function ReadFileContent( const Filename: string ): TMemoryStream;

var
  /// <summary>True once <see cref="InitCompileInterceptor"/> has patched nothing because this IDE is not the one the DLL
  /// was built for, or its callback table has another layout: no interceptor would ever be called.</summary>
  InterceptionRefused: Boolean = False;

implementation

uses
  InterceptImpl, InterceptIntf, InterceptDispatch;

const
  /// <summary>The IDE's core package: loaded in every Delphi 13 IDE, whatever personality it runs.</summary>
  CoreIdeBpl        = 'coreide370.bpl';
  /// <summary>The package that holds the Pascal compiler's callback table; loaded only with the Delphi personality.</summary>
  DelphiCoreIdeBpl  = 'delphicoreide370.bpl';

var
  OpenHandles       : TOpenHandles;

type
  TOpenFile = class( TObject )
  private
    FOwnsStream: Boolean;
    FFilename: UTF8String;
    FVirtualStream: IVirtualStream;
    FStream: TStream;
    FHandle: TCompilerHandle;
  public
    constructor Create( const AFilename: UTF8String; AHandle: TCompilerHandle; AStream: TStream; AOwnsStream: Boolean = True ); overload;
    constructor Create( const AFilename: UTF8String; AHandle: TCompilerHandle; AVirtualStream: IVirtualStream ); overload;
    destructor Destroy; override;

    property Filename: UTF8String read FFilename;
    property Handle: TCompilerHandle read FHandle;
    property Stream: TStream read FStream;
    property VirtualStream: IVirtualStream read FVirtualStream;
  end;

  TCachedOrgStream = class( TMemoryStream )
  public
    constructor Create( hFile: TCompilerHandle; AOrgStreamData: POrgStreamData; ASize: Integer = -1 );
  end;

  TMessageLine = class( TObject ) // actually a TCppCompilerMessageLine
  end;

  TProgKind = ( pkUnknown, pkCompiler, pkLinker );

  PPascalComInOut = ^TPascalComInOut;
  TPascalComInOut = packed record
    Open: function( const Filename: PAnsiChar ): TCompilerHandle; pascal;
    Create: function( const Filename: PAnsiChar ): TCompilerHandle; pascal;
    CreateV: function( const Filename: PAnsiChar ): TCompilerHandle; pascal;
    Close: function( hFile: TCompilerHandle ): Integer; pascal; // 0, or -1 when the close failed
    Flush: procedure( hFile: TCompilerHandle ); pascal;
    Seek: function( hFile: TCompilerHandle; Offset, Origin: Integer ): Integer; pascal;
    Read: function( hFile: TCompilerHandle; Buffer: PByte; Size: Cardinal ): Integer; pascal;
    Write: function( hFile: TCompilerHandle; Buffer: PByte; Size: Cardinal ): Integer; pascal;
    FileNameDate: function( const Filename: PAnsiChar ): Integer; pascal;
    FileStatus: function( hFile: TCompilerHandle; out FileDate: Integer; out FileSize: Integer ): Integer; pascal;

    GetCurTime: function: Integer; pascal;
    BMessage: procedure( MsgKind: TMsgKind; Code: Integer; const Filename: PAnsiChar; Line, StartColumn, EndColumn: Integer; const Msg: PAnsiChar ); pascal;
    Progress: function( Kind: TProgKind; const Filename: PAnsiChar; CurLines, TotalLines: Integer ): Integer; pascal;

    Empty1: function( p1, p2, p3: Integer ): Integer; pascal;
    Empty2: function( p1, p2, p3: Integer ): Integer; pascal;
    Empty3: function: Integer; pascal;
    Empty4: function: Integer; pascal;
    Empty5: procedure; pascal;
    Empty6: function( p1: Integer ): Integer; pascal;
    Empty7: function( p1: Integer ): Integer; pascal;
    Empty8: function( p1: Integer ): Integer; pascal;
    Empty9: function( p1: Integer ): Integer; pascal;
    Empty10: function( p1: Integer ): Integer; pascal;
    Empty11: function( p1: Integer ): Integer; pascal;
    Empty12: function( p1: Integer ): Integer; pascal;

    MultiLineMessage: function( MsgKind: TMsgKind; Code: Integer; const Filename: PAnsiChar; Line, StartColumn, EndColumn: Integer; const Msg: PAnsiChar;
      ParentMessageLine: TMessageLine ): TMessageLine; pascal;
  end;

var
  PascalComInOut    : PPascalComInOut;
  OrgPascalComInOut : TPascalComInOut;
  OrgPascalStreamData: TOrgStreamData;
  /// <summary>Set by <see cref="FiniCompileInterceptor"/>: the interceptor never initialises (or patches) again.</summary>
  InterceptorFinalized: Boolean = False;

function UTF8Encode( US: PWideChar ): RawByteString;
var
  L                 : Integer;
  Temp              : UTF8String;
begin
  Result            := '';
  if US = '' then Exit;
  L                 := lstrlenW( US );
  SetLength( Temp, L * 3 ); // SetLength includes space for null terminator

  L                 := UnicodeToUtf8( PAnsiChar( Temp ), Length( Temp ) + 1, US, L );
  if L > 0 then
    SetLength( Temp, L - 1 )
  else
    Temp            := '';
  Result            := Temp;
  if Result <> '' then
    SetCodePage( Result, CP_UTF8, False );
end;

{ TOpenFile }

constructor TOpenFile.Create( const AFilename: UTF8String; AHandle: TCompilerHandle;
  AStream: TStream; AOwnsStream: Boolean );
begin
  inherited Create;
  FFilename         := AFilename;
  FHandle           := AHandle;
  FOwnsStream       := AOwnsStream;
  FStream           := AStream;
end;

constructor TOpenFile.Create( const AFilename: UTF8String; AHandle: TCompilerHandle;
  AVirtualStream: IVirtualStream );
begin
  inherited Create;
  FFilename         := AFilename;
  FHandle           := AHandle;
  FOwnsStream       := False;
  FVirtualStream    := AVirtualStream;
end;

destructor TOpenFile.Destroy;
begin
  if FOwnsStream then
    FStream.Free;
  inherited Destroy;
end;

{ TCachedOrgStream }

constructor TCachedOrgStream.Create( hFile: TCompilerHandle; AOrgStreamData: POrgStreamData; ASize: Integer );
var
  Buf               : array[ 0..4096 - 1 ] of Byte; // Compiler reads with 4096 bytes and the org-callback returns corrupt data with other values
  BufRead           : Integer;
  FileDate          : Integer;
begin
  if ASize = -1 then
    AOrgStreamData.FileStatus( hFile, FileDate, ASize );
  if ASize > 0 then
    Capacity        := ASize;
  repeat
    BufRead         := AOrgStreamData.Read( hFile, @Buf[ 0 ], SizeOf( Buf ) );
    if BufRead > 0 then
      Write( Buf[ 0 ], BufRead );
  until BufRead <= 0;
  Position          := 0;
end;

function ReadFileContent( const Filename: string ): TMemoryStream;
var
  h                 : TCompilerHandle;
  S                 : UTF8String;
begin
  // No compiler table ( not found, or refused by OrgSlotsAreCode ): there is nothing to read through
  if not Assigned( OrgPascalComInOut.Open ) or not Assigned( OrgPascalComInOut.Close ) then
    Exit( nil );
  S                 := UTF8Encode( Filename );

  h                 := OrgPascalComInOut.Open( PAnsiChar( S ) );
  if h <> cNoCompilerHandle then
  begin
    try
      Result        := TCachedOrgStream.Create( h, @OrgPascalStreamData, 0 );
    finally
      OrgPascalComInOut.Close( h );
    end;
  end
  else
    Result          := nil;
end;

function OpenCompilerFile( const Filename: PAnsiChar; OrgStreamData: POrgStreamData ): TOpenFile;
var
  Stream            : TStream;
  hFile             : TCompilerHandle;
  VirtualStream     : IVirtualStream;
  Services          : TCompileInterceptorServices;
begin
  hFile             := cNoCompilerHandle;
  Result            := nil;
  Stream            := nil;
  // Read the services once: FiniCompileInterceptor may clear the global while the compiler is in this call
  Services          := CompileInterceptorServices;
  try
    if ( Services <> nil ) and Services.HasInspectFilename then
      Services.InspectFilename( Filename, ifmOpen );
    if ( Services <> nil ) and Services.HasVirtualFiles then
      if Services.OpenVirtualFile( Filename, VirtualStream ) then
        if VirtualStream = nil then
          Exit;
    if VirtualStream = nil then
    begin
      hFile         := OrgStreamData.Open( Filename );
      if hFile <> cNoCompilerHandle then
      begin
        if ( Services <> nil ) and Services.HasAlterFile then
        begin
          Stream    := TCachedOrgStream.Create( hFile, OrgStreamData, 0 );
          VirtualStream := Services.AlterFile( Filename, TCachedOrgStream( Stream ).Memory, 0, Stream.Size );
          if VirtualStream <> nil then
            FreeAndNil( Stream );
        end
        else
        begin
          {if SameText(ExtractFileExt(Filename), '.inc') then
            Stream := TCachedOrgStream.Create(hFile, OrgStreamData)
          else}
          Stream    := TOrgStream.Create( hFile, OrgStreamData );
        end;
      end
      else
        Exit;
    end;

    if VirtualStream <> nil then
      Result        := TOpenFile.Create( Filename, hFile, VirtualStream )
    else
      Result        := TOpenFile.Create( Filename, hFile, Stream, True );
  except
    // Bare except: an object raised by another module's RTL misses "on E: Exception" and would otherwise
    // escape into the compiler
    begin
      if Assigned( OrgPascalComInOut.BMessage ) then
        OrgPascalComInOut.BMessage( mkWarning, 0, Filename, 0, 0, 0,
          PAnsiChar( UTF8Encode( 'CompilerInterceptor: ' + ExceptObjectText( ExceptObject ) ) ) );

      if Result <> nil then
        Result.Free
      else
        Stream.Free;

      if hFile <> cNoCompilerHandle then
      begin
        // TCachedOrgStream may already have read the file to its end ( AlterFile is called after it ): rewind,
        // or the compiler reads the unit from where that read stopped and compiles it truncated or empty.
        // Seek goes through the compiler's own callback, which the compiler itself calls on this handle.
        // Bare except here too: this runs inside the handler above, so a second failure would leave through the
        // compiler's frames.  Without the file the compiler reports that it cannot open it.
        Result      := nil;
        try
          OrgStreamData.Seek( hFile, 0, 0 );
          Result    := TOpenFile.Create( Filename, hFile, TOrgStream.Create( hFile, OrgStreamData ), True );
        except
          OutputDebugString( PChar( 'CompileInterceptor: reopening raised ' + ExceptObjectText( ExceptObject ) ) );
        end;
      end
      else
        Result      := nil;
    end;
  end;
end;

{------------------------------------------------------------------------------}
{ Pascal Compiler Callbacks                                                    }
{------------------------------------------------------------------------------}

/// <summary>Tells the interceptors that asked for closes how an announced open or create ended.</summary>
/// <param name="Filename">UTF-8 name the open or create was announced with.</param>
/// <param name="FileMode"><c>ifmClose</c>, or <c>ifmNotFound</c> when the compiler got no file.</param>
procedure NotifyEnded( Filename: PAnsiChar; FileMode: TInspectFileMode );
begin
  var Services      := CompileInterceptorServices; // read once, see OpenCompilerFile
  if ( Services <> nil ) and Services.HasInspectCloses then
    Services.InspectFilename( Filename, FileMode );
end;

function OpenPascalFile( const Filename: PAnsiChar ): TCompilerHandle; pascal;
begin
  var OpenFile      := OpenCompilerFile( Filename, @OrgPascalStreamData );
  if OpenFile <> nil then
    Result          := OpenHandles.Add( OpenFile )
  else
  begin
    Result          := cNoCompilerHandle;
    NotifyEnded( Filename, ifmNotFound );
  end;
end;

function CreatePascalFile( const Filename: PAnsiChar ): TCompilerHandle; pascal;
var
  hFile             : TCompilerHandle;
  VirtualStream     : IVirtualOutStream;
  Services          : TCompileInterceptorServices;
begin
  Result            := cNoCompilerHandle;
  Services          := CompileInterceptorServices; // read once, see OpenCompilerFile
  { WriteCache is not possible because Compiler calls SeekPascalFile() }
  if ( Services <> nil ) and Services.HasInspectFilename then
    Services.InspectFilename( Filename, ifmCreate );
  if ( Services <> nil ) and Services.HasVirtualOutFiles then
    if Services.CreateVirtualFile( Filename, {out} VirtualStream ) then
      if VirtualStream = nil then
      begin
        NotifyEnded( Filename, ifmNotFound );
        Exit;
      end;
  if VirtualStream <> nil then
    Result          := OpenHandles.Add( TOpenFile.Create( Filename, cNoCompilerHandle, VirtualStream ) )
  else
  begin
    hFile           := OrgPascalComInOut.Create( Filename );
    if hFile <> cNoCompilerHandle then
      Result        := OpenHandles.Add( TOpenFile.Create( Filename, hFile, TOrgStream.Create( hFile, @OrgPascalStreamData ), True ) )
    else
      NotifyEnded( Filename, ifmNotFound );
  end;
end;

function CreateVPascalFile( const Filename: PAnsiChar ): TCompilerHandle; pascal;
var
  hFile             : TCompilerHandle;
  VirtualStream     : IVirtualOutStream;
  Services          : TCompileInterceptorServices;
begin
  Result            := cNoCompilerHandle;
  Services          := CompileInterceptorServices; // read once, see OpenCompilerFile
  { WriteCache is not possible because Compiler calls SeekPascalFile() }
  if ( Services <> nil ) and Services.HasInspectFilename then
    Services.InspectFilename( Filename, ifmCreate );
  if ( Services <> nil ) and Services.HasVirtualOutFiles then
    if Services.CreateVirtualFile( Filename, {out} VirtualStream ) then
      if VirtualStream = nil then
      begin
        NotifyEnded( Filename, ifmNotFound );
        Exit;
      end;
  if VirtualStream <> nil then
    Result          := OpenHandles.Add( TOpenFile.Create( Filename, cNoCompilerHandle, VirtualStream ) )
  else
  begin
    hFile           := OrgPascalComInOut.CreateV( Filename );
    if hFile <> cNoCompilerHandle then
      Result        := OpenHandles.Add( TOpenFile.Create( Filename, hFile, TOrgStream.Create( hFile, @OrgPascalStreamData ), True ) )
    else
      NotifyEnded( Filename, ifmNotFound );
  end;
end;

/// <summary>
/// Reports, as a compiler warning, an exception an interceptor's stream raised inside one of the compiler's file
/// callbacks.  Call it only from an except block ( it reads <c>ExceptObject</c> ).  The callbacks catch everything:
/// an exception must not unwind through the compiler's frames, and one raised by another module's RTL misses
/// <c>on E: Exception</c>.
/// </summary>
/// <param name="AFile">The open file whose stream raised.</param>
/// <param name="Operation">The callback, for the message ( Read, Seek, ... ).</param>
procedure ReportStreamFault( AFile: TOpenFile; const Operation: string );
begin
  if Assigned( OrgPascalComInOut.BMessage ) then
    OrgPascalComInOut.BMessage( mkWarning, 0, PAnsiChar( AFile.Filename ), 0, 0, 0,
      PAnsiChar( UTF8Encode( 'CompilerInterceptor: ' + Operation + ' raised ' + ExceptObjectText( ExceptObject ) ) ) );
end;

/// <summary>
/// Reports, as a compiler warning, an exception freeing an interceptor's file raised in the Close callback.  Call it
/// only from an except block.
/// </summary>
procedure ReportCloseFault;
begin
  if Assigned( OrgPascalComInOut.BMessage ) then
    OrgPascalComInOut.BMessage( mkWarning, 0, nil, 0, 0, 0,
      PAnsiChar( UTF8Encode( 'CompilerInterceptor: Close raised ' + ExceptObjectText( ExceptObject ) ) ) );
end;

// The result is the compiler's: it reports "Close error" for every .dcu and .exe when it gets anything but 0.
function ClosePascalFile( hFile: TCompilerHandle ): Integer; pascal;
var
  h                 : TCompilerHandle;
begin
  Result            := 0;
  if ( Cardinal( hFile ) > 11 ) and ( hFile <> cNoCompilerHandle ) then // do not close standard handles
  begin
    h               := hFile;
    var OpenFile    := TOpenFile( OpenHandles.Remove( hFile ) );
    if OpenFile <> nil then
    begin
      h             := OpenFile.Handle;
      NotifyEnded( PAnsiChar( OpenFile.Filename ), ifmClose );
      try
        OpenFile.Free; // releases the interceptor's stream, whose destructor may raise
      except
        // Bare except: see ReportStreamFault.  The compiler's own handle is still closed below.
        ReportCloseFault;
      end;
    end
    else if hFile >= TOpenHandles.cFirstToken then
      Exit( -1 ); // a number of ours closed twice: never passed on as if it were the compiler's handle
    if h <> cNoCompilerHandle then
      Result        := OrgPascalComInOut.Close( h );
  end;
end;

procedure FlushPascalFile( hFile: TCompilerHandle ); pascal;
begin
  var OpenFile      := TOpenFile( OpenHandles.Find( hFile ) );
  if OpenFile <> nil then
  begin
    if OpenFile.Handle <> cNoCompilerHandle then
      OrgPascalComInOut.Flush( OpenFile.Handle );
  end
  else if hFile >= TOpenHandles.cFirstToken then
    Exit // a number of ours that is closed: never passed on as if it were the compiler's handle
  else
    OrgPascalComInOut.Flush( hFile );
end;

function SeekPascalFile( hFile: TCompilerHandle; Offset, Origin: Integer ): Integer; pascal;
begin
  var OpenFile      := TOpenFile( OpenHandles.Find( hFile ) );
  if OpenFile <> nil then
  begin
    try
      if OpenFile.Stream <> nil then
        Result      := OpenFile.Stream.Seek( Offset, Origin )
      else
        Result      := OpenFile.VirtualStream.Seek( Offset, Origin );
    except
      // Bare except: see ReportStreamFault
      ReportStreamFault( OpenFile, 'Seek' );
      Result        := -1;
    end;
  end
  else if hFile >= TOpenHandles.cFirstToken then
    Result          := -1 // a number of ours that is closed: never passed on as if it were the compiler's handle
  else
    Result          := OrgPascalComInOut.Seek( hFile, Offset, Origin );
end;

function ReadPascalFile( hFile: TCompilerHandle; Buffer: PByte; Size: Cardinal ): Integer; pascal;
begin
  var OpenFile      := TOpenFile( OpenHandles.Find( hFile ) );
  if OpenFile <> nil then
  begin
    try
      if OpenFile.Stream <> nil then
        Result      := OpenFile.Stream.Read( Buffer^, Size )
      else
        Result      := OpenFile.VirtualStream.Read( Buffer^, Size );
    except
      // Bare except: see ReportStreamFault
      ReportStreamFault( OpenFile, 'Read' );
      Result        := -1;
    end;
  end
  else if hFile >= TOpenHandles.cFirstToken then
    Result          := -1 // a number of ours that is closed: never passed on as if it were the compiler's handle
  else
    Result          := OrgPascalComInOut.Read( hFile, Buffer, Size );
end;

function WritePascalFile( hFile: TCompilerHandle; Buffer: PByte; Size: Cardinal ): Integer; pascal;
begin
  var OpenFile      := TOpenFile( OpenHandles.Find( hFile ) );
  if OpenFile <> nil then
  begin
    try
      if OpenFile.Stream <> nil then
        Result      := OpenFile.Stream.Write( Buffer^, Size )
      else
        Result      := IVirtualOutStream( OpenFile.VirtualStream ).Write( Buffer^, Size );
    except
      // Bare except: see ReportStreamFault
      ReportStreamFault( OpenFile, 'Write' );
      Result        := -1;
    end;
  end
  else if hFile >= TOpenHandles.cFirstToken then
    Result          := -1 // a number of ours that is closed: never passed on as if it were the compiler's handle
  else
    Result          := OrgPascalComInOut.Write( hFile, Buffer, Size );
end;

function FileStatusPascalFile( hFile: TCompilerHandle; out FileDate: Integer; out FileSize: Integer ): Integer; pascal;
begin
  var OpenFile      := TOpenFile( OpenHandles.Find( hFile ) );
  if OpenFile <> nil then
  begin
    if OpenFile.Stream <> nil then
      Result        := OrgPascalComInOut.FileStatus( OpenFile.Handle, FileDate, FileSize )
    else
    begin
      try
        OpenFile.VirtualStream.FileStatus( FileDate, FileSize );
      except
        // Bare except: see ReportStreamFault
        ReportStreamFault( OpenFile, 'FileStatus' );
        FileDate    := 0;
        FileSize    := -1;
      end;
      if FileDate = 0 then
        OrgPascalComInOut.FileStatus( OpenFile.Handle, FileDate, Result );
      // An empty or one-byte virtual file is a file: only a negative size says there is none ( it was > 1 )
      if FileSize >= 0 then
        Result      := 0
      else
        Result      := -1;
    end;
  end
  else if hFile >= TOpenHandles.cFirstToken then
  begin
    // A number of ours that is closed: never passed on as if it were the compiler's handle
    FileDate        := 0;
    FileSize        := 0;
    Result          := -1;
  end
  else
    Result          := OrgPascalComInOut.FileStatus( hFile, FileDate, FileSize );
end;

function FileNameDate( const Filename: PAnsiChar ): Integer; pascal;
begin
  var Services      := CompileInterceptorServices; // read once, see OpenCompilerFile
  if ( Services <> nil ) and Services.HasFileNameDate then
    if Services.FileNameDate( FileName, {out} Result ) then
      Exit;
  Result            := OrgPascalComInOut.FileNameDate( FileName );
end;

procedure BMessagePascal( MsgKind: TMsgKind; Code: Integer; const Filename: PAnsiChar;
  Line, StartColumn, EndColumn: Integer; const Msg: PAnsiChar ); pascal;

  procedure AlterMessage( Services: TCompileInterceptorServices );
  var
    FilenameS, MsgS : UTF8String;
  begin
    FilenameS       := Filename;
    MsgS            := Msg;
    if Services.AlterMessage( False, MsgKind, Code, FilenameS, Line, StartColumn, MsgS ) then
    begin
      if MsgS <> '' then
        OrgPascalComInOut.BMessage( MsgKind, Code, PAnsiChar( FilenameS ), Line, StartColumn, EndColumn, PAnsiChar( MsgS ) );
    end
    else
      OrgPascalComInOut.BMessage( MsgKind, Code, Filename, Line, StartColumn, EndColumn, Msg );
  end;

begin
  var Services      := CompileInterceptorServices; // read once, see OpenCompilerFile
  if ( Services <> nil ) and Services.HasAlterMessage then
    AlterMessage( Services )
  else
    OrgPascalComInOut.BMessage( MsgKind, Code, Filename, Line, StartColumn, EndColumn, Msg );
end;

function MultiLineMessagePascal( MsgKind: TMsgKind; Code: Integer; const Filename: PAnsiChar;
  Line, StartColumn, EndColumn: Integer; const Msg: PAnsiChar; ParentMessageLine: TMessageLine ): TMessageLine; pascal;

  procedure AlterMessage( Services: TCompileInterceptorServices );
  var
    FilenameS, MsgS : UTF8String;
  begin
    FilenameS       := Filename;
    MsgS            := Msg;
    if Services.AlterMessage( True, MsgKind, Code, FilenameS, Line, StartColumn, MsgS ) then
    begin
      if MsgS <> '' then
        Result              := OrgPascalComInOut.MultiLineMessage( MsgKind, Code, PAnsiChar( FilenameS ), Line, StartColumn, EndColumn, PAnsiChar( MsgS ),
          ParentMessageLine )
      else
        Result      := nil;
    end
    else
      Result        := OrgPascalComInOut.MultiLineMessage( MsgKind, Code, Filename, Line, StartColumn, EndColumn, Msg, ParentMessageLine );
  end;

begin
  var Services      := CompileInterceptorServices; // read once, see OpenCompilerFile
  if ( Services <> nil ) and Services.HasAlterMessage then
    AlterMessage( Services )
  else
    Result          := OrgPascalComInOut.MultiLineMessage( MsgKind, Code, Filename, Line, StartColumn, EndColumn, Msg, ParentMessageLine );
end;

{------------------------------------------------------------------------------}

procedure SetPascalComInOut;
begin
  PascalComInOut.Open := OpenPascalFile;
  PascalComInOut.Read := ReadPascalFile;
  PascalComInOut.CreateV := CreateVPascalFile;
  PascalComInOut.Create := CreatePascalFile;
  PascalComInOut.Flush := FlushPascalFile;
  PascalComInOut.Write := WritePascalFile;
  PascalComInOut.Seek := SeekPascalFile;
  PascalComInOut.FileStatus := FileStatusPascalFile;
  PascalComInOut.Close := ClosePascalFile;
  PascalComInOut.FileNameDate := FileNameDate;

  PascalComInOut.BMessage := BMessagePascal;
  PascalComInOut.MultiLineMessage := MultiLineMessagePascal;
end;

procedure UpdateOrgStreamFunctions;
begin
  OrgPascalStreamData.Open := OrgPascalComInOut.Open;
  OrgPascalStreamData.Seek := OrgPascalComInOut.Seek;
  OrgPascalStreamData.Read := OrgPascalComInOut.Read;
  OrgPascalStreamData.Write := OrgPascalComInOut.Write;
  OrgPascalStreamData.FileStatus := OrgPascalComInOut.FileStatus;
end;

/// <summary>
/// True when every slot <see cref="SetPascalComInOut"/> replaces holds an address in committed, executable
/// memory, as a function pointer must.  The <c>TPascalComInOut</c> layout is assumed, not read from the IDE: an
/// update that moved its fields would put data where a function pointer is expected, and patching then would
/// overwrite the wrong fields of the compiler's table.  Not a proof of the layout, only a cheap refusal of a
/// table that is plainly not one.
/// </summary>
/// <returns>True when all twelve original slots point into executable memory.</returns>
function OrgSlotsAreCode: Boolean;

  function IsCode( P: Pointer ): Boolean;
  const
    cExecute        = PAGE_EXECUTE or PAGE_EXECUTE_READ or PAGE_EXECUTE_READWRITE or PAGE_EXECUTE_WRITECOPY;
  var
    MemInfo         : TMemoryBasicInformation;
  begin
    Result          := ( P <> nil ) and ( VirtualQuery( P, MemInfo, SizeOf( MemInfo ) ) = SizeOf( MemInfo ) ) and
      ( MemInfo.State = MEM_COMMIT ) and ( MemInfo.Protect and cExecute <> 0 );
  end;

begin
  Result            := IsCode( @OrgPascalComInOut.Open ) and IsCode( @OrgPascalComInOut.Read ) and
    IsCode( @OrgPascalComInOut.CreateV ) and IsCode( @OrgPascalComInOut.Create ) and
    IsCode( @OrgPascalComInOut.Flush ) and IsCode( @OrgPascalComInOut.Write ) and
    IsCode( @OrgPascalComInOut.Seek ) and IsCode( @OrgPascalComInOut.FileStatus ) and
    IsCode( @OrgPascalComInOut.Close ) and IsCode( @OrgPascalComInOut.FileNameDate ) and
    IsCode( @OrgPascalComInOut.BMessage ) and IsCode( @OrgPascalComInOut.MultiLineMessage );
end;

/// <summary>
/// Turns interception off for this session.  No message box: this runs while the IDE loads its experts, behind the splash
/// screen.  The plug-in is told by <c>RegisterInterceptor</c>'s result, and tells the user.
/// </summary>
/// <param name="AReason">Why, for the debug output.</param>
procedure RefuseInterception( const AReason: string );
begin
  InterceptionRefused := True;
  OutputDebugString( PChar( 'CompileInterceptor: compile interception is off: ' + AReason ) );
end;

/// <summary>
/// Patches the compiler's table when its original slots look like code ( <see cref="OrgSlotsAreCode"/> );
/// otherwise leaves it untouched, forgets it and its original slots, and refuses interception.
/// </summary>
procedure SetPascalComInOutIfSane;
begin
  if OrgSlotsAreCode then
  begin
    // First: from the first patched slot on the compiler's thread can call a hook, and the hooks call through these
    UpdateOrgStreamFunctions;
    SetPascalComInOut;
  end
  else
  begin
    PascalComInOut  := nil;
    // Forget the rejected slots too.  Zero slots, here and in OrgPascalStreamData, are what a table that was never found
    // leaves; the compiler never calls our hooks then, and ReadFileContent tests for them.
    FillChar( OrgPascalComInOut, SizeOf( OrgPascalComInOut ), 0 );
    RefuseInterception( 'the compiler callback table of this IDE does not have the expected layout' );
  end;
end;

procedure InitCompileInterceptor;
const
  // The export's name is spelt differently in the two IDEs ( read from each delphicoreide370.bpl )
{$IFDEF WIN64}
  sGetDccCallbacks  = '_ZN14Pascppcominout15GetDccCallbacksEv';
{$ELSE}
  sGetDccCallbacks  = '@Pascppcominout@GetDccCallbacks$qqrv';
{$ENDIF}
var
  GetDccCallbacks   : function: PPascalComInOut;
begin
  if Assigned( CompileInterceptorServices ) or InterceptorFinalized then
    Exit;

  CompileInterceptorServices := TCompileInterceptorServices.Create( nil );

  // Another IDE version: patch nothing ( the services stay, so RegisterInterceptor can say so )
  if GetModuleHandle( CoreIdeBpl ) = 0 then
  begin
    RefuseInterception( 'no compatible Delphi version is loaded' );
    Exit;
  end;

  // Not loaded: an IDE without the Delphi personality has nothing to time
  var DelphiCoreIde := GetModuleHandle( DelphiCoreIdeBpl );
  if DelphiCoreIde = 0 then
    Exit;

  GetDccCallbacks   := GetProcAddress( DelphiCoreIde, sGetDccCallbacks );
  if not Assigned( GetDccCallbacks ) then
    RefuseInterception( 'this IDE no longer exports GetDccCallbacks under the known name' )
  else
  begin
    PascalComInOut := GetDccCallbacks( );
    OrgPascalComInOut := PascalComInOut^;

    SetPascalComInOutIfSane;
  end;
end;

/// <summary>
/// Puts back each compiler callback this unit replaced, but only where the slot still holds our function: another
/// expert may have hooked a slot after us, and overwriting the whole record would drop its hook.
/// </summary>
procedure RestoreHookedSlots;
begin
  if @PascalComInOut.Open = @OpenPascalFile then
    PascalComInOut.Open := OrgPascalComInOut.Open;
  if @PascalComInOut.Read = @ReadPascalFile then
    PascalComInOut.Read := OrgPascalComInOut.Read;
  if @PascalComInOut.CreateV = @CreateVPascalFile then
    PascalComInOut.CreateV := OrgPascalComInOut.CreateV;
  if @PascalComInOut.Create = @CreatePascalFile then
    PascalComInOut.Create := OrgPascalComInOut.Create;
  if @PascalComInOut.Flush = @FlushPascalFile then
    PascalComInOut.Flush := OrgPascalComInOut.Flush;
  if @PascalComInOut.Write = @WritePascalFile then
    PascalComInOut.Write := OrgPascalComInOut.Write;
  if @PascalComInOut.Seek = @SeekPascalFile then
    PascalComInOut.Seek := OrgPascalComInOut.Seek;
  if @PascalComInOut.FileStatus = @FileStatusPascalFile then
    PascalComInOut.FileStatus := OrgPascalComInOut.FileStatus;
  if @PascalComInOut.Close = @ClosePascalFile then
    PascalComInOut.Close := OrgPascalComInOut.Close;
  if @PascalComInOut.FileNameDate = @FileNameDate then
    PascalComInOut.FileNameDate := OrgPascalComInOut.FileNameDate;
  if @PascalComInOut.BMessage = @BMessagePascal then
    PascalComInOut.BMessage := OrgPascalComInOut.BMessage;
  if @PascalComInOut.MultiLineMessage = @MultiLineMessagePascal then
    PascalComInOut.MultiLineMessage := OrgPascalComInOut.MultiLineMessage;
end;

procedure FiniCompileInterceptor;
begin
  if not Assigned( CompileInterceptorServices ) then
    Exit;
  // From here on GetCompileInterceptorServices returns nil instead of re-initialising and re-patching
  InterceptorFinalized := True;
  // Unhook first: put the compiler's own callbacks back, so no compiler call can reach this DLL's hooks
  // once the services are gone (or once the DLL is unloaded)
  if PascalComInOut <> nil then
  begin
    RestoreHookedSlots;
    PascalComInOut  := nil;
  end;

  // Withdrawn, not freed: a hook already running on the compiler's thread has read the services into its own variable
  // and goes on using them.  Nothing here can wait for it: this runs under the loader lock, and a thread Windows has
  // ended never leaves its hook.  The process is closing, and Windows takes the memory back.
  CompileInterceptorServices := nil;
end;

initialization
  OpenHandles       := TOpenHandles.Create;

finalization
  FiniCompileInterceptor;
  // OpenHandles stays, as the services do: the same running hook looks its files up in it

end.

