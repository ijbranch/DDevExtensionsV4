{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2024 Andreas Hausladen                                            *}
{* (C) 2021-2025 DelphiPraxis                                                 *}
{* (C) 2026 Ian Branch, Claude code                                           *}
{*                                                                            *}
{******************************************************************************}

unit FrmProjectSettingsSetVersioninfo;

/// <summary>
/// Hosts the multi-page "Set Version Info" dialog used to view, set, increment and bulk-apply
/// version-resource fields and the main icon across the projects of the active project group.
/// </summary>

{$I ..\DelphiExtension.inc}

interface

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Vcl.Dialogs, ToolsAPI, Vcl.ComCtrls, Vcl.StdCtrls, Vcl.ExtCtrls, FrmBase, Vcl.Buttons, Vcl.ExtDlgs,
  ProjectResource, IconData, SimpleXmlIntf;

type
  /// <summary>Open-array alias of IOTAProject used to pass several projects through "for in" loops.</summary>
  IOTAProjectArray = array of IOTAProject;

  /// <summary>
  /// Modal dialog used to view, set, increment and bulk-apply VersionInfo string and numeric fields
  /// (and the main icon) across one or more projects.
  /// </summary>
  TFormProjectSettingsSetVersioninfo = class( TFormBase )
    /// <summary>Caption label for the Major file version field.</summary>
    lblFileVersionMajor: TLabel;
    /// <summary>Caption label for the Minor file version field.</summary>
    lblFileVersionMinor: TLabel;
    /// <summary>Caption label for the Release file version field.</summary>
    lblFileVersionRelease: TLabel;
    /// <summary>Edit box bound to udMajor for the file version major component.</summary>
    edtMajor: TEdit;
    /// <summary>Up/down spinner for the file version major component.</summary>
    udMajor: TUpDown;
    /// <summary>Edit box bound to udMinor for the file version minor component.</summary>
    edtMinor: TEdit;
    /// <summary>Up/down spinner for the file version minor component.</summary>
    udMinor: TUpDown;
    /// <summary>Edit box bound to udRelease for the file version release component.</summary>
    edtRelease: TEdit;
    /// <summary>Up/down spinner for the file version release component.</summary>
    udRelease: TUpDown;
    /// <summary>Caption label for the Product Version field.</summary>
    lblProductVersion: TLabel;
    /// <summary>Edit box for the free-text Product Version string.</summary>
    edtProductVersion: TEdit;
    /// <summary>Caption label for the file version block.</summary>
    lblFileVersion: TLabel;
    /// <summary>Container panel for the projects list.</summary>
    pnlProjects: TPanel;
    /// <summary>Caption label for the projects list.</summary>
    lblProjects: TLabel;
    /// <summary>List view of projects.  One is highlighted at a time, the one the fields show; the tick boxes mark several for
    /// apply-to-selected.</summary>
    lvwProjects: TListView;
    /// <summary>Applies the Product Version string to the eligible projects.</summary>
    btnApplyProductVersion: TBitBtn;
    /// <summary>Applies the Major/Minor/Release file version to the eligible projects.</summary>
    btnApplyFileVersion: TBitBtn;
    /// <summary>Caption label for the Product Name field.</summary>
    lblProductName: TLabel;
    /// <summary>Edit box for the free-text Product Name string.</summary>
    edtProductName: TEdit;
    /// <summary>Applies the Product Name string to the eligible projects.</summary>
    btnApplyProductName: TBitBtn;
    /// <summary>Caption label for the Build file version field.</summary>
    lblFileVersionBuild: TLabel;
    /// <summary>Edit box bound to udBuild for the file version build component.</summary>
    edtBuild: TEdit;
    /// <summary>Up/down spinner for the file version build component.</summary>
    udBuild: TUpDown;
    /// <summary>Applies the Build file version to the eligible projects.</summary>
    btnApplyBuild: TBitBtn;
    /// <summary>Date picker for the project's build start date (used by btnDaysbetween).</summary>
    dtpStartDay: TDateTimePicker;
    /// <summary>Computes the number of days between dtpStartDay and today.</summary>
    btnDaysbetween: TBitBtn;
    /// <summary>Read-only edit displaying the days-between result.</summary>
    edtDaysBetween: TEdit;
    /// <summary>Timer that hides the "applied" notification label after a short delay.</summary>
    TimerAppliedHide: TTimer;
    /// <summary>Caption label for dtpStartDay.</summary>
    lblStartDay: TLabel;
    /// <summary>Page control hosting the Set, Increment and Main Icon tabs.</summary>
    pgcPages: TPageControl;
    /// <summary>Tab page for the "Set Version Info" UI.</summary>
    tsSetVersionInfo: TTabSheet;
    /// <summary>Left container panel hosting the projects list.</summary>
    pnlLeft: TPanel;
    /// <summary>Bottom strip panel hosting the close button and applied notification.</summary>
    pnlBottom: TPanel;
    /// <summary>Visual divider above the bottom strip.</summary>
    bvlDivider: TBevel;
    /// <summary>Transient label that confirms an Apply has just succeeded.</summary>
    lblApplied: TLabel;
    /// <summary>Close button for the dialog.</summary>
    btnClose: TBitBtn;
    /// <summary>Tab page for the "Increment Version Info" UI.</summary>
    tsIncrementVersionInfo: TTabSheet;
    /// <summary>Main client panel for the Increment tab.</summary>
    pnlClient: TPanel;
    /// <summary>Increment Major component on Execute.</summary>
    cbxIncMajor: TCheckBox;
    /// <summary>Increment Minor component on Execute.</summary>
    cbxIncMinor: TCheckBox;
    /// <summary>Increment Release component on Execute.</summary>
    cbxIncRelease: TCheckBox;
    /// <summary>Increment Build component on Execute.</summary>
    cbxIncBuild: TCheckBox;
    /// <summary>Reset Minor to zero when Major is incremented.</summary>
    cbxZeroMinor: TCheckBox;
    /// <summary>Reset Release to zero when Major is incremented.</summary>
    cbxZeroRelease: TCheckBox;
    /// <summary>Reset Release to zero when Minor is incremented.</summary>
    cbxZeroRelease2: TCheckBox;
    /// <summary>Performs the configured version increment on the eligible projects.</summary>
    btnExecuteIncrement: TBitBtn;
    /// <summary>If checked, Apply only affects projects whose row is checked.</summary>
    cbxApplyToSelectedOnly: TCheckBox;
    /// <summary>Edit box bound to udIncMajor (increment-by amount for Major).</summary>
    edtIncMajor: TEdit;
    /// <summary>Up/down spinner for the increment-by amount for Major.</summary>
    udIncMajor: TUpDown;
    /// <summary>Edit box bound to udIncMinor (increment-by amount for Minor).</summary>
    edtIncMinor: TEdit;
    /// <summary>Up/down spinner for the increment-by amount for Minor.</summary>
    udIncMinor: TUpDown;
    /// <summary>Edit box bound to udIncRelease (increment-by amount for Release).</summary>
    edtIncRelease: TEdit;
    /// <summary>Up/down spinner for the increment-by amount for Release.</summary>
    udIncRelease: TUpDown;
    /// <summary>Edit box bound to udIncBuild (increment-by amount for Build).</summary>
    edtIncBuild: TEdit;
    /// <summary>Up/down spinner for the increment-by amount for Build.</summary>
    udIncBuild: TUpDown;
    /// <summary>Caption label for the Company Name field.</summary>
    lblCompanyName: TLabel;
    /// <summary>Edit box for the free-text Company Name string.</summary>
    edtCompanyName: TEdit;
    /// <summary>Applies the Company Name string to the eligible projects.</summary>
    btnApplyCompanyName: TBitBtn;
    /// <summary>Caption label for the Legal Copyright field.</summary>
    lblLegalCopyright: TLabel;
    /// <summary>Edit box for the free-text Legal Copyright string.</summary>
    edtLegalCopyright: TEdit;
    /// <summary>Applies the Legal Copyright string to the eligible projects.</summary>
    btnApplyLegalCopyright: TBitBtn;
    /// <summary>Tab page for the "Main Icon" UI.</summary>
    tsMainIcon: TTabSheet;
    /// <summary>Caption label for the icon images list.</summary>
    lblMainIcons: TLabel;
    /// <summary>Saves the loaded icon to the eligible projects' main icon resource.</summary>
    btnApplyMainIcon: TBitBtn;
    /// <summary>Loads a new icon from a file into FIcon.</summary>
    btnLoadMainIcon: TBitBtn;
    /// <summary>Common Open dialog used to pick an icon file.</summary>
    dlgOpenMainIcon: TOpenPictureDialog;
    /// <summary>Paint box that previews the currently selected icon image.</summary>
    pbxMainIcon: TPaintBox;
    /// <summary>List of images contained in the loaded icon (size/colour-depth).</summary>
    lbxMainIcons: TListBox;
    /// <summary>Clears the loaded icon (FIcon).</summary>
    btnRemoveMainIcon: TBitBtn;
    /// <summary>Help text describing how to change the main icon.</summary>
    lblChangeMainIcon: TLabel;
    /// <summary>If checked, version writes apply to all build configurations/platforms.</summary>
    cbxApplyToAllPlatforms: TCheckBox;
    /// <summary>Caption label for the Legal Trademarks field.</summary>
    lblLegalTrademarks: TLabel;
    /// <summary>Edit box for the free-text Legal Trademarks string.</summary>
    edtLegalTrademarks: TEdit;
    /// <summary>Applies the Legal Trademarks string to the eligible projects.</summary>
    btnApplyLegalTrademarks: TBitBtn;
    /// <summary>Caption label for the File Description field.</summary>
    LblFileDescription: TLabel;
    /// <summary>Edit box for the free-text File Description string.</summary>
    edtFileDescription: TEdit;
    /// <summary>Applies the File Description string to the eligible projects.</summary>
    btnApplyFileDescription: TBitBtn;
    /// <summary>Caption label for the Internal Name field.</summary>
    LblInternalName: TLabel;
    /// <summary>Edit box for the free-text Internal Name string.</summary>
    edtInternalName: TEdit;
    /// <summary>Applies the Internal Name string to the eligible projects.</summary>
    btnApplyInternalName: TBitBtn;
    /// <summary>Caption label for the Original Filename field.</summary>
    LblOriginalFilename: TLabel;
    /// <summary>Edit box for the free-text Original Filename string.</summary>
    edtOriginalFilename: TEdit;
    /// <summary>Applies the Original Filename string to the eligible projects.</summary>
    btnApplyOriginalFilename: TBitBtn;
    /// <summary>Caption label for the Comments field.</summary>
    LblComment: TLabel;
    /// <summary>Edit box for the free-text Comments string.</summary>
    edtComments: TEdit;
    /// <summary>Applies the Comments string to the eligible projects.</summary>
    btnApplyComments: TBitBtn;
    /// <summary>Sets each project's Original Filename to its target output file name.</summary>
    btnApplyAutoSetOriginalFilename: TBitBtn;
    /// <summary>Reflects the OnExit of an edit field into its corresponding TUpDown spinner.</summary>
    /// <param name="Sender">The version edit box being left.</param>
    procedure edtFileVersionExit( Sender: TObject );
    /// <summary>Loads the version-info fields for the newly selected project.</summary>
    /// <param name="Sender">The projects list view.</param>
    /// <param name="Item">The item whose selection changed.</param>
    /// <param name="Selected">True when Item became selected, False when it lost the selection.</param>
    procedure lvwProjectsSelectItem( Sender: TObject; Item: TListItem; Selected: Boolean );
    /// <summary>Greys out projects without a valid VersionInfo resource on non-icon tabs.</summary>
    /// <param name="Sender">The projects list view.</param>
    /// <param name="Item">The item about to be drawn.</param>
    /// <param name="State">The item's draw state (not used).</param>
    /// <param name="DefaultDraw">Always set True so the list view draws the item itself.</param>
    procedure lvwProjectsCustomDrawItem( Sender: TCustomListView;
      Item: TListItem; State: TCustomDrawState; var DefaultDraw: Boolean );
    /// <summary>Generic Apply handler that writes the corresponding string field to the projects.</summary>
    /// <param name="Sender">The Apply button clicked; it selects which version string is written.</param>
    /// <exception cref="Exception">Sender is not one of the known string Apply buttons (a programming error).</exception>
    /// <exception cref="EProgrammerNotFound">An Apply button that is not handled, or has no text box: a fault in the plug-in itself.</exception>
    procedure btnApplyStringClick( Sender: TObject );
    /// <summary>Applies the file version triplet (Major/Minor/Release) to the projects.</summary>
    /// <param name="Sender">The Apply File Version button.</param>
    procedure btnApplyFileVersionClick( Sender: TObject );
    /// <summary>Computes today minus the start day and writes the value to edtDaysBetween.</summary>
    /// <param name="Sender">The Days Between button.</param>
    procedure btnDaysbetweenClick( Sender: TObject );
    /// <summary>Hides the "applied" notification when the timer elapses.</summary>
    /// <param name="Sender">The hide timer.</param>
    procedure TimerAppliedHideTimer( Sender: TObject );
    /// <summary>Applies the Build component of the file version to the projects.</summary>
    /// <param name="Sender">The Apply Build button.</param>
    procedure btnApplyBuildClick( Sender: TObject );
    /// <summary>Initialises FIcon, sets default tab and adjusts platform check visibility.</summary>
    /// <param name="Sender">The form being created.</param>
    procedure FormCreate( Sender: TObject );
    /// <summary>Enables/disables Major-related sub-options based on cbxIncMajor.</summary>
    /// <param name="Sender">The Increment Major checkbox.</param>
    procedure cbxIncMajorClick( Sender: TObject );
    /// <summary>Enables/disables Minor-related sub-options based on cbxIncMinor.</summary>
    /// <param name="Sender">The Increment Minor checkbox.</param>
    procedure cbxIncMinorClick( Sender: TObject );
    /// <summary>Performs the configured version increment across the eligible projects.</summary>
    /// <param name="Sender">The Execute Increment button.</param>
    procedure btnExecuteIncrementClick( Sender: TObject );
    /// <summary>Toggles the apply-to-selected-only mode and updates UI accordingly.</summary>
    /// <param name="Sender">The Apply to Selected Only checkbox.</param>
    procedure cbxApplyToSelectedOnlyClick( Sender: TObject );
    /// <summary>Enables/disables Release-related sub-options based on cbxIncRelease.</summary>
    /// <param name="Sender">The Increment Release checkbox.</param>
    procedure cbxIncReleaseClick( Sender: TObject );
    /// <summary>Enables/disables Build-related sub-options based on cbxIncBuild.</summary>
    /// <param name="Sender">The Increment Build checkbox.</param>
    procedure cbxIncBuildClick( Sender: TObject );
    /// <summary>Re-evaluates the increment options when a "set to zero" box changes.</summary>
    /// <param name="Sender">The check box clicked.</param>
    procedure cbxZeroClick( Sender: TObject );
    /// <summary>Loads a new icon from disk into FIcon.</summary>
    /// <param name="Sender">The Load Icon button.</param>
    procedure btnLoadMainIconClick( Sender: TObject );
    /// <summary>Writes the loaded icon to the eligible projects' main icon resource.</summary>
    /// <param name="Sender">The Apply Icon button.</param>
    procedure btnApplyMainIconClick( Sender: TObject );
    /// <summary>Refreshes the icon preview when a different icon image is selected.</summary>
    /// <param name="Sender">The icon-images list box.</param>
    procedure lbxMainIconsClick( Sender: TObject );
    /// <summary>Frees FIcon when the form is destroyed.</summary>
    /// <param name="Sender">The form being destroyed.</param>
    procedure FormDestroy( Sender: TObject );
    /// <summary>Renders the currently selected icon image inside pbxMainIcon.</summary>
    /// <param name="Sender">The icon preview paint box.</param>
    procedure pbxMainIconPaint( Sender: TObject );
    /// <summary>Clears the loaded icon and updates the preview.</summary>
    /// <param name="Sender">The Remove Icon button.</param>
    procedure btnRemoveMainIconClick( Sender: TObject );
    /// <summary>Triggers a redraw of lvwProjects when the active page changes.</summary>
    /// <param name="Sender">The page control.</param>
    procedure pgcPagesChange( Sender: TObject );
    /// <summary>Sets each project's Original Filename to ExtractFileName(TargetName).</summary>
    /// <param name="Sender">The Auto-set Original Filename button.</param>
    procedure btnApplyAutoSetOriginalFilenameClick( Sender: TObject );
  private
    /// <summary>Working icon resource used by the Main Icon tab.</summary>
    FIcon: TIconResource;
    /// <summary>True while UpdateIncrementControls runs, whose own changes to Checked click the boxes again.</summary>
    FUpdatingIncrement: Boolean;
    /// <summary>True once a project with version info has filled the fields; while False their blanks are nobody's values.</summary>
    FVersionShown: Boolean;
    /// <summary>The project the fields were filled from, which stays when it is no longer selected; nil before the first.
    /// </summary>
    FShownProject: IOTAProject;
    /// <summary>True after Remove Icon: an empty FIcon is then meant to be applied.</summary>
    FRemoveIcon: Boolean;
    /// <summary>The projects the Apply under way failed for, a line each; empty when none did.</summary>
    FFailures: string;
    /// <summary>Why the selected project's icon is not shown; empty when it is, or when it has none.</summary>
    FIconProblem: string;
    /// <summary>Populates the projects list, runs the dialog and persists settings on close.</summary>
    /// <param name="Projects">The projects to list (IOTAProject references).</param>
    /// <returns>True if the user closed the dialog with OK.</returns>
    function DoExecute( Projects: TInterfaceList ): Boolean; virtual;
    /// <summary>Returns the file creation date/time of the project's main file.</summary>
    /// <param name="Project">The project whose main file is examined; may be nil.</param>
    /// <returns>The local creation date and time of the project file, or today's date when Project is nil or its file is not found.</returns>
    function GetStartDateTimeOf( const Project: IOTAProject ): TDateTime;
    /// <summary>Loads persisted dialog settings (apply-to-selected and platform flags).</summary>
    procedure LoadSettings;
    /// <summary>Saves persisted dialog settings (apply-to-selected and platform flags).</summary>
    procedure SaveSettings;
    /// <summary>Writes the form's options into a node.</summary>
    /// <param name="ANode">The node.</param>
    procedure WriteSettings( ANode: IXmlNode );
    /// <summary>Shows a project's file version in its four fields.</summary>
    /// <param name="AVersion">The project's version info.</param>
    procedure ShowVersionNumbers( const AVersion: TProjectVersion );
    /// <summary>Tells whether the listed project has version info.</summary>
    /// <param name="AItem">The project's line in the list.</param>
    /// <returns>True when its version info can be read and written.</returns>
    function HasVersionInfo( const AItem: TListItem ): Boolean;
    /// <summary>Returns the projects the current Apply is for: all, or only the checked ones in apply-to-selected mode,
    /// falling back to the highlighted project, the one the fields show, when none is checked.</summary>
    /// <param name="ANeedsVersionInfo">True to leave out projects without version info; False for the main icon, which
    /// does not need it.</param>
    /// <returns>The projects; may be empty.</returns>
    function GetApplyProjects( ANeedsVersionInfo: Boolean ): IOTAProjectArray;
    /// <summary>Shows the project's main icon on the Main Icon tab, or why it cannot be shown.</summary>
    /// <param name="AProject">The project.</param>
    procedure ShowProjectIcon( const AProject: IOTAProject );
    /// <summary>Returns the currently selected project if it has a valid VersionInfo resource.</summary>
    /// <returns>The selected project, or nil when nothing is selected or it has no valid VersionInfo resource.</returns>
    function GetSelectedApplyProject: IOTAProject;
    /// <summary>Reads a project's version info; one that cannot be read counts as having none.</summary>
    /// <param name="AProject">The project.</param>
    /// <param name="AProblem">Why it cannot be read; '' when it can.</param>
    /// <returns>The version info; <c>Valid</c> is False when the project has none, or it cannot be read.</returns>
    function ReadVersion( const AProject: IOTAProject; out AProblem: string ): TProjectVersion;
    /// <summary>Notes that a project could not be changed, so the others still are; <c>ApplyFinished</c> names it.</summary>
    /// <param name="AProject">The project.</param>
    /// <param name="AError">What went wrong.</param>
    procedure ProjectFailed( const AProject: IOTAProject; const AError: Exception );
    /// <summary>Enables the increment options and clears those the "set to zero" choices rule out.</summary>
    procedure UpdateIncrementControls;
  protected
    /// <summary>Refreshes the Main Icon preview and the icon-images list.</summary>
    procedure UpdateMainIconPreview;
    /// <summary>Recomputes which Apply buttons are enabled based on the current state.</summary>
    procedure UpdateActions; override;
    /// <summary>Shows the transient "applied" notification with the supplied (or default) text, and names the projects that
    /// could not be changed.</summary>
    /// <param name="Text">The message to show; empty says that the versioninfo was updated and has to be saved.</param>
    procedure ApplyFinished( const Text: string = '' );
    /// <summary>Says that the version was applied, or that every project already had the values.</summary>
    /// <param name="AChanged">How many projects were changed.</param>
    procedure VersionApplied( AChanged: Integer );
    /// <summary>The spin button of a number field, found by its name ( udMajor for edtMajor ).</summary>
    /// <param name="AEdit">The field.</param>
    /// <returns>The spin button.</returns>
    function UpDownOf( const AEdit: TEdit ): TUpDown;
    /// <summary>Checks that the fields hold numbers their spin buttons take.  Names the first that does not, and puts the caret there: its
    /// spin button still has the last number that could be read, which would be applied in its place.</summary>
    /// <param name="AEdits">The fields to check.</param>
    /// <returns>True when each holds a whole number in its spin button's range.</returns>
    function VersionNumbersReadable( const AEdits: array of TEdit ): Boolean;
    /// <summary>Checks that a text can be stored as version information, and says so when it cannot.</summary>
    /// <param name="AText">The text.</param>
    /// <param name="AEdit">The field to put the caret in when it cannot; nil when the text was not typed.</param>
    /// <returns>True when the text can be stored.</returns>
    function VersionTextUsable( const AText: string; AEdit: TEdit ): Boolean;
  public
    /// <summary>Creates the form, runs the dialog over the supplied projects and frees the form.</summary>
    /// <param name="Projects">Projects whose version info should be edited.</param>
    /// <returns>True if the user confirmed with OK.</returns>
    class function Execute( Projects: TInterfaceList ): Boolean;
  end;

