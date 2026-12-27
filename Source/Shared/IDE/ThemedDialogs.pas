{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ThemedDialogs;

/// <summary>What the dialogs built in code share, free of <c>ToolsAPI</c>: the host's theming as a callback, a themed
/// message box, and centring on the main window.</summary>

interface

uses
  System.UITypes, Vcl.Forms, Vcl.Dialogs;

type
  /// <summary>Themes a dialog as its host is themed ( the IDE's theming ); the views know nothing of the IDE.</summary>
  /// <param name="AForm">The dialog, made but not yet shown.</param>
  TFormThemer       = reference to procedure( const AForm: TCustomForm );

/// <summary>Shows a message box, themed when a themer is given.</summary>
/// <param name="ATitle">The box's title: the feature's name.</param>
/// <param name="AText">The message.</param>
/// <param name="AType">Its kind.</param>
/// <param name="AButtons">Its buttons.</param>
/// <param name="ADefault">The button Enter presses.</param>
/// <param name="AThemer">Themes the box; nil for none.</param>
/// <returns>The button chosen.</returns>
function ShowThemedBox( const ATitle, AText: string; const AType: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const ADefault: TMsgDlgBtn; const AThemer: TFormThemer ): TModalResult;

/// <summary>Centres a form on the main window, and keeps it all inside that monitor's work area.  Called from the form's
/// <c>DoShow</c>; the form is <c>poDesigned</c>, so the VCL moves it no more.</summary>
/// <param name="AForm">The form.  Its constraints keep it at its minimum size on a smaller work area; it is then put at
/// the area's top-left.</param>
procedure CentreOnMainForm( const AForm: TCustomForm );

implementation

uses
  System.Math, System.Types, Vcl.Controls;

function ShowThemedBox( const ATitle, AText: string; const AType: TMsgDlgType; const AButtons: TMsgDlgButtons;
  const ADefault: TMsgDlgBtn; const AThemer: TFormThemer ): TModalResult;
begin
  var Form          := CreateMessageDialog( AText, AType, AButtons, ADefault );
  try
    Form.Caption    := ATitle;
    if Assigned( AThemer ) then
      AThemer( Form );
    Result          := Form.ShowModal;
  finally
    Form.Free;
  end;
end;

procedure CentreOnMainForm( const AForm: TCustomForm );
begin
  var CentreOn      : TRect;
  var Area          : TRect;
  if Assigned( Application.MainForm ) then
  begin
    CentreOn        := Application.MainForm.BoundsRect;
    Area            := Application.MainForm.Monitor.WorkareaRect;
  end
  else
  begin
    Area            := Screen.MonitorFromPoint( Mouse.CursorPos ).WorkareaRect;
    CentreOn        := Area;
  end;

  AForm.Width       := Min( AForm.Width, Area.Width );
  AForm.Height      := Min( AForm.Height, Area.Height );
  var NewLeft       := CentreOn.Left + ( CentreOn.Width - AForm.Width ) div 2;
  var NewTop        := CentreOn.Top + ( CentreOn.Height - AForm.Height ) div 2;
  AForm.SetBounds( Max( Area.Left, Min( NewLeft, Area.Right - AForm.Width ) ),
    Max( Area.Top, Min( NewTop, Area.Bottom - AForm.Height ) ), AForm.Width, AForm.Height );
end;

end.
