{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit LibraryPathRegistry;

/// <summary>
/// Reads, writes and sorts the IDE's library path values, for the IDE Path Sorter and the IDE Path Compactor.
/// </summary>
/// <remarks>Free of ToolsAPI, so the writing is tested under a registry key of the tests' own.</remarks>

interface

uses
  System.SysUtils, System.Classes, PathCompactorCore, LibraryPathBackups;

type
  /// <summary>Raised when a library-path value cannot be written, reads back differently, or would lose an entry.</summary>
  ELibraryPathError = class( Exception );

  /// <summary>The path values stored under <c>HKCU\&lt;base key&gt;\Library\&lt;platform&gt;</c>.</summary>
  TLibraryPathRegistry = class
  private
    /// <summary>Backing field for BaseRegistryKey.</summary>
    FBaseRegistryKey: string;
    /// <summary>The registry key of a platform's values.</summary>
    /// <param name="APlatform">The platform name.</param>
    /// <returns>The key path relative to HKEY_CURRENT_USER.</returns>
    function LibraryKey( const APlatform: string ): string;
    /// <summary>Tells whether a platform has a path value at all; <see cref="ReadPaths"/> answers empty for none and for an
    /// empty one.</summary>
    /// <param name="PathType">The path value.</param>
    /// <param name="APlatform">The platform sub-key.</param>
    /// <returns>False also when the platform has no key.</returns>
    function HasPaths( PathType: TLibraryPathType; const APlatform: string ): Boolean;
    /// <summary>Removes a path value.</summary>
    /// <param name="PathType">The path value.</param>
    /// <param name="APlatform">The platform sub-key.</param>
    /// <returns>True when it is gone, also when it was not there.</returns>
    function RemovePaths( PathType: TLibraryPathType; const APlatform: string ): Boolean;
  public
    /// <summary>Creates the reader and writer for one IDE's settings.</summary>
    /// <param name="ABaseRegistryKey">The IDE's base registry key, relative to HKEY_CURRENT_USER.</param>
    constructor Create( const ABaseRegistryKey: string );
    /// <summary>Returns the platforms that have a Library sub-key, and Win32 always.</summary>
    /// <returns>A new sorted list of platform names that the caller must free.</returns>
    function GetAvailablePlatforms: TStringList;
    /// <summary>Reads a path value as stored; <c>%NAME%</c> in it is not expanded.</summary>
    /// <param name="PathType">The path value to read.</param>
    /// <param name="APlatform">The platform sub-key.</param>
    /// <returns>The stored text, or an empty string when there is none.</returns>
    function ReadPaths( PathType: TLibraryPathType; const APlatform: string ): string;
    /// <summary>Writes a path value, keeping its registry type, and verifies it by read-back.</summary>
    /// <param name="PathType">The value to write.</param>
    /// <param name="APlatform">The platform sub-key, which must exist.</param>
    /// <param name="APaths">The new value.</param>
    /// <exception cref="ELibraryPathError">The platform has no key here, the key could not be opened, the value there
    /// is not text, or it did not read back as written.</exception>
    /// <exception cref="System.Win.Registry.ERegistryException">Windows refused the write.</exception>
    procedure WritePaths( PathType: TLibraryPathType; const APlatform, APaths: string );
    /// <summary>Writes the value of each backup: all of them, or none.</summary>
    /// <param name="ABackups">The backups, each of a path type this version knows.</param>
    /// <exception cref="ELibraryPathError">One could not be written.  Those written before it have been put back; the
    /// message names any that could not be.</exception>
    procedure WriteAll( const ABackups: TArray<TPathBackup> );

    /// <summary>Base registry key under which the Library sub-key lives.</summary>
    property BaseRegistryKey: string read FBaseRegistryKey;
  end;

/// <summary>Sorts path entries, ignoring case; duplicates are kept.</summary>
/// <param name="AEntries">The entries.</param>
/// <returns>The same entries in alphabetical order.</returns>
/// <exception cref="ELibraryPathError">The result does not hold exactly the entries given.</exception>
function SortedPaths( const AEntries: TArray<string> ): TArray<string>;

/// <summary>Tells whether two lists hold the same entries, each as often, whatever their order.</summary>
/// <param name="AFirst">One list.</param>
/// <param name="ASecond">The other.</param>
/// <returns>True when neither has an entry the other lacks; case counts.</returns>
function SameEntries( const AFirst, ASecond: TArray<string> ): Boolean;

/// <summary>Removes the entries that are empty or only spaces: they name no folder, and are drawn as nothing.</summary>
/// <param name="AEntries">The list to clean.</param>
procedure RemoveBlankEntries( AEntries: TStrings );

implementation

uses
  Winapi.Windows, System.Win.Registry, System.Generics.Collections, System.Generics.Defaults;

function SameEntries( const AFirst, ASecond: TArray<string> ): Boolean;
begin
  if Length( AFirst ) <> Length( ASecond ) then
    Exit( False );
  var Counts        := TDictionary<string, Integer>.Create;
  try
    for var Entry in AFirst do
    begin
      var Count     := 0;
      if not Counts.TryGetValue( Entry, Count ) then
        Count       := 0;
      Counts.AddOrSetValue( Entry, Count + 1 );
    end;
    for var Entry in ASecond do
    begin
      var Count     : Integer;
      if not Counts.TryGetValue( Entry, Count ) or ( Count = 0 ) then
        Exit( False );
      Counts[ Entry ] := Count - 1;
    end;
  finally
    Counts.Free;
  end;
  Result            := True;
end;

function SortedPaths( const AEntries: TArray<string> ): TArray<string>;
begin
  Result            := Copy( AEntries );
  TArray.Sort<string>( Result, TComparer<string>.Construct(
      function( const Left, Right: string ): Integer
      begin
        Result      := CompareText( Left, Right );
        if Result = 0 then
          Result    := CompareStr( Left, Right );
      end ) );
  if not SameEntries( AEntries, Result ) then
    raise ELibraryPathError.Create( 'Sorting would not have kept every path, so nothing was sorted.' );
end;

procedure RemoveBlankEntries( AEntries: TStrings );
begin
  for var I := AEntries.Count - 1 downto 0 do
    if Trim( AEntries[ I ] ) = '' then
      AEntries.Delete( I );
end;

{ TLibraryPathRegistry }

constructor TLibraryPathRegistry.Create( const ABaseRegistryKey: string );
begin
  inherited Create;
  FBaseRegistryKey  := ABaseRegistryKey;
end;

function TLibraryPathRegistry.LibraryKey( const APlatform: string ): string;
begin
  Result            := FBaseRegistryKey + '\Library\' + APlatform;
end;

function TLibraryPathRegistry.GetAvailablePlatforms: TStringList;
begin
  Result            := TStringList.Create;
  var Reg           := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly( FBaseRegistryKey + '\Library' ) then
      Reg.GetKeyNames( Result );
    // Always ensure Win32 is available
    if Result.IndexOf( 'Win32' ) < 0 then
      Result.Add( 'Win32' );
    Result.Sort;
  finally
    Reg.Free;
  end;
end;

function TLibraryPathRegistry.ReadPaths( PathType: TLibraryPathType; const APlatform: string ): string;
begin
  Result            := '';
  var Reg           := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    // A value that is not text has nothing to show here, and WritePaths refuses it
    if Reg.OpenKeyReadOnly( LibraryKey( APlatform ) ) and
      ( Reg.GetDataType( PathType.ToRegistryValueName ) in [ rdString, rdExpandString ] ) then
      Result        := Reg.ReadString( PathType.ToRegistryValueName );
  finally
    Reg.Free;
  end;
end;

function TLibraryPathRegistry.HasPaths( PathType: TLibraryPathType; const APlatform: string ): Boolean;
begin
  var Reg           := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    Result          := Reg.OpenKeyReadOnly( LibraryKey( APlatform ) ) and Reg.ValueExists( PathType.ToRegistryValueName );
  finally
    Reg.Free;
  end;
end;

function TLibraryPathRegistry.RemovePaths( PathType: TLibraryPathType; const APlatform: string ): Boolean;
begin
  if HasPaths( PathType, APlatform ) then
  begin
    var Reg         := TRegistry.Create( KEY_READ or KEY_WRITE );
    try
      Reg.RootKey   := HKEY_CURRENT_USER;
      if Reg.OpenKey( LibraryKey( APlatform ), False ) then
        Reg.DeleteValue( PathType.ToRegistryValueName );
    finally
      Reg.Free;
    end;
  end;
  Result            := not HasPaths( PathType, APlatform );
end;

procedure TLibraryPathRegistry.WritePaths( PathType: TLibraryPathType; const APlatform, APaths: string );
begin
  var Name          := PathType.ToRegistryValueName;
  // Without KEY_WOW64_64KEY Windows turns a leading %ProgramFiles% into %ProgramFiles(x86)% when the 32-bit IDE writes
  // it.  The key is the same one: this part of the registry is shared
  var Reg           := TRegistry.Create( KEY_READ or KEY_WRITE or KEY_WOW64_64KEY );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    // Never made here: the IDE makes a platform's key when the platform is installed, and one it does not know would
    // appear in its lists
    if not Reg.KeyExists( LibraryKey( APlatform ) ) then
      raise ELibraryPathError.CreateFmt( 'The platform %s is not installed in this IDE ( there is no registry key "%s" ).',
        [ APlatform, LibraryKey( APlatform ) ] );
    if not Reg.OpenKey( LibraryKey( APlatform ), False ) then
      raise ELibraryPathError.CreateFmt( 'The registry key "%s" could not be opened for writing.', [ LibraryKey( APlatform ) ] );
    if not Reg.ValueExists( Name ) then
      Reg.WriteString( Name, APaths )
    else
      case Reg.GetDataType( Name ) of
        rdString:
          Reg.WriteString( Name, APaths );
        rdExpandString:
          Reg.WriteExpandString( Name, APaths );
      else
        raise ELibraryPathError.CreateFmt( 'The %s value for %s is not text, so it was left as it is.',
          [ PathType.ToDisplayName, APlatform ] );
      end;
  finally
    Reg.Free;
  end;

  // A write is only done when it reads back as written.
  if ( ReadPaths( PathType, APlatform ) <> APaths ) then
    raise ELibraryPathError.CreateFmt( 'The %s value for %s did not read back as written.',
      [ PathType.ToDisplayName, APlatform ] );
end;

procedure TLibraryPathRegistry.WriteAll( const ABackups: TArray<TPathBackup> );

  /// <summary>Puts one value back, unless it holds that already.</summary>
  /// <param name="AValue">The value from before.</param>
  /// <param name="AExisted">False when there was none: what was written is removed.</param>
  /// <returns>False when Windows refused it.</returns>
  function PutBack( const AValue: TPathBackup; AExisted: Boolean ): Boolean;
  begin
    if not AExisted then
      Exit( RemovePaths( AValue.PathType, AValue.Platform ) );
    Result          := True;
    try
      if ReadPaths( AValue.PathType, AValue.Platform ) <> AValue.Paths then
        WritePaths( AValue.PathType, AValue.Platform, AValue.Paths );
    except
      on ELibraryPathError do
        Result      := False;
      on ERegistryException do
        Result      := False;
    end;
  end;

begin
  var Before        : TArray<TPathBackup> := nil;
  var Existed       : TArray<Boolean> := nil;
  for var Backup in ABackups do
  begin
    Before          := Before + [ TPathBackup.Snapshot( Backup.PathType, Backup.Platform,
      ReadPaths( Backup.PathType, Backup.Platform ) ) ];
    Existed         := Existed + [ HasPaths( Backup.PathType, Backup.Platform ) ];
  end;

  for var I := 0 to High( ABackups ) do
  begin
    var Problem     := '';
    try
      if ABackups[ I ].Paths <> Before[ I ].Paths then
        WritePaths( ABackups[ I ].PathType, ABackups[ I ].Platform, ABackups[ I ].Paths );
    except
      on E: ELibraryPathError do
        Problem     := E.Message;
      on E: ERegistryException do
        Problem     := E.Message;
    end;
    if Problem = '' then
      Continue;

    // The one that failed as well: it can have been written and read back wrongly
    var Stuck       := '';
    for var K := I downto 0 do
      if not PutBack( Before[ K ], Existed[ K ] ) then
        Stuck       := Stuck + #13#10 + '    ' + Before[ K ].Platform + ' / ' + Before[ K ].PathType.ToDisplayName;
    if Stuck <> '' then
      Problem       := Problem + #13#10#13#10 + 'These could not be put back:' + Stuck
    else if I > 0 then
      Problem       := Problem + #13#10#13#10 + 'The values written before it have been put back.';
    raise ELibraryPathError.Create( Problem );
  end;
end;

end.
