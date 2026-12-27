{******************************************************************************}
{*                                                                            *}
{* Delphi Designer Parser                                                     *}
{*                                                                            *}
{* (C) 2005 Andreas Hausladen                                                 *}
{*                                                                            *}
{******************************************************************************}

unit DelphiDesignerParser;

/// <summary>
/// Reads a module's heading and its uses, requires and contains clauses, as the File Selector needs them: which units are
/// used, where each clause starts and ends, and what makes a clause unsafe to edit ( conditional branches, include files ).
/// Built on top of TDelphiPreprocessor / TDelphiLexer.
/// </summary>

interface

uses
  System.SysUtils, System.Classes, System.Contnrs, DelphiPreproc, DelphiLexer, DelphiExpr;

type
  /// <summary>Discriminator for the kind of compilation unit (unit/program/library/package).</summary>
  TModuleType = (
    mtUnit, mtProgram, mtLibrary, mtPackage
    );

  /// <summary>Source location of a token (line, column, filename and absolute index).</summary>
  TLocation = record
    /// <summary>The source line and column of the token the location was taken from.</summary>
    Line, Column: Integer;
    /// <summary>The file the token came from (the parsed file or one of its include files); '' for no location.</summary>
    Filename: string;
    /// <summary>The 1-based byte index of the token's first character in the text it was read from; 0 for no location.</summary>
    Index: Integer;
  end;

  /// <summary>One unit named in a uses, requires or contains clause.</summary>
  TUsesItem = class( TObject )
  private
    /// <summary>Backing field for <see cref="Name"/>.</summary>
    FName: string;
    /// <summary>Backing field for <see cref="Filename"/>.</summary>
    FFilename: string;
    /// <summary>Backing field for <see cref="Location"/>.</summary>
    FLocation: TLocation;
  public
    /// <summary>Creates the item.</summary>
    /// <param name="AName">The unit name as written, dotted parts included.</param>
    /// <param name="AFilename">The path of its "in" part; '' without one.</param>
    /// <param name="ALocation">Where the name starts.</param>
    constructor Create( const AName, AFilename: string; const ALocation: TLocation );

    /// <summary>The unit name as written, dotted parts included.</summary>
    property Name: string read FName;
    /// <summary>The path of the "in" part; '' without one.</summary>
    property Filename: string read FFilename;
    /// <summary>Where the name starts.</summary>
    property Location: TLocation read FLocation;
  end;

  /// <summary>A uses, requires or contains clause: the units the compiler sees, and what makes it unsafe to edit.</summary>
  TUsesList = class( TObject )
  private
    /// <summary>The TUsesItem objects, in source order ( owned ).</summary>
    FItems: TObjectList;
    /// <summary>The units named in excluded conditional branches.</summary>
    FInactive: TStringList;
    /// <summary>Backing field for <see cref="Location"/>.</summary>
    FLocation: TLocation;
    /// <summary>Backing field for <see cref="EndLocation"/>.</summary>
    FEndLocation: TLocation;
    /// <summary>Backing field for <see cref="Conditional"/>.</summary>
    FConditional: Boolean;
    /// <summary>Backing field for <see cref="MissingInclude"/>.</summary>
    FMissingInclude: string;
    /// <summary>The conditional branch holding the section keyword before the clause.</summary>
    FSectionBranch: Integer;
    /// <summary>Getter for <see cref="Count"/>.</summary>
    /// <returns>The number of items.</returns>
    function GetCount: Integer;
    /// <summary>Getter for <see cref="Items"/>.</summary>
    /// <param name="Index">0-based position.</param>
    /// <returns>The item.</returns>
    function GetItem( Index: Integer ): TUsesItem;
  protected
    /// <summary>Empties the list and forgets what was found about the clause.</summary>
    procedure Clear;
  public
    /// <summary>Creates an empty list.</summary>
    constructor Create;
    /// <summary>Frees the list and its items.</summary>
    destructor Destroy; override;

    /// <summary>Finds a unit the compiler sees in this clause.</summary>
    /// <param name="AName">The unit name; case is ignored.</param>
    /// <returns>The item, or nil.</returns>
    function FindUses( const AName: string ): TUsesItem;
    /// <summary>True when a unit is named in a branch the current conditions exclude: the clause uses it under other ones.</summary>
    /// <param name="AName">The unit name; case is ignored.</param>
    /// <returns>True when an excluded branch names it.</returns>
    function IsInactive( const AName: string ): Boolean;

    /// <summary>The number of units the compiler sees.</summary>
    property Count: Integer read GetCount;
    /// <summary>The units the compiler sees, in source order.</summary>
    property Items[ Index: Integer ]: TUsesItem read GetItem; default;

    /// <summary>Where the clause's keyword is; Index 0 when the section has no clause.</summary>
    property Location: TLocation read FLocation;
    /// <summary>Where the clause's ";" is; Index 0 when there is no clause or no ";".</summary>
    property EndLocation: TLocation read FEndLocation;
    /// <summary>True when the clause, or one end of it, exists only under some conditions, judged from its section keyword:
    /// text put before its ";", or a new clause, would be wrong under the others.</summary>
    property Conditional: Boolean read FConditional;
    /// <summary>An include file named between the section keyword and the clause's end that was not found, so what it adds
    /// to the clause is not known; '' when there is none.</summary>
    property MissingInclude: string read FMissingInclude;
  end;

  /// <summary>Reads a source file for the parser.</summary>
  /// <param name="AFileName">The file's full path.</param>
  /// <param name="ASource">Receives its text, UTF-8 without a BOM.</param>
  /// <returns>False when there is no such file.</returns>
  TReadSourceFunc = reference to function( const AFileName: string; out ASource: UTF8String ): Boolean;

  /// <summary>Reads the clauses of one module's text.</summary>
  TDesignerParser = class( TObject )
  private
    /// <summary>The preprocessor, while a parse runs.</summary>
    p: TDelphiPreprocessor;
    /// <summary>Backing field for <see cref="ModuleName"/>.</summary>
    FModuleName: string;
    /// <summary>Backing field for <see cref="Filename"/>.</summary>
    FFilename: string;
    /// <summary>Backing field for <see cref="Text"/>.</summary>
    FText: UTF8String;
    /// <summary>When True, Next hands out the current token once more.</summary>
    FRepeatLastToken: Boolean;
    /// <summary>Backing field for <see cref="ImplUses"/>.</summary>
    FImplUses: TUsesList;
    /// <summary>Backing field for <see cref="InterfaceUses"/>.</summary>
    FInterfaceUses: TUsesList;
    /// <summary>Backing field for <see cref="ImplLocation"/>.</summary>
    FImplLocation: TLocation;
    /// <summary>Backing field for <see cref="InterfaceLocation"/>.</summary>
    FInterfaceLocation: TLocation;
    /// <summary>The include files the module names.</summary>
    FIncludeFiles: TStringList;
    /// <summary>Backing field for <see cref="Contains"/>.</summary>
    FContains: TUsesList;
    /// <summary>Backing field for <see cref="Requires"/>.</summary>
    FRequires: TUsesList;
    /// <summary>Backing field for <see cref="ModuleType"/>.</summary>
    FModuleType: TModuleType;
    /// <summary>Backing field for <see cref="IncludeDirs"/>.</summary>
    FIncludeDirs: TStrings;
    /// <summary>Backing field for <see cref="Defines"/>.</summary>
    FDefines: TStrings;
    /// <summary>Backing field for <see cref="Platform"/>.</summary>
    FPlatform: string;
    /// <summary>Backing field for <see cref="OnReadInclude"/>.</summary>
    FOnReadInclude: TReadSourceFunc;
    /// <summary>Backing field for <see cref="ParseError"/>.</summary>
    FParseError: Boolean;
    /// <summary>The uses clause being read, from its section keyword to its ";" or the first other token; nil outside.</summary>
    FOpenList: TUsesList;
    /// <summary>True while tokens of excluded branches belong to the open clause: after "uses", up to a ";" among them.</summary>
    FSkippedInClause: Boolean;
    /// <summary>True when the last token was a name of an excluded branch.</summary>
    FSkippedName: Boolean;
    /// <summary>True when the last token was a "." after such a name, so the next one goes on with it.</summary>
    FSkippedDot: Boolean;

    /// <summary>Handles an include directive: loads the file, and records one that is missing or cannot be read.</summary>
    /// <param name="Sender">The preprocessor.</param>
    /// <param name="Name">The file name as written.</param>
    procedure IncludeFile( Sender: TObject; const Name: string );
    /// <summary>Looks for an include file as the compiler does and hands its text to the preprocessor.</summary>
    /// <param name="Preprocessor">The preprocessor that met the directive.</param>
    /// <param name="LName">The file name, unquoted.</param>
    /// <returns>False when the file was not found.</returns>
    function IncludeFoundFile( Preprocessor: TDelphiPreprocessor; const LName: string ): Boolean;
    /// <summary>Takes a token of an excluded branch: the units it names and the clause ends it holds.</summary>
    /// <param name="Sender">The preprocessor.</param>
    /// <param name="Token">The token.</param>
    procedure SkippedToken( Sender: TObject; Token: TToken );
    /// <summary>Answers Declared(): a unit in use is declared; anything else is not known here.</summary>
    /// <param name="Sender">The preprocessor.</param>
    /// <param name="Name">The name asked for.</param>
    /// <param name="Value">Set to jgTrue for a unit in use, else left as it was.</param>
    procedure GetDeclared( Sender: TObject; const Name: string; var Value: TJudgement );
    /// <summary>Answers the constants an $IF may name: CompilerVersion and RTLVersion.</summary>
    /// <param name="Sender">The preprocessor.</param>
    /// <param name="Name">The constant's name.</param>
    /// <param name="Kind">Set to tkFloat for a known constant, else left as it was.</param>
    /// <param name="Value">Set to the constant's value as literal text.</param>
    procedure GetConstValue( Sender: TObject; const Name: string; var Kind: TTokenKind; var Value: string );

    /// <summary>Forgets the results of an earlier parse.</summary>
    procedure Clear;

    /// <summary>The current token.</summary>
    /// <returns>The token, or nil before the first one.</returns>
    function Look: TToken;
    /// <summary>Moves to the next token.</summary>
    /// <returns>False at the end of the text; Look then stays on the last token.</returns>
    function Next: Boolean;
    /// <summary>Moves to the next token and gives up the parse at the end of the text.</summary>
    /// <exception cref="EAbort">Raised at the end of the text.</exception>
    procedure NextA;
    /// <summary>Starts watching for a section's uses clause; Look is on the section keyword.</summary>
    /// <param name="List">The section's list.</param>
    procedure OpenSection( List: TUsesList );
    /// <summary>Reads the clause that starts at Look.</summary>
    /// <param name="List">Receives the units and the clause's position.</param>
    procedure ParseUses( List: TUsesList );
    /// <summary>Reads a dotted name from Look.</summary>
    /// <returns>The name; '' when Look is no name.</returns>
    function ParseQualifiedName: string;
    /// <summary>Reads the module heading and, for a unit, the interface's uses clause or, for a package, its clauses.</summary>
    procedure ParseHead;
    /// <summary>Getter for <see cref="IncludeFileCount"/>.</summary>
    /// <returns>The number of include files.</returns>
    function GetIncludeFileCount: Integer;
  public
    /// <summary>Creates a parser; call ParseUsesOnly to read the text.</summary>
    /// <param name="AFilename">The module's file name; its folder is searched first for include files.</param>
    /// <param name="AText">The module's text, UTF-8 without a BOM.</param>
    constructor Create( const AFilename: string; const AText: UTF8String );
    /// <summary>Frees the parser and its lists.</summary>
    destructor Destroy; override;

    /// <summary>Folders searched for include files after the module's own.</summary>
    property IncludeDirs: TStrings read FIncludeDirs;
    /// <summary>The project's conditional defines, added to the compiler's own.</summary>
    property Defines: TStrings read FDefines;
    /// <summary>The target platform, for the compiler's own defines ( WIN64, ... ); the IDE's own bitness by default.</summary>
    property Platform: string read FPlatform write FPlatform;
    /// <summary>Reads the include files, asked for each folder in search order; the disk is read when it is not set.  Inside the
    /// IDE it is <c>IdeUnitSource.ReadUnitSource</c>, which prefers the editor buffer, so an include changed and not saved
    /// counts as the user sees it.</summary>
    property OnReadInclude: TReadSourceFunc read FOnReadInclude write FOnReadInclude;

    /// <summary>
    /// Reads the module heading and the uses clauses of both sections ( or a package's requires and contains ).  Text that
    /// cannot be read completely sets <see cref="ParseError"/> instead of raising.
    /// </summary>
    procedure ParseUsesOnly;

    /// <summary>True when a directive error or an unreadable include file left the parse incomplete.</summary>
    property ParseError: Boolean read FParseError;

    /// <summary>The kind of module.</summary>
    property ModuleType: TModuleType read FModuleType;
    /// <summary>The module's name from its heading; '' without one.</summary>
    property ModuleName: string read FModuleName;

    /// <summary>The number of include files the module names in active branches.</summary>
    property IncludeFileCount: Integer read GetIncludeFileCount;

    /// <summary>The interface section's uses clause.</summary>
    property InterfaceUses: TUsesList read FInterfaceUses;
    /// <summary>The implementation section's uses clause.</summary>
    property ImplUses: TUsesList read FImplUses;
    /// <summary>A package's requires clause.</summary>
    property Requires: TUsesList read FRequires;
    /// <summary>A package's contains clause.</summary>
    property Contains: TUsesList read FContains;

    /// <summary>Where the <c>interface</c> keyword is; Index 0 without one.</summary>
    property InterfaceLocation: TLocation read FInterfaceLocation;
    /// <summary>Where the <c>implementation</c> keyword is; Index 0 without one.</summary>
    property ImplLocation: TLocation read FImplLocation;

    /// <summary>The module's file name.</summary>
    property Filename: string read FFilename;
    /// <summary>The module's text.</summary>
    property Text: UTF8String read FText;
  end;

