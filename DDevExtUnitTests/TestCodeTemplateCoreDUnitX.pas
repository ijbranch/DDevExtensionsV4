{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The Code Template Wizard's IDE-free rules ( <c>CodeTemplateCore</c> ): the code template XML written and read back,
/// the IDE's own file shape read, a file that is no template refused with its reason, files saved and loaded ( a
/// temporary folder per test ), the required-field list, the file-name check, the install folder and target, the
/// overwrite question, the remembered details, and the New Point dialog's check of a point's name.  Brought from Plus
/// Pack's <c>PlusPack.Tests.CodeTemplate</c> and <c>PlusPack.Tests.CodeTemplatePoints</c> with the code ( its
/// registry round trip replaced: V4 stores the details in DDevExtensions' settings file ).
/// </summary>
unit TestCodeTemplateCoreDUnitX;

interface

uses
  DUnitX.TestFramework,
  CodeTemplateCore;

type
  /// <summary>The template format, files, checks, target, overwrite decision and settings.</summary>
  [ TestFixture ]
  TTestCodeTemplateCore = class
  private
    /// <summary>The test's temporary folder.</summary>
    FFolder: string;
    /// <summary>A template using every part of the format: points with and without text, a point script, template
    /// scripts stating some moments only, surround, inplace, a context, markup characters, and code with leading
    /// spaces, a CDATA terminator and a trailing line break.</summary>
    /// <returns>The template.</returns>
    function FullTemplate: TCodeTemplate;
    /// <summary>A template with every required field filled in.</summary>
    /// <returns>The template.</returns>
    function CompleteTemplate: TCodeTemplate;
  public
    /// <summary>Makes a new, empty folder.</summary>
    [ Setup ]
    procedure Setup;
    /// <summary>Deletes the test's folder.</summary>
    [ TearDown ]
    procedure TearDown;
    /// <summary>Proves a template written as XML and read back is the same template, field by field: the wizard's
    /// Finish and Edit Code Template rely on it.</summary>
    [ Test ]
    procedure RoundTrip_EveryPartSurvives;
    /// <summary>Proves the comparison the wizard's close prompt uses sees a change in any one field, point or script.
    /// </summary>
    [ Test ]
    procedure SameCodeTemplate_SeesEachDifference;
    /// <summary>Proves a template in the IDE's own shape ( tab indents, padded text, a point script with no moments
    /// stated, no <c>context</c> ) reads as the IDE means it: trimmed text, the code exactly as its CDATA holds it,
    /// <c>editable="false"</c>, the moments stated and those left out told apart, and nothing listed as dropped.
    /// </summary>
    [ Test ]
    procedure Parse_IDEShippedShape;
    /// <summary>Proves the writer states only what the template holds: no <c>surround</c>, <c>inplace</c>,
    /// <c>context</c>, <c>editable="true"</c> or <c>default="false"</c>, a script's moments as it states them, with the
    /// namespace and the CDATA terminator split.</summary>
    [ Test ]
    procedure Write_StatesOnlyWhatIsHeld;
    /// <summary>Proves XML that is no code template is refused with its reason ( not well-formed, empty, another root
    /// element, no template element ), and a character XML cannot hold is refused on writing.</summary>
    [ Test ]
    procedure Refusals_NameTheReason;
    /// <summary>Proves saving makes the missing folder, writes UTF-8 without a BOM, leaves no temporary file and loads
    /// back the same; a file with a BOM loads; a missing file and a read-only target are refused in the feature's
    /// words, the target left as it was.</summary>
    [ Test ]
    procedure SaveLoad_FilesAndFailures;
    /// <summary>Proves the required-field list names every missing field ( the folder only when it is needed ), a bad
    /// file name, a point without a name, one holding the delimiter and one named twice, and is empty for a complete
    /// template; a file name typed without <c>.xml</c> is accepted, since <c>.xml</c> is added.</summary>
    [ Test ]
    procedure Problems_ListEveryMissingField;
    /// <summary>Proves the file-name check refuses, in its order and words, an empty name, a folder in the name ( either
    /// separator ), each character Windows refuses, a trailing dot or space, <c>.xml</c> alone, a device name with or
    /// without an extension, and a name not ending in <c>.xml</c>; and accepts ordinary names, any case.</summary>
    [ Test ]
    procedure FileNameProblem_RefusesEachKind;
    /// <summary>Proves <c>.xml</c> is added to a bare file name only, absolute folders are told from relative ones,
    /// and the install folder is Delphi 13's <c>Embarcadero\Studio\code_templates\&lt;Language&gt;</c> under
    /// Documents, refusing no language.</summary>
    [ Test ]
    procedure FileName_AndInstallFolder;
    /// <summary>Proves only the seven languages, any case, name a folder ( each spelled as the wizard spells it ), and
    /// that a language read from a file that is not one of them ( <c>..\..</c>, a full path, <c>&lt;</c>, another
    /// language ) never becomes a path: the install folder and target refuse it with <c>ECodeTemplateError</c>, reading
    /// lists it with what saving drops and opens the template with none, and the required-field list names it.</summary>
    [ Test ]
    procedure Language_OnlyKnownNamesAFolder;
    /// <summary>Proves the folder check refuses an empty, relative, too-long folder and each character no folder may
    /// hold ( a colon after the drive included ), accepts a drive or a share, and that saving to a refused folder, or
    /// to a path longer than Windows allows, raises <c>ECodeTemplateError</c> before any path routine sees it.
    /// </summary>
    [ Test ]
    procedure Folder_RefusedBeforeAnyPathRoutine;
    /// <summary>Proves the target is the IDE's language folder when installing and the chosen folder when saving, with
    /// <c>.xml</c> added, and that a file name the check refuses is never turned into a path.</summary>
    [ Test ]
    procedure Target_InstallOrSave;
    /// <summary>Proves a different file at the target is never written over unasked ( installing or saving ), what an
    /// edited file would lose is asked about wherever it is written, also under a new name, and otherwise the edited
    /// file is written over, and an empty place written to, without asking, unless the edited file has changed on disk
    /// since it was read: another program's change to it was replaced without a word.</summary>
    [ Test ]
    procedure WriteDecision_NeverOverwritesUnasked;
    /// <summary>Proves the details start empty, are trimmed ( the folder losing a trailing separator but a root keeping
    /// its own ) as the stored properties set them, read back as written, and are remembered only after a new template,
    /// the folder only when it was saved to.</summary>
    [ Test ]
    procedure Settings_RoundTripAndRemember;
    /// <summary>Proves a point's token is the name between delimiters, points are found without regard to case, and a
    /// script's one-line summary lists its moments and flattens its line breaks.</summary>
    [ Test ]
    procedure Helpers_TokenIndexSummary;
    /// <summary>Proves a new delimiter rewrites only the point tokens ( declared and built-in, any case ), leaves the
    /// old delimiter where it is not a token, and is refused, the code untouched, when the new one already stands in
    /// the code outside a token.</summary>
    [ Test ]
    procedure ChangeDelimiter_RewritesOnlyTokens;
    /// <summary>Proves which scripts are counted as naming points when the delimiter changes: one with a declared or
    /// built-in point between delimiters, once however many it names, a point's own script too, and none for a bare
    /// delimiter, an unknown name or another delimiter.</summary>
    [ Test ]
    procedure CountScriptsNamingPoints_OnlyRealTokens;
    /// <summary>Proves the Details page's share of the problems, which decides the page Finish returns to: none of the
    /// Code page's ( a missing code used to open the Details page, where it cannot be entered ), and all of them still
    /// first in the full list.</summary>
    [ Test ]
    procedure DetailsProblems_OnlyThatPages;
    /// <summary>Proves reading lists what the wizard would drop on saving ( an unknown attribute or element, a comment,
    /// a second template, a second description, author or code, text beside the code's CDATA ), keeps an unknown or missing invoke as the file had it, and
    /// lists nothing for its own file.
    /// </summary>
    [ Test ]
    procedure Parse_ListsWhatIsDropped;
    /// <summary>Proves the rest of what a save would lose is listed too: a second text or hint of a point ( the first is the one
    /// kept ), a processing instruction or text outside the parts kept, another format version, an attribute of a description or
    /// a text, and a yes/no value that is neither true nor false, which is read as if it were not there.</summary>
    [ Test ]
    procedure Parse_ListsWhatASaveWouldLose;
    /// <summary>Proves a file the XML reader cannot decode ( ANSI bytes under a UTF-8 declaration, an unknown encoding ) is
    /// refused as a template error naming the file: the reader's bare message reached the user through the IDE.</summary>
    [ Test ]
    procedure Load_UndecodableFileIsNamed;
    /// <summary>Proves a point's text and hint and a script's text keep their spaces and line breaks, and a tab, CR or
    /// LF in an attribute is written as a character reference and read back.</summary>
    [ Test ]
    procedure RoundTrip_UntrimmedTextAndAttributeEscapes;
  end;

  /// <summary>The New Point dialog's check of a point's name ( <c>NewPointProblem</c> ).</summary>
  [ TestFixture ]
  TTestCodeTemplatePoints = class
  public
    /// <summary>Proves a fresh name is accepted, trimmed, and that the refusals read exactly as the dialog shows them:
    /// a blank name, the delimiter inside it, a built-in point ( any case, each of <c>end</c>, <c>*</c> and
    /// <c>selected</c> ) and a name the template has ( any case ), each naming the trimmed name.</summary>
    [ Test ]
    procedure NewPoint_AcceptsFreshRefusesEachProblem;
    /// <summary>Proves the checks run in order: a name both built in and holding the delimiter is refused for the
    /// delimiter, and one built in and already declared is refused as built in.</summary>
    [ Test ]
    procedure NewPoint_ChecksInOrder;
    /// <summary>Proves only one point is marked as where the caret starts: a new one takes the mark over.</summary>
    [Test]
    procedure WithPoint_OneDefault;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils,
  Winapi.Windows;

const
  /// <summary>A template in the shape Delphi 13 ships them ( its <c>fors.xml</c> and <c>case.xml</c> together ).
  /// </summary>
  cShippedXml =
    '<?xml version="1.0" encoding="utf-8" ?>'#13#10#13#10 +
    '<codetemplate'#9'xmlns="http://schemas.borland.com/Delphi/2005/codetemplates"'#13#10#9#9#9#9'version="1.0.0">'#13#10 +
    #9'<template name="for" invoke="auto">'#13#10 +
    #9#9'<script language="Delphi" onenter="false" onleave="false" onvalidate="true">'#13#10 +
    #9#9#9'ValidateForTemplate;'#13#10 +
    #9#9'</script>'#13#10 +
    #9#9'<point name="index">'#13#10 +
    #9#9#9'<text>'#13#10#9#9#9'I'#13#10#9#9#9'</text>'#13#10 +
    #9#9#9'<hint>'#13#10#9#9#9#9'loop counter'#13#10#9#9#9'</hint>'#13#10 +
    #9#9'</point>'#13#10 +
    #9#9'<point name="cases" editable="false">'#13#10 +
    #9#9#9'<script language="Delphi">'#13#10#9#9#9#9'InvokeCodeCompletion;'#13#10#9#9#9'</script>'#13#10 +
    #9#9'</point>'#13#10 +
    #9#9'<description>'#13#10#9#9#9'for (no begin/end)'#13#10#9#9'</description>'#13#10 +
    #9#9'<author>'#13#10#9#9#9'Embarcadero'#13#10#9#9'</author>'#13#10 +
    #9#9'<code language="Delphi" delimiter="|"><![CDATA[for |index| := 0 to 9 do'#13#10 +
    '|*||end|'#13#10 +
    ']]>'#13#10#9#9'</code>'#13#10 +
    #9'</template>'#13#10 +
    '</codetemplate>'#13#10;

/// <summary>Runs a routine that should raise <c>ECodeTemplateError</c> and gives its message; anything else fails
/// the test.</summary>
/// <param name="AProc">The routine.</param>
/// <returns>The message.</returns>
function CodeTemplateErrorOf( const AProc: TProc ): string;
begin

  Result            := '';
  try
    AProc;
  except
    on E: ECodeTemplateError do
      Exit( E.Message );
  end;
  Assert.Fail( 'ECodeTemplateError was not raised' );

end;

{ TTestCodeTemplateCore }

procedure TTestCodeTemplateCore.Setup;
begin

  FFolder           := TPath.Combine( TPath.GetTempPath, 'DDevExtCodeTemplateTests-' + TGUID.NewGuid.ToString );
  TDirectory.CreateDirectory( FFolder );

end;

procedure TTestCodeTemplateCore.TearDown;
begin

  if TDirectory.Exists( FFolder ) then
  begin
    // A read-only file left by a test would stop the delete
    for var sFile in TDirectory.GetFiles( FFolder, '*', TSearchOption.soAllDirectories ) do
      SetFileAttributes( PChar( sFile ), FILE_ATTRIBUTE_NORMAL );
    TDirectory.Delete( FFolder, True );
  end;
  // Cleared here, or the per-test leak check charges the string to the test
  FFolder           := '';

end;

function TTestCodeTemplateCore.FullTemplate: TCodeTemplate;
begin

  Result            := TCodeTemplate.New;
  Result.Name       := 'tryx';
  Result.Author     := 'A & B <dev>';
  Result.Description := 'try "finally"'#13#10'second line';
  Result.Surround   := True;
  Result.Inplace    := True;
  Result.Invoke     := ctiNone;
  Result.Language   := 'Delphi';
  Result.Context    := 'methodbody';
  Result.Delimiter  := '$';
  Result.Code       := '  $variable$ := T$control$.Create;'#13#10'try'#13#10'  $selected$$*$$end$ // ]]> here'#13#10 +
    'finally'#13#10'  $variable$.Free;'#13#10'end;'#13#10;
  var rPoint        := TCodeTemplatePoint.New( 'variable', 'MyClass', 'Variable <name>', True, True );
  rPoint.Scripts    := [ TCodeTemplateScript.New( 'Delphi', 'InvokeCodeCompletion;', [ seEnter ] ) ];
  Result.Points     := [ rPoint, TCodeTemplatePoint.New( 'control', '', '', False, False ) ];
  var rPartial      := TCodeTemplateScript.New( 'Delphi', 'DeclareVariable($variable$);', [ seLeave ] );
  rPartial.Stated   := [ seEnter, seLeave ];
  Result.Scripts    := [ rPartial, TCodeTemplateScript.New( 'Delphi', 'ValidateForTemplate;', [ seValidate, seExit ] ) ];

end;

function TTestCodeTemplateCore.CompleteTemplate: TCodeTemplate;
begin

  Result            := TCodeTemplate.New;
  Result.Name       := 'x';
  Result.Author     := 'me';
  Result.Description := 'd';
  Result.Code       := 'x;';

end;

procedure TTestCodeTemplateCore.RoundTrip_EveryPartSurvives;
begin

  var rWritten      := FullTemplate;
  var rRead         := ParseCodeTemplate( CodeTemplateToXml( rWritten ), 'test' );
  Assert.AreEqual( 'tryx', rRead.Name, False );
  Assert.AreEqual( rWritten.Author, rRead.Author, False );
  Assert.AreEqual( rWritten.Description, rRead.Description, False );
  Assert.IsTrue( rRead.Surround, 'surround' );
  Assert.IsTrue( rRead.Inplace, 'inplace' );
  Assert.IsTrue( rRead.Invoke = ctiNone, 'invoke' );
  Assert.AreEqual( 'methodbody', rRead.Context, False );
  Assert.AreEqual( '$', rRead.Delimiter, False );
  Assert.AreEqual( rWritten.Code, rRead.Code, False, 'code, leading spaces, terminator and trailing line break' );
  Assert.AreEqual( 2, Length( rRead.Points ) );
  Assert.AreEqual( 'Variable <name>', rRead.Points[ 0 ].Hint, False );
  Assert.IsTrue( rRead.Points[ 0 ].IsDefault, 'default point' );
  Assert.IsFalse( rRead.Points[ 1 ].Editable, 'not editable' );
  Assert.AreEqual( 1, Length( rRead.Points[ 0 ].Scripts ) );
  Assert.AreEqual( 'InvokeCodeCompletion;', rRead.Points[ 0 ].Scripts[ 0 ].Text, False );
  Assert.AreEqual( 2, Length( rRead.Scripts ) );
  Assert.IsTrue( rRead.Scripts[ 0 ].Stated = [ seEnter, seLeave ], 'stated moments' );
  Assert.IsTrue( rRead.Scripts[ 0 ].Events = [ seLeave ], 'true moments' );
  Assert.IsTrue( rRead.Scripts[ 1 ].Events = [ seValidate, seExit ], 'second script''s moments' );
  Assert.IsTrue( SameCodeTemplate( rWritten, rRead ), 'the whole template' );

end;

procedure TTestCodeTemplateCore.SameCodeTemplate_SeesEachDifference;
begin

  var rBase         := FullTemplate;
  Assert.IsTrue( SameCodeTemplate( rBase, FullTemplate ), 'equal' );
  var rOther        := FullTemplate;
  rOther.Description := 'x';
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'description' );
  rOther            := FullTemplate;
  rOther.Invoke     := ctiAuto;
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'invoke' );
  rOther            := FullTemplate;
  rOther.Code       := rOther.Code + ' ';
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'code' );
  rOther            := FullTemplate;
  rOther.Name       := 'TRYX';
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'name, by case' );
  rOther            := FullTemplate;
  rOther.Points[ 1 ].Editable := True;
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'point editable' );
  rOther            := FullTemplate;
  rOther.Points[ 0 ].Scripts[ 0 ].Text := 'x';
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'point script' );
  rOther            := FullTemplate;
  rOther.Scripts[ 0 ].Stated := [ seLeave ];
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'script stated' );
  rOther            := FullTemplate;
  rOther.Points     := Copy( rOther.Points, 0, 1 );
  Assert.IsFalse( SameCodeTemplate( rBase, rOther ), 'point count' );

