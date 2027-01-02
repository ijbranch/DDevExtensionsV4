program DDevExtUnitTestsDUnitX;

{ Two runners, chosen by conditional define:

    GUI_TEST_RUNNER   - the DUnitX VCL GUI runner, for interactive use.  Opt-in.
    (not defined)     - the console runner: GllDUnitX.SuiteRunner with a per-test FastMM5 leak check, an NUnit XML
                        report and an exit code ( below ).  Every configuration builds it; it is what an unattended
                        run calls.

  The TestInsight runner is gone ( 2026-11-19 ): TestInsight was removed from the IDE deliberately, and its host exits
  SILENTLY with code 0 when no TestInsight server is listening, a fake green the Debug configuration produced. }

{$IFDEF GUI_TEST_RUNNER}
  {$APPTYPE GUI}
{$ELSE}
  {$APPTYPE CONSOLE}
{$ENDIF}
{$STRONGLINKTYPES ON}
// No EurekaLog in this test runner ( 2026-11-19 ): it raises a modal dialog for every
// exception, even the ones DUnitX handles, which blocks an unattended run.  The .dproj defines EUREKALOG; these undo it.
{$UNDEF EurekaLog}
{$UNDEF EUREKALOG}
{$UNDEF EUREKALOG_VER7}

uses
  // FastMM5 FIRST, as the memory manager the per-test leak check measures ( GllDUnitX.SuiteRunner )
  FastMM5,
  {$IFDEF EurekaLog}
  EMemLeaks,
  EResLeaks,
  EFastMM5Support,
  EResourceStrings,
  EDebugJCL,
  EDebugExports,
  EFixSafeCallException,
  EMapWin32,
  EAppVCL,
  EDialogWinAPIMSClassic,
  EDialogWinAPIEurekaLogDetailed,
  EDialogWinAPIStepsToReproduce,
  EBase,
  EExtraExceptionInfo,
  ExceptionLog7,
  {$ENDIF EurekaLog}
  System.SysUtils,
  Vcl.Forms,
  Vcl.Controls,
  Vcl.Themes,
  Vcl.Styles,
  {$IFDEF GUI_TEST_RUNNER}
  DUnitX.Loggers.GUI.VCL,
  {$ENDIF}
  {$IFNDEF GUI_TEST_RUNNER}
  GllDUnitX.SuiteRunner,
  {$ENDIF}
  DUnitX.TestFramework,
  gllDelphiDFMParser in '..\Source\Shared\PascalParser\gllDelphiDFMParser.pas',
  TestDfmParserDUnitX in 'TestDfmParserDUnitX.pas',
  gllDfmCompare in '..\Source\Shared\PascalParser\gllDfmCompare.pas',
  TestDfmCompareDUnitX in 'TestDfmCompareDUnitX.pas',
  DfmLinkGuardCore in '..\Source\DfmLinkGuard\DfmLinkGuardCore.pas',
  TestDfmLinkGuardCoreDUnitX in 'TestDfmLinkGuardCoreDUnitX.pas',
  DfmLinkCheck in '..\Tools\DfmNoiseMeasure\DfmLinkCheck.pas',
  TestDfmLinkCheckDUnitX in 'TestDfmLinkCheckDUnitX.pas',
  ProjectGroupSorterCore in '..\Source\ProjectGroupSorter\ProjectGroupSorterCore.pas',
  TestProjectGroupSorterDUnitX in 'TestProjectGroupSorterDUnitX.pas',
  ParallelBuildCore in '..\Source\ParallelBuild\ParallelBuildCore.pas',
  ParallelBuildRunner in '..\Source\ParallelBuild\ParallelBuildRunner.pas',
  TestParallelBuildCoreDUnitX in 'TestParallelBuildCoreDUnitX.pas',
  TestParallelBuildRunnerDUnitX in 'TestParallelBuildRunnerDUnitX.pas',
  PathCompactorCore in '..\Source\PathCompactor\PathCompactorCore.pas',
  FolderProbe in '..\Source\PathCompactor\FolderProbe.pas',
  TestPathCompactorDUnitX in 'TestPathCompactorDUnitX.pas',
  TestFolderProbeDUnitX in 'TestFolderProbeDUnitX.pas',
  SimpleXmlIntf in '..\Source\Shared\Xml\SimpleXmlIntf.pas',
  SimpleXmlDoc in '..\Source\Shared\Xml\SimpleXmlDoc.pas',
  SimpleXmlImport in '..\Source\Shared\Xml\SimpleXmlImport.pas',
  LibraryPathBackups in '..\Source\LibraryPathSorter\LibraryPathBackups.pas',
  LibraryPathRegistry in '..\Source\LibraryPathSorter\LibraryPathRegistry.pas',
  TestLibraryPathBackupsDUnitX in 'TestLibraryPathBackupsDUnitX.pas',
  TestLibraryPathRegistryDUnitX in 'TestLibraryPathRegistryDUnitX.pas',
  UsesClauseManagerCore in '..\Source\UsesClauseManager\UsesClauseManagerCore.pas',
  DelphiLexer in '..\Source\Shared\PascalParser\DelphiLexer.pas',
  UseUnitCore in '..\Source\FileSelector\UseUnitCore.pas',
  UsesClauseShapes in 'UsesClauseShapes.pas',
  TestUseUnitCoreDUnitX in 'TestUseUnitCoreDUnitX.pas',
  PathListMoves in '..\Source\LibraryPathSorter\PathListMoves.pas',
  PathCompactorEnvVars in '..\Source\PathCompactor\PathCompactorEnvVars.pas',
  CreatedVariables in '..\Source\PathCompactor\CreatedVariables.pas',
  TestCreatedVariablesDUnitX in 'TestCreatedVariablesDUnitX.pas',
  TestPathVariablesDUnitX in 'TestPathVariablesDUnitX.pas',
  TestPathListMovesDUnitX in 'TestPathListMovesDUnitX.pas',
  TestUsesClauseManagerCoreDUnitX in 'TestUsesClauseManagerCoreDUnitX.pas',
  DecirculariserCore in '..\Source\Decirculariser\DecirculariserCore.pas',
  TestDecirculariserCoreDUnitX in 'TestDecirculariserCoreDUnitX.pas',
  MethodSeparatorsCore in '..\Source\MethodSeparators\MethodSeparatorsCore.pas',
  TestMethodSeparatorsCoreDUnitX in 'TestMethodSeparatorsCoreDUnitX.pas',
  TestDelphiLexerDUnitX in 'TestDelphiLexerDUnitX.pas',
  DelphiParserContainers in '..\Source\Shared\PascalParser\DelphiParserContainers.pas',
  TestDelphiParserContainersDUnitX in 'TestDelphiParserContainersDUnitX.pas',
  DelphiExpr in '..\Source\Shared\PascalParser\DelphiExpr.pas',
  TestDelphiExprDUnitX in 'TestDelphiExprDUnitX.pas',
  DelphiPreproc in '..\Source\Shared\PascalParser\DelphiPreproc.pas',
  TestDelphiPreprocDUnitX in 'TestDelphiPreprocDUnitX.pas',
  DelphiDesignerParser in '..\Source\Shared\PascalParser\DelphiDesignerParser.pas',
  TestDelphiDesignerParserDUnitX in 'TestDelphiDesignerParserDUnitX.pas',
  DeadCodeCore in '..\Source\DeadCodeDetector\DeadCodeCore.pas',
  TestDeadCodeCoreDUnitX in 'TestDeadCodeCoreDUnitX.pas',
  CodeQualityCore in '..\Source\CodeQualityAnalyzer\CodeQualityCore.pas',
  TestCodeQualityCoreDUnitX in 'TestCodeQualityCoreDUnitX.pas',
  CodeStyleCore in '..\Source\CodeStyleChecker\CodeStyleCore.pas',
  TestCodeStyleCoreDUnitX in 'TestCodeStyleCoreDUnitX.pas',
  UnreachableCodeCore in '..\Source\UnreachableCodeDetector\UnreachableCodeCore.pas',
  TestUnreachableCodeCoreDUnitX in 'TestUnreachableCodeCoreDUnitX.pas',
  UnusedUnitCore in '..\Source\UnusedUnitDetector\UnusedUnitCore.pas',
  TestUnusedUnitCoreDUnitX in 'TestUnusedUnitCoreDUnitX.pas',
  EmptyEventHandlerCore in '..\Source\EmptyEventHandlerDetector\EmptyEventHandlerCore.pas',
  TestEmptyEventHandlerCoreDUnitX in 'TestEmptyEventHandlerCoreDUnitX.pas',
  CompileBackupStore in '..\Source\CompileBackup\CompileBackupStore.pas',
  TestCompileBackupStoreDUnitX in 'TestCompileBackupStoreDUnitX.pas',
  BuildStatisticsCore in '..\Source\CompileProgress\BuildStatisticsCore.pas',
  TestBuildStatisticsCoreDUnitX in 'TestBuildStatisticsCoreDUnitX.pas',
  UnitMetrics in '..\Source\CompileProgress\UnitMetrics.pas',
  TestUnitMetricsDUnitX in 'TestUnitMetricsDUnitX.pas',
  FrmExcelExport in '..\Source\ExcelExport\FrmExcelExport.pas' {FormExcelExport},
  TestExcelExportDUnitX in 'TestExcelExportDUnitX.pas',
  InterceptIntf in '..\CompileInterceptor\Source\InterceptIntf.pas',
  InterceptDispatch in '..\CompileInterceptor\Source\InterceptDispatch.pas',
  TestInterceptDispatchDUnitX in 'TestInterceptDispatchDUnitX.pas',
  PluginConfigCore in '..\Source\PluginConfigCore.pas',
  AtomicFileReplace in '..\Source\Shared\AtomicFileReplace.pas',
  TypedNumber in '..\Source\Shared\TypedNumber.pas',
  ChildProcessJob in '..\Source\Shared\ChildProcessJob.pas',
  TestChildProcessJobDUnitX in 'TestChildProcessJobDUnitX.pas',
  DirectiveRules in '..\Source\Shared\PascalParser\DirectiveRules.pas',
  ConditionalTokens in '..\Source\Shared\PascalParser\ConditionalTokens.pas',
  TestDirectiveRulesDUnitX in 'TestDirectiveRulesDUnitX.pas',
  TestConditionalTokensDUnitX in 'TestConditionalTokensDUnitX.pas',
  TextDecoding in '..\Source\Shared\TextDecoding.pas',
  TestTextDecodingDUnitX in 'TestTextDecodingDUnitX.pas',
  FaultRules in '..\Source\Shared\FaultRules.pas',
  VariantDefaults in '..\Source\Shared\VariantDefaults.pas',
  TestFaultRulesDUnitX in 'TestFaultRulesDUnitX.pas',
  ShortCutUses in '..\Source\Shared\ShortCutUses.pas',
  TestShortCutUsesDUnitX in 'TestShortCutUsesDUnitX.pas',
  TestPluginConfigCoreDUnitX in 'TestPluginConfigCoreDUnitX.pas',
  FeatureSwitches in '..\Source\FeatureSwitches.pas',
  TestFeatureSwitchesDUnitX in 'TestFeatureSwitchesDUnitX.pas',
  IndexedLifetime in '..\Source\Shared\IndexedLifetime.pas',
  TestIndexedLifetimeDUnitX in 'TestIndexedLifetimeDUnitX.pas',
  TeardownSteps in '..\Source\Shared\TeardownSteps.pas',
  TestTeardownDUnitX in 'TestTeardownDUnitX.pas',
  TreePages in '..\Source\Shared\IDE\Options\TreePages.pas',
  TreePageOptionsSlot in '..\Source\Shared\IDE\Options\TreePageOptionsSlot.pas',
  OptionsPageGroups in '..\Source\Shared\IDE\Options\OptionsPageGroups.pas',
  OptionsListHelp in '..\Source\Shared\IDE\Options\OptionsListHelp.pas',
  TestOptionsListHelpDUnitX in 'TestOptionsListHelpDUnitX.pas',
  TestOptionsPageGroupsDUnitX in 'TestOptionsPageGroupsDUnitX.pas',
  TestTreePageOptionsSlotDUnitX in 'TestTreePageOptionsSlotDUnitX.pas' {FakeTreePageFrame: TFrame},
  TopSearchBarSetting in '..\Source\DSUFeatures\TopSearchBarSetting.pas',
  TestTopSearchBarSettingDUnitX in 'TestTopSearchBarSettingDUnitX.pas',
  VclAtomSweepCore in '..\Source\DSUFeatures\VclAtomSweepCore.pas',
  VclAtomSweep in '..\Source\DSUFeatures\VclAtomSweep.pas',
  TestVclAtomSweepDUnitX in 'TestVclAtomSweepDUnitX.pas',
  SizeGuideSettings in '..\Source\FormDesignerHelpers\SizeGuideSettings.pas',
  TestSizeGuideSettingsDUnitX in 'TestSizeGuideSettingsDUnitX.pas',
  FormWheelScroll in '..\Source\FormMouseScroll\FormWheelScroll.pas',
  TestFormWheelScrollDUnitX in 'TestFormWheelScrollDUnitX.pas',
  IntervalTimer in '..\Source\Shared\IntervalTimer.pas',
  TestIntervalTimerDUnitX in 'TestIntervalTimerDUnitX.pas',
  StructureViewCollapseCore in '..\Source\StructureView\StructureViewCollapseCore.pas',
  TestStructureViewCollapseDUnitX in 'TestStructureViewCollapseDUnitX.pas',
  SmartDesktopCore in '..\Source\SmartDesktop\SmartDesktopCore.pas',
  TestSmartDesktopCoreDUnitX in 'TestSmartDesktopCoreDUnitX.pas',
  ActivateProjectCore in '..\Source\ActivateProject\ActivateProjectCore.pas',
  ActivateProjectViews in '..\Source\ActivateProject\ActivateProjectViews.pas',
  TestActivateProjectCoreDUnitX in 'TestActivateProjectCoreDUnitX.pas',
  TestActivateProjectViewsDUnitX in 'TestActivateProjectViewsDUnitX.pas',
  FileActionsCore in '..\Source\FileActions\FileActionsCore.pas',
  FileActionsMenuAction in '..\Source\FileActions\FileActionsMenuAction.pas',
  TestFileActionsCoreDUnitX in 'TestFileActionsCoreDUnitX.pas',
  TestFileActionsMenuActionDUnitX in 'TestFileActionsMenuActionDUnitX.pas',
  CodeTemplateCore in '..\Source\CodeTemplateWizard\CodeTemplateCore.pas',
  TestCodeTemplateCoreDUnitX in 'TestCodeTemplateCoreDUnitX.pas',
  CodeTemplateViews in '..\Source\CodeTemplateWizard\CodeTemplateViews.pas',
  TestCodeTemplateViewsDUnitX in 'TestCodeTemplateViewsDUnitX.pas',
  WatchPropertyGroupsCore in '..\Source\WatchPropertyGroups\WatchPropertyGroupsCore.pas',
  TestWatchPropertyGroupsCoreDUnitX in 'TestWatchPropertyGroupsCoreDUnitX.pas',
  ConsoleCore in '..\Source\Console\ConsoleCore.pas',
  TestConsoleCoreDUnitX in 'TestConsoleCoreDUnitX.pas',
  ConsoleViews in '..\Source\Console\ConsoleViews.pas' {ConsoleFrame: TFrame},
  TestConsoleViewsDUnitX in 'TestConsoleViewsDUnitX.pas',
  WatchPropertyGroupsViews in '..\Source\WatchPropertyGroups\WatchPropertyGroupsViews.pas' {WatchPropertyGroupsFrame: TFrame},
  TestWatchPropertyGroupsViewsDUnitX in 'TestWatchPropertyGroupsViewsDUnitX.pas',
  CodeEditorFanOut in '..\Source\Editor\CodeEditorFanOut.pas',
  TestCodeEditorFanOutDUnitX in 'TestCodeEditorFanOutDUnitX.pas',
  BookmarkGuideCore in '..\Source\BookmarkGuide\BookmarkGuideCore.pas',
  TestBookmarkGuideCoreDUnitX in 'TestBookmarkGuideCoreDUnitX.pas',
  VisualFormsCore in '..\Source\VisualForms\VisualFormsCore.pas',
  TestVisualFormsCoreDUnitX in 'TestVisualFormsCoreDUnitX.pas',
  VisualFormsPicture in '..\Source\VisualForms\VisualFormsPicture.pas',
  TestVisualFormsPictureDUnitX in 'TestVisualFormsPictureDUnitX.pas',
  VisualFormsViews in '..\Source\VisualForms\VisualFormsViews.pas' {VisualFormsFrame: TFrame},
  TestVisualFormsViewsDUnitX in 'TestVisualFormsViewsDUnitX.pas',
  ActionHintsCore in '..\Source\Hints\ActionHintsCore.pas',
  ActionHintsViews in '..\Source\Hints\ActionHintsViews.pas',
  TestActionHintsDUnitX in 'TestActionHintsDUnitX.pas',
  SettingsTransferCore in '..\Source\SettingsTransfer\SettingsTransferCore.pas',
  TestSettingsTransferDUnitX in 'TestSettingsTransferDUnitX.pas',
  DebugVisualizerCore in '..\Source\DebugVisualizerWizard\DebugVisualizerCore.pas',
  TestDebugVisualizerWizardCoreDUnitX in 'TestDebugVisualizerWizardCoreDUnitX.pas',
  IDEHashLists in '..\Source\Shared\IDE\IDEHashLists.pas',
  TestIDEHashListsDUnitX in 'TestIDEHashListsDUnitX.pas',
  VersionInfoKeys in '..\Source\Shared\IDE\VersionInfoKeys.pas',
  IconData in '..\Source\Shared\IconData.pas',
  DebugVisualizerViews in '..\Source\DebugVisualizerWizard\DebugVisualizerViews.pas',
  TestDebugVisualizerViewsDUnitX in 'TestDebugVisualizerViewsDUnitX.pas',
  TestVersionInfoKeysDUnitX in 'TestVersionInfoKeysDUnitX.pas',
  TestSimpleXmlDocDUnitX in 'TestSimpleXmlDocDUnitX.pas',
  FileWatcher in '..\Source\Shared\FileWatcher.pas',
  ModulePin in '..\Source\Shared\ModulePin.pas',
  TestFileWatcherDUnitX in 'TestFileWatcherDUnitX.pas',
  ReloadFilesCore in '..\Source\Editor\ReloadFilesCore.pas',
  TestReloadFilesCoreDUnitX in 'TestReloadFilesCoreDUnitX.pas',
  ExternalModMonitorCore in '..\Source\ExternalModMonitor\ExternalModMonitorCore.pas',
  TestExternalModMonitorCoreDUnitX in 'TestExternalModMonitorCoreDUnitX.pas',
  KeybindingsCore in '..\Source\Keybindings\KeybindingsCore.pas',
  TestKeybindingsCoreDUnitX in 'TestKeybindingsCoreDUnitX.pas',
  LabelMarginHelper in '..\Source\FormDesignerHelpers\LabelMarginHelper.pas',
  TestLabelMarginHelperDUnitX in 'TestLabelMarginHelperDUnitX.pas',
  Hooking in '..\Source\Shared\Hooking.pas',
  RemoveExplicitProperty in '..\Source\FormDesignerHelpers\RemoveExplicitProperty.pas',
  RemoveTextHeightProperty in '..\Source\FormDesignerHelpers\RemoveTextHeightProperty.pas',
  TestHookingDUnitX in 'TestHookingDUnitX.pas',
  DirMacros in '..\Source\Shared\IDE\DirMacros.pas',
  IdeFolders in '..\Source\Shared\IDE\IdeFolders.pas',
  HtHint in '..\Source\Shared\IDE\HtHint.pas',
  FrmBase in '..\Source\Shared\IDE\FrmBase.pas' {FormBase},
  TestDirMacrosDUnitX in 'TestDirMacrosDUnitX.pas',
  TodoAggregatorCore in '..\Source\TodoAggregator\TodoAggregatorCore.pas',
  TestTodoAggregatorCoreDUnitX in 'TestTodoAggregatorCoreDUnitX.pas',
  DfmPasConsistencyCore in '..\Source\DfmPasConsistency\DfmPasConsistencyCore.pas',
  TestDfmPasConsistencyCoreDUnitX in 'TestDfmPasConsistencyCoreDUnitX.pas',
  DependencyViewerCore in '..\Source\DependencyViewer\DependencyViewerCore.pas',
  TestDependencyViewerCoreDUnitX in 'TestDependencyViewerCoreDUnitX.pas',
  ImportHooking in '..\Source\Shared\ImportHooking.pas',
  TestImportHookingDUnitX in 'TestImportHookingDUnitX.pas',
{$IFDEF WIN64}
  IDEHooks in '..\Source\Shared\IDE\IDEHooks.pas',
  PaletteIconGuard in '..\Source\Shared\IDE\PaletteIconGuard.pas',
  TestPaletteIconGuardDUnitX in 'TestPaletteIconGuardDUnitX.pas',
{$ENDIF WIN64}
  StartParameterClasses in '..\Source\StartParameterManager\StartParameterClasses.pas',
  TestStartParameterClassesDUnitX in 'TestStartParameterClassesDUnitX.pas',
  MenuGroups in '..\Source\MenuGroups.pas',
  DiagnosticReport in '..\Source\DiagnosticReport.pas',
  TestDiagnosticReportDUnitX in 'TestDiagnosticReportDUnitX.pas',
  UserGuide in '..\Source\UserGuide.pas',
  UserGuideTopics in '..\Source\UserGuideTopics.pas',
  GuideForms in '..\Source\GuideForms.pas',
  ThemedDialogs in '..\Source\Shared\IDE\ThemedDialogs.pas',
  TestMenuGroupsDUnitX in 'TestMenuGroupsDUnitX.pas',
  MenuIcons in '..\Source\MenuIcons.pas',
  TestMenuIconsDUnitX in 'TestMenuIconsDUnitX.pas',
  CsvFormat in '..\Source\Shared\CsvFormat.pas',
  ScannedLines in '..\Source\Shared\ScannedLines.pas',
  TestScannedLinesDUnitX in 'TestScannedLinesDUnitX.pas',
  ResultRows in '..\Source\Shared\ResultRows.pas',
  TestCsvFormatDUnitX in 'TestCsvFormatDUnitX.pas',
  FrmScanResults in '..\Source\Shared\IDE\FrmScanResults.pas' {FormScanResults},
  TestFrmScanResultsDUnitX in 'TestFrmScanResultsDUnitX.pas',
  SettingsDocument in '..\Source\SettingsDocument.pas',
  TestSettingsDocumentDUnitX in 'TestSettingsDocumentDUnitX.pas',
  StartupNotices in '..\Source\StartupNotices.pas',
  FeatureLoaders in '..\Source\FeatureLoaders.pas',
  KeyFaultGuard in '..\Source\Shared\IDE\KeyFaultGuard.pas',
  TestFeatureLoadersDUnitX in 'TestFeatureLoadersDUnitX.pas',
  TestKeyFaultGuardDUnitX in 'TestKeyFaultGuardDUnitX.pas',
  InstallSteps in '..\Installer\InstallSteps.pas',
  TestInstallStepsDUnitX in 'TestInstallStepsDUnitX.pas',
  TestStartupNoticesDUnitX in 'TestStartupNoticesDUnitX.pas',
  TestIconDataDUnitX in 'TestIconDataDUnitX.pas',
  UnitVersionInfo in '..\Source\Shared\IDE\UnitVersionInfo.pas',
  AppConsts in '..\Source\AppConsts.pas',
  TestPluginVersionDUnitX in 'TestPluginVersionDUnitX.pas',
  TestUserGuideDUnitX in 'TestUserGuideDUnitX.pas';

