{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Bookmark Guide, by Jeremy North ( JED          *}
{* Software ).                                                                *}
{*                                                                            *}
{******************************************************************************}

unit FrmeOptionPageBookmarkGuide;

/// <summary>The Bookmark Guide's options page: whether the column shows and where, how much code a preview shows,
/// where a bookmark gone to is put, and how long the mouse rests before a preview.</summary>

interface

uses
  System.Classes, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, TreePages, FrmeBase,
  BookmarkGuideCore;

type
  /// <summary>Frame implementing ITreePageComponent for the Bookmark Guide options page.</summary>
  TFrameOptionPageBookmarkGuide = class( TFrameBase, ITreePageComponent )
    /// <summary>Shows or hides the column.</summary>
    cbxEnabled: TCheckBox;
    /// <summary>Labels the column place.</summary>
    lblColumnPlace: TLabel;
    /// <summary>The column place; item order matches TBookmarkGuideColumnPlace.</summary>
    cboColumnPlace: TComboBox;
    /// <summary>Labels the lines before.</summary>
    lblLinesBefore: TLabel;
    /// <summary>The lines before, typed.</summary>
    edtLinesBefore: TEdit;
    /// <summary>The lines before, stepped.</summary>
    udLinesBefore: TUpDown;
    /// <summary>Labels the lines after.</summary>
    lblLinesAfter: TLabel;
    /// <summary>The lines after, typed.</summary>
    edtLinesAfter: TEdit;
    /// <summary>The lines after, stepped.</summary>
    udLinesAfter: TUpDown;
    /// <summary>Labels the go-to place.</summary>
    lblGoToPlace: TLabel;
    /// <summary>The go-to place; item order matches TBookmarkGoToPlace.</summary>
    cboGoToPlace: TComboBox;
    /// <summary>Labels the hover delay.</summary>
    lblHoverDelay: TLabel;
    /// <summary>The hover delay, typed.</summary>
    edtHoverDelay: TEdit;
    /// <summary>The hover delay, stepped by 100 ms.</summary>
    udHoverDelay: TUpDown;
    /// <summary>Says the IDE marks bookmarks on the scroll bar itself.</summary>
    lblNote: TLabel;
    /// <summary>Enables the other controls with the check box.</summary>
    /// <param name="Sender">The check box.</param>
    procedure cbxEnabledClick( Sender: TObject );
  private
    /// <summary>Configuration instance bound to this frame ( typed as TObject to avoid a circular unit reference ).
    /// </summary>
    FConfig: TObject;
    /// <summary>The configuration this page edits.</summary>
    /// <returns>The TBookmarkGuideConfig given to <see cref="SetUserData"/>.</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TBookmarkGuideConfig.</exception>
    function Config: TObject;
  public
    /// <summary>Receives the TBookmarkGuideConfig instance to edit.</summary>
    /// <param name="UserData">A TBookmarkGuideConfig instance.</param>
    procedure SetUserData( UserData: TObject );
    /// <summary>Loads the configuration into the controls.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TBookmarkGuideConfig.</exception>
    procedure LoadData;
    /// <summary>Saves the controls into the configuration and applies them at once; a number typed past its range
    /// is held to it.</summary>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The page was given no TBookmarkGuideConfig.</exception>
    procedure SaveData;
    /// <summary>Called when the page becomes the selected page.</summary>
    procedure Selected;
    /// <summary>Called when the page is no longer selected.</summary>
    procedure Unselected;
  end;

implementation

uses
  System.SysUtils, System.Math, BookmarkGuideFeature, TypedNumber;

{$R *.dfm}

{ TFrameOptionPageBookmarkGuide }

function TFrameOptionPageBookmarkGuide.Config: TObject;
begin

  if FConfig is not TBookmarkGuideConfig then
    raise EProgrammerNotFound.Create( 'TFrameOptionPageBookmarkGuide: no TBookmarkGuideConfig to edit' );
  Result            := FConfig;

end;

procedure TFrameOptionPageBookmarkGuide.SetUserData( UserData: TObject );
begin

  FConfig           := UserData;

end;

procedure TFrameOptionPageBookmarkGuide.LoadData;
begin

  var rSettings     := TBookmarkGuideConfig( Config ).Settings;
  udLinesBefore.Max := cMaxPreviewLines;
  udLinesAfter.Max  := cMaxPreviewLines;
  udHoverDelay.Min  := cMinHoverDelay;
  udHoverDelay.Max  := cMaxHoverDelay;
  cbxEnabled.Checked := rSettings.Enabled;
  cboColumnPlace.ItemIndex := Ord( rSettings.ColumnPlace );
  udLinesBefore.Position := rSettings.LinesBefore;
  udLinesAfter.Position := rSettings.LinesAfter;
  cboGoToPlace.ItemIndex := Ord( rSettings.GoToPlace );
  udHoverDelay.Position := rSettings.HoverDelay;
  cbxEnabledClick( cbxEnabled );

end;

procedure TFrameOptionPageBookmarkGuide.SaveData;
begin

  var rSettings     := TBookmarkGuideConfig( Config ).Settings;
  rSettings.Enabled := cbxEnabled.Checked;
  if InRange( cboColumnPlace.ItemIndex, Ord( Low( TBookmarkGuideColumnPlace ) ),
    Ord( High( TBookmarkGuideColumnPlace ) ) ) then
    rSettings.ColumnPlace := TBookmarkGuideColumnPlace( cboColumnPlace.ItemIndex );
  rSettings.LinesBefore := TypedNumberOr( edtLinesBefore.Text, rSettings.LinesBefore, 0, cMaxPreviewLines );
  rSettings.LinesAfter := TypedNumberOr( edtLinesAfter.Text, rSettings.LinesAfter, 0, cMaxPreviewLines );
  if InRange( cboGoToPlace.ItemIndex, Ord( Low( TBookmarkGoToPlace ) ), Ord( High( TBookmarkGoToPlace ) ) ) then
    rSettings.GoToPlace := TBookmarkGoToPlace( cboGoToPlace.ItemIndex );
  rSettings.HoverDelay := TypedNumberOr( edtHoverDelay.Text, rSettings.HoverDelay, cMinHoverDelay, cMaxHoverDelay );
  TBookmarkGuideConfig( Config ).Settings := rSettings;
  TBookmarkGuideConfig( Config ).Save;
  TBookmarkGuideConfig( Config ).ApplySettings;

end;

procedure TFrameOptionPageBookmarkGuide.Selected;
begin
end;

procedure TFrameOptionPageBookmarkGuide.Unselected;
begin
end;

procedure TFrameOptionPageBookmarkGuide.cbxEnabledClick( Sender: TObject );
begin

  var bOn           := cbxEnabled.Checked;
  for var oControl in [ TControl( lblColumnPlace ), cboColumnPlace, lblLinesBefore, edtLinesBefore, udLinesBefore,
    lblLinesAfter, edtLinesAfter, udLinesAfter, lblGoToPlace, cboGoToPlace, lblHoverDelay, edtHoverDelay,
    udHoverDelay ] do
    oControl.Enabled := bOn;

end;

end.
