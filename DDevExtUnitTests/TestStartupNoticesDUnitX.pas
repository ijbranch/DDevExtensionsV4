{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for <c>StartupNotices</c>: what DDevExtensions says while the IDE loads waits until the IDE is up.
/// </summary>
unit TestStartupNoticesDUnitX;

interface

uses
  System.SysUtils, DUnitX.TestFramework, StartupNotices;

type
  /// <summary>A notice is never shown before the IDE's main form is up, and never after the wizard has gone.</summary>
  [ TestFixture ]
  TTestStartupNotices = class
  private
    /// <summary>The notices under test.</summary>
    FNotices: TStartupNotices;
    /// <summary>What has been shown, each followed by its kind and <c>|</c>.</summary>
    FShown: string;
  public
    /// <summary>Makes notices that are shown into FShown.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Frees the notices.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves notices are kept until Release, then shown oldest first, once each.  A box opened while the IDE
    /// loads stays behind the splash screen and the IDE looks hung.</summary>
    [ Test ]
    procedure KeptUntilRelease_ThenShownInOrderOnce;
    /// <summary>Proves a notice added after Release is shown at once.</summary>
    [ Test ]
    procedure AfterRelease_ShownAtOnce;
    /// <summary>Proves Drop forgets what is kept, so nothing is shown for a wizard that went before the IDE was up.
    /// </summary>
    [ Test ]
    procedure Dropped_NeverShown;
    /// <summary>Proves a notice added after Drop is never shown, whether or not the IDE had come up before: the wizard is
    /// going, and a box would hold up the IDE's close.</summary>
    /// <param name="AReleased">True when the IDE's main form had come up.</param>
    [ Test ]
    [ NamedTestCase( 'IdeWasUp', 'True' ) ]
    [ NamedTestCase( 'IdeNeverUp', 'False' ) ]
    procedure AddedAfterDrop_NeverShown( AReleased: Boolean );
    /// <summary>Proves dropping while a notice is being shown ( the IDE closes with the box up ) stops the ones after
    /// it.</summary>
    [ Test ]
    procedure DroppedWhileShowing_RestNotShown;
    /// <summary>Proves a missing way to show a notice is refused when it is made, not at the first notice.</summary>
    [ Test ]
    procedure NoShow_Raises;
    /// <summary>Proves the diagnostic report gets every notice, in order: those shown, one added later and one that was
    /// never shown because the wizard was going.</summary>
    [ Test ]
    procedure Given_HoldsEveryNotice;
  end;

implementation

procedure TTestStartupNotices.Setup;
begin
  FShown            := '';
  FNotices          := TStartupNotices.Create(
    procedure( const AText: string; AKind: TNoticeKind )
    begin
      FShown        := FShown + AText + ':' + IntToStr( Ord( AKind ) ) + '|';
      if AText = 'drop' then
        FNotices.Drop;
    end );
end;

procedure TTestStartupNotices.TearDown;
begin
  FreeAndNil( FNotices );
  FShown            := '';
end;

procedure TTestStartupNotices.KeptUntilRelease_ThenShownInOrderOnce;
begin
  FNotices.Add( 'one', nkWarning );
  FNotices.Add( 'two', nkError );
  Assert.AreEqual( '', FShown, 'before Release' );
  FNotices.Release;
  FNotices.Release;
  Assert.AreEqual( 'one:0|two:1|', FShown );
end;

procedure TTestStartupNotices.AfterRelease_ShownAtOnce;
begin
  FNotices.Release;
  FNotices.Add( 'late', nkError );
  Assert.AreEqual( 'late:1|', FShown );
end;

procedure TTestStartupNotices.Dropped_NeverShown;
begin
  FNotices.Add( 'one', nkWarning );
  FNotices.Drop;
  FNotices.Release;
  Assert.AreEqual( '', FShown );
end;

procedure TTestStartupNotices.AddedAfterDrop_NeverShown( AReleased: Boolean );
begin
  if AReleased then
    FNotices.Release;
  FNotices.Drop;
  FNotices.Add( 'late', nkError );
  FNotices.Release;
  Assert.AreEqual( '', FShown );
end;

procedure TTestStartupNotices.DroppedWhileShowing_RestNotShown;
begin
  FNotices.Add( 'drop', nkWarning );
  FNotices.Add( 'two', nkWarning );
  FNotices.Release;
  Assert.AreEqual( 'drop:0|', FShown );
end;

procedure TTestStartupNotices.NoShow_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      TStartupNotices.Create( nil ).Free;
    end, EArgumentNilException );
end;

procedure TTestStartupNotices.Given_HoldsEveryNotice;
begin
  FNotices.Add( 'one', nkWarning );
  FNotices.Release;
  FNotices.Add( 'two', nkError );
  FNotices.Drop;
  FNotices.Add( 'three', nkError );
  Assert.AreEqual( 'one,two,three', string.Join( ',', FNotices.Given ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestStartupNotices );

end.
