{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>What Find/Use Unit does without the IDE: which edits add the chosen units to a uses clause and take the moved
/// ones out of the other, and which names a filter matches.</summary>
/// <remarks>RTL only, so the test suite links it.</remarks>
unit UseUnitCore;

{$I ..\DelphiExtension.inc}

interface

uses
  DelphiDesignerParser, UsesClauseManagerCore;

type
  /// <summary>What the form of a unit is.</summary>
  TFormResourceType = (
    /// <summary>A form, or anything that is neither of the others.</summary>
    ftForm,
    /// <summary>A frame.</summary>
    ftFrame,
    /// <summary>A data module.</summary>
    ftDataModule
  );

  /// <summary>What the user asked for.</summary>
  TUseUnitRequest = record
    /// <summary>The units to use, named as they are to be written.</summary>
    UnitNames: TArray<string>;
    /// <summary>True for the implementation's uses clause, False for the interface's.</summary>
    ToImplementation: Boolean;
    /// <summary>True to move a unit the interface uses when it is added to the implementation; otherwise it stays.</summary>
    AllowMoveFromInterface: Boolean;
    /// <summary>True to start a line for every added unit.</summary>
    EveryUnitOnSingleLine: Boolean;
    /// <summary>The editor's right margin: the column an added unit is wrapped at.</summary>
    RightMargin: Integer;
    /// <summary>The project's unit scope names: a clause may name <c>Vcl.Forms</c> as <c>Forms</c>.</summary>
    ScopeNames: TArray<string>;
    /// <summary>The names of the units the project has: a unit of its own called <c>Forms</c> is what <c>Forms</c> means.</summary>
    KnownUnits: TArray<string>;
  end;

  /// <summary>The result of planning a request.</summary>
  TUseUnitOutcome = (
    /// <summary>Every unit is already where it is wanted: there is nothing to change.</summary>
    uoNothingToAdd,
    /// <summary>The change cannot be made safely; the message says why.</summary>
    uoRefused,
    /// <summary>The edits carry the request out.</summary>
    uoPlanned
  );

/// <summary>Tells from a unit's text what its form is, by the ancestor its class names.  Safe on any thread.</summary>
/// <param name="ASource">The unit's text.</param>
/// <param name="AFormName">The form's name, which is its class's without the leading T.</param>
/// <returns>A frame or a data module when the ancestor's name starts with TFrame or TDataModule; otherwise a form.</returns>
function FormResourceTypeOf( const ASource, AFormName: string ): TFormResourceType;

/// <summary>Whether a uses clause can name the file: a project also lists resource scripts, text files and the like.</summary>
/// <param name="AFileName">The file, with or without its folder.</param>
/// <returns>True for a .pas or .dcu file.</returns>
function IsUnitFile( const AFileName: string ): Boolean;

/// <summary>What the name of every file in or below a folder starts with.</summary>
/// <param name="AFolder">The folder, as <c>ExtractFileDir</c> gives it: a drive's root ends with its backslash, no other
/// folder does.</param>
/// <returns>The folder with exactly one backslash at the end; '' for ''.</returns>
function FolderPrefix( const AFolder: string ): string;

/// <summary>Why a chosen unit can never be named in the edited unit's uses clauses.</summary>
/// <param name="AUnit">The chosen unit.</param>
/// <param name="AEditedUnit">The unit being edited.</param>
/// <param name="AProject">The project's name, which is its program's, library's or package's; '' without a project.</param>
/// <returns>The reason, a whole sentence; '' when the unit may be used.</returns>
function UnusableUnitReason( const AUnit, AEditedUnit, AProject: string ): string;

/// <summary>What the user is told once a request has been planned and its edits, if any, made.</summary>
/// <param name="AOutcome">What the planning came to.</param>
/// <param name="ARefusal">The reason of a refusal.</param>
/// <param name="AUnusable">The reasons of the chosen units left out ( <see cref="UnusableUnitReason"/> ), each on a line of
/// its own after a line break; '' when none was.</param>
/// <returns>The text; '' when everything asked for was planned.</returns>
/// <exception cref="System.SysUtils.EArgumentOutOfRangeException">AOutcome is not one this function knows.</exception>
function UseUnitsReport( const AOutcome: TUseUnitOutcome; const ARefusal, AUnusable: string ): string;

/// <summary>
/// Plans the edits that add units to a uses clause.  A unit the other section uses is taken out there ( through
/// <c>TUsesClauseRefactorer.PlanMoves</c>, as the Uses Clause Manager does ) and keeps its <c>in</c> path.  Refuses, changing nothing, when a clause or a
/// unit in it depends on a compiler directive, comes from an include file, or cannot be read completely.
/// </summary>
/// <param name="AParser">The unit, parsed with ParseUsesOnly.</param>
/// <param name="ARequest">What to add, and where.</param>
/// <param name="AEdits">Receives the edits against AParser.Text, in order; nil unless planned.</param>
/// <param name="AMessage">Receives the reason of a refusal; '' otherwise.</param>
/// <returns>Whether there is anything to do, and whether it can be done.</returns>
function PlanUseUnits( AParser: TDesignerParser; const ARequest: TUseUnitRequest; out AEdits: TArray<TUsesEdit>;
  out AMessage: string ): TUseUnitOutcome;

/// <summary>
/// True when a name matches a wildcard pattern, where <c>*</c> stands for any run of characters and <c>?</c> for exactly one.
/// Case matters.
/// </summary>
/// <param name="AName">The name.</param>
/// <param name="APattern">The pattern.</param>
/// <returns>True when the pattern covers the whole name.</returns>
function MatchesWildcard( const AName, APattern: string ): Boolean;

/// <summary>
/// True when a name matches one part of the filter: text without a wildcard is found anywhere in the name, and a pattern
/// may start and end anywhere in it unless it starts or ends with a wildcard itself.  A "." after the text matches the end
/// of the name, so <c>utils.</c> finds <c>SysUtils</c> and not <c>UtilsTest</c>.  Case matters.
/// </summary>
/// <param name="AName">The name, without an extension.</param>
/// <param name="AFilterPart">One blank-separated part of the filter.</param>
/// <returns>True when the name matches.</returns>
function MatchesFilterPart( const AName, AFilterPart: string ): Boolean;

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions;

function IsUnitFile( const AFileName: string ): Boolean;
begin
  var sExtension    := ExtractFileExt( AFileName );
  Result            := SameText( sExtension, '.pas' ) or SameText( sExtension, '.dcu' );
end;

function FolderPrefix( const AFolder: string ): string;
begin
  Result            := AFolder;
  if Result <> '' then
    Result          := IncludeTrailingPathDelimiter( Result );
end;

function FormResourceTypeOf( const ASource, AFormName: string ): TFormResourceType;
begin
  Result            := ftForm;
  var rMatch        := TRegEx.Match( ASource, '\bT' + TRegEx.Escape( AFormName ) +
    '\s*=\s*class\s*\(\s*(?:\w+\s*\.\s*)*(\w+)', [ roIgnoreCase ] );
  if not rMatch.Success then
    Exit;
  var sAncestor     := rMatch.Groups[ 1 ].Value;
  if sAncestor.StartsWith( 'TFrame', True ) then
    Result          := ftFrame
  else if sAncestor.StartsWith( 'TDataModule', True ) then
    Result          := ftDataModule;
end;

resourcestring
  RsNoInsertionPoint = 'Could not locate the uses-clause insertion point; no changes were made.';
  RsConditionalClause = 'The %s uses clause depends on a compiler directive ( {$IFDEF} ... ); add the units by hand.';
  RsIncludedClause  = 'The %s uses clause is in an include file ( %s ); add the units by hand.';
  RsIncludedUnit    = '%s is in an include file ( %s ); move it by hand.';
  RsMissingInclude  = 'The include file %s in the %s uses clause was not found, so the units it uses are not known; add the units by hand.';
  RsInactiveUnit    = '%s is already in the %s uses clause, inside a conditional block ( {$IFDEF} ... ); edit it by hand.';
  RsOpenClause      = 'The %s uses clause has no ";"; no changes were made.';
  RsUnitItself      = '%s is the unit being edited, and a unit cannot use itself.';
  RsProjectName     = '%s is the name of the project, and a uses clause cannot name that.';

const
  SECTION_NAMES: array[ Boolean ] of string = ( 'interface', 'implementation' ); // by "is the implementation"

function UnusableUnitReason( const AUnit, AEditedUnit, AProject: string ): string;
begin
  if SameText( AUnit, AEditedUnit ) then
    Result          := Format( RsUnitItself, [ AUnit ] )
  else if ( AProject <> '' ) and SameText( AUnit, AProject ) then
    Result          := Format( RsProjectName, [ AUnit ] )
  else
    Result          := '';
end;

function UseUnitsReport( const AOutcome: TUseUnitOutcome; const ARefusal, AUnusable: string ): string;
begin
  case AOutcome of
    uoNothingToAdd:
      if AUnusable = '' then
        Result      := 'Nothing to add: the chosen units are already used.'
      else
        Result      := 'Nothing to add: the other chosen units are already used.' + AUnusable;
    uoRefused:
      Result        := 'No changes were made: ' + ARefusal + AUnusable;
    uoPlanned:
      if AUnusable = '' then
        Result      := ''
      else
        Result      := 'These units were not added:' + AUnusable;
  else
    raise EArgumentOutOfRangeException.CreateFmt( 'Unknown use unit outcome %d', [ Ord( AOutcome ) ] );
  end;
end;

  /// <summary>The added units as text, wrapped at the right margin.</summary>
  /// <param name="ANames">The units, at least one, each as it is written in the clause.</param>
  /// <param name="AClauseEndColumn">Column of the clause's ";"; 0 when a new clause is made.</param>
  /// <param name="ARequest">The line-break wishes.</param>
  /// <param name="ALineBreak">The line break of the unit.</param>
  /// <returns>The text that goes before the ";", or the whole new clause.</returns>
function AddedText( const ANames: TArray<string>; AClauseEndColumn: Integer; const ARequest: TUseUnitRequest;
  const ALineBreak: string ): UTF8String;
var
  iColumn           : Integer; // of the "," or ";" after the last unit; with nothing on the line, 2 before its first one

  // Whether a unit has no room on the line, or gets one of its own
  function StartsLine( const AName: string ): Boolean;
  begin
    Result          := ARequest.EveryUnitOnSingleLine or ( iColumn + 2 + Length( AName ) >= ARequest.RightMargin );
  end;

  function NextLine: string;
  begin
    iColumn         := 1;
    Result          := ',' + ALineBreak + '  ';
  end;

begin
  var sText         := '';
  iColumn           := 1;
  if AClauseEndColumn > 0 then
  begin
    iColumn         := AClauseEndColumn;
    sText           := ', ';
    if StartsLine( ANames[ 0 ] ) then
      sText         := NextLine;
  end;

  for var I := 0 to High( ANames ) do
  begin
    if I > 0 then
      if StartsLine( ANames[ I ] ) then
        sText       := sText + NextLine
      else
        sText       := sText + ', ';
    sText           := sText + ANames[ I ];
    Inc( iColumn, 2 + Length( ANames[ I ] ) );
  end;

  if AClauseEndColumn = 0 then
    sText           := ALineBreak + ALineBreak + 'uses' + ALineBreak + '  ' + sText + ';';
  Result            := UTF8Encode( sText );
end;

/// <summary>Why nothing may be added to a section's uses clause.</summary>
/// <param name="AParser">The parsed unit.</param>
/// <param name="AImplementation">The section.</param>
/// <returns>The reason; '' when units may be added.</returns>
function InsertProblem( AParser: TDesignerParser; AImplementation: Boolean ): string;
begin
  var oClause       := AParser.InterfaceUses;
  var rSection      := AParser.InterfaceLocation;
  if AImplementation then
  begin
    oClause         := AParser.ImplUses;
    rSection        := AParser.ImplLocation;
  end;
  var sSection      := SECTION_NAMES[ AImplementation ];

  if ( rSection.Index <= 0 ) or not SameText( rSection.Filename, AParser.Filename ) then
    Result          := RsNoInsertionPoint
  else if oClause.MissingInclude <> '' then
    Result          := Format( RsMissingInclude, [ oClause.MissingInclude, sSection ] )
  else if oClause.Conditional then
    Result          := Format( RsConditionalClause, [ sSection ] )
  else if oClause.Location.Index <= 0 then
    Result          := '' // no clause yet: a new one goes after the section keyword
  else if not SameText( oClause.Location.Filename, AParser.Filename ) then
    Result          := Format( RsIncludedClause, [ sSection, ExtractFileName( oClause.Location.Filename ) ] )
  else if oClause.EndLocation.Index <= 0 then
    Result          := Format( RsOpenClause, [ sSection ] )
  else if not SameText( oClause.EndLocation.Filename, AParser.Filename ) then
    Result          := Format( RsIncludedClause, [ sSection, ExtractFileName( oClause.EndLocation.Filename ) ] )
  else
    Result          := '';
end;

/// <summary>The name under which the unit's clauses list a chosen unit.</summary>
/// <param name="AParser">The parsed unit.</param>
/// <param name="AName">The chosen unit's full name.</param>
/// <param name="ARequest">The scope names, and the units of the project.</param>
/// <returns>The name without its scope when a clause lists it so and it means this unit; otherwise AName.</returns>
function ListedName( AParser: TDesignerParser; const AName: string; const ARequest: TUseUnitRequest ): string;

  function IsListed( const AUnitName: string ): Boolean;
  begin
    Result          := ( AParser.InterfaceUses.FindUses( AUnitName ) <> nil ) or ( AParser.ImplUses.FindUses( AUnitName ) <> nil ) or
      AParser.InterfaceUses.IsInactive( AUnitName ) or AParser.ImplUses.IsInactive( AUnitName );
  end;

begin
  Result            := AName;
  if IsListed( AName ) then
    Exit;
  for var sScope in ARequest.ScopeNames do
    if ( sScope <> '' ) and AName.StartsWith( sScope + '.', True ) then
    begin
      var sShort    := AName.Substring( Length( sScope ) + 1 );
      if ( sShort <> '' ) and IsListed( sShort ) and ( IndexText( sShort, ARequest.KnownUnits ) < 0 ) then
        Exit( sShort );
    end;
end;

function PlanUseUnits( AParser: TDesignerParser; const ARequest: TUseUnitRequest; out AEdits: TArray<TUsesEdit>;
  out AMessage: string ): TUseUnitOutcome;
begin
  AEdits            := nil;
  AMessage          := '';

  var oTarget       := AParser.InterfaceUses;
  var oOther        := AParser.ImplUses;
  var rSection      := AParser.InterfaceLocation;
  var iKeyword      := Length( 'interface' );
  if ARequest.ToImplementation then
  begin
    oTarget         := AParser.ImplUses;
    oOther          := AParser.InterfaceUses;
    rSection        := AParser.ImplLocation;
    iKeyword        := Length( 'implementation' );
  end;

  // Into a clause of the implementation, PlanMoves does the whole move: before the units there, which came after it and go on
  // winning the names they share.  Anywhere else the text added here brings the moved units with it.
  var bMoveWhole    := ARequest.ToImplementation and ( oTarget.Location.Index > 0 );

  // What is new to the clause, and what leaves the other one for it
  var aNames        : TArray<string> := nil;
  var aTexts        : TArray<string> := nil; // what is added here, as it is written, with a moved unit's "in" path
  var iMoved        := 0; // how many of them are moved units
  var aMoves        : TArray<TUnitPlacement> := nil;
  for var sChosen in ARequest.UnitNames do
  begin
    var sName       := ListedName( AParser, sChosen, ARequest );
    var bListed     := oTarget.FindUses( sName ) <> nil;
    for var sAdded in aNames do
      if SameText( sAdded, sName ) then
        bListed     := True;
    if bListed then
      Continue;

    var sText       := sName;
    var oMoved      := oOther.FindUses( sName );
    if ( oMoved <> nil ) and ARequest.ToImplementation and not ARequest.AllowMoveFromInterface then
      Continue; // the interface's clause already serves both sections

    for var bImplementation := False to True do
    begin
      var oClause   := AParser.InterfaceUses;
      if bImplementation then
        oClause     := AParser.ImplUses;
      if oClause.IsInactive( sName ) then
      begin
        AMessage    := Format( RsInactiveUnit, [ sName, SECTION_NAMES[ bImplementation ] ] );
        Exit( uoRefused );
      end;
    end;

    if oMoved <> nil then
    begin
      if not SameText( oMoved.Location.Filename, AParser.Filename ) then
      begin
        AMessage    := Format( RsIncludedUnit, [ oMoved.Name, ExtractFileName( oMoved.Location.Filename ) ] );
        Exit( uoRefused );
      end;
      var rMove     := Default( TUnitPlacement );
      rMove.UnitName := oMoved.Name;
      if ARequest.ToImplementation then
        rMove.RecommendedSection := usImplementation
      else
        rMove.CurrentSection := usImplementation;
      aMoves        := aMoves + [ rMove ];
      sText         := oMoved.Name;
      if oMoved.Filename <> '' then
        sText       := oMoved.Name + ' in ' + QuotedStr( oMoved.Filename );
    end;
    aNames          := aNames + [ sName ];
    if oMoved = nil then
      aTexts        := aTexts + [ sText ]
    else if not bMoveWhole then
    begin
      // A moved unit before the new ones here too
      Insert( [ sText ], aTexts, iMoved );
      Inc( iMoved );
    end;
  end;

  if aNames = nil then
    Exit( uoNothingToAdd );

  AMessage          := InsertProblem( AParser, ARequest.ToImplementation );
  if AMessage <> '' then
    Exit( uoRefused );

  var sLineEnd      := UTF8ToString( LineBreakOf( AParser.Text ) );
  var rInsert       := Default( TUsesEdit ); // stays unused when every unit is moved whole
  if ( aTexts <> nil ) and ( oTarget.Location.Index > 0 ) then
  begin
    rInsert.Offset  := oTarget.EndLocation.Index - 1; // before the ";"
    // Units moved whole go before the first one: on the ";"'s own line they push it to the right
    var iPushed     := 0;
    if bMoveWhole and ( oTarget.Count > 0 ) and ( oTarget[ 0 ].Location.Line = oTarget.EndLocation.Line ) then
      for var rMove in aMoves do
      begin
        var oMoved  := oOther.FindUses( rMove.UnitName );
        Inc( iPushed, Length( oMoved.Name ) + 2 );
        if oMoved.Filename <> '' then
          Inc( iPushed, Length( ' in ' + QuotedStr( oMoved.Filename ) ) );
      end;
    rInsert.Text    := AddedText( aTexts, oTarget.EndLocation.Column + iPushed, ARequest, sLineEnd );
  end
  else if aTexts <> nil then
  begin
    rInsert.Offset  := rSection.Index - 1 + iKeyword;
    rInsert.Text    := AddedText( aTexts, 0, ARequest, sLineEnd );
  end;
  var aChanges      : TArray<TUsesChange> := nil;
  for var sName in aNames do
  begin
    var rChange     := Default( TUsesChange );
    rChange.UnitName := sName;
    rChange.Action  := uaAdd;
    if ARequest.ToImplementation then
      rChange.Section := usImplementation;
    for var rMove in aMoves do
      if SameText( rMove.UnitName, sName ) then
        rChange.Action := uaMove;
    aChanges        := aChanges + [ rChange ];
  end;

  // With the units already added, moving them is only their removal from the other clause; added after a whole move, the new
  // ones are behind everything it changes
  var sAdded        := AParser.Text;
  if not bMoveWhole then
    sAdded          := TUsesClauseRefactorer.ApplyEdits( AParser.Text, [ rInsert ] );
  var aRemovals     : TArray<TUsesEdit> := nil;
  var oRefactorer   := TUsesClauseRefactorer.Create( nil );
  try
    oRefactorer.RightMargin := ARequest.RightMargin;
    oRefactorer.EveryUnitOnSingleLine := ARequest.EveryUnitOnSingleLine;
    if not oRefactorer.PlanMoves( sAdded, aMoves, aRemovals, AMessage ) then
      Exit( uoRefused );
  finally
    oRefactorer.Free;
  end;

  // Back to positions in the original text: the removals are in the other section, all before or all after the insertion
  if aTexts = nil then
    AEdits          := aRemovals
  else if ARequest.ToImplementation then
    AEdits          := aRemovals + [ rInsert ]
  else
  begin
    for var I := 0 to High( aRemovals ) do
      Dec( aRemovals[ I ].Offset, Length( rInsert.Text ) );
    AEdits          := [ rInsert ] + aRemovals;
  end;

  // The parser reads the unit for one set of symbols: the edits must be right for every other too
  AMessage          := UsesChangeProblem( AParser.Text, TUsesClauseRefactorer.ApplyEdits( AParser.Text, AEdits ), aChanges );
  if AMessage <> '' then
  begin
    AEdits          := nil;
    Exit( uoRefused );
  end;
  Result            := uoPlanned;
end;

function MatchesWildcard( const AName, APattern: string ): Boolean;
begin
  var iName         := 1;
  var iPattern      := 1;
  var iStar         := 0; // the last "*" passed, and the first character it does not cover yet
  var iAfterStar    := 0;
  while iName <= Length( AName ) do
    if ( iPattern <= Length( APattern ) ) and ( APattern[ iPattern ] = '*' ) then
    begin
      iStar         := iPattern;
      iAfterStar    := iName;
      Inc( iPattern );
    end
    else if ( iPattern <= Length( APattern ) ) and ( ( APattern[ iPattern ] = '?' ) or ( APattern[ iPattern ] = AName[ iName ] ) ) then
    begin
      Inc( iName );
      Inc( iPattern );
    end
    else if iStar > 0 then
    begin
      // The last "*" takes one character more
      Inc( iAfterStar );
      iName         := iAfterStar;
      iPattern      := iStar + 1;
    end
    else
      Exit( False );

  while ( iPattern <= Length( APattern ) ) and ( APattern[ iPattern ] = '*' ) do
    Inc( iPattern );
  Result            := iPattern > Length( APattern );
end;

function MatchesFilterPart( const AName, AFilterPart: string ): Boolean;
begin
  if not ( AFilterPart.Contains( '*' ) or AFilterPart.Contains( '?' ) ) then
    Exit( ( AName + '.' ).Contains( AFilterPart ) );

  var sPattern      := AFilterPart;
  if not CharInSet( sPattern[ 1 ], [ '*', '?' ] ) then
    sPattern        := '*' + sPattern;
  var cLast         := sPattern[ Length( sPattern ) ];
  if cLast = '.' then
    SetLength( sPattern, Length( sPattern ) - 1 )
  else if not CharInSet( cLast, [ '*', '?' ] ) then
    sPattern        := sPattern + '*';
  // "utils.*" finds SysUtils too: the "." may stand for the end of the name
  Result            := MatchesWildcard( AName, sPattern ) or
    ( sPattern.EndsWith( '.*' ) and MatchesWildcard( AName + '.', sPattern ) );
end;

end.
