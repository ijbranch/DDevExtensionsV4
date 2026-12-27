{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TopSearchBarSetting;

/// <summary>
/// The IDE's own setting that puts the code editor's search bar at the top, read and written below a registry key the
/// caller names, free of the IDE so it can be tested outside it.  Taken from Plus Pack's IDE Tweaks
/// ( <c>PP.IDETweaksSettings</c>, 1.6.8 ), where it replaced DDevExtensions' own looser read and silent write.
/// </summary>

interface

const
  /// <summary>The IDE's own, undocumented setting ( a wide string in coreide370.bpl ): with "1" the IDE aligns the
  /// editor's search bar to the top every time it shows it.  Read at start-up, so a change applies when the IDE
  /// restarts.  Moving the panel from an expert does not hold: the IDE resets it on every show.</summary>
  cTopSearchBarValue = 'TopSearchBar';

/// <summary>Whether the IDE is set to show the search bar at the top.</summary>
/// <param name="AGlobalsKey">The IDE's <c>Globals</c> key below HKCU, such as
/// <c>Software\Embarcadero\BDS\37.0\Globals</c>.</param>
/// <returns>True only when the value exists, is a string, and is exactly <c>1</c>; False for a missing key or value,
/// another text, or another data type.</returns>
function ReadTopSearchBar( const AGlobalsKey: string ): Boolean;

/// <summary>Sets the IDE's search bar position: on writes the string <c>1</c>, off deletes the value.  Nothing is
/// written when the setting already reads as asked, so a key that does not exist is not created to switch it off.
/// </summary>
/// <param name="AGlobalsKey">The IDE's <c>Globals</c> key below HKCU.</param>
/// <param name="AValue">True for the top.</param>
/// <exception cref="System.Win.Registry.ERegistryException">The key cannot be opened or created for writing ( access
/// refused ), or the value cannot be written or deleted.</exception>
procedure WriteTopSearchBar( const AGlobalsKey: string; const AValue: Boolean );

implementation

uses
  System.Win.Registry,
  Winapi.Windows;

function ReadTopSearchBar( const AGlobalsKey: string ): Boolean;
begin
  var oReg          := TRegistry.Create( KEY_READ );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    Result          := oReg.OpenKeyReadOnly( AGlobalsKey ) and oReg.ValueExists( cTopSearchBarValue )
      and ( oReg.GetDataType( cTopSearchBarValue ) = rdString ) and ( oReg.ReadString( cTopSearchBarValue ) = '1' );
  finally
    oReg.Free;
  end;
end;

procedure WriteTopSearchBar( const AGlobalsKey: string; const AValue: Boolean );
begin
  if AValue = ReadTopSearchBar( AGlobalsKey ) then
    Exit;
  var oReg          := TRegistry.Create( KEY_READ or KEY_WRITE );
  try
    oReg.RootKey    := HKEY_CURRENT_USER;
    // Created when missing ( a new -r profile before the IDE has written it ); False only when access is refused
    if not oReg.OpenKey( AGlobalsKey, True ) then
      raise ERegistryException.CreateFmt( 'Cannot open HKEY_CURRENT_USER\%s for writing', [ AGlobalsKey ] );
    if AValue then
      oReg.WriteString( cTopSearchBarValue, '1' )
    // Refused only if the value is still there: gone meanwhile ( the IDE, another process ) is the state asked for
    else if oReg.ValueExists( cTopSearchBarValue ) and not oReg.DeleteValue( cTopSearchBarValue )
      and oReg.ValueExists( cTopSearchBarValue ) then
      raise ERegistryException.CreateFmt( 'Cannot delete HKEY_CURRENT_USER\%s\%s', [ AGlobalsKey, cTopSearchBarValue ] );
  finally
    oReg.Free;
  end;
end;

end.
