{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ConditionalTokens;

/// <summary>The tokens of a source as the compiler would see them under each combination of its <c>{$IFDEF}</c> and
/// <c>{$IF}</c> conditions, so that what is read from a unit, or changed in it, holds for all of them.</summary>
/// <remarks>RTL only, so the test suite links it.  No condition is evaluated: two blocks get the same answer when they ask
/// the same question ( <c>{$IFDEF X}</c>, <c>{$IFNDEF X}</c>, <c>{$IF Defined( X )}</c> ) and nothing in between can have
/// changed it.  Combinations no compiler can have may therefore occur, but none it can have is left out.  Two texts with the
/// same directives ask the same questions, so their combinations can be compared.</remarks>

interface

uses
  System.SysUtils, System.Generics.Collections, DelphiLexer;

type
  /// <summary>The conditions decided so far, by <see cref="TOpenBlock.Key"/>.</summary>
  TConditionChoices = TDictionary<string, Boolean>;

  /// <summary>A conditional block that is not decided, so the tokens of several branches follow each other.</summary>
  TOpenBlock = record
    /// <summary>The condition to decide first.</summary>
    Key: string;
    /// <summary>Index among the selected tokens of each branch's first token; the last is that of the token after the
    /// block.</summary>
    Bounds: TArray<Integer>;
  end;

  /// <summary>A source's tokens, from which those of a combination of conditions are selected.</summary>
  TConditionalTokens = class
  private type
    /// <summary>What a directive means for the blocks.</summary>
    TDirective = record
      /// <summary>1 when it opens a block, -1 when it closes one, 0 otherwise.</summary>
      Nesting: Integer;
      /// <summary>True for <c>{$ELSE}</c> and <c>{$ELSEIF}</c>.</summary>
      IsElse: Boolean;
      /// <summary>The question it asks; '' for <c>{$ELSE}</c> and every directive that asks none.</summary>
      Key: string;
      /// <summary>True when it asks for the contrary, as <c>{$IFNDEF}</c> does.</summary>
      Negated: Boolean;
    end;
  private
    /// <summary>The tokens, not owned.</summary>
    FTokens: TArray<TToken>;
    /// <summary>For each token, what it means as a directive.</summary>
    FDirectives: TArray<TDirective>;
    /// <summary>True to select include directives too.</summary>
    FKeepIncludes: Boolean;
  public
    /// <summary>Reads the directives among the tokens.</summary>
    /// <param name="ATokens">The tokens, not owned; from the start of the source, as a <c>{$DEFINE}</c> counts for what
    /// follows it.</param>
    /// <param name="AKeepIncludes">True to select include directives as tokens; no other directive ever is.</param>
    /// <param name="ARelevant">For each token whether it can be selected, or, for a directive, whether its block counts; nil
    /// for all.  What is left out still tells one question from a later one.</param>
    constructor Create( const ATokens: TArray<TToken>; AKeepIncludes: Boolean; const ARelevant: TArray<Boolean> = nil );
    /// <summary>Selects the tokens under some decided conditions.</summary>
    /// <param name="AChoices">The decided conditions.</param>
    /// <param name="ASelected">Receives the tokens, in order; those of every possible branch of an undecided block.</param>
    /// <param name="AOpen">Receives the undecided blocks, in the order they start.</param>
    procedure Select( AChoices: TConditionChoices; ASelected: TList<TToken>; AOpen: TList<TOpenBlock> );
  end;

  /// <summary>Goes through every combination of the conditions that turn out to matter:
  /// <c>repeat sKey := Read( oWalk.Choices ) until not oWalk.Next( sKey );</c></summary>
  TConditionWalk = class
  private
    /// <summary>Backing field for <see cref="Choices"/>.</summary>
    FChoices: TConditionChoices;
    /// <summary>The decided conditions, the first one first.</summary>
    FKeys: TList<string>;
    /// <summary>How many more combinations may be given.</summary>
    FLeft: Integer;
    /// <summary>Backing field for <see cref="TooMany"/>.</summary>
    FTooMany: Boolean;
  public
    /// <summary>Starts with no condition decided.</summary>
    /// <param name="AMaximum">The most sets of choices to give.</param>
    constructor Create( AMaximum: Integer );
    /// <summary>Releases the lists.</summary>
    destructor Destroy; override;
    /// <summary>Goes on to the next set of choices.</summary>
    /// <param name="AKey">A <see cref="TOpenBlock.Key"/> that the current choices leave open and that must be decided, or
    /// '' when they were enough.</param>
    /// <returns>False at the end: every combination was given, or <see cref="TooMany"/> is set.</returns>
    function Next( const AKey: string ): Boolean;
    /// <summary>The current choices.</summary>
    property Choices: TConditionChoices read FChoices;
    /// <summary>True when the walk stopped at its maximum.</summary>
    property TooMany: Boolean read FTooMany;
  end;

/// <summary>Classifies a compiler directive for conditional nesting.</summary>
/// <param name="AValue">The directive token's text, braces included.</param>
/// <param name="IsElse">Set when the directive is {$ELSE} or {$ELSEIF}.</param>
/// <returns>+1 for a directive opening a conditional block, -1 for one closing it, 0 otherwise.</returns>
function DirectiveNesting( const AValue: string; out IsElse: Boolean ): Integer;

/// <summary>The condition of an {$IF} or {$ELSEIF} directive.</summary>
/// <param name="AValue">The directive token's text, braces included.</param>
/// <returns>The condition as written; '' for any other directive.</returns>
function DirectiveCondition( const AValue: string ): string;

/// <summary>True for an include directive ( {$I file}, {$INCLUDE file} ), not for the {$I+} / {$I-} switch.</summary>
/// <param name="AValue">The directive token's text, braces included.</param>
/// <returns>True when the directive includes a file.</returns>
function IsIncludeDirective( const AValue: string ): Boolean;

/// <summary>True when the answer to an {$IF} or {$ELSEIF} may depend on the units used before it: it asks for a name that one
/// of them may declare ( <c>Declared( TFoo )</c>, <c>FooVersion &gt; 3</c> ).</summary>
/// <param name="AValue">The directive token's text, braces included.</param>
/// <returns>False for any other directive, and when it asks for symbols, the compiler's version and sizes only.</returns>
function AsksForDeclarations( const AValue: string ): Boolean;

implementation

uses
  DirectiveRules;

function IsIncludeDirective( const AValue: string ): Boolean;
begin
  Result            := IsIncludeDirectiveText( Copy( AValue, Pos( '$', AValue ) + 1, MaxInt ) );
end;

/// <summary>A directive's name and argument in upper case, without the brace and "$" before them.</summary>
/// <param name="AValue">The directive token's text.</param>
/// <returns>The text, such as <c>IFDEF X}</c>.</returns>
function DirectiveText( const AValue: string ): string;
begin
  Result            := UpperCase( AValue ).TrimLeft( [ '{', '(', '*', '$', ' ' ] );
end;

function DirectiveNesting( const AValue: string; out IsElse: Boolean ): Integer;
var
  S                 : string;
begin
  S                 := DirectiveText( AValue );
  IsElse            := S.StartsWith( 'ELSE' );
  if S.StartsWith( 'ENDIF' ) or S.StartsWith( 'IFEND' ) then
    Result          := -1
  else if S.StartsWith( 'IFDEF' ) or S.StartsWith( 'IFNDEF' ) or S.StartsWith( 'IFOPT' ) or
    ( S.StartsWith( 'IF' ) and ( Length( S ) > 2 ) and CharInSet( S[ 3 ], [ ' ', '(', #9, #10, #13 ] ) ) then
    Result          := 1
  else
    Result          := 0;
end;

function DirectiveCondition( const AValue: string ): string;
begin
  var sText         := DirectiveText( AValue );
  var iName         := 2;
  if sText.StartsWith( 'ELSEIF' ) then
    iName           := 6;
  if not ( sText.StartsWith( 'IF' ) or ( iName = 6 ) ) or
    ( Length( sText ) > iName ) and CharInSet( sText[ iName + 1 ], [ 'A'..'Z', '0'..'9', '_' ] ) then
    Exit( '' );
  Result            := Copy( AValue, Length( AValue ) - Length( sText ) + iName + 1, MaxInt );
  if Result.EndsWith( '*)' ) then
    SetLength( Result, Length( Result ) - 2 )
  else if Result.EndsWith( '}' ) then
    SetLength( Result, Length( Result ) - 1 );
end;

function AsksForDeclarations( const AValue: string ): Boolean;
const
  // Declared by the unit System, which is used before all others
  FIXED: array[ 0..7 ] of string = ( 'CompilerVersion', 'RTLVersion', 'SizeOf', 'Pointer', 'NativeInt', 'Char', 'True', 'False' );
var
  Token             : TToken;
begin
  Result            := False;
  var bSymbol       := False; // in "Defined( X )"
  var oLexer        := TDelphiLexer.Create( '', UTF8Encode( DirectiveCondition( AValue ) ) );
  try
    while not Result and oLexer.NextTokenNoComment( Token ) do
      if SameText( Token.Value, 'Defined' ) then
        bSymbol     := True
      else if Token.Kind = tkRParan then
        bSymbol     := False
      else if Token.IsFreeUsableIdent and not bSymbol then
      begin
        Result      := True;
        for var sFixed in FIXED do
          Result    := Result and not SameText( Token.Value, sFixed );
      end;
  finally
    oLexer.Free;
  end;
end;

{ TConditionWalk }

constructor TConditionWalk.Create( AMaximum: Integer );
begin
  inherited Create;
  FChoices          := TConditionChoices.Create;
  FKeys             := TList<string>.Create;
  FLeft             := AMaximum - 1;
end;

destructor TConditionWalk.Destroy;
begin
  FKeys.Free;
  FChoices.Free;
  inherited Destroy;
end;

function TConditionWalk.Next( const AKey: string ): Boolean;
begin
  if AKey <> '' then
  begin
    FChoices.Add( AKey, True );
    FKeys.Add( AKey );
  end
  else
  begin
    // The last condition whose other answer is still to come
    while ( FKeys.Count > 0 ) and not FChoices[ FKeys.Last ] do
    begin
      FChoices.Remove( FKeys.Last );
      FKeys.Delete( FKeys.Count - 1 );
    end;
    if FKeys.Count = 0 then
      Exit( False );
    FChoices[ FKeys.Last ] := False;
  end;
  Dec( FLeft );
  FTooMany          := FLeft < 0;
  Result            := not FTooMany;
end;

{ TConditionalTokens }

constructor TConditionalTokens.Create( const ATokens: TArray<TToken>; AKeepIncludes: Boolean; const ARelevant: TArray<Boolean> );
var
  SymbolChanges     : TDictionary<string, Integer>; // {$DEFINE} and {$UNDEF} of each symbol so far
  Includes, Changes, Directives: Integer;

  // The symbol after the directive's name.
  function SymbolOf( const AText, AName: string ): string;
  begin
    Result          := LeadingIdentifier( Copy( AText, Length( AName ) + 1, MaxInt ).TrimLeft );
  end;

  // Whether a symbol is defined, between two directives that may change that; an include file may change any.
  function SymbolKey( const ASymbol: string ): string;
  begin
    var iChanges    := 0;
    SymbolChanges.TryGetValue( ASymbol, iChanges );
    Result          := Format( 'DEFINED(%s)#%d', [ ASymbol, iChanges + Includes ] );
  end;

  // The question of an {$IF} or {$ELSEIF}.
  function ConditionKey( const ACondition: string; out ANegated: Boolean ): string;
  const
    NOT_PREFIX      = 'NOT';
    DEFINED_PREFIX  = 'DEFINED(';
  begin
    Result          := UpperCase( ACondition ).Replace( ' ', '' ).Replace( #9, '' ).Replace( #13, '' ).Replace( #10, '' );
    var sAsked      := Result;
    ANegated        := sAsked.StartsWith( NOT_PREFIX + DEFINED_PREFIX );
    if ANegated then
      sAsked        := Copy( sAsked, Length( NOT_PREFIX ) + 1, MaxInt );
    var sSymbol     := SymbolOf( sAsked, DEFINED_PREFIX );
    if sAsked = DEFINED_PREFIX + sSymbol + ')' then
      Exit( SymbolKey( sSymbol ) );
    ANegated        := False;
    if Result.Contains( 'DECLARED(' ) then
      Result        := Format( '%s@%d', [ Result, Directives ] ) // a declaration in between may change it
    else
      Result        := Format( '%s#%d', [ Result, Changes ] );
  end;

begin
  inherited Create;
  FKeepIncludes     := AKeepIncludes;
  SetLength( FTokens, Length( ATokens ) );
  SetLength( FDirectives, Length( ATokens ) );
  var iKept         := 0;
  Includes          := 0;
  Changes           := 0;
  Directives        := 0;
  SymbolChanges     := TDictionary<string, Integer>.Create;
  try
    for var I := 0 to High( ATokens ) do
    begin
      var bKept     := ( ARelevant = nil ) or ARelevant[ I ];
      if bKept then
      begin
        FTokens[ iKept ] := ATokens[ I ];
        Inc( iKept );
      end;
      if ATokens[ I ].Kind <> tkDirective then
        Continue;
      Inc( Directives );
      var sText     := DirectiveText( ATokens[ I ].Value );
      var rDirective := Default( TDirective );
      rDirective.Nesting := DirectiveNesting( ATokens[ I ].Value, rDirective.IsElse );
      var sCondition := DirectiveCondition( ATokens[ I ].Value );
      var sName     := LeadingIdentifier( sText );
      if ( sName = 'IFDEF' ) or ( sName = 'IFNDEF' ) then
      begin
        rDirective.Key := SymbolKey( SymbolOf( sText, sName ) );
        rDirective.Negated := sName = 'IFNDEF';
      end
      else if sCondition <> '' then
        rDirective.Key := ConditionKey( sCondition, rDirective.Negated )
      else if rDirective.Nesting > 0 then
        rDirective.Key := Format( '%s@%d', [ sText, Directives ] ) // {$IFOPT}: a switch may change anywhere
      else if ( sName = 'DEFINE' ) or ( sName = 'UNDEF' ) then
      begin
        var sSymbol := SymbolOf( sText, sName );
        var iChanges := 0;
        SymbolChanges.TryGetValue( sSymbol, iChanges );
        SymbolChanges.AddOrSetValue( sSymbol, iChanges + 1 );
        Inc( Changes );
      end
      else if IsIncludeDirective( ATokens[ I ].Value ) then
      begin
        Inc( Includes );
        Inc( Changes );
      end;
      if bKept then
        FDirectives[ iKept - 1 ] := rDirective;
    end;
    SetLength( FTokens, iKept );
    SetLength( FDirectives, iKept );
  finally
    SymbolChanges.Free;
  end;
end;

procedure TConditionalTokens.Select( AChoices: TConditionChoices; ASelected: TList<TToken>; AOpen: TList<TOpenBlock> );
type
  { A block being walked. }
  TFrame = record
    OuterSelected: Boolean;
    Selected: Boolean; // the current branch
    Decided: Boolean; // no later branch can be taken
    OpenIndex: Integer; // in AOpen; -1 while no branch is undecided
  end;
var
  Frames            : TStack<TFrame>;
  Frame             : TFrame;
  Block             : TOpenBlock;

  // Enters a branch of Frame.
  procedure EnterBranch( const ADirective: TDirective );
  begin
    Frame.Selected  := False;
    if Frame.Decided then
      Exit;
    var bAnswer     := True; // of an {$ELSE}
    var bKnown      := ADirective.Key = '';
    if not bKnown then
    begin
      bKnown        := AChoices.TryGetValue( ADirective.Key, bAnswer );
      bAnswer       := bAnswer <> ADirective.Negated;
    end;
    if bKnown and not bAnswer then
      Exit;
    Frame.Selected  := True;
    Frame.Decided   := bKnown;
    if Frame.OpenIndex >= 0 then
    begin
      Block         := AOpen[ Frame.OpenIndex ];
      Block.Bounds  := Block.Bounds + [ ASelected.Count ];
      AOpen[ Frame.OpenIndex ] := Block;
    end
    else if not bKnown then
    begin
      Block         := Default( TOpenBlock );
      Block.Key     := ADirective.Key;
      Block.Bounds  := [ ASelected.Count ];
      Frame.OpenIndex := AOpen.Add( Block );
    end;
  end;

  procedure CloseBlock;
  begin
    if Frame.OpenIndex < 0 then
      Exit;
    Block           := AOpen[ Frame.OpenIndex ];
    Block.Bounds    := Block.Bounds + [ ASelected.Count ];
    AOpen[ Frame.OpenIndex ] := Block;
  end;

begin
  ASelected.Clear;
  AOpen.Clear;
  var bSelected     := True;
  Frames            := TStack<TFrame>.Create;
  try
    for var I := 0 to High( FTokens ) do
    begin
      if FTokens[ I ].Kind <> tkDirective then
      begin
        if bSelected then
          ASelected.Add( FTokens[ I ] );
      end
      else if FDirectives[ I ].Nesting > 0 then
      begin
        Frame.OuterSelected := bSelected;
        Frame.Decided := not bSelected;
        Frame.OpenIndex := -1;
        EnterBranch( FDirectives[ I ] );
        bSelected   := Frame.Selected;
        Frames.Push( Frame );
      end
      else if ( FDirectives[ I ].Nesting < 0 ) and ( Frames.Count > 0 ) then
      begin
        Frame       := Frames.Pop;
        CloseBlock;
        bSelected   := Frame.OuterSelected;
      end
      else if FDirectives[ I ].IsElse and ( Frames.Count > 0 ) then
      begin
        Frame       := Frames.Pop;
        EnterBranch( FDirectives[ I ] );
        bSelected   := Frame.Selected;
        Frames.Push( Frame );
      end
      else if bSelected and FKeepIncludes and IsIncludeDirective( FTokens[ I ].Value ) then
        ASelected.Add( FTokens[ I ] );
    end;
    // A block without an end runs to the end of the source
    while Frames.Count > 0 do
    begin
      Frame         := Frames.Pop;
      CloseBlock;
    end;
  finally
    Frames.Free;
  end;
end;

end.
