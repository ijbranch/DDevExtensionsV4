{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Path Compactor's record of the IDE variables it created: one registry value for each variable, which the 32-bit
/// and the 64-bit IDE share.  Nothing is kept in memory between two calls, so neither IDE can write back what the other
/// has changed since.  A profile of the IDE ( <c>bds.exe -rTest</c> ) has variables of its own, so it has a record of its
/// own too: judged against another profile's variables, every record would look like one of a variable that is gone.
/// </summary>
unit CreatedVariables;

interface

uses
  System.Classes, System.Win.Registry, SimpleXmlIntf, PathCompactorEnvVars;

type
  /// <summary>Raised when the record cannot be read or written; the message says why.</summary>
  ECreatedVariablesError = class( ERegistryException );

  /// <summary>One variable the Path Compactor created.</summary>
  TCreatedVariable = record
    /// <summary>The variable's name.</summary>
    Name: string;
    /// <summary>The value it was given; empty when an older build recorded it, which kept no values.</summary>
    Value: string;
    /// <summary>The places it was created in, and so the only places it may be removed from.</summary>
    Locations: TVariableLocations;
  end;

  /// <summary>The variables the Path Compactor created.  Every call reads the registry as it is now, and a change is
  /// written before the call returns.</summary>
  TCreatedVariables = class
  private
    /// <summary>The key of the store, under HKEY_CURRENT_USER.</summary>
    FKey: string;
    /// <summary>True for the record of a profile other than the normal one.</summary>
    FOtherProfile: Boolean;
    /// <summary>Opens a key of the store for a change, and creates it when it is not there.</summary>
    /// <param name="AKey">The key, under HKEY_CURRENT_USER.</param>
    /// <returns>The open registry, owned by the caller.</returns>
    /// <exception cref="ECreatedVariablesError">The key cannot be opened.</exception>
    function OpenForChange( const AKey: string ): TRegistry;
    /// <summary>The key that holds a value for each variable.</summary>
    /// <returns>The key, under HKEY_CURRENT_USER.</returns>
    function VariablesKey: string;
  public
    /// <summary>Names the store; nothing is read or written yet.</summary>
    /// <param name="AKey">Its key, under HKEY_CURRENT_USER.</param>
    constructor Create( const AKey: string );
    /// <summary>Names the store of the running IDE's profile.  The normal profile's is AKey itself, where every version
    /// keeps its record, so what older versions recorded, in whatever profile, belongs to it.</summary>
    /// <param name="AKey">The normal profile's key, under HKEY_CURRENT_USER.</param>
    /// <param name="ABaseRegistryKey">The IDE's base registry key.</param>
    constructor CreateForIde( const AKey, ABaseRegistryKey: string );

    /// <summary>Lists the variables.  A value damaged by hand is left out: it does not say what may be removed.</summary>
    /// <returns>The records, sorted by name.</returns>
    /// <exception cref="ECreatedVariablesError">The record is there but cannot be read.</exception>
    function List: TArray<TCreatedVariable>;
    /// <summary>Records a variable.  One already recorded keeps its earlier places only when the value is the same: with
    /// another value it was deleted there since, and what is there now is the user's.</summary>
    /// <param name="AVariable">The variable, with the places it was created in now.</param>
    /// <exception cref="ECreatedVariablesError">It could not be recorded.</exception>
    /// <exception cref="System.SysUtils.EArgumentException">It has no name or no place.</exception>
    procedure Add( const AVariable: TCreatedVariable );
    /// <summary>Forgets a variable; one that is not recorded is passed over.</summary>
    /// <param name="AName">The variable name, case ignored.</param>
    /// <exception cref="ECreatedVariablesError">Its record could not be removed.</exception>
    procedure Forget( const AName: string );

    /// <summary>Takes over, once, the lists that builds up to 4.18.10 kept in the settings file.  After that they are never
    /// read again, whatever an older build still saves there.  A takeover that did not finish is repeated the next time; a
    /// variable recorded meanwhile keeps its newer record.  The normal profile's record takes them; any other leaves them
    /// for it.</summary>
    /// <param name="ANode">The Path Compactor's settings node.  It is only read.</param>
    /// <exception cref="ECreatedVariablesError">A variable could not be recorded; the takeover is not finished.</exception>
    procedure TakeOverLists( const ANode: IXmlNode );
  end;

implementation

uses
  Winapi.Windows, System.SysUtils;

const
  /// <summary>The sub-key with a value for each variable.</summary>
  cVariablesKey     = '\CreatedVariables';
  /// <summary>The value, beside that sub-key, which says the older builds' lists were taken over.</summary>
  cTakenOver        = 'ListsTakenOver';
  /// <summary>The sub-key with the store of each other profile.  Older versions do not read it.</summary>
  cProfilesKey      = '\Profiles\';

/// <summary>Converts a location set to the integer stored in the settings.</summary>
/// <param name="ALocations">The set.</param>
/// <returns>Its bitmask.</returns>
function LocationsToMask( ALocations: TVariableLocations ): Integer;
begin
  Result            := 0;
  for var Location in ALocations do
    Result          := Result or ( 1 shl Ord( Location ) );
end;

/// <summary>Converts a stored bitmask back to a location set.</summary>
/// <param name="AMask">The bitmask.</param>
/// <returns>The set.</returns>
function MaskToLocations( AMask: Integer ): TVariableLocations;
begin
  Result            := [ ];
  for var Location := Low( TVariableLocation ) to High( TVariableLocation ) do
    if ( AMask and ( 1 shl Ord( Location ) ) ) <> 0 then
      Include( Result, Location );
end;

/// <summary>Reads one variable's record.</summary>
/// <param name="ARegistry">The registry, open at the variables' key.</param>
/// <param name="AName">The variable name, case ignored.</param>
/// <param name="AVariable">Receives the record, under the given name.</param>
/// <returns>False when there is none, or it was damaged by hand: no text, or without places.</returns>
function ReadVariable( ARegistry: TRegistry; const AName: string; out AVariable: TCreatedVariable ): Boolean;
begin
  AVariable         := Default( TCreatedVariable );
  if ARegistry.GetDataType( AName ) <> rdString then
    Exit( False );
  var Text          := ARegistry.ReadString( AName );
  var Split         := Text.IndexOf( ';' );
  var Mask          : Integer;
  if ( Split < 0 ) or not TryStrToInt( Text.Substring( 0, Split ), Mask ) then
    Exit( False );
  AVariable.Name    := AName;
  AVariable.Value   := Text.Substring( Split + 1 );
  AVariable.Locations := MaskToLocations( Mask );
  Result            := AVariable.Locations <> [ ];
end;

/// <summary>Writes one variable's record, places and value in one registry value, so that it is never half written.</summary>
/// <param name="ARegistry">The registry, open at the variables' key.</param>
/// <param name="AVariable">The record.</param>
/// <exception cref="ECreatedVariablesError">It could not be written.</exception>
procedure WriteRecord( ARegistry: TRegistry; const AVariable: TCreatedVariable );
begin
  try
    ARegistry.WriteString( AVariable.Name, IntToStr( LocationsToMask( AVariable.Locations ) ) + ';' + AVariable.Value );
  except
    on ERegistryException do
      raise ECreatedVariablesError.CreateFmt( 'The record could not be written: %s', [ ARegistry.LastErrorMsg ] );
  end;
end;

/// <summary>Reads one of the semicolon-separated lists older builds kept.</summary>
/// <param name="ANode">The Path Compactor's settings node.</param>
/// <param name="AName">The list's setting.</param>
/// <returns>The list, owned by the caller; empty when there is none.</returns>
function ReadList( const ANode: IXmlNode; const AName: string ): TStringList;
begin
  Result            := TStringList.Create;
  Result.Delimiter  := ';';
  Result.StrictDelimiter := True;
  var Setting       := ANode.ChildNodes.FindNode( AName );
  if Setting <> nil then
    Result.DelimitedText := Setting.Text;
end;

{ TCreatedVariables }

constructor TCreatedVariables.Create( const AKey: string );
begin
  inherited Create;
  FKey              := AKey;
end;

constructor TCreatedVariables.CreateForIde( const AKey, ABaseRegistryKey: string );
begin
  var sProfile      := IdeProfileName( ABaseRegistryKey );
  FOtherProfile     := sProfile <> '';
  if FOtherProfile then
    Create( AKey + cProfilesKey + sProfile )
  else
    Create( AKey );
end;

function TCreatedVariables.VariablesKey: string;
begin
  Result            := FKey + cVariablesKey;
end;

function TCreatedVariables.OpenForChange( const AKey: string ): TRegistry;
begin
  Result            := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    Result.RootKey  := HKEY_CURRENT_USER;
    if not Result.OpenKey( AKey, True ) then
      raise ECreatedVariablesError.CreateFmt( 'HKEY_CURRENT_USER\%s could not be opened: %s', [ AKey, Result.LastErrorMsg ] );
  except
    Result.Free;
    raise;
  end;
end;

function TCreatedVariables.List: TArray<TCreatedVariable>;
begin
  Result            := nil;
  var Registry      := TRegistry.Create( KEY_READ );
  var Names         := TStringList.Create;
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if not Registry.OpenKeyReadOnly( VariablesKey ) then
    begin
      if Registry.LastError = ERROR_FILE_NOT_FOUND then
        Exit; // none recorded yet
      raise ECreatedVariablesError.CreateFmt( 'HKEY_CURRENT_USER\%s could not be read: %s',
        [ VariablesKey, Registry.LastErrorMsg ] );
    end;
    Registry.GetValueNames( Names );
    Names.Sort;
    for var Name in Names do
    begin
      var Variable  : TCreatedVariable;
      if ReadVariable( Registry, Name, Variable ) then
        Result      := Result + [ Variable ];
    end;
  finally
    Names.Free;
    Registry.Free;
  end;
end;

procedure TCreatedVariables.Add( const AVariable: TCreatedVariable );
begin
  if ( AVariable.Name = '' ) or ( AVariable.Locations = [ ] ) then
    raise EArgumentException.Create( 'TCreatedVariables.Add: the variable has no name or no place' );
  var Registry      := OpenForChange( VariablesKey );
  try
    var Item        := AVariable;
    var Earlier     : TCreatedVariable;
    if ReadVariable( Registry, Item.Name, Earlier ) and SameText( Item.Value, Earlier.Value ) then
      Item.Locations := Item.Locations + Earlier.Locations;
    WriteRecord( Registry, Item );
  finally
    Registry.Free;
  end;
end;

procedure TCreatedVariables.Forget( const AName: string );
begin
  var Registry      := OpenForChange( VariablesKey );
  try
    if not Registry.DeleteValue( AName ) and ( Registry.LastError <> ERROR_FILE_NOT_FOUND ) then
      raise ECreatedVariablesError.CreateFmt( 'The record could not be removed: %s', [ Registry.LastErrorMsg ] );
  finally
    Registry.Free;
  end;
end;

procedure TCreatedVariables.TakeOverLists( const ANode: IXmlNode );
var
  Store, Registry   : TRegistry;
  Names, InEnvironment, Locations: TStringList;
begin
  if FOtherProfile then
    Exit;
  Registry          := nil;
  Names             := nil;
  InEnvironment     := nil;
  Locations         := nil;
  Store             := OpenForChange( FKey );
  try
    if Store.ValueExists( cTakenOver ) then
      Exit;
    Registry        := OpenForChange( VariablesKey );
    Names           := ReadList( ANode, 'CreatedVariables' );
    InEnvironment   := ReadList( ANode, 'CreatedEnvironmentVariables' );
    Locations       := ReadList( ANode, 'CreatedVariableLocations' );
    for var Name in Names do
    begin
      var Item      : TCreatedVariable;
      if ( Name = '' ) or ReadVariable( Registry, Name, Item ) then
        Continue; // the other IDE, or a takeover that did not finish, has recorded it
      Item          := Default( TCreatedVariable );
      Item.Name     := Name;
      if Locations.IndexOfName( Name ) >= 0 then
        Item.Locations := MaskToLocations( StrToIntDef( Locations.Values[ Name ], 0 ) )
      else
      begin
        // The first builds did not keep the places: both IDE lists, and the environment when it says so
        Item.Locations := [ vlIde32, vlIde64 ];
        if InEnvironment.IndexOf( Name ) >= 0 then
          Include( Item.Locations, vlUserEnvironment );
      end;
      if Item.Locations <> [ ] then
        WriteRecord( Registry, Item );
    end;
    // Last, so that a takeover which stops before this is repeated
    try
      Store.WriteBool( cTakenOver, True );
    except
      on ERegistryException do
        raise ECreatedVariablesError.CreateFmt( 'The takeover of the older record could not be finished: %s',
          [ Store.LastErrorMsg ] );
    end;
  finally
    Locations.Free;
    InEnvironment.Free;
    Names.Free;
    Registry.Free;
    Store.Free;
  end;
end;

end.
