{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Implements the "Sort Projects in Group" plugin: alphabetises the member
/// projects of the active project group so they list in name order in the
/// Project Manager.
/// </summary>
/// <remarks>
/// The IDE has no ToolsAPI for reordering a project group's members
/// (<c>IOTAProjectGroup</c> only exposes <c>RemoveProject</c> plus the
/// interactive add dialogs), and it reads the member order from the
/// <c>.groupproj</c> only when the group is first opened. Sorting therefore
/// works by rewriting the <c>.groupproj</c> on disk and forcing the IDE to
/// close and reopen the group so the new order is read. The pure rewrite logic
/// lives in <see cref="ProjectGroupSorterCore.SortGroupProjectText"/> (RTL-only
/// and unit-tested); this unit owns the menu item and the IDE orchestration.
/// </remarks>
unit ProjectGroupSorter;

{$I ..\DelphiExtension.inc}

interface

/// <summary>
/// Plugin entry point that creates or frees the ProjectGroupSorter plugin
/// (its Tools-menu item).
/// </summary>
/// <param name="Unload">False to create the plugin object at start-up; True to free it at shutdown.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.UITypes, System.IOUtils,
  Vcl.Menus, Vcl.Dialogs,
  ToolsAPI, ToolsAPIHelpers, MenuIcons, MenuGroups,
  ProjectGroupSorterCore, AtomicFileReplace, TextDecoding;

type
  /// <summary>Owns the Tools-menu item that triggers the sort.</summary>
  TProjectGroupSorterPlugin = class
  private
    /// <summary>Tools-menu item that performs the sort on click.</summary>
    FMenuItem: TInjectedMenuItem;
    /// <summary>OnClick handler for the menu item.</summary>
    procedure MenuItemClick( Sender: TObject );
  public
    /// <summary>Creates the plugin and inserts the Tools-menu item.</summary>
    constructor Create;
    /// <summary>Removes the menu item.</summary>
    destructor Destroy; override;
  end;

  /// <summary>The decoded text of a <c>.groupproj</c> and how it was encoded on disk.</summary>
  TGroupFileText = record
    /// <summary>The file content as text.</summary>
    Text: string;
    /// <summary>True when the file began with a UTF-8 byte-order mark.</summary>
    HasBom: Boolean;
    /// <summary>The raw bytes as read, used to detect a change made behind our back.</summary>
    Bytes: TBytes;
  end;

var
  ProjectGroupSorterPlugin: TProjectGroupSorterPlugin;

{ File / IDE helpers }

/// <summary>Reads a <c>.groupproj</c> as strict UTF-8, remembering whether it carried a BOM.</summary>
/// <param name="AFileName">The file to read.</param>
/// <returns>The decoded text, the BOM flag and the raw bytes.</returns>
/// <exception cref="System.SysUtils.EEncodingError">The file is not valid UTF-8; decoding it would corrupt its paths.</exception>
function ReadGroupFile( const AFileName: string ): TGroupFileText;
begin
  Result.Bytes      := TFile.ReadAllBytes( AFileName );
  // Strict decoding: an invalid byte must stop the sort, not turn into U+FFFD in a path.
  Result.Text       := DecodeUtf8Strict( Result.Bytes, Result.HasBom );
end;

/// <summary>
/// Replaces <paramref name="AFileName"/> atomically ( <c>WriteFileAtomically</c> ).
/// </summary>
/// <param name="AFileName">The file to replace.</param>
/// <param name="AText">The new content.</param>
/// <param name="AWithBom">Write a UTF-8 byte-order mark, as the original had one.</param>
/// <exception cref="System.SysUtils.EInOutError">The temporary file could not be made or moved into place; the original is untouched.
/// </exception>
/// <exception cref="System.Classes.EStreamError">The temporary file could not be written ( disk full ); the original is untouched.
/// </exception>
procedure ReplaceGroupFile( const AFileName, AText: string; AWithBom: Boolean );
begin
  var Bytes         := TEncoding.UTF8.GetBytes( AText );
  if AWithBom then
    Bytes           := TEncoding.UTF8.GetPreamble + Bytes;
  WriteFileAtomically( AFileName,
    procedure( TempName: string )
    begin
      TFile.WriteAllBytes( TempName, Bytes );
    end );
end;

/// <summary>Reopens a project group in the IDE and makes the previously active project active again; says so when the
/// group could not be reopened.</summary>
/// <param name="AActions">The IDE's action services, got before the group was closed.</param>
/// <param name="AGroupFile">The group to open.</param>
/// <param name="AActiveProjFile">The project that was active before, or empty.</param>
procedure ReopenGroup( const AActions: IOTAActionServices; const AGroupFile, AActiveProjFile: string );
begin
  var bOpened       := AActions.OpenProject( AGroupFile, True );
  var NewGroup      := GetActiveProjectGroup;
  if not bOpened and ( ( NewGroup = nil ) or not SameText( NewGroup.FileName, AGroupFile ) ) then
  begin
    MessageDlg( Format( 'The project group could not be reopened.  Open it again yourself:'#13#10#13#10'%s', [ AGroupFile ] ),
      mtError, [ mbOK ], 0 );
    Exit;
  end;

  if ( AActiveProjFile = '' ) then
    Exit;
  if ( NewGroup <> nil ) then
    for var I := 0 to NewGroup.ProjectCount - 1 do
    begin
      var Project   := NewGroup.Projects[ I ];
      if ( Project <> nil ) and SameText( Project.FileName, AActiveProjFile ) then
      begin
        NewGroup.SetActiveProject( Project );
        Break;
      end;
    end;
end;

/// <summary>The files of a group's projects.  A function of its own, so the project interfaces it touches are let go when
/// it returns: held by hidden variables of the sort, they would outlive the closing of the group.</summary>
/// <param name="AGroup">The group.</param>
/// <returns>The project files, in the group's order, without a member the IDE could not load: the result is then shorter
/// than the group.</returns>
function ProjectFiles( const AGroup: IOTAProjectGroup ): TArray<string>;
begin
  Result            := nil;
  for var Project in GroupProjects( AGroup ) do
    Result          := Result + [ Project.FileName ];
end;

/// <summary>The file of a group's active project; a function of its own for the same reason.</summary>
/// <param name="AGroup">The group.</param>
/// <returns>The file, or empty when no project is active.</returns>
function ActiveProjectFile( const AGroup: IOTAProjectGroup ): string;
begin
  Result            := '';
  var Active        := AGroup.ActiveProject;
  if Active <> nil then
    Result          := Active.FileName;
end;

/// <summary>
/// Sorts the members of the active project group. Every step that can fail runs before the
/// group is closed; the file is replaced atomically, and the group is always reopened.
/// </summary>
procedure SortActiveProjectGroup;
var
  Group             : IOTAProjectGroup;
  GroupFile, ActiveProjFile, Sorted: string;
  Original, Current : TGroupFileText;
  ProjCount         : Integer;
  Actions           : IOTAActionServices;
begin
  Group             := GetActiveProjectGroup;
  if ( Group = nil ) then
  begin
    MessageDlg( 'No project group is open.', mtInformation, [ mbOK ], 0 );
    Exit;
  end;

  GroupFile         := Group.FileName;
  if ( GroupFile = '' ) or not FileExists( GroupFile ) then
  begin
    MessageDlg( 'Please save the project group to disk before sorting its projects.', mtInformation, [ mbOK ], 0 );
    Exit;
  end;

  ProjCount         := Group.ProjectCount;
  if ( ProjCount < 2 ) then
  begin
    MessageDlg( 'The project group has fewer than two projects, so there is nothing to sort.', mtInformation,
      [ mbOK ], 0 );
    Exit;
  end;

  // Before asking: a sorted group was saved, closed and reopened only to learn it had nothing to do
  // ( with a member that is not loaded, only the group's file can tell )
  var Files         := ProjectFiles( Group );
  if ( Length( Files ) = ProjCount ) and ProjectsInSortedOrder( Files ) then
  begin
    MessageDlg( 'The projects are already in alphabetical order.', mtInformation, [ mbOK ], 0 );
    Exit;
  end;

  if ( MessageDlg( Format(
        'Sort the %d projects in "%s" alphabetically?'#13#10#13#10 +
        'The project group will be saved, then closed and reopened so the IDE ' +
        'reloads the new order. Files open in the editor may be closed with the group, ' +
        'and Delphi may not open them again.'#13#10#13#10 +
        'Build All will then build in the new order. Declared project ' +
        'dependencies still apply, but a group that relies on its current order ' +
        'without declaring them may build in the wrong order.',
        [ ProjCount, ExtractFileName( GroupFile ) ] ),
      mtConfirmation, [ mbYes, mbNo ], 0 ) <> mrYes ) then
    Exit;

  // The group is reopened through this: without it nothing may be closed
  if not Supports( BorlandIDEServices, IOTAActionServices, Actions ) then
    raise ENotSupportedException.Create( 'Sort Projects in Group: the IDE has no action services' );

  // Flush the current membership to disk so the file we sort is authoritative.  A failed save
  // would leave an older file on disk, and sorting it would lose the newer membership.
  if not Group.Save( False, True ) then
  begin
    MessageDlg( 'The project group could not be saved, so it was not sorted.', mtError, [ mbOK ], 0 );
    Exit;
  end;

  // Everything that can fail happens while the group is still open.
  var Problem       := '';
  try
    Original        := ReadGroupFile( GroupFile );
    Sorted          := SortGroupProjectText( Original.Text );
  except
    on E: EGroupProjSortError do
      Problem       := E.Message;
    on E: EEncodingError do
      Problem       := E.Message;
    on E: EInOutError do
      Problem       := E.Message;
    on E: EStreamError do
      Problem       := E.Message;
  end;
  if Problem <> '' then
  begin
    MessageDlg( 'The project group could not be sorted, and nothing was changed:'#13#10#13#10 + Problem, mtError, [ mbOK ],
      0 );
    Exit;
  end;

  if ( Sorted = Original.Text ) then
  begin
    MessageDlg( 'The projects are already in alphabetical order.', mtInformation, [ mbOK ], 0 );
    Exit;
  end;

  // The backup is the only way back, so its failure stops the sort. Each sort keeps its
  // own, time-stamped copy: an earlier backup is never overwritten.
  var BackupFile    := GroupFile + '.' + FormatDateTime( 'yyyymmdd-hhnnss', Now ) + '.bak';
  if not CopyFile( PChar( GroupFile ), PChar( BackupFile ), True ) then
  begin
    MessageDlg( Format( 'The backup "%s" could not be written (%s), so the project group was not sorted.',
        [ BackupFile, SysErrorMessage( GetLastError ) ] ), mtError, [ mbOK ], 0 );
    Exit;
  end;

  // Remember the active project so its selection can be restored after reload.
  ActiveProjFile    := ActiveProjectFile( Group );

  // Drop the in-memory group: the IDE only re-reads the member order on open.
  if not Group.Close then
  begin
    // The user cancelled a save prompt: nothing was sorted, so this run's backup has no purpose.
    var sKept       := '';
    if not System.SysUtils.DeleteFile( BackupFile ) then
      sKept         := Format( #13#10#13#10'The backup "%s" could not be deleted.', [ BackupFile ] );
    MessageDlg( 'The project group was not closed, so it was not sorted.  Nothing was changed.' + sKept,
      mtInformation, [ mbOK ], 0 );
    Exit;
  end;
  Group             := nil;

  try
    try
      // Closing must not have changed the file; if it did, what we sorted is stale.
      Current       := ReadGroupFile( GroupFile );
      if ( Length( Current.Bytes ) <> Length( Original.Bytes ) ) or
        not CompareMem( Pointer( Current.Bytes ), Pointer( Original.Bytes ), Length( Original.Bytes ) ) then
        raise EGroupProjSortError.Create( 'The project group file changed while it was being closed.' );

      ReplaceGroupFile( GroupFile, Sorted, Original.HasBom );
    except
      on E: EGroupProjSortError do
        Problem       := E.Message;
      on E: EEncodingError do
        Problem       := E.Message;
      on E: EInOutError do
        Problem       := E.Message;
      on E: EStreamError do
        Problem       := E.Message;
      on E: EOSError do
        Problem       := E.Message;
    end;
    if Problem <> '' then
      MessageDlg( Format( 'The project group could not be rewritten, and has been reopened unchanged:'#13#10#13#10 +
          '%s'#13#10#13#10'A backup is at "%s".', [ Problem, BackupFile ] ), mtError, [ mbOK ], 0 );
  finally
    // Always reopen, sorted or not: leaving the user with no group open is never right.
    ReopenGroup( Actions, GroupFile, ActiveProjFile );
  end;
end;

{ TProjectGroupSorterPlugin }

constructor TProjectGroupSorterPlugin.Create;
var
  ToolsMenu         : TMenuItem;
  I, InsertIndex    : Integer;
begin
  inherited Create;

  ToolsMenu         := FindMenuItem( 'ToolsMenu' );
  if ToolsMenu <> nil then
  begin
    var Item        := TMenuItem.Create( ToolsMenu );
    FMenuItem       := TInjectedMenuItem.Create( Item );
    Item.Caption    := '&Sort Projects in Group...';
    SetMenuIcon( Item, miGroupSorter );
    Item.OnClick    := MenuItemClick;

    // Place it just after the "IDE Path &Sorter..." item, else after the first "Build" item.  The caption is
    // compared without its "&" accelerator: the literal 'Path Sorter' never matched "IDE Path &Sorter...",
    // so the item always landed after the first "Build" item instead.
    InsertIndex     := -1;
    for I := 0 to ToolsMenu.Count - 1 do
      if ( Pos( 'Path Sorter', StripHotkey( ToolsMenu.Items[ I ].Caption ) ) > 0 ) then
      begin
        InsertIndex := I + 1;
        Break;
      end;
    if ( InsertIndex < 0 ) then
      for I := 0 to ToolsMenu.Count - 1 do
        if ( Pos( 'Build', ToolsMenu.Items[ I ].Caption ) > 0 ) then
        begin
          InsertIndex := I + 1;
          Break;
        end;

    if InsertIndex > 0 then
      ToolsMenu.Insert( InsertIndex, Item )
    else
      ToolsMenu.Add( Item );
  end;
end;

destructor TProjectGroupSorterPlugin.Destroy;
begin
  FreeAndNil( FMenuItem );
  inherited Destroy;
end;

procedure TProjectGroupSorterPlugin.MenuItemClick( Sender: TObject );
begin
  SortActiveProjectGroup;
end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    ProjectGroupSorterPlugin := TProjectGroupSorterPlugin.Create
  else
  begin
    ProjectGroupSorterPlugin.Free;
    ProjectGroupSorterPlugin := nil;
  end;
end;

end.