const
  /// <summary>The location of nothing.</summary>
  EmptyLocation     : TLocation = ( Line: 0; Column: 0; Filename: ''; Index: 0 );

implementation

const
  SectionEndTokens  = [ tkIdentStrictReserved..tkLast ];

  /// <summary>The location of a token.</summary>
  /// <param name="Token">The token.</param>
  /// <returns>Its location.</returns>
function TokenToLocation( Token: TToken ): TLocation;
begin
  Result.Line       := Token.Line;
  Result.Column     := Token.Column;
  Result.Filename   := Token.Filename;
  Result.Index      := Token.Index;
end;

{ TUsesItem }

constructor TUsesItem.Create( const AName, AFilename: string; const ALocation: TLocation );
begin
  inherited Create;
  FName             := AName;
  FFilename         := AFilename;
  FLocation         := ALocation;
end;

{ TUsesList }

constructor TUsesList.Create;
begin
  inherited Create;
  FItems            := TObjectList.Create;
  FInactive         := TStringList.Create;
  FInactive.CaseSensitive := False;
end;

destructor TUsesList.Destroy;
begin
  FInactive.Free;
  FItems.Free;
  inherited Destroy;
end;

procedure TUsesList.Clear;
begin
  FItems.Clear;
  FInactive.Clear;
  FLocation         := EmptyLocation;
  FEndLocation      := EmptyLocation;
  FConditional      := False;
  FMissingInclude   := '';
  FSectionBranch    := 0;
