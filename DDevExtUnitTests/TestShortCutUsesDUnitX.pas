{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestShortCutUsesDUnitX;

/// <summary>Tests of <c>ShortCutUses</c>: every feature's shortcuts, and the one clash check.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The shortcut registry and clash check.</summary>
  [ TestFixture ]
  TTestShortCutUses = class
  public
    /// <summary>Proves a set of shortcuts is warned of a key it shares with another feature, and of two of its own on one
    /// key, but not of a clash between two others, nor of an empty key.</summary>
    [ Test ]
    procedure Clashes_OwnAgainstOwnAndOthersOnly;
    /// <summary>Proves the registry reports every source, in registration order, stops reporting a source once it is
    /// taken out, and refuses the same source twice.</summary>
    [ Test ]
    procedure Registry_ReportsEverySourceOnce;
    /// <summary>Proves a save warns only of a key it changes: a clash that was there before is not repeated ( Options OK
    /// saves every page, so it was repeated on every OK ), while a changed key, or one newly switched on, is checked
    /// against every other, each clash named once.</summary>
    [ Test ]
    procedure Changed_OnlyChangedKeysAreChecked;
    /// <summary>Proves a key moved from one page to another in one OK is no clash ( seen live 2026-12-15: the page
    /// that took the key saved first and still saw it on the other ).</summary>
    [ Test ]
    procedure Save_KeyMovedBetweenPagesIsNoClash;
    /// <summary>Proves a real clash is still named, once, when both pages changed to the same key in one OK; that a
    /// dialog where nothing was saved reports nothing; and that the check starts afresh for the next dialog, also
    /// after one that never finished.</summary>
    [ Test ]
    procedure Save_ClashIsNamedOnceAndEachDialogStartsAfresh;
    /// <summary>Proves every wrapped note on an options page sizes itself: a fixed height cut off the last lines in the
    /// IDE's font, which is larger than the design font ( DFM Link Guard and four more pages, 2026-12-15 ).</summary>
    [ Test ]
    procedure OptionPages_WrappedNotesHaveNoFixedHeight;
    /// <summary>Proves a shortcut box is told that a navigation key is the key of its own: without the mark Windows shows
    /// Ctrl+Alt+Up as the "Num 8" key.  Other keys carry no mark, and the modifiers are the control's own bits.</summary>
    [ Test ]
    procedure HotKeyControlValue_MarksNavigationKeys;
    /// <summary>Proves every button of the code-analysis windows, and every command of their list menus, has an access key,
    /// and that no two in one window or menu share it: Alt with a shared key only moves between them.</summary>
    /// <param name="AForm">The form file, below the source folder.</param>
    [ Test ]
    [ NamedTestCase( 'unreachable', 'UnreachableCodeDetector\FrmUnreachableCodeDetector.dfm' ) ]
    [ NamedTestCase( 'empty handlers', 'EmptyEventHandlerDetector\FrmEmptyEventHandlerDetector.dfm' ) ]
    [ NamedTestCase( 'DFM/PAS', 'DfmPasConsistency\FrmDfmPasConsistency.dfm' ) ]
    [ NamedTestCase( 'TODO', 'TodoAggregator\FrmTodoAggregator.dfm' ) ]
    procedure ResultWindows_AccessKeysAreThereAndUnique( const AForm: string );
    /// <summary>Proves every control with a hint in a page or window shows it: without <c>ShowHint</c>, its own or one it
    /// takes from a control around it, the text is written and never seen.  Every one that does not is named.</summary>
    [ Test ]
    procedure Forms_EveryHintIsShown;
    /// <summary>Proves a control takes <c>ShowHint</c> from the control around it unless it says otherwise, as the VCL has
    /// it, so the check over the forms neither misses a hint nor blames one that shows.</summary>
    [ Test ]
    procedure HiddenHints_FollowTheParent;
    /// <summary>Proves an option is reported as having no key only when it is on and every one of its keys is blank: one key
    /// makes it do something.</summary>
    [ Test ]
    procedure LacksEveryShortCut_OnAndAllBlank;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, Vcl.Menus, ShortCutUses,
  gllDelphiDFMParser;

procedure TTestShortCutUses.Clashes_OwnAgainstOwnAndOthersOnly;
begin
  var iCtrlK        := ShortCut( Ord( 'K' ), [ ssCtrl ] );
  var iCtrlJ        := ShortCut( Ord( 'J' ), [ ssCtrl ] );
  var aOthers       : TArray<TShortCutUse> := [ TShortCutUse.Make( 'B', 'Other K', iCtrlK ),
    TShortCutUse.Make( 'C', 'Third K', iCtrlK ), TShortCutUse.Make( 'C', 'None', scNone ) ];

  Assert.AreEqual( '', ShortCutClashes( [ TShortCutUse.Make( 'A', 'Mine', iCtrlJ ) ], aOthers ),
    'two other features on Ctrl+K are not this page''s clash' );
  Assert.AreEqual( '', ShortCutClashes( [ TShortCutUse.Make( 'A', 'Mine', scNone ) ], aOthers ), 'no key never clashes' );

  var sClashes      := ShortCutClashes( [ TShortCutUse.Make( 'A', 'Mine', iCtrlK ) ], aOthers );
  Assert.AreEqual( 'Mine and Other K both use Ctrl+K; only one of them will work.'#13#10 +
    'Mine and Third K both use Ctrl+K; only one of them will work.'#13#10, sClashes );

  sClashes          := ShortCutClashes( [ TShortCutUse.Make( 'A', 'Up', iCtrlJ ), TShortCutUse.Make( 'A', 'Down', iCtrlJ ) ],
    [] );
  Assert.AreEqual( 'Up and Down both use Ctrl+J; only one of them will work.'#13#10, sClashes, 'two of the page''s own' );
end;

procedure TTestShortCutUses.Registry_ReportsEverySourceOnce;
begin
  // Names no feature uses; counted from what is registered already, so another fixture's source does not matter
  var iBefore       := Length( RegisteredShortCutUses );
  RegisterShortCutSource( 'TestOne',
    function: TArray<TShortCutUse>
    begin
      Result        := [ TShortCutUse.Make( 'TestOne', 'One', 1 ) ];
    end );
  try
    RegisterShortCutSource( 'TestTwo',
      function: TArray<TShortCutUse>
      begin
        Result      := [ TShortCutUse.Make( 'TestTwo', 'Two', 2 ) ];
      end );
    try
      Assert.WillRaise(
        procedure
        begin
          RegisterShortCutSource( 'testone',
            function: TArray<TShortCutUse>
            begin
              Result := [];
            end );
        end, EInvalidOpException, 'a source registered twice ( case ignored )' );

      var aUses     := RegisteredShortCutUses;
      Assert.AreEqual( iBefore + 2, Length( aUses ) );
      Assert.AreEqual( 'One', aUses[ iBefore ].Name, 'registration order' );
      Assert.AreEqual( 'Two', aUses[ iBefore + 1 ].Name );
    finally
      UnregisterShortCutSource( 'TestTwo' );
    end;
    Assert.AreEqual( iBefore + 1, Length( RegisteredShortCutUses ), 'a source taken out reports nothing' );
  finally
    UnregisterShortCutSource( 'TestOne' );
  end;
  UnregisterShortCutSource( 'TestOne' ); // a source not registered is ignored
  Assert.AreEqual( iBefore, Length( RegisteredShortCutUses ) );
end;

procedure TTestShortCutUses.Changed_OnlyChangedKeysAreChecked;
begin
  var iCtrlK        := ShortCut( Ord( 'K' ), [ ssCtrl ] );
  var iCtrlJ        := ShortCut( Ord( 'J' ), [ ssCtrl ] );
  var rOther        := TShortCutUse.Make( 'B', 'Other', iCtrlK );
  var rUp           := TShortCutUse.Make( 'A', 'Up', iCtrlK );
  var aBefore       : TArray<TShortCutUse> := [ rUp, TShortCutUse.Make( 'A', 'Down', iCtrlJ ), rOther ];

  Assert.AreEqual( '', ChangedShortCutClashes( aBefore, aBefore ), 'a clash there before is not repeated' );
  Assert.AreEqual( 'Down and Up both use Ctrl+K; only one of them will work.'#13#10 +
    'Down and Other both use Ctrl+K; only one of them will work.'#13#10,
    ChangedShortCutClashes( aBefore, [ rUp, TShortCutUse.Make( 'A', 'Down', iCtrlK ), rOther ] ),
    'a changed key against every unchanged one' );
  Assert.AreEqual( 'Up and Other both use Ctrl+K; only one of them will work.'#13#10,
    ChangedShortCutClashes( [ rOther ], [ rUp, rOther ] ), 'a key newly switched on' );
end;

procedure TTestShortCutUses.Save_KeyMovedBetweenPagesIsNoClash;
begin
  var iTaker: TShortCut := scNone;
  var iGiver: TShortCut := ShortCut( VK_F11, [ ssCtrl, ssAlt ] );
  RegisterShortCutSource( 'TestTaker',
    function: TArray<TShortCutUse>
    begin
      Result        := [ TShortCutUse.Make( 'TestTaker', 'Taker', iTaker ) ];
    end );
  RegisterShortCutSource( 'TestGiver',
    function: TArray<TShortCutUse>
    begin
      Result        := [ TShortCutUse.Make( 'TestGiver', 'Giver', iGiver ) ];
    end );
  try
    var rCheck: TShortCutSaveCheck;
    rCheck.Reset;
    // The page that takes the key is saved first
    rCheck.BeforeSave;
    iTaker          := iGiver;
    rCheck.BeforeSave;
    iGiver          := scNone;
    Assert.AreEqual( '', rCheck.Finish );
  finally
    UnregisterShortCutSource( 'TestGiver' );
    UnregisterShortCutSource( 'TestTaker' );
  end;
end;

procedure TTestShortCutUses.Save_ClashIsNamedOnceAndEachDialogStartsAfresh;
begin
  var iKey          := ShortCut( VK_F11, [ ssCtrl, ssAlt ] );
  var iOne: TShortCut := scNone;
  var iTwo: TShortCut := scNone;
  RegisterShortCutSource( 'TestOne',
    function: TArray<TShortCutUse>
    begin
      Result        := [ TShortCutUse.Make( 'TestOne', 'One', iOne ) ];
    end );
  RegisterShortCutSource( 'TestTwo',
    function: TArray<TShortCutUse>
    begin
      Result        := [ TShortCutUse.Make( 'TestTwo', 'Two', iTwo ) ];
    end );
  try
    var rCheck: TShortCutSaveCheck;
    rCheck.Reset;
    Assert.AreEqual( '', rCheck.Finish, 'cancelled: nothing saved' );

    rCheck.BeforeSave;
    iOne            := iKey;
    rCheck.BeforeSave;
    iTwo            := iKey;
    Assert.AreEqual( 'One and Two both use ' + ShortCutToText( iKey ) + '; only one of them will work.'#13#10, rCheck.Finish,
      'the first page''s change is seen although the second page was saved after it' );
    Assert.AreEqual( '', rCheck.Finish, 'reported once' );

    rCheck.BeforeSave;
    Assert.AreEqual( '', rCheck.Finish, 'the next OK, nothing changed' );

    // The first page takes a key already in use; noting the keys again at the second page would hide it
    iOne            := scNone;
    rCheck.BeforeSave;
    iOne            := iKey;
    rCheck.BeforeSave;
    Assert.IsTrue( rCheck.Finish <> '', 'only the first call notes the keys' );

    // A dialog that never finished: the change made after it is not the next dialog's
    iTwo            := scNone;
    rCheck.BeforeSave;
    iTwo            := iKey;
    rCheck.Reset;
    rCheck.BeforeSave;
    Assert.AreEqual( '', rCheck.Finish, 'starts afresh' );
  finally
    UnregisterShortCutSource( 'TestTwo' );
    UnregisterShortCutSource( 'TestOne' );
  end;
end;

/// <summary>The plug-in's source folder, from the runner's own place ( <c>bin</c> or <c>DDevExtUnitTests</c> ).</summary>
/// <returns>The folder's full path.</returns>
function SourceDir: string;
begin
  Result            := TPath.GetFullPath( TPath.Combine( ExtractFilePath( ParamStr( 0 ) ), '..\Source' ) );
end;

procedure TTestShortCutUses.OptionPages_WrappedNotesHaveNoFixedHeight;
begin
  var iNotes        := 0;
  for var sFile in TDirectory.GetFiles( SourceDir, 'FrmeOptionPage*.dfm', TSearchOption.soAllDirectories ) do
  begin
    // One object per piece: the text from its "object" line to the next one
    var bFixed      := False;
    var bWraps      := False;
    var sName       := '';
    for var sLine in TFile.ReadAllLines( sFile ) + [ 'object' ] do
    begin
      var sText     := sLine.Trim;
      if sText.StartsWith( 'object' ) or sText.StartsWith( 'inherited' ) then
      begin
        Assert.IsFalse( bFixed and bWraps, ExtractFileName( sFile ) + ': ' + sName );
        if bWraps then
          Inc( iNotes );
        bFixed      := False;
        bWraps      := False;
        sName       := sText;
      end
      else if sText = 'AutoSize = False' then
        bFixed      := True
      else if ( sText = 'WordWrap = True' ) or sText.Contains( '#13' ) then // more than one line, by wrapping or as written
        bWraps      := True;
    end;
  end;
  Assert.IsTrue( iNotes >= 9, 'the pages with notes were found' );
end;

procedure TTestShortCutUses.HotKeyControlValue_MarksNavigationKeys;
begin
  Assert.AreEqual<Word>( $0E00 or VK_UP, HotKeyControlValue( ShortCut( VK_UP, [ ssCtrl, ssAlt ] ) ) );
  for var iKey in TArray<Word>.Create( VK_LEFT, VK_RIGHT, VK_DOWN, VK_PRIOR, VK_NEXT, VK_HOME, VK_END, VK_INSERT, VK_DELETE ) do
    Assert.AreEqual<Word>( $0900 or iKey, HotKeyControlValue( ShortCut( iKey, [ ssShift ] ) ), iKey.ToString );
  Assert.AreEqual<Word>( $0200 or Ord( 'K' ), HotKeyControlValue( ShortCut( Ord( 'K' ), [ ssCtrl ] ) ) );
  Assert.AreEqual<Word>( $0400 or VK_NUMPAD8, HotKeyControlValue( ShortCut( VK_NUMPAD8, [ ssAlt ] ) ) );
  Assert.AreEqual<Word>( VK_F5, HotKeyControlValue( VK_F5 ) );
  Assert.AreEqual<Word>( 0, HotKeyControlValue( scNone ) );
end;

procedure TTestShortCutUses.ResultWindows_AccessKeysAreThereAndUnique( const AForm: string );
begin
  var sWindowKeys   := '';
  var sMenuKeys     := '';
  var sObject       := '';
  for var sLine in TFile.ReadAllLines( TPath.Combine( SourceDir, AForm ) ) do
  begin
    var sText       := sLine.Trim;
    if sText.StartsWith( 'object ' ) then
      sObject       := sText
    else if sText.StartsWith( 'Caption = ' ) and ( sText <> 'Caption = ''-''' ) then
    begin
      var iMark     := sText.IndexOf( '&' );
      var bMenu     := sObject.EndsWith( ': TMenuItem' );
      if iMark < 0 then
        Assert.IsFalse( bMenu or sObject.EndsWith( ': TBitBtn' ), sObject + ' has no access key' )
      else
      begin
        var sKey    := sText.Substring( iMark + 1, 1 ).ToUpper;
        if bMenu then
        begin
          Assert.IsFalse( sMenuKeys.Contains( sKey ), sObject + ': ' + sKey );
          sMenuKeys := sMenuKeys + sKey;
        end
        else
        begin
          Assert.IsFalse( sWindowKeys.Contains( sKey ), sObject + ': ' + sKey );
          sWindowKeys := sWindowKeys + sKey;
        end;
      end;
    end;
  end;
  Assert.AreEqual( 2, sMenuKeys.Length, 'Open File and Copy to Clipboard' );
  Assert.IsTrue( sWindowKeys.Length >= 3, 'Scan, Export and Close' );
end;

/// <summary>The controls of a form that have a hint and do not show it.  An action or a menu item is not a control: its hint
/// belongs to the button it is linked to.</summary>
/// <param name="AComponent">Where to start.</param>
/// <param name="AShown">Whether the control around it shows hints.</param>
/// <param name="AWithHint">Counts the controls with a hint.</param>
/// <returns>Their names, each after a blank.</returns>
function HiddenHints( const AComponent: TDfmComponent; AShown: Boolean; var AWithHint: Integer ): string;
begin
  Result            := '';
  if AComponent.TypeName.EndsWith( 'Action' ) or AComponent.TypeName.EndsWith( 'MenuItem' ) then
    Exit;
  var oShow         := AComponent.FindProperty( 'ShowHint' );
  var oParentShow   := AComponent.FindProperty( 'ParentShowHint' );
  var bShown        := AShown;
  if oShow <> nil then
    bShown          := SameText( oShow.RawValue.Trim, 'True' )
  else if ( oParentShow <> nil ) and SameText( oParentShow.RawValue.Trim, 'False' ) then
    bShown          := False; // on its own, with the default
  if AComponent.FindProperty( 'Hint' ) <> nil then
  begin
    Inc( AWithHint );
    if not bShown then
      Result        := ' ' + AComponent.Name;
  end;
  for var oChild in AComponent.Children do
    Result          := Result + HiddenHints( oChild, bShown, AWithHint );
end;

procedure TTestShortCutUses.Forms_EveryHintIsShown;
begin
  var iWithHint     := 0;
  var sHidden       := '';
  for var sFile in TDirectory.GetFiles( SourceDir, '*.dfm', TSearchOption.soAllDirectories ) do
  begin
    var oForm       := TDelphiDfmParser.Parse( TFile.ReadAllText( sFile, TEncoding.UTF8 ) );
    try
      var sNames    := HiddenHints( oForm.Root, False, iWithHint );
      if sNames <> '' then
        sHidden     := sHidden + ExtractFileName( sFile ) + ':' + sNames + '; ';
    finally
      oForm.Free;
    end;
  end;
  Assert.AreEqual( '', sHidden );
  Assert.IsTrue( iWithHint >= 25, 'the controls with hints were found: ' + iWithHint.ToString );
end;

procedure TTestShortCutUses.HiddenHints_FollowTheParent;
begin
  var oForm         := TDelphiDfmParser.Parse( string.Join( #13#10, [
    'object Form1: TForm1',
    '  object Alone: TLabel',
    '    Hint = ''x''',
    '  end',
    '  object Panel1: TPanel',
    '    ShowHint = True',
    '    object Inside: TLabel',
    '      Hint = ''x''',
    '    end',
    '    object Opted: TLabel',
    '      Hint = ''x''',
    '      ParentShowHint = False',
    '    end',
    '    object Off: TLabel',
    '      Hint = ''x''',
    '      ShowHint = False',
    '    end',
    '  end',
    '  object Own: TLabel',
    '    Hint = ''x''',
    '    ParentShowHint = False',
    '    ShowHint = True',
    '  end',
    '  object Action1: TAction',
    '    Hint = ''x''',
    '  end',
    'end', '' ] ) );
  try
    var iWithHint   := 0;
    Assert.AreEqual( ' Alone Opted Off', HiddenHints( oForm.Root, False, iWithHint ) );
    Assert.AreEqual( 5, iWithHint );
  finally
    oForm.Free;
  end;
end;

procedure TTestShortCutUses.LacksEveryShortCut_OnAndAllBlank;
begin
  var iKey          := ShortCut( VK_UP, [ ssCtrl ] );
  Assert.IsTrue( LacksEveryShortCut( True, [ scNone, scNone ] ), 'on, both blank' );
  Assert.IsFalse( LacksEveryShortCut( True, [ iKey, scNone ] ), 'the first is set' );
  Assert.IsFalse( LacksEveryShortCut( True, [ scNone, iKey ] ), 'the second is set' );
  Assert.IsFalse( LacksEveryShortCut( False, [ scNone, scNone ] ), 'an option that is off lacks nothing' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestShortCutUses );

end.
