{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit PaletteIconGuard;

/// <summary>
/// Stops the 64-bit IDE's search for component icons once the IDE is closing.  The IDE loads the Tool Palette's icons
/// on a thread of its own ( <c>Comppalmgr.TDrawImageInMainThread</c> in <c>delphicoreide370.bpl</c> ), which looks
/// through the resources of every loaded package with <c>System.EnumModules</c>.  At close the main thread unloads those
/// packages at the same time, with no lock between the two: when the search reaches a package that has just gone, the
/// IDE ends with an access violation.
/// </summary>
/// <remarks>
/// The palette library's import of <c>EnumModules</c> is used by that search alone ( three calls in one routine ).  It
/// is pointed at a routine that does nothing, so the search finds no icon, which the IDE handles as it does for any
/// component without one.  Proved with a debugger on 2026-12-23.
/// </remarks>

interface

/// <summary>Plugin lifecycle entry: starts watching for the IDE's close on load, stops on unload.</summary>
/// <param name="Unload">True on unload, False on load.</param>
procedure InitPlugin( Unload: Boolean );

/// <summary>
/// Points a module's import of a routine at code that does nothing, for good: neither the import nor the code is
/// ever restored or freed, so it is safe even when the module that asked for it has been unloaded.
/// </summary>
/// <param name="Module">The module whose import is changed.</param>
/// <param name="LibraryName">The file name of the library it imports from.</param>
/// <param name="SymbolName">The exported name of the routine.  It must return nothing, and take its parameters in
/// registers.</param>
/// <returns>True when the import was found and changed.</returns>
function SilenceImport( Module: HMODULE; const LibraryName, SymbolName: string ): Boolean;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Forms, ImportHooking, IDEHooks;

const
  /// <summary><c>System.EnumModules( TEnumModuleFuncLW, Pointer )</c> as <c>rtl370.bpl</c> exports it for Win64.</summary>
  cEnumModules      = '_ZN6System11EnumModulesEPFbyPvES0_';
  /// <summary>Machine code of a routine that only returns.</summary>
  cReturn: Byte     = $C3;
  /// <summary>
  /// How long the close waits, in ms, for a search that was already under way: it goes through the packages once,
  /// which takes a few ms.
  /// </summary>
  cSearchEnd        = 50;

type
  /// <summary>
  /// Belongs to <c>Application</c>, which frees what it owns, newest first, when the IDE ends.  This is newer than the
  /// main window, whose own end unloads the packages, so it goes first; by then the close can no longer be cancelled.
  /// </summary>
  TIdeCloseWatch = class( TComponent )
  public
    /// <summary>Stops the icon search when the IDE is closing.</summary>
    destructor Destroy; override;
  end;

var
  /// <summary>The watch, until the IDE closes or the plug-in is unloaded.</summary>
  CloseWatch        : TIdeCloseWatch;

function SilenceImport( Module: HMODULE; const LibraryName, SymbolName: string ): Boolean;
var
  iOldProtect       : DWORD;
begin
  var pRoutine      := GetProcAddress( GetModuleHandle( PChar( LibraryName ) ), PChar( SymbolName ) );
  if ( Module = 0 ) or ( pRoutine = nil ) then
    Exit( False );
  // Not a routine of this DLL: the thread may still call it after the IDE has unloaded us
  var pCode         := VirtualAlloc( nil, SizeOf( cReturn ), MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE );
  if pCode = nil then
    Exit( False );
  PByte( pCode )^   := cReturn;
  Result            := VirtualProtect( pCode, SizeOf( cReturn ), PAGE_EXECUTE_READ, iOldProtect ) and
    TJclPeMapImgHooks.ReplaceImport( Pointer( Module ), LibraryName, pRoutine, pCode );
  if not Result then
    VirtualFree( pCode, 0, MEM_RELEASE );
end;

procedure InitPlugin( Unload: Boolean );
begin
  if Unload then
    FreeAndNil( CloseWatch )
  else
    CloseWatch      := TIdeCloseWatch.Create( Application );
end;

{ TIdeCloseWatch }

destructor TIdeCloseWatch.Destroy;
begin
  CloseWatch        := nil;
  if csDestroying in Application.ComponentState then
  begin
    if SilenceImport( GetModuleHandle( delphicoreide_bpl ), rtl_bpl, cEnumModules ) then
      Sleep( cSearchEnd )
    else
      OutputDebugString( 'DDevExtensions: could not stop the palette icon search ( EnumModules is not imported as expected )' );
  end;
  inherited Destroy;
end;

end.
