{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}
{$A+,B-,C+,D+,E-,F-,G+,H+,I+,J-,K-,L+,M-,N-,O+,P+,Q-,R-,S-,T-,U-,V+,W-,X+,Y+,Z1}

unit ToolsAPIHelpers;

/// <summary>
/// Higher-level helpers built on top of the open ToolsAPI: locating the active project,
/// reading source out of edit buffers as UTF-8, querying the form-resource type of a unit,
/// creating new IDE toolbars, navigating the component palette and resolving env-option paths
/// for a particular platform/personality.
/// </summary>

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Contnrs, ToolsAPI, Vcl.Controls, Vcl.Graphics, Vcl.ActnList,
  Vcl.CategoryButtons, PaletteAPI,
  PlatformAPI,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Forms, Vcl.ImgList, IDEHooks, System.TypInfo, Vcl.Menus, MenuIcons;

/// <summary>Locates a TMenuItem on the IDE main form by component name.</summary>
/// <param name="Name">Component name of the menu item.</param>
/// <returns>The menu item, or nil when it does not exist or the IDE has no main form (start-up, shutdown).</returns>
function FindMenuItem( const Name: string ): TMenuItem;
/// <summary>Writes a note to the Messages view, never a dialog, since a feature can call it while the IDE loads; when
/// the IDE has no message services yet, to the debugger output instead.</summary>
/// <param name="AText">The note.</param>
procedure NoteInMessages( const AText: string );
/// <summary>Writes a note to a tab of its own in the Messages view, made the first time; when the IDE has no message
/// services, to the debugger output instead.  The tab is looked up at every note, never kept:  the user can close it.
/// </summary>
/// <param name="AGroup">The tab's name.</param>
/// <param name="AText">The note.</param>
/// <param name="AShow">Whether to bring the Messages view and the tab forward.</param>
procedure NoteInMessageGroup( const AGroup, AText: string; const AShow: Boolean );
/// <summary>Gives a menu item in one of the IDE's menus its icon.  When the icon cannot be added the item stays without
/// one, with a note in the Messages view.</summary>
/// <param name="AItem">The menu item.</param>
/// <param name="AIcon">The icon.</param>
procedure SetMenuIcon( const AItem: TMenuItem; const AIcon: TMenuIcon );

/// <summary>A system colour as the IDE's theme shows it.</summary>
/// <param name="AColor">The system colour.</param>
/// <returns>The theme's colour for it, or the system's while the IDE is not themed.</returns>
function IDEThemeColor( const AColor: TColor ): TColor;

/// <summary>Returns the currently active IOTAProjectGroup, or nil when none is loaded.</summary>
/// <returns>The project group, or nil when none is open.</returns>
function GetActiveProjectGroup: IOTAProjectGroup;
/// <summary>The projects of a group.  Use it instead of the group's own index: for a member it could not load the IDE can
/// give no project.</summary>
/// <param name="AGroup">The group; nil gives an empty result.</param>
/// <returns>The projects in the group's order, without a member that has none: it can be shorter than the group.</returns>
function GroupProjects( const AGroup: IOTAProjectGroup ): TArray<IOTAProject>;
/// <summary>Returns the currently active IOTAProject (delegates to ToolsAPI.GetActiveProject).</summary>
/// <returns>The active project, or nil.</returns>
function GetActiveProject: IOTAProject;
/// <summary>Returns the IOTAModuleInfo entry of Project that matches Filename, or nil.</summary>
/// <param name="Project">Project to search.</param>
/// <param name="Filename">File name of the module.</param>
/// <returns>The module info, or nil.</returns>
function FindModuleInfo( Project: IOTAProject; const Filename: string ): IOTAModuleInfo;