/// <summary>Plugin entry point that creates or frees the global TVersionInfoHandler.</summary>
/// <param name="Unload">False to create the plugin object at start-up; True to free it at shutdown.</param>
procedure InitPlugin( Unload: Boolean );

implementation

uses
  IDEUtils, IDEHooks, Hooking, DtmImages, VersionInfoKeys,
  Vcl.ActnList, Vcl.Menus, AppConsts, ToolsAPIHelpers, System.DateUtils, System.Math, PluginConfig;

{$R *.dfm}

const
  /// <summary>Ends the message after a change: it is only in the open projects until they are saved.</summary>
  SaveAdvice        = 'Save the projects to keep it.';

type
  TVersionInfoHandler = class( TComponent )
  private
    FMenuItemSetVersionInfo: TMenuItem;
    FActionSetVersionInfo: TAction;
    FActionList: TActionList;
  public
    constructor Create( AOwner: TComponent ); override;

    procedure DoUpdateSetVersionInfo( Sender: TObject = nil );
    procedure DoSetVersionInfo( Sender: TObject = nil );
  end;

var
  VersionInfoHandler: TVersionInfoHandler;

procedure InitPlugin( Unload: Boolean );
begin
  if not Unload then
    VersionInfoHandler := TVersionInfoHandler.Create( nil )
  else
    FreeAndNil( VersionInfoHandler );
