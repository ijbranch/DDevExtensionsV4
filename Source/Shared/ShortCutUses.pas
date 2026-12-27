{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ShortCutUses;

/// <summary>Every shortcut a DDevExtensions feature binds, and the one check for two of them on the same key
/// ( 2026-12-15: shortcuts are set on four options pages; only the Key Bindings page checked, and only its own
/// keys, so a Component Selector or Unit Selector key could take one already in use without a word ).</summary>
/// <remarks>Each feature registers a source as it starts and takes it out as it stops.  Options OK saves every page in
/// turn, so the check is made once, after the last ( <c>TShortCutSaveCheck</c> ): a page checking as it saved still saw
/// the old key of a page saved after it ( 2026-12-15 ).  No ToolsAPI, so the test suite links it.</remarks>

interface

uses
  System.Classes, System.SysUtils;

const
  /// <summary>Source: Key Bindings' editor bindings.</summary>
  cKeybindingsShortCuts = 'Keybindings';
  /// <summary>Source: Collapse Structure View.</summary>
  cStructureViewShortCuts = 'StructureViewCollapse';
  /// <summary>Source: Activate Project's commands.</summary>
  cActivateProjectShortCuts = 'ActivateProject';
  /// <summary>Source: Watch Property Groups.</summary>
  cWatchGroupsShortCuts = 'WatchPropertyGroups';
  /// <summary>Source: the Unit Selector's Find Use Unit.</summary>
  cUnitSelectorShortCuts = 'UnitSelector';
  /// <summary>Source: the Component Selector.</summary>
  cComponentSelectorShortCuts = 'ComponentSelector';
  /// <summary>Source: the shortcut that opens the Visual Forms window.</summary>
  cVisualFormsShortCuts = 'VisualForms';

type
  /// <summary>One shortcut a feature binds.</summary>
  TShortCutUse = record
    /// <summary>The source that reported it ( <c>RegisterShortCutSource</c> ).</summary>
    Source: string;
    /// <summary>What the user knows the command as, for the warning.</summary>
    Name: string;
    /// <summary>The key; <c>scNone</c> ( 0 ) is no shortcut and never clashes.</summary>
    Key: TShortCut;
    /// <summary>Makes one.</summary>
    /// <param name="ASource">The source.</param>
    /// <param name="AName">The command's name.</param>
    /// <param name="AKey">The key.</param>
    /// <returns>The use.</returns>
    class function Make( const ASource, AName: string; AKey: TShortCut ): TShortCutUse; static;
  end;

  /// <summary>Reports the shortcuts a feature binds now: only those switched on.</summary>
  TShortCutSource = reference to function: TArray<TShortCutUse>;

  /// <summary>The clash check of one Options dialog: the shortcuts before its first page is saved against those after
  /// its last.</summary>
  TShortCutSaveCheck = record
  private
    /// <summary>Every shortcut as it was before the first page was saved.</summary>
    FBefore: TArray<TShortCutUse>;
    /// <summary>True from the first page's save until <c>Finish</c> or <c>Reset</c>.</summary>
    FSaving: Boolean;
  public
    /// <summary>Starts afresh; call as the dialog opens.</summary>
    procedure Reset;
    /// <summary>Call before each page is saved: the first call notes the shortcuts, the others do nothing.</summary>
    procedure BeforeSave;
    /// <summary>Call once no page is left to save.</summary>
    /// <returns>The clashes the save brought about ( <c>ChangedShortCutClashes</c> ); empty when nothing was saved.
    /// </returns>
    function Finish: string;
  end;

/// <summary>Adds a feature's source; call as the feature starts.</summary>
/// <param name="ASource">A name unique to the feature ( such as <c>'UnitSelector'</c> ).</param>
/// <param name="AProvider">Reports its shortcuts.</param>
/// <exception cref="System.SysUtils.EInvalidOpException">ASource is registered already: a feature started twice, or
/// two features share a name.</exception>
procedure RegisterShortCutSource( const ASource: string; const AProvider: TShortCutSource );

/// <summary>Takes a feature's source out; call as the feature stops.  A source not registered is ignored ( the
/// feature failed to start ).</summary>
/// <param name="ASource">The name it was registered under.</param>
procedure UnregisterShortCutSource( const ASource: string );

/// <summary>The shortcuts every registered source reports, in registration order.</summary>
/// <returns>The uses.</returns>
function RegisteredShortCutUses: TArray<TShortCutUse>;

/// <summary>Every clash involving one of a set of shortcuts: two of its own on one key, or one of its own on a key
/// another feature binds.  Clashes among the others are not reported.</summary>
/// <param name="AOwn">The set.</param>
/// <param name="AOthers">Every other shortcut.</param>
/// <returns>One line per clash, each ending in CRLF; empty when there is none.</returns>
function ShortCutClashes( const AOwn, AOthers: TArray<TShortCutUse> ): string;

/// <summary>The clashes a save brought about: only keys that differ from before ( a new key, or one switched on ) are
/// checked, against each other and every unchanged key.  A clash that was there before is not repeated.</summary>
/// <param name="ABefore">Every shortcut before the save.</param>
/// <param name="ANow">Every shortcut after it.</param>
/// <returns>As <c>ShortCutClashes</c>.</returns>
function ChangedShortCutClashes( const ABefore, ANow: TArray<TShortCutUse> ): string;

/// <summary>What the Windows shortcut box ( <c>HKM_SETHOTKEY</c> ) is set to for a shortcut.</summary>
/// <param name="AShortCut">The shortcut.</param>
/// <returns>The key, with the modifiers above it; an arrow key, Home, End, PgUp, PgDn, Ins or Del is marked as the key of its
/// own, not the one on the number pad, which is how the box names it otherwise.</returns>
function HotKeyControlValue( AShortCut: TShortCut ): Word;

/// <summary>Whether an option that works only through its shortcuts is on with none of them set, so that it does nothing.
/// </summary>
/// <param name="AOptionOn">The option is on.</param>
/// <param name="AShortCuts">Its shortcuts.</param>
/// <returns>True when it is on and every shortcut is <c>scNone</c>.</returns>
function LacksEveryShortCut( AOptionOn: Boolean; const AShortCuts: TArray<TShortCut> ): Boolean;

implementation

uses
  Winapi.Windows, Winapi.CommCtrl, System.Generics.Collections, Vcl.Menus;

function HotKeyControlValue( AShortCut: TShortCut ): Word;
begin
  var iKey          := Byte( AShortCut );
  var iModifiers    := 0;
  if AShortCut and scShift <> 0 then
    iModifiers      := iModifiers or HOTKEYF_SHIFT;
  if AShortCut and scCtrl <> 0 then
    iModifiers      := iModifiers or HOTKEYF_CONTROL;
  if AShortCut and scAlt <> 0 then
    iModifiers      := iModifiers or HOTKEYF_ALT;
  if iKey in [ VK_PRIOR..VK_DOWN, VK_INSERT, VK_DELETE ] then
    iModifiers      := iModifiers or HOTKEYF_EXT;
  Result            := MakeWord( iKey, Byte( iModifiers ) );
end;

function LacksEveryShortCut( AOptionOn: Boolean; const AShortCuts: TArray<TShortCut> ): Boolean;
begin
  if not AOptionOn then
    Exit( False );
  for var iShortCut in AShortCuts do
    if iShortCut <> scNone then
      Exit( False );
  Result            := True;
end;

type
  TSourceEntry = TPair<string, TShortCutSource>;

var
  /// <summary>The registered sources, in registration order; created by the first registration.</summary>
  GSources          : TList<TSourceEntry>;

class function TShortCutUse.Make( const ASource, AName: string; AKey: TShortCut ): TShortCutUse;
begin
  Result.Source     := ASource;
  Result.Name       := AName;
  Result.Key        := AKey;
end;

function IndexOfSource( const ASource: string ): Integer;
begin
  Result            := -1;
  if GSources = nil then
    Exit;
  for var I := 0 to GSources.Count - 1 do
    if SameText( GSources[ I ].Key, ASource ) then
      Exit( I );
end;

procedure RegisterShortCutSource( const ASource: string; const AProvider: TShortCutSource );
begin
  if IndexOfSource( ASource ) >= 0 then
    raise EInvalidOpException.CreateFmt( 'Shortcut source %s is registered already', [ ASource ] );
  if GSources = nil then
    GSources        := TList<TSourceEntry>.Create;
  GSources.Add( TSourceEntry.Create( ASource, AProvider ) );
end;

procedure UnregisterShortCutSource( const ASource: string );
begin
  var iIndex        := IndexOfSource( ASource );
  if iIndex >= 0 then
    GSources.Delete( iIndex );
end;

function RegisteredShortCutUses: TArray<TShortCutUse>;
begin
  Result            := [];
  if GSources = nil then
    Exit;
  for var rEntry in GSources do
    Result          := Result + rEntry.Value();
end;

function ShortCutClashes( const AOwn, AOthers: TArray<TShortCutUse> ): string;

  procedure Add( const AFirst, ASecond: TShortCutUse );
  begin
    Result          := Result + Format( '%s and %s both use %s; only one of them will work.'#13#10,
      [ AFirst.Name, ASecond.Name, ShortCutToText( AFirst.Key ) ] );
  end;

begin
  Result            := '';
  for var I := 0 to High( AOwn ) do
  begin
    if AOwn[ I ].Key = scNone then
      Continue;
    for var J := I + 1 to High( AOwn ) do
      if AOwn[ J ].Key = AOwn[ I ].Key then
        Add( AOwn[ I ], AOwn[ J ] );
    for var rOther in AOthers do
      if rOther.Key = AOwn[ I ].Key then
        Add( AOwn[ I ], rOther );
  end;
end;

function ChangedShortCutClashes( const ABefore, ANow: TArray<TShortCutUse> ): string;
begin
  var aChanged      : TArray<TShortCutUse> := [];
  var aUnchanged    : TArray<TShortCutUse> := [];
  for var rNow in ANow do
  begin
    var bThere      := False;
    for var rBefore in ABefore do
      bThere        := bThere or ( SameText( rBefore.Source, rNow.Source ) and SameText( rBefore.Name, rNow.Name )
        and ( rBefore.Key = rNow.Key ) );
    if bThere then
      aUnchanged    := aUnchanged + [ rNow ]
    else
      aChanged      := aChanged + [ rNow ];
  end;
  Result            := ShortCutClashes( aChanged, aUnchanged );
end;

{ TShortCutSaveCheck }

procedure TShortCutSaveCheck.Reset;
begin
  FBefore           := [];
  FSaving           := False;
end;

procedure TShortCutSaveCheck.BeforeSave;
begin
  if FSaving then
    Exit;
  FBefore           := RegisteredShortCutUses;
  FSaving           := True;
end;

function TShortCutSaveCheck.Finish: string;
begin
  if not FSaving then
    Exit( '' );
  Result            := ChangedShortCutClashes( FBefore, RegisteredShortCutUses );
  Reset;
end;

initialization

finalization
  FreeAndNil( GSources );

end.
