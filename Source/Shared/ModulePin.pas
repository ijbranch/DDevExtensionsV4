{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ModulePin;

/// <summary>Keeping this DLL in memory when something may still run code in it after the IDE lets it go: an address of
/// its code that another plug-in's hook now holds, or a thread that cannot be ended.  Unloading it then crashes the IDE at the next such
/// call.</summary>
/// <remarks>RTL only, so the test suite links it.</remarks>

interface

/// <summary>Keeps the DLL ( or program ) this code is in loaded until the process ends; Windows then ignores every
/// <c>FreeLibrary</c> of it.  It cannot be undone, so call it only when something would otherwise call into unloaded code.
/// Too late, and so of no use, once the DLL is being unloaded ( in a <c>finalization</c> part ).</summary>
/// <param name="AReason">Why, for the debugger output.</param>
procedure KeepThisModuleLoaded( const AReason: string );

/// <summary>How often <see cref="KeepThisModuleLoaded"/> has been called, so a test can tell whether it was.</summary>
/// <returns>The number of calls.</returns>
function KeepLoadedRequests: Integer;

implementation

uses
  Winapi.Windows, System.SysUtils, System.SyncObjs;

const
  /// <summary>The module stays loaded until the process ends ( not declared by Winapi.Windows ).</summary>
  GET_MODULE_HANDLE_EX_FLAG_PIN = $00000001;
  /// <summary>The name given is an address inside the module ( not declared by Winapi.Windows ).</summary>
  GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS = $00000004;

/// <summary>Finds a loaded module, and with the pin flag keeps it loaded ( not declared by Winapi.Windows ).</summary>
/// <param name="dwFlags">The <c>GET_MODULE_HANDLE_EX_FLAG_...</c> flags.</param>
/// <param name="lpModuleName">An address inside the module, with the flag for it.</param>
/// <param name="phModule">The module.</param>
/// <returns>False on failure ( <c>GetLastError</c> says why ).</returns>
function GetModuleHandleEx( dwFlags: DWORD; lpModuleName: Pointer; out phModule: HMODULE ): BOOL; stdcall;
  external kernel32 name 'GetModuleHandleExW';

var
  /// <summary>The calls so far.</summary>
  GRequests         : Integer;

procedure KeepThisModuleLoaded( const AReason: string );
begin
  TInterlocked.Increment( GRequests );
  OutputDebugString( PChar( 'DDevExtensions stays loaded until the IDE has closed: ' + AReason ) );
  var hSelf: HMODULE;
  if not GetModuleHandleEx( GET_MODULE_HANDLE_EX_FLAG_PIN or GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, @KeepThisModuleLoaded,
    hSelf ) then
    OutputDebugString( PChar( 'DDevExtensions could not be kept loaded: ' + SysErrorMessage( Winapi.Windows.GetLastError ) ) );
end;

function KeepLoadedRequests: Integer;
begin
  Result            := GRequests;
end;

end.
