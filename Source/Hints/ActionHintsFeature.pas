{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Hints ( HelpTipsIDE ), by Jeremy North ( JED   *}
{* Software ).  Written anew here in 4.14.6 from the draft in Plus Pack       *}
{* ( PP.ActionHints ), a later project; no code of XE Plus Pack's is used.    *}
{*                                                                            *}
{******************************************************************************}

unit ActionHintsFeature;

/// <summary>Action Hints: the hint of every IDE control bound to an action ( toolbar buttons above all ) shows the
/// action's own text in a hint window of its own: the command's name in bold with its shortcut at the right, the
/// action's longer description below, and a note when the command is unavailable.  Nothing is read from or written to
/// disk beyond the feature's one setting.</summary>
/// <remarks>The feature joins the application's hint event through a <c>TApplicationEvents</c>, and only when the
/// event still reaches the handlers of <c>TApplicationEvents</c> ( <see cref="ActionHintsCore.IsMultiCasterHandler"/>
/// ): code that assigned <c>Application.OnShowHint</c> directly has cut them off, and a handler added then would never
/// be called, so the feature says so in the Messages view instead.  Switched off or freed, it lets go of the event and
/// makes the application free its hint window ( <see cref="ActionHintsViews.ReleaseActionHintWindow"/> ), which may
/// be one of ours.</remarks>

interface

uses
  Vcl.Controls, Vcl.AppEvnts, TreePages, PluginConfig, ActionHintsCore;

type
  /// <summary>The Action Hints feature: its one setting and the hint event handler it adds.</summary>
  TActionHintsConfig = class( TPluginConfig )
  private
    /// <summary>Stored: the feature is on.</summary>
    FActive: Boolean;
    /// <summary>Joins the application's hint event; nil while the feature is off or could not join.</summary>
    FEvents: TApplicationEvents;
    /// <summary>The text of the hint on screen, which its <c>HintData</c> points at.</summary>
    FStore: TActionHintText;
    /// <summary>The note that the event could not be joined has been written; it is written once per start.</summary>
    FRefusalNoted: Boolean;
    /// <summary>Joins the hint event, unless joined already or the event is not shared.</summary>
    procedure Hook;
    /// <summary>Lets go of the hint event and of the application's hint window, unless not joined.</summary>
    procedure Unhook;
    /// <summary>The hint event: a hint for a control bound to an action becomes an action hint.</summary>
    /// <param name="HintStr">The hint string.</param>
    /// <param name="CanShow">Whether the hint is to be shown.</param>
    /// <param name="HintInfo">The hint information.</param>
    procedure ShowHint( var HintStr: string; var CanShow: Boolean; var HintInfo: THintInfo );
  protected
    /// <summary>Sets the defaults: on.</summary>
    procedure Init; override;
    /// <summary>Returns the options page used to edit this feature's settings.</summary>
    /// <returns>The Action Hints options page.</returns>
    function GetOptionPages: TTreePage; override;
  public
    /// <summary>Creates the configuration, loads its setting and joins the hint event when <see cref="Active"/>.
    /// </summary>
    constructor Create;
    /// <summary>Lets go of the hint event and the hint window, then frees the configuration.</summary>
    destructor Destroy; override;
    /// <summary>Joins the hint event, or lets go of it, to match <see cref="Active"/>.</summary>
    procedure ApplySettings;
    /// <summary>True while the feature is joined to the hint event and the event still reaches it ( for the options
    /// page's note ).</summary>
    /// <returns>Whether the hint event handler is in place and called: False also when code assigned
    /// <c>Application.OnShowHint</c> directly after the feature joined.</returns>
    function Joined: Boolean;
  published
    /// <summary>True while hints of controls bound to an action show the action's own text.</summary>
    property Active: Boolean read FActive write FActive;
  end;

/// <summary>Starts or stops Action Hints by creating or freeing its configuration ( a late loader: the IDE's forms
/// and their hint event are up ).</summary>
/// <param name="Unload">False to start the feature, True to stop it ( at wizard shutdown ).</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  System.SysUtils, Vcl.Forms, Main, ToolsAPIHelpers, ActionHintsViews, FrmeOptionPageActionHints;

const
  /// <summary>The page's caption, and the start of each note in Messages.</summary>
  cCaption          = 'Action Hints';

var
  /// <summary>The feature, while it is started.</summary>
  ActionHintsConfig : TActionHintsConfig;

procedure InitPlugin( Unload: Boolean );
begin

  if not Unload then
    ActionHintsConfig := TActionHintsConfig.Create
  else
    FreeAndNil( ActionHintsConfig );

end;

{ TActionHintsConfig }

constructor TActionHintsConfig.Create;
begin

  inherited Create( AppDataDirectory + '\ActionHints.xml', 'ActionHints' );
  ApplySettings;

end;

destructor TActionHintsConfig.Destroy;
begin

  try
    Unhook;
  finally
    inherited Destroy;
  end;

end;

procedure TActionHintsConfig.Init;
begin

  inherited Init;
  FActive           := True;

end;

function TActionHintsConfig.GetOptionPages: TTreePage;
begin

  Result            := TTreePage.Create( cCaption, TFrameOptionPageActionHints, Self );

end;

procedure TActionHintsConfig.ApplySettings;
begin

  if FActive then
    Hook
  else
    Unhook;

end;

function TActionHintsConfig.Joined: Boolean;
begin

  Result            := ( FEvents <> nil ) and IsMultiCasterHandler( TMethod( Application.OnShowHint ) );

end;

procedure TActionHintsConfig.Hook;
begin

  if FEvents <> nil then
    Exit;
  // A TApplicationEvents handler is called only while the multicaster still holds the event: if something assigned
  // the event directly since, ours would never run
  var eHandler      := Application.OnShowHint;
  if not IsMultiCasterHandler( TMethod( eHandler ) ) then
  begin
    if not FRefusalNoted then
      NoteInMessages( cCaption + ': the IDE''s hint event no longer reaches TApplicationEvents handlers here, so '
        + 'action hints are off.' );
    FRefusalNoted   := True;
    Exit;
  end;
  FEvents           := TApplicationEvents.Create( nil );
  FEvents.OnShowHint := ShowHint;

end;

procedure TActionHintsConfig.Unhook;
begin

  if FEvents = nil then
    Exit;
  try
    FreeAndNil( FEvents );
  finally
    ReleaseActionHintWindow;
  end;

end;

procedure TActionHintsConfig.ShowHint( var HintStr: string; var CanShow: Boolean; var HintInfo: Vcl.Controls.THintInfo );
begin

  if not CanShow then
    Exit;
  var oAction       := HintAction( HintInfo );
  if oAction <> nil then
    ApplyActionHint( oAction, FStore, HintStr, HintInfo );

end;

end.
