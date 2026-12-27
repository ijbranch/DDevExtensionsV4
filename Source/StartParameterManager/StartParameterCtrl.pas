unit StartParameterCtrl;

/// <summary>
/// Defines the toolbar combo-box control (TStartParameterControl) that lets the user pick a Start
/// Parameter for the active project, plus the per-project bookkeeping object (TProjectParameters)
/// that loads, saves and tracks the .params/.params.local files.
/// </summary>

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Generics.Collections, Vcl.Graphics, Vcl.Controls,
  Vcl.StdCtrls, ToolsAPI, StartParameterClasses, Vcl.Menus, IndexedLifetime;

type
  TStartParameterControl = class;

  /// <summary>
  /// Bookkeeping object that holds the start parameters of one IOTAProject and hooks IDE notifiers to react to
  /// module rename and module destruction.
  /// </summary>
  TProjectParameters = class( TInterfacedObject, IOTANotifier, IOTAModuleNotifier )
  private
    /// <summary>The project's start parameters.</summary>
    FStartParams: TProjectStartParams;
    /// <summary>The toolbar control that tracks this object; nil once <c>Detach</c> has cut the link, so a late
    /// notification or the destructor never reaches a control being destroyed.</summary>
    FOwner: TStartParameterControl;
    /// <summary>Project this object tracks.</summary>
    FProject: IOTAProject;
    /// <summary>The project's IOTAModuleNotifier registration: nil until <c>AddNotifier</c> has returned, so a
    /// constructor that raises leaves nothing to remove ( a bare index of 0 would have removed another expert's
    /// notifier ), and nil again once released.</summary>
    FRegistration: TIndexedLifetime;
  protected
    { IOTANotifier }
    /// <summary>IOTANotifier callback (after save); no-op.</summary>
    procedure AfterSave;
    /// <summary>IOTANotifier callback (before save); no-op.</summary>
    procedure BeforeSave;
    /// <summary>IOTANotifier callback fired when the IDE destroys the module.</summary>
    procedure Destroyed;
    /// <summary>IOTANotifier callback (modified); no-op.</summary>
    procedure Modified;

    { IOTAModuleNotifier }
    /// <summary>IOTAModuleNotifier callback that authorises overwrite-on-save (always True).</summary>
    /// <returns>Always True.</returns>
    function CheckOverwrite: Boolean;
    /// <summary>
    /// Copies the .params and .params.local files to the project's new name ( never over an existing file ), so the
    /// original project keeps its files after Save As, and refreshes the toolbar's list.
    /// </summary>
    /// <param name="NewName">The project's new file name.</param>
    procedure ModuleRenamed( const NewName: string );
  public
    /// <summary>Creates the bookkeeping object and an empty list, registers the IDE notifier and adds itself to the
    /// owner's list.  The IDE's reference then keeps it alive: it is freed when the IDE lets go of it, never by
    /// <c>Free</c>.</summary>
    /// <param name="AOwner">The toolbar control that tracks this object.</param>
    /// <param name="AProject">The project to track.</param>
    constructor Create( AOwner: TStartParameterControl; const AProject: IOTAProject );
    /// <summary>Leaves the owner's list, unregisters the IDE notifier if it is still registered and frees the
    /// parameter list.</summary>
    destructor Destroy; override;
    /// <summary>Cuts the link to the owner, then removes the IDE notifier, which drops the IDE's reference.  The
    /// caller holds a reference of its own across the call and lets go of it afterwards, which frees the object.
    /// </summary>
    /// <exception cref="Exception">Whatever the IDE's <c>RemoveNotifier</c> raises; the link is cut and the
    /// registration let go of all the same.</exception>
    procedure Detach;
    /// <summary>Returns the .params file path for the supplied project file.</summary>
    /// <param name="AFileName">The project file name.</param>
    /// <returns>AFileName with its extension replaced by .params.</returns>
    class function GetParamFileName( const AFileName: string ): string;

    /// <summary>Makes the project's start parameters match the files on disk.</summary>
    /// <exception cref="Exception">A file could not be read; what could be read is there.</exception>
    procedure Refresh;
    /// <summary>Makes a parameter the project's chosen one and saves that.</summary>
    /// <param name="AName">The parameter's name; empty for the default parameters.</param>
    /// <exception cref="Exception">A file could not be read, or written, or holds something that was not read, or is open in
    /// the editor with changes not saved.</exception>
    procedure Select( const AName: string );

    /// <summary>The project's start parameters.</summary>
    property StartParams: TProjectStartParams read FStartParams;
    /// <summary>Project this object tracks.</summary>
    property Project: IOTAProject read FProject;
  end;

  /// <summary>
  /// Combo-box control hosted on a custom IDE toolbar that displays the start parameters available
  /// for the active project and feeds the selection into the IDE's Run command.
  /// </summary>
  TStartParameterControl = class( TCustomComboBox, IOTANotifier, IOTAIDENotifier )
  private
    /// <summary>The IOTAServices notifier registration: nil until <c>AddNotifier</c> has returned, so a constructor
    /// that raises leaves nothing to remove ( a bare index of 0 would have removed another expert's notifier ).
    /// </summary>
    FRegistration: TIndexedLifetime;
    /// <summary>The TProjectParameters of every loaded project.  Not owning: each is reference-counted and freed when
    /// the IDE lets go of it, so freeing one from here raised an invalid pointer operation.</summary>
    FProjectParams: TList<TProjectParameters>;
    /// <summary>The TProjectParameters whose parameters are currently displayed.</summary>
    FActiveParams: TProjectParameters;
    /// <summary>What is wrong with the active project's files, as the last refresh found it; empty when nothing is.  Shown
    /// for as long as it lasts: a mark before the choice, and the text in the tooltip.</summary>
    FProblem: string;
    /// <summary>Text added to the tooltip when this IDE cannot apply the selection to Run; empty otherwise.</summary>
    FUnavailableNote: string;
    /// <summary>Returns the TProjectParameters tracking the supplied project, or nil.</summary>
    /// <param name="AProject">The project to look up.</param>
    /// <returns>The tracker for AProject, or nil when it is not tracked.</returns>
    function FindProject( const AProject: IOTAProject ): TProjectParameters;
    /// <summary>The parameters of the selection, for showing or copying: a macro that cannot be resolved ( a regular
    /// expression or a file ) is an answer here, not an exception.</summary>
    /// <param name="AParams">Receives the resolved parameters; empty when False is returned.</param>
    /// <param name="AProblem">Receives why they cannot be resolved; empty when they can, or none are selected.</param>
    /// <returns>True when a parameter is selected and could be resolved.</returns>
    function TryGetShownParams( out AParams, AProblem: string ): Boolean;
    /// <summary>Detaches every tracked project ( each is freed as the IDE lets go of it ) and empties the list.  Each
    /// is detached even when another fails.</summary>
    /// <exception cref="Exception">The first failure, after every project has been detached.</exception>
    procedure DetachProjects;
    /// <summary>Popup-menu handler that opens (or creates and opens) the clicked .params file.</summary>
    /// <param name="Sender">The Edit File menu item.</param>
    procedure DoEditFileClick( Sender: TObject );
  protected
    /// <summary>Performs the initial parameter refresh once the window handle is available.</summary>
    procedure CreateWnd; override;
    /// <summary>Persists the new active parameter when the selection changes.</summary>
    procedure Change; override;
    /// <summary>Refreshes the parameter list when the control gains focus.</summary>
    /// <param name="Msg">The WM_SETFOCUS message.</param>
    procedure WMSetFocus( var Msg: TWMSetFocus ); message WM_SETFOCUS;
    /// <summary>Provides the resolved parameter string as the control's tooltip, with what is wrong, if anything is.</summary>
    /// <param name="Msg">The CM_HINTSHOW message whose hint text is set.</param>
    procedure CMHintShow( var Msg: TCMHintShow ); message CM_HINTSHOW;
    /// <summary>Copies the active resolved parameter string to the clipboard on Ctrl+C; says so when it cannot be
    /// resolved.</summary>
    /// <param name="Msg">The WM_COPY message.</param>
    procedure WMCopy( var Msg: TWMCopy ); message WM_COPY;

    /// <summary>Builds the right-click popup menu listing the editable .params files.</summary>
    /// <param name="Sender">The popup menu about to show.</param>
    procedure DoPopup( Sender: TObject );

    { IOTANotifier }
    /// <summary>IOTANotifier callback (after save); no-op.</summary>
    procedure AfterSave;
    /// <summary>IOTANotifier callback (before save); no-op.</summary>
    procedure BeforeSave;
    /// <summary>IOTANotifier callback fired when the IDE destroys the notifier.</summary>
    procedure Destroyed;
    /// <summary>IOTANotifier callback (modified); no-op.</summary>
    procedure Modified;

    { IOTAIDENotifier }
    /// <summary>Refreshes the parameter list when the active project changes.</summary>
    /// <param name="NotifyCode">The IDE file notification; only ofnActiveProjectChanged is handled.</param>
    /// <param name="FileName">The file the notification is about (not used).</param>
    /// <param name="Cancel">Left unchanged.</param>
    procedure FileNotification( NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean );
    /// <summary>IOTAIDENotifier callback (before compile); no-op.</summary>
    /// <param name="Project">The project about to be compiled (not used).</param>
    /// <param name="Cancel">Left unchanged.</param>
    procedure BeforeCompile( const Project: IOTAProject; var Cancel: Boolean ); overload;
    /// <summary>IOTAIDENotifier callback (after compile); no-op.</summary>
    /// <param name="Succeeded">Whether the compile succeeded (not used).</param>
    procedure AfterCompile( Succeeded: Boolean ); overload;

    /// <summary>Forces the design-time width on load.</summary>
    procedure Loaded; override;
    /// <summary>Reloads parameters and widens the dropdown to fit the longest item.</summary>
    procedure DropDown; override;
    /// <summary>Owner-drawing implementation that mirrors the platforms combo's font/brush.  While something is wrong with
    /// the files the choice has "(!)" before it.</summary>
    /// <param name="Index">The index of the item to draw.</param>
    /// <param name="Rect">The item's rectangle.</param>
    /// <param name="State">The item's owner-draw state.</param>
    procedure DrawItem( Index: Integer; Rect: TRect; State: TOwnerDrawState ); override;
  public
    /// <summary>Creates the control and registers the IOTAServices notifier.</summary>
    /// <param name="AOwner">The owning component (the IDE toolbar).</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Unregisters the IOTAServices notifier and frees the project tracker list.</summary>
    destructor Destroy; override;
    /// <summary>Refreshes the items from the active project's parameter list.</summary>
    /// <param name="ADestroyingProject">If non-nil, treated as already destroyed and skipped.</param>
    procedure UpdateStartParameters( const ADestroyingProject: IOTAProject );

    /// <summary>Returns the resolved parameter string for the active selection.</summary>
    /// <param name="Params">Receives the resolved parameter string.</param>
    /// <param name="AllowReload">True for a run: the files are read again first, and a problem that hides the user's choice
    /// is shown again, because the run then gets other parameters.</param>
    /// <returns>True when a non-default parameter is selected.</returns>
    /// <exception cref="Exception">A macro of the selected parameter cannot be resolved.</exception>
    class function GetActiveParams( var Params: string; AllowReload: Boolean ): Boolean; static;
    /// <summary>Returns True when no specific start parameter is selected.</summary>
    /// <returns>True when the default (project) parameters are in use.</returns>
    class function IsDefaultParams: Boolean; static;
    /// <summary>
    /// Text shown in the tooltip when this IDE cannot apply the selection to Run ( the 64-bit IDE,
    /// where the run hook cannot be installed ); empty when it can.
    /// </summary>
    property UnavailableNote: string read FUnavailableNote write FUnavailableNote;
  published
    /// <summary>Inherited Enabled, republished for IDE persistence.</summary>
    property Enabled;
    /// <summary>Inherited Visible, republished for IDE persistence.</summary>
    property Visible;
    /// <summary>Inherited Action, republished for IDE persistence.</summary>
    property Action;
    /// <summary>Inherited Left, republished for IDE persistence.</summary>
    property Left;
    /// <summary>Inherited Top, republished for IDE persistence.</summary>
    property Top;
    /// <summary>Inherited Width, republished for IDE persistence.</summary>
    property Width;
    /// <summary>Inherited Height, republished for IDE persistence.</summary>
    property Height;
  end;

