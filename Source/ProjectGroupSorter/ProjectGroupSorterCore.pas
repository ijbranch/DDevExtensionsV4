{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit ProjectGroupSorterCore;

/// <summary>
/// Pure, RTL-only sorting logic for the "Sort Projects in Group" feature.
/// Separated from <c>ProjectGroupSorter</c> (which is IDE/ToolsAPI-coupled) so
/// the transformation is unit-testable by a standalone test executable.
/// </summary>
/// <remarks>
/// A <c>.groupproj</c> lists every project three times: once in the
/// <c>&lt;ItemGroup&gt;</c> (the membership), once as a trio of per-project
/// <c>&lt;Target&gt;</c> elements, and once in each of the <c>Build</c>,
/// <c>Clean</c> and <c>Make</c> <c>CallTarget</c> lists. The Project Manager
/// tree order follows the <c>&lt;Target&gt;</c>/<c>CallTarget</c> sections, so
/// <see cref="SortGroupProjectText"/> reorders <b>all three</b> consistently — a
/// previous attempt that sorted only the <c>&lt;ItemGroup&gt;</c> had no
/// visible effect.
///
/// Every element is MOVED, never regenerated: the per-project <c>&lt;Target&gt;</c>
/// blocks keep their own text (the IDE's <c>DependsOnTargets</c> build
/// dependencies, its sanitised target names such as <c>Demo_dxe2</c>, and the
/// file's own indentation), and only the order of the names inside the three
/// <c>CallTarget</c> lists is rewritten. The result is checked to be a
/// permutation of the input lines before it is returned.
/// </remarks>

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when a <c>.groupproj</c> cannot be sorted without risking its content.</summary>
  EGroupProjSortError = class( Exception );

/// <summary>
/// Returns <paramref name="AText"/> (the verbatim contents of a
/// <c>.groupproj</c>) with its member projects sorted alphabetically by
/// project name across the <c>ItemGroup</c>, the per-project <c>Target</c>
/// blocks and the <c>Build</c>/<c>Clean</c>/<c>Make</c> <c>CallTarget</c>
/// lists.
/// </summary>
/// <remarks>
/// Everything other than the order of whole blocks and of the names in the
/// <c>CallTarget</c> lists is preserved verbatim, including <c>DependsOnTargets</c>,
/// target names, indentation and any custom targets. The input's line break
/// (CRLF or LF) and the presence or absence of a final line break are kept.
/// </remarks>
/// <param name="AText">The complete text of the <c>.groupproj</c>.</param>
/// <returns>The sorted text; identical to <paramref name="AText"/> when it is already sorted.</returns>
/// <exception cref="EGroupProjSortError">
/// The file is malformed (an unterminated <c>&lt;Target&gt;</c> or <c>&lt;Projects&gt;</c>
/// element), or the result would not be a pure reordering of the input.
/// </exception>
function SortGroupProjectText( const AText: string ): string;

/// <summary>
/// Returns the project name (no path, no extension) for an <c>Include</c>
/// value such as <c>"ShopAdmin\ShopAdmin.dproj"</c> → <c>"ShopAdmin"</c>.
/// </summary>
/// <param name="AInclude">The <c>Include</c> attribute value of a <c>&lt;Projects&gt;</c> element.</param>
/// <returns>The file name without directory or extension.</returns>
function LeafName( const AInclude: string ): string;

/// <summary>
/// True when project files are already in the order <see cref="SortGroupProjectText"/> puts them: by
/// <see cref="LeafName"/>, case ignored.  Lets the command say so before asking to save, close and reopen the group.
/// </summary>
/// <param name="AFileNames">The group's project files, in the group's order ( paths or bare names ).</param>
/// <returns>True when no two neighbours are out of order ( so also for none or one ).</returns>
function ProjectsInSortedOrder( const AFileNames: array of string ): Boolean;

implementation

uses
  System.StrUtils, System.Classes, System.IOUtils,
  System.Generics.Collections, System.Generics.Defaults;

const
  /// <summary>How a member project's element starts.</summary>
  cProjectStart     = '<Projects Include="';
  /// <summary>How a target element starts.</summary>
  cTargetStart      = '<Target Name="';
  /// <summary>How an import, which ends the target region, starts.</summary>
  cImportStart      = '<Import ';

type
  /// <summary>One member project parsed from the <c>ItemGroup</c>.</summary>
  TProjEntry = record
    /// <summary>Project name without path or extension (e.g. "ShopAdmin"); the sort key.</summary>
    Name: string;
    /// <summary>The verbatim <c>Include</c> value (e.g. "ShopAdmin\ShopAdmin.dproj").</summary>
    Include: string;
    /// <summary>Position in the original file; the tie-breaker that keeps the sort stable.</summary>
    Index: Integer;
    /// <summary>The full text of the <c>&lt;Projects&gt;...&lt;/Projects&gt;</c> block (preserves dependencies), and of
    /// the comments and blank lines between it and the project before it.</summary>
    Lines: TArray<string>;
    /// <summary>The base name of this project's own targets as the file spells it (e.g. "Demo_dxe2"), or empty.</summary>
    TargetName: string;
  end;

  /// <summary>One <c>&lt;Target&gt;</c> element of the target region, with any blank or comment lines that precede it.</summary>
  TTargetBlock = record
    /// <summary>The verbatim lines, leading non-target lines included.</summary>
    Lines: TArray<string>;
    /// <summary>The <c>Name</c> attribute.</summary>
    Name: string;
    /// <summary>The <c>Projects</c> attribute of the block's <c>&lt;MSBuild&gt;</c> element, or empty.</summary>
    ProjectInclude: string;
    /// <summary>Index into the entry list of the project that owns the block, or -1.</summary>
    Owner: Integer;
  end;

/// <summary>The one sort key, for both the sort and the already-sorted check: the leaf name, lower case.</summary>
/// <param name="AInclude">A project file name or <c>Include</c> value.</param>
/// <returns>The key, compared with <c>CompareStr</c>.</returns>
function ProjectSortKey( const AInclude: string ): string;
begin
  Result            := LowerCase( LeafName( AInclude ) );
end;

function ProjectsInSortedOrder( const AFileNames: array of string ): Boolean;
begin
  for var I := Low( AFileNames ) + 1 to High( AFileNames ) do
    if CompareStr( ProjectSortKey( AFileNames[ I - 1 ] ), ProjectSortKey( AFileNames[ I ] ) ) > 0 then
      Exit( False );
  Result            := True;
end;

function LeafName( const AInclude: string ): string;
begin
  // Strip directory and the .dproj extension: "ShopAdmin\ShopAdmin.dproj" -> "ShopAdmin"
  Result            := TPath.GetFileNameWithoutExtension( StringReplace( AInclude, '\', PathDelim, [ rfReplaceAll ] ) );
end;

/// <summary>Returns the value of attribute AName in ALine, or empty when it is absent.</summary>
/// <param name="ALine">One line of XML text.</param>
/// <param name="AName">The attribute name, without the equals sign.</param>
/// <returns>The text between the quotes, or empty.</returns>
function AttributeValue( const ALine, AName: string ): string;
begin
  Result            := '';
  var Start         := Pos( AName + '="', ALine );
  if ( Start = 0 ) then
    Exit;
  Inc( Start, Length( AName ) + 2 );
  var Stop          := PosEx( '"', ALine, Start );
  if ( Stop > 0 ) then
    Result          := Copy( ALine, Start, Stop - Start );
end;

/// <summary>Strips a <c>:Clean</c> / <c>:Make</c> style suffix from a target name.</summary>
/// <param name="ATarget">A target name such as "Demo_dxe2:Clean".</param>
/// <returns>The part before the first colon.</returns>
function BaseTargetName( const ATarget: string ): string;
begin
  var Colon         := Pos( ':', ATarget );
  if ( Colon > 0 ) then
    Result          := Copy( ATarget, 1, Colon - 1 )
  else
    Result          := ATarget;
end;

/// <summary>True when the two lists hold the same lines, ignoring order, apart from CallTarget lines.</summary>
/// <param name="AInput">The lines of the original file.</param>
/// <param name="AOutput">The lines of the sorted file.</param>
/// <returns>True when AOutput is a reordering of AInput.</returns>
function IsPermutation( AInput, AOutput: TStrings ): Boolean;

  procedure Collect( ASource: TStrings; ATarget: TStringList; var ACallTargets: Integer );
  begin
    for var I := 0 to ASource.Count - 1 do
      if ( Pos( '<CallTarget ', ASource[ I ] ) > 0 ) then
        Inc( ACallTargets )
      else
        ATarget.Add( ASource[ I ] );
  end;

begin
  var InSorted      := TStringList.Create;
  var OutSorted     := TStringList.Create;
  try
    var InCalls     := 0;
    var OutCalls    := 0;
    Collect( AInput, InSorted, InCalls );
    Collect( AOutput, OutSorted, OutCalls );
    InSorted.CaseSensitive := True;
    OutSorted.CaseSensitive := True;
    InSorted.Sort;
    OutSorted.Sort;
    Result          := ( InCalls = OutCalls ) and ( InSorted.Count = OutSorted.Count );
    if Result then
      for var I := 0 to InSorted.Count - 1 do
        if ( InSorted[ I ] <> OutSorted[ I ] ) then
          Exit( False );
  finally
    OutSorted.Free;
    InSorted.Free;
  end;
end;

/// <summary>
/// Reorders the names in a <c>&lt;CallTarget Targets="..."/&gt;</c> line to follow the
/// sorted project order, leaving the rest of the line untouched.
/// </summary>
/// <param name="ALine">The line holding the <c>CallTarget</c> element.</param>
/// <param name="AEntries">The member projects, already in sorted order.</param>
/// <returns>
/// The line with its names reordered. Names that belong to no member project keep
/// their relative order after the project names.
/// </returns>
function ReorderCallTargets( const ALine: string; AEntries: TList<TProjEntry> ): string;
type
  TToken = record
    Text: string;
    Rank: Integer;
    Index: Integer;
  end;
begin
  Result            := ALine;
  var Value         := AttributeValue( ALine, 'Targets' );
  if ( Value = '' ) then
    Exit;

  var Parts         := Value.Split( [ ';' ] );
  var Tokens        := TList<TToken>.Create;
  try
    for var P := Low( Parts ) to High( Parts ) do
    begin
      var Token     := Default( TToken );
      Token.Text    := Parts[ P ];
      Token.Index   := P;
      Token.Rank    := MaxInt;
      for var E := 0 to AEntries.Count - 1 do
        if ( AEntries[ E ].TargetName <> '' ) and SameText( AEntries[ E ].TargetName, BaseTargetName( Parts[ P ] ) ) then
        begin
          Token.Rank := E;
          Break;
        end;
      Tokens.Add( Token );
    end;

    Tokens.Sort( TComparer<TToken>.Construct(
        function( const L, R: TToken ): Integer
        begin
          if ( L.Rank < R.Rank ) then
            Result  := -1
          else if ( L.Rank > R.Rank ) then
            Result  := 1
          else
            Result  := L.Index - R.Index;
        end ) );

    var NewValue    := '';
    for var T := 0 to Tokens.Count - 1 do
    begin
      if ( T > 0 ) then
        NewValue    := NewValue + ';';
      NewValue      := NewValue + Tokens[ T ].Text;
    end;

    var Start       := Pos( 'Targets="', ALine ) + Length( 'Targets="' );
    Result          := Copy( ALine, 1, Start - 1 ) + NewValue + Copy( ALine, Start + Length( Value ), MaxInt );
  finally
    Tokens.Free;
  end;
end;

type
  /// <summary>One sort of a group's text: the lines, how far they have been read, and what was found in them.</summary>
  TGroupTextSorter = class
  private
    /// <summary>The input.</summary>
    FInput: TStringList;
    /// <summary>The next input line to read.</summary>
    FNext: Integer;
    /// <summary>The lines of the result so far.</summary>
    FOutput: TStringList;
    /// <summary>The member projects.</summary>
    FEntries: TList<TProjEntry>;
    /// <summary>The target region.</summary>
    FBlocks: TList<TTargetBlock>;
    /// <summary>The lines between the last project and the first target.</summary>
    FMiddle: TList<string>;
    /// <summary>The lines after the last target that belong to none.</summary>
    FAfterTargets: TList<string>;
    /// <summary>Tells whether the next line to read starts with a text, spaces before it ignored.</summary>
    /// <param name="AText">The text; case is ignored.</param>
    /// <returns>False at the end of the file too.</returns>
    function NextStartsWith( const AText: string ): Boolean;
    /// <summary>Copies the lines before the first project.</summary>
    procedure CopyHeader;
    /// <summary>Finds the next project after comments and blank lines.</summary>
    /// <returns>Its line; -1 when something else comes first.</returns>
    function NextProjectLine: Integer;
    /// <summary>Reads the projects into FEntries.</summary>
    /// <exception cref="EGroupProjSortError">A <c>&lt;Projects&gt;</c> element is not closed.</exception>
    procedure ReadProjects;
    /// <summary>Reads the lines up to the first target or the closing import into FMiddle.</summary>
    procedure ReadMiddle;
    /// <summary>Reads the target region into FBlocks and FAfterTargets.</summary>
    /// <exception cref="EGroupProjSortError">A <c>&lt;Target&gt;</c> element is not closed.</exception>
    procedure ReadTargets;
    /// <summary>Reads one target element.</summary>
    /// <param name="ALeading">The lines that travel with it, written before it.</param>
    /// <returns>The block, without an owner.</returns>
    /// <exception cref="EGroupProjSortError">The element is not closed.</exception>
    function ReadTarget( ALeading: TList<string> ): TTargetBlock;
    /// <summary>Gives each per-project target to its project, by the project path it builds.</summary>
    procedure AssignTargets;
    /// <summary>Sorts FEntries by name.</summary>
    procedure SortEntries;
    /// <summary>Writes the target region: the project-owned blocks moved, every other one where it stood.</summary>
    procedure WriteTargets;
  public
    /// <summary>Prepares to sort a text.</summary>
    /// <param name="AText">The complete text of the <c>.groupproj</c>.</param>
    constructor Create( const AText: string );
    /// <summary>Frees the lists.</summary>
    destructor Destroy; override;
    /// <summary>Sorts the text.</summary>
    /// <returns>The sorted text, ending in a line break.</returns>
    /// <exception cref="EGroupProjSortError">The file is malformed, or the result would not hold exactly its lines.
    /// </exception>
    function Sorted: string;
    /// <summary>The line break the result uses.</summary>
    /// <returns>The input's.</returns>
    function LineBreak: string;
  end;

{ TGroupTextSorter }

constructor TGroupTextSorter.Create( const AText: string );
begin
  inherited Create;
  FInput            := TStringList.Create;
  FOutput           := TStringList.Create;
  FEntries          := TList<TProjEntry>.Create;
  FBlocks           := TList<TTargetBlock>.Create;
  FMiddle           := TList<string>.Create;
  FAfterTargets     := TList<string>.Create;

  FInput.Text       := AText;
  // Keep the file's own line break: the IDE writes CRLF, hand-edited files may not.
  if ( Pos( #13#10, AText ) > 0 ) or ( Pos( #10, AText ) = 0 ) then
    FOutput.LineBreak := #13#10
  else
    FOutput.LineBreak := #10;
end;

destructor TGroupTextSorter.Destroy;
begin
  FAfterTargets.Free;
  FMiddle.Free;
  FBlocks.Free;
  FEntries.Free;
  FOutput.Free;
  FInput.Free;
  inherited Destroy;
end;

function TGroupTextSorter.LineBreak: string;
begin
  Result            := FOutput.LineBreak;
end;

function TGroupTextSorter.NextStartsWith( const AText: string ): Boolean;
begin
  Result            := ( FNext < FInput.Count ) and StartsText( AText, TrimLeft( FInput[ FNext ] ) );
end;

procedure TGroupTextSorter.CopyHeader;
begin
  while ( FNext < FInput.Count ) and not NextStartsWith( cProjectStart ) do
  begin
    FOutput.Add( FInput[ FNext ] );
    Inc( FNext );
  end;
end;

function TGroupTextSorter.NextProjectLine: Integer;
begin
  Result            := FNext;
  while Result < FInput.Count do
  begin
    var Line        := Trim( FInput[ Result ] );
    if StartsText( cProjectStart, Line ) then
      Exit;
    if Line.StartsWith( '<!--' ) then
    begin
      while ( Result < FInput.Count ) and ( Pos( '-->', FInput[ Result ] ) = 0 ) do
        Inc( Result );
      // Something after the comment on its last line is no project line, and is not looked into
      if ( Result = FInput.Count ) or not TrimRight( FInput[ Result ] ).EndsWith( '-->' ) then
        Exit( -1 );
    end
    else if Line <> '' then
      Exit( -1 );
    Inc( Result );
  end;
  Result            := -1;
end;

procedure TGroupTextSorter.ReadProjects;
begin
  var Lines         := TList<string>.Create;
  try
    repeat
      // Comments and blank lines travel with the project that follows them; those after the last one stay where they are
      var Start     := NextProjectLine;
      if Start < 0 then
        Break;
      Lines.Clear;
      while FNext < Start do
      begin
        Lines.Add( FInput[ FNext ] );
        Inc( FNext );
      end;

      var Closed    := EndsText( '/>', TrimRight( FInput[ Start ] ) ); // <Projects Include="x"/>: one line, no dependencies
      Lines.Add( FInput[ Start ] );
      Inc( FNext );
      while ( FNext < FInput.Count ) and not Closed do
      begin
        Lines.Add( FInput[ FNext ] );
        Closed      := SameText( Trim( FInput[ FNext ] ), '</Projects>' );
        Inc( FNext );
      end;
      if not Closed then
        raise EGroupProjSortError.Create( 'A <Projects> element is not closed.' );

      var Entry     := Default( TProjEntry );
      Entry.Include := AttributeValue( FInput[ Start ], 'Include' );
      Entry.Name    := LeafName( Entry.Include );
      Entry.Index   := FEntries.Count;
      Entry.Lines   := Lines.ToArray;
      FEntries.Add( Entry );
    until False;
  finally
    Lines.Free;
  end;
end;

procedure TGroupTextSorter.ReadMiddle;
begin
  while ( FNext < FInput.Count ) and not NextStartsWith( cTargetStart ) and not NextStartsWith( cImportStart ) do
  begin
    FMiddle.Add( FInput[ FNext ] );
    Inc( FNext );
  end;
end;

function TGroupTextSorter.ReadTarget( ALeading: TList<string> ): TTargetBlock;
begin
  Result            := Default( TTargetBlock );
  Result.Name       := AttributeValue( FInput[ FNext ], 'Name' );
  Result.Owner      := -1;
  var Lines         := TList<string>.Create;
  try
    Lines.AddRange( ALeading );
    var Closed      := EndsText( '/>', TrimRight( FInput[ FNext ] ) );
    Lines.Add( FInput[ FNext ] );
    Inc( FNext );
    while ( FNext < FInput.Count ) and not Closed do
    begin
      Lines.Add( FInput[ FNext ] );
      if ( Result.ProjectInclude = '' ) and ( Pos( '<MSBuild ', FInput[ FNext ] ) > 0 ) then
        Result.ProjectInclude := AttributeValue( FInput[ FNext ], 'Projects' );
      Closed        := SameText( Trim( FInput[ FNext ] ), '</Target>' );
      Inc( FNext );
    end;
    if not Closed then
      raise EGroupProjSortError.CreateFmt( 'The <Target Name="%s"> element is not closed.', [ Result.Name ] );
    Result.Lines    := Lines.ToArray;
  finally
    Lines.Free;
  end;
end;

procedure TGroupTextSorter.ReadTargets;
begin
  while ( FNext < FInput.Count ) and not NextStartsWith( cImportStart ) do
    if NextStartsWith( cTargetStart ) then
    begin
      // Blank lines and comments travel with the target that follows them.
      FBlocks.Add( ReadTarget( FAfterTargets ) );
      FAfterTargets.Clear;
    end
    else
    begin
      FAfterTargets.Add( FInput[ FNext ] );
      Inc( FNext );
    end;
end;

procedure TGroupTextSorter.AssignTargets;
begin
  for var B := 0 to FBlocks.Count - 1 do
  begin
    var Block       := FBlocks[ B ];
    if ( Block.ProjectInclude = '' ) then
      Continue;
    for var E := 0 to FEntries.Count - 1 do
      if SameText( FEntries[ E ].Include, Block.ProjectInclude ) then
      begin
        Block.Owner := E;
        FBlocks[ B ] := Block;
        var Entry   := FEntries[ E ];
        if ( Entry.TargetName = '' ) then
        begin
          Entry.TargetName := BaseTargetName( Block.Name );
          FEntries[ E ] := Entry;
        end;
        Break;
      end;
  end;
end;

procedure TGroupTextSorter.SortEntries;
begin
  // By name: case-insensitive, ordinal, stable.
  FEntries.Sort( TComparer<TProjEntry>.Construct(
      function( const L, R: TProjEntry ): Integer
      begin
        Result      := CompareStr( ProjectSortKey( L.Include ), ProjectSortKey( R.Include ) );
        if ( Result = 0 ) then
          Result    := L.Index - R.Index;
      end ) );
end;

procedure TGroupTextSorter.WriteTargets;
begin
  // The project-owned blocks go as a group, in the sorted order, to the position of the first one; every other block
  // stays where it stood, with only the CallTarget name lists reordered.
  var ProjectBlocksWritten := False;
  for var Block in FBlocks do
    if ( Block.Owner < 0 ) then
    begin
      for var Line in Block.Lines do
        if ( Pos( '<CallTarget ', Line ) > 0 ) then
          FOutput.Add( ReorderCallTargets( Line, FEntries ) )
        else
          FOutput.Add( Line );
    end
    else if not ProjectBlocksWritten then
    begin
      ProjectBlocksWritten := True;
      for var Entry in FEntries do
        for var Owned in FBlocks do
          if ( Owned.Owner = Entry.Index ) then
            FOutput.AddStrings( Owned.Lines );
    end;
  FOutput.AddStrings( FAfterTargets.ToArray );
end;

function TGroupTextSorter.Sorted: string;
begin
  CopyHeader;
  ReadProjects;
  ReadMiddle;
  ReadTargets;
  AssignTargets;
  SortEntries;

  for var Entry in FEntries do
    FOutput.AddStrings( Entry.Lines );
  FOutput.AddStrings( FMiddle.ToArray );
  WriteTargets;
  // The remainder (<Import .../>, </Project>, ...).
  while ( FNext < FInput.Count ) do
  begin
    FOutput.Add( FInput[ FNext ] );
    Inc( FNext );
  end;

  // A sort moves lines; it never adds, drops or edits one (CallTarget lists apart).
  if not IsPermutation( FInput, FOutput ) then
    raise EGroupProjSortError.Create(
      'The sorted project group would not contain exactly the original lines; nothing was changed.' );
  Result            := FOutput.Text;
end;

function SortGroupProjectText( const AText: string ): string;
begin
  var Sorter        := TGroupTextSorter.Create( AText );
  try
    Result          := Sorter.Sorted;
    if ( AText <> '' ) and not CharInSet( AText[ Length( AText ) ], [ #10, #13 ] ) then
      SetLength( Result, Length( Result ) - Length( Sorter.LineBreak ) );
  finally
    Sorter.Free;
  end;
end;

end.