end;

{ TVersionInfoHandler }

constructor TVersionInfoHandler.Create( AOwner: TComponent );
var
  ProjectMenu       : TMenuItem;
begin
  inherited Create( AOwner );
  FActionList       := TActionList.Create( Self );
  FActionList.Images := DataModuleImages.imlIcons;

  ProjectMenu       := FindMenuItem( 'ProjectMenu' );
  if ProjectMenu <> nil then
  begin
    { "Set Versioninfo..." }
    FActionSetVersionInfo := TAction.Create( Self );
    FActionSetVersionInfo.ActionList := FActionList;
    FActionSetVersionInfo.Caption := sMenuItemSetVersionInfo;
    FActionSetVersionInfo.OnUpdate := DoUpdateSetVersionInfo;
    FActionSetVersionInfo.OnExecute := DoSetVersionInfo;
    FActionSetVersionInfo.ImageIndex := 7;

    FMenuItemSetVersionInfo := TMenuItem.Create( Self );
    FMenuItemSetVersionInfo.Name := 'ProjectSetVersionInfoItem';
    FMenuItemSetVersionInfo.Action := FActionSetVersionInfo;

    { add menu items }
    ProjectMenu.Add( FMenuItemSetVersionInfo );
  end;
end;

procedure TVersionInfoHandler.DoUpdateSetVersionInfo( Sender: TObject );
var
  Group             : IOTAProjectGroup;