/// <summary>Reads the entire source from an IOTASourceEditor as UTF-8 bytes.</summary>
/// <param name="Editor">Source editor; nil gives an empty result.</param>
/// <returns>The editor text, UTF-8 encoded.</returns>
function GetEditorSource( Editor: IOTASourceEditor ): UTF8String; overload;
/// <summary>Reads the entire source from an IOTAEditBuffer as UTF-8 bytes.</summary>
/// <param name="EditBuffer">Edit buffer; nil gives an empty result.</param>
/// <returns>The buffer text, UTF-8 encoded.</returns>
function GetEditorSource( EditBuffer: IOTAEditBuffer ): UTF8String; overload;
/// <summary>Saves the editor source to Filename. A UTF-8 BOM is written for Delphi 2005 and later.</summary>
/// <param name="EditBuffer">Buffer to save.</param>
/// <param name="Filename">Destination file; created or overwritten.</param>
/// <exception cref="EArgumentNilException">EditBuffer is nil; no file is made.</exception>
procedure SaveEditorSourceTo( EditBuffer: IOTAEditBuffer; const Filename: string ); overload; // UTF8 BOM is written for Delphi 2005+
/// <summary>Saves the editor source to OutStream. A UTF-8 BOM is written for Delphi 2005 and later.</summary>
/// <param name="EditBuffer">Buffer to save.</param>
/// <param name="OutStream">Destination stream.</param>
/// <exception cref="EArgumentNilException">Either is nil.</exception>
procedure SaveEditorSourceTo( EditBuffer: IOTAEditBuffer; OutStream: TStream ); overload; // UTF8 BOM is written for Delphi 2005+
/// <summary>Persists the .dfm form resource owned by FormEditor to a file.</summary>
/// <param name="FormEditor">Form editor.</param>
/// <param name="Filename">Destination file; created or overwritten.</param>
/// <exception cref="EArgumentNilException">FormEditor is nil; no file is made.</exception>
procedure SaveFormResourceTo( FormEditor: IOTAFormEditor; const Filename: string ); overload;
/// <summary>Persists the .dfm form resource owned by FormEditor to a stream.</summary>
/// <param name="FormEditor">Form editor.</param>
/// <param name="OutStream">Destination stream.</param>
/// <exception cref="EArgumentNilException">Either is nil.</exception>
procedure SaveFormResourceTo( FormEditor: IOTAFormEditor; OutStream: TStream ); overload;

/// <summary>Returns the qualified unit name declared inside a .pas file by lexing the first 8 KB of the source.</summary>
/// <param name="FileName">Unit file.</param>
/// <returns>The unit name from the source, or the file name without extension when it is not a .pas file or has no unit clause.</returns>
function GetUnitNameFromFile( const FileName: string ): string;

/// <summary>Creates and returns a new IDE-style TToolBar parented to the IDE's main ControlBar.</summary>
/// <param name="Name">Component name.</param>
/// <param name="Caption">Toolbar caption.</param>
/// <param name="Visible">Initial visibility.</param>
/// <returns>The created toolbar, owned by the IDE's main form.</returns>
/// <exception cref="ENotSupportedException">Raised when the IDE has no ControlBar1 component, or no toolbar services.</exception>
function NewToolBar( const Name, Caption: string; Visible: Boolean = True ): TToolBar;

/// <summary>True when Project (or the active project when nil) is a C++Builder project.</summary>
/// <param name="Project">Project to test; nil tests the active project.</param>
/// <returns>True for a C++Builder project.</returns>
function IsCppPersonality( Project: IOTAProject ): Boolean;
/// <summary>True when Project (or the active project when nil) is a native Delphi project.</summary>
/// <param name="Project">Project to test; nil tests the active project.</param>
/// <returns>True for a Delphi project.</returns>
function IsDelphiPersonality( Project: IOTAProject ): Boolean;
/// <summary>True when Project (or the active project when nil) is a Delphi.NET project.</summary>
/// <param name="Project">Project to test; nil tests the active project.</param>
/// <returns>True for a Delphi.NET project.</returns>
function IsDelphiNetPersonality( Project: IOTAProject ): Boolean;

/// <summary>Returns the TCategoryButtons control hosting the IDE component palette, or nil when not present.</summary>
/// <returns>The palette control, or nil when the IDE has none.</returns>
function GetComponentPalette: TCategoryButtons;
/// <summary>Returns the Categories property of Palette using RTTI.</summary>
/// <param name="Palette">The component palette control.</param>
/// <returns>Its button categories.</returns>
function GetPaletteCategories( Palette: TCategoryButtons ): TButtonCategories;

/// <summary>Returns the IOTAEditor for the currently focused module's current editor view.</summary>
/// <returns>The current editor, or nil when no module is open.</returns>
function GetCurrentEditor: IOTAEditor;
/// <summary>Programmatically clicks PalItem on the component palette and optionally triggers component creation.</summary>
/// <param name="PalItem">Palette item to focus, or nil to revert to the selector tool.</param>
/// <param name="ExecuteItem">When True, releases the selection so a click on the form designer drops the component.</param>
procedure SelectComponentPalette( PalItem: TButtonItem; ExecuteItem: Boolean );

