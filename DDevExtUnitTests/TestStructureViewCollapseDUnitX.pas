{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestStructureViewCollapseDUnitX;

/// <summary>
/// Tests for <c>StructureViewCollapseCore</c>, the rules of Structure View collapse: the two retries after an
/// auto-collapse ( XE Plus Pack's Auto Timer 1 and 2 ), the source-editor guard, the designer-context reset and the
/// shortcut's text.
/// </summary>

interface

uses
  DUnitX.TestFramework,
  StructureViewCollapseCore;

type
  /// <summary>
  /// The decisions Structure View collapse makes outside the IDE.  The feature itself ( its key binding, notifier and
  /// timers ) needs <c>ToolsAPI</c> and is live-tested.
  /// </summary>
  [ TestFixture ]
  TTestStructureViewCollapse = class
  public
    /// <summary>Proves the retries run first, then second, then stop: after Start the first is due, one Advance
    /// brings the second ( and asks for its timer ), the next ends them.  Exactly two retries is XE Plus Pack's
    /// behaviour, which Plus Pack's single 250 ms delay had lost.</summary>
    [ Test ]
    procedure Retry_StartThenAdvance_FirstSecondThenIdle;
    /// <summary>Proves the waits are XE Plus Pack's Auto Timer 1 and 2 defaults, 1000 ms then 500 ms.</summary>
    [ Test ]
    procedure RetryInterval_IsXeppAutoTimers;
    /// <summary>Proves asking the wait of no retry raises rather than returning a made-up 0, which would arm a timer
    /// that fires at once.</summary>
    [ Test ]
    procedure RetryInterval_Idle_Raises;
    /// <summary>Proves a tick that arrives with no retry due ( its timer stopped too late ) asks for no further
    /// retry and stays idle, so a stale tick cannot restart the sequence.</summary>
    [ Test ]
    procedure Retry_StaleTick_StaysIdle;
    /// <summary>Proves an editor switch during the retries starts them again from the first, so the last switch
    /// always gets both retries.</summary>
    [ Test ]
    procedure Retry_StartDuringSecond_RestartsFromFirst;
    /// <summary>Proves Stop drops the retry due, so a switch to the designer or the shortcut ends the sequence.
    /// </summary>
    [ Test ]
    procedure Retry_Stop_DropsRetryDue;
    /// <summary>Proves auto-collapse runs only with the feature on, its auto-collapse on and the source editor
    /// current: all eight combinations, so a designer switch never collapses ( the source-editor guard Plus Pack
    /// lacked ).</summary>
    [ Test ]
    procedure AutoCollapseWanted_OnlyActiveAutoAndSource;
    /// <summary>Proves the structure context is reset only while it is the designer's ( case ignored ), never for the
    /// source's or an empty type.</summary>
    [ Test ]
    procedure ContextNeedsReset_DesignerOnly;
    /// <summary>Proves no shortcut reads as "(none)" and a set one as its menu text, which the Structure View page
    /// shows.</summary>
    [ Test ]
    procedure ShortCutText_NoneAndSet;
    /// <summary>Proves a key with Ctrl or Alt and a function key are bound, and that nothing is bound while the feature
    /// is off, for no shortcut, or for a plain letter or one with only Shift, which a hand-edited settings file can hold
    /// and which would collapse the tree at every such letter typed.</summary>
    [ Test ]
    procedure BindableShortCut_OnlyUsableWhileOn;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.UITypes, Vcl.Menus;

{ TTestStructureViewCollapse }

procedure TTestStructureViewCollapse.Retry_StartThenAdvance_FirstSecondThenIdle;
var
  Retry             : TCollapseRetry;
begin
  Retry             := Default( TCollapseRetry );
  Assert.AreEqual( crsIdle, Retry.Stage, 'idle before Start' );
  Retry.Start;
  Assert.AreEqual( crsFirst, Retry.Stage, 'first due after Start' );
  Assert.IsTrue( Retry.Advance, 'the first asks for the second' );
  Assert.AreEqual( crsSecond, Retry.Stage, 'second due after the first' );
  Assert.IsFalse( Retry.Advance, 'the second asks for no more' );
  Assert.AreEqual( crsIdle, Retry.Stage, 'idle after the second' );
end;

procedure TTestStructureViewCollapse.RetryInterval_IsXeppAutoTimers;
begin
  Assert.AreEqual( Cardinal( 1000 ), RetryInterval( crsFirst ), 'Auto Timer 1' );
  Assert.AreEqual( Cardinal( 500 ), RetryInterval( crsSecond ), 'Auto Timer 2' );
end;

procedure TTestStructureViewCollapse.RetryInterval_Idle_Raises;
begin
  Assert.WillRaise(
    procedure
    begin
      RetryInterval( crsIdle );
    end, EArgumentException );
end;

procedure TTestStructureViewCollapse.Retry_StaleTick_StaysIdle;
var
  Retry             : TCollapseRetry;
begin
  Retry             := Default( TCollapseRetry );
  Assert.IsFalse( Retry.Advance, 'no retry asked for' );
  Assert.AreEqual( crsIdle, Retry.Stage, 'still idle' );
end;

procedure TTestStructureViewCollapse.Retry_StartDuringSecond_RestartsFromFirst;
var
  Retry             : TCollapseRetry;
begin
  Retry             := Default( TCollapseRetry );
  Retry.Start;
  Retry.Advance;
  Assert.AreEqual( crsSecond, Retry.Stage, 'precondition: second due' );
  Retry.Start;
  Assert.AreEqual( crsFirst, Retry.Stage, 'first due again' );
  Assert.IsTrue( Retry.Advance, 'and the second follows it again' );
end;

procedure TTestStructureViewCollapse.Retry_Stop_DropsRetryDue;
var
  Retry             : TCollapseRetry;
begin
  Retry             := Default( TCollapseRetry );
  Retry.Start;
  Retry.Stop;
  Assert.AreEqual( crsIdle, Retry.Stage, 'idle after Stop' );
  Assert.IsFalse( Retry.Advance, 'a late tick asks for nothing' );
end;

procedure TTestStructureViewCollapse.AutoCollapseWanted_OnlyActiveAutoAndSource;
begin
  for var Active := False to True do
    for var Auto := False to True do
      for var Source := False to True do
        Assert.AreEqual( Active and Auto and Source, AutoCollapseWanted( Active, Auto, Source ),
          Format( 'Active=%s Auto=%s Source=%s', [ BoolToStr( Active, True ), BoolToStr( Auto, True ),
            BoolToStr( Source, True ) ] ) );
end;

procedure TTestStructureViewCollapse.ContextNeedsReset_DesignerOnly;
begin
  Assert.IsTrue( StructureContextNeedsReset( 'Designer.StructureType' ), 'the designer''s' );
  Assert.IsTrue( StructureContextNeedsReset( 'designer.structuretype' ), 'case ignored' );
  Assert.IsFalse( StructureContextNeedsReset( 'SourceCode.StructureType' ), 'the source''s' );
  Assert.IsFalse( StructureContextNeedsReset( '' ), 'none' );
end;

procedure TTestStructureViewCollapse.ShortCutText_NoneAndSet;
begin
  Assert.AreEqual( '(none)', CollapseShortCutText( scNone ), False, 'no shortcut' );
  Assert.AreEqual( 'Ctrl+Alt+Shift+S', CollapseShortCutText( ShortCut( Ord( 'S' ), [ ssCtrl, ssAlt, ssShift ] ) ),
    False, 'XE Plus Pack''s old key, as the menus write it' );
end;

procedure TTestStructureViewCollapse.BindableShortCut_OnlyUsableWhileOn;
begin
  var iChord        := ShortCut( Ord( 'S' ), [ ssCtrl, ssAlt ] );
  Assert.AreEqual( iChord, BindableCollapseShortCut( True, iChord ), 'Ctrl+Alt+S' );
  Assert.AreEqual( TShortCut( vkF7 ), BindableCollapseShortCut( True, vkF7 ), 'F7' );
  Assert.AreEqual( TShortCut( scNone ), BindableCollapseShortCut( True, scNone ), 'none set' );
  Assert.AreEqual( TShortCut( scNone ), BindableCollapseShortCut( False, iChord ), 'the feature is off' );
  Assert.AreEqual( TShortCut( scNone ), BindableCollapseShortCut( True, Ord( 'S' ) ), 'a plain S' );
  Assert.AreEqual( TShortCut( scNone ), BindableCollapseShortCut( True, ShortCut( Ord( 'S' ), [ ssShift ] ) ), 'Shift+S' );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestStructureViewCollapse );

end.
