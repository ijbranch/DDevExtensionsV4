{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestActivateProjectCoreDUnitX;

/// <summary>
/// Tests for <c>ActivateProjectCore</c>, Activate Project's rules free of the IDE, taken from Plus Pack's
/// <c>PlusPack.Tests.ActivateProjectSettings</c> with it ( its registry round trip dropped: V4 stores the settings
/// through <c>TPluginConfig</c> ), plus the shared project lookup that Switch to Module Project now uses, the Key
/// Bindings page's shortcut check and the state of the options moved to the Projects page.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Activate Project's IDE-free rules ( a temporary folder per test for the picture lookup ).</summary>
  [ TestFixture ]
  TTestActivateProjectCore = class
  private
    /// <summary>The test's temporary folder.</summary>
    FFolder: string;
    /// <summary>Makes an empty file in the test's folder.</summary>
    /// <param name="AName">The file's name.</param>
    /// <returns>Its full path.</returns>
    function Touch( const AName: string ): string;
  public
    /// <summary>Creates a new, empty folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves the defaults: 48 pixels, seven to a row, no Activate shortcut ( Ctrl+Alt+A is GExperts' Insert
    /// Date/Time ), Ctrl+Alt+Shift+D and Ctrl+Alt+Shift+B for Switch, and no Create preview shortcut ( Ctrl+Alt+Shift+S
    /// is Refactoring Light's Change Signature ); and that SetDefaults puts them back.</summary>
    [ Test ]
    procedure TestDefaultsFollowTheClashRule;
    /// <summary>Proves the settings keep what is stored in range, as <c>TPluginConfig</c> loads it through the
    /// published properties: a picture size snaps to the nearest offered one ( the smaller between two, the ends
    /// beyond ), buttons per row clamp to 1..20, a shortcut is kept as given, and Assign copies all of it but refuses
    /// nil.</summary>
    [ Test ]
    procedure TestSettersKeepStoredValuesInRange;
    /// <summary>Proves an unusable stored shortcut ( a bare letter ) is never bound: BindableShortCut gives 0 for it
    /// while the setting keeps it for the page to show.</summary>
    [ Test ]
    procedure TestBindableShortCutDropsUnusableKeys;
    /// <summary>Proves the selection starts one step from the active project in the direction asked, from the ends
    /// when none is active, wraps both ways, is -1 with no projects, and refuses a negative count.</summary>
    [ Test ]
    procedure TestSwitchSelectionStartsOneStepAndWraps;
    /// <summary>Proves the shared lookup every project list now activates through: a project is found by its file
    /// name without regard to case, the first of two equal names wins, and one no longer in the group gives -1 ( so
    /// a project closed while a list was open is never handed back to the IDE ).</summary>
    [ Test ]
    procedure TestIndexOfProjectFileFindsByFileName;
    /// <summary>Proves the name every project list shows, Switch to Module Project's included: the file name without
    /// folder or extension, and empty for none.</summary>
    [ Test ]
    procedure TestProjectDisplayName;
    /// <summary>Proves the output folder's macros expand from the active platform and configuration, without regard
    /// to case, with the project's name and folder, through the resolver for any other, and fail for an unknown or
    /// unclosed one.</summary>
    [ Test ]
    procedure TestExpandMacros;
    /// <summary>Proves the executable's path: the project's folder for no output folder, a relative folder under the
    /// project's, an absolute one as it is, and False for an unexpandable folder or one no path may hold.</summary>
    [ Test ]
    procedure TestResolveExePath;
    /// <summary>Proves the picture lookup order: <c>SwitchProject.png</c>, then <c>.jpg</c>, then <c>.bmp</c>, then the
    /// executable when it exists, else none.</summary>
    [ Test ]
    procedure TestFindProjectPictureOrder;
    /// <summary>Proves the fallback picture size steps down one offered size at a time and stops at the smallest.
    /// </summary>
    [ Test ]
    procedure TestSmallerIconSize;
    /// <summary>Proves the two shortcut checks: a duplicate pair is found ( the first, by index ) while two with none
    /// are not, and a shortcut is usable only when none, a function key or holding Ctrl or Alt.</summary>
    [ Test ]
    procedure TestDuplicateAndUsableShortCuts;
    /// <summary>Proves the Key Bindings page's check of the four shortcuts: none is fine, an unusable key is named
    /// first ( with its command ), then a duplicate ( the second of the pair ), and a count other than four raises.
    /// </summary>
    [ Test ]
    procedure TestActivateShortCutProblem;
    /// <summary>Proves the state of an option moved to the Projects page: editable when its feature runs ( in the
    /// 64-bit IDE only if it is not 32-bit only ), greyed when its feature is switched off whatever the IDE, and the
    /// hint saying why, empty when editable.  The stored value itself is never touched by a greyed box.</summary>
    [ Test ]
    procedure TestMovedOptionState;
    /// <summary>Proves a PNG header claiming more than 4096 pixels a side is refused before <c>TPngImage</c>
    /// allocates for it, 4096 itself is not, and a short header or one whose first chunk is not IHDR is left alone.
    /// </summary>
    [ Test ]
    procedure TestPngHeaderTooLarge;
    /// <summary>Proves letting go of any modifier held at the start chooses, holding them all does not, a popup opened
    /// from the menu never chooses on release, and a shortcut's modifiers are read correctly.</summary>
    [ Test ]
    procedure TestReleaseChoosesAndModifiers;
    /// <summary>Proves the personality caption and the popup's row count ( at least one; below one refused ).
    /// </summary>
    [ Test ]
    procedure TestPersonalityCaptionAndRowsFor;
    /// <summary>Proves the environment lookup project macros fall back on: a variable that is set is found, one that is
    /// not gives False and an empty value, so the macro stays unresolved rather than becoming nothing.</summary>
    [ Test ]
    procedure TestEnvironmentMacro;
    /// <summary>Proves a preview's size: unchanged up to 256 a side, scaled to 256 beyond with the shape kept, never
    /// below one pixel, and no size refused.</summary>
    [ Test ]
    procedure TestPreviewSize;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, System.UITypes,
  Vcl.Menus,
  ActivateProjectCore;

{ TTestActivateProjectCore }

procedure TTestActivateProjectCore.Setup;
begin
  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtTests-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );
