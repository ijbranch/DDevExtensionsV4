/// <summary>
/// Replaces Delphi's built-in per-file CheckFileDates dialog with a single multi-file dialog
/// that lists every externally modified module, lets the user pick which to reload, exposes a
/// "Diff" button for any installed diff tool (Beyond Compare, TortoiseSVN/Git/Hg) and supports
/// "Show in Explorer". The dialog also handles re-entrance: if more files change while the
/// dialog is already shown, the new modules are appended to the existing list.
/// </summary>
unit FrmReloadFiles;

{
  Replaces Delphi's CheckFileDates() function by a version that collects the changed files and
  shows one dialog for all files. This dialog has the following features:
    - Checkboxes to select which files should be reloaded
    - If a diff tool (Beyond Compare, TortoiseSVN (TMerge), TortoiseGIT (TMerge), TortoiseHG (kdiff3)
      is installed the context menu shows "Diff <filename>" items and at the bottom a combobox for
      the file editors and "Diff" button become visible.
    - The context menu allows to select/deselect items
    - With the "Show in Explorer" context menu item the main file can be opened in the Windows Explorer
    - If the user switches to another application makes changes further files and switches back to
      the IDE, the already opened ReloadFiles form will be updated with the "new" modules.
}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants, System.Classes, System.Contnrs, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs,
  FrmBase,
  Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ImgList, Vcl.Menus, ToolsAPI,
  DocModuleHandler, Vcl.Buttons;

const
  /// <summary>Posted to the form whenever the list-view selection changes; updates Diff controls.</summary>
  WM_LISTVIEWSELCHANGED = WM_USER + 1;

type
  /// <summary>
  /// Modal dialog presented in place of Delphi's per-file reload prompt. Owns the list of
  /// externally-changed modules and orchestrates reloading and optional diffing.
  /// </summary>
  TFormReloadFiles = class( TFormBase )
    /// <summary>Hosts the OK/Cancel/Diff buttons at the bottom of the dialog.</summary>
    PanelButtons: TPanel;
    /// <summary>Divider bevel between the list and the button panel.</summary>
    bvlDivider: TBevel;
    /// <summary>OK / Reload button.</summary>
    btnOk: TBitBtn;
    /// <summary>Cancel button.</summary>
    btnCancel: TBitBtn;
    /// <summary>Inner button panel.</summary>
    pnlButtons: TPanel;
    /// <summary>List of changed modules grouped by Project / Unit / Form.</summary>
    ListViewModules: TListView;
    /// <summary>Image list providing the modified-file glyph.</summary>
    ImageListModules: TImageList;
    /// <summary>Pop-up menu shown over the list view.</summary>
    PopupMenuModules: TPopupMenu;
    /// <summary>"Select only modified files" menu item.</summary>
    mniSelectOnlyModifiedFiles: TMenuItem;
    /// <summary>"Invert selection" menu item.</summary>
    mniInvertSelection: TMenuItem;
    /// <summary>"Deselect all" menu item.</summary>
    mniDeselectAll: TMenuItem;
    /// <summary>"Select all" menu item.</summary>
    mniSelectAll: TMenuItem;
    /// <summary>"Select only unmodified files" menu item.</summary>
    mniSelectOnlyUnmodifiedField: TMenuItem;
    /// <summary>Combo box listing the editors of the selected module that can be diffed.</summary>
    ComboBoxDiff: TComboBox;
    /// <summary>Launches the diff tool for the editor selected in ComboBoxDiff.</summary>
    btnDiff: TBitBtn;
    /// <summary>Separator menu item.</summary>
    N1: TMenuItem;
    /// <summary>"Show in Explorer" menu item.</summary>
    mniShowInExplorer: TMenuItem;
    /// <summary>Pop-up menu used for "Diff &lt;filename&gt;" entries on a multi-editor module.</summary>
    PopupMenuDiff: TPopupMenu;
    /// <summary>Handles the five selection-changing menu items (all, none, invert, only modified, only unmodified) by comparing Sender.</summary>
    /// <param name="Sender">The selection menu item that was clicked; it decides which rows change.</param>
    procedure mniDeselectAllClick( Sender: TObject );
    /// <summary>Pre-populates the diff sub-items before the modules pop-up appears.</summary>
    /// <param name="Sender">The modules pop-up menu.</param>
    procedure PopupMenuModulesPopup( Sender: TObject );
    /// <summary>Localises captions, hooks the list-view window proc and probes installed diff tools.</summary>
    /// <param name="Sender">The form.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Posts WM_LISTVIEWSELCHANGED to refresh the diff controls.</summary>
    /// <param name="Sender">The modules list view.</param>
    /// <param name="Item">The item whose selection changed.</param>
    /// <param name="Selected">True if Item became selected.</param>
    procedure ListViewModulesSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
    /// <summary>OnResize handler that fits the Path column to the new width.</summary>
    /// <param name="Sender">The list.</param>
    procedure ListViewModulesResize( Sender: TObject );
    /// <summary>Spawns the configured diff tool against the selected editor's content.</summary>
    /// <param name="Sender">The Diff button.</param>
    procedure btnDiffClick( Sender: TObject );
    /// <summary>Opens Windows Explorer with the selected file pre-selected.</summary>
    /// <param name="Sender">The Show in Explorer menu item.</param>
    procedure mniShowInExplorerClick( Sender: TObject );
    /// <summary>Asks before a Reload that would discard unsaved changes.</summary>
    /// <param name="Sender">The form.</param>
    /// <param name="CanClose">Set to False when the user keeps them: the dialog stays open.</param>
    procedure FormCloseQuery( Sender: TObject; var CanClose: Boolean );
    /// <summary>Greys out the row caption for modules that cannot be reloaded.</summary>
    /// <param name="Sender">The modules list view.</param>
    /// <param name="Item">The row being drawn.</param>
    /// <param name="State">The row's draw state.</param>
    /// <param name="DefaultDraw">Left True so the list view still draws the row.</param>
    procedure ListViewModulesCustomDrawItem( Sender: TCustomListView; Item: TListItem;
      State: TCustomDrawState; var DefaultDraw: Boolean );
  private
    /// <summary>List-view group used for project files (.dproj/.dpr/...).</summary>
    FProjectGroup: TListGroup;
    /// <summary>List-view group used for plain unit files.</summary>
    FUnitGroup: TListGroup;
    /// <summary>List-view group used for form files.</summary>
    FFormGroup: TListGroup;
    /// <summary>List of TDocModule items currently shown in the dialog.</summary>
    FModules: TList;
    /// <summary>List of TDocModule items the IDE says cannot be reloaded.</summary>
    FCannotReloadModules: TList;
    /// <summary>Diff command line. Supports the macros %base %mine %basename %minename.</summary>
    FDiffer: string; // support macros %base %mine %basename %minename
    /// <summary>Original WindowProc for ListViewModules; preserved while we override it.</summary>
    FListViewWindowProc: TWndMethod;

    /// <summary>Reloads each module that the user left checked, collecting any failures into a single dialog.</summary>
    /// <param name="Modules">List of TDocModule items to reload.</param>
    class procedure ReloadFiles( Modules: TList ); static;
    /// <summary>Appends one TDocModule to the list view in the appropriate group.</summary>
    /// <param name="AModule">The module to add.</param>
    procedure AddModuleListItem( AModule: TDocModule );
    /// <summary>Appends every module from the supplied list, deduplicating against FModules.</summary>
    /// <param name="AModules">List of TDocModule items to add.</param>
    procedure AddModules( AModules: TList );
    /// <summary>OnClick for dynamically created "Diff &lt;filename&gt;" menu items.</summary>
    /// <param name="Sender">The TFileEditorMenuItem clicked; it carries the editor to diff.</param>
    procedure DiffMenuItemClick( Sender: TObject );
    /// <summary>Writes the editor's in-memory contents to a temp file and launches the diff tool.</summary>
    /// <param name="Editor">The IOTAEditor whose content should be diffed against disk.</param>
    procedure DiffEditor( Editor: IOTAEditor );
    /// <summary>Updates the Diff combo box and button based on the current selection.</summary>
    /// <param name="Msg">The posted WM_LISTVIEWSELCHANGED message.</param>
    procedure WMListViewSelChanged( var Msg: TMessage ); message WM_LISTVIEWSELCHANGED;
    /// <summary>Subclass replacement for ListViewModules.WindowProc; intercepts double-clicks.</summary>
    /// <param name="Msg">The window message sent to the list view.</param>
    procedure ListViewWndProc( var Msg: TMessage );
    /// <summary>Makes the Path column as wide as the rest of the list, or as its longest path when that is wider, so there
    /// is a horizontal scroll bar only when a path does not fit.</summary>
    procedure FitPathColumn;
    /// <summary>Handles a double-click on a list item by triggering Diff or its sub-menu.</summary>
    /// <param name="Item">The list item that was double-clicked.</param>
    procedure ListItemDblClick( Item: TListItem );
    /// <summary>Builds the list of "Diff &lt;filename&gt;" entries for the supplied pop-up menu.</summary>
    /// <param name="ADocModule">The module whose editors get a Diff entry.</param>
    /// <param name="APopupMenu">The pop-up menu that receives the entries.</param>
    procedure AddDiffPopupItems( ADocModule: TDocModule; APopupMenu: TPopupMenu );
  protected
    /// <summary>Fits the Path column once the window has its size.</summary>
    procedure DoShow; override;
  public
    /// <summary>Shows the dialog modally and returns True if the user accepted the reload.</summary>
    /// <param name="AModules">The modules to display; filtered in-place to those still ticked on OK.</param>
    /// <returns>True if the user clicked OK; False on Cancel or on re-entrant invocation.</returns>
    function ShowDialog( AModules: TList ): Boolean;
  end;

/// <summary>
/// Plug-in entry point. Installs the CheckFileDates hook on initialisation and restores the
/// original IDE function on shutdown.
/// </summary>
/// <param name="Unload">False during plug-in initialisation, True during plug-in shutdown.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Hooking, IDEHooks, System.StrUtils, Winapi.ActiveX, System.Win.Registry, System.Win.ComObj, IDEUtils, Winapi.ShellAPI, AppConsts,
  Vcl.Consts, Winapi.CommCtrl, ToolsAPIHelpers, DfmPasConsistencyCore, FileActionsCore, FileActionsShell,
  ReloadFilesCore;

{$R *.dfm}

type
  TFileEditorMenuItem = class( TMenuItem )
  private
    FEditor: IOTAEditor;
  public
    property Editor: IOTAEditor read FEditor write FEditor;
  end;

const
  /// <summary>The list's sub-items, after the file name.</summary>
  cSubItemForm      = 0;
  cSubItemStatus    = 1;
  cSubItemPath      = 2;

var
  /// <summary>The editor copies handed to diff tools, deleted when the plug-in unloads.  Not when the tool's process
  /// ends: one that hands its files to a copy already running ends before that copy has read them.</summary>
  DiffTempFiles     : TStringList;
  ReloadFileForm    : TFormReloadFiles;

{$IFNDEF CPUX64}
var
  OrgCallCheckFileDates: procedure( NoPrompt: Boolean );

procedure Docmodul_CheckFileDates( NoPrompt: Boolean );
  external coreide_bpl name '@Docmodul@CheckFileDates$qqro';
{$ENDIF CPUX64}

/// <summary>Whether the IDE still has a module: it can close one while the dialog is open, or while another is being
/// reloaded, and the pointer kept here is then to freed memory.</summary>
/// <param name="Module">The module; only its address is looked at.</param>
/// <returns>True when it is safe to use.</returns>
function ModuleIsOpen( Module: TDocModule ): Boolean;
begin
  Result            := ( ModuleListP^ <> nil ) and ( ModuleListP^.IndexOf( Module ) >= 0 );
end;

/// <summary>The ToolsAPI side of a module.</summary>
/// <param name="Module">The module; it may have been closed.</param>
/// <param name="OTAModule">Its interface.</param>
/// <returns>False when it has been closed or has none.</returns>
function GetOTAModule( Module: TDocModule; out OTAModule: IOTAModule ): Boolean;
begin
  Result            := ModuleIsOpen( Module ) and Supports( Module.GetCodeIDocModule, IOTAModule, OTAModule );
end;

/// <summary>Lets the user choose which of the modules to reload.</summary>
/// <param name="Modules">The modules; those not to be reloaded are taken out.</param>
/// <returns>False when the user cancelled.</returns>
function AskWhichToReload( Modules: TList ): Boolean;
begin
  var Form          := TFormReloadFiles.Create( nil );
  try
    Result          := Form.ShowDialog( Modules );
  finally
    Form.Free;
  end;
end;

/// <summary>The IDE's option to ask before it reloads a file that has no unsaved changes.</summary>
/// <returns>True also when the IDE gives no value: asking is the safe side.</returns>
function AsksForUnmodified: Boolean;
begin
  var vValue: Variant := ( BorlandIDEServices as IOTAServices ).GetEnvironmentOptions.Values[ 'AskToReloadModifiedFiles' ];
  Result            := VarIsClear( vValue ) or VarIsNull( vValue ) or Boolean( vValue );
end;

/// <summary>What happens to a module whose file has changed on disk.</summary>
/// <param name="Module">The module; it must be open.</param>
/// <param name="NoPrompt">The IDE asks for no question.</param>
/// <param name="AskForUnmodified">The IDE's option, see <c>AsksForUnmodified</c>.</param>
/// <returns>The choice.</returns>
function ChoiceFor( Module: TDocModule; NoPrompt, AskForUnmodified: Boolean ): TReloadChoice;
begin
  var bCanReload    := False;
  var bModified     := True; // when the IDE fails here, the user is asked
  var bDependents   := True; // when the IDE fails here, the window lists the file as one that cannot be reloaded
  try
    bCanReload      := Module.CanReloadFile;
    if not bCanReload then
    begin
      var oDependents := TList.Create;
      try
        Module.GetDependentModules( oDependents );
        bDependents := oDependents.Count > 0;
      finally
        oDependents.Free;
      end;
    end;
    bModified       := Module.IsModified;
  except
    // Every class: the calls are the IDE's, and so are its exceptions
    on E: Exception do
      OutputDebugString( PChar( 'DDevExtensions ReloadFiles: ' + E.ClassName + ': ' + E.Message ) );
  end;
  Result            := ChooseReload( bCanReload, bDependents, bModified, NoPrompt, AskForUnmodified );
end;

procedure CheckFileDates( NoPrompt: Boolean );
var
  I                 : Integer;
  Modules           : TList;
  Module            : TDocModule;
  ReloadModules     : TList;
  AskModules        : TList;
begin
  Modules           := ModuleListP^;
  if ( Modules = nil ) or ( Modules.Count = 0 ) then
    Exit;

  try
    ReloadModules   := TList.Create;
    try
      for I := 0 to Modules.Count - 1 do
      begin
        Module      := Modules[ I ];
        if Module.CheckFileDate then
          ReloadModules.Add( Module );
      end;

      if ReloadModules.Count = 0 then
        Exit;

      var bAskForUnmodified := AsksForUnmodified;
      AskModules    := TList.Create;
      try
        for I := ReloadModules.Count - 1 downto 0 do
        begin
          var eChoice := ChoiceFor( ReloadModules[ I ], NoPrompt, bAskForUnmodified );
          if eChoice = rcAsk then
            AskModules.Insert( 0, ReloadModules[ I ] );
          if eChoice <> rcReload then
            ReloadModules.Delete( I );
        end;
        if ( AskModules.Count > 0 ) and AskWhichToReload( AskModules ) then
          ReloadModules.Assign( AskModules, laOr );
      finally
        AskModules.Free;
      end;

      if ReloadModules.Count > 0 then
        TFormReloadFiles.ReloadFiles( ReloadModules );
    finally
      ReloadModules.Free;
    end;
  except
    on E: Exception do
    begin
      // This is a hooked IDE function: handle (do not re-raise into the IDE), but
      // pass the actual exception and log it so silent failures are diagnosable.
      OutputDebugString( PChar( 'FrmReloadFiles.CheckFileDates: ' + E.ClassName + ': ' + E.Message ) );
      if Assigned( ApplicationHandleException ) then
        ApplicationHandleException( E )
      else
        Application.HandleException( E );
    end;
  end;
end;

procedure InitPlugin( Unload: Boolean );
begin
  // On Win64 nothing is replaced: InitDocModuleHandler answers False there
{$IFNDEF CPUX64}
  if not Unload then
  begin
    OrgCallCheckFileDates := nil;
    if InitDocModuleHandler then
    begin
      @OrgCallCheckFileDates := RedirectOrgCall( @Docmodul_CheckFileDates, @CheckFileDates );
    end;
  end
  else
  begin
    RestoreOrgCall( @Docmodul_CheckFileDates, @OrgCallCheckFileDates );
  end;
{$ENDIF CPUX64}
end;

{ TFormReloadFiles }

procedure TFormReloadFiles.mniDeselectAllClick( Sender: TObject );

  function IsChecked( Module: TDocModule; Checked: Boolean ): Boolean;
  begin
    if Sender = mniDeselectAll then
      Result        := False
    else if Sender = mniSelectAll then
      Result        := True
    else if Sender = mniInvertSelection then
      Result        := not Checked
    else if Sender = mniSelectOnlyUnmodifiedField then
      Result        := ModuleIsOpen( Module ) and not Module.IsModified
    else if Sender = mniSelectOnlyModifiedFiles then
      Result        := ModuleIsOpen( Module ) and Module.IsModified
    else
      Result        := False;
  end;

var
  I                 : Integer;
begin
  ListViewModules.Items.BeginUpdate;
  try
    for I := 0 to ListViewModules.Items.Count - 1 do
      ListViewModules.Items[ I ].Checked := IsChecked( ListViewModules.Items[ I ].Data, ListViewModules.Items[ I ].Checked );
  finally
    ListViewModules.Items.EndUpdate;
  end;
end;

procedure TFormReloadFiles.mniShowInExplorerClick( Sender: TObject );
begin
  if ListViewModules.Selected = nil then
    Exit;
  var Item          := ListViewModules.Selected;
  var FileName      := Item.Caption;
  if Item.SubItems[ cSubItemPath ] <> '' then
    FileName        := IncludeTrailingPathDelimiter( Item.SubItems[ cSubItemPath ] ) + FileName;
  // A module with no file on a full path ( a new unit never saved ): no folder to open, said as the old code did
  if not IsAbsoluteFilePath( FileName ) or ( ExtractFileDir( FileName ) = '' ) then
  begin
    MessageDlg( 'Could not open Explorer for: ' + FileName + ' ( it has no folder on disk )', mtError, [ mbOK ], 0 );
    Exit;
  end;
  var OwnerWindow   := Handle;
  // File Actions' Open Containing Folder ( 4.7.4, the Overlaps rule ): one way to open Explorer at a file
  var Shell         := WindowsFileActionsShell(
    function: HWND
    begin
      Result        := OwnerWindow;
    end );
  try
    Shell.Run( OpenContainingFolderCommand( TFileActionsTarget.Make( ftkFile, FileName ) ) );
  except
    on E: EOSError do
      MessageDlg( Format( 'Could not open Explorer at %s: %s ( Windows error %d )', [ FileName, E.Message,
        E.ErrorCode ] ), mtError, [ mbOK ], 0 );
    // A path holding a double quote, which cannot be passed to Explorer safely
    on E: EArgumentException do
      MessageDlg( Format( 'Could not open Explorer at %s: %s ( %s )', [ FileName, E.Message, E.ClassName ] ), mtError,
        [ mbOK ], 0 );
  end;
end;

procedure TFormReloadFiles.DiffMenuItemClick( Sender: TObject );
begin
  if Sender is TFileEditorMenuItem then
    DiffEditor( TFileEditorMenuItem( Sender ).Editor );
end;

procedure TFormReloadFiles.btnDiffClick( Sender: TObject );
var
  Msg               : TMsg;
  Module            : IOTAModule;
  Index             : Integer;
begin
  // Don't let the user click on the button if it isn't possible (anymore)
  while PeekMessage( Msg, Handle, WM_LISTVIEWSELCHANGED, WM_LISTVIEWSELCHANGED, PM_REMOVE ) do
  begin
    TranslateMessage( Msg );
    DispatchMessage( Msg );
  end;

  if btnDiff.Enabled and ( ComboBoxDiff.ItemIndex <> -1 ) and ( ListViewModules.SelCount = 1 ) then
  begin
    Index           := NativeInt( ComboBoxDiff.Items.Objects[ ComboBoxDiff.ItemIndex ] );
    Module          := nil;
    if GetOTAModule( ListViewModules.Selected.Data, Module ) then
    begin
      if ( Index >= 0 ) and ( Index < Module.ModuleFileCount ) then
        DiffEditor( Module.ModuleFileEditors[ Index ] );
    end;
  end;
end;

procedure TFormReloadFiles.DiffEditor( Editor: IOTAEditor );
const
  ShareFlags        : DWORD = FILE_SHARE_READ or FILE_SHARE_DELETE or FILE_SHARE_WRITE;
var
  FormEditor        : IOTAFormEditor;
  SourceEditor      : IOTASourceEditor;
  FileStream        : THandleStream;
  FileHandle        : THandle;
  TempFileName      : string;
  ProcessInfo       : TProcessInformation;
  StartupInfo       : TStartupInfo;
  CmdLine           : string;
  Data              : TBytes;
  FormStream        : IStream;
begin
  { Nothing on disk yet ( a new unit never saved ): there is nothing to compare with. }
  if not FileExists( Editor.FileName ) then
  begin
    ShowMessage( Format( '%s has not been saved yet, so there is no file on disk to compare it with.',
      [ ExtractFileName( Editor.FileName ) ] ) );
    Exit;
  end;

  TempFileName      := '';
  try
    TempFileName    := GetTempName( ExtractFileName( Editor.FileName ) );
    FileHandle      := CreateFile( PChar( TempFileName ), GENERIC_WRITE, ShareFlags,
      nil, CREATE_ALWAYS, FILE_ATTRIBUTE_TEMPORARY {or FILE_FLAG_DELETE_ON_CLOSE}, 0 );
    if FileHandle = INVALID_HANDLE_VALUE then
      RaiseLastOSError;
    try
      // Write editor content to the temp file
      FileStream    := THandleStream.Create( FileHandle );
      try
        if Supports( Editor, IOTAFormEditor, FormEditor ) then
        begin
          { The designer gives a binary form resource; the file on disk is text, so convert it, or the
            diff shows nothing readable. }
          var oResource := TMemoryStream.Create;
          try
            FormStream := TStreamAdapter.Create( oResource );
            FormEditor.GetFormResource( FormStream );
            FormStream := nil;
            SetLength( Data, oResource.Size );
            if oResource.Size > 0 then
              Move( oResource.Memory^, Data[ 0 ], oResource.Size );
          finally
            oResource.Free;
          end;
          try
            Data    := TEncoding.UTF8.GetBytes( DfmBytesToText( Data ) );
          except
            on E: EParserError do
            begin
              ShowMessage( 'The form could not be converted to text for the diff: ' + E.Message );
              Exit;
            end;
            on E: EFilerError do // EReadError, and EInvalidImage for a resource header it rejects
            begin
              ShowMessage( 'The form could not be converted to text for the diff: ' + E.Message );
              Exit;
            end;
          end;
          if Data <> nil then
            FileStream.WriteBuffer( Data, Length( Data ) );
        end
        else if Supports( Editor, IOTASourceEditor, SourceEditor ) then
        begin
          // In the encoding of the file on disk, or a diff tool shows every accented letter as changed
          var DiskFile := TFileStream.Create( Editor.FileName, fmOpenRead or fmShareDenyNone );
          try
            SetLength( Data, DiskFile.Size );
            DiskFile.ReadBuffer( Data, Length( Data ) );
          finally
            DiskFile.Free;
          end;
          Data      := EncodeLikeDisk( GetEditorSource( SourceEditor ), Data );
          FileStream.WriteBuffer( Data, Length( Data ) );
        end
        else
        begin
          // Neither a form nor a source editor (e.g. a binary/.res editor):
          // don't launch the diff tool against an empty base file.
          ShowMessage( 'Cannot diff this editor - it is not a form or source editor.' );
          Exit;
        end;
      finally
        FileStream.Free;
      end;
    finally
      CloseHandle( FileHandle );
    end;

    CmdLine         := FDiffer;
    CmdLine         := StringReplace( CmdLine, '%basename', 'Editor', [ rfReplaceAll, rfIgnoreCase ] );
    CmdLine         := StringReplace( CmdLine, '%minename', AnsiQuotedStr( ExtractFileName( Editor.FileName ), '"' ), [ rfReplaceAll, rfIgnoreCase ] );
    CmdLine         := StringReplace( CmdLine, '%base', AnsiQuotedStr( TempFileName, '"' ), [ rfReplaceAll, rfIgnoreCase ] );
    CmdLine         := StringReplace( CmdLine, '%mine', AnsiQuotedStr( Editor.FileName, '"' ), [ rfReplaceAll, rfIgnoreCase ] );

    FillChar( StartupInfo, SizeOf( StartupInfo ), 0 );
    StartupInfo.cb  := SizeOf( StartupInfo );

    if CreateProcess( nil, PChar( CmdLine ), nil, nil, False, CREATE_DEFAULT_ERROR_MODE, nil, nil, StartupInfo, ProcessInfo ) then
    begin
      CloseHandle( ProcessInfo.hThread );
      CloseHandle( ProcessInfo.hProcess );
      DiffTempFiles.Add( TempFileName );
      TempFileName  := ''; // the diff tool's now
    end
    else
      // Present a contextual message rather than a raw OS error dialog.
      ShowMessage( 'Could not launch the diff tool:'#13#10 + FDiffer + #13#10 + SysErrorMessage( GetLastError ) );
  finally
    if TempFileName <> '' then
      DeleteFile( TempFileName );
  end;
end;

function ReadRegString( RootKey: HKEY; const Key: string; Value: string ): string;
var
  Reg               : TRegistry;
begin
  Result            := '';
  try
    Reg             := TRegistry.Create;
    try
      Reg.RootKey   := RootKey;
      if Reg.OpenKeyReadOnly( Key ) then
      begin
        if Reg.ValueExists( Value ) then
          Result    := Reg.ReadString( Value );
        Reg.CloseKey;
      end;

      if Result = '' then
      begin
        Reg.RootKey := RootKey;
        Reg.Access  := KEY_WOW64_64KEY; // the 32-bit IDE reads the 32-bit view first
        if Reg.OpenKeyReadOnly( Key ) then
        begin
          if Reg.ValueExists( Value ) then
            Result  := Reg.ReadString( Value );
          Reg.CloseKey;
        end;
      end;
    finally
      Reg.Free;
    end;
  except
    on ERegistryException do
      Result        := ''; // the value is there but is not text
  end;
end;

procedure TFormReloadFiles.FormCreate( Sender: TObject );
begin
  inherited;
  Caption           := sReloadChangedFilesCaption;
  btnCancel.Caption := SCancelButton;
  btnOk.Caption     := sReloadButton;

  mniSelectOnlyModifiedFiles.Caption := sReloadSelectOnlyModifiedFiles;
  mniSelectOnlyUnmodifiedField.Caption := sReloadSelectOnlyUnmodifiedField;
  mniSelectAll.Caption := sReloadSelectAll;
  mniDeselectAll.Caption := sReloadDeselectAll;
  mniInvertSelection.Caption := sReloadInvertSelection;
  mniShowInExplorer.Caption := sReloadShowInExplorer;

  ListViewModules.Columns[ 0 ].Caption := sLVColumn_File;
  ListViewModules.Columns[ cSubItemPath + 1 ].Caption := sLVColumn_Path;

  FListViewWindowProc := ListViewModules.WindowProc;
  ListViewModules.WindowProc := ListViewWndProc;

  if FDiffer = '' then
  begin
    // Beyond Compare
    FDiffer         := ReadRegString( HKEY_LOCAL_MACHINE, 'Software\Scooter Software\Beyond Compare', 'ExePath' );
    if ( FDiffer = '' ) or not FileExists( FDiffer ) then
    begin
      FDiffer       := ReadRegString( HKEY_CURRENT_USER, 'Software\Scooter Software\Beyond Compare', 'ExePath' );
      if ( FDiffer = '' ) or not FileExists( FDiffer ) then
        FDiffer     := '';
    end;

    if FDiffer <> '' then
      FDiffer       := '"' + FDiffer + '" %base %mine /title1=%basename /title2=%minename'
  end;

  if FDiffer = '' then
  begin
    // Beyond Compare Lite (BDS Edition)
    FDiffer         := ExtractFilePath( ParamStr( 0 ) ) + 'BCompareLite.exe';
    if FileExists( FDiffer ) then
      FDiffer       := '"' + FDiffer + '" %base %mine /title1=%basename /title2=%minename'
    else
      FDiffer       := '';
  end;

  if FDiffer = '' then
  begin
    // TortoiseSVN
    FDiffer         := ReadRegString( HKEY_CURRENT_USER, 'Software\TortoiseSVN', 'Diff' );
    if ( FDiffer = '' ) or StartsStr( '#', FDiffer ) then
    begin
      FDiffer       := ReadRegString( HKEY_LOCAL_MACHINE, 'Software\TortoiseSVN', 'TMergePath' );
      if not FileExists( FDiffer ) then
        FDiffer     := '';
      if FDiffer <> '' then
        FDiffer     := '"' + FDiffer + '" /base:%base /mine:%mine /basename:%basename /minename:%minename';
    end;
  end;

  if FDiffer = '' then
  begin
    // TortoiseGIT
    FDiffer         := ReadRegString( HKEY_CURRENT_USER, 'Software\TortoiseGIT', 'Diff' );
    if ( FDiffer = '' ) or StartsStr( '#', FDiffer ) then
    begin
      FDiffer       := ReadRegString( HKEY_LOCAL_MACHINE, 'Software\TortoiseGIT', 'TMergePath' );
      if not FileExists( FDiffer ) then
        FDiffer     := '';
      if FDiffer <> '' then
        FDiffer     := '"' + FDiffer + '" /base:%base /mine:%mine /basename:%basename /minename:%minename';
    end;
  end;

  if FDiffer = '' then
  begin
    // TortoiseHG
    FDiffer         := ReadRegString( HKEY_CURRENT_USER, 'Software\TortoiseHg', '' );
    if ( FDiffer <> '' ) then
    begin
      if FileExists( FDiffer + '\kdiff3.exe' ) then
        FDiffer     := '"' + FDiffer + '\kdiff3.exe" %base %mine'
      else
        FDiffer     := '';
    end;
  end;

  btnDiff.Visible   := FDiffer <> '';
  ComboBoxDiff.Visible := FDiffer <> '';
end;

procedure TFormReloadFiles.WMListViewSelChanged( var Msg: TMessage );
var
  I                 : Integer;
  Module            : IOTAModule;
begin
  if ListViewModules.SelCount <> 1 then
  begin
    btnDiff.Enabled := False;
    ComboBoxDiff.Enabled := False;
    ComboBoxDiff.Items.Clear;
  end
  else
  begin
    ComboBoxDiff.Items.BeginUpdate;
    try
      ComboBoxDiff.Items.Clear;
      Module        := nil;
      if GetOTAModule( ListViewModules.Selected.Data, Module ) then
      begin
        for I := 0 to Module.ModuleFileCount - 1 do
          if Supports( Module.ModuleFileEditors[ I ], IOTASourceEditor ) or Supports( Module.ModuleFileEditors[ I ], IOTAFormEditor ) then
            ComboBoxDiff.Items.AddObject( ExtractFileName( Module.ModuleFileEditors[ I ].FileName ), TObject( I ) );
      end;
    finally
      ComboBoxDiff.Items.EndUpdate;
      if ComboBoxDiff.Items.Count > 0 then
        ComboBoxDiff.ItemIndex := 0;
    end;
    btnDiff.Enabled := ComboBoxDiff.Items.Count > 0;
    ComboBoxDiff.Enabled := btnDiff.Enabled;
  end;
end;

procedure TFormReloadFiles.ListViewModulesCustomDrawItem( Sender: TCustomListView; Item: TListItem;
  State: TCustomDrawState; var DefaultDraw: Boolean );
begin
  if ( cdsSelected not in State ) and ( FCannotReloadModules.IndexOf( Item.Data ) <> -1 ) then
    Sender.Canvas.Font.Color := clGrayText;
  DefaultDraw       := True;
end;

procedure TFormReloadFiles.ListViewModulesSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
var
  Msg               : TMsg;
begin
  if FDiffer <> '' then
  begin
    PeekMessage( Msg, Handle, WM_LISTVIEWSELCHANGED, WM_LISTVIEWSELCHANGED, PM_REMOVE or PM_NOYIELD );
    PostMessage( Handle, WM_LISTVIEWSELCHANGED, 0, 0 );
  end;
end;

procedure TFormReloadFiles.FitPathColumn;
begin
  // Sent directly: TListColumn.Width ignores the value when it was the last one set
  if ListViewModules.HandleAllocated then
    ListView_SetColumnWidth( ListViewModules.Handle, cSubItemPath + 1, LVSCW_AUTOSIZE_USEHEADER );
end;

procedure TFormReloadFiles.ListViewModulesResize( Sender: TObject );
begin
  FitPathColumn;
end;

procedure TFormReloadFiles.DoShow;
begin
  inherited DoShow;
  FitPathColumn;
end;

procedure TFormReloadFiles.ListViewWndProc( var Msg: TMessage );
var
  HitTestInfo       : TLVHitTestInfo;
begin
  FListViewWindowProc( Msg );
  if Msg.Msg = CN_NOTIFY then
  begin
    case TWMNotify( Msg ).NMHdr^.code of
      NM_DBLCLK:
        begin
          HitTestInfo.iItem := PNMListView( TWMNotify( Msg ).NMHdr )^.iItem;
          if HitTestInfo.iItem = -1 then
          begin
            HitTestInfo.pt := PNMListView( TWMNotify( Msg ).NMHdr )^.ptAction;
            ListView_SubItemHitTest( ListViewModules.Handle, @HitTestInfo );
          end;
          if HitTestInfo.iItem <> -1 then
            ListItemDblClick( ListViewModules.Items[ HitTestInfo.iItem ] );
        end;
    end;
  end;
end;

procedure TFormReloadFiles.ListItemDblClick( Item: TListItem );
var
  Pt                : TPoint;
  Module            : IOTAModule;
begin
  if ( FDiffer <> '' ) and ( Item <> nil ) then
  begin
    if GetOTAModule( Item.Data, Module ) then
    begin
      if Module.ModuleFileCount = 1 then
        DiffEditor( Module.ModuleFileEditors[ 0 ] )
      else
      begin
        if GetCursorPos( Pt ) then
        begin
          AddDiffPopupItems( TDocModule( Item.Data ), PopupMenuDiff );
          PopupMenuDiff.Popup( Pt.X, Pt.Y );
        end;
      end;
    end;
  end;
end;

procedure TFormReloadFiles.AddDiffPopupItems( ADocModule: TDocModule; APopupMenu: TPopupMenu );
var
  Module            : IOTAModule;
  I, MenuIndex      : Integer;
  MenuItem          : TFileEditorMenuItem;
  WasEmpty          : Boolean;
begin
  if APopupMenu <> nil then
  begin
    // clean up menu items from last call
    for I := APopupMenu.Items.Count - 1 downto 0 do
      if APopupMenu.Items[ I ] is TFileEditorMenuItem then
        APopupMenu.Items[ I ].Free;

    WasEmpty        := APopupMenu.Items.Count = 0;
    if ( FDiffer <> '' ) and ( ADocModule <> nil ) then
    begin
      if GetOTAModule( ADocModule, Module ) then
      begin
        MenuIndex   := 0;
        for I := 0 to Module.ModuleFileCount - 1 do
        begin
          if Supports( Module.ModuleFileEditors[ I ], IOTASourceEditor ) or Supports( Module.ModuleFileEditors[ I ], IOTAFormEditor ) then
          begin
            MenuItem := TFileEditorMenuItem.Create( APopupMenu );
            MenuItem.Editor := Module.ModuleFileEditors[ I ];
            MenuItem.Caption := 'Diff ' + EscapeAmpersands( ExtractFileName( Module.ModuleFileEditors[ I ].FileName ) );
            MenuItem.OnClick := DiffMenuItemClick;
            APopupMenu.Items.Insert( MenuIndex, MenuItem );
            Inc( MenuIndex );
          end;
        end;

        if ( MenuIndex > 0 ) and not WasEmpty then
        begin
          MenuItem  := TFileEditorMenuItem.Create( APopupMenu );
          MenuItem.Caption := '-';
          APopupMenu.Items.Insert( MenuIndex, MenuItem );
        end;
      end;
    end;
  end;
end;

procedure TFormReloadFiles.PopupMenuModulesPopup( Sender: TObject );
begin
  inherited;

  mniShowInExplorer.Enabled := ListViewModules.SelCount = 1;

  if ( FDiffer <> '' ) and ( ListViewModules.SelCount = 1 ) then
    AddDiffPopupItems( ListViewModules.Selected.Data, PopupMenuModules )
  else
    AddDiffPopupItems( nil, PopupMenuModules );
end;

class procedure TFormReloadFiles.ReloadFiles( Modules: TList );
var
  I                 : Integer;
  FailedModules     : TStrings;
  Module            : TDocModule;
  E                 : Exception;
  ErrorMsg          : string;
begin
  ErrorMsg          := '';

  FailedModules     := TStringList.Create;
  try
    for I := Modules.Count - 1 downto 0 do
    begin
      Module        := Modules[ I ];
      // Reloading one module can close another: its file is then no longer open, so there is nothing to reload
      if not ModuleIsOpen( Module ) then
        Continue;
      // Read first: a reload that fails can have freed the module
      var LFileName := '';
      try
        LFileName   := Module.FileName;
        if Module.CanReloadFile then
          Module.ReloadFile
        else
          FailedModules.Add( Format( '%s cannot be reloaded now; the editor still shows the old text.', [ LFileName ] ) );
      except
        on EAbort do ; // cancelled for this file: nothing to report, and the others still reload
        // Every class: the call is the IDE's, and so are its exceptions
        on E: Exception do
          FailedModules.Add( Format( '%s: %s: %s', [ LFileName, E.ClassName, E.Message ] ) );
      end;
    end;
  finally
    ErrorMsg        := FailedModules.Text;
    FailedModules.Free;

    if ErrorMsg <> '' then
    begin
      E             := Exception.Create( Trim( ErrorMsg ) );
      try
        ApplicationShowException( E );
      finally
        E.Free;
      end;
    end;
  end;
end;

procedure TFormReloadFiles.AddModuleListItem( AModule: TDocModule );
var
  ListItem          : TListItem;
  FileName          : string;
  Ext               : string;
  CanReloadPossible : Boolean;
begin
  CanReloadPossible := False;
  try
    CanReloadPossible := AModule.CanReloadFile;
  except
    on E: Exception do
    begin
      // Don't swallow silently: record why the module was marked non-reloadable.
      OutputDebugString( PChar( 'DDevExtensions ReloadFiles: ' + AModule.FileName + ' - ' + E.Message ) );
    end;
  end;

  if not CanReloadPossible then
    FCannotReloadModules.Add( AModule );

  FileName          := AModule.GetFileName;

  ListItem          := ListViewModules.Items.Add;
  ListItem.Data     := AModule;
  ListItem.Caption  := ExtractFileName( FileName );
  ListItem.SubItems.Add( '' );
  ListItem.SubItems.Add( '' );
  ListItem.SubItems.Add( ExtractFileDir( FileName ) );

  if AModule.HasForm then
  begin
    ListItem.SubItems[ cSubItemForm ] := AModule.GetFormName;
    if FFormGroup <> nil then
      ListItem.GroupID := FFormGroup.GroupID;
  end
  else if FUnitGroup <> nil then
  begin
    Ext             := ExtractFileExt( FileName );
    if ( FProjectGroup <> nil ) and ( AnsiIndexText( Ext, [ '.groupproj', '.dproj', '.cbproj', '.dpr', '.dpk', '.bpr', '.bpk' ] ) <> -1 ) then
      ListItem.GroupID := FProjectGroup.GroupID
    else
      ListItem.GroupID := FUnitGroup.GroupID;
  end;

  var Modified      := AModule.IsModified;
  if Modified then
    ListItem.ImageIndex := 0
  else
    ListItem.ImageIndex := -1;
  if not CanReloadPossible then
    ListItem.SubItems[ cSubItemStatus ] := 'Cannot be reloaded'
  else if Modified then
    ListItem.SubItems[ cSubItemStatus ] := 'Unsaved changes';

  // Reload is the default button: it must never discard work the user did not tick
  ListItem.Checked  := CanReloadPossible and not Modified;
end;

procedure TFormReloadFiles.AddModules( AModules: TList );
var
  I                 : Integer;
  Module            : TDocModule;
begin
  ListViewModules.Items.BeginUpdate;
  try
    for I := 0 to AModules.Count - 1 do
    begin
      Module        := AModules[ I ];
      if ( AModules = FModules ) or ( FModules.IndexOf( Module ) = -1 ) then
      begin
        FModules.Add( Module );
        AddModuleListItem( Module );
      end;
    end;
    ListViewModules.AlphaSort;
  finally
    ListViewModules.Items.EndUpdate;
  end;
  FitPathColumn;
end;

procedure TFormReloadFiles.FormCloseQuery( Sender: TObject; var CanClose: Boolean );
var
  Item              : TListItem;
begin
  if ModalResult <> mrOk then
    Exit;
  var Discarded     := '';
  for Item in ListViewModules.Items do
    if Item.Checked and ModuleIsOpen( Item.Data ) and TDocModule( Item.Data ).IsModified then
      Discarded     := Discarded + sLineBreak + Item.Caption;
  if Discarded <> '' then
    CanClose        := MessageDlg( 'These files have unsaved changes in Delphi, which reloading discards:' + sLineBreak +
      Discarded + sLineBreak + sLineBreak + 'Reload them and lose the unsaved changes?', mtWarning, [ mbYes, mbNo ], 0,
      mbNo ) = mrYes;
end;

function TFormReloadFiles.ShowDialog( AModules: TList ): Boolean;
var
  I                 : Integer;
begin
  if ReloadFileForm <> nil then
  begin
    // Reentrance: Add the additional modules to listview of the previous dialog
    ReloadFileForm.AddModules( AModules );
    Result          := False;
    Exit;
  end;

  ReloadFileForm    := Self;
  FCannotReloadModules := TList.Create;
  try
    FModules        := AModules;
    FProjectGroup   := nil;
    FUnitGroup      := nil;
    FFormGroup      := nil;
    if CheckWin32Version( 5, 1 ) then
    begin
      ListViewModules.GroupView := True;
      ListViewModules.Groups.Clear;
      FProjectGroup := ListViewModules.Groups.Add;
      FProjectGroup.Header := sLVGroup_ProjectFiles;
      FUnitGroup    := ListViewModules.Groups.Add;
      FUnitGroup.Header := sLVGroup_UnitFiles;
      FFormGroup    := ListViewModules.Groups.Add;
      FFormGroup.Header := sLVGroup_Forms;
    end;

    ListViewModules.Items.BeginUpdate;
    try
      ListViewModules.Items.Clear;
      for I := 0 to AModules.Count - 1 do
        AddModuleListItem( AModules[ I ] );
      ListViewModules.AlphaSort;
    finally
      ListViewModules.Items.EndUpdate;
    end;

    SendMessage( Handle, WM_LISTVIEWSELCHANGED, 0, 0 );

    Result          := ShowModal = mrOk;

    if Result then
    begin
      for I := 0 to ListViewModules.Items.Count - 1 do
        if not ListViewModules.Items[ I ].Checked then
          AModules.Remove( ListViewModules.Items[ I ].Data );
    end;
  finally
    FCannotReloadModules.Free;
    ReloadFileForm  := nil;
  end;
end;

/// <summary>At unload: deletes the editor copies handed to diff tools.  One a tool still holds open stays in the
/// temporary folder.</summary>
procedure DeleteDiffTempFiles;
begin
  for var FileName in DiffTempFiles do
    if not DeleteFile( FileName ) then
      OutputDebugString( PChar( 'DDevExtensions ReloadFiles: not deleted - ' + FileName ) );
end;

initialization
  DiffTempFiles     := TStringList.Create;

finalization
  DeleteDiffTempFiles;
  DiffTempFiles.Free;

end.

