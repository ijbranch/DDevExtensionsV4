{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2007 Andreas Hausladen                                                 *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Patches TLabel so that, in the form designer, a new label starts with a bottom margin of zero.  Toggle the
/// behaviour via SetLabelMarginActive.  A label a composite control makes for itself is left alone.
/// </summary>
/// <remarks>
/// The program being designed has the plain VCL label, whose default bottom margin is 3.  So the zero is an ordinary
/// value, written to the form file like any other, and a label that is read ( a form opened, a paste, an undo ) starts
/// from 3 again before its stored properties are read: what the designer shows is what the program shows.
/// </remarks>
unit LabelMarginHelper;

{$I ..\DelphiExtension.inc}

interface

uses
  System.Classes, Vcl.Controls, Hooking, Vcl.StdCtrls;

/// <summary>
/// Activates or deactivates the TLabel margin override by replacing the VMT entries for
/// AfterConstruction, which sets Margins.Bottom of a label created at design time to zero, and
/// ReadState, which takes that back for a label being read from a form.
/// </summary>
/// <param name="Active">True to install the hook, False to restore the original VMT entries.</param>
/// <returns>False when an entry could not be replaced or put back: another expert may hold it.  The next call tries again.</returns>
function SetLabelMarginActive( Active: Boolean ): Boolean;

implementation

uses
  Vcl.Forms, ModulePin;

type
  /// <summary>Gives access to TLabel's protected ReadState.</summary>
  TOpenLabel = class( TLabel );

var
  /// <summary>The option is on.  Off, the replacements below only pass on, for as long as one cannot be taken back.</summary>
  IsActive          : Boolean;
  /// <summary>TLabel's ReadState entry is ours.</summary>
  ReadStatePatched  : Boolean;
  /// <summary>TLabel's AfterConstruction entry is ours.</summary>
  ConstructionPatched: Boolean;
  /// <summary>The label Label_AfterConstruction set last.  Compared only, never used as a label: it may be freed.</summary>
  NewestLabel       : Pointer;
  /// <summary>The bottom margin that label had from the VCL.</summary>
  NewestLabelBottom : TMarginSize;

/// <summary>Whether a label belongs to a control that is only used in the designer: a composite control that makes a
/// label of its own.  The form file does not hold that label, so a changed margin would show in the designer only.
/// </summary>
/// <param name="ALabel">The label.</param>
/// <returns>True when its owner is a control, but neither a form or frame nor itself the designer's root.</returns>
function IsPartOfControl( const ALabel: TLabel ): Boolean;
begin
  var oOwner        := ALabel.Owner;
  Result            := ( oOwner is TControl ) and not ( oOwner is TCustomForm ) and not ( oOwner is TCustomFrame ) and
    not ( csDesignInstance in oOwner.ComponentState );
end;

procedure Label_AfterConstruction( Self: TLabel );
type
  TAfterConstructionProc = procedure( Self: TLabel );
begin
  if IsActive and ( csDesigning in Self.ComponentState ) and not IsPartOfControl( Self ) then
  begin
    NewestLabel     := Self;
    NewestLabelBottom := Self.Margins.Bottom;
    Self.Margins.Bottom := 0;
  end;
  TAfterConstructionProc( @TLabel.AfterConstruction )( Self );
end;

procedure Label_ReadState( Self: TLabel; Reader: TReader );
type
  TReadStateProc    = procedure( Self: TLabel; Reader: TReader );
begin
  // TReader reads a label straight after creating it.  Only then: an inherited form reads the same label again, over
  // the values of its ancestor.
  if Pointer( Self ) = NewestLabel then
    Self.Margins.Bottom := NewestLabelBottom;
  NewestLabel       := nil;
  TReadStateProc( @TOpenLabel.ReadState )( Self, Reader );
end;

/// <summary>Whether TLabel's method table has a method in one of its slots.</summary>
/// <param name="AMethod">The method.</param>
/// <returns>True when it has.</returns>
function LabelHasMethod( AMethod: Pointer ): Boolean;
begin
  AMethod           := GetActualAddr( AMethod );
  // From TObject's virtual methods, which follow the parent class, to the last of TLabel's: what comes after those in
  // memory may be another class's table, with the same inherited method in it
  for var iSlot := vmtParent div SizeOf( Pointer ) + 1 to GetVirtualMethodCount( TLabel ) - 1 do
    if GetActualAddr( GetVirtualMethod( TLabel, iSlot ) ) = AMethod then
      Exit( True );
  Result            := False;
end;

/// <summary>Puts a method of the VCL's back into TLabel's method table.  When that cannot be done, because another expert
/// has replaced ours since, its patch may pass on to ours, and this module stays loaded for it.</summary>
/// <param name="AOurs">The method this unit put there.</param>
/// <param name="AOriginal">The VCL's method.</param>
/// <returns>True when the VCL's method is there, also when it was already.</returns>
function TakeBack( AOurs, AOriginal: Pointer ): Boolean;
begin
  Result            := ReplaceVmtField( TLabel, AOurs, AOriginal ) or LabelHasMethod( AOriginal );
  if not Result then
    KeepThisModuleLoaded( 'its patch of TLabel is still in use' );
end;

function SetLabelMarginActive( Active: Boolean ): Boolean;
begin
  if Active then
  begin
    // ReadState first: without it, the zero would also be given to labels that are only read
    if not ReadStatePatched then
      ReadStatePatched := ReplaceVmtField( TLabel, @TOpenLabel.ReadState, @Label_ReadState );
    if ReadStatePatched and not ConstructionPatched then
      ConstructionPatched := ReplaceVmtField( TLabel, @TLabel.AfterConstruction, @Label_AfterConstruction );
    Result          := ReadStatePatched and ConstructionPatched;
    IsActive        := Result;
  end
  else
  begin
    // Each on its own: one that cannot be put back must not keep the other
    IsActive        := False;
    if ConstructionPatched then
      ConstructionPatched := not TakeBack( @Label_AfterConstruction, @TLabel.AfterConstruction );
    if ReadStatePatched then
      ReadStatePatched := not TakeBack( @Label_ReadState, @TOpenLabel.ReadState );
    Result          := not ( ReadStatePatched or ConstructionPatched );
  end;
  NewestLabel       := nil;
end;

end.

