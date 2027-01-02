# DDevExtensions Unit Tests

DUnitX test suites for the DDevExtensions cores - the units deliberately kept free of ToolsAPI,
VCL and the IDE so they can be tested outside it.

| Test unit | Unit under test | Tests |
|-----------|-----------------|-------|
| `TestDfmParserDUnitX.pas` | `gllDelphiDFMParser` - lossless DFM parse/serialise | 39 |
| `TestDfmCompareDUnitX.pas` | `gllDfmCompare` - DFM change classification, byte round trip, BOM-free reading, inner assignments | 10 |
| `TestDfmLinkGuardCoreDUnitX.pas` | `DfmLinkGuardCore` - which links to another module a save lost | 22 |
| `TestDfmLinkCheckDUnitX.pas` | `DfmLinkCheck` ( `Tools\DfmNoiseMeasure` ) - links without a target, and lost links today | 16 |
| `TestPathCompactorDUnitX.pas` | `PathCompactorCore` - library-path macro compaction, search-path resolution | 64 |
| `TestProjectGroupSorterDUnitX.pas` | `ProjectGroupSorterCore` - `.groupproj` sorting, already-sorted check | 19 |
| `TestFolderProbeDUnitX.pas` | `FolderProbe` - whether a folder exists, a server that is off asked once | 8 |
| `TestLibraryPathRegistryDUnitX.pas` | `LibraryPathRegistry` - the library path values read, written together and put back | 8 |
| `TestLibraryPathBackupsDUnitX.pas` | `LibraryPathBackups` - shared backup history, legacy import, quarantine, the check before an import | 22 |
| `TestUsesClauseManagerCoreDUnitX.pas` | `UsesClauseManagerCore` - uses-clause placement and entry-by-entry rewrite | 128 |
| `TestDecirculariserCoreDUnitX.pas` | `DecirculariserCore` - circular reference analysis, start-up code, must-keep units, form links, `RemoveUsesEntry`, `UsesEditBetween` | 83 |
| `TestMethodSeparatorsCoreDUnitX.pas` | `MethodSeparatorsCore` - method separator scan and colours, the recheck time of each editor window | 32 |
| `TestDelphiLexerDUnitX.pas` | `DelphiLexer` - token kinds, line/column contract | 28 |
| `TestDelphiParserContainersDUnitX.pas` | `DelphiParserContainers` - hashtable, lists, dictionary | 2 |
| `TestDelphiExprDUnitX.pas` | `DelphiExpr` - `$IF` expression nodes and parser | 17 |
| `TestDelphiPreprocDUnitX.pas` | `DelphiPreproc` - conditional branch selection | 15 |
| `TestDelphiDesignerParserDUnitX.pas` | `DelphiDesignerParser` - `ParseError` reporting, package clauses at end of input, absolute includes | 11 |
| `TestDeadCodeCoreDUnitX.pas` | `DeadCodeCore` - Dead Code Detector analysis, include files found through the search path, declaration shapes | 50 |
| `TestCodeQualityCoreDUnitX.pas` | `CodeQualityCore` - Code Quality Analyser: missing try/finally, commented-out code, catch-all, magic numbers; filter, sort and cells of the results list | 46 |
| `TestCodeStyleCoreDUnitX.pas` | `CodeStyleCore` - Code Style Checker: nesting, long methods, field and variable prefixes, unit scope names, parameter-list length, file order, rule conflicts | 49 |
| `TestUnreachableCodeCoreDUnitX.pas` | `UnreachableCodeCore` - Unreachable Code Detector scan | 29 |
| `TestUnusedUnitCoreDUnitX.pas` | `UnusedUnitCore` - Unused Unit Detector analysis, form words, the ignore list | 37 |
| `TestEmptyEventHandlerCoreDUnitX.pas` | `EmptyEventHandlerCore` - Empty Event Handler Detector analysis | 57 |
| `TestUnitMetricsDUnitX.pas` | `UnitMetrics` - LOC and cyclomatic complexity, nested `case` labels | 10 |
| `TestExcelExportDUnitX.pas` | `FrmExcelExport.ExcelCellText` / `ExcelSheetName` - formula escaping, sheet names, text columns | 14 |
| `TestInterceptDispatchDUnitX.pas` | `InterceptDispatch` - CompileInterceptor registry and dispatch | 18 |
| `TestPluginConfigCoreDUnitX.pas` | `PluginConfigCore` - settings load retry, damaged-file classification, temporary names, the merge by node and by setting of the settings file shared by both IDEs and which nodes really changed | 47 |
| `TestFeatureSwitchesDUnitX.pas` | `FeatureSwitches` - `DDevExtensions.DisabledFeatures` parsing | 6 |
| `TestIDEHashListsDUnitX.pas` | `IDEHashLists` - string hash lists (Win64 hashing), pool reuse after `Clear` | 5 |
| `TestVersionInfoKeysDUnitX.pas` | `VersionInfoKeys` - `VerInfo_Keys` split and join, the project-relative icon path | 12 |
| `TestSimpleXmlDocDUnitX.pas` | `SimpleXmlDoc` - load and save, an empty document, options | 8 |
| `TestFileWatcherDUnitX.pas` | `FileWatcher` - more than 62 folders, rename saves, buffer overflow, folders that return, drive roots | 14 |
| `TestHookingDUnitX.pas` | `Hooking` - prologue lengths, `CodeRestore`, full-replace hooks, patch bytes, pattern search, main-thread guard, another expert's patch on top of ours, suspending a hook to call the original | 26 on Win64, 38 on Win32 |
| `TestDirMacrosDUnitX.pas` | `DirMacros` - `$(Name)` expansion, lenient and strict; `FrmBase.IsSkippableDfmReadError` | 6 |
| `TestTodoAggregatorCoreDUnitX.pas` | `TodoAggregatorCore` - TODO/FIXME tag recognition | 14 |
| `TestDfmPasConsistencyCoreDUnitX.pas` | `DfmPasConsistencyCore` - DFM/PAS comparison | 33 |
| `TestDependencyViewerCoreDUnitX.pas` | `DependencyViewerCore` - conditionals, cycles, depths, layer rules, a layer file that cannot be saved | 32 |
| `TestImportHookingDUnitX.pas` | `ImportHooking` - import redirection and restoration | 4 |
| `TestPaletteIconGuardDUnitX.pas` | `PaletteIconGuard` - silencing an import, and saying when there is none ( Win64 only ) | 2 |
| `TestParallelBuildCoreDUnitX.pas` | `ParallelBuildCore` - `.dproj` resolution, build plan and schedule, command lines, EurekaLog rules, loaded-package names | 64 |
| `TestParallelBuildRunnerDUnitX.pas` | `ParallelBuildRunner` - real processes, co-ordinator, cancel | 55 |
| `TestStartParameterClassesDUnitX.pas` | `StartParameterClasses` - `.params` file macros round-trip, resolved values stay current, renames; the list follows the disk, and a pick never overwrites or deletes a file it did not read | 84 |
| `TestIndexedLifetimeDUnitX.pas` | `IndexedLifetime` - an IDE registration removed once by its index, `Abandon`, `ReleaseAndNil` | 9 |
| `TestTeardownDUnitX.pas` | `TeardownSteps` - every shutdown step run, the first failure re-raised, later ones reported | 7 |
| `TestTreePageOptionsSlotDUnitX.pas` | `TreePageOptionsSlot` - one DDevExtensions page in the IDE's Options dialog | 11 |
| `TestIntervalTimerDUnitX.pas` | `IntervalTimer` - ticks while enabled, none once stopped or released, a nil handler refused, Enable restarting a running timer | 5 |
| `TestMenuGroupsDUnitX.pas` | `MenuGroups` - the Tools > DDevExtensions groups, their fixed order, made and removed with their items, an item the IDE freed first, an item moved above another | 13 |
| `TestMenuIconsDUnitX.pas` | `MenuIcons` - every Tools menu icon is there in every size, has a transparent background, and differs from the others | 4 |
| `TestSmartDesktopCoreDUnitX.pas` | `SmartDesktopCore` - Smart Desktop's rules, the value-scoped Session write | 7 |
| `TestFormWheelScrollDUnitX.pas` | `FormWheelScroll` - Form Mouse Scroll's rules | 10 |
| `TestStructureViewCollapseDUnitX.pas` | `StructureViewCollapseCore` - the two auto-collapse retries, the source-editor guard, the designer-context reset | 10 |
| `TestTopSearchBarSettingDUnitX.pas` | `TopSearchBarSetting` - the IDE's search-bar-at-the-top value | 4 |
| `TestSizeGuideSettingsDUnitX.pas` | `SizeGuideSettings` - the Window Size Guides' settings and rules | 23 |
| `TestActivateProjectCoreDUnitX.pas` | `ActivateProjectCore` - Activate Project's rules | 18 |
| `TestActivateProjectViewsDUnitX.pas` | `ActivateProjectCore` / `ActivateProjectViews` - the Switch Project popup's layout and keys, a project's picture | 15 |
| `TestFileActionsMenuActionDUnitX.pas` | `FileActionsMenuAction` - a menu action keeps its command whatever Delphi writes into its `Tag` | 1 |
| `TestFileActionsCoreDUnitX.pas` | `FileActionsCore` - File Actions' rules and the settings' text round trip | 37 |
| `TestCodeTemplateCoreDUnitX.pas` | `CodeTemplateCore` - code template XML written and read back, checks, saving and loading | 25 |
| `TestWatchPropertyGroupsCoreDUnitX.pas` | `WatchPropertyGroupsCore` - property lines, the expression per property, group names, the stored text, what makes the values be read again | 68 |
| `TestWatchPropertyGroupsViewsDUnitX.pas` | `WatchPropertyGroupsViews` - the kept row and place, the whole-value box | 9 |
| `TestDebugVisualizerWizardCoreDUnitX.pas` | `DebugVisualizerCore` - names, problems, the files each kind makes ( compiled with dcc64 ), the all-or-none write | 35 |
| `TestDebugVisualizerViewsDUnitX.pas` | `DebugVisualizerViews` - a typed type added by Enter and Next, accelerators | 6 |
| `TestConsoleCoreDUnitX.pas` | `ConsoleCore` - shells, the run command, the decoder, the bounded output buffer, history, output cap, settings, teardown, live cmd and Windows PowerShell sessions | 56 |
| `TestConsoleViewsDUnitX.pas` | `ConsoleViews` - scrolling kept, default buttons, accelerators, toolbar buttons | 6 |
| `TestCodeEditorFanOutDUnitX.pas` | `CodeEditorFanOut` - the shared code-editor notifier's guard: order, a raising client dropped and told once, changes during a round | 8 |
| `TestVisualFormsCoreDUnitX.pas` | `VisualFormsCore` - the picture cache on real files ( stale pictures, renames, damaged or held index ), filter, type-to-find, columns, zoom, kind of a listed form | 51 |
| `TestVisualFormsPictureDUnitX.pas` | `VisualFormsPicture` - a form drawn without being shown, its client area exactly, saved, shrunk by averaging; the icons a designer puts on a data module; missing, held and damaged pictures | 13 |
| `TestVisualFormsViewsDUnitX.pas` | `VisualFormsViews` - the window's frame against a stand-in feature: filter, choice, search, keys, menu, thumbnails read once, scrolling, zoom, status line, detach | 29 |
| `TestBookmarkGuideCoreDUnitX.pas` | `BookmarkGuideCore` - bookmarks above and below, the go-to line, the enclosing routine, previews, the stored settings | 12 |
| `TestActionHintsDUnitX.pas` | `ActionHintsCore`, `ActionHintsViews` - an action hint's text, the multicaster check, which hints change, the change, the window's data check, the release of the hint window | 11 |
| `TestOptionsPageGroupsDUnitX.pas` | `OptionsPageGroups` - each options page's group, unknown pages refused, the table sound and short, the page Options reopens at | 7 |
| `TestSettingsTransferDUnitX.pas` | `SettingsTransferCore` - an export written and read back, per-machine values, files that are not an export and damaged manifests refused, a damaged current document | 12 |
| `TestChildProcessJobDUnitX.pas` | `ChildProcessJob` - a child gets only its own handles, closing the job ends it, a missing program reported, whether a process is running | 6 |
| `TestDirectiveRulesDUnitX.pas` | `DirectiveRules` - include directives, `{$IF}` conditions over defines, what cannot be judged | 5 |
| `TestConditionalTokensDUnitX.pas` | `ConditionalTokens` - the tokens of a unit under each combination of its conditions | 7 |
| `TestTextDecodingDUnitX.pas` | `TextDecoding` - strict UTF-8 for our own files, BOM / UTF-8 / ANSI for source files, the Decirculariser through the same rule; a source written whole or not at all | 7 |
| `TestFaultRulesDUnitX.pas` | `FaultRules` - which exceptions are a fault of ours; `VariantDefaults` - text that is no number gives the default | 4 |
| `TestShortCutUsesDUnitX.pas` | `ShortCutUses` - every feature's shortcuts, the clash check made once per Options save, only changed keys checked; options-page notes size themselves | 14 |
| `TestBuildStatisticsCoreDUnitX.pas` | `BuildStatisticsCore` - each unit's own compile time, group builds, the CSV figures | 18 |
| `TestCodeTemplateViewsDUnitX.pas` | `CodeTemplateViews` - the wizard's letters unique per page, a script not added, the delimiter message | 5 |
| `TestCompileBackupStoreDUnitX.pas` | `CompileBackupStore` - the `.cbk` files, a crash's copy kept, half-written ones removed | 12 |
| `TestCsvFormatDUnitX.pas` | `CsvFormat` - CSV and clipboard rows, UTF-8 files | 8 |
| `TestScannedLinesDUnitX.pas` | `ScannedLines` - where a line of a scanned unit is after an edit | 4 |
| `TestExternalModMonitorCoreDUnitX.pas` | `ExternalModMonitorCore` - changes held during a compile and the grace period | 14 |
| `TestFrmScanResultsDUnitX.pas` | `FrmScanResults` - the base of the six analysis windows: scan guard, sort, cancel, its form file | 9 |
| `TestIconDataDUnitX.pas` | `IconData` - `.ico` files read, damaged ones refused | 3 |
| `TestPluginVersionDUnitX.pas` | `AppConsts` - the version shown is the running file's; both projects carry the number of `version.inc` | 6 |
| `TestOptionsListHelpDUnitX.pas` | `OptionsListHelp` - F1 in the list of pages of the Options dialog: which entry opens which page of the guide, which stay the IDE's, and that the dialog's window procedure is put back | 13 |
| `TestUserGuideDUnitX.pas` | `UserGuide`, `UserGuideTopics` - the guide is looked for beside the plug-in; every window and options page answers F1 and its page is a page of the guide; the guide's names for switching a feature off are the registered ones | 10 |
| `TestLabelMarginHelperDUnitX.pas` | `LabelMarginHelper` - label margins through the form streaming | 9 |
| `TestKeybindingsCoreDUnitX.pas` | `KeybindingsCore` - which lines Tab and Move Line/Block act on, the fold in the way, the moved text byte for byte, where each line goes | 12 |
| `TestPathListMovesDUnitX.pas` | `PathListMoves` - the selected rows of a list moved together | 14 |
| `TestPathVariablesDUnitX.pas` | `PathCompactorEnvVars`, `IdeFolders` - the IDE's variables and folders, read and removed | 18 |
| `TestReloadFilesCoreDUnitX.pas` | `ReloadFilesCore` - the Diff copy in the file's own encoding, and which changed files are asked about | 5 |
| `TestSettingsDocumentDUnitX.pas` | `SettingsDocument` - property streaming, damaged and locked files, one save for many pages, two IDEs | 48 |
| `TestDiagnosticReportDUnitX.pas` | `DiagnosticReport` - what the diagnostic report says, and that no path or private name is left in it | 34 |
| `TestStartupNoticesDUnitX.pas` | `StartupNotices` - messages kept until the IDE is up, and all of them kept for the diagnostic report | 8 |
| `TestFeatureLoadersDUnitX.pas` | `FeatureLoaders` - a feature that cannot start is named, the others start | 2 |
| `TestKeyFaultGuardDUnitX.pas` | `KeyFaultGuard` - no exception leaves a shortcut's handler, shown once per feature | 5 |
| `TestInstallStepsDUnitX.pas` | `InstallSteps` - the installer's file copy and registry removal | 16 |
| `TestUseUnitCoreDUnitX.pas` | `UseUnitCore` - every move of a uses clause in both directions, refusals, wildcards | 37 |
| `TestCreatedVariablesDUnitX.pas` | `CreatedVariables` - the Path Compactor's record of its variables in the registry: both IDEs at once, the one takeover of older builds' lists, failed writes | 18 |
| `TestVclAtomSweepDUnitX.pas` | `VclAtomSweepCore` - which global atoms no living program owns | 76 |
| | **Total** | **2215 on Win64, 2225 on Win32 ( 2027-01-02 )** |

