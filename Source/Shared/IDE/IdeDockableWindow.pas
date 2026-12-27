{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IdeDockableWindow;

/// <summary>The base of a window of ours that docks in the IDE and is kept in its desktops.  Written from the IDE's
/// own <c>INTACustomDockableForm</c> and from the windows that use it ( 4.4.16 ).  A descendant says what the window is
/// called, how desktops know it and which frame fills it; everything else has a plain answer here.</summary>

interface

uses
  System.SysUtils, System.IniFiles, Vcl.Forms, Vcl.ActnList, Vcl.ImgList, Vcl.Menus, Vcl.ComCtrls,
  DesignIntf, ToolsAPI;

type
  /// <summary>A dockable window's registration with the IDE.  It registers itself when made; hold it through
  /// <c>INTACustomDockableForm</c> until <see cref="Unregister"/> has run.</summary>
  TIdeDockableWindow = class( TInterfacedObject, INTACustomDockableForm )
  private
    /// <summary>The IDE's services the window is registered with; nil before the registration and after
    /// <see cref="Unregister"/>.  Kept, so that taking it out does not depend on what the IDE still offers then.</summary>
    FServices: INTAServices;
  public
    /// <summary>Makes the registration and hands it to the IDE.</summary>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE offers no <c>INTAServices</c>.</exception>
    constructor Create;
    /// <summary>Takes the registration out of the IDE, which frees the window it made for it and the frame in it.  A
    /// failure is raised, never swallowed.</summary>
    /// <exception cref="System.SysUtils.EInvalidOpException">It is not registered.</exception>
    procedure Unregister;
    /// <summary>Asks the IDE to make the window; the IDE answers with <see cref="FrameCreated"/>.</summary>
    /// <exception cref="System.SysUtils.EInvalidOpException">It is not registered.</exception>
    procedure OpenWindow;
    /// <summary>The window's caption.</summary>
    /// <returns>The caption.</returns>
    function GetCaption: string; virtual; abstract;
    /// <summary>The name desktops know the window by; never translated.</summary>
    /// <returns>The identifier.</returns>
    function GetIdentifier: string; virtual; abstract;
    /// <summary>The frame the IDE puts into the window.</summary>
    /// <returns>The frame class.</returns>
    function GetFrameClass: TCustomFrameClass; virtual; abstract;
    /// <summary>The IDE has made the frame: it is given the IDE's theme.</summary>
    /// <param name="AFrame">The frame.</param>
    procedure FrameCreated( AFrame: TCustomFrame ); virtual;
    /// <summary>Actions for the window's right-click menu.</summary>
    /// <returns>Nil: only the IDE's own items.</returns>
    function GetMenuActionList: TCustomActionList; virtual;
    /// <summary>Images for <see cref="GetMenuActionList"/>.</summary>
    /// <returns>Nil.</returns>
    function GetMenuImageList: TCustomImageList; virtual;
    /// <summary>The right-click menu is about to show.</summary>
    /// <param name="PopupMenu">The menu; left as it is.</param>
    procedure CustomizePopupMenu( PopupMenu: TPopupMenu ); virtual;
    /// <summary>Actions for a toolbar in the window.</summary>
    /// <returns>Nil: no toolbar.</returns>
    function GetToolBarActionList: TCustomActionList; virtual;
    /// <summary>Images for <see cref="GetToolBarActionList"/>.</summary>
    /// <returns>Nil.</returns>
    function GetToolBarImageList: TCustomImageList; virtual;
    /// <summary>The toolbar has been filled.</summary>
    /// <param name="ToolBar">The toolbar; left as it is.</param>
    procedure CustomizeToolBar( ToolBar: TToolBar ); virtual;
    /// <summary>A desktop is being saved; the IDE keeps the window's place itself.</summary>
    /// <param name="Desktop">The desktop file.</param>
    /// <param name="Section">The window's section in it.</param>
    /// <param name="IsProject">True for a project's desktop.</param>
    procedure SaveWindowState( Desktop: TCustomIniFile; const Section: string; IsProject: Boolean ); virtual;
    /// <summary>A desktop is being loaded; the IDE places the window itself.</summary>
    /// <param name="Desktop">The desktop file.</param>
    /// <param name="Section">The window's section in it.</param>
    procedure LoadWindowState( Desktop: TCustomIniFile; const Section: string ); virtual;
    /// <summary>Which of the IDE's edit commands ( Copy, Paste, ... ) the window can take now.</summary>
    /// <returns>None.</returns>
    function GetEditState: TEditState; virtual;
    /// <summary>One of the IDE's edit commands was chosen.</summary>
    /// <param name="Action">The command.</param>
    /// <returns>False: not handled, so the keys reach the window's controls.</returns>
    function EditAction( Action: TEditAction ): Boolean; virtual;
  end;

implementation

{ TIdeDockableWindow }

constructor TIdeDockableWindow.Create;
var
  Services          : INTAServices;
begin
  inherited Create;
  if not Supports( BorlandIDEServices, INTAServices, Services ) then
    raise ENotSupportedException.Create( 'The IDE offers no INTAServices for a dockable window' );
  Services.RegisterDockableForm( Self );
  FServices         := Services;
end;

procedure TIdeDockableWindow.Unregister;
begin
  if FServices = nil then
    raise EInvalidOpException.CreateFmt( '%s is not registered with the IDE', [ ClassName ] );
  // The IDE lets go of its reference in the call
  var Keep          : INTACustomDockableForm := Self;
  var Services      := FServices;
  FServices         := nil;
  Services.UnregisterDockableForm( Keep );
end;

procedure TIdeDockableWindow.OpenWindow;
begin
  if FServices = nil then
    raise EInvalidOpException.CreateFmt( '%s is not registered with the IDE', [ ClassName ] );
  FServices.CreateDockableForm( Self );
end;

procedure TIdeDockableWindow.FrameCreated( AFrame: TCustomFrame );
var
  Theming           : IOTAIDEThemingServices;
begin
  if Supports( BorlandIDEServices, IOTAIDEThemingServices, Theming ) and Theming.IDEThemingEnabled then
    Theming.ApplyTheme( AFrame );
end;

function TIdeDockableWindow.GetMenuActionList: TCustomActionList;
begin
  Result            := nil;
end;

function TIdeDockableWindow.GetMenuImageList: TCustomImageList;
begin
  Result            := nil;
end;

procedure TIdeDockableWindow.CustomizePopupMenu( PopupMenu: TPopupMenu );
begin
  // Nothing to add
end;

function TIdeDockableWindow.GetToolBarActionList: TCustomActionList;
begin
  Result            := nil;
end;

function TIdeDockableWindow.GetToolBarImageList: TCustomImageList;
begin
  Result            := nil;
end;

procedure TIdeDockableWindow.CustomizeToolBar( ToolBar: TToolBar );
begin
  // No toolbar
end;

procedure TIdeDockableWindow.SaveWindowState( Desktop: TCustomIniFile; const Section: string; IsProject: Boolean );
begin
  // Nothing of ours is kept in a desktop
end;

procedure TIdeDockableWindow.LoadWindowState( Desktop: TCustomIniFile; const Section: string );
begin
  // Nothing of ours is kept in a desktop
end;

function TIdeDockableWindow.GetEditState: TEditState;
begin
  Result            := [ ];
end;

function TIdeDockableWindow.EditAction( Action: TEditAction ): Boolean;
begin
  Result            := False;
end;

end.
