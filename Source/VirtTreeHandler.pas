unit VirtTreeHandler;

/// <summary>
/// Generic adapter that drives the IDE's internal Virtual Tree (the IDE
/// ships its own copy of <c>VirtualTrees</c> inside <c>vclide.bpl</c>) by
/// resolving its methods and properties at run-time via RTTI plus the
/// <c>TreeMethod</c>/<c>TreeImport</c> attributes.
/// </summary>
/// <remarks>
/// Because the IDE Virtual Tree types are not exposed through ToolsAPI we
/// cannot link against them directly. <see cref="TIDEVirtualTreeHandler"/>
/// stores a method-of-object pointer for each operation it needs and
/// resolves the address either by RTTI lookup on the tree's type or by
/// direct symbol import from
/// <c>vclide.bpl</c>.
/// </remarks>

interface

{$RTTI EXPLICIT METHODS([vcPrivate, vcProtected, vcPublic, vcPublished])
                PROPERTIES([vcPrivate, vcProtected, vcPublic, vcPublished])
                FIELDS([vcPrivate, vcProtected, vcPublic, vcPublished])}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, Vcl.Controls, System.Rtti, IDEHooks;

type
  /// <summary>Opaque pointer alias for the IDE Virtual Tree's <c>PVirtualNode</c>.</summary>
  PVirtualNode = type Pointer;

  /// <summary>Subset of <c>TVSTTextType</c> mirrored for the IDE's tree.</summary>
  TVSTTextType = (
    ttNormal, // normal label of the node, this is also the text which can be edited
    ttStatic // static (non-editable) text after the normal text
    );

  /// <summary>Signature mirroring the IDE Virtual Tree's <c>OnGetText</c> event.</summary>
  TVSTGetTextEvent = procedure( Sender: TObject; Node: PVirtualNode; Column: Integer;
    TextType: TVSTTextType; var CellText: WideString ) of object;

  /// <summary>Marker attribute: tag a method-of-object field to be resolved by RTTI method lookup at run-time.</summary>
  TreeMethod = class( TCustomAttribute )
  end;

  /// <summary>
  /// Marker attribute: tag a method-of-object field to be resolved by direct
  /// mangled-symbol import from <c>vclide.bpl</c>.
  /// </summary>
  TreeImport = class( TCustomAttribute )
  private
    /// <summary>BCC-mangled function signature exported by <c>vclide.bpl</c>.</summary>
    FSignature: AnsiString;
  public
    /// <summary>Stores the mangled symbol name.</summary>
    /// <param name="ASignature">Mangled export name to import from <c>vclide.bpl</c>.</param>
    constructor Create( const ASignature: AnsiString );
    /// <summary>Mangled function signature used to import the symbol.</summary>
    property Signature: AnsiString read FSignature;
  end;

  /// <summary>
  /// Run-time facade over the IDE's hidden Virtual Tree control: exposes the
  /// tree's enumerator and accessor methods through ordinary Pascal calls.
  /// </summary>
  TIDEVirtualTreeHandler = class( TObject )
  private
    /// <summary>The wrapped IDE Virtual Tree instance.</summary>
    FTree: TCustomControl;

    /// <summary>Imported text getter (<c>TCustomVirtualStringTree.GetText</c>).</summary>
    [ TreeImport( '@Idevirtualtrees@TCustomVirtualStringTree@GetText$qqrp28Idevirtualtrees@TVirtualNodei' ) ]
    FTextGetter: function( Node: PVirtualNode; Column: Integer ): WideString of object;
    /// <summary>Imported selected-state getter.</summary>
    [ TreeImport( '@Idevirtualtrees@TBaseVirtualTree@GetSelected$qqrp28Idevirtualtrees@TVirtualNode' ) ]
    FSelectedGetter: function( Node: PVirtualNode ): Boolean of object;
    /// <summary>Imported parent-node getter.</summary>
    [ TreeImport( '@Idevirtualtrees@TBaseVirtualTree@GetNodeParent$qqrp28Idevirtualtrees@TVirtualNode' ) ]
    FNodeParentGetter: function( Node: PVirtualNode ): PVirtualNode of object;

    /// <summary>Walks every published field of <c>Self</c> and binds it according to its attribute (TreeMethod or TreeImport).</summary>
    /// <exception cref="ENotSupportedException">32-bit IDE: its tree lacks one of the functions.</exception>
    procedure InitMethods;
    /// <summary>Resolves a tree method by RTTI name and stores the resulting <c>TMethod</c> in <paramref name="M"/>.</summary>
    /// <param name="TreeType">RTTI type of the wrapped tree, or nil.</param>
    /// <param name="MethodName">Name of the tree method to resolve.</param>
    /// <param name="M">Receives a <c>TMethod</c> bound to the tree; its code is <c>NotSupported</c> when the method is not found.</param>
    procedure GetMethod( TreeType: TRttiType; const MethodName: string; var M );
    /// <summary>Returns the text of the given column on the given node.</summary>
    /// <param name="Node">Tree node to query.</param>
    /// <param name="Column">Zero-based column index.</param>
    /// <returns>The cell text.</returns>
    function GetText( Node: PVirtualNode; Column: Integer ): string;
    /// <summary>Returns whether the node is selected.</summary>
    /// <param name="Node">Tree node to query.</param>
    /// <returns>True when the node is selected.</returns>
    function GetSelected( Node: PVirtualNode ): Boolean;
    /// <summary>Returns the parent of the given node, or nil for top-level nodes.</summary>
    /// <param name="Node">Tree node to query.</param>
    /// <returns>The parent node, or nil for a top-level node.</returns>
    function GetNodeParent( Node: PVirtualNode ): PVirtualNode;
    /// <summary>Returns the tree's <c>OnGetText</c> handler.</summary>
    /// <returns>The handler currently assigned to the tree's <c>OnGetText</c> event.</returns>
    function GetOnGetText: TVSTGetTextEvent;
    /// <summary>Installs an <c>OnGetText</c> handler on the tree.</summary>
    /// <param name="Value">Handler to assign to the tree's <c>OnGetText</c> event.</param>
    procedure SetOnGetText( const Value: TVSTGetTextEvent );
  public
    /// <summary>Wraps <paramref name="ATree"/> and binds every accessor field.</summary>
    /// <param name="ATree">The IDE Virtual Tree control to wrap; not owned.</param>
    /// <exception cref="ENotSupportedException">32-bit IDE: its tree lacks a function this needs.</exception>
    constructor Create( ATree: TCustomControl );
    /// <summary>Invalidates the wrapped tree's display.</summary>
    procedure Invalidate;

    /// <summary>The wrapped IDE Virtual Tree instance.</summary>
    property Tree: TCustomControl read FTree;
  public
    /// <summary>Returns the first selected node, or nil.</summary>
    [ TreeMethod ]GetFirstSelected: function: PVirtualNode of object;
    /// <summary>Returns the next selected node after <paramref name="Node"/>.</summary>
    [ TreeMethod ]GetNextSelected: function( Node: PVirtualNode ): PVirtualNode of object;

    /// <summary>Returns the user-data pointer associated with a node.</summary>
    [ TreeMethod ]GetNodeData: function( Node: PVirtualNode ): Pointer of object;
    /// <summary>Returns the zero-based depth of <paramref name="Node"/> in the tree.</summary>
    [ TreeMethod ]GetNodeLevel: function( Node: PVirtualNode ): Cardinal of object;

    /// <summary>Returns True while the user is editing a node label.</summary>
    [ TreeMethod ]IsEditing: function: Boolean of object;

    /// <summary>Indexed read-only access to the cell text.</summary>
    property Text[ Node: PVirtualNode; Column: Integer ]: string read GetText;
    /// <summary>Per-node selected state.</summary>
    property Selected[ Node: PVirtualNode ]: Boolean read GetSelected;
    /// <summary>Read-only parent lookup.</summary>
    property NodeParent[ Node: PVirtualNode ]: PVirtualNode read GetNodeParent;

    /// <summary>Bridged <c>OnGetText</c> handler of the wrapped tree.</summary>
    property OnGetText: TVSTGetTextEvent read GetOnGetText write SetOnGetText;
  end;

