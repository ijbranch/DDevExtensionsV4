{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit DfmLinkGuard;

/// <summary>
/// DFM Link Guard: compares a form's <c>.dfm</c> file before and after every IDE save and writes a
/// warning to the Messages pane ( tab "DFM Link Guard" ) when the save removed a link to a component
/// of another module because that module no longer has the component, or while the module was not
/// loaded.  The IDE says nothing in the first case; the guard makes the loss visible at the
/// save that causes it.  The decision is in <c>DfmLinkGuardCore</c>; this unit only
/// snapshots the file, asks where the linked module lives and writes the message.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, ToolsAPI, PluginConfig,
  TreePages, ModuleData, DfmLinkGuardCore;

type
  /// <summary>Plug-in configuration and runtime of the DFM Link Guard.</summary>
  TDfmLinkGuardPlugin = class( TPluginConfig )
  private
    /// <summary>Backing field for <see cref="Active"/>.</summary>
    FActive: Boolean;
    /// <summary>Delivers each module's BeforeSave, AfterSave and Destroying.</summary>
    FModuleNotifier: TModuleDataNotifier;
    /// <summary>
    /// Module -> its <c>.dfm</c> bytes before the save in progress.  Keyed by the module, not the file name,
    /// so a Save As ( which renames the module between BeforeSave and AfterSave ) still finds its snapshot.
    /// </summary>
    FSnapshots: TDictionary<TModuleData, TBytes>;
    /// <summary><c>.dfm</c> file name -> its root name ( empty when unreadable ), for one AfterSave only; nil otherwise.</summary>
    FRootNames: TDictionary<string, string>;

    /// <summary>Snapshots the module's <c>.dfm</c> before the IDE writes it.</summary>
    /// <param name="Data">The module about to be saved.</param>
    procedure HandleBeforeSave( Data: TModuleData );
    /// <summary>Compares the saved <c>.dfm</c> with its snapshot and reports every lost link.</summary>
    /// <param name="Data">The module just saved.</param>
    procedure HandleAfterSave( Data: TModuleData );
    /// <summary>Forgets the snapshot of a module being closed ( a save that failed or was cancelled left it ).</summary>
    /// <param name="Data">The module being destroyed.</param>
    procedure HandleDestroying( Data: TModuleData );
    /// <summary>What a <c>.dfm</c> file says about a component; never raises for a file that cannot be read.</summary>
    /// <param name="DfmFileName">The linked module's <c>.dfm</c>.</param>
    /// <param name="ComponentName">The component's name in that module.</param>
    /// <returns>The answer; <c>ltUnknown</c> when the file cannot be read.</returns>
    function TargetIn( const DfmFileName, ComponentName: string ): TDfmLinkTarget;
    /// <summary>
    /// Why a link to <paramref name="ModuleName"/>.<paramref name="ComponentName"/> was removed.  The linked module is
    /// looked for among the open modules, then among the modules of the open projects, and its <c>.dfm</c> on disk is
    /// asked for the component ( an open module with unsaved changes is newer than its file, so it is not judged gone ).
    /// </summary>
    /// <param name="ModuleName">The linked module's root component name.</param>
    /// <param name="ComponentName">The component's name in that module.</param>
    /// <returns>The reason; <c>llDeliberate</c> also when the module is not found.</returns>
    function LossOf( const ModuleName, ComponentName: string ): TDfmLinkLoss;
    /// <summary>The root name of a <c>.dfm</c> file, read once per AfterSave.</summary>
    /// <param name="DfmFileName">The <c>.dfm</c> file.</param>
    /// <returns>The root's name; empty when the file is binary, unreadable or has no root.</returns>
    function CachedRootName( const DfmFileName: string ): string;
    /// <summary>Writes one line to the guard's Messages pane tab and brings the tab forward; never raises.</summary>
    /// <param name="FileName">The file the message is about ( double-click opens it ).</param>
    /// <param name="Text">The message.</param>
    procedure AddMessage( const FileName, Text: string );
  protected
    /// <summary>Sets the defaults: active.</summary>
    procedure Init; override;
    /// <summary>Returns the options page of this feature.</summary>
    /// <returns>A new page for the options dialog, which owns it.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Loads the settings and subscribes to module saves.</summary>
    constructor Create;
    /// <summary>Unsubscribes and frees the snapshots.</summary>
    destructor Destroy; override;
  published
    /// <summary>Master switch: when False no file is read and nothing is reported.</summary>
    property Active: Boolean read FActive write FActive;
  end;

/// <summary>Creates the plug-in on load and frees it on unload.</summary>
/// <param name="Unload">False to load the plug-in, True to unload it.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  Winapi.Windows, System.IOUtils, System.StrUtils, System.Generics.Defaults, Main, gllDfmCompare, IDEModules,
  FrmeOptionPageDfmLinkGuard;

const
  /// <summary>The Messages pane tab and message prefix.</summary>
  CGroupName        = 'DFM Link Guard';

var
  /// <summary>The plug-in instance while loaded.</summary>
  DfmLinkGuardPlugin: TDfmLinkGuardPlugin;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    DfmLinkGuardPlugin := TDfmLinkGuardPlugin.Create
  else
    FreeAndNil( DfmLinkGuardPlugin );
end;

/// <summary>The <c>.dfm</c> of a module file, when it has one.</summary>
/// <param name="ModuleFileName">The module's file name ( usually the <c>.pas</c> ).</param>
/// <returns>The <c>.dfm</c> file name; empty when there is none on disk.</returns>
function DfmFileOf( const ModuleFileName: string ): string;
begin
  Result            := '';
  if ModuleFileName = '' then Exit;
  var sDfm          := ChangeFileExt( ModuleFileName, '.dfm' );
  if FileExists( sDfm ) then Result := sDfm;
end;

{ TDfmLinkGuardPlugin }

constructor TDfmLinkGuardPlugin.Create;
begin
  FSnapshots        := TDictionary<TModuleData, TBytes>.Create;

  FModuleNotifier   := TModuleDataNotifier.Create;
  FModuleNotifier.BeforeSave := HandleBeforeSave;
  FModuleNotifier.AfterSave := HandleAfterSave;
  FModuleNotifier.Destroying := HandleDestroying;

  inherited Create( AppDataDirectory + '\DfmLinkGuard.xml', 'DfmLinkGuard' );
end;

destructor TDfmLinkGuardPlugin.Destroy;
begin
  FModuleNotifier.Free;
  FSnapshots.Free;
  inherited Destroy;
end;

procedure TDfmLinkGuardPlugin.Init;
begin
  inherited Init;
  FActive           := True;
end;

function TDfmLinkGuardPlugin.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'DFM Link Guard', TFrameOptionPageDfmLinkGuard, Self );
end;