{$R *.res}

{$IFNDEF GUI_TEST_RUNNER}
/// <summary>
///   Switches RTTI discovery off: every fixture registers itself in its unit's initialization section, and leaving it
///   on collects each fixture a second time, so every test runs twice.  Passed as <c>TGllSuiteOptions.ConfigureRunner</c>,
///   which <c>RunGllSuite</c> calls for every runner it creates ( warm-up, measured pass, leak re-runs ).
/// </summary>
/// <param name="ARunner">The runner just created.</param>
procedure RegisteredFixturesOnly( ARunner: ITestRunner );
begin
  ARunner.UseRTTI := False;
end;
{$ENDIF}

begin
{$IFDEF GUI_TEST_RUNNER}
  Application.Initialize;
  TStyleManager.TrySetStyle( 'Aqua Light Slate' );
  Application.Title := 'DDevExtensions Unit Tests';
  Application.CreateForm( TGUIVCLTestRunner, GUIVCLTestRunner );

  // Adjust font size for better readability
  GUIVCLTestRunner.Font.Size := 10;

  Application.Run;
{$ELSE}
  { Every test is checked for memory leaks by GllDUnitX.SuiteRunner ( 2026-11-19 ): a warm-up pass, the measured pass
    under FastMM5, then a re-run of each flagged test; only a leak that repeats counts.  It also honours DUnitX's
    command line ( --xmlfile:<path>, --run:<names> ), and sets the exit code: 0 green;
    failures + errors ( warm-up failures and confirmed leaks included ) clamped at 249; 250 when no test ran; 251 when
    the runner itself raised or an option is unknown. }
  try
    { Our gllDUnitX fork defaults Assert.AreEqual( string, string ) to IGNORE CASE, and
      nothing at the call site reveals it - a test whose subject is the casing cannot
      fail. Strict by construction here; a test that genuinely does not care about
      case must now pass True explicitly. }
    Assert.IgnoreCaseDefault := False;

    var lOptions := TGllSuiteOptions.Defaults;
    lOptions.ConfigureRunner := RegisteredFixturesOnly;
    RunGllSuite( lOptions );
  except
    on E: Exception do
    begin
      Writeln( 'RUNNER EXCEPTION: ' + E.ClassName + ': ' + E.Message );
      ExitCode := 251;
    end;
  end;
{$ENDIF}
end.
