{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2009 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit DSUFeatures;

/// <summary>
/// Implements the core "DSU" (Delphi Speed Up) IDE-feature hooks: the Ctrl+Close-and-kill
/// behaviour for the IDE main form, the package-cache disable patch and the package loading
/// progress cursor.
/// </summary>

interface

/// <summary>
/// Installs or removes the DSU feature hooks (form close, package load
/// cursor, etc.).
/// </summary>
/// <param name="Unload">True to remove all hooks, False to install them.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Contnrs, Hooking, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  IDEHooks, IDEUtils, AppConsts, ImportHooking, ToolsAPIHelpers;

{-----------------------------------------------------------------------------}
{ Close all and Kill IDE                                                      }
{-----------------------------------------------------------------------------}
var
  /// <summary>
  /// The trampoline that runs the IDE's own <c>TCustomForm.Close</c> while it is hooked ( Win32 only; nil on
  /// Win64, where <c>RedirectOrgCall</c> hooks nothing, and when the hook could not be installed ).  Kept after
  /// an unload, so a reload re-points the jump without building a second trampoline.
  /// </summary>
  OrgTCustomFormClose: procedure( Self: TCustomForm );
  /// <summary>True while <c>TCustomForm.Close</c> jumps to <c>HookedTCustomFormClose</c>.</summary>
  TCustomFormCloseHooked: Boolean;
  APIHookList       : TJclPeMapImgHooks;

const
  // English
  sConfirmCloseAllAndKillException_Eng = 'An exception occurred while quitting. Do you want to kill Delphi/BCB now?';
  // German
  sConfirmCloseAllAndKillException_Ger = 'Es trat eine Exception während des Beendens auf. Soll der Prozess Delphi/BCB trotzdem beendet werden?';
  (* PrY - French Translation by Pierre Y. / pierre@levosgien.net *)
  sConfirmCloseAllAndKillException_Fre = 'Une erreur s''est produite pendant la fermeture de Delphi/BCB. Voulez-vous terminer le processus?';
  (* /PrY *)

function sConfirmCloseAllAndKillException: string;
begin
  case GetLang of
    LANG_GERMAN: Result := sConfirmCloseAllAndKillException_Ger;
    LANG_FRENCH: Result := sConfirmCloseAllAndKillException_Fre;
  else
    Result          := sConfirmCloseAllAndKillException_Eng;
  end;
end;

/// <summary>
/// Replaces <c>TCustomForm.Close</c> for the whole IDE ( Win32 only ).  Every form's close runs the IDE's own
/// <c>TCustomForm.Close</c> through <c>OrgTCustomFormClose</c>; the main form's close adds two things around it:
/// with Ctrl held, a close that went ahead kills the process at once ( no desktop, options or expert shutdown ),
/// and an exception from <c>OnCloseQuery</c> / <c>OnClose</c> offers to kill it.
/// </summary>
/// <param name="Self">The form being closed.</param>
procedure HookedTCustomFormClose( Self: TCustomForm );
var
  ForceClose        : Boolean;
begin
  if Self = Application.MainForm then
  begin
    ForceClose      := ssCtrl in KeyboardStateToShiftState;
    // The main form's close went ahead exactly when Close called Application.Terminate ( its action was not
    // caNone ).  Terminate only posts WM_QUIT; Terminated turns True when ProcessMessages takes it, so the
    // messages are processed first ( as this hook always did before the kill ).  A close made when Terminated
    // was already True says nothing, so it never kills.
    var bWasTerminated := Application.Terminated;
    try
      OrgTCustomFormClose( Self );
      if ForceClose and not bWasTerminated then
      begin
        Application.ProcessMessages;
        if Application.Terminated then
          TerminateProcess( GetCurrentProcess, 0 );
      end;
    except
      on E: EAbort do
        raise;
      on E: Exception do
      begin
        Application.HandleException( E );
        { The IDE cannot be terminated because OnCloseQuery/OnClose raises an exception.
          Let the user decide if he wants to kill the IDE. }
        if MessageDlg( sConfirmCloseAllAndKillException, mtConfirmation, [ mbYes, mbNo ], 0 ) = mrYes then
          TerminateProcess( GetCurrentProcess, 0 );
      end;
    end;
  end
  else
    OrgTCustomFormClose( Self );
end;

{-----------------------------------------------------------------------------}
{ Package Loading changes mouse Cursor to crAppWait                           }
{-----------------------------------------------------------------------------}

function HookedLoadPackageEx( const Name: string; AValidatePackage: TValidatePackageProc ): HMODULE;
var
  LastCursor        : TCursor;
  MainCaption       : string;
  CursorChanged     : Boolean;
  CaptionChanged    : Boolean;
begin
  LastCursor        := crDefault;
  CursorChanged     := False;
  CaptionChanged    := False;
  if ( Application <> nil ) and ( Application.MainForm <> nil ) and
    Application.MainForm.Visible then
  begin
    MainCaption     := Application.MainForm.Caption;
    Application.MainForm.Caption := Format( '%s  [Loading %s]', [ MainCaption, ExtractFileName( Name ) ] );
    CaptionChanged  := True;
    { Change mouse cursor only when mainform is visible }
    LastCursor      := Screen.Cursor;
    if LastCursor = crDefault then
    begin
      CursorChanged := True;
      Screen.Cursor := crAppStart;
    end;
  end;

  try
    Result          := LoadPackage( Name, AValidatePackage );
  finally
    { Only restore the caption if we actually changed it. During early IDE
      startup (when many packages load) MainForm may be nil or hidden, so
      MainCaption was never captured and touching Application.MainForm.Caption
      here would blank the caption or AV in the finally. }
    if CaptionChanged and ( Application <> nil ) and ( Application.MainForm <> nil ) then
      Application.MainForm.Caption := MainCaption;
    if CursorChanged and ( Screen.Cursor = crAppStart ) then
      Screen.Cursor := LastCursor;
  end;
end;

{-----------------------------------------------------------------------------}
{ InitPlugin                                                                  }
{-----------------------------------------------------------------------------}

procedure InitPlugin( Unload: Boolean );
const
{$IFDEF CPUX64}
  sLoadPackageEx    = '_ZN6System8Sysutils11LoadPackageENS_13UnicodeStringEPFbyE';
{$ELSE}
  sLoadPackageEx    = Unit_System_SysUtils + '@LoadPackage$qqrx20System@UnicodeStringpqqrui$o';
{$ENDIF CPUX64}
var
  LibCoreide, LibRtl: THandle;
begin
  if not Unload then
  begin
    // Chain-back hook: the IDE's own TCustomForm.Close still does the work.  RedirectOrgCall returns nil on
    // Win64 ( nothing hooked ) and raises when Close's prologue holds an instruction it cannot move.
    try
      if not Assigned( OrgTCustomFormClose ) then
        @OrgTCustomFormClose := RedirectOrgCall( @TCustomForm.Close, @HookedTCustomFormClose )
      else
        RedirectOrg( @TCustomForm.Close, @HookedTCustomFormClose );
      TCustomFormCloseHooked := Assigned( OrgTCustomFormClose );
    except
      on E: Exception do
        OutputDebugString( PChar( 'DDevExtensions: TCustomForm.Close not hooked ( Ctrl+close kill off ): ' +
          E.ClassName + ': ' + E.Message ) );
    end;

    LibCoreide      := GetModuleHandle( coreide_bpl );
    LibRtl          := GetModuleHandle( rtl_bpl );

    APIHookList     := TJclPeMapImgHooks.Create;
    // HookImport records the hook in APIHookList, so freeing the list on unload restores coreide's
    // import; the class function ReplaceImport used before patched the slot without recording it,
    // leaving coreide calling into this DLL after it was unloaded.
    if ( LibCoreide = 0 ) or ( LibRtl = 0 ) then
      NoteInMessages( Format( 'DDevExtensions: package loading is not shown in the title: %s or %s is not loaded',
        [ coreide_bpl, rtl_bpl ] ) )
    else if not APIHookList.HookImport( Pointer( LibCoreide ), LibRtl, rtl_bpl, sLoadPackageEx, @HookedLoadPackageEx ) then
      NoteInMessages( Format( 'DDevExtensions: package loading is not shown in the title: this IDE does not allow it ' +
        '( %s, LoadPackage of %s, error %d )', [ coreide_bpl, rtl_bpl, GetLastError ] ) );
  end
  else
  begin
    if TCustomFormCloseHooked then
      RestoreOrgCall( @TCustomForm.Close, @OrgTCustomFormClose );
    TCustomFormCloseHooked := False;
    FreeAndNil( APIHookList );
  end;
end;

{--------------------------------------------------------------------------------------------------}

end.