end;

procedure TTestActivateProjectCore.TearDown;
begin
  if TDirectory.Exists( FFolder ) then
    TDirectory.Delete( FFolder, True );
  // Cleared here, or the per-test leak check charges the string to the test
  FFolder           := '';
end;

function TTestActivateProjectCore.Touch( const AName: string ): string;
begin
  Result            := TPath.Combine( FFolder, AName );
  TFile.WriteAllText( Result, '' );
end;

procedure TTestActivateProjectCore.TestDefaultsFollowTheClashRule;
begin
  var Settings      := TActivateProjectSettings.Create;
  try
    Assert.AreEqual( 48, Settings.IconSize );
    Assert.AreEqual( 7, Settings.ButtonsPerRow );
    Assert.AreEqual<TShortCut>( 0, Settings.ShortCuts[ apcActivate ], 'Ctrl+Alt+A is GExperts''' );
    Assert.AreEqual<TShortCut>( scCtrl or scAlt or scShift or Ord( 'D' ), Settings.ShortCuts[ apcSwitchNext ] );
    Assert.AreEqual<TShortCut>( scCtrl or scAlt or scShift or Ord( 'B' ), Settings.ShortCuts[ apcSwitchPrior ] );
    Assert.AreEqual<TShortCut>( 0, Settings.ShortCuts[ apcCreatePreview ], 'Ctrl+Alt+Shift+S is Refactoring Light''s' );
    Settings.IconSize := 128;
    Settings.ButtonsPerRow := 3;
    Settings.ShortCuts[ apcActivate ] := scCtrl or Ord( 'Q' );
    Settings.SetDefaults;
    Assert.AreEqual( 48, Settings.IconSize );
    Assert.AreEqual( 7, Settings.ButtonsPerRow );
    Assert.AreEqual<TShortCut>( 0, Settings.ShortCuts[ apcActivate ] );
  finally
    Settings.Free;
  end;
end;

