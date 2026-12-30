unit DocModuleHandler;

/// <summary>
/// Re-declares enough of Delphi's internal Docmodul.TDocModule that plug-ins can call its
/// non-public methods, by resolving the VMT slots and exported symbols at runtime. Used by FrmReloadFiles to
/// trigger reloads without going through the limited public ToolsAPI.
/// </summary>

interface

uses
  System.Classes;

type
  /// <summary>
  /// Mirror of Docmodul.TDocModule. The real class is implemented inside coreide_bpl; this
  /// surrogate exposes the methods we need by dispatching through the virtual method table at
  /// runtime (see DocModuleVirtMethods array).
  /// </summary>
  TDocModule = class( TObject )
  public
    /// <summary>Returns True if the file's date on disk differs from the loaded copy.</summary>
    /// <returns>True if the file on disk has changed since it was loaded.</returns>
    function CheckFileDate: Boolean;
    /// <summary>Returns True if the IDE believes this module can safely be reloaded.</summary>
    /// <returns>True if the module can be reloaded.</returns>
    function CanReloadFile: Boolean;
    /// <summary>Returns True if the in-memory copy is dirty.</summary>
    /// <returns>True if the module has unsaved changes.</returns>
    function GetModified: Boolean;
    /// <summary>Re-reads the module from disk via the IDE's standard reload mechanism.</summary>
    procedure ReloadFile;
    /// <summary>Returns the absolute file name backing the module.</summary>
    /// <returns>The module's file name.</returns>
    function GetFileName: string;
    /// <summary>Returns the form name associated with the module, or empty for code-only units.</summary>
    /// <returns>The form name, or an empty string for a unit without a form.</returns>
    function GetFormName: string;
    /// <summary>True if the module owns a form/datamodule.</summary>
    /// <returns>True if the module has a form or data module.</returns>
    function HasForm: Boolean;
    /// <summary>Adds the open modules that depend on this one, such as the forms that inherit from its form: while there
    /// are any, the IDE does not reload it.</summary>
    /// <param name="AModules">The list the TDocModule items are added to.</param>
    procedure GetDependentModules( AModules: TList );
    /// <summary>Returns the IDE's internal "code IDocModule" interface implementation.</summary>
    /// <returns>The IDE object that implements the module's code IDocModule.</returns>
    function GetCodeIDocModule: TInterfacedObject;

    /// <summary>True if the in-memory copy is dirty.</summary>
    property IsModified: Boolean read GetModified;
    /// <summary>Absolute file name backing the module.</summary>
    property FileName: string read GetFileName;
  end;

var
  /// <summary>Pointer to the IDE's global module list (Docmodul.ModuleList).</summary>
  ModuleListP       : ^TList;

/// <summary>
/// Resolves the IDE export symbols and VMT offsets that this surrogate class layer needs.
/// Must be called once before any TDocModule member is invoked.
/// </summary>
/// <returns>True on success; False if a symbol or offset cannot be located, which a message says once the IDE has
/// started.</returns>
function InitDocModuleHandler: Boolean;

implementation

{$IFDEF CPUX86}

uses
  Winapi.Windows, System.SysUtils, Vcl.Dialogs, Hooking, IDEHooks;

procedure Docmodul_ModuleListAddr;
  external coreide_bpl name '@Docmodul@ModuleList';

type
  TDocModuleVirtMethodType = (
    mCheckFileDate,
    mCanReloadFile,
    mGetModified,
    mReloadFile,
    mGetFileName,
    mHasForm,
    mGetFormName,
    mGetDependentModules
    );

  TDocModuleVirtMethodRec = record
  public
    Import: PAnsiChar;
    VmtOffset: Integer;
    Addr: Pointer;
    function CallBoolean( Instance: TDocModule ): Boolean;
    function CallString( Instance: TDocModule ): string;
    procedure Call( Instance: TDocModule );
    procedure Call1( Instance: TDocModule; P1: Pointer );
  end;

{$J+}
const
  DocModuleVirtMethods: array[ TDocModuleVirtMethodType ] of TDocModuleVirtMethodRec = (
    ( Import: '@Docmodul@TDocModule@CheckFileDate$qqrv' ),
    ( Import: '@Docmodul@TDocModule@CanReloadFile$qqrv' ),
    ( Import: '@Docmodul@TDocModule@GetModified$qqrv' ),
    ( Import: '@Docmodul@TDocModule@ReloadFile$qqrv' ),
    ( Import: '@Docmodul@TDocModule@GetFileName$qqrv' ),
    ( Import: '@Docmodul@TDocModule@HasForm$qqrv' ),
    ( Import: '@Docmodul@TDocModule@GetFormName$qqrv' ),
    ( Import: '@Docmodul@TDocModule@GetDependentModules$qqrp20System@Classes@TList' )
    );
{$J-}

{ TDocModule }

procedure ClassTDocModule;
  external coreide_bpl name '@Docmodul@TDocModule@';

function TDocModule.GetCodeIDocModule: TInterfacedObject;
  external coreide_bpl name '@Docmodul@TDocModule@GetCodeIDocModule$qqrv';

function TDocModule.CanReloadFile: Boolean;
begin
  Result            := DocModuleVirtMethods[ mCanReloadFile ].CallBoolean( Self );
end;

function TDocModule.CheckFileDate: Boolean;
begin
  Result            := DocModuleVirtMethods[ mCheckFileDate ].CallBoolean( Self );
