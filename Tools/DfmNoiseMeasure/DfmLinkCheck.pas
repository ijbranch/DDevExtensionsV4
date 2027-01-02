{******************************************************************************}
{*                                                                            *}
{* DfmLinkCheck - checks the links between modules across a set of .dfm files *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The decisions of <c>DfmNoiseMeasure links</c>, on texts only ( the command reads the files ).  An index of
/// every module's <c>.dfm</c> answers whether a <c>Module.Component</c> link has a target; a form's links are
/// checked against it; and a link the DFM Link Guard's rule finds lost in a past save is classified by the
/// file as it is today.  RTL only.
/// </summary>
unit DfmLinkCheck;

interface

uses
  System.SysUtils, System.Generics.Collections, DfmLinkGuardCore;

type
  /// <summary>Why a link in today's file has no target.</summary>
  TDfmDanglingKind = (
    /// <summary>The module exists, but no <c>.dfm</c> with that root declares the component.</summary>
    dkComponentMissing,
    /// <summary>No <c>.dfm</c> in the index has that root name ( a module renamed or deleted ).</summary>
    dkModuleNotFound,
    /// <summary>Not found, but it may come from an ancestor form, which lists only what it changed: no fault known.</summary>
    dkCannotTell );

  /// <summary>A link in today's file whose target cannot be found.</summary>
  TDfmDanglingLink = record
    /// <summary>The component holding the link, as a dotted path from the root.</summary>
    Path: string;
    /// <summary>The property holding the link.</summary>
    PropName: string;
    /// <summary>The link, <c>Module.Component</c>.</summary>
    Value: string;
    /// <summary>Why it has no target.</summary>
    Kind: TDfmDanglingKind;
  end;

  /// <summary>What today's file says about a link a past save lost.</summary>
  TDfmLossToday = (
    /// <summary>The same property of the same component holds the link again.</summary>
    ltRestored,
    /// <summary>The link is not back on that property, but another property holds exactly that value ( moved ).</summary>
    ltValueElsewhere,
    /// <summary>The component that held the link is no longer in the file, under any parent.</summary>
    ltComponentGone,
    /// <summary>The file is no longer there ( or is binary ).</summary>
    ltFileGone,
    /// <summary>The component is there ( an inherited one perhaps not listed ), and the link is nowhere in the file: still lost.</summary>
    ltStillLost );

  /// <summary>
  /// The root names of a set of <c>.dfm</c> texts, each with the repository it came from, to answer whether a
  /// <c>Module.Component</c> link has a target.
  /// </summary>
  TDfmModuleIndex = class
  private type
    /// <summary>One module: what of its text answers a link.</summary>
    TModule = class
    private
      /// <summary>The repository its file belongs to.</summary>
      FRepo: string;
      /// <summary>Whether its root is <c>inherited</c>, so that its text does not name every component.</summary>
      FIsInherited: Boolean;
      /// <summary>The names of the components below its root, case-insensitive.</summary>
      FNames: TDictionary<string, Boolean>;
    public
      /// <summary>Creates a module without names.</summary>
      /// <param name="Repo">The repository its file belongs to.</param>
      /// <param name="IsInherited">Whether its root is <c>inherited</c>.</param>
      constructor Create( const Repo: string; IsInherited: Boolean );
      /// <summary>Frees the names.</summary>
      destructor Destroy; override;
    end;
  private
    /// <summary>Root name -> the modules with that root, case-insensitive.</summary>
    FModules: TObjectDictionary<string, TObjectList<TModule>>;
    /// <summary>Backing for <see cref="ModuleCount"/>.</summary>
    /// <returns>The number of distinct root names.</returns>
    function GetModuleCount: Integer;
  public
    /// <summary>Creates an empty index.</summary>
    constructor Create;
    /// <summary>Frees the index.</summary>
    destructor Destroy; override;
    /// <summary>Adds one module's text; a text with no root object is ignored.</summary>
    /// <param name="Repo">The repository ( or any group name ) the file belongs to.</param>
    /// <param name="DfmText">The <c>.dfm</c> text.</param>
    procedure Add( const Repo, DfmText: string );
    /// <summary>Whether any text in the index has this root name.</summary>
    /// <param name="ModuleName">The root name.</param>
    /// <returns>True when known.</returns>
    function IsKnownModule( const ModuleName: string ): Boolean;
    /// <summary>
    /// Whether a module of that root name has the component.  The modules of the link's own repository are
    /// asked when it has any of that name ( several applications each have a <c>MainForm</c> ); otherwise every
    /// repository's ( a shared data module ).  An inherited module that does not name it leaves it open: its ancestor may
    /// have it.
    /// </summary>
    /// <param name="Repo">The repository of the file holding the link.</param>
    /// <param name="ModuleName">The linked module's root name.</param>
    /// <param name="ComponentName">The linked component's name.</param>
    /// <returns>Present when one of the modules asked has it, else unknown when one is inherited, else gone.</returns>
    function TargetOf( const Repo, ModuleName, ComponentName: string ): TDfmLinkTarget;
    /// <summary>The number of distinct root names.</summary>
    property ModuleCount: Integer read GetModuleCount;
  end;

/// <summary>
/// Finds every link in a <c>.dfm</c> text to another module's component ( a value <c>Name.Name</c> whose first
/// name is not this form's root and not a component of this form, such as an embedded frame ) and returns the
/// ones whose target the index cannot find, those it cannot judge ( <c>dkCannotTell</c> ) among them.
/// </summary>
/// <param name="Index">Every module's text.</param>
/// <param name="Repo">The repository of this text.</param>
/// <param name="DfmText">The <c>.dfm</c> text.</param>
/// <param name="LinkCount">Set to the number of links to another module found, with or without a target.</param>
/// <returns>The links without a target; empty when all resolve.</returns>
function FindDanglingLinks( Index: TDfmModuleIndex; const Repo, DfmText: string; out LinkCount: Integer ): TArray<TDfmDanglingLink>;

/// <summary>Classifies a link a past save lost by the file as it is today.</summary>
/// <param name="Link">The lost link, as <c>FindLostModuleLinks</c> reported it.</param>
/// <param name="TodayText">Today's text of the same file; empty when the file is gone or binary.</param>
/// <returns>Its state today.</returns>
function LossToday( const Link: TDfmLostLink; const TodayText: string ): TDfmLossToday;

/// <summary>A short name for a state, as the CSV writes it.</summary>
/// <param name="State">The state.</param>
/// <returns>The name.</returns>
function LossTodayName( State: TDfmLossToday ): string;

/// <summary>A short name for a dangling kind, as the CSV writes it.</summary>
/// <param name="Kind">The kind.</param>
/// <returns>The name.</returns>
function DanglingKindName( Kind: TDfmDanglingKind ): string;

implementation

uses
  System.StrUtils, System.Generics.Defaults, gllDelphiDFMParser, gllDfmCompare;

/// <summary>
/// Finds the component that held a lost link: by its dotted path, or by its key when it is no longer there ( it moved to
/// another parent since ).  The root may have another name: a renamed form.
/// </summary>
/// <param name="Root">The document's root.</param>
/// <param name="Link">The lost link.</param>
/// <param name="IsThere">True when the component is in the form: found, or an <c>inherited</c> one the file leaves out because
/// nothing in it is changed, while the frame or the ancestor form it comes from is there.</param>
/// <returns>The component; nil when the file does not list it, or when its name does not tell which of several it is.</returns>
function FindHolder( Root: TDfmComponent; const Link: TDfmLostLink; out IsThere: Boolean ): TDfmComponent;
begin
  IsThere           := True;
  var aParts        := Link.Path.Split( [ '.' ] );
  Result            := Root;
  for var iI := 1 to High( aParts ) do
  begin
    Result          := Result.FindChild( aParts[ iI ] );
    if Result = nil then Break;
  end;
  if Result <> nil then Exit;

  var oIndex        := TDfmComponentIndex.Create( Root );
  try
    var rPlace      : TDfmComponentPlace;
    if oIndex.Find( Link.HolderKey, rPlace ) then Exit( rPlace.Component );
    var sFrameKey   := TDfmComponentIndex.FrameOf( Link.HolderKey );
    IsThere         := Link.IsHolderInherited and
      ( ( ( sFrameKey = '' ) and ( Root.ObjectKind = dokInherited ) ) or oIndex.Find( sFrameKey, rPlace ) );
  finally
    oIndex.Free;
  end;
end;

{ TDfmModuleIndex.TModule }

constructor TDfmModuleIndex.TModule.Create( const Repo: string; IsInherited: Boolean );
begin
  inherited Create;
  FRepo             := Repo;
  FIsInherited      := IsInherited;
  FNames            := TDictionary<string, Boolean>.Create( TIStringComparer.Ordinal );
end;

destructor TDfmModuleIndex.TModule.Destroy;
begin
  FNames.Free;
  inherited Destroy;
end;

{ TDfmModuleIndex }

constructor TDfmModuleIndex.Create;
begin
  inherited Create;
  FModules          := TObjectDictionary<string, TObjectList<TModule>>.Create( [ doOwnsValues ], TIStringComparer.Ordinal );
end;

destructor TDfmModuleIndex.Destroy;
begin
  FModules.Free;
  inherited Destroy;
end;

function TDfmModuleIndex.GetModuleCount: Integer;
begin
  Result            := FModules.Count;
end;

/// <summary>Adds the name of a component and of every descendant to a set.</summary>
/// <param name="Component">The component to walk.</param>
/// <param name="Names">The set, case-insensitive.</param>
procedure CollectNames( Component: TDfmComponent; Names: TDictionary<string, Boolean> );
begin
  if Component.Name <> '' then Names.AddOrSetValue( Component.Name, True );
  for var oChild in Component.Children do
    CollectNames( oChild, Names );
end;

procedure TDfmModuleIndex.Add( const Repo, DfmText: string );
begin
  var oDoc          := TDelphiDfmParser.Parse( DfmText );
  try
    if oDoc.Root.Name = '' then Exit; // a text with no object header
    var oList       : TObjectList<TModule>;
    if not FModules.TryGetValue( oDoc.Root.Name, oList ) then
    begin
      oList         := TObjectList<TModule>.Create( True );
      FModules.Add( oDoc.Root.Name, oList );
    end;
    var oModule     := TModule.Create( Repo, oDoc.Root.ObjectKind = dokInherited );
    oList.Add( oModule );
    for var oChild in oDoc.Root.Children do
      CollectNames( oChild, oModule.FNames );
  finally
    oDoc.Free;
  end;
end;

function TDfmModuleIndex.IsKnownModule( const ModuleName: string ): Boolean;
begin
  Result            := FModules.ContainsKey( ModuleName );
end;

function TDfmModuleIndex.TargetOf( const Repo, ModuleName, ComponentName: string ): TDfmLinkTarget;
begin
  Result            := ltGone;
  var oList         : TObjectList<TModule>;
  if not FModules.TryGetValue( ModuleName, oList ) then Exit;

  var bOwnRepo      := False;
  for var oModule in oList do
    bOwnRepo        := bOwnRepo or SameText( oModule.FRepo, Repo );
  for var oModule in oList do
  begin
    if bOwnRepo and not SameText( oModule.FRepo, Repo ) then Continue;
    if oModule.FNames.ContainsKey( ComponentName ) then Exit( ltPresent );
    if oModule.FIsInherited then Result := ltUnknown;
  end;
end;

function FindDanglingLinks( Index: TDfmModuleIndex; const Repo, DfmText: string; out LinkCount: Integer ): TArray<TDfmDanglingLink>;
var
  aResult           : TArray<TDfmDanglingLink>;
  iLinks            : Integer;
  dLocal            : TDictionary<string, Boolean>;
  sOwnRoot          : string;
  bInherited        : Boolean; // the ancestor's components are not in this text

  procedure AddDangling( const Path, PropName, Value: string; Kind: TDfmDanglingKind );
  begin
    var rLink       : TDfmDanglingLink;
    rLink.Path      := Path;
    rLink.PropName  := PropName;
    rLink.Value     := Value;
    rLink.Kind      := Kind;
    aResult         := aResult + [ rLink ];
  end;

  procedure CheckValue( const Path, PropName, Value: string );
  begin
    if not IsOtherModuleReference( Value ) then Exit;
    var iDot        := Pos( '.', Value );
    var sModule     := Copy( Value, 1, iDot - 1 );
    var sComponent  := Copy( Value, iDot + 1, MaxInt );
    // The form's own root: not a link to another module, but its component must still be in this form.
    if SameText( sModule, sOwnRoot ) then
    begin
      if dLocal.ContainsKey( sComponent ) then Exit;
      if bInherited then AddDangling( Path, PropName, Value, dkCannotTell )
      else AddDangling( Path, PropName, Value, dkComponentMissing );
      Exit;
    end;
    // One of the form's own components ( an embedded frame ): not a link to another module.
    if dLocal.ContainsKey( sModule ) then Exit;
    Inc( iLinks );
    if not Index.IsKnownModule( sModule ) then
    begin
      // In an inherited form the name may be a frame its ancestor holds
      if bInherited then AddDangling( Path, PropName, Value, dkCannotTell )
      else AddDangling( Path, PropName, Value, dkModuleNotFound );
      Exit;
    end;
    case Index.TargetOf( Repo, sModule, sComponent ) of // ltPresent: nothing to report
      ltGone: AddDangling( Path, PropName, Value, dkComponentMissing );
      ltUnknown: AddDangling( Path, PropName, Value, dkCannotTell );
    end;
  end;

  procedure Walk( Component: TDfmComponent; const Path: string );
  begin
    for var oProp in Component.Properties do
    begin
      CheckValue( Path, oProp.Name, Trim( oProp.RawValue ) );
      // A collection's items hold links too ( a grid column's list source ), named Collection.Property as in LossToday
      for var rInner in InnerAssignments( oProp.RawValue ) do
        CheckValue( Path, oProp.Name + '.' + rInner.Key, rInner.Value );
    end;
    for var oChild in Component.Children do
      Walk( oChild, Path + '.' + IfThen( oChild.Name <> '', oChild.Name, oChild.TypeName ) );
  end;

begin
  aResult           := nil;
  iLinks            := 0;
  var oDoc          := TDelphiDfmParser.Parse( DfmText );
  dLocal            := TDictionary<string, Boolean>.Create( TIStringComparer.Ordinal );
  try
    // The parser always gives a root; for a text with no object header it is empty, and has no properties.
    sOwnRoot        := oDoc.Root.Name;
    bInherited      := oDoc.Root.ObjectKind = dokInherited;
    for var oChild in oDoc.Root.Children do
      CollectNames( oChild, dLocal );
    Walk( oDoc.Root, oDoc.Root.Name );
  finally
    dLocal.Free;
    oDoc.Free;
  end;
  LinkCount         := iLinks;
  Result            := aResult;
end;

/// <summary>
/// Whether a component or any descendant has a property, or a collection item property, whose trimmed value is exactly
/// this one ( any case ).
/// </summary>
/// <param name="Component">The component to walk.</param>
/// <param name="Value">The value.</param>
/// <returns>True when found.</returns>
function HoldsValue( Component: TDfmComponent; const Value: string ): Boolean;
begin
  for var oProp in Component.Properties do
  begin
    if SameText( Trim( oProp.RawValue ), Value ) then Exit( True );
    for var rInner in InnerAssignments( oProp.RawValue ) do
      if SameText( rInner.Value, Value ) then Exit( True );
  end;
  for var oChild in Component.Children do
    if HoldsValue( oChild, Value ) then Exit( True );
  Result            := False;
end;

function LossToday( const Link: TDfmLostLink; const TodayText: string ): TDfmLossToday;
begin
  if TodayText = '' then Exit( ltFileGone );
  var oDoc          := TDelphiDfmParser.Parse( TodayText );
  try
    var bIsThere    : Boolean;
    var oComponent  := FindHolder( oDoc.Root, Link, bIsThere );
    if not bIsThere then Exit( ltComponentGone );
    var oProp       : TDfmProperty := nil;
    if oComponent <> nil then oProp := oComponent.FindProperty( Link.PropName );
    if ( oProp <> nil ) and SameText( Trim( oProp.RawValue ), Link.Value ) then Exit( ltRestored );
    // A link inside a collection item ( PropName Collection.Property ): restored when an item holds it again.  Both
    // parts may be dotted ( TableView.Columns, Field.DataSource ), so every split is tried.
    if ( oComponent <> nil ) and ( oProp = nil ) then
      for var iDot := 2 to Length( Link.PropName ) - 1 do
      begin
        if Link.PropName[ iDot ] <> '.' then Continue;
        var oCollection := oComponent.FindProperty( Copy( Link.PropName, 1, iDot - 1 ) );
        if oCollection = nil then Continue;
        for var rInner in InnerAssignments( oCollection.RawValue ) do
          if SameText( rInner.Key, Copy( Link.PropName, iDot + 1, MaxInt ) ) and SameText( rInner.Value, Link.Value ) then
            Exit( ltRestored );
      end;
    // Exactly that value on another property or component: text inside a caption, or the start of a longer
    // name, is not the link.
    if HoldsValue( oDoc.Root, Link.Value ) then Exit( ltValueElsewhere );
    Result          := ltStillLost;
  finally
    oDoc.Free;
  end;
end;

function LossTodayName( State: TDfmLossToday ): string;
const
  CNames: array[ TDfmLossToday ] of string = ( 'restored', 'value elsewhere in file', 'component gone', 'file gone', 'STILL LOST' );
begin
  Result            := CNames[ State ];
end;

function DanglingKindName( Kind: TDfmDanglingKind ): string;
const
  CNames: array[ TDfmDanglingKind ] of string = ( 'COMPONENT MISSING', 'MODULE NOT FOUND', 'CANNOT TELL' );
begin
  Result            := CNames[ Kind ];
end;

end.
