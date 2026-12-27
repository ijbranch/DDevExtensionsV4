{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FaultRules;

/// <summary>Which exceptions are a fault of ours, whatever the code that raised them was doing.</summary>
/// <remarks>RTL only, so the test suite links it.  A handler at the IDE's boundary may have to catch every class,
/// because the IDE's own are not known; it asks here, so a defect of ours is not reported as the IDE's or the
/// user's.</remarks>

interface

uses
  System.SysUtils;

/// <summary>Whether an exception is a fault of ours, which no handler at the IDE's boundary may turn into an ordinary
/// message.</summary>
/// <param name="E">The exception.</param>
/// <returns>True for an access violation, a heap fault, a failed assertion, an abstract call, a bad cast, an index or
/// argument out of range and an integer fault ( range check, overflow, division by zero ).  False for everything the
/// outside world can cause, and for <c>EAbort</c>.</returns>
function IsOurFault( const E: Exception ): Boolean;

implementation

uses
  System.Classes;

function IsOurFault( const E: Exception ): Boolean;
begin
  Result            := ( E is EAccessViolation ) or ( E is EInvalidPointer ) or ( E is EOutOfMemory ) or
    ( E is EAssertionFailed ) or ( E is EAbstractError ) or ( E is EInvalidCast ) or ( E is EListError ) or
    ( E is EStringListError ) or ( E is EArgumentOutOfRangeException ) or ( E is EIntError );
end;

end.