Some of these units are not RTL-only cores (`FrmExcelExport`, `Hooking`, `ImportHooking`, `FileWatcher`):
the fixtures test them in-process without the IDE.

The hand-rolled console runner `DDevExtUnitTests.dpr` was retired on 2026-10-21; its checks live on in the
DUnitX fixtures above; `TestDelphiParserContainersDUnitX.TestHashtableCaseSensitive`, red
when first converted, exposed the missing `COMPILERx_UP` defines, since resolved.

The rest of this document describes the DFM parser suite specifically.

## Building the tests

The suite needs four public libraries.  Clone them into a folder `Libs` at the top of this repository ( git ignores it ); the
project file looks for them there:

```bash
git clone https://github.com/ijbranch/gllDUnitX Libs/DUnitX
git clone https://github.com/VSoftTechnologies/VSoft.AnsiConsole Libs/VSoft.AnsiConsole
git clone https://github.com/VSoftTechnologies/VSoft.System.Console Libs/VSoft.System.Console
git clone https://github.com/pleriche/FastMM5 Libs/FastMM5
```

Then build `DDevExtUnitTestsDUnitX.dproj` ( Release, Win64; the IDE offers no other platform, MSBuild takes `/p:Platform=Win32` too ) and run `bin\DDevExtUnitTestsDUnitX.exe`.  FastMM5 has its own
licence; it is used by the tests only, never by the plug-in.

