{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit CompileBackupStore;

/// <summary>
/// The files of the Compile Backup feature: writes the ".cbk" copy beside a source file, deletes it again, and never
/// replaces or deletes one it did not write itself.  Such a copy was left by a crash and may be the only one of lost work.
/// </summary>
/// <remarks>Free of the IDE, so the test suite links it.</remarks>

interface

uses
  System.SysUtils, System.Generics.Collections;

type
  /// <summary>The backup copies one IDE session wrote.</summary>
  TCompileBackupStore = class( TObject )
  private type
    /// <summary>What tells a copy this session wrote from one written by another IDE since.</summary>
    TFileStamp = record
      /// <summary>Last write time, as a file time.</summary>
      WriteTime: Int64;
      /// <summary>Size in bytes.</summary>
      Size: Int64;
    end;
  private
    /// <summary>The copies this session wrote, by upper-case path.</summary>
    FWritten: TDictionary<string, TFileStamp>;
    /// <summary>Reads a file's stamp.</summary>
    /// <param name="AFileName">The file.</param>
    /// <param name="AStamp">Receives the stamp.</param>
    /// <returns>False when the file does not exist.</returns>
    class function ReadStamp( const AFileName: string; out AStamp: TFileStamp ): Boolean; static;
    /// <summary>Whether two files hold the same bytes.</summary>
    /// <param name="AFirst">One file.</param>
    /// <param name="ASecond">The other.</param>
    /// <returns>True when they do; False also when one cannot be read.</returns>
    class function SameContent( const AFirst, ASecond: string ): Boolean; static;
    /// <summary>Deletes the half-written copies a crash left beside a source file.</summary>
    /// <param name="ABackupFileName">The backup they were to become.</param>
    class procedure DeleteStaleTempFiles( const ABackupFileName: string ); static;
    /// <summary>Whether a backup on disk is still the one this session wrote.</summary>
    /// <param name="ABackupFileName">The backup.</param>
    /// <returns>True when it is.</returns>
    function IsOurs( const ABackupFileName: string ): Boolean;
    /// <summary>Deletes this session's last copy where another IDE, writing its own, renamed it to a numbered name.</summary>
    /// <param name="ABackupFileName">The backup's own name, without a number.</param>
    /// <param name="AWritten">The stamp of the copy to delete; every other numbered copy stays.</param>
    /// <returns>False when such a copy is there and could not be deleted.</returns>
    class function DeleteMovedCopy( const ABackupFileName: string; const AWritten: TFileStamp ): Boolean; static;
  public
    /// <summary>Creates a store that has written nothing.</summary>
    constructor Create;
    /// <summary>Frees the store; the files stay.</summary>
    destructor Destroy; override;
    /// <summary>The name of a file's backup copy.</summary>
    /// <param name="AFileName">The source file.</param>
    /// <returns>The name with ".cbk" added.</returns>
    class function BackupFileName( const AFileName: string ): string; static;
    /// <summary>
    /// Writes the backup copy of a file.  A copy already there that this session did not write is first renamed to the
    /// next free ".cbk.1", ".cbk.2" and so on, unless it holds nothing that the new copy or the file itself does not.
    /// This session's previous copy goes, also where another IDE had renamed it so: two IDEs leave one copy each.
    /// </summary>
    /// <param name="AFileName">The source file.</param>
    /// <param name="AWrite">Writes the content to the file name it is given.</param>
    /// <returns>The name the earlier copy was kept under, or an empty string when there was none to keep.</returns>
    /// <exception cref="System.SysUtils.EOSError">The earlier copy cannot be renamed, or <paramref name="AWrite"/> wrote
    /// no file; the earlier copy is left as it was.</exception>
    /// <exception cref="System.SysUtils.EInOutError">The new copy cannot take its name.</exception>
    function Write( const AFileName: string; const AWrite: TProc<string> ): string;
    /// <summary>Deletes the copy this session wrote, also where another IDE renamed it, and no other.  One that cannot be
    /// deleted ( a program holds it ) stays known as this session's, so the next backup or delete deals with it.</summary>
    /// <param name="ABackupFileName">The backup.</param>
    procedure Delete( const ABackupFileName: string );
    /// <summary>
    /// Leaves a copy on the disk for good, as one a crash left: its file was closed unsaved, so a later backup must not
    /// replace it.
    /// </summary>
    /// <param name="ABackupFileName">The backup.</param>
    procedure Release( const ABackupFileName: string );
  end;

implementation

uses
  Winapi.Windows, System.Classes, System.IOUtils, System.DateUtils, AtomicFileReplace;

constructor TCompileBackupStore.Create;
begin
  inherited Create;
  FWritten          := TDictionary<string, TFileStamp>.Create;
end;

destructor TCompileBackupStore.Destroy;
begin
  FWritten.Free;
  inherited Destroy;
end;

class function TCompileBackupStore.BackupFileName( const AFileName: string ): string;
begin
  Result            := AFileName + '.cbk';
end;

class function TCompileBackupStore.ReadStamp( const AFileName: string; out AStamp: TFileStamp ): Boolean;
begin
  var Data          := Default( TWin32FileAttributeData );
  Result            := GetFileAttributesEx( PChar( AFileName ), GetFileExInfoStandard, @Data );
  AStamp.WriteTime  := Int64( Data.ftLastWriteTime );
  AStamp.Size       := Int64( Data.nFileSizeHigh ) shl 32 or Data.nFileSizeLow;
end;

class function TCompileBackupStore.SameContent( const AFirst, ASecond: string ): Boolean;
begin
  try
    var First       := TFile.ReadAllBytes( AFirst );
    var Second      := TFile.ReadAllBytes( ASecond );
    Result          := ( Length( First ) = Length( Second ) ) and
      CompareMem( Pointer( First ), Pointer( Second ), Length( First ) );
  except
    on EFOpenError do
      Result        := False; // not shown to be the same, so the copy is kept
  end;
end;

class procedure TCompileBackupStore.DeleteStaleTempFiles( const ABackupFileName: string );
begin
  var Search: TSearchRec;
  if System.SysUtils.FindFirst( ABackupFileName + '.*.tmp', faNormal, Search ) = 0 then
    try
      repeat
        // A young one may be another IDE's, being written now
        if HoursBetween( Now, Search.TimeStamp ) >= 1 then
          System.SysUtils.DeleteFile( ExtractFilePath( ABackupFileName ) + Search.Name );
      until System.SysUtils.FindNext( Search ) <> 0;
    finally
      System.SysUtils.FindClose( Search );
    end;
end;

function TCompileBackupStore.IsOurs( const ABackupFileName: string ): Boolean;
begin
  var Written: TFileStamp;
  var Found: TFileStamp;
  Result            := FWritten.TryGetValue( AnsiUpperCase( ABackupFileName ), Written ) and
    ReadStamp( ABackupFileName, Found ) and ( Found.WriteTime = Written.WriteTime ) and ( Found.Size = Written.Size );
end;

class function TCompileBackupStore.DeleteMovedCopy( const ABackupFileName: string; const AWritten: TFileStamp ): Boolean;
begin
  Result            := True;
  var Search: TSearchRec;
  if System.SysUtils.FindFirst( ABackupFileName + '.*', faNormal, Search ) = 0 then
    try
      repeat
        var Moved   := ExtractFilePath( ABackupFileName ) + Search.Name;
        var Number: Integer;
        var Found: TFileStamp;
        // A rename keeps the write time
        if TryStrToInt( ExtractFileExt( Moved ).Substring( 1 ), Number ) and ReadStamp( Moved, Found ) and
          ( Found.WriteTime = AWritten.WriteTime ) and ( Found.Size = AWritten.Size ) then
          Result    := System.SysUtils.DeleteFile( Moved ) and Result;
      until System.SysUtils.FindNext( Search ) <> 0;
    finally
      System.SysUtils.FindClose( Search );
    end;
end;

function TCompileBackupStore.Write( const AFileName: string; const AWrite: TProc<string> ): string;
begin
  Result            := '';
  var Backup        := BackupFileName( AFileName );
  var Previous: TFileStamp;
  var HasPrevious   := FWritten.TryGetValue( AnsiUpperCase( Backup ), Previous );
  if not HasPrevious then
    DeleteStaleTempFiles( Backup );

  // Written beside its target first, so a failed write ( disk full, locked file ) never truncates the good copy
  var Temp          := TempFileNameFor( Backup );
  var Stamp: TFileStamp;
  var Ours: Boolean;
  try
    AWrite( Temp );
    // Read before the copy takes its name, under which another IDE may replace it at once
    if not ReadStamp( Temp, Stamp ) then
      RaiseLastOSError;
    Ours            := IsOurs( Backup );
    if FileExists( Backup ) and not Ours and not SameContent( Backup, Temp ) and
      not SameContent( Backup, AFileName ) then
    begin
      var Number    := 1;
      while FileExists( Backup + '.' + Number.ToString ) do
        Inc( Number );
      Result        := Backup + '.' + Number.ToString;
      if not RenameFile( Backup, Result ) then
        RaiseLastOSError;
    end;
    ReplaceFileAtomically( Temp, Backup );
  except
    System.SysUtils.DeleteFile( Temp );
    raise;
  end;

  FWritten.AddOrSetValue( AnsiUpperCase( Backup ), Stamp );
  // Only now: until the new copy stands, the moved one is the last of this session's
  if HasPrevious and not Ours then
    DeleteMovedCopy( Backup, Previous );
end;

procedure TCompileBackupStore.Delete( const ABackupFileName: string );
begin
  var Written: TFileStamp;
  var Gone          := True;
  if IsOurs( ABackupFileName ) then
    Gone            := System.SysUtils.DeleteFile( ABackupFileName )
  else if FWritten.TryGetValue( AnsiUpperCase( ABackupFileName ), Written ) then
    Gone            := DeleteMovedCopy( ABackupFileName, Written );
  // Forgotten while it is still there, it would later be taken for another's and kept for good
  if Gone then
    Release( ABackupFileName );
end;

procedure TCompileBackupStore.Release( const ABackupFileName: string );
begin
  FWritten.Remove( AnsiUpperCase( ABackupFileName ) );
end;

end.
