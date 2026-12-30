{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Smart Desktops, by Jeremy North ( JED          *}
{* Software ).  Written anew for Plus Pack ( PP.DesktopSettings ), a later    *}
{* project, and moved here in 4.5.4; no code of XE Plus Pack's is used.       *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The rules of Smart Desktop, free of <c>ToolsAPI</c> so they are tested outside the IDE: which monitor-count row
/// serves a start-up, the desktops chosen for each row and kind and how they are stored, which of the IDE's
/// <c>Session</c> values a start-up writes, the desktops saved in a folder, and the value-scoped write itself.
/// </summary>
unit SmartDesktopCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, System.Generics.Collections;

const
  /// <summary>The last monitor-count row; it serves this many monitors or more.</summary>
  cMaxMonitorRow    = 4;
  /// <summary>The extension of the IDE's desktop files.</summary>
  cDesktopFileExt   = '.dst';
  /// <summary>The Session value naming the desktop Delphi opens with.</summary>
  cSessionDesktopName = 'DesktopName';
  /// <summary>The IDE's key below its base registry key that holds the desktop names it opens with.</summary>
  cSessionKeyName   = 'Session';

type
  /// <summary>The three desktops Delphi 13 keeps.</summary>
  TDesktopKind = (
    /// <summary>The Welcome Page's desktop ( <c>StartupDesktopName</c> ).</summary>
    dkStartup,
    /// <summary>The editing desktop ( <c>DefaultDesktopName</c> ).</summary>
    dkEditing,
    /// <summary>The debugging desktop ( <c>RuntimeDesktopName</c> ).</summary>
    dkDebug );

  /// <summary>A monitor-count row: 1, 2, 3, or <see cref="cMaxMonitorRow"/> for that many or more.</summary>
  TMonitorRow = 1 .. cMaxMonitorRow;

  /// <summary>One Session value to write: its name and the desktop name it takes.</summary>
  TSessionWrite = TPair<string, string>;

  /// <summary>
  /// Smart Desktop's choices: which desktops Delphi opens with, by the number of monitors at start-up ( XE Plus Pack's
  /// Smart Desktops, as a table ).  An empty choice leaves Delphi's own alone.
  /// </summary>
  TSmartDesktopSettings = class( TObject )
  private
    /// <summary>Backing field for <see cref="Enabled"/>.</summary>
    FEnabled: Boolean;
    /// <summary>Backing field for <see cref="Choice"/>.</summary>
    FChoices: array[ TMonitorRow, TDesktopKind ] of string;
    /// <summary>Getter for <see cref="Choice"/>.</summary>
    /// <param name="ARow">The monitor-count row.</param>
    /// <param name="AKind">The kind of desktop.</param>
    /// <returns>The desktop chosen, or empty for Delphi's own.</returns>
    function GetChoice( ARow: TMonitorRow; AKind: TDesktopKind ): string;
    /// <summary>Setter for <see cref="Choice"/>; the name is trimmed.</summary>
    /// <param name="ARow">The monitor-count row.</param>
    /// <param name="AKind">The kind of desktop.</param>
    /// <param name="Value">The desktop's name, or empty for Delphi's own.</param>
    procedure SetChoice( ARow: TMonitorRow; AKind: TDesktopKind; const Value: string );
  public
    /// <summary>Creates the settings with their defaults ( see <see cref="SetDefaults"/> ).</summary>
    constructor Create;
    /// <summary>Sets the defaults: switched on, and no desktop chosen anywhere, so nothing changes until the user
    /// chooses.</summary>
    procedure SetDefaults;
    /// <summary>Reads the choices from their stored form, <c>Name=Value</c> lines such as
    /// <c>Monitors2.Debug=Two Screens Debug</c>.  A row and kind not listed, or listed empty, is Delphi's own; a name
    /// with spaces round it is trimmed; a line naming no row and kind is ignored.</summary>
    /// <param name="AStrings">The stored lines.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">AStrings is nil.</exception>
    procedure LoadChoices( const AStrings: TStrings );
    /// <summary>Writes the choices in their stored form: one <c>Name=Value</c> line per chosen desktop, in row and kind
    /// order; the list is cleared first.</summary>
    /// <param name="AStrings">The list to fill.</param>
    /// <exception cref="System.SysUtils.EArgumentNilException">AStrings is nil.</exception>
    procedure SaveChoices( const AStrings: TStrings );
    /// <summary>The Session values to write for this start-up: each chosen desktop of the row for
    /// <paramref name="AMonitorCount"/> whose file exists, under the value name Delphi 13 reads for its kind; then, as
    /// <c>DesktopName</c>, the one Delphi opens with: the Startup desktop, or the Editing one when no Startup desktop
    /// applies ( as XE Plus Pack did ).</summary>
    /// <param name="AMonitorCount">The number of monitors now.</param>
    /// <param name="AAvailable">The desktops that exist ( see <see cref="DesktopsIn"/> ).  A choice is matched without
    /// regard to case, and written as the file names it.</param>
    /// <returns>The values in the order Startup, Editing, Debug, then <c>DesktopName</c>; empty when switched off or
    /// nothing applies.</returns>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AMonitorCount is below 1.</exception>
    function SessionWrites( const AMonitorCount: Integer; const AAvailable: TArray<string> ): TArray<TSessionWrite>;
    /// <summary>The row that serves a monitor count.</summary>
    /// <param name="AMonitorCount">The number of monitors.</param>
    /// <returns>The count itself up to <see cref="cMaxMonitorRow"/>, which serves every larger count.</returns>
    /// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AMonitorCount is below 1: Windows always reports one at least,
    /// and the caller takes a 0 from a headless session as one.</exception>
    class function RowFor( const AMonitorCount: Integer ): TMonitorRow; static;
    /// <summary>The stored name of a row and kind, as in <c>Monitors2.Debug</c>.</summary>
    /// <param name="ARow">The monitor-count row.</param>
    /// <param name="AKind">The kind of desktop.</param>
    /// <returns>The name, the same one Plus Pack stored.</returns>
    class function ChoiceKey( const ARow: TMonitorRow; const AKind: TDesktopKind ): string; static;
    /// <summary>The desktops saved in a folder: the names of its <c>*.dst</c> files, without the extension.</summary>
    /// <param name="AFolder">The IDE's application-data folder.</param>
    /// <returns>The names, sorted without regard to case; empty when the folder does not exist.</returns>
    /// <exception cref="System.SysUtils.EInOutError">The folder exists but cannot be listed.</exception>
    class function DesktopsIn( const AFolder: string ): TArray<string>; static;
    /// <summary>Switch the desktops at start-up.  Off, nothing is written.</summary>
    property Enabled: Boolean read FEnabled write FEnabled;
    /// <summary>The desktop chosen for a row and kind; empty for Delphi's own.</summary>
    property Choice[ ARow: TMonitorRow; AKind: TDesktopKind ]: string read GetChoice write SetChoice;
  end;

const
  /// <summary>The Session value Delphi 13 reads for each kind of desktop.</summary>
  cSessionValueNames: array[ TDesktopKind ] of string = ( 'StartupDesktopName', 'DefaultDesktopName',
    'RuntimeDesktopName' );

/// <summary>
/// Writes Session values below HKCU, value by value: the key is opened ( created only when missing, as for a new
/// <c>-r</c> profile ) and never deleted or recreated, so the IDE's other Session values stay as they are.  Nothing
/// is opened when there is nothing to write.
/// </summary>
/// <param name="ASessionKey">The Session key below HKCU, such as <c>Software\Embarcadero\BDS\37.0\Session</c>.</param>
/// <param name="AWrites">The values to write ( see <see cref="TSmartDesktopSettings.SessionWrites"/> ).</param>
/// <exception cref="System.Win.Registry.ERegistryException">The key cannot be opened or created for writing, or a value
/// cannot be written.</exception>
procedure WriteSessionValues( const ASessionKey: string; const AWrites: TArray<TSessionWrite> );

implementation

uses
  System.SysUtils, System.IOUtils, System.Generics.Defaults, System.Win.Registry, Winapi.Windows;

const
  /// <summary>The key-name part for each kind, as in <c>Monitors2.Debug</c>.</summary>
  cKindKeys: array[ TDesktopKind ] of string = ( 'Startup', 'Editing', 'Debug' );

{ TSmartDesktopSettings }

constructor TSmartDesktopSettings.Create;
begin
  inherited Create;
  SetDefaults;
end;

procedure TSmartDesktopSettings.SetDefaults;
begin
  FEnabled          := True;
  for var iRow := Low( TMonitorRow ) to High( TMonitorRow ) do
    for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
      FChoices[ iRow, eKind ] := '';
end;

function TSmartDesktopSettings.GetChoice( ARow: TMonitorRow; AKind: TDesktopKind ): string;
begin
  Result            := FChoices[ ARow, AKind ];
end;

procedure TSmartDesktopSettings.SetChoice( ARow: TMonitorRow; AKind: TDesktopKind; const Value: string );
begin
  FChoices[ ARow, AKind ] := Value.Trim;
end;

class function TSmartDesktopSettings.ChoiceKey( const ARow: TMonitorRow; const AKind: TDesktopKind ): string;
begin
  Result            := Format( 'Monitors%d.%s', [ ARow, cKindKeys[ AKind ] ] );
end;

procedure TSmartDesktopSettings.LoadChoices( const AStrings: TStrings );
begin
  if AStrings = nil then
    raise EArgumentNilException.Create( 'TSmartDesktopSettings.LoadChoices needs a list' );
  for var iRow := Low( TMonitorRow ) to High( TMonitorRow ) do
    for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
      Choice[ iRow, eKind ] := AStrings.Values[ ChoiceKey( iRow, eKind ) ];
end;

procedure TSmartDesktopSettings.SaveChoices( const AStrings: TStrings );
begin
  if AStrings = nil then
    raise EArgumentNilException.Create( 'TSmartDesktopSettings.SaveChoices needs a list' );
  AStrings.BeginUpdate;
  try
    AStrings.Clear;
    for var iRow := Low( TMonitorRow ) to High( TMonitorRow ) do
      for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
        if FChoices[ iRow, eKind ] <> '' then
          AStrings.Add( ChoiceKey( iRow, eKind ) + AStrings.NameValueSeparator + FChoices[ iRow, eKind ] );
  finally
    AStrings.EndUpdate;
  end;
end;

class function TSmartDesktopSettings.RowFor( const AMonitorCount: Integer ): TMonitorRow;
begin
  if AMonitorCount < 1 then
    raise EArgumentOutOfRangeException.CreateFmt( 'Monitor count %d: there is always at least one', [ AMonitorCount ] );
  if AMonitorCount >= cMaxMonitorRow then
    Result          := cMaxMonitorRow
  else
    Result          := AMonitorCount;
end;

function TSmartDesktopSettings.SessionWrites( const AMonitorCount: Integer; const AAvailable: TArray<string> )
  : TArray<TSessionWrite>;

  /// <summary>The desktop as its file names it, or empty when it has no file.</summary>
  function Existing( const AName: string ): string;
  begin
    for var sAvailable in AAvailable do
      if SameText( sAvailable, AName ) then
        Exit( sAvailable );
    Result          := '';
  end;

begin
  var iRow          := RowFor( AMonitorCount );
  Result            := nil;
  if not FEnabled then
    Exit;
  var sOpenWith     := '';
  for var eKind := Low( TDesktopKind ) to High( TDesktopKind ) do
  begin
    if FChoices[ iRow, eKind ] = '' then
      Continue;
    // A desktop whose file has gone is left out: Delphi would fall back to its own, silently
    var sName       := Existing( FChoices[ iRow, eKind ] );
    if sName = '' then
      Continue;
    Result          := Result + [ TSessionWrite.Create( cSessionValueNames[ eKind ], sName ) ];
    if ( eKind = dkStartup ) or ( ( eKind = dkEditing ) and ( sOpenWith = '' ) ) then
      sOpenWith     := sName;
  end;
  if sOpenWith <> '' then
    Result          := Result + [ TSessionWrite.Create( cSessionDesktopName, sOpenWith ) ];
end;

class function TSmartDesktopSettings.DesktopsIn( const AFolder: string ): TArray<string>;
begin
  Result            := nil;
  if not TDirectory.Exists( AFolder ) then
    Exit;
  // Every file, filtered here: a '*.dst' pattern would also match longer extensions such as .dstx on a volume with
  // 8.3 short names, and not on one without
  for var sFile in TDirectory.GetFiles( AFolder ) do
    if SameText( TPath.GetExtension( sFile ), cDesktopFileExt ) then
      Result        := Result + [ TPath.GetFileNameWithoutExtension( sFile ) ];
  TArray.Sort<string>( Result, TIStringComparer.Ordinal );
end;

procedure WriteSessionValues( const ASessionKey: string; const AWrites: TArray<TSessionWrite> );
begin
  if Length( AWrites ) = 0 then
    Exit;
  var oReg          := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    // Opens the key as it is ( created only when missing ); False only when access is refused
    if not oReg.OpenKey( ASessionKey, True ) then
      raise ERegistryException.CreateFmt( 'Cannot open HKEY_CURRENT_USER\%s for writing', [ ASessionKey ] );
    for var rWrite in AWrites do
      oReg.WriteString( rWrite.Key, rWrite.Value ); // raises ERegistryException when refused
  finally
    oReg.Free;
  end;
end;

end.
