{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2027 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Tests for <c>FileActionsMenuAction</c>, the action behind a File Actions command.
/// </summary>
unit TestFileActionsMenuActionDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The menu action's command, against what Delphi does to its <c>Tag</c>.</summary>
  [ TestFixture ]
  TTestFileActionsMenuAction = class
  public
    /// <summary>Proves an action keeps its command when Delphi writes a line number into its <c>Tag</c>, for every
    /// command and for lines within and beyond the commands' numbers.  Before this the command WAS the <c>Tag</c>, so
    /// each item of the editor's menu became the command with the line's number, Delete File on line 7 ( public issue
    /// 3 ).</summary>
    [ Test ]
    procedure Command_SurvivesALineNumberInTheTag;
  end;

implementation

uses
  FileActionsCore, FileActionsMenuAction;

procedure TTestFileActionsMenuAction.Command_SurvivesALineNumberInTheTag;
begin
  for var Command := Low( TFileActionCommand ) to High( TFileActionCommand ) do
  begin
    var Action      := TFileActionMenuAction.CreateForCommand( nil, Command );
    try
      Assert.AreEqual( Ord( Command ), Ord( Action.Command ), 'as made' );
      for var Line in [ 1, 7, 11, 12, 5000 ] do
      begin
        Action.Tag  := Line;
        Assert.AreEqual( Ord( Command ), Ord( Action.Command ), 'with a line number in the Tag' );
      end;
    finally
      Action.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFileActionsMenuAction );

end.
