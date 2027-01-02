/// <summary>
/// Registers the Start Parameter toolbar and combo control with the IDE, and makes Run use the
/// user-selected start parameter in place of the project's stored "Run Parameters": on the 32-bit IDE by
/// intercepting the debugger's GetRunParams call, on the 64-bit IDE through <c>StartParameterRun64</c>.
/// </summary>
unit StartParameterManagerReg;

interface

uses
  {$IFDEF CPUX64}StartParameterRun64, {$ENDIF}System.Classes;

type
  /// <summary>
  /// Plugin component that creates the Start Parameters toolbar, places the combo control on it and
  /// installs the hooks that make the debugger use the selected parameters.
  /// </summary>
  TStartParameterManager = class( TComponent )
{$IFDEF CPUX64}
  private
    /// <summary>Gives the program its parameters on the 64-bit IDE.</summary>
    FRunHooks: TStartParameterRunHooks;
{$ENDIF CPUX64}
  public
    /// <summary>Creates the toolbar and control and installs the run hooks.</summary>
    /// <param name="AOwner">The owning component; nil for the global instance.</param>
    constructor Create( AOwner: TComponent ); override;
    /// <summary>Removes the hooks and frees the toolbar before the DLL unloads.</summary>
    destructor Destroy; override;
  end;

/// <summary>Plugin entry point that creates or frees the global TStartParameterManager.</summary>
/// <param name="Unload">False to create the plugin object at start-up; True to free it at shutdown.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  System.SysUtils, Vcl.Controls, Vcl.ComCtrls, ToolsAPI, ToolsAPIHelpers, StartParameterCtrl
{$IFNDEF CPUX64}, Vcl.Forms, IDEHooks, Hooking{$ENDIF};

var
  GStartParameterManager: TStartParameterManager;
{$IFNDEF CPUX64}
  EnabledGetRunParamsRedirect: Boolean = False;
{$ENDIF CPUX64}

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    GStartParameterManager := TStartParameterManager.Create( nil )
  else
    FreeAndNil( GStartParameterManager );
end;

{$IFNDEF CPUX64}
type
  TDebugger = class( TObject );
  TDebugProjectOption = class( TObject );

procedure TDebugger_Run( Self: TDebugger; Mode: TOTARunMode );
  external dbkdebugide_bpl name '@Debug@TDebugger@Run$qqr20Toolsapi@TOTARunMode';

function _TDebugProjectOption_GetRunParams( Self: TDebugProjectOption ): string;
external coreide_bpl name '@Debuggerprojectoptions@TDebugProjectOption@GetRunParams$qqrv';

var
  OrgTDebugger_Run  : procedure( Self: TDebugger; Mode: TOTARunMode );
  TDebugProjectOption_GetRunParams, OrgTDebugProjectOption_GetRunParams: function( Self: TDebugProjectOption ): string;

procedure HookedTDebugger_Run( Self: TDebugger; Mode: TOTARunMode );
begin
  EnabledGetRunParamsRedirect := True;
  try
    OrgTDebugger_Run( Self, Mode );
  finally
    EnabledGetRunParamsRedirect := False;
  end;
end;

function HookedTDebugProjectOption_GetRunParams( Self: TDebugProjectOption ): string;
begin
  if EnabledGetRunParamsRedirect then
  begin
    // XE: Called 3 times, but the first returned value will overwrite the others.
    // 2009, 2010 and XE2 call it only once.
    EnabledGetRunParamsRedirect := False;
    try
      if TStartParameterControl.GetActiveParams( Result, True ) then
        Exit;
    except
      Application.HandleException( Self );
    end;
  end;
  Result            := OrgTDebugProjectOption_GetRunParams( Self );
end;

/// <summary>Takes both hooks out; one that is not in is skipped.</summary>
procedure RemoveRunHooks;
begin
  RestoreOrgCall( @TDebugger_Run, @OrgTDebugger_Run );
  RestoreOrgCall( @TDebugProjectOption_GetRunParams, @OrgTDebugProjectOption_GetRunParams );
  // Cleared, so a manager created again ( plug-in switched off and on ) whose hook install fails
  // does not read the old pointer as an installed hook and hide the "not applied" note.
  @OrgTDebugger_Run := nil;
  @OrgTDebugProjectOption_GetRunParams := nil;
end;

{$ENDIF CPUX64}

{ TStartParameterManager }

constructor TStartParameterManager.Create( AOwner: TComponent );
var
  Services          : INTAServices;
  ToolBar           : TToolBar;
  Control           : TStartParameterControl;
begin
  inherited Create( AOwner );

  System.Classes.RegisterClass( TStartParameterControl );

  Services          := BorlandIDEServices as INTAServices;
  ToolBar           := Services.NewToolbar( 'DDevExtToolbarStartParameters', 'Start Parameters', sDesktopToolBar, True );
  ToolBar.AutoSize  := True;

  Control           := TStartParameterControl.Create( nil );
  Control.Top       := 0;
  Control.Parent    := ToolBar;

{$IFDEF CPUX64}
  FRunHooks         := TStartParameterRunHooks.Create;
  var sProblem      := '';
  if not FRunHooks.Installed then
    sProblem        := 'a function of the debugger was not found, or could not be changed';
{$ELSE}
  @TDebugProjectOption_GetRunParams := @_TDebugProjectOption_GetRunParams;
  var sProblem      := '';
  // If the debugger cannot be patched, degrade to the IDE's own stored Run Parameters instead of crashing plugin load.
  try
    @OrgTDebugger_Run := RedirectOrgCall( @TDebugger_Run, @HookedTDebugger_Run );

    @OrgTDebugProjectOption_GetRunParams := RedirectOrgCall( @TDebugProjectOption_GetRunParams, @HookedTDebugProjectOption_GetRunParams );
  except
    on E: Exception do
    begin
      sProblem      := E.ClassName + ': ' + E.Message;
      // The first one may be in, and is of no use alone
      RemoveRunHooks;
    end;
  end;
{$ENDIF CPUX64}

  // Without the run hook the list still works and saves the choice, but Run ignores it: say so in the control's
  // tooltip instead of failing in silence ( review 2026-12-10, High #12 ), and why in Messages, which holds nothing up.
  if sProblem <> '' then
  begin
    Control.UnavailableNote := 'This IDE could not hook Run, so it does not apply the chosen start ' +
      'parameters when it runs a project.  Run in Console applies them, and the choice is saved.';
    NoteInMessages( 'Start Parameters: this IDE could not hook Run, so Run does not apply the chosen start parameters: ' + sProblem );
  end;
end;

destructor TStartParameterManager.Destroy;
begin
{$IFDEF CPUX64}
  FreeAndNil( FRunHooks );
{$ELSE}
  RemoveRunHooks;
{$ENDIF CPUX64}

  // Destroy the toolbar before the DLL is released. Otherwise the IDE would call into
  // the unloaded DLL.
  try
    ( BorlandIDEServices as INTAServices ).ToolBar[ 'DDevExtToolbarStartParameters' ].Free;
  finally
    // The IDE's list of classes outlives the DLL, and would keep a pointer into it
    System.Classes.UnRegisterClass( TStartParameterControl );
    inherited Destroy;
  end;
end;

end.

