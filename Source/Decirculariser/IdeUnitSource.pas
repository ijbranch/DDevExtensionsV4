{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// One rule, one implementation, for every project scanner ( Code Quality, Code Style, TODO,
/// DFM/PAS Consistency, Dependency Viewer, Decirculariser ): where a unit's text comes from, and
/// how a result is opened in the editor.
/// </summary>
/// <remarks>
/// The rule: a unit that is OPEN in the IDE is read from its editor buffer, so a scan sees what the
/// user sees, unsaved changes included; any other unit is read from disk, decoded as the IDE
/// decodes it ( UTF-8 without a BOM is UTF-8 ).  A scan never opens a module: opening every unit of
/// a project loads every form designer, freezes the IDE and can raise "Class not found" prompts
/// whose Ignore later drops components from the .dfm.  A form and its unit are always read from
/// the same place, so the two halves cannot disagree.
/// </remarks>
unit IdeUnitSource;

{$I ..\DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, ToolsAPI, UsesClauseManagerCore;

/// <summary>A source file's text as UTF-8 without a BOM ( see <c>DecodeSourceBytes</c> ).</summary>
/// <param name="AFileName">The file to read.</param>
/// <returns>The decoded text.</returns>
/// <exception cref="EInOutError">Raised when the file cannot be opened ( TFile.ReadAllBytes raises no EFOpenError ).</exception>
/// <exception cref="System.SysUtils.EEncodingError">The bytes after a BOM are not valid in the encoding it names.</exception>
function ReadSourceFile( const AFileName: string ): UTF8String;

/// <summary>The source editor of an open unit, or nil.</summary>
/// <param name="AFileName">The unit's file.</param>
/// <returns>The editor whose file is <paramref name="AFileName"/>, or nil when the unit is not open.</returns>
function FindSourceEditor( const AFileName: string ): IOTASourceEditor;

/// <summary>Opens a file in the IDE, without showing it; a file already open is found.</summary>
/// <param name="AFileName">The file to open.</param>
/// <param name="AReason">Receives why it could not be opened; empty on success.</param>
/// <returns>The module, or nil when the file or its form could not be read.</returns>
function OpenModuleFile( const AFileName: string; out AReason: string ): IOTAModule;

/// <summary>Tells the user which files a scan could not read; does nothing when there are none.</summary>
/// <param name="ASkipped">One "path: reason" line for each file.</param>
procedure ReportSkippedFiles( ASkipped: TStrings );

/// <summary>A unit's text: the editor buffer when the unit is open, otherwise the file on disk.</summary>
/// <param name="AFileName">The unit's file.</param>
/// <param name="ASource">Receives the text as UTF-8 without a BOM.</param>
/// <returns>False when the unit is neither open nor on disk.</returns>
/// <exception cref="EInOutError">Raised when the file exists but cannot be opened.</exception>
/// <exception cref="System.SysUtils.EEncodingError">The bytes after a BOM are not valid in the encoding it names.</exception>
function ReadUnitSource( const AFileName: string; out ASource: UTF8String ): Boolean;

/// <summary>
/// A form unit and its form resource, both from the same place: when the unit is open with its form
/// loaded, the editor buffer and the designer's resource; otherwise the .pas and .dfm on disk.
/// </summary>
/// <param name="APasFileName">The form's unit.</param>
/// <param name="APasSource">Receives the unit's text as UTF-8 without a BOM.</param>
/// <param name="ADfmBytes">Receives the form resource as stored: text, binary ( TPF0 ) or a
/// resource stream; <c>DfmBytesToText</c> turns any of them into text.</param>
/// <returns>False when there is no form resource ( no open form and no .dfm on disk ).</returns>
/// <exception cref="EInOutError">Raised when a file exists but cannot be opened.</exception>
function ReadFormUnit( const APasFileName: string; out APasSource: UTF8String; out ADfmBytes: TBytes ): Boolean;

/// <summary>
/// Opens a file in the editor and puts the caret on a line, telling the user why when it cannot.
/// </summary>
/// <param name="AFileName">The file to open.</param>
/// <param name="ALine">1-based line; 0 or less only opens the file.  A line past the end of the
/// file goes to the last line.</param>
/// <param name="AColumn">1-based column; below 1 is taken as 1.</param>
/// <param name="AColumnIsByteOffset">True when <paramref name="AColumn"/> is the Pascal lexer's column: the 1-based
/// byte position in the line's UTF-8 text, a tab counting 1.  It is converted to the editor's column, which expands
/// tabs and counts characters.  False ( the default ) when it is the editor's column already.</param>
procedure OpenFileAtLine( const AFileName: string; ALine, AColumn: Integer; AColumnIsByteOffset: Boolean = False );

/// <summary>The identity of a project, to compare after a message pump without calling into a project
/// that may have been closed meanwhile.</summary>
/// <param name="AProject">The project being scanned.</param>
/// <returns>Its IInterface identity; nil for nil.</returns>
function ProjectIdentity( const AProject: IOTAProject ): IInterface;

/// <summary>Stops a scan when the project it scans is no longer the active one ( closed, or another
/// project made active ) - call it after every message pump.</summary>
/// <param name="AIdentity">The scanned project's <see cref="ProjectIdentity"/>.</param>
/// <exception cref="EAbort">Raised when the active project is not the scanned one.</exception>
procedure CheckProjectUnchanged( const AIdentity: IInterface );

/// <summary>True while the project of <paramref name="AIdentity"/> is still the active one.</summary>
/// <param name="AIdentity">The scanned project's <see cref="ProjectIdentity"/>.</param>
/// <returns>False when the project was closed or another one made active.</returns>
function IsActiveProject( const AIdentity: IInterface ): Boolean;

/// <summary>The form of a unit as text: the open designer's form when it is loaded ( unsaved
/// changes included ), else the .dfm on disk, converted to text when it is binary.  The unit's own
/// source is not read: take it from <c>ReadUnitSource</c>, which prefers the editor buffer.</summary>
/// <param name="APasFileName">The unit.</param>
/// <param name="AFormText">Receives the form text; empty when the unit has no form.</param>
/// <returns>False when a form exists but cannot be converted: what it streams is then unknown, so
/// nothing the unit uses may be judged unused.</returns>
/// <exception cref="EInOutError">Raised when the .dfm exists but cannot be read ( TFile.ReadAllBytes ).</exception>
function ReadUnitFormText( const APasFileName: string; out AFormText: string ): Boolean;

/// <summary>Puts text on the clipboard, reporting a clipboard held by another process instead of
/// raising.</summary>
/// <param name="AText">The text to copy.</param>
procedure CopyTextToClipboard( const AText: string );

/// <summary>
/// Returns the folders an include file is looked for in after its unit's own: the project's folder,
/// the project's search path and the IDE library path for its platform, macros expanded and each
/// relative entry made absolute against the project's folder.
/// </summary>
/// <param name="Project">The project being analysed.</param>
/// <returns>Absolute folders, in search order, without duplicates.</returns>
function ProjectIncludeDirs( const Project: IOTAProject ): TArray<string>;

/// <summary>
/// Returns the folders the project itself finds units in: its own and those of its search path, as
/// <see cref="ProjectIncludeDirs"/> does, but without the IDE library path.
/// </summary>
/// <param name="Project">The project being analysed.</param>
/// <returns>Absolute folders, in search order, without duplicates.</returns>
function ProjectSearchDirs( const Project: IOTAProject ): TArray<string>;

/// <summary>
/// Returns the folders that can hold the source of a unit the project uses: those of <see cref="ProjectIncludeDirs"/>, and
/// then the IDE browsing path, where a library installed as compiled units has its source.
/// </summary>
/// <param name="Project">The project being analysed.</param>
/// <returns>Absolute folders, in search order, without duplicates.</returns>
function ProjectSourceDirs( const Project: IOTAProject ): TArray<string>;

/// <summary>
/// The conditional defines a project is compiled with now: those of its active build configuration and platform,
/// merged with everything they inherit, as the compiler sees them.  The compiler's own symbols are not in it.
/// </summary>
/// <param name="Project">The project.</param>
/// <returns>The defines, semicolon-separated; the legacy <c>Defines</c> option when the project has no build
/// configurations.</returns>
function ProjectActiveDefines( const Project: IOTAProject ): string;

/// <summary>
/// Writes planned edits into a unit's editor buffer, touching only the text they name, so breakpoints, bookmarks and
/// folding elsewhere are kept.  All of them are one Undo step, also the part already written when the IDE's writer
/// raises half-way.
/// </summary>
/// <param name="AEditor">The unit's source editor.</param>
/// <param name="AEdits">The edits, sorted by offset; the offsets are bytes of the buffer as it is now.</param>
procedure ApplyUsesEdits( const AEditor: IOTASourceEditor; const AEdits: TArray<TUsesEdit> );

/// <summary>As <see cref="ApplyUsesEdits"/>, and tells the user how to get the unit back when the write stops half-way, before
/// the error itself is shown.</summary>
/// <param name="AEditor">The unit's source editor.</param>
/// <param name="AEdits">The edits, sorted by offset.</param>
/// <exception cref="Exception">Whatever the IDE's writer raised.</exception>
procedure ApplyUsesEditsOrExplain( const AEditor: IOTASourceEditor; const AEdits: TArray<TUsesEdit> );

/// <summary>The unit scope names a project is compiled with now, by which <c>uses Forms</c> finds <c>Vcl.Forms</c>.</summary>
/// <param name="Project">The project.</param>
/// <returns>The names, in search order; none when the project has no build configurations.</returns>
function ProjectScopeNames( const Project: IOTAProject ): TArray<string>;

implementation

uses
  System.IOUtils, System.Math, System.Variants, Vcl.Clipbrd, Vcl.Dialogs, ToolsAPIHelpers, IDEUtils, DecirculariserCore, ProjectResource,
  DfmPasConsistencyCore;

procedure ApplyUsesEdits( const AEditor: IOTASourceEditor; const AEdits: TArray<TUsesEdit> );
begin
  // The undo group ends when the writer is released, which leaving this routine does, by an exception too
  var Writer        := AEditor.CreateUndoableWriter;
  for var rEdit in AEdits do
  begin
    Writer.CopyTo( rEdit.Offset );
    if rEdit.DeleteCount > 0 then
      Writer.DeleteTo( rEdit.Offset + rEdit.DeleteCount );
    if rEdit.Text <> '' then
      Writer.Insert( PAnsiChar( rEdit.Text ) );
  end;
end;

procedure ApplyUsesEditsOrExplain( const AEditor: IOTASourceEditor; const AEdits: TArray<TUsesEdit> );
begin
  try
    ApplyUsesEdits( AEditor, AEdits );
  except
    on Exception do
    begin
      // Whatever was written is one Undo step
      ShowMessage( 'The uses-clause edit stopped part-way, so the unit may be only partly changed.  Use Undo ( Ctrl+Z ) to '
        + 'restore it.' );
      raise;
    end;
  end;
end;

function ReadSourceFile( const AFileName: string ): UTF8String;
begin
  Result            := DecodeSourceBytes( TFile.ReadAllBytes( AFileName ) );
end;

function FindSourceEditor( const AFileName: string ): IOTASourceEditor;
var
  ModuleServices    : IOTAModuleServices;
  Module            : IOTAModule;
begin
  Result            := nil;
  if ( not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) ) then
    Exit;

  Module            := ModuleServices.FindModule( AFileName );
  if ( Module = nil ) then
    Exit;

  for var I := 0 to Module.ModuleFileCount - 1 do
    if Supports( Module.ModuleFileEditors[ I ], IOTASourceEditor, Result ) and
      SameText( Result.FileName, AFileName ) then
      Exit;
  Result            := nil;
end;

function OpenModuleFile( const AFileName: string; out AReason: string ): IOTAModule;
var
  ModuleServices    : IOTAModuleServices;
begin
  Result            := nil;
  AReason           := 'the IDE could not open it';
  if ( not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) ) then
    Exit;
  try
    Result          := ModuleServices.OpenModule( AFileName );
    if ( Result <> nil ) then
      AReason       := '';
  except
    // The file, or the form opened with it, cannot be read.  Anything else is a fault, left for EurekaLog to report.
    on E: EInOutError do
      AReason       := E.Message;
    on E: EStreamError do
      AReason       := E.Message;
    on E: EOSError do
      AReason       := E.Message;
    on E: EParserError do
      AReason       := E.Message;
    on E: EComponentError do
      AReason       := E.Message;
  end;
