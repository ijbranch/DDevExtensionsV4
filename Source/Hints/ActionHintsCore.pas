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

unit ActionHintsCore;

/// <summary>The rules of Action Hints, free of the IDE so the test suite can link them: the text a hint shows,
/// built from the action's own caption, shortcut and hint, and the check that the application's hint event still
/// reaches the handlers of <c>TApplicationEvents</c>.</summary>

interface

uses
  System.SysUtils;

type
  /// <summary>What an action hint shows: a bold title with the shortcut beside it, the action's longer description
  /// below, and a note when the command is unavailable.</summary>
  TActionHintText = record
    /// <summary>The command's name: its caption without accelerator marks or a trailing ellipsis.</summary>
    Title: string;
    /// <summary>The shortcut as the VCL writes it ( <c>Ctrl+S</c> ), or empty.</summary>
    ShortCut: string;
    /// <summary>The longer description, or empty when the action has none beyond its title.</summary>
    Description: string;
    /// <summary>The command is unavailable at the moment ( its action is disabled ).</summary>
    Disabled: Boolean;
  end;

  /// <summary>Points at the <see cref="TActionHintText"/> a hint passes as its <c>HintData</c>.</summary>
  PActionHintText = ^TActionHintText;

const
  /// <summary>The line a hint adds when its command is unavailable.</summary>
  cDisabledNote     = 'Not available at the moment';

/// <summary>Drops a trailing ellipsis ( three full stops or the single character ) and the space around the text.
/// </summary>
/// <param name="AValue">A caption.</param>
/// <returns>The caption without it.</returns>
function StripEllipsis( const AValue: string ): string;

/// <summary>Builds a hint's text from an action's own properties.</summary>
/// <param name="ACaption">The action's caption, accelerator marks included ( <c>&amp;Save All...</c> ).</param>
/// <param name="AHint">The action's hint, in the VCL's <c>short|long</c> form or a single text.</param>
/// <param name="AShortCutText">The action's shortcut as text, or empty.</param>
/// <param name="AEnabled">Whether the action is enabled.</param>
/// <returns>The title is the caption without accelerator marks ( <c>Vcl.Menus.StripHotkey</c>: a doubled mark
/// reads as one ) or a trailing ellipsis; with no caption it is the hint's short part.  The description is the hint's long part, or empty when that only
/// repeats the title ( ignoring
/// case and a trailing full stop ).  <c>Disabled</c> is <c>not AEnabled</c>.</returns>
function BuildActionHint( const ACaption, AHint, AShortCutText: string; const AEnabled: Boolean ): TActionHintText;

/// <summary>The hint as plain text: what a plain hint window shows if another handler takes the hint back, and the
/// check that the data a hint window receives belongs to the hint it is asked to show.</summary>
/// <param name="AText">The hint's text.</param>
/// <returns>The title, the shortcut in brackets after it, and each further part ( description, disabled note ) on a
/// line of its own.</returns>
function PlainActionHint( const AText: TActionHintText ): string;

/// <summary>Whether an application event handler is the VCL's event multicaster, through which every
/// <c>TApplicationEvents</c> receives the application's events.</summary>
/// <param name="AHandler">The handler, as a <c>TMethod</c>.</param>
/// <returns>True when it is a method of <c>Vcl.AppEvnts.TMultiCaster</c>.  The multicaster takes the
/// <c>Application</c> events when <c>Vcl.AppEvnts</c> is initialised; code that assigns one of them directly
/// afterwards cuts every <c>TApplicationEvents</c> off from it.  So this answers whether a handler added through
/// <c>TApplicationEvents</c> is called at all.  The handler's code must lie in the module that holds
/// <c>TApplicationEvents</c> before its <c>Data</c> is read as an object: a class method or a hand-made
/// <c>TMethod</c> carries something else there.</returns>
function IsMultiCasterHandler( const AHandler: TMethod ): Boolean;

implementation

uses
  Vcl.Controls, Vcl.Menus, Vcl.AppEvnts;

function StripEllipsis( const AValue: string ): string;
begin

  Result            := AValue.Trim;
  if Result.EndsWith( '...' ) then
    Result          := Result.Substring( 0, Result.Length - 3 ).TrimRight
  else if Result.EndsWith( #$2026 ) then
    Result          := Result.Substring( 0, Result.Length - 1 ).TrimRight;

end;

/// <summary>A text for comparison: trimmed, without a trailing full stop.</summary>
/// <param name="AValue">The text.</param>
/// <returns>The text to compare.</returns>
function Comparable( const AValue: string ): string;
begin

  Result            := AValue.Trim;
  if Result.EndsWith( '.' ) then
    Result          := Result.Substring( 0, Result.Length - 1 ).TrimRight;

end;

function BuildActionHint( const ACaption, AHint, AShortCutText: string; const AEnabled: Boolean ): TActionHintText;
begin

  Result.Title      := StripEllipsis( StripHotkey( ACaption ) );
  if Result.Title = '' then
    Result.Title    := GetShortHint( AHint ).Trim;
  Result.ShortCut   := AShortCutText.Trim;
  Result.Description := GetLongHint( AHint ).Trim;
  if SameText( Comparable( Result.Description ), Comparable( Result.Title ) ) then
    Result.Description := '';
  Result.Disabled   := not AEnabled;

end;

function PlainActionHint( const AText: TActionHintText ): string;
begin

  Result            := AText.Title;
  if AText.ShortCut <> '' then
    Result          := Result + ' (' + AText.ShortCut + ')';
  if AText.Description <> '' then
    Result          := Result + sLineBreak + AText.Description;
  if AText.Disabled then
    Result          := Result + sLineBreak + cDisabledNote;

end;

function IsMultiCasterHandler( const AHandler: TMethod ): Boolean;
begin

  if ( AHandler.Code = nil ) or ( AHandler.Data = nil ) then
    Exit( False );
  // Only code of the VCL package itself is trusted to pass an instance as Data: a class method passes its class
  if FindHInstance( AHandler.Code ) <> FindClassHInstance( TApplicationEvents ) then
    Exit( False );
  var oOwner        := TObject( AHandler.Data );
  Result            := ( oOwner.ClassName = 'TMultiCaster' ) and ( oOwner.UnitName = 'Vcl.AppEvnts' );

end;

end.