procedure TDfmLinkGuardPlugin.HandleBeforeSave( Data: TModuleData );
begin
  if not Active then Exit;
  var sDfm          := DfmFileOf( Data.Filename );
  if sDfm = '' then Exit;
  try
    FSnapshots.AddOrSetValue( Data, ReadDfmFile( sDfm ) );
  except
    // A save notification must never raise into the IDE ( it could abort the save ); say so instead.
    on E: Exception do
    begin
      FSnapshots.Remove( Data );
      AddMessage( Data.Filename, 'Could not read ' + ExtractFileName( sDfm ) + ' before the save, so this save is not checked: ' +
        E.ClassName + ': ' + E.Message );
    end;
  end;
end;

procedure TDfmLinkGuardPlugin.HandleAfterSave( Data: TModuleData );
begin
  var aOld          : TBytes;
  if not FSnapshots.TryGetValue( Data, aOld ) then Exit; // not snapshotted: inactive or no .dfm
  FSnapshots.Remove( Data );
  var sDfm          := DfmFileOf( Data.Filename ); // after a Save As, the new name
  if not Active or ( sDfm = '' ) then Exit;

  FRootNames        := TDictionary<string, string>.Create( TIStringComparer.Ordinal );
  try
    try
      var aNew      := ReadDfmFile( sDfm );
      if IsBinaryDfm( aOld ) or IsBinaryDfm( aNew ) then Exit;
      var sOld      := LinkTextOf( aOld );
      var sNew      := LinkTextOf( aNew );
      if sOld = sNew then Exit;

      for var rLink in FindLostModuleLinks( sOld, sNew, nil ) do
      begin
        var eLoss   := LossOf( rLink.ModuleName, rLink.ComponentName );
        if eLoss <> llDeliberate then AddMessage( Data.Filename, FormatLostLinkMessage( rLink, eLoss ) );
      end;
    except
      // A save notification must never raise into the IDE; say so instead of staying silent.
      on E: Exception do
        AddMessage( Data.Filename, 'Could not check ' + ExtractFileName( sDfm ) + ' for lost links: ' + E.ClassName + ': ' + E.Message );
    end;
  finally
    FreeAndNil( FRootNames );
  end;
end;

procedure TDfmLinkGuardPlugin.HandleDestroying( Data: TModuleData );
begin
  FSnapshots.Remove( Data );
end;

