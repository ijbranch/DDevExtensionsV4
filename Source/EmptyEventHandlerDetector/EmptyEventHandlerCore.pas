{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2026 Ian Branch                                                        *}
{*                                                                            *}
{******************************************************************************}

unit EmptyEventHandlerCore;

/// <summary>
/// The Empty Event Handler Detector's source analysis, kept apart from the IDE plug-in so that the
/// unit tests can link it ( the plug-in unit needs ToolsAPI ).
/// </summary>

{$I ..\DelphiExtension.inc}

interface

type
  /// <summary>Description of one empty event handler discovered during analysis.</summary>
  TEmptyHandlerInfo = record
    /// <summary>Bare unit name (without extension).</summary>
    UnitName: string;
    /// <summary>Method name as written in the source.</summary>
    MethodName: string;
    /// <summary>Owning class name (or empty for unit-scope routines).</summary>
    ClassName: string;
    /// <summary>One-based line number of the method declaration.</summary>
    LineNumber: Integer;
    /// <summary>Absolute path of the source file.</summary>
    FileName: string;
  end;

  /// <summary>Finds the event handlers in a unit whose body holds no statement.</summary>
  TEmptyHandlerAnalyzer = class
  public
    /// <summary>
    /// Finds the event handlers of a unit whose body holds no statement, comment or directive.  A method the form
    /// assigns to an event is judged by that event; any other must be named after one (<c>Button1Click</c>) and take
    /// a <c>Sender</c>.  Only events whose empty handler does nothing count, so an <c>OnExecute</c> or an
    /// <c>OnUpdate</c> is never reported.  Nor is a virtual, dynamic, override or message method, or, when no form
    /// assigns it, a method of a class that lists an interface or of a form that descends from another one.
    /// </summary>
    /// <param name="Source">UTF-8 source text.</param>
    /// <param name="FileName">Absolute path of the source file (used for report metadata).</param>
    /// <param name="FormText">The unit's form as text; empty when it has none.</param>
    /// <returns>Array of <see cref="TEmptyHandlerInfo"/> values; empty when none are found.</returns>
    class function AnalyzeUnit( const Source: UTF8String; const FileName: string;
      const FormText: string = '' ): TArray<TEmptyHandlerInfo>; static;
    /// <summary>
    /// The methods a form may take from another unit: a form that descends from another one, or holds a frame, can assign
    /// events to methods of that one, which its unit does not show.
    /// </summary>
    /// <param name="FormText">A form of the project as text.</param>
    /// <returns>The names of all methods it assigns, in upper case; empty for a form that stands alone.</returns>
    class function BorrowedHandlers( const FormText: string ): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections, DelphiLexer;

const
  /// <summary>
  /// Events whose empty handler does nothing, without their On.  Left out on purpose: Execute and Update ( an action
  /// with an empty one stays enabled ), Select ( a combo box with one no longer calls OnChange ), DragOver ( with one
  /// the control accepts everything ), GetText ( the field shows nothing ), Exception ( the error is swallowed ).  Of the
  /// events that end in one of these, <see cref="HasEffectByBeingThere"/> knows those that count.
  /// </summary>
  cIdleEvents       : array[ 0..26 ] of string = ( 'Click', 'Change', 'Create', 'Destroy', 'Show', 'Hide', 'Close', 'CloseQuery',
    'Activate', 'Enter', 'Exit', 'KeyDown', 'KeyUp', 'KeyPress', 'MouseDown', 'MouseUp', 'MouseMove',
    'MouseLeave', 'Timer', 'Paint', 'Resize', 'Scroll', 'Validate', 'Notify', 'Popup', 'DropDown', 'CloseUp' );

/// <summary>Tells whether a component behaves otherwise as soon as an event has a handler, although other events that end
/// alike do nothing: a DB grid with an <c>OnEditButtonClick</c> does not open its own editor, and a file dialog with an
/// <c>OnShow</c> or <c>OnClose</c> is the old Windows one ( <c>TOpenDialog.DoExecute</c> ).  A list view takes an
/// <c>OnDataStateChange</c> as the answer that the change was dealt with.</summary>
/// <param name="Name">The event's name, or that of a method no form assigns.</param>
/// <param name="ComponentClass">The component's class; empty for a method, whose name starts with the component's.</param>
/// <returns>True when an empty handler has an effect.</returns>
function HasEffectByBeingThere( const Name, ComponentClass: string ): Boolean;
const
  cNumberChars: array[ 0..10 ] of Char = '0123456789_';