begin
  Group             := GetActiveProjectGroup;
  FActionSetVersionInfo.Enabled := ( Group <> nil ) and ( Group.ProjectCount > 0 )
    and ( GetActiveProject <> nil )
    and ( ( GetActiveProject.GetPersonality = sDelphiPersonality ) or
    ( GetActiveProject.GetPersonality = sCBuilderPersonality ) );
end;

procedure TVersionInfoHandler.DoSetVersionInfo( Sender: TObject );
var
  I                 : Integer;
  List              : TInterfaceList;
  Group             : IOTAProjectGroup;
begin
  Group             := GetActiveProjectGroup;
  if Assigned( Group ) then
  begin
    List            := TInterfaceList.Create;
    try
      for I := 0 to Group.ProjectCount - 1 do
      begin
        var Project := Group.Projects[ I ];
        if Project <> nil then // a member the IDE could not load
          List.Add( Project );
      end;
      if List.Count > 0 then
        TFormProjectSettingsSetVersioninfo.Execute( List );
    finally
      List.Free;
    end;
  end;
end;

{ TFormProjectSettingsSetVersioninfo }

class function TFormProjectSettingsSetVersioninfo.Execute( Projects: TInterfaceList ): Boolean;
begin
  var Dialog        := Self.Create( nil );
  try
    Result          := Dialog.DoExecute( Projects );
  finally
    Dialog.Free;
  end;
end;

function TFormProjectSettingsSetVersioninfo.DoExecute( Projects: TInterfaceList ): Boolean;
var
  I                 : Integer;
  Version           : TProjectVersion;
  Problem           : string;
  Item              : TListItem;
  Project           : IOTAProject;
