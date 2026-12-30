{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// DUnitX tests for F1 in the list of pages of the IDE's Options dialog.  The IDE's own dialog and tree cannot be made
/// here, so a form and a tree with the same class name and members stand in; the live check covers the real ones.
/// </summary>
unit TestOptionsListHelpDUnitX;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Which entry opens which page of the guide, and which help messages stay the IDE's.</summary>
  [ TestFixture ]
  TTestOptionsListHelp = class
  public
    /// <summary>Puts a recorder in the help viewer's place.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Puts the help viewer back.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves one of our pages opens its own section, wherever the IDE puts DDevExtensions in its list.</summary>
    [ Test ]
    procedure Topic_OfAPage_IsItsOwn;
    /// <summary>Proves DDevExtensions and its groups, which have no page, open the section on changing settings.</summary>
    [ Test ]
    procedure Topic_OfAGroup_IsChangingSettings;
    /// <summary>Proves an entry that is not ours has no page, also one with the name of a page of ours: the IDE has its
    /// own Form Designer page.</summary>
    [ Test ]
    procedure Topic_OfAnotherEntry_IsNone;
    /// <summary>Proves the section on changing settings is where the guide has it.</summary>
    [ Test ]
    procedure SettingsTopic_IsAHeadingOfTheGuide;
    /// <summary>Proves F1 in the list opens the selected page's section once, read through the tree's members.</summary>
    [ Test ]
    procedure F1InTheList_OpensTheSelectedPage;
    /// <summary>Proves F1 goes on to the IDE when the selected entry is not ours, or none is selected.</summary>
    [ Test ]
    procedure F1OnAnotherEntry_IsTheIDEs;
    /// <summary>Proves F1 in a tree that sits on a page is left alone.</summary>
    [ Test ]
    procedure F1InATreeOnAPage_IsTheIDEs;
    /// <summary>Proves a tree without the members read here is left to the IDE and raises nothing: an IDE update may
    /// change its tree.</summary>
    [ Test ]
    procedure F1InAnUnknownTree_IsTheIDEs;
    /// <summary>Proves the same for a tree that has the members, but with other indexes: a caption without a column faulted
    /// inside the Options dialog.</summary>
    [ Test ]
    procedure F1InATreeWithOtherIndexes_IsTheIDEs;
    /// <summary>Proves the dialog has its own window procedure back afterwards.</summary>
    [ Test ]
    procedure Release_PutsTheWindowProcBack;
    /// <summary>Proves a window procedure put in front of ours stays in place and working when ours stops.</summary>
    [ Test ]
    procedure Release_KeepsALaterHook;
    /// <summary>Proves releasing after the dialog is gone does not touch it.</summary>
    [ Test ]
    procedure Release_AfterTheDialogIsFreed;
    /// <summary>Proves the DLL is kept in memory only when the dialog can still call into it: not when ours was taken out, nor
    /// when the dialog's own window procedure was back already, but when a later one, which calls ours, stays.</summary>
    [ Test ]
    procedure Release_OnlyALaterHookKeepsTheModuleLoaded;
  end;

implementation

uses
  Winapi.Messages, System.SysUtils, System.Classes, System.IOUtils, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls,
  UserGuide, UserGuideTopics, GuideForms, ModulePin, OptionsListHelp, TestUserGuideDUnitX;

type
  /// <summary>A node of the stand-in tree.</summary>
  PFakeNode = ^TFakeNode;
  /// <summary>A node of the stand-in tree.</summary>
  TFakeNode = record
    /// <summary>The caption.</summary>
    Text: string;
    /// <summary>The node above it, or nil.</summary>
    Parent: PFakeNode;
  end;

  /// <summary>A column, a type of its own as in the IDE's tree.</summary>
  TFakeColumn = type Integer;

  /// <summary>A tree by name only, with none of the members.</summary>
  TCustomVirtualStringTree = class( TCustomControl );

  /// <summary>Stands in for the IDE's tree: the same names, a chain of nodes with the last one selected.</summary>
  TVirtualStringTree = class( TCustomVirtualStringTree )
  private
    /// <summary>The chain, from the top down.</summary>
    FNodes: TArray<TFakeNode>;
    /// <summary>The node above another.</summary>
    /// <param name="Node">The node.</param>
    /// <returns>Its parent, or nil.</returns>
    function GetNodeParent( Node: PFakeNode ): PFakeNode;
    /// <summary>A node's caption.</summary>
    /// <param name="Node">The node.</param>
    /// <param name="Column">The column; only the first has captions.</param>
    /// <returns>The caption, a <c>WideString</c> as in the IDE's tree.</returns>
    function GetText( Node: PFakeNode; Column: TFakeColumn ): WideString;
  public
    /// <summary>Selects the last of a chain of nodes.</summary>
    /// <param name="ACaptions">The captions from the top down; none selects nothing.</param>
    procedure Select( const ACaptions: TArray<string> );
    /// <summary>The selected node.</summary>
    /// <returns>The node, or nil.</returns>
    function GetFirstSelected: PFakeNode;
    /// <summary>The node above another.</summary>
    property NodeParent[ Node: PFakeNode ]: PFakeNode read GetNodeParent;
    /// <summary>A node's caption.</summary>
    property Text[ Node: PFakeNode; Column: TFakeColumn ]: WideString read GetText;
  end;

  /// <summary>A tree whose captions are read without a column.</summary>
  TTreeWithoutColumns = class( TCustomVirtualStringTree )
  private
    /// <summary>The node above another: none.</summary>
    /// <param name="Node">The node.</param>
    /// <returns>nil.</returns>
    function GetNodeParent( Node: PFakeNode ): PFakeNode;
    /// <summary>A node's caption.</summary>
    /// <param name="Node">The node.</param>
    /// <returns>The caption.</returns>
    function GetText( Node: PFakeNode ): WideString;
  public
    /// <summary>The selected node.</summary>
    /// <returns>Never nil.</returns>
    function GetFirstSelected: PFakeNode;
    /// <summary>The node above another.</summary>
    property NodeParent[ Node: PFakeNode ]: PFakeNode read GetNodeParent;
    /// <summary>A node's caption.</summary>
    property Text[ Node: PFakeNode ]: WideString read GetText;
  end;

  /// <summary>Stands in for the Options dialog, and counts the help messages that reach it.</summary>
  TFakeDialog = class( TForm )
  private
    /// <summary>The help messages left to the dialog.</summary>
    FHelpSeen: Integer;
    /// <summary>The window procedure before <c>LaterHook</c>.</summary>
    FBeforeLater: TWndMethod;
    /// <summary>The help messages <c>LaterHook</c> saw.</summary>
    FLaterSeen: Integer;
    /// <summary>Counts a help message.</summary>
    /// <param name="Message">The message.</param>
    procedure WMHelp( var Message: TWMHelp ); message WM_HELP;
    /// <summary>Another plug-in's window procedure.</summary>
    /// <param name="Message">The message.</param>
    procedure LaterHook( var Message: TMessage );
  end;

var
  /// <summary>The pages asked for, one after the other.</summary>
  GOpened: string;
  /// <summary>The one node of <see cref="TTreeWithoutColumns"/>.</summary>
  GOnlyNode: TFakeNode;

/// <summary>Takes the place of the help viewer.</summary>
/// <param name="ATopic">The page asked for.</param>
procedure NoteOpened( const ATopic: string );
begin
  GOpened           := GOpened + ATopic + ';';
end;

/// <summary>Knows two of our pages.</summary>
/// <param name="APage">The page's caption.</param>
/// <returns>Its frame's class name, or an empty string.</returns>
function KnownPage( const APage: string ): string;
begin
  if APage = 'Console' then
    Exit( 'TFrameOptionPageConsole' );
  if APage = 'Form Designer' then
    Exit( 'TFrameOptionPageFormDesigner' );
  Result            := '';
end;

/// <summary>Makes the dialog with its list in a panel.</summary>
/// <param name="ATree">Takes the list.</param>
/// <returns>The dialog, to be freed by the caller.</returns>
function NewDialog( out ATree: TVirtualStringTree ): TFakeDialog;
begin
  Result            := TFakeDialog.CreateNew( nil );
  var oPanel        := TPanel.Create( Result );
  oPanel.Parent     := Result;
  ATree             := TVirtualStringTree.Create( Result );
  ATree.Parent      := oPanel;
end;

{ TVirtualStringTree }

function TVirtualStringTree.GetNodeParent( Node: PFakeNode ): PFakeNode;
begin
  Result            := Node.Parent;
end;

function TVirtualStringTree.GetText( Node: PFakeNode; Column: TFakeColumn ): WideString;
begin
  Result            := '';
  if Column = 0 then
    Result          := Node.Text;
end;

procedure TVirtualStringTree.Select( const ACaptions: TArray<string> );
begin
  SetLength( FNodes, Length( ACaptions ) );
  for var iNode := 0 to High( FNodes ) do
  begin
    FNodes[ iNode ].Text := ACaptions[ iNode ];
    FNodes[ iNode ].Parent := nil;
    if iNode > 0 then
      FNodes[ iNode ].Parent := @FNodes[ iNode - 1 ];
  end;
end;

function TVirtualStringTree.GetFirstSelected: PFakeNode;
begin
  Result            := nil;
  if FNodes <> nil then
    Result          := @FNodes[ High( FNodes ) ];
end;

{ TTreeWithoutColumns }

function TTreeWithoutColumns.GetNodeParent( Node: PFakeNode ): PFakeNode;
begin
  Result            := nil;
end;

function TTreeWithoutColumns.GetText( Node: PFakeNode ): WideString;
begin
  Result            := Node.Text;
end;

function TTreeWithoutColumns.GetFirstSelected: PFakeNode;
begin
  Result            := @GOnlyNode;
end;

{ TFakeDialog }

procedure TFakeDialog.WMHelp( var Message: TWMHelp );
begin
  Inc( FHelpSeen );
end;

procedure TFakeDialog.LaterHook( var Message: TMessage );
begin
  if Message.Msg = WM_HELP then
    Inc( FLaterSeen );
  FBeforeLater( Message );
end;

{ TTestOptionsListHelp }

procedure TTestOptionsListHelp.Setup;
begin
  GOpened           := '';
  OpenGuidePage     := NoteOpened;
end;

procedure TTestOptionsListHelp.TearDown;
begin
  OpenGuidePage     := ShowUserGuide;
  GOpened           := '';
end;

procedure TTestOptionsListHelp.Topic_OfAPage_IsItsOwn;
begin
  Assert.AreEqual( 'console.html', OptionsListTopic( [ 'Third Party', 'DDevExtensions', 'IDE', 'Console' ], KnownPage ) );
  Assert.AreEqual( 'form-designer-settings.html', OptionsListTopic( [ 'DDevExtensions', 'Forms', 'Form Designer' ], KnownPage ) );
end;

procedure TTestOptionsListHelp.Topic_OfAGroup_IsChangingSettings;
begin
  Assert.AreEqual( cGuideOptions, OptionsListTopic( [ 'Third Party', 'DDevExtensions' ], KnownPage ) );
  Assert.AreEqual( cGuideOptions, OptionsListTopic( [ 'Third Party', 'DDevExtensions', 'Forms' ], KnownPage ) );
end;

procedure TTestOptionsListHelp.Topic_OfAnotherEntry_IsNone;
begin
  Assert.AreEqual( '', OptionsListTopic( [ 'User Interface', 'Form Designer' ], KnownPage ) );
  Assert.AreEqual( '', OptionsListTopic( [ 'Third Party' ], KnownPage ) );
  Assert.AreEqual( '', OptionsListTopic( nil, KnownPage ) );
end;

procedure TTestOptionsListHelp.SettingsTopic_IsAHeadingOfTheGuide;
begin
  Assert.AreEqual( 'getting-started.html#changing-settings', cGuideOptions );
  var sGuide        := TFile.ReadAllText( TPath.Combine( ExtractFilePath( ParamStr( 0 ) ), '..\Users Guide.md' ), TEncoding.UTF8 );
  var iStart        := sGuide.IndexOf( #10'## Getting started' );
  var iSettings     := sGuide.IndexOf( #10'### Changing settings' );
  Assert.IsTrue( ( iStart > 0 ) and ( iSettings > iStart ), 'the headings' );
  Assert.IsTrue( sGuide.IndexOf( #10'## ', iStart + 1 ) > iSettings, 'Changing settings is not in Getting started' );
end;

procedure TTestOptionsListHelp.F1InTheList_OpensTheSelectedPage;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    try
      oTree.Select( [ 'Third Party', 'DDevExtensions', 'IDE', 'Console' ] );
      SendHelp( oTree.Handle );
      Assert.AreEqual( 'console.html;', GOpened );
      Assert.AreEqual( 0, oDialog.FHelpSeen, 'the dialog got it too' );
    finally
      oHelp.Release;
    end;
  finally
    oDialog.Free;
  end;
end;

procedure TTestOptionsListHelp.F1OnAnotherEntry_IsTheIDEs;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    try
      oTree.Select( [ 'User Interface', 'Form Designer' ] );
      SendHelp( oTree.Handle );
      oTree.Select( nil );
      SendHelp( oTree.Handle );
      Assert.AreEqual( '', GOpened );
      Assert.AreEqual( 2, oDialog.FHelpSeen );
    finally
      oHelp.Release;
    end;
  finally
    oDialog.Free;
  end;
end;

procedure TTestOptionsListHelp.F1InATreeOnAPage_IsTheIDEs;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    try
      var oBox      := TScrollBox.Create( oDialog );
      oBox.Parent   := oDialog;
      oTree.Parent.Parent := oBox;
      oTree.Select( [ 'DDevExtensions', 'IDE', 'Console' ] );
      SendHelp( oTree.Handle );
      Assert.AreEqual( '', GOpened );
      Assert.AreEqual( 1, oDialog.FHelpSeen );
    finally
      oHelp.Release;
    end;
  finally
    oDialog.Free;
  end;
end;

procedure TTestOptionsListHelp.F1InAnUnknownTree_IsTheIDEs;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    try
      var oBare     := TCustomVirtualStringTree.Create( oDialog );
      oBare.Parent  := oDialog;
      SendHelp( oBare.Handle );
      Assert.AreEqual( '', GOpened );
      Assert.AreEqual( 1, oDialog.FHelpSeen );
    finally
      oHelp.Release;
    end;
  finally
    oDialog.Free;
  end;
end;

procedure TTestOptionsListHelp.F1InATreeWithOtherIndexes_IsTheIDEs;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    try
      var oOther    := TTreeWithoutColumns.Create( oDialog );
      oOther.Parent := oDialog;
      SendHelp( oOther.Handle );
      Assert.AreEqual( '', GOpened );
      Assert.AreEqual( 1, oDialog.FHelpSeen );
    finally
      oHelp.Release;
    end;
  finally
    oDialog.Free;
  end;
end;

procedure TTestOptionsListHelp.Release_PutsTheWindowProcBack;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var eBefore: TWndMethod := oDialog.WindowProc;
    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    oHelp.Release;
    var eAfter: TWndMethod := oDialog.WindowProc;
    Assert.IsTrue( TMethod( eBefore ) = TMethod( eAfter ) );
  finally
    oDialog.Free;
  end;
end;

procedure TTestOptionsListHelp.Release_KeepsALaterHook;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  var oHelp         := TOptionsListHelp.Create( oDialog, KnownPage );
  try
    oDialog.FBeforeLater := oDialog.WindowProc;
    oDialog.WindowProc := oDialog.LaterHook;
    oHelp.Release;
    oTree.Select( [ 'DDevExtensions', 'IDE', 'Console' ] );
    oDialog.FLaterSeen := 0;
    SendHelp( oTree.Handle );
    Assert.AreEqual( 1, oDialog.FLaterSeen, 'the later hook' );
    Assert.AreEqual( 1, oDialog.FHelpSeen, 'the dialog' );
    Assert.AreEqual( '', GOpened );
  finally
    oDialog.Free;
    oHelp.Release;
  end;
end;

procedure TTestOptionsListHelp.Release_AfterTheDialogIsFreed;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  var oHelp         := TOptionsListHelp.Create( oDialog, KnownPage );
  oDialog.Free;
  Assert.IsNull( oHelp.Dialog );
  oHelp.Release;
end;

procedure TTestOptionsListHelp.Release_OnlyALaterHookKeepsTheModuleLoaded;
begin
  var oTree: TVirtualStringTree;
  var oDialog       := NewDialog( oTree );
  try
    var iBefore     := KeepLoadedRequests;
    var eOwn: TWndMethod := oDialog.WindowProc;
    TOptionsListHelp.Create( oDialog, KnownPage ).Release;
    Assert.AreEqual( iBefore, KeepLoadedRequests, 'taken out' );

    var oHelp       := TOptionsListHelp.Create( oDialog, KnownPage );
    oDialog.WindowProc := eOwn;
    oHelp.Release;
    Assert.AreEqual( iBefore, KeepLoadedRequests, 'its own was back already' );

    oHelp           := TOptionsListHelp.Create( oDialog, KnownPage );
    oDialog.FBeforeLater := oDialog.WindowProc;
    oDialog.WindowProc := oDialog.LaterHook;
    oHelp.Release;
    Assert.AreEqual( iBefore + 1, KeepLoadedRequests, 'left behind' );
    oDialog.WindowProc := oDialog.FBeforeLater;
    oHelp.Release;
    Assert.AreEqual( iBefore + 1, KeepLoadedRequests, 'taken out in the end' );
  finally
    oDialog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture( TTestOptionsListHelp );

end.
