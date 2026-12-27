{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit AtomicFileReplace;

/// <summary>Writing a file so a failure never leaves it truncated: the new content goes to a temporary file beside
/// it, which then replaces it in one step.  The one implementation every feature uses ( 2026-12-15: eight copies had
/// grown, one without the flush to disk, most with a fixed temporary name both IDEs could write at once ).
/// </summary>
/// <remarks>RTL only, so the test suite links it.</remarks>

interface

uses
  System.SysUtils;

/// <summary>
/// A unique temporary file, beside <paramref name="FileName"/>, for a save to write before it replaces the real file.
/// Unique per call, because the 32-bit and 64-bit IDE may save the same file at the same time.
/// </summary>
/// <param name="FileName">The file the save will replace.</param>
/// <returns><paramref name="FileName"/> followed by <c>.&lt;GUID&gt;.tmp</c>; where that would be longer than a path Windows
/// opens, seven random characters and <c>.tmp</c> in the same folder, which always fits.</returns>
function TempFileNameFor( const FileName: string ): string;

/// <summary>
/// Flushes the fully written <paramref name="TempName"/> to the disk, then replaces <paramref name="FileName"/> with it
/// in one step (<c>MoveFileEx</c> with <c>MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH</c>), so a crash or a
/// power loss leaves either the old file or the new one, never a truncated one.  The old file's attributes ( hidden,
/// system, archive, ... ) are kept, and a read-only mark on <paramref name="TempName"/> ( a copy of a read-only file has
/// one ) is dropped, so the file can be written again; alternate data streams and permissions set on the file itself are not.  A file
/// another program holds for a moment is tried again for up to a quarter of a second.  A symbolic or hard link is replaced itself:
/// it becomes a file of its own, and the file it led to keeps the old content.
/// </summary>
/// <param name="TempName">The newly written content, closed.</param>
/// <param name="FileName">The file to replace (it need not exist yet).</param>
/// <exception cref="System.SysUtils.EInOutError">The replacement failed; <paramref name="FileName"/> is unchanged and
/// <paramref name="TempName"/> has been deleted.  <c>ErrorCode</c> is the Windows error.</exception>
procedure ReplaceFileAtomically( const TempName, FileName: string );

/// <summary>
/// Writes <paramref name="FileName"/> through a temporary file beside it: <paramref name="Write"/> writes the content,
/// then <see cref="ReplaceFileAtomically"/> puts it in place.  The temporary file never outlives the call, whichever
/// half fails.
/// </summary>
/// <param name="FileName">The file to write (it need not exist yet).</param>
/// <param name="Write">Writes the whole content to the file name it is given, and closes it.  What it raises passes
/// through, with <paramref name="FileName"/> unchanged.</param>
/// <exception cref="System.SysUtils.EArgumentNilException"><paramref name="Write"/> is nil.</exception>
/// <exception cref="System.SysUtils.EInOutError">The replacement failed; <paramref name="FileName"/> is unchanged.
/// </exception>
procedure WriteFileAtomically( const FileName: string; const Write: TProc<string> );

/// <summary>Puts a copy kept aside back over a file, trying again for up to a quarter of a second while another program holds
/// the file.  Unlike <see cref="ReplaceFileAtomically"/> it never deletes the copy, which may be the only one.</summary>
/// <param name="KeptName">The copy; gone when it is back in place, otherwise still there.</param>
/// <param name="FileName">The file it was copied from.</param>
/// <returns>0, or the Windows error of the last attempt.</returns>
function PutKeptFileBack( const KeptName, FileName: string ): Cardinal;

implementation

uses
  Winapi.Windows;

const
  /// <summary>How often a step is tried while another program holds the file, and the pause between, in ms.</summary>
  LockedAttempts    = 10;
  LockedPause       = 25;
  /// <summary>The longest full path Windows opens without the long-path prefix ( <c>MAX_PATH</c> less the null ).
  /// </summary>
  MaxPathLength     = MAX_PATH - 1;
  /// <summary>Random characters in a short temporary name: with <c>.tmp</c> it fits in the longest folder Windows
  /// creates ( 247 characters, and the backslash ).</summary>
  ShortNameLength   = 7;

function TempFileNameFor( const FileName: string ): string;
begin
  var sUnique       := TGUID.NewGuid.ToString.Trim( [ '{', '}' ] );
  Result            := FileName + '.' + sUnique + '.tmp';
  if Length( Result ) > MaxPathLength then
    Result          := ExtractFilePath( FileName ) + sUnique.Substring( 0, ShortNameLength ) + '.tmp';
end;

/// <summary>Runs one file operation, again after a short pause while it fails because another program ( a virus scanner,
/// the other IDE ) holds the file.  A reader that does not share deletion shows as "access denied", like a file that
/// can never be replaced, so that error is tried again too unless ANeverReplaceable says waiting cannot help.</summary>
/// <param name="AOperation">The operation; returns 0, or the Windows error.</param>
/// <param name="ANeverReplaceable">True when an "access denied" is permanent.</param>
/// <returns>0, or the Windows error of the last attempt.</returns>
function RetryWhileLocked( const AOperation: TFunc<Cardinal>; ANeverReplaceable: Boolean ): Cardinal;
begin
  for var iAttempt := 1 to LockedAttempts do
  begin
    if iAttempt > 1 then
      Sleep( LockedPause );
    Result          := AOperation( );
    if ( Result <> ERROR_SHARING_VIOLATION ) and ( ( Result <> ERROR_ACCESS_DENIED ) or ANeverReplaceable ) then
      Exit;
  end;
end;

function PutKeptFileBack( const KeptName, FileName: string ): Cardinal;
begin
  Result            := RetryWhileLocked(
    function: Cardinal
    begin
      if MoveFileEx( PChar( KeptName ), PChar( FileName ), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH ) then
        Result      := ERROR_SUCCESS
      else
        Result      := Winapi.Windows.GetLastError;
    end, False );
end;

/// <summary>Writes what the system still caches of a file to the disk.  The move's own write-through covers the rename
/// only: without this a power loss could leave the new name on an empty file.</summary>
/// <param name="AFileName">The file.</param>
/// <returns>0, or the Windows error.</returns>
function FlushToDisk( const AFileName: string ): Cardinal;
begin
  var hFile         := CreateFile( PChar( AFileName ), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0 );
  if hFile = INVALID_HANDLE_VALUE then
    Exit( Winapi.Windows.GetLastError );
  try
    if FlushFileBuffers( hFile ) then
      Result        := ERROR_SUCCESS
    else
      Result        := Winapi.Windows.GetLastError;
  finally
    CloseHandle( hFile );
  end;
end;

procedure ReplaceFileAtomically( const TempName, FileName: string );
const
  // What SetFileAttributes can set, less read-only: a read-only file refuses the move, so it is never carried over
  CarriedAttributes = FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_SYSTEM or FILE_ATTRIBUTE_ARCHIVE or
    FILE_ATTRIBUTE_NOT_CONTENT_INDEXED;
begin
  var iAttributes   := GetFileAttributes( PChar( FileName ) );
  var bExists       := ( iAttributes <> INVALID_FILE_ATTRIBUTES );
  var bNeverReplaceable := bExists and
    ( ( iAttributes and ( FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_DIRECTORY ) ) <> 0 );
  // A read-only file can be neither flushed nor, after a failure, deleted
  var iTempAttributes := GetFileAttributes( PChar( TempName ) );
  var iError        : Cardinal := ERROR_SUCCESS;
  if ( iTempAttributes <> INVALID_FILE_ATTRIBUTES ) and ( ( iTempAttributes and FILE_ATTRIBUTE_READONLY ) <> 0 ) and
    not SetFileAttributes( PChar( TempName ), iTempAttributes and not FILE_ATTRIBUTE_READONLY ) then
    iError          := Winapi.Windows.GetLastError;
  if iError = ERROR_SUCCESS then
    iError          := RetryWhileLocked(
      function: Cardinal
      begin
        Result      := FlushToDisk( TempName );
      end, False );
  if ( iError = ERROR_SUCCESS ) and bExists and not bNeverReplaceable then
    if not SetFileAttributes( PChar( TempName ), iAttributes and CarriedAttributes ) then
      iError        := Winapi.Windows.GetLastError;
  // Not ReplaceFile, which would keep streams and permissions too: it renames the old file away first, and another
  // process ( the other IDE, reading its settings ) then finds no file at all for a moment
  if iError = ERROR_SUCCESS then
    iError          := RetryWhileLocked(
      function: Cardinal
      begin
        if MoveFileEx( PChar( TempName ), PChar( FileName ), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH ) then
          Result    := ERROR_SUCCESS
        else
          Result    := Winapi.Windows.GetLastError;
      end, bNeverReplaceable );
  if iError <> ERROR_SUCCESS then
  begin
    System.SysUtils.DeleteFile( TempName );
    var oError      := EInOutError.CreateFmt( 'Cannot replace "%s": %s', [ FileName, SysErrorMessage( iError ) ] );
    oError.ErrorCode := Integer( iError );
    raise oError;
  end;
end;

procedure WriteFileAtomically( const FileName: string; const Write: TProc<string> );
begin
  if not Assigned( Write ) then
    raise EArgumentNilException.Create( 'WriteFileAtomically needs a procedure that writes the content' );
  var TempName      := TempFileNameFor( FileName );
  try
    Write( TempName );
  except
    System.SysUtils.DeleteFile( TempName );
    raise;
  end;
  ReplaceFileAtomically( TempName, FileName );
end;

end.
