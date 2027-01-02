{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Reads and writes the IDE's user-defined macro overrides, and optionally the
/// Windows user environment, for the IDE Path Compactor.
/// </summary>
/// <remarks>
/// RAD Studio keeps <b>two independent</b> user-variable lists —
/// <c>Environment Variables</c> is read by the 32-bit IDE (<c>bin\bds.exe</c>)
/// and <c>Environment Variables x64</c> by the 64-bit IDE
/// (<c>bin64\bds.exe</c>) — while the <c>Library\&lt;Platform&gt;</c> path keys
/// they resolve are <b>not</b> split and are shared by both. A variable written
/// to only one list therefore resolves in one IDE and silently breaks the other.
/// Everything in this unit writes both lists for that reason.
///
/// <c>BorlandIDEServices.GetBaseRegistryKey</c> returns the same value in both
/// IDEs, so <c>BaseRegistryKey + '\Environment Variables'</c> names the 32-bit
/// list even when running inside the 64-bit IDE — see
/// <see cref="EnvironmentVariablesKey"/>.
/// </remarks>
unit PathCompactorEnvVars;

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes;

type
  /// <summary>Raised when a variable cannot be written or deleted, holds a different value, or reads back differently.</summary>
  EPathVariableError = class( Exception );

  /// <summary>A place a variable is defined: either IDE list, or the Windows user environment.</summary>
  TVariableLocation = ( vlIde32, vlIde64, vlUserEnvironment );
  /// <summary>A set of variable locations.</summary>
  TVariableLocations = set of TVariableLocation;

  /// <summary>How a variable this tool created compares with its record.</summary>
  TCreatedVariableState = (
    /// <summary>It is in none of the recorded places.</summary>
    cvsAbsent,
    /// <summary>One of them holds something else now, so it is no longer this tool's to delete.</summary>
    cvsChanged,
    /// <summary>Every recorded place that still has it holds the value written.</summary>
    cvsUnchanged );

  /// <summary>The four lists an analysis is given, read from the IDE's settings and environment as they are now.</summary>
  TIdeVariables = class
  private
    /// <summary>Backing field for Macros.</summary>
    FMacros: TStringList;
    /// <summary>Backing field for Reserved.</summary>
    FReserved: TStringList;
    /// <summary>Backing field for Defined.</summary>
    FDefined: TStringList;
    /// <summary>Backing field for Divergent.</summary>
    FDivergent: TStringList;
    /// <summary>Backing field for Reusable.</summary>
    FReusable: TStringList;
  public
    /// <summary>Reads the lists.</summary>
    /// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
    /// <param name="APlatformName">The platform <c>$(Platform)</c> stands for; empty leaves it to the build.</param>
    constructor Create( const ABaseRegistryKey: string; const APlatformName: string = '' );
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Name=Value pairs; see <see cref="BuildMacroTable"/>.</summary>
    property Macros: TStringList read FMacros;
    /// <summary>Names that are taken, with or without a value here; see <see cref="BuildReservedNames"/>.</summary>
    property Reserved: TStringList read FReserved;
    /// <summary>Names that are defined now; see <see cref="BuildDefinedNames"/>.</summary>
    property Defined: TStringList read FDefined;
    /// <summary>Names the two IDEs resolve differently; see <see cref="BuildDivergentNames"/>.</summary>
    property Divergent: TStringList read FDivergent;
    /// <summary>Names that may be reused; see <see cref="BuildReusableNames"/>.</summary>
    property Reusable: TStringList read FReusable;
  end;

/// <summary>Registry sub-key holding the IDE macro overrides for THIS IDE's bitness.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <returns>The 64-bit IDE's key in a Win64 build, otherwise the 32-bit IDE's key.</returns>
function EnvironmentVariablesKey( const ABaseRegistryKey: string ): string;

/// <summary>The IDE profile a base registry key belongs to: <c>bds.exe -rTest</c> keeps everything under
/// <c>Software\Embarcadero\Test</c> in place of <c>Software\Embarcadero\BDS</c>.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <returns>Empty for the normal profile; else its name, with every character that a file name or a registry key cannot
/// hold written as <c>%</c> and its code.  A key of another form is a profile of its own.</returns>
function IdeProfileName( const ABaseRegistryKey: string ): string;

/// <summary>Registry sub-key holding the 32-bit IDE's macro overrides.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <returns>ABaseRegistryKey\Environment Variables.</returns>
function EnvironmentVariablesKey32( const ABaseRegistryKey: string ): string;

/// <summary>Registry sub-key holding the 64-bit IDE's macro overrides.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <returns>ABaseRegistryKey\Environment Variables x64.</returns>
function EnvironmentVariablesKey64( const ABaseRegistryKey: string ): string;

/// <summary>
/// Reads one IDE macro-override list into AList as <c>Name=Value</c> pairs.  A value that is not text is left out:
/// the IDE writes none, and <see cref="BuildReservedNames"/> still lists its name.
/// </summary>
/// <param name="AKey">The registry key under HKEY_CURRENT_USER.</param>
/// <param name="AList">Receives the pairs; cleared first, and left empty when the key does not exist.</param>
procedure ReadIdeVariables( const AKey: string; AList: TStrings );

/// <summary>
/// Writes AName=AValue to <b>both</b> IDE macro-override lists, and — only when
/// AWriteUserEnvironment is True — to <c>HKCU\Environment</c> as well. Every write is
/// verified by reading it back. A location that already holds a DIFFERENT value is never
/// overwritten; one already holding this value is left alone.
/// </summary>
/// <returns>The locations this call created, i.e. those to delete to undo it.</returns>
/// <exception cref="EPathVariableError">
/// A location holds a different value, a key could not be opened, or a value did not read
/// back as written. Locations created by this call before the failure are removed again.
/// </exception>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <param name="AName">Variable name, without the surrounding <c>$(</c> and <c>)</c>.</param>
/// <param name="AValue">Literal absolute path to store.</param>
/// <param name="AWriteUserEnvironment">
/// When True, also define the variable in the Windows user environment. Off by
/// default in the dialog.  A command-line MSBuild gets the IDE's lists without it: RAD Studio's targets import the
/// <c>EnvOptions.proj</c> and <c>environment.proj</c> the IDE writes from them.  Only other programs need it.
/// </param>
function WriteVariable( const ABaseRegistryKey, AName, AValue: string;
  AWriteUserEnvironment: Boolean ): TVariableLocations;

/// <summary>Removes AName from the given locations only, and only where it still holds the value written.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <param name="AName">Variable name.</param>
/// <param name="AValue">The value it must still hold, case ignored.</param>
/// <param name="ALocations">
/// Where to remove it from. Pass only locations this tool wrote: a same-named
/// Windows variable the user owns is never touched otherwise.  One that no longer has it is passed over.
/// </param>
/// <exception cref="EPathVariableError">
/// A location holds another value ( found before anything is deleted ), or one could not be deleted.
/// </exception>
procedure DeleteVariable( const ABaseRegistryKey, AName, AValue: string; ALocations: TVariableLocations );

/// <summary>Compares a variable this tool created with what was recorded about it.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <param name="AName">Variable name.</param>
/// <param name="ARecordedValue">
/// The value written; empty when an older build recorded none, and then the places must only agree with each other.
/// </param>
/// <param name="ALocations">The places it was written to.</param>
/// <param name="AValue">Receives the value it holds; only meaningful for <c>cvsUnchanged</c>.</param>
/// <returns>Whether it is gone, changed or as written.</returns>
function CreatedVariableState( const ABaseRegistryKey, AName, ARecordedValue: string; ALocations: TVariableLocations;
  out AValue: string ): TCreatedVariableState;

/// <summary>
/// Fills AList with the macro names that do not resolve the same in both IDE bitnesses: those
/// only one list defines, those both define with different values, and the process variables
/// WOW64 sets per bitness, and every variable whose value uses one of these.  An entry using
/// one is reported as divergent and left exactly as it is.
/// </summary>
/// <param name="AList">Receives the names; cleared first.</param>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
procedure BuildDivergentNames( AList: TStrings; const ABaseRegistryKey: string );

/// <summary>
/// Builds the names of macros that may safely be REUSED for a library-path prefix: those
/// that resolve to the same value in both IDE bitnesses and in every future session.
/// </summary>
/// <remarks>
/// A name defined in either IDE list qualifies only when both lists define it with the
/// same value. Otherwise it qualifies when it is an IDE built-in, a persisted Windows
/// variable (<c>HKCU\Environment</c>, the machine environment) whose stored value is the
/// one this process has (one changed since the IDE started is not) or a stable system
/// variable such as <c>USERPROFILE</c>. A variable present only in this process's
/// environment (set by whatever launched the IDE) never qualifies, and neither does
/// <c>ProgramFiles</c>, which differs between the 32-bit and 64-bit IDE.
/// </remarks>
/// <param name="AList">Receives the names; cleared first.</param>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
procedure BuildReusableNames( AList: TStrings; const ABaseRegistryKey: string );

/// <summary>Takes out of a list of dependable Windows variables each one built on another stored variable that is not
/// dependable itself: it will change with that one.</summary>
/// <param name="AStored">Every stored variable, as Name=Value with the value as stored.</param>
/// <param name="ADependable">The names judged so far; those that fail are removed.</param>
procedure RemoveDependentNames( AStored, ADependable: TStrings );

/// <summary>
/// Builds the macro table for <c>PathCompactorCore</c>, in the documented
/// precedence order: this IDE's user overrides, then the IDE built-ins, then
/// the process environment, then <c>PLATFORM</c> for the key being read.
/// </summary>
/// <remarks>
/// The user, common, projects and catalogue folders are the IDE's own values ( <c>IdeFolders</c> ); one it has no
/// value for is left out, so an entry using it is left alone.  <c>PLATFORM</c>, <c>CONFIG</c> and <c>LANGDIR</c>
/// never come from a variable: only a build gives them a value, and some OEM images set <c>PLATFORM</c>.
/// A variable of the process environment that Windows does not store, or stores with another value than this process
/// has, is left out too: it means something else, or nothing, once the IDE is started again.
/// </remarks>
/// <param name="AList">Receives <c>Name=Value</c> pairs; cleared first.</param>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <param name="APlatformName">
/// The platform of the registry key being examined — deliberately NOT the
/// active project's platform, which is what makes <c>IDEUtils.ExpandDirMacros</c>
/// unusable here.  Empty leaves <c>$(Platform)</c> unresolved.
/// </param>
procedure BuildMacroTable( AList: TStrings; const ABaseRegistryKey, APlatformName: string );

/// <summary>
/// Builds the list of names that have a value now, as far as can be told without a build: the IDE built-ins, every variable
/// of either IDE list, every process environment variable and every persisted Windows variable.  Unlike
/// <see cref="BuildReservedNames"/> it leaves out what only <c>environment.proj</c> or <c>EnvOptions.proj</c> names: the IDE
/// writes those files now and then, so they still hold a variable that has been removed since.
/// </summary>
/// <param name="AList">Receives the names; cleared first.</param>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
procedure BuildDefinedNames( AList: TStrings; const ABaseRegistryKey: string );

/// <summary>
/// Builds the list of names that must never be used for a new variable: the IDE
/// built-ins, every property the IDE publishes to MSBuild in <c>environment.proj</c>
/// and <c>EnvOptions.proj</c>, every variable of either IDE list, every process
/// environment variable, and every persisted Windows variable (including ones added
/// after the IDE started).  These also exist where the macro table has no value for
/// them, so an entry using one is not dead.  When one of the two files is there but
/// cannot be read, the list also holds <c>cAnyMacroName</c>.
/// </summary>
/// <param name="AList">Receives the names; cleared first.</param>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <remarks>
/// <c>IDEUtils.ExpandDirMacros</c> consults the process environment before its
/// built-ins ( only PLATFORM and CONFIG come from the project first ), so
/// shadowing one of its names would break path resolution well beyond this
/// feature.
/// </remarks>
procedure BuildReservedNames( AList: TStrings; const ABaseRegistryKey: string );

/// <summary>Returns the IDE installation root — the value of <c>$(BDS)</c>.</summary>
/// <returns>The parent folder of the IDE's bin folder.</returns>
function BdsRootDir: string;

/// <summary>
/// Broadcasts WM_SETTINGCHANGE so Explorer and newly launched processes pick up
/// user-environment changes. The running IDE will not see it — its environment
/// block was captured at launch — which is one reason Apply requires a restart.
/// </summary>
procedure BroadcastEnvironmentChange;

implementation

uses
  System.Win.Registry, System.StrUtils, System.IOUtils, System.RegularExpressions, PathCompactorCore, IdeFolders;

const
  /// <summary>The IDE's built-in macros that follow from where it is installed.</summary>
  InstallationNames : array[ 0..4 ] of string = ( 'BDS', 'BCB', 'DELPHI', 'BDSINCLUDE', 'BDSLIB' );
  /// <summary>The IDE's built-in macros for folders the user can move: only the IDE knows their values.</summary>
  IdeFolderNames    : array[ 0..4 ] of string = ( 'BDSCOMMONDIR', 'BDSUSERDIR', 'BDSCATALOGREPOSITORY',
    'BDSCATALOGREPOSITORYALLUSERS', 'BDSPROJECTSDIR' );
  /// <summary>Names only a build gives a value from RAD Studio's own MSBuild files, so an entry with one is not dead.</summary>
  BuildPropertyNames: array[ 0..2 ] of string = ( 'ProductVersion', 'BDSPLATFORMSDKSDIR', 'BDSAPPDATABASEDIR' );
  /// <summary>
  /// Process variables Windows sets differently for a 32-bit and a 64-bit process ( WOW64 ), so a
  /// path using one points elsewhere in the other IDE; and the IDE's own BDSBIN, its <c>bin</c> or <c>bin64</c> folder.
  /// </summary>
  BitnessDependentNames: array[ 0..4 ] of string = ( 'ProgramFiles', 'CommonProgramFiles',
    'PROCESSOR_ARCHITECTURE', 'PROCESSOR_ARCHITEW6432', 'BDSBIN' );
  /// <summary>System variables Windows sets for every process, with the same value whatever the bitness.
  /// <c>ProgramFiles(x86)</c> is not here: the macro scanner cannot read a name with brackets.</summary>
  StableSystemNames : array[ 0..13 ] of string = ( 'USERPROFILE', 'PUBLIC', 'APPDATA', 'LOCALAPPDATA', 'ProgramData',
    'ALLUSERSPROFILE', 'SystemRoot', 'SystemDrive', 'windir', 'ProgramW6432', 'CommonProgramW6432',
    'HOMEDRIVE', 'HOMEPATH', 'USERNAME' );
  /// <summary>The machine-wide environment key under HKEY_LOCAL_MACHINE.</summary>
  MachineEnvironmentKey = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment';

{ TIdeVariables }

constructor TIdeVariables.Create( const ABaseRegistryKey, APlatformName: string );
begin
  inherited Create;
  FMacros           := TStringList.Create;
  FReserved         := TStringList.Create;
  FDefined          := TStringList.Create;
  FDivergent        := TStringList.Create;
  FReusable         := TStringList.Create;
  BuildMacroTable( FMacros, ABaseRegistryKey, APlatformName );
  BuildReservedNames( FReserved, ABaseRegistryKey );
  BuildDefinedNames( FDefined, ABaseRegistryKey );
  BuildDivergentNames( FDivergent, ABaseRegistryKey );
  BuildReusableNames( FReusable, ABaseRegistryKey );
end;

destructor TIdeVariables.Destroy;
begin
  FReusable.Free;
  FDivergent.Free;
  FDefined.Free;
  FReserved.Free;
  FMacros.Free;
  inherited Destroy;
end;

function BdsRootDir: string;
begin
  Result            := ExtractFileDir( ExtractFileDir( ParamStr( 0 ) ) );
end;

procedure BuildMacroTable( AList: TStrings; const ABaseRegistryKey, APlatformName: string );
var
  Overrides         : TStringList;
  EnvBlock, Entry   : PChar;
  I                 : Integer;
  Root, Folder      : string;
begin
  AList.Clear;
  AList.NameValueSeparator := '=';

  // 1. This IDE's user overrides. Which key that is depends on the IDE's
  //    bitness — see PathCompactorEnvVars.EnvironmentVariablesKey.
  Overrides         := TStringList.Create;
  try
    ReadIdeVariables( EnvironmentVariablesKey( ABaseRegistryKey ), Overrides );
    for I := 0 to Overrides.Count - 1 do
      if ( Overrides.Names[ I ] <> '' ) and not IsBuildTimeMacro( Overrides.Names[ I ] ) then
        AList.Add( Overrides[ I ] );
  finally
    Overrides.Free;
  end;

  // 2. IDE built-ins. Added after the overrides so a user redefinition wins,
  //    which is how the IDE itself resolves them.
  Root              := BdsRootDir;
  AList.Add( 'BDS=' + Root );
  AList.Add( 'BCB=' + Root );
  AList.Add( 'DELPHI=' + Root );
  AList.Add( 'BDSINCLUDE=' + Root + '\include' );
  AList.Add( 'BDSLIB=' + Root + '\lib' );
  for var Name in IdeFolderNames do
    if TryGetIdeFolder( EnvironmentProjectFile( ABaseRegistryKey ), Name, Folder ) then
      AList.Add( Name + '=' + Folder );

  // 3. The process environment, but for what the next session has no value, or another one, for.  Those the bitness
  //    decides keep theirs: BuildDivergentNames has them.
  var Dependable    := TStringList.Create;
  EnvBlock          := nil;
  try
    BuildReusableNames( Dependable, ABaseRegistryKey );
    Dependable.AddStrings( BitnessDependentNames );
    Dependable.CaseSensitive := False;
    Dependable.Sorted := True;
    EnvBlock        := GetEnvironmentStrings;
    if EnvBlock <> nil then
    begin
      Entry         := EnvBlock;
      while Entry^ <> #0 do
      begin
        // Skip the "=C:=..." drive-current-directory pseudo-variables, and what only a build decides.
        var Pair    := string( Entry );
        var Name    := Pair.Substring( 0, Pair.IndexOf( '=' ) );
        if ( Entry^ <> '=' ) and not IsBuildTimeMacro( Name ) and ( Dependable.IndexOf( Name ) >= 0 ) then
          AList.Add( Pair );
        Inc( Entry, StrLen( Entry ) + 1 );
      end;
    end;
  finally
    if EnvBlock <> nil then
      FreeEnvironmentStrings( EnvBlock );
    Dependable.Free;
  end;

  // 4. PLATFORM is the platform of the key being read, never the active
  //    project's.
  if APlatformName <> '' then
    AList.Add( 'PLATFORM=' + APlatformName );
end;

/// <summary>Adds the value names of a registry key to AList.</summary>
/// <param name="ARoot">HKEY_CURRENT_USER or HKEY_LOCAL_MACHINE.</param>
/// <param name="AKey">The key path.</param>
/// <param name="AList">Receives the names.</param>
procedure AddValueNames( ARoot: HKEY; const AKey: string; AList: TStrings );
begin
  var Reg           := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := ARoot;
    if Reg.OpenKeyReadOnly( AKey ) then
    begin
      var Names     := TStringList.Create;
      try
        Reg.GetValueNames( Names );
        AList.AddStrings( Names );
      finally
        Names.Free;
      end;
    end;
  finally
    Reg.Free;
  end;
end;

/// <summary>Replaces every <c>%NAME%</c> by this process's value, as Windows does for a stored variable.</summary>
/// <param name="AValue">The text.</param>
/// <returns>The text with the values in it.</returns>
/// <exception cref="System.SysUtils.EOSError">Windows could not expand it.</exception>
function ExpandVariables( const AValue: string ): string;
begin
  var Needed        := ExpandEnvironmentStrings( PChar( AValue ), nil, 0 );
  if Needed = 0 then
    RaiseLastOSError;
  SetLength( Result, Needed );
  Needed            := ExpandEnvironmentStrings( PChar( AValue ), PChar( Result ), Needed );
  if Needed = 0 then
    RaiseLastOSError;
  SetLength( Result, Needed - 1 ); // the count includes the closing #0
end;

/// <summary>
/// Adds the names of the persisted variables under a key that mean the same in both IDEs and in the next session:
/// the stored value, expanded, is the one this process has. A value built from <c>%ProgramFiles%</c>,
/// <c>%CommonProgramFiles%</c>, <c>%ProgramW6432%</c> or a <c>%PROCESSOR_*%</c> variable expands differently by bitness,
/// so it is left out.
/// </summary>
/// <param name="ARoot">HKEY_CURRENT_USER or HKEY_LOCAL_MACHINE.</param>
/// <param name="AKey">The environment key.</param>
/// <param name="AOverridden">Names to pass over: the user's variables, which replace the machine's; nil for none.</param>
/// <param name="AStored">Receives every variable read, as Name=Value with the value as stored.</param>
/// <param name="AList">Receives the dependable names.</param>
procedure AddDependableNames( ARoot: HKEY; const AKey: string; AOverridden, AStored, AList: TStrings );
begin
  var Reg           := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := ARoot;
    if not Reg.OpenKeyReadOnly( AKey ) then
      Exit;
    var Names       := TStringList.Create;
    try
      Reg.GetValueNames( Names );
      for var Name in Names do
      begin
        if ( AOverridden <> nil ) and ( AOverridden.IndexOf( Name ) >= 0 ) then
          Continue;
        var DataType := Reg.GetDataType( Name );
        if DataType not in [ rdString, rdExpandString ] then
          Continue;
        // ReadString returns REG_EXPAND_SZ data unexpanded, which is what is tested here.
        var Value   := Reg.ReadString( Name );
        AStored.Add( Name + '=' + Value );
        if TRegEx.IsMatch( Value, '%(ProgramFiles(\(x86\))?|CommonProgramFiles[^%]*|ProgramW6432|PROCESSOR_[^%]*)%',
          [ roIgnoreCase ] ) then
          Continue;
        if DataType = rdExpandString then
          Value     := ExpandVariables( Value );
        if SameText( Value, GetEnvironmentVariable( Name ) ) then
          AList.Add( Name );
      end;
    finally
      Names.Free;
    end;
  finally
    Reg.Free;
  end;
end;

procedure RemoveDependentNames( AStored, ADependable: TStrings );

  function RestsOnAnother( const AName: string ): Boolean;
  begin
    Result          := False;
    for var Match in TRegEx.Matches( AStored.Values[ AName ], '%([^%]+)%' ) do
    begin
      var Used      := Match.Groups[ 1 ].Value;
      if not SameText( Used, AName ) and ( AStored.IndexOfName( Used ) >= 0 ) and ( ADependable.IndexOf( Used ) < 0 ) then
        Exit( True );
    end;
  end;

begin
  // Each removal can make another one fail, whatever order they are in
  repeat
    var Before      := ADependable.Count;
    for var I := ADependable.Count - 1 downto 0 do
      if RestsOnAnother( ADependable[ I ] ) then
        ADependable.Delete( I );
    if ADependable.Count = Before then
      Break;
  until False;
end;

procedure BuildReusableNames( AList: TStrings; const ABaseRegistryKey: string );
begin
  AList.Clear;
  var List32        := TStringList.Create;
  var List64        := TStringList.Create;
  var Persisted     := TStringList.Create;
  var UserNames     := TStringList.Create;
  var Stored        := TStringList.Create;
  var Names         := TStringList.Create;
  try
    List32.CaseSensitive := False;
    List64.CaseSensitive := False;
    Persisted.CaseSensitive := False;
    Names.CaseSensitive := False;
    Names.Sorted    := True;
    Names.Duplicates := dupIgnore;

    ReadIdeVariables( EnvironmentVariablesKey32( ABaseRegistryKey ), List32 );
    ReadIdeVariables( EnvironmentVariablesKey64( ABaseRegistryKey ), List64 );
    UserNames.CaseSensitive := False;
    AddValueNames( HKEY_CURRENT_USER, 'Environment', UserNames );
    AddDependableNames( HKEY_CURRENT_USER, 'Environment', nil, Stored, Persisted );
    AddDependableNames( HKEY_LOCAL_MACHINE, MachineEnvironmentKey, UserNames, Stored, Persisted );
    RemoveDependentNames( Stored, Persisted );

    for var Name in InstallationNames do
      Names.Add( Name );
    for var Name in IdeFolderNames do
      Names.Add( Name );
    for var Name in StableSystemNames do
      Names.Add( Name );
    for var I := 0 to List32.Count - 1 do
      Names.Add( List32.Names[ I ] );
    for var I := 0 to List64.Count - 1 do
      Names.Add( List64.Names[ I ] );
    Names.AddStrings( Persisted );

    for var I := 0 to Names.Count - 1 do
    begin
      var Name      := Names[ I ];
      if ( Name = '' ) then
        Continue;
      var Index32   := List32.IndexOfName( Name );
      var Index64   := List64.IndexOfName( Name );
      if ( Index32 >= 0 ) or ( Index64 >= 0 ) then
      begin
        // An IDE override decides the value: it must be the same in both IDEs.
        if ( Index32 >= 0 ) and ( Index64 >= 0 ) and
          SameText( List32.ValueFromIndex[ Index32 ], List64.ValueFromIndex[ Index64 ] ) then
          AList.Add( Name );
      end
      else
        AList.Add( Name ); // a built-in, a persisted Windows variable or a stable system one
    end;
  finally
    Names.Free;
    Stored.Free;
    UserNames.Free;
    Persisted.Free;
    List64.Free;
    List32.Free;
  end;
end;

/// <summary>Adds the name of every property a file of the IDE defines for MSBuild.  A file that is not there defines none.
/// For one that cannot be read, or is only half written, <c>cAnyMacroName</c> is added: what it defines is not known.</summary>
/// <param name="AFileName">The project file.</param>
/// <param name="AList">Receives the names.</param>
procedure AddProjectPropertyNames( const AFileName: string; AList: TStrings );
begin
  if GetFileAttributes( PChar( AFileName ) ) = INVALID_FILE_ATTRIBUTES then
  begin
    var Error       := GetLastError;
    if ( Error <> ERROR_FILE_NOT_FOUND ) and ( Error <> ERROR_PATH_NOT_FOUND ) then
      AList.Add( cAnyMacroName );
    Exit;
  end;

  var Text          := '';
  try
    Text            := TFile.ReadAllText( AFileName, TEncoding.UTF8 );
  except
    // The IDE writes this file, and may be writing it now: Text stays empty, which is no whole project
    on EInOutError do
      Text          := '';
    on EStreamError do
      Text          := '';
    on EEncodingError do
      Text          := '';
  end;
  if not Text.TrimRight.EndsWith( '</Project>', True ) then
  begin
    AList.Add( cAnyMacroName );
    Exit;
  end;
  // As text, as IdeFolders reads it: the XML document classes need COM.  A group without content ends in />
  for var Group in TRegEx.Matches( Text, '<PropertyGroup(?:\s[^>]*)?(?<!/)>(.*?)</PropertyGroup\s*>', [ roIgnoreCase, roSingleLine ] ) do
    for var Element in TRegEx.Matches( Group.Groups[ 1 ].Value, '<([A-Za-z_][\w.-]*)[\s/>]' ) do
      AList.Add( Element.Groups[ 1 ].Value );
end;

procedure BuildDefinedNames( AList: TStrings; const ABaseRegistryKey: string );
var
  EnvBlock, Entry   : PChar;
  Name              : string;
  SepPos            : Integer;
begin
  AList.Clear;

  // Persisted Windows variables, including any added since this IDE started: its own
  // environment block was captured at launch and does not show them.
  AddValueNames( HKEY_CURRENT_USER, 'Environment', AList );
  AddValueNames( HKEY_LOCAL_MACHINE, MachineEnvironmentKey, AList );

  // Either IDE's variables, so that one without a usable value is still known to exist.
  AddValueNames( HKEY_CURRENT_USER, EnvironmentVariablesKey32( ABaseRegistryKey ), AList );
  AddValueNames( HKEY_CURRENT_USER, EnvironmentVariablesKey64( ABaseRegistryKey ), AList );

  for Name in InstallationNames do
    AList.Add( Name );
  for Name in IdeFolderNames do
    AList.Add( Name );
  for Name in BuildPropertyNames do
    AList.Add( Name );
  AList.Add( 'PLATFORM' );
  AList.Add( 'CONFIG' );
  AList.Add( 'LANGDIR' );

  EnvBlock          := GetEnvironmentStrings;
  if EnvBlock <> nil then
    try
      Entry         := EnvBlock;
      while Entry^ <> #0 do
      begin
        if Entry^ <> '=' then
        begin
          Name      := string( Entry );
          SepPos    := Pos( '=', Name );
          if SepPos > 1 then
            AList.Add( Copy( Name, 1, SepPos - 1 ) );
        end;
        Inc( Entry, StrLen( Entry ) + 1 );
      end;
    finally
      FreeEnvironmentStrings( EnvBlock );
    end;
end;

procedure BuildReservedNames( AList: TStrings; const ABaseRegistryKey: string );
begin
  BuildDefinedNames( AList, ABaseRegistryKey );
  var EnvironmentFile := EnvironmentProjectFile( ABaseRegistryKey );
  AddProjectPropertyNames( EnvironmentFile, AList );
  AddProjectPropertyNames( TPath.Combine( ExtractFileDir( EnvironmentFile ), 'EnvOptions.proj' ), AList );
end;

function EnvironmentVariablesKey32( const ABaseRegistryKey: string ): string;
begin
  Result            := ABaseRegistryKey + '\Environment Variables';
end;

function IdeProfileName( const ABaseRegistryKey: string ): string;
const
  cVendorKey        = 'Software\Embarcadero\';
  cNormal           = 'BDS';
begin
  var sProfile      := ABaseRegistryKey.Trim( [ '\' ] );
  if sProfile.StartsWith( cVendorKey, True ) then
  begin
    sProfile        := sProfile.Substring( Length( cVendorKey ) );
    var iVersion    := sProfile.LastIndexOf( '\' );
    if iVersion > 0 then
      sProfile      := sProfile.Substring( 0, iVersion );
  end;
  Result            := '';
  if SameText( sProfile, cNormal ) then
    Exit;
  for var cChar in sProfile do
    if ( cChar < ' ' ) or CharInSet( cChar, [ '%', '\', '/', ':', '*', '?', '"', '<', '>', '|' ] ) then
      Result        := Result + '%' + IntToHex( Ord( cChar ), 2 )
    else
      Result        := Result + cChar;
end;

function EnvironmentVariablesKey64( const ABaseRegistryKey: string ): string;
begin
  Result            := ABaseRegistryKey + '\Environment Variables x64';
end;

function EnvironmentVariablesKey( const ABaseRegistryKey: string ): string;
begin
{$IFDEF CPUX64}
  Result            := EnvironmentVariablesKey64( ABaseRegistryKey );
{$ELSE}
  Result            := EnvironmentVariablesKey32( ABaseRegistryKey );
{$ENDIF}
end;

procedure ReadIdeVariables( const AKey: string; AList: TStrings );
var
  Reg               : TRegistry;
  Names             : TStringList;
  I                 : Integer;
begin
  AList.Clear;
  Reg               := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if not Reg.OpenKeyReadOnly( AKey ) then
      Exit;

    Names           := TStringList.Create;
    try
      Reg.GetValueNames( Names );
      for I := 0 to Names.Count - 1 do
        if Reg.GetDataType( Names[ I ] ) in [ rdString, rdExpandString ] then
          AList.Add( Names[ I ] + '=' + Reg.ReadString( Names[ I ] ) );
    finally
      Names.Free;
    end;
  finally
    Reg.Free;
  end;
end;

procedure BuildDivergentNames( AList: TStrings; const ABaseRegistryKey: string );

  // Adds the names AMine has that AOther lacks, or gives another value.
  procedure AddDifferences( AMine, AOther: TStringList );
  begin
    for var I := 0 to AMine.Count - 1 do
    begin
      var Name      := AMine.Names[ I ];
      if ( Name = '' ) or ( AList.IndexOf( Name ) >= 0 ) then
        Continue;
      var Index     := AOther.IndexOfName( Name );
      // Judged with this IDE's value, an entry using such a name can look like a duplicate of a path
      // that is a different folder ( or the only live one ) in the other IDE.
      if ( Index < 0 ) or not SameText( ExcludeTrailingPathDelimiter( Trim( AMine.ValueFromIndex[ I ] ) ),
        ExcludeTrailingPathDelimiter( Trim( AOther.ValueFromIndex[ Index ] ) ) ) then
        AList.Add( Name );
    end;
  end;

begin
  AList.Clear;
  var List32        := TStringList.Create;
  var List64        := TStringList.Create;
  try
    ReadIdeVariables( EnvironmentVariablesKey32( ABaseRegistryKey ), List32 );
    ReadIdeVariables( EnvironmentVariablesKey64( ABaseRegistryKey ), List64 );
    AddDifferences( List32, List64 );
    AddDifferences( List64, List32 );

    // Process variables a 32-bit and a 64-bit process see differently.
    for var Name in BitnessDependentNames do
      AList.Add( Name );

    // A variable written the same in both lists still resolves differently when its value
    // uses a divergent name ( LIBROOT=$(ProgramFiles)\Foo ), so divergence is carried through
    // values until nothing more is added.
    var Added       := True;
    while Added do
    begin
      Added         := False;
      for var List in [ List32, List64 ] do
        for var I := 0 to List.Count - 1 do
        begin
          var Name  := List.Names[ I ];
          if ( Name = '' ) or ( AList.IndexOf( Name ) >= 0 ) then
            Continue;
          for var Used in MacroNames( List.ValueFromIndex[ I ] ) do
            if AList.IndexOf( Used ) >= 0 then
            begin
              AList.Add( Name );
              Added := True;
              Break;
            end;
        end;
    end;
  finally
    List64.Free;
    List32.Free;
  end;
end;

/// <summary>Returns the HKCU key that holds a variable location.</summary>
/// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
/// <param name="ALocation">The location.</param>
/// <returns>The key path under HKEY_CURRENT_USER.</returns>
function LocationKey( const ABaseRegistryKey: string; ALocation: TVariableLocation ): string;
begin
  case ALocation of
    vlIde32:
      Result        := EnvironmentVariablesKey32( ABaseRegistryKey );
    vlIde64:
      Result        := EnvironmentVariablesKey64( ABaseRegistryKey );
    vlUserEnvironment:
      Result        := 'Environment';
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Variable location %d is not known', [ Ord( ALocation ) ] );
  end;
end;

/// <summary>Writes one value unless it is already there, and verifies it by read-back.</summary>
/// <param name="AKey">Key under HKEY_CURRENT_USER.</param>
/// <param name="AName">Value name.</param>
/// <param name="AValue">Value data.</param>
/// <returns>True when the value was created; False when it already held AValue.</returns>
/// <exception cref="EPathVariableError">The value exists with other data, the key cannot be opened, or the read-back differs.</exception>
function WriteOne( const AKey, AName, AValue: string ): Boolean;
begin
  var Reg           := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    if not Reg.OpenKey( AKey, True ) then
      raise EPathVariableError.CreateFmt( 'The registry key "HKCU\%s" could not be opened for writing.', [ AKey ] );

    if Reg.ValueExists( AName ) then
    begin
      var Existing  := '';
      if ( Reg.GetDataType( AName ) in [ rdString, rdExpandString ] ) then
        Existing    := Reg.ReadString( AName );
      if SameText( Existing, AValue ) then
        Exit( False );
      raise EPathVariableError.CreateFmt( '"%s" is already defined in HKCU\%s with a different value (%s); ' +
        'it was not replaced.', [ AName, AKey, Existing ] );
    end;

    Reg.WriteString( AName, AValue );
    if not Reg.ValueExists( AName ) or ( Reg.ReadString( AName ) <> AValue ) then
      raise EPathVariableError.CreateFmt( '"%s" did not read back as written in HKCU\%s.', [ AName, AKey ] );
    Result          := True;
  finally
    Reg.Free;
  end;
end;

function WriteVariable( const ABaseRegistryKey, AName, AValue: string;
  AWriteUserEnvironment: Boolean ): TVariableLocations;
begin
  Result            := [ ];
  try
    // Both IDE lists, always — the path they resolve is shared between the two
    // IDEs, so defining the variable in only one guarantees a silent break.
    if WriteOne( LocationKey( ABaseRegistryKey, vlIde32 ), AName, AValue ) then
      Include( Result, vlIde32 );
    if WriteOne( LocationKey( ABaseRegistryKey, vlIde64 ), AName, AValue ) then
      Include( Result, vlIde64 );
    if AWriteUserEnvironment and WriteOne( LocationKey( ABaseRegistryKey, vlUserEnvironment ), AName, AValue ) then
      Include( Result, vlUserEnvironment );
  except
    // Leave nothing half-defined.
    on E: Exception do
    begin
      try
        DeleteVariable( ABaseRegistryKey, AName, AValue, Result );
      except
        on U: Exception do
          // One message for the two only where the first is one the callers show; a fault of ours stays itself
          if ( E is EPathVariableError ) or ( E is ERegistryException ) then
            raise EPathVariableError.Create( E.Message + '  Undoing it failed too: ' + U.Message )
          else
            OutputDebugString( PChar( 'PathCompactor: undoing a failed variable write failed too - ' + U.ClassName + ': ' +
                U.Message ) );
      end;
      raise;
    end;
  end;
end;

/// <summary>Reads what one location holds for a variable.</summary>
/// <param name="AKey">Key under HKEY_CURRENT_USER.</param>
/// <param name="AName">Variable name.</param>
/// <param name="AIsText">False when the value is there but is not text.</param>
/// <param name="AText">Receives the text; empty when there is none.</param>
/// <returns>True when the value exists.</returns>
function ReadLocation( const AKey, AName: string; out AIsText: Boolean; out AText: string ): Boolean;
begin
  AIsText           := False;
  AText             := '';
  var Reg           := TRegistry.Create( KEY_READ );
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    Result          := Reg.OpenKeyReadOnly( AKey ) and Reg.ValueExists( AName );
    if not Result then
      Exit;
    AIsText         := Reg.GetDataType( AName ) in [ rdString, rdExpandString ];
    if AIsText then
      AText         := Reg.ReadString( AName );
  finally
    Reg.Free;
  end;
end;

function CreatedVariableState( const ABaseRegistryKey, AName, ARecordedValue: string; ALocations: TVariableLocations;
  out AValue: string ): TCreatedVariableState;
begin
  Result            := cvsAbsent;
  AValue            := ARecordedValue;
  var IsText        : Boolean;
  var Text          : string;
  for var Location in ALocations do
    if ReadLocation( LocationKey( ABaseRegistryKey, Location ), AName, IsText, Text ) then
    begin
      // With no recorded value ( an older build's record ) the first place found decides what the others must hold.
      if IsText and ( ARecordedValue = '' ) and ( Result = cvsAbsent ) then
        AValue      := Text;
      if not IsText or not SameText( Text, AValue ) then
        Exit( cvsChanged );
      Result        := cvsUnchanged;
    end;
end;

procedure DeleteVariable( const ABaseRegistryKey, AName, AValue: string; ALocations: TVariableLocations );
begin
  // Every place is checked before the first delete, so a refusal leaves them all as they were.
  var Present       : TVariableLocations := [ ];
  var IsText        : Boolean;
  var Text          : string;
  for var Location in ALocations do
    if ReadLocation( LocationKey( ABaseRegistryKey, Location ), AName, IsText, Text ) then
    begin
      if not IsText or not SameText( Text, AValue ) then
        raise EPathVariableError.CreateFmt( '"%s" in HKCU\%s no longer holds the value written; it was not deleted.',
          [ AName, LocationKey( ABaseRegistryKey, Location ) ] );
      Include( Present, Location );
    end;

  for var Location in Present do
  begin
    var Key         := LocationKey( ABaseRegistryKey, Location );
    var Reg         := TRegistry.Create( KEY_READ or KEY_WRITE );
    try
      Reg.RootKey   := HKEY_CURRENT_USER;
      if not Reg.OpenKey( Key, False ) or not Reg.DeleteValue( AName ) then
        raise EPathVariableError.CreateFmt( '"%s" could not be deleted from HKCU\%s.', [ AName, Key ] );
    finally
      Reg.Free;
    end;
  end;
end;

procedure BroadcastEnvironmentChange;
var
  Res               : DWORD_PTR;
begin
  Res               := 0;
  SendMessageTimeout( HWND_BROADCAST, WM_SETTINGCHANGE, 0,
    LPARAM( PChar( 'Environment' ) ), SMTO_ABORTIFHUNG, 5000, @Res );
end;

end.

