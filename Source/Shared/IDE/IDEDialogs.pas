{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit IDEDialogs;

/// <summary>
/// What every dialog a feature builds in code needs from the IDE: its theme, and a themed message box.  Units free of
/// <c>ToolsAPI</c> take <see cref="ApplyIDETheme"/> as a callback.
/// </summary>

{$I ..\..\DelphiExtension.inc}

interface

uses
  Vcl.Forms, Vcl.Dialogs;

/// <summary>Colours a dialog as the IDE is themed: the theme's colours applied to the form and its controls.  Nothing
/// when the IDE's theming is off.  The form class is not registered with the theming ( <c>RegisterFormClass</c> ): the
/// IDE offers no way to take a class out again.</summary>
/// <param name="AForm">The dialog, made but not yet shown.</param>
procedure ApplyIDETheme( const AForm: TCustomForm );

/// <summary>Shows a message box with an OK button, themed as the IDE is.</summary>
/// <param name="ATitle">The box's title: the feature's name.</param>
/// <param name="AText">The message.</param>
/// <param name="AType">Its kind.</param>
procedure TellUser( const ATitle, AText: string; const AType: TMsgDlgType );

implementation

uses
  System.SysUtils, Vcl.Graphics,
  ToolsAPI, ThemedDialogs;

procedure ApplyIDETheme( const AForm: TCustomForm );
var
  Theming           : IOTAIDEThemingServices;
begin
  if Supports( BorlandIDEServices, IOTAIDEThemingServices, Theming ) and Theming.IDEThemingEnabled then
  begin
    AForm.Color     := Theming.StyleServices.GetSystemColor( clBtnFace );
    AForm.Font.Color := Theming.StyleServices.GetSystemColor( clWindowText );
    Theming.ApplyTheme( AForm );
  end;
end;

procedure TellUser( const ATitle, AText: string; const AType: TMsgDlgType );
begin
  ShowThemedBox( ATitle, AText, AType, [ mbOK ], mbOK, ApplyIDETheme );
end;

end.