implementation

uses
  Vcl.Forms, Vcl.Dialogs, System.IOUtils, FaultRules, IdeUnitSource, StartupNotices, TeardownSteps, ToolsAPIHelpers, IDEModules, FileActionsCore;

var
  GlobalStartParameterControl: TStartParameterControl;

type
  TFileMenuItem = class( TMenuItem )
  private
    FFileName: string;
  public
    property FileName: string read FFileName write FFileName;
  end;

  { TProjectParameters }

constructor TProjectParameters.Create( AOwner: TStartParameterControl; const AProject: IOTAProject );
begin
  inherited Create;
  FOwner            := AOwner;
  FProject          := AProject;
  FStartParams      := TProjectStartParams.Create;
  FStartParams.HasUnsavedEdits := function( AFile: string ): Boolean
    begin
      Result        := IsOpenWithChanges( AFile );
    end;
  // The destructor takes it out of the list again if the registration below fails
  FOwner.FProjectParams.Add( Self );
  // Registered last, after everything that could raise: once the IDE holds a reference, a failed constructor's Free
  // would raise an invalid pointer operation.  The remover keeps its own reference to the project, so it can still
  // remove the notifier after Destroyed has cleared FProject; Unregister and Abandon let go of it.
  FRegistration     := TIndexedLifetime.Create( nil, AProject.AddNotifier( Self ),
    procedure( const AIndex: Integer )
    begin
      AProject.RemoveNotifier( AIndex );
    end );
