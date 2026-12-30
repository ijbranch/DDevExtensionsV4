{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>DUnitX tests for <c>FeatureLoaders</c>: a feature that cannot start is named and holds up no other.</summary>
unit TestFeatureLoadersDUnitX;

interface

uses
  DUnitX.TestFramework, FeatureLoaders;

type
  /// <summary>Starts made-up features.</summary>
  [ TestFixture ]
  TTestFeatureLoaders = class
  public
    /// <summary>Proves the features after a failed one still start, and that the answer names each one that failed with
    /// its error and none that started: a message box used to hold up the rest and named nobody.</summary>
    [ Test ]
    procedure AFailureIsNamedAndTheRestStart;
    /// <summary>Proves there is nothing to tell when all have started.</summary>
    [ Test ]
    procedure AllStarted_NothingToTell;
  end;

implementation

uses
  System.SysUtils;

var
  /// <summary>What the made-up features did, in order.</summary>
  GDone: string;

/// <summary>A feature that starts.</summary>
/// <param name="Unload">False to start.</param>
procedure GoodFeature( Unload: Boolean );
begin
  GDone             := GDone + 'good' + BoolToStr( Unload, True ) + '|';
end;

/// <summary>A feature that cannot start.</summary>
/// <param name="Unload">False to start.</param>
procedure BadFeature( Unload: Boolean );
begin
  GDone             := GDone + 'bad|';
  raise EConvertError.Create( 'no menu' );
end;

procedure TTestFeatureLoaders.AFailureIsNamedAndTheRestStart;
begin
  GDone             := '';
  var sTell         := StartFeatures( [ TFeatureLoader.Make( 'First', BadFeature ), TFeatureLoader.Make( 'Second', GoodFeature ),
    TFeatureLoader.Make( 'Third', BadFeature ), TFeatureLoader.Make( 'Fourth', GoodFeature ) ] );
  Assert.AreEqual( 'bad|goodFalse|bad|goodFalse|', GDone );
  Assert.Contains( sTell, 'First: no menu ( EConvertError )' );
  Assert.Contains( sTell, 'Third: no menu ( EConvertError )' );
  Assert.DoesNotContain( sTell, 'Second' );
  Assert.DoesNotContain( sTell, 'Fourth' );
  GDone             := ''; // the runner counts what is still held as a leak
end;

procedure TTestFeatureLoaders.AllStarted_NothingToTell;
begin
  GDone             := '';
  Assert.AreEqual( '', StartFeatures( [ TFeatureLoader.Make( 'Second', GoodFeature ) ] ) );
  Assert.AreEqual( 'goodFalse|', GDone );
  GDone             := '';
end;

initialization
  TDUnitX.RegisterTestFixture( TTestFeatureLoaders );

end.