implementation

uses
  System.TypInfo;

procedure NotSupported; overload;
begin
  raise ENotSupportedException.Create( 'Not Supported' );
end;

procedure NotSupportedMsg( const Msg: string ); overload;
begin
  raise ENotSupportedException.Create( Msg );
end;

{ TreeImport }

constructor TreeImport.Create( const ASignature: AnsiString );
begin
  inherited Create;
  FSignature        := ASignature;
end;

{ TIDEVirtualTreeHandler }

constructor TIDEVirtualTreeHandler.Create( ATree: TCustomControl );
begin
  inherited Create;
  FTree             := ATree;
  InitMethods;
end;

procedure TIDEVirtualTreeHandler.Invalidate;
begin
  FTree.Invalidate;
end;

procedure TIDEVirtualTreeHandler.GetMethod( TreeType: TRttiType; const MethodName: string; var M );
var
  Method            : TRttiMethod;
begin
  TMethod( M ).Data := FTree;
  TMethod( M ).Code := @NotSupported;
  if TreeType <> nil then
  begin
    Method          := TreeType.GetMethod( MethodName );
    if Method <> nil then
      TMethod( M ).Code := Method.CodeAddress;
  end;
end;

function TIDEVirtualTreeHandler.GetSelected( Node: PVirtualNode ): Boolean;
begin
  Result            := FSelectedGetter( Node );