end;

destructor TProjectParameters.Destroy;
begin
  try
    if ( FOwner <> nil ) then
    begin
      FOwner.FProjectParams.Remove( Self );
      if ( Self = FOwner.FActiveParams ) then
      begin
        FOwner.FActiveParams := nil;
        FOwner.UpdateStartParameters( FProject );
      end;
    end;
    // Normally nil already: the IDE frees this object only after Destroyed ( Abandon ) or Detach
    TIndexedLifetime.ReleaseAndNil( FRegistration );
  finally
    FProject        := nil;
    // Never freed before: every project opened leaked its parameter list
    FStartParams.Free;
    inherited Destroy;
  end;
end;

procedure TProjectParameters.Detach;
begin
  FOwner            := nil;
  TIndexedLifetime.ReleaseAndNil( FRegistration );
end;

procedure TProjectParameters.AfterSave;
begin
end;

procedure TProjectParameters.BeforeSave;
begin
end;

function TProjectParameters.CheckOverwrite: Boolean;
begin
  Result            := True;
end;

procedure TProjectParameters.Destroyed;
begin
  // Hold a reference until this method returns: the IDE drops its own once the notifier is gone, and the fields
  // below must not be written after the object has been freed
  var oKeepAlive: IInterface := Self;
  // Nil while our own RemoveNotifier runs ( ReleaseAndNil clears the field first ).  Otherwise the IDE has removed
  // the notifier itself, and its index may already be another expert's, so it must not be removed again.
  if ( FRegistration <> nil ) then
    FRegistration.Abandon;
  if ( FOwner <> nil ) and ( Self = FOwner.FActiveParams ) then
  begin
    FOwner.FActiveParams := nil;
    FOwner.UpdateStartParameters( FProject );
  end;
  FProject          := nil;