/// <summary>Returns the value of an env-option path (such as Search Path or Browsing Path) for AProject's current platform;
/// in the 64-bit IDE for the IDE's current platform, see <see cref="GetPlatformEnvOptionPaths"/>.</summary>
/// <param name="AProject">Project whose platform and personality are used; nil means Win32 Delphi.</param>
/// <param name="AOptionName">Option name, such as "BrowsingPath".</param>
/// <returns>The option value; empty when unset.</returns>
function GetProjectEnvOptionPaths( const AProject: IOTAProject; const AOptionName: string ): string;
/// <summary>Returns the value of an env-option path for the supplied platform/personality combination.  In the 64-bit IDE
/// both are ignored, and the value is that of the IDE's current platform: that IDE exports no way to ask for another's.
/// </summary>
/// <param name="APlatformName">Platform name; empty uses the general environment options.  32-bit IDE only.</param>
/// <param name="APersonality">Personality name.  32-bit IDE only.</param>
/// <param name="AOptionName">Option name.</param>
/// <returns>The option value; empty when unset.</returns>
function GetPlatformEnvOptionPaths( const APlatformName, APersonality, AOptionName: string ): string;

type
  /// <summary>Stand-in for vclide's TPropField that exposes its Variant Value via imported symbols.</summary>
  TPropField = class( TComponent )
  private
    /// <summary>Reads the field value via the IDE's TPropField.GetValue.</summary>
    /// <returns>The field value, read through the IDE's own accessor.</returns>
    function GetValue: Variant;
    /// <summary>Writes the field value via the IDE's TPropField.SetValue.</summary>
    /// <param name="Value">New field value.</param>
    procedure SetValue( const Value: Variant );
  public
    /// <summary>Variant value of the property field.</summary>
    property Value: Variant read GetValue write SetValue;
  end;

implementation

uses
  Winapi.Messages, IDEUtils, DelphiLexer, TextDecoding;

{ TPropField }

function TPropField.GetValue: Variant;
  external vclide_bpl name '@Idepropset@TPropField@GetValue$qqrv'{$IFDEF WIN64} delayed{$ENDIF};

procedure TPropField.SetValue( const Value: Variant );
  external vclide_bpl name '@Idepropset@TPropField@SetValue$qqrrx14System@Variant'{$IFDEF WIN64} delayed{$ENDIF};

{------------------------------------------------------------------------------------------------------------}

function FindMenuItem( const Name: string ): TMenuItem;
var
  Comp              : TComponent;
begin
  // No main form yet (early start-up) or any more (shutdown): there is no menu to search.
  if ( Application = nil ) or ( Application.MainForm = nil ) then
    Exit( nil );
  Comp              := Application.MainForm.FindComponent( Name );
  if ( Comp <> nil ) and ( Comp is TMenuItem ) then
    Result          := TMenuItem( Comp )
  else
    Result          := nil;
end;

procedure NoteInMessages( const AText: string );
var
  intfMessages      : IOTAMessageServices;
begin
  if Supports( BorlandIDEServices, IOTAMessageServices, intfMessages ) then
    intfMessages.AddTitleMessage( AText )
  else
    OutputDebugString( PChar( AText ) );
end;

procedure SetMenuIcon( const AItem: TMenuItem; const AIcon: TMenuIcon );
begin
  // An icon is decoration: whatever goes wrong with it must not stop the feature that is adding its item
  try
    var Images      := LoadMenuIcon( AIcon );
    try
      // The IDE keeps copies, in a list every plug-in adds to: hence the prefix in the name
      AItem.ImageIndex := ( BorlandIDEServices as INTAServices ).AddImage( 'DDevExtensions.' + MenuIconNames[ AIcon ], Images );
    finally
      FreeMenuIcon( Images );
    end;
  except
    on E: Exception do
      NoteInMessages( Format( 'DDevExtensions: the menu icon %s could not be added: %s: %s',
        [ MenuIconNames[ AIcon ], E.ClassName, E.Message ] ) );
  end;
end;

procedure NoteInMessageGroup( const AGroup, AText: string; const AShow: Boolean );
var
  intfMessages      : IOTAMessageServices;
