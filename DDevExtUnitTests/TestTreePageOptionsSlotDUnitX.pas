{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>TreePageOptionsSlot</c>, which shows one DDevExtensions page in the IDE's Options dialog: the
/// cases of Plus Pack's <c>PlusPack.Tests.OptionsFrameSlot</c>, for our <c>ITreePageComponent</c> pages.
/// </summary>
unit TestTreePageOptionsSlotDUnitX;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, DUnitX.TestFramework, TreePages,
  TreePageOptionsSlot;

type
  /// <summary>Raised by the fake page when told to fail.</summary>
  ETestTreePage = class( Exception );

  /// <summary>A page frame that records what the slot asks of it, and raises when told to.</summary>
  TFakeTreePageFrame = class( TFrame, ITreePageComponent, ITreePageComponentEx )
  public
    /// <summary>The calls made, in order: SetUserData, SetTitle, LoadData, Selected, Unselected, SaveData.</summary>
    Calls: TArray<string>;
    /// <summary>The settings object it was handed.</summary>
    UserData: TObject;
    /// <summary>The title it was handed.</summary>
    Title: string;
    /// <summary>When True, LoadData raises.</summary>
    LoadRaises: Boolean;
    /// <summary>When True, SaveData raises.</summary>
    SaveRaises: Boolean;
    /// <summary>Records the call; raises when <c>LoadRaises</c>.</summary>
    /// <exception cref="ETestTreePage">LoadRaises is True.</exception>
    procedure LoadData;
    /// <summary>Records the call; raises when <c>SaveRaises</c>.</summary>
    /// <exception cref="ETestTreePage">SaveRaises is True.</exception>
    procedure SaveData;
    /// <summary>Records the call.</summary>
    procedure Selected;
    /// <summary>Records the call.</summary>
    procedure Unselected;
    /// <summary>Records the call and the object.</summary>
    /// <param name="AUserData">The settings object.</param>
    procedure SetUserData( AUserData: TObject );
    /// <summary>Records the call and the title.</summary>
    /// <param name="ACaption">The title.</param>
    procedure SetTitle( const ACaption: string );
  end;

  /// <summary>A component that implements the page interface but is not a frame, so the IDE could not host it.
  /// </summary>
  TNotAFramePage = class( TComponent, ITreePageComponent )
  public
    /// <summary>Does nothing.</summary>
    procedure LoadData;
    /// <summary>Does nothing.</summary>
    procedure SaveData;
    /// <summary>Does nothing.</summary>
    procedure Selected;
    /// <summary>Does nothing.</summary>
    procedure Unselected;
    /// <summary>Does nothing.</summary>
    /// <param name="AUserData">Not used.</param>
    procedure SetUserData( AUserData: TObject );
  end;

  /// <summary>The slot hands a shown page its settings and loads it, saves it once when the dialog is accepted, never
  /// saves a page that failed to load or was not shown, and always forgets the frame the IDE frees with the dialog.
  /// </summary>
  [ TestFixture ]
  TTestTreePageOptionsSlot = class
  private
    /// <summary>The settings object handed to the page.</summary>
    FSettings: TObject;
    /// <summary>The page frame of the current test.</summary>
    FFrame: TFakeTreePageFrame;
    /// <summary>The slot of the current test.</summary>
    FSlot: TTreePageOptionsSlot;
  public
    /// <summary>Makes the settings object, a slot for a fake page named Fake, and its frame.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the slot, the frame and the settings object.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a page the IDE could not host is refused when registered: a nil page, and a page whose class
    /// implements the interface but is not a frame ( the IDE creates a frame from <c>GetFrameClass</c> ).</summary>
    [ Test ]
    procedure Create_NilOrNotAFrame_Raises;
    /// <summary>Proves the page's tree caption and frame class come from the page.</summary>
    [ Test ]
    procedure CaptionAndFrameClass_FromPage;
    /// <summary>Proves a new frame gets the settings object, then its title, then loads: the page reads its settings
    /// in LoadData, so the object must be there first.</summary>
    [ Test ]
    procedure FrameCreated_HandsSettingsThenLoads;
    /// <summary>Proves a new frame stops taking the dialog's font and gets the IDE's default one: the IDE's Options
    /// dialog lends a larger font, which clipped the pages' fixed-width captions ( Key Bindings, 2026-12-14 ).</summary>
    [ Test ]
    procedure FrameCreated_GivesTheDefaultFont;
    /// <summary>Proves a control the page set to the old design font, Tahoma, at any depth, gets the default font's
    /// name, as DDevExtensions' own dialog gave it ( Dead Code Detector's and TODO Aggregator's hint labels ), and
    /// that another named font is left alone.</summary>
    [ Test ]
    procedure FrameCreated_TahomaControlsGetTheDefaultName;
    /// <summary>Proves an accepted dialog saves a shown page once, and then forgets the frame, so a later showing
    /// that never opens the page does not save a freed frame.</summary>
    [ Test ]
    procedure Accepted_SavesOnceThenForgets;
    /// <summary>Proves a cancelled dialog saves nothing, still pairs Selected with Unselected ( a page that starts
    /// something when selected stops it ), and forgets the frame.</summary>
    [ Test ]
    procedure Cancelled_NoSaveForgets;
    /// <summary>Proves an accepted dialog that never showed the page saves nothing ( there is no frame ).</summary>
    [ Test ]
    procedure AcceptedNotShown_NoSave;
    /// <summary>Proves a page whose load raised re-raises to the IDE and is never saved, so the values a broken load
    /// left on it cannot overwrite the settings; the next showing loads afresh.</summary>
    [ Test ]
    procedure LoadRaises_RaisesAndNeverSaves;
    /// <summary>Proves a save that raises reaches the caller and the frame is forgotten all the same.</summary>
    [ Test ]
    procedure SaveRaises_RaisesAndForgets;
    /// <summary>Proves the close the IDE sees never raises: a failed save comes back as text with the page's name, the error
    /// and its class, the frame is forgotten, and a save without a fault gives no text.</summary>
    [ Test ]
    procedure ClosedReporting_GivesTheFailure;
  end;

implementation

{$R *.dfm}

{ TFakeTreePageFrame }

procedure TFakeTreePageFrame.LoadData;
begin
  Calls             := Calls + [ 'LoadData' ];
  if LoadRaises then
    raise ETestTreePage.Create( 'load' );
end;

procedure TFakeTreePageFrame.SaveData;
begin
  Calls             := Calls + [ 'SaveData' ];
  if SaveRaises then
    raise ETestTreePage.Create( 'save' );
end;

procedure TFakeTreePageFrame.Selected;
begin
  Calls             := Calls + [ 'Selected' ];
end;

procedure TFakeTreePageFrame.Unselected;
begin
  Calls             := Calls + [ 'Unselected' ];
end;

procedure TFakeTreePageFrame.SetUserData( AUserData: TObject );
begin
  Calls             := Calls + [ 'SetUserData' ];
  UserData          := AUserData;
end;

procedure TFakeTreePageFrame.SetTitle( const ACaption: string );
begin
  Calls             := Calls + [ 'SetTitle' ];
  Title             := ACaption;
end;

{ TNotAFramePage }

procedure TNotAFramePage.LoadData;
begin
end;

procedure TNotAFramePage.SaveData;
begin
end;

procedure TNotAFramePage.Selected;
begin
end;

procedure TNotAFramePage.Unselected;
begin
end;

procedure TNotAFramePage.SetUserData( AUserData: TObject );
begin
end;

{ TTestTreePageOptionsSlot }

procedure TTestTreePageOptionsSlot.Setup;
begin
  FSettings         := TObject.Create;
  FSlot             := TTreePageOptionsSlot.Create( TTreePage.Create( 'Fake', TFakeTreePageFrame, FSettings ) );
  FFrame            := TFakeTreePageFrame.Create( nil );
end;

procedure TTestTreePageOptionsSlot.TearDown;
begin
  FreeAndNil( FSlot );
  FreeAndNil( FFrame );
  FreeAndNil( FSettings );
end;

procedure TTestTreePageOptionsSlot.Create_NilOrNotAFrame_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TTreePageOptionsSlot.Create( nil ).Free;
    end, EArgumentNilException );
  Assert.WillRaise(
    procedure
    begin
      TTreePageOptionsSlot.Create( TTreePage.Create( 'NotAFrame', TNotAFramePage ) ).Free;
    end, EArgumentException );