end;

procedure ReportSkippedFiles( ASkipped: TStrings );
const
  MAX_SHOWN         = 15;
begin
  if ( ASkipped.Count = 0 ) then
    Exit;
  var sList         := string.Join( #13#10, ASkipped.ToStringArray, 0, Min( MAX_SHOWN, ASkipped.Count ) );
  if ( ASkipped.Count > MAX_SHOWN ) then
    sList           := sList + Format( #13#10'and %d more', [ ASkipped.Count - MAX_SHOWN ] );
  ShowMessage( Format( '%d unit(s) could not be read, so the result leaves them out:', [ ASkipped.Count ] ) + #13#10#13#10 + sList );
end;

function ReadUnitSource( const AFileName: string; out ASource: UTF8String ): Boolean;
begin
  ASource           := '';
  var Editor        := FindSourceEditor( AFileName );
  if ( Editor <> nil ) then
  begin
    ASource         := GetEditorSource( Editor );
    Exit( True );
  end;

  Result            := FileExists( AFileName );
  if Result then
    ASource         := ReadSourceFile( AFileName );
end;

/// <summary>The form editor of an open module, or nil.</summary>
/// <param name="APasFileName">The form's unit.</param>
/// <param name="AEditor">Receives the unit's source editor when the form editor is found.</param>
/// <returns>The form editor, or nil when the unit is not open or its form is not loaded.</returns>
function FindOpenFormEditor( const APasFileName: string; out AEditor: IOTASourceEditor ): IOTAFormEditor;
var
  ModuleServices    : IOTAModuleServices;
  Module            : IOTAModule;
  FormEditor        : IOTAFormEditor;
  SourceEditor      : IOTASourceEditor;
begin
  Result            := nil;
  AEditor           := nil;
  if ( not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) ) then
    Exit;
  Module            := ModuleServices.FindModule( APasFileName );
  if ( Module = nil ) then
    Exit;

  for var I := 0 to Module.ModuleFileCount - 1 do
    if Supports( Module.ModuleFileEditors[ I ], IOTAFormEditor, FormEditor ) then
      Result        := FormEditor
    else if Supports( Module.ModuleFileEditors[ I ], IOTASourceEditor, SourceEditor ) and
      SameText( SourceEditor.FileName, APasFileName ) then
      AEditor       := SourceEditor;

  if ( AEditor = nil ) then
    Result          := nil;
end;

/// <summary>True when a form resource, converted to text, declares a root object - the designer can
/// hand out an empty or unexpected stream, and then the .dfm on disk is the one to read.</summary>
/// <param name="ADfmBytes">The resource as the designer gave it.</param>
/// <returns>True when an object, inherited or inline line is present.</returns>
function HasFormObject( const ADfmBytes: TBytes ): Boolean;
var
  sText             : string;
begin
  Result            := False;
  if ( Length( ADfmBytes ) = 0 ) then
    Exit;
  try
    sText           := DfmBytesToText( ADfmBytes );
  except
    // A stream the RTL cannot convert: read the file on disk instead.
    on EParserError do
      Exit;
    on EReadError do
      Exit;
  end;
  for var sLine in sText.Split( [ #10 ] ) do
  begin
    var sTrim       := LowerCase( Trim( sLine ) );
    if sTrim.StartsWith( 'object ' ) or sTrim.StartsWith( 'inherited ' ) or sTrim.StartsWith( 'inline ' ) then
      Exit( True );
  end;
end;

function ReadFormUnit( const APasFileName: string; out APasSource: UTF8String; out ADfmBytes: TBytes ): Boolean;
var
  SourceEditor      : IOTASourceEditor;
begin
  APasSource        := '';
  ADfmBytes         := nil;

  var FormEditor    := FindOpenFormEditor( APasFileName, SourceEditor );
  if ( FormEditor <> nil ) then
  begin
    var Stream      := TBytesStream.Create;
    try
      SaveFormResourceTo( FormEditor, Stream );
      ADfmBytes     := Copy( Stream.Bytes, 0, Stream.Size );
    finally
      Stream.Free;
    end;
    if HasFormObject( ADfmBytes ) then
    begin
      APasSource    := GetEditorSource( SourceEditor );
      Exit( True );
    end;
  end;

  { Not open, or the designer gave nothing: both halves from disk. }
  var sDfmFile      := ChangeFileExt( APasFileName, '.dfm' );
  Result            := FileExists( sDfmFile ) and FileExists( APasFileName );
  if Result then
  begin
    ADfmBytes       := TFile.ReadAllBytes( sDfmFile );
    APasSource      := ReadSourceFile( APasFileName );
  end;
end;

procedure OpenFileAtLine( const AFileName: string; ALine, AColumn: Integer; AColumnIsByteOffset: Boolean );
var
  ModuleServices    : IOTAModuleServices;
  Module            : IOTAModule;
  SourceEditor      : IOTASourceEditor;
begin
  if ( AFileName = '' ) then
  begin
    ShowMessage( 'No source file is associated with this entry.' );
    Exit;
  end;
  if ( not Supports( BorlandIDEServices, IOTAModuleServices, ModuleServices ) ) then
    Exit;
  { A unit open in the IDE opens from memory, even one never saved; only a closed one needs its file. }
  if ( ModuleServices.FindModule( AFileName ) = nil ) and ( not FileExists( AFileName ) ) then
  begin
    ShowMessage( 'File not found: ' + AFileName );
    Exit;
  end;

  var sReason: string;
  Module            := OpenModuleFile( AFileName, sReason );
  if ( Module = nil ) then
  begin
    ShowMessage( Format( 'Could not open %s'#13#10'%s', [ AFileName, sReason ] ) );
    Exit;
  end;

  SourceEditor      := nil;
  for var I := 0 to Module.ModuleFileCount - 1 do
    if Supports( Module.ModuleFileEditors[ I ], IOTASourceEditor, SourceEditor ) and
      SameText( ExpandFileName( SourceEditor.FileName ), ExpandFileName( AFileName ) ) then
      Break
    else
      SourceEditor  := nil;

  if ( SourceEditor = nil ) then
  begin
    ShowMessage( 'No source editor available for ' + ExtractFileName( AFileName ) );
    Exit;
  end;

  SourceEditor.Show;
  if ( ALine <= 0 ) or ( SourceEditor.EditViewCount = 0 ) then
    Exit;

  var EditView      := SourceEditor.EditViews[ 0 ];
  if ( EditView = nil ) then
    Exit;

  { A result can be older than the buffer: a line past the end goes to the last line. }
  var iLine         := Min( ALine, Max( 1, SourceEditor.GetLinesInBuffer ) );
  var iColumn       := Max( 1, AColumn );
  if AColumnIsByteOffset then
  begin
    // The editor's char position is the zero-based offset in the line's UTF-8 text, before tabs are expanded:
    // exactly the lexer's column less one.
    var rCharPos    : TOTACharPos;
    rCharPos.Line   := iLine;
    rCharPos.CharIndex := Min( iColumn - 1, High( SmallInt ) );
    var rEditPos    : TOTAEditPos;
    EditView.ConvertPos( False, rEditPos, rCharPos );
    iColumn         := Max( 1, rEditPos.Col );
  end;
  EditView.Position.Move( iLine, iColumn );
  EditView.Center( iLine, iColumn );
  EditView.Paint;
end;

function ProjectIdentity( const AProject: IOTAProject ): IInterface;
begin
  if ( AProject = nil ) then
    Exit( nil );
  Result            := AProject as IInterface;
end;

function IsActiveProject( const AIdentity: IInterface ): Boolean;
begin
  { Only the ACTIVE project is asked for its identity: the scanned one may be gone. }
  var Active        := GetActiveProject;
  Result            := ( Active <> nil ) and ( ( Active as IInterface ) = AIdentity );
end;

procedure CheckProjectUnchanged( const AIdentity: IInterface );
begin
  if ( not IsActiveProject( AIdentity ) ) then
    Abort;
end;

function ReadUnitFormText( const APasFileName: string; out AFormText: string ): Boolean;
var
  SourceEditor      : IOTASourceEditor;
  DfmBytes          : TBytes;
begin
  AFormText         := '';
  DfmBytes          := nil;
  { The open designer's form, when it gives one; the unit's own source is never read here. }
  var FormEditor    := FindOpenFormEditor( APasFileName, SourceEditor );
  if ( FormEditor <> nil ) then
  begin
    var Stream      := TBytesStream.Create;
    try
      SaveFormResourceTo( FormEditor, Stream );
      DfmBytes      := Copy( Stream.Bytes, 0, Stream.Size );
    finally
      Stream.Free;
    end;
    if ( not HasFormObject( DfmBytes ) ) then
      DfmBytes      := nil;
  end;
  if ( DfmBytes = nil ) then
  begin
    var sDfmFile    := ChangeFileExt( APasFileName, '.dfm' );
    if ( not FileExists( sDfmFile ) ) then
      Exit( True );
    DfmBytes        := TFile.ReadAllBytes( sDfmFile );
  end;
  try
    AFormText       := DfmBytesToText( DfmBytes );
    Result          := True;
  except
    on EParserError do
      Result        := False;
    on EReadError do
      Result        := False;
  end;
end;

procedure CopyTextToClipboard( const AText: string );
begin
  try
    Clipboard.AsText := AText;
  except
    { Another process can hold the clipboard open for a moment; that is not our defect. }
    on E: EClipboardException do
      ShowMessage( 'Could not copy to the clipboard:'#13#10 + E.Message );
  end;
end;

/// <summary>The project's folder, its search path and more folders, macros expanded and made absolute.</summary>
/// <param name="Project">The project.</param>
/// <param name="MorePaths">Semicolon-separated folders to add at the end; may be empty.</param>
/// <returns>Absolute folders, in search order, without duplicates.</returns>
function ProjectDirsAnd( const Project: IOTAProject; const MorePaths: string ): TArray<string>;
begin
  Result            := nil;
  var sProjectDir   := ExtractFileDir( Project.FileName );
  var oDirs         := TStringList.Create;
  try
    var sPaths      := sProjectDir;
    if Project.ProjectOptions <> nil then
      sPaths        := sPaths + ';' + VarToStr( Project.ProjectOptions.Values[ 'UnitDir' ] );
    if MorePaths <> '' then
      sPaths        := sPaths + ';' + MorePaths;
    SplitPaths( oDirs, ExpandDirMacros( sPaths, Project ), True );

    for var sDir in oDirs do
      if ExtractFileDrive( sDir ) <> '' then
        Result      := Result + [ sDir ]
      else
        Result      := Result + [ ExpandFileName( IncludeTrailingPathDelimiter( sProjectDir ) + sDir ) ];
  finally
    oDirs.Free;
  end;
end;

function ProjectIncludeDirs( const Project: IOTAProject ): TArray<string>;
begin
  Result            := ProjectDirsAnd( Project, GetProjectEnvOptionPaths( Project, 'LibraryPath' ) );
end;

function ProjectSearchDirs( const Project: IOTAProject ): TArray<string>;
begin
  Result            := ProjectDirsAnd( Project, '' );
end;

function ProjectSourceDirs( const Project: IOTAProject ): TArray<string>;
begin
  Result            := ProjectDirsAnd( Project, GetProjectEnvOptionPaths( Project, 'LibraryPath' ) + ';' +
    GetProjectEnvOptionPaths( Project, 'BrowsingPath' ) );
end;

function ProjectScopeNames( const Project: IOTAProject ): TArray<string>;
begin
  Result            := nil;
  var oConfiguration := ActiveBuildConfiguration( Project );
  if oConfiguration <> nil then
    for var sScope in oConfiguration.GetValue( 'DCC_Namespace', True ).Split( [ ';' ] ) do
      if Trim( sScope ) <> '' then
        Result      := Result + [ Trim( sScope ) ];
end;

function ProjectActiveDefines( const Project: IOTAProject ): string;
begin
  var oConfiguration := ActiveBuildConfiguration( Project );
  if oConfiguration <> nil then
    Exit( oConfiguration.GetValue( 'DCC_Define', True ) );

  Result            := '';
  if Project.ProjectOptions <> nil then
    Result          := VarToStrDef( Project.ProjectOptions.Values[ 'Defines' ], '' );
end;

end.
