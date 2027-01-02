{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2006-2011 Andreas Hausladen                                            *}
{*                                                                            *}
{******************************************************************************}

{
04/01/2026 - Version 3.2.1 - Bugfix for TextHeight option.
}

library DDevExtensions;

{$WEAKLINKRTTI ON}
{$RTTI EXPLICIT METHODS([]) PROPERTIES([]) FIELDS([])}

{$IFDEF WIN64}
  {$LIBSUFFIX 'D130x64'}
{$ELSE}
  {$LIBSUFFIX 'D130'}
{$ENDIF}

{$I ..\Source\DelphiExtension.inc}

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Vcl.Dialogs,
  Main in '..\Source\Main.pas',
  MenuGroups in '..\Source\MenuGroups.pas',
  MenuIcons in '..\Source\MenuIcons.pas',
  DiagnosticReport in '..\Source\DiagnosticReport.pas',
  DiagnosticCommand in '..\Source\DiagnosticCommand.pas',
  UserGuide in '..\Source\UserGuide.pas',
  UserGuideTopics in '..\Source\UserGuideTopics.pas',
  GuideForms in '..\Source\GuideForms.pas',
  ThemedDialogs in '..\Source\Shared\IDE\ThemedDialogs.pas',
  ToolsMenuGuard in '..\Source\Shared\IDE\ToolsMenuGuard.pas',
  PaletteIconGuard in '..\Source\Shared\IDE\PaletteIconGuard.pas',
  AppConsts in '..\Source\AppConsts.pas',
  Splash in '..\Source\Splash.pas',
  StartupNotices in '..\Source\StartupNotices.pas',
  FeatureLoaders in '..\Source\FeatureLoaders.pas',
  KeyFaultGuard in '..\Source\Shared\IDE\KeyFaultGuard.pas',
  NativeProgressForm in '..\Source\CompileProgress\NativeProgressForm.pas',
  BuildStatisticsCore in '..\Source\CompileProgress\BuildStatisticsCore.pas',
  CompileProgress in '..\Source\CompileProgress\CompileProgress.pas',
  UnitMetrics in '..\Source\CompileProgress\UnitMetrics.pas',
  FrmProjectSettingsSetVersioninfo in '..\Source\ProjectSettings\FrmProjectSettingsSetVersioninfo.pas' {FormProjectSettingsSetVersioninfo},
  IDEMenuHandler in '..\Source\UnitSelector\IDEMenuHandler.pas',
  DtmImages in '..\Source\DtmImages.pas' {DataModuleImages: TDataModule},
  FrmeOptionPageCompilerProgress in '..\Source\CompileProgress\FrmeOptionPageCompilerProgress.pas' {FrameOptionPageCompilerProgress: TFrame},
  FrmExcelExport in '..\Source\ExcelExport\FrmExcelExport.pas' {FormExcelExport},
  FrmeOptionPageUnitSelector in '..\Source\UnitSelector\FrmeOptionPageUnitSelector.pas' {FrameOptionPageUnitSelector: TFrame},
  KeybindingsCore in '..\Source\Keybindings\KeybindingsCore.pas',
  LineMoveBreakpoints in '..\Source\Keybindings\LineMoveBreakpoints.pas',
  FrmeOptionPageKeybindings in '..\Source\Keybindings\FrmeOptionPageKeybindings.pas' {FrameOptionPageKeybindings: TFrame},
  PluginConfig in '..\Source\PluginConfig.pas',
  PluginConfigCore in '..\Source\PluginConfigCore.pas',
  AtomicFileReplace in '..\Source\Shared\AtomicFileReplace.pas',
  TypedNumber in '..\Source\Shared\TypedNumber.pas',
  ChildProcessJob in '..\Source\Shared\ChildProcessJob.pas',
  SettingsDocument in '..\Source\SettingsDocument.pas',
  DirectiveRules in '..\Source\Shared\PascalParser\DirectiveRules.pas',
  ConditionalTokens in '..\Source\Shared\PascalParser\ConditionalTokens.pas',
  TextDecoding in '..\Source\Shared\TextDecoding.pas',
  FaultRules in '..\Source\Shared\FaultRules.pas',
  VariantDefaults in '..\Source\Shared\VariantDefaults.pas',
  ShortCutUses in '..\Source\Shared\ShortCutUses.pas',
  FrmeOptionPageFileCleaner in '..\Source\FileCleaner\FrmeOptionPageFileCleaner.pas' {FrameOptionPageFileCleaner: TFrame},
  CompileBackupStore in '..\Source\CompileBackup\CompileBackupStore.pas',
  FrmeOptionPageCompileBackup in '..\Source\CompileBackup\FrmeOptionPageCompileBackup.pas' {FrameOptionPageCompileBackup: TFrame},
  RegisterPlugins in '..\Source\RegisterPlugins.pas',
  FeatureSwitches in '..\Source\FeatureSwitches.pas',
  IndexedLifetime in '..\Source\Shared\IndexedLifetime.pas',
  TeardownSteps in '..\Source\Shared\TeardownSteps.pas',
  IntervalTimer in '..\Source\Shared\IntervalTimer.pas',
  IdeDockableWindow in '..\Source\Shared\IDE\IdeDockableWindow.pas',
  GalleryItem in '..\Source\Shared\IDE\GalleryItem.pas',
  InheritedFormCreator in '..\Source\Shared\IDE\InheritedFormCreator.pas',
  LabelMarginHelper in '..\Source\FormDesignerHelpers\LabelMarginHelper.pas',
  FrmeOptionPageFormDesigner in '..\Source\FormDesignerHelpers\FrmeOptionPageFormDesigner.pas' {FrameOptionPageFormDesigner: TFrame},
  FrmeBase in '..\Source\FrmeBase.pas' {FrameBase: TFrame},
  UseUnitCore in '..\Source\FileSelector\UseUnitCore.pas',
  FrmFileSelector in '..\Source\FileSelector\FrmFileSelector.pas' {FormFileSelector},
  RemoveExplicitProperty in '..\Source\FormDesignerHelpers\RemoveExplicitProperty.pas',
  RemoveTextHeightProperty in '..\Source\FormDesignerHelpers\RemoveTextHeightProperty.pas',
  DesignerSizeGuides in '..\Source\FormDesignerHelpers\DesignerSizeGuides.pas',
  SizeGuideSettings in '..\Source\FormDesignerHelpers\SizeGuideSettings.pas',
  SizeGuideDialogs in '..\Source\FormDesignerHelpers\SizeGuideDialogs.pas',
  DSUFeatures in '..\Source\DSUFeatures\DSUFeatures.pas',
  FrmeOptionPageDSUFeatures in '..\Source\DSUFeatures\FrmeOptionPageDSUFeatures.pas' {FrameOptionPageDSUFeatures: TFrame},
  ComponentSelector in '..\Source\ComponentSelector\ComponentSelector.pas',
  FrmeOptionPageComponentSelector in '..\Source\ComponentSelector\FrmeOptionPageComponentSelector.pas' {FrameOptionPageComponentSelector: TFrame},
  InterceptIntf in '..\CompileInterceptor\Source\InterceptIntf.pas',
  InterceptLoader in '..\CompileInterceptor\Source\InterceptLoader.pas',
  DelphiDesignerParser in '..\Source\Shared\PascalParser\DelphiDesignerParser.pas',
  DelphiExpr in '..\Source\Shared\PascalParser\DelphiExpr.pas',
  DelphiLexer in '..\Source\Shared\PascalParser\DelphiLexer.pas',
  DelphiParserContainers in '..\Source\Shared\PascalParser\DelphiParserContainers.pas',
  DelphiPreproc in '..\Source\Shared\PascalParser\DelphiPreproc.pas',
  IDENotifiers in '..\Source\Shared\IDE\IDENotifiers.pas',
  ModuleData in '..\Source\Shared\IDE\ModuleData.pas',
  ProjectResource in '..\Source\Shared\IDE\ProjectResource.pas',
  IDEHooks in '..\Source\Shared\IDE\IDEHooks.pas',
  ImportHooking in '..\Source\Shared\ImportHooking.pas',
  SimpleXmlDoc in '..\Source\Shared\Xml\SimpleXmlDoc.pas',
  SimpleXmlIntf in '..\Source\Shared\Xml\SimpleXmlIntf.pas',
  SimpleXmlImport in '..\Source\Shared\Xml\SimpleXmlImport.pas',
  UnitVersionInfo in '..\Source\Shared\IDE\UnitVersionInfo.pas',
  IDEUtils in '..\Source\Shared\IDE\IDEUtils.pas',
  IDEHashLists in '..\Source\Shared\IDE\IDEHashLists.pas',
  DirMacros in '..\Source\Shared\IDE\DirMacros.pas',
  VersionInfoKeys in '..\Source\Shared\IDE\VersionInfoKeys.pas',
  IconData in '..\Source\Shared\IconData.pas',
  IdeFolders in '..\Source\Shared\IDE\IdeFolders.pas',
  Hooking in '..\Source\Shared\Hooking.pas',
  TreePageOptionsSlot in '..\Source\Shared\IDE\Options\TreePageOptionsSlot.pas',
  TopSearchBarSetting in '..\Source\DSUFeatures\TopSearchBarSetting.pas',
  VclAtomSweepCore in '..\Source\DSUFeatures\VclAtomSweepCore.pas',
  VclAtomSweep in '..\Source\DSUFeatures\VclAtomSweep.pas',
  CleanupDebuggeeAtoms in '..\Source\DSUFeatures\CleanupDebuggeeAtoms.pas',
  DDevExtOptionsPages in '..\Source\Shared\IDE\Options\DDevExtOptionsPages.pas',
  OptionsPageGroups in '..\Source\Shared\IDE\Options\OptionsPageGroups.pas',
  OptionsListHelp in '..\Source\Shared\IDE\Options\OptionsListHelp.pas',
  TreePages in '..\Source\Shared\IDE\Options\TreePages.pas',
  FrmBase in '..\Source\Shared\IDE\FrmBase.pas' {FormBase},
  HtHint in '..\Source\Shared\IDE\HtHint.pas',
  ToolsAPIHelpers in '..\Source\Shared\IDE\ToolsAPIHelpers.pas',
  IDEDialogs in '..\Source\Shared\IDE\IDEDialogs.pas',
  IDEModules in '..\Source\Shared\IDE\IDEModules.pas',
  FrmSwitchToModuleProject in '..\Source\CompileProgress\FrmSwitchToModuleProject.pas' {FormSwitchToModuleProject},
  FocusEditor in '..\Source\Editor\FocusEditor.pas',
  EditPopupCtrl in '..\Source\EditPopupCtrl.pas',
  VirtTreeHandler in '..\Source\VirtTreeHandler.pas',
  StartParameterClasses in '..\Source\StartParameterManager\StartParameterClasses.pas',
  StartParameterRun64 in '..\Source\StartParameterManager\StartParameterRun64.pas',
  StartParameterCtrl in '..\Source\StartParameterManager\StartParameterCtrl.pas',
  StartParameterManagerReg in '..\Source\StartParameterManager\StartParameterManagerReg.pas',
  CompilerClearOtherStates in '..\Source\CompileProgress\CompilerClearOtherStates.pas',
  TaskbarIntf in '..\Source\TaskbarIntf.pas',
  FrmReloadFiles in '..\Source\Editor\FrmReloadFiles.pas' {FormReloadFiles},
  DocModuleHandler in '..\Source\Editor\DocModuleHandler.pas',
  ReloadFilesCore in '..\Source\Editor\ReloadFilesCore.pas',
  CodeInsightHandling in '..\Source\Editor\CodeInsightHandling.pas',
  DisableAlphaSortClassCompletion in '..\Source\DSUFeatures\DisableAlphaSortClassCompletion.pas',
  FrmBuildStatistics in '..\Source\CompileProgress\FrmBuildStatistics.pas' {FormBuildStatistics},
  DependencyViewer in '..\Source\DependencyViewer\DependencyViewer.pas',
  DependencyViewerCore in '..\Source\DependencyViewer\DependencyViewerCore.pas',
  FrmDependencyViewer in '..\Source\DependencyViewer\FrmDependencyViewer.pas' {FormDependencyViewer},
  FrmeOptionPageDependencyViewer in '..\Source\DependencyViewer\FrmeOptionPageDependencyViewer.pas' {FrameOptionPageDependencyViewer: TFrame},
  FrmLayerConfig in '..\Source\DependencyViewer\FrmLayerConfig.pas' {FormLayerConfig},
  UnusedUnitDetector in '..\Source\UnusedUnitDetector\UnusedUnitDetector.pas',
  UnusedUnitCore in '..\Source\UnusedUnitDetector\UnusedUnitCore.pas',
  ProjectSources in '..\Source\Shared\PascalParser\ProjectSources.pas',
  CsvFormat in '..\Source\Shared\CsvFormat.pas',
  ScannedLines in '..\Source\Shared\ScannedLines.pas',
  ResultRows in '..\Source\Shared\ResultRows.pas',
  FrmScanResults in '..\Source\Shared\IDE\FrmScanResults.pas' {FormScanResults},
  FrmUnusedUnitDetector in '..\Source\UnusedUnitDetector\FrmUnusedUnitDetector.pas' {FormUnusedUnitDetector},
  FrmeOptionPageUnusedUnitDetector in '..\Source\UnusedUnitDetector\FrmeOptionPageUnusedUnitDetector.pas' {FrameOptionPageUnusedUnitDetector: TFrame},
  TodoAggregator in '..\Source\TodoAggregator\TodoAggregator.pas',
  TodoAggregatorCore in '..\Source\TodoAggregator\TodoAggregatorCore.pas',
  FrmTodoAggregator in '..\Source\TodoAggregator\FrmTodoAggregator.pas' {FormTodoAggregator},
  FrmeOptionPageTodoAggregator in '..\Source\TodoAggregator\FrmeOptionPageTodoAggregator.pas' {FrameOptionPageTodoAggregator: TFrame},
  CodeStyleCore in '..\Source\CodeStyleChecker\CodeStyleCore.pas',
  CodeStyleChecker in '..\Source\CodeStyleChecker\CodeStyleChecker.pas',
  FrmCodeStyleChecker in '..\Source\CodeStyleChecker\FrmCodeStyleChecker.pas' {FormCodeStyleChecker},
  FrmeOptionPageCodeStyle in '..\Source\CodeStyleChecker\FrmeOptionPageCodeStyle.pas' {FrameOptionPageCodeStyle: TFrame},
  FrmTypePrefixEditor in '..\Source\CodeStyleChecker\FrmTypePrefixEditor.pas' {FormTypePrefixEditor},
  DeadCodeDetector in '..\Source\DeadCodeDetector\DeadCodeDetector.pas',
  DeadCodeCore in '..\Source\DeadCodeDetector\DeadCodeCore.pas',
  FrmDeadCodeDetector in '..\Source\DeadCodeDetector\FrmDeadCodeDetector.pas' {FormDeadCodeDetector},
  FrmeOptionPageDeadCode in '..\Source\DeadCodeDetector\FrmeOptionPageDeadCode.pas' {FrameOptionPageDeadCode: TFrame},
  UnreachableCodeDetector in '..\Source\UnreachableCodeDetector\UnreachableCodeDetector.pas',
  UnreachableCodeCore in '..\Source\UnreachableCodeDetector\UnreachableCodeCore.pas',
  FrmUnreachableCodeDetector in '..\Source\UnreachableCodeDetector\FrmUnreachableCodeDetector.pas' {FormUnreachableCodeDetector},
  FrmeOptionPageUnreachableCode in '..\Source\UnreachableCodeDetector\FrmeOptionPageUnreachableCode.pas' {FrameOptionPageUnreachableCode: TFrame},
  UsesClauseManagerCore in '..\Source\UsesClauseManager\UsesClauseManagerCore.pas',
  DecirculariserCore in '..\Source\Decirculariser\DecirculariserCore.pas',
  IdeUnitSource in '..\Source\Decirculariser\IdeUnitSource.pas',
  Decirculariser in '..\Source\Decirculariser\Decirculariser.pas',
  FrmDecirculariser in '..\Source\Decirculariser\FrmDecirculariser.pas' {FormDecirculariser},
  FrmeOptionPageDecirculariser in '..\Source\Decirculariser\FrmeOptionPageDecirculariser.pas' {FrameOptionPageDecirculariser: TFrame},
  UsesClauseManager in '..\Source\UsesClauseManager\UsesClauseManager.pas',
  FrmUsesClauseManager in '..\Source\UsesClauseManager\FrmUsesClauseManager.pas' {FormUsesClauseManager},
  FrmeOptionPageUsesClause in '..\Source\UsesClauseManager\FrmeOptionPageUsesClause.pas' {FrameOptionPageUsesClause: TFrame},
  EmptyEventHandlerCore in '..\Source\EmptyEventHandlerDetector\EmptyEventHandlerCore.pas',
  EmptyEventHandlerDetector in '..\Source\EmptyEventHandlerDetector\EmptyEventHandlerDetector.pas',
  FrmEmptyEventHandlerDetector in '..\Source\EmptyEventHandlerDetector\FrmEmptyEventHandlerDetector.pas' {FormEmptyEventHandlerDetector},
  FrmeOptionPageEmptyHandler in '..\Source\EmptyEventHandlerDetector\FrmeOptionPageEmptyHandler.pas' {FrameOptionPageEmptyHandler: TFrame},
  DfmPasConsistency in '..\Source\DfmPasConsistency\DfmPasConsistency.pas',
  DfmPasConsistencyCore in '..\Source\DfmPasConsistency\DfmPasConsistencyCore.pas',
  FrmDfmPasConsistency in '..\Source\DfmPasConsistency\FrmDfmPasConsistency.pas' {FormDfmPasConsistency},
  FrmeOptionPageDfmPas in '..\Source\DfmPasConsistency\FrmeOptionPageDfmPas.pas' {FrameOptionPageDfmPas: TFrame},
  CodeQualityCore in '..\Source\CodeQualityAnalyzer\CodeQualityCore.pas',
  CodeQualityAnalyzer in '..\Source\CodeQualityAnalyzer\CodeQualityAnalyzer.pas',
  FrmCodeQualityAnalyzer in '..\Source\CodeQualityAnalyzer\FrmCodeQualityAnalyzer.pas' {FormCodeQualityAnalyzer},
  FrmeOptionPageCodeQuality in '..\Source\CodeQualityAnalyzer\FrmeOptionPageCodeQuality.pas' {FrameOptionPageCodeQuality: TFrame},
  PathCompactorCore in '..\Source\PathCompactor\PathCompactorCore.pas',
  FolderProbe in '..\Source\PathCompactor\FolderProbe.pas',
  LibraryPathBackups in '..\Source\LibraryPathSorter\LibraryPathBackups.pas',
  LibraryPathRegistry in '..\Source\LibraryPathSorter\LibraryPathRegistry.pas',
  PathListMoves in '..\Source\LibraryPathSorter\PathListMoves.pas',
  LibraryPathSorter in '..\Source\LibraryPathSorter\LibraryPathSorter.pas',
  FrmLibraryPathSorter in '..\Source\LibraryPathSorter\FrmLibraryPathSorter.pas' {FormLibraryPathSorter},
  PathCompactorEnvVars in '..\Source\PathCompactor\PathCompactorEnvVars.pas',
  CreatedVariables in '..\Source\PathCompactor\CreatedVariables.pas',
  PathCompactor in '..\Source\PathCompactor\PathCompactor.pas',
  FrmPathCompactor in '..\Source\PathCompactor\FrmPathCompactor.pas' {FormPathCompactor},
  ProjectGroupSorterCore in '..\Source\ProjectGroupSorter\ProjectGroupSorterCore.pas',
  ProjectGroupSorter in '..\Source\ProjectGroupSorter\ProjectGroupSorter.pas',
  ParallelBuildCore in '..\Source\ParallelBuild\ParallelBuildCore.pas',
  ParallelBuildRunner in '..\Source\ParallelBuild\ParallelBuildRunner.pas',
  ParallelBuild in '..\Source\ParallelBuild\ParallelBuild.pas',
  FrmeOptionPageParallelBuild in '..\Source\ParallelBuild\FrmeOptionPageParallelBuild.pas' {FrameOptionPageParallelBuild: TFrame},
  FileWatcher in '..\Source\Shared\FileWatcher.pas',
  ModulePin in '..\Source\Shared\ModulePin.pas',
  ExternalModMonitor in '..\Source\ExternalModMonitor\ExternalModMonitor.pas',
  ExternalModMonitorCore in '..\Source\ExternalModMonitor\ExternalModMonitorCore.pas',
  FrmeOptionPageExternalModMonitor in '..\Source\ExternalModMonitor\FrmeOptionPageExternalModMonitor.pas' {FrameOptionPageExternalModMonitor: TFrame},
  CodeEditorFanOut in '..\Source\Editor\CodeEditorFanOut.pas',
  CodeEditorEventsHub in '..\Source\Editor\CodeEditorEventsHub.pas',
  MethodSeparatorsCore in '..\Source\MethodSeparators\MethodSeparatorsCore.pas',
  MethodSeparators in '..\Source\MethodSeparators\MethodSeparators.pas',
  FrmeOptionPageMethodSeparators in '..\Source\MethodSeparators\FrmeOptionPageMethodSeparators.pas' {FrameOptionPageMethodSeparators: TFrame},
  FormWheelScroll in '..\Source\FormMouseScroll\FormWheelScroll.pas',
  FormMouseScroll in '..\Source\FormMouseScroll\FormMouseScroll.pas',
  FrmeOptionPageFormMouseScroll in '..\Source\FormMouseScroll\FrmeOptionPageFormMouseScroll.pas' {FrameOptionPageFormMouseScroll: TFrame},
  StructureViewCollapseCore in '..\Source\StructureView\StructureViewCollapseCore.pas',
  StructureViewCollapse in '..\Source\StructureView\StructureViewCollapse.pas',
  FrmeOptionPageStructureView in '..\Source\StructureView\FrmeOptionPageStructureView.pas' {FrameOptionPageStructureView: TFrame},
  SmartDesktopCore in '..\Source\SmartDesktop\SmartDesktopCore.pas',
  SmartDesktop in '..\Source\SmartDesktop\SmartDesktop.pas',
  FrmeOptionPageSmartDesktop in '..\Source\SmartDesktop\FrmeOptionPageSmartDesktop.pas' {FrameOptionPageSmartDesktop: TFrame},
  ActivateProjectCore in '..\Source\ActivateProject\ActivateProjectCore.pas',
  ActivateProjectViews in '..\Source\ActivateProject\ActivateProjectViews.pas',
  ProjectActivation in '..\Source\ActivateProject\ProjectActivation.pas',
  ActivateProject in '..\Source\ActivateProject\ActivateProject.pas',
  FrmeOptionPageProjects in '..\Source\ActivateProject\FrmeOptionPageProjects.pas' {FrameOptionPageProjects: TFrame},
  FileActionsCore in '..\Source\FileActions\FileActionsCore.pas',
  FileActionsMenuAction in '..\Source\FileActions\FileActionsMenuAction.pas',
  FileActionsShell in '..\Source\FileActions\FileActionsShell.pas',
  FileActions in '..\Source\FileActions\FileActions.pas',
  FrmeOptionPageFileActions in '..\Source\FileActions\FrmeOptionPageFileActions.pas' {FrameOptionPageFileActions: TFrame},
  CodeTemplateCore in '..\Source\CodeTemplateWizard\CodeTemplateCore.pas',
  CodeTemplateViews in '..\Source\CodeTemplateWizard\CodeTemplateViews.pas',
  CodeTemplateWizard in '..\Source\CodeTemplateWizard\CodeTemplateWizard.pas',
  WatchPropertyGroupsCore in '..\Source\WatchPropertyGroups\WatchPropertyGroupsCore.pas',
  WatchPropertyGroupsViews in '..\Source\WatchPropertyGroups\WatchPropertyGroupsViews.pas' {WatchPropertyGroupsFrame: TFrame},
  WatchPropertyGroups in '..\Source\WatchPropertyGroups\WatchPropertyGroups.pas',
  VisualFormsCore in '..\Source\VisualForms\VisualFormsCore.pas',
  VisualFormsPicture in '..\Source\VisualForms\VisualFormsPicture.pas',
  VisualFormsViews in '..\Source\VisualForms\VisualFormsViews.pas' {VisualFormsFrame: TFrame},
  VisualFormsFeature in '..\Source\VisualForms\VisualFormsFeature.pas',
  FrmeOptionPageVisualForms in '..\Source\VisualForms\FrmeOptionPageVisualForms.pas' {FrameOptionPageVisualForms: TFrame},
  DebugVisualizerCore in '..\Source\DebugVisualizerWizard\DebugVisualizerCore.pas',
  DebugVisualizerViews in '..\Source\DebugVisualizerWizard\DebugVisualizerViews.pas',
  DebugVisualizerWizard in '..\Source\DebugVisualizerWizard\DebugVisualizerWizard.pas',
  ConsoleCore in '..\Source\Console\ConsoleCore.pas',
  ConsoleViews in '..\Source\Console\ConsoleViews.pas' {ConsoleFrame: TFrame},
  ConsoleFeature in '..\Source\Console\ConsoleFeature.pas',
  FrmeOptionPageConsole in '..\Source\Console\FrmeOptionPageConsole.pas' {FrameOptionPageConsole: TFrame},
  BookmarkGuideCore in '..\Source\BookmarkGuide\BookmarkGuideCore.pas',
  BookmarkGuideViews in '..\Source\BookmarkGuide\BookmarkGuideViews.pas',
  BookmarkGuideFeature in '..\Source\BookmarkGuide\BookmarkGuideFeature.pas',
  FrmeOptionPageBookmarkGuide in '..\Source\BookmarkGuide\FrmeOptionPageBookmarkGuide.pas' {FrameOptionPageBookmarkGuide: TFrame},
  ActionHintsCore in '..\Source\Hints\ActionHintsCore.pas',
  ActionHintsViews in '..\Source\Hints\ActionHintsViews.pas',
  ActionHintsFeature in '..\Source\Hints\ActionHintsFeature.pas',
  FrmeOptionPageActionHints in '..\Source\Hints\FrmeOptionPageActionHints.pas' {FrameOptionPageActionHints: TFrame},
  SettingsTransferCore in '..\Source\SettingsTransfer\SettingsTransferCore.pas',
  SettingsTransfer in '..\Source\SettingsTransfer\SettingsTransfer.pas',
  FrmeOptionPageSettingsTransfer in '..\Source\SettingsTransfer\FrmeOptionPageSettingsTransfer.pas' {FrameOptionPageSettingsTransfer: TFrame},
  gllDelphiDFMParser in '..\Source\Shared\PascalParser\gllDelphiDFMParser.pas',
  gllDfmCompare in '..\Source\Shared\PascalParser\gllDfmCompare.pas',
  DfmLinkGuardCore in '..\Source\DfmLinkGuard\DfmLinkGuardCore.pas',
  DfmLinkGuard in '..\Source\DfmLinkGuard\DfmLinkGuard.pas',
  FrmeOptionPageDfmLinkGuard in '..\Source\DfmLinkGuard\FrmeOptionPageDfmLinkGuard.pas' {FrameOptionPageDfmLinkGuard: TFrame};