end;

function TIDEVirtualTreeHandler.GetText( Node: PVirtualNode; Column: Integer ): string;
begin
  Result            := FTextGetter( Node, Column );
end;

function TIDEVirtualTreeHandler.GetNodeParent( Node: PVirtualNode ): PVirtualNode;
begin
  Result            := FNodeParentGetter( Node );
end;

function TIDEVirtualTreeHandler.GetOnGetText: TVSTGetTextEvent;
begin
  Result            := TVSTGetTextEvent( GetMethodProp( FTree, 'OnGetText' ) );
end;

procedure TIDEVirtualTreeHandler.SetOnGetText( const Value: TVSTGetTextEvent );
begin
  SetMethodProp( FTree, 'OnGetText', TMethod( Value ) );
end;

procedure TIDEVirtualTreeHandler.InitMethods;
var
  Ctx               : TRttiContext;
  TreeType, SelfType: TRttiType;
  Fields            : TArray<TRttiField>;
  Field             : TRttiField;
  I                 : Integer;
  Attributes        : TArray<TCustomAttribute>;
  AttrIndex         : Integer;
  M                 : TMethod;
  VclIdeLib         : THandle;
begin
  Ctx               := TRttiContext.Create;
  try
    TreeType        := Ctx.GetType( FTree.ClassInfo );
    if TreeType <> nil then
    begin
      VclIdeLib     := GetModuleHandle( vclide_bpl );

      SelfType      := Ctx.GetType( ClassInfo );
      Fields        := SelfType.GetFields;
      Assert( Fields <> nil );
      for I := 0 to High( Fields ) do
      begin
        Field       := Fields[ I ];
        Attributes  := Field.GetAttributes; // Error Insight Generic Array bug
        M.Code      := nil;
        for AttrIndex := 0 to High( Attributes ) do
        begin
          if Attributes[ AttrIndex ] is TreeMethod then
          begin
            GetMethod( TreeType, Field.Name, M );
            Break;
          end
          else if Attributes[ AttrIndex ] is TreeImport then
          begin
            M.Data  := FTree;
            M.Code  := @NotSupported;
            if VclIdeLib <> 0 then
            begin
              M.Code := DbgStrictGetProcAddress( VclIdeLib, PAnsiChar( TreeImport( Attributes[ AttrIndex ] ).Signature ) );
              if M.Code = nil then
                M.Code := @NotSupported;
            end;
            Break;
          end;
        end;

        if M.Code <> nil then
        begin
          TMethod( Pointer( INT_PTR( Self ) + Field.Offset )^ ) := M;
          //Field.SetValue(Self, TValue.From<TMethod>(M));  => exception
{$IFNDEF CPUX64}
          if M.Code = @NotSupported then
            NotSupportedMsg( Format( 'its tree control has no function for %s', [ Field.Name ] ) );
{$ENDIF}
          // Win64: TreeImport lookups against vclide370.bpl fail because the C++
          // name mangling differs; leave the field pointing at @NotSupported and
          // rely on call-site guards to skip the feature.
        end;
      end;
    end;
  finally
    Ctx.Free;
  end;

end;

end.