end;

procedure TTestCodeTemplateCore.Parse_IDEShippedShape;
begin

  var rRead         := ParseCodeTemplate( cShippedXml, 'fors.xml' );
  Assert.AreEqual( 'for', rRead.Name, False );
  Assert.IsTrue( rRead.Invoke = ctiAuto, 'invoke' );
  Assert.AreEqual( 'for (no begin/end)', rRead.Description, False );
  Assert.AreEqual( 'Embarcadero', rRead.Author, False );
  Assert.AreEqual( 'Delphi', rRead.Language, False );
  Assert.AreEqual( '', rRead.Context, False, 'no context stated' );
  Assert.AreEqual( '|', rRead.Delimiter, False );
  Assert.AreEqual( 'for |index| := 0 to 9 do'#13#10'|*||end|'#13#10, rRead.Code, False );
  Assert.AreEqual( 2, Length( rRead.Points ) );
  Assert.AreEqual( 'index', rRead.Points[ 0 ].Name, False );
  // A point's text and hint, and a script's text, as they stand: their spaces can matter
  Assert.AreEqual( #13#10#9#9#9'I'#13#10#9#9#9, rRead.Points[ 0 ].Text, False );
  Assert.AreEqual( #13#10#9#9#9#9'loop counter'#13#10#9#9#9, rRead.Points[ 0 ].Hint, False );
  Assert.IsTrue( rRead.Points[ 0 ].Editable, 'editable by default' );
  Assert.IsFalse( rRead.Points[ 0 ].IsDefault, 'not the default point' );
  Assert.IsFalse( rRead.Points[ 1 ].Editable, 'editable="false"' );
  Assert.AreEqual( 1, Length( rRead.Points[ 1 ].Scripts ) );
  Assert.IsTrue( rRead.Points[ 1 ].Scripts[ 0 ].Stated = [ ], 'a point script stating no moments' );
  Assert.AreEqual( 'InvokeCodeCompletion;', Trim( rRead.Points[ 1 ].Scripts[ 0 ].Text ), False );
  Assert.AreEqual( 1, Length( rRead.Scripts ) );
  Assert.IsTrue( rRead.Scripts[ 0 ].Stated = [ seEnter, seLeave, seValidate ], 'stated' );
  Assert.IsTrue( rRead.Scripts[ 0 ].Events = [ seValidate ], 'true' );
  Assert.AreEqual( #13#10#9#9#9'ValidateForTemplate;'#13#10#9#9, rRead.Scripts[ 0 ].Text, False );
  var saDropped     : TArray<string>;
  ParseCodeTemplate( cShippedXml, 'fors.xml', saDropped );
  Assert.AreEqual( 0, Length( saDropped ), 'the IDE''s own shape drops nothing: ' + string.Join( ' / ', saDropped ) );
  // And written back, it reads the same again
  Assert.IsTrue( SameCodeTemplate( rRead, ParseCodeTemplate( CodeTemplateToXml( rRead ), 'again' ) ), 'rewritten' );

end;

procedure TTestCodeTemplateCore.Write_StatesOnlyWhatIsHeld;
begin

  var rTemplate     := CompleteTemplate;
  rTemplate.Points  := [ TCodeTemplatePoint.New( 'p', 't', 'h', True, False ) ];
  var rScript       := TCodeTemplateScript.New( 'Delphi', 'RemoveTemplate;', [ seLeave ] );
  rScript.Stated    := [ seLeave ];
  rTemplate.Scripts := [ rScript ];
  rTemplate.Code    := 'a ]]> b';
  var sXml          := CodeTemplateToXml( rTemplate );
  Assert.IsTrue( sXml.StartsWith( '<?xml version="1.0" encoding="utf-8" ?>' ), 'declaration' );
  Assert.Contains( sXml, 'xmlns="' + cCodeTemplateNamespace + '"', False );
  Assert.Contains( sXml, 'invoke="manual"', False );
  Assert.DoesNotContain( sXml, 'surround=' );
  Assert.DoesNotContain( sXml, 'inplace=' );
  Assert.DoesNotContain( sXml, 'context=' );
  Assert.DoesNotContain( sXml, 'editable=' );
  Assert.DoesNotContain( sXml, 'default=' );
  Assert.Contains( sXml, '<script language="Delphi" onleave="true">RemoveTemplate;</script>', False );
  Assert.Contains( sXml, '<![CDATA[a ]]]]><![CDATA[> b]]>', False );
  rTemplate.Context := 'decl';
  rTemplate.Surround := True;
  rTemplate.Points[ 0 ].Editable := False;
  rTemplate.Points[ 0 ].IsDefault := True;
  sXml              := CodeTemplateToXml( rTemplate );
  Assert.Contains( sXml, 'surround="true"', False );
  Assert.Contains( sXml, 'context="decl"', False );
  Assert.Contains( sXml, '<point name="p" editable="false" default="true">', False );

end;

procedure TTestCodeTemplateCore.Refusals_NameTheReason;
begin

  Assert.StartsWith( 'broken.xml is not a code template: it is not well-formed XML (', CodeTemplateErrorOf(
    procedure
    begin
      ParseCodeTemplate( '<codetemplate><template>', 'broken.xml' );
    end ), False );
  Assert.WillRaiseWithMessage(
    procedure
    begin
      ParseCodeTemplate( '', 'empty.xml' );
    end, ECodeTemplateError, 'empty.xml is not a code template: it is empty' );
  Assert.WillRaiseWithMessage(
    procedure
    begin
      ParseCodeTemplate( '<Project><PropertyGroup/></Project>', 'App.dproj.xml' );
    end, ECodeTemplateError, 'App.dproj.xml is not a code template: its root element is <Project>, not <codetemplate>' );
  Assert.WillRaiseWithMessage(
    procedure
    begin
      ParseCodeTemplate( '<codetemplate xmlns="' + cCodeTemplateNamespace + '"><other/></codetemplate>', 'n.xml' );
    end, ECodeTemplateError, 'n.xml is not a code template: it has no <template> element' );
  var rTemplate     := CompleteTemplate;
  // Inside the text: the description is trimmed, so one at either end would be trimmed away
  rTemplate.Description := 'be'#7'll';
  Assert.AreEqual( 'The template holds a character (U+0007) that a code template file cannot hold',
    CodeTemplateErrorOf( procedure begin CodeTemplateToXml( rTemplate ); end ), False );
  // A lone surrogate, either half, and the two non-characters: in a point's text, the code and an attribute
  rTemplate         := CompleteTemplate;
  rTemplate.Points  := [ TCodeTemplatePoint.New( 'p', 'a'#$D800'b', '', True, False ) ];
  Assert.AreEqual( 'The template holds a character (U+D800) that a code template file cannot hold',
    CodeTemplateErrorOf( procedure begin CodeTemplateToXml( rTemplate ); end ), False );
  rTemplate         := CompleteTemplate;
  rTemplate.Code    := 'x'#$DC00;
  Assert.AreEqual( 'The template holds a character (U+DC00) that a code template file cannot hold',
    CodeTemplateErrorOf( procedure begin CodeTemplateToXml( rTemplate ); end ), False );
  rTemplate         := CompleteTemplate;
  rTemplate.Delimiter := #$FFFE;
  Assert.AreEqual( 'The template holds a character (U+FFFE) that a code template file cannot hold',
    CodeTemplateErrorOf( procedure begin CodeTemplateToXml( rTemplate ); end ), False );
  rTemplate         := CompleteTemplate;
  rTemplate.Code    := 'x'#$FFFF;
  Assert.AreEqual( 'The template holds a character (U+FFFF) that a code template file cannot hold',
    CodeTemplateErrorOf( procedure begin CodeTemplateToXml( rTemplate ); end ), False );
  // A surrogate pair ( an emoji ) is a character like any other
  rTemplate         := CompleteTemplate;
  rTemplate.Code    := 'x := ''' + #$D83D#$DE00 + ''';';
  Assert.AreEqual( rTemplate.Code, ParseCodeTemplate( CodeTemplateToXml( rTemplate ), 'pair' ).Code, False );

end;

procedure TTestCodeTemplateCore.SaveLoad_FilesAndFailures;
begin

  var sFile         := TPath.Combine( FFolder, 'sub\deeper\tryx.xml' );
  SaveCodeTemplate( FullTemplate, sFile );
  Assert.IsTrue( TFile.Exists( sFile ), 'saved, its folder made' );
  Assert.IsFalse( TFile.Exists( sFile + '.tmp' ), 'no temporary file left' );
  var naBytes       := TFile.ReadAllBytes( sFile );
  Assert.AreEqual( Ord( '<' ), Integer( naBytes[ 0 ] ), 'no BOM' );
  Assert.IsTrue( SameCodeTemplate( FullTemplate, LoadCodeTemplate( sFile ) ), 'loaded back' );

  // As the IDE's SurroundWindows.xml is: a BOM before the declaration
  var sBom          := TPath.Combine( FFolder, 'bom.xml' );
  TFile.WriteAllText( sBom, cShippedXml, TEncoding.UTF8 );
  Assert.AreEqual( $EF, Integer( TFile.ReadAllBytes( sBom )[ 0 ] ), 'the file has a BOM' );
  Assert.AreEqual( 'for', LoadCodeTemplate( sBom ).Name, False );

  var sMissing      := TPath.Combine( FFolder, 'missing.xml' );
  Assert.WillRaiseWithMessage(
    procedure
    begin
      LoadCodeTemplate( sMissing );
    end, ECodeTemplateError, sMissing + ' does not exist' );

  var sReadOnly     := TPath.Combine( FFolder, 'ro.xml' );
  SaveCodeTemplate( CompleteTemplate, sReadOnly );
  var sBefore       := TFile.ReadAllText( sReadOnly );
  Assert.IsTrue( SetFileAttributes( PChar( sReadOnly ), FILE_ATTRIBUTE_READONLY ), 'made read-only' );
  Assert.StartsWith( sReadOnly + ' could not be saved: ', CodeTemplateErrorOf(
    procedure
    begin
      SaveCodeTemplate( FullTemplate, sReadOnly );
    end ), False );
  Assert.AreEqual( sBefore, TFile.ReadAllText( sReadOnly ), False, 'the read-only file is unchanged' );
  Assert.IsFalse( TFile.Exists( sReadOnly + '.tmp' ), 'no temporary file left after a failure' );

end;

procedure TTestCodeTemplateCore.Problems_ListEveryMissingField;
begin

  var rEmpty        := Default( TCodeTemplate );
  var saProblems    := CodeTemplateProblems( rEmpty, '', '', True );
  Assert.AreEqual( 8, Length( saProblems ), string.Join( ' / ', saProblems ) );
  Assert.AreEqual( 'Give the template a name', saProblems[ 0 ], False );
  Assert.AreEqual( 'Say who wrote the template', saProblems[ 1 ], False );
  Assert.AreEqual( 'Describe what the template is for', saProblems[ 2 ], False );
  Assert.AreEqual( 'Give the template a file name', saProblems[ 3 ], False );
  Assert.AreEqual( 'Choose a folder for the template', saProblems[ 4 ], False );
  Assert.AreEqual( 'Choose the language the template is for', saProblems[ 5 ], False );
  Assert.AreEqual( 'Give the delimiter that marks a point in the code', saProblems[ 6 ], False );
  Assert.AreEqual( 'The template has no code yet', saProblems[ 7 ], False );
  Assert.AreEqual( 7, Length( CodeTemplateProblems( rEmpty, '', '', False ) ), 'no folder needed to install' );

  var rTemplate     := CompleteTemplate;
  Assert.AreEqual( 0, Length( CodeTemplateProblems( rTemplate, 'x.xml', FFolder, True ) ), 'complete' );
  Assert.AreEqual( 0, Length( CodeTemplateProblems( rTemplate, 'x.xml', '', False ) ), 'complete, installed' );
  Assert.AreEqual( 0, Length( CodeTemplateProblems( rTemplate, ' x ', FFolder, True ) ), '.xml is added' );

  saProblems        := CodeTemplateProblems( rTemplate, 'a|b.xml', FFolder, True );
  Assert.AreEqual( 1, Length( saProblems ) );
  Assert.AreEqual( 'Template file name "a|b.xml" holds a character no file name may', saProblems[ 0 ], False );

  saProblems        := CodeTemplateProblems( rTemplate, 'x.xml', 'Templates', True );
  Assert.AreEqual( 1, Length( saProblems ) );
  Assert.AreEqual( 'Template folder "Templates" must be a full path, such as C:\Templates', saProblems[ 0 ], False );
  Assert.AreEqual( 0, Length( CodeTemplateProblems( rTemplate, 'x.xml', 'Templates', False ) ), 'no folder needed' );

  rTemplate.Points  := [ TCodeTemplatePoint.New( 'one', '', '', True, False ),
    TCodeTemplatePoint.New( ' ', '', '', True, False ), TCodeTemplatePoint.New( 'a|b', '', '', True, False ),
    TCodeTemplatePoint.New( 'ONE', '', '', True, False ) ];
  saProblems        := CodeTemplateProblems( rTemplate, 'x.xml', FFolder, True );
  Assert.AreEqual( 3, Length( saProblems ), string.Join( ' / ', saProblems ) );
  Assert.AreEqual( 'Point 2 has no name', saProblems[ 0 ], False );
  Assert.AreEqual( 'Point "a|b" holds the delimiter |', saProblems[ 1 ], False );
  Assert.AreEqual( 'Point "ONE" is named twice', saProblems[ 2 ], False );

end;

procedure TTestCodeTemplateCore.FileNameProblem_RefusesEachKind;
begin

  Assert.AreEqual( '', CodeTemplateFileNameProblem( 'for.xml' ), False );
  Assert.AreEqual( '', CodeTemplateFileNameProblem( 'TList.Add.XML' ), False, 'any case, a dot in the name' );
  Assert.AreEqual( '', CodeTemplateFileNameProblem( 'my template.xml' ), False, 'a space inside' );
  Assert.AreEqual( '', CodeTemplateFileNameProblem( 'console.xml' ), False, 'only starting like a device' );
  Assert.AreEqual( 'Give the template a file name', CodeTemplateFileNameProblem( '' ), False );
  Assert.AreEqual( 'Template file name "sub\x.xml" holds a folder: give the file name alone, and the folder on its ' +
    'own line', CodeTemplateFileNameProblem( 'sub\x.xml' ), False );
  Assert.AreEqual( 'Template file name "sub/x.xml" holds a folder: give the file name alone, and the folder on its ' +
    'own line', CodeTemplateFileNameProblem( 'sub/x.xml' ), False );
  Assert.AreEqual( 'Template file name "C:x.xml" holds a character no file name may',
    CodeTemplateFileNameProblem( 'C:x.xml' ), False );
  for var cBad in string( '<>"|?*'#1#9#31 ) do
    Assert.AreEqual( Format( 'Template file name "a%sb.xml" holds a character no file name may', [ cBad ] ),
      CodeTemplateFileNameProblem( 'a' + cBad + 'b.xml' ), False, 'character ' + IntToStr( Ord( cBad ) ) );
  Assert.AreEqual( 'Template file name "x.xml." ends in a dot or a space, which Windows drops',
    CodeTemplateFileNameProblem( 'x.xml.' ), False );
  Assert.AreEqual( 'Template file name "x.xml " ends in a dot or a space, which Windows drops',
    CodeTemplateFileNameProblem( 'x.xml ' ), False );
  Assert.AreEqual( 'Template file name ".XML" has no name before .xml', CodeTemplateFileNameProblem( '.XML' ), False );
  Assert.AreEqual( 'Template file name "CON.xml" is a name Windows keeps for a device',
    CodeTemplateFileNameProblem( 'CON.xml' ), False );
  Assert.AreEqual( 'Template file name "nul.txt.xml" is a name Windows keeps for a device',
    CodeTemplateFileNameProblem( 'nul.txt.xml' ), False );
  Assert.AreEqual( 'Template file name "Com9.xml" is a name Windows keeps for a device',
    CodeTemplateFileNameProblem( 'Com9.xml' ), False );
  Assert.AreEqual( 'Template file name "LPT1.xml" is a name Windows keeps for a device',
    CodeTemplateFileNameProblem( 'LPT1.xml' ), False );
  Assert.AreEqual( 'Template file name "x.txt" must end in .xml: the IDE reads no other',
    CodeTemplateFileNameProblem( 'x.txt' ), False );

end;

procedure TTestCodeTemplateCore.FileName_AndInstallFolder;
begin

  Assert.AreEqual( 'for.xml', CodeTemplateFileName( ' for ' ), False );
  Assert.AreEqual( 'for.xml', CodeTemplateFileName( 'for.xml' ), False );
  Assert.AreEqual( 'for.XML', CodeTemplateFileName( 'for.XML' ), False );
  // The IDE reads only .xml: any other ending gets .xml after it
  Assert.AreEqual( 'for.txt.xml', CodeTemplateFileName( 'for.txt' ), False );
  Assert.AreEqual( 'TList.Add.xml', CodeTemplateFileName( 'TList.Add' ), False );
  Assert.AreEqual( '', CodeTemplateFileName( '  ' ), False );
  Assert.IsTrue( IsAbsoluteFolder( 'C:\Templates' ), 'drive and root' );
  Assert.IsTrue( IsAbsoluteFolder( 'd:/Templates' ), 'forward slash' );
  Assert.IsTrue( IsAbsoluteFolder( '\\server\share\t' ), 'share' );
  Assert.IsFalse( IsAbsoluteFolder( 'Templates' ), 'relative' );
  Assert.IsFalse( IsAbsoluteFolder( '\Templates' ), 'rooted without a drive' );
  Assert.IsFalse( IsAbsoluteFolder( 'C:Templates' ), 'relative to a drive''s current folder' );
  Assert.IsFalse( IsAbsoluteFolder( 'C:' ), 'a drive alone' );
  Assert.IsFalse( IsAbsoluteFolder( '\\' ), 'no server' );
  Assert.AreEqual( 'C:\Docs\Embarcadero\Studio\code_templates\Delphi', UserCodeTemplatesFolder( 'C:\Docs', 'Delphi' ),
    False );
  Assert.AreEqual( 'C:\Docs\Embarcadero\Studio\code_templates\SQL', UserCodeTemplatesFolder( 'C:\Docs', ' SQL ' ),
    False );
  Assert.AreEqual( 'C:\Docs\Embarcadero\Studio\code_templates\JavaScript',
    UserCodeTemplatesFolder( 'C:\Docs', 'javascript' ), False, 'spelled as the wizard spells it' );
  Assert.WillRaise(
    procedure
    begin
      UserCodeTemplatesFolder( 'C:\Docs', ' ' );
    end, ECodeTemplateError );

end;

procedure TTestCodeTemplateCore.Language_OnlyKnownNamesAFolder;
begin

  // Typed by hand: every entry of the table, as the wizard spells it, found from another case
  Assert.AreEqual( 'Delphi', KnownTemplateLanguage( 'DELPHI' ), False );
  Assert.AreEqual( 'HTML', KnownTemplateLanguage( 'html' ), False );
  Assert.AreEqual( 'XML', KnownTemplateLanguage( 'xml' ), False );
  Assert.AreEqual( 'SQL', KnownTemplateLanguage( ' sql ' ), False );
  Assert.AreEqual( 'JavaScript', KnownTemplateLanguage( 'javascript' ), False );
  Assert.AreEqual( 'CSS', KnownTemplateLanguage( 'css' ), False );
  Assert.AreEqual( 'INI', KnownTemplateLanguage( 'ini' ), False );
  for var sHostile in TArray<string>.Create( '..\..', '..', 'C:\Windows', '\\server\share', '<', 'Delphi\..\..',
    'Pascal', '' ) do
  begin
    Assert.AreEqual( '', KnownTemplateLanguage( sHostile ), False, sHostile );
    Assert.WillRaise(
      procedure
      begin
        UserCodeTemplatesFolder( 'C:\Docs', sHostile );
      end, ECodeTemplateError, 'install folder: ' + sHostile );
    Assert.WillRaise(
      procedure
      begin
        CodeTemplateTarget( True, 'C:\Docs', sHostile, '', 'x' );
      end, ECodeTemplateError, 'install target: ' + sHostile );
  end;

  // Read from a file: never kept, listed with what saving drops
  var saDropped     : TArray<string>;
  var rRead         := ParseCodeTemplate( '<codetemplate><template name="t" invoke="auto"><code language="..\..">' +
    '<![CDATA[x]]></code></template></codetemplate>', 'h.xml', saDropped );
  Assert.AreEqual( '', rRead.Language, False, 'opens with no language' );
  Assert.AreEqual( 1, Length( saDropped ) );
  Assert.AreEqual( 'the language "..\..", which is not one of Delphi, HTML, XML, SQL, JavaScript, CSS, INI ( choose ' +
    'one on the Code page )', saDropped[ 0 ], False );
  Assert.AreEqual( 'Delphi', ParseCodeTemplate( '<codetemplate><template name="t"><code language="delphi">' +
    '<![CDATA[x]]></code></template></codetemplate>', 'd.xml' ).Language, False, 'a known one, any case' );

  var rTemplate     := CompleteTemplate;
  rTemplate.Language := 'C:\Windows';
  var saProblems    := CodeTemplateProblems( rTemplate, 'x.xml', '', False );
  Assert.AreEqual( 1, Length( saProblems ) );
  Assert.AreEqual( 'Template language "C:\Windows" is not one of Delphi, HTML, XML, SQL, JavaScript, CSS, INI',
    saProblems[ 0 ], False );

end;

procedure TTestCodeTemplateCore.Folder_RefusedBeforeAnyPathRoutine;
begin

  Assert.AreEqual( '', CodeTemplateFolderProblem( ' D:\Templates ' ), False );
  Assert.AreEqual( '', CodeTemplateFolderProblem( '\\server\share\t' ), False );
  Assert.AreEqual( 'Choose a folder for the template', CodeTemplateFolderProblem( '  ' ), False );
  Assert.AreEqual( 'Template folder "Templates" must be a full path, such as C:\Templates',
    CodeTemplateFolderProblem( 'Templates' ), False );
  for var cBad in string( '<>"|?*'#1#31 ) do
    Assert.AreEqual( Format( 'Template folder "D:\a%sb" holds a character no folder name may', [ cBad ] ),
      CodeTemplateFolderProblem( 'D:\a' + cBad + 'b' ), False, 'character ' + IntToStr( Ord( cBad ) ) );
  Assert.AreEqual( 'Template folder "D:\a:b" holds a character no folder name may',
    CodeTemplateFolderProblem( 'D:\a:b' ), False, 'a colon after the drive' );
  var sLong         := 'D:\' + StringOfChar( 'a', 244 );
  Assert.AreEqual( '', CodeTemplateFolderProblem( sLong ), False, '247 characters' );
  Assert.AreEqual( Format( 'Template folder "%sa" is longer than the 247 characters Windows allows a folder',
    [ sLong ] ), CodeTemplateFolderProblem( sLong + 'a' ), False, '248 characters' );

  Assert.WillRaiseWithMessage(
    procedure
    begin
      CheckCodeTemplateFolder( 'D:\a|b' );
    end, ECodeTemplateError, 'Template folder "D:\a|b" holds a character no folder name may' );
  Assert.WillNotRaiseAny(
    procedure
    begin
      CheckCodeTemplateFolder( 'D:\Templates' );
    end );
  Assert.WillRaise(
    procedure
    begin
      CodeTemplateTarget( False, 'C:\Docs', 'Delphi', 'D:\a|b', 'x' );
    end, ECodeTemplateError, 'saving to a refused folder' );
  // A folder Windows takes, with a file name that makes the whole path too long
  Assert.WillRaise(
    procedure
    begin
      CodeTemplateTarget( False, 'C:\Docs', 'Delphi', sLong, 'a-name-long-enough.xml' );
    end, ECodeTemplateError, 'a path longer than Windows allows' );
  Assert.AreEqual( 259, Length( CodeTemplateTarget( False, 'C:\Docs', 'Delphi', sLong, 'abcdefg.xml' ) ),
    'the longest path taken' );

  var saProblems    := CodeTemplateProblems( CompleteTemplate, 'x.xml', 'D:\a*b', True );
  Assert.AreEqual( 1, Length( saProblems ) );
  Assert.AreEqual( 'Template folder "D:\a*b" holds a character no folder name may', saProblems[ 0 ], False );

end;

procedure TTestCodeTemplateCore.Target_InstallOrSave;
begin

  Assert.AreEqual( 'C:\Docs\Embarcadero\Studio\code_templates\Delphi\fors.xml',
    CodeTemplateTarget( True, 'C:\Docs', 'Delphi', 'D:\Mine', 'fors' ), False, 'installed' );
  Assert.AreEqual( 'C:\Docs\Embarcadero\Studio\code_templates\HTML\div.xml',
    CodeTemplateTarget( True, 'C:\Docs', 'HTML', '', ' div.xml ' ), False, 'installed, by its language' );
  Assert.AreEqual( 'D:\Mine\fors.xml', CodeTemplateTarget( False, 'C:\Docs', 'Delphi', ' D:\Mine ', 'fors' ), False,
    'saved' );
  Assert.WillRaise(
    procedure
    begin
      CodeTemplateTarget( False, 'C:\Docs', 'Delphi', 'D:\Mine', '..\..\Windows\evil' );
    end, EArgumentException, 'a folder in the name never becomes a path' );
  Assert.WillRaise(
    procedure
    begin
      CodeTemplateTarget( True, 'C:\Docs', '', 'D:\Mine', 'fors' );
    end, ECodeTemplateError, 'installing needs a language' );

end;

procedure TTestCodeTemplateCore.WriteDecision_NeverOverwritesUnasked;
begin

  const cTarget     = 'C:\Docs\Embarcadero\Studio\code_templates\Delphi\fors.xml';
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, '', False, 0, False, False ) = twdWrite, 'nothing there' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, '', True, 0, False, False ) = twdAskReplace, 'a new template over a file' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, 'D:\Mine\fors.xml', True, 0, False, False ) = twdAskReplace,
    'an edited template installed over another file' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, 'D:\Mine\fors.xml', True, 3, True, False ) = twdAskReplace,
    'dropping agreed to for the edited file says nothing about another' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, UpperCase( cTarget ), True, 0, False, False ) = twdWrite,
    'the edited file itself, any case' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, True, 2, False, False ) = twdAskDrop,
    'the edited file, dropping something' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, True, 2, True, False ) = twdWrite, 'dropping agreed to' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, False, 2, False, False ) = twdAskDrop,
    'the edited file gone meanwhile, still dropping' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, 'D:\Mine\fors.xml', False, 2, False, False ) = twdAskDrop,
    'under a new name, where the loss was not said' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, 'D:\Mine\fors.xml', False, 2, True, False ) = twdWrite,
    'under a new name, dropping agreed to' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, 'D:\Mine\fors.xml', True, 2, False, False ) = twdAskDrop,
    'over another file: the loss first, then the replacing' );

  // The edited file changed on disk since it was read
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, True, 0, False, True ) = twdAskChanged,
    'changed meanwhile' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, True, 2, False, True ) = twdAskDrop, 'the loss first' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, True, 2, True, True ) = twdAskChanged,
    'then the change' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, cTarget, False, 0, False, True ) = twdWrite,
    'gone: nothing to lose' );
  Assert.IsTrue( CodeTemplateWriteDecision( cTarget, 'D:\Mine\fors.xml', False, 0, False, True ) = twdWrite,
    'written elsewhere, the changed file stays' );