end;

function TDocModule.GetFileName: string;
begin
  Result            := DocModuleVirtMethods[ mGetFileName ].CallString( Self );
end;

function TDocModule.GetFormName: string;
begin
  Result            := DocModuleVirtMethods[ mGetFormName ].CallString( Self );
end;

function TDocModule.GetModified: Boolean;
begin
  Result            := DocModuleVirtMethods[ mGetModified ].CallBoolean( Self );
end;

function TDocModule.HasForm: Boolean;
begin
  Result            := DocModuleVirtMethods[ mHasForm ].CallBoolean( Self );
end;

procedure TDocModule.GetDependentModules( AModules: TList );
begin
  DocModuleVirtMethods[ mGetDependentModules ].Call1( Self, AModules );
end;

procedure TDocModule.ReloadFile;
begin
  DocModuleVirtMethods[ mReloadFile ].Call( Self );
end;

{ TDocModuleVirtMethodRec }

function TDocModuleVirtMethodRec.CallBoolean( Instance: TDocModule ): Boolean;
asm
  jmp TDocModuleVirtMethodRec.Call
end;

function TDocModuleVirtMethodRec.CallString( Instance: TDocModule ): string;
asm
  jmp TDocModuleVirtMethodRec.Call1 // String is passed as second parameter (EDX)
end;

procedure TDocModuleVirtMethodRec.Call( Instance: TDocModule );
asm
  xchg eax, edx
  mov edx, [edx].TDocModuleVirtMethodRec.&VmtOffset
  mov ecx, [eax]
  jmp [ecx+edx]
end;

procedure TDocModuleVirtMethodRec.Call1( Instance: TDocModule; P1: Pointer );
asm
  push ebx
  mov ebx, [edx]
  add ebx, [eax].TDocModuleVirtMethodRec.&VmtOffset

  mov eax, edx
  mov edx, ecx
  call [ebx]

  pop ebx
end;

/// <summary>Says that Reload Changed Files is off, once the IDE has started: a box while the DLL loads would hold the
/// IDE up behind its splash screen.</summary>
/// <param name="Problem">What was not found.</param>
procedure ReportUnsupportedIde( const Problem: string );
begin
  TThread.ForceQueue( nil,
    procedure
    begin
      MessageDlg( 'DDevExtensions: Reload Changed Files does not work with this version of the IDE, so the IDE asks ' +
        'about changed files itself.' + sLineBreak + sLineBreak + Problem, mtError, [ mbOk ], 0 );
    end );
end;

function InitDocModuleHandler: Boolean;
var
  DocModuleClass    : TClass;
  CoreIdeLib        : THandle;
  MethTyp           : TDocModuleVirtMethodType;
  VmtIndex          : Integer;
begin
  Result            := False;

  ModuleListP       := GetActualAddr( @Docmodul_ModuleListAddr );
  DocModuleClass    := TClass( GetActualAddr( @ClassTDocModule ) );

  CoreIdeLib        := GetModuleHandle( coreide_bpl );
  for MethTyp := Low( DocModuleVirtMethods ) to High( DocModuleVirtMethods ) do
  begin
    DocModuleVirtMethods[ MethTyp ].Addr := GetProcAddress( CoreIdeLib, DocModuleVirtMethods[ MethTyp ].Import );
    if DocModuleVirtMethods[ MethTyp ].Addr = nil then
    begin
      ReportUnsupportedIde( Format( 'Import symbol "%s" not found in "%s"',
        [ AnsiString( DocModuleVirtMethods[ MethTyp ].Import ), coreide_bpl ] ) );
      Exit;
    end;
  end;

  for VmtIndex := 0 to GetVirtualMethodCount( DocModuleClass ) - 1 do
    for MethTyp := Low( DocModuleVirtMethods ) to High( DocModuleVirtMethods ) do
      if GetVirtualMethod( DocModuleClass, VmtIndex ) = DocModuleVirtMethods[ MethTyp ].Addr then
        DocModuleVirtMethods[ MethTyp ].VmtOffset := VmtIndex * SizeOf( Pointer );

  for MethTyp := Low( DocModuleVirtMethods ) to High( DocModuleVirtMethods ) do
  begin
    if DocModuleVirtMethods[ MethTyp ].VmtOffset = 0 then
    begin
      ReportUnsupportedIde( 'Error getting VMT offsets for TDocModule' );
      Exit;
    end;
  end;

  Result            := True;
end;

{$ELSE} // not CPUX86 — Win64 compile-only stubs so FrmReloadFiles still builds

function InitDocModuleHandler: Boolean;
begin
  Result            := False;
end;

function TDocModule.CheckFileDate: Boolean;
begin
  Result            := False;
end;

function TDocModule.CanReloadFile: Boolean;
begin
  Result            := False;
end;

function TDocModule.GetModified: Boolean;
begin
  Result            := False;
end;

procedure TDocModule.ReloadFile;
begin
end;

function TDocModule.GetFileName: string;
begin
  Result            := '';
end;

function TDocModule.GetFormName: string;
begin
  Result            := '';
end;

function TDocModule.HasForm: Boolean;
begin
  Result            := False;
end;

procedure TDocModule.GetDependentModules( AModules: TList );
begin
end;

function TDocModule.GetCodeIDocModule: TInterfacedObject;
begin
  Result            := nil;
end;

{$ENDIF}

end.