end;

function TUsesList.IsInactive( const AName: string ): Boolean;
begin
  Result            := FInactive.IndexOf( AName ) >= 0;
end;

function TUsesList.FindUses( const AName: string ): TUsesItem;
var
  i                 : Integer;
begin
  for i := 0 to Count - 1 do
  begin
    Result          := Items[ i ];
    if SameText( Result.Name, AName ) then
      Exit;
  end;
  Result            := nil;
end;

function TUsesList.GetCount: Integer;
begin
  Result            := FItems.Count;
end;

function TUsesList.GetItem( Index: Integer ): TUsesItem;
begin
  Result            := TUsesItem( FItems[ Index ] );
end;

{ TDesignerParser }

constructor TDesignerParser.Create( const AFilename: string; const AText: UTF8String );
begin
  inherited Create;
  FFilename         := AFilename;
  FText             := AText;
  FPlatform         := {$IFDEF WIN64} 'Win64'{$ELSE} 'Win32'{$ENDIF};
  FInterfaceUses    := TUsesList.Create;
  FImplUses         := TUsesList.Create;
  FIncludeFiles     := TStringList.Create;
  FRequires         := TUsesList.Create;
  FContains         := TUsesList.Create;
  FIncludeDirs      := TStringList.Create;
  FDefines          := TStringList.Create;