begin
  if Name.EndsWith( 'EditButtonClick', True ) or Name.EndsWith( 'DataStateChange', True ) then
    Exit( True );
  Result            := False;
  for var sEvent in TArray<string>.Create( 'Show', 'Close' ) do
    if Name.EndsWith( sEvent, True ) then
    begin
      var sComponent := ComponentClass;
      if sComponent = '' then // OpenDialog1Show
        sComponent  := Name.Substring( 0, Name.Length - sEvent.Length ).TrimRight( cNumberChars );
      Result        := Result or sComponent.EndsWith( 'Dialog', True );
    end;
end;

/// <summary>Tells whether a name ends in an event of <c>cIdleEvents</c>.</summary>
/// <param name="Name">A method's name, or an event's.</param>
/// <returns>True when an empty handler of that event does nothing.</returns>
function EndsInIdleEvent( const Name: string ): Boolean;
begin
  Result            := False;
  for var sEvent in cIdleEvents do
    if Name.EndsWith( sEvent, True ) then
      Exit( True );
end;

/// <summary>Reads the next token that is no comment and no directive.</summary>
/// <param name="Lexer">The lexer.</param>
/// <param name="Token">Receives the token; nil at the end.</param>
/// <returns>False at the end of the text.</returns>
function NextCode( Lexer: TDelphiLexer; out Token: TToken ): Boolean;
begin
  repeat
    Result          := Lexer.NextToken( Token );
  until not Result or ( Token.Kind not in [ tkComment, tkDirective ] );
  if not Result then
    Token           := nil;
end;

/// <summary>Skips type parameters or arguments: from their <c>&lt;</c> to the matching <c>&gt;</c>.</summary>
/// <param name="Lexer">The lexer.</param>
/// <param name="Token">The <c>&lt;</c>; receives the token after the <c>&gt;</c>, nil at the end.</param>
procedure SkipTypeArguments( Lexer: TDelphiLexer; var Token: TToken );
begin
  var iDepth        := 0;
  repeat
    if Token.Kind = tkLessThan then
      Inc( iDepth )
    else if Token.Kind = tkGreaterThan then
      Dec( iDepth );
  until not NextCode( Lexer, Token ) or ( iDepth <= 0 );
end;

/// <summary>
/// Collects what the class declarations of a unit say about its methods.  By last name only, whatever class or $IFDEF
/// branch it stands in: two of one name leave a handler unreported, never one reported that must stay.
/// </summary>
/// <param name="Source">UTF-8 source text.</param>
/// <param name="Virtuals">Receives the name of each virtual, dynamic, override or message method.</param>
/// <param name="Implementers">Receives the name of each class with more than one name in its ancestor list.</param>
procedure CollectDeclarations( const Source: UTF8String; Virtuals, Implementers: TStrings );
var
  Token             : TToken;
begin
  var oLexer        := TDelphiLexer.Create( '', Source );
  try
    var sName       := ''; // the last name that starts a declaration
    var bNameLast   := False; // it is the token before this one
    var bParameters := False; // between its type parameters and its "="
    var sMethod     := '';
    var ePrevious   := tkSemicolon;
    var bMore       := NextCode( oLexer, Token );
    while bMore do
    begin
      var eKind     := Token.Kind;
      case eKind of // only these change what is being declared
        tkLessThan:
          bParameters := bParameters or bNameLast;
        tkEqual:
          bParameters := False;
        tkI_class:
          if ePrevious in [ tkEqual, tkI_packed ] then
          begin
            NextCode( oLexer, Token );
            while ( Token <> nil ) and ( Token.Kind in [ tkI_abstract, tkI_sealed ] ) do
              NextCode( oLexer, Token );
            while ( Token <> nil ) and ( Token.Kind = tkLParan ) do // twice when an $IFDEF has two lists
            begin
              while NextCode( oLexer, Token ) and ( Token.Kind <> tkRParan ) do
              begin
                if Token.Kind = tkLessThan then
                  SkipTypeArguments( oLexer, Token );
                if ( Token = nil ) or ( Token.Kind = tkRParan ) then
                  Break;
                if Token.Kind = tkComma then
                  Implementers.Add( sName );
              end;
              NextCode( oLexer, Token );
            end;
            sMethod := '';
            ePrevious := tkSemicolon; // what follows the heading starts a declaration
            bNameLast := False;
            bMore   := Token <> nil;
            Continue;
          end;
        tkI_end, tkI_private, tkI_protected, tkI_public, tkI_published, tkI_property, tkI_var, tkI_const, tkI_type:
          sMethod   := '';
        tkI_virtual, tkI_dynamic, tkI_override, tkI_message:
          if ( sMethod <> '' ) and ( ePrevious = tkSemicolon ) then
            Virtuals.Add( sMethod );
      end;

      bNameLast     := False;
      if Token.Kind >= tkIdent then
      begin
        if ePrevious in [ tkI_procedure, tkI_function, tkI_constructor, tkI_destructor ] then
          sMethod   := string( Token.Value )
        else if not bParameters and ( ePrevious in [ tkSemicolon, tkI_type, tkRBracket, tkI_private, tkI_protected, tkI_public,
          tkI_published ] ) then
        begin
          sName     := string( Token.Value );
          bNameLast := True;
        end;
      end;
      ePrevious     := eKind;
      bMore         := NextCode( oLexer, Token );
    end;
  finally
    oLexer.Free;
  end;