end;

procedure TProjectParameters.Modified;
begin
end;

/// <summary>Copies one parameters file to the name of a project saved under another name.  A file already there is that
/// project's own, and is kept.  A copy that fails is named in Messages: the new project would otherwise just have no
/// parameters.</summary>
/// <param name="AOldName">The file; nothing is done when it does not exist.</param>
/// <param name="ANewName">Its new name.</param>
procedure CopyParamFile( const AOldName, ANewName: string );
begin
  if ( not FileExists( AOldName ) ) or SameFileName( AOldName, ANewName ) then
    Exit;
  if CopyFile( PChar( AOldName ), PChar( ANewName ), True ) then
    Exit;
  var LError        := Winapi.Windows.GetLastError;
  if LError <> ERROR_FILE_EXISTS then
    NoteInMessages( Format( 'Start Parameters: %s could not be copied to %s: %s ( Windows error %d )', [ AOldName, ANewName,
      SysErrorMessage( LError ), LError ] ) );
end;

procedure TProjectParameters.ModuleRenamed( const NewName: string );
begin
  // Copied, not moved: Save As leaves the original project in place, and it keeps its parameter files.  An
  // existing file of the new name is never overwritten.  A file that does not exist is simply not copied.
  var LOldName      := FStartParams.Parameters.FileName;
  if LOldName <> '' then
  begin
    var LNewName    := GetParamFileName( NewName );
    CopyParamFile( LOldName + '.local', LNewName + '.local' );
    CopyParamFile( LOldName, LNewName );
  end;
  // Every refresh follows the project's name, so the list moves to the new files
  if ( FOwner <> nil ) and ( Self = FOwner.FActiveParams ) then
    FOwner.UpdateStartParameters( nil );
end;

class function TProjectParameters.GetParamFileName( const AFileName: string ): string;
begin
  Result            := ChangeFileExt( AFileName, '.params' );
end;

procedure TProjectParameters.Refresh;
begin
  FStartParams.Refresh( GetParamFileName( Project.FileName ) );
end;