begin
  LoadSettings;

  lvwProjects.Items.BeginUpdate;
  try
    lvwProjects.Items.Clear;
    for I := 0 to Projects.Count - 1 do
    begin
      Project       := IOTAProject( Projects[ I ] );
      Item          := lvwProjects.Items.Add;
      Item.Caption  := ExtractFileName( Project.FileName );
      Item.Data     := Pointer( Project );
      Version       := ReadVersion( Project, Problem );
      if Version.Valid then
      begin
        Item.SubItems.Add( '' );
        Item.ImageIndex := 4;
      end
      else
      begin
        if Problem = '' then
          Item.SubItems.Add( 'no resource' )
        else
          Item.SubItems.Add( 'cannot be read: ' + Problem );
        Item.ImageIndex := 8;
      end;
    end;
    if lvwProjects.Items.Count > 0 then
      lvwProjects.Selected := lvwProjects.Items[ 0 ];
  finally
    lvwProjects.Items.EndUpdate;
  end;
  Result            := ShowModal = mrOk;

  // The projects are changed by now: a settings file that cannot be written must not take the result with it
  var SaveProblem   := '';
  Configuration.BeginUpdate;
  try
    SaveSettings;
  finally
    SaveProblem     := Configuration.EndUpdateReportingFailure;
  end;
  if SaveProblem <> '' then
    MessageDlg( 'The choices in the Set Project Versioninfo window could not be saved.  The projects are not affected.' +
      #13#10#13#10 + SaveProblem, mtWarning, [ mbOK ], 0 );
end;

procedure TFormProjectSettingsSetVersioninfo.SaveSettings;
begin
  Configuration.Store( 'ProjectSetVersionInfo', WriteSettings );
end;

procedure TFormProjectSettingsSetVersioninfo.WriteSettings( ANode: IXmlNode );
begin
  ANode.Attributes[ 'ApplyToSelected' ] := cbxApplyToSelectedOnly.Checked;
  ANode.Attributes[ 'ApplyToAllPlatforms' ] := cbxApplyToAllPlatforms.Checked;
end;

procedure TFormProjectSettingsSetVersioninfo.LoadSettings;
var
  Node              : IXmlNode;
begin
  Node              := Configuration.FindNode( 'ProjectSetVersionInfo' );
  if Node <> nil then
  begin
    cbxApplyToSelectedOnly.Checked := VarToBoolDef( Node.Attributes[ 'ApplyToSelected' ], False );
    cbxApplyToAllPlatforms.Checked := VarToBoolDef( Node.Attributes[ 'ApplyToAllPlatforms' ], False );
  end;
  Configuration.RecordStart( 'ProjectSetVersionInfo', WriteSettings );

  cbxApplyToSelectedOnlyClick( cbxApplyToSelectedOnly );
end;

function TFormProjectSettingsSetVersioninfo.HasVersionInfo( const AItem: TListItem ): Boolean;
begin
  Result            := ( AItem.SubItems.Count = 0 ) or ( AItem.SubItems[ 0 ] = '' );
end;

function TFormProjectSettingsSetVersioninfo.GetSelectedApplyProject: IOTAProject;
begin
  Result            := nil;
  if ( lvwProjects.Selected <> nil ) and HasVersionInfo( lvwProjects.Selected ) then
    Result          := IOTAProject( lvwProjects.Selected.Data );
end;

function TFormProjectSettingsSetVersioninfo.GetApplyProjects( ANeedsVersionInfo: Boolean ): IOTAProjectArray;
begin
  Result            := nil;
  var AnyTicked     := False;
  for var I := 0 to lvwProjects.Items.Count - 1 do
  begin
    var Item        := lvwProjects.Items[ I ];
    AnyTicked       := AnyTicked or Item.Checked;
    if ( HasVersionInfo( Item ) or not ANeedsVersionInfo ) and ( Item.Checked or not cbxApplyToSelectedOnly.Checked ) then
      Result        := Result + [ IOTAProject( Item.Data ) ];
  end;

  // Nothing ticked: the project highlighted in the list is meant, never in the place of a ticked one without version info
  var Selected      := lvwProjects.Selected;
  if not AnyTicked and cbxApplyToSelectedOnly.Checked and ( Selected <> nil ) and
    ( HasVersionInfo( Selected ) or not ANeedsVersionInfo ) then
    Result          := [ IOTAProject( Selected.Data ) ];
end;

function TFormProjectSettingsSetVersioninfo.GetStartDateTimeOf( const Project: IOTAProject ): TDateTime;
var
  sh                : THandle;
  Data              : TWin32FindData;
  LocalFileTime     : TFileTime;
  SystemTime        : TSystemTime;
begin
  Result            := Date;
  if Project <> nil then
  begin
    { Get file creation time }
    sh              := FindFirstFile( PChar( Project.FileName ), Data );
    if sh <> INVALID_HANDLE_VALUE then
    begin
      Winapi.Windows.FindClose( sh );
      FileTimeToLocalFileTime( Data.ftCreationTime, LocalFileTime );
      FileTimeToSystemTime( LocalFileTime, SystemTime );
      Result := EncodeDate( SystemTime.wYear, SystemTime.wMonth, SystemTime.wDay ) +
        EncodeTime( SystemTime.wHour, SystemTime.wMinute, SystemTime.wSecond, SystemTime.wMilliseconds );
    end
  end;
end;

procedure TFormProjectSettingsSetVersioninfo.ShowVersionNumbers( const AVersion: TProjectVersion );

  // The text as well: an up-down whose position does not change leaves its edit alone, blank as it may be
  procedure Show( const AUpDown: TUpDown; const AEdit: TEdit; const AValue: Integer );
  begin
    AUpDown.Position := AValue;
    AEdit.Text      := IntToStr( AValue );
  end;

begin
  Show( udMajor, edtMajor, AVersion.FileVersion.Major );
  Show( udMinor, edtMinor, AVersion.FileVersion.Minor );
  Show( udRelease, edtRelease, AVersion.FileVersion.Release );
  Show( udBuild, edtBuild, AVersion.FileVersion.Build );
end;

procedure TFormProjectSettingsSetVersioninfo.lvwProjectsSelectItem(
  Sender: TObject; Item: TListItem; Selected: Boolean );
var
  Version           : TProjectVersion;
  Problem           : string;
begin
  if csDestroying in ComponentState then
    Exit;
  // Deselection keeps what the fields show: they were reset to 1.0.0.0 and empty texts, which Apply to all, pressed
  // with nothing selected, then wrote to every project
  if not Selected then
    Exit;

  Version           := ReadVersion( IOTAProject( Item.Data ), Problem ); // the list says so when it cannot be read
  if Version.Valid then
  begin
    ShowVersionNumbers( Version );
    edtProductVersion.Text := Version.ProductVersionStr;
    edtProductName.Text := Version.ProductName;
    edtCompanyName.Text := Version.CompanyName;
    edtLegalCopyright.Text := Version.LegalCopyright;
    edtLegalTrademarks.Text := Version.LegalTrademarks;
    edtFileDescription.Text := Version.FileDescription;
    edtInternalName.Text := Version.InternalName;
    edtOriginalFilename.Text := Version.OriginalFilename;
    edtComments.Text := Version.Comments;
  end
  else
  begin
    // Nothing to show: numbers filled in here ( 1.0.0.0 ) were written to every project by Apply to all.
    edtMajor.Text   := '';
    edtMinor.Text   := '';
    edtRelease.Text := '';
    edtBuild.Text   := '';
    edtProductVersion.Text := '';
    edtProductName.Text := '';
    edtCompanyName.Text := '';
    edtLegalCopyright.Text := '';
    edtLegalTrademarks.Text := '';
    edtFileDescription.Text := '';
    edtInternalName.Text := '';
    edtOriginalFilename.Text := '';
    edtComments.Text := '';
  end;
  // The day belongs to the project, with version info or without; the count of days was the other project's
  dtpStartDay.Date  := GetStartDateTimeOf( IOTAProject( Item.Data ) );
  edtDaysBetween.Text := '';
  FVersionShown     := Version.Valid;
  FShownProject     := IOTAProject( Item.Data );
  ShowProjectIcon( IOTAProject( Item.Data ) );
end;

function TFormProjectSettingsSetVersioninfo.ReadVersion( const AProject: IOTAProject; out AProblem: string ): TProjectVersion;
begin
  AProblem          := '';
  try
    Result          := GetProjectVersion( AProject );
  except
    on E: Exception do // whatever the IDE raises for this project: the others are still to be shown
    begin
      Result        := Default( TProjectVersion );
      AProblem      := E.Message;
    end;
  end;
end;

procedure TFormProjectSettingsSetVersioninfo.ProjectFailed( const AProject: IOTAProject; const AError: Exception );
begin
  FFailures         := FFailures + sLineBreak + '    ' + ExtractFileName( AProject.FileName ) + ': ' + AError.Message;
end;

procedure TFormProjectSettingsSetVersioninfo.ShowProjectIcon( const AProject: IOTAProject );
begin
  FRemoveIcon       := False;
  FIconProblem      := '';
  // A project may name an icon file that is gone or damaged, or refuse to be read: say so in the preview, and go on showing the
  // project.
  try
    FIcon.LoadFromProjectResource( AProject );
  except
    on E: Exception do
      FIconProblem  := 'The project''s icon cannot be shown.' + sLineBreak + E.Message;
  end;
  UpdateMainIconPreview;
end;

procedure TFormProjectSettingsSetVersioninfo.pbxMainIconPaint( Sender: TObject );
var
  Ico               : HICON;
  Index             : Integer;
  Item              : TIconResourceItem;
  R                 : TRect;
begin
  if FIconProblem <> '' then
  begin
    R               := pbxMainIcon.ClientRect;
    pbxMainIcon.Canvas.TextRect( R, FIconProblem, [ tfWordBreak, tfNoPrefix ] );
    Exit;
  end;
  Index             := lbxMainIcons.ItemIndex;
  if Index = -1 then
    Index           := 0;
  if Index >= FIcon.Count then
    Exit;
  Ico               := FIcon.GetPaintIcon( Index );
  if Ico = 0 then
    Exit;

  Item              := FIcon.Images[ Index ];

  R                 := Rect( 0, 0, Max( 48, Item.Width ), Max( 48, Item.Height ) );
  InflateRect( R, 4, 4 );
  OffsetRect( R, -R.Left, -R.Top );

  if Ico <> 0 then
    DrawIconEx(
      pbxMainIcon.Canvas.Handle,
      R.Left + ( R.Right - R.Left - Item.Width ) div 2,
      R.Top + ( R.Bottom - R.Top - Item.Height ) div 2,
      Ico, Item.Width, Item.Height, 0, 0, DI_NORMAL
      );

  { Border }
  Inc( R.Right );
  Inc( R.Bottom );
  pbxMainIcon.Canvas.Brush.Style := bsClear;
  pbxMainIcon.Canvas.Pen.Color := $FF9933;
  pbxMainIcon.Canvas.Pen.Width := 2;
  pbxMainIcon.Canvas.RoundRect( R, 8, 8 );
  pbxMainIcon.Canvas.Pen.Width := 1;
  InflateRect( R, -1, -1 );
  pbxMainIcon.Canvas.RoundRect( R, 7, 7 );
end;

procedure TFormProjectSettingsSetVersioninfo.pgcPagesChange( Sender: TObject );
begin
  lvwProjects.Invalidate;
end;

procedure TFormProjectSettingsSetVersioninfo.lbxMainIconsClick( Sender: TObject );
begin
  pbxMainIcon.Invalidate;
end;

procedure TFormProjectSettingsSetVersioninfo.lvwProjectsCustomDrawItem(
  Sender: TCustomListView; Item: TListItem; State: TCustomDrawState;
  var DefaultDraw: Boolean );
begin
  DefaultDraw       := True;
  if ( Item.SubItems.Count > 0 ) and ( Item.SubItems[ 0 ] <> '' ) and ( pgcPages.ActivePage <> tsMainIcon ) then
    Sender.Canvas.Font.Color := clSilver;
end;

procedure TFormProjectSettingsSetVersioninfo.btnApplyStringClick( Sender: TObject );

  function GetVersionPString( var {ref} Version: TProjectVersion; out AField: TProjectVersionField ): PString;
  begin
    if Sender = btnApplyProductName then
    begin
      Result        := @Version.ProductName;
      AField        := pvfProductName;
    end
    else if Sender = btnApplyProductVersion then
    begin
      Result        := @Version.ProductVersionStr;
      AField        := pvfProductVersion;
    end
    else if Sender = btnApplyCompanyName then
    begin
      Result        := @Version.CompanyName;
      AField        := pvfCompanyName;
    end
    else if Sender = btnApplyLegalCopyright then
    begin
      Result        := @Version.LegalCopyright;
      AField        := pvfLegalCopyright;
    end
    else if Sender = btnApplyLegalTrademarks then
    begin
      Result        := @Version.LegalTrademarks;
      AField        := pvfLegalTrademarks;
    end
    else if Sender = btnApplyFileDescription then
    begin
      Result        := @Version.FileDescription;
      AField        := pvfFileDescription;
    end
    else if Sender = btnApplyInternalName then
    begin
      Result        := @Version.InternalName;
      AField        := pvfInternalName;
    end
    else if Sender = btnApplyComments then
    begin
      Result        := @Version.Comments;
      AField        := pvfComments;
    end
    else if Sender = btnApplyOriginalFilename then
    begin
      Result        := @Version.OriginalFilename;
      AField        := pvfOriginalFilename;
    end
    else
      raise EProgrammerNotFound.CreateFmt( 'Unhandled Apply button: %s', [ ( Sender as TComponent ).Name ] );
  end;

var
  Version           : TProjectVersion;
  Value             : string;
  Edit              : TEdit;
  EditName          : string;
  P                 : PString;
  Field             : TProjectVersionField;
  Project           : IOTAProject;
  Projects          : IOTAProjectArray;
begin
  EditName          := 'edt' + Copy( ( Sender as TComponent ).Name, Length( 'btnApply' ) + 1, MaxInt );
  Edit              := FindComponent( EditName ) as TEdit;
  if Edit = nil then
    raise EProgrammerNotFound.CreateFmt( 'No text box %s for the Apply button', [ EditName ] );

  Value             := Trim( Edit.Text );
  if not VersionTextUsable( Value, Edit ) then
    Exit;
  if Sender = btnApplyOriginalFilename then // Apply to this
  begin
    Project         := GetSelectedApplyProject( );
    if Project <> nil then
      Projects      := IOTAProjectArray.Create( Project )
    else
      Projects      := nil;
  end
  else
    Projects        := GetApplyProjects( True );

  var Changed       := 0;
  for Project in Projects do
  begin
    try
      Version       := GetProjectVersion( Project );
      if Version.Valid then
      begin
        P           := GetVersionPString( Version, Field );
        // No test against the active configuration's value: another configuration may differ, and SetProjectVersion
        // writes only the configurations whose value differs.
        P^          := Value;
        if SetProjectVersion( Project, Version, cbxApplyToAllPlatforms.Checked, [ Field ] ) then
          Inc( Changed );
      end;
    except
      on E: Exception do
        ProjectFailed( Project, E );
    end;
  end;
  VersionApplied( Changed );
end;

procedure TFormProjectSettingsSetVersioninfo.btnLoadMainIconClick( Sender: TObject );
begin
  if dlgOpenMainIcon.Execute then
  begin
    // The file dialog filter does not guarantee a valid .ico; a load that fails leaves FIcon as it was.
    try
      FIcon.LoadFromIconFile( dlgOpenMainIcon.FileName );
    except
      on E: EStreamError do
      begin
        ShowMessage( 'Could not load icon:'#13#10 + E.Message );
        Exit;
      end;
    end;
    FRemoveIcon     := False;
    FIconProblem    := '';
    UpdateMainIconPreview;
  end;
end;

procedure TFormProjectSettingsSetVersioninfo.btnRemoveMainIconClick( Sender: TObject );
begin
  FIcon.Clear;
  FRemoveIcon       := True;
  FIconProblem      := '';
  UpdateMainIconPreview;
end;

procedure TFormProjectSettingsSetVersioninfo.btnApplyFileVersionClick( Sender: TObject );
var
  Project           : IOTAProject;
  Version           : TProjectVersion;
begin
  if not VersionNumbersReadable( [ edtMajor, edtMinor, edtRelease ] ) then
    Exit;
  var Changed       := 0;
  for Project in GetApplyProjects( True ) do
  begin
    try
      Version       := GetProjectVersion( Project );
      if Version.Valid then
      begin
        Version.FileVersion.Major := udMajor.Position;
        Version.FileVersion.Minor := udMinor.Position;
        Version.FileVersion.Release := udRelease.Position;
        // The build number has its own Apply: each configuration keeps its own.
        if SetProjectVersion( Project, Version, cbxApplyToAllPlatforms.Checked, [ pvfMajor, pvfMinor, pvfRelease ] ) then
          Inc( Changed );
      end;
    except
      on E: Exception do
        ProjectFailed( Project, E );
    end;
  end;
  VersionApplied( Changed );
end;

procedure TFormProjectSettingsSetVersioninfo.btnApplyMainIconClick( Sender: TObject );
var
  Project           : IOTAProject;
begin
  var Changed       := 0;
  var Projects      := GetApplyProjects( False );
  for Project in Projects do
    try
      if FIcon.SaveToProjectResource( Project ) then
        Inc( Changed );
    except
      on E: Exception do
        ProjectFailed( Project, E );
    end;
  var Text          := Format( 'Main icon changed in %d of %d project(s).', [ Changed, Length( Projects ) ] );
  if Changed > 0 then
    Text            := Text + '  ' + SaveAdvice;
  ApplyFinished( Text );
end;

procedure TFormProjectSettingsSetVersioninfo.btnApplyAutoSetOriginalFilenameClick( Sender: TObject );
var
  Project           : IOTAProject;
  Version           : TProjectVersion;
  Value             : string;
begin
  var Projects      := GetApplyProjects( True );
  // Before the first is written, so a name that cannot be stored changes nothing
  for Project in Projects do
    try
      if not VersionTextUsable( ExtractFileName( Project.ProjectOptions.TargetName ), nil ) then
        Exit;
    except
      on E: Exception do
        Continue; // read again below, which reports it
    end;
  var Changed       := 0;
  for Project in Projects do
  begin
    try
      Version       := GetProjectVersion( Project );
      if Version.Valid then
      begin
        Value       := ExtractFileName( Project.ProjectOptions.TargetName );
        Version.OriginalFilename := Value;
        if SetProjectVersion( Project, Version, cbxApplyToAllPlatforms.Checked, [ pvfOriginalFilename ] ) then
          Inc( Changed );
      end;
    except
      on E: Exception do
        ProjectFailed( Project, E );
    end;
  end;
  // Update selected version info
  if GetSelectedApplyProject <> nil then
  begin
    var Problem: string;
    Version         := ReadVersion( GetSelectedApplyProject, Problem );
    if Version.Valid then
      edtOriginalFilename.Text := Version.OriginalFilename;
  end;
  VersionApplied( Changed );
end;

procedure TFormProjectSettingsSetVersioninfo.btnApplyBuildClick( Sender: TObject );
var
  Project           : IOTAProject;
  Version           : TProjectVersion;
  Value             : Integer;
begin
  if not VersionNumbersReadable( [ edtBuild ] ) then
    Exit;
  Value             := udBuild.Position;
  var Changed       := 0;
  for Project in GetApplyProjects( True ) do
  begin
    try
      Version       := GetProjectVersion( Project );
      if Version.Valid then
      begin
        Version.FileVersion.Build := Value;
        if SetProjectVersion( Project, Version, cbxApplyToAllPlatforms.Checked, [ pvfBuild ] ) then
          Inc( Changed );
      end;
    except
      on E: Exception do
        ProjectFailed( Project, E );
    end;
  end;
  VersionApplied( Changed );
end;

procedure TFormProjectSettingsSetVersioninfo.UpdateActions;
var
  ValidProjectsAvailable: Boolean;
begin
  inherited UpdateActions;

  { Check if there is at least one project that has a VersionInfo resource }
  ValidProjectsAvailable := Length( GetApplyProjects( True ) ) > 0;

  { Enable the Apply buttons }
  btnApplyProductVersion.Enabled := ( Trim( edtProductVersion.Text ) <> '' ) and ValidProjectsAvailable;
  // An empty text may be applied ( it clears the key ), but not the blanks of a project without version info
  btnApplyProductName.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtProductName.Text <> '' ) );
  btnApplyCompanyName.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtCompanyName.Text <> '' ) );
  btnApplyLegalCopyright.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtLegalCopyright.Text <> '' ) );
  btnApplyLegalTrademarks.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtLegalTrademarks.Text <> '' ) );
  btnApplyFileDescription.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtFileDescription.Text <> '' ) );
  btnApplyInternalName.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtInternalName.Text <> '' ) );
  btnApplyComments.Enabled := ValidProjectsAvailable and ( FVersionShown or ( edtComments.Text <> '' ) );
  btnApplyOriginalFilename.Enabled := GetSelectedApplyProject <> nil;
  btnApplyAutoSetOriginalFilename.Enabled := ValidProjectsAvailable;

  btnApplyBuild.Enabled := ( Trim( edtBuild.Text ) <> '' ) and ValidProjectsAvailable;
  btnApplyFileVersion.Enabled := ( Trim( edtMajor.Text ) <> '' ) and
    ( Trim( edtMinor.Text ) <> '' ) and
    ( Trim( edtRelease.Text ) <> '' ) and
    ValidProjectsAvailable;

  btnApplyMainIcon.Enabled := ( FRemoveIcon or ( FIcon.Count > 0 ) ) and ( Length( GetApplyProjects( False ) ) > 0 );

  if pgcPages.ActivePage = tsIncrementVersionInfo then
  begin
    btnExecuteIncrement.Enabled := ValidProjectsAvailable and
      ( cbxIncMajor.Checked or cbxIncMinor.Checked or
      cbxIncRelease.Checked or cbxIncBuild.Checked );

  end;
  // The increment check boxes are set by UpdateIncrementControls, from their own clicks: done here, every idle
  // tick changed Checked and ran four click handlers
