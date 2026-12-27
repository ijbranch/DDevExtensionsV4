{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageCompileBackup;

/// <summary>
/// Implements the Compile Backup feature: before each compile any modified, unsaved
/// editor buffers are written to ".cbk" sidecar files so the user can recover them if
/// the IDE crashes during the compile. The backups are removed after the file is saved
/// or when the module is closed ( configurable ); one left by a crash is kept ( CompileBackupStore ).
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Messages, System.SysUtils, System.Classes, Vcl.Controls, Vcl.StdCtrls, TreePages, PluginConfig, IDENotifiers, ModuleData,
  ToolsAPI, Vcl.ExtCtrls, FrmeBase, CompileBackupStore;

type
  /// <summary>
  /// Plug-in configuration object that owns the Compile Backup feature and its IDE
  /// notifiers.
  /// </summary>
  TCompileBackupConfig = class( TPluginConfig )
  private
    /// <summary>IDE notifier delivering BeforeCompile callbacks.</summary>
    FIDENofifier: TIDENotifier;
    /// <summary>Module-data notifier delivering save and destroy callbacks.</summary>
    FModuleDataNotifier: TModuleDataNotifier;
    /// <summary>Backing field for Active.</summary>
    FActive: Boolean;
    /// <summary>Backing field for DeleteBackupAfterClose.</summary>
    FDeleteBackupAfterClose: Boolean;
    /// <summary>Writes and deletes the backup files.</summary>
    FStore: TCompileBackupStore;
    /// <summary>True from a build's first BeforeCompile until the IDE is idle again: a group build sends one for every
    /// project before the first compiles, and one backup serves them all.</summary>
    FBackupDone: Boolean;
    /// <summary>Files the user was told have no backup, so each is told once a session.</summary>
    FToldFiles: TStringList;
    /// <summary>Lets the next build write its backups.</summary>
    procedure ResetBackupDone;
    /// <summary>Writes the backup of one file, tells the user of a copy kept or a backup that failed, and notes the
    /// file for its module.</summary>
    /// <param name="AFileName">The source file.</param>
    /// <param name="AWrite">Writes the unsaved content to the file name it is given.</param>
    /// <param name="ABackedUpFiles">Receives the backup's name.</param>
    procedure BackupFile( const AFileName: string; const AWrite: TProc<string>; ABackedUpFiles: TStrings );
  protected
    /// <summary>Sets default values for newly created configurations.</summary>
    procedure Init; override;

    /// <summary>Deletes all backup files associated with the supplied module data.</summary>
    /// <param name="Data">Module data whose backup file list should be removed.</param>
    procedure DeleteBackupFiles( Data: TModuleData );
    /// <summary>Iterates over all open modules and writes a ".cbk" backup for each modified file.</summary>
    procedure BackupModifiedFiles;

    /// <summary>IDE callback invoked before each compile; triggers BackupModifiedFiles when active.</summary>
    /// <param name="Project">Project being compiled.</param>
    /// <param name="IsCodeInsight">True for Code Insight background compiles ( ignored ).</param>
    /// <param name="Cancel">May be set to True to cancel the compile.</param>
    procedure BeforeCompile( const Project: IOTAProject; IsCodeInsight: Boolean;
      var Cancel: Boolean );
    /// <summary>Module-data callback: deletes backup files after a module has been saved.</summary>
    /// <param name="Data">Module data describing the module that was just saved.</param>
    procedure ModuleAfterSave( Data: TModuleData );
    /// <summary>Module-data callback: optionally deletes backups when the module is being destroyed.</summary>
    /// <param name="Data">Module data describing the module being destroyed.</param>
    procedure ModuleDestroying( Data: TModuleData );

    /// <summary>Returns the options-tree page used to edit this plug-in's settings.</summary>
    /// <returns>The options page node for this feature.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Constructs the configuration and registers the IDE notifiers.</summary>
    constructor Create;
    /// <summary>Releases all notifiers and saved state.</summary>
    destructor Destroy; override;
  published
    /// <summary>Master switch enabling or disabling the Compile Backup feature.</summary>
    property Active: Boolean read FActive write FActive;
    /// <summary>When True backup files are deleted as soon as their owning module is closed.</summary>
    property DeleteBackupAfterClose: Boolean read FDeleteBackupAfterClose write FDeleteBackupAfterClose;
  end;

  /// <summary>
  /// Frame implementing ITreePageComponent for the Compile Backup options page.
  /// </summary>
  TFrameOptionPageCompileBackup = class( TFrameBase, ITreePageComponent )
    /// <summary>Master enable check box, bound to TCompileBackupConfig.Active.</summary>
    cbxActive: TCheckBox;
    /// <summary>Bound to TCompileBackupConfig.DeleteBackupAfterClose.</summary>
    cbxDeleteBackupAfterClose: TCheckBox;
    /// <summary>Enables or disables dependent controls when the master switch changes.</summary>
    /// <param name="Sender">The "Active" check box.</param>
    procedure cbxActiveClick( Sender: TObject );
  private
    /// <summary>Configuration instance bound to this frame.</summary>
    FCompileBackupConfig: TCompileBackupConfig;
    /// <summary>Refuses to go on without the settings to edit.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TCompileBackupConfig.</exception>
    procedure CheckConfig;
  public
    /// <summary>Receives the TCompileBackupConfig instance to edit.</summary>
    /// <param name="UserData">A TCompileBackupConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration values into the visual controls.</summary>
    procedure LoadData;
    /// <summary>Persists values from the visual controls back into the configuration.</summary>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

/// <summary>
/// Initialises or shuts down the Compile Backup plug-in by creating or freeing the
/// global TCompileBackupConfig instance.
/// </summary>
/// <param name="Unload">False to load the plug-in, True to unload it.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Main, ToolsAPIHelpers, IDEUtils;

{$R *.dfm}

var
  CompileBackupConfig: TCompileBackupConfig;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    CompileBackupConfig := TCompileBackupConfig.Create
  else
    FreeAndNil( CompileBackupConfig );
end;

{ TFrameOptionPageCompileBackup }

procedure TFrameOptionPageCompileBackup.SetUserData( UserData: TObject );
begin
  // LoadData and SaveData refuse a wrong object with a message rather than an access violation
  if UserData is TCompileBackupConfig then
    FCompileBackupConfig := TCompileBackupConfig( UserData )
  else
    FCompileBackupConfig := nil;
end;

procedure TFrameOptionPageCompileBackup.CheckConfig;
begin
  if not Assigned( FCompileBackupConfig ) then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageCompileBackup: no TCompileBackupConfig to edit' );
end;

procedure TFrameOptionPageCompileBackup.LoadData;
begin
  CheckConfig;

  cbxActive.Checked := FCompileBackupConfig.Active;
  cbxDeleteBackupAfterClose.Checked := FCompileBackupConfig.DeleteBackupAfterClose;
  cbxActiveClick( cbxActive );
end;

procedure TFrameOptionPageCompileBackup.SaveData;
begin
  CheckConfig;

  FCompileBackupConfig.Active := cbxActive.Checked;
  FCompileBackupConfig.DeleteBackupAfterClose := cbxDeleteBackupAfterClose.Checked;
  FCompileBackupConfig.Save;
end;

procedure TFrameOptionPageCompileBackup.Selected;
begin
end;

procedure TFrameOptionPageCompileBackup.Unselected;
begin
end;

procedure TFrameOptionPageCompileBackup.cbxActiveClick( Sender: TObject );
begin
  cbxDeleteBackupAfterClose.Enabled := cbxActive.Checked;
end;

{ TCompileBackupConfig }

constructor TCompileBackupConfig.Create;
begin
  inherited Create( AppDataDirectory + '\CompileBackup.xml', 'CompileBackup' );
  FStore            := TCompileBackupStore.Create;
  FToldFiles        := TStringList.Create;
  FIDENofifier      := TIDENotifier.Create;
  FIDENofifier.OnBeforeCompile := BeforeCompile;
  FModuleDataNotifier := TModuleDataNotifier.Create;
  FModuleDataNotifier.AfterSave := ModuleAfterSave;
  FModuleDataNotifier.Destroying := ModuleDestroying;
end;

destructor TCompileBackupConfig.Destroy;
begin
  FModuleDataNotifier.Free;
  FIDENofifier.Free;
  TThread.RemoveQueuedEvents( ResetBackupDone );
  FToldFiles.Free;
  FStore.Free;
  inherited Destroy;
end;

procedure TCompileBackupConfig.Init;
begin
  inherited Init;
  Active            := True;
  DeleteBackupAfterClose := True;
end;

procedure TCompileBackupConfig.BeforeCompile( const Project: IOTAProject;
  IsCodeInsight: Boolean; var Cancel: Boolean );
begin
  if not IsCodeInsight and Active and not FBackupDone then
  begin
    FBackupDone     := True;
    TThread.ForceQueue( nil, ResetBackupDone );
    BackupModifiedFiles;
  end;
end;

procedure TCompileBackupConfig.ResetBackupDone;
begin
  FBackupDone       := False;
end;

procedure TCompileBackupConfig.ModuleDestroying( Data: TModuleData );
begin
  // Also when the feature was switched off after the backup was written: it is no longer needed all the same
  if DeleteBackupAfterClose then
    DeleteBackupFiles( Data );
  var List          := TStrings( Data.Bucket[ Self ] );
  if List <> nil then
  begin
    // These copies stay, with text that was never saved: no longer ours to replace when the file is opened again
    for var sFile in List do
      FStore.Release( sFile );
    List.Free;
  end;
end;

procedure TCompileBackupConfig.ModuleAfterSave( Data: TModuleData );
begin
  // Also when the feature was switched off after the backup was written
  DeleteBackupFiles( Data );
end;

procedure TCompileBackupConfig.DeleteBackupFiles( Data: TModuleData );
var
  List              : TStrings;
  i                 : Integer;
begin
  List              := TStrings( Data.Bucket[ Self ] );
  if List <> nil then
  begin
    for i := 0 to List.Count - 1 do
      FStore.Delete( List[ i ] );
    List.Free;
    Data.Bucket[ Self ] := nil;
  end;
end;

procedure TCompileBackupConfig.BackupFile( const AFileName: string; const AWrite: TProc<string>;
  ABackedUpFiles: TStrings );
begin
  try
    var Kept        := FStore.Write( AFileName, AWrite );
    ABackedUpFiles.Add( TCompileBackupStore.BackupFileName( AFileName ) );
    if Kept <> '' then
      NoteInMessages( 'Compile Backup: an earlier backup of ' + ExtractFileName( AFileName ) +
        ' holds other text and was kept as ' + Kept + '.  Delete it once you need nothing from it.' );
  except
    on E: Exception do
      // Disk full, read-only folder, locked file: the compile goes on, but the user must not believe in a safety copy.
      // Every class, a fault of ours too: letting one out would leave the files after this one without a copy.  The
      // note names the class, so ours is told from the disk's.
      if FToldFiles.IndexOf( AFileName ) < 0 then
      begin
        FToldFiles.Add( AFileName );
        NoteInMessages( 'Compile Backup: no backup of ' + AFileName + ' could be written: ' + E.ClassName + ': ' +
          E.Message );
      end;
  end;
end;

procedure TCompileBackupConfig.BackupModifiedFiles;
var
  Modules           : IOTAModuleServices;
  Module            : IOTAModule;
  FileEditor        : IOTAEditor;
  SourceEditor      : IOTAEditBuffer;
  FormEditor        : IOTAFormEditor;
  i, k              : Integer;
  BackupedFiles     : TStrings;
begin
  if Supports( BorlandIDEServices, IOTAModuleServices, Modules ) then
  begin
    BackupedFiles   := TStringList.Create;
    try
      for i := 0 to Modules.ModuleCount - 1 do
      begin
        Module      := Modules.Modules[ i ];
        try
          for k := 0 to Module.GetModuleFileCount - 1 do
          begin
            FileEditor := Module.GetModuleFileEditor( k );
            if Supports( FileEditor, IOTAEditBuffer, SourceEditor ) then
            begin
              // Only modified buffers that already have an on-disk file are backed
              // up; never-saved new buffers (no file yet) are intentionally skipped.
              if SourceEditor.Modified and FastFileExists( SourceEditor.FileName ) then
              begin
                var LSourceEditor := SourceEditor;
                BackupFile( SourceEditor.FileName,
                  procedure( ATempFilename: string )
                  begin
                    SaveEditorSourceTo( LSourceEditor, ATempFilename );
                  end, BackupedFiles );
              end;
            end
            else if Supports( FileEditor, IOTAFormEditor, FormEditor ) then
            begin
              if FormEditor.Modified and FastFileExists( FormEditor.FileName ) then
              begin
                var LFormEditor := FormEditor;
                BackupFile( FormEditor.FileName,
                  procedure( ATempFilename: string )
                  begin
                    SaveFormResourceTo( LFormEditor, ATempFilename );
                  end, BackupedFiles );
              end;
            end;
          end;
        except
          on E: Exception do
            // Every class: the IDE's editors raise their own, and one module must not leave the others without a copy.
            // Said once for each module, as BackupFile does for each file.
            if FToldFiles.IndexOf( Module.FileName ) < 0 then
            begin
              FToldFiles.Add( Module.FileName );
              NoteInMessages( 'Compile Backup: ' + Module.FileName + ' could not be checked, so its changes may have no ' +
                'backup: ' + E.ClassName + ': ' + E.Message );
            end;
        end;

        // Hand over whatever this module wrote, even after a failure part-way through,
        // so those backups are deleted with this module and never attributed to the next.
        if BackupedFiles.Count > 0 then
        begin
          // Merged, not replaced: a backup from an earlier compile of a file not modified this time ( a .dfm.cbk )
          // dropped out of a replaced list and was never deleted, even with "Delete backup files after close" on
          var oKnown    := TStrings( ModuleDataList[ Module ].Bucket[ Self ] );
          if oKnown = nil then
          begin
            ModuleDataList[ Module ].Bucket[ Self ] := BackupedFiles;
            BackupedFiles := TStringList.Create;
          end
          else
          begin
            for var sFile in BackupedFiles do
              if oKnown.IndexOf( sFile ) < 0 then
                oKnown.Add( sFile );
            BackupedFiles.Clear;
          end;
        end;
      end;
    finally
      BackupedFiles.Free;
    end;
  end;

end;

function TCompileBackupConfig.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Compile Backup', TFrameOptionPageCompileBackup, Self );
end;

end.

