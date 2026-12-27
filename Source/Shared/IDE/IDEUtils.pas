{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2005,2006 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit IDEUtils;

/// <summary>
/// Grab-bag of utility routines used throughout the DDevExtensions IDE plugin: file/registry
/// helpers, a string-to-integer hash table, a reusable bucket list, low-level
/// VMT and IInterface tricks and environment macro expansion ($ ( BDS ), $ ( PLATFORM ), ...).
/// </summary>

interface

uses
  Winapi.Windows, Winapi.ShlObj, System.SysUtils, System.Contnrs, System.Classes,
  System.Variants, System.StrUtils,
  PlatformAPI,
  ToolsAPI,
  Vcl.Forms, IDEHashLists;

/// <summary>Faster alternative to SysUtils.FileExists that excludes directories and avoids exception cost.</summary>
/// <param name="Filename">Path to test; empty gives False.</param>
/// <returns>True when Filename exists and is not a directory.</returns>
function FastFileExists( const Filename: string ): Boolean;
/// <summary>Returns Dir with a trailing path delimiter appended when missing.</summary>
/// <param name="Dir">Directory path; may be empty.</param>
/// <returns>Dir ending in a path delimiter, or empty when Dir is empty.</returns>
function IncludeTrailingPathDelimiter( const Dir: string ): string;
/// <summary>Returns Dir with any trailing path delimiter removed (preserving "C:\").</summary>
/// <param name="Dir">Directory path.</param>
/// <returns>Dir without a trailing delimiter; a bare drive keeps its "\".</returns>
function ExcludeTrailingPathDelimiter( const Dir: string ): string;
/// <summary>Returns the size in bytes of Filename without opening it.</summary>
/// <param name="Filename">File to query.</param>
/// <returns>The file size, or 0 when the file is missing.</returns>
function GetFileSizeByName( const Filename: string ): Int64;
/// <summary>Generates a unique temporary filename in the user temp directory using Base as the prefix.</summary>
/// <exception cref="EOSError">Raised when GetTempFileName fails.</exception>
/// <param name="Base">Prefix for the temporary file name.</param>
/// <returns>Full path of the new, empty temporary file.</returns>
function GetTempName( const Base: string ): string;

/// <summary>Case-insensitive AnsiStartsText wrapper.</summary>
/// <param name="SubStr">Prefix to look for.</param>
/// <param name="S">String to test.</param>
/// <returns>True when S starts with SubStr, ignoring case.</returns>
function StartsText( const SubStr, S: string ): Boolean;
/// <summary>Case-insensitive AnsiEndsText wrapper.</summary>
/// <param name="SubStr">Suffix to look for.</param>
/// <param name="S">String to test.</param>
/// <returns>True when S ends with SubStr, ignoring case.</returns>
function EndsText( const SubStr, S: string ): Boolean;

/// <summary>True when Value matches any element of Values (case-insensitive).</summary>
/// <param name="Value">String to look for.</param>
/// <param name="Values">Candidates.</param>
/// <returns>True when Value equals one of Values, ignoring case.</returns>
function InArray( const Value: string; const Values: array of string ): Boolean;

/// <summary>Locates a TCustomForm by name and/or class name. Pass empty strings to match any.</summary>
/// <param name="AFormName">Form Name to match, ignoring case; empty matches any.</param>
/// <param name="AFormClassName">Class name to match; empty matches any.</param>
/// <returns>The first matching form, or nil.</returns>
function FindForm( const AFormName, AFormClassName: string ): TCustomForm;
/// <summary>True when AObject's class hierarchy contains a class whose name matches AClassName.</summary>
/// <param name="AObject">Object to test; nil gives False.</param>
/// <param name="AClassName">Class name to look for.</param>
/// <returns>True when the class of AObject, or one of its ancestors, has that name.</returns>
function InheritsFromClassName( AObject: TObject; const AClassName: string ): Boolean;

const
  /// <summary>Number of preallocated cache slots used by the string hash tables (see IDEHashLists).</summary>
  MaxCacheItems     = IDEHashLists.MaxCacheItems;
  /// <summary>Number of buckets used by TCustomBucketList (see IDEHashLists).</summary>
  MaxBucketItems    = IDEHashLists.MaxBucketItems;
  /// <summary>Re-export of IDEHashLists.bl2.</summary>
  bl2               = IDEHashLists.bl2;
  /// <summary>Re-export of IDEHashLists.bl4.</summary>
  bl4               = IDEHashLists.bl4;
  /// <summary>Re-export of IDEHashLists.bl8.</summary>
  bl8               = IDEHashLists.bl8;
  /// <summary>Re-export of IDEHashLists.bl16.</summary>
  bl16              = IDEHashLists.bl16;
  /// <summary>Re-export of IDEHashLists.bl32.</summary>
  bl32              = IDEHashLists.bl32;
  /// <summary>Re-export of IDEHashLists.bl64.</summary>
  bl64              = IDEHashLists.bl64;
  /// <summary>Re-export of IDEHashLists.bl128.</summary>
  bl128             = IDEHashLists.bl128;
  /// <summary>Re-export of IDEHashLists.bl256.</summary>
  bl256             = IDEHashLists.bl256;

type
  /// <summary>Re-export of IDEHashLists.THashValue.</summary>
  THashValue = IDEHashLists.THashValue;
  /// <summary>Re-export of IDEHashLists.PStringIntegerItem.</summary>
  PStringIntegerItem = IDEHashLists.PStringIntegerItem;
  /// <summary>Re-export of IDEHashLists.TStringIntegerItem.</summary>
  TStringIntegerItem = IDEHashLists.TStringIntegerItem;
  /// <summary>Re-export of IDEHashLists.TStringIntegerHash.</summary>
  TStringIntegerHash = IDEHashLists.TStringIntegerHash;
  /// <summary>Re-export of IDEHashLists.PBucketListItem.</summary>
  PBucketListItem = IDEHashLists.PBucketListItem;
  /// <summary>Re-export of IDEHashLists.TBucketListItem.</summary>
  TBucketListItem = IDEHashLists.TBucketListItem;
  /// <summary>Re-export of IDEHashLists.TBucketProc.</summary>
  TBucketProc = IDEHashLists.TBucketProc;
  /// <summary>Re-export of IDEHashLists.TCustomBucketList.</summary>
  TCustomBucketList = IDEHashLists.TCustomBucketList;
  /// <summary>Re-export of IDEHashLists.TBucketListSizes.</summary>
  TBucketListSizes = IDEHashLists.TBucketListSizes;
  /// <summary>Re-export of IDEHashLists.TBucketList.</summary>
  TBucketList = IDEHashLists.TBucketList;

/// <summary>Computes a hash of AItem in the range 0..MaxBucketItems-1 (delegates to IDEHashLists.HashString).</summary>
/// <param name="AItem">String to hash.</param>
/// <returns>Bucket index in 0..MaxBucketItems-1.</returns>
function HashString( const AItem: string ): Integer;

/// <summary>Performs a colour-keyed StretchBlt by composing the foreground onto the destination through a mask.</summary>
/// <param name="DstDC">Destination device context.</param>
/// <param name="DstX">Destination left.</param>
/// <param name="DstY">Destination top.</param>
/// <param name="DstW">Destination width.</param>
/// <param name="DstH">Destination height.</param>
/// <param name="SrcDC">Source device context; its map mode is set to the destination's.</param>
/// <param name="SrcX">Source left.</param>
/// <param name="SrcY">Source top.</param>
/// <param name="SrcW">Source width.</param>
/// <param name="SrcH">Source height.</param>
/// <param name="Palette">Palette to realise, or 0 for none.</param>
/// <param name="TransparentColor">Source colour drawn as transparent.</param>
procedure StretchBltTransparent( DstDC: HDC; DstX, DstY, DstW, DstH: Integer;
  SrcDC: HDC; SrcX, SrcY, SrcW, SrcH: Integer; Palette: HPALETTE;
  TransparentColor: TColorRef );

/// <summary>Returns the module handle that owns the specified code address.</summary>
/// <param name="Addr">Code or data address.</param>
/// <returns>Handle of the module containing Addr, or 0 when Addr is nil or in no module.</returns>
function ModuleFromAddr( const Addr: Pointer ): HMODULE;
/// <summary>Builds a TNotifyEvent value from raw Data and Code pointers.</summary>
/// <param name="Data">Instance pointer ( Self ).</param>
/// <param name="Code">Method address.</param>
/// <returns>The combined method pointer.</returns>
function MakeNotifyEvent( Data, Code: Pointer ): TNotifyEvent;

/// <summary>
/// Recovers the underlying Delphi TObject from an interface reference by inspecting the
/// thunk that QueryInterface uses to compute Self ( Win32 ), else through the RTL's cast GUID.
/// </summary>
/// <param name="Intf">Interface reference; may be nil.</param>
/// <returns>The implementing object, or nil when Intf is nil or not implemented by a Delphi object:
/// callers check for nil.</returns>
function DelphiInterfaceToObject( const Intf: IInterface ): TObject;

/// <summary>Variant-to-Integer conversion that returns Default on null/empty/invalid values.</summary>
/// <param name="V">Value to convert.</param>
/// <param name="Default">Returned for empty, null, empty-string or unconvertible values.</param>
/// <returns>The converted value.</returns>
function VarToIntDef( const V: Variant; Default: Integer ): Integer;
/// <summary>Variant-to-Boolean conversion that returns Default on null/empty/invalid values.</summary>
/// <param name="V">Value to convert.</param>
/// <param name="Default">Returned for empty, null, empty-string or unconvertible values.</param>
/// <returns>The converted value.</returns>
function VarToBoolDef( const V: Variant; Default: Boolean ): Boolean;
/// <summary>Variant-to-string conversion that returns Default on null/empty/invalid values.</summary>
/// <param name="V">Value to convert.</param>
/// <param name="Default">Returned for empty, null or unconvertible values.</param>
/// <returns>The converted value.</returns>
function VarToStrDef( const V: Variant; const Default: string ): string;

/// <summary>Wraps Filename in double quotes when it contains spaces, dashes or pluses.</summary>
/// <param name="Filename">File name to quote.</param>
/// <returns>Filename in double quotes when it needs them and is not already quoted; otherwise unchanged.</returns>
function QuoteFilename( const Filename: string ): string;
/// <summary>Strips matching surrounding double quotes from S.</summary>
/// <param name="S">String to dequote.</param>
/// <returns>S without its surrounding double quotes, or S unchanged.</returns>
function Dequote( const S: string ): string;

/// <summary>Splits a semicolon-delimited path list into List, optionally skipping duplicates and stripping quotes.</summary>
/// <param name="List">Receives the paths; existing lines are kept.</param>
/// <param name="Paths">Semicolon-separated path list.</param>
/// <param name="DeleteDuplicates">True to skip a path already in List.</param>
procedure SplitPaths( List: TStrings; const Paths: string; DeleteDuplicates: Boolean = False ); // removes quotes
/// <summary>Joins List using Delim, quoting individual paths that contain spaces.</summary>
/// <param name="List">Paths to join.</param>
/// <param name="Delim">Separator.</param>
/// <returns>The joined list.</returns>
function ConcatPaths( List: TStrings; const Delim: string ): string; // add quotes where necessary
/// <summary>Joins List using Delim without quoting any of the entries.</summary>
/// <param name="List">Items to join.</param>
/// <param name="Delim">Separator.</param>
/// <returns>The joined list.</returns>
function ConcatList( List: TStrings; const Delim: string ): string;
/// <summary>Convenience helper that splits Paths and re-joins it with Separator (no quoting, duplicates removed).</summary>
/// <param name="Paths">Semicolon-separated path list.</param>
/// <param name="Separator">Separator for the result.</param>
/// <returns>The de-duplicated, re-joined list.</returns>
function SplitAndConcatList( const Paths, Separator: string ): string;

/// <summary>Gives the IDE's own projects folder, <c>$(BDSPROJECTSDIR)</c> ( see <c>IdeFolders.TryGetIdeFolder</c> ).</summary>
/// <param name="ADir">Receives the folder; empty when it is not known.</param>
/// <returns>False when the IDE's value is not known.</returns>
function GetBDSProjectsDir( out ADir: string ): Boolean;
/// <summary>Expands $(NAME) macros (BDS, PLATFORM, CONFIG, BDSPROJECTSDIR, environment variables) inside Path.</summary>
/// <param name="Path">Source path containing $(NAME) tokens.</param>
/// <param name="Project">Optional project used to resolve PLATFORM/CONFIG; defaults to the active project.</param>
/// <returns>Path with every known macro replaced.  PLATFORM and CONFIG come from the project before the
/// environment; an unknown macro is left as written ( see DirMacros.ExpandDirMacroText ).</returns>
function ExpandDirMacros( const Path: string; Project: IOTAProject = nil ): string;

var
  /// <summary>Application directory (folder containing the running executable). Initialised at unit start.</summary>
  AppDir            : string;

implementation

uses
  IDEHooks, DirMacros, IdeFolders, VariantDefaults;

function FindForm( const AFormName, AFormClassName: string ): TCustomForm;
var
  I                 : Integer;
begin
  for I := 0 to Screen.FormCount - 1 do
  begin
    Result          := Screen.Forms[ I ];
    if ( AFormName = '' ) or SameText( Result.Name, AFormName ) then
      if ( AFormClassName = '' ) or Result.ClassNameIs( AFormClassName ) then
        Exit;
  end;
  Result            := nil;
end;

function InheritsFromClassName( AObject: TObject; const AClassName: string ): Boolean;
var
  Cls               : TClass;
begin
  if AObject <> nil then
  begin
    Cls             := AObject.ClassType;
    Result          := True;
    while Cls <> nil do
    begin
      if Cls.ClassNameIs( AClassName ) then
        Exit;
      Cls           := Cls.ClassParent;
    end;
  end;
  Result            := False;
end;

const
  /// <summary>The RTL's object-cast interface ID; System.ObjCastGUID is implementation-private.</summary>
  cObjCastGUID      : TGUID = '{CEDF24DE-80A4-447D-8C75-EB871DC121FD}';

function DelphiInterfaceToObject( const Intf: IInterface ): TObject;
{$IFDEF CPUX86}
//{$IFDEF COMPILER14_UP}
//begin
//  Result := Intf as TObject;    uses QueryInterface which is slow and goes through all supported interfaces before matching with ObjCastGUID
//end;
//{$ELSE}
type
  PEntry = ^TEntry;
  TEntry = packed record
    case Byte of
      // register:
      0: ( // add eax, -i8
        AddEAXShort: Word; // $83 $C0
        ShortOffset: Shortint; // -i8
        );
      1: ( // add eax, -i32
        AddEAXLong: Byte; // $05
        LongOffset: Longint; // -i32
        );
      // stdcall, safecall, cdecl, pascal:
      2: ( // add dword ptr [esp+$04], -i8
        AddArgShort: LongWord; // $83 $44 $24 $04
        ArgShortOffset: Shortint; // -i8
        );
      3: ( // add [esp+$04], -i32
        AddArgLong: LongWord; // $81 $44 $24 $04
        ArgLongOffset: Longint; // -i32
        );
  end;

var
  P                 : PEntry;
{$ENDIF CPUX86}
begin
  Result            := nil;
  if ( Intf = nil ) then
    Exit;

{$IFDEF CPUX86}
  // Fast path on Win32: decode the x86 interface thunk that adjusts Self.
  P                 := PEntry( Pointer( Pointer( Intf )^ )^ );
  if P <> nil then
  begin
    // stdcall, safecall, cdecl, pascal:
    if P^.AddArgShort = $04244483 then
      Result        := TObject( PAnsiChar( Intf ) + P^.ArgShortOffset )
    else if P^.AddArgLong = $04244481 then
      Result        := TObject( PAnsiChar( Intf ) + P^.ArgLongOffset )

      // register:
    else if P^.AddEAXShort = $C083 then
      Result        := TObject( PAnsiChar( Intf ) + P^.ShortOffset )
    else if P^.AddEAXLong = $05 then
      Result        := TObject( PAnsiChar( Intf ) + P^.LongOffset );
    // A QueryInterface that starts "push ebp; mov ebp, esp" is no thunk: the interface pointer was
    // once returned as the object, which for a C++ object is not a TObject at all.  Such an
    // interface now goes to the cast GUID below, which answers nil for anything but a Delphi object.
  end;
  if ( Result <> nil ) then
    Exit;
{$ENDIF CPUX86}

  // Every Delphi object answers the RTL cast GUID; this is the only path on Win64, whose
  // interface thunks ( add rcx, ... ) the x86 decoder above does not recognise.
  var oObject: TObject := nil;
  if ( Intf.QueryInterface( cObjCastGUID, oObject ) = S_OK ) then
    Result          := oObject;
end;

function MakeNotifyEvent( Data, Code: Pointer ): TNotifyEvent;
begin
  TMethod( Result ).Data := Data;
  TMethod( Result ).Code := Code;
end;

function VarToIntDef( const V: Variant; Default: Integer ): Integer;
begin
  Result            := VariantDefaults.VarToIntDef( V, Default );
end;

function VarToBoolDef( const V: Variant; Default: Boolean ): Boolean;
begin
  Result            := VariantDefaults.VarToBoolDef( V, Default );
end;

function VarToStrDef( const V: Variant; const Default: string ): string;
begin
  Result            := VariantDefaults.VarToStrDef( V, Default );
end;

function HashString( const AItem: string ): Integer;
begin
  Result            := IDEHashLists.HashString( AItem );
end;

{------------------------------------------------------------------------------}

function FastFileExists( const Filename: string ): Boolean;
begin
  if Filename <> '' then
    Result          := ( GetFileAttributes( Pointer( Filename ) ) and FILE_ATTRIBUTE_DIRECTORY = 0 )
  else
    Result          := False;
end;

function IncludeTrailingPathDelimiter( const Dir: string ): string;
begin
  if ( Dir <> '' ) and not ( Dir[ Length( Dir ) ] in [ '/', '\' ] ) then
    Result          := Dir + PathDelim
  else
    Result          := Dir;
end;

function ExcludeTrailingPathDelimiter( const Dir: string ): string;
begin
  if ( Dir <> '' ) and ( Dir[ Length( Dir ) ] in [ '/', '\' ] ) then
    Result          := Copy( Dir, 1, Length( Dir ) - 1 )
  else
    Result          := Dir;
  if ( Result <> '' ) and ( Result[ Length( Result ) ] = ':' ) then
    Result          := Result + '\';
end;

function GetFileSizeByName( const Filename: string ): Int64;
var
  Handle            : THandle;
  FindData          : TWin32FindData;
begin
  Handle            := FindFirstFile( Pointer( FileName ), FindData );
  if Handle <> INVALID_HANDLE_VALUE then
  begin
    Winapi.Windows.FindClose( Handle );
    Result          := Int64( FindData.nFileSizeHigh ) shl 32 or FindData.nFileSizeLow;
  end
  else
    Result          := 0;
end;

function GetTempName( const Base: string ): string;
var
  BufSize           : Cardinal;
  Dir               : string;
  Buffer            : array[ 0..MAX_PATH ] of Char;
begin
  BufSize           := GetTempPath( 0, nil );
  SetLength( Dir, BufSize );
  GetTempPath( BufSize, PChar( Dir ) );
  Result            := PChar( Dir ); // truncate at #0
  if GetTempFileName( PChar( Dir ), PChar( Base ), 0, PChar( @Buffer[ 0 ] ) ) <> 0 then
    Result          := Buffer
  else
    RaiseLastOSError;
end;

function StartsText( const SubStr, S: string ): Boolean;
begin
  Result            := AnsiStartsText( SubStr, S );
end;

function EndsText( const SubStr, S: string ): Boolean;
begin
  Result            := AnsiEndsText( SubStr, S );
end;

procedure StretchBltTransparent( DstDC: HDC; DstX, DstY, DstW, DstH: Integer;
  SrcDC: HDC; SrcX, SrcY, SrcW, SrcH: Integer; Palette: HPALETTE;
  TransparentColor: TColorRef );
var
  Color             : TColorRef;
  bmAndBack, bmAndObject, bmAndMem, bmSave: HBITMAP;
  bmBackOld, bmObjectOld, bmMemOld, bmSaveOld: HBITMAP;
  MemDC, BackDC, ObjectDC, SaveDC: HDC;
  palDst, palMem, palSave, palObj: HPALETTE;
begin
  BackDC            := CreateCompatibleDC( DstDC );
  ObjectDC          := CreateCompatibleDC( DstDC );
  MemDC             := CreateCompatibleDC( DstDC );
  SaveDC            := CreateCompatibleDC( DstDC );

  bmAndObject       := CreateBitmap( SrcW, SrcH, 1, 1, nil );
  bmAndBack         := CreateBitmap( SrcW, SrcH, 1, 1, nil );
  bmAndMem          := CreateCompatibleBitmap( DstDC, DstW, DstH );
  bmSave            := CreateCompatibleBitmap( DstDC, SrcW, SrcH );

  bmBackOld         := SelectObject( BackDC, bmAndBack );
  bmObjectOld       := SelectObject( ObjectDC, bmAndObject );
  bmMemOld          := SelectObject( MemDC, bmAndMem );
  bmSaveOld         := SelectObject( SaveDC, bmSave );

  palDst            := 0;
  palMem            := 0;
  palSave           := 0;
  palObj            := 0;
  if Palette <> 0 then
  begin
    palDst          := SelectPalette( DstDC, Palette, True );
    RealizePalette( DstDC );
    palSave         := SelectPalette( SaveDC, Palette, False );
    RealizePalette( SaveDC );
    palObj          := SelectPalette( ObjectDC, Palette, False );
    RealizePalette( ObjectDC );
    palMem          := SelectPalette( MemDC, Palette, True );
    RealizePalette( MemDC );
  end;

  SetMapMode( SrcDC, GetMapMode( DstDC ) );
  SetMapMode( SaveDC, GetMapMode( DstDC ) );

  BitBlt( SaveDC, 0, 0, SrcW, SrcH, SrcDC, SrcX, SrcY, SRCCOPY );

  Color             := SetBkColor( SaveDC, TransparentColor );
  BitBlt( ObjectDC, 0, 0, SrcW, SrcH, SaveDC, 0, 0, SRCCOPY );

  SetBkColor( SaveDC, Color );
  BitBlt( BackDC, 0, 0, SrcW, SrcH, ObjectDC, 0, 0, NOTSRCCOPY );
  BitBlt( MemDC, 0, 0, DstW, DstH, DstDC, DstX, DstY, SRCCOPY );
  StretchBlt( MemDC, 0, 0, DstW, DstH, ObjectDC, 0, 0, SrcW, SrcH, SRCAND );
  BitBlt( SaveDC, 0, 0, SrcW, SrcH, BackDC, 0, 0, SRCAND );
  StretchBlt( MemDC, 0, 0, DstW, DstH, SaveDC, 0, 0, SrcW, SrcH, SRCPAINT );
  BitBlt( DstDC, DstX, DstY, DstW, DstH, MemDC, 0, 0, SRCCOPY );

  if Palette <> 0 then
  begin
    SelectPalette( MemDC, palMem, False );
    SelectPalette( ObjectDC, palObj, False );
    SelectPalette( SaveDC, palSave, False );
    SelectPalette( DstDC, palDst, True );
  end;
  DeleteObject( SelectObject( BackDC, bmBackOld ) );
  DeleteObject( SelectObject( ObjectDC, bmObjectOld ) );
  DeleteObject( SelectObject( MemDC, bmMemOld ) );
  DeleteObject( SelectObject( SaveDC, bmSaveOld ) );

  DeleteDC( MemDC );
  DeleteDC( BackDC );
  DeleteDC( ObjectDC );
  DeleteDC( SaveDC );
end;

function ModuleFromAddr( const Addr: Pointer ): HMODULE;
begin
  if Addr = nil then
    Result          := 0
  else
    Result          := HMODULE( FindHInstance( Addr ) ); // optimised by IDE Fix Pack
end;

function InArray( const Value: string; const Values: array of string ): Boolean;
var
  i                 : Integer;
begin
  Result            := True;
  for i := 0 to High( Values ) do
    if AnsiCompareText( Value, Values[ i ] ) = 0 then
      Exit;
  Result            := False;
end;

function QuoteFilename( const Filename: string ): string;
begin
  if ( Pos( ' ', Filename ) > 0 ) or ( Pos( '-', Filename ) > 0 ) or ( Pos( '+', Filename ) > 0 ) then
  begin
    if Filename[ 1 ] <> '"' then
      Result        := '"' + Filename + '"'
    else
      Result        := Filename;
  end
  else
    Result          := Filename;
end;

function Dequote( const S: string ): string;
begin
  if ( Length( S ) > 1 ) and ( S[ 1 ] = '"' ) and ( S[ Length( S ) ] = '"' ) then
    Result          := Copy( S, 2, Length( S ) - 2 )
  else
    Result          := S;
end;

procedure SplitPaths( List: TStrings; const Paths: string; DeleteDuplicates: Boolean );
var
  Start, i          : Integer;
  Dir               : string;
begin
  Start             := 1;
  for i := 1 to Length( Paths ) do
  begin
    if Paths[ i ] = ';' then
    begin
      Dir           := Copy( Paths, Start, i - Start );
      if Dir <> '' then
      begin
        if Dir[ 1 ] = '"' then
          Dir       := Dequote( Dir );
        if not DeleteDuplicates or ( List.IndexOf( Dir ) = -1 ) then
          List.Add( Dir );
      end;
      Start         := i + 1;
    end;
  end;
  if Start <= Length( Paths ) then
  begin
    Dir             := Copy( Paths, Start, MaxInt );
    if Dir <> '' then
    begin
      if Dir[ 1 ] = '"' then
        Dir         := Dequote( Dir );
      if not DeleteDuplicates or ( List.IndexOf( Dir ) = -1 ) then
        List.Add( Dir );
    end;
  end;
end;

function ConcatPaths( List: TStrings; const Delim: string ): string;
var
  i                 : Integer;
begin
  Result            := '';
  if List.Count > 0 then
  begin
    Result          := QuoteFilename( List[ 0 ] );
    for i := 1 to List.Count - 1 do
      Result        := Result + Delim + QuoteFilename( List[ i ] );
  end;
end;

function ConcatList( List: TStrings; const Delim: string ): string;
var
  i, Len, DelimLen  : Integer;
  S                 : string;
  P                 : PChar;
begin
  DelimLen          := Length( Delim );
  Len               := 0;
  if List.Count > 0 then
  begin
    Inc( Len, Length( List[ 0 ] ) );
    for i := 1 to List.Count - 1 do
      Inc( Len, DelimLen + Length( List[ i ] ) );
  end;
  SetLength( Result, Len );
  P                 := Pointer( Result );
  for i := 0 to List.Count - 1 do
  begin
    if ( i > 0 ) and ( DelimLen > 0 ) then
    begin
      Move( Pointer( Delim )^, P^, DelimLen * SizeOf( Char ) );
      Inc( P, DelimLen );
    end;
    S               := List[ i ];
    Len             := Length( S );
    if Len > 0 then
    begin
      Move( Pointer( S )^, P^, Len * SizeOf( Char ) );
      Inc( P, Len );
    end;
  end;
end;

function SplitAndConcatList( const Paths, Separator: string ): string;
var
  List              : TStrings;
begin
  List              := TStringList.Create;
  try
    SplitPaths( List, Paths, True );
    Result          := ConcatList( List, Separator );
  finally
    List.Free;
  end;
end;

function GetBDSProjectsDir( out ADir: string ): Boolean;
begin
  Result            := TryGetIdeFolder( EnvironmentProjectFile( ( BorlandIDEServices as IOTAServices ).GetBaseRegistryKey ),
    'BDSPROJECTSDIR', ADir );
end;

function ExpandDirMacros( const Path: string; Project: IOTAProject ): string;
begin
  var oProject      := Project;
  if oProject = nil then
    oProject        := GetActiveProject;

  Result            := ExpandDirMacroText( Path,
    function( const Name: string; out Value: string ): Boolean
    begin
      Result        := True;
      // The project's own values first: a machine-wide PLATFORM or CONFIG variable ( some OEM
      // images set PLATFORM ) must not decide which folders are searched.
      if Name = 'PLATFORM' then
      begin
        if oProject <> nil then
          Value     := oProject.CurrentPlatform
        else
          Value     := cWin32Platform;
        Exit;
      end;
      if Name = 'CONFIG' then
      begin
        if oProject <> nil then
          Value     := oProject.CurrentConfiguration
        else
          Value     := 'Debug';
        Exit;
      end;

      Value         := GetEnvironmentVariable( Name );
      if Value <> '' then
        Exit;

      if ( Name = 'BDS' ) or ( Name = 'BCB' ) or ( Name = 'DELPHI' ) then
        Value       := ExtractFileDir( AppDir )
      else if Name = 'BDSPROJECTSDIR' then
        Result      := GetBDSProjectsDir( Value )
      else
        Result      := False;
    end );
end;

procedure Init;
var
  MainModuleName    : string;
begin
  MainModuleName    := GetModuleName( 0 );
  AppDir            := ExtractFileDir( MainModuleName );
end;

initialization
  Init;

end.

