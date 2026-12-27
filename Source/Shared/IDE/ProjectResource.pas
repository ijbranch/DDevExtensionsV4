{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit ProjectResource;

/// <summary>
/// Read/write access to a project's icon and version-info resources. On XE2+ the version data
/// lives in IOTABuildConfiguration options; on earlier versions the data is patched directly in
/// the IDE's TResFile structure via imported coreide bpl symbols.
/// </summary>

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, ToolsAPI, System.TypInfo, IconData;

type
  /// <summary>An icon resource that comes from, and goes back to, a project's main icon.</summary>
  TIconResource = class( TIconData )
  public
    /// <summary>Loads the icon the active configuration and platform of the project is built with.  Without one, or when
    /// it cannot be loaded, this object is left empty.</summary>
    /// <param name="AProject">Project whose MainIcon option names the icon file.</param>
    /// <exception cref="EStreamError">Raised when the icon file cannot be read or is not an icon.</exception>
    procedure LoadFromProjectResource( const AProject: IOTAProject );
    /// <summary>Makes this icon the project's main icon for every configuration and platform: it is set on the base
    /// configuration, and every other level that names one of its own gives it up, since that one would win.</summary>
    /// <param name="AProject">Project whose MainIcon option is updated.</param>
    /// <returns>True when the project was changed; False when it already had this icon everywhere.</returns>
    function SaveToProjectResource( const AProject: IOTAProject ): Boolean;
  end;

type
  /// <summary>Four-component VS_VERSION_INFO file/product version.</summary>
  TVersion = record
    /// <summary>Major.Minor.Release.Build version components.</summary>
    Major, Minor, Release, Build: Word;
  end;

  /// <summary>
  /// Snapshot of a project's version-info block. Valid is False when the project does not include
  /// version information; populate it via GetProjectVersion and persist via SetProjectVersion.
  /// </summary>
  TProjectVersion = record
    /// <summary>True when the data was successfully read from the project.</summary>
    Valid: Boolean;

    //ProductVersion: TVersion;
    /// <summary>File version components.</summary>
    FileVersion: TVersion;
    /// <summary>ProductVersion as a free-form string.</summary>
    ProductVersionStr: string;
    /// <summary>StringFileInfo ProductName field.</summary>
    ProductName: string;
    /// <summary>StringFileInfo CompanyName field.</summary>
    CompanyName: string;
    /// <summary>StringFileInfo FileDescription field.</summary>
    FileDescription: string;
    /// <summary>StringFileInfo LegalCopyright field.</summary>
    LegalCopyright: string;
    /// <summary>StringFileInfo LegalTrademarks field.</summary>
    LegalTrademarks: string;
    /// <summary>StringFileInfo InternalName field.</summary>
    InternalName: string;
    /// <summary>StringFileInfo OriginalFilename field.</summary>
    OriginalFilename: string;
    /// <summary>StringFileInfo Comments field.</summary>
    Comments: string;
  end;

  /// <summary>
  /// One part of a TProjectVersion that SetProjectVersion may write.  The four numbers also rewrite the
  /// configuration's FileVersion key, from that configuration's own numbers.
  /// </summary>
  TProjectVersionField = ( pvfMajor, pvfMinor, pvfRelease, pvfBuild, pvfProductVersion, pvfProductName, pvfCompanyName,
    pvfFileDescription, pvfLegalCopyright, pvfLegalTrademarks, pvfInternalName, pvfOriginalFilename, pvfComments );
  /// <summary>The parts of a TProjectVersion that SetProjectVersion writes; every other part is left as it is.</summary>
  TProjectVersionFields = set of TProjectVersionField;

const
  /// <summary>The four file-version numbers.</summary>
  pvfFileVersionNumbers = [ pvfMajor, pvfMinor, pvfRelease, pvfBuild ];

type
  /// <summary>
  /// What IncrementProjectVersion adds to each configuration's own file version, and which parts it then resets.
  /// </summary>
  TVersionIncrement = record
    /// <summary>True to add MajorBy to the major number.</summary>
    IncMajor: Boolean;
    /// <summary>Amount added to the major number when IncMajor is True.</summary>
    MajorBy: Integer;
    /// <summary>True to reset the minor number to 0 when the major number is incremented.</summary>
    ZeroMinorOnMajor: Boolean;
    /// <summary>True to reset the release number to 0 when the major number is incremented.</summary>
    ZeroReleaseOnMajor: Boolean;
    /// <summary>True to add MinorBy to the minor number.</summary>
    IncMinor: Boolean;
    /// <summary>Amount added to the minor number when IncMinor is True.</summary>
    MinorBy: Integer;
    /// <summary>True to reset the release number to 0 when the minor number is incremented.</summary>
    ZeroReleaseOnMinor: Boolean;
    /// <summary>True to add ReleaseBy to the release number.</summary>
    IncRelease: Boolean;
    /// <summary>Amount added to the release number when IncRelease is True.</summary>
    ReleaseBy: Integer;
    /// <summary>True to add BuildBy to the build number.</summary>
    IncBuild: Boolean;
    /// <summary>Amount added to the build number when IncBuild is True.</summary>
    BuildBy: Integer;
  end;

  /// <summary>What IncrementProjectVersion did with a project.</summary>
  TVersionIncrementResult = (
    /// <summary>At least one configuration has a new number.</summary>
    virChanged,
    /// <summary>No configuration was to be changed: none has version information for the platform, or nothing was to be added.</summary>
    virUnchanged,
    /// <summary>Nothing was written, because a part would pass 65535.</summary>
    virPastLimit );

/// <summary>
/// The configuration Project is built with now: that of the active platform inside the active configuration, or the
/// active configuration itself when it has none for the platform.  ActiveConfiguration alone is platform-neutral, so an
/// option set only for a platform ( as the IDE stores version info ) reads as missing there.
/// </summary>
/// <param name="AProject">The project.</param>
/// <returns>The configuration, whose Value inherits from its parents; nil when the project has no configurations.</returns>
function ActiveBuildConfiguration( const AProject: IOTAProject ): IOTABuildConfiguration;

/// <summary>Reads the version info Project is built with now, for the active configuration and platform.</summary>
/// <param name="Project">Project to read.</param>
/// <returns>The version data; Valid is False when the project has no version information.</returns>
function GetProjectVersion( Project: IOTAProject ): TProjectVersion;
/// <summary>
/// Writes the named parts of Version into every configuration of Project that includes version information, on
/// the active platform or on all of them.  Only those parts are written: a configuration keeps its own value of
/// every other part ( a Release configuration's own description or version is not replaced by the active one's ).
/// </summary>
/// <returns>True when a configuration was changed; False when every one already had the values, or has no version
/// information.</returns>
/// <param name="Project">Project to update.</param>
/// <param name="Version">Data to write; nothing is written unless Valid is True.</param>
/// <param name="UpdateAllPlatforms">True to write every platform, False for the active platform only.</param>
/// <param name="Fields">The parts of Version to write.</param>
function SetProjectVersion( Project: IOTAProject; const Version: TProjectVersion; UpdateAllPlatforms: Boolean;
  Fields: TProjectVersionFields ): Boolean;
/// <summary>
/// Increments the file version of every configuration of Project that includes version information, on the active
/// platform or on all of them, each from its own numbers: a Release configuration's own build number goes up from its
/// own value, not from the active configuration's.  Nothing is written when any configuration's result would pass
/// 65535.
/// </summary>
/// <returns>Whether the project was changed, and if not, why.</returns>
/// <param name="Project">Project to update.</param>
/// <param name="Increment">What to add and what to reset.</param>
/// <param name="UpdateAllPlatforms">True to change every platform, False for the active platform only.</param>
function IncrementProjectVersion( Project: IOTAProject; const Increment: TVersionIncrement;
  UpdateAllPlatforms: Boolean ): TVersionIncrementResult;

implementation

uses
  System.Variants, CommonOptionStrs, System.IOUtils, IDEUtils, IDEHooks, VersionInfoKeys;

function PlatformsOf( AConfig: IOTABuildConfiguration ): TArray<IOTABuildConfiguration>;
begin
  Result            := nil;
  for var PlatformName in AConfig.Platforms do
  begin
    var Platform    := AConfig.PlatformConfiguration[ PlatformName ];
    if Platform <> nil then // nil: a platform the configuration has no settings for
      Result        := Result + [ Platform ];
  end;
end;

function ChildrenOf( AConfig: IOTABuildConfiguration ): TArray<IOTABuildConfiguration>;
begin
  Result            := nil;
  for var I := 0 to AConfig.ChildCount - 1 do
    Result          := Result + [ AConfig.Children[ I ] ];
end;

// Every configuration comes after those it inherits from, so a value is stored where it was set and not copied into each
// configuration below.  All of them hang under Base.
function GetAllConfigurations( const Configurations: IOTAProjectOptionsConfigurations ): TArray<IOTABuildConfiguration>;
begin
  Result            := nil;
  var Base          := Configurations.BaseConfiguration;
  if Base <> nil then
    Result          := TOwnersFirst<IOTABuildConfiguration>.List( Base, PlatformsOf, ChildrenOf );
end;

function ActiveBuildConfiguration( const AProject: IOTAProject ): IOTABuildConfiguration;
var
  intfConfigurations: IOTAProjectOptionsConfigurations;
begin
  Result            := nil;
  if not Supports( AProject.ProjectOptions, IOTAProjectOptionsConfigurations, intfConfigurations ) then
    Exit;
  Result            := intfConfigurations.ActiveConfiguration;
  if Result = nil then
    Exit;
  var intfPlatform  := Result.PlatformConfiguration[ AProject.CurrentPlatform ];
  if intfPlatform <> nil then
    Result          := intfPlatform;
end;

function GetProjectVersion( Project: IOTAProject ): TProjectVersion;
var
  BuildConfig       : IOTABuildConfiguration;
  VerInfoKeys       : TStrings;
begin
  Result            := Default( TProjectVersion );

  BuildConfig       := ActiveBuildConfiguration( Project );
  if ( BuildConfig = nil ) or not BuildConfig.AsBoolean[ sVerInfo_IncludeVerInfo ] then
    Exit;

  Result.Valid      := True;
  Result.FileVersion.Major := BuildConfig.AsInteger[ sVerInfo_MajorVer ];
  Result.FileVersion.Minor := BuildConfig.AsInteger[ sVerInfo_MinorVer ];
  Result.FileVersion.Release := BuildConfig.AsInteger[ sVerInfo_Release ];
  Result.FileVersion.Build := BuildConfig.AsInteger[ sVerInfo_Build ];

  VerInfoKeys       := TStringList.Create;
  try
    SplitVersionInfoKeys( BuildConfig.Value[ sVerInfo_Keys ], VerInfoKeys );
    Result.ProductVersionStr := VerInfoKeys.Values[ 'ProductVersion' ];
    Result.ProductName := VerInfoKeys.Values[ 'ProductName' ];
    Result.CompanyName := VerInfoKeys.Values[ 'CompanyName' ];
    Result.FileDescription := VerInfoKeys.Values[ 'FileDescription' ];
    Result.LegalCopyright := VerInfoKeys.Values[ 'LegalCopyright' ];
    Result.LegalTrademarks := VerInfoKeys.Values[ 'LegalTrademarks' ];
    Result.InternalName := VerInfoKeys.Values[ 'InternalName' ];
    Result.OriginalFilename := VerInfoKeys.Values[ 'OriginalFilename' ];
    Result.Comments := VerInfoKeys.Values[ 'Comments' ];
  finally
    VerInfoKeys.Free;
  end;
end;

function SetProjectVersion( Project: IOTAProject; const Version: TProjectVersion; UpdateAllPlatforms: Boolean;
  Fields: TProjectVersionFields ): Boolean;
var
  Configurations    : IOTAProjectOptionsConfigurations;
  BuildConfig       : IOTABuildConfiguration;
  VerInfoKeys       : TStrings;
  OrgKeys, Keys     : string;
  Modified          : Boolean;

  procedure SetBuildConfigInt( AField: TProjectVersionField; const Option: string; Value: Integer );
  begin
    if ( AField in Fields ) and ( BuildConfig.AsInteger[ Option ] <> Value ) then
    begin
      BuildConfig.AsInteger[ Option ] := Value;
      Modified      := True;
    end;
  end;

  procedure SetKey( AField: TProjectVersionField; const AKey, AValue: string );
  begin
    if AField in Fields then
      SetVersionInfoKey( VerInfoKeys, AKey, AValue );
  end;

begin
  Result            := False;
  if Version.Valid and Supports( Project.ProjectOptions, IOTAProjectOptionsConfigurations, Configurations ) then
  begin
    // Write it to all BuildConfigurations that have VersionInfos
    Modified        := False;
    for BuildConfig in GetAllConfigurations( Configurations ) do
    begin
      if BuildConfig.AsBoolean[ sVerInfo_IncludeVerInfo ]
        {and BuildConfig.PropertyExists(sVerInfo_Keys)} then // XE3: Exists(sVerInfo_Keys)=False but, Value[sVerInfo_Keys] returns value
      begin
        if UpdateAllPlatforms or SameText( BuildConfig.Platform, Configurations.ActivePlatformName ) then
        begin
          // Only the parts asked for: writing every part from the active configuration flattened each other
          // configuration's own version and keys into the active one's.
          SetBuildConfigInt( pvfMajor, sVerInfo_MajorVer, Version.FileVersion.Major );
          SetBuildConfigInt( pvfMinor, sVerInfo_MinorVer, Version.FileVersion.Minor );
          SetBuildConfigInt( pvfRelease, sVerInfo_Release, Version.FileVersion.Release );
          SetBuildConfigInt( pvfBuild, sVerInfo_Build, Version.FileVersion.Build );

          VerInfoKeys := TStringList.Create;
          try
            OrgKeys := BuildConfig.Value[ sVerInfo_Keys ];
            SplitVersionInfoKeys( OrgKeys, VerInfoKeys );

            // SetVersionInfoKey keeps a key whose value is empty; TStrings.Values deleted it.
            // The FileVersion key follows this configuration's own numbers, of which only some may have changed.
            if Fields * pvfFileVersionNumbers <> [] then
              SetVersionInfoKey( VerInfoKeys, 'FileVersion', Format( '%d.%d.%d.%d', [ BuildConfig.AsInteger[ sVerInfo_MajorVer ],
                BuildConfig.AsInteger[ sVerInfo_MinorVer ], BuildConfig.AsInteger[ sVerInfo_Release ],
                BuildConfig.AsInteger[ sVerInfo_Build ] ] ) );
            SetKey( pvfProductVersion, 'ProductVersion', Version.ProductVersionStr );
            SetKey( pvfProductName, 'ProductName', Version.ProductName );
            SetKey( pvfCompanyName, 'CompanyName', Version.CompanyName );
            SetKey( pvfFileDescription, 'FileDescription', Version.FileDescription );
            SetKey( pvfLegalCopyright, 'LegalCopyright', Version.LegalCopyright );
            SetKey( pvfLegalTrademarks, 'LegalTrademarks', Version.LegalTrademarks );
            SetKey( pvfInternalName, 'InternalName', Version.InternalName );
            SetKey( pvfOriginalFilename, 'OriginalFilename', Version.OriginalFilename );
            SetKey( pvfComments, 'Comments', Version.Comments );

            Keys    := JoinVersionInfoKeys( VerInfoKeys );

            if Keys <> OrgKeys then
            begin
              BuildConfig.Value[ sVerInfo_Keys ] := Keys;
              Modified := True;
            end;
          finally
            VerInfoKeys.Free;
          end;
        end;
      end;
    end;
    if Modified then
      Project.MarkModified;
    Result          := Modified;
  end;
end;

function IncrementProjectVersion( Project: IOTAProject; const Increment: TVersionIncrement;
  UpdateAllPlatforms: Boolean ): TVersionIncrementResult;
type
  TNumbers = array[ 0..3 ] of Integer; // major, minor, release, build
const
  NumberOptions     : array[ 0..3 ] of string = ( sVerInfo_MajorVer, sVerInfo_MinorVer, sVerInfo_Release, sVerInfo_Build );
var
  Configurations    : IOTAProjectOptionsConfigurations;
  Targets           : TArray<IOTABuildConfiguration>;
  NewNumbers        : TArray<TNumbers>;
  BuildConfig       : IOTABuildConfiguration;
  VerInfoKeys       : TStrings;
  OrgKeys, Keys     : string;
  I, Part           : Integer;
  Modified          : Boolean;
begin
  Result            := virUnchanged;
  if not Supports( Project.ProjectOptions, IOTAProjectOptionsConfigurations, Configurations ) then
    Exit;

  // Work out every configuration's new numbers before writing any: a child configuration that inherits a number
  // from its parent would otherwise read the parent's already-incremented value and be incremented twice.
  for BuildConfig in GetAllConfigurations( Configurations ) do
    if BuildConfig.AsBoolean[ sVerInfo_IncludeVerInfo ] and
      ( UpdateAllPlatforms or SameText( BuildConfig.Platform, Configurations.ActivePlatformName ) ) then
    begin
      var Numbers   : TNumbers;
      for Part := 0 to 3 do
        Numbers[ Part ] := BuildConfig.AsInteger[ NumberOptions[ Part ] ];
      // Same order and resets as the dialog always used; worked out in Integer so a part past 65535 is caught,
      // not wrapped.
      if Increment.IncBuild then
        Inc( Numbers[ 3 ], Increment.BuildBy );
      if Increment.IncRelease then
        Inc( Numbers[ 2 ], Increment.ReleaseBy );
      if Increment.IncMinor then
      begin
        Inc( Numbers[ 1 ], Increment.MinorBy );
        if Increment.ZeroReleaseOnMinor then
          Numbers[ 2 ] := 0;
      end;
      if Increment.IncMajor then
      begin
        Inc( Numbers[ 0 ], Increment.MajorBy );
        if Increment.ZeroMinorOnMajor then
          Numbers[ 1 ] := 0;
        if Increment.ZeroReleaseOnMajor then
          Numbers[ 2 ] := 0;
      end;
      for Part := 0 to 3 do
        if ( Numbers[ Part ] < 0 ) or ( Numbers[ Part ] > High( Word ) ) then
          Exit( virPastLimit );
      Targets       := Targets + [ BuildConfig ];
      NewNumbers    := NewNumbers + [ Numbers ];
    end;

  Modified          := False;
  for I := 0 to High( Targets ) do
  begin
    BuildConfig     := Targets[ I ];
    for Part := 0 to 3 do
      if BuildConfig.AsInteger[ NumberOptions[ Part ] ] <> NewNumbers[ I ][ Part ] then
      begin
        BuildConfig.AsInteger[ NumberOptions[ Part ] ] := NewNumbers[ I ][ Part ];
        Modified    := True;
      end;

    VerInfoKeys     := TStringList.Create;
    try
      OrgKeys       := BuildConfig.Value[ sVerInfo_Keys ];
      SplitVersionInfoKeys( OrgKeys, VerInfoKeys );
      SetVersionInfoKey( VerInfoKeys, 'FileVersion', Format( '%d.%d.%d.%d', [ NewNumbers[ I ][ 0 ], NewNumbers[ I ][ 1 ],
        NewNumbers[ I ][ 2 ], NewNumbers[ I ][ 3 ] ] ) );
      Keys          := JoinVersionInfoKeys( VerInfoKeys );
      if Keys <> OrgKeys then
      begin
        BuildConfig.Value[ sVerInfo_Keys ] := Keys;
        Modified    := True;
      end;
    finally
      VerInfoKeys.Free;
    end;
  end;
  if Modified then
  begin
    Project.MarkModified;
    Result          := virChanged;
  end;
end;

function ExpandRootMacro( const InString: string; const AdditionalVars: TObject = nil ): string;
  external coreide_bpl name '@Uiutils@ExpandRootMacro$qqrx20System@UnicodeString' + _xp_ + '22Codemgr@TNameValueHash'{$IFDEF WIN64} delayed{$ENDIF};

{ TIconResource }

procedure TIconResource.LoadFromProjectResource( const AProject: IOTAProject );
begin
  Clear;
  var intfConfiguration := ActiveBuildConfiguration( AProject );
  if intfConfiguration = nil then
    Exit;
  var IconFileName  := intfConfiguration.Value[ sIcon_MainIcon ];
  if IconFileName = '' then
    Exit;
{$IFDEF CPUX64}
  // The 64-bit coreide does not export ExpandRootMacro: the delayed import fails when it is called
  // ( Set Versioninfo then failed on selecting any project with an icon ).  Expand with our own macros.
  IconFileName      := ExpandDirMacros( IconFileName, AProject );
{$ELSE}
  IconFileName      := ExpandRootMacro( IconFileName );
{$ENDIF CPUX64}
  // Resolve a relative path against the project folder without changing the process-wide
  // current directory, which every other IDE thread shares.
  if not TPath.IsPathRooted( IconFileName ) then
    IconFileName    := ExpandFileName( IncludeTrailingPathDelimiter( ExtractFilePath( AProject.FileName ) ) + IconFileName );
  LoadFromIconFile( IconFileName );
end;

function TIconResource.SaveToProjectResource( const AProject: IOTAProject ): Boolean;
var
  Configurations    : IOTAProjectOptionsConfigurations;
begin
  Result            := False;
  if not Supports( AProject.ProjectOptions, IOTAProjectOptionsConfigurations, Configurations ) or
    ( Configurations.BaseConfiguration = nil ) then
    Exit;
  var BaseConfig    := Configurations.BaseConfiguration;
  var IconFileName  := '';
  if FileName <> '' then
    IconFileName    := ProjectIconPath( AProject.FileName, FileName, ( BorlandIDEServices as IOTAServices ).GetRootDirectory );

  // Removed, not set to '': an empty value at a lower level still hides the base configuration's icon.
  for var Config in GetAllConfigurations( Configurations ) do
    if ( ( Config.Key <> BaseConfig.Key ) or ( Config.Platform <> BaseConfig.Platform ) ) and
      Config.PropertyExists( sIcon_MainIcon ) then
    begin
      Config.Remove( sIcon_MainIcon );
      Result        := True;
    end;
  if BaseConfig.Value[ sIcon_MainIcon ] <> IconFileName then
  begin
    BaseConfig.Value[ sIcon_MainIcon ] := IconFileName;
    Result          := True;
  end;
  if Result then
    AProject.MarkModified;
end;

end.