end;

procedure TFormProjectSettingsSetVersioninfo.UpdateIncrementControls;
begin
  if FUpdatingIncrement then
    Exit; // setting Checked below clicks the box again
  FUpdatingIncrement := True;
  try
    cbxIncMinor.Enabled := not cbxIncMajor.Checked or not cbxZeroMinor.Checked;
    if not cbxIncMinor.Enabled then
      cbxIncMinor.Checked := False;
    cbxIncRelease.Enabled := ( not cbxIncMajor.Checked or not cbxZeroRelease.Checked ) and
      ( not cbxIncMinor.Checked or not cbxZeroRelease2.Checked );
    if not cbxIncRelease.Enabled then
      cbxIncRelease.Checked := False;

    cbxZeroMinor.Enabled := cbxIncMajor.Checked;
    cbxZeroRelease.Enabled := cbxIncMajor.Checked;
    edtIncMajor.Enabled := cbxIncMajor.Checked;
    udIncMajor.Enabled := cbxIncMajor.Checked;
    cbxZeroRelease2.Enabled := cbxIncMinor.Checked;
    edtIncMinor.Enabled := cbxIncMinor.Checked;
    udIncMinor.Enabled := cbxIncMinor.Checked;
    edtIncRelease.Enabled := cbxIncRelease.Checked;
    udIncRelease.Enabled := cbxIncRelease.Checked;
    edtIncBuild.Enabled := cbxIncBuild.Checked;
    udIncBuild.Enabled := cbxIncBuild.Checked;
  finally
    FUpdatingIncrement := False;
  end;