procedure TTestActivateProjectCore.TestSettersKeepStoredValuesInRange;
begin
  Assert.AreEqual( 48, TActivateProjectSettings.NearestIconSize( 48 ) );
  Assert.AreEqual( 48, TActivateProjectSettings.NearestIconSize( 50 ) );
  // 40 is 8 from 32 and from 48: the smaller
  Assert.AreEqual( 32, TActivateProjectSettings.NearestIconSize( 40 ) );
  Assert.AreEqual( 176, TActivateProjectSettings.NearestIconSize( 170 ) );
  Assert.AreEqual( 16, TActivateProjectSettings.NearestIconSize( -5 ) );
  Assert.AreEqual( 256, TActivateProjectSettings.NearestIconSize( 10000 ) );
  var Settings      := TActivateProjectSettings.Create;
  try
    // As a hand-edited settings file would load
    Settings.IconSize := 50;
    Assert.AreEqual( 48, Settings.IconSize );
    Settings.ButtonsPerRow := 0;
    Assert.AreEqual( 1, Settings.ButtonsPerRow );
    Settings.ButtonsPerRow := 99;
    Assert.AreEqual( 20, Settings.ButtonsPerRow );
    Settings.ButtonsPerRow := 12;
    Assert.AreEqual( 12, Settings.ButtonsPerRow );
    Settings.IconSize := 128;
    Settings.ShortCuts[ apcSwitchNext ] := scCtrl or Ord( 'J' );
    var Copy        := TActivateProjectSettings.Create;
    try
      Copy.Assign( Settings );
      Assert.AreEqual( 128, Copy.IconSize );
      Assert.AreEqual( 12, Copy.ButtonsPerRow );
      Assert.AreEqual<TShortCut>( scCtrl or Ord( 'J' ), Copy.ShortCuts[ apcSwitchNext ] );
      Assert.AreEqual<TShortCut>( scCtrl or scAlt or scShift or Ord( 'B' ), Copy.ShortCuts[ apcSwitchPrior ] );
      Assert.WillRaise(
        procedure
        begin
          Copy.Assign( nil );
        end, EArgumentNilException );
    finally
      Copy.Free;
    end;
  finally
    Settings.Free;
  end;
end;

procedure TTestActivateProjectCore.TestBindableShortCutDropsUnusableKeys;
begin
  var Settings      := TActivateProjectSettings.Create;
  try
    Settings.ShortCuts[ apcActivate ] := Ord( 'A' );
    Assert.AreEqual<TShortCut>( Ord( 'A' ), Settings.ShortCuts[ apcActivate ], 'kept for the page' );
    Assert.AreEqual<TShortCut>( 0, Settings.BindableShortCut( apcActivate ), 'never bound' );
    Assert.AreEqual<TShortCut>( scCtrl or scAlt or scShift or Ord( 'D' ), Settings.BindableShortCut( apcSwitchNext ) );
    Settings.ShortCuts[ apcCreatePreview ] := vkF9;
    Assert.AreEqual<TShortCut>( vkF9, Settings.BindableShortCut( apcCreatePreview ), 'a function key' );
  finally
    Settings.Free;
  end;
end;

procedure TTestActivateProjectCore.TestSwitchSelectionStartsOneStepAndWraps;
begin
  Assert.AreEqual( 3, TSwitchSelection.Start( 5, 2, True ).Index );
  Assert.AreEqual( 1, TSwitchSelection.Start( 5, 2, False ).Index );
  Assert.AreEqual( 0, TSwitchSelection.Start( 5, 4, True ).Index );
  Assert.AreEqual( 4, TSwitchSelection.Start( 5, 0, False ).Index );
  // No active project: the first going forwards, the last going backwards
  Assert.AreEqual( 0, TSwitchSelection.Start( 5, -1, True ).Index );
  Assert.AreEqual( 4, TSwitchSelection.Start( 5, 7, False ).Index );
  Assert.AreEqual( -1, TSwitchSelection.Start( 0, -1, True ).Index );
  var Selection     := TSwitchSelection.Start( 3, 0, True );
  Selection.Next;
  Assert.AreEqual( 2, Selection.Index );
  Selection.Next;
  Assert.AreEqual( 0, Selection.Index );
  Selection.Prior;
  Assert.AreEqual( 2, Selection.Index );
  var Empty         := TSwitchSelection.Start( 0, 0, True );
  Empty.Next;
  Empty.Prior;
  Assert.AreEqual( -1, Empty.Index );
  Assert.WillRaise(
    procedure
    begin
      TSwitchSelection.Start( -1, 0, True );
    end, EArgumentOutOfRangeException );
