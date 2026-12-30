{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// What a feature that writes files asks of the IDE's open modules: is a file open, does it hold changes not saved,
/// and reload it once the file is written.  No module is kept beyond the call that looks it up.
/// </summary>
unit IDEModules;

{$I ..\..\DelphiExtension.inc}

interface

uses
  ToolsAPI;

/// <summary>Whether a module is a project with Project Options not yet saved.  No editor reports them as a change, and
/// reloading the project loses them.</summary>
/// <param name="AModule">The module.</param>
/// <returns>True when it has; False for a module that is no project.</returns>
function HasUnsavedProjectOptions( const AModule: IOTAModule ): Boolean;

/// <summary>Whether a module holds changes not saved: in any of its editors ( source, form designer, project ) or, for a
/// project, in its Project Options.</summary>
/// <param name="AModule">The module.</param>
/// <returns>True when it does.</returns>
function IsModuleModified( const AModule: IOTAModule ): Boolean;

/// <summary>The open module a file belongs to: its own, else, for a <c>.dfm</c>, its unit's.</summary>
/// <param name="AFileName">The file's full path.</param>
/// <returns>The module; nil when the file is not open.</returns>
function FindOpenModule( const AFileName: string ): IOTAModule;

/// <summary>Whether a file is open in the IDE with changes not saved, which writing the file would strand.</summary>
/// <param name="AFileName">The file's full path.</param>
/// <returns>True when it is; False when it is not open.</returns>
function IsOpenWithChanges( const AFileName: string ): Boolean;

/// <summary>Reloads from disk each open module the files belong to, once each, so no editor shows, and later saves,
/// what a file held before it was written.  The reload is forced: the caller has checked
/// <see cref="IsOpenWithChanges"/> before writing.</summary>
/// <param name="AFileNames">The full paths of the files written.</param>
/// <exception cref="System.SysUtils.Exception">The first failure of a reload, raised after every module has had its turn; a later one is
/// written to the debugger output.</exception>
procedure RefreshOpenFiles( const AFileNames: TArray<string> );

/// <summary>Locks or unlocks the open source editor of a file, without saving or reloading anything.  The IDE takes a
/// file's read-only attribute only when it opens or reloads the file.</summary>
/// <param name="AFileName">The file's full path; nothing happens when it is not open in a source editor.</param>
/// <param name="AReadOnly">True to lock the editor.</param>
procedure SetOpenEditorReadOnly( const AFileName: string; const AReadOnly: Boolean );

implementation

uses
  Winapi.Windows, System.SysUtils;

function HasUnsavedProjectOptions( const AModule: IOTAModule ): Boolean;
begin
  var Project       : IOTAProject;
  Result            := Supports( AModule, IOTAProject, Project ) and ( Project.ProjectOptions <> nil ) and
    Project.ProjectOptions.ModifiedState;
end;

function IsModuleModified( const AModule: IOTAModule ): Boolean;
begin
  for var I := 0 to AModule.ModuleFileCount - 1 do
  begin
    // Nil while the module is being opened or closed
    var Editor      := AModule.ModuleFileEditors[ I ];
    if ( Editor <> nil ) and Editor.Modified then
      Exit( True );
  end;
  Result            := HasUnsavedProjectOptions( AModule );
end;

function FindOpenModule( const AFileName: string ): IOTAModule;
begin
  var Modules       := BorlandIDEServices as IOTAModuleServices;
  Result            := Modules.FindModule( AFileName );
  if ( Result = nil ) and SameText( ExtractFileExt( AFileName ), '.dfm' ) then
    Result          := Modules.FindModule( ChangeFileExt( AFileName, '.pas' ) );
end;

function IsOpenWithChanges( const AFileName: string ): Boolean;
begin
  var Module        := FindOpenModule( AFileName );
  Result            := ( Module <> nil ) and IsModuleModified( Module );
end;

procedure RefreshOpenFiles( const AFileNames: TArray<string> );
begin
  var Refreshed     : TArray<string> := nil;
  var FirstError    : Exception := nil;
  for var FileName in AFileNames do
    // An editor left as it was would later save its old text over the file just written, so one failure must not cost the
    // others their reload
    try
      var Module    := FindOpenModule( FileName );
      if Module = nil then
        Continue;
      var Done      := False;
      for var Earlier in Refreshed do
        if SameFileName( Earlier, Module.FileName ) then
          Done      := True;
      if Done then
        Continue;
      Refreshed     := Refreshed + [ Module.FileName ];
      Module.Refresh( True );
    except
      on E: Exception do
      begin
        OutputDebugString( PChar( Format( 'DDevExtensions: %s could not be reloaded: %s: %s', [ FileName, E.ClassName, E.Message ] ) ) );
        if FirstError = nil then
          FirstError := Exception( AcquireExceptionObject );
      end;
    end;
  if FirstError <> nil then
    raise FirstError;
end;

procedure SetOpenEditorReadOnly( const AFileName: string; const AReadOnly: Boolean );
begin
  var Module        := FindOpenModule( AFileName );
  if Module = nil then
    Exit;
  for var I := 0 to Module.ModuleFileCount - 1 do
  begin
    var Editor      := Module.ModuleFileEditors[ I ];
    var Buffer      : IOTAEditBuffer;
    if ( Editor <> nil ) and SameFileName( Editor.FileName, AFileName ) and Supports( Editor, IOTAEditBuffer, Buffer ) then
      Buffer.IsReadOnly := AReadOnly;
  end;
end;

end.
