{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IDEHooks;

/// <summary>
/// Central per-Delphi-version constants and runtime helpers used by every other unit that
/// performs IDE-level patching. Provides BPL/DLL filename mappings (coreide_bpl, designide_bpl,
/// dcc32_dll, ...) and mangled RTL/VCL symbol names.
/// </summary>

{$LEGACYIFEND ON}

interface

uses
  Winapi.Windows;

const

{$IF CompilerVersion = 37.0} // Delphi 13.0 Florence
  /// <summary>Version number of the targeted Delphi release, as a string ( "37" for Delphi 13 ).</summary>
  DelphiVersion     = '37';
  /// <summary>Suffix of the targeted IDE's package file names ( "370" for Delphi 13 ), from which the names below are built.</summary>
  BplVersion        = '370';
{$IFEND}

  /// <summary>File name of the C++Builder IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  bcbide_bpl        = 'bcbide' + BplVersion + '.bpl';
  /// <summary>File name of the Delphi IDE personality package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  delphide_bpl      = 'delphide' + BplVersion + '.bpl';
  /// <summary>File name of the core IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  coreide_bpl       = 'coreide' + BplVersion + '.bpl';
  /// <summary>File name of the core IDE ( Professional ) package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  coreproide_bpl    = 'coreproide' + BplVersion + '.bpl';
  /// <summary>File name of the RTL runtime package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  rtl_bpl           = 'rtl' + BplVersion + '.bpl';
  /// <summary>File name of the VCL runtime package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  vcl_bpl           = 'vcl' + BplVersion + '.bpl';
  /// <summary>File name of the Delphi core IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  delphicoreide_bpl = 'delphicoreide' + BplVersion + '.bpl';
  /// <summary>File name of the VCL design-time IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  vclide_bpl        = 'vclide' + BplVersion + '.bpl';
  /// <summary>File name of the form-designer IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  designide_bpl     = 'designide' + BplVersion + '.bpl';
  /// <summary>File name of the debugger IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dbkdebugide_bpl   = 'dbkdebugide' + BplVersion + '.bpl';
  /// <summary>File name of the Win32 debugger IDE package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  win32debugide_bpl = 'win32debugide' + BplVersion + '.bpl';
  /// <summary>File name of the IDE controls package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  idectrls_bpl      = 'idectrls' + BplVersion + '.bpl';
  /// <summary>File name of the native debugger kernel DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  bordbkN_dll       = 'bordbk' + BplVersion + 'N.dll';
  /// <summary>File name of the Win32 compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dcc32_dll         = 'dcc32' + BplVersion + '.dll';
  /// <summary>File name of the Win64 compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dcc64_dll         = 'dcc64' + BplVersion + '.dll';
  /// <summary>File name of the macOS 32-bit compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dccosx32_dll      = 'dccosx' + BplVersion + '.dll';
  /// <summary>File name of the C++ compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  comp32x_dll       = 'comp32x.dll';
  /// <summary>File name of the Clang-based C++ compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  compclang_dll     = 'compclang.dll';

  /// <summary>File name of the debugger visualiser service package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  visualizationserviceside_bpl = 'VisualizationServiceIDE' + BplVersion + '.bpl';
  /// <summary>File name of the LiveBindings design-time package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dclbindcomp_bpl   = 'dclbindcomp' + BplVersion + '.bpl';

  /// <summary>File name of the debugger IDE ( Professional ) package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dbkdebugproide_bpl = 'dbkdebugproide' + BplVersion + '.bpl';
  /// <summary>File name of the VCL form designer package for the targeted IDE version, used to locate the module and import its symbols.</summary>
  vcldesigner_bpl   = 'vcldesigner' + BplVersion + '.bpl';
  /// <summary>File name of the IDE code-editor DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  boreditu_dll      = 'boreditu.dll';

  /// <summary>File name of the iOS simulator compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dccios32_dll      = 'dccios32' + BplVersion + '.dll';
  /// <summary>File name of the iOS ARM compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dcciosarm_dll     = 'dcciosarm' + BplVersion + '.dll';
  /// <summary>File name of the Android ARM compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dccaarm_dll       = 'dccaarm' + BplVersion + '.dll';
  /// <summary>File name of the iOS 64-bit compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dccios64_dll      = 'dccios64' + BplVersion + '.dll';
  /// <summary>File name of the Linux 32-bit compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dcclinux32_dll    = 'dcclinux32' + BplVersion + '.dll';
  /// <summary>File name of the Linux 64-bit compiler DLL for the targeted IDE version, used to locate the module and import its symbols.</summary>
  dcclinux64_dll    = 'dcclinux64' + BplVersion + '.dll';

  /// <summary>Mangled name prefix of the SysUtils unit, used to build the symbol names imported from the IDE packages.</summary>
  Unit_System_SysUtils = '@System@Sysutils';
  /// <summary>Mangled name of TStream, used to build imported symbol names.</summary>
  System_Classes_TStream = '22System@Classes@TStream';
  /// <summary>Mangled name of TStrings, used to build imported symbol names.</summary>
  System_Classes_TStrings = '23System@Classes@TStrings';
  /// <summary>Mangled name of TList, used to build imported symbol names.</summary>
  System_Classes_TList = '20System@Classes@TList';
  /// <summary>Mangled name of TListNotification, used to build imported symbol names.</summary>
  System_Classes_TListNotification = '32System@Classes@TListNotification';

  /// <summary>Mangled name of the default string type, used to build imported symbol names.</summary>
  System_String     = '20System@UnicodeString';
  /// <summary>Mangled name of the Unicode string type, used to build imported symbol names.</summary>
  System_UnicodeString = System_String;

  /// <summary>Fragment of mangled parameter lists whose letters swapped order in XE3 ( "xp" from XE3, "px" before ).</summary>
  _xp_              = 'xp';

/// <summary>Wrapper around GetProcAddress that asserts the symbol exists when running under a debugger.</summary>
/// <param name="Handle">Module handle.</param>
/// <param name="Name">Mangled symbol name.</param>
/// <returns>Address of the resolved symbol, or nil on release builds.</returns>
function DbgStrictGetProcAddress( Handle: THandle; Name: PAnsiChar ): Pointer;

implementation

function DbgStrictGetProcAddress( Handle: THandle; Name: PAnsiChar ): Pointer;
{$IFDEF DEBUG}
var
  FileName          : array[ 0..MAX_PATH ] of Char;
{$ENDIF DEBUG}
begin
  Result            := GetProcAddress( Handle, Name );
{$IFDEF DEBUG}
{$WARNINGS OFF}
  if ( Result = nil ) and ( DebugHook <> 0 ) then
{$WARNINGS ON}
  begin
    FileName[ GetModuleFileName( Handle, FileName, Length( FileName ) ) ] := #0;
    Assert( False, 'External Symbol "' + string( AnsiString( Name ) ) + '" not found in "' + FileName + '"' );
  end;
{$ENDIF DEBUG}
end;

end.
