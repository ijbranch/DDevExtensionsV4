{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit GuideForms;

/// <summary>
/// The ancestors of every window and options page of ours: F1 opens the user guide at the page that describes it.
/// </summary>
/// <remarks>Windows sends <c>WM_HELP</c> to the control with the focus, and each control passes it to its parent, so it
/// arrives here from any control in the window.  It is not passed on: the IDE would open its own help.</remarks>

interface

uses
  Winapi.Messages, Vcl.Forms, UserGuide;

type
  /// <summary>A form with its page in the user guide ( <see cref="UserGuideTopics.cGuideTopics"/> ).</summary>
  TGuideForm = class( TForm )
  private
    /// <summary>F1: opens the user guide at this form's page.</summary>
    /// <param name="Message">The help message; answered here.</param>
    procedure WMHelp( var Message: TWMHelp ); message WM_HELP;
  end;

  /// <summary>A frame with its page in the user guide: an options page, or the content of a dockable window.</summary>
  TGuideFrame = class( TFrame )
  private
    /// <summary>F1: opens the user guide at this frame's page.</summary>
    /// <param name="Message">The help message; answered here.</param>
    procedure WMHelp( var Message: TWMHelp ); message WM_HELP;
  end;

var
  /// <summary>Opens the guide at a page.  A variable so that a test can see which page F1 asks for.</summary>
  OpenGuidePage: procedure( const ATopic: string ) = ShowUserGuide;

implementation

uses
  UserGuideTopics;

{ TGuideForm }

procedure TGuideForm.WMHelp( var Message: TWMHelp );
begin
  Message.Result    := 1;
  OpenGuidePage( GuideTopicOf( ClassName ) );
end;

{ TGuideFrame }

procedure TGuideFrame.WMHelp( var Message: TWMHelp );
begin
  Message.Result    := 1;
  OpenGuidePage( GuideTopicOf( ClassName ) );
end;

end.
