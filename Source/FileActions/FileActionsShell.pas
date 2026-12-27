{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's File Actions add-in, by Jeremy North ( JED     *}
{* Software ).  Its shell calls were written anew for Plus Pack               *}
{* ( PP.FileActionsShell ), a later project, and moved here in 4.7.4; no code *}
{* of XE Plus Pack's is used.                                                 *}
{*                                                                            *}
{******************************************************************************}

unit FileActionsShell;

/// <summary>
/// The Windows shell File Actions runs its commands through: the clipboard, <c>ShellExecuteEx</c>,
/// <c>SHOpenWithDialog</c> and <c>IFileOperation</c> ( to the Recycle Bin only ).  Free of <c>ToolsAPI</c>; proved
/// live in the IDE, not by the unit tests, which pass a recorder in its place.  Also used by Reload Files' Show in
/// Explorer ( the Overlaps rule: one way to open Explorer at a file ).
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, Winapi.Windows,
  FileActionsCore;

/// <summary>The real shell behind <see cref="FileActionsCore.IFileActionsShell"/>.</summary>
/// <param name="AOwnerWindow">Returns the window the shell's dialogs belong to ( the IDE's active form ), asked at each
/// call; nil for none.</param>
/// <returns>The shell.</returns>
function WindowsFileActionsShell( const AOwnerWindow: TFunc<HWND> ): IFileActionsShell;

implementation

uses
  System.Win.ComObj, Winapi.ShellAPI, Winapi.ShlObj, Winapi.ActiveX, Vcl.Clipbrd;

const
  /// <summary>Sends to the Recycle Bin ( Windows 8 and later; <c>Winapi.ShlObj</c> does not declare it ).</summary>
  FOFX_RECYCLEONDELETE = $00080000;

type
  /// <summary>Watches a recycle and cancels every deletion the shell could only make permanent ( a file too big for
  /// the Recycle Bin, or recycling off on its drive ): the second backstop after <c>FOF_WANTNUKEWARNING</c>, which
  /// makes the shell ask first.  <c>PreDeleteItem</c> is told whether the item will be recycled
  /// ( <c>TSF_DELETE_RECYCLE_IF_POSSIBLE</c> ) and cancels it when it will not.  Every other notice is let through.
  /// </summary>
  TRecycleOnlySink = class( TInterfacedObject, IFileOperationProgressSink )
  public
    /// <summary>Lets the operation start.</summary>
    /// <returns><c>S_OK</c>.</returns>
    function StartOperations: HResult; stdcall;
    /// <summary>Lets the operation finish.</summary>
    /// <param name="hrResult">The operation's result.</param>
    /// <returns><c>S_OK</c>.</returns>
    function FinishOperations( hrResult: HResult ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PreRenameItem( dwFlags: DWORD; const psiItem: IShellItem; pszNewName: LPCWSTR ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <param name="hrRename">The rename's result.</param>
    /// <param name="psiNewlyCreated">The renamed item.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PostRenameItem( dwFlags: DWORD; const psiItem: IShellItem; pszNewName: LPCWSTR; hrRename: HResult;
      const psiNewlyCreated: IShellItem ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="psiDestinationFolder">The destination.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PreMoveItem( dwFlags: DWORD; const psiItem: IShellItem; const psiDestinationFolder: IShellItem;
      pszNewName: LPCWSTR ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="psiDestinationFolder">The destination.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <param name="hrMove">The move's result.</param>
    /// <param name="psiNewlyCreated">The moved item.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PostMoveItem( dwFlags: DWORD; const psiItem: IShellItem; const psiDestinationFolder: IShellItem;
      pszNewName: LPCWSTR; hrMove: HResult; const psiNewlyCreated: IShellItem ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="psiDestinationFolder">The destination.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PreCopyItem( dwFlags: DWORD; const psiItem: IShellItem; const psiDestinationFolder: IShellItem;
      pszNewName: LPCWSTR ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="psiDestinationFolder">The destination.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <param name="hrCopy">The copy's result.</param>
    /// <param name="psiNewlyCreated">The copy.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PostCopyItem( dwFlags: DWORD; const psiItem: IShellItem; const psiDestinationFolder: IShellItem;
      pszNewName: LPCWSTR; hrCopy: HResult; const psiNewlyCreated: IShellItem ): HResult; stdcall;
    /// <summary>Cancels a deletion that would not go to the Recycle Bin.</summary>
    /// <param name="dwFlags">The transfer flags; <c>TSF_DELETE_RECYCLE_IF_POSSIBLE</c> when the item is recycled.
    /// </param>
    /// <param name="psiItem">The item.</param>
    /// <returns><c>S_OK</c> to recycle it; <c>HRESULT_FROM_WIN32( ERROR_CANCELLED )</c> to leave it where it is.
    /// </returns>
    function PreDeleteItem( dwFlags: DWORD; const psiItem: IShellItem ): HResult; stdcall;
    /// <summary>Lets a deletion's result through.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiItem">The item.</param>
    /// <param name="hrDelete">The deletion's result.</param>
    /// <param name="psiNewlyCreated">The item in the Recycle Bin.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PostDeleteItem( dwFlags: DWORD; const psiItem: IShellItem; hrDelete: HResult;
      const psiNewlyCreated: IShellItem ): HResult; stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiDestinationFolder">The folder.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PreNewItem( dwFlags: DWORD; const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR ): HResult;
      stdcall;
    /// <summary>Not used by a recycle.</summary>
    /// <param name="dwFlags">The transfer flags.</param>
    /// <param name="psiDestinationFolder">The folder.</param>
    /// <param name="pszNewName">The new name.</param>
    /// <param name="pszTemplateName">The template.</param>
    /// <param name="dwFileAttributes">The attributes.</param>
    /// <param name="hrNew">The result.</param>
    /// <param name="psiNewItem">The new item.</param>
    /// <returns><c>S_OK</c>.</returns>
    function PostNewItem( dwFlags: DWORD; const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR;
      pszTemplateName: LPCWSTR; dwFileAttributes: DWORD; hrNew: HResult; const psiNewItem: IShellItem ): HResult;
      stdcall;
    /// <summary>Lets progress through.</summary>
    /// <param name="iWorkTotal">The work in all.</param>
    /// <param name="iWorkSoFar">The work done.</param>
    /// <returns><c>S_OK</c>.</returns>
    function UpdateProgress( iWorkTotal: UINT; iWorkSoFar: UINT ): HResult; stdcall;
    /// <summary>Lets the timer reset.</summary>
    /// <returns><c>S_OK</c>.</returns>
    function ResetTimer: HResult; stdcall;
    /// <summary>Lets the timer pause.</summary>
    /// <returns><c>S_OK</c>.</returns>
    function PauseTimer: HResult; stdcall;
    /// <summary>Lets the timer resume.</summary>
    /// <returns><c>S_OK</c>.</returns>
    function ResumeTimer: HResult; stdcall;
  end;

  /// <summary>The real shell behind <see cref="FileActionsCore.IFileActionsShell"/>.</summary>
  TWindowsFileActionsShell = class( TInterfacedObject, IFileActionsShell )
  private
    /// <summary>Returns the owner window for the shell's dialogs.</summary>
    FOwnerWindow: TFunc<HWND>;
    /// <summary>The owner window now.</summary>
    /// <returns>The window, or 0.</returns>
    function OwnerWindow: HWND;
  public
    /// <summary>Keeps the owner-window callback.</summary>
    /// <param name="AOwnerWindow">Returns the owner window.</param>
    constructor Create( const AOwnerWindow: TFunc<HWND> );
    /// <summary>Puts text on the clipboard.</summary>
    /// <param name="AText">The text.</param>
    /// <exception cref="Vcl.Clipbrd.EClipboardException">Another program holds the clipboard.</exception>
    procedure CopyText( const AText: string );
    /// <summary>Starts a program with <c>ShellExecuteEx</c>.  A UAC prompt the user declines is not an error.  The
    /// program is not tied to the IDE: it is the user's, and outlives the IDE.</summary>
    /// <param name="ACommand">What to start.</param>
    /// <exception cref="System.SysUtils.EOSError">Windows could not start it.</exception>
    procedure Run( const ACommand: TShellCommand );
    /// <summary>Shows Windows' Open With chooser; closing it without a choice is not an error.</summary>
    /// <param name="AFileName">The file.</param>
    /// <exception cref="System.Win.ComObj.EOleSysError">Windows could not show it.</exception>
    procedure OpenWith( const AFileName: string );
    /// <summary>Checks each file exists, is a full path, is on a fixed drive ( a network share, a mapped network
    /// drive and a removable drive are refused: the shell would delete there for good, on a share even reporting
    /// success ), has a Recycle Bin there and can be found by the shell.</summary>
    /// <param name="AFiles">The files.</param>
    /// <param name="AReason">Why not, naming the file.</param>
    /// <returns>True when every file can go.</returns>
    function CanRecycle( const AFiles: TArray<string>; out AReason: string ): Boolean;
    /// <summary>Sends the files to the Recycle Bin in one operation with no progress or confirmation dialogs, the shell
    /// asking only before a permanent delete ( <c>FOF_WANTNUKEWARNING</c>, not when unattended ), through a
    /// <see cref="TRecycleOnlySink"/> that cancels any permanent deletion.</summary>
    /// <param name="AFiles">The files.</param>
    /// <param name="AUnattended">True when nobody asked for it now: the shell then shows no window at all.</param>
    /// <param name="AResult">What <c>PerformOperations</c> returned.</param>
    /// <returns>The files still on disk afterwards.</returns>
    /// <exception cref="System.Win.ComObj.EOleSysError">The shell could not set the operation up.</exception>
    function Recycle( const AFiles: TArray<string>; const AUnattended: Boolean; out AResult: HRESULT ): TArray<string>;
  end;

/// <summary>Windows' <c>GetDriveType</c>, in the shape <see cref="FileActionsCore.IsOnFixedDrive"/> takes.</summary>
/// <param name="ARoot">The volume root, such as <c>C:\</c>.</param>
/// <returns>The drive type.</returns>
function WindowsDriveType( const ARoot: string ): UINT;
begin
  Result            := Winapi.Windows.GetDriveType( PChar( ARoot ) );
end;

function WindowsFileActionsShell( const AOwnerWindow: TFunc<HWND> ): IFileActionsShell;
begin
  Result            := TWindowsFileActionsShell.Create( AOwnerWindow );
end;

{ TRecycleOnlySink }

function TRecycleOnlySink.StartOperations: HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.FinishOperations( hrResult: HResult ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PreRenameItem( dwFlags: DWORD; const psiItem: IShellItem; pszNewName: LPCWSTR ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PostRenameItem( dwFlags: DWORD; const psiItem: IShellItem; pszNewName: LPCWSTR;
  hrRename: HResult; const psiNewlyCreated: IShellItem ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PreMoveItem( dwFlags: DWORD; const psiItem: IShellItem;
  const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PostMoveItem( dwFlags: DWORD; const psiItem: IShellItem;
  const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR; hrMove: HResult;
  const psiNewlyCreated: IShellItem ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PreCopyItem( dwFlags: DWORD; const psiItem: IShellItem;
  const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PostCopyItem( dwFlags: DWORD; const psiItem: IShellItem;
  const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR; hrCopy: HResult;
  const psiNewlyCreated: IShellItem ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PreDeleteItem( dwFlags: DWORD; const psiItem: IShellItem ): HResult;
begin
  if ( dwFlags and TSF_DELETE_RECYCLE_IF_POSSIBLE ) <> 0 then
    Result          := S_OK
  else
    Result          := HResultFromWin32( ERROR_CANCELLED );
end;

function TRecycleOnlySink.PostDeleteItem( dwFlags: DWORD; const psiItem: IShellItem; hrDelete: HResult;
  const psiNewlyCreated: IShellItem ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PreNewItem( dwFlags: DWORD; const psiDestinationFolder: IShellItem;
  pszNewName: LPCWSTR ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PostNewItem( dwFlags: DWORD; const psiDestinationFolder: IShellItem; pszNewName: LPCWSTR;
  pszTemplateName: LPCWSTR; dwFileAttributes: DWORD; hrNew: HResult; const psiNewItem: IShellItem ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.UpdateProgress( iWorkTotal: UINT; iWorkSoFar: UINT ): HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.ResetTimer: HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.PauseTimer: HResult;
begin
  Result            := S_OK;
end;

function TRecycleOnlySink.ResumeTimer: HResult;
begin
  Result            := S_OK;
end;

{ TWindowsFileActionsShell }

constructor TWindowsFileActionsShell.Create( const AOwnerWindow: TFunc<HWND> );
begin
  inherited Create;
  FOwnerWindow      := AOwnerWindow;
end;

function TWindowsFileActionsShell.OwnerWindow: HWND;
begin
  if Assigned( FOwnerWindow ) then
    Result          := FOwnerWindow( )
  else
    Result          := 0;
end;

procedure TWindowsFileActionsShell.CopyText( const AText: string );
begin
  Clipboard.AsText  := AText;
end;

procedure TWindowsFileActionsShell.Run( const ACommand: TShellCommand );
begin
  var Info          := Default( TShellExecuteInfo );
  Info.cbSize       := SizeOf( Info );
  // No shell error box: a failure is raised as EOSError and reported by the feature
  Info.fMask        := SEE_MASK_FLAG_NO_UI;
  Info.Wnd          := OwnerWindow;
  Info.lpVerb       := PChar( ACommand.Verb );
  Info.lpFile       := PChar( ACommand.FileName );
  if ACommand.Parameters <> '' then
    Info.lpParameters := PChar( ACommand.Parameters );
  if ACommand.Directory <> '' then
    Info.lpDirectory := PChar( ACommand.Directory );
  Info.nShow        := SW_SHOWNORMAL;
  if not ShellExecuteEx( @Info ) then
  begin
    var Error       := Winapi.Windows.GetLastError;
    // The user said No to the UAC prompt of Execute as Admin
    if Error = ERROR_CANCELLED then
      Exit;
    RaiseLastOSError( Error );
  end;
end;

procedure TWindowsFileActionsShell.OpenWith( const AFileName: string );
begin
  var Info          := Default( TOpenAsInfo );
  Info.pcszFile     := PChar( AFileName );
  Info.oaifInFlags  := OAIF_ALLOW_REGISTRATION or OAIF_EXEC;
  var Outcome       := SHOpenWithDialog( OwnerWindow, Info );
  // The user closed the chooser without picking a program
  if Outcome = HResultFromWin32( ERROR_CANCELLED ) then
    Exit;
  OleCheck( Outcome );
end;

function TWindowsFileActionsShell.CanRecycle( const AFiles: TArray<string>; out AReason: string ): Boolean;
begin
  AReason           := '';
  if Length( AFiles ) = 0 then
  begin
    AReason         := 'there is no file to delete.';
    Exit( False );
  end;
  for var FileName in AFiles do
  begin
    if not IsAbsoluteFilePath( FileName ) then
    begin
      AReason       := Format( '%s is not a full path.', [ FileName ] );
      Exit( False );
    end;
    if not FileExists( FileName ) then
    begin
      AReason       := Format( '%s is not there any more.', [ FileName ] );
      Exit( False );
    end;
    var Root        := VolumeRoot( FileName );
    // Fixed drives only: on a network, removable or other drive the shell deletes for good ( or asks ) instead
    if not IsOnFixedDrive( FileName, WindowsDriveType ) then
    begin
      AReason       := Format( '%s is not on a fixed drive ( a network share, a mapped network drive or a removable ' +
        'drive ), so it cannot go to the Recycle Bin: delete it yourself if you mean it to be gone for good.',
        [ FileName ] );
      Exit( False );
    end;
    var BinInfo     := Default( TSHQueryRBInfo );
    BinInfo.cbSize  := SizeOf( BinInfo );
    if Failed( SHQueryRecycleBin( PChar( Root ), @BinInfo ) ) then
    begin
      AReason       := Format( '%s has no Recycle Bin, so %s cannot go there: delete it yourself if you mean it to be '
        + 'gone for good.', [ Root, FileName ] );
      Exit( False );
    end;
    var Item        : IShellItem;
    var Found       := SHCreateItemFromParsingName( PChar( FileName ), nil, IID_IShellItem, Item );
    if Failed( Found ) then
    begin
      AReason       := Format( 'Windows cannot find %s to delete it (%s, $%.8x).', [ FileName,
        SysErrorMessage( Cardinal( Found ) ), Cardinal( Found ) ] );
      Exit( False );
    end;
  end;
  Result            := True;
end;

function TWindowsFileActionsShell.Recycle( const AFiles: TArray<string>; const AUnattended: Boolean;
  out AResult: HRESULT ): TArray<string>;
begin
  var Operation     : IFileOperation;
  OleCheck( CoCreateInstance( CLSID_FileOperation, nil, CLSCTX_ALL, IID_IFileOperation, Operation ) );
  // Attended, two backstops against a permanent delete: FOF_WANTNUKEWARNING makes the shell ask before destroying a file it
  // cannot recycle ( it overrides FOF_NOCONFIRMATION for that question only ), and the sink cancels such a deletion
  // anyway.  FOF_SILENT and FOF_NOCONFIRMATION keep the ordinary progress and "are you sure" dialogs away: the user
  // has confirmed already
  var Flags         : DWORD := FOF_ALLOWUNDO or FOFX_RECYCLEONDELETE or FOF_NOCONFIRMATION or FOF_SILENT;
  // Unattended ( File Cleaner, inside a save ) no window may come up, not even for a file in use: the sink alone guards
  if AUnattended then
    Flags           := Flags or FOF_NOERRORUI
  else
    Flags           := Flags or FOF_WANTNUKEWARNING;
  OleCheck( Operation.SetOperationFlags( Flags ) );
  var Owner         := OwnerWindow;
  if Owner <> 0 then
    OleCheck( Operation.SetOwnerWindow( Owner ) );
  var Sink          : IFileOperationProgressSink := TRecycleOnlySink.Create;
  for var FileName in AFiles do
  begin
    var Item        : IShellItem;
    // A file the shell cannot find now is left out: it is reported below as still on disk, if it is
    if Succeeded( SHCreateItemFromParsingName( PChar( FileName ), nil, IID_IShellItem, Item ) ) then
      OleCheck( Operation.DeleteItem( Item, Sink ) );
  end;
  // A cancelled item, or a file open in another program, makes the operation report a failure or an abort; what is
  // still on disk is the answer either way, and the result goes with it to the user
  AResult           := Operation.PerformOperations;
  Result            := nil;
  for var FileName in AFiles do
    if FileExists( FileName ) then
      Result        := Result + [ FileName ];
end;

end.
