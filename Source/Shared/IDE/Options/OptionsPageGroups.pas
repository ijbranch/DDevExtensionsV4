{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit OptionsPageGroups;

/// <summary>Which group of the Options dialog each DDevExtensions page sits in, free of the IDE so the test suite
/// can link it.</summary>
/// <remarks>The IDE builds its options tree from the dots in a page's caption, so a page registered as
/// <c>DDevExtensions.Code Analysis.Dead Code Detector</c> sits in a Code Analysis node under DDevExtensions.  One
/// table here decides every page's group ( the grouping is there to shorten the flat list ), and a
/// page it does not name is refused, so a new page cannot slip back into the flat list unnoticed.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>The node every DDevExtensions page sits under, in the IDE's Third Party area.</summary>
  cOptionsCaption   = 'DDevExtensions';

/// <summary>The group a page sits in.</summary>
/// <param name="APage">The page's own caption, as its feature creates it ( <c>Dead Code Detector</c> ).</param>
/// <returns>The group's caption ( <c>Code Analysis</c> ).</returns>
/// <exception cref="System.SysUtils.EArgumentException">The table names no such page: add it to a group.</exception>
function OptionsPageGroup( const APage: string ): string;

/// <summary>The full caption the IDE files a page under: <c>DDevExtensions.&lt;group&gt;.&lt;page&gt;</c>.</summary>
/// <param name="APage">The page's own caption.</param>
/// <returns>The caption to register, and to open the page by.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The table names no such page.</exception>
function OptionsPagePath( const APage: string ): string;

/// <summary>The added page a stored name refers to, whatever its case.</summary>
/// <param name="AName">The name, as stored.</param>
/// <param name="APages">The pages now added to the IDE, by their own captions.</param>
/// <returns>The page's caption as <paramref name="APages"/> spells it, or an empty string when the name refers to none
/// of them.</returns>
function OptionsPageNamed( const AName: string; const APages: TArray<string> ): string;

/// <summary>The page Tools > DDevExtensions > Options opens at: the page last opened when it is still added,
/// otherwise the first page by name, group then page ( the IDE lists nodes in the order they were added, which is
/// not a choice that lasts ).
/// </summary>
/// <param name="ARemembered">The page last opened, as stored; empty when none.</param>
/// <param name="APages">The pages now added to the IDE, by their own captions.</param>
/// <returns>The caption of the page to open, as <paramref name="APages"/> spells it.</returns>
/// <exception cref="System.SysUtils.EArgumentException"><paramref name="APages"/> is empty, or names a page the
/// table does not.</exception>
function OptionsPageToOpen( const ARemembered: string; const APages: TArray<string> ): string;

/// <summary>Every page the table names, in table order ( group by group ).</summary>
/// <returns>The pages' own captions.</returns>
function OptionsPages: TArray<string>;

implementation

type
  /// <summary>One row of the table: a page and its group.</summary>
  TPageGroup = record
    /// <summary>The page's own caption.</summary>
    Page: string;
    /// <summary>The group's caption.</summary>
    Group: string;
  end;

const
  /// <summary>Code-checking tools and their reports.</summary>
  cCodeAnalysis     = 'Code Analysis';
  /// <summary>Features that work in the code editor.</summary>
  cEditor           = 'Editor';
  /// <summary>The form designer and the .dfm files behind it.</summary>
  cForms            = 'Forms';
  /// <summary>Compiling, building and projects.</summary>
  cBuild            = 'Build';
  /// <summary>Files on disk.</summary>
  cFiles            = 'Files';
  /// <summary>The IDE as a whole: its settings, keys, hints and windows.</summary>
  cIde              = 'IDE';

  /// <summary>Every page and its group.  A new page is added here, or registering it fails.</summary>
  cPageGroups: array[ 0..32 ] of TPageGroup = (
    ( Page: 'Code Quality Analyser'; Group: cCodeAnalysis ),
    ( Page: 'Code Style Checker'; Group: cCodeAnalysis ),
    ( Page: 'Dead Code Detector'; Group: cCodeAnalysis ),
    ( Page: 'Decirculariser'; Group: cCodeAnalysis ),
    ( Page: 'Dependency Viewer'; Group: cCodeAnalysis ),
    ( Page: 'Empty Event Handler'; Group: cCodeAnalysis ),
    ( Page: 'TODO/FIXME Aggregator'; Group: cCodeAnalysis ),
    ( Page: 'Unreachable Code'; Group: cCodeAnalysis ),
    ( Page: 'Unused Unit Detector'; Group: cCodeAnalysis ),
    ( Page: 'Uses Clause Manager'; Group: cCodeAnalysis ),

    ( Page: 'Bookmark Guide'; Group: cEditor ),
    ( Page: 'Find Unit/Use Unit'; Group: cEditor ),
    ( Page: 'Method Separators'; Group: cEditor ),
    ( Page: 'Structure View'; Group: cEditor ),

    ( Page: 'Component Selector'; Group: cForms ),
    ( Page: 'DFM Link Guard'; Group: cForms ),
    ( Page: 'DFM/PAS Consistency'; Group: cForms ),
    ( Page: 'Form Designer'; Group: cForms ),
    ( Page: 'Form Mouse Scroll'; Group: cForms ),
    ( Page: 'Visual Forms'; Group: cForms ),

    ( Page: 'Compilation'; Group: cBuild ),
    ( Page: 'Compile Backup'; Group: cBuild ),
    ( Page: 'Parallel Build All'; Group: cBuild ),
    ( Page: 'Projects'; Group: cBuild ),

    ( Page: 'External Mod Monitor'; Group: cFiles ),
    ( Page: 'File Actions'; Group: cFiles ),
    ( Page: 'File Cleaner'; Group: cFiles ),

    ( Page: 'Action Hints'; Group: cIde ),
    ( Page: 'Console'; Group: cIde ),
    ( Page: 'Export Options'; Group: cIde ),
    ( Page: 'Extended IDE Settings'; Group: cIde ),
    ( Page: 'Key Bindings'; Group: cIde ),
    ( Page: 'Smart Desktop'; Group: cIde ) );

function OptionsPageGroup( const APage: string ): string;
begin

  for var rRow in cPageGroups do
    if SameText( rRow.Page, APage ) then
      Exit( rRow.Group );
  raise EArgumentException.CreateFmt( 'The DDevExtensions options page "%s" belongs to no group: add it to '
    + 'OptionsPageGroups.cPageGroups', [ APage ] );

end;

function OptionsPagePath( const APage: string ): string;
begin

  Result            := cOptionsCaption + '.' + OptionsPageGroup( APage ) + '.' + APage;

end;

function OptionsPageNamed( const AName: string; const APages: TArray<string> ): string;
begin

  for var sPage in APages do
    if SameText( sPage, AName ) then
      Exit( sPage );
  Result            := '';

end;

function OptionsPageToOpen( const ARemembered: string; const APages: TArray<string> ): string;
begin

  if ( Length( APages ) = 0 ) then
    raise EArgumentException.Create( 'No DDevExtensions options page to open' );
  Result            := OptionsPageNamed( ARemembered, APages );
  if ( Result <> '' ) then
    Exit;
  // The first by full path ( group, then page ): a fixed choice, where the IDE's own listing follows the order the
  // features added their pages
  Result            := APages[ 0 ];
  for var sPage in APages do
    if ( CompareText( OptionsPagePath( sPage ), OptionsPagePath( Result ) ) < 0 ) then
      Result        := sPage;

end;

function OptionsPages: TArray<string>;
begin

  SetLength( Result, Length( cPageGroups ) );
  for var iIndex := 0 to High( cPageGroups ) do
    Result[ iIndex ] := cPageGroups[ iIndex ].Page;

end;

end.