## Test Application

**Headless (Release):** `DDevExtUnitTestsDUnitX.exe` - console output, an NUnit XML report
(`bin\DDevExtUnitTestsDUnitX-results.xml`, or the file `--xmlfile:` names) and the exit code:
0 green, failures + errors capped at 249, 250 when no test ran, 251 when the runner itself failed
(an unknown option included); confirmed leaks count as failures.  This is what a build server should call.
`--run:Unit.TFixture[.Test]` runs one fixture or test.  Debug and Release
both build it.
**Leak checks (2026-11-19):** FastMM5 is the first unit and `GllDUnitX.SuiteRunner` runs the suite twice, a warm-up
pass and a measured pass that checks every test for leaked memory; a flagged test is re-run, and only a leak that
repeats counts.  A fixture must clear in `TearDown` what its `Setup` sets.  No EurekaLog in the runner (its dialog
would block an unattended run): the `.dpr` undoes the `.dproj`'s `EUREKALOG` define.  The TestInsight runner is gone:
TestInsight is no longer in the IDE, and its host exits 0 when no server listens.
**VCL GUI:** build with `GUI_TEST_RUNNER` defined for the DUnitX GUI runner.
**Project:** `DDevExtUnitTestsDUnitX.dpr`
**Test Units:** every `Test*DUnitX.pas` in the table above

