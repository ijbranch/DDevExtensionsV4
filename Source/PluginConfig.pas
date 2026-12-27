{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit PluginConfig;

/// <summary>
/// XML-backed persistent configuration framework for DDevExtensions plug-ins.
/// Each plug-in derives a class from <see cref="TPluginConfig"/> whose
/// published properties are streamed automatically (via RTTI) into the shared
/// <see cref="TConfiguration"/> document, which lives at
/// <c>%APPDATA%\DDevExtensions\DDevExtensions{IDEVersion}.xml</c>.
/// </summary>
/// <remarks>
/// Use <see cref="TConfiguration.BeginUpdate"/>/<see cref="TConfiguration.EndUpdate"/>
/// to batch many <see cref="TConfiguration.Modified"/> calls into a single
/// disk write.
/// </remarks>

{$I DelphiExtension.inc}

interface

uses
  System.SysUtils, System.Classes, SimpleXmlIntf, TreePages, SettingsDocument;

type
  /// <summary>
  /// Base class for plug-in configuration objects. Streams its published
  /// properties to and from an XML node and registers any option pages with
  /// the IDE's Options dialog ( <c>DDevExtOptionsPages</c> ).
  /// </summary>
  TPluginConfig = class( TComponent )
  private
    /// <summary>Name of the root XML node under which this plug-in's settings are stored.</summary>
    FRootNodeName: string;
    /// <summary>True while <see cref="LoadFromXml"/> is running so setters can suppress side effects.</summary>
    FLoading: Boolean;
  protected
    /// <summary>
    /// Override to return the option-page tree for this plug-in. The default
    /// returns nil (no options page).
    /// </summary>
    /// <returns>The root page of this plug-in's option-page tree, or nil.</returns>
    function GetOptionPages: TTreePage; virtual;
    /// <summary>Override to perform construction-time initialisation before settings are loaded.</summary>
    procedure Init; virtual;
    /// <summary>Registers the result of <see cref="GetOptionPages"/> with the options dialog.</summary>
    procedure RegisterOptionPages; virtual;

    /// <summary>True while <see cref="LoadFromXml"/> is running.</summary>
    property Loading: Boolean read FLoading;
  public
    /// <summary>
    /// Creates the configuration, loads its settings from the shared file and registers option pages.
    /// </summary>
    /// <param name="AFilename">Not used: it named the feature's own settings file, from before every feature shared
    /// one, which no IDE that V4 supports ever had.</param>
    /// <param name="ARootNodeName">Name of the XML root node used for this plug-in's settings.</param>
    constructor Create( const AFilename, ARootNodeName: string ); reintroduce;
    /// <summary>Withdraws this configuration's option pages, so the Options dialog never calls into a freed object.</summary>
    destructor Destroy; override;

    /// <summary>Streams every supported published property of <c>Self</c> into <paramref name="Node"/>.</summary>
    /// <param name="Node">The XML node that receives this plug-in's settings.</param>
    procedure SaveToXml( Node: IXmlNode ); virtual;
    /// <summary>Loads every supported published property of <c>Self</c> from <paramref name="Node"/>.</summary>
    /// <param name="Node">The XML node holding this plug-in's settings.</param>
    procedure LoadFromXml( Node: IXmlNode ); virtual;

    /// <summary>Persists current settings into the shared <see cref="TConfiguration"/> document.</summary>
    procedure Save;

    /// <summary>Name of the XML root node used for this plug-in's settings.</summary>
    property RootNodeName: string read FRootNodeName;
  end;

/// <summary>Lazily creates and returns the global configuration singleton.</summary>
/// <returns>The shared <see cref="TConfiguration"/> instance, created on first call.</returns>
function Configuration: TConfiguration;

/// <summary>The full path of DDevExtensions' settings file, which every <c>TPluginConfig</c> node is kept in, for a
/// message that tells the user where to look.</summary>
/// <returns>The file's path ( <c>%APPDATA%\DDevExtensions\DDevExtensions&lt;IDE&gt;.xml</c> ).</returns>
function ConfigurationFileName: string;

implementation

uses
  DDevExtOptionsPages, IDEUtils, IDEHooks, Main, StartupNotices;

var
  GlobalConfiguration: TConfiguration;

function ConfigurationFileName: string;
begin
  if AppDataDirectory = '' then
    InitAppDataDirectory;
  Result            := AppDataDirectory + '\DDevExtensions' + DelphiVersion + '.xml';
end;

function Configuration: TConfiguration;
begin
  if GlobalConfiguration = nil then
  begin
    if AppDataDirectory = '' then
      InitAppDataDirectory;

    GlobalConfiguration := TConfiguration.Create(
      procedure( AProblem: string )
      begin
        // Read while the IDE loads its experts: a box then would open behind the splash screen
        UserNotices.Add( AProblem, nkWarning );
      end );
    GlobalConfiguration.LoadFromFile( ConfigurationFileName );
  end;
  Result            := GlobalConfiguration;
end;

{ TPluginConfig }

constructor TPluginConfig.Create( const AFilename, ARootNodeName: string );
begin
  inherited Create( nil );
  FRootNodeName     := ARootNodeName;

  Init;

  if Configuration.HasNode( RootNodeName ) then
    LoadFromXml( Configuration.GetNode( RootNodeName ) );
  // Not SaveToXml: its overrides may act on a save
  Configuration.RecordStart( RootNodeName,
    procedure( Node: IXmlNode )
    begin
      SavePropertiesToXml( Self, Node );
    end );

  RegisterOptionPages;
end;

function TPluginConfig.GetOptionPages: TTreePage;
begin
  Result            := nil;
end;

procedure TPluginConfig.Init;
begin
end;

destructor TPluginConfig.Destroy;
begin
  try
    UnregisterOptionPages( GetOptionPages );
  finally
    inherited Destroy;
  end;
end;

procedure TPluginConfig.RegisterOptionPages;
begin
  DDevExtOptionsPages.RegisterOptionPages( GetOptionPages );
end;

procedure TPluginConfig.Save;
begin
  Configuration.Store( FRootNodeName, SaveToXml );
end;

procedure TPluginConfig.SaveToXml( Node: IXmlNode );
begin
  SavePropertiesToXml( Self, Node );
end;

procedure TPluginConfig.LoadFromXml( Node: IXmlNode );
begin
  FLoading          := True;
  try
    if Node <> nil then
      LoadPropertiesFromXml( Self, Node );
  finally
    FLoading        := False;
    Loaded;
  end;
end;

initialization

finalization
  FreeAndNil( GlobalConfiguration );

end.

