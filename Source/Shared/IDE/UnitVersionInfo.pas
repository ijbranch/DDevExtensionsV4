{ This Source Code Form is subject to the terms of the Mozilla Public License, v. 2.0.  If a copy of the MPL was not
  distributed with this file, You can obtain one at https://mozilla.org/MPL/2.0/.

  This Source Code Form is "Incompatible With Secondary Licenses", as defined by the Mozilla Public License, v. 2.0.

  It came under version 1.1 of the licence and is used in DDevExtensions under version 2.0, as section 6.2 of version 1.1
  allows.  Copyright (C) Miha Remec and the contributors named.  The original notice is kept below. }

{ The contents of this file are subject to the Mozilla Public License
  Version 1.1 (the "License"); you may not use this file except in
  compliance with the License. You may obtain a copy of the License
  at http://www.mozilla.org/MPL/

  Software distributed under the License is distributed on an "AS IS"
  basis, WITHOUT WARRANTY OF ANY KIND, either express or implied. See
  the License for the specific language governing rights and limitations
  under the License.

  The Original Code is unitVersionInfo.pas

  The Initial Developer of the Original Code is Miha Remec
    http://www.MihaRemec.com/mrExperts/

  Contributor(s) (in order of appearance):
    Collin Wilson
    Primoz Gabrijelcic
    Khaled Shagrouni
    Eric Pascual
    Larry Steeger
}

unit UnitVersionInfo;

/// <summary>
/// Reads the VS_VERSION_INFO resource of a loaded module or raw resource buffer.
/// Originally by Miha Remec; provides indexed access to StringFileInfo entries plus the fixed
/// file info structure.
/// </summary>

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils;

type
  /// <summary>A version resource that is missing, is without the signature every valid one carries, or has no such key.</summary>
  EInvalidVersionResource = class( Exception );

  /// <summary>Wraps a VS_VERSION_INFO resource and exposes its StringFileInfo entries via indexed properties.</summary>
  TVersionInfo = class
    /// <summary>Source module handle when constructed from a loaded executable; 0 when constructed from a raw buffer.</summary>
    fModule: THandle;
    /// <summary>Pointer to the start of the VS_VERSION_INFO block.</summary>
    fVersionInfo: PAnsiChar;
    /// <summary>Pointer to the version header (currently unused beyond construction).</summary>
    fVersionHeader: PAnsiChar;
    /// <summary>StringFileInfo entries: each Object is a TVersionStringValue.</summary>
    fChildStrings: TStringList;
    /// <summary>VarFileInfo translation list (DWORD packed lang/codepage values).</summary>
    fTranslations: TList;
    /// <summary>Cached pointer to the fixed file info structure embedded in the resource.</summary>
    fFixedInfo: PVSFixedFileInfo;
    /// <summary>Resource handle used to release the resource on destruction.</summary>
    fVersionResHandle: THandle;

  private
    /// <summary>Lazily parses the resource buffer; returns False on parse failure.</summary>
    /// <returns>True when the resource has been parsed successfully (now or earlier); False when it is malformed.</returns>
    /// <exception cref="EInvalidVersionResource">Raised internally for an invalid resource and handled here: the function then returns False.</exception>
    function GetInfo: boolean;
    /// <summary>Returns the number of StringFileInfo entries.</summary>
    /// <returns>Number of StringFileInfo entries; 0 when the resource cannot be parsed.</returns>
    function GetKeyCount: Integer;
    /// <summary>Returns the key name at the supplied StringFileInfo index.</summary>
    /// <param name="idx">Zero-based entry index.</param>
    /// <returns>The key name at idx.</returns>
    /// <exception cref="ERangeError">Raised when idx is not below KeyCount.</exception>
    function GetKeyName( idx: Integer ): string;
    /// <summary>Returns the value associated with the supplied StringFileInfo key.</summary>
    /// <exception cref="EInvalidVersionResource">Raised when the key cannot be found or the resource cannot be parsed.</exception>
    /// <param name="idx">Key name to look up.</param>
    /// <returns>The value stored for the key.</returns>
    function GetKeyValue( const idx: string ): string;
    /// <summary>Returns the fixed file info pointer or nil when the resource cannot be parsed.</summary>
    /// <returns>The fixed file info, or nil when the resource has none or cannot be parsed.</returns>
    function GetFixedInfo: PVSFixedFileInfo;
  public
    /// <summary>Loads the VS_VERSION_INFO resource from the supplied module handle.</summary>
    /// <param name="AModule">Module handle whose resource to load.</param>
    /// <exception cref="EInvalidVersionResource">Raised when the module has no version resource.</exception>
    constructor Create( AModule: THandle ); overload;
    /// <summary>Wraps a raw VS_VERSION_INFO buffer.</summary>
    /// <param name="AVersionInfo">Pointer to a VS_VERSION_INFO block.</param>
    /// <exception cref="EInvalidVersionResource">Raised when AVersionInfo is nil.</exception>
    constructor Create( AVersionInfo: PAnsiChar ); overload;
    /// <summary>Releases the parsed strings and the resource handle (when applicable).</summary>
    destructor Destroy; override;

    /// <summary>Pointer to the fixed file info structure, or nil when unavailable.</summary>
    property FixedFileInfo: PVSFixedFileInfo read GetFixedInfo; // ah

    /// <summary>Number of StringFileInfo entries in the resource.</summary>
    property KeyCount: Integer read GetKeyCount;
    /// <summary>Indexed StringFileInfo key names.</summary>
    property KeyName[ idx: Integer ]: string read GetKeyName;
    /// <summary>Indexed StringFileInfo key values.</summary>
    property KeyValue[ const idx: string ]: string read GetKeyValue;
  end;

