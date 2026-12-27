{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit GalleryItem;

/// <summary>An item of ours under File > New > Other: the wizard object the IDE holds and its registration, for each
/// feature that has one ( the Code Template Wizard and the Debug Visualizer Wizard ).  The feature says what the item is
/// called and what it opens; how it is registered, taken out and let go of when the IDE drops it is here.</summary>

interface

uses
  System.SysUtils, ToolsAPI, IndexedLifetime;

type
  /// <summary>What a gallery item is called and where it is shown.</summary>
  TGalleryItemDetails = record
    /// <summary>The unique identifier, such as <c>DDevExtensions.CodeTemplateWizard</c>.</summary>
    Id: string;
    /// <summary>The caption.</summary>
    Name: string;
    /// <summary>A sentence saying what it makes.</summary>
    Comment: string;
    /// <summary>The gallery page, which the category replaces.</summary>
    Page: string;
    /// <summary>The personality it shows under.</summary>
    Personality: string;
    /// <summary>The gallery categories to look for, the first one the IDE has being used.</summary>
    Categories: TArray<string>;
  end;

  /// <summary>A gallery item's registration with the IDE, held by its feature.</summary>
  TGalleryItem      = class
  private
    /// <summary>The registration by its index; nil when none.</summary>
    FLifetime: TIndexedLifetime;
    /// <summary>The wizard object, to detach it before its registration is released; nil when none.  Not owned:
    /// <c>FLifetime</c> and the IDE hold it.</summary>
    FWizard: TObject;
    /// <summary>The IDE dropped the item itself: lets go of the registration without removing it again.</summary>
    procedure Dropped;
    /// <summary>Detaches the item and takes it out, if it is there.</summary>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing it; it is let go of all the same.
    /// </exception>
    procedure Unregister;
  public
    /// <summary>Registers an item.</summary>
    /// <param name="AFeature">The feature's name, for the error messages.</param>
    /// <param name="ADetails">What the item is called and where it is shown.</param>
    /// <param name="AOnExecute">Opens the feature's wizard; never called once the item is taken out, although the IDE may
    /// still hold it.</param>
    /// <exception cref="System.SysUtils.ENotSupportedException">The IDE has no wizard services.</exception>
    /// <exception cref="System.SysUtils.EInvalidOpException">The IDE refused the item.</exception>
    constructor Create( const AFeature: string; const ADetails: TGalleryItemDetails; const AOnExecute: TProc );
    /// <summary>Takes the item out if that was not done.</summary>
    destructor Destroy; override;
    /// <summary>Takes an item out and frees it, setting the variable to nil first.  Use it in place of <c>Free</c>.
    /// </summary>
    /// <param name="AItem">The variable holding the item; nil is accepted and does nothing.</param>
    /// <exception cref="System.SysUtils.Exception">Whatever the IDE raises removing it; it is freed all the same.
    /// </exception>
    class procedure ReleaseAndNil( var AItem: TGalleryItem ); static;
  end;

implementation

type
  /// <summary>The wizard object the IDE holds.  It holds what to call, not the feature, so a call after the feature is
  /// gone does nothing.  It shows the IDE's default icon: XE Plus Pack's icon resources are not carried.</summary>
  TGalleryWizard    = class( TNotifierObject, IOTAWizard, IOTARepositoryWizard, IOTARepositoryWizard60,
    IOTARepositoryWizard80, IOTAProjectWizard )
  private
    /// <summary>The registration, told when the IDE drops the item; nil once detached.</summary>
    FOwner: TGalleryItem;
    /// <summary>What the item is called and where it is shown.</summary>
    FDetails: TGalleryItemDetails;
    /// <summary>Opens the feature's wizard; nil once detached.</summary>
    FOnExecute: TProc;
  public
    /// <summary>Creates the object.</summary>
    /// <param name="AOwner">The registration.</param>
    /// <param name="ADetails">What the item is called and where it is shown.</param>
    /// <param name="AOnExecute">Opens the feature's wizard.</param>
    constructor Create( const AOwner: TGalleryItem; const ADetails: TGalleryItemDetails; const AOnExecute: TProc );
    /// <summary>Stops calling the feature, before the registration is released.</summary>
    procedure Detach;
    /// <summary>The IDE dropped the item: tells the registration.</summary>
    procedure Destroyed;
    /// <summary>The item's unique identifier.</summary>
    /// <returns>The identifier.</returns>
    function GetIDString: string;
    /// <summary>The item's caption.</summary>
    /// <returns>The caption.</returns>
    function GetName: string;
    /// <summary>The menu state, which a gallery item does not use.</summary>
    /// <returns>Empty.</returns>
    function GetState: TWizardState;
    /// <summary>Opens the feature's wizard; nothing once detached.</summary>
    procedure Execute;
    /// <summary>The item's author.</summary>
    /// <returns><c>DDevExtensions</c>.</returns>
    function GetAuthor: string;
    /// <summary>The item's description.</summary>
    /// <returns>A sentence saying what it makes.</returns>
    function GetComment: string;
    /// <summary>The gallery page, which the category replaces.</summary>
    /// <returns>The page.</returns>
    function GetPage: string;
    /// <summary>The gallery icon.</summary>
    /// <returns>0: the IDE's default.</returns>
    function GetGlyph: THandle;
    /// <summary>The designer the item applies to.</summary>
    /// <returns>Any.</returns>
    function GetDesigner: string;
    /// <summary>The gallery category.</summary>
    /// <returns>The first of the item's categories the IDE has; nil when it has none ( the IDE then files it itself ).
    /// </returns>
    function GetGalleryCategory: IOTAGalleryCategory;
    /// <summary>The personality the item shows under.</summary>
    /// <returns>The personality.</returns>
    function GetPersonality: string;
  end;

{ TGalleryItem }

constructor TGalleryItem.Create( const AFeature: string; const ADetails: TGalleryItemDetails; const AOnExecute: TProc );
var
  intfWizards       : IOTAWizardServices;
begin

  inherited Create;
  if not Supports( BorlandIDEServices, IOTAWizardServices, intfWizards ) then
    raise ENotSupportedException.Create( AFeature + ': the IDE has no wizard services' );

  var oWizard       := TGalleryWizard.Create( Self, ADetails, AOnExecute );
  var intfWizard    : IOTAWizard := oWizard;
  var iIndex        := intfWizards.AddWizard( intfWizard );
  if iIndex < 0 then
    raise EInvalidOpException.Create( AFeature + ': the IDE refused the gallery item' );

  // The service is looked up again when removing, not held from here
  FLifetime         := TIndexedLifetime.Create( intfWizard, iIndex,
    procedure( const AIndex: Integer )
    begin
      ( BorlandIDEServices as IOTAWizardServices ).RemoveWizard( AIndex );
    end );
  FWizard           := oWizard;

end;

destructor TGalleryItem.Destroy;
begin

  Unregister;
  inherited Destroy;

end;

procedure TGalleryItem.Dropped;
begin

  FWizard           := nil;
  if FLifetime <> nil then FLifetime.Abandon;

end;

procedure TGalleryItem.Unregister;
begin

  if FWizard <> nil then TGalleryWizard( FWizard ).Detach;
  FWizard           := nil;
  TIndexedLifetime.ReleaseAndNil( FLifetime );

end;

class procedure TGalleryItem.ReleaseAndNil( var AItem: TGalleryItem );
begin

  var oItem         := AItem;
  AItem             := nil;
  if oItem = nil then Exit;
  try
    oItem.Unregister;
  finally
    // Everything is let go of, so the destructor asks the IDE nothing and cannot raise
    oItem.Free;
  end;

end;

{ TGalleryWizard }

constructor TGalleryWizard.Create( const AOwner: TGalleryItem; const ADetails: TGalleryItemDetails;
  const AOnExecute: TProc );
begin

  inherited Create;
  FOwner            := AOwner;
  FDetails          := ADetails;
  FOnExecute        := AOnExecute;

end;

procedure TGalleryWizard.Detach;
begin

  FOwner            := nil;
  FOnExecute        := nil;

end;

procedure TGalleryWizard.Destroyed;
begin

  // Last statement: telling the registration can let go of the last reference to this object
  var oOwner        := FOwner;
  Detach;
  if oOwner <> nil then oOwner.Dropped;

end;

function TGalleryWizard.GetIDString: string;
begin

  Result            := FDetails.Id;

end;

function TGalleryWizard.GetName: string;
begin

  Result            := FDetails.Name;

end;

function TGalleryWizard.GetState: TWizardState;
begin

  Result            := [ ];

end;

procedure TGalleryWizard.Execute;
begin

  // A local copy: the feature can be shut down, and this object detached, while its wizard is open
  var pExecute      := FOnExecute;
  if Assigned( pExecute ) then pExecute( );

end;

function TGalleryWizard.GetAuthor: string;
begin

  Result            := 'DDevExtensions';

end;

function TGalleryWizard.GetComment: string;
begin

  Result            := FDetails.Comment;

end;

function TGalleryWizard.GetPage: string;
begin

  Result            := FDetails.Page;

end;

function TGalleryWizard.GetGlyph: THandle;
begin

  Result            := 0;

end;

function TGalleryWizard.GetDesigner: string;
begin

  Result            := dAny;

end;

function TGalleryWizard.GetGalleryCategory: IOTAGalleryCategory;
var
  intfManager       : IOTAGalleryCategoryManager;
begin

  Result            := nil;
  if not Supports( BorlandIDEServices, IOTAGalleryCategoryManager, intfManager ) then Exit;
  for var sCategory in FDetails.Categories do
  begin
    Result          := intfManager.FindCategory( sCategory );
    if Result <> nil then Exit;
  end;

end;

function TGalleryWizard.GetPersonality: string;
begin

  Result            := FDetails.Personality;

end;

end.
