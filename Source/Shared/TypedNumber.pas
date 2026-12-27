{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TypedNumber;

/// <summary>
/// Reading a number typed in an options page's box.  Not through the up-down's <c>Position</c>: that follows a typed
/// number, but gives the least allowed for a box left blank, which would replace a setting nobody changed.
/// </summary>
/// <remarks>RTL only, so the test suite links it.</remarks>

interface

/// <summary>The number a box holds, kept in range; the setting as it was when the box holds no number.</summary>
/// <param name="AText">The box's text.</param>
/// <param name="ACurrent">The setting as it is now.</param>
/// <param name="AMin">The least allowed.</param>
/// <param name="AMax">The most allowed.</param>
/// <returns>The number to save.</returns>
function TypedNumberOr( const AText: string; const ACurrent, AMin, AMax: Integer ): Integer;

/// <summary>The limit a box holds: a whole number of 1 or more, or the setting as it is.  Anything else is refused, and the
/// text to show the user says so.</summary>
/// <param name="AText">The box's text.</param>
/// <param name="AName">What the box is called on the page.</param>
/// <param name="ACurrent">The setting as it is now.</param>
/// <param name="ARefused">Receives one more line when the text is refused; left as it is otherwise.</param>
/// <returns>The number to save.</returns>
function TypedLimitOr( const AText, AName: string; const ACurrent: Integer; var ARefused: string ): Integer;

implementation

uses
  System.SysUtils, System.Math;

function TypedNumberOr( const AText: string; const ACurrent, AMin, AMax: Integer ): Integer;
begin
  Result            := EnsureRange( StrToIntDef( Trim( AText ), ACurrent ), AMin, AMax );
end;

function TypedLimitOr( const AText, AName: string; const ACurrent: Integer; var ARefused: string ): Integer;
begin
  if TryStrToInt( Trim( AText ), Result ) and ( ( Result >= 1 ) or ( Result = ACurrent ) ) then
    Exit;
  Result            := ACurrent;
  ARefused          := Trim( ARefused + sLineBreak +
    Format( '%s "%s": enter a whole number of 1 or more.  It stays at %d.', [ AName, AText, ACurrent ] ) );
end;

end.