## Running Tests

### VCL GUI (Recommended)

Build with `GUI_TEST_RUNNER` defined (opt-in; without it the exe is the console runner below), then
**double-click** `DDevExtUnitTestsDUnitX.exe` to launch the VCL GUI test runner.

Or from RAD Studio IDE:
1. Open `DDevExtUnitTestsDUnitX.dpr`
2. Press **F9** to compile and run
3. Click **Run All** in the GUI

### Console Mode

```bash
bin/DDevExtUnitTestsDUnitX.exe --exitbehavior:Continue
```
Runs the Release build headless: console output, `DDevExtUnitTestsDUnitX-results.xml` beside the
exe, non-zero exit code on red.  One fixture:
`bin/DDevExtUnitTestsDUnitX.exe --run:TestDelphiExprDUnitX.TTestDelphiExpr`.

The whole suite takes about five minutes ( 308 s on Win64, 298 s on Win32, 2026-12-31 ), so give a runner with a time limit 600 s.

The whole suite can also run in parts at the same time: give each process its own list of fixtures ( `--runlist:<file>`, one
`Unit.TFixture` on a line ) and its own `--xmlfile:`, and check that the parts add up to the total above.  Files are safe, because each test
or process has a folder of its own.  The units that use the registry key `HKCU\Software\GITLAK\DDevExtTests` are not: they remove it when it
is empty, so never run two of them at once, on either platform ( `TestCreatedVariables`, `TestLibraryPathRegistry`, `TestPathVariables`,
`TestSmartDesktopCore` and `TestTopSearchBarSetting` ).

