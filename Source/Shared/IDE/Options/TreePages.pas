{******************************************************************************}
{*                                                                            *}
{* (C) 2005-2009 Andreas Hausladen                                            *}
{*                                                                            *}
{* Taken out of FrmTreePages ( 2026, Ian Branch, Claude code ) when the       *}
{* pages moved to the IDE's Options dialog and the dialog was retired.       *}
{*                                                                            *}
{******************************************************************************}

unit TreePages;

/// <summary>
/// The options-page contract: <c>ITreePageComponent</c>, which every DDevExtensions page frame implements, and
/// <c>TTreePage</c>, which names a page, its frame class and its settings object.  <c>DDevExtOptionsPages</c> shows
/// the pages in the IDE's Options dialog.  Free of <c>ToolsAPI</c>, so it can be tested.
/// </summary>

interface

uses
  System.Contnrs, System.SysUtils, System.Classes;

type
  /// <summary>Implemented by every options page so the environment-options dialog can load/save the corresponding personality option.</summary>
  ITreePageComponent = interface
    [ '{353613EA-B5BF-43BC-A7D0-0AADD9388A03}' ]
    /// <summary>Loads the personality options into the dialog controls.</summary>
    procedure LoadData;
    /// <summary>Stores the data from the dialog controls into the personality options.</summary>
    procedure SaveData;

    /// <summary>Called when this page becomes selected in the tree.</summary>
    procedure Selected;
    /// <summary>Called when this page is no longer selected.</summary>
    procedure Unselected;

    /// <summary>Receives the UserData parameter that was supplied when the page was registered.</summary>
    /// <param name="UserData">The object given to TTreePage.Create; may be nil.</param>
    procedure SetUserData( UserData: TObject );
  end;

  /// <summary>Optional second interface that allows a page to display its caption.</summary>
  ITreePageComponentEx = interface
    [ '{9260B5AB-8021-4208-9EEF-B3BD24C3AF9B}' ]
    /// <summary>Receives the page caption so the implementor can display it.</summary>
    /// <param name="ACaption">Caption of the page's node in the tree.</param>
    procedure SetTitle( const ACaption: string );
  end;

  /// <summary>Definition of a single page in the options tree: name, component class and optional user data.</summary>
  TTreePage = class( TObject )
  private
    /// <summary>Owned list of child pages.</summary>
    FItems: TObjectList;
    /// <summary>Parent page in the tree; nil at the root.</summary>
    FParent: TTreePage;
    /// <summary>Display name shown in the TreeView.</summary>
    FName: string;
    /// <summary>Component class instantiated when the page is selected.</summary>
    FComponentClass: TComponentClass;
    /// <summary>Caller-supplied object handed to the page's SetUserData.</summary>
    FUserData: TObject;
    /// <summary>Returns the number of child pages.</summary>
    /// <returns>Number of child pages.</returns>
    function GetCount: Integer;
    /// <summary>Returns the child page at Index.</summary>
    /// <param name="Index">Zero-based child index.</param>
    /// <returns>The child page at Index.</returns>
    function GetItem( Index: Integer ): TTreePage;
  public
    /// <summary>Initialises the page; AComponentClass must implement ITreePageComponent or be nil for grouping nodes.</summary>
    /// <exception cref="ETreePageError">Raised when AComponentClass does not implement ITreePageComponent.</exception>
    /// <param name="AName">Caption shown in the tree.</param>
    /// <param name="AComponentClass">Page component class, created when the page is first selected; nil for a grouping node.</param>
    /// <param name="AUserData">Object handed to the page through ITreePageComponent.SetUserData; not owned.</param>
    constructor Create( const AName: string; AComponentClass: TComponentClass; AUserData: TObject = nil );
    /// <summary>Detaches from the parent and frees every child page.</summary>
    destructor Destroy; override;

    /// <summary>Appends Page as a child and assumes ownership.</summary>
    /// <param name="Page">Child page; must not be nil.  This page takes ownership.</param>
    procedure Add( Page: TTreePage );
    /// <summary>Removes the child page at Index.</summary>
    /// <param name="Index">Zero-based index of the child page to remove and free.</param>
    procedure Delete( Index: Integer );
    /// <summary>Removes every child page.</summary>
    procedure Clear;

    /// <summary>Parent page (nil at the root).</summary>
    property Parent: TTreePage read FParent;
    /// <summary>Number of child pages.</summary>
    property Count: Integer read GetCount;
    /// <summary>Indexed accessor for child pages.</summary>
    property Items[ Index: Integer ]: TTreePage read GetItem; default;

    /// <summary>Caller-supplied user data.</summary>
    property UserData: TObject read FUserData;
    /// <summary>Display name shown in the tree.</summary>
    property Name: string read FName;
    /// <summary>Component class instantiated when the page is selected.</summary>
    property ComponentClass: TComponentClass read FComponentClass;
  end;

  /// <summary>Raised when a TTreePage is constructed with a TComponentClass that does not implement ITreePageComponent.</summary>
  ETreePageError = class( Exception );

implementation

uses
  System.Types;

resourcestring
  RsTreePageError   = 'TreePage does not support the ITreePageComponent interface.';

  { TTreePage }

constructor TTreePage.Create( const AName: string; AComponentClass: TComponentClass; AUserData: TObject );
begin
  inherited Create;
  if ( AComponentClass <> nil ) and not Supports( AComponentClass, ITreePageComponent ) then
    raise ETreePageError.CreateFmt( RsTreePageError, [ AComponentClass.ClassName ] );
  FName             := AName;
  FComponentClass   := AComponentClass;
  FUserData         := AUserData;
  FItems            := TObjectList.Create;
end;

destructor TTreePage.Destroy;
begin
  if Parent <> nil then
    Parent.FItems.Extract( Self );
  FItems.Free;
  inherited Destroy;
end;

procedure TTreePage.Add( Page: TTreePage );
begin
  Assert( Page <> nil, 'TreePage must not be nil' );
  Page.FParent      := Self;
  FItems.Add( Page );
end;

function TTreePage.GetCount: Integer;
begin
  Result            := FItems.Count;
end;

function TTreePage.GetItem( Index: Integer ): TTreePage;
begin
  Result            := TTreePage( FItems[ Index ] );
end;

procedure TTreePage.Delete( Index: Integer );
begin
  FItems.Delete( Index );
end;

procedure TTreePage.Clear;
begin
  FItems.Clear;
end;

end.
