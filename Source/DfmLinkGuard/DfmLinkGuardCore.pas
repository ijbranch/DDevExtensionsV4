{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The decision behind the DFM Link Guard: given a form's <c>.dfm</c> text before and after an IDE
/// save, which links to a component of another module ( <c>DataSource = dmMain.dsCustomers</c> ) the
/// save dropped, and why.  Delphi 13 drops a link without a word when the other module no longer has
/// the component ( renamed or removed outside the designer ); older IDEs also when the other module
/// was not loaded.  Pure RTL plus the DFM parser and
/// <c>gllDfmCompare</c>, so the DUnitX suite tests it directly; <c>DfmLinkGuard</c> is the IDE side.
/// </summary>
/// <remarks>
/// Measured before it was built ( with <c>Tools\DfmNoiseMeasure</c> ): in 3,179
/// saved versions of forms, 26 such links were removed, 7 because their target was deleted ( a
/// deliberate edit ) and 19 lost and later restored by hand, one form's 11 bindings after a year.
/// </remarks>
unit DfmLinkGuardCore;

interface

uses
  System.SysUtils;

type
  /// <summary>One link to another module's component that a save removed.</summary>
  TDfmLostLink = record
    /// <summary>Dotted path of the component that held the link, the root's name first ( <c>Form1.Grid1</c> ).</summary>
    Path: string;
    /// <summary>The property that held it ( <c>DataSource</c> ).</summary>
    PropName: string;
    /// <summary>The removed value, trimmed ( <c>dmMain.dsCustomers</c> ).</summary>
    Value: string;
    /// <summary>The linked module's root component name ( <c>dmMain</c> ).</summary>
    ModuleName: string;
    /// <summary>The linked component's name in that module ( <c>dsCustomers</c> ).</summary>
    ComponentName: string;
    /// <summary>The key of the component that held the link, for <c>TDfmComponentIndex.Find</c>; empty for the root.</summary>
    HolderKey: string;
    /// <summary>Whether that component was written as <c>inherited</c>: a text without it does not say that it is gone.</summary>
    IsHolderInherited: Boolean;
  end;

  /// <summary>Decides whether a removed link is to be reported ( for a tool: whether its target still exists ).</summary>
  /// <param name="ModuleName">The linked module's root component name.</param>
  /// <param name="ComponentName">The component's name in that module.</param>
  /// <returns>True to report the link; False to leave it out.</returns>
  TDfmLinkTargetExists = reference to function( const ModuleName, ComponentName: string ): Boolean;

  /// <summary>What a module's <c>.dfm</c> says about a component another form links to.</summary>
  TDfmLinkTarget = (
    /// <summary>The <c>.dfm</c> declares it.</summary>
    ltPresent,
    /// <summary>The <c>.dfm</c> is complete in itself and does not declare it.</summary>
    ltGone,
    /// <summary>Not declared, but it may come from an ancestor form or a frame, which this file does not show.</summary>
    ltUnknown
  );

  /// <summary>Why a save removed a link.</summary>
  TDfmLinkLoss = (
    /// <summary>The user removed it, or nothing says otherwise: not reported.</summary>
    llDeliberate,
    /// <summary>The component exists but its module was not open.</summary>
    llModuleNotLoaded,
    /// <summary>The module no longer has the component: renamed or deleted.</summary>
    llTargetGone
  );

  /// <summary>One module that has the linked module's name, and what it says about the component.</summary>
  TDfmLinkCandidate = record
    /// <summary>Whether the module is open in the IDE.</summary>
    ModuleIsOpen: Boolean;
    /// <summary>What its <c>.dfm</c> says about the component.</summary>
    Target: TDfmLinkTarget;
    /// <summary>Fills a candidate.</summary>
    /// <param name="AModuleIsOpen">Whether the module is open in the IDE.</param>
    /// <param name="ATarget">What its <c>.dfm</c> says about the component.</param>
    /// <returns>The candidate.</returns>
    class function Make( AModuleIsOpen: Boolean; ATarget: TDfmLinkTarget ): TDfmLinkCandidate; static;
  end;

/// <summary>
/// Finds the links to another module's components that a save removed, or wrote as <c>nil</c> ( a form whose
/// ancestor sets the property ).  A link counts only when its component is in both texts, under the same parent
/// or another ( a deleted component takes its links with it ), or is an <c>inherited</c> one that the new text leaves out
/// because nothing in it is changed any more; when its value no longer
/// appears anywhere in the new text ( a link moved to another property or component is not lost ),
/// and when <paramref name="TargetExists"/> says it is to be reported.
/// </summary>
/// <param name="OldText">The <c>.dfm</c> text before the save.</param>
/// <param name="NewText">The <c>.dfm</c> text after the save.</param>
/// <param name="TargetExists">Asked once per candidate; nil reports every candidate.</param>
/// <returns>The lost links in file order; empty when none.</returns>
function FindLostModuleLinks( const OldText, NewText: string; const TargetExists: TDfmLinkTargetExists ): TArray<TDfmLostLink>;

/// <summary>
/// A <c>.dfm</c> file's text with its names as they are written, for every function here: a form saved as UTF-8 and one
/// saved as ANSI then give the same component the same name.
/// </summary>
/// <param name="Bytes">The file's bytes ( a text DFM ).</param>
/// <returns>The text.</returns>
function LinkTextOf( const Bytes: TBytes ): string;

/// <summary>Returns the name of a <c>.dfm</c> text's root component ( the form or data module ).</summary>
/// <param name="DfmText">The <c>.dfm</c> text.</param>
/// <returns>The root's name; empty when it has none.</returns>
function DfmRootName( const DfmText: string ): string;

/// <summary>What a module's <c>.dfm</c> text says about a component linked to by name.</summary>
/// <param name="DfmText">The linked module's <c>.dfm</c> text.</param>
/// <param name="ComponentName">The component's name in that module; dotted for one inside a frame.</param>
/// <returns>Whether it is there, gone, or cannot be told from this file alone.</returns>
function LinkTargetOf( const DfmText, ComponentName: string ): TDfmLinkTarget;

/// <summary>
/// Why a save removed a link, from every module that has the linked module's name ( two projects of a group can each
/// have a <c>dmMain</c> ).  An open one that has the component, or cannot tell, makes it the user's own edit; a closed
/// one that has it was not loaded; the component is gone only when every one of them lacks it.
/// </summary>
/// <param name="Candidates">The modules found; empty when none was.</param>
/// <returns>The reason; <c>llDeliberate</c> is not reported.</returns>
function LinkLossOf( const Candidates: TArray<TDfmLinkCandidate> ): TDfmLinkLoss;

/// <summary>The warning written to the Messages pane for one lost link.</summary>
/// <param name="Link">The lost link.</param>
/// <param name="Loss">Why it was lost.</param>
/// <returns>One line naming the component, the property, the removed value and what to do.</returns>
/// <exception cref="EArgumentException">A deliberate removal has no warning.</exception>
function FormatLostLinkMessage( const Link: TDfmLostLink; Loss: TDfmLinkLoss ): string;

implementation

uses
  System.Generics.Collections, System.Generics.Defaults, TextDecoding, gllDelphiDFMParser, gllDfmCompare;

/// <summary>Counts how often each trimmed raw value occurs in a component and its descendants.</summary>
/// <param name="Component">The component to walk.</param>
/// <param name="Counts">Value -> occurrences, case-insensitive; added to.</param>
procedure CountValues( Component: TDfmComponent; Counts: TDictionary<string, Integer> );
begin
  for var oProp in Component.Properties do
  begin
    var sValue      := Trim( oProp.RawValue );
    var iCount      : Integer;
    if not Counts.TryGetValue( sValue, iCount ) then iCount := 0;
    Counts.AddOrSetValue( sValue, iCount + 1 );
    // A collection's item values too, so a link moved from one item to another reads as moved, not lost.
    for var rInner in InnerAssignments( oProp.RawValue ) do
    begin
      if not Counts.TryGetValue( rInner.Value, iCount ) then iCount := 0;
      Counts.AddOrSetValue( rInner.Value, iCount + 1 );
    end;
  end;
  for var oChild in Component.Children do
    CountValues( oChild, Counts );
end;

/// <summary>Counts the values of a whole <c>.dfm</c> text.</summary>
/// <param name="DfmText">The text.</param>
/// <returns>Value -> occurrences, case-insensitive; the caller frees it.</returns>
function CountTextValues( const DfmText: string ): TDictionary<string, Integer>;
begin
  Result            := TDictionary<string, Integer>.Create( TIStringComparer.Ordinal );
  try
    var oDoc        := TDelphiDfmParser.Parse( DfmText );
    try
      CountValues( oDoc.Root, Result );
    finally
      oDoc.Free;
    end;
  except
    Result.Free;
    raise;
  end;
end;

/// <summary>Whether a component or one of its descendants has this name.</summary>
/// <param name="Component">The component whose children are searched.</param>
/// <param name="ComponentName">The name, compared case-insensitively.</param>
/// <returns>True when a descendant has that name.</returns>
function HasDescendant( Component: TDfmComponent; const ComponentName: string ): Boolean;
begin
  for var oChild in Component.Children do
    if SameText( oChild.Name, ComponentName ) or HasDescendant( oChild, ComponentName ) then Exit( True );
  Result            := False;
end;

/// <summary>A lost link from the change that lost it and its <c>Module.Component</c> value.</summary>
/// <param name="Change">The change of the property that held it, for the component.</param>
/// <param name="PropName">The property that held it; <c>Collection.Property</c> for a link inside a collection item.</param>
/// <param name="Value">The <c>Module.Component</c> value.</param>
/// <returns>The link.</returns>
function LostLink( const Change: TDfmChange; const PropName, Value: string ): TDfmLostLink;
begin
  var iDot          := Pos( '.', Value );
  Result.Path       := Change.Path;
  Result.HolderKey  := Change.HolderKey;
  Result.IsHolderInherited := Change.IsHolderInherited;
  Result.PropName   := PropName;
  Result.Value      := Value;
  Result.ModuleName := Copy( Value, 1, iDot - 1 );
  Result.ComponentName := Copy( Value, iDot + 1, MaxInt );
end;

/// <summary>How many <c>item</c> lines a multi-line value holds ( nested collections' items included ).</summary>
/// <param name="Value">The raw value.</param>
/// <returns>The count.</returns>
function ItemCount( const Value: string ): Integer;
begin
  Result            := 0;
  for var sLine in Value.Split( [ #13#10, #10, #13 ] ) do
    if SameText( Trim( sLine ), 'item' ) then Inc( Result );
end;

/// <summary>
/// The <c>Name = Module.Component</c> lines of a multi-line value that the new value holds fewer times: the links a
/// collection lost, which the compare sees only as one change of the whole value.
/// </summary>
/// <param name="OldValue">The value before the save.</param>
/// <param name="NewValue">The value after it; empty when the property was removed.</param>
/// <returns>Each lost line as property name and value.</returns>
function LostInnerLinks( const OldValue, NewValue: string ): TArray<TPair<string, string>>;
begin
  Result            := nil;
  var dNew          := TDictionary<string, Integer>.Create( TIStringComparer.Ordinal );
  try
    for var rPair in InnerAssignments( NewValue ) do
    begin
      var sKey      := rPair.Key + '=' + rPair.Value;
      var iCount    : Integer;
      if not dNew.TryGetValue( sKey, iCount ) then iCount := 0;
      dNew.AddOrSetValue( sKey, iCount + 1 );
    end;
    for var rPair in InnerAssignments( OldValue ) do
    begin
      if not IsOtherModuleReference( rPair.Value ) then Continue;
      var sKey      := rPair.Key + '=' + rPair.Value;
      var iCount    : Integer;
      if dNew.TryGetValue( sKey, iCount ) and ( iCount > 0 ) then
      begin
        dNew[ sKey ] := iCount - 1;
        Continue;
      end;
      Result        := Result + [ rPair ];
    end;
  finally
    dNew.Free;
  end;
end;

function FindLostModuleLinks( const OldText, NewText: string; const TargetExists: TDfmLinkTargetExists ): TArray<TDfmLostLink>;
begin
  Result            := nil;
  var aChanges      := CompareDfmText( OldText, NewText );

  // Candidates: a Module.Component property removed from a component still present, or nil there now ( a component
  // removed whole is one ncComponent change, so its links never get here, unless it is an inherited one ), and each
  // Name = Module.Component line a collection or other multi-line value lost while keeping its items.
  var aCandidates   : TArray<TDfmLostLink> := nil;
  for var rChange in aChanges do
    if rChange.Category = ncModuleLinkLost then
      aCandidates   := aCandidates + [ LostLink( rChange, rChange.PropName, Trim( rChange.OldValue ) ) ]
    // Only with as many items as before: the IDE drops the link line and keeps its item, while a deleted item ( or a
    // collection removed whole ) is the user's own edit.
    else if ( rChange.Kind = dckPropertyChanged ) and ( ItemCount( rChange.OldValue ) = ItemCount( rChange.NewValue ) ) then
      for var rInner in LostInnerLinks( rChange.OldValue, rChange.NewValue ) do
        aCandidates := aCandidates + [ LostLink( rChange, rChange.PropName + '.' + rInner.Key, rInner.Value ) ];
  if aCandidates = nil then
    Exit;

  // Value -> how many more removals of it may still be losses: its count in the old text less its count in the
  // new.  A value that appears as often as before was moved ( renamed property, another component ), not lost;
  // one that appears less often lost that many holders, even while another component still holds it.
  var dBudget       := CountTextValues( OldText );
  try
    var dNew        := CountTextValues( NewText );
    try
      for var rPair in dNew do
      begin
        var iOld    : Integer;
        if dBudget.TryGetValue( rPair.Key, iOld ) then dBudget[ rPair.Key ] := iOld - rPair.Value;
      end;
    finally
      dNew.Free;
    end;

    for var rLink in aCandidates do
    begin
      var iBudget   : Integer;
      if not dBudget.TryGetValue( rLink.Value, iBudget ) or ( iBudget <= 0 ) then Continue; // moved, not lost
      dBudget[ rLink.Value ] := iBudget - 1;
      if Assigned( TargetExists ) and not TargetExists( rLink.ModuleName, rLink.ComponentName ) then Continue;
      Result        := Result + [ rLink ];
    end;
  finally
    dBudget.Free;
  end;
end;

function LinkTextOf( const Bytes: TBytes ): string;
begin
  Result            := DecodeSourceText( Bytes );
end;

function DfmRootName( const DfmText: string ): string;
begin
  var oDoc          := TDelphiDfmParser.Parse( DfmText );
  try
    if oDoc.Root <> nil then
      Result        := oDoc.Root.Name
    else
      Result        := '';
  finally
    oDoc.Free;
  end;
end;

function LinkTargetOf( const DfmText, ComponentName: string ): TDfmLinkTarget;
begin
  var oDoc          := TDelphiDfmParser.Parse( DfmText );
  try
    if oDoc.Root = nil then Exit( ltUnknown );
    if HasDescendant( oDoc.Root, ComponentName ) then Exit( ltPresent );
    // An inherited module lists only the ancestor's components it changed, and a dotted name is inside a frame.
    if ( oDoc.Root.ObjectKind = dokInherited ) or ComponentName.Contains( '.' ) then Exit( ltUnknown );
    Result          := ltGone;
  finally
    oDoc.Free;
  end;
end;

class function TDfmLinkCandidate.Make( AModuleIsOpen: Boolean; ATarget: TDfmLinkTarget ): TDfmLinkCandidate;
begin
  Result.ModuleIsOpen := AModuleIsOpen;
  Result.Target     := ATarget;
end;

function LinkLossOf( const Candidates: TArray<TDfmLinkCandidate> ): TDfmLinkLoss;
begin
  if Candidates = nil then Exit( llDeliberate );

  for var rCandidate in Candidates do
    if rCandidate.ModuleIsOpen and ( rCandidate.Target <> ltGone ) then Exit( llDeliberate );
  // From here every open module lacks the component, so one that has it is closed.
  for var rCandidate in Candidates do
    if rCandidate.Target = ltPresent then Exit( llModuleNotLoaded );
  for var rCandidate in Candidates do
    if rCandidate.Target = ltUnknown then Exit( llDeliberate );
  Result            := llTargetGone;
end;

function FormatLostLinkMessage( const Link: TDfmLostLink; Loss: TDfmLinkLoss ): string;
begin
  case Loss of
    llModuleNotLoaded:
      Result        := Format( 'This save removed %s.%s = %s, but %s still exists in %s.  ' +
        'The IDE drops such a link when %s is not loaded: open it ( or Undo in the designer ), put the link back and save again.',
        [ Link.Path, Link.PropName, Link.Value, Link.ComponentName, Link.ModuleName, Link.ModuleName ] );
    llTargetGone:
      Result        := Format( 'This save removed %s.%s = %s, because %s has no %s any more.  ' +
        'If it was renamed, set %s to the new name and save again.',
        [ Link.Path, Link.PropName, Link.Value, Link.ModuleName, Link.ComponentName, Link.PropName ] );
  else
    raise EArgumentException.Create( 'FormatLostLinkMessage: a deliberate removal has no warning' );
  end;
end;

end.
