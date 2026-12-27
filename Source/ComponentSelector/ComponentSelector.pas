{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ComponentSelector;

/// <summary>
/// Provides the Component Selector toolbar control that lives in the IDE main toolbar
/// and lets the developer locate and pick a VCL/FMX component by typing all or part of
/// its class name. Supports a sortable, filtered drop-down list with optional palette
/// grouping plus a configurable hotkey to focus the search edit.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Vcl.CategoryButtons, PaletteAPI,
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, System.Contnrs, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, ToolsAPI, Vcl.ActnList, System.Win.Registry, TreePages,
  Vcl.Menus, Vcl.ImgList, ToolsAPIHelpers, EditPopupCtrl, IDEMenuHandler;

type
  /// <summary>
  /// Persisted layout state for the Component Selector toolbar (position and visibility).
  /// </summary>
  TToolbarInfo = packed record
    /// <summary>Toolbar X coordinate within its parent ControlBar.</summary>
    Left, Top: Integer;
    /// <summary>True when the toolbar is currently shown in the IDE.</summary>
    Visible: Boolean;
  end;

  /// <summary>
  /// Represents a single component palette entry shown in the selector drop-down list,
  /// together with its palette page and any additional data needed for icon painting and
  /// selection.
  /// </summary>
  TCompItem = class( TObject )
  private
    /// <summary>Palette page (category) caption that owns the component.</summary>
    FPalette: string;
    /// <summary>Display name of the component on the palette.</summary>
    FCompName: string;
    /// <summary>Auxiliary data, typically a <see cref="TPaletteItemHolder"/>.</summary>
    FData: TObject;
  public
    /// <summary>
    /// Creates the item, capturing the palette page, component name and arbitrary holder data.
    /// </summary>
    /// <param name="APalette">Palette page caption.</param>
    /// <param name="ACompName">Display name of the component.</param>
    /// <param name="AData">Optional auxiliary data; freed when it is a <see cref="TPaletteItemHolder"/>.</param>
    constructor Create( const APalette, ACompName: string; AData: TObject );
    /// <summary>Frees the item and any owned <see cref="TPaletteItemHolder"/> data.</summary>
    destructor Destroy; override;

    /// <summary>Palette page caption that owns the component.</summary>
    property Palette: string read FPalette;
    /// <summary>Display name of the component.</summary>
    property CompName: string read FCompName;
    /// <summary>Optional auxiliary data attached to the item.</summary>
    property Data: TObject read FData;
  end;

  /// <summary>
  /// Specialised drop-down edit used by the Component Selector. Hosts a bottom panel
  /// with the simple-search and palette-sort checkboxes plus a status caption, and
  /// paints the search prompt graphic when the edit is unfocused.
  /// </summary>
  TDropDownEdit = class( TDropDownEditBase )
  private
    /// <summary>Footer panel hosting the option checkboxes and result count caption.</summary>
    FPanelBottom: TPanel;
    /// <summary>Toggles prefix-match (simple) versus substring search.</summary>
    FCheckBoxSimpleSearch: TCheckBox;
    /// <summary>Notifies the owning selector when the user changes an option.</summary>
    FOnOptionsChanged: TNotifyEvent;
    /// <summary>Notifies the owning selector that the window is about to go.</summary>
    FOnWindowDestroy: TNotifyEvent;
    /// <summary>Toggles grouping of results by palette page.</summary>
    FCheckBoxPaletteSort: TCheckBox;
    /// <summary>The search glyph from the IDE, loaded at the first unfocused paint and kept until destruction.</summary>
    FPromptBitmap: HBITMAP;
    /// <summary>Custom WM_PAINT handler that draws the search prompt when unfocused.</summary>
    /// <param name="Msg">The WM_PAINT message.</param>
    procedure WMPaint( var Msg: TWMPaint ); message WM_PAINT;
    /// <summary>Notifies the owning selector before the window goes, while the toolbar around it is still there.</summary>
    /// <param name="Msg">The WM_DESTROY message.</param>
    procedure WMDestroy( var Msg: TWMDestroy ); message WM_DESTROY;
  protected
    /// <summary>Returns focus to the drop-down panel after a checkbox click.</summary>
    /// <param name="Sender">The control that triggered the focus change.</param>
    procedure LoseFocus( Sender: TObject );
    /// <summary>Common click handler for the option checkboxes; raises <see cref="OnOptionsChanged"/>.</summary>
    /// <param name="Sender">The checkbox that changed.</param>
    procedure DoOptionChangeClick( Sender: TObject );
  public
    /// <summary>Creates the edit and constructs its hosted footer panel and checkboxes.</summary>
    /// <param name="AOwner">Owner component for memory management.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Releases the cached search glyph.</summary>
    destructor Destroy; override;
    /// <summary>Footer panel hosting the option checkboxes and counter.</summary>
    property PanelBottom: TPanel read FPanelBottom;
    /// <summary>Checkbox toggling simple (prefix) search mode.</summary>
    property CheckBoxSimpleSearch: TCheckBox read FCheckBoxSimpleSearch;
    /// <summary>Checkbox toggling palette grouping in the result list.</summary>
    property CheckBoxPaletteSort: TCheckBox read FCheckBoxPaletteSort;
    /// <summary>Sizes the drop-down to its rows and the footer panel and places it on the edit's monitor: below the edit,
    /// or above it when the rows do not fit below and there is more room above.</summary>
    procedure UpdateDropDownBounds; override;

    /// <summary>Fired after any option checkbox changes value.</summary>
    property OnOptionsChanged: TNotifyEvent read FOnOptionsChanged write FOnOptionsChanged;
    /// <summary>Fired when the edit's window is about to go, with the toolbar it sits on: at the latest when the IDE's main
    /// form is destroyed, whose window goes before any of its controls is freed.</summary>
    property OnWindowDestroy: TNotifyEvent read FOnWindowDestroy write FOnWindowDestroy;
  end;

  /// <summary>
  /// Top-level controller for the Component Selector feature. Creates and owns the
  /// IDE toolbar, the drop-down edit, the filter debounce timer and the global
  /// hotkey action; persists configuration in the registry.
  /// </summary>
  TComponentSelector = class( TComponent )
  private
    /// <summary>Drop-down edit that hosts the search field and result list.</summary>
    FEdit: TDropDownEdit;
    /// <summary>Custom IDE toolbar that hosts the search edit.</summary>
    FToolBar: TToolBar;
    /// <summary>Timer that debounces user typing before the result list is rebuilt.</summary>
    FTimerFilterUpdate: TTimer;
    /// <summary>Reference to the IDE component palette being mirrored.</summary>
    FPalette: TCategoryButtons;
    /// <summary>Owns the per-result <see cref="TCompItem"/> instances ( each owns its <see cref="TPaletteItemHolder"/> ).</summary>
    FCompObjects: TObjectList;
    /// <summary>IDE action providing the configurable focus hotkey.</summary>
    FHotkeyAction: TAction;
    /// <summary>The hotkey in the code editor.</summary>
    FEditorKey: TEditorShortCut;

    /// <summary>Timer tick handler that performs the debounced list rebuild.</summary>
    /// <param name="Sender">The triggering timer.</param>
    procedure TimerFilterUpdateTimer( Sender: TObject );
    /// <summary>OnChange handler for the search edit; restarts the filter timer.</summary>
    /// <param name="Sender">The search edit control.</param>
    procedure EditChange( Sender: TObject );
    /// <summary>OnKeyPress handler that selects the highlighted item on Enter.</summary>
    /// <param name="Sender">The search edit control.</param>
    /// <param name="Key">The pressed character; cleared after handling.</param>
    procedure EditKeyPress( Sender: TObject; var Key: Char );

    /// <summary>Owner-draw callback used to render each list entry with its glyph and palette label.</summary>
    /// <param name="Control">The host listbox.</param>
    /// <param name="Index">Index of the item being painted.</param>
    /// <param name="Rect">Bounds of the item.</param>
    /// <param name="State">Current draw state flags.</param>
    procedure DrawItem( Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState );
    /// <summary>Selects the clicked component palette item without executing it.</summary>
    /// <param name="Sender">The host listbox.</param>
    procedure ClickItem( Sender: TObject ); overload;
    /// <summary>Selects the clicked component palette item and optionally executes it.</summary>
    /// <param name="Sender">The host listbox.</param>
    /// <param name="ExecuteItem">When true, simulates a double-click to instantiate the component immediately.</param>
    procedure ClickItem( Sender: TObject; ExecuteItem: Boolean ); overload;
    /// <summary>Refreshes the result list immediately before the drop-down is shown.</summary>
    /// <param name="Sender">The drop-down edit raising the event.</param>
    procedure BeforeDropDown( Sender: TObject );
    /// <summary>Handles option changes by saving config and refreshing the list.</summary>
    /// <param name="Sender">The drop-down edit.</param>
    procedure OptionsChanged( Sender: TObject );
    /// <summary>Saves a toolbar that was dragged, or shown or hidden from the IDE's own menu, since the last save.  Once
    /// the main form frees its controls it is too late: the toolbar goes before this object does.</summary>
    /// <param name="Sender">The drop-down edit.</param>
    procedure ToolbarGoing( Sender: TObject );
    /// <summary>Whether the toolbar is somewhere else than the settings say, or shown where they say hidden or the other
    /// way round.</summary>
    /// <returns>True when it has to be saved.</returns>
    function ToolbarPlaceChanged: Boolean;
    /// <summary>Setter for <see cref="Hotkey"/>; updates the IDE action shortcut and the code editor's key.  One that would
    /// run while typing ( <c>IsUsableShortCut</c> ) becomes none.</summary>
    /// <param name="Value">The new shortcut.</param>
    procedure SetHotkey( const Value: TShortCut );
    /// <summary>Returns the currently configured hotkey shortcut.</summary>
    /// <returns>The focus-hotkey action's shortcut.</returns>
    function GetHotkey: TShortCut;
  protected
    /// <summary>Determines whether <paramref name="AClassName"/> matches the current filter text.</summary>
    /// <param name="AClassName">Component class name to test.</param>
    /// <returns>True when the entry should appear in the result list.</returns>
    function Filter( const AClassName: string ): Boolean;
    /// <summary>Executes the focus hotkey action by opening and focusing the search edit.</summary>
    /// <param name="Sender">The source action.</param>
    procedure ExecuteHotkeyAction( Sender: TObject );
    /// <summary>Enables the hotkey only while the toolbar is shown: a disabled action leaves the key to others.</summary>
    /// <param name="Sender">The hotkey action.</param>
    procedure UpdateHotkeyAction( Sender: TObject );
    /// <summary>Walks the IDE palette and rebuilds the filtered result list.</summary>
    procedure UpdateComponentList;
    /// <summary>Returns the option page tree node registered for this feature.</summary>
    /// <returns>A new 'Component Selector' page that hosts TFrameOptionPageComponentSelector.</returns>
    function GetOptionPages: TTreePage; virtual;
    /// <summary>Loads the toolbar geometry, options and hotkey from the settings document ( the registry, once, when the
    /// document has none yet ).</summary>
    procedure LoadToolbarConfig;
    /// <summary>Reads the settings an earlier version kept in the registry ( <c>HKCU\Software\DelphiTools\
    /// DDevExtensions\&lt;version&gt;\ComponentSelector</c> ), once, on the first start after they moved into the
    /// settings document.  The registry key is left as it is.</summary>
    procedure LoadLegacyRegistryConfig;
    /// <summary>
    /// Forgets the toolbar or the search edit when it is freed by someone else: the toolbar is owned by the IDE main
    /// form, and freeing it frees the edit parented to it, so a main form torn down before this feature is unloaded
    /// would otherwise leave <see cref="Destroy"/> saving through freed objects.
    /// </summary>
    /// <param name="AComponent">The component being inserted or removed.</param>
    /// <param name="Operation">opInsert or opRemove.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates the controller, registering hooks, options page and IDE action.</summary>
    /// <param name="AOwner">Owner component, typically the IDE main form.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Saves toolbar configuration and releases owned resources.</summary>
    destructor Destroy; override;

    /// <summary>Stores the toolbar geometry, options and hotkey in the settings document.</summary>
    procedure SaveToolbarConfig;

    /// <summary>Configurable IDE-wide hotkey that focuses and opens the search edit.</summary>
    property Hotkey: TShortCut read GetHotkey write SetHotkey;
    /// <summary>The drop-down edit hosting the search input and result list.</summary>
    property Edit: TDropDownEdit read FEdit;
    /// <summary>The IDE toolbar that hosts the search edit.</summary>
    property ToolBar: TToolBar read FToolBar;
  end;

  /// <summary>
  /// Lightweight wrapper that owns a reference to a <see cref="TButtonItem"/> palette
  /// entry so it can be safely attached to <see cref="TCompItem.Data"/>.
  /// </summary>
  TPaletteItemHolder = class( TObject )
  private
    /// <summary>The wrapped palette button item.</summary>
    FItem: TButtonItem;
  public
    /// <summary>Creates the holder for the supplied palette button item.</summary>
    /// <param name="AItem">The palette button item to hold.</param>
    constructor Create( AItem: TButtonItem );
    /// <summary>The wrapped palette button item.</summary>
    property Item: TButtonItem read FItem;
  end;

/// <summary>Returns the singleton <see cref="TComponentSelector"/> instance, or nil when the plugin is unloaded.</summary>
/// <returns>The global controller, or nil.</returns>
function ComponentSelectorCtrl: TComponentSelector;
/// <summary>Plugin entry point; creates or destroys the singleton controller.</summary>
/// <param name="Unload">When true, the controller is freed; otherwise it is created.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  IDEUtils, IDEHooks, System.Math, AppConsts, System.TypInfo,
  FrmeOptionPageComponentSelector, DDevExtOptionsPages, PluginConfig,
  System.Win.ComObj, ShortCutUses, ActivateProjectCore;

const
  /// <summary>The settings document's node for the Component Selector.</summary>
  cSettingsNode     = 'ComponentSelector';
  /// <summary>Where versions before 4.15.6 kept the settings, before the Delphi version and the feature's key.</summary>
  cLegacyRegistryKey = '\Software\DelphiTools\DDevExtensions\';

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    TComponentSelector.Create( Application.MainForm );
    RegisterShortCutSource( cComponentSelectorShortCuts,
      function: TArray<TShortCutUse>
      begin
        // Freed with the IDE main form, before this feature is unloaded.  With the toolbar hidden the key does nothing.
        Result      := [];
        if ( ComponentSelectorCtrl <> nil ) and ( ComponentSelectorCtrl.ToolBar <> nil ) and ComponentSelectorCtrl.ToolBar.Visible then
          Result    := [ TShortCutUse.Make( cComponentSelectorShortCuts, 'Component Selector', ComponentSelectorCtrl.Hotkey ) ];
      end );
  end
  else
  begin
    UnregisterShortCutSource( cComponentSelectorShortCuts );
    ComponentSelectorCtrl.Free;
  end;
end;

var
  GlobalComponentSelectorCtrl: TComponentSelector;

function ComponentSelectorCtrl: TComponentSelector;
begin
  Result            := GlobalComponentSelectorCtrl;
end;

{ TPaletteItemHolder }

constructor TPaletteItemHolder.Create( AItem: TButtonItem );
begin
  inherited Create;
  FItem             := AItem;
end;

{ TCompItem }

constructor TCompItem.Create( const APalette, ACompName: string; AData: TObject );
begin
  inherited Create;
  FPalette          := APalette;
  FCompName         := ACompName;
  FData             := AData;
end;

destructor TCompItem.Destroy;
begin
  if FData is TPaletteItemHolder then
    FData.Free;
  inherited Destroy;
end;

function PaletteSortCompare( List: TStringList; Index1, Index2: Integer ): Integer;
var
  c1, c2            : TCompItem;
begin
  c1                := TCompItem( List.Objects[ Index1 ] );
  c2                := TCompItem( List.Objects[ Index2 ] );
  Result            := AnsiCompareText( c1.Palette, c2.Palette );
  if Result = 0 then
    Result          := AnsiCompareText( c1.CompName, c2.CompName );
end;

{ TComponentSelector }

constructor TComponentSelector.Create( AOwner: TComponent );
var
  ControlBar        : TControlBar;
  Services          : INTAServices;
begin
  inherited Create( AOwner );

  GlobalComponentSelectorCtrl := Self;
  FHotkeyAction     := TAction.Create( nil );
  FHotkeyAction.OnExecute := ExecuteHotkeyAction;
  FHotkeyAction.OnUpdate := UpdateHotkeyAction;
  FEditorKey        := TEditorShortCut.Create( FHotkeyAction, 'Component Selector', 'DDevExtensions.ComponentSelector' );
  FCompObjects      := TObjectList.Create;

  ControlBar        := TControlBar( Application.MainForm.FindComponent( 'ControlBar1' ) );
  if ControlBar <> nil then
  begin
    if Supports( BorlandIDEServices, INTAServices, Services ) then
      FHotkeyAction.ActionList := Services.ActionList;
    FToolBar        := NewToolBar( 'ToolBarDDevExtensionsComponentSelector', 'ComponentSelector', False );
    // Owned by the main form, not by us ( see Notification )
    FToolBar.FreeNotification( Self );

    FEdit           := TDropDownEdit.Create( Self );
    FEdit.Name      := 'EditDDevExtensionsComponentSelector';
    FEdit.Text      := '';
    FEdit.Width     := 150;
    FToolBar.Top    := Application.MainForm.Height;
    FToolBar.Left   := ControlBar.ClientWidth - FToolBar.Width;
    FEdit.Parent    := FToolBar;
    FToolBar.Left   := ControlBar.ClientWidth - FToolBar.Width;
    FEdit.OnChange  := EditChange;
    FEdit.OnKeyPress := EditKeyPress;
    FEdit.ListBox.Color := clBtnFace;
    FEdit.ListBox.Style := lbOwnerDrawFixed;
    FEdit.ListBox.OnDrawItem := DrawItem;
    FEdit.ListBox.ItemHeight := 26;
    FEdit.DropDownWidth := 250;
    FEdit.DropDownHeight := FEdit.ListBox.ItemHeight * 25;
    FEdit.CheckBoxPaletteSort.Checked := True;
    FEdit.ListBox.OnClick := ClickItem;
    FEdit.OnBeforeDropDown := BeforeDropDown;

    FTimerFilterUpdate := TTimer.Create( Self );
    FTimerFilterUpdate.Enabled := False;
    FTimerFilterUpdate.Interval := 170;
    FTimerFilterUpdate.OnTimer := TimerFilterUpdateTimer;

    LoadToolbarConfig;
    // Only after the load: setting a check box from the registry fires its OnClick, and OptionsChanged would
    // save the defaults ( hotkey 0 included ) over the values still to be read.  The list is built at drop-down.
    FEdit.OnOptionsChanged := OptionsChanged;
    FEdit.OnWindowDestroy := ToolbarGoing;
    // Only with the toolbar: the page reads and writes the toolbar and the edit, which do not exist without it
    RegisterOptionPages( GetOptionPages );
  end;
end;

procedure TComponentSelector.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FToolBar then
      FToolBar      := nil
    else if AComponent = FEdit then
      FEdit         := nil;
  end;
end;

destructor TComponentSelector.Destroy;
begin
  if Assigned( FEdit ) then
    FEdit.OnWindowDestroy := nil; // saved here, and this object is half gone when the edit's window goes
  if Assigned( FToolBar ) and Assigned( FEdit ) then
    SaveToolbarConfig;
  GlobalComponentSelectorCtrl := nil;
  // The IDE's Options dialog would keep a page whose settings object is this one
  UnregisterOptionPages( GetOptionPages );
  try
    // Before its action
    FreeAndNil( FEditorKey );
  finally
    FHotkeyAction.Free; // must be destroyed after SaveToolbarConfig
    FCompObjects.Free;
    inherited Destroy;
  end;
end;

procedure TComponentSelector.UpdateComponentList;
var
  i                 : Integer;
  List              : TStrings;
  PaletteName, CompName: string;
  PalIndex          : Integer;
  Categories        : TButtonCategories;
  PalGroup          : TButtonCategory;
  PalGroupItems     : TButtonCollection;
  PalItem           : TButtonItem;
  Item              : TCompItem;
  SelText, SelPalette: string;
  EditTextLen       : Integer;
  Len               : Integer;
  MinLenDiff        : Integer;
  MinLenDiffIndex   : Integer;
  Valid             : Boolean;
begin
  FEdit.ListBox.AllowMouseExecute := False;
  if FEdit.ListBox.ItemIndex <> -1 then
  begin
    SelText         := FEdit.ListBox.Items[ FEdit.ListBox.ItemIndex ];
    SelPalette      := TCompItem( FEdit.ListBox.Items.Objects[ FEdit.ListBox.ItemIndex ] ).Palette;
  end;

  FEdit.ListBox.Items.BeginUpdate;
  try
    // The list box holds the items: empty it before they are freed.  FCompObjects owns every
    // TCompItem ( which frees its palette holder ); they used to leak on every refresh.
    FEdit.ListBox.ClearList;
    FCompObjects.Clear;

    List            := TStringList.Create;
    try
      FPalette      := GetComponentPalette;
      if FPalette <> nil then
      begin
        Categories  := GetPaletteCategories( FPalette );
        for PalIndex := 0 to Categories.Count - 1 do
        begin
          PalGroup  := Categories.Items[ PalIndex ];
          PalGroupItems := PalGroup.Items;
          PaletteName := PalGroup.Caption;
          for i := 0 to PalGroupItems.Count - 1 do
          begin
            PalItem := PalGroupItems[ i ];
            CompName := PalItem.Caption;
            if Filter( CompName ) then
            begin
              Item  := TCompItem.Create( PaletteName, CompName, TPaletteItemHolder.Create( PalItem ) );
              FCompObjects.Add( Item );
              List.AddObject( CompName, Item );
            end;
          end;
        end;
      end;
      if FEdit.CheckBoxPaletteSort.Checked then
        TStringList( List ).CustomSort( PaletteSortCompare )
      else
        TStringList( List ).Sort;

      if List.Count = 1 then
        FEdit.PanelBottom.Caption := '1 component  '
      else
        FEdit.PanelBottom.Caption := Format( '%d components  ', [ List.Count ] );

      // transfer list to ListBox
      FEdit.ListBox.Items.Assign( List );

      if SelText <> '' then
      begin
        FEdit.ListBox.ItemIndex := List.IndexOf( SelText );
        // Two palette pages may have a component of one name
        for i := 0 to List.Count - 1 do
          if SameText( List[ i ], SelText ) and ( TCompItem( List.Objects[ i ] ).Palette = SelPalette ) then
            FEdit.ListBox.ItemIndex := i;
      end;
      if ( FEdit.ListBox.ItemIndex = -1 ) and ( List.Count > 0 ) then
      begin
        { Is the SelText already in the list }
        Valid       := False;
        for i := 0 to List.Count - 1 do
        begin
          if Pos( AnsiLowerCase( SelText ), AnsiLowerCase( List[ i ] ) ) <> 0 then
          begin
            Valid   := True;
            Break;
          end;
        end;
        if not Valid then
          SelText   := '';

        { Select the best fitting item }
        MinLenDiffIndex := 0;
        if FEdit.Text <> '' then
        begin
          EditTextLen := Length( FEdit.Text );
          // Pick the entry whose length is closest to the typed text. The
          // difference must be absolute, otherwise an entry shorter than the
          // text always wins regardless of how poorly it matches.
          MinLenDiff := Abs( Length( List[ 0 ] ) - EditTextLen );
          for i := 1 to List.Count - 1 do
          begin
            Len     := Abs( Length( List[ i ] ) - EditTextLen );
            if Len < MinLenDiff then
            begin
              MinLenDiff := Len;
              MinLenDiffIndex := i;
            end;
          end;
        end;
        FEdit.ListBox.ItemIndex := MinLenDiffIndex;
      end;
    finally
      List.Free;
    end;
  finally
    FEdit.UpdateDropDownBounds;
    FEdit.ListBox.Items.EndUpdate;
  end;
end;

procedure TComponentSelector.EditChange( Sender: TObject );
begin
  FTimerFilterUpdate.Enabled := False;
  FTimerFilterUpdate.Enabled := True;
end;

procedure TComponentSelector.EditKeyPress( Sender: TObject; var Key: Char );
begin
  if Key = #13 then
  begin
    Key             := #0;
    // No row selected; or typed within the filter's delay, when the list still holds the rows of the text before; or the list
    // closed, when the IDE may have rebuilt its palette since and freed the items the rows stand for
    if FTimerFilterUpdate.Enabled or ( FEdit.ListBox.ItemIndex = -1 ) or not FEdit.ListVisible then
      TimerFilterUpdateTimer( FTimerFilterUpdate );
    ClickItem( FEdit.ListBox, True );
  end;
end;

procedure TComponentSelector.TimerFilterUpdateTimer( Sender: TObject );
begin
  FTimerFilterUpdate.Enabled := False;
  UpdateComponentList;
end;

function TComponentSelector.Filter( const AClassName: string ): Boolean;
begin
  if FEdit.CheckBoxSimpleSearch.Checked and ( FEdit.Text <> '' ) then
  begin
    Result          := AnsiLowerCase( Copy( AClassName, 1, Length( FEdit.Text ) ) ) = AnsiLowerCase( FEdit.Text ); // AnsiStartsText
    if not Result and ( UpCase( FEdit.Text[ 1 ] ) <> 'T' ) then // try it with a leading "T"
      Result        := AnsiLowerCase( Copy( AClassName, 1, 1 + Length( FEdit.Text ) ) ) = 't' + AnsiLowerCase( FEdit.Text ); // AnsiStartsText
  end
  else
    Result          := ( FEdit.Text = '' ) or ( Pos( AnsiLowerCase( FEdit.Text ), AnsiLowerCase( AClassName ) ) <> 0 );
end;

procedure TComponentSelector.DrawItem( Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState );
var
  Item              : TCompItem;
  TextOffset        : Integer;
  r                 : TColorRef;
  List              : TListBox;
  Canvas            : TCanvas;
begin
  List              := TListBox( Control );
  Canvas            := List.Canvas;
  Item              := TCompItem( List.Items.Objects[ Index ] );
  // The list has set the colours of a selected row, the theme's when there is one
  var SelectedTextColor := Canvas.Font.Color;
  if odSelected not in State then
  begin
    if Index mod 2 = 0 then
    begin
      r             := ColorToRGB( List.Color );
      // Capped: a channel above 245 wrapped to near black ( a white list in a light theme )
      Canvas.Brush.Color := RGB( Min( 255, GetRValue( r ) + 10 ), Min( 255, GetGValue( r ) + 10 ), Min( 255, GetBValue( r ) + 10 ) );
    end
    else
      Canvas.Brush.Color := List.Color;
  end;
  Canvas.FillRect( Rect );

  // draw palette name text
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Name := 'Arial';
  Canvas.Font.Size := 7;
  Canvas.Font.Color := clGrayText;
  Canvas.TextRect( Rect, Rect.Right - Canvas.TextWidth( Item.Palette ), Rect.Top + 1 + Canvas.TextHeight( 'Ag' ) + 1, Item.Palette );

  TextOffset        := 24;
  if ( Item.Data <> nil ) and Assigned( FPalette ) and Assigned( FPalette.OnDrawIcon ) then
  begin
    TextOffset      := 0;
    FPalette.OnDrawIcon( FPalette, TButtonItem( TPaletteItemHolder( Item.Data ).Item ), Canvas, Rect, [ ], TextOffset );
    Inc( TextOffset, 2 );
  end;

  // draw component name text
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign( List.Font );
  if odSelected in State then
    Canvas.Font.Color := SelectedTextColor;
  Canvas.TextRect( Rect, Rect.Left + TextOffset + 3, Rect.Top + ( List.ItemHeight - Canvas.TextHeight( 'Ag' ) ) div 2, Item.CompName );

  if FEdit.CheckBoxPaletteSort.Checked then
  begin
    if ( Index + 1 < List.Items.Count ) and ( AnsiCompareText( TCompItem( List.Items.Objects[ Index + 1 ] ).Palette, Item.Palette ) <> 0 ) then
    begin
      Canvas.Pen.Color := clBlack;
      Canvas.MoveTo( Rect.Left, Rect.Bottom - 1 );
      Canvas.LineTo( Rect.Right, Rect.Bottom - 1 );
    end;
  end;
end;

procedure TComponentSelector.ClickItem( Sender: TObject );
begin
  ClickItem( Sender, False );
end;

procedure TComponentSelector.ClickItem( Sender: TObject; ExecuteItem: Boolean );
var
  Item              : TCompItem;
  List              : TListBox;
begin
  List              := TListBox( Sender );
  if List.ItemIndex <> -1 then
  begin
    Item            := TCompItem( List.Items.Objects[ List.ItemIndex ] );
    if ( Item <> nil ) and ( Item.Data <> nil ) then
      SelectComponentPalette( TPaletteItemHolder( Item.Data ).Item, ExecuteItem );
  end;
end;

procedure TComponentSelector.BeforeDropDown( Sender: TObject );
begin
  if ( Application <> nil ) and not Application.Terminated then
  begin
    UpdateComponentList;
  end;
end;

procedure TComponentSelector.LoadToolbarConfig;
begin
  var Node          := Configuration.FindNode( cSettingsNode );
  if Node = nil then
  begin
    // First start since the settings moved into the document: take them from the registry once, then keep them there
    LoadLegacyRegistryConfig;
    SaveToolbarConfig;
    Exit;
  end;
  if VarToBoolDef( Node.Attributes[ 'ToolbarStored' ], False ) then
  begin
    FToolBar.Left   := VarToIntDef( Node.Attributes[ 'ToolbarLeft' ], FToolBar.Left );
    FToolBar.Top    := VarToIntDef( Node.Attributes[ 'ToolbarTop' ], FToolBar.Top );
    FToolBar.Visible := VarToBoolDef( Node.Attributes[ 'ToolbarVisible' ], FToolBar.Visible );
  end;
  FEdit.CheckBoxSimpleSearch.Checked := VarToBoolDef( Node.Attributes[ 'SimpleSearch' ],
    FEdit.CheckBoxSimpleSearch.Checked );
  FEdit.CheckBoxPaletteSort.Checked := VarToBoolDef( Node.Attributes[ 'SortByPalette' ],
    FEdit.CheckBoxPaletteSort.Checked );
  SetHotkey( VarToIntDef( Node.Attributes[ 'Hotkey' ], GetHotkey ) );
end;

procedure TComponentSelector.LoadLegacyRegistryConfig;
var
  Reg               : TRegistry;
  ToolbarInfo       : TToolbarInfo;
begin
  Reg               := TRegistry.Create;
  try
    Reg.RootKey     := HKEY_CURRENT_USER;
    // A locked/corrupt HKCU subtree must not propagate ERegistryException; the
    // settings simply fall back to their defaults.
    try
      if Reg.OpenKeyReadOnly( cLegacyRegistryKey + DelphiVersion + '\ComponentSelector' ) then
      begin
        if Reg.ValueExists( 'Toolbar' ) and ( Reg.GetDataSize( 'Toolbar' ) = SizeOf( TToolbarInfo ) ) then
        begin
          Reg.ReadBinaryData( 'Toolbar', ToolbarInfo, SizeOf( TToolbarInfo ) );
          FToolBar.Left := ToolbarInfo.Left;
          FToolBar.Top := ToolbarInfo.Top;
          FToolBar.Visible := ToolbarInfo.Visible;
        end;
        if Reg.ValueExists( 'SimpleSearch' ) then
          FEdit.CheckBoxSimpleSearch.Checked := Reg.ReadInteger( 'SimpleSearch' ) <> 0;
        if Reg.ValueExists( 'SortByPalette' ) then
          FEdit.CheckBoxPaletteSort.Checked := Reg.ReadInteger( 'SortByPalette' ) <> 0;
        if Reg.ValueExists( 'Hotkey' ) then
          SetHotkey( Reg.ReadInteger( 'Hotkey' ) );
      end;
    except
      on E: ERegistryException do
        OutputDebugString( PChar( 'ComponentSelector.LoadLegacyRegistryConfig failed: ' + E.Message ) );
    end;
  finally
    Reg.Free;
  end;
end;

procedure TComponentSelector.SaveToolbarConfig;
begin
  // SaveToolbarConfig also runs from Destroy: a failed save must never re-raise out of the destructor, so it is
  // logged ( the settings file's errors are the I/O, stream and OLE kinds )
  try
    var Node        := Configuration.GetNode( cSettingsNode );
    Node.Attributes[ 'ToolbarStored' ] := True;
    Node.Attributes[ 'ToolbarLeft' ] := FToolBar.Left;
    Node.Attributes[ 'ToolbarTop' ] := FToolBar.Top;
    Node.Attributes[ 'ToolbarVisible' ] := FToolBar.Visible;
    Node.Attributes[ 'SimpleSearch' ] := FEdit.CheckBoxSimpleSearch.Checked;
    Node.Attributes[ 'SortByPalette' ] := FEdit.CheckBoxPaletteSort.Checked;
    Node.Attributes[ 'Hotkey' ] := GetHotkey;
    Configuration.Modified( cSettingsNode );
  except
    on E: EInOutError do
      OutputDebugString( PChar( 'ComponentSelector.SaveToolbarConfig failed: ' + E.Message ) );
    on E: EStreamError do
      OutputDebugString( PChar( 'ComponentSelector.SaveToolbarConfig failed: ' + E.Message ) );
    // The XML backend's own save ( MSXML ) raises EOleException, as TConfiguration.EndUpdate allows for
    on E: EOleError do
      OutputDebugString( PChar( 'ComponentSelector.SaveToolbarConfig failed: ' + E.Message ) );
  end;
end;

function TComponentSelector.ToolbarPlaceChanged: Boolean;
begin
  var Node          := Configuration.FindNode( cSettingsNode );
  Result            := ( Node = nil ) or not VarToBoolDef( Node.Attributes[ 'ToolbarStored' ], False ) or
    ( VarToIntDef( Node.Attributes[ 'ToolbarLeft' ], -MaxInt ) <> FToolBar.Left ) or
    ( VarToIntDef( Node.Attributes[ 'ToolbarTop' ], -MaxInt ) <> FToolBar.Top ) or
    ( VarToBoolDef( Node.Attributes[ 'ToolbarVisible' ], False ) <> FToolBar.Visible );
end;

procedure TComponentSelector.ToolbarGoing( Sender: TObject );
begin
  if Assigned( FToolBar ) and Assigned( FEdit ) and ToolbarPlaceChanged then
    SaveToolbarConfig;
end;

procedure TComponentSelector.OptionsChanged( Sender: TObject );
begin
  SaveToolbarConfig;
  UpdateComponentList;
end;

function TComponentSelector.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Component Selector', TFrameOptionPageComponentSelector, Self );
end;

procedure TComponentSelector.SetHotkey( const Value: TShortCut );
begin
  // The action works in the whole IDE, so a bare key that an older build stored ( Backspace, say ) would stop working
  // in every dialog: it becomes none here, and GetHotkey then saves it so.
  if IsUsableShortCut( Value ) then
    FHotkeyAction.ShortCut := Value
  else
    FHotkeyAction.ShortCut := scNone;
  FEditorKey.Bind( FHotkeyAction.ShortCut );
end;

procedure TComponentSelector.ExecuteHotkeyAction( Sender: TObject );
begin
  // The toolbar/edit are only created when a ControlBar was found at construction;
  // guard so a fired hotkey cannot dereference them when they were never built.
  if ( FToolBar = nil ) or ( FEdit = nil ) then
    Exit;

  if FToolBar.Visible and not ( FEdit.Focused or FEdit.ListVisible ) then
  begin
    FEdit.SetFocus;
    FEdit.DropDown;
  end;
end;

procedure TComponentSelector.UpdateHotkeyAction( Sender: TObject );
begin
  FHotkeyAction.Enabled := ( FToolBar <> nil ) and FToolBar.Visible;
end;

function TComponentSelector.GetHotkey: TShortCut;
begin
  Result            := FHotkeyAction.ShortCut;
end;

{ TDropDownEdit }

constructor TDropDownEdit.Create( AOwner: TComponent );
begin
  inherited Create( AOwner );

  FPanelBottom      := TPanel.Create( Self );
  FPanelBottom.ParentBackground := False;
  FPanelBottom.Height := 18 * 2;
  FPanelBottom.Alignment := taRightJustify;
  FPanelBottom.Align := alBottom;
  FPanelBottom.Parent := Panel;
  FPanelBottom.ParentColor := True;

  FCheckBoxSimpleSearch := TCheckBox.Create( Self );
  FCheckBoxSimpleSearch.Left := 2;
  FCheckBoxSimpleSearch.Top := 1;
  FCheckBoxSimpleSearch.Caption := 'Simple search';
  FCheckBoxSimpleSearch.OnClick := DoOptionChangeClick;
  FCheckBoxSimpleSearch.Parent := FPanelBottom;
  FCheckBoxSimpleSearch.Width := 100;

  FCheckBoxPaletteSort := TCheckBox.Create( Self );
  FCheckBoxPaletteSort.Left := 2;
  FCheckBoxPaletteSort.Top := FCheckBoxPaletteSort.BoundsRect.Bottom + 1;
  FCheckBoxPaletteSort.Caption := 'Sort by palette';
  FCheckBoxPaletteSort.OnClick := DoOptionChangeClick;
  FCheckBoxPaletteSort.Parent := FPanelBottom;
  FCheckBoxPaletteSort.Width := 120;
end;

procedure TDropDownEdit.UpdateDropDownBounds;
begin
  var rWork         := Screen.MonitorFromWindow( Handle ).WorkareaRect;
  var ptCorner      := ClientToScreen( Point( Width, Height ) );
  // The left edge last: a panel wider than the monitor starts on it
  var iLeft         := Max( rWork.Left, Min( ptCorner.X, rWork.Right ) - Panel.Width );
  // Where the edit's bottom and top are, kept on the work area: a toolbar can be dragged partly off it.  The larger of the
  // two rooms is then at least half the work area less the edit.
  var iBelow        := EnsureRange( ptCorner.Y, rWork.Top, rWork.Bottom );
  var iAbove        := EnsureRange( ClientToScreen( Point( 0, 0 ) ).Y, rWork.Top, rWork.Bottom );
  var iRoomBelow    := rWork.Bottom - iBelow;
  var iRoomAbove    := iAbove - rWork.Top;

  var iHeight       := 2 + ListBox.Items.Count * ListBox.ItemHeight + 2 + PanelBottom.Height;
  var iTop          := iBelow;
  if ( iHeight > iRoomBelow ) and ( iRoomAbove > iRoomBelow ) then
  begin
    iHeight         := Min( iHeight, iRoomAbove );
    iTop            := iAbove - iHeight;
  end
  else
    iHeight         := Min( iHeight, iRoomBelow );
  SetWindowPos( Panel.Handle, HWND_TOPMOST, iLeft, iTop, Panel.Width, iHeight, SWP_NOACTIVATE );
end;

destructor TDropDownEdit.Destroy;
begin
  if FPromptBitmap <> 0 then
    DeleteObject( FPromptBitmap );
  inherited Destroy;
end;

procedure TDropDownEdit.WMDestroy( var Msg: TWMDestroy );
begin
  if Assigned( FOnWindowDestroy ) then
    FOnWindowDestroy( Self );
  inherited;
end;

procedure TDropDownEdit.WMPaint( var Msg: TWMPaint );
var
  ps                : TPaintStruct;
  dc                : HDC;
  hFnt              : HFONT;
  bmp, orgBmp       : HBITMAP;
  w, h              : Integer;
  DibSect           : TDIBSection;
  S                 : string;
  R                 : TRect;
begin
  if not Focused then
  begin
    // Loaded once: every unfocused WM_PAINT loaded it again
    if FPromptBitmap = 0 then
      FPromptBitmap := LoadBitmap( GetModuleHandle( delphicoreide_bpl ), 'DEFAULT' );
    bmp             := FPromptBitmap;
    if bmp <> 0 then
    begin
      GetObject( bmp, SizeOf( DibSect ), @DibSect );
      w             := DibSect.dsBm.bmWidth;
      h             := DibSect.dsBm.bmHeight;

      Msg.DC        := BeginPaint( Handle, ps );
      dc            := CreateCompatibleDC( Msg.DC );
      try
        orgBmp      := SelectObject( dc, bmp );
        FillRect( Msg.DC, Rect( 0, 0, w, h ), Brush.Handle );

        StretchBltTransparent( Msg.DC, 0, -2, w, h,
          dc, 0, 0, w, h, SRCCOPY, GetPixel( dc, 0, h - 1 ) );
        SelectObject( dc, orgBmp );
      finally
        DeleteDC( dc );
      end;
      S             := sSearchComponent;
      R             := ClientRect;
      Inc( R.Left, w );
      Inc( R.Top, 2 );
      hFnt          := SelectObject( Msg.DC, Font.Handle );
      SetBkMode( Msg.DC, TRANSPARENT );
      // A new DC's text is black, which a dark theme hides
      var TextColor := Font.Color;
      var Theming: IOTAIDEThemingServices;
      if Supports( BorlandIDEServices, IOTAIDEThemingServices, Theming ) and Theming.IDEThemingEnabled then
        TextColor   := Theming.StyleServices.GetSystemColor( clWindowText );
      SetTextColor( Msg.DC, ColorToRGB( TextColor ) );
      DrawText( Msg.DC, PChar( S ), Length( S ), R, DT_LEFT or DT_TOP or DT_NOPREFIX );
      SetBkMode( Msg.DC, OPAQUE );
      SelectObject( Msg.DC, hFnt );
      EndPaint( Handle, ps );
      Exit;
    end;
  end;
  inherited;
end;

procedure TDropDownEdit.DoOptionChangeClick( Sender: TObject );
begin
  LoseFocus( Sender );
  if Assigned( FOnOptionsChanged ) then
    FOnOptionsChanged( Self );
end;

procedure TDropDownEdit.LoseFocus( Sender: TObject );
begin
  if ListVisible then
    Winapi.Windows.SetFocus( Panel.Handle );
end;

end.

