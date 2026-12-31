{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2027 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The action behind one File Actions command in the main, Tools and editor menus.  It keeps its command in a field of
/// its own: Delphi writes the line of the cursor into the <c>Tag</c> of every action of the editor's local menu before
/// it updates them, so a command kept there became another one, or none ( public issue 3 ).
/// </summary>
unit FileActionsMenuAction;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.ActnList,
  FileActionsCore;

type
  /// <summary>An action that knows its File Actions command, whatever its <c>Tag</c> holds.</summary>
  TFileActionMenuAction = class( TAction )
  private
    /// <summary>The command, fixed when the action is made.</summary>
    FCommand: TFileActionCommand;
  public
    /// <summary>Makes the action for a command.</summary>
    /// <param name="AOwner">Its owner.</param>
    /// <param name="ACommand">The command.</param>
    constructor CreateForCommand( const AOwner: TComponent; const ACommand: TFileActionCommand );
    /// <summary>The command the action was made for.</summary>
    property Command: TFileActionCommand read FCommand;
  end;

implementation

constructor TFileActionMenuAction.CreateForCommand( const AOwner: TComponent; const ACommand: TFileActionCommand );
begin
  inherited Create( AOwner );
  FCommand          := ACommand;
end;

end.