end;

procedure TFormProjectSettingsSetVersioninfo.cbxZeroClick( Sender: TObject );
begin
  UpdateIncrementControls;
end;

procedure TFormProjectSettingsSetVersioninfo.UpdateMainIconPreview;
var
  I                 : Integer;
  Item              : TIconResourceItem;
begin
  lbxMainIcons.Items.BeginUpdate;
  try
    lbxMainIcons.Items.Clear;
    for I := 0 to FIcon.Count - 1 do
    begin
      Item          := FIcon.Images[ I ];
      lbxMainIcons.AddItem( Format( '%dx%d - %d', [ Item.Width, Item.Height, Item.BitCount ] ), TObject( I ) );
    end;
  finally
    lbxMainIcons.Items.EndUpdate;
  end;
  if lbxMainIcons.Items.Count > 0 then
    lbxMainIcons.ItemIndex := 0;
  pbxMainIcon.Invalidate;
end;

procedure TFormProjectSettingsSetVersioninfo.ApplyFinished( const Text: string );
begin
  if Text = '' then
    lblApplied.Caption := 'Versioninfo updated.  ' + SaveAdvice
  else
    lblApplied.Caption := Text;
  lblApplied.Visible := True;
  TimerAppliedHide.Enabled := False; // reset timer
  TimerAppliedHide.Enabled := True;

  if FFailures <> '' then
  begin
    var Failures    := FFailures;
    FFailures       := '';
    MessageDlg( 'These projects could not be changed, or only in part:' + Failures, mtError, [ mbOK ], 0 );
  end;
end;

procedure TFormProjectSettingsSetVersioninfo.VersionApplied( AChanged: Integer );
begin
  if ( AChanged = 0 ) and ( FFailures <> '' ) then
    ApplyFinished( 'Nothing was changed.' )
  else if AChanged = 0 then
    ApplyFinished( 'Nothing to change.' )
  else
    ApplyFinished;
end;

function TFormProjectSettingsSetVersioninfo.UpDownOf( const AEdit: TEdit ): TUpDown;
begin
  Result            := FindComponent( 'ud' + Copy( AEdit.Name, 4, MaxInt ) ) as TUpDown;
