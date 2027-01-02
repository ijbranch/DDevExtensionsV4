{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2009 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Configuration class and options-page frame for the Key Bindings plug-in. Implements an
/// IOTAKeyboardBinding that intercepts a configurable set of editor keystrokes (smart Tab,
/// extended Home/Ctrl-Left/Ctrl-Right, Move-Line-Block, Find-Declaration on caret and
/// Interface/Implementation Section Toggle) and persists user choices to KeyBindings.xml.
/// </summary>
unit FrmeOptionPageKeybindings;

{$I ..\DelphiExtension.inc}
//{$O-}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, Vcl.StdCtrls, TreePages, ToolsAPI, PluginConfig, SimpleXmlIntf, Vcl.Menus,
  Vcl.ActnList, FrmeBase, Vcl.ExtCtrls, Vcl.ComCtrls, System.AnsiStrings, IndexedLifetime;

type
  /// <summary>
  /// Persistent configuration plus IOTAKeyboardBinding implementation. Owns every preference
  /// that the Key Bindings options page exposes and (un)registers IDE key bindings as
  /// settings change.
  /// </summary>
  TKeybindings = class( TPluginConfig, IOTAKeyboardBinding )
  private
    /// <summary>The key binding's registration with the IDE's keyboard services; nil when not registered.  Released
    /// with <c>TIndexedLifetime.ReleaseAndNil</c>, abandoned when the IDE drops the binding itself.</summary>
    FRegistration: TIndexedLifetime;
    /// <summary>Master on/off switch for every key binding the plug-in installs.</summary>
    FActive: Boolean;
    /// <summary>True to indent/un-indent the selection with Tab/Shift-Tab.</summary>
    FTabIndent: Boolean;
    /// <summary>True to apply Tab indentation to single-line selections too.</summary>
    FIndentSingleLine: Boolean;
    /// <summary>True to make Home toggle between BOL and first non-whitespace.</summary>
    FExtendedHome: Boolean;
    /// <summary>True to invert the Extended Home order (first non-whitespace, then BOL).</summary>
    FSwitchedExtendedHome: Boolean;
    /// <summary>True to enable richer Ctrl-Left/Ctrl-Right cursor moves through tokens/operators.</summary>
    FExtendedCtrlLeftRight: Boolean;
    /// <summary>True to enable the Move-Line/Block-up/down feature.</summary>
    FMoveLineBlock: Boolean;
    /// <summary>True to enable Ctrl-Alt-PgUp Find-Declaration-on-caret.</summary>
    FFindDeclOnCaret: Boolean;
    /// <summary>True to enable the interface/implementation Section Toggle feature.</summary>
    FSectionToggle: Boolean;
    /// <summary>User-chosen shortcut to jump up to the previous section heading.</summary>
    FSectionToggleUpKey: TShortCut;
    /// <summary>User-chosen shortcut to jump down to the next section heading.</summary>
    FSectionToggleDownKey: TShortCut;
    /// <summary>User-chosen shortcut to move the current line/block up.</summary>
    FMoveLineBlockUpKey: TShortCut;
    /// <summary>User-chosen shortcut to move the current line/block down.</summary>
    FMoveLineBlockDownKey: TShortCut;
    /// <summary>Updates FActive and (un)registers the keyboard binding with the IDE.</summary>
    /// <param name="Value">True to register the binding, False to remove it.</param>
    procedure SetActive( const Value: Boolean );
    /// <summary>Moves the caret to the interface or implementation section header.</summary>
    /// <param name="EditBuffer">The active editor buffer to navigate.</param>
    /// <param name="GoToImplementation">True jumps to the implementation section, False jumps to the interface section
    /// (so the Up/Down shortcuts are directional).</param>
    procedure ToggleSection( EditBuffer: IOTAEditBuffer; GoToImplementation: Boolean );
    /// <summary>IOTAKeyboardBinding callback: runs <see cref="HandleKeyBinding"/> and lets no exception
    /// leave it, because one unwinding out of the IDE's ProcessKeyStroke wedged every later keystroke
    /// in the 64-bit IDE ( <c>KeyFaultGuard</c> ).</summary>
    /// <param name="Context">Editor context for the keystroke.</param>
    /// <param name="KeyCode">The shortcut that was pressed.</param>
    /// <param name="BindingResult">Set to krHandled / krUnhandled / krNextProc (krNextProc on Win32 only).</param>
    procedure DoKeyBinding( const Context: IOTAKeyContext; KeyCode: TShortcut;
      var BindingResult: TKeyBindingResult );
    /// <summary>Dispatches each registered shortcut.
    /// On the 64-bit IDE the next-binding probe is skipped (GetNextBindingRec AVs there),
    /// so unhandled keys always use the built-in HOME/TAB fallback instead of krNextProc.</summary>
    /// <param name="Context">Editor context for the keystroke.</param>
    /// <param name="KeyCode">The shortcut that was pressed.</param>
    /// <param name="BindingResult">Set to krHandled / krUnhandled / krNextProc (krNextProc on Win32 only).</param>
    procedure HandleKeyBinding( const Context: IOTAKeyContext; KeyCode: TShortcut;
      var BindingResult: TKeyBindingResult );
    /// <summary>Internal worker for CtrlMoveCursor that consumes a single token starting at the caret.</summary>
    /// <param name="EditPosition">Edit position at the caret; it is moved past the token.</param>
    /// <param name="InComment">True if the caret is in a comment, where any run of non-alphanumeric, non-blank characters counts as one token.</param>
    procedure InternCtrlMoveCursor( EditPosition: IOTAEditPosition; InComment: Boolean );
    /// <summary>Smart Ctrl-Left/Ctrl-Right cursor movement with optional selection extension.</summary>
    /// <param name="EditBuffer">The active buffer, whose block is extended when selecting; may be nil.</param>
    /// <param name="View">The edit view, used to tell whether the caret is in a comment.</param>
    /// <param name="EditPosition">The edit position to move.</param>
    /// <param name="ForwardMove">True for Ctrl-Right, False for Ctrl-Left.</param>
    procedure CtrlMoveCursor( EditBuffer: IOTAEditBuffer; View: IOTAEditView;
      EditPosition: IOTAEditPosition; ForwardMove: Boolean );
    /// <summary>Moves the current line or selected block up or down within the buffer.  A fold the move would tear is
    /// opened instead, and nothing moved.</summary>
    /// <param name="EditBuffer">Buffer to operate on.</param>
    /// <param name="Down">True to move down, False to move up.</param>
    /// <exception cref="System.SysUtils.ENotSupportedException">In the 32-bit IDE, the buffer's writer is not the IDE's
    /// own edit writer.</exception>
    procedure MoveLineBlockText( EditBuffer: IOTAEditBuffer; Down: Boolean );
    /// <summary>Triggers the IDE's Find Declaration action against the caret position.</summary>
    /// <param name="EditBuffer">The active editor buffer (resolution itself uses the IDE's active control).</param>
    /// <returns>True if the Find Declaration action was located and executed; False if it could not be resolved,
    /// so the caller leaves the keystroke unhandled for the IDE's own handler.</returns>
    function FindDeclaration( EditBuffer: IOTAEditBuffer ): Boolean;
  protected
    /// <summary>Returns the option-page descriptor for the IDE Tools > Options dialog.</summary>
    /// <returns>A new 'Key Bindings' page that hosts TFrameOptionPageKeybindings.</returns>
    function GetOptionPages: TTreePage; override;
    /// <summary>Initialises preferences to factory defaults.</summary>
    procedure Init; override;
    /// <summary>Re-arms the keyboard binding once configuration has been loaded.</summary>
    procedure Loaded; override;
  public
    /// <summary>Creates the configuration and loads it from KeyBindings.xml in the app data directory.</summary>
    constructor Create;
    /// <summary>Deactivates the binding (removes the notifier) and frees the instance.</summary>
    destructor Destroy; override;

    { IOTAKeyboardBinding }
    /// <summary>Adds every active key binding to the IDE's keyboard service.</summary>
    /// <param name="BindingServices">The IDE service the shortcuts are added to.</param>
    procedure BindKeyboard( const BindingServices: IOTAKeyBindingServices );
    /// <summary>Returns btPartial - this binding only handles selected shortcuts.</summary>
    /// <returns>Always btPartial.</returns>
    function GetBindingType: TBindingType;
    /// <summary>Returns the display name shown in Tools > Options &gt; Editor &gt; Key Mappings.</summary>
    /// <returns>'DDevExtensions KeyBindings'.</returns>
    function GetDisplayName: string;
    /// <summary>Returns the unique internal name of the binding.</summary>
    /// <returns>'DDevExtensions.KeyBindings'.</returns>
    function GetName: string;
    /// <summary>IOTAKeyboardBinding hook fired after a save; no-op.</summary>
    procedure AfterSave;
    /// <summary>IOTAKeyboardBinding hook fired before a save; no-op.</summary>
    procedure BeforeSave;
    /// <summary>IOTAKeyboardBinding hook fired when the IDE drops the binding: lets go of the registration without
    /// removing it again by its old index, which could take out another expert's binding.</summary>
    procedure Destroyed;
    /// <summary>IOTAKeyboardBinding hook fired when the binding is marked modified; no-op.</summary>
    procedure Modified;
  published
    /// <summary>Master switch that enables or disables every key binding at once.</summary>
    property Active: Boolean read FActive write SetActive;
    /// <summary>Enables Tab / Shift-Tab block indentation.</summary>
    property TabIndent: Boolean read FTabIndent write FTabIndent;
    /// <summary>True to apply TabIndent even when only a single line is selected.</summary>
    property IndentSingleLine: Boolean read FIndentSingleLine write FIndentSingleLine;
    /// <summary>True to enable Extended Home behaviour.</summary>
    property ExtendedHome: Boolean read FExtendedHome write FExtendedHome;
    /// <summary>True to invert the Extended Home toggle order.</summary>
    property SwitchedExtendedHome: Boolean read FSwitchedExtendedHome write FSwitchedExtendedHome;
    /// <summary>True to enable the smarter Ctrl-Left/Ctrl-Right movement.</summary>
    property ExtendedCtrlLeftRight: Boolean read FExtendedCtrlLeftRight write FExtendedCtrlLeftRight;
    /// <summary>True to enable the Move-Line/Block feature.</summary>
    property MoveLineBlock: Boolean read FMoveLineBlock write FMoveLineBlock;
    /// <summary>True to enable Ctrl-Alt-PgUp Find-Declaration-on-caret.</summary>
    property FindDeclOnCaret: Boolean read FFindDeclOnCaret write FFindDeclOnCaret;
    /// <summary>True to enable the interface/implementation Section Toggle.</summary>
    property SectionToggle: Boolean read FSectionToggle write FSectionToggle;
    /// <summary>Shortcut for Section Toggle - jump to previous section heading.</summary>
    property SectionToggleUpKey: TShortCut read FSectionToggleUpKey write FSectionToggleUpKey;
    /// <summary>Shortcut for Section Toggle - jump to next section heading.</summary>
    property SectionToggleDownKey: TShortCut read FSectionToggleDownKey write FSectionToggleDownKey;
    /// <summary>Shortcut to move the current line or selection up.</summary>
    property MoveLineBlockUpKey: TShortCut read FMoveLineBlockUpKey write FMoveLineBlockUpKey;
    /// <summary>Shortcut to move the current line or selection down.</summary>
    property MoveLineBlockDownKey: TShortCut read FMoveLineBlockDownKey write FMoveLineBlockDownKey;
  end;

  /// <summary>
  /// Designer frame providing the user interface for the Key Bindings options page hosted in
  /// the IDE's Tools > Options dialog.
  /// </summary>
  TFrameOptionPageKeybindings = class( TFrameBase, ITreePageComponent )
    /// <summary>Master on/off check box.</summary>
    cbxActive: TCheckBox;
    /// <summary>Toggle for Tab indentation.</summary>
    cbxTabIndent: TCheckBox;
    /// <summary>Toggle for the Extended Home behaviour.</summary>
    cbxExtendedHome: TCheckBox;
    /// <summary>Toggle for swapping the Extended Home order (first non-whitespace first).</summary>
    cbxSwitchExtendedHome: TCheckBox;
    /// <summary>Toggle for indenting single-line selections.</summary>
    cbxIndentSingleLine: TCheckBox;
    /// <summary>Toggle for the Ctrl-Left/Ctrl-Right enhancement.</summary>
    cbxExtendedCtrlLeftRight: TCheckBox;
    /// <summary>Toggle for Move-Line/Block.</summary>
    chkMoveLineBlock: TCheckBox;
    /// <summary>Toggle for Find-Declaration-on-caret.</summary>
    chkFindDeclOnCaret: TCheckBox;
    /// <summary>Toggle for Section Toggle.</summary>
    chkSectionToggle: TCheckBox;
    /// <summary>Caption for hkMoveLineUp.</summary>
    lblMoveLineUp: TLabel;
    /// <summary>Caption for hkMoveLineDown.</summary>
    lblMoveLineDown: TLabel;
    /// <summary>Caption for hkSectionUp.</summary>
    lblSectionUp: TLabel;
    /// <summary>Caption for hkSectionDown.</summary>
    lblSectionDown: TLabel;
    /// <summary>Hot-key control for capturing the Move-Line-Up shortcut.</summary>
    hkMoveLineUp: THotKey;
    /// <summary>Hot-key control for capturing the Move-Line-Down shortcut.</summary>
    hkMoveLineDown: THotKey;
    /// <summary>Hot-key control for capturing the Section-Toggle-Up shortcut.</summary>
    hkSectionUp: THotKey;
    /// <summary>Hot-key control for capturing the Section-Toggle-Down shortcut.</summary>
    hkSectionDown: THotKey;
    /// <summary>Says that Move-Line/Block is on without a shortcut; shown only then.</summary>
    lblMoveLineNoShortCut: TLabel;
    /// <summary>Says that Section Toggle is on without a shortcut, as it is when first switched on; shown only then.</summary>
    lblSectionNoShortCut: TLabel;
    /// <summary>Caption for hkStructureViewCollapse.</summary>
    lblStructureViewCollapse: TLabel;
    /// <summary>Hot-key control for the Structure View collapse shortcut, which belongs to the Structure View
    /// feature ( <c>StructureViewCollapse.TStructureViewConfig.CollapseShortCut</c> ); disabled when that feature is
    /// switched off by <c>DisabledFeatures</c>.</summary>
    hkStructureViewCollapse: THotKey;
    /// <summary>Caption for hkActivateProject.</summary>
    lblActivateProject: TLabel;
    /// <summary>Hot-key control for Activate Project's Activate Project command
    /// ( <c>ActivateProject.TActivateProjectConfig.ActivateShortCut</c> ); disabled when that feature is switched off.
    /// </summary>
    hkActivateProject: THotKey;
    /// <summary>Caption for hkSwitchProjectNext.</summary>
    lblSwitchProjectNext: TLabel;
    /// <summary>Hot-key control for Activate Project's Switch Project command
    /// ( <c>TActivateProjectConfig.SwitchNextShortCut</c> ).</summary>
    hkSwitchProjectNext: THotKey;
    /// <summary>Caption for hkSwitchProjectPrior.</summary>
    lblSwitchProjectPrior: TLabel;
    /// <summary>Hot-key control for Activate Project's Switch Project ( backwards ) command
    /// ( <c>TActivateProjectConfig.SwitchPriorShortCut</c> ).</summary>
    hkSwitchProjectPrior: THotKey;
    /// <summary>Caption for hkCreatePreview.</summary>
    lblCreatePreview: TLabel;
    /// <summary>Hot-key control for Activate Project's Create preview from clipboard command
    /// ( <c>TActivateProjectConfig.CreatePreviewShortCut</c> ).</summary>
    hkCreatePreview: THotKey;
    /// <summary>Caption for hkWatchPropertyGroups.</summary>
    lblWatchPropertyGroups: TLabel;
    /// <summary>Hot-key control for the shortcut that opens the Watch Property Groups window
    /// ( <c>WatchPropertyGroups.TWatchPropertyGroupsConfig.ShortCut</c> ); disabled when that feature is switched off.
    /// </summary>
    hkWatchPropertyGroups: THotKey;
    /// <summary>Caption for hkVisualForms.</summary>
    lblVisualForms: TLabel;
    /// <summary>Hot-key control for the shortcut that opens the Visual Forms window
    /// ( <c>VisualFormsFeature.TVisualFormsConfig.ShortCut</c> ); disabled when that feature is switched off.</summary>
    hkVisualForms: THotKey;
    /// <summary>Re-evaluates dependent control enabled state when Active changes.</summary>
    /// <param name="Sender">The Active check box.</param>
    procedure cbxActiveClick( Sender: TObject );
    /// <summary>Enables/disables the swap-order check box based on cbxExtendedHome.</summary>
    /// <param name="Sender">The Extended Home check box.</param>
    procedure cbxExtendedHomeClick( Sender: TObject );
    /// <summary>Enables/disables cbxIndentSingleLine based on cbxTabIndent.</summary>
    /// <param name="Sender">The Tab Indent check box.</param>
    procedure cbxTabIndentClick( Sender: TObject );
    /// <summary>Enables/disables the Move-Line shortcut controls based on the master check box.</summary>
    /// <param name="Sender">The Move Line/Block check box.</param>
    procedure chkMoveLineBlockClick( Sender: TObject );
    /// <summary>Enables/disables the Section-Toggle shortcut controls based on the master check box.</summary>
    /// <param name="Sender">The Section Toggle check box.</param>
    procedure chkSectionToggleClick( Sender: TObject );
    /// <summary>Shows or hides the notes on options without a shortcut as one is typed or cleared.</summary>
    /// <param name="Sender">One of the Move-Line and Section-Toggle shortcut boxes.</param>
    procedure hkShortCutChange( Sender: TObject );
  private
    /// <summary>Configuration object passed in via SetUserData.</summary>
    FKeyBindings: TKeybindings;
    /// <summary>The four Activate Project shortcut boxes, in <c>TActivateProjectCommand</c> order.</summary>
    /// <returns>The boxes.</returns>
    function ActivateProjectEdits: TArray<THotKey>;
    /// <summary>Saves the collapse shortcut into the Structure View feature and binds it, when changed and usable; an
    /// unusable one is reported and the stored one kept.</summary>
    procedure SaveStructureViewShortCut;
    /// <summary>Saves the four Activate Project shortcuts into that feature and sets them on its menu actions, when
    /// changed and usable; an unusable set is reported and the stored shortcuts kept.</summary>
    procedure SaveActivateProjectShortCuts;
    /// <summary>Saves the Watch Property Groups shortcut into that feature and binds it, when changed and usable; an
    /// unusable one is reported and the stored one kept.</summary>
    procedure SaveWatchPropertyGroupsShortCut;
    /// <summary>Saves the Visual Forms shortcut into that feature and binds it, when changed and usable; an unusable one
    /// is reported and the stored one kept.</summary>
    procedure SaveVisualFormsShortCut;
    /// <summary>Moves the shortcut boxes clear of their labels, whose width follows the page's font: the
    /// layout was drawn for Tahoma 8, and the IDE's font is wider, so the longest labels ran under the boxes.  A moved
    /// box keeps its right edge inside the panel, so it narrows rather than running past the page.</summary>
    procedure ArrangeShortcutEdits;
    /// <summary>Shows a note below the boxes of Move-Line/Block and of Section Toggle while that option is on and has no
    /// shortcut: it binds nothing then, and nothing else would say so.</summary>
    procedure ShowMissingShortCuts;
  public
    /// <summary>Receives the TKeybindings configuration object that backs this page.</summary>
    /// <param name="UserData">Must be a TKeybindings instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Copies current configuration values into the controls, the Structure View collapse shortcut,
    /// Activate Project's four and Watch Property Groups' one from their own features.</summary>
    procedure LoadData;
    /// <summary>Persists control values back into the configuration object and saves to disk; a changed Structure
    /// View collapse shortcut, a changed Activate Project shortcut or a changed Watch Property Groups shortcut, is saved
    /// into its own feature and bound at once.</summary>
    /// <exception cref="ENotSupportedException">The IDE has no keyboard or editor services for the Structure View
    /// feature.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes visible. No-op.</summary>
    procedure Selected;
    /// <summary>Called when the page is hidden. No-op.</summary>
    procedure Unselected;
  end;

/// <summary>
/// Plug-in entry point. Creates the global TKeybindings instance on load and frees it on
/// unload.
/// </summary>
/// <param name="Unload">False during plug-in initialisation, True during plug-in shutdown.</param>
procedure InitPlugin( Unload: Boolean );

/// <summary>Checks a shortcut typed on an options page: one that would run while typing is refused, and the user is
/// told.</summary>
/// <param name="ANew">The shortcut on the page.</param>
/// <param name="AStored">The shortcut in use now.</param>
/// <param name="AName">What the shortcut is for, as the message names it.</param>
/// <returns>The shortcut to store: ANew when it is usable ( <c>IsUsableShortCut</c> ), else AStored, or none when an
/// earlier build stored one that is not usable either.</returns>
function AcceptedShortCut( const ANew, AStored: TShortCut; const AName: string ): TShortCut;

/// <summary>Shows a shortcut in its box, a navigation key by its own name: set through <c>HotKey</c> alone, Windows names
/// Ctrl+Up as the "Num 8" key.</summary>
/// <param name="AEdit">The box.</param>
/// <param name="AShortCut">The shortcut; <c>scNone</c> for none.</param>
procedure ShowShortCut( const AEdit: THotKey; AShortCut: TShortCut );

implementation

uses
  Winapi.CommCtrl, System.Generics.Collections, System.Math, Main, IDEHooks, Hooking, ToolsAPIHelpers, IDEUtils, DelphiLexer,
  StructureViewCollapse, ActivateProject, ActivateProjectCore, WatchPropertyGroups, VisualFormsFeature, ShortCutUses, CodeTemplateAPI,
  KeyFaultGuard, KeybindingsCore, LineMoveBreakpoints, CodeEditorEventsHub, ToolsAPI.Editor;

{$R *.dfm}

type
  UTF8Char = AnsiChar;
  PUTF8Char = ^UTF8Char;

var
  Keybindings       : TKeybindings;

{$IFNDEF CPUX64}
procedure EditorActionListsPtr;
  external coreide_bpl name '@Editoractions@EditorActionLists';
{$ENDIF CPUX64}

/// <summary>The editor bindings Key Bindings has switched on ( the <c>ShortCutUses</c> source ).</summary>
/// <returns>Their shortcuts.</returns>
function KeybindingsShortCuts: TArray<TShortCutUse>;
begin
  Result            := [];
  if not Keybindings.Active then
    Exit;
  if Keybindings.ExtendedCtrlLeftRight then
    Result          := [ TShortCutUse.Make( cKeybindingsShortCuts, 'Extended Ctrl+Left', ShortCut( VK_LEFT, [ ssCtrl ] ) ),
      TShortCutUse.Make( cKeybindingsShortCuts, 'Extended Ctrl+Right', ShortCut( VK_RIGHT, [ ssCtrl ] ) ),
      TShortCutUse.Make( cKeybindingsShortCuts, 'Extended Ctrl+Shift+Left', ShortCut( VK_LEFT, [ ssCtrl, ssShift ] ) ),
      TShortCutUse.Make( cKeybindingsShortCuts, 'Extended Ctrl+Shift+Right', ShortCut( VK_RIGHT, [ ssCtrl, ssShift ] ) ) ];
  if Keybindings.MoveLineBlock then
    Result          := Result + [ TShortCutUse.Make( cKeybindingsShortCuts, 'Move line/block up',
      Keybindings.MoveLineBlockUpKey ), TShortCutUse.Make( cKeybindingsShortCuts, 'Move line/block down',
      Keybindings.MoveLineBlockDownKey ) ];
  if Keybindings.FindDeclOnCaret then
    Result          := Result + [ TShortCutUse.Make( cKeybindingsShortCuts, 'Find declaration',
      ShortCut( VK_PRIOR, [ ssCtrl, ssAlt ] ) ) ];
  if Keybindings.SectionToggle then
    Result          := Result + [ TShortCutUse.Make( cKeybindingsShortCuts, 'Section toggle up',
      Keybindings.SectionToggleUpKey ), TShortCutUse.Make( cKeybindingsShortCuts, 'Section toggle down',
      Keybindings.SectionToggleDownKey ) ];
end;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
  begin
    Keybindings     := TKeybindings.Create;
    RegisterShortCutSource( cKeybindingsShortCuts, KeybindingsShortCuts );
  end
  else
  begin
    UnregisterShortCutSource( cKeybindingsShortCuts );
    FreeAndNil( Keybindings );
  end;
end;

function AcceptedShortCut( const ANew, AStored: TShortCut; const AName: string ): TShortCut;
begin
  if IsUsableShortCut( ANew ) then
    Exit( ANew );
  if IsUsableShortCut( AStored ) then
    Result          := AStored
  else
    Result          := scNone;
  MessageDlg( Format( 'DDevExtensions: the %s shortcut was not saved.'#13#10#13#10'%s needs Ctrl or Alt, or must be a '
    + 'function key, so it does not run while typing.', [ AName, ShortCutToText( ANew ) ] ), mtWarning, [ mbOK ], 0 );
end;

procedure ShowShortCut( const AEdit: THotKey; AShortCut: TShortCut );
begin
  AEdit.HotKey      := AShortCut;
  SendMessage( AEdit.Handle, HKM_SETHOTKEY, HotKeyControlValue( AShortCut ), 0 );
end;

/// <summary>Returns the tab width of an editor tab-stop setting ( "2", or "3 5" for stops at 3 and 5 ).</summary>
/// <param name="ATabStops">The buffer's TabStops option.</param>
/// <returns>The distance to the first tab stop, at least 1; 2 when the setting cannot be read.</returns>
function TabWidthOf( const ATabStops: string ): Integer;
var
  Parts             : TArray<string>;
begin
  Parts             := ATabStops.Trim.Split( [ ' ' ], TStringSplitOptions.ExcludeEmpty );
  if ( Length( Parts ) = 0 ) or not TryStrToInt( Parts[ 0 ], Result ) then
    Exit( 2 );
  // A first stop at column N is a width of N - 1 when N is given as a column ( "3 5" ), and N
  // itself when only a width is given ( "2" ).
  if Length( Parts ) > 1 then
    Dec( Result );
  if Result < 1 then
    Result          := 1;
end;

function GetEndColumn( EditPosition: IOTAEditPosition ): Integer;
var
  Col               : Integer;
begin
  Col               := EditPosition.Column;
  EditPosition.MoveEOL;
  Result            := EditPosition.Column;
  EditPosition.Move( EditPosition.Row, Col );
end;

/// <summary>Moves over the blanks and tabs at the position, at most to the end of the line.  The bound comes first:
/// reading <c>Character</c> at the line end, where a line of only blanks leads, can raise on the 64-bit IDE.</summary>
/// <param name="EditPosition">The position to move.</param>
procedure SkipLineWhiteSpace( const EditPosition: IOTAEditPosition );
begin
  var EndCol        := GetEndColumn( EditPosition );
  while ( EditPosition.Column < EndCol ) and CharInSet( EditPosition.Character, [ #9, ' ' ] ) and
    EditPosition.MoveRelative( 0, 1 ) do
    ;
end;

{ TFrameOptionPageKeybindings }

procedure TFrameOptionPageKeybindings.SetUserData( UserData: TObject );
begin
  FKeyBindings      := UserData as TKeyBindings;
end;

procedure TFrameOptionPageKeybindings.cbxActiveClick( Sender: TObject );
begin
  cbxTabIndent.Enabled := cbxActive.Checked;
  cbxTabIndentClick( cbxTabIndent );
  cbxExtendedHome.Enabled := cbxActive.Checked;
  cbxExtendedCtrlLeftRight.Enabled := cbxActive.Checked;
  chkMoveLineBlock.Enabled := cbxActive.Checked;
  chkFindDeclOnCaret.Enabled := cbxActive.Checked;
  chkSectionToggle.Enabled := cbxActive.Checked;
  cbxExtendedHomeClick( cbxExtendedHome );
  chkMoveLineBlockClick( chkMoveLineBlock );
  chkSectionToggleClick( chkSectionToggle );
end;

procedure TFrameOptionPageKeybindings.cbxExtendedHomeClick( Sender: TObject );
begin
  cbxSwitchExtendedHome.Enabled := cbxExtendedHome.Enabled and cbxExtendedHome.Checked;
end;

procedure TFrameOptionPageKeybindings.cbxTabIndentClick( Sender: TObject );
begin
  cbxIndentSingleLine.Enabled := cbxTabIndent.Enabled and cbxTabIndent.Checked;
end;

procedure TFrameOptionPageKeybindings.chkMoveLineBlockClick( Sender: TObject );
var
  FieldsEnabled     : Boolean;
begin
  FieldsEnabled     := chkMoveLineBlock.Enabled and chkMoveLineBlock.Checked;
  lblMoveLineUp.Enabled := FieldsEnabled;
  lblMoveLineDown.Enabled := FieldsEnabled;
  hkMoveLineUp.Enabled := FieldsEnabled;
  hkMoveLineDown.Enabled := FieldsEnabled;
  ShowMissingShortCuts;
end;

procedure TFrameOptionPageKeybindings.chkSectionToggleClick( Sender: TObject );
var
  FieldsEnabled     : Boolean;
begin
  FieldsEnabled     := chkSectionToggle.Enabled and chkSectionToggle.Checked;
  lblSectionUp.Enabled := FieldsEnabled;
  lblSectionDown.Enabled := FieldsEnabled;
  hkSectionUp.Enabled := FieldsEnabled;
  hkSectionDown.Enabled := FieldsEnabled;
  ShowMissingShortCuts;
end;

procedure TFrameOptionPageKeybindings.hkShortCutChange( Sender: TObject );
begin
  ShowMissingShortCuts;
end;

procedure TFrameOptionPageKeybindings.ShowMissingShortCuts;
begin
  lblMoveLineNoShortCut.Visible := LacksEveryShortCut( chkMoveLineBlock.Enabled and chkMoveLineBlock.Checked,
    [ hkMoveLineUp.HotKey, hkMoveLineDown.HotKey ] );
  lblSectionNoShortCut.Visible := LacksEveryShortCut( chkSectionToggle.Enabled and chkSectionToggle.Checked,
    [ hkSectionUp.HotKey, hkSectionDown.HotKey ] );
end;

procedure TFrameOptionPageKeybindings.ArrangeShortcutEdits;
const
  cGap              = 8;
begin
  var iLeft         := 0;
  for var oLabel in [ lblMoveLineUp, lblMoveLineDown, lblSectionUp, lblSectionDown, lblStructureViewCollapse,
    lblActivateProject, lblSwitchProjectNext, lblSwitchProjectPrior, lblCreatePreview, lblWatchPropertyGroups,
    lblVisualForms ] do
    iLeft           := Max( iLeft, oLabel.Left + oLabel.Width + cGap );
  for var oEdit in [ hkMoveLineUp, hkMoveLineDown, hkSectionUp, hkSectionDown, hkStructureViewCollapse,
    hkActivateProject, hkSwitchProjectNext, hkSwitchProjectPrior, hkCreatePreview, hkWatchPropertyGroups,
    hkVisualForms ] do
    if oEdit.Left < iLeft then
    begin
      // The right edge stays inside the panel: where it was drawn, or the panel's edge when the host widened it
      var iRight    := Max( oEdit.Left + oEdit.Width, pnlClient.ClientWidth - cGap );
      oEdit.SetBounds( iLeft, oEdit.Top, iRight - iLeft, oEdit.Height );
    end;
end;

procedure TFrameOptionPageKeybindings.LoadData;
begin
  ArrangeShortcutEdits;
  cbxActive.Checked := FKeybindings.Active;
  cbxTabIndent.Checked := FKeybindings.TabIndent;
  cbxIndentSingleLine.Checked := FKeyBindings.IndentSingleLine;
  cbxExtendedHome.Checked := FKeyBindings.ExtendedHome;
  cbxSwitchExtendedHome.Checked := FKeyBindings.SwitchedExtendedHome;
  cbxExtendedCtrlLeftRight.Checked := FKeyBindings.ExtendedCtrlLeftRight;
  chkMoveLineBlock.Checked := FKeyBindings.MoveLineBlock;
  chkFindDeclOnCaret.Checked := FKeyBindings.FindDeclOnCaret;
  chkSectionToggle.Checked := FKeyBindings.SectionToggle;
  ShowShortCut( hkMoveLineUp, FKeyBindings.MoveLineBlockUpKey );
  ShowShortCut( hkMoveLineDown, FKeyBindings.MoveLineBlockDownKey );
  ShowShortCut( hkSectionUp, FKeyBindings.SectionToggleUpKey );
  ShowShortCut( hkSectionDown, FKeyBindings.SectionToggleDownKey );
  // The Structure View feature's own setting; nil when DisabledFeatures switched that feature off
  var StructureView := StructureViewConfig;
  lblStructureViewCollapse.Enabled := StructureView <> nil;
  hkStructureViewCollapse.Enabled := StructureView <> nil;
  if StructureView <> nil then
    ShowShortCut( hkStructureViewCollapse, StructureView.CollapseShortCut )
  else
    ShowShortCut( hkStructureViewCollapse, scNone );
  // Activate Project's own settings; nil when DisabledFeatures switched that feature off
  var Projects      := ActivateProjectConfig;
  for var oLabel in [ lblActivateProject, lblSwitchProjectNext, lblSwitchProjectPrior, lblCreatePreview ] do
    oLabel.Enabled  := Projects <> nil;
  var Edits         := ActivateProjectEdits;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
  begin
    Edits[ Ord( Command ) ].Enabled := Projects <> nil;
    if Projects <> nil then
      ShowShortCut( Edits[ Ord( Command ) ], Projects.Settings.ShortCuts[ Command ] )
    else
      ShowShortCut( Edits[ Ord( Command ) ], scNone );
  end;
  // Watch Property Groups' own setting; nil when DisabledFeatures switched that feature off
  var WatchGroups   := WatchPropertyGroupsConfig;
  lblWatchPropertyGroups.Enabled := WatchGroups <> nil;
  hkWatchPropertyGroups.Enabled := WatchGroups <> nil;
  if WatchGroups <> nil then
    ShowShortCut( hkWatchPropertyGroups, WatchGroups.ShortCut )
  else
    ShowShortCut( hkWatchPropertyGroups, scNone );
  // Visual Forms' own setting; nil when DisabledFeatures switched that feature off
  var VisualForms   := VisualFormsConfig;
  lblVisualForms.Enabled := VisualForms <> nil;
  hkVisualForms.Enabled := VisualForms <> nil;
  if VisualForms <> nil then
    ShowShortCut( hkVisualForms, VisualForms.ShortCut )
  else
    ShowShortCut( hkVisualForms, scNone );

  cbxActiveClick( cbxActive );
  cbxExtendedHomeClick( cbxExtendedHome );
end;

procedure TFrameOptionPageKeybindings.SaveData;
begin
  // Checked before the bindings are removed: a refused shortcut shows a message
  var MoveUpKey     := AcceptedShortCut( hkMoveLineUp.HotKey, FKeyBindings.MoveLineBlockUpKey, 'Move up' );
  var MoveDownKey   := AcceptedShortCut( hkMoveLineDown.HotKey, FKeyBindings.MoveLineBlockDownKey, 'Move down' );
  var SectionUpKey  := AcceptedShortCut( hkSectionUp.HotKey, FKeyBindings.SectionToggleUpKey, 'Toggle up' );
  var SectionDownKey := AcceptedShortCut( hkSectionDown.HotKey, FKeyBindings.SectionToggleDownKey, 'Toggle down' );
  try
    FKeybindings.Active := False; // => remove all key bindings
    FKeybindings.TabIndent := cbxTabIndent.Checked;
    FKeyBindings.IndentSingleLine := cbxIndentSingleLine.Checked;
    FKeyBindings.ExtendedHome := cbxExtendedHome.Checked;
    FKeyBindings.SwitchedExtendedHome := cbxSwitchExtendedHome.Checked;
    FKeyBindings.ExtendedCtrlLeftRight := cbxExtendedCtrlLeftRight.Checked;
    FKeyBindings.MoveLineBlock := chkMoveLineBlock.Checked;
    FKeyBindings.FindDeclOnCaret := chkFindDeclOnCaret.Checked;
    FKeyBindings.SectionToggle := chkSectionToggle.Checked;
    FKeyBindings.MoveLineBlockUpKey := MoveUpKey;
    FKeyBindings.MoveLineBlockDownKey := MoveDownKey;
    FKeyBindings.SectionToggleUpKey := SectionUpKey;
    FKeyBindings.SectionToggleDownKey := SectionDownKey;
    FKeybindings.Active := cbxActive.Checked; // => add all active key bindings
    FKeyBindings.Save;
  finally
    // Each in a finally of its own, so a failure of one does not drop the shortcuts the user typed for the others
    try
      SaveStructureViewShortCut;
    finally
      try
        SaveActivateProjectShortCuts;
      finally
        try
          SaveWatchPropertyGroupsShortCut;
        finally
          SaveVisualFormsShortCut;
        end;
      end;
    end;
  end;
end;

procedure TFrameOptionPageKeybindings.SaveStructureViewShortCut;
begin
  var StructureView := StructureViewConfig;
  if StructureView = nil then
    Exit; // switched off by DisabledFeatures, and the box with it
  var CollapseKey   := AcceptedShortCut( hkStructureViewCollapse.HotKey, StructureView.CollapseShortCut,
    'Collapse Structure View' );
  if StructureView.CollapseShortCut <> CollapseKey then
  begin
    // The store comes before the binding, so a binding that fails still keeps the shortcut
    StructureView.CollapseShortCut := CollapseKey;
    StructureView.Save;
    StructureView.ApplySettings;
  end;
end;

function TFrameOptionPageKeybindings.ActivateProjectEdits: TArray<THotKey>;
begin
  Result            := [ hkActivateProject, hkSwitchProjectNext, hkSwitchProjectPrior, hkCreatePreview ];
end;

procedure TFrameOptionPageKeybindings.SaveActivateProjectShortCuts;
begin
  var Projects      := ActivateProjectConfig;
  if Projects = nil then
    Exit;
  var Edits         := ActivateProjectEdits;
  var Keys          : TArray<TShortCut>;
  SetLength( Keys, Length( Edits ) );
  var Changed       := False;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
  begin
    Keys[ Ord( Command ) ] := Edits[ Ord( Command ) ].HotKey;
    Changed         := Changed or ( Keys[ Ord( Command ) ] <> Projects.Settings.ShortCuts[ Command ] );
  end;
  if not Changed then
    Exit;
  // A shortcut the binding cannot use, or one used twice, is refused here: the stored ones stay bound
  var Problem       : TActivateProjectCommand;
  var Reason        := ActivateShortCutProblem( Keys, Problem );
  if Reason <> '' then
  begin
    MessageDlg( Format( 'Key Bindings: Activate Project''s shortcuts were not saved ( %s ).'#13#10#13#10'%s',
      [ cCommandNames[ Problem ], Reason ] ), mtWarning, [ mbOK ], 0 );
    Exit;
  end;
  for var Command := Low( TActivateProjectCommand ) to High( TActivateProjectCommand ) do
    Projects.Settings.ShortCuts[ Command ] := Keys[ Ord( Command ) ];
  // Stored, then set on the feature's menu actions
  Projects.Save;
  Projects.ApplySettings;
end;

procedure TFrameOptionPageKeybindings.SaveWatchPropertyGroupsShortCut;
begin
  var WatchGroups   := WatchPropertyGroupsConfig;
  if WatchGroups = nil then
    Exit;
  var Key           := AcceptedShortCut( hkWatchPropertyGroups.HotKey, WatchGroups.ShortCut, 'Watch Property Groups' );
  if WatchGroups.ShortCut = Key then
    Exit;
  // Stored, then set on the feature's action and bound in the code editor
  WatchGroups.ShortCut := Key;
  WatchGroups.Save;
  WatchGroups.ApplySettings;
end;

procedure TFrameOptionPageKeybindings.SaveVisualFormsShortCut;
begin
  var VisualForms   := VisualFormsConfig;
  if VisualForms = nil then
    Exit;
  var Key           := AcceptedShortCut( hkVisualForms.HotKey, VisualForms.ShortCut, 'Visual Forms' );
  if VisualForms.ShortCut = Key then
    Exit;
  // Stored, then set on the feature's action and bound in the code editor
  VisualForms.ShortCut := Key;
  VisualForms.Save;
  VisualForms.ApplySettings;
end;

procedure TFrameOptionPageKeybindings.Selected;
begin
end;

procedure TFrameOptionPageKeybindings.Unselected;
begin
end;

{ TKeybindings }

constructor TKeybindings.Create;
begin
  inherited Create( AppDataDirectory + '\KeyBindings.xml', 'KeyBindings' );
end;

destructor TKeybindings.Destroy;
begin
  try
    Active          := False;
  finally
    // Freed even when removing the binding raised; a registration abandoned or never made is only freed
    TIndexedLifetime.ReleaseAndNil( FRegistration );
    inherited Destroy;
  end;
end;

function TKeybindings.GetOptionPages: TTreePage;
begin
  Result            := TTreePage.Create( 'Key Bindings', TFrameOptionPageKeybindings, Self );
end;

procedure TKeybindings.Init;
begin
  inherited Init;
  TabIndent         := True;
  IndentSingleLine  := False;
  ExtendedHome      := True;
  ExtendedCtrlLeftRight := False;
  MoveLineBlock     := True;
  MoveLineBlockUpKey := ShortCut( VK_UP, [ ssShift, ssCtrl, ssAlt ] );
  MoveLineBlockDownKey := ShortCut( VK_DOWN, [ ssShift, ssCtrl, ssAlt ] );
  FindDeclOnCaret   := True;
  // SectionToggle defaults off. When the feature first shipped it was on and
  // silently shadowed the IDE's native Ctrl+Shift+Up/Down (jump between method
  // declaration and implementation body). Users must now opt in and pick keys.
  SectionToggle     := False;
  SectionToggleUpKey := scNone;
  SectionToggleDownKey := scNone;
  Active            := True;
end;

procedure TKeybindings.InternCtrlMoveCursor( EditPosition: IOTAEditPosition; InComment: Boolean );
const
  TwoChars          : array[ 0..25 ] of string = (
    // Common
    '<=', '>=', '//',

    // Delphi
    '<>', ':=', '..', '(*', '*)',

    // C++
    '==', '!=',
    '++', '--', '+=', '-=', '*=', '/=', '~=', '^=', '|=', '&=',
    '&&', '||', '::', '->', '/*', '*/'
    );

var
  EndCol            : Integer;
  BufferPos         : Integer;
  Buffer            : string;
  Ch, StartCh       : Char;

  procedure ReadChar;
  begin
    if BufferPos > Length( Buffer ) then
    begin
      Buffer        := EditPosition.Read( 1024 );
      BufferPos     := 1;
    end;
    if BufferPos > Length( Buffer ) then
      Ch            := #0
    else
    begin
      Ch            := Buffer[ BufferPos ];
      Inc( BufferPos );
    end;
    //Ch := EditPosition.Character;
  end;

  function StepNext: Boolean;
  begin
    if EditPosition.Column > EndCol then
      Result        := False
    else
    begin
      Result        := EditPosition.MoveRelative( 0, 1 );
      // The buffer goes character by character and the position column by column.  They keep step only over plain
      // characters:  a tab takes several columns, so after one the text is read again from where the position is
      if ( Ch < ' ' ) or ( Ch > '~' ) then
        Buffer      := '';
    end;
    if Result then
      ReadChar
    else
      Ch            := #0;
  end;

  function IsWhiteSpace( Ch: Char ): Boolean; inline;
  begin
    Result          := ( Ch = ' ' ) or ( Ch = #9 );
  end;

var
  Ch1               : Char;
  I                 : Integer;
  Handled           : Boolean;
begin
  EndCol            := GetEndColumn( EditPosition );
  Handled           := False;

  BufferPos         := 1;
  Buffer            := '';
  ReadChar;

  if Ch = '#' then // string-code
  begin
    Handled         := True;
    if StepNext then
    begin
      if Ch = '$' then
      begin
        while StepNext and CharInSet( Ch, [ '0'..'9', 'A'..'F', 'a'..'f' ] ) do ; // hex
      end
      else
      begin
        while CharInSet( Ch, [ '0'..'9' ] ) and StepNext do ;
      end;
    end;
  end
  else if CharInSet( Ch, [ '0'..'9', '$', '.' ] ) then // number, hex number
  begin
    Handled         := True;
    StartCh         := Ch;
    if StepNext then
    begin
      if ( StartCh = '$' ) or ( ( StartCh = '0' ) and ( Ch = 'x' ) ) then // hex
      begin
        while StepNext and CharInSet( Ch, [ '0'..'9', 'A'..'F', 'a'..'f' ] ) do ;
      end
      else if ( StartCh <> '.' ) or not CharInSet( Ch, [ 'E', 'e' ] ) then
      begin
        if ( StartCh = '.' ) and ( Ch = '.' ) then // ".."
          StepNext
        else
        begin // 1.23e-45
          while CharInSet( Ch, [ '0'..'9' ] ) and StepNext do ; // digit
          if ( Ch = '.' ) then
            StepNext;
          while CharInSet( Ch, [ '0'..'9' ] ) and StepNext do ; // digit
          if CharInSet( Ch, [ 'E', 'e' ] ) then
          begin
            if StepNext then
            begin
              if CharInSet( Ch, [ '-', '+' ] ) then
                StepNext;
            end;
            while CharInSet( Ch, [ '0'..'9' ] ) and StepNext do ; // digit
          end;
        end;
      end;
    end;
  end
  else if ( Ch = '_' ) or IsCharAlphaNumeric( Ch ) {EditPosition.IsWordCharacter} then
  begin
    Handled         := True;
    if StepNext then
    begin
      while CharInSet( Ch, [ '_', '0'..'9' ] ) or IsCharAlphaNumeric( Ch ) {EditPosition.IsWordCharacter} do
        if not StepNext then
          Break;
    end;
  end;

  if not Handled then
  begin
    if InComment then
    begin
      { Skip whitespaces }
      while ( EditPosition.Column < EndCol ) and not IsCharAlphaNumeric( Ch ) and not IsWhiteSpace( Ch ) {EditPosition.IsSpecialCharacter} do
        if not StepNext then
          Break;
    end
    else
    begin
      Ch1           := Ch;
      if StepNext then
      begin
        for I := 0 to High( TwoChars ) do
        begin
          if ( Ch1 = TwoChars[ I ][ 1 ] ) and ( Ch = TwoChars[ I ][ 2 ] ) then
          begin
            StepNext;
            Break;
          end;
        end
      end;
    end;
  end;

  { Skip whitespaces }
  while ( EditPosition.Column < EndCol ) and EditPosition.IsWhiteSpace do
    if not StepNext then
      Break;
end;

procedure TKeybindings.CtrlMoveCursor( EditBuffer: IOTAEditBuffer; View: IOTAEditView;
  EditPosition: IOTAEditPosition; ForwardMove: Boolean );

  function IsInComment: Boolean;
  var
    Element, LineFlag: Integer;
  begin
    View.GetAttributeAtPos( View.CursorPos, False, Element, LineFlag );
    Result          := Element = atComment;
  end;

var
  CurCol, EndCol, Col, CurRow: Integer;
  OldCol, OldRow    : Integer;
  TopLeft           : TOTAEditPos;
begin
  TopLeft           := View.TopPos;
  if EditBuffer <> nil then
    EditBuffer.EditBlock.Save;
  try
    EditPosition.Save;
    try
      OldCol        := EditPosition.Column;
      OldRow        := EditPosition.Row;

      CurCol        := OldCol;
      EndCol        := GetEndColumn( EditPosition ); // makes the block invisible

      repeat
        if ForwardMove then
        begin
          if CurCol >= EndCol then
          begin
            if EditPosition.Row < EditPosition.LastRow then
            begin
              EditPosition.Move( EditPosition.Row + 1, 1 );
              EndCol := GetEndColumn( EditPosition );
              // skip only whitespaces
              while ( EditPosition.Column < EndCol ) and EditPosition.IsWhiteSpace do
                if not EditPosition.MoveRelative( 0, 1 ) then
                  Break;
            end;
          end
          else
            InternCtrlMoveCursor( EditPosition, IsInComment );
        end
        else
        begin
          if CurCol = 1 then
          begin
            if EditPosition.Row > 1 then
            begin
              EditPosition.Move( EditPosition.Row - 1, 1 );
              EditPosition.MoveEOL;
              CurCol := EditPosition.Column;
            end
            else
              Break; // nothing to do
          end
          else if CurCol > EndCol then
            CurCol  := EndCol;
          { Find the column by stepping from the BOL to the CurCol }
          EditPosition.Move( EditPosition.Row, 1 );
          repeat
            Col     := EditPosition.Column;
            InternCtrlMoveCursor( EditPosition, IsInComment );
          until ( EditPosition.Column >= CurCol ) or ( EditPosition.Column = Col ); // the IDE did not step on
          EditPosition.Move( EditPosition.Row, Col );
        end;
      until True;

      CurRow        := EditPosition.Row;
      CurCol        := EditPosition.Column;
    finally
      EditPosition.Restore;
      View.TopPos   := TopLeft;
    end;
  finally
    if EditBuffer <> nil then
      EditBuffer.EditBlock.Restore;
  end;

  if EditBuffer = nil then
    EditPosition.Move( CurRow, CurCol )
  else
    EditBuffer.EditBlock.ExtendRelative( CurRow - OldRow, CurCol - OldCol );
end;

const
  emKeepTrailingBlanks = $00000020;
  emOptimalFill     = $00000040;
  emGroupUndo       = $00000100;
  emPersistentBlocks = $00000200;
  emDisableUndo     = $00000800;

type
  TCharIndex = SmallInt;
  TLineNum = LongInt;

  PCharPos = ^TCharPos;
  TCharPos = packed record
    Index: TCharIndex;
    LineNum: TLineNum;
  end;

  PEdFile = ^TEdFile;
  TEdFile = packed record
    Pos: Longint;
    CharPos: TCharPos;
    MidChar: Boolean;
  end;

  TEdModes = LongWord;
  TEdModFlags = Word;

  PEditorBuffer = ^TEditorBuffer;
  TEditorBuffer = packed record
    NLines: TLineNum;
    ModifyFlags: TEdModFlags;
    EdModes: TEdModes;

    UndoAvailable: Boolean;
    RedoAvailable: Boolean;
    // ...
  end;

  PEkView = ^TEkView;
  TEkView = record
    PrevWin: PEkView;
    NextWin: PEkView;
    ViewData: Pointer;

    Editor: PEditorBuffer;
    // ...
  end;

  TEditWriter = class( TInterfacedObject )
  protected
    EkView: PEkView;
    EdFile: TEdFile;
    FilePos: Longint;
  end;

function SetEkViewEdModes( EkView: PEkView; SetFlags, ClearFlags: TEdModes ): Int64;
begin
  Result            := 0;
  if SetFlags and emDisableUndo <> 0 then
  begin
    ClearFlags      := ClearFlags or emOptimalFill;
    SetFlags        := SetFlags or emKeepTrailingBlanks;
  end;

  // Prefer ClearFlags over SetFlags
  SetFlags          := SetFlags and not ClearFlags;

  if ( EkView <> nil ) and ( EkView.Editor <> nil ) then
  begin
    ULARGE_INTEGER( Result ).LowPart := SetFlags and not ( EkView.Editor.EdModes and SetFlags );
    ULARGE_INTEGER( Result ).HighPart := EkView.Editor.EdModes and ClearFlags;

    EkView.Editor.EdModes := ( EkView.Editor.EdModes and not ClearFlags ) or SetFlags;
  end;
end;

procedure RestoreEkViewEdModes( EkView: PEkView; RestoreFlags: Int64 );
var
  SetFlags, ClearFlags: TEdModes;
begin
  if ( EkView <> nil ) and ( EkView.Editor <> nil ) then
  begin
    ClearFlags      := ULARGE_INTEGER( RestoreFlags ).LowPart;
    SetFlags        := ULARGE_INTEGER( RestoreFlags ).HighPart;

    // apply in reverse to restore the original settings
    EkView.Editor.EdModes := ( EkView.Editor.EdModes and not ClearFlags ) or SetFlags;
  end;
end;

{$IFNDEF CPUX64}
/// <summary>Whether the IDE's editor record is laid out as <c>TEditorBuffer</c> says: the flags read from it must agree
/// with the options the IDE reports for the same buffer.  The layout is not documented, so an IDE update can move it,
/// and the flags would then be written over something else.</summary>
/// <param name="AView">The view taken from the edit writer; any address may be given.</param>
/// <param name="AOptions">The buffer's options.</param>
/// <returns>True when all three options agree.</returns>
function EditorRecordIsAsExpected( AView: PEkView; const AOptions: IOTABufferOptions ): Boolean;
var
  View              : TEkView;
  Editor            : TEditorBuffer;
  BytesRead         : NativeUInt;
begin
  // Read through the API: an address that is none gives False, not an access violation
  Result            := ReadProcessMemory( GetCurrentProcess, AView, @View, SizeOf( View ), BytesRead ) and
    ReadProcessMemory( GetCurrentProcess, View.Editor, @Editor, SizeOf( Editor ), BytesRead ) and
    ( ( Editor.EdModes and emKeepTrailingBlanks <> 0 ) = AOptions.KeepTrailingBlanks ) and
    ( ( Editor.EdModes and emGroupUndo <> 0 ) = AOptions.GroupUndo ) and
    ( ( Editor.EdModes and emPersistentBlocks <> 0 ) = AOptions.PersistentBlocks );
end;
{$ENDIF}

/// <summary>Tells which lines of a buffer's view are hidden in a fold.</summary>
/// <param name="AView">The view.</param>
/// <returns>The test; nil when the IDE cannot tell.</returns>
function HiddenLinesOfView( const AView: IOTAEditView ): TFunc<Integer, Boolean>;
begin
  Result            := nil;
  var Services      : INTACodeEditorServices;
  if not Supports( BorlandIDEServices, INTACodeEditorServices, Services ) then
    Exit;
  var Editor        := Services.GetEditorForView( AView );
  if Editor <> nil then
    Result          := HiddenLinesOf( Editor );
end;

/// <summary>Opens the fold a line is hidden in, and leaves the caret, the selection and the view where they are.</summary>
/// <param name="AEditBuffer">The buffer.</param>
/// <param name="ARow">The hidden line.</param>
/// <param name="AIsHidden">Tells whether a line is hidden.  While this one still is, every fold is opened: the key would
/// else do nothing at each press.</param>
procedure OpenFoldAt( const AEditBuffer: IOTAEditBuffer; ARow: Integer; const AIsHidden: TFunc<Integer, Boolean> );
begin
  var View          := AEditBuffer.TopView;
  var Folds         : IOTAElideActions;
  if not Supports( View, IOTAElideActions, Folds ) then
    Exit;
  var TopLeft       := View.TopPos;
  AEditBuffer.EditBlock.Save;
  try
    AEditBuffer.EditPosition.Save;
    try
      AEditBuffer.EditPosition.Move( ARow, 1 );
      Folds.UnElideNearestBlock;
      if AIsHidden( ARow ) then
        Folds.UnElideAllBlocks;
    finally
      AEditBuffer.EditPosition.Restore;
      View.TopPos   := TopLeft;
    end;
  finally
    AEditBuffer.EditBlock.Restore;
  end;
  View.Paint;
end;

procedure TKeybindings.MoveLineBlockText( EditBuffer: IOTAEditBuffer; Down: Boolean );
type
  TBlock = record
    Row: Integer;
    Col: Integer;
    StartingRow: Integer;
    EndingRow: Integer;
    StartingColumn: Integer;
    EndingColumn: Integer;
  end;

var
  StartRow, EndRow, RowOffset: Integer;
  BlockSize         : Integer;
  EditBlock         : IOTAEditBlock;
  EditPosition      : IOTAEditPosition;
  Source            : UTF8String;
  Plan              : TLineMovePlan;
  Writer            : IOTAEditWriter;
  Block             : TBlock;
  Breakpoints       : TLineMoveBreakpoints;
{$IFNDEF CPUX64}
  EkView            : PEkView;
  RestoreFlags      : Int64;
  EditWriter        : TEditWriter;
{$ENDIF}

  // In a routine of its own, so that nothing holds the writer once it returns: the undo group ends with its release
  procedure WriteMove( const AWriter: IOTAEditWriter );
  begin
    var oWriter     := Pointer( AWriter );
    WriteLineMove( Plan, Length( Source ),
      procedure( AOffset: Integer )
      begin
        IOTAEditWriter( oWriter ).CopyTo( AOffset );
      end,
      procedure( AOffset: Integer )
      begin
        IOTAEditWriter( oWriter ).DeleteTo( AOffset );
      end,
      procedure( AText: UTF8String )
      begin
        IOTAEditWriter( oWriter ).Insert( PAnsiChar( AText ) );
      end );
  end;

begin
  // A read-only buffer refuses the writer; do nothing rather than raise into the key handler.
  if EditBuffer.IsReadOnly then
    Exit;

  EditPosition      := EditBuffer.EditPosition;
  EditBlock         := EditBuffer.EditBlock;
  StartRow          := EditPosition.Row;
  BlockSize         := EditBlock.Size;

  Block.Row         := EditPosition.Row;
  Block.Col         := EditPosition.Column;
  Block.StartingRow := EditBlock.StartingRow;
  Block.EndingRow   := EditBlock.EndingRow;
  Block.StartingColumn := EditBlock.StartingColumn;
  Block.EndingColumn := EditBlock.EndingColumn;

  if ( BlockSize <> 0 ) and ( EditBlock.Style = btColumn ) then
  begin
    // EditBlock.Starting*/Ending* are wrong in this mode, stick to moving one line
    Block.StartingRow := Block.Row;
    Block.EndingRow := Block.Row;
    BlockSize       := 0;
  end;
  if ( BlockSize <> 0 ) and not KeyActsOnBlock( Block.Row, Block.Col, Block.StartingRow, Block.EndingRow, Block.EndingColumn,
    EditBuffer.BufferOptions.PersistentBlocks ) then
    BlockSize       := 0;
  // If only the caret is in the last line and first column than ignore that line.
  if ( BlockSize > 0 ) and ( Block.EndingRow > Block.StartingRow ) and ( Block.EndingColumn = 1 ) then
  begin
    if Block.Row = Block.EndingRow then
      Dec( Block.Row );
    Dec( Block.EndingRow );
  end;

  if BlockSize = 0 then
    EndRow          := StartRow
  else
  begin
    StartRow        := Block.StartingRow;
    EndRow          := Block.EndingRow;
  end;

  if not LineMoveAllowed( StartRow, EndRow, EditBuffer.GetLinesInBuffer, Down ) then
    Exit;

  // A fold the move would tear is opened instead, so that the next press moves lines the user can see
  var IsHidden      := HiddenLinesOfView( EditBuffer.TopView );
  var FoldRow       := FoldRowInTheWay( StartRow, EndRow, Down, IsHidden );
  if FoldRow > 0 then
  begin
    OpenFoldAt( EditBuffer, FoldRow, IsHidden );
    Exit;
  end;

  Source            := GetEditorSource( EditBuffer );
  if PlanLineMove( Source, StartRow, EndRow, Down, Plan ) then
  begin
    Breakpoints     := TLineMoveBreakpoints.Create( EditBuffer, StartRow, EndRow, Down, Plan.InsertAt = Plan.BlockStart );
    try
      Writer          := EditBuffer.CreateUndoableWriter;
{$IFNDEF CPUX64}
      // Acquire the IDE-internal EkView by hand-casting the IOTAEditWriter to the
      // replica TEditWriter, whose fields sit at fixed 32-bit offsets. On Win64 the
      // 8-byte pointer fields shift every offset, so this cast and the EdModes
      // poking below are skipped; the block move itself uses only the documented
      // IOTAEditWriter API and stays correct (only undo grouping / persistent-block
      // restoration is degraded on x64).
      EditWriter      := TEditWriter( DelphiInterfaceToObject( Writer ) );
      if EditWriter = nil then
        raise ENotSupportedException.Create( 'EditBuffer is not a Delphi object' );
      if not EditWriter.ClassNameIs( 'TEditWriter' ) then
        raise ENotSupportedException.CreateFmt( 'EditBuffer (%s) is not of type TEditWriter', [ EditWriter.ClassName ] );
      EkView          := EditWriter.EkView;
      // Without the view the lines still move, as on Win64: only the caret's own moves are then undo steps
      if ( not EditorRecordIsAsExpected( EkView, EditBuffer.BufferOptions ) ) then
        EkView        := nil;
{$ENDIF}

      // The line beside the block goes to its other side; the block itself is only copied
      WriteMove( Writer );
      Writer          := nil; // end undo group
      Breakpoints.PutBack;

      if Down then
        RowOffset     := 1
      else
        RowOffset     := -1;

{$IFNDEF CPUX64}
      RestoreFlags    := SetEkViewEdModes( EkView, emDisableUndo or emPersistentBlocks, 0 );
      try
{$ENDIF}
        if BlockSize = 0 then
          EditPosition.Move( Block.Row + RowOffset, Block.Col )
        else
        begin
          EditBlock.Reset;
          EditBlock.Style := btNonInclusive;

          //PersistentBlocks := EditBuffer.BufferOptions.PersistentBlocks;
          try
            //EditBuffer.BufferOptions.PersistentBlocks := True;
            EditPosition.Move( Block.StartingRow + RowOffset, 1 );
            EditBlock.BeginBlock;
            try
              EditPosition.Move( Block.EndingRow + 1 + RowOffset, 1 );
              //EditPosition.MoveEOL;
            finally
              EditBlock.EndBlock;
            end;
            EditPosition.Move( Block.StartingRow + RowOffset, 1 );
          finally
            //EditBuffer.BufferOptions.PersistentBlocks := PersistentBlocks;
          end;
        end;
{$IFNDEF CPUX64}
      finally
        RestoreEkViewEdModes( EkView, RestoreFlags );
      end;
{$ENDIF}
    finally
      Breakpoints.Free;
    end;
  end;
end;

procedure TKeybindings.DoKeyBinding( const Context: IOTAKeyContext; KeyCode: TShortcut;
  var BindingResult: TKeyBindingResult );
begin
  BindingResult     := krUnhandled;
  var rAnswer       := krUnhandled;
  if KeyFaults.Run( 'Key Bindings',
    function: Boolean
    begin
      HandleKeyBinding( Context, KeyCode, rAnswer );
      Result        := rAnswer <> krUnhandled;
    end ) then
  begin
    // Unhandled here means that it failed and the fault was shown: the key is used up
    if rAnswer = krUnhandled then
      BindingResult := krHandled
    else
      BindingResult := rAnswer;
  end;
end;

procedure TKeybindings.HandleKeyBinding( const Context: IOTAKeyContext; KeyCode: TShortcut;
  var BindingResult: TKeyBindingResult );

  function GetIndentSize: Integer;
  begin
    Result          := ( BorlandIDEServices as IOTAEditorServices ).EditOptions.BlockIndent;
  end;

var
  EditPosition      : IOTAEditPosition;

  // Types a Tab as the editor's options say: smart tab aligns; otherwise a hard tab only when "Use tab character" is
  // on, else spaces to the next tab stop
  procedure InsertTab;
  begin
    var BufferOptions := ( BorlandIDEServices as IOTAEditorServices ).EditOptions.BufferOptions;
    if BufferOptions.SmartTab then
      EditPosition.Align( 1 )
    else if BufferOptions.UseTabCharacter then
      EditPosition.InsertCharacter( #9 )
    else
    begin
      // On a tab stop the distance to the next one can be 0: use the buffer's tab width then.
      var Distance  := EditPosition.DistanceToTab( sdForward );
      if Distance <= 0 then
        Distance    := TabWidthOf( BufferOptions.TabStops );
      EditPosition.InsertText( StringOfChar( ' ', Distance ) );
    end;
  end;

var
  EditBuffer        : IOTAEditBuffer;
  EditBlock         : IOTAEditBlock;
  Column            : Integer;
{$IFNDEF CPUX64}
  BindingRec        : TKeyBindingRec;
{$ENDIF}
begin
  BindingResult     := krUnhandled;

  EditBuffer        := Context.EditBuffer;
  if EditBuffer <> nil then
  begin
    EditPosition    := EditBuffer.EditPosition;
    if EditPosition = nil then
    begin
      // Non-text / read-only buffer (e.g. a designer surface): nothing to do.
      BindingResult := krUnhandled;
      Exit;
    end;
    // A read-only buffer refuses every edit: leave Tab and Shift+Tab unhandled before any branch
    // that indents or inserts ( on Win64 every unhandled Tab reaches the inserting fallback below,
    // so each Tab in a read-only file raised ).
    if EditBuffer.IsReadOnly and ( ( KeyCode = ShortCut( VK_TAB, [ ] ) ) or ( KeyCode = ShortCut( VK_TAB, [ ssShift ] ) ) ) then
      Exit;
    if Active then
    begin
      EditBlock     := EditBuffer.EditBlock;
      if ( EditBlock <> nil ) and ( EditBlock.Size > 0 ) and KeyActsOnBlock( EditPosition.Row, EditPosition.Column,
        EditBlock.StartingRow, EditBlock.EndingRow, EditBlock.EndingColumn,
        ( BorlandIDEServices as IOTAEditorServices ).EditOptions.BufferOptions.PersistentBlocks ) then
      begin
        if TabIndent and ( KeyCode = ShortCut( VK_TAB, [ ] ) ) then
        begin
          if ( IndentSingleLine or ( EditBlock.StartingRow <> EditBlock.EndingRow ) ) then // un/indent only if a line break is included in the block
            EditBlock.Indent( GetIndentSize )
          else
          begin
            // Delphi 2010 always uses "IndentSingleLine".  The selection goes first, as when typing over it, so that
            // the distance to the tab stop counts from its start.  A persistent block stays: the caret can be beside it.
            var Options := ( BorlandIDEServices as IOTAEditorServices ).EditOptions.BufferOptions;
            if Options.OverwriteBlocks and not Options.PersistentBlocks then
              EditBlock.Delete;
            InsertTab;
          end;
          BindingResult := krHandled;
        end
        else if TabIndent and ( KeyCode = ShortCut( VK_TAB, [ ssShift ] ) ) then
        begin
          if ( IndentSingleLine or ( EditBlock.StartingRow <> EditBlock.EndingRow ) ) then // un/indent only if a line break is included in the block
            EditBlock.Indent( -GetIndentSize )
          else
            EditPosition.Tab( -1 );
          BindingResult := krHandled;
        end;
      end;

      if BindingResult <> krHandled then
      begin
        if ExtendedHome and ( KeyCode = ShortCut( VK_HOME, [ ] ) ) then
        begin
          if SwitchedExtendedHome and ( EditPosition.Column > 1 ) then
          begin
            { First jump to the first non-whitespace and then to the BOL }
            Column  := EditPosition.Column;
            EditPosition.MoveBOL;
            SkipLineWhiteSpace( EditPosition );
            if EditPosition.Column = Column then
              EditPosition.MoveBOL;
            BindingResult := krHandled;
          end
          else
          begin
            { First jump to the BOL and then to the first non-whitespace }
            if EditPosition.Column = 1 then
            begin
              SkipLineWhiteSpace( EditPosition );
              BindingResult := krHandled;
            end;
          end;
        end

        // An option that is off leaves its fixed key to the command the user gave it to
        else if ExtendedCtrlLeftRight and ( ( KeyCode = ShortCut( VK_RIGHT, [ ssCtrl ] ) ) or
          ( KeyCode = ShortCut( VK_LEFT, [ ssCtrl ] ) ) ) then
        begin
          CtrlMoveCursor( nil, EditBuffer.TopView, EditPosition, Byte( KeyCode ) = VK_RIGHT );
          BindingResult := krHandled;
        end
        else if ExtendedCtrlLeftRight and ( ( KeyCode = ShortCut( VK_RIGHT, [ ssCtrl, ssShift ] ) ) or
          ( KeyCode = ShortCut( VK_LEFT, [ ssCtrl, ssShift ] ) ) ) then
        begin
          CtrlMoveCursor( EditBuffer, EditBuffer.TopView, EditPosition, Byte( KeyCode ) = VK_RIGHT );
          BindingResult := krHandled;
        end

        else if MoveLineBlock and ( FMoveLineBlockUpKey <> scNone ) and ( KeyCode = FMoveLineBlockUpKey ) then
        begin
          MoveLineBlockText( EditBuffer, False );
          BindingResult := krHandled;
        end
        else if MoveLineBlock and ( FMoveLineBlockDownKey <> scNone ) and ( KeyCode = FMoveLineBlockDownKey ) then
        begin
          MoveLineBlockText( EditBuffer, True );
          BindingResult := krHandled;
        end

        else if FindDeclOnCaret and ( KeyCode = ShortCut( VK_PRIOR, [ ssCtrl, ssAlt ] ) ) then
        begin
          // Only consume the keystroke if Find Declaration actually ran; else
          // leave it krUnhandled so the IDE's own handler can still act.
          if FindDeclaration( EditBuffer ) then
            BindingResult := krHandled;
        end

        else if SectionToggle and ( FSectionToggleUpKey <> scNone ) and ( KeyCode = FSectionToggleUpKey ) then
        begin
          ToggleSection( EditBuffer, False ); // Up -> jump to the interface section
          BindingResult := krHandled;
        end
        else if SectionToggle and ( FSectionToggleDownKey <> scNone ) and ( KeyCode = FSectionToggleDownKey ) then
        begin
          ToggleSection( EditBuffer, True ); // Down -> jump to the implementation section
          BindingResult := krHandled;
        end;

      end;

    end;

    if BindingResult = krUnhandled then
    begin
{$IFNDEF CPUX64}
      // GetNextBindingRec/FillBindingRec round-trip an x64 binding-list pointer
      // through the 32-bit TKeyBindingRec.Next field; in the 64-bit IDE the
      // truncated/sign-extended pointer AVs inside Kbclient.FillBindingRec and
      // wedges keystroke processing. Probe on Win32 only; on Win64 fall through
      // to our own HOME/TAB fallback handling below.
      if Context.GetKeyBindingRec( BindingRec ) and Context.KeyboardServices.GetNextBindingRec( BindingRec ) then
      begin
        { Let the next proc struggle with the IDE }
        BindingResult := krNextProc;
        Exit;
      end;
{$ENDIF}

      { The HOME key isn't processed when bound to a method }
      if KeyCode = ShortCut( VK_HOME, [ ] ) then
      begin
        EditPosition.MoveBOL;
        BindingResult := krHandled;
      end
      else if KeyCode = ShortCut( VK_TAB, [ ssShift ] ) then
      begin
        { The Shift-TAB key isn't processed when bound to a method }
        EditPosition.Tab( -1 );
        BindingResult := krHandled;
      end
      else if KeyCode = ShortCut( VK_TAB, [ ] ) then
      begin
        { The TAB key isn't processed when bound to a method; on Win64 every unhandled Tab ends here.  The IDE does not
          expand a code template either then, so it is asked to first. }
        var Templates: IOTACodeTemplateServices;
        if not ( Supports( BorlandIDEServices, IOTACodeTemplateServices, Templates ) and
          Templates.AutoComplete( EditBuffer.TopView, #9 ) ) then
          InsertTab;
        BindingResult := krHandled;
      end;
    end;
  end;
end;

function TKeybindings.FindDeclaration( EditBuffer: IOTAEditBuffer ): Boolean;
var
{$IFDEF CPUX64}
  I                 : Integer;
{$ELSE}
  DataModule        : TDataModule;
{$ENDIF CPUX64}
  FindDecl          : TComponent;
  EditCtrl          : TWinControl;
begin
  Result            := False;
  FindDecl          := nil;
{$IFDEF CPUX64}
  // The 64-bit coreide does not export EditorActionLists.  Find the action by name among the IDE's data
  // modules instead; when it is not there the key is left to the IDE.
  for I := 0 to Screen.DataModuleCount - 1 do
  begin
    FindDecl        := Screen.DataModules[ I ].FindComponent( 'FindDeclaration' );
    if FindDecl is TAction then
      Break;
    FindDecl        := nil;
  end;
{$ELSE}
  DataModule        := TDataModule( GetActualAddr( @EditorActionListsPtr )^ );
  if DataModule <> nil then
    FindDecl        := DataModule.FindComponent( 'FindDeclaration' );
{$ENDIF CPUX64}
  if FindDecl is TAction then
  begin
    EditCtrl        := Screen.ActiveControl;
    if ( EditCtrl <> nil ) and ( EditCtrl.Name = 'Editor' ) and EditCtrl.ClassNameIs( 'TEditControl' ) then
    begin
      // The IDE's action reads its editor from the list's Tag; put the old value back afterwards
      var oList     := TAction( FindDecl ).ActionList;
      var iOldTag   := oList.Tag;
      oList.Tag     := NativeInt( EditCtrl );
      try
        TAction( FindDecl ).Execute;
      finally
        oList.Tag   := iOldTag;
      end;
      Result        := True;
    end;
  end;
end;

procedure TKeybindings.ToggleSection( EditBuffer: IOTAEditBuffer; GoToImplementation: Boolean );
var
  Source            : UTF8String;
  EditPosition      : IOTAEditPosition;
  InterfaceRow, ImplementationRow: Integer;
  TargetRow         : Integer;
  Lexer             : TDelphiLexer;
  Token             : TToken;
begin
  if EditBuffer = nil then
    Exit;

  Source            := GetEditorSource( EditBuffer );
  if Source = '' then
    Exit;

  EditPosition      := EditBuffer.EditPosition;
  if EditPosition = nil then
    Exit;

  // Find the section keywords as tokens, so a comment or string line that merely starts with
  // "interface" or "implementation" is not taken for the section.  The first "interface" token is
  // the section keyword: a type's "= interface" can only follow it.
  InterfaceRow      := 0;
  ImplementationRow := 0;
  Lexer             := TDelphiLexer.Create( '', Source );
  try
    while ( ImplementationRow = 0 ) and Lexer.NextToken( Token ) do
      case Token.Kind of
        tkI_interface:
          if InterfaceRow = 0 then
            InterfaceRow := Token.Line + 1; // The lexer counts lines from 0.
        tkI_implementation:
          ImplementationRow := Token.Line + 1;
        // every other token is passed over
      end;
  finally
    Lexer.Free;
  end;

  // If we didn't find both sections, nothing to do
  if ( InterfaceRow = 0 ) or ( ImplementationRow = 0 ) then
    Exit;

  // The Up shortcut always lands on the interface section, the Down shortcut on
  // the implementation section, regardless of the current caret position.
  if GoToImplementation then
    TargetRow       := ImplementationRow + 1
  else
    TargetRow       := InterfaceRow + 1;

  // Clamp to the buffer so we never move past the last line.
  if TargetRow > EditBuffer.GetLinesInBuffer then
    TargetRow       := EditBuffer.GetLinesInBuffer;

  EditPosition.Move( TargetRow, 1 );
  EditBuffer.TopView.MoveViewToCursor;
end;

procedure TKeybindings.BindKeyboard( const BindingServices: IOTAKeyBindingServices );
begin
  if TabIndent then
  begin
    BindingServices.AddKeyBinding( [ ShortCut( VK_TAB, [ ssShift ] ) ], DoKeyBinding, nil, 0 );
    BindingServices.AddKeyBinding( [ ShortCut( VK_TAB, [ ] ) ], DoKeyBinding, nil, 0 );
  end;

  if ExtendedHome then
  begin
    BindingServices.AddKeyBinding( [ ShortCut( VK_HOME, [ ] ) ], DoKeyBinding, nil, 0 );
  end;

  if ExtendedCtrlLeftRight then
  begin
    BindingServices.AddKeyBinding( [ ShortCut( VK_RIGHT, [ ssCtrl ] ) ], DoKeyBinding, nil, 0 );
    BindingServices.AddKeyBinding( [ ShortCut( VK_RIGHT, [ ssCtrl, ssShift ] ) ], DoKeyBinding, nil, 0 );
    BindingServices.AddKeyBinding( [ ShortCut( VK_LEFT, [ ssCtrl ] ) ], DoKeyBinding, nil, 0 );
    BindingServices.AddKeyBinding( [ ShortCut( VK_LEFT, [ ssCtrl, ssShift ] ) ], DoKeyBinding, nil, 0 );
  end;

  if MoveLineBlock then
  begin
    if FMoveLineBlockUpKey <> scNone then
      BindingServices.AddKeyBinding( [ FMoveLineBlockUpKey ], DoKeyBinding, nil, 0 );
    if FMoveLineBlockDownKey <> scNone then
      BindingServices.AddKeyBinding( [ FMoveLineBlockDownKey ], DoKeyBinding, nil, 0 );
  end;

  if FindDeclOnCaret then
  begin
    BindingServices.AddKeyBinding( [ ShortCut( VK_PRIOR, [ ssCtrl, ssAlt ] ) ], DoKeyBinding, nil, 0 );
  end;

  if SectionToggle then
  begin
    if FSectionToggleUpKey <> scNone then
      BindingServices.AddKeyBinding( [ FSectionToggleUpKey ], DoKeyBinding, nil, 0 );
    if FSectionToggleDownKey <> scNone then
      BindingServices.AddKeyBinding( [ FSectionToggleDownKey ], DoKeyBinding, nil, 0 );
  end;

end;

function TKeybindings.GetBindingType: TBindingType;
begin
  Result            := btPartial;
end;

function TKeybindings.GetDisplayName: string;
begin
  Result            := 'DDevExtensions KeyBindings';
end;

function TKeybindings.GetName: string;
begin
  Result            := 'DDevExtensions.KeyBindings';
end;

procedure TKeybindings.AfterSave;
begin
end;

procedure TKeybindings.BeforeSave;
begin
end;

procedure TKeybindings.Destroyed;
begin
  // Called from inside RemoveKeyboardBinding too, but ReleaseAndNil has cleared the field by then
  if FRegistration <> nil then
    FRegistration.Abandon;
end;

procedure TKeybindings.Modified;
begin
end;

procedure TKeybindings.SetActive( const Value: Boolean );
var
  KS                : IOTAKeyboardServices;
begin
  if Value <> FActive then
  begin
    // The keyboard service can be unavailable during early load or teardown ( Destroy sets Active := False ): a
    // hard 'as' cast would raise EIntfCastError inside the destructor on Win64 shutdown
    if not Supports( BorlandIDEServices, IOTAKeyboardServices, KS ) then
    begin
      // No service left to remove the binding from: let go of it, and reflect the intent
      if FRegistration <> nil then
        FRegistration.Abandon;
      TIndexedLifetime.ReleaseAndNil( FRegistration );
      FActive       := Value;
      Exit;
    end;

    if FActive then
    begin
      // Off first: when removing raises, the binding is let go of all the same, and a later Active := True adds it
      FActive       := False;
      TIndexedLifetime.ReleaseAndNil( FRegistration );
    end;
    FActive         := Value;
    if FActive then
      // The service is looked up again when removing, not held from here
      FRegistration := TIndexedLifetime.Create( nil, KS.AddKeyboardBinding( Self ),
        procedure( const AIndex: Integer )
        begin
          ( BorlandIDEServices as IOTAKeyboardServices ).RemoveKeyboardBinding( AIndex );
        end );
    if not Application.Terminated then
      KS.RestartKeyboardServices;
  end;
end;

procedure TKeybindings.Loaded;
begin
  inherited Loaded;
  // An older build, or a hand edit, may have stored a key that would run while typing: it is none, as the page treats it
  if not IsUsableShortCut( FMoveLineBlockUpKey ) then
    FMoveLineBlockUpKey := scNone;
  if not IsUsableShortCut( FMoveLineBlockDownKey ) then
    FMoveLineBlockDownKey := scNone;
  if not IsUsableShortCut( FSectionToggleUpKey ) then
    FSectionToggleUpKey := scNone;
  if not IsUsableShortCut( FSectionToggleDownKey ) then
    FSectionToggleDownKey := scNone;
  if Active then
  begin
    Active          := False;
    Active          := True;
  end;
end;

end.

