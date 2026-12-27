{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ToolsMenuGuard;

/// <summary>
/// Keeps LMD DialogPack's "Construct A Dialog" menu item alive.  When Delphi has finished loading it frees every item
/// below <c>ToolsToolsItem</c> in its Tools menu and fills the place with the tools of Tools > Configure Tools
/// ( <c>Transfer.LoadTransfer</c> ).  LMD's item is at the end of that menu ( the place it asks for, <c>IDEToolsItem</c>,
/// does not exist in Delphi 13 ) and LMD is never told that it has gone.  Each
/// <c>AddKeyboardBinding</c>, ours included, makes the IDE bind every partial binding again, and LMD's reads the freed
/// item's name; at close LMD frees the item a second time.  Both are access violations, when something else has
/// the memory by then.
/// </summary>
/// <remarks>
/// The item is moved above the mark as soon as LMD's package is in, which is before the IDE clears the place.  LMD
/// registers it in the 32-bit IDE only.  Proved with a debugger on 2026-12-17; CnPack makes no difference.
/// </remarks>

interface

/// <summary>Plugin lifecycle entry: creates the guard on load, frees it on unload.</summary>
/// <param name="Unload">True on unload, False on load.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  System.SysUtils, Vcl.Menus, ToolsAPI, IDENotifiers, MenuGroups;

const
  /// <summary>LMD DialogPack's menu item ( made in its <c>CADAddIn.pas</c> ).</summary>
  cLmdDialogItem    = 'JSConstructADialogItem';
  /// <summary>Configure Tools, the Tools menu item the IDE frees everything below.</summary>
  cConfigureToolsItem = 'ToolsToolsItem';

type
  /// <summary>Looks for LMD's item now and after each package the IDE loads.</summary>
  TToolsMenuGuard = class( TObject )
  private
    /// <summary>Hears of each package.</summary>
    FNotifier: TIDENotifier;
    /// <summary>Moves LMD's item out of the place the IDE clears, when it is there.</summary>
    procedure MoveLmdItem;
    /// <summary>Looks again after a package has been loaded.</summary>
    /// <param name="NotifyCode">The kind of file event; only a loaded package counts.</param>
    /// <param name="FileName">The package; not used.</param>
    /// <param name="Cancel">Not changed.</param>
    procedure FileNotification( NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean );
  public
    /// <summary>Starts listening, and looks at once for a package loaded before this one.</summary>
    constructor Create;
    /// <summary>Stops listening.  A moved item stays where it is: it is LMD's.</summary>
    destructor Destroy; override;
  end;

var
  /// <summary>The guard, while it is started.</summary>
  Guard             : TToolsMenuGuard;

procedure InitPlugin( Unload: Boolean );
begin
  if Unload then
    FreeAndNil( Guard )
  else
    Guard           := TToolsMenuGuard.Create;
end;

{ TToolsMenuGuard }

constructor TToolsMenuGuard.Create;
begin
  inherited Create;
  FNotifier         := TIDENotifier.Create;
  FNotifier.OnFileNotification := FileNotification;
  MoveLmdItem;
end;

destructor TToolsMenuGuard.Destroy;
begin
  FNotifier.Free;
  inherited Destroy;
end;

procedure TToolsMenuGuard.FileNotification( NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean );
begin
  if NotifyCode = ofnPackageInstalled then
    MoveLmdItem;
end;

procedure TToolsMenuGuard.MoveLmdItem;
var
  intfServices      : INTAServices;
begin
  // The IDE is the environment here: while it starts or closes there may be no services or no menu yet
  if not Supports( BorlandIDEServices, INTAServices, intfServices ) or ( intfServices.MainMenu = nil ) or
    ( intfServices.MainMenu.Owner = nil ) then
    Exit;
  // LMD makes it with the main menu as its owner, but INTAServices.AddActionMenu gives it to the main form
  var Found         := intfServices.MainMenu.Owner.FindComponent( cLmdDialogItem );
  if Found is TMenuItem then
    MoveItemAbove( TMenuItem( Found ), cConfigureToolsItem );
end;

end.