end;

function TFormProjectSettingsSetVersioninfo.VersionNumbersReadable( const AEdits: array of TEdit ): Boolean;
begin
  for var oEdit in AEdits do
  begin
    var iValue      : Integer;
    var oUpDown     := UpDownOf( oEdit );
    if not TryStrToInt( Trim( oEdit.Text ), iValue ) or ( iValue < oUpDown.Min ) or ( iValue > oUpDown.Max ) then
    begin
      MessageDlg( Format( '"%s" cannot be used here.  Enter a whole number from %d to %d.', [ oEdit.Text, oUpDown.Min,
        oUpDown.Max ] ), mtWarning, [ mbOK ], 0 );
      if oEdit.CanFocus then
        oEdit.SetFocus;
      Exit( False );
    end;
  end;
  Result            := True;
end;

function TFormProjectSettingsSetVersioninfo.VersionTextUsable( const AText: string; AEdit: TEdit ): Boolean;
begin
  Result            := IsVersionInfoValue( AText );
  if not Result then
  begin
    MessageDlg( Format( '"%s" cannot be used here: Delphi ends a version text at a semicolon.  Nothing was changed.', [ AText ] ),
      mtWarning, [ mbOK ], 0 );
    if ( AEdit <> nil ) and AEdit.CanFocus then
      AEdit.SetFocus;
  end;
end;

procedure TFormProjectSettingsSetVersioninfo.btnDaysbetweenClick(
  Sender: TObject );
begin
  edtDaysBetween.Text := IntToStr( Trunc( Date ) - Trunc( dtpStartDay.Date ) );
end;

procedure TFormProjectSettingsSetVersioninfo.TimerAppliedHideTimer( Sender: TObject );
begin
  TimerAppliedHide.Enabled := False;
  lblApplied.Visible := False;
end;

procedure TFormProjectSettingsSetVersioninfo.edtFileVersionExit( Sender: TObject );
var
  Value             : Integer;
begin
  // A number out of range stays as typed, for Apply to refuse: the spin button would change it to the nearest it takes
  var oUpDown       := UpDownOf( Sender as TEdit );
  if TryStrToInt( ( Sender as TEdit ).Text, Value ) and ( Value >= oUpDown.Min ) and ( Value <= oUpDown.Max ) then
    oUpDown.Position := Value;
end;

procedure TFormProjectSettingsSetVersioninfo.FormCreate( Sender: TObject );
begin
  FIcon             := TIconResource.Create;
  dtpStartDay.Date  := Date;
  pgcPages.ActivePageIndex := 0;
  btnClose.Anchors  := [ akTop, akRight ];
  UpdateIncrementControls;
end;

procedure TFormProjectSettingsSetVersioninfo.FormDestroy( Sender: TObject );
begin
  inherited;
  FIcon.Free;
end;

procedure TFormProjectSettingsSetVersioninfo.cbxIncMajorClick( Sender: TObject );
begin
  UpdateIncrementControls;
end;

procedure TFormProjectSettingsSetVersioninfo.cbxIncMinorClick( Sender: TObject );
begin
  UpdateIncrementControls;
end;

procedure TFormProjectSettingsSetVersioninfo.btnExecuteIncrementClick( Sender: TObject );
var
  Project           : IOTAProject;
  Increment         : TVersionIncrement;
begin
  var aFields: TArray<TEdit> := nil;
  if cbxIncMajor.Checked then
    aFields         := aFields + [ edtIncMajor ];
  if cbxIncMinor.Checked then
    aFields         := aFields + [ edtIncMinor ];
  if cbxIncRelease.Checked then
    aFields         := aFields + [ edtIncRelease ];
  if cbxIncBuild.Checked then
    aFields         := aFields + [ edtIncBuild ];
  if not VersionNumbersReadable( aFields ) then
    Exit;
  Increment         := Default( TVersionIncrement );
  Increment.IncBuild := cbxIncBuild.Checked;
  Increment.BuildBy := udIncBuild.Position;
  Increment.IncRelease := cbxIncRelease.Checked;
  Increment.ReleaseBy := udIncRelease.Position;
  Increment.IncMinor := cbxIncMinor.Checked;
  Increment.MinorBy := udIncMinor.Position;
  Increment.ZeroReleaseOnMinor := cbxZeroRelease2.Checked;
  Increment.IncMajor := cbxIncMajor.Checked;
  Increment.MajorBy := udIncMajor.Position;
  Increment.ZeroMinorOnMajor := cbxZeroMinor.Checked;
  Increment.ZeroReleaseOnMajor := cbxZeroRelease.Checked;

  var Skipped       := '';
  var ShownRaised   := False;
  var Changed       := 0;
  for Project in GetApplyProjects( True ) do
  begin
    // Each configuration goes up from its own numbers, not from the active configuration's.
    try
      if not GetProjectVersion( Project ).Valid then
        Continue;
      case IncrementProjectVersion( Project, Increment, cbxApplyToAllPlatforms.Checked ) of
        virChanged:
          begin
            Inc( Changed );
            ShownRaised := ShownRaised or ( Project = FShownProject );
          end;
        virPastLimit:
          Skipped   := Skipped + #13#10 + '    ' + ExtractFileName( Project.FileName );
        virUnchanged: ; // VersionApplied says so when no project was changed
      end;
    except
      on E: Exception do
      begin
        ProjectFailed( Project, E );
        ShownRaised := ShownRaised or ( Project = FShownProject ); // some of its configurations may have gone up
      end;
    end;
  end;
  // The fields still held the numbers from before, and the next Apply would have written those back
  if ShownRaised then
  begin
    var Problem: string;
    var Version     := ReadVersion( FShownProject, Problem );
    if Version.Valid then
      ShowVersionNumbers( Version );
  end;
  VersionApplied( Changed );
  if ( Skipped <> '' ) then
    MessageDlg( 'These projects were left unchanged, because the increment would take a version part past ' +
      '65535:' + Skipped, mtWarning, [ mbOK ], 0 );
end;

procedure TFormProjectSettingsSetVersioninfo.cbxApplyToSelectedOnlyClick( Sender: TObject );
var
  ApplyStr          : string;
begin
  if cbxApplyToSelectedOnly.Checked then
    ApplyStr        := 'Apply'
  else
    ApplyStr        := 'Apply to all';
  btnApplyProductVersion.Caption := ApplyStr;
  btnApplyFileVersion.Caption := ApplyStr;
  btnApplyProductName.Caption := ApplyStr;
  btnApplyCompanyName.Caption := ApplyStr;
  btnApplyLegalCopyright.Caption := ApplyStr;
  btnApplyLegalTrademarks.Caption := ApplyStr;
  btnApplyFileDescription.Caption := ApplyStr;
  btnApplyInternalName.Caption := ApplyStr;
  btnApplyComments.Caption := ApplyStr;
  //btnApplyOriginalFilename.Caption := do not change;
  if cbxApplyToSelectedOnly.Checked then
    btnApplyAutoSetOriginalFilename.Caption := 'Auto set'
  else
    btnApplyAutoSetOriginalFilename.Caption := 'Auto set to all';

  btnApplyBuild.Caption := ApplyStr;
  btnApplyMainIcon.Caption := ApplyStr;

  lvwProjects.Checkboxes := cbxApplyToSelectedOnly.Checked;
end;

procedure TFormProjectSettingsSetVersioninfo.cbxIncReleaseClick( Sender: TObject );
begin
  UpdateIncrementControls;
end;

procedure TFormProjectSettingsSetVersioninfo.cbxIncBuildClick( Sender: TObject );
begin
  UpdateIncrementControls;
end;

end.

