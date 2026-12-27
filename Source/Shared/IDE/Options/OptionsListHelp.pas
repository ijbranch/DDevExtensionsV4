{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit OptionsListHelp;

/// <summary>
/// F1 in the list of pages of the IDE's Options dialog: on one of our entries it opens the user guide, on any other the
/// IDE keeps it.
/// </summary>
/// <remarks>The list is the IDE's own virtual tree, whose class cannot be linked, so it is read through RTTI.  Free of
/// <c>ToolsAPI</c>, so the test suite can link it.</remarks>

interface

uses
  System.SysUtils, System.Classes, Winapi.Messages, Vcl.Controls, Vcl.Forms;

type
  /// <summary>Gives the class name of an options page's frame, or an empty string for a page that is not ours.</summary>
  /// <param name="APage">The page's own caption.</param>
  /// <returns>The frame's class name, or an empty string.</returns>
  TPageWindowFunc = reference to function( const APage: string ): string;

  /// <summary>Answers F1 in the list of pages of one Options dialog, from its creation to <see cref="Release"/>.</summary>
  TOptionsListHelp = class( TComponent )
  private
    /// <summary>The dialog; nil once it is freed.</summary>
    FDialog: TCustomForm;
    /// <summary>The dialog's window procedure before ours.</summary>
    FPrevious: TWndMethod;
    /// <summary>Finds a page's frame; nil once released, when every message is only passed on.</summary>
    FPageWindow: TPageWindowFunc;
    /// <summary>The dialog's window procedure: answers the help message for our entries, and passes on all else.</summary>
    /// <param name="Message">The message.</param>
    procedure DialogWndProc( var Message: TMessage );
    /// <summary>Opens the guide when a help message came from the list with one of our entries selected.</summary>
    /// <param name="Message">The help message.</param>
    /// <returns>True when it did, False when the message is the IDE's.</returns>
    function AnswerHelp( const Message: TWMHelp ): Boolean;
  protected
    /// <summary>Forgets the dialog when it is freed.</summary>
    /// <param name="AComponent">The component.</param>
    /// <param name="Operation">Whether it was added or removed.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Starts answering F1 in the dialog's list.</summary>
    /// <param name="ADialog">The Options dialog.</param>
    /// <param name="APageWindow">Finds the frame of a page.</param>
    /// <exception cref="EArgumentNilException">Either is nil.</exception>
    constructor Create( ADialog: TCustomForm; const APageWindow: TPageWindowFunc ); reintroduce;
    /// <summary>Stops answering and frees this object, which must not be used afterwards.  When another plug-in has put
    /// its own window procedure in front of ours meanwhile, ours cannot be taken out: the object then stays, and only
    /// passes messages on, and this module stays loaded for it.</summary>
    procedure Release;
    /// <summary>The dialog, or nil once it is freed.</summary>
    property Dialog: TCustomForm read FDialog;
  end;

/// <summary>The page of the guide for an entry of the list.</summary>
/// <param name="APath">The captions from the top of the list down to the entry.</param>
/// <param name="APageWindow">Finds the frame of a page.</param>
/// <returns>The page's own section; the one on changing settings for DDevExtensions itself and its groups; empty when the
/// entry is not ours.</returns>
/// <exception cref="EArgumentException">The guide table does not name the page's frame.</exception>
function OptionsListTopic( const APath: TArray<string>; const APageWindow: TPageWindowFunc ): string;

/// <summary>Reads the selected entry of a virtual tree.</summary>
/// <param name="ATree">The tree.</param>
/// <returns>The captions from the top of the tree down to the entry; empty when none is selected.</returns>
/// <exception cref="ENotSupportedException">The tree does not have the members this reads: the IDE's tree changed.</exception>
function SelectedTreePath( const ATree: TWinControl ): TArray<string>;

implementation

uses
  Winapi.Windows, System.TypInfo, System.Rtti, OptionsPageGroups, UserGuideTopics, GuideForms, ModulePin;

function OptionsListTopic( const APath: TArray<string>; const APageWindow: TPageWindowFunc ): string;
begin
  var iOurs         := 0;
  while ( iOurs < Length( APath ) ) and not SameText( APath[ iOurs ], cOptionsCaption ) do
    Inc( iOurs );
  if ( iOurs = Length( APath ) ) then
    Exit( '' );
  // DDevExtensions, the group, the page
  if ( Length( APath ) = iOurs + 3 ) then
  begin
    var sWindow     := APageWindow( APath[ High( APath ) ] );
    if ( sWindow <> '' ) then
      Exit( GuideTopicOf( sWindow ) );
  end;
  Result            := cGuideOptions;
end;

/// <summary>Whether a control is a virtual tree, by the names of its classes.</summary>
/// <param name="AControl">The control, or nil.</param>
/// <returns>True for a virtual tree with captions.</returns>
function IsVirtualTree( const AControl: TWinControl ): Boolean;
begin
  if ( AControl = nil ) then
    Exit( False );
  var oClass: TClass := AControl.ClassType;
  while ( oClass <> nil ) and not oClass.ClassNameIs( 'TCustomVirtualStringTree' ) do
    oClass          := oClass.ClassParent;
  Result            := ( oClass <> nil );
end;

/// <summary>Whether a property can be read with the number of indexes given here.</summary>
/// <param name="AProperty">The property, or nil.</param>
/// <param name="AIndexes">How many indexes it is read with.</param>
/// <returns>True when it is readable and has that many indexes.</returns>
function IsReadableWith( const AProperty: TRttiIndexedProperty; AIndexes: Integer ): Boolean;
begin
  Result            := ( AProperty <> nil ) and AProperty.IsReadable and ( AProperty.ReadMethod <> nil ) and
    ( Length( AProperty.ReadMethod.GetParameters ) = AIndexes );
end;

function SelectedTreePath( const ATree: TWinControl ): TArray<string>;
begin
  Result            := nil;
  var rContext      := TRttiContext.Create;
  try
    var oType       := rContext.GetType( ATree.ClassType );
    var oSelected   := oType.GetMethod( 'GetFirstSelected' );
    var oParent     := oType.GetIndexedProperty( 'NodeParent' );
    var oText       := oType.GetIndexedProperty( 'Text' );
    if ( oSelected = nil ) or ( Length( oSelected.GetParameters ) <> 0 ) or ( oSelected.ReturnType = nil ) or
      not IsReadableWith( oParent, 1 ) or not IsReadableWith( oText, 2 ) or
      ( oText.ReadMethod.GetParameters[ 1 ].ParamType = nil ) then
      raise ENotSupportedException.Create( 'The list of the Options dialog is not the virtual tree this reads' );
    var vNode       := oSelected.Invoke( ATree, [ ] );
    var vColumn     := TValue.FromOrdinal( oText.ReadMethod.GetParameters[ 1 ].ParamType.Handle, 0 );
    while not vNode.IsEmpty do
    begin
      Insert( oText.GetValue( ATree, [ vNode, vColumn ] ).AsString, Result, 0 );
      vNode         := oParent.GetValue( ATree, [ vNode ] );
    end;
  finally
    rContext.Free;
  end;
end;

{ TOptionsListHelp }

constructor TOptionsListHelp.Create( ADialog: TCustomForm; const APageWindow: TPageWindowFunc );
begin
  inherited Create( nil );
  if ( ADialog = nil ) or not Assigned( APageWindow ) then
    raise EArgumentNilException.Create( 'TOptionsListHelp needs a dialog and a page finder' );
  FPageWindow       := APageWindow;
  FDialog           := ADialog;
  FDialog.FreeNotification( Self );
  FPrevious         := FDialog.WindowProc;
  FDialog.WindowProc := DialogWndProc;
end;

procedure TOptionsListHelp.Release;
begin
  if ( FDialog <> nil ) then
  begin
    var eMine: TWndMethod := DialogWndProc;
    var eNow: TWndMethod := FDialog.WindowProc;
    if ( TMethod( eNow ) = TMethod( eMine ) ) then
      FDialog.WindowProc := FPrevious
    else if ( TMethod( eNow ) <> TMethod( FPrevious ) ) then
    begin
      // Something hooked after us and calls us: taking ourselves out would take it out too
      FPageWindow   := nil;
      KeepThisModuleLoaded( 'its window procedure of the Options dialog is still in use' );
      Exit;
    end;
    FDialog.RemoveFreeNotification( Self );
  end;
  Free;
end;

procedure TOptionsListHelp.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if ( Operation = opRemove ) and ( AComponent = FDialog ) then
    FDialog         := nil;
end;

procedure TOptionsListHelp.DialogWndProc( var Message: TMessage );
begin
  if ( Message.Msg = WM_HELP ) and Assigned( FPageWindow ) and AnswerHelp( TWMHelp( Message ) ) then
    Message.Result  := 1
  else
    FPrevious( Message );
end;

function TOptionsListHelp.AnswerHelp( const Message: TWMHelp ): Boolean;
begin
  Result            := False;
  if ( Message.HelpInfo = nil ) or ( Message.HelpInfo.iContextType <> HELPINFO_WINDOW ) then
    Exit;
  var oTree         := FindControl( Message.HelpInfo.hItemHandle );
  if not IsVirtualTree( oTree ) then
    Exit;
  // A tree on a page, which sits in a scroll box or a frame, is not the list
  var oParent       := oTree.Parent;
  while ( oParent <> nil ) and ( oParent <> FDialog ) do
  begin
    if ( oParent is TScrollingWinControl ) then
      Exit;
    oParent         := oParent.Parent;
  end;
  try
    var sTopic      := OptionsListTopic( SelectedTreePath( oTree ), FPageWindow );
    if ( sTopic = '' ) then
      Exit;
    OpenGuidePage( sTopic );
    Result          := True;
  except
    // An IDE update changed its tree: F1 is then the IDE's, as it was before
    on E: ENotSupportedException do
      OutputDebugString( PChar( 'DDevExtensions.OptionsListHelp: ' + E.Message ) );
  end;
end;

end.