## DFM Parser Coverage - 39 Tests (All Passing ✅)

### Basic Parsing (4 tests)
- ✓ Simple properties
- ✓ Nested components
- ✓ Inherited keyword
- ✓ Inline keyword

### Round-Trip Verification (2 tests)
- ✓ Simple round-trip (parse → serialize = identical)
- ✓ Nested round-trip

### Property Manipulation (1 test)
- ✓ Modify, delete and add all reach the serialised text

### Advanced Value Types (5 tests)
- ✓ Binary data (hex blobs in `{ }`)
- ✓ Collection properties (`< item ... end >`)
- ✓ Multi-line strings (parenthesized lists)
- ✓ Set properties (`[item1, item2]`)
- ✓ Parenthesized lists (`( 'string' 'string' )`)

### Edge Cases (7 tests)
- ✓ Empty DFM files
- ✓ Components with no properties
- ✓ Components with no children
- ✓ Escaped quotes (`''`)
- ✓ Hex color values (`$00FF00FF`)
- ✓ Empty sets (`[]`)
- ✓ Negative numbers

### Where a Value or Object Ends (8 tests)
- ✓ A bracket in a string does not swallow the next property
- ✓ A `)` in a string keeps the list open
- ✓ A `<` or `>` in a collection item's string
- ✓ A stray closing bracket does not swallow the file
- ✓ `+` continues a value only outside a string
- ✓ A value that starts on the next line
- ✓ `end` with trailing blanks closes its object
- ✓ An inherited component's order index