end;

procedure TTestActivateProjectCore.TestIndexOfProjectFileFindsByFileName;
begin
  var Files         : TArray<string> := [ 'C:\Work\App\App.dproj', 'C:\Work\Lib\Lib.dproj', 'C:\Work\Tests\Tests.dproj',
    'C:\Work\Lib\Lib.dproj' ];
  Assert.AreEqual( 0, IndexOfProjectFile( Files, 'C:\Work\App\App.dproj' ) );
  Assert.AreEqual( 2, IndexOfProjectFile( Files, 'c:\work\TESTS\tests.DPROJ' ), 'case ignored' );
  Assert.AreEqual( 1, IndexOfProjectFile( Files, 'C:\Work\Lib\Lib.dproj' ), 'the first of two' );
  Assert.AreEqual( -1, IndexOfProjectFile( Files, 'C:\Work\Gone\Gone.dproj' ), 'no longer in the group' );
  Assert.AreEqual( -1, IndexOfProjectFile( Files, 'App.dproj' ), 'a bare name is not the file' );
  Assert.AreEqual( -1, IndexOfProjectFile( nil, 'C:\Work\App\App.dproj' ), 'no group' );
end;

procedure TTestActivateProjectCore.TestProjectDisplayName;
begin
  Assert.AreEqual( 'App', ProjectDisplayName( 'C:\Work\App\App.dproj' ) );
  Assert.AreEqual( 'My.Unit.Tests', ProjectDisplayName( 'C:\Work\My.Unit.Tests.dproj' ) );
  Assert.AreEqual( '', ProjectDisplayName( '' ) );
end;

procedure TTestActivateProjectCore.TestExpandMacros;
begin
  var Project       := 'C:\Work\Demo\Demo.dproj';
  var Text          : string;
  Assert.IsTrue( TryExpandProjectMacros( '.\$(Platform)\$(Config)', 'Win64', 'Release', Project, nil, Text ) );
  Assert.AreEqual( '.\Win64\Release', Text );
  Assert.IsTrue( TryExpandProjectMacros( '$(platform)-$(CONFIG)-$(ProjectName)-$(MSBuildProjectName)', 'Win32', 'Debug',
    Project, nil, Text ) );
  Assert.AreEqual( 'Win32-Debug-Demo-Demo', Text );
  Assert.IsTrue( TryExpandProjectMacros( '$(ProjectDir)Out|$(MSBuildProjectDirectory)', 'Win64', 'Debug', Project, nil,
    Text ) );
  Assert.AreEqual( 'C:\Work\Demo\Out|C:\Work\Demo', Text );
  Assert.IsTrue( TryExpandProjectMacros( '$(OUTROOT)\bin', 'Win64', 'Debug', Project,
    function( const AName: string; out AValue: string ): Boolean
    begin
      Result        := AName = 'OUTROOT';
      AValue        := 'D:\Out';
    end, Text ) );
  Assert.AreEqual( 'D:\Out\bin', Text );
  Assert.IsFalse( TryExpandProjectMacros( '$(Unknown)\bin', 'Win64', 'Debug', Project, nil, Text ) );
  Assert.IsFalse( TryExpandProjectMacros( '.\$(Platform', 'Win64', 'Debug', Project, nil, Text ) );
end;

procedure TTestActivateProjectCore.TestResolveExePath;
begin
  var Project       := 'C:\Work\Demo\Demo.dproj';
  var Exe           : string;
  Assert.IsTrue( TryResolveExePath( Project, '', 'Win64', 'Debug', nil, Exe ) );
  Assert.AreEqual( 'C:\Work\Demo\Demo.exe', Exe );
  Assert.IsTrue( TryResolveExePath( Project, ' .\$(Platform)\$(Config) ', 'Win64', 'Release', nil, Exe ) );
  Assert.AreEqual( 'C:\Work\Demo\Win64\Release\Demo.exe', Exe );
  Assert.IsTrue( TryResolveExePath( Project, '..\Bin', 'Win64', 'Release', nil, Exe ) );
  Assert.AreEqual( 'C:\Work\Bin\Demo.exe', Exe );
  Assert.IsTrue( TryResolveExePath( Project, 'D:\Out\$(Platform)', 'Win32', 'Release', nil, Exe ) );
  Assert.AreEqual( 'D:\Out\Win32\Demo.exe', Exe );
  Assert.IsFalse( TryResolveExePath( Project, '$(NoSuchMacro)', 'Win64', 'Release', nil, Exe ) );
  Assert.IsFalse( TryResolveExePath( Project, '.\"Out"', 'Win64', 'Release', nil, Exe ) );
