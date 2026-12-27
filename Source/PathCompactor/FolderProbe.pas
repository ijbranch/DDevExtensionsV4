{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FolderProbe;

/// <summary>
/// Asks the disc whether folders exist, and remembers the answers and the computers that did not give one.
/// </summary>
/// <remarks>
/// Each try of a server that is off can take many seconds.  Once one has failed, the other folders on that computer
/// or share are not tried.  Shared by the IDE Path Compactor and the IDE Path Sorter.
/// </remarks>

interface

uses
  System.Generics.Collections;

type
  /// <summary>What is known about a folder.</summary>
  TFolderState = (
    /// <summary>It is there.</summary>
    fsExists,
    /// <summary>The disc was asked and has no such folder.</summary>
    fsMissing,
    /// <summary>The disc could not be asked ( a server that is off, a drive that is not there, access refused ), so nothing is
    /// known.</summary>
    fsUnreachable );

  /// <summary>Folder states, each asked for once.</summary>
  TFolderProbe = class
  private
    /// <summary>The answers so far, by folder in lower case.</summary>
    FStates: TDictionary<string, TFolderState>;
    /// <summary>The computers, shares and drives that did not answer, in lower case.</summary>
    FOffline: TDictionary<string, Boolean>;
    /// <summary>Tells whether the drive of a folder Windows did not find is there at all; an absent one is remembered.  Asks
    /// for its root, once.</summary>
    /// <param name="AFolder">The folder.</param>
    /// <param name="ADrive">Its drive or share, in lower case.</param>
    /// <returns>False when the drive is not there; True for a network share, whose errors say so themselves.</returns>
    function DriveIsThere( const AFolder, ADrive: string ): Boolean;
  protected
    /// <summary>Asks the disc; virtual so a test can count and answer the questions.</summary>
    /// <param name="AFolder">The folder.</param>
    /// <returns>0 when it exists, otherwise the Windows error.</returns>
    function Ask( const AFolder: string ): Cardinal; virtual;
  public
    /// <summary>Creates a probe that knows nothing yet.</summary>
    constructor Create;
    /// <summary>Frees the answers.</summary>
    destructor Destroy; override;
    /// <summary>Tells whether a folder exists.</summary>
    /// <param name="AFolder">The full path.</param>
    /// <returns>Its state, as found the first time it was asked for.</returns>
    function State( const AFolder: string ): TFolderState;
    /// <summary>Forgets every answer, so the disc is asked again.</summary>
    procedure Clear;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils;

constructor TFolderProbe.Create;
begin
  inherited Create;
  FStates           := TDictionary<string, TFolderState>.Create;
  FOffline          := TDictionary<string, Boolean>.Create;
end;

destructor TFolderProbe.Destroy;
begin
  FOffline.Free;
  FStates.Free;
  inherited Destroy;
end;

procedure TFolderProbe.Clear;
begin
  FStates.Clear;
  FOffline.Clear;
end;

function TFolderProbe.Ask( const AFolder: string ): Cardinal;
begin
  // Not DirectoryExists: it gives no reason, and calls a folder this user may not list missing
  var Attributes    := GetFileAttributes( PChar( AFolder ) );
  if Attributes = INVALID_FILE_ATTRIBUTES then
    Exit( GetLastError );
  if Attributes and FILE_ATTRIBUTE_DIRECTORY = 0 then
    Exit( ERROR_PATH_NOT_FOUND ); // a file
  Result            := ERROR_SUCCESS;
  if Attributes and FILE_ATTRIBUTE_REPARSE_POINT <> 0 then
  begin
    // A link answers for itself; what counts is the folder it leads to
    var Folder      := CreateFile( PChar( AFolder ), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
      OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, 0 );
    if Folder = INVALID_HANDLE_VALUE then
      Exit( GetLastError );
    CloseHandle( Folder );
  end;
end;

function TFolderProbe.DriveIsThere( const AFolder, ADrive: string ): Boolean;
begin
  if ( Length( ADrive ) <> 2 ) or ( ADrive[ 2 ] <> ':' ) then
    Exit( True );
  // The root of a drive that is there is always found, so a root that is not found is an absent drive
  if Length( AFolder ) <= Length( ADrive + '\' ) then
    FOffline.AddOrSetValue( ADrive, True )
  else
    State( Copy( AFolder, 1, Length( ADrive ) ) + '\' );
  Result            := not FOffline.ContainsKey( ADrive );
end;

function TFolderProbe.State( const AFolder: string ): TFolderState;
begin
  var Key           := AnsiLowerCase( AFolder );
  if FStates.TryGetValue( Key, Result ) then
    Exit;

  var Share         := ExtractFileDrive( Key );
  var Computer      := Share;
  if Share.StartsWith( '\\' ) then
    Computer        := ExtractFileDir( Share );

  Result            := fsUnreachable;
  if not ( FOffline.ContainsKey( Share ) or FOffline.ContainsKey( Computer ) ) then
  begin
    var Error       := Ask( AFolder );
    case Error of // any other error: not known to be missing
      ERROR_SUCCESS:
        Result      := fsExists;
      ERROR_FILE_NOT_FOUND, ERROR_INVALID_NAME, ERROR_BAD_PATHNAME:
        Result      := fsMissing;
      ERROR_PATH_NOT_FOUND, ERROR_INVALID_DRIVE: // also what Windows says of every folder on an unplugged or unmapped drive
        if DriveIsThere( AFolder, Share ) then
          Result    := fsMissing;
      ERROR_BAD_NET_NAME: // no such share now: the server may be starting, or the share gone for good
        FOffline.AddOrSetValue( Share, True );
      ERROR_BAD_NETPATH, ERROR_NETWORK_UNREACHABLE, ERROR_HOST_UNREACHABLE, ERROR_SEM_TIMEOUT:
        FOffline.AddOrSetValue( Computer, True );
    end;
  end;
  FStates.Add( Key, Result );
end;

end.
