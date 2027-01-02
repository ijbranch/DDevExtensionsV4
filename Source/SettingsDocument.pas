{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

/// <summary>
/// The one settings file every DDevExtensions feature shares, and the streaming of a feature's published properties to
/// and from its node.  Free of ToolsAPI, so the test suite can link it; <c>PluginConfig</c> binds it to the IDE.
/// </summary>
unit SettingsDocument;

interface

uses
  System.Variants, System.SysUtils, System.Classes, System.TypInfo, SimpleXmlIntf, SimpleXmlImport, PluginConfigCore;

type
  /// <summary>
  /// Singleton XML document holding the merged settings of every DDevExtensions
  /// plug-in. Loaded on first access via <c>PluginConfig.Configuration</c>.
  /// </summary>
  TConfiguration = class( TObject )
  private
    /// <summary>True when in-memory state differs from disk; triggers a save on <see cref="EndUpdate"/>.</summary>
    FModified: Boolean;
    /// <summary>Path of the on-disk XML file.</summary>
    FFilename: string;
    /// <summary>Nesting counter for <see cref="BeginUpdate"/>/<see cref="EndUpdate"/>.</summary>
    FUpdateLock: Integer;
    /// <summary>The underlying XML document.</summary>
    FXml: IXmlDocument;
    /// <summary>
    /// True when the settings file could not be read and could not be moved aside either: saving would then
    /// overwrite the user's only copy, so <see cref="Save"/> does nothing for the rest of the session.
    /// </summary>
    FSaveBlocked: Boolean;
    /// <summary>
    /// Names of the root's children changed in this session since its last save ( sorted, no duplicates, case
    /// ignored ).  <see cref="Save"/> writes these from this IDE's document and every other child from the file on
    /// disk, so the other-bitness IDE's changes are not reverted.
    /// </summary>
    FChangedNodes: TStringList;
    /// <summary>True while a note of this IDE's own failed save is there ( <see cref="NoteUnsavedChanges"/> ).</summary>
    FUnsavedNoted: Boolean;
    /// <summary>True from <see cref="KeepProblemsForNextStart"/> on.</summary>
    FKeepProblems: Boolean;
    /// <summary>
    /// This IDE's whole document as it was last loaded or saved, in the XML backend's own layout, with what a feature has
    /// read again since ( <see cref="RecordTaken"/> ); empty when unknown.
    /// <see cref="Save"/> counts a marked node as changed only if its text differs from this, because an options
    /// page's OK marks every page it showed.
    /// </summary>
    FBaseline: string;
    /// <summary>What the features started with, defaults included ( <see cref="RecordStart"/> ).</summary>
    FDefaults: IXmlDocument;
    /// <summary>Tells the user of a settings file that could not be read, or of changes that were never saved.</summary>
    FReportLoadFailure: TProc<string>;
    /// <summary>A whole document as the XML backend writes it to a file, made in memory.</summary>
    /// <param name="ADocument">The document.</param>
    /// <param name="AHasBom">True when that file would start with a UTF-8 byte-order mark ( not part of the text ).</param>
    /// <returns>The document text.</returns>
    /// <exception cref="EInOutError">The document is not valid UTF-8.</exception>
    /// <exception cref="System.Win.ComObj.EOleError">The XML backend could not write the document.</exception>
    function WrittenText( const ADocument: IXmlDocument; out AHasBom: Boolean ): string;
    /// <summary>A whole document as the XML backend writes it; empty when it cannot be written.</summary>
    /// <param name="ADocument">The document.</param>
    /// <returns>The document text.</returns>
    function DocumentText( const ADocument: IXmlDocument ): string;
    /// <summary>Makes a new, empty document with a <c>DDevExtensions</c> root element.</summary>
    /// <returns>The document.</returns>
    function NewDocument: IXmlDocument;
    /// <summary>This IDE's document merged with the settings file on disk
    /// ( <see cref="PluginConfigCore.MergeSettingsXml"/> ).  A damaged file is moved aside, and this IDE's document then
    /// takes its place whole.</summary>
    /// <param name="Ours">This IDE's whole document.</param>
    /// <param name="Changed">Names of the root's children that changed in this session.</param>
    /// <param name="Damage">When the file was damaged, that it was and where it is now, for the user; empty otherwise.  What
    /// became of the settings depends on the save that follows.</param>
    /// <returns>The document to save.</returns>
    /// <exception cref="EInOutError">The file could not be read on any attempt, or is damaged and could not be moved
    /// aside: saving would destroy what another IDE stored there.</exception>
    function MergedWithDisk( const Ours: string; const Changed: TArray<string>; out Damage: string ): string;
    /// <summary>Reads the settings file as it is on disk now, trying again for a moment while another program holds it.
    /// </summary>
    /// <param name="Disk">Its text.</param>
    /// <param name="Reason">Why it could not be read; empty on success.</param>
    /// <returns>How it went ( <see cref="PluginConfigCore.LoadSettingsWithRetry"/> ).</returns>
    /// <exception cref="EInOutError">Raised and handled here for a file that cannot be told apart into settings: it counts as damaged.</exception>
    function ReadDisk( out Disk, Reason: string ): TSettingsLoadOutcome;
    /// <summary>The save itself, under the lock that keeps the other IDEs out.</summary>
    /// <param name="Problem">What to tell the user, once the lock is free; empty when there is nothing.</param>
    /// <exception cref="EInOutError">As for <see cref="Save"/>.</exception>
    /// <exception cref="EStreamError">As for <see cref="Save"/>.</exception>
    /// <exception cref="System.Win.ComObj.EOleError">As for <see cref="Save"/>.</exception>
    procedure SaveLocked( out Problem: string );
    /// <summary>
    /// Handles a settings file that failed to load.  A damaged file (opened, but would not parse) is moved aside;
    /// a file that could not be opened, or whose load failed for a reason that is not its content, is left alone
    /// and saving is blocked for the session.  Warns once.
    /// </summary>
    /// <param name="Outcome">Why the load failed: <c>sloUnreadable</c>, <c>sloLocked</c> or <c>sloFailed</c>.</param>
    /// <param name="Reason">The last load error, for the warning.</param>
    procedure HandleLoadFailure( Outcome: TSettingsLoadOutcome; const Reason: string );
    /// <summary>Whether a feature marked as changed really differs from what this IDE last knew the file to hold.</summary>
    /// <returns>True when a change would be lost if it were never saved.</returns>
    function HasUnsavedChanges: Boolean;
    /// <summary>A note for a later start: a small text file beside the settings file.  Its name says which IDE wrote it:
    /// the bitness, and the process with the time that started, because Windows gives a process id out again.</summary>
    /// <param name="AKind">What it is about: <c>cNoteUnsaved</c>, a save that failed, which is there only while a change of
    /// this IDE has not been saved; or <c>cNoteProblem</c>, what a save found while the IDE closed.</param>
    /// <returns>Its path, for this IDE.</returns>
    function NoteName( const AKind: string ): string;
    /// <summary>The notes of one kind that IDEs of this bitness left and that run no more.  One without a process in its name
    /// is from a version up to 4.1.5 and always counts.</summary>
    /// <param name="AKind">The kind, as for <see cref="NoteName"/>.</param>
    /// <returns>Their paths.</returns>
    function NotesLeft( const AKind: string ): TArray<string>;
    /// <summary>Writes a note.  One that cannot be written is only logged.</summary>
    /// <param name="AKind">The kind, as for <see cref="NoteName"/>.</param>
    /// <param name="AText">What it says.</param>
    /// <returns>True when it was written.</returns>
    function WriteNote( const AKind, AText: string ): Boolean;
    /// <summary>Reads a note and deletes it, so that it is told once.</summary>
    /// <param name="AFileName">The note.</param>
    /// <param name="AText">What it says; empty when it cannot be read.</param>
    /// <returns>True when the user is to be told, without the text if need be.  False when it can be neither read nor
    /// deleted: it would be told at every start, so it waits for one where it can.</returns>
    function TakeNote( const AFileName: string; out AText: string ): Boolean;
    /// <summary>Deletes a note, if it is there; a failure is only logged.</summary>
    /// <param name="AFileName">The note.</param>
    /// <returns>True when it is gone.</returns>
    function DeleteNote( const AFileName: string ): Boolean;
    /// <summary>Notes that changes could not be saved, for the next start to tell the user, unless a later save writes
    /// them ( <see cref="ForgetUnsavedNote"/> ).  A note that cannot be written is only logged.</summary>
    /// <param name="AReason">Why the save failed.</param>
    procedure NoteUnsavedChanges( const AReason: string );
    /// <summary>Tells the user of changes an earlier session noted and never saved, and of what one found as it closed, and
    /// deletes those notes.  A note of an IDE that still runs is left alone: it may save its change yet.</summary>
    procedure ReportNotes;
    /// <summary>Deletes this IDE's own note of a failed save, if there is one.</summary>
    procedure ForgetUnsavedNote;
  public
    /// <summary>Creates an empty in-memory document with a <c>DDevExtensions</c> root element.</summary>
    /// <param name="AReportLoadFailure">Told, as text for the user, of a settings file that could not be read and what
    /// became of it, and of changes an earlier session could not save.</param>
    /// <exception cref="EArgumentNilException">AReportLoadFailure is nil: the failure would pass unseen.</exception>
    constructor Create( const AReportLoadFailure: TProc<string> );
    /// <summary>Releases the document.</summary>
    destructor Destroy; override;

    /// <summary>Returns True if a child node with the given name exists under the document root.</summary>
    /// <param name="NodeName">Name of the child element to look for.</param>
    /// <returns>True when the document root has a child element of that name.</returns>
    function HasNode( const NodeName: string ): Boolean;
    /// <summary>Returns the named child node under the document root, or nil if it does not exist.</summary>
    /// <param name="NodeName">Name of the child element to look for.</param>
    /// <returns>The child node, or nil when it does not exist.</returns>
    function FindNode( const NodeName: string ): IXmlNode;
    /// <summary>Returns the named child node under the document root, creating it if needed.</summary>
    /// <param name="NodeName">Name of the child element to find or add.</param>
    /// <returns>The existing or newly added child node.</returns>
    function GetNode( const NodeName: string ): IXmlNode; overload;
    /// <summary>Returns the named child node under <paramref name="ParentNode"/>, creating it if needed.</summary>
    /// <param name="ParentNode">Node to search under and add to.</param>
    /// <param name="NodeName">Name of the child element to find or add.</param>
    /// <returns>The existing or newly added child node.</returns>
    class function GetNode( ParentNode: IXmlNode; const NodeName: string ): IXmlNode; overload;
    // What a save compares this IDE's settings with is, for each setting, the value this IDE last knew: the one it last
    // read from the file or wrote there, or, where the file never held the setting, the one it started with.  Only what
    // differs from that was changed here and may replace the other IDE's value.  The next three calls keep it true.

    /// <summary>Records what a feature holds once it has loaded its settings, before the user can change one, so that a
    /// default nobody chose is not taken for a change.  Only the first call for a node counts: later on the feature may
    /// hold changes that could not be saved.</summary>
    /// <param name="NodeName">Name of the root's child the feature saves to.</param>
    /// <param name="Write">Writes the feature's settings into the node it is given.</param>
    procedure RecordStart( const NodeName: string; const Write: TProc<IXmlNode> );
    /// <summary>Records settings a feature has read again from the file since this IDE loaded it: setting one back to what
    /// this IDE had before is then a change, and is saved.  A change made here that has not reached the file stays one:
    /// the next save writes it, whichever feature asks for that save.</summary>
    /// <param name="NodeName">Name of the root's child the feature saves to.</param>
    /// <param name="WriteTaken">Writes those settings, as the file holds them, into the node it is given.</param>
    /// <param name="WriteHeld">Writes the same settings as the feature holds them now: what it took, with its own unsaved
    /// changes.</param>
    procedure RecordTaken( const NodeName: string; const WriteTaken, WriteHeld: TProc<IXmlNode> );
    /// <summary>Writes a feature's settings into its node and marks it ( <see cref="Modified"/> ).  Settings and attributes
    /// the feature does not write, such as a newer build's, stay.</summary>
    /// <param name="NodeName">Name of the root's child the feature saves to.</param>
    /// <param name="Write">Writes the feature's settings into the node it is given.</param>
    /// <exception cref="EInOutError">The settings file was not saved ( see <see cref="Save"/> ).</exception>
    /// <exception cref="EStreamError">The new file could not be written ( see <see cref="Save"/> ).</exception>
    /// <exception cref="System.Win.ComObj.EOleError">The XML backend failed ( see <see cref="Save"/> ).</exception>
    procedure Store( const NodeName: string; const Write: TProc<IXmlNode> );
    /// <summary>
    /// Marks the root's child <paramref name="NodeName"/> changed and the document dirty; saves immediately if no
    /// <see cref="BeginUpdate"/> is active.  Only the children named here are written from this document: the
    /// other children are taken from the file on disk at the save.
    /// </summary>
    /// <param name="NodeName">Name of the root's child that was changed.</param>
    /// <exception cref="EInOutError">The settings file was not saved ( see <see cref="Save"/> ).</exception>
    /// <exception cref="EStreamError">The new file could not be written ( see <see cref="Save"/> ).</exception>
    /// <exception cref="System.Win.ComObj.EOleError">The XML backend failed ( see <see cref="Save"/> ).</exception>
    procedure Modified( const NodeName: string );

    /// <summary>Saves the document to a specific path without changing <see cref="Filename"/>.</summary>
    /// <param name="AFilename">Path of the file to write.</param>
    /// <exception cref="EInOutError">The finished file could not replace the one there.</exception>
    /// <exception cref="System.Win.ComObj.EOleError">The XML backend could not write the file.</exception>
    procedure SaveToFile( const AFilename: string );
    /// <summary>Loads the document from a file (creates an empty document if the file does not exist), and reports changes
    /// an earlier session could not save.</summary>
    /// <exception cref="EInOutError">Raised and handled internally to classify a document with no root element; it never reaches the caller.</exception>
    /// <param name="AFilename">The settings file to load.</param>
    procedure LoadFromFile( const AFilename: string );
    /// <summary>
    /// Saves the document to <see cref="Filename"/> through a temporary file that then replaces it in one step,
    /// so a crash mid-save cannot truncate the settings.  Children changed in this session are written from this
    /// document and every other child from the file on disk, read under a named mutex shared by every IDE that uses
    /// the same settings file, so the 32-bit and 64-bit IDE do not revert each other's changes.  Writes nothing when
    /// no marked child really changed, or while saving is blocked after a failed load.  When it fails the changes stay
    /// marked, and the next save writes them.  A file damaged since it was loaded is moved aside and reported.
    /// </summary>
    /// <remarks>Whoever calls this, <see cref="Modified"/> or <see cref="Store"/> outside a batch has all three exceptions
    /// to handle; <see cref="EndUpdateReportingFailure"/> gives them as text.</remarks>
    /// <exception cref="EInOutError">Another IDE went on saving, the file on disk stayed unreadable, a damaged one could
    /// not be moved aside, the merge with it would not load, or the finished temporary file could not replace it.</exception>
    /// <exception cref="EStreamError">The temporary file could not be written ( a full disk, no access ).</exception>
    /// <exception cref="System.Win.ComObj.EOleError">The XML backend could not write the document ( MSXML's failures are
    /// <c>EOleException</c> ).</exception>
    procedure Save;

    /// <summary>
    /// Stops every save for the rest of the session: an imported settings file has replaced the one this IDE loaded,
    /// and nothing this IDE still holds in memory may write its older values over it before the restart.
    /// </summary>
    procedure BlockSavesUntilRestart;

    /// <summary>The IDE is closing, and a message would not be seen any more: what a save finds from now on, such as a
    /// damaged settings file that it moved aside, is noted beside the settings file and told at the next start.</summary>
    procedure KeepProblemsForNextStart;

    /// <summary>Begins a batch update; pairs with <see cref="EndUpdate"/> to defer writes.</summary>
    procedure BeginUpdate;
    /// <summary>
    /// Ends a batch update; saves if any changes were marked while batched.  A save the file system
    /// refuses ( the other IDE holding the file, a full disk ) is logged and left marked, so the next
    /// change saves again: EndUpdate runs in finally blocks during start-up and shutdown, where an
    /// exception would skip the rest of the menu build or escape the expert's teardown, and a message box would hold up
    /// the IDE.  A change that no later save writes either is told to the user at the next start.
    /// </summary>
    procedure EndUpdate;
    /// <summary>As <see cref="EndUpdate"/>, but gives the reason when the save failed, for a caller that can tell the
    /// user.  The changes stay marked, so the next change saves them again.</summary>
    /// <returns>Why the file system or the XML backend refused the save; empty when it was saved, or needed no save.
    /// </returns>
    function EndUpdateReportingFailure: string;

    /// <summary>Path of the on-disk XML file backing the document.</summary>
    property Filename: string read FFilename;
    /// <summary>True while saving is blocked: after a failed load, or after <see cref="BlockSavesUntilRestart"/>.
    /// </summary>
    /// <returns>Whether a save would be skipped.</returns>
    function SavesBlocked: Boolean;
  end;

/// <summary>Streams every supported published property of <paramref name="Instance"/> into <paramref name="Node"/>; an
/// enumeration property called <c>Active</c> becomes the node's attribute.</summary>
/// <param name="Instance">The object whose settings are saved.</param>
/// <param name="Node">The node that receives them.</param>
/// <exception cref="EInvalidOpException">A published property is of a kind the file cannot hold; what is stored under its
/// name stays.</exception>
procedure SavePropertiesToXml( Instance: TPersistent; Node: IXmlNode );

/// <summary>Loads every supported published property of <paramref name="Instance"/> from <paramref name="Node"/>.  One
/// whose value is missing or cannot be converted keeps its default and is logged; the others still load.</summary>
/// <param name="Instance">The object whose settings are loaded.</param>
/// <param name="Node">The node written by <see cref="SavePropertiesToXml"/>.</param>
/// <exception cref="EInvalidOpException">A published property is of a kind the file cannot hold.</exception>
procedure LoadPropertiesFromXml( Instance: TPersistent; Node: IXmlNode );

implementation

uses
  Winapi.Windows, System.Hash, System.IOUtils, System.Win.ComObj, Xml.xmldom, AtomicFileReplace, TextDecoding,
  ChildProcessJob;

const
  /// <summary>The note of a save that failed.</summary>
  cNoteUnsaved      = 'not-saved';
  /// <summary>The note of what a save found while the IDE closed.</summary>
  cNoteProblem      = 'found-at-close';
  /// <summary>The IDE a note is from: each tells its own, as a user may run only one of them.</summary>
  cNoteBitness      = {$IFDEF CPUX64} '64' {$ELSE} '32' {$ENDIF};
  /// <summary>Access right to ask a process its times ( not declared by Winapi.Windows ).</summary>
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;
  /// <summary>How many times <see cref="TConfiguration.LoadFromFile"/> tries to open and parse the settings file.</summary>
  SettingsLoadAttempts = 4;
  /// <summary>Pause between those attempts; 3 pauses of 150 ms keep the total under a second.</summary>
  SettingsLoadRetryDelayMs = 150;
  /// <summary>
  /// How long <see cref="TConfiguration.Save"/> waits for the other IDE's save to finish.  A save takes
  /// milliseconds; past this the save fails, and the change waits for the next one, rather than hang the IDE.
  /// </summary>
  SettingsLockTimeoutMs = 5000;

/// <summary>Refuses a published property the settings file cannot hold.  A fault of ours, so it is loud: the value would
/// silently never be saved.</summary>
/// <param name="AInstance">The object the property belongs to.</param>
/// <param name="AProperty">The property.</param>
/// <exception cref="EInvalidOpException">The property is of no kind <see cref="SavePropertiesToXml"/> writes, or is an
/// object other than a <c>TStrings</c>.</exception>
procedure RequireStorable( const AInstance: TPersistent; const AProperty: PPropInfo );
begin
  var eKind         := AProperty.PropType^.Kind;
  var bStorable     := eKind in [ tkInteger, tkString, tkUString, tkLString, tkWString, tkVariant, tkFloat, tkEnumeration ];
  if eKind = tkClass then
    bStorable       := GetTypeData( AProperty.PropType^ ).ClassType.InheritsFrom( TStrings );
  if not bStorable then
    raise EInvalidOpException.CreateFmt( 'The settings file cannot hold %s.%s: a property of kind %s',
      [ AInstance.ClassName, string( AProperty.Name ), GetEnumName( TypeInfo( TTypeKind ), Ord( eKind ) ) ] );
end;

procedure SavePropertiesToXml( Instance: TPersistent; Node: IXmlNode );
var
  i                 : Integer;
  PropList          : PPropList;
  Info              : PPropInfo;
  Count             : Integer;
  HasActive         : Boolean;
  Obj               : TObject;
  PropName          : string;
begin
  HasActive         := False;
  Info              := GetPropInfo( Instance, 'Active', tkProperties );
  if ( Info <> nil ) and ( Info.PropType^.Kind = tkEnumeration ) then
  begin
    Node.Attributes[ 'Active' ] := GetEnumProp( Instance, Info );
    HasActive       := True;
  end;

  Count             := GetPropList( Instance.ClassInfo, PropList );
  try
    for i := 0 to Count - 1 do
    begin
      PropName      := string( PropList[ i ].Name );
      if ( ( AnsiCompareText( PropName, 'Active' ) <> 0 ) or not HasActive ) and
        ( AnsiCompareText( PropName, 'Tag' ) <> 0 ) and
        ( AnsiCompareText( PropName, 'Name' ) <> 0 ) then
      begin
        RequireStorable( Instance, PropList[ i ] ); // before the stored value goes
        Node.ChildNodes.DeleteNodes( PropName );
        case PropList[ i ].PropType^.Kind of
          tkInteger:
            TConfiguration.GetNode( Node, PropName ).Attributes[ 'Value' ] := GetOrdProp( Instance, PropList[ i ] );
          tkString, tkUString, tkLString:
            TConfiguration.GetNode( Node, PropName ).NodeValue := GetStrProp( Instance, PropList[ i ] );
          tkWString:
            TConfiguration.GetNode( Node, PropName ).NodeValue := GetWideStrProp( Instance, PropList[ i ] );
          tkVariant:
            TConfiguration.GetNode( Node, PropName ).NodeValue := GetVariantProp( Instance, PropList[ i ] );
          tkFloat:
            TConfiguration.GetNode( Node, PropName ).Attributes[ 'Value' ] := GetFloatProp( Instance, PropList[ i ] );
          tkEnumeration:
            TConfiguration.GetNode( Node, PropName ).Attributes[ 'Value' ] := GetEnumProp( Instance, PropList[ i ] );
          tkClass:
            begin
              Obj   := GetObjectProp( Instance, PropList[ i ] );
              if Obj is TStrings then
                TConfiguration.GetNode( Node, PropName ).NodeValue := TStrings( Obj ).CommaText;
            end;
          // Every other kind has been refused by RequireStorable
        end;
      end;
    end;
  finally
    if Assigned( PropList ) then
      FreeMem( PropList );
  end;
end;

procedure LoadPropertiesFromXml( Instance: TPersistent; Node: IXmlNode );
var
  i                 : Integer;
  PropList          : PPropList;
  Info              : PPropInfo;
  Count             : Integer;
  HasActive         : Boolean;
  Xml, N            : IXmlNode;
  Obj               : TObject;
  PropName          : string;

  /// <summary>Sets an enumeration property by name.  A name the type has not ( a hand edit, or one a later version
  /// dropped ) keeps the property's default and is logged: raising would take the whole feature away, with the
  /// options page the value could be put right on.</summary>
  procedure SetEnumOrKeepDefault( AProperty: PPropInfo; const AValue: string );
  begin
    try
      SetEnumProp( Instance, AProperty, AValue );
    except
      on E: EPropertyConvertError do
        OutputDebugString( PChar( Format( 'PluginConfig: %s.%s ignored - %s', [ Node.NodeName, string( AProperty.Name ), E.Message ] ) ) );
    end;
  end;

begin
  Info              := GetPropInfo( Instance, 'Active', tkProperties );
  HasActive         := ( Info <> nil ) and ( Info.PropType^.Kind = tkEnumeration ) and ( Node.Attributes[ 'Active' ] <> Null );

  Count             := GetPropList( Instance.ClassInfo, PropList );
  try
    for i := 0 to Count - 1 do
    begin
      PropName      := string( PropList[ i ].Name );
      if ( ( AnsiCompareText( PropName, 'Active' ) <> 0 ) or not HasActive ) and
        ( AnsiCompareText( PropName, 'Tag' ) <> 0 ) and
        ( AnsiCompareText( PropName, 'Name' ) <> 0 ) then
      begin
        RequireStorable( Instance, PropList[ i ] );
        Xml         := Node.ChildNodes.FindNode( PropName );
        // The XML wrapper returns '' for a missing attribute, so test for a real value: an integer or float
        // property given '' raised EVariantTypeCastError and took the whole feature down with it
        if ( Xml <> nil ) and ( ( PropList[ i ].PropType^.Kind in [ tkString, tkUString, tkLString, tkWString, tkVariant, tkClass ] ) or
          XmlValuePresent( Xml.Attributes[ 'Value' ] ) ) then
          try
            case PropList[ i ].PropType^.Kind of
              tkInteger:
                SetOrdProp( Instance, PropList[ i ], Xml.Attributes[ 'Value' ] );
              tkString, tkLString, tkUString:
                SetStrProp( Instance, PropList[ i ], VarToStr( Xml.NodeValue ) );
              tkWString:
                SetWideStrProp( Instance, PropList[ i ], VarToWideStr( Xml.NodeValue ) );
              tkVariant:
                SetVariantProp( Instance, PropList[ i ], Xml.NodeValue );
              tkFloat:
                SetFloatProp( Instance, PropList[ i ], Xml.Attributes[ 'Value' ] );
              tkEnumeration:
                if VarToStr( Xml.Attributes[ 'Value' ] ) <> '' then
                  SetEnumOrKeepDefault( PropList[ i ], VarToStr( Xml.Attributes[ 'Value' ] ) );
              tkClass:
                begin
                  Obj := GetObjectProp( Instance, PropList[ i ] );
                  if Obj is TStrings then
                  begin
                    N := Node.ChildNodes.FindNode( PropName );
                    if N <> nil then
                      TStrings( Obj ).CommaText := VarToStr( N.NodeValue ); // an empty list's node has a Null value
                  end;
                end;
              // Every other kind has been refused by RequireStorable
            end;
          except
            on E: EVariantError do
              // Keep the default for this one property; the others still load
              OutputDebugString( PChar( 'PluginConfig: ' + Node.NodeName + '.' + PropName + ' ignored - ' + E.Message ) );
          end;
      end;
    end;
    if HasActive and ( VarToStr( Node.Attributes[ 'Active' ] ) <> '' ) then
      SetEnumOrKeepDefault( Info, VarToStr( Node.Attributes[ 'Active' ] ) );
  finally
    if Assigned( PropList ) then
      FreeMem( PropList );
  end;
end;

{ TConfiguration }

/// <summary>Takes the named mutex that serialises saves of one settings file across IDE processes.</summary>
/// <param name="FileName">The settings file.</param>
/// <returns>The mutex handle, owned.</returns>
/// <exception cref="EInOutError">The mutex could not be had, or not in time: saving without it could write over what the
/// other IDE is saving.</exception>
function AcquireSettingsLock( const FileName: string ): THandle;
begin
  // A hash of the path: a kernel object name may hold no backslash after its namespace prefix, and must stay under
  // MAX_PATH however long the AppData path is
  var sName         := 'Local\DDevExtensions.Settings.' + THashSHA2.GetHashString( AnsiLowerCase( FileName ) );
  Result            := CreateMutex( nil, False, PChar( sName ) );
  // One made by an IDE that runs as administrator refuses the full access CreateMutex asks for, but may be waited for,
  // which is all that is needed to own and release it
  if ( Result = 0 ) and ( Winapi.Windows.GetLastError = ERROR_ACCESS_DENIED ) then
    Result          := OpenMutex( SYNCHRONIZE, False, PChar( sName ) );
  if Result = 0 then
    raise EInOutError.CreateFmt( 'The settings file "%s" could not be locked for saving: %s',
      [ FileName, SysErrorMessage( Winapi.Windows.GetLastError ) ] );
  case WaitForSingleObject( Result, SettingsLockTimeoutMs ) of
    WAIT_OBJECT_0, WAIT_ABANDONED:
      ; // owned ( abandoned: the other IDE died mid-save, and its atomic replace left a whole file )
  else
    CloseHandle( Result );
    raise EInOutError.CreateFmt( 'Another Delphi IDE is still saving the settings file "%s".', [ FileName ] );
  end;
end;

/// <summary>Releases and closes a mutex taken by <c>AcquireSettingsLock</c>.</summary>
/// <param name="Lock">The handle.</param>
procedure ReleaseSettingsLock( Lock: THandle );
begin
  ReleaseMutex( Lock );
  CloseHandle( Lock );
end;

/// <summary>Reads a UTF-8 file, without its byte-order mark.</summary>
/// <param name="FileName">The file.</param>
/// <param name="HasBom">True when the file starts with a UTF-8 byte-order mark.</param>
/// <returns>The text.</returns>
/// <exception cref="EStreamError">The file could not be opened or read.</exception>
/// <exception cref="EEncodingError">The file is not valid UTF-8 ( strict, so a damaged byte is never saved back as
/// U+FFFD ).</exception>
function ReadUtf8File( const FileName: string; out HasBom: Boolean ): string;
begin
  var Bytes: TBytes;
  var Stream        := TFileStream.Create( FileName, fmOpenRead or fmShareDenyNone );
  try
    SetLength( Bytes, Stream.Size );
    Stream.ReadBuffer( Bytes, Length( Bytes ) );
  finally
    Stream.Free;
  end;
  Result            := DecodeUtf8Strict( Bytes, HasBom );
end;

/// <summary>When a process started, which tells it from a later one with the same id.</summary>
/// <param name="AProcess">The process.</param>
/// <returns>The time as Windows counts it; 0 when it cannot be told.</returns>
function ProcessStart( AProcess: THandle ): UInt64;
begin
  var rStart, rExit, rKernel, rUser: TFileTime;
  if not GetProcessTimes( AProcess, rStart, rExit, rKernel, rUser ) then
    Exit( 0 );
  Result            := ( UInt64( rStart.dwHighDateTime ) shl 32 ) or rStart.dwLowDateTime;
end;

/// <summary>Whether the IDE that wrote a note still runs.</summary>
/// <param name="AProcessId">Its process id.</param>
/// <param name="AStart">When it started ( <see cref="ProcessStart"/> ).</param>
/// <returns>False when it has ended, also when another process has its id now.  True in doubt: a note left alone is told at
/// a later start, one told too early says that a change is lost which may be saved yet.</returns>
function IdeStillRuns( AProcessId: Cardinal; AStart: UInt64 ): Boolean;
begin
  try
    if not ProcessIsRunning( AProcessId ) then
      Exit( False );
  except
    on EOSError do
      Exit( True );
  end;
  var hProcess      := OpenProcess( PROCESS_QUERY_LIMITED_INFORMATION, False, AProcessId );
  if hProcess = 0 then
    Exit( True );
  try
    var iStart      := ProcessStart( hProcess );
    Result          := ( iStart = 0 ) or ( iStart = AStart );
  finally
    CloseHandle( hProcess );
  end;
end;

constructor TConfiguration.Create( const AReportLoadFailure: TProc<string> );
begin
  inherited Create;
  if not Assigned( AReportLoadFailure ) then
    raise EArgumentNilException.Create( 'TConfiguration needs a way to report a settings file it cannot read' );
  FReportLoadFailure := AReportLoadFailure;
  FChangedNodes     := TStringList.Create( dupIgnore, True, False );
  FXml              := NewDocument;
  FDefaults         := NewDocument;
end;

function TConfiguration.NewDocument: IXmlDocument;
begin
  Result            := NewXmlDocument;
  Result.DocumentElement := Result.CreateElement( 'DDevExtensions', '' );
end;

procedure TConfiguration.RecordStart( const NodeName: string; const Write: TProc<IXmlNode> );
begin
  if FDefaults.DocumentElement.ChildNodes.FindNode( NodeName ) = nil then
    Write( GetNode( FDefaults.DocumentElement, NodeName ) );
end;

procedure TConfiguration.RecordTaken( const NodeName: string; const WriteTaken, WriteHeld: TProc<IXmlNode> );
begin
  var Values        := NewDocument;
  WriteTaken( GetNode( Values.DocumentElement, NodeName ) );
  FBaseline         := SettingsXmlWith( FBaseline, DocumentText( Values ) );
  WriteHeld( GetNode( NodeName ) ); // the document too: the next save of any feature makes it the baseline
  if Length( ChangedSettingsNodes( DocumentText( FXml ), FBaseline, [ NodeName ] ) ) = 0 then
    Exit;
  // What is held has not reached the file.  Marked, not saved: the caller may be about to change it
  FChangedNodes.Add( NodeName );
  FModified         := True;
end;

procedure TConfiguration.Store( const NodeName: string; const Write: TProc<IXmlNode> );
begin
  Write( GetNode( NodeName ) ); // not emptied first: what the feature does not write is not its to remove
  Modified( NodeName );
end;

procedure TConfiguration.HandleLoadFailure( Outcome: TSettingsLoadOutcome; const Reason: string );
begin
  // Start from defaults, but never let the next save overwrite the file: it is the user's only copy of every
  // feature's settings
  FXml              := NewDocument;
  var Text          := Format( 'DDevExtensions could not read its settings file:' + sLineBreak + '%s' + sLineBreak + sLineBreak +
    '%s' + sLineBreak + sLineBreak, [ Filename, Reason ] );
  var Moved: string;
  if ( Outcome = sloUnreadable ) and QuarantineFile( Filename, Now, Moved ) then
    // Damaged content: move it aside, so a fresh file can be written and the old one recovered by hand
    Text            := Text + 'The file has been moved to:' + sLineBreak + Moved + sLineBreak + sLineBreak +
      'Default settings are in use; a new settings file will be written when an option is changed.'
  else
  begin
    // Could not be opened ( another IDE may hold it ), the load failed for a reason that is not the content, or it
    // could not be moved: its content may be good, so leave
    // it exactly where it is and save nothing this session
    FSaveBlocked    := True;
    Text            := Text + 'The file has been left as it is, and settings will not be saved this session.  Default ' +
      'settings are in use; restart the IDE to try again.';
  end;
  FReportLoadFailure( Text );
end;

destructor TConfiguration.Destroy;
begin
  FXml              := nil;
  FDefaults         := nil;
  FChangedNodes.Free;
  inherited Destroy;
end;

procedure TConfiguration.BlockSavesUntilRestart;
begin
  // Process-wide and never cleared, so a later LoadFromFile cannot lift it
  BlockSettingsSavesUntilRestart;
end;

procedure TConfiguration.KeepProblemsForNextStart;
begin
  FKeepProblems     := True;
end;

function TConfiguration.SavesBlocked: Boolean;
begin
  Result            := FSaveBlocked or SettingsSavesBlockedUntilRestart;
end;

procedure TConfiguration.BeginUpdate;
begin
  Inc( FUpdateLock );
end;

function TConfiguration.EndUpdateReportingFailure: string;
begin
  Assert( FUpdateLock > 0, 'Unpaired call of EndUpdate' );
  Result            := '';
  Dec( FUpdateLock );
  if ( FUpdateLock = 0 ) and FModified and SavesBlocked then
  begin
    // An options page's OK marks its settings whether or not they changed: only a change is lost, and it is told once
    var Ours        := DocumentText( FXml );
    if Length( ChangedSettingsNodes( Ours, FBaseline, FChangedNodes.ToStringArray ) ) > 0 then
      Result        := 'No settings are saved until the IDE is restarted.';
    FBaseline       := Ours;
    FChangedNodes.Clear;
    FModified       := False;
  end
  else if ( FUpdateLock = 0 ) and FModified then
    try
      Save;
    except
      // FModified stays set: Save clears it only after the file was replaced
      on E: EInOutError do
        Result      := E.Message;
      on E: EStreamError do
        Result      := E.Message;
      // MSXML writes the temporary file through a safecall method: its failures arrive as EOleException
      on E: EOleError do
        Result      := E.Message;
    end;
end;

procedure TConfiguration.EndUpdate;
begin
  var sProblem      := EndUpdateReportingFailure;
  if sProblem <> '' then
  begin
    OutputDebugString( PChar( 'PluginConfig: settings not saved - ' + sProblem ) );
    // While saves are blocked the user has been told so already
    if not SavesBlocked and HasUnsavedChanges then
      NoteUnsavedChanges( sProblem );
  end;
end;

function TConfiguration.HasUnsavedChanges: Boolean;
begin
  Result            := FModified and
    ( Length( ChangedSettingsNodes( DocumentText( FXml ), FBaseline, FChangedNodes.ToStringArray ) ) > 0 );
end;

function TConfiguration.NoteName( const AKind: string ): string;
begin
  Result            := Format( '%s.%s-%s-%d-%.16x.txt', [ Filename, AKind, cNoteBitness, GetCurrentProcessId,
    ProcessStart( GetCurrentProcess ) ] );
end;

function TConfiguration.NotesLeft( const AKind: string ): TArray<string>;
var
  rFound            : TSearchRec;
  iProcess          : Cardinal;
  iStart            : UInt64;
begin
  Result            := nil;
  var sFolder       := ExtractFilePath( Filename );
  var sStart        := ExtractFileName( Filename ) + '.' + AKind + '-' + cNoteBitness;
  if FindFirst( sFolder + sStart + '*.txt', faAnyFile and not faDirectory, rFound ) <> 0 then
    Exit;
  try
    repeat
      if SameText( rFound.Name, sStart + '.txt' ) then
      begin
        Result      := Result + [ sFolder + rFound.Name ];
        Continue;
      end;
      // -<process id>-<start>.txt.  Any other name is no note of ours
      var aParts    := ChangeFileExt( rFound.Name, '' ).Substring( Length( sStart ) ).Split( [ '-' ] );
      if ( Length( aParts ) = 3 ) and ( aParts[ 0 ] = '' ) and TryStrToUInt( aParts[ 1 ], iProcess ) and
        TryStrToUInt64( '$' + aParts[ 2 ], iStart ) and not IdeStillRuns( iProcess, iStart ) then
        Result      := Result + [ sFolder + rFound.Name ];
    until FindNext( rFound ) <> 0;
  finally
    System.SysUtils.FindClose( rFound );
  end;
end;

function TConfiguration.WriteNote( const AKind, AText: string ): Boolean;

  /// <summary>Logs why the note could not be written.</summary>
  /// <param name="E">What the file system raised.</param>
  procedure LogNoNote( const E: Exception );
  begin
    OutputDebugString( PChar( 'PluginConfig: a note for the next start could not be written - ' + E.Message ) );
  end;

begin
  Result            := False;
  try
    WriteFileAtomically( NoteName( AKind ),
      procedure( TempName: string )
      begin
        TFile.WriteAllText( TempName, AText, TEncoding.UTF8 );
      end );
    Result          := True;
  except
    // The same full disk or missing folder that refused the settings: there is nowhere left to say it
    on E: EInOutError do
      LogNoNote( E );
    on E: EStreamError do
      LogNoNote( E );
  end;
end;

procedure TConfiguration.NoteUnsavedChanges( const AReason: string );
begin
  if WriteNote( cNoteUnsaved, AReason ) then
    FUnsavedNoted   := True;
end;

function TConfiguration.TakeNote( const AFileName: string; out AText: string ): Boolean;
begin
  AText             := '';
  Result            := False;
  try
    AText           := TFile.ReadAllText( AFileName, TEncoding.UTF8 );
    Result          := True;
  except
    on E: EInOutError do
      OutputDebugString( PChar( 'PluginConfig: a note of an earlier session could not be read - ' + E.Message ) );
    on E: EStreamError do
      OutputDebugString( PChar( 'PluginConfig: a note of an earlier session could not be read - ' + E.Message ) );
    on E: EEncodingError do
      OutputDebugString( PChar( 'PluginConfig: a note of an earlier session could not be read - ' + E.Message ) );
  end;
  if DeleteNote( AFileName ) then
    Result          := True;
end;

procedure TConfiguration.ReportNotes;
var
  sText             : string;
begin
  // First what was found, then what came of it
  for var sNote in NotesLeft( cNoteProblem ) do
    if TakeNote( sNote, sText ) then
    begin
      // The one thing such a note is about ( SaveLocked ), so its text is not needed to say where to look
      if sText = '' then
        sText       := Format( 'DDevExtensions found its settings file damaged when it saved your settings:' + sLineBreak + '%s' +
          sLineBreak + sLineBreak + 'The note with the details could not be read.  The damaged file is in the same folder, ' +
          'under the same name with .corrupt- and the date after it.', [ Filename ] );
      FReportLoadFailure( 'When Delphi last closed:' + sLineBreak + sLineBreak + sText );
    end;
  for var sNote in NotesLeft( cNoteUnsaved ) do
    if TakeNote( sNote, sText ) then
      FReportLoadFailure( Format( 'DDevExtensions could not save your settings when Delphi last ran:' + sLineBreak + '%s' +
        sLineBreak + sLineBreak + '%s' + sLineBreak + sLineBreak + 'A setting you changed then may have its earlier value again.',
        [ Filename, sText ] ) );
end;

procedure TConfiguration.ForgetUnsavedNote;
begin
  FUnsavedNoted     := False;
  DeleteNote( NoteName( cNoteUnsaved ) );
end;

function TConfiguration.DeleteNote( const AFileName: string ): Boolean;
begin
  Result            := not FileExists( AFileName ) or System.SysUtils.DeleteFile( AFileName );
  if not Result then
    OutputDebugString( PChar( 'PluginConfig: a note of a session could not be deleted - ' +
      SysErrorMessage( Winapi.Windows.GetLastError ) ) );
end;

function TConfiguration.GetNode( const NodeName: string ): IXMLNode;
begin
  Result            := GetNode( FXml.DocumentElement, NodeName );
end;

class function TConfiguration.GetNode( ParentNode: IXmlNode; const NodeName: string ): IXmlNode;
begin
  Result            := ParentNode.ChildNodes.FindNode( NodeName );
  if Result = nil then
    Result          := ParentNode.AddChild( NodeName );
end;

function TConfiguration.HasNode( const NodeName: string ): Boolean;
begin
  Result            := FXml.DocumentElement.ChildNodes.FindNode( NodeName ) <> nil;
end;

function TConfiguration.FindNode( const NodeName: string ): IXmlNode;
begin
  Result            := FXml.DocumentElement.ChildNodes.FindNode( NodeName );
end;

procedure TConfiguration.LoadFromFile( const AFilename: string );
begin
  FFilename         := AFilename;
  FSaveBlocked      := False;
  if FileExists( Filename ) then
  begin
    // A few short retries ( under a second in all ): the other-bitness IDE may be saving the file right now
    var Reason: string;
    var Outcome     := LoadSettingsWithRetry( Filename,
      procedure( Name: string )
      begin
        FXml        := LoadXmlDocument( Name );
        if FXml.DocumentElement = nil then
          raise EInOutError.Create( 'The file has no root element' );
      end, SettingsLoadAttempts, SettingsLoadRetryDelayMs, Reason );
    if Outcome <> sloLoaded then
      HandleLoadFailure( Outcome, Reason );
  end
  else
    FXml            := NewDocument;
  FXml.Options      := FXml.Options + [ doNodeAutoIndent ];
  FXml.SetEncodingToUtf8; // what a save compares, merges and writes is UTF-8
  FChangedNodes.Clear;
  FBaseline         := DocumentText( FXml );
  FModified         := False;
  ReportNotes;
end;

function TConfiguration.WrittenText( const ADocument: IXmlDocument; out AHasBom: Boolean ): string;
begin
  var Stream        := TBytesStream.Create;
  try
    ADocument.SaveToStream( Stream );
    try
      Result        := DecodeUtf8Strict( Copy( Stream.Bytes, 0, Stream.Size ), AHasBom );
    except
      on E: EEncodingError do
        raise EInOutError.Create( 'The settings cannot be written as UTF-8: ' + E.Message );
    end;
  finally
    Stream.Free;
  end;
end;

function TConfiguration.DocumentText( const ADocument: IXmlDocument ): string;
begin
  var HasBom: Boolean;
  try
    Result          := WrittenText( ADocument, HasBom );
  except
    // No text to compare with only means that more counts as changed here, as before the merge existed
    on E: EInOutError do
    begin
      OutputDebugString( PChar( 'PluginConfig: no settings text to compare with - ' + E.ClassName + ': ' + E.Message ) );
      Result        := '';
    end;
    on E: EOleError do
    begin
      OutputDebugString( PChar( 'PluginConfig: no settings text to compare with - ' + E.ClassName + ': ' + E.Message ) );
      Result        := '';
    end;
  end;
end;

procedure TConfiguration.Modified( const NodeName: string );
begin
  FChangedNodes.Add( NodeName );
  FModified         := True;
  if ( Filename <> '' ) and ( FUpdateLock = 0 ) then
    Save;
end;

procedure TConfiguration.Save;
begin
  Assert( Filename <> '' );
  if SavesBlocked then
    Exit;

  ForceDirectories( ExtractFileDir( Filename ) );
  var Problem       := '';
  try
    // One save at a time across the IDEs: the other one must not replace the file between our read and our write
    var Lock        := AcquireSettingsLock( Filename );
    try
      SaveLocked( Problem );
    finally
      ReleaseSettingsLock( Lock );
    end;
  finally
    // Also when the save then failed: the damaged file has been moved.  Not under the lock: it may wait for a click
    if Problem <> '' then
      if FKeepProblems then
        WriteNote( cNoteProblem, Problem )
      else
        FReportLoadFailure( Problem );
  end;
end;

procedure TConfiguration.SaveLocked( out Problem: string );
begin
  Problem           := '';
  var OursBom: Boolean;
  var Ours          := WrittenText( FXml, OursBom );
  // A node an options page's OK marked but did not alter is not ours to impose on the other IDE's newer copy, and
  // with none altered there is nothing to write
  var aChanged      := ChangedSettingsNodes( Ours, FBaseline, FChangedNodes.ToStringArray );
  var bExists       := FileExists( Filename );
  if ( Length( aChanged ) > 0 ) or not bExists then
  begin
    var sText       := Ours;
    var sDamage     := '';
    if bExists then
      sText         := MergedWithDisk( Ours, aChanged, sDamage );
    // Told as it stands until the write below has succeeded: the damaged file is gone from its place already
    if sDamage <> '' then
    begin
      Problem       := sDamage + 'The settings of this IDE could then not be saved, so there is no settings file now.';
      if not FKeepProblems then
        Problem     := Problem + '  They are kept until this IDE closes, and saved with the next setting you change.';
    end;
    var aBytes      := TEncoding.UTF8.GetBytes( sText );
    if OursBom then
      aBytes        := TEncoding.UTF8.GetPreamble + aBytes;
    WriteFileAtomically( Filename,
      procedure( TempName: string )
      begin
        var Stream  := TFileStream.Create( TempName, fmCreate );
        try
          Stream.WriteBuffer( aBytes, Length( aBytes ) );
        finally
          Stream.Free;
        end;
        // Both halves of a merge were good, but nothing may replace the file that could not be loaded again
        if sText <> Ours then
          try
            LoadXmlDocument( TempName );
          except
            on E: EDOMParseError do
              raise EInOutError.CreateFmt( 'The settings could not be merged with the file "%s": %s', [ Filename, E.Message ] );
          end;
      end );
    if sDamage <> '' then
      Problem       := sDamage + 'The settings of this IDE take its place.  A setting changed in another running IDE may ' +
        'have to be set again.';
  end;
  FBaseline         := Ours;
  FChangedNodes.Clear;
  FModified         := False;
  if FUnsavedNoted then
    ForgetUnsavedNote; // only this IDE's own: another one's changes are still not saved
end;

function TConfiguration.ReadDisk( out Disk, Reason: string ): TSettingsLoadOutcome;
begin
  var Text          := '';
  Result            := LoadSettingsWithRetry( Filename,
    procedure( Name: string )
    begin
      // Parsed as well as read: only the parser can tell a damaged file, and one in another encoding, which is none
      var Document  := LoadXmlDocument( Name );
      if Document.DocumentElement = nil then
        raise EInOutError.Create( 'The file has no root element' );
      var HasBom: Boolean;
      try
        Text        := ReadUtf8File( Name, HasBom );
      except
        on E: EEncodingError do
        begin
          Document.SetEncodingToUtf8;
          Text      := WrittenText( Document, HasBom );
        end;
      end;
      if not SettingsXmlCanBeSplit( Text ) then
        raise EInOutError.Create( 'The file''s settings cannot be told apart' );
    end, SettingsLoadAttempts, SettingsLoadRetryDelayMs, Reason );
  Disk              := Text;
end;

function TConfiguration.MergedWithDisk( const Ours: string; const Changed: TArray<string>; out Damage: string ): string;
begin
  Damage            := '';
  var Disk, Reason: string;
  case ReadDisk( Disk, Reason ) of
    sloLoaded:
      Exit( MergeSettingsXml( Ours, Disk, Changed, FBaseline, DocumentText( FDefaults ) ) );
    sloUnreadable:
      begin
        var Moved: string;
        if not QuarantineFile( Filename, Now, Moved ) then
          raise EInOutError.CreateFmt( 'The settings file "%s" is damaged ( %s ) and could not be moved aside: %s',
            [ Filename, Reason, SysErrorMessage( Winapi.Windows.GetLastError ) ] );
        Damage      := Format( 'DDevExtensions found its settings file damaged when it saved your settings:' + sLineBreak + '%s' +
          sLineBreak + sLineBreak + '%s' + sLineBreak + sLineBreak + 'The file has been moved to:' + sLineBreak + '%s' + sLineBreak +
          sLineBreak, [ Filename, Reason, Moved ] );
        Result      := Ours;
      end;
  else
    // Its content may be good: writing ours whole would undo what the other IDE saved there
    raise EInOutError.CreateFmt( 'The settings file "%s" could not be read before saving: %s', [ Filename, Reason ] );
  end;
end;

procedure TConfiguration.SaveToFile( const AFilename: string );
begin
  FXml.SaveToFile( AFilename );
end;

end.