end;

procedure TTestCodeTemplateCore.Settings_RoundTripAndRemember;
begin

  var rSettings     := TCodeTemplateWizardSettings.Defaults;
  Assert.AreEqual( '', rSettings.Author, False, 'no author at first' );
  Assert.AreEqual( '', rSettings.Folder, False, 'no folder at first' );

  // What the stored properties write, read back into settings that start from their defaults
  rSettings.Author  := '  Ian Branch ';
  rSettings.Folder  := ' D:\Templates\ ';
  Assert.AreEqual( 'Ian Branch', rSettings.Author, False, 'trimmed' );
  Assert.AreEqual( 'D:\Templates', rSettings.Folder, False, 'trimmed, no trailing separator' );
  var rLoaded       := TCodeTemplateWizardSettings.Defaults;
  rLoaded.Author    := rSettings.Author;
  rLoaded.Folder    := rSettings.Folder;
  Assert.AreEqual( 'Ian Branch', rLoaded.Author, False );
  Assert.AreEqual( 'D:\Templates', rLoaded.Folder, False );
  rLoaded.Folder    := 'C:\';
  Assert.AreEqual( 'C:\', rLoaded.Folder, False, 'a root keeps its separator' );
  rLoaded.Folder    := '\\server\share//';
  Assert.AreEqual( '\\server\share', rLoaded.Folder, False, 'every trailing separator' );

  var bRemember     : Boolean;
  var rNext         := RememberedSettings( rSettings, 'Someone', 'E:\Other', False, False, bRemember );
  Assert.IsTrue( bRemember, 'a new template, saved' );
  Assert.AreEqual( 'Someone', rNext.Author, False );
  Assert.AreEqual( 'E:\Other', rNext.Folder, False );
  rNext             := RememberedSettings( rSettings, 'Someone', 'E:\Other', True, False, bRemember );
  Assert.IsTrue( bRemember, 'a new template, installed' );
  Assert.AreEqual( 'Someone', rNext.Author, False );
  Assert.AreEqual( 'D:\Templates', rNext.Folder, False, 'installing keeps the folder remembered' );
  rNext             := RememberedSettings( rSettings, 'Embarcadero', 'C:\Program Files', False, True, bRemember );
  Assert.IsFalse( bRemember, 'an edited template is never remembered' );
  Assert.AreEqual( 'Ian Branch', rNext.Author, False );
  Assert.AreEqual( 'D:\Templates', rNext.Folder, False );

end;

procedure TTestCodeTemplateCore.Helpers_TokenIndexSummary;
begin

  var rTemplate     := FullTemplate;
  Assert.AreEqual( '$control$', rTemplate.PointToken( 'control' ), False );
  Assert.AreEqual( 1, rTemplate.IndexOfPoint( 'CONTROL' ) );
  Assert.AreEqual( -1, rTemplate.IndexOfPoint( 'nothere' ) );
  var rScript       := TCodeTemplateScript.New( 'Delphi', 'A;'#13#10'B;', [ seEnter, seExit ] );
  Assert.AreEqual( 'Delphi [enter, exit] - A;  B;', rScript.Summary, False );
  Assert.IsTrue( rScript.Stated = [ seEnter, seLeave, seValidate, seExit ], 'a new script states all four' );

end;

procedure TTestCodeTemplateCore.CountScriptsNamingPoints_OnlyRealTokens;

  /// <summary>A script with a text.</summary>
  /// <param name="AText">The text.</param>
  /// <returns>The script.</returns>
  function Script( const AText: string ): TCodeTemplateScript;
  begin
    Result          := TCodeTemplateScript.New( 'Delphi', AText, [ seLeave ] );
  end;

begin

  var rTemplate     := TCodeTemplate.New;
  Assert.AreEqual( 0, CountScriptsNamingPoints( rTemplate ), 'no scripts' );
  rTemplate.Points  := [ TCodeTemplatePoint.New( 'index', '', '', True, False ) ];
  rTemplate.Scripts := [ Script( 'InvokeCodeCompletion;' ), Script( 'x := a|b or |other|;' ), Script( '$index$' ) ];
  Assert.AreEqual( 0, CountScriptsNamingPoints( rTemplate ), 'no point named' );
  rTemplate.Scripts := rTemplate.Scripts + [ Script( 'DeclareVariable(|INDEX|); DeclareVariable(|index|);' ),
    Script( '|selected|' ) ];
  Assert.AreEqual( 2, CountScriptsNamingPoints( rTemplate ), 'each script once' );
  rTemplate.Points[ 0 ].Scripts := [ Script( 'DeclareVariable(|index|);' ) ];
  Assert.AreEqual( 3, CountScriptsNamingPoints( rTemplate ), 'a point''s own script too' );

end;

procedure TTestCodeTemplateCore.DetailsProblems_OnlyThatPages;
begin

  var rTemplate     := CompleteTemplate;
  rTemplate.Code    := '';
  rTemplate.Language := '';
  Assert.AreEqual( 0, Length( CodeTemplateDetailsProblems( rTemplate, 'x.xml', FFolder, True ) ), 'code page only' );
  Assert.AreEqual( 2, Length( CodeTemplateProblems( rTemplate, 'x.xml', FFolder, True ) ) );
  rTemplate.Name    := '';
  var saDetails     := CodeTemplateDetailsProblems( rTemplate, 'x.xml', FFolder, True );
  Assert.AreEqual( 1, Length( saDetails ) );
  Assert.AreEqual( saDetails[ 0 ], CodeTemplateProblems( rTemplate, 'x.xml', FFolder, True )[ 0 ], False );

end;

procedure TTestCodeTemplateCore.ChangeDelimiter_RewritesOnlyTokens;
begin

  var sCode         : string;
  var sProblem      : string;
  // Declared and built-in tokens follow, any case as written; a | in a string and an undeclared |foo| do not
  Assert.IsTrue( ChangeDelimiter( '|X| := ''|'' or |foo|;|*||end|', '|', '$', [ 'x' ], sCode, sProblem ), sProblem );
  Assert.AreEqual( '$X$ := ''|'' or |foo|;$*$$end$', sCode, False );
  Assert.AreEqual( '', sProblem, False );
  Assert.IsTrue( ChangeDelimiter( '|selected|', '|', '%%', [ ], sCode, sProblem ), sProblem );
  Assert.AreEqual( '%%selected%%', sCode, False, 'a longer delimiter' );
  // One name beginning another; and a point with no name makes no token of a doubled delimiter
  Assert.IsTrue( ChangeDelimiter( '|a||ab|', '|', '$', [ 'a', 'ab' ], sCode, sProblem ), sProblem );
  Assert.AreEqual( '$a$$ab$', sCode, False );
  Assert.IsTrue( ChangeDelimiter( 'a||b', '|', '$', [ '' ], sCode, sProblem ), sProblem );
  Assert.AreEqual( 'a||b', sCode, False, 'a || is code, not an unnamed point' );
  // Already in the code outside a token: refused, the code given back as it was
  Assert.IsFalse( ChangeDelimiter( '|x| := ''$'';', '|', '$', [ 'x' ], sCode, sProblem ) );
  Assert.AreEqual( '|x| := ''$'';', sCode, False );
  Assert.AreEqual( 'The code already holds $ outside its points, where the IDE would take it for a point', sProblem,
    False );
  // Text either side of a token does not join up into the new delimiter
  Assert.IsTrue( ChangeDelimiter( 'a$|x|$b', '|', '$$', [ 'x' ], sCode, sProblem ), sProblem );
  Assert.AreEqual( 'a$$$x$$$b', sCode, False );
  Assert.IsFalse( ChangeDelimiter( '|x|', '|', '', [ 'x' ], sCode, sProblem ) );
  Assert.AreEqual( 'A template needs a delimiter', sProblem, False );
  Assert.IsTrue( ChangeDelimiter( 'a|b', '|', '|', [ 'x' ], sCode, sProblem ), 'unchanged' );
  Assert.AreEqual( 'a|b', sCode, False );

end;

procedure TTestCodeTemplateCore.Parse_ListsWhatASaveWouldLose;
begin

  var saDropped     : TArray<string>;
  var rRead         := ParseCodeTemplate(
    '<?xml version="1.0"?><?one a?><codetemplate version="2.5"><?two b?>stray' +
    '<template name="t" surround="1"><description lang="en">d</description>' +
    '<point name="p" editable="yes"><text>a</text><text>b</text><hint>h</hint><hint>i</hint>loose</point>' +
    '<script language="Delphi" onenter="on">A;</script>' +
    '<code language="Delphi" delimiter="|"><![CDATA[|p|]]></code></template></codetemplate>', 'x.xml', saDropped );
  Assert.AreEqual(
    'a processing instruction outside <codetemplate> / the version "2.5" of <codetemplate> ( 1.0.0 is written ) / ' +
    'a processing instruction in <codetemplate> / text in <codetemplate> / ' +
    'the value "1" of the attribute surround of <template>, neither true nor false ( read as false ) / ' +
    'the attribute lang of <description> / text in <point> / ' +
    'the value "yes" of the attribute editable of <point>, neither true nor false ( read as true ) / ' +
    'a second <text> in <point> / a second <hint> in <point> / ' +
    'the value "on" of the attribute onenter of <script>, neither true nor false ( read as false )',
    string.Join( ' / ', saDropped ), False );
  Assert.AreEqual( 'a', rRead.Points[ 0 ].Text, False, 'the first text is kept' );
  Assert.AreEqual( 'h', rRead.Points[ 0 ].Hint, False, 'the first hint is kept' );
  Assert.IsTrue( rRead.Points[ 0 ].Editable, 'as without the attribute' );

  ParseCodeTemplate( '<!DOCTYPE codetemplate><codetemplate version="1.0.0"><template name="t"><code language="Delphi">x</code>' +
    '</template></codetemplate>', 'd.xml', saDropped );
  Assert.AreEqual( 'the document type', string.Join( ' / ', saDropped ), False );

  // What the IDE's own files have is not listed: false said outright, any case, and no version at all
  rRead             := ParseCodeTemplate( '<?xml version="1.0" encoding="utf-8" ?><codetemplate>'#13#10 +
    '<template name="t" surround="True"><point name="p" editable="FALSE"><text>a</text></point>' +
    '<code language="Delphi"><![CDATA[x]]></code></template></codetemplate>', 'y.xml', saDropped );
  Assert.AreEqual( 0, Length( saDropped ), string.Join( ' / ', saDropped ) );
  Assert.IsTrue( rRead.Surround and not rRead.Points[ 0 ].Editable );

end;

procedure TTestCodeTemplateCore.Load_UndecodableFileIsNamed;
begin

  var sAnsi         := TPath.Combine( FFolder, 'ansi.xml' );
  var naBytes       := TEncoding.UTF8.GetBytes( CodeTemplateToXml( CompleteTemplate ).Replace( '</author>', '#</author>' ) );
  naBytes[ Pos( '#</author>', TEncoding.UTF8.GetString( naBytes ) ) - 1 ] := $E9; // an accented letter in ANSI
  TFile.WriteAllBytes( sAnsi, naBytes );
  Assert.StartsWith( 'ansi.xml cannot be read as XML (', CodeTemplateErrorOf(
    procedure
    begin
      LoadCodeTemplate( sAnsi );
    end ), False );

  var sUnknown      := TPath.Combine( FFolder, 'unknown.xml' );
  TFile.WriteAllText( sUnknown, CodeTemplateToXml( CompleteTemplate ).Replace( 'utf-8', 'no-such-encoding' ) );
  Assert.StartsWith( 'unknown.xml cannot be read as XML (', CodeTemplateErrorOf(
    procedure
    begin
      LoadCodeTemplate( sUnknown );
    end ), False );

end;

procedure TTestCodeTemplateCore.Parse_ListsWhatIsDropped;
begin

  var saDropped     : TArray<string>;
  var rRead         := ParseCodeTemplate(
    '<?xml version="1.0"?><!-- top --><codetemplate version="1.0.0" extra="1"><!-- in root -->' +
    '<template name="t" invoke="sometimes" colour="red"><description>d</description><author>a</author>' +
    '<point name="p" weight="2"><text>x</text><note>n</note></point>' +
    '<script language="Delphi" onenter="true" when="now">A;</script>' +
    '<code language="Delphi" delimiter="|" tabs="2"><!-- in code --><![CDATA[|p|]]></code></template>' +
    '<template name="second"><code><![CDATA[y]]></code></template><other/></codetemplate>', 'x.xml', saDropped );
  Assert.AreEqual(
    'a comment outside <codetemplate> / the attribute extra of <codetemplate> / a comment in <codetemplate> / ' +
    'a second <template> / the element <other> in <codetemplate> / the attribute colour of <template> / ' +
    'the attribute weight of <point> / the element <note> in <point> / the attribute when of <script> / ' +
    'the attribute tabs of <code> / a comment in <code>', string.Join( ' / ', saDropped ), False );
  Assert.AreEqual( 't', rRead.Name, False, 'the first template is the one read' );
  Assert.IsTrue( rRead.Invoke = ctiAsRead, 'an unknown invoke is kept' );
  Assert.AreEqual( 'sometimes', rRead.InvokeAsRead, False );
  Assert.Contains( CodeTemplateToXml( rRead ), ' invoke="sometimes">', False );
  // No invoke at all: none is written back
  rRead             := ParseCodeTemplate( '<codetemplate><template name="t"><code><![CDATA[x]]></code></template>' +
    '</codetemplate>', 'y.xml', saDropped );
  Assert.AreEqual( 0, Length( saDropped ), string.Join( ' / ', saDropped ) );
  Assert.IsTrue( rRead.Invoke = ctiAsRead, 'a missing invoke is kept missing' );
  Assert.AreEqual( '', rRead.InvokeAsRead, False );
  Assert.DoesNotContain( CodeTemplateToXml( rRead ), 'invoke=' );
  // A known invoke, any case
  // Without CDATA the first line's indentation is the code's too
  rRead             := ParseCodeTemplate( '<codetemplate><template name="t"><code>'#13#10' '#13#10'  if a then'#13#10'    b;'#13#10 +
    '  </code></template></codetemplate>', 'p.xml', saDropped );
  Assert.AreEqual( '  if a then'#13#10'    b;', rRead.Code );
  rRead             := ParseCodeTemplate( '<codetemplate><template name="t"><code>  x </code></template></codetemplate>', 'q.xml',
    saDropped );
  Assert.AreEqual( '  x', rRead.Code );
  Assert.IsTrue( ParseCodeTemplate( '<codetemplate><template name="t" invoke="AUTO"><code/></template></codetemplate>',
    'z.xml' ).Invoke = ctiAuto, 'AUTO' );
  // A second description, author or code, and text beside the code's CDATA, would be lost: listed, the first kept
  rRead             := ParseCodeTemplate( '<codetemplate><template name="t" invoke="auto"><description>one</description>' +
    '<description>two</description><author>a</author><author>b</author><code><![CDATA[x]]> stray </code>' +
    '<code><![CDATA[y]]></code></template></codetemplate>', 'w.xml', saDropped );
  Assert.AreEqual( 'a second <description> in <template> / a second <author> in <template> / ' +
    'text outside the CDATA in <code> / a second <code> in <template>', string.Join( ' / ', saDropped ), False );
  Assert.AreEqual( 'one', rRead.Description, False, 'the first description' );
  Assert.AreEqual( 'a', rRead.Author, False, 'the first author' );
  Assert.AreEqual( 'x', rRead.Code, False, 'the first code, its CDATA alone' );
  // Layout around the CDATA is not text that is lost
  ParseCodeTemplate( '<codetemplate><template name="t" invoke="auto"><code>'#13#10#9'<![CDATA[x]]>'#13#10#9'</code>' +
    '</template></codetemplate>', 'v.xml', saDropped );
  Assert.AreEqual( 0, Length( saDropped ), string.Join( ' / ', saDropped ) );
  // The wizard's own file drops nothing
  ParseCodeTemplate( CodeTemplateToXml( FullTemplate ), 'full.xml', saDropped );
  Assert.AreEqual( 0, Length( saDropped ), string.Join( ' / ', saDropped ) );

end;

procedure TTestCodeTemplateCore.RoundTrip_UntrimmedTextAndAttributeEscapes;
begin

  var rWritten      := CompleteTemplate;
  rWritten.Name     := 'a'#9'b';
  rWritten.Delimiter := #9;
  rWritten.Context  := 'x'#13#10'y';
  rWritten.Code     := #9'p'#9' := 1;';
  var rPoint        := TCodeTemplatePoint.New( 'p', '  I  ', #13#10'  the hint'#13#10, True, False );
  rPoint.Scripts    := [ TCodeTemplateScript.New( 'Delphi', '  A;'#13#10, [ seEnter ] ) ];
  rWritten.Points   := [ rPoint ];
  rWritten.Scripts  := [ TCodeTemplateScript.New( 'Delphi', #13#10'  B; ', [ seExit ] ) ];
  var sXml          := CodeTemplateToXml( rWritten );
  Assert.Contains( sXml, ' delimiter="&#9;"', False );
  Assert.Contains( sXml, ' name="a&#9;b"', False );
  Assert.Contains( sXml, ' context="x&#13;&#10;y"', False );
  var rRead         := ParseCodeTemplate( sXml, 'test' );
  Assert.AreEqual( #9, rRead.Delimiter, False, 'a tab delimiter' );
  Assert.AreEqual( 'a'#9'b', rRead.Name, False );
  Assert.AreEqual( 'x'#13#10'y', rRead.Context, False );
  Assert.AreEqual( '  I  ', rRead.Points[ 0 ].Text, False );
  Assert.AreEqual( #13#10'  the hint'#13#10, rRead.Points[ 0 ].Hint, False );
  Assert.AreEqual( '  A;'#13#10, rRead.Points[ 0 ].Scripts[ 0 ].Text, False );
  Assert.AreEqual( #13#10'  B; ', rRead.Scripts[ 0 ].Text, False );
  Assert.IsTrue( SameCodeTemplate( rWritten, rRead ), 'the whole template' );

end;

{ TTestCodeTemplatePoints }

procedure TTestCodeTemplatePoints.NewPoint_AcceptsFreshRefusesEachProblem;
begin

  var rTemplate     := TCodeTemplate.New;
  rTemplate.Delimiter := '|';
  rTemplate.Points  := [ TCodeTemplatePoint.New( 'ClassName', 'TFoo', 'The class', True, True ) ];
  Assert.AreEqual( '', NewPointProblem( rTemplate, 'Value' ), False, 'fresh' );
  Assert.AreEqual( '', NewPointProblem( rTemplate, '  Value  ' ), False, 'trimmed' );
  Assert.AreEqual( 'A point needs a name.', NewPointProblem( rTemplate, '' ), False );
  Assert.AreEqual( 'A point needs a name.', NewPointProblem( rTemplate, '   ' ), False );
  Assert.AreEqual( 'A point''s name cannot hold the delimiter |.', NewPointProblem( rTemplate, 'a|b' ), False );
  Assert.AreEqual( 'end is one of the points every template has.', NewPointProblem( rTemplate, ' end ' ), False );
  Assert.AreEqual( 'END is one of the points every template has.', NewPointProblem( rTemplate, 'END' ), False );
  Assert.AreEqual( '* is one of the points every template has.', NewPointProblem( rTemplate, '*' ), False );
  Assert.AreEqual( 'Selected is one of the points every template has.', NewPointProblem( rTemplate, 'Selected' ),
    False );
  Assert.AreEqual( 'The template already has a point named classname.', NewPointProblem( rTemplate, 'classname' ),
    False );
  // A name merely starting like a built-in or a declared point is fresh
  Assert.AreEqual( '', NewPointProblem( rTemplate, 'ending' ), False );
  Assert.AreEqual( '', NewPointProblem( rTemplate, 'ClassNames' ), False );

end;

procedure TTestCodeTemplatePoints.NewPoint_ChecksInOrder;
begin

  var rTemplate     := TCodeTemplate.New;
  rTemplate.Delimiter := 'e';
  Assert.AreEqual( 'A point''s name cannot hold the delimiter e.', NewPointProblem( rTemplate, 'end' ), False,
    'delimiter before built in' );
  rTemplate.Delimiter := '$';
  rTemplate.Points  := [ TCodeTemplatePoint.New( 'selected', '', '', True, False ) ];
  Assert.AreEqual( 'selected is one of the points every template has.', NewPointProblem( rTemplate, 'selected' ),
    False, 'built in before declared' );

end;

procedure TTestCodeTemplatePoints.WithPoint_OneDefault;
begin

  var raPoints      := WithPoint( nil, TCodeTemplatePoint.New( 'a', '', '', True, True ) );
  raPoints          := WithPoint( raPoints, TCodeTemplatePoint.New( 'b', '', '', True, False ) );
  Assert.IsTrue( raPoints[ 0 ].IsDefault, 'a plain point leaves it' );
  raPoints          := WithPoint( raPoints, TCodeTemplatePoint.New( 'c', '', '', True, True ) );
  Assert.AreEqual( 3, Integer( Length( raPoints ) ) );
  Assert.IsFalse( raPoints[ 0 ].IsDefault, 'taken over' );
  Assert.IsFalse( raPoints[ 1 ].IsDefault );
  Assert.IsTrue( raPoints[ 2 ].IsDefault );
  Assert.AreEqual( 'c', raPoints[ 2 ].Name );

end;

initialization
  TDUnitX.RegisterTestFixture( TTestCodeTemplateCore );
  TDUnitX.RegisterTestFixture( TTestCodeTemplatePoints );

end.