begin
  if not Supports( BorlandIDEServices, IOTAMessageServices, intfMessages ) then
  begin
    OutputDebugString( PChar( AText ) );
    Exit;
  end;
  var intfGroup     := intfMessages.GetGroup( AGroup );
  if intfGroup = nil then
    intfGroup       := intfMessages.AddMessageGroup( AGroup );
  intfMessages.AddTitleMessage( AText, intfGroup );
  if AShow then
    intfMessages.ShowMessageView( intfGroup );
end;

function GroupProjects( const AGroup: IOTAProjectGroup ): TArray<IOTAProject>;
begin
  Result            := nil;
  if AGroup = nil then
    Exit;
  for var I := 0 to AGroup.ProjectCount - 1 do
  begin
    var Project     := AGroup.Projects[ I ];
    if Project <> nil then
      Result        := Result + [ Project ];
  end;
end;

function GetActiveProjectGroup: IOTAProjectGroup;
var
  ModuleServices    : IOTAModuleServices;
  i                 : Integer;
begin
  Result            := nil;
  if Assigned( BorlandIDEServices ) then
  begin
    ModuleServices  := BorlandIDEServices as IOTAModuleServices;
    for i := 0 to ModuleServices.ModuleCount - 1 do
      if System.SysUtils.Supports( ModuleServices.Modules[ i ], IOTAProjectGroup, Result ) then
        Break;
  end;
end;

function GetActiveProject: IOTAProject;
begin
  Result            := ToolsAPI.GetActiveProject;
end;

function FindModuleInfo( Project: IOTAProject; const Filename: string ): IOTAModuleInfo;
begin
  Result            := Project.FindModuleInfo( Filename );
end;

/// <summary>
/// Reads everything Reader holds as UTF-8.  The result grows geometrically and is trimmed once at
/// the end; growing it by one chunk per read copied the whole text again on every chunk
/// ( measured: 20 MB 31.3 ms before, 20.6 ms after; 5 MB 7.1 ms / 5.2 ms ).
/// </summary>
/// <param name="Reader">Editor reader, or nil.</param>
/// <returns>The buffer text, or an empty string when Reader is nil.</returns>
function ReadAllEditorText( const Reader: IOTAEditReader ): UTF8String;
const
  MaxBufSize        = 15872; // The C++ compiler uses this number of bytes for read operations and the IDE requires this
var
  Buf               : array[ 0..MaxBufSize ] of AnsiChar;
begin
  Result            := '';
  if ( Reader = nil ) then
    Exit;

  var iUsed         := 0;
  var iRead: Integer;
  repeat
    iRead           := Reader.GetText( iUsed, Buf, MaxBufSize );
    if ( iRead > 0 ) then
    begin
      if ( iUsed + iRead > Length( Result ) ) then
        SetLength( Result, ( iUsed + iRead ) * 2 );
      Move( Buf[ 0 ], Result[ iUsed + 1 ], iRead );
      Inc( iUsed, iRead );
    end;
  until iRead < MaxBufSize;
  SetLength( Result, iUsed );
end;

function GetEditorSource( Editor: IOTASourceEditor ): UTF8String;
begin
  if ( Editor = nil ) then
    Exit( '' );
  Result            := ReadAllEditorText( Editor.CreateReader );
end;

function GetEditorSource( EditBuffer: IOTAEditBuffer ): UTF8String;
begin
  if ( EditBuffer = nil ) then
    Exit( '' );
  Result            := ReadAllEditorText( EditBuffer.CreateReader );
end;

procedure SaveEditorSourceTo( EditBuffer: IOTAEditBuffer; const Filename: string );
// UTF8 BOM is written for Delphi 2005+
var
  FileStream        : TFileStream;
begin
  if EditBuffer = nil then
    raise EArgumentNilException.Create( 'SaveEditorSourceTo needs an editor' ); // before the file is made
  FileStream        := TFileStream.Create( Filename, fmCreate );
  try
    SaveEditorSourceTo( EditBuffer, FileStream );
  finally
    FileStream.Free;
  end;
end;

procedure SaveEditorSourceTo( EditBuffer: IOTAEditBuffer; OutStream: TStream );
// UTF8 BOM is written for Delphi 2005+
begin
  if ( EditBuffer = nil ) or ( OutStream = nil ) then
    raise EArgumentNilException.Create( 'SaveEditorSourceTo needs an editor and a stream' );
  WriteUtf8Source( OutStream, GetEditorSource( EditBuffer ) );