var
  AboutBoxServices: IOTAAboutBoxServices = nil;
  AboutBoxIndex: Integer = -1;

procedure DoneWizard;
begin
  try
    try
      UninstallHooks;
    finally
      if AboutBoxServices <> nil then
      begin
        if AboutBoxIndex >= 0 then
          AboutBoxServices.RemovePluginInfo(AboutBoxIndex);
        AboutBoxServices := nil;
      end;
    end;
  except
    on E: Exception do
    begin
      {$IFNDEF CPUX64}
      MessageBox(0, PChar(E.Message), PChar('DDevExtensions - ' + string(E.ClassName)), MB_OK or MB_ICONERROR);
      {$ELSE}
      LogWin64UnloadStep('DoneWizard', E); // silent on screen, but never without a trace
      {$ENDIF}
      // Win64: the IDE tears down design-time BPLs (notably ElevateDB's
      // edbrun240rsdelphiwin6413.bpl) in a different order than Win32, and a
      // dependent-BPL AV during their own finalization bubbles up to our outer
      // try/except. We have no recourse — the IDE is exiting anyway — so swallow
      // the exception silently rather than misattribute the AV to our plugin via
      // a "DDevExtensions - EAccessViolation" dialog. The IDE's own JIT exception
      // handler still gets a chance to show its native dialog if it wants to.
    end;
  end;
