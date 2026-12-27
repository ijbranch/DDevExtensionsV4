{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{* On the pattern of Plus Pack's Biota.OptionsFrameSlot, itself written on    *}
{* Jeremy North's JEDSoftwareOptionsInstaller ( XE Plus Pack ).               *}
{*                                                                            *}
{******************************************************************************}

unit TreePageOptionsSlot;

/// <summary>
/// Shows one DDevExtensions options page ( a <c>TTreePage</c> and its <c>ITreePageComponent</c> frame ) in the IDE's
/// Options dialog: hands the page its settings and loads it when the IDE creates the frame, and saves it when the
/// dialog is accepted.  Free of <c>ToolsAPI</c>, so it can be tested; <c>DDevExtOptionsPages</c> joins it to the IDE.
/// </summary>

interface

uses
  System.SysUtils, Vcl.Controls, Vcl.Forms, TreePages;

type
  /// <summary>
  /// One DDevExtensions page in the IDE's Options dialog.  Owns its <c>TTreePage</c>; holds the frame only for the
  /// showing of the dialog that made it, since the IDE frees the frame when the dialog closes.
  /// </summary>
  TTreePageOptionsSlot = class( TObject )
  private
    /// <summary>The page: its name, frame class and settings object.  Owned.</summary>
    FPage: TTreePage;
    /// <summary>The frame of the dialog now open, or nil when the page has not been shown in it.  Not owned.</summary>
    FFrame: TCustomFrame;
    /// <summary>True when the frame's <c>LoadData</c> raised: the page is then never saved, so the values a broken
    /// load left on it cannot overwrite the settings.</summary>
    FLoadFailed: Boolean;
    /// <summary>Gives the page's frame class.</summary>
    /// <returns>The frame class the IDE creates for the page.</returns>
    function GetFrameClass: TCustomFrameClass;
  public
    /// <summary>Takes the page over.  Its frame class must be a frame that implements <c>ITreePageComponent</c>,
    /// which is checked here, so a wrong page fails as it is registered, not when the dialog shows it.</summary>
    /// <param name="APage">The page; owned from here on, also when this raises.</param>
    /// <exception cref="EArgumentNilException">APage is nil.</exception>
    /// <exception cref="EArgumentException">The page's frame class is missing, is not a frame, or does not implement
    /// <c>ITreePageComponent</c>.</exception>
    constructor Create( APage: TTreePage );
    /// <summary>Frees the page.</summary>
    destructor Destroy; override;
    /// <summary>Remembers the frame the IDE made for this showing of the dialog, gives it the IDE's default font ( the
    /// dialog's own is larger, and clips the pages ), hands it the page's settings object
    /// and title, and loads it.</summary>
    /// <param name="AFrame">The frame the IDE created from <c>FrameClass</c>.</param>
    /// <exception cref="EInvalidCast">AFrame does not implement <c>ITreePageComponent</c>.</exception>
    /// <exception cref="Exception">Whatever the page's <c>LoadData</c> raises; the page is then not saved.</exception>
    procedure FrameCreated( const AFrame: TCustomFrame );
    /// <summary>When the page was shown and loaded, tells it it is no longer selected and, when the dialog was
    /// accepted, saves it; then forgets the frame, also when saving raises.</summary>
    /// <param name="AAccepted">Whether the dialog closed with OK.</param>
    /// <exception cref="Exception">Whatever the page's <c>SaveData</c> raises.</exception>
    procedure DialogClosed( const AAccepted: Boolean );
    /// <summary>Does what <see cref="DialogClosed"/> does, but gives back a failure instead of raising it: an exception that
    /// left the page's close event could keep the IDE from closing, and so saving, the pages after it.</summary>
    /// <param name="AAccepted">Whether the dialog closed with OK.</param>
    /// <returns>What went wrong, for the user, starting with the page's name; empty when all is well, or when the page
    /// cancelled its own save ( <c>EAbort</c> ).</returns>
    function DialogClosedReporting( const AAccepted: Boolean ): string;
    /// <summary>The page's name, as shown under DDevExtensions in the Options dialog's tree.</summary>
    /// <returns>The page's name.</returns>
    function Caption: string;
    /// <summary>The frame class the IDE creates for the page.</summary>
    property FrameClass: TCustomFrameClass read GetFrameClass;
    /// <summary>The frame of the dialog now open, or nil.</summary>
    property Frame: TCustomFrame read FFrame;
  end;

/// <summary>Gives every control below AParent that names the old design font, Tahoma, the default font's name instead: a
/// few forms and pages set it on a control of their own.</summary>
/// <param name="AParent">The control whose children, at every depth, are changed.</param>
/// <param name="AName">The default font's name.</param>
procedure UseDefaultFontName( const AParent: TWinControl; const AName: string );

implementation

uses
  Vcl.Graphics;

type
  /// <summary>Reaches the protected <c>ParentFont</c> and <c>Font</c> of a page's frame.</summary>
  TFrameAccess = class( TCustomFrame );
  /// <summary>Reaches the protected <c>Font</c> of a page's control.</summary>
  TControlAccess = class( TControl );

procedure UseDefaultFontName( const AParent: TWinControl; const AName: string );
begin
  for var I := 0 to AParent.ControlCount - 1 do
  begin
    var oControl    := AParent.Controls[ I ];
    if TControlAccess( oControl ).Font.Name = 'Tahoma' then
      TControlAccess( oControl ).Font.Name := AName;
    if oControl is TWinControl then
      UseDefaultFontName( TWinControl( oControl ), AName );
  end;
end;

{ TTreePageOptionsSlot }

constructor TTreePageOptionsSlot.Create( APage: TTreePage );
begin
  inherited Create;
  if ( APage = nil ) then
    raise EArgumentNilException.Create( 'TTreePageOptionsSlot needs a page' );
  FPage             := APage;
  if ( APage.ComponentClass = nil ) or not APage.ComponentClass.InheritsFrom( TCustomFrame ) or
    not Supports( APage.ComponentClass, ITreePageComponent ) then
    raise EArgumentException.CreateFmt( 'Options page "%s" is not a frame implementing ITreePageComponent',
      [ APage.Name ] );
end;

destructor TTreePageOptionsSlot.Destroy;
begin
  FPage.Free;
  inherited Destroy;
end;

function TTreePageOptionsSlot.Caption: string;
begin
  Result            := FPage.Name;
end;

function TTreePageOptionsSlot.GetFrameClass: TCustomFrameClass;
begin
  Result            := TCustomFrameClass( FPage.ComponentClass );
end;

procedure TTreePageOptionsSlot.FrameCreated( const AFrame: TCustomFrame );
begin
  FFrame            := AFrame;
  FLoadFailed       := False;
  var oPage         := AFrame as ITreePageComponent;
  // The IDE's Options dialog lends the frame its own, larger font, which clips the pages' fixed-width captions ( Key
  // Bindings, 2026-12-14 ); they were laid out in the IDE's default font, as DDevExtensions' own dialog ( TFormBase )
  // showed them, so they keep it
  TFrameAccess( AFrame ).ParentFont := False;
  TFrameAccess( AFrame ).Font.Name := UTF8ToString( DefFontData.Name );
  TFrameAccess( AFrame ).Font.Height := DefFontData.Height;
  UseDefaultFontName( AFrame, TFrameAccess( AFrame ).Font.Name );
  oPage.SetUserData( FPage.UserData );
  var oPageEx: ITreePageComponentEx;
  if Supports( AFrame, ITreePageComponentEx, oPageEx ) then
    oPageEx.SetTitle( FPage.Name );
  try
    oPage.LoadData;
    oPage.Selected;
  except
    FLoadFailed     := True; // shown, but never saved: see FLoadFailed
    raise;
  end;
end;

procedure TTreePageOptionsSlot.DialogClosed( const AAccepted: Boolean );
begin
  try
    if ( FFrame <> nil ) and not FLoadFailed then
    begin
      // Unselected pairs the Selected of FrameCreated whichever way the dialog closes; only OK saves
      var oPage     := FFrame as ITreePageComponent;
      oPage.Unselected;
      if AAccepted then
        oPage.SaveData;
    end;
  finally
    // The IDE frees the frame with the dialog: a later showing that never opens this page must not reach it
    FFrame          := nil;
    FLoadFailed     := False;
  end;
end;

function TTreePageOptionsSlot.DialogClosedReporting( const AAccepted: Boolean ): string;
begin
  Result            := '';
  try
    DialogClosed( AAccepted );
  except
    on EAbort do ; // the page cancelled its own save, and has said why if there is anything to say
    on E: Exception do
      // Every class, a fault of ours too: the pages after this one must be saved, and the user is told of each
      Result        := Format( '%s: %s ( %s )', [ Caption, E.Message, E.ClassName ] );
  end;
end;

end.
