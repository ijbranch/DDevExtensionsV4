{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit VariantDefaults;

/// <summary>Reads a variant as a plain type, with a default for one that holds nothing usable.</summary>
/// <remarks>RTL only, so the test suite links it; <c>IDEUtils</c> passes these on to the units that use them.</remarks>

interface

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

implementation

uses
  System.SysUtils, System.Variants;

// EVariantError is the parent of every class the RTL raises here.  Text that is no number raises EVariantTypeCastError,
// not EConvertError and not EVariantInvalidArgError, the two once named: a damaged setting raised where the default
// was promised.

/// <summary>Whether a variant holds nothing to convert.</summary>
/// <param name="V">The variant.</param>
/// <returns>True for empty, null and an empty string.</returns>
function HoldsNothing( const V: Variant ): Boolean;
begin
  Result            := VarIsEmpty( V ) or VarIsNull( V ) or ( VarIsStr( V ) and ( VarToStr( V ) = '' ) );
end;

function VarToIntDef( const V: Variant; Default: Integer ): Integer;
begin
  Result            := Default;
  if HoldsNothing( V ) then
    Exit;
  try
    Result          := V;
  except
    on EVariantError do
      Result        := Default;
    on EConvertError do
      Result        := Default;
  end;
end;

function VarToBoolDef( const V: Variant; Default: Boolean ): Boolean;
begin
  Result            := Default;
  if HoldsNothing( V ) then
    Exit;
  try
    Result          := V;
  except
    on EVariantError do
      Result        := Default;
    on EConvertError do
      Result        := Default;
  end;
end;

function VarToStrDef( const V: Variant; const Default: string ): string;
begin
  Result            := Default;
  if VarIsEmpty( V ) or VarIsNull( V ) then
    Exit;
  try
    Result          := V;
  except
    on EVariantError do
      Result        := Default;
    on EConvertError do
      Result        := Default;
  end;
end;

end.