end;

procedure TTestActivateProjectCore.TestFindProjectPictureOrder;
begin
  var Project       := TPath.Combine( FFolder, 'Demo.dproj' );
  var Exe           := TPath.Combine( FFolder, 'Demo.exe' );
  var Picture       := FindProjectPicture( Project, Exe );
  Assert.AreEqual( Ord( ppkNone ), Ord( Picture.Kind ) );
  Assert.AreEqual( '', Picture.FileName );
  Touch( 'Demo.exe' );
  Picture           := FindProjectPicture( Project, Exe );
  Assert.AreEqual( Ord( ppkExeIcon ), Ord( Picture.Kind ) );
  Assert.AreEqual( Exe, Picture.FileName );
  Assert.AreEqual( Ord( ppkNone ), Ord( FindProjectPicture( Project, '' ).Kind ), 'no executable known' );
  var Bmp           := Touch( 'SwitchProject.bmp' );
  Picture           := FindProjectPicture( Project, Exe );
  Assert.AreEqual( Ord( ppkFile ), Ord( Picture.Kind ) );
  Assert.AreEqual( Bmp, Picture.FileName );
  var Jpg           := Touch( 'SwitchProject.jpg' );
  Assert.AreEqual( Jpg, FindProjectPicture( Project, Exe ).FileName );
  var Png           := Touch( 'SwitchProject.png' );
  Assert.AreEqual( Png, FindProjectPicture( Project, Exe ).FileName );
end;

procedure TTestActivateProjectCore.TestSmallerIconSize;
begin
  Assert.AreEqual( 176, SmallerIconSize( 256 ) );
  Assert.AreEqual( 48, SmallerIconSize( 64 ) );
  Assert.AreEqual( 48, SmallerIconSize( 50 ) );
  Assert.AreEqual( 16, SmallerIconSize( 32 ) );
  Assert.AreEqual( 16, SmallerIconSize( 16 ) );
  Assert.AreEqual( 16, SmallerIconSize( 1 ) );
end;

procedure TTestActivateProjectCore.TestDuplicateAndUsableShortCuts;
begin
  var CtrlAltA      := ShortCut( Ord( 'A' ), [ ssCtrl, ssAlt ] );
  var CtrlAltD      := ShortCut( Ord( 'D' ), [ ssCtrl, ssAlt, ssShift ] );
  var First, Second : Integer;
  Assert.IsFalse( FindDuplicateShortCut( [ CtrlAltA, CtrlAltD, 0, 0 ], First, Second ), 'two without one clash' );
  Assert.IsTrue( FindDuplicateShortCut( [ CtrlAltA, CtrlAltD, 0, CtrlAltD ], First, Second ) );
  Assert.AreEqual( 1, First );
  Assert.AreEqual( 3, Second );
  Assert.IsTrue( IsUsableShortCut( 0 ), 'none' );
  Assert.IsTrue( IsUsableShortCut( CtrlAltA ) );
  Assert.IsTrue( IsUsableShortCut( ShortCut( Ord( 'A' ), [ ssAlt ] ) ) );
  Assert.IsTrue( IsUsableShortCut( ShortCut( vkF9, [ ] ) ), 'a function key' );
  Assert.IsTrue( IsUsableShortCut( ShortCut( vkF24, [ ssShift ] ) ) );
  Assert.IsFalse( IsUsableShortCut( ShortCut( Ord( 'A' ), [ ] ) ), 'a bare letter runs while typing' );
  Assert.IsFalse( IsUsableShortCut( ShortCut( Ord( 'A' ), [ ssShift ] ) ), 'Shift+A is a capital A' );
  Assert.IsFalse( IsUsableShortCut( ShortCut( vkReturn, [ ] ) ) );
