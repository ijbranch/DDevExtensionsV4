{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ExternalModMonitorCore;

/// <summary>
/// The changes External Mod Monitor has been told of and not yet dealt with, and when it may deal with them.  A change
/// is never dropped: one made while a project is being opened or compiled waits for the end of it.
/// </summary>
/// <remarks>RTL only and given the time by its caller, so the test suite covers it without the IDE.</remarks>

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, System.Generics.Defaults;

type
  /// <summary>What a change of a file is that the IDE saved a moment ago.</summary>
  TSavedFileChange = (
    /// <summary>The IDE's own save.</summary>
    sfcOwnSave,
    /// <summary>Another program has written the file since.</summary>
    sfcOutside,
    /// <summary>The file is not there: deleted, or on its way back in another version.</summary>
    sfcDeleted,
    /// <summary>The save is too long ago to tell.</summary>
    sfcTooOld );

  /// <summary>A file the IDE has just saved, as the save left it.</summary>
  TIdeSavedFile = record
    /// <summary>The file's last-write time ( FileAge ) when the save finished.</summary>
    WriteTime: TDateTime;
    /// <summary>
    /// GetTickCount64 after which the stamp is no longer trusted: a share may report a cached
    /// time for a while, so only a change soon after the save is matched against it.
    /// </summary>
    UntilTick: UInt64;
    /// <summary>Tells what a change of the file is.</summary>
    /// <param name="ANow">The time, as GetTickCount64 gives it.</param>
    /// <param name="AExists">The file is there.</param>
    /// <param name="AWriteTime">Its last-write time now, or 0 when that cannot be read.</param>
    /// <returns>What the change is.</returns>
    function Judge( const ANow: UInt64; const AExists: Boolean; const AWriteTime: TDateTime ): TSavedFileChange;
  end;

  /// <summary>One file changed on disk, as <see cref="TExternalChangeQueue.Take"/> hands it out.</summary>
  TExternalChange = record
    /// <summary>The file's full name.</summary>
    FileName: string;
    /// <summary>The reload must be forced: the IDE's own record of the file's time already covers this write.</summary>
    Forced: Boolean;
    /// <summary>Windows named the file.  False when only its folder is known to have changed.</summary>
    Certain: Boolean;
    /// <summary>Tell the user, and do not reload: a project file written while projects were being opened or compiled,
    /// when the IDE writes project files itself.</summary>
    ReportOnly: Boolean;
    /// <summary>How a message names the change: never more than is known.</summary>
    /// <returns>The file name, then "changed on disk", or "may have changed on disk" when not <see cref="Certain"/>.
    /// </returns>
    function Described: string;
  end;

  /// <summary>A changed file that was not there.</summary>
  TMissingFile = record
    /// <summary>The tick it was last seen missing at.</summary>
    SeenTick: UInt64;
    /// <summary>The reload it was missing for had to be forced, and no later change has taken that over yet.</summary>
    Forced: Boolean;
  end;

  /// <summary>The changed files waiting to be reloaded.</summary>
  TExternalChangeQueue = class
  private
    /// <summary>The waiting files, by name.</summary>
    FChanges: TDictionary<string, TExternalChange>;
    /// <summary>The files seen missing, by name.</summary>
    FMissing: TDictionary<string, TMissingFile>;
    /// <summary>The tick the grace period after opening a project ends at.</summary>
    FGraceUntilTick: UInt64;
    /// <summary>Backing field for Compiling.</summary>
    FCompiling: Boolean;
    /// <summary>How many scans in a row found no compile running although one was announced.</summary>
    FIdleScans: Integer;
    /// <summary>Notes that a compile was announced, or has ended.</summary>
    /// <param name="AValue">True for announced.</param>
    procedure SetCompiling( const AValue: Boolean );
  public
    /// <summary>Creates an empty queue.</summary>
    constructor Create;
    /// <summary>Frees the queue.</summary>
    destructor Destroy; override;
    /// <summary>Starts the grace period of a project being opened.</summary>
    /// <param name="ANow">The time, as GetTickCount64 gives it.</param>
    /// <param name="AGraceMs">The grace period in milliseconds.</param>
    procedure ProjectOpened( const ANow, AGraceMs: UInt64 );
    /// <summary>Adds a changed file.  One already waiting stays once, with what both reports say about it.</summary>
    /// <param name="AFileName">The file's full name.</param>
    /// <param name="AIsProjectFile">It is a project or project-group file.</param>
    /// <param name="AForced">Its reload must be forced.</param>
    /// <param name="ACertain">Windows named it, not only its folder.</param>
    /// <param name="ANow">The time.</param>
    procedure Add( const AFileName: string; const AIsProjectFile, AForced, ACertain: Boolean; const ANow: UInt64 );
    /// <summary>How long to wait before calling <see cref="Take"/>.</summary>
    /// <param name="ANow">The time.</param>
    /// <param name="ADebounceMs">The shortest wait, so that a burst of changes is taken in one go.</param>
    /// <returns>The wait in milliseconds; 0 when nothing waits, or while compiling ( ask again when it ends ).</returns>
    function DelayMs( const ANow: UInt64; const ADebounceMs: Cardinal ): Cardinal;
    /// <summary>Takes every waiting file, in name order.</summary>
    /// <param name="ANow">The time.</param>
    /// <returns>The files; none, and they stay in the queue, while compiling or within the grace period.</returns>
    function Take( const ANow: UInt64 ): TArray<TExternalChange>;
    /// <summary>Notes that a changed file is not there.  It may be on its way back: a branch switch deletes a file and
    /// writes it again.</summary>
    /// <param name="AFileName">The file's full name.</param>
    /// <param name="AForced">Its reload had to be forced; the first change once the file is back then is too.</param>
    /// <param name="ANow">The time.</param>
    procedure NoteMissing( const AFileName: string; const AForced: Boolean; const ANow: UInt64 );
    /// <summary>Takes the files noted as missing long enough ago; whether each is still missing is the caller's to
    /// check.</summary>
    /// <param name="ANow">The time.</param>
    /// <param name="ASettleMs">How long a file is given to come back.</param>
    /// <returns>The files, in name order.</returns>
    function TakeMissing( const ANow, ASettleMs: UInt64 ): TArray<string>;
    /// <summary>Forgets every waiting file ( the monitor is switched off ).</summary>
    procedure Clear;
    /// <summary>Call at each scan, some seconds apart: ends a compile that was announced and never came.</summary>
    /// <param name="ARunning">A compile runs, or a dialog may be holding one up.</param>
    /// <returns>True when it was given up, at the second scan in a row without one: the waiting files can be taken.
    /// </returns>
    function GiveUpCompile( const ARunning: Boolean ): Boolean;
    /// <summary>A compile was announced, or is running.</summary>
    property Compiling: Boolean read FCompiling write SetCompiling;
  end;

/// <summary>
/// Reads the list of monitored extensions as a user may write it: <c>.pas</c>, <c>pas</c> and <c>*.pas</c> are the same.
/// </summary>
/// <param name="AList">The extensions, separated by semicolons, commas or spaces.</param>
/// <returns>Each in lower case with its dot; a part that no file's extension can equal ( empty, with a wildcard, a path
/// character or a second dot ) is left out.</returns>
function ParseExtensionList( const AList: string ): TArray<string>; overload;

/// <summary>Reads a list of extensions and tells what in it cannot be used.</summary>
/// <param name="AList">The extensions, separated by semicolons, commas or spaces.</param>
/// <param name="AUnusable">The parts that no file's extension can equal, as typed; an empty part is not one.</param>
/// <returns>The others, each in lower case with its dot.</returns>
function ParseExtensionList( const AList: string; out AUnusable: TArray<string> ): TArray<string>; overload;

/// <summary>Gives the watched folders a project uses no more, because its last unit there was taken out of it.</summary>
/// <param name="AWatched">The folders watched for the project.</param>
/// <param name="AUsed">The folders its files are in now, whether or not they can be reached.  The list's own case rule counts.</param>
/// <returns>The folders to stop watching.</returns>
function FoldersNoLongerUsed( const AWatched, AUsed: TStringList ): TArray<string>;

implementation

function FoldersNoLongerUsed( const AWatched, AUsed: TStringList ): TArray<string>;
begin

  Result            := nil;
  for var Folder in AWatched do
    if AUsed.IndexOf( Folder ) < 0 then
      Result        := Result + [ Folder ];

end;

function ParseExtensionList( const AList: string ): TArray<string>;
begin
  var aUnusable     : TArray<string>;
  Result            := ParseExtensionList( AList, aUnusable );
end;

function ParseExtensionList( const AList: string; out AUnusable: TArray<string> ): TArray<string>;
begin
  Result            := nil;
  AUnusable         := nil;
  for var sPart in AList.Split( [ ';', ',', ' ' ] ) do
  begin
    var sExtension  := sPart.Trim.ToLower;
    if sExtension = '' then
      Continue;
    if sExtension.StartsWith( '*' ) then
      sExtension    := sExtension.Substring( 1 );
    if not sExtension.StartsWith( '.' ) then
      sExtension    := '.' + sExtension;
    if ( sExtension <> '.' ) and ( sExtension.IndexOfAny( [ '*', '?', '.', '\', '/', ':', '"', '<', '>', '|' ], 1 ) < 0 ) then
      Result        := Result + [ sExtension ]
    else
      AUnusable     := AUnusable + [ sPart.Trim ];
  end;
end;

function TIdeSavedFile.Judge( const ANow: UInt64; const AExists: Boolean; const AWriteTime: TDateTime ): TSavedFileChange;
begin

  if ANow >= UntilTick then
    Result          := sfcTooOld
  else if AExists and ( AWriteTime = WriteTime ) then
    Result          := sfcOwnSave
  else if AExists then
    Result          := sfcOutside
  else
    Result          := sfcDeleted;

end;

function TExternalChange.Described: string;
begin

  if Certain then
    Result          := FileName + ' changed on disk'
  else
    Result          := FileName + ' may have changed on disk';

end;

constructor TExternalChangeQueue.Create;
begin

  inherited Create;
  FChanges          := TDictionary<string, TExternalChange>.Create( TIStringComparer.Ordinal );
  FMissing          := TDictionary<string, TMissingFile>.Create( TIStringComparer.Ordinal );

end;

destructor TExternalChangeQueue.Destroy;
begin

  FMissing.Free;
  FChanges.Free;
  inherited Destroy;

end;

procedure TExternalChangeQueue.ProjectOpened( const ANow, AGraceMs: UInt64 );
begin

  FGraceUntilTick   := ANow + AGraceMs;

end;

procedure TExternalChangeQueue.Add( const AFileName: string; const AIsProjectFile, AForced, ACertain: Boolean;
  const ANow: UInt64 );
var
  Change, Waiting   : TExternalChange;
  Missing           : TMissingFile;
begin

  Change.FileName   := AFileName;
  Change.Forced     := AForced;
  Change.Certain    := ACertain;
  Change.ReportOnly := AIsProjectFile and ( FCompiling or ( ANow < FGraceUntilTick ) );
  if FChanges.TryGetValue( AFileName, Waiting ) then
  begin
    Change.Forced   := Change.Forced or Waiting.Forced;
    Change.Certain  := Change.Certain or Waiting.Certain;
    Change.ReportOnly := Change.ReportOnly and Waiting.ReportOnly;
  end;
  if FMissing.TryGetValue( AFileName, Missing ) and Missing.Forced then
  begin
    Change.Forced   := True;
    // Once: a later change of the file is judged for itself
    Missing.Forced  := False;
    FMissing.AddOrSetValue( AFileName, Missing );
  end;
  FChanges.AddOrSetValue( AFileName, Change );

end;

function TExternalChangeQueue.DelayMs( const ANow: UInt64; const ADebounceMs: Cardinal ): Cardinal;
begin

  if FCompiling or ( FChanges.Count = 0 ) then
    Exit( 0 );
  Result            := ADebounceMs;
  if ( FGraceUntilTick > ANow ) and ( FGraceUntilTick - ANow > ADebounceMs ) then
    Result          := Cardinal( FGraceUntilTick - ANow );

end;

function TExternalChangeQueue.Take( const ANow: UInt64 ): TArray<TExternalChange>;
begin

  if FCompiling or ( ANow < FGraceUntilTick ) then
    Exit( nil );
  Result            := FChanges.Values.ToArray;
  FChanges.Clear;
  TArray.Sort<TExternalChange>( Result, TComparer<TExternalChange>.Construct(
    function( const ALeft, ARight: TExternalChange ): Integer
    begin
      Result        := CompareText( ALeft.FileName, ARight.FileName );
    end ) );

end;

procedure TExternalChangeQueue.NoteMissing( const AFileName: string; const AForced: Boolean; const ANow: UInt64 );
var
  Missing           : TMissingFile;
begin

  Missing.SeenTick  := ANow;
  Missing.Forced    := AForced;
  FMissing.AddOrSetValue( AFileName, Missing );

end;

function TExternalChangeQueue.TakeMissing( const ANow, ASettleMs: UInt64 ): TArray<string>;
begin

  Result            := nil;
  for var Pair in FMissing do
    if ANow >= Pair.Value.SeenTick + ASettleMs then
      Result        := Result + [ Pair.Key ];
  for var sFile in Result do
    FMissing.Remove( sFile );
  TArray.Sort<string>( Result, TIStringComparer.Ordinal );

end;

procedure TExternalChangeQueue.SetCompiling( const AValue: Boolean );
begin

  FCompiling        := AValue;
  FIdleScans        := 0;

end;

function TExternalChangeQueue.GiveUpCompile( const ARunning: Boolean ): Boolean;
begin

  if FCompiling and not ARunning then
    Inc( FIdleScans )
  else
    FIdleScans      := 0;
  // Not at the first: the compile may be about to start
  Result            := FIdleScans > 1;
  if Result then
    Compiling       := False;

end;

procedure TExternalChangeQueue.Clear;
begin

  FChanges.Clear;
  FMissing.Clear;

end;

end.
