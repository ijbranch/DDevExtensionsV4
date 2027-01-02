{******************************************************************************}
{*                                                                            *}
{* gllDfmCompare - compares two texts of one .dfm, component by component    *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Compares two texts of one <c>.dfm</c> ( before and after a save ) component by component and
/// sorts every difference into a category: the noise the IDE is known to write ( <c>Explicit*</c>,
/// <c>PixelsPerInch</c>, <c>TextHeight</c>, <c>DesignSize</c>, shifted <c>[n]</c> indexes,
/// reordering ), links the IDE drops ( image lists, components of other modules ) and everything
/// else.  Also proves the DFM parser round-trips a file byte for byte.  Pure RTL plus
/// <c>gllDelphiDFMParser</c>, so the DUnitX suite tests it directly.
/// </summary>
/// <remarks>
/// Built to measure, before any design work, how much DFM noise our cleaners still leave behind
/// ( recommendation of 2026-11-28, after reviewing Cesar Romero's delphi-dfm-noise-filter ).  Used by
/// <c>Tools\DfmNoiseMeasure</c> and by the DFM Link Guard in the DDevExtensions DLL.
/// </remarks>
unit gllDfmCompare;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections, gllDelphiDFMParser;

type
  /// <summary>Raised when a text cannot be compared because it has no root object.</summary>
  EDfmCompareError = class( Exception );

  /// <summary>What kind of difference one change is.</summary>
  TDfmChangeKind = (
    dckPropertyAdded, //< The property is only in the new text.
    dckPropertyRemoved, //< The property is only in the old text.
    dckPropertyChanged, //< The property is in both, with different values.
    dckComponentAdded, //< The component is only in the new text.
    dckComponentRemoved, //< The component is only in the old text.
    dckComponentMoved, //< The component is in both, under another parent; the values are its old and its new path.
    dckTypeChanged, //< The component's class or keyword changed.
    dckOrderIndexChanged, //< The <c>[n]</c> index of an inherited component changed.
    dckChildrenReordered, //< The same child components, in another order.
    dckPropertiesReordered //< The same properties, in another order.
    );

  /// <summary>The category a change is counted under.</summary>
  TDfmNoiseCategory = (
    ncExplicit, //< <c>ExplicitLeft/Top/Width/Height</c>.
    ncPixelsPerInch, //< <c>PixelsPerInch</c>.
    ncTextHeight, //< <c>TextHeight</c>.
    ncDesignSize, //< <c>DesignSize</c>.
    ncOrderIndex, //< A shifted <c>[n]</c> index.
    ncChildOrder, //< Child components reordered.
    ncPropertyOrder, //< Properties reordered.
    ncModuleLinkLost, //< A link to a component of another module ( <c>Module.Name</c> ) removed, or replaced by <c>nil</c>.
    ncImageLinkLost, //< An <c>Images</c>, <c>ImageIndex</c> or <c>ImageName</c> property removed.
    ncGeometry, //< <c>Left</c>, <c>Top</c>, <c>Width</c>, <c>Height</c>, <c>ClientWidth</c> or <c>ClientHeight</c> changed.
    ncFont, //< A <c>Font.*</c> property added, removed or changed.
    ncComponent, //< A component added, removed, moved to another parent or retyped: an edit, not noise.
    ncOther //< Anything else.
    );

  /// <summary>One difference between the old and the new text of a DFM.</summary>
  TDfmChange = record
    /// <summary>Dotted component path, the root's name first ( <c>Form1.Panel1.Button1</c> ).</summary>
    Path: string;
    /// <summary>Property name; empty for a component-level change.</summary>
    PropName: string;
    /// <summary>What changed.</summary>
    Kind: TDfmChangeKind;
    /// <summary>Old raw value ( or old header detail ); empty when there was none.</summary>
    OldValue: string;
    /// <summary>New raw value ( or new header detail ); empty when there is none.</summary>
    NewValue: string;
    /// <summary>The category it is counted under.</summary>
    Category: TDfmNoiseCategory;
    /// <summary>For a property removed or changed: the key of the old component in <c>TDfmComponentIndex</c>; empty for the root.</summary>
    HolderKey: string;
    /// <summary>For a property removed or changed: whether the old text wrote the component as <c>inherited</c>, so that a text
    /// without it says only that nothing is changed in it.</summary>
    IsHolderInherited: Boolean;
  end;

  /// <summary>One component of a tree and where it is.</summary>
  TDfmComponentPlace = record
    /// <summary>The component; the tree owns it.</summary>
    Component: TDfmComponent;
    /// <summary>Its dotted path, the root's name first ( <c>Form1.Panel1.Button1</c> ).</summary>
    Path: string;
  end;

  /// <summary>
  /// The named components below a root, found by name whatever their parent.  A name is unique within its owner, so the key
  /// of a component inside an embedded frame ( <c>inline</c> ) holds the frame's name: a form and its frames can each have a
  /// <c>Panel1</c>.  A name the key cannot tell apart ( an inherited form writes its ancestor's frames as
  /// <c>inherited</c>, like any component ) is never found.
  /// </summary>
  TDfmComponentIndex = class
  private
    /// <summary>Key -> place, case-insensitive; the component is nil for a key that occurs twice.</summary>
    FPlaces: TDictionary<string, TDfmComponentPlace>;
    /// <summary>Component -> its key; an unnamed one has none.</summary>
    FKeys: TDictionary<TDfmComponent, string>;
    /// <summary>Adds the components below one.</summary>
    /// <param name="Parent">The component whose children are added, with everything below them.</param>
    /// <param name="Path">Its path.</param>
    /// <param name="FrameKey">The key of the frame that holds the children; empty for the form itself.</param>
    procedure AddChildren( Parent: TDfmComponent; const Path, FrameKey: string );
  public
    /// <summary>Indexes a tree, which must outlive the index.</summary>
    /// <param name="Root">Its root, itself not in the index.</param>
    constructor Create( Root: TDfmComponent );
    /// <summary>Frees the index, not the tree.</summary>
    destructor Destroy; override;
    /// <summary>The key of a component by its name.</summary>
    /// <param name="FrameKey">The key of the frame that holds it; empty for the form itself.</param>
    /// <param name="Name">The component's name.</param>
    /// <returns>The key.</returns>
    class function KeyIn( const FrameKey, Name: string ): string; static;
    /// <summary>The key of the frame that holds a component.</summary>
    /// <param name="Key">The component's key.</param>
    /// <returns>The frame's key; empty for a component of the form itself.</returns>
    class function FrameOf( const Key: string ): string; static;
    /// <summary>The key of a component of this tree.</summary>
    /// <param name="Component">The component.</param>
    /// <returns>Its key; empty for an unnamed one and for the root.</returns>
    function KeyOf( Component: TDfmComponent ): string;
    /// <summary>Finds a component by its key.</summary>
    /// <param name="Key">The key, of this tree or of another version of it.</param>
    /// <param name="Place">Receives the component and its path; the component is nil when not found.</param>
    /// <returns>True when exactly one component has the key.</returns>
    function Find( const Key: string; out Place: TDfmComponentPlace ): Boolean;
  end;

/// <summary>Compares the old and the new text of one DFM.</summary>
/// <param name="OldText">The text before the save.</param>
/// <param name="NewText">The text after the save.</param>
/// <returns>Every difference, classified; empty when the two parse to the same tree.</returns>
/// <exception cref="EDfmCompareError">Either text has no root object ( empty, or not a text DFM ).</exception>
function CompareDfmText( const OldText, NewText: string ): TArray<TDfmChange>;

/// <summary>Classifies one change by its kind, property name and values.</summary>
/// <param name="Change">The change; its <c>Category</c> is ignored.</param>
/// <returns>The category to count it under.</returns>
function ClassifyChange( const Change: TDfmChange ): TDfmNoiseCategory;

/// <summary>Whether a category is noise the IDE writes on its own, never a user's edit.</summary>
/// <param name="Category">The category.</param>
/// <returns>True for <c>Explicit*</c>, <c>PixelsPerInch</c>, <c>TextHeight</c>, <c>DesignSize</c>, <c>[n]</c> shifts and reordering.</returns>
function IsKnownIdeNoise( Category: TDfmNoiseCategory ): Boolean;

/// <summary>A short display name for a category.</summary>
/// <param name="Category">The category.</param>
/// <returns>The name used in reports.</returns>
/// <exception cref="EInvalidOpException">A value no branch handles: a fault in the plug-in itself.</exception>
function CategoryName( Category: TDfmNoiseCategory ): string;

/// <summary>A short display name for a change kind.</summary>
/// <param name="Kind">The kind.</param>
/// <returns>The name used in reports.</returns>
/// <exception cref="EInvalidOpException">A value no branch handles: a fault in the plug-in itself.</exception>
function ChangeKindName( Kind: TDfmChangeKind ): string;

/// <summary>Whether a raw value is an unquoted reference to a component of another module.</summary>
/// <param name="RawValue">The raw value text.</param>
/// <returns>True for <c>Module.Component</c>: two identifiers joined by one dot, nothing else.</returns>
function IsOtherModuleReference( const RawValue: string ): Boolean;

/// <summary>
/// The <c>Name = Value</c> lines inside a multi-line raw value ( a collection's items, a nested list ), each as
/// name and trimmed value.  A single-line value has none, and a line that is not an assignment ( <c>item</c>,
/// <c>end&gt;</c>, a quoted string ) is skipped.
/// </summary>
/// <param name="RawValue">The raw value text.</param>
/// <returns>The assignments, in text order.</returns>
function InnerAssignments( const RawValue: string ): TArray<TPair<string, string>>;

/// <summary>Whether file bytes are a binary DFM resource rather than text.</summary>
/// <param name="Bytes">The file's bytes.</param>
/// <returns>True when they start with <c>TPF0</c> or the resource header <c>$FF $0A</c>.</returns>
function IsBinaryDfm( const Bytes: TBytes ): Boolean;

/// <summary>
/// Decodes file bytes one byte per character ( ISO-8859-1 ), so ANSI and UTF-8 files alike come
/// back to the very same bytes through <see cref="DfmTextToBytes"/>; the DFM structure is ASCII.
/// A name outside ASCII does not read as it is written: to compare names, use <c>DfmLinkGuardCore.LinkTextOf</c>.
/// </summary>
/// <param name="Bytes">The file's bytes.</param>
/// <returns>The text, one character per byte.</returns>
function DfmBytesToLatin1( const Bytes: TBytes ): string;

/// <summary>
/// Reads a <c>.dfm</c> file's bytes without a UTF-8 byte order mark, which <see cref="DfmBytesToLatin1"/> would keep
/// as three characters before <c>object</c>, so the file would not parse and its root would have no name.
/// </summary>
/// <param name="FileName">The file.</param>
/// <returns>The bytes.</returns>
/// <exception cref="EFOpenError">The file cannot be opened ( missing, locked or not allowed ).</exception>
/// <exception cref="EInOutError">The file cannot be read.</exception>
function ReadDfmFile( const FileName: string ): TBytes;

/// <summary>Encodes text made by <see cref="DfmBytesToLatin1"/> back to the original bytes.</summary>
/// <param name="Text">The text.</param>
/// <returns>The bytes, one per character.</returns>
function DfmTextToBytes( const Text: string ): TBytes;

/// <summary>Parses and re-serialises a text DFM and reports whether the bytes come back unchanged.</summary>
/// <param name="Bytes">The file's bytes ( a text DFM ).</param>
/// <param name="FirstDifference">
/// On a mismatch, the 1-based line number and both versions of the first line that differs;
/// empty when the bytes match.
/// </param>
/// <returns>True when serialising the parsed text gives exactly the original bytes.</returns>
function RoundTripsExactly( const Bytes: TBytes; out FirstDifference: string ): Boolean;

implementation

uses
  System.StrUtils, System.IOUtils, System.Generics.Defaults;

const
  /// <summary>The <c>Explicit*</c> properties the VCL writes to remember a control's undocked bounds.</summary>
  CExplicitProps: array[ 0..3 ] of string = ( 'ExplicitLeft', 'ExplicitTop', 'ExplicitWidth', 'ExplicitHeight' );
  /// <summary>Bounds properties: changed by a user's move, and also by DPI scaling.</summary>
  CGeometryProps: array[ 0..5 ] of string = ( 'Left', 'Top', 'Width', 'Height', 'ClientWidth', 'ClientHeight' );

var
  /// <summary>ISO-8859-1, one byte per character in both directions; created at start-up, freed at shut-down.</summary>
  GLatin1: TEncoding;

function CategoryName( Category: TDfmNoiseCategory ): string;
begin
  case Category of
    ncExplicit: Result := 'Explicit*';
    ncPixelsPerInch: Result := 'PixelsPerInch';
    ncTextHeight: Result := 'TextHeight';
    ncDesignSize: Result := 'DesignSize';
    ncOrderIndex: Result := '[n] index shift';
    ncChildOrder: Result := 'Child order';
    ncPropertyOrder: Result := 'Property order';
    ncModuleLinkLost: Result := 'Other-module link removed';
    ncImageLinkLost: Result := 'Image link removed';
    ncGeometry: Result := 'Geometry';
    ncFont: Result := 'Font';
    ncComponent: Result := 'Component added/removed/retyped';
    ncOther: Result := 'Other';
  else
    raise EInvalidOpException.CreateFmt( 'CategoryName: category %d', [ Ord( Category ) ] );
  end;
end;

function ChangeKindName( Kind: TDfmChangeKind ): string;
begin
  case Kind of
    dckPropertyAdded: Result := 'added';
    dckPropertyRemoved: Result := 'removed';
    dckPropertyChanged: Result := 'changed';
    dckComponentAdded: Result := 'component added';
    dckComponentRemoved: Result := 'component removed';
    dckComponentMoved: Result := 'component moved';
    dckTypeChanged: Result := 'type changed';
    dckOrderIndexChanged: Result := 'index changed';
    dckChildrenReordered: Result := 'children reordered';
    dckPropertiesReordered: Result := 'properties reordered';
  else
    raise EInvalidOpException.CreateFmt( 'ChangeKindName: kind %d', [ Ord( Kind ) ] );
  end;
end;

function IsKnownIdeNoise( Category: TDfmNoiseCategory ): Boolean;
begin
  Result            := Category in [ ncExplicit, ncPixelsPerInch, ncTextHeight, ncDesignSize, ncOrderIndex, ncChildOrder, ncPropertyOrder ];
end;

function IsOtherModuleReference( const RawValue: string ): Boolean;
begin
  var sValue        := Trim( RawValue );
  var iDot          := Pos( '.', sValue );
  Result            := ( iDot > 1 ) and ( iDot < Length( sValue ) ) and ( Pos( '.', sValue, iDot + 1 ) = 0 ) and
    IsValidIdent( Copy( sValue, 1, iDot - 1 ) ) and IsValidIdent( Copy( sValue, iDot + 1, MaxInt ) );
end;

function InnerAssignments( const RawValue: string ): TArray<TPair<string, string>>;
begin
  Result            := nil;
  if not RawValue.Contains( #10 ) and not RawValue.Contains( #13 ) then
    Exit;
  for var sLine in RawValue.Split( [ #13#10, #10, #13 ] ) do
  begin
    var sText       := Trim( sLine );
    var iEq         := Pos( ' = ', sText );
    if iEq < 2 then
      Continue;
    var sName       := Copy( sText, 1, iEq - 1 );
    if not IsValidIdent( sName, True ) then
      Continue;
    Result          := Result + [ TPair<string, string>.Create( sName, Trim( Copy( sText, iEq + 3, MaxInt ) ) ) ];
  end;
end;

function ClassifyChange( const Change: TDfmChange ): TDfmNoiseCategory;
begin
  case Change.Kind of // the changes of one property are told apart by its name, below
    dckComponentAdded, dckComponentRemoved, dckComponentMoved, dckTypeChanged: Exit( ncComponent );
    dckOrderIndexChanged: Exit( ncOrderIndex );
    dckChildrenReordered: Exit( ncChildOrder );
    dckPropertiesReordered: Exit( ncPropertyOrder );
  end;

  var sName         := Change.PropName;
  if MatchText( sName, CExplicitProps ) then Exit( ncExplicit );
  if SameText( sName, 'PixelsPerInch' ) then Exit( ncPixelsPerInch );
  if SameText( sName, 'TextHeight' ) then Exit( ncTextHeight );
  if SameText( sName, 'DesignSize' ) then Exit( ncDesignSize );

  // A descendant form whose ancestor sets the property cannot leave it out: it writes the lost link as nil
  if ( ( Change.Kind = dckPropertyRemoved ) or ( ( Change.Kind = dckPropertyChanged ) and SameText( Trim( Change.NewValue ), 'nil' ) ) )
    and IsOtherModuleReference( Change.OldValue ) then
    Exit( ncModuleLinkLost );
  if Change.Kind = dckPropertyRemoved then
  begin
    if EndsText( 'Images', sName ) or EndsText( 'ImageIndex', sName ) or EndsText( 'ImageName', sName ) then Exit( ncImageLinkLost );
  end;

  if StartsText( 'Font.', sName ) or ContainsText( sName, '.Font.' ) then Exit( ncFont );
  if ( Change.Kind = dckPropertyChanged ) and MatchText( sName, CGeometryProps ) then Exit( ncGeometry );

  Result            := ncOther;
end;

{ TDfmComponentIndex }

constructor TDfmComponentIndex.Create( Root: TDfmComponent );
begin
  inherited Create;
  FPlaces           := TDictionary<string, TDfmComponentPlace>.Create( TIStringComparer.Ordinal );
  FKeys             := TDictionary<TDfmComponent, string>.Create;
  AddChildren( Root, Root.Name, '' );
end;

destructor TDfmComponentIndex.Destroy;
begin
  FKeys.Free;
  FPlaces.Free;
  inherited Destroy;
end;

procedure TDfmComponentIndex.AddChildren( Parent: TDfmComponent; const Path, FrameKey: string );
begin
  for var oChild in Parent.Children do
  begin
    var rPlace      : TDfmComponentPlace;
    rPlace.Component := oChild;
    rPlace.Path     := Path + '.' + IfThen( oChild.Name <> '', oChild.Name, oChild.TypeName );
    var sFrameKey   := FrameKey;
    if oChild.Name <> '' then
    begin
      var sKey      := KeyIn( FrameKey, oChild.Name );
      FKeys.Add( oChild, sKey );
      if FPlaces.ContainsKey( sKey ) then rPlace.Component := nil;
      FPlaces.AddOrSetValue( sKey, rPlace );
      if oChild.ObjectKind = dokInline then sFrameKey := sKey;
    end;
    AddChildren( oChild, rPlace.Path, sFrameKey );
  end;
end;

class function TDfmComponentIndex.KeyIn( const FrameKey, Name: string ): string;
begin
  Result            := FrameKey + '/' + Name;
end;

class function TDfmComponentIndex.FrameOf( const Key: string ): string;
begin
  Result            := Copy( Key, 1, LastDelimiter( '/', Key ) - 1 );
end;

function TDfmComponentIndex.KeyOf( Component: TDfmComponent ): string;
begin
  if not FKeys.TryGetValue( Component, Result ) then Result := '';
end;

function TDfmComponentIndex.Find( const Key: string; out Place: TDfmComponentPlace ): Boolean;
begin
  Result            := FPlaces.TryGetValue( Key, Place ) and ( Place.Component <> nil );
end;

/// <summary>The key a child component is matched by: its name, or for an unnamed one its class and position.</summary>
/// <param name="Component">The child.</param>
/// <param name="Index">Its position among its siblings.</param>
/// <returns>The key, compared case-insensitively.</returns>
function ChildKey( Component: TDfmComponent; Index: Integer ): string;
begin
  if Component.Name <> '' then
    Result          := UpperCase( Component.Name )
  else
    Result          := '#' + UpperCase( Component.TypeName ) + '#' + IntToStr( Index );
end;

/// <summary>The keyword a component was declared with, for a header comparison.</summary>
/// <param name="Kind">The object kind.</param>
/// <returns><c>object</c>, <c>inherited</c> or <c>inline</c>.</returns>
function KeywordOf( Kind: TDfmObjectKind ): string;
begin
  case Kind of
    dokObject: Result := 'object';
    dokInherited: Result := 'inherited';
    dokInline: Result := 'inline';
  else
    raise EInvalidOpException.CreateFmt( 'KeywordOf: object kind %d', [ Ord( Kind ) ] );
  end;
end;

type
  /// <summary>Walks two parsed trees side by side and collects the differences.</summary>
  TDfmComparer = class
  private
    /// <summary>The differences found so far.</summary>
    FChanges: TList<TDfmChange>;
    /// <summary>The old tree's components by name.</summary>
    FOldIndex: TDfmComponentIndex;
    /// <summary>The new tree's components by name.</summary>
    FNewIndex: TDfmComponentIndex;
    /// <summary>Adds one change, classified.</summary>
    /// <param name="Path">Component path.</param>
    /// <param name="PropName">Property name, or empty.</param>
    /// <param name="Kind">What changed.</param>
    /// <param name="OldValue">Old value, or empty.</param>
    /// <param name="NewValue">New value, or empty.</param>
    /// <param name="Holder">The old component whose property was removed or changed; nil for any other change.</param>
    procedure Add( const Path, PropName: string; Kind: TDfmChangeKind; const OldValue, NewValue: string; Holder: TDfmComponent = nil );
    /// <summary>Compares the property lists of two matched components.</summary>
    /// <param name="Path">Their path.</param>
    /// <param name="OldComp">The old component.</param>
    /// <param name="NewComp">The new component.</param>
    procedure CompareProperties( const Path: string; OldComp, NewComp: TDfmComponent );
    /// <summary>Records every property and child of a component added or removed whole, as one component change.</summary>
    /// <param name="Path">The component's path.</param>
    /// <param name="Comp">The component.</param>
    /// <param name="Kind"><c>dckComponentAdded</c> or <c>dckComponentRemoved</c>.</param>
    procedure AddWholeComponent( const Path: string; Comp: TDfmComponent; Kind: TDfmChangeKind );
    /// <summary>
    /// Finds a component that is no longer under its parent elsewhere in the other tree: the same name, class and keyword, and
    /// the only one of that name in both.  Never an <c>inherited</c> one: it is written only while something in it is changed,
    /// so one that appears is as likely another frame's; it moves only with its parent.
    /// </summary>
    /// <param name="Comp">The component.</param>
    /// <param name="OwnIndex">The index of its tree.</param>
    /// <param name="OtherIndex">The index of the other tree.</param>
    /// <param name="Place">Receives its place in the other tree.</param>
    /// <returns>True when it is there.</returns>
    function FindElsewhere( Comp: TDfmComponent; OwnIndex, OtherIndex: TDfmComponentIndex; out Place: TDfmComponentPlace ): Boolean;
    /// <summary>
    /// Handles an old component that is not under its parent any more: compared where it is now when it moved, else removed,
    /// and then the components it held are looked for, since a panel can be deleted after its controls were moved out.  An
    /// <c>inherited</c> one whose parent is there is still in the form, with nothing changed in it any more: the links it had
    /// are removed properties.
    /// </summary>
    /// <param name="Path">Its old path.</param>
    /// <param name="Comp">The component.</param>
    /// <param name="IsReported">Whether its removal is a change of its own; False inside one removed whole.</param>
    /// <param name="IsParentThere">Whether its parent is still in the form, listed or not.</param>
    procedure HandleMissing( const Path: string; Comp: TDfmComponent; IsReported, IsParentThere: Boolean );
  public
    /// <summary>Creates the comparer of two trees, which must outlive it, with an empty change list.</summary>
    /// <param name="OldRoot">The old tree's root.</param>
    /// <param name="NewRoot">The new tree's root.</param>
    constructor Create( OldRoot, NewRoot: TDfmComponent );
    /// <summary>Frees the change list and the indexes.</summary>
    destructor Destroy; override;
    /// <summary>Compares two matched components and, recursively, their children.</summary>
    /// <param name="Path">Their path.</param>
    /// <param name="OldComp">The old component.</param>
    /// <param name="NewComp">The new component.</param>
    procedure CompareComponents( const Path: string; OldComp, NewComp: TDfmComponent );
    /// <summary>The differences found.</summary>
    property Changes: TList<TDfmChange> read FChanges;
  end;

constructor TDfmComparer.Create( OldRoot, NewRoot: TDfmComponent );
begin
  inherited Create;
  FChanges          := TList<TDfmChange>.Create;
  FOldIndex         := TDfmComponentIndex.Create( OldRoot );
  FNewIndex         := TDfmComponentIndex.Create( NewRoot );
end;

destructor TDfmComparer.Destroy;
begin
  FNewIndex.Free;
  FOldIndex.Free;
  FChanges.Free;
  inherited Destroy;
end;

procedure TDfmComparer.Add( const Path, PropName: string; Kind: TDfmChangeKind; const OldValue, NewValue: string; Holder: TDfmComponent );
var
  rChange           : TDfmChange;
begin
  rChange.HolderKey := '';
  rChange.IsHolderInherited := False;
  if Holder <> nil then
  begin
    rChange.HolderKey := FOldIndex.KeyOf( Holder );
    rChange.IsHolderInherited := Holder.ObjectKind = dokInherited;
  end;
  rChange.Path      := Path;
  rChange.PropName  := PropName;
  rChange.Kind      := Kind;
  rChange.OldValue  := OldValue;
  rChange.NewValue  := NewValue;
  rChange.Category  := ClassifyChange( rChange );
  FChanges.Add( rChange );
end;

procedure TDfmComparer.AddWholeComponent( const Path: string; Comp: TDfmComponent; Kind: TDfmChangeKind );
begin
  if Kind = dckComponentAdded then
    Add( Path, '', Kind, '', Comp.TypeName )
  else
    Add( Path, '', Kind, Comp.TypeName, '' );
end;

function TDfmComparer.FindElsewhere( Comp: TDfmComponent; OwnIndex, OtherIndex: TDfmComponentIndex; out Place: TDfmComponentPlace ): Boolean;
begin
  var sKey          := OwnIndex.KeyOf( Comp );
  var rOwn          : TDfmComponentPlace;
  Result            := ( Comp.ObjectKind <> dokInherited ) and ( sKey <> '' ) and OwnIndex.Find( sKey, rOwn ) and
    OtherIndex.Find( sKey, Place ) and ( Comp.ObjectKind = Place.Component.ObjectKind ) and
    SameText( Comp.TypeName, Place.Component.TypeName );
end;

procedure TDfmComparer.HandleMissing( const Path: string; Comp: TDfmComponent; IsReported, IsParentThere: Boolean );
begin
  var rPlace        : TDfmComponentPlace;
  if FindElsewhere( Comp, FOldIndex, FNewIndex, rPlace ) then
  begin
    Add( rPlace.Path, '', dckComponentMoved, Path, rPlace.Path );
    CompareComponents( rPlace.Path, Comp, rPlace.Component );
    Exit;
  end;
  if IsReported then AddWholeComponent( Path, Comp, dckComponentRemoved );
  var bIsThere      := IsParentThere and ( Comp.ObjectKind = dokInherited );
  if bIsThere then
    for var oProp in Comp.Properties do
      if IsOtherModuleReference( oProp.RawValue ) then Add( Path, oProp.Name, dckPropertyRemoved, oProp.RawValue, '', Comp );
  for var oChild in Comp.Children do
    HandleMissing( Path + '.' + IfThen( oChild.Name <> '', oChild.Name, oChild.TypeName ), oChild, False, bIsThere );
end;

procedure TDfmComparer.CompareProperties( const Path: string; OldComp, NewComp: TDfmComponent );
begin
  var slOldOrder    := TStringList.Create;
  var slNewOrder    := TStringList.Create;
  try
    for var oOld in OldComp.Properties do
    begin
      var oNew      := NewComp.FindProperty( oOld.Name );
      if oNew = nil then
        Add( Path, oOld.Name, dckPropertyRemoved, oOld.RawValue, '', OldComp )
      else
      begin
        slOldOrder.Add( UpperCase( oOld.Name ) );
        if oOld.RawValue <> oNew.RawValue then Add( Path, oOld.Name, dckPropertyChanged, oOld.RawValue, oNew.RawValue, OldComp );
      end;
    end;

    for var oNew in NewComp.Properties do
    begin
      if OldComp.FindProperty( oNew.Name ) = nil then
        Add( Path, oNew.Name, dckPropertyAdded, '', oNew.RawValue )
      else
        slNewOrder.Add( UpperCase( oNew.Name ) );
    end;

    if slOldOrder.Text <> slNewOrder.Text then Add( Path, '', dckPropertiesReordered, '', '' );
  finally
    slNewOrder.Free;
    slOldOrder.Free;
  end;
end;

procedure TDfmComparer.CompareComponents( const Path: string; OldComp, NewComp: TDfmComponent );
begin
  if ( OldComp.ObjectKind <> NewComp.ObjectKind ) or not SameText( OldComp.TypeName, NewComp.TypeName ) then
    Add( Path, '', dckTypeChanged, KeywordOf( OldComp.ObjectKind ) + ' ' + OldComp.TypeName,
      KeywordOf( NewComp.ObjectKind ) + ' ' + NewComp.TypeName );
  if OldComp.OrderIndex <> NewComp.OrderIndex then Add( Path, '', dckOrderIndexChanged, OldComp.OrderIndex, NewComp.OrderIndex );

  CompareProperties( Path, OldComp, NewComp );

  var dNew          := TDictionary<string, TDfmComponent>.Create;
  var slOldOrder    := TStringList.Create;
  var slNewOrder    := TStringList.Create;
  try
    for var I := 0 to NewComp.Children.Count - 1 do
      dNew.AddOrSetValue( ChildKey( NewComp.Children[ I ], I ), NewComp.Children[ I ] );

    var dOldKeys    := TDictionary<string, Boolean>.Create;
    try
      for var I := 0 to OldComp.Children.Count - 1 do
      begin
        var oOld    := OldComp.Children[ I ];
        var sKey    := ChildKey( oOld, I );
        dOldKeys.AddOrSetValue( sKey, True );
        var sChildPath := Path + '.' + IfThen( oOld.Name <> '', oOld.Name, oOld.TypeName );
        var oNew: TDfmComponent;
        if dNew.TryGetValue( sKey, oNew ) then
        begin
          slOldOrder.Add( sKey );
          CompareComponents( sChildPath, oOld, oNew );
        end
        else
          HandleMissing( sChildPath, oOld, True, True );
      end;

      for var I := 0 to NewComp.Children.Count - 1 do
      begin
        var oNew    := NewComp.Children[ I ];
        var sKey    := ChildKey( oNew, I );
        var rPlace  : TDfmComponentPlace;
        if dOldKeys.ContainsKey( sKey ) then
          slNewOrder.Add( sKey )
        else if not FindElsewhere( oNew, FNewIndex, FOldIndex, rPlace ) then // one that moved here is reported from its old place
          AddWholeComponent( Path + '.' + IfThen( oNew.Name <> '', oNew.Name, oNew.TypeName ), oNew, dckComponentAdded );
      end;
    finally
      dOldKeys.Free;
    end;

    if slOldOrder.Text <> slNewOrder.Text then Add( Path, '', dckChildrenReordered, '', '' );
  finally
    slNewOrder.Free;
    slOldOrder.Free;
    dNew.Free;
  end;
end;

function CompareDfmText( const OldText, NewText: string ): TArray<TDfmChange>;
begin
  var oOldDoc       := TDelphiDfmParser.Parse( OldText );
  try
    var oNewDoc     := TDelphiDfmParser.Parse( NewText );
    try
      // The document always holds a root; it is an empty placeholder until an object header is read.
      if ( oOldDoc.Root.TypeName = '' ) or ( oNewDoc.Root.TypeName = '' ) then
        raise EDfmCompareError.Create( 'Cannot compare a DFM text that has no root object' );
      var oComparer := TDfmComparer.Create( oOldDoc.Root, oNewDoc.Root );
      try
        oComparer.CompareComponents( oNewDoc.Root.Name, oOldDoc.Root, oNewDoc.Root );
        Result      := oComparer.Changes.ToArray;
      finally
        oComparer.Free;
      end;
    finally
      oNewDoc.Free;
    end;
  finally
    oOldDoc.Free;
  end;
end;

function IsBinaryDfm( const Bytes: TBytes ): Boolean;
begin
  Result            := ( ( Length( Bytes ) >= 2 ) and ( Bytes[ 0 ] = $FF ) and ( Bytes[ 1 ] = $0A ) ) or
    ( ( Length( Bytes ) >= 4 ) and ( Bytes[ 0 ] = Ord( 'T' ) ) and ( Bytes[ 1 ] = Ord( 'P' ) ) and
    ( Bytes[ 2 ] = Ord( 'F' ) ) and ( Bytes[ 3 ] = Ord( '0' ) ) );
end;

function DfmBytesToLatin1( const Bytes: TBytes ): string;
begin
  Result            := GLatin1.GetString( Bytes );
end;

function ReadDfmFile( const FileName: string ): TBytes;
begin
  Result            := TFile.ReadAllBytes( FileName );
  if ( Length( Result ) >= 3 ) and ( Result[ 0 ] = $EF ) and ( Result[ 1 ] = $BB ) and ( Result[ 2 ] = $BF ) then
    Delete( Result, 0, 3 );
end;

function DfmTextToBytes( const Text: string ): TBytes;
begin
  Result            := GLatin1.GetBytes( Text );
end;

function RoundTripsExactly( const Bytes: TBytes; out FirstDifference: string ): Boolean;
begin
  FirstDifference   := '';
  var sOriginal     := DfmBytesToLatin1( Bytes );
  var sSerialised: string;
  var oDoc          := TDelphiDfmParser.Parse( sOriginal );
  try
    sSerialised     := TDelphiDfmParser.Serialize( oDoc );
  finally
    oDoc.Free;
  end;

  var aOut          := DfmTextToBytes( sSerialised );
  Result            := ( Length( aOut ) = Length( Bytes ) ) and ( ( Length( Bytes ) = 0 ) or CompareMem( @aOut[ 0 ], @Bytes[ 0 ], Length( Bytes ) ) );
  if Result then Exit;

  var slOld         := TStringList.Create;
  var slNew         := TStringList.Create;
  try
    slOld.Text      := sOriginal;
    slNew.Text      := sSerialised;
    var iLine       := 0;
    while ( iLine < slOld.Count ) and ( iLine < slNew.Count ) and ( slOld[ iLine ] = slNew[ iLine ] ) do
      Inc( iLine );
    if ( iLine >= slOld.Count ) and ( iLine >= slNew.Count ) then
      FirstDifference := Format( 'same lines; size %d -> %d ( line endings, blank lines or the final line break )', [ Length( Bytes ), Length( aOut ) ] )
    else
      FirstDifference := Format( 'line %d: [%s] -> [%s]', [ iLine + 1, IfThen( iLine < slOld.Count, Trim( slOld[ iLine ] ), '<none>' ),
        IfThen( iLine < slNew.Count, Trim( slNew[ iLine ] ), '<none>' ) ] );
  finally
    slNew.Free;
    slOld.Free;
  end;
end;

initialization
  GLatin1           := TEncoding.GetEncoding( 28591 );

finalization
  GLatin1.Free;

end.