end;

procedure SaveFormResourceTo( FormEditor: IOTAFormEditor; const Filename: string );
begin
  // Through memory: whether the IDE checks how much of the form a full disk took is not known, SaveToFile does
  var oStream       := TMemoryStream.Create;
  try
    SaveFormResourceTo( FormEditor, oStream );
    oStream.SaveToFile( Filename );
  finally
    oStream.Free;
  end;
end;

procedure SaveFormResourceTo( FormEditor: IOTAFormEditor; OutStream: TStream );
begin
  if ( FormEditor = nil ) or ( OutStream = nil ) then
    raise EArgumentNilException.Create( 'SaveFormResourceTo needs a form editor and a stream' );
  FormEditor.GetFormResource( TStreamAdapter.Create( OutStream ) );
end;

function GetUnitNameFromFile( const FileName: string ): string;
begin
  Result            := '';
  // 8 KB: room for a long header comment before "unit"
  if SameText( ExtractFileExt( FileName ), '.pas' ) then
    Result          := UnitNameInSource( LoadTextFileToUtf8String( FileName, 8192 ) );
  if Result = '' then
    Result          := ChangeFileExt( ExtractFileName( FileName ), '' );
end;

function NewToolBar( const Name, Caption: string; Visible: Boolean ): TToolBar;
type
  TToolbarClass = class of TToolBar;
var
  ControlBar        : TControlBar;
  ToolBarClass      : TToolbarClass;
  Services          : INTAServices;
begin
  ControlBar        := TControlBar( Application.MainForm.FindComponent( 'ControlBar1' ) );
  if ControlBar <> nil then
  begin
    if not Supports( BorlandIDEServices, INTAServices, Services ) then
      raise ENotSupportedException.Create( 'The IDE has no toolbar services' );

    ToolBarClass    := TToolBar;
    var oStandard   := Services.GetToolBar( sStandardToolBar );
    if oStandard <> nil then
      ToolBarClass  := TToolBarClass( oStandard.ClassType );

    Result          := ToolBarClass.Create( Application.MainForm ); // BDS: inserts the toolbar into the popupmenu and the dialog
    Result.Name     := Name;
    Result.Caption  := Caption;
    Result.EdgeBorders := [ ];
    Result.Left     := MaxInt;
    Result.Flat     := True;
    Result.AutoSize := True;
    Result.Visible  := Visible;
    Result.Parent   := ControlBar;
    Result.Images   := Services.ImageList;
  end
  else
    raise ENotSupportedException.Create( 'No ControlBar was found' );
end;

function GetComponentPalette: TCategoryButtons;
var
  ToolForm          : TForm;
begin
  ToolForm          := TForm( Application.FindComponent( 'ToolForm' ) );
  if ToolForm <> nil then
    Result          := TCategoryButtons( ToolForm.FindComponent( 'Palette' ) )
  else
    Result          := nil;
end;

function GetCurrentEditor: IOTAEditor;
var
  Module            : IOTAModule;
begin
  Module            := ( BorlandIDEServices as IOTAModuleServices ).CurrentModule;
  if Module <> nil then
    Result          := Module.CurrentEditor
  else
    Result          := nil;
end;

{--------------------------------------------------------------------------------------------------}

function GetPaletteCategories( Palette: TCategoryButtons ): TButtonCategories;
begin
  Result            := TButtonCategories( GetObjectProp( Palette, 'Categories', TCollection ) );
end;

type
  TOpenCategoryButtons = class( TCategoryButtons );

procedure SelectComponentPalette( PalItem: TButtonItem; ExecuteItem: Boolean );
var
  CurrentEditor     : IOTAEditor;
  Palette           : TCategoryButtons;
  SelectorButton    : TToolButton;
begin
  Palette           := GetComponentPalette;
  if Palette <> nil then
  begin
    if PalItem <> nil then
    begin
      Palette.SelectedItem := PalItem;
      Palette.FocusedItem := PalItem;
      TOpenCategoryButtons( Palette ).DoItemClicked( PalItem );
      if ExecuteItem then
      begin
        Palette.SelectedItem := nil;

        // activate the editor
        CurrentEditor := GetCurrentEditor;
        if CurrentEditor <> nil then
          CurrentEditor.Show; // does not focus the form when in docked form designer mode
      end;
    end
    else
    begin
      SelectorButton := TToolButton( Palette.Owner.FindComponent( 'tbSelector' ) );
      if SelectorButton <> nil then
        SelectorButton.Click
      else
      begin
        Palette.SelectedItem := nil;
        Palette.FocusedItem := nil;
      end;
    end;
  end;
