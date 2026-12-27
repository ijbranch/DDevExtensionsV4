{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FeatureLoaders;

/// <summary>
/// Starts the plug-in's features one after another.  One that fails must neither stop the ones after it nor hold them up
/// with a message box, and the user has to be told which one it was.  RTL only, so it can be tested.
/// </summary>

interface

type
  /// <summary>Starts a feature, and later stops it.</summary>
  /// <param name="Unload">False to start the feature, True to stop it.</param>
  TFeatureLoaderProc = procedure( Unload: Boolean );

  /// <summary>One feature: its name and how it is started.</summary>
  TFeatureLoader = record
    /// <summary>The feature's name, as <c>DDevExtensions.DisabledFeatures</c> knows it.</summary>
    Name: string;
    /// <summary>Starts and stops the feature.</summary>
    Proc: TFeatureLoaderProc;
    /// <summary>Makes a loader.</summary>
    /// <param name="AName">The feature's name.</param>
    /// <param name="AProc">Starts and stops the feature.</param>
    /// <returns>The loader.</returns>
    class function Make( const AName: string; AProc: TFeatureLoaderProc ): TFeatureLoader; static;
  end;

/// <summary>Starts every feature, in order.  A failure is kept for the answer and the next feature is started.</summary>
/// <param name="ALoaders">The features.</param>
/// <returns>What to tell the user: each feature that failed, with its error; empty when all have started.</returns>
function StartFeatures( const ALoaders: TArray<TFeatureLoader> ): string;

implementation

uses
  System.SysUtils;

{ TFeatureLoader }

class function TFeatureLoader.Make( const AName: string; AProc: TFeatureLoaderProc ): TFeatureLoader;
begin
  Result.Name       := AName;
  Result.Proc       := AProc;
end;

function StartFeatures( const ALoaders: TArray<TFeatureLoader> ): string;
begin
  Result            := '';
  for var rLoader in ALoaders do
    try
      rLoader.Proc( False );
    except
      // Any failure: the features after this one have nothing to do with it
      on E: Exception do
        Result      := Result + sLineBreak + rLoader.Name + ': ' + E.Message + ' ( ' + E.ClassName + ' )';
    end;
  if Result <> '' then
    Result          := 'These DDevExtensions features could not start.  The others are not affected.' + sLineBreak + Result;
end;

end.
