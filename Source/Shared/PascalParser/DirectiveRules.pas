{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit DirectiveRules;

/// <summary>How the source scanners read a compiler directive's text: the name ( or symbol ) it starts with, and whether
/// it includes a file; and where a string literal ends, as nothing inside one is a directive.  The one set of
/// rules the Unused Unit Detector, the Uses Clause Manager, the Dependency Viewer,
/// the Unreachable Code Detector, the lexer and the preprocessor use: each had its own, and they disagreed ( a tab after
/// <c>$I</c>, <c>{$I -}</c> ).  What an <c>{$IF}</c> condition says is <c>DelphiPreproc.JudgeDefinedCondition</c>.</summary>
/// <remarks>RTL only, so the test suite links it.</remarks>

interface

/// <summary>The identifier a text starts with: a directive's name, or the symbol it tests.</summary>
/// <param name="AText">The text; white space in front is not skipped.</param>
/// <returns>The identifier as written; empty when the text starts with anything else.</returns>
function LeadingIdentifier( const AText: string ): string;

/// <summary>
/// True for a directive that includes a file: <c>{$INCLUDE file}</c> or <c>{$I file}</c>, never the I/O-checking
/// switch <c>{$I+}</c> / <c>{$I-}</c> ( nor <c>{$I -}</c> ) and never one that names no file.  <c>{$I *.inc}</c> names one
/// ( see <see cref="ExpandIncludeName"/> ).
/// </summary>
/// <param name="ADirective">The directive's text from just after the <c>$</c>; a closing <c>}</c> or <c>*)</c> may
/// still be there.</param>
/// <returns>True when the directive names a file to include.</returns>
function IsIncludeDirectiveText( const ADirective: string ): Boolean;

/// <summary>The file an include directive names: a leading <c>*</c> ( <c>{$I *.inc}</c> ) is the name of the unit it stands
/// in.</summary>
/// <param name="AName">The name as written, without quotes.</param>
/// <param name="AUnitFile">The file the directive stands in; empty when it has none.</param>
/// <returns>The name with the <c>*</c> replaced; as written when there is none, or no file to name it after.</returns>
function ExpandIncludeName( const AName, AUnitFile: string ): string;

/// <summary>Finds the end of the string literal that starts at a quote.</summary>
/// <param name="ASource">The text.</param>
/// <param name="APos">Position of the opening quote.</param>
/// <returns>The position after the literal.  A Delphi 12 multi-line string (an odd run of three or
/// more quotes ending its line) runs to the line that holds the same run after leading blanks; an
/// ordinary literal ends at its closing quote or, unterminated, at the end of its line.</returns>
function SkipStringLiteral( const ASource: string; APos: Integer ): Integer;

implementation

uses
  System.SysUtils, System.Character;

function LeadingIdentifier( const AText: string ): string;
begin
  var iLength       := 0;
  while ( iLength < Length( AText ) ) and ( AText[ iLength + 1 ].IsLetterOrDigit or ( AText[ iLength + 1 ] = '_' ) ) do
    Inc( iLength );
  Result            := Copy( AText, 1, iLength );
end;

function IsIncludeDirectiveText( const ADirective: string ): Boolean;
begin
  var sText         := Trim( ADirective );
  if sText.EndsWith( '*)' ) then
    sText           := Copy( sText, 1, Length( sText ) - 2 )
  else if sText.EndsWith( '}' ) then
    sText           := Copy( sText, 1, Length( sText ) - 1 );

  var sName         := LeadingIdentifier( sText );
  var iEnd          := Length( sName ) + 1;
  if not SameText( sName, 'I' ) and not SameText( sName, 'INCLUDE' ) then
    Exit( False );

  // The name must be followed by white space and a file: {$I+} has no space, {$I} no file
  var sArgument     := Trim( Copy( sText, iEnd, MaxInt ) );
  Result            := ( iEnd <= Length( sText ) ) and CharInSet( sText[ iEnd ], [ ' ', #9, #13, #10 ] ) and
    ( sArgument <> '' ) and not CharInSet( sArgument[ 1 ], [ '+', '-' ] ) and
    ( ( sArgument[ 1 ] <> '*' ) or sArgument.StartsWith( '*.' ) );
end;

function ExpandIncludeName( const AName, AUnitFile: string ): string;
begin
  Result            := AName;
  if AName.StartsWith( '*' ) and ( AUnitFile <> '' ) then
    Result          := ChangeFileExt( ExtractFileName( AUnitFile ), '' ) + AName.Substring( 1 );
end;

function SkipStringLiteral( const ASource: string; APos: Integer ): Integer;
begin
  var iLen          := Length( ASource );

  var iRun          := 0;
  while ( APos + iRun <= iLen ) and ( ASource[ APos + iRun ] = '''' ) do
    Inc( iRun );

  if ( iRun >= 3 ) and Odd( iRun ) then
  begin
    var j           := APos + iRun;
    while ( j <= iLen ) and CharInSet( ASource[ j ], [ ' ', #9 ] ) do
      Inc( j );

    if ( j <= iLen ) and CharInSet( ASource[ j ], [ #10, #13 ] ) then
    begin
      // multi-line string: find the closing line
      while j <= iLen do
      begin
        while ( j <= iLen ) and not CharInSet( ASource[ j ], [ #10, #13 ] ) do
          Inc( j );
        while ( j <= iLen ) and CharInSet( ASource[ j ], [ #10, #13 ] ) do
          Inc( j );
        while ( j <= iLen ) and CharInSet( ASource[ j ], [ ' ', #9 ] ) do
          Inc( j );

        var iClosing := 0;
        while ( j + iClosing <= iLen ) and ( ASource[ j + iClosing ] = '''' ) do
          Inc( iClosing );
        if iClosing >= iRun then
          Exit( j + iRun );
      end;
      Exit( iLen + 1 );
    end;
  end;

  // ordinary literal: '' is an escaped quote
  Result            := APos + 1;
  while Result <= iLen do
  begin
    if ASource[ Result ] = '''' then
    begin
      if ( Result < iLen ) and ( ASource[ Result + 1 ] = '''' ) then
        Inc( Result, 2 )
      else
        Exit( Result + 1 );
    end
    else if CharInSet( ASource[ Result ], [ #10, #13 ] ) then
      Exit( Result ) // a Pascal literal ends with its line
    else
      Inc( Result );
  end;
end;

end.
