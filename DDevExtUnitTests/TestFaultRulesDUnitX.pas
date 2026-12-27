{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit TestFaultRulesDUnitX;

/// <summary>Tests of <c>FaultRules</c> ( which exceptions are ours ) and <c>VariantDefaults</c> ( a variant with a
/// default ), both taken from the exception audit of 2026-12-22.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two shared rules.</summary>
  [ TestFixture ]
  TTestFaultRules = class
  public
    /// <summary>Proves an index, cast, range or overflow fault counts as ours, as a memory fault does.  Visual Forms
    /// knew only the memory faults and told the user to put right by hand what was our defect.</summary>
    [ Test ]
    procedure OurFaults_AreOurs;
    /// <summary>Proves what a file, the registry or the user's cancel raises is not ours, so the handlers that ask still
    /// report it.</summary>
    [ Test ]
    procedure OutsideFailures_AreNotOurs;
    /// <summary>Proves text that is no number gives the default.  The RTL raises <c>EVariantTypeCastError</c> for it,
    /// which neither class once caught covers, so one damaged setting raised where the default was promised.</summary>
    [ Test ]
    procedure UnusableVariant_GivesTheDefault;
    /// <summary>Proves a usable variant is converted and an empty or null one gives the default.</summary>
    [ Test ]
    procedure UsableVariant_IsConverted;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Variants, FaultRules, VariantDefaults;

/// <summary>Asks the rule about one exception of a class.</summary>
/// <param name="AClass">The class.</param>
/// <returns>What <c>IsOurFault</c> answers.</returns>
function Ours( AClass: ExceptClass ): Boolean;
begin
  var E             := AClass.Create( 'made by the test' );
  try
    Result          := IsOurFault( E );
  finally
    E.Free;
  end;
end;

procedure TTestFaultRules.OurFaults_AreOurs;
begin
  for var AClass in TArray<ExceptClass>.Create( EAccessViolation, EAssertionFailed, EAbstractError, EInvalidCast, EListError,
      EStringListError, EArgumentOutOfRangeException, ERangeError, EIntOverflow, EDivByZero ) do
    Assert.IsTrue( Ours( AClass ), AClass.ClassName );
end;

procedure TTestFaultRules.OutsideFailures_AreNotOurs;
begin
  for var AClass in TArray<ExceptClass>.Create( EAbort, EFOpenError, EInOutError, EOSError, EConvertError, EEncodingError,
      EInOutArgumentException, Exception ) do
    Assert.IsFalse( Ours( AClass ), AClass.ClassName );
end;

procedure TTestFaultRules.UnusableVariant_GivesTheDefault;
begin
  Assert.AreEqual( 5, VarToIntDef( 'abc', 5 ) );
  Assert.AreEqual( 5, VarToIntDef( '99999999999999999999', 5 ), 'too large for an Integer' );
  Assert.IsTrue( VarToBoolDef( 'abc', True ) );
  Assert.IsFalse( VarToBoolDef( 'abc', False ) );
  Assert.AreEqual( 'none', VarToStrDef( VarArrayCreate( [ 0, 1 ], varInteger ), 'none' ), 'an array is no text' );
end;

procedure TTestFaultRules.UsableVariant_IsConverted;
begin
  Assert.AreEqual( 12, VarToIntDef( '12', 5 ) );
  Assert.AreEqual( 5, VarToIntDef( '', 5 ) );
  Assert.AreEqual( 5, VarToIntDef( Null, 5 ) );
  Assert.IsFalse( VarToBoolDef( 'False', True ) );
  Assert.IsTrue( VarToBoolDef( Unassigned, True ) );
  Assert.AreEqual( 'text', VarToStrDef( 'text', 'none' ) );
  Assert.AreEqual( '', VarToStrDef( '', 'none' ), 'an empty text is a text' );
  Assert.AreEqual( 'none', VarToStrDef( Null, 'none' ) );
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFaultRules );

end.