end;

/// <summary>
/// Collects the methods a form assigns to events.
/// </summary>
/// <param name="FormText">The form as text.</param>
/// <param name="Handlers">Receives each method in upper case, and True when an empty handler of every event it is
/// assigned to does nothing.</param>
/// <param name="Descends">Receives True when the form descends from another one: that one's form file may assign events to
/// methods of this class too.</param>
/// <param name="HoldsFrame">Receives True when the form holds a frame.</param>
/// <returns>The class of the form in upper case; empty when the text names none.</returns>
function CollectFormHandlers( const FormText: string; Handlers: TDictionary<string, Boolean>;
  out Descends, HoldsFrame: Boolean ): string;
begin
  Result            := '';
  Descends          := False;
  HoldsFrame        := False;
  var bReplaces     := False; // in an inherited component or a frame: a handler here replaces the ancestor's
  var bAction       := False; // in a component with an action: its OnClick runs in place of the action
  var sClass        := ''; // of the component
  for var sText in FormText.Split( [ #10 ] ) do
  begin
    var sLine       := sText.Trim;
    // object Form1: TForm1
    var bInline     := sLine.StartsWith( 'inline ', True );
    HoldsFrame      := HoldsFrame or bInline;
    var bInherited  := bInline or sLine.StartsWith( 'inherited ', True );
    if bInherited or sLine.StartsWith( 'object ', True ) then
    begin
      sClass        := UpperCase( sLine.Substring( sLine.IndexOf( ':' ) + 1 ).Trim );
      if sClass.IndexOf( ' ' ) > 0 then // inherited Form1: TForm1 [0]
        sClass      := sClass.Substring( 0, sClass.IndexOf( ' ' ) );
      if Result = '' then
      begin
        Result      := sClass;
        Descends    := bInherited;
        sClass      := 'TFORM'; // whatever its name: a TAboutDialog is no file dialog
      end;
      bReplaces     := bInherited;
      bAction       := False;
      Continue;
    end;

    var iEqual      := sLine.IndexOf( ' = ' );
    if iEqual < 0 then
      Continue;
    var sEvent      := sLine.Substring( 0, iEqual );
    bAction         := bAction or SameText( sEvent, 'Action' );
    var sMethod     := UpperCase( sLine.Substring( iEqual + 3 ).Trim );
    sEvent          := sEvent.Substring( sEvent.LastIndexOf( '.' ) + 1 );
    // A data set's events are BeforePost, AfterScroll, ...
    var bBeforeOrAfter := sEvent.StartsWith( 'Before' ) or sEvent.StartsWith( 'After' );
    if not ( bBeforeOrAfter or sEvent.StartsWith( 'On' ) ) or not IsValidIdent( sMethod ) then
      Continue;

    var bIdle: Boolean;
    if not Handlers.TryGetValue( sMethod, bIdle ) then
      bIdle         := True;
    Handlers.AddOrSetValue( sMethod, bIdle and not bReplaces and not ( bAction and SameText( sEvent, 'OnClick' ) ) and
      ( bBeforeOrAfter or EndsInIdleEvent( sEvent ) and not HasEffectByBeingThere( sEvent, sClass ) ) );
  end;
end;

class function TEmptyHandlerAnalyzer.BorrowedHandlers( const FormText: string ): TArray<string>;
var
  bDescends, bHoldsFrame: Boolean;
begin
  Result            := nil;
  var oHandlers     := TDictionary<string, Boolean>.Create;
  try
    CollectFormHandlers( FormText, oHandlers, bDescends, bHoldsFrame );
    if bDescends or bHoldsFrame then
      Result        := oHandlers.Keys.ToArray;
  finally
    oHandlers.Free;
  end;
end;

class function TEmptyHandlerAnalyzer.AnalyzeUnit( const Source: UTF8String; const FileName: string;
  const FormText: string ): TArray<TEmptyHandlerInfo>;
var
  Token             : TToken;
begin
  var oResults      := TList<TEmptyHandlerInfo>.Create;
  var oVirtuals     := TStringList.Create( dupIgnore, True, False );
  var oImplementers := TStringList.Create( dupIgnore, True, False );
  var oHandlers     := TDictionary<string, Boolean>.Create;
  var oBodies       := TDictionary<string, Integer>.Create; // how many bodies a method has: one for each $IFDEF branch
  var oLexer        := TDelphiLexer.Create( '', Source );
  try
    CollectDeclarations( Source, oVirtuals, oImplementers );
    var bDescends, bHoldsFrame: Boolean;
    var sFormClass  := CollectFormHandlers( FormText, oHandlers, bDescends, bHoldsFrame );

    var bMore       := NextCode( oLexer, Token );
    while bMore and ( Token.Kind <> tkI_implementation ) do
      bMore         := NextCode( oLexer, Token );

    while bMore do
    begin
      if Token.Kind not in [ tkI_procedure, tkI_function ] then
      begin
        bMore       := NextCode( oLexer, Token );
        Continue;
      end;

      // The line of the keyword, so that opening it lands on the heading also when the name is on the next line
      var rInfo     := Default( TEmptyHandlerInfo );
      rInfo.UnitName := ChangeFileExt( ExtractFileName( FileName ), '' );
      rInfo.FileName := FileName;
      rInfo.LineNumber := Token.Line + 1;

      // TOuter.TInner<T>.Method
      bMore         := NextCode( oLexer, Token );
      while bMore and ( Token.Kind >= tkIdent ) do
      begin
        if rInfo.MethodName <> '' then
          rInfo.ClassName := rInfo.ClassName + '.' + rInfo.MethodName;
        rInfo.MethodName := string( Token.Value );
        bMore       := NextCode( oLexer, Token );
        if bMore and ( Token.Kind = tkLessThan ) then
        begin
          SkipTypeArguments( oLexer, Token );
          bMore     := Token <> nil;
        end;
        if not bMore or ( Token.Kind <> tkQualifier ) then
          Break;
        bMore       := NextCode( oLexer, Token );
      end;
      rInfo.ClassName := rInfo.ClassName.Substring( 1 );

      // To the body's begin.  Another heading, or an end, means this one has none here: a forward declaration, a
      // method in a class declaration, an assembler routine.  A directive on the way may choose between two bodies
      var bSender   := False;
      var bDirective := False;
      while bMore and ( Token.Kind not in [ tkI_begin, tkI_end, tkI_procedure, tkI_function, tkI_constructor,
        tkI_destructor, tkI_initialization, tkI_finalization ] ) do
      begin
        bSender     := bSender or ( ( Token.Kind >= tkIdent ) and SameText( string( Token.Value ), 'Sender' ) );
        bDirective  := bDirective or ( Token.Kind = tkDirective );
        bMore       := oLexer.NextToken( Token );
      end;
      if not bMore or ( Token.Kind <> tkI_begin ) then
        Continue;
      var sKey      := UpperCase( rInfo.ClassName + '.' + rInfo.MethodName );
      var iBodies   := 0;
      oBodies.TryGetValue( sKey, iBodies );
      oBodies.AddOrSetValue( sKey, iBodies + 1 );

      // Empty when nothing but begin, end and semicolons comes before its end.  A comment ( "nothing to do" ) or a
      // directive ( {$I ...} ) shows the handler is there on purpose, so it counts as content
      var iDepth    := 1;
      while oLexer.NextToken( Token ) and ( iDepth > 0 ) and ( Token.Kind in [ tkI_begin, tkI_end, tkSemicolon ] ) do
        if Token.Kind = tkI_begin then
          Inc( iDepth )
        else if Token.Kind = tkI_end then
          Dec( iDepth );
      bMore         := Token <> nil;
      if ( iDepth > 0 ) or bDirective then
        Continue;

      if oVirtuals.IndexOf( rInfo.MethodName ) >= 0 then
        Continue;
      var bIdle     := False;
      var bOfForm   := ( sFormClass <> '' ) and SameText( rInfo.ClassName, sFormClass );
      if not ( bOfForm and oHandlers.TryGetValue( UpperCase( rInfo.MethodName ), bIdle ) ) then
        bIdle       := bSender and EndsInIdleEvent( rInfo.MethodName ) and not HasEffectByBeingThere( rInfo.MethodName, '' ) and
          not ( bOfForm and bDescends ) and
          ( oImplementers.IndexOf( rInfo.ClassName.Substring( rInfo.ClassName.LastIndexOf( '.' ) + 1 ) ) < 0 );
      if bIdle then
        oResults.Add( rInfo );
    end;

    for var i := oResults.Count - 1 downto 0 do
      if oBodies[ UpperCase( oResults[ i ].ClassName + '.' + oResults[ i ].MethodName ) ] > 1 then
        oResults.Delete( i );
    Result          := oResults.ToArray;
  finally
    oLexer.Free;
    oBodies.Free;
    oHandlers.Free;
    oImplementers.Free;
    oVirtuals.Free;
    oResults.Free;
  end;
end;

end.