procedure TProjectParameters.Select( const AName: string );
begin
  // An editor showing a file would save what it held before the choice.  Only what was written: the reload is forced.
  // Also after a failure, which can come after the first of the two files.
  try
    FStartParams.Select( GetParamFileName( Project.FileName ), AName );
  except
    try
      RefreshOpenFiles( FStartParams.WrittenFiles );
    except
      // Named, not raised: it would take the place of why the choice was not saved
      on E: Exception do
        NoteInMessages( 'Start Parameters: an open file could not be read again: ' + E.Message );
    end;
    raise;
  end;
  RefreshOpenFiles( FStartParams.WrittenFiles );
end;

/// <summary>The teardown step that detaches one tracked project.  A routine of its own, so each step's closure
/// captures its own object, not the loop variable.</summary>
/// <param name="AParams">The project tracker to detach.</param>
/// <returns>A step that holds a reference across <c>Detach</c> and lets go of it after, which frees the tracker.
/// </returns>
function ProjectDetachStep( AParams: TProjectParameters ): TTeardownStep;
begin
  // Named from the .params file, not the project: building the steps must not ask the IDE anything that can raise
  Result            := TeardownStep( 'StartParameters ' + ExtractFileName( AParams.FStartParams.Parameters.FileName ),
    procedure
    begin
      var oKeepAlive: IInterface := AParams;
      AParams.Detach;
    end );
end;

{ TStartParameterControl }

constructor TStartParameterControl.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );
  GlobalStartParameterControl := Self;
  Style             := csOwnerDrawFixed;
  ItemHeight        := 16;
  DropDownCount     := 32;
  ShowHint          := True;
  Width             := 180;
  Height            := 21;

  FProjectParams    := TList<TProjectParameters>.Create;
  // The services are looked up again when removing, not held from here ( as the IDE notifier list does )
  FRegistration     := TIndexedLifetime.Create( nil, ( BorlandIDEServices as IOTAServices ).AddNotifier( Self ),
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAServices ).RemoveNotifier( AIndex );
    end );

  PopupMenu         := TPopupMenu.Create( Self );
  PopupMenu.OnPopup := DoPopup;
end;

destructor TStartParameterControl.Destroy;
begin
  if GlobalStartParameterControl = Self then
    GlobalStartParameterControl := nil;

  try
    try
      TIndexedLifetime.ReleaseAndNil( FRegistration );
    finally
      DetachProjects;
    end;
  finally
    FreeAndNil( FProjectParams );
    inherited Destroy;
  end;
end;

procedure TStartParameterControl.DetachProjects;
begin
  // The trackers are freed by the IDE letting go of them, never from here: they are reference-counted.  Each one's
  // link to this control is cut first, so it neither touches the list nor redraws a control being destroyed.
  FActiveParams     := nil;
  var aParams       := FProjectParams.ToArray;
  FProjectParams.Clear;
  // Every link cut before anything else runs, so no tracker can reach this control once it is freed
  for var oParams in aParams do
    oParams.FOwner  := nil;
  var aSteps: TArray<TTeardownStep>;
  SetLength( aSteps, Length( aParams ) );
  for var iIndex := 0 to High( aParams ) do
    aSteps[ iIndex ] := ProjectDetachStep( aParams[ iIndex ] );
  RunTeardown( aSteps, nil );
end;

procedure TStartParameterControl.Loaded;
begin
  inherited Loaded;
  Width             := 180;
end;

class function TStartParameterControl.GetActiveParams( var Params: string; AllowReload: Boolean ): Boolean;
begin
  Params            := '';
  // The files first: a list left at the default by a .params file that could not be read holds the stored choice again
  // once the file is repaired.  It can also rebuild the list and reset ItemIndex, so nothing is read before it.
  if AllowReload and ( GlobalStartParameterControl <> nil ) then
  begin
    // Told once, a choice the problem hides would leave every later run with other parameters and no word about it
    var LActive     := GlobalStartParameterControl.FActiveParams;
    if ( GlobalStartParameterControl.FProblem <> '' ) and ( LActive <> nil ) and LActive.StartParams.ChoiceUnavailable then
      LActive.StartParams.NoProblem;
    GlobalStartParameterControl.UpdateStartParameters( nil );
  end;
  Result            := not IsDefaultParams;
  if Result then
  begin
    var Obj         := GlobalStartParameterControl.Items.Objects[ GlobalStartParameterControl.ItemIndex ];
    Result          := Obj is TStartParam;
    if Result then
      Params        := TStartParam( Obj ).ResolvedValue;
  end;
end;

