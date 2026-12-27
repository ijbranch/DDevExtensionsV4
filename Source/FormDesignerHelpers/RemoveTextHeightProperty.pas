{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit RemoveTextHeightProperty;

/// <summary>
/// Replaces TCustomForm.DefineProperties so that the TextHeight, IgnoreFontProperty and
/// OldCreateOrder DFM properties are read but not written.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Hooking;

/// <summary>
/// Activates or deactivates the TCustomForm.DefineProperties redirection that suppresses
/// streaming of the TextHeight property.
/// </summary>
/// <param name="Active">True to install the redirect, False to restore the original method.</param>
/// <returns>False when it was to be switched on and the method could not be patched.</returns>
function SetRemoveTextHeightPropertyActive( Active: Boolean ): Boolean;

implementation

{$IF CompilerVersion > 37}
{$MESSAGE WARN 'Re-verify TCustomForm.DefineProperties against the VCL for this compiler version'}
{$IFEND}

var
  HookTForm_DefineProperties: TFullReplaceHook;

type
  TFormEx = class( TCustomForm )
    procedure IgnoreInteger( Reader: TReader );
    procedure ReadIgnoreFontProperty( Reader: TReader );
    procedure IgnoreIdent( Reader: TReader );
    procedure DefineProperties( Filer: TFiler ); override;
  end;

  TOpenForm = class( TCustomForm );

procedure TFormEx.IgnoreInteger( Reader: TReader );
begin
  Reader.ReadInteger;
end;

procedure TFormEx.ReadIgnoreFontProperty( Reader: TReader );
begin // reroute BCB IgnoreFontProperty to use VCL locale font solution
  if Reader.ReadBoolean then
    ParentFont      := True;
end;

procedure TFormEx.IgnoreIdent( Reader: TReader );
begin
  Reader.ReadIdent;
end;

type
  TDefinePropertiesProc = procedure( Filer: TFiler ) of object;

procedure TFormEx.DefineProperties( Filer: TFiler );
begin
  // Call grandparent TScrollingWinControl.DefineProperties directly
  // to avoid infinite recursion (TCustomForm.DefineProperties is hooked)
  var DefinePropertiesProc: TDefinePropertiesProc;
  TMethod( DefinePropertiesProc ).Code := @TScrollingWinControl.DefineProperties;
  TMethod( DefinePropertiesProc ).Data := Self;
  DefinePropertiesProc( Filer );

  Filer.DefineProperty( 'TextHeight', IgnoreInteger, nil, False );
  Filer.DefineProperty( 'IgnoreFontProperty', ReadIgnoreFontProperty, nil, False );
  Filer.DefineProperty( 'OldCreateOrder', IgnoreIdent, nil, False );
end;

var
  IsActive          : Boolean;

function SetRemoveTextHeightPropertyActive( Active: Boolean ): Boolean;
begin
  if not Active then
  begin
    // Also when it is off already: while another expert's patch sat on the hook, it could not be removed
    IsActive        := False;
    RemoveFullReplaceHook( HookTForm_DefineProperties );
  end
  else if not IsActive then
  begin
    // A failed patch ( memory protection refused ) leaves the function as it was: do not report the option as active
    IsActive        := InstallFullReplaceHook( @TOpenForm.DefineProperties, @TFormEx.DefineProperties, HookTForm_DefineProperties );
  end;
  Result            := IsActive = Active;
end;

end.

