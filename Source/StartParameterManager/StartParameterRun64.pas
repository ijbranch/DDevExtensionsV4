{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit StartParameterRun64;

/// <summary>
/// Gives a program the start parameters chosen in the toolbar when the 64-bit IDE runs it, as
/// <c>StartParameterManagerReg</c> does in the 32-bit one: while the debugger's Run is at work, the project's run
/// parameters are answered with the chosen ones.  The project is not touched.
/// </summary>

interface

{$IFDEF CPUX64}
type
  /// <summary>Holds the hooks while it lives.  Create and free it on the main thread; one at a time.</summary>
  TStartParameterRunHooks = class
  private
    /// <summary>Both hooks are in.</summary>
    FInstalled: Boolean;
  public
    /// <summary>Installs both hooks, or neither.</summary>
    constructor Create;
    /// <summary>Takes out what was installed.</summary>
    destructor Destroy; override;
    /// <summary>The chosen parameters reach the programs the IDE runs.</summary>
    property Installed: Boolean read FInstalled;
  end;
{$ENDIF CPUX64}

implementation

{$IFDEF CPUX64}
uses
  Winapi.Windows, Vcl.Forms, ToolsAPI, IDEHooks, Hooking, StartParameterCtrl;

const
  /// <summary><c>TDebugger.Run( TOTARunMode )</c>, which every kind of run goes through.</summary>
  cDebuggerRun      = '_ZN5Debug9TDebugger3RunEN8Toolsapi11TOTARunModeE';
  /// <summary><c>TDebugProjectOption.GetRunParams</c>.</summary>
  cGetRunParams     = '_ZN22Debuggerprojectoptions19TDebugProjectOption12GetRunParamsEv';

var
  RunHook           : TFullReplaceHook;
  ParamsHook        : TFullReplaceHook;
  OrgRun            : procedure( Self: TObject; Mode: TOTARunMode );
  /// <summary>As the method is called: the object first, then where the string goes, which is also returned.  A plain function
  /// that returns a string would be handed the two the other way round.</summary>
  OrgGetRunParams   : function( Self: TObject; AResult: PString ): PString;
  /// <summary>A run has not asked for its parameters yet.  Only a run gets the chosen ones: the Options dialog asks for the
  /// project's own.</summary>
  Running           : Boolean;

procedure HookedRun( Self: TObject; Mode: TOTARunMode );
begin
  var bOuter        := Running;
  SuspendFullReplaceHook( RunHook );
  try
    Running         := True;
    OrgRun( Self, Mode );
  finally
    Running         := bOuter;
    ResumeFullReplaceHook( @OrgRun, @HookedRun, RunHook );
  end;
end;

function HookedGetRunParams( Self: TObject; AResult: PString ): PString;
begin
  if Running then
  begin
    // The first question is the launch's own.  One that follows while Run still works can come from saving the project's
    // options, which must not get them.
    Running         := False;
    try
      var sParams: string;
      if TStartParameterControl.GetActiveParams( sParams, True ) then
      begin
        AResult^    := sParams;
        Exit( AResult );
      end;
    except
      // Shown, and the program starts with the project's own parameters
      Application.HandleException( Self );
    end;
  end;
  SuspendFullReplaceHook( ParamsHook );
  try
    Result          := OrgGetRunParams( Self, AResult );
  finally
    ResumeFullReplaceHook( @OrgGetRunParams, @HookedGetRunParams, ParamsHook );
  end;
end;

{ TStartParameterRunHooks }

constructor TStartParameterRunHooks.Create;
begin
  inherited Create;
  @OrgRun           := DbgStrictGetProcAddress( GetModuleHandle( dbkdebugide_bpl ), cDebuggerRun );
  @OrgGetRunParams  := DbgStrictGetProcAddress( GetModuleHandle( coreide_bpl ), cGetRunParams );
  FInstalled        := Assigned( OrgRun ) and Assigned( OrgGetRunParams ) and
    InstallFullReplaceHook( @OrgRun, @HookedRun, RunHook ) and
    InstallFullReplaceHook( @OrgGetRunParams, @HookedGetRunParams, ParamsHook );
  if not FInstalled then
    RemoveFullReplaceHook( RunHook );
end;

destructor TStartParameterRunHooks.Destroy;
begin
  RemoveFullReplaceHook( ParamsHook );
  RemoveFullReplaceHook( RunHook );
  inherited Destroy;
end;
{$ENDIF CPUX64}

end.