### File Round-Trips (12 tests)

One test per file below, plus a sweep that round-trips every `.dfm` in `TestData`.

**Synthetic Test Files (6):**
- `Simple.dfm` - Basic form with properties
- `Nested.dfm` - Nested components
- `Binary.dfm` - TImage with PNG binary data
- `Collections.dfm` - TListView columns, TActionList actions
- `MultiLineStrings.dfm` - TMemo, TComboBox with multi-line strings
- `Complex.dfm` - PageControl, GroupBox, StringGrid (real-world complexity)

**Sample forms, made up for these tests (5):**
- `SampleForm_BackupDialog.dfm` - Long strings joined with `+`
- `SampleForm_DataModule.dfm` - SVG icon collection with embedded XML
- `SampleForm_LoginDialog.dfm` - PageControl, TabSheets, GroupBoxes
- `SampleForm_PrintForm.dfm` - Datasets, fields and report components
- `SampleForm_StatusViewer.dfm` - A large form with nested panels and a grid

## Parser Features Validated

✅ **Lossless Round-Trip**: Parse(text) → Serialize() = identical text (byte-for-byte)
✅ **Line Ending Preservation**: CRLF vs LF detection and preservation
✅ **Whitespace Preservation**: Exact indentation maintained
✅ **Binary Data**: Multi-line hex data in `{ }` with depth tracking
✅ **Collections**: Multi-line collection items in `< >` with depth tracking
✅ **Parenthesized Lists**: String lists in `( )` with depth tracking
✅ **String Concatenation**: Multi-line strings with `+` operator
✅ **Empty Property Values**: Properties where value starts on next line
✅ **Set Properties**: Enum sets in `[ ]`
✅ **Object Keywords**: `object`, `inherited`, `inline`
✅ **Nested Components**: Arbitrary depth component hierarchy

## Parser Implementation

**Location:** `Source\Shared\PascalParser\gllDelphiDFMParser.pas`

**Key Classes:**
- `TDfmDocument` - Root document (line ending, header/trailer)
- `TDfmComponent` - Component (name, type, properties, children)
- `TDfmProperty` - Property (name, raw value, indent, value kind, `SpaceAfterEquals` for a bare `Name =`)
- `TDfmComponent.OrderIndex` - an inherited component's `[n]`, kept apart from `TypeName`
- `TDelphiDfmParser` - Static parser (`Parse()` and `Serialize()`)

**Design Philosophy:**
- **Raw value storage** - Values stored as exact character sequences
- **No interpretation** - Parser never interprets values
- **Exact fidelity** - Round-trip produces byte-for-byte identical output for IDE-written text ( 324 of 324 real
  DFMs, 2026-11-28, `Tools/DfmNoiseMeasure identity` ); hand-made spacing around `=`, blank lines and a missing
  final line break are normalised
- **Brackets count only outside strings** - where a multi-line value ends is decided by `( [ < {` outside quoted
  text, so `Caption = 'Save (F2)'` is one property ( fixed 2026-11-28 )

## Test Results

**✅ All 39 DFM-parser tests passing** (2215 tests across the whole suite on Win64, all passing outside a service, where 1 ignores itself, 2027-01-02):
- Synthetic test cases covering all DFM features
- Five sample forms the size of real ones

## Next Steps

This parser is production-ready for integration into the **Component Replacer** feature, and is used by the
**DFM Link Guard** ( 3.26.18 ) through `gllDfmCompare`.

---

*Part of DDevExtensions - Delphi IDE Enhancement Suite*

## Ignored by design

- `TTestVisualFormsPicture.Drawn_ForeignWindows_WhenAskedFor` needs windows that are showing, so it ignores itself when the suite runs in a service's session.  It passes on the desktop: run `bin\DDevExtUnitTestsDUnitX.exe --run:TestVisualFormsPictureDUnitX.TTestVisualFormsPicture` there after a change to `VisualFormsPicture`.
