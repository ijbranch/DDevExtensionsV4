{******************************************************************************}
{*                                                                            *}
{* DDevExtensions                                                             *}
{*                                                                            *}
{* (C) 2026 Ian Branch, Claude Code                                           *}
{*                                                                            *}
{******************************************************************************}

unit UserGuideTopics;

/// <summary>
/// The page of the user guide each window and options page opens at when F1 is pressed in it.  One table, so a test can
/// check it against the guide and against the windows there are.
/// </summary>

interface

type
  /// <summary>One row of the table: a window and its page.</summary>
  TGuideTopic = record
    /// <summary>The class name of the form or frame.</summary>
    Window: string;
    /// <summary>The page in the help file, as <c>Help/genhelp.py</c> names it from its heading; a <c>#</c> part names a
    /// heading further down that page.</summary>
    Topic: string;
  end;

const
  /// <summary>The guide's first page.</summary>
  cGuideStart       = 'index.html';
  /// <summary>The section on changing settings, for the parts of the Options dialog that are no page.</summary>
  cGuideOptions     = 'getting-started.html#changing-settings';

  /// <summary>Every window and options page.  A new one is added here, or F1 in it raises.</summary>
  cGuideTopics: array[ 0..68 ] of TGuideTopic = (
    ( Window: 'TAboutForm'; Topic: cGuideStart ),
    ( Window: 'TConfirmPreviewForm'; Topic: 'activate-project.html' ),
    ( Window: 'TReplacePictureForm'; Topic: 'visual-forms.html' ),
    ( Window: 'TFormBuildStatistics'; Topic: 'build-statistics.html' ),
    ( Window: 'TFormCodeQualityAnalyzer'; Topic: 'code-quality-analyser.html' ),
    ( Window: 'TFormCodeStyleChecker'; Topic: 'code-style-checker.html' ),
    ( Window: 'TFormTypePrefixEditor'; Topic: 'code-style-checker.html#editing-the-variable-prefix-rules' ),
    ( Window: 'TNewPointForm'; Topic: 'code-template-wizard.html' ),
    ( Window: 'TCodeTemplateWizardForm'; Topic: 'code-template-wizard.html' ),
    ( Window: 'TFormSwitchToModuleProject'; Topic: 'switch-project-for-file.html' ),
    ( Window: 'TSwitchProjectForm'; Topic: 'activate-project.html' ),
    ( Window: 'TActivateProjectForm'; Topic: 'activate-project.html' ),
    ( Window: 'TConsoleFrame'; Topic: 'console.html' ),
    ( Window: 'TFormDeadCodeDetector'; Topic: 'dead-code-detector.html' ),
    ( Window: 'TDebugVisualizerWizardForm'; Topic: 'debug-visualizer-wizard.html' ),
    ( Window: 'TFormDecirculariser'; Topic: 'decirculariser.html' ),
    ( Window: 'TFormDependencyViewer'; Topic: 'dependency-viewer.html' ),
    ( Window: 'TFormLayerConfig'; Topic: 'dependency-viewer.html#layer-rules' ),
    ( Window: 'TFormDfmPasConsistency'; Topic: 'dfmpas-consistency-checker.html' ),
    ( Window: 'TFormReloadFiles'; Topic: 'reload-changed-files.html' ),
    ( Window: 'TFormEmptyEventHandlerDetector'; Topic: 'empty-event-handler-detector.html' ),
    ( Window: 'TFormExcelExport'; Topic: 'find-unit-use-unit-replacement-dialog.html' ),
    ( Window: 'TFormFileSelector'; Topic: 'find-unit-use-unit-replacement-dialog.html' ),
    ( Window: 'TAddSizeGuideForm'; Topic: 'window-size-guides.html' ),
    ( Window: 'TEditSizeGuideColorsForm'; Topic: 'window-size-guides.html' ),
    ( Window: 'TFormLibraryPathSorter'; Topic: 'ide-path-sorter.html' ),
    ( Window: 'TParallelBuildProgressForm'; Topic: 'parallel-build-all.html' ),
    ( Window: 'TFormPathCompactor'; Topic: 'ide-path-compactor.html' ),
    ( Window: 'TFormProjectSettingsSetVersioninfo'; Topic: 'set-versioninfo.html' ),
    ( Window: 'TFormTodoAggregator'; Topic: 'todofixme-aggregator.html' ),
    ( Window: 'TFormUnreachableCodeDetector'; Topic: 'unreachable-code-detector.html' ),
    ( Window: 'TFormUnusedUnitDetector'; Topic: 'unused-unit-detector.html' ),
    ( Window: 'TFormUsesClauseManager'; Topic: 'uses-clause-manager.html' ),
    ( Window: 'TVisualFormsFrame'; Topic: 'visual-forms.html' ),
    ( Window: 'TWatchPropertyGroupsFrame'; Topic: 'watch-property-groups.html' ),
    ( Window: 'TWatchGroupEditForm'; Topic: 'watch-property-groups.html' ),
    ( Window: 'TFrameOptionPageActionHints'; Topic: 'action-hints.html' ),
    ( Window: 'TFrameOptionPageBookmarkGuide'; Topic: 'bookmark-guide.html' ),
    ( Window: 'TFrameOptionPageCodeQuality'; Topic: 'code-quality-analyser.html' ),
    ( Window: 'TFrameOptionPageCodeStyle'; Topic: 'code-style-checker.html' ),
    ( Window: 'TFrameOptionPageCompileBackup'; Topic: 'compile-backup.html' ),
    ( Window: 'TFrameOptionPageCompilerProgress'; Topic: 'build.html' ),
    ( Window: 'TFrameOptionPageComponentSelector'; Topic: 'component-selector.html' ),
    ( Window: 'TFrameOptionPageConsole'; Topic: 'console.html' ),
    ( Window: 'TFrameOptionPageDeadCode'; Topic: 'dead-code-detector.html' ),
    ( Window: 'TFrameOptionPageDecirculariser'; Topic: 'decirculariser.html' ),
    ( Window: 'TFrameOptionPageDependencyViewer'; Topic: 'dependency-viewer.html' ),
    ( Window: 'TFrameOptionPageDfmLinkGuard'; Topic: 'dfm-link-guard.html' ),
    ( Window: 'TFrameOptionPageDfmPas'; Topic: 'dfmpas-consistency-checker.html' ),
    ( Window: 'TFrameOptionPageDSUFeatures'; Topic: 'extended-ide-settings.html' ),
    ( Window: 'TFrameOptionPageEmptyHandler'; Topic: 'empty-event-handler-detector.html' ),
    ( Window: 'TFrameOptionPageExternalModMonitor'; Topic: 'external-mod-monitor.html' ),
    ( Window: 'TFrameOptionPageFileActions'; Topic: 'file-actions.html' ),
    ( Window: 'TFrameOptionPageFileCleaner'; Topic: 'file-cleaner.html' ),
    ( Window: 'TFrameOptionPageFormDesigner'; Topic: 'form-designer-settings.html' ),
    ( Window: 'TFrameOptionPageFormMouseScroll'; Topic: 'form-mouse-scroll.html' ),
    ( Window: 'TFrameOptionPageKeybindings'; Topic: 'key-bindings.html' ),
    ( Window: 'TFrameOptionPageMethodSeparators'; Topic: 'method-separators.html' ),
    ( Window: 'TFrameOptionPageParallelBuild'; Topic: 'parallel-build-all.html' ),
    ( Window: 'TFrameOptionPageProjects'; Topic: 'build.html' ),
    ( Window: 'TFrameOptionPageSettingsTransfer'; Topic: 'export-options.html' ),
    ( Window: 'TFrameOptionPageSmartDesktop'; Topic: 'smart-desktop.html' ),
    ( Window: 'TFrameOptionPageStructureView'; Topic: 'structure-view-collapse.html' ),
    ( Window: 'TFrameOptionPageTodoAggregator'; Topic: 'todofixme-aggregator.html' ),
    ( Window: 'TFrameOptionPageUnitSelector'; Topic: 'find-unit-use-unit-replacement-dialog.html' ),
    ( Window: 'TFrameOptionPageUnreachableCode'; Topic: 'unreachable-code-detector.html' ),
    ( Window: 'TFrameOptionPageUnusedUnitDetector'; Topic: 'unused-unit-detector.html' ),
    ( Window: 'TFrameOptionPageUsesClause'; Topic: 'uses-clause-manager.html' ),
    ( Window: 'TFrameOptionPageVisualForms'; Topic: 'visual-forms.html' ) );

/// <summary>The guide page of a window or options page.</summary>
/// <param name="AWindow">The class name of the form or frame.</param>
/// <returns>The page in the help file.</returns>
/// <exception cref="System.SysUtils.EArgumentException">The table names no such window.</exception>
function GuideTopicOf( const AWindow: string ): string;

implementation

uses
  System.SysUtils;

function GuideTopicOf( const AWindow: string ): string;
begin
  for var rRow in cGuideTopics do
    if SameText( rRow.Window, AWindow ) then
      Exit( rRow.Topic );
  raise EArgumentException.CreateFmt( 'The window "%s" has no page in the user guide: add it to '
    + 'UserGuideTopics.cGuideTopics', [ AWindow ] );
end;

end.