class function TStartParameterControl.IsDefaultParams: Boolean;
begin
  Result            := ( GlobalStartParameterControl = nil ) or not GlobalStartParameterControl.HandleAllocated or
    ( GlobalStartParameterControl.ItemIndex <= 0 );
end;

procedure TStartParameterControl.CreateWnd;
begin
  inherited CreateWnd;
  UpdateStartParameters( nil );
end;

procedure TStartParameterControl.Change;
var
  Param             : TStartParam;
  ActiveParamName   : string;
begin
  inherited Change;
  if ( FActiveParams <> nil ) and HandleAllocated then
  begin
    ActiveParamName := '';
    if ItemIndex > 0 then
    begin
      Param         := Items.Objects[ ItemIndex ] as TStartParam;
      if Param <> nil then
        ActiveParamName := Param.Name;
    end;

    // With what is saved, not what is shown: a choice whose Condition does not hold is shown as the default, and
    // picking the default then has to clear it
    if ActiveParamName <> FActiveParams.StartParams.StoredName then
    begin
      // A read-only or locked .params file (version control, a network share), or one that cannot be read, must
      // not raise out of a combo-box change on every selection: report it once.
      var Problem   := '';
      try
        try
          FActiveParams.Select( ActiveParamName );
        except
          // The files are edited by hand and hold XML, conditions and regular expressions, so they can fail in more
          // ways than a list of classes would name
          on E: EStartParameterIncludeError do
            Problem := E.Message;
          on E: Exception do
          begin
            if ( E is EAbort ) or IsOurFault( E ) then
              raise;
            Problem := 'The start-parameter selection could not be saved:' + #13#10#13#10 + E.Message;
          end;
        end;
        if Problem <> '' then
          MessageDlg( Problem, mtWarning, [ mbOK ], 0 );
      finally
        UpdateStartParameters( nil ); // Select may have freed the items Items.Objects[] points at
      end;
    end;
  end;
end;

procedure TStartParameterControl.Destroyed;
begin
  // Nil while our own RemoveNotifier runs ( ReleaseAndNil clears the field first, and the IDE calls Destroyed from
  // inside RemoveNotifier ).  Otherwise the IDE has removed the notifier itself, and its index may already be
  // another expert's, so it must not be removed again.
  if ( FRegistration <> nil ) then
    FRegistration.Abandon;
end;

procedure TStartParameterControl.DoEditFileClick( Sender: TObject );
var
  FileName          : string;