/// <summary>The file version of a loaded module, from its version resource.</summary>
/// <param name="AModule">The module.</param>
/// <returns>All four numbers, <c>4.0.1.7</c>.</returns>
/// <exception cref="EInvalidVersionResource">The module has no version resource, or it cannot be read.</exception>
function FileVersionOf( AModule: THandle ): string;

implementation

{ TVersionInfo }

type
  TVersionStringValue = class
    fValue: string;
    fLangID, fCodePage: Integer;

    constructor Create( const AValue: string; ALangID, ACodePage: Integer );
  end;

constructor TVersionInfo.Create( AModule: THandle );
var
  resHandle         : THandle;
begin
  fModule           := AModule;
  fChildStrings     := TStringList.Create;
  fTranslations     := TList.Create;
  resHandle         := FindResource( fModule, pointer( 1 ), RT_VERSION );
  if resHandle <> 0 then
  begin
    fVersionResHandle := LoadResource( fModule, resHandle );
    if fVersionResHandle <> 0 then
      fVersionInfo  := LockResource( fVersionResHandle )
  end;

  if not Assigned( fVersionInfo ) then
    raise EInvalidVersionResource.Create( 'Unable to load version info resource' );
end;

constructor TVersionInfo.Create( AVersionInfo: PAnsiChar );
begin
  fChildStrings     := TStringList.Create;
  fTranslations     := TList.Create;
  fVersionInfo      := AVersionInfo;

  if not Assigned( fVersionInfo ) then
    raise EInvalidVersionResource.Create( 'Unable to load version info resource' );
end;

destructor TVersionInfo.Destroy;
var
  i                 : Integer;
begin
  for i := 0 to fChildStrings.Count - 1 do
    fChildStrings.Objects[ i ].Free;

  fChildStrings.Free;
  fTranslations.Free;
  if fVersionResHandle <> 0 then
    FreeResource( fVersionResHandle );
  inherited;
end;

function TVersionInfo.GetFixedInfo: PVSFixedFileInfo;
begin
  if GetInfo then
    Result          := fFixedInfo
  else
    Result          := nil;
end;

function TVersionInfo.GetInfo: boolean;
var
  p                 : PAnsiChar;
  t, wLength, wValueLength, wType: word;
  key               : string;

  varwLength, varwValueLength, varwType: word;
  varKey            : string;

  function GetVersionHeader( var p: PAnsiChar; var wLength, wValueLength, wType: word; var key: string ): Integer;
  var
    szKey           : PWideChar;
    baseP           : PAnsiChar;
  begin
    baseP           := p;
    wLength         := PWord( p )^;
    Inc( p, sizeof( word ) );
    wValueLength    := PWord( p )^;
    Inc( p, sizeof( word ) );
    wType           := PWord( p )^;
    Inc( p, sizeof( word ) );
    szKey           := PWideChar( p );
    Inc( p, ( lstrlenw( szKey ) + 1 ) * sizeof( WideChar ) );
    while Integer( p ) mod 4 <> 0 do
      Inc( p );
    result          := p - baseP;
    key             := szKey;
  end;

  procedure GetStringChildren( var base: PAnsiChar; len: word );
  var
    p, strBase      : PAnsiChar;
    t, wLength, wValueLength, wType, wStrLength, wStrValueLength, wStrType: word;
    key, value      : string;
    i, langID, codePage: Integer;

  begin
    p               := base;
    while ( p - base ) < len do
    begin
      t             := GetVersionHeader( p, wLength, wValueLength, wType, key );
      Dec( wLength, t );

      langID        := StrToInt( '$' + Copy( key, 1, 4 ) );
      codePage      := StrToInt( '$' + Copy( key, 5, 4 ) );

      strBase       := p;
      for i := 0 to fChildStrings.Count - 1 do
        fChildStrings.Objects[ i ].Free;
      fChildStrings.Clear;

      while ( p - strBase ) < wLength do
      begin
        t           := GetVersionHeader( p, wStrLength, wStrValueLength, wStrType, key );
        Dec( wStrLength, t );

        if wStrValueLength = 0 then
          value     := ''
        else
          value     := PWideChar( p );
        Inc( p, wStrLength );
        while Integer( p ) mod 4 <> 0 do
          Inc( p );

        fChildStrings.AddObject( key, TVersionStringValue.Create( value, langID, codePage ) )
      end
    end;
    base            := p
  end;

  procedure GetVarChildren( var base: PAnsiChar; len: word );
  var
    p, strBase      : PAnsiChar;
    t, wLength, wValueLength, wType: word;
    key             : string;
    v               : DWORD;

  begin
    p               := base;
    while ( p - base ) < len do
    begin
      t             := GetVersionHeader( p, wLength, wValueLength, wType, key );
      Dec( wLength, t );

      strBase       := p;
      fTranslations.Clear;

      while ( p - strBase ) < wLength do
      begin
        v           := PDWORD( p )^;
        Inc( p, sizeof( DWORD ) );
        fTranslations.Add( pointer( v ) );
      end
    end;
    base            := p
  end;