end;

function InitWizard(const BorlandIDEServices: IBorlandIDEServices;
  RegisterProc: TWizardRegisterProc; var Terminate: TWizardTerminateProc): Boolean; stdcall;
begin
  Terminate := DoneWizard;
  Result := True;
  // No exception may leave this stdcall entry point into the IDE's expert loader: it would arrive there
  // with no word of which expert failed
  try
    if Supports(BorlandIDEServices, IOTAAboutBoxServices, AboutBoxServices) then
    begin
      AboutBoxIndex := AboutBoxServices.AddPluginInfo(
        sPluginName,
        sPluginName + sLineBreak +
        sLineBreak +
        sPluginAboutText,
        0
      );
    end;
  except
    on E: Exception do
      UserNotices.Add('DDevExtensions could not add itself to the IDE''s About box: ' +
        string(E.ClassName) + ': ' + E.Message, nkWarning);
  end;

  // Report a failure here too, and keep Terminate so DoneWizard still undoes
  // whatever part of InstallHooks did run.
  try
    InstallHooks;
  except
    on E: Exception do
      // Kept until the IDE's main form is up: a box now would open behind the splash screen
      UserNotices.Add('DDevExtensions could not start completely:' + sLineBreak + sLineBreak +
        string(E.ClassName) + ': ' + E.Message, nkError);
  end;
end;

{$R *.res}

exports
  InitWizard name WizardEntryPoint;

begin
  ShowOnSplashScreen;
end.