end;

procedure TTestActivateProjectCore.TestActivateShortCutProblem;
begin
  var Command       : TActivateProjectCommand;
  var CtrlAltD      := ShortCut( Ord( 'D' ), [ ssCtrl, ssAlt, ssShift ] );
  Assert.AreEqual( '', ActivateShortCutProblem( [ 0, 0, 0, 0 ], Command ), 'none at all' );
  Assert.AreEqual( '', ActivateShortCutProblem( [ 0, CtrlAltD, ShortCut( Ord( 'B' ), [ ssCtrl, ssAlt, ssShift ] ), 0 ],
    Command ), 'the defaults' );
  var Problem       := ActivateShortCutProblem( [ 0, CtrlAltD, Ord( 'X' ), CtrlAltD ], Command );
  Assert.AreEqual( Ord( apcSwitchPrior ), Ord( Command ), 'the unusable key comes first' );
  Assert.Contains( Problem, cCommandNames[ apcSwitchPrior ], 'the warning names the command' );
  Problem           := ActivateShortCutProblem( [ CtrlAltD, 0, 0, CtrlAltD ], Command );
  Assert.AreEqual( Ord( apcCreatePreview ), Ord( Command ), 'the second of the pair' );
  Assert.AreNotEqual( '', Problem );
  Assert.WillRaise(
    procedure
    begin
      ActivateShortCutProblem( [ 0, 0, 0 ], Command );
    end, EArgumentOutOfRangeException );
end;

procedure TTestActivateProjectCore.TestMovedOptionState;
begin
  // Running, 32-bit only: editable in the 32-bit IDE, greyed in the 64-bit one
  Assert.AreEqual( Ord( mosEditable ), Ord( MovedOptionState( True, True, False ) ) );
  Assert.AreEqual( Ord( mosNotOnWin64 ), Ord( MovedOptionState( True, True, True ) ) );
  // Running and not 32-bit only: editable in either
  Assert.AreEqual( Ord( mosEditable ), Ord( MovedOptionState( True, False, True ) ) );
  // Switched off: greyed in either IDE, and that reason wins
  Assert.AreEqual( Ord( mosFeatureOff ), Ord( MovedOptionState( False, True, True ) ) );
  Assert.AreEqual( Ord( mosFeatureOff ), Ord( MovedOptionState( False, False, False ) ) );
  Assert.AreEqual( '', MovedOptionHint( mosEditable ) );
  Assert.Contains( MovedOptionHint( mosFeatureOff ), 'DisabledFeatures' );
  Assert.Contains( MovedOptionHint( mosNotOnWin64 ), '64-bit' );
end;

/// <summary>The first 24 bytes of a PNG file: the signature, then an IHDR chunk claiming the given size.</summary>
/// <param name="AWidth">The width the header claims.</param>
/// <param name="AHeight">The height the header claims.</param>
/// <returns>The header bytes.</returns>
function PngHeader( const AWidth, AHeight: UInt32 ): TBytes;
begin
  Result            := [ $89, $50, $4E, $47, $0D, $0A, $1A, $0A, 0, 0, 0, 13, Ord( 'I' ), Ord( 'H' ), Ord( 'D' ),
    Ord( 'R' ), Byte( AWidth shr 24 ), Byte( AWidth shr 16 ), Byte( AWidth shr 8 ), Byte( AWidth ),
    Byte( AHeight shr 24 ), Byte( AHeight shr 16 ), Byte( AHeight shr 8 ), Byte( AHeight ) ];
end;