end;

procedure TTestTreePageOptionsSlot.CaptionAndFrameClass_FromPage;
begin
  Assert.AreEqual( 'Fake', FSlot.Caption );
  Assert.AreEqual( TCustomFrameClass( TFakeTreePageFrame ), FSlot.FrameClass );
end;

procedure TTestTreePageOptionsSlot.FrameCreated_HandsSettingsThenLoads;
begin
  FSlot.FrameCreated( FFrame );
  Assert.AreEqual( 'SetUserData,SetTitle,LoadData,Selected', string.Join( ',', FFrame.Calls ) );
  Assert.AreSame( FSettings, FFrame.UserData );
  Assert.AreEqual( 'Fake', FFrame.Title );
  Assert.AreSame( TCustomFrame( FFrame ), FSlot.Frame );
end;

procedure TTestTreePageOptionsSlot.FrameCreated_GivesTheDefaultFont;
begin
  // A parent's font, as the IDE's dialog lends it, different from the default in name and size
  FFrame.Font.Name  := 'Courier New';
  FFrame.Font.Height := DefFontData.Height - 7;
  FFrame.ParentFont := True;
  FSlot.FrameCreated( FFrame );
  Assert.IsFalse( FFrame.ParentFont, 'stops taking the dialog''s font' );
  Assert.AreEqual( UTF8ToString( DefFontData.Name ), FFrame.Font.Name, 'name' );
  Assert.AreEqual( DefFontData.Height, FFrame.Font.Height, 'height' );
