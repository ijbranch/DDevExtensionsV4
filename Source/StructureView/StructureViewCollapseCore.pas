{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{* Idea credit: XE Plus Pack's Structure View add-in, by Jeremy North         *}
{* ( JED Software ): its two auto-collapse timers, its designer-context reset *}
{* and its source-editor guard.  Written anew for Plus Pack                   *}
{* ( PP.AddIn.StructureView ), a later project, and moved here in 4.4.3; no   *}
{* code of XE Plus Pack's is used.                                            *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The rules of Structure View collapse, free of <c>ToolsAPI</c> so they are tested outside the IDE: when an editor
/// switch collapses the tree, the two retries after it, when the structure context is reset, and how the collapse
/// shortcut reads.
/// </summary>
unit StructureViewCollapseCore;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes;

const
  /// <summary>The wait before the first retry after an editor switch, in milliseconds.  The value XE Plus Pack's
  /// users know, kept so the feature feels the same.</summary>
  cFirstRetryInterval = 1000;
  /// <summary>The wait from the first retry to the second, in milliseconds; kept for the same reason.</summary>
  cSecondRetryInterval = 500;
  /// <summary>The structure type the Structure View shows for a form designer: <c>StructureViewAPI</c>'s
  /// <c>DesignerStructureType</c>, repeated here because that unit needs <c>ToolsAPI</c>.  The feature unit checks at
  /// compile time that the two agree.</summary>
  cDesignerStructureType = 'Designer.StructureType';
  /// <summary>The text shown for no collapse shortcut.</summary>
  cNoShortCutText = '(none)';

type
  /// <summary>Where the retries after an auto-collapse stand.</summary>
  TCollapseRetryStage = (
    /// <summary>No retry is due.</summary>
    crsIdle,
    /// <summary>The first retry is due, <see cref="cFirstRetryInterval"/> after the editor switch.</summary>
    crsFirst,
    /// <summary>The second retry is due, <see cref="cSecondRetryInterval"/> after the first.</summary>
    crsSecond );

  /// <summary>
  /// The two retries after an auto-collapse: the IDE fills and re-expands the Structure View after an editor switch,
  /// so a collapse made at once can be undone; the tree is collapsed again after 1000 ms and after 500 ms more, as XE
  /// Plus Pack did.  After <see cref="Start"/>, and after each <see cref="Advance"/> that returns True, the feature
  /// arms the timer of the new <see cref="Stage"/>, whose wait is <see cref="RetryInterval"/>.
  /// </summary>
  TCollapseRetry = record
  private
    /// <summary>Backing field for <see cref="Stage"/>.</summary>
    FStage: TCollapseRetryStage;
  public
    /// <summary>Starts the retries again from the first: an editor switch.</summary>
    procedure Start;
    /// <summary>Drops any retry due.</summary>
    procedure Stop;
    /// <summary>Called when the retry due has run: moves to the next one.</summary>
    /// <returns>True when another retry is due ( its wait is <see cref="RetryInterval"/> of the new
    /// <see cref="Stage"/> ); False when none is, after the second, or when none was due ( a tick from a timer stopped
    /// too late ).</returns>
    /// <exception cref="System.SysUtils.EProgrammerNotFound">The stage is none of the three ( memory overwritten ).</exception>
    function Advance: Boolean;
    /// <summary>The retry due.</summary>
    property Stage: TCollapseRetryStage read FStage;
  end;

/// <summary>The wait before a retry.</summary>
/// <param name="AStage">The retry.</param>
/// <returns>Its interval in milliseconds: <see cref="cFirstRetryInterval"/> or <see cref="cSecondRetryInterval"/>.
/// </returns>
/// <exception cref="System.SysUtils.EArgumentException">AStage is <c>crsIdle</c>, which has no wait.</exception>
function RetryInterval( const AStage: TCollapseRetryStage ): Cardinal;

/// <summary>Whether an editor switch collapses the Structure View: only with the feature and its auto-collapse on,
/// and only for the source editor ( the form designer's Structure View shows its components, which stay as they are ).
/// </summary>
/// <param name="AActive">The feature's Active setting.</param>
/// <param name="AAutoCollapse">The feature's AutoCollapse setting.</param>
/// <param name="AIsSourceEditor">True when the module's current editor is its source editor.</param>
/// <returns>True to collapse.</returns>
function AutoCollapseWanted( const AActive, AAutoCollapse, AIsSourceEditor: Boolean ): Boolean;

/// <summary>Whether the structure context must be reset on a switch to the source editor: when the Structure View
/// still shows the form designer's structure, XE Plus Pack cleared the context so the IDE builds the source's.
/// </summary>
/// <param name="AStructureType">The Structure View's structure type ( <c>IOTAStructureView.GetStructureType</c> ).
/// </param>
/// <returns>True when it is the designer's ( case ignored ).</returns>
function StructureContextNeedsReset( const AStructureType: string ): Boolean;

/// <summary>The collapse shortcut as it is bound in the code editor.</summary>
/// <param name="AActive">The feature's Active setting.</param>
/// <param name="AShortCut">The shortcut set; 0 for none.</param>
/// <returns>The shortcut; <c>scNone</c> when the feature is off, none is set, or the one set would run while typing ( a
/// hand-edited settings file:  the Key Bindings page refuses one ).</returns>
function BindableCollapseShortCut( const AActive: Boolean; const AShortCut: TShortCut ): TShortCut;

/// <summary>How a collapse shortcut reads on the options pages.</summary>
/// <param name="AShortCut">The shortcut; 0 for none.</param>
/// <returns><see cref="cNoShortCutText"/> for none, otherwise the menu text ( <c>Ctrl+Alt+Shift+S</c> ).</returns>
function CollapseShortCutText( const AShortCut: TShortCut ): string;

implementation

uses
  System.SysUtils, Vcl.Menus, ActivateProjectCore;

{ TCollapseRetry }

procedure TCollapseRetry.Start;
begin
  FStage            := crsFirst;
end;

procedure TCollapseRetry.Stop;
begin
  FStage            := crsIdle;
end;

function TCollapseRetry.Advance: Boolean;
begin
  case FStage of
    crsIdle:
      Result        := False;
    crsFirst:
      begin
        FStage      := crsSecond;
        Result      := True;
      end;
    crsSecond:
      begin
        FStage      := crsIdle;
        Result      := False;
      end;
  else
    raise EProgrammerNotFound.Create( 'TCollapseRetry.Advance: unknown stage' );
  end;
end;

function RetryInterval( const AStage: TCollapseRetryStage ): Cardinal;
begin
  case AStage of
    crsFirst:
      Result        := cFirstRetryInterval;
    crsSecond:
      Result        := cSecondRetryInterval;
  else
    raise EArgumentException.Create( 'RetryInterval: no wait for this stage' );
  end;
end;

function AutoCollapseWanted( const AActive, AAutoCollapse, AIsSourceEditor: Boolean ): Boolean;
begin
  Result            := AActive and AAutoCollapse and AIsSourceEditor;
end;

function StructureContextNeedsReset( const AStructureType: string ): Boolean;
begin
  Result            := SameText( AStructureType, cDesignerStructureType );
end;

function BindableCollapseShortCut( const AActive: Boolean; const AShortCut: TShortCut ): TShortCut;
begin
  if AActive and IsUsableShortCut( AShortCut ) then
    Result          := AShortCut
  else
    Result          := scNone;
end;

function CollapseShortCutText( const AShortCut: TShortCut ): string;
begin
  if AShortCut = scNone then
    Result          := cNoShortCutText
  else
    Result          := ShortCutToText( AShortCut );
end;

end.