function TDfmLinkGuardPlugin.CachedRootName( const DfmFileName: string ): string;
begin
  if FRootNames.TryGetValue( DfmFileName, Result ) then Exit;
  Result            := '';
  try
    var aBytes      := ReadDfmFile( DfmFileName );
    if not IsBinaryDfm( aBytes ) then Result := DfmRootName( LinkTextOf( aBytes ) );
  except
    // One unreadable file ( locked by a scanner or a sync tool, or gone ) must not abort the whole check:
    // it counts as not this module.  Nor must one whose bytes are not the text its mark says.
    on EInOutError do ;
    on EStreamError do ;
    on EEncodingError do ;
  end;
  FRootNames.Add( DfmFileName, Result );
end;

function TDfmLinkGuardPlugin.TargetIn( const DfmFileName, ComponentName: string ): TDfmLinkTarget;
begin
  Result            := ltUnknown;
  try
    Result          := LinkTargetOf( LinkTextOf( ReadDfmFile( DfmFileName ) ), ComponentName );
  except
    on EInOutError do ;
    on EStreamError do ;
    on EEncodingError do ;
  end;
end;

function TDfmLinkGuardPlugin.LossOf( const ModuleName, ComponentName: string ): TDfmLinkLoss;
var
  intfModules       : IOTAModuleServices;
begin
  if not Supports( BorlandIDEServices, IOTAModuleServices, intfModules ) then Exit( llDeliberate );

  var aCandidates   : TArray<TDfmLinkCandidate> := nil;
  var aSeen         : TArray<string> := nil;

  // The open modules ( project files aside ) whose .dfm root is the linked module.
  for var iI := 0 to intfModules.ModuleCount - 1 do
  begin
    var intfModule  := intfModules.Modules[ iI ];
    if Supports( intfModule, IOTAProject ) or Supports( intfModule, IOTAProjectGroup ) then Continue;
    var sDfm        := DfmFileOf( intfModule.FileName );
    if ( sDfm = '' ) or not SameText( CachedRootName( sDfm ), ModuleName ) then Continue;
    var eTarget     := TargetIn( sDfm, ComponentName );
    if ( eTarget = ltGone ) and IsModuleModified( intfModule ) then eTarget := ltUnknown;
    aCandidates     := aCandidates + [ TDfmLinkCandidate.Make( True, eTarget ) ];
    aSeen           := aSeen + [ sDfm ];
  end;

  // The open projects' modules that are not open themselves.
  for var iI := 0 to intfModules.ModuleCount - 1 do
  begin
    var intfProject : IOTAProject;
    if not Supports( intfModules.Modules[ iI ], IOTAProject, intfProject ) then Continue;
    for var iJ := 0 to intfProject.GetModuleCount - 1 do
    begin
      var intfInfo  := intfProject.GetModule( iJ );
      if ( intfInfo = nil ) or not SameText( intfInfo.FormName, ModuleName ) then Continue;
      var sDfm      := DfmFileOf( intfInfo.FileName );
      if ( sDfm = '' ) or MatchText( sDfm, aSeen ) or not SameText( CachedRootName( sDfm ), ModuleName ) then Continue;
      aCandidates   := aCandidates + [ TDfmLinkCandidate.Make( False, TargetIn( sDfm, ComponentName ) ) ];
      aSeen         := aSeen + [ sDfm ];
    end;
  end;

  Result            := LinkLossOf( aCandidates );
end;

procedure TDfmLinkGuardPlugin.AddMessage( const FileName, Text: string );
var
  intfMessages      : IOTAMessageServices;
begin
  try
    if not Supports( BorlandIDEServices, IOTAMessageServices, intfMessages ) then Exit;
    // Looked up on every message, never kept: the user can close the tab ( or the IDE remove the group )
    // between two saves, and a kept group would then be a dead one.
    var intfGroup   := intfMessages.GetGroup( CGroupName );
    if intfGroup = nil then intfGroup := intfMessages.AddMessageGroup( CGroupName );
    var pLineRef    : Pointer;
    intfMessages.AddToolMessage( FileName, Text, CGroupName, 0, 0, nil, pLineRef, intfGroup );
    intfMessages.ShowMessageView( intfGroup );
  except
    // Called from IDE notifications that must not raise; with the Messages pane itself failing, the debug
    // output is the only place left to say it.
    on E: Exception do
      OutputDebugString( PChar( 'DDevExtensions DFM Link Guard: could not write to the Messages pane: ' + E.ClassName + ': ' +
        E.Message + ' ( message: ' + Text + ' )' ) );
  end;
end;

end.
