{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestActionHintsDUnitX;

/// <summary>
/// Tests for Action Hints' IDE-free units: the text rules in <c>ActionHintsCore</c>, and in <c>ActionHintsViews</c>
/// which hints are changed, the change made, and the hint window's check of the data it is given.
/// </summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The text an action hint shows, and the check that the hint event is shared.</summary>
  [ TestFixture ]
  TTestActionHintText = class
  public
    /// <summary>Proves a title loses a single accelerator mark and keeps a doubled one as one, at the start, in the
    /// middle and at the end: a title must read as the menu shows it, and an ampersand the caption means must
    /// survive.</summary>
    [ Test ]
    procedure Title_SingleMarkGoesDoubleKept;
    /// <summary>Proves a trailing ellipsis goes in both its forms, with the space before it, and that full stops
    /// elsewhere stay: "Open..." is titled "Open", but a dotted name is not cut.</summary>
    [ Test ]
    procedure StripEllipsis_TrailingOnly;
    /// <summary>Proves the title comes from the caption, the shortcut is kept, the description is the hint's long
    /// part and an enabled action has no disabled note.</summary>
    [ Test ]
    procedure Build_TitleShortCutDescription;
    /// <summary>Proves a description that only repeats the title ( case and a trailing full stop aside ) is dropped,
    /// so the hint does not say the same thing twice, while one that says more is kept; and that a disabled action is
    /// marked.</summary>
    [ Test ]
    procedure Build_RepeatedDescriptionDropped;
    /// <summary>Proves an action with no caption takes its title from the hint's short part, and one with neither has
    /// an empty title ( the hint is then left alone ).</summary>
    [ Test ]
    procedure Build_NoCaption_TitleFromShortHint;
    /// <summary>Proves the plain form: the shortcut in brackets after the title, then the description and the
    /// disabled note each on a line of their own, and nothing added for a part that is empty.</summary>
    [ Test ]
    procedure Plain_PartsOnLinesOfTheirOwn;
    /// <summary>Proves the multicaster check: True for the handler <c>Vcl.AppEvnts</c> puts on
    /// <c>Application.OnShowHint</c>, False for any other object's method ( another class of <c>Vcl.AppEvnts</c>
    /// too ) and for no handler, so the feature never joins an event its handler would not be called from.</summary>
    [ Test ]
    procedure IsMultiCasterHandler_OnlyTheVclOne;
  end;

  /// <summary>The VCL side: which hints are changed, the change, and the window's check of its data.</summary>
  [ TestFixture ]
  TTestActionHintViews = class
  public
    /// <summary>Proves only a hint for a control bound to a <c>TCustomAction</c> is taken, and only while it is still
    /// nobody else's: data already set, a hint window class other than the application's, or a hint set on the
    /// control itself in place of the action's leaves it alone.</summary>
    [ Test ]
    procedure HintAction_OnlyAnUnclaimedActionHint;
    /// <summary>Proves the change: the text goes into the store, the data points at the store, the window class is
    /// ours and both hint strings are the plain form; an action with neither caption nor hint changes nothing, and no
    /// action is refused.</summary>
    [ Test ]
    procedure Apply_SetsDataWindowAndPlainString;
    /// <summary>Proves the window shows the data only when it is the store the change filled and belongs to the hint
    /// string it is given: another handler's data ( even with the same text ) and a string changed after ours ran
    /// both show as a plain title, never as our data read from memory that is not ours; and a description makes the
    /// hint taller.</summary>
    [ Test ]
    procedure Window_TrustsOnlyItsOwnMatchingData;
    /// <summary>Proves the release: with one of our hint windows held by the application, the release leaves none,
    /// and a window of the standard class in its place, so no object whose code is in the plug-in outlives it.
    /// </summary>
    [ Test ]
    procedure Release_FreesOurHintWindow;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Types, Vcl.Controls, Vcl.StdCtrls, Vcl.ActnList, Vcl.Menus, Vcl.Forms,
  Vcl.AppEvnts, ActionHintsCore, ActionHintsViews;

type
  /// <summary>An object with a method of the hint event's shape that is not the multicaster.</summary>
  TOtherHandler = class
  public
    /// <summary>Does nothing.</summary>
    /// <param name="HintStr">Unused.</param>
    /// <param name="CanShow">Unused.</param>
    /// <param name="HintInfo">Unused.</param>
    procedure ShowHint( var HintStr: string; var CanShow: Boolean; var HintInfo: Vcl.Controls.THintInfo );
  end;

procedure TOtherHandler.ShowHint( var HintStr: string; var CanShow: Boolean; var HintInfo: Vcl.Controls.THintInfo );
begin
end;

/// <summary>A hint information record as the application fills it before the hint event.</summary>
/// <param name="AControl">The control the hint is for.</param>
/// <returns>The record, with the application's window class and no data.</returns>
function FreshHintInfo( const AControl: TControl ): Vcl.Controls.THintInfo;
begin

  Result            := Default( Vcl.Controls.THintInfo );
  Result.HintControl := AControl;
  Result.HintWindowClass := Vcl.Forms.HintWindowClass;
  Result.HintData   := nil;

end;

{ TTestActionHintText }

procedure TTestActionHintText.Title_SingleMarkGoesDoubleKept;
begin

  Assert.AreEqual( 'Save', BuildActionHint( '&Save', '', '', True ).Title );
  Assert.AreEqual( 'Save All', BuildActionHint( 'Save &All', '', '', True ).Title );
  Assert.AreEqual( 'Save & Close', BuildActionHint( 'Save && Close', '', '', True ).Title );
  Assert.AreEqual( '&File', BuildActionHint( '&&&File', '', '', True ).Title, 'A doubled mark, then a single one' );
  Assert.AreEqual( 'Run', BuildActionHint( 'Run&', '', '', True ).Title, 'A single mark at the end' );

end;

procedure TTestActionHintText.StripEllipsis_TrailingOnly;
begin

  Assert.AreEqual( 'Open', StripEllipsis( 'Open...' ) );
  Assert.AreEqual( 'Open', StripEllipsis( 'Open ' + #$2026 ), 'The single ellipsis character, and the space' );
  Assert.AreEqual( 'Run', StripEllipsis( '  Run  ' ) );
  Assert.AreEqual( 'System.Classes', StripEllipsis( 'System.Classes' ), 'Full stops inside stay' );
  Assert.AreEqual( 'Wait..', StripEllipsis( 'Wait..' ), 'Two full stops are not an ellipsis' );
  Assert.AreEqual( '', StripEllipsis( '...' ) );

end;

procedure TTestActionHintText.Build_TitleShortCutDescription;
begin

  var rText         := BuildActionHint( '&Save All...', 'Save all|Saves every changed file.', ' Shift+Ctrl+S ', True );
  Assert.AreEqual( 'Save All', rText.Title );
  Assert.AreEqual( 'Shift+Ctrl+S', rText.ShortCut );
  Assert.AreEqual( 'Saves every changed file.', rText.Description );
  Assert.IsFalse( rText.Disabled );

end;

procedure TTestActionHintText.Build_RepeatedDescriptionDropped;
begin

  var rText         := BuildActionHint( '&Compile', 'COMPILE.', '', False );
  Assert.AreEqual( 'Compile', rText.Title );
  Assert.AreEqual( '', rText.Description, 'A single hint that only repeats the title' );
  Assert.IsTrue( rText.Disabled );
  rText             := BuildActionHint( 'Build', 'Build|Build.', '', True );
  Assert.AreEqual( '', rText.Description, 'A long part that only repeats the title' );
  rText             := BuildActionHint( 'Build', 'Build|Builds the project.', '', True );
  Assert.AreEqual( 'Builds the project.', rText.Description, 'A long part that says more is kept' );

end;

procedure TTestActionHintText.Build_NoCaption_TitleFromShortHint;
begin

  var rText         := BuildActionHint( '', 'Run|Runs the project', '', True );
  Assert.AreEqual( 'Run', rText.Title );
  Assert.AreEqual( 'Runs the project', rText.Description );
  rText             := BuildActionHint( '', '', '', True );
  Assert.AreEqual( '', rText.Title, 'Neither caption nor hint' );

end;

procedure TTestActionHintText.Plain_PartsOnLinesOfTheirOwn;
begin

  var rText         := Default( TActionHintText );
  rText.Title       := 'Save All';
  Assert.AreEqual( 'Save All', PlainActionHint( rText ), 'The title alone' );
  rText.ShortCut    := 'Shift+Ctrl+S';
  rText.Description := 'Saves every changed file.';
  rText.Disabled    := True;
  Assert.AreEqual( 'Save All (Shift+Ctrl+S)' + sLineBreak + 'Saves every changed file.' + sLineBreak + cDisabledNote,
    PlainActionHint( rText ) );
  rText.Description := '';
  Assert.AreEqual( 'Save All (Shift+Ctrl+S)' + sLineBreak + cDisabledNote, PlainActionHint( rText ),
    'No line for an empty description' );

end;

procedure TTestActionHintText.IsMultiCasterHandler_OnlyTheVclOne;
begin

  var oOther        := TOtherHandler.Create;
  try
    var eOther      : TShowHintEvent := oOther.ShowHint;
    Assert.IsFalse( IsMultiCasterHandler( TMethod( eOther ) ), 'Another object''s method' );
  finally
    oOther.Free;
  end;
  var eNone         : TShowHintEvent := nil;
  Assert.IsFalse( IsMultiCasterHandler( TMethod( eNone ) ), 'No handler' );
  // Vcl.AppEvnts puts the multicaster on Application.OnShowHint as it is initialised
  var oEvents       := TApplicationEvents.Create( nil );
  try
    var eShared     := Application.OnShowHint;
    Assert.IsTrue( IsMultiCasterHandler( TMethod( eShared ) ), 'The handler TApplicationEvents shares the event by' );
    // Another class of the same unit is not the multicaster: the class is checked, not only the unit
    var rOtherInUnit := TMethod( eShared );
    rOtherInUnit.Data := oEvents;
    Assert.IsFalse( IsMultiCasterHandler( rOtherInUnit ), 'A method of TApplicationEvents, not of TMultiCaster' );
  finally
    oEvents.Free;
  end;

end;

{ TTestActionHintViews }

procedure TTestActionHintViews.HintAction_OnlyAnUnclaimedActionHint;
begin

  var oAction       := TAction.Create( nil );
  var oBound        := TButton.Create( nil );
  var oUnbound      := TButton.Create( nil );
  try
    oAction.Caption := 'Run';
    oBound.Action   := oAction;
    var rInfo       := FreshHintInfo( oBound );
    Assert.AreSame( oAction, HintAction( rInfo ), 'A control bound to an action' );
    Assert.IsNull( HintAction( FreshHintInfo( oUnbound ) ), 'A control with no action' );
    Assert.IsNull( HintAction( FreshHintInfo( nil ) ), 'No control' );
    var iData       := 1;
    rInfo.HintData  := @iData;
    Assert.IsNull( HintAction( rInfo ), 'Data already set by someone else' );
    rInfo           := FreshHintInfo( oBound );
    rInfo.HintWindowClass := TActionHintWindow;
    Assert.IsNull( HintAction( rInfo ), 'A window class other than the application''s' );
    oAction.Hint    := 'Run|Runs the project';
    Assert.AreSame( oAction, HintAction( FreshHintInfo( oBound ) ), 'The action''s hint, copied to the control' );
    oBound.Hint     := 'The control''s own hint';
    Assert.IsNull( HintAction( FreshHintInfo( oBound ) ), 'A hint set on the control in place of the action''s' );
  finally
    oUnbound.Free;
    oBound.Free;
    oAction.Free;
  end;

end;

procedure TTestActionHintViews.Apply_SetsDataWindowAndPlainString;
begin

  var oAction       := TAction.Create( nil );
  try
    oAction.Caption := '&Save All...';
    oAction.Hint    := 'Save all|Saves every changed file.';
    oAction.ShortCut := TextToShortCut( 'Shift+Ctrl+S' );
    oAction.Enabled := False;
    var rStore      := Default( TActionHintText );
    var sHint       := 'Save all';
    var rInfo       := FreshHintInfo( nil );
    Assert.IsTrue( ApplyActionHint( oAction, rStore, sHint, rInfo ) );
    Assert.AreEqual( 'Save All', rStore.Title );
    Assert.AreEqual( ShortCutToText( oAction.ShortCut ), rStore.ShortCut );
    Assert.AreEqual( 'Saves every changed file.', rStore.Description );
    Assert.IsTrue( rStore.Disabled );
    Assert.AreEqual( PlainActionHint( rStore ), sHint );
    Assert.AreEqual( sHint, rInfo.HintStr );
    Assert.IsTrue( rInfo.HintData = @rStore, 'The data points at the store' );
    Assert.IsTrue( rInfo.HintWindowClass = TActionHintWindow );

    // Neither caption nor hint: nothing changes
    oAction.Caption := '';
    oAction.Hint    := '';
    var rEmptyStore := Default( TActionHintText );
    sHint           := 'unchanged';
    rInfo           := FreshHintInfo( nil );
    Assert.IsFalse( ApplyActionHint( oAction, rEmptyStore, sHint, rInfo ) );
    Assert.AreEqual( 'unchanged', sHint );
    Assert.IsNull( rInfo.HintData );
    Assert.IsTrue( rInfo.HintWindowClass = Vcl.Forms.HintWindowClass );
  finally
    oAction.Free;
  end;
  Assert.WillRaise(
    procedure
    begin
      var rStore    := Default( TActionHintText );
      var sHint     := '';
      var rInfo     := FreshHintInfo( nil );
      ApplyActionHint( nil, rStore, sHint, rInfo );
    end, EArgumentNilException );

end;

procedure TTestActionHintViews.Window_TrustsOnlyItsOwnMatchingData;
begin

  var oAction       := TAction.Create( nil );
  var oWindow       := TActionHintWindow.Create( nil );
  try
    oAction.Caption := 'Save All';
    oAction.Hint    := 'Save all|Saves every changed file.';
    oAction.ShortCut := TextToShortCut( 'Shift+Ctrl+S' );
    var rStore      := Default( TActionHintText );
    var sHint       := '';
    var rInfo       := FreshHintInfo( nil );
    Assert.IsTrue( ApplyActionHint( oAction, rStore, sHint, rInfo ) );
    var rWith       := oWindow.CalcHintRect( 2000, sHint, rInfo.HintData );
    Assert.AreEqual( 'Save All', oWindow.Text.Title );
    Assert.AreEqual( 'Saves every changed file.', oWindow.Text.Description );

    // Another handler changed the string after ours: the data is not this hint's
    var rStale      := oWindow.CalcHintRect( 2000, 'Something else', rInfo.HintData );
    Assert.AreEqual( 'Something else', oWindow.Text.Title );
    Assert.AreEqual( '', oWindow.Text.Description );
    Assert.AreEqual( '', oWindow.Text.ShortCut );
    oWindow.CalcHintRect( 2000, 'No data', nil );
    Assert.AreEqual( 'No data', oWindow.Text.Title );

    // Data that is not the store the change filled is never read, even when its text would match
    var rForeign    := rStore;
    oWindow.CalcHintRect( 2000, sHint, @rForeign );
    Assert.AreEqual( sHint, oWindow.Text.Title, 'Another handler''s data shows as the plain string' );
    Assert.AreEqual( '', oWindow.Text.Description );

    oAction.Hint    := 'Save all';
    Assert.IsTrue( ApplyActionHint( oAction, rStore, sHint, rInfo ) );
    var rWithout    := oWindow.CalcHintRect( 2000, sHint, rInfo.HintData );
    Assert.AreEqual( '', oWindow.Text.Description );
    Assert.IsTrue( rWith.Height > rWithout.Height, 'A description makes the hint taller' );
    Assert.IsTrue( rStale.Width > 0 );
  finally
    oWindow.Free;
    oAction.Free;
  end;

end;

/// <summary>Counts the application's components of the given class.</summary>
/// <param name="AClass">The class to count.</param>
/// <returns>How many of the application's components are of exactly that class.</returns>
function CountOwnedBy( const AClass: TClass ): Integer;
begin

  Result            := 0;
  for var iIndex := 0 to Application.ComponentCount - 1 do
    if Application.Components[ iIndex ].ClassType = AClass then
      Inc( Result );

end;

procedure TTestActionHintViews.Release_FreesOurHintWindow;
begin

  var bWasShowing   := Application.ShowHint;
  var cWasClass     := Vcl.Forms.HintWindowClass;
  try
    // Make the application hold one of our windows, as it does after an action hint was shown
    Application.ShowHint := False;
    Vcl.Forms.HintWindowClass := TActionHintWindow;
    Application.ShowHint := True;
    Vcl.Forms.HintWindowClass := cWasClass;
    Assert.AreEqual( 1, CountOwnedBy( TActionHintWindow ), 'The application holds one of our windows' );

    ReleaseActionHintWindow;
    Assert.AreEqual( 0, CountOwnedBy( TActionHintWindow ), 'Ours is freed' );
    Assert.IsTrue( Application.ShowHint, 'Hints stay on' );
    Assert.IsTrue( CountOwnedBy( cWasClass ) >= 1, 'A window of the standard class takes its place' );
  finally
    Vcl.Forms.HintWindowClass := cWasClass;
    Application.ShowHint := bWasShowing;
  end;

end;

initialization
  TDUnitX.RegisterTestFixture( TTestActionHintText );
  TDUnitX.RegisterTestFixture( TTestActionHintViews );

end.
