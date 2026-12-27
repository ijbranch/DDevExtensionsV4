{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit MenuGroups;

/// <summary>
/// The groups of the Tools > DDevExtensions submenu ( Code Analysis, Units, Files, Debugger, Shell ): each made when its first item
/// arrives, always in the same order above the bottom separator whatever order the features load in, and freed when
/// its last item goes, so an empty group never shows; the guard for an item put into one of the IDE's own menus; and
/// the move of an item above another.
/// Free of ToolsAPI, so the test suite can link it.
/// </summary>

interface

uses
  System.SysUtils, System.Classes, Vcl.Menus;

type
  /// <summary>The DDevExtensions submenu's groups, in the order they appear from the top.</summary>
  TMenuGroup        = ( mgCodeAnalysis, mgUnits, mgFiles, mgDebugger, mgShell );

const
  /// <summary>The groups' captions.  Their accelerators differ from each other and from Options and About, which sit
  /// in the same submenu.</summary>
  MenuGroupCaptions : array[ TMenuGroup ] of string = ( '&Code Analysis', '&Units', '&Files', '&Debugger',
    '&Shell' );

type
  /// <summary>Raised when the submenu is not as <see cref="TMenuGroups"/> left it: a broken assumption, not an
  /// environment failure.</summary>
  EMenuGroupError = class( Exception );

  /// <summary>
  /// Keeps the groups of one submenu.  A group is a child of the submenu, owned by it, so it goes with the submenu;
  /// each group, the submenu and the bottom separator are watched, so one freed by anyone else is forgotten, never
  /// freed again.
  /// </summary>
  TMenuGroups = class( TComponent )
  private
    /// <summary>The submenu the groups sit in; nil once it has been freed.</summary>
    FRoot: TMenuItem;
    /// <summary>The separator the groups sit above, shown only while a group is; nil once it has been freed.</summary>
    FAnchor: TMenuItem;
    /// <summary>Each group's submenu item; nil while the group has no item, or once it has been freed.</summary>
    FGroups: array[ TMenuGroup ] of TMenuItem;
    /// <summary>Getter for <see cref="Existing"/>.</summary>
    /// <param name="AGroup">The group.</param>
    /// <returns>The group's item, or nil when the group is not there.</returns>
    function GetExisting( AGroup: TMenuGroup ): TMenuItem;
    /// <summary>Where a new group goes: above the first later group that is there, else above the separator.</summary>
    /// <param name="AGroup">The group to place.</param>
    /// <returns>Its index in the submenu.</returns>
    /// <exception cref="EMenuGroupError">The separator has gone, or is no longer in the submenu.</exception>
    function InsertIndex( AGroup: TMenuGroup ): Integer;
    /// <summary>Shows the separator only while a group is there, so the submenu never starts with a line.</summary>
    procedure UpdateAnchor;
  protected
    /// <summary>Forgets the submenu, the separator or a group when it is freed.</summary>
    /// <param name="AComponent">The component being inserted or removed.</param>
    /// <param name="Operation">Whether it is being inserted or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Keeps the groups of <paramref name="ARoot"/>, placed above <paramref name="AAnchor"/>.</summary>
    /// <param name="ARoot">The submenu.  Not owned.</param>
    /// <param name="AAnchor">The separator the groups sit above, a child of <paramref name="ARoot"/>.  Not owned.
    /// </param>
    /// <exception cref="EArgumentNilException"><paramref name="ARoot"/> or <paramref name="AAnchor"/> is nil.
    /// </exception>
    /// <exception cref="EArgumentException"><paramref name="AAnchor"/> is not a child of <paramref name="ARoot"/>.
    /// </exception>
    constructor Create( ARoot, AAnchor: TMenuItem ); reintroduce;
    /// <summary>Finds the group's item, making it in its place when it is not there yet.  Add an item to it with
    /// <c>Add</c>, owned by the group, and take it away again with <see cref="RemoveItem"/>.</summary>
    /// <param name="AGroup">The group.</param>
    /// <returns>The group's item; nil once the submenu has been freed ( shutdown ).</returns>
    /// <exception cref="EMenuGroupError">The separator has gone, or is no longer in the submenu.</exception>
    function Group( AGroup: TMenuGroup ): TMenuItem;
    /// <summary>Frees an item added to a group and sets the variable to nil; the group goes too when that was its
    /// last item.  An item freed already, with its group when the submenu was freed, is only forgotten.</summary>
    /// <param name="AItem">The item; nil does nothing.</param>
    /// <exception cref="EMenuGroupError">The submenu is still there but the item is in none of its groups.
    /// </exception>
    procedure RemoveItem( var AItem: TMenuItem );
    /// <summary>A group's item, or nil when the group is not there; never makes one.</summary>
    /// <param name="AGroup">The group.</param>
    property Existing[ AGroup: TMenuGroup ]: TMenuItem read GetExisting;
  end;

  /// <summary>
  /// Owns a menu item put into one of the IDE's own menus, which frees every child it holds: a 32-bit IDE close frees
  /// its menus before the wizard is told to go, and freeing the item a second time then damages the heap.  Free the
  /// guard to take the item out of the menu; one the IDE freed first is only forgotten.
  /// </summary>
  TInjectedMenuItem = class( TComponent )
  private
    /// <summary>The item; nil once anyone has freed it.</summary>
    FItem: TMenuItem;
  protected
    /// <summary>Forgets the item when it is freed.</summary>
    /// <param name="AComponent">The component being inserted or removed.</param>
    /// <param name="Operation">Whether it is being inserted or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Takes the item over.</summary>
    /// <param name="AItem">The item, in a menu or not yet.  Freed with the guard.</param>
    /// <exception cref="EArgumentNilException"><paramref name="AItem"/> is nil.</exception>
    constructor Create( AItem: TMenuItem ); reintroduce;
    /// <summary>Frees the item, which takes itself out of its menu, unless it has been freed already.</summary>
    destructor Destroy; override;
    /// <summary>The item; nil once anyone has freed it.</summary>
    property Item: TMenuItem read FItem;
  end;

/// <summary>Moves a menu item to just above another item of the same menu, when it is below it.</summary>
/// <param name="AItem">The item to move.</param>
/// <param name="AMarkName">The component name of the item it must sit above.</param>
/// <returns>True when the item was moved; False when it is in no menu, the menu holds no such item, or it is above it
/// already.</returns>
/// <exception cref="System.SysUtils.EArgumentNilException"><paramref name="AItem"/> is nil.</exception>
function MoveItemAbove( AItem: TMenuItem; const AMarkName: string ): Boolean;

implementation

function MoveItemAbove( AItem: TMenuItem; const AMarkName: string ): Boolean;
begin
  if AItem = nil then
    raise EArgumentNilException.Create( 'MoveItemAbove needs the menu item' );
  Result            := False;
  if AItem.Parent = nil then
    Exit;
  // Up to the item itself: a mark further down needs no move
  for var I := 0 to AItem.MenuIndex - 1 do
    if SameText( AItem.Parent.Items[ I ].Name, AMarkName ) then
    begin
      AItem.MenuIndex := I;
      Exit( True );
    end;
end;

{ TMenuGroups }

constructor TMenuGroups.Create( ARoot, AAnchor: TMenuItem );
begin
  inherited Create( nil );
  if ARoot = nil then
    raise EArgumentNilException.Create( 'TMenuGroups needs the submenu' );
  if AAnchor = nil then
    raise EArgumentNilException.Create( 'TMenuGroups needs the separator the groups sit above' );
  if ARoot.IndexOf( AAnchor ) < 0 then
    raise EArgumentException.Create( 'The separator the groups sit above is not in the submenu' );
  FRoot             := ARoot;
  FAnchor           := AAnchor;
  FRoot.FreeNotification( Self );
  FAnchor.FreeNotification( Self );
  UpdateAnchor;
end;

function TMenuGroups.GetExisting( AGroup: TMenuGroup ): TMenuItem;
begin
  Result            := FGroups[ AGroup ];
end;

function TMenuGroups.InsertIndex( AGroup: TMenuGroup ): Integer;
begin
  if AGroup < High( TMenuGroup ) then
  begin
    for var Later := Succ( AGroup ) to High( TMenuGroup ) do
      if FGroups[ Later ] <> nil then
        Exit( FRoot.IndexOf( FGroups[ Later ] ) );
  end;
  if FAnchor = nil then
    raise EMenuGroupError.Create( 'The DDevExtensions submenu''s separator has gone, so a group has no place' );
  Result            := FRoot.IndexOf( FAnchor );
  if Result < 0 then
    raise EMenuGroupError.Create( 'The DDevExtensions submenu''s separator is no longer in the submenu' );
end;

function TMenuGroups.Group( AGroup: TMenuGroup ): TMenuItem;
begin
  if FRoot = nil then
    Exit( nil ); // the submenu has been freed: shutdown
  Result            := FGroups[ AGroup ];
  if Result <> nil then
    Exit;
  Result            := TMenuItem.Create( FRoot );
  try
    Result.Caption  := MenuGroupCaptions[ AGroup ];
    FRoot.Insert( InsertIndex( AGroup ), Result );
  except
    Result.Free;
    raise;
  end;
  Result.FreeNotification( Self );
  FGroups[ AGroup ] := Result;
  UpdateAnchor;
end;

procedure TMenuGroups.RemoveItem( var AItem: TMenuItem );
begin
  if AItem = nil then
    Exit;
  var Item          := AItem;
  AItem             := nil;
  // Compared by address only: when the submenu was freed first, the item went with its group and must not be touched
  for var Each := Low( TMenuGroup ) to High( TMenuGroup ) do
  begin
    var GroupItem   := FGroups[ Each ];
    if ( GroupItem <> nil ) and ( GroupItem.IndexOf( Item ) >= 0 ) then
    begin
      Item.Free; // takes it out of the group
      if GroupItem.Count = 0 then
      begin
        FGroups[ Each ] := nil;
        GroupItem.Free; // takes it out of the submenu
        UpdateAnchor;
      end;
      Exit;
    end;
  end;
  if FRoot <> nil then
    raise EMenuGroupError.Create( 'A DDevExtensions menu item to remove is in none of the submenu''s groups' );
  // The submenu has been freed, and every group and item with it
end;

procedure TMenuGroups.UpdateAnchor;
begin
  if FAnchor = nil then
    Exit; // freed with the submenu
  var bAny          := False;
  for var Each := Low( TMenuGroup ) to High( TMenuGroup ) do
    bAny            := bAny or ( FGroups[ Each ] <> nil );
  FAnchor.Visible   := bAny;
end;

procedure TMenuGroups.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if Operation <> opRemove then
    Exit;
  if AComponent = FRoot then
    FRoot           := nil;
  if AComponent = FAnchor then
    FAnchor         := nil;
  for var Each := Low( TMenuGroup ) to High( TMenuGroup ) do
    if AComponent = FGroups[ Each ] then
      FGroups[ Each ] := nil;
end;

{ TInjectedMenuItem }

constructor TInjectedMenuItem.Create( AItem: TMenuItem );
begin
  inherited Create( nil );
  if AItem = nil then
    raise EArgumentNilException.Create( 'TInjectedMenuItem needs the menu item' );
  FItem             := AItem;
  FItem.FreeNotification( Self );
end;

destructor TInjectedMenuItem.Destroy;
begin
  FItem.Free; // clears FItem through Notification
  inherited Destroy;
end;

procedure TInjectedMenuItem.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if ( Operation = opRemove ) and ( AComponent = FItem ) then
    FItem           := nil;
end;

end.