end;

function IsCppPersonality( Project: IOTAProject ): Boolean;
begin
  if Project = nil then
    Project         := GetActiveProject;
  Result            := ( Project <> nil ) and ( Project.Personality = sCBuilderPersonality );
end;

function IsDelphiPersonality( Project: IOTAProject ): Boolean; // Win32
begin
  if Project = nil then
    Project         := GetActiveProject;
  Result            := ( Project <> nil ) and ( Project.Personality = sDelphiPersonality );
end;

function IsDelphiNetPersonality( Project: IOTAProject ): Boolean;
begin
  if Project = nil then
    Project         := GetActiveProject;
  Result            := ( Project <> nil ) and ( Project.Personality = sDelphiDotNetPersonality );
end;

type
  PObject = ^TObject;

  TPlatformManager = class( TObject )
  public
    function GetEnvOptions( const APlatform, APersonality: string ): PObject;
  end;

function PlatformManager: TPlatformManager;
  external coreide_bpl name '@Platforms@PlatformManager$qqrv'{$IFDEF WIN64} delayed{$ENDIF};
function TPlatformManager.GetEnvOptions( const APlatform: string; const APersonality: string ): PObject;
  external coreide_bpl name '@Platforms@TPlatformManager@GetEnvOptions$qqrx20System@UnicodeStringt1'{$IFDEF WIN64} delayed{$ENDIF};

function GetProjectEnvOptionPaths( const AProject: IOTAProject; const AOptionName: string ): string;
var
  PlatformName      : string;
  Personality       : string;
begin
  if AProject = nil then
  begin
    PlatformName    := cWin32Platform;
    Personality     := sDelphiPersonality;
  end
  else
  begin
    PlatformName    := AProject.CurrentPlatform;
    Personality     := AProject.Personality;
  end;
  Result            := GetPlatformEnvOptionPaths( PlatformName, Personality, AOptionName );
end;

function GetPlatformEnvOptionPaths( const APlatformName, APersonality, AOptionName: string ): string;
var
  EnvOptions        : IOTAEnvironmentOptions;
{$IFNDEF CPUX64}
  PlatformEnvOptionsPtr: PObject;
  PropFieldPtr      : ^TPropField;
{$ENDIF}
begin
  // Not on Win64: the 64-bit coreide exports neither PlatformManager nor TPlatformManager.GetEnvOptions, and
  // those delayed imports fail when called ( the File Selector then failed to open ).  The 64-bit IDE reads
  // the paths through IOTAEnvironmentOptions below, which answers for the IDE's current platform.
{$IFNDEF CPUX64}
  if APlatformName <> '' then
  begin
    PlatformEnvOptionsPtr := PlatformManager.GetEnvOptions( APlatformName, APersonality );
    if ( PlatformEnvOptionsPtr <> nil ) and ( PlatformEnvOptionsPtr^ <> nil ) and
      InheritsFromClassName( PlatformEnvOptionsPtr^, 'TAddInOptions' ) then
    begin
      PropFieldPtr  := PlatformEnvOptionsPtr^.FieldAddress( AOptionName );
      if ( PropFieldPtr <> nil ) and ( PropFieldPtr^ <> nil ) and InheritsFromClassName( PropFieldPtr^, 'TPropField' ) then
      begin
        Result      := VarToStrDef( PropFieldPtr^.Value, '' );
        Exit;
      end;
    end;
  end;
{$ENDIF}
  EnvOptions        := ( BorlandIDEServices as IOTAServices ).GetEnvironmentOptions;
  Result            := VarToStrDef( EnvOptions.Values[ AOptionName ], '' );
end;

function IDEThemeColor( const AColor: TColor ): TColor;
var
  intfTheming       : IOTAIDEThemingServices;
begin
  if Supports( BorlandIDEServices, IOTAIDEThemingServices, intfTheming ) and intfTheming.IDEThemingEnabled then
    Result          := intfTheming.StyleServices.GetSystemColor( AColor )
  else
    Result          := ColorToRGB( AColor );
end;

end.

