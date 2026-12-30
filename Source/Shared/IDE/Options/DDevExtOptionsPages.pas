{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{* On the pattern of Plus Pack's Biota.NTAAddInOptions, itself written on     *}
{* Jeremy North's JEDSoftwareOptionsInstaller ( XE Plus Pack ).               *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Puts every DDevExtensions options page under Tools > Options > Third Party > DDevExtensions in the IDE's own
/// Options dialog ( <c>INTAAddInOptions</c> ), in place of the plug-in's own dialog.  A feature hands over its page
/// as before, through a <c>TOptionPagesEvent</c>; the page's frame is unchanged.
/// </summary>
unit DDevExtOptionsPages;

interface

uses
  System.SysUtils, TreePages;

type
  /// <summary>Gives a feature's options page, or nil when it has none.  Each call makes a new <c>TTreePage</c>,
  /// which the caller then owns.</summary>
  /// <returns>The page, or nil.</returns>
  TOptionPagesEvent = function: TTreePage of object;

/// <summary>Adds a feature's page to the IDE's Options dialog.  Nothing is added when the event gives no page.
/// </summary>
/// <param name="AOptionPages">The feature's page event; <c>UnregisterOptionPages</c> takes the same one.</param>
/// <exception cref="EArgumentNilException">AOptionPages is not assigned.</exception>
/// <exception cref="EArgumentException">The page's frame class is not a frame implementing
/// <c>ITreePageComponent</c>.</exception>
/// <exception cref="System.Classes.EInvalidOperation">The event's page is already added: removing it once would leave a second
/// copy in the IDE.</exception>
/// <remarks>The page goes into its group's node ( <see cref="OptionsPageGroups.OptionsPagePath"/> ); a page the
/// group table does not name raises <c>EArgumentException</c> and is not added.</remarks>
procedure RegisterOptionPages( const AOptionPages: TOptionPagesEvent );

/// <summary>Removes the page a feature added, if it added one ( a feature with no page added nothing ).</summary>
/// <param name="AOptionPages">The event the page was added with.</param>
/// <exception cref="Exception">Whatever the IDE's <c>UnregisterAddInOptions</c> raises; the page is forgotten all
/// the same.</exception>
procedure UnregisterOptionPages( const AOptionPages: TOptionPagesEvent );

/// <summary>Removes every page still added: a shutdown step, after the features have removed their own, so no page
/// outlives the DLL that holds its code.  Each is removed even when another fails.</summary>
/// <exception cref="Exception">The first failure, after every page has been removed.</exception>
procedure UnregisterAllOptionPages;

/// <summary>Opens the IDE's Options dialog at the DDevExtensions page last opened, kept in the settings file across
/// restarts ( Delphi 13 forgets its own place at a restart ), or at the first page by name ( group, then page ) when that page
/// is not added now ( <see cref="OptionsPageGroups.OptionsPageToOpen"/> ).</summary>
/// <exception cref="System.Classes.EInvalidOperation">No DDevExtensions page has been added.</exception>
procedure ShowOptionPages;

/// <summary>Opens the IDE's Options dialog at one DDevExtensions page, in its group.</summary>
/// <param name="APage">The page's own caption, as its feature creates it.</param>
/// <exception cref="EArgumentException">The group table names no such page.</exception>
procedure ShowOptionPage( const APage: string );

implementation

uses
  Winapi.Windows, System.Classes, System.Generics.Collections, System.Variants, System.Win.ComObj, Vcl.Controls,
  Vcl.Forms, Vcl.Dialogs, ToolsAPI, TreePageOptionsSlot, OptionsPageGroups, PluginConfig, TeardownSteps, ShortCutUses,
  OptionsListHelp;

const
  /// <summary>The settings file's node for the Options dialog.</summary>
  cDialogNode       = 'OptionsDialog';
  /// <summary>Its attribute holding the caption of the page last opened.</summary>
  cLastPageAttr     = 'LastPage';

/// <summary>The page last opened, as the settings file holds it.</summary>
/// <returns>The page's caption, or an empty string when none is stored.</returns>
function RememberedPage: string;
begin
  var Node          := Configuration.FindNode( cDialogNode );
  if ( Node = nil ) then
    Exit( '' );
  Result            := VarToStr( Node.Attributes[ cLastPageAttr ] );
end;

/// <summary>Stores the page as the one last opened; the file is written only when the page changed.  A failed write
/// is logged: losing the place must not stop the page opening.</summary>
/// <param name="APage">The page's own caption.</param>
procedure RememberPage( const APage: string );
begin
  try
    if SameStr( RememberedPage, APage ) then
      Exit;
    Configuration.GetNode( cDialogNode ).Attributes[ cLastPageAttr ] := APage;
    Configuration.Modified( cDialogNode );
  except
    on E: EInOutError do
      OutputDebugString( PChar( 'DDevExtOptionsPages.RememberPage failed: ' + E.Message ) );
    on E: EStreamError do
      OutputDebugString( PChar( 'DDevExtOptionsPages.RememberPage failed: ' + E.Message ) );
    // The XML backend's own save ( MSXML ) raises EOleException, as TConfiguration.EndUpdate allows for
    on E: EOleError do
      OutputDebugString( PChar( 'DDevExtOptionsPages.RememberPage failed: ' + E.Message ) );
  end;
end;

type
  /// <summary>One DDevExtensions page as the IDE's Options dialog sees it; the page itself is in the slot.</summary>
  TTreePageAddInOptions = class( TInterfacedObject, INTAAddInOptions )
  private
    /// <summary>The page and the frame of the dialog now open.  Owned.</summary>
    FSlot: TTreePageOptionsSlot;
  public
    /// <summary>Takes the page over.</summary>
    /// <param name="APage">The page; owned from here on, also when this raises.</param>
    /// <exception cref="EArgumentException">The page's frame class is not a frame implementing
    /// <c>ITreePageComponent</c>.</exception>
    constructor Create( APage: TTreePage );
    /// <summary>Frees the slot and with it the page.</summary>
    destructor Destroy; override;
    /// <summary>The page's caption in the slot, for the registry's lookups.</summary>
    /// <returns>The page's name.</returns>
    function PageCaption: string;
    /// <summary>Whether the page still holds a frame of the dialog now open, so is yet to be saved or dropped.</summary>
    /// <returns>True until the page's <c>DialogClosed</c>.</returns>
    function HasFrame: Boolean;

    { INTAAddInOptions }
    /// <summary>Remembers the page when its frame is the one on show, then saves it when the dialog was accepted and
    /// the page was shown, and forgets its frame.  The last page to close writes the settings file, once for them all,
    /// and reports a save that failed and the shortcut clashes the save brought about.</summary>
    /// <param name="Accepted">True when the dialog closed with OK.</param>
    procedure DialogClosed( Accepted: Boolean );
    /// <summary>Hands the new frame its settings and loads it.  Not a sign the page is shown: Delphi 13 creates the
    /// frame of every page as the dialog opens ( seen live 2026-12-15 ).</summary>
    /// <param name="AFrame">The frame the IDE created from <c>GetFrameClass</c>.</param>
    procedure FrameCreated( AFrame: TCustomFrame );
    /// <summary>Empty: the page sits under the IDE's Third Party area.</summary>
    /// <returns>An empty string.</returns>
    function GetArea: string;
    /// <summary>The page's place in the tree: DDevExtensions, the page's group, then its name.</summary>
    /// <returns>The dotted caption.</returns>
    function GetCaption: string;
    /// <summary>The page's frame class.</summary>
    /// <returns>The frame class the IDE creates.</returns>
    function GetFrameClass: TCustomFrameClass;
    /// <summary>No help context.</summary>
    /// <returns>0.</returns>
    function GetHelpContext: Integer;
    /// <summary>Not listed in IDE Insight, as Plus Pack's pages are not.</summary>
    /// <returns>False.</returns>
    function IncludeInIDEInsight: Boolean;
    /// <summary>Always valid: no page checks its values before saving.</summary>
    /// <returns>True.</returns>
    function ValidateContents: Boolean;
  end;

  /// <summary>A page added to the IDE, with the event it was added for.</summary>
  TRegisteredOptionPage = record
    /// <summary>The feature's page event, compared by code and object when the page is removed.</summary>
    Event: TOptionPagesEvent;
    /// <summary>The page as the IDE holds it.</summary>
    Options: INTAAddInOptions;
    /// <summary>The page's name, for <c>ShowOptionPages</c>.</summary>
    Caption: string;
  end;

var
  /// <summary>Every page added to the IDE and not yet removed.</summary>
  GRegisteredPages: TList<TRegisteredOptionPage>;
  /// <summary>The shortcut check of the dialog now open.</summary>
  GShortCutCheck: TShortCutSaveCheck;
  /// <summary>True from the first page saved by the dialog now closing to the last: their settings wait for one save
  /// ( <c>FinishSettingsSave</c> ).</summary>
  GSettingsSaveHeld : Boolean;
  /// <summary>What went wrong with the pages saved by the dialog now closing, a line for each; told with the last one.
  /// </summary>
  GPageProblems     : string;
  /// <summary>Answers F1 in the list of pages of the dialog now open; nil when none is.</summary>
  GListHelp         : TOptionsListHelp;

/// <summary>The captions of the pages now added.</summary>
/// <returns>One caption per added page.</returns>
function RegisteredCaptions: TArray<string>;
begin
  SetLength( Result, GRegisteredPages.Count );
  for var iIndex := 0 to GRegisteredPages.Count - 1 do
    Result[ iIndex ] := GRegisteredPages[ iIndex ].Caption;
end;

/// <summary>Whether a page's frame is the one on show: it and every control it sits in, up to the dialog's form, is
/// visible.  The dialog's form itself is not asked, as it may already be hidden when the IDE reports the close.
/// Delphi 13 creates the frame of every page as the dialog opens, so being created says nothing ( seen live
/// 2026-12-15 ); and the page's title is no guide either, as the IDE has its own page called Form Designer.</summary>
/// <param name="AFrame">The page's frame, or nil when the dialog made none.</param>
/// <returns>True when the frame is on show.</returns>
function FrameOnShow( const AFrame: TCustomFrame ): Boolean;
begin
  if ( AFrame = nil ) then
    Exit( False );
  var oControl: TControl := AFrame;
  while ( oControl <> nil ) and ( oControl is not TCustomForm ) do
  begin
    if not oControl.Visible then
      Exit( False );
    oControl        := oControl.Parent;
  end;
  // A frame taken off its sheet ( no form above it ) is not on show
  Result            := ( oControl <> nil );
end;

/// <summary>Holds the settings file's save back while the pages of an accepted dialog hand over their settings, one by
/// one: every page has a frame, so an OK would otherwise write the file once for each of some thirty pages.</summary>
procedure HoldSettingsSave;
begin
  if GSettingsSaveHeld then
    Exit;
  Configuration.BeginUpdate;
  GSettingsSaveHeld := True;
end;

/// <summary>Writes the settings file once for every page saved since <c>HoldSettingsSave</c>; does nothing when
/// none was.</summary>
/// <returns>Why the file could not be written; empty when it was, or needed no save.</returns>
function FinishSettingsSave: string;
begin
  Result            := '';
  if not GSettingsSaveHeld then
    Exit;
  GSettingsSaveHeld := False;
  Result            := Configuration.EndUpdateReportingFailure;
end;

/// <summary>Whether a page still holds a frame of the dialog now closing, so is yet to be saved or dropped.</summary>
/// <returns>False once the last page has closed.</returns>
function AnyPageHasFrame: Boolean;
begin
  for var rEntry in GRegisteredPages do
    if ( rEntry.Options as TTreePageAddInOptions ).HasFrame then
      Exit( True );
  Result            := False;
end;

/// <summary>The frame class of one of our pages.</summary>
/// <param name="APage">The page's own caption.</param>
/// <returns>The class name, or an empty string when no added page has the caption.</returns>
function PageWindow( const APage: string ): string;
begin
  for var rEntry in GRegisteredPages do
    if SameText( rEntry.Caption, APage ) then
      Exit( rEntry.Options.GetFrameClass.ClassName );
  Result            := '';
end;

/// <summary>Stops answering F1 in the list of pages; does nothing when that has not started.</summary>
procedure StopListHelp;
begin
  if ( GListHelp = nil ) then
    Exit;
  var oHelp         := GListHelp;
  GListHelp         := nil;
  oHelp.Release;
end;

/// <summary>The Options dialog a page is being made for.  Found by owner: Delphi 13 gives the page its place in the
/// dialog only after this ( seen live 2026-12-23 ), but the page belongs to its sheet, and that to the dialog.</summary>
/// <param name="AFrame">The page's frame.</param>
/// <returns>The dialog, or nil when no owner is a form.</returns>
function DialogOf( const AFrame: TCustomFrame ): TCustomForm;
begin
  var oOwner        := AFrame.Owner;
  while ( oOwner <> nil ) and ( oOwner is not TCustomForm ) do
    oOwner          := oOwner.Owner;
  Result            := TCustomForm( oOwner );
end;

/// <summary>Starts answering F1 in the list of pages, once for each dialog.</summary>
/// <param name="ADialog">The dialog; nil does nothing.</param>
procedure StartListHelp( const ADialog: TCustomForm );
begin
  if ( ADialog = nil ) or ( ( GListHelp <> nil ) and ( GListHelp.Dialog = ADialog ) ) then
    Exit;
  StopListHelp;
  GListHelp         := TOptionsListHelp.Create( ADialog, PageWindow );
end;

/// <summary>Once every page is saved, warns of the shortcut clashes the save brought about.  Warned, not refused: the
/// keys are saved.</summary>
procedure ReportShortCutClashes;
begin
  var sClashes      := GShortCutCheck.Finish;
  if ( sClashes <> '' ) then
    MessageDlg( 'DDevExtensions: shortcut clash'#13#10#13#10 + sClashes + #13#10'Choose different shortcuts to use both.',
      mtWarning, [ mbOK ], 0 );
end;

/// <summary>Logs a save that failed where the user cannot be asked to act on it; the settings stay marked, so the next
/// change saves them.</summary>
/// <param name="AProblem">Why it failed; empty logs nothing.</param>
procedure LogFailedSave( const AProblem: string );
begin
  if ( AProblem <> '' ) then
    OutputDebugString( PChar( 'DDevExtOptionsPages: settings not saved, will retry on the next change - ' + AProblem ) );
end;

{ TTreePageAddInOptions }

constructor TTreePageAddInOptions.Create( APage: TTreePage );
begin
  inherited Create;
  FSlot             := TTreePageOptionsSlot.Create( APage );
end;

destructor TTreePageAddInOptions.Destroy;
begin
  FSlot.Free;
  inherited Destroy;
end;

function TTreePageAddInOptions.PageCaption: string;
begin
  Result            := FSlot.Caption;
end;

function TTreePageAddInOptions.HasFrame: Boolean;
begin
  Result            := ( FSlot.Frame <> nil );
end;

procedure TTreePageAddInOptions.DialogClosed( Accepted: Boolean );
begin
  if Accepted then
    HoldSettingsSave;
  // Asked before the slot forgets its frame, and before its save can raise: only the page on show is remembered
  if FrameOnShow( FSlot.Frame ) then
    RememberPage( FSlot.Caption );
  if Accepted then
    GShortCutCheck.BeforeSave;
  // Never raised to the IDE: it might then close no further page, and what this and the later pages set would wait unsaved
  // with the settings file held back
  var sPageProblem  := FSlot.DialogClosedReporting( Accepted );
  if ( sPageProblem <> '' ) then
    GPageProblems   := GPageProblems + sPageProblem + #13#10;
  if AnyPageHasFrame then
    Exit;

  // The last page: the file is written before anything is shown, as a box pumps messages
  var sProblem      := FinishSettingsSave;
  StopListHelp;
  sPageProblem      := GPageProblems;
  GPageProblems     := '';
  if ( sPageProblem <> '' ) then
    MessageDlg( 'DDevExtensions could not take over everything set on these options pages:'#13#10#13#10 + sPageProblem + #13#10 +
      'The other pages are not affected.  Open the page again to see what it holds now.', mtError, [ mbOK ], 0 );
  if ( sProblem <> '' ) and Configuration.SavesBlocked then
    MessageDlg( 'DDevExtensions did not save its settings.  ' + sProblem + #13#10#13#10 +
      'The new settings are in use now, and are lost when the IDE closes.', mtWarning, [ mbOK ], 0 )
  else if ( sProblem <> '' ) then
    MessageDlg( 'DDevExtensions could not save its settings:'#13#10#13#10 + sProblem + #13#10#13#10 +
      'The new settings are in use now, and are saved with the next change.', mtError, [ mbOK ], 0 );
  ReportShortCutClashes;
end;

procedure TTreePageAddInOptions.FrameCreated( AFrame: TCustomFrame );
begin
  GShortCutCheck.Reset;
  // Only when the last dialog never closed every page: what those pages saved must not wait for this one
  LogFailedSave( FinishSettingsSave );
  LogFailedSave( GPageProblems );
  GPageProblems     := '';
  StartListHelp( DialogOf( AFrame ) );
  FSlot.FrameCreated( AFrame );
end;

function TTreePageAddInOptions.GetArea: string;
begin
  Result            := '';
end;

function TTreePageAddInOptions.GetCaption: string;
begin
  Result            := OptionsPagePath( FSlot.Caption );
end;

function TTreePageAddInOptions.GetFrameClass: TCustomFrameClass;
begin
  Result            := FSlot.FrameClass;
end;

function TTreePageAddInOptions.GetHelpContext: Integer;
begin
  Result            := 0;
end;

function TTreePageAddInOptions.IncludeInIDEInsight: Boolean;
begin
  Result            := False;
end;

function TTreePageAddInOptions.ValidateContents: Boolean;
begin
  Result            := True;
end;

{ Registry }

/// <summary>Tells whether two page events are the same method of the same object.</summary>
/// <param name="A">One event.</param>
/// <param name="B">The other event.</param>
/// <returns>True when both code and object match.</returns>
function SameEvent( const A, B: TOptionPagesEvent ): Boolean;
begin
  Result            := ( TMethod( A ).Code = TMethod( B ).Code ) and ( TMethod( A ).Data = TMethod( B ).Data );
end;

/// <summary>Takes a page out of the IDE's Options dialog.</summary>
/// <param name="AOptions">The page as the IDE holds it.</param>
procedure RemoveFromIDE( const AOptions: INTAAddInOptions );
var
  oServices         : INTAEnvironmentOptionsServices;
begin
  // The IDE's services are gone only once the IDE itself is shutting down past the experts, when there is no dialog
  // left to take the page out of
  if Supports( BorlandIDEServices, INTAEnvironmentOptionsServices, oServices ) then
    oServices.UnregisterAddInOptions( AOptions );
end;

procedure RegisterOptionPages( const AOptionPages: TOptionPagesEvent );
begin
  if not Assigned( AOptionPages ) then
    raise EArgumentNilException.Create( 'RegisterOptionPages needs a page event' );
  for var rEntry in GRegisteredPages do
    if SameEvent( rEntry.Event, AOptionPages ) then
      raise EInvalidOperation.CreateFmt( 'The DDevExtensions options page "%s" is already added', [ rEntry.Caption ] );
  var oPage         := AOptionPages( );
  if ( oPage = nil ) then
    Exit; // a feature with no options page
  var oPageOptions  := TTreePageAddInOptions.Create( oPage );
  var oOptions: INTAAddInOptions := oPageOptions;
  // A page with no group raises here, before the IDE holds it ( the interface frees it )
  OptionsPageGroup( oPageOptions.PageCaption );
  ( BorlandIDEServices as INTAEnvironmentOptionsServices ).RegisterAddInOptions( oOptions );
  var rEntry: TRegisteredOptionPage;
  rEntry.Event      := AOptionPages;
  rEntry.Options    := oOptions;
  rEntry.Caption    := oPageOptions.PageCaption;
  GRegisteredPages.Add( rEntry );
end;

procedure UnregisterOptionPages( const AOptionPages: TOptionPagesEvent );
begin
  for var iIndex := GRegisteredPages.Count - 1 downto 0 do
    if SameEvent( GRegisteredPages[ iIndex ].Event, AOptionPages ) then
    begin
      var oOptions  := GRegisteredPages[ iIndex ].Options;
      GRegisteredPages.Delete( iIndex );
      RemoveFromIDE( oOptions );
      Exit;
    end;
  // Not found: the feature has no options page, so it added nothing
end;

/// <summary>The shutdown step that removes one page.  A routine of its own, so each step's closure captures its own
/// page.</summary>
/// <param name="AEntry">The page to remove.</param>
/// <returns>The step.</returns>
function RemovePageStep( const AEntry: TRegisteredOptionPage ): TTeardownStep;
begin
  var oOptions      := AEntry.Options;
  Result            := TeardownStep( 'Options page ' + AEntry.Caption,
    procedure
    begin
      RemoveFromIDE( oOptions );
    end );
end;

procedure UnregisterAllOptionPages;
begin
  var aEntries      := GRegisteredPages.ToArray;
  GRegisteredPages.Clear;
  StopListHelp;
  var aSteps: TArray<TTeardownStep>;
  SetLength( aSteps, Length( aEntries ) );
  for var iIndex := 0 to High( aEntries ) do
    aSteps[ iIndex ] := RemovePageStep( aEntries[ iIndex ] );
  // A dialog that never closed every page: the shutdown's own save must not be held back with it
  LogFailedSave( FinishSettingsSave );
  RunTeardown( aSteps, nil );
end;

procedure ShowOptionPages;
begin
  if ( GRegisteredPages.Count = 0 ) then
    raise EInvalidOperation.Create( 'No DDevExtensions options page has been added to the IDE''s Options dialog' );
  ShowOptionPage( OptionsPageToOpen( RememberedPage, RegisteredCaptions ) );
end;

procedure ShowOptionPage( const APage: string );
begin
  ( BorlandIDEServices as IOTAServices ).GetEnvironmentOptions.EditOptions( '', OptionsPagePath( APage ) );
end;

initialization
  GRegisteredPages  := TList<TRegisteredOptionPage>.Create;

finalization
  // Normally empty: UnregisterAllOptionPages ran as a shutdown step while the IDE's services were there
  FreeAndNil( GRegisteredPages );

end.
