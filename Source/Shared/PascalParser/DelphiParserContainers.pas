{******************************************************************************}
{*                                                                            *}
{* Container classes                                                          *}
{*                                                                            *}
{* (C) 2005 Andreas Hausladen                                                 *}
{*                                                                            *}
{******************************************************************************}

unit DelphiParserContainers;

/// <summary>
/// Lightweight container helper used by the Pascal lexer/parser units: THashtable wraps TStringList to
/// provide hash-table semantics.
/// </summary>

{$DEFINE D9}

interface

uses
  System.SysUtils, System.Classes;

type
  /// <summary>Sorted TStringList that overrides CompareStrings to honour CaseSensitive without locale folding.</summary>
  THashtableStringList = class( TStringList )
  protected
    /// <summary>Compares S1 and S2 using CompareStr or CompareText depending on CaseSensitive.</summary>
    /// <param name="S1">First string to compare.</param>
    /// <param name="S2">Second string to compare.</param>
    /// <returns>Negative when S1 sorts before S2, zero when equal, positive when after.</returns>
    function CompareStrings( const S1: string; const S2: string ): Integer; override;
  end;

  /// <summary>Sorted hash-table mapping case-sensitive (or insensitive) string keys to TObject values.</summary>
  THashtable = class( TObject )
  private
    /// <summary>Backing sorted string list holding the keys.</summary>
    FItems: THashtableStringList;
    /// <summary>When True the table frees stored values on Remove/Destroy.</summary>
    FOwnsObjects: Boolean;
    /// <summary>Getter for Count.</summary>
    /// <returns>The number of stored entries.</returns>
    function GetCount: Integer; {$IFDEF D9} inline; {$ENDIF}
    /// <summary>Getter for the default Values property; looks the key up in the sorted list.</summary>
    /// <param name="AKey">Key to look up.</param>
    /// <returns>The value stored for AKey, or nil when the key is missing.</returns>
    function GetValue( const AKey: string ): TObject; {$IFDEF D9} inline; {$ENDIF}
    /// <summary>Getter for Items, used for sequential iteration in sorted key order.</summary>
    /// <param name="Index">Zero-based position in the sorted key list.</param>
    /// <returns>The value stored at Index.</returns>
    function GetItem( Index: Integer ): TObject; {$IFDEF D9} inline; {$ENDIF}
  public
    /// <summary>Initialises an empty hash-table.</summary>
    /// <param name="CaseSensitive">Whether keys are compared case-sensitively.</param>
    /// <param name="AOwnsObjects">When True, stored values are freed automatically.</param>
    constructor Create( CaseSensitive: Boolean; AOwnsObjects: Boolean = True );
    /// <summary>Frees stored values (when ownership is enabled) and the backing list.</summary>
    destructor Destroy; override;
    /// <summary>Empties the table without freeing values.</summary>
    procedure Clear;

    /// <summary>Removes the entry for AKey, freeing its value when the table owns objects; does nothing when AKey is absent.</summary>
    /// <param name="AKey">Key of the entry to remove.</param>
    procedure Remove( const AKey: string );
    /// <summary>Inserts (AKey, AValue); the sorted list's dupError setting raises when AKey already exists.</summary>
    /// <param name="AKey">Key to insert.</param>
    /// <param name="AValue">Value stored against AKey.</param>
    /// <exception cref="EStringListError">AKey is already present.</exception>
    procedure Add( const AKey: string; AValue: TObject ); {$IFDEF D9} inline; {$ENDIF}
    /// <summary>Tests whether a key is present in the table.</summary>
    /// <param name="AKey">Key to look for.</param>
    /// <returns>True when AKey is present.</returns>
    function Contains( const AKey: string ): Boolean; {$IFDEF D9} inline; {$ENDIF}

    /// <summary>Default indexed accessor by key; returns nil for missing entries.</summary>
    property Values[ const AKey: string ]: TObject read GetValue; default;
    /// <summary>Sequential accessor for iteration in storage order.</summary>
    property Items[ Index: Integer ]: TObject read GetItem;
    /// <summary>Number of stored entries.</summary>
    property Count: Integer read GetCount;
  end;

implementation

{ THashtable }

constructor THashtable.Create( CaseSensitive: Boolean; AOwnsObjects: Boolean );
begin
  inherited Create;
  FOwnsObjects      := AOwnsObjects;
  FItems            := THashtableStringList.Create;
  FItems.Sorted     := True;
  FItems.Duplicates := dupError;
  FItems.CaseSensitive := CaseSensitive;
end;

destructor THashtable.Destroy;
var
  i                 : Integer;
begin
  if FOwnsObjects then
    for i := 0 to Count - 1 do
      FItems.Objects[ i ].Free;
  FItems.Free;
  inherited Destroy;
end;

function THashtable.Contains( const AKey: string ): Boolean;
begin
  Result            := FItems.IndexOf( AKey ) >= 0;
end;

function THashtable.GetCount: Integer;
begin
  Result            := FItems.Count;
end;

procedure THashtable.Add( const AKey: string; AValue: TObject );
begin
  FItems.AddObject( AKey, AValue );
end;

function THashtable.GetValue( const AKey: string ): TObject;
var
  Index             : Integer;
begin
  if FItems.Find( AKey, Index ) then
    Result          := FItems.Objects[ Index ]
  else
    Result          := nil;
end;

procedure THashtable.Remove( const AKey: string );
var
  Index             : Integer;
begin
  if FItems.Find( AKey, Index ) then
  begin
    if FOwnsObjects then
      FItems.Objects[ Index ].Free;
    FItems.Delete( Index );
  end;
end;

procedure THashtable.Clear;
begin
  FItems.Clear;
end;

function THashtable.GetItem( Index: Integer ): TObject;
begin
  Result            := FItems.Objects[ Index ];
end;

{ THashtableStringList }

function THashtableStringList.CompareStrings( const S1, S2: string ): Integer;
begin
  if CaseSensitive then
    Result          := CompareStr( S1, S2 )
  else
    Result          := CompareText( S1, S2 );
end;

end.

