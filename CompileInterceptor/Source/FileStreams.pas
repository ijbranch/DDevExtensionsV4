{******************************************************************************}
{*                                                                            *}
{* CompileInterceptor IDE Plugin                                              *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit FileStreams;

/// <summary>
/// A <see cref="TStream"/> over a compiler file handle that calls the Delphi compiler's original file I/O
/// callbacks ( <see cref="TOrgStream"/> ).  The write pool, buffered writer, injecting stream, shared file cache and
/// whole-file readers that were here served only the C++ compiler path, which no build uses, and are removed.
/// </summary>

{$I CompileInterceptor.inc}

interface

uses
  Winapi.Windows, System.Classes;

const
  /// <summary>What the compiler's open and create callbacks return when there is no file.</summary>
  cNoCompilerHandle = -1;

type

  /// <summary>
  /// A file handle as the compiler's callback table passes it: a 32-bit integer in the 32-bit and in the 64-bit IDE
  /// ( <c>Cominout.BFileClose( Integer )</c> and the rest, read from the exports of <c>coreide370.bpl</c> ).  Never
  /// <c>THandle</c>, which is 8 bytes on Win64.
  /// </summary>
  TCompilerHandle = Integer;

  /// <summary>Pointer to a <see cref="TOrgStreamData"/> record.</summary>
  POrgStreamData = ^TOrgStreamData;
  /// <summary>
  /// Snapshot of the original (pre-hook) Pascal compiler file I/O callbacks. Streams in
  /// this unit invoke these to perform the underlying disk operations.
  /// </summary>
  TOrgStreamData = record
    /// <summary>Original compiler file open callback.</summary>
    Open: function( const Filename: PAnsiChar ): TCompilerHandle; pascal;
    /// <summary>Original compiler file seek callback.</summary>
    Seek: function( hFile: TCompilerHandle; Offset, Origin: Integer ): Integer; pascal;
    /// <summary>Original compiler file read callback.</summary>
    Read: function( hFile: TCompilerHandle; Buffer: PByte; Size: Cardinal ): Integer; pascal;
    /// <summary>Original compiler file write callback.</summary>
    Write: function( hFile: TCompilerHandle; Buffer: PByte; Size: Cardinal ): Integer; pascal;
    /// <summary>Original compiler file status callback returning date and size.</summary>
    FileStatus: function( hFile: TCompilerHandle; out FileDate: Integer; out FileSize: Integer ): Integer; pascal;
  end;

  /// <summary>
  /// VCL <see cref="TStream"/> facade over a compiler file handle that delegates each
  /// operation back to the IDE's original file I/O callbacks held in
  /// <see cref="TOrgStreamData"/>.
  /// </summary>
  TOrgStream = class( TStream )
  private
    /// <summary>Compiler-issued file handle.</summary>
    FHandle: TCompilerHandle;
    /// <summary>Pointer to the original compiler I/O callbacks.</summary>
    FOrgStreamData: POrgStreamData;
  protected
    /// <summary>32-bit <c>SetSize</c>: routes through <c>Seek</c>.</summary>
    /// <param name="NewSize">Position to seek to.</param>
    procedure SetSize( NewSize: Longint ); override;
  public
    /// <summary>Creates a stream over the compiler file handle <paramref name="AHandle"/> using the supplied callbacks.</summary>
    /// <param name="AHandle">File handle issued by the original compiler open callback.</param>
    /// <param name="AOrgStreamData">Original compiler I/O callbacks used for every operation.</param>
    constructor Create( AHandle: TCompilerHandle; AOrgStreamData: POrgStreamData );

    /// <summary>Reads up to <paramref name="Count"/> bytes via the original compiler read callback.</summary>
    /// <param name="Buffer">Receives the bytes read.</param>
    /// <param name="Count">Maximum number of bytes to read.</param>
    /// <returns>Number of bytes read, or 0 when the handle is invalid.</returns>
    function Read( var Buffer; Count: Integer ): Integer; override;
    /// <summary>Writes up to <paramref name="Count"/> bytes via the original compiler write callback.</summary>
    /// <param name="Buffer">Bytes to write.</param>
    /// <param name="Count">Number of bytes to write.</param>
    /// <returns>Number of bytes written, or 0 when the handle is invalid.</returns>
    function Write( const Buffer; Count: Integer ): Integer; override;
    /// <summary>Repositions via the original compiler seek callback (32-bit overload).</summary>
    /// <param name="Offset">Distance to move, relative to <paramref name="Origin"/>.</param>
    /// <param name="Origin">Reference point: beginning, current position or end.</param>
    /// <returns>The original seek callback's result, or 0 when the handle is invalid.</returns>
    function Seek( Offset: Longint; Origin: Word ): Longint; override;

    /// <summary>Underlying compiler file handle.</summary>
    property Handle: TCompilerHandle read FHandle;
  end;

implementation

{ TOrgStream }

constructor TOrgStream.Create( AHandle: TCompilerHandle; AOrgStreamData: POrgStreamData );
begin
  inherited Create;
  FHandle           := AHandle;
  FOrgStreamData    := AOrgStreamData;
end;

procedure TOrgStream.SetSize( NewSize: Longint );
begin
  Seek( NewSize, soFromBeginning );
end;

function TOrgStream.Read( var Buffer; Count: Integer ): Integer;
begin
  if FHandle <> cNoCompilerHandle then
    Result          := FOrgStreamData.Read( FHandle, PByte( @Buffer ), Count )
  else
    Result          := 0;
end;

function TOrgStream.Write( const Buffer; Count: Integer ): Integer;
begin
  if FHandle <> cNoCompilerHandle then
    Result          := FOrgStreamData.Write( FHandle, PByte( @Buffer ), Count )
  else
    Result          := 0;
end;

function TOrgStream.Seek( Offset: Longint; Origin: Word ): Longint;
begin
  if FHandle <> cNoCompilerHandle then
    Result          := FOrgStreamData.Seek( FHandle, Integer( Offset ), Integer( Origin ) )
  else
    Result          := 0;
end;

end.
