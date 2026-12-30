{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// Generated layouts of a unit's uses clauses, and a reader that takes a unit apart again, for tests that edit uses clauses:
/// each place where a comment, a directive or a line break may stand is tried with each of them.
/// </summary>
/// <remarks>The reader uses the lexer only, none of the code under test, and keeps every token: a name glued to the one
/// before it, a missing or a stray comma shows.</remarks>
unit UsesClauseShapes;

interface

uses
  System.SysUtils;

type
  /// <summary>A unit's text, taken apart.</summary>
  TUnitParts = record
    /// <summary>The interface's clause after "uses" up to its ";", such as <c>A,B;</c>; '' without one.  A "uses" that does
    /// not start its section gives a "?".</summary>
    InterfaceUses: string;
    /// <summary>The same of the implementation.</summary>
    ImplementationUses: string;
    /// <summary>Every token outside the clauses, separated by blanks.</summary>
    Code: string;
    /// <summary>Every directive and comment, in order, without the <c>// c</c> that describes the entry on its line.</summary>
    Remarks: string;
    /// <summary>The unit each <c>// c</c> stands behind on its line, sorted; an empty name for one that stands behind none.</summary>
    EntryComments: string;
    /// <summary>Takes a text apart.</summary>
    /// <param name="ASource">The unit.</param>
    /// <returns>Its parts.</returns>
    class function Read( const ASource: UTF8String ): TUnitParts; static;
  end;

/// <summary>The text of a clause as <see cref="TUnitParts"/> reads it, after units left or joined it.</summary>
/// <param name="AUses">The clause before.</param>
/// <param name="ARemoved">The units that left.</param>
/// <param name="AFirst">The units added at its start.</param>
/// <param name="ALast">The units added at its end.</param>
/// <returns>The clause; '' when no unit is left.</returns>
function ChangedUses( const AUses: string; const ARemoved, AFirst, ALast: TArray<string> ): string;

/// <summary>Calls a procedure for each layout of a unit, two places at a time holding something unusual.</summary>
/// <param name="AInterface">The interface's units; none for no clause.</param>
/// <param name="AImplementation">The implementation's units; none for no clause.</param>
/// <param name="AProc">Receives each text.</param>
procedure ForEachUsesLayout( const AInterface, AImplementation: TArray<string>; const AProc: TProc<UTF8String> );

type
  /// <summary>A part of a unit that a condition may hold.</summary>
  TUnitPiece = record
    /// <summary>The part.</summary>
    Text: string;
    /// <summary>What another branch holds in its place.</summary>
    Other: string;
    /// <summary>Returns a piece.</summary>
    /// <param name="AText">The part.</param>
    /// <param name="AOther">What another branch holds in its place.</param>
    /// <returns>The piece.</returns>
    class function Make( const AText, AOther: string ): TUnitPiece; static;
  end;

/// <summary>Calls a procedure for each way to put one or two pieces of a unit into conditional blocks that ask for the
/// symbols X and Y: left out, repeated or replaced in the other branch.  The first call has no condition.</summary>
/// <param name="APieces">The unit; each piece gets lines of its own.</param>
/// <param name="AUnseen">True to put include files into the branches too, and to ask for a compiler switch.</param>
/// <param name="AProc">Receives each text.</param>
procedure ForEachConditionalUnit( const APieces: TArray<TUnitPiece>; AUnseen: Boolean; const AProc: TProc<UTF8String> );

/// <summary>What the compiler sees of a text of <see cref="ForEachConditionalUnit"/>.</summary>
/// <param name="ASource">The text, with the include files already in their places.</param>
/// <param name="AX">Whether X is defined.</param>
/// <param name="AY">Whether Y is defined, and the switch on.</param>
/// <returns>The text without its directives and what they leave out.</returns>
function Compiled( const ASource: UTF8String; AX, AY: Boolean ): UTF8String;

/// <summary>Why an edit of the uses clauses is wrong: for each definition of X and Y, and each thing the include file may
/// hold, under which the unit could be read before, the unit must be in the target clause once and not in the other one, and
/// nothing else may change.</summary>
/// <param name="ABefore">The unit before.</param>
/// <param name="AAfter">The unit after.</param>
/// <param name="AUnit">The unit moved or added.</param>
/// <param name="AToImplementation">The clause it went to.</param>
/// <param name="AAlways">True when it was added, False when it was moved: then a combination without it stays so.</param>
/// <param name="AInFront">True when it goes first in its new clause.</param>
/// <returns>What is wrong; '' when nothing is.</returns>
function ConditionalEditFault( const ABefore, AAfter: UTF8String; const AUnit: string;
  AToImplementation, AAlways, AInFront: Boolean ): string;

implementation

uses
  System.Classes, System.RegularExpressions, DelphiLexer;

const
  /// <summary>The comment that describes the entry on its line, and goes with it.</summary>
  ENTRY_COMMENT     = '// c';
  /// <summary>What may stand between two tokens; the first is nothing at all, the last two only before a unit.</summary>
  GAPS: array[ 0..12 ] of string = ( '', ' ', #13#10, '{ c }', ' { c } ', '(* c *)', ENTRY_COMMENT + #13#10, ' ' + ENTRY_COMMENT + #13#10'  ',
    #13#10'  // a line of its own'#13#10'  ', '{$DEFINE P}', ' {$DEFINE P} ', '{$IFDEF Q}Q,{$ENDIF}', ' {$IFDEF Q}Q,{$ENDIF} ' );
  /// <summary>The include file of <see cref="ForEachConditionalUnit"/>.</summary>
  UNSEEN            = '{$I Unseen.inc}';

class function TUnitParts.Read( const ASource: UTF8String ): TUnitParts;
var
  Token             : TToken;
begin
  Result            := Default( TUnitParts );
  var bUses         := False;
  var bName         := False;
  var bImplementation := False;
  var bStart        := False; // of a section
  var bInterface    := False;
  var sName         := ''; // the last unit of a clause, and its line
  var iNameLine     := -1;
  var oDescribed    := TStringList.Create;
  var oLexer        := TDelphiLexer.Create( '', ASource );
  try
    while oLexer.NextToken( Token ) do
      if Token.Kind in [ tkComment, tkDirective ] then
      begin
        if Token.Value.TrimRight <> ENTRY_COMMENT then
          Result.Remarks := Result.Remarks + Token.Value
        else if Token.Line = iNameLine then
          oDescribed.Add( sName )
        else
          oDescribed.Add( '' );
      end
      else if Token.Kind = tkI_uses then
      begin
        bUses       := True;
        bName       := False;
        if not bStart then
          if bImplementation then
            Result.ImplementationUses := Result.ImplementationUses + '?'
          else
            Result.InterfaceUses := Result.InterfaceUses + '?';
        bStart      := False;
      end
      else if bUses then
      begin
        var sText   := Token.Value;
        if bName and Token.IsIdent then
          sText     := ' ' + sText; // two names without a comma
        if bImplementation then
          Result.ImplementationUses := Result.ImplementationUses + sText
        else
          Result.InterfaceUses := Result.InterfaceUses + sText;
        bName       := Token.IsIdent;
        if bName then
        begin
          sName     := Token.Value;
          iNameLine := Token.Line;
        end;
        bUses       := Token.Kind <> tkSemicolon;
      end
      else
      begin
        Result.Code := Result.Code + Token.Value + ' ';
        iNameLine   := -1; // a comment behind this describes other code
        bStart      := ( Token.Kind = tkI_implementation ) or ( Token.Kind = tkI_interface ) and not bInterface;
        bInterface  := bInterface or bStart;
        bImplementation := bImplementation or ( Token.Kind = tkI_implementation );
      end;
    oDescribed.Sort;
    Result.EntryComments := oDescribed.CommaText;
  finally
    oLexer.Free;
    oDescribed.Free;
  end;
end;

function ChangedUses( const AUses: string; const ARemoved, AFirst, ALast: TArray<string> ): string;
begin
  var aUnits        := AFirst;
  if AUses <> '' then
    for var sUnit in AUses.TrimRight( [ ';' ] ).Split( [ ',' ] ) do
    begin
      var bStays    := True;
      for var sRemoved in ARemoved do
        bStays      := bStays and not SameText( sRemoved, sUnit );
      if bStays then
        aUnits      := aUnits + [ sUnit ];
    end;
  aUnits            := aUnits + ALast;
  Result            := string.Join( ',', aUnits );
  if Result <> '' then
    Result          := Result + ';';
end;

/// <summary>One section's start: the gap after its keyword and its clause.</summary>
/// <param name="AUnits">The units; none for no clause.</param>
/// <param name="AGaps">The text of each place: after the keyword, after "uses", after each unit and each comma, after ";".</param>
/// <returns>The text.</returns>
function ClauseText( const AUnits, AGaps: TArray<string> ): string;
begin
  Result            := AGaps[ 0 ];
  if AUnits = nil then
    Exit;
  Result            := Result + 'uses' + AGaps[ 1 ];
  for var I := 0 to High( AUnits ) do
    if I < High( AUnits ) then
      Result        := Result + AUnits[ I ] + AGaps[ 2 * I + 2 ] + ',' + AGaps[ 2 * I + 3 ]
    else
      Result        := Result + AUnits[ I ] + AGaps[ 2 * I + 2 ] + ';' + AGaps[ 2 * I + 3 ];
end;

procedure ForEachUsesLayout( const AInterface, AImplementation: TArray<string>; const AProc: TProc<UTF8String> );
var
  Filled            : TArray<string>;

  { The gaps that may stand at a place of the longer clause. }
  function MayStand( APlace, AGap, APlaces: Integer ): Boolean;
  begin
    if GAPS[ AGap ] = '' then
      Result        := APlace >= 2 // "interfaceuses" and "usesA" are other code
    else if GAPS[ AGap ].Contains( 'Q,' ) then
      Result        := Odd( APlace ) and ( APlace < APlaces - 1 ) // an entry stands after "uses" or a comma
    else
      Result        := True;
  end;

  procedure Call;
  begin
    AProc( UTF8Encode( 'unit Subject;'#13#10'interface' + ClauseText( AInterface, Filled ) +
      #13#10'type'#13#10'  TFoo = Integer;'#13#10'implementation' + ClauseText( AImplementation, Filled ) +
      #13#10'procedure Local;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10 ) );
  end;

begin
  var iUnits        := Length( AInterface );
  if Length( AImplementation ) > iUnits then
    iUnits          := Length( AImplementation );
  var iPlaces       := 2 * iUnits + 2;
  for var bOwnLines := False to True do
    for var iPlace := 0 to iPlaces - 2 do
      for var iOther := iPlace + 1 to iPlaces - 1 do
        for var iGap := 0 to High( GAPS ) do
          for var iOtherGap := 0 to High( GAPS ) do
            if MayStand( iPlace, iGap, iPlaces ) and MayStand( iOther, iOtherGap, iPlaces ) then
            begin
              Filled := nil;
              SetLength( Filled, iPlaces );
              Filled[ 0 ] := #13#10;
              for var I := 1 to iPlaces - 2 do
                if Odd( I ) and bOwnLines then
                  Filled[ I ] := #13#10'  '
                else if Odd( I ) then
                  Filled[ I ] := ' ';
              Filled[ iPlace ] := GAPS[ iGap ];
              Filled[ iOther ] := GAPS[ iOtherGap ];
              Call;
            end;
end;

class function TUnitPiece.Make( const AText, AOther: string ): TUnitPiece;
begin
  Result.Text       := AText;
  Result.Other      := AOther;
end;

procedure ForEachConditionalUnit( const APieces: TArray<TUnitPiece>; AUnseen: Boolean; const AProc: TProc<UTF8String> );
const
  // %0:s is the piece, %1:s what replaces it
  LAST_SEEN         = 6;
  WRAPS             : array[ 0..LAST_SEEN + 5 ] of string = ( '{$IFDEF X}%0:s{$ENDIF}', '{$IFNDEF X} %0:s {$ENDIF}',
    '{$IFDEF X} %0:s {$ELSE} %0:s {$ENDIF}', '{$IFDEF X}%0:s{$ELSE}%1:s{$ENDIF}', '{$IF Defined( X )} %1:s {$ELSE} %0:s {$IFEND}',
    '{$IFDEF Y} %0:s {$ENDIF}', '{$IFDEF X} %0:s {$ELSEIF Defined( Y )} %1:s {$ELSE} %0:s {$ENDIF}',
    '{$IFDEF X}' + UNSEEN + '{$ENDIF} %0:s', '%0:s {$IFNDEF X}' + UNSEEN + '{$ENDIF}', '{$IFDEF X} %0:s {$ELSE}' + UNSEEN + '{$ENDIF}',
    '{$IFDEF X}' + UNSEEN + '{$ELSE} %0:s {$ENDIF}', '{$IFOPT Y+} %0:s {$ELSE} %1:s {$ENDIF}' );

  procedure Call( AFirst, AFirstWrap, ASecond, ASecondWrap: Integer );
  begin
    var sText       := '';
    for var I := 0 to High( APieces ) do
    begin
      var sPiece    := APieces[ I ].Text;
      if I = AFirst then
        sPiece      := Format( WRAPS[ AFirstWrap ], [ APieces[ I ].Text, APieces[ I ].Other ] )
      else if I = ASecond then
        sPiece      := Format( WRAPS[ ASecondWrap ], [ APieces[ I ].Text, APieces[ I ].Other ] );
      sText         := sText + sPiece + #13#10;
    end;
    AProc( UTF8Encode( sText ) );
  end;

begin
  var iLastWrap     := LAST_SEEN;
  if AUnseen then
    iLastWrap       := High( WRAPS );
  Call( -1, 0, -1, 0 );
  for var iFirst := 0 to High( APieces ) do
    for var iFirstWrap := 0 to iLastWrap do
    begin
      Call( iFirst, iFirstWrap, -1, 0 );
      for var iSecond := iFirst + 1 to High( APieces ) do
        for var iSecondWrap := 0 to iLastWrap do
          Call( iFirst, iFirstWrap, iSecond, iSecondWrap );
    end;
end;

function Compiled( const ASource: UTF8String; AX, AY: Boolean ): UTF8String;
begin
  var sRest         := UTF8ToString( ASource );
  var sSeen         := '';
  var bSeen         := True; // the blocks do not nest
  var bDecided      := False;
  repeat
    var iStart      := Pos( '{$', sRest );
    if iStart = 0 then
      iStart        := Length( sRest ) + 1;
    if bSeen then
      sSeen         := sSeen + Copy( sRest, 1, iStart - 1 ) + ' ';
    Delete( sRest, 1, iStart - 1 );
    var sDirective  := Copy( sRest, 1, Pos( '}', sRest ) );
    Delete( sRest, 1, Length( sDirective ) );
    if ( sDirective = '{$ENDIF}' ) or ( sDirective = '{$IFEND}' ) then
    begin
      bSeen         := True;
      bDecided      := False;
    end
    else if sDirective <> '' then
    begin
      var bAsked    := True; // {$ELSE}
      if sDirective.Contains( 'X' ) then
        bAsked      := AX <> sDirective.Contains( 'IFNDEF' )
      else if sDirective.Contains( 'Y' ) then
        bAsked      := AY;
      bSeen         := bAsked and not bDecided;
      bDecided      := bDecided or bAsked;
    end;
  until sRest = '';
  Result            := UTF8Encode( sSeen );
end;

function ConditionalEditFault( const ABefore, AAfter: UTF8String; const AUnit: string;
  AToImplementation, AAlways, AInFront: Boolean ): string;
const
  // What the include file may hold; %s is the unit
  CONTENTS: array[ 0..9 ] of string = ( '', 'uses %s;', 'uses Z;', '%s,', ', %s', 'Z,', ', Z', '%s;', ';', 'const cZ = 1;' );

  // True when the unit has both sections once, and at most one clause in each.
  function IsWellFormed( const AParts: TUnitParts ): Boolean;
  const
    CLAUSE          = '^(\w+(,\w+)*;)?$';
  begin
    Result          := TRegEx.IsMatch( AParts.InterfaceUses, CLAUSE ) and TRegEx.IsMatch( AParts.ImplementationUses, CLAUSE ) and
      ( TRegEx.Matches( AParts.Code, '\binterface\b' ).Count = 1 ) and ( TRegEx.Matches( AParts.Code, '\bimplementation\b' ).Count = 1 );
  end;

  function Lists( const AUses: string ): Boolean;
  begin
    Result          := ( ',' + AUses.Replace( ';', ',' ) ).Contains( ',' + AUnit + ',' );
  end;

  function FaultOf( const ASeenBefore, ASeenAfter: UTF8String ): string;
  begin
    var Before      := TUnitParts.Read( ASeenBefore );
    var After       := TUnitParts.Read( ASeenAfter );
    if not IsWellFormed( Before ) then
      Exit( '' );
    var sTarget     := Before.InterfaceUses;
    var sOther      := Before.ImplementationUses;
    var sNewTarget  := After.InterfaceUses;
    var sNewOther   := After.ImplementationUses;
    if AToImplementation then
    begin
      sTarget       := Before.ImplementationUses;
      sOther        := Before.InterfaceUses;
      sNewTarget    := After.ImplementationUses;
      sNewOther     := After.InterfaceUses;
    end;
    if not Lists( sTarget ) and ( AAlways or Lists( sOther ) ) then
      if AInFront then
        sTarget     := ChangedUses( sTarget, [], [ AUnit ], [] )
      else
        sTarget     := ChangedUses( sTarget, [], [], [ AUnit ] );
    sOther          := ChangedUses( sOther, [ AUnit ], [], [] );
    Result          := '';
    if ( sTarget <> sNewTarget ) or ( sOther <> sNewOther ) or ( Before.Code <> After.Code ) then
      Result        := Format( 'wanted "%s" and "%s", got "%s" and "%s"', [ sTarget, sOther, sNewTarget, sNewOther ] );
  end;

begin
  var sBefore       := UTF8ToString( ABefore );
  var sAfter        := UTF8ToString( AAfter );
  for var sContent in CONTENTS do
  begin
    var sFile       := sContent.Replace( '%s', AUnit );
    for var bX := False to True do
      for var bY := False to True do
      begin
        Result      := FaultOf( Compiled( UTF8Encode( sBefore.Replace( UNSEEN, sFile ) ), bX, bY ),
          Compiled( UTF8Encode( sAfter.Replace( UNSEEN, sFile ) ), bX, bY ) );
        if Result <> '' then
          Exit( Format( 'X %s, Y %s, file "%s": %s'#13#10'%s'#13#10'became'#13#10'%s',
              [ BoolToStr( bX, True ), BoolToStr( bY, True ), sFile, Result, sBefore, sAfter ] ) );
      end;
    if not sBefore.Contains( UNSEEN ) then
      Exit;
  end;
end;

end.
