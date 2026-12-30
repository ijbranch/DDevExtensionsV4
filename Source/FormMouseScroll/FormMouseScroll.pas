{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Mouse Scroll Form Designer, by Jeremy North    *}
{* ( JED Software ).  Written anew for Plus Pack                              *}
{* ( PP.AddIn.FormMouseScroll ), a later project, and moved here in 4.3.3; no *}
{* code of XE Plus Pack's is used.                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Form Mouse Scroll: the mouse wheel scrolls the embedded VCL form designer, which Delphi 13 does not do itself.  A
/// <c>WH_GETMESSAGE</c> hook on the main thread takes wheel messages aimed at a designer out of the queue and hands
/// them to a <see cref="FormWheelScroll.TWheelScroller"/>, which scrolls the designer's container instead.  The hook
/// is installed while <see cref="TFormMouseScrollConfig.Active"/> is on ( the default ), and removed when it is
/// switched off and when the feature is destroyed at wizard shutdown.
/// </summary>
unit FormMouseScroll;

{$I ..\DelphiExtension.inc}

interface

uses
  TreePages, PluginConfig;

type
  /// <summary>The Form Mouse Scroll feature: its one setting and the hook it installs.</summary>
  TFormMouseScrollConfig = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Active"/>.</summary>
    FActive: Boolean;
  protected
    /// <summary>Sets the defaults: on, as in Plus Pack.</summary>
    procedure Init; override;
    /// <summary>Returns the options page used to edit this feature's settings.</summary>
    /// <returns>The Form Mouse Scroll options page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>
    /// Creates the configuration, loads its settings and installs the hook when <see cref="Active"/>.  Must run on the
    /// main thread, whose queue the hook watches.
    /// </summary>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to install the hook.</exception>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">Called on a thread other than the main thread.</exception>
    constructor Create;
    /// <summary>Removes the hook, then frees the configuration.</summary>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to remove the hook; the configuration is freed all the same.</exception>
    destructor Destroy; override;
    /// <summary>Installs the hook, or removes it, to match <see cref="Active"/>.</summary>
    /// <exception cref="System.SysUtils.EOSError">Windows refuses to install or remove the hook.</exception>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The hook is to be installed on a thread other than the main thread.</exception>
    procedure ApplySettings;
  published
    /// <summary>True while the mouse wheel scrolls the form designer.</summary>
    property Active: Boolean read FActive write FActive;
  end;

/// <summary>Starts or stops Form Mouse Scroll by creating or freeing its configuration.</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
/// <exception cref="System.SysUtils.EOSError">Windows refuses to install or remove the hook.</exception>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, Vcl.Forms,
  Main, FormWheelScroll, FrmeOptionPageFormMouseScroll;

var
  /// <summary>The feature, while it is started.</summary>
  FormMouseScrollConfig: TFormMouseScrollConfig;
  /// <summary>The installed hook, or 0.</summary>
  GHook             : HHOOK;
  /// <summary>The scroller the hook hands wheel messages to; exists exactly while <c>GHook</c> is set.</summary>
  GScroller         : TWheelScroller;

/// <summary>The <c>WH_GETMESSAGE</c> hook: a wheel message for a form designer scrolls it and becomes <c>WM_NULL</c>.</summary>
/// <param name="ACode">The hook code; only <c>HC_ACTION</c> is acted on.</param>
/// <param name="AWParam">Whether the message is being removed from the queue ( <c>PM_REMOVE</c> ) or only peeked at.</param>
/// <param name="ALParam">The message ( a <c>PMsg</c> ), which the hook may change.</param>
/// <returns>What the next hook in the chain returns.</returns>
function GetMsgProc( ACode: Integer; AWParam: WPARAM; ALParam: LPARAM ): LRESULT; stdcall;
begin
  // Only a message being removed from the queue: a peek ( PM_NOREMOVE ) would scroll the same notch twice
  if ( ACode = HC_ACTION ) and ( AWParam = PM_REMOVE ) and ( GScroller <> nil ) then
    try
      if GScroller.HandleMessage( PMsg( ALParam )^ ) then
        PMsg( ALParam )^.message := WM_NULL;
    except
      // Deliberately every exception: nothing may unwind into user32's callback frames.  It is reported the way the
      // IDE reports its own ( and EurekaLog sees it there ), not swallowed
      Application.HandleException( nil );
    end;
  Result            := CallNextHookEx( GHook, ACode, AWParam, ALParam );
end;

/// <summary>Installs the hook and its scroller, unless installed already.</summary>
/// <exception cref="System.SysUtils.EOSError">Windows refuses to install the hook.</exception>
/// <exception cref="System.SysUtils.EProgrammerNotFound">Called on a thread other than the main thread.</exception>
procedure InstallHook;
begin
  if GHook <> 0 then
    Exit;
  if GetCurrentThreadId <> MainThreadID then
    raise EProgrammerNotFound.Create( 'FormMouseScroll: the hook must be installed on the main thread' );
  GScroller         := TWheelScroller.Create;
  // A thread hook on our own thread, with the hook routine in this module: no module handle is needed
  GHook             := SetWindowsHookEx( WH_GETMESSAGE, @GetMsgProc, 0, GetCurrentThreadId );
  if GHook = 0 then
  begin
    FreeAndNil( GScroller );
    RaiseLastOSError;
  end;
end;

/// <summary>Removes the hook, then frees its scroller, unless not installed.</summary>
/// <exception cref="System.SysUtils.EOSError">Windows refuses to remove the hook; it stays installed and tracked.</exception>
procedure RemoveHook;
begin
  if GHook = 0 then
    Exit;
  // Unhooked first: if Windows refuses, the hook is still live and still tracked, rather than left calling a
  // scroller that is gone ( and, after unload, code that is gone )
  if not UnhookWindowsHookEx( GHook ) then
    RaiseLastOSError;
  GHook             := 0;
  FreeAndNil( GScroller );
end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    FormMouseScrollConfig := TFormMouseScrollConfig.Create
  else
    FreeAndNil( FormMouseScrollConfig );
end;

{ TFormMouseScrollConfig }

constructor TFormMouseScrollConfig.Create;
begin
  inherited Create( AppDataDirectory + '\FormMouseScroll.xml', 'FormMouseScroll' );
  // A raise here runs the destructor, which unregisters the options page; InstallHook leaves nothing behind
  ApplySettings;
end;

destructor TFormMouseScrollConfig.Destroy;
begin
  try
    RemoveHook;
  finally
    inherited Destroy;
  end;
end;

procedure TFormMouseScrollConfig.Init;
begin
  inherited Init;
  FActive           := True;
end;

function TFormMouseScrollConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Form Mouse Scroll', TFrameOptionPageFormMouseScroll, Self );
end;

procedure TFormMouseScrollConfig.ApplySettings;
begin
  if FActive then
    InstallHook
  else
    RemoveHook;
end;

end.