end;

destructor TDesignerParser.Destroy;
begin
  FDefines.Free;
  FIncludeDirs.Free;
  FInterfaceUses.Free;
  FImplUses.Free;
  FIncludeFiles.Free;
  FRequires.Free;
  FContains.Free;
  inherited Destroy;
end;

procedure TDesignerParser.Clear;
begin
  FInterfaceUses.Clear;
  FImplUses.Clear;
  FIncludeFiles.Clear;
  FModuleName       := '';
  FModuleType       := mtUnit;
  FImplLocation     := EmptyLocation;
  FInterfaceLocation := EmptyLocation;
  FRepeatLastToken  := False;
  FParseError       := False;
  FOpenList         := nil;
  FRequires.Clear;
  FContains.Clear;
end;

function TDesignerParser.GetIncludeFileCount: Integer;
begin
  Result            := FIncludeFiles.Count;
end;

function TDesignerParser.Look: TToken;
begin
  Result            := p.CurrentToken;
end;

function TDesignerParser.Next: Boolean;
begin
  if p = nil then
    Exit( False ); // the preprocessor was dropped after an error: nothing more to read
  if FRepeatLastToken then
  begin
    Result          := p.CurrentToken <> nil;
    FRepeatLastToken := False;
  end
  else
  begin
    Result          := p.GetToken <> nil;
    // A token the compiler sees stands after the excluded ones
    FSkippedName    := False;
    FSkippedDot     := False;
  end;
