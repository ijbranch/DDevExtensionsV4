{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit NativeProgressForm;

/// <summary>
/// Wraps the IDE's native compile-progress dialog ( TProgressForm in coreide ) and adds a
/// real progress bar plus Windows 7+ taskbar progress integration. Exposes the dialog's
/// labels via strongly typed properties so other plug-in code can read or update them
/// without touching the IDE internals directly.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, TaskbarIntf;

type
  /// <summary>
  /// Companion component for the IDE's native compile-progress form. Owns the injected
  /// progress bar and keeps the Windows taskbar progress state in sync with the build.
  /// </summary>
  TNativeProgressForm = class( TComponent )
  private
    /// <summary>Maximum number of files expected to be compiled.</summary>
    FMaxFiles: Integer;
    /// <summary>Files compiled so far for the current project.</summary>
    FProjectFilesCompiled: Integer;
    /// <summary>Last percentage written to the progress bar; used to skip redundant updates.</summary>
    FLastPercentage: Integer;
    /// <summary>Injected progress bar control parented onto the IDE progress form.</summary>
    FProgressBar: TProgressBar;
    /// <summary>Windows shell taskbar interface ( base ).</summary>
    FTaskbarList: ITaskbarList;
    /// <summary>Windows 7+ taskbar interface used for progress notifications.</summary>
    FTaskbarList3: ITaskbarList3;
    /// <summary>Reads the "current file" label on the IDE progress form.</summary>
    /// <returns>The label caption, or an empty string when the label is not found.</returns>
    function GetCurrFile: string;
    /// <summary>Reads the "current lines" label on the IDE progress form.</summary>
    /// <returns>The caption as a number, or 0 when it is missing or not numeric.</returns>
    function GetCurrLines: LongWord;
    /// <summary>Reads the "hint count" label on the IDE progress form.</summary>
    /// <returns>The caption as a number, or 0 when it is missing or not numeric.</returns>
    function GetHintCount: Integer;
    /// <summary>Reads the "main file" label on the IDE progress form.</summary>
    /// <returns>The label caption, or an empty string when the label is not found.</returns>
    function GetMainFile: string;
    /// <summary>Reads the "status" label on the IDE progress form.</summary>
    /// <returns>The label caption, or an empty string when the label is not found.</returns>
    function GetStatus: string;
    /// <summary>Reads the "total lines" label on the IDE progress form.</summary>
    /// <returns>The caption as a number, or 0 when it is missing or not numeric.</returns>
    function GetTotalLines: LongWord;
    /// <summary>Reads the "error count" label on the IDE progress form.</summary>
    /// <returns>The caption as a number, or 0 when it is missing or not numeric.</returns>
    function GetErrorCount: Integer;
    /// <summary>Reads the "warning count" label on the IDE progress form.</summary>
    /// <returns>The caption as a number, or 0 when it is missing or not numeric.</returns>
    function GetWarningCount: Integer;
    /// <summary>Writes the "current file" label.</summary>
    /// <param name="Value">Text to show.</param>
    procedure SetCurrFile( const Value: string );
    /// <summary>Writes the "current lines" label.</summary>
    /// <param name="Value">Line count to show.</param>
    procedure SetCurrLines( const Value: LongWord );
    /// <summary>Writes the "error count" label.</summary>
    /// <param name="Value">Error count to show.</param>
    procedure SetErrorCount( const Value: Integer );
    /// <summary>Writes the "hint count" label.</summary>
    /// <param name="Value">Hint count to show.</param>
    procedure SetHintCount( const Value: Integer );
    /// <summary>Writes the "main file" label.</summary>
    /// <param name="Value">File name to show.</param>
    procedure SetMainFile( const Value: string );
    /// <summary>Writes the "status" label.</summary>
    /// <param name="Value">Status text to show.</param>
    procedure SetStatus( const Value: string );
    /// <summary>Writes the "total lines" label.</summary>
    /// <param name="Value">Line count to show.</param>
    procedure SetTotalLines( const Value: LongWord );
    /// <summary>Writes the "warning count" label.</summary>
    /// <param name="Value">Warning count to show.</param>
    procedure SetWarningCount( const Value: Integer );
    /// <summary>Sets the maximum file count and creates / repositions the progress bar.</summary>
    /// <param name="Value">Total number of files expected.</param>
    procedure SetMaxFiles( const Value: Integer );
    /// <summary>Sets the count of project files compiled and refreshes the progress bar.</summary>
    /// <param name="Value">Number of project files compiled so far.</param>
    procedure SetProjectFilesCompiled( const Value: Integer );
  protected
    /// <summary>Returns the window handle to use for taskbar progress notifications.</summary>
    /// <returns>The main form's handle when Application.MainFormOnTaskBar is True, otherwise Application.Handle.</returns>
    function GetTaskbarFormHandle: HWND;
    /// <summary>Pushes the current progress and state to the Windows taskbar.</summary>
    procedure UpdateTaskbarProgress;

    /// <summary>Returns the IDE's compile progress form, or nil when it is not available.</summary>
    /// <returns>The IDE progress form, or nil.</returns>
    function GetForm: TCustomForm;
    /// <summary>Looks up a TLabel control on the IDE progress form by component name.</summary>
    /// <param name="Name">Component name.</param>
    /// <returns>The label, or nil when the form or a TLabel of that name is not found.</returns>
    function GetLabel( const Name: string ): TLabel;
    /// <summary>Sets a label caption by component name.</summary>
    /// <param name="Name">Component name of the label.</param>
    /// <param name="Value">Caption to set.</param>
    procedure SetString( const Name, Value: string );
    /// <summary>Sets a label caption to the textual form of an integer.</summary>
    /// <param name="Name">Component name of the label.</param>
    /// <param name="Value">Number to show.</param>
    procedure SetInteger( const Name: string; Value: Integer );
    /// <summary>Sets a label caption to the textual form of an unsigned long.</summary>
    /// <param name="Name">Component name of the label.</param>
    /// <param name="Value">Number to show.</param>
    procedure SetLongWord( const Name: string; Value: LongWord );

    /// <summary>Returns a label caption by component name, or empty string when not found.</summary>
    /// <param name="Name">Component name of the label.</param>
    /// <returns>The caption, or an empty string when the label is not found.</returns>
    function GetString( const Name: string ): string;
    /// <summary>Reads a label caption and converts it to an integer ( 0 on failure ).</summary>
    /// <param name="Name">Component name of the label.</param>
    /// <returns>The caption as an Integer, or 0 when it is missing or not numeric.</returns>
    function GetInteger( const Name: string ): Integer;
    /// <summary>Reads a label caption and converts it to a LongWord ( 0 on failure ).</summary>
    /// <param name="Name">Component name of the label.</param>
    /// <returns>The caption as a LongWord, or 0 when it is missing or not numeric.</returns>
    function GetLongWord( const Name: string ): LongWord;

    /// <summary>Detects when the injected progress bar is being destroyed.</summary>
    /// <param name="AComponent">The component being inserted or removed.</param>
    /// <param name="Operation">opInsert or opRemove.</param>
    procedure Notification( AComponent: TComponent; Operation: TOperation ); override;
  public
    /// <summary>Creates the wrapper and probes for Windows 7+ taskbar support.</summary>
    constructor Create; reintroduce;
    /// <summary>Releases the progress bar and clears taskbar progress state.</summary>
    destructor Destroy; override;
    /// <summary>Shows or hides the injected progress bar.</summary>
    /// <param name="AShow">True to show, False to hide.</param>
    procedure ShowProgressBar( AShow: Boolean );

    /// <summary>The underlying IDE progress form ( may be nil ).</summary>
    property Form: TCustomForm read GetForm;
    /// <summary>Number of project files compiled so far for the current project.</summary>
    property ProjectFilesCompiled: Integer read FProjectFilesCompiled write SetProjectFilesCompiled;
    /// <summary>Total number of files expected to be compiled.</summary>
    property MaxFiles: Integer read FMaxFiles write SetMaxFiles;

    /// <summary>"Status" label on the IDE progress form.</summary>
    property Status: string read GetStatus write SetStatus;
    /// <summary>"Main file" label on the IDE progress form.</summary>
    property MainFile: string read GetMainFile write SetMainFile;
    /// <summary>"Current file" label on the IDE progress form.</summary>
    property CurrFile: string read GetCurrFile write SetCurrFile;
    /// <summary>"Current lines" label on the IDE progress form.</summary>
    property CurrLines: LongWord read GetCurrLines write SetCurrLines;
    /// <summary>"Total lines" label on the IDE progress form.</summary>
    property TotalLines: LongWord read GetTotalLines write SetTotalLines;
    /// <summary>"Hint count" label on the IDE progress form.</summary>
    property HintCount: Integer read GetHintCount write SetHintCount;
    /// <summary>"Warning count" label on the IDE progress form.</summary>
    property WarningCount: Integer read GetWarningCount write SetWarningCount;
    /// <summary>"Error count" label on the IDE progress form.</summary>
    property ErrorCount: Integer read GetErrorCount write SetErrorCount;
  end;

var
  /// <summary>Global wrapper instance owned by the CompileProgress plug-in.</summary>
  FormNativeProgress: TNativeProgressForm;

implementation

uses
  System.Win.ComObj, Vcl.Themes, Hooking, IDEHooks
{$IFDEF CPUX64}, Main{$ENDIF};

const
  sCurrFileLabelName = 'FileName';

const
  /// <summary>
  /// coreide's exported ProgressForm variable.  It is a DATA export, so it is resolved with
  /// GetProcAddress: the address of a "delayed" external is the delay-load thunk until its
  /// first call, never the variable, and a data export is never called.
  /// </summary>
  sProgressFormExport: PAnsiChar = '@Comprgrs@ProgressForm';

var
  ProgressFormP     : ^TForm;

  { TNativeProgressForm }

constructor TNativeProgressForm.Create;
begin
  inherited Create( nil );

  if CheckWin32Version( 6, 1 ) then
  begin
    try
      FTaskbarList  := CreateTaskbarList;
      if not Supports( FTaskbarList, IID_ITaskbarList3, FTaskbarList3 ) then
        FTaskbarList3 := nil;
    except
      // No taskbar to report to ( another shell ): the window shows its own progress
      on EOleError do
      begin
        FTaskbarList := nil;
        FTaskbarList3 := nil;
      end;
    end;
  end;
end;

destructor TNativeProgressForm.Destroy;
begin
{$IFDEF CPUX64}
  // Win64 shutdown: each step is independently swallowed + logged so that one
  // failure (typically a partially-torn-down coreide_bpl dereference) doesn't
  // abort the rest of the destructor.
  //
  // MaxFiles routes through GetForm/ProgressFormP^, which dereferences a stale
  // coreide_bpl global on shutdown — it is skipped below since "tidying" the
  // IDE's UI while the IDE is exiting is pointless.
  try
  FreeAndNil( FProgressBar ); except on E: Exception do LogWin64UnloadStep( 'TNativeProgressForm.FProgressBar.Free', E );
  end;
  try
  UpdateTaskbarProgress; except on E: Exception do LogWin64UnloadStep( 'TNativeProgressForm.UpdateTaskbarProgress', E );
  end;
  try
  FTaskbarList3     := nil; except on E: Exception do LogWin64UnloadStep( 'TNativeProgressForm.FTaskbarList3:=nil', E );
  end;
  try
  FTaskbarList      := nil; except on E: Exception do LogWin64UnloadStep( 'TNativeProgressForm.FTaskbarList:=nil', E );
  end;
  try
  inherited Destroy; except on E: Exception do LogWin64UnloadStep( 'TNativeProgressForm.inherited Destroy', E );
  end;
{$ELSE}
  MaxFiles          := 0;
  FreeAndNil( FProgressBar );
  UpdateTaskbarProgress;
  FTaskbarList3     := nil;
  FTaskbarList      := nil;
  inherited Destroy;
{$ENDIF}
end;

function TNativeProgressForm.GetForm: TCustomForm;
begin
  if ProgressFormP = nil then
    ProgressFormP   := GetProcAddress( GetModuleHandle( coreide_bpl ), sProgressFormExport );
  if ( ProgressFormP = nil ) then
    Exit( nil );
  Result            := ProgressFormP^;
end;

procedure TNativeProgressForm.Notification( AComponent: TComponent; Operation: TOperation );
begin
  inherited Notification( AComponent, Operation );
  if Operation = opRemove then
  begin
    if AComponent = FProgressBar then
    begin
      FProgressBar  := nil;
      UpdateTaskbarProgress;
    end;
  end;
end;

function TNativeProgressForm.GetLabel( const Name: string ): TLabel;
var
  Form              : TCustomForm;
begin
  Result            := nil;
  Form              := GetForm;
  if Form <> nil then
  begin
    Result          := TLabel( Form.FindComponent( Name ) );
    if TComponent( Result ) is not TLabel then
      Result        := nil;
  end;
end;

procedure TNativeProgressForm.SetString( const Name, Value: string );
var
  Lbl               : TLabel;
begin
  Lbl               := GetLabel( Name );
  if Assigned( Lbl ) then
    Lbl.Caption     := Value;
end;

procedure TNativeProgressForm.SetInteger( const Name: string; Value: Integer );
begin
  SetString( Name, IntToStr( Value ) );
end;

procedure TNativeProgressForm.SetLongWord( const Name: string; Value: LongWord );
begin
  SetString( Name, IntToStr( Value ) );
end;

function TNativeProgressForm.GetString( const Name: string ): string;
var
  Lbl               : TLabel;
begin
  Lbl               := GetLabel( Name );
  if Assigned( Lbl ) then
    Result          := Lbl.Caption
  else
    Result          := '';
end;

function TNativeProgressForm.GetInteger( const Name: string ): Integer;
var
  Code              : Integer;
begin
  Val( GetString( Name ), Result, Code );
  if Code <> 0 then
    Result          := 0;
end;

function TNativeProgressForm.GetLongWord( const Name: string ): LongWord;
var
  Code              : Integer;
begin
  Val( GetString( Name ), Result, Code );
  if Code <> 0 then
    Result          := 0;
end;

function TNativeProgressForm.GetCurrFile: string;
begin
  Result            := GetString( sCurrFileLabelName );
end;

function TNativeProgressForm.GetCurrLines: LongWord;
begin
  Result            := GetLongWord( 'CurrLines' );
end;

function TNativeProgressForm.GetErrorCount: Integer;
begin
  Result            := GetInteger( 'ErrorCount' );
end;

function TNativeProgressForm.GetHintCount: Integer;
begin
  Result            := GetInteger( 'HintCount' );
end;

function TNativeProgressForm.GetMainFile: string;
begin
  Result            := GetString( 'MainFile' );
end;

function TNativeProgressForm.GetStatus: string;
begin
  Result            := GetString( 'Status' );
end;

function TNativeProgressForm.GetTotalLines: LongWord;
begin
  Result            := GetLongWord( 'TotalLines' );
end;

function TNativeProgressForm.GetWarningCount: Integer;
begin
  Result            := GetInteger( 'WarningCount' );
end;

procedure TNativeProgressForm.SetCurrFile( const Value: string );
begin
  SetString( sCurrFileLabelName, Value );
end;

procedure TNativeProgressForm.SetCurrLines( const Value: LongWord );
begin
  SetLongWord( 'CurrLines', Value );
end;

procedure TNativeProgressForm.SetErrorCount( const Value: Integer );
begin
  SetInteger( 'ErrorCount', Value );
end;

procedure TNativeProgressForm.SetHintCount( const Value: Integer );
begin
  SetInteger( 'HintCount', Value );
end;

procedure TNativeProgressForm.SetMainFile( const Value: string );
begin
  SetString( 'MainFile', Value );
end;

procedure TNativeProgressForm.SetStatus( const Value: string );
begin
  SetString( 'Status', Value );
end;

procedure TNativeProgressForm.SetTotalLines( const Value: LongWord );
begin
  SetLongWord( 'TotalLines', Value );
end;

procedure TNativeProgressForm.SetWarningCount( const Value: Integer );
begin
  SetInteger( 'WarningCount', Value );
end;

procedure TNativeProgressForm.ShowProgressBar( AShow: Boolean );
begin
  if FProgressBar <> nil then
  begin
    if AShow <> FProgressBar.Visible then
      FProgressBar.Visible := AShow;
    UpdateTaskbarProgress;
  end;
end;

procedure TNativeProgressForm.SetProjectFilesCompiled( const Value: Integer );
begin
  FProjectFilesCompiled := Value;
  SetMaxFiles( FMaxFiles ); // update progress bar
end;

procedure TNativeProgressForm.SetMaxFiles( const Value: Integer );
var
  Form              : TCustomForm;
  NewPercentage     : Integer;
  //I: Integer;
  pnErrors          : TControl;
  TotalLines        : TLabel;
  X, Y              : Integer;
begin
  FMaxFiles         := Value;
  Form              := GetForm;
  if Form = nil then
    Exit;

  if Value <= 0 then
  begin
    FreeAndNil( FProgressBar );
    Exit;
  end;

  NewPercentage     := FProjectFilesCompiled * 100 div FMaxFiles;

  if FProgressBar = nil then
  begin
    FLastPercentage := NewPercentage;
    FProgressBar    := TProgressBar.Create( Form );
    FProgressBar.FreeNotification( Self );
    FProgressBar.Name := 'DDevExtensions_ProgressBar';
    FProgressBar.Max := 100;
    FProgressBar.Position := NewPercentage;
    pnErrors        := Form.FindComponent( 'pnHints' ) as TControl;
    TotalLines      := GetLabel( 'TotalLines' );
    if ( pnErrors is TPanel ) and ( TotalLines <> nil ) then
    begin
      X             := Form.ScreenToClient( pnErrors.ClientToScreen( Point( 0, 0 ) ) ).X;
      Y             := Form.ScreenToClient( TotalLines.ClientToScreen( Point( TotalLines.Top, 0 ) ) ).Y;
      FProgressBar.ScaleForPPI( Form.CurrentPPI );
      FProgressBar.SetBounds( X, Y + 2, pnErrors.Width, TotalLines.Height div 2 );
    end
    else // Fallback
      FProgressBar.SetBounds( 384, 187 + 2, 162, 7 );
    if StyleServices.Available and StyleServices.Enabled then
      FProgressBar.Height := 12;
    FProgressBar.Parent := Form;
    UpdateTaskbarProgress;
  end
  else
  begin
    if NewPercentage <> FLastPercentage then
    begin
      FLastPercentage := NewPercentage;
      if FProgressBar <> nil then
        FProgressBar.Position := NewPercentage;
      //Progress.Max := 100;
      UpdateTaskbarProgress;
    end;
  end;
end;

function TNativeProgressForm.GetTaskbarFormHandle: HWND;
begin
  if Application.MainFormOnTaskBar then
    Result          := Application.MainFormHandle
  else
    Result          := Application.Handle;
end;

procedure TNativeProgressForm.UpdateTaskbarProgress;
var
  State             : Integer;
  TaskbarFormHandle : HWND;
begin
  if CheckWin32Version( 6, 1 ) and ( FTaskbarList3 <> nil ) then
  begin
    TaskbarFormHandle := GetTaskbarFormHandle;
    if TaskbarFormHandle <> 0 then
    begin
      if FProgressBar <> nil then
      begin
        FTaskbarList3.SetProgressValue( TaskbarFormHandle, FProgressBar.Position, FProgressBar.Max );
        State       := TBPF_NORMAL;
        if ErrorCount > 0 then
          State     := TBPF_ERROR
        else if WarningCount > 0 then
          State     := TBPF_PAUSED
        else if FProgressBar.Position = 0 then
          State     := TBPF_NOPROGRESS;
      end
      else
        State       := TBPF_NOPROGRESS;
      FTaskbarList3.SetProgressState( TaskbarFormHandle, State );
    end;
  end;
end;

end.