begin
  result            := False;
  if not Assigned( fFixedInfo ) then
    try
      p             := fVersionInfo;
      GetVersionHeader( p, wLength, wValueLength, wType, key );

      if wValueLength <> 0 then
      begin
        if PVSFixedFileInfo( p )^.dwSignature <> $FEEF04BD then
          raise EInvalidVersionResource.Create( 'Invalid version resource' );
        fFixedInfo  := PVSFixedFileInfo( p );

        Inc( p, wValueLength );
        while Integer( p ) mod 4 <> 0 do
          Inc( p );
      end
      else
        fFixedInfo  := nil;

      while wLength > ( p - fVersionInfo ) do
      begin
        t           := GetVersionHeader( p, varwLength, varwValueLength, varwType, varKey );
        Dec( varwLength, t );

        if varKey = 'StringFileInfo' then
          GetStringChildren( p, varwLength )
        else if varKey = 'VarFileInfo' then
          GetVarChildren( p, varwLength )
        else
          break;
      end;

      result        := True;
    except
      // A malformed resource: forget any part already parsed, so the next call does not take the
      // half-set fFixedInfo as proof of a valid resource ( it used to return True from then on ).
      on EInvalidVersionResource do
        fFixedInfo  := nil;
      // The resource is walked by the lengths it states: wrong ones lead outside it, or below zero
      on EAccessViolation do
        fFixedInfo  := nil;
      on EIntError do
        fFixedInfo  := nil;
    end
  else
    result          := True
end;

function TVersionInfo.GetKeyCount: Integer;
begin
  if GetInfo then
    result          := fChildStrings.Count
  else
    result          := 0;
end;

function TVersionInfo.GetKeyName( idx: Integer ): string;
begin
  if idx >= KeyCount then
    raise ERangeError.Create( 'Index out of range' )
  else
    result          := fChildStrings[ idx ];
end;

function TVersionInfo.GetKeyValue( const idx: string ): string;
var
  i                 : Integer;
begin
  if GetInfo then
  begin
    i               := fChildStrings.IndexOf( idx );
    if i <> -1 then
      result        := TVersionStringValue( fChildStrings.Objects[ i ] ).fValue
    else
      raise EInvalidVersionResource.Create( 'Key not found' )
  end
  else
    raise EInvalidVersionResource.Create( 'Key not found' )
end;

function FileVersionOf( AModule: THandle ): string;
begin
  var oInfo         := TVersionInfo.Create( AModule );
  try
    var pFixed      := oInfo.FixedFileInfo;
    if pFixed = nil then
      raise EInvalidVersionResource.CreateFmt( 'The version resource of %s cannot be read.', [ ExtractFileName( GetModuleName( AModule ) ) ] );
    Result          := Format( '%d.%d.%d.%d', [ HiWord( pFixed.dwFileVersionMS ), LoWord( pFixed.dwFileVersionMS ),
      HiWord( pFixed.dwFileVersionLS ), LoWord( pFixed.dwFileVersionLS ) ] );
  finally
    oInfo.Free;
  end;
end;

{ TVersionStringValue }

constructor TVersionStringValue.Create( const AValue: string; ALangID,
  ACodePage: Integer );
begin
  fValue            := AValue;
  fCodePage         := ACodePage;
  fLangID           := ALangID;
end;

end.