end;

procedure TDesignerParser.NextA;
begin
  if not Next then
    Abort;
end;

procedure TDesignerParser.IncludeFile( Sender: TObject; const Name: string );
var
  LName             : string;
begin
  LName             := AnsiDequotedStr( Name, '''' );
  FIncludeFiles.Add( LName );
  // An include that exists but cannot be read (locked, no access) leaves the parse incomplete: it is
  // reported through ParseError, never raised into the caller.
  try
    if not IncludeFoundFile( Sender as TDelphiPreprocessor, LName ) and ( FOpenList <> nil ) then
      FOpenList.FMissingInclude := LName;
  except
    on E: EStreamError do
      FParseError   := True;
    on E: EOSError do
      FParseError   := True;
    // From OnReadInclude: ReadUnitSource opens the file with TFile
    on E: EInOutError do
      FParseError   := True;
    on E: EEncodingError do
      FParseError   := True;
  end;
end;

function TDesignerParser.IncludeFoundFile( Preprocessor: TDelphiPreprocessor; const LName: string ): Boolean;

  /// <summary>Hands a file's text to the preprocessor when it exists.</summary>
  /// <param name="AFileName">The candidate.</param>
  /// <returns>False when it does not exist.</returns>
  function Load( const AFileName: string ): Boolean;
  begin
    if Assigned( FOnReadInclude ) then
    begin
      var sSource   : UTF8String;
      var sPath     := ExpandFileName( AFileName );
      Result        := FOnReadInclude( sPath, sSource );
      if Result then
        Preprocessor.AddInclude( sPath, sSource );
      Exit;
    end;
    Result          := FileExists( AFileName );
    if Result then
      Preprocessor.AddInclude( ExpandFileName( AFileName ), LoadTextFileToUtf8String( AFileName ) );
  end;

begin
  if LName = '' then
    Exit( False );
  var sDir          := ExtractFileDir( Preprocessor.CurrentFileName );
  if ( ExtractFileDrive( LName ) <> '' ) or LName.StartsWith( '\' ) then
  begin
    // An absolute name is loaded as it is; a root-relative \x takes the unit's drive ( the current drive for a unit
    // never saved, which has no folder yet ).
    if LName.StartsWith( '\' ) and not LName.StartsWith( '\\' ) and ( sDir <> '' ) then
      Exit( Load( ExtractFileDrive( sDir ) + LName ) );
    Exit( Load( LName ) );
  end;

  if ( sDir <> '' ) and Load( sDir + '\' + LName ) then
    Exit( True );
  for var sIncludeDir in FIncludeDirs do
    if Load( ExcludeTrailingPathDelimiter( sIncludeDir ) + '\' + LName ) then
      Exit( True );
  Result            := False;
end;

procedure TDesignerParser.SkippedToken( Sender: TObject; Token: TToken );
begin
  if FOpenList = nil then
    Exit;

  if Token.Kind = tkI_uses then
  begin
    // This section's clause starts in an excluded branch too
    FOpenList.FConditional := True;
    FSkippedInClause := True;
  end
  else if FSkippedInClause then
    if Token.Kind = tkSemicolon then
    begin
      FOpenList.FConditional := True;
      FSkippedInClause := False;
    end
    else if Token.IsFreeUsableIdent then
      if FSkippedDot then
        FOpenList.FInactive[ FOpenList.FInactive.Count - 1 ] := FOpenList.FInactive[ FOpenList.FInactive.Count - 1 ] + '.' + Token.Value
      else
        FOpenList.FInactive.Add( Token.Value );
  FSkippedDot       := FSkippedName and ( Token.Kind = tkDot );
  FSkippedName      := FSkippedInClause and Token.IsFreeUsableIdent;
end;

procedure TDesignerParser.OpenSection( List: TUsesList );
begin
  FOpenList         := List;
  List.FSectionBranch := p.Branch;
  FSkippedInClause  := False;
  FSkippedName      := False;
  FSkippedDot       := False;
end;

procedure TDesignerParser.ParseHead;
begin
  p                 := TDelphiPreprocessor.Create( FFilename, FText );
  try
    // The compiler's own symbols for the target platform ( shared with the Unreachable Code scanner ), then the project's
    for var sSymbol in PredefinedSymbols( FPlatform ) do
      p.Define( sSymbol );
    for var sDefine in FDefines do
      if Trim( sDefine ) <> '' then
        p.Define( Trim( sDefine ) );

    p.OnIncludeFile := IncludeFile;
    p.OnSkippedToken := SkippedToken;
    p.OnGetDeclared := GetDeclared;
    p.OnGetConstValue := GetConstValue;

    // Without a module name the whole file will be ignored.
    // Find "program", "unit", "library", "package"
    while Next do
    begin
      // Every other token, here and below, stands before the module's heading and is read over
      case Look.Kind of
        tkI_Unit: FModuleType := mtUnit;
        tkI_Program: FModuleType := mtProgram;
        tkI_Library: FModuleType := mtLibrary;
        tkI_Package: FModuleType := mtPackage;
      end;

      case Look.Kind of
        tkI_Unit,
          tkI_Program,
          tkI_Library,
          tkI_Package:
          begin
            NextA;
            FModuleName := ParseQualifiedName;
            // A hint directive may stand before the ";": "unit Foo deprecated 'use Bar';"
            while Look.Kind not in [ tkSemicolon, tkI_interface, tkI_uses, tkI_implementation ] do
              NextA;
            if Look.Kind = tkSemicolon then
              NextA;
            Break;
          end;
      end;
    end;
    if ( Look <> nil ) and ( Look.Kind = tkI_interface ) then
    begin
      FInterfaceLocation := TokenToLocation( Look );
      OpenSection( FInterfaceUses );
      NextA;
    end;

    if ( Look <> nil ) and ( Look.Kind = tkI_uses ) then
    begin
      ParseUses( FInterfaceUses );
      if Look.Kind = tkSemicolon then
        Next;
    end;
    FOpenList       := nil;

    if ModuleType = mtPackage then
    begin
      // Next is False at end of input, where Look stays on the last token: stop there, or a package with no
      // requires clause loops for ever.  Stop at contains too: requires is optional, and searching past contains
      // would lose the contained units.
      while ( Look <> nil ) and ( Look.Kind not in [ tkI_requires, tkI_contains ] ) do
        if not Next then
          Break;
      if ( Look <> nil ) and ( Look.Kind = tkI_requires ) then
      begin
        ParseUses( FRequires );
        if Look.Kind = tkSemicolon then
          Next;
      end;

      while ( Look <> nil ) and ( Look.Kind <> tkI_contains ) do
        if not Next then
          Break;
      if ( Look <> nil ) and ( Look.Kind = tkI_contains ) then
      begin
        ParseUses( FContains );
        if Look.Kind = tkSemicolon then
          Next;
      end;
    end;

    if ( Look <> nil ) and ( Look.Kind <> tkSemicolon ) then
      FRepeatLastToken := True;
  except
    // Only the parser's own stop signals are absorbed, and a preprocessor error is recorded, so a
    // caller can tell a complete parse from a truncated one.  Anything else (an AV) propagates.
    on E: EDelphiPreprocessor do
    begin
      FParseError   := True;
      FreeAndNil( p );
    end;
    on E: EAbort do
      FreeAndNil( p );
    on E: Exception do
    begin
      FreeAndNil( p );
      raise;
    end;
  end;
end;

procedure TDesignerParser.ParseUsesOnly;
begin
  Clear;
  try
    ParseHead;
    try
      while Next do
      begin
        if Look.Kind = tkI_implementation then
        begin
          FImplLocation := TokenToLocation( Look );
          OpenSection( FImplUses );
          NextA;
          if Look.Kind = tkI_uses then
            ParseUses( FImplUses );
          Break;
        end;
      end;
    finally
      FOpenList     := nil;
      FreeAndNil( p );
    end;
  except
    on E: EDelphiPreprocessor do
      FParseError   := True;
    on E: EAbort do
      ;
  end;
end;

function TDesignerParser.ParseQualifiedName: string;
begin
  Result            := '';
  repeat
    if Look.Kind >= tkIdent then
      Result        := Result + Look.Value
    else
      Break;
    NextA;
    if Look.Kind <> tkDot then
      Break;
    Result          := Result + '.';
    NextA;
  until False;
end;

procedure TDesignerParser.ParseUses( List: TUsesList );
var
  StartToken        : TToken;
  Name, Filename    : string;
begin
  List.FLocation    := TokenToLocation( Look );
  if List = FOpenList then
  begin
    if p.Branch <> List.FSectionBranch then
      List.FConditional := True;
    FSkippedInClause := True;
  end;
  while Next do
  begin
    if Look.Kind in SectionEndTokens then
    begin
      FRepeatLastToken := True;
      Break;
    end;
    if Look.Kind >= tkIdent then
    begin
      StartToken    := Look;
      Name          := ParseQualifiedName;
      Filename      := '';
      if Look.Kind = tkI_in then
      begin
        NextA;
        if Look.Kind = tkString then
          Filename  := AnsiDequotedStr( Look.Value, '''' );
        if Look.Kind = tkSemicolon then
          Break;
        NextA;
      end;

      List.FItems.Add( TUsesItem.Create( Name, Filename, TokenToLocation( StartToken ) ) );
    end;
    if Look.Kind = tkSemicolon then
    begin
      List.FEndLocation := TokenToLocation( Look );
      if ( List = FOpenList ) and ( p.Branch <> List.FSectionBranch ) then
        List.FConditional := True;
      FRepeatLastToken := True;
      Break;
    end;
  end;
end;

procedure TDesignerParser.GetDeclared( Sender: TObject; const Name: string; var Value: TJudgement );
begin
  if ( InterfaceUses.FindUses( Name ) <> nil ) or ( ImplUses.FindUses( Name ) <> nil ) then
    Value           := jgTrue;
end;

procedure TDesignerParser.GetConstValue( Sender: TObject; const Name: string; var Kind: TTokenKind;
  var Value: string );
begin
  GetCompilerConstant( Name, Kind, Value );
end;

end.