procedure TTestActivateProjectCore.TestPngHeaderTooLarge;
begin
  Assert.IsFalse( PngHeaderTooLarge( PngHeader( 256, 256 ) ), '256 x 256' );
  Assert.IsFalse( PngHeaderTooLarge( PngHeader( 4096, 4096 ) ), 'the limit itself' );
  Assert.IsTrue( PngHeaderTooLarge( PngHeader( 4097, 16 ) ), 'width 4097' );
  Assert.IsTrue( PngHeaderTooLarge( PngHeader( 16, 4097 ) ), 'height 4097' );
  Assert.IsTrue( PngHeaderTooLarge( PngHeader( 65536, 16 ) ), 'width 65536' );
  Assert.IsTrue( PngHeaderTooLarge( PngHeader( 16, $01000010 ) ), 'height with its top byte set' );
  var Short         := PngHeader( 60000, 60000 );
  SetLength( Short, Length( Short ) - 1 );
  Assert.IsFalse( PngHeaderTooLarge( Short ), 'too short' );
  for var Index := 12 to 15 do
  begin
    var Other       := PngHeader( 60000, 60000 );
    Other[ Index ]  := Ord( 'X' );
    Assert.IsFalse( PngHeaderTooLarge( Other ), 'chunk type with byte ' + Index.ToString + ' changed' );
  end;
  Assert.IsFalse( PngHeaderTooLarge( nil ), 'empty' );
end;

procedure TTestActivateProjectCore.TestReleaseChoosesAndModifiers;
begin
  Assert.IsTrue( ShortCutModifiers( scCtrl or scAlt or scShift or Ord( 'D' ) ) = [ ssCtrl, ssAlt, ssShift ] );
  Assert.IsTrue( ShortCutModifiers( scAlt or Ord( 'D' ) ) = [ ssAlt ] );
  Assert.IsTrue( ShortCutModifiers( Ord( 'D' ) ) = [ ] );
  Assert.IsFalse( ReleaseChooses( [ ssCtrl, ssAlt ], [ ssCtrl, ssAlt ] ) );
  Assert.IsFalse( ReleaseChooses( [ ssCtrl, ssAlt ], [ ssCtrl, ssAlt, ssShift ] ) );
  Assert.IsTrue( ReleaseChooses( [ ssCtrl, ssAlt ], [ ssCtrl ] ) );
  Assert.IsTrue( ReleaseChooses( [ ssCtrl ], [ ] ) );
  // Opened from the menu: only a click or a key chooses
  Assert.IsFalse( ReleaseChooses( [ ], [ ] ) );
end;

procedure TTestActivateProjectCore.TestPersonalityCaptionAndRowsFor;
begin
  Assert.AreEqual( 'Delphi', PersonalityCaption( 'Delphi.Personality' ) );
  Assert.AreEqual( 'Delphi', PersonalityCaption( 'Delphi' ) );
  Assert.AreEqual( '', PersonalityCaption( '' ) );
  Assert.AreEqual( 1, RowsFor( 0, 7 ) );
  Assert.AreEqual( 1, RowsFor( 7, 7 ) );
  Assert.AreEqual( 2, RowsFor( 8, 7 ) );
  Assert.WillRaise(
    procedure
    begin
      RowsFor( 3, 0 );
    end, EArgumentOutOfRangeException );
end;

procedure TTestActivateProjectCore.TestEnvironmentMacro;
begin
  var Value         : string;
  Assert.IsTrue( EnvironmentMacro( 'SystemRoot', Value ) );
  Assert.AreEqual( GetEnvironmentVariable( 'SystemRoot' ), Value );
  Assert.IsFalse( EnvironmentMacro( 'DDevExtNoSuchVariable', Value ) );
  Assert.AreEqual( '', Value );
end;

procedure TTestActivateProjectCore.TestPreviewSize;

  /// <summary>A preview's size as text.</summary>
  /// <param name="AWidth">The picture's width.</param>
  /// <param name="AHeight">The picture's height.</param>
  /// <returns>Such as <c>256x48</c>.</returns>
  function SizeText( const AWidth, AHeight: Integer ): string;
  begin
    var Size        := PreviewSize( AWidth, AHeight );
    Result          := Format( '%dx%d', [ Size.cx, Size.cy ] );
  end;

begin
  Assert.AreEqual( '256x256', SizeText( 256, 256 ) );
  Assert.AreEqual( '1x1', SizeText( 1, 1 ) );
  Assert.AreEqual( '256x48', SizeText( 5760, 1080 ) );
  Assert.AreEqual( '128x256', SizeText( 1000, 2000 ) );
  Assert.AreEqual( '256x1', SizeText( 60000, 2 ), 'never nothing' );
  Assert.WillRaise(
    procedure
    begin
      PreviewSize( 0, 5 );
    end, EArgumentOutOfRangeException );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestActivateProjectCore );

end.
