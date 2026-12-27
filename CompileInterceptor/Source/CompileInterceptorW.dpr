{******************************************************************************}
{*                                                                            *}
{* CompileInterceptor IDE Plugin                                              *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

// JCL_DEBUG_EXPERT_INSERTJDBG OFF

library CompileInterceptorW;

{$I CompileInterceptor.inc}

{$WEAKLINKRTTI ON}
{$RTTI EXPLICIT METHODS([]) PROPERTIES([]) FIELDS([])}

{$IFDEF WIN64}
  {$LIBSUFFIX 'x64'}
{$ENDIF}

uses
  System.ShareMem,
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  CompilerHooks in 'CompilerHooks.pas',
  FileStreams in 'FileStreams.pas',
  InterceptIntf in 'InterceptIntf.pas',
  InterceptImpl in 'InterceptImpl.pas',
  InterceptDispatch in 'InterceptDispatch.pas';

{$R *.res}
begin
end.
