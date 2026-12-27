{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

unit RegisterPlugins;

/// <summary>
/// Central registration point for every DDevExtensions feature. Calls the
/// <c>InitPlugin</c> entry point of each enabled feature unit during
/// <see cref="Main.InstallHooks"/>.
/// </summary>
/// <remarks>
/// Individual features can be disabled at run-time by listing their key in
/// the <c>DDevExtensions.DisabledFeatures</c> environment variable
/// (semicolon-separated). Compile-time feature gating is controlled by the
/// <c>INCLUDE_*</c> conditional defines in <c>DelphiExtension.inc</c>.
/// </remarks>

{$I DelphiExtension.inc}

interface

/// <summary>
/// Iterates over every supported feature unit and registers either an
/// expert loader (early) or late loader (after IDE main form is up).
/// Honours the <c>DDevExtensions.DisabledFeatures</c> environment variable.
/// </summary>
procedure RegisterIDEPlugins;

implementation

uses
  System.SysUtils, System.Classes, Main,
  FrmeOptionPageFormDesigner,
  FrmProjectSettingsSetVersioninfo, FocusEditor, CompileProgress,
  IDEMenuHandler, FrmeOptionPageKeybindings,
  FrmeOptionPageFileCleaner, FrmeOptionPageCompileBackup,
  FrmeOptionPageUnitSelector, FrmeOptionPageDSUFeatures, ComponentSelector,
{$IFDEF INCLUDE_DEPENDENCYVIEWER}
  DependencyViewer,
{$ENDIF INCLUDE_DEPENDENCYVIEWER}
{$IFDEF INCLUDE_UNUSEDUNITDETECTOR}
  UnusedUnitDetector,
{$ENDIF INCLUDE_UNUSEDUNITDETECTOR}
{$IFDEF INCLUDE_TODOAGGREGATOR}
  TodoAggregator,
{$ENDIF INCLUDE_TODOAGGREGATOR}
{$IFDEF INCLUDE_CODESTYLECHECKER}
  CodeStyleChecker,
{$ENDIF INCLUDE_CODESTYLECHECKER}
{$IFDEF INCLUDE_DEADCODEDETECTOR}
  DeadCodeDetector,
{$ENDIF INCLUDE_DEADCODEDETECTOR}
{$IFDEF INCLUDE_UNREACHABLECODEDETECTOR}
  UnreachableCodeDetector,
{$ENDIF INCLUDE_UNREACHABLECODEDETECTOR}
{$IFDEF INCLUDE_USESCLAUSEMANAGER}
  UsesClauseManager,
{$ENDIF INCLUDE_USESCLAUSEMANAGER}
{$IFDEF INCLUDE_DECIRCULARISER}
  Decirculariser,
{$ENDIF INCLUDE_DECIRCULARISER}
{$IFDEF INCLUDE_EMPTYEVENTHANDLERDETECTOR}
  EmptyEventHandlerDetector,
{$ENDIF INCLUDE_EMPTYEVENTHANDLERDETECTOR}
{$IFDEF INCLUDE_DFMPASCONSISTENCY}
  DfmPasConsistency,
{$ENDIF INCLUDE_DFMPASCONSISTENCY}
{$IFDEF INCLUDE_DFMLINKGUARD}
  DfmLinkGuard,
{$ENDIF INCLUDE_DFMLINKGUARD}
{$IFDEF INCLUDE_CODEQUALITYANALYZER}
  CodeQualityAnalyzer,
{$ENDIF INCLUDE_CODEQUALITYANALYZER}
{$IFDEF INCLUDE_LIBRARYPATHSORTER}
  LibraryPathSorter,
{$ENDIF INCLUDE_LIBRARYPATHSORTER}
{$IFDEF INCLUDE_PATHCOMPACTOR}
  PathCompactor,
{$ENDIF INCLUDE_PATHCOMPACTOR}
{$IFDEF INCLUDE_PROJECTGROUPSORTER}
  ProjectGroupSorter,
{$ENDIF INCLUDE_PROJECTGROUPSORTER}
{$IFDEF INCLUDE_PARALLELBUILD}
  ParallelBuild,
{$ENDIF INCLUDE_PARALLELBUILD}
{$IFDEF INCLUDE_EXTERNALMODMONITOR}
  ExternalModMonitor,
{$ENDIF INCLUDE_EXTERNALMODMONITOR}
  MethodSeparators, FormMouseScroll, StructureViewCollapse, SmartDesktop, ActivateProject, FileActions,
  CodeTemplateWizard, WatchPropertyGroups, DebugVisualizerWizard, ConsoleFeature, VisualFormsFeature, BookmarkGuideFeature, ActionHintsFeature,
  SettingsTransfer,
  StartParameterManagerReg, FrmReloadFiles {, PrjDesktopState},
  CodeInsightHandling, ToolsMenuGuard, {$IFDEF WIN64}PaletteIconGuard, {$ENDIF}FeatureSwitches, StartupNotices, Winapi.Windows, System.IOUtils;

/// <summary>
/// Reports names in <c>DDevExtensions.DisabledFeatures</c> that match no feature of any DDevExtensions version: a
/// mistyped switch would otherwise leave the feature running while the tester believes it is off.  Always logged;
/// shown to the user, once the IDE is up, once per distinct set of unknown names on this machine (remembered in the AppData folder),
/// so a stale value does not nag at every start.
/// </summary>
/// <param name="Switches">The parsed switches, after every feature has been asked about.</param>
procedure ReportUnknownFeatureNames( Switches: TFeatureSwitches );
begin
  var Unknown       := Switches.UnknownNames;
  if Length( Unknown ) = 0 then
    Exit;
  var NameList      := string.Join( ';', Unknown );
  var Text          := UnknownNamesText( Unknown );
  var Marker        := AppDataDirectory + '\DisabledFeatures.warned';
  try
    if FileExists( Marker ) and SameText( TFile.ReadAllText( Marker ).Trim, NameList ) then
    begin
      OutputDebugString( PChar( Text ) );
      Exit; // this exact set has been shown before
    end;
    TFile.WriteAllText( Marker, NameList );
  except
    on E: EInOutError do
      OutputDebugString( PChar( 'DDevExtensions: cannot use ' + Marker + ': ' + E.Message ) );
    on E: EFileStreamError do
      OutputDebugString( PChar( 'DDevExtensions: cannot use ' + Marker + ': ' + E.Message ) );
  end;
  UserNotices.Add( Text, nkWarning );
end;

procedure RegisterIDEPlugins;
var
  DisabledPlugins   : TFeatureSwitches;
begin
  DisabledPlugins   := TFeatureSwitches.Create( GetEnvironmentVariable( CDisabledFeaturesVariable ) );
  try
    if not DisabledPlugins.IsDisabled( 'DSUFeatures' ) then
      RegisterLateLoader( 'DSUFeatures', FrmeOptionPageDSUFeatures.InitPlugin );

{$IFDEF INCLUDE_FOCUSEDITOR}
    if not DisabledPlugins.IsDisabled( 'FocusEditor' ) then
      RegisterLateLoader( 'FocusEditor', FocusEditor.InitPlugin ); // Set focus to editor after debugging
{$ENDIF}

{$IFDEF INCLUDE_IDEMENUHANDLER}
    if not DisabledPlugins.IsDisabled( 'IDEMenuHandler' ) then
      RegisterLateLoader( 'IDEMenuHandler', IDEMenuHandler.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_FORMDESIGNER}
    if not DisabledPlugins.IsDisabled( 'FormDesigner' ) then
      RegisterLateLoader( 'FormDesigner', FrmeOptionPageFormDesigner.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_COMPONENTSELECTOR}
    if not DisabledPlugins.IsDisabled( 'ComponentSelector' ) then
      RegisterLateLoader( 'ComponentSelector', ComponentSelector.InitPlugin );
{$ENDIF}

    {------------------------------------------------------------------------------}

    if not DisabledPlugins.IsDisabled( 'ProjectSettingsSetVersioninfo' ) then
      RegisterLateLoader( 'ProjectSettingsSetVersioninfo', FrmProjectSettingsSetVersioninfo.InitPlugin );

{$IFDEF INCLUDE_COMPILEPROGRESS}
    if not DisabledPlugins.IsDisabled( 'CompileProgress' ) then
      RegisterLateLoader( 'CompileProgress', CompileProgress.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_UNITSELECTOR}
    if not DisabledPlugins.IsDisabled( 'UnitSelector' ) then
      RegisterLateLoader( 'UnitSelector', FrmeOptionPageUnitSelector.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_FILECLEANER}
    if not DisabledPlugins.IsDisabled( 'FileCleaner' ) then
      RegisterLateLoader( 'FileCleaner', FrmeOptionPageFileCleaner.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_COMPILEBACKUP}
    if not DisabledPlugins.IsDisabled( 'CompileBackup' ) then
      RegisterLateLoader( 'CompileBackup', FrmeOptionPageCompileBackup.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_KEYBINDINGS}
    if not DisabledPlugins.IsDisabled( 'Keybindings' ) then
      RegisterLateLoader( 'Keybindings', FrmeOptionPageKeybindings.InitPlugin );
{$ENDIF}

    // Menu items appear in registration order - organised by workflow:
    // 1. Architecture overview (Dependency Viewer)
    // 2. Comprehensive quality check (Code Quality Analyser)
    // 3. Remove unused code (Unused Units, Dead Code, Unreachable, Empty Handlers)
    // 4. Organise (Uses Clause Manager, DFM/PAS Consistency)
    // 5. Style check (Code Style Checker)
    // 6. Review work items (TODO/FIXME Aggregator)

{$IFDEF INCLUDE_DEPENDENCYVIEWER}
    if not DisabledPlugins.IsDisabled( 'DependencyViewer' ) then
      RegisterLateLoader( 'DependencyViewer', DependencyViewer.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_CODEQUALITYANALYZER}
    if not DisabledPlugins.IsDisabled( 'CodeQualityAnalyzer' ) then
      RegisterLateLoader( 'CodeQualityAnalyzer', CodeQualityAnalyzer.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_UNUSEDUNITDETECTOR}
    if not DisabledPlugins.IsDisabled( 'UnusedUnitDetector' ) then
      RegisterLateLoader( 'UnusedUnitDetector', UnusedUnitDetector.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_DEADCODEDETECTOR}
    if not DisabledPlugins.IsDisabled( 'DeadCodeDetector' ) then
      RegisterLateLoader( 'DeadCodeDetector', DeadCodeDetector.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_UNREACHABLECODEDETECTOR}
    if not DisabledPlugins.IsDisabled( 'UnreachableCodeDetector' ) then
      RegisterLateLoader( 'UnreachableCodeDetector', UnreachableCodeDetector.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_EMPTYEVENTHANDLERDETECTOR}
    if not DisabledPlugins.IsDisabled( 'EmptyEventHandlerDetector' ) then
      RegisterLateLoader( 'EmptyEventHandlerDetector', EmptyEventHandlerDetector.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_USESCLAUSEMANAGER}
    if not DisabledPlugins.IsDisabled( 'UsesClauseManager' ) then
      RegisterLateLoader( 'UsesClauseManager', UsesClauseManager.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_DECIRCULARISER}
    if not DisabledPlugins.IsDisabled( 'Decirculariser' ) then
      RegisterLateLoader( 'Decirculariser', Decirculariser.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_DFMPASCONSISTENCY}
    if not DisabledPlugins.IsDisabled( 'DfmPasConsistency' ) then
      RegisterLateLoader( 'DfmPasConsistency', DfmPasConsistency.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_DFMLINKGUARD}
    if not DisabledPlugins.IsDisabled( 'DfmLinkGuard' ) then
      RegisterLateLoader( 'DfmLinkGuard', DfmLinkGuard.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_CODESTYLECHECKER}
    if not DisabledPlugins.IsDisabled( 'CodeStyleChecker' ) then
      RegisterLateLoader( 'CodeStyleChecker', CodeStyleChecker.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_TODOAGGREGATOR}
    if not DisabledPlugins.IsDisabled( 'TodoAggregator' ) then
      RegisterLateLoader( 'TodoAggregator', TodoAggregator.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_LIBRARYPATHSORTER}
    if not DisabledPlugins.IsDisabled( 'LibraryPathSorter' ) then
      RegisterLateLoader( 'LibraryPathSorter', LibraryPathSorter.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_PATHCOMPACTOR}
    if not DisabledPlugins.IsDisabled( 'PathCompactor' ) then
      RegisterLateLoader( 'PathCompactor', PathCompactor.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_PROJECTGROUPSORTER}
    if not DisabledPlugins.IsDisabled( 'ProjectGroupSorter' ) then
      RegisterLateLoader( 'ProjectGroupSorter', ProjectGroupSorter.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_PARALLELBUILD}
    if not DisabledPlugins.IsDisabled( 'ParallelBuild' ) then
      RegisterLateLoader( 'ParallelBuild', ParallelBuild.InitPlugin );
{$ENDIF}

{$IFDEF INCLUDE_EXTERNALMODMONITOR}
    if not DisabledPlugins.IsDisabled( 'ExternalModMonitor' ) then
      RegisterLateLoader( 'ExternalModMonitor', ExternalModMonitor.InitPlugin );
{$ENDIF}

    if not DisabledPlugins.IsDisabled( 'MethodSeparators' ) then
      RegisterLateLoader( 'MethodSeparators', MethodSeparators.InitPlugin );

    // A late loader, as Method Separators, whose code-editor notifier it shares ( CodeEditorEventsHub ): the editor
    // services are up by then
    if not DisabledPlugins.IsDisabled( 'BookmarkGuide' ) then
      RegisterLateLoader( 'BookmarkGuide', BookmarkGuideFeature.InitPlugin );

    // A late loader: the IDE's forms, and the hint event they share, are up by then
    if not DisabledPlugins.IsDisabled( 'ActionHints' ) then
      RegisterLateLoader( 'ActionHints', ActionHintsFeature.InitPlugin );

    if not DisabledPlugins.IsDisabled( 'SettingsTransfer' ) then
      RegisterLateLoader( 'SettingsTransfer', SettingsTransfer.InitPlugin );

    if not DisabledPlugins.IsDisabled( 'FormMouseScroll' ) then
      RegisterLateLoader( 'FormMouseScroll', FormMouseScroll.InitPlugin );

    if not DisabledPlugins.IsDisabled( 'StructureViewCollapse' ) then
      RegisterLateLoader( 'StructureViewCollapse', StructureViewCollapse.InitPlugin );

    // A late loader: it inserts into the IDE's Project menu, which exists once the main form is up
    if not DisabledPlugins.IsDisabled( 'ActivateProject' ) then
      RegisterLateLoader( 'ActivateProject', ActivateProject.InitPlugin );

    // A late loader: it inserts after the IDE's Component menu and under the DDevExtensions menu, both there by then
    if not DisabledPlugins.IsDisabled( 'FileActions' ) then
      RegisterLateLoader( 'FileActions', FileActions.InitPlugin );

    // A late loader: it adds to the IDE's Edit menu and the DDevExtensions menu, both there by then, and registers
    // its File > New > Other gallery item once the IDE is up
    if not DisabledPlugins.IsDisabled( 'CodeTemplateWizard' ) then
      RegisterLateLoader( 'CodeTemplateWizard', CodeTemplateWizard.InitPlugin );

    // Two halves.  An expert loader registers the dockable window inside InitWizard, so a desktop that holds it can
    // restore it; a late loader adds the debugger notifier, the menu items ( View > Debug Windows, Tools >
    // DDevExtensions > Debugger ) and the key binding once the main form is up.  At shutdown the late loaders run
    // first, so the second half is taken out before the first
    if not DisabledPlugins.IsDisabled( 'WatchPropertyGroups' ) then
    begin
      RegisterExpertLoader( 'WatchPropertyGroups', WatchPropertyGroups.InitPlugin );
      RegisterLateLoader( 'WatchPropertyGroups', WatchPropertyGroups.InitLatePlugin );
    end;

    // A late loader: it adds to the DDevExtensions menu's Debugger group, there by then, after Watch Property
    // Groups, and registers its File > New > Other gallery item once the IDE is up
    if not DisabledPlugins.IsDisabled( 'DebugVisualizerWizard' ) then
      RegisterLateLoader( 'DebugVisualizerWizard', DebugVisualizerWizard.InitPlugin );

    // Two halves, as Watch Property Groups: an expert loader registers the dockable window inside InitWizard, so a
    // desktop that holds it can restore it; a late loader adds the menu items ( View > Tool Windows, Run, Tools >
    // DDevExtensions > Shell ) once the main form is up.  At shutdown the late loaders run first
    if not DisabledPlugins.IsDisabled( 'Console' ) then
    begin
      RegisterExpertLoader( 'Console', ConsoleFeature.InitPlugin );
      RegisterLateLoader( 'Console', ConsoleFeature.InitLatePlugin );
    end;

    // Two halves, as Watch Property Groups: the dockable window inside InitWizard, the menu items ( View, Tools >
    // DDevExtensions > Units ) once the main form is up
    if not DisabledPlugins.IsDisabled( 'VisualForms' ) then
    begin
      RegisterExpertLoader( 'VisualForms', VisualFormsFeature.InitPlugin );
      RegisterLateLoader( 'VisualForms', VisualFormsFeature.InitLatePlugin );
    end;

    // An expert loader, not a late one: it runs inside InitWizard, and Delphi 13 reads the Session desktop values
    // only after the experts have loaded, so this write decides the desktops this session opens with.  A late loader
    // runs once the main form is up, after the desktop has been read
    if not DisabledPlugins.IsDisabled( 'SmartDesktop' ) then
      RegisterExpertLoader( 'SmartDesktop', SmartDesktop.InitPlugin );

    // An expert loader: it must listen before the IDE loads its design packages
    if not DisabledPlugins.IsDisabled( 'ToolsMenuGuard' ) then
      RegisterExpertLoader( 'ToolsMenuGuard', ToolsMenuGuard.InitPlugin );

{$IFDEF WIN64}
    if not DisabledPlugins.IsDisabled( 'PaletteIconGuard' ) then
      RegisterExpertLoader( 'PaletteIconGuard', PaletteIconGuard.InitPlugin );
{$ENDIF WIN64}

    if not DisabledPlugins.IsDisabled( 'StartParameter' ) then
      RegisterExpertLoader( 'StartParameter', StartParameterManagerReg.InitPlugin );

    if not DisabledPlugins.IsDisabled( 'ReloadFiles' ) then
      RegisterExpertLoader( 'ReloadFiles', FrmReloadFiles.InitPlugin );

    if not DisabledPlugins.IsDisabled( 'CodeInsightHandling' ) then
      RegisterLateLoader( 'CodeInsightHandling', CodeInsightHandling.InitPlugin );

    ReportUnknownFeatureNames( DisabledPlugins );
  finally
    DisabledPlugins.Free;
  end;
end;

end.