begin
  FileName          := ( Sender as TFileMenuItem ).FileName;
  if not FileExists( FileName ) then
  begin
    var Problem     := '';
    try
      TFile.WriteAllText( FileName, NewParamFileText( SameText( '.local', ExtractFileExt( FileName ) ) ), TEncoding.UTF8 );
    except
      on E: EStreamError do
        Problem     := E.Message;
      on E: EInOutError do
        Problem     := E.Message;
      on E: EOSError do
        Problem     := E.Message;
    end;
    if Problem <> '' then
    begin
      ShowMessage( 'Could not create the parameters file:'#13#10 + FileName + #13#10 + Problem );
      Exit;
    end;
  end;

  var ActionSvc: IOTAActionServices;
  if Supports( BorlandIDEServices, IOTAActionServices, ActionSvc ) then
    ActionSvc.OpenFile( FileName ); // the IDE shows its own message when it cannot
end;

procedure TStartParameterControl.DoPopup( Sender: TObject );
var
  ProjectBaseDir    : string;

  procedure AddFiles( const FileName: string; List: TStartParamList );
  var
    MenuItem        : TFileMenuItem;
    I               : Integer;
  begin
    MenuItem        := TFileMenuItem.Create( PopupMenu );
    if FileExists( FileName ) then
      MenuItem.Caption := Format( 'Edit %s', [ EscapeAmpersands( ExtractRelativePath( ProjectBaseDir, FileName ) ) ] )
    else
      MenuItem.Caption := Format( 'Create %s', [ EscapeAmpersands( ExtractRelativePath( ProjectBaseDir, FileName ) ) ] );
    MenuItem.FileName := FileName;
    MenuItem.OnClick := DoEditFileClick;
    PopupMenu.Items.Add( MenuItem );

    for I := 0 to List.Count - 1 do
      // An Include without its File names no file; its folder was offered
      if ( List[ I ] is TStartParamInclude ) and ( TStartParamInclude( List[ I ] ).FileName <> '' ) then
        AddFiles( TStartParamInclude( List[ I ] ).ResolvedFileName, TStartParamInclude( List[ I ] ).StartParamList );
  end;

var
  FileName          : string;
  MenuItem          : TMenuItem;
begin
  PopupMenu.Items.Clear;
  // Not a bare Reload: a .params file changed on disk frees every TStartParam, and Items.Objects[] would then
  // point at freed objects ( the hint and copy read them ).  UpdateStartParameters reloads and rebuilds the list.
  UpdateStartParameters( nil );
  if ( FActiveParams <> nil ) and ( FActiveParams.Project <> nil ) then
  begin
    ProjectBaseDir  := FActiveParams.Project.FileName;
    // Use the already-validated FActiveParams.Project rather than a fresh
    // GetActiveProject call, which could return nil/a different project here.
    FileName        := TProjectParameters.GetParamFileName( FActiveParams.Project.FileName );
    AddFiles( FileName, FActiveParams.StartParams.Parameters );
  end
  else
  begin
    MenuItem        := TMenuItem.Create( PopupMenu );
    MenuItem.Caption := 'No active project';
    MenuItem.Enabled := False;
    PopupMenu.Items.Add( MenuItem );
  end;
end;

procedure TStartParameterControl.DropDown;
begin
  // Not a bare Reload: a .params file changed on disk frees every TStartParam, and the list picked from would
  // hold freed objects.  UpdateStartParameters reloads, rebuilds the list and sets the drop-down width.
  UpdateStartParameters( nil );
  inherited DropDown;
end;

procedure TStartParameterControl.Modified;
begin
end;

procedure TStartParameterControl.AfterSave;
begin
end;

procedure TStartParameterControl.BeforeSave;
begin
end;

procedure TStartParameterControl.BeforeCompile( const Project: IOTAProject; var Cancel: Boolean );
begin
end;

procedure TStartParameterControl.AfterCompile( Succeeded: Boolean );
begin
end;

procedure TStartParameterControl.FileNotification( NotifyCode: TOTAFileNotification;
  const FileName: string; var Cancel: Boolean );
begin
  // The other notifications do not change which project is active
  if NotifyCode = ofnActiveProjectChanged then
    UpdateStartParameters( nil );
end;

function TStartParameterControl.FindProject( const AProject: IOTAProject ): TProjectParameters;
var
  I                 : Integer;
begin
  for I := 0 to FProjectParams.Count - 1 do
  begin
    Result          := FProjectParams[ I ];
    if Result.Project = AProject then
      Exit;
  end;
  Result            := nil;
end;

procedure TStartParameterControl.UpdateStartParameters( const ADestroyingProject: IOTAProject );
var
  Project           : IOTAProject;
  Index             : Integer;
  Param             : TStartParam;
  DropDownWidth, W  : Integer;
  cbPlatforms       : TCustomComboBox;
  Problem           : TObject;
  Notice            : string;
begin
  FActiveParams     := nil;
  Problem           := nil;
  Notice            := '';
  if not HandleAllocated then // *.dsk files cause this
    Exit;
  FProblem          := '';

  // The control is created without an owner, and the IDE inserts it into its main form only later: while a
  // project opens at start-up Owner is still nil ( an access violation that aborted the project load ).
  cbPlatforms       := nil;
  if Owner <> nil then
    cbPlatforms     := Owner.FindComponent( 'cbPlatforms' ) as TCustomComboBox;
  if cbPlatforms <> nil then
  begin
    Font.Assign( TComboBox( cbPlatforms ).Font );
    Brush.Assign( cbPlatforms.Brush );
  end;

  Items.BeginUpdate;
  try
    Items.Clear;
    Items.AddObject( '<Default Start Parameters>', nil );
    Index           := 0;
    try
      Project       := GetActiveProject;
      if ( Project <> nil ) and ( Project <> ADestroyingProject ) then
      begin
        FActiveParams := FindProject( Project );
        if FActiveParams = nil then
          FActiveParams := TProjectParameters.Create( Self, Project );
        try
          FActiveParams.Refresh;
        finally
          // Also after a file that could not be read: what the others declare can still be run
          for Param in FActiveParams.StartParams.Parameters.AvailableParams do
            Items.AddObject( Param.Name, Param );

          Index     := Items.IndexOf( FActiveParams.StartParams.SelectedName );
          if Index = -1 then
            Index   := 0;
        end;
        // After the list is filled: such an entry costs only itself
        FActiveParams.StartParams.RequireConditions;
        FActiveParams.StartParams.NoProblem;
      end;
    except
      on E: Exception do
      begin
        FProblem    := E.Message;
        // Once for the same files: this runs each time the control gets the focus, which closing the message does
        if ( FActiveParams = nil ) or FActiveParams.StartParams.IsNewProblem( E.Message ) then
        begin
          // A box over the splash screen would hold the start up, and what is wrong inside a file is raised only when it
          // is read, not again at the next refresh: so the notice is kept until the IDE is up.  A fault of ours is not held back.
          if IsWindowVisible( Application.MainFormHandle ) or IsOurFault( E ) then
            Problem := AcquireExceptionObject
          else
            Notice  := E.Message;
        end;
      end;
    end;
  finally
    Items.EndUpdate;
  end;
  ItemIndex         := Index;
  Invalidate; // the mark of a problem comes and goes with the same item selected

  DropDownWidth     := Width;
  Canvas.Font.Assign( Font );
  for Index := 0 to Items.Count - 1 do
  begin
    W               := Canvas.TextWidth( Items[ Index ] ) + 6;
    if W > DropDownWidth then
      DropDownWidth := W;
  end;
  SendMessage( Handle, CB_SETDROPPEDWIDTH, DropDownWidth, 0 );

  // Shown last, with the list complete: the message box lets the IDE run, and that can come back here
  if Notice <> '' then
    UserNotices.Add( Notice, nkWarning );
  if Problem <> nil then
    try
      raise Problem;
    except
      Application.HandleException( Self );
    end;
end;

procedure TStartParameterControl.DrawItem( Index: Integer; Rect: TRect; State: TOwnerDrawState );
var
  cbPlatforms       : TCustomComboBox;
begin
  TControlCanvas( Canvas ).UpdateTextFlags;
  if Assigned( OnDrawItem ) then
    OnDrawItem( Self, Index, Rect, State )
  else
  begin
    cbPlatforms     := nil;
    if Owner <> nil then // see UpdateStartParameters
      cbPlatforms   := Owner.FindComponent( 'cbPlatforms' ) as TCustomComboBox;
    if cbPlatforms <> nil then
    begin
      Font.Assign( TComboBox( cbPlatforms ).Font );
      Brush.Assign( cbPlatforms.Brush );
    end;
    Canvas.FillRect( Rect );
    if Index >= 0 then
      if odComboBoxEdit in State then
      begin //Visual state of the text in the edit control
        var LMark   := '';
        if FProblem <> '' then
          LMark     := '(!) ';
        Canvas.TextOut( Rect.Left + 1, Rect.Top + 1, LMark + Items[ Index ] );
      end
      else
        Canvas.TextOut( Rect.Left + 2, Rect.Top, Items[ Index ] ); //Visual state of the text(items) in the deployed list
  end;
end;

function TStartParameterControl.TryGetShownParams( out AParams, AProblem: string ): Boolean;
begin
  AProblem          := '';
  try
    Result          := GetActiveParams( AParams, False );
  except
    // The files are written by hand and a macro can read another file, so this can fail in more ways than a list of
    // classes would name
    on E: Exception do
    begin
      if ( E is EAbort ) or IsOurFault( E ) then
        raise;
      AParams       := '';
      AProblem      := 'These start parameters cannot be resolved: ' + E.Message;
      Result        := False;
    end;
  end;
end;

procedure TStartParameterControl.WMCopy( var Msg: TWMCopy );
var
  S, Unresolved     : string;
begin
  if TryGetShownParams( S, Unresolved ) then
    CopyTextToClipboard( S )
  else if Unresolved <> '' then
    MessageDlg( Unresolved, mtWarning, [ mbOK ], 0 )
  else
    inherited;
end;

procedure TStartParameterControl.WMSetFocus( var Msg: TWMSetFocus );
begin
  inherited;
  // UpdateStartParameters already reports its faults with Application.HandleException;
  // a bare except here would only mask genuine faults.
  UpdateStartParameters( nil );
end;

procedure TStartParameterControl.CMHintShow( var Msg: TCMHintShow );
var
  S, Unresolved     : string;
begin
  TryGetShownParams( S, Unresolved );
  // The note is shown whether or not a parameter is selected: the choice is not applied here either way
  for var LText in [ Unresolved, FProblem, FUnavailableNote ] do
    if LText <> '' then
    begin
      if S <> '' then
        S           := S + sLineBreak + sLineBreak;
      S             := S + LText;
    end;
  Msg.HintInfo.HintStr := S;
  Msg.Result        := Ord( S = '' ); // 1: no hint
end;

end.