end;

procedure TTestTreePageOptionsSlot.FrameCreated_TahomaControlsGetTheDefaultName;
begin
  // Owned by the frame, so freed with it
  var oPanel       := TPanel.Create( FFrame );
  oPanel.Parent    := FFrame;
  var oTahoma      := TLabel.Create( FFrame );
  oTahoma.Parent   := oPanel;
  oTahoma.ParentFont := False;
  oTahoma.Font.Name := 'Tahoma';
  var oOther       := TLabel.Create( FFrame );
  oOther.Parent    := oPanel;
  oOther.ParentFont := False;
  oOther.Font.Name := 'Courier New';
  FSlot.FrameCreated( FFrame );
  Assert.AreEqual( UTF8ToString( DefFontData.Name ), oTahoma.Font.Name, 'Tahoma, two levels down' );
  Assert.AreEqual( 'Courier New', oOther.Font.Name, 'another font' );
end;

procedure TTestTreePageOptionsSlot.Accepted_SavesOnceThenForgets;
begin
  FSlot.FrameCreated( FFrame );
  FFrame.Calls      := nil;
  FSlot.DialogClosed( True );
  Assert.AreEqual( 'Unselected,SaveData', string.Join( ',', FFrame.Calls ) );
  Assert.IsNull( FSlot.Frame );
  FSlot.DialogClosed( True );
  Assert.AreEqual( 'Unselected,SaveData', string.Join( ',', FFrame.Calls ), 'a second close saved again' );
end;

procedure TTestTreePageOptionsSlot.Cancelled_NoSaveForgets;
begin
  FSlot.FrameCreated( FFrame );
  FFrame.Calls      := nil;
  FSlot.DialogClosed( False );
  Assert.AreEqual( 'Unselected', string.Join( ',', FFrame.Calls ) );
  Assert.IsNull( FSlot.Frame );
end;

procedure TTestTreePageOptionsSlot.AcceptedNotShown_NoSave;
begin
  FSlot.DialogClosed( True );
  Assert.AreEqual( 0, Integer( Length( FFrame.Calls ) ) );
  Assert.IsNull( FSlot.Frame );
end;

procedure TTestTreePageOptionsSlot.LoadRaises_RaisesAndNeverSaves;
begin
  FFrame.LoadRaises := True;
  Assert.WillRaise(
    procedure
    begin
      FSlot.FrameCreated( FFrame );
    end, ETestTreePage );
  FFrame.Calls      := nil;
  FSlot.DialogClosed( True );
  Assert.AreEqual( '', string.Join( ',', FFrame.Calls ), 'a page that failed to load was saved' );
  Assert.IsNull( FSlot.Frame );

  // The next showing loads afresh, and saves when that load succeeds
  FFrame.LoadRaises := False;
  FSlot.FrameCreated( FFrame );
  FFrame.Calls      := nil;
  FSlot.DialogClosed( True );
  Assert.AreEqual( 'Unselected,SaveData', string.Join( ',', FFrame.Calls ) );
end;

procedure TTestTreePageOptionsSlot.SaveRaises_RaisesAndForgets;
begin
  FSlot.FrameCreated( FFrame );
  FFrame.SaveRaises := True;
  Assert.WillRaise(
    procedure
    begin
      FSlot.DialogClosed( True );
    end, ETestTreePage );
  Assert.IsNull( FSlot.Frame );
end;

procedure TTestTreePageOptionsSlot.ClosedReporting_GivesTheFailure;
begin
  FSlot.FrameCreated( FFrame );
  FFrame.SaveRaises := True;
  Assert.AreEqual( 'Fake: save ( ETestTreePage )', FSlot.DialogClosedReporting( True ) );
  Assert.IsNull( FSlot.Frame );
  FFrame.SaveRaises := False;
  FSlot.FrameCreated( FFrame );
  Assert.AreEqual( '', FSlot.DialogClosedReporting( True ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestTreePageOptionsSlot );

end.
